---- MODULE EBRA_render_present_separation ----
EXTENDS Naturals

(***************************************************************************)
(* Companion model for the render/present responsibility path.             *)
(* Control-command transfer remains in EBRA_main_loop_ownership_independent.  *)
(***************************************************************************)

CONSTANTS Resources, Snapshots, Threads,
          MaxConfigurationRevision, MaxTargetGeneration

NoThread == "NoThread"
NoResource == "NoResource"
NoSnapshot == "NoSnapshot"

SnapshotStates == {"Absent", "Committed", "Consuming"}
AdmissionStates == {"Open", "Closed"}

VARIABLES
  resource_admission,
  resource_reclaimed,
  configuration_revision,
  target_generation_counter,
  target_generation,
  target_storage_live,
  snapshot_state,
  snapshot_resource,
  snapshot_revision,
  renderer_snapshot,
  renderer_lease_holder,
  render_result_available,
  render_result_revision,
  render_result_generation,
  present_lease_holder,
  present_guard,
  presented_revision,
  presented_generation,
  last_retry_revision,
  pending_retry_revision,
  redraw_requested,
  last_present_admission_exact,
  last_target_retirement_safe,
  last_reclamation_safe,
  last_retry_release_guarded

resourceVars ==
  << resource_admission, resource_reclaimed, configuration_revision,
     target_generation_counter, target_generation, target_storage_live >>

snapshotVars ==
  << snapshot_state, snapshot_resource, snapshot_revision, renderer_snapshot,
     renderer_lease_holder >>

resultVars ==
  << render_result_available, render_result_revision,
     render_result_generation >>

presentVars ==
  << present_lease_holder, present_guard, presented_revision,
     presented_generation >>

retryVars ==
  << last_retry_revision, pending_retry_revision, redraw_requested >>

diagnosticVars ==
  << last_present_admission_exact, last_target_retirement_safe,
     last_reclamation_safe, last_retry_release_guarded >>

vars ==
  << resourceVars, snapshotVars, resultVars, presentVars, retryVars,
     diagnosticVars >>

TypeOK ==
  /\ MaxConfigurationRevision \in Nat \ {0}
  /\ MaxTargetGeneration \in Nat \ {0}
  /\ resource_admission \in [Resources -> AdmissionStates]
  /\ resource_reclaimed \in [Resources -> BOOLEAN]
  /\ configuration_revision \in
       [Resources -> 0..MaxConfigurationRevision]
  /\ target_generation_counter \in [Resources -> 0..MaxTargetGeneration]
  /\ target_generation \in [Resources -> 0..MaxTargetGeneration]
  /\ target_storage_live \in [Resources -> BOOLEAN]
  /\ snapshot_state \in [Snapshots -> SnapshotStates]
  /\ snapshot_resource \in [Snapshots -> Resources \cup {NoResource}]
  /\ snapshot_revision \in [Snapshots -> 0..MaxConfigurationRevision]
  /\ renderer_snapshot \in Snapshots \cup {NoSnapshot}
  /\ renderer_lease_holder \in [Resources -> Threads \cup {NoThread}]
  /\ render_result_available \in [Resources -> BOOLEAN]
  /\ render_result_revision \in
       [Resources -> 0..MaxConfigurationRevision]
  /\ render_result_generation \in [Resources -> 0..MaxTargetGeneration]
  /\ present_lease_holder \in [Resources -> Threads \cup {NoThread}]
  /\ present_guard \in [Resources -> BOOLEAN]
  /\ presented_revision \in [Resources -> 0..MaxConfigurationRevision]
  /\ presented_generation \in [Resources -> 0..MaxTargetGeneration]
  /\ last_retry_revision \in [Resources -> 0..MaxConfigurationRevision]
  /\ pending_retry_revision \in [Resources -> 0..MaxConfigurationRevision]
  /\ redraw_requested \in [Resources -> BOOLEAN]
  /\ last_present_admission_exact \in BOOLEAN
  /\ last_target_retirement_safe \in BOOLEAN
  /\ last_reclamation_safe \in BOOLEAN
  /\ last_retry_release_guarded \in BOOLEAN

