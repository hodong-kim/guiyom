-- ============================================================================
-- tests-protocol_events.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Guiyom;
with Guiyom.Events;
with Guiyom.Protocol.Events;
with Clair.Test.Assertions;

package body Tests.Protocol_Events is

  use type Guiyom.Window_Handle;
  use type Guiyom.Events.Event_Source;

  procedure test_native_crossing_requires_window_id
    (reporter : in out Clair.Test.Reporter.Context)
  is
    enter_event : constant Guiyom.Events.Event :=
      (kind      => Guiyom.Events.Mouse_Enter,
       source    => Guiyom.Events.Native_Input,
       window_id => Guiyom.NULL_WINDOW_HANDLE,
       others    => <>);

    leave_event : constant Guiyom.Events.Event :=
      (kind      => Guiyom.Events.Mouse_Leave,
       source    => Guiyom.Events.Native_Input,
       window_id => Guiyom.NULL_WINDOW_HANDLE,
       others    => <>);
  begin
    Clair.Test.Assertions.assert_equal_boolean
      (reporter,
       Guiyom.Protocol.Events.passes_widget_event_protocol_guard (enter_event),
       False,
       "Native Mouse_Enter without window_id must not be routable.");

    Clair.Test.Assertions.assert_equal_boolean
      (reporter,
       Guiyom.Protocol.Events.passes_widget_event_protocol_guard (leave_event),
       False,
       "Native Mouse_Leave without window_id must not be routable.");
  end test_native_crossing_requires_window_id;

  procedure test_synthetic_crossing_may_be_targetless
    (reporter : in out Clair.Test.Reporter.Context)
  is
    enter_event : constant Guiyom.Events.Event :=
      (kind      => Guiyom.Events.Mouse_Enter,
       source    => Guiyom.Events.Synthetic_Input,
       window_id => Guiyom.NULL_WINDOW_HANDLE,
       others    => <>);
  begin
    Clair.Test.Assertions.assert_equal_boolean
      (reporter,
       Guiyom.Protocol.Events.passes_widget_event_protocol_guard (enter_event),
       True,
       "Synthetic Mouse_Enter may be targetless at the protocol guard.");
  end test_synthetic_crossing_may_be_targetless;

  procedure test_native_crossing_constructor_sets_window_id
    (reporter : in out Clair.Test.Reporter.Context)
  is
    handle : constant Guiyom.Window_Handle := 42;

    enter_event : constant Guiyom.Events.Event :=
      Guiyom.Protocol.Events.make_native_crossing_event
        (Guiyom.Events.Mouse_Enter, handle);

    leave_event : constant Guiyom.Events.Event :=
      Guiyom.Protocol.Events.make_native_crossing_event
        (Guiyom.Events.Mouse_Leave, handle);
  begin
    Clair.Test.Assertions.assert_equal_boolean
      (reporter,
       enter_event.window_id = handle,
       True,
       "Native Mouse_Enter constructor must preserve window_id.");

    Clair.Test.Assertions.assert_equal_boolean
      (reporter,
       enter_event.source = Guiyom.Events.Native_Input,
       True,
       "Native Mouse_Enter constructor must set Native_Input.");

    Clair.Test.Assertions.assert_equal_boolean
      (reporter,
       leave_event.window_id = handle,
       True,
       "Native Mouse_Leave constructor must preserve window_id.");

    Clair.Test.Assertions.assert_equal_boolean
      (reporter,
       leave_event.source = Guiyom.Events.Native_Input,
       True,
       "Native Mouse_Leave constructor must set Native_Input.");
  end test_native_crossing_constructor_sets_window_id;

  procedure test_native_crossing_constructor_rejects_null_window_id
    (reporter : in out Clair.Test.Reporter.Context)
  is
    raised : Boolean := False;
  begin
    begin
      declare
        ev : constant Guiyom.Events.Event :=
          Guiyom.Protocol.Events.make_native_crossing_event
            (Guiyom.Events.Mouse_Enter, Guiyom.NULL_WINDOW_HANDLE);
        pragma unreferenced (ev);
      begin
        null;
      end;
    exception
      when Program_Error =>
        raised := True;
    end;

    Clair.Test.Assertions.assert_equal_boolean
      (reporter,
       raised,
       True,
       "Native crossing constructor must reject NULL_WINDOW_HANDLE.");
  end test_native_crossing_constructor_rejects_null_window_id;

  procedure run (reporter : in out Clair.Test.Reporter.Context) is
  begin
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Native crossing events require window_id",
       test_native_crossing_requires_window_id'access);

    Clair.Test.Reporter.run_scenario
      (reporter,
       "Synthetic crossing events may be targetless",
       test_synthetic_crossing_may_be_targetless'access);

    Clair.Test.Reporter.run_scenario
      (reporter,
       "Native crossing constructor sets window_id",
       test_native_crossing_constructor_sets_window_id'access);

    Clair.Test.Reporter.run_scenario
      (reporter,
       "Native crossing constructor rejects null window_id",
       test_native_crossing_constructor_rejects_null_window_id'access);

  end run;

end Tests.Protocol_Events;
