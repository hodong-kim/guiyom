---------------- MODULE LCBS_cached_boundary_authority ----------------
EXTENDS FiniteSets, Naturals

(***************************************************************************)
(* FOCUSED LCBS MODEL: HIERARCHICAL CACHED-BOUNDARY AUTHORITY HANDOFF        *)
(*                                                                         *)
(* This companion model closes the composition seam between structural     *)
(* cached-target propagation and Boundary_Lease authority.  It models two  *)
(* Widgets moving Old -> Detached-root -> New while acquisitions may be     *)
(* staged concurrently.                                                    *)
(*                                                                         *)
(* An Acquiring lease owns a lifetime pin but does not yet own logical      *)
(* mutation authority.  After the exact target mutex is obtained, the      *)
(* source Widget publication must still identify the same target and the   *)
(* pinned generation must still be Live.  A stale or retiring acquisition  *)
(* releases the exact old mutex and pin instead of becoming Active.         *)
(*                                                                         *)
(* Structural propagation is deliberately non-atomic per Widget.  Safety   *)
(* comes from holding both old and new boundary authorities until all       *)
(* affected cached publications have moved.  During detach the detached    *)
(* subtree root is the new boundary.                                       *)
(*                                                                         *)
(* Generation/ABA details and publication-reference reclamation are covered *)
(* by docs/protocol/boundary_lease.tla.  Recursive same-task lock counts,   *)
(* arbitrary tree depth, Theme state, and concrete mutex implementation are *)
(* intentionally outside this focused bounded model.                       *)
(***************************************************************************)

CONSTANTS
  Workers,
  Widgets,
  OldBoundary,
  DetachedBoundary,
  NewBoundary,
  NoWorker,
  TransitionOwner,
  NoWidget,
  NoTarget

Boundaries == {OldBoundary, DetachedBoundary, NewBoundary}
Owners == Workers \cup {NoWorker, TransitionOwner}
LeaseStates ==
  {"Inactive", "Acquiring", "Validating", "Active",
   "Releasing", "Unpinning"}
Phases == {"AttachedOld", "Detaching", "Detached", "Attaching", "AttachedNew"}

ASSUME /\ Workers # {}
       /\ Widgets # {}
       /\ OldBoundary # DetachedBoundary
       /\ OldBoundary # NewBoundary
       /\ DetachedBoundary # NewBoundary
       /\ NoWorker \notin Workers
       /\ TransitionOwner \notin Workers
       /\ NoWorker # TransitionOwner
       /\ NoWidget \notin Widgets
       /\ NoTarget \notin Boundaries

VARIABLES
  phase,
  cachedTarget,
  lockOwner,
  leaseState,
  leaseWidget,
  leaseTarget,
  releaseTarget,
  pinCount,
  retiring,
  reclaimed,
  unsafeCommit

vars ==
  <<phase, cachedTarget, lockOwner, leaseState, leaseWidget, leaseTarget,
    releaseTarget, pinCount, retiring, reclaimed, unsafeCommit>>

Init ==
  /\ phase = "AttachedOld"
  /\ cachedTarget = [w \in Widgets |-> OldBoundary]
  /\ lockOwner = [b \in Boundaries |-> NoWorker]
  /\ leaseState = [t \in Workers |-> "Inactive"]
  /\ leaseWidget = [t \in Workers |-> NoWidget]
  /\ leaseTarget = [t \in Workers |-> NoTarget]
  /\ releaseTarget = [t \in Workers |-> NoTarget]
  /\ pinCount = [b \in Boundaries |-> 0]
  /\ retiring = [b \in Boundaries |-> FALSE]
  /\ reclaimed = [b \in Boundaries |-> FALSE]
  /\ unsafeCommit = FALSE

BoundaryFree(b) == lockOwner[b] = NoWorker

BeginAcquire(t, w) ==
  LET b == cachedTarget[w] IN
    /\ leaseState[t] = "Inactive"
    /\ ~retiring[b]
    /\ ~reclaimed[b]
    /\ leaseState' = [leaseState EXCEPT ![t] = "Acquiring"]
    /\ leaseWidget' = [leaseWidget EXCEPT ![t] = w]
    /\ leaseTarget' = [leaseTarget EXCEPT ![t] = b]
    /\ pinCount' = [pinCount EXCEPT ![b] = @ + 1]
    /\ UNCHANGED <<phase, cachedTarget, lockOwner, releaseTarget,
                   retiring, reclaimed, unsafeCommit>>

