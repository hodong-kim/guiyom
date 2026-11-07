# Tooltip Roadmap

## Current Checkpoint

- Status: **TT-03 complete**. Automated correctness/scale/stress, XCB interaction,
  authenticated Linux/FreeBSD unit-test acceptance, Linux current-dependency/C-ABI
  build closure, and the corrected native Theme-demo interaction check are complete.
  TT-01 semantic state and TT-02 Window-owned presentation remain complete. Visual
  styling refinement is explicitly deferred as non-blocking follow-up work.
- TT-03 correctness result: acceptance exposed two presentation defects and one
  hot-path contract gap. Tooltip first measured bounded text with the Window
  height as its vertical constraint, which could collapse preferred height and
  incorrectly accept incomplete content; it now measures the already-bounded
  text with an unbounded vertical constraint and suppresses publication when the
  complete preferred height does not fit. Release compilation also moved null
  source/root admission before the source dereference. Finally, repeated
  same-source motion previously copied the bounded Tooltip snapshot before
  discovering that presentation was unchanged. Widget semantic Tooltip state now
  carries a private 64-bit monotonic revision advanced atomically with actual
  value replacement. Window active state records that revision, so unchanged
  source/revision/geometry/theme/configuration returns before copying text,
  measuring, allocating, replacing the overlay, or scheduling repaint. Revision
  exhaustion fails closed instead of wrapping into ABA reuse.
- Scale/resource/stress result: `Tests.Tooltip_Scale_Stress` deterministically
  covers exact 1,024-byte content, malformed active replacement rollback,
  zero-area suppression, very narrow/short Windows, complete-content suppression
  without truncation, localized Korean/Arabic/Hebrew/emoji text, Light/Dark, and
  100/125/150/175/200 percent scale. A 2,048-Widget dormant-metadata fixture
  confirms Tooltip adds no Window-wide metadata registry or presentation work on
  Theme/empty-target routing; activation stays on the already-routed target and
  Theme reconciliation reuses the one active view. Source inspection confirms the
  Tooltip-specific path walks only the selected source-to-root chain.
- Long-run result: 100,000 unchanged same-source motions generate no new paint
  obligation, preserve one overlay/view, and now take the revision fast path
  before any text copy. A second 100,000-operation replace/retire/reactivate mix
  preserves the same private view. After the 2026-09-24 focus-visible policy made
  left-button activation acquire semantic focus, this fixture now accounts for the
  independent Focus retain explicitly: active pointer+Tooltip+Focus ownership is three
  retains, pointer retirement leaves only the Focus retain, and explicit focus retirement
  returns the source to zero. Tooltip/hover ownership itself remains balanced and
  unchanged. Concurrent stress runs 20,000 caller-side text mutations against
  20,000 pointer routing cycles delivered through the real Session event queue and
  processing-opportunity path, with periodic focus routing. It completes without
  exception/deadlock, converges to one complete committed text value, and returns
  to the independent focus-retain baseline after pointer retirement.
- 2026-09-24 focus-visible native regression repair: an authenticated X11 full run
  exposed `Tests.Tooltip_Xcb` failing after a native left-button press. The press did
  retire the pointer Tooltip, but pointer activation also acquired semantic focus with
  `focus_visible = False`; the native active-focus request could then deliver Window
  `Focus_In`, and the old focus-Tooltip eligibility checked only the `Focus.Context`
  target. That incorrectly republished the clicked Widget's Tooltip as if pointer focus
  were keyboard focus. Focus-triggered Tooltip eligibility now requires both the exact
  semantic focus target and `focus_visible = True`, reusing the existing focus-visible
  state instead of adding an input-modality manager or native-backend special case. A
  deterministic same-target regression proves pointer-hidden focus stays Tooltip-inactive
  while a later keyboard-visible request republishes the focus Tooltip. The repaired full
  debug Xvfb run executes **112 suites / 927 cases / 4,809 assertions**, with **111 suites
  and 4,808 assertions passing**; `Tests.Tooltip_Presentation`,
  `Tests.Tooltip_Scale_Stress`, and `Tests.Tooltip_Xcb` all pass, and the only failure is
  the pre-existing Xvfb-only `Tests.Thread_Stress` native-size prerequisite. The
  maintainer then reran the current debug unit binary in the authenticated native X11
  session: **112/112 suites, 927 cases, and 4,813/4,813 assertions pass**, with zero
  errors, diagnostics failures, or other failures. This closes the native regression
  gate; TT-03 remains complete and only the previously deferred visual-polish work
  remains non-blocking.
