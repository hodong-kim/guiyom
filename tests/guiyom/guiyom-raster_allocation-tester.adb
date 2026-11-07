-- ============================================================================
-- guiyom-raster_allocation-tester.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
package body Guiyom.Raster_Allocation.Tester is

  procedure set_reservation_epoch
    (reservation : in out Guiyom.Raster_Allocation.Reservation;
     epoch       : Guiyom.Raster_Allocation.Budget_Epoch) is
  begin
    reservation.epoch := epoch;
  end set_reservation_epoch;

  procedure set_waiter_event (request : in out Waiter; value : Boolean) is
  begin
    if value then Ada.Synchronous_Task_Control.Set_True (request.event);
    else Ada.Synchronous_Task_Control.Set_False (request.event); end if;
  end set_waiter_event;
  function waiter_event_is_set (request : Waiter) return Boolean is
    (Ada.Synchronous_Task_Control.Current_State (request.event));
  procedure set_waiter_epoch (request : in out Waiter; epoch : Budget_Epoch) is
  begin request.epoch := epoch; end set_waiter_epoch;
end Guiyom.Raster_Allocation.Tester;
