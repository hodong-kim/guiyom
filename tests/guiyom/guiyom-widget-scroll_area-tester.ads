-- ============================================================================
-- guiyom-widget-scroll_area-tester.ads
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
package Guiyom.Widget.Scroll_Area.Tester is

  -- Test-only, per-invocation failure points before and after each owned
  -- child transition. No process-wide fault switch or public SDK entry point.
  type Failure_Point is
    (Viewport_Pending, Viewport_Adopted,
     Horizontal_Pending, Horizontal_Adopted,
     Vertical_Pending, Vertical_Adopted);

  type Failure_Result is record
    original_storage_error : Boolean := False;
    area_retired : Boolean := False;
    pending_retired : Boolean := False;
  end record;

  function exercise_construction_failure
    (point : Failure_Point) return Failure_Result;

  -- Test-only derived Area; only the indexed pre-commit hook is changed.
  -- Caller owns the returned Widget through ordinary Widget destruction.
  function create_precommit_fault_area return Scroll_Area_Access;
  procedure fail_next_precommit_detach_for_test
    (self  : in out Object'class;
     index : Positive);

end Guiyom.Widget.Scroll_Area.Tester;
