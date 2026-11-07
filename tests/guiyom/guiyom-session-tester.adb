-- ============================================================================
-- guiyom-session-tester.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Ada.Real_Time;
with Guiyom.Widget.Scroll.Tester;
with Guiyom.Widget.Tester;
with Guiyom.Session.Widget_Bridge;
with Clair.Status;
with Guiyom.Diagnostics.Tester;
with Guiyom.Renderer.Tester;
with Guiyom.Renderer.Frontend;
with Guiyom.Render_Resources;
with Guiyom.Runtime;
with Guiyom.Display_Commands.Channel;
with Guiyom.Display_Commands.Channel.Tester;
with Guiyom.Snapshot;
with Guiyom.Widget.Window.Tester;
with Guiyom.Session.Window_Registry;

package body Guiyom.Session.Tester is

  procedure fail_next_ordinary_session_wakeup_for_test (self : in out Context) is
  begin self.fail_ordinary_session_wakeup_for_test := True; end;
  function ordinary_session_wakeup_fault_pending_for_test (self : Context) return Boolean is
    (self.fail_ordinary_session_wakeup_for_test);
  procedure wake_ordinary_presentation_for_test (self : in out Context) is
  begin wake_ordinary_presentation (self); end;
  function signal_control_checked_for_test (self : in out Context) return Clair.Status.Code is
    (Guiyom.Display_Commands.Channel.signal_checked (self.control_consumer));

  function ordinary_presentation_snapshot_for_test (self : Context)
    return Guiyom.Display_Channels.Presentation_Snapshot is
  begin
    return self.ordinary_control.snapshot;
  end ordinary_presentation_snapshot_for_test;

  function ordinary_quarantine_borrow_survives_scope_for_test return Boolean is
    use type Guiyom.Display_Channels.Ordinary_Presentation_Access;
    use type Ordinary_Presentation_Storage.Control_Access;
    saved : Guiyom.Display_Channels.Ordinary_Presentation_Access := null;
    key : Guiyom.Display_Channels.Presentation_Key;
    accepted : Boolean;
  begin
    declare
      object : Context;
      refused : Boolean;
    begin
      begin_initialization (object);
      saved := object.ordinary_control;
      if saved = null or else object.ordinary_presentation.value = null or else
         Guiyom.Display_Channels.Ordinary_Presentation_Access
           (object.ordinary_presentation.value) /= saved
      then
        return False;
      end if;
      for pass in 1 .. 2 loop
        quarantine_teardown (object);
        if object.lifecycle_state /= Session_Quarantined or else
           object.ordinary_presentation.value /= null or else
           object.ordinary_control /= saved
        then
          return False;
        end if;
        refused := False;
        begin finalize (object);
        exception when Program_Error => refused := True; end;
        if not refused then return False; end if;
        refused := False;
        begin begin_initialization (object);
        exception when Program_Error => refused := True; end;
        if not refused or else object.ordinary_presentation.value /= null or else
           object.ordinary_control /= saved
        then
          return False;
        end if;
      end loop;
    end;
    -- Only passive borrowed storage is touched after Context components finalize.
    -- No Runtime, Display, native task, or pointer to the old Context exists.
    saved.reserve (1, 1, 1, key, accepted);
    return not accepted and then not saved.snapshot.occupied;
  end ordinary_quarantine_borrow_survives_scope_for_test;


  procedure prepare_diagnostics_for_test (self : in out Context) is
  begin
    Guiyom.Diagnostics.Tester.prepare (self.diagnostics);
  end prepare_diagnostics_for_test;
  function last_state_sequence_for_test (self : Context)
    return Interfaces.Unsigned_64 is
  begin
    return self.last_state_seq;
  end last_state_sequence_for_test;

  use type Ada.Exceptions.Exception_Id;
  use type System.Address;

  procedure submit_render_for_test
    (self : in out Context; job : in out Guiyom.Renderer.Render_Job;
     submitted : out Boolean) is
  begin
    Guiyom.Session.submit_render (self, job, submitted);
  end submit_render_for_test;

  procedure cancel_deferred_render_for_test
    (self : in out Context; handle : Guiyom.Window_Handle) is
  begin
    Guiyom.Session.cancel_deferred_render (self, handle);
  end cancel_deferred_render_for_test;

  procedure seed_renderer_write_batch_for_test
    (self : in out Context; batch : in out Guiyom.Render_Commands.Batch)
  is
    retired : Guiyom.Render_Commands.Batch;
    destination : access Guiyom.Render_Commands.Batch;
  begin
    self.render_mutex.lock;
    begin
      destination := Guiyom.Renderer.Frontend.acquire_write_buffer
        (self.renderer'access, retired);
      if not retired.commands.is_empty or else
         Guiyom.Render_Resources.length (retired.paragraph_resources) /= 0 or else
         Guiyom.Render_Resources.length (retired.image_resources) /= 0
      then
        Guiyom.Render_Commands.swap (destination.all, retired);
        raise Program_Error with "Renderer seed requires an empty writable slot";
      end if;
      Guiyom.Render_Commands.swap (destination.all, batch);
    exception
      when others => self.render_mutex.unlock; raise;
    end;
    self.render_mutex.unlock;
  end seed_renderer_write_batch_for_test;

  procedure lock_window_finalize_for_test (self : in out Context) is
  begin
    self.window_finalize_mutex.lock;
  end lock_window_finalize_for_test;

  procedure lock_display_recovery_for_test (self : in out Context) is
  begin
    self.display_recovery_mutex.lock;
  end lock_display_recovery_for_test;

  procedure unlock_display_recovery_for_test (self : in out Context) is
  begin
    self.display_recovery_mutex.unlock;
  end unlock_display_recovery_for_test;

  use type Ada.Real_Time.Time;
  use type Clair.Status.Code;
  use type Guiyom.Display_Commands.Command_Access;
  use type Guiyom.Display_Commands.Kind;
  use type Guiyom.Protocol.Window_Lifecycle.Pending_Terminal_Destroy_State;
  use type Guiyom.Protocol.Window_Lifecycle.Pending_Release_State;
  use type Guiyom.Protocol.Window_Control.Control_Revision;

  procedure pause_window_construction_after_admission
    (self : in out Context) is
  begin
    self.window_construction_paused_for_test := False;
    self.pause_window_construction_for_test := True;
  end pause_window_construction_after_admission;

  function wait_for_window_construction_pause
    (self : Context; timeout_secs : Duration := 1.0) return Boolean
  is
    elapsed : Duration := 0.0;
  begin
    while elapsed < timeout_secs loop
      if self.window_construction_paused_for_test then
        return True;
      end if;
      delay 0.001;
      elapsed := elapsed + 0.001;
    end loop;
    return self.window_construction_paused_for_test;
  end wait_for_window_construction_pause;

  procedure resume_window_construction_after_admission
    (self : in out Context) is
  begin
    self.pause_window_construction_for_test := False;
  end resume_window_construction_after_admission;

  procedure set_initial_about_observer_for_test
    (self : in out Context; observer : Initial_About_Observer) is
  begin
    self.initial_about_observer_for_test :=
      Initial_About_Observer_Access(observer);
  end set_initial_about_observer_for_test;

  procedure set_display_startup_hook
    (self : in out Context;
     hook : Display_Startup_Hook) is
  begin
    self.display_startup_hook_for_test :=
      Display_Startup_Hook_Access(hook);
  end set_display_startup_hook;

  procedure fail_next_display_recovery_task_allocation (self : in out Context)
  is
  begin
    Guiyom.Diagnostics.Tester
      .fail_next_display_recovery_task_allocation (self.diagnostics);
  end fail_next_display_recovery_task_allocation;

  procedure fail_next_display_recovery_task_start (self : in out Context) is
  begin
    Guiyom.Diagnostics.Tester
      .fail_next_display_recovery_task_start (self.diagnostics);
  end fail_next_display_recovery_task_start;

  procedure pause_display_finalization (self : in out Context) is
  begin
    self.pause_display_finalization_for_test := True;
  end pause_display_finalization;

  function wait_for_display_finalization_pause
    (self         : Context;
     timeout_secs : Duration := 1.0) return Boolean
  is
    elapsed : Duration := 0.0;
  begin
    while elapsed < timeout_secs loop
      if self.display_finalization_paused_for_test then
        return True;
      end if;
      delay 0.001;
      elapsed := elapsed + 0.001;
    end loop;
    return self.display_finalization_paused_for_test;
  end wait_for_display_finalization_pause;

  procedure resume_display_finalization (self : in out Context) is
  begin
    self.pause_display_finalization_for_test := False;
  end resume_display_finalization;

  procedure pause_recovery_before_snapshot_publish (self : in out Context) is
  begin
    self.recovery_publish_test_barrier.request_pause;
  end pause_recovery_before_snapshot_publish;

  function wait_for_recovery_snapshot_publish_pause
    (self         : in out Context;
     timeout_secs : Duration := 1.0) return Boolean is
  begin
    select
      self.recovery_publish_test_barrier.wait_until_paused;
      return True;
    or
      delay timeout_secs;
      return False;
    end select;
  end wait_for_recovery_snapshot_publish_pause;

  procedure resume_recovery_snapshot_publish (self : in out Context) is
  begin
    self.recovery_publish_test_barrier.resume;
  end resume_recovery_snapshot_publish;

  function wait_for_display_finalization_request
    (self         : in out Context;
     timeout_secs : Duration := 1.0) return Boolean is
  begin
    select
      self.recovery_publish_test_barrier
        .wait_until_finalization_requested;
      return True;
    or
      delay timeout_secs;
      return False;
    end select;
  end wait_for_display_finalization_request;

  procedure fail_next_snapshot_recovery_publish (self : in out Context) is
  begin
    Guiyom.Display_Commands.Channel.Tester.fail_next_try_publish
      (self.control_shared);
  end fail_next_snapshot_recovery_publish;

  function display_recovery_transition_is_active (self : Context)
  return Boolean is
  begin
    return self.is_recovering;
  end display_recovery_transition_is_active;

  function snapshot_recovery_publish_attempt_count (self : Context)
  return Natural is
  begin
    return Guiyom.Diagnostics.Tester
      .snapshot_recovery_publish_attempt_count (self.diagnostics);
  end snapshot_recovery_publish_attempt_count;

  function snapshot_recovery_publish_success_count (self : Context)
  return Natural is
  begin
    return Guiyom.Diagnostics.Tester
      .snapshot_recovery_publish_success_count (self.diagnostics);
  end snapshot_recovery_publish_success_count;

  function snapshot_recovery_is_pending (self : Context) return Boolean is
  begin
    return self.is_snapshot_pending;
  end snapshot_recovery_is_pending;

  function native_source_invalidated_for_test
    (self : Context) return Boolean is
  begin
    return self.native_source_invalidated;
  end native_source_invalidated_for_test;

  use type Interfaces.Unsigned_32;
  use type Interfaces.Unsigned_64;

  function identity_slot (identity : Guiyom.Window_Identity)
  return Optional_Window_Registry_Index
  is
    raw : constant Interfaces.Unsigned_64 := Interfaces.Unsigned_64(identity);
    low : constant Interfaces.Unsigned_64 := raw and 16#FFFF_FFFF#;
  begin
    if low = 0 or else
       low > Interfaces.Unsigned_64(Guiyom.MAX_WINDOW_HANDLES)
    then
      return 0;
    end if;
    return Optional_Window_Registry_Index(low);
  end identity_slot;

  function identity_generation (identity : Guiyom.Window_Identity)
  return Interfaces.Unsigned_32 is
  begin
    return Interfaces.Unsigned_32
      (Interfaces.Shift_Right (Interfaces.Unsigned_64(identity), 32));
  end identity_generation;

  procedure replace_snapshot_callback_for_test
    (self : aliased in out Context;
     identity : Guiyom.Window_Identity;
     replacement : not null Guiyom.Session_Internals.Window_Snapshot_Callback;
     saved : in out Snapshot_Callback_Override)
  is
    slot : constant Optional_Window_Registry_Index := identity_slot (identity);
    use type Guiyom.Protocol.Window_Lifecycle.Registry_State;
    use type Guiyom.Session_Internals.Window_Snapshot_Callback;
  begin
    if saved.owner /= null or else slot = 0 then
      raise Program_Error with "invalid snapshot callback override fixture";
    end if;
    self.display_recovery_mutex.lock;
    begin
      self.window_registry_mutex.lock;
      begin
        declare
          item : Window_Registry_Entry renames
            self.window_registry(Window_Registry_Index(slot));
        begin
          if self.is_finalizing or else self.init_phase /= Running or else
             item.generation /= identity_generation (identity) or else
             item.state /= Guiyom.Protocol.Window_Lifecycle.Live or else
             item.object = null or else item.active_call_count /= 0 or else
             item.callbacks.capture_snapshot = null
          then
            raise Program_Error with "snapshot override requires exact quiescent live Window";
          end if;
          saved.owner := self'unchecked_access;
          saved.identity := identity;
          saved.original := item.callbacks.capture_snapshot;
          saved.replacement := replacement;
          item.callbacks.capture_snapshot := replacement;
        end;
      exception
        when others =>
          self.window_registry_mutex.unlock;
          raise;
      end;
      self.window_registry_mutex.unlock;
    exception
      when others =>
        self.display_recovery_mutex.unlock;
        raise;
    end;
    self.display_recovery_mutex.unlock;
  end replace_snapshot_callback_for_test;

  procedure restore_snapshot_callback_for_test
    (saved : in out Snapshot_Callback_Override)
  is
    use type Guiyom.Protocol.Window_Lifecycle.Registry_State;
    use type Guiyom.Session_Internals.Window_Snapshot_Callback;
  begin
    if saved.owner = null then
      return;
    end if;
    declare
      self : Context renames saved.owner.all;
      slot : constant Window_Registry_Index :=
        Window_Registry_Index(identity_slot (saved.identity));
    begin
      self.display_recovery_mutex.lock;
      begin
        self.window_registry_mutex.lock;
        begin
          declare
            item : Window_Registry_Entry renames self.window_registry(slot);
          begin
            if item.generation /= identity_generation (saved.identity) or else
               item.state /= Guiyom.Protocol.Window_Lifecycle.Live or else
               item.object = null or else item.active_call_count /= 0 or else
               item.callbacks.capture_snapshot /= saved.replacement
            then
              raise Program_Error with "snapshot callback restoration lost exact fixture ownership";
            end if;
            item.callbacks.capture_snapshot := saved.original;
            saved.original := null;
            saved.replacement := null;
            saved.identity := Guiyom.NULL_WINDOW_IDENTITY;
            saved.owner := null;
          end;
        exception
          when others =>
            self.window_registry_mutex.unlock;
            raise;
        end;
        self.window_registry_mutex.unlock;
      exception
        when others =>
          self.display_recovery_mutex.unlock;
          raise;
      end;
      self.display_recovery_mutex.unlock;
    end;
  end restore_snapshot_callback_for_test;

  function query_sole_window_identity_for_test
    (self : in out Context; identity : out Guiyom.Window_Identity)
    return Boolean
  is
    use type Guiyom.Protocol.Window_Lifecycle.Registry_State;
    count : Natural := 0;
    candidate : Guiyom.Window_Identity := Guiyom.NULL_WINDOW_IDENTITY;
  begin
    identity := Guiyom.NULL_WINDOW_IDENTITY;
    self.window_registry_mutex.lock;
    begin
      for slot in self.window_registry'Range loop
        declare
          item : Window_Registry_Entry renames self.window_registry(slot);
        begin
          if item.state not in Guiyom.Protocol.Window_Lifecycle.Empty |
            Guiyom.Protocol.Window_Lifecycle.Exhausted
          then
            count := count + 1;
            candidate := Window_Registry.make_identity(slot, item.generation);
          end if;
        end;
      end loop;
    exception
      when others =>
        self.window_registry_mutex.unlock;
        raise;
    end;
    self.window_registry_mutex.unlock;
    if count = 1 then
      identity := candidate;
      return True;
    end if;
    return False;
  end query_sole_window_identity_for_test;

  procedure capture_window_registry_entry_for_test
    (self     : in out Context;
     identity : Guiyom.Window_Identity;
     snapshot : out Window_Registry_Entry_Snapshot)
  is
    slot : constant Optional_Window_Registry_Index := identity_slot (identity);
  begin
    snapshot := (others => <>);

    if slot = 0 then
      return;
    end if;

    self.window_registry_mutex.lock;
    begin
      declare
        item : Window_Registry_Entry renames
          self.window_registry(Window_Registry_Index(slot));
      begin
        snapshot.generation_matches :=
          item.generation = identity_generation (identity);
        snapshot.state                       := item.state;
        snapshot.active_call_count           := item.active_call_count;
        snapshot.object_present              := item.object /= null;
        snapshot.construction_owner_active := item.construction_owner_active;
        snapshot.construction_retain_owned := item.construction_retain_owned;
        snapshot.cleanup_failed := item.cleanup_failed;
        snapshot.cleanup_quarantined := item.cleanup_quarantined;
        snapshot.cleanup_in_progress         := item.cleanup_in_progress;
        snapshot.cleanup_work_queued         := item.cleanup_work_queued;
        snapshot.cleanup_waiting := item.cleanup_waiting;
        snapshot.cleanup_claim_id := item.cleanup_claim_id;
        snapshot.cleanup_progress_notified := item.cleanup_progress_notified;
        snapshot.retirement_retain_owned     := item.retirement_retain_owned;
        snapshot.cleanup_phase               := item.cleanup_phase;
        snapshot.cleanup_disposition         := item.cleanup_disposition;
        snapshot.deferred_schedule_published :=
          item.deferred_schedule_published;
        snapshot.final_release_state := item.final_release_state;
      end;
    exception
      when others =>
        self.window_registry_mutex.unlock;
        raise;
    end;
    self.window_registry_mutex.unlock;
  end capture_window_registry_entry_for_test;

  function identity_is_current_locked
    (self     : Context;
     identity : Guiyom.Window_Identity) return Boolean
  is
    slot : constant Optional_Window_Registry_Index := identity_slot (identity);
  begin
    return identity /= Guiyom.NULL_WINDOW_IDENTITY and then
      slot /= 0 and then
      self.window_registry(Window_Registry_Index(slot)).generation =
        identity_generation (identity) and then
      self.window_registry(Window_Registry_Index(slot)).state not in
        Guiyom.Protocol.Window_Lifecycle.Empty |
        Guiyom.Protocol.Window_Lifecycle.Exhausted;
  end identity_is_current_locked;

  function z_order_contains_locked
    (self : Context;
     win  : Guiyom.Widget.Window.Handle) return Boolean
  is
    wanted  : constant Guiyom.Window_Identity :=
      Guiyom.Widget.Window.Tester.identity_for_test (win);
    current : Guiyom.Window_Identity := self.z_bottom;
    slot    : Optional_Window_Registry_Index;
    count   : Natural := 0;
  begin
    if wanted = Guiyom.NULL_WINDOW_IDENTITY then
      return False;
    end if;

    while current /= Guiyom.NULL_WINDOW_IDENTITY loop
      count := count + 1;
      if count > Guiyom.MAX_WINDOW_HANDLES then
        return False;
      elsif current = wanted then
        return True;
      elsif not identity_is_current_locked (self, current) then
        return False;
      end if;

      slot    := identity_slot (current);
      current := self.z_above(Window_Registry_Index(slot));
    end loop;
    return False;
  end z_order_contains_locked;

  function z_order_window_count_locked (self : Context) return Natural
  is
    current : Guiyom.Window_Identity := self.z_bottom;
    slot    : Optional_Window_Registry_Index;
    count   : Natural := 0;
  begin
    while current /= Guiyom.NULL_WINDOW_IDENTITY loop
      count := count + 1;
      if count > Guiyom.MAX_WINDOW_HANDLES or else
         not identity_is_current_locked (self, current)
      then
        return Guiyom.MAX_WINDOW_HANDLES + 1;
      end if;
      slot    := identity_slot (current);
      current := self.z_above(Window_Registry_Index(slot));
    end loop;
    return count;
  end z_order_window_count_locked;

  function z_order_is_valid_locked (self : Context) return Boolean
  is
    current  : Guiyom.Window_Identity := self.z_bottom;
    previous : Guiyom.Window_Identity := Guiyom.NULL_WINDOW_IDENTITY;
    above    : Guiyom.Window_Identity;
    below    : Guiyom.Window_Identity;
    slot     : Optional_Window_Registry_Index;
    other    : Optional_Window_Registry_Index;
    count    : Natural := 0;
  begin
    if (self.z_bottom = Guiyom.NULL_WINDOW_IDENTITY) /=
       (self.z_top = Guiyom.NULL_WINDOW_IDENTITY)
    then
      return False;
    end if;

    if self.modal_target /= Guiyom.NULL_WINDOW_IDENTITY and then
       self.modal_target /= self.z_top
    then
      return False;
    end if;

    if current = Guiyom.NULL_WINDOW_IDENTITY then
      return True;
    end if;

    slot := identity_slot (self.z_bottom);
    if slot = 0 or else
       self.z_below(Window_Registry_Index(slot)) /=
         Guiyom.NULL_WINDOW_IDENTITY
    then
      return False;
    end if;

    slot := identity_slot (self.z_top);
    if slot = 0 or else
       self.z_above(Window_Registry_Index(slot)) /=
         Guiyom.NULL_WINDOW_IDENTITY
    then
      return False;
    end if;

    while current /= Guiyom.NULL_WINDOW_IDENTITY loop
      count := count + 1;
      if count > Guiyom.MAX_WINDOW_HANDLES or else
         not identity_is_current_locked (self, current)
      then
        return False;
      end if;

      slot := identity_slot (current);
      if slot = 0 or else not self.z_linked(Window_Registry_Index(slot)) then
        return False;
      end if;

      below := self.z_below(Window_Registry_Index(slot));
      above := self.z_above(Window_Registry_Index(slot));

      if below /= previous or else below = current or else above = current then
        return False;
      end if;

      if below /= Guiyom.NULL_WINDOW_IDENTITY then
        other := identity_slot (below);
        if other = 0 or else
           self.z_above(Window_Registry_Index(other)) /= current
        then
          return False;
        end if;
      end if;

      if above /= Guiyom.NULL_WINDOW_IDENTITY then
        other := identity_slot (above);
        if other = 0 or else
           self.z_below(Window_Registry_Index(other)) /= current
        then
          return False;
        end if;
      end if;

      previous := current;
      current  := above;
    end loop;

    return previous = self.z_top;
  end z_order_is_valid_locked;

  procedure invalidate_control_producer (self : in out Context) is
  begin
    Guiyom.Display_Commands.Channel.Tester.invalidate_producer
      (self.control_producer);
  end invalidate_control_producer;

  procedure publish_control_commands_for_test (self : in out Context) is
  begin
    self.control_mutex.lock;
    begin
      if self.control_ingress_open then
        Guiyom.Display_Commands.Channel.publish (self.control_producer);
      end if;
    exception
      when others =>
        self.control_mutex.unlock;
        raise;
    end;
    self.control_mutex.unlock;
  end publish_control_commands_for_test;

  procedure drain_control_commands_for_test (self : in out Context) is
    command : Guiyom.Display_Commands.Command_Access;
    found   : Boolean;
  begin
    for turn in 1 .. 4 loop
      self.control_mutex.lock;
      begin
        Guiyom.Display_Commands.Channel.publish (self.control_producer);
      exception
        when others =>
          self.control_mutex.unlock;
          raise;
      end;
      self.control_mutex.unlock;

      loop
        Guiyom.Display_Commands.Channel.get
          (self.control_consumer, command, found);
        exit when not found;
        Guiyom.Display_Commands.release (command);
      end loop;

      exit when
        not Guiyom.Display_Commands.Channel.has_pending (self.control_producer)
        and then
        not Guiyom.Display_Commands.Channel.has_pending (self.control_consumer);
    end loop;

    if Guiyom.Display_Commands.Channel.has_pending
         (self.control_producer) or else
       Guiyom.Display_Commands.Channel.has_pending (self.control_consumer)
    then
      raise Program_Error with
        "control command fixture did not become quiescent within bounded drain";
    end if;
  end drain_control_commands_for_test;

  procedure seed_blocked_control_publication_for_test (self : in out Context) is
    first   : Guiyom.Display_Commands.Command_Access :=
      new Guiyom.Display_Commands.Command'
        (kind => Guiyom.Display_Commands.Quit);
    second  : Guiyom.Display_Commands.Command_Access :=
      new Guiyom.Display_Commands.Command'
        (kind => Guiyom.Display_Commands.Quit);
    success : Boolean;
  begin
    self.control_mutex.lock;
    begin
      if not self.control_ingress_open then
        raise Program_Error with
          "blocked control publication fixture requires open control ingress";
      end if;

      Guiyom.Display_Commands.Channel.put
        (self.control_producer, first, success);
      if not success then
        raise Program_Error with
          "blocked control publication fixture could not stage first command";
      end if;
      Guiyom.Display_Commands.Channel.publish (self.control_producer);

      Guiyom.Display_Commands.Channel.put
        (self.control_producer, second, success);
      if not success then
        raise Program_Error with
          "blocked control publication fixture could not stage second command";
      end if;
      Guiyom.Display_Commands.Channel.publish (self.control_producer);

      if not Guiyom.Display_Commands.Channel.has_pending
        (self.control_producer)
      then
        raise Program_Error with
          "blocked control publication fixture did not retain staged work";
      end if;
    exception
      when others =>
        self.control_mutex.unlock;
        Guiyom.Display_Commands.release (first);
        Guiyom.Display_Commands.release (second);
        raise;
    end;
    self.control_mutex.unlock;
    Guiyom.Display_Commands.release (first);
    Guiyom.Display_Commands.release (second);
  end seed_blocked_control_publication_for_test;

  function observe_control_pressure_for_test (self : in out Context)
    return Control_Pressure_Observation
  is
    result : Control_Pressure_Observation;
  begin
    self.control_mutex.lock;
    begin
      result := Guiyom.Display_Commands.Channel.Transfer_Tester.observe_control_pressure
        (self.control_producer, self.control_consumer);
    exception
      when others =>
        self.control_mutex.unlock;
        raise;
    end;
    self.control_mutex.unlock;
    return result;
  end observe_control_pressure_for_test;

  function control_channel_is_empty_and_balanced_for_test
    (self : in out Context) return Boolean
  is
    result : Boolean;
    package Transfer renames Guiyom.Display_Commands.Channel.Transfer_Tester;
  begin
    -- The fixture owns the paused consumer endpoint.
    self.control_mutex.lock;
    begin
      result := Transfer.token_accounting_is_valid
          (self.control_producer, self.control_consumer) and then
        Transfer.staged_command_count (self.control_producer) = 0 and then
        Transfer.ready_command_count (self.control_producer) = 0 and then
        Transfer.active_command_count (self.control_consumer) = 0;
    exception
      when others =>
        self.control_mutex.unlock;
        raise;
    end;
    self.control_mutex.unlock;
    return result;
  end control_channel_is_empty_and_balanced_for_test;

  function control_channel_has_ready_and_staged_for_test
    (self : in out Context) return Boolean
  is
    result : Boolean;
    package Transfer renames Guiyom.Display_Commands.Channel.Transfer_Tester;
  begin
    -- The test's native backend has already entered its original
    -- realization-publish barrier. No XCB consumer cursor may advance here.
    self.control_mutex.lock;
    begin
      result :=
        Transfer.token_accounting_is_valid
          (self.control_producer, self.control_consumer)
        and then Transfer.ready_command_count (self.control_producer) = 1
        and then Transfer.staged_command_count (self.control_producer) = 1;
    exception
      when others =>
        self.control_mutex.unlock;
        raise;
    end;
    self.control_mutex.unlock;
    return result;
  end control_channel_has_ready_and_staged_for_test;

  function control_channel_has_returned_capacity_for_test
    (self : in out Context) return Boolean
  is
    result : Boolean;
    package Transfer renames Guiyom.Display_Commands.Channel.Transfer_Tester;
  begin
    -- The fixture first proves native callback/loop quiescence. Producer
    -- authority alone would not protect the Consumer's non-atomic cursor.
    self.control_mutex.lock;
    begin
      result :=
        Transfer.token_accounting_is_valid
          (self.control_producer, self.control_consumer)
        and then Transfer.ready_command_count (self.control_producer) = 0
        and then Transfer.active_command_count (self.control_consumer) = 0
        and then Transfer.staged_command_count (self.control_producer) =
          Guiyom.Display_Commands.Channel.MAX_COMMANDS_PER_BUFFER
        and then Transfer.publication_resume_is_ready (self.control_producer);
    exception
      when others =>
        self.control_mutex.unlock;
        raise;
    end;
    self.control_mutex.unlock;
    return result;
  end control_channel_has_returned_capacity_for_test;

  procedure queue_cleanup_commands_for_test
    (self : in out Context; count : Positive; stopped : Boolean := True) is
  begin
    for index in 1 .. count loop
      if stopped then
        append_command
          (self, new Guiyom.Display_Commands.Command'(kind => Guiyom.Display_Commands.Quit));
      else
        append_command
          (self, new Guiyom.Display_Commands.Command'
             (kind => Guiyom.Display_Commands.Hide_Window,
              hide_window => (handle => Guiyom.NULL_WINDOW_HANDLE, others => <>)));
      end if;
    end loop;
    publish_control_commands_for_test (self);
  end queue_cleanup_commands_for_test;

  procedure saturate_next_creation_for_test (self : in out Context) is
    package Transfer renames Guiyom.Display_Commands.Channel.Transfer_Tester;
    saturated : Boolean;
  begin
    -- The fixture owns an undispatched borrowed host. Occupy ready and staging
    -- with actual inert commands: full staging alone can publish successfully.
    queue_cleanup_commands_for_test(self, 1, stopped => False);
    queue_cleanup_commands_for_test
      (self, Guiyom.Display_Commands.Channel.MAX_COMMANDS_PER_BUFFER,
       stopped => False);
    self.control_mutex.lock;
    begin
      saturated := Transfer.token_accounting_is_valid
        (self.control_producer, self.control_consumer) and then
        Transfer.ready_command_count(self.control_producer) = 1 and then
        Transfer.staged_command_count(self.control_producer) =
          Guiyom.Display_Commands.Channel.MAX_COMMANDS_PER_BUFFER and then
        Transfer.active_command_count(self.control_consumer) = 0;
    exception
      when others => self.control_mutex.unlock; raise;
    end;
    self.control_mutex.unlock;
    if not saturated then
      raise Program_Error with "Creation fixture requires exact ready/staging saturation";
    end if;
  end saturate_next_creation_for_test;

  procedure fail_next_control_wakeup_for_test (self : in out Context) is
  begin
    Guiyom.Display_Commands.Channel.Tester.fail_next_wakeup_signal(self.control_shared);
  end fail_next_control_wakeup_for_test;

  procedure fill_control_staging_for_test (self : in out Context) is
  begin
    self.control_mutex.lock;
    begin
      Guiyom.Display_Commands.Channel.Transfer_Tester.fill_staging_to_capacity
        (self.control_producer);
    exception
      when others =>
        self.control_mutex.unlock;
        raise;
    end;
    self.control_mutex.unlock;
  end fill_control_staging_for_test;

  procedure trigger_control_saturation_snapshot_for_test
    (self : in out Context)
  is
  begin
    fill_control_staging_for_test (self);
    append_command
      (self,
       new Guiyom.Display_Commands.Command'
         (kind => Guiyom.Display_Commands.Quit));
  end trigger_control_saturation_snapshot_for_test;

  function control_publication_is_pending_for_test
    (self : Context) return Boolean is
  begin
    return Guiyom.Display_Commands.Channel.has_pending (self.control_producer);
  end control_publication_is_pending_for_test;

  procedure take_control_command_for_test
    (self    : in out Context;
     command : out Guiyom.Display_Commands.Command_Access;
     found   : out Boolean)
  is
  begin
    Guiyom.Display_Commands.Channel.get
      (self.control_consumer, command, found);
  end take_control_command_for_test;

  function can_acquire_control_mutex
    (self         : in out Context;
     timeout_secs : Duration := 0.05) return Boolean is
  begin
    select
      self.control_mutex.lock;
      self.control_mutex.unlock;
      return True;
    or
      delay timeout_secs;
      return False;
    end select;
  end can_acquire_control_mutex;

  procedure fail_command_channel_wakeup_creation_once (self : in out Context) is
  begin
    Guiyom.Display_Commands.Channel.Tester
      .fail_wakeup_creation_once (self.control_shared);
  end fail_command_channel_wakeup_creation_once;

  function owns_default_runtime_for_test (self : Context) return Boolean is
  begin
    return self.owns_default_runtime;
  end owns_default_runtime_for_test;

  function runtime_lease_is_active_for_test (self : Context) return Boolean is
  begin
    return Guiyom.Runtime.is_active (self.runtime_lease);
  end runtime_lease_is_active_for_test;

  function get_renderer_factory_for_test (self : Context)
  return Guiyom.Renderer_Factory.Factory_Access is
    use type Guiyom.Renderer_Factory.Factory_Access;
    factory : Guiyom.Renderer_Factory.Factory_Access;
  begin
    if self.runtime_owner = null or else
      not Guiyom.Runtime.is_active(self.runtime_lease)
    then
      raise Program_Error with "Renderer test factory requires active Session Runtime";
    end if;
    factory := Guiyom.Renderer_Factory.from_provider
      (Guiyom.Runtime.get_graphics_provider(self.runtime_owner.all));
    if factory = null then
      raise Program_Error with "Session Runtime has no renderer factory";
    end if;
    return factory;
  end get_renderer_factory_for_test;

  function renderer_worker_start_count (self : Context) return Natural is
  begin
    return Guiyom.Renderer.Tester.worker_start_count (self.renderer);
  end renderer_worker_start_count;

  function renderer_worker_stop_count (self : Context) return Natural is
  begin
    return Guiyom.Renderer.Tester.worker_stop_count (self.renderer);
  end renderer_worker_stop_count;

  procedure dispatch_window_temporal_for_test
    (self : in out Context; identity : Guiyom.Window_Identity) is
  begin
    Guiyom.Session.Window_Registry.dispatch_temporal_target(self, identity);
  end dispatch_window_temporal_for_test;

  function request_window_temporal_opportunity_for_test
    (self     : in out Context;
     identity : Guiyom.Window_Identity) return Boolean is
  begin
    return request_window_temporal_opportunity (self, identity);
  end request_window_temporal_opportunity_for_test;

  function request_window_visual_opportunity_for_test
    (self     : in out Context;
     identity : Guiyom.Window_Identity) return Boolean is
  begin
    return request_window_visual_opportunity (self, identity);
  end request_window_visual_opportunity_for_test;

  function request_window_temporal_deadline_for_test
    (self     : in out Context;
     identity : Guiyom.Window_Identity;
     offset   : Duration) return Boolean is
  begin
    return request_window_temporal_deadline
      (self,
       identity,
       Ada.Real_Time.Clock + Ada.Real_Time.To_Time_Span (offset));
  end request_window_temporal_deadline_for_test;

  function same_window_registry_slot_for_test
    (left  : Guiyom.Window_Identity;
     right : Guiyom.Window_Identity) return Boolean is
  begin
    return Window_Registry.identity_index (left) /=
             Optional_Window_Registry_Index(0)
      and then
           Window_Registry.identity_index (left) =
             Window_Registry.identity_index (right);
  end same_window_registry_slot_for_test;

  function window_temporal_pending_for_test
    (self : in out Context) return Boolean is
  begin
    return has_window_temporal_pending (self);
  end window_temporal_pending_for_test;

  function window_visual_pending_for_test
    (self : in out Context) return Boolean
  is
    pending : Boolean;
  begin
    self.targeted_work_mutex.lock;
    begin
      pending := self.targeted_kind_count(Visual_Work) /= 0;
    exception
      when others =>
        self.targeted_work_mutex.unlock;
        raise;
    end;
    self.targeted_work_mutex.unlock;
    return pending;
  end window_visual_pending_for_test;

  function window_targeted_pending_count_for_test
    (self : in out Context) return Natural
  is
    count : Natural;
  begin
    self.targeted_work_mutex.lock;
    begin
      count := self.targeted_work_count;
    exception
      when others =>
        self.targeted_work_mutex.unlock;
        raise;
    end;
    self.targeted_work_mutex.unlock;
    return count;
  end window_targeted_pending_count_for_test;

  function make_window_identity_for_test
    (slot       : Positive;
     generation : Positive := 1) return Guiyom.Window_Identity
  is
  begin
    if slot > Guiyom.MAX_WINDOW_HANDLES then
      raise Constraint_Error with
        "Guiyom.Session.Tester: Window slot exceeds fixed registry bound";
    end if;

    return Window_Registry.make_identity
      (Window_Registry_Index(slot), Interfaces.Unsigned_32(generation));
  end make_window_identity_for_test;

  function window_identity_slot_for_test
    (identity : Guiyom.Window_Identity) return Natural is
  begin
    return Natural(Window_Registry.identity_index (identity));
  end window_identity_slot_for_test;

  function schedule_window_temporal_mailbox_for_test
    (self     : in out Context;
     identity : Guiyom.Window_Identity;
     offset   : Duration) return Boolean
  is
    accepted : Boolean := False;
  begin
    self.window_temporal_deadlines.schedule
      (identity,
       Ada.Real_Time.Time_First + Ada.Real_Time.To_Time_Span (offset),
       accepted);
    return accepted;
  end schedule_window_temporal_mailbox_for_test;

  procedure take_window_temporal_mailbox_due_for_test
    (self     : in out Context;
     now      : Duration;
     identity : out Guiyom.Window_Identity;
     found    : out Boolean) is
  begin
    self.window_temporal_deadlines.take_due
      (Ada.Real_Time.Time_First + Ada.Real_Time.To_Time_Span (now),
       identity,
       found);
  end take_window_temporal_mailbox_due_for_test;

  function window_temporal_deadline_count_for_test
    (self : in out Context) return Natural is
  begin
    return self.window_temporal_deadlines.pending_count;
  end window_temporal_deadline_count_for_test;

  function capacity_probe_quiet_for_test (self : in out Context) return Boolean
  is
    quiet : Boolean;
    display : Display_Access := null;
    use type Guiyom.Display_Channels.Bundle_Access;
    use type Guiyom.Protocol.Clipboard.Work_Kind;
  begin
    -- Sleeping is established before observing Session-owned debt. The sole
    -- producer is paused between completed opportunities; no new submit can
    -- invalidate it during the following separate mutex observations.
    if not Guiyom.Renderer.Tester.capacity_probe_worker_is_quiet_for_test
      (self.renderer) then return False; end if;
    -- No recovery/reset/snapshot/terminal work can publish from the next opportunity.
    -- pending_display_channels retains the live bound transport bundle;
    -- its presence is ownership, not queued publication debt.
    self.display_recovery_mutex.lock;
    begin
      display := self.conn;
      quiet := self.init_phase = Running and then not self.is_finalizing and then
        self.conn /= null and then not self.is_recovering and then
        self.display_recovery_task = null and then not self.recovery_tick_due and then
        not self.native_source_invalidated and then not self.native_input_reset_due and then
        not self.is_snapshot_pending and then not self.snapshot_retry_on_recovery_tick and then
        self.pending_display_channels /= null and then self.pending_terminal_destroy_count = 0;
    exception
      when others => self.display_recovery_mutex.unlock; raise;
    end;
    self.display_recovery_mutex.unlock;
    if not quiet then return False; end if;
    -- Backend snapshot may acquire its own receipt lock; DR is already released.
    -- Exact Display storage stays live under the serial fixture's Session owner.
    if display.get_terminal_failure.valid then return False; end if;
    -- No targeted visual/temporal turn can replace the filler dequeue.
    self.targeted_work_mutex.lock;
    begin
      quiet := self.targeted_work_count = 0;
    exception
      when others => self.targeted_work_mutex.unlock; raise;
    end;
    self.targeted_work_mutex.unlock;
    if not quiet then return False; end if;
    -- No timer task exists which could already have popped a deadline off-lock.
    self.window_temporal_deadline_task_mutex.lock;
    begin
      quiet := self.window_temporal_deadline_task = null;
    exception
      when others => self.window_temporal_deadline_task_mutex.unlock; raise;
    end;
    self.window_temporal_deadline_task_mutex.unlock;
    if not quiet then return False; end if;
    -- No pending cleanup can enqueue Destroy work during postprocessing.
    self.window_registry_mutex.lock;
    begin
      quiet := self.window_registry_state = Registry_Open and then
        self.cleanup_work_count = 0 and then self.waiting_cleanup_count = 0;
    exception
      when others => self.window_registry_mutex.unlock; raise;
    end;
    self.window_registry_mutex.unlock;
    if not quiet then return False; end if;
    -- No in-flight or rescheduled maintenance owner can notify later.
    self.maintenance_mutex.lock;
    begin
      quiet := not self.maintenance_operation_active and then
        not self.maintenance_reschedule_requested and then not self.maintenance_wakeup_pending;
    exception
      when others => self.maintenance_mutex.unlock; raise;
    end;
    self.maintenance_mutex.unlock;
    if not quiet then return False; end if;
    -- No GC drain or retained current callback is in flight.
    self.widget_gc.mutex.lock;
    begin
      quiet := not self.widget_gc.draining and then not self.widget_gc.faulted and then
        self.widget_gc.pending.is_empty and then self.widget_gc.processing_left = 0 and then
        self.widget_gc.current = null;
    exception
      when others => self.widget_gc.mutex.unlock; raise;
    end;
    self.widget_gc.mutex.unlock;
    if not quiet then return False; end if;
    -- No Clipboard completion/change callback or pending write can publish controls.
    self.clipboard_mutex.lock;
    begin
      quiet := self.clipboard_request_phase = Clipboard_No_Request and then
        self.clipboard_pending_write.kind = Guiyom.Protocol.Clipboard.No_Work and then
        not self.clipboard_changed_pending and then not self.clipboard_cancel_requested;
    exception
      when others => self.clipboard_mutex.unlock; raise;
    end;
    self.clipboard_mutex.unlock;
    if not quiet then return False; end if;
    -- No asynchronous blocking-work producer remains in this fixed menu fixture.
    self.blocking_work_mutex.lock;
    begin
      quiet := self.blocking_work_outstanding = 0 and then self.blocking_work_reserved = 0 and then
        self.blocking_work_frames = 0 and then self.blocking_work_waiting = 0 and then
        self.blocking_work_quarantined = 0 and then not self.blocking_work_failure_pending;
    exception
      when others => self.blocking_work_mutex.unlock; raise;
    end;
    self.blocking_work_mutex.unlock;
    if not quiet then return False; end if;
    if self.window_temporal_deadlines.pending_count /= 0 then return False; end if;
    -- The fixture also owns the paused consumer endpoint. This existing query
    -- checks staged/ready/active command counts and exact token accounting.
    return control_channel_is_empty_and_balanced_for_test(self);
  end capacity_probe_quiet_for_test;

  procedure saturate_event_queue_for_test
    (self      : in out Context;
     filler    : Guiyom.Events.Event;
     saturated : out Boolean;
     require_empty : Boolean := False)
  is
    discarded : Guiyom.Events.Event;
    found     : Boolean := False;
    success   : Boolean := False;
    status    : Clair.Status.Code;
  begin
    saturated := False;

    -- This fixture owns the Session dispatcher exclusively. Legacy mode
    -- replaces residual readiness. Strict mode refuses any residual event;
    -- its failed dequeue check is deliberately not a read-only observation.
    loop
      status := Guiyom.Events.Queue.dequeue (self.q_event, discarded, found);
      if status /= Clair.Status.OK then
        raise Program_Error with
          "Guiyom.Session.Tester: saturated fixture dequeue failed";
      end if;
      exit when not found;
      if require_empty then
        raise Program_Error with
          "Guiyom.Session.Tester: capacity probe queue was not empty";
      end if;
    end loop;

    for attempt in 1 .. Guiyom.MAX_EVENTS_PER_CYCLE * 8 loop
      status := Guiyom.Events.Queue.enqueue (self.q_event, filler, success);
      if status /= Clair.Status.OK then
        raise Program_Error with
          "Guiyom.Session.Tester: saturated fixture enqueue failed";
      end if;

      if not success then
        saturated := True;
        exit;
      end if;
    end loop;
  end saturate_event_queue_for_test;

  procedure enqueue_raw_event_for_test
    (self    : in out Context;
     event   : Guiyom.Events.Event;
     success : out Boolean)
  is
    status : Clair.Status.Code;
  begin
    status := Guiyom.Events.Queue.enqueue (self.q_event, event, success);
    if status /= Clair.Status.OK then
      raise Program_Error with
        "Guiyom.Session.Tester: raw event enqueue failed";
    end if;
  end enqueue_raw_event_for_test;

  procedure enqueue_delivered_event_for_test
    (self : in out Context; event : Guiyom.Events.Event;
     delivery : out Guiyom.Events.Queue.Delivery_Id)
  is
    status : Clair.Status.Code;
    success : Boolean;
  begin
    status := Guiyom.Events.Queue.enqueue
      (self.q_event, event, success, delivery);
    if status /= Clair.Status.OK or else not success then
      raise Program_Error with "Session Tester: delivery enqueue failed";
    end if;
  end enqueue_delivered_event_for_test;

  function event_delivery_completed_for_test
    (self : in out Context; delivery : Guiyom.Events.Queue.Delivery_Id)
    return Boolean is
  begin
    return Guiyom.Events.Queue.delivery_completed (self.q_event, delivery);
  end event_delivery_completed_for_test;

  procedure occupy_lifecycle_reservation_for_test (self : in out Context)
  is
    -- NULL ownership makes the blocker inert if a later drain reaches it.
    blocker : constant Guiyom.Events.Event :=
      (kind => Guiyom.Events.Window_Realized, others => <>);
    success : Boolean := False;
    status  : Clair.Status.Code;
  begin
    status := Guiyom.Events.Queue.enqueue_reserved
      (self.q_event, blocker, success);
    if status /= Clair.Status.OK then
      raise Program_Error with
        "Guiyom.Session.Tester: lifecycle reservation enqueue failed";
    end if;

    -- A failed reserved enqueue means physical capacity is already full.
    if not success then
      return;
    end if;
  end occupy_lifecycle_reservation_for_test;

  procedure dequeue_raw_event_for_test
    (self  : in out Context;
     event : out Guiyom.Events.Event;
     found : out Boolean)
  is
    status : Clair.Status.Code;
  begin
    status := Guiyom.Events.Queue.dequeue (self.q_event, event, found);
    if status /= Clair.Status.OK then
      raise Program_Error with
        "Guiyom.Session.Tester: raw event dequeue failed";
    end if;
  end dequeue_raw_event_for_test;

  function latest_event_sequence_for_test (self : Context)
  return Interfaces.Unsigned_64 is
  begin
    return self.latest_event_seq;
  end latest_event_sequence_for_test;

  function display_recovery_is_active (self : in out Context) return Boolean
  is
    result : Boolean;
  begin
    self.display_recovery_mutex.lock;
    begin
      result := self.is_recovering and then
        self.display_recovery_task /= null and then
        not self.display_recovery_task'terminated;
    exception
      when others =>
        self.display_recovery_mutex.unlock;
        raise;
    end;
    self.display_recovery_mutex.unlock;
    return result;
  end display_recovery_is_active;

  function has_live_display_recovery_task (self : in out Context) return Boolean
  is
    result : Boolean;
  begin
    self.display_recovery_mutex.lock;
    begin
      result := self.display_recovery_task /= null and then
        not self.display_recovery_task'terminated;
    exception
      when others =>
        self.display_recovery_mutex.unlock;
        raise;
    end;
    self.display_recovery_mutex.unlock;
    return result;
  end has_live_display_recovery_task;

  function wait_for_clipboard_completion_for_test
    (self : in out Context;
     request : Guiyom.Protocol.Clipboard.Request_Id;
     timeout : Duration := 5.0) return Boolean
  is
    use type Guiyom.Protocol.Clipboard.Request_Id;
    deadline : constant Ada.Real_Time.Time :=
      Ada.Real_Time.Clock + Ada.Real_Time.To_Time_Span (timeout);
    ready : Boolean;
  begin
    loop
      self.clipboard_mutex.lock;
      ready := request /= Guiyom.Protocol.Clipboard.NO_REQUEST_ID and then
        self.clipboard_request_id = request and then
        self.clipboard_request_phase = Clipboard_Completion_Pending;
      self.clipboard_mutex.unlock;
      if ready then
        return True;
      elsif Ada.Real_Time.Clock >= deadline then
        return False;
      end if;
      delay 0.001;
    end loop;
  end wait_for_clipboard_completion_for_test;

  procedure set_clipboard_next_request_for_test
    (self  : in out Context;
     value : Interfaces.Unsigned_64) is
  begin
    self.clipboard_mutex.lock;
    begin
      if self.clipboard_request_phase /= Clipboard_No_Request then
        raise Program_Error with
          "Guiyom.Session.Tester: Clipboard request is active";
      end if;
      self.clipboard_next_request :=
        Guiyom.Protocol.Clipboard.Request_Id(value);
    exception
      when others =>
        self.clipboard_mutex.unlock;
        raise;
    end;
    self.clipboard_mutex.unlock;
  end set_clipboard_next_request_for_test;

  function display_recovery_task_start_count (self : in out Context)
  return Natural is
  begin
    return Guiyom.Diagnostics.Tester
      .display_recovery_task_start_count (self.diagnostics);
  end display_recovery_task_start_count;

  function display_recovery_attempt_count (self : in out Context)
  return Natural is
  begin
    return Guiyom.Diagnostics.Tester
      .display_recovery_attempt_count (self.diagnostics);
  end display_recovery_attempt_count;

  function display_recovery_timeout_count_for_test (self : in out Context)
  return Natural is
    value : Natural;
  begin
    self.display_recovery_mutex.lock;
    value := self.recovery_tick_timeout_count_for_test;
    self.display_recovery_mutex.unlock;
    return value;
  end display_recovery_timeout_count_for_test;

  procedure terminate_display_recovery_task (self : in out Context) is
    owned : Display_Recovery_Task_Access;
  begin
    -- The recovery task's periodic publication itself takes this mutex.
    -- Never rendezvous with its stop entry while holding that lock. This
    -- test-only fixture requires a quiescent Session finalization boundary.
    self.display_recovery_mutex.lock;
    owned := self.display_recovery_task;
    self.display_recovery_mutex.unlock;

    if owned /= null and then not owned'terminated then
      owned.stop;
    end if;
    while owned /= null and then not owned'terminated loop
      delay 0.001;
    end loop;
  end terminate_display_recovery_task;

  procedure fail_display_creation_after_channels_once (self : in out Context) is
  begin
    Guiyom.Diagnostics.Tester.fail_display_creation_after_channels
      (self.diagnostics);
  end fail_display_creation_after_channels_once;

  function drain_request_focus_count (self : in out Context) return Natural
  is
    cmd   : Guiyom.Display_Commands.Command_Access;
    found : Boolean;
    count : Natural := 0;
  begin
    Guiyom.Display_Commands.Channel.publish (self.control_producer);

    loop
      Guiyom.Display_Commands.Channel.get (self.control_consumer, cmd, found);
      exit when not found;

      if cmd /= null then
        if cmd.kind = Guiyom.Display_Commands.Request_Focus then
          count := count + 1;
        end if;

        Guiyom.Display_Commands.release (cmd);
      end if;
    end loop;

    return count;
  end drain_request_focus_count;

  function drain_snapshot_recovery_z_order_is_sequential (self : in out Context)
  return Boolean
  is
    cmd    : Guiyom.Display_Commands.Command_Access;
    found  : Boolean;
    result : Boolean := False;
  begin
    Guiyom.Display_Commands.Channel.publish (self.control_producer);

    loop
      Guiyom.Display_Commands.Channel.get (self.control_consumer, cmd, found);
      exit when not found;

      if cmd /= null then
        if cmd.kind = Guiyom.Display_Commands.Snapshot_Recovery then
          declare
            snapshot : Guiyom.Snapshot.System_Snapshot renames
              cmd.system_snapshot;
          begin
            result := snapshot.count >= 2;

            if result then
              for i in 1 .. snapshot.count loop
                if snapshot.windows(i).z_order /= Integer(i) then
                  result := False;
                  exit;
                end if;
              end loop;
            end if;
          end;
        end if;

        Guiyom.Display_Commands.release (cmd);
      end if;
    end loop;

    return result;
  end drain_snapshot_recovery_z_order_is_sequential;

  function drain_snapshot_recovery_matches_two_window_order
    (self   : in out Context;
     bottom : Guiyom.Widget.Window.Handle;
     top    : Guiyom.Widget.Window.Handle)
  return Boolean
  is
    bottom_window : Guiyom.Widget.Window.Handle := bottom;
    top_window    : Guiyom.Widget.Window.Handle := top;
    bottom_handle : Guiyom.Window_Handle;
    top_handle    : Guiyom.Window_Handle;
    cmd           : Guiyom.Display_Commands.Command_Access;
    found         : Boolean;
    result        : Boolean := False;
  begin
    if bottom.is_null or else top.is_null then
      return False;
    end if;

    bottom_handle := bottom_window.get_handle;
    top_handle    := top_window.get_handle;

    Guiyom.Display_Commands.Channel.publish (self.control_producer);

    loop
      Guiyom.Display_Commands.Channel.get (self.control_consumer, cmd, found);
      exit when not found;

      if cmd /= null then
        if cmd.kind = Guiyom.Display_Commands.Snapshot_Recovery then
          declare
            snapshot : Guiyom.Snapshot.System_Snapshot renames
              cmd.system_snapshot;
          begin
            result :=
              snapshot.count = 2 and then
              snapshot.windows(1).handle = bottom_handle and then
              snapshot.windows(1).z_order = 1 and then
              snapshot.windows(2).handle = top_handle and then
              snapshot.windows(2).z_order = 2;
          end;
        end if;

        Guiyom.Display_Commands.release (cmd);
      end if;
    end loop;

    return result;
  end drain_snapshot_recovery_matches_two_window_order;

  function z_order_is_valid (self : in out Context) return Boolean
  is
    result : Boolean;
  begin
    self.z_mutex.lock;
    begin
      result := z_order_is_valid_locked (self);
    exception
      when others =>
        self.z_mutex.unlock;
        raise;
    end;
    self.z_mutex.unlock;

    return result;
  end z_order_is_valid;

  function z_order_window_count (self : in out Context) return Natural
  is
    result : Natural;
  begin
    self.z_mutex.lock;
    begin
      result := z_order_window_count_locked (self);
    exception
      when others =>
        self.z_mutex.unlock;
        raise;
    end;
    self.z_mutex.unlock;

    return result;
  end z_order_window_count;

  function z_order_top_is
    (self : in out Context;
     win  : Guiyom.Widget.Window.Handle) return Boolean
  is
    result : Boolean;
  begin
    self.z_mutex.lock;
    result := self.z_top = Guiyom.Widget.Window.Tester.identity_for_test (win);
    self.z_mutex.unlock;
    return result;
  exception
    when others =>
      self.z_mutex.unlock;
      raise;
  end z_order_top_is;

  function z_order_bottom_is
    (self : in out Context;
     win  : Guiyom.Widget.Window.Handle) return Boolean
  is
    result : Boolean;
  begin
    self.z_mutex.lock;
    result :=
      self.z_bottom = Guiyom.Widget.Window.Tester.identity_for_test (win);
    self.z_mutex.unlock;
    return result;
  exception
    when others =>
      self.z_mutex.unlock;
      raise;
  end z_order_bottom_is;

  function z_order_contains
    (self : in out Context;
     win  : Guiyom.Widget.Window.Handle) return Boolean
  is
    result : Boolean;
  begin
    self.z_mutex.lock;
    result := z_order_contains_locked (self, win);
    self.z_mutex.unlock;
    return result;
  exception
    when others =>
      self.z_mutex.unlock;
      raise;
  end z_order_contains;

  procedure register_window_again_for_test
    (self : in out Context;
     win  : Guiyom.Widget.Window.Handle)
  is
    object : Guiyom.Widget.Widget_Access :=
      Guiyom.Widget.Window.Tester.retain_widget_for_test (win);
  begin
    Guiyom.Session.Widget_Bridge.register_window
      (self,
       Guiyom.Widget.Window.Tester.identity_for_test (win),
       object);
    declare
      retained : constant Guiyom.Widget.Widget_Access := object;
    begin
      object := null;
      Guiyom.Widget.release_live (retained);
    end;
  exception
    when others =>
      if object /= null then
        Guiyom.Widget.release_live (object);
      end if;
      raise;
  end register_window_again_for_test;

  procedure unregister_window_for_test
    (self : in out Context;
     win  : Guiyom.Widget.Window.Handle)
  is
    object : Guiyom.Widget.Widget_Access :=
      Guiyom.Widget.Window.Tester.retain_widget_for_test (win);
  begin
    Guiyom.Session.Widget_Bridge.unregister_window
      (self,
       Guiyom.Widget.Window.Tester.identity_for_test (win),
       object);
    declare
      retained : constant Guiyom.Widget.Widget_Access := object;
    begin
      object := null;
      Guiyom.Widget.release_live (retained);
    end;
  exception
    when others =>
      if object /= null then
        Guiyom.Widget.release_live (object);
      end if;
      raise;
  end unregister_window_for_test;

  procedure lock_z_order_for_test (self : in out Context) is
  begin
    self.z_mutex.lock;
  end lock_z_order_for_test;

  procedure unlock_z_order_for_test (self : in out Context) is
  begin
    self.z_mutex.unlock;
  end unlock_z_order_for_test;

  procedure destroy_before_next_z_order_dispatch
    (self : in out Context;
     win  : Guiyom.Widget.Window.Handle) is
  begin
    self.z_dispatch_race_target_for_test :=
      Guiyom.Widget.Window.Tester.identity_for_test (win);
  end destroy_before_next_z_order_dispatch;

  function deferred_window_reclaim_count (self : Context) return Natural is
  begin
    return self.deferred_window_reclaim_count_for_test;
  end deferred_window_reclaim_count;

  function completed_window_reclaim_count (self : Context) return Natural is
  begin
    return self.completed_window_reclaim_count_for_test;
  end completed_window_reclaim_count;

  procedure clear_z_order_for_test (self : in out Context) is
  begin
    self.z_mutex.lock;
    begin
      self.z_bottom     := Guiyom.NULL_WINDOW_IDENTITY;
      self.z_top        := Guiyom.NULL_WINDOW_IDENTITY;
      self.modal_target := Guiyom.NULL_WINDOW_IDENTITY;
      self.z_below      := [others => Guiyom.NULL_WINDOW_IDENTITY];
      self.z_above      := [others => Guiyom.NULL_WINDOW_IDENTITY];
      self.z_linked     := [others => False];
    exception
      when others =>
        self.z_mutex.unlock;
        raise;
    end;
    self.z_mutex.unlock;
  end clear_z_order_for_test;


  function widget_gc_occurrences_locked_for_test
    (self : Widget_GC_Context; target : Guiyom.Widget.Widget_Access)
    return Natural
  is
    count : Natural := 0;
  begin
    if target = null then
      return 0;
    end if;
    for item of self.pending loop
      if item = target then count := count + 1; end if;
    end loop;
    if self.processing_left /= 0 then
      for index in self.processing_next ..
        self.processing_next + (self.processing_left - 1)
      loop
        if self.processing.element(index) = target then
          count := count + 1;
        end if;
      end loop;
    end if;
    if self.current = target then count := count + 1; end if;
    return count;
  end widget_gc_occurrences_locked_for_test;

  procedure capture_widget_gc_batch_for_test
    (self : in out Context; snapshot : out GC_Batch_Snapshot) is
  begin
    self.widget_gc.mutex.lock;
    begin
      if self.widget_gc.draining then
        raise Program_Error with "Session.Tester: GC snapshot requires an inactive drain";
      end if;
      snapshot :=
        (pending_count => Natural(self.widget_gc.pending.length),
         processing_count => self.widget_gc.processing_left,
         current_target => self.widget_gc.current,
         current_consumed => self.widget_gc.current_consumed,
         drain_active => self.widget_gc.draining,
         faulted => self.widget_gc.faulted);
    exception
      when others => self.widget_gc.mutex.unlock; raise;
    end;
    self.widget_gc.mutex.unlock;
  end capture_widget_gc_batch_for_test;

  procedure require_injected_gc_current_locked_for_test
    (self : Widget_GC_Context;
     target : Guiyom.Widget.Widget_Access) is
  begin
    if target = null or else self.draining or else not self.faulted or else
       self.current /= target or else self.current_consumed or else
       self.failure_for_test /= No_GC_Failure or else
       widget_gc_occurrences_locked_for_test(self, target) /= 1 or else
       Ada.Exceptions.Exception_Identity(self.failure) /= Program_Error'Identity or else
       Ada.Exceptions.Exception_Message(self.failure) /=
         "Guiyom.Session: injected pre-append reclaim failure"
    then
      raise Program_Error with "Session.Tester: injected GC fault identity mismatch";
    end if;
  end require_injected_gc_current_locked_for_test;

  procedure require_injected_gc_storage_for_test
    (self : in out Context;
     target : not null Guiyom.Widget.Widget_Access;
     state : out Guiyom.Widget.Scroll.Tester.Ownership_Snapshot) is
  begin
    -- Never hold Session's mutex while acquiring Widget authority. The
    -- fixture contract excludes concurrent drains, teardown, and recovery.
    state := Guiyom.Widget.Scroll.Tester.ownership(target);
    if state.active_refs /= 1 or else state.reclaim_holds /= 1 or else
       state.publication_refs /= 0 or else state.lease_pins /= 0 or else
       not state.destroyed or else not state.reclaim_requested or else
       not state.reclaim_queued or else not state.boundary_live or else
       Guiyom.Widget.Tester.gc_owner_address_for_test(target.all) /= self'Address
    then
      raise Program_Error with "Session.Tester: injected GC fault storage mismatch";
    end if;
  end require_injected_gc_storage_for_test;

  procedure capture_widget_gc_fault_for_test
    (self : in out Context;
     target : not null Guiyom.Widget.Widget_Access;
     receipt : in out GC_Fault_Receipt)
  is
    state : Guiyom.Widget.Scroll.Tester.Ownership_Snapshot;
  begin
    if receipt.session_address /= System.Null_Address or else receipt.target /= null then
      raise Program_Error with "Session.Tester: GC fault receipt already owned";
    end if;
    self.widget_gc.mutex.lock;
    begin
      require_injected_gc_current_locked_for_test(self.widget_gc, target);
    exception
      when others => self.widget_gc.mutex.unlock; raise;
    end;
    self.widget_gc.mutex.unlock;
    require_injected_gc_storage_for_test(self, target, state);
    self.widget_gc.mutex.lock;
    begin
      require_injected_gc_current_locked_for_test(self.widget_gc, target);
      Ada.Exceptions.Save_Occurrence(receipt.failure, self.widget_gc.failure);
      receipt.target := target;
      receipt.generation := state.generation;
      receipt.session_address := self'Address;
    exception
      when others => self.widget_gc.mutex.unlock; raise;
    end;
    self.widget_gc.mutex.unlock;
  end capture_widget_gc_fault_for_test;

  procedure recover_widget_gc_fault_for_test
    (self : in out Context; receipt : in out GC_Fault_Receipt)
  is
    state : Guiyom.Widget.Scroll.Tester.Ownership_Snapshot;
  begin
    if receipt.session_address /= self'Address or else receipt.target = null then
      raise Program_Error with "Session.Tester: stale GC fault receipt";
    end if;
    -- Establish retained storage before dereferencing the saved target.
    self.widget_gc.mutex.lock;
    begin
      require_injected_gc_current_locked_for_test(self.widget_gc, receipt.target);
      if Ada.Exceptions.Exception_Information(self.widget_gc.failure) /=
         Ada.Exceptions.Exception_Information(receipt.failure)
      then
        raise Program_Error with "Session.Tester: injected GC occurrence changed";
      end if;
    exception
      when others => self.widget_gc.mutex.unlock; raise;
    end;
    self.widget_gc.mutex.unlock;
    require_injected_gc_storage_for_test(self, receipt.target, state);
    if state.generation /= receipt.generation then
      raise Program_Error with "Session.Tester: injected GC generation changed";
    end if;
    self.widget_gc.mutex.lock;
    begin
      require_injected_gc_current_locked_for_test(self.widget_gc, receipt.target);
      if Ada.Exceptions.Exception_Information(self.widget_gc.failure) /=
         Ada.Exceptions.Exception_Information(receipt.failure)
      then
        raise Program_Error with "Session.Tester: injected GC occurrence changed";
      end if;
      Ada.Exceptions.Save_Occurrence
        (self.widget_gc.failure, Ada.Exceptions.Null_Occurrence);
      self.widget_gc.faulted := False;
      -- This receipt is single-use. No queue/current/hold transition occurs.
      receipt.session_address := System.Null_Address;
      receipt.target := null;
      receipt.generation := 0;
    exception
      when others => self.widget_gc.mutex.unlock; raise;
    end;
    self.widget_gc.mutex.unlock;
  end recover_widget_gc_fault_for_test;

  procedure set_gc_enqueue_failure_for_test
    (self : in out Context; failure : GC_Enqueue_Failure) is
  begin
    self.widget_gc.mutex.lock;
    if failure /= No_GC_Enqueue_Failure and then
       self.widget_gc.failure_for_test /= No_GC_Failure
    then
      self.widget_gc.mutex.unlock;
      raise Program_Error with "Session.Tester: GC enqueue fault is already armed";
    end if;
    self.widget_gc.failure_for_test :=
      (case failure is
         when No_GC_Enqueue_Failure => No_GC_Failure,
         when Before_GC_Append => Guiyom.Session.Before_GC_Append,
         when After_GC_Transfer => Guiyom.Session.After_GC_Transfer);
    self.widget_gc.mutex.unlock;
  end set_gc_enqueue_failure_for_test;

  procedure process_widget_gc_for_test (self : in out Context) is
  begin
    Guiyom.Session.process_widget_gc_for_test (self);
  end process_widget_gc_for_test;

  function pending_widget_gc_count (self : in out Context) return Natural is
  begin
    return Guiyom.Session.widget_gc_pending_count_for_test (self);
  end pending_widget_gc_count;


  function pending_terminal_destroy_count (self : in out Context) return Natural
  is
    result : Natural;
  begin
    self.display_recovery_mutex.lock;
    begin
      result := self.pending_terminal_destroy_count;
    exception
      when others =>
        self.display_recovery_mutex.unlock;
        raise;
    end;
    self.display_recovery_mutex.unlock;
    return result;
  end pending_terminal_destroy_count;

  procedure seed_pending_terminal_destroy_for_test
    (self     : in out Context;
     handle   : Guiyom.Window_Handle;
     revision : Guiyom.Protocol.Window_Control.Control_Revision)
  is
    free_index : Optional_Window_Registry_Index := 0;
    current    : Optional_Window_Registry_Index;
    schedule   : Interfaces.Unsigned_64;
  begin
    if handle = Guiyom.NULL_WINDOW_HANDLE then
      raise Program_Error with "test Pending destroy requires a non-null " &
                               "handle";
    end if;

    self.display_recovery_mutex.lock;
    begin
      current := self.pending_terminal_ready_head;
      while current /= 0 loop
        declare
          item : Pending_Terminal_Destroy_Entry renames
            self.pending_terminal_destroy(Window_Registry_Index(current));
        begin
          if item.handle = handle and then item.revision = revision then
            self.display_recovery_mutex.unlock;
            return;
          end if;
          current := item.next_ready;
        end;
      end loop;

      free_index := self.pending_terminal_free_head;
      if free_index = 0 then
        raise Storage_Error with "test Pending destroy table is full";
      end if;
      if self.next_pending_terminal_schedule_id = 0 or else
         self.next_pending_terminal_schedule_id = Interfaces.Unsigned_64'last
      then
        raise Storage_Error with "test Pending destroy schedule exhausted";
      end if;

      schedule                               :=
        self.next_pending_terminal_schedule_id;
      self.next_pending_terminal_schedule_id := schedule + 1;
      declare
        item : Pending_Terminal_Destroy_Entry renames
          self.pending_terminal_destroy(Window_Registry_Index(free_index));
      begin
        self.pending_terminal_free_head := item.next_free;
        item                            :=
          (state       => Guiyom.Protocol.Window_Lifecycle.Pending,
           origin      => Guiyom.NULL_WINDOW_IDENTITY,
           handle      => handle,
           revision    => revision,
           schedule_id => schedule,
           next_ready  => 0,
           next_free   => 0);
      end;

      if self.pending_terminal_ready_tail = 0 then
        self.pending_terminal_ready_head := free_index;
      else
        self.pending_terminal_destroy
          (Window_Registry_Index(self.pending_terminal_ready_tail))
            .next_ready := free_index;
      end if;
      self.pending_terminal_ready_tail    := free_index;
      self.pending_terminal_destroy_count :=
        self.pending_terminal_destroy_count + 1;
    exception
      when others =>
        self.display_recovery_mutex.unlock;
        raise;
    end;
    self.display_recovery_mutex.unlock;
  end seed_pending_terminal_destroy_for_test;

  procedure retry_pending_terminal_destroys_for_test (self : in out Context) is
  begin
    Guiyom.Session.Window_Registry.retry_pending_terminal_destroys (self);
  end retry_pending_terminal_destroys_for_test;

  function control_ingress_is_open_for_test (self : Context) return Boolean is
  begin
    return self.control_ingress_open;
  end control_ingress_is_open_for_test;

  procedure set_control_ingress_open_for_test
    (self : in out Context;
     state : Boolean) is
  begin
    self.control_mutex.lock;
    self.control_ingress_open := state;
    self.control_mutex.unlock;
  exception
    when others =>
      self.control_mutex.unlock;
      raise;
  end set_control_ingress_open_for_test;

  procedure fill_pending_terminal_destroy_table_for_test (self : in out Context)
  is
  begin
    self.display_recovery_mutex.lock;
    begin
      for index in self.pending_terminal_destroy'range loop
        self.pending_terminal_destroy(index) :=
          (state       => Guiyom.Protocol.Window_Lifecycle.Pending,
           origin      => Guiyom.NULL_WINDOW_IDENTITY,
           handle      => Guiyom.Window_Handle
             (Interfaces.Shift_Left (Interfaces.Unsigned_64(1), 32) or
              Interfaces.Unsigned_64(index)),
           revision    =>
             Guiyom.Protocol.Window_Control.INITIAL_CONTROL_REVISION,
           schedule_id => Interfaces.Unsigned_64(index),
           next_ready  =>
             (if index = self.pending_terminal_destroy'last
              then 0 else Optional_Window_Registry_Index(index + 1)),
           next_free   => 0);
      end loop;
      self.pending_terminal_free_head  := 0;
      self.pending_terminal_ready_head := 1;
      self.pending_terminal_ready_tail :=
        Optional_Window_Registry_Index(self.pending_terminal_destroy'last);
      self.pending_terminal_destroy_count    := Guiyom.MAX_WINDOW_HANDLES;
      self.next_pending_terminal_schedule_id :=
        Interfaces.Unsigned_64(Guiyom.MAX_WINDOW_HANDLES) + 1;
    exception
      when others =>
        self.display_recovery_mutex.unlock;
        raise;
    end;
    self.display_recovery_mutex.unlock;
  end fill_pending_terminal_destroy_table_for_test;

  procedure clear_pending_terminal_destroys_for_test (self : in out Context) is
  begin
    self.display_recovery_mutex.lock;
    begin
      self.pending_terminal_destroy := [others => (others => <>)];
      for index in self.pending_terminal_destroy'range loop
        self.pending_terminal_destroy(index).next_free :=
          (if index = self.pending_terminal_destroy'last
           then 0 else Optional_Window_Registry_Index(index + 1));
      end loop;
      self.pending_terminal_free_head        := 1;
      self.pending_terminal_ready_head       := 0;
      self.pending_terminal_ready_tail       := 0;
      self.pending_terminal_destroy_count    := 0;
      self.next_pending_terminal_schedule_id := 1;
    exception
      when others =>
        self.display_recovery_mutex.unlock;
        raise;
    end;
    self.display_recovery_mutex.unlock;
  end clear_pending_terminal_destroys_for_test;

  function get_display_for_test (self : in out Context)
  return access Guiyom.Display.Context'class is
  begin
    return Guiyom.Session.get_display (self);
  end get_display_for_test;

  function display_instance_is_absent_for_test
    (self : in out Context) return Boolean
  is
    absent : Boolean;
  begin
    self.display_recovery_mutex.lock;
    begin
      absent := self.conn = null;
    exception
      when others =>
        self.display_recovery_mutex.unlock;
        raise;
    end;
    self.display_recovery_mutex.unlock;
    return absent;
  end display_instance_is_absent_for_test;

  procedure process_event_queue_opportunity_for_test (self : in out Context) is
  begin
    Guiyom.Session.process_event_queue_opportunity (self);
  end process_event_queue_opportunity_for_test;

  procedure process_system_error_for_test (self : in out Context) is
  begin
    process_system_error (self);
  end process_system_error_for_test;

  procedure pause_next_cleanup_wait_for_test (self : in out Context) is
  begin
    self.cleanup_wait_paused_for_test := False;
    self.pause_cleanup_wait_for_test := True;
  end pause_next_cleanup_wait_for_test;
  function wait_for_cleanup_wait_pause_for_test (self : Context; timeout_secs : Duration := 1.0) return Boolean is
  begin
    for attempt in 1 .. Natural(timeout_secs / 0.001) loop
      if self.cleanup_wait_paused_for_test then return True; end if;
      delay 0.001;
    end loop;
    return self.cleanup_wait_paused_for_test;
  end wait_for_cleanup_wait_pause_for_test;
  procedure resume_cleanup_wait_for_test (self : in out Context) is
  begin
    self.pause_cleanup_wait_for_test := False;
  end resume_cleanup_wait_for_test;

  function cleanup_rearm_required_for_test (self : in out Context) return Boolean is
  begin
    return Window_Registry.maintenance_rearm_required (self);
  end cleanup_rearm_required_for_test;
  procedure notify_cleanup_progress_for_test
    (self : in out Context; identity : Guiyom.Window_Identity; claim_id : Interfaces.Unsigned_64) is
  begin
    Window_Registry.notify_cleanup_progress
      (Guiyom.Session.to_address (self'Unchecked_Access), identity, claim_id);
  end notify_cleanup_progress_for_test;

  procedure process_maintenance_opportunity_for_test (self : in out Context) is
  begin
    Guiyom.Session.process_maintenance_opportunity (self);
  end process_maintenance_opportunity_for_test;

  function blocking_credit_generation_order_for_test (self : in out Context) return Boolean is
    index : constant Window_Targeted_Work_Node_Index := Guiyom.MAX_WINDOW_HANDLES + 1;
    old_id : constant Guiyom.Window_Identity :=
      Guiyom.Window_Identity(Interfaces.Shift_Left(Interfaces.Unsigned_64(1), 32) or 1);
    type Successor_Array is array (1 .. 2) of Guiyom.Window_Identity;
    successors : constant Successor_Array :=
      [Guiyom.Window_Identity(Interfaces.Shift_Left(Interfaces.Unsigned_64(16#8000_0001#), 32) or 1),
       Guiyom.Window_Identity(Interfaces.Shift_Left(Interfaces.Unsigned_64(16#FFFF_FFFE#), 32) or 1)];
    old_credit, new_credit : aliased Boolean := False;
    closed : Boolean;
    identity : Guiyom.Window_Identity;
    kind : Window_Targeted_Work_Kind;
    procedure require (value : Boolean) is
    begin
      if not value then raise Program_Error with "generation credit/hint fixture failed"; end if;
    end require;
    procedure reset_fixture is
    begin
      settle_window_blocking_credit(self, old_credit'Access);
      settle_window_blocking_credit(self, new_credit'Access);
      cancel_window_blocking_credit(self, old_id);
      for successor of successors loop cancel_window_blocking_credit(self, successor); end loop;
      for ignored in 1 .. 3 loop
        pragma Unreferenced(ignored);
        exit when not take_window_targeted_pending(self, kind, identity);
      end loop;
      self.blocking_work_mutex.lock;
      self.targeted_work(index).blocking_credit_identity := Guiyom.NULL_WINDOW_IDENTITY;
      self.blocking_work_mutex.unlock;
    end reset_fixture;
  begin
    -- Fresh initialized Session, before any real Window exists. Synthetic
    -- same-slot values exercise reservation -> hint -> pop, never Registry
    -- dispatch or a fabricated Window object.
    require(self.window_registry(1).object = null and then self.targeted_work_count = 0);
    for successor of successors loop
      require(request_window_blocking_credit(self, old_id));
      require(take_window_targeted_pending(self, kind, identity));
      require(kind = Visual_Work and then identity = old_id);
      claim_window_blocking_credit(self, old_id, old_credit'Access, closed);
      require(old_credit and then not closed);
      require(request_window_visual_opportunity(self, old_id));
      require(request_window_blocking_credit(self, successor));
      require(request_window_visual_opportunity(self, old_id));
      -- Returning an old frame must preserve both the newer reservation and
      -- the newer queued identity, even after an older delayed hint.
      settle_window_blocking_credit(self, old_credit'Access);
      require(self.targeted_work(index).blocking_credit_identity = successor and then
        self.targeted_work(index).blocking_credit_state = Reserved_Blocking_Credit);
      require(take_window_targeted_pending(self, kind, identity));
      require(kind = Visual_Work and then identity = successor);
      claim_window_blocking_credit(self, successor, new_credit'Access, closed);
      require(new_credit and then not closed);
      settle_window_blocking_credit(self, new_credit'Access);
      require(not request_window_blocking_credit(self, old_id));
      require(self.blocking_work_reserved = 0 and then self.blocking_work_frames = 0);
      reset_fixture;
    end loop;
    return True;
  exception
    when others => reset_fixture; return False;
  end blocking_credit_generation_order_for_test;

  procedure set_blocking_work_after_settle_hook_for_test
    (self : in out Context; hook : Blocking_Work_After_Settle_Hook) is
  begin
    self.blocking_work_mutex.lock;
    self.blocking_work_after_settle_for_test := Blocking_Work_Settled_Test_Hook(hook);
    self.blocking_work_mutex.unlock;
  end set_blocking_work_after_settle_hook_for_test;

  procedure blocking_credit_counts_for_test
    (self : in out Context; outstanding, reserved, frames, waiting : out Natural)
  is
    node_reserved, node_waiting, linked : Natural := 0;
    previous : Optional_Window_Targeted_Work_Node_Index := 0;
    cursor : Optional_Window_Targeted_Work_Node_Index;
  begin
    self.blocking_work_mutex.lock;
    begin
      outstanding := self.blocking_work_outstanding;
      reserved := self.blocking_work_reserved;
      frames := self.blocking_work_frames;
      waiting := self.blocking_work_waiting;
      for node of self.targeted_work loop
        case node.blocking_credit_state is
          when No_Blocking_Credit =>
            if node.blocking_credit_previous /= 0 or else node.blocking_credit_next /= 0 then
              raise Program_Error with "test: detached credit node remained linked";
            end if;
          when Waiting_Blocking_Credit => node_waiting := node_waiting + 1;
          when Reserved_Blocking_Credit => node_reserved := node_reserved + 1;
        end case;
      end loop;
      cursor := self.blocking_credit_head;
      while cursor /= 0 loop
        linked := linked + 1;
        if linked > Guiyom.MAX_WINDOW_HANDLES then
          raise Program_Error with "test: cyclic credit FIFO";
        end if;
        declare
          node : Window_Targeted_Work_Entry renames
            self.targeted_work(Window_Targeted_Work_Node_Index(cursor));
        begin
          if node.blocking_credit_state = No_Blocking_Credit or else
             node.blocking_credit_previous /= previous
          then raise Program_Error with "test: inconsistent credit links"; end if;
          previous := cursor;
          cursor := node.blocking_credit_next;
        end;
      end loop;
      if previous /= self.blocking_credit_tail or else
         linked /= node_reserved + node_waiting or else waiting /= node_waiting or else
         reserved /= node_reserved + frames or else
         outstanding + reserved > BLOCKING_WORK_CAPACITY
      then raise Program_Error with "test: blocking credit conservation failed"; end if;
    exception when others => self.blocking_work_mutex.unlock; raise; end;
    self.blocking_work_mutex.unlock;
  end blocking_credit_counts_for_test;

  function window_credit_is_reserved_for_test
    (self : in out Context; identity : Guiyom.Window_Identity) return Boolean
  is
    result : Boolean := False;
  begin
    self.blocking_work_mutex.lock;
    begin
      for node of self.targeted_work loop
        if node.blocking_credit_identity = identity and then
           node.blocking_credit_state = Reserved_Blocking_Credit
        then result := True; exit; end if;
      end loop;
    exception when others => self.blocking_work_mutex.unlock; raise; end;
    self.blocking_work_mutex.unlock;
    return result;
  end window_credit_is_reserved_for_test;

  procedure claim_window_credit_for_test
    (self : in out Context; identity : Guiyom.Window_Identity;
     credit : not null access Boolean; blocking_closed : out Boolean) is
  begin
    claim_window_blocking_credit(self, identity, credit, blocking_closed);
  end claim_window_credit_for_test;

  procedure return_window_credit_for_test
    (self : in out Context; credit : not null access Boolean) is
  begin
    settle_window_blocking_credit(self, credit);
  end return_window_credit_for_test;

  procedure close_blocking_admission_for_test (self : in out Context) is
  begin
    close_blocking_work_admission(self);
  end close_blocking_admission_for_test;

  function blocking_completed_count_for_test (self : in out Context) return Natural is
    result : Natural := 0;
  begin
    self.blocking_work_mutex.lock;
    begin
      if self.blocking_worker_pool_initialized then
        result := Blocking_Workers.completed_count(self.blocking_worker_pool);
      end if;
    exception when others => self.blocking_work_mutex.unlock; raise; end;
    self.blocking_work_mutex.unlock;
    return result;
  end blocking_completed_count_for_test;

  function blocking_failure_pending_for_test (self : in out Context) return Boolean is
    result : Boolean;
  begin
    self.blocking_work_mutex.lock;
    result := self.blocking_work_failure_pending;
    self.blocking_work_mutex.unlock;
    return result;
  end blocking_failure_pending_for_test;

  procedure set_finalize_retryable_pause_for_test (self : in out Context; paused : Boolean) is
  begin
    self.pause_finalize_retryable_for_test := paused;
  end set_finalize_retryable_pause_for_test;

  function finalize_retryable_is_paused_for_test (self : Context) return Boolean is
    (self.finalize_retryable_paused_for_test);

  function blocking_credit_index_for_test (identity : Guiyom.Window_Identity) return Natural is
    (Window_Registry.identity_index(identity));

  function blocking_work_is_idle_for_test (self : in out Context)
  return Boolean
  is
    result : Boolean;
  begin
    self.blocking_work_mutex.lock;
    begin
      result := not self.blocking_worker_pool_initialized or else
        Blocking_Workers.is_idle (self.blocking_worker_pool);
    exception
      when others =>
        self.blocking_work_mutex.unlock;
        raise;
    end;
    self.blocking_work_mutex.unlock;
    return result;
  end blocking_work_is_idle_for_test;

  function blocking_work_outstanding_for_test (self : in out Context) return Natural is
    count : Natural;
    failed : Boolean := False;
  begin
    self.blocking_work_mutex.lock;
    begin
      drain_blocking_work_locked (self, failed);
      count := self.blocking_work_outstanding;
      if failed then
        raise Program_Error with "Blocking work fixture observed a callback failure";
      end if;
    exception
      when others => self.blocking_work_mutex.unlock; raise;
    end;
    self.blocking_work_mutex.unlock;
    return count;
  end blocking_work_outstanding_for_test;

  function blocking_work_is_accepting_for_test (self : in out Context)
  return Boolean
  is
    result : Boolean;
  begin
    self.blocking_work_mutex.lock;
    begin
      result := self.blocking_worker_pool_initialized and then
        Blocking_Workers.is_accepting (self.blocking_worker_pool);
    exception
      when others =>
        self.blocking_work_mutex.unlock;
        raise;
    end;
    self.blocking_work_mutex.unlock;
    return result;
  end blocking_work_is_accepting_for_test;

  procedure probe_blocking_cleanup_quarantine_for_test
    (item : in out Guiyom.Session_Internals.Blocking_Work_Item_Access;
     retained : out Boolean)
  is
    use type Guiyom.Session_Internals.Blocking_Work_Item_Access;
    fixture : aliased Context;
    original : constant Guiyom.Session_Internals.Blocking_Work_Item_Access := item;
    status : Clair.Status.Code;
    accepted : Boolean := False;
    callback_failed : Boolean := False;
  begin
    if item = null then
      raise Program_Error with "Blocking quarantine fixture needs owned work";
    end if;
    retained := False;
    status := Blocking_Workers.initialize
      (fixture.blocking_worker_pool, BLOCKING_WORKER_COUNT, BLOCKING_WORK_CAPACITY);
    if status /= Clair.Status.OK then
      raise Program_Error with "Blocking quarantine fixture initialization failed";
    end if;
    fixture.blocking_worker_pool_initialized := True;
    -- No Runtime/display is created: the fixture owns only this executor.
    -- Uninitialized Session admission makes the first continuation cancel.
    fixture.blocking_work_outstanding := 1;
    status := Blocking_Workers.submit
      (fixture.blocking_worker_pool,
       (item => item, owner => fixture'Unchecked_Access, ownership => Owned_Work),
       accepted);
    if status /= Clair.Status.OK or else not accepted then
      raise Program_Error with "Blocking quarantine fixture submission failed";
    end if;
    item := null;
    for attempt in 1 .. 5_000 loop
      pragma Unreferenced (attempt);
      exit when Blocking_Workers.is_idle (fixture.blocking_worker_pool);
      delay 0.001;
    end loop;
    if not Blocking_Workers.is_idle (fixture.blocking_worker_pool) then
      raise Program_Error with "Blocking quarantine fixture did not settle";
    end if;
    fixture.blocking_work_mutex.lock;
    begin
      drain_blocking_work_locked (fixture, callback_failed);
      retained := callback_failed and then fixture.blocking_work_outstanding = 1 and then
        fixture.blocking_work_quarantined = 1 and then
        fixture.blocking_work_quarantine (1) = original and then
        not Blocking_Workers.is_accepting (fixture.blocking_worker_pool);
      if fixture.blocking_work_quarantined = 1 then
        item := fixture.blocking_work_quarantine (1);
        fixture.blocking_work_quarantine (1) := null;
        fixture.blocking_work_quarantined := 0;
        fixture.blocking_work_outstanding := fixture.blocking_work_outstanding - 1;
      end if;
    exception
      when others =>
        fixture.blocking_work_mutex.unlock;
        raise;
    end;
    fixture.blocking_work_mutex.unlock;
    shutdown_blocking_work (fixture);
  exception
    when others =>
      if fixture.blocking_worker_pool_initialized then
        -- A test timeout must not unwind storage borrowed by an accepted job.
        -- As with production shutdown, join waits for this fixture's bounded,
        -- self-contained callbacks; the outer test process owns the timeout.
        status := Blocking_Workers.begin_shutdown (fixture.blocking_worker_pool);
        if status /= Clair.Status.OK then
          raise Program_Error with "Blocking fixture could not close admission";
        end if;
        while not Blocking_Workers.is_idle (fixture.blocking_worker_pool) loop
          delay 0.001;
        end loop;
        declare
          job : Blocking_Work_Job;
          callback_status : Clair.Status.Code;
          available : Boolean;
        begin
          loop
            status := Blocking_Workers.try_take_completed
              (fixture.blocking_worker_pool, job, callback_status, available);
            if status /= Clair.Status.OK then
              raise Program_Error with "Blocking fixture completion cleanup failed";
            end if;
            exit when not available;
            if job.item = original then
              item := job.item;
            end if;
          end loop;
        end;
        if fixture.blocking_work_quarantine (1) = original then
          item := original;
          fixture.blocking_work_quarantine (1) := null;
        end if;
        status := Blocking_Workers.finalize (fixture.blocking_worker_pool);
        if status /= Clair.Status.OK then
          raise Program_Error with "Blocking fixture executor cleanup failed";
        end if;
        fixture.blocking_worker_pool_initialized := False;
      end if;
      raise;
  end probe_blocking_cleanup_quarantine_for_test;

  function maintenance_wakeup_is_pending_for_test (self : in out Context)
  return Boolean
  is
    result : Boolean;
  begin
    self.maintenance_mutex.lock;
    begin
      result := self.maintenance_wakeup_pending;
    exception
      when others =>
        self.maintenance_mutex.unlock;
        raise;
    end;
    self.maintenance_mutex.unlock;
    return result;
  end maintenance_wakeup_is_pending_for_test;

  function last_maintenance_processed_for_test (self : Context)
  return Natural is
  begin
    return Guiyom.Diagnostics.Tester.last_maintenance_processed
      (self.diagnostics);
  end last_maintenance_processed_for_test;

  procedure set_maintenance_operation_active_for_test
    (self   : in out Context;
     active : Boolean) is
  begin
    self.maintenance_mutex.lock;
    begin
      if active and then self.maintenance_operation_active then
        raise Program_Error with "test maintenance operation already active";
      end if;
      self.maintenance_operation_active := active;
      if not active then
        self.maintenance_reschedule_requested := False;
      end if;
    exception
      when others =>
        self.maintenance_mutex.unlock;
        raise;
    end;
    self.maintenance_mutex.unlock;
  end set_maintenance_operation_active_for_test;

  procedure set_terminal_authority_operation_active_for_test
    (self   : in out Context;
     active : Boolean) is
  begin
    if active then
      self.window_registry_mutex.lock;
      begin
        if self.window_registry_state /= Registry_Open then
          raise Program_Error with
            "test terminal authority admission is closed";
        end if;
        self.terminal_authority_operations.begin_operation;
      exception
        when others =>
          self.window_registry_mutex.unlock;
          raise;
      end;
      self.window_registry_mutex.unlock;
    else
      self.terminal_authority_operations.finish_operation;
    end if;
  end set_terminal_authority_operation_active_for_test;

  procedure fail_next_maintenance_wakeup_for_test (self : in out Context) is
  begin
    Guiyom.Diagnostics.Tester.fail_next_maintenance_wakeup (self.diagnostics);
  end fail_next_maintenance_wakeup_for_test;

  procedure request_maintenance_wakeup_for_test (self : in out Context) is
  begin
    Guiyom.Session.request_maintenance_wakeup (self);
  end request_maintenance_wakeup_for_test;

  function session_is_closed_for_test (self : in out Context) return Boolean is
  begin
    return Guiyom.Session.is_closed (self);
  end session_is_closed_for_test;

  function finalized_control_storage_is_empty_for_test
    (self : in out Context) return Boolean is
  begin
    return Guiyom.Session.is_closed(self) and then
      Guiyom.Display_Commands.Channel.Transfer_Tester.finalized_storage_is_empty
        (self.control_shared, self.control_producer, self.control_consumer);
  end finalized_control_storage_is_empty_for_test;

  function session_is_quarantined_for_test (self : in out Context) return Boolean is
    result : Boolean;
  begin
    self.window_finalize_mutex.lock;
    begin
      result := self.lifecycle_state = Session_Quarantined;
    exception
      when others =>
        self.window_finalize_mutex.unlock;
        raise;
    end;
    self.window_finalize_mutex.unlock;
    return result;
  end session_is_quarantined_for_test;

  procedure set_active_z_dispatch_snapshot_count_for_test
    (self  : in out Context;
     count : Natural) is
  begin
    self.z_mutex.lock;
    self.active_z_dispatch_snapshot_count := count;
    self.z_mutex.unlock;
  exception
    when others =>
      self.z_mutex.unlock;
      raise;
  end set_active_z_dispatch_snapshot_count_for_test;

  procedure set_blocked_deferred_maintenance_for_test
    (self    : in out Context;
     blocked : Boolean)
  is
    index : constant Window_Registry_Index := Window_Registry_Index'first;
  begin
    self.z_mutex.lock;
    begin
      if blocked then
        if self.deferred_window_ticket_count /= 0 or else
           self.active_z_dispatch_snapshot_count /= 0 or else
           self.z_reclaim_in_progress
        then
          raise Program_Error with
            "test deferred maintenance state is already active";
        end if;

        self.deferred_window_tickets(index) :=
          (state        => Guiyom.Protocol.Window_Lifecycle.Ready,
           identity     => Guiyom.Window_Identity(16#0000_0001_0000_0001#),
           generation   => 1,
           cleanup_kind =>
             Guiyom.Protocol.Window_Lifecycle.Retirement_Cleanup,
           schedule_id  => 1,
           next_ready   => 0);
        self.deferred_window_ticket_count := 1;
        self.deferred_window_ready_head   :=
          Optional_Window_Registry_Index(index);
        self.deferred_window_ready_tail :=
          Optional_Window_Registry_Index(index);
        self.active_z_dispatch_snapshot_count := 1;
      else
        self.deferred_window_tickets(index)   := (others => <>);
        self.deferred_window_ticket_count     := 0;
        self.deferred_window_ready_head       := 0;
        self.deferred_window_ready_tail       := 0;
        self.active_z_dispatch_snapshot_count := 0;
        self.z_reclaim_in_progress            := False;
      end if;
    exception
      when others =>
        self.z_mutex.unlock;
        raise;
    end;
    self.z_mutex.unlock;
  end set_blocked_deferred_maintenance_for_test;

  function native_stopping_for_test (self : in out Context) return Boolean is
    result : Boolean;
  begin
    self.window_registry_mutex.lock;
    result := self.window_registry_state = Registry_Native_Stopping;
    self.window_registry_mutex.unlock;
    return result;
  end native_stopping_for_test;

  function native_stopped_for_test (self : in out Context) return Boolean is
    result : Boolean;
  begin
    self.window_registry_mutex.lock;
    result := self.window_registry_state = Registry_Native_Stopped;
    self.window_registry_mutex.unlock;
    return result;
  end native_stopped_for_test;

  function window_admission_is_open_for_test (self : in out Context)
  return Boolean
  is
    result : Boolean;
  begin
    self.window_registry_mutex.lock;
    result := self.window_registry_state = Registry_Open;
    self.window_registry_mutex.unlock;
    return result;
  exception
    when others =>
      self.window_registry_mutex.unlock;
      raise;
  end window_admission_is_open_for_test;

  function release_outcome_unknown_blocks_quiescence_for_test
    (self : in out Context) return Boolean
  is
    saved  : Window_Registry_Entry := (others => <>);
    raised : Boolean := False;
    slot   : constant Window_Registry_Index := self.window_registry'first;
  begin
    self.window_registry_mutex.lock;
    saved                      := self.window_registry(slot);
    self.window_registry(slot) := (others => <>);
    self.window_registry(slot).final_release_state :=
      Guiyom.Protocol.Window_Lifecycle.Release_Outcome_Unknown;
    self.window_registry_mutex.unlock;

    begin
      Guiyom.Session.Window_Registry.require_quiescent (self);
    exception
      when Program_Error =>
        raised := True;
    end;

    self.window_registry_mutex.lock;
    self.window_registry(slot) := saved;
    self.window_registry_mutex.unlock;
    return raised;
  exception
    when others =>
      begin
        self.window_registry_mutex.lock;
        self.window_registry(slot) := saved;
        self.window_registry_mutex.unlock;
      exception
        when others =>
          null;
      end;
      raise;
  end release_outcome_unknown_blocks_quiescence_for_test;

  function pending_widget_gc_occurrences_for_test
    (self : in out Context; target : Guiyom.Widget.Widget_Access) return Natural
  is
    count : Natural;
  begin
    self.widget_gc.mutex.lock;
    begin
      if self.widget_gc.draining then
        raise Program_Error with "Session.Tester: GC occurrences require an inactive drain";
      end if;
      count := widget_gc_occurrences_locked_for_test(self.widget_gc, target);
    exception
      when others => self.widget_gc.mutex.unlock; raise;
    end;
    self.widget_gc.mutex.unlock;
    return count;
  end pending_widget_gc_occurrences_for_test;

end Guiyom.Session.Tester;
