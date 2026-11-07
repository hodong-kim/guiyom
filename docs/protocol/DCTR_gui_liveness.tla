--------------------------- MODULE DCTR_gui_liveness ---------------------------
EXTENDS Naturals, Sequences

(***************************************************************************)
(* FORMAL MODEL: NON-BLOCKING CONTROL COMMAND DELIVERY AND SNAPSHOT        *)
(* RECOVERY IN DISPLAY CONTROL                                             *)
(*                                                                         *)
(* This model describes the DCTR protocol shape:                              *)
(*                                                                         *)
(*   1. Normal incremental publication succeeds only when the single ready   *)
(*      reference slot is empty.                                            *)
(*                                                                         *)
(*   2. If the ready slot is occupied, the producer does not wait for the    *)
(*      display consumer. It records saturation instead of blocking.         *)
(*                                                                         *)
(*   3. Under saturation, the producer may atomically replace the single     *)
(*      unconsumed ready reference with a snapshot recovery command. If      *)
(*      replacement cannot be published immediately, the producer records    *)
(*      a pending snapshot and retries later without blocking.               *)
(*                                                                         *)
(*   4. The consumer executes an incremental command or reconciles the       *)
(*      physical display state to the snapshot target state.                 *)
(*                                                                         *)
(* This is a bounded abstract model for checking the protocol invariants.    *)
(* It is not a complete proof of every implementation detail of a concrete   *)
(* display backend.                                                         *)
(***************************************************************************)

CONSTANTS MaxState

CmdTypes == {"none", "incremental", "snapshot"}

VARIABLES
  target_state,      \* Logical target state of the application.
  physical_state,    \* Physical state currently reflected by the display.
  ref_store,         \* Single ready reference slot.
  saturated,         \* Producer-side saturation observation.
  snapshot_pending   \* Deferred snapshot recovery retry request.

vars == <<target_state, physical_state, ref_store, saturated, snapshot_pending>>

----------------------------------------------------------------------------
\* Type correctness.

TypeOK ==
  /\ MaxState \in Nat
  /\ MaxState >= 1
  /\ target_state \in 1..MaxState
  /\ physical_state \in 1..MaxState
  /\ ref_store \in [type : CmdTypes, val : 1..MaxState]
  /\ saturated \in BOOLEAN
  /\ snapshot_pending \in BOOLEAN

----------------------------------------------------------------------------
\* Initialization.

Init ==
  /\ target_state = 1
  /\ physical_state = 1
  /\ ref_store = [type |-> "none", val |-> 1]
  /\ saturated = FALSE
  /\ snapshot_pending = FALSE

----------------------------------------------------------------------------
\* Producer normal incremental commit.
\*
\* This models an atomic conditional store into the single ready slot.
\* It succeeds only when the slot is empty.

Producer_NormalCommit ==
  /\ target_state < MaxState
  /\ ~saturated
  /\ ~snapshot_pending
  /\ ref_store.type = "none"
  /\ target_state' = target_state + 1
  /\ ref_store' = [type |-> "incremental", val |-> target_state']
  /\ UNCHANGED <<physical_state, saturated, snapshot_pending>>

----------------------------------------------------------------------------
\* Producer observes saturation.
\*
\* The producer sees that the single ready slot is already occupied.  It does
\* not wait for the display consumer.  Instead, it enters a saturated state so
\* that a later snapshot replacement may supersede stale incremental work.
\* The pending bit models the implementation's deferred retry path.

Producer_ObserveSaturation ==
  /\ target_state < MaxState
  /\ ~saturated
  /\ ~snapshot_pending
  /\ ref_store.type /= "none"
  /\ saturated' = TRUE
  /\ snapshot_pending' = TRUE
  /\ UNCHANGED <<target_state, physical_state, ref_store>>

----------------------------------------------------------------------------
\* Producer snapshot replacement.
\*
\* This models atomic exchange of the single ready reference slot.  The new
\* snapshot command supersedes stale incremental work or publishes a deferred
\* recovery snapshot after the ready slot becomes available again.

Producer_SnapshotReplace ==
  /\ target_state < MaxState
  /\ snapshot_pending
  /\ target_state' = target_state + 1
  /\ ref_store' = [type |-> "snapshot", val |-> target_state']
  /\ saturated' = FALSE
  /\ snapshot_pending' = FALSE
  /\ UNCHANGED physical_state

----------------------------------------------------------------------------
\* Consumer execution / reconciliation.
\*
\* Incremental and snapshot commands are both abstracted as setting the
\* physical display state to the command value.  In the implementation,
\* snapshot execution performs orphan reaping, missing resource recreation,
\* geometry synchronization, visibility synchronization, and redraw scheduling.

Consumer_Execute ==
  /\ ref_store.type /= "none"
  /\ physical_state' = ref_store.val
  /\ ref_store' = [type |-> "none", val |-> physical_state']
  /\ UNCHANGED <<target_state, saturated, snapshot_pending>>

----------------------------------------------------------------------------
\* Stable terminal state for bounded model checking.

Is_Stable ==
  /\ target_state = MaxState
  /\ physical_state = target_state
  /\ ref_store.type = "none"
  /\ ~saturated
  /\ ~snapshot_pending

System_Stable ==
  /\ Is_Stable
  /\ UNCHANGED vars

----------------------------------------------------------------------------
\* Transition relation.

ProducerStep ==
  \/ Producer_NormalCommit
  \/ Producer_ObserveSaturation
  \/ Producer_SnapshotReplace

ConsumerStep ==
  Consumer_Execute

Next ==
  \/ ProducerStep
  \/ ConsumerStep
  \/ System_Stable

----------------------------------------------------------------------------
\* Specification.
\*
\* Fairness is applied to the producer and consumer classes of actions rather
\* than to the entire Next relation.  This avoids overstating the model while
\* still excluding trivial infinite stuttering in the bounded exploration.

Spec ==
  /\ Init
  /\ [][Next]_vars
  /\ WF_vars(ProducerStep)
  /\ WF_vars(ConsumerStep)

----------------------------------------------------------------------------
\* Safety properties.

\* The physical display never advances beyond the logical target state.
Safety_NoFutureState ==
  physical_state <= target_state

\* The ready slot never contains a command value newer than the committed
\* logical target state.
Safety_ReadyValueCommitted ==
  ref_store.val <= target_state

\* A pending snapshot request is still bounded by the finite logical target
\* range.  This keeps the retry path within the same bounded exploration space.
Safety_PendingSnapshotBounded ==
  snapshot_pending => target_state < MaxState

----------------------------------------------------------------------------
\* Bounded liveness.
\*
\* In this finite model, if producer and consumer actions are weakly fair, the
\* system eventually reaches a state where the physical display is reconciled
\* with the final target state.

Liveness_Reconciliation ==
  <>Is_Stable

=============================================================================
