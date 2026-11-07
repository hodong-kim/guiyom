# Widget Lifecycle

Status: normative Widget and Window lifetime contract.

## 1. Scope

Guiyom separates:

1. logical finalization of a Widget object; and
2. physical reclamation of its storage.

A Widget may be logically dead while its storage remains pinned by dispatch,
traversal, boundary, snapshot, or deferred-reclamation obligations.  Logical
finalization, native retirement, and physical reclamation shall not be collapsed
into one operation.

## 2. Lifecycle

A Widget lifecycle is represented by `Guiyom.Protocol.Widget_Lifecycle`.

```text
Alive
  -> Destroying
  -> Destroyed
```

The following rules apply:

- a Widget enters `Destroying` at most once;
- duplicate or reentrant finalization never replays the currently active phase;
- lifecycle transitions occur under the applicable Widget boundary;
- `Destroyed` means logical cleanup completed, not that storage was freed; and
- a destroyed Widget is not reactivated or reinserted into an ownership graph.

## 3. Logical finalization

Finalization performs the following ownership transition:

```text
enter Destroying
  -> detach from parent ownership
  -> clear transient interaction state
  -> invoke derived on_destroying hooks
  -> finalize owned children
  -> require admitted resource work to be quiescent
  -> invoke derived on_finalize_owned_resources hooks
  -> commit Destroyed
```

`finalize` is the class-wide lifecycle NVI and owns this ordering.  Derived
Widgets do not replace the finalization entry point.  A derived Widget overrides
`on_destroying` only when it must detach cross-references or retiring interaction
state before child finalization, and overrides `on_finalize_owned_resources` to
release remaining owned resources after its children are logically finalized.
Both hooks run only after `Alive` admission has closed.  A hook that extends an
inherited hook preserves the parent hook exactly once; it does not call
`finalize` recursively.

This split removes the former finalization-frame lifetime workaround: a resource
needed by descendants remains owned through child finalization and is released
from the post-child hook.

Logical finalization is resumable.  The Widget records the first incomplete
internal finalization phase.  If a derived hook or child finalization raises, the
Widget remains `Destroying`; a later `finalize` or ownership-aware `destroy`
resumes that phase without replaying phases that already completed.  Only one
finalizer executes a phase at a time.  A hook that fails after taking an owned
resource out of the Widget restores every still-owned resource before propagating
the failure, so retry never depends on a lost local snapshot.

Internal resource owners may override the private readiness check before
`on_finalize_owned_resources`. A false result leaves
`Destroy_Resources_Pending` unchanged and returns without waiting under LCBS or
releasing dependencies. Ordinary active work is not an ownership failure.
Quarantined resources instead report their core failure and never authorize
automatic destructive retry.

Label's and Text_Field's active/pending Layout slots and Tab_View's header
Layout entries preserve their exact factory, recorded pointer and a bounded failure flag after
ambiguous destruction. The pointer may refer to consumed storage; it is not
dereferenced, reused or destructively retried. Operations requiring that slot,
including factory changes, reject quarantine. Independent known resources may
still be cleaned, but quarantine cannot count as completed finalization or
permit supplying-owner release. Resource-free logical queries remain subject
to their normal live-admission contract.

Generic Widget and Window teardown share one bounded child step. The parent
retains the exact detached child in `destroy_child_hold` until that child's
logical destruction completes. An executing finalizer owned by another caller
is generic pending work; it does not imply a registered progress notification.
Only a child with the exact installed cleanup waiter can report registered
waiting. Nested parents propagate that waiter through their durable child hold.
Parent waiter values are captured under the parent LCBS before detachment.
Registration proof propagates that captured value, not a possibly newer parent
input token; a changed claim cannot manufacture a progress obligation.

A directly destroyed child can remain attached and `Destroying` if its
fallible detach preparation fails before the ownership commit. The parent's
bounded child step leaves that exact child attached and reports pending, rather
than trying to acquire an ordinary live retain on a non-Alive child or claiming
its original caller's retry obligation. The direct caller can resume child
finalization; only that structural detach path may pin a still-`Destroying`
parent to complete the relationship commit. Ordinary `retain_live` and
`get_parent_retained` continue to reject a `Destroying` parent.
Once the child has detached, an explicit parent finalization/destroy retry can
complete the remaining children. This unregistered pending work creates no
synthetic waiter or busy retry loop.

Finalization shall not:

- restart Widget activity;
- perform operations requiring an `Alive` Widget;
- physically reclaim object storage; or
- hide an ownership failure by reporting successful cleanup.

A no-op lifecycle-hook override that only calls the inherited hook should be omitted.

## 4. Ownership-aware destruction

The access-based `Guiyom.Widget.destroy` operation and typed wrappers manage heap
ownership.

They:

- finalize or resume the Widget when logical finalization is still required;
- do not replay completed finalization phases or run finalization after
  `Destroyed`;
- reclaim storage only when reclamation barriers permit it;
- preserve the caller's owning access while another finalizer owns execution or
  an interrupted logical finalization still requires retry; and
- clear the caller's owning access only after logical destruction completes or
  ownership is explicitly transferred to the Window/Session deferred-reclaim
  path.

Calling `finalize` does not transfer or consume heap ownership.  Calling
`destroy` does not bypass outstanding storage pins.

The raw access-based destruction and live-reference release APIs provide no
exceptional consumption receipt. A propagated exception alone does not prove
whether ownership was retained or consumed; a remaining raw pointer therefore
never authorizes retry or dereference. Owners requiring exact exceptional
settlement use a stable consuming receipt at their actual transfer boundary.

## 5. Parent-child ownership

Parent Widgets own their child Widgets.

- Parent finalization finalizes all descendants exactly once.
- Child finalization detaches the child from parent ownership.
- A child shall not finalize or destroy its parent.
- Parent-owned child storage is reclaimed through the parent ownership path or
  deferred Widget reclamation.

For base-vector attachment, specialized admission is checked before detaching
an existing parent and again under the receiving container's exact boundary,
before publishing any child-vector or relationship metadata. Off-lock resource
preparation and synchronous completion may reenter and change admission between
these checks. The admission hook is side-effect-free: no topology mutation,
external callbacks or resource cleanup. A rejected final admission preserves
intervening committed changes; it does not roll them back or retry attachment.
This is not a whole-reparenting or whole-subtree atomicity guarantee.

For base-vector children, private detach preparation runs while the old
parent/boundary is still published. `prepare_child_detachment_locked` performs
fallible resource cleanup and input retirement without consuming relationship
metadata or admission tokens. It may invalidate derived caches. Factory,
image-binding and boundary transition work then completes before
`on_child_detached_locked` commits parent metadata and the base operation
removes the child-vector entry and transfers capture, with both old and new
authorities still held. The final hook performs no fallible cleanup or input
callbacks. Failure before this commit preserves parent ownership and Tab_View
page order and selection; accepted input retirement and derived-cache
invalidation need not be undone.

After commit, focus completion, image-resource cleanup, invalidation and
selection callbacks may still fail; their failure does not imply detach
rollback. Window overlays keep their separate retained cleanup obligation and
use the direct parent transition without child-vector hooks. Direct child
finalization releases its temporary parent retain on failure as well as
success, preserving the first failure.

Typography layouts and other helper objects are not child Widgets merely because
a Widget owns them.  Their exact creating owner or factory remains responsible
for destruction.

### 5.1 Private standalone-menu initial attachment