SnapshotConsistent(s) ==
  CASE snapshot_state[s] = "Absent" ->
         /\ snapshot_resource[s] = NoResource
         /\ snapshot_revision[s] = 0
    [] snapshot_state[s] \in {"Committed", "Consuming"} ->
         /\ snapshot_resource[s] \in Resources
         /\ snapshot_revision[s] \in 1..MaxConfigurationRevision
    [] OTHER -> FALSE

RendererStateConsistent ==
  CASE renderer_snapshot = NoSnapshot ->
         \A r \in Resources : renderer_lease_holder[r] = NoThread
    [] renderer_snapshot \in Snapshots ->
         /\ snapshot_state[renderer_snapshot] = "Consuming"
         /\ \A r \in Resources :
              renderer_lease_holder[r] # NoThread
                => snapshot_resource[renderer_snapshot] = r
    [] OTHER -> FALSE

ResourceConsistent(r) ==
  /\ target_generation[r] <= target_generation_counter[r]
  /\ (target_generation[r] > 0 => target_storage_live[r])
  /\ (render_result_available[r]
       => /\ render_result_revision[r] \in 1..MaxConfigurationRevision
           /\ render_result_generation[r] \in 1..MaxTargetGeneration)
  /\ (~render_result_available[r]
       => /\ render_result_revision[r] = 0
           /\ render_result_generation[r] = 0)
  /\ (present_guard[r]
       => /\ present_lease_holder[r] \in Threads
           /\ presented_revision[r] \in 1..MaxConfigurationRevision
           /\ presented_generation[r] \in 1..MaxTargetGeneration)
  /\ (~present_guard[r]
       => /\ presented_revision[r] = 0
           /\ presented_generation[r] = 0)
  /\ (pending_retry_revision[r] > 0
       => /\ pending_retry_revision[r] = configuration_revision[r]
           /\ last_retry_revision[r] # pending_retry_revision[r]
           /\ target_generation[r] = 0
           /\ present_guard[r])
  /\ (resource_reclaimed[r]
       => /\ resource_admission[r] = "Closed"
           /\ renderer_lease_holder[r] = NoThread
           /\ present_lease_holder[r] = NoThread
           /\ ~present_guard[r]
           /\ ~target_storage_live[r]
           /\ target_generation[r] = 0
           /\ ~render_result_available[r]
           /\ pending_retry_revision[r] = 0
           /\ ~redraw_requested[r])

CoreSafety ==
  /\ \A s \in Snapshots : SnapshotConsistent(s)
  /\ RendererStateConsistent
  /\ \A r \in Resources : ResourceConsistent(r)
  /\ last_present_admission_exact
  /\ last_target_retirement_safe
  /\ last_reclamation_safe
  /\ last_retry_release_guarded

Init ==
  /\ MaxConfigurationRevision \in Nat \ {0}
  /\ MaxTargetGeneration \in Nat \ {0}
  /\ resource_admission = [r \in Resources |-> "Open"]
  /\ resource_reclaimed = [r \in Resources |-> FALSE]
  /\ configuration_revision = [r \in Resources |-> 0]
  /\ target_generation_counter = [r \in Resources |-> 0]
  /\ target_generation = [r \in Resources |-> 0]
  /\ target_storage_live = [r \in Resources |-> FALSE]
  /\ snapshot_state = [s \in Snapshots |-> "Absent"]
  /\ snapshot_resource = [s \in Snapshots |-> NoResource]
  /\ snapshot_revision = [s \in Snapshots |-> 0]
  /\ renderer_snapshot = NoSnapshot
  /\ renderer_lease_holder = [r \in Resources |-> NoThread]
  /\ render_result_available = [r \in Resources |-> FALSE]
  /\ render_result_revision = [r \in Resources |-> 0]
  /\ render_result_generation = [r \in Resources |-> 0]
  /\ present_lease_holder = [r \in Resources |-> NoThread]
  /\ present_guard = [r \in Resources |-> FALSE]
  /\ presented_revision = [r \in Resources |-> 0]
  /\ presented_generation = [r \in Resources |-> 0]
  /\ last_retry_revision = [r \in Resources |-> 0]
  /\ pending_retry_revision = [r \in Resources |-> 0]
  /\ redraw_requested = [r \in Resources |-> FALSE]
  /\ last_present_admission_exact = TRUE
  /\ last_target_retirement_safe = TRUE
  /\ last_reclamation_safe = TRUE
  /\ last_retry_release_guarded = TRUE

