-- ============================================================================
-- guiyom-display-raster_budget.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
package body Guiyom.Display.Raster_Budget is

  use type Guiyom.Raster_Allocation.Budget_Access;
  use type Guiyom.Raster_Allocation.Waiter_Access;
  use type Guiyom.Raster_Allocation_Byte_Count;

  procedure bind
    (self   : in out Guiyom.Display.Context'class;
     budget : not null Guiyom.Raster_Allocation.Budget_Access;
     waiter : not null Guiyom.Raster_Allocation.Waiter_Access)
  is
    budget_state : constant Guiyom.Raster_Allocation.Budget_Snapshot :=
      Guiyom.Raster_Allocation.snapshot (budget.all);
  begin
    if not budget_state.active or else budget_state.capacity_bytes = 0 then
      raise Program_Error with
        "Guiyom.Display: raster allocation budget must be active";
    end if;

    self.pool_mutex.lock;
    begin
      if not self.raster_budget_bound then
        for index in self.pool'range loop
          if self.pool(index).res /= null then
            raise Program_Error with
              "Guiyom.Display: raster allocation budget must bind before resources";
          end if;
        end loop;

        self.raster_budget        := budget;
        self.raster_budget_waiter := waiter;
        self.raster_budget_bound  := True;
      elsif self.raster_budget /= budget or else
            self.raster_budget_waiter /= waiter
      then
        raise Program_Error with
          "Guiyom.Display: raster allocation budget rebinding is not allowed";
      end if;
    exception
      when others =>
        self.pool_mutex.unlock;
        raise;
    end;
    self.pool_mutex.unlock;
  end bind;

end Guiyom.Display.Raster_Budget;
