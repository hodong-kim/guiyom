----------------------- MODULE LCBS_thread_safe -----------------------
EXTENDS Naturals, Sequences, FiniteSets

(***************************************************************************)
(* FORMAL MODEL: THREAD-AFFINITY-FREE GUI API SAFETY INVARIANTS            *)
(*                                                                         *)
(* This model describes the LCBS invariant set for a GUI framework whose      *)
(* public GUI APIs may be invoked from arbitrary caller threads.             *)
(*                                                                         *)
(* The model captures sufficient concurrency conditions used by Guiyom:      *)
(*                                                                         *)
(*   I1. Logical State Isolation                                            *)
(*       Logical GUI state is mutated only while the caller owns the GUI     *)
(*       lock boundary.                                                     *)
(*                                                                         *)
(*   I2. Native Ownership                                                   *)
(*       Native/display state is mutated only by the backend execution flow. *)
(*       Caller threads create commands; they do not directly mutate native  *)
(*       display state.                                                     *)
(*                                                                         *)
(*   I3. Render Snapshot Isolation                                          *)
(*       The renderer consumes a committed render snapshot rather than       *)
(*       traversing the live widget tree while callers may mutate it.        *)
(*                                                                         *)
(*   I4. Safe Reclamation                                                   *)
(*       Resources that may still be referenced by renderer/backend paths    *)
(*       are not freed until a safe reclamation point.                       *)
(*                                                                         *)
(*   I5. Generational Handle Validation                                     *)
(*       Destruction advances the resource generation so stale handles fail  *)
(*       validation before any new execution-path reference can be acquired. *)
(*                                                                         *)
(* This is an abstract bounded model.  It is intended to validate the shape  *)
(* of the invariant set, not to claim universal mathematical proof of every  *)
(* possible GUI implementation.                                             *)
(***************************************************************************)

CONSTANTS
  BgThreads,
  Session,
  Renderer,
  Backend,
  NULL,
  MaxVersion,
  Resources

Threads == BgThreads \cup {Session, Renderer, Backend, NULL}

CommandKinds == {"REDRAW_REQ", "DESTROY_REQ", "NATIVE_REQ"}

VARIABLES
  lock_owner,

  logical_version,
  render_snapshot,
  physical_screen,

  control_queue,
  native_version,
  last_native_mutator,

  live_resources,
  deferred_resources,
  freed_resources,
  resource_generation,
  retired_generation,
  renderer_refs,
  backend_refs,

  renderer_busy,

  last_logical_mutation_locked

vars ==
  <<lock_owner,
    logical_version,
    render_snapshot,
    physical_screen,
    control_queue,
    native_version,
    last_native_mutator,
    live_resources,
    deferred_resources,
    freed_resources,
    resource_generation,
    retired_generation,
    renderer_refs,
    backend_refs,
    renderer_busy,
    last_logical_mutation_locked>>

----------------------------------------------------------------------------
\* Type correctness.

TypeOK ==
  /\ MaxVersion \in Nat
  /\ MaxVersion >= 1
  /\ lock_owner \in Threads
  /\ logical_version \in 1..MaxVersion
  /\ render_snapshot \in 0..MaxVersion
  /\ physical_screen \in 0..MaxVersion
  /\ control_queue \in Seq(CommandKinds)
  /\ native_version \in 0..MaxVersion
  /\ last_native_mutator \in Threads
  /\ live_resources \subseteq Resources
  /\ deferred_resources \subseteq Resources
  /\ freed_resources \subseteq Resources
  /\ resource_generation \in [Resources -> 0..MaxVersion]
  /\ retired_generation \in [Resources -> 0..MaxVersion]
  /\ renderer_refs \subseteq Resources
  /\ backend_refs \subseteq Resources
  /\ renderer_busy \in BOOLEAN
  /\ last_logical_mutation_locked \in BOOLEAN

----------------------------------------------------------------------------
\* Initialization.

Init ==
  /\ lock_owner = NULL

  /\ logical_version = 1
  /\ render_snapshot = 1
  /\ physical_screen = 1

  /\ control_queue = <<>>
  /\ native_version = 1
  /\ last_native_mutator = Backend

  /\ live_resources = Resources
  /\ deferred_resources = {}
  /\ freed_resources = {}
  /\ resource_generation = [r \in Resources |-> 1]
  /\ retired_generation = [r \in Resources |-> 0]
  /\ renderer_refs = {}
  /\ backend_refs = {}

  /\ renderer_busy = FALSE

  /\ last_logical_mutation_locked = TRUE

