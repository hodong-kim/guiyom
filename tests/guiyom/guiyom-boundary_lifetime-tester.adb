-- ============================================================================
-- guiyom-boundary_lifetime-tester.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
package body Guiyom.Boundary_Lifetime.Tester is
  use type System.Address;

  procedure saturate_reclaim_holds
    (control : in out Guiyom.Boundary_Lifetime.Control;
     target : System.Address;
     generation : out Guiyom.Boundary_Lifetime.Generation) is
  begin
    control.mutex.lock;
    begin
      if target = System.Null_Address or else control.target /= target or else
         control.current_state /= Live or else
         control.generation = NULL_GENERATION or else control.reclaim_holds /= 0
      then
        raise Program_Error with "Boundary tester: saturation requires an idle live counter";
      end if;
      generation := control.generation;
      control.reclaim_holds := Natural'Last;
    exception
      when others => control.mutex.unlock; raise;
    end;
    control.mutex.unlock;
  end saturate_reclaim_holds;

  procedure restore_saturated_reclaim_holds
    (control : in out Guiyom.Boundary_Lifetime.Control;
     target : System.Address;
     generation : Guiyom.Boundary_Lifetime.Generation) is
  begin
    control.mutex.lock;
    begin
      if target = System.Null_Address or else control.target /= target or else
         control.current_state /= Live or else
         generation = NULL_GENERATION or else control.generation /= generation or else
         control.reclaim_holds /= Natural'Last
      then
        raise Program_Error with "Boundary tester: saturation receipt no longer matches";
      end if;
      -- Only the exact synthetic 0 -> Last change can be undone.
      control.reclaim_holds := 0;
    exception
      when others => control.mutex.unlock; raise;
    end;
    control.mutex.unlock;
  end restore_saturated_reclaim_holds;
end Guiyom.Boundary_Lifetime.Tester;
