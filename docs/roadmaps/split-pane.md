# Split Pane Roadmap

## Current Checkpoint

- Status: **SP-01/SP-02/SP-03 complete; Linux and FreeBSD functional native
  acceptance complete** as of 2026-09-17. The maintainer explicitly limits the
  final FreeBSD gate to functional behavior; visual styling/polish is tracked
  separately and is not an acceptance condition for this capability.
- `Guiyom.Widget.Split_Pane` is a public Ada SDK Widget with immutable
  `Horizontal`/`Vertical` orientation and one logical preferred split measured from
  the leading edge. Ordinary inherited child order is the complete two-slot
  relationship; a full Split_Pane rejects a third child during structural preflight,
  while capacity uses the existing validated Widget reparent contract.
- SP-01 keeps requested preferred split distinct from actual allocation-derived
  geometry. Two visible children reserve one 4-logical-unit divider, clamp against
  child minimums when possible, and use exact deterministic proportional forced
  compression toward zero otherwise. One visible child occupies the full allocation
  with no active divider.
- SP-02 owns only fixed interaction state. One committed geometry feeds the visual
  divider, a centered/clipped 32-logical-unit desktop activation band, hit testing,
  drag mapping, and focus indication. Horizontal Left/Right and Vertical Up/Down
  adjust by one bounded 8-logical-unit step. Existing child pointer capture has
  priority over divider hover; divider drag otherwise relies on ordinary ancestor
  pointer capture and adds no capture subsystem.
- Reset, disable, structural attach/detach, loss of valid divider geometry, and
  destruction retire transient hover/drag state deterministically. Drag motion and
  keyboard adjustment are strict no-ops when the effective split cannot change.
  Resize during drag revalidates the saved origin against the new legal split range
  before applying pointer displacement.
- SP-03 failure injection now stages arrangement-derived divider state until both
  child arrangements have succeeded. A child measure failure leaves the committed
  Split_Pane measurement unchanged; a later-child arrange failure may leave earlier
  child work completed under the shared non-atomic subtree contract, but does not
  publish a new Split_Pane geometry/divider state. Immediate retry succeeds.
- Headless long-run evidence covers **100,000 divider adjustments** with exact
  invalidation accounting and zero live-reference debt, **5,000 attach/reparent/
  teardown cycles** with **10,000/10,000 child finalizations and physical reclaims**,
  and a depth-128 nested chain in which each ordinary probe leaf is measured and
  arranged exactly once per traversal.
- Divider rendering reuses existing Theme `divider`, `text_muted`, `focus_ring`, and
  disabled foreground roles. Headless tests cover Light/Dark rendering and preserve
  the same logical 4/32-unit geometry at canonical 100/125/150/175/200 percent
  Surface scales; no new Theme metric or palette family was needed.
- Debug/release warning-as-error test and direct demo builds pass. Full restricted
  runners execute **108 suites / 698 cases / 3,418 assertions** with
  **3,418/3,418 assertions passing** in both profiles; only the unchanged 22
  no-display XCB authorization or peer-connection errors remain and diagnostics
  failures are zero. `rake verify-ada-sdk-interface` and
  `rake verify-theme-boundaries` pass; the public Ada SDK remains exactly **73 specs**.
- The canonical `rake verify-c-api-abi` entry still reaches protected Skia
  regeneration through `prepare-build`, so it was not used to weaken that boundary.
  In both debug and release, the same Rake static/shared build and verifier helpers
  rebuilt the canonical libraries from existing generated Skia artifacts and passed
  the C header manifest, static/shared symbol sets, dynamic export boundary, and
  shared-library identity/SONAME checks. Split_Pane adds no C ABI surface.
- Goal remains one interactive two-child split container without a Pane manager,
  divider child Widget, task/timer, queue, native control, registry, mutable global,
  or second layout/lifetime/input model.
- The demo `Layouts` page now contains scroll-accessible Horizontal and Vertical
  Split_Pane fixtures with full-pane Button children, interaction guidance, and
  tooltips. Debug/release warning-as-error demo builds pass after this fixture was
  added, so native acceptance no longer depends on ad-hoc application setup.
