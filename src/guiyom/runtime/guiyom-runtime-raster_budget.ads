-- ============================================================================
-- guiyom-runtime-raster_budget.ads
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Guiyom.Raster_Allocation;

package Guiyom.Runtime.Raster_Budget is

  -- Internal lifetime bridge. The returned control is borrowed only while the
  -- supplied Session lease remains active for this exact Runtime generation.
  function borrow
    (self  : aliased in out Guiyom.Runtime.Context;
     lease : Guiyom.Runtime.Session_Lease)
     return Guiyom.Raster_Allocation.Budget_Access;

end Guiyom.Runtime.Raster_Budget;