AcquireTargetLock(t) ==
  LET b == leaseTarget[t] IN
    /\ leaseState[t] = "Acquiring"
    /\ b \in Boundaries
    /\ BoundaryFree(b)
    /\ lockOwner' = [lockOwner EXCEPT ![b] = t]
    /\ leaseState' = [leaseState EXCEPT ![t] = "Validating"]
    /\ UNCHANGED <<phase, cachedTarget, leaseWidget, leaseTarget,
                   releaseTarget, pinCount, retiring, reclaimed, unsafeCommit>>

CommitAcquire(t) ==
  /\ leaseState[t] = "Validating"
  /\ lockOwner[leaseTarget[t]] = t
  /\ cachedTarget[leaseWidget[t]] = leaseTarget[t]
  /\ ~retiring[leaseTarget[t]]
  /\ leaseState' = [leaseState EXCEPT ![t] = "Active"]
  /\ unsafeCommit' =
       \/ unsafeCommit
       \/ cachedTarget[leaseWidget[t]] # leaseTarget[t]
       \/ retiring[leaseTarget[t]]
  /\ UNCHANGED <<phase, cachedTarget, lockOwner, leaseWidget, leaseTarget,
                 releaseTarget, pinCount, retiring, reclaimed>>

RejectStaleAcquire(t) ==
  LET b == leaseTarget[t] IN
    /\ leaseState[t] = "Validating"
    /\ \/ cachedTarget[leaseWidget[t]] # b
       \/ retiring[b]
    /\ lockOwner[b] = t
    /\ pinCount[b] > 0
    /\ lockOwner' = [lockOwner EXCEPT ![b] = NoWorker]
    /\ leaseState' = [leaseState EXCEPT ![t] = "Inactive"]
    /\ leaseWidget' = [leaseWidget EXCEPT ![t] = NoWidget]
    /\ leaseTarget' = [leaseTarget EXCEPT ![t] = NoTarget]
    /\ pinCount' = [pinCount EXCEPT ![b] = @ - 1]
    /\ UNCHANGED <<phase, cachedTarget, releaseTarget, retiring, reclaimed, unsafeCommit>>

BeginRelease(t) ==
  /\ leaseState[t] = "Active"
  /\ lockOwner[leaseTarget[t]] = t
  /\ releaseTarget' = [releaseTarget EXCEPT ![t] = leaseTarget[t]]
  /\ leaseState' = [leaseState EXCEPT ![t] = "Releasing"]
  /\ UNCHANGED <<phase, cachedTarget, lockOwner, leaseWidget, leaseTarget,
                 pinCount, retiring, reclaimed, unsafeCommit>>

ReleaseExactTarget(t) ==
  LET b == releaseTarget[t] IN
    /\ leaseState[t] = "Releasing"
    /\ b = leaseTarget[t]
    /\ lockOwner[b] = t
    /\ lockOwner' = [lockOwner EXCEPT ![b] = NoWorker]
    /\ leaseState' = [leaseState EXCEPT ![t] = "Unpinning"]
    /\ UNCHANGED <<phase, cachedTarget, leaseWidget, leaseTarget,
                   releaseTarget, pinCount, retiring, reclaimed, unsafeCommit>>

ReleaseExactPin(t) ==
  LET b == leaseTarget[t] IN
    /\ leaseState[t] = "Unpinning"
    /\ releaseTarget[t] = b
    /\ pinCount[b] > 0
    /\ pinCount' = [pinCount EXCEPT ![b] = @ - 1]
    /\ leaseState' = [leaseState EXCEPT ![t] = "Inactive"]
    /\ leaseWidget' = [leaseWidget EXCEPT ![t] = NoWidget]
    /\ leaseTarget' = [leaseTarget EXCEPT ![t] = NoTarget]
    /\ releaseTarget' = [releaseTarget EXCEPT ![t] = NoTarget]
    /\ UNCHANGED <<phase, cachedTarget, lockOwner, retiring, reclaimed, unsafeCommit>>

BeginDetach ==
  /\ phase = "AttachedOld"
  /\ \A w \in Widgets : cachedTarget[w] = OldBoundary
  /\ BoundaryFree(OldBoundary)
  /\ BoundaryFree(DetachedBoundary)
  /\ ~retiring[OldBoundary]
  /\ ~reclaimed[OldBoundary]
  /\ ~retiring[DetachedBoundary]
  /\ ~reclaimed[DetachedBoundary]
  /\ phase' = "Detaching"
  /\ lockOwner' =
       [lockOwner EXCEPT
          ![OldBoundary] = TransitionOwner,
          ![DetachedBoundary] = TransitionOwner]
  /\ UNCHANGED <<cachedTarget, leaseState, leaseWidget, leaseTarget,
                 releaseTarget, pinCount, retiring, reclaimed, unsafeCommit>>