----------------------------------------------------------------------------
\* Generational handle validation.
\*
\* A handle is valid only while the resource is active and its generation
\* matches the resource-store generation.  Execution-path reference acquisition
\* is modeled as taking a snapshot of all currently acquirable live resources.
\* Deferred resources may still be referenced only if the reference was already
\* acquired before logical invalidation.

HandleValid(r, g) ==
  /\ r \in live_resources
  /\ g = resource_generation[r]

AcquirableResources ==
  {r \in live_resources : HandleValid(r, resource_generation[r])}

----------------------------------------------------------------------------
\* Background caller acquires the GUI lock boundary.
\*
\* This abstracts hierarchical lock-boundary acquisition.  The concrete
\* implementation may use subtree locks; this model uses a single abstract lock
\* owner to keep the state space small.

BgThread_Acquire(t) ==
  /\ t \in BgThreads
  /\ logical_version < MaxVersion
  /\ lock_owner = NULL
  /\ lock_owner' = t
  /\ UNCHANGED
       <<logical_version,
         render_snapshot,
         physical_screen,
         control_queue,
         native_version,
         last_native_mutator,
         live_resources,
         deferred_resources,
         freed_resources,
         resource_generation,
         retired_generation,
         renderer_refs,
         backend_refs,
         renderer_busy,
         last_logical_mutation_locked>>

----------------------------------------------------------------------------
\* Public GUI API logical mutation.
\*
\* The caller owns the GUI lock boundary, mutates logical state, and appends a
\* command request.  Native state is not changed here.

BgThread_CallAPI_And_Release(t) ==
  /\ t \in BgThreads
  /\ lock_owner = t
  /\ logical_version < MaxVersion
  /\ logical_version' = logical_version + 1
  /\ control_queue' = Append(control_queue, "REDRAW_REQ")
  /\ lock_owner' = NULL
  /\ last_logical_mutation_locked' = TRUE
  /\ UNCHANGED
       <<render_snapshot,
         physical_screen,
         native_version,
         last_native_mutator,
         live_resources,
         deferred_resources,
         freed_resources,
         resource_generation,
         retired_generation,
         renderer_refs,
         backend_refs,
         renderer_busy>>

----------------------------------------------------------------------------
\* Public GUI API logical destruction.
\*
\* Destruction is modeled as a logical mutation.  The selected resource moves
\* from the live set to the deferred set.  It is not freed immediately.
\* The resource generation advances at the same logical invalidation point,
\* so stale handles cannot acquire new renderer/backend references.

BgThread_Destroy_And_Release(t) ==
  /\ t \in BgThreads
  /\ lock_owner = t
  /\ logical_version < MaxVersion
  /\ live_resources /= {}
  /\ \E r \in live_resources :
       /\ live_resources' = live_resources \ {r}
       /\ deferred_resources' = deferred_resources \cup {r}
       /\ control_queue' = Append(control_queue, "DESTROY_REQ")
       /\ retired_generation' =
            [retired_generation EXCEPT ![r] = resource_generation[r]]
       /\ resource_generation' =
            [resource_generation EXCEPT
               ![r] =
                 IF resource_generation[r] < MaxVersion
                 THEN resource_generation[r] + 1
                 ELSE 0]
  /\ logical_version' = logical_version + 1
  /\ lock_owner' = NULL
  /\ last_logical_mutation_locked' = TRUE
  /\ UNCHANGED
       <<render_snapshot,
         physical_screen,
         native_version,
         last_native_mutator,
         freed_resources,
         renderer_refs,
         backend_refs,
         renderer_busy>>

----------------------------------------------------------------------------
\* Session creates a render snapshot and drains abstract control requests.
\*
\* This abstracts locked traversal of the live logical tree and ownership
\* transfer of the resulting render batch.  After this step, rendering uses the
\* committed render_snapshot rather than the live widget state.