The SDK-excluded `Menu_View.Construction.attach_initial` is a construction-only
transfer to the exact unpublished Window, not an ordinary reparenting API.
The Window must be Alive, in its active initial-composition phase on the current
owning task, without a published Handle, with its prepared runtime/typography
authority and no busy or uncertain preparation/child-hold state. The Window
must have no children. The caller exclusively owns a fresh exact built-in
standalone flat root: Alive, detached, unlocked, noncompact and Reject_Overflow.
Preflight failure leaves that root with the caller and performs no attachment.

After successful preflight, one explicit live hold protects the root through
`add_child` and its return. The caller's root access is cleared before entering
that potentially transferring boundary. Success leaves tree ownership with the
Window and settles the extra hold once. If attachment raises, its existing
initial-child quarantine retains the exact hold and Window obligation even if
attachment may already have committed. No parent probe, inferred rollback or
second release is authorized. If hold settlement raises, the consuming hold
receipt distinguishes a remaining hold from an already-consumed one; the former
is transferred to initial-child quarantine and the latter quarantines the
Window construction without releasing it again. The original failure remains
primary. Ordinary attached cleanup belongs to Window construction rollback;
uncertainty remains terminal retained ownership, not a cleanup-success claim.

The detached factory's Snapshot/Action ownership is independent of the source
model and follows ordinary Menu_View destruction. These rules add no model,
selection, host connection or native retirement owner and do not change public
Window factory or general Widget attachment contracts.

## 6. Deferred physical reclamation

`destroy` may finish logical finalization and clear the caller access while
`Widget_GC` retains physical storage for later reclamation.

Short-lived liveness retains protect storage used by traversal, hit testing,
event dispatch, focus and hover routing, overlays, and snapshots.

- `retain_live` is a storage-liveness barrier, not ownership reference counting.
- It succeeds only for a live Widget.
- A successful retain is released exactly once on normal and exceptional paths.
- A Widget with an outstanding retain is not physically reclaimed.
- A long-lived structure storing a Widget pointer owns a matching retain or
  clears the pointer before the referenced Widget can be detached.
- Session finalization does not discard a Widget GC queue that still owns reclaim
  authority.

Widget GC advances through bounded Session maintenance opportunities.

The existing Session GC owner retains pending entries, the unvisited processing
batch, and one current work item across failures. One drain owns that current
item; nested or concurrent drains are rejected. Outstanding-work accounting
includes its callback/free tail even after its reclaim hold was consumed, and
quiescence additionally requires no active drain or fault. Queue append publishes
the transfer receipt before wakeup or diagnostic work. Requeue transfers the
same hold; it neither abandons an accepted entry nor creates a second hold.

An unconsumed current failure remains faulted and blocks that drain without
implicit retry. A consumed or transferred current item is cleared despite a
later error; never-attempted entries remain owned. This does not override the
existing Session maintenance/teardown quarantine policy. Physical-reclaim and
abandonment receipts are settled before fallible completion; exceptional raw
access-formal copy-back is never used as evidence of consumption.

This contract applies only to Widget object storage.  Renderer-visible resources
use `architecture/render-resource-ownership.md`; their lifetime shall not depend
on a Widget GC tick or Widget storage lifetime.

### 6.1 Scroll observer ownership

A Scroll subscription owns one fixed-slot live hold. Each admitted notification
owns a separate in-flight ticket; the notification batch owns an internal state
share. Neither takes a second Widget retain. The ticket is consumed at the in-flight decrement.
A retiring slot becomes exclusively Releasing before its hold is returned
outside the Scroll mutex. No registration may reuse that slot during release.
The live-hold receipt is cleared at the actual reference decrement, before
fallible reclamation. A late failure therefore cannot repeat either completion.

The last live-reference return first reserves its successor reclamation owner.
Session queue transfer is recorded at the actual append, before wakeup or
diagnostic work. A failure before transfer preserves the live hold and releases
only an unpublished reservation. A failure after transfer preserves the queue
entry and its exact reclaim hold. Unexpected unconsumed observer failures remain
Faulted in their original slot and are not automatically retried. Independent
slots still receive cleanup, with the first error preserved.

Scroll.close_observers permanently closes new subscription and notification
admission and retires all current subscriptions. Completed requires every slot
empty and every in-flight ticket consumed. Pending keeps the Context/Lease owner
alive; it never waits for the callback that invoked destruction. Existing value
snapshots and movements remain usable after close. A value mutation committed
before notification failure is not rolled back or replayed.

List_View and Scroll_Viewport close their complete owned Contexts during logical
teardown. Their resource-readiness check preserves physical Context fields until
all observer obligations settle. Scroll_Bar retires only its own subscription to
a borrowed Context and preserves its lease until that subscription is detached.
An inactive Bar lease is already detached, including partial construction.

The final Context/Lease value-handle release requires observer-free state and
performs no Widget cleanup. Standalone owners explicitly detach or close before
that release. Non-last release may leave surviving leases fully usable. An
internal notification share does not waive this last-value-handle precondition.
Violating it is a diagnosed contract error that prevents unsafe free, not a
retry owner supplied by a disappearing automatic finalizer.

## 7. Window native lifecycle

### 7.1 Native realization

`Window_Realized` means that native surface creation has completed for the
current Window handle generation.  It does not mean that the native surface is
mapped, visible, focused, configured for presentation, or presentation-ready.

A Display backend originates realization from its successful native-creation
boundary.  Window-manager or compositor mapping notifications may be observed
independently but do not define realization.  Snapshot recovery that recreates
a missing native resource uses the same realization meaning as normal
creation.

Native creation completion is a lifecycle fact and shall not be lost solely
because the bounded Session event queue is temporarily full.  If direct
delivery of `Window_Realized` cannot enter the queue, the Display retains the
event in the existing Window resource-local bounded pending slot.  Realization
and redraw use independent pending slots so redraw coalescing cannot overwrite
native-creation completion.

Retry ownership remains on the Display side.  When Session dispatch actually
dequeues events and therefore makes queue capacity available, Session only
rearms the Display execution boundary; it does not deliver the retained
lifecycle event itself.  Display retry processes a bounded batch and gives
realization priority over redraw work.  If the queue saturates again, retry
returns the undelivered work to the resource-local slots and waits for later
Session dequeue progress rather than polling or self-spinning.

The resource slot and generated Window handle remain the authority for pending
delivery.  Retirement or generation replacement prevents stale deferred work
from being retained for the retired resource, and Session native routing
rejects stale generated identities before logical Window dispatch.  Session
shutdown does not introduce a separate retry owner or unbounded lifecycle
queue.

### 7.2 Reclamation

A Window is a Widget subtype and has no independent physical-reclamation
authority.

Window destruction may unregister Z-order state, clear modal state, invalidate
native identity, and submit native destruction.  Those are logical or native
retirement operations.  Storage reclamation still follows the Widget barriers in
this document.

An active Z-order dispatch snapshot blocks Window storage reclamation.  Releasing
that snapshot removes only that blocker; all other Widget reclamation conditions
must still hold.

## 8. Boundary Lease storage pins

A cached boundary target is a lifetime-owning publication, not a raw pointer
hint.  It identifies a nonzero target generation and owns one publication
reference in the target-local lifetime control.

A Boundary Lease acquires an independent target-generation pin before entering
the target recursive mutex.  Reparenting may replace later publications but does
not change the target and generation already owned by an acquiring or active
lease.

Physical reclamation requires all of the following:

- the target is logically destroyed and marked `Retiring`;
- no cached publication references the target generation;
- no acquiring or active Boundary Lease owns a target pin; and
- exactly one reclaim owner, Session GC entry, or final releaser owns the
  completing reclaim hold.

Release order is target-lock release followed by the matching generation unpin.
The pin protects storage across that interval.

The complete boundary acquisition contract is defined in
`protocol/boundary-target-lifetime.md`.

