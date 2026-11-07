-- ============================================================================
-- tests-runtime_assumptions.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Ada.Unchecked_Deallocation;
with Clair.Test.Assertions;

package body Tests.Runtime_Assumptions is

  shutdown_count : Natural := 0;

  type Probe is limited null record;

  procedure shutdown (self : in out Probe)
  is
    pragma unreferenced (self);
  begin
    shutdown_count := shutdown_count + 1;
  end shutdown;

  type Probe_Access is access all Probe;

  procedure free_probe is new Ada.Unchecked_Deallocation
    (Probe, Probe_Access);

  procedure release_probe (ptr : in out Probe_Access) is
  begin
    if ptr /= null then
      free_probe (ptr);
    end if;
  end release_probe;

  procedure test_explicit_shutdown_before_unchecked_deallocation
    (reporter : in out Clair.Test.Reporter.Context)
  is
    ptr : Probe_Access := new Probe;
  begin
    shutdown_count := 0;

    shutdown (ptr.all);

    Clair.Test.Assertions.assert_equal_natural
      (reporter,
       shutdown_count,
       1,
       "Explicit shutdown must run before unchecked deallocation.");

    release_probe (ptr);

    Clair.Test.Assertions.assert_equal_natural
      (reporter,
       shutdown_count,
       1,
       "Explicit shutdown count must remain unchanged after deallocation.");
  exception
    when others =>
      release_probe (ptr);
      raise;
  end test_explicit_shutdown_before_unchecked_deallocation;

  procedure run (reporter : in out Clair.Test.Reporter.Context) is
  begin
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Explicit shutdown before unchecked deallocation",
       test_explicit_shutdown_before_unchecked_deallocation'access);
  end run;

end Tests.Runtime_Assumptions;
