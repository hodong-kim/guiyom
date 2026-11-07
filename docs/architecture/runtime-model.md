# Runtime, Provider, and Execution Model

Status: normative backend-neutral Runtime, Provider, Session-lease, and execution
contract.

## 1. Scope

Guiyom does not use an execution loop as the owner of GUI safety.  A loop supplies
processing opportunities; ownership, lifecycle, synchronization, and
cross-boundary validity remain explicit regardless of who drives that loop.

`Guiyom.Runtime.Context` owns acquired references to host-selected backend
services used by one or more Sessions.  Runtime reference ownership is distinct
from Provider object storage, Session ownership, and execution-loop ownership.

Provider roles are the current replaceable implementation boundaries.  They
preserve library embedding and future backend-plugin readiness without defining a
loader, registry, discovery protocol, unload procedure, or plugin ABI.

## 2. Ownership

A host or independently owned plugin normally owns each Runtime context and each
concrete Provider Owner.  The compatibility no-argument Session API uses the same
ownership model through one target-selected default owner embedded in that
Session. On Unix desktop targets, that selected body captures the native desktop
endpoint for the owner generation: Wayland wins when `WAYLAND_DISPLAY` is
non-empty, including Wayland sessions that also publish XWayland `DISPLAY`; XCB
is selected otherwise.  The compatibility owner contains one selected Display
Provider Owner, one concrete Rendering Profile Owner, and one Runtime; it is not
process-global state and is destroyed only after the Session releases its Runtime
lease.

```text
explicit host or plugin
|- Provider Owner
|  `- Provider object storage
`- Runtime Context
   |- acquired Display Provider reference
   |- exact Rendering Profile component-Provider lease
   |- lifecycle state, generation, and bounded cleanup diagnostics
   `- active Session leases

compatibility Session
`- `Guiyom.Default_Runtime` target/environment-selected owner
   |- Display Provider Owner
   |  `- Provider object storage
   |- Rendering Profile Owner
   |  |- Profile object storage
   |  `- concrete Graphics / Font / Text Layout Provider Owners
   `- Runtime Context
      `- one Session lease owned by that Session
```

A Runtime owns usage references, not Provider object storage.  A Session owns
per-session queues, Display instances, renderer workers, resource pools, and the
Widget tree.  An explicit-Runtime Session does not initialize or finalize
Provider-scoped state.  The compatibility Session owns its private
`Guiyom.Default_Runtime` composition, including the selected Display Provider
Owner and default Rendering Profile Owner, while Provider acquisition, Display
creation, and release still use the normal Runtime and Factory contracts.  The
facade specification is backend-neutral; target selection exists only in its
selected package body. The Unix body stores its Wayland/XCB choice in the owner
and never reselects during that generation. A selected native backend failure is
reported directly rather than silently falling back to another protocol.

Multiple Runtime contexts, Provider objects, and Sessions may coexist.  Provider
selection, compatibility, lifecycle, and reference accounting are never hidden
process-global authority.  The sole mutable global-state exception remains the
narrow shared font-resource state defined in `architecture-principles.md`; it
does not include a Provider object, Rendering Profile, Provider lifecycle count,
current Runtime, or backend selection.

Provider object storage and Display-instance lifetime follow
`display-provider-ownership.md`.  Runtime finalization releases usage references
but does not destroy Provider object storage.  Session finalization does not imply
Runtime finalization, and the last Runtime usage release does not imply Provider
Owner destruction.

### Passive native control storage

Runtime lifecycle, raster-budget state, Diagnostics state/test state, Display
terminal failure, and Wayland host receipt/teardown diagnostics each use a
private exact-typed protected-storage owner. Default holders are null and acquire
no heap/native storage. The internal Protected_Storage generic is restricted to
these seven reviewed protected actuals with passive default state, not arbitrary
mixed aggregates. It is SAL semantic support, not supported SDK API. Ada owns
typed storage and passive finalization; C remains the existing native boundary
and test instrumentation, not a second ownership mechanism.

**First storage acquisition is owner-exclusive, including exclusion of queries.**
Complete this construction phase before publishing the owner to other execution
authorities. This deliberately changes the development-time first-use concurrency
contract; no required concurrent-first-initialize consumer was found in the
reviewed call sites. Once acquired, pointers remain stable through logical
shutdown/reuse until quiescent storage destruction. Post-setup protected
synchronization is unchanged. No lazy first-use allocation, atomic bootstrap,
global authority, extra lock, registry, task or event loop is introduced.

Each control costs one bounded setup allocation and none per logical operation.
Transactions release only newly acquired controls, in reverse order, preserving
previously prepared diagnostic/test state. Runtime validates arguments before
preparing lifecycle and budget, then admits initialization; budget epoch
activation remains at its existing logical point. Session prepares diagnostics
and starts the epoch before setting its initialization-active flag. Factories
prepare the already-owned unpublished Display root before provider/config/host-pin
publication; failure frees that local root and cancels the creation reservation.

Default Runtime getters and argument/state/lease rejection paths do not allocate.
Default budget snapshots and canonical idle cancellation/abandonment also do not
allocate: cancellation preserves the event, abandonment clears it, and corrupt
waiters remain errors. Diagnostic capture defaults empty; real mutations require
preparation/start_epoch, while an OK maintenance status remains a no-op.
Supported Runtime/Session declarations state first-acquisition exclusivity.

Passive finalization only frees exact protected storage after caller-established
quiescence. It does not release Providers, cancel work, retry logical teardown or
make active Runtime/Session destruction safe. Default_Runtime may retain an
allocated implementation after failed setup; callers explicitly finalize it
rather than assuming every failure returns an empty owner.

Existing mixed Session/Display roots still contain inline native controls.
Arbitrary failure during their pre-ownership default construction is not proven
failure-atomic by this change. Selected-toolchain outer allocator experiments
could leak root storage or finalize never-initialized later fields and were
rejected. Exact protected acquisition after durable root ownership is deliberately
narrower than those aggregate experiments.

DCTR publication/recovery, LCBS (Logical-State Cached-Boundary Synchronization), EBRA admission,
borrowed-host Turn/receipt lifetime and explicit logical teardown retain their
existing authorities. The private primitive adds storage ownership, not policy.

## 3. Provider roles and Rendering Profile

### 3.1 Display Provider

The Display Provider creates Display-system instances and output targets through
a backend-neutral factory contract.

### 3.2 Graphics Provider

The Graphics Provider supplies graphics resources and a backend-neutral Renderer
Factory.  A Provider that advertises image capability also exposes
`Guiyom.Image_Resource_Factory` through the same exact Provider object and
publishes a non-null image Resource Family Identity.  Core Renderer, Session,
Widget, and Display Resource Pool code retain only backend-neutral references.

### 3.3 Font Provider

The Font Provider publishes font-resource identity and owns the acquired
lifetime that keeps concrete font discovery/fallback resources available to Text
Layout.  It does not expose raw font handles, raw measurement/metrics
operations, or inert capability flags.  Shaping, layout geometry, and their measurements
belong to the Text Layout Provider.

### 3.4 Text Layout Provider

The Text Layout Provider supplies shaping, line breaking, paragraph layout,
cursor geometry, hit testing, and a backend-neutral Text Layout Factory.
Widget packages do not depend on its concrete layout type.

One implementation may satisfy more than one Provider role, but the contracts
remain separate so ownership and compatibility do not become implicit.

### 3.5 Rendering Profile

A Rendering Profile is a validated combination of Graphics, Font, and Text Layout
Providers.  Callers select a profile rather than assemble unrestricted
combinations.

Each Runtime acquisition captures the exact three Provider objects in a limited
Profile lease before Provider lifecycle acquisition begins. Stable Provider
identity establishes compatibility but never substitutes for exact object
identity. Changing what a Profile getter would return later does not retarget an
existing Runtime lease, release operation, Renderer Factory, Text Layout
Factory, or Image Resource Factory.

Compatibility is validated against that captured Provider set before Display or
Profile component acquisition and before publication of a Ready Runtime.  The
render, layout, event, and Display hot paths do not repeat profile discovery or
profile-wide compatibility checks; Session factory selection uses the exact
Provider references published by the Runtime generation.

The following identities are fixed-size backend-neutral values:

- Provider Identity;
- Profile Identity; and
- Resource Family Identity.

They are not native handles, access values, package addresses, vendor records, or
implementation names.  Null identity is reserved for invalid or uninitialized
state.

Renderer-visible resources carry the Provider and Resource Family identity needed
by `render-resource-ownership.md`.  A renderer accepts only resources from its
exact Graphics Provider identity and supported resource families.  Profile
compatibility rejects an image-capable Graphics Provider that does not expose a
same-provider Image Resource Factory, so incompatible combinations fail during
Runtime initialization rather than appearing as a late render-path surprise.

Session resolves Renderer, Text Layout, and optional image-resource
factories only from the exact Provider references captured by its Runtime
generation.  The image factory is then bound to Window/Widget trees and overlay
subtrees; Widget code does not rediscover the Profile or concrete backend.

## 4. Runtime lifecycle

The Runtime lifecycle is:

```text
Uninitialized
    | initialize
    v
Ready
    | shutdown
    v
Closing
    | finalize
    v
Uninitialized
```

Initialization performs the following ownership transition:

```text
capture and validate exact Rendering Profile Provider set
  -> acquire Display Provider
  -> acquire the prepared Profile component-Provider lease
  -> publish that exact Provider set in a new Runtime generation as Ready
```

The Rendering Profile acquires its component Providers in Graphics, Font, Text
Layout order. Any failure releases only successfully acquired components in
reverse acquisition order. If every rollback release succeeds, the Runtime
returns to reusable `Uninitialized`. If a rollback release fails, the primary
operation failure remains primary, failed ownership is retained, remaining known
cleanup still runs, bounded secondary diagnostics are captured, and the Runtime
remains `Uninitialized` but terminally quarantined. A quarantined Runtime rejects
generic reinitialization because retry semantics are not implicit.

The lifecycle rules are:

- `initialize` is accepted only in `Uninitialized`;
- `Ready` is published only after every required acquisition succeeds;
- new Session leases are issued only while `Ready`;
- `shutdown` changes `Ready` to `Closing` and blocks new leases;
- `shutdown` does not forcibly stop Sessions or wait without bound;
- `finalize` rejects active Session leases;
- successful finalization releases acquired references in reverse order;
- a failed Profile or Display release does not publish completed
  `Uninitialized`; the Runtime remains `Closing`, retains failed ownership,
  captures bounded cleanup diagnostics, and enters terminal quarantine;
- generic finalize/reinitialize retry is rejected after terminal quarantine so
  an already successful component release cannot be repeated implicitly; and
- finalization of the last Session does not automatically shut down the Runtime.

Successful reinitialization creates a new Runtime generation.

A Provider acquire or release may call an unavoidable vendor process-global
facility.  Guiyom does not mirror that facility with hidden package state.  Any
Guiyom-side shared coordination requires an explicit owner, except for the narrow
font-cache exception.

## 5. Session leases

Every initialized Session owns one active lease issued by its Runtime.  A lease
records its owner Runtime, Runtime generation, and active state.

Lease release validates all of the following before changing the active count:

- the lease is active;
- the target is the lease owner;
- the generation matches the current Runtime generation; and
- the lease has not already been released.

Duplicate, wrong-owner, and stale-generation release does not alter current
accounting.  A Runtime in `Closing` rejects new leases, and Runtime finalization
rejects any remaining active lease.

## 6. Session lifecycle and Display recovery

Session initialization follows this order:

```text
explicit Runtime:
  acquire Runtime lease
compatibility no-argument API:
  create target/environment-selected Provider Owner and Runtime
  -> acquire that Runtime lease
both paths:
  -> initialize Session queues and channels
  -> resolve Renderer Factory
  -> create and start the Display instance through the Runtime-selected Factory
  -> start renderer workers
  -> publish Running
```

Failure releases only initialized components in reverse order; successful
rollback releases the Runtime lease exactly once. Known-retained Display release
keeps the same Session Closing for explicit teardown continuation; Unknown keeps
dependent ownership quarantined rather than claiming successful rollback.
Compatibility-path rollback additionally finalizes its private Runtime and
destroys its Provider Owner only after the lease and Display instance are released.

Once the Display instance and channels have been adopted by Session, a startup
failure remains the original exception occurrence across Factory release's
known-retained or quarantined Unknown outcome. Secondary cleanup diagnostics use
fixed-size phase/category text, never arbitrary exception-message formatting;
diagnostic failure cannot replace the primary occurrence or decide ownership.
Both initialization overloads use the same bounded diagnostic tail for rollback
failure. This is not a universal allocator-failure guarantee: unbound local
channel deallocation and failure of the containment transition itself retain
their existing behavior and are outside this bounded preservation claim.

Session finalization follows this dependency order:

