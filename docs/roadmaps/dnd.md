# Drag And Drop (DnD) Roadmap

## Concrete Drag_Surface contract

`Guiyom.Widget.Drag_Surface` is an ordinary, non-focusable text-bearing Widget,
not a Button or a new Window DnD transaction owner. Construction owns one passive
Label. Inherited child removal, reparenting or logical child destruction leaves a
permanently empty surface: no replacement or extra child is accepted, and
`set_text` then refuses. Empty measurement, surface paint and destruction remain
valid. Public inherited layout entry points retain their normal receiver-retention and
lock-boundary contracts; callers must not bypass them with unguarded hook calls.

The six borrowed callbacks (`on_start`, `on_accept`, `on_enter`, `on_leave`,
`on_drop`, `on_finished`) and context are registered together. Each default hook
snapshots an Alive receiver's callback/context pair under its boundary, then
invokes application code outside that acquired lock without subsequent receiver
reads. Clearing or replacing registration does not drain an already copied
invocation: the application keeps callback code and context alive until it ends.
Existing virtual dispatch remains; a derived override invokes the base behavior
only by explicit chaining. Registration is passive, with no layout invalidation
or synthesized DnD event. Defaults return an empty Offer or False, or do nothing.

`set_drag_over` changes only explicit paint intent and requests repaint on an
actual transition; repeated equal intent is a no-op. Hooks do not implicitly
change it. Window still owns negotiation, accepted-target transitions and terminal
completion. The concrete surface introduces no second DnD session owner.

Theme owns the nine semantic metrics and their validity. Measurement subtracts
saturated padding from original child minima and finite maxima, then combines
measured content with semantic minimum/preferred floors. Arrangement centers the
bounded child in the full allocation. A measurement/draw witness rechecks current
parent, boundary, lifecycle, revisions, owned-child membership and Theme/scale
after child work; terminal input revisions refuse before that work. This does not
authorize arbitrary destructive reentry into an active Legacy Label Provider.

The immutable capability is `Painted_Border_Surface`. The surface uses
`Inset_Round_Rect`, with radius bounded by half the minor allocation. Theme
normal/drag-over widths are defaults; explicit generic border width and color
apply to either state, Hidden suppresses border paint and None resolves zero.
Fill, child centering, measurement and input are independent. This intentionally
normalizes the old demo's centered outline to the common inside-outline contract;
old stroke pixel parity is not claimed. The Selection demo retains its logical
sizes, source/target roles, bounded text Offer and visible status through the
ordinary concrete control and borrowed App context. Prepared ownership remains
separate future work.

## Current Checkpoint

- Status: **DND-01 and DND-02A complete** as of 2026-09-15. The capability remains
  backend-neutral same-Window Widget-to-Widget DnD; native/inter-process DnD remains
  deferred to DND-03 until a concrete consumer requires it.
- The concrete consumer is the comprehensive demo Selection page: one dedicated
  `Drag source` transfers bounded text to one `Drop target` and publishes visible
  terminal status. DND-02A renders the accepted target with existing neutral Theme
  control roles plus a bounded thicker border while the pointer remains over that
  accepted target.
- DND-01 still freezes exactly one internal format: an owned well-formed UTF-8 text
  Offer of at most 256 bytes. There is no MIME registry, generic
  Transferable/provider, bulk stream, Clipboard ownership reuse, native handle, or C
  API.
- `Guiyom.Widget` keeps DnD opt-in stateless at the base type. DND-02A adds only
  default-no-op `on_drag_enter` and `on_drag_leave` presentation hooks; dormant
  Widgets gain no DnD state. The concrete Drag_Surface owns its explicit
  `drag_over` paint intent and repaints only when that Boolean changes.
- One Window still owns at most one fixed-size transaction: generation, retained
  source/current target, and bounded Offer. Existing hit testing supplies target
  discovery. Target replacement transfers retain ownership first, then emits one leave
  for the old accepted target and one enter for the new accepted target outside LCBS.
  Rejected targets receive neither presentation hook. Same-target motion remains an
  O(1) semantic no-op before target negotiation or presentation callbacks.
- Drop, Input_Reset, focus loss, mouse cancel, source invalidation, target disablement
  or replacement retire accepted-target presentation before terminal completion. Window
  teardown clears the Window-owned transaction without reentering application callbacks;
  the child subtree is then destroyed normally.
