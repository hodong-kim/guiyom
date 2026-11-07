# Demo Application Roadmap

## Current Checkpoint

- **2026-11-03 canonical Guiyom wordmark — FreeBSD and Linux qualified.**
  The user temporarily confirmed the final 320-by-100 self-contained vector
  at `assets/guiyom-logo.svg`: six distinct letter colors, warm Gui and cool
  yom, a curved G and a symmetric, slightly less rounded m. Asset SHA-256:
  `c9f3d5097aa808938459fb9975822c8d43fd3eae7547486cd0de79f73c265019`.
  Build staging supplies `demo/guiyom-logo.svg` beside the executable;
  Help About, gallery About and Images reuse it. About retains its 96-by-96
  Image allocation and Aspect_Fit policy, presenting the wordmark at 96 by
  30. Images Stretch intentionally stretches it; intrinsic-width-dependent
  Flow wrapping changes without changing production layout policy.
  The historical `demo/sample.svg` is removed, including the two verified
  old Debug/Release staged copies. The independent opaque `demo/sample.png`
  is preserved, not derived from the logo; no new PNG is required.

  FreeBSD Debug and Release each pass 128 suites / 1,526 cases / 1,202,023
  assertions, with all six canonical/consumer steps exiting zero, including
  SDK, Theme, ABI, C, Ada and Demo checks. Source, binary, identity and four
  dependency fences remain unchanged. Receipt:
  `build/tmp/guiyom-logo-v1/full-v13/receipt.json`, SHA-256
  `ff918e243391471d212cd7597e4c80cb7003b138d766f11b428a4b45afbcafc7`.
  Actual native Help About, gallery About and Images pixels were reviewed
  successfully for the final asset. Receipt:
  `build/tmp/guiyom-logo-v1/visual-v13/receipt.json`, SHA-256
  `46cb539d87dc6a5a9439b576e2a97fe57dc8c1c81bc4de6bd966096f14b708c2`;
  Demo binary SHA-256
  `c1d3fee9bbc66203d4b778e5f26b5263608b0ba735473a6b89ba835b08f72218`.
  Owned cleanup completed with Demo exit -15, Xvfb exit zero and no errors.

  The image-flow test replaces its hardcoded width with an overflow-checked
  budget for both constrained branches. Their incoming-maximum preferences
  trigger Row deficit distribution independently of grow; strict layout
  oracles remain unchanged. Earlier cancelled or superseded design runs
  are retained separately and do not qualify this final asset.
  Linux Debug and Release at implementation commit
  `fdbb9b520ca9bdd978ef111d3ec02cd061c0cbdb` each pass 128 suites /
  1,526 cases / 1,203,693 assertions, with all six steps exiting zero.
  Receipt `build/tmp/guiyom-logo-linux-v1/full-v1/receipt.json`, SHA-256
  `29915df9cb69e1eea69673f9751688d6c09389c0d85f78c32fe87ea8a4cf0e8d`,
  has passing source, identity, binary, log and 421-dependency fences,
  Xvfb exit zero and no errors; the owned supervisor has exited.
  All three staged assets match their canonical inputs in both profiles,
  and the two verified obsolete SVG copies were removed. Linux Demo binaries:
  Debug `e9cb2b3ea0681d4a57879dd2f2509ec93dfd898d60b8aa27a4e162c81237c4de`;
  Release `84d3791dc03e3222ef3de42fc2f010ea4db8f55d5aad4b6f26cf0651afb841c1`.
  Platform assertion totals are recorded separately; actual pixel review
  remains FreeBSD-only.

  This bounded logo implementation is qualified on both recorded hosts.
  After this final documentation checkpoint is committed and synchronized,
  resume incomplete C2u automatically as authorized at 08:08 UTC, with fresh
  source and Demo binary identity verification. New DD measurements have not
  started at this checkpoint; the cancelled Linux DD run remains incomplete.
  Logo qualification does not complete the DD roadmap.

