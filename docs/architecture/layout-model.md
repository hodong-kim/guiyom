# Layout and Size Model

Status: proposed architecture contract.

This document defines the minimum backend-neutral layout and size invariants for
Guiyom.  It does not freeze exact Ada record layouts, public API declarations,
or an implementation sequence before implementation evidence exists.

## 1. Scope

The layout model separates five concepts:

- `Measure_Constraints`: temporary limits supplied by a parent;
- `Size_Policy`: persistent Widget-owned size intent;
- `Measure_Result`: intrinsic size composed with policy and parent constraints;
- `Geometry`: parent-committed position and extent; and
- `Child_Layout_Options`: relationship state owned by a container for one child.

These concepts belong to logical Widget layout.  Container `gap` and
`padding` are also logical layout state.  Generic child `margin` is not part of
the current minimum contract.  Native top-level Window size control is a
separate Window and Display protocol.

Configurable shrink factors, basis and order properties, CSS-style margin
collapsing, a complete Flexbox model, compatibility wrappers for superseded
APIs, and other advanced layout features are outside this minimum contract.

## 2. Core value semantics

A coordinate is a signed logical position.  Negative coordinates are valid for
translated or clipped content.

An extent is a non-negative logical length.  Width, height, gap, spacing,
padding, and finite size limits are extents rather than positions.  A size
contains one horizontal and one vertical extent.

In this contract, `gap` means space inserted by a container between adjacent
participating children or tracks.  Existing APIs may spell that value
`spacing`.  `padding` means the inset between a container's content edge and the
inner rectangle used to measure and arrange children.  When asymmetric padding
is represented, its left, top, right, and bottom components are independent
non-negative extents.  Theme control padding or spacing is component-internal
visual/layout data and does not implicitly become generic container state.

Geometry contains a position and extent in the parent's local coordinate space.
It is an arrange result, not persistent user size intent and not native Window
size authority.

A top-level Window is the layout root, so its committed Geometry origin is always
client-local `(0, 0)`. Native client-size observation supplies the root layout
extent, not a desktop position. Application-facing Window creation and recovery
therefore carry no generic Widget `x/y`, and raw root arrange/geometry inspection
is not part of the public Window facade. Test-only seams may synthesize Geometry
for deterministic layout regressions, but that state is never native placement
authority.

The exact Ada representation may change, but these semantic distinctions are
mandatory.  External conversion is checked.  Negative dimensions are invalid
input and are not silently converted to zero.

Unspecified and unbounded are explicit states.  Zero, negative values, and large
finite sentinels shall not encode either state.

## 3. Measure constraints

`Measure_Constraints` defines a complete interval on each axis:

- the minimum is finite and non-negative;
- the maximum is finite and non-negative or explicitly unbounded;
- a finite maximum is not below the minimum; and
- zero is a valid finite minimum and maximum.

Parent constraints contain no unspecified state.  Unspecified intent belongs to
`Size_Policy`.

Invalid constraints fail before intrinsic measurement begins.  Unbounded
measurement means only that the parent supplies no finite upper bound; it does
not authorize unbounded allocation.

## 4. Intrinsic measurement and size policy

Intrinsic measurement produces a minimum and preferred size.  On each axis:

```text
0 <= minimum <= preferred
```

The minimum is the smallest useful content allocation before forced clipping or
loss becomes unavoidable.  The preferred value is the content's natural
allocation in the supplied measurement context.  Intrinsic measurement may
depend on constraints, such as when text wrapping changes content shape.

Intrinsic measurement does not apply persistent policy, perform final parent
clamping, commit Geometry, or resize a native Window.

`Size_Policy` is persistent logical Widget state.  Minimum and preferred intent
may be unspecified or finite.  Maximum intent may be unspecified, finite, or
explicitly unbounded.

All specified finite values are ordered consistently.  Invalid policy is
rejected synchronously and is not reordered, clamped, or silently weakened.
Setting an equal policy is a no-op and schedules no layout work.

## 5. Measure composition

The non-virtual measure operation owns composition.  Per axis it:

1. validates parent constraints;
2. obtains and validates intrinsic minimum and preferred values;
3. resolves unspecified policy from the intrinsic result;
4. applies a finite policy maximum;
5. applies a finite policy minimum without exceeding the resolved maximum;
6. selects the policy preferred value when specified, otherwise the intrinsic
   preferred value;
7. clamps that preferred value to the resolved policy interval;
8. applies the parent constraint interval last; and
9. commits the complete `Measure_Result` coherently.

Parent constraints are the final allocation authority.  A parent may force an
allocation below a child's measured minimum or above a finite policy maximum.
That condition represents forced clipping or expansion and does not mutate the
child's persistent policy.

The committed result satisfies:

```text
constraints.minimum <= result.minimum <= result.preferred
```

When the parent maximum is finite:

```text
result.preferred <= constraints.maximum
```

A container invokes the child's public measure operation and does not read or
write the child's private measurement fields.

## 6. Measurement and arrangement ownership

Measurement and arrangement are logical operations under the effective Widget
LCBS boundary.  Each operation:

- protects the Widget from physical reclamation for the call duration;
- acquires the exact cached effective boundary;
- validates lifecycle while that boundary is held;
- performs one coherent logical operation; and
- releases the exact boundary captured at acquisition.

The effective boundary is not rediscovered from the current parent during
release.  A short-lived liveness pin protects storage but does not add logical
ownership.

### 6.1 Measurement hook

A derived Widget supplies intrinsic measurement only.  The public operation
validates and composes the result, then commits it.  Derived code shall not
publish a shared desired-size field directly.

### 6.2 Arrangement hook

Arrange is the only public operation that commits Widget Geometry.  The derived
hook may arrange children and update private layout caches, but it does not
commit the receiving Widget's Geometry.  The public operation commits Geometry
exactly once after the hook succeeds.

If the hook fails, the receiving Widget retains its previous Geometry.  Children
arranged before the failure may already have newer Geometry; subtree arrangement
is not a transaction.  The root layout remains pending, and no new render
snapshot is published until a complete pass succeeds. Application callers do
not manage a layout transaction. Window-owned Prepared layouts separately
stage candidate resources outside LCBS, validate captured root/child provenance
under Window LCBS, and use a single final root Geometry/measure/pending commit
after their validated child commits. The same root guard and final commit
apply to direct and Scroll prepared shapes; Scroll alone adds its paired axis
guard. Unexpected failure after *any* child publication begins quarantines
the Window rather than treating partial Geometry as retryable stale input.
Generic subtree atomicity is not yet provided by legacy arrange.

Prepared Text_Field range geometry is an owned value vector inside its existing
presentation snapshot. Empty visible presentations allocate no box buffer;
hidden intrinsic-only presentations have no geometry variant. The aggregate
selection/preedit highlight/underline length is capped at 4,096 before append;
length comes from the vector itself, not a separately updated counter.
Provider queries and appends occur off LCBS. A preparation failure preserves
the old published snapshot and leaves partial private geometry with its
Candidate for one-shot settlement. Publication transfers only snapshot
ownership, never copies a vector or adds a second resource owner. Normal
snapshot destruction clears its paragraph before finalizing geometry storage;
uncertain paragraph release retains the entire snapshot and is not retried.
Ada designated snapshot size excludes the dynamic box buffer; requested heap,
allocator overhead and resident memory are separate observations.

Prepared Box child slots use actual-arity storage in the existing limited
Candidate; the capture ceiling remains 256, independent of the Window tree
budget. A 257th child is rejected before acquiring the parent hold or allocating
slot storage. After recording the parent hold, capture reserves and sizes
null/default slots before child ownership begins, then publishes the count.
Every child retain or candidate-ownership write uses a stable durable vector
Reference acquired first. Populated slots are never resized, copied or cleared.
Preparation and publication do not transfer slot-buffer ownership.

Within the admitted ordinary or intrinsic Box owner subset, an inactive child
slot owns only its direct Widget hold
and revision/local-visibility/grow witness: no child Candidate or borrowed
external-owner flag is created. Capture establishes an exact child boundary
lease after recording the durable hold and before logical child reads, while
the original root and Box leases remain held. The nested release is attempted
once; valid cleanup cannot reach final root unlock/reclamation, and invariant
failures retain the existing fail-closed policy rather than being suppressed.
Prepare/allocation/publication/completion and warm reuse skip inactive child
work, preserving its existing Measure, Geometry, presentation and cache state
instead of publishing zero or evicting a Field snapshot. Current direct-child
identity/revision checks and settlement of its hold remain. Fresh whole-root
admission still proves every current inactive descendant; no old unretained
deep pointer is saved. This is a child-slot contract, not preservation of a
directly Window-owned hidden Box's own cache. An intrinsic page entry forces
only its root to participate; descendants still follow their own local visibility.
A nested Box is captured only when its slot participates, so intrinsic mode
does not force an inactive nested subtree. Existing Window/Stack shape and
depth budgets and independently owned external bridges remain unchanged. Preserving an old presentation may retain more memory; this is not
a memory-reduction or speed claim.

Settlement records resource release outcomes in those same slots. A repeated
fully settled call is a no-op; a repeated uncertain settlement rejects before
any further child work. Failed release retains the Candidate and slot buffer,
including unresolved ownership, rather than letting a container finalizer retry
resource destruction. Only disposal after all child and parent owners are
certainly settled frees the vector buffer with the Candidate. Default component
finalization releases storage, not pointed-to Widget or provider ownership.
Candidate designated bytes exclude this dynamic buffer; observed allocation
capacity/requested bytes are not a portable exact allocation bound. Neither
this storage change nor its direct-Candidate probes expands shape admission.

Within the admitted Prepared set, Window owns a bounded root-child
plan whose entries borrow (but never own) existing Box, Form, Grid and
Scroll candidates. Its ordered preparation and full-child freshness
checks precede callback-free publication under the original Window
boundary; paired Scroll axes additionally require their original guard.
The plan is cleared before any candidate lifetime/resource settlement.

The current whole-Window Prepared budget is **512 descendants**, excluding the
Window itself. Complete original-root metadata and qualified ancestry proofs
use that shared bound. The independent direct-root child plan remains 256;
Box immediate children and Form children/rows remain 256. List pooled rows,
Flow immediate children and Tab headers each retain a separate local ceiling
of 256 rather than inheriting the larger whole-tree budget. Menu_View retains
its separate maximum of 253 Column rows and weighted row-node cost 253 (one
per separator, two per item with its owned Label). A larger whole-root budget
does not grant a new child kind, page grammar, nesting level or local arity.
Under current original-root authority, Window applies
`Box.Prepared.child_count_supported_locked` to the Box's existing local limit
before candidate capture or Provider preparation. This preflight covers direct
and recursive Box admission and the explicit Stack traversal paths. An oversized
Box selects clean whole-root Legacy refusal even when its complete descendant
census fits within 512; the arity predicate grants no additional topology.

Window's mixed external-owner collection has eight slots. The normalized axis
guard admits at most fifteen distinct real axes: the actual seven paired Views
and one single-axis List consume eight owner slots and fifteen guarded axes.
Pure Viewport pair wrappers and the existing independent direct-Row View family
remain limited to seven pairs; no eighth Viewport pair is granted. Unrelated
manual Contexts are not silently added to the Prepared transaction. Original
root authority, one ordered owner partition, whole-batch axis validation,
child-before-parent publication and terminal uncertain-cleanup quarantine are
unchanged. Admission always uses the current all-hidden realized census;
additional List pool growth can exceed 512 and select Legacy even when the
same page previously admitted at a smaller allocation.

Window's Scroll candidates have one durable, fixed-capacity owner collection.
Its index range uses the mixed external-owner capacity of eight; this storage
bound is not an admission rule. A Box Container_Stage
borrows a contiguous first-index/count range, and a direct Scroll stage borrows
one index. The stage never copies ownership or releases a candidate. Exact
Widget/parent identities, constraints and measurement-only mode remain with the
owning slot; the original root and axis freshness checks still govern use.

Nested publication resolves candidate and axis arrays in durable owner-index
order. Before axis locking, stage ranges must form a complete ordered partition
of the admitted owner slots, with no gaps, overlap or surplus. Existing exact
shape authorization and whole-root/candidate freshness remain separate gates.
Independent direct Scroll/Bar Rows and the bounded nested sidebar/known-page
composition share the mixed collection while retaining at most seven Viewport
owners; the eighth mixed slot can carry the single-axis List. The sidebar
counts toward that limit; every selected or hidden known page View counts too.
One ordered Multi_Guard validates every expected axis and proposed geometry
before the first write. Hidden entries propose their expected geometry unchanged
and publish only intrinsic measurements. The existing single-owner order remains
Menu/Box, then axes/View, then root; the multi-owner order is all axes, then
each stage's Menu/Box/View range, then root. The standalone Viewport Pair_Guard
route is unchanged. Publication-start marking, post-child failure handling and
uncertain-release quarantine retain their existing semantics.

Reservation advances the bounded owner count before fallible candidate creation,
so cleanup can see every attempted slot even if its candidate remains null.
Final-allocation recapture settles and disposes the old candidate only when
release is certain, then replaces that exact slot. Borrowed stages resolve the
slot rather than retaining an obsolete candidate pointer. The root-child plan
is cleared before settlement. Slots and their count are cleared only after
certain release; an ambiguous release preserves the durable owner and the
existing terminal Window quarantine, without a second destructive attempt.

The eight-slot mixed storage bound does not by itself authorize a graph. The
independent root-Row family below still admits at most seven Viewports. Existing
page topology predicates remain mandatory; whole-tree and local limits are
separate as specified above.

Whole-root admission proves the complete current child-vector tree before
any logical shape or Scroll/page discovery. Under the uninterrupted original
Window LCBS, the existing publication-metadata primitive proves exact root
identity/generation before reading each node's lifecycle, parent, factory,
revision or children. A fixed borrowed worklist checks remaining capacity
with Count_Type arithmetic; the Window itself is excluded from the 512-descendant
budget, and the separate direct-root capacity is unchanged. Every valid-tree
descendant, including hidden nodes and owned Labels, is counted once. No heap
owner or retain is added. Malformed repeated edges remain bounded; this is not
a new graph-repair or uniqueness contract. Logical validation then reuses that
fresh authority proof and retains parent/membership and shape checks without
recounting. The proof cannot survive an LCBS interruption; publication and warm
reuse still perform their current-root preflight. Unsupported shapes, candidate
ownership, axis transactions and failure/quarantine rules are unchanged.

Nested candidates retain their own unique ownership and value-only
layout planning. One existing Box.Prepared candidate may exclusively own one
immediate nested Row/Column Box.Prepared child, including inside a Form cell.
The parent sequences its child's off-LCBS stages, callback-free publication,
completion, and lifetime settlement. Window admission counts all visible and
hidden descendants within its 512-descendant budget and rejects a third Box level
and unsupported deeper Form/Box combinations before Provider work. Nested stale or retiring
children reject the entire prepared root; ambiguous child-resource release
remains with the original Box owner for quarantine. A directly Window-owned
Row/Column Box.Prepared additionally owns a direct exact 2x3 Button Grid
candidate alongside supported Label, Frame, Row/Column and control siblings.
The same Grid.Prepared uniquely owns its Buttons and Labels; its exact
bounded sibling position/count and descendant revisions remain witnesses,
not a new layout authority. The Box computes the parent allocation before
Grid publishes, and the original Window owns final root publication. A
Grid inside nested/Form-owned Boxes, or Form inside nested/Form-owned Boxes,
remains whole-root Legacy. One *directly Window-owned Box* may also own a visible
Frame -> Row/Column -> supported leaves. Frame.Prepared retains its
border, theme and child freshness witness, receiving only an immutable
nested-Box measurement and delegating the derived child constraints/
allocation to its original scalar Frame arithmetic. The enclosing
Box.Prepared alone owns, publishes, and settles the Frame's internal
Row/Column Box.Prepared candidate. Its depth ends there: a further nested
Box, Grid, Form, or hidden Frame/Box child forces whole-root Legacy before
Provider work. No Frame/Box dependency cycle, separate layout planner,
extra lock, or application transaction is introduced. Exactly one visible
Form may also occupy any direct sibling position in that Window-owned Box.
The Window, not Box.Prepared, exclusively retains the Form.Prepared candidate
and every Form-owned cell/resource; the Box retains only its ordinary child
Widget witness and accepts the Form's immutable intrinsic measure. The Form
first prepares natural and width-constrained measurement using the Box's
original scalar child constraints; the Box computes final sibling allocations;
the Window then hands the Form its final rectangle for its existing allocation-
width-dependent cell pass, all outside LCBS. Full-root admission and both
candidate revision/boundary witnesses precede the Window's single callback-free
commit. Form ownership settles before parent Box ownership; an uncertain Form
release quarantines the original Window and retains its parent Box.
A second/hidden Form, a Form in a nested or Form-owned Box, and Form-cell
Boxes in this *nested sibling* shape are not admitted. The existing direct
Window-owned Form still supports its separately bounded Form-cell Boxes.
No Box.Prepared -> Form.Prepared dependency, additional mutable global
state, layout solver, lock or application transaction is introduced. This
does not grant arbitrary-depth prepared layouts or rollback to legacy
subtree arrange. A directly Window-owned Row/Column Box may own one
bounded Stack of **2–12 pages** as a sibling (including next to the
sole Form and Grid). Pages are exact direct Buttons or bounded Columns;
multiple Columns may coexist within the unchanged **2–12 total page** limit. A non-scroll Column admits **1–256 direct
children** from the closed intrinsic-capable leaf subset: exact Label, Button,
Hyperlink, Text_Field, Progress_Bar, Scroll_Bar, collapsed Combo_Box, Check_Box,
Radio_Button, Switch, Image and Image_Button. One nested Row or Column
level may contain **0–256** such leaves, with no further Box nesting and no
Viewport in this generic branch. The bounded Frame container exception below
uses the same existing Box-depth allowance; it does not add a leaf kind. These direct arities remain subordinate to
the root-excluded 512-descendant whole-Window budget, including private
owned Label nodes. Existing known Scroll-page grammar remains a separate
branch; generic composition does not infer new external owner bridges.
The former Overview, Framework and Basics control-prefix shapes are instances
of the non-scroll grammar, not ordinal-specific exceptions. In the existing Basics Scroll-page branch, the eleventh
Row(Scroll_Viewport(Label), vertical Scroll_Bar) joins the original
Window-owned dual-axis-pair publication for both selected and hidden
Basics Columns. The selected Row arranges normally; the hidden Row
publishes only scalar measurement and exact cache witnesses with
no Geometry or Scroll Context writes. The hidden Text_Field's prepared
measurement owns its captured layouts/presentation with no Geometry,
cursor-rect or native caret flush. Its intrinsic capture and current preflight
require a locally visible Field whose effective visibility is hidden under the
exact retained root LCBS. The shared private visibility helper proves each
intermediate ancestor's boundary/generation before reading its visibility;
the existing limit is four intermediate ancestors, excluding Field and root.
The root's own visibility is not folded into the result. Default-scope intrinsic capture refuses a fully visible, locally hidden or
over-depth Field before retaining inputs;
current preflight repeats the intrinsic-mode check after exact self authority
and captured-input checks. The default-scope cache uses the same four-ancestor bound.
This is current visibility, not ancestor revision history: whole-root/container
preflight still owns ancestor-ABA validation. Caller participation and staged
ancestor visibility remain separate; this does not activate an inactive
ordinary Box subtree. Ordinary Field candidate behavior and storage are unchanged. Generic page
admission additionally calls the Field-owned ancestry capability query under
fresh, complete original-root authority. This no-Provider query proves the
same four-ancestor bound independently of local participation; it neither
activates an inactive slot nor substitutes for intrinsic capture/current mode
checks. Over-depth graphs refuse before candidate or Provider work. The hidden Hyperlink's owned
Label similarly publishes only measurement, with a separate non-Geometry
cache-validity witness. Legacy Hyperlink measurement invalidates both
witness kinds. Every Button retains its owned Label. No second nested Box level, generic Viewport or unsupported leaf family is
admitted. Removing the sole-Column restriction applies to the existing Stack
owner wherever its enclosing Box route is already admitted, not only Menu
shells. This includes the existing Layouts-mode Viewport content Column
with Stack at its eighth slot: its outer View owner is unchanged and the
additional generic pages contribute no external pairs. The widened Stack
grammar does not independently authorize external Viewport bridges there. Stack.Prepared exclusively owns the Column's
Box.Prepared candidate, which exclusively owns its nested Row/Column
Box.Prepared stages and participating leaf candidates. This directed
ownership introduces neither a cycle nor another root publisher.
Under original loose child constraints, all selected and hidden
pages contribute to Stack's component-wise maximum measurement.
Only the selected page receives relative
(0,0,allocation.width,allocation.height) allocation via Button.Prepared
or the existing Box.Planning. Hidden Button, Column and nested Row
candidates publish **measurements only**, preserving all previous
Widget Geometry, including each privately owned Label. Button owns distinct
ordinary and intrinsic cache validity. Its intrinsic cache revalidates the
owned Label's exact membership, boundary/generation, parent, input revision,
factory, Theme/scales and matching intrinsic Label cache; Legacy Button measure
invalidates both mode flags. Hyperlink likewise selects its owned Label cache
by publication mode, not the caller's ancestor-visibility hint. Membership is
proved from the owner before acquiring the Label's exact-boundary authority;
private Label topology is read only after that proof. Whole-root admission
remains the prerequisite for the public internal topology predicates.

