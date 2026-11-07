-- ============================================================================
-- tests-protocol_rendering.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Guiyom.Protocol.Rendering;
with Clair.Test.Assertions;

package body Tests.Protocol_Rendering is

  procedure test_window_paint_obligation_is_durable_and_coalesced
    (reporter : in out Clair.Test.Reporter.Context)
  is
    paint_pending : Boolean := False;
    rearm_pending : Boolean := False;
    should_schedule : Boolean;
  begin
    should_schedule :=
      Guiyom.Protocol.Rendering.request_window_paint_locked
        (paint_pending, rearm_pending);

    Clair.Test.Assertions.assert_true
      (reporter,
       should_schedule and then paint_pending and then not rearm_pending,
       "First Window invalidation must create one durable paint obligation.");

    should_schedule :=
      Guiyom.Protocol.Rendering.request_window_paint_locked
        (paint_pending, rearm_pending);

    Clair.Test.Assertions.assert_true
      (reporter,
       not should_schedule and then paint_pending and then rearm_pending,
       "Repeated invalidation must coalesce scheduling and retain one rearm.");
  end test_window_paint_obligation_is_durable_and_coalesced;

  procedure run (reporter : in out Clair.Test.Reporter.Context) is
  begin
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Window paint obligation is durable and coalesced",
       test_window_paint_obligation_is_durable_and_coalesced'access);

  end run;

end Tests.Protocol_Rendering;
