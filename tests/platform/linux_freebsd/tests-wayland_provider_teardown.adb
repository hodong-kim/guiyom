-- ============================================================================
-- tests-wayland_provider_teardown.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Ada.Environment_Variables;
with Clair.Test.Assertions;
with Clair.Status;
with Guiyom.Display;
with Guiyom.Display.Wayland;
with Guiyom.Display.Wayland.Tester;
with Guiyom.Events;
with Guiyom.Session;
with Guiyom.Session.Widget_Bridge;
with Guiyom.Session.Runtime_Fixture;
with Guiyom.Session.Tester;
with Guiyom.Snapshot;
with Guiyom.Widget;
with Guiyom.Widget.Label;
with Guiyom.Widget.Window;
with Guiyom.Widget.Window.Tester;
with System;

package body Tests.Wayland_Provider_Teardown is

  use type Guiyom.Window_Handle;
  use type Guiyom.Coord;

  ITERATIONS : constant Positive := 32;
  WAIT_ATTEMPTS : constant Positive := 1_000;
  WAIT_STEP : constant Duration := 0.001;

  function native_wayland_environment return Boolean is
  begin
    return Ada.Environment_Variables.Exists ("WAYLAND_DISPLAY") and then
      Ada.Environment_Variables.Value ("WAYLAND_DISPLAY")'length > 0;
  end native_wayland_environment;

  procedure require (condition : Boolean; message : String) is
  begin
    if not condition then
      raise Program_Error with message;
    end if;
  end require;

  function on_native_close
    (sender    : access Guiyom.Widget.Object'class;
     event     : access constant Guiyom.Events.Event;
     user_data : System.Address) return Boolean
  is
    pragma unreferenced (event, user_data);
    window : Guiyom.Widget.Window.Handle :=
      Guiyom.Widget.Window.find_owning_window
        (Guiyom.Widget.Widget_Access(sender));
  begin
    require
      (not window.is_null,
       "Wayland native close callback lost its owning Window");
    Guiyom.Widget.Window.destroy (window);
    return True;
  end on_native_close;

  procedure wait_until_realized
    (session : in out Guiyom.Session.Context;
     window  : Guiyom.Widget.Window.Handle) is
  begin
    for attempt in 1 .. WAIT_ATTEMPTS loop
      Guiyom.Session.Tester.process_event_queue_opportunity_for_test (session);
      exit when Guiyom.Widget.Window.Tester.is_realized (window);
      delay WAIT_STEP;
    end loop;

    require
      (Guiyom.Widget.Window.Tester.is_realized (window),
       "Wayland Window realization did not complete within one second");
  end wait_until_realized;

  procedure wait_until_resource_retired
    (session : in out Guiyom.Session.Context;
     display : access Guiyom.Display.Context'class;
     handle  : Guiyom.Window_Handle)
  is
    snapshot : Guiyom.Display.Resource_Snapshot;
  begin
    for attempt in 1 .. WAIT_ATTEMPTS loop
      Guiyom.Session.Tester.process_event_queue_opportunity_for_test (session);
      if not Guiyom.Display.snapshot_resource
               (display.all, handle, snapshot)
      then
        return;
      end if;
      delay WAIT_STEP;
    end loop;

    raise Program_Error with
      "Wayland native resource retirement did not complete within one second";
  end wait_until_resource_retired;

  procedure test_repeated_window_runtime_teardown
    (reporter : in out Clair.Test.Reporter.Context)
  is
    ordinary_completed : Natural := 0;
    native_completed   : Natural := 0;
  begin
    for iteration in 1 .. ITERATIONS loop
      declare
        session : aliased Guiyom.Session.Context;
        window  : Guiyom.Widget.Window.Handle :=
          Guiyom.Widget.Window.NULL_HANDLE;
        display : access Guiyom.Display.Context'class := null;
        snapshot : Guiyom.Snapshot.Window_Snapshot;
        initialized : Boolean := False;

        procedure cleanup is
        begin
          if not window.is_null then
            begin
              Guiyom.Widget.Window.destroy (window);
            exception
              when others =>
                null;
            end;
          end if;

          if initialized then
            begin
              Guiyom.Session.Runtime_Fixture.finalize (session);
              initialized := False;
            exception
              when others =>
                null;
            end;
          end if;
        end cleanup;
      begin
        Guiyom.Session.Runtime_Fixture.initialize (session);
        initialized := True;
        display := Guiyom.Session.Widget_Bridge.get_display (session);
        require
          (display /= null and then
           display.all in Guiyom.Display.Wayland.Context'class,
           "WAYLAND_DISPLAY must select the Wayland Display backend");

        window := Guiyom.Widget.Window.create
                    (context             => session'unchecked_access,
                     initial_client_size =>
                       (width  => Guiyom.Extent(320),
                        height => Guiyom.Extent(240)),
                     title               => "Wayland Provider Teardown");
        window.set_visible (True);
        if iteration mod 2 = 0 then
          window.add_listener
            (Guiyom.Events.Window_Close, on_native_close'access);
        end if;

        Guiyom.Session.Tester.publish_control_commands_for_test (session);
        wait_until_realized (session, window);
        Guiyom.Widget.Window.Tester.capture_recovery_snapshot_for_test
          (window, snapshot);
        require
          (snapshot.handle /= Guiyom.NULL_WINDOW_HANDLE,
           "Realized Wayland Window must own a Display handle");

        if iteration mod 2 = 0 then
          Guiyom.Display.Wayland.Tester.inject_toplevel_close_for_test
            (Guiyom.Display.Wayland.Context(display.all), snapshot.handle);
          wait_until_resource_retired (session, display, snapshot.handle);
          window := Guiyom.Widget.Window.NULL_HANDLE;
          native_completed := native_completed + 1;
        else
          Guiyom.Widget.Window.destroy (window);
          Guiyom.Session.Tester.publish_control_commands_for_test (session);
          wait_until_resource_retired (session, display, snapshot.handle);
          ordinary_completed := ordinary_completed + 1;
        end if;

        require
          (display.get_backend_crash_count = 0,
           "Wayland backend task crashed during repeated teardown");
        require
          (display.get_callback_boundary_failure_count = 0,
           "Wayland callback boundary failed during repeated teardown");

        Guiyom.Session.Runtime_Fixture.finalize (session);
        initialized := False;
      exception
        when others =>
          cleanup;
          raise;
      end;
    end loop;

    Clair.Test.Assertions.assert_equal_natural
      (reporter, ordinary_completed, ITERATIONS / 2,
       "Ordinary Guiyom close must complete every Wayland teardown cycle.");
    Clair.Test.Assertions.assert_equal_natural
      (reporter, native_completed, ITERATIONS / 2,
       "Native Wayland close must complete every teardown cycle.");
  end test_repeated_window_runtime_teardown;

  procedure reject_wayland_reconnect_startup
    (display : in out Guiyom.Display.Context'class) is
    pragma Unreferenced (display);
  begin
    raise Storage_Error with "Injected Wayland reconnect resource exhaustion";
  end reject_wayland_reconnect_startup;

  procedure test_native_executor_loop_loss_preserves_session_logic
    (reporter : in out Clair.Test.Reporter.Context)
  is
    first : aliased Guiyom.Session.Context;
    peer  : aliased Guiyom.Session.Context;
    first_ready : Boolean := False;
    peer_ready  : Boolean := False;
    win : Guiyom.Widget.Window.Handle := Guiyom.Widget.Window.NULL_HANDLE;
    peer_win : Guiyom.Widget.Window.Handle := Guiyom.Widget.Window.NULL_HANDLE;
    label : Guiyom.Widget.Label.Label_Access := null;
    display : access Guiyom.Display.Context'class := null;
    snapshot : Guiyom.Snapshot.Window_Snapshot;
    failure : Guiyom.Display.Terminal_Failure_Snapshot;
    loop_exited : Boolean := False;
    detached : Boolean := False;
    constraints : constant Guiyom.Measure_Constraints :=
      (horizontal => (minimum => 0, maximum => Guiyom.unbounded_limit),
       vertical => (minimum => 0, maximum => Guiyom.unbounded_limit));

    procedure cleanup is
    begin
      if first_ready then
        Guiyom.Session.Tester.set_display_startup_hook (first, null);
      end if;
      if not peer_win.is_null then
        Guiyom.Widget.Window.destroy (peer_win);
      end if;
      if not win.is_null then
        Guiyom.Widget.Window.destroy (win);
        label := null;
      end if;
      if peer_ready then
        Guiyom.Session.Runtime_Fixture.finalize (peer);
        peer_ready := False;
      end if;
      if first_ready then
        Guiyom.Session.Runtime_Fixture.finalize (first);
        first_ready := False;
      end if;
    end cleanup;
  begin
    Guiyom.Session.Runtime_Fixture.initialize (first);
    first_ready := True;
    Guiyom.Session.Runtime_Fixture.initialize (peer);
    peer_ready := True;
    display := Guiyom.Session.Widget_Bridge.get_display (first);
    require
      (display /= null and then
       display.all in Guiyom.Display.Wayland.Context'class,
       "Executor loss requires the actual native Wayland Display");

    win := Guiyom.Widget.Window.create
      (first'unchecked_access, (320, 240), "Wayland executor loss");
    label := Guiyom.Widget.Label.create
      ("alive", Guiyom.Session.Widget_Bridge.get_text_layout_factory (first));
    win.add_child (Guiyom.Widget.Widget_Access (label));
    win.add_listener (Guiyom.Events.Window_Close, on_native_close'access);
    win.set_visible (True);
    Guiyom.Session.Tester.publish_control_commands_for_test (first);
    wait_until_realized (first, win);
    Guiyom.Widget.Window.Tester.capture_recovery_snapshot_for_test
      (win, snapshot);
    require
      (snapshot.handle /= Guiyom.NULL_WINDOW_HANDLE,
       "Executor-loss fixture must own a realized native Wayland Window");

    Guiyom.Session.Tester.set_display_startup_hook
      (first, reject_wayland_reconnect_startup'access);
    Guiyom.Display.Wayland.Tester.trigger_backend_loop_error_for_test
      (Guiyom.Display.Wayland.Context (display.all));
    for attempt in 1 .. 2_000 loop
      loop_exited :=
        Guiyom.Display.Wayland.Tester.backend_loop_error_seen_for_test
          (Guiyom.Display.Wayland.Context (display.all));
      exit when loop_exited;
      delay 0.001;
    end loop;

    -- The first host opportunity has not yet been processed. The borrowed
    -- Display pointer must never be dereferenced after recovery starts.
    failure := display.get_terminal_failure;
    Clair.Test.Assertions.assert_true
      (reporter,
       loop_exited and then failure.valid and then failure.pending and then
       display.get_backend_crash_count = 0 and then
       display.get_callback_boundary_failure_count = 0,
       "Real Wayland executor loop failure must publish terminal generation "
       & "after source cleanup; no uncaught task or native callback crash.");

    Guiyom.Session.Tester.process_event_queue_opportunity_for_test (first);
    Clair.Test.Assertions.assert_true
      (reporter, Guiyom.Session.Tester.has_live_display_recovery_task (first),
       "Wayland executor terminal generation must admit Session recovery.");

    for attempt in 1 .. 250 loop
      Guiyom.Session.Tester.process_event_queue_opportunity_for_test (first);
      detached :=
        Guiyom.Session.Tester.display_recovery_attempt_count (first) > 0
        and then
        Guiyom.Session.Tester.display_instance_is_absent_for_test (first);
      exit when detached;
      delay 0.015;
    end loop;
    Clair.Test.Assertions.assert_true
      (reporter,
       detached and then
       Guiyom.Session.Tester.has_live_display_recovery_task (first),
       "Failed Wayland reconnect must detach Display and retain bounded retry.");

    for iteration in 1 .. 16 loop
      label.set_text ("Wayland unavailable" & iteration'image);
      label.measure (constraints);
      Clair.Test.Assertions.assert_true
        (reporter, label.get_measure_result.preferred.width > 0,
         "Logical Text Layout must progress without a Wayland executor.");
    end loop;

    -- Modality is a hidden-Window transition; do not violate that LCBS
    -- precondition when testing logical progress after native loss.
    win.set_visible (False);
    Clair.Test.Assertions.assert_true
      (reporter, not win.is_visible,
       "Existing Window must permit logical Hide without Wayland.");
    win.set_modal (True);
    Clair.Test.Assertions.assert_true
      (reporter, win.is_modal,
       "Hidden Window must preserve LCBS modality without Wayland.");
    win.set_visible (True);
    Clair.Test.Assertions.assert_true
      (reporter, win.is_visible,
       "Existing Window must permit logical Show without Wayland.");
    win.set_visible (False);
    Guiyom.Widget.Window.destroy (win);
    label := null;
    Clair.Test.Assertions.assert_true
      (reporter, win.is_null,
       "Native Wayland executor loss must not block Window retirement.");

    declare
      rejected : Guiyom.Widget.Window.Handle :=
        Guiyom.Widget.Window.NULL_HANDLE;
      unavailable : Boolean := False;
    begin
      begin
        rejected := Guiyom.Widget.Window.create
          (first'unchecked_access, (140, 90), "Unreachable Wayland Display");
      exception
        when Guiyom.Session.Display_Unavailable =>
          unavailable := True;
      end;
      if not rejected.is_null then
        Guiyom.Widget.Window.destroy (rejected);
      end if;
      Clair.Test.Assertions.assert_true
        (reporter, unavailable and then rejected.is_null,
         "New Wayland Window admission must fail before publication.");
    end;

    peer_win := Guiyom.Widget.Window.create
      (peer'unchecked_access, (180, 120), "Independent Wayland Session");
    peer_win.set_visible (True);
    Guiyom.Session.Tester.publish_control_commands_for_test (peer);
    wait_until_realized (peer, peer_win);
    Clair.Test.Assertions.assert_true
      (reporter, not peer_win.is_null and then
       not Guiyom.Session.is_closed (first) and then
       not Guiyom.Session.is_closed (peer),
       "One lost Wayland executor must not stop a second native Session.");
    cleanup;
  exception
    when others =>
      cleanup;
      raise;
  end test_native_executor_loop_loss_preserves_session_logic;

  procedure test_inflight_callback_borrow_survives_teardown
    (reporter : in out Clair.Test.Reporter.Context)
  is
    session : aliased Guiyom.Session.Context;
    peer : aliased Guiyom.Session.Context;
    session_ready : Boolean := False;
    peer_ready : Boolean := False;
    win : Guiyom.Widget.Window.Handle := Guiyom.Widget.Window.NULL_HANDLE;
    peer_win : Guiyom.Widget.Window.Handle :=
      Guiyom.Widget.Window.NULL_HANDLE;
    display : access Guiyom.Display.Context'class := null;
    callback_held : Boolean := False;
    hold_armed : Boolean := False;
    worker_started : Boolean := False with Atomic;
    worker_finished : Boolean := False with Atomic;
    worker_succeeded : Boolean := False with Atomic;
    worker_failed : Boolean := False with Atomic;

    procedure release_hold is
    begin
      if hold_armed then
        -- A completed finalizer may already have reclaimed this pointer.
        if not worker_succeeded then
          Guiyom.Display.Wayland.Tester.release_command_callback_for_test
            (Guiyom.Display.Wayland.Context(display.all));
        end if;
        hold_armed := False;
      end if;
    end release_hold;

    procedure cleanup is
    begin
      release_hold;
      if not win.is_null then
        Guiyom.Widget.Window.destroy (win);
      end if;
      if session_ready then
        -- Only the source owner can retire these native resources. Keep
        -- the test callback admitted until the hold above has ended.
        Guiyom.Session.Runtime_Fixture.finalize (session);
        session_ready := False;
      end if;
      if not peer_win.is_null then
        Guiyom.Widget.Window.destroy (peer_win);
      end if;
      if peer_ready then
        Guiyom.Session.Runtime_Fixture.finalize (peer);
        peer_ready := False;
      end if;
    end cleanup;
  begin
    Guiyom.Session.Runtime_Fixture.initialize (session);
    session_ready := True;
    Guiyom.Session.Runtime_Fixture.initialize (peer);
    peer_ready := True;

    display := Guiyom.Session.Widget_Bridge.get_display (session);
    require
      (display /= null and then
       display.all in Guiyom.Display.Wayland.Context'class,
       "Callback borrow fixture requires a concrete Wayland backend");
    win := Guiyom.Widget.Window.create
      (session'unchecked_access, (240, 160), "Wayland callback borrow");
    win.set_visible (True);
    Guiyom.Session.Tester.publish_control_commands_for_test (session);
    wait_until_realized (session, win);
    -- Finish ordinary Window retirement before the callback hold. This
    -- isolates the Display shutdown fence from pending native Destroy work.
    declare
      snapshot : Guiyom.Snapshot.Window_Snapshot;
    begin
      Guiyom.Widget.Window.Tester.capture_recovery_snapshot_for_test
        (win, snapshot);
      require (snapshot.handle /= Guiyom.NULL_WINDOW_HANDLE,
               "Native Wayland lifetime must be realized before retirement");
      Guiyom.Widget.Window.destroy (win);
      Guiyom.Session.Tester.publish_control_commands_for_test (session);
      wait_until_resource_retired (session, display, snapshot.handle);
    end;

    -- The actual Clair-owned native descriptor callback enters this gate.
    -- This thread must not race a raw test callback or fake a retained lease.
    Guiyom.Display.Wayland.Tester.hold_next_command_callback_for_test
      (Guiyom.Display.Wayland.Context(display.all));
    hold_armed := True;
    for attempt in 1 .. 2_000 loop
      callback_held :=
        Guiyom.Display.Wayland.Tester.command_callback_is_held_for_test
          (Guiyom.Display.Wayland.Context(display.all));
      exit when callback_held;
      delay 0.001;
    end loop;
    require (callback_held, "Native Wayland command callback was not entered");

    peer_win := Guiyom.Widget.Window.create
      (peer'unchecked_access, (160, 90), "Unrelated Wayland owner");
    peer_win.set_visible (True);
    Guiyom.Session.Tester.publish_control_commands_for_test (peer);
    wait_until_realized (peer, peer_win);

    Clair.Test.Assertions.assert_true
      (reporter, not display.get_terminal_failure.pending,
       "Callback teardown probe must start with no terminal Display fault.");

    declare
      task Finalize_Worker is
        entry start;
      end Finalize_Worker;

      task body Finalize_Worker is
      begin
        accept start;
        worker_started := True;
        begin
          Guiyom.Session.Runtime_Fixture.finalize (session);
          worker_succeeded := True;
        exception
          when others => worker_failed := True;
        end;
        worker_finished := True;
      end Finalize_Worker;
    begin
      Finalize_Worker.start;
      for attempt in 1 .. 250 loop
        exit when worker_started;
        delay 0.001;
      end loop;
      require (worker_started, "Wayland finalization worker did not start");
      -- Do not count a merely scheduled worker as proof of native source
      -- quiescence. Observe the *existing atomic* backend shutdown state:
      -- the owner has entered shutdown and is waiting for its callback.
      declare
        shutdown_started : Boolean := False;
      begin
        for attempt in 1 .. 2_000 loop
          exit when worker_finished;
          shutdown_started :=
            Guiyom.Display.Wayland.Tester.shutdown_requested_for_test
              (Guiyom.Display.Wayland.Context(display.all));
          exit when shutdown_started;
          delay 0.001;
        end loop;
        Clair.Test.Assertions.assert_true
          (reporter,
           shutdown_started and then not worker_finished and then
           Guiyom.Display.Wayland.Tester.command_callback_is_held_for_test
             (Guiyom.Display.Wayland.Context(display.all)),
           "Display shutdown must enter while its exact native source "
           & "callback still borrows owner storage.");
      end;

      Guiyom.Display.Wayland.Tester.inject_terminal_backend_failure_for_test
        (Guiyom.Display.Wayland.Context(display.all),
         Clair.Status.CALLBACK_FAILED);
      declare
        failure : constant Guiyom.Display.Terminal_Failure_Snapshot :=
          display.get_terminal_failure;
      begin
        Clair.Test.Assertions.assert_true
          (reporter,
           failure.pending and then failure.valid and then
           display.get_backend_crash_count = 0,
           "Failure publication during owner teardown must retain the "
           & "in-flight callback and its terminal generation.");
      end;

      -- After clearing this flag the original Display may be freed by the
      -- waiting worker: never dereference that borrowed pointer again.
      release_hold;
      for attempt in 1 .. 3_000 loop
        exit when worker_finished;
        delay 0.001;
      end loop;
      Clair.Test.Assertions.assert_true
        (reporter, worker_finished and then not worker_failed,
         "Native Wayland callback must return before Session retires "
         & "its event-loop source, Display, and Window resources.");
    exception
      when others =>
        release_hold;
        raise;
    end;
    session_ready := False;
    win := Guiyom.Widget.Window.NULL_HANDLE;
    display := null;
    Clair.Test.Assertions.assert_true
      (reporter,
       not Guiyom.Session.is_closed (peer) and then
       not peer_win.is_null,
       "An independent Wayland Session must survive callback teardown.");
    cleanup;
  exception
    when others =>
      cleanup;
      raise;
  end test_inflight_callback_borrow_survives_teardown;

  procedure run (reporter : in out Clair.Test.Reporter.Context) is
  begin
    if native_wayland_environment then
      Clair.Test.Reporter.run_scenario
        (reporter,
         "Repeated Wayland native and Guiyom close teardown remains stable",
         test_repeated_window_runtime_teardown'access);
      Clair.Test.Reporter.run_scenario
        (reporter,
         "Real Wayland executor event-loop loss retains Session logic",
         test_native_executor_loop_loss_preserves_session_logic'access);
      Clair.Test.Reporter.run_scenario
        (reporter,
         "In-flight Wayland callback retains its Display through teardown",
         test_inflight_callback_borrow_survives_teardown'access);
    end if;
  end run;

end Tests.Wayland_Provider_Teardown;
