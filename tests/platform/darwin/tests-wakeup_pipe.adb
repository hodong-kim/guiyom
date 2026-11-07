-- ============================================================================
-- tests-wakeup_pipe.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Clair.IO;
with Clair.Status;
with Clair.Test.Assertions;
with Guiyom.Wakeup;
with Guiyom.Wakeup.Tester;

package body Tests.Wakeup_Pipe is

  use type Clair.IO.Descriptor;

  procedure signals_coalesce_into_one_processing_opportunity
    (reporter : in out Clair.Test.Reporter.Context)
  is
    wakeup : Guiyom.Wakeup.Context;
    found  : Boolean;
    status : Clair.Status.Code;
  begin
    status := Guiyom.Wakeup.initialize (wakeup);
    Clair.Test.Assertions.assert_equal_integer
      (reporter, Integer (status), Integer (Clair.Status.OK),
       "Darwin wakeup initialization must succeed");
    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Wakeup.get_fd (wakeup) /= Clair.IO.INVALID_DESCRIPTOR,
       "Darwin wakeup must expose a wait descriptor");

    status := Guiyom.Wakeup.signal (wakeup);
    Clair.Test.Assertions.assert_equal_integer
      (reporter, Integer (status), Integer (Clair.Status.OK),
       "first Darwin wakeup signal must succeed");
    status := Guiyom.Wakeup.signal (wakeup);
    Clair.Test.Assertions.assert_equal_integer
      (reporter, Integer (status), Integer (Clair.Status.OK),
       "duplicate Darwin wakeup signal must succeed");

    status := Guiyom.Wakeup.consume (wakeup);
    Clair.Test.Assertions.assert_equal_integer
      (reporter, Integer (status), Integer (Clair.Status.OK),
       "Darwin wakeup consume must succeed");

    Guiyom.Wakeup.Tester.try_consume (wakeup, found);
    Clair.Test.Assertions.assert_false
      (reporter, found,
       "one consume must coalesce the queued Darwin wakeup hints");

    status := Guiyom.Wakeup.signal (wakeup);
    Clair.Test.Assertions.assert_equal_integer
      (reporter, Integer (status), Integer (Clair.Status.OK),
       "Darwin wakeup must remain reusable after consume");
    Guiyom.Wakeup.Tester.try_consume (wakeup, found);
    Clair.Test.Assertions.assert_true
      (reporter, found,
       "a later Darwin wakeup signal must remain observable");

    status := Guiyom.Wakeup.finalize (wakeup);
    Clair.Test.Assertions.assert_equal_integer
      (reporter, Integer (status), Integer (Clair.Status.OK),
       "Darwin wakeup finalization must succeed");
    Clair.Test.Assertions.assert_false
      (reporter, Guiyom.Wakeup.is_initialized (wakeup),
       "successful finalization must release Darwin wakeup ownership");
    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Wakeup.get_fd (wakeup) = Clair.IO.INVALID_DESCRIPTOR,
       "finalized Darwin wakeup must not expose a stale descriptor");
  exception
    when others =>
      if Guiyom.Wakeup.is_initialized (wakeup) then
        status := Guiyom.Wakeup.finalize (wakeup);
      end if;
      raise;
  end signals_coalesce_into_one_processing_opportunity;

  procedure run (reporter : in out Clair.Test.Reporter.Context) is
  begin
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Darwin descriptor wakeup coalesces processing opportunities",
       signals_coalesce_into_one_processing_opportunity'access);
  end run;

end Tests.Wakeup_Pipe;
