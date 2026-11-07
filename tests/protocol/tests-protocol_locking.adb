-- ============================================================================
-- tests-protocol_locking.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Ada.Exceptions;
with Ada.Finalization;
with Ada.Text_IO;
with Ada.Unchecked_Deallocation;
with Clair.Test.Assertions;
with Guiyom.Protocol.Locking;
with Guiyom.Widget;
with Guiyom.Widget.Tester;
with Guiyom.Session;
with Guiyom.Session.Tester;
with GNAT.OS_Lib;
with Interfaces;
with System;

package body Tests.Protocol_Locking is

  use type Guiyom.Protocol.Locking.Lease_State;
  use type Guiyom.Widget.Widget_Access;
  use type Interfaces.Unsigned_64;
  use type System.Address;

  type Probe_Counter_Access is access all Natural;

  procedure free_probe_counter is new Ada.Unchecked_Deallocation
    (Object => Natural, Name => Probe_Counter_Access);

  type Probe_Counter is new Ada.Finalization.Limited_Controlled with record
    value : Probe_Counter_Access := null;
  end record;

  overriding procedure initialize (self : in out Probe_Counter);

  overriding procedure finalize (self : in out Probe_Counter);

  function counter_value (counter : Probe_Counter_Access) return Natural;

  overriding procedure initialize (self : in out Probe_Counter) is
  begin
    self.value := new Natural'(0);
  end initialize;

  overriding procedure finalize (self : in out Probe_Counter) is
  begin
    free_probe_counter (self.value);
  end finalize;

  function counter_value (counter : Probe_Counter_Access) return Natural is
  begin
    if counter = null then
      raise Program_Error with
        "Tests.Protocol_Locking: probe counter is not initialized";
    end if;

    return counter.all;
  end counter_value;

  protected type Release_Result is
    procedure record_program_error;
    procedure record_unexpected;
    function program_error_count return Natural;
    function unexpected_count return Natural;
  private
    program_errors : Natural := 0;
    unexpected     : Natural := 0;
  end Release_Result;

  protected body Release_Result is
    procedure record_program_error is
    begin
      program_errors := program_errors + 1;
    end record_program_error;

    procedure record_unexpected is
    begin
      unexpected := unexpected + 1;
    end record_unexpected;

    function program_error_count return Natural is
    begin
      return program_errors;
    end program_error_count;

    function unexpected_count return Natural is
    begin
      return unexpected;
    end unexpected_count;
  end Release_Result;

  type Boundary_Lease_Access is access all Guiyom.Widget.Boundary_Lease;
  type Release_Result_Access is access all Release_Result;

  task type Foreign_Releaser
    (lease  : Boundary_Lease_Access;
     result : Release_Result_Access)
  is
    entry wait_until_complete;
  end Foreign_Releaser;

  task body Foreign_Releaser is
  begin
    begin
      Guiyom.Widget.release (lease.all);
      result.record_unexpected;
    exception
      when Program_Error =>
        result.record_program_error;
      when others =>
        result.record_unexpected;
    end;

    accept wait_until_complete;
  end Foreign_Releaser;

  procedure test_protocol_state_machine
    (reporter : in out Clair.Test.Reporter.Context)
  is
    state    : Guiyom.Protocol.Locking.Lease_State
             := Guiyom.Protocol.Locking.Inactive;
    rejected : Boolean := False;
  begin
    Guiyom.Protocol.Locking.begin_acquire_locked (state);
    Clair.Test.Assertions.assert_true
      (reporter,
       state = Guiyom.Protocol.Locking.Acquiring,
       "BeginLockAcquire must enter Acquiring.");

    begin
      Guiyom.Protocol.Locking.commit_acquire_locked
        (state, target_acquired => False);
    exception
      when Program_Error =>
        rejected := True;
    end;

    Clair.Test.Assertions.assert_true
      (reporter,
       rejected and then state = Guiyom.Protocol.Locking.Acquiring,
       "Acquire commit must reject a missing target without changing state.");

    Guiyom.Protocol.Locking.abort_acquire_locked (state);
    Clair.Test.Assertions.assert_true
      (reporter,
       state = Guiyom.Protocol.Locking.Inactive,
       "AbortLockAcquire must restore Inactive.");

    Guiyom.Protocol.Locking.begin_acquire_locked (state);
    Guiyom.Protocol.Locking.commit_acquire_locked
      (state, target_acquired => True);
    Clair.Test.Assertions.assert_true
      (reporter,
       state = Guiyom.Protocol.Locking.Active,
       "CommitLockAcquire must enter Active.");

    Guiyom.Protocol.Locking.begin_release_locked (state);
    Clair.Test.Assertions.assert_true
      (reporter,
       state = Guiyom.Protocol.Locking.Releasing,
       "BeginLockRelease must enter Releasing.");

    Guiyom.Protocol.Locking.abort_release_locked (state);
    Clair.Test.Assertions.assert_true
      (reporter,
       state = Guiyom.Protocol.Locking.Active,
       "AbortLockRelease must restore Active.");

    Guiyom.Protocol.Locking.begin_release_locked (state);
    rejected := False;
    begin
      Guiyom.Protocol.Locking.commit_release_locked
        (state, target_released => False);
    exception
      when Program_Error =>
        rejected := True;
    end;

    Clair.Test.Assertions.assert_true
      (reporter,
       rejected and then state = Guiyom.Protocol.Locking.Releasing,
       "Release commit must reject an unreleased target without " &
       "changing state.");

    Guiyom.Protocol.Locking.abort_release_locked (state);
    Guiyom.Protocol.Locking.begin_release_locked (state);
    Guiyom.Protocol.Locking.commit_release_locked
      (state, target_released => True);
    Clair.Test.Assertions.assert_true
      (reporter,
       state = Guiyom.Protocol.Locking.Inactive,
       "CommitLockRelease must enter Inactive.");
  end test_protocol_state_machine;

  procedure test_duplicate_operations_preserve_lease
    (reporter : in out Clair.Test.Reporter.Context)
  is
    widget : Guiyom.Widget.Widget_Access
           := Guiyom.Widget.Tester.create_probe (null);
    lease        : Guiyom.Widget.Boundary_Lease;
    lease_active : Boolean := False;
    rejected     : Boolean := False;
  begin
    widget.acquire (lease);
    lease_active := True;

    begin
      widget.acquire (lease);
    exception
      when Program_Error =>
        rejected := True;
    end;

    Clair.Test.Assertions.assert_true
      (reporter,
       rejected,
       "Duplicate acquire must be rejected without losing the active lease.");

    Guiyom.Widget.release (lease);
    lease_active := False;

    rejected := False;
    begin
      Guiyom.Widget.release (lease);
    exception
      when Program_Error =>
        rejected := True;
    end;

    Clair.Test.Assertions.assert_true
      (reporter,
       rejected,
       "Duplicate release must be rejected without corrupting the lease.");

    Guiyom.Widget.destroy (widget);
    Clair.Test.Assertions.assert_true
      (reporter,
       widget = null,
       "Duplicate operations must leave the probe reclaimable.");
  exception
    when others =>
      if lease_active then
        begin
          Guiyom.Widget.release (lease);
        exception
          when others =>
            null;
        end;
      end if;

      if widget /= null then
        Guiyom.Widget.destroy (widget);
      end if;

      raise;
  end test_duplicate_operations_preserve_lease;

  procedure test_foreign_release_preserves_owner_lease
    (reporter : in out Clair.Test.Reporter.Context)
  is
    widget : Guiyom.Widget.Widget_Access
           := Guiyom.Widget.Tester.create_probe (null);
    lease        : aliased Guiyom.Widget.Boundary_Lease;
    lease_active : Boolean := False;
  begin
    widget.acquire (lease);
    lease_active := True;

    declare
      result : aliased Release_Result;
      releaser : Foreign_Releaser
        (lease'unchecked_access, result'unchecked_access);
    begin
      releaser.wait_until_complete;

      Clair.Test.Assertions.assert_true
        (reporter,
         result.program_error_count = 1 and then
           result.unexpected_count = 0,
         "A non-owner release must fail without escaping the task.");
    end;

    Guiyom.Widget.release (lease);
    lease_active := False;

    widget.acquire (lease);
    lease_active := True;
    Guiyom.Widget.release (lease);
    lease_active := False;

    Guiyom.Widget.destroy (widget);
    Clair.Test.Assertions.assert_true
      (reporter,
       widget = null,
       "Foreign release failure must leave the probe reclaimable.");
  exception
    when others =>
      if lease_active then
        begin
          Guiyom.Widget.release (lease);
        exception
          when others =>
            null;
        end;
      end if;

      if widget /= null then
        Guiyom.Widget.destroy (widget);
      end if;

      raise;
  end test_foreign_release_preserves_owner_lease;

  procedure test_reparent_after_pin_keeps_old_target_alive
    (reporter : in out Clair.Test.Reporter.Context)
  is
    old_finalize   : Probe_Counter;
    old_reclaim    : Probe_Counter;
    new_finalize   : Probe_Counter;
    child_finalize : Probe_Counter;
    old_boundary : Guiyom.Widget.Widget_Access :=
      Guiyom.Widget.Tester.create_reclaim_probe
        (old_finalize.value, old_reclaim.value);
    old_identity : constant Guiyom.Widget.Widget_Access := old_boundary;
    new_boundary : Guiyom.Widget.Widget_Access :=
      Guiyom.Widget.Tester.create_probe (new_finalize.value);
    new_identity : constant Guiyom.Widget.Widget_Access := new_boundary;
    child : Guiyom.Widget.Widget_Access :=
      Guiyom.Widget.Tester.create_probe (child_finalize.value);
    lease          : Guiyom.Widget.Boundary_Lease;
    current        : Guiyom.Widget.Boundary_Lease;
    lease_staged   : Boolean := False;
    lease_active   : Boolean := False;
    current_active : Boolean := False;
    committed      : Boolean := False;
  begin
    Guiyom.Widget.Tester.initialize_lock_boundary_for_test (old_boundary.all);
    Guiyom.Widget.Tester.initialize_lock_boundary_for_test (new_boundary.all);
    old_boundary.add_child (child);

    Guiyom.Widget.Tester.begin_boundary_acquire_for_test (child.all, lease);
    lease_staged := True;

    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Widget.Tester.lease_target_for_test (lease) =
         old_identity and then
         Guiyom.Widget.Tester.boundary_lease_pin_count_for_test
           (old_boundary.all) = 1,
       "Observed old target must be pinned before its lock is acquired.");

    new_boundary.add_child (child);

    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Widget.Tester.boundary_publication_count_for_test
         (old_boundary.all) = 0 and then
         Guiyom.Widget.Tester.boundary_lease_pin_count_for_test
           (old_boundary.all) = 1,
       "Reparent must move publication ownership without moving an old pin.");

    Guiyom.Widget.destroy (old_boundary);

    Clair.Test.Assertions.assert_true
      (reporter,
       old_boundary = null and then counter_value (old_reclaim.value) = 0,
       "Destroy must not reclaim a target held by an acquiring lease pin.");

    Guiyom.Widget.Tester.try_complete_boundary_acquire_for_test
      (child.all, lease, committed);
    lease_staged := False;
    lease_active := committed;

    Clair.Test.Assertions.assert_true
      (reporter,
       not committed and then counter_value (old_reclaim.value) = 1,
       "A staged old acquire must not become logical authority after " &
       "reparent.");

    child.acquire (current);
    current_active := True;
    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Widget.Tester.lease_target_for_test (current) = new_identity,
       "Retry must acquire the current reparented boundary.");
    Guiyom.Widget.release (current);
    current_active := False;

    child := null;
    Guiyom.Widget.destroy (new_boundary);
  exception
    when others =>
      if current_active then
        begin
          Guiyom.Widget.release (current);
        exception
          when others =>
            null;
        end;
      end if;

      if lease_active then
        begin
          Guiyom.Widget.release (lease);
        exception
          when others =>
            null;
        end;
      elsif lease_staged then
        begin
          Guiyom.Widget.Tester.abort_boundary_acquire_for_test (lease);
        exception
          when others =>
            null;
        end;
      end if;

      if old_boundary /= null then
        Guiyom.Widget.destroy (old_boundary);
      end if;

      if new_boundary /= null then
        Guiyom.Widget.destroy (new_boundary);
      elsif child /= null then
        Guiyom.Widget.destroy (child);
      end if;

      raise;
  end test_reparent_after_pin_keeps_old_target_alive;

  procedure test_detach_uses_one_subtree_root_boundary
    (reporter : in out Clair.Test.Reporter.Context)
  is
    old_boundary : Guiyom.Widget.Widget_Access :=
      Guiyom.Widget.Tester.create_probe (null);
    root : Guiyom.Widget.Widget_Access :=
      Guiyom.Widget.Tester.create_probe (null);
    root_identity : constant Guiyom.Widget.Widget_Access := root;
    leaf : Guiyom.Widget.Widget_Access :=
      Guiyom.Widget.Tester.create_probe (null);
    lease        : Guiyom.Widget.Boundary_Lease;
    lease_staged : Boolean := False;
  begin
    Guiyom.Widget.Tester.initialize_lock_boundary_for_test (old_boundary.all);
    old_boundary.add_child (root);
    root.add_child (leaf);

    old_boundary.remove_child (root);

    Guiyom.Widget.Tester.begin_boundary_acquire_for_test (leaf.all, lease);
    lease_staged := True;

    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Widget.Tester.lease_target_for_test (lease) = root_identity,
       "A detached subtree must share its root boundary instead of opening " &
       "one authority per descendant.");

    Guiyom.Widget.Tester.abort_boundary_acquire_for_test (lease);
    lease_staged := False;

    leaf := null;
    Guiyom.Widget.destroy (root);
    Guiyom.Widget.destroy (old_boundary);
  exception
    when others =>
      if lease_staged then
        begin
          Guiyom.Widget.Tester.abort_boundary_acquire_for_test (lease);
        exception
          when others =>
            null;
        end;
      end if;

      if root /= null then
        leaf := null;
        Guiyom.Widget.destroy (root);
      elsif leaf /= null then
        Guiyom.Widget.destroy (leaf);
      end if;

      if old_boundary /= null then
        Guiyom.Widget.destroy (old_boundary);
      end if;

      raise;
  end test_detach_uses_one_subtree_root_boundary;

  procedure test_destroy_after_pin_keeps_target_alive
    (reporter : in out Clair.Test.Reporter.Context)
  is
    boundary_finalize : Probe_Counter;
    boundary_reclaim  : Probe_Counter;
    child_finalize    : Probe_Counter;
    boundary : Guiyom.Widget.Widget_Access :=
      Guiyom.Widget.Tester.create_reclaim_probe
        (boundary_finalize.value, boundary_reclaim.value);
    boundary_identity : constant Guiyom.Widget.Widget_Access := boundary;
    child : Guiyom.Widget.Widget_Access :=
      Guiyom.Widget.Tester.create_probe (child_finalize.value);
    lease        : Guiyom.Widget.Boundary_Lease;
    lease_staged : Boolean := False;
    lease_active : Boolean := False;
    committed    : Boolean := False;
  begin
    Guiyom.Widget.Tester.initialize_lock_boundary_for_test (boundary.all);
    boundary.add_child (child);

    Guiyom.Widget.Tester.begin_boundary_acquire_for_test (boundary.all, lease);
    lease_staged := True;

    child := null;
    Guiyom.Widget.destroy (boundary);

    Clair.Test.Assertions.assert_true
      (reporter,
       boundary = null and then
         counter_value (boundary_reclaim.value) = 0,
       "Destroy must leave pinned boundary storage physically alive.");

    Guiyom.Widget.Tester.try_complete_boundary_acquire_for_test
      (boundary_identity.all, lease, committed);
    lease_staged := False;
    lease_active := committed;

    Clair.Test.Assertions.assert_true
      (reporter,
       not committed and then counter_value (boundary_reclaim.value) = 1,
       "A staged pin must drain without new authority after target retire.");
  exception
    when others =>
      if lease_active then
        begin
          Guiyom.Widget.release (lease);
        exception
          when others =>
            null;
        end;
      elsif lease_staged then
        begin
          Guiyom.Widget.Tester.abort_boundary_acquire_for_test (lease);
        exception
          when others =>
            null;
        end;
      end if;

      if boundary /= null then
        Guiyom.Widget.destroy (boundary);
      elsif child /= null then
        Guiyom.Widget.destroy (child);
      end if;

      raise;
  end test_destroy_after_pin_keeps_target_alive;

  procedure test_session_gc_retries_until_final_unpin
    (reporter : in out Clair.Test.Reporter.Context)
  is
    finalized : Probe_Counter;
    reclaimed : Probe_Counter;
    session    : aliased Guiyom.Session.Context;
    boundary : Guiyom.Widget.Widget_Access :=
      Guiyom.Widget.Tester.create_reclaim_probe
        (finalized.value, reclaimed.value);
    boundary_identity : constant Guiyom.Widget.Widget_Access := boundary;
    lease        : Guiyom.Widget.Boundary_Lease;
    lease_staged : Boolean := False;
    lease_active : Boolean := False;
    committed    : Boolean := False;
  begin
    Guiyom.Widget.Tester.initialize_lock_boundary_for_test (boundary.all);
    Guiyom.Session.Tester.prepare_diagnostics_for_test (session);
    Guiyom.Widget.Tester.set_gc_owner_address_for_test
      (boundary.all, session'address);
    Guiyom.Widget.Tester.begin_boundary_acquire_for_test (boundary.all, lease);
    lease_staged := True;

    Guiyom.Widget.destroy (boundary);

    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Session.Tester.pending_widget_gc_count (session) = 1,
       "Destroy must transfer one reclaim hold into Session GC.");

    Guiyom.Session.Tester.process_widget_gc_for_test (session);

    Clair.Test.Assertions.assert_true
      (reporter,
       counter_value (reclaimed.value) = 0 and then
         Guiyom.Session.Tester.pending_widget_gc_count (session) = 1,
       "GC must refuse reclaim and retain its hold while a pin is active.");

    Guiyom.Widget.Tester.try_complete_boundary_acquire_for_test
      (boundary_identity.all, lease, committed);
    lease_staged := False;
    lease_active := committed;

    Clair.Test.Assertions.assert_true
      (reporter,
       not committed and then counter_value (reclaimed.value) = 0,
       "Retiring staged authority must drain while the GC hold stays queued.");

    Guiyom.Session.Tester.process_widget_gc_for_test (session);

    Clair.Test.Assertions.assert_true
      (reporter,
       counter_value (reclaimed.value) = 1 and then
         Guiyom.Session.Tester.pending_widget_gc_count (session) = 0,
       "GC must reclaim after the final lease pin is released.");
  exception
    when others =>
      if lease_active then
        begin
          Guiyom.Widget.release (lease);
        exception
          when others =>
            null;
        end;
      elsif lease_staged then
        begin
          Guiyom.Widget.Tester.abort_boundary_acquire_for_test (lease);
        exception
          when others =>
            null;
        end;
      end if;

      if boundary /= null then
        Guiyom.Widget.destroy (boundary);
      end if;

      begin
        Guiyom.Session.Tester.process_widget_gc_for_test (session);
      exception
        when others =>
          null;
      end;

      raise;
  end test_session_gc_retries_until_final_unpin;

  procedure test_acquire_rollbacks_release_pin_and_lock
    (reporter : in out Clair.Test.Reporter.Context)
  is
    boundary : Guiyom.Widget.Widget_Access :=
      Guiyom.Widget.Tester.create_probe (null);
    child : Guiyom.Widget.Widget_Access :=
      Guiyom.Widget.Tester.create_probe (null);
    staged : Guiyom.Widget.Boundary_Lease;
    normal : Guiyom.Widget.Boundary_Lease;
    rejected : Boolean := False;
  begin
    Guiyom.Widget.Tester.initialize_lock_boundary_for_test (boundary.all);
    boundary.add_child (child);

    Guiyom.Widget.Tester.begin_boundary_acquire_for_test (child.all, staged);
    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Widget.Tester.boundary_lease_pin_count_for_test
         (boundary.all) = 1,
       "Staged acquisition must own one target lifetime pin.");
    Guiyom.Widget.Tester.abort_boundary_acquire_for_test (staged);

    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Widget.Tester.boundary_lease_pin_count_for_test
         (boundary.all) = 0,
       "Acquire abort must roll back the lifetime pin.");

    Guiyom.Widget.Tester.begin_boundary_acquire_for_test (child.all, staged);
    begin
      declare
        committed : Boolean := False;
      begin
        Guiyom.Widget.Tester.try_complete_boundary_acquire_for_test
          (child.all, staged, committed, fail_commit => True);
      end;
    exception
      when Program_Error =>
        rejected := True;
    end;

    Clair.Test.Assertions.assert_true
      (reporter,
       rejected and then
         Guiyom.Widget.Tester.boundary_lease_pin_count_for_test
           (boundary.all) = 0,
       "Commit failure must roll back both target lock and lifetime pin.");

    child.acquire (normal);
    Guiyom.Widget.release (normal);

    child := null;
    Guiyom.Widget.destroy (boundary);
  exception
    when others =>
      if boundary /= null then
        Guiyom.Widget.destroy (boundary);
      elsif child /= null then
        Guiyom.Widget.destroy (child);
      end if;
      raise;
  end test_acquire_rollbacks_release_pin_and_lock;

  procedure test_nested_leases_own_independent_pins
    (reporter : in out Clair.Test.Reporter.Context)
  is
    boundary : Guiyom.Widget.Widget_Access :=
      Guiyom.Widget.Tester.create_probe (null);
    child : Guiyom.Widget.Widget_Access :=
      Guiyom.Widget.Tester.create_probe (null);
    outer : Guiyom.Widget.Boundary_Lease;
    inner : Guiyom.Widget.Boundary_Lease;
    outer_active : Boolean := False;
    inner_active : Boolean := False;
  begin
    Guiyom.Widget.Tester.initialize_lock_boundary_for_test (boundary.all);
    boundary.add_child (child);

    child.acquire (outer);
    outer_active := True;
    child.acquire (inner);
    inner_active := True;

    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Widget.Tester.boundary_lease_pin_count_for_test
         (boundary.all) = 2,
       "Nested leases must own independent pins on one recursive target.");

    Guiyom.Widget.release (inner);
    inner_active := False;
    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Widget.Tester.boundary_lease_pin_count_for_test
         (boundary.all) = 1,
       "Inner release must remove only the matching pin.");

    Guiyom.Widget.release (outer);
    outer_active := False;
    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Widget.Tester.boundary_lease_pin_count_for_test
         (boundary.all) = 0,
       "Final nested release must remove the final matching pin.");

    child := null;
    Guiyom.Widget.destroy (boundary);
  exception
    when others =>
      if inner_active then
        begin
          Guiyom.Widget.release (inner);
        exception
          when others =>
            null;
        end;
      end if;
      if outer_active then
        begin
          Guiyom.Widget.release (outer);
        exception
          when others =>
            null;
        end;
      end if;
      if boundary /= null then
        Guiyom.Widget.destroy (boundary);
      elsif child /= null then
        Guiyom.Widget.destroy (child);
      end if;
      raise;
  end test_nested_leases_own_independent_pins;

  procedure test_same_address_same_generation_reuse
    (reporter : in out Clair.Test.Reporter.Context)
  is
    first_generation  : Interfaces.Unsigned_64 := 0;
    second_generation : Interfaces.Unsigned_64 := 0;
    first_reclaimed   : Boolean := False;
    second_reclaimed  : Boolean := False;
  begin
    Guiyom.Widget.Tester.exercise_boundary_address_reuse_for_test
      (first_generation,
       second_generation,
       first_reclaimed,
       second_reclaimed);

    Clair.Test.Assertions.assert_true
      (reporter,
       first_reclaimed and then second_reclaimed,
       "Sequential target-local controls must both reach complete reclaim.");
    Clair.Test.Assertions.assert_true
      (reporter,
       first_generation /= 0 and then
         first_generation = second_generation,
       "A reclaimed target address may be reused with the same nonzero generation.");
  end test_same_address_same_generation_reuse;

  procedure test_generation_mismatch_rejects_aba
    (reporter : in out Clair.Test.Reporter.Context)
  is
    boundary : Guiyom.Widget.Widget_Access :=
      Guiyom.Widget.Tester.create_probe (null);
    child : Guiyom.Widget.Widget_Access :=
      Guiyom.Widget.Tester.create_probe (null);
    lease : Guiyom.Widget.Boundary_Lease;
    saved_generation : Interfaces.Unsigned_64 := 0;
    corrupted : Boolean := False;
    active    : Boolean := False;
    rejected  : Boolean := False;
  begin
    Guiyom.Widget.Tester.initialize_lock_boundary_for_test (boundary.all);
    boundary.add_child (child);
    Guiyom.Widget.Tester.corrupt_cached_boundary_generation_for_test
      (child.all, saved_generation);
    corrupted := True;

    begin
      child.acquire (lease);
      active := True;
    exception
      when Program_Error =>
        rejected := True;
    end;

    if active then
      Guiyom.Widget.release (lease);
      active := False;
    end if;

    Clair.Test.Assertions.assert_true
      (reporter,
       rejected and then
         Guiyom.Widget.Tester.boundary_lease_pin_count_for_test
           (boundary.all) = 0,
       "Address equality with a stale generation must not acquire a pin.");

    Guiyom.Widget.Tester.restore_cached_boundary_generation_for_test
      (child.all, saved_generation);
    corrupted := False;

    child.acquire (lease);
    active := True;
    Guiyom.Widget.release (lease);
    active := False;

    child := null;
    Guiyom.Widget.destroy (boundary);
  exception
    when others =>
      if active then
        begin
          Guiyom.Widget.release (lease);
        exception
          when others =>
            null;
        end;
      end if;
      if corrupted and then child /= null then
        begin
          Guiyom.Widget.Tester.restore_cached_boundary_generation_for_test
            (child.all, saved_generation);
        exception
          when others =>
            null;
        end;
      end if;
      if boundary /= null then
        Guiyom.Widget.destroy (boundary);
      elsif child /= null then
        Guiyom.Widget.destroy (child);
      end if;
      raise;
  end test_generation_mismatch_rejects_aba;


  procedure test_gc_owner_stops_at_explicit_boundaries
    (reporter : in out Clair.Test.Reporter.Context)
  is
    finalized : Probe_Counter;
    reclaimed : Probe_Counter;
    old_session : aliased Guiyom.Session.Context;
    new_session : aliased Guiyom.Session.Context;
    type Node_Array is array (Positive range 1 .. 6) of
      Guiyom.Widget.Widget_Access;
    nodes : Node_Array := [others => null];
    old_root : constant Positive := 1;
    new_root : constant Positive := 2;
    moving   : constant Positive := 3;
    ordinary : constant Positive := 4;
    nested   : constant Positive := 5;
    leaf     : constant Positive := 6;
    rejected : Boolean := False;

    procedure assert_owners (ordinary_owner : System.Address;
                             phase : String) is
    begin
      for index in moving .. ordinary loop
        Clair.Test.Assertions.assert_true
          (reporter,
           Guiyom.Widget.Tester.gc_owner_address_for_test
             (nodes(index).all) = ordinary_owner,
           phase & ": ordinary nodes follow their owning boundary.");
      end loop;
      for index in nested .. leaf loop
        Clair.Test.Assertions.assert_true
          (reporter,
           Guiyom.Widget.Tester.gc_owner_address_for_test
             (nodes(index).all) = old_session'address,
           phase & ": explicit domain keeps its original GC owner.");
      end loop;
    end assert_owners;

    procedure assert_boundary
      (index : Positive; expected : Positive; phase : String)
    is
      lease  : Guiyom.Widget.Boundary_Lease;
      actual : Guiyom.Widget.Widget_Access;
    begin
      nodes(index).acquire (lease);
      actual := Guiyom.Widget.Tester.lease_target_for_test (lease);
      Guiyom.Widget.release (lease);
      Clair.Test.Assertions.assert_true
        (reporter, actual = nodes(expected), phase);
    end assert_boundary;

    procedure destroy_nodes is
    begin
      -- All known children precede their parents in this reverse order.
      -- Clear each local ownership slot before a possibly consuming destroy.
      for index in reverse nodes'range loop
        declare
          owned : Guiyom.Widget.Widget_Access := nodes(index);
        begin
          nodes(index) := null;
          if owned /= null then
            begin
              Guiyom.Widget.destroy (owned);
              nodes(index) := owned;
              if owned /= null then
                raise Program_Error with
                  "GC owner fixture destroy retains ownership";
              end if;
            exception
              when others =>
                -- A non-null out-parameter is a retryable owning token.
                nodes(index) := owned;
                raise;
            end;
          end if;
        end;
      end loop;
    end destroy_nodes;
  begin
    for node of nodes loop
      node := Guiyom.Widget.Tester.create_reclaim_probe
        (finalized.value, reclaimed.value);
    end loop;
    Guiyom.Session.Tester.prepare_diagnostics_for_test (old_session);
    Guiyom.Widget.Tester.set_gc_owner_address_for_test
      (nodes(old_root).all, old_session'address);
    Guiyom.Session.Tester.prepare_diagnostics_for_test (new_session);
    Guiyom.Widget.Tester.set_gc_owner_address_for_test
      (nodes(new_root).all, new_session'address);
    Guiyom.Widget.Tester.set_gc_owner_address_for_test
      (nodes(nested).all, old_session'address);
    Guiyom.Widget.Tester.initialize_lock_boundary_for_test
      (nodes(old_root).all);
    Guiyom.Widget.Tester.initialize_lock_boundary_for_test
      (nodes(new_root).all);
    Guiyom.Widget.Tester.initialize_lock_boundary_for_test
      (nodes(nested).all);
    nodes(nested).add_child (nodes(leaf));
    nodes(moving).add_child (nodes(ordinary));
    nodes(moving).add_child (nodes(nested));
    nodes(old_root).add_child (nodes(moving));
    assert_owners (old_session'address, "Initial attachment");

    nodes(new_root).add_child (nodes(moving));
    assert_owners (new_session'address, "Reparent");
    assert_boundary (ordinary, new_root,
      "Reparent changes ordinary descendant authority.");
    assert_boundary (leaf, nested,
      "Reparent preserves the explicit descendant authority.");

    nodes(new_root).remove_child (nodes(moving));
    assert_owners (new_session'address, "Detach");
    assert_boundary (ordinary, moving,
      "Detach gives ordinary nodes the detached subtree boundary.");
    assert_boundary (leaf, nested,
      "Detach preserves the nested explicit boundary.");

    Guiyom.Widget.Tester.fail_next_boundary_publication_for_test
      (nodes(ordinary).all);
    begin
      nodes(old_root).add_child (nodes(moving));
    exception
      when failure : Program_Error =>
        rejected := Ada.Exceptions.Exception_Message (failure) =
          "Guiyom.Widget.Tester: injected boundary publication failure";
    end;
    Clair.Test.Assertions.assert_true
      (reporter, rejected,
       "Boundary publication failure preserves its exact primary message.");
    Clair.Test.Assertions.assert_true
      (reporter, nodes(moving).get_parent = null,
       "Failed attachment leaves the moving subtree detached.");
    assert_owners (new_session'address, "Attachment rollback");
    assert_boundary (ordinary, moving,
      "Rollback restores the detached ordinary boundary.");
    assert_boundary (leaf, nested,
      "Rollback preserves the nested explicit boundary.");

    nodes(new_root).add_child (nodes(moving));
    assert_owners (new_session'address, "Subsequent attachment");
    destroy_nodes;
    Clair.Test.Assertions.assert_true
      (reporter, counter_value (finalized.value) = 6 and then
         counter_value (reclaimed.value) = 0,
       "Logical destruction leaves all six probes in their Session queues.");
    Guiyom.Session.Tester.process_widget_gc_for_test (old_session);
    Clair.Test.Assertions.assert_true
      (reporter, counter_value (reclaimed.value) = 3 and then
         Guiyom.Session.Tester.pending_widget_gc_count (old_session) = 0,
       "Old Session physically reclaims its root and nested domain only.");
    Guiyom.Session.Tester.process_widget_gc_for_test (new_session);
    Clair.Test.Assertions.assert_true
      (reporter, counter_value (reclaimed.value) = 6 and then
         Guiyom.Session.Tester.pending_widget_gc_count (new_session) = 0,
       "New Session physically reclaims its root and ordinary moved nodes.");
    if Guiyom.Session.Tester.pending_widget_gc_count (old_session) /= 0 or else
       Guiyom.Session.Tester.pending_widget_gc_count (new_session) /= 0
    then
      raise Program_Error with
        "GC owner fixture retains unresolved reclaim obligations";
    end if;
  exception
    when failure : others =>
      declare
        primary : Ada.Exceptions.Exception_Occurrence;
      begin
        Ada.Exceptions.Save_Occurrence (primary, failure);
        begin
          destroy_nodes;
          Guiyom.Session.Tester.process_widget_gc_for_test (old_session);
          Guiyom.Session.Tester.process_widget_gc_for_test (new_session);
          if Guiyom.Session.Tester.pending_widget_gc_count
               (old_session) /= 0 or else
             Guiyom.Session.Tester.pending_widget_gc_count
               (new_session) /= 0
          then
            raise Program_Error with
              "GC owner fixture retains unresolved reclaim obligations";
          end if;
        exception
          when cleanup : others =>
            -- Never unwind the stack Session/counter owners while a Widget
            -- still owns a callback into this scenario.
            begin
              Ada.Text_IO.Put_Line
                (Ada.Text_IO.Standard_Error,
                 Ada.Exceptions.Exception_Information (primary));
              Ada.Text_IO.Put_Line
                (Ada.Text_IO.Standard_Error,
                 Ada.Exceptions.Exception_Information (cleanup));
            exception
              when others => null;
            end;
            GNAT.OS_Lib.OS_Exit (1);
        end;
        Ada.Exceptions.Reraise_Occurrence (primary);
      end;
  end test_gc_owner_stops_at_explicit_boundaries;

  type Late_Reclaim_Path is (Active_Release, Explicit_Abort, Stale_Abort);

  procedure exercise_late_reclaim_failure
    (reporter : in out Clair.Test.Reporter.Context;
     path     : Late_Reclaim_Path)
  is
    finalized : Probe_Counter;
    reclaimed : Probe_Counter;
    boundary : Guiyom.Widget.Widget_Access := null;
    disposal : aliased Guiyom.Widget.Widget_Access := null;
    replacement : Guiyom.Widget.Widget_Access := null;
    child : Guiyom.Widget.Widget_Access := null;
    lease : Guiyom.Widget.Boundary_Lease;
    committed : Boolean := False;
    exact_error : Boolean := False;
    reused : Boolean := False;

    procedure cleanup is
      state : constant Guiyom.Protocol.Locking.Lease_State :=
        Guiyom.Widget.Tester.lease_state_for_test (lease);
    begin
      if not Guiyom.Widget.Tester.lease_is_empty_for_test (lease) then
        case state is
          when Guiyom.Protocol.Locking.Active =>
            Guiyom.Widget.release (lease);
          when Guiyom.Protocol.Locking.Acquiring =>
            Guiyom.Widget.Tester.abort_boundary_acquire_for_test (lease);
          when others =>
            raise Program_Error with "Fixture retains an unsettled lease";
        end case;
      end if;
      -- Child disposal occurs while either possible parent is still alive.
      -- It also settles a factory result that never completed adoption.
      Guiyom.Widget.destroy (child);
      if child /= null then
        raise Program_Error with "Fixture retains a child destruction token";
      end if;
      if boundary /= null then
        -- Setup failed before retirement. This probe deliberately throws on
        -- final physical reclaim; retain its exact known disposal identity.
        begin
          Guiyom.Widget.destroy (boundary);
        exception
          when error : Program_Error =>
            if Ada.Exceptions.Exception_Message (error) /=
              "Guiyom.Widget.Tester: injected post-reclaim failure"
            then
              raise;
            end if;
        end;
        if counter_value (reclaimed.value) = 1 then
          boundary := null;
        end if;
      end if;
      if disposal /= null then
        Guiyom.Widget.Tester.dispose_reclaim_failure_for_test
          (disposal'access);
      end if;
      Guiyom.Widget.destroy (replacement);
      if boundary /= null or else replacement /= null then
        raise Program_Error with "Fixture retains a destruction token";
      end if;
    end cleanup;
  begin
    boundary := Guiyom.Widget.Tester.create_reclaim_failure_probe
      (finalized.value, reclaimed.value);
    disposal := boundary;
    replacement := Guiyom.Widget.Tester.create_probe (null);
    Guiyom.Widget.Tester.initialize_lock_boundary_for_test (boundary.all);
    Guiyom.Widget.Tester.initialize_lock_boundary_for_test (replacement.all);
    if path = Stale_Abort then
      child := Guiyom.Widget.Tester.create_probe (null);
      boundary.add_child (child);
      Guiyom.Widget.Tester.begin_boundary_acquire_for_test (child.all, lease);
      replacement.add_child (child);
    elsif path = Active_Release then
      boundary.acquire (lease);
    else
      Guiyom.Widget.Tester.begin_boundary_acquire_for_test
        (boundary.all, lease);
    end if;
    Guiyom.Widget.destroy (boundary);
    Clair.Test.Assertions.assert_true
      (reporter, boundary = null and then
         counter_value (reclaimed.value) = 0,
       "The exact final pin must retain the retired target before cleanup.");
    begin
      case path is
        when Active_Release =>
          Guiyom.Widget.release (lease);
        when Explicit_Abort =>
          Guiyom.Widget.Tester.abort_boundary_acquire_for_test (lease);
        when Stale_Abort =>
          Guiyom.Widget.Tester.try_complete_boundary_acquire_for_test
            (child.all, lease, committed);
      end case;
    exception
      when error : Program_Error =>
        exact_error := Ada.Exceptions.Exception_Message (error) =
          "Guiyom.Widget.Tester: injected post-reclaim failure";
    end;
    Clair.Test.Assertions.assert_true
      (reporter, exact_error,
       "Late reclaim must preserve the exact injected primary failure.");
    Clair.Test.Assertions.assert_true
      (reporter, not committed and then
         counter_value (finalized.value) = 1 and then
         counter_value (reclaimed.value) = 1,
       "The target must finalize once and reach the reclaim hook once.");
    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Widget.Tester.lease_state_for_test (lease) =
         Guiyom.Protocol.Locking.Inactive and then
       Guiyom.Widget.Tester.lease_is_empty_for_test (lease) and then
       Guiyom.Widget.Tester.boundary_lease_pin_count_for_test
         (disposal.all) = 0,
       "Consumed lease must be Inactive with null target and zero generation.");
    begin
      replacement.acquire (lease);
      Guiyom.Widget.release (lease);
      reused := True;
    exception
      when Program_Error => null;
    end;
    Clair.Test.Assertions.assert_true
      (reporter, reused,
       "The same limited lease must be reusable after a late reclaim error.");
    cleanup;
    Clair.Test.Assertions.assert_true
      (reporter, disposal = null and then replacement = null,
       "Known failed test storage and replacement must both be disposed.");
  exception
    when primary : others =>
      begin
        cleanup;
      exception
        when secondary : others =>
          begin
            Ada.Text_IO.Put_Line
              (Ada.Text_IO.Standard_Error,
               Ada.Exceptions.Exception_Information (primary));
            Ada.Text_IO.Put_Line
              (Ada.Text_IO.Standard_Error,
               Ada.Exceptions.Exception_Information (secondary));
          exception
            when others => null;
          end;
          GNAT.OS_Lib.OS_Exit (1);
      end;
      Ada.Exceptions.Reraise_Occurrence (primary);
  end exercise_late_reclaim_failure;

  procedure test_final_release_reclaim_failure
    (reporter : in out Clair.Test.Reporter.Context) is
  begin
    exercise_late_reclaim_failure (reporter, Active_Release);
  end test_final_release_reclaim_failure;

  procedure test_explicit_abort_reclaim_failure
    (reporter : in out Clair.Test.Reporter.Context) is
  begin
    exercise_late_reclaim_failure (reporter, Explicit_Abort);
  end test_explicit_abort_reclaim_failure;

  procedure test_stale_abort_reclaim_failure
    (reporter : in out Clair.Test.Reporter.Context) is
  begin
    exercise_late_reclaim_failure (reporter, Stale_Abort);
  end test_stale_abort_reclaim_failure;

  procedure run (reporter : in out Clair.Test.Reporter.Context) is
  begin
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Boundary lease protocol state transitions",
       test_protocol_state_machine'access);

    Clair.Test.Reporter.run_scenario
      (reporter,
       "Duplicate boundary lease operations preserve stable state",
       test_duplicate_operations_preserve_lease'access);

    Clair.Test.Reporter.run_scenario
      (reporter,
       "Foreign boundary lease release preserves owner state",
       test_foreign_release_preserves_owner_lease'access);

    Clair.Test.Reporter.run_scenario
      (reporter,
       "Boundary pin survives deterministic reparent",
       test_reparent_after_pin_keeps_old_target_alive'access);

    Clair.Test.Reporter.run_scenario
      (reporter,
       "Detached subtree shares one root boundary",
       test_detach_uses_one_subtree_root_boundary'access);

    Clair.Test.Reporter.run_scenario
      (reporter,
       "Boundary pin survives deterministic target destroy",
       test_destroy_after_pin_keeps_target_alive'access);

    Clair.Test.Reporter.run_scenario
      (reporter,
       "GC ownership stops at explicit child boundaries",
       test_gc_owner_stops_at_explicit_boundaries'access);

    Clair.Test.Reporter.run_scenario
      (reporter,
       "Session GC retries until final boundary unpin",
       test_session_gc_retries_until_final_unpin'access);

    Clair.Test.Reporter.run_scenario
      (reporter,
       "Boundary acquire rollback releases lock and pin",
       test_acquire_rollbacks_release_pin_and_lock'access);

    Clair.Test.Reporter.run_scenario
      (reporter, "Final lease release settles before late reclaim failure",
       test_final_release_reclaim_failure'access);
    Clair.Test.Reporter.run_scenario
      (reporter, "Explicit acquire abort settles before late reclaim failure",
       test_explicit_abort_reclaim_failure'access);
    Clair.Test.Reporter.run_scenario
      (reporter, "Stale acquire abort preserves late reclaim failure",
       test_stale_abort_reclaim_failure'access);

    Clair.Test.Reporter.run_scenario
      (reporter,
       "Nested boundary leases own independent pins",
       test_nested_leases_own_independent_pins'access);

    Clair.Test.Reporter.run_scenario
      (reporter,
       "Same address and generation reuse after capability closure",
       test_same_address_same_generation_reuse'access);

    Clair.Test.Reporter.run_scenario
      (reporter,
       "Boundary generation mismatch rejects ABA",
       test_generation_mismatch_rejects_aba'access);
  end run;

end Tests.Protocol_Locking;
