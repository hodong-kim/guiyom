# Tab View Roadmap

## Current Checkpoint

- Status: TV-A Contract And Ownership Core, TV-B Layout And Theme Presentation,
  TV-C Interaction And Focus, and the initial TV-D Demo And Acceptance spiral are
  complete on 2026-09-07. The operator confirms the native Tab View behaves as
  intended. UI/presentation still has multiple areas worth revisiting, but that work
  is explicitly deferred to a later visual-quality spiral rather than blocking the
  initial functional development. This is not a claim that the current Tab_View UI
  presentation is finally polished or visually accepted.
- TV-A keeps page/title metadata and child order as one LCBS-owned invariant.
  `add_page` accepts only an unattached live Widget; moving a page is explicit
  `detach_page` -> `add_page`. Generic live add/remove/reparent is rejected,
  selected-page detach follows the stable successor/predecessor rule, and semantic
  callbacks execute after invalidation outside LCBS. The shared Focus traversal prunes
  hidden subtrees in both directions.
- TV-B owns one top single-row header and selected-page-only layout/presentation.
  Header metadata may be O(N), but ordinary page measure/arrange/draw touches only the
  selected page and header drawing begins from a retained visible cursor.
  `Layout.Stack` remains unchanged because its stable-envelope policy deliberately
  measures hidden children. Each page entry owns its exact title Typography Layout
  factory/resource lifetime, including retry after shaping failure.
- TV-C makes the concrete Tab_View focusable and adds deterministic header hover,
  press/release cancellation, input-reset/mouse-leave cleanup, Left/Right/Home/End
  selection, selected-header focus indication, and one bounded horizontal header
  offset. Selection/title/add/detach/resize changes clamp or reveal the current tab;
  wheel input over the header moves only that offset. A retained first-visible cursor
  keeps steady draw/hit testing from rescanning every preceding offscreen header.
- Outgoing-page focus repair extends the existing Window Focus owner through private
  root-endpoint operations; it adds no Tab_View focus registry or global state. Focus
  moves to Tab_View only when the outgoing/detached subtree owns current focus, while
  unrelated programmatic focus is preserved. Deterministic coverage also exercises
  reentrant Focus_In -> selection and confirms coherent visibility/selection state.
- TV-D adds one real gallery consumer page with twelve initial tabs, two pages containing
  focusable Text_Field/Button content, selection status driven by
  `on_selection_changed`, Select First/Last actions, selected-title replacement, and
  explicit Dynamic Tail add/detach ownership. The gallery surface is deliberately a
  consumer, not a second Tab_View model or manager.
- Existing Theme roles remain sufficient. No Tab-specific Theme field, Visual_State,
  public semantic operation, C API symbol, manager, task, or mutable global state was
  added. At the TV-D checkpoint the public Ada SDK allowlist was exactly 67 specs
  including `guiyom-widget-tab_view.ads`; later public additions are owned by their
  own roadmap slices. The exact C manifest remains 57 symbols.
- Final automated validation: debug/release warning-as-error `rake test-build`,
  `rake demo-build`, `rake verify-ada-sdk-interface`, `rake verify-theme-boundaries`,
  static and shared C smoke, `rake verify-c-api-abi`, `rake ada-shared-smoke`, and
  `rake systray-test` pass. The restricted runner executes 91 suites / 517 cases with
  2,651/2,651 assertions passing plus only the known 21 XCB environment errors. Xvfb
  executes 91 suites / 629 cases with 3,332/3,333 assertions; its sole failure remains
  the pre-existing `Tests.Thread_Stress` native-size prerequisite. `Tests.Tab_View`
  passes in both runs, including 128-tab overflow, focus repair/reentry, cancellation,
  keyboard boundaries, title/add/detach/resize reveal, and inactive-page work bounds.
- Native acceptance record: on 2026-09-07 the operator reports that Tab_View works as
  intended and chooses to defer the remaining UI-quality review. The initial Tab_View
  development roadmap therefore closes on functional/native interaction evidence while
  preserving UI/presentation refinement as an explicit future follow-up.
- Exact next point: return to DGA-04 `Framework` native review. Theme Review remains
  deferred without acceptance, and Tab_View UI refinement should reopen only from
  concrete visual observations rather than speculative redesign.

## Goal And Scope

`Tab_View` owns an ordered set of page Widgets and presents exactly one selected
page whenever the set is non-empty.

The first slice provides:

- text-labeled tabs in one horizontal row at the top;
- add, detach, select, and rename page operations;
- pointer and keyboard selection;
- selected-tab auto-reveal under horizontal overflow;
- inactive pages that remain owned but do not render, receive pointer input, or
  participate in ordinary focus traversal; and