AdvanceConfigurationRevision(r) ==
  /\ r \in Resources
  /\ resource_admission[r] = "Open"
  /\ ~resource_reclaimed[r]
  /\ configuration_revision[r] < MaxConfigurationRevision
  /\ configuration_revision' =
       [configuration_revision EXCEPT ![r] = @ + 1]
  /\ pending_retry_revision' =
       [pending_retry_revision EXCEPT ![r] = 0]
  /\ UNCHANGED << resource_admission, resource_reclaimed,
                  target_generation_counter, target_generation,
                  target_storage_live, snapshotVars, resultVars, presentVars,
                  last_retry_revision, redraw_requested, diagnosticVars >>

BuildSnapshot(t, s, r, rev) ==
  /\ t \in Threads
  /\ s \in Snapshots
  /\ r \in Resources
  /\ rev \in 1..MaxConfigurationRevision
  /\ resource_admission[r] = "Open"
  /\ ~resource_reclaimed[r]
  /\ snapshot_state[s] = "Absent"
  /\ snapshot_state' = [snapshot_state EXCEPT ![s] = "Committed"]
  /\ snapshot_resource' = [snapshot_resource EXCEPT ![s] = r]
  /\ snapshot_revision' = [snapshot_revision EXCEPT ![s] = rev]
  /\ UNCHANGED << resourceVars, renderer_snapshot, renderer_lease_holder,
                  resultVars, presentVars, retryVars, diagnosticVars >>

BeginRender(s) ==
  /\ s \in Snapshots
  /\ renderer_snapshot = NoSnapshot
  /\ snapshot_state[s] = "Committed"
  /\ snapshot_state' = [snapshot_state EXCEPT ![s] = "Consuming"]
  /\ renderer_snapshot' = s
  /\ UNCHANGED << resourceVars, snapshot_resource, snapshot_revision,
                  renderer_lease_holder, resultVars, presentVars, retryVars,
                  diagnosticVars >>

AcquireRendererLease(t, r) ==
  /\ t \in Threads
  /\ r \in Resources
  /\ renderer_snapshot \in Snapshots
  /\ snapshot_resource[renderer_snapshot] = r
  /\ snapshot_state[renderer_snapshot] = "Consuming"
  /\ resource_admission[r] = "Open"
  /\ ~resource_reclaimed[r]
  /\ renderer_lease_holder[r] = NoThread
  /\ renderer_lease_holder' = [renderer_lease_holder EXCEPT ![r] = t]
  /\ UNCHANGED << resourceVars, snapshot_state, snapshot_resource,
                  snapshot_revision, renderer_snapshot, resultVars,
                  presentVars, retryVars, diagnosticVars >>

ReleaseRendererLease(t, r) ==
  /\ t \in Threads
  /\ r \in Resources
  /\ renderer_lease_holder[r] = t
  /\ renderer_lease_holder' =
       [renderer_lease_holder EXCEPT ![r] = NoThread]
  /\ UNCHANGED << resourceVars, snapshot_state, snapshot_resource,
                  snapshot_revision, renderer_snapshot, resultVars,
                  presentVars, retryVars, diagnosticVars >>