```text
close Window and Z-order admission
  -> wait for active reconnect or restoration transition
  -> drain bounded Window cleanup, reclaim, and terminal-destroy authority
  -> close control-command ingress
  -> stop and join renderer and recovery execution
  -> stage final diagnostics and release Display-owned resources
  -> finalize channels, flush Widget GC, and require maintenance quiescence
  -> clear typography bindings and release the Runtime lease
```

Control Channel and Event Queue cleanup return their known native release
failures to Session's existing finalization result and bounded diagnostics.
Completing the remaining known cleanup does not turn that result into success.
A retired or quarantined wakeup handle is not closed again to retry an error.

`Session.get_lifecycle_state` observes the existing owner state as one scalar
under the existing lifecycle lock; it does not advance cleanup or alter the
lifecycle failure status. The query performs bounded scalar work with no
allocation, traversal, polling loop or retained history. The owner serializes
the query with all lifecycle operations and Context storage release. It may query a fully constructed Context
before its first initialization, or after a lifecycle call has returned or
raised, never during that call or after storage release. `Session_Closed` includes
never-initialized and completely rolled-back Contexts, and can accompany an
operation that reported an error after completing known cleanup.
`Session_Closing` is not blanket retry permission: existing readiness conditions
still govern continuation. Fatal or Unknown ownership remains
`Session_Quarantined`, without cleanup retry authority. The observation does not
replace Port, callback, native Host, or dynamic-library lifetime receipts, and
neither the snapshot nor `is_closed` grants operation or storage-release authority.

A `Session_Closed` Session rejects `finalize`; completed teardown is not a
successful no-op finalization state.  A `Session_Closing` Session may accept a
later `finalize` call only to resume a previously interrupted retryable
teardown.  That continuation is a lifecycle recovery transition, not
idempotent finalization.

Display preparation is delegated once to the validated Runtime-selected Factory.
Session does not precede it with an independent shutdown attempt. The Factory
returns the explicit prepared, known-retained retryable, or unknown outcome and
final live diagnostics; only prepared instances proceed to storage consumption.
Unknown preparation retains the dependent ownership in quarantine, not a second
shutdown or premature Runtime lease release. See `display-provider-ownership.md`.

Before Display teardown, finalization satisfies the Window admission, retirement,
terminal-destroy, maintenance, and reclamation contract in
`../widget-lifecycle.md`.  Control ingress remains available until terminal native
destroy authority has drained.

Display recovery is transactional.  Recovery becomes active, and a sticky
terminal-failure generation is acknowledged, only after the recovery task is
allocated, activated, and confirmed started.  Failed startup remains retryable;
a null or terminated task is not a live recovery owner.

Recovery ownership continues through Display reconnection, renderer restart,
recovery-snapshot construction, and the first publication result.  Before
replacement Display and renderer startup completes, a transient failure retains
reconnect ownership and retries the complete reconnect.  After startup succeeds,
a snapshot construction or publication failure transfers only bounded restoration
retry ownership while Display and command-channel lifetime remain valid.  Session
retains only bounded latest teardown diagnostics and generation state, not native
handles or unbounded history. Only an explicit native external failure
(`Guiyom.Display.External_Failure`), allocation/resource exhaustion
(`Storage_Error`), or a known retained and retryable Display release outcome
can retain that periodic retry authority. A failed backend startup must not
turn an internal contract exception into external unavailability; other
exceptions cancel recovery and escape the host-owned event opportunity.
Its already-dequeued event receipt is settled on this failure path.
An unknown native release outcome is quarantined, not retried as if known.

