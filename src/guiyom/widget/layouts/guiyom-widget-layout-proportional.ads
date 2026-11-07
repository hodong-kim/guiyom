-- ============================================================================
-- guiyom-widget-layout-proportional.ads
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
package Guiyom.Widget.Layout.Proportional is

  -- Implementation-only adapter to the shared exact layout arithmetic.
  function two_part_floor
    (amount : Guiyom.Extent;
     part   : Guiyom.Extent;
     other  : Guiyom.Extent)
  return Guiyom.Extent;

end Guiyom.Widget.Layout.Proportional;
