-- ============================================================================
-- guiyom-runtime-raster_budget.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
package body Guiyom.Runtime.Raster_Budget is

  function borrow
    (self  : aliased in out Guiyom.Runtime.Context;
     lease : Guiyom.Runtime.Session_Lease)
     return Guiyom.Raster_Allocation.Budget_Access
  is
    budget_state : Guiyom.Raster_Allocation.Budget_Snapshot;
  begin
    if not lease.active or else
       lease.owner /= self'unchecked_access or else
       lease.generation_id /= Guiyom.Runtime.get_generation (self)
    then
      raise Program_Error with
        "Guiyom.Runtime.Raster_Budget: invalid Session lease";
    end if;

    budget_state := Guiyom.Raster_Allocation.snapshot (self.raster_budget);
    if not budget_state.active then
      raise Program_Error with
        "Guiyom.Runtime.Raster_Budget: Runtime budget is inactive";
    end if;

    return self.raster_budget'unchecked_access;
  end borrow;

end Guiyom.Runtime.Raster_Budget;
