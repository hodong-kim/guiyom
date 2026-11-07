with Guiyom.Display_Channels;
with Clair.Log;
with Clair.Status;
with Guiyom.Display.Clipboard_Backend;
with Guiyom.Events;

-- ============================================================================
-- guiyom-display-clipboard.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
package body Guiyom.Display.Clipboard is

  use type Guiyom.Display_Channels.Bundle_Access;

  use type Clair.Status.Code;
  use type Guiyom.Protocol.Clipboard.Completion_Result;
  use type Guiyom.Protocol.Clipboard.Take_Work_Callback;
  use type Guiyom.Protocol.Clipboard.Publish_Completion_Callback;
  use type Guiyom.Protocol.Clipboard.Publish_Changed_Callback;
  use type Guiyom.Protocol.Clipboard.Text_Access;
  use type System.Address;

  MAX_WORK_PER_OPPORTUNITY : constant Positive := 2;

  procedure bind
    (self               : in out Guiyom.Display.Context'class;
     owner              : System.Address;
     take_work          : Guiyom.Protocol.Clipboard.Take_Work_Callback;
     publish_completion :
       Guiyom.Protocol.Clipboard.Publish_Completion_Callback;
     publish_changed    : Guiyom.Protocol.Clipboard.Publish_Changed_Callback) is
  begin
    if owner = System.NULL_ADDRESS or else
       take_work = null or else publish_completion = null or else
       publish_changed = null
    then
      raise Program_Error with
        "Guiyom.Display.Clipboard: incomplete Session bridge";
    elsif self.clipboard_owner /= System.NULL_ADDRESS then
      raise Program_Error with
        "Guiyom.Display.Clipboard: bridge is already bound";
    end if;

    self.clipboard_owner              := owner;
    self.clipboard_take_work          := take_work;
    self.clipboard_publish_completion := publish_completion;
    self.clipboard_publish_changed    := publish_changed;
  end bind;

  function get_capabilities (self : Guiyom.Display.Context'class)
  return Guiyom.Protocol.Clipboard.Capabilities is
  begin
    if self not in Guiyom.Display.Clipboard_Backend.Backend'class then
      return Guiyom.Protocol.Clipboard.NO_CAPABILITIES;
    end if;

    return Guiyom.Display.Clipboard_Backend.capabilities
      (Guiyom.Display.Clipboard_Backend.Backend'class(self));
  end get_capabilities;

  procedure request_processing (self : in out Guiyom.Display.Context'class)
  is
    status        : Clair.Status.Code;
    notify_status : Clair.Status.Code;
    is_new        : Boolean := False;
  begin
    if self.clipboard_owner = System.NULL_ADDRESS or else
       self.clipboard_take_work = null
    then
      return;
    end if;

    if self not in Guiyom.Display.Clipboard_Backend.Backend'class then
      return;
    end if;

    status := Guiyom.Display.Clipboard_Backend.request_processing
      (Guiyom.Display.Clipboard_Backend.Backend'class(self));
    if status = Clair.Status.OK then
      return;
    end if;

    -- Accepted Clipboard work remains Session-owned until the backend takes it.
    -- A failed wake therefore becomes a sticky Display failure so the normal
    -- Session recovery transaction can rebind that work to a replacement
    -- Display rather than leaving an accepted request dormant indefinitely.
    Guiyom.Display.record_terminal_failure (self, Integer(status), is_new);
    if is_new and then self.channels /= null and then
       self.channels.event_queue /= null
    then
      notify_status := Guiyom.Events.Queue.signal (self.channels.event_queue.all);
      if notify_status /= Clair.Status.OK then
        Clair.Log.error
          ("Guiyom.Display.Clipboard: terminal failure notification failed");
      end if;
    end if;
  end request_processing;

  procedure publish_completion
    (self : in out Guiyom.Display.Context'class;
     item : in out Guiyom.Protocol.Clipboard.Completion) is
  begin
    if self.clipboard_owner /= System.NULL_ADDRESS and then
       self.clipboard_publish_completion /= null
    then
      self.clipboard_publish_completion.all
        (self.clipboard_owner, self'address, item);
    end if;

    -- A stale/unaccepted completion remains owned by the Display side.
    Guiyom.Protocol.Clipboard.clear (item);
  end publish_completion;

  procedure publish_text
    (self       : in out Guiyom.Display.Context'class;
     request_id : Guiyom.Protocol.Clipboard.Request_Id;
     text       : String)
  is
    item : Guiyom.Protocol.Clipboard.Completion :=
      (id         => request_id,
       result     => Guiyom.Protocol.Clipboard.Completion_Text,
       text       => null);
  begin
    if not Guiyom.Protocol.Clipboard.is_text_size_supported (text) then
      item.result := Guiyom.Protocol.Clipboard.Completion_Resource_Limit;
    elsif not Guiyom.Protocol.Clipboard.is_valid_text (text) then
      item.result := Guiyom.Protocol.Clipboard.Completion_External_Failure;
    else
      begin
        item.text := Guiyom.Protocol.Clipboard.copy_text (text);
      exception
        when Storage_Error =>
          item.result := Guiyom.Protocol.Clipboard.Completion_Resource_Limit;
      end;
    end if;

    publish_completion (self, item);
  end publish_text;

  procedure publish_no_text
    (self       : in out Guiyom.Display.Context'class;
     request_id : Guiyom.Protocol.Clipboard.Request_Id)
  is
    item : Guiyom.Protocol.Clipboard.Completion :=
      (id         => request_id,
       result     => Guiyom.Protocol.Clipboard.Completion_No_Text,
       text       => null);
  begin
    publish_completion (self, item);
  end publish_no_text;

  procedure publish_failure
    (self       : in out Guiyom.Display.Context'class;
     request_id : Guiyom.Protocol.Clipboard.Request_Id;
     result     : Guiyom.Protocol.Clipboard.Completion_Result)
  is
    item : Guiyom.Protocol.Clipboard.Completion :=
      (id         => request_id,
       result     => result,
       text       => null);
  begin
    if result in Guiyom.Protocol.Clipboard.Completion_Text |
                 Guiyom.Protocol.Clipboard.Completion_No_Text
    then
      raise Program_Error with
        "Guiyom.Display.Clipboard: publish_failure requires a failure result";
    end if;
    publish_completion (self, item);
  end publish_failure;

  procedure publish_changed (self : in out Guiyom.Display.Context'class) is
  begin
    if self.clipboard_owner /= System.NULL_ADDRESS and then
       self.clipboard_publish_changed /= null
    then
      self.clipboard_publish_changed.all
        (self.clipboard_owner, self'address);
    end if;
  end publish_changed;

  function owned_text (self : Guiyom.Display.Context'class) return String is
  begin
    if self.clipboard_owned_text = null then
      return "";
    end if;
    return self.clipboard_owned_text.all;
  end owned_text;

  procedure process_pending (self : in out Guiyom.Display.Context'class)
  is
    work      : Guiyom.Protocol.Clipboard.Work_Item;
    found     : Boolean := False;
    previous  : Guiyom.Protocol.Clipboard.Text_Access := null;
    candidate : Guiyom.Protocol.Clipboard.Text_Access := null;
  begin
    if self.clipboard_owner = System.NULL_ADDRESS or else
       self.clipboard_take_work = null
    then
      return;
    end if;

    for attempt in 1 .. MAX_WORK_PER_OPPORTUNITY loop
      pragma unreferenced (attempt);
      self.clipboard_take_work.all
        (self.clipboard_owner, self'address, work, found);
      exit when not found;

      begin
        case work.kind is
          when Guiyom.Protocol.Clipboard.Set_Text_Work =>
            if work.text = null then
              raise Program_Error with
                "Guiyom.Display.Clipboard: set-text work has no text";
            end if;

            candidate := work.text;
            work.text := null;
            previous := self.clipboard_owned_text;
            self.clipboard_owned_text := candidate;
            begin
              if self not in Guiyom.Display.Clipboard_Backend.Backend'class then
                raise Program_Error with
                  "Guiyom.Display.Clipboard: write dispatched without capability";
              end if;
              Guiyom.Display.Clipboard_Backend.set_text
                (Guiyom.Display.Clipboard_Backend.Backend'class(self),
                 candidate.all);
            exception
              when others =>
                self.clipboard_owned_text := previous;
                Guiyom.Protocol.Clipboard.release_text (candidate);
                previous := null;
                raise;
            end;
            candidate := null;
            Guiyom.Protocol.Clipboard.release_text (previous);

          when Guiyom.Protocol.Clipboard.Clear_Work =>
            if self not in Guiyom.Display.Clipboard_Backend.Backend'class then
              raise Program_Error with
                "Guiyom.Display.Clipboard: clear dispatched without capability";
            end if;
            Guiyom.Display.Clipboard_Backend.clear
              (Guiyom.Display.Clipboard_Backend.Backend'class(self));
            Guiyom.Protocol.Clipboard.release_text
              (self.clipboard_owned_text);

          when Guiyom.Protocol.Clipboard.Request_Text_Work =>
            begin
              if self not in Guiyom.Display.Clipboard_Backend.Backend'class then
                raise Program_Error with
                  "Guiyom.Display.Clipboard: read dispatched without capability";
              end if;
              Guiyom.Display.Clipboard_Backend.request_text
                (Guiyom.Display.Clipboard_Backend.Backend'class(self), work.id);
            exception
              when others =>
                publish_failure
                  (self,
                   work.id,
                   Guiyom.Protocol.Clipboard.Completion_External_Failure);
            end;

          when Guiyom.Protocol.Clipboard.No_Work =>
            raise Program_Error with
              "Guiyom.Display.Clipboard: Session transferred empty work";
        end case;
      exception
        when others =>
          Guiyom.Protocol.Clipboard.clear (work);
          raise;
      end;

      Guiyom.Protocol.Clipboard.clear (work);
    end loop;
  end process_pending;

end Guiyom.Display.Clipboard;
