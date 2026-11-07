-- ============================================================================
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
-- Pure original Split_Pane arithmetic, shared by Legacy and Prepared.
package Guiyom.Widget.Split_Pane.Planning is
  type Allocation_Result is record
    leading, trailing : Guiyom.Rect := (others => 0);
    divider, hit : Guiyom.Rect := (others => 0);
    actual, minimum, maximum : Guiyom.Extent := 0;
    active : Boolean := False;
  end record;

  function measure_two
    (orientation : Orientation_Kind;
     preferred_split, divider : Guiyom.Extent;
     leading, trailing : Guiyom.Measure_Result) return Guiyom.Measure_Result;

  function arrange_two
    (orientation : Orientation_Kind;
     preferred_split : Guiyom.Extent;
     scales : Guiyom.Scale_Set;
     allocation : Guiyom.Rect;
     leading, trailing : Guiyom.Measure_Result) return Allocation_Result;

  function effective_split
    (preferred, minimum, maximum : Guiyom.Extent) return Guiyom.Extent;
end Guiyom.Widget.Split_Pane.Planning;