FinishRender(s) ==
  /\ s \in Snapshots
  /\ renderer_snapshot = s
  /\ snapshot_state[s] = "Consuming"
  /\ renderer_lease_holder[snapshot_resource[s]] = NoThread
  /\ snapshot_state' = [snapshot_state EXCEPT ![s] = "Absent"]
  /\ snapshot_resource' = [snapshot_resource EXCEPT ![s] = NoResource]
  /\ snapshot_revision' = [snapshot_revision EXCEPT ![s] = 0]
  /\ renderer_snapshot' = NoSnapshot
  /\ UNCHANGED << resourceVars, renderer_lease_holder, resultVars,
                  presentVars, retryVars, diagnosticVars >>

RetireInvalidTargetStorage(t, r) ==
  /\ t \in Threads
  /\ r \in Resources
  /\ renderer_lease_holder[r] = t
  /\ target_generation[r] = 0
  /\ target_storage_live[r]
  /\ ~present_guard[r]
  /\ target_storage_live' = [target_storage_live EXCEPT ![r] = FALSE]
  /\ last_target_retirement_safe' =
       /\ renderer_lease_holder[r] = t
       /\ ~present_guard[r]
  /\ UNCHANGED << resource_admission, resource_reclaimed,
                  configuration_revision, target_generation_counter,
                  target_generation, snapshotVars, resultVars, presentVars,
                  retryVars, last_present_admission_exact,
                  last_reclamation_safe, last_retry_release_guarded >>

CreateTargetGeneration(t, r) ==
  /\ t \in Threads
  /\ r \in Resources
  /\ renderer_lease_holder[r] = t
  /\ resource_admission[r] = "Open"
  /\ ~resource_reclaimed[r]
  /\ target_generation[r] = 0
  /\ ~target_storage_live[r]
  /\ target_generation_counter[r] < MaxTargetGeneration
  /\ target_generation_counter' =
       [target_generation_counter EXCEPT ![r] = @ + 1]
  /\ target_generation' =
       [target_generation EXCEPT ![r] = target_generation_counter[r] + 1]
  /\ target_storage_live' = [target_storage_live EXCEPT ![r] = TRUE]
  /\ UNCHANGED << resource_admission, resource_reclaimed,
                  configuration_revision, snapshotVars, resultVars,
                  presentVars, retryVars, diagnosticVars >>

InvalidateTargetGeneration(t, r) ==
  /\ t \in Threads
  /\ r \in Resources
  /\ renderer_lease_holder[r] = t
  /\ target_generation[r] > 0
  /\ target_storage_live[r]
  /\ target_generation' = [target_generation EXCEPT ![r] = 0]
  /\ UNCHANGED << resource_admission, resource_reclaimed,
                  configuration_revision, target_generation_counter,
                  target_storage_live, snapshotVars, resultVars, presentVars,
                  retryVars, diagnosticVars >>

CommitRenderResult(t, r) ==
  /\ t \in Threads
  /\ r \in Resources
  /\ renderer_snapshot \in Snapshots
  /\ snapshot_resource[renderer_snapshot] = r
  /\ renderer_lease_holder[r] = t
  /\ snapshot_revision[renderer_snapshot] = configuration_revision[r]
  /\ target_generation[r] > 0
  /\ target_storage_live[r]
  /\ render_result_available' =
       [render_result_available EXCEPT ![r] = TRUE]
  /\ render_result_revision' =
       [render_result_revision EXCEPT ![r] = configuration_revision[r]]
  /\ render_result_generation' =
       [render_result_generation EXCEPT ![r] = target_generation[r]]
  /\ UNCHANGED << resourceVars, snapshotVars, presentVars, retryVars,
                  diagnosticVars >>

