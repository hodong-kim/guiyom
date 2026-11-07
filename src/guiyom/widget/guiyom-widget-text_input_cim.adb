-- ============================================================================
-- guiyom-widget-text_input_cim.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Ada.Strings.Unbounded;
with Clair.Status;
with Interfaces;
with Interfaces.C;

package body Guiyom.Widget.Text_Input_Cim is

  package UString renames Ada.Strings.Unbounded;

  use type Cim.CimCallbacks_Access;
  use type Cim.CimInputModelId;
  use type Cim.CimKeyEvent_Access;
  use type Cim.CimStandardModifierMask;
  use type Cim.C.Text.Callbacks_Access;
  use type Cim.C.Text.Edit_Pointers.Pointer;
  use type Cim.C.Text.Presentation_Pointers.Pointer;
  use type Cim.C.Text.Snapshot_Access;
  use type Cim.C.Text.Status;
  use type Cim.C.Text.Transaction_Access;
  use type Cim.IC.Handle;
  use type Clair.Status.Code;
  use type Guiyom.Events.Input_Model_Id;
  use type Guiyom.Events.Input_Model_Value;
  use type Guiyom.Events.Standard_Modifier_Mask;
  use type Interfaces.C.unsigned;
  use type Interfaces.C.Strings.chars_ptr;
  use type Interfaces.Unsigned_32;
  use type Interfaces.Unsigned_64;

  protected body Operation_Gate is

    procedure install (handle : Cim.IC.Handle) is
    begin
      if closing or else
         busy or else
         current_handle /= Cim.IC.NULL_HANDLE or else
         handle = Cim.IC.NULL_HANDLE
      then
        raise Program_Error with
          "Guiyom.Widget.Text_Input_Cim: invalid gate install";
      end if;

      current_handle := handle;
    end install;

    entry acquire
      (handle   : out Cim.IC.Handle;
       acquired : out Boolean)
      when closing or else not busy is
    begin
      if closing or else current_handle = Cim.IC.NULL_HANDLE then
        handle   := Cim.IC.NULL_HANDLE;
        acquired := False;
        return;
      end if;

      busy     := True;
      handle   := current_handle;
      acquired := True;
    end acquire;

    procedure release is
    begin
      if not busy then
        raise Program_Error with
          "Guiyom.Widget.Text_Input_Cim: gate release without acquire";
      end if;

      busy := False;
    end release;

    procedure close_admission is
    begin
      closing := True;
    end close_admission;

    entry take_for_destroy (handle : out Cim.IC.Handle) when not busy is
    begin
      if not closing then
        raise Program_Error with
          "Guiyom.Widget.Text_Input_Cim: destroy before admission close";
      end if;

      handle         := current_handle;
      current_handle := Cim.IC.NULL_HANDLE;
    end take_for_destroy;

    procedure restore_for_destroy (handle : Cim.IC.Handle) is
    begin
      if not closing or else
         busy or else
         current_handle /= Cim.IC.NULL_HANDLE or else
         handle = Cim.IC.NULL_HANDLE
      then
        raise Program_Error with
          "Guiyom.Widget.Text_Input_Cim: invalid destroy restore";
      end if;

      current_handle := handle;
    end restore_for_destroy;

  end Operation_Gate;

  procedure initialize
    (self           : in out Context;
     callbacks      : Cim.CimCallbacks_Access;
     text_callbacks : Cim.C.Text.Callbacks_Access;
     user_data      : System.Address)
  is
    handle : Cim.IC.Handle := Cim.IC.NULL_HANDLE;
  begin
    if callbacks = null or else text_callbacks = null then
      raise Program_Error with
        "Guiyom.Widget.Text_Input_Cim: null callback table";
    end if;

    handle := Cim.IC.create;
    if handle = Cim.IC.NULL_HANDLE then
      return;
    end if;

    self.gate.install (handle);
    begin
      Cim.IC.set_callbacks (handle, callbacks, user_data);
      Cim.IC.set_text_callbacks (handle, text_callbacks, user_data);
    exception
      when others =>
        self.gate.close_admission;
        self.gate.take_for_destroy (handle);
        begin
          Cim.IC.destroy (handle);
        exception
          when others =>
            if handle /= Cim.IC.NULL_HANDLE then
              self.gate.restore_for_destroy (handle);
            end if;
            raise;
        end;
        raise;
    end;
  end initialize;

  procedure close_admission (self : in out Context) is
  begin
    self.gate.close_admission;
  end close_admission;

  procedure destroy (self : in out Context)
  is
    handle : Cim.IC.Handle := Cim.IC.NULL_HANDLE;
  begin
    self.gate.take_for_destroy (handle);

    if handle /= Cim.IC.NULL_HANDLE then
      begin
        Cim.IC.destroy (handle);
      exception
        when others =>
          if handle /= Cim.IC.NULL_HANDLE then
            self.gate.restore_for_destroy (handle);
          end if;
          raise;
      end;
    end if;

    if self.snapshot_text /= Interfaces.C.Strings.Null_Ptr then
      Interfaces.C.Strings.Free (self.snapshot_text);
      self.snapshot_text := Interfaces.C.Strings.Null_Ptr;
    end if;
  end destroy;

  function filter_key_event
    (self  : in out Context;
     event : Cim.CimKeyEvent_Access) return Boolean
  is
    handle   : Cim.IC.Handle := Cim.IC.NULL_HANDLE;
    acquired : Boolean := False;
    consumed : Boolean := False;
  begin
    if event = null then
      raise Program_Error with
        "Guiyom.Widget.Text_Input_Cim: null key event";
    end if;

    self.gate.acquire (handle, acquired);
    if not acquired then
      return False;
    end if;

    begin
      consumed := Cim.IC.filter_key_event (handle, event);
    exception
      when others =>
        self.gate.release;
        raise;
    end;
    self.gate.release;
    return consumed;
  end filter_key_event;

  procedure set_focus
    (self    : in out Context;
     focused : Boolean)
  is
    handle   : Cim.IC.Handle := Cim.IC.NULL_HANDLE;
    acquired : Boolean := False;
  begin
    if self.focus_probe_for_test /= null then
      self.focus_probe_for_test (focused, self.focus_probe_data_for_test);
    end if;
    self.gate.acquire (handle, acquired);
    if not acquired then
      return;
    end if;

    begin
      if focused then
        Cim.IC.focus_in (handle);
      else
        Cim.IC.focus_out (handle);
      end if;
    exception
      when others =>
        self.gate.release;
        raise;
    end;
    self.gate.release;
  end set_focus;

  procedure set_cursor_pos
    (self : in out Context;
     rect : aliased Cim.CimRect)
  is
    handle   : Cim.IC.Handle := Cim.IC.NULL_HANDLE;
    acquired : Boolean := False;
  begin
    self.gate.acquire (handle, acquired);
    if not acquired then
      return;
    end if;

    begin
      Cim.IC.set_cursor_pos (handle, rect'Unchecked_Access);
    exception
      when others =>
        self.gate.release;
        raise;
    end;
    self.gate.release;
  end set_cursor_pos;

  function cim_source_model
    (model_id : Guiyom.Events.Input_Model_Id) return Cim.CimInputModelId is
  begin
    -- Cim publishes only demonstrated shared model schemas.  Guiyom-owned
    -- schemas without a current Cim identity must fail closed at this boundary.
    if model_id = Guiyom.Events.X11_SOURCE_KEY_MODEL_V1 then
      return Cim.CIM_INPUT_MODEL_X11_SOURCE_KEY_V1;
    elsif model_id = Guiyom.Events.EVDEV_SOURCE_KEY_MODEL_V1 then
      return Cim.CIM_INPUT_MODEL_EVDEV_SOURCE_KEY_V1;
    end if;

    return Cim.CIM_INPUT_MODEL_NONE;
  end cim_source_model;

  function cim_logical_model
    (model_id : Guiyom.Events.Input_Model_Id) return Cim.CimInputModelId is
  begin
    if model_id = Guiyom.Events.XKB_LOGICAL_KEY_MODEL_V1 then
      return Cim.CIM_INPUT_MODEL_XKB_LOGICAL_KEY_V1;
    end if;

    return Cim.CIM_INPUT_MODEL_NONE;
  end cim_logical_model;

  function cim_modifier_model
    (model_id : Guiyom.Events.Input_Model_Id) return Cim.CimInputModelId is
  begin
    if model_id = Guiyom.Events.X11_CORE_MODIFIER_MODEL_V1 then
      return Cim.CIM_INPUT_MODEL_X11_CORE_MODIFIER_V1;
    elsif model_id = Guiyom.Events.XKB_MODIFIER_MODEL_V1 then
      return Cim.CIM_INPUT_MODEL_XKB_MODIFIER_V1;
    end if;

    return Cim.CIM_INPUT_MODEL_NONE;
  end cim_modifier_model;

  function cim_standard_key
    (key : Guiyom.Events.Standard_Key) return Cim.CimStandardKey is
  begin
    case key is
      when Guiyom.Events.No_Standard_Key =>
        return Cim.CIM_STANDARD_KEY_NONE;
      when Guiyom.Events.Standard_Backspace =>
        return Cim.CIM_STANDARD_KEY_BACKSPACE;
      when Guiyom.Events.Standard_Tab =>
        return Cim.CIM_STANDARD_KEY_TAB;
      when Guiyom.Events.Standard_Enter =>
        return Cim.CIM_STANDARD_KEY_ENTER;
      when Guiyom.Events.Standard_Escape =>
        return Cim.CIM_STANDARD_KEY_ESCAPE;
      when Guiyom.Events.Standard_Space =>
        return Cim.CIM_STANDARD_KEY_SPACE;
      when Guiyom.Events.Standard_Home =>
        return Cim.CIM_STANDARD_KEY_HOME;
      when Guiyom.Events.Standard_Left =>
        return Cim.CIM_STANDARD_KEY_LEFT;
      when Guiyom.Events.Standard_Up =>
        return Cim.CIM_STANDARD_KEY_UP;
      when Guiyom.Events.Standard_Right =>
        return Cim.CIM_STANDARD_KEY_RIGHT;
      when Guiyom.Events.Standard_Down =>
        return Cim.CIM_STANDARD_KEY_DOWN;
      when Guiyom.Events.Standard_End =>
        return Cim.CIM_STANDARD_KEY_END;
      when Guiyom.Events.Standard_Delete =>
        return Cim.CIM_STANDARD_KEY_DELETE;
      when Guiyom.Events.Standard_Shift =>
        return Cim.CIM_STANDARD_KEY_SHIFT;
      when Guiyom.Events.Standard_Control =>
        return Cim.CIM_STANDARD_KEY_CONTROL;
      when Guiyom.Events.Standard_Alt =>
        return Cim.CIM_STANDARD_KEY_ALT;
    end case;
  end cim_standard_key;

  function cim_coverage
    (coverage : Guiyom.Events.Observation_Coverage)
     return Cim.CimObservationCoverage is
  begin
    case coverage is
      when Guiyom.Events.Unavailable =>
        return Cim.CIM_OBSERVATION_UNAVAILABLE;
      when Guiyom.Events.Partial =>
        return Cim.CIM_OBSERVATION_PARTIAL;
      when Guiyom.Events.Complete =>
        return Cim.CIM_OBSERVATION_COMPLETE;
    end case;
  end cim_coverage;

  function cim_state_position
    (position : Guiyom.Events.Modifier_State_Position)
     return Cim.CimModifierStatePosition is
  begin
    case position is
      when Guiyom.Events.Relation_Unspecified =>
        return Cim.CIM_MODIFIER_RELATION_UNSPECIFIED;
      when Guiyom.Events.Before_Transition =>
        return Cim.CIM_MODIFIER_BEFORE_TRANSITION;
      when Guiyom.Events.After_Transition =>
        return Cim.CIM_MODIFIER_AFTER_TRANSITION;
    end case;
  end cim_state_position;

  function cim_standard_modifiers
    (mask : Guiyom.Events.Standard_Modifier_Mask)
     return Cim.CimStandardModifierMask
  is
    result : Cim.CimStandardModifierMask := 0;
  begin
    if (mask and Guiyom.Events.STANDARD_MOD_SHIFT) /= 0 then
      result := result or Cim.CIM_STANDARD_MOD_SHIFT;
    end if;
    if (mask and Guiyom.Events.STANDARD_MOD_CTRL) /= 0 then
      result := result or Cim.CIM_STANDARD_MOD_CTRL;
    end if;
    if (mask and Guiyom.Events.STANDARD_MOD_ALT) /= 0 then
      result := result or Cim.CIM_STANDARD_MOD_ALT;
    end if;
    return result;
  end cim_standard_modifiers;

  function build_key_event
    (event_type : Cim.CimKeyEventType;
     key        : Guiyom.Events.Key_Event) return Cim.CimKeyEvent
  is
    source_model : constant Cim.CimInputModelId :=
      cim_source_model (key.source_key.model_id);
    logical_model : constant Cim.CimInputModelId :=
      cim_logical_model (key.logical_key.model_id);
    modifier_model : constant Cim.CimInputModelId :=
      cim_modifier_model (key.modifiers.model_id);
  begin
    return
      (event_type => event_type,
       source_key =>
         (model_id => source_model,
          value    =>
            (if source_model = Cim.CIM_INPUT_MODEL_NONE then 0
             else Cim.CimInputModelValue (key.source_key.value))),
       logical_key =>
         (standard => cim_standard_key (key.logical_key.standard),
          model_id => logical_model,
          value    =>
            (if logical_model = Cim.CIM_INPUT_MODEL_NONE then 0
             else Cim.CimInputModelValue (key.logical_key.value)),
          coverage =>
            (if logical_model = Cim.CIM_INPUT_MODEL_NONE then
               Cim.CIM_OBSERVATION_UNAVAILABLE
             else cim_coverage (key.logical_key.coverage))),
       modifiers =>
         (standard_known =>
            cim_standard_modifiers (key.modifiers.standard_known),
          standard_active =>
            cim_standard_modifiers (key.modifiers.standard_active),
          model_id => modifier_model,
          model_known =>
            (if modifier_model = Cim.CIM_INPUT_MODEL_NONE then 0
             else key.modifiers.model_known),
          model_active =>
            (if modifier_model = Cim.CIM_INPUT_MODEL_NONE then 0
             else key.modifiers.model_active),
          model_coverage =>
            (if modifier_model = Cim.CIM_INPUT_MODEL_NONE then
               Cim.CIM_OBSERVATION_UNAVAILABLE
             else cim_coverage (key.modifiers.model_coverage)),
          state_position =>
            cim_state_position (key.modifiers.state_position)));
  end build_key_event;

  function encode_compatibility_text
    (key     : Guiyom.Events.Key_Event;
     encoded : out Clair.Unicode.UTF8.Encoded_Scalar) return Boolean
  is
    max_scalar : constant Guiyom.Events.Input_Model_Value :=
      Guiyom.Events.Input_Model_Value (Interfaces.Unsigned_32'Last);
    scalar : Interfaces.Unsigned_32;
  begin
    encoded := (others => <>);

    if key.logical_key.model_id not in
         Guiyom.Events.XKB_LOGICAL_KEY_MODEL_V1 |
         Guiyom.Events.WIN32_CHARACTER_COMPAT_MODEL_V1 or else
       key.logical_key.value > max_scalar
    then
      return False;
    end if;

    scalar := Interfaces.Unsigned_32 (key.logical_key.value);
    if not
      ((scalar >= 32 and then scalar <= 126) or else
       (scalar >= 160 and then scalar < 16#F000#))
    then
      return False;
    end if;

    return Clair.Unicode.UTF8.encode (scalar, encoded) = Clair.Status.OK;
  end encode_compatibility_text;

  function to_cim_text_status
    (value : Guiyom.Text_Input.Status) return Cim.C.Text.Status is
  begin
    case value is
      when Guiyom.Text_Input.Applied =>
        return Cim.C.Text.Ok;
      when Guiyom.Text_Input.Invalid_UTF8 =>
        return Cim.C.Text.Invalid_UTF8;
      when Guiyom.Text_Input.Invalid_Range =>
        return Cim.C.Text.Invalid_Range;
      when Guiyom.Text_Input.Limit_Exceeded =>
        return Cim.C.Text.Limit_Exceeded;
      when Guiyom.Text_Input.Stale_Revision =>
        return Cim.C.Text.Stale_Revision;
      when Guiyom.Text_Input.Stale_Activation =>
        return Cim.C.Text.Stale_Activation;
      when Guiyom.Text_Input.Resource_Limited =>
        return Cim.C.Text.Allocation_Failed;
      when Guiyom.Text_Input.Pending | Guiyom.Text_Input.External_Failure =>
        -- Cim 3 has no asynchronous readiness result. It cannot obtain an
        -- editor transaction yet; do not misreport allocation or stale focus.
        return Cim.C.Text.External_Failure;
    end case;
  end to_cim_text_status;

  function copy_slice
    (source : Cim.C.Text.Slice;
     target : out UString.Unbounded_String) return Cim.C.Text.Status is
  begin
    target := UString.Null_Unbounded_String;

    if source.len = 0 then
      return Cim.C.Text.Ok;
    end if;

    if source.data = Interfaces.C.Strings.Null_Ptr then
      return Cim.C.Text.Invalid_Argument;
    end if;

    if source.len > Cim.C.Text.MAX_TRANSACTION_TEXT_BYTES or else
       source.len > Cim.C.Text.Offset(Natural'Last)
    then
      return Cim.C.Text.Limit_Exceeded;
    end if;

    target := UString.To_Unbounded_String
      (Interfaces.C.Strings.Value
         (source.data, Interfaces.C.size_t(source.len)));
    return Cim.C.Text.Ok;
  exception
    when Storage_Error =>
      return Cim.C.Text.Allocation_Failed;
  end copy_slice;

  function copy_transaction
    (source : Cim.C.Text.Transaction_Access;
     target : out Guiyom.Text_Input.Transaction) return Cim.C.Text.Status
  is
    status      : Cim.C.Text.Status;
    total_bytes : Cim.C.Text.Offset := 0;
  begin
    target := (others => <>);

    if source = null then
      return Cim.C.Text.Invalid_Argument;
    end if;

    if source.edits_len > Cim.C.Text.MAX_TRANSACTION_EDITS then
      return Cim.C.Text.Limit_Exceeded;
    end if;

    if source.edits_len > 0 and then source.edits = null then
      return Cim.C.Text.Invalid_Argument;
    end if;

    target.expected_revision := source.expected_revision;
    target.activation_epoch  := source.activation_epoch;
    target.selection :=
      (anchor_offset => source.selection.anchor_offset,
       focus_offset  => source.selection.focus_offset);

    if source.edits_len > 0 then
      declare
        edits : constant Cim.C.Text.Edit_Array :=
          Cim.C.Text.Edit_Pointers.Value
            (source.edits, Interfaces.C.ptrdiff_t(source.edits_len));
      begin
        for source_edit of edits loop
          declare
            target_edit : Guiyom.Text_Input.Edit;
          begin
            target_edit.target :=
              (start_offset => source_edit.target.start_offset,
               end_offset   => source_edit.target.end_offset);
            if source_edit.replacement.len >
                 Cim.C.Text.MAX_TRANSACTION_TEXT_BYTES - total_bytes
            then
              return Cim.C.Text.Limit_Exceeded;
            end if;
            total_bytes := total_bytes + source_edit.replacement.len;
            status := copy_slice
              (source_edit.replacement, target_edit.replacement);
            if status /= Cim.C.Text.Ok then
              return status;
            end if;
            target.edits.Append (target_edit);
          end;
        end loop;
      end;
    end if;

    case source.composition.state is
      when Cim.C.Text.No_Composition =>
        target.composition.active := False;
      when Cim.C.Text.Active_Composition =>
        target.composition.active := True;
    end case;

    target.composition.replacement_range :=
      (start_offset => source.composition.replacement_range.start_offset,
       end_offset   => source.composition.replacement_range.end_offset);
    target.composition.selection :=
      (anchor_offset => source.composition.selection.anchor_offset,
       focus_offset  => source.composition.selection.focus_offset);

    if source.composition.text.len >
         Cim.C.Text.MAX_TRANSACTION_TEXT_BYTES - total_bytes
    then
      return Cim.C.Text.Limit_Exceeded;
    end if;
    total_bytes := total_bytes + source.composition.text.len;

    status := copy_slice (source.composition.text, target.composition.text);
    if status /= Cim.C.Text.Ok then
      return status;
    end if;

    if source.composition.attributes_len >
         Cim.C.Text.MAX_PREEDIT_ATTRIBUTES
    then
      return Cim.C.Text.Limit_Exceeded;
    end if;

    if source.composition.attributes_len > 0 and then
       source.composition.attributes = null
    then
      return Cim.C.Text.Invalid_Argument;
    end if;

    if source.composition.attributes_len > 0 then
      declare
        attributes : constant Cim.C.Text.Presentation_Array :=
          Cim.C.Text.Presentation_Pointers.Value
            (source.composition.attributes,
             Interfaces.C.ptrdiff_t(source.composition.attributes_len));
      begin
        for source_attribute of attributes loop
          declare
            target_attribute : Guiyom.Text_Input.Presentation;
          begin
            case source_attribute.kind is
              when Cim.C.Text.Underline =>
                target_attribute.kind := Guiyom.Text_Input.Underline;
              when Cim.C.Text.Highlight =>
                target_attribute.kind := Guiyom.Text_Input.Highlight;
            end case;
            target_attribute.start_offset := source_attribute.start_offset;
            target_attribute.end_offset   := source_attribute.end_offset;
            target.composition.attributes.Append (target_attribute);
          end;
        end loop;
      end;
    end if;

    return Cim.C.Text.Ok;
  exception
    when Storage_Error =>
      return Cim.C.Text.Allocation_Failed;
    when Constraint_Error =>
      return Cim.C.Text.Invalid_Argument;
  end copy_transaction;

  procedure publish_snapshot
    (self     : in out Context;
     source   : Guiyom.Text_Input.Snapshot;
     target   : Cim.C.Text.Snapshot_Access;
     status   : out Cim.C.Text.Status)
  is
    new_text : Interfaces.C.Strings.chars_ptr :=
      Interfaces.C.Strings.Null_Ptr;
    text : constant UString.Unbounded_String := source.text;
  begin
    if target = null then
      status := Cim.C.Text.Invalid_Argument;
      return;
    end if;

    if not Guiyom.Text_Input.snapshot_mapping_valid (source) then
      raise Program_Error with
        "Guiyom.Widget.Text_Input_Cim: invalid accepted snapshot mapping";
    end if;

    if UString.Length(text) > 0 then
      new_text := Interfaces.C.Strings.New_String (UString.To_String(text));
    end if;

    if self.snapshot_text /= Interfaces.C.Strings.Null_Ptr then
      Interfaces.C.Strings.Free (self.snapshot_text);
    end if;
    self.snapshot_text := new_text;

    target.text :=
      (data => self.snapshot_text,
       len  => Cim.C.Text.Offset(UString.Length(text)));
    target.text_start       := source.text_start;
    target.document_extent  := source.document_extent;
    target.revision         := source.revision;
    target.activation_epoch := source.activation_epoch;
    target.selection :=
      (anchor_offset => source.selection.anchor_offset,
       focus_offset  => source.selection.focus_offset);
    status := Cim.C.Text.Ok;
  exception
    when Storage_Error =>
      if new_text /= Interfaces.C.Strings.Null_Ptr and then
         new_text /= self.snapshot_text
      then
        Interfaces.C.Strings.Free (new_text);
      end if;
      status := Cim.C.Text.Allocation_Failed;
    when others =>
      if new_text /= Interfaces.C.Strings.Null_Ptr and then
         new_text /= self.snapshot_text
      then
        Interfaces.C.Strings.Free (new_text);
      end if;
      raise;
  end publish_snapshot;

end Guiyom.Widget.Text_Input_Cim;
