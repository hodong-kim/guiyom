------------------------------ MODULE widget_state_machine ---------------------------------
EXTENDS Naturals, FiniteSets

CONSTANTS
  Widget,
  RefSlot,
  Snapshot,
  Null,
  Root

MembershipState ==
  {"Detached", "Attached", "Destroying", "Destroyed"}

WidgetOrNull == Widget \cup {Null}

VARIABLES
  parent,
  children,
  state,
  lockTarget,
  secondaryRefs,
  snapshotRefs,
  pinnedRefs,
  livenessRetains

TypeOK ==
  /\ parent \in [Widget -> WidgetOrNull]
  /\ children \in [Widget -> SUBSET Widget]
  /\ state \in [Widget -> MembershipState]
  /\ lockTarget \in [Widget -> WidgetOrNull]
  /\ secondaryRefs \in [RefSlot -> SUBSET Widget]
  /\ snapshotRefs \in [Snapshot -> SUBSET Widget]
  /\ pinnedRefs \subseteq Widget
  /\ livenessRetains \subseteq Widget

BoundaryOf(w) ==
  IF w = Null THEN Null ELSE lockTarget[w]

NoSelfParent ==
  \A w \in Widget :
    parent[w] # w

ParentChildrenConsistent ==
  \A p, c \in Widget :
    c \in children[p] <=> parent[c] = p

DetachedHasNoParent ==
  \A w \in Widget :
    state[w] = "Detached" => parent[w] = Null

AttachedHasParent ==
  \A w \in Widget :
    state[w] = "Attached" /\ w # Root =>
      parent[w] # Null

AttachedAppearsInParentChildren ==
  \A w \in Widget :
    state[w] = "Attached" /\ w # Root =>
      w \in children[parent[w]]

DestroyedHasNoMembership ==
  \A w \in Widget :
    state[w] = "Destroyed" =>
      /\ parent[w] = Null
      /\ children[w] = {}

DestroyingAcceptsNoNewAttach ==
  \A w \in Widget :
    state[w] \in {"Destroying", "Destroyed"} =>
      \A p \in Widget :
        w \notin children[p]

NoDestroyedInChildren ==
  \A p, c \in Widget :
    c \in children[p] =>
      state[c] \notin {"Destroying", "Destroyed"}

NoDestroyedAsParent ==
  \A w \in Widget :
    parent[w] # Null =>
      state[parent[w]] \notin {"Destroying", "Destroyed"}

LockTargetConsistent ==
  \A w \in Widget :
    state[w] = "Attached" /\ w # Root =>
      lockTarget[w] = BoundaryOf(parent[w])

DetachedLockTargetSafe ==
  \A w \in Widget :
    state[w] = "Detached" =>
      lockTarget[w] \in {Null, w}

SecondaryRefsOnlyLiveWidgets ==
  \A r \in RefSlot :
    \A w \in secondaryRefs[r] :
      state[w] = "Attached"

SnapshotRefsRemainValidOrPinned ==
  \A s \in Snapshot :
    \A w \in snapshotRefs[s] :
      state[w] # "Destroyed" \/ w \in pinnedRefs

PinnedRefsReleasedBeforeDestroy ==
  \A w \in Widget :
    state[w] = "Destroyed" =>
      w \notin pinnedRefs

LivenessRetainsOnlyLiveWidgets ==
  \A w \in livenessRetains :
    state[w] = "Attached"

LivenessRetainsReleasedBeforeDestroy ==
  \A w \in Widget :
    state[w] = "Destroyed" =>
      w \notin livenessRetains

Inv ==
  /\ TypeOK
  /\ NoSelfParent
  /\ ParentChildrenConsistent
  /\ DetachedHasNoParent
  /\ AttachedHasParent
  /\ AttachedAppearsInParentChildren
  /\ DestroyedHasNoMembership
  /\ DestroyingAcceptsNoNewAttach
  /\ NoDestroyedInChildren
  /\ NoDestroyedAsParent
  /\ LockTargetConsistent
  /\ DetachedLockTargetSafe
  /\ SecondaryRefsOnlyLiveWidgets
  /\ SnapshotRefsRemainValidOrPinned
  /\ PinnedRefsReleasedBeforeDestroy
  /\ LivenessRetainsOnlyLiveWidgets
  /\ LivenessRetainsReleasedBeforeDestroy