DiscardRenderResult(r) ==
  /\ r \in Resources
  /\ render_result_available[r]
  /\ ~present_guard[r]
  /\ render_result_available' =
       [render_result_available EXCEPT ![r] = FALSE]
  /\ render_result_revision' = [render_result_revision EXCEPT ![r] = 0]
  /\ render_result_generation' = [render_result_generation EXCEPT ![r] = 0]
  /\ UNCHANGED << resourceVars, snapshotVars, presentVars, retryVars,
                  diagnosticVars >>

AcquirePresentLease(t, r) ==
  /\ t \in Threads
  /\ r \in Resources
  /\ resource_admission[r] = "Open"
  /\ ~resource_reclaimed[r]
  /\ render_result_available[r]
  /\ present_lease_holder[r] = NoThread
  /\ present_lease_holder' = [present_lease_holder EXCEPT ![r] = t]
  /\ UNCHANGED << resourceVars, snapshotVars, resultVars, present_guard,
                  presented_revision, presented_generation, retryVars,
                  diagnosticVars >>

BeginPresent(t, r) ==
  /\ t \in Threads
  /\ r \in Resources
  /\ present_lease_holder[r] = t
  /\ ~present_guard[r]
  /\ render_result_available[r]
  /\ render_result_revision[r] = configuration_revision[r]
  /\ target_generation[r] > 0
  /\ render_result_generation[r] = target_generation[r]
  /\ present_guard' = [present_guard EXCEPT ![r] = TRUE]
  /\ presented_revision' =
       [presented_revision EXCEPT ![r] = render_result_revision[r]]
  /\ presented_generation' =
       [presented_generation EXCEPT ![r] = render_result_generation[r]]
  /\ last_present_admission_exact' =
       /\ render_result_revision[r] = configuration_revision[r]
       /\ render_result_generation[r] = target_generation[r]
  /\ UNCHANGED << resourceVars, snapshotVars, resultVars,
                  present_lease_holder, retryVars,
                  last_target_retirement_safe, last_reclamation_safe,
                  last_retry_release_guarded >>

DeferRendererRetry(t, r) ==
  /\ t \in Threads
  /\ r \in Resources
  /\ renderer_lease_holder[r] = t
  /\ resource_admission[r] = "Open"
  /\ configuration_revision[r] > 0
  /\ target_generation[r] = 0
  /\ present_guard[r]
  /\ last_retry_revision[r] # configuration_revision[r]
  /\ pending_retry_revision[r] = 0
  /\ pending_retry_revision' =
       [pending_retry_revision EXCEPT ![r] = configuration_revision[r]]
  /\ UNCHANGED << resourceVars, snapshotVars, resultVars, presentVars,
                  last_retry_revision, redraw_requested, diagnosticVars >>

IssueImmediateRendererRetry(t, r) ==
  /\ t \in Threads
  /\ r \in Resources
  /\ renderer_lease_holder[r] = t
  /\ resource_admission[r] = "Open"
  /\ configuration_revision[r] > 0
  /\ ~(target_generation[r] = 0 /\ present_guard[r])
  /\ last_retry_revision[r] # configuration_revision[r]
  /\ pending_retry_revision[r] = 0
  /\ last_retry_revision' =
       [last_retry_revision EXCEPT ![r] = configuration_revision[r]]
  /\ redraw_requested' = [redraw_requested EXCEPT ![r] = TRUE]
  /\ UNCHANGED << resourceVars, snapshotVars, resultVars, presentVars,
                  pending_retry_revision, diagnosticVars >>

