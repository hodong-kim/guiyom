# Scroll Area Roadmap

## Current Checkpoint

**2026-11-02 bounded track-side composition follow-up:** construction forwards
independent horizontal/vertical track-rail paint choices to the existing bars.
Both rails remain the default; About opts in only for its framed vertical bar.
No allocation, spacing, axis, visibility, lease or cleanup ownership changes.
[Common border](common-widget-border.md#current-checkpoint) owns the active
implementation/validation checkpoint; DD remains paused.

**Qualified descendant reveal:** the implemented own-viewport offset contract
belongs to [Layout](../architecture/layout-model.md#scroll_area-composition-current-implementation).
Standalone menu composition follows the
[popup support profiles](../architecture/window-size-control.md#supported-popup-profiles);
this does not complete unrelated DD-08 or physical/native Scroll acceptance.

**2026-10-17 SA-02 explicit observer close and Session GC ownership —
FreeBSD and native Linux/macOS Debug/Release GREEN.**

The earlier automatic last-reference observer cleanup is superseded by explicit
`close_observers` under a surviving Context/value owner. Completed close requires
all fixed observer slots and in-flight tickets to settle; Pending or an exact
retained fault requires the existing owner to remain alive until settlement.
List_View/Scroll_Viewport close their owned
Contexts through existing Widget resource readiness. Scroll_Bar settles only its
own borrowed subscription and lease. Surviving value leases retain standalone
Scroll values and movement. Final value release performs no uncertain observer
cleanup. Notification tickets and live holds record consumption before fallible
tails, preserve the first error and never replay a consumed release.

The same ownership audit repaired all three existing Widget GC enqueue callers.
Queue append publishes an exact by-reference transfer receipt. Session now owns
pending, processing and current batch obligations durably; an exception cannot
discard unvisited entries. A current consumed tail remains outstanding work until
it returns, and nested drains reject while the active drain owns that slot.
Unconsumed faults remain sticky under the existing owner; production maintenance
errors retain the existing Session quarantine policy. An exceptional raw
destroy/release pointer is not an ownership or retry receipt.

Valid RED evidence separately reproduced missing owned-Context close, duplicate
notification settlement replacing the original reclaim error, and loss of two
unvisited GC batch holds after an accepted first requeue. Final focused Scroll
validation passes 32 cases / 505 assertions. The deterministic regressions also
cover paused notification/detach, Retired reattach rejection, pre/post queue
transfer, local reservation failure, consumed physical-reclaim failure, active-tail
quiescence/reentry, initial-destroy late transfer and exactly-once final reclaim.

Final full `rake test` results, each in both Debug and Release:
- FreeBSD owned authenticated Xvfb: 122 suites, 1,315 cases, 103,633 assertions.
- Linux native Wayland: 121 suites, 1,311 cases, 103,179 assertions.
- Linux native XWayland: 121 suites, 1,308 cases, 103,147 assertions.
- macOS native: 104 suites, 1,174 cases, 102,120 assertions.

All recorded Ada SDK, Theme, C ABI/static smoke, Ada shared smoke, demo and
repeat-cadence stress gates pass; FreeBSD also passes the recorded systray gates.
Every owned validation process is terminal. The FreeBSD runs intentionally include
the unchanged 19-path Form WIP; native runs use matching 851-file isolated trees
without Form. All 29 unit source/test/demo files match across those trees. Exact
Clair HEAD/worktree and consumed-input hashes are recorded per run; the final
consumed-input sets stay stable within each run, without assuming identical
dependency commits across hosts. Evidence and preserved failed development
attempts: `build/tmp/scroll-observer-20261017/final-validation.json`, the referenced
campaign/native receipts and logs, and the two hash-verified overlay manifests.

**Exact next action:** integrate the selected explicit preparation, revalidation
and publication contract owned by
[DD-08](default-ui-density.md#current-checkpoint). The maintainer approved that
choice on 2026-10-18; earlier "separately approved" wording was not the evidence
for this selection. Integration must cover owner-bound Scroll publication,
immutable captured custom inputs and common attachment/admission without
accepting Form by implication. This settlement unit does not complete that
migration. Physical Light/Dark/HiDPI/input observation,
longer RSS pressure, Windows and independent portfolio gates remain open. Current
normative ownership is in
[Widget lifecycle](../widget-lifecycle.md#61-scroll-observer-ownership).

**2026-10-14 SA-04 active-hide pointer capture repair — FreeBSD Debug/Release GREEN, physical native gates OPEN.**

The two-axis Window-routed Scroll_Area regression reproduces a retained ancestor capture after hiding an active thumb drag; RED Xvfb records are in build/tmp/scroll-area-sa04/debug{,2}.log. Widget.set_visible(false) now drains exact captured-child links inside the hidden subtree and shared-LCBS ancestor capture routes, clears each unique ownership pointer before releasing its Widget retain outside this helper's lock, and invalidates ancestor input authority. No new global, queue, manager or cross-boundary lock acquisition is introduced. The regression verifies viewport/bar wheel (line and logical distance), arrow repeat, page press, thumb drag and conceal/reveal on both axes. The first Debug Xvfb run after the ancestor fix passes 121 suites, 1,278 cases, 102,822 assertions. The final exact descendant/ancestor route cleanup passes matching-source FreeBSD Debug and Release Xvfb rake test: 121/121 suites, 1,278 cases, 102,822/102,822 assertions, zero errors/diagnostics/failures per profile. Both profiles also pass verify-ada-sdk-interface, verify-theme-boundaries, verify-c-api-abi, c-smoke, ada-shared-smoke and demo-build. Logs: build/tmp/scroll-area-sa04/{debug,release}-final.log and per-profile gate logs.

**Exact next action:** SA-04 real desktop wheel, arrow hold/page, thumb drag, active-hide and Light/Dark/HiDPI observation, then available Xwayland/Wayland/Cocoa/Windows operator gates and longer RSS/resource-pressure measurement. Synthetic Window-root tests and Xvfb regressions do not constitute physical/native interaction acceptance.

**2026-10-13 SA-04 Window pointer capture hiding regression — RED, repair OPEN.**

A new two-axis, Window-routed Scroll_Area wheel/arrow-hold/track-page/thumb-drag
integration scenario was added to `Tests.Scroll_Area` (synthetic Guiyom input
through a real Reference Runtime Session and Window root). Warning-as-error
Debug `rake test-build` passes. Isolated FreeBSD Xvfb Debug `rake test`
reproduces a concrete defect at suite 78/121: after a thumb is pressed and
`Scroll_Area` hides its bar with `Never`, `Scroll_Bar` correctly retires local
repeat/pointer state, but the Window root still retains its captured-widget
reference. RED output: `build/tmp/scroll-area-sa04/debug.log` and
`build/tmp/scroll-area-sa04/debug2.log`. No production changes are made or
GREEN claimed. Earlier low-level Scroll_Bar tests did not cover this
composite/Window ancestor capture retirement. The failure is not evidence
that Xvfb simulated physical input; desktop/real native acceptance remains open.

**Exact next action:** trace `Widget.set_visible_locked`,
`invalidate_pointer_subtree_locked`, retained ancestor `captured_widget` route
and `Window` input-capture settlement. Add a bounded, LCBS-safe exact ancestor
capture release without synchronous descendant-to-ancestor lock inversion;
validate hide, sibling routing, repeat and drag, then run Debug/Release full
and six consumer/API gates. Preserve both-axis RED coverage and root-owned
capture obligations. Do not suppress the assertion or claim SA-04 complete.

**2026-10-13 SA-03 no-fixed-point candidate failure — FreeBSD Debug/Release GREEN.**

A permanent regression in `Tests.Scroll_Area` uses a width-sensitive ordinary
content Widget whose preferred height drops at a narrow breakpoint. With
horizontal bar visibility `Never`, vertical `Automatic`, and a fixed
gutter, none of the four deterministic candidate pairs matches its
own overflow facts. The test asserts exactly four candidate measures,
the original `Constraint_Error` message, no content Arrange, and preservation
of the last committed Area/Viewport/Bar/content geometry and Scroll
snapshot/offset. The real Window pending-layout owner retains its failed
obligation. Reverting to short content recovers with bounded subsequent
layout opportunities: bar visibility hides, offset clamps to zero and
pending layout drains. A newer invalidation from bar visibility is retained,
not falsely declared an incomplete recovery.

The initial test iteration exposed a **test expectation error**: the Window
may queue another valid layout opportunity when hiding a bar; its pending
flag need not clear after the first successful pass. The test now settles
at most four additional opportunities and requires eventual quiescence.
No production Widget, Scroll Area, Scroll Context, native backend or public
API changed. FreeBSD Debug and Release isolated Xvfb `rake test` each
pass 121/121 suites, 1,277 cases, 102,784/102,784 assertions; zero failed
diagnostics/errors, exit 0. Evidence:
`build/tmp/scroll-area-sa03/{debug,release}-final.log`.
Both profiles additionally pass verify-ada-sdk-interface,
verify-theme-boundaries, verify-c-api-abi, c-smoke, ada-shared-smoke
and demo-build. Individual logs use
`build/tmp/scroll-area-sa03/{debug,release}-<gate>.log`.
The initial RED-style exploratory failures are in `debug.log`,
`debug2.log`, `debug3.log`; they were test-fixture/expectation corrections,
not reproduced product failures.

**Exact next SA action:** SA-04 native wheel/hold/drag, other-platform and
physical desktop acceptance. Longer-duration resource-pressure/RSS remains
open. The AD-11c portfolio gate remains independent.

**2026-10-13 SA-02 independent-Session sustained stress: FreeBSD Debug/Release GREEN.**

The Scroll_Area suite now exercises two independent Reference Runtime/Session
owners and long-lived Window roots, 512 mixed short/large content lifetimes per
Session, and one surviving-peer lifetime after the other Session closes.
Each lifetime switches both-axis visibility policies, arranges content, checks
the exact two Viewport and one-per-Bar observer retains, retains horizontal
and vertical Context leases across Viewport/Bar teardown, validates clamped
post-teardown movement, then releases those leases. Content finalization is
exactly once per lifetime. The existing Session Widget GC returns to its
per-Session baseline within 32 bounded cleanup opportunities each cycle.
No production source or new lifetime authority changed.

Matching FreeBSD Debug and Release Xvfb rake test each pass 121/121 suites,
1,276 cases, 102,777/102,777 assertions, zero errors/failures/diagnostics,
exit 0. Both profiles also pass verify-ada-sdk-interface,
verify-theme-boundaries, verify-c-api-abi, c-smoke, ada-shared-smoke and
demo-build, with individual logs under build/tmp/scroll-area-soak/.
Observed test totals: A=512, B=513 lifetimes, peak pending GC=5/5,
end GC delta=0/0, elapsed 0.8324 s Debug and 0.7121 s Release.
Evidence: build/tmp/scroll-area-soak/{debug,release}.log. This does not measure process
RSS or prove separate physical reclaim callbacks/overnight reliability.

Exact next step: SA-03 unstable four-candidate layout without speculative
Scroll geometry; then SA-04 native wheel/hold/drag and platform input gates.
Longer duration and process RSS/high-water pressure measurements remain open.
AD-11c remains independent.

Status: **2026-10-13 Ada/C and About consumer integrated;
SA-02 ownership/retirement/cleanup, last-Scroll-lease failure and
bounded two-Session 512-lifetime stress GREEN FreeBSD Debug/Release;
long-duration resource pressure, native input and other platforms OPEN**.

The initial concrete demand was to replace repeated application-side composition
of `Scroll_Viewport`, separately bound `Scroll_Bar` widgets, and ordinary Layout
containers. The About License page now uses the high-level
`Guiyom.Widget.Scroll_Area` ordinary child-Widget scrolling container;
the Demo's About action exercises that same composition. The original
manually assembled License page showed a scrollbar even for short
content; this limitation is now resolved. `Scroll_Viewport` remains
the low-level, separately usable owner of two `Scroll.Context`
instances, while `Scroll_Bar` remains independently usable.
No general `Viewport` base class, second Scroll owner, or
virtualization framework is required.

**Implementation order:** SA-01 contract/RED tests; SA-02 minimum composition and
ownership; SA-03 deterministic per-axis automatic scrollbar layout; SA-04 public
API, consumers and full/native acceptance. SA-03's candidate selection
requires proof that Widget Measure can precede the one committed Arrange
without mutating Scroll.Context geometry.
Deterministic GREEN fixtures exist; pre-implementation RED evidence was not
captured, so later defect repairs retain an explicit regression-first gate.

**Exact next action:** test SA-03 no-fixed-point four-candidate layout
failure with preserved committed Scroll state. The bounded two-Session
512-lifetime resource-pressure gate now passes, but process RSS
measurements and longer duration remain open. Continue native
wheel/hold/drag input and other-platform acceptance afterward.
Other platforms, physical desktop and independent AD-11c remain open.

The global portfolio's AD-11c acceptance gate remains independent; activating
this roadmap does not silently complete or replace it.

**2026-10-13 SA-02 Scroll observer last-reference failure — FreeBSD
Debug/Release GREEN; multi-Session sustained soak OPEN.**

The resource-release audit traced the actual private
`Scroll.Context`/`Context_Lease` shared-state owner,
`Scroll_Bar.on_destroying` observer detach, and the automatic
controlled lease finalizer. All own bounded Scroll-local reference
counts and observer slots; there is no native, vendor or external
allocator release contract at the Scroll-Bar handoff. **One concrete
late-failure gap was reproduced** at the final Scroll-state release,
which invokes the independently fallible Widget retain-return path.

Regression-first Debug `Tests.Scroll_Contract` RED at suite 79/121
(`build/tmp/scroll-state-final-release-red.log`): one test-owned
observer raised `Program_Error` from the existing Widget storage
reclaim hook after its logical reclaim boundary. The original
`release_state` exited before releasing the second known observer.
A first fix that continued all releases exposed an additional Ada
by-copy `in out Shared_State_Access` edge: raising after assigning
the formal `null` need not copy that change back, so the controlled
lease finalizer observed a stale state and raised again.

The final fix uses only the existing maximum-64 observer scratch
batch. `release_state` attempts every independent known observer
return, records the **first** failure, and returns a status normally.
The calling Context/Lease finalizer or explicit `release` re-raises
the original error **after** the owned state access has been
successfully cleared. An uncertain Widget reclaim is not retried;
the injected test Widget remains a terminal failed-reclaim fixture
while the independent healthy Widget is reclaimed exactly once.
The test also repeats the explicit lease release after failure to
prove that no stale state remains. No Scroll-specific quarantine,
registry, task, global retry queue, parallel owner or public API
was added. The normative contract is in
[Layout](../architecture/layout-model.md#scroll_area-composition-current-implementation)
and [Widget lifecycle](../widget-lifecycle.md).

Matching-source FreeBSD Debug and Release isolated Xvfb `rake test`
both **PASS 121/121 suites, 1,275 cases, 95,600/95,600 assertions,
zero failures/errors/diagnostics, exit 0**. Logs:
`build/tmp/scroll-state-final-release-final-debug.log` and
`build/tmp/scroll-state-final-release-final-release.log`.
`verify-ada-sdk-interface`, `verify-theme-boundaries`,
`verify-c-api-abi`, `c-smoke`, `ada-shared-smoke` and
`demo-build` all pass on the same source.

**Exact next SA work:** bounded sustained resource-pressure validation
with **two independently initialized Reference Runtime Sessions**,
long-lived window roots and repeated mixed short/large logical content
in at least **512 complete Scroll_Area lifetimes per Session**,
including both-axis policy changes and leases retained across
Viewport/Bar destruction. Verify each area's exact finalization
and complete observer retain drainage at each lifetime; verify
independent Session cleanup and record elapsed time/resource deltas.
No Xvfb test proves overnight physical-desktop stability. Continue
SA-03 no-fixed-point candidate failures and SA-04 physical input
and other-platform acceptance afterward.

**2026-10-13 SA-02 direct child/parent overlap — FreeBSD
Debug/Release GREEN; ambiguous resource-release and long soak OPEN.**

A regression-first FreeBSD Debug run of the prior production Widget
code failed `Tests.Scroll_Area` at suite 78/121:
`build/tmp/scroll-area-overlap-red.log`. After direct child destruction
failed in the pre-commit detach preparation, the child remained
`Destroying` and attached to its Area. Parent destruction incorrectly
raised `Guiyom.Widget: owned child is not retainable for teardown`
instead of preserving that pending obligation.

The minimum common-Widget repair now handles this exact transition:
- The parent's bounded `destroy_child_step` observes a still-attached
  `Destroying` child, **does not take over its caller-owned retry or
  fabricate live admission**, and returns existing `Child_Pending`
  without a waiter, loop, task, new lock or parallel lifetime owner.
- Child `detach_from_parent_for_destroy` alone may take a temporary
  LCBS-validated **storage** retain on a still-`Destroying` parent, so
  the original child caller can resume the exact detach. Ordinary
  `retain_live` and public `get_parent_retained` remain `Alive`-only.
  The exact retention is released after detach; the parent is then
  resumed explicitly. Normative ownership rules remain in
  [Widget lifecycle](../widget-lifecycle.md).

Tests now validate all three internal positions (Viewport and both
Bars) with parent-first retry, **96 simultaneously released parent/child
retry races** (32 per position), and all three Root → Area → child
nested-hold resume cases. Assertions require no false ordinary parent
admission, completed child/parent ownership, one-time content
finalization and no revived logically destroyed child. Stress is
bounded and does not prove every possible interleaving.

Matching-source FreeBSD Debug and Release Xvfb full `rake test`:
**PASS 121/121 suites, 1,274 cases, 95,598/95,598 assertions;
zero failures/errors/diagnostics, exit 0**. Logs:
`build/tmp/scroll-area-overlap-root-debug.log` and
`build/tmp/scroll-area-overlap-root-release.log`.
The same source passes `verify-ada-sdk-interface`,
`verify-theme-boundaries`, `verify-c-api-abi`, `c-smoke`,
`ada-shared-smoke` and `demo-build`. No public Ada/C API, DCTR,
EBRA authority, renderer, Scroll Context or secondary state owner
changed.

**Exact next SA action:** inspect the actual Scroll.Context release and
Scroll_Bar detach/lease boundaries for evidence of a genuinely
ambiguous resource-release failure. If all releases have determined
ownership, **do not invent quarantine machinery or fake faults**; move
to a bounded sustained multi-Session/high-content resource-pressure
soak, then SA-03 no-fixed-point candidate and SA-04 native interaction
gates. Other physical/platform acceptance and independent AD-11c
remain open.

**2026-10-13 SA-02 pre-commit detach preparation — FreeBSD
Debug/Release GREEN; overlapping owner teardown and ambiguous release OPEN.**

Only the test-owned `Guiyom.Widget.Scroll_Area.Tester` fixture and
`Tests.Scroll_Area` changed; no Guiyom production code or API changed.
A test-only Area subtype inherits the normal Widget/Scroll_Area LCBS,
commit and finalization hooks, owns the usual one Viewport and two
leased Bars, and fails exactly once in its indexed
`prepare_child_detachment_locked` hook **before** structural commit.
This avoids a global injection switch or a test-specific production
lifetime manager.

The test evaluates all **three fixed children** (Viewport, horizontal
Bar, vertical Bar), each with both ordinary `remove_child` and
direct `destroy`, for **six deterministic paths**:
- Failed ordinary removal propagates the exact `Constraint_Error`,
  retains all three Area children and the content parent, keeps the
  child `Alive`, and admits a normal policy change. Retrying detaches
  only the selected child.
- Failed direct destruction preserves the still-attached, now
  `Destroying` child and the caller's exact owning pointer. It rejects
  new Area policy admission until the original caller resumes that
  child's destruction. After successful retry, the Area becomes
  terminally incomplete, as required by the normative
  [Widget lifecycle](../widget-lifecycle.md) and
  [Scroll Area layout](../architecture/layout-model.md#scroll_area-composition-current-implementation)
  contracts.
- Completion of remaining parent teardown finalizes content once;
  retained test storage pins drain after logical cleanup.

Matching-source isolated FreeBSD Debug and Release Xvfb full
`rake test` each **PASS 121/121 suites, 1,271 cases,
95,382/95,382 assertions; 0 failures/errors/diagnostics, exit 0**.
Final matching-source logs:
`build/tmp/scroll-area-precommit-debug-final.log` and
`build/tmp/scroll-area-precommit-release-final.log`.
Maintained Ada SDK, Theme, C ABI, C/static/shared and Demo consumer
gates are separately validated. Existing direct-retirement,
post-commit and parent-root race evidence remains unchanged.

**2026-10-13 SA-02 interrupted post-commit cleanup (historical,
before the ordered pre-commit evidence above) — FreeBSD
Debug/Release GREEN.**

No product, Ada/C API, Widget protocol or Scroll.Context code changed.
Three permanent `Tests.Scroll_Area` scenarios verify existing ownership
and resumable finalization paths with narrow test-only faults:

- A direct internal Viewport destroy commits detachment from Area but
  receives an injected Root layout `Constraint_Error` afterward. The
  original error is observable, the Area is terminally incomplete,
  its exact Viewport destroy obligation remains with the caller and
  retry finalizes content once. A separately leased Scroll.Context
  stays usable after logical Viewport destruction and release
  of the test-held Widget storage pin.
- Direct Viewport **and** Area destruction each encounter one injected
  pre-child or post-child finalization hook failure (four combinations).
  New Area policy admission is closed; only the failed phase replays
  on retry and completed phases are never repeated.
- A child injects `Program_Error` **after** its logical finalization.
  Area retains the outstanding reclaim obligation; retry does not
  invoke the completed child finalizer again and reclaims once.

Matching-source FreeBSD Debug/Release Xvfb full `rake test` each
**PASS 121/121 suites, 1,270 cases, 95,349/95,349 assertions,
zero failures/errors/diagnostics; exit 0**.
Logs: `build/tmp/scroll-area-interrupted-debug.log`,
`build/tmp/scroll-area-interrupted-release.log`.
The current source also passes `verify-ada-sdk-interface`,
`verify-theme-boundaries`, `verify-c-api-abi`, `c-smoke`,
`ada-shared-smoke` and `demo-build`.

These are *retryable* failures and a committed-detach error. They
do **not** validate pre-commit detach rollback or an ownership-ambiguous
resource release requiring quarantine; neither is marked complete.
The existing generic Widget [lifecycle](../widget-lifecycle.md)
remains the sole authoritative retry/reclaim contract.

**2026-10-13 SA-02 direct internal-part retirement — FreeBSD
Debug/Release GREEN; interrupted cleanup and long-soak OPEN.**

A deterministic RED on the previous production source failed
`Tests.Scroll_Area` at suite 78/121: after direct destruction of the
Area-owned Viewport, the enclosing Area still admitted visibility-policy
updates. Log: `build/tmp/scroll-area-direct-red.log` (deliberately
interrupted following RED, not a full-suite result).

The structural fix clears the exact Viewport, horizontal Bar or vertical
Bar reference from `Scroll_Area.on_child_detached_locked` at the existing
LCBS child-detachment commit. Content admission, policy changes,
measurement, arrangement and drawing require all three internals to
be attached and `Alive`. An internal child already `Destroying`
closes admission before its detach commits. This leaves a partially
disassembled Area terminally unusable until its owner destroys it:
there is no automatic recreation, stale dereference or fabricated
successful degraded layout. Its remaining bars and Scroll Context
leases retain the established teardown order. The normative contract
is in [Layout](../architecture/layout-model.md#scroll_area-composition-current-implementation).

Tests cover direct Viewport destruction after adopting content (one-time
content finalization); independent direct horizontal/vertical Bar
destruction (both close further admission); and **96 independent
three-worker cases**: 48 direct-Area and 48 direct-Viewport destruction
races, each with content admission and up to 12 visibility mutations.
Test-owned liveness pins hold exact participants; a temporarily incomplete
generic finalizer is resumed only after workers join. Valid success or
closed-admission rejection preserves child ownership, no retired
component revives and content finalizes once. These bounded cases do
not prove every scheduler interleaving.

Matching-source FreeBSD Debug and Release Xvfb `rake test` both
**PASS 121/121 suites, 1,267 cases, 95,334/95,334 assertions,
zero failures/errors/diagnostics, exit 0**. Logs:
`build/tmp/scroll-area-direct-final-debug.log`,
`build/tmp/scroll-area-direct-final-release.log`.
`verify-ada-sdk-interface`, `verify-theme-boundaries`,
`verify-c-api-abi`, `c-smoke`, `ada-shared-smoke` and
`demo-build` also pass with this source. No parallel Scroll owner,
new task, registry, retry path, global state or LCBS lock was added.

**2026-10-13 SA-02 parent-teardown concurrency checkpoint (historical;
precedes direct-part acceptance above) — FreeBSD Debug/Release GREEN.**

Only `tests/tests-scroll_area.adb` changed. The fixture holds exact
Widget liveness pins and uses the existing Root Endpoint layout callback
to pause immediately after an admitted content attachment commits and
releases LCBS. Destroying the owning root before releasing that callback
still completes the in-flight operation, retires the Area and content,
and finalizes the content **once**. A separate start barrier releases
**three workers simultaneously** across **96 independent Area lifetimes**:
one `set_content`, one series of **12** visibility-policy updates, and
one root `destroy`. Both legal content outcomes (adopted before teardown
or rejected on closed admission) preserve ownership; the test requires
no unexpected exception, no revived Area/Viewport, detached rejected
content, and exactly one finalization after appropriate owner cleanup.
Assertion count is independent of worker scheduling. Finally, an
explicit test-only transition to `Destroying` confirms both public
mutators reject admission without consuming the caller's content.
The artificially pre-retired child is explicitly finalized/detached
before its parent, as required by the Widget Lifecycle test contract;
the first attempted parent-first fixture was invalid test sequencing,
not evidence of a production concurrency defect.

Matching-source FreeBSD Debug and Release Xvfb `rake test` each
**PASS 121/121 suites, 1,264 cases, 95,043/95,043 assertions;
zero errors, failures or diagnostics; exit 0**. Both compiled under the
canonical warning-as-error profile. The maintained
`verify-ada-sdk-interface`, `verify-theme-boundaries`,
`verify-c-api-abi`, `c-smoke`, `ada-shared-smoke` and
`demo-build` gates also pass with this source. Logs:
`build/tmp/scroll-area-race-green-debug.log`,
`build/tmp/scroll-area-race-green-release.log`.
No Guiyom production code, public Ada/C API, registry, lock, task, or
timer was changed; existing Widget LCBS and storage-lifetime protocols
passed these bounded interleavings. This does **not** prove every
possible schedule or sustained long-running safety.

**2026-10-13 SA-02 constructor rollback and post-commit adoption
acceptance — FreeBSD Debug/Release GREEN; race/other native gates OPEN.**

The Scroll Area constructor now shares one `create_internal` path with
the original public factory. An implementation-private, per-invocation
test seam injects one `Storage_Error` at six points: after allocation
and immediately after parent adoption of the Viewport, horizontal Bar,
and vertical Bar. The test-only `Scroll_Area.Tester` retains the exact
root and currently pending child just before injection, then verifies
that both reject fresh `retain_live` admission after exception
cleanup and releases both physical liveness pins. **64 consecutive
iterations per point (384 failures total)** preserve the original
exception identity/message without a cleanup override. The final
ordinary factory and `set_content` recovery succeeds after the
matrix. The fault selector and captures are private to the factory
invocation, not an application API, mutable package/global flag,
timer, new owner or background worker.

A separate deterministic post-commit case uses the existing Widget
root invalidation fault seam: `Scroll_Area.set_content` raises the
original `Constraint_Error` **after** Viewport child attachment. The
actual parent/one-child relationship remains coherent; root
destruction finalizes that content exactly once, and its separately
pinned storage rejects further live admission. This confirms the
existing Widget ownership boundary instead of claiming rollback
of a transition whose attachment already committed.

Matching-source **FreeBSD Debug and Release Xvfb `rake test` both
PASS: 121/121 suites, 1,261 cases, 94,751/94,751 assertions,
zero failures/errors/diagnostics, exit 0**. Changed units compile
under warning-as-error builds for both profiles. The current source
also passes `rake verify-ada-sdk-interface`,
`verify-theme-boundaries`, `verify-c-api-abi`, `c-smoke`,
`ada-shared-smoke` and `demo-build`. The private fault seam
does not change the public Ada/C factory contract.
Logs: `build/tmp/scroll-area-construction-green-debug.log`,
`build/tmp/scroll-area-construction-green-release.log`.
The initial test-only accessibility-check failure in
`build/tmp/scroll-area-postcommit-red.log` was a fixture defect,
not a reproduced Guiyom product failure or valid product RED.
No product defect or production rollback change was established
by this acceptance slice.

**2026-10-13 implementation checkpoint — core locally implemented;
remaining acceptance OPEN.** The newly added `Scroll_Area` Widget owns one
`Scroll_Viewport` and two separately leased `Scroll_Bar` children. Its
Ada factory accepts independent axis constraints and visibility policy; a
single ordinary content child is adopted through `set_content`. Both bars
obtain the existing viewport Contexts, never a duplicated scroll state.
`Scroll_Viewport` now enforces one child at preflight and commit.
`Scroll_Area.set_content` retains its owner and internal viewport across
its out-of-LCBS adoption; construction rollback checks the actual attachment
before deciding which owner destroys pending storage, preserving the first
exception and reporting cleanup failure. Policy updates commit both axes
under the existing Widget boundary.

The selected layout uses a fixed four-candidate visibility search and
measures only privately before the selected viewport's final arrangement;
there is no speculative Context geometry publication or retry loop.
Always-visible bars contribute their Theme/scale thickness to unconstrained
preferred measurement. The three visibility states are distinct from
whether scrolling is enabled. No new task, event loop, DCTR command,
Registry or generic Viewport was introduced.

The public Ada SDK allowlist, C header, Ada C adapter, exact export manifest
and C static link/runtime smoke now expose the new Widget (three C entry
points). Reference-backed deterministic test coverage includes the two-axis
visibility matrix, explicit policy replacement, width-sensitive constrained
layout, zero/tiny allocations, single-child rejection, injected measurement
failure preserving Context geometry and 256 ownership cycles. The
**pre-SA-04 core baseline (commit c947f3b)** recorded matching-source
**FreeBSD Debug and Release Xvfb `rake test`: 121/121 suites,
1,258 cases and 94,341/94,341 assertions each, exit 0**, with no
failures, errors or diagnostics. The same source passes warning-as-error
Debug and Release `rake test-build`. Verification includes Ada/C SDK,
Theme, C ABI/static/shared C smoke, shared Ada and Demo build gates. Source and test logs:
`build/tmp/scroll_area_debug_current.log`,
`build/tmp/scroll_area_release_current.log`, and
`build/tmp/scroll_area_test_build.log`.

**Remaining (beyond completed About, constructor, direct-race,
interrupted cleanup and Scroll last-release failure gates):**
sustained multi-Session/high-content resource pressure,
candidate-failure corner cases, Light/Dark/scale transitions,
native wheel/hold/drag input and other physical/backend targets.
The SA-01 research and GREEN feature tests were recorded without a prior
deterministic RED fixture; this is not regression-first evidence.
No macOS/Windows/Wayland or physical desktop acceptance is claimed.

**2026-10-13 SA-04 About License consumer checkpoint — implemented,
automated regression and native XCB/Xvfb visual smoke passed;
input/cross-platform acceptance OPEN.**

The real Guiyom About License page now composes a framed
`Scroll_Area` instead of an application-managed Row plus
`Scroll_Viewport` and separate vertical `Scroll_Bar`. It retains the
passive Large/Bold License heading, Frame, 12×8 logical document insets,
fixed-size About Window, stable shared action buttons, focus restoration
and Hide/reopen scroll state. The new optional factory
`scroll_bar_spacing : Extent := 0` preserves zero-gutter existing
clients while allowing this consumer to request four logical units.
The License config is horizontal `Never` bar visibility +
`Constrained` content, vertical `Automatic` + `Scrollable`.
Long licenses show the vertical bar; short licenses hide it and
reclaim the entire gutter without resizing the Window.

The About construction path adopts the content through
`Scroll_Area.set_content` outside LCBS, records its actual internal
Viewport parent even if adoption fails after a partial commit, and
continues to settle ownership via the existing About pending-child
mechanism. A missing Image injected *after* License content adoption
retains the primary `Image_Load_Error`, leaves only the parent
Window in Z order and returns Session Widget GC to baseline. No
new state owner, Session task, renderer, native command, backend or
general application scroll manager was introduced.

**Evidence:** Regression-first **RED**, before product source edit:
FreeBSD Debug Xvfb `rake test` **120/121 suites**, 1,248 cases,
94,264/94,265 assertions, exactly one expected failure
(`Tests.About_Dialog` missing `Scroll_Area`), zero errors and
diagnostics. **GREEN**, after consumer migration and fault test,
matching-source FreeBSD Debug **and** Release Xvfb `rake test`:
**121/121 suites, 1,259 cases, 94,364/94,364 assertions each**, exit
zero, zero failures/errors/diagnostics. Test coverage includes short
→ long content changes, Context range/offset normalization, 4-unit
gutter and narrow allocation, Theme thickness and 1×/1.5×/2×
display scale, focus/button/Hide/reopen continuity, 256 standalone
lifetime cycles and post-adoption failure rollback.

The maintained C ABI/static/shared smoke, Ada shared SDK,
`verify-ada-sdk-interface`, `verify-theme-boundaries` and
`demo-build` tasks pass with the changed library. Under isolated
FreeBSD XCB/Xvfb, the actual Demo `Help → About Guiyom → License`
path was opened using XTest mouse events and captured to
`build/tmp/scroll-area-about/native-about-normal.jpg` and
`build/tmp/scroll-area-about/native-about-license.jpg`.
The short-License image confirms the unused vertical bar is gone,
while the heading/Frame/insets/action row remain. These are
untracked local build artifacts and prove neither physical
desktop acceptance nor Windows/macOS/Wayland behavior.
RED log: `build/tmp/scroll_area_about_red.log`.
Final GREEN logs: `build/tmp/scroll_area_about_green_debug_final.log`
and `build/tmp/scroll_area_about_green_release_final.log`.

**Remaining SA acceptance:** the six constructor rollback boundaries
and one post-commit content admission failure now have focused tests.
Concurrent content/set-policy/destroy races, interrupted cleanup,
no-stable-candidate custom-child failures, long-duration stress,
native wheel/arrow/hold/pointer interaction and remaining
platform/Light-Dark/physical output checks remain open. Do not interpret the first consumer GREEN as closure of
all SA-02..04 or AD-11c.

## Goal and scope

Provide one reusable Widget for scrolling an ordinary Widget subtree with
coherent horizontal/vertical scrollbar visibility and layout. Callers should
supply a normal content Widget without manually allocating a Row/Column, binding
two scrollbar leases or managing cross-axis geometry. The public contract shall
be backend-neutral and compatible with embedding in independently owned hosts.

A Scroll Area is **not** a List_View/Text_Editor virtualization layer, a native
ScrollView wrapper, or a replacement for the existing low-level components.
Large virtual content must continue to use content-specific bounded
virtualization; Scroll Area alone does not make an unbounded child tree safe.

## Minimum proposed public contract (not frozen)

- `Guiyom.Widget.Scroll_Area` is a Widget with an ordinary single application
  content child. Exact factory and typed access spelling are decided in SA-01
  against the repository's current Ada/C conventions, with no compatibility
  aliases or old API retention requirements.
- Per-axis scrollbar **visibility** policy:
  `Automatic` (shown only when that axis has overflow),
  `Always` (layout space reserved and scrollbar shown even without overflow),
  `Never` (no scrollbar shown but scrolling may remain possible).
  Policies are independent; default `Automatic` for both axes.
  A separate scroll-disabling switch is deferred until a real consumer requires
  it. Do not conflate `Never` with `Constrained`: the latter is a content
  *measurement/overflow* policy from `Scroll_Viewport`.
- Existing `Scroll_Viewport` axis policies remain authoritative for whether
  an axis is allowed to overflow. First release may choose an explicit axis
  configuration rather than infer it from scrollbar visibility; SA-01 fixes
  the smallest coherent caller surface and tests that no contradictory states
  become silently valid.
- Standard pixel/logical-unit scroll offset control is delegated to the
  currently owned `Scroll.Context`. Avoid duplicate authoritative offsets,
  geometry, line steps, observers, or change-notification sources.
  Offer accessors only if a concrete user workflow requires them and borrowed
  lifetime can be expressed safely.
- A content replacement/move operation must either preserve exact parent/child
  ownership or explicitly reject unsupported ownership transitions; do not
  implement an unsafe convenience setter. Initial construction with one child
  is sufficient when safe replacement is not yet required.

## Structure, ownership and DCTR / LCBS / EBRA

`Scroll_Area` owns a bounded composition: one existing
`Scroll_Viewport`, up to two existing `Scroll_Bar` Widgets, and only
the fixed-count layout nodes genuinely needed for their geometry. Reuse existing
Row/Column/Widget construction and hooks if their contracts suffice. Do not
create a second hierarchy of fake controls, a general Viewport parent, a
scroll manager, per-instance task, registry, cache, or timer.

**Lifetime:** The viewport owns the two Scroll Context objects. A Scroll Bar
holds its existing Context lease; it must relinquish that lease before the
supplying viewport can retire its resource lifetime. The composition must
establish, test and document exact construction/adoption and reverse teardown
order rather than rely on accidental child-vector order. The caller-supplied
content has exactly one owning parent and is finalized once. No escaped bare
internal Widget/Context pointers may outlive their owner. Any retained borrowed
Context is subject to the existing lease and storage-lifetime contract.

**LCBS:** Scroll Area policy, currently committed child composition and
layout intent belong to its existing effective Widget boundary. The Scroll
Context remains separately synchronized under its current mutex. Use the
established Widget/Scroll lock-order and out-of-LCBS notification rules; never
acquire a Scroll.Context lock or run external callbacks while holding an
incompatible Widget boundary. A policy change invalidates measure/arrange
through the existing Window mechanism; it does not perform a cross-owner
pseudo-transaction or invoke native display APIs.

**DCTR:** Viewport size, content position and scrollbar presentation are
logical layout/rendering state. Their visual effect flows through existing
Window snapshots and immutable render commands. No new native Display command,
transport queue, snapshot owner, restore task or retry domain is admitted.

**EBRA:** User wheel and scrollbar events use the already established Session
and Widget dispatch boundaries. Scroll Area adds no host event loop, UI worker,
backend thread affinity, polling or private event delivery path. Renderer and
Display must not dereference Scroll Area/Viewport/Scroll Context live state.

All owner and transition obligations remain governed by
[architecture principles](../architecture/architecture-principles.md),
[layout](../architecture/layout-model.md),
[Widget lifetime](../widget-lifecycle.md),
[guarded transitions](../protocol/transition-protocol.md),
[boundary lifetime](../protocol/boundary-target-lifetime.md),
[runtime/execution](../architecture/runtime-model.md),
and [failure model](../architecture/failure-model.md). This roadmap does not
duplicate or override those normative contracts.

## Automatic scrollbar geometry: required correctness

The horizontal bar consumes vertical viewport space and the vertical bar
consumes horizontal space. In width-sensitive content, narrowing the viewport
can increase wrapping and height, which can in turn require another bar.
An implementation must not oscillate between speculative layouts or publish
partially updated Scroll geometry.

- Decide both scrollbar visibility bits from one coherent candidate viewport
  allocation under current parent constraints, Theme/scale metrics, content
  revision and axis policy. Use checked nonnegative arithmetic and treat zero,
  tiny, unbounded and extreme finite extents explicitly.
- Use a finite, deterministic candidate-selection procedure for the fixed
  four possible horizontal/vertical visibility pairs (or a provably equivalent
  bounded procedure). No open-ended measure/until-stable loop, scheduling
  churn, continuously hiding/revealing bars, or time-based hysteresis.
  Document deterministic tie-breaking and validate it against genuinely
  width-sensitive content.
- Evaluate candidates privately; only a validated selected arrangement may
  publish authoritative view geometry/offset and scrollbar visibility.
  The implementation must account for the current layout-model fact that
  child Arrange may partially mutate descendants on failure; it must not claim
  transaction-level rollback that the underlying Widget API cannot provide.
  On failed layout, prevent inconsistent presentation/input admission and keep
  the Window's pending layout obligation until a later complete pass.
- Equal policy/content/viewport changes must not create recurrent work.
  The selected content size and scrollbar allocation must be recomputed when
  Theme metrics, text scale, allocated extent or child measurement changes.
  Do not retain stale physical sizes or extrapolate a 1x geometry at 2x.
- Hidden bars must not receive pointer, focus or repeat input. A bar becoming
  hidden during active drag/hold must retire its held state under the existing
  Widget input-retirement contract. A bar made visible again uses current
  Context geometry, not old drag state.
- Vertical-only content with finite horizontal constraints must reflow at
  the actual allocated viewport width, following the existing
  `Scroll_Viewport.Constrained` corrective-measure contract.
  Distinguish content fitting from scrollbar visibility even when the
  requested policy is `Never` or `Always`.

SA-01 must decide how to calculate candidates without exposing intermediate
Scroll.Context geometry through ordinary final Arrange. If the present
`Scroll_Viewport` API cannot give a safe candidate observation, make the
smallest structural repair to the current owner and document the exact failure
model. Do not introduce a shadow mutable geometry owner in Scroll Area.

## Failure, shutdown and resource bounds

- Construction validates policy/content/parent ownership before publication.
  On allocation, provider-attachment or child-adoption failure, release only
  known-acquired resources in reverse proven ownership order; preserve the
  first causative exception and retain any ambiguous owned storage per the
  failure model. No partially usable Scroll Area escapes.
- Reparent/detach, child destruction, Window destruction, Session shutdown,
  callback-triggered self-destruction and an active scrollbar lease must not
  cause use-after-free, double finalization, stale capture or abandoned
  deferred-reclamation authority. Interrupted finalization remains resumable
  through existing Widget protocols, not a new cleanup system.
- Resource exhaustion is a bounded external failure, not success or an
  invented empty content size. Invalid ownership/geometry or impossible
  lifecycle states are internal contract violations and are not swallowed.
  Do not add automatic retry, silent fallback, hidden state or quarantine
  where existing owners already provide the required behavior.
- Scroll Area has O(1) own persistent state and a fixed count of internal
  child Widgets. Policy evaluation requires at most a fixed number of
  top-level child measures; the cost of the supplied subtree's own legitimate
  measurement remains separately bounded by that content's contract.
  Per-input scroll state work and scrollbar hit testing must not scan the
  content, Window list or Session registry. No per-Widget task/timer, mutable
  global/TLS data, separate retained render resource or unbounded cache.
- Validate repeated reflow under high content counts and long-lived Windows.
  If a composed child cannot satisfy existing bounds, report the genuine
  owning error instead of masking it with new Scroll Area caps.

## Work packages and acceptance

### SA-01 — contract and deterministic fixtures (IMPLEMENTED, acceptance debt OPEN)

Trace the current Scroll_Viewport, Scroll.Context, Scroll_Bar, Widget Layout,
child ownership and Theme/scale implementations. Decide single-content creation
and any necessary accessors; settle axis measurement versus bar visibility
independence and establish fixed candidate evaluation/tie-breaking. Add Reference
fixtures for content fitting, single-axis overflow, induced cross-axis overflow,
wrap-sensitive resizing, zero/tiny/extreme extents and equal-value no-ops.
Deterministic regression fixtures are in place. Pre-implementation RED was not
captured; follow the testing policy's RED-before-fix rule for new reproduced
defects. Preserve partial Arrange and Context mutation boundaries.

### SA-02 — minimum safe composite ownership (IMPLEMENTED; DIRECT/PARENT-CHILD AND LAST-RELEASE FAILURE GREEN, LONG SOAK OPEN)

Implement the smallest usable Scroll Area with existing components, explicit
lifetime/attach rollback, exact scrollbar lease release, content ownership,
and source/API boundaries. No new native backend or timer. RED/GREEN owner
failure injection covers every fallible construction/adoption/teardown edge,
reparent and concurrent destruction. Add user-facing example only after the
core widget becomes reliably constructible and destructible.

### SA-03 — automatic visibility and robust layout (IMPLEMENTED, native gates OPEN)

Implement bounded simultaneous horizontal/vertical policy resolution, stable
reflow/forced-small geometry, policy changes, Theme/text-scale changes and
scrollbar input retirement. Preserve coherent observations and failure
presentation. Run deterministic width-sensitive and cross-axis oscillation
regressions, repeated resize/theme churn and clipping/hit-test cases.

### SA-04 — consumers and integrated/native gates (SDK/C AND ABOUT INTEGRATED, OTHER NATIVE GATES OPEN)

Add the appropriate public Ada SDK / C ABI surface if the chosen contract
is exposed by the first-release SDK; update GPR allowlists, headers, symbol
manifest, smoke tests and docs together (no backward-compatible aliases).
Replace one proven repetitive consumer, with About License as the candidate,
without altering unrelated About modality, focus or fixed-size policy.
Update demo only within its DA-07 UX decisions, not as an excuse to expand
Scroll Area scope.

Pass warning-as-error debug/release build and full regression, SDK/Theme
boundary checks, C ABI/static/shared and Ada shared consumer checks,
demo build and applicable native XCB/Wayland/Cocoa/Windows gates, distinguishing
actually run environments. Exercise Light/Dark, integer/fractional scale,
keyboard/wheel/pointer/thumb/arrow, active-hide, nested content, reparent,
pressure and teardown. Saturation/stress must prove bounded per-instance
resource growth, no per-frame relayout churn in steady state and prompt peer
Session progress under a stressed Scroll Area. Record exact measurements,
logs, failures, platform limitations and operator-only gates before closure.

## Completion criteria

Do not mark this roadmap complete until construction/replacement policy,
scrollbar visibility and axis measurement semantics, cross-axis geometry,
lifetime/failure outcomes and DCTR/LCBS/EBRA invariants are implemented and
validated with matching-source tests. Preserve any unrun native acceptance as
an explicit open gate; never equate build success with native correctness.

On completion, migrate surviving normative behavior to the owning
layout/Widget/API documentation and remove this roadmap when it no longer
owns an open gate or durable resume state.
