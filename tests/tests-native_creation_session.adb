with Ada.Exceptions;
with Ada.Text_IO;
with Ada.Real_Time;
with Guiyom.Display_Commands;
with Guiyom.Session_Internals;
with Guiyom.Snapshot;
with Guiyom.Widget;
with Clair.Status;
with Clair.Test.Assertions;
with Guiyom.Display;
with Guiyom.Display.Reference_Provider;
with Guiyom.Display.Resource_Pool.Tester;
with Guiyom.Events;
with Guiyom.Rendering_Profile.Skia.Test_Fixture;
with Guiyom.Runtime;
with Guiyom.Session;
with Guiyom.Session.Tester;
with Guiyom.Widget.Window;
with Guiyom.Widget.Window.Tester;
with Interfaces;

package body Tests.Native_Creation_Session is
  package Reference renames Guiyom.Display.Reference_Provider;
  package Pool_Test renames Guiyom.Display.Resource_Pool.Tester;
  package Session_Test renames Guiyom.Session.Tester;
  package Window_Test renames Guiyom.Widget.Window.Tester;
  package Profile_Test renames Guiyom.Rendering_Profile.Skia.Test_Fixture;
  use type Clair.Status.Code;
  use type Guiyom.Display.Native_Completion_Result;
  use type Guiyom.Display.Native_Creation_State;
  use type Guiyom.Events.Event_Type;
  use type Guiyom.Window_Handle;
  use type Guiyom.Window_Identity;
  use type Interfaces.Unsigned_64;

  procedure require_ok (status : Clair.Status.Code) is
  begin
    if status /= Clair.Status.OK then
      raise Program_Error with "native creation Session fixture status failure";
    end if;
  end require_ok;

  procedure defer_creation (display : in out Guiyom.Display.Context'class) is
  begin
    -- Startup hook precedes the existing native executor's admission.
    Pool_Test.set_deferred_creation_for_test
      (Pool_Test.Context'class(display), True);
  end defer_creation;

  type Recovery_Mode is (Normal, Capacity, Allocation);

  procedure run_pending_case
    (reporter : in out Clair.Test.Reporter.Context; mode : Recovery_Mode)
  is
    owner : Reference.Provider_Owner;
    profile : Profile_Test.Context;
    runtime : aliased Guiyom.Runtime.Context;
    session : aliased Guiyom.Session.Context;
    win : Guiyom.Widget.Window.Handle := Guiyom.Widget.Window.NULL_HANDLE;
    display : access Guiyom.Display.Context'class;
    owner_ready, profile_ready, runtime_ready, session_ready : Boolean := False;
    consumer_paused : Boolean := False;
    attempt : Guiyom.Display.Native_Creation_Attempt;
    result : Guiyom.Display.Native_Completion_Result;
    saved, event : Guiyom.Events.Event;
    found, captured, accepted : Boolean := False;
    snapshot_baseline : Natural;
    watermark : Interfaces.Unsigned_64;
    diag : Reference.Diagnostic_Snapshot;
    callback_override : Session_Test.Snapshot_Callback_Override;
    capture_calls : Natural := 0 with Atomic;
    command : Guiyom.Display_Commands.Command_Access := null;
    command_found : Boolean := False;
    seeded_commands : Boolean := False;
    publish_attempts_before : Natural := 0;
    recovery_starts_before : Natural := 0;
    snapshot_count : Natural := 0;
    cleanup_attempted : Boolean := False;

    procedure fail_capture
      (object : Guiyom.Widget.Widget_Access;
       lease : in out Guiyom.Session_Internals.Window_Call_Lease;
       item : out Guiyom.Snapshot.Window_Snapshot)
    is
      pragma Unreferenced (object, lease, item);
    begin
      capture_calls := capture_calls + 1;
      raise Storage_Error with "creation-debt snapshot capture failure";
    end fail_capture;

    procedure release_command is
      use type Guiyom.Display_Commands.Command_Access;
    begin
      if command /= null then Guiyom.Display_Commands.release (command); end if;
    end release_command;

    procedure check (condition : Boolean; message : String) is
    begin
      Clair.Test.Assertions.assert_true (reporter, condition, message);
      -- Failed setup must not permit later access through an absent owner.
      if not condition then
        raise Program_Error with message;
      end if;
    end check;

    procedure pump is
    begin
      Session_Test.process_event_queue_opportunity_for_test (session);
    end pump;

    procedure inject_and_drain (value : Guiyom.Events.Event) is
    begin
      Session_Test.enqueue_raw_event_for_test (session, value, accepted);
      check (accepted, "Bounded creation fixture event must be admitted");
      -- A targeted Window opportunity may alternate with FIFO work.
      for pass in 1 .. 8 loop
        pump;
      end loop;
    end inject_and_drain;

    procedure cleanup is
    begin
      cleanup_attempted := True;
      Session_Test.restore_snapshot_callback_for_test (callback_override);
      release_command;
      if session_ready then
        if seeded_commands then
          -- Own the already-paused consumer; never let injected Quit reach it.
          Session_Test.drain_control_commands_for_test (session);
          seeded_commands := False;
        end if;
        if consumer_paused then
          Reference.resume_control_processing (display.all);
          consumer_paused := False;
        end if;
        if not win.is_null then
          Guiyom.Widget.Window.destroy (win);
          win := Guiyom.Widget.Window.NULL_HANDLE;
        end if;
        Guiyom.Session.finalize (session);
        session_ready := False;
      end if;
      if runtime_ready then
        require_ok (Guiyom.Runtime.shutdown (runtime));
        require_ok (Guiyom.Runtime.finalize (runtime));
        runtime_ready := False;
      end if;
      if profile_ready then
        require_ok (Profile_Test.finalize (profile));
        profile_ready := False;
      end if;
      if owner_ready then
        diag := Reference.diagnostics (owner);
        check (diag.live_instances = 0 and then diag.provider_references = 0
          and then diag.worker_crash_count = 0
          and then diag.worker_start_count = diag.worker_stop_count,
          "Creation fixture joins executor and releases exact Session owners");
        require_ok (Reference.destroy_provider (owner));
        owner_ready := False;
      end if;
    end cleanup;
  begin
    require_ok (Reference.create_provider (owner));
    owner_ready := True;
    require_ok (Profile_Test.initialize (profile));
    profile_ready := True;
    require_ok (Guiyom.Runtime.initialize
      (runtime, Reference.get_provider (owner), Profile_Test.get_profile (profile)));
    runtime_ready := True;
    Session_Test.set_display_startup_hook (session, defer_creation'access);
    Guiyom.Session.initialize (session, runtime);
    session_ready := True;
    display := Session_Test.get_display_for_test (session);
    pump;

    win := Guiyom.Widget.Window.create
      (context => session'unchecked_access,
       initial_client_size => (160, 120), title => "Pending creation Session");
    Session_Test.publish_control_commands_for_test (session);
    for pass in 1 .. 2_000 loop
      attempt := Pool_Test.creation_attempt_for_test (display.all, win.get_handle);
      exit when attempt.serial /= 0;
      delay 0.001;
    end loop;
    check (attempt.serial /= 0, "Actual native task must admit one exact attempt");
    Reference.pause_control_processing (display.all);
    consumer_paused := True;
    declare
      lease : Guiyom.Display.Resource_Lease;
      state : Guiyom.Display.Native_Creation_State;
    begin
      display.acquire_resource_lease (win.get_handle, lease);
      check (Guiyom.Display.is_valid (lease), "Pending Resource remains current");
      state := Guiyom.Display.creation_state (lease);
      Guiyom.Display.release (lease);
      check (state = Guiyom.Display.Creation_Pending,
        "Paused executor leaves authoritative Accepted_Pending disposition");
    end;
    check (Pool_Test.creation_call_count_for_test
      (Pool_Test.Context'class(display.all)) = 1,
      "One native acquisition precedes pending completion");
    check (not Window_Test.is_realized (win),
      "Pending native attempt must not realize the logical Window");

    -- Advance Session causality before completion debt exists. A targeted turn
    -- may precede FIFO dispatch, so verify the marker before admitting debt.
    inject_and_drain
      ((kind => Guiyom.Events.Mouse_Motion, sequence_id => 100, others => <>));
    check (Session_Test.latest_event_sequence_for_test (session) = 100,
      "Inert marker reaches actual Session causality tracking before completion");
    snapshot_baseline := Session_Test.snapshot_recovery_publish_success_count (session);
    Reference.complete_creation_for_test (display.all, attempt, result);
    check (result = Guiyom.Display.Completion_Committed,
      "Later existing native-task opportunity commits exact completion");
    Reference.complete_creation_for_test (display.all, attempt, result);
    check (result = Guiyom.Display.Completion_Duplicate,
      "Repeated exact native completion is idempotent");
    -- Remove only delivery, not native completion or the recovery obligation.
    -- No Session pump occurs between native completion and this capture.
    for pass in 1 .. Guiyom.MAX_EVENTS_PER_CYCLE * 8 loop
      Session_Test.dequeue_raw_event_for_test (session, event, found);
      exit when not found;
      if event.kind = Guiyom.Events.Window_Realized and then
         event.window_id = win.get_handle
      then
        check (not captured, "Duplicate callback must not publish another Realized");
        saved := event;
        captured := True;
      end if;
    end loop;
    check (captured and then saved.realized.attempt = attempt.serial and then
      saved.realized.source_generation = attempt.source_generation,
      "Capture actual completion event with exact provenance");
    check (not Window_Test.is_realized (win),
      "Committed native completion does not bypass Session delivery");

    -- The native executor stays paused; these are existing producer/consumer
    -- owners, not another queue or a native completion task.
    publish_attempts_before :=
      Session_Test.snapshot_recovery_publish_attempt_count (session);
    recovery_starts_before :=
      Session_Test.display_recovery_task_start_count (session);
    if mode = Capacity then
      Session_Test.drain_control_commands_for_test (session);
      seeded_commands := True;
      Session_Test.seed_blocked_control_publication_for_test (session);
      -- A ready token is replaceable by design. Inject the existing bounded
      -- publication refusal, then require an actual consumer capacity edge.
      Session_Test.fail_next_snapshot_recovery_publish (session);
    elsif mode = Allocation then
      Session_Test.replace_snapshot_callback_for_test
        (session, Window_Test.identity_for_test (win),
         fail_capture'unrestricted_access, callback_override);
    end if;

    -- Signal-only transfer precedes every fallible snapshot operation.
    pump;
    if mode = Capacity then
      check (Session_Test.snapshot_recovery_is_pending (session) and then
        Session_Test.snapshot_recovery_publish_success_count (session) =
          snapshot_baseline and then
        Session_Test.snapshot_recovery_publish_attempt_count (session) =
          publish_attempts_before + 1,
        "Injected publication refusal retains transferred creation debt");
      for pass in 1 .. 16 loop pump; end loop;
      check (Session_Test.snapshot_recovery_publish_attempt_count (session) =
        publish_attempts_before + 1 and then
        Session_Test.display_recovery_task_start_count (session) =
          recovery_starts_before,
        "Blocked publication does not self-rebuild or start a polling owner");
      Session_Test.take_control_command_for_test (session, command, command_found);
      declare
        use type Guiyom.Display_Commands.Command_Access;
        use type Guiyom.Display_Commands.Kind;
      begin
        check (command_found and then command /= null and then
          command.kind = Guiyom.Display_Commands.Quit,
          "Test consumer claims the exact occupied capacity token");
      end;
      release_command;
      -- Returning actual channel capacity is the only new retry authority.
      for pass in 1 .. 8 loop pump; end loop;
    elsif mode = Allocation then
      check (capture_calls = 1 and then
        Session_Test.snapshot_recovery_is_pending (session) and then
        Session_Test.has_live_display_recovery_task (session) and then
        Session_Test.display_recovery_task_start_count (session) =
          recovery_starts_before + 1 and then
        Session_Test.snapshot_recovery_publish_success_count (session) =
          snapshot_baseline,
        "Capture Storage_Error transfers debt to one existing bounded owner");
      Session_Test.restore_snapshot_callback_for_test (callback_override);
      for pass in 1 .. 16 loop pump; end loop;
      check (Session_Test.snapshot_recovery_publish_success_count (session) =
        snapshot_baseline and then capture_calls = 1,
        "Immediate unrelated opportunities cannot self-retry allocation failure");
      -- Test driver supplies bounded host opportunities; only the real existing
      -- one-second recovery owner can make restoration due. No fake recovery event.
      declare
        use type Ada.Real_Time.Time;
        deadline : constant Ada.Real_Time.Time :=
          Ada.Real_Time.Clock + Ada.Real_Time.To_Time_Span (3.0);
      begin
        while Session_Test.snapshot_recovery_publish_success_count (session) =
          snapshot_baseline and then Ada.Real_Time.Clock < deadline
        loop
          delay 0.05;
          pump;
        end loop;
      end;
      check (Session_Test.display_recovery_task_start_count (session) =
        recovery_starts_before + 1 and then capture_calls = 1,
        "Successful restoration reuses the same owner and restored callback");
    else
      for pass in 1 .. 7 loop pump; end loop;
    end if;

    if mode = Capacity then
      for pass in 1 .. 8 loop
        Session_Test.take_control_command_for_test (session, command, command_found);
        exit when not command_found;
        declare
          use type Guiyom.Display_Commands.Command_Access;
          use type Guiyom.Display_Commands.Kind;
        begin
          if command /= null and then
             command.kind = Guiyom.Display_Commands.Snapshot_Recovery
          then
            snapshot_count := snapshot_count + 1;
            check (command.system_snapshot.count = 1 and then
              command.system_snapshot.windows(1).handle = win.get_handle and then
              command.system_snapshot.windows(1).owner_identity =
                Window_Test.identity_for_test (win),
              "Capacity retry publishes only the current exact logical Window");
          end if;
        end;
        release_command;
      end loop;
      check (snapshot_count = 1 and then
        Session_Test.control_channel_is_empty_and_balanced_for_test (session),
        "One snapshot and all original DCTR tokens settle exactly");
      seeded_commands := False;
    end if;
    check (not Session_Test.snapshot_recovery_is_pending (session),
      "Successful restoration clears only the transferred snapshot obligation");
    check (Session_Test.snapshot_recovery_publish_success_count (session) =
      snapshot_baseline + 1,
      "Signal-only completion debt publishes exactly one recovery snapshot");
    watermark := Session_Test.last_state_sequence_for_test (session);
    check (watermark = 100, "Actual snapshot advances causality watermark");
    check (not Window_Test.is_realized (win),
      "Snapshot recovery is not a replacement for Realized delivery");
    for pass in 1 .. 16 loop
      pump;
    end loop;
    check (Session_Test.snapshot_recovery_publish_success_count (session) =
      snapshot_baseline + 1,
      "Transferred debt and duplicate callback do not self-poll snapshots");

    event := saved;
    event.sequence_id := watermark + 1;
    event.realized.source_generation := attempt.source_generation + 1;
    inject_and_drain (event);
    check (not Window_Test.is_realized (win),
      "New queue sequence cannot admit obsolete native source");
    event := saved;
    event.sequence_id := watermark + 2;
    event.realized.attempt := attempt.serial + 1;
    inject_and_drain (event);
    check (not Window_Test.is_realized (win),
      "New queue sequence cannot admit wrong exact native attempt");
    event := saved;
    event.sequence_id := watermark + 3;
    event.realized.attempt := 0;
    inject_and_drain (event);
    check (not Window_Test.is_realized (win),
      "Unqualified native realization has no completion authority");
    event := saved;
    event.sequence_id := watermark - 1;
    event.source := Guiyom.Events.Synthetic_Input;
    inject_and_drain (event);
    check (not Window_Test.is_realized (win),
      "Synthetic realization does not inherit native watermark exception");
    event := saved;
    event.sequence_id := watermark - 1;
    inject_and_drain (event);
    check (Window_Test.is_realized (win),
      "Exact completed native Realized survives a newer desired-state snapshot");
    check (Pool_Test.creation_call_count_for_test
      (Pool_Test.Context'class(display.all)) = 1 and then
      Session_Test.snapshot_recovery_publish_success_count (session) =
        snapshot_baseline + 1,
      "Late observations neither reacquire native ownership nor repeat debt");
    cleanup;
  exception
    when primary : others =>
      declare
        saved_failure : Ada.Exceptions.Exception_Occurrence;
      begin
        Ada.Exceptions.Save_Occurrence (saved_failure, primary);
        if not cleanup_attempted then
          begin
            cleanup;
          exception
            when secondary : others =>
              begin
                Ada.Text_IO.Put_Line (Ada.Text_IO.Standard_Error,
                  "Creation fixture cleanup failure: " &
                    Ada.Exceptions.Exception_Information (secondary));
              exception
                when others => null; -- Diagnostic failure cannot replace primary.
              end;
          end;
        end if;
        Ada.Exceptions.Reraise_Occurrence (saved_failure);
      end;
  end run_pending_case;

  procedure test_pending_completion_and_watermark
    (reporter : in out Clair.Test.Reporter.Context) is
  begin
    run_pending_case (reporter, Normal);
  end test_pending_completion_and_watermark;

  procedure test_pending_capacity
    (reporter : in out Clair.Test.Reporter.Context) is
  begin
    run_pending_case (reporter, Capacity);
  end test_pending_capacity;

  procedure test_pending_allocation
    (reporter : in out Clair.Test.Reporter.Context) is
  begin
    run_pending_case (reporter, Allocation);
  end test_pending_allocation;

  procedure run_repeat_case (reporter : in out Clair.Test.Reporter.Context) is
  begin
    Clair.Test.Reporter.run_scenario
      (reporter, "Repeated actual pending completion and exact Session owners",
       test_pending_completion_and_watermark'access);
  end run_repeat_case;

  procedure run (reporter : in out Clair.Test.Reporter.Context) is
  begin
    Clair.Test.Reporter.run_scenario
      (reporter, "Pending native completion, Session debt and exact watermark",
       test_pending_completion_and_watermark'access);
    Clair.Test.Reporter.run_scenario
      (reporter, "Completion debt survives injected refusal and actual capacity return",
       test_pending_capacity'access);
    Clair.Test.Reporter.run_scenario
      (reporter, "Completion debt survives snapshot capture allocation failure",
       test_pending_allocation'access);
  end run;
end Tests.Native_Creation_Session;