- XCB/native-path result: the 2026-09-14 authenticated Debian run exposed three
  failures that also reproduced on FreeBSD X11. Two were stale regressions after
  the 2026-09-13 Window-retirement repair: an already-issued Window call lease must
  keep logical state `Alive` until its final release, and terminal destroy authority
  may remain durably pending before command transfer. The third was in the Tooltip
  fixture itself: it mutated backend-owned `Event_Staging` from the test task while
  the live XCB backend task was another writer, assumed that bootstrap scale state
  was an issued Surface observation, treated logical coordinates as native pixels,
  and allowed pending root layout to overwrite its transparency geometry. The
  repaired `Tests.Tooltip_Xcb` sends synthetic pointer observations through the
  existing Session -> Display control-command boundary so XCB staging remains
  single-owner. When a real Surface observation already exists it is preserved; a
  headless fixture primes the same production ConfigureNotify path on the backend
  task only when the observation is absent. Logical pointer targets are converted
  with the issued Surface scale before the production XCB physical-to-logical
  normalization runs. The transparency stage explicitly separates completed
  layout/paint work before placing the underlying Widget. The resulting path still
  exercises Session queue delivery, real Window hit testing, disabled-source
  explanation, Tooltip-overlay pointer transparency, and pointer-press retirement.
  The Theme demo contains `Tooltip Target`, a disabled Tooltip example, and a
  focusable Text Field Tooltip for hover, keyboard-focus, disabled-explanation,
  Light/Dark, anchoring, and layout/focus non-interference review.
- Automated validation on the current source: debug and release
  `guiyom_tests.gpr` builds pass warning-as-error through Compile/Bind/Link. The
  repaired Tooltip XCB target passes 100/100 consecutive runs under one Xvfb
  server. A same-process `Tests.Session` isolation run passes 20/20 suites, 500
  cases, and 1,480/1,480 assertions after one earlier full-suite Xvfb run observed
  a non-repeating XCB connection error. Clean debug and release full Xvfb runs
  each execute **105 suites / 769 cases / 3,966 assertions**, with 104 suites and
  3,965 assertions passing; the sole failure in each profile is the pre-existing
  Xvfb-only `Tests.Thread_Stress` native-size observation prerequisite.
  `Tests.Theme_Window`, `Tests.Tooltip_Xcb`, and `Tests.Window_Control_Races` all
  pass in both profiles. Diagnostics failures remain zero. The earlier no-display
  and SDK/C-ABI evidence remains valid; this repair adds no public Ada or C API.
- Authenticated desktop result: on 2026-09-14 the maintainer reran the current
  debug unit-test binary in Linux Wayland and FreeBSD native desktop sessions.
  Linux completed **105/105 suites, 770 cases, 3,972/3,972 assertions**, with zero
  errors, diagnostics failures, or other failures. FreeBSD completed **105/105
  suites, 769 cases, 3,970/3,970 assertions**, likewise with zero errors,
  diagnostics failures, or other failures. This closes the real-session unit-test
  gate that originally exposed the stale lifecycle expectations and Tooltip XCB
  fixture defect. Native Theme-demo review then confirmed the keyboard-focus Tooltip
  on `Focus this Text Field`, but did not close the full visual gate: `Tooltip Target`
  was not discoverable in the original four-button row, and hovering the visible
  disabled label produced no Tooltip. Source/layout review showed the row can enter
  forced compression while Button labels retain preferred width, so visible label
  pixels can extend outside the actual child hit rectangle. The demo now places
  `Tooltip Target` and `Disabled Tooltip` alone on a dedicated QA row with an
  explicit instruction label. This is a demo/acceptance-layout repair, not a new
  Tooltip runtime authority. The corrected native rerun then confirmed pointer
  Tooltip presentation on both dedicated buttons, while the previously confirmed
  `Focus this Text Field` path continued to present the keyboard-focus Tooltip.
  The maintainer accepted the current feature as functionally usable and deferred
  color, shape, and related visual refinement to a later non-blocking polish pass.
