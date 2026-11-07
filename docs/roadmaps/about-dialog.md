# Dialog / About Dialog Roadmap

## Current Checkpoint

- **2026-11-03 shared R8 Frame/Scroll_Bar contour — FreeBSD and Linux automated qualification complete.**
  The separate [border checkpoint](common-widget-border.md#current-checkpoint)
  owns the full-bounds License composition, shared trailing contour and exact
  evidence. FreeBSD focused/full and exact-commit Linux full Debug/Release gates
  pass. The real About/License visual gate is FreeBSD Debug-only; physical/user
  aesthetic acceptance remains open. The notice-only evidence below predates
  this geometry change and does not qualify it.

- **2026-11-03 Demo License notice for visual scrollbar review — verified.**
  Both Demo About entry paths use one shared, longer newline-separated notice
  containing a clearly labelled 0BSD example with template placeholders and
  representative Skia and HarfBuzz license texts. This is example display content,
  not a Guiyom relicensing statement or a complete distribution/legal-notice audit.
  Existing About/License composition and automatic vertical scrolling are reused;
  Frame, Scroll_Bar geometry and endpoint buttons are unchanged. The first visual
  probe exposed a second Help/About path still using the short placeholder; both
  paths now reference the shared Demo constant. This was notice wiring, not a
  scrollbar layout defect; the first failed probe is retained. FreeBSD Debug and
  Release Demo builds pass. The private-Xvfb Help → About → License capture shows
  the representative notice and the existing right vertical scrollbar. Evidence:
  `build/tmp/demo-license-notice-v1/visual-v2/receipt.json`, SHA
  `eeeaa8747bc87eadc699d51408d491e9274e59176a7060bb09cca04e76db382d`;
  `visual-v2/license.png`, SHA
  `6790a8e9be973dd7608c6629c8fc48ce9a36380aa9dc78ff30191b300a229ace`.
  Source, build logs, binaries and dependency/index fences were verified; owned
  Xvfb exited zero and the Demo ended through expected cleanup SIGTERM, with no
  surviving owned process. This verifies scrollbar visibility only, not further
  navigation, wheel behavior, width/radius changes or physical desktop acceptance.

- **2026-10-21 post-commit native About visual gate — automated only.**
  Guiyom commit `6024fccb` FreeBSD Debug/Release demos built and ran
  in independently owned Xvfb servers. Real XTest events exercised
  Help -> About -> License -> Back -> Close. The native About X11
  Window was observed and retired; License differed visually from
  About, while Back restored an identical whole-screen About raster.
  The top-left 320x56 menu-region pixels before opening and after
  closing About were also identical (MAE 0) in both profiles.
  All six screenshots match between Debug and Release, and both
  demo/Xvfb process groups reaped without surviving descendants.
  Evidence is in `build/tmp/about-natural-height-20261020/`,
  file `freebsd-xvfb-about-visual-both-20261021.zip` (SHA-256
  `a767acd2b6f198a5e15f4bbf4002750f0e068ae003547b2a6ffdd588eccf6349`).
  C API owns the separate macOS same-source C-host/Demo preflight and
  Windows staged bundle checks. None of this proves physical pointer/
  keyboard, native window reactivation, HiDPI desktop appearance, or
  real C-host manual click/close; those gates remain operator-owned.
  No production or public API change was required.

- **2026-10-21 AD-12 full and focused native Cocoa automation passes on
  the frozen current Guiyom source.** The prior full-suite failure was not
  incorrect UTF-16 conversion: marked (2,3) and selected (5,0) were correct
  immediately, while candidate-caret geometry was initially unavailable
  (height 0) until ordinary event-loop progress published it (height 14).
  A test-only change now asserts the ranges immediately and requires geometry
  within 256 existing event opportunities with the same native client.
  No Cocoa product, DCTR, LCBS, EBRA or callback behavior changed.

  Native macOS Debug and Release full suites, built from the exact current
  FreeBSD Guiyom first-party snapshot (1,028 files; SHA-256 manifest
  04ac9d2ac0fde169075e470d3c98fa682cb453ae30ec116b61e6aac9da086dfc),
  with independently checked pinned Clair (745) and Cim (85) source files,
  each pass **105/105 suites, 1,220 cases, 132,265 assertions**, C ABI,
  Ada SDK and theme boundary gates. Each profile's eight native About
  probes pass: three ordinary height/prepared/native-height probes,
  four injected resource failures and one lifetime boundary (five deliberate
  exits 86). The native initial extents are **420x84** minimal, **420x348**
  full. All owned groups settle without timeout or descendants. The
  current-source 23-log/receipt evidence ZIP is
  build/tmp/about-natural-height-20261020/cocoa-current-full-and-focused-20261021.zip
  (SHA-256 3029bc6cc2ff4aaf199403411e958297a987581a4a89bc9396a954e8d3761023).
  This claim uses pinned macOS Clair/Cim sources, not mutable sibling builds.

  On Debian UCRT64, the sealed Windows Guiyom/Clair/Cim archive SHA-256
  is ea8446cff6f5da0c991babdcb86a3506778313825a10f3ac2a90ce738b1b4c6a,
  with 1,028 first-party Guiyom files. Both Debug and Release cross
  test-build, acceptance-bundle, C ABI, Ada SDK interface, and theme
  boundary gates pass. The earlier private Check_Radio_Layout SAL closure
  warning is absent. Windows 11 NUC verified 13 file hashes per profile.
  Both profiles pass 104 canonical suites, 1,203 cases, 132,131 assertions,
  plus the separate native-Form run of 104 suites, 1,204 cases,
  132,323 assertions. Native About initial extents are 420x96 minimal
  and 420x390 full in both profiles. Each runs 16 owned process steps:
  canonical/Skia, About height/prepared/native height, four expected
  candidate fault exit-86 cases, lifetime boundary exit-86, five
  ThreadStress repeats, native Form and unregister-failure exit-86.
  Zero timeouts or remaining bundle-path processes; full interactive
  demo/presentation/input was deliberately skipped.

  Primary evidence: FreeBSD copies in
  build/tmp/about-natural-height-20261020/windows-cross-snapshot-current-receipt.json,
  mac-release-focused-receipt.json and windows-native-evidence-20261021.zip.
  The 70-file native evidence ZIP SHA-256 is
  8272d31214b9dfcaca26490519610dd4552d97c64f4f7566e0ad3f538bf911d1.
  Cross-host native results apply to the frozen sources, not the later
  isolated Ruby archive-inventory traversal optimization; that source-only
  change passed local Ruby tests but was not part of those frozen builds.
  The optional Linux windows-acceptance transport now contains the
  hash-verified Release bundle in local commit f1a4f7b; it was **not pushed**,
  and Debug remains preserved in its separate manifest-linked archive.

  Latest actual-worktree FreeBSD Debug/Release full Xvfb regression also
  passes **122/122 suites, 1,354 cases, 133,294 assertions** per profile
  with C ABI, SDK and theme boundary checks; owned Xvfb and test process
  groups settle. Ruby archive/bundle fixtures pass independently.

  **Exact resume:** sealed automated AD-12 platform/source scopes are
  complete. Physical About/menu focus return, initial readability, fonts,
  scales and wrapping, Windows interactive demo and real Windows C-host
  click/close remain **operator-owned**. Record native input/presentation
  evidence separately before closing physical acceptance. No maximum-height
  API or whole-body scrolling was added.

- **2026-10-20 AD-12 cross-host reconciliation (follow-up; no About product change).**
  The isolated Linux XCB/Xvfb source snapshot (`crosshost-source-manifest.json`,
  SHA-256 `eddb79e95c97cd9849ee3e295dd6a1445d05d0affbf86f3d5ae6c105c403d832`)
  passed Debug and Release canonical runs, **122/122 suites, 1,354 cases,
  133,292 assertions** per profile, and the separate About height, prepared,
  native-extent, four resource-fault and locked-boundary probes. Each deliberate
  fault exited 86; owned process groups and Xvfb settled. The observed initial
  XCB extents were **420x89** (minimal) and **420x365** (full) in both profiles,
  reflecting native font differences from the earlier FreeBSD observations.

  The same captured source on native macOS Cocoa passed Debug focused height,
  prepared, native-height, four fault and held-boundary probes. Observed first
  extents were **420x84** and **420x348**. The full Debug run failed one
  assertion in `Tests.Cocoa_Execution`: native marked/selected UTF-16 range
  projection. A separately built **pre-AD-12** source baseline failed the same
  assertion, so this is not established as an AD-12 regression; the Cocoa
  issue itself remains unresolved. An earlier full run additionally failed two
  image fixtures because the isolated output's `build/tmp` was absent; setup
  repaired that test-environment condition without a product change. No macOS
  full-suite pass, Release native result or physical-display acceptance is claimed.

  The Windows cross-build's first isolated dependency attempt lacked the
  Windows-only Clair dependency sources; a subsequent prepared-root attempt
  overlapped build roots. With valid separately owned prepared dependencies,
  Debug source/test compilation reached the acceptance bundle packaging step
  but could not obtain `git rev-parse HEAD` from the deliberately Git-less
  frozen `source-windows` tree. This is a provenance/packaging gate, not a
  recorded Ada compiler failure. Separate Debug SDK/Theme and C ABI checks
  pass. No matching-snapshot Windows native execution or Release cross-build
  is established. The previously passing Windows 11 native results in
  [C API](c-api.md#current-checkpoint) apply to a different captured snapshot.

  A separate Windows cross-build warning exposed a missing private
  `Check_Radio_Layout` unit in the internal stand-alone-library interface
  closure. The authoritative FreeBSD tree now adds only that SAL support unit
  and its verifier classification (no public Ada SDK addition). Debug
  `verify-ada-sdk-interface`, `verify-c-api-abi` and `test-build` pass
  locally in both Debug and Release profiles. Each subsequent actual-source
  FreeBSD Xvfb `rake test` also passes **122/122 suites, 1,354 cases and
  133,294/133,294 assertions** per profile, with no failures, errors or
  diagnostics; both owned Xvfb servers were reaped. Evidence is
  `build/tmp/about-natural-height-20261020/sal-closure-{debug,release}-20261020{.log,-receipt.json,-cleanup.json}`.
  This **later metadata correction is not in the frozen Linux/macOS
  or Windows source snapshots**, and must not retroactively inherit their
  acceptance. Original task implementation and all other WIP remain preserved.

  Evidence: isolated host `evidence-native/receipt.json` on `<linux-host-alias>`,
  `evidence-native-focused-debug/receipt.json` and both
  `evidence-native-setup` / `evidence-native-baseline` receipts on
  `<macos-host-alias>`, with complete per-step logs; FreeBSD
  `build/tmp/about-natural-height-20261020/crosshost-*.json` and the
  original `FINAL-HANDOFF.md`.

  **Exact resume:** preserve frozen snapshots; first validate current source
  provenance and complete Windows Release cross-build/ABI and provenance-correct
  acceptance-bundle publication, then run the matching-source native Windows
  About/SDK gates. Independently investigate Cocoa's baseline-reproduced UTF-16
  failure without labeling it an About regression, and obtain macOS Release
  focused/native acceptance if authorized. Native physical input/presentation
  remains operator-owned. Do not fabricate Git provenance, mutate dependency
  checkouts, erase WIP, or commit/push an unverified combined unit.

- **2026-10-20 AD-12 one-shot natural initial height implemented; FreeBSD
  Debug/Release validation passed.** About retains width 420 and derives height from
  its real visible tree before one native Create. Optional rows/gaps, wrapping,
  typography and footer allocation are included; hidden License content stays
  separate. No maximum-height API, whole-body scrolling, mandatory caller bound
  or universal screen-fit guarantee is added. The earlier research-only and
  overflow-policy prerequisites below are historical, not the approved scope.
  Candidate Provider work is off LCBS; existing attachment/factory-binding and
  subsequent legacy layout are not globally migrated. See the precise
  [layout](../architecture/layout-model.md#one-shot-about-initial-measurement),
  [typography](../architecture/hidpi-model.md#about-construction-typography-before-an-observed-surface)
  and [ownership](../architecture/runtime-model.md#abouts-internal-pre-publication-composition)
  contracts. Both profiles passed all 13 canonical gates (133,294 unit
  assertions each), the 277-assertion About suite including all 64 optional
  presence masks, the 26,049-assertion prepared-layout suite, four isolated
  candidate cleanup faults and the held-lock transient-parent quarantine
  probe. Owned XCB/Xvfb probes observed initial extents matching the one-shot
  intent (minimal 420 by 96; full fixture 420 by 390), without a post-show
  sizing correction. This is not physical-display or cross-host acceptance.
  At this original FreeBSD-only checkpoint, cross-host transfer had not
  been attempted; its subsequent acceptance state is recorded above. Evidence is retained under
  `build/tmp/about-natural-height-20261020/` with frozen hashes and receipts.


- **2026-10-13 SA-04 About License Scroll_Area consumer: FreeBSD
  deterministic Debug and XCB/Xvfb visual validation passed; further
  platform input acceptance remains open.** The hidden License page now
  keeps the AD-14 passive heading, Frame and document insets while using
  `Scroll_Area` with horizontal `Never/Constrained`, vertical
  `Automatic/Scrollable` and a four-unit logical scrollbar gutter.
  Short text hides the bar and reclaims the strip; long text still scrolls.
  The existing fixed-size Window, Back/Close focus transition, Hide/reopen
  state and Session/Widget ownership contracts remain unchanged.
  A post-content-adoption missing-Image regression preserves its original
  exception and returns Widget GC to baseline. The owning acceptance
  checkpoint and exact test counts are in
  [SA-04](scroll-area.md#current-checkpoint); AD-14's old visible
  short-license bar was an earlier source-state limitation, not current
  behavior. No Nimf repository change was made.

- **2026-10-12 AD-14 License page presentation polish: FreeBSD automated
  validation complete; other native visual checks remain open.**
  [AD-14](#ad-14-license-page-presentation-polish) replaces the former
  bare license Scroll_Viewport/Scroll_Bar row with a passive Large/Bold
  heading, framed scroll content and a Theme-neutral inset document
  column. The existing scroll/Back/Close ownership and fixed About
  size remain unchanged. Debug/Release full Xvfb regression and a
  native XCB demo screenshot pass. The intentionally short demo license
  leaves unused framed space and an always-visible Scroll_Bar: automatic
  overflow-only scrollbar visibility is not claimed or changed. AD-12
  headless initial-height research, TS-09, and AD-11c remain independent.

- **2026-10-12 AD-13 About equal action widths: FreeBSD automated complete,
  other native desktop visual checks unrun.**
  [AD-13](#ad-13-uniform-about-action-button-widths) uses one measured
  width for License/Back and Close; forced small allocations remain
  symmetric/nonoverlapping while Close-only stays natural size.
  Deterministic RED and full Debug/Release GREEN evidence, remaining
  native gates and exact resume are recorded in AD-13. Generic Button
  sizing, AD-11c/AD-12/TS-09, DCTR/LCBS/EBRA and portfolio priority
  are unchanged.

- **Historical 2026-10-12 AD-12 research-only checkpoint, superseded by
  the 2026-10-20 implementation above.** A missing optional copyright currently
  removes its Label but not the fixed 420x200 (or 420x320 with logo) initial
  Window height. The agreed About-only requirement is one content-dependent
  initial height computed before native Window creation; later changes do not
  automatically resize. Research must resolve whether a complete logical
  Window/Widget measure can precede immutable DCTR Create_Window publication,
  preserving LCBS and EBRA authority, exact Session/Provider lifetime, the
  failure model, and large-scale operating bounds. Evaluate detached-root
  measurement against splitting the existing logical/native Window creation
  transaction, including XCB, Wayland, Windows and Cocoa. Details and exact
  next research step: [AD-12](#ad-12-one-shot-pre-native-about-content-height).
  AD-11c and existing native fixed-size acceptance gates remain independent.
  The separate
  [TS-09 gate](DCTR-LCBS-EBRA-technical-soundness.md#7-ts-09-display-execution-loss-isolation-and-headless-logical-progress)
  owns the stronger requirement that native Display executor termination
  must not revoke safe logical layout/Widget authority.
  Documentation-only validation: changed-file `git diff --check` passes and
  local AD-12 references resolve. No build/native tests ran for this research.

- **2026-10-12 About fixed-size policy: FreeBSD and macOS native automated
  validation complete; remaining platform/physical gates open.** About applies
  the existing `Window.set_resizable (False)` policy before publication.
  Unsupported capability raises `About_Dialog.Unsupported_Fixed_Size` and
  retires the unpublished Window; generic Dialog and ordinary Window remain
  resizable by default. The existing LCBS revision, DCTR immutable size-control
  snapshot/recovery, and EBRA backend authority remain unchanged. XCB and
  Wayland publish fixed native size bounds; Wayland CSD additionally hides
  the maximize control and blocks resize/maximize pointer actions. Windows
  adjusts native resize/maximize styles, and Cocoa adjusts the resizable style
  and standard Zoom button. No second state owner or command path was added.
  FreeBSD Xvfb Debug `rake test` passed **120/120 suites, 1,253 cases,
  94,048/94,048 assertions**; warning-as-error `rake test-build` passed
  after the native-test additions. On the GUI-logged-in macOS 27.0.1 Mac mini
  (the configured user account), the source was transferred without GitHub push. The initial
  warning-as-error Cocoa build exposed an unused Ada type-visibility clause,
  removed from Cocoa and the corresponding Windows source. The new Darwin
  `Tests.Cocoa_Execution` regression inspects the actual AppKit NSWindow
  resizable style and standard Zoom-button enabled state, verifies fixed About
  against an independently resizable ordinary Window, and tests ordinary
  resize control disable/re-enable; no Accessibility privilege is used.
  macOS Debug and Release `rake test` each passed **103/103 suites,
  1,120 cases, 93,042/93,042 assertions**, no failures or diagnostics,
  with normal exit. Native evidence:
  `build/tmp/about-macos-fixed-native-{debug,release}.log` on Mac mini.
  **Exact next validation:** Windows native compile/resize/zoom and recovery;
  compositor-backed Wayland CSD click/drag/titlebar and XCB WM maximize/resize;
  optionally macOS physical pointer/titlebar interactions. AppKit state
  acceptance is not evidence of physical pointer testing. Independent
  AD-11 browser-launch/host-loop platform gates remain open.

- **2026-10-11 AD-11c two-Session native launcher isolation and concurrent
  finalization accepted.** Two independently owned Runtime/Session/Reference
  Provider fixtures submit real HTTPS About handoffs through FreeBSD
  `/usr/local/bin/xdg-open` and the existing controlled fake `BROWSER`.
  Four actual handler processes block concurrently, two per Session.
  Each Session independently retains two running plus eight queued work
  items (20 total), even across 48 About Window destroy/recreate cycles
  and 192 rejected activations. Releasing/draining one Session restores
  its own admission and allows its Runtime to retire while the other
  Session stays blocked and accepting. A separate test closes admission
  on *both* Sessions during concurrent finalization, releases all four
  held handlers, and verifies that all 20 accepted native handoffs
  execute and settle exactly once. The six-scenario native probe now
  passes **150/150 assertions in each of three Debug and three Release
  repetitions**; no fake browser process remains. Both full FreeBSD
  Xvfb `rake test` runs pass **120/120 suites, 1,252 cases, 94,045/94,045
  assertions**, and Ada SDK, Theme-boundary and C ABI checks pass.
  Evidence: `build/tmp/ad11c-multisession/` and unique browser traces
  under `build/tmp/ad11c-native/`; the same isolated launcher-probe
  script is used. Production Guiyom, Clair, Nimf, APIs and architectural
  owners are unchanged. This demonstrates separate Runtime owners, not
  new acceptance of simultaneous teardown for Sessions sharing a Runtime.
  Remaining Windows/macOS launcher bounds and graphical input/Support
  acceptance are separate operator/native gates.

- **2026-10-11 AD-11c FreeBSD real launcher, timeout, rejection and
  large-volume lifecycle gate accepted.** A separate, explicitly invoked
  `--ad11c-launcher-probe` test mode exercises About's unchanged Website
  activation through actual `/usr/local/bin/xdg-open`, with an isolated
  test-only `BROWSER` and valid HTTPS URIs. The fixture traps unexpected
  destinations and never opens a real browser. Two blocked native handoffs
  leave click dispatch responsive, ten Session admissions remain bounded
  across twelve About Window replacements and sixty rejected clicks, and
  accepted work drains/re-admits after release. Two separately blocked
  native handoffs permit concurrent Session shutdown after the real
  five-second xdg-open timeout, without waiting for the intentionally
  longer-lived fake browser. Direct Desktop probes verify `ETIMEDOUT`
  and nonzero-handler `EIO` instead of inferring status from queued work.
  A separate 128-Window/1,024-rejected-activation stress uses the existing
  gated Session workers to prove admission and reclamation under heavy churn.
  Debug and Release native probes each pass **1/1 suite, four cases,
  140/140 assertions**, with zero failures and no residual fake browser.
  Both FreeBSD Xvfb `rake test` profiles pass **120/120 suites, 1,252
  cases, 94,045/94,045 assertions**; the Ada SDK, Theme-boundary and
  C ABI verifiers pass. Evidence and private per-run browser traces are under
  `build/tmp/ad11c-native/`. To reproduce, run `rake test-build`, then
  `tests/native/about_dialog/run-launcher-probe.sh` with the absolute path
  to the built `guiyom-unit-tests` executable. No production code, public
  API, worker pool, event loop or browser-lifetime owner changed. This closes only the controlled
  FreeBSD native launcher gate, not broader multi-Session shutdown races,
  Windows/macOS time bounds or physical browser/keyboard acceptance.

- **2026-10-11 AD-11c bounded admission and shutdown regression accepted.**
  Two new Tests.About_Dialog cases hold both existing Session workers with
  test-owned gates while activating the real About Website callback. Eight
  Website submissions fill the ten-item Session budget; additional repeated
  clicks, followed by About Window destroy/recreate and further activation,
  leave the count at ten. Releasing the gates settles all accepted work and
  restores admission. A separate case destroys About with eight URI copies
  queued and verifies that Session finalization closes admission before
  two gated callbacks resume and join.
  No production code, public API, new queue, or event loop changed. FreeBSD
  Xvfb Debug and Release rake test each pass **120/120 suites, 1,252 cases,
  94,045/94,045 assertions**, without failures/errors/diagnostics. Debug
  rake test-build and the Ada SDK, Theme boundary and C ABI checks pass.
  Evidence: build/tmp/ad11c/{debug,release}-root-test.log and
  build/tmp/ad11c/api-checks.log. These tests simulate occupied workers;
  they do **not** prove real slow/hung Desktop launcher timing, large-volume
  resource pressure, arbitrary simultaneous shutdown races or native
  cross-platform teardown.

- **2026-10-11 AD-11c installed Nimf About browser-launch smoke
  accepted (maintainer-run).** After the AD-11b Session-owned URI handoff
  correction, the maintainer reports that Nimf's actual installed About
  hyperlink now works normally. This is real graphical consumer evidence
  for the originally reported browser-launch symptom, not Sonbal-executed
  evidence or a full pointer/Enter/Space/Support interaction matrix.
  Slow/hung launchers, repeated clicks, teardown stress and other
  platforms remain open; no Nimf source change is needed for this smoke.

- **2026-10-11 AD-11p host-loop coupling corrected; AD-11b nonblocking
  default implemented.** About exposes only URI/display data and an explicit
  Session; it neither accepts a concrete Clair Request nor asks the caller
  for a website execution callback. It copies the URI into Guiyom's existing
  Session-owned bounded Work, which calls Clair's portable Desktop API away
  from input dispatch. No separate Event Loop, global launcher or browser
  lifetime is created. AD-11p's Ada/C public declaration inventory and an
  actual fake foreign-host pump regression are now in place. FreeBSD
  Xvfb Debug/Release root tests each pass 120/120 suites, 1,250 cases and
  94,037/94,037 assertions. Additional native/stress
  gates remain open. Full graphical physical-desktop acceptance is open.

- **2026-10-11 AD-11a original-status logging preserved.** A completed
  Desktop operation logs only the non-OK result, not the website URI and
  not a speculative browser-open success. With the nonblocking handoff it
  logs from Session-owned Work rather than blocking the pointer/keyboard
  callback. The installed Nimf About hyperlink was reported working after
  the independent daemon SIGCHLD child-ownership correction. The original
  installed Clair status was never captured. See
  [AD-11](#ad-11-website-handoff-and-result-lifetime) for remaining gates.

- **2026-10-11 AD-10 initial Close focus indication automated-complete;
  native acceptance pending.** A fresh About Window keeps Close as its
  initial logical focus but suppresses the keyboard ring by default. The
  optional create-time `show_initial_focus_indicator => True` lets a caller
  with known keyboard-origin input request initial indication. It does not
  infer foreign opener input from native Window activation, introduce a
  global modality owner, or alter ordinary Window focus defaults. Initial
  intent is committed by the existing public Window focus transition within
  LCBS, with DCTR/EBRA, lifetime and cleanup unchanged. Later Tab navigation
  reveals the indicator; Focus_Out/In restores each requested state. AD-09
  License/Back indication inheritance remains unchanged.
  Regression-first FreeBSD/Xvfb debug RED: 119/120 suites, 1,243 cases,
  93,984/93,985 assertions, precisely the missing default-hidden Close cue
  (one failure, no errors/diagnostics). Matching-source debug and release
  GREEN: each 120/120 suites, 1,247 cases, 94,013/94,013 assertions, zero
  errors/diagnostics/failures. Tests cover default hidden/retained focus,
  native focus deactivation and restoration, sole-target Tab reveal, and the
  keyboard-origin explicit-visible creation option. Evidence is under
  `build/tmp/about-initial-focus/` (`red.log`, `green-debug.log`,
  `green-release.log`). `test-build` passes in both profiles; demo-build,
  Ada SDK and Theme boundaries, C API ABI, C static/shared, Ada shared
  consumers, systray test and systray acceptance build all pass. No Nimf
  source or unrelated repository was changed. **Exact next native gate:**
  rebuild/restart Nimf Indicator against Guiyom AD-10 and confirm an
  initially hidden Close ring, a visible ring after Tab, keyboard-origin
  opt-in in a caller that supplies it, and unchanged License/Back pointer
  and keyboard behavior. Desktop/backend confirmation remains operator-owned
  and is not claimed from FreeBSD Xvfb reference tests.

- **2026-10-11 AD-09 automated-complete, alongside
  [FR-05](focus-indication.md#current-checkpoint).** About's atomic
  License/Back toggle now inherits the Window-owned focus indicator intent,
  preserving hidden pointer indication and visible accepted-key indication
  without altering initial Close focus, action geometry, modal ownership,
  Hide/Destroy dismissal or teardown. Regression-first RED proved the original
  pointer ring failure. Matching-source FreeBSD Xvfb debug/release each pass
  120 suites / 1,246 cases / 94,008 assertions (zero failures/errors/
  diagnostics), including pointer and keyboard activation, native focus
  restoration, cancellation, no-focus inheritance and destination rejection.
  All listed downstream build/API/consumer gates in FR-05 pass. No Nimf source
  was changed. **Exact native resume:** rebuild and restart Nimf Indicator
  using the updated Guiyom library, then validate License/Back with the
  pointer and keyboard on its actual graphical backend. This physical check
  is pending and is not implied by deterministic reference-provider tests.

- **2026-10-09 AD-08 implementation and automated validation complete.**
  [Window Dismissal and Modal Visibility](window-dismissal.md) owns the shared
  Hide/Destroy close-request path and visible active-modal gate. About selects
  the common creation-time dismissal_policy, default Destroy_On_Close. Hide
  preserves License page, scroll and logical focus for explicit reopen.
  Matching-source debug/release each pass 120 suites / 1,238 cases / 90,287
  assertions plus all eleven downstream tasks with unchanged Clair/Cim sources.
  New physical/native acceptance remains pending; AD-07's earlier parent-associated
  FreeBSD demo report does not accept this reusable-window policy. AD-08 was
  committed locally as `2d8c9a2`; no push was performed.

- **2026-10-09 02:49:52 UTC — limited FreeBSD physical acceptance recorded.**
  The maintainer reported: “The existing Help → About dialog opens and closes in the FreeBSD demo.”
  This confirms opening and closing the existing parent-associated demo About
  through Help → About on FreeBSD. It does not establish parentless behavior,
  every modality/lifecycle scenario, or Windows/Cocoa/compositor-backed Wayland
  acceptance. The remaining native/physical checks below stay open.

- **2026-10-09 AD-07 implementation and automated validation complete; native acceptance pending.**
  The maintainer approved one About_Dialog.create entry point with required
  Session context and application name, optional transient_for defaulting to
  Window.NULL_HANDLE, independent modal defaulting to True, and existing metadata.
  Modality is the existing Session-scoped input gate, not process-wide modal
  execution. A transient relationship is not Widget ownership or modality.
  Generic Window transient_for is creation-only and immutable, as explicitly
  accepted by the maintainer. Its target must already exist in the same Session;
  stale or foreign targets fail rather than silently becoming an absent target.
  A new Window can target only an existing Window, avoiding self/cycles without
  a new graph manager. Target retirement must detach native ownership safely
  while preserving independently owned Guiyom Window lifetimes.
  Implemented XCB/Wayland/Windows/Cocoa relationship mapping, including
  hide/show restoration and recovery creation-before-show for required hidden
  targets. Reuse the existing native capability owner for truthful admission;
  compositor-less backends must not silently drop a requested relationship.
  Preserve the existing hidden-policy rule for independent modal changes.
  Do not add is_live, a standalone alias, a Window observer/notification/drain,
  a modal run loop, or host Session/Runtime policy.
  About shares content, close and first-cause-preserving construction rollback.
  Guiyom callers are migrated. FreeBSD debug/release each pass 120 suites,
  1,232 cases and 90,208 assertions plus all eleven downstream gates; focused
  validation passes 5 suites/104 cases/665 assertions, and the 12-launcher matrix
  passes. Source and Clair/Cim dependency manifests remain unchanged across
  both profiles. Independent source review is clear.
  Windows/Cocoa native build/runtime and compositor-backed Wayland acceptance
  were not run. DRM rejects nonnull relationships, so the demo's parent-associated
  About is affected; callers can deliberately choose parentless Session modality.
  AD-07 was committed locally as `5e2c345`; that work performed no push.

- **2026-09-29 FreeBSD logo assertion regression repaired; native recheck pending.**
  The Reference Display fixture still uses real host font metrics. Its fixed
  420x320 allocation could compress Logo_Row below 96 while the test required
  exactly 96. Raising Theme typography to 32 reproduced the same assertion on
  Linux with a 57x57 logo. The documented bounded-logo behavior was correct;
  the unconditional fixed-allocation expectation was not.
  Resource rollback now has its own case. Layout coverage checks ordinary/enlarged
  typography at initial and measured preferred allocations, plus exact ample,
  compressed, odd, one-unit, and zero-size row allocations. The production About
  layout remains unchanged; AD-05's overbroad fixed-size guarantee is corrected
  below, as is the stale parent-origin placement description.
  Linux Xvfb debug/release full runs pass **113/113 suites, 942 cases,
  5,314/5,314 assertions**; debug demo and SDK/Theme boundary checks pass.
  Exact next action: maintainer-run FreeBSD `rake test`, recording About and
  Thread_Stress results. FreeBSD and macOS were not executed in this work unit.
  This repair does not reopen deferred visual polish.

- 2026-09-28 macOS regression: the License overflow assertion exposed an empty
  Skia default font manager on Darwin. The C++ binding now selects CoreText; About
  composition and its existing regression remain unchanged. Native validation is
  recorded in the portfolio's macOS checkpoint; this does not reopen deferred
  About visual polish.

- Status: DLG-01 generic modal Dialog construction is implemented and
  deterministically validated on 2026-09-07. AD-01 About composition remains
  accepted at its existing native checkpoint and now consumes DLG-01 instead of
  duplicating modal Window construction.
- `Guiyom.Widget.Dialog.create` returns the ordinary non-owning
  `Guiyom.Widget.Window.Handle`. It validates a non-empty title and positive,
  native-representable initial client size before allocation, creates the child
  Window in the parent's Session with native-system placement, and
  establishes the existing modal relationship with rollback on failure.
- Dialog deliberately returns hidden and empty. The concrete dialog owns content,
  initial focus, dismissal policy, and the final `set_visible (True)` call. DLG-01
  adds no Dialog object, manager, registry, result state, action model, or duplicate
  Window facade. A later modeless/result/action abstraction requires concrete demand.
- Historical DLG-01: `Guiyom.Widget.About_Dialog` delegated Window creation, parent/session validation,
  modal registration, initial-size conversion, and modal-conflict rollback to
  `Guiyom.Widget.Dialog`. About retains its body composition, bottom/right natural-size
  Close action, predictable initial focus, native-close policy, and visible-on-return
  behavior. AD-03 adds the optional `website_text`/`website_uri` pair and AD-04 adds
  one optional plain `description` row; neither introduces a new owner or layout type.
- At the DLG-01 checkpoint the public Ada SDK allowlist was exactly 68 specs including
  `Widget.Dialog`;
  no C Dialog API is introduced. Debug/release warning-as-error test builds, demo
  build, Ada SDK/Theme verification, C static/shared smoke and ABI verification,
  external Ada shared-consumer smoke, and systray tests pass. The restricted runner
  is 91 suites / 519 cases / 2,662 passing assertions plus only the known 21 XCB
  authorization errors. Xvfb is 90/91 suites / 631 cases / 3,343 of 3,344
  assertions, with only the pre-existing `Tests.Thread_Stress` native-size
  prerequisite failure. `Tests.About_Dialog`, including the two DLG-01 scenarios,
  passes in both environments.
- No new native visual gate was opened by DLG-01 because it added no rendering or
  interaction presentation and About's accepted presentation was unchanged.
- The 2026-09-20 Nimf About screenshot is concrete consumer evidence for a richer
  About composition. Its Label prerequisite, [Label Presentation](label.md) LB-01,
  is complete.
- AD-02 now consumes that existing Label surface without changing the public About
  API: the application name is size 20, Bold, Center, while version and copyright
  keep Theme typography and use Center alignment. No new owner, layout type,
  callback, registry, or retained state was added.
- AD-02 production and About-test units compile warning-as-error in both debug and
  release; Ada SDK, Theme-boundary, and diff checks pass. Its formerly pending focused
  execution recheck is now covered by the AD-03 focused About suite below.
- AD-03 website composition is implemented and deterministically validated on
  2026-09-21. A complete optional pair adds one centered generic Hyperlink row; a
  half-present pair is rejected before About allocation. About owns the copied URI and
  Desktop handoff while generic Hyperlink remains URI-agnostic.
- The focused Linux About runner passes **1/1 suite, 9 cases, 44/44 assertions**,
  including AD-02 presentation, website admission/composition, minimum interactive
  target, invalid-scheme Desktop handoff, focus/close behavior, and repeated website
  lifetime teardown. Changed production/test units compile warning-as-error in debug
  and release; Ada SDK, Theme-boundary, and diff checks pass.
- Canonical `rake test-build` still stops at the protected
  `third-party/skia/out/.../args.gn` write boundary. The historical direct-build
  historical `Text_Field`/`Text_Editor` Clair String compatibility gaps are now
  closed by one shared implementation-only validated UTF-8 storage adapter; a direct
  full debug test graph links successfully. AD-03 focused validation remains complete.
  On 2026-09-22 the maintainer completed an authorized native review of the demo About
  Window and reported normal functionality; visible layout/presentation refinements were
  noticed and explicitly deferred for later polish.
- The existing long-lived `guiyom-demo` consumer now passes `website_text =>
  "Nimfsoft"` and `website_uri => "https://nimfsoft.com"` from both About entry
  points. Direct debug full-demo link passes and release warning-as-error compilation
  passes for both changed demo units. The stale Clair Systray callback adapter blocker
  was repaired separately before this integration.
- the restricted Sonbal account has no `DISPLAY`, `WAYLAND_DISPLAY`, or desktop authorization, so
  native evidence remains operator-owned rather than being fabricated or obtained by
  weakening a display/backend boundary.
- On 2026-09-22, after returning to an authorized desktop, the maintainer completed the
  demo About native review and reported that functionality works normally. The review
  also exposed layout/presentation areas worth improving; those are intentionally
  deferred and do not reopen the completed functional About work.
- AD-04 short description is implemented and deterministically validated: one optional
  plain String composes one centered ordinary Label after version and before website;
  empty input omits the row. No new style source, owner, callback, registry, or
  retained state is added.
- AD-05 application logo is implemented and deterministically validated. One optional
  `logo_path` composes the existing generic Image inside a private 96 by 96 logical
  About row before the application name. Source pixel/SVG extent does not control
  dialog layout; Image retains path admission, decode/parse, Provider/resource
  lifetime, and typed failure ownership. AD-12 now derives initial height at
  width 420 from the actual composition, including the logo and Hyperlink
  minimum target.
- AD-06 License action/content is implemented and deterministically validated. One
  optional `license_text` adds a hidden read-only Label/Scroll_Viewport/Scroll_Bar
  composition plus a stable lower-left License/Back action pair. It reuses the same
  modal Window; no nested dialog, document subsystem, manager, registry, or global
  state is introduced.
- License/Back switching commits normal-body visibility, license-body visibility,
  action visibility, focus redirection, and the mode bit atomically under the existing
  exact Widget LCBS boundary. The two actions are prebuilt and share one measured
  rectangle, so a toggle performs no text replacement or allocation and does not
  shift the Close action. One layout invalidation is scheduled after LCBS release.
- Focused `Tests.About_Dialog` now passes **1/1 suite, 11 cases, 57/57 assertions**.
  The License case proves same-Window switching, stable left-action geometry,
  atomic focus transfer, passive read-only Label composition, actual vertical
  overflow, and restoration through Back. The repeated native-close case also carries
  a License subtree for 16 teardown cycles so Scroll_Bar lease retirement precedes
  Scroll_Viewport context destruction repeatedly.
- AD-06 production/test units compile warning-as-error in debug and release; direct
  debug full-demo linking passes; release changed-demo-unit compilation passes; and
  Ada SDK/Theme/diff gates pass.
- The maintainer explicitly deferred large-License performance/cap policy review.
  AD-06 therefore adds no arbitrary About-only byte ceiling: the caller supplies an
  already-owned String, Label owns the presentation copy, and normal allocation/
  construction rollback remains the failure model. Revisit only with measured demand.
- Exact About resume: the concrete minimum About composition and its operator native
  functional review are complete. Layout/presentation polish observed during the
  2026-09-22 review is explicitly deferred until the maintainer chooses to reopen that
  visual-only work. Do not invent additional About metadata or content machinery without
  new concrete consumer evidence.

## Design Contract

`Guiyom.Widget.Dialog` is a small semantic constructor over the existing Window
control/lifetime path, not a new Widget hierarchy or native window abstraction.
Its only current job is to create a modal child Window safely enough that concrete
dialogs do not duplicate parent/session validation and modal rollback.

Generic public surface:

```ada
function create
  (parent       : in out Guiyom.Widget.Window.Handle;
   title        : String;
   initial_size : Guiyom.Size)
return Guiyom.Widget.Window.Handle;
```

The title must be non-empty. Both initial extents must be positive and fit the
existing `Window.create` native Integer boundary. Validation happens before Window
allocation. `create` validates the parent through its existing generational Window
facade, uses the parent's Session, creates a hidden child with the requested client
size with an immutable transient target, and registers Session modality. It does not read parent Widget
Geometry or infer native/global placement; initial top-level placement remains the
backend/window-system policy. If any post-allocation step fails, the new Window is
destroyed before the exception escapes; rollback failure is explicit.

The returned Window is intentionally hidden and has no children. The caller composes
content with ordinary `Window.add_child`, chooses focus with
`Window.request_widget_focus`, installs whatever `Window_Close` policy its purpose
requires, and finally calls `Window.set_visible (True)`. Generic Dialog must not
automatically destroy on native close because a concrete dialog may need to reject,
confirm, save, or otherwise handle dismissal. Likewise DLG-01 does not define
standard buttons, result values, default/cancel semantics, fixed-size policy, or a
modeless mode without a real consumer requiring them.

AD-07 gives `Guiyom.Widget.About_Dialog` one explicit-context constructor.
Generic Dialog keeps the narrower parent-required surface above:

```ada
function create
  (context          : Guiyom.Session.Context_Access;
   application_name : String;
   transient_for    : Guiyom.Widget.Window.Handle := Guiyom.Widget.Window.NULL_HANDLE;
   modal            : Boolean := True;
   logo_path        : String := "";
   version          : String := "";
   description      : String := "";
   copyright_notice : String := "";
   license_text     : String := "";
   website_text     : String := "";
   website_uri      : String := "")
return Guiyom.Widget.Window.Handle;
```

`application_name` is required. Empty `logo_path`, `version`, `description`,
`copyright_notice`, and `license_text` values omit their optional content. A non-empty
logo path composes one passive generic Image in a fixed 96 by 96 logical presentation
row before the application name; About does not duplicate Image asset validation or
loading policy. A non-empty description is one ordinary centered Label placed after
version and before website. A non-empty `license_text` adds one lower-left License
action and a hidden read-only scroll composition inside the same About Window; it does
not create another Dialog or Text_Document. `website_text` and `website_uri` are one
pair: both empty omits the website row, exactly one present is rejected before dialog
allocation, and both present compose one Hyperlink row. The returned `Window.Handle` is
the only public About handle; no parallel About object, global registry, singleton,
callback manager, or hidden current-dialog state is added.

About establishes the complete usable dialog by building one Column root with a
growing normal-content Column, an optional hidden License scroll body, and one bounded
bottom action row. Without License content the row retains the original natural-size
right-aligned Close Button. With License content it also owns prebuilt License and Back
Buttons at one stable left rectangle while Close remains right-aligned. It admits a
hidden Window in the required Session, adopts a hidden root under an existing Window
dispatch lease, and completes all content before publishing it. It then commits the
requested Session modality, installs the About-specific native-close policy, requests
Close as initial focus, and makes the Window visible. Close Button activation and native Window-close both retire the same owning
Window.

WCR-02 supersedes the original DLG-01 placement shortcut: Dialog creation no longer
seeds a child from the parent's Widget origin. It supplies only the bounded initial
client size and modal relationship, while the native backend/window system owns
creation placement. Centering still does not justify a placement engine, screen
manager, transient-window abstraction, or backend-specific positioning API; add
positioning policy only through the generic Window capability/request contract.

About requires the common `Window.set_resizable (False)` policy before visible
publication. Fixed-size failure is not optional: an unsupported native capability
raises `About_Dialog.Unsupported_Fixed_Size`, and construction rolls back the
unpublished Window. This is an About-level choice over Window/Display's existing
size-control contract, not a Dialog default or independent titlebar system.
Native window managers/compositors may retain final authority over window
state; platform-specific validation of actual maximize constraints is required.

The About implementation still intentionally has no authors list, rich-text license
parser/editor, tabs, update checker, localization framework, scrolling credits, custom
decorations, or application-specific extension slots. It supports exactly one optional
bounded logo Image, one optional plain description Label, one optional whole-row
website Hyperlink, and one optional plain read-only License presentation. License
content is deliberately ordinary String/Label presentation rather than a general About
metadata or document framework.

## Focus And Lifetime Rule

`docs/UI-DESIGN-GUIDE.md` requires predictable initial focus, a safe dismissal
path, and appropriate focus return after dialog close.

Neither Dialog nor About retains a raw pointer to a caller-local `Window.Handle` or
introduces mutable global/thread-local focus state. Generic Dialog owns no focus or
dismissal target. The About Close Button resolves its owning Window through the
existing Widget/Window relationship and retires that Window through the normal
lifecycle path.

Current Window focus behavior is sufficient: native `Focus_Out` deactivates the
focused child without clearing the Window-local focus target, and a later
`Focus_In` restores that target. Deterministic AD-01 coverage verifies this path.
No About-specific focus stack or modal manager is required.

## DLG-01. Minimal Modal Dialog Constructor

Goals:

- add `Guiyom.Widget.Dialog` as a public Ada constructor over the existing Window
  facade, not a new object hierarchy;
- require an existing parent Window, non-empty title, and checked positive initial
  client size;
- establish the existing modal relationship with strong post-allocation rollback;
- return hidden/empty so the concrete dialog owns composition, focus, close policy,
  and publication; and
- migrate About to the shared constructor without changing About's public behavior.

Implemented 2026-09-07 (historical DLG-01 checkpoint; placement details below were
superseded by WCR-02 on 2026-09-17):

- The original `Dialog.create` validated title and `Guiyom.Size` before allocation,
  checked the Integer native boundary explicitly, validated the parent through
  `get_geometry`, used the parent's Session, and created the child at the parent's
  current origin. WCR-02 later removed that Geometry/placement coupling while
  preserving validation, Session ownership, modal relation, and rollback semantics.
- The new Window is registered modal through the existing Session/Window authority.
  A modal conflict or later failure destroys the newly created Window; an uncertain
  rollback fails explicitly rather than leaking silent ownership ambiguity.
- Dialog installs no generic close handler. Concrete dialogs therefore retain
  authority to destroy, cancel, confirm, save, or otherwise handle `Window_Close`.
- `About_Dialog` now uses `Dialog.create`; duplicate parent/session extraction,
  position conversion, direct Window creation, and direct modal registration were
  removed from About. Its own native-close and Close-button policy remains intact.

Validation 2026-09-07:

- `Tests.About_Dialog` directly proves hidden/empty/modal generic construction,
  recovery-snapshot initial size/origin, explicit caller publication, invalid-title/
  zero-size/native-range rejection before allocation, and all existing About
  composition/focus/close/lifetime/modal-conflict behavior;
- warning-as-error debug and release `rake test-build` PASS;
- `rake demo-build`, `rake verify-ada-sdk-interface`,
  `rake verify-theme-boundaries`, static/shared C smoke,
  `rake verify-c-api-abi`, `rake ada-shared-smoke`, and `rake systray-test` PASS;
- restricted full run: 91 suites, 519 cases, 2,662/2,662 assertions PASS plus only
  the known 21 XCB authorization errors; and
- Xvfb full run: 90/91 suites, 631 cases, 3,343/3,344 assertions, with only the
  pre-existing `Tests.Thread_Stress` native-size prerequisite failure.

DLG-01 is complete at this semantic checkpoint. Add modeless mode, standard action
sets, result values, default/cancel behavior, or additional presentation only when a
concrete consumer demonstrates the requirement.

## AD-01. Minimal Reusable About Dialog

Goals:

- add `Guiyom.Widget.About_Dialog` with the single `create` entry point above;
- compose Dialog, Column, Label, and Button primitives without a parallel owner;
- keep allocation/lifetime ownership explicit and bounded;
- make Close Button and native Window-close follow the same destruction
  semantics;
- preserve modal parent/session ownership and failure propagation; and
- connect the existing demo `About Guiyom...` menu item to the reusable helper.

Implemented 2026-09-04:

- `Guiyom.Widget.About_Dialog.create` composes one Dialog-owned Session Window,
  Column, required application Label, optional version/copyright Labels, and Close
  Button. Empty application name is rejected before allocation. DLG-01 later moved
  the common Window/modal construction into `Guiyom.Widget.Dialog` without changing
  this About surface.
- Close resolves its owning Window from the Button and retires it through the
  ordinary Window lifecycle. Native `Window_Close` uses the same retirement
  result. No caller-local Handle pointer or mutable global/thread-local state is
  retained.
- detached composition plus existing `Widget.add_child` rollback gives bounded
  construction. A later modal-conflict failure destroys the second Window; if
  rollback itself fails, construction reports an explicit `Program_Error` rather
  than silently hiding uncertain ownership state.
- the demo's existing `Help -> About Guiyom...` item now creates the reusable
  dialog. No fabricated Guiyom version string was added because the repository
  does not currently expose one canonical version value.
- `Button.set_click_handler` snapshots the borrowed callback/data under the
  Widget boundary and invokes it after releasing the lock. Existing Button_Base
  semantics therefore keep mouse cancellation and Enter/Space behavior intact.

Validation 2026-09-04:

- warning-as-error `rake test-build` PASS;
- `rake demo-build` PASS;
- `test-skia` smoke PASS;
- at the AD-01 checkpoint `Tests.About_Dialog` passed six scenarios:
  minimal/optional rows,
  bounded bottom/right action layout, Close initial focus plus parent focus return,
  16-cycle native close/lifetime, modal-conflict rollback, and empty-name rejection;
- `Tests.Theme_Button_Relief` adds semantic click coverage showing one normal
  mouse activation, no click after Mouse_Leave cancellation, and one activation
  each for Enter and Space;
- full Linux run: 74 suites, 52 passed, 22 environment-only XCB authorization
  errors; 383 cases; 1,786/1,786 assertions PASS; 0 assertion failures and 0
  diagnostics failures. The 22 suite errors remain
  `XCB_CONN_CLOSED_PARSE_ERR` from the Sonbal desktop-authorization boundary.

Repository completion condition:

AD-01 implementation, deterministic validation, and its native presentation/input
acceptance remain complete. The 2026-09-20 Nimf consumer evidence now justifies a
separate follow-up after the completed Label prerequisite; it does not retroactively
change AD-01 behavior. Activate only the smallest About slice demonstrated by Nimf and
do not broaden the API beyond that demand.

## AD-02. Nimf Label Presentation Adoption

Status: implementation complete; focused execution recheck pending the unrelated Clair
dependency transition described above.

This slice deliberately adds no public API. About_Dialog.create applies the already
public LB-01 Label controls while constructing its existing rows:

- application name: logical size 20, Bold weight, Center alignment;
- version and copyright: no local size/weight override, Center alignment.

The existing Theme -> Label override -> text scale -> Text Layout order remains
authoritative. The change adds no eager layout creation and no new About ownership.

Tests.About_Dialog now inspects the actual composed Label children and proves the
prominent application-name state and Theme-inheriting centered informational rows.
Both changed Ada units compile with warnings as errors in debug and release.
rake verify-ada-sdk-interface, rake verify-theme-boundaries, and git diff --check pass.
The formerly pending focused execution recheck is now closed by the AD-03 About suite,
which executes these AD-02 scenarios together with the website composition cases.

## AD-03. Website Hyperlink Composition

Status: **implementation, deterministic validation, and operator native functional
review complete; layout/presentation polish deferred** as of 2026-09-22.

The Nimf screenshot demonstrates one complete website label (`Nimfsoft`) that is a
semantic interactive link. About consumes the generic `Guiyom.Widget.Hyperlink`; it
does not make ordinary Label clickable.

The implemented public pair is:

```ada
website_text : String := "";
website_uri  : String := ""
```

Admission is exact and occurs before About allocation:

```text
both empty
  -> no website row

exactly one present
  -> Constraint_Error before dialog allocation

both present
  -> one centered Hyperlink row
  -> activation uses Clair.Desktop.open_web_uri
```

URI syntax/UTF-8/size/platform validation remains exclusively owned by
`Clair.Desktop`. About does not duplicate the HTTP/HTTPS parser, launcher policy,
retry policy, or platform backend.

Generic Hyperlink remains URI-agnostic. About owns one private
`Website_Hyperlink` derived from Hyperlink solely so URI lifetime is tied to the
interactive object itself rather than to borrowed callback data or a parent object.
The URI is an immutable-after-construction `Unbounded_String` component, so it remains
valid until physical Widget reclamation and needs no separate resource-finalization
hook.

The implementation-only `Guiyom.Widget.Hyperlink.Internal.initialize` seam is outside
the Ada SDK allowlist. It forwards to the same parent-private
`initialize_composition` routine used by ordinary `Hyperlink.create`; AD-03 therefore
does not duplicate the passive-Label/focus construction invariant.

On activation, inherited Button_Base/Hyperlink dispatch has already released the
original Widget LCBS boundary. The About override takes one additional `retain_live`
physical-lifetime pin, observes Enabled through the ordinary bounded Widget operation,
then converts the immutable owned URI and calls `Clair.Desktop.open_web_uri` with no
Widget LCBS held. The pin prevents physical reclamation until the external handoff
returns even if logical teardown begins concurrently. A non-OK Desktop result leaves
About open and is not retried or retained; this is the minimum failure policy because
an external handoff may already have produced a side effect. No status manager,
browser owner, background task, retry queue, or URI registry is introduced.

Construction remains transactional: detached Hyperlink content is cleaned on
initialization failure and the derived object is destroyed on later construction
failure. There is no mutable global state, DCTR command, or renderer-visible URI.

Validation on Linux:

- focused `Tests.About_Dialog`: **1/1 suite, 9 cases, 44/44 assertions PASS**;
- combined post-refactor `Tests.About_Dialog` + `Tests.Hyperlink`:
  **2/2 suites, 13 cases, 64/64 assertions PASS**;
- coverage includes half-pair rejection before Window allocation, full
  application/version/website/copyright composition, generic Hyperlink identity,
  passive Label ownership, 24-unit minimum interactive target, invalid-scheme Desktop
  rejection before any launcher side effect, Close focus semantics, and 16 repeated
  website-bearing native-close lifetimes;
- changed production and test units compile warning-as-error in debug and release;
- `rake verify-ada-sdk-interface`, `rake verify-theme-boundaries`, and
  `git diff --check` pass;
- canonical `rake test-build` remains blocked only at the protected
  `third-party/skia/out/.../args.gn` write boundary; and
- the historical direct full debug `Text_Field`/Clair String blocker is closed by the
  2026-09-21 Text_Field compatibility repair.

The ordinary `guiyom-demo` supplies the native About consumer path; no standalone
acceptance fixture or screenshot automation was added. On 2026-09-22 the maintainer
completed an authorized native review of the current About Window and reported normal
functionality. Layout/presentation refinements remain visibly desirable and are
explicitly deferred. This record does not claim a separate exhaustive Light/Dark/scale
matrix beyond the operator evidence actually reported.

## AD-04. Short Description Composition

Status: **implementation and deterministic validation complete** as of 2026-09-21.

The concrete consumer requires one short informational sentence below version. This
does not justify rich text, wrapping policy, a metadata model, or a new About-specific
Widget. The public constructor therefore adds only:

```ada
description : String := ""
```

An empty description omits the row. A non-empty value is composed by the same bounded
`add_label` helper as version and copyright, with ordinary Theme typography and
`Label.Center` horizontal alignment. Row order is fixed as application name, version,
description, website, copyright. Description owns no callback, URI, resource, global
state, or DCTR/EBRA command beyond the ordinary Label/Text Layout path.

This slice changes no DCTR/LCBS/EBRA authority. Widget/Label retain the existing LCBS logical
state contract and Text Layout/Renderer retain the existing immutable presentation
handoff. Construction failure uses the same detached-child cleanup path as the other
Label rows.

Validation on Linux:

- focused `Tests.About_Dialog`: **1/1 suite, 9 cases, 45/45 assertions PASS**;
- empty optional values still leave only application and Close rows;
- version + description + copyright add exactly three ordinary Label rows in order;
- description retains Theme size/weight and Center alignment;
- changed production and About-test units compile warning-as-error in debug and
  release; and
- `rake verify-ada-sdk-interface`, `rake verify-theme-boundaries`, and
  `git diff --check` pass.

AD-04 opened no separate native gate. The 2026-09-22 operator native About review
covered the composed Window at the functional level and reported normal behavior while
deferring visible layout/presentation polish. Independent implementation had already
continued with the minimum application-logo slice.

## AD-05. Application Logo Composition

Status: **implementation and deterministic validation complete; operator native
functional review complete with layout/presentation polish deferred** as of 2026-09-22.

The concrete consumer requires one large centered application logo above the
application name. Existing `Guiyom.Widget.Image` already owns PNG/SVG path admission,
bounded external asset loading, Provider/resource lifetime, Aspect_Fit drawing, EBRA
resource handoff, and `Image_Load_Error` failure semantics. About therefore adds no
second image loader or asset abstraction.

The public constructor adds only:

```ada
logo_path : String := ""
```

Empty input omits the logo. Non-empty input creates one ordinary Image with
`Aspect_Fit` inside a private About row whose minimum/preferred extent is exactly
96 by 96 logical units. The row may be allocated wider by Column layout; it centers
a square Image no larger than 96 on either axis. Thus source raster dimensions or SVG
container extent never become About layout policy.

AD-12 supersedes the historical logo-bearing 420 by 320 and logo-free
420 by 200 allocations with natural content height at logical width 420.
This is not a universal screen-fit guarantee. At the measured preferred size the full composition preserves
the 96-unit logo and the website Hyperlink's 24-unit minimum target. When the actual
allocation is smaller, the common [Box deficit policy](../architecture/layout-model.md)
applies and the logo remains a centered square bounded by its row and 96 units.

The Image child is passive and non-focusable. About stores no path copy beyond the
Image's existing owned representation and introduces no Provider pointer, native image,
SVG DOM, cache, registry, loader task, retry owner, or DCTR command. Image staging,
publication, cleanup, and typed external failure remain exactly the shared Image
contract. A missing logo propagates `Widget.Image.Image_Load_Error` and About rollback
retires the partially created dialog so the parent remains the sole Window.

Validation on Linux:

- focused `Tests.About_Dialog`: **1/1 suite, 10 cases, 52/52 assertions PASS**;
- real `demo/sample.svg` loads through the existing SVG-capable Image resource path;
- the logo Image remains passive/non-focusable and reaches 96 by 96 logical units
  when its allocation permits;
- missing asset failure rolls back Window ownership without adding an About-specific
  fallback or retry;
- the original Linux font fixture at 420 by 320 preserved the Hyperlink 24-unit
  minimum; the current cross-font test uses the measured preferred allocation;
- changed production/test units compile warning-as-error in debug and release;
- direct debug full-demo linking passes and release changed-demo-unit compilation
  passes after both existing About entry points adopt description/logo; and
- `rake verify-ada-sdk-interface`, `rake verify-theme-boundaries`, and
  `git diff --check` pass.

The demo uses its already staged `demo/sample.svg` asset and
`"Widget toolkit feature gallery"` description so AD-03, AD-04, and AD-05 can be
reviewed together. The maintainer completed that native About review on 2026-09-22 and
reported normal functionality; layout/presentation polish remains deferred. Sonbal
itself still claims no native desktop evidence.

## AD-06. License Action And Read-Only Content

Status: **implementation and deterministic validation complete; operator native
functional review complete with layout/presentation polish deferred** as of 2026-09-22.

The concrete consumer requires a License action at the lower-left and bounded read-only
license content. Existing public primitives already cover every required owner:
Button for activation, Label for plain text, Scroll_Viewport for the viewport,
Scroll_Bar for visible vertical navigation, and Layout.Row for the bounded horizontal
composition. AD-06 therefore adds no License Widget, document object, second Dialog,
manager, registry, parser, selection model, worker task, or renderer command.

The public constructor adds only:

```ada
license_text : String := ""
```

Empty input preserves the pre-AD-06 composition exactly. AD-06 initially introduced
a hidden Row with a horizontally constrained / vertically scrollable Scroll_Viewport,
one vertical Scroll_Bar and a passive leading-aligned read-only Label. Subsequent
[AD-14](#ad-14-license-page-presentation-polish) visual polish keeps the same
Scroll_Viewport/Scroll_Bar/Label roles and reverse-release ordering while wrapping the
view in a titled, framed, inset License page. The Label remains neither focusable
nor hit-testable; no new native text/document owner was added.

The action row extends its existing private implementation rather than adding a public
layout abstraction. It owns prebuilt `License` and `Back` Buttons at one shared left
rectangle and the existing `Close` Button at the right edge. It measures both left
actions and reserves the larger geometry even while one is hidden. Switching mode
therefore changes no action-row geometry and performs no Button text replacement.

License activation already occurs outside Button_Base LCBS. The private About root then
uses `try_acquire` to admit one exact existing Widget LCBS transaction. Inside that
transaction it uses `set_visible_locked` to flip normal body, License body, License
Button, and Back Button visibility, calls `request_widget_focus_locked` to move focus
to the newly visible left action, and flips one Boolean mode bit. It releases LCBS and
schedules at most one layout invalidation when presentation changed. No child API
re-enters the boundary, no external work runs under LCBS, and there is no transition-time
allocation.

DCTR remains unchanged: License mode is ordinary retained Widget logical state and does
not create a Session/native command. EBRA remains unchanged: Label, Scroll_Viewport,
Scroll_Bar, Button, and layout children publish through their existing resolved visual
and immutable paragraph/resource paths.

The maintainer explicitly deferred large-License performance and byte-cap policy for a
later measured review. AD-06 does not invent an About-specific arbitrary text limit.
The caller already owns the incoming String; Label takes its normal presentation copy.
Allocation/resource failure propagates through the existing exception and transactional
About-construction rollback model. No silent truncation is introduced.

Validation on Linux:

- focused `Tests.About_Dialog`: **1/1 suite, 11 cases, 57/57 assertions PASS**;
- the License case proves hidden initial composition, generic Row/Scroll_Viewport/
  Scroll_Bar/Label reuse, passive text, identical License/Back geometry, right-aligned
  Close, same-Window activation, atomic focus handoff, real vertical overflow, and Back
  restoration;
- the existing repeated native-close scenario now includes License content for all 16
  cycles and returns the Session Widget-GC count to baseline;
- changed production and About-test units compile warning-as-error in debug and release;
- the existing demo About entry points pass a short demonstration `license_text`;
  direct debug full-demo linking passes and release changed-demo-unit compilation
  passes;
- `rake verify-ada-sdk-interface`, `rake verify-theme-boundaries`, and
  `git diff --check` pass.

AD-06 opens no independent native gate. The maintainer's 2026-09-22 authorized
desktop review observed the current composed About Window and reported normal
functionality. Layout/presentation refinements noticed during that review are deferred.
With AD-06, every generic feature demonstrated by the concrete Nimf About screenshot is
implemented. Further About implementation requires either an explicit decision to
resume visual polish or new concrete consumer evidence rather than speculative metadata
expansion.

## Nimf Consumer Follow-Up

The concrete Nimf About requirements are now separated by owner:

1. application-name typography/alignment: LB-01 + AD-02, implemented;
2. website text presentation: LB-02, complete;
3. website interaction: HL-01, complete;
4. website About composition/Desktop handoff: AD-03, implemented; operator native
   functional review complete, with visual/layout polish deferred;
5. short description: AD-04 ordinary centered Label composition, implemented;
6. application logo: AD-05 bounded existing-Image composition, implemented; and
7. License action/content: AD-06 existing Button/Label/Scroll composition, implemented.

Website/Hyperlink, description, logo, and License *composition* is complete.
The 2026-09-22 review covers the earlier presentation path, not the newly
observed installed Nimf URI-launch failure. AD-11 reopens only the consumer
Desktop handoff responsiveness/diagnostics boundary; layout polish remains
deferred and generic Hyperlink remains completed.

Authors/credits, copyable build details, tabs, update checking, localization machinery,
and other richer About features remain deferred without a concrete requirement. Keep
generic Dialog limited to shared semantics demonstrated by concrete consumers.


## AD-07. Explicit context, immutable transient target, independent modality

Status: implementation and matching-source automated validation complete on
2026-10-09; physical/native platform acceptance remains pending. This section supersedes the parent-only About API and
the old assumption that a native relationship implies modality.

- `About_Dialog.create(context, application_name, transient_for => NULL_HANDLE,
  modal => True, ...)` is the only entry point. Context is caller-owned and must
  remain valid for Window/Session calls. Optional metadata and presentation remain
  unchanged. There is no `create_standalone` or `is_live` API.
- `Window.create(..., transient_for => target)` requires an already-live target
  in the same Session. A null target is valid. Stale/foreign targets fail; they do
  not silently fall back to standalone construction. Capability rejection happens
  before Window admission. About name/website-pair checks also precede allocation.
- Modality is the existing Session gate, defaulting to True for About. A parentless
  modal About and a nonmodal transient About are both supported. `Window.set_modal`
  now takes Boolean; changing it requires a hidden Window. API backward
  compatibility is not promised for this development-stage project.
- A new Window can point only to an already-existing Window, so immutable creation
  edges exclude self/cycles without another graph owner. Effective native target
  retirement is separate from the preserved logical generated identity.
- XCB/Wayland/Windows/Cocoa implement native relationships; DRM rejects nonnull
  relationships explicitly. Windows/Cocoa targets detach native dependents before
  destruction so OS ownership cannot silently destroy live Guiyom Windows.
- The shared constructor uses one existing Window dispatch lease and one pending
  child slot. This fixes the old detached-button cleanup gaps and first-cause
  masking. The pending subtree is a closed set of synchronous private controls;
  ordinary physical-retain deferral is handled by Widget. Unexpected incomplete
  logical finalization retains the exact slot as an invariant failure.
- LCBS protects logical field commits; provider binding retains its existing
  outside-LCBS preparation boundary. DCTR carries immutable Show/recovery values;
  EBRA owns native relation, remapping and teardown. See
  [architecture principles](../architecture/architecture-principles.md),
  [package boundaries](../architecture/package-boundaries.md#about-construction-and-independent-window-modality),
  [runtime model](../architecture/runtime-model.md), and
  [Window control](../architecture/window-size-control.md#transient-relationship-and-native-lifetime).
- Recovery first realizes visible Windows and required hidden ancestors, then
  shows them. Native mapping remains subject to compositor/WM semantics. Wayland
  first-content/remap restoration is bounded and does no ordinary-frame scan.
- Unknown boundary settlement is terminal containment: retain issued barriers,
  preserve the original exception, and perform no unsafe cleanup/admission.
  Compound destructive cleanup and uncertain-lock failure guards are source
  reviewed; they must not be presented as fully fault-injected native evidence.

Evidence is retained under `build/tmp/about-transient/`; final receipts are in
`build/tmp/about-transient/final/validation-receipt.json`.
The initial protocol RED was 13 cases/70 assertions with one intended failure.
Final focused validation passes 5 suites, 104 cases and 665 assertions, covering
parentless Close/native-close/reuse, null/stale/foreign targets, nonmodal transient
About, deferred-child/native-detach failures, real Wayland owner transitions,
child-first/hidden-target recovery, same-revision reuse, target retirement and
native XCB independent hints. The added native test exposed a disconnect-cleanup
crash; LLDB confirmed a request through a closed XCB connection. XCB/Wayland clear
after disconnect now settles locally, while new installs still fail.

Debug and release each pass 120 suites, 1,232 cases and 90,208 assertions with zero
failures or diagnostics. Each profile also passes demo-build, text-editor-ime-probe,
Ada SDK/Theme boundaries, C ABI/static/shared smoke, external Ada shared smoke,
systray tests/acceptance build and the control-cleanup failure probe. The Ruby
12-launcher matrix passes across relative, absolute and space-containing roots.
All 804 frozen Guiyom source files match aggregate
`7af0e464e84b4adcd798c8bff3c67afbb1164e4ddf6c0c2c6b40f0b918874c71`;
Clair/Cim source manifests match before/after both profiles. Dependency HEADs alone
are not treated as proof of clean or identical dependency worktrees.

Independent source review is clear. Windows/Cocoa native builds and runtime were
not executed, and the Wayland transition test uses the real owner procedures with
a deterministic native adapter rather than a compositor. Compound destructive About
cleanup and uncertain boundary-release paths remain source-reviewed limitations.
DRM's explicit nonnull-target rejection affects the demo About call; no silent
fallback or claim of backend parity is added. AD-07 was committed locally as
`5e2c345` after this validation; that work performed no push.

Required physical review after automated completion: parentless open/Close/native
close/reopen, parent-associated modal and nonmodal behavior, hide/show, and target
retirement. Windows/Cocoa and compositor-backed Wayland acceptance remain separate
from FreeBSD XCB execution. No exhaustive platform acceptance is inferred.

## AD-11p. Public SDK and foreign event-loop independence audit

Status: **concrete public-coupling failure repaired; automated FreeBSD
host-loop independence proven; cross-platform native acceptance open**.

The failed in-flight About implementation imported
`Clair.Desktop.Event_Loop.Request_Access` into the public
`About_Dialog.create` signature. The optional argument was also required
for nonblocking behavior, effectively tying successful use to the concrete
Clair Event Loop. That API was never accepted. It has been removed rather
than replaced with a mandatory host callback. The Demo-owned Request,
host drain loop and borrowed completion callback were removed.

**Public interface inventory.** The `guiyom.gpr` Ada SDK allowlist
includes `Guiyom.Widget.About_Dialog`, `Guiyom.Widget.Hyperlink`
and `Guiyom.Session`. Their visible About/Session entry points do
not expose `Clair.Event_Loop.Context` or a Desktop Request.
`Guiyom.Session.register_event_sources` is the host-neutral descriptor
processing callback; the target-specific `Guiyom.Session.Event_Source`
uses Clair only as an optional implementation-support adapter outside the
public SDK allowlist. The `include/guiyom.h` C ABI exposes no Clair
Event Loop type; its C host façade may internally own an adapter without
making that concrete loop a C caller type. Standard Ada SDK boundary
verification and public source/ABI smoke remain required in each
maintained build profile.

**Independent host proof.** `Tests.Session` now drives the actual
`Session.register_event_sources` dispatcher through a fake
C-convention host callback without importing or initializing Clair's
Event Loop. Two independent Sessions run that path, and one closes
without preventing the other's processing. Existing
`Tests.Session_Event_Source` covers the optional Clair adapter.
`Tests.About_Dialog` exercises default Website submission and
Window destruction/recreation without a host event loop; its worker
retains no Window/Widget/Session callback.

The Session-owned Work pool already bounds outstanding blocking work
to ten allocations and two workers, admits through one Session lifetime
boundary and joins accepted work at Session finalization. It is not a
new desktop/event-loop authority or background service. An accepted
Website job owns only its copied URI. A rejected submission is
released and logged without attempting a launcher. Desktop exit status
is not proof of a loaded webpage; no ambiguous retry is performed.

**Native acceptance status:** the FreeBSD real slow/hung launcher and
independent two-Session concurrency gates are now recorded under
[AD-11](#ad-11-website-handoff-and-result-lifetime). Windows/Darwin native
wait-handle, launcher/shutdown and physical GUI-session acceptance remain
separate. FreeBSD Xvfb and the controlled fake browser do not prove
those platform behaviors or installed-app input acceptance.

## AD-11. Website handoff and result lifetime

Status: **AD-11a implemented; AD-11b host-neutral default implemented;
AD-11c full native/stress acceptance open**.

### Scope and ownership

`About_Dialog.create` receives website text and URI in the same
public pattern as ordinary toolkit About constructors. The generic
`Guiyom.Widget.Hyperlink` remains a semantic, URI-free interactive
control with an optional activation handler; the About-derived link
adds the automatic Desktop behavior. No Nimf-specific launcher logic
is present in Guiyom.

Input semantics, activation geometry, keyboard/pointer handling and
focus remain owned by the existing Button_Base/Window architecture.
A click copies the Website URI to the bounded Session worker. The
worker calls the generic synchronous `Clair.Desktop.open_web_uri`
and reports non-OK status without logging sensitive URI content.
Execution is outside UI dispatch/LCBS/EBRA and never requires an
external host to initialize Clair's Event Loop. The same path is used
with Guiyom-owned execution and a foreign host pump.

No worker retains a Widget, Window, host callback or browser lifetime.
Window destruction may occur before the worker completes; Session
finalization owns accepted worker completion and cleanup. Queue
pressure rejects admission without launch or retry. Slow native
launcher calls may delay Session shutdown until the worker settles;
Windows/macOS native blocking bounds remain a platform acceptance gate,
not a guarantee inferred from a FreeBSD result.

### Current validation and next gates

1. **AD-11a diagnostics:** original non-OK launcher codes remain
   distinguishable from immediate admission rejection. Neither
   successful admission nor handoff status proves actual browser/page load.
   No URL data is recorded, and ECHILD remains a genuine process
   ownership failure rather than a reason to relaunch.
2. **AD-11b automated behavior:** nonblocking default About uses the
   existing Session work executor, with no Clair Request, no mandatory
   host callback, no hidden Event Loop and no new independent worker.
   FreeBSD Xvfb Debug/Release root tests each passed 120/120 suites,
   1,250 cases, 94,037/94,037 assertions. They include the foreign-host pump,
   two Sessions, About invalid-URI activation and Window
   destroy/recreate before Session worker join. Ada SDK/Theme boundaries,
   C ABI verification, C static/shared smoke, Ada shared smoke, Demo build
   and the full Nimf root consumer test pass. Native/large-scale
   obligations remain open.
3. **AD-11c bounded admission/shutdown regression accepted:** two
   test-only About cases hold both Session workers, fill the remaining
   eight allocations using actual Website activations, reject further
   clicks at ten allocations, destroy/recreate About, drain accepted
   work, re-admit, and separately finalize Session while two blocked
   workers resume. Debug and Release FreeBSD Xvfb rake test each pass
   120/120 suites, 1,252 cases and 94,045/94,045 assertions. Ada SDK,
   Theme-boundary and C ABI checks pass. No production behavior changed.
4. **AD-11c initial native consumer smoke accepted:** the maintainer
   reports that the installed Nimf About hyperlink works normally after
   AD-11b. This establishes the previously missing real-desktop
   browser-launch result for that installation; it does not separately
   certify every pointer/Enter/Space path or Support comparison.
5. **AD-11c FreeBSD native launcher and independent two-Session teardown
   accepted:** the isolated `--ad11c-launcher-probe` uses real `xdg-open`
   and a controlled fake `BROWSER` with valid HTTPS URIs. It covers slow
   handoffs, timeout/negative-result mapping, bounded admission and
   recovery, 128 About lifetimes/1,024 rejected clicks on one Session,
   and two separately owned Sessions with four blocked native launchers,
   20 accepted work items, 48 additional About lifetimes, 192 rejected
   clicks, isolated retirement and truly concurrent finalization.
   Debug/Release each pass six cases / 150 assertions on three independent
   runs; the full Xvfb roots each pass 120 suites / 1,252 cases /
   94,045 assertions. This proves neither real page navigation nor
   cross-platform timeout semantics, nor shared-Runtime concurrent teardown.
6. **AD-11c still open:** Windows/macOS native launcher blocking bounds
   and shutdown, Linux/other FreeBSD native configurations, the shared-
   Runtime concurrent Session shutdown variant if separately required,
   and operator graphical About pointer/Enter/Space/Support acceptance.
   A visible About launcher failure indicator is not implemented. The
   test-only fake browser is not installed-app acceptance.

**Exact next work:** perform Guiyom-only Windows/macOS native About
launcher blocking/shutdown acceptance through their supported host
execution paths when those native environments are available; capture
bounded duration, exit/lifetime and physical input/Support evidence
separately. In the meantime, prepare or run the independent Guiyom
shared-Runtime Session shutdown test if needed; do not change Clair
or Nimf, create another worker/event loop or treat XDG evidence as
native AppKit/Win32 validation. Preserve AD-10 focus, AD-09
License/Back and generic Hyperlink contracts.

## AD-12. One-shot pre-native About content height

Status: **implemented, final verification in progress (2026-10-20)**.
The 2026-10-12 and 2026-10-16 research below records the earlier source state.
Its authorization limits and proposed overflow prerequisites are superseded by
the current approved content-only scope; it is not a second active contract.

### Requirement and boundary

About should select one natural **initial client height** from its initially
visible content, while retaining the current fixed 420-unit logical client
width, Close/focus, optional License/Back, modality, dismissal and non-resizable
Window policy. Omitted copyright, version, description, website or logo
must remove the corresponding row and spacing from that height. Hidden
License content must not inflate the initial normal page. Following creation,
content/Theme/text-scale/Surface changes do not automatically resize the
native Window. The actual *observed* native client extent, rather than the
requested extent, remains the authority for final Arrange and rendering.

Responsibility remains separated: **About** selects the one-shot initial
height, existing **Widget/Text Layout and Layout** compute preferred logical
size, **Window/Session** owns construction admission, and **DCTR/EBRA**
transports and realizes that size without taking layout authority.

Scope is one About creation, not generic Widget autosizing, an automatic
Window resizing framework or a new modal Dialog class. The former fixed
420x200/420x320 initial allocation is replaced by measured natural height;
AD-05 preserves historical evidence. This
pre-release project does not require public-API backward compatibility.
Change an unsound interface structurally rather than retain compatibility
shims or add a second state owner.

### Verified starting point and unresolved facts

- About currently invokes `Window.create` with a fixed height **before**
  constructing its one Widget tree. The Window constructor registers the
  logical Window under Session admission, binds the Session-selected Text
  Layout and Image factories, and immediately appends an immutable DCTR
  `Create_Window`. The Display can consume that command concurrently.
  Calling a live-size request later is not portable: current Wayland,
  Windows and Cocoa backends do not advertise `client_size_request`.
- Existing About tests already measure the attached root with width 420
  and unbounded height. Column/Box exclude absent/hidden rows and their
  gaps; Label, Button, Hyperlink, Logo_Row and Skia Paragraph provide
  intrinsic sizes. Do not compute height from hard-coded rows or introduce
  a second font metrics engine. A Label without a bound Text Layout Factory
  can return zero; that must not pass as completed content measurement.
- Attached Theme comes from the Window's coherent LCBS
  Definition/Revision. Detached Widgets have only an explicitly unbound
  canonical Theme fallback, not a simulated Window Theme authority.
  The same constructed Widgets should be retained after native creation,
  with refresh only when a dependency or authority actually changes.
- Display scale is presentation-local: it does not multiply logical
  Theme metrics (the current Widget `to_physical_extent` is an identity
  compatibility helper). Text scale affects shaping. Current Wayland,
  Windows and Cocoa paths publish text scale 1; XCB observes XSettings
  DPI/text-scale state. A pre-native scale observation needs an explicit
  owning Display/Session, lifecycle and capture provenance. The parent
  Window's scale is not proof of a new Surface's final configuration.
- Skia/Text Layout can measure without a *native Window*, but current
  Session initialization still creates a Display instance. The research
  target is **headless logical measurement**, not a claim that a display-
  free Runtime or Session bootstrap is already implemented. The logical
  measurement contract must also survive a stopped/failed Display execution
  boundary in an already Running Session; use the separate
  [TS-09 gate](DCTR-LCBS-EBRA-technical-soundness.md#7-ts-09-display-execution-loss-isolation-and-headless-logical-progress)
  for backend death, recovery and ownership isolation.
- Toolkit precedents (GTK natural size, Qt size hints, WPF
  `SizeToContent`, AppKit view fitting size) separate content
  measurement from Window sizing; their synchronous event-loop,
  native-Widget and ownership assumptions are not Guiyom contracts.

### Candidate architecture (decision gate, not approved implementation)

Compare two minimal candidates using the existing contracts:

A. Construct one detached About root, bind an exactly lifetime-protected
Session Text Layout Factory, measure under explicit Theme/text-scale
provenance, then adopt that **same** root into an ordinary Window created
with the validated initial size. Prove that attachment/cache refresh,
Provider lifetime and scale mismatch cannot fabricate a valid size.

B. Acquire the existing Session Window construction authority and build
one registered *logical* Window/root, but defer immutable native
`Create_Window` publication until composition, measurement and initial
size validation complete. Prove that a prepared Window cannot escape
construction admission, be shown, receive callbacks, be recovered as
realized, or survive cancellation without its exact owner.

Select the smaller **complete** structural solution after testing both
against ownership, rollback, concurrency, measurement fidelity and
cross-backend behavior, including logical Measure while the Display executor
is stopped or failed. A hidden native-Window-first-then-pack solution does
not satisfy the headless requirement because it needs EBRA/native startup
before layout. Do not select B merely to create a generic
two-phase Window API; do not select A using a fake attached Theme/scale.
A justified refactor of the existing Window/Session construction seam
is preferable to an About-specific placeholder Window and corrective
resize. Add no generic builder, stage manager, new queue, scheduler,
cache, global state, duplicate tree or automatic retry path.

### Required ownership, ordering and failure contract

1. **Admission and lifetime.** Pin the exact Session, Runtime/Provider
   generation, transient target, Factory identities and native capability
   before allocating content. Define who owns each preparation step and
   how `try_begin/commit/abort_window_construction`, Registry attachment,
   LCBS and Session shutdown interact. No borrowed factory survives
   its supporting lease; cancelling before native publication must retire
   all known-owned Widgets and native handles exactly once.
2. **LCBS.** Compose and measure one tree with a coherent Theme and text
   scale snapshot, under its actual cached boundary. Expensive shaping
   and any native wait must not hold a broader LCBS lock or block
   unrelated Sessions. No partially prepared root is exposed as an
   accepted usable Window. Revalidate revisions/identity at publication.
3. **DCTR.** Publish only a fully validated positive, finite,
   native-representable **initial** client size via the existing immutable
   `Create_Window` intent and recovery snapshot. Never publish a
   placeholder command followed by native resize, or assume an
   already-queued command waits. Order Show/Focus/fixed-size policy so
   they cannot overtake incomplete construction. Queue saturation and
   recovery may not resurrect aborted preparation or replay stale intent.
4. **EBRA.** All native creation remains with the existing backend
   executor. Prepared Widget measurement cannot create a native Window
   or assume an OS/WM-acknowledged size. Native realization, resize and
   backing-scale observations retain their current bounded event,
   generation and presentation rules; final Arrange uses the actual
   observed client size.
5. **Failure model.** Invalid/overflowed intent and missing Factory or
   Theme/scale authority are not fabricated as success, silently reduced
   to a fixed height or misclassified as an external failure. Classify
   font/shaping/allocation faults, unsupported capability, Display loss,
   concurrent teardown and native errors at their correct owners.
   Preserve the first causative failure plus bounded secondary cleanup
   diagnostics, explicit rollback, and quarantine of ambiguous storage.
   Avoid deadlocks, implicit retries and blocking foreign event loops.
6. **Scale, overflow and extreme load.** Define a safe bounded
   initial-height/screen-overflow policy **before** clamping: Close
   must remain accessible and long/multiline content must not be
   arbitrarily clipped (use existing scrolling mechanisms if the
   policy requires them). Measure within one About lifetime with
   checked arithmetic and controlled allocations; no unbounded
   retry/queue/history, repeated whole-tree scanning, process-global
   mutable GUI/DPI state or provider lookup on layout hot paths.
   Demonstrate repeated open/close and parallel independent-Session
   behavior under stress and fault injection.

Normative boundaries remain owned by
[Architecture Principles](../architecture/architecture-principles.md),
[Failure Model](../architecture/failure-model.md),
[Runtime / EBRA](../architecture/runtime-model.md),
[Widget lifecycle](../widget-lifecycle.md),
[Layout / LCBS](../architecture/layout-model.md),
[Theme](../architecture/theme-model.md),
[HiDPI](../architecture/hidpi-model.md),
[Window sizing](../architecture/window-size-control.md) and
[Guarded transitions](../protocol/transition-protocol.md).
Do not create another overlapping normative architecture document.

### Cross-platform evidence gates

| Backend | Pre-native assumption | Acceptance requirement |
| --- | --- | --- |
| XCB/X11 | Session Display observes XSettings text scale; initial native size is a request, not guaranteed WM observation. | Snapshot ownership/race validation; normal/enlarged fonts; native initial-size and fixed WM hints; observed-size/recovery, with text-scale change during creation. |
| Wayland | Current text scale 1; `xdg_surface`/`xdg_toplevel` configure is asynchronous and output scale is Surface-local. | Real compositor configure/ack and offered smaller/zero extents; fractional display scale; fixed CSD, recovery and accessible overflow. |
| Win32 | Current text scale 1; `CreateWindowEx` accepts initial size and `AdjustWindowRectEx` converts the outer frame; full per-monitor DPI parity is not yet established. | Native client-vs-outer extent and resize/maximize styles; monitor/DPI transitions; actual observed extent and recovery, without requiring an HWND during logical measure. |
| Cocoa/macOS | Skia font fallback uses CoreText; `NSWindow.initWithContentRect` takes logical points on the main thread, and `backingScaleFactor` is observed after creation. Current text scale 1. | CoreText-measured height vs actual content bounds; Retina 1x/2x and screen moves; fixed resizable/Zoom buttons; AppKit main CFRunLoop responsiveness, host-loop embedding and teardown. |

No fake/Reference Display test alone establishes native backend acceptance.
A Window manager/compositor may return a different actual client size;
the post-observation policy must remain correct without automatically
resizing About again.

### 2026-10-16 AD-12a source-trace outcome (research only)

The bounded source trace is complete at source commit 361e0ee5. The
structural decision remains **OPEN**: neither A nor B currently supplies
all required pre-native scale, disconnected-admission and overflow policy.
No production or test code changed for this research, and no native
measurement acceptance is claimed.

#### Existing ownership and publication sequence

1. Window.create retains the exact same-Session transient target through
   Window_Impl construction (src/guiyom/widget/guiyom-widget-window.adb,
   create, lines 62–140). About currently creates that Window before its
   root, then uses public fixed-size and Window-call operations
   (guiyom-widget-about_dialog.adb, create, lines 803–834).
2. Session.try_begin_window_construction takes Display-recovery then
   Window-finalization authority, checks Open/Running and no active finalize,
   rejects a missing Display before identity allocation, validates current
   native capabilities, and obtains the exact Session factories. Registry
   begin_construction supplies the lifetime pin, not the raw factory pointer
   alone (src/guiyom/session/guiyom-session.adb, lines 1519–1602).
3. Window_Impl.construct_object allocates one logical Window, initializes
   its actual LCBS boundary, attaches Registry rollback ownership and
   registers Z order, then binds factories and initializes logical fields.
   Only afterward does it call publish_window_creation
   (guiyom-widget-window_impl.adb, lines 2169–2248).
   The Window owns its Theme Definition from object initialization
   (lines 164–166, 435–448); its pre-observation scales are DEFAULT_SCALE
   (lines 192–201, 596–627), not an XCB text-scale observation.
4. Publication revalidates the current Display/capabilities under recovery
   authority, allocates its exact handle, appends immutable Create_Window,
   and commits the Registry to Live. On channel saturation it commits before
   triggering recovery, so the recovery image has the admitted initial size.
   The command may be consumed concurrently; the one-tree measurement used
   to choose the initial size must therefore finish before this append
   (Session, lines 1621–1699).
5. Registry dispatch, ordinary Window calls and listener delivery require
   Live. Recovery snapshot construction obtains the same Live-only leases,
   even though the identity was already inserted into Z order during
   construction (Window_Registry, lines 600–704, 1042–1098, 3484–3530).
   Constructing is an explicit retryable Session-finalization blocker
   (lines 3250–3310; Session, lines 5399–5418).
6. Before attachment, constructor failure destroys locally owned storage.
   After attachment, abort transfers the construction retain to Registry
   retirement/maintenance; after commit, failure retires the Live Window.
   These are different ownership cases, not interchangeable cleanup retries
   (Window_Impl, lines 2249–2312; Window_Registry, lines 892–946).
   Window cleanup already handles a null native handle without inventing a
   Destroy identity (Window_Impl.cleanup_step, lines 9739–9825). This is an
   existing rollback foundation, not proof that every proposed prepared-tree
   callback or partial adoption would already be correct.

#### Candidate ownership/failure comparison

| Concern | A: detached same tree | B: existing logical Window before publication |
| --- | --- | --- |
| Session/Factory lifetime | Public Session getters merely return pointers (Session, 4077–4087). Binding one is not a lease. A must first pin the exact Session/Runtime and factory generation through measurement and adoption; acquiring a provider after an unprotected lookup does not close that race. | The existing Constructing identity already pins Session dependencies and blocks successful finalization. Preparation must remain inside that exact owner until commit or abort. |
| Theme and LCBS | Detached base Widget capture supplies canonical default Theme/scales, without future Window authority (Widget, 1066–1084). An authoritative preparation boundary and adoption contract would still be required. | The same allocated Window already owns its Theme and actual boundary. Keeping its one tree there avoids an attachment-boundary change, but no public prepared Handle may escape. |
| Cache fidelity | Attachment changes the cached boundary and invalidates Theme provenance (Widget, 706–759, 1086–1104). Label must refresh, but can reuse its owned Layout when font remains equal; full reshaping is not automatically inevitable (Label, 192–303). No one-shape or geometry-reuse result was measured. | Stable boundary/factory provenance is the smaller reuse hypothesis. The pre-native scale still needs authority, and actual changed dependencies must invalidate the measured result. |
| Construction API | Ordinary Window.create can consume the validated size, but adoption rollback and the detached preparation lease remain additional responsibilities. | About currently calls Live-only add_child, fixed-size and Presentation operations. Merely delaying publish_window_creation is insufficient. A narrow construction-owner composition operation would be needed, not a public generic two-phase Window API. |
| Pre-publication failure | Known detached Widgets and their exact factory/Theme owners must be released in reverse order; partial adoption must have one unambiguous owner. | Existing unattached/local versus attached/Registry rollback can be reused structurally. No native handle is allocated before publication, but all new composition paths still need failure injection. |
| Publication/recovery | Factory/Theme/scale and transient-target provenance must survive the gap through ordinary construction and adoption. A post-create correction cannot repair a wrong initial request. | Preserve current handle/append/commit ordering and commit-before-snapshot saturation handling. Revalidate before publication; abort on lost admission instead of showing or recovering a prepared tree. |
| Display execution loss | A raw factory getter does not itself pin resources or establish disconnected preparation authority. | Existing retained logical owners can remain independent of backend execution, but new construction explicitly rejects an absent Display. B cannot silently weaken that guard. |

B has the stronger fit to the existing Theme boundary and rollback owner.
That is a **conditional research preference**, not a selected complete
architecture or implementation approval. A has not been disproved; it has
more unproved lease/provenance/adoption obligations in the inspected seam.

#### Remaining decision constraints

- **Text-scale authority:** XCB initializes XSettings-derived scale in its
  Display and updates the coherent value under the pool mutex
  (xcb/guiyom-display-xcb.adb, lines 1486–1508, 1921–1957, 4821–4840).
  The inspected generic observation API captures display scale for an
  existing native handle, not a leased pre-native text-scale record
  (display/guiyom-display.ads, lines 349–358). Neither candidate may use
  Window DEFAULT_SCALE, detached fallback, or a parent's Surface as proof.
  A minimal future design must state who owns a copied initial text-scale
  observation, its Display generation/freshness, and the rule for changes
  between measurement and publication. No such API is added here.
- **Disconnected preparation:** distinguish measuring an already retained
  tree after executor loss from admitting a new preparation while conn is
  absent after failed recovery. The former is the existing logical-progress
  goal; the latter would change current construction admission. The final
  AD-12 design must explicitly choose its required scope without relaxing
  Display_Unavailable incidentally.
- **Overflow:** Session.query_usable_area pins a current Display and rejects
  an absent one (Session, 5281–5310); the default backend result is
  Usable_Area_Unsupported (Display, 623–632). Therefore screen-fit/clamping
  cannot be assumed universally available during logical measurement.
  Define bounded long-content/Close accessibility and unknown/unsupported
  usable-area behavior before implementing height selection.
- **Cocoa:** source inspection separates native realization from logical
  font measurement. Cocoa startup synchronously attaches a CFFileDescriptor
  source to the host main run loop (cocoa/guiyom-display-cocoa.adb,
  1259–1279; guiyom-display-cocoa-native.m, 35–49, 77–110).
  Main-thread DCTR service later dispatches Create_Window and NSWindow
  allocation (Cocoa body, 1098–1174, 1334–1407; native implementation,
  403–431). Deferring the command defers NSWindow creation, not Session
  bootstrap's existing main-loop dependency. Teardown still requires a
  non-main caller while host dispatch continues (Cocoa body, 276–286).
  The selected Skia factory creates layouts from acquired provider state
  and supplied logical font/width; the inspected CoreText font-manager and
  SkParagraph binding calls contain no Guiyom NSWindow or main-queue
  rendezvous (typography/guiyom-text_layout-skia.adb, 180–193, 273–409,
  600–626; platform/darwin/guiyom/guiyom-fonts-skia-create_font_manager.adb,
  6–26; bindings/skia/skia-bindings.cpp, 647–661, 926–1003).
  This is source-boundary evidence, not a blanket upstream CoreText
  thread-safety or detached About acceptance claim. Cocoa's actual
  client/backing extents and literal current text scale 1/1 are observed
  after native creation (Cocoa body, 990–1045).

The next design review can use this trace directly. It must resolve the
three policy/provenance constraints above and then choose the smallest
complete owner. This source research does not authorize AD-12c, a new
public API, or any operator-only native acceptance work. The implementation
gate below remains unchanged.

### Work packages and exact resume

1. **AD-12a: research and structural decision (OPEN, next).**
   The 2026-10-16 source trace and failure/ownership comparison above are
   complete as research evidence. Resolve their remaining scale,
   disconnected-admission and overflow constraints before selecting A/B.
   Identify the smallest coherent pre-native Theme/text-scale observation
   and whether attachment causes redundant shaping. Do not edit production.
2. **AD-12b: measurement policy and deterministic RED gate (DEFERRED).**
   Specify one preferred-height calculation at width 420, checked bounds,
   initial normal/hidden License behavior, font/scale fidelity and
   inaccessible-content handling. Reproduce the excess copyright gap.
3. **AD-12c: implementation and failure injection (NOT AUTHORIZED).**
   Only after design approval, refactor the owning Window/Session seam
   if necessary and implement About's one-shot height. Test failed
   allocation/shaping, partial adoption, cancellation, Session shutdown,
   stale generation, DCTR saturation and recovery, without lost ownership.
4. **AD-12d: automated and real-backend verification (NOT RUN).**
   Reference + real Skia measurement (optional rows, long Korean/multiline
   text, logo, License, Close/focus, Theme/font/text-scale); Debug/Release,
   warning-as-error, SDK/Theme/ABI, many-Session lifecycle/stress. Then
   independently validate XCB, compositor Wayland, native Win32 and
   macOS Cocoa, recording unrun gates rather than claiming parity.
5. **AD-12e: contract cleanup (DEFERRED).** Once validated, update only
   normative contracts genuinely changed by implementation, replace the
   implemented fixed-height statement, record results/remaining gates,
   review diff and only then consider commit.

**Exact next resume:** choose A or B only after demonstrating a
Session/Factory/LCBS-safe measurement owner, pre-create text-scale
provenance, publication/abort ordering and Cocoa-main-thread independence.
Do not modify production source before authorization. Keep AD-11c and
native fixed-size acceptance debt separate from this design gate.

## AD-13. Uniform About action button widths

Status: **FreeBSD automated complete (2026-10-12)**; other native
desktop visual acceptance unrun.

The About-private Action_Row uses the maximum measured preferred/minimum
width of the three prebuilt License, hidden Back, and Close actions as
one width on both sides. License and Back retain the same left rectangle
across mode switches; Close stays at the right edge. The preferred
envelope retains the 12-unit gap. When forced narrower, both actions
shrink to at most half the available width, keeping their hit rectangles
equal and nonoverlapping. Without License the single Close keeps its
existing natural width and right alignment.

Only the existing Widget Measure/Arrange code changes; there is no new
general Button, Layout, Theme, Window, DCTR or EBRA behavior, state owner,
task, cache or command. Work is constant per About action row.

The existing `Tests.About_Dialog` License scenario tests exact largest-label
width, equal action geometry, forced widths 181/180/420, and normal
License/Back focus and activation. Its separate minimal-About case
retains the Close-only natural-size contract.

- **RED:** FreeBSD Debug Xvfb 119/120 suites, 1,244 cases,
  93,981/93,982 assertions; exactly one About width assertion failed.
- **GREEN:** FreeBSD Debug and Release warning-as-error `rake test-build`,
  followed by Xvfb unit tests at 120/120 suites, 1,254 cases,
  94,056/94,056 assertions per profile, with zero failures,
  errors or diagnostics, exit 0.
- `rake verify-theme-boundaries`, `rake verify-ada-sdk-interface`,
  and `git diff --check` pass.
- Evidence: `build/tmp/about-equal-buttons/`. Xvfb was started and
  stopped for each run. The About test uses a Reference Display;
  these runs do not prove physical GUI acceptance on macOS, Windows,
  compositor Wayland or a native XCB desktop.

**Exact resume:** AD-13 has no remaining autonomous implementation
step. Native visual checks can be recorded if requested. AD-12
headless sizing, TS-09 Display executor loss and AD-11c launcher
acceptance remain independent.

## AD-14. License page presentation polish

Status: **2026-10-12 FreeBSD automated and native XCB/Xvfb presentation
observed; other desktop acceptance open**.

The previous License page was a bare Scroll_Viewport/Scroll_Bar Row: no
page heading or text inset, and a visible eight-unit gap from text
viewport to scrollbar. The retained read-only and bounded scroll
semantics were correct, but the page hierarchy was visually unclear.

The now-hidden-by-default License body is an ordinary Layout.Column
with eight-unit spacing. It contains a passive leading Label named
`License`, with Theme-semantic Large size and Bold weight, followed by a
growing Frame. The Frame contains the original Row with a four-unit
scrollbar gutter, retaining the original viewport-then-Scroll_Bar child
order so the scrollbar lease retires before the Scroll_Viewport-owned
Scroll.Context. Inside the viewport, a Column provides twelve-unit
horizontal and eight-unit vertical padding around the existing
nonfocusable, pointer-passive text Label. All structure is built during
the existing transactional About construction: License/Back toggling,
focus inheritance, Scroll offset, Window modality, Close policy and
fixed native size are unchanged.

No custom painting widget, second Theme owner, text renderer,
native command, public API, general layout policy or separate
recovery mechanism is introduced. The fixed number of owned Widgets
and extra layout passes remain constant per About instance; Theme,
font/text scale and LCBS semantics stay with the existing Widgets.

Validation and evidence:

- **RED:** FreeBSD Debug Xvfb 119/120 suites, 1,244 cases,
  93,980/93,981 assertions with exactly one expected
  License-page composition failure; zero errors/diagnostics.
- **GREEN:** FreeBSD Debug and Release warning-as-error
  `rake test-build`, followed by full Xvfb tests in each profile:
  **120/120 suites, 1,254 cases, 94,057/94,057 assertions**,
  no failures/errors/diagnostics and exit 0.
- The About scenario checks hidden/visible page hierarchy,
  passive heading, framed scroll content, exact insets and
  gutter, nonoverlap, long text scroll, Back/Close focus
  transitions and scroll-offset preservation.
- The native FreeBSD XCB demo was driven with real XTest
  pointer events under an isolated Xvfb instance. Captured
  screenshots `build/tmp/about-license-layout/native-license-{normal,page}.jpg`
  show the title, frame, document padding and unchanged action
  row. This is not a human physical desktop or Wayland/Windows/Cocoa
  acceptance gate. Logs: `build/tmp/about-license-layout/`.

**AD-14 historical visual limitation (superseded by SA-04):** the
original fixed-size About License page left unused document area and
showed a Scroll_Bar even for short text. [Scroll Area](scroll-area.md#current-checkpoint)
now hides the bar when content fits. The fixed Window and unused page
height remain intentionally unchanged; the independent AD-12 task
owns one-shot natural initial About height, not post-navigation resizing.

**Exact next resume:** no further AD-14 implementation is required for
the stated heading/frame/inset change. If the maintainer requests
short-license compaction or scrollbar visibility, examine the
existing Scroll_Viewport/Scroll_Bar layout contract with a deterministic
native-render RED before authorizing a wider generic behavior change.
Record macOS, Windows, native XCB desktop, compositor Wayland and
High-DPI/dark-theme visual checks as separate gates. AD-11c remains
the global active acceptance work; AD-12 and TS-09 remain independent.