- backend-neutral logical layout with existing Theme/Typography contracts.

It is not a document model, MDI/window manager, detachable-tab system, or
application navigation framework.

## TV-01. Public State And Ownership

Target public surface:

```ada
type Object is new Guiyom.Widget.Object with private;
type Tab_View_Access is access all Object'class;

function create return Tab_View_Access;

procedure add_page
  (self  : in out Object;
   title : String;
   page  : not null Guiyom.Widget.Widget_Access);

function detach_page
  (self  : in out Object;
   index : Positive) return Guiyom.Widget.Widget_Access;

function get_page_count (self : in out Object) return Natural;
function get_selected_index (self : in out Object) return Natural;

procedure set_selected_index
  (self  : in out Object;
   index : Positive);

procedure set_page_title
  (self  : in out Object;
   index : Positive;
   title : String);

function get_page_title
  (self  : in out Object;
   index : Positive) return String;

type Selection_Changed_Handler is access procedure
  (sender : access Object'class; user_data : System.Address);

procedure set_selection_changed_handler
  (self : in out Object;
   handler : Selection_Changed_Handler;
   user_data : System.Address := System.Null_Address);

procedure on_selection_changed (self : in out Object);
```

The exact signatures are reviewed once more before implementation; because the
project is unreleased, a better pre-publication spelling replaces this draft
rather than gaining a compatibility wrapper.

Selection invariant:

```text
page_count = 0  <=>  selected_index = 0
page_count > 0  =>   1 <= selected_index <= page_count
```

Rules:

- the first added page becomes selected;
- later additions preserve selection;
- selecting the current page is a strict no-op;
- invalid indices fail before state mutation;
- detaching a page before the selected page shifts only the ordinal;
- detaching the selected page chooses its successor, otherwise the preceding
  final page;
- detaching the final page sets selection to zero; and
- a semantic selected-page change calls `on_selection_changed` exactly once,
  after publication/invalidation and outside the Widget boundary.

An empty title is rejected in the initial text-only contract. Icon-only tabs are
future work.

### Selection notification extension

A concrete Tab_View may register one borrowed callback/context pair while Alive.
Registration, replacement and clearing neither change selection nor invalidate
layout or emit a notification. A null handler clears the registration. The
callback and context remain application-owned and must outlive every in-flight
invocation. Clearing or replacing the pair prevents later snapshots from using
the old pair; it neither drains nor cancels an invocation already captured.

A semantic selection change retains the existing single virtual
`on_selection_changed` dispatch after publication/invalidation. Its default
implementation checks Alive and copies the pair under the Widget boundary, then
invokes application code outside that boundary. Existing notification lifetime
protection retains the sender through the call. Reentry and logical destruction
remain permitted; callback failure propagates after the selection commit,
without rollback or notification retry. An override replaces this default
behavior and invokes registration only by explicitly chaining to the base hook;
there is no automatic second callback alongside the virtual dispatch.

