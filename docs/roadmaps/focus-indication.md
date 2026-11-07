# Focus Indication Audit and Repair

## Current Checkpoint

2026-10-18 FR-06 popup/structural return and cue visibility repair (baseline
`816e0db`). Automatic structural fallback preserves the admitted Focus.Context
indicator intent and old target activity; explicit programmatic focus remains
show-by-default. Whole-popup hide settles one return from the exact bounded old
chain before Action reentry, while traversal still defers physical storage
release. Deferred cleanup retains expulsion but cannot restore twice. Child
popup navigation, newer focus authority, teardown and generation admission
remain with their existing owners. No C/Clair/backend change, mutable global
state,
additional allocation, modality manager or second focus owner is introduced.

Accepted same-index Tab navigation now re-exposes its selected header and
repaints viewport-only movement without a selection callback. Dark item hover
and pressed surfaces are neutral RGB44 and RGB48 so the existing sage ring has
at least 3.0748:1 contrast on menu state surfaces; selection, control palette,
ring geometry and focus meaning are unchanged. Shared List_View feedback uses
the same corrected item palette.

Regression-first evidence is under `build/tmp/focus-return/` and
`build/tmp/focus-audit/return-red2.log`. It distinguishes Window-routed pointer
callback semantic retirement from retained physical overlay/Snapshot ownership;
keyboard and mixed input; callback focus replacement, exceptions and Window
destruction; native hidden/visible return; Tab endpoint ring geometry and
active/inactive structural repair; actual Theme state-surface contrast; and
About close preserving parent intent. Independent review required inactive
transfers to suppress premature Focus_In and duplicate Focus_Out notifications,
not merely hide paint. Native observation delivery itself is unchanged.

Final matching-source FreeBSD Xvfb debug/release each pass all twelve maintained
gates: canonical test, demo-build, IME probe, Ada SDK/Theme/C ABI verification,
C/shared Ada consumer smoke, detached tray test, tray acceptance build,
control-cleanup fault probe and Menu interaction stress. Each full suite passes
122/122 suites, 1,325 cases and 104,078/104,078 assertions, with zero failures,
errors or diagnostics. Menu stress passes five cases / 18 assertions in each
profile. Final focused coverage passes 11 suites / 212 cases / 3,984 assertions.
Evidence: `build/tmp/focus-audit/return-{debug,release}.log` and receipts,
`return-source-before.json`, both profile source-after manifests and
`build/tmp/focus-return/green-final.log`. The unchanged source aggregate is
`a0b009c9346fbc9343361d3d712afb37c8803cfcff6f77ec0aa9afc5f233e9e8`.
The twelve-launcher build-runner fixture also passes, including root paths
with spaces, the Cim sample plugin, environment and failure-status propagation
(`build/tmp/focus-return/build-runners.log`). All 856 source/test/build inputs
remain unchanged after these checks. Independent final production review
found no remaining blocker.