- **2026-10-25 DA/DD-08 exact constructed Demo inventory —
  opt-in diagnostic, not new runtime support.** A Demo-only
  `--dd08-tree-audit` mode uses the existing Window LCBS to take a
  fixed-size node/tag/parent/depth/page snapshot immediately after
  construction and observes the seven Scroll_Viewport Context pairs
  under the existing 14-axis `Multi_Guard`. Separate FreeBSD Debug
  and Release Xvfb executions each confirm **466 nodes** (101 shell +
  365 in twelve pages), depth 9, 7 Viewports, and identical topology
  SHA-256; seven mutated receipts are correctly refused. The audit then
  completes ordinary shutdown without entering the event loop.
  It does not publish Prepared geometry, increase the 256-node Window
  gate or exercise post-interaction dynamic List/Tab descendants.
  Per-page counts, distinct independently owned Scroll_Bar Contexts,
  exact validation and the next bounded candidate plan are maintained
  in [the DD-08 roadmap](default-ui-density.md#current-checkpoint);
  this Demo roadmap does not duplicate that contract. Physical
  native pixels/input and other-platform acceptance remain OPEN.

- **2026-10-12 DA-07 scroll palette audit — findings recorded;
  implementation not yet authorized.**
  At `demo/guiyom_demo.adb` the three visible palette entries
  `Progress Bar`, `Scroll Bar`, and `Scroll Viewport` all select the
  **same** `Progress_Scroll_Page`. This sharing was explicitly intended
  by the 2026-09-24 palette navigation design, so it is not evidence
  of a broken Widget or an unexpected duplicate page. However,
  selecting a particular widget does not focus or select its relevant
  example, and the right heading remains the generic Progress/Scroll
  heading. The identical right-hand screenshots make item-specific
  discovery difficult.

  The common page has a valid static composition: progress indicator
  and Step/Reset; standalone horizontal Scroll_Bar bound to the
  app-owned Context (viewport 20, content 100, line step 5, initial
  offset 25; the midpoint action sets offset 40); and 30 labels
  inside a Scroll_Viewport with an independently bound vertical
  Scroll_Bar. Real FreeBSD/XCB Xvfb pointer checks prove midpoint
  thumb movement and wheel scrolling through row 18 and back. The
  three page selections produce byte-identical right-hand raster
  captures. The native demo stays alive and `rake demo-build` passes.
  At a forced 1280x960 physical client size (the demo's nominal
  640x480 logical minimum at scale 2), the layout remains usable but
  the sidebar's `Scroll Viewport` label wraps to two lines. This is
  presentation evidence, not proof of a failed minimum-size contract.
  Captures/fixture logs are in `build/tmp/demo-scroll-audit/`; no
  other native desktop or platform acceptance is claimed.

  **Open UX decisions:** (1) either create distinct example pages
  or keep the shared category page but direct each palette action
  to a visibly identified subsection, without inventing another
  generic navigation owner; (2) give the standalone scrollbar an
  observable offset/content effect or status value, instead of
  changing only the thumb; (3) explicitly configure its
  `Scroll_Viewport` with horizontal `Constrained` and vertical
  `Scrollable` axes. The existing
  bilateral default is correct toolkit behavior, but a missing
  horizontal bar could become confusing if future example content
  overflows at narrow width or large text scale. The current samples
  did not exhibit such overflow. Review the minimum-width palette
  label wrapping when choosing the UX change. Scroll_Bar's own
  keyboard focus/navigation remains explicitly deferred in the
  scrollbar roadmap, despite the general keyboard goal in the UI
  Design Guide; do not misclassify that known gap as a new failure.

  **Exact next step:** request maintainer choice between separate
  per-widget pages and targeted subsections of the existing shared
  page; then implement only that bounded demo change with a failing
  navigation/visual regression, test 640x480 and 800x600 logical
  sizes, pointer wheel/arrow/thumb/midpoint, Light/Dark, and
  lifecycle cleanup. No source or SDK changes were made during
  this audit, and portfolio AD-11c priority remains unchanged.

- **2026-10-11 Cocoa/macOS graphical operation confirmed by maintainer.**
  The maintainer reports that Guiyom works well in the real Cocoa/macOS
  environment. This is current native functional-use evidence, separate from
  the dated 2026-09-28 Cocoa debug regression, initial-focus and native
  input-injection results below. It does not claim a newly run release suite,
  exhaustive physical mouse/trackpad, focus/modal, HiDPI, IME, shutdown
  stress, or installed C/Ada SDK/foreign-host acceptance. Their specific
  remaining gates stay open. No GUI execution-owner or EBRA patent-candidate
  change is required by this confirmation.

- **2026-10-11 DA-06 Hyperlink Demo handoff repair: automated gates complete;
  physical browser acceptance pending.** The Basics Hyperlink originally
  registered a valid activation callback but never opened a URI: it only wrote
  `Hyperlink activated.` to the button-status Label above the
  Text Fields, so the visible hyperlink did not behave as a web link.
  The callback now passes the explicit HTTPS destination to
  `Clair.Desktop.open_web_uri` only after an accepted activation,
  outside the Widget LCBS. The Basics page displays the destination on the
  link and shows the separate handoff result immediately underneath. Success
  means only that Clair accepted/completed the launcher handoff, not proof
  that a browser displayed the page. A non-OK result is shown with its
  numeric status, never silently treated as success. No automatic retries,
  browser manager, URI ownership in the generic Hyperlink, mutable global
  state, or DCTR/EBRA change were introduced.

  Debug Xvfb regressed the whole Window-to-Hyperlink pointer input path and
  passes all 120 suites / 1,248 cases / 94,031 assertions, zero
  errors/failures/diagnostics. Release has the same matching-source suite
  result. Debug/Release `rake test-build demo-build` pass and the
  Ada SDK/Theme, C ABI, C static/shared and Ada shared consumer gates pass.
  Under owned Xvfb, the actual Demo launches and X11 pointer input navigates
  from Overview to the Hyperlink Basics page; the link and its adjacent
  status indicator are visibly present. Browser handoff acceptance in a real
  desktop has **not** been established. Evidence:
  `build/tmp/hyperlink-check/route-baseline.log`,
  `release.log`, and a local Xvfb screen capture.

  **Exact next native gate:** run the freshly rebuilt Demo in the operator's
  graphical desktop, select Hyperlink in the sidebar and click the website
  link. Confirm exactly one browser handoff, or the displayed numeric
  failure result, and separately test keyboard Enter/Space, cancellation,
  page switching, Dark/Light, and application shutdown. If the About Dialog
  website link also fails in that environment, distinguish Clair Desktop
  launcher failures from widget callback delivery: About already invokes
  `open_web_uri` but currently suppresses a non-OK result without
  visible feedback. Diagnose that consumer independently; do not infer a
  generic Hyperlink defect from its absent browser window.

- **2026-10-07 Text Editor verification pointer:** the primary text-editor.md
  checkpoint owns the newer continuity-supersession and native font/paragraph
  ownership repair. Final matching-source debug/release each pass
  119 suites / 1,167 cases / 86,090 assertions and required demo/acceptance,
  IME/SDK/ABI/smoke/tray gates; independent review is clear. The earlier counts
  below are historical. At 2026-10-07 12:39 KST (03:39 UTC), the maintainer
  reported the real UI works after the requested typing/IME flicker recheck.
  This closes the reported issue without inventing a separate itemized demo
  run or per-platform/theme/scale acceptance. The primary checkpoint supersedes
  the earlier pending flicker-recheck instructions; unrelated visual gates and
  FreeBSD-only automatic runtime validation limits remain unchanged.


- **2026-10-06 demo audit repair complete — DA-05a through DA-05f closed:**
  repository-wide review of the maintained demo found no production Widget
  regression, but identified bounded application-level defects that must be
  repaired before the demo continues as the default manual-acceptance consumer.
  Work is ordered by ownership/safety, not presentation. **DA-05a** teardown
  recovery, **DA-05b** bounded Basics input history, **DA-05c** demo DnD
  composition, and **DA-05d** failure-atomic startup/page ownership are complete
  with their evidence recorded below. **DA-05e** is now complete: the Text
  Editor page no longer exposes `Reset to Top`, `Previous Line`, or `Next Line`
  as viewport actuators and no longer needs a manual staging-status label.
  An attached and arranged Text_Editor admits its first bounded viewport from
  the first real Window focus through the existing Session blocking-work owner.
  The LCBS capture commits only request identity, anchor and existing immutable
  provenance; document discovery and shaping remain outside LCBS. A focus
  turnover that makes an unpublished seed stale re-admits the current requested
  anchor on the returning focus, while the existing request/input provenance
  rejects the stale worker. Detached Text_Editor objects keep the historical
  explicit-staging behavior. No new queue, task, manager, public API,
  DCTR/LCBS/EBRA owner, or synchronous layout/source work was added.

  Matching-source FreeBSD debug/release `rake test-build` and `rake demo-build`
  pass. The final debug Xvfb regression passes **119/119 suites, 1,156 cases and
  85,728/85,728 assertions**, with zero failures, errors, or diagnostic
  failures; `Tests.Text_Editor` includes the initial-focus plus focus-turnover
  recovery regression. Debug and release demo binaries each remain alive for
  five seconds under Xvfb with empty stdout/stderr until the intentional
  timeout. **DA-05f** is also complete: every demo-owned persistent Text_Field
  now has a visible persistent label while placeholder text remains only a hint;
  Basics exposes a direct interactive Hyperlink consumer; Layouts exposes an
  explicit one-child Frame consumer; and both names now appear in the Widget
  palette. The coverage contract is reconciled with the current public concrete
  surface, including Text_Editor, Image_Button, Frame, Split_Pane, Tab_View and
  the dialog launch surfaces, while abstract and implementation-only helpers
  remain excluded. Matching FreeBSD debug/release `rake demo-build` pass, and
  both final binaries remain alive for five seconds under a fresh Xvfb with
  empty stdout/stderr until the intentional timeout.

  The demo-audit repair sequence is now closed. No production Widget/API,
  DCTR/LCBS/EBRA owner, queue, task, registry or compatibility layer changed in
  DA-05f. The later 2026-10-07 Text_Editor ingress repairs have
  deterministically closed Cim-declined printable input plus
  Backspace/Delete/Enter. The current-plugin IME probe proves multibyte preedit,
  V3 commit and exactly one fallback Space in both debug and release. The
  operator `text-editor-acceptance` fixture subsequently passed on the real
  X11 desktop, including visible Korean preedit and exact physical commit. That
  run exposed severe paragraph flicker during typing. The Text_Editor
  presentation-continuity repair now retains the last complete frame only while
  an exact current-revision replacement is actually admitted; success swaps
  atomically and every rejection/stale/failure/cancel path still revokes
  fail-closed. Fresh debug regression passes 119 suites / 1,159 cases /
  85,748 assertions and matching debug/release test/demo/acceptance builds plus
  current-libhangul probes pass. **Exact resume:** rerun the physical fixture
  specifically to verify the flicker is gone, then perform the final `rake
  demo` Text Editor direct/Korean input consumer check. Operator-only unrelated
  visual gates remain separate.

- **2026-10-06 Text Editor demo composition refresh:** this historical
  checkpoint presented the development-only Text Editor page with the raw
  borderless `Text_Editor` inside the
  existing generic `Frame` with explicit 8-unit application padding, so the
  editable viewport has a stable visual boundary without adding a Text_Editor
  border contract. The page uses a Large/Semi_Bold heading, compact descriptive
  and status text, and a conventional toolbar/editor/status ordering. The old
  `Load / Refresh` label was inaccurate because that action only re-anchors the
  existing sample document; it is now `Reset to Top`, with the line controls
  named `Previous Line` and `Next Line`. The obsolete page claim that typing/IME
  still waits on Cim 3 is removed; this demo change does **not** claim that the
  maintainer-reported current native typing/IME failure is fixed. Production
  Text_Editor, Cim ingress, ownership and DCTR/LCBS/EBRA behavior are unchanged.
  FreeBSD debug and release `rake demo-build` pass. Five-second Xvfb startup
  smokes for both profiles remain alive until the intentional timeout with no
  stdout/stderr diagnostics. Native interaction review of the refreshed page
  and the separate Text_Editor typing/IME failure remain open. DA-05e above
  supersedes only this checkpoint's three temporary viewport-actuator buttons.

- The Common Widget Border demo explicitly selects Hidden for the List View
  page's Scroll_Bar chrome group inside its Frame. This is application intent,
  not container coupling; the control default remains Visible. Thumb clearance,
  row virtualization, selection and scrolling remain unchanged. Review this
  composition with the other deferred Light/Dark/integer/fractional visual
  checks. Automated implementation evidence belongs to
  [Common Widget Border](common-widget-border.md#current-checkpoint).

- The List View page now wraps its existing List_View/Scroll_Bar Row in the
  generic [Frame](../architecture/layout-model.md#87-non-scrolling-frame).
  Toolkit validation and current evidence are owned by the portfolio
  [Frame checkpoint](README.md#active-execution-order). Earlier pointer,
  keyboard and virtualization acceptance remains an interaction baseline,
  not visual acceptance of the new outline. Exact native visual resume:
  inspect the List View page in Light/Dark at integer and fractional display
  scales, including outline joins and keyboard focus at the outer boundary.

- 2026-09-28 executable/activation repair: removed `Guiyom.Application` from the
  library and SDK. Demo/test builds now own the existing scoped native runner in
  `tools/standalone`; this adds no application owner to Runtime/Session and leaves
  DCTR/LCBS/EBRA authority with its existing owners. Cocoa `Activate` show and
  explicit focus requests now request application activation as well as a key
  Window. **Operator evidence:** the maintainer launched the rebuilt demo from
  the terminal and confirmed initial focus. Automatic execution separately proved
  that native show/activation requests were issued, but macOS withheld foreground
  activation from that launch context; it is not recorded as foreground acceptance.
  The stale `Cocoa ordered caret input` Window belonged to the agent's earlier
  08:49 test process. A stack sample showed Ada global-task finalization waiting
  after its test body had exited; that obsolete process was terminated. Current
  caret coverage registers the real Session Event Source, services worker
  completion during cleanup, and checks native Window retirement. Full native
  debug regression passes **96/96 suites, 807 cases, 4,264/4,264 assertions** with
  zero errors or failed diagnostics; the process exits and leaves no test process.
  The final focused Cocoa cleanup regression passes 7 cases / 56 assertions.
  Debug test/demo builds, Ada SDK verification, library symbol exclusion, and
  `git diff --check` pass. Release/non-Darwin runtime validation was not rerun.
  Text/IME implementation, IMK reference comparison and the completed all-today
  audit are owned by `text-input-contract.md`. Initial demo focus and public
  Application removal are closed; physical-device pointer review and visual
  polish retain their separate scope.

- 2026-09-28 Cocoa pointer repair: the rendered demo had no native content-view
  pointer ingress. The Cocoa view now routes click, drag, hover, wheel, focus
  cancellation, and close requests through the existing Display → Session event
  source → Widget path. Captured-child cancellation now reaches nested controls,
  and modal admission uses the registered modal Window rather than the top Z-order
  entry, including wheel and native text admission. Precise wheel distance remains
  in logical units; discrete wheels retain the existing line policy. Cocoa stages
  ordered input in fixed Display-owned storage, resumes on Session capacity return,
  coalesces only adjacent same-Window motion, and reports terminal exhaustion.
  The owning failure/backpressure contract is in `../architecture/runtime-model.md`;
  no host-loop ownership, Application/Session lifetime, or DCTR/LCBS/EBRA authority
  changes in this repair.
  Native macOS debug `rake test-build demo-build` passes. The full unit executable
  passes **96/96 suites, 803 cases, and 4,238/4,238 assertions**, with zero errors
  or failed diagnostics. Cocoa coverage includes native AppKit event injection,
  button and Scroll_Bar interaction, fractional scrolling, focus/capture loss,
  modal identity, queue saturation/recovery, stale Window callbacks, and terminal
  staging exhaustion followed by teardown. The focused Cocoa run passes four
  cases / 40 assertions. Ada SDK/Theme boundary checks and Clang ARC
  warning-as-error syntax validation pass. Release and non-Darwin builds were
  not rerun; other backend wheel producers only set their existing line unit.
  Exact next point: maintainer interaction review of the rebuilt demo with a
  physical mouse/trackpad, including focus changes and modal windows. Automated
  native injection is not physical-device or full HiDPI acceptance. Cocoa
  key observations, ordering and generated text/IME now have completed checkpoints
  in the key/text-input roadmaps; visual work remains deferred.

- 2026-09-28 launch-directory repair: image, About-logo, and Text Editor sample
  paths now use one executable-adjacent asset directory captured in the existing
  `App_Context`. Rake stages all three sample files, including the previously
  omitted Text Editor document, and refreshes copies by content. File Dialog
  current-directory behavior remains separate. No production Guiyom API,
  DCTR/LCBS/EBRA authority, resource loader, global cache, or worker was added.
  Native macOS debug `rake demo-build` and Ruby syntax checks pass. Six native
  startup checks pass from the repository, binary directory, an unrelated
  directory with an absolute command, PATH lookup, a symlink on PATH, and a
  relocated executable/assets directory containing spaces and Korean characters.
  Each process stayed running for three seconds with no diagnostic output and
  was then intentionally terminated; this establishes startup/resource loading,
  not interaction or graceful-shutdown acceptance. The Windows path-helper body
  passes a native-host Ada semantic compile probe; Windows runtime acceptance
  was not performed. Exact repair resume: none; deferred visual work below
  retains its own scope. The asset layout contract is in `docs/build-system.md`.

- 2026-09-25 native demo review: the current Expander hover presentation is visually
  unsatisfactory to the maintainer even though the surface-only hover state is
  functionally correct and covered by regression tests. Do not reopen it in the current
  slice. Record it as a later bounded visual-polish item and re-evaluate the Expander
  hover treatment in native Light/Dark review before considering it visually accepted.
  This feedback does not change the separately deferred chevron-symmetry investigation.

- 2026-09-25 Expander hover follow-up adopts surface-only pointer feedback without
  changing disclosure geometry. The chevron remains `text_muted` in both Normal and
  Hovered states; hover changes only the rounded header surface through
  `control_bg(Hovered)`. Pressed and Disabled retain their existing foreground state
  semantics. This keeps disclosure state, pointer-hover feedback, keyboard focus, and
  activation feedback as separate visual channels. The change is render-only, preserves
  the existing two-Line EBRA disclosure commands and all measure/hit/animation geometry,
  and adds no public API or Theme field. Canonical debug `rake test-build` and
  `rake demo-build` pass, and `Tests.Theme_Interaction_States` passes under Xvfb with
  the stable-hover assertion. Exact next point remains native visual review; the
  separately identified integer-coordinate chevron symmetry question remains
  intentionally unresolved and this slice does not modify its coordinates.

- 2026-09-25 disclosure-indicator visual follow-up is repository-complete and awaits
  native review. Cross-toolkit review plus the maintainer screenshot confirmed that
  Expander's semantic model was already correct: the indicator is dedicated two-Line
  geometry rather than a text `>` glyph, collapsed/expanded use right/down chevrons,
  and the mark is vertically centered across the complete header. The visual mismatch
  was narrower: the old 12-logical-unit glyph with a 2-unit stroke read too much like
  heavy text. The shared Expander now keeps the existing Theme `indicator_extent` as
  its stable layout slot while rendering a 10-unit, 1-unit-stroke chevron inside it.
  Measure, arrange, header hit bounds, focus geometry, animation, and title inset are
  unchanged. A deterministic multiline-title regression fixes full-header vertical
  centering and the compact default chevron, while the existing tiny/extreme indicator
  tests continue to own clamp behavior. No Theme schema/public API, renderer primitive,
  allocation, task, queue, cache, or DCTR/LCBS/EBRA authority changed; rendering remains two
  fixed `Line` commands. Current Widget layout has no general layout-direction semantic,
  so this bounded slice does not invent Expander-local RTL state; the UI guide records
  that the collapsed direction must follow the future shared layout-direction contract.
  Canonical debug `rake test-build` and `rake demo-build` pass. The final debug Xvfb
  run executes 113 suites / 933 cases / 4,830 assertions: both
  `Tests.Theme_Expander_Metrics` and `Tests.Theme_Interaction_States` pass, 112/113
  suites pass, and 4,829/4,830 assertions pass; the sole failure remains the unrelated
  `Tests.Thread_Stress` native-size prerequisite, with zero errors and diagnostics
  failures. A no-display run separately preserves 4,180/4,180 assertion passes while
  its 21 failures remain native XCB/peer environment errors. Exact next point is
  maintainer native review of the lighter disclosure mark and its multiline-header
  centering in the demo.

- 2026-09-25 native screenshot follow-up isolates the palette-width failure to demo
  composition rather than a Guiyom layout-contract defect. `Layout.Box` deliberately
  applies grow weights only to positive surplus and, on deficit, reduces children from
  preferred toward minimum; `Scroll_Viewport` deliberately exposes a zero intrinsic minimum
  viewport. The 2026-09-24 palette migration inserted that viewport into the main Row and
  also gave its shell grow weight 1 without supplying a usable horizontal size policy, so
  long gallery-page minimums could compress the palette to near-zero width and wrap labels
  one character per line. The demo now gives the palette shell a horizontal minimum of 224
  and preferred width of 240 logical units, leaves its maximum unspecified, and leaves it
  at the default zero grow weight so only the content Stack consumes positive horizontal
  surplus. This is not a fixed width: Box may still compress below the minimum when the
  parent allocation itself is below aggregate minimum. No production Widget, Box,
  Scroll_Viewport, measurement, or DCTR/LCBS/EBRA contract changed. Debug canonical `rake demo-build`
  passes and a five-second Xvfb startup smoke remains alive until the intentional timeout.
  Exact next point is native visual confirmation of the repaired palette width at the two
  screenshot configurations; subsequent density/category styling remains a separate visual
  polish slice.

- 2026-09-24 demo navigation refresh active: the maintainer reports that the existing
  left page list does not make the available Widgets discoverable at a glance and asks
  to take inspiration from GUI designers such as Qt Widgets Designer. The demo sidebar
  now acts as a Widget Palette rather than a flat page-name list. It uses existing
  `Expander`, `Column`, `Scroll_Viewport`, `Scroll_Bar`, and `Button` Widgets only: six
  initially expanded groups (`Basic Widgets`, `Selection & Input`, `Display & Data`,
  `Layouts & Containers`, `Menus & Windows`, and `Demo Tools`) expose concrete Widget
  names, while navigation still targets the existing category pages. Multiple palette
  entries may intentionally target the same category page; this changes demo
  information architecture only and adds no production Widget, registry, page factory,
  or navigation owner. The palette is vertically scrollable with its horizontal axis
  constrained so the 640x480 minimum Window remains bounded as the catalog grows. The
  obsolete `page_label` helper was removed because page display names are no longer the
  navigation authority. Canonical `rake demo-build` remains blocked before Guiyom
  compilation by the protected Skia `args.gn` boundary. A direct warning-as-error debug
  demo build using the existing generated Skia artifacts compiled, bound, and linked
  this palette implementation successfully before a later sibling-Clair generated
  artifact disappeared under the Sonbal workspace boundary; the subsequent rebuild
  failure is therefore dependency-artifact availability, not a Guiyom source
  diagnostic. A five-second Xvfb startup smoke of that linked binary stayed alive
  without diagnostics. The maintainer reviewed the native demo and accepts the new
  palette information structure as an improvement over the previous flat page list.
  This is intentionally **not** visual completion: substantial follow-up work remains
  in density, row treatment, spacing, emphasis, category presentation, and overall
  polish. That work is deferred rather than expanded in this slice. The current
  palette structure is therefore the committed baseline for a later bounded demo
  navigation/presentation pass, with no active native acceptance gate remaining for
  this checkpoint.

- The maintainer-activated DnD consumer remains on the existing Selection page: a
  dedicated `Drag source`, `Drop target`, and bounded status text. DND-02A adds
  accepted-target feedback without creating a production convenience Widget: the
  demo-only target owns one `drag_over` Boolean, uses existing neutral
  `control_bg(Normal/Hovered)` roles, increases its existing border from 1 to 3 logical
  units while accepted, and requests repaint only when that Boolean changes. Its
  passive Label remains hit-test transparent. Debug and release direct
  warning-as-error demo builds pass. Authorized Debian Wayland/Xwayland review on
  2026-09-15 accepted hover, leave, drop, cancel, and Light/Dark presentation after
  the stronger Dark accepted-target treatment. DND-02A is closed and does not reopen
  completed DGA-04.
- Manual GUI acceptance is now consolidated into the long-lived `guiyom-demo`
  consumer instead of growing one scripted operator fixture per ordinary visual or
  interaction check. The demo is the default home for repeatable human review of
  normal public-API behavior; deterministic/headless tests remain the semantic and
  lifecycle regression authority. Standalone native acceptance programs remain only
  where the test requires special environment orchestration, worker saturation,
  stalled peers, race/failure injection, or another mechanism that would pollute an
  ordinary application consumer. No general manual-test framework, hidden Session
  hook, or second application-lifecycle owner was added.
- On 2026-09-22 the maintainer explicitly requested a visible `Text_Editor`
  consumer in the demo. `Guiyom.Widget.Text_Editor` and `Guiyom.Text_Document` remain
  implementation-only and outside the first-release Ada SDK allowlist, so this is one
  clearly labelled development-only exception to the normal public-API gallery rule.
  `guiyom-demo.gpr` retains the canonical `guiyom.gpr` dependency and additionally
  references `guiyom_objects.gpr` only so this in-tree page can compile against those
  pre-SDK units; no SDK/interface/export list is widened. The page opens the bounded
  repository sample `demo/text-editor-sample.txt`, constructs one Text_Editor, then
  closes the owner `Text_Document.Context`; the editor's existing retained Hold owns
  the source lifetime. `Load / Refresh` stages the first viewport only after the page
  has real arranged geometry, `Line Up`/`Line Down` exercise semantic navigation, and
  pointer input exercises the existing caret path. Native text-input integration is
  still the separate external TE-PC1 Cim 3 gate and is not implied by this page.
  Direct debug full-demo compile/bind/link passes, release changed-demo-unit
  warning-as-error compilation passes, and an Xvfb startup smoke remained alive after
  page construction/sample open. No production Guiyom API or Text Editor architecture
  changed.
- The first native review of that page exposed that `Text_Editor` had no key-press
  override: pointer caret placement worked, but plain arrow keys were inert. The
  development page now exercises the repaired bounded Left/Right/Up/Down caret path;
  the implementation reuses the existing Session blocking-work owner and admits at
  most one keyboard-caret request at a time. Focused deterministic coverage passes
  **21 cases / 139 assertions**, including ASCII and four-byte UTF-8 scalar movement,
  visible LF crossings, vertical x preservation, boundary no-op admission, and
  in-flight rejection. Debug/release changed units, direct full debug test/demo links,
  Ada SDK/Theme boundary checks, and Xvfb startup pass. The page text now says
  explicitly that typing/IME is still unavailable: current Cim 3 `CimTextSnapshot`
  lacks the TE-PC1 `text_start`/`document_extent` global mapping. On 2026-09-22 the
  maintainer reran the native demo and confirmed visible caret movement for the repaired
  arrow-key path, so this demo bug repair has no remaining native evidence gate.
- The first migration slice is implemented on the existing Menus & Dialogs page.
  The page is vertically scrollable at constrained sizes and provides public-API
  Open File, Select Directory, and Save File consumers with visible prompts and
  bounded completion feedback. Returned POSIX bytes and Windows UTF-16 identities
  are rendered only as bounded escaped previews rather than being reinterpreted as
  UTF-8. The demo resolves its initial directory through a target-selected helper:
  POSIX targets use `Ada.Directories.Current_Directory`, while Windows calls
  `GetCurrentDirectoryW` and preserves the native UTF-16 code units. One app-owned
  protected activity object prevents overlapping manual dialogs, gates callbacks
  during shutdown, and transfers any active dialog to cleanup before Session
  teardown. No production Guiyom API or toolkit ownership contract changed.
- The manual File Dialog activity gate now fences the completion-callback
  lifetime as well as the active native dialog. A completion that is admitted for
  UI publication increments an in-flight count before leaving the protected gate
  and decrements it after the status-label update, including the exceptional path.
  Cleanup closes publication, retires any active dialog, and waits for that count to
  reach zero before Widget destruction continues. `available` and `set_active` also
  reject a new dialog while a completion callback is in flight. This removes the
  demo-only race in which shutdown could destroy the status label after completion
  had been admitted but before the callback used it. Debug and release warning-as-
  error `rake demo-build` passed at that gate checkpoint; no production Guiyom API
  changed. The later FDLG-05 roadmap owned the independent FreeBSD X11 recurrence;
  that gate is now closed by the 2026-09-13 Window-retirement repair and successful
  six-stage native rerun, so it is not a pending demo prerequisite.
- At the recorded FreeBSD checkpoint, debug/release warning-as-error `rake demo-build`
  and `rake test-build` passed and both no-display unit runs executed 97 suites /
  565 cases / 2,874 assertions with 2,874/2,874 assertions passing; the unchanged
  22 errors were the Sonbal XCB/display authorization boundary. All four File Dialog
  suites and `Tests.Session_Event_Source` passed in both profiles. FDLG-05 later
  reproduced on FreeBSD X11, was traced to Window retirement starting logical
  destruction before an already-issued call lease returned, and is now complete
  after deterministic regression plus successful six-stage native rerun. If any
  future File Dialog path prints `Guiyom Session Event Source: callback failed -
  ...`, preserve that path's full exception and traceback. The exact current demo
  resume remains the later visual work recorded below.
- A concrete 2026-09-12 screenshot review reopens only the smallest Menus &
  Dialogs visual slice: the top-level and popup Menu Item state fills read as too
  tall. The 32-logical-unit desktop interaction row remains unchanged;
  `Menu_Item_View` now insets only its hover/pressed/disabled rounded state fill
  by two logical units at the top and bottom. The inset is bounded against tiny
  geometry so any non-zero row retains at least one physical pixel of fill.
  Horizontal inset, row measurement, state colors, and input semantics are
  unchanged. Debug/release warning-as-error direct `gprbuild` passes for both the
  unit-test and demo projects. Under Xvfb, `Tests.Theme_Menu_Metrics` passes in
  both profiles; each full run remains 96/97 suites and 3,601/3,602 assertions,
  with only the pre-existing `Tests.Thread_Stress` native-size prerequisite
  failure. The canonical Sonbal `rake test-build` entry currently stops before
  Guiyom compilation because the deliberate `third-party/` permission boundary
  prevents GN from rewriting Skia's `out/.../args.gn`; the direct build reuses the
  already-generated Skia artifacts without changing that boundary. The maintainer
  accepts the reduced state-fill height in the native demo. This refinement is
  therefore closed without changing row measurement, input semantics, hover color,
  or disabled-text treatment; those separate presentation questions remain available
  for their own later review.
- A second concrete 2026-09-12 Menu Item review reopens only the paired state-color
  presentation needed to avoid optical misjudgment between adjacent states. The
  accepted two-logical-unit vertical state-fill inset and 32-logical-unit interaction
  row remain unchanged. Enabled hover now uses the midpoint of the existing neutral
  `control_bg(Normal)` and `control_bg(Pressed)` roles, giving both Light and Dark a
  distinct intermediate step while Pressed keeps its existing role. Disabled Menu
  Items no longer paint a rounded Disabled control background; they keep the flat menu
  surface and de-emphasize only the label by compositing the menu background over its
  bounded label geometry at half alpha. This reuses existing Theme values and the
  established disabled-foreground treatment without adding a Menu-specific Theme token
  or changing input semantics. Debug/release direct warning-as-error test builds pass;
  Xvfb `Tests.Theme_Menu_Metrics` passes in both profiles, and both full Xvfb runs remain
  96/97 suites with 3,601/3,602 assertions, with only the pre-existing
  `Tests.Thread_Stress` native-size prerequisite failure. Debug/release direct demo
  builds also pass. The maintainer accepts the combined native result on 2026-09-12:
  File/Edit/Help hover/open contrast and popup disabled rows now read coherently together,
  while the already accepted state-fill height remains correct. The paired color refinement
  is therefore closed.
- Status: DGA-01 through DGA-04 remain complete at their accepted checkpoints. Both the
  concrete Menu Item height refinement and the paired hover/disabled color refinement are
  accepted and closed. Theme Review otherwise remains explicitly deferred without
  acceptance by operator decision on 2026-09-07. The Tab_View consumer spiral, WB-06
  Wayland size-control gate, and Clipboard CLIP-E spiral remain closed. This demo slice
  no longer owned the global resume point at that checkpoint; the
  later shared focus-presentation review is owned by
  [Theme presets](theme-presets.md). The former Button-only halo was superseded;
  current Button/Image_Button focus geometry is owned by
  [Theme Metrics](../architecture/theme-model.md#34-metrics), with the bounded
  validation checkpoint in [the portfolio](README.md#active-execution-order).
  This demo visual gate is closed and no longer owns the project resume.
- The 2026-09-11 authorized `Framework` review confirms that the page remains usable at
  the 640x480 minimum size and that the system-tray Show/Update/menu Action/Hide path works.
  It also exposes three presentation/observability defects: unchanged diagnostics gave the
  operator no proof that Refresh actually captured a new snapshot; the label
  `Retained top-menu snapshot items` exposed an implementation term without explaining the
  observed count (14 is the expected complete File/Edit/Help tree); and successful tray
  operations displayed the raw Clair status code `0` instead of a user-facing result. The
  operator also requested a narrow-width Button text-layout review.
- The bounded Framework repair adds a saturating visible diagnostics refresh count, changes
  the menu result to `Menu snapshot: 14 items copied from File/Edit/Help.`, reports semantic
  tray success text while retaining numeric status only on failure, and shortens the two
  longest Framework Button labels to `Refresh Diagnostics` and `Run Guiyom.Action`. Source
  review confirms Button measurement receives finite parent width and Button drawing clips
  child content to the control body; no production Button overflow defect is established by
  the current evidence, so no Widget semantics are changed merely to hide a demo label issue.
- Debug and release warning-as-error `rake demo-build` pass after the Framework repair, and
  the detached `rake systray-test` remains clean. No production Runtime, Widget, Menu, or
  Systray API changed.
- The authorized follow-up confirms the first Framework repair: diagnostics begin at refresh
  1 and increment once per `Refresh Diagnostics` activation while unchanged Runtime/Session
  values remain stable; Show/Update/Hide now report clear semantic success without raw status
  `0`; and `Run Guiyom.Action` increments the visible execution count. The 14-item menu line
  reads naturally but still does not tell the operator which concrete entries were copied, so
  that remaining observability gap stays inside DGA-04.
- The second bounded repair formats the actual retained Snapshot through only public
  `kind_at`, `label_at`, and `parent_position_at` observations before releasing it. The
  authorized follow-up confirms that the shortened `Refresh Diagnostics` and
  `Run Guiyom.Action` labels remain natural at the 640x480 minimum. The operator prefers the
  snapshot contents as one unambiguous flattened visual sequence instead of hierarchy
  punctuation, so the presentation now emits each root menu immediately followed by its direct
  captured children: `File, New, Open, [separator], Exit, Edit, Undo, Redo, [separator], Cut,
  Copy, Paste, Help, About Guiyom...`. The sequence is derived from Snapshot observations rather
  than hard-coded labels. Presentation remains capped at 32 snapshot entries and 64 characters
  per label so demo growth cannot turn the diagnostic label into unbounded traversal/output
  work. Debug and release warning-as-error `rake demo-build` pass with this change.
- The final authorized Framework follow-up confirms the flattened snapshot sequence
  is legible in the requested File -> children -> Edit -> children -> Help -> children
  order, and the shortened Button labels remain natural at 640x480. Diagnostics refresh,
  Action execution, retained Menu snapshot presentation, tray Show/Update/menu/Hide feedback,
  minimum-size accessibility, and the corrected status text are therefore sufficient to close
  DGA-04 at this checkpoint. Further font-size, spacing, and layout polish is deliberately
  deferred rather than treated as a completion blocker. Exact next project point is owned by
  `docs/roadmaps/README.md`.
- On 2026-09-07 the operator selected a new demo Window policy: initial
  client size 800x600, minimum client size 640x480, and unbounded maximum.
  The initial size continues to come from `Guiyom.Widget.Window.create`; the
  minimum uses the existing public `Window.set_size_limits` API rather than
  a demo-only resize path or a new convenience API. Warning-as-error
  `rake demo-build` and `rake test-build` pass after this policy change.
- The former seven-page partial gallery is now a comprehensive feature gallery with
  a bounded Tab View consumer page plus Framework diagnostics. Page construction and
  page-only callbacks live in `Guiyom_Demo_Pages`; lifecycle/navigation remain
  in the small application owner.
- The demo now owns `Guiyom.Default_Runtime.Owner` explicitly and initializes its
  Session from that Runtime, so the Framework page can display real Runtime,
  selected Display Provider, and Session diagnostic snapshots without hidden
  process-global GUI authority.
- All currently implemented concrete public Widget surfaces in this roadmap are
  represented. A source/coverage audit finds no missing required concrete Widget
  package; abstract/shared bases remain covered through concrete descendants.
- The user-activated Tab_View spiral extends the same gallery with a real twelve-tab
  consumer exercising focusable page content, overflow, semantic selection status, title
  replacement, and explicit add/detach ownership. On 2026-09-07 the operator confirmed
  that it behaves as intended and chose to defer remaining UI/presentation refinement.
  That closure does not convert either Tab_View UI polish or Theme Review into visual
  acceptance; `Framework` resumes as the current DGA native point.
- The public `Guiyom.Widget.Dialog` constructor is now represented through the
  existing About consumer rather than a duplicate demo-only dialog. About delegates
  parent/session validation, modal Window creation, checked initial size, and rollback
  to Dialog while retaining its own labels, Close action, initial focus, native-close
  policy, and visible-on-return behavior. This refactor adds no new visual surface and
  does not reopen the previously accepted About presentation checkpoint.
- The 2026-09-21/22 AD-03/04/05/06 gates extend that same existing About consumer
  rather than adding a standalone manual fixture. Both the Help-menu About action and
  the Menus & Dialogs page pass `demo/sample.svg` as the bounded logo, `Widget toolkit
  feature gallery` as the description, `Nimfsoft` / `https://nimfsoft.com` as the
  website, and one short demonstration `license_text` through the public About
  surface. Direct debug full-demo linking passes and release warning-as-error
  compilation passes for both changed demo units. This gives the authorized operator
  one ordinary application path for logo/description/link/License Light/Dark, scale,
  focus, scroll, and Desktop-handoff review while keeping deterministic About semantics
  in unit tests. On 2026-09-22 the maintainer completed a native review of the current
  About Window and reported normal functionality. Visible layout/presentation areas
  still need polish; that work is intentionally deferred and is not an active demo gate.
  No exhaustive theme/scale matrix is claimed beyond the operator evidence reported.
- On 2026-09-08 the existing Theme-page `Expander` became the concrete
  consumer for bounded expand/collapse height motion. Implementation and
  automated regression are complete; no duplicate demo Expander was needed.
  Native visual confirmation is still pending and should be folded into the
  already-pending Debian `rake demo` run: verify smooth expand/collapse,
  mid-motion reversal, clipping, mouse/Space/Enter responsiveness, and ordinary
  resize/HiDPI behavior. This pending motion check does not accept or reopen the
  separately deferred Theme Review. After WB-06 native acceptance, `Framework`
  remains the DGA-04 return point.
- The Framework page exercises `Guiyom.Actions`, retained
  `Guiyom.Menus.Snapshots`, Runtime/Session/Provider diagnostics, and the optional
  `Guiyom.Systray` adapter. Tray presentation is not requested at startup; the
  operator explicitly chooses Show/Update/Hide and may activate its published
  menu Actions.
- The official demo intentionally imports optional `guiyom_systray.gpr`, and
  `rake demo-build` therefore chains through `systray-build`. Core `libguiyom`,
  core tests, and C consumers of the canonical `libguiyom` retain their previous
  dependency boundary.
- On 2026-09-21 the sibling Clair Systray callback surface changed from the old
  inherited `Handler` object to explicit C-convention activate/action callbacks plus
  one caller-owned `System.Address` context. `Guiyom.Systray` now adapts that contract
  directly with its existing caller-owned `Context`: the Context address is the only
  callback context, semantic dispatch remains in the adapter, and no global callback
  registry, manager, task, or parallel lifetime owner was added. The existing
  reentrant-menu-replacement and activation-Action lifetime tests run successfully in
  a focused debug executable. Debug/release warning-as-error compilation passes for
  the adapter and `guiyom_demo_pages.adb`; the release focused executable reaches link
  only after successful compilation and is blocked solely because release Skia
  archives are not currently generated in this workspace. The previous Clair
  `Handler` compile blocker therefore no longer prevents the demo source from
  consuming current Clair.
- Warning-as-error `rake demo-build` and `rake test-build`, optional
  `rake systray-test`, and static/shared `rake c-smoke` all pass. The restricted
  full runner remains 83 suites, 438 cases, and 2,261/2,261 assertions passing;
  its 21 errors are only the existing XCB authorization boundary.
- A Windows UCRT64 cross-build recheck was attempted because the demo now imports
  the optional systray artifact. It stopped before demo compilation in unchanged
  core/dependency setup: the sibling Clair checkout lacks the selected Windows
  generated linker-options/probe artifacts, and the unchanged Windows
  `Guiyom_Objects` project also reports an empty-C-language warning under `-we`.
  Do not patch Clair or unrelated core build ownership from this
  demo slice; repeat the cross-target gate after its owning prerequisites are
  restored.
- Sonbal cannot perform DGA-04 because its desktop execution reaches the same
  `XCB_CONN_CLOSED_PARSE_ERR` authorization boundary. An authorized Debian
  desktop `rake demo` run on 2026-09-05 now confirms that the comprehensive
  gallery Window launches and renders its Overview page. This is startup evidence
  only, not visual acceptance of the refactored demo.
- The refactored demo application itself requires an explicit native UI review.
  Inspect navigation width/text fit, spacing and density, page composition,
  resizing behavior, and every category page before DGA-04 can close. Fix demo
  presentation defects exposed by that review even when the underlying Widget is
  already functionally accepted.
- The first native review also exposed toolkit-level layout-contract ambiguity.
  The documentation audit is complete; `layout-model.md` owns the clarified
  gap/padding/margin, Grid, and DCTR/LCBS/EBRA rules.
- The first source-conformance repair closes the LCBS/lifetime seams: measurement
  rechecks `Alive` after its liveness retain, Grid child/cell publication and
  detach are coherent under structural LCBS with exactly one placement per child;
  generic `Grid.add` fails before reparenting, and rejected span arithmetic
  publishes no partial Grid topology. Stack selection no longer retains stale
  children or arranges hidden ones.
- Grid intrinsic measurement now derives from visible child measurement, track
  weights, spans, and gap rather than committed Geometry. Setters validate before
  mutation, equal/default assignments are no-ops, and changed values invalidate
  after LCBS release. Exact cumulative integer distribution is shared with Box, and
  the dense implicit-track model admits at most 4,096 tracks per axis before any
  index-derived allocation or traversal. Hidden high-index cells do not expand
  ordinary layout, and redundant derived max-track cache state was removed.
- Box and Grid now use non-negative `Extent` gap values and share the
  backend-neutral `Guiyom.Widget.Layout.Insets` padding value. Padding contributes
  exactly once to intrinsic measurement, resolves one bounded inner rectangle for
  arrangement, and collapses exhausted axes to zero without wrap. Box orientation,
  gap, and padding setters enforce the same Alive/no-op/invalidation protocol; the
  signed C Box-spacing boundary rejects negative foreign input before `Extent`
  conversion without weakening semantic fail-fast behavior. Generic child margin
  remains deliberately deferred.
- Warning-as-error `rake test-build`, `rake demo-build`, optional systray tests,
  and static/shared C smoke pass. Restricted full regression is 84 suites, 458
  cases, and 2,285/2,285 passing assertions; the only 21 errors remain the known
  Sonbal XCB authorization boundary.
- The comprehensive demo now consumes the toolkit padding contract directly: the
  body below the edge-to-edge Menu Bar uses a 16-logical-unit outer inset, the
  sidebar/content gap remains 16, navigation uses an 8-unit vertical rhythm, and
  gallery pages use a common 12-unit section gap. No fixed sidebar width or spacer
  Widget was introduced; natural Button measurement remains authoritative until
  native evidence requires a stronger size policy. `rake demo-build` and
  `rake test-build` pass.
- Authorized FreeBSD native screenshots confirm the current Overview, Selection
  Controls, and Layouts pages have no observed navigation clipping or text-fit
  regression at the former 1,180x760 start size. At that checkpoint the
  requested default start size was 1,024x768 (4:3); aspect ratio remained
  user-resizable rather than locked.
  Warning-as-error `rake demo-build` passes after the change.
- Authorized FreeBSD review at the new 1,024x768 default accepts Selection
  Controls and Layouts composition/text fit. The Images page exposed a concrete
  responsive-layout requirement after its comparison viewport was bounded.
  `Layout.Flow` now supplies the minimum horizontal wrapping primitive: stable
  child order, finite-width wrapping, common spacing/padding semantics, hidden
  child exclusion, and O(N) measure/arrange with O(1) auxiliary state. The Images
  page is its first consumer and keeps the three 240x180 preferred comparison
  panels on one line when they fit, wrapping them when width is constrained.
  Warning-as-error `rake test-build`/`rake demo-build`, static/shared `rake c-smoke`,
  and `rake systray-test` pass. Restricted full regression is 84 suites, 463 cases,
  and 2,292/2,292 passing assertions; the only 21 errors remain the known Sonbal
  XCB authorization boundary. A 4,096-child deterministic Flow regression covers
  nonrecursive large-tree execution.
- FreeBSD native screenshots accept Flow reflow itself: Images stays on one line
  at 1,024x768 and preserves panel order while wrapping under constrained width.
  A scale-2 screenshot at physical 1,600x1,200 / logical 800x600 originally showed
  the third image missing. Follow-up diagnosis proved this was not real vertical
  overflow: Flow had been measured against the broader grow-parent maximum
  (744x230 one-line content) and later arranged in a narrower content allocation,
  where 2+1 wrapping required more height than the stale measurement committed.
  The then-current 800x600 native minimum remained in place.
- The Scroll safety/state foundation found by the audit is now repaired.
  `Scroll.Context` publishes one coherent non-negative snapshot, stores actual
  viewport/content extents, treats equal normalized state as a no-op, and reports
  layout geometry without recursively re-arming that layout pass. Observer
  registration is bounded to 64 entries, owns Widget lifetime pins, supports
  explicit detach, and uses an in-flight handoff so callbacks execute outside the
  Scroll mutex and reentrant detach is safe. `Scroll_Bar` owns a state lease rather
  than a borrowed Context pointer, so Context storage may end first; Scroll_Viewport
  and List_View detach their embedded-context registrations during destruction.
  Scroll_Viewport wheel arithmetic now saturates/clamps extreme signed deltas instead
  of relying on signed multiplication/addition.
- Deterministic validation adds `Tests.Scroll_Contract`, including normalized
  no-op/clamp, negative/extreme geometry, coherent snapshots, the 64-observer bound,
  duplicate/detach lifetime accounting, reentrant detach, Context/lease lifetime,
  Context-before-ScrollBar destruction, Scroll_Viewport extreme wheel input, and
  teardown. Warning-as-error `rake test-build` passes. The restricted run reaches
  85 suites, 470 cases, and 2,452/2,452 passing assertions; the only 21 errors are
  the known Sonbal XCB environment boundary. Authorized FreeBSD 15.1 X11
  execution of the current 88-suite binary passes 88/88 suites, 601 cases,
  3,202/3,202 assertions, and 0 errors/diagnostic failures/total failures, so the
  Sonbal-only XCB errors are not treated as a native backend failure. Final
  `rake demo-build`, static/shared `rake c-smoke`, and `rake systray-test` pass.
- The project-wide architecture audit and its approved repair set are complete.
  Current package, ownership, naming, and dependency contracts are owned by the
  architecture documents and source/build metadata rather than the retired audit
  roadmap.
  `Scroll_Viewport.Axis_Policy` now preserves the finite constraint on a non-scrolling
  axis while allowing the other axis to measure unbounded content; existing
  construction remains bilateral-scrollable by default. Deterministic coverage
  places a real Flow with three 240x180 children in a 500x300 vertical-only
  Scroll_Viewport and proves 2+1 wrapping, 372 content height, zero horizontal range,
  and stable constrained width after vertical offset. Warning-as-error build,
  demo build, static/shared C smoke, and the restricted full runner pass at
  88 suites / 487 cases / 2,500/2,500 assertions plus only the known 21 Sonbal
  XCB environment errors.
- Images consumes that policy directly: the page root is a horizontally
  constrained / vertically scrollable `Scroll_Viewport`, with the existing title and
  Flow inside one Column. The scaling comparison keeps its shared 240x180 image
  viewports and Flow wrapping. A later native review still showed the Aspect Fill
  image missing even though the 88-suite FreeBSD/X11 run passed 600 cases and
  3,200/3,200 assertions. A new deterministic regression now measures a Stack-hosted
  vertical Scroll_Viewport at a broad 768-pixel maximum, arranges it at 500 pixels, and
  proves the actual constrained width triggers remeasurement to 2+1 / 372-pixel
  content before wheel routing advances the offset. The restricted run is
  88 suites / 488 cases / 2,502/2,502 assertions plus only the known 21 Sonbal XCB
  environment errors. Linux Xvfb at physical 1600x1200 / logical 800x600 confirms
  the corrected demo allocation is 585x536 with 492x444 content, hence zero vertical
  range at the supported minimum; XWD pixel analysis restores the missing lower
  image band at y=624..983. Authorized FreeBSD scale-2 1600x1200 / logical
  800x600 review now accepts the corrected 2+1 layout: the complete Aspect Fill
  image is visible, there is no horizontal drift, and no Scroll_Bar is present
  because the content fits the viewport. The current native regression also
  passes 88/88 suites, 601 cases, and 3,202/3,202 assertions with zero failures.
  Images-at-minimum is therefore closed. An authorized FreeBSD scale-2 screenshot
  at the same logical 800x600 minimum now also accepts the Basics & Text visual
  composition: title/instructions, both Buttons, click counter, both Text Fields,
  and status text are fully visible with no observed clipping, overlap, or
  horizontal drift. The accompanying native regression remains 88/88 suites,
  601 cases, and 3,202/3,202 assertions with zero failures. Native interaction
  review now also accepts semantic Button activation (the counter increments),
  historically confirmed the then-present pointer-transparent Button did not accept
  pointer activation or change the counter, and confirms direct text entry plus
  focus handoff between both Text Fields. The 2026-09-12 follow-up replaces that
  specialized hit-test sample with a real `Disabled Button`: it remains
  pointer-opaque, rejects pointer/key activation and keyboard focus, and consumes
  the Theme `Disabled` presentation. Deterministic coverage passes, and the
  authorized 2026-09-12 native follow-up accepts its reduced text/border contrast
  plus removed relief as immediately legible without a hatch/pattern layer.
  A follow-up authorized FreeBSD run selected the current Cim libhangul sample
  explicitly and accepts Korean IME composition plus commit in both Text Fields.
  Focus moves between the two fields correctly, and composition target handoff is
  observed without stale retargeting. Basics & Text native visual/interaction
  acceptance is therefore closed. The same authorized FreeBSD logical 800x600
  review accepts the Progress & Scroll page composition and all tested interaction
  paths: progress stepping clamps at 100, Reset returns to zero, the standalone
  horizontal thumb drags normally, and the bound vertical Scroll_Viewport supports
  wheel/thumb travel to both ends. The remaining horizontal midpoint action exposed
  a demo-only semantic mismatch rather than a Scroll_Bar defect: the Context uses a
  20-unit viewport over a 100-unit content extent, so its maximum offset is 80 and
  assigning offset 50 correctly maps beyond half of the thumb travel. The demo now
  labels the action as a midpoint operation and derives `(content - viewport) / 2`
  from one coherent Scroll snapshot instead of assigning the literal offset 50.
  Warning-as-error `rake test-build` passes, the restricted runner still passes
  `Tests.Scroll_Contract` and all 2,502 executed assertions with only the known 21
  Sonbal XCB authorization errors, and the changed demo unit compiles warning-as-
  error directly. Full local `rake demo-build` is presently blocked before demo
  compilation by unrelated in-progress Clair systray source changes; no Clair source
  was modified from this work unit. The authorized native recheck on 2026-09-06
  confirms that the corrected midpoint action places the horizontal thumb at the
  center. Progress & Scroll native visual/interaction acceptance is therefore
  closed.
  The functional acceptance above remains valid, but native visual review on
  2026-09-19 subsequently reopened Scroll_Bar presentation as SB-05. The horizontal
  bar shares a Row with a normal Button; Row cross-axis stretch exposed that
  Scroll_Bar had been drawing its entire allocated height instead of retaining the
  Theme scrollbar thickness, while the vertical bar happened to stay narrow.
  Production Scroll_Bar now centers one Theme-thickness visual/hit strip inside any
  cross-axis surplus, uses the same transposed geometry for both orientations,
  replaces blocky three-rectangle arrows with round-ended two-line chevrons, exposes
  a neutral rounded inner track, and gives the thumb neutral hover/press feedback.
  The demo itself needs no compensating layout hack. Native review accepts this SB-05
  direction as materially better while deferring cosmetic micro-tuning.
  Native interaction review then activated SB-06 because traditional endpoint
  buttons remained one-shot when held. Production Scroll_Bar now preserves the
  immediate line/page action and adds monotonic **400 ms initial / 50 ms repeat** for
  arrows and thumb-external track regions, with no repeat for thumb drag. Track repeat
  stops when the moving thumb reaches the held pointer; leaving the pressed region
  pauses and lets the bounded Session pulse expire, while re-entry resumes through the
  existing capture path. Repeat uses the shared temporal pulse without publishing an
  animation hint, so the hold itself does not force an extra full-window layout/paint
  cadence. Release/reset/disable/detach retire repeat. The demo still needs no special
  timer or layout code. Exact native resume is to hold both endpoint
  arrows and both track sides on this page and verify line/page repeat, thumb-stop,
  move-out/re-entry, release, and endpoint behavior.
  Authorized FreeBSD logical 800x600 List View review accepts the page
  composition, pointer selection handoff, wheel scrolling, vertical thumb travel
  to both ends, and clean virtualization through `Virtual Item # 10000`. The same
  review found one interaction defect: after selecting a row by pointer, Up/Down/
  Home/End did not act because the focusable List_View never requested its owning
  Window's widget focus, leaving Window key routing on the previous target or no
  target. A deterministic reference-Runtime regression reproduced the defect before
  repair (`Down`: expected selected index 2, actual 1). Focusable List_View now
  requests exact owning-Window focus on primary press, publishes focus state on
  Focus_In/Focus_Out, and renders the existing Theme focus-ring metrics as a
  non-color-only boundary outside the List_View viewport, avoiding overlap with
  row content. The Combo_Box popup's derived List_View is explicitly non-focusable
  so the Combo_Box remains the keyboard owner and its
  Focus_Out popup-retirement contract is not triggered by a popup-row press. The
  regression covers pointer selection, focus publication, focus-boundary rendering,
  and Up/Down/Home/End routing. Warning-as-error `rake test-build` passes; Linux
  Xvfb reaches 87/88 suites, 602 cases, and 3,204/3,205 assertions, with the sole
  failure the pre-existing Xvfb `Tests.Thread_Stress` native-size timing boundary.
  Static/shared `rake c-smoke` passes. `rake systray-test` passed earlier in this
  work unit; a later `rake demo-build` retry is currently blocked in unrelated
  in-progress sibling Clair systray source (`clair-systray-dbus_menu_response.ads`)
  before Guiyom demo compilation, and no Clair source was modified here. Authorized
  native recheck on 2026-09-07 accepts the repaired List View interaction gate: a
  pointer-selected row shows the outer focus boundary, Up/Down move selection, End
  reaches `Virtual Item # 10000` with automatic scrolling, and Home returns to
  `Virtual Item # 1`. List View is therefore closed for DGA-04. The operator observed
  additional non-blocking bugs but explicitly deferred them because later native
  review opportunities remain; they do not reopen this completed focus/key gate unless
  a future defect invalidates one of its accepted behaviors.
- Menus & Dialogs pre-acceptance inspection found that `Menu_View` still discarded
  `Separator` and `Submenu` snapshot entries entirely, so the demo's advertised
  Action / separator / Submenu / Nested Action preview was not actually complete.
  `Menu_View` now preserves all three menu item kinds. Separators are non-interactive
  bounded-height Widget rows drawing one inset Theme-border line; Submenu rows retain
  only the immutable snapshot position and reconstruct their child view from the owning
  retained snapshot before publishing it through the existing Window Presentation popup
  authority. No new popup manager, registry, global state, or borrowed Menu pointer was
  introduced. Null/disabled Action rows are now explicitly non-interactive and
  non-focusable. The Menu View outer panel padding is also measured in physical units,
  matching arrangement under non-unit display scale.
- Deterministic coverage now proves Action/Separator/Submenu preservation after the
  source Menu tree is destroyed, nested Action lifetime, inert Action behavior, real
  authoritative Window popup publication/retirement for a Submenu, and separator Theme
  geometry/rendering. Debug and release warning-as-error `rake test-build` pass, as do
  `rake demo-build`, static/shared `rake c-smoke`, `rake systray-test`,
  `rake verify-theme-boundaries`, and `rake verify-c-api-abi`. The restricted no-display
  run is 89 suites / 499 cases / 2,542 assertions with all 2,542 assertions passing and
  only the known 21 XCB authorization errors. The rebuilt Xvfb run is 88/89 suites /
  611 cases / 3,223 of 3,224 assertions passing; its sole failure remains the pre-existing
  `Tests.Thread_Stress` native-size observation prerequisite. `Tests.Menu_Presentation_Lifetime`
  and `Tests.Theme_Menu_Metrics` both pass under Xvfb.
- The first authorized Menus & Dialogs native review on 2026-09-07 confirms that
  File/Edit/Help open, menu/context separators are present, the page Menu View exposes
  Action/Separator/Submenu, the nested popup opens, Context Menu inert input stays inert,
  both About launch paths open/close, and repeated popup use shows no observed stale
  interaction state. It also rejects the current presentation on concrete grounds:
  separators are too strong; Menu Bar hover/press fill reaches the bar border; the
  stretched page preview anchors its nested popup beyond the useful content edge; menu
  Action execution is not distinguishable in the demo; Context Menu separator rhythm is
  asymmetric; and About stretches Close across the dialog near the content instead of
  presenting a bounded bottom action.
- The bounded repair keeps existing owners and Theme schema. Menu separators now use
  `palette.divider` instead of the stronger outline `palette.border`; Menu Item hover uses
  the neutral `control_bg(Normal)` role while Pressed remains the existing Pressed role;
  Menu View rows are contiguous so the four-unit panel inset and centered nine-unit
  separator produce symmetric visual spacing; and Menu Bar measure/arrange reserves its
  capped border outside the header-row state fill. The demo wraps the standalone Menu
  View in a Row so it keeps intrinsic width and gives Action Item, Nested Action, and
  Context Action distinct status text. `Window.Presentation` still owns popup authority;
  its existing preparation step now clamps the measured popup rectangle inside the
  hosting Window before publication, with no second popup manager or public API. About
  now uses one private action-row Widget: content grows above it, the root owns a
  twelve-unit inset/gap, and Close keeps natural size at the bottom-right.
- Deterministic regression covers Menu Bar border reservation, neutral Menu hover,
  divider rendering, contiguous menu rhythm, negative/right/bottom popup clamping, and
  bottom/right natural-size About actions. Debug and release warning-as-error
  `rake test-build`, `rake demo-build`, static/shared `rake c-smoke`,
  `rake systray-test`, `rake verify-theme-boundaries`, and `rake verify-c-api-abi` pass.
  The no-display run is 89 suites / 501 cases / 2,547 assertions with all assertions
  passing and only the known 21 XCB environment errors. Xvfb is 88/89 suites / 613
  cases / 3,228 of 3,229 assertions passing; the sole failure remains the pre-existing
  `Tests.Thread_Stress` native-size observation prerequisite.
- The 2026-09-07 operator decision accepts the repaired Menus & Dialogs presentation
  at the current spiral checkpoint. Separator contrast/rhythm, File/Edit/Help state-fill
  containment, intrinsic-width page Menu View with bounded Nested Action popup, visible
  status changes for all three Actions, Context Menu inert behavior, and the repaired
  About bottom-right natural-size Close layout are sufficient to close this DGA-04 slice.
  This is checkpoint acceptance, not a permanent visual or interaction freeze: a later
  concrete application/backend/widget defect may open the smallest relevant menu/dialog
  spiral. The sibling-header hover policy deferred at this 2026-09-07 checkpoint was
  subsequently implemented and accepted by Menu Interaction MI-01; only stronger visual
  de-emphasis for inert/null Action rows remains part of that historical deferred
  presentation policy. Theme Review was the next DGA-04 native point, followed by
  Framework.

- The completed 2026-09-19 Menu Interaction MI-05 acceptance hands two non-blocking
  widget-level native rechecks back to this Menus & Dialogs spiral rather than keeping
  the cross-cutting Menu Interaction roadmap open. First, Wayland should receive one
  focused operator recheck of Menu_Bar/Menu_View keyboard navigation and focus behavior
  (Right/Left/Up/Down/Home/End/Escape, Tab/Shift+Tab containment, and final focus
  return). Deterministic tests already cover these contracts; this item is native
  confirmation only unless a concrete mismatch is reproduced. The former Xwayland/XCB
  preview Menu_View/Nested Action hover follow-up is now classified: on 2026-10-01 a
  demo popup-row hover failure was reproduced through the backend-neutral Window
  overlay route. Overlay `Mouse_Motion` was consumed before Window hover synthesis, so
  Menu_Item_View rows did not receive `Mouse_Enter`/`Mouse_Leave`. The Window routing
  repair now shares one LCBS-owned hover authority across base-tree and overlay
  targets, retires hover before overlay destruction, and is covered by real
  Window-routed regression plus 100,000-transition stress. No XCB-specific workaround
  or Menu-local hover authority was added. A later authenticated native run may confirm
  presentation, but no unresolved implementation defect remains in this follow-up.
- Theme Review pre-native inspection on 2026-09-07 found three concrete state-consumption
  defects without changing the accepted Light/Dark palette. Check_Box, Radio_Button, and
  Switch already drew a Theme focus ring but `Toggle_Base` never published Focus_In/Out
  state, leaving that rendering path dead. Expander was focusable but exposed no focus
  boundary, Space/Enter activation, key-cancel reset, or mouse-leave reset. Combo_Box
  deliberately retains keyboard focus while its non-focusable popup List_View is open, but
  its draw path hid the focus ring whenever expanded.
- The bounded repair keeps the existing Theme schema and ownership model. `Toggle_Base`
  now publishes/retire focus state for Check_Box/Radio_Button/Switch; Combo_Box keeps its
  focus ring whenever it actually owns focus, including while its popup is expanded; and
  Expander now renders the existing Theme focus semantic, supports Space/Enter press-release
  activation, clears transient press/hover state on cancellation/leave, and publishes
  Focus_In/Out. Expander Theme metrics now observe the inherited scale path consistently.
  A test-only Root Endpoint can provide an explicit Scale_Set and proves that scale 2 reaches
  the child while Widget measure/draw geometry remains in Guiyom's logical coordinate space.
  No new Theme token, manager/registry, public disabled API, or preset redesign was added;
  the existing `theme-presets.md` Disabled-state deferral remains in force.
- Deterministic coverage adds `Tests.Theme_Interaction_States` for toggle focus handoff,
  Expander focus/hover/pressed/Space/Enter/cancellation behavior, scale-2 logical geometry,
  and expanded Combo_Box focus visibility. Debug/release warning-as-error `rake test-build`,
  `rake demo-build`, static/shared `rake c-smoke`, `rake systray-test`,
  `rake verify-theme-boundaries`, `rake verify-c-api-abi`, and `rake ada-shared-smoke` pass.
  The no-display runner is 90 suites / 505 cases / 2,563 assertions with all assertions
  passing and only the known 21 XCB environment errors. Xvfb is 89/90 suites / 617 cases /
  3,244 of 3,245 assertions passing; its sole failure remains the pre-existing
  `Tests.Thread_Stress` native-size observation prerequisite.
- The authorized operator reports on 2026-09-07 that the current Theme Review is not
  acceptable, but explicitly chooses to defer that visual/interaction work and continue the
  DGA-04 spiral to Framework. This is a deferral, not acceptance: preserve the pending native
  checklist for both Light and Dark (Button state/relief; Text Field focus/text/entry;
  Combo_Box focus while expanded plus selection; keyboard focus and checked/on state on
  Check_Box, Radio_Button, and Switch; Expander Tab focus, Space/Enter feedback/toggle,
  hover-leave reset, and focus visibility while hovered/pressed; ordinary-size clipping/
  density and convenient scale-2 logical 800x600 review). Framework is now the exact current
  DGA-04 native point; return to Theme Review later only as the smallest concrete visual
  quality spiral, without retroactively marking this checkpoint accepted.
- A 2026-09-08 Expander motion slice adds bounded smooth height transitions to
  the existing `Guiyom.Widget.Expander`; it does not change the semantic
  `set_expanded`/`is_expanded` API. The target expanded state publishes
  immediately, while a 180 ms smoothstep presentation reveals or clips
  content through intermediate logical heights. Collapse keeps content present
  until the final zero-height frame, rapid reversal continues from the observed
  intermediate fraction, and a scheduling failure or unattached Widget settles
  immediately to preserve interaction semantics. One lazily-created Session
  pulse source is shared by concurrent animations; Widget-private active-subtree
  hints keep per-frame tree work on active paths, and subtree detach settles
  temporal state under the old LCBS boundary. No global animation manager,
  per-Expander task, public animation API, Theme token, or C ABI surface was
  added.
- The main demo already had a real `Theme Expander`; its acceptance content is
  now a compact five-row Label Column so the 180 ms reveal/collapse motion is
  visually inspectable instead of moving only one text line. That checkpoint
  replaced the former plus/minus mark with a bounded five-band vector disclosure
  shape. Native review on 2026-09-19 still found that banded construction
  stair-stepped, so the current presentation supersedes it with the bounded
  two-stroke round-ended chevron recorded in `theme-presets.md` (right when
  collapsed, down when expanded), still without a font-glyph dependency.
  No duplicate gallery Widget was added. Deterministic Expander coverage now
  fixes intermediate expand/collapse height, final visibility, current-height
  reversal, render clipping, scheduling fallback through existing unattached
  cases, and nested-subtree detach settlement. The disclosure/content refinement
  revalidates warning-as-error `rake test-build` and `rake demo-build`; the
  restricted runner remains 91 suites / 519 cases / 2,662/2,662 assertions with
  only the known 21 XCB authorization errors. The preceding motion checkpoint's
  release build, Ada SDK/Theme verification, static/shared C smoke, C ABI
  verification, external Ada shared-consumer smoke, and systray gates remain
  green. Xvfb is 90/91 suites / 633 cases /
  3,351/3,352 assertions; its only failure remains the pre-existing
  `Tests.Thread_Stress` native-size prerequisite.
- A 2026-09-08 follow-up Theme Review visual refinement kept the existing
  Widget contracts and Theme schema unchanged and rounded each band of the
  then-current Expander disclosure shape. That banded approach is superseded by
  the 2026-09-19 two-stroke chevron after native review still found it visibly
  jagged. A checked Check_Box retains the same neutral rounded box
  used by its unchecked state; its original compact neutral V was subsequently
  replaced by the bounded two-stroke checkmark recorded in theme-presets.md
  after the 2026-09-19 native review found the five-piece marker mosaic-like and
  its accent-border hover awkward. The original 2026-09-08 Radio_Button
  follow-up that confined Theme accent to the selection dot is also superseded
  by the 2026-09-19 native consistency repair recorded in `theme-presets.md`:
  Radio Button now uses the same neutral `control_bg(state)` / `border` body and
  `control_fg(state)` indicator semantics as the compact toggle family, with
  hover expressed through the neutral control state rather than Primary accent.
  Deterministic Theme interaction coverage now fixes these color/shape
  relationships and the current Expander chevron/neutral interaction geometry.
  Debug and release warning-as-error `rake test-build`
  and `rake demo-build` pass. The no-display runner is 91 suites / 520 cases /
  2,664/2,664 assertions; all assertion-based suites pass and the remaining 21
  failures are the known XCB authorization/environment errors. Native visual
  confirmation of these three refinements remains pending at the next operator
  `rake demo` review; no Xvfb evidence was refreshed for this slice.
- WB-06 native acceptance is complete as of the authorized operator report on
  2026-09-08, so the Wayland size-control gate no longer preempts DGA-04. Theme
  Review remains deferred without acceptance; its remaining visual checks,
  including Expander motion/presentation polish, can be revisited later as a
  separate bounded spiral. The exact current DGA-04 native point is `Framework`.

## Coverage Contract

Concrete/public Widget coverage required in the main demo:

- top-level `Window` as the application host;
- `About_Dialog` and `File_Dialog` through explicit launch actions;
- `Label`, `Button`, `Hyperlink`, `Text_Field`, and `Text_Editor`;
- `Check_Box`, `Radio_Button`, `Switch`, `Combo_Box`, and `Expander`;
- `Progress_Bar`;
- `Scroll_Viewport` plus horizontal and vertical `Scroll_Bar` examples;
- virtualized `List_View`;
- `Image`, including Stretch, Aspect Fit, and Aspect Fill examples, plus
  `Image_Button`;
- `Frame`, `Split_Pane`, and `Tab_View`;
- `Layout.Row`, `Layout.Column`, `Layout.Grid`, `Layout.Flow`, and `Layout.Stack`;
- `Menu_Bar`, `Menu_View`, and `Menu_Item_View`; and
- `Context_Menu` attachment.

`Dialog` is a public Window-construction facade rather than an independently
instantiated Widget object; the About/File dialog consumers exercise that
surface without adding a fake gallery control. `Layout.Proportional` and other
implementation-only helpers are likewise not gallery entries.

Abstract/shared implementation bases such as `Widget.Object`, `Button_Base`,
`Toggle_Base`, and `Layout.Box` are not instantiated merely to satisfy a list.
Their behavior is exercised through their concrete descendants.

Application-meaningful non-Widget coverage required in the demo:

- explicit Default Runtime and Session ownership/status;
- selected Display Provider identity/capabilities and Session diagnostics;
- `Actions` execution and independent strong lifetime;
- `Menus` plus retained `Menus.Snapshots` capture;
- Light/Dark `Theme` switching and visible state review;
- `Scroll.Context` through live scrollbar state; and
- optional `Guiyom.Systray` initialization, presentation mutation, menu Action
  dispatch, and show/hide requests.

The C SDK, Protocol packages, renderer internals, command channels, resource
pools, backend handles, and test-only seams are not application controls. Their
contracts remain covered by their own tests/roadmaps rather than being exposed
as fake demo Widgets.

## DGA-01. Structure And Lifecycle

Refactor the demo around one explicit `App_Context` owner. It owns the Event
Loop, Default Runtime owner/borrowed Runtime, Session, optional systray Context,
Window, models, Actions, page Widgets, and page-specific retained references.
No new mutable library-global authority is introduced.

Move page construction and page-only callbacks out of the application lifecycle
body into one demo helper unit. Do not create a page framework, registry,
factory hierarchy, plugin system, or generic navigation abstraction solely for
the demo.

The application lifecycle order is:

1. Event Loop;
2. Default Runtime owner;
3. Session leasing that Runtime;
4. Window/pages and optional systray consumer state;
5. Session Event Source;
6. Event Loop run;
7. reverse-order teardown, with systray callback admission closed before Widget
   storage it may reference is destroyed.

## DGA-02. Widget Gallery

Use category pages rather than one page per implementation file. Every required
Widget above must nevertheless appear explicitly and be identifiable from its
visible label/context.

The gallery must remain useful at ordinary desktop sizes. Navigation and content
should use existing Guiyom layout/scroll facilities rather than fixed pixel
placement. Demo-only state changes must use normal public APIs.

## DGA-03. Framework Diagnostics

Provide a Framework page that lets an operator refresh and inspect bounded
Runtime/Session/Provider diagnostics, execute a real `Guiyom.Actions.Action`,
capture a retained Menu snapshot, and exercise the optional systray adapter.
Diagnostics are snapshots on demand; do not add polling, timers, background
workers, or unbounded logs.

Systray failure or lack of a native host must remain observable without making
Window/gallery startup fail. The demo may report the returned status and keep
running.

## DGA-04. Validation And Completion

Deterministic gates:

- warning-as-error `rake demo-build`;
- core warning-as-error `rake test-build`;
- optional `rake systray-test`;
- static/shared `rake c-smoke` to prove the comprehensive demo did not widen the
  core/C SDK dependency boundary; and
- restricted full regression with only the already known native authorization
  boundary allowed.

Native completion requires authorized desktop review of the demo application,
not merely successful Window creation. Review the gallery shell/sidebar for text
fit, spacing, density, resize behavior, and usable content allocation, then check
all category pages, Light/Dark switching, menus/context menu/About dialog,
Progress/Scroll interaction, image modes, List View, Framework refresh/Action,
and systray show/menu/hide behavior where the native host supports it. Any demo
presentation defect found during this pass remains DGA-04 work until corrected
and rechecked.

## Deferred

Do not add screenshot automation, a generic showcase metadata registry,
accessibility inspector, live renderer/backend object browser, benchmark runner,
or C API console merely to make the demo look comprehensive. Add such tools only
for a concrete validation requirement.
