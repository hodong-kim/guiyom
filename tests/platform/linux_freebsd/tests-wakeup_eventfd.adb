-- ============================================================================
-- tests-wakeup_eventfd.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Clair.IO;
with Clair.Status;
with Clair.Test.Assertions;
with Guiyom.Wakeup;
with Guiyom.Wakeup.Tester;
with Interfaces;

package body Tests.Wakeup_Eventfd is

  use type Clair.IO.Byte_Count;
  use type Clair.Status.Code;
  use type Interfaces.Unsigned_64;

  procedure signal_overflow_remains_a_coalesced_opportunity
    (reporter : in out Clair.Test.Reporter.Context)
  is
    wakeup : Guiyom.Wakeup.Context;
    value  : aliased constant Interfaces.Unsigned_64
           := Interfaces.Unsigned_64'last - 1;
    bytes  : Clair.IO.Byte_Count;
    found  : Boolean;
    status : Clair.Status.Code;
  begin
    status := Guiyom.Wakeup.initialize (wakeup);
    Clair.Test.Assertions.assert_equal_integer
      (reporter, Integer(status), Integer(Clair.Status.OK),
       "eventfd wakeup initialization must succeed");

    status := Clair.IO.write
      (Guiyom.Wakeup.get_fd (wakeup), value'address,
       Clair.IO.Byte_Count(8), bytes);
    Clair.Test.Assertions.assert_true
      (reporter, status = Clair.Status.OK and then bytes = 8,
       "test setup must saturate the eventfd counter");

    status := Guiyom.Wakeup.signal (wakeup);
    Clair.Test.Assertions.assert_equal_integer
      (reporter, Integer(status), Integer(Clair.Status.OK),
       "eventfd EAGAIN must remain a successful coalesced wakeup");

    Guiyom.Wakeup.Tester.try_consume (wakeup, found);
    Clair.Test.Assertions.assert_true
      (reporter, found, "saturated eventfd must remain consumable");
    Guiyom.Wakeup.Tester.try_consume (wakeup, found);
    Clair.Test.Assertions.assert_false
      (reporter, found, "consuming the saturated eventfd must restore " &
                        "baseline");

    status := Guiyom.Wakeup.finalize (wakeup);
    Clair.Test.Assertions.assert_equal_integer
      (reporter, Integer(status), Integer(Clair.Status.OK),
       "eventfd wakeup finalization must succeed");
  exception
    when others =>
      status := Guiyom.Wakeup.finalize (wakeup);
      raise;
  end signal_overflow_remains_a_coalesced_opportunity;

  procedure run (reporter : in out Clair.Test.Reporter.Context) is
  begin
    Clair.Test.Reporter.run_scenario
      (reporter, "eventfd overflow remains a coalesced processing opportunity",
       signal_overflow_remains_a_coalesced_opportunity'access);
  end run;

end Tests.Wakeup_Eventfd;