**Exact resume / remaining native gate:** the proven A1–A5 defects are
automated-complete. Physical desktop acceptance remains separate: pointer
Help → About → Close must remain hidden before/after native reactivation;
keyboard and mixed input must retain their appropriate cue. A later
manifest-verified Windows 11 NUC Debug/Release unit/native About
automation passed; the earlier storage interruption is historical.
On Guiyom commit `6024fccb`, the isolated Xvfb/XTest Help ->
About -> License -> Back -> Close sequence also restored identical
menu pixels (320x56 MAE 0) in both FreeBSD profiles. The
[About checkpoint](about-dialog.md#current-checkpoint) owns
the screenshots. **Physical** desktop pointer, keyboard,
reactivation and focus-cue acceptance remain open. Conditional
XCB native mode/detail and Windows backpressure findings are not
established defects by these backend-neutral tests and are not
changed speculatively.


2026-10-11 FR-05 implemented and automated-complete (baseline `dd6595e`).
Nimf Indicator's reusable About dialog previously showed a keyboard focus ring
on Back after pointer License activation. The existing Button_Base input path
correctly requested hidden indication, but About's subsequent explicit focus
request reset the retained intent to visible. Red-before-fix FreeBSD Xvfb
evidence in `build/tmp/focus-audit/about-intent/red.log` reproduced precisely
this assertion: 119/120 suites passed, 1/1 failure, 1,240 cases,
93,963/93,964 assertions, no errors or diagnostics.

The Window Focus.Context now resolves three request policies: explicit show,
explicit hide, and preserve current requested indication (hidden if no target).
About License/Back alone requests preservation under the same LCBS boundary.
Existing explicit Window focus retains show-by-default and pointer/accepted-key
behavior is unchanged. Native deactivation never becomes a source of indicator
intent; the effective Widget paint mirror is not consulted. No new global state,
input-modality manager, DCTR/EBRA authority, queue, persistent Widget field,
allocation, or extra traversal was introduced. The common Focus_Transition
retains existing preflight, failure, generation, callback and cleanup rules.

Regression coverage exercises actual Button_Base pointer press/release and
Enter press/release in both License/Back directions; hidden/visible native
Focus_Out/Focus_In restoration; cancelled pointer activation and fresh retry;
explicit activation from visible and no-focus states; and rejected destination
preflight preserving About mode and Close's visible focus. Final matching-source
FreeBSD debug/release each pass **120/120 suites, 1,246 cases, and
94,008/94,008 assertions**, with zero failures, errors, or diagnostics
(`verified-debug.log` and `verified-release.log` in the same evidence
directory, after the final formatting-only edits). Both profiles pass
test-build. Demo-build, Ada SDK and Theme boundary verification, C ABI
verification, C static/shared and Ada shared
consumer smoke, detached systray test and tray acceptance build pass. Added
source/test lines remain within 80 columns and diff checks pass.

**Remaining native gate / exact resume:** rebuild a Nimf Indicator consumer
against this Guiyom revision in an authorized graphical desktop, restart the
indicator and verify mouse License/Back hides the ring while keyboard
Enter/Space or Tab traversal displays it; include native window deactivate/
reactivate and repeat. This gate is operator-owned and not claimed by Xvfb.
The previously accepted Nimf Settings focus geometry, unrelated theme/scale
native review, and software rendering RO-02 scope remain unchanged.

2026-10-08 00:41 UTC follow-up: the maintainer explicitly approved omitting the
Button/Image_Button shadow underlay only while an actual focus ring is emitted.
FR-03d implements this draw-local policy; final matching-source debug/release
gates pass (119 suites, 1,191 cases, 89,608 assertions in each profile). The previously recorded eight
manual checks remain valid within their recorded scope and predate this new
focused-shadow appearance choice.
At 01:17:54 UTC the maintainer reported that the focused shadow had disappeared
and the control now looked clean, following the rebuild/restart and Tab-focus
check instructions. This closes that bounded appearance check in the current
Nimf Settings context, previously identified as 4K at 2x; it does not establish
all-theme/platform acceptance or physical shadow restoration on focus loss.


Physical follow-up, 2026-10-07 23:15–23:55 UTC: the maintainer reports eight
interaction/geometry checks passing in the current Nimf Settings environment
(previously identified as 4K at 2x). The initial Shift+Tab failure led to FR-03c;
after the rebuild instructions, reverse traversal including wraparound passed.
This is bounded maintainer-reported acceptance, not independent verification of
the running build identity/backend or every control, theme, scale and platform.
The detailed observations and remaining visual review are recorded below.

2026-10-07 UTC. The maintainer authorized the focus audit, comparison with other
toolkits, roadmap maintenance and implementation. The source baseline is
`f0aca2d`. This roadmap owns this bounded cross-control work; existing lifecycle,
Theme, input and architecture documents remain normative owners.

FR-01 inventory/research is complete at source-review depth. FR-02 shared-state
repair, FR-03a Menu_Item cue, FR-03b accepted-key promotion, FR-03c native
reverse-Tab admission and the FR-04 numeric/zero-command slice are
automated-complete. Final matching-source FreeBSD debug/release each pass all
eleven maintained gates, with 119/119 suites, 1,190 cases and 89,064 assertions;
the twelve-launcher fixture also passes.
The final source manifest and evidence are recorded below. The reported physical
checks are accepted only for the observed current environment; remaining menu/
control/theme/scale appearance and broader policy choices stay open. This is not
whole-application accessibility or universal native/scale visual acceptance. The authorized CPU track and its completed bounded XCB pass are recorded in
[Rendering Optimization](rendering-optimization-and-gpu-acceleration.md#current-checkpoint). GPU remains
held behind the software completion gate; font/IME and Wayland optimization are
separate deferred work.

Reproduced before the corresponding production repair:

- List_View pointer focus suppresses its visibility mirror, but drawing consumes
  semantic focus and still emits the ring. Its old regression expected that
  incorrect paint.
- Native Focus_Out clears the effective mirror; Focus_In reads that cleared
  mirror and loses the remembered keyboard-indicator intent.
- Focusability demotion during native deactivation leaves the remembered target
  because retirement tests the inactive mirror rather than Context ownership.
- Tab returning to the sole eligible control exits before restoring indication.
- Traversal can wrap indefinitely when its remembered target is excluded from
  the visible tree; an isolated watchdog reproduced the failure safely.
- Focusable Menu action rows and closed headers emit no keyboard-focus cue.

The implemented repair preserves one requested-indicator bit beside the existing
Focus.Context target/generation and keeps Widget presentation derived. Exact
retirement extends the existing root redirection mechanism; no second focus
owner, queue, task, global modality state or render authority is added.
Validation results and the exact next work unit are recorded below.

## Scope and Architectural Boundaries

[UI Design Guide section 9](../UI-DESIGN-GUIDE.md#9-keyboard-and-focus) owns
keyboard visibility and the independence of focus, selection, hover and pressed
state. [Widget lifecycle](../widget-lifecycle.md#focus-transition-preparation-and-settlement)
owns transition admission, callback qualification, retained cleanup and failures.
[Theme](../architecture/theme-model.md) owns resolved paint values;
[layout](../architecture/layout-model.md) owns allocation and viewport semantics.

- Window Focus.Context is the single remembered target and indicator-intent
  owner. Native observed Window activation, semantic target, active Widget focus
  mirror and effective visible indication are distinct facts.
- Preserve the accepted programmatic default: explicit ordinary focus shows the
  indicator; primary pointer focus suppresses it. Same-target changes are
  paint-only and must not issue Focus_Out/In or restart Cim activation.
- LCBS protects admission and coherent logical publication. Carrier effects
  settle after the caller releases its exact boundary, retaining the first
  failure and bounded secondary diagnostics. A lifetime pin is not authority.
- DCTR transports native Display control and recovery; it does not transport
  focus drawing or own Widget focus. Recovery must not steal active focus.
- EBRA keeps Session, Renderer and Display execution separate. Draw resolves
  values into immutable batches; Renderer never reads live focus or Theme.
- No focus redesign may add unbounded tree mutation, polling, provider lookup,
  global state or per-event allocation merely to detect input modality.

## Source Inventory

All paths below are under `src/guiyom/widget/` unless stated otherwise.
The inventory describes current implementation, not a universal geometry rule.

| Owner | Current focus presentation and clipping | Classification |
| --- | --- | --- |
| Button / Image_Button | Shared `guiyom-widget.adb` chrome; enabled + focus_visible; checked symmetric normal-front expansion; ring before content clip | Accepted existing geometry, preserve |
| Hyperlink | Complete-target external Round_Rect; visible/enabled gate; bounded stroke/radius | Existing policy |
| Text_Field | External body ring before text clip; semantic-focus background and caret are separate | Existing policy |
| Combo_Box | External body ring independent of popup expansion; popup List_View is nonfocusable | Existing policy |
| Expander | Header-only external ring; expanded-content clip follows header paint | Existing policy |
| Check_Box / Radio_Button | Indicator-only ring, independent checked mark/dot | Existing policy; full-row geometry is a separate design choice |
| Switch | Track-only ring independent on/off state | Existing policy |
| Tab_View | Selected-header ring emitted after header clip restoration; selection fill separate | Existing policy |
| Split_Pane | Rect around divider hit band, bounded Theme stroke, no external offset | Intentional subpart geometry; visual review remains deferred |
| List_View | Whole-viewport ring before row clip; semantic focus used instead of visibility at baseline | Proven defect, FR-02 |
| Menu_Item_View | Rounded contained state-surface outline, visible/enabled gate; hover/press/open fills separate | Baseline omission repaired in FR-03a |
| Text_Editor | Borderless editor: clipped text, selection, preedit and provenance-qualified semantic-focus caret; no focus ring | Do not equate caret with focus-ring flag or add chrome implicitly |
| Menu_Bar / Menu_View | Container navigation focuses item children | Child presentation owns cue |
| Label / Image / Frame / Progress_Bar / Scroll_Bar / Scroll_Viewport / layouts | Noninteractive defaults or explicit nonfocusability | Intentional, no generic ring required |

Evidence entry points: `guiyom-widget-list_view.adb:on_draw/on_button_press`,
`guiyom-widget-focus.adb:prepare/prepare_native/prepare_advance`,
`guiyom-widget-window_impl.adb:dispatch_root_event`,
`menus/guiyom-widget-menu_item_view.adb:on_draw`, and each listed control's
`on_draw`. Exact package/SDK ownership remains with the package-boundary and
build owners; this table is this audit's behavior inventory.

Ordinary Widget child drawing and Frame do not add allocation clips.
Scroll_Viewport and List_View content add explicit viewports; the Window surface
still clips overflow. The existing full-frame Window repaint clears removed
rings. No new damage system, overlay layer or blanket inset conversion is
required by the evidence. `focus_ring_offset` remains an outward centerline
offset. The legacy `to_physical_extent` helper returns logical dimensions after
scale validation; Renderer performs scaling once.

## Findings and Work Packages

### FR-01 — inventory and toolkit comparison

Complete at source/document-review depth. Every existing focus drawing path,
semantic owner, current clipping policy and intentional nonfocusable class was
classified. Existing tests were inspected; old test receipts are not fresh runs.

### FR-02 — existing focus contract repair

Automated complete. Regression-first work covers List_View pointer/keyboard paint,
remembered indicator intent across native deactivation, exact inactive target
retirement, same-target Tab and bounded traversal when the remembered target is
excluded from the visible scope. Existing provider/callback/lifecycle regressions
must remain green. Unrelated targets and focused children of an independently
demoted container must retain their own authority.

Acceptance requires failure-before-fix evidence where practical, complete
FreeBSD debug/release canonical regression and maintained downstream build/API
checks, final source review, matching-source receipts and a clean diff check.
No test-only observation or fault branch enters production owners.

### FR-03 — keyboard interaction and menu presentation

FR-03a Menu_Item_View is implemented. The baseline omitted every keyboard cue;
the repaired draw path adds one bounded rounded outline within the existing
state surface. Theme owns the geometry contract. A failing command regression
preceded the fix. Focused coverage includes actual Menu_View navigation and
closed Menu_Bar headers, pointer suppression, hover/open/press coexistence,
activation-disabled items, Light/Dark, five coherent scale snapshots, zero/tiny/
odd allocations and zero/odd/maximum stroke/radius/offset. Matching-source
canonical debug/release gates pass; physical appearance is not claimed accepted.

FR-03b accepted-keyboard promotion is implemented, independently reviewed and
automated-complete at the final matching-source canonical checkpoint:

- The six existing owner seams below now promote only accepted current-target
  input, including valid unchanged endpoints. The private root request checks
  exact Context ownership, active/enabled/focusable state, and avoids unrelated
  text-provider dirty work. List/Combo/Tab reuse the existing Focus_Context
  receipt across split phases; callback focus-away/back cannot revive stale work.
- Broad unhandled-key, modifier-only, IME-consumed and generated-text promotion
  remains an explicit policy decision; no generic heuristic was introduced.
- Text_Field currently acquires pointer focus on non-primary buttons too,
  unlike several other controls. That existing local policy is not normalized
  by the primary-pointer indication rule; it needs an explicit behavior review.
- Text_Editor state/Cim test wording now names focus-visible state rather than
  claiming a drawn ring; it does not establish missing editor chrome.

The implemented owner-by-owner seams are:

| Owner | Accepted non-text keys | Required commit boundary |
| --- | --- | --- |
| Button_Base, including Combo activation | Space / Enter press | Existing keyboard-pressed admission; same focused target only; release must not promote |
| List_View | Up / Down / Home / End | Private accepted selection commit before reentrant callback; meaningful endpoint no-op may promote |
| Combo_Box arrow path | Up / Down | Its private accepted selection transaction; independent of Button_Base activation |
| Expander | Space / Enter press | Existing key_armed commitment; preserve independent pointer/key cancellation |
| Split_Pane | Orientation-matching arrows | Current-divider/enabled/focused admission; distinguish clamped endpoint from rejected wrong-axis input |
| Tab_View | Left / Right / Home / End | Nonempty live focused page selection; preserve its existing structural focus carrier and callback reentry |

No Slider implementation exists in the inspected source/test/demo/tool trees.
Menu navigation already requests visible focus through the Window owner.
File_Dialog command handling is not another focus-paint owner. Text_Field and
Text_Editor caret/IME behavior remains distinct from decorative ring promotion.
Do not introduce a generic Window handled-key framework or promote after a
selection callback that can destroy or refocus its target. Empty/unhandled/
rejected/IME-consumed cases need explicit unchanged-state regressions.

Existing explicit focus may target a hidden Widget, and hiding a target retains
its semantic identity. This audit preserves that behavior while bounding and
constraining traversal; a change to hidden-target admission/retirement policy is
not silently included in these repairs.

### FR-03c — native reverse-Tab admission

Implemented, independently reviewed and final matching-source verified.
The maintainer's physical follow-up passed pointer suppression,
accepted arrows, native deactivate/reactivate and forward Tab, then exposed
reverse Tab staying on the same Expander. At the reported baseline, XCB,
Wayland and DRM mapped XKB Tab (FF09) but omitted ISO_Left_Tab (FE20);
Window requires Standard_Tab before
using its independently observed Shift state to choose Previous. Existing focus
tests supplied canonical Standard_Tab directly and missed this producer boundary.

The minimal repair adds the native alias to each existing producer map, retaining
the exact raw keysym, source code, coverage/group qualification and observed
modifier authority. It does not synthesize Shift, redesign traversal, introduce
a global normalizer or change the public event envelope. Required regressions
cover both aliases, unknown/unavailable XKB authority, actual Wayland XKB
translation through the Ada callback, and three distinct Window targets so
Previous cannot be confused with Next or a one-target wrap.

Evidence under `build/tmp/focus-audit/reverse-tab/`:
- `red2.log`: XCB and DRM alias assertions fail before production edits.
- `red-route.log`: the middle-Expander reverse route independently fails.
- `red-native.log`: real Wayland XKB returns FE20, but its existing exported
  Ada callback fails to project Standard_Tab; all three backend regressions
  fail, with zero errors/diagnostics.
- `green.log`: after the three existing case alternatives are corrected,
  12/12 focused suites, 219 cases and 3,840/3,840 assertions pass.
  Both canonical profiles were refreshed after final test line wrapping.
- Independent review found no ownership/provenance or failure-boundary blocker.
  This is deterministic native-producer evidence; the later maintainer-reported
  physical recheck is recorded separately below.

The primary [xkbcommon keysym definitions](https://xkbcommon.org/doc/current/xkbcommon-keysyms_8h.html)
define ISO_Left_Tab as FE20. Runtime modifier authority remains separate.

### FR-03d — omit Button underlay while the focus ring is emitted

The maintainer approved this presentation change on 2026-10-08 at 00:41 UTC.
One draw-local Boolean in shared append_button_chrome becomes true only after
checked positive-stroke ring emission succeeds. The existing underlay branch
requires it to remain false. No persistent state, Theme option, new Visual_State,
allocation, render command type or focus/resource owner is introduced.

The reserved relief metric and geometry remain intact: normal/pressed front,
label/image origins, ring size/center, press feedback and allocation are
unchanged. The empty shadow gap is not closed. Pointer-hidden/zero requested
or effective-stroke focus does not suppress otherwise admitted shadow paint;
hiding an emitted ring restores the prior underlay. Disabled behavior is
unchanged. Invalid ring geometry still rejects before chrome publication,
without a silent fallback or sticky suppression. Theme and the earlier
symmetric-focus roadmap now explicitly supersede the former no-shadow-change
scope while retaining its accepted geometry.

Regression-first evidence is under `build/tmp/focus-audit/focused-shadow/`.
The new assertion failed against the prior source with 10/11 suites passing,
no errors/diagnostics. The shared implementation then passed 11/11 focused
suites, 185 cases and 77,927 assertions before the final effective-zero case.
The matrix covers Light/Dark, five logical display scales, both shapes,
normal/pressed states, hidden-ring restoration, zero-width and disabled
behavior. It compares every remaining front/content command against the
shadowed baseline and verifies stationary ring and allocation. Existing
native Skia symmetry/overflow/clip and Image_Button resource tests remain
part of the gate. The unbound image fixture establishes command/origin
stability, not loaded icon pixel acceptance.

Final `focused-shadow/green-final.log` passes 11/11 focused suites, 185 cases
and 77,947 assertions, including positive requested stroke resolving to zero.
`focused-shadow-{debug,release}.log` and receipts each pass all eleven maintained
tasks, 119/119 suites, 1,191 cases and 89,608/89,608 assertions, with zero errors/
diagnostics. The twelve-launcher fixture passes in `focused-shadow-build-runners.log`.
All three 798-file source manifests match:
`371d91a1049ffa22846b0f430d938d364704d79b27f0d47950eaff809ee98c57`.
Independent source/test/contract review and final diff checks pass.
`focused-shadow-receipt.json` and `focused-shadow.diff` collect this checkpoint.
At 2026-10-08 01:17:54 UTC, following the rebuild/restart and Tab-focus check
instructions, the maintainer reported: “Oh, it’s gone. It looks clean now. Haha.”
The observed focused shadow was gone and the appearance was accepted as clean
in the current Nimf Settings environment (known context: 4K at 2x). This is
user-reported appearance acceptance, not independent loaded-build/backend
verification. It does not claim physical verification of shadow restoration
after hiding the ring, every Button/Image_Button, theme, scale or platform.
The earlier eight accepted checks retain their separate recorded scope.

### FR-04 — geometry robustness and physical review

The automatically verifiable geometry slice is implemented and automated-complete
at the final matching-source canonical checkpoint. Regression-first work reproduced odd-allocation toggle asymmetry and
impossible-offset saturation in List_View and Text_Field. All nine nonbutton
external-ring owners now use one private stateless checked rectangle expansion.
Toggle rings expand their already captured body/track origin, avoiding signed
division truncation across zero. Empty target/zero stroke suppresses commands;
strokes share the existing half-minor bound. No target, shape, clip, hit-test or
layout policy changed, and accepted Button/Image_Button geometry is untouched.

Unrepresentable origin, extent or endpoint raises before the invalid focus
command is appended. This is not whole-draw rollback: earlier body commands
may exist in a failed candidate, and existing candidate cleanup prevents its
publication. The helper has constant work, no allocation or mutable authority.
Independent numeric/failure-boundary review found no blocker. The tests also
exposed Tab_View's missing direct-draw visibility guard. The layout contract
says non-visible Widgets are not rendered; its early guard now matches peers,
without changing hidden semantic-focus admission or ordinary parent traversal.
Maintained tests
cover all nine paths, Light/Dark, five coherent display scales, odd/tiny/empty
targets, overflow rejection, inert-state bypass, stroke bounds and clip order.

Whole-list versus current-row indication, ring around a choice indicator versus
its complete label target, and constrained-edge treatment require explicit
visual decisions. An application divider remains application-owned; a cropped
sidebar ring is not evidence that permanent separator chrome belongs to Guiyom.

Physical review matrix: Light/Dark; display scales 1, 1.25, 1.5, 1.75, 2;
independent text scale; empty/zero/tiny/large allocations; first/last scrolled
rows; nested viewport/window edges; checked/selected/expanded states; pointer to
keyboard and back; native deactivate/reactivate; hidden/disabled/removed target;
repeated transitions and callback-driven replacement. Command geometry tests
are not physical visual acceptance or whole-application accessibility proof.

## Toolkit Evidence and Policy Limits

- [GTK 3 visible focus](https://docs.gtk.org/gtk3/method.Widget.has_visible_focus.html)
  directs drawing to visible-focus state rather than semantic focus.
  [GTK 4 state flags](https://docs.gtk.org/gtk4/flags.StateFlags.html) separately
  represent focused, focus-visible and focus-within. This supports separation,
  not copying one GTK theme's list geometry.
- [Qt Quick visualFocus](https://doc.qt.io/qt-6/qml-qtquick-controls-control.html#visualFocus-prop)
  combines active focus with keyboard-related reasons.
  [Qt Widgets style state](https://doc.qt.io/qt-6/style-drawing.html) additionally
  separates focus, keyboard-change and active style state; geometry is
  style-dependent. No universal whole-viewport ring follows.
- [WPF FocusVisualStyle](https://learn.microsoft.com/en-us/dotnet/desktop/wpf/advanced/styling-for-focus-in-controls-and-focusvisualstyle)
  is keyboard-origin adorner presentation; template focus triggers are separate.
  Its programmatic suppression must not silently replace Guiyom's accepted default.
- [WinUI focus design](https://github.com/microsoft/microsoft-ui-xaml/blob/main/docs/design-notes/focus.md)
  distinguishes focus provenance and remembered versus actual focus. Pointer
  focus suppression supports a distinct presentation decision.
- [Selectors focus-visible](https://www.w3.org/TR/selectors-4/#the-focus-visible-pseudo)
  supplies non-normative keyboard, text-input and programmatic-transfer heuristics.
  It is a policy comparison, not a native-toolkit mandate.
- [WAI-ARIA composite focus guidance](https://www.w3.org/WAI/ARIA/apg/practices/keyboard-interface/)
  distinguishes active item and selection. It motivates a List_View design
  decision, not an automatic switch to an active-row model.
- [WCAG 2.2](https://www.w3.org/TR/WCAG22/#focus-visible) separates Focus Visible
  (AA), Focus Not Obscured minimum (AA), enhanced (AAA), and Focus Appearance
  (AAA). The 2 CSS-pixel perimeter/3:1 focused-versus-unfocused appearance target
  is not an AA rule or a native physical-pixel prescription. Guiyom's UI guide
  owns its explicit native design targets and contrast interpretation.

## Validation and Exact Resume

Evidence directory: `build/tmp/focus-audit/`.

- `red-build.log`: canonical debug test-build passed before production edits.
- `red-focused.log`: native indicator restoration and List_View pointer-ring
  regressions failed; 2 suites, 31 cases, 97/99 assertions, no infrastructure or
  diagnostic failures.
- `red-eligibility.log`: inactive demotion and pointer-ring regressions failed;
  2 suites, 31 cases, 80/82 assertions, no infrastructure or diagnostic failures.
- `red-tab-visible.log`: native/eligibility candidate and List_View passed to the
  independent single-target Tab assertion; 2 suites, 33 cases, 134/135 assertions.
- `red-bounded-traversal.log`: normal Widget hiding of the remembered focused
  child under a visible Window caused Next traversal to exceed the isolated
  five-second watchdog. The failure did not hang the aggregate. Hidden root,
  hidden ancestor and both directions/outside-scope cases remain regression tests.
- `green-edges.log`: 2/2 focused suites, 75 cases, 251/251 assertions, zero
  failures/errors/diagnostics.
- `unit1-{debug,release}.log` and matching receipts: each canonical `rake test`
  passes 119/119 suites, 1,174 cases, 86,867/86,867 assertions. Both profiles
  pass all eleven maintained tasks: test, demo-build, current-plugin IME probe,
  Ada SDK/Theme/C ABI verification, C/shared Ada smokes, detached tray test,
  tray acceptance build and control-cleanup fault probe. These Xvfb/deterministic
  results are not physical-keyboard or visual acceptance.
- `build-runners.log`: twelve launcher fixtures, Cim plugin/environment and
  failure-status propagation pass.
- Independent final source/test review found no blocker. Stable 798-file source
  manifest: `9430b43fb058321df5cd2861c1f069bb40a42c37c2633a56a6431135c50195c3`
  in `unit1-source.json`; rechecked after both profiles. Diff check passes.

- `menu-red.log`: missing Menu_Item cue reproduced (expected one, actual zero),
  with 3/4 focused suites passing and no infrastructure/diagnostic error.
- `menu-final-focused.log`: all 4 suites, 92 cases, 912/912 assertions pass.
- `final-{debug,release}.log` and matching receipts: each profile passes all
  eleven maintained tasks with 119/119 suites, 1,175 cases and 87,374/87,374
  assertions, zero failures/errors/diagnostics and exit 0. These supersede the
  earlier FR-02-only totals. Final source/test changes after the prior gate pass
  were two line wraps; both complete profiles were refreshed afterward.
- Final 798-file source/test/build-input aggregate:
  `02525ba69ca0518f53ee3184edda58e7f6044dc46990d698b99141e8f69e6ed4`.
  `final-source-before.json` and both profile source-after manifests match.
  Independent state/traversal and menu geometry/test reviews found no blocker.
  Added source/test lines satisfy the 80-column guide; diff check passes.
  `final-receipt.json` and `final.diff` collect this bounded checkpoint.

Continuation evidence (FR-03b):
- `fr03b/red.log` and `red-expander.log`: baseline missing promotion reproduced
  independently for all six owners; 3/8 suites passed, 982/987 assertions.
- `fr03b/green2.log`: initial implementation, 8/8 suites, 140 cases,
  1,170/1,170 assertions.
- `fr03b/green3.log`: changed-control suites passed, but an existing native
  Editor test reported retryable Session teardown at QUIESCE_WINDOW_REGISTRY.
  Its failed child remained waiting and was explicitly terminated; no success
  receipt is attributed to that run. An overlapping retry encountered generated
  registry duplication and was discarded as a harness error. The owned runner
  restored the registry and Xvfb before the clean rerun.
- `fr03b/green3-clean-repeat.log`: unchanged-source clean rerun passed 8/8,
  140 cases and 1,170 assertions.
- `fr03b/boundaries3.log`: 8/8 suites, 144 cases, 1,198/1,198 assertions;
  List first/second adapter-count ABA, callback destruction, Combo projection/
  callback failures and newer focus/hidden intent, Tab callback root destruction.
  Earlier boundary attempts caught and corrected test-only warnings and a
  derived Tab fixture that bypassed its focusable constructor.
- Independent FR-03b state/failure review found no production blocker.

FR-04 continuation evidence:
- `fr04/red2.log`: 7/9 suites passed; odd-toggle geometry and List overflow
  assertions failed, with no infrastructure or diagnostic error.
- `fr04/red-other.log`: independently reproduced Field overflow after its normal
  target/radius/clip checks passed.
- `fr04/green.log` and `green2.log`: exposed the hidden Tab direct-draw omission;
  the second named the exact hidden-state stage. The existing layout contract
  justified its early visibility guard rather than weakening the regression.
- `fr04/green3.log`: 9/9 suites, 161 cases, 3,376/3,376 assertions, zero errors/
  diagnostics. Includes all nine external-ring paths plus direct private-helper
  origin/extent/endpoint boundaries through the existing test-only Widget.Tester.
  No production observation or fault-injection API was added.

Final continuation receipt:
- `continuation-{debug,release}.log` and their receipts: each profile passes all
  eleven maintained tasks, 119/119 suites, 1,186 cases and 89,030/89,030 assertions;
  zero errors/diagnostics and exit 0. The full runs include text-editor, provider,
  callback, concurrency/stress, teardown and API/package-boundary checks.
- `continuation-build-runners.log`: twelve launchers, default/absolute/
  space-containing roots, Cim plugin/environment and failure-status propagation
  pass with exit 0.
- `continuation-source-before.json` and both profile source-after manifests
  match across 798 source/test/build inputs:
  `8d4cd7e9fad69d2a92d660692e17b0daf71de638364b9da20d43833b19cfbb40`.
- Independent state/failure and numeric/draw-boundary reviews found no blocker.
  Added source/test lines meet the 80-column guide and the final diff check passes.
  `continuation-receipt.json` and `continuation.diff` collect the final checkpoint.
  Earlier failed/transient/harness logs are retained rather than reclassified.

Final reverse-Tab follow-up receipt (supersedes current build totals above):
- `reverse-tab-{debug,release}.log` and receipts: each passes all eleven tasks,
  119/119 suites, 1,190 cases and 89,064/89,064 assertions, zero errors/
  diagnostics and exit 0.
- `reverse-tab-build-runners.log`: all twelve launchers and three root-path
  variants pass, preserving plugin/environment and failure-status propagation.
- `reverse-tab-source-before.json` and both source-after manifests match across
  798 source/test/build inputs:
  `393af45b60a338aadbd3cd2c25596ffc24e582623198d663e430f8fe014670dd`.
- `reverse-tab-receipt.json` and `reverse-tab.diff` collect the verified complete
  worktree checkpoint. Source review, added-line limits and diff check pass.
- No Nimf rebuild/relink or application restart is claimed by these automated
  Guiyom receipts. The later maintainer report follows rebuild instructions,
  without independently proving the loaded artifact identity or backend.
  No repository publication is implied.

## Maintainer-Reported Physical Acceptance

2026-10-07 UTC, current Nimf Settings environment, previously identified as
4K at 2x. The following are the maintainer's reported results, not independently
instrumented observations. The running build identity, loaded library and
backend were not separately verified by this documentation closeout.

| UTC report | Check | Reported result |
| --- | --- | --- |
| 23:15:40 | Mouse sidebar selection | The prior right-side green focus line disappears. |
| 23:16:23 | Arrow-key list navigation | The keyboard focus ring becomes visible. |
| 23:16:57 | Native deactivate/reactivate | Indication disappears and returns as expected. |
| 23:17:38 | Forward Tab from the list | The new right-side target shows its cue; the old cue disappears. |
| 23:52:34 | Shift+Tab after rebuild instructions | Reverse traversal works, including left-list wrap to the last toggle and onward upward traversal. |
| 23:53:21 | Toggle outline geometry | The outline is symmetric. |
| 23:53:45 | Pointer click on the toggle | The focus ring disappears. |
| 23:55:07 | Space after pointer suppression | The switch changes state with its focus ring visible. |

The initial reverse-Tab failure at 23:18:53 remains part of the evidence history;
the later passing result closes that reported interaction check after FR-03c.
The eight checks close this bounded manual session. They do not approve all menu
visuals, other controls, both themes, fractional/independent text scales, clipping
conditions or platforms. Those reviews remain batched future work. This
documentation-only acceptance record changes no source, test or build artifact.

## Remaining Decisions and Exact Resume

The proven defect repairs and FR-03d presentation follow-up have complete
automated receipts. The maintainer accepted the observed focused-shadow
appearance in the bounded current-environment check; earlier reported acceptance
retains its recorded scope. The complete source inventory does not mean every
possible focus policy or visual target has been decided. Remaining work is explicitly bounded:

1. Batch remaining native visual review for menus, other controls, themes,
   fractional/independent text scales, contrast and constrained clipping.
   The eight reported current-environment checks above are complete and need
   not be restarted absent a relevant change. Preserve accepted Button/
   Image_Button geometry meanwhile.
2. Decide only if desired whether List_View should indicate the current row
   instead of its viewport, and whether choice controls should surround the
   entire labeled target instead of their indicator/track. Existing targets stay.
3. Decide any broader unhandled/modifier/text-input/always-show modality policy
   before implementing it. Accepted local control keys are already covered.
4. Decide any change to hidden semantic-focus admission/retirement or
   Text_Field non-primary-pointer focusing separately. Current behavior stays.

Exact resume: a remaining batched physical review or explicit policy choice
above. The reported focused-shadow check is complete within its stated scope;
physical shadow restoration and broader theme/platform coverage are not inferred.
No new implementation is selected without follow-up evidence or choice.
Do not restart the completed source audit
or alter GPU/CPU work from this checkpoint. Publication remains outside these
validation results.
