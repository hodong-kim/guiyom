-- ============================================================================
-- guiyom-runtime-tester.ads
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Guiyom.Raster_Allocation;

package Guiyom.Runtime.Tester is

  procedure set_generation
    (lease      : in out Session_Lease;
     value      : Generation);

  function raster_budget_snapshot
    (self : Guiyom.Runtime.Context)
     return Guiyom.Raster_Allocation.Budget_Snapshot;

end Guiyom.Runtime.Tester;
