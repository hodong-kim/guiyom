-- ============================================================================
-- guiyom-widget-scroll-tester.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Guiyom.Boundary_Lifetime.Tester;
with Guiyom.Protocol.Widget_Lifecycle;
with Guiyom.Session.Tester;
with System;

package body Guiyom.Widget.Scroll.Tester is
  use type Ada.Exceptions.Exception_Id;
  use type Guiyom.Boundary_Lifetime.State;
  use type Guiyom.Protocol.Widget_Lifecycle.State;
  use type Interfaces.Unsigned_64;
  use type System.Address;

  function fault_message (kind : Fault_Kind) return String is
  begin
    case kind is
      when Reservation_Overflow =>
        return "Guiyom.Boundary_Lifetime: reclaim hold overflow";
      when Before_Append =>
        return "Guiyom.Session: injected pre-append reclaim failure";
      when After_Transfer =>
        return "Guiyom.Session: injected post-transfer reclaim failure";
    end case;
  end fault_message;

  procedure set_change_revision_for_test
    (self : in out Context;
     revision : Interfaces.Unsigned_64;
     sole_observer : Guiyom.Widget.Widget_Access := null)
  is
    state : constant Shared_State_Access := self.state;
    valid : Boolean;
    found : Boolean := False;
  begin
    if state = null or else revision = 0 then
      raise Program_Error with "Scroll tester: invalid revision fixture";
    end if;
    state.mutex.lock;
    begin
      valid := state.reference_count = 1 and then
        state.batch_count = 0 and then state.observers_open and then
        state.observer_count = (if sole_observer = null then 0 else 1);
      if valid and then sole_observer /= null then
        for slot of state.targets loop
          if slot.phase = Active and then slot.target = sole_observer and then
             slot.in_flight = 0 and then not found
          then
            found := True;
          elsif slot.phase /= Empty then
            valid := False;
          end if;
        end loop;
        valid := valid and then found;
      end if;
      if not valid then
        raise Program_Error with "Scroll tester: revision fixture is not quiescent";
      end if;
      state.change_revision := revision;
    exception
      when others => state.mutex.unlock; raise;
    end;
    state.mutex.unlock;
  end set_change_revision_for_test;

  function ownership (target : not null Guiyom.Widget.Widget_Access)
    return Ownership_Snapshot
  is
    token : Guiyom.Widget.Lock_Token;
    result : Ownership_Snapshot;
    generation : Guiyom.Boundary_Lifetime.Generation;
    state : Guiyom.Boundary_Lifetime.State;
  begin
    target.acquire (token);
    result.active_refs := target.active_refs;
    result.reclaim_requested := target.reclaim_requested;
    result.reclaim_queued := target.reclaim_queued;
    result.destroyed :=
      target.lifecycle_state = Guiyom.Protocol.Widget_Lifecycle.Destroyed;
    Guiyom.Widget.release (token);
    -- The fixture is quiescent and an observer or queue hold protects storage.
    -- Snapshot after release so this helper's own lease pin is not counted.
    Guiyom.Boundary_Lifetime.snapshot
      (target.boundary_lifetime, target.all'Address, generation, state,
       result.publication_refs, result.lease_pins, result.reclaim_holds);
    result.generation := Interfaces.Unsigned_64(generation);
    result.boundary_live := state = Guiyom.Boundary_Lifetime.Live;
    return result;
  end ownership;

  procedure saturate_reservation
    (target : not null Guiyom.Widget.Widget_Access;
     saved : in out Reservation_Override)
  is
    current : constant Ownership_Snapshot := ownership(target);
    generation : Guiyom.Boundary_Lifetime.Generation;
  begin
    if saved.target /= null or else current.active_refs /= 1 or else
       not current.destroyed or else not current.reclaim_requested or else
       current.reclaim_queued or else not current.boundary_live or else
       current.reclaim_holds /= 0 or else current.lease_pins /= 0 or else
       target.gc_owner /= System.Null_Address
    then
      raise Program_Error with "Scroll tester: invalid saturation fixture";
    end if;
    -- This is a synthetic counter fixture, not an actual reclaim lease.
    -- A setup/restoration contract violation is fail-stop, never auto-retried.
    saved.target := target;
    saved.generation := current.generation;
    target.boundary_publication_mutex.lock;
    begin
      Guiyom.Boundary_Lifetime.Tester.saturate_reclaim_holds
        (target.boundary_lifetime, target.all'Address, generation);
    exception
      when others => target.boundary_publication_mutex.unlock; raise;
    end;
    target.boundary_publication_mutex.unlock;
    if Interfaces.Unsigned_64(generation) /= saved.generation then
      raise Program_Error with "Scroll tester: saturation generation changed";
    end if;
  end saturate_reservation;

  procedure restore_reservation (saved : in out Reservation_Override) is
    target : constant Guiyom.Widget.Widget_Access := saved.target;
  begin
    if target = null then
      raise Program_Error with "Scroll tester: no saturation receipt";
    end if;
    target.boundary_publication_mutex.lock;
    begin
      Guiyom.Boundary_Lifetime.Tester.restore_saturated_reclaim_holds
        (target.boundary_lifetime, target.all'Address,
         Guiyom.Boundary_Lifetime.Generation(saved.generation));
      saved.target := null;
      saved.generation := 0;
    exception
      when others => target.boundary_publication_mutex.unlock; raise;
    end;
    target.boundary_publication_mutex.unlock;
  end restore_reservation;

  procedure require_single_fault_locked
    (state : Shared_State_Access;
     slot : Positive;
     target : Guiyom.Widget.Widget_Access;
     message : String) is
  begin
    if state.reference_count /= 1 or else state.batch_count /= 0 or else
       state.observer_count /= 0 or else
       state.targets(slot).target /= target or else
       state.targets(slot).phase /= Faulted or else
       state.targets(slot).in_flight /= 0 or else
       state.targets(slot).hold.widget /= target or else
       Ada.Exceptions.Exception_Identity(state.targets(slot).failure) /=
         Program_Error'Identity or else
       Ada.Exceptions.Exception_Message(state.targets(slot).failure) /= message
    then
      raise Program_Error with "Scroll tester: injected fault receipt mismatch";
    end if;
    for index in state.targets'Range loop
      if index /= slot and then
        (state.targets(index).phase /= Empty or else
         state.targets(index).target /= null or else
         state.targets(index).hold.widget /= null or else
         state.targets(index).in_flight /= 0)
      then
        raise Program_Error with "Scroll tester: fixture is not a single quiescent observer";
      end if;
    end loop;
  end require_single_fault_locked;

  procedure capture_fault
    (self : in out Context;
     target : not null Guiyom.Widget.Widget_Access;
     kind : Fault_Kind;
     receipt : in out Fault_Receipt)
  is
    state : constant Shared_State_Access := self.state;
    current : constant Ownership_Snapshot := ownership(target);
    slot : Natural := 0;
  begin
    if state = null or else receipt.state /= null then
      raise Program_Error with "Scroll tester: invalid fault capture";
    end if;
    state.mutex.lock;
    begin
      for index in state.targets'Range loop
        if state.targets(index).target = target then
          if slot /= 0 then
            raise Program_Error with "Scroll tester: duplicate target identity";
          end if;
          slot := index;
        end if;
      end loop;
      if slot = 0 then
        raise Program_Error with "Scroll tester: missing injected observer";
      end if;
      require_single_fault_locked(state, slot, target, fault_message(kind));
      Ada.Exceptions.Save_Occurrence(receipt.failure, state.targets(slot).failure);
      receipt.slot := slot;
      receipt.target := target;
      receipt.kind := kind;
      receipt.generation := current.generation;
      receipt.state := state;
    exception
      when others => state.mutex.unlock; raise;
    end;
    state.mutex.unlock;
  end capture_fault;

  procedure recover_injected_fault
    (self : in out Context;
     session : in out Guiyom.Session.Context;
     receipt : in out Fault_Receipt)
  is
    state : constant Shared_State_Access := self.state;
    target : constant Guiyom.Widget.Widget_Access := receipt.target;
    current : Ownership_Snapshot;
    transferred : constant Boolean := receipt.kind = After_Transfer;
    expected_holds : constant Natural := (if transferred then 1 else 0);
  begin
    if state = null or else state /= receipt.state or else target = null or else
       receipt.slot not in state.targets'Range
    then
      raise Program_Error with "Scroll tester: stale recovery receipt";
    end if;
    -- This restores only the fixture's one-shot injection source. The local
    -- counter source must already have been restored using its exact receipt.
    Guiyom.Session.Tester.set_gc_enqueue_failure_for_test
      (session, Guiyom.Session.Tester.No_GC_Enqueue_Failure);
    current := ownership(target);
    if current.active_refs /= 1 or else not current.destroyed or else
       not current.reclaim_requested or else not current.boundary_live or else
       current.generation /= receipt.generation or else
       current.reclaim_holds /= expected_holds or else
       current.reclaim_queued /= transferred or else current.lease_pins /= 0 or else
       (receipt.kind = Reservation_Overflow and then
          target.gc_owner /= System.Null_Address) or else
       (receipt.kind /= Reservation_Overflow and then
          target.gc_owner /= session'Address) or else
       Guiyom.Session.Tester.pending_widget_gc_count(session) /= expected_holds or else
       Guiyom.Session.Tester.pending_widget_gc_occurrences_for_test
         (session, target) /= expected_holds
    then
      raise Program_Error with "Scroll tester: recovery ownership mismatch";
    end if;
    -- No state mutex is held while acquiring Widget or Session authority.
    -- There are no concurrent tasks/event-loop/GC operations in this fixture.
    state.mutex.lock;
    begin
      require_single_fault_locked
        (state, receipt.slot, target, fault_message(receipt.kind));
      if state.observers_open then
        raise Program_Error with "Scroll tester: close admission before fault recovery";
      end if;
      if Ada.Exceptions.Exception_Information(state.targets(receipt.slot).failure) /=
         Ada.Exceptions.Exception_Information(receipt.failure)
      then
        raise Program_Error with "Scroll tester: injected occurrence changed";
      end if;
      state.targets(receipt.slot).phase := Retired;
      receipt.state := null;
      receipt.target := null;
      receipt.slot := 0;
    exception
      when others => state.mutex.unlock; raise;
    end;
    state.mutex.unlock;
  end recover_injected_fault;
end Guiyom.Widget.Scroll.Tester;