The exact built-in Drag_Surface is a Box-owned directed leaf, including the
already-supported ordinary Stack Column page and its bounded Row/Column children.
It is not a generic direct-Window control and does not widen the inner Stack's
Button-only grammar. Complete original-root metadata, factory and node-budget
proof includes every hidden descendant before private topology reads. Admission
requires the original exact childless Label, or the permanent empty state after
that Label was detached; it does not authorize arbitrary or derived children.

Drag_Surface.Prepared retains one Surface hold and owns one optional
Label.Prepared candidate. Capture fixes ordinary or measurement-only mode and
copies Theme metrics, scales, size policy, constraints and original authority.
Its once-only initial, measurement and publication preparation stages forward
the corresponding Label stages off the root LCBS; scalar composition uses the
same floor, inset-constraint and whole-allocation centering helpers as Legacy.
The dependent measurement/publication stages retain their ordered attempt flags.
An ordinary participating candidate needs its final allocation before publication;
intrinsic set_allocation refuses before consuming that attempt. Locally inactive
surfaces do no typography or Geometry work. A locally visible surface on a hidden
page participates intrinsically, including its owned Label's established hidden
measurement semantics. A permanent empty surface retains its Theme-derived floor.

Currentness revalidates original parent, boundary/generation, input revisions,
Theme/scales, factory and exact child membership/authority. Ordinary and intrinsic
live receipts remain distinct, with the matching child receipt required. Paint-only
drag-over intent is not a layout input. Publication follows fresh complete-root
validation under the same authority, does not acquire another Widget lease under
mixed axis guards, and publishes the child before the Surface. Intrinsic publication
updates the Surface measurement/receipt and the Label intrinsic receipt/resources
without changing either Geometry; ordinary publication also commits Geometry.

Settlement occurs off root and drains the Label candidate before releasing the
Surface hold. Failed child cleanup keeps the enclosing owner obligation alive;
uncertain disposal or hold release is quarantined, never retried through the old
pointer. Disposal requires certain settlement. This owner adds no Window DnD
session, callback dispatch, scroll axis, paint-policy change or additional root
publisher. Ordinary callbacks and borrowed-context lifetime remain governed by
the DnD component contract.

Button, Hyperlink and Scroll_Bar reject intrinsic-only set_allocation before
changing attempt flags or candidate state. Repeated refusal does not prevent
later intrinsic publication. Owned hidden Button/Hyperlink Labels retain their
existing Legacy measurement semantics; hidden Scroll_Bar measurement does not
configure its manual Context. The inherited About-dialog Hyperlink intrinsic
route retains its no-Geometry contract. Staged parent recomposition changes
scalar constraints without repeating Provider typography. This normalizes
existing leaf owners; it does not independently authorize additional shapes.

The collapsed exact built-in Combo_Box owner separately supports intrinsic-only
measurement. Its existing Candidate retains the same Combo hold, owned Label
hold and one Label.Prepared candidate. Mode is a scalar candidate/cache stamp,
not another resource owner. Participating intrinsic capture measures the owned
Label even if that Label is locally hidden, matching Legacy Combo measurement;
the enclosing owner still decides whether the Combo slot participates. The
separately qualified Box integration admits this exact collapsed owner among
its intrinsic leaves; expanded/derived Combo and unsupported page shapes
remain refused.

Receiver-owned membership precedes exact Label-boundary acquisition and private
Label topology reads. Current/cache validation rechecks membership, parent,
generations, factory, input/Theme/scales and matching mode. Intrinsic publication
updates Combo measurement/cache and delegates the existing Label measurement
publication, including its layout/paragraph and prepared cache updates,
preserving both geometries. Ordinary defaults and existing Form dependency
stages remain; prepare_measurement/prepare_publication are not new mode owners.
Intrinsic set_allocation refuses before changing attempt flags or preparation
state. Expanded or derived controls remain unsupported by this exact owner.

Ancestor/Stack-selection history remains an enclosing original-root/container
preflight obligation; the leaf does not claim a separate ancestry transaction.
Successful repeated settlement is a no-op, while an uncertain settlement
attempt rejects before touching the child candidate again. Existing durable
release order and disposal refusal are preserved. No popup, item scan, List
adapter, selection callback or native input/viewport pipeline is captured or
changed. These owner semantics neither widen current page admission nor imply
a complete additional Demo page, a heap saving or a performance improvement.

The existing shared Check/Radio/Switch owner separately supports intrinsic-only
measurement through its three thin Prepared wrappers. Candidate and shared
Cache_Stamp carry the publication mode; the same Control hold, Label hold and
one Label.Prepared candidate remain. Receiver-owned membership precedes exact
child authority and private Label topology reads. Matching intrinsic Label
cache validation detects Legacy measurement even with unchanged input revisions.

Explicit intrinsic participation measures the owned Label regardless of its
local visibility, following existing Legacy control measurement. The enclosing
owner still omits inactive slots, and owns ancestor/Stack-selection freshness.
Intrinsic publication updates Control measurement/cache and delegates owned
Label measurement publication, including its existing layout/paragraph and
prepared cache updates. It never commits either Geometry or replays checked,
pressed, focus/enabled or Radio group state. Intrinsic allocation refusal
precedes state mutation.
Successful repeated settlement is a no-op; uncertain attempts reject before any
child/provider operation, retaining existing release order and disposal refusal.

Ordinary defaults, Form dependency stages and scalar resolver expressions are
unchanged. Switch retains its established logical track width of twice the
indicator extent; correcting its comment does not alter scaling arithmetic.
Display-only changes preserve logical metrics. Fixed-geometry Reference-provider
text-scale checks establish captured scales, recomputation and Legacy parity,
not general text-scale invariance or native glyph metrics. No new owner, buffer,
callback or allocation site is introduced by this mode.

The existing Box child slots now forward intrinsic mode to these wrappers
and the collapsed Combo owner. Capture, publication and cache dispatch share
the same exact-tag grammar. Ordinary defaults and inactive-slot omission remain;
no new slot or ownership chain is added. Participating owned Labels use their
existing measurement publication, including prepared-layout/cache updates.
Inactive slots retain prior measurement and Geometry without child-candidate
work. Explicit public mutations may themselves change presentation resources;
scalar-preservation tests do not claim otherwise.

The original-Window authority pass still covers all current hidden descendants
before logical dispatch. Composition preserves original-root publication and
nonexternal-page short-circuiting beside real Scroll owners, with no extra pair.
Existing non-Menu and wrapped Layouts Stack routes share this leaf contract,
not a new arbitrary-subtree or direct Stack Viewport route. Ancestor/Stack-
selection freshness stays with the enclosing owner; each leaf revalidates its
own current inputs and owned Label.

A separate low-level Viewport owner lane explicitly opts into bounded generic
Column content. This is mutually exclusive with existing rich Grid/Form/Layouts/
navigation lanes, not a union of their capabilities. Content must be a locally
visible, nonempty Column satisfying the existing twelve-leaf/bounded-Frame
capability and one nested-Box allowance, including actual Field ancestry.
No Scroll/Stack/Form/Grid/Split/Flow or custom descendant is newly admitted.
Default callers retain their old lane; neither Stack nor Window discovery is
broadened by this owner capability.

The opt-in caller supplies the actual non-root parent and ordinal. Ordinary
mode retains local View/parent visibility. Intrinsic mode may force the View
itself while requiring effective invisibility; content stays locally visible
and inactive descendants follow existing Box omission. Parent identity/ordinal/
revision, original boundary generation, root/child inputs and publication mode
are checked. Warm reuse must match the opt-in lane. The caller continuously
holds the original-root LCBS and has proved all current borrowed subtree nodes
before topology reads; a lifetime hold or tag is not an authority proof.

Prepared reuses the existing pure Legacy child-constraint arithmetic. Capture
freezes resolved child Measure_Constraints: selected mode uses exact allocation,
intrinsic mode uses incoming constraints and last-arranged history. Intrinsic
current validation re-resolves and compares that witness before axis guards.
The enclosing input-constraint epoch remains a cache-caller obligation; cache
validation cannot independently prove constraints it was not supplied. Legacy
measure clears both validity flags; Legacy arrange and selected Prepared
publication invalidate intrinsic history reuse. No duplicate history generation
or parallel raw-history tuple is introduced.

A shared private scalar commit updates existing content extents and measured
axis maxima. Legacy content measurement and both Prepared publishers use it.
Intrinsic publication updates coherent measurement bookkeeping while preserving
last-arranged history, all Geometry and Context state. A later explicit Legacy
arrangement may then use the newly published content dimensions without an
intervening measurement. This also repairs the existing hidden bilateral lane;
it does not mean Legacy arrange itself preserves Geometry/axes. The helper
performs no Provider, virtual measure, callback or boundary acquisition under
an axis guard.

Generic content remains exclusively owned through the existing prepared Box
candidate, with no additional Column hold, slot, manager or external Form owner.
Intrinsic preparation does not assign or publish child Geometry; ordinary
projection and allocation retain the existing path. Completion and settlement include the mode
without transferring resources. Successful repeated settlement is a no-op;
uncertain repeated entry refuses before child/Provider access, preserving the
existing first-failure and durable quarantine chain. The bounded direct Stack
View integration below maps this capability into existing Window owners;
the owner lane alone admits no complete additional Demo page.

The Frame owner supports intrinsic-only empty/Label content and its existing
copied external-Box measurement handoff. A separately qualified bounded Frame
composition extends the existing page grammar as described below. Explicit intrinsic capture forces participation of the Frame only:
a locally hidden content Label remains unconsumed, unlike a Button-owned Label.
A participating visible Label uses the existing Label candidate/stages and
measurement publisher, including layout/paragraph/cache updates. Frame updates
its measurement/cache while preserving both Geometries. Hidden Label content
gets no candidate, measurement publication or matching-cache requirement.

Receiver membership is checked without private child reads. After recording
the receiver hold, capture acquires the actual generic child on the original
boundary before tag conversion, topology reads or child retention. Current
and cache paths validate membership and exact child authority before full
topology, under the continuously held original-root/receiver LCBS. Public
internal topology predicates retain their complete caller-authority premise;
this leaf owner does not add an ancestor/Stack-selection transaction.

Frame cache records publication mode. Legacy Frame measure/arrange invalidate
that cache even when layout-input revisions are unchanged; callback-free
Prepared commits do not invoke those hooks. Intrinsic allocation requests,
including allocated external-Box geometry, refuse before allocation-state
mutation. Successful repeated settlement remains a no-op; an uncertain repeat
rejects before re-entering Label settlement. Existing first-error collection,
release-attempt flags and durable child-before-parent ownership remain. Valid
nested child-lease release occurs while receiver/root leases remain held;
this does not promise recovery from a corrupted lease invariant.

For an allowed locally visible Row/Column child, the enclosing owner retains
the separate Box candidate. Frame retains only its child Widget witness and
consumes a copied Measure_Result after the Box's own constraint stages. The
existing prepare_box_child handoff is once-only; Frame's Label/Form dependency
stages are not reused for this route. Frame neither owns nor publishes that
Box candidate, imports Box.Prepared, nor proves its complete subtree cache.
The enclosing caller must preflight both owners and publish child before Frame
under the same original root. Locally hidden Box content stays unsupported.
The owner closure adds no owner, candidate type or resource category. Its
bounded composition reuses the existing enclosing Box Frame and external-Box
candidate slots; it does not transfer child ownership into Frame.

Frame is a bounded container exception, not a thirteenth leaf kind. Within an
existing generic Column page, a direct exact Frame may be empty, contain one
exact Label, or contain one locally visible shallow Row/Column from the existing
closed leaf subset. The Frame-owned Box consumes the existing one nested-Box
allowance. It cannot contain another Box, external Scroll/Stack/Form or another
Frame-to-Box route. Empty/Label Frames remain allowed inside a permitted nested
Box because they consume no further Box level. Field readiness uses its actual
extra ancestry; this route never bypasses Field4.

Inactive Frame slots skip child candidates and publication exactly like other
inactive slots. Their entire current topology remains subject to fresh root
admission: locally hidden Box content is still refused even if the Frame itself
is inactive. A participating Frame's locally hidden Label remains unconsumed.
The scoped page admission does not globally relax unrelated Form/Grid or direct
Frame callers. Selected-page warm validation enables the same existing Frame-
Box capability as capture; hidden cache validation checks both intrinsic owners.

Off-root preparation completes the separately owned Box stages before the
once-only copied-measure handoff. Both candidates are current before any write;
intrinsic publication writes the child Box measurement before the Frame, with
no Geometry or Context writes. Ordinary publication ordering and child-before-
Frame settlement remain unchanged. Generic nonexternal pages still short-circuit
external Scroll validation while other page axes are guarded. This qualifies the
actual Demo Frame-to-padded-Column-to-Label subtree, not the complete Layouts,
TextEditor or List page. The direct Stack View route below reuses this bounded
content capability; unsupported content families remain separate dependencies.

Scalar Image and Image_Button owners support explicit intrinsic-only
measurement, separately composed by the existing intrinsic Box/Stack grammar. Their existing
candidate and cache carry a matching publication-mode witness; ordinary callers
retain the default mode. Explicit intrinsic capture forces owner participation,
including a locally hidden owner. Enclosing composition remains responsible for
inactive-slot omission and ancestor/Stack-selection freshness.

Image retains its existing scalar binding/resource revision and dimension
witnesses. Legacy Image measure and arrange invalidate its Prepared cache even
when layout-input revision is unchanged; callback-free Prepared geometry commits
do not invoke these Legacy hooks. Image_Button already invalidates its own cache
in its Legacy hooks. It measures its existing Theme/content-extent arithmetic,
not the owned Image's dimensions, and neither creates an Image.Prepared child
candidate nor acquires an image Render_Resource. Independent owned-Image factory
bindings do not become a new owner-measurement dependency.

Image_Button capture proves receiver membership before acquiring exact owned-
Image authority and reading private child topology. Current validation additionally checks captured child identity. Cache validates
receiver-owned membership; both paths prove exact child boundary/generation/
lifecycle/parent/revision before full topology. The enclosing original-root/receiver LCBS remains
held throughout; a durable hold alone is not logical authority. Public topology
predicates retain their existing caller authority preconditions.

Intrinsic publication updates only the scalar owner's measurement/cache,
preserving its Geometry and, for Image_Button, the owned Image's measurement
and Geometry too. Ordinary Image_Button publication retains its established
child-Geometry then owner-measurement/Geometry order. Intrinsic allocation
refusal occurs before candidate-state mutation. Existing release-attempt flags,
child-before-parent settlement, uncertain-release quarantine and disposal refusal
are unchanged; successful repeated settlement remains a no-op. No new owner,
resource, allocation site or provider callback is introduced by this mode.
The separately qualified Box integration forwards intrinsic mode to Image and
Image_Button through existing child slots. The same exact-kind predicate,
topology validation, capture, measurement publication and matching cache
dispatch agree on these two scalar owners. No new slot or candidate type,
resource owner, axis pair or ownership chain is introduced. Ordinary defaults,
inactive-slot omission and existing release order remain unchanged.

A participating standalone Image consumes its existing binding/resource
revision and dimension witnesses. Real Legacy Image measurement invalidates
its derived cache even when input revisions and Window pending state remain
unchanged; the enclosing original Window must restage before claiming warm
reuse. Image_Button still measures its own Theme/content-extent arithmetic,
not the owned Image's dimensions. Its intrinsic publication preserves the
owned Image's measurement and Geometry; it does not create an Image.Prepared
candidate or acquire an image resource. Independent owned-Image factory
bindings are not a new Button measurement dependency.

Original-Window authority still proves current descendants before private
topology reads. Generic nonexternal pages continue to short-circuit external
Scroll-page validation before guarded publication, including beside actual
Scroll owners. Existing non-Menu and wrapped Layouts routes share this leaf
contract; direct Stack Viewports and arbitrary container composition remain
outside it. Inactive direct and nested slots retain prior Measure/Geometry
while unconsumed private image metadata may change; re-show revalidates the
participating owners. Explicit setters may change presentation resources,
so scalar preservation is not a resource-preservation claim. This integration
does not admit the complete Images page, Flow or direct Stack Viewport routes.

Intrinsic Box capture/publication/cache close over the existing exact Label,
Button, Hyperlink, Text_Field, Progress_Bar, Scroll_Bar, collapsed Combo_Box,
Check_Box, Radio_Button, Switch, Image and Image_Button owners and at most
one nested Row/Column level, including the bounded Frame container exception
above. A shared private kind-capability check is not whole-tree admission. Inactive slots retain only direct witnesses and skip
child publication/cache work; intrinsic publication records the direct revision
without zeroing the child's old measurement or replacing its presentation.
The existing Stack cache caller separately validates its admitted page grammar
under the same original LCBS before querying the Box owner cache. That cache
uses each participating leaf's matching intrinsic witness, with one bounded
nested-level allowance that is never reset recursively. Explicit Legacy Label
measure clears its intrinsic cache mode, even without an input-revision change;
the enclosing participating Box must restage before claiming warm Prepared
reuse. Cache queries perform no Provider work. Field's actual-root ancestry
limit stays four; these owner capabilities do not authorize a fifth ancestor.

An intrinsic manual Scroll_Bar publishes measurement/cache without configuring
its Context and does not need a fabricated axis pair. Actual external Viewport
bridges retain their independently admitted Window owner and guarded-publication
requirement. The bounded page grammar above may be used by multiple Column pages.
Stack2–12, one nested Box level, Field4 and independent local 256 limits remain. Existing
known external Scroll pages additionally require the original Window's complete
ordered owner mapping. Axis ordering, resource ownership and uncertain-release
policy are unchanged; direct-owner capability does not authorize other graphs.

Whole-root admission and cache reuse check all page and direct
descendant revisions, exact count/selection, visibility, theme,
scale, factory, boundary and lifetime under one Window LCBS.
Unsupported page shapes, hidden Label/inner Button mutations,
selection ABA and a thirteenth page invalidate or refuse the entire
Prepared root, never publish a supported prefix. All child resources settle
before their Stack/Box owners; uncertain release quarantines the
Window without retry. No extra solver, lock, global cache or
application transaction is added. This does **not** admit the
real Demo's twelve heterogeneous Column page trees.
A directly Window-owned Row/Column Box may also own exact two-visible-Button horizontal and vertical
Split_Panes. Their child Button/Label candidates and Split_Pane hold belong
only to Split_Pane.Prepared, whose resource settlement precedes its parent
Box. The original Split_Pane.Planning now provides the *same* pure two-child
minimum, preferred, forced-compression, divider and hit-rectangle arithmetic
for Legacy and Prepared. Both child measurements use the original loose
constraints; the Box determines Split_Pane allocation, then the Split_Pane
stages relative child rectangles and derived divider state off LCBS.
Callback-free child, divider and Split_Pane commits follow full-tree
revision/boundary/theme/scale validation under one Window LCBS publication.
Preferred-split changes (including keyboard/drag mutations) advance the
existing layout revision, so A/B/A ABA is refused even after scalar restoration.
Outside the explicitly opted-in generic root-Column lane below, hidden
Split_Panes remain Legacy. Missing, third or non-Button children, locally hidden
Button panes, and nested or Form-owned Split_Panes remain unsupported. Uncertain Button resource
release retains Split_Pane and parent Box holds in terminal quarantine;
no new mutable global state, lock, root planner or Protocol transaction
is introduced. The direct Window Box case is also reusable as content of one exact
Window-owned Scroll_Viewport (see the bounded Scroll contract below).
The internal Split owner additionally supports explicit intrinsic measurement
for a visible or hidden exact Split root, still with exactly two locally visible
exact Buttons and their owned Labels. The owner-only prerequisite did not itself expand Window, Box or Stack
admission; the bounded root-Column composition below is a separate opt-in. It reuses the same two Button candidates and
Split_Pane.Planning; no child owner, constraint resolver or retained array is
introduced. Intrinsic allocation is refused before stage mutation. Currentness
and cache lookup require matching measurement mode; receiver membership and
exact child authority precede tag conversion and owned-Label private reads.
Topology/cache callers retain the complete original-root proof obligation.

Intrinsic publication delegates Button/owned-Label measurement publication
(including their prepared layout resources), then commits Split measurement
and cache stamps. It does not assign any Split/Button/Label Geometry, actual/
minimum/maximum split, divider/hit rectangles, active/hover/drag state or drag
origins. These live interaction values are not replayed from capture. Ordinary
publication retains its established divider and interaction behavior. Cache
validity clears before the first child publication and is set only after all
writes succeed; Legacy measure/arrange clear it before callbacks. Original
measure-stage child results remain allocation inputs, with no final-width
remeasure added to Split.

