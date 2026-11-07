-- ============================================================================
-- guiyom-display_commands-channel-transfer_tester.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Clair.Status;
with Guiyom.Snapshot;
with Guiyom.Display_Commands.Channel.Tester;
with Guiyom.Wakeup;
with Guiyom.Wakeup.Tester;
with System.Atomic_Operations.Exchange;

package body Guiyom.Display_Commands.Channel.Transfer_Tester is

  use type Clair.Status.Code;

  package Atomic_Exchange_Ops is new System.Atomic_Operations.Exchange
    (Atomic_Type => Atomic_Token);
  use Atomic_Exchange_Ops;

  function observe_control_pressure
    (prod : Producer; cons : Consumer) return Control_Pressure_Observation
  is
    result : Control_Pressure_Observation;
    ready : Triple_Token_Index;
  begin
    -- Caller owns producer serialization and has stopped the original consumer.
    -- Validate before the existing helpers convert tokens or index buffers.
    if prod.shared = null or else cons.shared = null or else
      prod.shared /= cons.shared or else
      not prod.staging_token'Valid or else not cons.active_token'Valid or else
      prod.shared.exchanger.ready_token > Atomic_Token(Triple_Token_Index'Last)
    then
      return result;
    end if;
    for token of prod.shared.exchanger.available_tokens loop
      if token > Atomic_Token(Triple_Token_Index'Last) then
        return result;
      end if;
    end loop;
    for buffer of prod.shared.command_buffers loop
      if buffer.count > MAX_COMMANDS_PER_BUFFER then
        return result;
      end if;
    end loop;
    if cons.active_token /= 0 and then
      (cons.read_cursor = 0 or else
       cons.read_cursor > prod.shared.command_buffers(cons.active_token).count + 1)
    then
      return result;
    end if;
    if not token_accounting_is_valid (prod, cons) then
      return result;
    end if;
    result.valid := True;
    result.staged := staged_command_count (prod);
    result.ready := ready_command_count (prod);
    result.active := active_command_count (cons);
    result.publication_resume_ready := publication_resume_is_ready (prod);
    if result.ready = 1 then
      ready := Triple_Token_Index(prod.shared.exchanger.ready_token);
      declare
        command : constant Guiyom.Display_Commands.Command_Access :=
          prod.shared.command_buffers(ready).commands(1);
      begin
        if command /= null and then command.kind = Snapshot_Recovery and then
          command.system_snapshot.count = 1
        then
          -- Rename, never copy the owning Snapshot (which includes title data).
          declare
            item : Guiyom.Snapshot.Window_Snapshot renames
              command.system_snapshot.windows(1);
          begin
            result.snapshot_handle := item.handle;
            result.snapshot_owner := item.owner_identity;
            result.snapshot_revision := item.control_revision;
            result.snapshot_visible := item.is_visible;
            result.single_window_snapshot := True;
          end;
        end if;
      end;
    end if;
    return result;
  end observe_control_pressure;

  function finalized_storage_is_empty
    (shared : Relay; prod : Producer; cons : Consumer) return Boolean
  is
  begin
    if prod.shared /= null or else cons.shared /= null or else
      prod.staging_token /= 0 or else cons.active_token /= 0 or else
      shared.exchanger.ready_token /= 0 or else
      shared.exchanger.publication_resume_requested /= 0 or else
      shared.exchanger.snapshot_resume_requested /= 0 or else
      cons.resume_notification_pending or else
      shared.exchanger.publication_resume_ready /= 0 or else
      shared.publication_resume_queue /= null or else
      shared.finalization_status /= Clair.Status.OK or else
      Guiyom.Wakeup.is_initialized(shared.wakeup)
    then
      return False;
    end if;
    for token of shared.exchanger.available_tokens loop
      if token /= 0 then return False;end if;
    end loop;
    for buffer of shared.command_buffers loop
      if buffer.count /= 0 then return False;end if;
      for command of buffer.commands loop
        if command /= null then return False;end if;
      end loop;
    end loop;
    return True;
  end finalized_storage_is_empty;

  function staged_command_count (self : Producer) return Natural is
  begin
    if self.shared = null or else self.staging_token = 0 then
      return 0;
    end if;

    return self.shared.command_buffers(self.staging_token).count;
  end staged_command_count;

  function ready_command_count (self : Producer) return Natural
  is
    token : Triple_Token_Index;
  begin
    if self.shared = null then
      return 0;
    end if;

    token := Triple_Token_Index(self.shared.exchanger.ready_token);
    if token = 0 then
      return 0;
    end if;

    return self.shared.command_buffers(token).count;
  end ready_command_count;

  function active_command_count (self : Consumer) return Natural
  is
    count : Natural;
  begin
    if self.shared = null or else self.active_token = 0 then
      return 0;
    end if;

    count := self.shared.command_buffers(self.active_token).count;
    if self.read_cursor > count then
      return 0;
    end if;

    return count - self.read_cursor + 1;
  end active_command_count;

  function publication_resume_is_ready (self : Producer) return Boolean is
  begin
    return self.shared /= null and then
      self.shared.exchanger.publication_resume_ready = 1;
  end publication_resume_is_ready;

  function token_accounting_is_valid
    (prod : Producer;
     cons : Consumer) return Boolean
  is
    type Seen_Array is array (Triple_Token_Index range 1 .. 3) of Boolean;
    seen  : Seen_Array := [others => False];
    valid : Boolean := True;

    procedure record_token (token : Triple_Token_Index) is
    begin
      if token = 0 then
        return;
      end if;

      if seen(token) then
        valid := False;
      else
        seen(token) := True;
      end if;
    end record_token;
  begin
    if prod.shared = null or else cons.shared = null then
      return False;
    end if;

    record_token (prod.staging_token);
    record_token (cons.active_token);
    record_token (Triple_Token_Index(prod.shared.exchanger.ready_token));

    for item of prod.shared.exchanger.available_tokens loop
      record_token (Triple_Token_Index(item));
    end loop;

    for item of seen loop
      if not item then
        valid := False;
      end if;
    end loop;

    return valid;
  end token_accounting_is_valid;

  procedure fill_staging_to_capacity (self : in out Producer) is
  begin
    if self.shared = null or else self.staging_token = 0 then
      raise Program_Error with
        "Command transfer tester requires an attached staging token";
    end if;

    declare
      buffer : Command_Buffer renames
        self.shared.command_buffers(self.staging_token);
    begin
      if buffer.count = 0 then
        raise Program_Error with
          "Command transfer tester requires one staged command";
      end if;

      if buffer.count < MAX_COMMANDS_PER_BUFFER then
        for index in buffer.count + 1 .. MAX_COMMANDS_PER_BUFFER loop
          buffer.commands(index) := null;
        end loop;
      end if;

      buffer.count := MAX_COMMANDS_PER_BUFFER;
    end;
  end fill_staging_to_capacity;

  procedure restore_staging_count
    (self  : in out Producer;
     count : Natural) is
  begin
    if self.shared = null or else self.staging_token = 0 then
      raise Program_Error with
        "Command transfer tester requires an attached staging token";
    end if;

    declare
      buffer : Command_Buffer renames
        self.shared.command_buffers(self.staging_token);
    begin
      if count > buffer.count then
        raise Program_Error with
          "Command transfer tester cannot grow a restored staging count";
      end if;

      if count < buffer.count then
        for index in count + 1 .. buffer.count loop
          buffer.commands(index) := null;
        end loop;
      end if;

      buffer.count := count;
    end;
  end restore_staging_count;

  procedure transfer_then_raise_before_notification (self : in out Producer)
  is
    token     : Triple_Token_Index;
    old_value : Atomic_Token;
    discarded : Atomic_Token;
  begin
    if self.shared = null or else self.staging_token = 0 or else
       staged_command_count (self) = 0
    then
      raise Program_Error with
        "Command transfer tester requires a staged command";
    end if;

    if self.shared.exchanger.ready_token /= 0 then
      raise Program_Error with
        "Command transfer tester requires an empty ready slot";
    end if;

    token     := self.staging_token;
    old_value := atomic_exchange
      (self.shared.exchanger.ready_token, Atomic_Token(token));

    if old_value /= 0 then
      discarded := atomic_exchange
        (self.shared.exchanger.ready_token, old_value);
      pragma assert (discarded = Atomic_Token(token));
      raise Program_Error with
        "Command transfer tester lost exclusive ready-slot access";
    end if;

    self.staging_token := 0;
    raise Transfer_After_Publication;
  end transfer_then_raise_before_notification;

  procedure prime_notification (self : in out Producer)
  is
    status : Clair.Status.Code;
  begin
    if self.shared = null then
      raise Program_Error with
        "Command transfer tester requires an attached producer";
    end if;

    status := Guiyom.Wakeup.signal (self.shared.wakeup);
    if status /= Clair.Status.OK then
      raise Program_Error with
        "Command transfer tester could not prime notification";
    end if;
  end prime_notification;

  procedure try_read_notification
    (self  : Consumer;
     found : out Boolean) is
  begin
    if self.shared = null then
      raise Program_Error with
        "Command transfer tester requires an attached consumer";
    end if;

    Guiyom.Wakeup.Tester.try_consume (self.shared.wakeup, found);
  end try_read_notification;

  procedure drain_notifications
    (self  : Consumer;
     count : out Natural)
  is
    found : Boolean;
  begin
    count := 0;

    loop
      try_read_notification (self, found);
      exit when not found;
      count := count + 1;
    end loop;
  end drain_notifications;

  procedure fail_next_notification_signal (self : in out Producer) is
  begin
    if self.shared = null then
      raise Program_Error with
        "Command transfer tester requires an attached producer";
    end if;

    Guiyom.Display_Commands.Channel.Tester.fail_next_wakeup_signal
      (self.shared.all);
  end fail_next_notification_signal;

end Guiyom.Display_Commands.Channel.Transfer_Tester;
