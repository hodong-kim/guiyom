-- ============================================================================
-- guiyom-protocol-window_lifecycle.ads
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with System;
with Interfaces;

package Guiyom.Protocol.Window_Lifecycle is

  type Registry_State is
    (Empty,
     Constructing,
     Live,
     Retiring,
     Exhausted,
     Quarantined);

  type Cleanup_Kind is
    (No_Cleanup,
     Construction_Rollback,
     Retirement_Cleanup);

  type Cleanup_Phase is
    (Destroy_Not_Started,
     Focus_Cleared,
     Destroying_Entered,
     Parent_Detached,
     Transient_State_Cleared,
     Destroy_Identity_Captured,
     Modal_State_Cleared,
     Z_Order_Unregistered,
     Native_Handle_Retirement_Disposition_Completed,
     Destroy_Command_Disposition_Completed,
     Native_Identity_Cleared,
     Interaction_State_Drained,
     Children_Destroyed,
     Logical_Destroy_Completed,
     Theme_Released,
     Reclaim_Deferral_Decided,
     Reclaim_Execution_Deferred);

  type Cleanup_Step_Result is
    (Step_Completed,
     Cleanup_Completed,
     Deferred_To_Z,
     Retryable_Failure,
     Waiting_For_Progress,
     Terminal_Failure);

  -- A retained cleanup obligation supplies this one-shot notification. It is
  -- valid only while its exact Window identity/claim remains outstanding.
  type Cleanup_Progress_Notifier is access procedure
    (owner : System.Address; identity : Guiyom.Window_Identity;
     claim_id : Interfaces.Unsigned_64);
  type Cleanup_Waiter is record
    owner : System.Address := System.NULL_ADDRESS;
    identity : Guiyom.Window_Identity := Guiyom.NULL_WINDOW_IDENTITY;
    claim_id : Interfaces.Unsigned_64 := 0;
    notify : Cleanup_Progress_Notifier := null;
  end record;
  NO_CLEANUP_WAITER : constant Cleanup_Waiter := (others => <>);

  type Cleanup_Disposition is
    (Direct_Reclaim,
     Deferred_To_Z);

  type Deferred_Ticket_State is
    (Empty,
     Ready,
     Claimed,
     Quarantined);

  type Pending_Terminal_Destroy_State is
    (Empty,
     Pending,
     Enqueue_In_Progress,
     Quarantined);

  type Pending_Release_State is
    (No_Release,
     Retain_Owned,
     Release_In_Progress,
     Released,
     Release_Outcome_Unknown);

end Guiyom.Protocol.Window_Lifecycle;