## 9. Window facade and dispatch lifetime

`Guiyom.Widget.Window.Handle` is a non-owning value facade containing a borrowed
Session reference and a Session-local generational identity.  The Registry owns
the Window object and its retirement retain.

Session finalization makes all Window identities stale.  A copied Handle does not
keep Session storage alive.

Native routing stores Window identity rather than a Widget address.  Before
object dereference, native event handling acquires a Registry dispatch lease.
That lease spans default handling, public callbacks, base dispatch, and listener
exit so callback self-destruction cannot reclaim the dispatcher tail.

## 10. Native retirement authority

The Z queue owns scheduling tickets, not Window storage.  Each re-defer receives
a fresh schedule identity.  Pending terminal-destroy work remains durable until
native destroy-command authority transfers to the control channel.

Delivery may repeat, but exact backend retirement is idempotent. A successful
transfer of a Destroy command to DCTR does not prove EBRA consumption: the
unconsumed command may be replaced by a newer complete snapshot. Session
therefore retains the highest transferred retirement generation and revision
per native resource slot in one fixed-capacity watermark array. The existing
pending-terminal table retains still-untransferred obligations. Replacement
Displays preload the highest watermark across both sources before command
consumption or snapshot reconciliation. This Session-local scalar history is
reset only with its Window Registry generation; neither a second queue nor
unbounded retirement history is required. Generation zero and generation wrap
are forbidden; a slot retired at its last generation remains exhausted.

## 11. Session finalization and maintenance

Normal Session finalization changes the Window Registry from `Open` to `Closing`
before checking Window ownership. The terminal-native Retire_Only path is
qualified separately below.

- Live or constructing Windows and active call leases are retryable pre-commit
  blockers in normal finalization. Admission returns to `Open` only when
  terminal-native admission has not already closed.
- Unknown release ownership or cleanup quarantine is fatal.  The Session enters
  `Quarantined`; new leases, cleanup, reclaim, and slot reuse remain disabled.
- An ownership-ambiguous release is never retried.

Ownerless terminal-destroy publication holds a Registry-lifecycle operation
permit from admission through publication.  A normal pre-commit treats an active
permit as retryable.  Fatal quarantine closes admission and waits for issued
permits before stabilizing Display recovery.

After the stop gate commits, one maintenance executor processes at most 64
ordinary cleanup, deferred-reclaim, or pending terminal-destroy items per
opportunity.  Unfinished entries retain their exact slot, generation, claim, and
schedule authority. Runnable work uses the existing coalesced maintenance wake.

A cleanup step waiting for admitted resource work parks as
`Waiting_For_Progress` in its existing Registry entry, outside the runnable
cleanup queue. It remains outstanding for shutdown and cannot be mistaken for
quiescence. The one-shot waiter contains the Session endpoint, exact Window
identity, existing cleanup claim id, and fixed internal notifier; it creates no
new queue, task, or generation domain. Registration occurs under the same Widget
LCBS check that observes active resource work. The last settling owner notifies
outside LCBS after releasing dependencies and its Widget retain; it never
accesses that Widget afterward. Uncertain settlement also wakes the parked
owner once so the next readiness check reports terminal quarantine.

A per-claim latch covers completion before the cleanup callback has returned.
That early notification re-enqueues the existing obligation instead of parking;
notification after parking removes the wait and enqueues once. Duplicate or
mismatched claim/identity notifications cannot create work. Notification holds
the existing terminal-authority operation permit through queue insertion and
the complete post-lock maintenance wake. A failure publishes Registry quarantine
before dropping that permit, then enters Session quarantine without waiting for
its own operation count. Active notifications count as pending shutdown work but
do not themselves rearm maintenance. Shutdown with parked work retains its
Closing step and Runtime lease until a later explicit continuation can progress.

Existing call leases and Z snapshot tokens may return exactly once after new
admission closes. In normal finalization, control ingress remains open until
Registry, Z, and pending terminal authority are quiescent.

Before normal finalization releases Display instance storage:

- Display diagnostics are staged in Session-owned storage;
- Window maintenance and pending wakeups reach zero; and
- Widget GC is flushed without discarding reclaim holds.

