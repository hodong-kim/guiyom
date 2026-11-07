-- ============================================================================
-- guiyom-display-raster_budget.ads
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Guiyom.Raster_Allocation;

package Guiyom.Display.Raster_Budget is

  -- Internal EBRA wiring. The borrowed Runtime-generation control must bind
  -- before Display resources exist; equal rebinding is idempotent.
  procedure bind
    (self   : in out Guiyom.Display.Context'class;
     budget : not null Guiyom.Raster_Allocation.Budget_Access;
     waiter : not null Guiyom.Raster_Allocation.Waiter_Access);

end Guiyom.Display.Raster_Budget;