After a failed reconnect, a Running Session may have no Display instance.
Previously admitted Window/Widget ownership, logical mutation, measurement,
and retirement remain available independently of the native executor.
New Window construction still requires Display-owned capability validation
and generation-bearing resource allocation, as specified by the
[Window creation contract](window-size-control.md#creation-role-and-decoration).
Session does not synthesize capabilities, native handles, or a speculative
off-Display Window publication path.

Ordinary saturation and capacity-resume snapshot construction follow the same
bounded restoration ownership: resource exhaustion before publication retains
the Session obligation and arms the existing one-second recovery task without
reconnecting a healthy Display. Publication backpressure still transfers retry
to the exact Command Channel capacity-return edge. A successful snapshot ends
restoration; a new terminal Display failure takes priority and requires a full
reconnect. Retry captures current live Window state, never a retained partial
snapshot. If the recovery task cannot start, the obligation remains unscheduled,
recovery is not advertised as active, and the original construction exception
escapes. A live owner permits asynchronous resource failure to be diagnosed
without failing the host event source; internal snapshot contract violations
escape rather than enter periodic retry.

Finalization blocks new recovery, waits for an active reconnect or restoration
transition, and cancels remaining retry ownership before releasing dependent
storage. The lock order is `display_recovery_mutex` before
`window_finalize_mutex` and Window Registry admission for initial native
capability observation, or before `z_mutex` in snapshot construction and
`control_mutex` during publication. No path acquires the recovery mutex
while holding any of those subordinate mutexes. The Window creation contract
above owns the final Display-dependent admission and publication rules.

### Terminal native admission without replacement

A Retire_Only Factory uses the existing Session and Window Registry owners, not
a second registry or recovery task. Terminal observation closes control/render
effect admission before publishing Registry Native_Stopping. New construction,
normal Window calls and native/visual dispatch are rejected; issued call leases
and logical Window destruction retain their existing settlement obligations.
A rejected render batch remains with its caller and is not swapped or reported
submitted. Control ingress closure and render handoff use RenderMutex then C;
the handoff releases C before existing batch work, and any later DR lookup occurs
only after releasing RenderMutex. DR may acquire RenderMutex then C during stop;
no C-to-RenderMutex or RenderMutex-to-DR nested edge is permitted.
Old write-buffer commands/resources are detached into one caller-owned temporary
Batch while serialized; their release callbacks run once only after RenderMutex,
C and any later DR lookup have been released. No persistent retirement buffer or
provider no-reentry restriction is introduced. A cleanup exception after accepted
handoff cannot roll back or resubmit that job; ownership already transferred from
the by-reference job batch. Exceptional scalar out-parameter copyback is not a
commit receipt. Earlier handoff failures preserve current-job rollback and drain
the detached old batch off-lock with primary/secondary failure precedence.
This guarantee is specific to producer submission; existing renderer stop/join
cleanup remains under its lifecycle owner and is not a general promise that all
provider callbacks may reenter Session shutdown.

Native_Stopped is published only after the complete validated preparation,
storage-consumption and Display-channel-release transaction succeeds. A missing
Display pointer is not that proof. Known-retained outcomes preserve the current
phase and dependencies for another existing-owner opportunity; Unknown enters
the existing quarantine state and never authorizes local native-destroy
completion. The immutable Factory policy prevents create/start/restore on every
terminal recovery path, including after instance storage has been consumed.

After Native_Stopped, existing pending terminal-destroy work can complete its
exact origin generation, handle, revision and schedule locally, without allocating
or publishing a new native Destroy command. Earlier reservations and active
calls still finish through their original authority; no bulk queue clearing or
fabricated native acknowledgment is allowed. Window.destroy remains lawful.
A finalize preflight blocked by live Windows or active calls cannot reopen
terminal admission. Finalization from Native_Stopping completes native release
before logical Registry quiescence, so pending Destroy authority does not wait
on its own later teardown phase.

These are owner-state rules, not proof that a particular borrowed backend has
quiesced. Such a backend must retain callback, buffer, command and resource
obligations until actually settled. A stalled host may leave known-retained
ownership pending indefinitely; no timeout implies safe release or reconnect.

The last Session release does not shut down the Runtime automatically.

### Durable deferred Resource transfer and revision scope

Resource_Pool moves an exact Window_Resource under its existing pool mutex:
append the pointer and publish destination count before clearing the source
slot. The single Display executor owns deferred-array mutation. A full
destination leaves the exact source in the pool; no temporary stack list
becomes the only lifetime owner. Fixed-pool reaping transfers only what fits.
Pressure notification occurs after unlock, after every selected owner is durable.
The existing circuit-breaker state and sticky cause 2 precede fallible
sever/log/event notification; failure cannot orphan later batch entries.

Physical Resource replacement is distinct from logical terminal retirement.
The ordinary Display confirmation preserves same-generation observation and
revision history. Full active physical replacement refuses before revision,
generation or owner mutation and retains exact ownership for explicit retry
after real capacity progress. It must not silently turn storage pressure into
logical Window destruction. Actual inert Destroy_Window commands supply exact
terminal authority to the internal pool helper. After generation/revision checks,
they close the exact generation even if capacity leaves its inactive owner in
the pool. A later reap following real capacity progress can transfer it without
relying on a duplicate command. No forced purge or busy-spin is permission.

A retirement revision belongs to its generated handle lifetime. New-generation
allocation and snapshot activation reset old lifecycle revision, but
same-generation physical reconstruction preserves it. Exact stale physical or
terminal receipts cannot raise another active generation's watermark. Terminal
generation tombstones, including exhausted Last, continue to reject stale
snapshots and never wrap. A terminal command also closes an exact physical gap
where the Resource pointer is temporarily null.


### Exact native creation disposition and reconciliation

Native creation is a generic Display contract, not an IME or toolkit-specific
operation. The existing sole native executor admits one attempt for one physical
Resource. `ensure_window_created` issues an exact source-generation/full-handle/
monotonic-serial token and calls the backend primitive only from Not_Attempted.
Repeated commands or snapshots observe Pending, Completed, Refused_Stale or
Refused_Unsupported; reentry into Executing is an internal violation. Serial exhaustion
fails before native effects; pointer presence, Renderer allocation, configuration,
map state or a successful command return alone cannot imply completion.

Only that executor may complete an admitted attempt, synchronously or at a later
existing processing opportunity. Completion checks the source, current logical
generation, exact physical Resource and attempt serial. An exact duplicate is
idempotent; stale/retired/replaced attempts are rejected without consuming successor
state, event slots or reconciliation debt. Foreign-thread callbacks are not
admitted. Terminal retirement rejects late work; a same-handle physical replacement
gets a fresh serial, including when the old storage remains held by a lease.
Only proven native retirement may invalidate an incarnation: clearing a pointer
is not such proof. No automatic retry resets Pending or a final refusal.

Completed means native construction was committed, not that content is configured,
mapped, visible or presented. Completion commits the existing durable realization
slot; Pending completion additionally records Resource-local reconciliation debt
before requesting a signal-only Session opportunity. A bounded Context hint merely
points to that authoritative debt. Session transfers it into its existing pending
snapshot owner before fallible snapshot capture/publication, without carrying a
Resource borrow beyond the pool-locked transfer; it adds no queue, task, registry or persistent desired-state graph. The
snapshot uses current logical intent, including latest Hide and required hidden
parents. Publication refusal waits for the existing actual consumer capacity-return
edge; capture allocation failure uses the existing bounded Display recovery owner,
not repeated immediate FIFO opportunities. Terminalization follows existing source
retirement and teardown ownership rather than resurrecting the old attempt.

A native `Window_Realized` observation carries exact source/handle/attempt provenance.
Session admits the current Completed incarnation even if its event sequence predates
a newer recovery snapshot watermark. It captures logical Window identity under
the Display recovery/pool authority, drops those locks, then acquires the existing
Registry Window_Call_Lease for logical routing. This exception does not admit synthetic observations, zero native authority,
old source generations or old serials. Synthetic events retain ordinary causality
rules. Ordinary Show/size/position/focus/restack and native presentation admission require
explicit completion; refused or Pending work must not acknowledge revisions. Hide depends on
its own completed target, independently of an unavailable transient parent. Exact
immediate-parent readiness and required-ancestor construction are specified in
[Window size/control](window-size-control.md#transient-relationship-and-native-lifetime).

True queue capacity refusal retains the realization slot under existing capacity
progress. A hard enqueue/wakeup failure instead propagates a classified failure
without erasing the committed native fact or durable slot/debt. Invalid lifecycle,
argument or internal queue statuses remain internal failures. Wayland's existing
command owner records explicit External_Failure as external EIO, Storage_Error as
OUT_OF_MEMORY, and other exceptions as INTERNAL_ERROR before best-effort diagnostic
formatting. Its postcompletion exception path retains native/Surface/Renderer owners
for ordinary terminal teardown; precompletion failure still rolls back acquired
components. This is not permission to retry construction or convert a delivery
failure into success. Other backend-specific fault coverage must be reported
separately from common contract tests.

The contract and state machine are Ada-owned; C remains the narrow native ABI and
protocol helper boundary. Borrowed Wayland Window creation/presentation requires
the exact private fixed-content preparation described below; ordinary unprepared
creation remains closed. No new public external-presentation API,
arbitrary parent/surface adoption or platform fallback follows from this contract.

### Private borrowed Wayland no-Window binding

The private `Guiyom.Display.Wayland.Host_Binding` is a bounded integration
boundary, not a public external-presentation API. It borrows one host-owned
connection and trusted live factories. The base binding creates only its own
pointer proxy; the exact prepared-target role experiment below additionally
uses a qualified compositor. Only the exact fixed-content preparation below
admits native Window creation and presentation; unprepared calls still reject
before surface or SHM acquisition.
Owned-connection Wayland retains its Backend_Task and Reconnect policy.

The borrowed Provider is immutable Retire_Only. The host alone dispatches and
flushes the shared connection; Guiyom creates no second dispatch loop, display-FD
watch, registry, connection or reconnect owner. The host retains its seat
listener, keyboard, cursor and other protocol objects. Every pointer callback
ignores foreign surfaces before interpreting user data; no-Window mode delivers
no pointer target or cursor side effect. Same-display/class checks require
valid live proxies, not arbitrary addresses. Supported seat versions are 3–7.
The host qualifies current pointer capability on the exact installation receipt
and requests stop when it is removed; no duplicate seat listener is installed.

A configured Provider is one-shot: at most one allocated Context ever belongs to
that binding. Creation checks under the existing Creating_Instance reservation.
Successful allocation/pin publication consumes the binding even if later startup
reports no acquisition; an allocation failure before publication does not.
Clearing the Context pin or releasing/reacquiring the Provider never resets this
fact. A new binding needs a new Provider and fresh nonzero host-issued binding
and registration identities. There is no production global counter or registry
to validate a dishonest host's identity reuse.

Context owns the limited installation record before the installer can acquire
anything. The cleanup-only Port is published before that call. No_Acquisition
invalidates it before publishing quiescence; Known_Retained preserves the same
Closing Session; Unknown retains Context, Provider and Runtime under quarantine.
An installer may request stop, but pending installation cannot admit work,
after-return retirement or source removal. Settlement preserves actual native
registration disposition and the original installation exception; it cannot
reopen a revoked binding. Native pointer creation follows successful settled
installation and capability qualification.

The existing protected host receipt issues a nonzero, monotonically increasing
64-bit Turn incarnation on each successful admission. Rejected/busy admission
issues no new witness and does not advance the owner sequence. The checked
successor refuses exhaustion before mutating the owner; it never wraps or reuses zero. Each limited
Turn carries that exact witness. End, prepared construction, Turn-qualified
target operations and binding retirement reject a default or older incarnation before consuming
current authority, even when the same Turn storage is reused. Successful end
clears the local witness; the owner sequence remains monotonic for the binding.
Construction rechecks the witness after foreign qualification as well.

This is exact existing-owner admission, not an independent owner or executor.
The private creation view separately captures its immutable Turn incarnation;
rereading reused Turn storage cannot prove the original borrow. Its generic
factory bridge is defined below. Caller-serialized native execution and valid
borrowed storage remain explicit obligations; no task-affinity check or freed-
storage safety is established by the scalar witness.

Each host dispatch opportunity requires an exact non-nested Turn. Stop only
revokes admission and records bounded wake/failure demand; ending a Turn is not
the after-return barrier. The host calls after-return progress only after the
outer dispatch and callbacks have returned, outside callback-finally cleanup.
Only then is a sticky terminal failure published to the existing Display owner.
The existing Runtime-pinned Provider teardown-context guard rejects unsafe
Session finalization before teardown admission, recovery waits and renderer
join. Its bounded protected observation follows Provider pin to Context receipt,
never the reverse, with no host callback, native work or DR acquisition under
the guard. Pin clearing precedes Context storage release.

Retirement uses the existing command/resource owners in bounded batches.
Pending stopped commands retain/rearm the command wake; draining its descriptor
cannot strand remaining commands. Live pointer retirement uses protocol release.
A connection error alone does not authorize local proxy destruction: an exact
terminal receipt must prove shared dispatch stopped and callbacks returned while
the borrowed display is still valid. Native settlement is recorded from actual
owned state, not a caller-supplied Boolean. Exact source removal plus returned
callbacks is acknowledged only after settlement. The final commit invalidates
the Port and publishes quiescence as its last Context access; no post-publication
callback, finalizer or Provider-pin access follows. Stalled host progress remains
known-retained indefinitely; ambiguity is Unknown, never timeout-based success.

Ada owns these semantic/lifetime transitions and existing owner integration;
C is confined to libwayland ABI operations and pointer listener plumbing. This
does not create a second menu framework or alter DCTR, LCBS or EBRA ownership.
The original no-Window boundary does not qualify an IME target or import a
surface role. The separate committed-slot contract below adds private physical
lifetime support; the separate fixed-content contract below defines its narrow
Window/content admission. The public facade below composes these existing owners;
native support is limited to the [qualified profiles](window-size-control.md#supported-popup-profiles).

#### Existing typed native owner representation

Guiyom.Wayland_Host_Contracts is the single source of existing native identity,
callback and limited-receipt types. Implementation-only Wayland_Host_Storage
holds the same limited Provider/Port/Turn/Prepared_Target owners, including the
inline Resource_Pool.Window_Preparation and aliased return state. Backend aliases
refer to those records; they do not copy authority or introduce another owner.
Context and Provider storage reuse existing neutral class-wide references and
checked specific backend access.

The concrete Surface_Context extends an abstract tagged limited null
representation root while retaining its fields, allocation and specific
deallocation in Wayland. The tag has a measured cost; it is not a native C
layout contract. C surface userdata and Ada Surface_Context remain distinct.
Native callbacks recover the original concrete Ada object through the existing
typed Address conversion. No registry, extra allocation or Finalize-based foreign
ownership guess is introduced. Successful specific deallocation writes back to
the exact existing owner slot; an exception retains the prior ownership semantics.

A checked class-wide-to-specific access conversion may read the dynamic tag.
It is therefore a dereference for admission ordering: capture a prepared surface
only as an opaque reference before checking durable target freshness/return and
exact Port/Session/Turn authority. A detached target may outlive its reclaimed
surface and must reject before narrowing, including in the raw constructor's
local declarations. Cancellation likewise narrows only after the existing
caller-owned/non-active guard. These checks require live owner/receipt storage
and serialized host execution; they do not validate arbitrary pointers or prove
cross-task safety. API export does not discharge host lifetime obligations
or qualify a compositor/role combination.

The narrow Wayland_Host facade carries those exact owners inline
behind limited private types; its backend adapter forwards their existing
operations without another lifecycle or registry. A build-in-place private
Creation_View extension shares Host_Binding's initializer and fixed invoker.
The bounded target snapshot omits Resource disposition and surface pointers:
cancel_available is only permission to attempt the existing checked cancellation,
including empty staging, not authority to free consumed or Unknown storage.
Native callbacks and outer-return obligations retain the contracts below.
Wayland_Host/Contracts are supported source entries only on Linux/FreeBSD;
backend, adapter, Storage and constructor/fault hooks stay private.
Snapshot/request_stop require a bound Port. Successful removal acknowledgement
consumes it; test is_bound instead of snapshot afterward. Unknown removal retains
storage and forbids guessed cleanup/retry. A fresh Turn alone is not readiness
or proof of an outer callback's return.

#### Host target authority and fitting

The host associates each exact target with committed activation and its pending
selection request. At effect time it revalidates and consumes that same request;
a delayed Action cannot act on a replaced context. Selection and cancellation
have one terminal winner. Context invalidation is not proof of every outside
click, and pointer leave is not an outside-action receipt.

Optional outside dismissal requires a trusted publisher covering the complete
menu group, exact target/activation/request freshness, and a durable cancellation
obligation in the caller's existing request owner. Revoke selection authority
before queued cleanup, then reuse Dismiss and exact retirement; do not falsely
deactivate a still-current context or undo a previously committed selection.
Observation must preserve the input-context focus contract, not add ordinary
grabs, replay or reinjection. Wake failure cannot discard the obligation, and
callbacks/storage survive the existing return barriers. If the host lacks this
authority, another callback name cannot manufacture it.

The supported input-popup-v2 role supplies a surface-local text-input rectangle,
not negotiated effective viewport/configure/work-area bounds. A host-supplied
fitting extent must be authoritative for the exact placement, anchor and scale,
satisfy current row/chrome minima, and remain valid through creation/first Show.
Output dimensions, guessed caret coordinates or test screencopy are not that
authority. Stale evidence rejects or requires a fresh one-shot request after
exact retirement. Fixed extent/unit scale are current implementation limits;
after-Show size/scale adaptation requires a demonstrated information source and
consumer need, not a speculative geometry framework or raw-parent fallback.

#### Generic creation qualification and exact flat factory

`Window.Creation_Qualification` is a tagged limited opaque, non-owning view of
one existing native construction opportunity. Its SDK-hidden representation
contains only one fixed typed whole-constructor invoker and an immutable captured
Turn incarnation. The private borrowed Wayland extension holds typed access
discriminants to the exact Port, Turn and Prepared_Target storage. It adds no
owner, registry, consumed flag, heap transport, stored composition callback or
second operation borrow. A default view cannot compose or publish a Window.

The borrowed view captures the admitted incarnation independently of mutable
Turn storage. Reusing that storage for a later valid Turn does not refresh the
view. Every owner object must remain alive during the synchronous factory call;
this is not a freed-storage or task-affinity guarantee. The returned Window
retains no view. Existing target receipt storage still survives through its
established native return/after-return barriers.

The bridge and native constructor share existing-owner fresh admission: exact
Port/Turn/Session, Running phase and available operation, then durable target
configured/invoked/construction/return/binding/null receipts are checked before
any former surface pointer is dereferenced. A detached target can outlive its
reclaimed surface. Only a fresh target admits content/policy and requested exact
extent checks. Full auxiliary policy equality is required. The bridge delegates
the whole existing prepared constructor exactly once; its inner measured Window
construction bypasses the bridge. That constructor alone acquires the operation,
qualifies/revalidates the host, transfers the Resource, composes, checks final
copy-back extent, and settles ordinary or exceptional ownership. The ordinary
non-owning Handle is returned by value; no aliased preparation escapes with it.

The fixed flat `Menu_View.create_window` accepts optional overflow policy and
class-wide qualification. Null qualification with Reject retains the original
caller-sized path. Exact Scroll reuses the existing detached root, measured
initial attachment, four-candidate viewport solver and complete-row/numeric
admission. Qualified Reject uses existing flat attachment; it retains live
complete-fit admission, not the measured factory's pre-Create oversized-content
rejection guarantee. Hierarchical and maximum-measured factories remain
unqualified. Every consuming root slot remains aliased in-out; a cleared slot
belongs to the Window or existing quarantine even on exceptional return.
Qualified construction never requests unsupported mutable sizing.

Default/stale/wrong-owner/nonfresh view use is a contract error. Requested extent
mismatch raises Constraint_Error before adoption; incompatible content/policy
raises Unsupported_Creation_Policy. Native qualifier Stale/Unsupported outcomes
and exceptions retain the full constructor's existing semantics. In particular,
pre-borrow stop and post-publication revocation can still be Program_Error; there
is no universal stale-to-Target_Unavailable normalization. Ordinary exact Scroll
normalizes known initial fixed-size/numeric admission failures to
Menu_View.Unsupported_Fixed_Size. Qualified construction deliberately preserves
native/host callback exceptions, including primary post-transfer failures; it
does not apply that blanket translation.

The neutral factory/type is visible through the existing Window/Menu SDK specs;
the native initializer remains private behind the supported Wayland_Host facade.
`Window_Construction_Support` is only private SAL representation closure, not an
application callback-registration API. No new C API, second menu framework, event loop, arbitrary surface import or
fallback is supplied. The [build/test procedures](../build-system.md#native-facade-and-isolated-sdk-consumer-aux-11-a4a)
and [support profiles](window-size-control.md#supported-popup-profiles) distinguish
installed SDK, synthetic-peer and actual compositor qualification.


#### Private prepared-target adoption and cancellation

The private borrowed boundary admits synchronous logical Window construction
inside an already-admitted exact Running Host Turn. Logical-only and explicit
role-only preparations do not complete native creation. Native content requires
the separate exact fixed-content preparation below; none is a public target API.
The host owns stable limited Prepared_Target storage independently of Context.
Its exact binding, target, activation epoch, request and opaque token are
correlation provenance, not proof of a committed active application context.
Retained or Unknown storage survives through final binding acknowledgement.
Consumed preparation storage may be reclaimed only after its detached-after-return
receipt is published and that complete progress_after_return call has returned.

Construction, host command work and the complete retirement operation share one
non-nested borrow in the existing protected Host receipt. Admission atomically
checks the active Turn, its mode and current phase. Ending that Turn while
borrowed rejects; all successful admissions return their borrow on normal and
exceptional exit, even after stop or Unknown. A rejected nested operation cannot
release the outer borrow or consume command readiness. The C work callback
contains a reentry violation through the existing terminal-failure path.
request_stop remains admissible; after-return, terminal disposal, removal and
Session teardown still require their existing outer-Turn quiescence. No second
executor, lifetime counter or host-specific registry is introduced.

The repository-private Resource_Pool.Window_Preparation is a neutral limited
construction carrier, forwarded only through existing internal Window/Session
constructors. Exact Session/Display generation and policy are revalidated under
the existing construction/DR authority. Logical allocation reads both the Display
shutdown flag and exact target admission-closed flag as typed atomic facts under
the existing pool authority. Neither gate replaces the other. It does not copy
admission state or call foreign code under DR, pool or LCBS locks.

Allocate directly into the durable preparation. Initialize the exact handle
receipt, Resource, prepared device context and existing target-return
Resource_Lease before publishing the pool pointer and active generated state
under the pool mutex. A partial publication retains the exact allocation and
marks the existing binding Unknown; an optimistic receipt alone is insufficient,
and no catch republishes or frees ambiguous ownership. A proven published owner
belongs to that Resource. Later constructor failure repairs the exact logical
handle from the durable receipt before ordinary Registry abort. Caller
cancellation is allowed only for proven unadopted staging, not an uncertain
allocation or an active constructor borrow.

A dropped Create command cannot drop its target. Hidden snapshot reconciliation
uses the same prepared Resource and generation, never a latest-host-target
lookup. Actual Registry destruction during Native_Stopping may retire only the
exact still-active prepared, no-native resource class through existing scalar
authority. Stale commands/snapshots cannot qualify a replacement generation.
Stopped orphan reaping transfers only owners that fit the existing durable
deferred array. Late exact logical destruction wakes the host even after normal
command ingress closes; further capacity work rearms only after real cleanup
frees space for a still-pending orphan.

Exact no-role prepared targets support Running revocation independently of
ordinary Window.destroy. Revoke/progress validate Port, admitted Turn, immutable
key, attached preparation and exact self-held Resource before touching target
state. Revocation closes target admission monotonically without stopping unrelated
targets. Ordinary logical destruction also closes the exact prepared target
through existing bounded host work; it does not require an earlier explicit revoke.

The existing Surface_Context retains Host_Selected origin and native-consumption
state even after external preparation storage detaches. For this no-role slice,
exact ownership plus absence of every native surface/common/buffer owner permits
Native_Pending -> Native_Retired_Awaiting_Return. Only explicit outer-return
progress publishes Native_Consumed. A later qualified Turn may invoke target
return; no target callback runs in the native-consumption Turn.

Target return runs off DR/pool/LCBS under the existing operation borrow.
Its by-reference receipt distinguishes Consumed, Known_Retained and Unknown;
an exception does not erase a proven disposition. Actual callback return and
pending outer return are distinct receipt facts. A Known_Retained retry requires
both the preceding outer-return boundary and explicit host readiness: neither a
second call in the same Turn nor end_turn plus a new Turn is sufficient.
Unrelated command work cannot repeat a retained callback. Unknown retains the
exact allocation/pin and blocks Factory preparation and forced pool/Renderer
cleanup.

After a proven Consumed callback's separate outer return, settlement publishes
detached_after_return, clears Surface_Context.target_return, then releases the
existing target self-pin with no further external receipt access. Successful
Running settlement requests ordinary host work, not binding stop. Local cleanup
uses sticky origin/Native_Consumed proof and verifies absence of native owners;
it never dereferences a detached receipt. A still-live logical Window retains its
Resource until the caller performs ordinary Window.destroy. No native revocation
silently discharges that logical obligation.

The self-pin precedes pool publication and survives both return barriers, so every
supported native-pending target has nonzero refcount and cannot enter ordinary
deferred Renderer cleanup. Factory remains the sole forced-release barrier.
No generic reclamation hook, parallel retired registry or new owner is introduced.
Manually adopted native fixture resources retain binding-stop-only authority.
Role-only qualification and private fixed-content integration are governed below;
the public facade preserves these same owners. Ada owns typed transitions and
limited receipts; C remains the native ABI boundary.

#### Private exact host-role experiment

Host_Binding.realize_target_role operates only on one exact adopted Resource,
Prepared_Target and admitted Host Turn under the existing operation borrow.
It creates no Renderer, buffer, attach, commit or Window_Realized observation and
does not set ordinary created_native readiness. This role-only operation is not
the fixed-content creation path below. The generic
[exact creation contract](#exact-native-creation-disposition-and-reconciliation)
supplies explicit expected-unavailable dispositions; role-only readiness cannot
substitute for exact native completion.
A null/no-op successful create is never that integration contract.

The immutable binding optionally supplies a trusted live compositor and an
explicit default or supplied event queue. Proxy class, supported version and
same-display checks precede native child acquisition. The host attests queue
membership, serialized dispatch and lifetime through retained callbacks/owners;
raw address checks cannot prove arbitrary memory safety. Temporary factory
wrappers select the queue before constructing Guiyom's pointer/surface. Borrowed
globals are never requeued, relistened or destroyed. Host dispatch/flush remains
sole authority; no registry, roundtrip or second executor is introduced.

The host role adapter assigns exactly one role to Guiyom's new roleless surface
and owns only that role object. It must not replace listeners, alter scale or
viewport, attach buffers or commit content; those remain with the existing
Guiyom Resource/Renderer owners.

The host owns stable target storage, committed activation epoch and request
correlation. Its role factory, parent objects and callback code/storage survive
every retained receipt and required outer return; implicit parent-driven child
consumption cannot leave an apparently live role cookie for later destruction. Pending events do not grant Current authority; deactivate/activate
transitions and same-epoch request replacement invalidate older keys. Exhaustion
refuses before wrap/publication. Qualification runs off Guiyom locks. Assignment
rechecks Current immediately before marshal, with no nested host dispatch, yield
or context mutation between them. The operation borrow rejects Guiyom reentry,
not arbitrary host dispatch; this host obligation is explicit. An old retained
or Unknown role blocks replacement admission. Keys are not compositor-issued
credentials, and no protocol alone proves the application's request association.

The role wrapper alone acquires and returns the existing operation borrow; its
body-local construction helper requires that already-held authority. Qualification
return is followed by exact source/handle/physical-Resource/attempt/key and
Running/closed revalidation before common storage or native acquisition. A host
callback may request stop and still return Current; that scalar cannot reopen
admission. Post-assignment revalidation preserves any actual acquisition for
ordered retirement rather than reporting Ready after revocation.

The existing limited target return owner stores the role's one-shot assignment
and retirement receipts. Qualification and ownership are independent: normal
Current + Acquired with an exact nonnull cookie permits role-only Ready;
Stale/Unsupported + No_Acquisition with a null cookie permits expected refusal.
Current + Known_Retained is failed assignment with ordered cleanup, not Ready.
Normal Current + No_Acquisition, contradictory qualification/ownership and malformed
cookie shapes are contract failures. Allocation/setup failure with no acquisition
preserves its causative exception, not semantic unavailability. Normal and
exceptional receipt shapes are validated; exceptional scalar qualification is
never read. Unknown retains the exact owner under existing quarantine. A partial
common phase or started assignment cannot restart or allocate a replacement.

Retirement closes admission first, then orders role callback consumption,
actual outer return, common/surface native consumption, actual outer return,
final target return, and its separate outer return before external receipt
detachment and self-pin release. Every known receipt survives a callback throw;
the first failure remains primary. Known_Retained retry requires explicit host
readiness after actual outer return, not a fresh Turn or unrelated wake. Real
newly unblocked work joins the existing durable control demand once; no-progress,
retained and Unknown states do not spin or retry a failed entry signal.

Live cleanup sends role destruction before surface destruction. Terminal local
cleanup requires the existing irrevocable no-more-dispatch/returned-callback
receipt while the borrowed display remains valid; connection loss alone is
insufficient. Native common consumption clears userdata and retains the flat C
listener allocation through the later return boundary. Ordinary Resource cleanup
frees only a proven native-retired local record, using sticky origin/consumption
facts without dereferencing a detached host receipt. Existing self-pin and Factory
barriers remain sufficient; no new lifetime registry or cleanup framework exists.

This is role/protocol ownership evidence, not mapping, pixels, focus, input,
selection or a public API. Client retirement order cannot retract server events
already processed or promise instantaneous disappearance on reactivation.
The host must still revalidate and consume its exact request at application-effect
time before a later menu integration can claim selection correctness.

#### Private fixed-content target integration

An exact immutable Resource preparation may additionally admit one non-activating
auxiliary Window with a finite positive initial extent and unit display scale.
Its Session, Display source generation, policy, device context, target-closed
flag and physical Resource are one witness, not a Provider-wide capability.
Unprepared borrowed creation stays unsupported. Logical-only and role-only
preparations retain their narrower contracts; no public target/surface adoption
API, arbitrary parent or XWayland fallback is implied.

Internal measured construction separates logical composition from requiring
native fixed-size support. The optional requirement defaults to True: ordinary
measured construction and About still require that capability at both existing
Session admission gates. Private logical-only/role-only preparations explicitly
omit the native fixed-size requirement while retaining captured initial
typography, finite measurement and the same rollback transaction. Fixed-content
preparation keeps the requirement and satisfies it only through its exact
immutable auxiliary Resource witness. These repository-private wrappers do not
add a supported SDK API or enable mutable size setters; borrowed mutable sizing
capabilities remain False.

Fixed-content construction fixes geometry before publication and rejects a
compose callback that changes it. Native creation runs under the already-held
host operation, uses the existing role helper, creates the actual Resource-owned Renderer, and
stages the initial unit-scale Resize before exact creation completion. Realized
precedes that durable observation. Existing Window LCBS processing commits and
publishes the complete Surface configuration; DCTR frame admission still waits
for that configuration. Completed is historical native fact: later target
closure blocks input, observations and frames, not that completed disposition.

The immutable binding borrows a same-display live wl_shm whose ARGB8888 support
the host has observed. The host retains the shared connection, selected queue,
factories and callback storage through all retained children and return barriers.
Temporary wrappers select the queue before child acquisition without changing
the globals' listeners or queues. Guiyom owns its child surfaces, pointer and
SHM pool/buffer proxies; it neither destroys the borrowed wl_shm nor dispatches
or flushes the connection. Idle and busy cache ownership use the existing bounded
raster reservation, four cache slots and Resource leases, not a new lifetime family.

Host currentness is checked before creation effects, after Renderer construction,
at Show admission and immediately before every content commit. Foreign callbacks
run off DR/pool/LCBS locks. After adoption, qualification return revalidates the
exact target key, source, handle, physical Resource, creation attempt, operation/
phase and closed state; Current alone cannot override stop or logical retirement.
Content commit also rechecks its captured frame/configuration and admitted
control revision.

The first actually admitted Show fixes a one-shot input revision. Strict
readiness refusal before that point does not consume it. Same-revision replay
is idempotent; a newer Show or Hide after first admission closes the target
monotonically, even before a first buffer commit. Initial hidden construction
and recovery remain no-ops. Reopening needs a fresh target and Window, not a
retagged native surface. Pointer events require exact surface/handle/attempt and
this immutable revision; queued old enter/motion/button/axis cannot become input
for a successor. Closure forgets the pointer owner. No keyboard ownership is
acquired, and this alone is not compositor focus-preservation acceptance.

Mutable sizing, transient parenting and activation remain unsupported. Only the
full neutral size-control snapshot (no requested size, default limits, resizable
True, no fixed anchor) is accepted as absence of a request, independent of its
revision; revision zero is not a payload bypass. Nondefault payloads cannot be
acknowledged as applied. A non-unit native preferred scale closes the target;
there is no implicit rescaling or xdg decoration/configure path.

Host policy must translate observed input-context invalidation into the generic
target-revocation contract; Guiyom does not install an automatic IME observer.
The Window facade's requested logical visibility is not a native visibility
receipt. Host revocation closes native admission and retires the target without
promising to rewrite that requested flag; the caller still owns facade cleanup.
Actual compositor withdrawal, exact target/buffer return and logical facade
lifetime are distinct observations.

Retirement first closes admission. If mapped content or an unsettled slot
publication attempt exists, live retirement performs one null-buffer detach/
commit; this includes an attach whose following content commit never occurred.
An empty never-published target needs no detach. Role retirement and its outer
return, then
common/surface consumption and its outer return, may precede busy buffer release:
waiting for releases before destroying the role can prevent progress. Local C
listener/cache storage and the target self-pin remain until actual releases and
their after-return settlement. Only then may final target return and its separate
outer return detach the receipt and release the pin. Existing Resource cleanup
owns Renderer and local storage destruction. Exact terminal authority consumes
buffer proxies before clearing busy flags/releasing slot holds; connection loss
or elapsed time alone grants no such authority. A post-attach publication failure
stops admission and retains its busy slot/hold even without a server submission.
Live detach need not produce a release for that slot; exact terminal authority
can settle this known retained ownership. Partial creation uses the same exact
owners and failure/Factory barriers. In contrast, failure after cleanup detach
has begun is ambiguous retirement: the binding becomes Unknown, retains and
quarantines its unconsumed owners, and rejects further native work or Factory
release. Neither a new Turn, a timeout nor another terminal receipt authorizes
retry of that partially executed cleanup.

This private integration contract is reused by the public facade; it does not
alone establish menu semantics, compositor mapping, focus or duration acceptance.
Only the [qualified profiles](window-size-control.md#supported-popup-profiles)
are supported; synthetic peer and installed SDK evidence remain distinct.

#### Wayland common surface and selected xdg-role construction

Owned construction publishes one inert native record into the existing Ada
Surface_Context before listener or child-proxy acquisition. The Resource already
owns its fresh wl_surface. Common setup owns only surface listener/provenance and
the existing paired viewport/fractional-scale state; it neither selects an xdg
role nor commits. The same flat record retains every acquired child before the
next fallible operation. Selected xdg setup supplies role listeners, decoration
and title, followed by one initial empty-commit attempt in the existing ordering.
Single-use construction phases are progress metadata, not a second lifetime
owner or compositor-acceptance receipt. Common storage presence establishes
neither xdg readiness nor configuration, realization or presentability.

Private results distinguish success, pre-effect invalid-state refusal and native
setup failure with partial fields retained. Unknown results are contract failures;
failed started phases cannot retry or reset. Existing Resource/Renderer ownership
and authorized rollback preserve the causative failure and every unconsumed owner.
Live cleanup clears surface userdata before freeing the native record. Terminal
local retirement consumes child proxies and clears surface/provenance while the
connection remains valid; post-disconnect abandonment frees only local storage
without dereferencing stale proxies. Surface-local scale, configure acknowledgement
and owned CSD/size-control/first-commit ordering remain unchanged.

Ada retains semantic ownership, admission and failure settlement. C supplies the
existing libwayland ABI/listener mechanics and flat native acquisition record;
no second ownership interface, role framework, dispatch loop or global state is
introduced. Exact private fixed-content admission and Running retirement follow
the prepared-target contracts above; common setup alone admits neither content
nor a public API.

#### Native disposal authority and failed construction

Private Wayland disposal derives authority from the existing Context. A live
connection uses protocol destructors. Borrowed terminal local-proxy disposal
requires the exact terminal receipt, explicit after-return state and an active
retirement Turn while the host display object still exists. An externally
supplied flag or a non-null display is not that authority. The current borrowed
no-Window slice also rejects xdg-role state before effects. Owned post-disconnect
abandonment does not dereference stale proxy addresses; it releases local
listener/mmap/fd storage only, not the proxy allocations themselves.

An observed dead borrowed connection without the terminal host receipt is known
pending. Retirement checks this before deferred Window-resource/Renderer/native
cleanup and preserves Factory Retryable ownership. It is not a destructive
exception or permission to release backing storage.

Failed native construction validates disposal admission before freeing Renderer
or native children. A pre-effect refusal retains owners without marking Unknown.
After admitted cleanup begins, actual destructive uncertainty keeps the exact
Resource native/context pointers and existing raster reservation; consumed
Renderer/proxy/fd fields remain accurately consumed. Only complete cleanup clears
the Resource's native fields. Borrowed ambiguity closes the existing receipt as
Unknown before bounded best-effort secondary logging; the caller reraises its
original construction occurrence. Neither active-pool finalization nor deferred
purge may bypass that Factory gate.

This is a disposal/rollback prerequisite, not admission of borrowed Windows,
committed SHM slots or host targets. Its owned-disconnected oracle explicitly
destroys proxy allocations before disconnect, then tests stale-address
abandonment. It does not validate the existing owned `sever_connection` ordering:
that ordering is governed separately by
[owned predisconnect retirement](#owned-wayland-predisconnect-proxy-retirement). Committed-slot pins use the separate live-detach,
release/callback-return, terminal cycle-break and forced-pool contract below;
this disposal-only Factory proof does not itself settle those obligations.

#### Owned Wayland predisconnect proxy retirement

Owned `sever_connection` is admission closure and wake demand, not permission to
destroy proxies on a native callback stack. The causal circuit-breaker failure
remains primary; a failed wake is secondary diagnostic evidence. Once stopped,
ordinary deferred cleanup cannot bypass the retirement authority.

The Context's callback-quiescence receipt starts true only for the no-task path,
becomes false before task allocation, and is published true only after successful
event-loop/source cleanup outside the returned Event_Loop.run call. A terminated
task alone is not that proof. Shutdown stops/joins the actual task, checks the
receipt before freeing task storage, and rejects an absent/terminated task with
unknown cleanup. Existing Factory failure handling retains Unknown ownership;
it cannot enter common pool finalization or disconnect.

After that boundary, shutdown is the sole remaining Display reclamation
executor. It snapshots each active Resource under the existing pool mutex and
retires native proxies outside that mutex; the deferred array remains owned by
the same Display executor. Session lifecycle excludes concurrent shutdown,
native admission stays closed, and new empty resource slots cannot acquire native
state. No parallel proxy registry or extra lifetime family is introduced.

The sweep consumes role children before surfaces, buffers before pools, and
input/clipboard children before their globals; existing fields record consumption.
It performs local proxy destruction, not protocol requests, before disconnect.
It preserves Resource/Renderer, Surface/cache/listener storage, mmap/fd and raster
reservations until ordinary local cleanup. Active and deferred original leases
therefore retain their physical owners across the proxy phase. Startup rollback
without a task uses the same phase after synchronous native calls have returned.
Any failure before completion preserves the existing owner and blocks common
finalization; task termination or a non-null display is not a fallback authority.

This contract repairs owned shutdown, including normal, terminal and partial
startup paths. It does not admit borrowed Window/content. Committed-slot
retirement additionally requires the detach/release/terminal cycle-break
contract below before forced pool cleanup.

#### Wayland committed-slot lifetime

Each of the four physical cache slots owns at most one existing Resource_Lease.
Before the first attach, publication acquires a second lease through the current
handle and verifies that it names the exact Resource already held by present.
All listener, geometry and owner checks precede publication. The limited cache
cannot copy its lease. A stale handle or reused generation is rejected before native buffer attachment
or content publication by this helper. Once attach may have changed pending native state, failure keeps
the busy slot and lease and closes admission; a later commit is not required to
make the outcome uncertain.

Renderer frame identity and copied native SHM allocation identity are distinct.
Presentation retains the original frame index for configuration/generation
qualification, including both sides of host qualification callbacks. The preferred
native cache slot may fall back to another already initialized, non-busy,
hold-free slot; it does not allocate an extra slot to avoid backpressure. When
no such allocation is available, blocked-presentation debt is armed on the
existing busy listeners. A successful current publication clears that bounded
native debt, not logical Window invalidation. Any released allocation can then
serve the latest qualified frame without rewriting still-held allocations.
No retry loop, timer or separate buffer-pool owner is introduced.

A busy slot is in flight. A non-busy slot with a lease is released but not settled
and cannot be reused. The native callback clears its exact busy flag and always
publishes retirement demand, independently of redraw or logical handle validity.
It never consumes the lease. Owned execution settles after native dispatch returns
and before the next present opportunity. Borrowed execution settles only in the
explicit after-return operation, never merely at end_turn. Borrowed host work
retains pending presents while buffer-release settlement is dirty, including
work requested again in the same dispatch Turn. The existing after-return
settlement/wake supplies the later opportunity; busy=False alone is not credit.
Surface/listener/cache storage remains alive throughout the callback. Resource_Lease.release only drops
the existing reference; ordinary pool cleanup remains the reclamation authority.

Settlement scans the existing fixed active/deferred owners and four slots only
when dirty demand exists. It introduces no retired-resource registry or cursor.
A release/cleanup wake failure is causal backend failure, not silent Running
success. The existing borrowed stop/wake receipt remains visible; after-return
reapplies the stop transition after settlement. After that procedure returns,
the host must take and inspect a fresh snapshot before waiting even if descriptor
signalling failed.
Ordinary progress is descriptor-driven; a failed notification is not repaired
by undocumented polling.

Host command demand and Session failure notification are independent. Explicit
after-return progress retries only host demand present on entry and clears it
only after successful control-channel signaling. Session notification consumes
only failure_pending. Borrowed buffer and target settlement join already-pending
host demand rather than retrying its failed signal in the same boundary. With no
pending demand, real release/target progress signals normally. A newly failed
settlement signal stays visible until a later explicit after-return opportunity;
no-demand opportunities do not self-rearm.

Live retirement issues one null-buffer detach/commit before waiting for slot
holds. Owned per-Window retirement runs in the existing native executor.
Unprepared borrowed native fixture resources retire only at binding stop under
Returned_Stop and the exact retirement Turn. The prepared-target contracts above
also admit Running cleanup for exact no-role, role-only and fixed-content targets,
whose self-pins protect the required return barriers. Fixed-content retirement
may consume role/common proxies before busy releases while retaining local
listener/cache storage. This does not widen unrelated fixture disposal authority.

Connection error alone cannot break holds. Exact borrowed terminal authority,
or owned successful source cleanup plus task join, permits local buffer-proxy
destruction before slot lease release. Local listener/mapping/raster storage is
then reclaimed by the existing Resource owner. Native settlement and Factory
release cannot bypass outstanding holds/returned-callback proof; Unknown prevents
both active-pool finalization and deferred purge before Renderer destruction.
An exception after attach but before commit can retain a buffer never submitted
to the server, so a live null detach need not produce release; exact terminal
authority is needed to break that intentionally retained cycle.

This physical-lifetime contract supports the exact private fixed-content path
above; it does not itself establish target/role qualification, compositor pixels,
focus or IME acceptance. The actual
owned DCTR producer rotates three frame roles; four-slot physical cache evidence
does not imply a fourth Renderer-produced frame.

## 7. Processing opportunities and execution boundaries

A processing opportunity is a point where bounded GUI work may progress, such as
input, timers, layout, snapshot publication, rendering, Display command
consumption, recovery, or deferred reclamation.

Session.Event_Source registration failure does not prove absence of native
ownership. A descriptor registration may return a cleanup-only source receipt;
the existing adapter Context retains it and returns the original failure.
Call unregister after any registration attempt before releasing the Session
notification descriptor or either borrowed owner. Empty unregister succeeds;
failed removal retains the same receipt and blocks re-registration. Native
cleanup-only sources dispatch no application callbacks, but their descriptor
lifetime still requires explicit successful removal. The C host's existing
Session ownership guards cleanup independently of successful source readiness;
a failed construction may return a cleanup-only Context, never an operational one.

The Session event source admits at most one queued Session event per callback to
the host event loop. A visual update whose queue insertion failed owns an
explicit Session-local fallback state. Under sustained queue pressure, queued
event work and that fallback alternate: after one queued event, at most one
fallback visual opportunity may run before the next queued event. This prevents
neither FIFO work nor fallback visual progress from starving the other.

A Window paint obligation is Window-owned logical state. An invalidation commits
that obligation before requesting a coalesced Session visual processing
opportunity. Failure to admit the scheduling event does not revoke the Window
obligation; the existing Session fallback owns continued scheduling. Native
redraw observations create the same Window-local obligation and do not directly
become paint execution authority. Successful presentation does not create a new
visual-dirty event by itself.

Widget temporal work does not transfer GUI authority to a timer. Captured-control
repeat and elapsed-time animation now share one Window-targeted scheduling
infrastructure while retaining distinct logical timing semantics.

Each Session may lazily create one monotonic `Window_Temporal_Deadline_Task`. Producers
publish only a generation-bearing `Window_Identity` and an absolute `Ada.Real_Time`
deadline into a fixed-capacity protected min-heap. The heap is bounded by
`MAX_WINDOW_HANDLES = 1024`, allocates no per-request storage, observes the next
deadline in O(1), and inserts/updates/removes in O(log MAX_WINDOW_HANDLES). Producers
never rendezvous with the scheduler task. A request may be at most one second in the
future. Same-identity requests retain the earliest outstanding Window deadline; a newer
Window generation supersedes stale same-slot state and a late older generation cannot
overwrite current ownership.

There is intentionally one scheduler entry per Window rather than one entry per
temporal purpose. When the earliest Window deadline becomes due, the private Window
temporal callback gives every currently relevant local owner one opportunity to inspect
its own monotonic deadline. An owner whose deadline is still in the future performs no
semantic work and republishes that deadline; an owner that is due advances once and
rearms if it remains active. The scheduler therefore stays purpose-neutral and does not
grow a timer/manager/registry API merely because animation and captured repeat coexist
in one Window.

When a Window deadline becomes due, the scheduler removes only immutable
identity/deadline state, publishes one Window-local temporal obligation, and signals the
existing Session processing source. It never retains a Window/Widget, reads Scroll
state, performs layout/draw/focus/scrolling, or becomes LCBS authority. Due temporal work
is not appended to the ordinary event FIFO. Under FIFO pressure Session alternates one
ordinary FIFO turn with one targeted temporal turn; an empty FIFO can service targeted
work directly from a signal-only opportunity.

Targeted dispatch reacquires the existing generation/lifecycle Window Registry call
lease for exactly one identity. Stale work is discarded. The Window callback advances
elapsed-time animation and the retained captured-pointer chain only for that Window; it
does not take a Session Z-order snapshot, visit unrelated Windows, invoke public
listeners, or execute paint merely because a temporal deadline became due. The former
global `UI_Update_Tick` event has been removed from both the internal event model and
the public Ada/C event surface; temporal work has no generic frame-event dependency.

ScrollBar keeps the semantic timing contract: an eligible press performs its immediate
line/page action, arms a 400 millisecond absolute initial deadline, and renews 50
millisecond absolute deadlines only while capture/region/range ownership remains
eligible. A normal late wakeup preserves cadence relative to the prior deadline; a
wake delayed by a full repeat period or more coalesces missed periods to one semantic
action and rearms from the observation time, so no catch-up burst is replayed. An
unexpected Window temporal callback before the current ScrollBar deadline performs no
action and republishes that later deadline, which also makes an older same-Window
one-shot harmless across rapid release/repress sequences.

Animation owns a Window-local 16 millisecond presentation cadence rather than a
Session-wide frame pulse. The first frame is scheduled no later than the remaining
requested animation span. Each due Window opportunity advances the animated subtree
from elapsed monotonic time, coalescing missed frames naturally, and rearms one later
Window deadline only while animation remains active. If another temporal purpose wakes
the Window before the animation deadline, animation performs no frame advancement and
republishes its own later deadline. If rearming fails, only the animation subtree is
settled to semantic state; captured-control state is not cancelled.

Animation advancement creates a Window-local layout/paint obligation and publishes the
same generation-bearing targeted visual opportunity used by ordinary Window repaint.
Paint remains LCBS-owned by the Window, while Session stores only bounded work identity.
Temporal progress never paints inline, and visible presentation no longer waits behind
a Session-global visual event or Z-order fan-out.

A concrete ScrollBar captures constant-size repeat state under LCBS and uses
the existing prepared root-before-Scroll scalar boundary for final admission;
observer notification remains outside both owners. Only opt-in flat Scroll
menus defer a due pointer-repeat opportunity while strict layout is dirty.
One Window-owned Boolean coalesces that opportunity until a qualified layout;
terminal release wins, and there is no polling timer or catch-up burst. Generic
Windows retain their existing exact-claim targeted-opportunity contract,
including controls tested without native mapping. Animation and repeat scheduling
failure never creates a second GUI authority. Session teardown stops and joins the
single deadline task and clears fixed deadline/pending state before Display release.
The scheduler is Session-owned rather than tied to `Session.Event_Source`, because that
adapter is optional host-loop integration.

The fixed min-heap replaces the earlier full-slot scan specifically because animation
can make many Windows active concurrently. A deterministic scale test fills all 1,024
Window slots, validates deadline ordering, same-identity decrease-key rearming, and
newer-generation replacement. Work remains proportional to active temporal Windows
rather than all live Windows per one held control.

Motion purpose, reduced-motion policy, and animation duration guidance remain owned by
section 14 of `docs/UI-DESIGN-GUIDE.md`.

Renderer target recovery is likewise an explicit ownership transfer rather than
a generic visual tick. If an admitted native presentation still protects an old
render target after the current target generation is invalidated, the
Window-resource `Surface_Configuration_Gate` retains at most one retry for the
exact current configuration revision. A newer configuration supersedes that
pending retry, and logical Window retirement cancels it. The last presentation
guard releases a still-current retry as one exact `Window_Redraw_Needed`
observation for that Window. The Window then creates its own durable paint
obligation before another immutable Render Batch is produced. The renderer
worker never mutates live Window or Widget logical state directly, and target
recovery does not depend on restoring a post-present `UI_Update_Tick`.

Native observations remain Display-owned until the Session queue accepts them.
If bounded Session admission is temporarily unavailable, event staging retains
the already-observed work. A later Session dequeue rearms any staged Display
delivery, including coalescible motion, resize, or redraw observations. A pending
non-coalescible discrete transition additionally stops a backend-controlled native
input source until the retained transition is accepted. Remaining
native events then stay with the operating-system or native transport queue
instead of being copied into another unbounded Guiyom buffer. The backend retries
retained work before consuming newer native input. Transient Session queue
pressure therefore does not itself constitute input-continuity loss and must not
synthesize `Input_Reset`; that event is reserved for actual source continuity
loss rather than queue-pressure recovery.

A native API may already have materialized multiple callbacks inside one
entered dispatch operation before Guiyom observes that a discrete transition
cannot enter the Session queue. Such a backend may retain only the
already-materialized remainder of that dispatch batch in a fixed-capacity
Display-owned buffer. It must preserve discrete ordering, stop native input
before the next transport read, and replay retained work before newer input.
Exhausting that fixed bound is an explicit terminal continuity failure; it must
not silently drop events, reset input, or grow an unbounded secondary queue.

Callback APIs driven by an independent host may expose no per-Display source
pause. Such a backend retains observations in bounded Display-owned staging,
retries on Session capacity return, and preserves discrete FIFO order. Only
consecutive motion for the same generated Window may replace an unconsumed tail.
Exhaustion uses the same explicit terminal continuity failure above. Blocking the
host callback or taking over its process-wide event routing is not backpressure.

A Display terminal failure follows the same ownership rule. The Display commits
the first unacknowledged failure to owner-local sticky state before notifying the
Session. Queue signaling is only a processing hint, so bounded queue admission
cannot erase the failure. A backend may override the storage primitive when its
existing diagnostics owner already contains the terminal-failure state, but the
Session observes and acknowledges one generation through the common Display
contract. In the XCB backend, the native socket's read-ready callback must
distinguish an empty event queue from a disconnected server: an empty
`xcb_poll_for_event` result alone is not proof of a live connection. On
transport loss it records one sticky external terminal failure, fails the
existing backend event loop and completes owned source/callback cleanup before
Session replaces the Display. If the native XCB watch has been suspended by
bounded discrete-input backpressure, transport EOF is not observed through that
removed watch. A subsequent legitimate Session dequeue rearms delivery through
the existing Display command descriptor; staged input is retried before the
socket watch is resumed, and the following native read-ready callback detects
connection loss. This is not a periodic liveness check and queue pressure alone
is not terminal failure.

A terminal Display failure also revokes the old source's *already-queued*
native observations before the next Session FIFO delivery. When the old
backend is fully stopped and joined, Session repeats that retirement before
creating a replacement Display, covering observations admitted after the
initial terminal notification. The existing bounded event queue converts
those native observations into inert FIFO positions without removing or
reordering entries, changing queued synthetic input, consuming wakeups, or
advancing delivery receipts. Native-origin observations are not routed to
a logical Window while their source is invalid; the native gate reopens
only when a healthy replacement Display's recovery snapshot publication
succeeds. The old and new native Window handles may reuse numeric values,
but cannot transfer event authority across that boundary. This preserves
LCBS logical Window identity without importing vendor/native generation
tokens into the public Event record or C ABI.

An actual Display source loss also produces exactly one host-owned
Session-wide `Input_Reset` outside the recovery mutex to retire held
pointer/key state. Successful admission of a full replacement likewise revokes
the old source immediately, even without a terminal failure snapshot; failed
owner admission does not revoke an otherwise healthy source. The existing host
opportunity attempts reset delivery before reconnect and replacement snapshot
capture, not merely before the next FIFO item. Successful delivery establishes
that ordering; a trusted callback failure still propagates and does not make
multi-Window notification transactional or authorize replay of failed callbacks.
Reset ordering alone is not a failure-safe presentation-cancellation receipt.
Ordinary-menu presentation now has a separate exact bounded obligation in the
existing Session/Display handoff: actual source loss closes semantic admission,
mandatory logical cancellation precedes replacement capture, and an unsettled
failure blocks full reconnect rather than restoring the old visible attempt.
Healthy snapshot-only pressure remains independent. See
[Exact ordinary presentation ownership](window-size-control.md#exact-ordinary-presentation-ownership)
for terminal ordering, native debt and conservative quarantined-storage retention.
While full reconnect owns progress, all snapshot entrypoints retain pending debt without publishing against the old
Display. When no Display exists, bounded inert snapshots may still replace
saturated control transport; they cannot reopen native admission. Successful
replacement advances that same owner to restoration-only phase and publishes
fresh current state; capacity and allocation retries preserve their ownership.
Mere queue backpressure never synthesizes `Input_Reset`.
The retirement sweep is bounded by the Session queue's configured fixed
capacity (currently 256 entries), performed only at a native failure or
replacement boundary, and introduces no second queue, allocation, global
source registry or additional per-event lock.

A live Session's **existing** periodic Display recovery task owns a separate
one-bit due obligation protected by its existing recovery mutex, rather than
enqueuing `Recovery_Tick` into the ordinary event FIFO. The task uses the same
Session queue's signal-only wakeup; the host consumes the pending bit while
updating the recovery dispatch epoch under a **single** mutex acquisition and
runs the pre-existing recovery transaction outside that lock before its
ordinary bounded FIFO processing. A full native-input FIFO cannot indefinitely
starve an admitted terminal recovery owner. Wakeup failures do not erase
the due bit, duplicate timeout notifications coalesce, and the ordinary FIFO
still receives a processing opportunity on each host turn. No new polling
task, global registry or retry authority is admitted.

Queue/Wakeup readiness is only a processing hint; durable ownership remains with the
subsystem that created the obligation. Targeted Window temporal/visual work uses fixed
generation-bearing Session state, maintenance uses its existing bounded pending/reschedule
state, and bootstrap requests one signal-only Session opportunity without manufacturing
a semantic event. DCTR snapshot publication retry remains one Session-local pending bit,
but retry is admitted only when the Display command consumer publishes the exact
capacity-return edge. That edge is a coalesced one-bit handoff, so a deep ordinary FIFO
cannot repeatedly rebuild an O(Window-count) snapshot and a blocked producer cannot
self-poll the Event Loop.

`Input_Reset` remains intentionally Session-wide because input-continuity loss is a
global semantic observation. It may traverse the current Z-order snapshot to retire
held interaction state, but widgets whose visible state changes publish their own exact
Window repaint obligations. Session therefore has no generic global visual event and no
visual Z-order fan-out path.

**Session event-dispatch scheduling** belongs to the application or embedding
host, not to Runtime/Session. A standalone application may create and run its
own event loop; an embedding host may provide serialized opportunities through
its loop or an explicit poll/pump. No particular event-loop implementation,
including `Clair.Event_Loop`, is required by the public Session contract.
Session dispatch does not self-pump when the host withholds opportunities.

**Guiyom-managed execution paths** are distinct from that application loop:
Display backend execution, Renderer workers, and Session-owned bounded work
progress admitted work under their respective owners and native executor
constraints. They neither own nor replace the application main loop.
**EBRA execution boundaries** are distinct from both scheduling and worker
identity: state, lifetime, concurrency, and transferred-command validity
govern logical-state access and Display-resource mutation. Command, snapshot,
Display, and resource-lifetime contracts remain unchanged across scheduling
arrangements; loop or worker identity alone never grants GUI authority.

`Guiyom.Session.Event_Source` is the target-selected adapter for integrating one
Session with a `Clair.Event_Loop.Context`. Descriptor-based targets register the
Session Queue descriptor directly. Windows registers the Queue's borrowed native
waitable HANDLE and rearms Clair's one-shot waitable source after each successful
Session processing opportunity. The adapter owns only its Event Loop source and
private adapter storage; it does not own the Session, Event Loop, or Wakeup handle.
It must be unregistered before either borrowed owner is finalized. This adapter is
a processing-opportunity mechanism only and does not transfer GUI authority to the
Event Loop.

A host using the descriptor-style `Session.register_event_sources` compatibility
surface shall serialize dispatch callbacks for one Session and shall not overlap
or recursively invoke the same Session dispatch flow. This is a per-Session
processing-flow condition, not a requirement that one named main loop or UI
thread own GUI authority. A host may use a poll, pump, timer, or another scheduling
mechanism provided it supplies serialized opportunities. Sequential stale or
duplicate opportunities are permitted and do not create work or authority. If the
host withholds opportunities, progress may be delayed; Guiyom does not self-spin
or transfer work ownership merely to compensate for host starvation.

Session.register_event_sources calls the registration callback synchronously with
an explicit caller registration_context. Guiyom does not store/interpret it or
derive it from Session user_data. The separate dispatch cookie is opaque: capture
and forward it unchanged to the supplied dispatcher, never reinterpret it as a
Session/host address. A callback can retain a host watch before raising/failing;
failure is not proof of no acquisition and does not implicitly finalize Session.
The host removes retained watches and quiesces callbacks before finalizing or
reinitializing the Session. One host-owned poll/pump can supply opportunities;
this API adds no loop/registry/owner. Public scalar aliases preserve exact provider
identity and the original failure domain.

Queue and channel notifications are readiness hints rather than work ownership.
A successful standalone Session control-command append signals an existing
Session Queue opportunity (without enqueuing a synthetic Widget event), because
the Session consumer publishes that command channel from its processing callback.
A resize or move request must not depend on an unrelated Widget invalidation to
make its already-owned control command progress. A wakeup failure is diagnosed
after command admission; it does not revoke ownership or fabricate command
completion.
Descriptor wakeup saturation remains a coalesced opportunity, and a failed initial
Queue wakeup does not leave newly queued work silently unscheduled. Descriptor
backends distinguish the wait endpoint from the signal endpoint even when one
kernel object implements both roles. Linux/FreeBSD/Android eventfd uses the same
descriptor for both roles; Darwin uses a nonblocking pipe with one read endpoint
and one write endpoint. A Darwin consume performs one bounded read rather than
draining until `EAGAIN`, so a continuously signaling producer cannot monopolize
one EBRA processing opportunity. Darwin suppresses descriptor-local `SIGPIPE`;
a widowed write therefore becomes an ordinary reported `EPIPE`, never
process-global termination.

Wakeup has three internal states: `Uninitialized`, `Ready`, and terminal
`Quarantined`. Native release is a one-shot ownership transition. Before
invoking a native close operation, impossible endpoint or handle structure is
an internal contract violation and enters `Quarantined`. Once close has been
invoked, Guiyom retires that numeric identity locally regardless of the reported
close status: a failed close remains the primary failure, but the same
descriptor or HANDLE value is never retried because the operating system may
already have released and reused it. A failed release also enters
`Quarantined`, which blocks signal, consume, native-handle publication, and
reinitialization. Higher-level cleanup continues for independently owned
resources while the Wakeup remains the narrowest quarantine owner.

`Guiyom.Wakeup` remains distinct from `Clair.Event_Loop.Notification` because
the latter binds a signaler to one registered Event Loop source lifetime.
Guiyom event and command queues must expose a waitable descriptor or HANDLE
independently of whether a Clair Event Loop owns the consuming execution
opportunity. This separation does not create work ownership: Wakeup remains an
EBRA readiness hint only.

A hard Session maintenance wakeup failure is diagnostic and does not leave a
false pending generation. Once Command Channel transfer is established,
notification failure does not revoke the transfer: consumer polling can recover
the command, and a delayed notification cannot consume it twice.

Command publication backpressure does not authorize Session polling. If the bounded
Command Channel ready slot is occupied, the producer records a bounded
ordinary-publication resume request and returns. A refused snapshot retains a
separate bounded capacity request: ordinary publication may clear only its own
request, while successful snapshot replacement resolves both publication waits.
The original consumer coalesces requested capacity return into one Session
resume edge. A failed wake retains Consumer-local notification state, not a new
capacity request. Its next real processing opportunity retries notification only
while that edge remains unconsumed; it must not recreate a consumed edge.
Consumer progress without a publication request or retained notification does
not wake Session. The existing Session queue owns only that readiness hint,
not the command or its retry ownership. Likewise, releasing a Z-order dispatch snapshot
removes only that reclamation blocker and creates a maintenance opportunity only when
deferred reclamation is actually ready. A clean snapshot release must not manufacture
new work.

A host serializes each Session's processing callbacks without overlap or reentry.
Those callbacks borrow Session state through their complete return, including
post-dispatch ownership settlement. Before completing Session teardown or
reinitialization, the host stops future dispatch and quiesces every admitted
callback; unregistering future readiness alone is insufficient. This borrowing
contract also applies to the target-selected Session Event Source adapter.

A processing opportunity does not authorize mutable-state access by itself.
Logical state requires its applicable concurrency boundary.  Native Display
resources are manipulated only inside the Display execution boundary.

A boundary crossing moves an immutable command, request, observation, snapshot,
handle, lease, or ownership-controlled object between execution boundaries.  It
is not a generic callback mechanism and does not authorize a borrowed mutable
object graph.

Display commands are consumed inside the Display execution boundary.  This model
does not require a particular command transport algorithm; the transport owns its
boundedness, replacement, transfer, acknowledgement, and reconciliation rules.

### Bounded blocking work

Each Session owns one lazy two-worker executor for explicitly retained internal
work. Outstanding work-item allocations plus reserved Window admission credits
never exceed ten. Rejected submission leaves ownership with the caller.
Callbacks and cancellation execute without the executor mutex or Widget LCBS;
subsystem publication reacquires and revalidates its own boundary.

A resumable item performs one bounded quantum and retains the same allocation
and credit for FIFO tail continuation. Ten pending slots guarantee continuation
capacity. A terminal item completes all callback access and resource cleanup,
then frees its empty transport and returns admission before the worker pool
publishes its completion. Transferred or settled completions contain no item or
credit. Twelve completion slots cover ten admissions and two callbacks that
publish after a drain; every admission drains already-published markers.
Exceptional return cannot undo an ownership transfer through parameter copyback.

Waiting Windows use credit fields on their existing fixed Visual target nodes,
under the executor mutex independently of targeted-queue fields. FIFO allocation
reserves real returned capacity before publishing an outside-lock Visual hint;
ordinary submitters cannot steal it. After the targeted queue lock is released,
an exact-identity claim moves a reservation to one synchronous processing frame.
The frame atomically converts its credit into admitted Work or returns it on
every stale, empty, failed-allocation or exceptional path. It never writes a
possibly reused target node. Generation replacement settles the old node first.
Normal notification batches are bounded by ten credits; terminal closure
cancels only the existing waiter list. Hints do not own or revoke obligations.
The Window-owned committed-selection obligation is defined in
`../widget-lifecycle.md`.

Shutdown closes admission before joining the executor. Accepted callbacks finish
their current quantum; unfinished continuations cancel outside executor locks.
Successful cancellation leaves resources empty, including after already-cleaned
failed work. A successfully cleaned callback failure returns its allocation and
publishes one coalesced failure notice; its later empty failure marker cannot
repeat that notice. Failed cancellation instead retains the exact allocation in
the existing ten-admission quarantine, closes the executor and notifies waiting
Windows to cancel their pending presentation. Other known-safe cleanup continues,
but uncertain release is never retried and Session storage cannot be released
with quarantined ownership. The original failure remains primary under the
common failure model. No additional executor, pool or polling loop is introduced.

### Text Editor staging ownership

Text Editor viewport and caret staging share ten fixed inline owner slots per
Editor. Admission reserves a slot under exact LCBS before provider acquisition;
all restage Work owns a captured slot before Session submission.
The restage seed is the single reservation carrier through Work, pending-node
replacement and claim; no parallel Work or node stage field owns the same slot.
Direct staging saturation returns `Resource_Limited` before replacing request or
publication authority. A Window-owned selection obligation may instead wait for
an actual slot return as defined in `../widget-lifecycle.md`. Concurrent
supersession remains supported within the same ten-slot bound. The slots add
neither workers nor another work queue, and do not allocate an owner for each
keystroke or rejected request.

A composition-bearing restage capture reserves one of these same slots under
exact LCBS before retaining composition. At full capacity, the existing seed
carries only scalar unresolved intent: a null stage has no composition pointer
or retain. The existing Window-owned obligation in `../widget-lifecycle.md`
waits for actual slot capacity. A captured seed owns its slot and borrows
composition provenance only from that slot; rendering cannot consume unresolved
demand.

Late capture validates the live Editor, original boundary target/generation,
request, viewport width/height and horizontal placement, full input authority,
optional document binding,
factory/Theme generations, Theme revision and text scale under exact LCBS.
Only then may an empty existing slot retain the current composition. Captured
seeds continue requiring their exact composition identity. Actual source
revision is checked before staging and by the existing final publication guard;
source I/O remains off LCBS. First/final staging preserve the origin visual
and input authority. Stale demand or retain saturation is terminal
for that demand; lowering a reference count does not supply a readiness event.
An invalid seed still settles any empty reservation. The transaction and focus
tails settle captured ownership on exceptional return and ordinary rejection.
Pending compositions remain within the same ten staging slots; unresolved
Editors add no historical composition retention or Session executor allocation.

Each limited owner keeps the temporary Layout, supplying Provider lease,
document hold, paragraph candidates and composition retain visible through
exceptional return. Cleanup is one-attempt. Destructive release is marked
uncertain before invocation; an uncertain Layout is not retried and its Provider
lease remains retained. Independent known cleanup continues, first-cause and
cleanup exceptions remain separate, and destructive `Storage_Error` is not
converted to ordinary allocation pressure. A failed post-publication cleanup does
not pretend that an already committed viewport or caret was rolled back.

Composition release has its own one-attempt marker so unrelated Layout or Provider
uncertainty cannot suppress known composition cleanup. A failed release preserves
the exact pointer only as inert failure identity: it is never dereferenced, reused
or released again. The existing slot and its reclamation barrier retain that
uncertainty even before Session accepts Work. Once slot settlement or transfer is
known, the Work transport may be released; it does not require a second Session
quarantine for Editor-owned resources. A seed also carries failed boundary
settlement across caller unwinding, preventing repeated cleanup from reacquiring
ambiguous LCBS authority. This containment does not authorize recovery of a
corrupted boundary or claim that its ordinary quarantine publication completed.

An uncertain slot and its Widget reclamation barrier remain in the Editor,
close new staging admission and block logical resource finalization. A clean
completion either transfers its still-occupied slot and exact retain to an
already-owned selection obligation, or settles its retain before
publishing reusable capacity. Deferred capture finishes while the returning
caller still owns the slot, before nonfallible transfer to the pending seed;
an exceptional capture cannot create two cleanup owners. A final same-LCBS
check closes publication that
raced retain settlement; any replacement retain is acquired under that existing
validated boundary before the slot can become free. Returned reserved capacity
cannot be stolen by a fresh caller. Transferred/freed caller pointers are cleared
by reference before fallible release tails; boundary settlement remains distinct
from outside-lock notification failure. Known-settled Work failure returns its
executor allocation after cleanup; ambiguous boundary/resource ownership retains
the existing quarantine instead. Window teardown uses the registered quiescence
waiter and parked-claim contract
in `../widget-lifecycle.md`; it retains the exact detached child and Runtime
authority, without polling blocked storage work. The same owner/failure rules
apply to synchronous staging and Session-executor staging. Deterministic tests
exercise saturation, supersession, direct and nested/reparented Window teardown,
early/late notifications, busy finalizers, and irreversible quarantine in isolated
processes.

### Window dismissal and active modality

Native close and Window.request_close use the same Window-owned request path.
Ada/C listeners run first; a True result consumes or cancels the request. An
unconsumed current request applies its creation-time Dismissal_Policy, default
Destroy_On_Close; Hide_On_Close retains the Window. Recursive/overlapping
requests coalesce while one callback dispatch is active. Callback retirement or
a changed visibility revision supersedes the old default action. Explicit
Window.destroy remains unconditional retirement. A terminal destroy claim
under LCBS prevents Show/Hide from crossing the claim-to-Registry handoff.
The Handle is non-owning and request_close does not clear copied facades.
Changed visibility retires held pointer and keyboard activation under LCBS,
without clearing the Window-local focus target. A delayed pre-hide key release
must not activate reused content after Show. The Window event-queue callback
admits ordinary key/button/motion/wheel and positive focus/hover ingress only
while logically visible and Alive, observed together under LCBS. Cancellation,
leave, Focus_Out and lifecycle/close events remain admitted. This is an admission
linearization point, not cancellation of callbacks admitted before concurrent
Hide; private direct Widget dispatch is not a native visibility authority.

Configured modality is separate from the active Session gate. Hidden configured-
modal Windows coexist; Show acquires the gate only if no other visible modal
owns it, and rejects a conflict before visibility/revision mutation. Hide releases
the gate but preserves configuration. The existing Z-to-Window LCBS transaction
commits visibility and gate effects coherently; a by-reference settlement receipt
preserves that pairing even if local pointer retirement raises after commit.
DCTR publication follows outside those locks. Postcommit publication/native
failure does not restore prior logical visibility or imply native success.
Modal input admission uses the active modal
identity, independently of Z-order position; it permits cancellation while
blocking ordinary pointer, wheel, key, and text input to underlying Windows.
This gate belongs to one Session and is independent of the immutable native
transient relationship. A parentless About can use the gate; a transient Window
can remain nonmodal. Neither option creates an AppKit modal loop, a process-wide
application gate or another Session/Runtime owner. A transient target's retirement
does not retire its independently owned Guiyom dependents. The native detach,
mapping and recovery obligations are specified in [Window size/control](window-size-control.md#transient-relationship-and-native-lifetime).

### XCB startup atom requests

WM atom initialization issues its fixed independent requests before collecting
replies. The connection owns pending replies through startup failure and existing
teardown. Completed atom values are published to the Display only after every
required reply succeeds; unsupported SYNC atom fields remain zero. This startup
batch adds no long-lived cache, worker or retry owner. Clipboard and XSettings
initialization retain their existing request paths.

### XCB repaint synchronization

The existing XCB backend executor serializes WM request observation and native
presentation. Each native counter retains at most one latest pending SYNC request,
including zero and repeated values. A valid frame's transfer precedes its counter
update; a successful existing frame flush consumes the pending obligation.
Frames without a new request do not repeat SetCounter. Flush failure preserves the
obligation under existing backend failure handling, without creating a retry
owner. Flush success means submission, not server or compositor completion.
Counter creation, retirement and creation rollback reset the obligation with the
counter's native lifetime; slot reuse does not inherit an old request.

### Cocoa host execution

Cocoa attaches each Display's existing DCTR notification descriptor to the process
main CFRunLoop. The attachment borrows the Display and descriptor; Session retains
transport ownership. One callback consumes at most 64 control commands, then services
committed presents and retained Window observations. Remaining commands rearm the same
notification. There is no Cocoa polling task, second command queue, or Guiyom global
application owner. AppKit event routing and native Window creation, presentation, and
destruction execute on the main thread. This native affinity does not grant LCBS
logical-state authority.

The demo/test executable builds use `run_standalone` under `tools/standalone`.
It services AppKit on the process main thread while one scoped Ada task runs the
body; other targets call the body directly. It is not part of the Guiyom library
or SDK. The body finalizes its Sessions before returning; task completion precedes
release of the stop source and exception propagation. An embedding host supplies
its own native execution opportunities. Premature native-loop termination remains
a failure; executable support continues servicing the existing main-run-loop
sources until the body returns so teardown can complete.

`Activate` show and explicit active-focus requests ask both the native Window
and the application to activate. `No_Activate` show and restacking do not request
application activation. OS policy may deny a request; only native focus
observations establish observed Window focus.

Cocoa attachment and native teardown are serialized on the host main executor. A host
must continue native dispatch while another execution flow performs blocking Session
lifecycle operations; it must not block the native executor waiting for those flows.
The Display Provider's nonblocking `validate_session_teardown_context` guard rejects
main-thread Session finalization before teardown admission or recovery waits. The Runtime
lease pins that exact Provider even during Display replacement. Detaching the source
precedes main-thread resource-pool destruction and release of borrowed Session storage.
Native Window callbacks carry the exact Display and generational Window handle, and are
cleared before native close. Expected retired handles are rejected; callback failures
become sticky owner-local terminal failures and stop further Display service.

Native resize/backing observations use the existing Window-resource event slots: one
latest resize per exact Window, ordered after realization. Queue pressure retains this
state until Session capacity returns. Bounded delivery rotates through resource slots
so a busy Window cannot indefinitely displace other resize/redraw work.

Cocoa content views publish immutable pointer, scroll, key, focus, cancellation, and
close observations to their exact Display/Window. AppKit content points are
normalized to top-left logical coordinates without applying backing scale again.
The `Events.Mouse_Wheel_Event` unit distinguishes line counts from logical
distance; native fractional remainders stay with the content view. Key observations
use the model schemas in `Guiyom.Events`; text/IME ingress remains separate.

Cocoa retains at most 256 input observations and native key carriers per Display.
Each retained key admits at most 4,096 UTF-16 units in each of its two native
strings (at most 4 MiB string data across the FIFO, plus native object overhead).
Callbacks only append/coalesce and signal the existing DCTR wakeup; they never
recursively consume the FIFO. At most one transferred observation awaits Session
dispatch completion. A Queue-owned
FIFO delivery identity records that completion independently of event recovery
causality; it grants no Widget or editor authority. Before interpreting a key
press, one Display-owned handoff obtains editor readiness at a Session opportunity.
An unfinished caret operation reports `Text_Input.Pending` and supplies no editing
authority. Its Session-owned worker signals the existing Session wakeup after
semantic completion, outside LCBS, independently of visibility or painting. Pending
dependent input stays in the same native FIFO; no callback waits or self-polls.
Key releases, pointer and focus observations do not themselves await editor work.
Native modifier changes use the same retained-key readiness path for AppKit input
services, then retire without a public key event or Session dispatch receipt;
aggregate modifier flags do not establish an individual key's direction.
The native text transaction/projection contract is owned by
`../roadmaps/text-input-contract.md` section 5.3. Native interpretation occurs once;
Session queue pressure cannot replay it. A consumed key still reaches listeners,
with its Widget default action suppressed.
Native close uses the common Window dismissal contract above.
Loss of native key-window status cancels pointer capture before publishing focus
loss, without inventing key releases. Container cancellation detaches and visits
only the captured child chain. Native Input_Reset prepares that chain and the
focused keyboard owner before either notification; exact retirement tickets keep
reentrant new input and popup publications current. The original reset event is
preserved, without synthesizing Key_Cancel. The ownership and failure contract is
in `../widget-lifecycle.md` (Pointer capture authority and routing).



## 8. Subsystem separation

Theme Definition and Revision are Window-owned logical state under the effective
LCBS boundary.  They are not Runtime, Provider, Rendering Profile, or Display state.
The complete contract is in `theme-model.md`.

Core typography boundaries use Guiyom-defined values.  Native paragraph types,
vendor enums, and concrete layout state remain inside the Text Layout Provider.

Renderer and Display consume committed immutable state.  They do not traverse the
live Widget tree, perform Provider discovery, or read live Theme state.

## 9. Safety, failure, and concurrency

The following conditions hold independently of loop ownership:

- logical state access uses the applicable concurrency boundary;
- rendering consumes committed immutable snapshots;
- native Display resources are changed only in the Display execution boundary;
- cross-boundary resources use validated identities, generations, handles,
  leases, or ownership tokens;
- logical invalidation, native retirement, and physical reclamation remain
  distinct where their completion times differ;
- a Session cannot outlive the Runtime generation represented by its lease; and
- stale or duplicate lease release cannot corrupt the current generation.

Internal lifecycle, ownership, identity, and compatibility violations follow
`failure-model.md`.  They are not converted into retryable external failures or
successful no-ops.  External Provider acquisition failure performs reverse-order
rollback and preserves the original failure.

Runtime synchronization covers lifecycle, configuration publication, generation,
and Session-lease accounting.  Provider lifecycle synchronization remains
owner-local.  Neither belongs to rendering, layout, event, resource, or Display
command hot paths.  The font-cache exception shall not serialize unrelated GUI
work.

## About's internal pre-publication composition

The repository-internal Window.Construction entry reuses the ordinary logical
Window construction transaction. After Registry attachment and factory binding,
it synchronously composes the real owned About tree and computes its initial
size before the one immutable Create_Window publication. It exposes no Handle
to the callback, creates no hidden native Window and performs no corrective
post-show resize. Window.Construction and Box.Planning remain excluded from the
Ada SDK; this is not a public generic builder.

The construction Registry retain protects the Window and its existing durable
candidate slots through capture, off-LCBS preparation, revalidation, resource
adoption and settlement. Ordinary failure preserves the first cause and transfers
attached storage through existing abort-to-Retiring maintenance. Ambiguous
candidate settlement remains owned and cannot be retried or unbind its factory.
Every retirement cleanup step first rejects unfinished/quarantined prepared
ownership before focus, child destruction or phase progress. Terminal failure
preserves the Registry retirement retain and durable candidate owner.

If LCBS/root ownership itself is uncertain, the exact Registry construction is
marked Quarantined, active-constructor ownership ends, and its physical storage
and retain remain owned. This record performs no callback, wake, release or
DR/WF wait. A transient-parent call lease is scalar-moved into the failed child
before the outer constructor unwinds; parent call count and physical retain are
unchanged. The moved-from caller does not release it. This is terminal retained
ownership, not successful cleanup or a recoverable retry path.

## Private initial-menu ownership transfer

The SDK-excluded Menu_View.Construction attachment boundary admits only a fresh
standalone flat root and the exact Alive unpublished Window's active initial composition
on its owning task. Preflight rejection leaves the caller's root unchanged. After the
existing live hold is retained, clearing the caller's root is the irreversible ownership
receipt: fallible child attachment and hold settlement remain owned by the Window or its
existing quarantine receipt.

The consuming root formal and every forwarding formal must be explicitly `aliased in out
Menu_View_Access`, with aliased actual pointer slots. Access types are otherwise
by-copy: clearing an ordinary in-out formal does not clear its caller's slot on
exceptional return. Explicit aliasing guarantees reference passing, including the
exceptional path ([Ada RM
6.2](https://docs.adacore.com/live/wave/arm22/html/arm22/arm22-6-2.html)), without
introducing another owner type, allocation or lifetime counter. Existing original-error
precedence and terminal retained quarantine remain unchanged; a cleared slot is not
proof of reclamation.

C2c's earlier ordinary in-out declaration did not uphold this exceptional receipt. The
isolated C2j-0 repair corrects that transport contract before any finite-scroll
extraction. The Debug negative baseline fails; the repaired receipt passes the same
oracle in Debug and Release. The C2j-0 roadmap checkpoint records the 34-receipt frozen
acceptance and separate negative baseline. A direct lock-free scalar
Window_Impl predicate, observed through Window.Tester with independently retained root
and owner storage, checks the actual quarantine facts without post-failure LCBS or
refcount operations. This observer does not authorize cleanup or retry of uncertain
ownership. Historical successful attachment and ordinary compose rollback did not prove
this failure path. The deliberately failing extra Probe subtree is never measured or
shown; it is not valid menu layout. This boundary adds no public API or native
menu/focus capability.


## Private exact finite Scroll initial construction

C2j reuses the existing ownership and measured-content transaction for an exact
finite flat Scroll menu. The C2j roadmap checkpoint records 44 frozen matching-input
receipts validating this bounded generic increment. This contract does not admit
a new public SDK, native role, borrowed capability or mutable sizing policy.

`Menu_View.Construction.create_flat_scroll_root(model, client_extent)` returns a
fresh detached noncompact flat root owning the existing Snapshot/Actions and
Scroll_Area -> Scroll_Viewport -> Scroll_Content topology. Positive finite extent
is stored through the existing root-bound field; Submenu is refused. The matching
`attach_initial_scroll` checks exact Window initial phase/task/lifecycle, empty
owner, root tag/fresh topology, and argument/stored extent equality before
retaining or transferring. Its root formal and all forwarding formals are
explicitly aliased in-out. Preflight preserves caller ownership; clear-before-add
transfers the cleanup obligation to the existing Window owner/quarantine, never
to an exceptional caller-side retry.

After known attachment and hold settlement, one parent-private shared preparation
routine performs its preflight/count validation, allocates the bounded
Measurement_Plan, then acquires/captures existing layout/theme/scale inputs and
invokes existing Window candidate preparation/revalidation.
Provider work remains outside LCBS. The extracted plan contains borrowed
identities/scalars; provider resources remain in Window-owned durable candidates.
Plan allocation now occurs after root transfer, unlike the previous public
measured path's pre-attachment allocation. An allocation exception is therefore
constructor-owned cleanup; neither direct allocation fault injection nor a plan
allocation counter is supplied by this increment. Existing public maximum-based
attachment ordering outside this extracted preparation and exception translation
remain intact.

The internal extent rule is either Within_Maximum or Exact_Client. Maximum mode
retains public Reject/Compact/Scroll formulas. Exact mode is only the initial
flat Scroll path: each of the existing four scrollbar candidates starts with the
exact requested client, derives its positive viewport and consistent bar
necessity, and checks full-row/chrome minimum without silently enlarging or
shrinking the client. The selected exact geometry feeds numeric chrome, row
surplus and row admission before strict layout/hook publication.

The constructor owns the final extent check. Only after compose_initial returns
(and an ordinary Size in-out formal has copied back) can Window compare its
strict_root_extent with initial_client_size. If strict panes are active and these
differ, it raises Program_Error with `Window: strict initial content extent differs from client size`
before native Create publication. This covers either mismatch direction and
applies to existing strict measured/Compact roots too; non-strict About is not
changed. It is a known post-transfer failure, so root remains null and ordinary
construction rollback owns cleanup. Reading the owner size inside the callback
would not establish this invariant.

Prepared hooks publish only after assembled numeric admission/currentness. A
later unlock or candidate-settlement exception may leave hooks on an unpublished
construction-owned or quarantined Window; there is no promise of individual hook
rollback or retry authority. Existing retained-quarantine and first-cause rules
remain in force. This shared Ada implementation adds no Renderer/event-loop owner,
C shim, Nimf-specific interface or new general construction framework.
