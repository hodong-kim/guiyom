-- ============================================================================
-- guiyom-widget-layout-proportional.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
package body Guiyom.Widget.Layout.Proportional is

  function two_part_floor
    (amount : Guiyom.Extent;
     part   : Guiyom.Extent;
     other  : Guiyom.Extent)
  return Guiyom.Extent
  is
    total : constant Wide_Unsigned :=
      add_wide (to_wide (U64(part)), to_wide (U64(other)));
  begin
    return multiply_divide_floor
      (amount, to_wide (U64(part)), total);
  end two_part_floor;

end Guiyom.Widget.Layout.Proportional;
