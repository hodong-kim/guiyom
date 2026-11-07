# Text Editor Roadmap

## Current Checkpoint

- **2026-10-16 bounded unattended repeatability campaign COMPLETE.**
  After the two separately diagnosed task-lifetime and focus-fixture
  corrections, the two originally planned second pressure repetitions ran
  on committed source 361e0ee5. Canonical rake test under authenticated
  FreeBSD Xvfb, with only the owned test/burner pinned to CPUs 0 and 1,
  exited 0 in **188.097 s Debug** and **173.094 s Release**. Each reports
  **121/121 suites, 1,298 cases, 103,013 assertions**, zero failures,
  errors or diagnostics. Both final-byte binaries retained the held-worker
  regression. Receipt: build/tmp/focus-cleanup-remaining-repeats-20261016/.
  Only research documentation changed while those binaries ran.

  These complete the bounded campaign's remaining repetitions, not an
  unchanged-source six-run series: earlier baselines and first failures
  belong to their recorded revisions, and the first repaired Release
  pressure run precedes only the documented exception-handler hardening.
  All first-failure receipts remain preserved. Anchor_Before did not recur;
  its historical intermittent result and the longer native drag/selection
  gates remain **OPEN**. Do not infer absence from these finite passes.

  **Exact resume:** no further unattended unit is selected by this
  checkpoint. Do not repeat unchanged full suites to manufacture closure.
  A new reproducer or an independently eligible existing feature can open
  the next bounded unit. AD-12a now has a source-backed research comparison
  in [About](about-dialog.md#ad-12-one-shot-pre-native-about-content-height),
  but its structural decision and implementation approval gate remain open.
  Physical/operator acceptance and the blocked FreeBSD desktop X11 lane
  still require their own authority; Windows remains deferred.

- **2026-10-16 cross-Window focus fixture ownership repair COMPLETE.**
  The separate Release pressure finding below is now reproduced and repaired
  without changing Session progress semantics. Editor viewport restage
  admission retains its Widget; staging acquires a Document Hold and provider
  share before the existing off-LCBS pause. The cross-Window focus fixture
  attempted Session finalization while that real work could remain admitted,
  having cleared its initialized flag before the attempt succeeded.

  The fixture now keeps Window, Document, callback state, and Session owners
  alive while existing event-queue opportunities drain physical worker
  activity, outstanding work, and completion receipts. It drains again after
  Window retirement and clears initialized only after successful finalization.
  A cleanup failure that still owns the Session stops the test process inside
  the owner scope; diagnostic output is best-effort, so it cannot bypass that
  fail-stop. Successfully cleaned primary exceptions still propagate. There
  is no internal timeout that unwinds borrowed storage; the isolated probe
  and full-suite supervisor bound broken liveness.

  The isolated real-worker regression positively observes the pause, increased
  Editor references, and outstanding/nonidle Session work before the exact
  Window-destruction handoff. Before the repair it exits 1 at the same
  QUIESCE_WINDOW_REGISTRY no-durable-progress error in 1.050 s. After the
  repair the drain proves owners remain present before releasing the worker,
  then teardown exits 0. The initial missing Reporter-scenario setup failure
  is retained separately and is not RED evidence.
  Receipts: build/tmp/focus-cleanup-red3-20261016/,
  build/tmp/focus-cleanup-green-20261016/, and final-byte Debug/Release
  probes in build/tmp/focus-cleanup-final-probes-20261016/.

  Full canonical rake test validation, all exit 0 with no failures, errors,
  or diagnostics:
  - FreeBSD authenticated isolated Xvfb, two owned CPUs plus one bounded
    nice+10 burner: Release **121/121 suites, 1,298 cases, 103,013
    assertions**, 165.087 s; Debug **121/121, 1,298, 103,013**, 192.092 s.
    Debug compiler dependency timestamps match final fixture bytes; Release
    predates only exception-handler hardening and has a final-byte focused
    probe. Receipt: build/tmp/focus-cleanup-pressure-20261016/.
  - Linux native GNOME Wayland Debug: **121/121, 1,301, 103,042**;
    separate Linux X11-through-XWayland Debug: **121/121, 1,298, 103,010**.
    Full runs precede only exception-handler hardening; final-byte focused
    probes pass separately in both lanes.
  - macOS native GUI Debug, final bytes: **104/104, 1,164, 101,983**.
    The first launcher attempt lacked the installed GNAT directory in PATH;
    correcting that existing toolchain path required no installation.

  Source manifests, compiler currency, native logs, and lease trace are in
  build/tmp/te-repeatability-20261016/focus-cleanup-*. The repaired fixture
  explains the reproduced first failure; the original four provider-share
  failures remain preserved as subsequent observations, not independently
  proven causes. FreeBSD desktop X11 authorization remains unavailable.
  Linux/macOS Release was not rerun for this fixture unit; Windows is deferred.
  Xvfb remains distinct from desktop X11, Wayland, and XWayland.

  **Exact next autonomous unit:** finish the remaining repetitions of the
  already bounded Text Editor repeatability campaign, stopping and retaining
  the first new failure. The original Anchor_Before and longer drag/selection
  gates remain OPEN; these finite passes do not prove an intermittent failure
  absent. No production Editor, Session, DCTR, LCBS, EBRA, or C/Ada boundary
  changes were needed.

- **2026-10-16 backend task termination repair; pressure gate remains OPEN.**
  The existing drag/selection repeatability campaign at `925d3d1` passed
  unchanged FreeBSD Xvfb Debug and Release baselines, then stopped at its
  first pressure failure: Debug printed all **121 suites, 1,296 cases,
  103,009 assertions** green but did not exit within 420 seconds.
  LLDB found main in Ada global-task finalization and seven XCB tasks at the
  normal stop rendezvous. Receipts: `build/tmp/te-repeatability-20261016/`.

  Source review independently established that XCB and Wayland deallocated
  discriminated Ada tasks after a stop receipt without proving termination
  ([Ada RM 13.11.2](https://www.adaic.org/resources/add_content/standards/22rm/html/RM-13-11-2.html)).
  XCB still read its Display after that receipt. Both existing owners now
  wait for actual task termination before deallocation; native cleanup
  failure still retains the owner immediately, without a new retry policy.
  No Text Editor implementation, DCTR transport, LCBS authority, task manager,
  queue, or global state changes. Ada owns this task-lifetime correction.

  The real XCB post-stop barrier regression failed before the join
  (exit 1, exactly the early-shutdown assertion). Its independent storage
  survives both normal and failed assertions; it does not inspect a freed
  task. Final-byte validation and cleanup probes are recorded below.
  An intermediate repaired Debug two-CPU run passed and exited in 191.129 s:
  **121/121 suites, 1,297 cases, 103,012 assertions**. This predates only
  the new fixture's failure-path hardening. The same production code passed
  Linux native GNOME Wayland Debug (**1,300 cases, 103,041 assertions**) and
  separate Linux X11-through-XWayland Debug (**1,297 cases, 103,009
  assertions**), each **121/121 suites**, exit 0.
  Source transfer used a new isolated Linux tree; 964 tracked non-third-party
  files matched before the final fixture-only hardening.

  **New first failure, not waived:** repaired FreeBSD Release two-CPU
  `rake test` passed the XCB regression but failed Focus_Transitions
  "Window teardown transfers Editor provider focus" at
  `QUIESCE_WINDOW_REGISTRY`: maintenance remained pending without durable
  progress. Four later provider-share assertions failed and exit timed out
  at 420.093 s. LLDB retained a renderer and two Blocking_Workers, with no
  XCB task in that sample. This is a distinct observed path, not proof it
  predates or is independent of the join. Preserve
  `build/tmp/task-join-green-20261016/release-two-cpu-1.log` and its
  `-post-summary-lldb.txt`; do not rerun merely to manufacture green.

  Final-byte `rake test` exits 0: FreeBSD Xvfb Debug **121/121 suites,
  1,297 cases, 103,012 assertions** (138.087 s), and Linux native Wayland
  Debug **121/121 suites, 1,300 cases, 103,041 assertions**. Receipts:
  `build/tmp/task-join-final-20261016/` and
  `build/tmp/te-repeatability-20261016/task-join-linux-final-wayland-debug.log`.
  The existing FreeBSD XCB native cleanup probe
  passes all five modes (ordinary, persistent, fatal, startup, Factory
  unknown), preserving cleanup-pending retry and one-attempt quarantine:
  `build/tmp/task-join-cleanup-20261016/`.
  FreeBSD desktop X11 remains untested: the Sonbal execution account cannot
  use the desktop owner's private X authorization. Linux Release was not
  rerun; Cocoa code is unchanged; Windows remains deferred. Xvfb is not
  desktop X11, Wayland, or XWayland acceptance.

  **Exact next autonomous unit:** diagnose the first Focus_Transitions
  teardown failure using exact Registry/GC and admitted worker/completion
  ownership before changing Session semantics. The original Anchor_Before
  and broader drag/selection repeatability gates remain open.

- **2026-10-16 FreeBSD Anchor_Before autoscroll repeatability OPEN.**
  A first collateral TS-09n native FreeBSD Xvfb Debug rake test failed
  the Tests.Text_Editor case "selection autoscroll stops at exact bounds"
  with "Bottom reveal advances one logical anchor, including UTF-8 and
  unequal heights: ANCHOR_BEFORE". It ended at 120/121 suites,
  1,219 cases and 101,895/101,896 assertions. The same-source Release
  and next Debug run each passed 121/121 suites, 1,292 cases and
  102,956/102,956 assertions. Logs: build/tmp/ts09n-freebsd-debug.log
  (failed), ts09n-freebsd-release.log and
  ts09n-freebsd-debug-repeat.log (passed).
  No Text Editor source changed in TS-09n. Include Anchor_Before in
  the existing bounded native drag/selection repeatability gate:
  one passing rerun does not establish repeatability or Cocoa causation.

- **2026-10-15 Linux native BiDi EOF test-oracle repair — four GUI/profile
  combinations GREEN; longer drag stress OPEN.** Linux `ec168abc` Debug
  and Release under both live GNOME Wayland/Xwayland and isolated Xvfb showed
  the same bounded BiDi diagnostic on the ninth right-arrow request:
  `accepted=False`, wide/narrow caret positions `14/14` (the actual
  document byte extent), affinities `UPSTREAM/UPSTREAM`, and exact translated
  geometry `wide.x=81 = narrow.x(2) + horizontal_residual(79)`.
  The test had incorrectly demanded ten accepted moves regardless of the
  native provider's number of visual BiDi stops. The repaired test captures
  **each** Editor admission independently and permits a stop only when **both**
  reject at the actual EOF; premature/one-sided rejection, caret validity,
  position, affinity, translated coordinates, and inverse pointer-hit checks
  remain guarded. First-failure messages also report bounded drag residual,
  expected/actual caret, selection, published generations, and outstanding
  work without relaxing the original drag predicates. No product code changed.

  On Linux, the two canonical test-only fixes (BiDi EOF and earlier XCB EWMH
  atom-presence oracle) were applied temporarily to an otherwise clean
  `ec168abc` checkout. **Four native full suites exit 0:**
  GNOME Debug/Release each **121/121 suites, 1,284 cases, 102,836 assertions**;
  Xvfb Debug/Release each **121/121, 1,283 cases, 102,835 assertions**;
  no errors, failures or diagnostics. Receipts on FreeBSD:
  `build/tmp/ts09-te-cross-20261015/{debug,release}-{gnome,xvfb}-diagnostic.log`.
  The Linux files were restored to tracked bytes, both native binaries were
  rebuilt from original sources (exit 0), and the remote worktree is clean;
  this is a temporary source overlay, **not a Linux commit or synchronization**.
  Canonical FreeBSD Debug/Release isolated Xvfb suites each pass **121/121,
  1,284 cases, 102,844 assertions**; seven gates per profile (XCB native
  cleanup probe, SDK, Theme, C ABI, C/Ada smoke, Demo) pass. Their receipts are
  `build/tmp/ts09-te-diagnostics-20261015/freebsd-*-eof.log` and
  `build/tmp/ts09-te-cross-20261015/<profile>-<gate>.log`.

  **Remaining / exact next Text Editor gate:** earlier Linux drag failure
  cases varied by profile/WM before the BiDi fix. All passed this four-way
  matrix, but this is **not** a repeated native stress or physical input
  acceptance. Repeat a bounded GNOME/Xvfb drag/selection matrix under
  scheduling pressure; if a failure returns, use the new first-failure
  residual/selection/generation/work diagnostics to isolate an actual worker
  or publication bug before changing production code. Source-current
  Mac/Windows physical input checks remain separate.

- **2026-10-15 Linux native Text Editor cross-environment/optimization gate REOPENED (no
  production fix).** On clean Linux `ec168abc` fresh Debug/Release binaries, GNOME
  Wayland/Xwayland and independent Xvfb each fail exactly one `Tests.Text_Editor` case
  despite FreeBSD matching-product-source Xvfb Debug/Release GREEN. Debug GNOME and Release
  Xvfb failed `native BiDi pointer geometry round-trips translation`; Debug Xvfb failed
  `horizontal drag pans and selects atomically`; Release GNOME failed `horizontal drag
  preserves bounded authority` in `Partial_BOF`. A temporary GNOME XCB test-observer repair
  removes the unrelated XCB false-negative but Text Editor still fails in both Linux
  profiles. These observations do **not** yet prove one common production defect: selected
  cases vary with scheduling/profile/WM and the text metric source is native. Evidence
  `build/tmp/ts09-linux-rebuild-20261015/` on canonical FreeBSD; TS-09 native investigation
  owner has source/version and release classification. **Exact next TE action:** add
  temporary bounded test-side first-failing-step diagnostics for BiDi offset/affinity/x
  versus horizontal residual; separately capture drag viewport generation, residual,
  deadline, focus, selection anchor/focus and admitted worker status; repeat identical
  Linux binaries with GNOME and Xvfb before a production fix. Do not weaken semantic
  assertions to hide a native regression.

- **2026-10-12 native macOS first-focus stress and lifecycle regression repaired.**
  A live native worker `sample` proved the first-focus restage had reached its
  pause loop even while the test observed `paused=False`. The test-only atomic
  observation was being cleared by an unrelated overlapping staging cleanup.
  Its signal now latches until explicitly rearmed by the tester; this does
  not change actual work admission, Widget LCBS, or Session worker execution.
  The repeated-focus fixture releases the injected pause, then drains admitted
  work before Window/Session teardown on its success and exception paths.
  A bounded failed drain remains explicit and preserves the primary test
  failure. This prevents leaked Session tasks, orphaned font shares, and
  the later unrelated font-generation assertion failure.
  The macOS 100-Session isolated focus scenario exits successfully;
  native GUI Debug/Release `rake test` each pass 103/103 suites, 1,118
  cases, 93,034 assertions with exit 0. FreeBSD Xvfb Debug/Release each
  pass 120/120 suites, 1,252 cases, 94,046 assertions, exit 0.
  **Exact resume:** this macOS regression is closed; keep its existing
  stress/cleanup coverage and reopen only for a concrete new failure.
  See [portfolio native evidence](README.md#repository-only-resume).

- **2026-10-11 VB-01 presentation-only maintenance complete.** Text_Editor
  draws a single Theme `view_background` viewport fill for valid positive
  allocation before any existing document publication checks. A missing,
  stale, or still-in-flight paragraph publication continues to suppress
  paragraph/selection/caret commands; it does not suppress the empty canvas.
  No staging, revision, document I/O, native resource, locking or asynchronous
  execution contract changes. Regression covers an unstaged Editor and
  published paragraph/selection ordering, plus an attached custom Window
  Theme with independent Window/View backgrounds. Matching-source FreeBSD
  debug/release both pass 120 suites / 1,247 cases / 94,030 assertions;
  editor acceptance-build and IME probe pass. Theme palette ownership,
  full gate evidence and the remaining physical Light/Dark check belong to
  [Theme Presets](theme-presets.md#current-checkpoint). This does not reopen
  the completed TE staging or font lifetime work.

- **2026-10-07 continuity supersession and native font ownership repair pass final automatic gates; maintainer reports the real UI/flicker check works.**
  A deterministic regression found that a selection-only input revision could
  outlive an older transition fence: a newer complete viewport published, then
  settlement of the older queued worker revoked that newer document provenance.
  Every validated complete viewport publication now retires the prior fence
  under the same LCBS swap. The semantic caret revision guard is unchanged.
  Cancellation owns revocation once; exception cleanup preserves the original
  failure and treats repaint's complete lock boundary conservatively.

  The first final debug gate then failed at initial-focus staging despite zero
  assertion failures. Test-side primary-exception capture and LLDB traced a
  native SIGSEGV to concurrent FontCollection FaceCache growth. The maintained
  initial-focus scenario now exercises 100 bounded Session lifetimes and
  preserves the original staging failure through teardown. This is separate
  from the physical ingress gate, which remains passed.

  Fonts.Skia now shares the target-qualified FontMgr, while each existing Text
  Layout Provider captures one exact native manager for its acquired generation
  and owns/serializes its mutable collection cache. Releasing/recreating Font
  Provider shares cannot change that identity. It rotates
  after 1,024 construction attempts or 1 MiB admitted text/family input charge;
  oversized input uses an uncached private collection. Native paragraph
  references retain old collections without a retired-owner list. These are
  cache-history limits, not an absolute native-memory guarantee.
  Paragraph resource controls separately serialize lazy native paint, without
  holding the reference-count mutex or blocking independent token ownership.
  Plain/selected Renderer batch paths release that guard on exceptional exits.
  The owning contract is in package-boundaries.md.

  The private-collection-per-construction prototype was rejected: 1,000 warm
  layouts took 11.78 seconds versus 0.01147 seconds before the repair. The
  Provider cache prototype measured 0.02365 seconds for 1,000 warm layouts and
  0.09540 seconds for 4,096 layouts including four rotations. Cold varied
  four-worker shaping is serialized within one Provider; independent Providers
  retain separate construction authority. Timing is host/workload evidence,
  not a universal latency guarantee.

  Independent review found a further manager-generation lifetime gap: the
  public factory needs only its Text Layout Provider acquired, so reading the
  current global manager during later construction was invalid. The new red
  regression loses font service after the Font share releases; the repair
  captures an owned manager reference under the existing Font mutex. The only
  binding addition is public SkRefCntBase::ref on SkFontMgr, with no composed
  binding policy.

  **Final matching-source verification:** FreeBSD Xvfb debug and release each
  pass **119/119 suites, 1,167 cases and 86,090/86,090 assertions**, with zero
  failures/errors/diagnostics. Both profiles pass warning-as-error test builds,
  demo-build, text-editor-acceptance-build, current-libhangul text-editor-ime-probe,
  verify-ada-sdk-interface, verify-theme-boundaries, verify-c-api-abi, c-smoke,
  ada-shared-smoke, systray-test and systray-acceptance-build. The 12-launcher
  regression passes default, absolute and space-containing build roots.
  Independent review clears the exact corrected source; no physical visual pass
  is inferred from these automatic checks.

  Final release measurements: 4,096 warm layouts including four rotations
  0.07217 seconds; independent-Provider 1,000 varying short layouts 0.03016
  seconds; worst short-layout sample beside eight 512 KiB layouts on the same
  Provider 0.01475 seconds. The cold varied four-worker workload takes 3.106
  seconds because one Provider's mutable collection is serialized. These are
  bounded host/workload observations, not universal UI latency guarantees.
  Native typeface cache high-water retention follows Skia's opportunistic
  eviction policy and is not capped by Guiyom's collection input-charge budget.

  Evidence is retained in build/tmp/transition-supersession/: red-debug.log,
  final2-debug.log, focus-diagnostic-debug.log, native-exception-lldb.log,
  font-generation-red.log, font-generation-green2.log,
  ownership-final2-{debug,release}.log and their receipts,
  ownership-final2-runners.log, and ownership-final2-source-{before,after}.json.
  Source aggregate:
  12ed53eb7c0cf18159a8684d3fefbb49ccb205c45dffb65d224667b6003a60be
  across 797 recorded source/build-input files. The earlier cancelled
  ownership-final-debug run was invalidated by the manager lifetime correction.

  **Maintainer-reported physical closeout — 2026-10-07 12:39 KST
  (03:39 UTC):** in direct response to the request to visually recheck the fixed
  typing/IME flicker, the maintainer reported "it works well".
  This closes the reported real-UI flicker issue at the level of that user
  confirmation. The report did not itemize fixture versus demo runs, individual
  key/composition phases, platforms, themes or scales; no such separate
  acceptance results are inferred.

  **Exact resume:** this bounded repair is complete; no further implementation
  is selected here. Reopen it only for a new concrete failure report.
  Automated runtime evidence remains FreeBSD-only, and macOS/Windows plus
  unrelated operator-only visual gates are not claimed. Earlier checkpoints
  below retain their historical evidence; this closeout supersedes their
  pending flicker-recheck instructions.



- **2026-10-07 physical IME acceptance passed; Text_Editor blank-frame typing flicker is repaired deterministically and awaits visual recheck.**
  The maintainer completed the real X11 `rake text-editor-acceptance` sequence
  successfully. Native pointer admission stayed responsive, the visible caret
  and exact Cim provider focus were confirmed at document position 75, real
  Hangul input published a 3-byte preedit over replacement range `[75, 75)`,
  and one physical Space committed exactly once with caret 79 at document
  revision 3. This closes the physical key/focus/provider/preedit/commit ingress
  gate.

  The same successful run exposed a separate presentation defect: existing Text
  Editor paragraphs visibly blanked/flickered on each direct or preedit update.
  The deterministic reproduction showed that every semantic text transaction
  revoked `published_document_revision` before its asynchronous viewport
  replacement was ready; `draw` and `measure` therefore emitted an empty
  intermediate frame even when the replacement worker had already been admitted
  and owned forward progress.

  Text_Editor now retains the last complete publication only under one exact,
  bounded `presentation_transition_revision` fence. The fence is valid only
  for the current input revision after immediate Session blocking-work
  admission. The replacement publication atomically supersedes that frame and
  clears the fence. Admission rejection/parking/resource failure, stale or
  otherwise unsuccessful worker completion, exceptions, and Session
  cancellation revoke the fence and the old document provenance, preserving the
  prior fail-closed safety contract. Geometry/theme/scale fences and stale
  selection/document semantics remain unchanged. No queue, worker, cache,
  mutable global, public API or new DCTR/LCBS/EBRA owner was added.

  Regression coverage now pauses an admitted composition replacement and an
  admitted committed-text replacement and requires non-empty draw/measure output
  from the previous complete frame until atomic publication. A separate stale
  admitted-worker race mutates the document before completion and requires the
  retained frame to be revoked to empty fail-closed output. The existing
  saturated-admission test continues to require immediate revocation when no
  replacement worker is admitted. Fresh FreeBSD Xvfb debug regression passes
  **119/119 suites, 1,159 cases and 85,748/85,748 assertions**, with zero
  failures/errors/diagnostics. Warning-as-error debug/release `rake test-build`,
  debug/release `rake demo-build`, debug/release
  `rake text-editor-acceptance-build`, and debug/release
  `rake text-editor-ime-probe` pass; both IME probes still complete the current
  libhangul preedit/commit/exactly-once Space path. The 12-launcher build-runner
  regression also remains green.

  **Exact resume requires maintainer visual evidence:** after this repair is
  committed, rerun `rake text-editor-acceptance` and type through both direct
  English text and the Hangul preedit/commit stages while watching for any
  paragraph flicker. If clean, run `rake demo`, open Text Editor, and repeat
  direct typing plus Korean composition in the actual consumer. If flicker
  remains, record whether it occurs on direct committed typing, active preedit,
  commit/Space, or all three; do not reopen the already-green input authority
  path without that distinction.

- **2026-10-07 current-libhangul Text_Editor IME integration probe is complete.**
  A new deterministic Linux/FreeBSD acceptance executable loads the exact
  `CIM_PLUGIN` selected by the repository-local dependency contract and sends
  the same complete model-qualified X11/XKB observations used by Cim's own V3
  sample test. It toggles Hangul mode, sends `r/k/s`, requires active valid
  multibyte composition while the committed document revision remains unchanged,
  then sends Space. The final document must equal the exact captured preedit,
  one unconsumed Space, and the untouched sentinel suffix; selection and
  Text_Editor/document revision must agree. This catches a missing/stale plugin,
  broken Guiyom-to-Cim event translation, broken libhangul preedit/V3 callback
  delivery, duplicate commit and duplicate/omitted fallback in one bounded run.

  `rake text-editor-ime-probe` passes on FreeBSD in both debug and release with
  the freshly built current `sample_libhangul`; canonical warning-as-error
  debug/release `rake test-build` also pass. The native build-runner regression
  now covers **12 launchers** across default, absolute and
  space-containing build roots, and verifies both demo and IME-probe sample
  preparation plus explicit `CIM_PLUGIN` override preservation. This adds no
  production API, runtime owner, queue or protocol path; the new GPR/executable
  is acceptance-only, and the shared sample-plugin resolver is still a Rake
  execution helper.

  This closes deterministic real-provider composition/commit integration, not
  physical desktop acceptance. The probe injects canonical native-model
  observations directly at the Text_Editor key boundary; it does not prove an
  actual X11 keyboard event reached that boundary, that Window focus projected
  to the provider, or that preedit was visibly rendered. **Exact autonomous
  resume:** extend/use the existing operator-assisted native Text Editor fixture
  to verify physical Hangul key delivery, Window/provider focus and visible
  preedit/commit in the maintained demo/native path. Reopen the deterministic
  adapter only if that operator evidence distinguishes a lower-layer defect.

- **2026-10-07 Text_Editor Cim-declined edit-key fallback is complete.**
  After printable direct typing was restored, the same English-mode libhangul
  path still declined Backspace, Delete and Enter. Text_Editor had no fallback
  for those semantic edit keys, so they were silently discarded whenever Cim
  did not consume them.

  The fallback now reuses the existing bounded Text_Input transaction authority
  instead of adding a second editor path. Enter replaces the current selection
  with one LF edit. Backspace/Delete delete the current selection when it is
  non-collapsed; for a collapsed caret they probe at most four adjacent byte
  positions through Text_Document scalar-boundary validation to find exactly one
  preceding/following UTF-8 scalar. The prepared-edit path still performs source
  reads and UTF-8/range validation outside Widget LCBS, then revalidates exact
  activation/input/document revision before nonblocking commit. No whole-document
  materialization, worker, queue, cache, mutable global, public API or new
  DCTR/LCBS/EBRA owner was added.

  The deterministic regression closes Cim admission, starts with
  `A + U+1F600 + B`, and proves that Backspace removes exactly the four-byte
  scalar, Delete removes exactly the following scalar, and Enter commits exactly
  one LF with the resulting caret/document revision synchronized. Final FreeBSD
  debug Xvfb regression passes **119/119 suites, 1,158 cases and
  85,737/85,737 assertions**, with zero failures/errors/diagnostics.
  Warning-as-error debug/release `rake test-build` and `rake demo-build`
  pass.

  This closes the known deterministic native-key fallback gaps for printable
  text plus Backspace/Delete/Enter. **Exact autonomous resume:** run the
  maintained native/demo Korean composition/preedit acceptance with the explicit
  current Cim sample plugin. Do not infer physical IME acceptance from the
  deterministic transaction regressions.

- **2026-10-07 Text_Editor printable direct-typing ingress repair is complete.**
  The demo report was two distinct failures, not one TE-PC1 transaction defect.
  First, Cim's sample libhangul starts in English mode and deliberately declines
  ordinary English keys; Text_Editor previously discarded every unconsumed
  non-arrow key, while Text_Field retained an XKB compatibility-text fallback.
  Second, the local default Cim plugin symlink could point at an obsolete build
  artifact, so a development demo could create no Cim input context at all while
  still presenting a usable-looking editor.

  The existing implementation-only `Widget.Text_Input_Cim` adapter now owns the
  already-demonstrated one-scalar XKB/legacy-character compatibility conversion.
  Text_Field reuses that helper instead of keeping a private duplicate, and
  Text_Editor sends a Cim-declined printable scalar through its existing
  `accept_generated_text` path. That path captures the exact revision/activation
  snapshot and applies the same bounded `Text_Input.Transaction`; `Key_Event`
  still carries no committed text. No public API, queue, task, registry,
  mutable-global owner or new DCTR/LCBS/EBRA authority was added.

  The development `rake demo` runner now also makes its runtime dependency
  explicit on native Linux/FreeBSD: an operator-supplied valid `CIM_PLUGIN` is
  preserved, otherwise an internally owned dependency graph builds Cim's current
  `sample_libhangul` into Guiyom's `build/deps/cim` root and passes that exact
  artifact to the demo. Externally supplied dependency roots remain read-only and
  must already contain the matching sample plugin or use an explicit override.
  `rake demo-build` remains a build/staging task and does not execute or build
  the runtime plugin.

  A deterministic Text_Editor regression closes Cim admission, delivers one XKB
  printable `x`, and requires one exact document revision/content commit through
  the separate text ingress. Final FreeBSD debug Xvfb regression passes
  **119/119 suites, 1,157 cases and 85,731/85,731 assertions**, with zero
  failures/errors/diagnostics. Debug/release `rake test-build` and
  `rake demo-build` pass warning-as-error. The build-runner regression passes
  default, absolute and space-containing roots, including explicit
  `CIM_PLUGIN` preservation; a canonical `rake demo` startup reaches the
  current sample plugin and remains live until the intentional bounded timeout.

  This closes the deterministic printable direct-typing loss only. It is not
  physical Korean/preedit acceptance, and Text_Editor still needs a bounded
  audit of Cim-declined non-printing edit keys such as Backspace, Delete and
  Enter. **Exact autonomous resume:** repair those edit-key semantics without
  re-conflating key observations with committed text, then run the maintained
  native/demo IME-preedit acceptance with the explicit current plugin.

- **2026-10-06 DA-05e initial attached-viewport admission maintenance is complete.**
  The development demo exposed a real consumer gap: a newly attached and
  arranged Text_Editor had no first viewport until application code called
  `set_viewport_anchor`, so the demo carried three viewport-actuator buttons.
  The Widget now treats the first real Window focus after nonzero arrangement as
  bounded initial presentation intent. Under existing LCBS it initializes or
  captures only the request generation, current anchor/residual, input/focus,
  Theme/factory/scale and boundary provenance, then submits the existing
  viewport-restage carrier to the existing Session blocking-work owner. Document
  discovery, source I/O, layout and shaping remain outside LCBS. No public API,
  worker, queue, cache, manager, DCTR command family, or EBRA resource path was
  added; detached Text_Editor objects retain explicit caller staging.

  Focus turnover while first staging is outside LCBS invalidates the old input
  provenance. A returning focus re-admits the current unpublished anchor rather
  than resetting it to byte zero, and the existing generation/input fences
  reject the stale worker. The deterministic Window regression pauses the first
  worker, performs that focus round trip, resumes it, and requires the viewport
  to publish without a manual `Reset to Top`. Matching-source FreeBSD
  debug/release `rake test-build` and `rake demo-build` pass. The final debug
  Xvfb run passes **119/119 suites, 1,156 cases and 85,728/85,728 assertions**,
  zero failures/errors/diagnostics. This maintenance closes only first
  presentation plumbing for the demo: the maintainer-reported native typing/IME
  failure remains a separate open acceptance/diagnostic item. Broad TE roadmap
  work remains closed; DA-05f in the Demo Application roadmap is the exact
  autonomous resume.

- **2026-10-04 TE-E4d5 horizontal/diagonal drag extension is complete.**
  The existing deadline, Held claim and Caret_Work now recognize two-dimensional
  edge intent. The normative interaction contract is in
  [Widget lifecycle](../widget-lifecycle.md); TE-E2c owns the reused horizontal
  allocation-stop policy. No new owner, queue, timer, Protocol or public API was
  added. One private measurement and one selected pass share the existing budget,
  staging slot and atomic publisher.

  The native red2 regression reproduced the missing horizontal-only deadline.
  Two new scenarios include a 29-variant matrix covering stationary/continuous
  motion, direction/reentry, independent axis endpoints, width zero/one,
  clipped rows, wider entering rows, over-stop H, later-segment seams, 4 TiB
  prefix recovery and rejection, second-pass span exhaustion, both repeated-
  geometry mismatch directions, Session pressure, exact source/Theme/factory/
  geometry authority, release/cancellation and Window/Session teardown.
  Existing transformed vertical fixtures remain vertical-only; their former
  extreme-x long-segment rejection now checks bounded positive promotion.
  Failed candidates preserve committed state and do not restart on maintenance.

  Final exact-source FreeBSD debug/release canonical `rake test` under owned
  Xvfb `-noreset` each pass **117/117 suites, 1,120 cases and 9,415/9,415
  assertions**, zero errors/diagnostics and exit 0. Both profiles also pass
  `demo-build`, `verify-ada-sdk-interface`, `verify-theme-boundaries`,
  `verify-c-api-abi`, `c-smoke`, `ada-shared-smoke`, `systray-test` and
  `systray-acceptance-build`. Source/dependency manifests match, including
  Clair `7191de24` and Cim `4d038227`.
  Evidence: `build/tmp/horizontal-drag/final1/receipt.json`, profile logs
  and before/after manifests; `red2/` retains the original behavior failure.
  Integration8 is earlier debug-only evidence; earlier integration runs retain
  fixture corrections and are not final validation.

  Independent source/test review passes. Existing DCTR/LCBS/EBRA authority,
  fixed work/memory limits and failure classification remain unchanged.
  Reference-provider checks establish retained geometry and bounded ownership;
  physical drag/trackpad acceptance, benchmark/soak, exhaustive concurrency and
  new TLC execution are not claimed.

  **Exact resume:** this TE-E4d5 repository extension is closed. No additional
  implementation unit is selected. Existing native interaction gates and the
  excluded readiness, migration and broad lifecycle/RAII work remain unchanged.

- **2026-10-04 TE-E2c bounded horizontal/diagonal wheel is complete.**
  The TE-E2c contract below owns the per-quantum pair and viewport-local stop
  policy. Existing Wheel_Work admission, navigation, staging ownership and
  publication now retain both axes, including vertical endpoint clamps.
  No separate horizontal queue, owner, Scroll extent or public API was added.

  The canonical FreeBSD debug red regression reproduced ignored horizontal
  callback input. Five new scenarios and expanded existing regressions cover
  both units, diagonal BOF/EOF, width zero/one, over-stop H, complete-row
  promotion and seams, terminal capacity rejection, 4 TiB prefix recovery,
  zero/negative/Coord-limit geometry, pair overflow/reversal and frozen-X
  coalescing, pressure/fairness, stale authority and teardown. A 1,001-input
  coalesced horizontal burst requires one Layout computation. Selection and
  composition checks retain the common transform; active composition still
  rejects wheel admission. Reference resources test retained geometry, not
  native raster pixels.

  Final exact-source FreeBSD debug/release canonical `rake test` under owned
  Xvfb `-noreset` each pass **117/117 suites, 1,118 cases and 9,218/9,218
  assertions**, zero errors/diagnostics and exit 0. Both profiles also pass
  `demo-build`, `verify-ada-sdk-interface`, `verify-theme-boundaries`,
  `verify-c-api-abi`, `c-smoke`, `ada-shared-smoke`, `systray-test` and
  `systray-acceptance-build`. Source/dependency manifests match, including
  Clair `7191de24` and Cim `4d038227`.
  Evidence: `build/tmp/horizontal-wheel/final3/receipt.json`, profile logs
  and before/after manifests; `red/` retains the original failure. Final1
  and final2 also passed but preceded formatting-only changes.

  Independent source/test review passes. Existing DCTR/LCBS/EBRA authority,
  work/memory budgets and failure classification remain unchanged. No physical
  wheel/trackpad acceptance, performance benchmark, long soak, exhaustive
  concurrency or new TLC execution is claimed.

  **Exact resume:** TE-E2c repository work is closed. No additional
  implementation unit is selected. Existing native interaction gates and the
  excluded readiness, migration and broad lifecycle/RAII work remain unchanged.

- **2026-10-04 TE-E3j provider-geometry validation is complete.**
  The follow-on deterministic gate injects nonempty zero-width middle cells,
  negative paragraph-local selection geometry, a negative row-coordinate caret,
  exact `Coord'Last` cell sums and overflowing sums through the existing test
  provider. It verifies keyboard source progress and seam affinity, half-open
  pointer ownership, retained offscreen/zero-width commands, paragraph-local
  negative selection rectangles, failure-atomic viewport/input/H/goal state,
  resource return and no maintenance-triggered retry. The fixed-work,
  complete-row and ownership policies below are unchanged.

  The red canonical debug run reproduced a provider-contract validation gap:
  LTR start-edge caret geometry used the box x without checking its negative
  width. The shared endpoint path now validates the selected box before choosing
  either directional edge. Regressions cover negative widths and local edge
  overflow for both LTR/RTL and both endpoint branches, plus negative cell-width
  rejection. Malformed geometry remains `Program_Error`; legal negative x and
  zero width are not normalized or rejected merely for their sign/size.

  Final canonical FreeBSD debug/release `rake test` under owned Xvfb `-noreset`
  each pass **117/117 suites, 1,113 cases and 9,154/9,154 assertions**, zero
  errors/diagnostics and exit 0. Both profiles also pass `demo-build`,
  `verify-ada-sdk-interface`, `verify-theme-boundaries`, `verify-c-api-abi`,
  `c-smoke`, `ada-shared-smoke`, `systray-test` and `systray-acceptance-build`.
  Final source/dependency manifests match, including Clair `7191de24` and Cim
  `4d038227`. Evidence: `build/tmp/provider-geometry/final2/receipt.json`,
  profile logs and before/after manifests; `red/` retains the initial failure.
  Independent source/diff review passes. The final1 pass preceded formatting-only
  changes; final2 is the exact final-source gate.

  Async `Unsupported`/`Limit_Exceeded` classification is source-reviewed; tests
  observe preserved state, returned resources and no retry, not a separate
  async result-status probe. Reference resources verify retained command and
  selection geometry, not native raster pixels. No benchmark, long soak,
  physical-input acceptance or new TLC execution is claimed. Exact aggregate
  source-request instrumentation remains deferred. No public API, new owner,
  Protocol/model or DCTR/LCBS/EBRA authority changed.

  **Exact resume:** this provider-geometry validation/fix unit is closed. No
  additional implementation unit is selected; existing native interaction
  gates and the explicitly excluded readiness, migration and broad lifecycle/
  RAII work below remain unchanged.

- **2026-10-04 TE-E3j bounded later-segment navigation is complete.**
  The approved policy has fixed aggregate work and retained-memory limits. It
  does not offer unlimited scanning or a public processing-mode option. Complete
  row admission retains separate stable <=64 KiB shaping paragraphs through a
  proven LF/EOF; it never materializes an unbounded logical line. All admitted
  rows share one horizontal displacement. Source-order cells use the checked
  sum of the provider's nonnegative integer widths as an explicit Editor layout
  policy, not as a claim about paragraph advance or ink containment.

  Every admitted paragraph is retained and drawn, including zero-width and
  offscreen cells; only the existing Widget clip applies. No cell-local ink
  clipping or omitted-suffix blank is allowed. Rows keep the first segment's
  height, with top-aligned later paragraphs. A taller later segment is explicitly
  Unsupported and leaves the old viewport and semantic input unchanged. This
  supported envelope does not assume a global font height or whole-line BiDi
  equivalence. Half-open positive-width cells own pointer hits; a source seam
  belongs to the preceding paragraph for Upstream and the following paragraph
  for Downstream. Zero-width cells advance source progress and stay keyboard
  reachable without an invented positive width.

  Later-target admission atomically promotes the complete viewport to complete
  rows. A keyboard reveal starting at H=0 first tries the existing prefix
  representation, and promotes at most once if the actual target requires a
  later segment. This permits H=0 navigation back into extreme rows supported
  by the existing prefix contract, without reopening the document. Failed or
  stale promotion/exit preserves the committed presentation, selection, caret,
  H and preferred goal. Pointer, selection, composition and vertical/negative
  wheel restaging keep the committed representation; TE-E2c below adds positive
  horizontal wheel promotion. Existing request/publication authority qualifies
  this scalar together with width/H, source, input, factory, Theme and boundary.

  The fixed per-caret-placement / viewport-staging budget is 4 MiB of requested source bytes, 512
  Layout preparations and 256 caret-discovery opportunities. It is shared by
  discovery, hidden/direct measurement and full staging, including abandoned
  prefix passes. Each discovery opportunity reads at most 4 KiB; fragmented
  suffix completion charges every request and never scans across an unread gap.
  These conservative internal ceilings are policy, not a latency guarantee. Existing
  256 paragraph / 1 MiB retained text / 4096 presentation-span / ten-stage /
  two-worker-ten-admission limits remain. Exhaustion is terminal Resource_Limited,
  never partial publication, fabricated blanks or an automatic restart. Revisit
  a public processing choice only after demonstrated usage need and an owned
  continuation, cancellation and progress design. Existing resumable
  wheel/logical-line discovery retains its separate Navigation_State contract;
  this does not add an unlimited caret-processing mode.

  Deterministic coverage includes Left/Right seam affinity, distinct-row
  Up/Down and preferred-x recovery through short/empty rows, pointer cell
  ownership, retained offscreen paragraph origins, H=0 prefix exit, corrected
  UTF-8 boundaries near 4 GiB/4 TiB, complete-row composition/native-caret
  geometry, shorter/taller later paragraphs, retained-byte/paragraph/discovery
  rejection and exact 256-paragraph EOF admission. Rejected candidates preserve
  committed presentation and semantic state, return resources and do not
  restart on maintenance. Existing stale, allocation, pressure and teardown
  regressions remain in the complete suite.

  Legacy fixtures now distinguish issued requests from committed publications
  and expect terminal Resource_Limited at viewport fixed-cap exhaustion.
  Successful continuation, auto-scroll and teardown fixtures retain their
  multi-quantum interleavings using current 4 KiB quanta; separate over-budget
  inputs retain terminal-rejection coverage. The bounded multibyte row formerly
  rejected at its first segment now verifies the exact supported later target.
  At this checkpoint pointer auto-scroll could not promote a prefix; the
  later TE-E4d5 horizontal extension above adds bounded positive promotion.

  Final canonical FreeBSD debug and release rake test under owned Xvfb
  -noreset each pass **117/117 suites, 1,110 cases and 9,115/9,115
  assertions**, zero errors/diagnostics and exit 0. Both profiles also pass
  demo-build, verify-ada-sdk-interface, verify-theme-boundaries,
  verify-c-api-abi, c-smoke, ada-shared-smoke, systray-test and
  systray-acceptance-build. Before/after native source manifests match,
  including Clair 7191de24 and Cim 4d038227. Evidence:
  build/tmp/later-segment/final1/receipt.json, profile logs and manifests.
  Earlier integration logs retain fixture corrections; integration8 alone was
  debug evidence, regardless of its inherited terminal summary wording.

  Independent source/diff review passes. Aggregate requested-read accounting
  is source-reviewed with bounded rejection coverage; exact request-counter
  instrumentation was not added. The follow-on provider-geometry checkpoint
  above closes the then-uninjected zero-width/negative/extreme cases.
  No physical-input acceptance, performance
  benchmark, long soak, exhaustive concurrency or new TLC execution is claimed.
  Existing DCTR/LCBS/EBRA ownership remains unchanged.

  **Exact resume:** TE-E3j repository work is closed; this checkpoint selects no
  additional implementation unit. Existing native interaction gates remain
  pending. Provider/allocation readiness without a demonstrated progress event,
  cross-Window pending-node migration and broad lifecycle/RAII work remain
  outside this unit.

- **2026-10-04 TE-E3i first-segment horizontal viewport translation is complete.**
  The coordinate/support contract was recorded and independently reviewed before
  implementation. Shared translation now completes horizontal caret reveal
  within the already supported first shaping segment.

  One Editor-owned nonnegative logical horizontal residual positions the common
  first-segment origin at its negative. Every visible row remains its stable
  first shaping segment and uses the same residual, including short and empty
  rows. A short row may therefore be clipped completely. There is no per-row
  clamping, byte-to-pixel mapping, fabricated content extent, or Scroll state.
  For residual H, Widget x = segment-local x - H; hit-test x = Widget x + H.
  Arithmetic is checked in integer logical coordinates before narrowing to
  rendering/native types. Document offsets remain unsigned 64-bit positions.

  Paragraph command origins are Widget-local. Committed-selection and LF-marker
  rectangles remain paragraph-local and are translated only by that origin.
  Composition highlight/underline span x and composition caret x remain
  paragraph-local, translated exactly once at draw/native-caret capture; their
  staged y is already Widget-local.
  Ordinary published caret x is Widget-local. Preferred vertical x and reveal
  goal x are unscrolled first-segment coordinates, obtained by inverse-transform
  from a current caret or pointer; hidden-origin measurement already supplies
  this space. Up/Down retains that goal when a short row changes placement.

  Keyboard reveal minimally changes H so the target's one-logical-unit caret
  rectangle fits the finite viewport width. Zero-width keyboard reveal is
  unavailable and preserves semantic selection. Left/Right preserves the existing
  UTF-8/affinity and preferred-goal reset rules. For width W > 0, use W - 1
  and x - (W - 1), never an overflowing x + 1. A negative measured caret x
  cannot be revealed by nonnegative H and returns Unsupported. An unrepresentable
  pointer inverse x + H returns Invalid_Range. Any unrepresentable transformed
  presentation geometry rejects the candidate before publication. Pointer
  placement, drag selection and vertical-only drag auto-scroll preserve H;
  their captured x is inverse-mapped. The later TE-E4d5 extension changes H
  only for horizontal edge intent.
  TE-E3i did not add wheel or drag auto-scroll; TE-E2c below owns horizontal wheel.

  Width and H qualify the existing request/publication authority at capture,
  deferred selection/composition seed capture, navigation/reveal measurement and
  final publication. Width-only arrange invalidates incompatible presentation
  and caret/reveal work. Pure vertical navigation, explicit vertical-anchor
  staging and resize preserve the numerical H; newly shaped geometry uses current
  source/style authority. Existing generations fence competing same-size
  publications; there is no new generation allocator.

  A non-extending keyboard move whose H is unchanged keeps the current bounded
  direct-caret path. When H changes, it uses the existing full viewport publisher,
  avoiding a second paragraph-generation recertification path. The complete
  viewport, semantic selection, selected geometry, caret and H publish together
  under the existing revision-capacity
  preflight. Private candidate geometry stays in its documented coordinate space
  until the final transform is known. A failed, stale, resource-limited or
  unsupported candidate leaves committed H, selection and preferred goal intact.
  No draw or Cim geometry path performs source reads or Layout construction.
  Existing staging, Session, paragraph, text and span bounds are unchanged.

  Later-segment targets settle without publication. Their cross-row geometric
  placement still needs an explicit policy: independently shaped segment ordinal
  or byte displacement does not determine pixel origin. Defining entering rows,
  adjacent segments/gaps, zero-advance segments and boundary affinity is a later
  gate; full long-line scrolling or whole-line BiDi equivalence is not claimed.
  No new owner, queue, pool, public API, Protocol or formal model is required.

  Deterministic coverage adds multi-row short/empty-line translation, exact
  UTF-8 and real Skia BiDi hit round trips, selected-paragraph/LF-marker origin,
  composition highlight/underline/caret and shared native-caret capture,
  long-short-long preferred-x recovery, width-only admission/staging races and
  competing same-size publication. Existing stale/failure/pressure/teardown and
  unsupported-segment fixtures now include nonzero H; unresolved composition
  seeds reject width/H mismatch. Coord-limit pointer input, width zero/one and
  4 GiB/4 TiB offsets are covered without widening any resource bound.

  Final canonical FreeBSD debug and release `rake test` under owned Xvfb
  `-noreset` each pass **117/117 suites, 1,104 cases and 9,039/9,039
  assertions**, zero errors/diagnostics and exit 0. Both profiles also pass
  `demo-build verify-ada-sdk-interface verify-theme-boundaries verify-c-api-abi
  c-smoke ada-shared-smoke systray-test systray-acceptance-build`.
  Before/after native source manifests match across profiles, including Clair
  `674b6546` and Cim `4d038227`. Evidence:
  `build/tmp/horizontal-placement/final1/receipt.json`, both profile logs and
  manifests there. The red canonical regression is in `horizontal-placement/red/`.
  Intermediate runs retain the corrected wide-fixture expectation and
  warning-as-error evidence. Native-caret assertions exercise the shared capture
  path, not an additional foreign Cim callback. No physical-input acceptance,
  negative/extreme provider-geometry injection, long soak, exhaustive
  concurrency, performance benchmark or new TLC execution is claimed.

  **Historical TE-E3i assessment, superseded by the TE-E3j checkpoint above.**
  Exact shared displacement requires measured prefix discovery, whose cold-entry
  latency is not bounded by resumable quanta. Complete viewport coverage can also
  exceed the existing paragraph/text/span caps. A next implementation therefore
  needs explicit progress/publication, capacity-overflow, ink/clipping, row-height
  and seam-affinity contracts; byte ordinal does not determine pixel origin.
  No further human-independent implementation unit has been selected under
  TE-A3/TE-PC4. Provider/allocation readiness without a demonstrated progress event,
  cross-Window pending-node migration, physical acceptance and broad
  lifecycle/RAII work remain outside this unit.

- **2026-10-04 TE-E3h bounded hidden-origin Left/Right recovery is complete.**
  After wheel or height restaging hides derived caret geometry, the existing
  Caret_Work captures the exact semantic focus and resolves one adjacent UTF-8
  scalar off LCBS. Origin and neighbor validation use at most five existing
  eight-byte boundary probes. The same resumable reverse discovery locates the
  target line; exact-offset staging publishes viewport, caret and selection
  together. Shift retains the captured anchor, ordinary movement collapses to
  the new focus, and successful horizontal publication resets preferred vertical
  x. Existing input, source, focus, boundary, viewport and visual provenance
  remain required through publication.

  Only targets represented by the first shaping segment are supported. An
  origin just outside it may move inward onto its inclusive, UTF-8-adjusted
  endpoint. A proven no-LF suffix longer than the segment ceiling terminates
  discovery without scanning the remaining arbitrarily long prefix. Fragmented
  reads may continue within that bound. An unsupported or discarded stage
  preserves committed state and creates no automatic retry. This introduces no
  new owner, field, queue, pool, public API, Protocol or model.

  Deterministic coverage includes wheel/height hiding, plain and Shift movement,
  reversal and noncollapsed focus, two-/three-/four-byte scalars, LF/CRLF, empty
  and final lines, BOF/EOF, 4 GiB/4 TiB offsets, corrected 64 KiB endpoints and
  no-LF rejection near 4 TiB. A fragmented first-segment fixture proves actual
  multi-quantum discovery, unrelated progress under full Session admission,
  100 rejected repeat keys and exact retained-anchor publication. Initial
  admission and all-ten-stage pressure settle without a stuck input barrier.
  Queued/final-stage stale and failure matrices cover source/input/focus,
  pointer, viewport/height, Theme/factory, read/allocation failure and revision
  exhaustion; shutdown/destruction and preferred-x reset are also checked.
  Existing boundary/text-scale and one-attempt cleanup regressions remain in
  the full suite rather than being claimed as new paused horizontal tests.

  Final canonical FreeBSD debug and release `rake test` under owned Xvfb
  `-noreset` each pass **117/117 suites, 1,099 cases and 8,694/8,694
  assertions**, zero errors/diagnostics and exit 0. Both profiles also pass
  `demo-build verify-ada-sdk-interface verify-theme-boundaries verify-c-api-abi
  c-smoke ada-shared-smoke systray-test systray-acceptance-build`.
  Before/after native source manifests match across profiles, including Clair
  `674b6546` and Cim `4d038227`. Evidence:
  `build/tmp/hidden-horizontal/final1/receipt.json`, both profile logs and
  manifests there. The initial red regression is in `hidden-horizontal/red/`;
  the expanded fixture was corrected to distinguish issued request generation
  from committed publication before the final runs. Independent source/test/
  evidence review and diff checks pass. No native physical-input acceptance,
  long soak, exhaustive concurrency or new TLC execution is claimed.

  The subsequent TE-E3i checkpoint above closes first-segment horizontal
  translation and owns the current placement resume. This earlier checkpoint
  provided only hidden-origin recovery.

- **2026-10-04 TE-E4 native Shift-click ingress is complete.**
  Mouse-button events now carry the existing immutable modifier observation.
  Known-active Shift extends the captured semantic anchor through the existing
  qualified Caret_Work and drag path; later modifier changes cannot reinterpret
  the admitted press. Unknown/inactive Shift retains ordinary placement, and
  other modifiers add no separate click meaning. The backend provenance and
  source limits are owned by `key-modifier-input-contract.md`; pointer lifetime
  and anchor rules remain in `../widget-lifecycle.md`.
  Button values are 64 bytes and the Event envelope remains 128 bytes, so fixed
  event queue/staging storage does not grow. Wayland adds only validity metadata
  to its existing XKB owner. No new model identity, C accessor, Protocol/model,
  task, queue or retained modifier tracker is introduced.

  FreeBSD deterministic coverage checks the XCB button translator and retained
  pressure replay; Wayland/DRM C-to-Ada callback arguments, copied observations,
  unavailable/lost state and both button directions; and delayed native-state
  replacement after staging. Editor coverage includes modifier knownness and
  mixed/model-only facts, stable/reversed/collapsed and hidden anchors at 4 TiB,
  delayed event mutation, 2,001 coalesced motions under saturation, normal release,
  cancellation, Input_Reset, focus turnover, replacement, allocation failure and
  routed vertical auto-scroll. Existing generic admission-marker, source/boundary,
  destruction and failure-atomicity regressions are reused rather than claimed
  as newly paused Shift-specific interleavings. Cocoa/Windows changes are
  source-reviewed only on this host; Cocoa has a maintained event-flags test for
  its next native run. Xvfb and callback probes do not establish physical
  Shift-click, compositor/device acceptance, exhaustive concurrency or a long soak.

  Final canonical FreeBSD debug and release `rake test` under owned Xvfb
  `-noreset` each pass **117/117 suites, 1,097 cases and 8,380/8,380
  assertions**, zero errors/diagnostics and exit 0. Both profiles also pass
  `demo-build verify-ada-sdk-interface verify-theme-boundaries verify-c-api-abi
  c-smoke ada-shared-smoke systray-test systray-acceptance-build`.
  Before/after native source manifests agree, including Clair `674b6546` and
  Cim `4d038227`. Evidence: `build/tmp/native-shift-click/final2/receipt.json`,
  both profile logs and manifests there. The earlier `final1` attempt stopped
  before tests on a DRM operator-visibility compile omission, repaired before
  the final runs. The Testing Policy's stale direct-binary path now references
  the canonical Build System entry point. Existing DCTR/LCBS/EBRA contracts are
  reused; no model change or TLC run is claimed.

  The subsequent TE-E3h checkpoint above closes the bounded hidden-origin
  Left/Right follow-on and owns the current horizontal-placement resume.

- **2026-10-04 TE-E4 bounded composition admission recovery is complete.**
  Active composition now shares the existing selection-recovery path through
  both Session admission and all-ten-stage pressure. A stage-null seed carries
  only scalar unresolved intent; an actual existing slot captures composition
  under exact current semantic, boundary and visual authority. Mixed replacement,
  claim and slot return preserve one reservation and its original Window owner.
  The current capture and lifecycle contracts are owned by
  `../architecture/runtime-model.md` and `../widget-lifecycle.md`.
  No new owner, queue, pool, public API, Protocol or model is introduced.

  Deterministic coverage includes initial reservation, offer/reuse, claimed
  reserve/requeue, actual slot-return and registration gaps, all mixed
  committed/composition replacements, active emitters and already-ready opportunities,
  source/input/focus/boundary/visual staleness, terminal retain saturation after
  reference capacity is restored, and original-Window/cross-Session lifetime.
  Factory and Theme changes during viewport staging reject stale publication.
  Existing one-attempt consuming/non-consuming release and independent cleanup
  probes remain active. The exact pre-stage reanchor and live text-scale
  interleavings are source-reviewed rather than separately paused tests;
  this is not exhaustive concurrency verification, actual mutex-corruption
  recovery or long-duration performance measurement.

  Final FreeBSD debug and release canonical `rake test` under owned Xvfb
  `-noreset` each pass **117/117 suites, 1,094 cases and 8,165/8,165
  assertions**, zero errors/diagnostics and exit 0. Both profiles also pass
  `demo-build verify-ada-sdk-interface verify-theme-boundaries verify-c-api-abi
  c-smoke ada-shared-smoke systray-test systray-acceptance-build`.
  Before/after native source manifests agree for both profiles, including Clair
  `674b6546` and Cim `4d038227`; receipts retain actual working-input and
  executable hashes. Evidence: `build/tmp/full-stage-composition/final1/receipt.json`,
  both profile gate logs and source manifests in that directory. The preceding
  development debug run separately passed 1,094 cases and 8,084 assertions.
  Independent production/test review and diff checks pass. Existing
  DCTR/LCBS/EBRA contracts are reused; no model change or TLC execution is claimed.

  The maintainer separately confirmed mouse-driven text selection and
  keyboard-arrow text selection on 2026-10-04. That evidence remains scoped to
  those interactions; the other native acceptance gates remain open.

- **2026-10-01 TE-E interactive completion reactivated.** Completed TE-A/B/C/D
  and TE-PC phases establish the document, viewport, input-transaction, and
  lifetime foundations; they do not complete every minimum Widget interaction.
  The reactivation audit identified no Text_Editor wheel handler, arrows confined
  to published segments/lines, and no ordinary Shift/drag selection or committed
  selection painting. TE-E2 closes vertical wheel ingress and TE-E4b below closes
  bounded committed-selection painting. TE-E4c closes bounded Shift-arrow
  extension; pointing extension and broader navigation remain open. These
  are existing TE-A3/TE-C4 follow-ons, not a dependency
  on macOS physical acceptance. The proportional whole-document scrollbar remains
  explicitly deferred.
- **TE-E1 prerequisite is complete:** fair resumable work in the existing Session executor lets
  undiscovered long lines yield bounded quanta without losing accepted work
  under saturation. One allocation/admission survives FIFO tail handoff; shutdown
  cancels continuations, and failed cancellation retains exact ownership. The
  normative bounds and failure rules are owned by
  `../architecture/runtime-model.md`; no second pool/queue/task is introduced.
  Debug/release warning-as-error `rake test-build` pass. Both isolated Xvfb
  regressions pass **114/114 suites, 947 cases, 5,384/5,384 assertions**, zero
  errors and diagnostic failures. Four new deterministic scenarios cover 10,000
  quanta, saturated FIFO progress, shutdown, and cancellation-failure quarantine.
  Logs: `build/tmp/text-editor-continuation-{debug,release}-20261001.log` and
  the matching build logs. No macOS/FreeBSD execution or native wheel acceptance
  is claimed. Debug demo build, Ada SDK/Theme boundary checks, C ABI verification,
  and static/shared C smoke also pass. Independent source/test review and
  `git diff --check` pass. This is a prerequisite, not wheel support.
- **TE-E2a line-unit vertical wheel is complete.** Text_Editor now admits
  `Scroll_Lines` vertical input through its Widget callback into the existing
  Session executor. Each Widget has at most one active wheel request and one
  checked signed line aggregate; retiring allocations remain covered by the
  Session-wide admission bound. Same-direction input may coalesce only
  while the exact original viewport request/publication remains current;
  opposite-direction input, aggregate overflow, generation exhaustion, initial
  Session saturation, reservation in progress, and the unadopted staging
  interval reject without replacing previously accepted intent. There is no
  per-event allocation during accepted coalescing and no second pool or queue.
  One chunk requests at most `MAX_VIEWPORT_PARAGRAPHS` nearby lines; durable
  discovery `Pending` resumes fairly without another user event. Discarded
  viewport-staging `Pending` has no resumable state and terminates explicitly
  as `Resource_Limited`, preserving the last complete viewport. Proven BOF/EOF
  consumes the remaining same-direction aggregate in bounded work.
  Navigation carries its exact wheel owner generation; publication returns its
  precise token under LCBS, and completion checks both current request and
  publication before adopting it. Document, geometry, factory, Theme and
  lifecycle changes retire stale work. Session shutdown cancels remaining
  discovery and drains the retained Widget hold.
  TE-E2a introduced vertical line-unit support; TE-E2b below adds logical
  distance. Horizontal input was outside TE-E2a/b; TE-E2c below owns it. Pointer wheel does not
  require or acquire keyboard focus. The deterministic callback regression is
  classwide Widget dispatch, not physical backend-delivered wheel acceptance.
  Final Linux debug/release warning-as-error `rake test-build` and isolated
  Xvfb regressions pass **114/114 suites, 955 cases, 5,423/5,423 assertions**,
  zero errors and diagnostic failures. Eight new scenarios cover callback
  dispatch, 4 GiB/4 TiB offsets, 1,001 accepted coalesced inputs, overflow and
  reversal rejection, saturated unrelated-worker progress, more than twenty
  discovery quanta from one input, newer unpublished requests, source/geometry/
  Theme/factory invalidation, BOF/EOF, nonresumable staging budgets, destruction
  and Session shutdown. The initial callback test failed before implementation
  with the expected missing-navigation assertion. Logs:
  `build/tmp/text-editor-wheel-red-20261001.log`,
  `build/tmp/text-editor-wheel-final-{debug,release}-20261001.log`, and matching
  final build logs. Independent production/test review and full diff review pass.
  Ada SDK/Theme boundary checks, C ABI verification and static/shared C smoke
  pass (`build/tmp/text-editor-wheel-sdk-checks-20261001.log`). The debug demo
  compiled and linked, but an accidental `rake demo` launch without Xvfb failed
  at X server connection before interactive validation; its log is
  `build/tmp/text-editor-wheel-boundaries-c-sdk-20261001.log`. No native wheel
  acceptance or macOS/FreeBSD execution is claimed.
- **TE-E2b shared measurement prerequisite is complete.** The existing bounded
  document-line layout operation now has one internal helper, used by viewport
  staging and ready for unpublished distance-target measurement. Its caller owns
  the provider lease and an aliased layout slot, preserving cleanup visibility
  if configuration or measurement raises. A deterministic injected compute
  failure verifies one allocation/one destruction, zero leaked provider/layout
  ownership, successful retry, and balanced final paragraph resources.
  Debug/release warning-as-error test-build and isolated Xvfb regressions pass
  **114/114 suites, 956 cases, 5,426/5,426 assertions**, zero errors and
  diagnostic failures. Logs:
  `build/tmp/text-editor-distance-helper-final-{debug,release}-20261001.log`
  and matching build logs. Independent review and full diff checks pass.
  This prerequisite does not add logical-distance input support.
- **TE-E2b exact vertical logical-distance input is complete.** The existing
  wheel work item accepts `Logical_Distance` as well as `Scroll_Lines`, retaining
  one same-unit, same-direction checked aggregate. Mixed units reject without
  replacing accepted work. A distance chunk is at most 256 logical units; each
  target-resolution quantum performs at most one bounded adjacent-anchor
  discovery and one new line-layout measurement. Final viewport staging retains
  its existing paragraph/byte budgets. Only scalar target/residual/discovery progress
  survives between quanta. Neighbor heights come from the same bounded no-wrap
  layout helper as viewport staging, never a fixed pixel-to-line conversion.
  The original viewport remains committed until each complete chunk target is
  resolved. BOF clamps to residual zero; EOF clamps to the terminal paragraph's
  maximum valid integral residual, height minus one.
  Factory generation, Theme revision/generation, text scale, exact LCBS boundary,
  document revision, viewport geometry and request/publication identity remain
  qualified through discovery, measurement, stage admission and completion.
  A failed measurement releases independent ownership once while preserving the
  initiating failure. Ambiguous layout destruction retains its dependent
  provider lease on the same work item; cancellation then enters the existing
  Session quarantine and closes further executor admission. Neither a returned
  error nor `Storage_Error` can silently free that retained pair or retry it.
  Private fixtures repair only explicitly injected, known non-consuming failures.
  Debug and release warning-as-error test-build pass. Final debug and the unchanged
  fresh-Xvfb release rerun pass **114/114 suites, 959 cases, 5,467/5,467 assertions**,
  zero errors/diagnostic failures. The first release run passed Text_Editor but
  failed the unrelated Display_Xcb usable-area test with `XCB_CONN_ERROR`;
  both results are retained, without suppression or a source workaround.
  Evidence: `build/tmp/text-editor-distance-final-debug-20261001.log`,
  `build/tmp/text-editor-distance-final-release-20261001.log`,
  `build/tmp/text-editor-distance-release-rerun-20261001.log`, and matching
  build logs. Deterministic tests cover unequal heights, exact/residual crossings,
  BOF/EOF, mixed-unit rejection, coalescing, long-line continuation, 4 TiB offsets,
  source/geometry/Theme/factory invalidation, three text-scale race boundaries,
  staging budgets, shutdown, ordinary measurement failure and ownership quarantine.
  Debug demo-build, Ada SDK/Theme boundaries, C ABI verification and static/shared
  C smoke pass (`build/tmp/text-editor-distance-sdk-checks-20261001.log`).
  Independent source/test review and full diff checks pass.
  Callback coverage is Widget dispatch; no physical trackpad/native wheel,
  macOS, or FreeBSD acceptance is claimed.
- **TE-E3a caret revision-exhaustion atomicity is complete.** Caret publication
  now compares the complete collapsed candidate selection under final LCBS and
  preflights input-revision capacity before changing caret, selection or cursor
  publication. A changed selection at the last revision returns `Limit_Exceeded`
  with committed state intact; an unchanged selection may still refresh derived
  geometry. The final available revision permits exactly one changed selection.
  Tests cover synchronous, asynchronous pointer and keyboard paths, a
  non-collapsed anchor with unchanged focus, and focused snapshot capture proving
  rejected async work clears its exact input-ordering barrier.
  The new regression failed on the prior source with the expected limit-outcome
  assertion. Debug/release warning-as-error test-build and isolated Xvfb runs
  pass **114/114 suites, 961 cases, 5,478/5,478 assertions**, zero errors or
  diagnostic failures. Final runs use the supported Xvfb `-noreset` option to
  keep the isolated test server alive between clients. The prior default-reset
  debug run passed Text_Editor but hit `XCB_CONN_ERROR` in Display_Xcb's invalid
  handle case; this is retained as a harness observation, not a proved cause.
  Evidence: `build/tmp/text-editor-caret-limit-red-20261001.log`,
  `build/tmp/text-editor-caret-limit-final-debug-20261001.log`,
  `build/tmp/text-editor-caret-limit-{debug,release}-noreset-20261001.log`,
  and matching build logs. Independent review and full diff checks pass.
- **TE-E3b caret focus-authority fencing is complete.** Accepted caret work
  captures focused state, input activation, revision and complete selection at
  issue time. It validates that tuple after Session admission, before staging and
  at final publication. Synchronous calls capture the same authority for their
  outside-LCBS staging; unchanged unfocused calls remain valid.
  Actual focus gain/loss retires earlier caret issue ids using the existing
  monotonic issue frontier and clears only their logical input barriers.
  Session keeps the accepted jobs and live Widget holds until they drain.
  Thus a new activation and new keyboard input do not wait for old storage I/O;
  late old completion cannot clear a newer request's barrier. The frontier also
  rejects focus round trips while the Cim closing epoch intentionally remains
  live, without closing that epoch before its synchronous provider flush.
  A stale submit-to-marker handoff admits the already Session-owned job only to
  drain; it cannot reinstall retired authority or replace a newer marker.
  Window focus reconciliation uses the existing signal-only input-readiness
  wake outside LCBS, before foreign-focus serialization. The admitted Window
  operation or Session cleanup owner keeps the event Queue alive; a raw Widget
  retain is not substituted for Session lifetime.
  The regression reproduced a newly focused activation stuck `Pending` behind
  paused old caret work before the repair. Final debug/release warning-as-error
  test-build and isolated Xvfb `-noreset` regressions pass **114/114 suites,
  964 cases, 5,523/5,523 assertions**, zero errors/diagnostic failures. Cases cover
  queued/staged pointer and keyboard work, unfocused-to-focused transitions,
  immediate new-activation readiness, first-click post-focus admission, Cim
  closing-epoch snapshot access, and submit/marker/late-completion races.
  Logs: `build/tmp/text-editor-caret-activation-red-20261001.log`,
  `build/tmp/text-editor-caret-activation-final-debug-20261001.log`,
  `build/tmp/text-editor-caret-activation-release-20261001.log`, and matching
  build logs. Readiness wake integration is source-reviewed with the existing
  `signal_if_empty` transport tests; no native Cocoa wake acceptance is claimed.
  Debug demo-build, Ada SDK/Theme boundaries, C ABI verification and static/shared
  C smoke pass (`build/tmp/text-editor-caret-activation-sdk-checks-20261001.log`).
  Independent source/test review and full diff checks pass.
- **TE-E3c preferred vertical x is complete.** Successive Up/Down operations
  retain the original visual x through short lines and direction reversals.
  The existing layout hit-test resolves that goal; byte counts are not used as
  visual columns. One bounded Editor-owned scalar/provenance record accompanies
  the semantic selection without creating another logical caret or position.
  Exact document/input revisions, factory/Theme generations, Theme revision,
  text scale and LCBS boundary qualify reuse. Goal publication shares the final
  caret/selection commit and revision-capacity preflight. Failed, stale or
  unavailable movements preserve the previous goal; successful pointer and
  horizontal movement reset it, including a same-selection pointer refresh.
  Focus transitions and committed selection/text transactions clear it, as do
  factory/Theme invalidation. Pure wheel/viewport-height restaging preserves the
  goal while still invalidating derived caret geometry.
  The initial regression reproduced lost x on direction reversal through a short
  line. Final Linux debug/release warning-as-error builds and isolated Xvfb
  `-noreset` regressions pass **114/114 suites, 966 cases, 5,589/5,589 assertions**,
  zero errors/diagnostic failures. Tests cover both vertical directions, Left/
  Right/pointer resets, unavailable horizontal edges, failed shaping, focus/
  Theme/factory/scale/document/selection changes, wheel and height preservation,
  revision exhaustion and stale publication. Evidence:
  `build/tmp/text-editor-caret-goal-red-20261001.log`,
  `build/tmp/text-editor-caret-goal-final-{debug,release}-20261001.log` and
  matching build logs. Debug demo-build, Ada SDK/Theme boundaries, C ABI and
  static/shared C smoke pass
  (`build/tmp/text-editor-caret-goal-sdk-checks-20261001.log`).
  Independent source/test review and full diff checks pass.
  TE-E3e below adds atomic reveal for a valid caret crossing a viewport edge.
  Preserving the goal alone does not restore hidden caret geometry after wheel
  scrolling or complete horizontal long-line navigation.

- **TE-E3d durable staging ownership and quiescent teardown are complete.**
  Viewport/caret staging previously retried failed Layout destruction, could
  release the supplying Provider despite ambiguous Layout ownership, and could
  classify destructive `Storage_Error` as allocation pressure. Ten fixed inline
  Editor-owned slots now retain exact staging ownership across exceptional
  returns, preserving concurrent supersession without per-stage owner allocation.
  Saturation rejects before changing accepted request/publication authority.
  One-attempt cleanup preserves first-cause and cleanup diagnostics separately;
  uncertain slots retain their Widget barrier and supplying resources, close
  staging admission, and prevent finalization. Post-commit cleanup failure
  remains a core failure with the committed publication accurately retained.
  The shared Widget/Window child step now preserves the exact detached child
  across incomplete destruction. Only an installed exact-claim progress waiter
  parks Window cleanup; generic busy finalizers remain retryable. Parked entries
  stay outstanding for shutdown without rearming the event loop. Early/late
  completion, duplicate/stale claims and the final notifier's Session lifetime
  use the existing Registry entry, cleanup claim id, queue and terminal-operation
  gate. There is no new queue, polling task or generation domain.
  Final Linux debug/release warning-as-error builds and isolated Xvfb
  `-noreset` regressions pass **114/114 suites, 973 cases, 5,683/5,683 assertions**,
  zero errors/diagnostic failures. Tests include ten-slot saturation, concurrent
  supersession, status/exception destruction and Provider-release faults,
  first-cause retention, nested/reparented two-stage Window teardown, early/late
  and stale/duplicate notifications, busy finalizers, claim replacement during
  nested proof propagation, and Closing-session continuation. Isolated subprocess
  probes verify terminal Registry quarantine
  keeps the Layout, Provider and Runtime alive without destructive retries.
  Evidence: `build/tmp/text-editor-stage-final2-{debug,release}-20261001.log`
  and matching build logs. Early completion may leave cleanup runnable or
  already complete it within Window.destroy's remaining maintenance budget.
  Debug demo-build, Ada SDK/Theme boundaries, C ABI verification and static/shared
  C smoke pass (`build/tmp/text-editor-stage-final2-sdk-checks-20261001.log`).
  Independent source/test review and full diff checks pass.
  TE-E3e below uses this prerequisite for atomic viewport/caret/input-selection
  reveal. Neither staging ownership nor the interaction completes a native
  acceptance gate.

- **TE-E3e atomic Up/Down viewport-edge reveal is complete.** An unmodified
  vertical key from the first/last published logical line resolves the adjacent
  line through the existing Session continuation owner. Each discovery quantum
  reads at most the Document bound and retains one scalar cursor plus the exact
  Document Hold; it does not restart a long scan or add a queue, task, scheduler,
  persistent logical caret or generation domain. The target line is placed at
  the viewport top with zero residual. BOF/known EOF reject before admission;
  a trailing LF exposes its one final empty line.
  The first target Layout prepares the preferred-x caret before its existing
  staging slot retires the Layout. One LCBS commit preflights input revision
  capacity and publishes paragraph resources, viewport, caret, collapsed
  selection and preferred-x provenance. Exact admission-time input/focus,
  document, request/publication, factory/Theme/scale and boundary authority are
  checked before work and again before publication. A newer unpublished viewport
  request or same-selection pointer refresh supersedes the old reveal.
  Failed allocation/read, stale authority, saturation and exhausted revisions
  preserve the committed state. Unknown cleanup failure retains the existing
  staging or Work owner; cancellation retires each owned dependency once.
  Preferred x beyond a truncated shaping segment is not silently clamped:
  only a bounded LF/EOF proof permits clamping. A viewport candidate discarded
  at its own finite staging budget terminates without repeated rescanning.
  Source I/O and Layout work remain outside input dispatch and LCBS. Successful
  publication refreshes the existing surrounding-text cache path.
  Final Linux debug/release warning-as-error builds and isolated Xvfb
  `-noreset` runs pass **114/114 suites, 979 cases, 5,857/5,857 assertions**,
  zero errors/diagnostic failures. The first regression reproduced rejected
  Down at the viewport edge. Tests cover both directions, preferred-x reversals,
  BOF/EOF and the final empty line, UTF-8 and unequal heights, exact 4 GiB/4 TiB
  offsets, twenty-plus bounded long-line discovery quanta, saturated admission,
  repeated-key/newer-pointer rejection, queued/staged authority races, read/
  allocation failure, revision exhaustion, truncated-segment rejection,
  discarded staging budgets, destruction and in-discovery Session cancellation.
  Evidence: `build/tmp/text-editor-reveal-red-20261001.log`,
  `build/tmp/text-editor-reveal-final-{debug,release}-20261001.log` and
  matching build logs. Debug demo-build, Ada SDK/Theme boundaries, C ABI and
  static/shared C smoke pass
  (`build/tmp/text-editor-reveal-sdk-checks-20261001.log`).
  Independent source/test review and full diff checks pass.
  Native device/IME acceptance remains separate.
  TE-E3f below recovers the hidden semantic origin after wheel restaging.
  Horizontal scalar/segment crossing and selection extension/painting remain
  subsequent TE-E work.

- **TE-E3f hidden semantic caret recovery is complete within the bounded origin
  contract.** Up/Down after wheel or height restaging starts from the captured input selection's focus offset,
  including a non-collapsed selection. Bounded reverse discovery finds its
  containing logical line. The existing Caret_Work then reuses a compatible
  preferred x or measures canonical Downstream geometry at the semantic focus
  through one of the existing ten staging slots, yields, discovers the adjacent
  line, and uses TE-E3e's atomic publisher. Offset-only Selection does not retain
  a discarded pointer's bidi affinity; this fallback does not claim to restore
  that former visual caret. Intermediate line anchors and recovered x remain
  Work-local scalar progress; the input selection stays the sole persistent semantic position.
  No whole-line materialization, extra executor or persistent Layout owner is
  introduced. Source I/O and measurement remain outside LCBS.
  Hidden selection authority must still be bound to the captured document
  revision at admission, each phase/measurement and final publication. Successful
  viewport restaging after an external document edit does not authorize
  reinterpreting an old selection in new content. Exact UTF-8 boundaries,
  factory/Theme/scale, viewport/request, input/focus and lifecycle authority are
  preserved. Missing origin geometry is never replaced by the viewport top or
  a fabricated x. If the origin exceeds the supported first shaping segment and
  no compatible preferred x exists, the request settles without publication.
  BOF/EOF no-ops settle their input barriers without inventing another line.
  Origin Layout cleanup uses the existing one-attempt slot quarantine, retaining
  its supplying Provider and Widget/Runtime lifetime on ambiguous destruction.
  Final Linux debug/release warning-as-error builds and isolated Xvfb
  `-noreset` runs pass **114/114 suites, 982 cases, 5,932/5,932 assertions**,
  zero errors/diagnostic failures. The red regression reproduced rejected
  keyboard navigation after wheel invalidated the caret. Coverage includes
  recovered and retained x through short lines, UTF-8/LF/EOF origins,
  non-collapsed selection focus, multi-quantum far-origin rejection, stale input/
  document binding after external edit/restaging, queued/staged supersession,
  allocation/read failure, revision exhaustion, 4 GiB/4 TiB offsets, destruction
  and Session cancellation. An isolated measurement-destruction probe verifies
  terminal Window/Registry quarantine retains exact Layout/Provider/Runtime
  ownership without retries. Evidence:
  `build/tmp/text-editor-hidden-origin-red-20261001.log`,
  `build/tmp/text-editor-hidden-origin-final-{debug,release}-20261001.log` and
  matching build logs. Debug demo-build, Ada SDK/Theme boundaries, C ABI and
  static/shared C smoke pass
  (`build/tmp/text-editor-hidden-origin-sdk-checks-20261001.log`).
  Independent source/test review and full diff checks pass.
  Native device/IME acceptance remains separate.
  TE-E3g below adds exact-offset Left/Right reveal across logical LF boundaries
  within the first-segment bound. Long-line horizontal reveal additionally needs
  an explicit segment-local viewport placement/translation contract, including
  other visible lines and drawing/hit-test/Cim coordinate mapping. Far horizontal
  origin measurement and original bidi-affinity recovery are not claimed here.

- **TE-E3g exact-offset LF crossing is complete within the first-segment bound.**
  Left at the first visible logical-line start and Right at the last visible line end now use the existing
  Caret_Work owner and atomic reveal publisher. A revision-validated one-byte
  read proves the actual LF before crossing; a bounded shaping boundary alone
  never certifies EOL. Left keeps the exact target byte before the delimiter
  while bounded reverse discovery resolves its logical line. Right targets the
  first byte after the proven LF, including an empty final line. The target
  Layout checks scalar boundary and segment containment, then uses exact range
  geometry rather than preferred-x hit testing.
  Publication retains existing input/focus/document/request/viewport/style and
  lifecycle fences plus revision-capacity preflight. A successful exact move
  resets preferred vertical x in the same commit; rejection and stale/failing
  work preserve committed geometry, selection and intent. Empty lines,
  multibyte scalars adjacent to LF, BOF/EOF and 64-bit offsets remain exact.
  Destination ends outside the first shaping segment settle without publishing,
  and hidden horizontal recovery remained open at this checkpoint; TE-E3h
  above later closes its first-segment subset. This slice adds no new
  queue, persistent logical position, full-line materialization or pixel-width
  estimate.
  Final Linux debug/release warning-as-error builds and isolated Xvfb
  `-noreset` runs pass **114/114 suites, 984 cases, 6,009/6,009 assertions**,
  zero errors/diagnostic failures. The red regression reproduced rejection at
  an off-viewport LF boundary. Tests cover both directions, exact UTF-8 mapping,
  empty adjacent/final lines, BOF/EOF, non-LF truncated boundaries, a long
  previous-line destination beyond the bound, 4 GiB/4 TiB offsets, retained-goal
  reset, queued/staged pointer/focus/document/style/viewport supersession,
  read/allocation failure, revision exhaustion, destruction and cancellation.
  Evidence: `build/tmp/text-editor-lf-reveal-red-20261001.log`,
  `build/tmp/text-editor-lf-reveal-final-{debug,release}-20261001.log` and matching
  build logs. Debug demo-build, Ada SDK/Theme boundaries, C ABI and static/shared
  C smoke pass (`build/tmp/text-editor-lf-reveal-sdk-checks-20261001.log`).
  Independent source/test review and full diff checks pass.
  Native acceptance remains separate.
  Current horizontal-placement and committed-selection follow-ons are owned
  by the later TE-E3/TE-E4 checkpoints above.

- **TE-E4a bounded selected-paragraph renderer prerequisite is complete.**
  Background-only highlighting cannot apply the Theme's selected foreground and
  can make text unreadable in the dark palette. The new SDK-visible
  `Draw_Selected_Paragraph` operation carries an owned bounded rectangle union
  with the existing immutable paragraph lease, background and foreground colors.
  Preflight validates resource family/index and region geometry. Skia clips the
  union and temporary layer to the viewport, paints normal text outside it, and
  paints selected foreground inside it with at most two paragraph passes.
  No paragraph replay per rectangle, retained Widget Layout, new resource owner,
  or scheduler is introduced. Color glyphs are intentionally tinted by this
  operation; opaque foreground preserves their coverage and shaping, not their
  original palette. This is an explicit extension of existing renderer SDK
  interfaces under the development-stage architecture/API mandate, not an
  expansion of the Text_Editor SDK allowlist or public C API.
  Final Linux debug/release warning-as-error Ada builds and isolated Xvfb
  `-noreset` runs pass **115/115 suites, 985 cases, 6,038/6,038 assertions**,
  zero errors/diagnostic failures. Native raster tests verify unchanged coverage,
  extents, line count, hit results and range boxes for ligatures, combining marks,
  Arabic, mixed bidi, and deterministic non-gray source glyphs. A separate
  color-emoji probe exercises native multicolor glyph tinting when the host font
  stack can actually render a color baseline; named system color-font
  availability is not a unit-test prerequisite. They verify tint policy,
  fractional/disjoint regions, translucent overlapping background union,
  foreground alpha, no normal-text antialias halo, exact/oversized region caps,
  extreme/offscreen clipping, malformed payload and resource-family rejection,
  snapshot geometry ownership, exact resource retirement, Layout destruction and
  later normal-paint state. Evidence:
  `build/tmp/paragraph-selection-final-{debug,release}-20261001.log` and matching
  build logs. Debug demo-build, Ada SDK interface/Theme boundary checks, C ABI
  verification and static/shared C smoke pass
  (`build/tmp/paragraph-selection-sdk-checks-20261001.log`).
  Independent source/test review and full diff checks pass.
  Native macOS/FreeBSD and physical-device acceptance remain separate.
  TE-E4b below completes bounded Text_Editor selection geometry publication;
  TE-E4c below adds atomic Shift-arrow selection extension.
  **2026-10-03 FreeBSD fixture hardening:** the FreeBSD unit run exposed that
  the original color-glyph assertion coupled this deterministic renderer
  regression to one externally installed family, `Noto Color Emoji`. On the
  current host FontConfig resolves that missing family to `Twitter Color Emoji`
  (SVG-in-OpenType), while the active Skia text path produces a monochrome
  baseline for that probe. This is an external font-capability difference, not a
  paragraph-selection failure: selected coverage/shape/tinting still succeeds.
  The regression now owns a deterministic colored-text source (`DejaVu Sans`
  with a non-gray foreground) so source-RGB replacement, alpha preservation, and
  selected foreground tinting are always exercised. The native emoji probe is
  retained as capability evidence and reports when no multicolor baseline is
  available rather than converting host font inventory into a false renderer
  failure. No production renderer, Provider, DCTR, LCBS, EBRA, resource-lifetime,
  or public API change is introduced. Direct warning-as-error test-project build
  passes. A FreeBSD Xvfb `-noreset` run passes **117/117 suites, 1,041 cases,
  6,628/6,628 assertions**, zero errors and zero diagnostic failures.
  `rake test-build` from Sonbal is separately blocked at the pre-existing
  user-owned Skia `build.ninja` mode `0600`; the direct project build avoids
  changing that ACL and validates the modified test source.
  Existing transaction acceptance is unchanged: Cim 3 has no asynchronous
  readiness result, and Guiyom Pending maps to Cim External_Failure. Therefore
  this work does not replace the established commit behavior with an unverified
  automatic-retry contract. TE-E4b selection-only presentation preserves valid
  text, suppresses stale highlights, and retains explicit viewport recovery after
  rejected restage admission; durable presentation retry remains open.

- **TE-E4b bounded committed-selection presentation is complete.** Accepted
  noncollapsed selection transactions request the existing asynchronous viewport
  restage. Staging captures the sole semantic input selection and exact input/
  document revisions under LCBS, then obtains clipped UTF-16 range geometry while
  the existing bounded Layout is alive outside LCBS. Reversed UTF-8 selections
  normalize only for geometry; their semantic anchor/focus pair stays unchanged.
  Empty and nonempty logical lines mark a selected LF only after a one-byte,
  revision-qualified source proof. The marker is one logical unit wide at the
  provider's upstream line-end caret; truncated non-LF segments receive no marker.
  Glyph regions and markers share one selected-paragraph union, including overlap.
  The existing 4,096-span viewport budget covers all committed-selection regions.
  Per-line indexes make draw traversal linear in published lines plus spans;
  draw performs no document reads, Layout construction, or range discovery.
  Rectangles use paragraph-local y=0 and the line origin exactly once. The Theme's
  selected foreground/background and TE-E4a color-glyph policy apply.

  Selection presentation is derived state, not another logical selection owner.
  Draw requires the captured input revision, complete anchor/focus fingerprint
  and document binding to match current authority. Collapse/replacement, a
  numeric revision collision, or a new document binding suppresses stale geometry
  while retaining valid normal text. Composition projection uses its existing
  composition-local presentation; committed-selection regions are staged only
  without projection and without an atomic collapsed-caret reveal. Provider
  failure or span-budget rejection leaves the previous publication intact.

  Existing native transaction acceptance remains unchanged. Rejected restage
  admission or later staging failure can leave the new overlay absent until
  explicit or subsequent viewport staging;
  selection-only changes retain valid text and never continue drawing an old
  selection. Explicit or subsequent viewport staging recovers presentation.
  The 2026-10-04 checkpoint above owns the current TE-E4 recovery scope and
  remaining admission limits.
  TE-E4c below adds keyboard Shift extension. Drag extension and pointer-driven
  selection auto-scroll remain separate work.
  Native macOS/FreeBSD and physical-device acceptance remain separate.

  Final Linux debug/release warning-as-error Ada builds and isolated Xvfb
  `-noreset` runs pass **115/115 suites, 988 cases, 6,062/6,062 assertions**,
  zero errors/diagnostic failures. Deterministic tests cover source/layout-free
  draw, reversed UTF-8 selection, selected empty LF, 4 GiB/4 TiB non-LF segments,
  collapse, exact input-revision collision, stale document binding, composition
  entry/retirement, 4,097-box budget rejection, provider allocation failure,
  automatic restage, saturated admission with explicit recovery, and paused
  old selection completion after a newer collapse. Evidence:
  `build/tmp/text-editor-selection-expanded-20261001.log`,
  `build/tmp/text-editor-selection-release-20261001.log` and matching build logs.
  Debug demo-build, Ada SDK interface/Theme boundary checks, C ABI verification
  and static/shared C smoke pass
  (`build/tmp/text-editor-selection-sdk-checks-20261001.log`).
  Independent source/test/documentation review and full diff checks pass.

- **TE-E4c atomic Shift-arrow selection is complete within the existing bounded
  caret-navigation domain.** Native Shift+Left/Right/Up/Down uses the existing
  admitted Caret_Work owner. The semantic selection's captured anchor remains
  fixed while only focus moves, including reversal through the anchor, LF
  crossing, vertical edge reveal and hidden vertical-origin recovery. Exact
  hit affinity and preferred vertical x survive the same layout/provenance
  boundaries as ordinary caret movement. Ctrl/Alt combinations remain outside
  this slice. TE-E3h above later closes bounded hidden horizontal recovery;
  long-line horizontal placement still requires its explicit contract.

  In-viewport movement privately resolves the endpoint with the existing bounded
  caret-layout operation, preserving the viewport anchor and vertical residual.
  That temporary Layout/provider/Document ownership settles before viewport
  staging prepares its exact target line, focus caret and selection regions.
  Earlier lines can stage the already-known candidate range. Edge reveal uses
  the existing target-line-at-top policy and resolves its visual goal on the
  first staged line. One final LCBS publisher preflights input revision capacity
  and commits the viewport, focus caret, anchor/focus pair, preferred goal and
  overlay with the actual resulting input revision. No intermediate semantic
  selection or caret is published, and no second refresh clears the new caret.

  Every Shift admission captures the existing viewport/measurement requirements,
  including an in-viewport request that needs private resolution. The existing
  origin validator runs before resolver resource acquisition and before returning
  its private endpoint; final staging revalidates the same admitted provenance.
  A queued Shift request therefore cannot adopt a newer failed viewport request
  as its basis. Focus/activation, same-position pointer input, newer viewport,
  geometry, theme, factory and document changes prevent old publication. Resource/
  span limits and input revision exhaustion preserve committed viewport, caret,
  selection, overlay and goal. Saturated admission keeps the existing explicit
  rejection behavior. Session shutdown and destruction retain the existing exact
  continuation/staging ownership and drain rules. Native transaction acceptance
  and the TE-E4b explicit presentation-recovery limitation are unchanged.

  Pointer Shift/drag selection and pointer-driven auto-scroll remain next.
  This does not add Home/End/Page navigation or proportional document scrolling.
  Native macOS/FreeBSD and physical keyboard/IME acceptance remain separate.

  Final Linux debug/release warning-as-error Ada builds and isolated Xvfb
  `-noreset` runs pass **115/115 suites, 990 cases, 6,354/6,354 assertions**,
  zero errors/diagnostic failures. Tests cover native Shift ingress, repeated/
  reversed selection, short-line preferred x, unchanged in-viewport anchor and
  nonzero residual, edge/LF movement, exact 4 GiB/4 TiB anchors and focus, hidden
  vertical origins, resolver/second-stage allocation failure, region-budget
  rejection, saturation and revision exhaustion. The expanded queued/staged
  authority matrix covers in-place, edge, hidden and LF Shift publication;
  teardown/shutdown tests cover retained Shift work and bounded continuation
  cancellation. Failure tests first establish a valid selection/overlay and
  preferred goal, and distinguish the admitted request frontier from committed
  caret state. Evidence:
  `build/tmp/text-editor-shift-final-{debug,release}-20261001.log` and matching
  build logs. Debug demo-build, Ada SDK interface/Theme boundary checks, C ABI
  verification and static/shared C smoke pass
  (`build/tmp/text-editor-shift-sdk-checks-20261001.log`).
  Independent source/test/documentation review and full diff checks pass.

- **TE-E4d1 pointer authority protocol prerequisite is complete.** The drag prerequisite audit reproduced two live defects:
  new-press capture replacement leaves the displaced leaf armed, and
  Split_Pane/Expander/Tab_View reset overrides can stop captured descendant
  cancellation. The chosen integration preserves new-press replacement and uses
  exact owner-local claims rather than changing native button semantics or adding
  a queue. `Guiyom.Protocol.Pointer_Capture` supplies the bounded Held/Closing/
  Idle/Quarantined transition model and passive observation revision; its lifetime,
  failure and exhaustion contract is owned by `../widget-lifecycle.md`.
  Native Event payloads and live Widget behavior are unchanged in this prerequisite.
  The package belongs only to the canonical SAL implementation-support closure,
  not the first-release Ada SDK allowlist or public C API.

  TE-E4d2 below owns live routing integration and restores the failing
  replacement/nested-reset reproducers as maintained regressions. The earlier
  red evidence remains in `build/tmp/pointer-capture-red-20261001.log` and
  `build/tmp/pointer-capture-nested-red-20261001.log`; the protocol-only
  prerequisite did not itself close those defects.

  Final Linux debug/release warning-as-error Ada builds and isolated Xvfb
  `-noreset` runs pass **116/116 suites, 995 cases, 6,389/6,389 assertions**,
  zero errors/diagnostic failures. Five model scenarios cover exact replacement/
  Closing, stale retirement, wrong-owner contracts, nonwrapping exhaustion,
  quarantine, idle-observation invalidation and 100,000 same-owner reuse cycles.
  The final representable Held/Closing observations settle normally and cannot
  create an irrevocable Idle observation. Evidence:
  `build/tmp/pointer-claim-final-{debug,release}-20261001.log` and matching build
  logs. Debug demo-build, Ada SDK interface/Theme boundary checks, C ABI verification
  and static/shared C smoke pass (`build/tmp/pointer-claim-sdk-checks-20261001.log`).
  Independent source/test/documentation review and full diff checks pass.

- **TE-E4d2 live pointer capture integration is complete.**
  Widget's nonvirtual pointer admission now reserves exact parent/child claims,
  keeps the published captured hold visible through Closing, and gives an
  in-flight release its own retain. Mandatory local retirement and captured-chain
  propagation no longer depend on derived reset overrides. Qualified control
  hooks recheck authority before local commits, including after synchronous
  focus callbacks. Wrong-button release and Closing motion remain observable
  without default activation or capture retirement. Disable, hide, detach,
  reparent and destruction revoke stale pointer authority.

  Native Input_Reset prepares the captured pointer chain and focused keyboard
  owner before either callback. Exact retirement tickets preserve callback-created
  replacement input and consume intersecting routes once. Combo_Box captures the
  exact old Session/Window/publication cleanup capability before callbacks.
  Its settlement remains independent of stale/exhausted notification authority,
  clears ownership before one attempt, and cannot overwrite a replacement mirror.
  A private tagged marker gives copyable Pointer_Context guaranteed by-reference
  semantics for exceptional ownership transfer. Window hover/overlay and DnD
  admission/terminal effects use exact observations and transaction generations;
  source provenance follows the captured route. Retains are cleared before a
  single release attempt, preserving the first failure without releasing a
  replacement or retrying ambiguous ownership.

  Accepted editor click work keeps request/input/document authority and a bounded
  pointer retirement frontier. Ordinary release, including the last representable
  capture epoch, preserves accepted publication. Explicit cancellation covers the
  submit-to-marker gap; rejection of a later fresh-gesture request preserves the
  earlier accepted click. Future pointing extension/reveal must carry this
  provenance through those worker branches. No new queue, task, registry, global
  state or logical selection owner is introduced. Native Event/C ABI payloads
  stay unchanged; development-stage Ada pointer overrides adopt the qualified
  primitive signatures. The normative contract is `../widget-lifecycle.md`.

  Maintained regressions cover nested replacement/reset, wrong-button release,
  Closing reentry, listener recapture, lifecycle quarantine/ownership, native
  cross-owner reset, popup replacement, overlay removal, DnD reentry and terminal
  exhaustion. A Clipboard saturation fixture now observes exact retained producer
  completion with a bounded deadline before its existing single Session delivery
  opportunity, replacing an incidental 10 ms sleep. It still asserts no callback
  delivery while saturated; no Clipboard production behavior changes.

  Linux debug/release warning-as-error builds and isolated Xvfb `-noreset`
  runs pass **116/116 suites, 1,007 cases, 6,481/6,481 assertions**, zero
  errors/diagnostic failures. Evidence:
  `build/tmp/pointer-capture-live-{debug,release}-20261001.log` and matching
  build logs. The final cleanup regressions also cover a stale old-Window popup
  capability after reparent/new publication, repeated reset at terminal pointer
  epoch, and local/settlement failure preserving the first error with exactly one
  cleanup attempt. Debug demo-build, Ada SDK interface/Theme boundary checks,
  C ABI verification and static/shared C smoke pass
  (`build/tmp/pointer-capture-live-sdk-checks-20261001.log`).
  Independent source/test/documentation review and full diff checks pass.
  These Linux/reference/Xvfb results do not replace native macOS, FreeBSD or
  physical pointing/IME acceptance.

  **Focus integration: TE-E4d3.** TE-E4d3a closes synchronous ownership
  defects; TE-E4d3b integrates atomic preparation and off-LCBS delivery.
  TE-E4d3c closes provider-starting ownership; its completed checkpoint below
  resumes drag selection/auto-scroll. Long-line horizontal placement, durable
  selection presentation retry and admission-pressure recovery remain open.
  Native/operator gates stay separate. The common contract is
  `../protocol/transition-protocol.md`.

- **TE-E4d3a synchronous focus transition safety is complete.**
  The drag/focus prerequisite audit reproduced Focus_Out restoring A while outer
  A-to-B delivery later cleared A's focus flags. The old implementation also
  borrowed B only through mutable Context.current, could deliver stale B Focus_In
  after reentrant B-to-C replacement, and continued superseded listeners.

  Focus.Context is now non-copyable. A bounded caller-local limited ticket owns
  the exact old hold and a separate destination delivery hold. The existing
  Context generation/current target qualifies each default action and listener
  continuation. Old presentation fallback cannot erase restored focus. Failed
  non-null destination admission preserves prior focus/generation. Notification
  failures keep the first error while settling the still-current destination and
  every independent hold. Terminal generation permits explicit clear without
  wrapping or readmitting a non-null target. No queue, task, manager or additional
  focus authority is introduced.

  Seven deterministic cases cover restoration, third-target redirection,
  superseded Focus_In listeners, destination destruction after supersession,
  retained-destroyed target rejection, final-generation clear/no revival, and
  distinct old/new notification failures with exact hold counts. The initial
  failing evidence is `build/tmp/focus-transition-red-20261001.log`.
  The lifecycle contract is `../widget-lifecycle.md`.

  Linux debug/release warning-as-error builds and isolated Xvfb `-noreset`
  runs pass **117/117 suites, 1,014 cases, 6,501/6,501 assertions**, zero
  errors/diagnostic failures. Evidence:
  `build/tmp/focus-transition-{debug,release}-20261001.log` and matching
  build logs. Debug demo-build, Ada SDK interface/Theme boundary checks, C ABI
  verification and static/shared C smoke pass
  (`build/tmp/focus-transition-sdk-checks-20261001.log`).
  Independent source/test/lifetime review and full diff checks pass.

- **TE-E4d3b atomic focus preparation and off-LCBS delivery is complete.** Focus.Context remains the only current-target owner. A limited
  caller-owned carrier retains exact old/destination/root lifetimes and bounded
  native Event metadata. Both participants preflight before logical publication;
  mandatory flags, editor activation and input-barrier retirement commit before
  callbacks. Deferred effects and notifications run after caller leases, with
  exact Context generation, Widget receipt and boundary checks after reentry.

  Composite, pointer, structural, native activation and teardown callers share
  the carrier. Public Window focus entry rejects a pre-held Window lease.
  Teardown closes fresh focus admission before retirement. Reparenting pins
  old-parent storage under the protected link, then attempts live admission
  outside the child boundary, retaining operands across callback-visible work.
  Window's published provider hold carries its exact activation epoch; stale
  cleanup cannot deactivate a newer cross-Window activation. Closing epochs
  remain callable by synchronous Cim deactivation but cannot be reused as fresh
  logical focus. The pointer regression preserves its retired-frontier assertion
  while checking rejected closing refocus, old-work draining, exact provider
  retirement and fresh activation. Its deliberately paused work drains before
  teardown, and fixture cleanup preserves the first exception. The Session
  retryable-phase diagnostic now includes its missing separating space.

  Fixed-size secondary-failure summaries retain phase/category/saturating counts
  through independent cleanup, including the final root-release attempt. Their
  caller-owned lifetime and best-effort final off-lock reporting add no global
  owner or persistent history. Fresh carrier admission resets its prior summary.
  This does not redesign preexisting raw rootless-dispatch diagnostics or RAII.
  The normative ownership/activation contract is `../widget-lifecycle.md`.

  Deterministic regressions cover exhausted activation/receipts, foreign-boundary
  rejection, callback-time boundary availability, structural retirement, native
  metadata, cross-Window provider handoff/retry, teardown reentry, parent storage
  reclamation, and dual-failure/carrier-reuse diagnostics.

  Linux warning-as-error debug/release builds and isolated Xvfb `-noreset` runs
  pass **117/117 suites, 1,039 cases, 6,558/6,558 assertions**, zero errors or
  diagnostic failures, with normal process exit. Evidence:
  `build/tmp/focus-carrier-final-{debug,release}-20261001.log`, matching build
  logs and binary/source hash manifests. Demo build, Ada SDK interface/Theme
  boundary checks, C ABI verification and static/shared C smoke also pass
  (`build/tmp/focus-carrier-final-sdk-checks-20261001.log`). Source hashes stay
  unchanged through all gates. Independent ownership/failure-model review and
  token-equivalent style verification pass. These Linux/Xvfb results do not
  replace native macOS, FreeBSD or physical pointing/IME acceptance.

- **2026-10-03 TE-E4d3c provider-starting ownership is complete.** Both
  Text_Editor and Text_Field reserve their exact activation under LCBS before
  foreign work. Window transfers its existing desired retain and publishes the
  reservation before activation, with the captured Window boundary checked at
  reservation, before provider entry and after return. Logical loss preserves
  the starting epoch, preventing detached or reentrant cross-Window refocus from
  replacing it before exact retirement. No second logical focus owner, queue,
  pool or generation domain was added.

  A reservation with no outstanding focus effect retires without Focus_Out.
  Provider entry is recorded conservatively before the foreign call. Failed
  activation preserves its primary exception while independently attempting
  retirement; failed compensation retains the exact Window publication and
  bounded secondary diagnostics. Unchanged-target retry retires that obligation
  before reserving again. Successful Focus_Out records completion before its
  fallible cursor tail, and successful context destruction clears the phase.
  The normative contract is `../widget-lifecycle.md`.

  Ten deterministic scenarios cover both editor types: paused start and logical
  refocus rejection, exact-root reservation and pre-entry abandonment, reentrant
  cross-Window movement, activation failure, and failed compensation followed by
  unchanged-target retry. The initial regression reproduced in-flight epoch
  replacement before the fix. The Editor retry fixture explicitly drains its
  independent input-window worker before counting the two focus retains.
  Its earlier failing count assertion and the expected red result remain in
  `build/tmp/provider-starting/` and
  `build/tmp/semantic-font/provider-starting-*-tests.log`.

  Final FreeBSD warning-as-error debug/release test/demo builds, Theme/SDK
  boundaries, C ABI/static/shared smoke and shared Ada consumers pass.
  Each isolated Xvfb `-noreset` run passes **117/117 suites, 1,073 cases,
  6,813/6,813 assertions**, zero errors/diagnostic failures and exit 0.
  Evidence: `build/tmp/provider-starting/final-{debug,release}-build.log`
  and `build/tmp/semantic-font/provider-starting-final-{debug,release}-tests.log`.
  Independent ownership/failure-model review and diff checks pass.

  The provider test seam pauses or fails before adapter gate acquisition; it
  does not establish after-native-effect fault injection, active-Cim-destruction
  coverage, physical IME acceptance or another platform's execution. Existing
  DCTR/LCBS/EBRA models do not model this concrete interval; no new formal-model
  execution is claimed. Broad lifecycle/RAII work remains deferred.

- **2026-10-03 TE-E4d4a pointer-qualified coordinate-selection staging is
  complete.** The existing Caret_Work and reveal requirements retain pointer
  qualification through hit resolution and the final viewport publisher.
  Coordinate extension preserves the captured semantic anchor even when prior
  derived caret geometry is hidden; keyboard geometry requirements remain
  operation-specific. Selection, caret and presentation still commit atomically.
  No new owner, queue, worker, public API or event payload is introduced.
  The normative pointer contract remains in `../widget-lifecycle.md`.

  Deterministic tests cover extension/reversal/collapse and hidden caret at
  ordinary and 4 TiB offsets; queued, hit-test, final-stage and submit-to-marker
  cancellation; ordinary and terminal-epoch release; rejected/admitted new
  gestures; unrelated programmatic work; exact newer-input/focus/viewport/
  geometry/Theme/factory/document rejection; allocation, span-budget and
  input-revision exhaustion; and matching input-barrier cleanup. The first
  debug regression reproduced the coordinate geometry defect before repair.
  Cancellation tests also preserve the existing generic retirement guards;
  they are not separate evidence that every pointer boundary previously failed.

  Final FreeBSD warning-as-error debug/release test/demo builds, Theme/SDK
  boundaries, C ABI/static/shared smoke and shared Ada consumers pass.
  Each isolated Xvfb `-noreset` run passes **117/117 suites, 1,076 cases,
  6,944/6,944 assertions**, zero errors/diagnostic failures and exit 0.
  Evidence: `build/tmp/pointer-selection/final-{debug,release}-build.log`,
  `build/tmp/semantic-font/pointer-selection-final-{debug,release}-tests.log`,
  and the source/binary hash manifest under `build/tmp/pointer-selection/`.
  Source, failure-model and diff reviews pass; no formal-model rerun is claimed.

- **2026-10-03 TE-E4d4b bounded native drag admission is complete.**
  Native press/motion ingress now uses the existing Caret_Work and semantic
  selection owner. The admitted press survives early motion; exact publication
  receipts establish its anchor, and one coalesced endpoint continues through
  bounded Session quanta. Empty-check/unlink is atomic under LCBS, and a held
  gesture retains no idle worker. A later motion re-admits only from exact
  settled provenance. No public API, event payload, scheduler or generation
  domain is added. The normative contract is `../widget-lifecycle.md`.

  Deterministic regressions drive the qualified native ingress with a 2,001-motion
  burst under Session saturation, ordinary/terminal release, reversal/collapse,
  4 TiB offsets and extreme coordinates. They cover queued/hit-test/final-stage
  cancellation, accepted/rejected replacement, failed press with no fallback
  anchor, newer input and Window destruction. Separate races cover press and
  endpoint submit-to-marker release/cancellation, motion after atomic unlink,
  old cleanup preserving a fresh input barrier, and a delayed competing marker
  unable to overwrite a newer coalesced endpoint.

  Final FreeBSD warning-as-error debug/release test/demo builds, Theme/SDK
  boundaries, C ABI/static/shared smoke and shared Ada consumers pass.
  Each isolated Xvfb `-noreset` run passes **117/117 suites, 1,079 cases,
  7,028/7,028 assertions**, zero errors/diagnostic failures and exit 0.
  Evidence: `build/tmp/native-drag/final-{debug,release}-build.log`,
  `build/tmp/semantic-font/native-drag-final-{debug,release}-tests.log`,
  and `build/tmp/native-drag/final-source-binary-hashes.json`.
  Source, failure-model and diff review pass; no formal-model execution or
  physical-device acceptance is claimed.

- **2026-10-03 TE-E4d5 bounded pointer-driven selection auto-scroll is complete.**
  The existing Window temporal scheduler and Caret_Work carry one 50 ms local
  deadline and latest point. Due work is adopted at exact publication boundaries
  during continuous motion, without a second job, queue or generation domain.
  Each step advances the viewport's first logical anchor and atomically selects
  the new visible top/bottom; BOF residual and true visible EOF are explicit.
  The normative contract remains in `../widget-lifecycle.md`.

  Deterministic regressions cover stationary/early/delayed opportunities, the
  Session-targeted Window capture route, 2,000 coalesced motions under linked
  work, Session saturation, release/reentry before logical admission, queued/
  discovery/final-stage release and cancellation, cancellation followed by an
  identical press, same-length source mutation, source shrink and geometry
  supersession. Bounds include 4 TiB offsets, UTF-8/CRLF, empty/trailing-LF
  documents, unequal heights, partially hidden BOF, multi-quantum discovery,
  paragraph and long-segment rejection, and final-selection geometry equivalence
  with the anchor before, on or after the bottom row.

  Final FreeBSD warning-as-error debug/release test/demo builds, Theme/SDK
  boundaries, C ABI/static/shared smoke and shared Ada consumers pass.
  Each isolated Xvfb `-noreset` run passes **117/117 suites, 1,082 cases,
  7,181/7,181 assertions**, zero errors/diagnostic failures and exit 0.
  Evidence: `build/tmp/selection-autoscroll/final-{debug,release}-build.log`,
  `build/tmp/semantic-font/selection-autoscroll-final-{debug,release}-tests.log`,
  and `build/tmp/selection-autoscroll/final-source-binary-hashes.json`.
  Source, failure-model, minimality and diff review pass; no formal-model
  execution or physical-device acceptance is claimed.

- **2026-10-03 TE-E4 committed-selection Session-admission recovery is complete.**
  A composition-free seed rejected by the existing executor now transfers into
  one inline Editor node owned by its exact original Window. Same-Window
  requests coalesce the latest validated seed; Visual processing claims one
  node and one real FIFO admission reservation at a time. Native transaction
  acceptance and immediate stale-overlay suppression are unchanged.
  Runtime credit/exception ownership is specified in
  `../architecture/runtime-model.md`; node lifetime and the exact scope are
  specified in `../widget-lifecycle.md`.

  Deterministic regressions cover automatic recovery and latest-value
  replacement, claimed/cleared-node races, original-owner capacity after
  reparenting, allocation failure and Window retirement, active-composition
  exclusion, and sibling progress after a failed first attempt. Executor tests
  cover non-stealable FIFO credits, independent old/new-generation frames,
  reservation-to-Visual routing at and beyond a half-range generation gap,
  pre-completion credit return, the twelve-completion-slot bound, one-time
  failure reporting, exact cleanup quarantine and terminal waiter cancellation.
  A paused retryable finalize proves that still-live admission is reopened
  atomically without admitting a competing finalize.

  Final FreeBSD warning-as-error debug/release test/demo builds, Theme/SDK
  boundaries, C ABI/static/shared smoke and shared Ada consumers pass.
  Each isolated Xvfb `-noreset` run passes **117/117 suites, 1,089 cases,
  7,265/7,265 assertions**, zero errors/diagnostic failures and exit 0.
  Evidence: `build/tmp/selection-retry/final3-debug-build.log`,
  `final-release-build.log`, `final3-debug-run.log`,
  `final-release-run.log` and `final-source-binary-hashes.json` in that directory.
  Recorded native source-input manifests match before/after both final cycles;
  Clair's concurrently modified working tree is identified by its manifest,
  not just HEAD. Existing DCTR/LCBS/EBRA models and Protocol helpers were mapped
  and reviewed; no Protocol/model additions or TLC execution are claimed.
  Physical/native acceptance and the broader lifecycle audit remain separate.

  The following staging-slot checkpoint extends this composition-free owner
  through the next concrete capacity boundary and owns the current resume.

- **2026-10-03 TE-E4 committed-selection staging-slot recovery is complete.**
  Composition-free Work reserves one of the existing ten inline staging owners
  before Session submission. The original Window node carries that reservation
  or waits for an actual return; clean completion transfers non-stealable
  capacity. The same intrusive list has an O(1) ready/waiting partition.
  An emitter fence and exact existing cleanup claim preserve original
  Window/Session lifetime across reparenting, without occupying either Session
  worker while waiting for capacity or polling. Native transaction acceptance and immediate stale-overlay suppression
  remain unchanged. The current contracts are owned by
  `../architecture/runtime-model.md` and `../widget-lifecycle.md`.

  Deterministic regressions cover both publication gaps, latest-value replacement,
  stale selection, ready siblings, non-stealable capacity, original-Window and
  cross-Session retirement/finalization, and exact retained failure ownership.
  Three process-isolated probes cover direct and admitted-Work emitter failure
  plus compound pre-admission/cleanup failure, including the original failure,
  one-shot executor failure notice, returned admission, Widget retains, Window
  lease settlement and retained Runtime. Known-settled notification failure does
  not fabricate executor quarantine; uncertain boundary ownership remains
  terminal. Diagnostic-capture failure cannot skip independent known cleanup.

  Final FreeBSD warning-as-error debug/release test/demo builds, Theme/SDK
  boundaries, C ABI/static/shared C and shared Ada consumer gates pass.
  Each isolated Xvfb `-noreset` run passes **117/117 suites, 1,091 cases,
  7,436/7,436 assertions**, zero errors/diagnostics and exit 0.
  Native Guiyom/Clair/Cim source-input manifests match before and after both
  complete cycles; Clair is recorded at `bc579701` with its actual input hash.
  Evidence: `build/tmp/staging-selection/final3-{debug,release}-{build,run}.log`,
  `final3-receipt.json` and corresponding source manifests. Earlier development
  fixture failures and dependency-changing cycles remain in the same directory
  and are not final validation evidence. Independent ownership/source/excess
  review and diff checks pass. Existing Protocol/TLA contracts were reused and
  source-mapped; no additions, model changes or TLC execution are claimed.

  The following captured-seed checkpoint completed the ownership prerequisite;
  the 2026-10-04 checkpoint above owns the subsequent bounded admission extension.

- **2026-10-03 TE-E4 pre-admission composition-restage ownership is complete.**
  Capture reserves one existing Editor staging owner before retaining composition
  or allocating Work. The seed
  holds borrowed provenance and the unique slot obligation; admitted staging
  reuses the same retained value. One-attempt release preserves exact uncertain
  identity in that slot, including unadmitted rejection and transaction-tail
  failure. Known independent cleanup continues, first and secondary failures stay
  separate, clean slot reuse clears the previous primary occurrence, and settled
  Editor ownership returns the Work allocation. Native transaction acceptance
  remained unchanged at this prerequisite checkpoint. The normative owner is
  `../architecture/runtime-model.md`.

  Deterministic regressions cover initial Work allocation pressure, full staging
  capacity, captured-seed supersession, focus retain saturation, a marker-only
  boundary-settlement fence, and ordinary accepted projection. Six isolated
  probes cover allocation, rejection, prior transaction failure, non-consuming
  and consumed composition release, admitted callback settlement, and independent
  composition cleanup after a Layout failure. They check exact inert pointer
  identity, single release attempt, separate diagnostics, independent Widget
  cleanup, returned executor capacity, Window quarantine and retained Runtime.
  The boundary fixture tests a synthetic carrier marker, not actual mutex-release
  corruption or a broader lifecycle audit.

  Final FreeBSD debug and release Xvfb runs each pass **117 suites, 1,093 cases
  and 7,508 assertions**, with zero failures/errors/diagnostics and exit 0.
  Both profiles pass `rake test-build demo-build verify-ada-sdk-interface
  verify-theme-boundaries verify-c-api-abi c-smoke ada-shared-smoke systray-test
  systray-acceptance-build`. All six before/after-build/after-test native
  Guiyom/Clair/Cim source manifests agree, including the same-slot diagnostic
  reuse regression. Evidence: `build/tmp/composition-seed/final10-receipt.json`,
  `final10-{debug,release}-{build,run}.log`, their source manifests, and
  `build/tmp/semantic-font/composition-seed-final10-{debug,release}-tests.log`.
  Earlier development failures and dependency-changing cycles remain preserved
  and are not final acceptance evidence. Existing DCTR/LCBS/EBRA contracts were
  reused; no Protocol/model additions or TLC execution are claimed.

  The intervening stable Clair snapshot renamed the `Clair.IO` output formals
  to `bytes_read` and `bytes_written`. Six named actuals in the eventfd/Darwin
  Wakeup bodies and the eventfd test are migrated without changing byte-count,
  EAGAIN or EOF handling. Empty-eventfd tests also assert the required zero count
  on would-block. The `final5` compile failure and `final6` passing debug
  build/run preserve the development evidence; the final matching-input
  `final10` cycles validate the native consumer migration. Darwin is
  source-contract-reviewed only; no native macOS run is claimed. The separate
  `Clair.System_Tray` namespace and output-path compatibility results are owned
  by the [System Tray checkpoint](system-tray.md).

  The earlier release cycle also exposed a deterministic-fixture gap in existing
  selection auto-scroll coverage: a real 50 ms deadline could legitimately admit
  an additional step during publication. The explicit-step fixture now uses its
  existing off-LCBS caret gate to postpone only armed deadlines within Session's
  one-second bound; EOF disarming, same-direction preservation and early wakes
  remain asserted. Production timer behavior is unchanged. The separate
  continuous-motion/deadline race scenarios remain active.

  The 2026-10-04 checkpoint above completes already-reserved and full-stage
  composition admission recovery and owns the exact remaining resume; neither
  was enabled by this earlier capture-ownership prerequisite.

- 2026-09-28 keyboard/IME audit: unfinished asynchronous caret work now prevents
  issuing or applying stale text authority. Synchronous caret calls, rejected worker
  admission, and superseded generations retain their distinct outcomes. The current
  ordering implementation, native validation and next resume point are owned by
  [Text Input](text-input-contract.md).

Historical sections below may retain the term Typography when describing the
pre-PAR checkpoint at which that work was performed. The current backend-neutral
layout owner is `Guiyom.Text_Layout`, its factory is
`Guiyom.Text_Layout_Factory`, and the provider role is
`Guiyom.Text_Layout_Provider`; current-state statements use those names.

- Status: **TE-A, TE-B1..TE-B4, TE-C1..TE-C5, and TE-D are complete as of
  2026-09-14**. The final maintained FreeBSD X11/XCB interaction acceptance passed through
  `rake text-editor-acceptance`: a real backend-delivered click admitted caret work into the
  Session worker domain, the deliberately paused worker did not block UI dispatch, and the
  operator confirmed visible caret publication. The headless document core covers bounded
  source reads, atomic
  edits, nearby forward/backward line discovery, and bounded distinct-destination
  materialization without a full-file line index or whole-document materialization.
  Text_Editor owns one bounded multi-line viewport, bounded semantic vertical navigation,
  bounded caret placement, and asynchronous left-button admission through the existing
  Session blocking-work owner. Persistent document position remains 64-bit, file/shaping
  work stays outside LCBS and native input dispatch, and publication requires exact request/
  viewport/document/factory/Theme/lifecycle revalidation. The 4 TiB Text Editor architecture
  target is therefore complete. **TE-PC1 is complete as of 2026-09-24.** The external
  Cim 3 snapshot ABI handoff remains `5cf336e`; Guiyom now also gives Text_Editor a real
  Cim input context through the implementation-only shared `Widget.Text_Input_Cim`
  adapter. Key press/release uses canonical model-qualified mapping, V3 callbacks copy
  bounded foreign payloads into the existing `Text_Input` transaction authority,
  snapshots preserve global document mapping, generated text uses the same exact editor
  authority, and cursor publication remains detached from callback/LCBS work. Window
  logical focus remains the sole LCBS focus authority; a serialized derived projection
  performs external Cim focus transitions only after LCBS is released and revalidates the
  exact Widget activation afterward. No Text Editor-specific worker, queue, cache,
  second text owner, DCTR command family, or EBRA resource/timing path was introduced.
- 2026-09-24 TE-PC1 validation: the complete debug `guiyom_tests.gpr` graph compiles,
  binds, and links with warnings fatal. Under Xvfb, `Tests.Text_Editor` passes with both
  the Cim ingress regression and a real Window-to-Cim focus-projection regression; the
  adjacent shared-adapter consumer `Tests.Text_Field` also passes. The focus regression
  proves logical Window focus publishes and retires the exact Text Editor Cim projection
  and that later callbacks observe `Stale_Activation`. `rake verify-ada-sdk-interface`
  and `git diff --check` pass. Canonical `rake test-build` remains blocked before
  Guiyom compilation by the already documented protected Skia `args.gn` write boundary.
  A later same-day Window-retirement ordering regression and its full-run evidence are
  owned by `text-input-contract.md`; that repair preserves TE-PC1 authority and retires
  the derived Cim focus projection before the Window Widget enters `Destroying`.
- 2026-09-22 Clair String compatibility maintenance is complete. `Text_Editor` no
  longer calls the removed managed `Clair.Unicode.UTF8` overloads. It shares the
  implementation-only `Guiyom.Widget.Validated_UTF8_Storage` adapter with
  `Text_Field` for bounded staged `Unbounded_String` traversal, while Clair remains
  the validation/policy owner at String ingress. This introduces no new Text Editor
  owner, cache, task, public SDK surface, or DCTR/LCBS/EBRA mechanism. Focused Xvfb
  `Tests.Text_Field` + `Tests.Text_Editor` passes **2/2 suites, 36 cases, 265/265
  assertions**; debug/release changed production/test units compile warning-as-error,
  and the direct full debug test/demo graphs link successfully. The 4 TiB Text Editor
  architecture gate remains closed; this was a compatibility repair, not a roadmap
  reactivation.
- 2026-09-22 development-demo coverage is added without publishing the Widget.
  The main in-tree demo now has one explicitly labelled `Text Editor` page backed by
  a small repository UTF-8 sample file. It deliberately uses the implementation-only
  `Text_Document`/`Text_Editor` units through the object project while the canonical
  Ada SDK allowlist remains unchanged. The page waits for actual arranged geometry
  before the operator presses `Load / Refresh`, then exposes bounded line navigation
  and pointer-caret review through the existing APIs. Direct debug full-demo link,
  release changed-unit compilation, and Xvfb startup smoke pass. This is acceptance
  plumbing only: TE-D stays complete. The later Cim `5cf336e` snapshot handoff removes
  that external gate; native text-input publication is now the local TE-PC1 follow-on.
- 2026-09-22 demo review exposed a separate local keyboard-caret omission. The
  Widget had pointer caret admission but no `on_key_press` override, so unmodified
  arrow keys were silently inert. `Text_Editor` now routes Left/Right/Up/Down through
  the existing Session bounded blocking-work owner instead of performing document
  reads or shaping on native input dispatch. Left/Right use validated UTF-8 scalar
  boundaries; visible-line Up/Down preserve the committed visual x target; visible
  line-boundary Left/Right cross LF only when the committed segment metadata proves
  exact adjacency. At a currently unsupported viewport/segment boundary no worker is
  issued. Only one keyboard-caret request may be in flight, so slow/pathological
  storage cannot grow a repeat-key queue. No new task, worker pool, queue, cache,
  manager, DCTR command, or EBRA resource path was added. The focused
  `Tests.Text_Editor` runner passes **1/1 suite, 21 cases, 139/139 assertions**;
  debug/release production and test units compile warning-as-error, direct full debug
  test/demo graphs link, and the Xvfb demo startup smoke remains alive.
- This keyboard repair does **not** claim typing/IME integration. On 2026-09-22 the
  sibling Cim repository completed the TE-PC1 snapshot ABI at `5cf336e`, adding the
  required global `text_start` and `document_extent` fields and checked global/local
  libhangul mapping. Guiyom `Text_Field` consumes that mapping directly. The maintainer
  also reran the native development demo and confirmed visible caret movement for the
  repaired unmodified arrow-key path. The keyboard-caret bug is therefore closed at
  both deterministic and native evidence levels; typing/IME now resumes as the
  Guiyom-local TE-PC1 Text_Editor integration.
- Activation rule: do not create `Guiyom.Text_Document`, `Text_Editor`, storage
  helper packages, tasks, caches, providers, or public API until TE-A records the
  existing reusable contracts, concrete gaps, and the smallest storage/index
  choice. Audit evidence may conclude that an existing contract is sufficient;
  that is preferred over introducing a parallel mechanism.
- Final Widget name: `Guiyom.Widget.Text_Editor`.
- Minimum target: a multi-line editable text Widget backed by a separate
  headless document authority.
- 4 GiB (`2**32` bytes) is the first mandatory large-file regression boundary.
  It exposes accidental 32-bit size/offset assumptions; it is not a separate
  operating mode.
- 4 TiB (`2**42` bytes) is the architecture and validation target. It is not a
  hard cap on the internal position type.
- File/document positions and extents that can reach file size must be
  64-bit-safe. Narrowing is checked only at a genuine external/native boundary.
- Working headless package name: `Guiyom.Text_Document`. Exact child/private
  package layout is not frozen before implementation evidence exists.
- Text-document semantics remain Guiyom-owned. They do not move to Clair merely
  because they are non-GUI. Dependency-neutral Unicode primitives may still
  move to Clair under the existing project-wide backlog.
- TE-A1 existing text/editing contract audit is complete. It confirms that the
  backend-neutral `Text_Input` transaction/focus authority is reusable, while the
  `Text_Field` storage/layout implementation is intentionally small-buffer and must
  not become the Text Editor base. The detailed findings are recorded under TE-A1.
- TE-A2 Typography/visible-range audit is complete. Existing bounded-slice
  paragraph ownership is reusable, but direct neutral hit testing, truthful
  no-wrap policy, and bounded fragment shaping context are explicit prerequisites
  before Text Editor rendering.
- TE-A3 Scroll/coordinate/viewport audit is complete. Existing Scroll remains a
  finite logical-geometry contract; Text Editor instead owns 64-bit semantic
  viewport anchors plus bounded local pixel residuals, without a giant child or
  fake Scroll extent. Whole-document proportional Scroll_Bar semantics are deferred
  from the first TE-C slice rather than misrepresenting lazy document geometry.
- TE-A4 lifetime/work/file-I/O audit is complete. Headless document operations
  remain Session-independent; Widget integration can reuse the existing bounded
  Session blocking-work owner, while the storage layer needs only a private exact-
  native-path 64-bit positional file primitive. FreeBSD sparse 4 TiB seek/read was
  verified directly.
- **TE-A1..TE-A5 contract audit is complete.** The selected headless storage is a
  file-backed piece table indexed by a private deterministic order-statistic AVL tree,
  with 64-bit aggregate byte lengths, source-backed untouched spans, bounded immutable
  inserted blocks, immediate contiguous-piece coalescing, and bounded byte/span read
  plans.
- TE-B1 is complete. `Guiyom.Text_Document_Piece_Tree` now provides only the
  implementation-private source/edit span metadata index frozen by TE-A5: checked
  64-bit aggregate extent, O(log P) positional lookup, preallocated split nodes for
  recoverable allocation safety, deterministic AVL split/join/rebalance, immediate
  compatible-span coalescing, bounded-height validation, and automatic reclamation.
- TE-B2 is complete. `Guiyom.Text_Document` owns one headless control/lifetime
  boundary and the TE-B1 piece tree. One read opportunity materializes at most 1 MiB
  and at most 256 source spans, source I/O runs after structural authority is released,
  and admitted Holds retain the source across owner close. Synthetic 4 TiB fixtures and
  a real FreeBSD sparse 4 TiB positional read prove the large-offset path without
  whole-source scanning.
- TE-B3 is complete. Live edit pieces/read plans retain immutable backing through a
  private thread-safe reference count; ordered transactions validate UTF-8/ranges and
  stage sequential coordinates before allocating all edit payloads and the bounded
  piece-tree node budget. The authoritative root changes only after those recoverable
  checks succeed, then revision advances exactly once and dirty state becomes true.
- TI-H02 IME logical-commit/derived-refresh failure separation, TI-H01 maximum-budget
  LCBS staging latency, TE-PC2 through TE-PC4, TE-C1..TE-C5, and TE-D are complete. The
  maintained FreeBSD X11/XCB native interaction gate passed on 2026-09-14. The TE-PC1
  Guiyom mapping repair is complete, and the sibling Cim 3 ABI handoff is now complete
  at Cim `5cf336e`. Text_Editor native-input integration is therefore a Guiyom-local
  follow-on rather than an external blocker.

## Pre-TE-C Issue Register

These are concrete blockers discovered by TE-A against the current implementation.
They are not permission to broaden Text Editor scope or introduce parallel managers,
providers, caches, or input models. Close each at its existing owning contract.

### TE-PC1. Bounded IME/Text_Input snapshot global document mapping

- **Owner:** `Guiyom.Text_Input` snapshot contract plus the sibling Cim 3 snapshot ABI
  documented in `text-input-contract.md`.
- **Extreme-scale re-review correction — 2026-09-13:** the first Guiyom repair in
  `87581b0` made snapshot selection window-local. That is not sufficient at file scale:
  a selection may span gigabytes while one surrounding-text snapshot is capped at
  1 MiB, so both selection endpoints cannot in general fit in one bounded window. The
  local-selection decision is therefore superseded rather than carried forward.
- **Correct Guiyom semantics:** snapshot `text` is one bounded committed-text window;
  `text_start` is its global 64-bit UTF-8 byte origin; `document_extent` is the global
  committed extent; and snapshot `selection` remains in the same global coordinate
  domain as transactions. The active focus/caret must lie inside the bounded window,
  while the selection anchor may lie outside it. This preserves arbitrarily large
  selections without widening the 1 MiB text budget.
- **Bounded validation:** `snapshot_mapping_valid` performs O(1) structural checks for
  byte budget, window/document containment, selection extent, focus containment, and
  locally observable scalar boundaries without rescanning the complete snapshot.
  `snapshot_local_offset` and `snapshot_global_offset` perform checked 64-bit mapping
  without `Natural` narrowing. Successful producers remain responsible for valid UTF-8
  and global scalar-boundary construction.
- **Document-boundary authority:** `document_extent` distinguishes a true document end
  from a truncated snapshot edge. Without it, an IME cannot safely distinguish “no text
  exists after this point” from “more text exists but is outside this bounded window”.
- **Existing consumer compatibility:** `Text_Field` publishes its complete committed
  buffer with `text_start = 0` and `document_extent = text length`, so its previously
  accepted behavior remains exact. Windows IMM32 consumes the already-global selection
  directly and requires a valid snapshot mapping before caching native text authority.
- **Failure visibility:** successful-but-malformed native snapshots and internal native
  text callback `Program_Error` are no longer collapsed into ordinary “not accepted”.
  The common Display boundary clears the returned authority and publishes sticky
  `CONTRACT_VIOLATION`; unexpected callback exceptions publish `INTERNAL_ERROR`. The
  foreign callback still does not unwind. `Storage_Error` remains a recoverable resource
  rejection rather than being misclassified as an internal contract defect.
- **Cim handoff complete — 2026-09-22:** sibling Cim commit `5cf336e` adds
  64-bit `text_start` and `document_extent` to the Ada/native `CimTextSnapshot`
  representation while keeping committed selection global. Follow-up `4d4b836`
  explicitly makes the bounded window presentation-neutral and removes the libhangul
  adapter restriction that unnecessarily localized the selection anchor. The V3 path
  validates focus containment, maps bounded surrounding work from global to local
  coordinates with checked arithmetic, and maps delete-surround ranges back to global
  transaction offsets. An anchor outside the bounded window is not clamped. Operations
  map only the semantic values they actually require: current libhangul Hanja lookup
  uses the focus-adjacent scalar without localizing the anchor, while an operation that
  truly requires another endpoint reports unavailable only when that required endpoint
  cannot be represented. Transaction edit/result-selection/composition-replacement
  positions remain global;
  composition-text selection/attributes remain composition-local.
- **Cross-repository evidence:** Cim debug and release `rake test` each pass 6/6 suites,
  14 cases, and 52/52 assertions. The new regression starts a bounded snapshot at 8 GiB
  and exercises Hanja surrounding lookup, deletion, and commit through the global
  mapping. Guiyom `Text_Field` now forwards `text_start` and `document_extent` directly
  from its validated `Text_Input.Snapshot`; the obsolete complete-buffer-only Cim
  restriction is removed. Its changed production and focused-test units compile
  warning-as-error in debug and release, and `rake verify-ada-sdk-interface` passes.
  Canonical Guiyom `rake test-build` remains blocked before Guiyom compilation by the
  pre-existing protected Skia `args.gn` write boundary, so no new full-run count is
  claimed at this checkpoint.
- **Long-run authority hardening:** Text_Field revision exhaustion now rejects mutation
  before publication and stops issuing unusable snapshots. A new focus activation may
  restart the revision sequence only after a distinct activation epoch is successfully
  computed, so old transactions cannot revive. Activation-epoch exhaustion leaves the
  entire authority tuple unchanged. Focus-out may close an exhausted activation without
  incrementing its revision because activation closure itself invalidates prior work.
- **Legacy preedit allocation ordering:** legacy preedit text is now staged before
  semantic composition state is published, removing the explicit publish-before-
  allocation path found during this review.
- **Evidence:** >4 GiB origin plus multi-GiB selection/window mapping passes debug and
  release production-body harnesses and Memcheck with zero errors/lost blocks. A
  Text_Field extreme-authority harness exercised revision exhaustion, focus reseeding,
  stale old transactions, and simultaneous revision/activation exhaustion successfully;
  definite/indirect leaks were zero. Final affected common units and committed tests
  pass debug/release warning-as-error codegen. The common Display failure-boundary
  regressions compile warning-as-error; a standalone runtime link was intentionally not
  forced because current Clair release ALI metadata requests a no-longer-present debug
  archive. Windows target compile/runtime remains a separate Windows gate.
- **Retained mutation authority complete — 2026-09-22:** `Text_Document.apply_edits`
  and `replace_range` now accept an already-admitted `Hold`. The existing `Context`
  overload remains only the owner-admission wrapper: it acquires one Hold and delegates
  to the same Hold mutation implementation. The authoritative structural gate, ordered
  edit validation, immutable edit-block preallocation, expected-revision commit, dirty
  state, and failure semantics therefore remain single-owned; no writer manager, second
  lock, queue, or mutation state machine was added. An admitted Hold can mutate after
  owner Context close, while stale revision remains non-mutating. Independently built
  focused debug/release `Tests.Text_Document` runners each pass 1/1 suite, 22 cases,
  and 60/60 assertions. Changed production/test units compile warning-as-error in both
  profiles and Ada SDK verification passes.
- **Presentation-neutral semantic staging complete — 2026-09-22:** Text Editor now
  pre-stages one bounded committed-text window directly from `Text_Document` through the
  existing Session blocking-work owner. The staging policy does not consult visual
  viewport, layout, Theme, factory, or EBRA state. Selection remains global; focus and
  anchor scalar boundaries are validated against document authority, and the committed
  candidate records global origin/extent plus the exact document revision. Publication
  is generation- and revision-checked under Widget LCBS. A roughly 4 KiB-per-side preferred context is only
  a policy, not an API contract; if the document's 256-span read bound prevents that
  window from reaching focus, staging falls back to the smallest focus-local scalar
  window instead of widening work or rescanning indefinitely. I/O, allocation, stale,
  and other hard failures are not hidden by fallback. No Text_Editor worker pool, queue,
  cache manager, document owner, DCTR transport, or EBRA resource path was added.
- **Evidence:** debug/release changed production and Text_Editor test units compile with
  warnings-as-errors. The linked debug full runner passes `Tests.Text_Editor`; overall it
  executes 112 suites / 797 cases / 4,090 assertions with 4,090/4,090 assertions passing.
  Its 21 suite errors are the existing unauthenticated XCB/display environment boundary.
  The new regressions prove an 8 GiB focus inside a 4 TiB document without any visual
  viewport, a deliberately >256-span preferred window that falls back boundedly, and
  stale document-revision rejection without replacing the prior semantic window. Ada SDK
  verification passes. Release runtime linking was not claimed because this worktree has
  no prebuilt release Skia archives and project rules forbid bypassing that dependency
  boundary.
- **Input snapshot authority complete — 2026-09-22:** Text Editor now owns a
  64-bit input revision and focus activation epoch distinct from `Text_Document`
  revision. Focus-in allocates a fresh activation (resetting an exhausted input revision
  only under the new epoch), focus-out closes it, and committed caret selection changes
  advance only the input revision. The existing Widget `text_snapshot_handler` seam is
  installed at construction; capture copies only the already-staged semantic window
  under Widget LCBS, performs no source I/O, and rejects missing/stale staging, document
  revision changes, selection drift, focus loss, revision exhaustion, or lifecycle
  retirement fail-closed. Focus admission and successful caret publication request fresh
  semantic staging through the existing Session blocking-work owner; no second queue,
  worker, Cim owner, or DCTR/EBRA path was added.
- **Evidence:** debug/release changed Text Editor production/test units compile
  warning-as-error. The relinked debug full runner executes 112 suites / 798 cases /
  4,097 assertions with 4,097/4,097 assertions passing; the unchanged 21 suite errors are
  the unauthenticated XCB/display environment boundary. The new authority regression
  proves focused capture, document-revision invalidation, fresh restaging, focus-out
  invalidation, and non-reused focus activation. Ada SDK verification passes.
- **Transaction publication prerequisite complete — 2026-09-23:** the internal
  piece tree now separates bounded batch node reservation from root mutation. Preparation
  allocates at most 3 nodes per active replacement (maximum 64 replacements); commit
  consumes only those reserved nodes and transfers removed subtrees into the reservation
  for reclamation after the caller leaves its publication boundary. No document-size
  clone, queue, cache, worker, or global allocator state was introduced. Existing
  `replace_many` uses the same path. Debug/release changed units compile warning-as-error;
  the relinked debug runner executes 112 suites / 799 cases / 4,101 assertions with
  4,101/4,101 assertions passing, with the same 21 XCB/display environment errors.
- **Prepared document transaction complete — 2026-09-23:** `Text_Document` now
  exposes an implementation-only one-shot prepare/commit mutation. Prepare performs all
  ordered edit payload validation, source/edit UTF-8 boundary reads, required post-edit
  semantic-boundary validation, immutable edit-backing construction, and bounded piece-
  tree node reservation before publication. Commit revalidates exact document revision +
  edit-backing generation and consumes the reservation without source I/O or node
  allocation. Stale prepared commits are non-mutating. Existing `apply_edits` delegates
  through this same path. Debug/release changed units compile warning-as-error; the
  relinked debug runner executes 112 suites / 801 cases / 4,104 assertions with
  4,104/4,104 assertions passing and the same 21 XCB/display environment errors.
  Independently rebuilt debug/release `Tests.Text_Document` focused runners each pass
  1/1 suite, 24 cases, and 63/63 assertions, including direct stale-commit status.
- **Transaction/logical composition application complete — 2026-09-23:** Text Editor
  now installs the existing Widget transaction callback and applies bounded
  `Text_Input.Transaction` values through retained `Text_Document` authority. Input
  revision, activation epoch, staged snapshot selection, and the staged snapshot's exact
  document revision are validated separately. Source/boundary I/O and bounded allocation
  finish in `prepare_edits`; final document publication uses a nonblocking prepared
  try-commit while Widget LCBS is held. If the document gate is busy, LCBS is released and
  the transaction yields before revalidating all input authority, so LCBS never waits on
  the document data entry. The document mutation and owned selection/composition pointer
  are published together only after exact authority succeeds. External document mutation
  after snapshot staging is rejected as stale rather than silently rebasing the edit.
  Resource exhaustion and source I/O failure remain distinct text-input results.
- **Evidence:** debug/release changed production/test units compile warning-as-error;
  `rake verify-ada-sdk-interface` and `git diff --check` pass. The relinked debug
  runner executes 112 suites / 806 cases / 4,113 assertions with 4,113/4,113 assertions
  passing; the unchanged 21 suite errors are the unauthenticated XCB/display environment
  boundary. Regressions cover nonblocking prepared-commit contention, atomic document +
  input publication, selection-only revision advance, stale input revision/activation,
  post-edit UTF-8 scalar-boundary rejection, source I/O failure, and document mutation
  after snapshot staging.
- **Composition projection primitive complete — 2026-09-23:** Text Editor now
  derives a private immutable presentation projection from document extent plus the
  owned composition replacement. The projection contains at most three spans:
  committed prefix, composition-local text, and committed suffix. Huge replacement
  ranges are skipped by coordinates rather than read or scanned, so work is O(1) in
  replacement length; projected 64-bit extent overflow fails closed before any span is
  published. The projection owns no document/session/widget authority, performs no
  source I/O or allocation, and does not make viewport state semantic authority.
  Debug/release changed units compile warning-as-error; the relinked debug runner
  executes 112 suites / 807 cases / 4,116 assertions with 4,116/4,116 assertions
  passing and the same 21 XCB/display environment errors. The 4 TiB regression replaces
  almost the whole document with composition text containing LF and still produces
  exactly three spans.
- **Composition projection reader complete — 2026-09-23:** bounded presentation reads
  now traverse the immutable three-span projection directly. Committed spans use the
  retained `Text_Document.Hold`; composition spans read only composition-local bytes;
  hidden replacement bytes are skipped by coordinate rather than materialized. Reads
  preserve the existing one-segment byte ceiling, return a continuation offset when a
  fragmented committed read cannot finish in one bounded opportunity, and reject stale
  document revision before publishing bytes. A 4 TiB regression replaces nearly the
  whole document, reads across prefix -> composition -> far suffix, verifies composition
  LF bytes are present, verifies stale authority rejection, and verifies the segment
  ceiling. Debug/release changed production/test units compile warning-as-error; the
  relinked debug runner executes 112 suites / 808 cases / 4,119 assertions with
  4,119/4,119 assertions passing and the same 21 XCB/display environment errors.
- **Projected viewport staging complete — 2026-09-23:** active composition now
  stages through the existing bounded viewport/layout path without turning projected
  offsets into document authority. The immutable composition state has a tiny intrusive
  atomic retain/release count so viewport work can borrow it outside Widget LCBS without
  deep-copy allocation or use-after-free. Presentation lines carry separate projected
  offsets; document offsets remain valid only for committed publications. Active
  projection therefore makes the existing document-caret/navigation path fail closed
  rather than reinterpret projected offsets. A 4 TiB regression hides almost the whole
  document, overlays `x\ny`, publishes two visual paragraphs with only 20 staged bytes,
  and verifies document hit testing returns `Not_Ready`. The projected-staging source
  was relinked and executed at 112 suites / 809 cases / 4,122 assertions with
  4,122/4,122 assertions passing and the same 21 XCB/display environment errors. The
  follow-up stale-composition lease race and final semantic-interaction fail-closed guard
  compile warning-as-error in the available changed-unit gates; re-executing the final
  full graph is temporarily blocked by the current external Clair generated/relink
  state, not by a Guiyom compile failure.
- **Composition viewport restage/re-anchor admission complete — 2026-09-23:**
  accepted text transactions now capture only bounded viewport/provenance seed state
  under Widget LCBS and submit the actual restage through the existing Session blocking-
  work owner. Source reads, previous-line discovery, composition projection validation,
  and layout/staging remain outside LCBS and outside the text transaction callback. The
  previous document anchor is remapped through committed edits, then revalidated against
  the current committed or projected line-boundary contract; if it is hidden or ceases
  to be an exact projected line start, the existing bounded
  `discover_previous_line_starts` path searches backward without an unbounded scan.
  Re-anchoring resets the vertical residual rather than applying an old intra-line
  offset to a different line. Publication revalidates request generation, viewport
  height, input revision, document revision, and exact composition identity, so queued
  restage work cannot overwrite a newer explicit viewport request or newer composition.
  A composition/document authority change revokes the previous published document
  provenance before asynchronous admission; if allocation or bounded Session work
  admission fails, old paragraph resources may remain owned for cleanup but draw and
  measure fail closed instead of presenting stale committed text. Composition retirement,
  including `Focus_Out`, uses the same path to restore a committed viewport without
  caller staging. No virtual-document owner, second queue, cache, manager, worker pool,
  new DCTR transport, or new EBRA authority was introduced.
- **Composition-local presentation complete — 2026-09-23:** active projected
  viewport staging now derives composition selection/attribute geometry while each
  bounded Layout is still alive. Non-collapsed composition selection joins Highlight
  underlays; collapsed selection becomes the composition caret. Highlight/Underline
  offsets remain composition-local UTF-8 byte offsets, unsorted/overlapping ranges are
  boundedly merged by kind before geometry lookup, visible intersections alone are
  converted to Layout-local UTF-16 indices, and LF crossings split naturally by
  projected paragraph. Derived presentation is capped at 4,096 spans; pathological
  Bidi fragmentation fails the viewport with `Resource_Limited` rather than truncating.
  Publication swaps the derived vector under the same viewport/input/document/
  composition provenance as paragraph resources, so LCBS work does not scale with span
  count. Draw order is Highlight underlay, paragraph, Underline overlay, composition
  caret; composition retirement clears all derived presentation state. No second text
  owner, decoration manager, persistent Layout cache, queue, task, DCTR command family,
  or EBRA timing authority was added.
- **Evidence:** the maintainer-run Debian native `rake test` passes **112/112 suites,
  926 cases, and 4,792/4,792 assertions** with zero failures, errors, or diagnostics.
  The new deterministic regression covers supplementary-scalar UTF-8-to-UTF-16 mapping,
  overlapping Highlight merge, LF clipping, Underline splitting, collapsed composition
  caret placement, layer ordering, and presentation retirement. Final Text Editor
  production/test units compile warning-as-error in release, the canonical debug graph
  passes, `rake verify-ada-sdk-interface` passes, and `git diff --check` passes.
- **Status:** complete. Global snapshot/Cim mapping, retained mutation, semantic staging,
  input authority, prepared document publication, transaction/logical composition state,
  bounded projection, projection reads, projected viewport staging, composition
  viewport restage/re-anchor admission, composition-local presentation, and the final
  Cim IC/key-event/text-callback ingress integration are complete. The common
  `Widget.Text_Input_Cim` adapter reuses the proven Text_Field same-IC gate, owned
  callback-copy, snapshot-storage, cursor/focus, and destroy-quiescence mechanics while
  Text_Editor's bounded document/snapshot/projection owners remain authoritative.

### TE-PC2. Neutral direct hit testing — Complete 2026-09-13

- **Owner:** backend-neutral `Guiyom.Text_Layout` / provider contract.
- `Guiyom.Text_Layout` defines backend-neutral `Text_Affinity` and `Text_Hit`, and
  `Layout.get_text_position_at_coordinate` maps one Layout-local logical coordinate to
  a slice-local UTF-16 code-unit position plus affinity. `supports_hit_testing` now
  names that neutral Layout capability explicitly. Global 64-bit document mapping stays
  Text Editor-owned and is not pulled into Text Layout.
- The Skia Layout adapter translates the existing Paragraph direct-hit primitive into
  the neutral value without adding Runtime/Profile discovery, a new resource owner, or
  a backend type to the neutral API. Existing paragraph lifetime remains authoritative.
- `Text_Field.on_button_press` now performs one direct Layout hit query and maps the
  returned UTF-16 position through the existing checked UTF-16-to-UTF-8 conversion. The
  former per-UTF-16-position `get_rects_for_range` scan and distance helpers are removed,
  so Widget-side pointer placement no longer performs O(fragment positions) geometry
  queries. Out-of-range provider results remain internal contract violations.
- The backend-neutral Reference Text Layout provider was updated to honor the same UTF-16
  position semantics, including supplementary scalars, rather than advertising hit
  testing with a byte-index approximation. No queue, cache, manager, global state, or
  new DCTR/EBRA transport was introduced.
- **Evidence:** debug and release warning-as-error `rake test-build` pass. In both
  profiles the no-display runner executes 104 suites / 629 cases with **3,118/3,118
  assertions passing**; the 22 suite errors are the unchanged Sonbal XCB/display
  authorization boundary, with zero assertion or diagnostic failures. The Skia geometry
  regression proves a far-right hit on `A` plus one supplementary scalar returns UTF-16
  position 3, and the Text_Field regression proves that result maps back to UTF-8 byte
  position 5. Debug/release `test-skia` smoke and `rake verify-ada-sdk-interface` pass.
- **Status:** complete.

### TE-PC3. Truthful no-wrap/layout policy — Complete 2026-09-14

- **Owner:** Text Layout policy implementation/cache semantics.
- The unreleased neutral Text Layout surface no longer promises policies that no current
  consumer requires and the concrete provider did not implement. `Alignment`,
  `Ellipsize_Mode`, their Layout setters/getters, and `Wrap_Mode.Character` were removed
  directly under the pre-publication no-compatibility policy rather than retained as
  inert state or expanded into speculative backend bindings. The supported wrap contract
  is now exactly `Word` and `None`.
- `Wrap_Mode.Word` applies provider line breaking under a finite logical maximum width.
  `Wrap_Mode.None` disables soft wrapping while preserving explicit hard line breaks. A
  negative maximum width is explicitly unconstrained. These semantics are documented on
  the neutral Layout surface rather than inferred from the Skia implementation.
- Skia now lowers both unconstrained width and `Wrap_Mode.None` through one explicit
  paragraph `layout_unconstrained` binding backed by `SK_ScalarInfinity`; the retired
  `100000.0` finite sentinel is gone. Finite `Word` layout continues to receive the
  requested logical width. Wrap mode is part of the concrete paragraph cache key, so a
  `Word`/`None` transition cannot reuse geometry computed under the other policy.
- No new Provider role, queue, cache owner, task, mutable global state, DCTR transport, or
  EBRA resource path was added. The change narrows the first-release SDK and reuses the
  existing Layout/paragraph lifetime.
- **Evidence:** debug and release warning-as-error `rake test-build` and `demo-build`
  pass. Both no-display runners execute 104 suites / 630 cases with **3,127/3,127
  assertions passing**; the 22 suite errors are the unchanged Sonbal XCB/display
  authorization boundary, with zero assertion or diagnostic failures. The Skia
  regression proves finite `Word` wrapping, `Word -> None -> Word` cache invalidation,
  preservation of explicit hard breaks under `None`, and an unconstrained one-line
  layout whose measured intrinsic width exceeds the retired 100,000-unit sentinel.
  Debug/release `test-skia` smoke and `rake verify-ada-sdk-interface` pass.
- **Status:** complete.

### TE-PC4. Bounded long-line shaping segments — Complete 2026-09-14

- **Owner:** backend-neutral Text Layout semantics plus Text Editor slice
  construction.
- A fixed prefix/suffix byte window cannot truthfully promise equivalence with shaping
  the complete logical line. Unicode Standard Annex #9 paragraph direction and explicit
  directional formatting state may depend on text arbitrarily far from an extracted
  range within the paragraph. Recovering that exact state for an arbitrary point would
  require unbounded scanning from a prior authority or a separately maintained global
  summary/index. TE-02 permits neither as mandatory paint-time work. The first-release
  contract therefore does not add an arbitrary N-byte overlap and call it exact.
- `Guiyom.Text_Layout.set_text` now explicitly documents its existing semantic
  boundary: the supplied String is one complete, self-contained shaping paragraph.
  `Text_Layout_Provider.supports_bidirectional_text` is correspondingly scoped to one
  complete Layout text; it does not advertise recovery of omitted document context.
  No new Text Layout operation, Provider role, cache, manager, or hidden context was
  introduced.
- Text Editor shall not make shaping boundaries follow the viewport. A logical line that
  fits in one bounded shaping segment is supplied whole to one Layout. A longer logical
  line is partitioned into deterministic shaping segments whose identity is derived from
  the document revision, known logical-line start, and segment ordinal. Segment boundaries
  are computed from one implementation-private fixed byte stride and adjusted only enough
  to land on a valid UTF-8 scalar boundary; LF or document end terminates the segment
  earlier. The same document revision and segment identity therefore select the same text
  range regardless of horizontal scrolling.
- The absolute staged-text ceiling for one shaping segment is the existing
  `Guiyom.Text_Document.MAX_READ_BYTES` (1,048,576 bytes). If a nominal grid boundary
  is advanced to the next UTF-8 scalar boundary, the private fixed stride is at most
  `MAX_READ_BYTES - 3`, reserving the maximum three-byte forward correction without
  exceeding the ceiling. Fragmentation may require multiple bounded read opportunities due
  to the independent 256-span read-plan bound, but no opportunity widens either bound.
  Source I/O and complete segment staging occur outside Widget LCBS; only a complete
  revision-validated segment may become Layout input.
- Each segment of an over-budget logical line is intentionally an independent shaping/Bidi
  paragraph. Whole-line shaping equivalence across such an artificial boundary is not
  claimed. This is an explicit extreme-line presentation contract rather than a hidden
  approximation: ordinary lines that fit the segment budget keep whole-line paragraph
  semantics, while an arbitrarily long line remains bounded and visually stable as the
  viewport moves. A future requirement for exact cross-segment Unicode paragraph
  equivalence would require a separately justified incremental context/index design and
  is not part of the first Text Editor slice.
- DCTR gains no command or recovery path. LCBS owns only committed Text Editor anchors and
  publication of a completed segment/layout generation. EBRA continues to receive only the
  existing retained paragraph resource through Render_Batch; source bytes, document Holds,
  and mutable segment construction state do not cross to Renderer/Display execution.
- **Evidence:** the public contract comments compile warning-as-error in debug and release,
  and `rake verify-ada-sdk-interface` passes. The impossibility of an exact fixed local
  Bidi window follows from UAX #9 paragraph-level and explicit-formatting state; current
  reference: https://www.unicode.org/reports/tr9/. No runtime algorithm changed in this
  prerequisite, so no new behavior-specific test is claimed before TE-C1 implements the
  segment constructor.
- **Status:** complete. TE-D later closed the remaining native interaction gate.

TE-PC1 is the Text Editor large-document IME mapping issue and is complete. The corrected
Guiyom snapshot contract, Cim `5cf336e` ABI handoff, retained-document mutation, semantic
staging, input authority, transaction application, bounded composition projection,
projected viewport staging, composition viewport restage/re-anchor admission,
composition-local selection/attribute painting, and final Cim IC/key-event/text-callback
ingress integration are all closed. TE-PC2 through TE-PC4, TE-D, and Text_Field
TI-H01/TI-H02 are also complete. The implementation reuses the existing
Text_Input/Window/Cim boundary and adds no second Text Editor owner or execution
mechanism.

## Goal And Context Of Use

The minimum target is not "Text_Field with newlines". It is a file-scale editor
whose normal interactive work does not depend on loading or scanning all
untouched file bytes.

The completed minimum capability shall provide:

- file-backed multi-line text viewing and editing;
- arbitrary-range insert, delete, and replace;
- caret and selection interaction;
- keyboard, pointing-device, and existing Guiyom/Cim text-input ingress;
- viewport-driven scrolling, layout, and rendering;
- bounded surrounding-text snapshots for input methods;
- bounded-memory persistence/materialization; and
- deterministic behavior beyond 4 GiB with 4 TiB-safe architecture.

The initial users are applications editing plain-text data where files may be
very large. Primary tasks are opening, navigating, selecting, editing, and
persisting text. Data loss and an indefinitely blocked editor are high-cost
failures.

Focus, selection, caret position, and edit failures must remain perceivable.
Representative small- and large-file tasks must be evaluated for bounded
interaction latency, keyboard operability, and deterministic error recovery
before the Widget is considered complete.

Whole-document operations may inherently take time proportional to document
size. They must be explicit and must not execute as one unbounded Widget-owner
critical section.

## TE-01. Headless Document Boundary

Large-file storage/editing is separated from Widget presentation so it can be
tested without Display, Renderer, Session, native window, or GUI event-loop
initialization.

```text
Guiyom.Widget.Text_Editor
        |
        v
Guiyom.Text_Document
        |
        v
portable low-level file / Unicode primitives as actually required
```

`Guiyom.Text_Document` shall not depend on `Guiyom.Widget`, `Guiyom.Display`,
`Guiyom.Renderer`, `Guiyom.Session`, or a concrete backend.

The headless boundary owns only the semantics required for file-scale editing:

- file-backed source ranges and logical document content after edits;
- 64-bit-safe document extent and positions;
- range replacement;
- edit revision/validity for stale-work rejection;
- incremental newline/position knowledge required by active views;
- dirty/persistence state;
- bounded range-read/materialization operations; and
- explicit document lifetime safe across deferred/asynchronous work.

No mutable package-global document/cache authority is introduced.

Do not create a separate text library, document provider/plugin hierarchy,
storage registry, or `Clair.Text_Document` for hypothetical reuse. A separate
library is considered only after an independent consumer proves that Guiyom is
the wrong owner.

The concrete storage structure is deliberately undecided. It is selected only
after the contract audit and must satisfy TE-02 without redesign merely to cross
4 GiB.

## TE-02. Large-File Storage And Performance Contract

The document implementation shall satisfy all of the following:

- Opening does not read, decode, copy, map, or newline-scan the complete file.
- Untouched file bytes remain file-backed or equivalently external; resident
  memory is not proportional to total untouched file size.
- Whole-file memory mapping is not a required assumption. Any mapping strategy
  must remain bounded/windowed or have a portable bounded fallback.
- Local insertion/deletion does not copy or rewrite the complete trailing
  document merely because the edit occurs near the beginning.
- No mandatory full-file line index is built at open. Line/position knowledge is
  lazy or incremental and its retained cost is explicit.
- Interactive cost may scale with visible text, nearby index work, accumulated
  edit metadata, or explicitly retained history, but not with all untouched file
  bytes by default.
- Long editing sessions must not degrade predictably into scanning every prior
  edit for each ordinary operation.
- Potentially slow file I/O, indexing, and persistence do not run while Widget
  LCBS authority is held. Scheduling/task machinery is chosen only when concrete
  implementation requirements justify it.
- Resource exhaustion and I/O errors are explicit failures; they do not silently
  truncate text or publish a partially accepted edit as complete.

A single extremely long logical line must not require allocation or scanning
proportional to the entire line merely to paint a small viewport. Exact shaping
and navigation mechanics for that case are selected during implementation.

When complete, the 4 TiB target means Guiyom itself imposes no earlier 32-bit,
whole-file-memory, or whole-file-index limit. This is not a promise that every
host filesystem can create such a file.

## TE-03. Position, Encoding, And Text-Input Domains

The existing `Guiyom.Text_Input` contract remains authoritative for native/IME
text transactions: canonical editor positions are unsigned 64-bit UTF-8 byte
offsets and valid range boundaries are Unicode scalar boundaries.

Its bounded transaction and surrounding-snapshot limits are input-boundary
resource limits, not document-size limits. Text_Editor supplies bounded
surrounding text near the active edit position; it never passes the complete
large document through `Text_Input`.

The following domains remain semantically distinct even if they share the same
machine width:

- source-file byte offset;
- logical document UTF-8 byte offset after edits;
- Unicode scalar boundary;
- grapheme/navigation boundary;
- logical line/column information; and
- visual/layout position.

A source-file offset is not automatically a document offset after edits, and a
byte offset is not a grapheme or visual column.

UTF-8 is the initial canonical text representation. Opening a huge file does not
require eager validation of every byte. Consumed ranges and incoming edits are
validated. Invalid source encoding produces an explicit non-corrupting outcome;
the exact recovery/display policy is fixed before implementation rather than
silently replacing bytes and claiming lossless editing.

Binary/hex editing and arbitrary legacy encodings are outside the initial scope.

## TE-04. Widget Boundary

`Guiyom.Widget.Text_Editor` owns presentation and interaction state. It does not
own the large-file storage mechanism.

Widget-owned state includes:

- caret and selection interaction;
- viewport/scroll anchor;
- focus and input-context attachment;
- visible-range layout/cache state; and
- render/invalidation state.

Document-owned state includes committed text, source ranges, document revision,
dirty state, and storage/index metadata.

Do not assume `Text_Editor` derives from `Text_Field`, and do not add
`Text_Base`, `Editor_Base`, or another shared base merely because both edit
text. When TE-04 is activated, consume the then-current Widget Architecture
Audit findings. A direct leaf of `Guiyom.Widget.Object` remains the default
candidate unless a proven shared invariant justifies otherwise.

Text_Editor reuses existing exact-target `Guiyom.Text_Input`/Cim semantics for
generated text, revision validation, focus activation, composition, and bounded
surrounding text. It does not invent a second native IME model.

Layout and drawing are viewport-driven. The Widget does not construct render
batches, paragraph layouts, glyph layouts, or pixel geometry for the complete
document.

Scrolling is also virtualized. Do not represent the complete document as one
enormous pixel-space height or map file byte length directly to `Guiyom.Coord`.
Audit the existing Scroll/Scroll_Bar contracts before selecting the smallest
large-range anchor/mapping model.

Initial Text_Editor does not require soft wrapping. No-wrap multi-line editing
with horizontal and vertical navigation is the minimum candidate. Soft wrapping
requires a separately justified bounded reflow design.

## TE-05. Persistence And Failure Semantics

Accepted edits must be materializable without loading the complete document into
RAM.

Required semantics:

- save/materialization emits bounded chunks;
- save memory use is not proportional to output size;
- save failure does not mark the document clean;
- save failure does not mutate authoritative logical document content;
- partial output is not reported as a successful complete save; and
- no Widget LCBS authority is held across long-running file output.

Saving a heavily edited 4 TiB document may inherently require output
proportional to document size. Constant-time save and zero additional storage
are not promised. Atomic replacement, crash recovery, autosave, file watching,
and external-change merging are separate future requirements.

## Large-File Validation Contract

Validation shall cover at least:

- offsets immediately below, at, and above 4 GiB (`2**32` bytes);
- source/document arithmetic near 4 TiB (`2**42` bytes);
- bounded open and initial viewport access without whole-file scanning;
- reads/edits near the start, middle, and end of a large source;
- range replacement across internal storage/read boundaries;
- overflow-safe local range arithmetic;
- UTF-8 scalars crossing storage/read-window boundaries;
- incremental line discovery without mandatory whole-file indexing;
- an extremely long line without whole-line allocation for a small viewport;
- substantial edit fragmentation without per-operation full-history scans;
- lazy-read and save failure without semantic corruption; and
- repeated Text_Editor/document attach, detach, and destroy lifecycle.

Use sparse files, synthetic seekable sources, or instrumented fixtures for the
4 TiB cases. Validation must not require physically allocating or writing 4 TiB
merely to prove offset arithmetic and bounded access. Instrumented sources
should detect accidental reads/scans outside requested ranges.

When implementation begins, add measurable resident-memory and interaction-work
budgets appropriate to the selected representation instead of inventing an
arbitrary number in this roadmap.

Completion also requires warning-as-error build, applicable deterministic/full
regression, and native interaction validation on available production backends.

## Implementation Sequence

### TE-A. Contract Audit — Complete

TE-A is an architecture audit, not a permission to start implementation. Each
substep records reusable contracts, concrete blockers, and decisions in this
roadmap. Do not add a new abstraction merely to make the audit symmetrical.

#### TE-A1. Existing Text Editing And Input Contract

Audit `Text_Field` and `Text_Input` for:

- canonical position units and narrowing points;
- edit/selection/revision and stale-transaction semantics;
- focus, input-context, and Cim/native ingress ownership;
- surrounding-text snapshot limits and mutation bounds;
- assumptions tied to one-line or fully materialized text; and
- reusable behavior that should remain shared by contract rather than inheritance.

**Exit:** record which current contracts are directly reusable and the smallest
missing headless-document semantics. No production code is added in TE-A1.

**TE-A1 findings — 2026-09-13:**

- Reuse `Guiyom.Text_Input.Offset`, `Revision`, `Activation_Epoch`, ordered bounded
  transactions, scalar-boundary rules, stale-revision rejection, and activation
  rejection. Their 64-bit domains and bounded payload counts are already suitable
  for a large-document editor contract. Transaction payload limits remain input
  boundary limits, not document-size limits.
- Reuse the existing Widget/Window text-ingress seam. `generated_text_handler`,
  `text_snapshot_handler`, and `text_transaction_handler` are write-once editor
  capabilities; Window focus capture retains the exact target and validates the
  focus generation before transaction delivery. Text Editor therefore needs no
  second Session text queue, target registry, or native-input ownership path.
- Preserve the existing Cim lifecycle rule: same-IC client calls are serialized,
  foreign calls run outside Widget LCBS, focus activation uses an epoch, focus-out
  closes that activation after synchronous provider deactivation, and context
  destruction is the callback-lifetime quiescence boundary. `Text_Field` currently
  implements this with a private `Cim_Operation_Gate`; TE-A1 freezes the semantics,
  not that private helper as a shared abstraction. Factor common implementation only
  if Text Editor creates proven duplication.
- `Text_Field` is not a viable storage or inheritance base for Text Editor. It owns
  the complete committed text in one `Unbounded_String`; cursor, selection, and
  preedit replacement positions are `Natural`; accepted edits rebuild whole-buffer
  strings; snapshots copy the whole committed buffer; and Text Layout receives the
  complete composed text. On the current FreeBSD/GNAT target `Natural'Last` is
  2,147,483,647, below the mandatory 4 GiB regression boundary. Pointer hit testing
  also scans UTF-16 positions one by one. These are valid small-field choices but
  violate TE-02 if generalized.
- Keep **document content revision**, **editor/input snapshot revision**, and
  **focus activation epoch** semantically separate. `Text_Field` advances its editor
  revision for selection and composition changes as well as committed edits. A
  headless document revision must not change merely because one view moves a caret
  or updates preedit state. Text Editor owns the input revision/activation;
  `Text_Document` owns committed-content/storage revision.
- `Guiyom.Text_Input.valid_range(String, ...)` remains useful for materialized
  bounded strings but cannot validate a 4 GiB/4 TiB document without materializing
  it. The headless document therefore needs its own 64-bit global-range validation
  using bounded reads around requested boundaries; it must not narrow global offsets
  to `Natural` merely to call the small-string helper.
- One pre-existing contract gap is now explicit. `Text_Input.Snapshot` contains
  bounded `text`, revision, activation, and selection but has no document-global
  base/range for that text. That works for `Text_Field`, whose snapshot is the whole
  committed buffer, but cannot represent a <=1 MiB surrounding window inside a
  multi-gigabyte document while keeping canonical transaction positions global.
  Do not silently reinterpret offsets as snapshot-local. Before Text Editor native
  input integration, the Guiyom/Cim snapshot boundary needs an explicit global
  mapping (for example a snapshot start/range or equivalent authority). TE-A did
  not change that public/cross-repository contract speculatively; the concrete
  follow-on is now tracked as TE-PC1.
- The smallest headless semantics exposed by TE-A1 are therefore: 64-bit committed
  extent, bounded range read, atomic ordered global range replacement, committed
  content revision, bounded scalar-boundary validation around global positions, and
  explicit lifetime/validity. Selection, composition, focus activation, Cim handle,
  layout, viewport, and rendering remain outside the document owner.
- No production source was changed by TE-A1. Evidence came from the existing
  `Text_Input`, Widget/Window routing, `Text_Field`, deterministic text tests, and a
  FreeBSD compiler probe stored only under ignored `build/tmp/`.

#### TE-A2. Typography And Visible-Range Layout Contract

Audit Typography/layout creation, measurement, hit testing, and resource lifetime.
Identify the minimum range-oriented primitives needed to shape and navigate only
the visible/nearby text, including the extremely-long-line case.

**Exit:** prove whether current Typography contracts suffice for bounded viewport
layout or record the narrow missing primitive(s). Do not design whole-document
layout or soft wrapping here.

**TE-A2 findings — 2026-09-13:**

- The existing factory/provider/resource lifetime is reusable. A Layout owns only
  the String supplied by its caller, computes lazily, and can publish an explicitly
  retained `Paragraph_Reference` through the exact provider/factory lifetime. Text
  Editor can therefore create/cache layouts for bounded viewport slices without a
  new renderer-resource owner. Global document offsets stay outside Text Layout; a
  Text Editor slice descriptor can map bounded local indices back to the document.
- Do not pass a whole large document or an unbounded logical line to the current
  Layout. `set_text` owns a complete `Unbounded_String`; Skia `compute_layout`
  obtains another complete String and retains another cached text copy while the
  native paragraph owns its shaped resource. This is acceptable only when the
  supplied slice has an explicit finite byte/work budget.
- Range geometry is already backend neutral through `get_rects_for_range`, but
  coordinate-to-text hit testing is a real missing neutral primitive. The provider
  advertises `supports_hit_testing = True` and the existing Skia binding already
  implements `get_glyph_position_at_coordinate`; `Guiyom.Text_Layout` does not expose
  it. `Text_Field` consequently performs an O(N) UTF-16-position rect scan. The
  smallest repair is a slice-local backend-neutral coordinate-to-text-position query
  with affinity; it does not need 64-bit document positions because Text Editor maps
  the bounded local result through its slice base. This also subsumes the existing
  project backlog item for Text_Field direct position-to-index hit testing.
- The original layout-policy surface was too broad for its implementation: alignment,
  ellipsize, and character-wrap state were exposed without a concrete consumer or Skia
  semantics, while no-wrap was ignored and negative `max_width` used a finite
  `100000.0` surrogate. TE-PC3 closed this by removing the unsupported unreleased policy
  surface and making the retained `Word`/`None` wrap contract truthful, including an
  explicit unconstrained-width path and wrap-sensitive concrete cache key.
- The extremely-long-line requirement exposed the final Text Layout contract gap:
  arbitrary viewport cuts cannot recover exact whole-paragraph Bidi/shaping state from
  a fixed local byte overlap. TE-PC4 closes that gap without a new shaping stack: Layout
  text is explicitly self-contained, and Text Editor long lines use stable bounded
  shaping segments that do not move with the viewport. Whole-line equivalence across an
  artificial extreme-line segment boundary is intentionally outside the first-release
  contract rather than silently approximated.
- TE-PC2 through TE-PC4 now close the Guiyom-local Text Layout prerequisites. Existing
  paragraph resource ownership remains intact; no whole-line materialization, global
  shaping cache, or new Provider role was introduced.

#### TE-A3. Scroll, Coordinate, And Viewport Contract

Audit `Scroll_Viewport`, `Scroll_Bar`, `Coord`, range/offset arithmetic, and existing
per-axis policy. Separate logical document offsets from finite pixel-space viewport
coordinates and determine the smallest large-range anchor/mapping model.

**Exit:** one bounded scrolling model that does not encode document size as one
enormous `Coord` extent.

**TE-A3 findings — 2026-09-13:**

- `Guiyom.Coord` and `Guiyom.Extent` are already signed/non-negative 64-bit logical
  geometry types, and the existing Scroll/Scroll_Bar arithmetic is checked through
  the full `Coord'Last` range. Numeric width is therefore not the blocker. The
  semantic contract is: `Scroll.Snapshot.offset`, `viewport_extent`, and
  `content_extent` are actual logical geometry from one layout pass. File bytes,
  logical line numbers, or an arbitrary normalized progress scale must not be
  published through those fields merely because they fit in 64 bits.
- Existing `Scroll_Viewport` is not the Text Editor virtualization owner. It measures a
  child to obtain complete content width/height, publishes those complete logical
  extents, and arranges the child at negative pixel offsets. A file-scale editor
  intentionally does not have such a complete measured child. Wrapping Text Editor
  in a bilateral `Scroll_Viewport` would reintroduce the giant-content geometry that
  TE-04 forbids.
- Existing `Scroll_Bar` is likewise correct for exact finite geometric content. Its
  thumb size and drag mapping depend on the exact viewport/content ratio. A lazy
  document has a known byte extent but not an eagerly known total rendered height,
  and byte extent is not rendered height. Do not lie to `Scroll_Bar` by publishing
  bytes, line counts, or a fixed normalized sentinel as logical geometry. No generic
  semantic-range adapter is introduced during TE-A without a concrete need.
- The minimum Text Editor viewport state is therefore **semantic anchor + bounded
  local geometry**. Vertically, retain a 64-bit global UTF-8 byte anchor at a known
  logical-line boundary plus only the local pixel residual needed to position the
  first visible line. The original horizontal byte-anchor proposal was
  specialized by TE-E3i/j's bounded complete-row/common-displacement contract
  in Current Checkpoint; TE-E2c uses that supported envelope. Visible slice
  descriptors retain global source offsets and slice-local Layout indices.
  Document positions never narrow to `Coord`; only already-bounded viewport-local
  distances do.
- Wheel, keyboard, caret-reveal, and selection auto-scroll are sufficient for the
  first Text Editor scrolling slice and operate by advancing semantic anchors through
  bounded nearby discovery. Crossing an undiscovered newline or an extremely long
  line may require additional bounded I/O/index work; one event-loop opportunity
  must not scan an arbitrarily long remainder. The operation remains pending or
  advances incrementally rather than holding Widget LCBS for the scan.
- A proportional visual scrollbar for the complete lazy document is deliberately
  not part of the first TE-C slice. It may be added only after a concrete interaction
  contract defines what the thumb means when rendered line count/height is not fully
  known. At that point reuse existing Scroll_Bar presentation/arithmetic where the
  semantic contract permits it, or add the smallest explicit semantic-range adapter;
  do not reinterpret the current geometric `Scroll.Context`.
- This model remains stable at 4 GiB and 4 TiB because persistent navigation uses
  `Text_Input.Offset`/equivalent unsigned 64-bit document positions, while all
  renderer/layout coordinates remain bounded around one viewport. No production
  Scroll API or Widget source was changed by TE-A3.

#### TE-A4. Lifetime, Work, And Portable File-I/O Contract

Audit Widget/Session lifetime rules, worker admission/teardown, file-offset types,
seek/read/write primitives, short-I/O/error behavior, and sparse/synthetic test
options on maintained targets. No Text_Editor-specific worker is introduced unless
this audit proves the existing Session-owned facilities cannot satisfy the required
ownership boundary.

**Exit:** document lifetime/revision handoff and portable 64-bit-safe file-I/O
requirements sufficient for headless tests without Display/Session initialization.

**TE-A4 findings — 2026-09-13:**

- `Guiyom.Text_Document` remains independently usable and testable with no Session,
  Display, Renderer, Window, or event loop. Its core open/read/edit/save operations
  are synchronous headless operations. A GUI consumer that cannot tolerate a
  blocking source operation invokes those operations from explicitly owned work;
  the document package itself does not create hidden tasks.
- Text Editor does not need a private worker pool. Session already owns a lazily
  initialized bounded blocking-work executor (two workers, eight pending jobs). Its
  internal contract transfers one work-item owner, begins potentially blocking work
  without Widget/LCBS authority, permits an explicit lifetime hold, and allows only a
  validated bounded publication afterward. TE-C should reuse that boundary and add
  its own small in-flight/generation policy only when concrete viewport/save work
  requires it. No worker may retain a naked borrowed Widget or document pointer.
- Document lifetime must therefore provide an explicit hold/lease independent of a
  Text Editor Widget. A worker captures the document revision plus a bounded read or
  materialization request while the document is live, owns one document hold while
  outside Widget LCBS, and rejects/ignores stale publication when the expected editor
  or document revision no longer matches. Widget destruction closes new work
  admission before releasing its document hold; Session shutdown already closes new
  worker admission and drains admitted work.
- Potentially slow source I/O must not run while Widget LCBS is held. TE-B should also
  avoid holding the document's structural mutation boundary across an arbitrarily
  slow file read: capture a bounded immutable read plan under document authority,
  perform source reads after releasing that authority, and return the captured
  document revision with the result. TE-A5 must bound the number of spans in one
  plan so fragmentation cannot turn a viewport read into unbounded work.
- A FreeBSD 15.1/GNAT 16 probe under ignored `build/tmp/te-a4` confirms that
  `Ada.Streams.Stream_IO.Count` and `Ada.Directories.File_Size` both have 63-bit
  positive ranges through `9_223_372_036_854_775_807`; seeking, sparse-writing,
  reopening, and reading one byte at offset `2**42` succeeded with resulting size
  `4_398_046_511_105`. This proves the maintained FreeBSD runtime has no 32-bit
  file-offset barrier before the 4 TiB target. The sparse probe deletes its file.
- That probe does **not** freeze `Ada.Streams.Stream_IO` as the cross-target file
  contract. Its filename surface is `String`, while Guiyom already promises exact
  POSIX byte paths and exact Windows UTF-16 code-unit paths through File Dialog. A
  headless document must not reconstruct a Windows path through lossy display text.
  TE-B therefore needs only a private target-selected native-file primitive with:
  exact POSIX-byte / Windows-UTF16 open, 64-bit size, bounded positional read,
  bounded sequential output write, explicit close, and explicit error mapping.
  Separate `open_posix`/`open_windows` entry points are sufficient initially; do
  not refactor File Dialog or create a filesystem provider merely to share a path
  value. Windows native 64-bit/path behavior remains a target acceptance gate.
- Source handles are immutable input authorities after open; the edit structure
  never writes the source in place. Persistence emits a separate output stream in
  bounded chunks. This avoids corrupting source-backed pieces during a failed save.
  Same-path replacement/atomic rename/crash recovery remains outside the first
  headless storage slice as already stated by TE-05; first persistence tests may
  materialize to a distinct destination and preserve dirty state on any failure.
- Test seams remain headless and bounded. Real sparse files prove maintained-host
  seek behavior; a private synthetic seekable source may be admitted only if TE-A5
  needs deterministic 4 TiB read-plan/work accounting independent of filesystem
  sparse-file support. Such a seam is test/storage plumbing, not a public provider.

#### TE-A5. Storage/Index Decision And TE-B Freeze

Compare only storage representations that satisfy evidence from TE-A1..A4. The
choice must support file-backed untouched ranges, bounded local edits, lazy line
knowledge, bounded reads, and save materialization without whole-file RAM. Reject
structures whose ordinary operation predictably becomes linear in total untouched
bytes or all prior edits.

**Exit:** freeze the minimum `Guiyom.Text_Document` public/private contract, chosen
representation, measurable resource/work invariants, deterministic test seams, and
exact first TE-B implementation slice. Only then may TE-B production code begin.

**TE-A5 decision — 2026-09-13:**

The selected storage representation is a **file-backed piece table indexed by a
deterministic order-statistic AVL tree**. This is the minimum representation found
in the repository audit that satisfies TE-02 without inventing a provider, database,
whole-file mapping requirement, or full-file line index.

Rejected alternatives:

- one `String`, gap buffer, or contiguous growable buffer: local edits near the
  beginning require copying/materializing trailing content and untouched source bytes
  become resident;
- vector or linked-list piece tables: insertion/search after sustained fragmentation
  predictably becomes O(all prior pieces) for ordinary edits;
- whole-file rope leaves containing owned text: untouched source becomes memory-owned
  unless it degenerates back into source-backed pieces;
- whole-file mmap as the authoritative representation: violates the required bounded
  portable fallback and does not solve edit indexing; and
- randomized treaps or a new generic B-tree framework: no current consumer needs the
  randomness/framework complexity. A private deterministic AVL is sufficient.

Frozen piece-tree contract:

- One live piece references either an immutable original-source span or an immutable
  inserted edit block. It stores a 64-bit backing offset and 64-bit byte length.
  Tree nodes cache subtree byte length and AVL height; checked aggregate arithmetic
  rejects overflow before publication.
- Opening a non-empty source creates one source piece regardless of file size; opening
  performs no content scan. Empty input has an empty root. Document extent is the
  root aggregate and uses the same unsigned 64-bit byte domain as `Text_Input.Offset`.
- Lookup by document offset is O(log P) for P live pieces. Splitting a piece adjusts
  backing offsets without copying source/edit bytes. Replacement uses two positional
  splits plus concatenation/rebalancing; work is O(log P + R), where R is metadata
  for live pieces actually removed/coalesced, never all untouched file bytes. Large
  deletion across deliberately fragmented metadata may scale with that affected
  metadata and is not falsely claimed constant-time.
- Adjacent pieces backed by the same immutable store and contiguous backing offsets
  coalesce immediately. This prevents ordinary split/rejoin cycles from retaining
  avoidable fragmentation. No deleted tree nodes are retained as implicit undo
  history. Undo/redo is outside the initial contract.
- One inserted replacement is UTF-8 validated and bounded to 1,048,576 bytes, matching
  the existing Text_Input aggregate text bound. Its immutable edit block may be
  referenced by multiple split pieces and is reclaimed when no live piece references
  it. Memory may scale with currently live inserted text and live edit metadata, but
  never with untouched source bytes merely because the file is open. A disk-backed
  edit spill store is deferred until a concrete workload proves this explicit cost is
  unacceptable.
- A materialization/read step handles at most 1,048,576 output bytes and at most 256
  piece spans before returning progress. The byte limit matches the existing bounded
  text snapshot scale; the independent span limit bounds pathological syscall/copy
  count when one visible byte per piece has been manufactured by edits. Callers may
  continue from the returned global offset. Read-plan creation is O(log P + bounded
  spans), copies immutable descriptors under document authority, and performs source
  I/O after releasing that authority.
- Source UTF-8 is not eagerly validated. Incoming inserted blocks are fully validated;
  consumed source windows are validated in bounded chunks with enough overlap to
  decide scalar boundaries. Global edit boundaries are checked without narrowing to
  `Natural`. Invalid source encoding returns an explicit non-mutating result.
- No mandatory newline count is stored in every source piece and no full-file line
  count is computed. Bounded line discovery operates on the same range-read path.
  Active Text Editor views retain only bounded nearby line anchors/cache state; any
  future document-level sparse checkpoint cache must have an explicit finite budget
  and may be discarded without changing document semantics.
- Persistence traverses live pieces in order and emits bounded chunks. Original source
  spans are read from the immutable source; inserted blocks are copied directly. Save
  output is a distinct stream for the initial slice, so a failed write cannot corrupt
  still-referenced source content. Dirty state clears only after complete successful
  materialization of the expected document revision.
- Committed document revision begins nonzero and advances once per accepted logical
  document mutation. Overflow is rejected before mutation. Editor/input revision and
  focus activation remain separate as frozen by TE-A1.

Frozen implementation boundaries:

- `Guiyom.Text_Document` is the eventual headless owner. It owns the piece-tree root,
  immutable source/edit backing lifetimes, document revision/dirty state, and its own
  synchronization/lifetime hold. It imports no Widget/Session/Display/Renderer package.
- The AVL is private implementation machinery, not a generic public container. The
  repository has no existing weighted balanced tree to reuse.
- A private native-file primitive provides exact native path open, 64-bit size,
  bounded positional read, bounded output write, and close. It is not a plugin/provider.
- Deterministic tests may use a private synthetic source to assert 4 GiB/4 TiB offsets,
  bounded read plans, failures, and accidental out-of-range reads without allocating
  huge files. Real sparse-file acceptance remains a separate maintained-target check.
- The Guiyom-local TE-PC2..TE-PC4 Typography prerequisites and TE-C1..TE-C5 bounded
  presentation/navigation/caret/pointer-admission work are complete. The former external
  TE-PC1 Cim snapshot handoff completed at `5cf336e`, and the Guiyom-local native
  text-input integration subsequently completed on 2026-09-24.

**TE-B implementation slices:**

1. **TE-B1 — piece-tree nucleus — complete 2026-09-13.** Added only the private
   deterministic AVL piece index and white-box deterministic tests: source/edit span
   descriptors, checked aggregate extent, offset lookup, split/concat/coalesce,
   replacement of metadata ranges, and 4 GiB/4 TiB arithmetic/fragmentation
   invariants. No native file I/O, Widget, Session, Typography, or public SDK addition
   entered this slice.
2. **TE-B2 — headless document + bounded source read — complete 2026-09-13.** Added
   the document owner, retained Hold lifetime, private native/synthetic source,
   open/extent/revision, bounded read-plan/materialization, and bounded source UTF-8
   scalar-boundary validation. Opening performs no source-content read or whole-file
   scan/index.
3. **TE-B3 — inserted content + atomic edits — complete 2026-09-13.** Added
   immutable reference-counted edit blocks, range replacement, and ordered <=64-edit
   transaction publication with bounded UTF-8/range staging and recoverable allocation
   complete before the authoritative root/revision changes.
4. **TE-B4 — bounded line discovery and persistence — complete 2026-09-13.**
   Bounded forward discovery from a known semantic line anchor reuses the 1 MiB /
   256-span read limits and publishes at most 256 global starts immediately after LF
   bytes. Distinct-destination materialization emits the same bounded read chunks,
   preserves primary/cleanup failures separately, and clears dirty state only after a
   complete expected-revision snapshot is closed successfully.

**TE-B1 completion evidence — 2026-09-13:**

- Added implementation-only `Guiyom.Text_Document_Piece_Tree`; it is absent from the
  Ada SDK allowlist and `rake verify-ada-sdk-interface` passes. The package has no
  Text_Input, Widget, Session, Display, Renderer, Typography, Clair, or native-file
  dependency; its only non-runtime dependency is the root `Guiyom` namespace plus
  `Interfaces`.
- One AVL node owns one non-empty source/edit piece and caches subtree bytes, piece
  count, and height. Piece/backing ranges and document aggregate arithmetic reject
  overflow before structural publication. Recoverable node allocation needed by a
  replacement is completed before the first split mutates the authoritative root;
  internal invariant failures remain fail-fast rather than pretending rollback.
- Insertion/deletion replacement uses positional AVL split + concatenate. Boundary
  concatenation immediately coalesces adjacent pieces only when kind/backing match and
  backing offsets are contiguous. Deleting an inserted span between two source halves
  therefore returns to one source piece instead of accumulating historical metadata.
- Deterministic tests cover default empty state, one-piece 4 TiB extent, lookup at the
  4 GiB boundary and the final 4 TiB byte, replacement across 4 GiB, source
  recoalescing, invalid-range and aggregate-overflow non-mutation, 4,096 deliberately
  fragmented inserts with logarithmic height, complete 4 TiB deletion, and a bounded
  2,000-operation deterministic linear-model comparison over mixed inserts/deletes.
- The committed suite was generated into the existing Guiyom test registry and run
  through an isolated Clair Reporter executable linked only against already-built
  Clair release archives: 1/1 suite, 8 cases, 25/25 assertions, zero failures. The
  production unit also compiles warning-as-error under the actual Guiyom GPR debug
  and release profiles when selected alone. The committed test body passes direct
  warning-as-error code generation.
- Independent `build/tmp` validation runs a 20,000-operation deterministic linear
  model under both debug/assertion and release optimization: both finish at 624 live
  pieces, AVL height 11, with every global-byte lookup matching the model. Separate
  debug/release contract smoke covers 4 GiB replacement, source recoalescing, invalid
  range/overflow failure atomicity, whole 4 TiB deletion, and insertion into an empty
  tree. Valgrind reports zero invalid accesses and zero definite/indirect leaks for
  those headless runs.
- FreeBSD ASan was attempted only for the temporary harness but the installed runtime
  rejects the host PIE/ASLR combination (and leak detection is unsupported), so no
  sanitizer claim is made. Valgrind supplies the memory-safety evidence for TE-B1.
- A canonical full `guiyom_tests.gpr` run was deliberately not allowed to rebuild an
  adjacent Clair debug/test-support profile in this Guiyom-only conversation. The
  targeted suite above exercises the committed test code itself using existing
  read-only Clair artifacts. This environment boundary does not broaden TE-B1 scope.

**TE-B2 completion evidence — 2026-09-13:**

- Added implementation-only `Guiyom.Text_Document` over the TE-B1 piece tree. The
  package has no Widget, Session, Display, Renderer, Typography, Clair, or backend
  dependency and remains absent from the Ada SDK allowlist. `Context` is the serialized
  owner-side admission handle; explicit limited `Hold` values retain the control/source
  lifetime for deferred work. Closing the Context stops new Hold admission while
  already-admitted Holds remain valid until release/finalization.
- Native source open is metadata-only: POSIX uses exact non-NUL byte paths plus
  `open`/`fstat`, Windows uses exact UTF-16 code units plus `CreateFileW`/
  `GetFileSizeEx`, and neither path reads or scans source content. Native path input
  is itself bounded to 256 KiB of storage before scanning/copying. POSIX materialization
  uses positional `pread`; the Windows implementation uses an owner-local native lock
  around 64-bit seek/read so no shared file-cursor race escapes the source owner.
  Windows code is implemented but was not cross-compiled or runtime-tested on this
  FreeBSD host because no Windows cross compiler is installed.
- A read plan is captured under the document structural gate and copied into a fixed
  256-entry descriptor value before that gate is released. Actual potentially blocking
  source I/O then runs without structural authority. One call returns at most
  1,048,576 bytes and at most 256 spans; `next_offset` explicitly continues incomplete
  work. The 1 MiB materialization scratch buffer is a bounded heap allocation rather
  than a large task-stack object. Source/I/O/resource failures publish no partial data.
- Synthetic sources represent arbitrary 64-bit extents through a bounded repeated
  pattern. A 4 TiB synthetic source configured to fail every read still opens, reports
  extent/revision, and acquires a Hold successfully; the failure appears only at the
  first actual read. This proves the headless open path performs no eager source read,
  UTF-8 validation, newline scan, or whole-file index construction.
- Global UTF-8 scalar-boundary validation reads at most four bytes on each side of the
  requested position through the same bounded read path. Tests cover ASCII and valid
  two-/three-/four-byte scalars plus overlong, surrogate, truncated, and stray-
  continuation encodings. Invalid source encoding is explicit and does not silently
  rewrite bytes.
- Deterministic tests cover the one-MiB byte continuation, the 256-span continuation
  over deliberately fragmented noncontiguous source pieces, invalid-range and I/O
  failure non-publication, empty source, owner-close/Hold retention, and malformed UTF-8.
  A separate maintained-target native fixture covers real file open/positional read.
  The generated Guiyom registry contains `Tests.Text_Document`,
  `Tests.Text_Document_Native`, and the existing piece-tree suite.
- A standalone Guiyom-only contract harness exercises the production package without
  building adjacent repositories. Debug and release runs pass all of the above plus a
  real FreeBSD sparse-file read at zero-based offset `2**42`. A 2,000-cycle
  open/Hold/close/retained-read/release stress also passes. Valgrind reports no errors
  and no definite/indirect leaks for the debug harness.
- The production Ada unit and native C shim compile warning-as-error under the actual
  Guiyom GPR debug and release profiles. The committed test/tester bodies pass direct
  warning-as-error semantic compilation, `git diff --check` is clean, and
  `rake verify-ada-sdk-interface` passes. The canonical full test runner remains
  intentionally uninvoked here because its current Clair test-support profile would
  cause adjacent-repository compilation, which is outside this Guiyom-only scope.

**TE-B3 completion evidence — 2026-09-13:**

- `Guiyom.Text_Document_Piece_Tree.Piece` now retains an immutable edit block through
  a private protected reference count. Splitting a piece or copying it into a read
  plan retains that backing; deleting/coalescing/finalizing pieces releases it, and
  the final live reference reclaims both payload and control. Source pieces pay no
  reference-count synchronization because their edit reference is null. No document-
  global edit registry, history scan, task, cache, or spill manager was added.
- `replace_many` is bounded to 64 sequential replacements. It validates every range
  and aggregate extent first, then preallocates at most three AVL nodes per active
  replacement (192 maximum) before the first root mutation. A named allocation
  exception exists only for this prepublication node-allocation phase; unexpected
  failures after mutation begins remain fail-fast instead of being reported as a
  recoverable resource failure.
- `Guiyom.Text_Document.apply_edits` accepts sequential coordinates matching the
  existing Text_Input/Text_Field transaction convention. Aggregate inserted text is
  capped at 1,048,576 bytes and every inserted block is fully UTF-8 validated. A
  bounded temporary metadata tree models earlier edits so later ranges are checked
  against the document they actually see; source boundaries map back to the captured
  pre-transaction document and staged edit boundaries include split backing offsets.
- All immutable edit payloads are allocated before authoritative structural authority
  is reacquired. The commit gate then rechecks expected revision, original extent, and
  edit-backing generation before `replace_many`; success advances the document
  revision exactly once and sets dirty state. Stale revision, invalid UTF-8/range,
  >64 edits, >1 MiB aggregate insertion, revision overflow, backing-ID exhaustion,
  and recoverable preallocation failure leave authoritative state unpublished.
- Read plans now copy the complete private piece descriptor. This keeps edit backing
  alive after the structural gate is released, including when another admitted owner
  edit deletes that piece before materialization finishes. Source I/O remains outside
  structural authority and the existing 1 MiB / 256-span read budgets remain intact.
- Committed deterministic tests cover single and ordered multi-edit publication,
  sequential UTF-8 boundaries after a staged edit split, source-scalar split rejection,
  later-invalid transaction atomicity, malformed inserted UTF-8, edit-backing split/
  delete lifetime, 65-edit and >1 MiB limits, revision overflow, 4 GiB-position insert
  into a 4 TiB document, piece-tree batch prevalidation, and concurrent reader/writer
  revision consistency. The final test/tester bodies pass warning-as-error semantic
  compilation.
- A Guiyom-only standalone harness passes under debug/assertion and release codegen.
  It additionally covers an exact 1 MiB successful edit, a full 64-edit transaction,
  2,000 repeated edit/split/read lifecycles, a 500-write/2,000-read concurrent backing-
  lifetime stress, and the maintained FreeBSD sparse native read at `2**42`. Valgrind
  Memcheck reports zero errors and zero definite/indirect/possible leaks; Helgrind
  reports zero thread errors for the same concurrent harness.
- An independent deterministic linear-model stress applies 5,000 successful
  transactions of one to four sequential insert/delete/replace edits and compares the
  complete document through bounded read continuation after every transaction. Debug
  and release both finish at 984 bytes, 597 live pieces, and revision 5001 with exact
  byte equality and a valid AVL. Memcheck over that fragmented run reports zero errors
  and zero definite/indirect/possible leaks.
- `rake verify-ada-sdk-interface` and `git diff --check` pass. A selected-unit
  `guiyom_objects.gpr` attempt was stopped when its imported Clair project setup would
  cross this Guiyom-only repository/build boundary; no Clair tracked changes resulted.
  TE-B3 therefore claims the successful Guiyom-only debug/release warning-as-error
  codegen/link runs above, not a canonical aggregate GPR/full-test run.


**TE-B4 line-discovery evidence — 2026-09-13:**

- Added implementation-only `discover_line_starts` over the existing bounded read
  path. A caller supplies a known 64-bit semantic anchor and requested forward range;
  one call examines at most the existing 1 MiB / 256-span opportunity and publishes
  at most 256 global byte anchors immediately after LF (`0x0A`). UTF-8 cannot encode
  LF as a continuation byte, so delimiter discovery does not require a second decoder
  or line-index structure.
- No mandatory full-file line count/index, reverse index, document-global line cache,
  task, or provider was added. An extremely long line advances through `next_offset`
  in bounded opportunities, while active views remain responsible for retaining only
  nearby anchors as frozen by TE-A3.
- Committed deterministic coverage checks ordinary/empty-line anchors, the 256-anchor
  publication bound, and a 4 TiB newline-free synthetic source that advances exactly
  one `MAX_READ_BYTES` opportunity. A Guiyom-only debug/release harness additionally
  covers edit-backed line breaks; both profiles pass. Valgrind Memcheck reports zero
  errors and zero definite/indirect/possible leaks for the debug harness.

**TE-B4 persistence evidence — 2026-09-13:**

- `materialize_posix` / `materialize_windows` operate on an already-admitted `Hold`,
  matching the TE-A4 deferred-work lifetime contract. A stale expected revision is
  rejected before destination creation; each bounded read verifies its captured
  revision again, and a final revision/extent gate runs after output close before dirty
  state may become false.
- The initial persistence surface is deliberately distinct-destination only. POSIX
  uses `O_CREAT | O_EXCL` and Windows uses `CREATE_NEW`, so an existing destination is
  reported as `Already_Exists` and is never truncated. Same-path replacement, rename,
  crash recovery, autosave, and external-change merging remain deferred by TE-05.
- Output uses the existing at-most-1-MiB / 256-span read opportunities and bounded
  sequential native writes; save memory therefore does not scale with document size.
  Source-backed pieces remain immutable and the original source is never written.
- Failed read/write/stale completion aborts the newly created destination and leaves
  document content, revision, and dirty state unchanged. The API publishes the primary
  `result` separately from `cleanup_result`, so close/unlink/delete cleanup failure
  cannot overwrite the causative save failure. Success clears dirty state only after
  complete materialization of the expected revision.
- Native FreeBSD regression coverage includes successful mixed source/edit output with
  the source unchanged, existing-destination rejection, stale rejection before file
  creation, empty-document output, and an induced source short-read that removes the
  partial destination while preserving revision/dirty state. The committed native
  test body passes warning-as-error semantic compilation.
- A Guiyom-only debug/release persistence harness additionally crosses a deliberately
  fragmented 300-span document, verifies a synthetic 4 TiB source fails in its first
  bounded read opportunity without leaving an output, and races materialization with
  a newer edit. Both profiles pass; Valgrind Memcheck reports zero errors and zero
  definite/indirect/possible leaks, and Helgrind reports zero thread errors.
- The native C source/output primitive compiles with `-Wall -Werror` in debug and
  release optimization, the Text_Document/tester/committed generic and FreeBSD-native
  test bodies pass warning-as-error semantic compilation, and
  `rake verify-ada-sdk-interface` passes. The Windows output branch is implemented but
  remains target-unverified on this FreeBSD host because no Windows cross compiler is
  installed. No canonical full test run is claimed where doing so would build the
  adjacent Clair repository from this Guiyom-only conversation.

TE-A, TE-B1..TE-B4, TE-C1..TE-C5, and TE-D are complete. The Guiyom snapshot half of
TE-PC1 and the sibling Cim `5cf336e` snapshot ABI handoff are complete. TE-PC2 through
TE-PC4 are complete. The maintained FreeBSD X11/XCB interaction acceptance closes the
4 TiB architecture target; Text_Editor native-input integration is the remaining active
TE-PC1 work.

### TE-B. Headless Document Core

Implement and validate the minimum `Guiyom.Text_Document`: 64-bit-safe
file-backed access, bounded reads, range replacement, revision, incremental
newline/position knowledge, and bounded persistence. Keep deterministic tests
independent of GUI initialization.

### TE-C. Text_Editor Widget

Implement `Guiyom.Widget.Text_Editor` over the proven document boundary with
caret/selection, viewport navigation, bounded visible-range layout/rendering,
and existing Text_Input/Cim integration.

#### TE-C1. Read-only viewport and stable shaping-segment skeleton — Complete 2026-09-14

TE-C1 adds the first implementation-only `Guiyom.Widget.Text_Editor` leaf without
expanding the first-release Ada SDK. The Widget retains one document Hold, accepts one
known logical-line start plus horizontal document anchor, stages a stable TE-PC4 shaping
segment, and publishes one retained paragraph resource through the existing
`Layout -> Paragraph_Reference -> Render_Batch` path. Editing, selection, Cim, a generic
cache, a scrollbar, and a Text_Editor-private worker pool remain absent.

The staging path is bounded more tightly than the document maximum: one candidate shapes
at most 64 KiB, the line-relative nominal stride is 65,533 bytes so forward UTF-8
scalar-boundary correction has three bytes of reserve, and document reads are requested
in at most 4 KiB quanta. The existing Text_Document 1 MiB / 256-span limits remain hard
outer bounds. A first LF terminates the candidate early. Same document revision, logical
line start, and segment ordinal therefore select the same byte interval independently of
horizontal viewport motion. The shaped segment width is deliberately not published as
intrinsic Widget width because it is viewport-local presentation state rather than full
content geometry.

`set_viewport_anchor` retains Widget storage, captures request/factory/Theme authority
under exact LCBS, pins the exact Text Layout Provider, and derives an independent staging
Hold. File reads, UTF-8 validation, Layout creation, Skia paragraph construction, and
shaping run after LCBS is released. Publication reacquires exact LCBS and revalidates Widget
lifecycle, request generation and anchors, factory identity/generation, Theme
boundary/revision/generation, and document revision before swapping one immutable
paragraph token. Stale candidates are discarded without replacing the prior committed
resource. DCTR gains no transport; EBRA continues to carry only retained paragraph resources.

TE-C1 also extends the existing Text_Document lifetime contract minimally: an admitted
Hold can derive another bounded Hold after Context owner admission has closed. Context to
Hold admission still closes normally; Hold to Hold derivation uses the existing reference
count with explicit exhaustion and permits already-admitted deferred work to retain the
source safely. A direct regression proves the derived Hold survives release of its source
Hold.

Deterministic Text_Editor coverage proves 4 GiB-adjacent and 4 TiB positions after owner
Context close, a four-byte UTF-8 scalar crossing the nominal shaping grid, stable segment
identity under repeated viewport movement, 256-span read-plan continuation, existing
Render_Batch paragraph ownership, LCBS availability while staging is paused, stale document
revision rejection, and logical destruction while staging owns retained lifetime. Debug
and release full runners each execute 105 suites / 636 cases with **3,155/3,155 assertions
passing**; the 22 suite errors are the unchanged Sonbal XCB/display authorization
environment boundary, with zero assertion or diagnostic failures. Debug/release
warning-as-error builds, demo builds, Skia smoke, and the Ada SDK verifier pass. A
targeted 5-case/26-assertion Text_Editor runner reports zero Helgrind errors. Memcheck
reports no invalid read/write or uninitialized-access defect in the TE-C1 path; its
nonzero leak result is confined to two definite-loss contexts originating in the external
Fontconfig font-matching stack, so no zero-leak claim is made for that process.

**Status:** complete. TE-C2 and TE-C3 subsequently completed. This phase has no
current resume; use the Current Checkpoint and [portfolio index](README.md).

#### TE-C2. Bounded multi-line read-only viewport window — Complete 2026-09-14

TE-C2 extends the TE-C1 single-segment leaf into one bounded vertical read-only viewport
without introducing a document-global line index or giant pixel-space content extent. The
Widget commits one 64-bit semantic first-line byte anchor plus one bounded local pixel
residual and the arranged viewport height. A candidate owns at most 256 fixed line metadata
entries, at most 256 retained paragraph tokens, and at most the existing 1 MiB aggregate
staged-text budget. Each logical line reuses the TE-C1 stable <=64 KiB shaping segment.

Candidate construction remains outside Widget LCBS after exact request/factory/Theme/geometry
authority, Text Layout Provider lifetime, and a derived document Hold are captured. Short
lines do not duplicate source I/O: when segment staging already observes LF, the next
semantic line anchor is exactly `actual_end + 1`. Only an extremely long line without LF
falls back to bounded `Text_Document.discover_line_starts`, starting after the already
scanned segment and consuming at most 1 MiB of additional discovery work. Failure to cover
the viewport within the aggregate text/discovery/256-entry opportunity returns `Pending`;
it never widens a bound or replaces the last complete committed viewport.

Publication reacquires exact LCBS and revalidates request generation/anchor/residual, factory
identity/generation, Theme boundary/revision/generation, exact viewport height,
and document revision before swapping the complete paragraph-reference list and
fixed metadata set. A stale, pending, invalid, or resource-limited candidate is discarded
outside LCBS. Request generation is publication provenance rather than render validity, so a
rejected same-geometry request does not blank the last complete viewport. Factory, Theme,
or geometry changes still invalidate incompatible committed presentation.

DCTR gains no command, queue, or recovery mechanism. LCBS owns only the bounded semantic
viewport state and one atomic committed-candidate swap. EBRA still receives only independent
retained `Paragraph_Reference` tokens through the existing `Render_Batch` side list; a new
`Render_Resources.acquire (Paragraph_Reference_List, index, target)` primitive merely
retains an existing control block so drawing can hand off one list entry without moving the
list owner's token. A direct ownership regression proves list cleanup and the acquired token
release the native/provider resource exactly once.

Deterministic Text_Editor coverage now includes dense short and empty lines, repeated
identical viewport requests, valid/invalid first-line pixel residuals, 4 GiB-adjacent and
4 TiB anchors after Context close, UTF-8 segment-grid boundaries, 256-span document
fragmentation, the 256-paragraph ceiling, a newline-free synthetic 4 TiB line that returns
`Pending`, the 1 MiB aggregate staged-text ceiling (17 x 60,000-byte lines accepted and the
18th rejected atomically), multi-paragraph Render_Batch ownership, stale revision while
staging, LCBS availability during staging, and teardown with admitted work. Debug and
release full runners each execute 105 suites / 641 cases with **3,173/3,173 assertions
passing**; the 22 suite errors remain the unchanged XCB/display authorization environment
boundary, with zero assertion or diagnostic failures. Debug/release warning-as-error test
builds, demo builds, Skia smoke, and Ada SDK verification pass. The targeted Text_Editor
runner passes 9 cases / 41 assertions with zero Helgrind errors. Memcheck reports no
invalid read/write or uninitialized-use defect; its nonzero process-wide leak result is
confined to external/process-global GLib type registry, Skia strike arena, and Fontconfig
font-matching cache paths, so no zero-leak claim is made.

**Status:** complete. TE-D later closed the remaining native interaction gate.

#### TE-C3. Bounded semantic vertical navigation and previous-line discovery — Complete 2026-09-14

TE-C3 makes the TE-C2 viewport vertically movable without introducing whole-document pixel
geometry, a full-file line index, a worker pool, or a cache. `Guiyom.Text_Document` now
provides bounded previous-line discovery from an exclusive semantic byte boundary. Its
private backward read-plan captures the suffix nearest that boundary rather than reusing the
forward-prefix plan, which is essential when the 256-span cap is reached before a highly
fragmented range can be read in full. One opportunity remains capped at 1 MiB / 256 spans /
256 returned anchors. Anchors are nearest-first, byte zero is represented explicitly when
reached, and `next_offset` resumes strictly before already inspected bytes.

`Text_Editor.move_viewport_lines` accepts at most 256 logical lines per request. Positive
movement first consumes already committed TE-C2 line metadata and then uses bounded forward
discovery only when it crosses the committed window. Negative movement excludes the current
line delimiter and uses the new nearest-first backward discovery. An extremely long
predecessor or successor returns `Pending` with a tiny owner-local continuation; repeating
the same request resumes from that semantic offset, while a different request restarts from
the still-committed viewport. Only a fully resolved target is restaged and published. Actual
movement resets the first-line pixel residual to zero; BOF/EOF clamp without inventing a
content height, and a zero-delta request is a no-op only when a compatible committed
viewport still exists.

Navigation source discovery, long-line continuation, and target viewport shaping all run
outside Widget LCBS. The navigation state records the exact originating request/published
generations, document revision, and viewport height. Target restaging is admitted only from
that exact provenance, then reuses the TE-C2 factory/Theme/lifecycle/document revalidation
before publication. Revision changes, geometry replacement, direct competing viewport
requests, or teardown reject the in-flight navigation without replacing the last complete
viewport. No new DCTR command/recovery path or EBRA resource mechanism is introduced; renderer
execution still receives only the existing retained paragraph side list.

Deterministic document coverage proves nearest-first dense/empty-line anchors, the 256-anchor
and 256-span continuation boundaries, exact 4 GiB/4 TiB offsets, and a predecessor longer
than one MiB completing over multiple bounded opportunities. Text_Editor coverage proves
line and multi-line movement across committed-window edges, residual reset and BOF/EOF
clamping, the 256-line request ceiling, exact 4 GiB/4 TiB round trips, a long predecessor
that remains atomic across `Pending` then resume, document-revision and viewport-geometry
races, teardown with admitted navigation, and 2,000 alternating moves while one committed
paragraph resource remains bounded.

Debug and release full runners each execute 105 suites / 646 cases with **3,210/3,210
assertions passing**; the 22 suite errors remain the unchanged XCB/display authorization
environment boundary, with zero assertion or diagnostic failures. Debug/release
warning-as-error test builds, demo builds, Skia smoke, and Ada SDK verification pass. The
targeted Text_Editor runner passes 13 cases / 70 assertions and Helgrind reports zero race
errors. Memcheck reports no invalid read/write or uninitialized-use defect in the TE-C3
path; its nonzero leak result remains confined to external/process-global GLib type
registry, Skia strike arena, and Fontconfig font-matching/cache paths, so no process-wide
zero-leak claim is made.

**Status:** complete. TE-D later closed the remaining native interaction gate.

#### TE-C4. Bounded caret hit testing and interaction geometry — Complete 2026-09-14

The smallest caret-interaction nucleus is implemented without retaining live Layouts for
every committed viewport line. One `place_caret_at` opportunity captures only exact
committed line/segment metadata, viewport geometry, factory/Theme identity, document
revision, and publication provenance under LCBS. Outside LCBS it retains the exact Provider and
document lifetime, stages only the already-frozen <=64 KiB shaping segment, creates one
temporary Layout, performs the TE-PC2 direct UTF-16 hit query plus adjacent-scalar range
geometry, maps the result back to a checked global UTF-8 document offset, destroys the
temporary Layout, and then revalidates the complete authority tuple before publication.
No persistent Layout cache, full-line materialization, second Provider, private worker, or
new DCTR/EBRA path was introduced.

The committed caret records only the global document position, hit affinity, viewport-local
geometry, color, and exact publication/document provenance needed to draw it. Focus gates
caret presentation; viewport replacement, geometry change, factory change, or Theme change
invalidates stale caret state. Same-geometry viewport replacement is also generation-checked,
so slow predecessor work cannot overwrite a newer publication. Temporary-layout work keeps
the Widget live pin until the final repaint/invalidation request has been issued, closing the
post-publication teardown gap found during review.

The native button callback is deliberately **not** wired to call `place_caret_at`
synchronously. The byte budget bounds work quantity but cannot bound filesystem latency, so
performing source reads/shaping directly in an input-dispatch opportunity would violate the
large-file responsiveness model on slow or pathological storage. TE-C5 owns that event-path
handoff and must reuse the existing bounded Session blocking-work owner rather than add a
Text_Editor-specific task, queue, or pool. Selection painting, drag selection, keyboard
editing, Cim/native text input, composition, horizontal long-line navigation, and automatic
caret reveal remain later work.

Final deterministic coverage includes dense and empty lines, supplementary UTF-8 scalars
(two UTF-16 units), affinity boundaries, 4 GiB and 4 TiB offsets, stable long-line segment
mapping, coordinates above/below the visible set, document/viewport/geometry/Theme races,
teardown during admitted work, same-geometry viewport supersession, and 10,000 repeated hit
queries with no retained temporary Layout or Provider ownership. Debug and release
warning-as-error builds pass; both full runners execute 105 suites / 650 cases with
**3,240/3,240 assertions passing**, and the 22 suite errors remain the unchanged Sonbal
XCB/display authorization boundary. Debug/release demo builds, Skia smoke, and Ada SDK
verification pass. The final targeted Text_Editor runner passes 17 cases / 100 assertions;
Memcheck reports no memory errors while retaining the already-known external/process-global
GLib, Fontconfig, and Skia cache/registry leak signal, and Helgrind reports zero race errors.

**Status:** complete. TE-D later closed the remaining native interaction gate.

#### TE-C5. Bounded pointer admission — Complete 2026-09-14

Left-button caret placement now reuses the existing Session-owned bounded blocking-work
pool instead of performing document I/O or Text Layout shaping in native input dispatch.
The callback performs only bounded focus/window/session lookup, one Widget live hold, owner-
local request issuance, work-item allocation, and bounded Session submission. Each accepted
work item executes exactly one existing bounded caret-placement opportunity; no Text_Editor-
specific task, worker pool, queue, manager, cache, global state, DCTR command, or EBRA resource
path was added.

Request issuance and accepted publication authority are intentionally separate. A monotonic
owner-local issue generation is assigned before Session submission, while the caret request
authority advances only after the Session accepts that work item. A one-bit per-work protected
handoff prevents a fast worker from running before accepted authority is published. Two
Session workers therefore cannot make worker-start order redefine user input order, and a
queue-saturated rejected click cannot cancel the newest already-accepted caret request.
Older accepted jobs become stale through the existing exact generation validation. Session
queue saturation or shutdown never falls back to synchronous source I/O.

Each admitted work item owns one explicit Widget live hold until `run_blocking` finishes.
Ownership transfer is tracked separately from caller-side cleanup so an exception after
successful Session submission cannot free Session-owned work. Deterministic tests force
worker reordering, exact bounded-queue saturation, rejected-versus-accepted ordering,
Widget destruction while caret work is paused, Session shutdown while a worker is admitted,
and repeated pointer requests. The shutdown test proves Session finalization waits for the
paused work and completes only after the worker drains.

Debug/release warning-as-error builds pass. Both full runners execute 105 suites / 652 cases
with **3,250/3,250 assertions passing**; the 22 suite errors remain the unchanged Sonbal
XCB/display authorization boundary. Debug/release demo builds, Skia smoke, and Ada SDK
verification pass. The targeted Text_Editor runner passes 19 cases / 110 assertions.
Memcheck with leak errors excluded returns success with no invalid-access or uninitialized-
use error; a full leak report still shows only the already-known process/external GLib type
registry, Fontconfig matching/cache, and Skia strike-arena classes. Default Helgrind reports
three lock-order heuristic contexts entirely inside Renderer initialization's
`Ada.Synchronous_Task_Control.Suspend_Until_True` mutex/condvar path when Reference Sessions
are created; rerunning the same 19-case suite with lock-order tracking disabled reports
**zero race errors**, separating actual data-race checking from that runtime heuristic.

**Status:** complete. TE-D later closed the remaining native interaction gate.

### TE-D. Large-File Acceptance — Complete

The repository-side acceptance matrix is complete. It reuses the existing tests rather than
adding an umbrella harness or another large-file mode:

- **Boundary and synthetic scale:** `Text_Document` and `Text_Editor` tests exercise exact
  positions around 4 GiB and 4 TiB, 4 TiB open without source scanning, bounded newline-free
  discovery, large-offset edit/navigation/caret mapping, and stable long-line segmentation.
- **Real native sparse source:** the maintained Linux/FreeBSD native fixture now creates a
  sparse source with its marker at `2**42`, opens it through `open_posix`, verifies the exact
  4 TiB+1 extent, reads the initial bytes, and performs a one-byte positional read at the
  4 TiB marker. The fixture is deleted after the scenario, so the acceptance does not require
  materializing 4 TiB of storage.
- **Fragmentation and bounded work:** document reads cross more than the 256-span budget with
  exact continuation; Text_Editor viewport staging crosses fragmented backing while retaining
  its 1 MiB/256-span and 64 KiB shaping-segment limits.
- **Failure and atomicity:** source-read failure, malformed UTF-8, invalid/over-budget edit
  transactions, revision exhaustion, existing/stale materialization destinations, and failed
  output materialization preserve the last valid authority and do not publish partial state.
- **Lifecycle and concurrency:** retained Holds survive owner close, edit backing survives
  concurrent reads, viewport/caret work rejects stale authority, async caret work holds Widget
  lifetime through teardown, bounded Session admission rejects saturation, and Session
  shutdown drains admitted caret work.
- **Build and regression:** debug/release warning-as-error builds pass. Both full runners
  execute 105 suites / 652 cases with **3,250/3,250 assertions passing**; the same 22 suite
  errors are the pre-existing Sonbal XCB/display authorization boundary. Debug/release demo
  builds, Skia smoke, and Ada SDK verification pass. TE-C5 targeted Memcheck has no non-leak
  memory error; known GLib/Fontconfig/Skia process/global leak classes remain. Lock-order-
  disabled Helgrind reports zero race errors; default Helgrind's three findings are the
  documented Renderer/GNAT `Ada.Synchronous_Task_Control` lock-order heuristic.

The maintained display-backed interaction gate is also complete. The dedicated
`guiyom_text_editor_acceptance.gpr` / `rake text-editor-acceptance` fixture intentionally
pauses worker-side caret staging after a real backend-delivered click, requires a non-focusable
UI control to remain responsive, resumes the worker, and verifies focused caret publication
only after the operator confirms visible caret placement. Debug/release warning-as-error
fixture builds and ordinary test-build pass.

On 2026-09-14 the maintainer ran the fixture directly in the authenticated FreeBSD X11/XCB
session. The viewport reached READY, the real pointer admission reached paused Session work
while UI dispatch remained responsive, and the operator confirmed the visible caret. The final
caret snapshot reported document position 39, x=131, y=19, affinity=Downstream, followed by
`Result: [SUCCESS] native Text Editor pointer/focus/caret acceptance passed.` This closes the
real backend-delivered focus, bounded asynchronous admission, and visible-caret publication
requirements without weakening X authorization or substituting mocks.

**Status:** complete. TE-D and the 4 TiB Text Editor architecture target are fully complete.
The external TE-PC1 Cim 3 snapshot ABI handoff completed at `5cf336e` on 2026-09-22,
and the Guiyom-local native text-input integration completed on 2026-09-24 through the
existing Text_Input/Window/Cim and Session boundaries without parallel input, worker,
queue, or cache machinery.

### TE-E. Interactive completion — Active

The already-validated first-slice interaction goals remain open where the
implementation is narrower than the architecture and document core:

1. **TE-E1 — bounded asynchronous continuation prerequisite — Complete.** Preserve one
   accepted work item across finite discovery quanta, queue pressure, and shutdown
   in the existing Session executor. Current evidence is in Current Checkpoint.
2. **TE-E2 — bounded wheel input — Complete.** Both
   `Scroll_Lines` and `Logical_Distance` use bounded asynchronous semantic
   navigation, with exact variable-height residual calculation for distance.
   Physical native wheel/trackpad acceptance remains separate.
   TE-E2b shared measurement prerequisite is complete: the existing bounded
   document-segment/no-wrap layout operation has one helper so off-viewport
   measurement and viewport construction cannot diverge.
   The helper receives a by-reference caller-owned layout slot: ownership is
   visible to caller cleanup before any raising configuration/measurement call.
   Document/provider leases and paragraph publication stay with the existing
   caller; the helper adds no cache, persistent resource owner, or public API.
   The same navigation owner now retains unpublished scalar anchor/residual
   progress and revalidates exact measurement provenance through final admission.
   Current Checkpoint owns the completed bounds, failure model and evidence.
   **TE-E2c horizontal/diagonal contract.** One existing Wheel_Work owns a
   checked signed pair and one unit. Compatible coalescing accepts zero axes
   and matching nonzero per-axis directions; a direction remains fixed until
   the request settles, including after that axis was consumed. Mixed units,
   either overflow or reversal reject the whole pair without changing accepted
   intent. Each quantum freezes all currently accepted horizontal input and at
   most 256 vertical units. Vertical discovery resolves first; horizontal
   placement and that vertical candidate publish together. Later vertical-only
   quanta preserve H. Atomicity is per complete quantum, not over an entire
   aggregate, and no straight-line diagonal trajectory is promised.

   Horizontal line units use DEFAULT_SCROLL_STEP (40 logical units); logical
   distance is exact. A pair containing horizontal intent requires W > 0;
   zero width rejects the entire pair, preserving dy-only behavior. Positive
   dx admits complete rows through the existing fixed staging budgets. Its
   viewport-local allocation stop is
   max(0, maximum complete visible-row checked cell sum - (W - 1)).
   This is not document width, paragraph advance, an ink envelope or a
   guarantee that wheel alone reveals every caret. Zero-width text remains
   keyboard reachable. If H already exceeds this local stop, positive input
   leaves H unchanged; negative input subtracts toward zero. Pure vertical
   input and resize preserve H. Negative input preserves the current prefix
   or complete-row representation; it does not force promotion or demotion.
   The existing H=0 keyboard path remains the complete-row-to-prefix exit.

   Failed/stale promotion rejects the whole candidate without publishing V,
   H or semantic input. Existing fixed-work/retained-memory bounds, terminal
   Resource_Limited behavior, authority validation, cleanup and Session fairness
   apply unchanged. Active composition continues to reject wheel admission;
   later composition/selection restaging uses the same committed H transform.
   There is no separate horizontal owner, queue, Scroll extent, Protocol or
   formal model. Current Checkpoint owns implementation/test evidence.
3. **TE-E3 — caret navigation and reveal — Active.** TE-E3a revision-capacity
   preflight, TE-E3b exact input-authority fencing and TE-E3c preferred vertical
   x and TE-E3d durable staging/quiescent teardown are complete. TE-E3e
   completes atomic Up/Down reveal from a valid viewport-edge caret using the
   existing Caret_Work continuation and exact keyboard/input authority. Current
   Checkpoint owns its validation. TE-E3f completes bounded hidden semantic-origin
   recovery after wheel/height invalidates derived geometry, with exact input/
   document binding and bounded canonical origin measurement. TE-E3g adds
   exact-offset Left/Right logical-line crossing within the first-segment bound.
   TE-E3h completes hidden Left/Right recovery within the first segment.
   TE-E3i completes shared first-segment horizontal translation and atomic
   keyboard reveal. TE-E3j completes bounded complete-row later-segment
   placement, navigation and atomic keyboard reveal under the fixed-work policy.
   Its provider-geometry follow-on validates adversarial cell/range geometry
   and repairs directional caret-box validation. Current Checkpoint owns bounds,
   seam affinity, failure behavior, evidence and remaining validation limits.
   Preferred-x authority and true EOL remain
   distinct from bounded shaping limits.
4. **TE-E4 — committed selection presentation and interaction — Active.**
   TE-E4a completes the bounded selected-paragraph renderer prerequisite.
   TE-E4b completes bounded committed-selection geometry publication and async
   selection-only restaging with exact input/document provenance. TE-E4c adds
   atomic Shift-arrow extension with stable semantic anchor, exact focus affinity
   and preferred vertical x. TE-E4d1 supplies the pointer authority protocol;
   TE-E4d2 integrates exact live capture retirement/routing. TE-E4d3a repairs
   synchronous focus transition ownership/reentry; TE-E4d3b integrates atomic
   preparation and off-LCBS delivery. TE-E4d3c completes exact provider-start
   reservation and durable Window ownership before foreign activation.
   TE-E4d4a completes pointer-qualified coordinate-selection staging.
   TE-E4d4b completes bounded native drag admission. TE-E4d5 completes bounded
   pointer-driven selection auto-scroll through existing Window temporal
   scheduling and exact Caret_Work publication. Its horizontal/diagonal extension
   shares TE-E2c placement policy and the same bounded atomic publisher. Composition-free presentation
   recovery now covers Session admission and actual staging-slot pressure.
   Active-composition seeds now share Session admission and full-stage recovery
   with exact mixed replacement/claim ownership. Native Shift-click now
   preserves button modifier provenance and semantic anchor through the same
   bounded drag path. Current Checkpoint owns matching-input validation and
   the later-segment placement assessment resume.
   Provider/allocation readiness recovery and cross-Window migration remain open. Do not add a second logical
   caret/selection owner or weaken established native transaction acceptance.

Every input slice must retain exact document/request/viewport/lifecycle provenance,
keep source I/O and layout construction off input dispatch and LCBS, preserve
accepted work under pressure, and define admission rejection without silently
replacing the prior accepted request. The macOS physical-device/IME evidence and
other native gates remain separate. This track does not authorize a proportional
whole-document scrollbar. Text_Editor stays outside the first-release Ada SDK
allowlist. TE-E4a extends the existing renderer command/backend SDK interfaces
for bounded selected foreground painting; it adds no public C API or installed
SDK package.

## Explicitly Deferred Until Concrete Demand

The initial minimum design does not require:

- syntax highlighting, language services, code folding, minimap, or IDE
  features;
- multiple cursors or rectangular selection;
- rich text, embedded objects, or styled-document storage;
- soft wrapping before a bounded reflow design is justified;
- binary/hex editing or arbitrary legacy encodings;
- collaborative editing or concurrent multi-writer document semantics;
- multiple simultaneous Text_Editor views of one document;
- a public document plugin/provider/storage-backend framework;
- a separate standalone text-document library;
- `Clair.Text_Document` or other Clair ownership of editor semantics;
- clipboard-native backend design owned by Text_Editor;
- undo/redo implemented through document snapshots or whole-file copies;
- autosave, journal/crash recovery, file watching, or external-change merging;
- C API exposure; or
- a dedicated accessibility/provider subsystem.

Undo/redo and clipboard integration are normal future editor capabilities, but
any later design must preserve the same large-file bounded-memory contract.