Session_MakeRenderSnapshot ==
  /\ lock_owner = NULL
  /\ control_queue /= <<>>
  /\ render_snapshot' = logical_version
  /\ control_queue' = <<>>
  /\ UNCHANGED
       <<lock_owner,
         logical_version,
         physical_screen,
         native_version,
         last_native_mutator,
         live_resources,
         deferred_resources,
         freed_resources,
         resource_generation,
         retired_generation,
         renderer_refs,
         backend_refs,
         renderer_busy,
         last_logical_mutation_locked>>

----------------------------------------------------------------------------
\* Backend executes native/display work.
\*
\* This is the only action that mutates native_version.  It represents native
\* ownership of display resources by the backend execution flow.
\* Backend references are acquired only after generational validation succeeds.

Backend_ExecuteNative ==
  /\ native_version < logical_version
  /\ native_version' = logical_version
  /\ last_native_mutator' = Backend
  /\ backend_refs' = AcquirableResources
  /\ UNCHANGED
       <<lock_owner,
         logical_version,
         render_snapshot,
         physical_screen,
         control_queue,
         live_resources,
         deferred_resources,
         freed_resources,
         renderer_refs,
         resource_generation,
         retired_generation,
         renderer_busy,
         last_logical_mutation_locked>>

Backend_ReleaseRefs ==
  /\ backend_refs /= {}
  /\ backend_refs' = {}
  /\ UNCHANGED
       <<lock_owner,
         logical_version,
         render_snapshot,
         physical_screen,
         control_queue,
         native_version,
         last_native_mutator,
         live_resources,
         deferred_resources,
         freed_resources,
         resource_generation,
         retired_generation,
         renderer_refs,
         renderer_busy,
         last_logical_mutation_locked>>

----------------------------------------------------------------------------
\* Renderer begins a frame from the committed snapshot.
\*
\* This action captures the set of resources that may be referenced by the
\* renderer while it is drawing the current snapshot.  A busy renderer cannot
\* acquire a second frame until it draws or completes the current one.
\* Renderer references are acquired only after generational validation succeeds.

Renderer_BeginFrame ==
  /\ ~renderer_busy
  /\ render_snapshot > physical_screen
  /\ renderer_refs' = AcquirableResources
  /\ renderer_busy' = TRUE
  /\ UNCHANGED
       <<lock_owner,
         logical_version,
         render_snapshot,
         physical_screen,
         control_queue,
         native_version,
         last_native_mutator,
         live_resources,
         deferred_resources,
         freed_resources,
         resource_generation,
         retired_generation,
         backend_refs,
         last_logical_mutation_locked>>

----------------------------------------------------------------------------
\* Renderer draws from the committed snapshot.
\*
\* Drawing completes the frame and releases snapshot resource references.
\* There is no independent renderer release action that can livelock by
\* repeatedly acquiring and dropping references without drawing.

Renderer_DrawFrame ==
  /\ renderer_busy
  /\ render_snapshot > physical_screen
  /\ physical_screen' = render_snapshot
  /\ renderer_refs' = {}
  /\ renderer_busy' = FALSE
  /\ UNCHANGED
       <<lock_owner,
         logical_version,
         render_snapshot,
         control_queue,
         native_version,
         last_native_mutator,
         live_resources,
         deferred_resources,
         freed_resources,
         resource_generation,
         retired_generation,
         backend_refs,
         last_logical_mutation_locked>>

----------------------------------------------------------------------------
\* Safe reclamation.
\*
\* Deferred resources may be freed only after no renderer/backend path holds a
\* reference to them.

Session_ReclaimSafeResources ==
  /\ deferred_resources /= {}
  /\ deferred_resources \cap renderer_refs = {}
  /\ deferred_resources \cap backend_refs = {}
  /\ freed_resources' = freed_resources \cup deferred_resources
  /\ deferred_resources' = {}
  /\ UNCHANGED
       <<lock_owner,
         logical_version,
         render_snapshot,
         physical_screen,
         control_queue,
         native_version,
         last_native_mutator,
         live_resources,
         renderer_refs,
         backend_refs,
         resource_generation,
         retired_generation,
         renderer_busy,
         last_logical_mutation_locked>>

----------------------------------------------------------------------------
\* Stable terminal state for bounded model checking.