EndPresentReleaseRetry(t, r) ==
  /\ t \in Threads
  /\ r \in Resources
  /\ present_lease_holder[r] = t
  /\ present_guard[r]
  /\ pending_retry_revision[r] = configuration_revision[r]
  /\ pending_retry_revision[r] > 0
  /\ target_generation[r] = 0
  /\ last_retry_revision[r] # pending_retry_revision[r]
  /\ present_guard' = [present_guard EXCEPT ![r] = FALSE]
  /\ presented_revision' = [presented_revision EXCEPT ![r] = 0]
  /\ presented_generation' = [presented_generation EXCEPT ![r] = 0]
  /\ last_retry_revision' =
       [last_retry_revision EXCEPT ![r] = pending_retry_revision[r]]
  /\ pending_retry_revision' = [pending_retry_revision EXCEPT ![r] = 0]
  /\ redraw_requested' = [redraw_requested EXCEPT ![r] = TRUE]
  /\ last_retry_release_guarded' =
       /\ present_guard[r]
       /\ target_generation[r] = 0
       /\ pending_retry_revision[r] = configuration_revision[r]
  /\ UNCHANGED << resourceVars, snapshotVars, resultVars,
                  present_lease_holder, last_present_admission_exact,
                  last_target_retirement_safe, last_reclamation_safe >>