- Final deterministic evidence is green in debug and release. The targeted DnD suite
  passes **11 cases / 28 assertions** in both profiles. It includes **100,000 complete
  mixed transactions** (33,333 drops, 33,333 accepted-target cancellations, 33,334
  target-miss rejections), the earlier 100,000 unchanged-motion stress, lifecycle and
  Window-isolation coverage, and failure injection at every application callback seam:
  drag start, accept, enter, leave, drop, and terminal-finished. Each injected failure
  preserves its original `Program_Error` as the primary exception, cleanup returns
  participant retains to zero, and the immediately following transaction succeeds.
  Full restricted runs execute **106 suites / 663 cases / 3,278 assertions**, with
  **3,278/3,278 assertions passing** in both profiles; the unchanged 22 errors are only
  the known Sonbal no-display/XCB authorization boundary. Direct warning-as-error
  core/test/demo builds pass in both profiles and `rake verify-ada-sdk-interface`
  passes. The canonical `rake verify-c-api-abi` entry remains blocked before Guiyom
  compilation because its `prepare-build` prerequisite attempts protected Skia
  regeneration. Without weakening that ACL, the same Rake build/verifier helpers rebuilt
  current static/shared C libraries from existing generated Skia artifacts and passed
  the header manifest, static/shared symbol, shared export-boundary, and shared-library
  identity/SONAME checks.
- Authorized Debian Wayland/Xwayland visual acceptance on 2026-09-15 passed hover,
  leave, drop, miss/cancel recovery, and Light/Dark presentation. The first Dark review
  found the accepted target too subtle when the demo used `primary_bg(Hovered)`. The
  demo-only presentation now uses `control_bg(Normal/Hovered)` and changes the existing
  border from 1 to 3 logical units while accepted, preserving ordinary Label text
  semantics and providing a non-color cue. Debug/release warning-as-error demo builds
  pass, and the maintainer accepted the revised Dark presentation. DND-02A is therefore
  closed; DND-03 remains deferred rather than becoming active work.

