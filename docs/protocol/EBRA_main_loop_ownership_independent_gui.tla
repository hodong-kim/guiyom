---- MODULE EBRA_main_loop_ownership_independent_gui ----
EXTENDS Naturals

(***************************************************************************)
(* Purpose                                                                 *)
(*                                                                         *)
(* This TLA+ model captures the core EBRA invariants:                        *)
(*                                                                         *)
(*   1. GUI safety is established by explicit session and display          *)
(*      execution boundaries, not by ownership of a particular main loop.  *)
(*   2. A control command crosses from the session boundary to the display  *)
(*      boundary through explicit staged, transferred, acquired, and       *)
(*      consumed states.                                                   *)
(*   3. Transfer, notification, acquisition, consumption, failure,          *)
(*      cancellation, and recovery are distinct transitions.               *)
(*   4. Failure responsibility follows whether transfer was established.   *)
(*   5. Native resources are mutated only in an active display boundary   *)
(*      by a handler that has acquired both the command and control-path     *)
(*      Resource Lease.                                                     *)
(*   6. Logical invalidation closes new Resource Lease admission without    *)
(*      revoking an already acquired execution-path lease.                  *)
(*   7. Session release and Display start/active/close states make teardown *)
(*      admission and terminal responsibility explicit.                     *)
(*   8. Rendering consumes committed snapshots rather than traversing the  *)
(*      mutable GUI tree.                                                   *)
(*                                                                         *)
(* A loop or backend flow supplies processing opportunities only.           *)
(* main_loop_owner is deliberately absent from every boundary, command,     *)
(* native-resource, and rendering guard. ChangeMainLoopOwner may execute    *)
(* independently in any reachable state.                                   *)
(*                                                                         *)
(* Renderer/present Resource Leases, Surface configuration revision, target *)
(* generation, present guards, retry ownership, and reclamation are modeled *)
(* separately in EBRA_render_present_separation.tla so the two paths remain    *)
(* formally distinct.                                                       *)
(*                                                                         *)
(* This is a specification aid for patent drafting, not a full GUI toolkit  *)
(* implementation model.                                                   *)
(***************************************************************************)

CONSTANTS
  GuiObjects,
  Boundaries,
  Threads,
  NativeResources,
  Snapshots

NoThread == "NoThread"
NoBoundary == "NoBoundary"
NoSnapshot == "NoSnapshot"

LoopKinds == {"ExternalLoop", "InternalLoop", "BackendFlow"}
OpportunityKinds ==
  {"None", "SessionEvent", "DisplayCommand", "NativeEvent", "RenderDone"}

CommandStates ==
  {"Absent", "Staged", "Transferred", "Acquired",
   "Consumed", "Failed", "Cancelled"}

CommandOwners == {"None", "Session", "Channel", "Display"}
TerminalPhases == {"None", "BeforeTransfer", "AfterTransfer"}
SnapshotStates == {"Absent", "Committed", "Consuming"}
SessionBoundaryPhases == {"Absent", "Active", "Releasing"}
DisplayBoundaryPhases == {"Closed", "Starting", "Active", "Closing"}
ResourceAdmissionStates == {"Open", "Closed"}
ControlResourceLeaseStates == {"Absent", "Acquired", "Returning"}

VARIABLES
  loop_kind,
  processing_opportunity,
  main_loop_owner,

  session_boundary_active,
  session_boundary,
  session_boundary_holder,
  session_boundary_phase,
  display_boundary_active,
  display_boundary,
  display_boundary_holder,
  display_boundary_phase,

  logical_state,
  last_logical_access_guarded,
  last_command_stage_guarded,

  producer_endpoint_holder,
  consumer_endpoint_holder,
  command_state,
  command_owner,
  transfer_established,
  command_notified,
  terminal_phase,

  snapshot_state,
  renderer_snapshot,
  renderer_reads_mutable_tree,

  native_resource_state,
  native_mutated,
  resource_admission,
  control_resource_lease_state,
  control_resource_lease_holder,
  last_control_resource_lease_acquire_guarded,
  last_native_mutation_guarded,
  last_native_mutation_from_acquired,
  last_native_mutation_from_lease

loopVars ==
  << loop_kind,
     processing_opportunity,
     main_loop_owner >>

boundaryVars ==
  << session_boundary_active,
     session_boundary,
     session_boundary_holder,
     session_boundary_phase,
     display_boundary_active,
     display_boundary,
     display_boundary_holder,
     display_boundary_phase >>

logicalVars ==
  << logical_state,
     last_logical_access_guarded,
     last_command_stage_guarded >>

commandVars ==
  << producer_endpoint_holder,
     consumer_endpoint_holder,
     command_state,
     command_owner,
     transfer_established,
     command_notified,
     terminal_phase >>

snapshotVars ==
  << snapshot_state,
     renderer_snapshot,
     renderer_reads_mutable_tree >>

nativeVars ==
  << native_resource_state,
     native_mutated,
     resource_admission,
     control_resource_lease_state,
     control_resource_lease_holder,
     last_control_resource_lease_acquire_guarded,
     last_native_mutation_guarded,
     last_native_mutation_from_acquired,
     last_native_mutation_from_lease >>

vars ==
  << loopVars,
     boundaryVars,
     logicalVars,
     commandVars,
     snapshotVars,
     nativeVars >>

(***************************************************************************)
(* Boundary predicates                                                      *)
(***************************************************************************)

SessionBoundaryValid(t) ==
  /\ t \in Threads
  /\ session_boundary_active
  /\ session_boundary_phase = "Active"
  /\ session_boundary \in Boundaries
  /\ session_boundary_holder = t

DisplayBoundaryValid(t) ==
  /\ t \in Threads
  /\ display_boundary_active
  /\ display_boundary_phase = "Active"
  /\ display_boundary \in Boundaries
  /\ display_boundary_holder = t

(***************************************************************************)
(* Type and state-consistency predicates                                    *)
(***************************************************************************)