- C-ABI/dependency result: Tooltip adds no C source/header/API symbol. On 2026-09-14
  the maintainer ran current-source Debian 13 builds from an authenticated GNOME
  Wayland session. Debug/release warning-as-error `test-build` and `demo-build` all
  completed, and debug `rake verify-c-api-abi` successfully linked relocatable
  `libguiyom.so` with the intentional `-Wl,-z,defs` policy. That run also exposed a
  Guiyom dependency-preparation gap after Clair began publishing generated
  `clair-config.h` as a core SAL interface: Guiyom prepared the Clair ABI probe
  outputs but did not ensure that separate generated header. `prepare-build` now
  calls Clair's canonical `generate-config` task only when the native target header
  is missing; cross builds remain fail-closed and must pre-provision target Clair
  artifacts. A simultaneous destructive Clair artifact-transaction test initially
  deleted `build/gen/<target>` between generation and GPR evaluation; rerunning after
  that independent test completed passed, so that collision is recorded as external
  build-artifact concurrency rather than a Tooltip/runtime defect. The previously
  recorded FreeBSD `environ` shared-link problem remains a separate target-specific
  Clair closure issue and is not weakened or hidden by the Linux result.
- Exact Tooltip-local resume: none. TT-03 is complete. Global work selection remains
  with the portfolio index. If a later visual-polish pass exposes an actual interaction
  or legibility defect, reopen only
  that concrete issue rather than weakening the disabled-widget or ownership
  contracts. Keep the FreeBSD Clair C-ABI issue separately owned by Clair.
- Portfolio priority: Tooltip is no longer an active prerequisite. The deferred
  visual-polish item below may be scheduled independently of functional work.

## Goal

Provide a backend-neutral short textual Tooltip for ordinary Guiyom Widgets
without creating a second popup authority, tooltip manager, global registry,
per-Widget task/timer, native-window abstraction, or parallel lifetime model.

The minimum feature allows an application to associate short UTF-8 explanatory
text with a Widget. Guiyom presents that text as a non-interactive transient
Window overlay when the source becomes the current pointer target or keyboard
focus target. Tooltip presentation never changes ordinary layout, focus,
activation, or pointer ownership.

This first slice is deliberately a textual Tooltip, not a Popover. Interactive
content, arbitrary child Widgets, actions, menus, images, and persistent help
surfaces are outside this contract.

## Minimum-Sufficient Design Decision

The design applies `architecture/architecture-principles.md` directly:

- extend the existing Widget logical-state owner and Window presentation owner
  before adding any abstraction;
- add no `Tooltip_Manager`, registry, scheduler, queue, worker, global state, or
  hidden current Window/Session;
- add no public `Tooltip` Widget type or Tooltip handle;
- store no Window-wide table mapping Widgets to tooltip content;
- allocate no tooltip content storage for Widgets that have no tooltip;
- keep at most one active Tooltip presentation and one active-source liveness
  retain per Window;
- lazily create at most one private Tooltip presentation Widget per Window and
  reuse it instead of allocating/destroying a Widget on every hover transition;
- use the existing `Guiyom.Widget.Window.Presentation`/Window implementation
  authority for hosted overlays rather than creating a second popup owner;
- use ordinary Widget/Window LCBS state, snapshot/render, Theme, and EBRA execution
  boundaries; and
- defer every capability that is not required for the textual non-interactive
  Tooltip goal.

The private presentation object may be a Widget because that reuses established
Theme, Typography, measurement, snapshot, rendering, scale, and lifetime
machinery. It is an implementation detail only. If it can remain local to the
existing Window implementation/presentation units, no new package is created.
A new internal package is justified only if Ada compilation/dependency structure
requires one; reuse alone is not justification for a new public abstraction.

## Semantic State And Public Surface

Tooltip content is generic Widget logical state because the meaning belongs to
the source Widget rather than to a particular renderer, backend, or Window
system.

The first public surface is one class-wide, non-virtual semantic operation on
`Guiyom.Widget` equivalent to:

```text
set_tooltip_text (Widget, UTF-8 text)
```

Exact Ada naming and failure syntax shall follow the existing Widget public API
conventions; Tooltip does not introduce a new result hierarchy solely for this
operation. Empty text removes the tooltip. No public getter is required by the
first consumer. Internal Window routing may use a private bounded snapshot
operation.