- Authorized Debian desktop acceptance on 2026-09-15 passed in a Wayland session
  (`XDG_SESSION_TYPE=wayland`, `WAYLAND_DISPLAY=wayland-0`, `DISPLAY=:0`), exercising
  the current XCB backend through Xwayland. Horizontal and Vertical divider drag,
  orientation-specific keyboard adjustment, Light/Dark presentation, and a maintained
  non-unit scale all passed without pane overlap or layout breakage. The maintainer
  noted that Split_Pane focus presentation is visually unsatisfactory and observed
  occasional child-Button flicker while dragging; neither changed functional
  acceptance, and their cause is deliberately not inferred here. Focus treatment is
  deferred to a later bounded UI/Theme polish review.
- FreeBSD SP-03 functional native acceptance completed on 2026-09-17 in the
  authenticated X11 desktop session against current source. The maintainer reports
  the Split_Pane functional checklist PASS, the 2x/non-unit-scale check PASS, and no
  new runtime/resource/lifecycle diagnostics. This closes the remaining functional
  native gate. UI appearance, focus styling, flicker/polish, and other visual-quality
  review are deliberately excluded from this acceptance and remain separate UI/Theme
  work. No ratio/weight persistence, arbitrary panes, cursor subsystem, or C API work
  is admitted by this closure.

## Minimum Design

Split_Pane is one interactive container Widget with exactly two direct child slots
and one divider between them.

The minimum orientations follow the existing Guiyom main-axis convention:

- `Horizontal`: children are arranged left/right and the divider moves on x;
- `Vertical`: children are arranged top/bottom and the divider moves on y.

The first slice owns only:

- two child relationships;
- orientation;
- one preferred split position measured as a non-negative logical extent from the
  leading content edge;
- the actual clamped divider position derived for the current allocation; and
- constant-size divider hover/press/drag/focus interaction state.

The preferred split position is not a floating-point ratio. Resizing preserves the
requested leading extent when possible and derives an actual position from the
current allocation and child constraints. Ratio-preserving resize policy, weighted
panes, resize bias, and proportional persistence remain deferred until required.

The Split_Pane does not create a generic pane hierarchy or arbitrary child list.
Nested Split_Pane values require no special mechanism: an application may simply use
another Split_Pane as one of the two ordinary children.

## Ownership And Child Lifetime

The two child relationships and relationship-local split metadata belong to the
Split_Pane container under the same structural LCBS authority that owns its child
relationships. Child Widgets retain their ordinary Widget lifetime and effective LCBS
boundaries; Split_Pane does not create a second child ownership model.

Attachment rules must be explicit and deterministic:

- each non-null child occupies at most one of the two slots;
- the same child cannot occupy both slots;
- a child already owned by another compatible Widget parent follows the existing
  validated `Widget.add_child` reparent contract when Split_Pane has capacity; a full
  Split_Pane rejects the third-child attachment during preflight before the source
  parent is changed;
- replacing/removing a child removes only Split_Pane-owned relationship metadata;
- reparent/detach/destroy follows the existing Widget lifetime and cached-boundary
  rules; and
- partial construction releases only ownership actually acquired.

No raw borrowed child pointer is retained without the ownership/lifetime protection
already required for container children. No `is_alive` shadow flag, generation
registry, or Split_Pane-specific reclamation list is introduced.

## Split State And Layout

The authoritative preferred split is logical state. The actual divider geometry is a
layout result for the current allocation and must not become a second independently
mutable value.

For one main-axis allocation, layout performs fixed-cost arithmetic:

1. derive the available inner main-axis extent;
2. reserve the bounded divider extent/hit region required by the current Theme and
   interaction contract;
3. obtain the two participating child measurements through their public measure
   operations;
4. clamp the preferred split against the representable range and applicable child
   minimums when space permits;
5. if the total minimum cannot fit, compress deterministically according to the
   existing forced-compression rule without changing the children's measured values;