Init ==
  /\ parent = [w \in Widget |-> Null]
  /\ children = [w \in Widget |-> {}]
  /\ state =
       [w \in Widget |->
          IF w = Root
          THEN "Attached"
          ELSE "Detached"]
  /\ lockTarget = [w \in Widget |-> w]
  /\ secondaryRefs = [r \in RefSlot |-> {}]
  /\ snapshotRefs = [s \in Snapshot |-> {}]
  /\ pinnedRefs = {}
  /\ livenessRetains = {}

Attach(p, c) ==
  /\ p \in Widget
  /\ c \in Widget
  /\ p # c
  /\ (p = Root \/ state[p] = "Attached")
  /\ state[p] # "Destroying"
  /\ state[p] # "Destroyed"
  /\ state[c] = "Detached"
  /\ parent' = [parent EXCEPT ![c] = p]
  /\ children' = [children EXCEPT ![p] = @ \cup {c}]
  /\ state' = [state EXCEPT ![c] = "Attached"]
  /\ lockTarget' = [lockTarget EXCEPT ![c] = BoundaryOf(p)]
  /\ UNCHANGED <<secondaryRefs, snapshotRefs, pinnedRefs, livenessRetains>>

IsSubtree(root, ss) ==
  /\ root \in ss
  /\ ss \subseteq Widget
  /\ \A x \in Widget :
       x \in ss <=> (x = root \/ parent[x] \in ss)

SubtreeOf(root) ==
  CHOOSE ss \in SUBSET Widget :
    IsSubtree(root, ss)

DetachSubtree(p, c) ==
  /\ p \in Widget
  /\ c \in Widget
  /\ state[c] = "Attached"
  /\ parent[c] = p
  /\ c \in children[p]
  /\ LET ss == SubtreeOf(c) IN
     /\ parent' =
          [w \in Widget |->
             IF w \in ss
             THEN Null
             ELSE parent[w]]
     /\ children' =
          [w \in Widget |->
             IF w \in ss
             THEN {}
             ELSE IF w = p
             THEN children[w] \ {c}
             ELSE children[w]]
     /\ state' =
          [w \in Widget |->
             IF w \in ss
             THEN "Detached"
             ELSE state[w]]
     /\ lockTarget' =
          [w \in Widget |->
             IF w \in ss
             THEN w
             ELSE lockTarget[w]]
     /\ secondaryRefs' =
          [r \in RefSlot |->
             secondaryRefs[r] \ ss]
     /\ snapshotRefs' = snapshotRefs
     /\ pinnedRefs' = pinnedRefs
     /\ livenessRetains' = livenessRetains \ ss

ReparentSubtree(old, new, c) ==
  /\ old \in Widget
  /\ new \in Widget
  /\ c \in Widget
  /\ old # new
  /\ new # c
  /\ (new = Root \/ state[new] = "Attached")
  /\ state[c] = "Attached"
  /\ parent[c] = old
  /\ c \in children[old]
  /\ state[new] # "Destroying"
  /\ state[new] # "Destroyed"
  /\ LET ss == SubtreeOf(c) IN
     /\ new \notin ss
     /\ parent' = [parent EXCEPT ![c] = new]
     /\ children' =
          [children EXCEPT
             ![old] = @ \ {c},
             ![new] = @ \cup {c}]
     /\ state' = state
     /\ lockTarget' =
          [w \in Widget |->
             IF w \in ss
             THEN BoundaryOf(new)
             ELSE lockTarget[w]]
     /\ UNCHANGED <<secondaryRefs, snapshotRefs, pinnedRefs, livenessRetains>>

RegisterSecondaryRef(r, w) ==
  /\ r \in RefSlot
  /\ w \in Widget
  /\ w # Root
  /\ state[w] = "Attached"
  /\ w \notin secondaryRefs[r]
  /\ secondaryRefs[r] = {}
  /\ secondaryRefs' =
       [secondaryRefs EXCEPT ![r] = {w}]
  /\ UNCHANGED <<parent, children, state, lockTarget,
                 snapshotRefs, pinnedRefs, livenessRetains>>

ClearSecondaryRef(r, w) ==
  /\ r \in RefSlot
  /\ w \in Widget
  /\ w \in secondaryRefs[r]
  /\ secondaryRefs' =
       [secondaryRefs EXCEPT ![r] = @ \ {w}]
  /\ UNCHANGED <<parent, children, state, lockTarget,
                 snapshotRefs, pinnedRefs, livenessRetains>>

