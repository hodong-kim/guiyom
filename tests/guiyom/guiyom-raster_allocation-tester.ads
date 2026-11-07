-- ============================================================================
-- guiyom-raster_allocation-tester.ads
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
package Guiyom.Raster_Allocation.Tester is

  procedure set_reservation_epoch
    (reservation : in out Guiyom.Raster_Allocation.Reservation;
     epoch       : Guiyom.Raster_Allocation.Budget_Epoch);

  procedure set_waiter_event (request : in out Waiter; value : Boolean);
  function waiter_event_is_set (request : Waiter) return Boolean;
  procedure set_waiter_epoch (request : in out Waiter; epoch : Budget_Epoch);
end Guiyom.Raster_Allocation.Tester;