6. arrange leading child, divider region, and trailing child with no overlap or
   unsigned underflow; and
7. retain only O(1) derived geometry needed for hit testing/drawing during the
   current committed layout state.

Zero, tiny, maximum, and forced-below-minimum allocations are normal layout inputs.
They must never cause negative extent, subtraction wrap, division, floating-point
rounding dependence, or unbounded retry. A child or divider may receive zero extent
when the parent allocation leaves no representable space.

The first implementation shall not cache child measurement graphs, layout histories,
or resize trajectories. Recompute from the current committed inputs in O(1) container
state plus the two ordinary child measure/arrange calls.

## Divider Geometry And Theme

The divider is an internal Split_Pane interaction region, not a third child Widget.
Creating a child solely for the divider would add an unnecessary Widget lifetime,
tree node, structural relationship, focus surface, and boundary acquisition.

One geometry calculation must feed arrangement, rendering, pointer hit testing, drag
mapping, and focus indication. A client-area resize cursor may consume the same
geometry only if a general backend-neutral cursor contract is independently
admitted. These paths must not recompute incompatible divider rectangles independently.

The visual divider may be narrower than its bounded pointer activation band when the
UI design requires it. Any invisible hit expansion must be centered on the divider,
clipped to the Split_Pane allocation, fixed/bounded, and documented as part of the
container relationship so it cannot grow into unrelated content unpredictably.

Do not borrow a Theme metric whose semantics are wrong merely to avoid one field. At
implementation time, reuse an existing semantically appropriate metric if one exists;
otherwise add the single smallest Split_Pane/divider metric required. Do not add a
Split_Pane palette family unless native/demo evidence shows the existing control,
border, focus, and surface colors cannot express the required states.

Rendering uses existing bounded Render_Command primitives. No new Renderer action,
SVG/image resource, Provider lookup, native control, or per-frame heap-owning visual
object is justified by the divider alone.

## Interaction Contract

Pointer interaction is limited to the divider region.

- left-button press on the divider begins one drag;
- press elsewhere in either child does not begin Split_Pane interaction;
- drag converts bounded pointer displacement into a new preferred split, clamped to
  the current legal geometry;
- release commits the final position and retires pressed/drag state;
- unrelated pointer buttons do not mutate split state;
- input reset, disable, detach, destruction, or loss of a valid divider region retires
  stale drag state deterministically; and
- motion with no effective split change is a strict logical no-op.

No drag history or velocity is retained. There is no animation, inertia, snap grid, or
per-drag scheduler in the minimum slice.

Dragging alone is not the only operability path. Split_Pane must provide a bounded
non-drag adjustment path suitable for keyboard use. The minimum direction is that the
Split_Pane itself owns divider interaction focus and adjusts by a small logical step
with the applicable arrow keys. A separate focusable Divider Widget is not introduced
merely for this purpose. Exact key bindings and step value are frozen with the first
consumer and UI acceptance rather than speculated now.

Programmatic set/get of preferred split is part of the semantic surface when required
by the first consumer and follows the same validation/clamping contract as interactive
changes.

## DCTR / LCBS / EBRA Mapping

### DCTR

Split position, child arrangement, divider hover/drag/focus, and repaint/layout
obligations are logical Widget state. SP work adds no Display-control command, ready
slot, snapshot-recovery state, retry owner, or Split_Pane-specific command queue.

A normal layout/paint consequence may eventually use existing presentation transport,
but the split mutation itself is not DCTR state and does not gain snapshot-recovery
semantics.

### LCBS

Structural child relationships, preferred split, interaction state, measurement,
arrangement, and derived divider geometry remain under the existing effective Widget
LCBS rules.

Operations validate first, acquire the exact required authority/lifetime protection,
commit coherent owner-local state, release authority, and only then schedule dependent
layout/paint or invoke external code. Possessing Split_Pane authority does not grant
private access to a child's unrelated mutable state; child measurement/arrangement
uses the ordinary public Widget operations and established cached-boundary rules.