TypeOK ==
  /\ loop_kind \in LoopKinds
  /\ processing_opportunity \in OpportunityKinds
  /\ main_loop_owner \in Threads \cup {NoThread}

  /\ session_boundary_active \in BOOLEAN
  /\ session_boundary \in Boundaries \cup {NoBoundary}
  /\ session_boundary_holder \in Threads \cup {NoThread}
  /\ session_boundary_phase \in SessionBoundaryPhases
  /\ display_boundary_active \in BOOLEAN
  /\ display_boundary \in Boundaries \cup {NoBoundary}
  /\ display_boundary_holder \in Threads \cup {NoThread}
  /\ display_boundary_phase \in DisplayBoundaryPhases

  /\ logical_state \in [GuiObjects -> BOOLEAN]
  /\ last_logical_access_guarded \in BOOLEAN
  /\ last_command_stage_guarded \in BOOLEAN

  /\ producer_endpoint_holder \in Threads \cup {NoThread}
  /\ consumer_endpoint_holder \in Threads \cup {NoThread}
  /\ command_state \in [NativeResources -> CommandStates]
  /\ command_owner \in [NativeResources -> CommandOwners]
  /\ transfer_established \in [NativeResources -> BOOLEAN]
  /\ command_notified \in [NativeResources -> BOOLEAN]
  /\ terminal_phase \in [NativeResources -> TerminalPhases]

  /\ snapshot_state \in [Snapshots -> SnapshotStates]
  /\ renderer_snapshot \in Snapshots \cup {NoSnapshot}
  /\ renderer_reads_mutable_tree \in BOOLEAN

  /\ native_resource_state \in [NativeResources -> BOOLEAN]
  /\ native_mutated \in SUBSET NativeResources
  /\ resource_admission \in [NativeResources -> ResourceAdmissionStates]
  /\ control_resource_lease_state \in [NativeResources -> ControlResourceLeaseStates]
  /\ control_resource_lease_holder \in
       [NativeResources -> Threads \cup {NoThread}]
  /\ last_control_resource_lease_acquire_guarded \in BOOLEAN
  /\ last_native_mutation_guarded \in BOOLEAN
  /\ last_native_mutation_from_acquired \in BOOLEAN
  /\ last_native_mutation_from_lease \in BOOLEAN

BoundaryStateConsistent ==
  /\ (session_boundary_active
       <=> /\ session_boundary \in Boundaries
           /\ session_boundary_holder \in Threads)
  /\ (~session_boundary_active
       <=> /\ session_boundary = NoBoundary
           /\ session_boundary_holder = NoThread)
  /\ (session_boundary_phase = "Absent"
       <=> ~session_boundary_active)
  /\ (session_boundary_phase \in {"Active", "Releasing"}
       <=> session_boundary_active)
  /\ (display_boundary_active
       <=> /\ display_boundary \in Boundaries
           /\ display_boundary_holder \in Threads)
  /\ (~display_boundary_active
       <=> /\ display_boundary = NoBoundary
           /\ display_boundary_holder = NoThread)
  /\ (display_boundary_phase = "Closed"
       <=> ~display_boundary_active)
  /\ (display_boundary_phase \in {"Starting", "Active", "Closing"}
       <=> display_boundary_active)

DistinctExecutionBoundaries ==
  (session_boundary_active /\ display_boundary_active)
    => session_boundary # display_boundary

CommandStateConsistent(r) ==
  CASE command_state[r] = "Absent" ->
         /\ command_owner[r] = "None"
         /\ ~transfer_established[r]
         /\ ~command_notified[r]
         /\ terminal_phase[r] = "None"
    [] command_state[r] = "Staged" ->
         /\ command_owner[r] = "Session"
         /\ ~transfer_established[r]
         /\ ~command_notified[r]
         /\ terminal_phase[r] = "None"
    [] command_state[r] = "Transferred" ->
         /\ command_owner[r] = "Channel"
         /\ transfer_established[r]
         /\ terminal_phase[r] = "None"
    [] command_state[r] = "Acquired" ->
         /\ command_owner[r] = "Display"
         /\ transfer_established[r]
         /\ ~command_notified[r]
         /\ terminal_phase[r] = "None"
    [] command_state[r] = "Consumed" ->
         /\ command_owner[r] = "None"
         /\ ~transfer_established[r]
         /\ ~command_notified[r]
         /\ terminal_phase[r] = "None"
    [] command_state[r] \in {"Failed", "Cancelled"} ->
         /\ ~command_notified[r]
         /\ terminal_phase[r] \in {"BeforeTransfer", "AfterTransfer"}
         /\ IF terminal_phase[r] = "BeforeTransfer"
               THEN /\ command_owner[r] = "Session"
                    /\ ~transfer_established[r]
               ELSE /\ command_owner[r] \in {"Channel", "Display"}
                    /\ transfer_established[r]
    [] OTHER -> FALSE

ControlResourceLeaseStateConsistent(r) ==
  CASE control_resource_lease_state[r] = "Absent" ->
         control_resource_lease_holder[r] = NoThread
    [] control_resource_lease_state[r] \in {"Acquired", "Returning"} ->
         /\ control_resource_lease_holder[r] \in Threads
         /\ command_state[r] = "Acquired"
         /\ command_owner[r] = "Display"
         /\ transfer_established[r]
    [] OTHER -> FALSE

DisplayClosingOwnsNoAcquiredWork ==
  display_boundary_phase \in {"Closing", "Closed"}
    => /\ consumer_endpoint_holder = NoThread
        /\ \A r \in NativeResources :
             /\ command_owner[r] # "Display"
             /\ control_resource_lease_state[r] = "Absent"

RendererStateConsistent ==
  /\ (renderer_snapshot = NoSnapshot
       => ~renderer_reads_mutable_tree)
  /\ (renderer_snapshot \in Snapshots
       => /\ snapshot_state[renderer_snapshot] = "Consuming"
           /\ ~renderer_reads_mutable_tree)

CoreSafety ==
  /\ BoundaryStateConsistent
  /\ DistinctExecutionBoundaries
  /\ last_logical_access_guarded
  /\ last_command_stage_guarded
  /\ \A r \in NativeResources : CommandStateConsistent(r)
  /\ \A r \in NativeResources : ControlResourceLeaseStateConsistent(r)
  /\ DisplayClosingOwnsNoAcquiredWork
  /\ RendererStateConsistent
  /\ last_control_resource_lease_acquire_guarded
  /\ last_native_mutation_guarded
  /\ last_native_mutation_from_acquired
  /\ last_native_mutation_from_lease

(***************************************************************************)
(* Initialization                                                           *)
(***************************************************************************)