The first contract accepts at most **1,024 UTF-8 bytes** of tooltip text. The
limit is a resource/scope bound, not a truncation threshold. Malformed UTF-8 or
text above the bound is rejected before logical publication and the previous
value remains unchanged. Tooltip is for short explanatory text; applications
requiring larger or essential content use persistent labels, a Popover, Dialog,
or another deliberate surface.

The private representation shall not reserve a 1,024-byte buffer in every
Widget. A Widget without Tooltip text has no Tooltip heap allocation. Candidate
owned text is prepared and validated before LCBS acquisition; publication swaps
one private optional value under the existing effective Widget LCBS boundary. Old
owned storage is released only after it is no longer authoritative and without
performing physical deallocation while an owner lock is held.

A Tooltip is not an accessible-name substitute. An icon-only interactive control
continues to require an accessible name independently of Tooltip presentation.

## Window-Owned Active State

A Window owns the transient presentation because it already owns pointer/focus
routing, Theme observation, hosted overlay authority, and the presentation
boundary. No source Widget owns a popup/overlay identifier.

Per Window, the Tooltip path adds only bounded active state:

- zero or one active source Widget storage retain;
- the trigger kind needed to distinguish pointer from keyboard-focus presentation;
- one copied bounded text value plus source geometry/anchor facts needed for the
  current presentation; and
- zero or one lazily-created private Tooltip presentation Widget.

A long-lived raw Widget pointer is forbidden. While an active source address is
stored, Window state owns the matching Widget liveness retain required by
`widget-lifecycle.md`. Replacement obtains the new valid retain before committing
new active state. The old retain is detached from active state exactly once and
released after the protecting boundary is left so reclamation cannot occur under
an owner lock.

The private Tooltip Widget is Window-owned overlay storage. It is:

- non-focusable;
- deliberately hit-test disabled / pointer-transparent;
- absent from ordinary parent-container measurement and arrangement;
- excluded from ordinary focus traversal;
- unable to capture pointer or keyboard input; and
- finalized through the existing Window/Widget ownership and reclamation rules.

The active presentation holds a copied bounded text value; render/snapshot work
never borrows mutable text from the source Widget across a boundary.

## Trigger And Retirement Semantics

Tooltip activation is derived from existing Window routing facts. It does not
add event filters to every concrete Widget.

The first slice uses these deterministic rules:

1. A pointer target transition to a visible, hit-test-participating Widget with
   non-empty Tooltip text may publish that Widget's Tooltip immediately.
2. Pointer target identity is observed by Window routing before ordinary
   per-Widget enabled-state input admission. Therefore a disabled but visible,
   pointer-opaque Widget may still expose explanatory Tooltip text without
   receiving activation input.
3. `Focus_In` may publish a focus Tooltip only for the exact semantic focus target
   whose `focus_visible` state is true, and only when no pointer-triggered Tooltip is
   active. Pointer-acquired semantic focus is therefore not treated as keyboard focus.
4. Pointer activity that leaves/replaces the active pointer source retires that
   Tooltip. Pointer activity also retires a focus-triggered Tooltip before normal
   pointer interaction continues; no input-modality registry is added.
5. A pointer press, key activation, Window deactivation, interactive popup/modal
   publication, source hide/detach/reparent/destroy, or Window retirement retires
   the active Tooltip before incompatible interaction/presentation continues.
6. Repeated pointer motion inside the same active source with unchanged Tooltip
   content is a strict presentation no-op: no text copy, layout rebuild,
   allocation, overlay replacement, or redraw request is generated.
7. Changing/removing Tooltip text on the active source updates or retires the
   active presentation through the existing owning Window/root endpoint after the
   Widget logical mutation commits. No borrowed source storage is retained for
   that refresh.

The first slice has **no hover dwell timer, auto-dismiss timer, fade animation,
or pointer-following motion**. Immediate presentation is a minimum implementation
choice, not a permanent UI-policy claim. If native review later demonstrates that
hover dwell is required, that requirement reopens a bounded temporal-design slice.
It must reuse or narrowly extend the existing Session processing-opportunity
machinery and may not introduce one timer/task per Widget or make
`Session.Event_Source`/a host main loop the owner of GUI authority.

Touch long-press Tooltip activation is deferred until a concrete touch consumer
requires a gesture contract.