Do not call application callbacks, native APIs, Renderer/Provider operations, blocking
work, or unbounded allocation while a Widget LCBS boundary is held. No second lock is
added solely for Split_Pane.

### EBRA

Split_Pane has no execution-loop affinity. Existing Session input delivery supplies
processing opportunities, Widget logical work is protected by the existing LCBS model,
and rendering consumes immutable Render_Batch state through the existing Renderer
boundary.

No Split_Pane task, worker, polling loop, continuation queue, native callback owner,
or "must run on main thread" rule is introduced. Renderer and Display never traverse
the live Split_Pane child graph or mutate split geometry.

## Failure Model

Split_Pane follows the repository failure model rather than defining local recovery
semantics.

Internal contract violations include impossible slot ownership, wrong-owner detach or
release, invalid structural state, stale lifetime use, and arithmetic states that the
validated contract says cannot occur. They are not converted into no-op success or
fallback layout.

Ordinary invalid application values are rejected before authoritative mutation when
the public operation documents rejection. A requested split outside the representable
current allocation may instead clamp only when clamping is the documented semantic
operation; rejection and clamping must not be mixed ambiguously.

Construction/replacement failure releases only successfully acquired child ownership
and preserves the first causative failure. Cleanup failure remains secondary; ambiguous
ownership is not freed.

Layout follows the existing container failure contract: arrangement of a subtree is
not falsely advertised as an atomic transaction. If a child measure/arrange hook fails,
the receiving Split_Pane does not fabricate a completed geometry result; root layout
remains pending according to the common layout model, and already completed child work
is handled by that model rather than by a Split_Pane-specific rollback engine.

There is no retry/fallback/quarantine mechanism in the minimum feature unless a later
concrete failure demonstrates one is required. Any such mechanism must name its owner,
bounds, cancellation, and diagnostic behavior before admission.

## Performance And Extreme-Scale Requirements

Split_Pane overhead is O(1) per instance aside from the two ordinary child operations.

- exactly two direct child slots; no arbitrary pane collection;
- fixed-size split/divider interaction state;
- fixed-count hit testing and render commands;
- no whole-Window/Session scan;
- no per-motion allocation after normal initialization;
- no layout history, retry list, event history, cache, or global registry;
- checked/saturating extent arithmetic with no signed/modular overflow dependence;
- equal split assignments and clamped no-op drag motion schedule no redundant work;
- repeated focus/drag/reset/disable/destroy cycles return all transient state and
  lifetime accounting to baseline; and
- nested Split_Pane complexity follows the actual Widget tree depth only; one instance
  does not recursively scan descendants beyond ordinary measurement/arrangement.

Long-run acceptance includes at least 100,000 divider adjustment operations and
repeated construction/attachment/reparent/teardown cycles without retained-state or
memory growth attributable to Split_Pane.

## SP-01. Two-Child Layout Contract — Complete

Activated explicitly by the maintainer on 2026-09-15.

1. Freeze the smallest two-slot child API, orientation spelling, and preferred-split
   semantic value required by that consumer.
2. Implement structural attach/replace/remove with existing Widget ownership/lifetime
   rules and failure-safe rollback.
3. Implement deterministic measure/arrange for both orientations, including zero,
   tiny, forced-compression, maximum, hidden-child, and child-replacement cases.
4. Keep preferred split distinct from actual allocation-derived divider geometry.
5. Add deterministic arithmetic/lifecycle tests before pointer interaction.

SP-01 closes only when layout is correct without divider dragging.

### SP-01 closure

SP-01 is complete. The public surface intentionally adds no slot manager or replacement
transaction: inherited ordered child ownership is sufficient for exactly two panes.
The implementation stores only orientation, preferred split, actual split, divider
geometry, and one divider-valid flag. Measure/arrange work is O(1) apart from the two
ordinary child calls; draw still contains only the two child draws and adds no divider
presentation before SP-02. Aggregate measurement saturates rather than wraps, and
forced compression uses exact integer proportional arithmetic with no floating point.
The debug/release and boundary-verifier evidence is recorded in Current Checkpoint.

