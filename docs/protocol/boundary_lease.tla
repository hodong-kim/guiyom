------------------------- MODULE boundary_lease ----------------------------
EXTENDS FiniteSets, Naturals

(***************************************************************************)
(* Boundary generations are target-local validation tags, not allocation   *)
(* identities. ReuseAddress deliberately permits the same address and      *)
(* generation after reclamation. Safety therefore depends on proving that  *)
(* every publication, lease capability, and reclaim hold has drained       *)
(* before reuse, rather than on historical generation non-reuse.           *)
(***************************************************************************)

CONSTANTS
  Lease,
  Publisher,
  Slot,
  Generation,
  MaxReclaimHolds,
  Null

LeaseState == {"Inactive", "Acquiring", "Active", "Releasing"}
TargetState == {"Live", "Retiring", "Reclaimed"}
TargetValue == (Slot \X Generation) \cup {Null}
PublisherOrNull == Publisher \cup {Null}

IsTarget(value) == value # Null
SlotOf(value) == IF value = Null THEN Null ELSE value[1]
GenerationOf(value) == IF value = Null THEN Null ELSE value[2]
DropPublication(refs, value) ==
  IF value = Null
  THEN refs
  ELSE [refs EXCEPT ![SlotOf(value)] = @ - 1]

AddPublication(refs, value) ==
  IF value = Null
  THEN refs
  ELSE [refs EXCEPT ![SlotOf(value)] = @ + 1]

VARIABLES
  state,
  observed,
  target,
  guardedPublisher,
  ownsPin,
  ownsLock,
  lifecycle,
  currentGeneration,
  published,
  publicationRefs,
  pinCount,
  reclaimHolds

CurrentTarget(slot) == <<slot, currentGeneration[slot]>>

vars ==
  <<state,
    observed,
    target,
    guardedPublisher,
    ownsPin,
    ownsLock,
    lifecycle,
    currentGeneration,
    published,
    publicationRefs,
    pinCount,
    reclaimHolds>>

TypeOK ==
  /\ state \in [Lease -> LeaseState]
  /\ observed \in [Lease -> TargetValue]
  /\ target \in [Lease -> TargetValue]
  /\ guardedPublisher \in [Lease -> PublisherOrNull]
  /\ ownsPin \in [Lease -> BOOLEAN]
  /\ ownsLock \in [Lease -> BOOLEAN]
  /\ lifecycle \in [Slot -> TargetState]
  /\ currentGeneration \in [Slot -> Generation]
  /\ published \in [Publisher -> TargetValue]
  /\ publicationRefs \in [Slot -> Nat]
  /\ pinCount \in [Slot -> Nat]
  /\ reclaimHolds \in [Slot -> 0 .. MaxReclaimHolds]

StableLeaseInv ==
  /\ \A lease \in Lease :
       state[lease] = "Inactive" =>
         /\ observed[lease] = Null
         /\ target[lease] = Null
         /\ guardedPublisher[lease] = Null
         /\ ~ownsPin[lease]
         /\ ~ownsLock[lease]
  /\ \A lease \in Lease :
       state[lease] = "Active" =>
         /\ IsTarget(target[lease])
         /\ target[lease] = observed[lease]
         /\ guardedPublisher[lease] = Null
         /\ ownsPin[lease]
         /\ ownsLock[lease]

AcquiringPinBeforeDereferenceInv ==
  \A lease \in Lease :
    state[lease] = "Acquiring" /\ ownsLock[lease] =>
      /\ ownsPin[lease]
      /\ IsTarget(target[lease])
      /\ lifecycle[SlotOf(target[lease])] # "Reclaimed"

ActiveTargetNotReclaimedInv ==
  \A lease \in Lease :
    state[lease] = "Active" =>
      lifecycle[SlotOf(target[lease])] # "Reclaimed"

OutstandingPinNotReclaimedInv ==
  \A slot \in Slot :
    pinCount[slot] > 0 => lifecycle[slot] # "Reclaimed"

OutstandingHoldNotReclaimedInv ==
  \A slot \in Slot :
    reclaimHolds[slot] > 0 => lifecycle[slot] # "Reclaimed"