Retire_Only terminal-native failure follows
[Runtime's terminal admission contract](architecture/runtime-model.md#terminal-native-admission-without-replacement).
It closes new native/control/render admission while existing call leases and
logical Window retirement remain owned. Native_Stopping completes the validated
native release transaction before local terminal-destroy settlement is permitted
in Native_Stopped; a missing Display pointer or Unknown outcome is not that proof.
A blocked finalize does not reopen terminal admission. The same existing Registry,
GC and lifetime owners retain logical cleanup obligations until they settle.

Guiyom-owned tasks stop cooperatively and are joined.  Asynchronous task abort or
ATC across Guiyom lifecycle operations is unsupported.

## 12. Attachment boundaries

Window Theme observation and Typography Layout Factory binding are independent
attachment properties.  Neither property changes Widget ownership or supplies a
storage-reclamation retain.

Theme mutation, cache invalidation, and attachment semantics are owned by
`architecture/theme-model.md`.  Provider and factory binding are owned by
`architecture/runtime-model.md`.

## 13. Failure and validation

Internal lifecycle, wrong-owner, duplicate-release, stale-generation, and
impossible-state failures follow `architecture/failure-model.md`.  They are not
converted into successful no-ops or ordinary external failures.

Measure and Arrange recheck logical lifetime after a successful virtual hook.
If that hook closes Alive admission, the receiver's new measurement or geometry
is not published. A throwing hook is not replayed. Earlier child publications
are not rolled back: this is a receiver publication boundary, not whole-subtree
atomicity. This terminal-lifetime check does not replace exact parent/boundary
and immutable input-version validation required by prepared layout.

### 13.1 Bounded prepared Label roots

The prepared path admits a Window with exact built-in Label, Text_Field, Button,
Check_Box, Radio_Button, Switch, Hyperlink, Image_Button, childless Progress_Bar,
childless Scroll_Bar, childless Image or
collapsed Combo_Box controls, exact
Row/Column groups
of those controls, or Form children whose cells are those controls or one such
Row/Column group. One exact Grid directly under Window is supported only when
it is the sole Window child, with six exact Buttons occupying all unspanned
positions in a 2x3 topology, each owning exactly one exact Label. This consumes
13 of the 256 descendant slots, including hidden children; no nesting of
Grid with Form, Row/Column, Scroll or another Grid is admitted.
Each text composite's sole owned exact Label, or an Image_Button's sole
owned exact Image, is a separate descendant, including when
hidden. An exact Frame directly under Window, or under one exact Row/Column
directly owned by Window, directly in either Form cell role, or under one exact
Row/Column occupying either Form cell role, may instead have zero children or one
exact childless Label. Frame and its optional child each consume one descendant,
including when hidden. Frame nesting and other Frame child types remain outside
this prepared topology.
Every node, including hidden nodes, shares the root LCBS and unchanged construction-runtime
text factory. Admission counts at most 256 descendants, excluding the Window;
there is no recursive container engine. Prepared Form row storage is separately
bounded to 256 slots, without changing its public 4,096-row limit. The existing
Window call lease owns the
factory lifetime. Over-budget trees, a rebound external factory, custom/derived
Widget, nested boundary, other container nesting or overlay select the explicit
whole-root legacy path. This is not a public attachment limit or a per-Widget
fallback inside a prepared transaction.

The admitted direct Grid snapshots six ordered placements, track weights,
gap, padding, visibility and revisions under root LCBS. Its Button/Label
preparation and Grid measurement/assignment run outside LCBS using the
shared value-only Grid solver; the Window revalidates the whole tree and
every staged Button/Label under the same root LCBS before publishing any
geometry or presentation. Stale candidates release their resources without
partially committing children, and cached Grid presentation is usable only
after fresh whole-tree eligibility and nested cache validation.

An exact Window -> Scroll_Viewport (Constrained/Scrollable) -> Column ->
2x3 Grid -> Buttons/owned Labels topology, optionally with one preceding
visible direct title Label, has a bounded prepared root. The Viewport
candidate owns its Viewport and Column holds; nested Grid and optional title
candidates exclusively own their own descendant holds/resources, without
duplicate leaf ownership. The root LCBS and task-affine paired Scroll guard
remain held across final Widget/Scroll publication after retained-node,
Theme, generation, child-order/revision, staged resource and axis ABA checks.
Checked measurement, allocation and Provider work precede publication off
LCBS; nested settlement follows both locks. Uncertain late
publication/cleanup quarantines Window rather than fabricating retry.
The exact paint-cache witness checks title, Grid and Scroll revisions;
clipping remains owned by Scroll_Viewport drawing. Other sibling orders,
hidden titles, generic/nested Scroll and the mixed Demo stay whole-root
legacy.

A Window owns at most one active pass. Its bounded pre-capture structural
admission shares one root-generation, parent, factory, and 256-node budget
check for direct and Form-owned Row/Column/Frame children and direct or
Scroll-owned Grid Button/Label children, including hidden descendants.
Unsupported nested Form-in-Box and deeper composition are refused before
Provider work; admission traversal itself creates no candidate or new owner.
Durable leaf and composite candidates retain every observed node, including
hidden visibility witnesses. Under the
exact root boundary they capture owned text, resolved style, constraints,
allocation, immediate parent separately from boundary identity/generation,
input revisions, Theme and surface configuration. Box spacing, padding and grow
weights, and Form spacing, padding and row-role changes advance local revisions
before mutation, independently of later root notification. Form candidates also
capture and revalidate exact row-role mappings, not just child order/count. Hidden-node revisions participate in publication and paint-cache
validation even when no provider work or geometry publication is needed.

In this prepared path, provider creation, configuration, shaping and retired
layout/paragraph/batch settlement run only after all caller root LCBS frames
have returned. Reentrant
entry cannot treat release of a nested token as permission to prepare. Shared
pointer-free Box arithmetic derives measurement and all rectangles from captured
inputs. It is also used by legacy layout through constant-storage accumulators;
legacy callbacks and their partial-publication/error timing remain unchanged.
Labels shape once at the existing Box measurement constraints, not again at the
allocated child width. No iterative height-for-width semantics are introduced.

Form instead uses an explicit bounded dependency sequence: natural cell requests
select shared columns/stacking, finite-width requests produce the Form measurement,
and actual allocation may require a different final finite-width request. One
immutable Label capture owns up to three independently settled resource slots;
complete-constraint matches reuse a successful slot. Each named stage is admitted
once, and no stage is permitted after allocation assignment, publication or
settlement. Form retains its measurement-policy result while publishing each
child's final-allocation measurement and paragraph. A Row/Column cell forwards
each named stage through its captured Box parameters to its control leaves, then
assigns their rectangles once the Form cell rectangle is known. Its immediate
parent is the Form, not the Window boundary. Hidden ancestor visibility suppresses
all provider and geometry work while retaining descendant revision witnesses.
A collapsed Combo composes one existing prepared Label candidate with captured
control insets and minimum height. Shared scalar arithmetic preserves legacy
measurement and centered Label allocation, including shaping at the parent's
inset constraint rather than the allocated Label width. A locally hidden inner
Label is still measured, as in legacy Combo layout; hiding the Combo or an
ancestor suppresses provider and geometry work but retains both nodes'
witnesses.
Item/selection changes advance the Combo revision before mutation, including
selection between identical texts. Extra/replaced children or expanded Combos
select whole-root legacy. Popup preparation and input/focus ownership are
unchanged.

A Button likewise reuses its existing Label candidate and shared scalar
padding/relief/centering arithmetic through the same named stages. Its Label is
measured even when locally hidden; Button or ancestor visibility suppresses
provider and geometry work while preserving both lifetime/revision witnesses.
Extra, missing or replaced children select whole-root legacy before preparation.
Button activation, pointer and focus behavior remain unchanged.

Check_Box, Radio_Button and Switch use one internal, statically instantiated composition
engine with their existing owned Labels. Shared scalar indicator, spacing,
padding and centering arithmetic serves both legacy and prepared paths. Each
concrete control retains its own nonowning cache stamps; the engine adds no
lifetime owner or extra candidate allocation. The same exact topology, hidden
witness, named-stage and settlement rules apply. Checked state, activation and
Radio group membership/selection remain semantic or paint state, not preparation
inputs: publication neither snapshots nor replays those operations.
Switch supplies a static scalar resolver: its track doubles the logical indicator
width before physical scaling and uses control vertical padding. Its exact owned
Label is measured even when locally hidden; hidden controls or ancestors retain
both witnesses without provider work. No checked/input state is replayed.

A Hyperlink likewise composes its existing owned Label through the named stages.
Shared scalar arithmetic preserves its display-scaled 24-unit minimum and
centered, clipped Label allocation. Unlike inset controls, it forwards the full
parent constraints to the Label. A locally hidden Label remains measured;
hidden Hyperlink/ancestor publication retains both witnesses without shaping.
The current resolved link-state color is copied into the Label candidate through
an optional internal capture argument, without changing Label semantic overrides.
Candidate and cache validation compare that exact resolved color as well as the
existing authority, lifetime, input, Theme and scale witnesses. Callback-free
publication stamps the prepared color; prepared drawing never calls the Label
color setter and fails closed on a stale color. Explicit legacy measurement
clears the prepared marker so legacy drawing retains its existing color path.
Activation and URI policy are neither captured nor replayed. Existing Label
owners and quarantine rules govern failed preparation/retirement settlement;
this adds no resource owner or retry mechanism.

An Image_Button captures only scalar content extent, padding, display scale,
minimum diameter and relief. Shared pure arithmetic serves legacy and prepared
measurement and circular Image allocation. Each named Form stage recomposes
those scalars; final allocation is assigned once. The sole exact owned Image is
checked against child membership before its private pointer is dereferenced.
Both nodes retain exact lifecycle, immediate-parent, boundary-generation and
input-revision witnesses, including hidden nodes. Extra, missing or replaced
children select whole-root legacy. A locally hidden Image is still arranged,
as in legacy layout; a hidden button or ancestor suppresses geometry publication.
The Image is never measured and its existing measure_result is not overwritten.
Image binding, scaling mode, drawing and retained Render_Batch resource ownership
remain authoritative and are neither captured nor replayed. Scalar preparation
creates no provider object, resource snapshot or new resource owner. Publication
commits only button measurement and both geometries, after whole-root validation;
existing lifecycle retains are settled once outside LCBS.

A childless exact Progress_Bar captures only indicator extent and size policy,
with exact lifecycle, immediate-parent, boundary-generation, input-revision,
Theme and scale witnesses. Shared pure arithmetic preserves legacy unscaled
indicator measurement; named Form stages recompose those scalars, and final
allocation is assigned once. Hidden nodes still consume admission budget and
retain freshness witnesses, but publish no geometry. Extra children or derived
types select whole-root legacy. Publication updates measurement, geometry and
cache witnesses only. Progress values remain live semantic/paint state and are
neither captured nor replayed; progress-only updates retain the cached layout.
The single retained widget is released once outside LCBS. A failed release is
quarantined through durable attempt/failure flags, never retried. No provider
object or separate resource owner is introduced.

A childless exact Scroll_Bar captures orientation, logical Theme scroll-bar
extent and minimum-thumb extent, and size policy. The existing extent helper
validates scale while preserving logical units: preparation does not reapply
display or text scale. Shared pure arithmetic preserves saturating
twice-thickness plus minimum-thumb addition; orientation selects the major
measurement axis. Named Form stages recompose captured scalars and final
allocation is assigned once.
Exact lifecycle, immediate-parent, boundary-generation, input-revision, Theme
and scale witnesses protect publication and cached layout. Hidden nodes retain
those witnesses and consume one admission slot, but publish no geometry. Extra
children or derived types select whole-root legacy. Publication updates only
measurement, geometry and non-owning cache witnesses. The existing Scroll
Context lease, subscription, range/offset state, input, drawing and notification
invalidation remain authoritative: preparation neither acquires another lease
or subscription nor captures or replays semantic scroll state. The single
retained widget is released once outside LCBS; durable attempt/failure flags
quarantine a failed release without retry. No provider object or separate
resource owner is introduced.

A childless exact Image captures binding revision, resource revision and original
width/height explicitly, in addition to the same lifecycle, parent, boundary,
input-revision, Theme, scale, visibility and policy witnesses. Shared pure Ada
measurement preserves the original dimensions only when binding and resource
revisions match, with the existing per-axis 100-unit fallback. Named Form stages
recompose captured scalars; allocation is assigned once. Candidate and cache
validation compare all four Image scalars independently, including hidden nodes:
refresh can publish them before retired-resource cleanup fails and before layout
invalidation runs. Preparation acquires no image resource or provider snapshot.
Publication changes only measurement, geometry and non-owning cache witnesses.
Binding, loading, scaling mode, drawing and retained Render_Batches keep their
existing owners. Scaling mode remains live paint state. The single retained
widget settles once outside LCBS, with durable failure quarantine; no second
resource owner is introduced. Exact type, childless admission and the unchanged
256-descendant budget apply equally to hidden nodes.

A bounded exact Frame captures resolved border width, size policy and the same
lifecycle, parent, boundary-generation, input-revision, Theme and scale witnesses.
It retains its optional exact Label independently, including a hidden child;
visible content reuses the existing Label candidate and provider ownership.
Shared pure arithmetic preserves the [Frame layout contract](architecture/layout-model.md#87-non-scrolling-frame):
loose child constraints, saturating border expansion and leading-first clipped
inner allocation. An empty Frame or one with a hidden child measures only its
border; a hidden Frame publishes no geometry and shapes no child. For direct
Window/Box placement, the Label shapes at the captured measurement constraints
without an allocation-width remeasurement. Final allocation is assigned once.
A direct-Window Box first
removes its padding from the loose measurement constraints; the nested Frame
then removes its logical border before Label preparation. The existing immutable
Box grow/compress solver allocates the Frame as one item. Empty Frames and
Frames with hidden Labels participate with border-only measurement, while a
hidden Frame participates in neither gaps nor grow allocation. This lane admits
initial preparation and final allocation only. A Frame directly in a Form cell
or inside its one Row/Column group instead uses the existing ordered natural,
measurement-column and allocation-column stages. A Form-owned Box forwards each
stage after removing its padding; Frame then removes its border from loose
constraints and recomposes captured policy and border, including an empty or
hidden-Label Frame. Box spacing and grow/compress allocation remain unchanged.
One Label candidate owns the stage resources and reuses only complete-constraint
matches. Form retains its stage-two measurement separately from the final child
measurement and geometry. An admitted stage failure closes preparation without
retry or substitution of old geometry.

Whole-root validation checks the exact optional-child identity and freshness
before callback-free publication of visible measurement and geometry. Cache
validation first compares the current child relationship before inspecting the
non-owning saved Label pointer. Hidden child revisions remain witnesses even
without a Label presentation. Candidate resources and exact node retains settle
once outside LCBS; ambiguous release remains quarantined in the existing
Window-owned candidate, including its nested Form slots. There is no Frame-specific
scheduler, provider owner or general recursive preparation engine.

A Text_Field in this bounded topology captures committed text, placeholder,
composition replacement text/range/attributes and both selections as owned
inputs under the exact root boundary. Its witness also includes local input
revision, editor revision and activation, parent, boundary generation, exact
factory, Theme/scales, visibility, enabled/focus/cursor state, border and size
policy. A visible candidate privately creates and configures two isolated
Layouts, for composed text and placeholder, without mutating either active
Layout. Field text remains unwrapped: the pair, range boxes and intrinsic caret
offset are prepared once. Form's named constraint stages only recompose the
captured intrinsic size with policy and complete constraints; they do not replay
provider work. Final allocation assigns text origin, scroll and caret geometry
once, after parent planning and before whole-root validation.
Hidden Fields retain their capture and lifetime witnesses but perform
no provider or geometry work. Their discriminated snapshot has no decoration
array. Hidden publication does not authorize native caret geometry retained
from an earlier visible publication; caret capture requires a current, visible
snapshot with geometry.

The Field composes the captured replacement rather than inserting beside the
replaced committed range. Committed selection endpoints are projected through
that replacement before UTF-8 scalar boundaries are converted to the provider's
UTF-16 offsets. The immutable presentation owns the selected paragraph reference,
both extents, resolved selection/preedit boxes, scroll and text origins, and
caret/clipping inputs. At most 256 preedit attributes enter the capture;
combined selection/preedit decoration storage is bounded to 4,096 boxes and
the caret range query is independently bounded to 4,096 boxes. Oversized
provider output fails private preparation without truncating semantic input,
publishing partial geometry, or falling back after provider work.

Whole-root validation precedes Field publication. For a visible Field, the
active Layout pair and presentation ownership swap together with scalar
measurement, geometry and cursor state; a hidden Field publishes witnesses
without replacing visible geometry. No allocation, virtual hook, provider
query or native callback belongs in that publication. Prepared Field draw consumes only a current
immutable presentation and acquires an independent paragraph reference for the
render batch. Prior batches retain their exact resources across later semantic
changes, publication and Widget retirement. Native caret notification is a
separate at-most-once completion after the entire root publishes and outside
root LCBS, propagated through existing Form/Box candidate ownership. It
revalidates current authority and geometry before delivery.
The Field snapshot distinguishes local and ancestor-effective visibility and
records its exact immediate parent and root input revision. Standalone cache
and caret observation additionally validates the current ancestry under LCBS:
at most two intermediate ancestors, each sharing the exact boundary/generation
and remaining live, followed by the exact live root. Accumulated visibility must
match the snapshot. This rejects ancestor retirement even before root revision
notification, while preserving hidden snapshots as valid witnesses.

Prepared-mode semantic changes invalidate freshness without mutating the
candidate's isolated Layouts or querying the provider under LCBS. Same-provider
reentry, even during Compute, cannot combine old geometry with new text,
placeholder, selection or composition. A stale capture or failed private preparation keeps prior
published measurement/geometry and pending visual work. An already accepted
IME edit remains Applied; derived failure does not roll back or replay it, and
an older completion cannot discharge a newer editor revision's refresh
obligation.

Field candidate, retired presentation and active/pending Layout slots preserve
their exact owner and one-attempt cleanup state. Attempt state is recorded
before a fallible paragraph release or factory destruction. Active/pending
failure flags are written through the actual aliased owner slots, not by-copy
Boolean formals whose exceptional return could lose the flag. Reentry observes
the quarantine before provider dispatch; consumed-then-raise also preserves it.
Independent known resources are still settled and the first failure remains
primary. A nonnull
pointer after an ambiguous failure is not proof of live ownership and may not
be dereferenced, reused or destructively retried. Quarantine prevents final
owner release until an actual ownership resolution exists. Test fixtures may
settle only exact proven-live ownership or acknowledge exact proven consumption;
a consumed pointer is never dereferenced or destroyed again. Neither fixture
operation grants product permission to retry ambiguous ownership.

No natural pass or arbitrary
virtual callback is replayed. Shared Form arithmetic preserves the legacy path's
early policy/padding observations and incremental callback/read ordering.

The complete root candidate set and exact whole-tree eligibility are revalidated
before callback-free publication. No virtual Measure/Arrange hooks are replayed.
Publication uses resource swaps and scalar/fixed-array writes; prepared Label
and Field draw use cached geometry and retained paragraphs, not provider queries. Box cache
validation requires fresh whole-tree eligibility under the same root LCBS before
checking its ordered scalar revision stamps. Completed candidates release all
holds; cache stamps never own or dereference detached cached Widget pointers.

Logical-input revisions never roll back or wrap. The maximum value is a terminal
prepared-admission-closed sentinel: legacy mutation and rollback remain usable,
but no captured candidate or prepared cache may regain authority at saturation.
A stale pass preserves pending layout and paint, submits no replacement snapshot,
and requests one later existing visual opportunity without retrying in the same
pass. Cached render-batch retirement also occurs outside LCBS, including batches
left by a legacy or failed draw. The paint boundary revalidates after cleanup
callbacks, before drawing or publishing a new batch.

Durable candidate and retired-batch slots record settlement before invoking a
fallible owner. Independent cleanup continues while the first error is retained;
ambiguous release is never retried. Quarantine keeps the owning Window/runtime
alive instead of discarding the unresolved ownership record. Teardown closes
admission when destruction is requested, before the later logical-lifetime phase,
and cannot unbind typography while a pass or unsettled slot remains.

This bounded builtin publication path does not change legacy whole-subtree
atomicity. Other deeper/general containers, remaining Form controls,
other Grid topologies, List_View model
snapshots/row preparation, Scroll publication and attachment factory callbacks
still need their own migration.
Legacy factory rebinding retires the cached paragraph before replacing its
layout, so an invalid cache does not unnecessarily retain the old provider.
That existing callback still performs provider work under its legacy boundary.
Text_Field pointer hit testing and focus escape likewise remain explicit legacy
paths: leaving prepared mode resynchronizes the Layout from current logical
inputs before querying hit geometry, including the first click after focus.
Those pointer/factory-binding paths may still call providers under LCBS and
are not covered by this prepared slice's off-LCBS guarantee. Nor does this
milestone provide a global lifetime migration for legacy layout, pointer-hit or
factory-binding callbacks that recursively retire/destroy their receiver from
inside a provider call. Ordinary legacy live-admission guards are not such a
recursive-callback guarantee. Prepared candidates instead own isolated resources
and reject logical retirement before publication. These changes do not claim
that all finalization is globally off-LCBS. No new queue, manager or retry
authority is introduced by the Field presentation.

Validation shall cover:

- recursive and duplicate finalization rejection;
- exact parent-child finalization and detachment;
- delayed reclamation under every retain and boundary pin;
- callback self-destruction under one dispatch lease;
- Z-snapshot and terminal-destroy retirement blockers;
- retryable pre-commit versus fatal quarantine;
- bounded maintenance progress and wakeup rearming;
- stale Handle and exhausted-generation rejection; and
- complete Session teardown without abandoned reclaim authority.

## Pointer capture authority and routing

`Guiyom.Protocol.Pointer_Capture` is an implementation-only, owner-local transition
protocol. It does not own a Widget retain, lock, native event, callback, queue, or
capture route. Widget maintains exactly one State per target lifetime, invokes
locked operations under that owner's LCBS, and keeps the target
alive for every claim or observation that can still be used. Target address plus
local nonwrapping epoch is meaningful only with that retained lifetime contract;
the protocol is not a registry or an address-reuse detector.

A press issues a Held claim and returns the exact displaced identity. Matching
release enters Closing once; held motion/repeat cannot continue, while the already
admitted terminal handler can finish. A new press can replace Closing. Old release
completion, cancellation, absent claims and duplicate completion report obsolete
authority and cannot clear the new claim. A wrong owner or never-issued claim is
an internal contract violation. The initiating button remains the existing
normalized Mouse_Button_Kind; Other does not distinguish physical auxiliary buttons.

Passive callback observations include exact target, epoch and phase. They detect
invalidation and phase changes, not ordering between callbacks admitted in the same
epoch/phase; consumers retain their own action/request ordering. Administrative
invalidation advances the local revision even when no button is held, preventing
an idle pre-disable callback from becoming current after re-enable. At epoch
exhaustion, invalidation still retires held authority without wrapping; exhausted
Idle cannot admit a new press. The final representable Held/Closing claim can
still complete and grants an exact completed-release witness, including a terminal
Idle observation. Administrative invalidation revokes that witness even without
revision headroom; exhausted Idle then cannot issue a passive observation.
Quarantine preserves its diagnostic identity
but grants no authority and rejects further mutation as a contract violation.
current_claim_locked is therefore not an authorization check. Empty sentinel
queries are allowed before initialization and return false.

Live Widget routing uses classwide nonvirtual two-argument pointer entry points
and qualified three-argument primitives. The dispatcher reserves exact child
claims before routed callbacks. Each parent owns one retained captured child link
and its exact parent/child claims. A Closing release frame holds a separate retain,
so reentrant cancellation can still retire the published route. Completion clears
only its own claim/link; unmatched release is observable but cannot commit default
actions or disarm the initiating button. Motion admitted during Closing is likewise
observation-only. No release hit-test fallback can activate an uncaptured child.

Mandatory retirement runs independently of derived notification overrides.
The bounded on_input_retired_locked hook clears only local flags under LCBS;
callbacks, resource release, focus reconciliation and repaint effects occur after
the applicable lease is released. Disable, hide, detach/reparent and destruction
invalidate authority before structural publication. An ambiguous hook failure
quarantines its owner and preserves the first failure while independent cleanup
continues. Owned route pointers are cleared before one release attempt; an old
failure path cannot release a replacement route or retry ambiguous ownership.

Native Input_Reset prepares both the captured pointer chain and focused keyboard
owner before delivering either notification. Exact owner-local retirement tickets
prevent duplicate delivery when those routes intersect and prevent old notifications
from clearing state created by reentrant callbacks. The original Input_Reset event
is delivered; no Key_Cancel is synthesized. Local pointer and keyboard armed
state remain separate.

Exact resource cleanup is independent of notification authority. A bounded opaque
retirement capability snapshots the old Session, Window identity and popup
publication revision under LCBS; Combo_Box settles only that captured owner and
publication off-lock. Stale/exhausted pointer observations still suppress ordinary
reset hooks/listeners, but cannot strand this cleanup. A replacement publication
first drains any parked capability; it cannot overwrite an unsettled obligation.
Common destruction preserves the cookie until derived resource cleanup. Frame
and parked cookies move/clear before one settlement attempt, including local-hook
failure and denied live admission. Pointer_Context has a private tagged marker
component solely to guarantee Ada by-reference parameter semantics, so exceptional
copy-back cannot resurrect cleared cleanup ownership. Popup mirror settlement
checks the same Window and revision and fences all already issued observations;
it does not consume another revision at exhaustion.

Window routing snapshots pointer observations before hover callbacks. DnD source
admission follows the actual captured route and exact source/root claims; callback
reentry must preserve the observed transaction generation before commit or cleanup.
Overlay removal revokes its logical pointer authority before deferred cleanup.

Pointer claims govern interaction admission. Accepted Text_Editor pointer-qualified
caret/selection work uses its existing request/input/document authority plus a
scalar pointer retirement frontier, preserved through hit resolution and final
viewport staging. Ordinary release and rejection of a later fresh-gesture request
preserve the earlier accepted work. Explicit cancellation retires issued native
pointer work, including the submit-to-marker gap; keyboard/programmatic requests
keep their own provenance. Coordinate selection extends the captured semantic
anchor without requiring previous derived caret geometry; compatible viewport,
document and input provenance remain mandatory.

Native Text_Editor drag admission preserves its accepted press coordinates until
that press publishes. Known-active Shift in the immutable button observation
extends the captured semantic anchor; otherwise the press establishes the clicked
anchor. Other modifiers add no separate click meaning, and unavailable Shift does
not count as observed inactive. This intent is fixed at press admission; later
modifier observations cannot alter accepted work or the gesture's anchor.
The existing Caret_Work retains one
coalesced latest endpoint; each bounded quantum uses an immutable endpoint and
adopts only the exact authority produced inside its successful publication.
The empty-endpoint check and work unlink are one LCBS transaction. A held button
alone retains no worker; later motion requires fresh admission from the settled
gesture's exact provenance. Session acceptance transfers work lifetime, while
the LCBS request marker establishes logical admission. A competing re-admission
that loses that marker is stale and cannot replace a newer linked endpoint.

Held-claim qualification precedes asynchronous submission. Ordinary release
seals further motion admission while preserving accepted intent, including the
submit-to-marker interval; its coordinates do not create an endpoint.
Cancellation revokes the gesture through the existing retirement frontier.
Failed press resolution establishes no fallback anchor. No new queue, task,
registry or logical selection owner is introduced.

A held Text_Editor drag outside a nonempty viewport axis owns one local 50 ms
monotonic deadline and its latest point. The same x/y direction vector preserves
the deadline; reentry disarms it and a change on either axis restarts it.
A zero-width viewport has no horizontal edge intent and retains vertical-only
behavior. Existing Window temporal opportunities propose bounded Caret_Work only
from exact settled provenance. An overdue linked gesture advances at its next
successful publication boundary, consuming the coalesced point together with
one scroll step. Delayed opportunities do not replay missed periods or retain
an idle worker.

A vertical step advances the first logical-line anchor. At BOF an existing
vertical residual is cleared before stopping; visible EOF stops further downward
motion. A clamped vertical axis does not suppress useful horizontal motion, and
horizontal-only steps retain the current vertical anchor and residual. Vertical-only
steps resolve the visible top or bottom at the captured x. With horizontal
intent, the captured point is clamped to the finite viewport and resolved using
the candidate horizontal displacement. Viewport, displacement, caret and selection
publish together under the existing authority and revision preflight.

Horizontal steps use 40 logical units and the viewport-local allocation stop and
representation rules in the Text Editor roadmap's TE-E2c contract. A vertical
step can expose wider rows, so its horizontal component is evaluated against
those candidate rows even when the old rows were at their stop. When neither
axis can progress, repeat disarms. Negative movement does not promote a prefix;
if its exact new-edge hit remains outside supported prefix geometry, the whole
candidate is rejected rather than inventing an endpoint.

Point placement first measures a private candidate without caret/selection
geometry, resolves horizontal displacement, then stages the final selection once.
Both passes share the existing placement work budget and staging owner; the
measurement resources are discarded before the second pass. Final rows must
derive the same displacement as the measured pass, otherwise the outcome is
Unsupported without publication or a third pass. Bottom/point staging may use
a provisional EOF selection for earlier no-wrap rows/cells whose selection
intersection is already determined. The actual focus replaces it before the
target cell's geometry or any publication. Segment and viewport budgets remain
mandatory; failed placement candidates are terminal and cannot become automatic
retry loops.

Derived timer proposals require Held authority through logical admission.
Ordinary release disarms future repeat but preserves an already admitted step;
cancellation retains its existing retirement fence. Scheduling failure disarms
only the matching local intent. The Text Editor roadmap owns the remaining
interaction and presentation-recovery work.


## Committed-selection admission recovery

Accepted Text_Editor selection remains semantic input authority even when
presentation admission is full; stale overlays are suppressed immediately.
Restage Work owns one existing Editor staging slot before Session submission.
An unresolved seed may instead wait for an actual slot without retaining
composition, under the capture contract in `architecture/runtime-model.md`.
Rejection transfers the seed, existing Widget retain and any reserved slot into
one inline Editor node owned by its exact original Window, under an active dispatch lease and matching LCBS target/generation.
Same-Window updates coalesce only after exact current seed validation.
The seed owns its reservation throughout mixed committed/composition replacement.
An old empty stage may capture the new unresolved composition under the same LCBS.
A displaced captured composition settles outside structural locks; a queued
replacement without a slot moves to the waiting suffix before the old composition
can return its exact reservation. A different current
Window cannot take the occupied node; that is bounded capacity pressure, not fabricated stale input.

The Window's existing intrusive list has a ready prefix and a staging-waiting
suffix. Insertion, readiness movement and removal are constant-time; one Visual
opportunity handles one ready Editor and rearms only known ready siblings.
A waiting node consumes no Session credit or worker. Readiness movement works
in both directions, preserving the same ready-prefix/waiting-suffix partition.
Its final full-slot check and publication share current Editor LCBS, so a return before registration
cannot strand it. Actual clean slot completion transfers a non-stealable
reservation as specified in `architecture/runtime-model.md`.

A slot-return emitter remains fenced in its original Window list while it
acquires that Window's dispatch lease outside LCBS. Visual/cleanup cannot unlink
it during this interval. Cleanup registers its exact existing cleanup waiter
and parks; the retained Registry entry keeps the original Session alive even
after cross-Session reparenting. With a dispatch lease, the emitter moves the
node to the ready prefix and clears its fence under original Window LCBS plus
the innermost node mutex, then requests Session credit while the lease remains
active. Replacement reuses an active emitter or its already-issued opportunity;
actual clean slot transfer still serves any queued seed without a reservation,
even if readiness promotion raced displaced-composition settlement.
A failed retired-owner admission only settles the fence and exact
cleanup claim. Editor staging quiescence and original-Window emitter cleanup
use distinct existing waiters because their owners can differ after reparenting.

Window claim transfers the node/retain before releasing original Window LCBS;
resume takes the immutable seed and slot under the current Editor boundary,
without nesting different roots. A claimed latest unresolved seed may still
await its displaced composition's reservation. Only under still-current
original-Window LCBS, matching seed provenance and the node mutex may resume
capture final available capacity or atomically reappend a full-slot waiter,
borrowing the existing Visual dispatch lease. Retain-acquisition failure
invalidates the demand before its one cancellation opportunity; it is not slot
readiness and cannot be retried by that claim. Failed reappend consumes the exact claim; the Visual
frame returns its real Session credit independently. After take or requeue, the
older frame never directly accesses the claimed inline node again. First and
final staging validate exact semantic, boundary and visual provenance. Cleanup closes publication and
settles one node per step before child cleanup, returning its reserved stage
before releasing its seed retain. Releases, hints and callbacks occur outside
structural locks.

An exceptional emitter failure before readiness is terminal in that exact node:
its seed, stage and retain stay owned, replacement/re-emission is forbidden, and
Window cleanup reports quarantine rather than parking for a nonexistent emitter.
A boundary-release failure is retained terminal authority, not a known-settled
notification failure; cleanup must not acquire further Widget/Registry authority
through an ambiguous boundary. Ordinary isolated attempt failures still rearm
independent ready siblings and preserve the primary error. Hints do not own the
obligation, and no timer, polling worker or generic retry mechanism is added.

Session reserves actual executor capacity as defined in
`architecture/runtime-model.md`. Provider/allocation recovery and migration of an
already-owned node between Windows remain outside this bounded recovery path.
Captured composition retains use the same exact pre-admission settlement
contract. Deterministic discarded-candidate limits and ordinary nonresumable
`Pending` are not staging readiness.

## Focus transition preparation and settlement

Focus.Context remains the single logical current-target owner and is limited to
prevent ownership copying. It also retains the requested indicator intent for
that target. The Widget's effective focus-visible mirror is derived from active
focus and that intent; native deactivation clears the active mirror without
forgetting intent. Same-target presentation changes do not advance semantic
focus generation or deliver focus callbacks. Focus requests distinguish
explicit show, explicit hide, and preserving the current Context indicator
intent. Preservation resolves the retained intent within the existing LCBS
admission (False when no current target exists), not from a deactivated Widget's
effective focus-visible mirror. The default for ordinary explicit requests is
still show; pointer press selects hide and accepted keyboard input selects show.
Failed destination admission preserves both the current target and its intent.
Structural fallback also inherits the admitted old target's active state under
that exact boundary. It does not synthesize native activation or duplicate focus
notifications for already inactive participants. Ordinary explicit requests keep
their existing activation semantics. Explicit retirement clears both.
Disablement and focusability demotion retire
the exact remembered target even while native focus is inactive; they do not
retire an independently
focusable child merely because its parent changes local eligibility.

Accepted-key indication uses the existing private root focus request with an
only-if-current admission restriction. Under the same root boundary it requires
the exact Context target plus active, enabled, focusable Widget state; it cannot
reacquire an old target after stale key delivery. This presentation-only request
does not mark external text-input projection dirty. Split-phase selection paths
capture the existing Widget Focus_Context once before foreign adapter work and
validate that receipt at their final selection boundary, rejecting focus-away/
back ABA. They do not refresh provenance after a callback.

Controls prepare indication at their accepted state commit before application
callbacks. Their existing repaint/layout/notification ordering remains intact;
the new indicator carrier settles afterward while exact storage remains retained.
Tab_View keeps its structural-focus carrier separate. Every exceptional tail
settles both independently, preserves the first failure and reports bounded
secondary release failures. Late settlement releases captured obligations; it
does not reapply intent over a callback's newer focus state.

Scoped traversal qualifies its starting target through the visible ancestor
chain to the supplied root. An excluded or out-of-scope target starts traversal
at that root. A traversal wraps at most once; an empty or hidden scope cannot
spin waiting to revisit an excluded target. Returning to the sole eligible
current target updates indication without a semantic handoff. First/Last retain
their scope-root exclusion. The operation uses bounded existing-tree traversal
and constant auxiliary state, with no persistent traversal or modality owner.

Preparation under the exact root LCBS boundary
preflights both participants before publishing Context.current/generation and
committing mandatory Widget flags, editor activation and asynchronous input
barrier retirement. Rejected admission preserves the previous target and
generation. Impossible commit-hook failure closes the affected local receipt
instead of publishing a partially usable activation.

A caller-local limited Focus_Transition owns the old Context retain, an
independent destination delivery retain and the exact root retain. Mandatory
effects move into limited Focus_Effects, including detached composition storage
and an exact popup cleanup capability. These are ownership obligations, not a
new queue, task, manager or focus authority. Every accepted or partially prepared
carrier must be completed after the last caller-owned LCBS lease is released.
Public Window focus/traversal entry rejects a pre-held same-task Window lease.

Completion reconciles the Window's external text-focus projection before
application notifications. Qualified delivery checks the Context generation,
Widget-local receipt and captured boundary before each callback continuation.
Reentrant restoration/redirection, hide/disable, detach/reparent and destruction
invalidate stale delivery without discarding already captured cleanup. Derived
controls commit bounded mandatory state before their overridable notifications;
their pointer tails reacquire qualified authority after completion.

Native Focus_In/Focus_Out uses the same carrier with a bounded copy of the
original Event value, preserving metadata without borrowing its producer frame.
Native deactivation keeps the logical Context target for later reactivation.
Window teardown closes fresh focus admission before retiring that target, while
the Widget remains callable for synchronous closing-provider callbacks.

Window's published text-focus hold carries its exact activation epoch. Editor
and Field retirement requires that epoch; a stale cleanup cannot deactivate a
replacement activation on another Window. A closing provider epoch remains
available to synchronous Cim callbacks but is not admissible as fresh logical
focus. Complete provider retirement before requesting a new activation. The
initial provider transition reserves its exact logical activation under LCBS
and validates the captured Window boundary. Window transfers its existing target
retain and publishes that reservation before any foreign activation call.
Reservation excludes a fresh logical activation after focus loss. Activation
revalidates the captured boundary and epoch before entry and after return;
retirement instead follows the exact owned epoch across detachment.

The provider phase distinguishes unreserved, reserved without an outstanding
focus effect, and conservatively entered. Failed activation does not publish
readiness. Window independently attempts exact retirement while preserving the
first failure and bounded secondary diagnostics. Failed retirement retains its
existing publication and excludes replacement until retirement succeeds.
Successful Focus_Out returns the phase to reserved before fallible cursor
publication, so a failed tail cannot repeat a completed provider operation.
Context destruction remains the callback-quiescence boundary and clears the
phase only after successful destruction. These phases describe derived provider
ownership; Focus.Context remains the sole logical focus owner.

Whole-popup dismissal revokes the exact old chain and prepares semantic focus
return in the same LCBS admission. Its existing transition settles outside LCBS
before Action callback reentry. Physical popup reclamation remains deferred
while pointer traversal is active. Deferred cleanup cannot restore a second
time, but still retires reentrant focus into an old subtree. Child-popup close
keeps its separate parent-anchor navigation contract.

Structural detach retires focus while the old parent/boundary is still
published. Reparenting holds its operands across callback-visible effects and
revalidates topology/lifecycle before attachment. Its old-parent storage pin is
captured while the child link is protected, then released after a live retain
attempt outside the child boundary; it does not grant authority or invert nested
child/parent LCBS acquisition.

Every carrier slot is cleared before one independent release attempt, with the
root released last. The first causative exception remains primary. Secondary
focus failures accumulate in fixed-size phase/category/saturating-count summaries
in effects and the caller-owned carrier; merging consumes each effects summary
once. The summary survives settlement and is readable until the caller discards
or reuses the empty carrier. A fresh admission resets it. Reporting never writes
back through a Context after releasing the carrier's last root hold.

Final reporting uses only bounded scalar values after all hold-release attempts,
including the root. Best-effort logging cannot replace the primary exception
or recurse on reporting failure. This is operation-scoped diagnostics, not a
persistent history or a new Session diagnostic service. It does not claim to
redesign diagnostics for preexisting raw rootless event dispatch.

Generation exhaustion rejects fresh non-null transitions before publication.
Explicit null retirement remains possible at the terminal generation without
wrapping; later non-null admission stays closed. Cleanup never requires resolving
the mutable current root after the captured root's lifetime has ended.

The ownership and failure rules are defined in
`protocol/transition-protocol.md`, `architecture/failure-model.md` and
`protocol/boundary-target-lifetime.md`. Existing DCTR/LCBS/EBRA models abstract their
documented owner protocols; they do not model focus callback reentry, local focus
receipts or Cim activation publication. Deterministic implementation regressions
are required for those concrete interleavings.