RetainLive(w) ==
  /\ w \in Widget
  /\ state[w] = "Attached"
  /\ w \notin livenessRetains
  /\ livenessRetains' = livenessRetains \cup {w}
  /\ UNCHANGED <<parent, children, state, lockTarget,
                 secondaryRefs, snapshotRefs, pinnedRefs>>

ReleaseLive(w) ==
  /\ w \in Widget
  /\ w \in livenessRetains
  /\ livenessRetains' = livenessRetains \ {w}
  /\ UNCHANGED <<parent, children, state, lockTarget,
                 secondaryRefs, snapshotRefs, pinnedRefs>>

TakeSnapshot(s) ==
  /\ s \in Snapshot
  /\ LET ws == {w \in Widget : state[w] = "Attached"} IN
     /\ snapshotRefs[s] = {}
     /\ ws # {}
     /\ snapshotRefs' = [snapshotRefs EXCEPT ![s] = ws]
     /\ pinnedRefs' = pinnedRefs \cup ws
     /\ UNCHANGED <<parent, children, state, lockTarget,
                    secondaryRefs, livenessRetains>>

ReleaseSnapshot(s) ==
  /\ s \in Snapshot
  /\ snapshotRefs[s] # {}
  /\ snapshotRefs' = [snapshotRefs EXCEPT ![s] = {}]
  /\ pinnedRefs' =
       UNION {snapshotRefs'[t] : t \in Snapshot}
  /\ UNCHANGED <<parent, children, state, lockTarget,
                 secondaryRefs, livenessRetains>>

BeginDestroySubtree(w) ==
  /\ w \in Widget
  /\ w # Root
  /\ state[w] \in {"Detached", "Attached"}

  /\ LET ss == SubtreeOf(w) IN
     /\ ss \cap pinnedRefs = {}
     /\ ss \cap livenessRetains = {}
     /\ parent' =
          [x \in Widget |->
             IF x \in ss
             THEN Null
             ELSE parent[x]]
     /\ children' =
          [p \in Widget |->
             IF p \in ss
             THEN {}
             ELSE children[p] \ ss]
     /\ state' =
          [x \in Widget |->
             IF x = w
             THEN "Destroying"
             ELSE IF x \in ss
                  THEN "Detached"
                  ELSE state[x]]
     /\ lockTarget' =
          [x \in Widget |->
             IF x \in ss
             THEN x
             ELSE lockTarget[x]]
     /\ secondaryRefs' =
          [r \in RefSlot |-> secondaryRefs[r] \ ss]
     /\ snapshotRefs' = snapshotRefs
     /\ pinnedRefs' = pinnedRefs
     /\ livenessRetains' = livenessRetains

CommitDestroy(w) ==
  /\ w \in Widget
  /\ state[w] = "Destroying"
  /\ w \notin pinnedRefs
  /\ \A r \in RefSlot : w \notin secondaryRefs[r]
  /\ \A s \in Snapshot : w \notin snapshotRefs[s]
  /\ parent[w] = Null
  /\ children[w] = {}
  /\ state' = [state EXCEPT ![w] = "Destroyed"]
  /\ lockTarget' = [lockTarget EXCEPT ![w] = Null]
  /\ UNCHANGED <<parent, children, secondaryRefs,
                 snapshotRefs, pinnedRefs, livenessRetains>>

Next ==
  \/ \E p, c \in Widget : Attach(p, c)
  \/ \E p, c \in Widget : DetachSubtree(p, c)
  \/ \E old, new, c \in Widget : ReparentSubtree(old, new, c)
  \/ \E r \in RefSlot, w \in Widget : RegisterSecondaryRef(r, w)
  \/ \E r \in RefSlot, w \in Widget : ClearSecondaryRef(r, w)
  \/ \E w \in Widget : RetainLive(w)
  \/ \E w \in Widget : ReleaseLive(w)
  \/ \E s \in Snapshot : TakeSnapshot(s)
  \/ \E s \in Snapshot : ReleaseSnapshot(s)
  \/ \E w \in Widget : BeginDestroySubtree(w)
  \/ \E w \in Widget : CommitDestroy(w)

Spec ==
  Init /\ [][Next]_<<parent, children, state, lockTarget,
                    secondaryRefs, snapshotRefs, pinnedRefs,
                    livenessRetains>>

================================================================================