The caller keeps the original root alive through off-root work and settlement;
the owner retains Split and its Button candidates, not the root or parent.
Parent identity and the existing unique-owner/constraint epoch remain caller
contracts. Split preserves its established policy of rejecting every repeated
settlement entry, even after successful settlement. A failed first child may
remain quarantined while the independent second child settles; Split itself
releases only after both child owners are certainly gone. Retry/disposal must
not replay an uncertain Provider release. This is not the sole-child guarantee
that every pre-fault Widget hold necessarily remains.

Bounded Split composition is a root-Column container exception, not another
leaf kind. The generic Stack page and generic direct-View content wrappers
explicitly enable `allow_direct_split` for direct children of their Column.
Each participating exact Split still owns exactly two locally visible exact
Buttons and their Labels. Both selected ordinary and hidden intrinsic cache
paths use the same capability as capture. Nested Boxes, Frame-owned Boxes,
Flow tiles and known Scroll-page shape lookup keep the capability disabled.
An inactive Split creates no child candidate and preserves scalar presentation
relative to the state after public mutations, not immutable resource identity.
Even an inactive Split must satisfy the closed two-visible-Button grammar.

The existing Split pointer and direct-Widget hold in each Box slot are reused;
no owner type, retained field, planner or additional resource owner is added.
Hidden publication delegates the qualified Split measurement mode and preserves
all Geometry and live divider/interaction state. Default staged Box/Form-cell
lanes do not acquire this capability: Split preparation remains Initial_Stage
with `staged=False`. Generic Stack/View page wrappers already provide that
one-stage contract, including the separately owned Stack page in the existing
wrapped Layouts route. Unlike Flow, Split does not require deferred allocation.
Shared guarded readiness checks scalar state only. The caller proves complete
root/currentness before axes are held and ensures unique-child ownership.
No child lease, Provider callback or topology traversal is added under axes.

Existing Box quarantine remains the outer ownership boundary. A failed first
Button resource release can retain the Split and outer Box while the independent
second Button settles. An already-settled outer Box repeat is a no-op and does
not re-enter Split's stricter all-repeat refusal. This changes no current whole-root bound,
Stack 12, Field 4 or pure seven-View-owner limit, and grants no arbitrary recursive
Split, staged Form-cell or complete Demo Layouts support. Form, Grid, inner
Stack and deeper Field ancestry still require separate closure.

The internal Grid owner additionally supports explicit intrinsic mode for an
exact two-row/three-column Grid with six unspanned exact Button cells and their
owned Labels. The owner extension itself does not change admission; the bounded
root-Column composition exception below separately integrates this capability.
Intrinsic mode forces the Grid root to participate whether
locally visible or hidden, independently of the ancestor visibility hint;
locally hidden Button cells remain ordinary inactive candidates. It does not
force those cells or permit an enclosing inactive slot to invoke the owner.

The existing child-measurement and Grid-aggregation stages suffice for intrinsic
publication. Participating Button/Label owners publish their selected
Measurement
stage resources; neither cell allocation nor a new preparation stage is needed.
Both allocation entry points refuse intrinsic mode before changing attempt flags
or invoking child work. Ordinary three-stage preparation remains unchanged:
publication staging uses the original inset parent envelope, not final cell
widths, and Legacy Grid arrange does not remeasure the children. Shared Grid
Planning, track weighting, checked arithmetic and clipping remain unchanged.

Receiver-owned cell membership is checked first. Generic child authority
precedes child tag/private reads; owned Label authority precedes its private
reads and full Button topology. Currentness can still
be checked immediately after capture, before preparation; publication readiness
additionally checks completed mode-specific stages and nested Button
currentness.
Boundaryless topology and all cache calls retain the complete original-root
proof premise. The caller holds that root alive through off-root work and
settlement and ensures unique child ownership and the constraint epoch. The
candidate retains Grid and its existing children, not the root or parent.

Intrinsic publication delegates owned Button/Label measurement resources and
commits Grid measurement/cache only. It does not assign Grid/cell/Button/Label
Geometry or Legacy row/column endpoint buffers. Inactive scalar preservation is
relative to state after explicit public mutations, not resource identity.
Cache validity clears before the first child publication and at Legacy measure/
arrange entry, then matching mode/validity is installed only after successful
publication. Six independent sibling obligations remain: successful repeated
settlement is a no-op, uncertain repeated entry refuses before child access,
and Grid releases only after every child owner/direct hold is certainly gone.
No retry of an uncertain Provider release or new ownership array is introduced.

Bounded Grid composition is a root generic-Column container exception, not a
thirteenth intrinsic leaf kind. Explicit default-false capability is enabled by
the existing generic Stack-page and generic View-content wrappers, with matching
topology, capture and selected/hidden cache checks. A participating exact Grid
has two rows, three columns and six unspanned exact Button/Label cells. Locally
hidden cells remain inactive under the qualified Grid owner. An inactive Grid
slot still requires complete subtree authority and grammar, but does not create
or publish a child candidate; scalar preservation is relative to public
mutations.
Nested Boxes, Frame content, Flow tiles and staged Form-cell lanes receive no
new Grid capability. Existing direct ordinary Grid routes remain unchanged.

The existing Grid candidate pointer and direct Widget hold in each Box slot are
reused. Hidden composition delegates Grid measurement-stage publication without
cell allocation or Geometry replay. Only intrinsic Grid composition rejects
staged or non-Initial preparation before invoking that Grid's child preparation;
ordinary Grid retains its established staged measurement reuse. Earlier sibling
work is not retrospectively promised absent. Full original-root currentness and
mode-specific Grid publishability are checked before guarded axis publication;
the shared scalar readiness path does not acquire child authority under axes.
The caller retains the original root and ensures unique child ownership and the
constraint epoch. Existing exact View final-allocation versus hidden-history
measurement envelopes remain distinct; Grid allocation does not invent child
remeasurement or reflow.

The outer Box settles the existing Grid owner before releasing its direct hold.
An uncertain child release can retain that failed chain, Grid and outer Box
while
five independent sibling chains settle. The outer Box's successful repeat no-op
does not revisit children. No new owner type, candidate field, retained array,
Provider API or additional root, Stack, Field or pure-View capacity is introduced.
This initial Grid increment did not itself close the Form, inner Stack or
deeper Field routes. Their later qualified contracts and the current shared
limits govern composition; whole-DD and visual acceptance remain separate.

The internal Stack owner additionally supports explicit intrinsic mode for
an exact Stack containing 2..12 exact Button pages and their owned Labels.
Exactly the active Button remains locally visible; all other Buttons remain
hidden. This owner-only mode can force a visible or hidden Stack root, but
does not grant an enclosing inactive slot permission to invoke it. It
excludes Column/View and external-scroll pages even though ordinary Stack
already supports those routes. No Box/Window admission or recursive page
grammar changes.

Every Button, including the selected one, uses intrinsic preparation. Hidden
Buttons deliberately contribute to the stable maximum envelope, unlike
inactive Grid cells or Box slots. Preparation measures each Button once at
its original loose child constraints. Scalar recomposition changes only the
Stack policy composition envelope: it does not remeasure children, and its
updated constraints field is not a child typography witness. Changed child
typography constraints require fresh capture; the caller's constraint epoch
covers both envelopes. Intrinsic allocation refuses before changing attempt
state or invoking children.

Receiver-owned membership precedes child authority and private reads.
Successful Button capture/current/cache establishes owned Label authority
before reading its revision. Full topology checks remain inside the caller's
complete original-root proof; the caller retains that root through off-root
work and settlement, and ensures unique child ownership. Parent identity is
borrowed, not retained. Intrinsic currentness permits forced Stack-root
participation and needs no allocation, retaining captured
identity/revision/selection and child proof. Shared guarded readiness
remains scalar-only after full pre-axis currentness.

Intrinsic publication delegates Button/Label measurement resources and
commits Stack measurement/cache only, preserving all Geometry, selection and
visibility. Cache validity clears at Legacy measure/arrange entry and before
the first child publication, with matching mode installed only after
success. Ordinary selected allocation and Column/View publication remain
unchanged. Existing settlement rejects EVERY repeated entry, including after
success; it is not Grid's repeat no-op contract. Independent sibling owners
still settle after a first failure, while uncertain child ownership blocks
Stack release. No new owner, array, capacity, Provider API or full Layouts
capability is introduced.

Generic root Stack-page Columns and generic View-content Columns may
explicitly admit an inner Stack containing only 2..12 exact Button pages and
owned Labels. This is a bounded container exception, not a new leaf or
recursive Stack grammar. The existing direct-Stack permission and slot are
reused; default-false intrinsic capability helpers match capture and
selected/hidden cache checks. Both selected and hidden root capability use
the Button-only intrinsic topology predicate. Nested Boxes, Frame content,
Flow tiles and known Scroll lookup do not gain this permission. Existing
ordinary Menu/main-area Stack routes remain unchanged.

An active inner Stack in a hidden outer page uses explicit intrinsic
preparation: selected and hidden Buttons all contribute to its stable
measurement, without changing Geometry, selection or visibility. A locally
inactive inner Stack is skipped by its enclosing slot. Intrinsic capture and
cache explicitly disable external-page permission even when the enclosing
transaction owns other View axes; ordinary forwarding is unchanged. Selected
View final-exact and hidden history-limited constraints retain their
existing meanings. Scalar Stack recomposition does not imply child
typography remeasurement.

Intrinsic Stack preparation rejects staged or non-Initial use immediately
before that child's preparation; this does not promise earlier siblings did
no work. Ordinary Initial preparation, later scalar recomposition and
allocation remain unchanged. Full original-root authority and mode-aware
currentness precede axes; shared guarded readiness checks scalar state only.
The caller retains the root and ensures unique child ownership and the
enclosing constraint epoch.

Hidden publication delegates to the existing Stack owner. Existing candidate
and direct Widget holds, completion, settlement and all-null predicates
remain in use; no owner type, record field, axis owner or bound is added. A
certainly settled outer Box repeats as a no-op without revisiting the inner
Stack, whose own contract rejects every repeated settlement. Uncertain child
ownership keeps the failed chain and outer ownership reachable while
independent siblings may settle. Complete Layouts/Form/deep Field support is
not implied.

The C1y storage-only prerequisite stores Form direct child slots and two-role row
indices in separate actual-arity buffers, under the unchanged
256-child/256-row Prepared limits. Row length is the actual row extent,
including sparse empty rows, not occupied-row or child count. The Child_Slot
owner alternatives and release flags are unchanged; this is not a
discriminated owner union or an intrinsic Form mode. The Object's existing
revision cache and all ordinary public/internal APIs, cell grammar,
natural/Measurement/final-width Publication stages, currentness,
publication, completion and settlement policy remain unchanged.

Capture durably retains Form before reserving and default-initializing
either buffer. Traversable child/row counts are assigned only after both
lengths are established, before any child hold is acquired. A failed second
allocation thus leaves only default-null storage and the recorded Form hold.
This allocation failure ordering is source-proved, not a Provider fault
standing in for malloc. All ownership mutation uses stable slot references;
read-only access uses constant references instead of copied populated owner
records. Neither buffer is resized after child capture begins.

Publication allocates or frees no backing buffer. Certain settlement
releases child owners and Widget holds in the existing order; buffers remain
until candidate disposal. Uncertain child ownership keeps the candidate and
its buffers reachable rather than finalizing them to force cleanup. This
storage change adds no cleanup retry permission or settlement-entry
redesign. Original root lifetime, complete caller authority, unique child
ownership and constraint epoch obligations remain. No Window/Form page
mapping, Field-depth increase, Provider change, or full Layouts/full Demo
capability is granted.

The separate shallow intrinsic Form owner explicitly selects measurement-only
mode on an effectively hidden exact Form. Its flat cells are exact Labels,
Combos with one owned Label, and Text_Fields within the existing Field ancestry
bound. A locally hidden Form or locally visible Form beneath a hidden ancestor
is supported; a visible Form refuses this mode. Forced Form participation does
not force locally hidden cells. Ordinary callers keep their existing defaults,
cell grammar and natural/Measurement/final-allocation Publication sequence.

Intrinsic preparation stops after original-envelope Measurement and becomes
publishable there. Explicit allocation refuses before Provider work or attempt
mutation. Publication transfers selected Label measurement resources, delegates
the existing Combo/hidden Field modes and updates Form measurement/cache without
Geometry or editor-state replay. Resource identity is not immutable. Same-envelope
Legacy measurement is the intrinsic oracle; ordinary Form arrangement still
remeasures at final role widths and is not a no-reflow contract.

Complete original-root authority precedes private traversal. Receiver membership
and exact tag are checked under its boundary lease; generic child authority
precedes child private reads, and Combo-owned Label authority precedes its private
topology. Currentness rechecks current identities before saved child reads, mode,
local/effective visibility and revisions. The original root/runtime is retained
by the caller through off-root phases; unique-child ownership and enclosing
constraint epoch are caller premises. Publication checks scalar readiness, not
fresh complete currentness. No axis-safe recursive admission is introduced.

The Form cache records mode, clears before first child publication and becomes
valid only after successful scalar publication. Both Legacy hooks clear it before
child measurement callbacks; entry-captured padding and arrangement cursor remain
frozen as before. Failed unpublished preparation does not erase a valid old frame.
Actual-arity buffer ownership and allocation ordering stay unchanged. A durable
settlement-entry fence permits certain repeated settlement as a no-op, but refuses
uncertain re-entry before any child access. The first settlement still attempts
independent siblings and preserves the first exception; unresolved child ownership
keeps Form, its slot and buffers reachable. No consumed resource is retried and
no automatic finalizer is used to force cleanup. This is owner-only capability:
Window/Box Form mapping, deeper Field support and complete Demo admission remain
separate work.

Field also exposes an explicit complete-root-qualified ancestry scope on its
internal capture and ancestry capability query. The default remains the existing
four-intermediate-ancestor scope; all production Window, Box and Form callers
remain unchanged/default narrow. A qualified caller must first prove every
actual Widget in the bounded original-root tree and retain that root/runtime
through all off-root work. The closed scalar scope selects the existing
MAX_PREPARED_TREE_NODES work bound, not an arbitrary depth argument or a proof
certificate. No ancestor pointer array, extra ancestor hold or root epoch is
introduced, and no production container/page admission is widened.

Qualified cold capture acquires exact Field authority before rediscovering the
current chain through boundary-publication metadata. Ordinary effective
visibility must agree with caller participation and local visibility. Intrinsic
mode still requires a locally visible Field beneath effective hidden ancestry;
locally inactive Fields are not forced active. Qualified currentness repeats
the fresh walk and mode agreement. The default ordinary cold/current path keeps
its previous semantics: deep default capture is not newly promised to fail
before its later narrow-scope presentation consumer checks.

Candidate scope is copied at the sole presentation allocator before resource
work and travels with the existing whole-snapshot publication swap. Warm cache,
draw and caret consumers select the same fresh-walk bound from that snapshot;
visible/has_geometry and activation/native-delivery checks remain separate.
Semantic edits invalidate or defer, rather than create another valid Prepared
snapshot. Legacy clears mode/cache; factory replacement and teardown preserve
existing release/quarantine rules. A later qualified capture supplies fresh
scope provenance, not a cached ancestor path. Root revision equality does not
replace per-node authority/visibility checks, and standalone unpublished Field
currentness does not newly certify ancestor ABA. Enclosing root/current-tree
validation, unique ownership and constraint epochs remain caller obligations.
No preparation stage, geometry ownership or settlement retry rule changes.

A root generic View content Column may contain at most one exact flat Form
with Label, Combo and Field cells. The existing View-owned Form candidate is
reused; Box owns only its direct Form Widget hold and external measurement /
allocation bridge. There is no reverse Box-to-Form owner dependency, new Window
registry or recursive permission. Generic Stack Column pages without a View,
nested Boxes, Frame Boxes, Flow tiles and Form-owned Box descendants do not
receive this capability. The caller proves the complete bounded original-root
tree, exact membership and each qualified Field chain before capture.

Generic View opt-in takes precedence even when the Column matches the old
special Layouts tag sequence; failed generic proof cannot fall back to that
special route. Default special callers retain their old dispatch and narrow
Field scope. Explicit Form ordinal and participation distinguish an active
owner from a locally inactive structural slot. Inactive Form topology is still
qualified, but no Form candidate is created and no hidden work is forced.

For a participating selected Form, View prepares the original natural and
Measurement stages, supplies the immutable measurement to Box, projects and
allocates the content, then performs genuine final-role Form Publication
remeasurement and allocation. Hidden generic Form stops after Measurement and
publishes measurement/resources only. This is not a no-reflow approximation of
the ordinary final-width stage; neither hidden Form nor Field Geometry/editor
state is replayed.

Form capture and cache requests carry default-false complete-root-qualified
scope. Only direct Field cells receive it. The captured and published Form
scope must match the cache request before descendant cache acceptance; child
Field validity alone cannot authorize a default caller to reuse qualified-only
ancestry. Selected and hidden View caches compose both Box and Form caches,
with freshly proved topology and local visibility for inactive slots.

Before axes are acquired, successful phase completion, Form/Box currentness,
private single-owner candidates and View's unpublished state establish child
publication readiness. Form.current alone is not an unpublished predicate.
Box external-Form scalar readiness is shared by preflight and guarded paths;
no authority walk, Provider call or new allocation occurs under axes. View
publishes its Form before the external Box slot, whose hidden write is an
explicit no-op. Window's publication-started quarantine prevents partial
Form-published/View-unpublished retry. Completion remains outside axes/root.

View settles Form before Box. An uncertain Form cleanup preserves the enclosing
Box/direct Form holds and rejects retry, while Form's first settlement still
attempts independent child cleanup. Original-root/runtime lifetime and unique
ownership remain caller obligations. Window's separate nested_form exclusion
is unchanged: ownership for this route is inside the existing View candidate.

An exact Menu_Item_View may directly own a Prepared candidate for its sole
exact built-in Label. This is an owner contract, not Menu_View/model, popup,
Box, staged Form or Window page admission. The caller retains the original
root/runtime, proves complete bounded membership and child authority, and
ensures unique ownership and a coherent constraint epoch. Durable item and
direct Label holds precede fallible child capture; partial ownership remains
reachable through the candidate.

Participation is forced in explicit measurement-only mode, otherwise governed
by the ancestor hint and local item visibility. A participating item measures
its owned Label even when that Label is locally hidden, matching its existing
Legacy rule. Ordinary inactive items do no child preparation. One Initial
preparation composes the original-envelope measure; ordinary allocation uses
that measure without a second width-dependent measurement. Intrinsic allocation
refuses before allocation mutation after successful preparation. Intrinsic
publication changes measurement/resources only, with
no Geometry, interaction or drawing authority.

Prepared Menu item foreground is a resolved color input supplied through the
Label candidate override, not a persistent Label configuration projection.
Currentness and cache acceptance compare the freshly resolved foreground as
well as captured identity, revisions, Theme/scales and participation/mode. A
repaint-only state change with a different consumed color invalidates reuse;
a same-color transition is warm only when every other input still matches.
Legacy measurement clears Prepared owner modes before its Label callbacks and
color projection. Arrangement alone does not convert an intrinsic presentation.

A visible intrinsic Menu presentation refuses drawing before any chrome or
Label projection. Ordinary inactive or owner-revision/resolved-color-stale
presentations also refuse before chrome. The caller must establish full
authority, Theme and child currentness; an arbitrary stale child or Theme is
not guaranteed an empty draw batch, because the Label guard may reject later.
A valid ordinary presentation delegates to the prepared Label draw path without
recoloring a borrowed paragraph. Scalar publication remains
callback-free under the root; currentness and the caller proof precede it.
Publication attempts are terminal for candidate currentness, including partial
publication. There is no separate staged or completion API.

Settlement releases the Label candidate before direct Label and item holds.
A certain successful repeat is a no-op; uncertain cleanup fences entry before
any child retry and disposal refuses outstanding ownership. No uncertain Layout
may be inspected or retried. This new bounded owner does not change root/page
limits or grant capability to any containing owner.

An exact ordinary Reject_Overflow Menu_View may own one actual-arity Prepared
row candidate collection for its exact owned Column. This excludes compact,
Scroll_Overflow, standalone/popup roots, derived or nested rows and extra
Menu_View children. It grants no Box/Window/Menus28 page admission and preserves the
existing compact predicate. Rows are exact Menu_Item_View owners (including
static submenu text rows) or the parent's private resource-free Separator.
The retained Menu_View keeps its existing snapshot ownership; preparation does
not execute actions, copy callback state or open child popups.

The caller proves the complete original-root tree, retains root/runtime and
provides the unique child-publication and constraint epoch. The full root limit
is 512 descendants; the independent Menu planning limits are unchanged. With R direct rows and I item rows, the Menu subtree has 2+R+I
Widgets. R<=253 and R+I<=253 remain independent local planning bounds;
actual ancestors, siblings and fixture nodes also count toward the root budget. Empty and all-separator shapes are valid scalar-only cases.

