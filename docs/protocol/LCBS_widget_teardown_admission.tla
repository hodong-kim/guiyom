---------------- MODULE LCBS_widget_teardown_admission ----------------
EXTENDS Naturals

(***************************************************************************)
(* Focused companion model for the ordinary non-Window Widget seam.       *)
(* It does not redefine LCBS.  It checks that logical admission closes      *)
(* before derived owned-resource teardown begins.                          *)
(***************************************************************************)

LifecycleStates == {"Alive", "Destroying", "Destroyed"}
ResourceStates == {"Owned", "Teardown", "Released"}

VARIABLES lifecycle, resource_state, logical_version

vars == <<lifecycle, resource_state, logical_version>>

TypeOK ==
  /\ lifecycle \in LifecycleStates
  /\ resource_state \in ResourceStates
  /\ logical_version \in 0..2

Init ==
  /\ lifecycle = "Alive"
  /\ resource_state = "Owned"
  /\ logical_version = 0

LogicalMutation ==
  /\ lifecycle = "Alive"
  /\ resource_state = "Owned"
  /\ logical_version < 2
  /\ logical_version' = logical_version + 1
  /\ UNCHANGED <<lifecycle, resource_state>>

BeginDestroy ==
  /\ lifecycle = "Alive"
  /\ lifecycle' = "Destroying"
  /\ UNCHANGED <<resource_state, logical_version>>

BeginDerivedTeardown ==
  /\ lifecycle = "Destroying"
  /\ resource_state = "Owned"
  /\ resource_state' = "Teardown"
  /\ UNCHANGED <<lifecycle, logical_version>>

FinishDerivedTeardown ==
  /\ lifecycle = "Destroying"
  /\ resource_state = "Teardown"
  /\ resource_state' = "Released"
  /\ UNCHANGED <<lifecycle, logical_version>>

CommitDestroy ==
  /\ lifecycle = "Destroying"
  /\ resource_state = "Released"
  /\ lifecycle' = "Destroyed"
  /\ UNCHANGED <<resource_state, logical_version>>

Next ==
  \/ LogicalMutation
  \/ BeginDestroy
  \/ BeginDerivedTeardown
  \/ FinishDerivedTeardown
  \/ CommitDestroy

Spec == Init /\ [][Next]_vars

TeardownAfterAdmissionClosed ==
  resource_state \in {"Teardown", "Released"} => lifecycle # "Alive"

DestroyedRequiresReleasedResources ==
  lifecycle = "Destroyed" => resource_state = "Released"

AliveOwnsDerivedResources ==
  lifecycle = "Alive" => resource_state = "Owned"

=============================================================================