EndPresentWithoutRetry(t, r) ==
  /\ t \in Threads
  /\ r \in Resources
  /\ present_lease_holder[r] = t
  /\ present_guard[r]
  /\ ~(pending_retry_revision[r] = configuration_revision[r]
       /\ pending_retry_revision[r] > 0
       /\ target_generation[r] = 0
       /\ last_retry_revision[r] # pending_retry_revision[r])
  /\ present_guard' = [present_guard EXCEPT ![r] = FALSE]
  /\ presented_revision' = [presented_revision EXCEPT ![r] = 0]
  /\ presented_generation' = [presented_generation EXCEPT ![r] = 0]
  /\ UNCHANGED << resourceVars, snapshotVars, resultVars,
                  present_lease_holder, retryVars, diagnosticVars >>

ReleasePresentLease(t, r) ==
  /\ t \in Threads
  /\ r \in Resources
  /\ present_lease_holder[r] = t
  /\ ~present_guard[r]
  /\ present_lease_holder' = [present_lease_holder EXCEPT ![r] = NoThread]
  /\ UNCHANGED << resourceVars, snapshotVars, resultVars, present_guard,
                  presented_revision, presented_generation, retryVars,
                  diagnosticVars >>

ConsumeRedrawRequest(r) ==
  /\ r \in Resources
  /\ redraw_requested[r]
  /\ redraw_requested' = [redraw_requested EXCEPT ![r] = FALSE]
  /\ UNCHANGED << resourceVars, snapshotVars, resultVars, presentVars,
                  last_retry_revision, pending_retry_revision,
                  diagnosticVars >>

InvalidateResourceAdmission(r) ==
  /\ r \in Resources
  /\ resource_admission[r] = "Open"
  /\ resource_admission' = [resource_admission EXCEPT ![r] = "Closed"]
  /\ pending_retry_revision' = [pending_retry_revision EXCEPT ![r] = 0]
  /\ redraw_requested' = [redraw_requested EXCEPT ![r] = FALSE]
  /\ UNCHANGED << resource_reclaimed, configuration_revision,
                  target_generation_counter, target_generation,
                  target_storage_live, snapshotVars, resultVars, presentVars,
                  last_retry_revision, diagnosticVars >>

ReclaimResource(r) ==
  /\ r \in Resources
  /\ resource_admission[r] = "Closed"
  /\ ~resource_reclaimed[r]
  /\ renderer_lease_holder[r] = NoThread
  /\ present_lease_holder[r] = NoThread
  /\ ~present_guard[r]
  /\ resource_reclaimed' = [resource_reclaimed EXCEPT ![r] = TRUE]
  /\ target_generation' = [target_generation EXCEPT ![r] = 0]
  /\ target_storage_live' = [target_storage_live EXCEPT ![r] = FALSE]
  /\ render_result_available' =
       [render_result_available EXCEPT ![r] = FALSE]
  /\ render_result_revision' = [render_result_revision EXCEPT ![r] = 0]
  /\ render_result_generation' = [render_result_generation EXCEPT ![r] = 0]
  /\ pending_retry_revision' = [pending_retry_revision EXCEPT ![r] = 0]
  /\ redraw_requested' = [redraw_requested EXCEPT ![r] = FALSE]
  /\ last_reclamation_safe' =
       /\ renderer_lease_holder[r] = NoThread
       /\ present_lease_holder[r] = NoThread
       /\ ~present_guard[r]
  /\ UNCHANGED << resource_admission, configuration_revision,
                  target_generation_counter, snapshotVars,
                  presented_revision, presented_generation,
                  present_lease_holder, present_guard, last_retry_revision,
                  last_present_admission_exact, last_target_retirement_safe,
                  last_retry_release_guarded >>

QuiescentAfterReclaim ==
  /\ \A r \in Resources : resource_reclaimed[r]
  /\ UNCHANGED vars

Next ==
  \/ \E r \in Resources : AdvanceConfigurationRevision(r)
  \/ \E t \in Threads, s \in Snapshots, r \in Resources,
         rev \in 1..MaxConfigurationRevision : BuildSnapshot(t, s, r, rev)
  \/ \E s \in Snapshots : BeginRender(s)
  \/ \E t \in Threads, r \in Resources : AcquireRendererLease(t, r)
  \/ \E t \in Threads, r \in Resources : ReleaseRendererLease(t, r)
  \/ \E s \in Snapshots : FinishRender(s)
  \/ \E t \in Threads, r \in Resources :
       RetireInvalidTargetStorage(t, r)
  \/ \E t \in Threads, r \in Resources : CreateTargetGeneration(t, r)
  \/ \E t \in Threads, r \in Resources :
       InvalidateTargetGeneration(t, r)
  \/ \E t \in Threads, r \in Resources : CommitRenderResult(t, r)
  \/ \E r \in Resources : DiscardRenderResult(r)
  \/ \E t \in Threads, r \in Resources : AcquirePresentLease(t, r)
  \/ \E t \in Threads, r \in Resources : BeginPresent(t, r)
  \/ \E t \in Threads, r \in Resources : DeferRendererRetry(t, r)
  \/ \E t \in Threads, r \in Resources :
       IssueImmediateRendererRetry(t, r)
  \/ \E t \in Threads, r \in Resources : EndPresentReleaseRetry(t, r)
  \/ \E t \in Threads, r \in Resources : EndPresentWithoutRetry(t, r)
  \/ \E t \in Threads, r \in Resources : ReleasePresentLease(t, r)
  \/ \E r \in Resources : ConsumeRedrawRequest(r)
  \/ \E r \in Resources : InvalidateResourceAdmission(r)
  \/ \E r \in Resources : ReclaimResource(r)
  \/ QuiescentAfterReclaim

Spec == Init /\ [][Next]_vars

Inv_TypeOK == TypeOK
Inv_SnapshotConsistent == \A s \in Snapshots : SnapshotConsistent(s)
Inv_RendererStateConsistent == RendererStateConsistent
Inv_ResourceConsistent == \A r \in Resources : ResourceConsistent(r)
Inv_PresentAdmissionRequiresCurrentRevisionAndGeneration ==
  last_present_admission_exact
Inv_TargetRetirementWaitsForPresentGuard == last_target_retirement_safe
Inv_ReclamationWaitsForExecutionLeases == last_reclamation_safe
Inv_DeferredRetryReleasedByPresentCompletion == last_retry_release_guarded

Safety ==
  /\ Inv_TypeOK
  /\ Inv_SnapshotConsistent
  /\ Inv_RendererStateConsistent
  /\ Inv_ResourceConsistent
  /\ Inv_PresentAdmissionRequiresCurrentRevisionAndGeneration
  /\ Inv_TargetRetirementWaitsForPresentGuard
  /\ Inv_ReclamationWaitsForExecutionLeases
  /\ Inv_DeferredRetryReleasedByPresentCompletion
  /\ CoreSafety

====
