-- ============================================================================
-- guiyom-display-present_slot.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Interfaces;
with System.Atomic_Operations.Exchange;
with Guiyom.Events;

package body Guiyom.Display.Present_Slot is

  use type Interfaces.Unsigned_64;

  package Atomic_Present_Slot_Ops is new System.Atomic_Operations.Exchange
    (Atomic_Type => Guiyom.Present_Slot_Word);

  package Atomic_Mask_Ops is new System.Atomic_Operations.Exchange
    (Atomic_Type => Atomic_Mask);

  -- Encodes a generation and frame index into a non-zero present slot word.
  function encode_present_slot
    (generation  : Interfaces.Unsigned_32;
     frame_index : Interfaces.Unsigned_32) return Interfaces.Unsigned_64;
  pragma inline (encode_present_slot);

  -- Decodes a present slot word into its generation and frame-index fields.
  procedure decode_present_slot
    (encoded     : Interfaces.Unsigned_64;
     generation  : out Interfaces.Unsigned_32;
     frame_index : out Interfaces.Unsigned_32);
  pragma inline (decode_present_slot);

  function fetch_pending_presents
    (self  : in out Guiyom.Display.Context'class;
     m_idx : Mask_Index_Type) return Interfaces.Unsigned_64;

  function encode_present_slot
    (generation  : Interfaces.Unsigned_32;
     frame_index : Interfaces.Unsigned_32) return Interfaces.Unsigned_64 is
  begin
    return 16#8000_0000_0000_0000# or
           Interfaces.Shift_Left
             (Interfaces.Unsigned_64(generation), 32) or
           Interfaces.Unsigned_64(frame_index);
  end encode_present_slot;

  procedure decode_present_slot
    (encoded     : Interfaces.Unsigned_64;
     generation  : out Interfaces.Unsigned_32;
     frame_index : out Interfaces.Unsigned_32)
  is
    masked : constant Interfaces.Unsigned_64
           := encoded and 16#7FFF_FFFF_FFFF_FFFF#;
  begin
    generation  := Interfaces.Unsigned_32(Interfaces.Shift_Right (masked, 32));
    frame_index := Interfaces.Unsigned_32(encoded and 16#FFFF_FFFF#);
  end decode_present_slot;

  procedure process_pending_presents
    (self : in out Guiyom.Display.Context'class) is
  begin
    for m_idx in Mask_Index_Type loop
      declare
        pending_mask : constant Interfaces.Unsigned_64 :=
                         fetch_pending_presents (self, m_idx);
      begin
        if pending_mask = 0 then
          goto Next_Mask;
        end if;

        for bit_offset in 0 .. 63 loop
          declare
            use Interfaces;
            bit_flag      : constant Unsigned_64
                          := Shift_Left (1, bit_offset);
            i             : Slot_Index;
            slot_word     : Unsigned_64;
            slot_gen      : Unsigned_32;
            slot_idx      : Unsigned_32;
            lease         : Resource_Lease;
            lease_held    : Boolean := False;
            present_guard_held : Boolean := False;
            gen_mask      : Unsigned_64;
            actual_handle : Guiyom.Window_Handle;
            success       : Boolean;
            renderer_retry_ready : Boolean := False;
          begin
            if (pending_mask and bit_flag) = 0 then
              goto Next_Bit;
            end if;

            i := Slot_Index((Integer(m_idx) - 1) * 64 + bit_offset + 1);
            if i > Guiyom.MAX_WINDOW_HANDLES then
              goto Next_Bit;
            end if;

            self.pool_mutex.lock;
            begin
              slot_word := Unsigned_64
                (Atomic_Present_Slot_Ops.atomic_exchange
                   (self.present_slots(i), 0));
              if slot_word = 0 then
                self.pool_mutex.unlock;
                goto Next_Bit;
              end if;
            exception
              when others =>
                self.pool_mutex.unlock;
                raise;
            end;
            self.pool_mutex.unlock;

            decode_present_slot (slot_word, slot_gen, slot_idx);
            gen_mask      := Shift_Left (Unsigned_64(slot_gen), 32);
            actual_handle := Guiyom.Window_Handle(gen_mask or Unsigned_64(i));

            self.acquire_resource_lease
              (handle => actual_handle,
               lease  => lease);

            if not Guiyom.Display.is_valid (lease) then
              goto Next_Bit;
            end if;

            lease_held := True;

            begin
              Guiyom.Display.begin_present_frame
                (lease      => lease,
                 buffer_idx => Guiyom.Frame_Index(slot_idx),
                 accepted   => success);
              if not success then
                Guiyom.Display.release (lease);
                lease_held := False;
                goto Next_Bit;
              end if;
              present_guard_held := True;

              self.present (actual_handle, Guiyom.Frame_Index(slot_idx));

              present_guard_held := False;
              Guiyom.Display.end_present_frame
                (lease, renderer_retry_ready);
              if renderer_retry_ready then
                self.defer_window_event
                  (actual_handle,
                   (kind      => Guiyom.Events.Window_Redraw_Needed,
                    source    => Guiyom.Events.Synthetic_Input,
                    window_id => actual_handle,
                    others    => <>));
              end if;
            exception
              when others =>
                if present_guard_held then
                  present_guard_held := False;
                  begin
                    Guiyom.Display.end_present_frame
                      (lease, renderer_retry_ready);
                    if renderer_retry_ready then
                      self.defer_window_event
                        (actual_handle,
                         (kind      => Guiyom.Events.Window_Redraw_Needed,
                          source    => Guiyom.Events.Synthetic_Input,
                          window_id => actual_handle,
                          others    => <>));
                    end if;
                  exception
                    when others =>
                      if lease_held then
                        Guiyom.Display.release (lease);
                        lease_held := False;
                      end if;
                      raise;
                  end;
                end if;
                if lease_held then
                  Guiyom.Display.release (lease);
                  lease_held := False;
                end if;
                raise;
            end;

            Guiyom.Display.release (lease);
            lease_held := False;

            <<Next_Bit>>
            null;
          end;
        end loop;

        <<Next_Mask>>
        null;
      end;
    end loop;
  end process_pending_presents;

  procedure commit_present_buffer
    (self         : in out Guiyom.Display.Context'class;
     handle       : Guiyom.Window_Handle;
     buffer_index : Guiyom.Frame_Index)
  is
    use Interfaces;

    val     : constant Unsigned_64 := Unsigned_64(handle);
    raw_idx : constant Unsigned_64 := val and 16#FFFF_FFFF#;
    gen     : constant Unsigned_32 := Unsigned_32(Shift_Right (val, 32));
  begin
    if raw_idx < 1 or else
       raw_idx > Unsigned_64(Guiyom.MAX_WINDOW_HANDLES)
    then
      return;
    end if;

    declare
      idx        : constant Slot_Index := Slot_Index(raw_idx);
      m_idx      : constant Mask_Index_Type
                 := Mask_Index_Type((Integer(idx) - 1) / 64 + 1);
      bit_offset : constant Integer := (Integer(idx) - 1) mod 64;
      bit_flag   : constant Atomic_Mask
                 := Atomic_Mask(Shift_Left (Unsigned_64(1), bit_offset));

      old_mask      : aliased Atomic_Mask;
      slot_word     : constant Guiyom.Present_Slot_Word
                    := Guiyom.Present_Slot_Word
                         (encode_present_slot
                            (gen, Unsigned_32(buffer_index)));
      dummy_ret : Guiyom.Present_Slot_Word;
      pragma unreferenced (dummy_ret);
    begin
      dummy_ret := Atomic_Present_Slot_Ops.atomic_exchange
                     (self.present_slots(idx), slot_word);

      old_mask := self.pending_present_masks(m_idx);
      loop
        exit when Atomic_Mask_Ops.atomic_compare_and_exchange
                    (self.pending_present_masks(m_idx), old_mask,
                     old_mask or bit_flag);
      end loop;

      if old_mask = 0 then
        self.send_wake_up_signal;
      end if;
    end;
  end commit_present_buffer;

  function fetch_pending_presents
    (self  : in out Guiyom.Display.Context'class;
     m_idx : Mask_Index_Type) return Interfaces.Unsigned_64 is
  begin
    return Interfaces.Unsigned_64
             (Atomic_Mask_Ops.atomic_exchange
                (self.pending_present_masks(m_idx), Atomic_Mask(0)));
  end fetch_pending_presents;

end Guiyom.Display.Present_Slot;