## Placement And Presentation

Tooltip is a hosted Widget overlay, not a native popup Window or independent
Presentation Surface. It inherits the hosting Window Theme, Typography Layout
Factory, logical scale, render-resource ownership, snapshot path, and clipping
boundary.

Placement is constant-work in logical coordinates:

1. use the coherent source Widget geometry as the stable anchor rather than
   following pointer motion;
2. measure the bounded Tooltip content with a private initial wrap cap of at most
   320 logical units and no unbounded text/layout loop;
3. prefer a position below the source with a small existing-theme spacing value;
4. if it does not fit vertically, try the corresponding position above; and
5. clamp the final rectangle to the hosting Window presentation bounds using the
   existing overlay/popup placement authority.

The 320-logical-unit cap is an implementation-local first-slice bound, not a new
Theme field or public contract. If the Window is narrower, the available Window
width is the effective cap and text wraps within it. A non-positive available
presentation area yields no visible Tooltip rather than invalid geometry. If the
complete bounded text still cannot fit within the available Window presentation
height, the first slice suppresses Tooltip publication instead of clipping,
ellipsizing, truncating, or adding an interactive scrollbar. This is a normal
size-limited presentation outcome, not successful partial presentation.

The initial implementation reuses existing Theme Palette, Typography, padding,
border, and radius semantics. It does not add Tooltip-specific Palette or Metrics
fields merely for visual customization. If Light/Dark native acceptance proves
that existing semantic roles cannot provide legible Tooltip presentation without
misusing their meaning, open one narrow Theme follow-up based on that evidence
rather than hard-coding backend colors.

Tooltip presentation must not move the source Widget, alter ordinary layout,
obscure the source by choice when the above/below alternatives fit, or create a
new native surface. It emits only bounded ordinary render commands and creates no
unbounded effect or per-frame allocation loop.

## DCTR / LCBS / EBRA Conformance

### DCTR — Display command transport robustness

Tooltip content and active-source changes are GUI logical state, not a new
Display-control command class. Tooltip invalidation, snapshot publication,
rendering, command transport, saturation handling, and reconciliation use the
existing Window/Display path. No Tooltip-specific queue, retry state, recovery
snapshot, or Display command is introduced.

If ordinary presentation work cannot enter a bounded transport path, the existing
Window paint obligation and DCTR recovery/reconciliation ownership remain
responsible. Tooltip does not become a second recovery owner.

### LCBS — GUI logical-state synchronization

Source Tooltip text is authoritative Widget logical state under the existing
effective Widget LCBS boundary. Active Tooltip selection/presentation state is
Window logical state under the existing effective Window LCBS boundary.

Pointer/focus routing uses the target already validated and pinned by the current
routing/dispatch path. Tooltip observation and active-state commit shall not walk
parent chains to rediscover a lock target. Candidate text validation/allocation
occurs before LCBS acquisition. Under LCBS, activation performs only bounded state
validation, at most a 1,024-byte copy, retain/state replacement, and dirty-state
publication. Typography/provider/native calls and physical deallocation do not
run while LCBS is held.

Detach, reparent, finalization, and Window retirement close Tooltip admission and
retire the active-source retain through the existing transient-interaction and
Widget/Window lifecycle paths. A Tooltip-specific lifetime graph is prohibited.

### EBRA — Session / Display execution-boundary architecture

Tooltip routing runs at ordinary input/focus processing opportunities regardless
of which host loop supplied the opportunity. It does not require ownership by a
particular main loop, UI thread, `Clair.Event_Loop.Context`, or
`Session.Event_Source`.

The private Tooltip Widget contributes only ordinary immutable snapshot/render
state. Renderer and Display execution boundaries consume that state exactly as
for other Widgets. No foreign callback or native operation becomes GUI logical
state authority, and no mutable Widget graph crosses the Session/Display
boundary.

## Performance, Scale, And Resource Bounds

The first implementation must preserve these bounds under long-running and
hostile interaction:

- Tooltip metadata adds no heap allocation to a Widget until non-empty text is
  configured.
- Tooltip text is at most 1,024 UTF-8 bytes per configured Widget.
- One Window owns at most one active source retain and one lazily-created private
  Tooltip Widget.
- Repeated motion over an unchanged source is O(1) with no allocation and no
  redraw request.