The View and Column holds are durable before the one row vector is allocated
and default-initialized; logical count is published only after all empty slots
exist. Each row hold and child candidate pointer is recorded before fallible
child capture. No populated ownership record is copied, and no resize occurs
after row acquisition begins. Box.Planning remains the shared immutable scalar
solver. Ordinary measurement consumes the original inset envelope; the complete
rectangle plan precedes child allocation, without final-width remeasurement.
Intrinsic forces the View and owned Column but still skips locally hidden rows.
A participating Menu item measures its locally hidden owned Label as above.
Ordinary inactive owners do no child resource or measure/Geometry work.

The owned Column is a closed direct-Legacy exception, not a generic hidden
child slot: a participating ordinary Menu directly measures and arranges it
even when the Column is locally hidden, matching existing Menu Legacy calls.
Intrinsic never writes Geometry. Visible intrinsic and ordinary inactive or
owner-revision-stale draws refuse before chrome; full authority, Theme and
child currentness remain caller prerequisites, not a general stale-tree
empty-batch guarantee. Legacy Menu measure/arrange exit Prepared modes before
callbacks or writes.

A positive Menu-owned Column publication witness is distinct from both Box
mode caches. Closed Box.Prepared scalar helpers validate exact Column and
Menu_View parent/sole-child membership under the caller's root proof; private
owned-column identity remains the Menu owner's responsibility. Menu publication
clears this witness and both Box flags before its first child write, reuses the
existing Column input/count/positional row revision stamps, and claims the
witness only after complete publication. Inactive publication records metadata
only and grants no layout/draw authority. Menu mode validity is published last.
Column topology revision plus count closes row order/identity changes; every
row revision, including inactive rows and separators, closes consumed policy
and visibility changes. Saturated revisions reject reuse. Active item caches
add Label/resource/mode and resolved-color proof.

Both ordinary/intrinsic Box publishers and both Box Legacy measure/arrange
entries clear the witness before their first possible write. Thus a separately
settled direct Box or Legacy writer invalidates old Menu authority even when
input revisions and resulting scalars coincide; Menu publication leaves both
Box caches invalid. Unpublished candidate currentness is separate and does not
require this published witness. It still relies on unique inflight publication
and the original constraint epoch. The witness is provenance, not tree authority
or a second owner registry; scalar Planning gains no mutable ownership helpers.

First settlement visits independent rows despite an earlier error. Successful
sibling rows and separators release their holds; an uncertain item retains its
candidate/direct hold, while Column and View holds wait for all obligations.
Certain repeat settlement is a no-op. Uncertain repeat refuses at entry and
disposal refuses outstanding ownership, without inspecting consumed resources
or replaying cleanup. Zero-count partial vector allocation remains certainly
settleable before buffer disposal. No new allocator-failure injection or whole
page/memory guarantee follows from this source ordering.
The qualified native retained probes and disjoint immediate-origin heap samples
establish actual-arity owner storage and child-resource release for the executed
empty, preview and bounded-maximum fixtures. Compiled type storage, byte-rounded
value payload and requested allocator bytes are distinct. These samples do not
establish total page memory, RSS, allocator arenas or unsampled peaks; the DD
checkpoint records the exact source and evidence boundaries.

The closed layout-equivalent Menus28 page additionally admits direct Prepared
Menu_Item_View and ordinary Reject_Overflow Menu_View ownership through Box.
The route is exactly Scroll_Viewport -> ten-position Column, with its sole
ordinal-four preview Row owning the static three-row Menu_View. The standalone
item remains at position five; all other positions retain their exact builtin
Label/Button/Row grammar. The complete original-root proof includes owned Labels,
inactive branches and the existing shell within the 512-descendant budget. This is not generic Menu
leaf permission, a content-only Column27 route, popup/action integration or a
larger root budget.

Box's default-false permission is identical at capability, capture, currentness
and warm reuse. The qualified Column and preview Row revalidate their closed
parent/ordinal identity. Default capture refuses direct Menu kinds only after
its existing child boundary acquisition and before inactive skipping; ordinary
warm reuse uses its existing row loop, and intrinsic reuse retains the existing
kind guard. No extra unqualified descendant scan or second proof array is added.
The existing generic View route opts in only for the witnessed page; existing
Stack/Window delegation and old special/default routes are unchanged.

Box retains each active direct Menu Widget and its child candidate durably before
fallible capture. Menu_View continues to own its snapshot, Column and rows;
there is no second registry, Menu_Bar alias or duplicate solver. The root page
and its preview Row accept only the nonstaged Initial preparation route. The
preview Row retains its original measurement envelope and defers only allocation;
its otherwise ordinary extra Measurement/Publication stages are not replayed.
Other nested Rows preserve their existing staged contract. Menu allocation uses
its already prepared Label measurements, whose preferred Geometry may overflow
a narrower row; it does not reshape at allocation time.

The enclosing View remains a distinct constraint owner. Hidden constrained View
measurement uses the existing minimum of current finite parent maximum and last
arranged viewport; it does not assume a larger root allocation has already
rearranged a hidden page. A newly selected wider View may recapture/reprepare
under its actual allocation before Menu allocation. Hidden publication preserves
Geometry/axis state. Full child currentness is established before axis guards;
scalar readiness under guards relies on completed phases and unique unpublished
owners, not new child leases or Provider work.

Settlement visits independent Menu children and later Box siblings despite a
prior error. A failed Menu chain keeps its direct slot and enclosing Row/Column/
View obligations; the existing quarantine prevents retries. Successful children
release normally. The two nullable Menu owner pointers added to every Box slot
have an all-arity storage cost, including pages with no Menu, which requires
actual retained-buffer evidence rather than a page-only or type-size estimate.
The same committed composition has passed FreeBSD and Linux native qualification;
its matched all-arity immediate-origin comparison is also qualified. The added
Box child-owner pointers carry an observed retained-buffer cost at every nonempty
measured arity, not only on the Menus page; this is not a whole-page heap total.
This composition does not change the positive Menu-owned Column witness above.

A Window may prepare the exact eight-node Menu_Bar tree either as its sole
direct child or as the **first child of one directly Window-owned visible
Column** with one or two direct children. The Menu_Bar contains one visible
Row and three visible Menu_Item_View headers, each with one Label.
Menu_Bar.Planning, Menu_Item_View.Planning and Box.Planning supply the same
immutable scalar layout as Legacy. The Window exclusively owns the sole
Menu_Bar.Prepared candidate and its Row/Header lifetime holds; its three
Label.Prepared stages prepare typography outside LCBS. When the Bar is
nested, Box.Prepared keeps its original child lifetime hold, supplies the
Bar's original scalar measurement constraints and consumes only its
prepared measurement; the Window then gives the Bar the Box-computed
child rectangle. Neither owner duplicates the other's resources or
introduces a second layout solver or transaction. The Window-owned
Column's second child may additionally be one visible main-area Row
containing a visible two-leaf sidebar-shell Row and the same
bounded 2–12-page Stack (one selected, the remainder hidden).
Only this witnessed Column(Menu_Bar, Row(Row, Stack)) shape
admits the third Box depth. Its Stack page candidates reuse
the above measurement-only/selected allocation contract;
the original Box.Planning retains all allocation arithmetic.

All child identities, parents, lifecycle/generation, input revisions,
theme/scale and candidate freshness are checked before the one Window
LCBS publication of Label, Header, Row, Bar, enclosing Column (when
present) and final Window Geometry/pending state. Warm-cache reuse checks
both Box and nested Menu_Bar witnesses. Label candidates settle before
Bar and enclosing Box ownership; uncertain release quarantines the
complete lifetime chain without retry. The Menu snapshot and popup
Window remain with their existing Menu_Bar/Window owners and are not
part of the layout candidate. An ambiguous nested Stack release
retains its Box ancestry through the Window; independent safely settled
siblings need not be quarantined. Other header counts, hidden/reparented
headers, a Menu_Bar in a later Column position, more than two direct
Column children, additional direct Window siblings and arbitrary nesting
remain whole-root Legacy. A Stack outside its bounded page
contract is rejected before Provider work. The real Demo's
seven Scroll_Viewports and twelve heterogeneous Column pages
still do not qualify for full-root Prepared publication.

#### Internal Label binding staging

Label.Prepared provides two bounded intent-staging entries for future row owners.
Attached staging requires uninterrupted complete original-root metadata, parent,
factory and lifecycle proof, plus a separate actual row lifetime hold. Only an
exact built-in childless Label with certain ownership and no pending layout is
accepted. It enables deferred intent setters without touching existing layouts
or paragraphs; it is not a new layout candidate or publication witness.

Detached staging accepts an exclusive Alive, unattached, non-boundary built-in
Label only when active/pending layouts and paragraph resources are empty and
cleanup is certain. Under that row's authority it installs borrowed text and
image factory identities, advances the input revision and invalidates caches.
The owner must keep the supplying Window/runtime alive through adoption and
uncertain cleanup. No Provider work or new resource/lifetime owner is created.
Before structural adoption, root and row authority must prove exact target
factory equality again; changed identities refuse rather than invoking implicit
Legacy rebinding. External adapter binding runs only after all LCBS frames exit
and is limited to row intent setters, not measure/arrange/draw or factory/resource
mutation. These helpers alone do not admit a List or certify an arbitrary adapter.

An idempotent Widget text/image factory bind linearizes at its locked pointer
read and returns without factory identity dispatch. Continued equality after
release requires the caller's uninterrupted outer authority. Changed bindings
retain the existing validation, recheck, hook and rollback behavior; this is not
a claim that Legacy changed binding runs outside every ancestor LCBS. A certainly
abandoned resource-empty staged Label can rebuild through explicit Legacy
measurement; prepared resource construction remains a separate off-root phase.

### 6.3 Geometry observation

A canonical Geometry read returns position and extent from one coherent commit.
Callers shall not combine independent field reads and assume they describe the
same Geometry revision.

## 7. Visibility and layout participation

A non-visible Widget is not rendered, hit-tested, arranged by ordinary
containers, or included in ordinary container gap and measurement.

Measurement itself remains valid for a non-visible Widget.  A container may use
that capability only under an explicit rule, such as preserving a stable Stack
envelope.  Such measurement does not make the Widget renderable or arranged.

A hidden Widget may retain its last Geometry.  Visibility gates active snapshot,
rendering, and hit-testing use.  Visibility changes invalidate parent layout.
This minimum contract introduces no additional collapsed state.

### 7.1 Enabled state is not pointer transparency

`Widget.set_enabled(False)` closes that Widget's own interactive admission without
changing visibility, measurement, arrangement, or spatial hit-test participation.
A disabled Widget therefore remains pointer-opaque: input aimed at its occupied
geometry is not intentionally passed through to content behind it.  New pointer
and key interaction plus new keyboard-focus admission are suppressed, while
leave/cancel/reset/focus-out cleanup remains admissible so transient state can
retire deterministically.  Disabling the currently focused Widget retires that
focus, and focus traversal skips disabled Widgets.

The enabled value is local Widget state; changing it does not recursively rewrite
descendant values.  `set_hit_test_enabled(False)` remains the separate low-level
mechanism for deliberately pointer-transparent Widgets.  Neither state is a
substitute for visibility.

## 8. Container layout values and child options

Container-local layout values and parent-child relationship metadata belong to
the container that interprets them, not to the child as general Widget state.
They are mutated under the same structural LCBS authority that owns the child
relationship.

### 8.1 Padding and gap

Padding is container-owned inside space; zero is the default.  Measurement adds
padding exactly once per axis, and arrangement derives a non-negative inner
rectangle from the committed allocation.  If padding exhausts an axis, the
inner extent is zero rather than negative or wrapped.

Gap is inserted only between adjacent participating children or tracks.  There
is no implicit leading or trailing gap, and hidden children that do not
participate in an ordinary container do not create gaps.  A Box with `N` visible
participating children therefore contributes `N - 1` gaps when `N > 1`.

Padding and gap changes are `Measure_Changed`; equal assignments are strict
no-ops.  They do not require spacer Widgets or any traversal beyond the
container's ordinary measurement and arrangement work.

### 8.2 Generic child margin is deferred

The current minimum contract defines no generic child margin API, negative
margin, or margin-collapsing rule.  If a concrete requirement later admits
margin, it belongs to the container's `Child_Layout_Options` for that direct
child, is discarded on detach or reparent unless explicitly transferred by a
future contract, and must define measurement, arrangement, hit-testing, and
overflow semantics before implementation.

### 8.3 Box child options and main-axis allocation

The minimum Box relationship option is a non-negative grow weight:

- zero receives no share of positive surplus;
- only visible direct children participate;
- equal updates are no-ops;
- attach starts with default options;
- detach or destruction removes the options; and
- moving a child does not transfer the old container's options.

A Box first accounts for padding, gap, and visible children's preferred extents.
Positive surplus is distributed only among children with nonzero grow weight.
A deficit reduces children deterministically from preferred toward minimum.  If
available space is below the aggregate minimum, forced compression continues
deterministically toward zero without changing measured values or policy.

For distributable extent `S`, cumulative grow `P_i`, and total grow `T`, a valid
deterministic allocation is:

```text
A_i = floor(S * P_i / T)
share_i = A_i - A_(i-1)
```

An equivalent algorithm is permitted when it conserves the complete extent,
uses stable child order for remainder assignment, and cannot overflow.  Layout
does not depend on platform floating-point rounding.

### 8.4 Grid minimum contract

Grid follows the same logical extent, LCBS ownership, invalidation, padding, gap,
determinism, and arithmetic rules as Box.  Its cell and track metadata is
container-owned.  Each participating direct child has exactly one committed cell
placement.  Attachment and placement become observable coherently, and detach
removes the placement under the same structural LCBS authority before tree
ownership can end.  Intrinsic Grid measurement is derived from current visible
child measurements, track definitions, spans, gap, and padding; committed Grid
Geometry is not an intrinsic-size input.

Track and span distribution conserves the available extent with a deterministic
integer remainder rule and never relies on arithmetic wrap.  Unconfigured tracks
use the container-defined default weight.  A zero-weight track receives no
proportional share while the participating axis has positive total weight; if the
participating total is zero, tracks use a deterministic equal fallback.  Topology,
track definitions or weights, gap, and padding are `Measure_Changed`; equal
assignments are no-ops.  Grid-owned track weights, gap, padding, and committed
cell re-placement advance the container's local layout-input revision under the
effective LCBS before mutation, independently of parent invalidation. Ordinary
attachment/detachment uses the Widget structural revision fence. Terminal
revision saturation closes prepared admission without disabling legacy mutation.
Grid never allocates a row-by-column Cartesian matrix; a dense index-derived
implementation publishes an explicit per-axis track bound and checks that bound
before index-derived allocation or traversal.

The shared Grid arithmetic consumes an independent bounded value copy of
active track weights, cumulative endpoints and scalar cell boundaries.
Ordinary Grid measurement/arrangement and the bounded direct 2x3 prepared
Grid candidate use the same exact integer prefix, span, gap and distribution
rules. Copying track weights does not capture cell membership or authorize off-LCBS use of
Widget state; a prepared Grid still requires separately validated cell,
lifetime, parent, revision and boundary witnesses before publication.

When the incoming horizontal maximum is finite, Grid subtracts horizontal
padding, distributes that finite extent using the same track weights and gaps
as arrangement, and measures each visible cell with its resolved span width.
Width-dependent child height therefore contributes to Grid's measured height
at that width. An unbounded horizontal maximum preserves the whole-Grid
intrinsic measurement path; this rule does not impose finite row heights or
alter incoming vertical constraints. Per-call scalar snapshots remain independent
of reentrant changes to the Grid's cached endpoint storage.

Prepared child measurement and publication staging use the same captured
per-cell constraints. Final allocation is a separate input: a later narrower
allocation is not a new measurement epoch and does not promise automatic
subtree reflow. The enclosing owner must provide a coherent constraint epoch;
this rule does not relax membership, lifetime, revision or stale-publication
checks.

### Shared-column Form

`Guiyom.Widget.Layout.Form` owns one container's label/value cells.
`add_cell(child, row, role)` admits one direct child per positive row and
`Label_Cell` or `Value_Cell` role. Generic attachment is rejected before
reparenting. Row indices are bounded by `MAX_ROWS = 4096`, independently of
content extents; this bounds dense relationship storage and traversal to two
slots per admitted row. Empty rows contribute no space. A missing, hidden,
detached or destroyed cell contributes neither measurement nor a stacked gap;
the surviving cell remains valid. Detach clears its exact relationship under
the existing structural boundary before child ownership can end.

A natural-width pass finds each visible column's maximum preferred request.
When both columns exist, one spacing separates them, even if their cells occur
in different rows. If their combined requests fit the chosen inner width,
labels use the shared natural width and values use the remainder. If they do
not fit, the entire Form stacks each row's label then value at the available
inner width. Fit uses checked remaining-space comparisons, never a saturated
sum. This content-derived threshold is not a readability guarantee.

With finite parent width, Form requests the width used for content measurement;
with unbounded width it requests natural columns. Its own horizontal size
policy and the parent interval participate before the height-for-width pass,
so granting the composed preferred width does not itself introduce new wrapping.
The final-width pass measures each participating child with a finite column
maximum and unbounded height. Distinct minimum/preferred row heights are
aggregated with spacing and padding. Arrange repeats the bounded measurement
against actual allocation, which remains authoritative over size policy.

Two-column cells fill their row's common maximum preferred height, retaining
the existing Row-style allocation and each control's text alignment. Stacked
cells use their own preferred heights. Rows and gaps consume only remaining
vertical allocation; parent-forced compression adds no paint clip. Ordinary
ancestor clipping, focus/input order and control padding remain unchanged.
Rows are placed by ascending row index; focus traversal retains child attachment
order. Applications should attach cells in their intended interaction order.

Spacing and padding default to zero. Equal setters and equal placements are
layout no-ops; equal placement still performs ordinary resource binding work. The one Form-owned row vector is relationship metadata; there is no
additional Widget, text cache, scheduler or rendering owner. Each measure or
arrange makes two child measurement passes plus bounded row traversal. Logical vector length and traversal never exceed 4096 rows. Retained allocation
capacity follows the vector implementation and may exceed that logical
high-water mark; no layout scratch array is allocated. Text-provider cost remains content-dependent. Common
measurement, partial-arrangement, failure and lifetime rules above apply.

### 8.5 Flow minimum contract

Flow preserves visible child order and packs children left-to-right into lines.
With a finite inner width, the next child starts a new line when its preferred
width plus the inter-child gap would exceed the available line width.  With an
unbounded inner width, all participating children remain on one line.  Hidden
children do not create items, gaps, or lines.

The same non-negative `spacing` value is the horizontal child gap and vertical
line gap; padding follows the common container contract.  Measurement is width
constraint-sensitive, arrangement uses the committed child measurements, and an
oversized child may be forced down to the available inner width.  The minimum
implementation performs bounded O(N) measurement and O(N) arrangement with O(1)
auxiliary state; it does not retain line caches or allocate per-line metadata.
The existing scalar packing is shared through incremental Flow.Planning
operations, not a frozen child array. Legacy continues to traverse children and
invoke their actual virtual callbacks in order. Padding-derived constraints
and inner axes are captured at entry; each child's current visibility is read
when reached. Measurement invokes that child's measure callback before packing
its current minimum/preferred results with current spacing. A callback's changes
to later children or spacing therefore retain their established effect.

Arrangement consumes previously measured preferred sizes; allocated width does
not implicitly remeasure or reflow child typography. The scalar next-rectangle
step performs wrapping and coordinate checks before the actual child arrange
callback. Only after that callback succeeds does the advance step update row
width, clipped row height and item count, including its existing overflow check.
Later fully clipped rows still preserve spacing. The planner accesses no Widget
or Provider and owns no resource. Failed scalar state is discarded, not promised
transactional rollback or retry safety. This extraction adds no Prepared Flow
owner/cache, retained storage, new admission, or capacity/depth allowance.

The internal Flow.Prepared owner captures exact Flow with at most 256 exact
shallow Column children under complete original-root authority. This is an
owner capability. Bounded composition opts in only at a generic Stack page
Column or generic View content Column root. Each Flow child uses the existing
shallow Box capability; recursive Flow/Box grammar is not introduced. An explicit
intrinsic mode forces participation of the effectively hidden Flow root only;
locally hidden child Columns remain inactive. Ordinary participation also
requires the captured ancestor hint and local Flow visibility.

The limited candidate sizes its child slots to actual arity before child
ownership. A participating child is retained solely by its existing Box
candidate; an inactive child has a direct Widget hold and revision/visibility
witness, but no child candidate or publication. Slot references are obtained
before recording ownership, and populated storage is not resized. The candidate
retains Flow, not its boundary or expected parent. The caller keeps the original
root alive through off-root work and settlement; the parent is an identity
witness, never dereferenced after capture. Reparenting invalidates captured
inputs. Full current-tree authority remains the enclosing caller's obligation.

