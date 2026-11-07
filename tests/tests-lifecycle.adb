-- ============================================================================
-- tests-lifecycle.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Clair.Test.Assertions;
with Guiyom.Session;
with Guiyom.Session.Runtime_Fixture;

package body Tests.Lifecycle is

  procedure test_documented_repeated_initialization
    (reporter : in out Clair.Test.Reporter.Context)
  is
    pragma unreferenced (reporter);
    session : Guiyom.Session.Context;

    procedure cleanup is
    begin
      Guiyom.Session.Runtime_Fixture.finalize (session);
    exception
      when others =>
        null;
    end cleanup;
  begin
    Guiyom.Session.Runtime_Fixture.initialize (session);
    Guiyom.Session.Runtime_Fixture.initialize (session);
    Guiyom.Session.Runtime_Fixture.finalize (session);
  exception
    when others =>
      cleanup;
      raise;
  end test_documented_repeated_initialization;

  procedure test_closed_session_rejects_finalize
    (reporter : in out Clair.Test.Reporter.Context)
  is
    session  : Guiyom.Session.Context;
    rejected : Boolean := False;

    procedure cleanup is
    begin
      Guiyom.Session.Runtime_Fixture.finalize (session);
    exception
      when others =>
        null;
    end cleanup;
  begin
    Guiyom.Session.Runtime_Fixture.initialize (session);
    Guiyom.Session.Runtime_Fixture.finalize (session);

    begin
      Guiyom.Session.finalize (session);
    exception
      when Program_Error =>
        rejected := True;
    end;

    Clair.Test.Assertions.assert_equal_boolean
      (reporter,
       rejected,
       True,
       "Finalization of a Closed Session must be rejected.");
  exception
    when others =>
      cleanup;
      raise;
  end test_closed_session_rejects_finalize;

  procedure run (reporter : in out Clair.Test.Reporter.Context) is
  begin
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Documented repeated initialization",
       test_documented_repeated_initialization'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Closed Session rejects finalization",
       test_closed_session_rejects_finalize'access);
  end run;

end Tests.Lifecycle;