Init ==
  /\ loop_kind \in LoopKinds
  /\ processing_opportunity = "None"
  /\ main_loop_owner \in Threads \cup {NoThread}

  /\ session_boundary_active = FALSE
  /\ session_boundary = NoBoundary
  /\ session_boundary_holder = NoThread
  /\ session_boundary_phase = "Absent"
  /\ display_boundary_active = FALSE
  /\ display_boundary = NoBoundary
  /\ display_boundary_holder = NoThread
  /\ display_boundary_phase = "Closed"

  /\ logical_state = [g \in GuiObjects |-> FALSE]
  /\ last_logical_access_guarded = TRUE
  /\ last_command_stage_guarded = TRUE

  /\ producer_endpoint_holder = NoThread
  /\ consumer_endpoint_holder = NoThread
  /\ command_state = [r \in NativeResources |-> "Absent"]
  /\ command_owner = [r \in NativeResources |-> "None"]
  /\ transfer_established = [r \in NativeResources |-> FALSE]
  /\ command_notified = [r \in NativeResources |-> FALSE]
  /\ terminal_phase = [r \in NativeResources |-> "None"]

  /\ snapshot_state = [s \in Snapshots |-> "Absent"]
  /\ renderer_snapshot = NoSnapshot
  /\ renderer_reads_mutable_tree = FALSE

  /\ native_resource_state = [r \in NativeResources |-> FALSE]
  /\ native_mutated = {}
  /\ resource_admission = [r \in NativeResources |-> "Open"]
  /\ control_resource_lease_state = [r \in NativeResources |-> "Absent"]
  /\ control_resource_lease_holder = [r \in NativeResources |-> NoThread]
  /\ last_control_resource_lease_acquire_guarded = TRUE
  /\ last_native_mutation_guarded = TRUE
  /\ last_native_mutation_from_acquired = TRUE
  /\ last_native_mutation_from_lease = TRUE

(***************************************************************************)
(* Processing opportunities and main-loop ownership                         *)
(***************************************************************************)

SupplyProcessingOpportunity(kind, opportunity) ==
  /\ kind \in LoopKinds
  /\ opportunity \in OpportunityKinds \ {"None"}
  /\ loop_kind' = kind
  /\ processing_opportunity' = opportunity
  /\ UNCHANGED << main_loop_owner,
                  boundaryVars,
                  logicalVars,
                  commandVars,
                  snapshotVars,
                  nativeVars >>

ChangeMainLoopOwner(t) ==
  /\ t \in Threads \cup {NoThread}
  /\ main_loop_owner' = t
  /\ UNCHANGED << loop_kind,
                  processing_opportunity,
                  boundaryVars,
                  logicalVars,
                  commandVars,
                  snapshotVars,
                  nativeVars >>

(***************************************************************************)
(* Session and display execution boundaries                                 *)
(***************************************************************************)

