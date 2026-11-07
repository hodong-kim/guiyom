# Scroll Bar Redesign Roadmap

## Current Checkpoint

- **2026-10-17 explicit subscription settlement — FreeBSD and native
  Linux Wayland/XWayland/macOS Debug/Release GREEN.** Scroll_Bar detaches and
  settles only its own borrowed Context subscription; it does not close the
  Context's other observers. Existing Widget resource readiness preserves its
  physical lease field through pending notification/hold settlement. Empty
  partial-construction leases are valid detach no-ops. The shared Scroll/Session
  repair records exact consumption and preserves accepted GC transfers plus
  unvisited batch obligations across errors. All six native and both FreeBSD
  final lanes pass the full suites, consumer gates and repeat-cadence stress.
  Counts, dependency qualifications and receipts are recorded in the
  [Scroll Area checkpoint](scroll-area.md#current-checkpoint). Physical visual
  acceptance and the broader prepared-layout migration remain separate work.

- **2026-10-13 high-level Scroll_Area development moved to a distinct owner.**
  The low-level Scroll_Bar and Scroll_Viewport semantics remain intact.
  [Scroll Area](scroll-area.md#current-checkpoint) now owns new composite
  construction, automatic visibility and corresponding API/native gates.
  The 2026-10-12 rename checkpoint below describes what that older rename
  did not authorize; it is not a prohibition on the newly approved feature.

- **2026-10-12 Scroll_Viewport name correction — FreeBSD automated
  validation complete; platform-native follow-up not run.**
  The maintainer approved renaming the low-level clipped, scroll-offset-aware
  Widget formerly called `Guiyom.Widget.Scroll_View` to
  `Guiyom.Widget.Scroll_Viewport`, including its
  `Scroll_Viewport_Access` type and Ada spec/body filenames. The existing
  `Scrollable`/`Constrained` axis policy, dual `Scroll.Context` ownership,
  measure/arrange/clipping, wheel input, independent `Scroll_Bar` binding,
  and DCTR/LCBS/EBRA boundaries are unchanged. No wrapper, alias,
  high-level Scroll_Area, or new owner was added.

  All tracked application consumers, tests, the exact
  `guiyom.gpr` Ada SDK allowlist, the layout-model contract and references
  in existing roadmaps were updated. The public C factory symbol changes
  from `guiyom_widget_scroll_view_create` to
  `guiyom_widget_scroll_viewport_create` in the header, Ada C bridge,
  public symbol manifest and C linkage smoke. This is an intentionally
  source/ABI-breaking pre-release rename under PPCA-06, **not** a
  behavior change or a claim of binary compatibility for old consumers.
  No legacy export was kept.

  FreeBSD Debug/Release warning-as-error `rake test-build` and isolated
  Xvfb full regression both pass: **120/120 suites, 1,254 cases and
  94,057/94,057 assertions** per profile, with zero failures, errors
  or diagnostics. Debug/Release `rake verify-c-api-abi`, `rake c-smoke`,
  `rake ada-shared-smoke` and `rake demo-build` all pass; Theme and Ada
  SDK boundary checks pass. Direct full runner and verification receipts
  live under `build/tmp/scroll-viewport-rename/`. All 28 original
  touched tracked files (including the two relocated Ada units) had
  exact mechanical identifier substitutions; this checkpoint is a
  documentation-only addition. The C symbol manifest contains 65
  entries both before and after the rename; the unrelated outdated
  hard-coded count in `docs/build-system.md` was replaced with a
  reference to the authoritative manifest.

  **Exact resume:** the rename itself needs no further autonomous
  implementation. Revalidate the public Ada/C spelling on other
  target toolchains and macOS Cocoa/Windows-specific fixtures when
  their native environments are available; their native acceptance
  is not claimed here. SB-07 Light/Dark/HiDPI visual review,
  deferred SB-04 Xwayland/XCB operator gate, and portfolio AD-11c
  priority remain unchanged. This checkpoint does not authorize an
  integrated Scroll_Area or automatic-scrollbar policy feature.

- **2026-10-09 ordinary inside-border follow-up:** the completed automatic
  [Common Widget Border repair](common-widget-border.md#current-checkpoint)
  supersedes the historical centered-stroke/half-width thumb contact described
  below. End-button separators and rails paint inward; thumb side clearance
  follows the geometric border width, with no thumb when that inner area is
  exhausted. Scroll/hit geometry remains unchanged. Matching-source validation
  is recorded by that owner; the existing physical Light/Dark/HiDPI and SB-04
  operator gates remain open.


- **2026-10-01 current-contract reconciliation and Linux release revalidation:**
  source/spec/test review confirms that arrow marks use shared `Filled_Triangle`
  values and hold-repeat uses absolute Window-targeted Session deadlines. The
  current requirements below now reference their existing presentation/runtime
  owners; the superseded two-Line/pulse descriptions remain only as explicitly
  historical SB-stage evidence. No implementation or ownership changes were made.
  Canonical Linux release `rake test-build` passes at source `e4a1891`. The first
  isolated Xvfb run passed all 5,299 executed assertions but stopped the
  `Tests.Display_Xcb` suite at `XCB_CONN_ERROR` (112/113 suites; one error).
  An unchanged fresh-Xvfb rerun passes **113/113 suites, 943 cases,
  5,363/5,363 assertions**, with zero errors or diagnostic failures. The initial
  connection failure was not reproduced or assigned a proven cause. Debug full
  regression at the same production source also passes 5,363/5,363 assertions.
  Logs: `build/tmp/autonomous-release-build-20261001.log` and
  `build/tmp/autonomous-release-xvfb{,-recheck}-20261001.log`. Native
  Light/Dark/HiDPI and SB-04 Xwayland/XCB operator gates remain pending; this
  Linux evidence does not close macOS or FreeBSD native validation.

- **2026-09-29 shared filled direction marks implemented.** Scroll_Bar endpoints
  and Expander disclosure now use one `Filled_Triangle` each. The shared geometry
  helper preserves half-unit centers with an integer origin and three local
  floating vertices, replacing both Widget-local integer chevrons. Renderer
  preflight rejects nonfinite/degenerate triangles before native frame entry;
  Skia fills one closed contour without an outline. Existing batch ownership and
  DCTR/LCBS/EBRA scheduling are unchanged. The UI Design Guide and render-command
  contract own the presentation and geometry rules.
  Debug/release isolated Xvfb full regression passes **113/113 suites, 943 cases,
  5,354/5,354 assertions**, including About and Thread_Stress. The debug focused
  set passes 6 suites / 56 cases / 639 assertions. Debug library/demo builds and
  Theme/SDK boundary checks pass. Debug/release Skia probes pass 80 triangles at
  1/1.25/1.5/1.75/2x with 16,000 mirrored coverage pairs and center checks, plus
  the existing 640 button-cap probes. Logical symmetry is exact; pixel tests
  allow bounded AA coverage error and at most 1/8 pixel center displacement.
  [Skia's quarter-pixel edge rounding](https://skia.googlesource.com/skia.git/+/d2b9e48baf1697760afc1dc8ea3ad40110b8cacc/src/core/SkAnalyticEdge.h)
  prevents a byte-identical mirror requirement for arbitrary fractional vertices.
  Logs: `build/tmp/filled-triangle-*`. Native FreeBSD/macOS execution was not run.
  Exact next action: native Light/Dark/HiDPI review of the filled marks, both
  scrollbar orientations/endpoints, and collapsed/expanded Expander. Retain the
  separate SB-04 Xwayland/XCB functional gate and deferred Expander hover review.

- The historical Xvfb Thread_Stress failure in the SB-07 evidence below is closed
  by the independent [2026-09-29 native-observation repair](DCTR-LCBS-EBRA-technical-soundness.md#current-checkpoint).
  Current debug/release full regression passes; the scrollbar native visual
  resume and SB-04 Xwayland/XCB gate remain unchanged.

- **2026-09-29 SB-07 rectangular thumb and endpoint contact verified.**
  Both orientations retain square thumb corners and the 12/10/1 cross-section.
  The former two-unit end inset now excludes only half the Theme border width,
  so thumb edges meet button stroke edges without a gap or overlap. The existing
  `Rect_As_Float` command preserves half-unit coordinates; hit/drag geometry and
  DCTR/LCBS/EBRA ownership are unchanged. The UI Design Guide owns this contract.
  Debug/release focused Scroll Contract and Theme Control Metrics runs pass under
  isolated Xvfb: **2 suites / 35 cases / 471 assertions** per profile. Debug demo
  build and Theme/SDK boundary checks pass. Logs: `build/tmp/scroll-thumb-gap-*`.
  Exact next action: native Light/Dark/HiDPI review of both orientations at both
  endpoints, including square corners and stroke contact; SB-04 Xwayland/XCB
  acceptance remains separate.
- **2026-09-29 SB-07 12/10/1 square endpoint bounds and wheel admission
  implemented; native operator recheck pending.** Buttons and track share the
  12-unit Theme width; the thumb retains one-unit side insets. Endpoint bounds
  are 12 by 12, preserving the outward semicircle plus rectangular extension,
  connected track, and single shared border. The obsolete proportion helper is
  removed. [UI Design Guide §15.6](../UI-DESIGN-GUIDE.md#156-scrollable-content)
  owns the geometry and wheel-input contract.
  Scroll_Bar now handles wheel events over its visible strip through the existing
  leased Scroll state, including ordinary vertical-wheel fallback over horizontal
  bars and precise logical distance. The new lease `move_distance` overload
  reuses the existing atomic, clamped movement operation. No owner, queue, timer,
  global state, or backend-specific input path was added.
  Debug/release regression and Xvfb demo wheel evidence are recorded in SB-07 below.
  Exact next action: native `rake demo` Light/Dark/HiDPI review of the new geometry,
  wheel operation in both orientations, and hold/page/drag. Retain the separate
  SB-04 Xwayland/XCB operator gate.
- The reported directional thickness difference was checked in maintainer-supplied
  Linux and FreeBSD screenshots: each image's horizontal/vertical track pixel
  cross-sections and colors match. No orientation-specific width compensation is
  warranted. The temporary Linux reference image and its repository link were
  removed at the maintainer's request; these pre-change observations do not
  accept the new UI. Image removal and link cleanup pass `git diff --check`;
  source and prior test results are unchanged. The native resume above remains open.
- Status: **SB-01 through SB-07 repository implementation/validation is complete;
  native SB-06 semantics are accepted, SB-07 native visual acceptance remains open,
  and the dedicated repeat-cadence investigation
  is closed through Phase E Slice 5**. Native review accepted the SB-05 visual
  direction; SB-07 now implements and validates that formerly deferred cosmetic
  follow-up, with only native visual acceptance still open.
  Linux Wayland native/operator acceptance now passes on the maintained GNOME Wayland
  session. The only remaining SB-04 platform gate is the intentionally unrun
  Xwayland/XCB operator pass; the accepted FreeBSD X11 gate remains closed.
- SB-01 moved relative line/page arithmetic into the existing
  `Guiyom.Widget.Scroll.Context` owner. `Snapshot` now carries one positive
  `line_step`, defaulting to `Guiyom.DEFAULT_SCROLL_STEP`; `move_lines` and
  `move_pages` commit multiply/add/subtract/clamp atomically under the Scroll mutex,
  including `Coord'First`/`Coord'Last`, and notify observers only after unlock when
  the committed offset actually changes. Context leases expose the same relative
  movement and remain valid after Context storage release.
- `Scroll_Viewport` no longer performs private wheel offset arithmetic: discrete wheel counts
  use the default line step through `move_lines`. `List_View` publishes one logical
  row as its shared line step. To preserve the existing pre-redesign wheel UX, one
  List_View wheel unit is converted to three line counts before the single
  `move_lines` call; future Scroll_Bar arrows therefore still move exactly one row.
  The old duplicated `wheel_scroll_target` helpers and caller-side
  `get_offset + arithmetic + set_offset` sequences are gone.
- The 2026-09-28 Cocoa input repair distinguishes line counts from precise logical
  distance in `Events.Mouse_Wheel_Event`. Scroll_Viewport and List_View apply distance
  through the same Scroll owner's atomic `move_distance`; Tab_View preserves it
  in header scrolling. Fractional native accumulation belongs to the backend.
  Current validation and the exact native resume are recorded once in
  [Demo Application](demo-application.md).
- Deterministic validation is green. Focused debug/release builds compile
  warning-as-error; `Tests.Scroll_Contract` passes completely and the paired
  Scroll/List runner executes 42 cases / 260 assertions with 260/260 assertions
  passing, with only the pre-existing List_View XCB authorization error under the
  restricted Sonbal environment. Full debug/release runs execute **106 suites / 665
  cases / 3,291 assertions**, with **3,291/3,291 assertions passing** and only the
  unchanged 22 no-display XCB errors. Core/test/demo warning-as-error builds and
  `rake verify-ada-sdk-interface` pass. The same direct static/shared C build and ABI
  verifier helpers used by the canonical task pass header, symbol, export-boundary,
  and SONAME checks without weakening the protected Skia regeneration ACL.
- **Superseding current-source baseline — 2026-09-23:** maintainer-run Debian native
  `rake test` passes **112/112 suites, 924 cases, 4,780/4,780 assertions** with zero
  failures. The earlier historical Xvfb checkpoints below that list
  `Tests.Theme_Control_Metrics` or `Tests.Thread_Stress` as unrelated baseline failures
  remain valid records of those runs but are no longer current blockers. The Theme
  geometry correction omits zero-size `Round_Rect` commands, and the Thread_Stress
  harness now requires every worker to complete one successful mutation before the
  timed barrage begins. Scroll_Bar semantics and SB-04 native acceptance scope are
  unchanged.
- Goal remains unchanged: redesign the existing Scroll_Bar so horizontal bars have
  left/right arrow buttons and vertical bars have up/down arrow buttons while
  preserving the bounded Scroll Context ownership/lifetime model and DCTR/LCBS/EBRA
  boundaries. The project is unpublished; weak unreleased APIs may be cleaned up.
- SB-02 introduces one shared `Bar_Geometry`: leading/trailing arrow major extents,
  residual inner-track start/extent, proportional thumb extent/travel, and absolute thumb
  position. Arrow extent is bounded by half the allocation, so zero/tiny bars cannot
  overlap or produce a negative residual track. Normal allocations use the existing
  `scroll_bar_extent` as the square arrow major extent. Measurement now reserves two
  arrows plus the minimum thumb extent.
- SB-02 originally used a full Surface rectangle, two control backgrounds, and
  three rectangular glyph pieces per arrow. SB-05 supersedes only that presentation:
  the bounded interaction/scroll model is unchanged, while the visible track is a
  neutral rounded control track. The current filled direction marks supersede
  SB-05's two-line arrow glyphs; the Current Checkpoint owns that follow-up.
  Thumb dragging still uses the same inner-track geometry as rendering.
- SB-02 focused debug/release runs execute 43 cases / 268 assertions with all 268
  assertions passing; the only error is the pre-existing List_View XCB authorization
  case under restricted Sonbal. Full debug/release runs execute **106 suites / 666 cases
  / 3,299 assertions**, with **3,299/3,299 assertions passing** and only the unchanged 22
  no-display XCB errors. Core/test/demo warning-as-error builds pass in both profiles.
- SB-03 replaced the legacy every-press-starts-drag behavior with six bounded
  interaction regions (`No_Region` plus the five visible parts). At that checkpoint a
  left press performed one line/page action on arrows/track and started drag only on
  the thumb; non-left buttons never mutated Scroll state. Arrow hover/press reused
  existing `Hovered`/`Pressed` roles and hold-repeat was intentionally absent. SB-06
  supersedes only that one-shot hold behavior while preserving the SB-03 region,
  capture, thumb-drag, reset, and ownership contracts.
- SB-03 also removes the remaining Widget->Scroll nested ownership from thumb motion
  and teardown: Widget interaction state is snapshotted/cleared under Widget LCBS, then
  Scroll lease acquisition/detach/movement occurs after that boundary is released. The
  Scroll owner still notifies observers only after its own mutex is released.
- Focused debug/release Scroll/List runs execute 45 cases / 286 assertions with all
  286 assertions passing; only the pre-existing restricted List_View XCB error remains.
  `Tests.Theme_Control_Metrics` runs under Xvfb in debug and release with 10 cases / 47
  assertions all passing after its pre-arrow thumb assumptions were updated. Full
  restricted debug/release runs execute **106 suites / 668 cases / 3,317 assertions**,
  with **3,317/3,317 assertions passing** and only the unchanged 22 no-display XCB
  errors. Core/test/demo warning-as-error builds, Ada SDK verification, and the current
  static/shared C ABI verifier path pass.
- SB-04 repository validation adds 100,000 alternating line/page owner transitions
  on one Context with exact 100,000 layout/paint notifications and stable observer
  retain count, plus 2,000 alternating horizontal/vertical Scroll_Bar
  create/attach/reset-or-disable/finalize/destroy cycles on one shared Context. Every
  cycle releases the one observer pin before reclaim; the fixed 64-observer table never
  accumulates stale registrations. Focused debug/release Scroll/List runs now execute
  **47 cases / 291 assertions** with **291/291 assertions passing** and only the known
  restricted List_View XCB error. Full restricted debug/release runs execute **106
  suites / 670 cases / 3,322 assertions**, with **3,322/3,322 assertions passing** and
  only the unchanged 22 no-display XCB errors. Debug/release demo builds and Ada SDK
  verification pass.
- FreeBSD X11 functional acceptance on 2026-09-16 verifies visible
  horizontal and vertical arrows, correct line direction, page-track movement,
  proportional thumb drag, endpoint disablement without overshoot, and
  List_View one-row arrow steps. Dark-mode interaction remains functional, and
  a temporary 144-DPI desktop setting preserves arrow/track/thumb hit targets
  and behavior. The first standalone fixture exposed only a demo configuration
  defect: `viewport_extent = 20` inherited the default `line_step = 40`, so one
  page step was smaller than one line step. The demo now sets `line_step = 5`;
  `Scroll.Context.move_pages` itself remained correct.
- The same 144-DPI run exposed a separate XCB font-scaling defect: Guiyom text
  did not grow while Scroll_Bar geometry and input remained correct. That issue
  is separated from SB-04 and recorded as XFS work in the DCTR/LCBS/EBRA
  technical-soundness roadmap.
- Linux GNOME Wayland operator acceptance on 2026-09-20 passes the existing demo
  on current HEAD: horizontal and vertical arrows, line/page direction, proportional
  thumb drag, List_View row-step behavior, endpoint disablement without overshoot,
  Light/Dark presentation, non-unit scale geometry/hit targets, and the accepted
  SB-06 hold-repeat behavior all operate correctly. The ordinary launch selected
  Wayland through the documented non-empty `WAYLAND_DISPLAY` priority rule.
  The maintainer intentionally did not clear `WAYLAND_DISPLAY`; therefore this
  evidence does not claim an Xwayland/XCB run.
- **Exact Scroll_Bar resume: SB-04 Xwayland/XCB native/operator acceptance only.**
  The Linux Wayland and FreeBSD X11 functional gates are closed. When desired, run
  the existing demo in the maintained GNOME session with Wayland selection disabled
  for that process and repeat the SB-04 functional checklist. No implementation work
  is implied unless that distinct backend pass exposes a defect. The separate XCB
  font-scale defect remains XFS work, and SB-05 cosmetic micro-tuning remains deferred.

## Requirements And Non-Goals

The required first redesign is a conventional bounded scrollbar consisting of five
logical regions along its major axis:

```text
[ leading arrow ][ track before thumb ][ thumb ][ track after thumb ][ trailing arrow ]
```

For a horizontal bar the leading/trailing arrows mean left/right. For a vertical bar
they mean up/down. The Scroll_Bar remains non-focusable in this slice.

Required behavior:

- leading arrow: move backward by one configured line step immediately, then repeat
  that line action after 400 ms at 50 ms intervals while the held region remains valid;
- trailing arrow: symmetric forward one-line immediate/repeat behavior;
- track before thumb: move backward by one viewport/page extent immediately, then repeat
  page steps while the pointer remains before the live thumb;
- track after thumb: symmetric forward page behavior, stopping once the moving thumb
  reaches/passes the held pointer region;
- thumb press/drag: preserve proportional direct manipulation, now relative only to
  the inner track between the two arrow regions;
- left pointer button only starts these interactions; unrelated pointer buttons do
  not mutate scroll state;
- minimum/maximum endpoints clamp exactly and make the corresponding arrow
  semantically disabled/no-op;
- disabling, input reset, detach, destruction, or loss of valid scroll range retires
  stale pressed/drag/repeat state deterministically; and
- horizontal and vertical behavior share the same arithmetic and state machine.

Still explicitly deferred because there is no current requirement justifying the
extra machinery:

- per-Widget timers/tasks or a new timer service (repeat uses the existing
  Session-owned Window deadline scheduler instead);
- touch/kinetic/inertial scrolling;
- overlay/autohiding scrollbars;
- OS-native scrollbar controls or native styling APIs;
- application-defined arrow images or arbitrary child content;
- keyboard focus/navigation for Scroll_Bar itself; and
- a new C API surface.

Hold-repeat uses the Session-owned Window-targeted temporal scheduling contract in
[Runtime Model](../architecture/runtime-model.md). Scroll_Bar retains its own semantic
deadline and introduces no per-control task, timer, or scheduling owner.

## Minimum-Sufficient Architecture

### One Widget, no child Buttons

The leading and trailing arrows are internal Scroll_Bar regions, not
`Guiyom.Widget.Button` children. Creating child Buttons would add two additional
Widget lifetimes, tree entries, layout participants, hit-test nodes, focus/input
surfaces, and LCBS acquisitions for behavior that is inseparable from one scrollbar.
That is unnecessary authority and state.

`Scroll_Bar.Object` may own only constant-size interaction state such as a compact
part enum plus the existing drag origin fields. The intended private part model is
conceptually:

```text
None / Leading_Arrow / Track_Before / Thumb / Track_After / Trailing_Arrow
```

A hovered/pressed part may be retained only if needed for deterministic Theme
feedback. It remains O(1) state per Scroll_Bar and is cleared by the same input-reset
and lifecycle paths that already retire dragging.

### One geometry calculation

Measurement, rendering, hit testing, and drag mapping shall use one internal
constant-time geometry calculation rather than independently reproducing offsets.
The geometry contains bounded rectangles/extents for the two arrow regions, the
inner track, and the proportional thumb.

For a normal allocation each arrow region is square, with major extent derived from
the existing `Theme.Metrics.scroll_bar_extent`. No new Theme metric is required for
arrow-button size. Preferred/minimum major-axis measurement shall account for two
arrow regions plus the existing minimum thumb extent.

A layout may still allocate less than the preferred size. Tiny and zero allocations
must therefore collapse deterministically without subtraction underflow, overlap,
negative geometry, division by zero, or out-of-range narrowing. Arrow extents are
bounded by the available major extent, the residual inner track is never negative,
and thumb extent is always clamped to that residual track. At allocations too small
to represent a useful region, that region simply has zero interactive/rendered
extent rather than borrowing pixels from another authority.

### Rendering through shared value commands

[UI Design Guide](../UI-DESIGN-GUIDE.md#156-scrollable-content) owns the current
presentation contract. Each drawable arrow mark uses one shared `Filled_Triangle`
command; backgrounds, borders, track, and thumb use the existing bounded
render-command vocabulary. Do not add a Scroll_Bar-specific renderer action, font
lookup, SVG/image resource, Provider lookup, or per-frame resource allocation.

The thumb continues to use bounded proportional integer arithmetic and neutral Theme
roles for normal/hovered/pressed/disabled presentation. The renderer receives only
immutable render commands; it does not inspect Scroll Context state or the live Widget
tree.

## Scroll Context Refactor

The current generic `Scroll.Context` correctly owns coherent `offset`,
`viewport_extent`, and `content_extent`, but relative movement is duplicated above
it: Scroll_Viewport implements fixed-step wheel arithmetic and List_View separately
implements item-height wheel arithmetic. Adding arrow buttons directly on top of
that duplication would create a third relative-scroll implementation.

SB-01 therefore centralizes relative movement in the existing Scroll owner before
adding arrows.

Minimum intended contract:

- retain absolute `set_offset` for direct positioning;
- add one positive configured **line step** to Scroll Context state, defaulting to
  the existing `Guiyom.DEFAULT_SCROLL_STEP`;
- let List_View update that line step to its current physical item/row extent;
- provide owner-local relative movement operations for signed line counts and
  signed page counts; page size is the current `viewport_extent`;
- perform multiply/add/subtract/clamp under the Scroll state mutex as one coherent
  transition, including `Coord'First`/`Coord'Last` without negation or product
  overflow; and
- notify observers only after the state mutex is released and only when the
  committed offset actually changed.

The exact public names may change during implementation because the project is not
published and API compatibility is not required. The API should be made smaller or
clearer if implementation shows that fewer operations express the contract. Do not
expose implementation-only hit regions or drag state merely for compatibility.

Once this owner-local relative movement exists:

- Scroll_Viewport wheel input uses it instead of its private `wheel_scroll_target`;
- List_View publishes one row-sized line step and maps each legacy wheel unit to
  three line counts before one owner-local movement call;
- Scroll_Bar arrow input requests exactly +/-1 line, so List_View arrows move one row;
- Scroll_Bar track input requests exactly +/-1 page; and
- no caller performs a racy `get_offset` + arithmetic + `set_offset` sequence for
  these relative operations.

## DCTR / LCBS / EBRA Mapping

This redesign must preserve the existing three architecture axes rather than
creating a Scroll_Bar-specific boundary.

### DCTR

Scroll interaction is logical Widget/Scroll state, not a Display-control protocol.
SB work adds no DCTR command, ready slot, retry state, snapshot-recovery path, or
scroll-specific command queue. Ordinary repaint/layout consequences continue through
the existing Guiyom presentation and command transport unchanged.

### LCBS

Scroll_Bar-local hover/press/drag state is validated and committed under its exact
Widget LCBS authority. Shared scroll offset/geometry/line-step state remains owned by
the existing leased `Scroll.Context` shared state and mutex. The required
AUX-09b refinement uses its existing internal Prepared owner for a callback-free
root-before-Scroll scalar commit: current pointer/geometry authority and exact
Scroll observation are qualified together. This is not permission to invoke an
ordinary notifying Scroll mutation under LCBS. Both locks are released before
Widget observer callbacks/invalidation; retained leases and live-claim
revalidation cover observer-triggered destruction. The
[layout contract](../architecture/layout-model.md) owns these current semantics;
earlier SB-03 snapshot-then-unlocked-effect descriptions below are historical.

No foreign/native call, Renderer work, Provider lookup, allocation-heavy operation,
or unbounded callback executes while either logical-state authority is held.
Lifecycle admission and the existing Context lease remain authoritative; arrow
support adds no second lifetime graph.

### EBRA

No new execution loop or thread affinity is introduced. Existing native input reaches
Session through the established event boundary, Widget logic commits under existing
logical authority, and drawing produces immutable Render_Batch commands for the
existing Renderer boundary. Renderer/Display code never reads live Scroll_Bar or
Scroll Context fields.

Repeat uses the existing Session-owned Window deadline scheduler described in
[Runtime Model](../architecture/runtime-model.md). No per-Scroll_Bar timer, worker,
continuation queue, native callback owner, or main-loop-only rule is introduced.

## Performance, Safety, Reliability, Maintainability

The redesigned hot paths must remain O(1) in content size, Widget count, scroll
range, and process lifetime.

- Per Scroll_Bar state and render-command count are fixed and bounded.
- No operation scans content, children, observers beyond the already bounded Scroll
  observer notification set, or any Session/Window registry.
- Arrow/track hit testing is fixed-count rectangle arithmetic.
- Proportional mapping and relative movement use checked/bounded integer arithmetic;
  no floating point is required.
- Equal/clamped no-op movements schedule no observer work or repaint caused by
  Scroll Context mutation.
- End-of-range arrows cannot wrap, overshoot, or accumulate hidden debt.
- Repeated press/reset/disable/destroy cycles cannot leave dragging or pressed state
  live after the interaction is invalid.
- Scroll Context storage may still be released while a Scroll_Bar lease keeps the
  shared state alive; the redesign must preserve that existing lifetime guarantee.
- Failure before commit leaves prior coherent state intact. There is no fallback that
  silently changes interaction semantics.
- Theme/scale changes recompute geometry from committed values; no stale cached pixel
  geometry is retained across scale changes.
- No mutable package/global/TLS state is added.

The completed SB-01 through SB-06 sections below preserve implementation-stage
decisions and validation evidence. Superseded rendering and scheduling mechanisms
are historical; the Current Checkpoint and linked presentation/runtime contracts
define current behavior.

## SB-01. Unify Relative Scroll Semantics — Complete

Completed 2026-09-14.

1. `Snapshot.line_step` is positive state owned by the existing Scroll shared state
   and defaults to `DEFAULT_SCROLL_STEP`.
2. `move_lines` and `move_pages` share one private relative-transition helper for
   signed-magnitude conversion, saturating multiplication, endpoint clamping, commit,
   and post-lock notification. Context and Context_Lease entry points use the same
   state transition.
3. Scroll_Viewport wheel input now calls `move_lines` directly and contains no offset
   arithmetic helper.
4. List_View sets `line_step` to one row. Its established wheel policy remains three
   rows per wheel unit by saturating only the semantic line-count conversion; all
   offset/range arithmetic still occurs exactly once in Scroll. This deliberately
   corrects the earlier roadmap wording that described wheel movement itself as one
   row; **one line / one future arrow press is one row**, while legacy wheel input is
   three lines.
5. Invalid zero/negative line steps reject before state mutation; changing line step
   alone produces no observer work. Zero line counts, zero-size pages, repeated
   endpoint movement, signed minima/maxima, and saturated line-step products are
   deterministic no-ops/clamps as applicable.
6. Lease validation proves relative line/page movement continues after Context object
   storage release. Observer ownership is explicitly detached/closed before the
   final value-handle release; see the current Widget lifecycle Scroll contract.

The validation evidence is recorded in Current Checkpoint. SB-01 is closed.

## SB-02. Arrow/Track/Thumb Geometry And Rendering — Complete

Completed 2026-09-14.

- One body-local `Bar_Geometry` owns the calculation used by rendering, hit testing,
  and thumb drag mapping: arrow extent, residual inner-track start/extent, proportional
  thumb/travel, and absolute thumb position.
- Normal major allocations reserve one themed scrollbar extent at each end. Tiny major
  allocations clamp each arrow to at most half the available axis, so arrows never
  overlap and the residual track cannot become negative. Zero major/minor allocation
  emits no render work.
- Measurement reserves two arrow extents plus the minimum thumb extent on the major
  axis. Zero-range bars retain two disabled arrows and omit the thumb. Endpoint arrows
  derive Disabled state from the current coherent Scroll snapshot.
- Rendering adds no new primitive/resource: one track Rect, two arrow Round_Rects,
  three fixed Rect glyph pieces per drawable arrow, and one thumb Round_Rect when a
  range exists. Horizontal and vertical bars transpose the same geometry.
- Tests cover measurement, both orientations, endpoint colors, zero range, tiny/zero
  allocation, `Coord'Last` proportional geometry, and rendering after Context storage
  release. The validation evidence is recorded in Current Checkpoint.

SB-02 is closed.

## SB-03. Interaction State Machine — Complete

Completed 2026-09-14.

- Fixed O(1) region classification uses the SB-02 geometry: leading arrow, leading
  track, thumb, trailing track, trailing arrow, or no region. No child Button or second
  geometry path exists.
- Left arrow press calls `move_lines(-1/+1)` once; track press calls
  `move_pages(-1/+1)` once; only thumb press records drag start state. Motion while an
  arrow/track remains pressed cannot repeat scrolling. Non-left buttons are strict
  Scroll-state no-ops.
- Arrow hover/pressed state consists of two bounded enum fields and reuses Theme
  Hovered/Pressed control roles. Thumb retains its existing dragging presentation.
  Mouse leave clears hover only; release/input reset/disable clear press/drag state, and
  destroy clears all transient state before detaching the Scroll observer. Existing
  pointer capture therefore permits thumb dragging beyond the bar until release/reset.
- Endpoint and zero-range arrow actions rely on SB-01 owner-local clamping and therefore
  cannot overshoot or schedule offset work. Horizontal and vertical input are the same
  major-axis semantics; tests prove horizontal arrow and thumb behavior explicitly.
- Scroll movement/acquire/detach is no longer executed while Scroll_Bar Widget LCBS is
  held. Event code snapshots or commits only bounded Widget interaction fields under LCBS,
  releases it, and then enters the Scroll owner.
- The pre-arrow Theme-control regression test was updated to select the third Round_Rect
  as the thumb, account for the arrow-bounded inner track, and treat a tiny zero residual
  track as two arrows with no thumb. Debug/release Xvfb execution passes.

The validation evidence is recorded in Current Checkpoint. Press-and-hold repeat remains
explicitly deferred; SB-03 is closed.

## SB-04. Extreme/Long-Run/Native Acceptance

Repository-side validation is complete as of 2026-09-14. FreeBSD X11 and Linux
Wayland native/operator acceptance are complete; only the intentionally unrun
Linux Xwayland/XCB operator pass remains open.

Validation must demonstrate more than the happy-path appearance.

Repository gates:

- debug and release warning-as-error test builds;
- full `Tests.Scroll_Contract` coverage for line/page movement, both orientations,
  exact endpoint disablement, thumb-only drag admission, track paging, non-left
  input, reset/disable/destroy cleanup, Context-storage release, and scale changes;
- extreme arithmetic tests including maximum extents and signed minimum/maximum
  deltas with zero wrap/overflow;
- at least 100,000 alternating line/page interactions on one Scroll Context with
  bounded state and no retained interaction/lifetime growth;
- repeated create/attach/disable/reset/destroy cycles proving retain balance;
- full applicable unit regression; and
- debug/release demo build.

Native/operator gates use the existing demo rather than a new application:

- Progress & Scroll: standalone horizontal Scroll_Bar shows left/right arrows,
  arrows move in the correct direction, track click pages, and thumb drag remains
  proportional;
- Progress & Scroll: bound vertical Scroll_Bar shows up/down arrows with the same
  behavior;
- List View: vertical arrows move by the configured row step rather than an unrelated
  hard-coded pixel step;
- endpoint arrows visibly/semantically disable at minimum/maximum without overshoot;
- Light/Dark and at least one non-unit scale preserve usable geometry and hit targets;
- Linux Wayland/Xwayland and FreeBSD X11 are checked when the maintained native
  sessions are available.

The 2026-09-20 maintained GNOME Wayland operator pass satisfies the Linux Wayland
portion of this gate on current HEAD. Xwayland/XCB was deliberately not forced during
that pass and remains the sole SB-04 native item. SB-04 closes after that distinct
backend pass, or after the roadmap explicitly decides that separate Xwayland acceptance
is no longer a maintained requirement. Its accepted FreeBSD and Wayland behavior and
long-run ownership evidence remain valid; SB-05 below is a presentation correction
triggered by later native review, not a second Scroll ownership redesign.

## SB-05. Native Visual Consistency — Repository Complete, Native Acceptance Pending

Activated 2026-09-19 after native review of the Progress & Scroll demo showed a
structural horizontal/vertical mismatch rather than a mere color-tuning issue.

Root causes found by the full Scroll_Bar audit:

- `Layout.Box` correctly stretches Row children on the cross axis, but Scroll_Bar
  treated the entire cross-axis allocation as its visible thickness. A horizontal bar
  next to a normal Button therefore rendered tall endpoint controls and a thick thumb,
  while a vertical bar remained near the themed 12-pixel width.
- hit testing classified only the major axis, so cross-axis surplus that was visually
  supposed to be incidental also remained interactive;
- each arrow glyph was assembled from three hard rectangular blocks, producing the
  same pixel/mosaic artifact previously removed from Check_Box/Expander indicators;
- a full `Surface` rectangle made the actual inner track visually disappear into the
  surrounding page, leaving the thumb apparently floating;
- endpoint radius was allowed to reach half the control extent, making small square
  endpoint controls nearly circular, and border width was hard-coded to one pixel;
- only arrows participated in hover repaint, so the thumb did not visibly acknowledge
  hover.

SB-05 keeps the existing public and Scroll ownership model and repairs the presentation
at the shared private geometry boundary:

1. `Bar_Geometry` now resolves `minor_start`/`minor_extent` as a centered visual strip
   clamped to the existing `scroll_bar_extent`. Endpoint arrow extent is derived from
   that resolved minor thickness, so horizontal and vertical bars are exact transposes
   even when a parent supplies cross-axis surplus.
2. Rendering, pointer-region classification, and drag mapping consume that same
   geometry. Pointer input outside the centered visual strip is `No_Region`; there is
   no invisible cross-axis hit target.
3. The full Surface fill is removed. The inner track is one centered rounded neutral
   `control_bg` strip, endpoint buttons remain ordinary bordered controls using the
   existing Theme `control_border_width`, and compact radius is bounded to one quarter
   of the minor control extent rather than turning the endpoint into a circle.
4. Each directional glyph is exactly two connected existing `Line` commands, inheriting
   the renderer's round caps. The geometry is orientation-neutral and transposed for
   left/right versus up/down. Tiny allocations omit unreadable lines rather than
   emitting degenerate geometry.
5. Thumb normal/hover/pressed/disabled feedback uses existing neutral Theme roles
   (`border`, `text_muted`, `control_fg(Pressed/Disabled)`). Hover retirement now
   repaints both arrows and thumb. Track paging itself intentionally adds no new hover
   state or animation.

The hot path remains O(1) in content size, range, widget count, and process lifetime.
Command count and local state remain fixed. No new Theme field, public API, task,
timer, queue, manager, cache, allocation strategy, renderer primitive, native handle,
or backend dependency is introduced. DCTR transport is unchanged; LCBS continues to own
constant-size Widget interaction state separately from the leased Scroll Context; EBRA
still consumes immutable existing render commands only.

Repository evidence on Linux:

- warning-as-error direct debug/release `guiyom_tests.gpr` builds pass against current
  Clair/CIM;
- focused `Tests.Scroll_Contract` passes under Xvfb in both profiles at **16 cases /
  213 assertions, 213/213 passing**, including deliberately stretched 48-pixel cross
  allocations, orientation transposition, visible track/chevron geometry, hidden-
  surplus rejection, thumb hover/press, endpoint behavior, drag mapping, zero/tiny
  geometry, extreme extents, and Context-storage release;
- full debug/release Xvfb runs both execute **109 suites / 855 cases / 4,366
  assertions**. `Tests.Scroll_Contract` passes in both. The same two unrelated
  current-baseline failures remain in both profiles: `Tests.Theme_Control_Metrics`
  stops earlier at `Theme Button render geometry hardening` with a missing
  Round_Rect, and `Tests.Thread_Stress` requires native size before worker mutation.
  Totals are therefore 107/109 suites and 4,365/4,366 assertions, not a Scroll_Bar
  regression;
- direct debug/release demo builds pass after normal dependency recompilation;
  debug/release `test-skia`, `rake verify-theme-boundaries`, and `git diff --check`
  pass;
- canonical `rake test-build` under Sonbal still stops before Guiyom compilation at
  the protected `third-party/skia/out/.../args.gn` write boundary. No ACL or
  third-party state is changed to bypass that boundary.

**SB-05 native review result:** the revised Scroll_Bar is accepted as materially better
for the current milestone. Cosmetic micro-tuning remains explicitly deferred. SB-05 is
therefore closed without reopening geometry/Theme architecture; SB-06 below owns the
separate press-and-hold behavioral correction.

## SB-06. Traditional Press-And-Hold Repeat — Repository Complete, Native Acceptance Pending

Activated 2026-09-19 after native interaction review. Guiyom intentionally keeps
traditional endpoint arrow buttons, so one-shot-only hold behavior is inconsistent
with the conventional desktop scrollbar contract. The accepted baseline policy is:

- arrow press performs the existing immediate one-line step;
- track press outside the thumb performs the existing immediate one-page step;
- if the left button remains owned by the same Scroll_Bar region, auto-repeat starts
  after **400 ms** and then repeats every **50 ms**;
- the thumb remains drag-only and never auto-repeats;
- repeat timing uses `Ada.Real_Time` monotonic deadlines. Normal frame jitter keeps
  the nominal 50 ms cadence anchored to the preceding deadline; a tick late by a full
  repeat interval or more performs at most one repeat and re-arms from the observation
  time, so missed periods are coalesced rather than replayed as a catch-up burst;
- pointer ownership remains captured until release/reset. Moving outside the originally
  pressed arrow/track pauses movement without discarding ownership and lets the bounded
  Session pulse expire; moving back re-admits one bounded pulse and resumes. Track
  repeat reclassifies against the *current* thumb geometry each tick, stops scheduling
  when the thumb reaches the held pointer, and can be re-admitted by later pointer
  motion without a background idle pulse;
- endpoint/no-range movement remains a bounded no-op. Release, input reset/disable,
  detach, destruction, and scheduler-admission failure retire repeat state
  deterministically.

Original SB-06 architecture/minimum-design decision (historical; the later stall
repair below replaces temporal pulses with absolute Window deadlines):

1. **Do not create a Scroll_Bar task, timer, registry, queue, or process-global
   scheduler.** Reuse the existing single lazy Session temporal-pulse task only as a
   bounded source of UI opportunities while a captured repeat is active. Repeat uses
   a separate internal temporal request path that publishes no animation-subtree hint,
   so a hold does not manufacture extra full-window layout/paint frames.
2. Add one internal captured-pointer repeat opportunity to the existing Widget/Window
   path. Window snapshots/retains the existing captured child chain and invokes the
   leaf repeat hook outside owner locks. Scroll_Bar may therefore snapshot its small
   LCBS repeat state, release LCBS, then call the separately owned Scroll Context without
   recreating the Widget->Scroll nested-lock cycle removed by SB-03.
3. Scroll_Bar owns only constant-size repeat state: active flag, last pointer major/
   minor coordinates/validity, and one monotonic next deadline. The first scheduling
   request is bounded; a due repeat renews another bounded pulse only while the current
   live region can still move. Leaving the region, reaching a range endpoint, or the
   thumb reaching a held track pointer stops pulse renewal, avoiding indefinite idle
   wakeups during long holds. Pointer re-entry can re-admit one bounded pulse. Failure
   to admit/renew degrades to the already-completed immediate action and clears repeat
   state rather than leaving a stuck temporal obligation.
4. DCTR input/render transport is unchanged. LCBS retains all logical ownership and repeat
   state. EBRA continues to consume immutable existing render commands and has no timing
   authority.
5. No public Theme token or styling API is added. The 400/50 ms policy is an internal
   interaction constant for this first traditional-control implementation; if another
   concrete control later needs the *same validated* repeat contract, factor the
   policy/mechanism then rather than introducing speculative infrastructure now.

Repository implementation/validation evidence (original SB-06 runs except where
a later repair is explicitly identified):

- immediate arrow line-step and thumb-external track page-step remain exactly once on
  press; non-left buttons never arm repeat and thumb press remains drag-only;
- the internal policy is fixed at **400 ms initial / 50 ms repeat** using
  `Ada.Real_Time`; ordinary frame jitter stays anchored to the prior deadline, while
  deterministic deadline injection proves no repeat before the initial deadline,
  exactly one action per due opportunity, and no catch-up burst after a deliberately
  overdue deadline;
- leading/trailing arrows repeat in both vertical and horizontal orientations; leading/
  trailing track repeats page steps and suspends its pulse when live thumb geometry
  reaches the stored pointer;
- pointer move-out pauses movement **and stops pulse renewal**; pointer re-entry
  re-admits one bounded pulse and resumes. Release, `Input_Reset`, disable, detach, and
  destruction retire temporal state; scheduler-admission failure preserves the
  immediate action but clears repeat;
- the later stall investigation replaces the original global-frame integration with an
  absolute per-Window deadline. A due generation-checked temporal opportunity follows
  only that Window's retained capture chain; the repeat hook snapshots LCBS, releases it,
  and only then reads/mutates the independently owned Scroll Context. Paint is a
  separate exact Window visual obligation and never runs inside the temporal callback;
- a 10,000-repeat long-run hold produces exactly 10,000 due repeat actions plus the
  initial action, exactly one bounded pulse request per accepted action, keeps only the
  single expected pointer-capture retain during the hold, and returns to the ownership
  baseline on release;
- focused debug/release Xvfb `Tests.Scroll_Contract` passes **19 cases / 244
  assertions, 244/244 passing** in both profiles;
- direct full warning-as-error `guiyom_tests.gpr` builds pass in debug and release.
  Final full Xvfb runs in both profiles execute **109 suites / 858 cases / 4,397
  assertions**. `Tests.Scroll_Contract` passes; totals are **107/109 suites and
  4,396/4,397 assertions**, with only the same unrelated current-baseline failures:
  `Tests.Theme_Control_Metrics` stops at `Theme Button render geometry hardening`
  (`missing expected Round_Rect command`) and `Tests.Thread_Stress` requires native
  size before worker mutation;
- direct warning-as-error debug/release core + demo builds pass. Debug/release
  `test-skia`, `rake verify-theme-boundaries`, `rake verify-ada-sdk-interface`, and
  `git diff --check` pass at the final gate. Canonical `rake test-build` remains
  blocked before Guiyom compilation at the protected
  `third-party/skia/out/.../args.gn` GN-write boundary; no ACL or third-party state is
  changed to bypass it.

**SB-06 native review result:** the intended interaction contract is accepted:
immediate line movement, initial pause, sustained repeat, bounded endpoints, track
paging, capture/release, and thumb behavior all appear correct. A separate rare
mid-stream cadence hesitation was observed during repeated holds. Do not fold that
timing-quality defect into ad-hoc SB-06 tuning.

**Exact Scroll_Bar resume:** the
[Scroll Bar Arrow Repeat Stall Investigation](scroll-bar-arrow-repeat-stall.md)
architectural repair is complete through Phase E Slice 5. Scroll repeat uses absolute
generation-checked Window deadlines, animation shares the fixed deadline heap, paint is
a separate exact Window obligation, renderer backpressure returns to the exact Window,
and the global `UI_Update_Tick` event/visual fan-out has been removed entirely.

Repository extreme-scale, lifecycle, fairness, debug/release, and 40-cycle cadence
gates are complete. Linux Wayland native/operator acceptance now passes on 2026-09-20.
SB-07 has consumed the formerly deferred SB-05 cosmetic micro-tuning and is
repository-complete. The only remaining Scroll_Bar work is operator acceptance:
the still-open **SB-04 Xwayland/XCB native/operator pass** and the SB-07 native
Light/Dark/HiDPI visual review described above. Preserve the accepted Linux Wayland
and FreeBSD X11 evidence; do not reopen repository implementation absent a concrete
native finding.

## SB-07. Visual Proportion And Thumb Contrast Tuning - Repository Complete

Activated 2026-09-28 from native visual review of the accepted SB-05/SB-06
Scroll_Bar. The 2026-09-29 follow-up includes wheel admission through the existing
Scroll owner. Scrolling ownership and interaction scheduling remain unchanged.

### Presentation contract

[UI Design Guide §15.6](../UI-DESIGN-GUIDE.md#156-scrollable-content) owns the
button proportions, shared button/track width, per-corner silhouette, rectangular
thumb and inset, state contrast, and paint order. [Theme Model](../architecture/theme-model.md)
owns the semantic track/thumb palette roles. `Bar_Geometry` remains the single
measure/draw/hit/page/drag authority; horizontal geometry is its transpose.
Square endpoint bounds remove proportional rounding. Tiny allocations still
reduce extents without overlapping regions; filled direction triangles remain
centered. Wheel admission uses the same geometry and the existing Scroll lease.

### Architecture and failure rules

- DCTR: the existing batch handoff carries the geometry; no transport, recovery,
  queue, or Display protocol change.
- LCBS: existing Window Theme observation and Scroll_Bar constant-size
  hover/press/drag state remain the only Widget logical authorities. Wheel movement
  releases Widget LCBS before entering Scroll state or notifying its observers.
- EBRA: drawing emits immutable value commands under the existing
  [render-command boundary](../architecture/package-boundaries.md#dependency-direction);
  Renderer reads no live Theme or Scroll state. Each direction mark has exactly
  three vertices and one draw call; temporary native path storage is bounded by
  that contour and released within the draw call.
- No mutable global, new task/timer, child Widget,
  registry, cache, manager, Provider lookup, native styling API, or new lifetime
  owner is introduced.
- Geometry arithmetic is bounded and deterministic. Invalid internal geometry
  is a contract failure; tiny valid allocations collapse to zero/bounded regions
  rather than underflowing, overlapping, or fabricating hit targets.
- Palette-only Theme changes remain paint-only through the existing Theme
  revision contract. Metric changes remain measure-changing.

### Validation gate

Repository gates 1 through 5 are complete; native visual gate 6 remains open:

1. update focused Scroll_Bar geometry tests for `W x H` endpoint buttons,
   equal-width centered track, one-unit thumb side inset, horizontal
   transposition, single-owner connected seams, centered triangles, tiny/zero
   allocations, and extreme extents;
2. prove hit testing, page regions, proportional travel, and drag mapping use
   the same changed `Bar_Geometry`;
3. add Theme tests fixing the semantic track/thumb roles for Light/Dark and
   Normal/Hovered/Pressed/Disabled, including close-but-distinct track/button
   tone and deterministic thumb contrast checks against the adjacent track;
4. retain repeat, lifecycle, long-run, and Context-release regressions; cover
   wheel routing, axis selection, line/distance units, drag exclusion, bounds,
   and Context-storage release;
5. pass warning-as-error focused debug/release Scroll/Theme builds, applicable
   full regression, Theme boundary verification, and `git diff --check`; and
6. perform native Light/Dark review with pointer hover/hold/drag and a HiDPI
   configuration before calling the cosmetic slice visually accepted.

### Validation result

- Debug/release warning-as-error `guiyom_tests.gpr` builds and the debug demo
  build pass. Release Clair/Cim artifacts were refreshed from their source
  authorities into Guiyom's `build/deps/` before final linkage; sibling build
  artifacts were neither consumed nor modified. Direct builds used the existing
  Rake `prepare_dependencies`/`gprbuild_project` helpers and prepared Skia artifacts.
- Both full isolated `Xvfb -noreset` runs execute **113 suites / 940 cases /
  5,162 assertions**: **112 suites and 5,161 assertions pass**, with zero
  exception or diagnostic failures. The sole failure remains the pre-existing
  `Tests.Thread_Stress` native-size prerequisite. Scroll Contract, Theme Control
  Metrics, Theme Model, and Renderer Lifecycle pass in both profiles.
- Scroll Contract includes 32 new wheel assertions across both orientations:
  parent routing, native-axis selection, ordinary-wheel fallback, line/distance
  units, surplus/outside/zero input, disabled state, active drag exclusion,
  signed extreme clamping, endpoint input, no range, Context-storage release,
  and 2,000 wheel events per orientation. Existing geometry, repeat, lifetime,
  and extreme tests remain enabled. Geometry expectations now require square
  endpoint bounds, half-width caps, equal-height rectangular extensions, one-unit
  thumb side insets, and transposed horizontal/vertical geometry.
- `test-skia` passes in both profiles: **80 silhouettes / 640 pixel probes**
  cover widths 12/13/80/81, all four directions, and 100/125/150/175/200 percent
  scales. Theme palette/contrast behavior remains unchanged; odd Theme width 17
  still resizes square buttons, track, and inset thumb together.
- An agent-run Xvfb/GDB demo probe confirms 12-unit track/button width and
  12-unit button height in both orientations. A native vertical wheel event over
  the horizontal track moves offset **25 -> 30**; the same event over the bound
  vertical track moves **0 -> 40**, with content advancing from row 1 to row 3.
  Before/after screenshots and geometry logs are under
  `build/tmp/scroll-square-native-*`. This is isolated XCB evidence, not operator
  acceptance on a native desktop or FreeBSD/macOS execution.
- Theme/SDK boundary checks and `git diff --check` pass. Build, pixel, and full
  regression logs use `build/tmp/scroll-square-*`.
- Review removes the obsolete button proportion helper, extends the existing
  Scroll lease operation, and keeps presentation/input rules in the existing
  UI Design Guide. Ada owns the changed geometry and input semantics; no C/C++/
  Objective-C change or new DCTR/LCBS/EBRA mechanism is needed.
- **Exact native resume:** run `rake demo` and review Light/Dark and HiDPI
  12/10/1 bars, square button bounds with semicircle plus extension, single
  connected border, rectangular thumb, hover/pressed colors, wheel on
  track/thumb/buttons in both orientations, and hold/page/drag. Record operator results here before marking
  SB-07 visually accepted. Keep the separate SB-04 Xwayland/XCB gate open.

## Completion Criteria

The Scroll_Bar redesign is complete when:

1. every active horizontal/vertical Scroll_Bar has bounded leading/trailing arrow
   regions and one proportional thumb/track model;
2. arrows, track paging, wheel movement, and thumb drag all mutate the same
   Scroll-owned coherent offset through one overflow-safe relative movement contract;
3. no child Button, timer/task, manager, registry, queue, native scrollbar, mutable
   global, or parallel lifetime owner was introduced;
4. DCTR transport is unchanged, LCBS logical ownership remains exact and non-nested across
   callbacks, and EBRA execution boundaries still transfer only existing events/control
   work/immutable render snapshots;
5. extreme, repeated, lifecycle, Theme/scale, debug/release, and native acceptance
   gates pass; and
6. repository documentation records any API cleanup made possible by the project's
   pre-public compatibility freedom.