- Source replacement performs bounded O(text length) work with text length capped
  at 1,024 bytes and constant-count placement candidates.
- No Widget-tree scan, Session-wide registry scan, Provider lookup, native I/O,
  blocking call, queue growth, retry loop, timer, or background task is added to
  the hover hot path.
- A Theme/scale change reuses normal overlay invalidation; it does not visit all
  Widgets that merely have dormant Tooltip text.
- Window/source teardown cannot leave a liveness retain, overlay ownership,
  layout resource, or deferred Tooltip operation behind.

No wall-clock latency target is frozen without measurement. Structural bounds and
absence of unbounded growth are completion requirements.

## Failure And Reliability Contract

Common classification remains owned by `architecture/failure-model.md`.
Tooltip adds no exception-swallowing fallback.

- Invalid UTF-8, excessive text, stale/destroying source state, and wrong-owner
  use fail before Tooltip logical publication according to the owning public or
  internal contract.
- Allocation failure while preparing new source text leaves the old semantic
  Tooltip value committed.
- Failure while lazily constructing the private Tooltip Widget publishes no
  active Tooltip and releases every temporary retain/resource exactly once. It
  does not impair source Widget activation or focus.
- An internal impossible ownership/lifecycle state remains an internal contract
  violation; it is not converted into "no tooltip" success.
- External rendering/provider failure remains owned and diagnosed by the existing
  presentation/render failure domain. Tooltip creates no independent polling or
  retry owner.
- Replacement never leaves the previous source's text displayed under a newly
  committed source identity.
- Window shutdown and source finalization remain resumable under their existing
  contracts; Tooltip cleanup cannot make either lifecycle depend on another
  processing loop continuing forever.

## TT-01. Semantic State And Bounded API — COMPLETE

Implement only the generic Widget semantic state and its deterministic tests.

Required work:

- add the optional privately-owned Tooltip text state to the base Widget without
  a fixed 1,024-byte per-Widget buffer;
- add the minimal class-wide public setter, with empty-string removal;
- validate UTF-8 and the 1,024-byte bound before publication;
- provide the smallest repository-internal bounded snapshot needed by Window
  routing;
- preserve strong exception safety, equality/no-change behavior where applicable,
  lifecycle admission, and LCBS boundary rules; and
- do not add C API, Tooltip Widget type, timer, Window registry, or presentation
  behavior in this phase.

TT-01 closes when warning-as-error builds and deterministic tests prove set,
replace, clear, invalid UTF-8, over-bound rejection, allocation-failure rollback,
concurrent mutation serialization, stale/destroying rejection, and zero Tooltip
heap allocation for Widgets that never configure text.

Completion evidence on 2026-09-13 is recorded in `Current Checkpoint`. The
production implementation adds no presentation behavior, C API, manager,
registry, timer, task, queue, native surface, or Tooltip-specific Theme state.
The next Tooltip implementation boundary is TT-02.

## TT-02. Window-Owned Transient Presentation

Add the single Window-owned transient presentation path.

Required work:

- integrate Tooltip source observation with the existing pointer hit result and
  Window focus authority rather than adding per-control event adapters;
- support disabled pointer-opaque source explanation without reopening disabled
  activation admission;
- add exactly one active-source retain/state slot per Window;
- lazily create/reuse at most one private non-focusable, hit-test-disabled Tooltip
  Widget per Window;
- publish/retire it through the existing Window presentation/overlay authority;
- implement constant-count logical placement and bounded wrapping;
- suppress Tooltip presentation while an interactive popup/modal presentation
  owns the transient interaction surface;
- retire on all source/Window lifecycle and incompatible-interaction transitions
  listed above; and
- update active content after source Tooltip mutation without borrowed storage or
  same-source pointer-motion churn.

TT-02 closes when deterministic tests cover pointer/focus activation, pointer
precedence, disabled source behavior, same-source no-op motion, source replacement,
press/key retirement, active text replacement/removal, popup suppression,
hide/detach/reparent/destroy races, Window retirement, Theme/scale change, and
lazy-construction fault rollback.

## TT-03. Scale, Stress, SDK, And Native Acceptance

Validation must demonstrate the architecture rather than only preferred visual
output.

Required gates:

- debug and release warning-as-error test/demo builds;
- Ada SDK interface verification, proving only the intended Widget semantic API is
  public and the presentation implementation remains private;