Is_Stable ==
  /\ logical_version = MaxVersion
  /\ render_snapshot = logical_version
  /\ physical_screen = logical_version
  /\ native_version = logical_version
  /\ control_queue = <<>>
  /\ lock_owner = NULL
  /\ renderer_refs = {}
  /\ backend_refs = {}
  /\ ~renderer_busy
  /\ deferred_resources = {}

System_Stable ==
  /\ Is_Stable
  /\ UNCHANGED vars

----------------------------------------------------------------------------
\* Action groups.

BgAcquire ==
  \E t \in BgThreads : BgThread_Acquire(t)

BgMutate ==
  \E t \in BgThreads : BgThread_CallAPI_And_Release(t)

BgDestroy ==
  \E t \in BgThreads : BgThread_Destroy_And_Release(t)

SessionSnapshot ==
  Session_MakeRenderSnapshot

SessionReclaim ==
  Session_ReclaimSafeResources

BackendExecute ==
  Backend_ExecuteNative

BackendRelease ==
  Backend_ReleaseRefs

RendererBegin ==
  Renderer_BeginFrame

RendererDraw ==
  Renderer_DrawFrame

Next ==
  \/ BgAcquire
  \/ BgMutate
  \/ BgDestroy
  \/ SessionSnapshot
  \/ SessionReclaim
  \/ BackendExecute
  \/ BackendRelease
  \/ RendererBegin
  \/ RendererDraw
  \/ System_Stable

----------------------------------------------------------------------------
\* Specification.
\*
\* Fairness is applied to individual progress-critical actions.  In particular,
\* RendererDraw has its own fairness condition so the model cannot satisfy
\* renderer fairness by repeatedly acquiring and releasing frame references
\* without drawing.
\*
\* The model remains intentionally finite: background work stops at MaxVersion.

Spec ==
  /\ Init
  /\ [][Next]_vars
  /\ WF_vars(BgAcquire)
  /\ WF_vars(BgMutate)
  /\ WF_vars(SessionSnapshot)
  /\ WF_vars(SessionReclaim)
  /\ WF_vars(BackendExecute)
  /\ WF_vars(BackendRelease)
  /\ WF_vars(RendererBegin)
  /\ WF_vars(RendererDraw)

----------------------------------------------------------------------------
\* Safety invariants.

\* Logical mutation actions record that the GUI lock boundary was held.
LogicalMutationLocked ==
  last_logical_mutation_locked

\* The physical screen reflects only a committed render snapshot, and a
\* committed render snapshot never exceeds the latest logical state.
NoTornRead ==
  /\ physical_screen <= render_snapshot
  /\ render_snapshot <= logical_version

\* Native/display state is mutated only by the backend execution flow.
NativeOnlyBackend ==
  last_native_mutator = Backend

\* No resource may belong to more than one lifecycle set.
ResourceSetsDisjoint ==
  /\ live_resources \cap deferred_resources = {}
  /\ live_resources \cap freed_resources = {}
  /\ deferred_resources \cap freed_resources = {}

\* Destroyed or deferred resources have had their generation advanced.  The
\* retired generation represents the generation held by stale logical handles.
DestroyedGenerationsInvalidated ==
  \A r \in deferred_resources \cup freed_resources :
    resource_generation[r] /= retired_generation[r]

\* Execution-path references may point to active resources or to deferred
\* resources whose references were acquired before logical invalidation.  They
\* must never point to already freed resources; NoUAF below enforces that
\* stronger condition.
RefsOnlyActiveOrDeferred ==
  /\ renderer_refs \subseteq live_resources \cup deferred_resources
  /\ backend_refs \subseteq live_resources \cup deferred_resources

\* No freed resource may still be referenced by renderer or backend.
NoUAF ==
  /\ renderer_refs \cap freed_resources = {}
  /\ backend_refs \cap freed_resources = {}
  /\ live_resources \cap freed_resources = {}
  /\ deferred_resources \cap freed_resources = {}

----------------------------------------------------------------------------
\* Bounded liveness.
\*
\* With MaxVersion limiting background mutation and weakly fair session,
\* backend, and renderer progress, the system eventually reaches a fully
\* rendered, native-synchronized, and safely reclaimed state.

Liveness ==
  <>Is_Stable

=============================================================================