EnterSessionBoundary(t, b) ==
  /\ t \in Threads
  /\ b \in Boundaries
  /\ ~session_boundary_active
  /\ session_boundary_phase = "Absent"
  /\ (~display_boundary_active \/ b # display_boundary)
  /\ session_boundary_active' = TRUE
  /\ session_boundary' = b
  /\ session_boundary_holder' = t
  /\ session_boundary_phase' = "Active"
  /\ UNCHANGED << loopVars,
                  display_boundary_active,
                  display_boundary,
                  display_boundary_holder,
                  display_boundary_phase,
                  logicalVars,
                  commandVars,
                  snapshotVars,
                  nativeVars >>

BeginSessionBoundaryRelease(t, b) ==
  /\ SessionBoundaryValid(t)
  /\ session_boundary = b
  /\ producer_endpoint_holder = NoThread
  /\ session_boundary_phase' = "Releasing"
  /\ UNCHANGED << loopVars,
                  session_boundary_active,
                  session_boundary,
                  session_boundary_holder,
                  display_boundary_active,
                  display_boundary,
                  display_boundary_holder,
                  display_boundary_phase,
                  logicalVars,
                  commandVars,
                  snapshotVars,
                  nativeVars >>

FinishSessionBoundaryRelease(t, b) ==
  /\ t \in Threads
  /\ session_boundary_phase = "Releasing"
  /\ session_boundary = b
  /\ session_boundary_holder = t
  /\ producer_endpoint_holder = NoThread
  /\ session_boundary_active' = FALSE
  /\ session_boundary' = NoBoundary
  /\ session_boundary_holder' = NoThread
  /\ session_boundary_phase' = "Absent"
  /\ UNCHANGED << loopVars,
                  display_boundary_active,
                  display_boundary,
                  display_boundary_holder,
                  display_boundary_phase,
                  logicalVars,
                  commandVars,
                  snapshotVars,
                  nativeVars >>

StartDisplayBoundary(t, b) ==
  /\ t \in Threads
  /\ b \in Boundaries
  /\ ~display_boundary_active
  /\ display_boundary_phase = "Closed"
  /\ (~session_boundary_active \/ b # session_boundary)
  /\ display_boundary_active' = TRUE
  /\ display_boundary' = b
  /\ display_boundary_holder' = t
  /\ display_boundary_phase' = "Starting"
  /\ UNCHANGED << loopVars,
                  session_boundary_active,
                  session_boundary,
                  session_boundary_holder,
                  session_boundary_phase,
                  logicalVars,
                  commandVars,
                  snapshotVars,
                  nativeVars >>

ActivateDisplayBoundary(t, b) ==
  /\ t \in Threads
  /\ display_boundary_active
  /\ display_boundary = b
  /\ display_boundary_holder = t
  /\ display_boundary_phase = "Starting"
  /\ display_boundary_phase' = "Active"
  /\ UNCHANGED << loopVars,
                  session_boundary_active,
                  session_boundary,
                  session_boundary_holder,
                  session_boundary_phase,
                  display_boundary_active,
                  display_boundary,
                  display_boundary_holder,
                  logicalVars,
                  commandVars,
                  snapshotVars,
                  nativeVars >>

BeginDisplayBoundaryClose(t, b) ==
  /\ DisplayBoundaryValid(t)
  /\ display_boundary = b
  /\ consumer_endpoint_holder = NoThread
  /\ \A r \in NativeResources :
       /\ command_owner[r] # "Display"
       /\ control_resource_lease_state[r] = "Absent"
  /\ display_boundary_phase' = "Closing"
  /\ UNCHANGED << loopVars,
                  session_boundary_active,
                  session_boundary,
                  session_boundary_holder,
                  session_boundary_phase,
                  display_boundary_active,
                  display_boundary,
                  display_boundary_holder,
                  logicalVars,
                  commandVars,
                  snapshotVars,
                  nativeVars >>

FinishDisplayBoundaryClose(t, b) ==
  /\ t \in Threads
  /\ display_boundary_active
  /\ display_boundary = b
  /\ display_boundary_holder = t
  /\ display_boundary_phase = "Closing"
  /\ consumer_endpoint_holder = NoThread
  /\ \A r \in NativeResources :
       /\ command_owner[r] # "Display"
       /\ control_resource_lease_state[r] = "Absent"
  /\ display_boundary_active' = FALSE
  /\ display_boundary' = NoBoundary
  /\ display_boundary_holder' = NoThread
  /\ display_boundary_phase' = "Closed"
  /\ UNCHANGED << loopVars,
                  session_boundary_active,
                  session_boundary,
                  session_boundary_holder,
                  session_boundary_phase,
                  logicalVars,
                  commandVars,
                  snapshotVars,
                  nativeVars >>

(***************************************************************************)
(* Session logical state and producer endpoint                              *)
(***************************************************************************)

LogicalStateAccess(t, g) ==
  /\ t \in Threads
  /\ g \in GuiObjects
  /\ SessionBoundaryValid(t)
  /\ logical_state' = [logical_state EXCEPT ![g] = ~@]
  /\ last_logical_access_guarded' = SessionBoundaryValid(t)
  /\ UNCHANGED << loopVars,
                  boundaryVars,
                  last_command_stage_guarded,
                  commandVars,
                  snapshotVars,
                  nativeVars >>

AcquireProducerEndpoint(t) ==
  /\ SessionBoundaryValid(t)
  /\ producer_endpoint_holder = NoThread
  /\ producer_endpoint_holder' = t
  /\ UNCHANGED << loopVars,
                  boundaryVars,
                  logicalVars,
                  consumer_endpoint_holder,
                  command_state,
                  command_owner,
                  transfer_established,
                  command_notified,
                  terminal_phase,
                  snapshotVars,
                  nativeVars >>

ReleaseProducerEndpoint(t) ==
  /\ SessionBoundaryValid(t)
  /\ producer_endpoint_holder = t
  /\ producer_endpoint_holder' = NoThread
  /\ UNCHANGED << loopVars,
                  boundaryVars,
                  logicalVars,
                  consumer_endpoint_holder,
                  command_state,
                  command_owner,
                  transfer_established,
                  command_notified,
                  terminal_phase,
                  snapshotVars,
                  nativeVars >>

StageControlCommand(t, r) ==
  /\ t \in Threads
  /\ r \in NativeResources
  /\ SessionBoundaryValid(t)
  /\ producer_endpoint_holder = t
  /\ command_state[r] = "Absent"
  /\ command_state' = [command_state EXCEPT ![r] = "Staged"]
  /\ command_owner' = [command_owner EXCEPT ![r] = "Session"]
  /\ transfer_established' =
       [transfer_established EXCEPT ![r] = FALSE]
  /\ command_notified' = [command_notified EXCEPT ![r] = FALSE]
  /\ terminal_phase' = [terminal_phase EXCEPT ![r] = "None"]
  /\ last_command_stage_guarded' = SessionBoundaryValid(t)
  /\ UNCHANGED << loopVars,
                  boundaryVars,
                  logical_state,
                  last_logical_access_guarded,
                  producer_endpoint_holder,
                  consumer_endpoint_holder,
                  snapshotVars,
                  nativeVars >>

(***************************************************************************)
(* Command transfer and consumer endpoint                                   *)
(***************************************************************************)

EstablishTransfer(t, r) ==
  /\ t \in Threads
  /\ r \in NativeResources
  /\ SessionBoundaryValid(t)
  /\ producer_endpoint_holder = t
  /\ command_state[r] = "Staged"
  /\ command_owner[r] = "Session"
  /\ ~transfer_established[r]
  /\ command_state' = [command_state EXCEPT ![r] = "Transferred"]
  /\ command_owner' = [command_owner EXCEPT ![r] = "Channel"]
  /\ transfer_established' =
       [transfer_established EXCEPT ![r] = TRUE]
  /\ UNCHANGED << loopVars,
                  boundaryVars,
                  logicalVars,
                  producer_endpoint_holder,
                  consumer_endpoint_holder,
                  command_notified,
                  terminal_phase,
                  snapshotVars,
                  nativeVars >>

NotifyConsumer(r) ==
  /\ r \in NativeResources
  /\ command_state[r] = "Transferred"
  /\ command_owner[r] = "Channel"
  /\ transfer_established[r]
  /\ ~command_notified[r]
  /\ command_notified' = [command_notified EXCEPT ![r] = TRUE]
  /\ UNCHANGED << loopVars,
                  boundaryVars,
                  logicalVars,
                  producer_endpoint_holder,
                  consumer_endpoint_holder,
                  command_state,
                  command_owner,
                  transfer_established,
                  terminal_phase,
                  snapshotVars,
                  nativeVars >>

DropNotification(r) ==
  /\ r \in NativeResources
  /\ command_state[r] = "Transferred"
  /\ transfer_established[r]
  /\ command_notified[r]
  /\ command_notified' = [command_notified EXCEPT ![r] = FALSE]
  /\ UNCHANGED << loopVars,
                  boundaryVars,
                  logicalVars,
                  producer_endpoint_holder,
                  consumer_endpoint_holder,
                  command_state,
                  command_owner,
                  transfer_established,
                  terminal_phase,
                  snapshotVars,
                  nativeVars >>

AcquireConsumerEndpoint(t) ==
  /\ DisplayBoundaryValid(t)
  /\ consumer_endpoint_holder = NoThread
  /\ consumer_endpoint_holder' = t
  /\ UNCHANGED << loopVars,
                  boundaryVars,
                  logicalVars,
                  producer_endpoint_holder,
                  command_state,
                  command_owner,
                  transfer_established,
                  command_notified,
                  terminal_phase,
                  snapshotVars,
                  nativeVars >>

ReleaseConsumerEndpoint(t) ==
  /\ DisplayBoundaryValid(t)
  /\ consumer_endpoint_holder = t
  /\ \A r \in NativeResources : command_owner[r] # "Display"
  /\ consumer_endpoint_holder' = NoThread
  /\ UNCHANGED << loopVars,
                  boundaryVars,
                  logicalVars,
                  producer_endpoint_holder,
                  command_state,
                  command_owner,
                  transfer_established,
                  command_notified,
                  terminal_phase,
                  snapshotVars,
                  nativeVars >>

AcquireTransferredCommand(t, r) ==
  /\ t \in Threads
  /\ r \in NativeResources
  /\ DisplayBoundaryValid(t)
  /\ consumer_endpoint_holder = t
  /\ command_state[r] = "Transferred"
  /\ command_owner[r] = "Channel"
  /\ transfer_established[r]
  /\ command_state' = [command_state EXCEPT ![r] = "Acquired"]
  /\ command_owner' = [command_owner EXCEPT ![r] = "Display"]
  /\ command_notified' = [command_notified EXCEPT ![r] = FALSE]
  /\ UNCHANGED << loopVars,
                  boundaryVars,
                  logicalVars,
                  producer_endpoint_holder,
                  consumer_endpoint_holder,
                  transfer_established,
                  terminal_phase,
                  snapshotVars,
                  nativeVars >>

AcquireControlResourceLease(t, r) ==
  /\ t \in Threads
  /\ r \in NativeResources
  /\ DisplayBoundaryValid(t)
  /\ consumer_endpoint_holder = t
  /\ command_state[r] = "Acquired"
  /\ command_owner[r] = "Display"
  /\ resource_admission[r] = "Open"
  /\ control_resource_lease_state[r] = "Absent"
  /\ control_resource_lease_state' =
       [control_resource_lease_state EXCEPT ![r] = "Acquired"]
  /\ control_resource_lease_holder' = [control_resource_lease_holder EXCEPT ![r] = t]
  /\ last_control_resource_lease_acquire_guarded' = DisplayBoundaryValid(t)
  /\ UNCHANGED << loopVars,
                  boundaryVars,
                  logicalVars,
                  commandVars,
                  snapshotVars,
                  native_resource_state,
                  native_mutated,
                  resource_admission,
                  last_native_mutation_guarded,
                  last_native_mutation_from_acquired,
                  last_native_mutation_from_lease >>

InvalidateResourceAdmission(t, r) ==
  /\ t \in Threads
  /\ r \in NativeResources
  /\ SessionBoundaryValid(t)
  /\ resource_admission[r] = "Open"
  /\ resource_admission' = [resource_admission EXCEPT ![r] = "Closed"]
  /\ UNCHANGED << loopVars,
                  boundaryVars,
                  logicalVars,
                  commandVars,
                  snapshotVars,
                  native_resource_state,
                  native_mutated,
                  control_resource_lease_state,
                  control_resource_lease_holder,
                  last_control_resource_lease_acquire_guarded,
                  last_native_mutation_guarded,
                  last_native_mutation_from_acquired,
                  last_native_mutation_from_lease >>

RestoreResourceAdmission(t, r) ==
  /\ t \in Threads
  /\ r \in NativeResources
  /\ SessionBoundaryValid(t)
  /\ resource_admission[r] = "Closed"
  /\ control_resource_lease_state[r] = "Absent"
  /\ command_owner[r] # "Display"
  /\ resource_admission' = [resource_admission EXCEPT ![r] = "Open"]
  /\ UNCHANGED << loopVars,
                  boundaryVars,
                  logicalVars,
                  commandVars,
                  snapshotVars,
                  native_resource_state,
                  native_mutated,
                  control_resource_lease_state,
                  control_resource_lease_holder,
                  last_control_resource_lease_acquire_guarded,
                  last_native_mutation_guarded,
                  last_native_mutation_from_acquired,
                  last_native_mutation_from_lease >>

MutateNativeResource(t, r) ==
  /\ t \in Threads
  /\ r \in NativeResources
  /\ DisplayBoundaryValid(t)
  /\ consumer_endpoint_holder = t
  /\ command_state[r] = "Acquired"
  /\ command_owner[r] = "Display"
  /\ transfer_established[r]
  /\ control_resource_lease_state[r] = "Acquired"
  /\ control_resource_lease_holder[r] = t
  /\ native_resource_state' =
       [native_resource_state EXCEPT ![r] = ~@]
  /\ native_mutated' = native_mutated \cup {r}
  /\ last_native_mutation_guarded' = DisplayBoundaryValid(t)
  /\ last_native_mutation_from_acquired' =
       /\ command_state[r] = "Acquired"
       /\ command_owner[r] = "Display"
       /\ transfer_established[r]
  /\ last_native_mutation_from_lease' =
       /\ control_resource_lease_state[r] = "Acquired"
       /\ control_resource_lease_holder[r] = t
  /\ UNCHANGED << loopVars,
                  boundaryVars,
                  logicalVars,
                  commandVars,
                  snapshotVars,
                  resource_admission,
                  control_resource_lease_state,
                  control_resource_lease_holder,
                  last_control_resource_lease_acquire_guarded >>

BeginReturnControlResourceLease(t, r) ==
  /\ t \in Threads
  /\ r \in NativeResources
  /\ DisplayBoundaryValid(t)
  /\ control_resource_lease_state[r] = "Acquired"
  /\ control_resource_lease_holder[r] = t
  /\ control_resource_lease_state' =
       [control_resource_lease_state EXCEPT ![r] = "Returning"]
  /\ UNCHANGED << loopVars,
                  boundaryVars,
                  logicalVars,
                  commandVars,
                  snapshotVars,
                  native_resource_state,
                  native_mutated,
                  resource_admission,
                  control_resource_lease_holder,
                  last_control_resource_lease_acquire_guarded,
                  last_native_mutation_guarded,
                  last_native_mutation_from_acquired,
                  last_native_mutation_from_lease >>

FinishReturnControlResourceLease(t, r) ==
  /\ t \in Threads
  /\ r \in NativeResources
  /\ DisplayBoundaryValid(t)
  /\ control_resource_lease_state[r] = "Returning"
  /\ control_resource_lease_holder[r] = t
  /\ control_resource_lease_state' =
       [control_resource_lease_state EXCEPT ![r] = "Absent"]
  /\ control_resource_lease_holder' =
       [control_resource_lease_holder EXCEPT ![r] = NoThread]
  /\ UNCHANGED << loopVars,
                  boundaryVars,
                  logicalVars,
                  commandVars,
                  snapshotVars,
                  native_resource_state,
                  native_mutated,
                  resource_admission,
                  last_control_resource_lease_acquire_guarded,
                  last_native_mutation_guarded,
                  last_native_mutation_from_acquired,
                  last_native_mutation_from_lease >>

ConsumeAcquiredCommand(t, r) ==
  /\ t \in Threads
  /\ r \in NativeResources
  /\ DisplayBoundaryValid(t)
  /\ consumer_endpoint_holder = t
  /\ command_state[r] = "Acquired"
  /\ command_owner[r] = "Display"
  /\ transfer_established[r]
  /\ control_resource_lease_state[r] = "Absent"
  /\ command_state' = [command_state EXCEPT ![r] = "Consumed"]
  /\ command_owner' = [command_owner EXCEPT ![r] = "None"]
  /\ transfer_established' =
       [transfer_established EXCEPT ![r] = FALSE]
  /\ command_notified' = [command_notified EXCEPT ![r] = FALSE]
  /\ terminal_phase' = [terminal_phase EXCEPT ![r] = "None"]
  /\ UNCHANGED << loopVars,
                  boundaryVars,
                  logicalVars,
                  producer_endpoint_holder,
                  consumer_endpoint_holder,
                  snapshotVars,
                  nativeVars >>

RecycleConsumedCommand(t, r) ==
  /\ t \in Threads
  /\ r \in NativeResources
  /\ DisplayBoundaryValid(t)
  /\ consumer_endpoint_holder = t
  /\ command_state[r] = "Consumed"
  /\ command_state' = [command_state EXCEPT ![r] = "Absent"]
  /\ UNCHANGED << loopVars,
                  boundaryVars,
                  logicalVars,
                  producer_endpoint_holder,
                  consumer_endpoint_holder,
                  command_owner,
                  transfer_established,
                  command_notified,
                  terminal_phase,
                  snapshotVars,
                  nativeVars >>

(***************************************************************************)
(* Failure, cancellation, and recovery                                      *)
(***************************************************************************)

FailBeforeTransfer(t, r) ==
  /\ t \in Threads
  /\ r \in NativeResources
  /\ SessionBoundaryValid(t)
  /\ producer_endpoint_holder = t
  /\ command_state[r] = "Staged"
  /\ command_owner[r] = "Session"
  /\ ~transfer_established[r]
  /\ command_state' = [command_state EXCEPT ![r] = "Failed"]
  /\ terminal_phase' =
       [terminal_phase EXCEPT ![r] = "BeforeTransfer"]
  /\ UNCHANGED << loopVars,
                  boundaryVars,
                  logicalVars,
                  producer_endpoint_holder,
                  consumer_endpoint_holder,
                  command_owner,
                  transfer_established,
                  command_notified,
                  snapshotVars,
                  nativeVars >>

FailTransferredCommand(t, r) ==
  /\ t \in Threads
  /\ r \in NativeResources
  /\ DisplayBoundaryValid(t)
  /\ consumer_endpoint_holder = t
  /\ command_state[r] = "Transferred"
  /\ command_owner[r] = "Channel"
  /\ transfer_established[r]
  /\ command_state' = [command_state EXCEPT ![r] = "Failed"]
  /\ command_notified' = [command_notified EXCEPT ![r] = FALSE]
  /\ terminal_phase' =
       [terminal_phase EXCEPT ![r] = "AfterTransfer"]
  /\ UNCHANGED << loopVars,
                  boundaryVars,
                  logicalVars,
                  producer_endpoint_holder,
                  consumer_endpoint_holder,
                  command_owner,
                  transfer_established,
                  snapshotVars,
                  nativeVars >>

FailAcquiredCommand(t, r) ==
  /\ t \in Threads
  /\ r \in NativeResources
  /\ DisplayBoundaryValid(t)
  /\ consumer_endpoint_holder = t
  /\ command_state[r] = "Acquired"
  /\ command_owner[r] = "Display"
  /\ transfer_established[r]
  /\ control_resource_lease_state[r] = "Absent"
  /\ command_state' = [command_state EXCEPT ![r] = "Failed"]
  /\ terminal_phase' =
       [terminal_phase EXCEPT ![r] = "AfterTransfer"]
  /\ UNCHANGED << loopVars,
                  boundaryVars,
                  logicalVars,
                  producer_endpoint_holder,
                  consumer_endpoint_holder,
                  command_owner,
                  transfer_established,
                  command_notified,
                  snapshotVars,
                  nativeVars >>

CancelBeforeTransfer(t, r) ==
  /\ t \in Threads
  /\ r \in NativeResources
  /\ SessionBoundaryValid(t)
  /\ producer_endpoint_holder = t
  /\ command_state[r] = "Staged"
  /\ command_owner[r] = "Session"
  /\ ~transfer_established[r]
  /\ command_state' = [command_state EXCEPT ![r] = "Cancelled"]
  /\ terminal_phase' =
       [terminal_phase EXCEPT ![r] = "BeforeTransfer"]
  /\ UNCHANGED << loopVars,
                  boundaryVars,
                  logicalVars,
                  producer_endpoint_holder,
                  consumer_endpoint_holder,
                  command_owner,
                  transfer_established,
                  command_notified,
                  snapshotVars,
                  nativeVars >>

CancelTransferredCommand(t, r) ==
  /\ t \in Threads
  /\ r \in NativeResources
  /\ DisplayBoundaryValid(t)
  /\ consumer_endpoint_holder = t
  /\ command_state[r] = "Transferred"
  /\ command_owner[r] = "Channel"
  /\ transfer_established[r]
  /\ command_state' = [command_state EXCEPT ![r] = "Cancelled"]
  /\ command_notified' = [command_notified EXCEPT ![r] = FALSE]
  /\ terminal_phase' =
       [terminal_phase EXCEPT ![r] = "AfterTransfer"]
  /\ UNCHANGED << loopVars,
                  boundaryVars,
                  logicalVars,
                  producer_endpoint_holder,
                  consumer_endpoint_holder,
                  command_owner,
                  transfer_established,
                  snapshotVars,
                  nativeVars >>

CancelAcquiredCommand(t, r) ==
  /\ t \in Threads
  /\ r \in NativeResources
  /\ DisplayBoundaryValid(t)
  /\ consumer_endpoint_holder = t
  /\ command_state[r] = "Acquired"
  /\ command_owner[r] = "Display"
  /\ transfer_established[r]
  /\ control_resource_lease_state[r] = "Absent"
  /\ command_state' = [command_state EXCEPT ![r] = "Cancelled"]
  /\ terminal_phase' =
       [terminal_phase EXCEPT ![r] = "AfterTransfer"]
  /\ UNCHANGED << loopVars,
                  boundaryVars,
                  logicalVars,
                  producer_endpoint_holder,
                  consumer_endpoint_holder,
                  command_owner,
                  transfer_established,
                  command_notified,
                  snapshotVars,
                  nativeVars >>

RecoverSessionCommand(t, r) ==
  /\ t \in Threads
  /\ r \in NativeResources
  /\ SessionBoundaryValid(t)
  /\ producer_endpoint_holder = t
  /\ command_state[r] \in {"Failed", "Cancelled"}
  /\ terminal_phase[r] = "BeforeTransfer"
  /\ command_owner[r] = "Session"
  /\ ~transfer_established[r]
  /\ command_state' = [command_state EXCEPT ![r] = "Absent"]
  /\ command_owner' = [command_owner EXCEPT ![r] = "None"]
  /\ terminal_phase' = [terminal_phase EXCEPT ![r] = "None"]
  /\ UNCHANGED << loopVars,
                  boundaryVars,
                  logicalVars,
                  producer_endpoint_holder,
                  consumer_endpoint_holder,
                  transfer_established,
                  command_notified,
                  snapshotVars,
                  nativeVars >>

RecoverChannelCommand(t, r) ==
  /\ t \in Threads
  /\ r \in NativeResources
  /\ DisplayBoundaryValid(t)
  /\ consumer_endpoint_holder = t
  /\ command_state[r] \in {"Failed", "Cancelled"}
  /\ terminal_phase[r] = "AfterTransfer"
  /\ command_owner[r] = "Channel"
  /\ transfer_established[r]
  /\ command_state' = [command_state EXCEPT ![r] = "Absent"]
  /\ command_owner' = [command_owner EXCEPT ![r] = "None"]
  /\ transfer_established' =
       [transfer_established EXCEPT ![r] = FALSE]
  /\ terminal_phase' = [terminal_phase EXCEPT ![r] = "None"]
  /\ UNCHANGED << loopVars,
                  boundaryVars,
                  logicalVars,
                  producer_endpoint_holder,
                  consumer_endpoint_holder,
                  command_notified,
                  snapshotVars,
                  nativeVars >>

RecoverDisplayCommand(t, r) ==
  /\ t \in Threads
  /\ r \in NativeResources
  /\ DisplayBoundaryValid(t)
  /\ consumer_endpoint_holder = t
  /\ command_state[r] \in {"Failed", "Cancelled"}
  /\ terminal_phase[r] = "AfterTransfer"
  /\ command_owner[r] = "Display"
  /\ transfer_established[r]
  /\ control_resource_lease_state[r] = "Absent"
  /\ command_state' = [command_state EXCEPT ![r] = "Absent"]
  /\ command_owner' = [command_owner EXCEPT ![r] = "None"]
  /\ transfer_established' =
       [transfer_established EXCEPT ![r] = FALSE]
  /\ terminal_phase' = [terminal_phase EXCEPT ![r] = "None"]
  /\ UNCHANGED << loopVars,
                  boundaryVars,
                  logicalVars,
                  producer_endpoint_holder,
                  consumer_endpoint_holder,
                  command_notified,
                  snapshotVars,
                  nativeVars >>

(***************************************************************************)
(* Committed rendering snapshots                                            *)
(***************************************************************************)

BuildSnapshot(t, g, s) ==
  /\ t \in Threads
  /\ g \in GuiObjects
  /\ s \in Snapshots
  /\ SessionBoundaryValid(t)
  /\ snapshot_state[s] = "Absent"
  /\ snapshot_state' = [snapshot_state EXCEPT ![s] = "Committed"]
  /\ last_logical_access_guarded' = SessionBoundaryValid(t)
  /\ UNCHANGED << loopVars,
                  boundaryVars,
                  logical_state,
                  last_command_stage_guarded,
                  commandVars,
                  renderer_snapshot,
                  renderer_reads_mutable_tree,
                  nativeVars >>

BeginRender(s) ==
  /\ s \in Snapshots
  /\ renderer_snapshot = NoSnapshot
  /\ snapshot_state[s] = "Committed"
  /\ snapshot_state' = [snapshot_state EXCEPT ![s] = "Consuming"]
  /\ renderer_snapshot' = s
  /\ renderer_reads_mutable_tree' = FALSE
  /\ UNCHANGED << loopVars,
                  boundaryVars,
                  logicalVars,
                  commandVars,
                  nativeVars >>

FinishRender(s) ==
  /\ s \in Snapshots
  /\ renderer_snapshot = s
  /\ snapshot_state[s] = "Consuming"
  /\ snapshot_state' = [snapshot_state EXCEPT ![s] = "Absent"]
  /\ renderer_snapshot' = NoSnapshot
  /\ renderer_reads_mutable_tree' = FALSE
  /\ UNCHANGED << loopVars,
                  boundaryVars,
                  logicalVars,
                  commandVars,
                  nativeVars >>

(***************************************************************************)
(* Next-state relation                                                       *)
(***************************************************************************)

Next ==
  \/ \E kind \in LoopKinds,
         opportunity \in OpportunityKinds \ {"None"} :
       SupplyProcessingOpportunity(kind, opportunity)
  \/ \E t \in Threads \cup {NoThread} : ChangeMainLoopOwner(t)
  \/ \E t \in Threads, b \in Boundaries : EnterSessionBoundary(t, b)
  \/ \E t \in Threads, b \in Boundaries :
       BeginSessionBoundaryRelease(t, b)
  \/ \E t \in Threads, b \in Boundaries :
       FinishSessionBoundaryRelease(t, b)
  \/ \E t \in Threads, b \in Boundaries : StartDisplayBoundary(t, b)
  \/ \E t \in Threads, b \in Boundaries : ActivateDisplayBoundary(t, b)
  \/ \E t \in Threads, b \in Boundaries :
       BeginDisplayBoundaryClose(t, b)
  \/ \E t \in Threads, b \in Boundaries :
       FinishDisplayBoundaryClose(t, b)
  \/ \E t \in Threads, g \in GuiObjects : LogicalStateAccess(t, g)
  \/ \E t \in Threads : AcquireProducerEndpoint(t)
  \/ \E t \in Threads : ReleaseProducerEndpoint(t)
  \/ \E t \in Threads, r \in NativeResources : StageControlCommand(t, r)
  \/ \E t \in Threads, r \in NativeResources : EstablishTransfer(t, r)
  \/ \E r \in NativeResources : NotifyConsumer(r)
  \/ \E r \in NativeResources : DropNotification(r)
  \/ \E t \in Threads : AcquireConsumerEndpoint(t)
  \/ \E t \in Threads : ReleaseConsumerEndpoint(t)
  \/ \E t \in Threads, r \in NativeResources :
       AcquireTransferredCommand(t, r)
  \/ \E t \in Threads, r \in NativeResources :
       AcquireControlResourceLease(t, r)
  \/ \E t \in Threads, r \in NativeResources :
       InvalidateResourceAdmission(t, r)
  \/ \E t \in Threads, r \in NativeResources :
       RestoreResourceAdmission(t, r)
  \/ \E t \in Threads, r \in NativeResources :
       MutateNativeResource(t, r)
  \/ \E t \in Threads, r \in NativeResources :
       BeginReturnControlResourceLease(t, r)
  \/ \E t \in Threads, r \in NativeResources :
       FinishReturnControlResourceLease(t, r)
  \/ \E t \in Threads, r \in NativeResources :
       ConsumeAcquiredCommand(t, r)
  \/ \E t \in Threads, r \in NativeResources :
       RecycleConsumedCommand(t, r)
  \/ \E t \in Threads, r \in NativeResources : FailBeforeTransfer(t, r)
  \/ \E t \in Threads, r \in NativeResources :
       FailTransferredCommand(t, r)
  \/ \E t \in Threads, r \in NativeResources : FailAcquiredCommand(t, r)
  \/ \E t \in Threads, r \in NativeResources :
       CancelBeforeTransfer(t, r)
  \/ \E t \in Threads, r \in NativeResources :
       CancelTransferredCommand(t, r)
  \/ \E t \in Threads, r \in NativeResources :
       CancelAcquiredCommand(t, r)
  \/ \E t \in Threads, r \in NativeResources :
       RecoverSessionCommand(t, r)
  \/ \E t \in Threads, r \in NativeResources :
       RecoverChannelCommand(t, r)
  \/ \E t \in Threads, r \in NativeResources :
       RecoverDisplayCommand(t, r)
  \/ \E t \in Threads, g \in GuiObjects, s \in Snapshots :
       BuildSnapshot(t, g, s)
  \/ \E s \in Snapshots : BeginRender(s)
  \/ \E s \in Snapshots : FinishRender(s)

Spec == Init /\ [][Next]_vars

(***************************************************************************)
(* Core EBRA invariants                                                       *)
(***************************************************************************)

Inv_TypeOK == TypeOK

Inv_BoundaryStateConsistent == BoundaryStateConsistent

Inv_DistinctExecutionBoundaries == DistinctExecutionBoundaries

Inv_LogicalAccessRequiresBoundary == last_logical_access_guarded

Inv_CommandStageRequiresSessionBoundary == last_command_stage_guarded

Inv_CommandStateConsistent ==
  \A r \in NativeResources : CommandStateConsistent(r)

Inv_ControlResourceLeaseStateConsistent ==
  \A r \in NativeResources : ControlResourceLeaseStateConsistent(r)

Inv_DisplayClosingOwnsNoAcquiredWork ==
  DisplayClosingOwnsNoAcquiredWork

Inv_ControlResourceLeaseAcquireRequiresDisplayBoundary ==
  last_control_resource_lease_acquire_guarded

Inv_TransferredCommandOwnedByChannel ==
  \A r \in NativeResources :
    command_state[r] = "Transferred"
      => /\ command_owner[r] = "Channel"
          /\ transfer_established[r]

Inv_AcquiredCommandOwnedByDisplay ==
  \A r \in NativeResources :
    command_state[r] = "Acquired"
      => /\ command_owner[r] = "Display"
          /\ transfer_established[r]

Inv_NotificationRequiresEstablishedTransfer ==
  \A r \in NativeResources :
    command_notified[r]
      => /\ command_state[r] = "Transferred"
          /\ command_owner[r] = "Channel"
          /\ transfer_established[r]

Inv_FailureResponsibilityFollowsTransfer ==
  \A r \in NativeResources :
    command_state[r] \in {"Failed", "Cancelled"}
      => IF terminal_phase[r] = "BeforeTransfer"
            THEN /\ command_owner[r] = "Session"
                 /\ ~transfer_established[r]
            ELSE /\ terminal_phase[r] = "AfterTransfer"
                 /\ command_owner[r] \in {"Channel", "Display"}
                 /\ transfer_established[r]

Inv_RenderConsumesCommittedSnapshot == RendererStateConsistent

Inv_BackendMutationRequiresBoundaryCommandAndLease ==
  /\ last_native_mutation_guarded
  /\ last_native_mutation_from_acquired
  /\ last_native_mutation_from_lease

Inv_LoopOwnershipIndependentSafety ==
  /\ main_loop_owner \in Threads \cup {NoThread}
  /\ CoreSafety

Safety ==
  /\ Inv_TypeOK
  /\ Inv_BoundaryStateConsistent
  /\ Inv_DistinctExecutionBoundaries
  /\ Inv_LogicalAccessRequiresBoundary
  /\ Inv_CommandStageRequiresSessionBoundary
  /\ Inv_CommandStateConsistent
  /\ Inv_ControlResourceLeaseStateConsistent
  /\ Inv_DisplayClosingOwnsNoAcquiredWork
  /\ Inv_ControlResourceLeaseAcquireRequiresDisplayBoundary
  /\ Inv_TransferredCommandOwnedByChannel
  /\ Inv_AcquiredCommandOwnedByDisplay
  /\ Inv_NotificationRequiresEstablishedTransfer
  /\ Inv_FailureResponsibilityFollowsTransfer
  /\ Inv_RenderConsumesCommittedSnapshot
  /\ Inv_BackendMutationRequiresBoundaryCommandAndLease
  /\ Inv_LoopOwnershipIndependentSafety

(*****************************************************************************)
(* Patent-drafting extraction notes                                          *)
(*****************************************************************************)

(* Essential elements represented by this model:                             *)
(* 1. Explicit and distinct session/display execution boundaries.            *)
(* 2. A serialized producer endpoint and a display-side consumer endpoint.    *)
(* 3. Command states Absent, Staged, Transferred, Acquired, Consumed,          *)
(*    Failed, and Cancelled.                                                   *)
(* 4. Transfer establishment is distinct from consumer notification.          *)
(* 5. Notification loss does not revoke an established transfer; polling may  *)
(*    still acquire a Transferred command.                                    *)
(* 6. Failure and cancellation responsibility depends on whether transfer was *)
(*    established and whether the display handler acquired the command.       *)
(* 7. Native mutation requires an active display boundary, an Acquired         *)
(*    command, and an acquired control-path Resource Lease held by that         *)
(*    display thread.                                                           *)
(* 8. Logical invalidation closes Resource Lease admission without revoking an  *)
(*    already acquired control-path lease; command completion waits for return. *)
(* 9. Session release and Display starting/active/closing/closed phases make    *)
(*    admission and shutdown responsibility explicit.                          *)
(* 10. Rendering consumes a committed snapshot, not the mutable GUI tree.      *)
(* 11. Main-loop ownership may change independently and is not a boundary      *)
(*     establishment or command-consumption guard.                             *)

====
