-- ============================================================================
-- guiyom-runtime-tester.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
package body Guiyom.Runtime.Tester is

  procedure set_generation
    (lease      : in out Session_Lease;
     value      : Generation) is
  begin
    lease.generation_id := value;
  end set_generation;

  function raster_budget_snapshot
    (self : Guiyom.Runtime.Context)
     return Guiyom.Raster_Allocation.Budget_Snapshot is
  begin
    return Guiyom.Raster_Allocation.snapshot (self.raster_budget);
  end raster_budget_snapshot;

end Guiyom.Runtime.Tester;