Preparation consumes each child Box's original measure-stage result exactly
once and uses Flow.Planning to produce Flow measurement. Ordinary allocation
computes all child rectangles before forwarding them to those prepared Boxes;
it does not remeasure at final width. Intrinsic mode refuses allocation before
changing stage state and publishes measurements without assigning Geometry.
The caller establishes currentness before scalar recursive readiness and any
axis-held publication. The publisher checks scalar readiness, not fresh
currentness; it acquires no child Widget lease and calls no Provider.
Flow cache validity is cleared before the first child publication and is set
only after every child and Flow write succeeds. Completion and settlement run
outside root/axis guards. Successful repeated settlement is a no-op; uncertain
settlement rejects at entry before further child work. The buffer is freed only
when all owner obligations are certainly settled and the candidate is disposed.

The persistent Flow cache is scalar: captured own inputs/mode, child count and
active count plus current active child Box caches. This relies on the existing
unique enclosing child owner and caller-owned constraint epoch, not arbitrary
independent Prepared publication into descendants. Topology/reordering and
participation changes invalidate the relevant revisions/counts; inactive private
inputs remain unconsumed. Real spacing/padding changes now advance Flow's own
layout-input revision and clear its cache; no-op setters leave it unchanged.
Legacy measure/arrange clear that cache before callbacks, preserving the
incremental Legacy semantics above. No persistent child witness array, extra
Box published-envelope API, resource manager or stronger interference contract
is introduced.

Bounded Flow composition is an explicit container exception, not a thirteenth
leaf kind. The root-only `allow_flow` capability consumes the existing nested
Box allowance; nested Boxes, Frame-owned Boxes and Flow's own shallow Columns
keep it disabled. Known Scroll-page shape lookup does not gain Flow implicitly.
Shared Stack capability also covers the existing non-Menu Column(Stack) and
wrapped Layouts route; those routes retain their existing outer owners.

The enclosing Box owns the Flow candidate and includes it in currentness,
allocation, scalar guarded readiness, publication, completion and once-only
settlement. Capture records ownership before fallible child capture. Warm cache
dispatch uses the same explicit capability as capture. A Flow-bearing page Box
is non-staged with deferred allocation: preparation consumes original child
measurements once, and allocation does not reflow typography. Unsupported staged
calls reject before preparing that Flow; earlier siblings of an invalid caller
are not promised Provider-free execution. Axis-held publication acquires no
child lease and invokes no Provider. Uncertain child settlement leaves the
outer Box owning the candidate and rejects retry/disposal at the outer guard.

This exception adds no external View pair, owner slot, recursion allowance or
capacity increase of its own. Stack 12, Field 4 and local arities remain
unchanged; the current shared root and mixed-owner limits are specified above. This does not grant direct Flow capability to staged Box or
Form-cell lanes or arbitrary full Demo pages; an existing wrapped Stack still
owns its separately qualified one-stage page candidate. A selected generic
View uses its final exact content constraints; hidden View preparation uses
its history-resolved measurement envelope. This does not remove the existing
Legacy View corrective child remeasurement before arrangement.

Alignment, justification, vertical flow, independent row/column gaps,
breakpoints,
and child grow are deferred until a concrete consumer requires them.

### 8.6 Scrollable viewport minimum contract

Scrollable viewport state is logical Widget state.  Per axis, viewport extent,
content extent, and scroll offset are non-negative extents.  The maximum offset is
`max(0, content_extent - viewport_extent)`.  `Scroll.set_geometry` names the second
extent `content_extent`; `get_content_extent` returns that stored extent, while
`get_max_offset` derives the legal maximum offset.  State is normalized before equality
comparison, and assigning the same normalized state is a strict no-op.  Offset,
viewport extent, and content extent are observed as one coherent state rather than
through independently timed reads.

Scrolling is independent per axis.  Making one axis scrollable does not implicitly
remove the finite measurement constraint from the other axis.  In particular, a
vertical scrolling viewport can preserve its finite horizontal constraint so
width-sensitive content such as Flow reflows before vertical overflow is exposed.
The scrolling axis may measure content without a finite viewport maximum, subject
to the ordinary checked-arithmetic and resource bounds of this document.
`Guiyom.Widget.Scroll_Viewport.Axis_Policy` is the concrete spelling for this choice.
`Guiyom.Widget.Scroll.Snapshot.offset`, `set_offset`, and `get_offset` name the
current scroll position explicitly. `viewport_extent` names the visible extent and
`content_extent` names the full scrollable extent; the API does not use generic
`value` or `page_size` terms for this geometry. `Scroll_Viewport` exposes borrowed per-axis state through
`get_vertical_scroll_context` and `get_horizontal_scroll_context`.
`Scrollable` removes the viewport maximum for child measurement on that axis;
`Constrained` preserves the incoming maximum and arranges the child at the viewport
extent. A composite/grow parent may still allocate that viewport narrower than the
maximum seen during measurement. In that case `Scroll_Viewport` performs one bounded
corrective child remeasurement with the actual constrained viewport extent before
publishing Scroll geometry or arranging content. It retains only O(1) constraint
signature state so an unchanged steady-state viewport reuses the actual extent
instead of repeating the corrective pass on every layout. Existing
`Scroll_Viewport.create` calls remain bilateral-scrollable by default.

Viewport arrangement and both bounded prepared Scroll lanes use the same
value-only content-rectangle/clip projection and range-clamped offsets.
Scroll.Context remains the sole offset/range owner. Every effective offset,
line-step or geometry change advances its non-wrapping owner-local revision;
equal normalized changes do not. Saturation rejects before publication.
An ordinary per-axis Snapshot carries values, not freshness authority.
The existing Scroll.Prepared two-axis guard holds both exact Context mutexes
in stable address order; it is task-affine and exception-safe. Paired
observation detects ABA. Guarded geometry publication preflights both axes
(including revision capacity) before either axis changes. Window holds its
lifetime and root LCBS first and publishes only callback-free scalars and
candidate-owned resources while holding the paired guard. Notifications,
post-publication completion and teardown occur after releasing the guard.

The same internal Scroll.Prepared owner provides a one-axis conditional offset
commit. A retained lease supplies the complete value and nonwrapping revision;
both must still match before a scalar change. The caller holds its exact root
LCBS before the Scroll mutex, and neither operation invokes observers. Stale
observations reject without mutation or notification; revision exhaustion
rejects a change before publication, while an unchanged value remains a no-op.
Scroll_Bar press, drag and repeat use this boundary to qualify the current
pointer claim, allocation, typography/scales and gesture state at the actual
offset commit, not only before an unlocked calculation. Notification runs after
both owners are released through a retained lease; committed offsets are not
rolled back when an observer raises or retires the Bar. Continuations revalidate
the live claim before touching a potentially retired member lease. This adds no
public guard, queue or second Scroll authority.

The same Scroll.Prepared owner defines one bounded Multi_Guard over
**1–15 distinct real axes**, including single-axis and paired owners. The
caller pins every supplying Context lifetime and acquires its original root
LCBS first. Null, retired or duplicate state identities and empty/over-budget
sets reject before locking. Logical indices follow input order independently
of array lower bounds; all physical axis mutexes use one canonical address
order, never one owner pair at a time. Guards are task-affine and release the
exact acquired states in reverse order. Release consumes lock obligations
before physical unlock, preventing destructive cleanup retry.

Combined viewport/content/offset/line-step updates validate the entire batch
before any mutation: geometry is nonnegative, line step positive, and each
effectively changed Snapshot has revision capacity. Offset clamps against the
new geometry. Each effective Snapshot change advances its axis revision once;
a normalized no-op remains legal at saturation. Conditional callers must first
match complete value/revision observations under that same uninterrupted guard;
updates do not silently supply this proof. Returned flags describe offset
changes only. No callback, notification, allocation, deallocation or external
work runs inside the guard. Any required notification occurs after axes and
root are released, while the exact supplying Context lease remains live.

Pair_Guard retains its two-axis contract. Existing 1–7 Viewport pair wrappers map
pair i to logical axes 2i−1/2i, reject odd axis batches and retain their existing
geometry-only semantics. The mixed guard has fifteen-axis storage while the
pure Viewport routes retain their seven-pair limit. This remains a stack-resident
lock guard, not a new Scroll state, global mutex or task owner. Normalizing real
axes alone does not admit List_View, arbitrary nested trees, independent Widget
commits or full-Demo Prepared layout; owner capture/publication still requires
its own qualified topology, lifetime and original-root proof.

Scroll_Viewport.Prepared can now capture a **candidate-only** nested
Viewport under its actual, position-validated immediate parent (a
sidebar Row in the bounded fixture), while retaining the original effective
root LCBS boundary. The candidate retains the Viewport and
independently retains its immediate parent until all descendant and Viewport
resource/hold settlement has succeeded; ambiguous release preserves both
obligations. It validates the borrowed parent identity, child position,
lifecycle, factory and nonwrapping layout revision, plus both Scroll Context
revision snapshots and the existing descendant, theme and generation
witnesses. Parent A/B/A, Scroll offset A/B/A and retirement refuse freshness.
Nested candidates can prepare typography but explicitly **cannot pass**
the standalone paired-axis publisher. The Window may instead publish a
narrow exact root Row with a paired Scroll_Bar after independently owning
the complete subtree, validating the Bar's retained lease identity against
the Viewport's vertical Context, and acquiring the existing Multi_Guard.
No arbitrary parent topology or subtree-only publication is authorized.
The original direct-Viewport candidate and cache path remain supported.

The existing Box.Prepared also accepts one explicitly enabled,
**candidate-only** Row(Scroll_Viewport, Scroll_Bar) scalar slot. It
retains both children through its ordinary Box lifetime chain, but the
Window must independently own the Scroll candidate and its Scroll
Context guards. Under the original root boundary the Box freezes the
exact Row, child positions and layout inputs. Off LCBS, the owner
supplies a once-only Scroll measured result together with the exact
child constraints used to obtain it; a mismatched measurement pass
fails before any geometry change. The original Box.Planning arithmetic
derives the child rectangle without a second layout solver. Scroll's
frozen measurement composes the original viewport intrinsic envelope
and size policy, without reading live Widgets or calling a Provider.

When the assigned child rectangle differs from the captured Scroll
allocation, Window settles the initial candidate and recaptures it at
the exact final rectangle outside LCBS. A changed viewport intrinsic
envelope invalidates the batch without committing the old Box estimate.
If the first candidate's settlement is uncertain, the Window is
quarantined and no second release is attempted. The normal Box
publisher and standalone nested-Scroll publisher continue to reject
this shape; only the Window invokes the guarded Box/Scroll variants.

For the exact sole Window root Row, or its bounded outer
Column(Menu_Bar, Row(sidebar-shell Row, bounded 2–12-page Stack)) variant,
one original LCBS validates the full hidden-inclusive graph, including
the Bar's exact vertical Context lease and every ancestor/candidate
revision, factory, generation, visibility, measurement and geometry
witness. The nested Box chain passes a single frozen Scroll measure
with its constraints witness to the sidebar-shell owner, and propagates
the final allocated rectangle back to Window. The Window owns that
Scroll candidate and the Menu candidate separately from the Box
retains. It acquires one global-order Multi_Guard pair, rejects axis
ABA and revision/geometry inadmissibility before any write, then
publishes the Menu, all Box/Stack/Bar children, Scroll descendants/axes
and Window root without callbacks or cleanup under these locks.
A final-width corrective remeasure changes content placement but must
not overwrite the Viewport's original intrinsic measure from its
pre-allocation constraints. Unexpected post-child publication failure
permanently quarantines Window; completion and lifetime release occur
outside LCBS and Scroll mutexes. Warm-cache admission independently
verifies the Bar lease identity, Box child graph, Menu and Stack
witnesses, and Scroll subtree/axis revisions. The original direct
Window Scroll path retains its standalone Pair_Guard dispatch.

The existing Menu/sidebar/main-Stack shell admits direct View pages and exact
direct Row(View, vertical Bar) pages beside Button, generic Column and known
Basics/Progress Scroll-column pages. A second explicit route admits a visible
sole root Column whose sole child is a visible Stack. This shallow non-Menu
route permits the same direct View and direct paired Row pages plus ordinary
Button/generic Column pages; known paired Scroll rows inside Column pages
remain Menu-route-only. Stack remains 2–12 pages with exactly one selected.
Both direct page kinds require the explicit generic View owner capability
above: a locally visible nonempty Column,
twelve exact leaf kinds plus the bounded Frame exception, existing one nested-
Box allowance. Field ancestry is four for default callers; the explicitly
qualified generic View route uses the existing complete-root Field scope
described below. Vertical policy must be
Scrollable; horizontal policy may be Constrained or Scrollable. Rich Layouts,
Form/Grid/Split/Flow/custom content is not implicitly admitted. Mixed root
siblings and separately staged Form routes are not added.

Discovery uses one phase-local fixed-capacity borrowed plan, sidebar first
when present, then every external page in current Stack order. The plan records
its explicit route; entries record owner kind, actual parent/ordinal and View
identity. Complete
current-tree metadata/parent authority precedes collection. Every paired page
proves the actual vertical Bar lease; a direct View page needs no fake Bar.
The direct Row grant requires exactly two locally visible children, View then
Bar, with exact parent membership and the Bar bound to that View's vertical
Context. Only the Row's own visibility may be false for a hidden Stack page.
The existing default-false page-scroll permission admits this closed scalar
bridge, not arbitrary Rows or recursively granted containers. Window proves
and revalidates generic content and axis binding in capture and warm reuse.
All eight mixed Window slots include the sidebar and hidden owners; no owner
is omitted because its page is hidden.
Overflow refuses before candidate/Provider work; invalid recognized shells do
not become truncated valid plans. Ordinary non-shell routes remain distinct.
The borrowed plan is cleared before every unlock and owns no resource.

The same collection drives admission, capture, warm all-pair fencing and final
captured mapping. Each entry maps exactly once into a contiguous Window owner
range. A direct View page has one durable Stack Widget hold, recorded
immediately after retain. A direct paired Row instead reuses Stack's existing
Box-candidate slot: that Box owns the Row, its direct-child holds and the Bar
candidate. Window separately owns the View candidate and its content in both
cases. These existing holds survive off-root corrective View disposal and
recapture. There is no Stack-to-View candidate dependency or new manager.
Direct supplied measurements retain exact constraints, checked against loose
Stack constraints before consumption/recomposition and again for current/
publication readiness.
Release is attempted once; uncertain release preserves its obligation and
quarantine, not a retry or premature disposal.

Shared Box/Stack scalar readiness runs before axis acquisition and is reused
by guarded publication. Captured structural roles replace late topology
lookups; readiness includes all participating Column/Frame-Box descendants,
not only externally scrolling pages. No child boundary acquisition, Provider,
callback or logical shape walk occurs under the axis guard. Complete enclosing
current/authority and leaf readiness obligations are not replaced by that
scalar predicate. Local Stack cache alone does not prove direct View caches:
Window checks every matching mode, ordinal, constraints epoch and axis pair.

Standalone dispatch is explicit, never inferred from one owner or a null
parent. Selected singleton publication preserves Box-before-axis ordering;
multiple owners preserve atomic axis preflight and axes-before-Widget ordering.
A hidden singleton publishes measurement only without an axis geometry update.
For a hidden direct paired Row, its existing Box and Bar candidates publish
measurement only; Window publishes the View measurement separately. Row, Bar
and View Geometry and both axes remain unchanged. Matching intrinsic cache
checks retain the exact Row shape and locally visible View/Bar requirement.
Hidden owners still participate in exact revision/ABA and no-op-capacity
validation. All View publication remains Window-owned, followed by the root;
completion and settlement occur off locks. Unexpected post-write failure keeps
the existing fail-closed quarantine. The current root-excluded512 and mixed
eight-owner limits do not change direct-child256, default Field4, Stack12 or
the pure seven-Viewport limit.

The real Basics log is a separate, now-admitted **single-Viewport** shape:
one built-in `Scroll_Viewport` with both axes Scrollable, one direct
visible Label child, and (for a nested Window-root Row) one vertical
`Scroll_Bar` bound to that Viewport's exact vertical Context. The
original Window still solely owns the Row/Viewport/Bar/Label publication;
Scroll_Viewport.Prepared retains its exact Label.Prepared candidate,
captures both axis revision snapshots under Window LCBS and prepares
the unbounded intrinsic Label measurement outside LCBS. The existing
Viewport scalar projection supplies the final Label rectangle; one
Window-owned Multi_Guard pair preflights both axis revisions/capacities
before callback-free Scroll, Label, Bar and Window publication.
The Label is released before its Viewport and parent lifetime holds.
Warm cache, deep Label text changes, horizontal/vertical ABA, wrong-axis
Bar admission and post-child/pre-root terminal quarantine follow the
same original root authority. No independent Widget transaction, state
owner, layout planner or additional global mutex is created.

The Window admits **one to seven visible independent direct root Rows**, each with
one built-in visible Scroll_Viewport and one visible Scroll_Bar leased to its
sibling's vertical Context. Every root sibling must have that existing shape;
the Viewport's existing content predicates remain unchanged. An eighth Row,
a mismatched Bar lease or an unsupported sibling refuses the whole root before
candidate capture or Provider work. This does not admit seven arbitrary nested
Viewports, simultaneous real Demo pages or a List_View-owned axis.

Before inspecting a borrowed Row's logical state or child vector, discovery
proves its exact original-Window boundary identity and generation under its
boundary-publication mutex. It similarly proves both Viewport and Bar before
reading their logical state or Context/lease, then checks their parent links.
The caller holds the original Window LCBS without interruption and tree
ownership pins the borrowed Widgets. Cached target identity is compared through
a read-only access value before dereferencing the proved target's lifetime
control; no mutable cast or foreign-boundary acquisition is used. Only after
that metadata proof may lifecycle/reclaim state be read. The same non-counting
helper is reused by admission's existing budgeted parent/factory/revision
checks; discovery never consumes an additional node-budget slot.

The original Window owns every retained Scroll candidate and Box/Bar stage.
It settles and prepares any corrective candidate outside LCBS, capturing its
fresh inputs under the original LCBS, and validates the complete candidate
graph under that original LCBS. Owner indices identify
the exact root Rows and form one complete stage partition. One Multi_Guard
preflights all expected axis values/revisions and geometry capacities; warm
reuse also fences the entire batch, not sequential per-Viewport observations.
Publication follows the single- versus multi-owner order in §6.2. A failure
after publication starts quarantines the Window; ambiguous release is never
destructively retried. The existing sole-Viewport Pair_Guard route is unchanged.
This pure-Viewport extension does not itself increase either the current
whole-root budget or the separate 256-direct-child witness.

The **selected** full eleven-child Basics Column is now admitted
inside the exact Window-owned Menu/main/sidebar/Stack graph. Its last
Row holds a bilateral Scroll_Viewport with one Label and a Scroll_Bar
leased to that Viewport's vertical Context; the other ten direct
children retain their exact supported shape. The original Window,
not Stack or Box, exclusively retains both Viewport candidates under
one root LCBS. The existing Box/Stack scalar bridge propagates the
nested log's immutable measurement, matching constraints and selected
Row allocation. A changed final viewport allocation triggers an
exclusive candidate recapture outside LCBS; a changed measured
envelope rejects the complete publication.

The Window revalidates the full hidden-inclusive bounded tree, parent
and Bar leases, both Viewport/Label candidates, and four Scroll axis
value/revision witnesses before publication. One ordered Multi_Guard
preflights both pairs and updates all four Context axes together.
The Window then publishes the Menu, Box/Stack, Scroll/Bar/Label
descendants and final root without a second publisher, Provider
callback or separate application transaction. Cached reuse validates
the two Context pairs as one batch. Failure after any child publication
quarantines the original Window; ambiguous candidate release is never
retried destructively. An isolated post-child/pre-root failure verifies
terminal quarantine.

The **hidden** complete Basics Column now participates in that same
Window-root Prepared publication, with a separately retained log
Viewport candidate in explicit measurement-only mode. The original
Box/Stack scalar bridge forwards its measured envelope and constraints
but never assigns a hidden Row/Viewport/Label allocation. The Window
preflights both pairs' exact value/revision witnesses under the one
ordered four-axis Multi_Guard. It passes the hidden pair's *current*
viewport/content extents back to the batch, making both hidden axes
strict no-ops (including at saturated revision), while updating only
the arranged sidebar pair. The hidden Box/Stack Row publishes the
Scroll_Bar and parent scalar measurements without Geometry; Window
publishes the Viewport and Label measurements separately. Their
measurement-only cache witnesses cannot authorize ordinary geometry
publication. The former selected page's rectangles and both hidden
Scroll Context offsets remain intact. A/B/A page selection, deep
hidden Label/Bar mutations, wrong-Bar-lease recovery, warm cache and
an isolated post-child/pre-root terminal-quarantine probe cover the
selected/hidden boundary.