- 2026-10-01 live capture integration is owned by
  [Text Editor TE-E4d2](text-editor.md#current-checkpoint). Same-Window DnD now
  binds the source to the actual captured route and exact source/root claims,
  qualifies reentrant start/target/finish work by transaction generation, and
  clears each owned hold before one release attempt. Wrong-button release,
  callback recapture, overlay removal and terminal pointer epochs have maintained
  regressions. This hardens the existing DND-01/02A contract; it does not reactivate
  DND-03. The owning checkpoint records current full validation separately from
  the historical 2026-09-15 evidence above.

## Minimum Design

The first slice provides one transient drag transaction in the narrowest existing
owner that spans its source and target. A source Widget can begin a drag, pointer
routing can identify an eligible target, and the transaction ends exactly once as drop
or cancellation/failure.

The first slice deliberately excludes:

- inter-process/native DnD;
- simultaneous/multi-pointer drags;
- drag previews and animation;
- drag auto-scroll or hover-open behavior;
- MIME/provider/plugin frameworks;
- large/bulk streaming;
- automatic file/URI actions;
- Clipboard ownership/transport reuse; and
- C API exposure without a concrete C consumer.

Deferred items are added only when a concrete consumer or backend requires them.

## Ownership And Lifetime

### Transaction owner

Use the narrowest existing owner that spans the concrete drag domain. A same-Window
first consumer should keep transaction authority with that Window. Only a concrete
same-Session cross-Window requirement justifies moving that authority to Session.
Neither case introduces a process-global DnD manager/registry or a second ownership
root.

The owning scope keeps at most one active logical transaction in the first slice. The
transaction contains only bounded logical metadata: source provenance, current
target provenance, offer/effect state, generation/revision, and terminal state. It
must not own a borrowed mutable Widget graph.

Source and target validity use the existing Widget/Window lifetime and LCBS model.
Source gesture authority is the exact captured source/root claim, not a geometric
hit alone. Any source detach/reparent, applicable disable, Window retirement,
Widget destruction or Session teardown revokes that claim, including same-Window
source reparenting. Target hit identity and owning-Window provenance are revalidated
before publication; same-Window target reparenting is not by itself stale.
This uses existing lifetime/LCBS ownership without a parallel `is_alive` flag or
reclamation graph. Callback reentry must preserve both pointer authority and the
observed transaction generation before admission, target effects or completion.

The implemented same-Window transaction owns exactly one source retain and at most one
current-target retain. Replacement and terminal cleanup release that ownership exactly
once. Stale observations from an older transaction generation cannot affect a newer
transaction.

### Widget semantics and callbacks

A Widget may expose only the minimum source/target semantics required by the first
consumer. Configuration creates no task, timer, queue, native object, or global
registration.

Application callbacks may reenter Guiyom or destroy/reparent participants. Therefore
callbacks execute only after bounded values and required lifetime protection have been
captured and all Guiyom owner locks have been released.

## Offer And Payload Bounds

DnD metadata and bulk payload are separate concerns.

DND-01 must set explicit finite limits for the first consumer's format count,
identifier length, and inline payload size. If text is supported, its encoding rule is
explicit. Do not introduce a MIME registry, generic `Transferable`, or provider
hierarchy in advance.

Large file/image/arbitrary byte data must not be copied into Session or Widget logical
state. A future bulk-transfer mechanism is added only for a real consumer and must
have explicit byte/work budgets, backpressure, cancellation, teardown, and ownership.

Clipboard and DnD may later share dependency-neutral validation helpers, but DnD does
not use Clipboard as its owner or transport because their lifetimes and protocols are
different.

## Interaction Contract

The logical transaction has a small explicit lifecycle equivalent to:

```text
Idle -> Starting -> Dragging -> Dropping/Cancelling -> Terminal -> Idle
```

Concrete states may be fewer if implementation proves they are sufficient.

Required invariants:

- at most one first-slice transaction per owning Window/Session scope;
- exactly one source provenance per transaction;
- at most one current target;
- one terminal result only;
- drop revalidates current source, target, generation, lifecycle, and selected effect;
- source/target replacement cannot use stale storage;
- cancellation closes the transaction without publishing drop success; and
- owner retirement (Window and, when applicable, Session teardown) closes new
  admission before cancelling/draining active DnD work.

Pointer motion reuses existing Window/Widget hit testing. There is no DnD target table
or full-tree scan. A target miss/rejection is ordinary state, not failure.

Automatic drag-threshold policy is not frozen now. DND-01 uses the smallest start
mechanism required by its first consumer. Touch/long-press/multi-pointer policy stays
deferred.

Effects such as copy/move/link, if needed, are negotiation values only. Guiyom does
not automatically modify application models, delete source data, follow URIs, or
perform filesystem operations.

## DCTR / LCBS / EBRA

### DCTR

Internal DND-01 adds no Display control command, ready slot, snapshot-recovery state,
or DnD-specific queue.

Later native DnD may require transient Display commands. Native protocol serials,
enter/leave/drop/cancel transitions, acknowledgements, and peer ownership are not
rebuildable Window snapshots and must not be silently superseded or recreated through
generic DCTR snapshot recovery. Any native slice must classify replaceable motion
separately from non-replaceable discrete/terminal transitions before choosing an
existing bounded handoff.

### LCBS

Widget source/target configuration and geometry remain under existing Widget/Window
LCBS authority. DnD transaction state belongs to the selected narrow Window/Session
owner. Possessing one Widget LCBS boundary does not grant authority over another Widget
or the transaction owner.

Cross-owner transitions snapshot bounded immutable values and exact lifetime
protection, then release one owner before touching another owner or invoking
application code. No callback, native operation, blocking transfer, or unbounded
allocation executes while logical locks are held.

### EBRA

DnD correctness does not depend on one named main/UI loop. Existing Display -> Session
input delivery supplies processing opportunities; Session performs logical routing and
transaction transitions; rendering remains ordinary immutable Render_Batch work.

For a later native slice, Display owns vendor protocol objects/peer I/O and the
selected Window/Session owner retains backend-neutral logical DnD state. Crossings
carry bounded immutable
observations/commands, generations, handles, leases, or ownership-controlled transfer
objects. Display never traverses the live Widget tree or invokes application drop
callbacks, and Session/Widget code never manipulates native DnD resources directly.

No DnD-specific thread, polling loop, nested event loop, or per-drag task is added
merely to fit a platform API.

## Geometry And Presentation

Pointer targeting uses existing normalized logical coordinates. Future outbound native
DnD rectangles/hotspots capture logical geometry under LCBS and carry enough Surface
configuration provenance for safe conversion under `architecture/hidpi-model.md`.
Stale physical geometry is never reused across incompatible scale/configuration
changes.

DND-01 requires no drag preview. If target highlighting is needed, use ordinary
Widget/Window Theme/presentation and bounded repaint. A later internal drag preview
should reuse an existing Window-owned overlay if suitable; a backend-required native
drag icon remains Display/backend-owned.

## Boundedness, Safety, And Failure

- Same-target/effect motion is O(1) and should become a no-op before payload copy or
  repaint when semantics are unchanged.
- Motion may be coalesced only when it cannot erase required enter/leave/drop/cancel
  ordering. Discrete and terminal transitions are never silently dropped.
- No unbounded target list, event history, retry list, or payload buffer is added.
- External/native offers are untrusted: counts, lengths, encodings, identities,
  provenance, coordinates, and allocation sizes are validated before publication.
- Unknown formats are rejected as unsupported rather than coerced.
- External protocol failure is isolated to the transaction/backend owner.
- No automatic file open/execute/move/delete or URI activation follows from a drop.
- Callback/peer/native failures preserve the first causative failure; cleanup failure
  remains secondary.
- Teardown/cancellation bounds peer waits and releases all source/target/transfer
  ownership exactly once.
- Independent Windows/Sessions share no hidden DnD authority beyond the explicitly
  selected owner scope.

Long-run acceptance must show that 100,000+ repeated start/move/target-change/
cancel/drop operations return retain/resource accounting to baseline and do not grow
queues, diagnostics, transaction state, or memory through DnD ownership.

## DND-01. Backend-Neutral Internal Transaction — Complete

Implemented 2026-09-14 for the concrete same-Window demo consumer.

- Added public `Guiyom.DnD.Offer` with one 256-byte well-formed UTF-8 text format and
  `Cancelled` / `Rejected` / `Dropped` terminal values. The fixed-size Offer owns its
  bytes; no caller buffer is borrowed across an event or callback.
- Added default-no-op `on_drag_start`, `on_drag_accept`, `on_drag_drop`, and
  `on_drag_finished` Widget primitives rather than per-Widget registration/state.
- Window owns one generation-guarded transaction and one retained source/current
  target. Existing hit testing discovers the deepest eligible leaf; there is no target
  registry, Session scan, or full-tree DnD traversal.
- Press starts only when the source returns a valid Offer. Motion negotiates a changed
  target only; motion over the already accepted target is a strict O(1) semantic no-op.
  Release re-runs target discovery at the release coordinate before terminal delivery.
- Stored retains are storage-lifetime ownership, not logical admission. Hooks that may
  follow application reentry obtain fresh `retain_live` admission, and source/target
  destruction, detach, disablement, wrong-Window provenance, reset, focus loss, cancel,
  and Window teardown cannot publish a stale drop.
- Application hooks run after Window/Widget LCBS authority is released. DND-01 adds no
  DCTR command/retry/recovery state and no EBRA execution owner, task, timer, queue, native
  callback, or polling loop.
- The Selection demo adds a private demo-only source/target Widget pair whose labels are
  hit-test transparent so the enclosing DnD Widgets remain the semantic pointer targets.
  No production convenience DnD Widget or styling framework was introduced.

DND-01 is closed by the validation recorded in Current Checkpoint.

## DND-02. Interaction Hardening

### DND-02A. Accepted-Target Presentation — Complete

The accepted target receives one `on_drag_enter` callback after its retained
transaction publication and one `on_drag_leave` when that publication is replaced or
retired. Both hooks are default no-ops and execute outside Guiyom locks. Rejected
targets never receive them, and unchanged motion over the same accepted target returns
before negotiation, callback, or Window-level repaint work.

The demo target stores one local `drag_over` Boolean and requests repaint only on
Boolean transitions. Its ordinary and accepted fills use the existing neutral
`control_bg(Normal/Hovered)` roles; acceptance additionally increases the existing
border from 1 to 3 logical units so the state is not conveyed by color alone.
That DND-02A increment added no Theme token, Window overlay, timer, task, queue,
manager, registry, or base-Widget state. Deterministic transition and 100,000-motion stress coverage remains complete,
and authenticated Debian visual acceptance is recorded in Current Checkpoint.

Automatic drag threshold, same-Session cross-Window targeting, bounded ancestor
fallback, and richer drag preview remain unadmitted until a consumer requires them.
Each future item must preserve one explicitly owned transaction, no target registry,
no per-drag task/timer, and no full-tree scan.

## DND-03. Native Interoperability

When a maintained backend has a concrete external-DnD consumer, define the smallest
backend-neutral native contract for outbound start/cancel/result, inbound offer and
format metadata, enter/motion/leave/drop, effect negotiation, transaction/Window/
Surface provenance, bounded data-transfer ownership, peer failure, teardown, and only
if required native drag-icon capability.

Each backend owns its native protocol state behind its Display boundary. Unsupported
capability is reported explicitly rather than simulated with weaker semantics. Do not
force vendor-shaped types into core APIs or require all backends to use identical
mechanisms.

## DND-04. Validation And Native Acceptance

Headless lifecycle/isolation and long-run transaction coverage is substantially closed
as of 2026-09-14. The maintained DnD suite exercises `Input_Reset`, `Mouse_Cancel`,
`Focus_Out`, source and target destruction/disablement, target detach, active Window
retirement, two concurrent same-Session Window transactions, 100,000 unchanged motions,
and 100,000 complete mixed terminal cycles. Window retirement is checked with explicit
external participant retains so the test can observe that teardown does not invoke DnD
application callbacks after retirement begins. The long-run cycle returns source/target
retain accounting to zero after exact drop/cancel/reject and enter/leave counts.
Application callback failure behavior is also closed: failures injected at all six
current callback seams preserve the first causative exception, release known ownership,
and leave the next transaction usable. No concrete DND-01/02A stale-generation or
address-reuse path remains that can be exercised without manufacturing a DnD-only test
seam: participants are retained while published and no delayed DnD work survives a
transaction generation. Existing generic Widget lifetime tests own actual storage
address-reuse coverage.

Two DND-04 bullets are deliberately not separate gates for the current internal slice.
DND-01/02A adds no DCTR/event queue, so queue-pressure/coalescing correctness remains with
the existing Session/Event_Staging queue tests; a DnD-specific pressure gate becomes
necessary only if DND-03 introduces native transient handoff. Likewise internal DnD
stores no physical geometry, hotspot, Surface revision, or scale-derived state: it
consumes already-normalized logical pointer coordinates and re-hit-tests current Widget
geometry per event. Scale/configuration provenance therefore becomes a DnD gate only
when a future native drag icon/hotspot or other physical protocol geometry is admitted.
Native/visual gates remain separate.

Applicable gates include:

- debug/release warning-as-error builds;
- Ada SDK verification for public API changes and C ABI verification against accidental
  expansion;
- begin/cancel/drop/rejected-target cases;
- detach/reparent/destroy/Window retirement/Session teardown at every transaction edge;
- callback reentry, self-destruction, and exactly-one terminal outcome;
- stale/wrong generation and address-reuse lifetime regressions;
- offer-boundary and malformed external input tests;
- queue-pressure tests preserving discrete transitions while coalescing only safe
  motion;
- 100,000+ repeated cycles with retain/resource accounting at baseline;
- independent owning Windows/Sessions proving isolation at the implemented scope;
- scale/configuration change during active DnD without stale geometry reuse; and
- native peer stall/abort/teardown plus authenticated desktop acceptance for every
  backend whose external DnD support is claimed.

Sonbal display authorization is not weakened for native acceptance; operator-run
results from the authenticated desktop session are recorded separately.

## Explicitly Deferred

Until concrete demand: simultaneous/multi-pointer DnD, touch gestures, auto-scroll,
hover-open behavior, animated/custom previews, arbitrary MIME/plugin frameworks,
generic large streaming, cross-Session/remote DnD, automatic filesystem/URI actions,
history/persistence/undo, synchronous nested-loop peer reads, C API without a
consumer, and DnD-specific backend/plugin discovery.

## Completion Criteria

The first DnD capability is complete when one concrete application can perform an
internal source-to-target drop or cancellation with exactly one terminal result;
source/target lifetime races cannot leak or use stale storage; motion performs no DnD
registry/tree scan; payload/metadata ownership is finitely bounded; callbacks run
outside Guiyom locks; DCTR remains unchanged for the internal slice; LCBS remains logical
state/lifetime authority; EBRA retains Session/Display/Renderer separation; and
repeated/extreme/failure tests demonstrate bounded long-run behavior.
