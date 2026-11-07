# Theme Presets Roadmap

## Current Checkpoint

- **2026-10-12 Hyperlink state colors: implemented; physical visual review
  pending.** Canonical Hyperlink Normal is blue, Hovered cyan, and Pressed
  red in both Light and Dark. Light uses darker cyan/red to meet ordinary
  text contrast, while Dark uses bright cyan and light red; Disabled and
  its underline/focus cues are unchanged. The precise RGB selections are
  owned by [UI Design Guide section 11](../UI-DESIGN-GUIDE.md#11-color-and-contrast).
  There is no Visited state, URI history or widget-specific palette.
  Guiyom Theme owns the same four-state values, and the existing Window Theme
  path publishes immutable resolved colors; LCBS, DCTR and EBRA add no
  mechanism. The Theme Model test checks all six selected swatches exactly
  and preserves the 4.5:1 text-contrast guard for all four states against
  each Light/Dark Window, View and Surface canvas. FreeBSD Xvfb Debug
  and Release `rake test` both passed **120/120 suites, 1,254 cases and
  94,052/94,052 assertions**, zero failures, errors or diagnostics; the
  Debug warning-as-error `rake test-build` and
  `rake verify-theme-boundaries` / `rake verify-ada-sdk-interface` passed.
  Physical visual perception in native Light/Dark About remains an
  operator acceptance gate; automated contrast checks do not replace it.

- **2026-10-11 VB-01 automated complete; native visual gate open.**
  The Window-owned Palette now separates the Window clear role
  (`background`) from editable/list document content
  (`view_background`). Canonical Light uses #F3F3F3 / #FFFFFF and Dark
  #242424 / #1B1B1B, with unchanged accents, item-state colors and disabled
  Text_Field face. List_View paints one opaque positive-area viewport before
  item overlays, including an empty adapter; failed arrangement paints none.
  Text_Editor paints one bounded viewport even before staged publication,
  without allowing stale paragraphs. Enabled Text_Field retains its view color
  under focus, with ordinary focus cues unaffected. One existing Window Theme
  value/revision and paint-only LCBS invalidation own both roles; immutable
  Render_Batch commands reuse the current Renderer/DCTR handoff and EBRA
  execution boundary. No global state, per-item/document traversal, secondary
  Theme owner, cache, queue, or new native command was added.

  Regression-first FreeBSD/Xvfb debug RED: 117/120 suites, precisely three
  presentation assertions failed (List_View, Text_Editor, Text_Field), no
  runtime errors/diagnostic failures. Matching-source debug and release GREEN:
  each 120/120 suites, 1,247 cases, 94,030/94,030 assertions with zero
  failures/errors/diagnostics. Warning-as-error test-build, Ada SDK/Theme
  dependency and C ABI verification, demo, Text_Editor acceptance/IME probe,
  C static/shared, Ada shared consumer, and detached systray/build gates pass.
  Logs: `build/tmp/view-background/{red,green-debug,green-release}.log`.
  Theme Model and UI guide own the normative colors and draw contract.

  **Exact next step:** operator checks Light/Dark appearance and contrast on
  an actual graphical backend, including a custom Window background distinct
  from the List_View, Text_Editor and focused/unfocused Text_Field surfaces.
  FreeBSD Xvfb acceptance does not imply physical/native visual or macOS/
  Windows acceptance. No further automatic implementation remains selected.

- **2026-10-07 automated implementation complete: Radio_Button / Check_Box density.** The maintainer
  selected and implemented shared component vertical padding 4 after reviewing GTK 3/4,
  Qt Fusion and WPF/WinUI source defaults. Existing Window Metrics now supplies
  `check_radio_padding_vertical`; generic padding 6, indicator 16,
  Expander header 24/2 and all other control policies remain unchanged. The intrinsic
  row remains max(measured label, indicator) plus twice this padding, with
  saturating arithmetic. Canonical content 19 gives row 27; indicator-only
  content 16 gives 24. These examples are not a universal font or accessibility
  guarantee. Explicit compact 2/1/0 remains application choice under UI guide
  section 8. No Widget-local override, density framework or new execution owner.
  This is a GTK4-like density choice, not a universal toolkit standard:
  [GTK 4.14.5 Default](https://github.com/GNOME/gtk/blob/4.14.5/gtk/theme/Default/_common.scss#L2413-L2430)
  uses vertical padding 4, whereas
  [GTK 3.24.38 Adwaita](https://github.com/GNOME/gtk/blob/3.24.38/gtk/theme/Adwaita/_common.scss#L2800-L2831)
  uses 2. Toolkit indicator, label and hit-region formulas differ; Guiyom
  preserves its own full-row activation and independent component geometry.
  The red debug test-build failed on the missing field before production
  changes. Final regressions cover both controls across 60 display/font/padding
  combinations, including fractional scales, long multiline/fallback labels,
  Light/Dark state colors, selected/disabled/focus geometry and full-row hit
  edges; independent 200% text scaling; empty indicator-dominated labels,
  parent-forced tiny constraints, zero and maximum padding, negative invalid
  representation, equality and real Window revision/invalidation/no-op behavior.
  Button, Switch, Text_Field, populated Combo/Tab/Menu and expanded Expander
  measurements remain unchanged by the new field. Existing lifecycle, keyboard
  and pointer cancellation suites also pass. Resolution remains bounded O(1)
  with no allocation, new cache, owner, queue or production test hook.
  C exposes no Theme Definition/Metrics setter, so no C API was invented;
  C-created controls use the same canonical policy as Ada-created controls.

  Matching-source FreeBSD debug and release each pass 119 suites, 1,171 cases,
  86,806 assertions, zero failures/errors/diagnostics and compiler warnings.
  Both profiles pass canonical `rake test` and all eleven maintained gates,
  including demo/Text_Editor builds and IME probe, Ada SDK/Theme verifiers,
  C ABI/static/shared C smoke, shared Ada smoke and detached tray/build checks.
  The 12-launcher fixture and `git diff --check` pass. Evidence is retained under
  `build/tmp/choice-density/`, with before/after 797-file manifests and aggregate
  `93cdfe2be0c8816c4a713d29f63ebd22a42d2256c9daa79642a92eb8acae955d`.
  Independent source/test/document/receipt review is approved with no blockers.
  Exact resume: maintainer physical Light/Dark and integer/fractional visual
  acceptance. No physical UI pass or additional platform runtime acceptance is
  inferred. The maintainer authorized the local commit at 14:43 UTC.
  Pushing remains out of scope.

- **2026-10-07 automated implementation complete: compact Expander header.**
  **Policy closeout at 05:42 UTC:** the maintainer confirmed the general
  default minimum 24/padding 2 plus explicitly selected compact Theme policy.
  The existing fields already permit, for example, minimum 0/padding 1; no new
  API, preset framework or application exception is needed. UI guide section 8
  now distinguishes the standard accessibility target from permitted compact
  values and owns the WCAG/WCAG2ICT qualifications. Smaller targets are not
  automatically AA-conforming; a 21-high, zero-gap aligned row arrangement fails
  the spacing exception. No new visual acceptance is inferred.

  Closeout scope is the UI guide, Theme model, this roadmap and one regression
  extension. The earlier 36-combination matrix selected custom values but used
  multiline titles, so a targeted single-line check now selects minimum 0/padding
  1 and verifies the measured-content formula without the canonical floor, then
  restores the canonical Theme. Production code and canonical values are unchanged.
  Matching-source FreeBSD debug and release each pass 119 suites, 1,169 cases
  and 86,288 assertions, with zero failures, errors, diagnostics or compiler
  warnings; all eleven downstream gate tasks and the 12-launcher fixture pass.
  Independent policy/source review approves this closeout with no requested
  changes. `git diff --check` passes. Evidence is retained as `policy-*` under
  `build/tmp/expander-density/`, including the closeout receipt and matching
  before/after 797-file manifests. The closeout source/test aggregate is
  `a8499dc7292ccd85653f9f987063939809ef200a10f3fc0d353ca6b16a69cdae`;
  the earlier implementation aggregate below remains historical evidence.
  The portfolio's validation count is synchronized to this closeout.
  Exact resume remains maintainer physical Light/Dark and integer/fractional
  visual acceptance; no runtime visual pass is inferred. The maintainer
  authorized the local commit at 06:12 UTC; pushing remains out of scope.

  Existing Window-owned Metrics now supplies `expander_header_minimum_height`
  and `expander_header_padding_vertical`, canonically 24 and 2 logical units
  in both Light and Dark. The [Theme contract](../architecture/theme-model.md)
  owns measurement, zero-value and invalidation semantics. Actual measured title
  and indicator remain the content floor. Horizontal geometry and expanded-body
  bottom padding retain their independent existing values; application container
  gap is unchanged. No application-specific policy, Widget-local override, density
  framework, cache, provider, execution owner or production test hook was added.
  C exposes no Theme Definition/Metrics setter, so no C record/API was invented;
  C-created and Ada-created Expanders consume the same canonical Theme.

  The canonical disclosure uses the UI guide's 24-unit baseline accessibility
  target, below its general 32-unit desktop recommendation; touch or
  imprecise-pointing hosts can select larger Theme metrics. Reference inspection
  found GTK's 16-unit disclosure indicator without a corresponding 32-unit header
  rule and WPF's zero HeaderSite minimum with a 19-unit indicator:
  [GTK 4.16 Default](https://github.com/GNOME/gtk/blob/4.16.0/gtk/theme/Default/_common.scss#L3308-L3332),
  [WPF](https://github.com/dotnet/wpf/blob/main/src/Microsoft.DotNet.Wpf/src/Themes/XAML/Expander.xaml).
  These are different theme choices, not a universal height standard. Guiyom's
  native 14-unit sans-serif probe measured a 19-unit title, producing header 24
  instead of 32. An application gap of 4 therefore gives row pitch 28 logical
  units, or 56 physical pixels at 2x; this is an illustration, not a GTK pixel
  clone or consumer-specific target.

  Regression before production changes failed exactly on title 19/header 32/
  expected 24. Final tests cover the shared measure/arrange/draw/hit boundary,
  expanded/collapsed geometry and independent body padding; 36 combinations of
  1x/1.25x/1.5x/2x display scale, font 14/28/56 and minimum/padding policies;
  independent 200% text-scale refresh at unchanged 1.25x display scale; long
  multiline labels; zero and maximum extents; invalid representations; field
  equality; and real Window revision/invalidation/no-op behavior. Existing
  keyboard, pointer-cancellation, focus, animation and lifecycle suites still pass.
  New metric resolution has bounded O(1) work and no allocation. Saturation and
  failure rules reuse existing layout/Theme owners; DCTR/LCBS/EBRA are unchanged.

  Matching-source FreeBSD debug and release each pass **119/119 suites,
  1,169 cases and 86,286/86,286 assertions**, zero failures/errors/diagnostics
  or compiler warnings. Both profiles pass canonical `rake test`, demo and
  Text_Editor acceptance builds, IME probe, Ada SDK/Theme verifiers, C ABI,
  static/shared C smoke, shared Ada smoke, detached tray and tray acceptance
  build. The 12-launcher fixture and `git diff --check` also pass.
  Evidence: `build/tmp/expander-density/`, including retained red/intermediate
  logs, final debug/release receipts and before/after source manifests.
  The 797-file source aggregate (prior-manifest JSON method) is
  `4764de530682461642811a40c0b20d33c94f0d5c36206166f1eff3a0106b6b5e`
  validated against parent HEAD `575ae52c697770366628edfa6a48c7ff367f9a5b`.
  All preexisting uncommitted Text_Editor/font source and tests are preserved.

  Final independent source/test/document review is approved with no blockers.
  Exact resume: maintainer Light/Dark and integer/fractional-scale physical
  visual acceptance.
  Automated runtime evidence is FreeBSD-only. The local commit is authorized
  after completed validation and review; pushing and unrelated operator-only
  gates remain outside this slice.

- **2026-09-29 filled Expander disclosure implemented.** The common triangle
  helper now preserves the exact center of odd/even indicator slots and complete
  multiline headers. Collapsed points right; expanded points down. This
  supersedes the two-line chevron geometry below while preserving Theme state
  colors, focus, input, measurement, and animation. The
  [shared Scroll_Bar checkpoint](scroll-bar.md#current-checkpoint) owns debug/release
  build, regression, pixel evidence, and the exact native Light/Dark/HiDPI review.
  The existing hover-appearance deferral remains separate. No new Theme token,
  Widget state, owner, queue, or cache is introduced.

- 2026-09-25 native visual review does not accept the current Expander hover appearance.
  The surface-only hover implementation remains functionally valid and tested, but its
  visual treatment is deferred for a later focused Light/Dark Theme pass rather than
  being iterated further now. Keep hover semantics, disclosure geometry, focus, and
  activation behavior separate when that review resumes.

- 2026-09-25 Expander hover-semantic follow-up: native review and focused comparison
  with Expander-class controls favor surface-only pointer hover feedback. The shared
  Expander therefore keeps its resting disclosure foreground on `text_muted` for both
  Normal and Hovered states while `control_bg(Hovered)` remains the sole pointer-hover
  visual change. Pressed continues to use `control_fg(Pressed)` plus
  `control_bg(Pressed)`, Disabled continues to use `control_fg(Disabled)`, and keyboard
  focus remains the independent external focus ring. This supersedes only the hover
  foreground portion of the 2026-09-19 repair below; it does not reopen geometry, input
  routing, focus, animation, or Theme schema. No new state, palette role, allocation,
  task, queue, cache, DCTR command, LCBS authority, or EBRA primitive is introduced. Canonical
  debug `rake test-build` and `rake demo-build` pass. In the Xvfb run,
  `Tests.Theme_Interaction_States` passes with the new stable-hover assertion; the three
  unrelated suite failures are two XCB connection errors and the existing
  `Tests.Thread_Stress` native-size prerequisite.

- 2026-09-24 focus-visible input/presentation closure: semantic focus and the
  keyboard focus indicator are now separate Widget state. `Focus.Context` remains the
  sole logical focus authority; `focus_visible` is only a bounded presentation mirror.
  Tab/Shift-Tab and ordinary programmatic keyboard focus publish the indicator, while
  left-pointer focus keeps semantic focus but suppresses the keyboard ring. Re-requesting
  the same focused Widget may change only `focus_visible`, without synthesizing
  Focus_Out/Focus_In or restarting Text_Field/Text_Editor Cim activation. Button_Base
  owns the common pointer rule for Button, toggles, Hyperlink, Image_Button, menu items,
  and Combo_Box; List_View, Split_Pane, Tab_View, Text_Field, Text_Editor, and Expander
  use the same policy at their existing pointer owners. Menu pointer hot-switching also
  preserves hidden pointer focus while keyboard menu movement remains visible. No input
  modality manager, global state, task, queue, cache, DCTR command, or EBRA owner was added.

  Focus painting is again one backend-neutral, transparent-fill solid external
  `Round_Rect` border separated from the ordinary control boundary by the existing
  focus offset. The previous Button-only two-band halo is therefore superseded rather
  than generalized. `focus_visible` affects paint only: measure/layout/hit testing,
  semantic focus, caret/selection, and Cim authority are unchanged. Focus retirement
  clears both semantic and visible mirrors in the existing Widget focus handlers.

  Validation: the complete debug `guiyom_tests.gpr` graph compiles, binds, and links
  warning-as-error. Xvfb passes the focus-relevant suites, including Combo lifecycle/
  popup, Expander lifecycle, Hyperlink, Image_Button, Menu presentation, Split_Pane,
  Tab_View, Text_Editor, Text_Field, Theme Button/Combo/Control/Expander/Interaction,
  and Widget lifecycle. The Text_Editor regression additionally proves that toggling
  keyboard-visible presentation on the same focused editor preserves its exact input
  revision, activation epoch, and Cim provider focus. The full Xvfb runner still has
  unrelated Session/font-sharing, Thread_Stress native-size, Tooltip stress, and XCB
  teardown failures; no full-run PASS is claimed. `rake test-build` remains blocked
  before Guiyom compilation by the protected Skia `args.gn` boundary. Release changed
  sources compile warning-as-error through the link phase, which is blocked only because
  release Skia archives are absent on this host. Theme/Ada SDK verifiers and
  `git diff --check` pass at this checkpoint. The authorized native `rake demo`
  review on 2026-09-24 confirms the intended behavior: keyboard focus shows the
  indicator, pointer focus preserves semantic focus while suppressing the keyboard
  ring, and Text_Field/Text_Editor editing remains normal. The operator accepts this
  focus-visible behavior functionally but reports that the current focus-ring shape is
  still visually somewhat distracting. Ring shape/offset/thickness/color refinement is
  therefore explicitly deferred to a later bounded Theme visual-polish review and does
  not reopen focus semantics, input authority, Cim integration, or this completed slice.
  This focus slice is complete and no longer owns the project resume.

- 2026-09-19 Expander visual consistency repair: native review found the
  disclosure mark visibly stair-stepped and the header hover unlike the shared
  control language. A complete Expander render/input audit traced the visual
  defects to three Widget-local special cases: the disclosure was synthesized
  from five rounded rectangle bands, hover/press changed the indicator to
  `primary_bg(Normal)`, and header feedback used a sharp-cornered `Rect`. The
  repair replaces the banded shape with one conventional round-ended two-stroke
  chevron using the existing bounded backend-neutral `Line` command (right when
  collapsed, down when expanded), uses the existing control radius for a rounded
  header interaction surface, keeps the resting chevron on `text_muted`, and
  resolves hover/press/disabled foreground through `control_fg(state)`.
  `control_bg(state)` remains the interaction fill and Primary/accent no longer
  leaks into Expander hover. Keyboard focus remains the independent existing
  external `focus_ring`.

  The same audit found input-routing defects hidden behind the visual mismatch.
  Header hit testing checked only Y, an outside-header hover transition could
  forward one motion to the base Widget twice, child pointer capture was not
  given priority over header hover, and the title Label remained hit-testable so
  Window hover ownership could stop at that child instead of delivering an
  Expander-level `Mouse_Leave`. One `pressed` bit also conflated keyboard and
  pointer activation. The title Label is now passive, matching the Button's
  composed-label ownership pattern. Expander uses one full-bounds header
  predicate, forwards each non-header/captured-child motion exactly once, and
  replaces the ambiguous bit with two bounded internal booleans (`key_armed` and
  `pointer_armed`). Pointer ownership therefore survives leave/outside motion
  while pressed visuals retire outside the header; release outside cancels
  activation without leaking a synthetic release to content, keyboard activation
  is unaffected by pointer motion, and only the left pointer button can arm the
  header. Input reset/focus retirement clears both activation sources. This is
  the minimum state required to distinguish two independently cancellable input
  sources; no task, queue, registry, cache, allocation, public API, Theme token,
  renderer primitive, native handle, or backend dependency is added.

  Disclosure work stays O(1): exactly two connected Line commands regardless of
  control size or perimeter. Stroke width and endpoints are scale-aware and
  bounded; one- and two-pixel indicator extents are explicitly covered so tiny
  Theme metrics cannot wrap, underflow, or collapse both strokes. Layout,
  content ownership, expand/collapse semantics, the 180 ms bounded animation,
  and lifecycle/failure handling are otherwise unchanged. LCBS still owns Widget/
  Theme state, DCTR carries existing immutable bounded draw commands, and EBRA is
  unchanged.

  Deterministic coverage now fixes collapsed/expanded chevron geometry, rounded
  neutral hover/press feedback, absence of Primary accent leakage, keyboard/
  pointer source separation, full-bounds hover retirement, non-left rejection,
  release-outside cancellation, scale-2 geometry, and extreme indicator clamps.
  A focused current-Clair build that intentionally excludes the unrelated CIM
  consumer from the temporary validation closure passes warning-as-error in
  debug and release. Under Xvfb both profiles pass the complete focused Expander
  set: **3 suites / 16 cases / 71 assertions, 71/71 passing**. Both
  `git diff --check` and `rake verify-theme-boundaries` PASS at the final commit
  gate.

  Current full-repository validation is blocked outside this Expander slice:
  sibling CIM no longer builds against the newest committed Clair
  `Dynamic_Library` contract (`cim-runtime.adb` still supplies `chars_ptr` where
  Clair now requires `String`). Guiyom does not modify or bypass CIM ownership
  here. During this validation Guiyom's own eventfd callers were also brought to
  the current `Clair.IO.Byte_Count` contract; their focused debug/release suites
  pass separately and the portfolio validation context records that prerequisite.
  The exact Guiyom-local resume after the sibling CIM compatibility repair is an
  operator `rake demo` visual acceptance of collapsed/expanded chevrons and
  hover/press behavior in Light/Dark, together with the preceding Check Box and
  Radio Button refinements.

- 2026-09-19 Check Box visual repair: concrete native review rejected the
  checked mark as mosaic-like and the pointer hover as visually awkward. Audit
  confirmed that Check_Box.on_draw assembled the mark from five tiny rounded
  rectangles and also replaced the ordinary border with primary_bg(Normal) on
  hover/focus even though focus already has its own external ring. The repair
  keeps the accepted rounded-square body geometry exactly unchanged, preserves
  the existing neutral control_bg(Hovered) state fill, and keeps the ordinary
  body border at palette.border. The checked mark is now one conventional
  asymmetric tick: a short downstroke followed by a longer rising stroke. It is
  published as exactly two fixed-size backend-neutral Line render commands,
  with bounded scale-aware stroke width; Skia realizes each line with a round
  cap using a copied Paint so stroke state cannot leak to later commands. This
  adds no Theme token, Widget state, task, registry, allocation proportional to
  scale/perimeter, native handle, or Display dependency. LCBS still resolves
  Widget/Theme state, DCTR carries only immutable bounded draw commands, and EBRA
  executes them through the existing Renderer boundary. Deterministic
  Tests.Theme_Interaction_States now fixes the one rounded-square plus two-line
  check geometry and verifies that hover changes only the neutral fill while
  retaining the ordinary border. Debug and release warning-as-error direct test
  compilation and linking PASS, debug/release test-skia PASS, and the
  no-display debug run executes 109 suites / 749 cases with all 3,748/3,748
  assertions passing; its 21 suite errors are the existing XCB/display
  authorization boundary. Canonical Rake now keeps GN/Ninja output under the
  build-owned Skia tree, so the former protected `third-party/skia/out/.../args.gn`
  regeneration boundary is no longer a build blocker. The sibling-Clair API mismatch
  is also closed:
  Guiyom's optional systray adapter follows the current `Event_Loop.get_depth`
  spelling, and direct warning-as-error debug/release demo builds pass against
  current Clair source. Native `rake demo` visual recheck of the repaired Check Box
  is therefore the exact next acceptance point. This Check Box slice does not
  reopen the accepted corner radius or control metrics.

- 2026-09-19 Radio Button visual consistency repair: a complete Radio_Button
  render-path audit found that the circular indicator had diverged from the
  shared control language in three places. Checked Radio Buttons used
  `palette.background` plus a `control_fg` outline, unchecked hover/focus
  replaced the ordinary outline with `primary_bg(Normal)`, and the selected dot
  used the interaction-varying `primary_bg(state)`. That made the Radio Button
  body, selection color, and hover transition unlike Check Box, Button, and
  Combo Box even though no separate Radio-specific Theme contract exists. The
  repair removes those special cases: the outer circle always uses
  `control_bg(state)` with `palette.border`, the selected dot uses
  `control_fg(state)`, and keyboard focus remains the existing independent
  external `focus_ring`. Selection is still explicit through dot presence rather
  than fill color alone. Indicator extent, circular geometry, inner-dot size,
  hit testing, grouping semantics, and layout are unchanged. The render cost
  remains bounded at one outer Round_Rect plus one selected-dot Round_Rect and
  the pre-existing optional focus command; no Theme field, Widget state, task,
  cache, registry, allocation, renderer primitive, native handle, or backend
  dependency is added. This remains a LCBS Widget/Theme presentation decision;
  DCTR command semantics and EBRA ownership/presentation boundaries are unchanged.
  `Tests.Theme_Interaction_States` now fixes selected-normal, selected-hover, and
  unselected-hover semantics and explicitly rejects Primary/accent leakage into
  the dot/hover treatment. Debug and release warning-as-error test builds PASS,
  both no-display runs execute 109 suites / 749 cases with all 3,750/3,750
  assertions passing and only the unchanged 21 XCB/display-environment errors,
  direct debug/release demo builds PASS, and `rake verify-theme-boundaries`
  PASS. Sonbal's protected Skia GN output still prevents the canonical Rake
  build chain there; the operator's normal `rake demo` is the exact native visual
  acceptance point for the Radio Button together with the preceding Check Box
  refinement.

- Historical status, superseded by the 2026-09-24 focus-visible checkpoint
  above: native review on 2026-09-12 accepted the Button two-band halo with
  muted sage green `#6A8066` (`106, 128, 102, 255`) as the then-current interim focus
  baseline because it is better than the preceding cool-gray version, while also
  recording that the maintainer still sees unresolved visual issues and intends
  another Theme review later. Button replaces only its solid focus border with a
  bounded two-band halo behind the complete painted footprint; other focused
  Widgets retain the committed solid-ring geometry but use the same sage focus
  color. Width 2, outward centerline offset 2, Button relief, halo geometry/alpha,
  and focus/input semantics remain unchanged. The outer band reaches approximately
  three logical units beyond the Button at 40% of the Theme focus alpha, while the
  inner band reaches approximately one logical unit beyond the Button at 75%.
  Their overlap yields about 85% effective alpha in the inner visible band;
  against the canonical Light `surface` (`#FAFAFA`) and Dark `surface` (`#232323`)
  this preserves approximately 3.18:1 and 3.03:1 contrast respectively. Both
  layers are fill-only `Round_Rect` commands emitted before the existing Button
  relief/body, so the Button face is not tinted and no blur, renderer primitive,
  Theme field, backend dependency, allocation, or layout/hit-test change is
  introduced. Debug/release warning-as-error test and demo builds PASS;
  `Tests.Theme_Button_Relief`, `Tests.Theme_Control_Metrics`, and
  `Tests.Theme_Model` PASS in both full Xvfb runs, and each run remains 96/97
  suites with 3,601/3,602 assertions, with only the pre-existing
  `Tests.Thread_Stress` native-size prerequisite failure. Do not generalize the
  Button halo to other Widgets merely because this checkpoint is accepted; the
  remaining visual dissatisfaction is intentionally deferred to a later bounded
  Theme review. This focus slice is closed and no longer owns the project resume.
- The immediately preceding committed 2026-09-12 focus checkpoint replaced the
  dashed line style with a reversible solid-ring baseline after native review
  found the dashed treatment visually out of place. Its Light/Dark color is cool
  gray `#737A82` (`115, 122, 130, 255`), which the maintainer judged unusual but
  better than the preceding medium blue `#4178B8`. Width 2, Button full-footprint
  enclosure, Button relief, and all interaction semantics remained unchanged. At
  that checkpoint focused Button, Text Field, Combo Box, Check Box, Radio Button,
  Switch, Expander, List View, and Tab View emitted the existing solid
  `Round_Rect` as a transparent-fill border instead of `Dashed_Round_Rect`;
  canonical `focus_ring_offset` moved from 1 to 2 so the
  2-logical-unit stroke leaves approximately one logical unit of visible
  separation from the ordinary control boundary. No render-command schema or new
  Theme role is added, and `Dashed_Round_Rect` remains available during this
  visual trial so rollback stays small. The color still provides about 3.88:1
  contrast against Light `#F2F2F2` and 3.22:1 against Dark `#2C2C2C`, preserving
  the current 3:1 keyboard-focus target. Debug/release direct warning-as-error
  test and demo builds PASS. Both full Xvfb runs reach 96/97 suites and
  3,601/3,602 assertions with only the pre-existing `Tests.Thread_Stress`
  native-size prerequisite failure; one initial debug Xvfb run also hit a
  transient `Tests.Display_Xcb` connection error, which passed on the immediate
  rerun. Native review accepted this solid candidate as the then-current interim
  baseline because it is cleaner than the preceding dashed form, while also
  recording that the remaining outline still looks somewhat visually busy. The
  UI design guide therefore keeps line style and exact offset provisional rather
  than promoting this checkpoint to a final focus style. The bounded follow-up
  for a future Theme review is to investigate whether focus can be communicated
  more quietly through an existing shadow/depth visual language without weakening
  keyboard-focus visibility, contrast, geometry stability, backend neutrality, or
  bounded render cost. No shadow/depth focus implementation is part of this
  checkpoint. This solid-ring slice is committed as the current best baseline and no
  longer owns the project resume.
- The immediately preceding bounded Button focus/relief follow-up was accepted
  with medium blue `#4178B8`: the Button focus boundary encloses the full painted
  footprint including bottom relief, and native review found that geometry/color
  combination better than the prior body-only blue-gray treatment. The Light
  neutral transition (`#F2F2F2` Normal -> `#FEFEFE` Hovered, `#DEDEDE` Pressed),
  global dash cadence/stroke, enabled Button relief, and Disabled Button
  presentation remain accepted. The subsequent cool-gray step reopened color
  only before the current solid-line follow-up.
- Earlier on 2026-09-12 the dashed focus candidate was implemented. Focused
  Button, Text Field, Combo Box, Check Box, Radio Button, Switch, Expander, List
  View, and Tab View at that checkpoint published one backend-neutral
  `Dashed_Round_Rect` render command instead of decomposing the ring into per-dash
  Widget commands. The renderer owned the bounded dash realization: three stroke
  widths on and two stroke widths off, so command count stayed constant with
  control perimeter and cadence scaled with the resolved focus stroke. The Skia
  implementation applied one dash path effect to a copied Paint, preventing
  dash/style state from leaking into later drawing. No Theme schema or layout
  geometry changed. That implementation remains available for rollback during
  the current solid-line visual trial.
- A later 2026-09-12 native follow-up accepted the dashed direction at that time
  but found the focus boundary incorrectly inset into ordinary borders. The focus
  geometry became explicitly external: `focus_ring_offset` is an outward
  centerline offset, and the canonical preset then used width 2 / offset 1 so the
  dashed inner edge visually met the ordinary border. Text Field, Combo Box,
  Expander, and Tab View were converted from inset to expanded geometry; Button,
  List View, and toggles already used external geometry. Tab View additionally
  published its focus command after the header clip was restored so the external
  part was not cut away. No measured Widget size changed. The current solid-ring
  candidate retains that external/full-footprint policy while testing offset 2.
- Architecture decision retained: keep `Guiyom.Theme.Definition` as the
  selection value; do not add a central `Theme_Kind`, preset registry, skin
  engine, or backend-to-theme binding.
- The visual direction is retro revival. The source references use comic-like
  graphic language, but Guiyom does not adopt decorative comic motifs or comic
  fonts. Canonical Typography remains the existing clean `sans-serif` intent.
- GTP-02 keeps the selected reference swatches: yellow `#FCE69F`, coral
  `#FDBEB9`, green `#E5F1CD`, white `#FEFEFE`, gray `#EAEAEA`, and black
  `#000000`, with bounded semantic derivatives. The current visual candidate
  uses muted sage green `#6A8066` for `focus_ring` in both Light and Dark. It is
  substantially darker and less saturated than the light green Primary/selection
  family, while focus remains structurally identifiable by its external boundary
  rather than color alone. It provides about 3.83:1 contrast
  against the canonical Light `#F2F2F2` control background and 3.25:1 against the
  canonical Dark `#2C2C2C` control background, satisfying the current 3:1
  keyboard-focus target. Shared
  control/menu outline remains CSS `Gray` (`#808080`) in both Light and Dark.
  Yellow and coral remain unassigned
  until a concrete semantic requirement uses them.
- Text Field and Combo Box no longer recolor their ordinary body border to
  `primary_bg(Normal)` when focused. Their body boundary remains `palette.border`
  and focus is represented only by the existing `palette.focus_ring` stroke.
  Combo Box keeps its existing pressed/expanded fill and indicator semantics.
  This removes the two-green-border emphasis while matching Button's separation
  between control boundary and focus indication.
- 2026-09-12 validation for the dashed focus candidate, including the
  external-attached geometry correction: debug/release warning-as-error
  `rake test-build` and `rake demo-build` PASS. The restricted headless runner
  keeps 2,874/2,874 assertions passing; its 22 suite errors are the existing XCB
  display-environment boundary. `Tests.Theme_Model`,
  `Tests.Theme_Interaction_States`, `Tests.Theme_Button_Relief`, and
  `Tests.Tab_View` PASS; XCB-dependent Theme metric suites reach only their
  pre-existing XCB connection boundary in this environment. Geometry tests now
  require Text Field/Combo Box/Expander/toggle/Tab focus commands to remain
  outside the ordinary border, and the Skia smoke test from the dashed-command
  implementation directly exercises the path-effect binding. That deterministic
  checkpoint preceded the authorized native follow-up recorded below.
- 2026-09-12 native follow-up accepts the general external attached dashed focus
  ring as a substantial improvement but identifies one Button-specific issue:
  the bottom focus dashes compete visually with the enabled Button's bottom-only
  3D relief/shadow. The bounded candidate now keeps the accepted relief, focus
  color, stroke width, outward offset, and 3-on/2-off dash cadence unchanged while
  making Button focus enclose the complete painted footprint. Its ring origin is
  stable at the ordinary external offset and its vertical extent includes the
  relief, so the bottom dash sits below the relief instead of on the body/relief
  seam; Pressed travel does not move that focus boundary. Headless regression
  fixes both normal and Pressed geometry, `Tests.Theme_Button_Relief` PASS,
  debug/release warning-as-error `rake test-build` and `rake demo-build` PASS,
  and both no-display runners execute 569 cases with 2,886/2,886 assertions PASS;
  their 22 suite errors remain the existing XCB display-environment boundary.
  The current Xvfb full run additionally passes `Tests.Theme_Button_Relief` and
  XCB-backed `Tests.Theme_Control_Metrics`, reaching 96/97 suites and
  3,600/3,601 assertions; its sole failure is the pre-existing
  `Tests.Thread_Stress` native-size prerequisite. Authorized native review then
  accepts this footprint adjustment as better than the previous body-only ring:
  the bottom dash reads outside the relief, and the Button-specific geometry is
  accepted without changing global dash cadence/geometry or Button relief.
- 2026-09-12 follow-up color review rejects the earlier muted blue-gray
  `#5F7894` as visually unsatisfactory while retaining the accepted dashed
  geometry. That candidate changed only the shared Light/Dark focus color
  to medium blue `#4178B8` (`65, 120, 184, 255`). It kept focus distinct from
  green Primary/selection and preserved the 3:1 focus target: approximately
  4.07:1 against Light `#F2F2F2` and 3.06:1 against Dark `#2C2C2C`. Debug/release
  warning-as-error `rake test-build` and `rake demo-build` PASS; both no-display
  runners retain 569 cases with 2,886/2,886 assertions PASS and only the existing
  22 XCB/display-environment errors. `Tests.Theme_Model` and
  `Tests.Theme_Button_Relief` PASS in both profiles. Authorized native review
  accepted the medium-blue candidate as better than the earlier muted blue-gray.
  That color/geometry follow-up closed at the time; the later cool-gray follow-up
  above reopens only the shared color after subsequent UI refinements.
- GTP-03/GTP-05 supply the current shape/depth contract: 8 logical-pixel common
  control radius, rounded-square Check Box geometry, circular Radio Button, pill
  Switch, a borderless bottom-only Button depth, and one-logical-pixel standard
  control outlines. Raised reserves two logical pixels of vertical depth; Pressed
  moves body/content down one logical pixel and retains one depth step. The former
  four-edge faux-3D bevel remains removed.
- GTP-04 adds a seventh `Theme Review` page to the widget-gallery demo. It puts
  Buttons, Text Field, Combo Box, checked/unchecked Check Boxes, on/off Switches,
  grouped Radio Buttons, and an Expander on one screen so native hover, press,
  focus, selection, outline, radius, and depth can be judged without navigating
  between unrelated demo pages. The 2026-09-12 follow-up now adds a real Disabled
  Button beside the enabled examples after the common Widget enabled contract was
  implemented; the earlier omission is no longer required.
- 2026-09-12 disabled-state follow-up: `Widget.is_enabled` / `set_enabled` now
  provide the semantic distinction that the earlier pointer-transparent demo could
  not express. Disabled Widgets stay visible, arranged, and pointer-opaque, reject
  new pointer/key input and keyboard focus, retire focus when disabled while
  focused, and continue to admit cleanup events. Existing standard interactive
  controls consume the existing `Visual_State.Disabled` palette rather than
  inventing a second disabled style mechanism. Disabled Menu actions now use this
  contract instead of pretending that disability means pointer transparency.
  Basics & Text replaces the confusing `Pointer-transparent Button` sample with a
  real `Disabled Button`; Theme Review also exposes a Disabled Button for direct
  visual comparison. Debug/release warning-as-error test/demo builds PASS,
  `rake verify-ada-sdk-interface` PASS, and the restricted FreeBSD runner executes
  568 cases with 2,884/2,884 assertions PASS; its 22 suite errors remain the
  existing XCB authorization/environment boundary. Disable cleanup also retires
  active Scroll_Bar drag state and closes an expanded Combo_Box popup before a
  later re-enable can admit new input. The subsequent visual pass keeps the
  existing Disabled background but makes Button disability explicit without a
  pattern layer: the raised underlay is omitted, the flat body occupies the full
  allocation, the border is blended halfway toward the Disabled background, and
  the text region is composited once with a 50% Disabled-background mask so its
  contrast drops without adding a Label-specific style API. The headless Button
  suite fixes all three render effects; debug/release warning-as-error test/demo
  builds PASS, and the restricted FreeBSD runner remains at 568 cases with
  2,884/2,884 assertions PASS plus only the existing 22 XCB environment errors.
  Authorized native review on 2026-09-12 accepts this Disabled Button treatment
  as immediately and unmistakably disabled: reduced text contrast, softened
  border, and removed relief are sufficient without a hatch/pattern layer. This
  disabled-state slice is closed. Exact Theme resume returns to the previously
  deferred Button-specific issue: the accepted external bottom focus dashes
  compete visually with the enabled Button's bottom-only 3D relief/shadow; keep
  the accepted general focus geometry and dash cadence unless that bounded
  interaction requires a local adjustment.
- DGA-04 Theme Review pre-native inspection on 2026-09-07 leaves the accepted preset
  values/schema unchanged but repairs how several Widgets consume existing interaction
  semantics. Toggle_Base now publishes focus for Check_Box/Radio_Button/Switch; Expander
  exposes the existing focus semantic and standard Space/Enter activation with deterministic
  cancellation/leave cleanup; and Combo_Box no longer hides focus while its popup is open.
  `Tests.Theme_Interaction_States` also fixes the logical-coordinate scale contract at a
  deterministic 2x Root Endpoint. The later 2026-09-12 enabled/disabled slice closes
  that deferred API gap and adds deterministic Disabled input/focus/palette coverage.
  Authorized native review accepts the resulting Disabled Button treatment; the only
  currently active Theme visual check is the bounded Button focus/relief interaction
  described above.
- First native review feedback on 2026-09-04: Button rounding looked too round at
  10, and menu/button outlines looked too dark; menu borders also looked too
  thick. The implementation therefore returns the canonical radius to 8, keeps
  Button and menu outline color on the same `palette.border` semantic using CSS
  `Gray`, and caps Menu Bar/Menu View border width at one logical pixel without
  adding a new Theme metric.
- Follow-up native feedback found the Button's raised and pressed forms still too
  heavy. The Button no longer reserves horizontal relief or draws a bordered
  lower-right duplicate. Its underlay is now a state-independent neutral shade
  derived from the Normal control background and is visible only as bottom
  depth. Pressed travel is one logical pixel rather than the full relief extent,
  the remaining depth stays visible, and the Light/Dark Pressed fills are closer
  to Hovered so geometry carries more of the activation feedback. A further
  native review found the remaining two-logical-pixel standard control outline
  too heavy, so canonical `control_border_width` is now one logical pixel. Menu
  caps remain as defensive policy for custom Themes, but the canonical Button,
  Text Field, Combo Box, toggle, and menu outlines now share the same width.
- Validation after the one-pixel outline refinement: warning-as-error
  `rake test-build` PASS, `rake demo-build` PASS, and Skia smoke PASS. The
  explicit Linux `rake test` run executes 74 suites and 383 cases with
  1,786/1,786 assertions PASS and zero assertion/diagnostic failures; the 22
  suite errors remain only the existing Sonbal XCB authorization
  `XCB_CONN_CLOSED_PARSE_ERR` environment boundary. `Tests.Theme_Model` and
  `Tests.Theme_Button_Relief` pass in that run. XCB-dependent Theme Control and
  Menu suites compile with the updated geometry expectations but remain blocked
  by the same authorization boundary.
- 2026-09-05 native review feedback: the yellow ordinary Button hover is
  rejected. The first neutral-gray revision is accepted as an improvement, and
  follow-up review makes the Light resting control `#F2F2F2`, Hovered
  `#FEFEFE`, and Pressed `#DEDEDE`. Dark keeps `#2C2C2C` Normal, `#3A3A3A`
  Hovered, and `#464646` Pressed. Both modes therefore brighten on hover. That
  review's yellow focus assignment was superseded first by the 2026-09-12
  sage-green attempt and then by a blue-gray dashed focus candidate. The later
  native color review moved that same dashed treatment to the then-current
  medium-blue `#4178B8`; the later cool-gray follow-up changes only that focus
  color. The neutral interaction colors remain accepted.
- Tool-side validation after the current Light Normal/Hover swap:
  warning-as-error `rake test-build` PASS, `rake demo-build` PASS, Skia smoke
  PASS, and the
  restricted full run keeps 2,119/2,119 assertions passing with only the known
  21 XCB authorization errors. `Tests.Theme_Model` and
  `Tests.Theme_Button_Relief` PASS.
- Final native review on 2026-09-05 accepts the Light `#F2F2F2` Normal ->
  `#FEFEFE` Hovered transition as visually strong and coherent. Radius 8, the
  one-logical-pixel outline, bottom-only depth, one-pixel Pressed travel, clean
  sans-serif Typography, and green Primary/selection remain fixed. The later
  2026-09-12 focus-ring defect reopens only the focus treatment (color and
  stroke style) for bounded native review; it does not reopen those accepted
  control geometry or interaction choices.

## Design Contract

Theme presets are backend-neutral `Guiyom.Theme.Definition` value sources. A
preset package must not depend on the matching Display backend, native theme
handles, provider objects, or callbacks. Applications select a Definition with
`Window.set_theme` and may supply their own definitions without registration.

The intended preset families are:

- `Guiyom.Theme.Guiyom` -- Guiyom's own visual language, Light and Dark;
- a future Windows-style preset;
- a future Cocoa-style preset; and
- a future GTK-style preset.

The names and package split for the future platform-style presets are not frozen
until implementation begins. No platform backend is required to use its
namesake preset.

## GTP-01. Guiyom Preset Visual Refresh

Historical prototype. Its palette direction is superseded by GTP-02; the
implemented metrics/relief remain only as the current shape baseline.

Goals:

- remove the current generic gray/lime appearance;
- use a neutral cream/warm-gray/sage/blue family with no pink;
- increase control corner radius and use a crisp dark outline;
- provide a small opt-in 2D relief extent whose cost is constant per control;
- make the currently implemented Button Normal, Hovered, Pressed, and Focused
  states immediately distinguishable without inventing disabled semantics; and
- preserve bounded rendering, scaling, Theme value semantics, and Window-local
  Theme ownership.

Exit criteria:

- canonical Light and Dark Definitions are valid and deterministic;
- Button relief is disabled by zero relief and bounded/clamped for tiny/extreme
  allocations;
- Pressed state reverses the 2D highlight/shade relation without native effects;
- focused Theme tests and warning-as-error build pass; and
- roadmap records validation and the next Widget/theme slice.

## GTP-02. Retro Revival Palette Refresh

Reference swatches:

- yellow `#FCE69F`;
- coral `#FDBEB9`;
- green `#E5F1CD`;
- white `#FEFEFE`;
- gray `#EAEAEA`; and
- black `#000000`.

Implemented Light semantics:

- canvas/background: reference white;
- neutral control Normal: neutral gray `#F2F2F2`;
- neutral control Hovered: reference white `#FEFEFE`;
- neutral control Pressed: deeper neutral gray `#DEDEDE`;
- neutral control Disabled: reference gray;
- text: reference black;
- shared control/menu border: CSS `Gray` (`#808080`);
- Primary/checked/selection Normal: reference green;
- Primary Hovered/Pressed: lighter/darker green derivatives;
- focus ring: muted sage green `#6A8066`, darker/desaturated relative to the
  Primary/selection family and above the 3:1 keyboard-focus contrast target on
  the canonical Light and Dark control backgrounds; and
- muted/divider/surface neutrals: bounded gray derivatives.

Dark uses explicit dark neutral surfaces and light foregrounds. Neutral control
Hovered/Pressed are `#3A3A3A` / `#464646`, while green remains the
Primary/selection family while focus uses the shared muted sage `#6A8066`.
This is not a mechanical inversion.

No Palette schema change is required for this slice. Coral remains reserved for
a future concrete destructive/error semantic requirement.

Exit criteria for the color slice:

- canonical Light/Dark Definitions remain valid and deterministic;
- Normal, Hovered, Pressed, Disabled, Primary, selection, and focus colors are
  semantically distinct;
- no Typography or Metrics value changes as part of this slice;
- focused Theme tests and warning-as-error build pass; and
- native visual review is recorded before shape/relief work resumes.

## GTP-03. Retro Revival Shape and Button Depth

Goals:

- preserve the GTP-02 colors exactly while changing shape/depth only;
- keep the shared control radius at 8 logical pixels after native review;
- keep Check Box visually square by capping its corner radius at one quarter of
  the indicator extent while retaining circular Radio and pill Switch geometry;
- delete the four-edge light/shade Button bevel;
- replace it with one borderless bottom-only rounded underlay using the existing
  bounded `control_relief_extent`;
- move Button body/content down by at most one logical pixel on Pressed while
  retaining any remaining depth;
- keep state identification primarily in palette + outline, not in simulated 3D
  lighting; and
- exclude decorative comic motifs and comic-font substitutions.

The underlay uses only existing backend-neutral `Round_Rect`, `Clip_Rect`, and
`Translate` render commands. It stays within the allocated control footprint;
no blur, native shadow, extra surface, unbounded effect, or backend-specific
primitive is introduced.

Exit criteria:

- canonical radius is 8 and the GTP-02 reference accent swatches are unchanged;
- canonical Button draw emits no legacy `Rect` bevel strips;
- Normal/Hovered draw one borderless bottom-depth underlay plus the Button body;
- Pressed moves body/content vertically by at most one logical pixel and keeps
  the remaining depth visible;
- zero/tiny/extreme geometry clamps without underflow or negative extents;
- Check Box remains rounded-square instead of becoming circular;
- warning-as-error build, deterministic Theme tests, full regression, demo link,
  Skia smoke, and style/diff checks pass; and
- native visual review is the exact next point.

## GTP-04. Theme Review Gallery

Goals:

- make the GTP-02/GTP-03 native review reproducible from one demo page;
- show representative rounded controls together instead of across several
  unrelated gallery pages;
- present checked/unchecked and on/off toggle pairs simultaneously;
- keep hover, press, focus, Combo popup, and Expander interaction live so the
  real Widget state machinery is reviewed rather than a painted mock-up;
- allow immediate Light/Dark comparison through the existing Theme toggle; and
- avoid production Theme or Widget changes while native visual feedback is still
  pending.

The page is demo-only. It adds no Theme schema, renderer command, state enum,
backend dependency, or fake disabled mode. A future common disabled contract must
be driven by an actual Widget requirement rather than by this review page.

Exit criteria:

- the demo builds warning-free with the seventh `Theme Review` page;
- the review page includes Button, Text Field, Combo Box, Check Box, Switch,
  Radio Button, and Expander examples;
- checked/unchecked and on/off examples are visible together;
- full warning-as-error test build and regression remain at the existing clean
  assertion/diagnostic baseline; and
- native review through `rake demo` remains the exact next point.

## GTP-05. Native Review Refinement

The first authorized native review on 2026-09-04 changed three visual details
without changing Theme ownership or rendering architecture:

- canonical `control_corner_radius` is 8 rather than 10;
- canonical `control_border_width` is one logical pixel for standard controls;
- `palette.border` is CSS `Gray` (`#808080`) for both Light and Dark, so enabled
  Button and menu outlines continue to share one semantic color instead of adding
  widget-specific outline fields; Disabled Button presentation may derive a
  lower-contrast border from that semantic and its Disabled background; and
- Menu Bar and Menu View cap the existing `control_border_width` at one logical
  pixel, preserving a zero-width custom Theme while keeping dense menu outlines
  thinner than ordinary controls.

Follow-up Button feedback keeps the same two-logical-pixel relief metric but
changes its realization. Raised uses only bottom depth with no underlay border or
horizontal offset. Pressed travels one logical pixel vertically and retains one
depth step at the canonical scale. The underlay shade derives from the Normal
control background so interaction colors do not tint the depth. The 2026-09-05
review then moves ordinary Hovered/Pressed from yellow to neutral gray/charcoal.
The later 2026-09-12 bounded revision separated focus from the green
Primary/selection family with a dashed boundary and initially used medium blue
`#4178B8`; a subsequent committed follow-up moved the shared color to cool gray
`#737A82`. The committed reversible candidate used that cool gray and width 2,
replaced the dashed boundary with a solid external stroke, and moved its outward
offset from 1 to 2. A subsequent committed follow-up used muted sage `#6A8066`
and the Button-only two-band halo. Those were intermediate checkpoints: the
2026-09-24 focus-visible closure above supersedes the halo with the shared solid
external ring while preserving control geometry and Button relief.

At the earlier dashed-focus checkpoint, one backend-neutral, stroke-only
`Dashed_Round_Rect` command kept each focus boundary bounded rather than
expanding it into per-dash Widget commands. This is historical evidence, not
the current focus-painting contract; `../architecture/theme-model.md` owns that
contract. The selected accent reference swatches remain the source palette.

Exit criteria:

- Theme tests fix the canonical 8-radius, CSS Gray border, and softened Pressed
  palette values;
- menu tests fix the shared border-color semantic and one-logical-pixel cap;
- Button relief tests fix bottom-only Raised depth, borderless underlay, and
  one-logical-pixel Pressed travel;
- warning-as-error test/demo builds and Skia smoke pass; and
- another authorized native review confirms or further refines these values.

## Later Spirals

Open only when concrete UI work needs them:

- propagate the Guiyom visual language to Text_Field, Combo_Box, toggles,
  Scroll_Bar, menus, lists, panels, and other standard Widgets;
- refine Dark independently rather than mechanically inverting Light;
- build a standard Widget-state reference screen and validate scaling;
- implement Windows-style, Cocoa-style, and GTK-style Definition packages; and
- perform native visual comparison where suitable platform hardware exists.

Do not prebuild a skin engine, CSS selector system, Theme registry, or plugin
loader as part of this roadmap.