The common hidden-inclusive **512-descendant** budget applies. The selected
sole-page exception below does not itself authorize a heterogeneous Demo graph;
all independently qualified page and owner predicates must also hold. Last-axis saturation at the real nested
Bar lease, late deep retirement and ambiguous release failure need
further isolated proof; those scenarios must retain the original
fail-closed boundary. No additional Context owner, lock, mutable
global, generic subtree transaction or layout planner is introduced.

A nested or sole-root Scroll_Viewport may instead contain the exact
sidebar navigation Column: **one through six** locally visible, animation-
settled Expander groups followed by one action Button. Each group may be at its
coherent expanded/full/visible-content or collapsed/zero/hidden-content endpoint.
Running animation and intermediate/inconsistent endpoint states are refused.
Each Expander
owns its exact title Label and an immediate content Column holding
**one through eight** visible Buttons. All owned Button Labels and
the surrounding Menu/Stack descendants count toward the same original
512-descendant hidden-inclusive Window admission budget. An incomplete,
inconsistent-endpoint, actively animating, or unrelated topology rejects whole-
root Prepared admission before Provider work; it does not partially
publish any supported prefix.

The Window retains the sole original root/Scroll publication owner.
Scroll_Viewport.Prepared owns the navigation Column's Box.Prepared
candidate; each Box owner retains its exact Expander and, only when participating
and expanded, an independent content Column Box candidate. Collapsed content is
still shape-validated but is not captured, prepared, allocated or published.
Expander.Prepared retains one Label candidate for its participating title and
freezes theme-derived header/content
insets, animation-settled state and lifetime/revision witnesses.
Content Box measurement passes only immutable values back to the
Expander stage; the original Box.Planning computes final sibling
rectangles, and no callback or Provider work executes inside the
Window LCBS or Scroll axis locks. Normal child release settles each
content Box before its Expander title candidate and enclosing hold.
An uncertain content release leaves the dependent title owner unvisited and
retained; a title release failure occurs only after content has settled.
Independent later Box siblings still receive their first cleanup attempt.
Either uncertain chain preserves its enclosing lifetime under terminal Window
quarantine; retry cannot revisit consumed resources. The original two-axis
Multi_Guard pair, Scroll-context ABA rejection, Bar-to-Viewport lease
identity and one callback-free Window publication remain unchanged.
A completed Expander title or content revision invalidates the full
root and warm cache, never just its navigation subgroup. Other
Expander states and the Demo's full heterogeneous page/Viewport graph
continue via whole-root Legacy.

The direct settled Expander owner also has an explicit intrinsic measurement
mode. It forces receiver participation but does not override the required
locally visible title or closed content topology. Collapsed composition uses
only title/header measurement, excluding residual content padding; expanded
composition consumes the separately prepared content owner's immutable result.
Ordinary expanded Box callers preserve their original Initial/Measurement/
Publication sequence. The existing nullable content pointer suffices for the
collapsed caller; no permanent permission flag, slot growth or new registry is
introduced.

An explicitly qualified generic View content Column also admits a direct settled
Expander through that same Box owner in ordinary or intrinsic mode. Its content
must satisfy the existing shallow content grammar, with one through eight
children and no recursive Expander, nested Box, Flow or external-owner grant.
Complete original-root authority and this grammar are revalidated even for
collapsed content or a locally inactive Expander. Default-narrow capture and
warm queries refuse the direct Expander before inactive skipping; a previous
qualified cache does not transfer the caller's permission. Nested, Frame and
Flow callers retain their narrower grammar.

The participating content Box retains its Initial/Measurement/Publication
constraint stages in both modes. Intrinsic publication commits content
measurement before the Expander title/owner measurement, preserving every
Geometry, header event scalar and both Scroll axes. Its matching cache checks
the locally visible content beneath the genuinely hidden ancestor, never an
ordinary presentation cache. The pre-axis readiness path recursively checks
only existing private scalar readiness after whole-root currentness; it acquires
no child authority or Provider resource. Existing content-before-title cleanup
and independent-sibling settlement remain unchanged. This grant adds no slot or
owner and does not admit a Row page to Stack or qualify the Theme/full-Demo tree.

Intrinsic publication transfers the selected title measurement resources and
owner measure, never Geometry or the header event-routing scalar. Its warm
query uses the Label measurement cache, while ordinary publication/query use
the presentation cache. Mode and participation stamps must match; ordinary
inactive work performs no title/content preparation. Legacy measurement and
arrangement clear both owner cache modes before work. Locally visible intrinsic
or inactive Prepared draw refuses before chrome; this is not arbitrary stale
child/Theme draw authority. Publication-attempt and settlement-entry fences
separate fresh currentness from readiness and prevent partial-publication or
uncertain-cleanup retry. These source contracts remain subject to the current
DD checkpoint's native, lifecycle and requested-allocation qualification gates.

An ordinary outer Stack also grants a direct settled Expander to its generic
Column page through the existing Box owner. Topology, capture, selected-page
ordinary cache and hidden-page intrinsic cache carry the same explicit scope.
The Box wrappers default to refusal; the permission is consumed at the direct
Column page and does not widen paired Row, nested Box/Frame/Flow or intrinsic
Button-only Stack grammar. Existing shallow content and full original-root
metadata/parent/factory/lifecycle proof cover title, content and every inactive
descendant before logical access or participation skipping.

A selected page uses the existing Expander title measurement from its original
captured constraints; final allocation does not reflow that title. A hidden
page measures the supported intrinsic envelope while preserving Geometry and
header/input state. Collapsed content remains counted and authority-proved even
when it does not participate; local inactivity is not hidden-ancestor intrinsic
measurement. Intermediate animation and unsupported descendants remain whole-root
refusals. The bridge adds no candidate field, owner, axis or capacity and leaves
existing content-before-title cleanup and terminal uncertainty unchanged. It is
a Selection prerequisite, not admission of Selection's custom drag-and-drop
widgets, Tab ownership or the whole Demo.

The existing generic View content route forwards the existing
`complete_root_qualified` Field ancestry scope through its owned Box paths.
Admission, capture and matching ordinary/intrinsic warm queries use the same
scope. This permission requires a complete, current, hidden-inclusive proof of
the actual original-root tree; proving only the content subtree is insufficient.
Default Box callers retain the four-intermediate-ancestor Field limit. Qualified
callers use the shared 512-node ancestry witness, without independently increasing
the root budget or granting any new child kind, nesting level or participation.

Active owned nested Box, Frame-Box and settled Expander-content paths forward
that scope. Direct Fields are checked before inactive skipping. For an inactive
owned Box, or skipped Frame/Expander content, a bounded direct-Field scope check
preserves the existing caller's topology proof; it is not a replacement
intrinsic-family admission test. Thus inactive special Menu/main-area and
View/Bar Rows retain their existing grammar. Separate View, Flow, Form and Stack
owners do not inherit a blanket Field permission through this scan. Warm queries
reprove the requested scope even for inactive children: a previously qualified
Field stamp cannot authorize a default-narrow caller. Candidate ownership,
mode-specific publication, Geometry/axis preservation and cleanup ordering are
unchanged. This forwarding contract alone is not a full Theme or Demo runtime
qualification claim.

#### List-owned preparation boundary

The bounded List lane requires an explicit lifetime-immutable Label adapter:
item count and index-to-semantic/render data remain immutable while retained,
and binding establishes row intent rather than a mandatory per-frame effect.
Mutable adapters retain Legacy behavior. Initial Prepared admission is limited
to exact built-in childless Label rows, not arbitrary adapter Widget families.
Immutability does not imply callback purity or Widget authority. Count/create/
bind callbacks are invoked outside every LCBS and axis guard; binding is restricted to
intent setters and cannot perform layout, factory rebinding or resource cleanup.
List intent reentry and logical destruction remain possible and require fresh
authority proof on return; this is not a promise that arbitrary callback internals
never acquire locks.

Window owns the real List candidate and its single vertical Scroll axis. Box
borrows only constraints, measurement and final allocation through the existing
Frame candidate and its owned Row; no fake View, horizontal axis or Box-owned
List candidate is introduced. The scoped structural route is a locally visible
Frame with one locally visible Row(List, locally visible Bar). Window separately
proves the Bar's vertical lease on that exact List. Requested scope is checked
before inactive skipping. Existing Frame-only paths retain their three stages;
the external List Row has one original-envelope stage and deferred allocation.
Guarded publication propagates through the Frame without changing its ownership.

Complete original-root metadata, parent, factory, lifecycle and revision proof
covers every realized row, including surplus hidden pooled children. Model count
is not Widget count. Pool growth is bounded before creation by the actual
remaining root budget, separately from the local 256-row pool ceiling. The
current shared bounds are 512 descendants, fifteen real axes and eight mixed
owners; this List route does not independently raise them. Pointer lifetime holds do not replace current authority.
An exclusive candidate-owned pool-staging claim excludes competing staging and
pool-mutating Legacy arrangement before effects. Public height, selection and
reload intent remains legal and revision-fenced. A legacy-arrangement depth
fence prevents Prepared admission from callbacks inside
an unfinished Legacy arrange, without pretending that Legacy is transactional.

A Window may seed the initial active-List allocation from previously published
outer geometry only after a separate, positive geometry proof. Its internal
geometry epoch is not the broad layout/input revision: offset-success
notifications still advance the latter and preserve pending-layout and strict
input retirement. Generic invalidation, including root-local layout intent
changes, conservatively advances the geometry epoch and invalidates the seed.
A later offset notification cannot erase that invalidation. Epoch saturation
permanently disables the seed; a notification reason alone proves no freshness.

The proof retains existing lifecycle, original-boundary, Theme/configuration,
child-revision and descendant-cache checks. Under the existing unified axis
guard, current non-offset extents and line steps must match the published
geometry witnesses, with saturated revisions rejected. Every freshly captured
List/View axis is then checked against that same witness before seeding or any
callback, closing the guard-to-capture gap. Matching restored values establish
geometry equivalence only, not absence of intervening mutation or an old axis
publication receipt. Qualified View and Form checks synchronously borrow the
same immutable prior-published-root stamp under the original root authority;
ordinary callers pass null and retain strict validation. The carrier is internal
caller-disciplined evidence, not an independently unforgeable capability. It is
never retained and does not restamp a receipt. Form propagates it only through
its supported Box/Field checks, preserving local, child, boundary, mode,
visibility and Theme/scales proofs; unsupported owners conservatively fall back.

A visible View geometry check retains its existing horizontal/vertical pair and
compares non-offset content/viewport extents and line steps, rejecting exhausted
actual or cached revisions. The hidden measurement query adds no axis relaxation;
it carries the same qualified stamp through supported descendants. Window's
final ordered multi-axis guard, fresh captured-axis linkage and fresh final
preparation/publication remain mandatory. These geometry-only queries grant no
ordinary paint, input/caret or candidate-publication authority and do not imply
propagation through every container.

Only a positively proved route with an active List can omit the first full
preparation; cold, invalid or unsupported routes use the existing path. All
active Lists receive proven allocations, and every captured candidate remains
owned even if it has not been prepared. Binding callbacks retain their existing
off-LCBS authority checks. The old plan is still certainly settled and disposed,
followed by fresh complete capture and preparation; no stale candidate is
rebased and no callback is replayed to recover a seed mismatch.

Seed validity is published only after successful root publication using the
geometry epoch of the validated fresh final capture, not a newer epoch sampled
after completion or settlement. Failure or a rejected seeded attempt clears
validity so the next attempt takes full preflight. Existing single-attempt
cleanup, primary-exception preservation, busy-owner exclusion and quarantine
remain mandatory. This internal seed grants neither paint/input reuse nor
final publication authority and introduces no public consumer API.

Separately, fresh Window capture may use a nested visible View's current
positive rectangle as a provisional shaping hint when both freshly derived
external maxima are finite and contain its dimensions. Under the admitted root
authority, its parent must still match, its lifecycle must be Alive and no
reclamation may be requested. This is not the geometry seed or an old authority:
with the captured size policy and two finite external maxima, the View's exported
minimum/preferred measurement is independent of that provisional rectangle.
Measurement-only hidden Views, standalone paths, unbounded inputs and rejected
hints retain their existing allocation input.

Fresh capture and preparation still run. The fresh parent Box solve determines
placement; an exact allocation mismatch retains the existing certain settlement,
disposal, recapture and reprepare path before currentness and publication checks.
No old candidate, resource, cache receipt or publication witness is reused as
authority. Failure timing or Provider work may differ with shaping inputs, but
single-attempt cleanup, primary exceptions and quarantine rules do not change.

The initial outer plan is allocation intent, not publication authority. Each
external operation receives only durably copied operands. After return, the
whole current root is reproved before pool/relationship access. Operation
phase, pending/attempted state and completion remain hard invariants. A stale
receiver on callback return instead reports an explicit non-current outcome
before adoption or recording binding completion, leaving phase, witnesses and ownership
obligations unchanged. Window leaves binding for existing defer/settlement;
it does not refresh witnesses or replay the consumed operation within that
attempt. A distinct fresh attempt may invoke the adapter again. This outcome
is neither permission for prohibited callback behavior nor proof of successful
cleanup: uncertain provisional Create_Row transfer still requires quarantine.
New exclusive rows use the resource-empty Label staging transition and exact factory equality
under root plus row authority before adoption. The owner records ownership
before every fallible creation/transfer step. Row visibility is finalized under
preflight authority before recording the successful binding revision; publication
must not toggle it after Label capture/cache publication. Each completed bind
records its immediate row identity, index, parent/factory and input revision;
later callbacks
cannot legitimize changes to earlier rows by resampling all revisions afterward.

Once binding finishes, the old outer candidate must settle and dispose certainly
while the independent List staging artifact survives. Exactly one fresh complete
current-root capture follows. Fully retired ancillary owner descriptors are
matched against current owned members before dereference; this establishes fresh
structural membership, not historical object identity. Only the independently
retained bound List keeps its binding identity and artifacts. Fresh allocation,
effective row height, intent-derived axis
plan, row-index sequence and post-bind stamps must remain compatible with the
artifact before Label candidates are captured. Fresh selection/visibility intent
must be serviced by that plan; raw old selection identity need not be preserved
when the same bound rows still satisfy it. A mismatch defers ordinary
recovery; it does not recursively restage or accept a narrower plan silently.
Label resources are then prepared outside all LCBS frames.

Before publication, Window proves all owners current under the original root,
then acquires the distinct real axes in one canonical order. The List's single
axis and any View pairs share one whole-batch Snapshot preflight/commit. No
Widget authority acquisition, callback, Provider call or deallocation occurs
under that axis guard. Publication attempts are single-use and availability is
committed last. Offset notifications occur once after axes and root are released
through the retained owner; committed state is not rolled back on callback failure.
A coherent publication that changes a real offset may therefore leave the root
layout dirty through the existing observer notification. A subsequent fresh
attempt services that invalidation; only a settled root qualifies for strict
callback-free warm reuse. This is not a guarantee that every callback settles in
one further pass and does not authorize an unbounded retry loop. Any observed
additional preparation cost remains part of the later performance gate rather
than being excluded as notification overhead.

A locally inactive List contributes zero participation and needs no final Box
allocation. An ancestor-hidden, locally participating List instead uses its pure
intrinsic scalar measurement; it must not be confused with the inactive zero.
Neither lane materializes/binds rows or publishes axes, Geometry or input state.
Locally hidden Frame/Row/Bar shapes are refused rather than leaving a discovered
external owner without a captured scalar bridge. Warm reuse requires actual
mode, row/index/cache and axis witnesses, not initial scalar equality.

Partial publication leaves the transaction unavailable, never rolled back.
Certain cleanup releases independent obligations off-root; uncertain adapter,
row transfer or resource cleanup remains quarantined and is not retried. An
adopted logically destroyed row receives only its remaining storage-hold release,
not a second destroy. Cleanup may obtain current live receiver authority solely
to clear its own staging claim after certain row/resource cleanup. Uncertain
row recovery retains the claim; a later adapter/axis/receiver release failure may
occur after that claim has been cleared and still retains its unresolved
obligations without retry. Cleanup may not reuse old pool/publication authority.
These are the integration obligations, not a claim of completed List qualification
or measured whole-page CPU/heap cost.

#### Stack-owned scalar Text Editor layout boundary

The qualified Stack page route may consume the existing Frame-Box allowance
for an exact Frame → Column → one exact Text_Editor leaf. The exported shape
query is structural, not a Demo string or page-count test. Default-false
`allow_editor_frame` and inner `allow_text_editor` permissions are checked
before inactive skipping and in matching warm queries. Only that exact Frame
path consumes the inner permission; arbitrary nested Rows, Flow, Form,
Expander or generic View content do not inherit it. Ordinary Stack callers
use the same permission for selected and hidden pages. The separate intrinsic
Stack grammar remains Button-only, and Window's direct control/root grammar
does not gain a general Editor owner.

The Editor candidate holds one live Widget, not a Document Hold, paragraph,
Provider or viewport stage. Its enclosing Box durably records the candidate
before capture and retains the supplying root/runtime until certain cleanup.
It captures the existing bounded intrinsic scalar: zero without a qualifying
published line, otherwise the existing first-line height, never whole-document
or aggregate viewport geometry. Initial, Measurement and Publication stages
compose that same captured scalar with their actual constraints. Fresh
currentness compares the scalar as well as Widget/root, factory, Theme, scale
and lifecycle authority, because Editor presentation can change without a
Widget layout revision.

Ordinary publication commits the composed measure, Geometry and the same
viewport-size/caret-reset effects as Legacy arrangement. Intrinsic publication
commits only measurement, preserving Geometry, viewport and caret state.
Two stored scalar witnesses describe the consumed intrinsic and published
measurement; they are postconditions, not independent cache authority.
The caller must first prove its own published Box mode/stamps and the complete
current original root. Initial zero witnesses cannot establish publication.
No viewport preparation, document I/O, shaping or Provider work is introduced
into root/axis publication. Existing Editor staging and document lifetime
protocols remain the sole owners of those resources.

Publication and settlement attempts are fenced before effects. The leaf has
no completion callback; settlement attempts its Widget release once, and an
uncertain release retains the candidate and supplying lifetimes without retry.
Box sibling cleanup remains independent. The added Child_Slot pointer and
Editor witnesses require compiled-storage and actual-arity hold/state evidence.
Requested-allocation and whole-page CPU/heap costs remain unmeasured under the
existing broader quantitative gate, not a new required probe for this unit.
This source contract is not a requested-byte, whole-page cost or qualification
claim. Current evidence and pending gates belong to the DD checkpoint.

#### Fresh hidden Field numerical receipts

The private generic-Scroll route may request numerical reuse only through an
ordinary staged, measurement-only, whole-root-qualified Field Candidate.
Capture retains the normal Widget lifetime and exact parent/boundary authority.
Under that same uninterrupted capture lease, a qualified hidden intrinsic source
may supply Size and its raw text height; raw height is copied directly, never
recovered by subtracting saturated padding. Immutable intrinsic provenance
identifies successfully prepared unwrapped typography, possibly carried through
fresh numerical receipts; it is not currentness or publication authority.
All semantic inputs are still captured. An unavailable source takes the ordinary
fresh typography path; ownership quarantine remains an error, not a cache miss.

Preparation creates a fresh no-geometry receipt with the captured metadata and
composes the captured numbers against each stage's actual policy and constraints.
The numerical branch borrows no old paragraph, layout or receipt owner. Before
publication, ordinary input/lifecycle/ancestry/Theme/scale validation still
applies; an unpublished reused Candidate additionally re-exports under its
original root and compares both Size and raw text height. Metadata-only
replacement or cache revocation must reject it even without a semantic revision
change. The existing whole-root transaction remains the publication authority.
No old presentation stamp is rewritten and no separate Box scalar publication
role substitutes for the normal Field Candidate.

Normal publication swaps a genuinely fresh receipt into the Field and transfers
retired resources to the Candidate. Existing once-only settlement, retained
Widget/factory lifetimes and uncertain-release quarantine remain unchanged;
there is no retry of an uncertain resource release. Strict published-cache,
draw and caret checks are unchanged. Hidden numerical receipts confer no visible
geometry or caret authority; hidden-to-visible preparation requires fresh
typography and geometry, and Legacy transitions retain their existing mode and
synchronization rules. This bounded reuse does not authorize skipping hidden
sizing or reusing old candidates, nor establish a performance improvement.

#### Hidden Progress/Scroll intrinsic-only boundary

The initial hidden Progress increment qualified one real Column page, either
Basics or the exact eight-child Progress page with thirty-Label Viewport content,
alongside Button placeholders and the sidebar under a four-axis guard. That
historical fixture was not a grant for simultaneous real pages or a third pair.
Current all-page and mixed-owner contracts above govern later composition; the
original Window remains the sole publisher, and the page's manual horizontal
Context remains independent.

