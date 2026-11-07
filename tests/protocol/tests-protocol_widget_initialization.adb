-- ============================================================================
-- tests-protocol_widget_initialization.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Clair.Test.Assertions;
with Guiyom.Protocol.Widget_Initialization;

package body Tests.Protocol_Widget_Initialization is

  use type Guiyom.Protocol.Widget_Initialization.State;

  procedure test_successful_single_attempt
    (reporter : in out Clair.Test.Reporter.Context)
  is
    state : Guiyom.Protocol.Widget_Initialization.State :=
      Guiyom.Protocol.Widget_Initialization.Uninitialized;
  begin
    Guiyom.Protocol.Widget_Initialization.begin_initialize_locked (state);
    Clair.Test.Assertions.assert_true
      (reporter,
       state = Guiyom.Protocol.Widget_Initialization.Initializing,
       "Initialization begin must enter Initializing.");

    Guiyom.Protocol.Widget_Initialization.commit_initialize_locked (state);
    Clair.Test.Assertions.assert_true
      (reporter,
       state = Guiyom.Protocol.Widget_Initialization.Initialized,
       "Initialization commit must enter Initialized.");

    Guiyom.Protocol.Widget_Initialization.require_initialized_locked (state);
  end test_successful_single_attempt;

  procedure test_repeated_attempt_is_rejected
    (reporter : in out Clair.Test.Reporter.Context)
  is
    state : Guiyom.Protocol.Widget_Initialization.State :=
      Guiyom.Protocol.Widget_Initialization.Uninitialized;
    raised_error : Boolean := False;
  begin
    Guiyom.Protocol.Widget_Initialization.begin_initialize_locked (state);
    Guiyom.Protocol.Widget_Initialization.commit_initialize_locked (state);

    begin
      Guiyom.Protocol.Widget_Initialization.begin_initialize_locked (state);
    exception
      when Program_Error =>
        raised_error := True;
    end;

    Clair.Test.Assertions.assert_true
      (reporter,
       raised_error and then
       state = Guiyom.Protocol.Widget_Initialization.Initialized,
       "A completed instance must reject a second initialization attempt.");
  end test_repeated_attempt_is_rejected;

  procedure test_failed_attempt_is_terminal
    (reporter : in out Clair.Test.Reporter.Context)
  is
    state : Guiyom.Protocol.Widget_Initialization.State :=
      Guiyom.Protocol.Widget_Initialization.Uninitialized;
    raised_error : Boolean := False;
  begin
    Guiyom.Protocol.Widget_Initialization.begin_initialize_locked (state);
    Guiyom.Protocol.Widget_Initialization.fail_initialize_locked (state);

    begin
      Guiyom.Protocol.Widget_Initialization.begin_initialize_locked (state);
    exception
      when Program_Error =>
        raised_error := True;
    end;

    Clair.Test.Assertions.assert_true
      (reporter,
       raised_error and then
       state = Guiyom.Protocol.Widget_Initialization.Failed,
       "A failed instance must remain terminal and reject retry.");
  end test_failed_attempt_is_terminal;

  procedure test_unmatched_completion_is_rejected
    (reporter : in out Clair.Test.Reporter.Context)
  is
    state : Guiyom.Protocol.Widget_Initialization.State :=
      Guiyom.Protocol.Widget_Initialization.Uninitialized;
    commit_failed : Boolean := False;
    failure_failed : Boolean := False;
  begin
    begin
      Guiyom.Protocol.Widget_Initialization.commit_initialize_locked (state);
    exception
      when Program_Error =>
        commit_failed := True;
    end;

    begin
      Guiyom.Protocol.Widget_Initialization.fail_initialize_locked (state);
    exception
      when Program_Error =>
        failure_failed := True;
    end;

    Clair.Test.Assertions.assert_true
      (reporter,
       commit_failed and then failure_failed and then
       state = Guiyom.Protocol.Widget_Initialization.Uninitialized,
       "Unmatched completion paths must reject without state mutation.");
  end test_unmatched_completion_is_rejected;

  procedure run (reporter : in out Clair.Test.Reporter.Context) is
  begin
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Widget initialization succeeds once",
       test_successful_single_attempt'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Widget initialization rejects retry",
       test_repeated_attempt_is_rejected'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Widget initialization failure is terminal",
       test_failed_attempt_is_terminal'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Widget initialization rejects unmatched completion",
       test_unmatched_completion_is_rejected'access);
  end run;

end Tests.Protocol_Widget_Initialization;