## SP-02. Divider Rendering And Interaction — Complete

1. Add one bounded divider geometry/hit-test model shared by render and input.
2. Add hover/pressed/drag state with no Divider child Widget.
3. Implement left-button drag and strict no-op behavior for unchanged/clamped motion.
4. Implement input-reset/disable/detach/destroy cleanup.
5. Add the minimum keyboard/non-drag adjustment path and visible focus treatment.
6. Validate Light/Dark and scale transitions without stale cached pixel geometry.

### SP-02 closure

SP-02 is complete. The visual divider remains 4 logical units while its desktop
activation band is a bounded 32 logical units, centered on the divider and clipped to
the current allocation. The Split_Pane itself is focusable and renders the activation
band with the existing focus-ring role; no divider child or cursor contract was added.
Pointer drag and the 8-unit orientation-specific arrow-key path share the same legal
minimum/maximum split state derived by arrangement. Child capture remains authoritative
when a child interaction is already active. Reset, disable, detach, invalid geometry,
and destruction clear transient state. Debug/release deterministic coverage includes
Light/Dark, five canonical scale values, child routing/capture, drag clamp/no-op,
keyboard focus, and resize-during-drag revalidation. Evidence is recorded in Current
Checkpoint.

## SP-03. Stress And Native Acceptance — Complete

Applicable gates include:

- debug/release warning-as-error test and demo builds;
- Ada SDK verification for any public API change and C ABI verification against
  accidental expansion;
- both orientations and child-slot replacement/removal;
- zero/tiny/preferred/extreme allocations and arithmetic boundaries;
- child measure/arrange failure behavior consistent with the shared layout contract;
- detach/reparent/destroy during or immediately around divider interaction;
- non-left input, reset, disable/re-enable, focus, keyboard adjustment, and repeated
  drag cycles;
- 100,000+ adjustments with stable resource/lifetime accounting;
- nested Split_Pane layouts demonstrating work proportional to actual tree structure;
- demo functional review for divider drag, keyboard adjustment, hit behavior, and
  non-unit scale; and
- authenticated Linux Wayland/Xwayland and FreeBSD X11 functional acceptance when
  maintained native sessions are available. Visual styling/polish is a separate gate.

### SP-03 headless closure

All repository-side SP-03 gates are closed. Failure-injected measure/arrange behavior,
100,000 adjustments, 5,000 ownership cycles, nested depth-128 traversal, debug/release
test and demo builds, Ada SDK/Theme boundaries, and equivalent canonical C ABI checks
from existing generated Skia artifacts all pass. The `Layouts` page supplies the
Horizontal/Vertical native acceptance fixtures inside a vertical Scroll_Viewport so the
800x600 demo window can reach both examples. The authenticated Linux and FreeBSD
functional desktop gates are now closed by maintainer-run native evidence; restricted
Sonbal execution was not treated as a substitute for that evidence.

Sonbal desktop authorization was not weakened for native acceptance; operator-run
results are recorded separately.

## Explicitly Deferred

Until concrete demand: more than two panes, arbitrary pane collections, collapse/
expand buttons, snap points, ratio/weight persistence, resize-bias modes, min/max APIs
beyond ordinary child size policy, animated divider movement, touch/multi-pointer
policy, synchronized split groups, docking, tabbed panes, detachable/floating panes,
layout serialization, native splitter controls, a Split_Pane-specific client cursor
contract, accessibility-provider-specific APIs, and C API exposure without a consumer.

## Completion Criteria

The first Split_Pane capability is complete when one Widget owns exactly two child
relationships and one deterministic divider; preferred split and actual layout remain
coherent under existing LCBS/lifetime rules; drag and keyboard adjustment cannot leave
stale interaction state; zero/extreme/failure cases preserve the shared layout and
failure models; no manager/registry/task/queue/native control/divider child/global
state is added; DCTR remains unchanged; EBRA remains the existing Session/Renderer/Display
execution model; and long-run/native acceptance demonstrates bounded behavior.
