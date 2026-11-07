-- ============================================================================
-- tests-windows_provider_teardown.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Clair.Test.Assertions;
with Guiyom.Events;
with Guiyom.Display.Windows.Tester;
with Guiyom.Session;
with Guiyom.Session.Runtime_Fixture;
with Guiyom.Widget.Window;
with Guiyom.Widget.Window.Tester;

package body Tests.Windows_Provider_Teardown is

  ITERATIONS : constant Positive := 32;

  procedure test_repeated_window_runtime_teardown
    (reporter : in out Clair.Test.Reporter.Context)
  is
    completed : Natural := 0;
  begin
    for iteration in 1 .. ITERATIONS loop
      declare
        session : aliased Guiyom.Session.Context;
        window  : Guiyom.Widget.Window.Handle :=
          Guiyom.Widget.Window.NULL_HANDLE;
        initialized : Boolean := False;
        press : aliased constant Guiyom.Events.Event :=
          (kind   => Guiyom.Events.Mouse_Button_Press,
           source => Guiyom.Events.Synthetic_Input,
           button =>
             (x => 20, y => 20, which => Guiyom.Events.Left, others => <>),
           others => <>);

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
        window      := Guiyom.Widget.Window.create
                         (context             => session'unchecked_access,
                          initial_client_size =>
                            (width  => Guiyom.Extent(320),
                             height => Guiyom.Extent(240)),
                          title               => "Windows Provider Teardown");
        window.set_activation_mode (Guiyom.No_Activate);
        Guiyom.Widget.Window.Tester.dispatch_event_for_test
          (window, Guiyom.Events.Mouse_Button_Press, press'access);
        Guiyom.Widget.Window.destroy (window);
        Guiyom.Session.Runtime_Fixture.finalize (session);
        initialized := False;
        completed   := completed + 1;
      exception
        when others =>
          cleanup;
          raise;
      end;
    end loop;

    Clair.Test.Assertions.assert_equal_natural
      (reporter, completed, ITERATIONS,
       "Repeated Windows Provider teardown must complete every iteration.");
  end test_repeated_window_runtime_teardown;

  procedure test_native_owner_transitions
    (reporter : in out Clair.Test.Reporter.Context)
  is
  begin
    Guiyom.Display.Windows.Tester.verify_native_owner_transitions;
    Clair.Test.Assertions.assert_true
      (reporter, True, "Native owner transitions and rejection checks completed");
  end test_native_owner_transitions;

  procedure run (reporter : in out Clair.Test.Reporter.Context) is
  begin
    Clair.Test.Reporter.run_scenario
      (reporter, "Native owner updates are idempotent and reject invalid handles",
       test_native_owner_transitions'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Repeated Windows Provider teardown remains deterministic",
       test_repeated_window_runtime_teardown'access);
  end run;

end Tests.Windows_Provider_Teardown;