PublishDetached(w) ==
  /\ phase = "Detaching"
  /\ cachedTarget[w] = OldBoundary
  /\ lockOwner[OldBoundary] = TransitionOwner
  /\ lockOwner[DetachedBoundary] = TransitionOwner
  /\ cachedTarget' = [cachedTarget EXCEPT ![w] = DetachedBoundary]
  /\ UNCHANGED <<phase, lockOwner, leaseState, leaseWidget, leaseTarget,
                 releaseTarget, pinCount, retiring, reclaimed, unsafeCommit>>

CommitDetach ==
  /\ phase = "Detaching"
  /\ \A w \in Widgets : cachedTarget[w] = DetachedBoundary
  /\ lockOwner[OldBoundary] = TransitionOwner
  /\ lockOwner[DetachedBoundary] = TransitionOwner
  /\ phase' = "Detached"
  /\ lockOwner' =
       [lockOwner EXCEPT
          ![OldBoundary] = NoWorker,
          ![DetachedBoundary] = NoWorker]
  /\ UNCHANGED <<cachedTarget, leaseState, leaseWidget, leaseTarget,
                 releaseTarget, pinCount, retiring, reclaimed, unsafeCommit>>

BeginAttach ==
  /\ phase = "Detached"
  /\ \A w \in Widgets : cachedTarget[w] = DetachedBoundary
  /\ BoundaryFree(DetachedBoundary)
  /\ BoundaryFree(NewBoundary)
  /\ ~retiring[DetachedBoundary]
  /\ ~reclaimed[DetachedBoundary]
  /\ ~retiring[NewBoundary]
  /\ ~reclaimed[NewBoundary]
  /\ phase' = "Attaching"
  /\ lockOwner' =
       [lockOwner EXCEPT
          ![DetachedBoundary] = TransitionOwner,
          ![NewBoundary] = TransitionOwner]
  /\ UNCHANGED <<cachedTarget, leaseState, leaseWidget, leaseTarget,
                 releaseTarget, pinCount, retiring, reclaimed, unsafeCommit>>

PublishNew(w) ==
  /\ phase = "Attaching"
  /\ cachedTarget[w] = DetachedBoundary
  /\ lockOwner[DetachedBoundary] = TransitionOwner
  /\ lockOwner[NewBoundary] = TransitionOwner
  /\ cachedTarget' = [cachedTarget EXCEPT ![w] = NewBoundary]
  /\ UNCHANGED <<phase, lockOwner, leaseState, leaseWidget, leaseTarget,
                 releaseTarget, pinCount, retiring, reclaimed, unsafeCommit>>

CommitAttach ==
  /\ phase = "Attaching"
  /\ \A w \in Widgets : cachedTarget[w] = NewBoundary
  /\ lockOwner[DetachedBoundary] = TransitionOwner
  /\ lockOwner[NewBoundary] = TransitionOwner
  /\ phase' = "AttachedNew"
  /\ lockOwner' =
       [lockOwner EXCEPT
          ![DetachedBoundary] = NoWorker,
          ![NewBoundary] = NoWorker]
  /\ UNCHANGED <<cachedTarget, leaseState, leaseWidget, leaseTarget,
                 releaseTarget, pinCount, retiring, reclaimed, unsafeCommit>>

RetireBoundary(b) ==
  /\ b \in Boundaries
  /\ ~retiring[b]
  /\ ~reclaimed[b]
  /\ \/ BoundaryFree(b)
     \/ \E t \in Workers :
          /\ lockOwner[b] = t
          /\ leaseState[t] = "Active"
          /\ leaseTarget[t] = b
  /\ retiring' = [retiring EXCEPT ![b] = TRUE]
  /\ UNCHANGED <<phase, cachedTarget, lockOwner, leaseState, leaseWidget,
                 leaseTarget, releaseTarget, pinCount, reclaimed, unsafeCommit>>

ReclaimBoundary(b) ==
  /\ b \in Boundaries
  /\ retiring[b]
  /\ ~reclaimed[b]
  /\ pinCount[b] = 0
  /\ BoundaryFree(b)
  /\ \A w \in Widgets : cachedTarget[w] # b
  /\ reclaimed' = [reclaimed EXCEPT ![b] = TRUE]
  /\ UNCHANGED <<phase, cachedTarget, lockOwner, leaseState, leaseWidget,
                 leaseTarget, releaseTarget, pinCount, retiring, unsafeCommit>>

