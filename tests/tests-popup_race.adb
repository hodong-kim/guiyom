-- ============================================================================
-- tests-popup_race.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Ada.Exceptions;
with Clair.Event_Loop;
with Clair.Log;
with Clair.Status;
with Clair.Test.Assertions;
with Guiyom.Event_Loop_Test_Support;
with Guiyom.Session;
with Guiyom.Session.Event_Source;
with Guiyom.Session.Runtime_Fixture;
with Guiyom.Widget;
with Guiyom.Widget.Window;
with Guiyom.Widget.Window.Presentation;
with Guiyom.Widget.Window.Tester;
with Guiyom.Widget.Button;
with Guiyom.Events;

package body Tests.Popup_Race is

  use type Guiyom.Widget.Widget_Access;
  use type Clair.Status.Code;

  procedure require_ok
    (status  : Clair.Status.Code;
     message : String) is
  begin
    if status /= Clair.Status.OK then
      raise Program_Error with message;
    end if;
  end require_ok;

  is_shutting_down  : Boolean := False with atomic;
  popup_task_failed : Boolean := False with atomic;
  event_task_failed : Boolean := False with atomic;

  -----------------------------------------------------------------------------
  -- Popup visibility churn task.
  -----------------------------------------------------------------------------
  task type Popup_Task
    (win : access Guiyom.Widget.Window.Handle)
  is
    entry start;
  end Popup_Task;

  task body Popup_Task is
    popup : Guiyom.Widget.Button.Button_Access;
  begin
    accept start;

    for i in 1 .. 100_000 loop
      exit when is_shutting_down;

      popup := Guiyom.Widget.Button.create ("Popup");

      Guiyom.Widget.Window.Presentation.show_popup (win.all, popup => Guiyom.Widget.Widget_Access(popup),
         x     => 10,
         y     => 10);

      delay 0.0001;

      Guiyom.Widget.Window.Presentation.hide_popup (win.all);

      delay 0.0001;
    end loop;

  exception
    when e : others =>
      popup_task_failed := True;
      Clair.Log.error
        ("Tests.Popup_Race.Popup_Task: " &
         Ada.Exceptions.Exception_Information (e));
  end Popup_Task;

  -----------------------------------------------------------------------------
  -- Concurrent popup event routing stress.
  -----------------------------------------------------------------------------
  task type Event_Task
    (win : access Guiyom.Widget.Window.Handle)
  is
    entry start;
  end Event_Task;

  task body Event_Task is
    ev_motion : aliased Guiyom.Events.Event :=
      (kind => Guiyom.Events.Mouse_Motion,
       others => <>);

    ev_press : aliased Guiyom.Events.Event :=
      (kind => Guiyom.Events.Mouse_Button_Press,
       button => (x => 0, y => 0, which => Guiyom.Events.Left, others => <>),
       others => <>);
  begin
    accept start;

    ev_motion.motion.x := 15;
    ev_motion.motion.y := 15;

    ev_press.button.x := 15;
    ev_press.button.y := 15;

    for i in 1 .. 100_000 loop
      exit when is_shutting_down;

      Guiyom.Widget.Window.Tester.dispatch_event_for_test
        (win.all, Guiyom.Events.Mouse_Motion, ev_motion'access);

      Guiyom.Widget.Window.Tester.dispatch_event_for_test
        (win.all, Guiyom.Events.Mouse_Button_Press, ev_press'access);

      delay 0.0001;
    end loop;

  exception
    when e : others =>
      event_task_failed := True;
      Clair.Log.error
        ("Tests.Popup_Race.Event_Task: " &
         Ada.Exceptions.Exception_Information (e));
  end Event_Task;

  -----------------------------------------------------------------------------
  -- Scenario Runner
  -----------------------------------------------------------------------------
  procedure test_popup_visibility_and_event_routing_race
    (reporter : in out Clair.Test.Reporter.Context)
  is
    main_loop : aliased Clair.Event_Loop.Context;
    session   : aliased Guiyom.Session.Context;
    win       : aliased Guiyom.Widget.Window.Handle
              := Guiyom.Widget.Window.NULL_HANDLE;

    main_loop_initialized : Boolean := False;
    session_initialized   : Boolean := False;
    cleanup_completed     : Boolean := False;
    event_source          : Guiyom.Session.Event_Source.Context;
    status                : Clair.Status.Code;

    procedure cleanup is
    begin
      if cleanup_completed then
        return;
      end if;

      cleanup_completed := True;

      if main_loop_initialized then
        declare
          remove_status : constant Clair.Status.Code :=
            Guiyom.Event_Loop_Test_Support.unregister_or_fail_stop (event_source);
          pragma unreferenced (remove_status);
        begin
          null;
        end;
      end if;

      if not win.is_null then
        Guiyom.Widget.Window.destroy (win);
      end if;

      if session_initialized then
        Guiyom.Session.Runtime_Fixture.finalize (session);
        session_initialized := False;
      end if;

      if main_loop_initialized then
        declare
          finalize_status : constant Clair.Status.Code :=
            Clair.Event_Loop.finalize (main_loop);
          pragma unreferenced (finalize_status);
        begin
          null;
        end;
        main_loop_initialized := False;
      end if;
    end cleanup;
  begin
    is_shutting_down  := False;
    popup_task_failed := False;
    event_task_failed := False;

    status := Clair.Event_Loop.initialize (main_loop);
    require_ok (status, "popup race event loop initialize failed");
    main_loop_initialized := True;

    Guiyom.Session.Runtime_Fixture.initialize (session);
    session_initialized := True;

    status := Guiyom.Session.Event_Source.register
      (self       => event_source,
       event_loop => main_loop'unchecked_access,
       session    => session'unchecked_access);
    require_ok (status, "popup race event source registration failed");

    win := Guiyom.Widget.Window.create
             (context             => session'unchecked_access,
              initial_client_size =>
                (width  => Guiyom.Extent(640),
                 height => Guiyom.Extent(480)),
              title               => "Popup Race");

    win.set_activation_mode (Guiyom.No_Activate);
    win.set_visible (True);

    declare
      first_popup_runner  : Popup_Task (win'access);
      second_popup_runner : Popup_Task (win'access);
      event_runner        : Event_Task (win'access);

      dummy_timer : Clair.Event_Loop.Source_Handle;
      stop_handler : aliased Guiyom.Event_Loop_Test_Support.Stop_Context;
    begin
      first_popup_runner.start;
      second_popup_runner.start;
      event_runner.start;

      stop_handler.main_loop := main_loop'unchecked_access;

      status := Clair.Event_Loop.add_timer
        (self     => main_loop,
         interval => 3000,
         callback         => Guiyom.Event_Loop_Test_Support.stop_callback'access,
         callback_context => stop_handler'address,
         one_shot => True,
         source   => dummy_timer);
      require_ok (status, "popup race timer registration failed");

      status := Clair.Event_Loop.run (main_loop);
      require_ok (status, "popup race event loop run failed");

      is_shutting_down := True;
    end;

    Clair.Test.Assertions.assert_false
      (reporter,
       popup_task_failed,
       "Popup visibility churn task must not report an exception.");

    Clair.Test.Assertions.assert_false
      (reporter,
       event_task_failed,
       "Popup event routing task must not report an exception.");

    Clair.Test.Assertions.assert_equal_natural
      (reporter,
       Guiyom.Widget.Window.Tester.overlay_count_for_test (win),
       0,
       "Popup churn must not leave deferred or orphan overlay entries.");

    Clair.Test.Assertions.assert_equal_natural
      (reporter,
       Guiyom.Widget.Window.Tester.active_overlay_count_for_test (win),
       0,
       "Popup churn must not leave an active orphan overlay.");

    Clair.Test.Assertions.assert_equal_natural
      (reporter,
       Natural
         (Guiyom.Widget.Window.Tester.popup_overlay_id_for_test (win)),
       Natural(Guiyom.Widget.Window.Presentation.NULL_OVERLAY_ID),
       "Popup churn must clear the current popup overlay id.");

    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Widget.Window.Tester.popup_owner_for_test (win) = null,
       "Popup churn must clear the current popup owner.");

    cleanup;
  exception
    when others =>
      is_shutting_down := True;
      cleanup;
      raise;
  end test_popup_visibility_and_event_routing_race;

  -----------------------------------------------------------------------------
  -- Public Runner
  -----------------------------------------------------------------------------
  procedure run (reporter : in out Clair.Test.Reporter.Context) is
  begin
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Popup visibility and event routing race",
       test_popup_visibility_and_event_routing_race'access);
  end run;

end Tests.Popup_Race;
