-- ============================================================================
-- guiyom-display_commands-channel.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Clair.Log;
with System.Atomic_Operations.Exchange;

package body Guiyom.Display_Commands.Channel is

  use type Clair.Status.Code;
  package Atomic_Exchange_Ops is new System.Atomic_Operations.Exchange
    (Atomic_Type => Atomic_Token);
  use Atomic_Exchange_Ops;

  procedure acquire_free_token
    (self : in out Exchange;
     idx  : out Triple_Token_Index);

  procedure release_free_token
    (self : in out Exchange;
     idx  : in Triple_Token_Index);

  procedure drain
    (self  : in out Exchange;
     ready : out Triple_Token_Index;
     free1 : out Triple_Token_Index;
     free2 : out Triple_Token_Index;
     free3 : out Triple_Token_Index);

  procedure clear_commands
    (buf       : in out Command_Buffer;
     start_idx : Positive := 1);

  function notify_consumer_checked
    (shared : in out Relay) return Clair.Status.Code;

  procedure notify_consumer (shared : in out Relay);

  procedure record_publication_resume_request (shared : in out Relay);

  procedure clear_publication_resume_request (shared : in out Relay);

  procedure signal_publication_resume_if_requested (self : in out Consumer);

  procedure retry_publication_resume_notification (self : in out Consumer);

  function acquire_staging_token (self : in out Producer) return Boolean;

  function staged_command_count (self : Producer) return Natural;

  procedure append_to_staging
    (self : in out Producer;
     cmd  : in Guiyom.Display_Commands.Command_Access);

  procedure publish_staging_if_ready (self : in out Producer);

  procedure replace_ready_with_staging
    (self : in out Producer;
     cmd  : in Guiyom.Display_Commands.Command_Access);

  procedure release_active_if_consumed (self : in out Consumer);

  pragma inline (acquire_free_token);
  pragma inline (release_free_token);
  pragma inline (staged_command_count);
  pragma inline (release_active_if_consumed);

  -----------------------------------------------------------------------------
  -- Exchange token management
  -----------------------------------------------------------------------------
  procedure acquire_free_token
    (self : in out Exchange;
     idx  : out Triple_Token_Index)
  is
    val : Atomic_Token;
  begin
    idx := 0;

    for i in self.available_tokens'range loop
      if self.available_tokens(i) /= 0 then
        val := atomic_exchange (self.available_tokens(i), 0);

        if val /= 0 then
          idx := Triple_Token_Index(val);
          return;
        end if;
      end if;
    end loop;
  end acquire_free_token;

  procedure release_free_token
    (self : in out Exchange;
     idx  : in Triple_Token_Index)
  is
    old_val : Atomic_Token;
  begin
    if idx = 0 then
      return;
    end if;

    for i in self.available_tokens'range loop
      if self.available_tokens(i) = 0 then
        old_val := atomic_exchange
                     (self.available_tokens(i), Atomic_Token(idx));
        pragma assert
          (old_val = 0,
           "SPSC violation: free-token slot overwritten");
        return;
      end if;
    end loop;
    pragma assert (False, "Fatal: command-buffer token pool overflow");
  end release_free_token;

  procedure drain
    (self  : in out Exchange;
     ready : out Triple_Token_Index;
     free1 : out Triple_Token_Index;
     free2 : out Triple_Token_Index;
     free3 : out Triple_Token_Index) is
  begin
    ready := Triple_Token_Index(atomic_exchange (self.ready_token, 0));
    free1 := Triple_Token_Index(atomic_exchange (self.available_tokens(1), 0));
    free2 := Triple_Token_Index(atomic_exchange (self.available_tokens(2), 0));
    free3 := Triple_Token_Index(atomic_exchange (self.available_tokens(3), 0));
  end drain;

  -----------------------------------------------------------------------------
  -- Buffer ownership utilities
  -----------------------------------------------------------------------------
  procedure clear_commands
    (buf       : in out Command_Buffer;
     start_idx : Positive := 1) is
  begin
    if buf.count = 0 or else start_idx > buf.count then
      return;
    end if;

    for i in start_idx .. buf.count loop
      if buf.commands(i) /= null then
        declare
          tmp : Guiyom.Display_Commands.Command_Access := buf.commands(i);
        begin
          Guiyom.Display_Commands.release (tmp);
          buf.commands(i) := null;
        end;
      end if;
    end loop;
    buf.count := 0;
  end clear_commands;

  function notify_consumer_checked
    (shared : in out Relay) return Clair.Status.Code
  is
  begin
    if shared.fail_next_wakeup_signal_for_test then
      shared.fail_next_wakeup_signal_for_test := False;
      return Clair.Status.INTERNAL_ERROR;
    end if;

    return Guiyom.Wakeup.signal (shared.wakeup);
  end notify_consumer_checked;

  procedure notify_consumer (shared : in out Relay)
  is
    status : constant Clair.Status.Code := notify_consumer_checked (shared);
  begin
    if status /= Clair.Status.OK then
      Clair.Log.error ("Guiyom.Display_Commands.Channel: wakeup signal failed");
    end if;
  end notify_consumer;

  procedure record_publication_resume_request (shared : in out Relay)
  is
    previous : Atomic_Token;
  begin
    if shared.publication_resume_queue = null then
      return;
    end if;

    previous := atomic_exchange
      (shared.exchanger.publication_resume_requested, 1);
    pragma assert (previous = 0 or else previous = 1);
  end record_publication_resume_request;

  procedure clear_publication_resume_request (shared : in out Relay)
  is
    previous : Atomic_Token;
  begin
    previous := atomic_exchange
      (shared.exchanger.publication_resume_requested, 0);
    pragma assert (previous = 0 or else previous = 1);
  end clear_publication_resume_request;

  procedure signal_publication_resume_if_requested (self : in out Consumer)
  is
    shared : Relay renames self.shared.all;
    ordinary_requested, snapshot_requested : Atomic_Token;
    previous_ready : Atomic_Token;
  begin
    if shared.publication_resume_queue = null then
      return;
    end if;

    ordinary_requested := atomic_exchange
      (shared.exchanger.publication_resume_requested, 0);
    snapshot_requested := atomic_exchange
      (shared.exchanger.snapshot_resume_requested, 0);
    pragma assert (ordinary_requested in 0 .. 1);
    pragma assert (snapshot_requested in 0 .. 1);
    if ordinary_requested /= 0 or else snapshot_requested /= 0 then
      -- Only a new requested consumer-capacity edge creates readiness.
      previous_ready := atomic_exchange
        (shared.exchanger.publication_resume_ready, 1);
      pragma assert (previous_ready in 0 .. 1);
      self.resume_notification_pending := True;
    end if;

    retry_publication_resume_notification (self);
  end signal_publication_resume_if_requested;

  procedure retry_publication_resume_notification (self : in out Consumer) is
    shared : Relay renames self.shared.all;
    status : Clair.Status.Code;
  begin
    if not self.resume_notification_pending then
      return;
    elsif shared.exchanger.publication_resume_ready = 0 then
      -- Session already consumed the edge through another opportunity.
      self.resume_notification_pending := False;
      return;
    end if;

    if shared.fail_next_resume_signal_for_test then
      shared.fail_next_resume_signal_for_test := False;
      status := Clair.Status.INTERNAL_ERROR;
    else
      status := Guiyom.Events.Queue.signal_if_empty
        (shared.publication_resume_queue.all);
    end if;
    -- A failed wake owns notification debt, not another capacity request.
    -- Retry only on the original Consumer's next processing opportunity;
    -- never recreate readiness for an edge Session has already consumed.
    self.resume_notification_pending := status /= Clair.Status.OK;
    if self.resume_notification_pending then
      Clair.Log.error
        ("Guiyom.Display_Commands.Channel: publication resume signal failed");
    end if;
  end retry_publication_resume_notification;

  procedure record_snapshot_resume_request (shared : in out Relay) is
    previous : Atomic_Token;
  begin
    if shared.publication_resume_queue = null then return; end if;
    previous := atomic_exchange
      (shared.exchanger.snapshot_resume_requested, 1);
    pragma assert (previous in 0 .. 1);
  end record_snapshot_resume_request;

  procedure clear_snapshot_resume_request (shared : in out Relay) is
    previous : Atomic_Token;
  begin
    previous := atomic_exchange
      (shared.exchanger.snapshot_resume_requested, 0);
    pragma assert (previous in 0 .. 1);
  end clear_snapshot_resume_request;

  function acquire_staging_token (self : in out Producer) return Boolean is
  begin
    if self.staging_token = 0 then
      acquire_free_token (self.shared.exchanger, self.staging_token);
    end if;

    return self.staging_token /= 0;
  end acquire_staging_token;

  function staged_command_count (self : Producer) return Natural is
  begin
    if self.staging_token = 0 then
      return 0;
    end if;

    return self.shared.command_buffers(self.staging_token).count;
  end staged_command_count;

  procedure append_to_staging
    (self : in out Producer;
     cmd  : in Guiyom.Display_Commands.Command_Access)
  is
    buf : Command_Buffer renames self.shared.command_buffers
                                  (self.staging_token);
  begin
    buf.count               := buf.count + 1;
    buf.commands(buf.count) := cmd;
  end append_to_staging;

  procedure publish_staging_if_ready (self : in out Producer)
  is
    old_val : Atomic_Token;
  begin
    if self.staging_token = 0 or else staged_command_count (self) = 0 then
      clear_publication_resume_request (self.shared.all);
      return;
    end if;

    -- Normal publication is conditional: a ready buffer is not overwritten by
    -- incremental commands. Saturation recovery uses try_publish instead.
    --
    -- When the ready slot is occupied, record the bounded publication-resume
    -- request before re-reading the slot. This closes the producer/consumer
    -- race: if the consumer releases the slot after the request is visible,
    -- it wakes the Session once; if it released the slot earlier, the re-read
    -- observes the empty slot and publication proceeds immediately.
    if self.shared.exchanger.ready_token /= 0 then
      record_publication_resume_request (self.shared.all);
      if self.shared.exchanger.ready_token /= 0 then
        return;
      end if;
    end if;

    clear_publication_resume_request (self.shared.all);
    old_val := atomic_exchange
                 (self.shared.exchanger.ready_token,
                  Atomic_Token(self.staging_token));
    pragma assert (old_val = 0, "SPSC violation: ready slot overwritten");

    self.staging_token := 0;
    notify_consumer (self.shared.all);
  end publish_staging_if_ready;

  procedure replace_ready_with_staging
    (self : in out Producer;
     cmd  : in Guiyom.Display_Commands.Command_Access)
  is
    old_idx : Triple_Token_Index;
    buf     : Command_Buffer renames self.shared.command_buffers
                                      (self.staging_token);
  begin
    clear_commands (buf);
    buf.count       := 1;
    buf.commands(1) := cmd;

    -- Snapshot replacement satisfies both publication obligations, but not
    -- notification debt for an edge already delivered to Session.
    clear_publication_resume_request (self.shared.all);
    clear_snapshot_resume_request (self.shared.all);

    old_idx := Triple_Token_Index
                 (atomic_exchange
                    (self.shared.exchanger.ready_token,
                     Atomic_Token(self.staging_token)));

    -- A stale unconsumed incremental buffer is superseded by the snapshot
    -- recovery buffer and becomes the producer's next staging buffer.
    if old_idx /= 0 then
      clear_commands (self.shared.command_buffers(old_idx));
      self.staging_token := old_idx;
      return;
    end if;

    self.staging_token := 0;
    notify_consumer (self.shared.all);
  end replace_ready_with_staging;

  procedure release_active_if_consumed (self : in out Consumer) is
  begin
    if self.active_token = 0 then
      return;
    end if;

    if self.read_cursor <= self.shared.command_buffers(self.active_token).count
    then
      return;
    end if;

    self.shared.command_buffers(self.active_token).count := 0;
    release_free_token (self.shared.exchanger, self.active_token);
    self.active_token := 0;
  end release_active_if_consumed;

  -----------------------------------------------------------------------------
  -- Public operations
  -----------------------------------------------------------------------------
  procedure initialize
    (shared                   : not null access Relay;
     prod                     : in out Producer'class;
     cons                     : in out Consumer'class;
     publication_resume_queue : access Guiyom.Events.Queue.Context := null)
  is
    status : Clair.Status.Code;
  begin
    prod.shared                                    := shared;
    cons.shared                                    := shared;
    shared.publication_resume_queue                := publication_resume_queue;
    shared.exchanger.publication_resume_requested := 0;
    shared.exchanger.snapshot_resume_requested    := 0;
    cons.resume_notification_pending             := False;
    shared.fail_next_resume_signal_for_test       := False;
    shared.exchanger.publication_resume_ready     := 0;
    shared.fail_next_try_publish_for_test          := False;
    shared.fail_next_wakeup_signal_for_test        := False;

    if shared.fail_wakeup_creation_for_test then
      shared.fail_wakeup_creation_for_test := False;
      status                               := Clair.Status.INTERNAL_ERROR;
    else
      status := Guiyom.Wakeup.initialize (shared.wakeup);
    end if;

    if status /= Clair.Status.OK then
      prod.shared := null;
      cons.shared := null;
      raise Program_Error with
        "Guiyom.Display_Commands.Channel: wakeup initialization failed";
    end if;

    for i in shared.command_buffers'range loop
      clear_commands (shared.command_buffers(i));
    end loop;

    prod.staging_token := 1;
    release_free_token (shared.exchanger, 2);
    release_free_token (shared.exchanger, 3);
    shared.finalization_status := Clair.Status.OK;
  end initialize;

  function finalize_checked
    (shared : access Relay;
     prod   : in out Producer'class;
     cons   : in out Consumer'class) return Clair.Status.Code
  is
    ready_tok : Triple_Token_Index;
    free1     : Triple_Token_Index;
    free2     : Triple_Token_Index;
    free3     : Triple_Token_Index;
  begin
    if shared = null then
      return Clair.Status.OK;
    end if;

    if Guiyom.Wakeup.is_initialized (shared.wakeup) then
      declare
        status : constant Clair.Status.Code :=
          Guiyom.Wakeup.finalize (shared.wakeup);
      begin
        if shared.finalization_status = Clair.Status.OK then
          shared.finalization_status := status;
        end if;
      end;
    end if;

    drain (shared.exchanger, ready_tok, free1, free2, free3);

    if ready_tok /= 0 then
      clear_commands (shared.command_buffers(ready_tok));
    end if;

    if free1 /= 0 then
      clear_commands (shared.command_buffers(free1));
    end if;

    if free2 /= 0 then
      clear_commands (shared.command_buffers(free2));
    end if;

    if free3 /= 0 then
      clear_commands (shared.command_buffers(free3));
    end if;

    if prod.staging_token /= 0 then
      clear_commands (shared.command_buffers(prod.staging_token));
      prod.staging_token := 0;
    end if;

    if cons.active_token /= 0 then
      clear_commands (shared.command_buffers(cons.active_token),
                      cons.read_cursor);
      cons.active_token := 0;
    end if;

    shared.fail_next_try_publish_for_test          := False;
    shared.exchanger.publication_resume_requested := 0;
    shared.exchanger.snapshot_resume_requested    := 0;
    cons.resume_notification_pending             := False;
    shared.fail_next_resume_signal_for_test       := False;
    shared.exchanger.publication_resume_ready     := 0;
    shared.publication_resume_queue                := null;
    prod.shared                                    := null;
    cons.shared                                    := null;
    return shared.finalization_status;
  end finalize_checked;

  procedure finalize
    (shared : access Relay;
     prod   : in out Producer'class;
     cons   : in out Consumer'class)
  is
    status : constant Clair.Status.Code :=
      finalize_checked (shared, prod, cons);
  begin
    if status /= Clair.Status.OK then
      raise Program_Error with
        "Guiyom.Display_Commands.Channel: wakeup finalize failed with status" &
        Clair.Status.Code'image (status);
    end if;
  end finalize;

  procedure put
    (self    : in out Producer;
     cmd     : in out Guiyom.Display_Commands.Command_Access;
     success : out Boolean) is
  begin
    if staged_command_count (self) >= MAX_COMMANDS_PER_BUFFER then
      publish (self);

      if self.staging_token /= 0 then
        success := False;
        return;
      end if;
    end if;

    if not acquire_staging_token (self) then
      success := False;
      return;
    end if;

    append_to_staging (self, cmd);
    cmd     := null;
    success := True;

    if staged_command_count (self) = MAX_COMMANDS_PER_BUFFER then
      publish (self);
    end if;
  end put;

  procedure publish (self : in out Producer) is
  begin
    publish_staging_if_ready (self);
  end publish;

  function try_publish
    (self : in out Producer;
     cmd  : in out Guiyom.Display_Commands.Command_Access) return Boolean is
  begin
    if self.shared.fail_next_try_publish_for_test then
      self.shared.fail_next_try_publish_for_test := False;
      record_snapshot_resume_request (self.shared.all);
      return False;
    end if;

    if not acquire_staging_token (self) then
      -- Snapshot replacement normally has a free token. A concurrent consumer
      -- transition can nevertheless make the first lock-free scan miss one.
      -- Record the exact capacity-return handoff, then re-read once to close
      -- that race without polling.
      record_snapshot_resume_request (self.shared.all);
      if not acquire_staging_token (self) then
        return False;
      end if;
      clear_snapshot_resume_request (self.shared.all);
    end if;

    replace_ready_with_staging (self, cmd);
    cmd := null;
    return True;
  end try_publish;

  function consume_publication_resume (self : in out Producer) return Boolean
  is
    ready : Atomic_Token;
  begin
    ready := atomic_exchange
      (self.shared.exchanger.publication_resume_ready, 0);
    pragma assert (ready = 0 or else ready = 1);
    return ready = 1;
  end consume_publication_resume;

  procedure get
    (self  : in out Consumer;
     cmd   : out Guiyom.Display_Commands.Command_Access;
     found : out Boolean) is
  begin
    if self.active_token /= 0 and then self.resume_notification_pending then
      retry_publication_resume_notification (self);
    end if;
    if self.active_token = 0 then
      self.active_token := Triple_Token_Index
                             (atomic_exchange
                                (self.shared.exchanger.ready_token, 0));

      if self.active_token /= 0 then
        self.read_cursor := 1;
        -- Claiming the ready token is the exact capacity-return edge for the
        -- producer. Notify only when the producer recorded a
        -- publication-resume request.
        signal_publication_resume_if_requested (self);
      elsif self.shared.exchanger.publication_resume_requested /= 0 or else
            self.shared.exchanger.snapshot_resume_requested /= 0 or else
            self.resume_notification_pending
      then
        -- Retry a previously failed progress notification without polling: this
        -- path is reached only when the consumer itself receives a later
        -- processing opportunity.
        signal_publication_resume_if_requested (self);
      end if;
    end if;

    if self.active_token = 0 then
      cmd   := null;
      found := False;
      return;
    end if;

    if self.read_cursor > self.shared.command_buffers(self.active_token).count
    then
      release_active_if_consumed (self);
      cmd   := null;
      found := False;
      return;
    end if;

    cmd := self.shared.command_buffers(self.active_token).commands
             (self.read_cursor);
    self.shared.command_buffers(self.active_token).commands
      (self.read_cursor) := null;
    self.read_cursor := self.read_cursor + 1;
    found            := True;

    release_active_if_consumed (self);
  end get;

  function get_event_fd (self : Producer) return Clair.IO.Descriptor is
  begin
    return Guiyom.Wakeup.get_fd (self.shared.wakeup);
  end get_event_fd;

  function get_event_fd (self : Consumer) return Clair.IO.Descriptor is
  begin
    return Guiyom.Wakeup.get_fd (self.shared.wakeup);
  end get_event_fd;

  function get_native_wait_handle (self : Consumer) return System.Address is
  begin
    return Guiyom.Wakeup.get_native_handle (self.shared.wakeup);
  end get_native_wait_handle;

  procedure signal (self : in out Consumer) is
  begin
    notify_consumer (self.shared.all);
  end signal;

  function signal_checked (self : in out Consumer) return Clair.Status.Code is
  begin
    return notify_consumer_checked (self.shared.all);
  end signal_checked;

  function has_pending (self : Consumer) return Boolean is
  begin
    return self.active_token /= 0 or else
      self.shared.exchanger.ready_token /= 0;
  end has_pending;

  function consume_wakeup (self : in out Consumer) return Clair.Status.Code is
  begin
    return Guiyom.Wakeup.consume (self.shared.wakeup);
  end consume_wakeup;

  function has_pending (self : Producer) return Boolean is
  begin
    return staged_command_count (self) > 0;
  end has_pending;

end Guiyom.Display_Commands.Channel;