Next ==
  \/ \E t \in Workers, w \in Widgets : BeginAcquire(t, w)
  \/ \E t \in Workers : AcquireTargetLock(t)
  \/ \E t \in Workers : CommitAcquire(t)
  \/ \E t \in Workers : RejectStaleAcquire(t)
  \/ \E t \in Workers : BeginRelease(t)
  \/ \E t \in Workers : ReleaseExactTarget(t)
  \/ \E t \in Workers : ReleaseExactPin(t)
  \/ BeginDetach
  \/ \E w \in Widgets : PublishDetached(w)
  \/ CommitDetach
  \/ BeginAttach
  \/ \E w \in Widgets : PublishNew(w)
  \/ CommitAttach
  \/ \E b \in Boundaries : RetireBoundary(b)
  \/ \E b \in Boundaries : ReclaimBoundary(b)

Spec == Init /\ [][Next]_vars

TypeOK ==
  /\ phase \in Phases
  /\ cachedTarget \in [Widgets -> Boundaries]
  /\ lockOwner \in [Boundaries -> Owners]
  /\ leaseState \in [Workers -> LeaseStates]
  /\ leaseWidget \in [Workers -> (Widgets \cup {NoWidget})]
  /\ leaseTarget \in [Workers -> (Boundaries \cup {NoTarget})]
  /\ releaseTarget \in [Workers -> (Boundaries \cup {NoTarget})]
  /\ pinCount \in [Boundaries -> Nat]
  /\ retiring \in [Boundaries -> BOOLEAN]
  /\ reclaimed \in [Boundaries -> BOOLEAN]
  /\ unsafeCommit \in BOOLEAN

StableLeaseShape ==
  \A t \in Workers :
    /\ (leaseState[t] = "Inactive" =>
          /\ leaseWidget[t] = NoWidget
          /\ leaseTarget[t] = NoTarget
          /\ releaseTarget[t] = NoTarget)
    /\ (leaseState[t] \in {"Acquiring", "Validating", "Active"} =>
          /\ leaseWidget[t] \in Widgets
          /\ leaseTarget[t] \in Boundaries
          /\ releaseTarget[t] = NoTarget)
    /\ (leaseState[t] \in {"Releasing", "Unpinning"} =>
          /\ leaseWidget[t] \in Widgets
          /\ leaseTarget[t] \in Boundaries
          /\ releaseTarget[t] = leaseTarget[t])

PinAccounting ==
  \A b \in Boundaries :
    pinCount[b] =
      Cardinality({t \in Workers : leaseTarget[t] = b})

LockAccounting ==
  \A b \in Boundaries :
    (lockOwner[b] \in Workers =>
      /\ leaseTarget[lockOwner[b]] = b
      /\ leaseState[lockOwner[b]] \in
           {"Validating", "Active", "Releasing"})

ActiveAuthorityCurrent ==
  \A t \in Workers :
    (leaseState[t] = "Active" =>
      leaseTarget[t] = cachedTarget[leaseWidget[t]])

SingleLogicalAuthority ==
  \A w \in Widgets :
    Cardinality(
      {b \in Boundaries :
         \E t \in Workers :
           /\ leaseState[t] = "Active"
           /\ leaseWidget[t] = w
           /\ leaseTarget[t] = b}) <= 1

ExactRelease ==
  \A t \in Workers :
    (leaseState[t] \in {"Releasing", "Unpinning"} =>
      releaseTarget[t] = leaseTarget[t])

PinnedBoundaryNotReclaimed ==
  \A b \in Boundaries : (pinCount[b] > 0 => ~reclaimed[b])

PublishedBoundaryNotReclaimed ==
  \A w \in Widgets : ~reclaimed[cachedTarget[w]]

ActiveBoundaryNotReclaimed ==
  \A t \in Workers :
    (leaseState[t] = "Active" => ~reclaimed[leaseTarget[t]])

NoUnsafeAuthorityCommit == ~unsafeCommit

TransitionAuthority ==
  /\ (phase = "Detaching" =>
        /\ lockOwner[OldBoundary] = TransitionOwner
        /\ lockOwner[DetachedBoundary] = TransitionOwner)
  /\ (phase = "Attaching" =>
        /\ lockOwner[DetachedBoundary] = TransitionOwner
        /\ lockOwner[NewBoundary] = TransitionOwner)

PhaseTargets ==
  /\ (phase = "AttachedOld" =>
        \A w \in Widgets : cachedTarget[w] = OldBoundary)
  /\ (phase = "Detaching" =>
        \A w \in Widgets :
          cachedTarget[w] \in {OldBoundary, DetachedBoundary})
  /\ (phase = "Detached" =>
        \A w \in Widgets : cachedTarget[w] = DetachedBoundary)
  /\ (phase = "Attaching" =>
        \A w \in Widgets :
          cachedTarget[w] \in {DetachedBoundary, NewBoundary})
  /\ (phase = "AttachedNew" =>
        \A w \in Widgets : cachedTarget[w] = NewBoundary)

=============================================================================
