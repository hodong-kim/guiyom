-- ============================================================================
-- guiyom-widget-scroll-tester.ads
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Ada.Exceptions;
with Guiyom.Session;
with Interfaces;

-- Quiescent single-observer fixtures only; borrowed Context/Session owners
-- outlive every receipt. Never included in the public SDK or production graph.
package Guiyom.Widget.Scroll.Tester is
  type Fault_Kind is (Reservation_Overflow, Before_Append, After_Transfer);
  function fault_message (kind : Fault_Kind) return String;

  type Ownership_Snapshot is record
    active_refs, reclaim_holds, publication_refs, lease_pins : Natural := 0;
    generation : Interfaces.Unsigned_64 := 0;
    destroyed, reclaim_requested, reclaim_queued, boundary_live : Boolean := False;
  end record;
  function ownership (target : not null Guiyom.Widget.Widget_Access)
    return Ownership_Snapshot;

  -- A sole-owned Context may exercise the revision ceiling, either with
  -- no observers or with its one verified active Viewport self-observer.
  -- The caller restores the exact saved revision before another mutation.
  procedure set_change_revision_for_test
    (self : in out Context;
     revision : Interfaces.Unsigned_64;
     sole_observer : Guiyom.Widget.Widget_Access := null);

  type Reservation_Override is limited private;
  procedure saturate_reservation
    (target : not null Guiyom.Widget.Widget_Access;
     saved : in out Reservation_Override);
  procedure restore_reservation (saved : in out Reservation_Override);

  type Fault_Receipt is limited private;
  procedure capture_fault
    (self : in out Context;
     target : not null Guiyom.Widget.Widget_Access;
     kind : Fault_Kind;
     receipt : in out Fault_Receipt);

  -- Rechecks the same saved occurrence/slot/hold, single-observer quiescence,
  -- active_refs = 1, the restored counter, and exact Session queue ownership.
  -- Clears the one-shot Session seam before deliberate fixture settlement.
  -- Merely changes this exact Faulted entry to Retired; caller then explicitly
  -- invokes the public close path. No generic production retry is introduced.
  procedure recover_injected_fault
    (self : in out Context;
     session : in out Guiyom.Session.Context;
     receipt : in out Fault_Receipt);
private
  type Reservation_Override is limited record
    target : Guiyom.Widget.Widget_Access := null;
    generation : Interfaces.Unsigned_64 := 0;
  end record;
  type Fault_Receipt is limited record
    state : Shared_State_Access := null;
    slot : Natural := 0;
    target : Guiyom.Widget.Widget_Access := null;
    kind : Fault_Kind := Reservation_Overflow;
    generation : Interfaces.Unsigned_64 := 0;
    failure : Ada.Exceptions.Exception_Occurrence;
  end record;
end Guiyom.Widget.Scroll.Tester;