The private Widget.prepared_visibility_locked helper requires a retained,
live self and the caller's uninterrupted ownership of the exact boundary LCBS.
It verifies the current boundary generation and bounded ancestor provenance,
rejecting absent, retiring, cyclic or over-budget ancestry. Only ancestors
proved to belong to that boundary may contribute visibility. The boundary's
own visibility is not folded into descendant effective visibility. This is
a private witness helper, not a new lock or lifetime acquisition protocol.
The existing Field caller retains its four-ancestor limit. The shared
MAX_PREPARED_TREE_NODES value is 512; the separate Window root-child plan
capacity remains 256. Qualified ancestry does not widen the default Field scope.

Hidden page and flat-content candidates retain locally visible descendants
for intrinsic measurement, while capture, currentness and cache reuse require
effective invisibility under the original boundary. They receive no hidden
allocation authority. Viewport preparation skips Box allocation, and hidden
publication writes measures and measurement-only cache witnesses, never page,
Row, Viewport, content or leaf Geometry and never Scroll Context axes. Ordinary
Geometry-cache validity is not borrowed from measurement-only publication.
The original Window preflights the entire tree and all guarded axes before
publication; a stale hidden witness defers the whole root without scalar commit.
Existing candidate ownership, once-only settlement and uncertain-release
quarantine remain unchanged.

Box.page_scroll_row_locked validates the known page and returns its exact
external Row; Window independently proves the bound vertical Bar's Context.
The same page capability is used by Stack admission, capture, cache and guarded
publication, rather than a Basics-only selected-page assumption. Hidden Box
Button children now delegate intrinsic cache validation to the actual Button
owner; Box no longer stores the duplicate eleven-slot Button-label revision
array. Box retains its direct-child revisions, parent/root and topology witnesses.
Stack retains its existing conservative borrowed Label revision witnesses and
also checks the matching Button-owned cache for hidden pages. Thirty flat Labels
retain their own child-revision and intrinsic-cache witnesses. Removing duplicate
storage does not admit more Button positions, change local participation, expand
Field's four-intermediate-ancestor bound, or relax local 256 limits.

#### Selected Progress/Scroll Prepared boundary

The selected Progress/Scroll page adds one bounded sole-Window-child shape:
a visible eight-child Column containing the Demo's title/progress Label,
Progress_Bar, two-Button Row, manual-Scroll title, horizontal Scroll_Bar/Button
Row, Viewport title and final Scroll_Viewport/vertical Scroll_Bar Row. The
bilateral Scrollable Viewport contains one visible Column of exactly thirty
visible, childless Labels. The complete page has 49 Widget nodes, including
the owned Button Labels. A sole directly Window-owned Viewport may use that
same thirty-Label content through its existing direct paired-axis publisher.
Other counts, hidden or nonleaf content Labels and an incorrect vertical-Bar
Context lease refuse this shape before Provider preparation.

The Window exclusively owns the nested Viewport candidate. Its enclosing Box
chain owns ordinary page controls and passes only the captured Viewport's scalar
measurement, matching constraints and final allocation. Scroll_Viewport.Prepared
exclusively owns the content Box candidate; both content axes use the original
unbounded Scrollable constraints. Exact parent/boundary/generation, visibility,
revision, theme/scale and candidate witnesses remain mandatory. The selected
page's final Row is admitted explicitly, not as a Menu/main-area shape.

After any required final-allocation recapture, one original Window LCBS and one
ordered Multi_Guard pair preflight and publish the page, Viewport descendants,
both Viewport axes and final Window state. The manual horizontal Bar retains its
independent application's Context; that Context is not added to the Viewport
guard or rewritten by layout. Late axis ABA or descendant mutation rejects
stale publication and leaves layout pending for a fresh opportunity. Publication
and cleanup retain the existing callback-free commit and terminal uncertain-
release rules; no second publisher or resource owner is introduced.

The selected-only shape does not itself authorize hidden Progress or the
Demo Stack; the bounded hidden-page contract above owns that separate route.
Arbitrary flat content remains unsupported by this selected-only route. The
current whole-root512 and independent direct-child256 limits still apply.

The original Grid and Layouts Column routes require the directly Window-owned
Scroll_Viewport to be horizontally Constrained and vertically Scrollable,
contain one visible Column, and be the Window's sole child. One admitted Column
is the original one/two-child Grid route: a
visible 2x3 Button Grid, optionally preceded by one visible Label.
Grid.Prepared solely owns its Buttons/Labels; the optional title has its
own Label candidate, and the Scroll candidate retains Viewport/Column.

The second admitted Column is the actual Demo Layouts page's ordered eleven
direct siblings: title Label, Frame(Column/Label), three-Button Row,
two-Label Column, Form(Label/Text_Field/Combo_Box), 2x3 Button Grid,
Stack-controls Row, two-Button Stack (including a hidden measured Button),
Split title Label, horizontal two-Button Split_Pane and vertical two-Button
Split_Pane. This shape is admitted only with exact tags, parentage, immutable
input/revision, lifecycle/generation and full-root hidden-inclusive 512-descendant
checks. The Scroll candidate retains Viewport; one Box.Prepared uniquely
retains the Column and nested non-Form descendants, while a separate
Form.Prepared uniquely retains Form cells. Measurement reuses Box/Form
planning with the existing constrained-width/unbounded-height child
constraints. The Box takes the Scroll projection's content rectangle and
provides the Form's final allocation; no second solver is introduced.

Window first verifies every candidate, theme/scales and both Scroll axis
revisions under the original LCBS. Its single callback-free publication
covers descendants, viewport, paired axis geometry and final Window
measure/Geometry/pending state. After unlocking, it completes Form/Box
publication, then settles Form before Box before Viewport. An ambiguous
descendant release preserves the enclosing holds in terminal quarantine;
A/B/A revisions on either Scroll axis reject the entire staged root without
partial geometry publication. Warm-cache observation revalidates both axes,
nested Box/Form and Text_Field's bounded three intermediate ancestor links
under the same Window authority. Arbitrary layouts, multiple Scroll root
children and the Demo's outer Menu_Bar/sidebar/twelve-page Stack remain
whole-root Legacy. Existing native scale/DPI probes do not establish pixel
or physical-input acceptance for this new eleven-sibling route.

Long-lived Scroll-to-Widget attachment follows `../widget-lifecycle.md`: a stored
Widget reference owns the required lifetime protection or is removed before the
Widget can be reclaimed.  One Context admits at most
`MAX_OBSERVERS_PER_CONTEXT` observers; duplicate registration is a no-op.  An
admitted notification owns an in-flight lifetime handoff, and Widget callbacks run
only after the Scroll-state mutex is released.  Detach closes future notification
admission while already admitted work may finish safely. Final Scroll-state
release drains the fixed-size set of exact observer retains even when an
individual Widget reclaim raises after its own consumption boundary. The first
failure remains observable; an uncertain reclaim is never destructively retried.
An explicit Context lease release clears the caller's reference before reporting
such a late cleanup error, so controlled finalization cannot reenter stale
state. This creates no separate Scroll retry or quarantine owner.

`set_geometry` reports the viewport/content geometry produced by the current layout
pass.  It stores the actual content extent even when content is smaller than the
viewport, clamps the offset to the resulting range, and does not recursively
invalidate the layout that just reported it.  A real offset change emits the
observer notification.  Equal normalized state schedules nothing.

Scroll arithmetic does not rely on signed wrap.  Wheel, drag, page, content, and
offset calculations clamp or reject out-of-range values before publication.
Keyboard and pointing-device operability remain governed by `../UI-DESIGN-GUIDE.md`.

## Scroll_Area composition (current implementation)

`Guiyom.Widget.Scroll_Area` is an ordinary backend-neutral parent Widget that
owns one `Scroll_Viewport` and two `Scroll_Bar` children. Its sole public content
subtree is attached through `set_content` to the viewport, which admits at
most one child; a second attachment fails before ownership transfer. Bars borrow
the matching viewport-owned `Scroll.Context` through their existing leases
and are constructed after the viewport so that reverse child destruction
retires those leases before the supplying viewport. No new scroll owner exists.

The internal Viewport and Bars are fixed structural parts, not replaceable
application content. If one is directly destroyed or detached through generic
Widget APIs, the child-detachment commit invalidates its exact Area pointer
under LCBS. That Area is then terminally incomplete: content attachment,
policy updates, measurement, arrangement and drawing fail explicitly instead
of dereferencing retired storage or presenting partial success. A component
already in `Destroying` also closes these operations before detachment.
The remaining owned parts must be retired by destroying the Area; they are
not silently recreated or rebound. The generic Widget destruction path
continues to manage existing Scroll Context leases and exact child ownership.

`Scroll_Area.ensure_visible(target, only_if_focused)` admits offsets for a live,
visible descendant of the Area's actual content using its last committed arranged
geometry; it does not measure, arrange, transfer focus or reveal ancestor
viewports. The caller keeps target storage alive and calls outside LCBS. The
existing logical boundary validates membership, visibility and optional current
focus; empty, foreign, retired or inconsistent viewport/content geometry returns
False without changing either offset. Structural misuse remains a contract error.
Both existing Scroll values are preflighted and committed together. Oversized
regions align to their leading edges rather than oscillating. True includes an
already-visible region and means only that this Area accepted its offsets, not
that rendering/native mapping completed or nested clipping was removed.

Notification runs after logical and Scroll locks are released, with exact Widget
holds and Scroll leases kept through settlement. Both axes' changed notifications
are attempted even if one observer fails; the first failure propagates without
rolling back committed offsets. Observers may reenter or destroy the Area.
Existing explicit observer-close Pending ownership and terminal cleanup remain
unchanged; this operation creates no new lifetime or event-loop owner.

Scrollbar **visibility** (`Automatic`, `Always`, `Never`) is independent per
axis and independent of `Scroll_Viewport.Axis_Policy`, which determines content
measurement and whether the content can overflow. `Never` hides only the
bar, not scroll input. Policy replacement commits both axes under the existing
Widget LCBS boundary and invalidates layout when changed. The default is
bilateral `Automatic` visibility and bilateral `Scrollable` axes.

An optional factory `scroll_bar_spacing` (default zero logical units)
separates the viewport from each **visible** bar. The reserved strip is
`min(available, saturating_add(Theme scrollbar thickness, spacing))`;
the bar itself remains anchored at the trailing edge with bounded thickness.
A hidden bar reserves neither thickness nor spacing. Even when an allocation
is smaller than the requested strip, viewport and bar remain nonnegative
and within the available extent. Display scale changes raster density, not
the logical spacing or Theme scrollbar extent. The concrete About License
consumer requests four units; its short content reclaims that strip.

A layout pass evaluates no more than four proposed combinations of bar
visibility. For each combination it measures the ordinary content at the
candidate remaining viewport width and height; bars consume their current
Theme/scale thickness. It selects a pair whose Automatic visibility matches
the measured overflow, with deterministic candidate order, then measures and
arranges the viewport at that selection exactly once. Candidate assessment
does not call viewport Arrange, which would otherwise publish speculative
`Scroll.Context` geometry. If no pair satisfies the visibility contract,
the pass fails explicitly rather than entering an unlimited oscillation loop.
The generic layout failure rule in section 6.2 remains applicable; it does not
promise an all-descendant rollback.

Automatic bar visibility is an output of the selected arrangement, whose
viewport and strip geometry is already solved. For these owned structural Bars,
private Widget publication preserves the local revision, pointer retirement,
hidden captured-route cleanup and repaint, omitting only redundant ancestor
layout invalidation. It requires the original held effective boundary and exact
current composition; Scroll_Area revalidates after virtual Viewport work before
borrowing Bars. Public set_visible semantics are unchanged. This narrow rule
neither makes arbitrary custom-content reentry safe nor adds layout rollback.

Bar input, repeat scheduling, Scroll Context synchronization, Widget lifetime,
DCTR snapshot publication and EBRA executor ownership retain their existing
contracts. A Scroll Area does not virtualize arbitrarily many content
children; the ordinary child subtree must have its own bounded layout and
allocation behavior. Overlay/kinetic scrolling and Scrollable-client
interfaces are not part of this minimum composition.

`List_View` defaults to automatic uniform row height (`AUTO_ITEM_HEIGHT = 0`).
An attached Window prepares one line of its effective default font outside LCBS;
the resolved height is that positive line box plus twice
`Theme.metrics.list_row_padding_vertical`. Display scale does not multiply this
logical height; text scale participates in the effective font. This default is
for single-line default-font content. Custom taller, multiline or differently
styled adapter content must request a suitable explicit positive uniform height.
No model rows are scanned to obtain the default metric.

Label construction and `set_wrap_mode` retain the requested text-layout wrap
mode. `Word` remains the default. `None` disables soft wrapping while
preserving explicit line breaks; it does not add ellipsis, remove line breaks
or guarantee single-line content. Ordinary and Prepared Label paths consume
the same retained wrap request. Changing it invalidates the prior measured
presentation; assigning the same request is a no-op. The Demo's single-line
List adapter requests `None` rather than a fixed row height. Explicit
multiline or taller adapter content still requires the suitable positive
uniform height described above.

`List_View` clips child ink to the intersection of its allocated row and
viewport. This containment does not change row geometry, selection, hit
testing or focus policy, and does not make clipped content fully readable.
It does not authorize the List to rewrite an adapter's Label wrap request.

`get_item_height` returns the current resolved request, which may still await
arrangement. It raises `Program_Error` while automatic metrics are unavailable,
including a detached List; it does not invent a provisional height or return a
stale font generation. Positive `set_item_height` selects explicit mode; zero
restores automatic mode, even when the eventual numeric height is unchanged.
`preferred_visible_rows > 0` requests that many resolved rows of viewport space,
including for an empty model. It is a preferred size subject to parent constraints,
not a fixed minimum or maximum. Zero preserves the existing viewport preference.
Clients wanting N rows should pass this intent at creation instead of calling
`get_item_height` before attachment and permanently fixing N times that result.

Each arrange uses one captured resolved height for pooled row geometry, hit
testing and Scroll line step; callback requests remain pending for another pass.
Height changes preserve logical selection and retire stale pointer input without
rebuilding the pool. While new metrics are pending, row presentation/input is
unavailable and the prior Scroll geometry/offset is retained until a complete
new arrangement. Checked height/count and preferred-row products reject overflow.
Following an arrange failure, section 6.2's partial-state rules apply: row
drawing and interaction remain unavailable until a complete pass succeeds,
while programmatic selection remains admissible with visibility deferred.
Cleanup and dismissal remain available. Selection visibility uses the applicable
arranged viewport; an oversized selected row aligns idempotently to its leading
edge, while subsequent wheel scrolling can expose its remainder. A zero-height
viewport preserves pending visibility.

`Combo_Box` popup width is the maximum of its anchor width and widest natural
item text plus actual content insets, capped by the hosting client width.
Natural measurement preserves explicit line breaks without soft wrapping;
row height is then measured with Word wrapping at the resolved label width.
Anchor/client widths remain preparation inputs rather than being replaced by
the resulting popup width. Position and available vertical room only affect
placement when measurement dependencies are unchanged. A zero-width client
does not admit preparation work; a later positive-width layout supplies the
next demand without polling. Zero allocated area exposes no row targets.

`Combo_Box` popup rows retain Word-wrapped item content. Their uniform height
is the maximum measured item height at the actual available label width plus
Theme vertical clearance, with a 32-unit minimum. The 200-unit popup viewport
cap does not cap row content height. Each item retains its natural content measurement; the popup-local maximum
drives uniform List_View allocation and scrolling. A selected-item proxy is
insufficient. Changed content, width or effective typography/metrics
invalidate that result. During preparation or terminal preparation failure,
rows are unavailable to drawing and activation and the owned status shell
remains dismissible. Ready row presentation follows successful arrangement.
Preparation ownership follows the internal presentation boundary in
`package-boundaries.md`; this does not change the existing visible Label
shaping contract or impose a maximum accepted item length.

### 8.7 Non-scrolling Frame

`Guiyom.Widget.Frame` is a nonfocusable single-child decoration container.
The ordinary `Widget.add_child/remove_child` operations own attachment,
detachment and lifetime; attaching a different child to an occupied Frame is
rejected before changing the old relationship. Frame has no separate content
replacement protocol. By default, empty and hidden-child Frames measure their
border only.