ReclaimedTargetQuiescentInv ==
  \A slot \in Slot :
    lifecycle[slot] = "Reclaimed" =>
      /\ publicationRefs[slot] = 0
      /\ pinCount[slot] = 0
      /\ reclaimHolds[slot] = 0

NoReclaimedPublicationInv ==
  \A publisher \in Publisher :
    IsTarget(published[publisher]) =>
      /\ lifecycle[SlotOf(published[publisher])] # "Reclaimed"
      /\ GenerationOf(published[publisher]) =
           currentGeneration[SlotOf(published[publisher])]

NoReclaimedLeaseCapabilityInv ==
  \A lease \in Lease :
    /\ (IsTarget(observed[lease]) =>
          lifecycle[SlotOf(observed[lease])] # "Reclaimed")
    /\ (IsTarget(target[lease]) =>
          lifecycle[SlotOf(target[lease])] # "Reclaimed")

NoAddressCapability(slot) ==
  /\ publicationRefs[slot] = 0
  /\ pinCount[slot] = 0
  /\ reclaimHolds[slot] = 0
  /\ \A publisher \in Publisher :
       ~IsTarget(published[publisher]) \/
       SlotOf(published[publisher]) # slot
  /\ \A lease \in Lease :
       /\ (~IsTarget(observed[lease]) \/ SlotOf(observed[lease]) # slot)
       /\ (~IsTarget(target[lease]) \/ SlotOf(target[lease]) # slot)

PinCountInv ==
  \A slot \in Slot :
    pinCount[slot] =
      Cardinality
        ({lease \in Lease :
            ownsPin[lease] /\
            SlotOf(target[lease]) = slot})

PublicationCountInv ==
  \A slot \in Slot :
    publicationRefs[slot] =
      Cardinality
        ({publisher \in Publisher :
            IsTarget(published[publisher]) /\
            SlotOf(published[publisher]) = slot})

ExactTargetAndGenerationInv ==
  \A lease \in Lease :
    ownsPin[lease] =>
      /\ IsTarget(target[lease])
      /\ target[lease] = observed[lease]
      /\ GenerationOf(target[lease]) =
           currentGeneration[SlotOf(target[lease])]

ReleaseOrderInv ==
  \A lease \in Lease :
    state[lease] = "Releasing" =>
      /\ (ownsPin[lease] => IsTarget(target[lease]))
      /\ (~ownsPin[lease] => target[lease] = Null /\ observed[lease] = Null)
      /\ (ownsLock[lease] => ownsPin[lease])

Inv ==
  /\ TypeOK
  /\ StableLeaseInv
  /\ AcquiringPinBeforeDereferenceInv
  /\ ActiveTargetNotReclaimedInv
  /\ OutstandingPinNotReclaimedInv
  /\ OutstandingHoldNotReclaimedInv
  /\ ReclaimedTargetQuiescentInv
  /\ NoReclaimedPublicationInv
  /\ NoReclaimedLeaseCapabilityInv
  /\ PinCountInv
  /\ PublicationCountInv
  /\ ExactTargetAndGenerationInv
  /\ ReleaseOrderInv

Init ==
  /\ state = [lease \in Lease |-> "Inactive"]
  /\ observed = [lease \in Lease |-> Null]
  /\ target = [lease \in Lease |-> Null]
  /\ guardedPublisher = [lease \in Lease |-> Null]
  /\ ownsPin = [lease \in Lease |-> FALSE]
  /\ ownsLock = [lease \in Lease |-> FALSE]
  /\ lifecycle = [slot \in Slot |-> "Live"]
  /\ currentGeneration \in [Slot -> Generation]
  /\ published = [publisher \in Publisher |-> Null]
  /\ publicationRefs = [slot \in Slot |-> 0]
  /\ pinCount = [slot \in Slot |-> 0]
  /\ reclaimHolds = [slot \in Slot |-> 0]

Publish(publisher, value) ==
  /\ publisher \in Publisher
  /\ value \in TargetValue
  /\ \A lease \in Lease : guardedPublisher[lease] # publisher
  /\ (value # Null =>
       /\ lifecycle[SlotOf(value)] = "Live"
       /\ value = CurrentTarget(SlotOf(value)))
  /\ published' = [published EXCEPT ![publisher] = value]
  /\ publicationRefs' =
       AddPublication
         (DropPublication(publicationRefs, published[publisher]), value)
  /\ UNCHANGED
       <<state,
         observed,
         target,
         guardedPublisher,
         ownsPin,
         ownsLock,
         lifecycle,
         currentGeneration,
         pinCount,
         reclaimHolds>>

BeginAcquire(lease, publisher) ==
  /\ lease \in Lease
  /\ publisher \in Publisher
  /\ state[lease] = "Inactive"
  /\ IsTarget(published[publisher])
  /\ state' = [state EXCEPT ![lease] = "Acquiring"]
  /\ observed' = [observed EXCEPT ![lease] = published[publisher]]
  /\ guardedPublisher' =
       [guardedPublisher EXCEPT ![lease] = publisher]
  /\ UNCHANGED
       <<target,
         ownsPin,
         ownsLock,
         lifecycle,
         currentGeneration,
         published,
         publicationRefs,
         pinCount,
         reclaimHolds>>

PinObservedTarget(lease) ==
  LET value == observed[lease]
      slot == SlotOf(value)
  IN
    /\ lease \in Lease
    /\ state[lease] = "Acquiring"
    /\ guardedPublisher[lease] # Null
    /\ IsTarget(value)
    /\ published[guardedPublisher[lease]] = value
    /\ lifecycle[slot] = "Live"
    /\ value = CurrentTarget(slot)
    /\ publicationRefs[slot] > 0
    /\ ~ownsPin[lease]
    /\ target' = [target EXCEPT ![lease] = value]
    /\ guardedPublisher' =
         [guardedPublisher EXCEPT ![lease] = Null]
    /\ ownsPin' = [ownsPin EXCEPT ![lease] = TRUE]
    /\ pinCount' = [pinCount EXCEPT ![slot] = @ + 1]
    /\ UNCHANGED
         <<state,
           observed,
           ownsLock,
           lifecycle,
           currentGeneration,
           published,
           publicationRefs,
           reclaimHolds>>

AcquireTargetLock(lease) ==
  /\ lease \in Lease
  /\ state[lease] = "Acquiring"
  /\ ownsPin[lease]
  /\ ~ownsLock[lease]
  /\ lifecycle[SlotOf(target[lease])] # "Reclaimed"
  /\ ownsLock' = [ownsLock EXCEPT ![lease] = TRUE]
  /\ UNCHANGED
       <<state,
         observed,
         target,
         guardedPublisher,
         ownsPin,
         lifecycle,
         currentGeneration,
         published,
         publicationRefs,
         pinCount,
         reclaimHolds>>

CommitAcquire(lease) ==
  /\ lease \in Lease
  /\ state[lease] = "Acquiring"
  /\ ownsPin[lease]
  /\ ownsLock[lease]
  /\ state' = [state EXCEPT ![lease] = "Active"]
  /\ UNCHANGED
       <<observed,
         target,
         guardedPublisher,
         ownsPin,
         ownsLock,
         lifecycle,
         currentGeneration,
         published,
         publicationRefs,
         pinCount,
         reclaimHolds>>

AbortAcquireBeforePin(lease) ==
  /\ lease \in Lease
  /\ state[lease] = "Acquiring"
  /\ ~ownsPin[lease]
  /\ ~ownsLock[lease]
  /\ state' = [state EXCEPT ![lease] = "Inactive"]
  /\ observed' = [observed EXCEPT ![lease] = Null]
  /\ guardedPublisher' =
       [guardedPublisher EXCEPT ![lease] = Null]
  /\ UNCHANGED
       <<target,
         ownsPin,
         ownsLock,
         lifecycle,
         currentGeneration,
         published,
         publicationRefs,
         pinCount,
         reclaimHolds>>

RollbackAcquire(lease) ==
  LET slot == SlotOf(target[lease])
  IN
    /\ lease \in Lease
    /\ state[lease] = "Acquiring"
    /\ ownsPin[lease]
    /\ state' = [state EXCEPT ![lease] = "Inactive"]
    /\ observed' = [observed EXCEPT ![lease] = Null]
    /\ target' = [target EXCEPT ![lease] = Null]
    /\ ownsPin' = [ownsPin EXCEPT ![lease] = FALSE]
    /\ ownsLock' = [ownsLock EXCEPT ![lease] = FALSE]
    /\ pinCount' = [pinCount EXCEPT ![slot] = @ - 1]
    /\ UNCHANGED
         <<guardedPublisher,
           lifecycle,
           currentGeneration,
           published,
           publicationRefs,
           reclaimHolds>>

BeginRelease(lease) ==
  /\ lease \in Lease
  /\ state[lease] = "Active"
  /\ state' = [state EXCEPT ![lease] = "Releasing"]
  /\ UNCHANGED
       <<observed,
         target,
         guardedPublisher,
         ownsPin,
         ownsLock,
         lifecycle,
         currentGeneration,
         published,
         publicationRefs,
         pinCount,
         reclaimHolds>>

AbortReleaseBeforeUnlock(lease) ==
  /\ lease \in Lease
  /\ state[lease] = "Releasing"
  /\ ownsLock[lease]
  /\ ownsPin[lease]
  /\ state' = [state EXCEPT ![lease] = "Active"]
  /\ UNCHANGED
       <<observed,
         target,
         guardedPublisher,
         ownsPin,
         ownsLock,
         lifecycle,
         currentGeneration,
         published,
         publicationRefs,
         pinCount,
         reclaimHolds>>

ReleaseTargetLock(lease) ==
  /\ lease \in Lease
  /\ state[lease] = "Releasing"
  /\ ownsLock[lease]
  /\ ownsPin[lease]
  /\ ownsLock' = [ownsLock EXCEPT ![lease] = FALSE]
  /\ UNCHANGED
       <<state,
         observed,
         target,
         guardedPublisher,
         ownsPin,
         lifecycle,
         currentGeneration,
         published,
         publicationRefs,
         pinCount,
         reclaimHolds>>

ReleaseLifetimePin(lease) ==
  LET slot == SlotOf(target[lease])
  IN
    /\ lease \in Lease
    /\ state[lease] = "Releasing"
    /\ ~ownsLock[lease]
    /\ ownsPin[lease]
    /\ observed' = [observed EXCEPT ![lease] = Null]
    /\ target' = [target EXCEPT ![lease] = Null]
    /\ ownsPin' = [ownsPin EXCEPT ![lease] = FALSE]
    /\ pinCount' = [pinCount EXCEPT ![slot] = @ - 1]
    /\ UNCHANGED
         <<state,
           guardedPublisher,
           ownsLock,
           lifecycle,
           currentGeneration,
           published,
           publicationRefs,
           reclaimHolds>>

CommitRelease(lease) ==
  /\ lease \in Lease
  /\ state[lease] = "Releasing"
  /\ ~ownsLock[lease]
  /\ ~ownsPin[lease]
  /\ observed[lease] = Null
  /\ target[lease] = Null
  /\ state' = [state EXCEPT ![lease] = "Inactive"]
  /\ UNCHANGED
       <<observed,
         target,
         guardedPublisher,
         ownsPin,
         ownsLock,
         lifecycle,
         currentGeneration,
         published,
         publicationRefs,
         pinCount,
         reclaimHolds>>

AcquireReclaimHold(slot) ==
  /\ slot \in Slot
  /\ lifecycle[slot] = "Live"
  /\ reclaimHolds[slot] < MaxReclaimHolds
  /\ reclaimHolds' = [reclaimHolds EXCEPT ![slot] = @ + 1]
  /\ UNCHANGED
       <<state,
         observed,
         target,
         guardedPublisher,
         ownsPin,
         ownsLock,
         lifecycle,
         currentGeneration,
         published,
         publicationRefs,
         pinCount>>

ClaimFinalReclaimHold(slot) ==
  /\ slot \in Slot
  /\ lifecycle[slot] = "Retiring"
  /\ publicationRefs[slot] = 0
  /\ pinCount[slot] = 0
  /\ reclaimHolds[slot] = 0
  /\ reclaimHolds' = [reclaimHolds EXCEPT ![slot] = 1]
  /\ UNCHANGED
       <<state,
         observed,
         target,
         guardedPublisher,
         ownsPin,
         ownsLock,
         lifecycle,
         currentGeneration,
         published,
         publicationRefs,
         pinCount>>

ReleaseReclaimHold(slot) ==
  /\ slot \in Slot
  /\ reclaimHolds[slot] > 0
  /\ reclaimHolds' = [reclaimHolds EXCEPT ![slot] = @ - 1]
  /\ UNCHANGED
       <<state,
         observed,
         target,
         guardedPublisher,
         ownsPin,
         ownsLock,
         lifecycle,
         currentGeneration,
         published,
         publicationRefs,
         pinCount>>

RetireTarget(slot) ==
  /\ slot \in Slot
  /\ lifecycle[slot] = "Live"
  /\ lifecycle' = [lifecycle EXCEPT ![slot] = "Retiring"]
  /\ UNCHANGED
       <<state,
         observed,
         target,
         guardedPublisher,
         ownsPin,
         ownsLock,
         currentGeneration,
         published,
         publicationRefs,
         pinCount,
         reclaimHolds>>

ReclaimTarget(slot) ==
  /\ slot \in Slot
  /\ lifecycle[slot] = "Retiring"
  /\ publicationRefs[slot] = 0
  /\ pinCount[slot] = 0
  /\ reclaimHolds[slot] = 1
  /\ lifecycle' = [lifecycle EXCEPT ![slot] = "Reclaimed"]
  /\ reclaimHolds' = [reclaimHolds EXCEPT ![slot] = 0]
  /\ UNCHANGED
       <<state,
         observed,
         target,
         guardedPublisher,
         ownsPin,
         ownsLock,
         currentGeneration,
         published,
         publicationRefs,
         pinCount>>

ReuseAddress(slot) ==
  /\ slot \in Slot
  /\ lifecycle[slot] = "Reclaimed"
  /\ NoAddressCapability(slot)
  /\ lifecycle' = [lifecycle EXCEPT ![slot] = "Live"]
  /\ UNCHANGED
       <<state,
         observed,
         target,
         guardedPublisher,
         ownsPin,
         ownsLock,
         currentGeneration,
         published,
         publicationRefs,
         pinCount,
         reclaimHolds>>

Next ==
  \/ \E publisher \in Publisher, value \in TargetValue :
       Publish(publisher, value)
  \/ \E lease \in Lease, publisher \in Publisher :
       BeginAcquire(lease, publisher)
  \/ \E lease \in Lease : PinObservedTarget(lease)
  \/ \E lease \in Lease : AcquireTargetLock(lease)
  \/ \E lease \in Lease : CommitAcquire(lease)
  \/ \E lease \in Lease : AbortAcquireBeforePin(lease)
  \/ \E lease \in Lease : RollbackAcquire(lease)
  \/ \E lease \in Lease : BeginRelease(lease)
  \/ \E lease \in Lease : AbortReleaseBeforeUnlock(lease)
  \/ \E lease \in Lease : ReleaseTargetLock(lease)
  \/ \E lease \in Lease : ReleaseLifetimePin(lease)
  \/ \E lease \in Lease : CommitRelease(lease)
  \/ \E slot \in Slot : AcquireReclaimHold(slot)
  \/ \E slot \in Slot : ClaimFinalReclaimHold(slot)
  \/ \E slot \in Slot : ReleaseReclaimHold(slot)
  \/ \E slot \in Slot : RetireTarget(slot)
  \/ \E slot \in Slot : ReclaimTarget(slot)
  \/ \E slot \in Slot : ReuseAddress(slot)

Spec == Init /\ [][Next]_vars

=============================================================================