- C ABI verification with **no new C Tooltip symbols** in this slice;
- deterministic large-tree coverage proving dormant Tooltip metadata causes no
  Window-wide scan on pointer motion or Theme change;
- at least 100,000 repeated same-source motion/replace/retire transitions with
  tester-visible active-source retain balance and at most one private Tooltip
  Widget per Window;
- concurrent caller mutation versus Session pointer/focus routing stress, with no
  stale text, leaked retain, deadlock, or lock-order inversion;
- exact 1,024-byte, malformed UTF-8, zero-area Window, very narrow/short Window,
  complete-content suppression without truncation, long localized text,
  bidirectional text, and fallback-font cases;
- Light/Dark and 100/125/150/175/200 percent scale checks;
- Xvfb/native-XCB regression for real hit testing and pointer transparency;
- maintained Wayland native or equivalent authorized real-compositor acceptance
  when available, without making it a prerequisite for backend-neutral unit
  correctness; and
- native visual review confirming stable anchor placement, legibility, popup
  suppression, keyboard-focus presentation, and absence of layout/focus changes.

If testing exposes a defect in common overlay ownership, Widget lifecycle, LCBS
admission, or EBRA processing opportunities, repair that existing owner rather than
adding Tooltip-local parallel authority.

Current TT-03 evidence is summarized in `Current Checkpoint`. Automated structural,
resource, concurrency, boundary-text, Theme, scale, Xvfb XCB, authenticated
Linux/FreeBSD unit-test, and corrected native Theme-demo interaction gates are
satisfied. TT-03 is complete.

## Completion Criteria

Tooltip is complete for the first slice when all of the following are true:

1. applications can attach/remove bounded textual Tooltip semantics to an
   arbitrary Widget through the minimal Ada surface;
2. one Window can present at most one private non-interactive Tooltip overlay from
   pointer or keyboard focus without changing ordinary layout/input/focus;
3. source and Window replacement/destruction cannot leak or use stale storage;
4. no timer/task/queue/manager/registry/native popup/C ABI/Tooltip-specific Theme
   contract was added without evidence;
5. DCTR uses only the existing presentation/transport recovery path, LCBS owns all
   logical mutation under the existing cached boundaries, and EBRA remains
   processing-loop independent;
6. resource and per-opportunity work bounds hold under the TT-03 stress/fault
   gates; and
7. native visual/interaction acceptance confirms the textual feature is usable in
   both Light and Dark themes at supported scales.

## Follow-up Visual Polish — non-blocking

The 2026-09-14 native demo acceptance confirmed that Tooltip presentation works for
the dedicated pointer targets and the keyboard-focus Text Field. The maintainer also
noted that the current appearance has substantial room for refinement. A later visual
design pass may revisit color/contrast, background and border shape, corner treatment,
padding/spacing, typography, shadow/relief, and related presentation details. This is
not a TT-03 correctness or architecture blocker. Any polish must continue to reuse the
existing Window-owned overlay, Theme, rendering, and input/lifetime authorities rather
than adding Tooltip-specific managers, native surfaces, mutable globals, or parallel
state. Reopen correctness work only if the polish review exposes a concrete usability,
hit-testing, focus, lifecycle, or legibility defect.

## Explicitly Deferred Until Concrete Demand

The following are not part of the first Tooltip feature:

- hover dwell delay, auto-dismiss timeout, fade/slide animation, or pointer-follow;
- per-Widget or per-Tooltip timers/tasks;
- rich text/markup, icons, images, actions, arbitrary Widget content, or
  interactive Tooltip controls;
- a public `Tooltip` object, handle, manager, provider, registry, or protocol
  package;
- Tooltip-specific native Windows/surfaces or use of OS-native tooltip APIs;
- Tooltip-specific Theme Palette/Metrics fields before native evidence requires
  distinct semantic roles;
- touch long-press gesture activation;
- cross-Window/screen placement or escape outside the hosting Window;
- public C Tooltip API without a concrete C consumer; and
- accessibility-bridge implementation beyond preserving Tooltip text as semantic
  Widget metadata and retaining the independent accessible-name requirement.

Interactive explanatory content is a Popover requirement, not a reason to widen
Tooltip into a general transient-surface framework.