The Window Theme's `Palette.border` and `Metrics.control_border_width` supply
the default border. The local declared-surface policy in
[Theme](theme-model.md#38-widget-border-intent) may override those values, hide
paint while preserving inset, or remove only the border contribution. Default
measurement subtracts the total border from finite constraints,
preserves unbounded maxima, and adds the border once to the child result using
the common saturating aggregate rules. Arrangement consumes up to the border
width at each edge and produces a nonnegative inner rectangle. If an axis is
exhausted, the leading edge consumes first and the trailing edge uses the
remainder. A zero border contributes no inset or drawing. There is no additional
implicit padding.

The immutable constructor option `full_bounds_child => True` explicitly removes
this layout reservation without changing border paint intent. The child receives
the full local Frame rectangle, and measurement forwards the child result
without a border contribution; empty or hidden-child measurement is zero.
Default construction retains the inset behavior. Legacy and Prepared paths use
the same resolved layout parameters. There is no runtime setter or inferred
child/ancestor policy.

Decoration records one resolved `Inset_Round_Rect` rendering command with a
transparent fill. All four corners use the Window Theme's
`Metrics.control_corner_radius`, clamped to half the shorter outer extent (rounded down),
matching Button's logical corner-radius rule without its relief geometry.
Radius zero produces square corners. Radius does not alter border-derived
measurement, child allocation or padding; display scaling occurs only in the
renderer. The positive outer extent, radius, border width and checked endpoints
are validated before rendering. Zero width paints nothing; an exhausted inner
axis paints the outer rounded shape once. A nonempty interior uses the existing
single inside-border coverage operation, avoiding translucent overlap at joins.
The renderer contracts and normalizes inner radii and restores paint state.
No binding helper, native owner or DCTR control operation is introduced.
Default Frames record the decoration before children. Full-bounds Frames
record it afterward so the Frame can own an explicitly shared outer contour.
Decoration values are captured before child drawing; this changes paint order,
not child ownership, clipping or input.
Frame adds no viewport clip. Child paint overflow remains subject to existing
ancestor clips and never becomes additional hit-test area. Scrolling,
virtualization, selection and input remain with the child composition; Frame
owns no scroll state or native resource. Ordinary LCBS, immutable rendering and
Widget lifecycle contracts apply without an additional cache or boundary.

## 9. Invalidation

Layout-affecting state changes are classified as:

- `Paint_Only`;
- `Arrange_Changed`; or
- `Measure_Changed`.

An implementation may initially map both layout classes to one whole-Window
layout pass.  A more selective invalidation system requires measured need and is
not part of this contract.

Content, visibility, intrinsic image dimensions, container orientation, gap,
padding, child options, Grid topology or track definitions, Typography, and
Theme Metrics ordinarily affect measurement.
Color-only state ordinarily affects paint.  A property with cached internal
Geometry may require arrangement without measurement.

A setter validates and compares under the exact Widget boundary, commits only a
real change, releases the boundary, and then schedules the required work.  An
equal value schedules nothing.  Dirty-state coalescing shall not downgrade
pending measurement work to paint only.

A Geometry commit may update snapshot or paint state but shall not recursively
invalidate measurement.

## 10. DCTR, LCBS, EBRA, Renderer, and Display separation

Layout is synchronous GUI logical state under LCBS.  Gap, padding, child options,
track metadata, `Size_Policy`, measured state, and Geometry are validated and
committed under the exact effective Widget boundary.  A layout setter releases
that boundary before scheduling invalidation and does not call a native backend
or wait for foreign work while holding layout authority.

Layout mutation is not a DCTR Display control command.  It creates no
layout-specific command queue, saturation recovery, snapshot retry, or Display
reconciliation owner.  A separate native Window-control operation may use the
existing DCTR transport according to its own contract, but it does not become
Widget layout state.

EBRA does not require layout mutation to be marshaled to one main loop.  When
resulting work crosses Session, Renderer, or Display execution boundaries, the
existing bounded handoffs carry committed immutable values or explicit control
commands.  Live container options, mutable child graphs, and LCBS locks do not
cross those boundaries.

Constraints, policy, measurement results, container options, Geometry, and the
live Widget tree remain in the Session and Widget domain.

Renderer and Display shall not:

- run measurement or arrangement;
- read live `Size_Policy`;
- traverse the live Widget tree;
- derive Geometry from independent live field reads; or
- mutate Widget Geometry as a rendering or native-command side effect.

The Widget side publishes immutable rendering state containing the resolved
Geometry, clipping, visibility, text resources, and drawing values required by
Renderer execution.

Native Display operations consume Window control commands and recovery
snapshots.  Display does not become an owner of logical Widget layout state.

## 11. Native Window size boundary

`Size_Policy` controls logical Widget measurement only.  It never emits a native
Window resize command.

A top-level Window has separate logical root Geometry and native client-size
control.  Native observations supply the authoritative logical client extent and
exact render-target extent; layout does not reconstruct one from the other.

Requested size, limits, resizability, revision ordering, backend observation,
and recovery are owned by `window-size-control.md`.

## 12. Arithmetic and resource bounds

Layout arithmetic shall not rely on signed overflow, modular wrap,
platform-dependent floating-point rounding, or a finite sentinel for infinity.
Checked, widened, decomposed, or explicitly saturating operations are required
for at least:

- sums of child extents;
- child-count and gap products;
- position and extent combinations;
- scale conversion;
- cumulative grow totals and proportional allocation;
- Grid and Box distribution;
- padding and border aggregation; and
- external integer conversion.

When a valid measurement aggregate exceeds the largest representable extent, it
saturates deterministically to the maximum extent.  Saturation does not repair
invalid input or invalid ordering.

Position arithmetic is checked or widened.  A required Geometry operation that
cannot represent its result is rejected or clipped by an explicitly documented
boundary operation; it never wraps.  Hit testing uses safe range comparison
rather than unchecked `origin + extent`.

Unbounded constraints do not remove limits on vectors, snapshots, batches,
backend resources, diagnostics, or per-opportunity work.

## 13. Determinism

Given the same stable Widget tree, child order, visibility, intrinsic content,
constraints, policy, scale, and container options, measurement and arrangement
produce the same results.

Determinism requires stable iteration order, a defined integer remainder rule,
no dependence on task scheduling after the logical state is captured, no live
state read after ownership crosses to Renderer or Display, and no
platform-dependent overflow behavior.

## 14. Failure rules

Internal contract violations follow `failure-model.md`.  They include invalid
constraint or policy ordering, negative dimensions, invalid intrinsic results,
child options applied to a null or non-child Widget, release of a different
boundary from the acquired one, Geometry publication outside arrange, live-only
operations on a non-live Widget, and silent arithmetic range loss.

A finite maximum of zero, an explicitly unbounded maximum, an equal setter value,
and parent-forced clipping or expansion are not errors.

Operation failure shall not publish partial multi-field state.  Cleanup and
lifetime release continue according to their owning contracts without replacing
the original failure.

## 15. Validation requirements

Deterministic tests cover at least:

- finite zero, explicit unbounded limits, and invalid ordering;
- checked rejection of negative or out-of-range dimensions;
- intrinsic-result and measure-composition boundaries;
- equal-value setter no-ops and invalidation classification;
- one Geometry commit per successful arrange and no receiving-Widget commit on
  failure;
- coherent concurrent Geometry observation;
- visibility and container-specific hidden measurement;
- child-option attach, detach, move, destruction, and concurrent mutation;
- padding and gap measurement, hidden-child participation, and equal-setter no-ops;
- Grid intrinsic measurement independent of committed Geometry and deterministic
  track/span allocation;
- extreme extents, child and track counts, gap, padding, and grow totals;
- exact conservation and stable remainder assignment;
- aggregate saturation and safe edge hit testing; and
- the absence of Widget traversal or native resize commands from Renderer,
  Display, and `Size_Policy` paths.

Public API changes also update Ada exports, C headers, C bindings, ABI tests,
demos, and documentation together.

## 16. Related contracts

- `architecture-principles.md` owns minimality, bounded-resource, platform,
  global-state, safety, and maintainability rules.
- `../widget-lifecycle.md` owns logical destruction and physical reclamation.
- `../protocol/boundary-target-lifetime.md` owns effective-boundary storage pins.
- `../protocol/transition-protocol.md` owns guarded publication and immutable
  cross-boundary handoff.
- `theme-model.md` owns Theme mutation, lazy Theme observation, and Theme-driven
  invalidation.
- `window-size-control.md` owns native client-size requests and observations.
- `hidpi-model.md` owns coordinate-space conversion and output metrics.
- `failure-model.md` owns common failure classification and cleanup rules.

Item hover, press and selection surfaces are paint-only insets. Their common
[Theme contract](theme-model.md#item-surfaces) does not change row allocation,
full-row hit testing, content measurement or virtualized Scroll geometry.

## One-shot About initial measurement

About retains logical width 420 and derives initial height from its actual
visible composition: optional rows and their gaps, wrapping, Theme metrics,
captured text factor, logo and actions. Hidden License-page content does not
contribute; the hidden Back action remains in the existing stable action
measurement envelope. The ordinary body is not a Scroll_Area, and no maximum
height argument, mandatory caller bound or screen-fitting policy is introduced.
Very long content and small-screen UX remain a separate policy question; checked
representability and resource/lifetime failures remain enforced.

This construction-only transaction captures at most eight actual text/control
leaves. Label/Button/Hyperlink candidates and existing scalar Box planning compute
preferred values without re-entering legacy root.measure. The Website subtype is
admitted only by its exact expected tag for inherited Hyperlink measurement;
generic rendered-root exact-tag admission is unchanged. About remains a Column
composition, not a Form rewrite.

Measurement-only resource adoption installs the existing Layout/paragraph owners
and scalar measurements without publishing Geometry or marking prepared render
caches valid. All captured candidates and the root input revision are checked
before any adoption. Provider Layout creation, text shaping and owned provider/resource settlement
occur off LCBS; bounded candidate records and slots are installed during capture. This does not migrate pre-existing attachment/factory-binding callbacks
or subsequent legacy About layout; those retain their documented exclusions.

Paired actions share one gap-aware width cap, (available width - 12) / 2,
bounded below by zero, for both measurement and arrangement. This intentionally
corrects the former full-row measurement / half-row allocation mismatch and
preserves the action gap; it is not merely a behavior-neutral extraction.


## One-shot flat Menu initial measurement

The standalone flat Menu factory reuses the initial-construction typography
transaction with a separate, bounded admission shape: one Menu root, its Column,
and up to 4096 ordered Action/Separator rows. Each Action row contains its actual
Label. Structural row-order validation is linear rather than comparing every
candidate pair. The common Window owns all prepared Label resources; one temporary
heap plan contains only scalar values and borrowed identities.

Menu_Item and Box planning compose the actual row/column/root minimum and
preferred extents under the captured initial typography and original
layout/theme/scale identities. Complete natural content must remain representable. Reject requires it to fit
the caller's finite logical maximum; explicit Scroll instead requires the full-row
viewport/chrome minimum to fit. Unrepresentable content rejects before native
Create rather than being hidden by viewport clamping. Successful
construction publishes one initial size and retains existing strict-fit
invalidation. It does not add arrangement-driven native resizing, usable-area
auto-sizing, cascade reservation, or a second layout owner. The public boundary
and failure semantics are owned by
[Standalone Menu Window](package-boundaries.md#standalone-menu-window).

## Flat scrolling content reuse

Only the built-in flat Scroll menu content specializes the existing Column.
One actual-row-count scalar witness array is bounded by 4096 entries; it owns no
Widget, Action, model or provider. Current owned membership precedes identity
and field inspection. Column/row/Label measurement inputs, results, arranged
local geometry, root boundary generation, theme and scales qualify reuse.
A failed pass never publishes validity. Unchanged-size offset projection still
commits the Column origin but need not recursively rearrange unchanged rows.
Qualification is a bounded O(rows) read-only scan, not whole-tree mutation.
Visible row emission uses retained index/identity snapshots with O(1) slot
revalidation. Scroll-only row paint is explicitly clipped to the full natural
row allocation including padding, then intersected with the viewport; generic
Label/Reject paint semantics are not changed.

The same composition configures an internal one-time Viewport projection policy
after exact content adoption, before connection to a Window. The policy stores no
child pointer: current sole-child ownership and the shared LCBS qualify each use.
Any later content topology change permanently retires that policy; the Menu's
ordinary content admission and Viewport drawing reject the broken composition.
Unconfigured Viewports retain their ordinary child translation.

In this mode Viewport preserves its clip and the child's normal retained draw
lifecycle, but omits the separate content-origin Translate. Scroll content adds
each visible row origin to its captured content offset using checked integer
Coord arithmetic before emitting the row Translate. Thus large cumulative row
origins and opposite scrolling offsets cancel before a renderer converts them
to a floating-point coordinate. Culling, hit geometry, row containment and
resource freshness remain unchanged. This fixes cumulative-origin cancellation,
not arbitrary paragraph-local glyph precision or unbounded row paint extents;
those require separate provider/render admission evidence.

Label raw input revisions remain authoritative for paragraph/resource freshness.
The internal owned-foreground projection additionally records the base and last
raw revisions of a contiguous, successfully committed color-only suffix. Its
measurement witness returns that base only while the current raw revision still
equals the recorded last value. Any other mutation breaks continuity; a later
color projection starts after that mutation. Raw `Last` is always ineligible,
before normalization. These are two observations of the existing revision, not
a new counter or history. Live/resource ownership is checked before observation.
The menu still checks all other geometry/identity/style witnesses; this proof
never permits reuse of stale drawing resources. Shared Menu_Item color resolution
also prepares the owned Label foreground before ordinary measurement, avoiding
first-exposure mutation after a completed content plan.

## Compact hierarchical scrolling pane

Status: implemented. Native applicability follows the
[qualified popup profiles](window-size-control.md#supported-popup-profiles).

A measured Scroll menu whose immutable model contains a Submenu uses one current
pane in the fixed client extent. The existing explicit cascade and flat Scroll
paths retain their policies. Admission checks the model's full depth before
native Create: the root plus at most fifteen child levels, including empty
submenu levels. Child snapshots and their Widget/typography construction are
lazy; admission does not eagerly shape every branch.

The existing popup chain retains ancestor panes for return. Only the current tip
contributes commands to a newly built batch; submission admission revalidates the
original publication tuple after cleanup. This is coherent admission, not
instantaneous cancellation: Render_Job carries a configuration revision, not a
popup stamp, so an already-admitted old-tip frame may transiently present after a
concurrent API change. The existing serialized visual successor and preserved
repaint demand replace it, without a new rendering framework. When the compact
final-admission check finds the Window hidden, it clears only pending/rearm state
under the current LCBS, retaining
layout and geometry so Show can schedule its successor. A visible final-stale
batch is discarded before direct rearm through the existing targeted-work owner;
no trailing clear may erase that successor, and no new queue is introduced.
This ordering does not claim instantaneous revocation of an admitted frame.
Ancestors receive
no pointer, keyboard, text or repeat input; strict stale-input/effect gates remain.
Switching panes retires the old pane's held input. Back is fixed chrome outside the immutable Menu
snapshot, using the existing nonfocusable Menu_Item shell and its `<` Label.
The root's disabled Back reserves the same floor. Back's visibility, enabled
state in a child pane, nonfocusability and hit-test policy are private composition
invariants. Generic mutation violates the contract on qualified access; no new
mutation watcher or automatic Hide for a paint-only setter is introduced. An
actual zero Back measurement is expected unfit through the existing owner.
The closed composition rejects unrelated generic overlays before ownership
transfer, disables tooltips before construction and admits only exact built-in
compact_child panes. Content may expose part of an oversized natural row; scrolling and the existing four viewport-page commands
keep its remainder reachable without changing selection.

The finite client budget must fit root chrome, both possible scrollbar strips,
Back's full preferred width/height, and a positive control/bar-sized viewport
floor before publishing a pane. Back and every row use current provider evidence,
typography/scale qualification and the fixed numeric paint-depth contract below.
Whole natural content must remain representable; clamping cannot conceal
arithmetic or provider-admission failure.

A compact visibility/control commit prepares current-tip input retirement under
the exact Window root boundary and Registry Z before publishing the new intent.
The existing Compact_Input_Retirement carries the local receipts; an anonymous,
synchronous, nonstored preparation parameter passes through the private
Session/Bridge/Registry path, defaulting to null for ordinary Windows. It admits
no application callback or native work under those locks. The committed native
command is enqueued before once-only off-lock settlement can invoke callbacks.
The popup chain and logical Focus are preserved while current-tip keyboard,
pointer and hover claims retire. A partial preparation failure publishes no new
visibility intent, but already-retired claims remain retired and their receipts
still settle; bounded secondary diagnostics do not replace the initiating failure.

Back pointer activation claims the exact press publication. Return restores and
reveals the original opening row through the existing Focus and Scroll owners.
For an empty or all-disabled compact child, convergence deliberately clears
suppressed-ancestor Focus. Its existing Overlay_Entry records an optional
observation of the existing Focus generation, initially NO_GENERATION, only at
that exact owned clear before callbacks. This is neither a counter nor another
Focus owner. Back or qualified suffix return may restore the eligible opening
row only while the original chain/publication and exact current (null, recorded
generation) observation still match. Newer Focus-to-null ABA and foreign Focus
are preserved; observing null later does not manufacture return authority.
Successful child publication returns handled True even while Focus/layout remains
pending or a callback supersedes that publication. False denotes precommit refusal,
not rollback after publication; a postcommit failure remains an exception.
A failure before child publication preserves the parent. A later unfit child
retires only its qualified suffix, then revalidates the retained parent before
returning to it; stale results cannot close a newer chain. Cleanup uncertainty
follows the existing failure/quarantine contract, not ordinary unsupported
geometry. No additional Action/model entry, public navigation enum, selection
owner, event loop or native provider path is introduced.

### Compact hierarchy cost and finite-duration scope

Pane construction is lazy, not virtualized: current content shaping and Widget
construction remain synchronous. The measured 4,096-row Release fixture takes
approximately 0.93 s for Enter and 0.50 s for Back; these are explicit latency
limitations, not interactive-performance guarantees.

The private `--menu-hierarchy-duration-probe` reuses the canonical eight-cycle
helper on one Session for 300 active seconds, with a 100,000-cycle fail-closed
ceiling. Its 32-row child repeatedly enters, hides/shows, returns and reenters
before destruction. Every cycle requires the exact original resource/backlog
baseline within two seconds using ordinary Session opportunities. Synchronous
Window.destroy admission and subsequent deferred retirement are measured
separately. External qualification bounds RSS to 1 GiB and growth to 128 MiB after
a 30-second warm baseline. This finite workload establishes neither unbounded
stability nor large-model interactive latency; existing larger-model cost and
flat host-content campaigns have distinct scopes.

## Fixed scrolling-menu numeric admission

The built-in measured Scroll menu opts its owned Labels into an internal numeric
evidence requirement before Window publication. Ordinary Labels and Layouts
remain unrequested by default: they perform no native numeric inspection and
retain their existing cache/failure semantics. This is a bounded composition
policy, not a generic Renderer capability or a guarantee for arbitrary Widget
trees, text providers, shaping algorithms or oversized paragraphs.

The existing Layout owns the request bit and one conservative absolute native
operand radius; `-1` means unavailable. Changing demand invalidates the existing
dirty/completion authority. Every computation clears prior evidence, and only
successful requested completion publishes a new radius. The same Layout moves
through Label.Prepared publication into the Label; there is no duplicate evidence
owner, generation or provider registry. Prepared construction carries copied
evidence and actual paragraph extents into initial assembly. Runtime observation
copies only the current owned Layout's scalars under the exact LCBS; it never
computes, allocates or calls a provider. Failed synchronization closes an opted-in
Label's theme-cache validity before fallible work. Ordinary Label failure still
retains the previous cache revision until materialization succeeds.

The Skia-specific collector inspects the completed paragraph's current stored
paint operands, glyph positions/bounds, font parameters and supported paint
operations. It includes translation magnitudes without cancellation, and the
provider includes its original integer font size and actually used finite Word
width before conversion. Unsupported operations or absent provider evidence yield
unavailable, not fabricated zero geometry. Known-empty text still carries its
declared font and strut extent. The collector bounds at most two active native
Painter translate calls, counting zero and cancelling calls too; save/restore
restores the count, while exceeding the limit leaves unavailability sticky.
This inspects already-shaped native data: it does **not** bound accumulated
shaping error, recover lost glyph-position precision or certify glyph correctness.

The numerical guarantees below require the supported binary32 arithmetic
environment: default round-to-nearest/ties-to-even, gradual underflow (no
flush-to-zero or denormals-are-zero), and no incompatible fast-math
reassociation or external FP-mode mutation on threads performing the relevant
layout/conversion/rendering work. Binary32 representation checks do not enforce
that runtime environment. The Layout scalar observes paragraph geometry; it is
not an attestation of a later Renderer thread's floating-point mode. Existing
guards neither detect nor fail closed on external changes to those modes.
Callers/build configurations must preserve this precondition; outside it these
error bounds are not promised. Guiyom does not silently reset host FP state or
introduce a global floating-point-environment manager.

Two separate physical-pixel checks apply on each axis:

- **Native stored-operand lattice:** the larger binary32 spacing at the admitted
  radius, multiplied by an exact upward power-of-two bound on display scale, must
  be at most **1/8 pixel**. Zero uses subnormal spacing. This is a spacing
  criterion, not an additional claim about hidden shaping history.
- **Guiyom conversion/affine error:** with `u = 2^-24`, the fixed path admits at
  most 16 roundings per term and uses `gamma_16 < 17u`. If `S` is the sum of
  conservative absolute logical operand bounds and `2^k` bounds display scale,
  exact integer arithmetic requires `17*S < 2^(22-k)`, leaving error strictly
  below **1/4 pixel**. The sum covers actual row/Label allocation, alignment and
  centering, visible integer-rebased origins, ancestor placement and native
  operands, rather than the cumulative Column extent.

One immutable local prepared-limits value derives both thresholds once from the
captured display scale for a measurement pass. It is not a persistent cache or
new revision owner; an unprepared value rejects use. Row checks reuse those exact
limits and compute the integer factor 17 by four doublings plus the original sum.
The one-shot scale-taking helper delegates to the same calculation.

The fixed-path 16-rounding inventory is deliberately conservative:

| Operation charged to one term | Maximum roundings |
| --- | ---: |
| Display-scale numerator/denominator casts and division | 3 |
| Coord operand cast | 1 |
| Translation product | 1 |
| Nonzero outer translation accumulation: Area inset, rebased row, Label placement | 3 |
| Paragraph-origin addition | 1 |
| Final point multiply/add, including the drawTextBlob callback origin | 2 |
| At most two active native Painter translates, multiply/add each | 4 |
| Stroke-parameter addition | 1 |
| **Total** | **16** |

Strict Window Menu origin and Area's Viewport origin are exactly zero; no
unaccounted arbitrary ancestor transform is admitted. The integer row rebase
removes the large opposing content/row translations *before* binary32 conversion.
The inventory is tied to the built-in composition and must be re-audited when
its transforms or supported native paint operations change.

The strict inequality also reserves room for at most 256 subnormal
contributions. Their bound is `2^-141 * max(1, 2^k)`; the exact integer test
leaves a gap of at least `2^(k-24)`. For negative `k`, the supported positive
Int64 scale range makes that gap at least `2^-87`; for nonnegative `k` both
terms scale together and `2^-24 > 2^-141`. Thus the underflow allowance cannot
cross the 1/4-pixel limit. This allowance is separate from the native lattice
check. Neither check relies on a rounded Long_Float calculation or on
`Float(Coord'Last)`, which rounds upward to the invalid integer endpoint.

Admission uses the **actual assembled initial pane extent**, not placeholder
candidate allocation or an unnecessarily large caller maximum. Row and chrome
checks are independent; chrome must pass even without visible text rows.
The same current measurement/allocation/typography/scale qualifications apply
before strict readiness on later reflow. The bounds include the current fixed
client allocation and Column size-policy/grow surplus, including a larger row
allocation; they do not impose a cumulative list-span cap. Finite demanded native
extents at or above `2^63` are rejected before Coord conversion. Invalid native
extent NaN/infinity remains a conversion error, whereas nonfinite stored-paint
operands make collector evidence unavailable. Invariant violations,
allocation/native failures and ambiguous cleanup remain actual errors.

Initial expected rejection becomes `Unsupported_Fixed_Size` only after owned
candidate settlement succeeds, before native Create. Later rejection follows the
existing qualified strict-unfit hide/retirement path; it does not publish synthetic
maximum extents, a partial pane or a stale successful fit. Cleanup uncertainty
must not escape as ordinary unsupported geometry. The compact hierarchy above applies this same admission to its rows and fixed
Back chrome.

Source owners for this fixed contract are
[Numeric_Admission](../../src/guiyom/widget/layouts/guiyom-widget-layout-numeric_admission.adb)
(exact lattice/error tests),
[Menu_View](../../src/guiyom/widget/menus/guiyom-widget-menu_view.adb)
(`numeric_row_supported`, `numeric_chrome_supported` and strict integration),
[Label](../../src/guiyom/widget/guiyom-widget-label.adb)
(`on_draw` paragraph origin and synchronization),
[Renderer.Skia](../../src/guiyom/renderer/guiyom-renderer-skia.adb)
(`set_scale`, `translate`, `draw_paragraph` and stroke lowering), and the
[Skia paragraph collector](../../src/typography/guiyom-text_layout-skia-native.cpp)
(`OperandPainter` active translation/paint admission).
[Build/test procedures](../build-system.md) describe the separate synthetic-peer,
installed SDK and native qualification paths. Their receipts establish only the
executed workload and [declared support scope](window-size-control.md#supported-popup-profiles);
one finite campaign does not broaden another's guarantees.