The concrete Demo constructor uses this extension for its twelve-tab gallery's
selection status and existing actions, borrowing the App_Context address for the
application lifetime. This removes the need for a Demo-derived Tab_View without
adding Tab Prepared admission, a Window owner or a general notification manager.
Two per-Tab borrowed fields store the pair; no allocator or retained-heap cost is
inferred from their source representation. C2o qualification is recorded in the
[DD checkpoint](default-ui-density.md#current-checkpoint), separately from the
historical TV-A–TV-D results and visual acceptance below.

### Structural attachment

A Tab_View page requires title metadata, so generic `Widget.add_child` cannot
construct a valid page. Like Grid's specialized `add_cell`, Tab_View rejects generic
attachment before reparenting and admits only currently unattached pages through
`add_page`. Moving a page is explicitly `detach_page` followed by `add_page`; automatic
reparenting is not part of the first public contract.

Page metadata is relationship state owned by Tab_View under the same effective
LCBS authority as the child relationship. Preparation that may allocate occurs
before ownership transfer where practical; failure must not leave attached
children without metadata or metadata without owned children.

`detach_page` removes one live page through the existing child-detach contract and
returns the detached Widget to the caller. Generic live reparent/detach is rejected;
lifecycle teardown still uses ordinary Widget finalization and clears matching metadata.

Lifecycle/reclamation otherwise follows `docs/widget-lifecycle.md`. Tab_View
adds no second page owner, registry, task, or mutable global state.

## TV-02. Layout And Presentation

### Shared private scalar equations

Legacy header synchronization, measurement and arrangement directly consume four
private pure helpers: header size, selected-page constraints, raw measurement
composition and selected-page allocation. They accept scalar inputs only and
perform no Widget, Provider, callback or resource operation. This extraction
changes no public API, stored field, page limit, owner or successful layout policy.
For malformed measured height, the helper rejects before either measured header
scalar is written; the former inline order could write width before rejecting
height. This narrow fail-before-scalar-update improvement is intentional, not a
claim that all header resource/cache work is transactional.

Header extents reject negative measured values, add saturating padding and
respect the minimum. The existing no-factory branch remains minimum-only and
does not apply that resource-backed padding equation. Selected-page constraints
loosen both original minima and
subtract the header from finite available height without making unbounded height
finite. Composition retains the selected header width and saturated header-plus-
page heights. Allocation rejects negative height, uses local origin, clamps
nonnegative header/remaining height and preserves the raw signed width; Widget
validation remains its existing owner.
Header measurement still considers all titles, while content work remains
selected-page-only. The twelve-tab gallery and thirteenth Dynamic Tail do not
inherit Stack's page cap. This is a Legacy arithmetic prerequisite, not Tab
Prepared ownership or admission. The [DD checkpoint](default-ui-density.md#current-checkpoint)
records its bounded tests and qualification separately.

Tab_View consists of one header strip above one page viewport. Tabs do not wrap.
Bottom/left/right positions and multiple header rows are deferred.

### Directed Prepared ownership

The bounded Window route admits an exact concrete Tab directly in a Column page
of an ordinary Stack. It is not a generic nested-Tab, Form, Grid, Flow or View
permission. Complete original-root metadata, parent, factory and lifecycle proof
precedes private traversal, including every hidden page and owned Button Label.
All real pages must be shallow Columns satisfying the existing content grammar;
exactly the selected page is locally visible. The existing 256-descendant root
budget includes every page; Tab does not inherit Stack's page-count limit.

Box's default-false `allow_direct_tab` is separate from the existing
`complete_root_qualified` Field authority. Ordinary Stack delegation supplies
both only under its complete-root proof. With Tab admission enabled, that Field
qualification applies to Tab's page Columns, not unrelated sibling Fields or
nested families. Default four-intermediate-ancestor Field scope remains intact.
Topology, capture and both mode caches check this scope before inactive skips.
The inner measurement-only Button Stack contract is unchanged.

The enclosing Box owns two directed obligations: a Tab header candidate and the
selected shallow Column candidate. Tab.Prepared has no Box dependency and owns
no hidden-page candidates. Its durable receiver hold and actual-count header
array preserve copied title/factory/resource obligations. Header work is invoked
outside LCBS and axis guards; all titles contribute to the header envelope,
while only the selected page contributes content measurement. The shared scalar
helpers preserve the original constraint envelope and final allocation rules.

Ordinary publication requires current root/owner/page identities, revisions,
factory/theme/scales and the captured header offset, so an intervening wheel
change cannot be overwritten merely because no layout revision changed. All
currentness acquisitions finish before guarded publication. The selected Box
and title-header owner publish within the same root transaction; header ownership
is exchanged fieldwise, not by copying a whole page entry. The captured mode is
fixed. Forced measurement beneath a hidden Stack page still measures all titles
and only selected content, but publishes scalar/cache state only: live header
resources, strip/cursor/input state and Geometry remain unchanged. A locally
inactive Tab is skipped only after the complete topology/scope proof.

Settlement drains the selected Box before the Tab owner. Each title resource has
one release attempt; uncertain cleanup preserves terminal ownership/quarantine,
while independent obligations are still attempted. Disposal requires certain
settlement, and enclosing Box/Window failure handling retains the required
runtime lifetime. No new Window owner slot, axis, mutable global owner or Provider
API is introduced. Two Box Child_Slot pointers and the genuine Tab candidate and
header array are real storage costs, not an unchanged-storage claim. The
[DD checkpoint](default-ui-density.md#current-checkpoint) separately records
runtime qualification and measured-versus-unmeasured cost evidence.

### Page measurement

`Guiyom.Widget.Layout.Stack` is the first reuse candidate to audit because it
already selects one visible child. Its current stable-envelope policy measures
all hidden children, however. Tab_View must not blindly inherit that O(N hidden
subtree) cost when many complex pages are attached.

Initial target: only the selected page participates in ordinary page measurement
and arrangement. A page switch is a semantic content change and may be
`Measure_Changed`; selected/hovered/pressed header styling itself never changes
measured geometry.

Inactive pages remain owned and preserve logical state, but do not participate
in active draw, hit testing, arrangement, or focus traversal. Whether this is
implemented directly or by the smallest reusable Stack policy is decided in
TV-A from measurement evidence; do not silently change Stack's existing
stable-envelope contract.

### Header geometry and overflow

- one stable header height;
- logical coordinates only;
- no requirement that parent width equal the sum of all tab widths;
- one clipped horizontal header strip;
- selected header automatically revealed when possible; and
- checked/bounded extent and offset arithmetic at narrow and extreme sizes.

The strip may retain O(1) cursor state such as first-visible index/offset to
avoid rescanning from tab zero on every frame. Do not add a general indexing
framework without measured need.

### Theme

Reuse existing semantic Theme values first:

- `control_bg` / `control_fg` for ordinary/hovered/pressed headers;
- `selection_bg` / `selection_fg` for selected presentation;
- `border` / `divider` for strip/page boundaries;
- `focus_ring` and existing focus metrics;
- existing control padding/spacing/border/radius metrics; and
- current Theme Typography through the bound Typography Layout Factory.

Selected/focused/overflow state does not extend `Theme.Visual_State`. Add a
Tab-specific Theme metric only if deterministic/native evidence proves the
existing semantic metrics insufficient.

## TV-03. Pointer, Keyboard, Focus, And Overflow

Tab_View itself owns tab-strip focus and interaction in the first slice; tab
headers are not separate public focusable Widgets.

Pointer contract:

- primary press on a header requests Window focus for Tab_View and records that
  header as pressed;
- release activates only the same admitted header;
- leave, input reset, destruction, or release outside cancels activation; and
- hover/pressed/selected/focus remain independent visual layers.

Keyboard contract while Tab_View owns focus:

- Left / Right: previous / next page without wrap;
- Home / End: first / last page;
- normal focus traversal continues into focusable descendants of the selected
  page; and
- keyboard selection reveals an offscreen selected header.

`Ctrl+Tab`, mnemonic shortcuts, and reorder/close shortcuts are deferred.

### Focus safety

Switching pages must never leave keyboard focus only inside an inactive page. If
the outgoing page contains the current Window focus target, selection moves
focus to Tab_View. If focus is elsewhere, programmatic selection does not steal
it.

TV-A must verify the shared focus traversal excludes non-visible Widgets and
hidden subtrees. If current traversal can enter hidden content, repair that
shared focus-owner defect rather than toggling every inactive descendant's own
`focusable` intent as a Tab_View workaround. Any missing relationship query is
added only as the smallest private helper on the existing focus/Window owner.

### Overflow input

The first slice keeps one horizontal offset. Required behavior:

- selection auto-reveals the selected tab;
- Left/Right/Home/End reach every tab;
- wheel input over the strip may move the header offset without scrolling page
  content; and
- resize/title/add/detach clamps the offset so no unreachable empty strip is
  exposed.

Visible overflow arrows, drag scrolling, touch panning, a Scroll_Bar, or an
overflow menu wait for native evidence.

## Performance And Safety Gates

For N pages, O(N) metadata is expected. Ordinary active work must not become
proportional to all hidden page subtrees.

Required properties:

- selecting one page does not measure/draw every inactive page;
- steady-state page layout/draw touches selected content only;
- header drawing/hit testing stops after the visible/intersecting range;
- selection/hover/pressed changes allocate no O(N) temporary structure;
- ordered insertion/detach may shift compact metadata in O(N), but no operation
  adds a hidden-subtree walk per entry and becomes structurally quadratic;
- title/Theme changes release Typography resources through their exact owner;
- header arithmetic cannot wrap at extreme title lengths/tab counts; and
- no background task, timer, polling loop, or animation is required.

## Validation And Demo Contract

Add `Tests.Tab_View`; add a `.Tester` child only for invariants that public
behavior cannot observe.

Deterministic coverage must include:

- empty/repeated lifecycle;
- first-page selection, no-op selection, invalid-index rollback;
- generic-add rejection and add/detach/reparent metadata coherence;
- selected-page successor/predecessor repair;
- reentrant/destroying `on_selection_changed` safety;
- selected-page-only measure/arrange/draw participation;
- header state rendering without measurement changes;
- pointer cancellation and input reset;
- Left/Right/Home/End boundaries;
- focus repair on outgoing focused page and no unrelated focus stealing;
- overflow reveal/clamp after resize/title/add/detach;
- Light/Dark Theme and non-unit/transitioned scale in logical coordinates;
- narrow/extreme geometry arithmetic;
- a large tab set proving hidden page work stays bounded; and
- repeated title/add/detach cycles without resource leaks.

The demo gains one bounded `Tab View` gallery scenario with several distinct
pages, focusable content, programmatic selection/title change, add/detach, and
enough tabs to force overflow at the supported minimum size.

Native acceptance covers Light/Dark visuals, pointer/keyboard behavior, focus
handoff, overflow, resize, and scale-2 geometry. This does not implicitly accept
the separately deferred global Theme Review.

Completion validation includes warning-as-error debug/release builds, focused
and full applicable regression, Xvfb/native integration, `rake demo-build`,
`rake verify-ada-sdk-interface`, external Ada shared-consumer smoke, Theme
boundary verification, and C ABI verification confirming that TV-01 adds no C
symbols.

The public Ada SDK allowlist should grow by exactly one package for
`Guiyom.Widget.Tab_View`. Any additional public package or SAL-support closure
change requires separate justification.

## Implementation Sequence When Activated

### TV-A. Contract And Ownership Core — complete

Implemented the small public state/ownership surface, specialized structural admission,
ordered page metadata, selection/title semantics, explicit detach ownership transfer,
attach rollback, reentrant callback coverage, repeated lifecycle coverage, and the shared
hidden-subtree focus-traversal repair described in Current Checkpoint. No Theme/header
presentation, Tab_View-specific focus registry, C API, task, manager, or extra public
package was added.

### TV-B. Layout And Theme Presentation — complete

Implemented the single-row top header, selected-page-only measure/arrange/draw,
logical header clipping, existing-role Theme drawing, and exact-owner per-title
Typography caches. Deterministic coverage proves inactive page subtrees remain
untouched, offscreen headers stop rendering at the viewport, cached layouts survive
retryable shaping failure without reallocation, factory replacement releases/rebuilds
exactly, Light/Dark selection roles are honored, and 2x scale leaves logical geometry
unchanged. Horizontal offset/reveal and interaction-state styling remain TV-C work.

### TV-C. Interaction And Focus — complete

Implemented focusable header ownership, pointer hover/press/release and cancellation,
Left/Right/Home/End selection, selected-header focus rendering, outgoing-page focus
repair through the existing Window Focus authority, selected-tab auto-reveal, and a
bounded wheel-driven horizontal header offset with retained visible cursor state.
Deterministic tests cover focus reentry, unrelated-focus preservation, 128-tab bounded
work, and reveal/clamp after title/add/detach/resize transitions.

### TV-D. Demo And Acceptance — initial spiral complete

The gallery now has one bounded `Tab View` page with twelve initial tabs, real
selection-callback status, focusable page content, First/Last selection, title
replacement, and explicit Dynamic Tail add/detach. Final automated build, regression,
SDK/ABI, C/static/shared, Ada shared-consumer, Theme-boundary, and systray gates pass as
recorded in Current Checkpoint.

Native acceptance shall verify at least:

- Light and Dark presentation at the ordinary supported window size;
- normal, hovered, pressed, selected, and keyboard-focus layers remain distinct;
- pointer selection and press-cancel behavior feel correct;
- after the strip owns focus, Left/Right/Home/End move selection without wrap;
- `Select First` / `Select Last` update both content and status coherently;
- selecting an offscreen tab reveals it, and wheel input over the strip moves header
  overflow without moving page content;
- Text_Field/Button focus inside the first two pages works, and switching away from a
  focused page visibly returns focus to Tab_View rather than leaving hidden focus;
- `Rename Selected` can lengthen/shorten the selected header without losing reveal;
- `Add / Detach Tail` may be repeated, including detaching a selected tail, without
  duplicate content, stale focus, or selection/status drift;
- narrowing to the supported logical 800x600 size preserves one clipped header row,
  while widening clamps away stale empty overflow;
- when convenient, scale-2 review preserves the same logical geometry; and
- normal application shutdown leaves no visible or retained Tab_View artifact.

A concrete native defect reopens only the smallest affected TV slice. On 2026-09-07
the operator confirmed that the Tab_View behaves as intended and elected to defer
remaining UI/presentation refinement. TV-D and the initial Tab_View development roadmap
therefore close here without treating the current visual presentation as finally
accepted. Future UI work should start from concrete visual observations.

## Deferred Until Concrete Demand

- public `Tab` or standalone `Tab_Bar` Widgets;
- bottom/left/right or multi-row tabs;
- draggable reorder or detachable tabs;
- close buttons, pinning, dirty markers, badges, icons, or progress;
- per-tab disabled state before a coherent common disabled-control contract;
- per-page last-focus restoration;
- lazy page factories/providers;
- tab model/MVC/manager/registry/plugin abstractions;
- animated transitions or swipe gestures;
- visible overflow arrows/dropdown menus;
- mnemonic or `Ctrl+Tab` shortcut policy;
- C API exposure; and
- a dedicated accessibility/provider subsystem.
