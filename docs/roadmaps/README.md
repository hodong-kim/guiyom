# Guiyom Roadmap

The time we have is not infinite.

This file is the authoritative portfolio index and owner of the current working
set for the detailed roadmaps in this directory. Open or deferred work keeps a
detailed roadmap only while it needs a durable design/resume owner. Once a roadmap
is complete and its surviving current contract has moved to the appropriate
architecture, policy, API, or feature document, Git history owns the implementation
history and the redundant roadmap shall be removed.

An open roadmap is resumable work, not a FIFO prerequisite. Concrete application,
backend, widget, or safety work may activate the smallest relevant slice.
When a roadmap changes state, update that roadmap before committing and keep this
index synchronized only when portfolio priority or the exact global resume point
changes.

## Completed: Session Lifecycle Observation

The minimal read-only Ada Session observation is implemented and qualified on
FreeBSD and Linux. Its current contract belongs to the
[Runtime model](../architecture/runtime-model.md#6-session-lifecycle-and-display-recovery).
Implementation commit `12680ee0` and qualification record `5f7f5df5` retain
exact evidence and preserved failure history. Each host passed Debug and
Release with 1,530 canonical cases, 53 Session cases, and the isolated failure,
borrowed Host and public consumer gates. The completed roadmap was removed
after contract migration. The snapshot grants no cleanup or quarantine-retry
authority. The current working set is owned by **Active Execution Order** below;
this completed Session contract does not select the next project task.

## Repository-Only Resume

A new conversation shall be able to resume from repository state alone:

1. read `AGENTS.md`;
2. inspect the worktree and recent Git history;
3. read this file;
4. read the detailed roadmap named by **Active Execution Order** when that active work
   has one; and
5. continue from that owner's `Current Checkpoint`, or from this file's exact resume
   when the bounded active gate is intentionally owned here.

Do not reconstruct project state from an earlier chat, cached tool state, or an
execution-session token. Do not inspect or modify `third-party/` unless the user
explicitly authorizes that work.

Current validation context:

- **2026-10-21 AD-12 cross-host automated gates reconciled.**
  Linux XCB Debug/Release canonical/focused, Cocoa Debug/Release focused
  About, and Windows 11 NUC Debug/Release canonical/native/fault gates
  pass on recorded frozen source manifests. FreeBSD both-profile Xvfb
  tests after SAL correction pass 122 suites, 1,354 cases, 133,294
  assertions each. The later source-only Ruby verifier traversal
  refinement has separate local fixture coverage.
  The earlier pre-AD-12 Cocoa full-suite failure was a premature caret
  geometry assertion, not a UTF-16 conversion defect. The test-only fix
  passes full native Cocoa Debug/Release (105 suites, 1,220 cases,
  132,265 assertions), plus eight focused About probes per profile on
  a hash-sealed 1,028-file current Guiyom snapshot with pinned Clair/Cim.
  Actual-worktree FreeBSD Debug/Release also pass 122 suites, 1,354
  cases and 133,294 assertions per profile, with SDK/ABI checks.
  Physical GUI input, Windows C-host hardware click/close and visual
  appearance remain operator-owned. The separate Windows C-host
  machine-input gate is resolved in the later checkpoint below;
  About/Text Input/C API own exact evidence.

- **2026-10-21 post-commit native operator preflight (machine-run only).**
  The pinned current-source macOS Demo/C-host builds pass Debug/Release;
  each profile passes three independent native `performClose` runs and
  three expected-failure runs with full process settlement. Current
  Guiyom FreeBSD Debug/Release Xvfb/XTest Help/About/License/Back/
  Close captures restore exact About and menu pixels (MAE 0).
  Windows NUC Debug/Release Demo bundles remain 13/13 hash-matched,
  while separate verified-archive Windows C-host Debug/Release manual
  sidecars have now been built and staged with complete DLL closure,
  PE/hash checks and a noninteractive launch guard. SSH PowerShell
  is not an interactive GUI desktop. None of these results closes
  the physical native input, visual, or C-host manual click/close
  gates. About and C API own the exact remaining operator actions
  and the separate executable/source evidence.

- **Windows automated validation passes for the captured snapshot.**
  The [C API checkpoint](c-api.md#current-checkpoint) owns both-profile native
  unit/Skia/Form and SDK results, exact dependency provenance, and the qualified
  FreeBSD regression evidence. Interactive Demo and physical/manual Windows
  C-host input/appearance remain operator-owned.

- **2026-10-18 focus-return correction is automated-complete.**
  [Focus indication FR-06](focus-indication.md#current-checkpoint) owns the
  popup/structural return, Tab viewport and menu-contrast changes, passing
  debug/release validation and remaining native acceptance. It does not reopen
  unrelated completed work
  or remove the existing operator-owned platform acceptance gates.

- **2026-10-12 macOS native GUI regressions and deployment-target repair complete.**
  On `<macos-host-alias>` (Guiyom baseline `df90d7e`, native GNAT 16.1/GPRbuild 26),
  an authenticated desktop-account GUI `rake test` originally failed four suites and
  never exited after the summary. The causes were isolated without changing
  DCTR transport, LCBS authority, EBRA ownership, Skia source, or Clair/Cim:
  - `Text_Editor` had a test-only atomic pause-observation race: one concurrent
    staging cleanup could clear another worker's true pause observation.
    The observation now latches until its next explicit tester arm. The
    failing fixture also resumes and drains its own admitted Session work
    before destroying its Window; an unsuccessful bounded drain remains a
    cleanup error and does not discard the first failure. The 100-Session
    initial-focus stress scenario passes on macOS. The old test failure
    had left a Font Manager share and Session tasks alive, causing the
    subsequent `Text_Layout_Skia_Provider` failure and GNAT finalization
    hang; that cascade disappears without changing font lifecycle semantics.
  - `Border_Policy` used a fixed raw 32-bit opaque-red constant even though
    native Skia N32 memory channel order differs by platform. The clipped
    border fixture now samples an independently rendered opaque-red reference
    from the same native surface, retaining inside-clip assertions.
  - `Combo_Box_Popup` assumed six lines of text at 28-point font exceed a
    200-unit viewport. They measured only 180 on CoreText. The fixture now
    uses twelve lines to exercise actual oversized-row scrolling on both
    native text providers without relaxing the scrollbar contract.
  FreeBSD Xvfb Debug and Release `rake test` each pass **120/120 suites,
  1,252 cases, 94,046/94,046 assertions, exit 0**. macOS native GUI Debug
  and Release `rake test` each pass **103/103 suites, 1,118 cases,
  93,034/93,034 assertions, exit 0**, with normal process exit and no
  forced termination. The standalone macOS Darwin fixture passes 50/50
  cases and FreeBSD's Ada SDK, Theme boundary, and C ABI verification passes.
  The earlier uncommitted Darwin Clang target correction is also completed:
  native Skia uses an explicit `--target=arm64-apple-macos27.0.1` instead
  of a conflicting minimum flag; other Ada/C producers retain their own
  deployment flags. Native Skia JPEG Mach-O `LC_BUILD_VERSION.minos` is
  **27.0.1** (previously 11.0), for both Debug and Release; no
  compiler option-override warnings. macOS source was synchronized
  byte-identically for native validation, without creating branches or pushing.
  Evidence: `build/tmp/mac-native/`
  (`mac-full-after-regression-repairs.log`,
  `mac-native-versioned-target-final-rake-test.log`,
  `mac-native-versioned-target-release-rake-test.log`,
  `focus-stuck-live.sample.txt`) and FreeBSD
  `build/tmp/mac-native/freebsd-{debug,release}-after-regression-repairs.log`,
  `darwin-versioned-target-contract.log`.
  **Exact resume:** corrected native regressions are closed at the level of
  the stated tests. Continue the independently active
  [AD-11c acceptance gate](about-dialog.md#ad-11-website-handoff-and-result-lifetime);
  do not infer macOS older-version support or unrun platform/device acceptance.

- **2026-10-05 Session Event Source callback diagnostics cleanup:** the
  descriptor adapter no longer duplicates `Clair.Log.error` when a callback
  exception is returned as `CALLBACK_FAILED`, matching the Windows status path.
  Existing injected `Storage_Error` and internal `Program_Error` checks remain.
  The integrated cleanup checkpoint under **Active Execution Order** owns the
  final matching-source native validation, superseding the earlier restricted
  X11 run.

- **2026-10-04 native Rake launcher convergence:** all thirteen direct native
  executable launches now preserve the complete output path through explicit
  argv form. Eight remaining `./` prefixes were incompatible with the
  absolute Rake build root introduced by the consumer-owned-output-root work.
  The preceding GPR default-root/tray repair had not changed that Rake root or
  corrected these other launchers. The maintained
  `tests/test_build_runners.rb` fixture passes ten launcher actions across
  default, explicit absolute and space-containing roots, including environment
  forwarding and nonzero-exit propagation. Its substituted executables do not
  claim native acceptance or full builds under alternate roots.
  Actual canonical FreeBSD debug and release `rake test` now each pass
  **117/117 suites, 1,093 cases and 7,508/7,508 assertions**, zero
  errors/diagnostics and exit 0, under owned Xvfb `-noreset`. Both profiles also
  pass `demo-build`, SDK/Theme, C ABI/static/shared C, shared Ada, detached tray and tray
  acceptance-build gates against matching recorded native source inputs.
  Evidence: `build/tmp/native-launch/receipt.json`,
  `{debug,release}-rake-test-and-gates.log`, the before/after source manifests,
  and `runner-paths.log`. Earlier direct-binary regression passes did not
  exercise the broken canonical launcher. No ownership source or Protocol/model
  changed. Current Text Editor evidence and its autonomous resume are owned by
  Active Execution Order below; all operator-only gates remain unchanged.

- **2026-10-03 external build-root / direct-source consumer convergence:**
  Guiyom now accepts an absolute `GUIYOM_BUILD_ROOT` while keeping the sibling
  checkout as the source authority. Rake and every GPR project share that root
  for objects, libraries, generated sources, metadata, Skia output/overlays and
  temporary files; unsafe source-owning roots and overlap with externally
  prepared Clair/Cim roots fail before build work. External-root builds also
  treat the Guiyom/Skia checkout as read-only: they validate the prepared Skia
  dependency checkpoint instead of running submodule/bootstrap mutation against
  the source tree, and Darwin requires preprepared GN or an explicit `GN`.
  This enables a top-level consumer such as Nimf to use live sibling Guiyom
  working-tree changes while writing Guiyom artifacts under its own
  `build/deps/guiyom` and reusing the same prepared Clair/Cim instances. FreeBSD
  validation builds `c-static` successfully from the live sibling source into
  the Nimf-owned external root; an immediate second build reports no Ninja work
  and no Ada recompilation while still invoking GPRbuild with `-j0`. External-root
  `test-build` also passes, and generated static-consumer metadata names the
  sibling `guiyom.gpr` as its project source while all library/ALI paths remain
  under the consumer root. Package snapshot isolation remains a separate consumer
  concern. This build-system repair does not change the Semantic Font Sizes Active
  Execution Order below.

- **2026-10-03 shared Skia GN metadata permissions:** FreeBSD reproduction
  confirmed that GN itself creates the temporary files later renamed to
  `build.ninja`, `build.ninja.d`, and `build.ninja.stamp` with explicit mode
  `0600`, so `umask 0002` cannot make those files group-readable/writable.
  Guiyom now keeps upstream/system GN unmodified and normalizes only those three
  metadata files when the Skia output directory is already group-writable.
  Normalization runs before an existing graph is reused, after explicit
  `gn gen`, and from the post-Ninja `ensure` boundary so Ninja-triggered GN
  regeneration cannot reintroduce a protected graph after either success or
  failure. Private/non-shared output directories remain untouched. This is a
  build-orchestration boundary only; no build lock, DCTR/LCBS/EBRA change, or
  upstream GN patch is introduced. An isolated FreeBSD GN fixture proves the
  contract: GN first creates all three files as `0600`; a group-writable output
  is normalized to `0660`, a private output remains `0600`, and both successful
  and intentionally failing Ninja-triggered GN regeneration finish with the
  shared metadata at `0660`. Ruby syntax, Rake task loading, and diff checks pass.
  The current real Skia graph predates this repair and is still Hodong-owned
  `0600`, so Sonbal correctly refuses to chmod it; one owner-context Rake run is
  the remaining native migration/integration check and will normalize that graph
  without any ownership or ACL workaround.

- **2026-10-03 FreeBSD paragraph-selection fixture hardening:** the
  `Tests.Paragraph_Selection` failure was traced to a host-font assumption, not
  renderer state: the test required `Noto Color Emoji` to yield native non-gray
  pixels, but the current FreeBSD font stack substitutes `Twitter Color Emoji`
  and the Skia paragraph baseline is monochrome. The regression now separates
  the required deterministic contract from optional native color-font evidence:
  a non-gray `DejaVu Sans` source always proves source-RGB replacement and alpha
  preservation, while the emoji probe remains active when a multicolor baseline
  is available and otherwise reports the external capability absence. No
  production code or DCTR/LCBS/EBRA ownership changes were made. Direct
  warning-as-error test-project compilation passes; FreeBSD Xvfb `-noreset`
  passes **117/117 suites, 1,041 cases, 6,628/6,628 assertions** with zero
  errors/diagnostic failures. [Text Editor](text-editor.md) owns the detailed
  TE-E4a evidence.

- **2026-10-03 Clair public-API naming convergence:** Guiyom now consumes the
  current committed Clair naming surface with no compatibility aliases:
  `Clair.Event_Loop.Source_Handle` / `NULL_SOURCE`, UTF-8
  `Encoded_Scalar` / `next_byte_offset`, and the Test Reporter `record_*`
  operations. The repository has no remaining references to the superseded
  Clair names covered by the current naming audit; other renamed Clair Process
  and Dynamic Library APIs are not consumed by Guiyom. The operator-run native
  `rake test-build` passes against the current sibling Clair checkout. Sonbal
  could not repeat that build because the user-created `build/` tree grants the
  shared execution group read/execute but not write access; that is an execution
  ACL boundary rather than dependency/API evidence. Static old-name and diff
  checks pass. This bounded dependency migration does not change the active
  backend/widget execution order below.

- **2026-10-01 current-contract reconciliation and Linux release validation:**
  canonical release test-build passes; the unchanged fresh-Xvfb rerun passes
  **113/113 suites, 943 cases, 5,363/5,363 assertions** with zero errors or
  diagnostics. [Scroll Bar](scroll-bar.md#current-checkpoint) retains the initial
  XCB connection failure and rerun evidence. Current references now agree with
  shared triangle/Window-deadline rendering and scheduling, header-owned event
  identities, canonical Ada/C library identity, deferred Widget reclamation,
  and the optional Guiyom tray adapter over unified Clair. The detached Linux
  debug [Systray](system-tray.md#current-checkpoint) test also passes. Superseded
  phase resumes and focus-painting experiments are explicitly historical. All
  physical/native acceptance gates and the macOS execution order remain unchanged.

- **2026-10-01 Linux debug revalidation and resume-label consistency:**
  canonical test-build and C ABI/static/shared smoke pass at source `51092f8`;
  isolated Xvfb passes **113/113 suites, 943 cases, 5,363/5,363 assertions**
  with zero errors or diagnostic failures. [C/Ada SDK](c-api.md) owns this
  evidence. The build dependency contract now has one owning description;
  stale Scroll Bar and Raster Budget labels below are reconciled with their
  existing completed/deferred checkpoints. The macOS Active Execution Order,
  native acceptance debts, and explicit maintainer deferrals are unchanged.

- **2026-10-01 Wayland CSD control geometry and circular chrome:** the
  user-reactivated CSD polish keeps the existing 18-pixel control allocations,
  3-pixel gaps, trailing clearance, hit regions, and window-control behavior
  while changing only backend-owned painting to the current Guiyom circular
  Button model. The face is circular, uses the same two-logical-pixel
  bottom-relief concept, and moves face plus glyph by one logical pixel when
  pressed; 1x/2x deterministic checks prove 16/32-pixel faces and scaled relief
  without moving the surrounding control rectangles. No Widget or Theme
  dependency was introduced into Display. Warning-as-error rake test-build
  and rake demo-build pass; the restricted full runner has
  **4,568/4,568 assertions passing** with zero assertion/diagnostic failures and
  only the existing 21 XCB/display-authorization errors, while
  Tests.Wayland_Contracts passes. The maximized restore glyph is additionally
  simplified from two complete overlapping boxes to one full foreground square
  plus only the rear window's top/right edges; rebuild/demo-build remain clean
  and the restricted assertion baseline is unchanged. [Wayland Backend](wayland-backend.md)
  owns the exact GNOME Wayland visual resume for circular relief/press behavior,
  simplified restore-glyph legibility, and unchanged close-button edge spacing.
  This bounded native visual gate does not
  change the macOS Active Execution Order below.

- **2026-10-01 prepared-root / Ada-consumer metadata convergence:** Guiyom now
  accepts absolute prepared `CLAIR_BUILD_ROOT` + `CIM_BUILD_ROOT` inputs as a
  read-only dependency graph instead of requiring downstream task replacement
  or nested output aliases. The static canonical build also publishes one
  provider-owned Ada build-tree consumer metadata file containing the exact
  GPR externals and binder ALI search paths. A release `c-static` build for
  `x86_64-pc-linux-gnu` passed against Nimf-owned prepared Clair/Cim roots
  without rerunning their producers, and the generated metadata validates.
  This extends the dependency-metadata contract below and does not change the
  macOS Active Execution Order.

- **2026-10-01 Cim dependency-metadata convergence:** Guiyom no longer
  reconstructs Cim/Clair static archive paths or their transitive C link closure.
  One `static-pic` dependency kind is shared by provider preparation and GPR
  imports; C static/shared consumers query current Cim `cim.pc` with an isolated
  pkg-config search path, and Cim's private Clair edge supplies the exact
  provider-owned archive/runtime closure. Clean release dependency preparation,
  the exact `x86_64-pc-linux-gnu/release` Nimf-reported target, and Windows UCRT
  dependency/metadata preparation pass. Native Linux debug
  `verify-c-api-abi c-smoke` passes with static/shared execution. Windows full
  `c-static` remains unclaimed in the Sonbal environment because the existing
  explicit Windows Skia SDK/compiler roots are absent; release C-link rerun was
  deliberately stopped when it began a large Skia rebuild. [C/Ada SDK](c-api.md)
  owns the detailed evidence. This repair does not change the macOS Active
  Execution Order below.

- **2026-09-30 current Cim API convergence:** Guiyom no longer names the removed
  legacy `CimCallbacks.notify` member. The shared text-input adapter maps only
  demonstrated Cim X11/XKB/evdev key models; Guiyom-owned Win32 model facts now
  fail closed to `NONE/0/Unavailable` at the Cim boundary while Standard
  key/modifier facts survive. Debug/release direct warning-as-error full test
  graphs compile and link against current Cim. Debug Xvfb reaches **112/113
  suites, 932 cases, 5,290/5,290 assertions** with Key Input, Text_Field, and
  Text_Editor passing; the sole failure is an unrelated X server connection
  error in `Tests.Display_Xcb`. Release Xvfb separately confirms
  `Tests.Key_Input_Contract` before unrelated environment failures prevent a
  release full-run baseline. Canonical `rake test-build` is independently
  blocked at the protected Skia `build.ninja` ACL after current Cim builds
  successfully. This bounded compatibility repair does not change the macOS
  **Active Execution Order** below.

- **2026-09-29 Xvfb Thread_Stress and About regression repair:** XCB now observes
  initial native geometry independently of mapping/ConfigureNotify and retains
  creation completion through one Display resource owner under queue saturation.
  About tests now distinguish font-dependent compressed layout from the 96-unit
  maximum. Debug/release isolated Xvfb runs pass **113/113 suites, 942 cases,
  5,314/5,314 assertions**, including 128-Window saturation and 1000 workers
  (release: 10 seconds). This supersedes the earlier Xvfb native-size failure
  below. [Technical soundness](DCTR-LCBS-EBRA-technical-soundness.md#current-checkpoint)
  and [About](about-dialog.md#current-checkpoint) own evidence and the exact
  FreeBSD native `rake test` recheck. The macOS execution order remains unchanged.

- **2026-09-29 Scroll_Bar/Expander filled direction marks:** shared local
  triangle geometry replaces integer chevrons and preserves fractional centers.
  Debug/release Xvfb pass **113/113 suites, 943 cases, 5,354/5,354 assertions**;
  Skia pixel probes, debug library/demo builds, and Theme/SDK checks pass.
  [Scroll Bar](scroll-bar.md#current-checkpoint) owns evidence and the native
  Light/Dark/HiDPI visual resume, including the retained 12/10/1 dimensions,
  rectangular thumb endpoint contact, and wheel behavior. The global macOS
  execution order and separate Expander hover deferral remain unchanged.
- **2026-09-27 dependency/cross-build convergence:** sibling Clair and Cim
  checkouts are source authorities only; Guiyom writes their artifacts to
  `build/deps/clair` and `build/deps/cim`, passes the prepared Clair root
  read-only into Cim, and consumes provider-owned GPR/pkg-config metadata.
  Native `test-build`, `demo-build`, and `c-static-smoke` pass. Windows UCRT
  `test-build` and `windows-acceptance-bundle` also pass without executing
  target code; the bundle is self-contained and independent of transport repos.

- **2026-09-28 macOS native execution:** the operator confirmed compilation and
  final linkage, then reproduced an AppKit main-thread exception during
  `Tests.Combo_Box_Popup` and an About License overflow failure. Cocoa now attaches
  the existing DCTR notification descriptor to the main CFRunLoop, consumes bounded
  work there, and destroys native resources there after callback detachment. The
  polling Ada backend task and unused native-window map are removed. The executable-only
  `run_standalone` helper keeps AppKit on the main thread while the test/demo body
  runs in a scoped Ada task; embedding hosts retain their own loop. The follow-up
  removed the former `Guiyom.Application` library/SDK package.
  A Provider preflight rejects main-thread Session teardown before it can wait for
  its own native executor. CoreText now supplies macOS default fonts, repairing
  the empty-font text measurement that caused the About failure.
  Native client/backing observations use the existing Surface observation protocol
  and retain one latest resize per Window under Session queue pressure. This closes
  the later `Thread_Stress` native-size failure. Tests cover 128-Window bounded
  delivery/fairness, two independent Cocoa Displays, 192 native Window lifetimes,
  and rejection of an invalid teardown context without closing Window admission.
  Native debug `rake test-build` and `rake demo-build` pass. The unit executable
  passes 96/96 suites, 801 cases, and 4,214/4,214 assertions, with zero errors or
  failed diagnostics; this includes About, Combo Box Popup, Thread Stress, and the
  new Cocoa/queue-pressure regressions. Ada SDK/theme boundary checks and Clang
  ARC warning-as-error syntax validation pass. Release and other target builds
  were not rerun in that work unit. The subsequent pointer/close repair and current
  native validation are owned by the Demo Application checkpoint referenced below;
  passing unit tests does not establish production backend support.
  Reproducible compiler, dependency, and link contracts are owned by
  `docs/build-system.md`; earlier build failure chronology remains in Git history.

- **2026-09-26 Window/Dialog construction ownership:** Session admission protects
  dependency capture through construction; attached failures use Registry cleanup,
  and Dialog rollback preserves the primary failure. `rake test-build` passes;
  Xvfb regression passes 112/113 suites with only the existing Thread_Stress gate.

- **2026-09-26 architecture identifier migration:** repository architecture
  identifiers are now `DCTR`, `LCBS`, and `EBRA`; formal-model, source-mapping,
  roadmap, documentation, source-comment, and test-description references were
  renamed consistently. Terminology-only source/test comparison and
  `git diff --check` pass. This migration changes no architecture semantics and
  does not change the Active Execution Order or exact resume point below.

- **2026-09-24 current-source native X11 closure:** after the Window-retirement and
  focus-visible Tooltip repairs, the maintainer-run debug unit binary passes **112/112
  suites, 927 cases, and 4,813/4,813 assertions** with zero failures, errors, or
  diagnostics failures in the authenticated native X11 session. The corresponding Xvfb
  run passes 111/112 suites and 4,808/4,809 assertions; its sole failure remains the
  environment-specific `Tests.Thread_Stress` native-size prerequisite. This native result
  supersedes earlier current-source full-run baselines for regression status.

- **2026-09-23 current-source regression stabilization:** the latest maintainer-run
  Debian native `rake test`, after TE-PC1 composition-local selection/attribute
  painting, passes **112/112 suites, 926 cases, and 4,792/4,792 assertions** with zero
  failures, errors, or diagnostics. This supersedes earlier current-baseline
  notes that still listed Theme Button `Round_Rect`, Thread_Stress participation, or
  Window overlay focus-admission failures. The Theme fix suppresses degenerate zero-size
  focus/body geometry instead of emitting invalid render commands; Thread_Stress now
  starts its timed barrage only after every released worker has completed at least one
  successful mutation; Window overlay activation uses the reference runtime only to
  control the `active_focus_request` capability and verifies the Window-owned contract
  at the Session `Request_Focus` command-admission boundary rather than depending on a
  native backend consumer that the reference fixture intentionally does not run. The
  targeted Expander deadline regression likewise uses the reference runtime so native
  host activity cannot become timing authority. No new DCTR/LCBS/EBRA owner, queue, worker,
  cache, or backend protocol was introduced;

- the TS-08 idle-runtime repair is validated on both maintained Unix targets.
  Before repair the `guiyom-demo` main thread sustained about 100% CPU while
  Display/Renderer workers slept. The 2026-09-15 Debian native debug demo reports
  all three threads sleeping at 0.0% CPU with the host 98.8% idle. On 2026-09-16,
  FreeBSD 15.1-RELEASE-p3 X11/XFCE rebuilt current source `d34c424`; two idle samples
  three seconds apart report all three threads at 0.0% CPU with states `I+`, `S+`,
  and `I+`. Restricted debug/release regressions each execute
  108 suites / 700 cases / 3,428 assertions with all 3,428 assertions passing; only
  the unchanged 22 no-display XCB/peer errors remain. TS-08 is complete;
- the current Sonbal environment has no persistent `DISPLAY` and no
  `WAYLAND_DISPLAY`; its ordinary no-display runner therefore reports native
  display-environment failures rather than backend regressions, including the
  native XCB Clipboard suite being unable to open its independent peer connection.
  Real-compositor Clipboard acceptance is supplied by the authorized Debian GNOME
  Wayland runs recorded below; the final current-source CLIP-E run after `4ace236`
  is complete through final `[SUCCESS]`;
- 2026-09-19 dependency-current validation against committed Clair HEAD exposed
  the completed `Clair.IO.Byte_Count` migration in Guiyom's eventfd wakeup path.
  `Guiyom.Wakeup`, `Tests.Events_Queue_Eventfd`, and `Tests.Wakeup_Eventfd` now
  pass the backend-neutral byte-count type directly instead of the removed
  `Interfaces.C.size_t` contract. A focused no-CIM debug/release build passes
  warning-as-error, and both profiles pass **2 suites / 5 cases / 50 assertions**
  with **50/50 assertions passing**. Full Guiyom build against that same Clair
  revision is presently blocked in the separately owned sibling CIM consumer:
  `cim-runtime.adb` still passes `chars_ptr` to a `Clair.Dynamic_Library`
  operation whose committed contract now takes `String`. Do not patch around
  that boundary in Guiyom; resume full-stack validation after CIM is updated;
- the authorized FreeBSD 15.1 X11 current-HEAD regression on 2026-09-11 passes
  96/96 suites, 664 cases, and 3,547/3,547 assertions with zero failures,
  including `Tests.Xcb_Clipboard` and `Tests.Thread_Stress`;
- the authorized FreeBSD native `rake systray-acceptance` run on 2026-09-11
  completes live presentation update, reentrant menu replacement, retained nested
  Action dispatch, hide/reattach, and guarded Quit through final `[SUCCESS]`;
- FreeBSD 15.1 native C/Ada SDK current-HEAD revalidation on 2026-09-11 passes
  `rake c-smoke`, `rake ada-shared-smoke`, `rake verify-c-api-abi`, and
  `rake c-host-build`; the real X11 `host-smoke` at `DISPLAY=:0.0` presents a
  Window, receives the close request, tears down in order, prints
  `Guiyom C host acceptance passed.`, and exits 0. This revalidates the canonical
  static/shared linkage, Ada shared-consumer boundary, C export/ABI boundary, and
  native C application-host path on the current source;
- the authorized Debian GNOME Wayland CLIP-C rerun uses
  `XDG_SESSION_TYPE=wayland`, `WAYLAND_DISPLAY=wayland-0`, and `DISPLAY` and
  passes 93/93 suites, 646 cases, and 3,421/3,421 assertions after the synthetic
  XCB clipboard peer was hardened to distinguish Guiyom's conversion from
  concurrent XWayland/other-client selection requests. Product backend code was
  unchanged by that test correction;
- the latest FreeBSD current-source no-display regression after the FDLG-05
  retirement repair executes 97 suites / 571 cases with 2,889/2,889 passing
  assertions in both debug and release; 75 suites pass and the remaining 22 errors
  are the unchanged Sonbal native display/XCB authorization boundary;
- Xvfb directly exercises the current XCB backend/event-loop path, Clipboard
  selection interoperability, shutdown-race seam, XCB-backed Theme metrics, and
  the 64-cycle File Dialog Save completion/retirement path through the real
  `Session.Event_Source`. The strengthened File Dialog cycle also makes the
  filename field the actual Widget focus owner and leaves native XCB Key_Release
  plus Focus_Out observations queued until after worker-side dialog destruction,
  exercising stale native-input/focus rejection together with retirement/GC. The
  last Xvfb narrowing run before the FreeBSD retirement repair was 96/97 suites,
  687 cases, and 3,601/3,602 assertions with `Tests.File_Dialog_Native` passing and
  zero Session Event Source callback-failure diagnostics; three additional
  consecutive debug Xvfb runs and one release Xvfb run repeated that result. The
  new Reference Runtime retirement regression is backend-neutral and is validated
  by the FreeBSD debug/release runs above; no post-repair Xvfb full-run count is
  claimed here. Only the unrelated `Tests.Thread_Stress` native-size observation
  prerequisite failed in the recorded Xvfb runs; and
- `boundary_lease.tla` TLC full exploration passes with 5,478,309 generated /
  547,596 distinct states, depth 23, queue 0, and no invariant error.

## Development Model

Guiyom uses spiral development. A normal spiral is:

1. use the current contract in a concrete application/backend/widget scenario;
2. stop at the first material toolkit blocker or contract defect;
3. implement the smallest durable bounded slice;
4. run deterministic and applicable native/cross-target validation;
5. update the owning roadmap and any materially affected evidence mapping; and
6. return promptly to the concrete consumer.

Do not finish unrelated open roadmaps merely because they are older. Do not grow
a speculative widget catalog, plugin framework, manager, registry, or abstraction
without concrete demand.

## Scroll Area work package

**Active bounded feature — [Scroll Area](scroll-area.md#current-checkpoint).**
One `Scroll_Viewport`, two separately leased `Scroll_Bar` children and
independent per-axis visibility policies form the public Ada/C `Scroll_Area`.
The first concrete Guiyom About License consumer now uses the composite:
a vertical automatic scrollbar, horizontally constrained content and a
four-unit logical gutter which disappears when the short text fits.
Previously required manually bound Row/Scrollbar ownership was removed.
The fixed four-candidate layout does not publish speculative Context
geometry. The About License native XCB/Xvfb visual smoke, the six-stage
per-call constructor failure matrix (64 cycles per stage), post-commit
child-adoption failure, and deterministic post-commit callback/parent
destruction all pass. Bounded three-worker content/policy/root-destroy
pressure passes 96 independent lifetimes (12 policy updates each);
a retiring Area rejects both mutators without adopting its content.
Directly retiring any required Viewport or Bar now invalidates its
composite reference at LCBS detach, and terminally incomplete Areas
reject mutation and layout rather than dereference stale components.
Another 96 three-worker cases exercise direct Area/Viewport destruction
against content adoption and policy changes. Focused cleanup faults
now cover post-commit Viewport detachment, direct Area/Viewport
pre-/post-child finalization resumption and a post-logical-finalization
reclaim error, with exact ownership retained and no duplicate reclaim.
A test-only derived Area injects six ordered pre-commit detach
failures (three internal parts, ordinary removal and direct destruction):
ownership survives failure and retry commits exactly once. A new RED
showed the parent failing on its attached Destroying child. Common
Widget teardown now preserves that child as pending until the original
caller resumes its detach, with a teardown-only Destroying-parent
storage pin and unchanged ordinary live admission. All three child
positions, 96 concurrent parent/child retries and nested Root holds
pass. A separate Scroll.Context last-reference RED exposed skipped
independent observer retains on a late Widget reclaim error, followed
by stale lease state from exceptional Ada access-parameter copy-back.
The repaired fixed-size cleanup drains all observers and clears
the owned state pointer before re-raising the first failure; uncertain
Widget reclamation is not retried. Matching-source FreeBSD Debug and
Release Xvfb `rake test` each pass
**121/121 suites, 1,275 cases, 95,600 assertions**.
C ABI/smoke, Ada SDK/Theme/shared and Demo build gates also pass.
Two independent Reference Runtime/Session owners now pass 512 Scroll_Area
lifetimes each, plus one surviving-peer lifetime after the other Session
closes. FreeBSD Debug and Release each pass 121 suites, 1,276 cases and 102,777
assertions, plus six maintained build/API/consumer gates per profile. Observer returns,
Context leases, finalization and GC baseline recovery pass. The SA-03
non-fixed-point candidate failure/recovery regression also passes matching
FreeBSD Debug/Release: 121 suites, 1,277 cases, 102,784 assertions.
Candidate failure preserves committed Scroll geometry and Window pending
layout; bounded later opportunities complete recovery. Six SDK/ABI/consumer
gates pass per profile. Next: longer resource
observations and SA-04 native interaction/platform checks.
SA-04 two-axis Window-routed wheel/hold/page/drag RED is repaired:
hidden bars now retire exact shared-boundary ancestor/descendant capture
links. FreeBSD Debug/Release full Xvfb each pass 121 suites, 1,278 cases
and 102,822 assertions, plus six API/consumer gates per profile. Actual
physical native input and other-platform acceptance remain OPEN.
No generic Viewport, second Scroll owner, fault-global state or
virtualization framework was added. Global AD-11c remains separate.

## Active Execution Order

**Selected next engineering work: Scroll Input Latency (bounded SR-01/SR-02).**
The [Scroll Input Latency checkpoint](scroll-input-latency.md#current-checkpoint)
owns the next engineering work unit. The fresh hidden Field Candidate passed
FreeBSD Debug/Release focused and full functional checks on its recorded source.
Matching current Linux qualification and a measured production-like Release
latency improvement have not been established. First verify current HEAD/status,
exact Guiyom/Clair/Cim and dependency identities, and actual Demo/test binaries.
Next reproduce the bounded Release workload with ordinary/instrumented comparison,
settled pixel and terminal-state checks, and complete owned-process cleanup.
Then qualify the exact corrected source on Linux Debug/Release with input hashes
and relevant regression gates. Record any failures instead of promoting older
receipts to a new source. Select further SR-02 changes only on measured evidence.
Independent DRM release saturation, native Wayland, macOS/Windows operator work,
physical input and long-run/extreme conditions remain separately open.
This 2026-11-07 priority update does not claim new build, test or performance
results and does not authorize speculative queues, caches or scheduling.

**OD-01: receiver UI repaired; paired input acceptance incomplete, manual trials paused.**
[The checkpoint](input-context-outside-dismissal.md#current-checkpoint) owns exact
evidence and resume conditions. The later Observer recorded three button pairs,
but no corresponding Receiver run receipt exists. Native nonvisible rendering
reproduced and repaired the receiver's bounds-overpaint defect; status/buttons,
geometry and idle/no-recording state now pass automatic checks. The repaired
artifact is separate, and the original Observer remains unchanged. No more manual
actions are requested in this session; continue stored-receipt/nonobserving work.
Generic outside dismissal stays unsupported and OD-02 unstarted. No cooperating
API without a real publisher/use case; Nimf, Clair and Cim remain out of scope.

**DD narrow-radio correction: bounded both-host confirmation complete.**
The [DD checkpoint](default-ui-density.md#current-checkpoint) owns the corrected
640x480/text200% DENSE radio overlap and exact evidence. FreeBSD Debug/Release
Demo builds and canonical tests pass; Linux same-commit Debug/Release Demo
builds and both corrected Release DENSE forms now pass. Each Linux form completed
175 native actions and 40 captures, including both narrow radio selections,
resize restoration, checked Diagnostics retention, natural exit and cleanup.
BASIC and library internals remain unchanged. The next action is to select only a
remaining qualification justified by a concrete deployment need or observed failure,
not repeat this gate or launch a wider campaign. Broader Theme/scale/platform,
physical and long-run qualification remains explicit and deferred; this is not
whole-DD completion.
The earlier BASIC and publication-resume corrections remain qualified as
recorded. OD-01 manual trials remain paused and OD-02 unstarted. Nimf, Clair
and Cim remain unchanged. The selected next engineering unit is Scroll
Input Latency above; additional DD work requires a concrete deployment need
or observed failure.

### Previous C3e List correction qualification

**C3e native 200% text List correction qualified on FreeBSD; Linux pending.**
The Linux DENSE idiomatic form exposed Word-wrapped Label ink crossing
uniform List rows. A real paragraph regression reproduced the failure.
Label now retains explicit wrap intent; the shared Demo adapter selects
None while preserving explicit line breaks, and List clips each row's ink.
No item text, row height, Frame geometry or user logo is changed.
All four corrected FreeBSD forms pass Debug native input at actual text
200%, including List rebinding and independent tab state. Both profiles
pass close-before-192 and missing-publication deadline cleanup. All 54
full-regression steps pass, each with 128 suites / 1,529 cases /
1,215,491 assertions. The prior Linux failure is preserved; corrected
Linux qualification is pending. Snapshot failure ownership, client-size
changes, remaining native/physical conditions and retention remain open.
See the [DD checkpoint](default-ui-density.md#current-checkpoint).

### Previous C3e observer qualification

**C3e native 200% text reference-form qualification on FreeBSD; Linux pending.**
All four BASIC/dense reference forms pass Debug actual receiver-observed
text1→2 input and visible-state checks at Light/display1/800×600, including
expanded controls, natural close and dense List/tab state. Both profiles
also pass close-before-publication and missing-publication deadline cases,
with signals and outer timeouts excluded from acceptance. All 54 FreeBSD
Debug/Release regression steps pass, each with 128 suites /
1,526 cases / 1,215,443 assertions and rehashed inputs.
Linux qualification is pending. Native client-size changes at 200% text
are next; physical acceptance, remaining native matrix and retention stay
open. See the [DD checkpoint](default-ui-density.md#current-checkpoint).

### Previous C3d qualification

**C3d bounded dense native reference-form qualification on FreeBSD and Linux.**
Raw and idiomatic Demo entry points extend complete BASIC content with a
simultaneous default-AUTO 10,000-item List and two editable tabs. FreeBSD
Debug native input/visible-result checks and natural close pass at the
recorded 800×600 Light/display-1/text-96 condition; BASIC smoke images
preserve the prior initial appearance. FreeBSD Debug/Release also pass all
54 full-regression steps, each with 128 suites / 1,526 cases / 1,215,443
assertions and independently rehashed inputs. This does not establish
Release native input coverage. Linux Debug native input and natural close
also pass for both dense forms, with twenty inspected images per form.
Linux Debug/Release pass all 54 full-regression steps, each with 128 suites /
1,526 cases / 1,217,113 assertions and rehashed source, binary, log and
421 dependency pins. Next is actual 200% text reflow/reachability in the
four reference forms, with receiver-delivered scale observations.
Physical evaluation,
the remaining native matrix, cross-toolkit and retention gates stay open.
See the [DD checkpoint](default-ui-density.md#current-checkpoint) for
sole-flag usage and exact evidence.

### Previous C3c qualification

**C3c bounded BASIC native reference-form qualification on FreeBSD and Linux.**
The Demo provides separate raw-default and idiomatic BASIC modes with the
same inventory. FreeBSD Debug input and visible-result checks pass at
800×600, display scale 1 and text DPI 96, including natural close; earlier
initial-only forced-cleanup captures remain distinct. FreeBSD Debug/Release
also pass all 54 full-regression steps, each with 128 suites / 1,526 cases /
1,215,443 assertions. Rehashed source, binaries, logs, dependencies and the
separate Debug visual-evidence bridge preserve the exact qualification scope.
Linux Debug native input and natural close also pass for both forms. Linux
Debug/Release pass all 54 full-regression steps, each with 128 suites /
1,526 cases / 1,217,113 assertions and rehashed source, binary, log and
421 dependency pins. The next dense reference adds a List viewport and tabs
to the BASIC inventory. Physical acceptance, all-scale, cross-toolkit and
retention gates are not closed. Entry-point usage and
bounded evidence are in the
[DD checkpoint](default-ui-density.md#current-checkpoint).

### Previous C3b qualification

**C3b bounded control-constructor cleanup qualified on FreeBSD and Linux.**
Both FreeBSD profiles reproduce allocation/lock obligations in Button,
Check_Box, Switch and grouped Radio_Button constructors; the existing
Expander correction remains GREEN. The 54 expected-outcome RED steps are
verified, not a passing constructor qualification. Four constructor-local
cleanup corrections now pass all 58 both-profile native GREEN steps,
including 21 selected allocation-fault lanes per profile. Both FreeBSD
profiles also pass all 54 full-regression steps, each with 128 suites /
1,526 cases / 1,215,443 assertions and rehashed source, binary, log and
dependency pins. Linux also passes all 58 native and 54 full-regression
steps on commit `857f9a58b1c67a65d22eed27a1ce5e54ca879c34`, each profile
with 128 suites / 1,526 cases / 1,217,113 assertions. Runtime binding and
source, binary, log, dependency and repository identity pins are verified.
This closes bounded C3b qualification. Actual BASIC native reference forms
remain next; physical acceptance, retention and other DD gates stay open. Group lifetime and the existing
bounded allocation-ledger scope are preserved, without new UI policy, SDK
or observation framework. Resume from the
[DD checkpoint](default-ui-density.md#current-checkpoint).

### Previous C3a qualification

**C3a bounded Expander constructor cleanup qualified on FreeBSD and Linux.**
Both FreeBSD profiles reproduce retained allocation/lock obligations at
three of four selected constructor allocation faults. A separate harness
marker-classification mistake is preserved and corrected; it does not
replace the actual constructor RED. The correction passes all sixteen both-profile native GREEN steps,
including all four constructor allocation faults returning to the tracked
baseline and resumed recovery. FreeBSD both-profile full regression also
passes all 54 steps, each with 128 suites / 1,526 cases / 1,215,443 assertions
and rehashed source/binary/log/dependency pins. The existing native ledger
is reused; no public API or general
framework is added. This bounded cleanup prerequisite is not whole-heap,
mutex-failure or physical reference-form acceptance. Resume from the
[DD checkpoint](default-ui-density.md#current-checkpoint).

The initial Linux probe built but failed its zero-count census before fault
injection because dynamic runtime calls bypassed linker-wrap instrumentation.
This preserved coverage failure is not a production cleanup verdict. A
native-test-project-only static-runtime binding correction now passes all
sixteen FreeBSD native steps, including the four constructor fault lanes and
existing control/factory checks. The earlier full-54 result retains its
recorded predecessor input; only test binding and documentation differ, and
no revised-input FreeBSD full rerun is claimed. Linux now passes all sixteen
static-native steps and all 54 full-regression steps on commit
`e4b8631cf55b49959d1da33217e80b6c902a1139`, each profile with
128 suites / 1,526 cases / 1,217,113 assertions. Static runtime binding,
source, binary, log and dependency pins are verified. This closes bounded
C3a qualification, not whole-heap or physical reference-form acceptance.
The next C3b four-constructor prerequisite remains local and unqualified.
See the DD checkpoint for exact receipts and the distinct FreeBSD full
predecessor evidence.

### Previous C2z qualification

**C2z bounded shared-Form requested-family regression qualified on FreeBSD and Linux.**
Both existing real Form fixtures extend to 120 combinations each using two
explicit family requests plus the unchanged canonical Theme family, across
Dark/Light, two font sizes, two text scales and five display scales. The
existing measurement/wrapping/parity oracles remain; no production/UI change
is introduced. FreeBSD both-profile full regression passes all 54 steps,
each with 128 suites / 1,526 cases / 1,215,443 assertions and rehashed source,
binary, log, dependency and driver pins. Linux both-profile full regression also passes all 54 steps, each with
128 suites / 1,526 cases / 1,217,113 assertions and rehashed source, binary,
log and 421 dependency pins. Bounded C2z qualification is complete.
Requested-family availability is not resolved-face identity, glyph coverage
or physical clipping acceptance. Native capability, physical and retention
gates remain separate. Next is C3a's source-identified Expander constructor
exception-cleanup prerequisite; injected-fault RED and correction remain
unqualified. Reuse the existing fixed native allocation ledger without a
new SDK surface or framework. Resume from the
[DD checkpoint](default-ui-density.md#current-checkpoint).

### Previous C2y qualification

**C2y bounded shared-Form Theme regression qualified on FreeBSD and Linux.**
Both existing real Form fixtures now run Dark then Light across forty
font/text/display-scale combinations each, preserving finite-width and
Legacy/Prepared parity checks. This is a test-only change; no production or
UI policy changes. FreeBSD both-profile full regression passes all 54 steps,
each with 128 suites / 1,526 cases / 1,205,603 assertions and rehashed pins.
Linux both-profile full regression also passes all 54 steps, each with
128 suites / 1,526 cases / 1,207,273 assertions; all source, 421 dependency,
current binary and log pins are rechecked. Bounded C2y qualification is
complete; no alternate-family extension is included. Alternate/fallback
typography measurement/wrapping/clipping, native fractional capability, physical acceptance and retention remain separate;
no new resolved-face introspection or Provider API gate is implied.
Resume from the [DD checkpoint](default-ui-density.md#current-checkpoint).

### Previous C2x qualification

**C2x bounded fractional shared-Form regression qualified on FreeBSD and Linux.**
Two existing real Form fixtures extend display-scale coverage to 1.5 and
1.75, each retaining fonts 14/28 and text scales 1/2 for twenty combinations.
Finite-width remeasurement and attached seven-node Legacy/Prepared parity
remain unchanged. This is a test-only extension, not a production/UI change.
FreeBSD both-profile full regression passes all 54 steps, each with
128 suites / 1,526 cases / 1,203,143 assertions and rehashed evidence pins.
Linux both-profile full regression also passes all 54 steps, each with
128 suites / 1,526 cases / 1,204,813 assertions; source, 421 dependency,
binary and log pins are rechecked. Bounded C2x qualification is complete.
The fixture theme remains Light;
Dark-theme extension is not qualified here. Native fractional delivery,
representative alternate/fallback typography measurement/wrapping/clipping,
physical acceptance and retention stability remain separate open gates. Resolved-face introspection
or a new Provider API is not a required typography gate. Resume from the
[DD checkpoint](default-ui-density.md#current-checkpoint).

### Previous C2w qualification and interpretation

**C2w bounded reused-Window cost observations qualified on FreeBSD and Linux;
retention stability remains unresolved.**
FreeBSD CPU runs pass three actual Demo cycles per profile: eighteen native
transitions, 216 admitted page observations, zero refusals and at most
487 descendants. Each profile records 219 post-Legacy preparation calls and
219 warm128 batches / 28,032 warm calls; SETTLE timing is absent because no
settlement call occurred. These are caller-thread measurements, not first-
native cold layout, warm individual-call percentiles or a speedup claim.
FreeBSD Debug requested-live collection also passes, with comparable restored
endpoints changing by +142,732 then −1,053,168 bytes. This is not zero-growth,
stable-memory or leak-freedom evidence. Release also passes, with comparable
restored endpoints changing by −76,828 then −175,260 requested bytes. All
82 DD Python pure tests and the 54-step FreeBSD full regression pass, with
128 suites / 1,526 cases / 1,202,159 assertions per profile. Post-full checks
confirm that measured Demo binaries and all source/asset/evidence pins remain
valid; all owned FreeBSD jobs are terminal. Linux full regression passes
54 steps, with 128 suites / 1,526 cases / 1,203,829 assertions per profile.
Linux CPU also passes three cycles / 216 admitted observations per profile,
with at most 488 descendants and the same 219 preparation calls plus
219 warm128 batches. Linux retained measurements also pass, but Release
restored requested-live
rises by 6,726,740 bytes from cycle one to three; 6,182,400 bytes are attributed
to the same raster-allocation stack through renderer begin_frame. This does
not prove retention stability or leak freedom. Attribution and quiescence
follow-up remain open: restored snapshots precede release_call and have no
render-retirement barrier, so native/layout stability does not establish
renderer or presentation quiescence. Final source/dependency/binary/asset and
evidence reconciliation passes; all owned jobs are terminal. The next bounded
gate is attribution of retained raster-slot extents/reservations and bounded
reuse, alongside the renderer lifetime boundary. Logical shrink or quiescence
alone need not retire completed slot storage; zero endpoint growth is not
required.
Read-only C2w follow-up separates the Release detailed raster branch from
its remainder: restored remainder rises then falls, with a net +544,340
bytes from cycle one to three. Neither closed snapshot records the matching
detailed raster branch; threshold aggregation prevents an all-raster-zero
claim. Existing fixed-slot shrink/reuse accounting is tested, while the
snapshot aggregate does not identify individual live slots or quiescence.
Retention remains unresolved; no new observer or product change is justified
by these observations alone. The next separate automated slice reuses the
shared/Window-attached Form fractional-scale coverage rather than replaying
completed component work. No cross-OS speedup is inferred. CPU figures include clock/control overhead and are not adjusted
pure-call costs. Retention uses five restored-state/cleanup snapshots, not a
300-second profiled campaign or a same-input warm heap-delta measurement.
Physical/fractional acceptance and DD-03/DD-04/DD-07 remain separate. Resume
from the [DD checkpoint](default-ui-density.md#current-checkpoint).

### Previous C2v qualification

**C2v bounded native transitions qualified on FreeBSD and Linux.**
The current bounded work checks six native theme/text-scale/client-size states
across all twelve Demo pages. It repairs the Menu_Bar Prepared header-owner
path and XCB same-size actual-query acknowledgment, with a bounded native
sequence floor and existing per-resource deferred delivery. Direct-command
native fixtures use explicit manual ingress; XSettings setting-change serials
advance only for changed values and remain unchanged otherwise.
Production failures and fixture/protocol failures remain distinct, with their original runs preserved.

FreeBSD full regression passes 54 steps, with 128 suites / 1,526 cases /
1,202,159 assertions per profile; 70 DD Python pure tests pass, including
23 C2v tests. Final FreeBSD duration passes: Debug 48 cycles / 288 transitions /
3,456 admitted page observations and Release 63 / 378 / 4,536, each over 300 active
seconds with zero refusals and at most 487 descendants. Existing managed-WM
menu regressions pass all six steps with settled native processes and removed
authentication files; this is not an exhaustive WM acknowledgment proof.
Linux qualification is recorded below. The earlier 72-page one-cycle
observations remain historical rather than replacing the final sustained
campaign. Exact floor storage is unmeasured; actual transition CPU/heap observations remain subsequent work.
The current user logo and R8 UI remain unchanged. Physical acceptance,
broader fractional/platform coverage and DD-03/DD-04/DD-07 remain separate;
C2v is not whole-DD completion. The detailed checkpoint records exact
successful and preserved failed receipts. Continue with the reused-Window cost gate from the
[DD checkpoint](default-ui-density.md#current-checkpoint).

Linux full regression and one-cycle correctness now pass on the synchronized
implementation: 128 suites / 1,526 cases / 1,203,829 assertions per profile,
and six states / 72 admitted observations / zero refusals per profile with
at most 488 descendants (FreeBSD's recorded maximum remains 487).
Linux sustained duration also passes: Debug 60 cycles / 360 transitions /
4,320 admitted observations, Release 82 / 492 / 5,904, each over 300 active
seconds with zero refusals and at most 488 descendants. Managed-WM passes
six steps with all four native runs settled and authentication files removed.
Final source, binary, log, asset and dependency fences pass; all owned jobs
are terminal. Bounded C2v is closed on both hosts, not the whole DD roadmap.
The next bounded gate is reused-Window transition CPU and requested-live
retention observation.

### Previous bounded C2u qualification

**C2u bounded current-assets observations qualified on FreeBSD and Linux.**
The user's authorized automatic resumption now applies. A bounded test-tool
update fences canonical and staged Demo assets in retained/CPU observations;
production and UI behavior are unchanged. Current-input FreeBSD Python/native
32-test and full 54-step runs pass, as do 36 CPU batches per profile and all
28 requested-live phases. All twelve cold-to-warm128 requested-live and
estimated-overhead deltas are zero in both profiles. This closes the bounded
asset-identity bridge on FreeBSD. Linux also passes full 54-step and
Python/native 32-test verification, 36 CPU batches per profile and both
28-phase requested-live runs, with all twelve cold-to-warm128 deltas zero.
Its earlier CPU launcher identity failure is preserved separately from the
passing rerun. C2u is closed for this bounded current-assets workload, not
the whole DD roadmap; endpoint stability is not a peak, RSS, leak or
general-performance claim. Next is actual native theme, text and client-size
transition duration; DD-03, DD-04 and DD-07 remain separate gates. The
[DD checkpoint](default-ui-density.md#current-checkpoint) preserves the
user-cancelled Linux run as incomplete, not a product failure or passing run.

**Historical pre-logo C2u qualification: FreeBSD complete; Linux incomplete.**
The following observations qualify their recorded inputs only, not the new
wordmark workload.
At the frozen 800-by-600 native workload, FreeBSD Debug/Release caller-thread CPU
observations pass 36 batches / 4,608 warm calls per profile. Debug and Release
requested-live observations each pass 28 phases with zero cold-to-warm128 requested-
live and estimated-overhead delta on all twelve pages. The failed zero-threshold
heap run is preserved; Demo-only 0.1% call-tree aggregation bounds output without
claiming fine allocation attribution or enlarging the existing per-file budget.
Final FreeBSD full regression/consumers pass all 54 steps in both profiles,
each with 128 suites / 1,526 cases / 1,202,021 assertions. After the consumer
Debug relink, CPU v2 and Debug heap v3 reconcile independently pinned final
Demo binaries; Release heap v1 retains its unchanged exact binary. Earlier
measurements remain historical. Exact-commit Linux qualification is pending.
The [DD checkpoint](default-ui-density.md#current-checkpoint)
separates batch CPU, sampled process heap, estimated overhead and application-closed
residuals. The current R8 screen received positive user aesthetic feedback;
whole-DD physical forms/fonts/scales remain unverified. Duration remains a
later gate; C2u does not imply whole-DD completion.

**C2t assembled actual Demo capacity qualified on FreeBSD and Linux (2026-11-03).**
Fresh native construction yields 466 descendants; actual List materialization
adds fifteen rows for 481. Seven Views and one List use eight Prepared owners
and fifteen guarded axes, distinct from the manual physical axis. The shared
whole-tree/qualified ancestry bound is 512; direct-root and local owner limits
remain independently bounded. No arbitrary page grammar or eighth View pair is
introduced. The final defensive Box-local arity preflight retains clean refusal
before candidate preparation. FreeBSD Debug and Release final actual all-twelve-
page Legacy parity and 36 exact warm checks per profile pass at the observed
default client allocation after real startup animation settlement, including
restored Overview and zero additional settle passes. Final full regression
passes all 54 steps in both profiles, each with 128 suites / 1,526 cases /
1,202,021 assertions. Compiled types and individual prologue sizes are verified,
not heap or total-stack measurements. Exact-commit Linux full regression passes
all 54 steps in both profiles,
each with 128 suites / 1,526 cases / 1,203,691 assertions. Its final actual
Demo native run also passes all twelve pages and restored Overview, 481
descendants / fifteen List rows / 36 warm checks / zero additional settle
passes per profile. Compiled-size evidence remains FreeBSD-specific. After
final document reconciliation and synchronization, C2u measures actual assembled
Demo CPU and requested-live allocation on a frozen workload. Duration remains
a later cost gate; all these cost gates remain open. Larger List pools can still exceed the census budget and
fall back to Legacy. The [DD checkpoint](default-ui-density.md#current-checkpoint)
retains local-limit test corrections and separates actual evidence from whole-DD
CPU/heap and physical/user acceptance gates.

**C2s actual Selection directed Surface ownership: both-platform functional and
bounded retained gates qualified (2026-11-03).**
After the separate R8 UI unit closed at `2bb82d33`, the archived actual Selection
33/38-node old-API RED was reproduced without losing the R8 Frame regressions.
Box-owned Surface/Label staging is implemented locally in the current unit;
final expanded FreeBSD verification passes all 54 steps in both profiles,
including owner/fault, full regression and consumer gates. Each canonical run
reports 128 suites / 1,526 cases / 1,056,986 assertions. The separate maintained
parser/native C and Ada suite passes all 18 tests. Both FreeBSD profiles also pass
the bounded actual Selection requested-live retained measurement: visible and hidden
settled/warm process snapshots are 463,535 bytes, with 128 warm prepare calls per
mode and no added Provider work. The recorded maximum is sampled, not an exact
peak; category attribution and unknown-stack limits remain explicit.
Linux Debug and Release at exact implementation commit `1df3f225` pass all
54 steps, each canonical run reporting 128 suites / 1,526 cases / 1,058,656
assertions. Its separate maintained parser/native suite passes all 18 tests.
Both Linux profiles also pass the bounded Selection retained measurement:
visible/hidden settled and warm process snapshots are 531,566 bytes, with
unchanged Provider work over 128 warm prepare calls per mode. The recorded
572,926-byte maximum is sampled, not exact; Linux named-stack attribution,
RSS, allocator footprint and general leak freedom are not claimed. Platform
assertion totals stay distinct without inferring their cause or pixel parity.
After final documentation synchronization, the next step is a fresh assembled
actual Demo census/admission assessment, not an unmeasured cap increase based
on the historical 466 descendants or repetition of completed component units.
The [DD checkpoint](default-ui-density.md#current-checkpoint) distinguishes
verified evidence from uncompleted gates and retains the failure history.
Compiled type-size deltas are not heap or whole-Demo cost results. No direct
Window Surface, inner Stack widening, new DnD session owner or UI policy change
is claimed. Whole-DD completion and physical acceptance remain open.

**Qualified DD unit: C2r concrete Drag_Surface extraction (2026-11-03).**
Ordinary Selection source/target controls replace custom boxes using a passive
owned Label, nine semantic Theme metrics and six borrowed non-draining hooks.
The [DnD contract](dnd.md#concrete-drag_surface-contract) owns the component rules;
Theme owns the metric and inside-outline policy. This is not Prepared admission
or a new Window DnD owner. FreeBSD Debug/Release passes all 50 steps and consumer
gates: each 128 suites / 1,523 cases / 977,684 assertions, Label 77 / 84,289 and
Density 47 / 774,541. The DD checkpoint preserves three compile-only corrections
and the runtime test-Provider binding correction separately. Actual component
coverage is command-level, with safe scalar reentry and one Window DnD route;
Demo App/status migration is source-reviewed/built, not fixture-executed. No
physical, concurrent-drain, active destructive-Provider or heap result is claimed.
Exact implementation `9e476a83c22e045c274b688cab00d3208936f775` also passes
Linux Debug/Release's 50 steps and consumer gates: each 128 suites / 1,523 cases /
979,354 assertions, Label 77 / 84,289 and Density 47 / 776,218. The DD checkpoint
records receipt `afd57c73…`, the verified 1,197-input final source identity and all
log/dependency/binary/cleanup fences. FreeBSD pre-document and Linux final-commit
evidence stay separate, without inferring a cause for differing assertion counts.
C2r is closed at `834d9b03`; the Demo License visibility check is complete.
The [shared R8 contour unit](common-widget-border.md#current-checkpoint) is
implemented and automated-qualified: FreeBSD focused/full and actual visual gates,
plus exact-commit Linux full Debug/Release, pass. Actual visual evidence remains
FreeBSD-only; user aesthetic acceptance is open, with no automatic R6 change.
C2s actual
Selection census 33/38 and expected old-API refusal are archived under
`build/tmp/dd08-c2s-v1/paused-before-ui-v1`, not included in this UI change.
The UI reconciliation closed at `2bb82d33`; C2s has resumed under the active
checkpoint above, preserving that evidence and the existing scope exclusions.

**Previous qualified DD unit: C2q actual Tab directed Prepared ownership (2026-11-03).**
The narrow ordinary Stack page Column → concrete Tab → selected shallow Column
route owns genuine title resources and selected content without a Tab-to-Box
cycle. Every hidden page counts against the existing root budget; no Stack page
cap or generic family grant is introduced. Existing full-root Field authority is
explicit and confined to Tab page Columns. The
[Tab contract](tab-view.md#directed-prepared-ownership) owns the rules, and the
[DD checkpoint](default-ui-density.md#current-checkpoint) owns exact evidence.
FreeBSD Debug/Release passes all 50 steps and consumer gates: each 127 suites /
1,517 cases / 977,545 assertions, Label 77 / 84,289 and Density 47 / 774,541.
The preserved chronology separates the old-API RED, compile omission, test
allocation/vacuity correction, actual Label intrinsic-receipt defect and
Reference overflow-fixture correction. All four new title-quarantine modes
are independently exercised in each profile. The actual twelve/thirteen/empty
Tab fixtures are Legacy-seeded, not cold whole-Demo materialization; the 300/800
wheel lane is not a general width/scale matrix. Two Child_Slot pointers and a
real header owner/array add storage; measured FreeBSD Debug static AFTER sizes
are not requested heap or a fresh baseline delta. Exact implementation
`4e70ffaf2bb4d6fdaf4f9fa72845a84e7bafdf0c` also passes Linux Debug/Release's
50 steps and consumer gates: each 127 suites / 1,517 cases / 979,215 assertions,
Label 77 / 84,289 and Density 47 / 776,218. Its 1,193-source identity and all
log/dependency/binary/cleanup fences are verified. Linux's final implementation
and FreeBSD's pre-document evidence remain distinct, as do platform counts.
The DD checkpoint records exact receipts; no causal or pixel-parity inference
is made. C2q reconciliation is closed; C2r above now owns the ordinary
Drag_Surface extraction. No Selection Prepared admission is implied.
Selection Prepared ownership, whole-Demo quantitative and physical gates remain open.

**Previous qualified DD unit: C2p private Tab scalar extraction (2026-11-02).**
Four private pure helpers are directly used by Legacy layout, with no public
API, record field, owner, page cap or Prepared admission change. Two maintained
cases add literal extreme scalar and selected-page Legacy handoff checks; the
earlier twenty-two Tab cases remain unchanged. Selected-only content work,
all-title header measurement and twelve tabs plus Dynamic Tail are preserved.
The [Tab contract](tab-view.md#shared-private-scalar-equations) owns the arithmetic
and the [DD checkpoint](default-ui-density.md#current-checkpoint) owns evidence
and limits. Corrected FreeBSD Debug/Release qualification passes all 42 steps
and consumer gates: each 127 suites / 1,516 cases / 924,965 assertions, with Tab
24 cases, Label 77 / 83,767 and Density 46 / 722,483. The original negative-extent
oracle failure is preserved. A subsequent exact one-line spec-comment correction
has no executable token change; the FreeBSD receipt remains pre-comment evidence.
Final implementation `5239e54d`, including that comment, also passes Linux
Debug/Release full 42-step qualification and consumers: each 127 suites / 1,516
cases / 926,635 assertions, Label 77 / 83,767 and Density 46 / 724,160, with
source/dependency/cleanup fences verified. Platform counts remain separate.
C2p's final reconciliation was committed and synchronized at `f493c34d`.
C2q above owns the current actual Tab integration and qualification gates; this
historical scalar prerequisite alone did not establish Prepared admission or
whole-DD completion.

**Previous qualified DD unit: C2o concrete Tab selection callback prerequisite (2026-11-02).**
The actual twelve-tab Demo uses the concrete Tab_View with a borrowed callback
and App_Context instead of a derived Demo type. The existing single virtual hook
is preserved; its default copies the pair while Alive under the boundary and
invokes it outside. Clearing does not drain captured callbacks, and derived
hooks opt into registration only through explicit base chaining. The
[Tab contract](tab-view.md#selection-notification-extension) owns these rules.
Two per-Tab borrowed fields add no Window owner or Tab Prepared admission.
Two new maintained cases cover semantic counts, passive registration and
reentrant/lifetime behavior. FreeBSD Debug/Release qualification passes all 42
steps and consumer gates on the first attempt: each 127 suites / 1,514 cases /
924,931 assertions; Tab has 22 registered cases, Label 77 / 83,767 and Density
46 / 722,483. Exact implementation `6ae6fb0d` also passes Linux Debug/Release:
each 127 suites / 1,514 cases / 926,601 assertions, Label 77 / 83,767 and Density
46 / 724,160, with all 42 steps, consumer gates and source/dependency/cleanup
fences verified. Platform assertion counts remain distinct. The
[DD checkpoint](default-ui-density.md#current-checkpoint) owns exact evidence
and limits. Final reconciliation is committed and synchronized at `226e4dc1`;
C2p above owns the private pure Tab scalar extraction used by Legacy, not Tab
Prepared ownership. Selected-page-only work, all-title header measurement
and the twelve-tab Demo plus thirteenth Dynamic Tail must remain intact; no
Stack page cap is imported. No Selection custom-DnD, whole-DD or quantitative
completion is claimed.

**Previous qualified DD unit: C2n direct settled Expander/Stack bridge (2026-11-02).**
The existing Expander/Box owner is forwarded only to a generic Column page of an
ordinary Stack, with matching selected/hidden cache scope and no new fields,
owner, axis or capacity. The actual subset reproducer reaches its seven-Widget
page / twelve-Widget Window census and the intended old-API admission RED.
Basic Debug admission passes 19 steps (Label 77 / 83,767; Density 46 / 714,477).
Expanded Debug also passes 19 steps (Density 46 / 722,483; Label unchanged).
FreeBSD Debug/Release full qualification and consumer gates pass all 42 steps:
each 127 suites / 1,512 cases / 924,888 assertions, with exact source/log/
dependency and cleanup fences. Exact implementation `fedd666b` also passes
Linux Debug/Release: each 127 suites / 1,512 cases / 926,558 assertions, Label
77 / 83,767 and Density 46 / 724,160, with all 42 steps, consumer gates and
source/dependency/cleanup fences verified. Platform assertion counts remain
separate. The [DD checkpoint](default-ui-density.md#current-checkpoint) owns
receipts and limits. Final reconciliation is committed and synchronized at
`b236b387`; C2o above owns the concrete Tab selection extension prerequisite.
No Tab Prepared implementation or admission is claimed. This bridge remains
only a Selection prerequisite: custom DnD widgets stay Legacy, and whole-DD and
quantitative completion remain open.

**Previous qualified DD unit: C2m actual immutable-adapter List ownership (2026-11-02).**
The actual bounded List pool is integrated through its Frame/Row scalar bridge,
not a fake View. Window retains the genuine List candidate in its existing
seven-slot owner table; root and real-axis limits remain unchanged. Callback
preflight, fresh binding stamps, one fresh outer recapture and uncertain cleanup
are separate authority/lifetime obligations. Local inactive and hidden intrinsic
lanes do not materialize rows. Real offset notifications remain intact; strict
warm reuse applies only after the root settles.
The [DD checkpoint](default-ui-density.md#current-checkpoint) owns preserved
compile/fixture failures and exact qualification evidence. Debug focused
v14 passes 19 steps (Label 77 / 83,767; Density 45 / 714,327), with all source,
log, dependency and cleanup fences verified. FreeBSD Debug/Release full 42-step
qualification and consumer gates pass: each 127 suites / 1,511 cases / 916,732
assertions. Exact implementation `0109436c` also passes Linux Debug/Release:
each 127 suites / 1,511 cases / 918,402 assertions, Label 77 / 83,767 and Density
45 / 716,004, with all 42 steps, consumer gates and same-source/cleanup fences
verified. Platform assertion counts remain distinct. AFTER-only FreeBSD Debug
type storage is recorded separately from unmeasured allocator requests and
whole-page heap. Final reconciliation is committed and synchronized at
`24c2df3b`; the current C2n checkpoint owns the next bounded bridge. That remains
a Selection prerequisite only: its custom DnD boxes stay Legacy,
and Tab requires separate owner assessment. No exhaustive List, whole-Demo or
full-DD completion claim is made.

**Previous qualified DD unit: C2l Label binding-staging prerequisite (2026-11-02).**
Two internal helpers stage attached intent or resource-empty detached factory
identities; equal Widget factory binds avoid identity callbacks. No record fields
or new resource owners are added. Debug focused 15-step qualification passes:
Label 77 / 83,763 and Density 44 / 654,946. Final FreeBSD Debug/Release full
qualification and consumer gates pass: each 127 suites / 1,510 cases / 857,347
assertions, with all 34 steps and provenance/cleanup fences verified.
Exact implementation `ca190408` also passes Linux Debug/Release: each
127 suites / 1,510 cases / 857,340 assertions, with the same focused counts,
all 34 steps, consumer gates and same-source/cleanup fences verified.
The [DD checkpoint](default-ui-density.md#current-checkpoint) owns receipts,
technical failures and precise authority/lifetime obligations.
C2l alone does not admit actual List_View or measure heap costs. Its final
reconciliation is committed and synchronized at `7a4d8ff1`; C2m above owns
the current integration and qualification work.
Whole-DD, whole-page quantitative and physical acceptance gates remain open.

**Previous qualified DD unit: C2k real-axis guard prerequisite (2026-11-02).**
The normalized 1–14 real-axis Multi_Guard retains pair wrappers and existing
Window owner limits. FreeBSD Debug/Release 34-step qualification and consumers
pass: 127 suites / 1,508 cases / 857,305 assertions per profile. Exact
implementation `a856a0ff` also passes Linux: 127 / 1,508 / 857,298 per profile,
with all focused/consumer gates and same-source fences verified. Measured
FreeBSD Debug storage remains `Multi_Guard` 248 bytes / `Pair_Guard` 48 bytes;
no Linux size or requested-heap claim follows. The [DD checkpoint](default-ui-density.md#current-checkpoint)
owns exact receipts and preserved List RED.
C2k reconciliation is committed and synchronized at `a58ec7d7`; C2l above owns
the next prerequisite. List admission remains open and must account for actual
realized rows and adapter binding/staging authority.
No fabricated axis, new state owner, whole-DD completion or budget increase is
claimed. Preserve Frame boundary 1 and exclude endpoint-button work.

**Previous qualified DD unit: C2j actual Text Editor scalar layout (2026-11-02).**
The actual Demo constructor fixture has now executed its seven-Widget page /
twelve-Widget Window census and intended old-API native admission refusal.
The bounded integration consumes only the existing Stack-page
Frame → Column → exact Editor path;
Document/viewport staging remains independently owned. Core scalar/hold/mode
regressions and final FreeBSD focused30/full34/consumer gates pass in both
profiles: canonical127/1,506/857,210, Density44/654,946, Label75/83,721.
AFTER-only FreeBSD Debug compiled storage and final object pins are verified;
no Linux type-size measurement is claimed. Exact implementation `714ac28d`
also passes Linux full34: canonical127/1,506/857,203 per profile, with the same
focused counts and all consumer gates. The current C2j unit is qualified.
Its final documentation reconciliation is committed and synchronized at
`869c1e33`. The subsequent actual List assessment and real-axis prerequisite
are owned by C2k above; no historical census alone grants admission.
Actual requested allocation and whole-page CPU/heap costs remain unmeasured
under the existing broader gate. No full-DD, whole-page budget or physical
acceptance claim is made. The [DD checkpoint](default-ui-density.md#current-checkpoint)
owns the preserved RED, failures and exact final evidence. Preserve Frame track-side
boundary1; do not resume endpoint-button work or modify Nimf/Clair/Cim.

**Previous qualified DD unit: C2i actual Theme page / qualified Field scope (2026-11-02).**
The existing generic View/Box route forwards complete-root Field qualification
without increasing default ancestry or root budgets. Actual constructor census
proves the Theme66 page / Window71 fixture; interaction and full-Demo acceptance
are separate. FreeBSD focused30 and full34 pass Debug/Release, with full
127 suites/1,505 cases/842,784 assertions each and all SDK/Theme/ABI/consumer/
Demo gates. Exact implementation `1fee616a` also passes Linux full34,
127/1,505/842,777 per profile, with all focused and consumer gates passing.
The [DD checkpoint](default-ui-density.md#current-checkpoint) owns exact
evidence and preserved failures. Its documentation reconciliation is committed and synchronized;
C2j above owns the subsequent actual Text Editor admission work.
Whole-page quantitative costs, remaining owner families, full466/root-budget
and physical gates remain open; do not resume endpoint-button work.

**Completed bounded follow-up: Frame / Scroll_Bar track-side boundary (2026-11-02).**
The maintainer selected a shared outer Frame outline without an added gap.
[Common border](common-widget-border.md#current-checkpoint) owns this separate
paint-only unit, implemented in `05b5175f` and verified on FreeBSD/Linux
Debug/Release. This follow-up is complete and endpoint buttons remain out of
scope. The subsequent continuous DD resume now governs the active work.

**Previous qualified DD unit: C2g generic View-owned settled Expander (2026-11-02).**
FreeBSD focused30 and full34 pass both profiles; canonical tests report
127 suites/1,503 cases/770,312 assertions each, with explicit SDK/Theme/ABI/
consumer/Demo gates. The existing owner/nullable content slots are reused;
no root-cap, provider, Stack Row or Theme-page admission change is included.
The actual 15-Widget generic View fixture and six additional intrinsic
asymmetric cleanup modes preserve ordinary regressions. An equal-value
setter mistake in the new stale test was corrected without changing the
production no-op contract; original failure/diagnostic evidence remains.
The [DD checkpoint](default-ui-density.md#current-checkpoint) owns exact
receipts, scope and limits. Exact implementation commit `a424856f` also passes
Linux34: both profiles report 127/1,503/770,305, with all gates, logs, source
and 421 dependency pins verified and Xvfb0. Documentation-only reconciliation
records the result. Its one-unit pause was superseded by the maintainer's
continuous DD resume on 2026-11-02; DD as a whole remains open.

**Previously completed bounded unit: Frame four-corner rounding (2026-11-02).**
Implementation `c893eb40` reuses Button's Theme radius without changing layout,
child clipping or scrollbar appearance. FreeBSD and exact-commit Linux
Debug/Release canonical tests and ABI/C/Ada/demo gates pass; the
[common-border checkpoint](common-widget-border.md#current-checkpoint) owns
the exact results and limits. Its implementation remains preserved by C2g.
Scrollbar/child-corner visual follow-ups remain outside the current DD scope.

**2026-10-31 DD-08 caller CPU observed on FreeBSD Debug/Release.**
The test-only native clock boundary reports 256-Field warm medians of
247.152/134.839 us per call, without claiming latency or whole-process CPU.
Both canonical suites pass 127 / 1,458 / 144,097; repeated Session probes,
15 clock/runner regressions and instrumented instruction checks also pass.
A pre-existing early-return timing assumption found in Linux qualification
is repaired without changing production cancellation. Exact `41622d4a`
also passes Linux Debug/Release (127 / 1,458 / 144,090 each) and all 24
qualification steps with source/dependency preservation. The [DD checkpoint](default-ui-density.md#current-checkpoint)
owns exact receipts and failure-preserving process-group cleanup evidence.

**Previous qualified DD checkpoint:** C2f settled Expander owner plus its existing ordinary
Box/navigation caller. Coherent collapsed and expanded endpoints are supported;
running animation and generic intrinsic Box admission remain excluded. Six
production files use the existing nullable content pointer, not another scope
flag or slot registry. Corrected eight-file focused134 passed both profiles
(f62698bd): Reference75/83,715 and Density40/382,559, 34 zero exits and 100
expected cleanup exits86, with logs/source/dependencies preserved and Xvfb0.
The test-only required-argument compile failure and the genuine intrinsic title-
cache dispatch failure/diagnostic are preserved, with the original oracle intact.

Compiled Object2360 and Box Child_Slot488 are unchanged; Candidate488-to496 is
only a type-storage observation. The maintained two-endpoint AFTER-only retained
probe adds no Tester and asserts actual pointers/holds/resources over13 phases.
Final nine-file focused138 passes both profiles, including all four strict
endpoint traces. Final FreeBSD full186 also passes both profiles: 127 suites,
1,502 cases and 581,829 assertions each, 76 zero and 110 expected cleanup exits.
All186 logs/current source/dependency artifacts are verified and Xvfb exits zero.
Exact-commit Linux186 also passes both profiles at 127 suites/1,502 cases/
581,822 assertions, with all logs/source/421 dependencies verified and Xvfb0.
Actual AFTER-only immediate-origin allocation is also qualified: all48 raw
snapshots replay, four endpoint/profile cases, disjoint owner/buffer lifecycle
and separate resource/external ledgers. No old-zero, savings,
new page or full466 claim follows. That qualified C2f unit and its evidence
reconciliation preceded the current C2g increment; DD-08/full466 remains open. The [DD checkpoint](default-ui-density.md#current-checkpoint)
records the exact failure chronology and qualification limits.

**Previous qualified checkpoint:** C2e closed layout-equivalent Menus28 composition;
existing-API admission RED and corrected both-profile admission green are
established; expanded focused122-v2 (c8fcfc78) and full170 (22556ed3) passed. Both full
profiles passed127 suites/1,501 cases/572,754 assertions with preserved source,
logs and Xvfb0. Exact-commit Linux170 passed on clean85ce59de (d47898b0),
both profiles 127 suites/1,501 cases/572,747 assertions, with all logs/source/
dependencies preserved and Xvfb0. Matched actual Box origin comparison passed (180da336): 176 raw snapshots
reparsed, both profiles retain the same 440-byte outer request and unchanged
Label Candidate requests; measured child-buffer increases are 0/16/480/4,096
bytes at 0/1/30/256 children. This all-arity cost is not a type-derived stride,
savings or whole-page heap total; unresolved external allocations remain separate.
Three production files give Box direct
Menu child ownership only for the exact View-owned ten-position page and its
single preview Row. Default narrow warm queries remain negative, including
inactive Menu slots; original-root256 and old special routes are unchanged.
No popup/action integration, generic Menu leaf grant or full466 closure follows.

The first compile failure removed one redundant exhaustive-case others arm.
The first full-behavior native failure assumed hidden root-width growth erased
the View's last-arranged cap. Fresh source and passive actual measurements
established that false premise; the test-only correction preserves exact hidden
history and distinguishes wider selected View recapture from Menu allocation
without reflow. Both failures and diagnostic restoration remain preserved.
Compiled Child_Slot472->488 affects every Box slot, not only Menus pages;
the matched actual before/after requested-buffer costs are qualified above.
The detailed [DD checkpoint](default-ui-density.md#current-checkpoint) preserves
the exact native and allocation receipts and their scope limits.

**Previous qualified checkpoint:** C2d ordinary Reject_Overflow Menu_View owner;
FreeBSD focused 114/full 162, exact-commit Linux 162 and narrow requested-allocation
gates passed. Eight source files retain the existing compact predicate
and immutable Box.Planning,
add actual-arity item/separator ownership, and close sequential owned-Column
publication provenance through Box.Prepared plus both Box publishers and Legacy
entry hooks. No Menus28/page/Window admission or root-limit expansion follows.

Original-envelope measurement and ordinary allocation remain separate without
reflow; the closed owned Column follows direct Legacy measurement/arrangement
even when locally hidden. Intrinsic has no Geometry/draw authority. All rows,
including inactive items/separators, participate in revision-stamp proof; active
items add child-resource/resolved-color checks. Successful siblings settle
independently; uncertain row cleanup retains Column/View obligations and rejects
retry. The full root still counts every owned Label within 256.

The first compile-only attempt failed on one redundant context clause, preserved
as receipt e38c1f84; the one-line correction passed compile-v2's four steps in
both profiles (c265e78c), without new test execution. Compiled MenuView Object
is 2952 (+104), Box Object remains 4256, Candidate is 696 and Row_Slot 216 bytes
(5f799884). The live probe's byte-rounded Row_Slot value payload is 210, not padded
object storage 216 or an inferred vector stride. These are not requested allocation
evidence. Focused 114 passed (96abcca3), including native heights 475 > 114 > 19,
six cleanup modes and four strict phase traces. Full 162 passed (c174a4a2): both
profiles 127 suites/1,500 cases/526,585 assertions, preserved source/dependencies
and Xvfb exit zero. Test-only aggregate syntax, ordinary Box allocation protocol
and false Label clipping premises were corrected with original failed receipts
preserved in the detailed checkpoint. Linux 162 passed on clean c3de246b
(defc1542). Actual immediate-origin result 090dcb12 reparsed 96 snapshots across
both profiles and four shapes: Menu_View Candidate requests 728 bytes, with
row buffers 0/27,224/656/54,440 for empty/126 items/preview/252 separators.
The owner and any row buffer survive certain settlement until disposal;
child candidate origins are zero at settled. These are narrow requested origins,
not type-size arithmetic, whole-page heap, RSS or unsampled peaks; external
unresolved allocations remain separate. Menus28 composition and full DD-08
remain open. The detailed
[DD checkpoint](default-ui-density.md#current-checkpoint) owns all gates.

**Previous qualified checkpoint:** C2c exact Menu item Prepared owner;
FreeBSD, exact-commit Linux142 and narrow requested-allocation gates
qualified. The new one-Label owner separates forced intrinsic measurement from
ordinary allocation/draw authority, preserves resolved-color cache provenance
without prepare-time persistent Label projection, and fences uncertain cleanup.
It does not grant Menu_View, popup, Box or Window page capability.

Reference direct/isolated, native wrapping/draw and retained-phase gates passed
focused94 and full142 across Debug and Release. Full142 reports 64 normal exits
zero and 78 expected exits 86; both profiles have 127 suites, 1,498 cases and
506,029 assertions. The production type-view compile correction, test constant
warning and two fixture input-discrimination corrections remain recorded.
No old-API behavioral RED is claimed for the new package.

Menu item Object grows 2080 to 2192 compiled bytes (+112); the new Candidate
payload is 392 bytes. There is no prior Prepared candidate allocation baseline.
Clean source `6a7b9bebb1415868b9a17bbe784164ce70066a50` passed Linux142;
both profiles report 127 suites, 1,498 cases and 506,022 assertions. The same
source and native binary fences precede both-profile requested-origin evidence:
Menu candidate 392 bytes from creation through settlement; separate Label
candidate 752 from capture through completed observation, zero after settlement.
Both categories are zero after disposal. Twelve sampled phases agree; I/O
warmup is unsampled and unresolved external evidence is kept separate.
Native payload/hold observations and actual requested origins remain separate;
none is a whole Menu/page retained-memory or RSS measurement.
C2b is qualified on both hosts. Whole DD-08/full 466, whole-page retained memory
and full Demo performance remain OPEN; existing bounded-owner evidence does not
substitute for those later gates.

The preceding bounded-owner commit `4ea56e94` passed all 34 FreeBSD steps
(canonical Debug/Release 127 / 1,461 / 144,199 each).
Linux exact `4ea56e94` also passed all 34 steps and both canonical suites
(127 / 1,461 / 144,192 each), preserving source/dependencies and clean SHA.
Receipt: `build/tmp/dd08-scroll-owner-v1/linux-full-result.json`, SHA-256
`8211f272e79c4a41c09efe5eb2b8a2af14c5c6bd1be4cb9f90df05d95388b9c4`.
Those results do not qualify the newer hidden-page source.

The preceding selected-page commit `c3697d38` passed all 34 FreeBSD steps
(canonical Debug/Release 127 / 1,461 / 144,199 each).
Linux exact `c3697d38` passes all **34** steps and canonical Debug/Release
**127 / 1,461 / 144,192** each, with clean same-SHA/source/dependency preservation.
Receipt: `build/tmp/dd08-progress-scroll-v1/linux-full-result.json`, SHA-256
`2be560879e82f430ec8198e5b19814b598f3957b479c3b965908fb871dedb2e4`
Those results do not qualify the newer owner-collection source.

The preceding compact-storage unit `f23df1f8` is qualified on FreeBSD and Linux:
canonical Debug/Release each pass 127 / 1,459 / 144,103 on FreeBSD and
127 / 1,459 / 144,096 on Linux, with 32 driver steps per host. Those receipts
do not qualify the subsequent selected-page source.

**2026-10-31 DD-08 hidden Field intrinsic-only repair verified on
FreeBSD.** A new RED reproduced selection geometry access into a hidden
measurement-only snapshot's absent variant. Only the two geometry builders
are now skipped; shaping, scalar measure and existing ownership remain.
Final Debug/Release canonical tests each pass 127 suites / 1,458 cases /
144,097 assertions, focused tests 55 / 26,252, and eight Demo/interface/ABI
gates. The later exact-commit Linux qualification above also covers this
repair. The
[DD checkpoint](default-ui-density.md#current-checkpoint) owns exact evidence.

**Previous resume (superseded):** caller-task CPU and separately scoped
Window/Candidate retained allocations, then real 49-node Progress/Scroll
and full 466-node Demo. Native reference-form/operator and DD-07 consumer
gates remain independent; no whole-roadmap completion is implied.

**2026-10-31 DD roadmap explicitly resumed — DD-08 scalar cache unit
verified on FreeBSD; whole roadmap remains OPEN.** Under the existing
exact LCBS, Field cache validation now reads its protected enabled/focus-cue
scalars without reacquiring two public-getter leases. Current-baseline
Debug/Release 256-Field caller wall medians improve from 795.905/575.358
to 248.548/134.317 us; controlled Debug instructions fall 69.02%.
Matching-source canonical full tests pass 127 suites, 1,457 cases and
144,081 assertions in each profile, plus eight Demo/interface/ABI gates.
The [DD checkpoint](default-ui-density.md#current-checkpoint) owns the
reviewed call-path proof, independently changing scalar regressions and
hash-sealed evidence. The exact `cf3dc242` commit also passes Linux canonical
Debug/Release: 127 suites / 1,457 cases / 144,074 assertions per profile
and eight additional gates, with clean same-SHA synchronization.

**Previous resume (superseded):** close the hidden measurement-only Field geometry defect,
then obtain caller-task CPU and separately scoped Window/Candidate retained
allocation evidence before resizing. Continue real 49-node Progress/Scroll
and full 466-node Demo under the original Window publisher. DD-01–04 native
reference-form and operator gates remain separate; DD-07 Nimf consumer
migration is outside the current no-edit boundary. Do not reopen completed
Auxiliary work or infer whole-roadmap completion from DD-08 progress.

**2026-10-31 Auxiliary Window delivery complete within qualified profiles.**
Current contracts are owned by [popup profiles](../architecture/window-size-control.md#supported-popup-profiles),
[host authority](../architecture/runtime-model.md#host-target-authority-and-fitting)
and [compact layout/cost limits](../architecture/layout-model.md#compact-hierarchy-cost-and-finite-duration-scope).
Existing Window/Menu_View/Action/Scroll/Renderer owners preserve DCTR, LCBS and
EBRA boundaries. The completed roadmap is removed; Git history owns its
chronology. [Build/test procedures](../build-system.md#public-ordinary-menu-sdk-and-compact-duration-probes)
own reproducible qualification paths.

Final code checkpoint `46545e3b1910be8631000613f3a897b1f22e3bab` retains the
qualified full Debug/Release and static/shared installed-SDK results.
FreeBSD passes 127 suites / 1,457 cases / 144,075 assertions per profile;
Linux passes 127 / 1,457 / 144,068. Accepted public campaigns are
`build/tmp/ordinary-public-regression-freebsd-v1` and
`build/tmp/ordinary-public-linux-v3`; failed/partial receipts remain separate.

The 300-active-second same-Session compact campaign passes both profiles:
FreeBSD Debug/Release complete 8,574/10,758 cycles; Linux 10,613/14,164.
Every cycle returns to its original terminal resource/backlog baseline; RSS
bounds and separate Destroy-admission/deferred-retirement measurements pass.
This is finite evidence, not unlimited stability or constant-time cleanup.
Synchronous 4,096-row Enter (~0.93 s) and Back (~0.50 s) remain latency limits.
The original eight-cycle regression remains unchanged.

XCB ordinary menus are enabled, with the documented overlapping-button
retirement limitation. Wayland host support remains exact-target,
same-connection, fixed-extent, unit-scale and one-shot; actual compositor
evidence covers only the declared isolated Linux Sway scenes. Input-context
automatic outside dismissal, arbitrary-edge fitting, general Wayland
ordinary/auxiliary roles and Cocoa/Windows popup roles are not claimed.
Nimf consumer porting is outside this toolkit delivery.

**Exact resume:** no Auxiliary work remains active under this accepted scope.
Reopen only for a concrete consumer/backend requirement or new failure evidence;
additional support needs separate authority and qualification. Do not start
another roadmap automatically. The later explicit DD authorization is now
recorded above; independent portfolio gates retain their existing status.

**2026-10-25 DD-08 focused instruction/heap evidence — FreeBSD Debug
complete; full-Demo Prepared OPEN.** The existing opt-in 2/256/257 Window
boundary probe now supports bounded single-run Callgrind or Massif under
independently owned Xvfb, without runtime changes. Debug three-phase
Callgrind attributes **82.91%** of instructions (inclusive) to Field
Prepared cache checks versus **12.17%** to root admission and **1.99%** to
root direct-child revisions. Whole-fixture Massif peaks at 3,707,344 bytes;
transient Field candidates are prominent, but per-Window *retained* memory
remains unproven. Four focused native/profiler modes pass; previous unchanged
production full-suite passes remain valid. The [DD-08 checkpoint](default-ui-density.md#current-checkpoint)
owns SHA-256 evidence, boundaries and the exact Field cache/heap-lifetime
and 49-node Progress/Scroll resume. Both 256 bounds and the Window publisher
are unchanged.

**2026-10-25 DD-08 one-pass warm-cache Window admission — FreeBSD
Debug/Release complete; whole-Demo Prepared OPEN.** Same-LCBS repeated
full-tree eligibility was removed from *warm* Window Prepared reuse; cache
misses still require full admission before candidates/Provider work. Matched
Debug 256-Field 128-call median **870.006 -> 791.903 us (-8.98%)**, with
unchanged exact 256/257 admission and Reference resource ownership. Both
profiles pass owned-Xvfb full regressions (**122 suites, 1,383 cases,
133,946 assertions each**) and **8/8** Demo/SDK/Theme/C ABI gates. Both
256 limits, original Window publisher and DCTR/LCBS/EBRA remain unchanged.
The [DD-08 checkpoint](default-ui-density.md#current-checkpoint) owns exact
A/B provenance and the next genuine per-Window heap/caller CPU attribution
and 49-node Progress/Scroll resume; full-Demo Prepared stays OPEN.

**2026-10-25 DD-08 actual Demo composition/budget audit —
FreeBSD construction evidence complete; full Prepared OPEN.**
The Demo-only `--dd08-tree-audit` captures the real Window-owned
Widget graph under LCBS and checks all seven original Scroll pairs
through the existing `Multi_Guard`, without publication or a second
owner. Both Debug/Release show **466 nodes = 101 shell + 365 in 12
pages, maximum depth 9, 7 Viewports/14 unique axes**. Two Bars
have non-Viewport Context owners (manual application Scroll and
List_View). The 256-node Prepared gate remains unchanged.
The bounded audit tool and exact page inventory, validation and
resource-budget/Progress-Scroll resume are in
[DD-08 Current Checkpoint](default-ui-density.md#current-checkpoint).
FreeBSD Debug/Release Demo audit **2/2**, full Xvfb regressions
**122 suites, 1,383 cases, 133,946 assertions each**, and normal
Demo startup smokes **2/2** pass. The independently verified receipt has zero
source/binary/log SHA-256 mismatches.

**2026-10-25 DD-08 hidden complete Basics measurement-only
publication — original Window four-axis guard complete; full Demo OPEN.**
The complete eleven-child Basics page now publishes through one
original Window root whether selected or hidden. Hidden mode
publishes only scalar Viewport/Label/Bar/Row measurements, retaining
prior Geometry and both hidden Scroll Context axis states. One
four-axis guard protects the arranged sidebar and no-op hidden
pair, with distinct measurement-only cache witnesses. The focused
selected/hidden transitions and isolated post-child fault prove
the bounded fail-closed path. Final-source validation and the next
Demo budget/seven-Viewport gate are in
[DD-08 Current Checkpoint](default-ui-density.md#current-checkpoint).
Final-source Debug/Release Xvfb suites each pass **122 suites,
1,383 cases, 133,946 assertions**; focused DD-08 passes **19 cases,
2,407 assertions**, Demo **2/2** and SDK/Theme/C ABI **6/6** gates
pass with **zero SHA-256 mismatches**.

**2026-10-25 DD-08 selected complete Basics log Scroll —
original Window four-axis commit complete; hidden full page OPEN.**
The existing Window, not Stack or Box, now exclusively publishes the
selected eleven-child Basics Column's nested Scroll/Bar and the
sidebar Scroll under one four-axis guard, with full-root admission,
freshness, corrective recapture and warm cache. Ordinary Box/Stack
publishing remains disallowed. A dedicated isolated root-fault probe
confirms terminal Window quarantine. The hidden full Basics page
still uses Legacy. Final-source Debug/Release full Xvfb suites each
pass **122 suites, 1,383 cases, 133,932 assertions**; focused DD-08
passes **19 cases, 2,393 assertions**, Demo **2/2** and SDK/Theme/
C ABI **6/6** gates pass with zero SHA-256 mismatches.
Validation and the next hidden-page gate are in
[DD-08 Current Checkpoint](default-ui-density.md#current-checkpoint).

**2026-10-25 DD-08 Window-root Menu/main/sidebar/Stack scalar proof —
two-pair freshness complete; Window nested publication OPEN.**
The actual eleven-child Basics Column can now be staged through the
entire original Window-root-bound Box with both distinct Scroll
candidates, correct hidden/selected natural measurements, exact
selected Row allocation, and one ordered four-axis revision check.
The hidden Bar has an explicit measurement-only stage without Geometry;
unvalidated publication remains vetoed. Both FreeBSD Debug/Release
Xvfb runs pass 122 suites, 1,383 cases, 133,918 assertions each;
focused DD-08 passes 19 cases and 2,379 assertions; Demo 2/2
and SDK/Theme/C ABI 6/6 gates pass. The exact validation receipt
and next original-Window integration step are in
[DD-08 Current Checkpoint](default-ui-density.md#current-checkpoint).

**2026-10-25 DD-08 real Basics eleventh log Row —
scalar-only Stack/Box preparation complete; Window publication OPEN.**
An explicitly opted-in, exact eleven-child Basics Column now stages its
nested Scroll(Label)/Bar measurement through borrowed Box/Stack scalar
constraints and can derive the selected allocation without axis or
Geometry writes. Ordinary Stack/Box publication rejects this nested Scroll;
the default Window admission remains unchanged, so the full Basics page
still chooses Legacy. Debug/Release full Xvfb each pass **122 suites,
1,383 cases and 133,903 assertions**, focused DD-08 **19 cases,
2,364 assertions**, Demo **2/2** and SDK/Theme/C ABI **6/6**.
The independently checked SHA-256 receipt and exact
Window integration resume are recorded in
[DD-08 Current Checkpoint](default-ui-density.md#current-checkpoint).

**2026-10-25 DD-08 bounded dual direct Scroll Rows —
original Window four-axis atomic publication complete; full Demo OPEN.**
Two direct Row(Scroll_Viewport, Scroll_Bar) siblings now share one
Window-owned four-axis Multi_Guard, with whole-batch preflight, exact
dual candidate settlement, full legacy parity, cross-pair ABA, warm
cache and terminal root-fault quarantine. The actual Basics log remains
nested in a Stack Column, so its full eleven-child page still selects
whole-root Legacy. Final-source FreeBSD Debug/Release full Xvfb suites
each pass **122/122 suites, 1,382 cases, 133,893 assertions**;
focused DD-08 **18 cases/2,354 assertions**, Demo **2/2** and
SDK/Theme/C ABI **6/6** pass. Independently verified SHA-256
receipt and exact next gate are owned by
[DD-08 Current Checkpoint](default-ui-density.md#current-checkpoint).

**2026-10-25 DD-08 bilateral Basics log Scroll(Label) —
single-Viewport Prepared complete; full Demo OPEN.**
The real Basics log's bilateral Scrollable Viewport/direct Label now
uses the original Window root Row/Bar candidate and single-pair guard,
with immutable Label preparation and atomic Window publication.
The complete Basics page still has **two Viewports** and remains whole-root
Legacy until a two-pair Window owner graph is proven. Final-source FreeBSD
Debug/Release full Xvfb each pass **122/122 suites, 1,381 cases,
133,882 assertions**; focused DD-08 **17 cases/2,343 assertions**, Demo
**2/2** and SDK/Theme/C ABI **6/6** pass. The independently verified SHA-256
receipt and exact next resume are recorded at
[DD-08 Current Checkpoint](default-ui-density.md#current-checkpoint).

**2026-10-25 DD-08 Basics control-prefix — FreeBSD Debug/Release automated-complete; full Demo OPEN.**
The existing Stack/Box/Window owner now stages the first ten actual Basics
page children, including its two Text_Fields, Hyperlink and two-Button Row.
Hidden descendants publish measurement without Geometry or caret effects;
whole-root admission still rejects the actual final Scroll/Bar log Row.
Final FreeBSD Debug/Release full Xvfb each pass **122/122 suites, 1,380 cases,
133,870 assertions**; focused DD-08 **16 cases/2,331 assertions**, Demo
**2/2** and SDK/Theme/C ABI **6/6** pass. The independently checked SHA-256
receipt, unsupported full Basics Scroll shape and exact next axis-pair gate
are documented at the [DD-08 Current Checkpoint](default-ui-density.md#current-checkpoint).

**2026-10-25 DD-08 Framework-shaped Stack Column —
FreeBSD Debug/Release automated-complete; full Demo OPEN.**
The single Stack-held Column can now match the real Framework page's
eight Labels, two direct Buttons and final three-Button Row as well
as the prior Overview Label-only shape. Hidden deep measurements
publish without Geometry; the original Window owns the atomic commit.
Unsupported page shapes remain whole-root Legacy. Final-source FreeBSD
Debug/Release full Xvfb suites each pass **122/122 suites, 1,380 cases,
133,825 assertions**; focused DD-08 **16 cases/2,286 assertions**,
Demo **2/2** and SDK/Theme/C ABI **6/6** pass. Independent SHA-256
receipt and exact next gates are owned by the
[DD-08 Current Checkpoint](default-ui-density.md#current-checkpoint).

**2026-10-25 DD-08 source inventory — next real Demo page gate.**
A fresh 2026-11-01 constructor audit corrects the historical root-kind inventory:
eight Columns, three Scroll_Viewports and the Theme Row shell owning its View
and bound vertical Bar, with additional nested Viewports. The recorded Theme66
count is not independently reverified or changed by this source-only correction. The Overview Label-only
proof does not admit the other real page shapes. Extend the existing
Stack/Box/Window owner for one complete additional real page shape first;
unsupported trees stay whole-root Legacy. See the
[DD-08 Current Checkpoint](default-ui-density.md#current-checkpoint).
Source inspection only; no new runtime acceptance is claimed.

**2026-10-24 DD-08 Overview-shaped Column page -
FreeBSD Debug/Release automated-complete; whole Demo OPEN.**
The existing Stack.Prepared now exclusively holds one direct
Column(Label x1–9) page among its 2–12 Button/Column pages;
it measures hidden Column/Label descendants without Geometry
writes or a second layout owner. The actual Demo Overview
contains nine direct Labels; the remaining eleven heterogeneous
pages and multi-Viewport graph are not admitted. The attached
Window regression checks exact Legacy measure/Geometry, selection
ABA, hidden text and cache, unsupported shape refusal/recovery
and post-child/pre-root Window quarantine. FreeBSD Debug/Release
whole suites each pass **122/122 suites, 1,380 cases,
133,784/133,784 assertions**; Demo **2/2** and
SDK/Theme/C ABI **6/6** pass. See the
[DD-08 Current Checkpoint](default-ui-density.md#current-checkpoint)
for source-sealed SHA-256 evidence and precise limitations.

**Next DD-08:** extend exact measurement-only Box candidate ownership
to more real Demo Column page shapes without hidden Geometry writes;
then solve the ~466-node resource budget and all seven Viewport
axis pairs under the original Window's one guarded publication.
Unsupported pages must use whole-root Legacy. Ambiguous release,
multi-axis ABA, collapsed Expander and physical native/pixel gates
remain open.

**2026-10-24 DD-08 bounded twelve-Button Stack page contract -
FreeBSD Debug/Release automated-complete; real Demo still OPEN.**
The existing Stack.Prepared/Box/Window ownership path now supports
2–12 Button pages, measuring all hidden Button/Label pairs while
only arranging the selected page. The six-group Expander navigation
root and twelve-Button Stack commit through the original Window
LCBS and sole Scroll-axis guard. Both focused suites prove
Legacy parity, hidden-text and selected-page ABA, count-bound
refusal/recovery and terminal post-child root quarantine.
FreeBSD both-profile full Xvfb tests pass **122/122 suites,
1,380 cases, 133,775/133,775 assertions**, plus Demo **2/2**
and SDK/Theme/C ABI **6/6**. The
[DD-08 Current Checkpoint](default-ui-density.md#current-checkpoint)
owns exact SHA-256 evidence, limits and next resume.

**Next DD-08:** the twelve actual Demo pages are heterogeneous
Columns. Add bounded, ownership-complete **measurement-only
hidden Column page** staging before widening Stack admission,
then extend the original Window plan to all supported pages.
The approximately 466-node, seven-Viewport real Demo remains
over the existing 256-node/one-axis-pair budget; establish
bounded lifetime/resource proof and a single ordered 1–7-pair
axis preflight before whole-Demo Prepared publication. Unsupported
page trees and animation stay whole-root Legacy; native physical/
pixel, release-fault and extreme scale/ABA gates remain OPEN.

**2026-10-24 DD-08 bounded six-group Expander navigation -
FreeBSD Debug/Release automated-complete; full Demo OPEN.**
Under the existing single Window LCBS and one Scroll
Multi_Guard pair, the bounded Menu/main/sidebar root now
accepts one to six fully expanded, animation-settled
Expander groups with the Demo's 6/5/6/8/6/2 Button
counts and final toggle. Expander.Prepared holds
one title Label candidate per group; the original
Box.Prepared/Scroll/Window owners retain and publish
all content and axes together. The attached Window
regression checks the entire hidden-inclusive Widget
graph against Legacy, warm cache, last-title mutation,
axis ABA, unsupported shapes and animation rejection;
the isolated post-child root-commit failure proves
Window quarantine. Debug focused Xvfb passes **16 cases,
2,225 assertions**. Both-profile full FreeBSD Xvfb
tests pass **122/122 suites, 1,380 cases, 133,760
assertions** each, plus Demo **2/2** and SDK/Theme/
C ABI **6/6**. The
[DD-08 Current Checkpoint](default-ui-density.md#current-checkpoint)
owns the final SHA-256 receipt, limits and exact resume.

**Next DD-08:** migrate the complete hidden-inclusive
twelve-page Stack and all seven Scroll Viewports under
one Window-owned, 1–7-pair guarded commit; first resolve
the ~466-node graph versus the 256-node resource budget
and prove complete failure/ownership bounds. Stable
collapsed-Expander semantics, uncertain title-release
fault evidence and native physical/pixel acceptance
remain distinct open gates. Unsupported content must
continue through whole-root Legacy without publishing
a partial subtree.

**2026-10-24 DD-08 bounded Menu/main/sidebar Scroll root -
FreeBSD Debug/Release automated-complete; whole Demo still
Legacy.** The existing Window-owned
Box/Menu/Scroll candidate graph now composes exact
Column(Menu_Bar, Row(Row(Scroll_Viewport, Scroll_Bar),
two-Button Stack)) and publishes through one original
Window LCBS and existing Multi_Guard pair. The new fixture
validates Legacy measure/geometry parity, off-LCBS corrective
Scroll measurement, retained warm cache, offset A/B/A,
hidden-page selection, Bar lease mismatch refusal and
post-child root-commit quarantine. Focused FreeBSD
Default_UI_Density passes **15 cases, 2,202 assertions**.
Matching-source Debug/Release Xvfb full tests each pass
**122/122 suites, 1,379 cases, 133,737 assertions**;
Demo **2/2**, Ada SDK/Theme/C ABI **6/6** pass.
The [DD-08 Current Checkpoint](default-ui-density.md#current-checkpoint)
owns SHA-256 receipts, final gate evidence and the bounded continuation.

**Next DD-08 work:** expand the same root owner to the real
navigation Expander Column and hidden-inclusive 12-page
content Stack, then admit all seven Viewport axes as one
Window Multi_Guard batch. The actual ~466-node graph
exceeds the current 256-node cap; size/retention and
failure limits require evidence before changing admission.
No independent subtree publication, hidden registry,
global mutex or application-level transaction is allowed.

**2026-10-24 DD-08 Window-owned bounded nested Scroll root -
FreeBSD Debug/Release automated-complete; whole Demo OPEN.** The exact sole-root Row containing
Scroll_Viewport(Column/Grid) and the vertically bound
Scroll_Bar now uses the original Window LCBS and its
existing Scroll Multi_Guard for a callback-free root commit.
Window retains Box and Scroll candidates separately,
validates Bar-to-Viewport Context identity, re-stages
the final constrained width, rejects unsafe shape/axis
changes and quarantines uncertain release or partial
publication; original direct routes remain unchanged.
A real attached Window regression covers Legacy geometry
parity, offset A/B/A, warm cache, wrong-axis Bar refusal
and isolated post-child root-commit quarantine.
Both-profile Xvfb full suites pass **122/122, 1,378 cases,
133,727 assertions** each; Demo **2/2** and Ada SDK/Theme/C ABI
**6/6** pass. The
[DD-08 Current Checkpoint](default-ui-density.md#current-checkpoint)
owns exact source/binary/log SHA-256 receipts, remaining
integration limits and the next resume point.

**Next DD-08 implementation:** compose this narrow
Window-root proof into the existing
Menu/main-area/sidebar-shell nested parent structure
under one owner-complete root commit. The axis guard
supports 1–7 Viewports but this Window case uses one;
the real seven-Viewport, twelve hidden-inclusive pages,
466-node Demo, Expander navigation, budget correction
and native physical acceptance remain separate gates.

**2026-10-24 DD-08 nested sidebar Scroll scalar handoff -
Debug/Release automated-complete; Window root publication OPEN.** One exact
Row(Scroll_Viewport, Scroll_Bar) Box.Prepared candidate now accepts
a borrowed immutable Scroll measure under a matching child-constraints
witness, then calculates the final Viewport rectangle with the
existing Box.Planning owner. A narrower final width requires a
new off-LCBS Scroll candidate; separate Box/Scroll publication
remains blocked. The new Default_UI_Density regression compares
these values with Legacy corrective measurement and checks
mismatched constraints, duplicate handoff, parent ABA and
no partial geometry write. Debug and Release full Xvfb
each passes **122/122 suites, 1,377 cases, 133,717 assertions**;
Demo builds **2/2** and Ada SDK/Theme/C ABI checks **6/6** pass.
The [DD-08 Current Checkpoint](default-ui-density.md#current-checkpoint)
owns the matching-source SHA-256 receipt and remaining scope.

**Next DD-08 implementation:** Window must retain the nested
Scroll and Box candidates under one root ownership graph, validate
the Scroll_Bar's exact context and all descendants/axes, remeasure
the final width when necessary, and use the existing seven-pair
Scroll guard under one root LCBS for one callback-free publication.
No nested standalone commit, global owner or API compatibility
adapter is authorized. The actual 466-node Demo, navigation
Expanders, 12 hidden-inclusive pages, and other-platform native
acceptance remain open.

**2026-10-24 DD-08 nested Scroll parent capture -
Debug/Release automated-complete; nested Window commit still OPEN.** The existing Scroll_Viewport.Prepared
candidate may now record the actual nested sidebar Row, exact
child position and parent's revision under Window LCBS. It retains
that Row until its independently retained Viewport and descendants
are completely settled. Parent/layout and Scroll-axis A/B/A both
reject stale work. Standalone candidate publication remains
explicitly forbidden for this nested mode; the direct Window
Viewport path is unchanged. A real sibling
Row(Scroll_Viewport(Column/Grid), Scroll_Bar) regression exercises
capture, ownership, no-publish, stale/recovery and reference
balance. FreeBSD Debug and Release full Xvfb each passes
**122/122 suites, 1,376 cases, 133,710 assertions** without failures;
Demo builds pass **2/2** and Ada SDK/Theme/C ABI tasks **6/6**.
See the [DD-08 Current Checkpoint](default-ui-density.md#current-checkpoint)
for source/binary/log provenance and exact remaining limits.

**Next DD-08 implementation:** give the existing Box.Prepared the
nested Viewport's immutable measure and final child rectangle
without owning its candidate or introducing a dependency cycle.
The Viewport must support its original constrained-width corrective
remeasure, then the Window must use the previously implemented
seven-Viewport Multi_Guard to validate/commit all sibling geometry,
two-axis states and root state under one LCBS. Add Legacy parity,
Scroll ABA and quarantine before enabling the bounded root.
Actual sidebar Expanders, twelve-page hidden-inclusive Stack,
466 descendant budget and native acceptance remain OPEN.

**2026-10-24 DD-08 seven-Viewport Scroll axis guard -
FreeBSD Debug/Release automated-complete; full Demo still Legacy.**
The original Scroll.Prepared package now bounds one task-affine,
no-allocation Multi_Guard to **seven Viewports /
14 exact Scroll Context mutexes**, locked in one globally consistent
address order after the Window LCBS. It rejects duplicate/invalid
axes before taking locks, observes every original axis revision,
preflights all candidate extents and revision saturation before any
axis write, and releases the captured states in reverse order. It
introduces no new state owner, mutex, task, registry, or SDK surface;
the preexisting two-axis Pair_Guard remains unchanged. The new
Scroll_Contract case covers seven reversed pairs, all-axis no-op,
partial-change refusal, A/B/A, budget, aliases, exception unwind
and a competing writer. FreeBSD Debug and Release Xvfb rake test each passes
**122/122 suites, 1,375 cases, 133,702 assertions** without
failures, errors or diagnostics. Demo builds pass **2/2**, Ada
SDK/Theme/C ABI checks **6/6**. Matching-source hashes, bounded
candidate scope, lifetime obligations and the remaining Window
integration are recorded in
[DD-08 Current Checkpoint](default-ui-density.md#current-checkpoint).

**2026-10-24 guard handoff:** nested parent/position capture and
retained ancestry are now proven in the latest checkpoint. Next
work is width-correct Box/View composition and a Window-only guarded
root commit; the full Demo, 466-node budget and native acceptance
remain open.

**2026-10-24 DD-08 bounded main-area Row/sidebar-shell/Stack -
Debug/Release automated-complete; whole Demo Legacy.** The directly
Window-owned Column with an exact first Menu_Bar now supports the second main-area Row with two nested
children: one two-leaf sidebar-shell Row and one exact two-Button
Stack. Its hidden Button participates in intrinsic measurement; the
Stack prepares typography once and recomposes immutable measurements
across nested scalar Box constraints. Only this exact shape admits a
third Box level; all children and final Window Geometry/measure/pending
state still publish under the *original* Window LCBS, with no new
lock, solver, global state or application transaction. Stale hidden
page or outer Menu revisions defer the entire root, while uncertain
Stack release quarantines its Box/Window ancestry without retry.
FreeBSD Debug and Release Xvfb each passes **122/122 suites, 1,374
cases, 133,687 assertions** without failures; Demo builds **2/2**
and Ada SDK/Theme/C ABI gates **6/6** pass. All six direct/nested/main
quarantine modes pass; eight matching-source hashes and both exact
native receipts are recorded under the detailed checkpoint.
See [DD-08 Current Checkpoint](default-ui-density.md#current-checkpoint).

**Next DD-08 implementation:** integrate the real sidebar Scroll_Viewport
and Scroll_Bar inside the new main-area shell with its coherent
Scroll pair witness. Then extend the twelve-page hidden-inclusive
content Stack and owner-complete support for all Demo Widgets
(Expander, Flow, Tab/DnD etc.); coordinate **seven Scroll_Viewports**
without deadlock and budget **466 descendants** against the current
**256-node** hidden-inclusive cap. No partial subtree publication,
active-page-only shortcut or weakening of DCTR/LCBS/EBRA.
Native pixels/physical input, other platforms, and general Legacy
subtree atomicity remain separate acceptance gates.

**2026-10-24 DD-08 Window-owned outer Column/first Menu_Bar bridge -
both-profile automated-complete; full Demo Legacy.** The
sole Window-owned visible Column may stage its first child as the exact
eight-node Menu_Bar plus at most one other supported Box child. Window
exclusively retains the Menu candidate; Box consumes only its scalar
measurement/allocation. Menu typography prepares off LCBS and the
entire root publishes through the one existing Window LCBS. Direct and
nested Legacy parity, warm cache, mid-Provider ABA, unsupported shape
fallback, and four retained/consumed resource quarantine subprocesses
pass. FreeBSD Debug and Release Xvfb rake test each passes
**122/122 suites, 1,374 cases and 133,673 assertions** with zero
failures/errors/diagnostics; Demo builds **2/2** and Ada SDK/Theme/
C ABI checks **6/6**. Exact matching-source provenance, supported
shape, native limitations and next engineering resume are in
[DD-08 Current Checkpoint](default-ui-density.md#current-checkpoint).

**2026-10-24 continuation:** the bounded main-area Row and exact
two-Button Stack scaffold is complete (current checkpoint above);
the real sidebar Scroll/Bar, twelve-page content Stack, all seven
Scroll axis pairs, 466-node resource budget, and unsupported owner
types remain OPEN. The full Demo remains whole-root Legacy.

**2026-10-23 DD-08 actual Demo census complete; whole-root Prepared
admission remains OPEN.** An isolated, real FreeBSD/Xvfb Demo build
and LCBS-held Widget traversal measured **466 descendants of Window
(467 with Window)** across **30 exact tags**, with **12 content Stack
pages / 365 page Widgets**, main layout maximum depth **9** and
**7 Scroll_Viewports**. Switching selected pages preserves the
entire hidden-inclusive node set. This exceeds the current
256-node bound by 210 and requires owner-complete support for
Menu_Bar, Expanders and other non-admitted Demo components plus
coherent multi-Viewport axis guards; blindly increasing a bound or
staging only the active page is not correct. Exact census evidence
and next implementation:
[DD-08 Current Checkpoint](default-ui-density.md#current-checkpoint).

**Post-census work:** the direct and bounded first-child nested
Menu_Bar stages are both implemented. Continue the main-area/sidebar/
Stack ownership and multi-Scroll witness above; the unsupported
full Demo root still falls back to Legacy.

**2026-10-23 DD-08 Window-owned Scroll_Viewport -> exact Layouts
eleven-sibling Column automated-complete; whole Demo root still Legacy.**
Existing Scroll.Prepared owns Viewport/paired Scroll guards, a new
Scroll-owned Box.Prepared exclusively stages the nested Column and all
non-Form descendants, and a separate Form.Prepared owns Form/cell
resources. The original Box/Form/Scroll solvers and one Window LCBS
publication preserve Legacy Geometry/measure, viewport offset, split
dividers and cache reuse. Both Scroll-axis ABA and descendant failures
reject whole-root publication, while retained/consumed ambiguous Form
cleanup quarantines the entire ancestor chain. FreeBSD Debug and
Release both pass **122/122 suites, 1,371 cases, 133,653/133,653
assertions**, existing XCB matrix **32/32**, SDK/Theme/C ABI **6/6**
and Demo builds **2/2**. Detailed current work record and evidence:
[DD-08 Current Checkpoint](default-ui-density.md#current-checkpoint).

**Post-Scroll work:** the runtime node/tag census and next
whole-Demo owner/Scroll-gating work are recorded immediately above.
The standalone Window-owned Layouts Scroll fixture is not full-Demo
admission. Native pixel/input acceptance, other platforms and
generic Legacy subtree rollback remain OPEN.

**2026-10-23 DD-08 actual Layouts first eight siblings -
automated-complete; full Demo root OPEN.** An immediately Window-owned
Column Box.Prepared now owns a bounded two-Button Stack alongside the prior
title/Frame/Row/Column/Form/Grid and the Stack-controls Row. Both Stack
Buttons (including hidden) contribute measured preferred/minimum envelope;
only the selected visible Button is arranged. Stack.Prepared solely owns
its Button/Label resources; one Window LCBS commit covers all children.
Selected/hidden revision ABA, unsupported hidden third child, warm cache,
Legacy geometry/measurement, and retained/consumed ambiguous release are
covered without a Box dependency cycle, second solver or transaction.
FreeBSD Debug/Release each pass **122/122 suites, 1,369 cases,
133,595/133,595 assertions**, native prior-path XCB **32/32**,
SDK/Theme/C ABI **6/6** and Demo builds **2/2**. Evidence and exact next
resume: [DD-08 Current Checkpoint](default-ui-density.md#current-checkpoint).

**Exact next DD-08 work:** admit Layouts' ninth title Label and tenth/
eleventh horizontal/vertical Split_Panes under the same bounded Box and
Window authority, preserving split ratios, min constraints, revision ABA,
Legacy parity and failure quarantine. Afterwards bridge the page Scroll
and the real outer Window/sidebar Scroll/twelve-page Stack, measuring all
hidden pages. Physical pixel/input acceptance and other platforms remain
OPEN; the eight-sibling synthetic fixture is not full Demo adoption.

**2026-10-23 DD-08 real Layouts six-sibling Form bridge -
automated-complete; actual Demo still whole-root Legacy.** A directly
Window-owned Box now stages the exact contiguous Demo Layouts title,
Frame(Column/Label), Row, Column, two-row Form(Label/Text_Field/Combo_Box)
and Grid. Window owns the independent Form candidate; Box owns only its
scalar measure/allocation slot. Form's natural and final allocation-width
passes remain off LCBS. The previous root 256-node/ABA/retirement and
ambiguous release quarantine survive, including two new retained/consumed
Window Form/parent-Box fault probes. FreeBSD Debug/Release each pass
**122 suites, 1,369 cases, 133,585 assertions**; native prior-path XCB
**32/32**, SDK/Theme/C ABI **6/6**, Demo builds **2/2**. Matching-source
receipts: [DD-08 Current Checkpoint](default-ui-density.md#current-checkpoint).
No Form/Box package cycle or application transaction was added.

**Exact engineering resume:** the next Layouts sibling is the already
supported Stack-controls Row, followed by a **Stack that measures hidden
children for its full stable envelope**. Prove a bounded cycle-free
Stack staging owner across all its page measurements and selected-child
publication, before adding title and Split_Panes, then the real outer
Window/Menu_Bar/sidebar Scroll/content Stack. The actual Demo's full root,
physical pixels/input, other platforms and generic Legacy subtree atomicity
remain OPEN; no partial-root Prepared claim.

**2026-10-23 DD-08 exact Frame -> Column/Label bridge -
automated-complete; real Demo Prepared root OPEN.** Direct Window-owned
Box.Prepared now owns a visible Frame -> Row/Column -> supported leaves,
using the original Frame scalar border/constraints and a separately
owned nested Box candidate, alongside the prior Box-owned Grid.
The real Layouts Frame/padded Column/Label fixture matches Legacy
Geometry at 20 tracked nodes, including same-valued inner-Column
spacing ABA, Grid ABA, 256-node hidden-inclusive rejection, hidden
third Box/Form fallback, provider failure/recovery and isolated
retained/consumed nested Frame/Box quarantine. FreeBSD Debug/Release
each pass **122 suites, 1,369 cases, 133,581 assertions**; matched
source XCB **32/32**, SDK/Theme/C ABI **6/6**, Demo build **2/2**,
with no physical input acceptance implied. Receipts and gates:
[DD-08 Current Checkpoint](default-ui-density.md#current-checkpoint).
No Frame/Box cycle, second solver or app-facing transaction was added.

**Exact engineering resume:** admit the actual Layouts **Form sibling**
between nested Frame/Row/Column and Grid using cycle-free Form/Box
owner staging and scalar constraint handoff. Form.Prepared already
owns Box stages, so blindly adding the reverse package dependency
is prohibited. Prove one sole Window/Column contiguous real prefix
under the original whole-root failure/freshness/256-node contract,
before attempting the original Window Menu_Bar, sidebar Scroll,
all-pages-measuring Stack, additional pages and Split_Panes. Generic
Legacy subtree atomicity, native physical pixels/input, and non-XCB
acceptance remain OPEN.

**2026-10-23 DD-08 direct Box-owned Grid composite -
automated-complete; actual Demo still whole-root Legacy.** Direct
Window Row/Column Box.Prepared now owns one exact 2x3 Button Grid
candidate at any direct bounded sibling position, sharing Window's
original LCBS/root commit and hidden-inclusive 256-node admission.
A five-sibling Demo-kind fixture verifies matching Legacy geometry,
warm reuse, Grid row-weight ABA, deep retirement, hidden Form fallback,
258-node preflight, a later Provider creation failure and recovery.
Two new process-isolated retained/consumed Grid release faults keep
uncertain ownership quarantined. FreeBSD Debug/Release each pass
**122/122 suites, 1,369 cases, 133,575 assertions**, XCB **32/32**,
SDK/Theme/C ABI **6/6**, Demo builds **2/2**; the XCB modes do
not prove native physical Box/Grid acceptance. Full details:
[DD-08 Current Checkpoint](default-ui-density.md#current-checkpoint).

**Exact current engineering resume:** admit the *actual contiguous*
Layouts title -> Frame(Column/Label) -> Row -> Column ->
Form(Text_Field/Combo_Box) -> Grid prefix only after the Frame/Box
and Form/Box ownership/dependency cycle is eliminated with existing
bounded owners and all failure/freshness gates. The Demo outer
Menu_Bar, sidebar Scroll and hidden-page-measuring Stack remain OPEN.
No partial root publication or speculative Guiyom.Protocol layout API.

**2026-10-23 DD-08 actual Demo host audit and titled Scroll cleanup
isolation - automated-complete; whole Demo Prepared root OPEN.**
Source-inspected Window -> Column(Menu_Bar, Row(sidebar Scroll,
content Stack)) proves the real Demo's twelve-page Stack measures
hidden pages; the Layouts Scroll page has eleven mixed siblings.
Existing exact Window/Box/Scroll admission therefore correctly
keeps the real Demo on whole-root Legacy rather than silently
committing a partial prefix. The independent title Label resource
in the exact titled Scroll candidate now has retained/consumed,
candidate/Window-isolated destroy-failure proofs (four new modes),
with the existing Grid proofs retained. Matching-source FreeBSD
Debug/Release each pass **122 suites, 1,368 cases, 133,560
assertions**, native XCB **32/32**, SDK/Theme/C ABI **6/6**,
Demo builds **2/2**, and real Demo native X11 startup **2/2**;
startup is not Prepared/pixel/input acceptance. Evidence and
failure limits:
[DD-08 Current Checkpoint](default-ui-density.md#current-checkpoint).

**Exact current engineering resume:** isolate the smallest real
Layouts Column-owned heterogeneous fragment containing its
existing 2x3 Button Grid plus earlier Frame/Row/Form siblings.
Prove independent candidate ownership, hidden-inclusive whole
root admission, constraint planning, ABA/retirement and resource
quarantine on a bounded Window/Column fixture *before* attempting
the actual Demo's Menu_Bar/sidebar Scroll/all-pages-measuring
Stack bridge. Generic Legacy rollback and non-XCB physical
acceptance remain OPEN; do not introduce a speculative Protocol
transaction or partial-root success.

**2026-10-23 DD-08 one-level nested Box.Prepared ownership -
automated-complete; real mixed Demo host OPEN.** An existing Box.Prepared
candidate exclusively owns one immediate nested Row/Column Box.Prepared
child, including Form-owned Boxes, without introducing a Box/Form cycle
or new GUI transaction API. Window admission preserves a hidden-inclusive
256-node limit and refuses a third Box level or nested Form. Verified
mixed Form/Box/Frame/Button presentation, warm reuse, mutations and
ABA, mid-Provider descendant retirement, retained/consumed ambiguous
resource release, post-child Window quarantine and whole-root Legacy
fallback. Final-source FreeBSD Debug/Release each pass **122 suites,
1,368 cases, 133,556 assertions**, native XCB **32/32**, SDK/Theme/C
ABI **6/6**, Demo builds **2/2**. Exact evidence and remaining work:
[DD-08 Current Checkpoint](default-ui-density.md#current-checkpoint).

**Exact current engineering resume:** find the smallest existing
Prepared ownership boundary of the real Demo Window -> Column -> Row ->
Stack host and one contiguous mixed Layouts prefix. Expand only with
complete lifetime, ABA, failure and root publication proofs; do not
claim generic Legacy rollback, full Demo admission or a speculative
Protocol transaction API. Native physical pixels/input and non-XCB
gates remain OPEN.

**2026-10-22 DD-08 ordered Window-owned Prepared container staging —
automated-complete; nested heterogeneous candidate composition OPEN.**
One borrowed, ordered root-child plan now dispatches Box, Form, Grid
and Scroll prepared staging and freshness, with unified unpaired
Box/Form/Grid publication and Box/Form post-publication completion.
Scroll retains its two-axis guarded publication, all candidate holds
and resources remain with their original owners, and borrowed aliases
clear before any settlement. A Window hosting a Form-owned Row/Frame
and independent Column proves child-order independence, warm reuse,
mutations, exact Legacy parity, unsupported nested Form fallback and
recovery. Final-source Debug/Release each pass **122 suites,
1,367 cases, 133,537 assertions**; native XCB **32/32**,
SDK/Theme/C ABI **6/6**, Demo builds **2/2**, and isolated root
publication quarantine probes **4/4**. See
[DD-08 Current Checkpoint](default-ui-density.md#current-checkpoint).

**Exact current engineering resume:** extend borrowed ordered
preparation to exactly one nested Box/Form owner only after proving
revisions, lifetime and ambiguous release closure without duplicating
candidate ownership or adding a Box/Form dependency cycle. Preserve
one Window root commit, original Scroll pair guard, bounded work and
whole-root Legacy fallback. The actual mixed Demo host and generic
Legacy-arrange rollback remain OPEN. A speculative Guiyom.Protocol
layout transaction API is not justified.

**2026-10-22 DD-08 shared bounded descendant admission —
automated-complete; prepared candidate composition ACTIVE/OPEN.**
Window-owned full-root validation now reuses bounded Frame, Row/Column,
Form and Grid child traversal across direct and nested Scroll shapes,
under one 256-node, hidden-inclusive LCBS/factory/lifetime budget.
The shape-specific eligibility loops were consolidated without a
second candidate owner or new Guiyom.Protocol layer; Form/Box and
Scroll/Column Grid still use their existing exclusive candidate stages.
Unsupported nested Form in a Form-owned Box or a third Scroll child
is refused before Provider staging and without partial Geometry.
Debug/Release each pass **122 suites, 1,366 cases, 133,529 assertions**;
native XCB scale **32/32**, SDK/Theme/C ABI **6/6**, Demo builds
**2/2**. See [DD-08 Current Checkpoint](default-ui-density.md#current-checkpoint)
for SHA-256 evidence and scope.

**Exact current engineering resume:** replace a real repeated
Window child capture/prepare/commit decision by a bounded composable
candidate stage using existing Widget/Window/Prepared owners.
Validate both mixed Form-owned Box/Frame and nested Scroll/Grid with
stale/retirement/ABA, resource failure and no-partial-publish gates.
Do not fabricate a generic tree transaction from the now-shared
*admission traversal*: general Legacy arrange still permits partial
descendant Geometry changes and the actual Demo host remains outside
eligible Prepared composition. Avoid Form.Prepared/Box.Prepared cycles,
new global ownership and speculative Guiyom.Protocol extraction.

**2026-10-22 DD-08 common Window-owned Prepared publication gate —
automated-complete; generic subtree composition ACTIVE/OPEN.**
App developers keep using normal Widget APIs, without transaction
begins/commits. Window_Impl now uses a shared captured-root freshness
guard and final root commit for direct and nested Scroll prepared
shapes, and quarantines any unexpected fault once child publication
has begun. Isolated direct/Scroll post-child/pre-root injected failure
probes pass **4/4** with unchanged root, retained uncertain child and
no retry. Final-source FreeBSD Debug/Release each pass
**122 suites, 1,366 cases, 133,525 assertions**; SDK/Theme/C ABI
verifiers **6/6**, Demo builds **2/2**, native XCB **32/32**.
Evidence and exclusions are in
[DD-08 Current Checkpoint](default-ui-density.md#current-checkpoint).
No new Guiyom.Protocol package was needed: state, LCBS and publication
authority remain with Window/Widget, while DCTR and EBRA are unchanged.
Legacy arrange is still not an arbitrary-tree transaction.

**Exact current engineering resume:** compose a bounded child plan
from existing Prepared owners, then replace a real shape-specific
Window eligibility/capture path with that reusable plan. Prove one
mixed Box/Form case and one Scroll case including lifetime, ABA,
resource ambiguity and complete-root rejection, while preserving
whole-root legacy fallback and XCB controls. Consider a shared
Guiyom.Protocol transition operation only after multiple owners
actually require common reusable logic. No application transaction
API, global state or second layout execution engine.

**2026-10-22 DD-08 titled Scroll candidate — automated acceptance complete; actual Demo host OPEN.**
The sole-Window-child Scroll -> Column now admits one visible title
Label before its exact 2x3 Button Grid, with independent Label/Grid
prepared ownership and shared Box scalar layout. The actual Demo
Layouts page has 11 mixed Column children *and* is hosted below
Window -> main Column -> main Row -> content Stack; it still selects
whole-root legacy. Final-source Debug and Release each pass
**122 suites, 1,365 cases, 133,523 assertions**; SDK/Theme/C ABI
verifiers **6/6**, Demo builds **2/2**, XCB scale checks **32/32**
(8 titled, 8 untitled, 16 mixed legacy/Form).
See [DD-08 Current Checkpoint](default-ui-density.md#current-checkpoint)
for receipts and remaining exclusions.

**Exact current engineering resume:** prove the actual
Window -> main Column -> Row -> content Stack admission boundary,
isolate ambiguous title resource cleanup and then extend only the
smallest contiguous Layouts title/Frame/Row prefix with full-tree
lifetime/ABA/failure tests. No full Demo admission claim.

**2026-10-22 DD-08 exact Scroll whole-root failure gates —
automated-complete; mixed Demo sibling admission OPEN.**
Real Window prepared publication rejects mid-Provider vertical offset
ABA, horizontal line-step ABA, Grid-owned child retirement and fourth
nested resource-creation failure without committing stale geometry.
A fresh candidate can recover after nonambiguous failure, whereas a
retiring descendant closes admission. Paired Scroll revision-capacity
preflight refuses partial geometry; four isolated retained/consumed
nested release failures prove candidate and post-publication Window
quarantine without retry. The existing Scroll tester now supports an
exact sole self-observer revision ceiling under checked quiescence.
Debug/Release each pass **122 suites, 1,364 cases, 133,497 assertions**,
all six SDK/Theme/C ABI verifiers and **24/24** native XCB scale
receipts (8 exact root; 16 existing Form/mixed-Demo fallback).
See [DD-08 Current Checkpoint](default-ui-density.md#current-checkpoint).

**Exact current engineering resume:** audit actual Demo Layouts Column
siblings and admit the minimum bounded sibling combination in fully
proven increments. Preserve whole-root legacy fallback and atomic
lifetime, revision, resource and paired-Scroll invariants. Reference
and scaled native XCB tests, fault isolation and diagnostics must
precede expanded admission; no generic Scroll or full Demo claim.

**2026-10-22 DD-08 exact Scroll prepared XCB acceptance and
standalone Session control wake — automated-complete; bounded
failure injection OPEN.** A dedicated native Window test now proves
the exact sole-root Scroll/Column/2x3 Grid prepared path at
display scale 1/2 and text DPI 96/144 in both profiles: automatic
Window publication, offsets/ABA, real resize, paint completion,
Clip commands and legacy geometry parity. Standalone
Window.request_client_size previously stalled because command
ingress did not wake the Session publication opportunity; the
existing control-command append now signals that Queue without
creating an event or authority. Final-source FreeBSD Debug/Release
each pass **122 suites, 1,362 cases, 133,479 assertions**; six
SDK/Theme/C ABI verifiers pass, and native XCB passes **24/24**
(8 exact Scroll plus 16 existing Form/mixed-Demo fallback).
See [DD-08 Current Checkpoint](default-ui-density.md#current-checkpoint)
for verified receipts, failure diagnosis and remaining limitations.

**Previous fault-isolation resume:** isolate mid-Provider Scroll
axis ABA and descendant retirement; consumed versus retained
nested resource failure; pre-publication geometry revision capacity;
post-publication Window quarantine and no unsafe retry. Test native
scales and legacy mixed-Demo fallback again after structural
changes. Do not claim complete Demo, generic Scroll or human/other
platform acceptance.

**2026-10-22 DD-08 bounded sole-root Scroll prepared publication —
Reference/Xvfb automated-complete; exact-root native/fault gates OPEN.**
The exact Window -> Constrained/Scrollable Scroll_Viewport -> one
Column -> visible 2x3 Button Grid publishes off-LCBS staged nested
layout atomically under root LCBS plus paired Scroll guard. The
existing nested Grid candidate exclusively owns all Grid/Button/Label
retains; Box/Grid arithmetic supplies legacy-equivalent allocation,
and the paired revision check blocks offset ABA. Reference/Xvfb
Debug/Release each pass **122 suites, 1,362 cases, 133,479
assertions**, six SDK/Theme/C ABI checks pass, and **16/16**
native XCB mixed-Demo legacy-fallback/Form controls pass. These
native receipts do **not** establish exact-root native acceptance.
See the [DD-08 Current Checkpoint](default-ui-density.md#current-checkpoint).

**Previous pre-native resume:** implement opt-in native XCB
scaled paint/clip/offset/resize acceptance for the newly admitted
exact Scroll prepared root and isolated pre-/post-publication failure
cases (Provider mutation, retirement, ambiguous resource release and
Window quarantine). Preserve mixed real Demo and generic Scroll/Grid
whole-root legacy fallback until independently proven.

**2026-10-22 DD-08 Scroll paired revision/guard — automated-complete;
Window Scroll prepared publication OPEN.** Scroll.Context now has a
checked non-wrapping owner-local revision across all value mutations;
one implementation-only task-affine two-axis guard offers coherent
revisioned observations and callback-free all-or-nothing geometry
preflight/commit. The previous exact 15-node Scroll/Column/Grid capture
rejects ABA and retains off-LCBS settlement. FreeBSD Debug/Release
each pass **122 suites, 1,361 cases, 133,445 assertions**, six
Ada SDK/Theme/C ABI gates pass and **16/16** native XCB Grid/Scroll
legacy-fallback and Form controls pass. See the
[DD-08 Current Checkpoint](default-ui-density.md#current-checkpoint)
for exact evidence and exclusions.

**Previous paired-guard resume:** extend the existing Grid candidate
to one bounded nested Scroll_Viewport -> Column -> Grid topology with
the complete frozen child/offset/clip/geometry contract. Hold the
Window LCBS and paired Scroll guard continuously over the final
callback-free root and Scroll publication, with all Provider work and
resource cleanup strictly outside both. Prove ABA, resize, child
retirement, Clip and failure paths and native scaled acceptance before
admitting the root. Preserve legacy fallback and exclude the mixed
actual Demo and general Scroll/Grid until separately proven.

**2026-10-22 DD-08 Scroll_Viewport/Column/Grid capture-only gate —
automated-complete; Window prepared Scroll publication OPEN.** The exact
15-node Scroll -> Column -> 2x3 Grid subtree now has immutable retention,
Scroll axis value snapshots, scalar content rectangle/clip projection,
stale-offset/Label/Grid checks, deep Label retirement and off-LCBS
settlement. Legacy Scroll_Viewport arrangement uses the same scalar
projection. The actual mixed Demo Layouts Column remains ineligible.
Independent Scroll.Context axis mutexes have no atomic commit/revision
tie to root LCBS, so capture freshness does not permit publication.
Debug/Release each pass **122 suites, 1,360 cases and 133,423 assertions**,
SDK/Theme/C ABI gates pass, and native Grid/Scroll legacy fallback plus Form
controls pass **16/16**. Evidence and SHA are recorded in the
[DD-08 Current Checkpoint](default-ui-density.md#current-checkpoint).

**Previous capture-only resume:** first close offset/geometry revision,
ABA and root-commit atomicity at the existing Scroll.Context owner without
callbacks under its mutex; prove stale/retirement/failure/clip gates.
Only then broaden immutable Column siblings and whole-root publication
to the bounded actual Demo-derived route. Do not enable general Scroll/Grid
or infer complete Demo migration.

**2026-10-22 DD-08 direct 2x3 Grid retirement/quarantine gate —
automated-complete; Scroll viewport prepared publication OPEN.**
A nested Button retired inside off-LCBS text compute now has an exact
whole-root defer, unchanged geometry and balanced Grid/child retains.
Isolated predestructive and consumed nested release failures retain the
Grid candidate with no repeat settlement/disposal. FreeBSD Debug/Release
each pass **122 suites, 1,359 cases, 133,402 assertions** and both
profiles' Ada SDK/Theme/C ABI gates; **16/16** native XCB Grid/Scroll
legacy-fallback and Form controls pass. See the
[DD-08 Current Checkpoint](default-ui-density.md#current-checkpoint)
for evidence SHA, fault modes and limits.

**Previous Grid retirement resume:** audit the Demo
Scroll_Viewport -> Column -> Grid lifetime, offset and clipping
contract, then develop only its bounded immutable prepared-root
snapshot/publication path. Include owned-Label retirement in the
extended failure matrix. Keep all general/nested Grid and Scroll
prepared admission disabled until verified.

**2026-10-22 DD-08 exact Window-owned 2x3 Button Grid —
whole-root prepared publication automated-complete; Scroll/general Grid
OPEN.** Only the sole exact Grid with six Buttons and six owned Labels
is admitted under the original Window LCBS. Immutable off-LCBS
measurement/allocation, full-tree/nested readiness validation,
callback-free atomic publication, cache validation and once-only
settlement use the existing Window owner. FreeBSD Debug/Release
each pass **122 suites, 1,358 cases and 133,398 assertions**;
reentrant Grid mutation and fourth-provider-layout failure preserve
committed geometry and resource ownership. Both-profile SDK/Theme/
C ABI gates and **16/16** XCB scaled Demo Grid/Scroll legacy fallback
and Form controls pass. Detailed evidence and exclusions remain in
[DD-08 Current Checkpoint](default-ui-density.md#current-checkpoint).

**Previous direct-Grid resume:** prove direct Grid
mid-preparation child retirement/uncertain cleanup quarantine, then
scope bounded Scroll_Viewport -> Column -> Grid snapshots and offset/
clip publication for the Demo. Do not broaden mixed/nested Grid
admission or claim Scroll/full-Demo prepared support from this result.

**2026-10-22 DD-08 direct six-Button Grid scalar planning and
allocation — automated-complete; Window atomic publication OPEN.**
The exact captured 2x3 Grid now shares legacy intrinsic measurement
arithmetic and prepares its six Button/Label publication constraints
and cell rectangles off LCBS, without publishing any Geometry.
FreeBSD Debug/Release each pass **122 suites, 1,356 cases and
133,377 assertions**; native XCB Grid/Scroll fallback and Form
controls pass **16/16** across both profiles and scale matrices.
SDK, Theme and C ABI checks pass. The
[DD-08 Current Checkpoint](default-ui-density.md#current-checkpoint)
owns exact evidence, limits and remaining failure gates.

**Previous scalar-allocation resume:** admit this one direct Grid
through the Window's bounded whole-root eligibility and freshness
checks, then prove all-or-nothing publication and off-LCBS nested
resource settlement with deterministic failure/race tests. Preserve
Grid/Scroll legacy fallback until verified; do not claim nested
Grid/Scroll or whole-Demo preparation.

**2026-10-22 DD-08 six-Button Grid off-LCBS measurement —
automated-complete; prepared publication still OPEN.** The captured
direct Grid now measures six nested Button/Label candidates once via
their existing prepared stages and returns scalar measurements.
FreeBSD Debug/Release Xvfb each pass 122 suites, 1,356 cases and
133,360 assertions. Both profiles pass Ada SDK, Theme and C ABI
verifiers. The DD-08 detailed Current Checkpoint owns limitations.

**Previous measurement-stage resume:** aggregate Grid intrinsic
measurements through shared planning, then implement once-only
publication constraints and six-cell allocation before admitting
the exact direct Grid to whole-root Window atomic publication.
Keep Grid/Scroll legacy fallback. Scroll/nested/full-Demo prepared
support remains open.

**2026-10-21 DD-08 direct 2x3 Button Grid immutable capture —
automated-complete; prepared Grid still OPEN.** The internal
Grid.Prepared candidate holds six Button/Label lifetimes and a Grid
retain, freezes the exact six-cell topology and scalar planning
inputs under LCBS, and detects Grid/root/child/Theme/scale staleness.
The existing Grid/Scroll whole-root fallback remains unchanged.
FreeBSD Debug/Release each pass **122 suites, 1,356 cases and
133,353 assertions**, **16/16** native XCB scaled Grid/Scroll
fallback and Form controls, negative false-success rejection,
SDK/Theme and C ABI verifiers. Exact source hash receipts and
remaining limitations belong to
[DD-08 Current Checkpoint](default-ui-density.md#current-checkpoint).

**Previous direct-capture resume:** implement once-only off-LCBS
six-Button stage measurement/allocation using the shared Grid solver,
then validate whole-root Grid freshness and publish atomically in
the Window pass. Preserve the existing explicit Grid/Scroll legacy
fallback until all failure, stale and nested release obligations
are proven. Do not infer support for Scroll, nested/Grid-general
preparation or whole-Demo migration.

**2026-10-21 preceding DD-08 Grid scalar solver — foundation verified;
prepared Grid still pending.** The existing Grid now uses one
value-only internal solver for track prefixes, spans, deterministic
weighted distribution and cell rectangles. A bounded LCBS capture
copies scalar track weights before off-lock use; no live Widget access
occurs in the solver. FreeBSD Debug/Release each pass **122 suites,
1,355 cases, 133,305 assertions**; **16/16** independent native
XCB Grid/Scroll fallback and Form controls plus false-success
rejection pass. Ada SDK/Theme and C ABI gates pass in both
profiles. See [DD-08 Current Checkpoint](default-ui-density.md#current-checkpoint)
for exact hashes and exclusions.

**Previous scalar-solver resume:** capture direct Window-owned
2x3 Button Grid cell metadata and per-node ownership/revision
witnesses under LCBS; stage Button/Label measurements with the
shared Grid solver outside LCBS, validate all witnesses at root
publication, and settle holds/resources exactly once. Continue
to reject Grid/Scroll whole roots until that candidate and
deterministic failure/race tests are complete. Scroll clipping and
offsets, nested layouts, full Demo and human acceptance remain open.

**2026-10-21 preceding DD-08 Grid input-revision foundation —
automated-complete, prepared Grid/Scroll still pending.** In the
real Demo-derived 2x3 Grid, Grid-local row/column weight, spacing,
padding and metadata-only cell re-placement mutations lacked an
independent LCBS revision fence. Existing Grid setters now advance
the inherited Widget revision under LCBS before a real edit, and
leave equal, default and rejected inputs unchanged. Structural
attachment/detachment retains the Widget revision authority;
terminal saturation cannot wrap. FreeBSD Debug/Release both pass
**122 suites, 1,354 cases and 133,299 assertions**; the
independently owned native XCB **16/16** Grid/Scroll fallback and
Form-only scale controls pass; SDK/Theme checks and the negative
false-success oracle also pass. Exact hashes and exclusions belong
to [DD-08 Current Checkpoint](default-ui-density.md#current-checkpoint).

**Previous Grid-revision resume:** admit one *direct*
Window-owned 2x3 Button Grid, without Scroll, only after immutable
Grid track/cell capture and stale-witness validation are integrated
with the existing bounded Window candidate, off-LCBS preparation
and failed-release quarantine. Reuse legacy Grid arithmetic.
Row/Column nesting, Scroll offset/clip, broader Demo and native
Wayland/Cocoa or physical visual acceptance remain separate.

**2026-10-21 preceding DD-08 Demo Grid/Scroll whole-root fallback —
automated acceptance complete.** The actual Demo Layouts page includes a
`Scroll_Viewport -> Column -> Grid` of six Buttons. A bounded
native XCB scenario first establishes existing Form preparation,
then adds this unsupported composition with real vertical overflow.
All eight Debug/Release × display/text-scale Grid/Scroll runs
prove whole-root legacy selection, current cell layout after
800/420/900 resizing, changed Grid weights and Scroll offset; eight
Form-only controls also pass. Two canonical `rake test` profiles
pass **122 suites, 1,354 cases and 133,294 assertions** each.
The [DD-08 Current Checkpoint](default-ui-density.md#current-checkpoint)
owns source/binary evidence hashes and the exact boundary.

**Previous Grid/Scroll fallback resume:** Grid and Scroll prepared
migration is **not** complete. First define and validate a bounded
actual consumer's Grid cell/track and Scroll state/clip candidate
ownership, stale rejection and off-LCBS resource settlement, or
select an independently controlled Wayland/Cocoa native-scale gate.
No recursive preparation, whole-Demo conversion or physical visual
acceptance is inferred from this fallback result.

**2026-10-21 preceding DD-08 XCB live native scale transition gate —
automated-complete.** The maintained independent Xvfb/XSETTINGS
owner now publishes genuine runtime display/text scale changes while
the same Form Window remains live. FreeBSD Debug/Release pass
**12/12** bidirectional text-only, display-only and combined native
transitions, plus **8/8** previous initial-scale regression runs.
Current prepared Label publication, physical backing extent and
seven-node geometry/measurement parity are checked without new
production authority or topology. Two complete `rake test` profiles
pass 122 suites, 1,354 cases and 133,294 assertions each; a
zero-exit non-test cannot be accepted as native success. Exact
hashes, evidence and exclusions are recorded in
[DD-08 Current Checkpoint](default-ui-density.md#current-checkpoint).

**Previous XCB scale resume:** retain the XCB live/initial
scale receipts, then choose one independently observable native
Wayland/Cocoa multiscale gate or one evidence-backed unsupported
Grid/Scroll/row-adapter consumer with bounded admission and failure
ownership. Do not alter the signed-in desktop's scale without
separate authorization. Physical appearance and real hardware input
remain operator-owned. No unqualified DD-08-wide completion,
generic recursive preparation or whole-demo migration is selected.

**2026-10-21 preceding DD-08 native XCB initial multi-scale gate —
automated-complete.** The maintainer resumed DD-08 following the
Windows C-host close repair. The bounded next gate extends existing
automatic shared-Form prepared-publication acceptance to independent
Xvfb/XSETTINGS native display scales 1/2 and text scales 1/1.5.
FreeBSD XCB Debug/Release pass all eight combined process runs with
actual Window and physical-backing observations and prepared/legacy
measurement/geometry parity. Both full native `rake test` profiles
pass 122 suites, 1,354 cases, 133,294 assertions; source/target
evidence and remaining gates are owned by
[DD-08 Current Checkpoint](default-ui-density.md#current-checkpoint).
The narrowly scoped native tester adds no production prepared
topology or backend contract.

**Prior initial-scale resume:** preserve the DD-08 native scale
receipts, then select one evidence-backed bounded next gate: native
Wayland/Cocoa multiscale if platform scale control can be observed
independently, or a concrete unsupported layout composition with a
defined consumer, ownership and failure model. No open-ended Grid,
Scroll or row-adapter migration is selected automatically. Existing
AD-12 and Windows C-host automated gates remain completed; physical
input and visual/accessibility sign-off remain operator-owned.

**2026-10-21 preceding gate: automated AD-12 and the four accumulated
workstreams are stabilized; physical native input/presentation remains
operator-owned.** Focus indication, prepared measurement, Mac/Windows
native build/SDK and one-shot natural About height now have platform-qualified
FreeBSD, Linux XCB, native Cocoa and Windows 11 automated evidence. Both full
Cocoa profiles and focused resource/lifetime probes pass on the current
hash-sealed Guiyom snapshot. The former Cocoa UTF-16 range/geometry assertion
failure was resolved by a bounded test-only check for asynchronous layout
publication. Windows remains attributed to its separate older source
snapshot. The optional Windows transport Release is local commit f1a4f7b;
no remote push occurred.

**AD-12 physical acceptance remainder:** preserve the source manifests and
receipts owned by About, Text Input and C API. An operator must test actual
Help-to-About focus return, real font/scale/wrapping and first-window visual presentation,
License/Back/Close transitions, Windows interactive demo and real Windows
C-host click/close before claiming physical acceptance. Capture any real
failure before selecting another production correction under
DCTR/LCBS/EBRA; otherwise select the next independent roadmap priority.
No height cap or whole-body scroll follows from automated AD-12 success.

**2026-10-21 Windows C-host shutdown gate — RESOLVED (automated).**
The failure was an unsynchronized C-host test fixture callback state,
not an established Windows backend defect. The C11 atomics-only
correction passes 10 native interactive-session-1 Windows Debug/Release
GUI runs: three bounded `WM_CLOSE` requests, one verified native
title-bar close and one Button input per profile. All observe their
appropriate public event counts, ordered teardown, exit code 0 and
process reaping. Debug/Release FreeBSD C-host builds, UCRT64 cross-links
and macOS C11 compile check pass. The
[C API Current Checkpoint](c-api.md#current-checkpoint) owns exact source
hashes, failure-to-fix evidence ZIP and the remaining hardware/visual
acceptance. Human hardware input was **not** part of these machine-run
native GUI checks.

**2026-10-18 resume reconciliation: Scroll/Session GC settlement validated;
explicit preparation/revalidation/publication selected.**
[Scroll Area](scroll-area.md#current-checkpoint) owns the later 2026-10-17
FreeBSD, Linux Wayland/XWayland and macOS Debug/Release validation, including
the isolated native source manifests and Form-WIP-superset qualification.
The earlier DD-08 source-upload blocker is historical, not the current status
of those recorded native runs; main-checkout alignment is not established by
isolated validation. The Form implementation and bounded prepared-layout integration are committed
as `4512fd25907a8e5ee005c0174229cf3da632e2f4`; broader feature/physical
acceptance remains open.

**DD-08 bounded resume (historical current gate):** the maintained native shared Form automatic prepared-publication
witness is automated-complete on FreeBSD XCB, Linux Wayland/XWayland and macOS
Cocoa Debug/Release. [DD-08](default-ui-density.md#current-checkpoint) owns exact
receipts and limits. A genuine Label text change invalidates its prepared cache;
only production event-loop pumping intervenes before the cache becomes current.
Legacy geometry/measurement parity and separate explicit prepared-root admission
remain verified. This proves at least one automatic publication per controlled
transition, not dispatch counts, presentation or physical comfort. Wayland/Cocoa
use independent creation widths and XCB supported runtime resizing.
No further implementation unit is selected by this bounded checkpoint. Native
multi-scale coverage and operator-owned physical review remain open. Do not
broaden Grid/Scroll/adapter admission or migrate the whole demo from this result.

[Widget lifecycle](../widget-lifecycle.md#131-bounded-prepared-label-roots)
owns the current bounded-composition contract.

Preexisting focus, Combo and direct/nested Field changes remain preserved and
uncommitted. Other controls, general/deeper containers,
Grid, immutable adapter/row inputs and Scroll publication remain open.
Pointer/focus escape and factory binding remain legacy; this is not a global
lifetime migration, whole-subtree atomicity or full DD-08 completion.
No broader platform, physical desktop or native-font acceptance follows beyond
the explicitly recorded focused native probes above.
DD-07 Nimf migration and the separately selected AD-12 cross-host gate remain independent.

**2026-10-16 UTC TS-09v same-connection EOF/occupied ready-capacity
gate COMPLETE at its bounded native scope.** The expressly approved
disposable-Xvfb combination now proves the original XCB consumer's
capacity-return edge before replacement, separate transport publication
and native restoration, exact visible/hidden ownership, and normal
teardown. FreeBSD/Linux Debug/Release probe results and matching shared
regressions are owned by the
[TS-09 Current Checkpoint](DCTR-LCBS-EBRA-technical-soundness.md#current-checkpoint).
No production code, ABI, execution owner or generic test framework changed.
The stale research-only summary and TS-09 section 7 status are reconciled;
dated historical evidence is retained.

**Exact resume:** no further autonomous unit is selected by this
checkpoint. Do not restart TS-09a or invent an unchanged stress loop.
AD-12 selection/implementation approval, physical/operator acceptance,
the FreeBSD desktop authorization boundary, Windows PAUSED and
Anchor_Before's independent open observation remain unchanged.

**2026-10-16 bounded Text Editor repeatability campaign COMPLETE;
remaining design/native gates OPEN.** The separately committed XCB/Wayland
task-termination join retains existing owners until actual termination
after native cleanup. The separate cross-Window focus fixture repair drains
admitted Editor work/completion receipts before owner reclamation and
preserves retryable teardown ownership. Session progress semantics are
unchanged. The two originally planned second pressure repetitions on
361e0ee5 both pass and exit normally: FreeBSD Xvfb Debug/Release each
**121/121 suites, 1,298 cases, 103,013 assertions**. Earlier full Linux
native Wayland, separate XWayland, and macOS native Debug evidence and
exact source-byte limitations remain in the
[Text Editor checkpoint](text-editor.md#current-checkpoint).
The campaign spans the preserved original failures and their two repairs;
it is not an unchanged-source six-run series and does not close the
historical Anchor_Before or longer native drag gates.

No further unattended implementation is selected here. AD-12a's
[source-backed About comparison](about-dialog.md#ad-12-one-shot-pre-native-about-content-height)
is recorded, but A/B selection and implementation approval remain open.
FreeBSD desktop X11 remains authorization-blocked; physical/operator
gates and Windows deferral remain separate. Resume only from a fresh
reproducer or an independently eligible existing feature, not another
unchanged test loop or invented TS-09 extension.

**TS-09u same-instance XCB DCTR ready-token capacity-return —
FreeBSD/Linux Debug/Release GREEN; TS-09t recovery/finalization
gates retained.** The real XCB backend's original consumer is held
at its pre-existing native realization test barrier, while the
Session owns one ready and one staged command. The bounded
saturation path retains one injected failed snapshot, does not
poll for retries, and republishes exactly once when that same
native consumer resumes and returns real Command Channel
capacity. No borrowed live Consumer endpoint, new executor,
backend test pause mechanism or production/ABI changes.
Full Linux/FreeBSD Xvfb Debug/Release and macOS shared test
compilation are GREEN. Earlier real XCB EOF and concurrent
Session finalization gates remain separately GREEN; their
simultaneous combination is not claimed. Physical compositor
loss, forced OOM, AD-11c native UI and Windows hardware remain
OPEN/PAUSED operator work. The
[TS-09 Current Checkpoint](DCTR-LCBS-EBRA-technical-soundness.md#current-checkpoint)
owns exact receipts and remaining evidence boundaries.

**TS-09s old-generation native input retirement — FreeBSD/Linux
Debug/Release and macOS shared Session GREEN.** Real XCB
`READY/PRIMED/TERMINAL` evidence established that an old Display's
native button reached the unchanged logical Window after server EOF.
The Session now retires old native FIFO observations before dispatch,
then again after exact backend shutdown, without changing synthetic
FIFO order or delivery credits. One actual source loss publishes
one `Input_Reset`; a healthy replacement snapshot reopens native
ingress. The strengthened acceptance distinguishes the old
**left** button from the replacement's **right** button. The
standalone `rake xcb-server-loss-generation-probe` passes on
disposable Xvfb; TS-09q/r and full cross-platform suites remain
GREEN. No new runtime owner, queue, global registry or Event ABI.
The [TS-09 Current Checkpoint](DCTR-LCBS-EBRA-technical-soundness.md#current-checkpoint)
owns exact RED-to-GREEN receipts, full validation matrix and
the remaining independent physical acceptance limits.

**TS-09r suspended XCB ingress, real server EOF and durable
Session recovery timer — FreeBSD/Linux Debug/Release GREEN;
macOS shared Session GREEN.** The standalone private Xvfb fixture
saturates the Session input FIFO with real peer-sent XCB button
events, proves native watch suspension without callback spinning,
kills **only** the supervisor-owned server, and exercises bounded
native rearm/terminal recovery. One-dequeue timeout was an
overstrict test oracle, but the later `task_live=TRUE attempts=0`
failure exposed a genuine separate defect: ordinary FIFO saturation
could silently discard the admitted recovery task's one-second
`Recovery_Tick`. Deterministic RED-to-GREEN evidence proves that
one Session-owned coalesced due bit plus existing signal-only wakeup
now schedules the original recovery transaction independent of
ordinary FIFO capacity. The Session consumes it under the existing
recovery-epoch mutex acquisition, with no extra task, retry owner,
queue, global registry, public API or hot-path lock. Final-source
isolated Linux Debug/Release: native **25/25 each**, full
**121/121 suites, 102,955 assertions** each; FreeBSD Debug/Release:
native TS-09q and TS-09r positive, full **121/121 suites,
102,957 assertions** each. macOS shared Session Debug/Release:
**104/104 suites, 101,939 assertions** each. C ABI/C/Ada consumers
and Ada SDK interface checks pass on FreeBSD. The exact RED receipts,
pre-fix stress history, optimized final-source validation logs and
TS-09s scope are owned by the
[TS-09 Current Checkpoint](DCTR-LCBS-EBRA-technical-soundness.md#current-checkpoint).
The next TS-09s gate must prove stale native input cannot cross
replacement Display generation authority; live compositor interruption,
forced OOM, AD-11c and Windows hardware remain separate OPEN/PAUSED
gates.

**TS-09q real XCB server-transport loss with bounded logical/Skia-text
stress — FreeBSD/Linux native Debug/Release GREEN.** The
unmodified XCB backend failed an isolated real Xvfb
kill/restart test: the native XCB event callback interpreted
a null `xcb_poll_for_event` as merely empty and never
published its terminal generation. The callback now checks
the native connection error, publishes one sticky external
terminal failure and exits through the existing event-loop
cleanup boundary. The original Session uses one retry owner,
preserves the exact parent/modal-child identities through 128
real Skia measurements and eight Hide/Show cycles, then
recreates correctly mapped native resources, modal atom and
exact transient relationship after the isolated server
restarts. A private-cookie, time-bounded Python Xvfb
supervisor owns **only** its child servers; the
`rake xcb-server-loss-probe` task is the explicit native acceptance
target and is not included in generic unit tests.
FreeBSD Debug isolated server-loss trials **20/20**,
Release positive; Linux Debug/Release **12/12 each**.
FreeBSD native full Debug/Release each **121 suites,
1,292 cases, 102,957 assertions**; Linux Xvfb full
Debug/Release each **121 suites, 1,292 cases,
102,955 assertions**, zero failures. FreeBSD Debug ABI/C/
Ada SDK consumer gates pass. Genuine GNOME or Wayland
compositor loss and forced memory exhaustion are not
established by this bounded Xvfb result.
[TS-09 Current Checkpoint](DCTR-LCBS-EBRA-technical-soundness.md#current-checkpoint)
owns the TS-09q RED-to-GREEN evidence and TS-09r completion above.

**TS-09p XWayland modal WM request ordering and bounded native
acknowledgement observation — FreeBSD/Linux native GREEN;
macOS Session regression GREEN.** GNOME focused runs reproduced
stale or missing `_NET_WM_STATE_MODAL` independently from an exact
correct `WM_TRANSIENT_FOR`. The XCB backend now orders MapWindow
before an idempotent EWMH add/remove request on every explicit
Show; premap edits retain unrelated atoms, and mapped state is
WM-owned. A separate test-only XCB connection observes native
MapNotify/PropertyNotify and converged modal/XID/mapping under
bounded event opportunities instead of asserting immediate
post-Show WM acknowledgement. Event-based focused runs: GNOME
350/350, FreeBSD Xvfb 150/150. The independently recurring
Session snapshot oracle counted event-loop calls rather than
real time; a 3.5-second monotonic deadline now covers the one-
second existing recovery-owner tick without relaxing its
single-owner/count assertions. Final native full suites:
FreeBSD Debug/Release **121 suites, 1,292 cases,
102,957 assertions** each; GNOME Linux Debug/Release
**121 suites, 1,295 cases, 102,986 assertions** each; isolated
Linux Xvfb Release **121 suites, 1,292 cases, 102,955
assertions**; macOS Debug/Release **104 suites, 1,160 cases,
101,939 assertions** each for the shared Session test. Native
failure receipts are preserved. No new public API or DCTR/LCBS/
EBRA owner was introduced.
[TS-09 Current Checkpoint](DCTR-LCBS-EBRA-technical-soundness.md#current-checkpoint)
owns the TS-09p RED-to-GREEN evidence; the subsequent
TS-09q native XCB-loss acceptance is completed above.

**TS-09o File Dialog fixture completion and Session retry observation —
FreeBSD/macOS/Linux native Debug/Release GREEN; XWayland WM-ack was
still OPEN at this earlier checkpoint.** Two native File Dialog
cancellation cases (queued listing and queued validation) independently
exposed the same race at Session finalization. Their **common fixture
finalizer** now requires worker idle, zero logical outstanding
work and zero completed handoff receipts before Window and Session
teardown; early listing-cancel cleanup retains its original
failure diagnostic.
The snapshot retry test now uses an Atomic cross-task capture counter
and reports capture/owner/attempt counts on failure, without relaxing
its single-recovery-owner assertion or changing production runtime
behavior. FreeBSD Xvfb Debug/Release each pass **121 suites,
1,292 cases, 102,956 assertions**; macOS Debug/Release each pass
**104 suites, 1,160 cases, 101,939 assertions**. Three Linux
GNOME Debug runs pass **121 suites, 1,295 cases, 102,985 assertions**.
The latest source-identical GNOME Release passes **121/121 suites,
1,295 cases, 102,985 assertions**. Earlier GNOME Release attempts
independently exposed a combined Tests.Display_Xcb EWMH modal/transient
assertion and a second File Dialog cancellation-before-validation
fixture race. Those RED receipts remain recorded; the common fixture
finalizer closes both File Dialog cases without altering product
runtime behavior. The XCB WM-timing gate was subsequently addressed
and bounded-validated in TS-09p above; the separate one-second
Session retry observation was also corrected there.
[TS-09 Current Checkpoint](DCTR-LCBS-EBRA-technical-soundness.md#current-checkpoint)
owns the historical receipts and TS-09p resolution.
AD-11c and Windows hardware remain operator-dependent gates.

**TS-09n Cocoa native callback provenance across Display recovery —
macOS Debug/Release GREEN; FreeBSD regressions GREEN after rerun.**
A real AppKit Window-close callback remains borrowed while the Session
admits a typed terminal generation and requests recovery. Main-thread
teardown cannot reclaim its Display before callback return. After a
failed reconnect and subsequent restoration, a retained old native
Window's close/resize callbacks cannot enter the replacement or peer
Session, while both current native Windows deliver their own input.
Only narrow test controls and probes were added; existing ownership
and generational identity remain unchanged. macOS Debug/Release each
pass **104 suites, 1,160 cases, 101,939 assertions**; FreeBSD Release
and Debug rerun each pass **121 suites, 1,292 cases, 102,956 assertions**.
Both platforms' Debug ABI/C/Ada SDK smokes pass. One initial FreeBSD
Debug Text Editor Anchor_Before autoscroll assertion failed before
a passing Release and Debug rerun. Its separate repeatability gate
is in [Text Editor](text-editor.md#current-checkpoint).
[TS-09 Current Checkpoint](DCTR-LCBS-EBRA-technical-soundness.md#current-checkpoint)
owns TS-09n validation receipts; its Linux File Dialog and
Session snapshot fixture successor is TS-09o above. The XWayland
WM-ack gate follows; AD-11c remains operator-only and **Windows
stays PAUSED**.

**TS-09m live Cocoa executor loss/recovery and Window cached Render
Batch retirement — FreeBSD, macOS and Linux native Debug/Release GREEN.**
The actual main-CFRunLoop callback publishes one typed terminal failure
while a live Session owns a Window/Label and an independent peer runs.
The existing recovery owner survives a forced reconnect failure,
preserves logical LCBS state without a Display, then recreates the
native Window. RED verification isolated a paragraph-resource token
remaining in the Window-owned unsent render batch after Label/Window
retirement, preventing Text Layout Provider shutdown. Window teardown
now explicitly clears its cache after child cleanup and pre-Registry
rollback, with no new ownership mechanism. FreeBSD Debug/Release:
**121 suites, 1,292 cases, 102,956 assertions** each; macOS
Debug/Release: **104 suites, 1,159 cases, 101,930 assertions** each;
Linux real GNOME Wayland/XWayland Debug rerun and Release:
**121 suites, 1,295 cases, 102,985 assertions** each.
FreeBSD/macOS Debug ABI/C/Ada SDK smokes pass. Two *different*
intermittent Linux native Debug failures were observed before the
GREEN rerun (File Dialog teardown and periodic snapshot retry); these,
alongside XWayland EWMH WM-ack timing, remain separate repeatability
gates. [TS-09 Current Checkpoint](DCTR-LCBS-EBRA-technical-soundness.md#current-checkpoint)
owns TS-09m evidence; its TS-09n callback successor is now
complete above. AD-11c operator native UI acceptance is separate; **Windows
stays PAUSED** pending the physical PC.

**TS-09l native Cocoa CFRunLoop failure, callback quiescence and
Session-owned storage release — macOS Debug/Release and C SDK GREEN.**
Two tests hold a real AppKit main-thread `CFFileDescriptor` callback,
observe an admitted shutdown from another Ada task, and inject typed
resource exhaustion before returning. The first verifies native source
detach and one sticky terminal generation. The second finalizes a
Session-owned Cocoa Display and Runtime, proving storage cannot be
released before callback return and the Session retains the terminal
diagnostic afterward. No separate scheduler, queue or global authority
was added. Native macOS Debug/Release each pass **104 suites, 1,158
cases, 101,913 assertions**; Mac C ABI, C static/shared and Ada shared
SDK smokes pass. The
[TS-09 Current Checkpoint](DCTR-LCBS-EBRA-technical-soundness.md#current-checkpoint)
retains the earlier callback-teardown evidence; live-Session Cocoa
recovery was GREEN at TS-09m. Stale AppKit input callbacks were
subsequently covered by TS-09n; the Linux GNOME XWayland EWMH
WM-ack problem is bounded-validated by TS-09p above. AD-11c native
UI acceptance remains OPEN; **Windows stays PAUSED**.

**TS-09k in-flight Wayland callback vs Display teardown — FreeBSD
Debug/Release and real Linux Wayland Debug/Release rerun GREEN.**
The existing task-owned Wayland DCTR callback now has a bounded,
test-only owner-local hold. The native regression first completes
ordinary Window/native-resource retirement to exclude unrelated
DCTR Destroy waits, then holds the real control callback. It observes
the existing atomic shutdown admission while that callback is in
flight, injects terminal failure, and proves Session finalization
cannot reclaim the borrowed Display until callback return. An
independent peer Wayland Session continues to realize its Window.
FreeBSD Debug/Release pass **121 suites, 1,292 cases, 102,956
assertions** each; Linux real GNOME Wayland Debug/Release rerun pass
**121 suites, 1,295 cases, 102,985 assertions** each. A first
Linux GNOME Release attempt still recorded one intermittent existing
XCB EWMH modal-hint assertion: this WM acknowledgement gate remains
OPEN even though rerun passes. FreeBSD C ABI, C smoke and Ada
shared SDK checks pass. The
[TS-09 Current Checkpoint](DCTR-LCBS-EBRA-technical-soundness.md#current-checkpoint)
owns the earlier Wayland gate; Cocoa CFRunLoop source-borrow and
physical teardown are GREEN at TS-09l above. Live Cocoa recovery is
now GREEN at TS-09m; XWayland WM timing, native stale-input provenance
and server-loss remain OPEN. AD-11c manual
native UI acceptance remains independent. **Windows remains PAUSED.**

**TS-09j native Wayland executor-loop failure — Linux GNOME Debug and
Release rerun GREEN, FreeBSD Debug/Release GREEN; XCB WM timing
follow-up OPEN.** Test-only atomic fault admission in the existing
Wayland control wakeup caused the *real* task-owned event loop to
terminalize and clean its native callback sources. A live Wayland
Window and independent peer Session verify sticky terminal failure,
bounded retry after failed reconnect, old Display detachment, logical
Text Layout/Window progress, and safe Window retirement. Linux
GNOME Debug/Release-rerun each pass **121 suites, 1,294 cases,
102,980 assertions**; FreeBSD Debug/Release each pass **121 suites,
1,292 cases, 102,956 assertions**; FreeBSD ABI/C/Ada consumer smoke
also passes. One initial Linux GNOME Release run exposed an
*intermittent existing XCB EWMH modal-hint assertion*; isolated Linux
Xvfb Release and GNOME Release rerun pass. The
[TS-09 Current Checkpoint](DCTR-LCBS-EBRA-technical-soundness.md#current-checkpoint)
records the earlier executor-loss stage; the Wayland in-flight
callback lifetime gate is GREEN at TS-09k and Cocoa source teardown
at TS-09l; live Cocoa recovery is GREEN at TS-09m. GNOME
XWayland WM-atom timing and stale native callbacks remain OPEN.
AD-11c native UI approval is separate; **Windows remains PAUSED**.

**TS-09i source-current Wayland/Cocoa native acceptance — Debug/Release
GREEN, Darwin C SDK static link corrected.** Isolated, source-identical
FreeBSD `2bdb4074` validation passed on Linux's real GNOME Wayland
session (Debug/Release each 121 suites, 1,293 cases, 102,955 assertions;
32 native Wayland Window teardown cycles) and macOS Cocoa (each 104
suites, 1,156 cases, 101,905 assertions). An independent Darwin C
static consumer link exposed missing GNAT heap-trampoline support
(RED); the canonical `Rakefile` now carries exact GNAT compiler
archives in its public static C link metadata, and macOS C/ABI/Ada
smokes pass (GREEN). The
[TS-09 Current Checkpoint](DCTR-LCBS-EBRA-technical-soundness.md#current-checkpoint)
owns the TS-09i source-current baseline; the first real native
Wayland executor-loop loss probe is GREEN at TS-09j above.
Cocoa main-CFRunLoop failure and callback-borrow teardown are now
covered at TS-09l; live Cocoa Session recovery is GREEN at TS-09m,
while stale native callbacks remain OPEN.
Physical AD-11c remains OPEN; **Windows stays PAUSED** pending the
physical machine.

**TS-09h failure-model classification and C boundary — FreeBSD
Debug/Release GREEN.** Internal reconnect contract violations now escape
without periodic retry, while typed external Display failures retain the
existing bounded Session recovery owner. A disconnected Reference Session
returns an unadmitted C Window with external status; no new ownership
layer or task was added. Debug/Release Xvfb regressions each pass
**121/121 suites, 1,292 cases, 102,956 assertions**; C static/shared ABI
smoke and Ada shared-SDK consumer also pass. The
[TS-09 Current Checkpoint](DCTR-LCBS-EBRA-technical-soundness.md#current-checkpoint)
records the completed FreeBSD failure-model work; its cross-platform
source-identical validation is GREEN at TS-09i above. Windows stays
PAUSED pending physical hardware, and AD-11c remains independently open.

**Operator platform routing (2026-10-15): FreeBSD canonical; Windows native
verification PAUSED until the physical test PC is ready.** Existing SSH
aliases `<linux-host-alias>` and `<macos-host-alias>` work. The Debian validation host has an active GNOME
Wayland seat and reachable `wayland-0` socket; the macOS desktop user owns the console.
Remote source checkouts are clean but older ancestors of FreeBSD HEAD
(Linux `ec168ab`, macOS `dcb62cc` vs FreeBSD `d7ae15f6`).
Do not equate available native sessions or old-source runs with current-code
acceptance. Preserve remote repositories and synchronize only with a safe
source-identical validation plan. The
[TS-09 Current Checkpoint](DCTR-LCBS-EBRA-technical-soundness.md#current-checkpoint)
owns exact resume and remaining cross-platform gates; Windows work stays
on hold unless the operator lifts that constraint.

**TS-09e real native XCB executor-loss — FreeBSD Debug/Release GREEN;
cross-backend/physical gates OPEN.** A new Xvfb regression terminates an
actual XCB owner task after startup, verifies durable terminal publication,
then rejects replacement with an injected external `Storage_Error`.
The retained logical Window, Skia text measurement, retirement, and an
independent native peer Session keep progressing. Final Debug/Release full
suites each pass **121/121, 1,290 cases, 102,945 assertions** with no
errors or diagnostics. Only test fixtures change. The
[TS-09 Current Checkpoint](DCTR-LCBS-EBRA-technical-soundness.md#current-checkpoint)
records that the failure-classification RED and disconnected C mapping
are resolved at TS-09h; real Wayland/Cocoa, XCB cleanup-fault, physical
input, and AD-11c gates remain OPEN. Windows is explicitly PAUSED.

**TS-09g Window create/reconnect transaction — FreeBSD Debug/Release GREEN; native gates OPEN.** The bounded admission/replacement RED exposed a Display lifetime race. The current implementation revalidates policy and publishes generation-bearing native handles together with Registry commit under the recovery mutex; slow Widget construction remains outside. A full DCTR channel produces a post-commit recovery snapshot. Matching-source FreeBSD Xvfb Debug/Release results pass 121 suites and 102,903 assertions each (1,289 cases); the earlier 1,288-case Debug baseline also passes. Details, limitations, and the exact next resume are owned by [TS-09 Current Checkpoint](DCTR-LCBS-EBRA-technical-soundness.md#current-checkpoint). New C ABI rerun was not completed, and physical backend/AD-11c native acceptance is not claimed.

**Active acceptance gate — AD-11c nonblocking About/foreign-loop
native and stress validation.**
[About Dialog](about-dialog.md#ad-11-website-handoff-and-result-lifetime)
now uses the existing bounded Session Work owner to run the portable
Desktop handoff off the UI dispatch path. The failed public
Clair Desktop Request argument and Demo-owned request/loop teardown
were removed. [AD-11p](about-dialog.md#ad-11p-public-sdk-and-foreign-event-loop-independence-audit)
records the corrected Ada/C API inventory and a fake foreign-host
callback driving two independent Sessions without initializing
Clair.Event_Loop. The optional Clair adapter remains implementation-only.
FreeBSD Xvfb Debug/Release `rake test` each pass 120 suites, 1,252
cases and 94,045 assertions. The separate real `xdg-open`/fake-
`BROWSER` native probe now passes **six cases / 150 assertions per
profile**, repeated three times in each profile. It covers slow and
timed-out handoffs, negative results, Window churn, single-Session
resource pressure, and two independent Sessions with four blocked
native launchers, 20 accepted allocations, isolated owner retirement
and simultaneous finalization. Only Guiyom tests, fixtures and
roadmaps change; no new application, launcher or event loop is added. The maintainer's
installed Nimf About launch smoke remains accepted. [AD-11c](about-dialog.md#ad-11-website-handoff-and-result-lifetime)
still requires native Windows/macOS launcher bounds and installed
graphical input/Support acceptance; a fake browser does not prove page
navigation or cross-platform timing.

**Research only — AD-12 About one-shot pre-native content height.**
[About Dialog AD-12](about-dialog.md#ad-12-one-shot-pre-native-about-content-height)
owns the newly agreed 420-unit-width, content-measured initial-height goal:
omit absent copyright/optional rows from natural height, measure once before
native `Create_Window`, then use actual Surface observations for Arrange.
The design gate compares detached-root measurement with separating existing
logical Window preparation from native publication, against LCBS, DCTR,
EBRA, Runtime/Provider lifetime, the failure model, large-scale bounds and
XCB/Wayland/Win32/Cocoa acceptance. **No implementation is authorized and
no native test was run for AD-12.** Its exact next step is the construction/
abort and pre-native scale-provenance analysis. This research does not
supersede the AD-11c active native launcher gate or existing fixed-size
native acceptance requirements.

**TS-09f DCTR reconnect retirement-generation reuse — fixed in
FreeBSD Debug/Release; successor TS-09g construction race GREEN.** A new deterministic
Reference failure/reconnect test filled four command buffers without a
consumer and proved RED: a Destroy command already transferred into DCTR
could be superseded by snapshot replacement, so the next Display reused a
retired native generation. Session now retains a bounded highest
transferred retirement watermark per native slot and merges it with
pending destroys before replacement startup. FreeBSD Debug/Release Xvfb
full tests each pass **121 suites / 1,286 cases / 102,891 assertions**,
and Debug C ABI/static/shared smoke passes. The
[TS-09 Current Checkpoint](DCTR-LCBS-EBRA-technical-soundness.md#current-checkpoint)
owns the now-completed TS-09g Window creation/replacement test evidence
and the separately open native platform acceptance.

**TS-09d admitted-but-unavailable Display recovery — logical Window/Measure
and new-Window failure classification GREEN; later DCTR repair in
TS-09f.** The Reference executor-loss fixture admits its Session recovery
owner, forces replacement startup to fail, and verifies existing Window Show/Hide, modal
change and retirement, Skia Measure, and independent peer Session progress.
New Window construction without a Display is explicitly rejected as external
`Guiyom.Session.Display_Unavailable` before Registry or DCTR admission; policy
support is never guessed. FreeBSD Debug and Release full Xvfb suites each pass
121/121 suites, 1,285 cases and 102,884/102,884 assertions. C ABI and
static/shared C smoke also pass (Debug). [TS-09 Current
Checkpoint](DCTR-LCBS-EBRA-technical-soundness.md#current-checkpoint) owns the
exact next DCTR backpressure/reconnect snapshot/retired-identity regression
and a separate concurrent Window construction versus reconnect owner-lifetime
gate. Physical platform failure acceptance and C-disconnection runtime mapping
injection remain unrun.

**TS-09e Linux native XCB + Text Editor test-oracles GREEN;
headless recovery and physical gates OPEN.**
[Technical Soundness TS-09](DCTR-LCBS-EBRA-technical-soundness.md#current-checkpoint)
and [Text Editor](text-editor.md#current-checkpoint) own the evidence.
On Linux `<linux-host-alias>`, temporary first-party **test-only** XCB EWMH
atom-presence and BiDi EOF boundary corrections turned the previously
failing live GNOME Wayland/Xwayland suite GREEN on both Debug/Release:
**121/121 suites, 1,284 cases, 102,836 assertions each**. The same
source in isolated Xvfb passes **121/121, 1,283 cases, 102,835 assertions**
for each profile. Test-file bytes and original binaries were restored on
the clean Linux `ec168abc` checkout; no remote commit or push.
Canonical FreeBSD Debug/Release full suites pass **121/121, 1,284 cases,
102,844 assertions** each and all seven per-profile XCB/API/consumer gates.
No production code change was needed. **Remaining:** repeated Linux native
drag pressure, real Wayland/Cocoa/Windows input/launcher acceptance and
TS-09 Window creation racing Display replacement/disposal. The bounded
DCTR transport and retired-identity replay slice now passes FreeBSD
Debug/Release Reference tests; exact next unattended core slice is the
concurrent construction/reconnect lifetime RED. Native platform acceptance
and AD-11c remain independent gates.

**Completed automated repair — DA-06 Demo Hyperlink website handoff.**
[Demo Application](demo-application.md#current-checkpoint) owns the
2026-10-11 external-URL consumer repair.
[Hyperlink](hyperlink.md#current-checkpoint) records the Window-routed
pointer regression and unchanged generic callback
contract. Both FreeBSD debug/release suites, Demo builds and consumer API gates
pass. Physical browser launch/diagnostic feedback acceptance remains open;
the exact repro and next check are in the Demo roadmap. This does not displace
other active project priorities.

**Completed automated repair — VB-01 independent content backgrounds.**
[Theme Presets](theme-presets.md#current-checkpoint) owns the 2026-10-11
Window/View palette and List_View, Text_Editor, Text_Field presentation change;
[Text Editor](text-editor.md#current-checkpoint) records its publication
boundary. Regression-first RED and matching-source FreeBSD Xvfb debug/release
GREEN (each 120 suites, 1,247 cases, 94,030 assertions), plus maintained
build/API/consumer gates, are recorded there. Native Light/Dark operator
visual/contrast acceptance remains open; unrelated project priorities remain.

**Completed automated repair — AD-10 About initial Close focus indication.**
[About Dialog](about-dialog.md#current-checkpoint) owns the 2026-10-11
default-hidden initial ring with explicit keyboard-origin opt-in.
Matching-source FreeBSD Xvfb debug/release each pass 120 suites /
1,247 cases / 94,013 assertions plus the maintained build and consumer
checks. The remaining native gate is Nimf Indicator rebuild/restart and
Close/Tab/License/Back appearance acceptance by the operator; GUI desktop
acceptance is not yet claimed.

**Completed automated maintenance — FR-05 / AD-09 About focus intent.**
[Focus Indication](focus-indication.md#current-checkpoint) and
[About Dialog](about-dialog.md#current-checkpoint) own the 2026-10-11
pointer-versus-keyboard License/Back fix. Regression-first RED and
matching-source FreeBSD debug/release GREEN (each 120 suites / 1,246 cases /
94,008 assertions) plus downstream API/consumer gates are recorded there.
The remaining native gate is a Nimf Indicator rebuild/restart and pointer/key
appearance check in an authorized graphical session; no actual desktop
acceptance is claimed. This bounded work does not displace the separately
authorized software-rendering RO-02 track.

**Completed automated repair — DD-07 automatic uniform List_View row height.**
[Default UI Density](default-ui-density.md#current-checkpoint) records one-line
font metrics plus list padding, explicit uniform heights, and N-row viewport
preference without application polling. Font preparation uses the existing
Window owner outside LCBS and preserves arithmetic virtualization. Matching-source
debug/release each pass 120 suites / 1,245 cases / 93,116 assertions and twelve
gates. Exact resume: consumer migration and physical appearance confirmation.
Guiyom only: Nimf's pre-attachment getter/fixed-height sequence must migrate to
`preferred_visible_rows => 3` or explicit height; Nimf is not modified here.
Native platform/font/theme matrix and compound cleanup fault evidence stay open.


**Completed automated repair — ordinary Widget borders inside their paint bounds.**
[Common Widget Border](common-widget-border.md#current-checkpoint) records the
actual Expander/Scroll_Viewport Button RED/GREEN, common rounded/circular inside
geometry and Scroll_Bar seam/clearance repair. Matching-source debug/release
each pass 120 suites / 1,242 cases / 93,079 assertions and twelve required tasks.
Focus overflow and explicit viewport clips retain their contracts. Physical
desktop Light/Dark/fractional-scale matrix acceptance remains open. Commit
74ab3f8 contains the repair; the maintainer confirmed the reported demo clipping
resolved at 2026-10-09 20:23:41 UTC.

**Next authorized work — software rendering baseline and optimization; GPU HOLD.**
[Software Rendering Optimization and GPU Acceleration](rendering-optimization-and-gpu-acceleration.md#current-checkpoint)
owns the software-first measurement/optimization sequence. GPU study, implementation
and rollout are HOLD until RO-01 evidence and the existing RO-02 CPU Exit Gate and
termination review are complete. This is a finite software validation gate, not
an obligation to eliminate every CPU cost. Software remains a required backend;
the later validated GPU-first attempt with safe software fallback remains the goal.
The 2026-10-09 follow-up authorizes software roadmap execution after this
documentation cleanup commit. RO-01a–j now record raster, Window idle/coalescing,
List and file-backed Text Editor viewport/edit/selection measurements, a measured
sans collection-rotation candidate, single-Context raster pressure/cancellation,
shared-Runtime paired Session progress/normal peer teardown isolation, and bounded
resize/scale/theme component churn with old-slot retention and state-output checks,
a same-owner65,536-round bounded soak with exact progress and process RSS observations,
Session-local saturation/cooperative shutdown over repeated fresh owners, and
semantic caret/preedit/commit/cancel publication.
The explicit maintained CPU baseline target passed matching debug/release canonical
gates and reproducibility runs, including the caret/composition extension.
The automatic a–j inventory is fixed. The existing CPU execution authorization
includes RO-02 measured improvements: prioritize actual X11(XCB) presentation,
transfer/copy/buffer and syscall paths using matching FreeBSD workloads, while
preserving correctness, resource bounds, lifetime and failure contracts. The user requires no separate absolute performance threshold: assess actual
improvement and regression/memory tradeoffs under identical conditions. Native IME/scale/presentation and broader pressure/lifetime
evidence remain recorded. Font/IME and Wayland are separate follow-ups, not
prerequisites for this XCB slice; skip Widgets without a demonstrated major bottleneck.
The deferred shared-Fontconfig experiment is not XCB presentation evidence.
Maintainability is mandatory; GPU stays held. RO-02a removes redundant XCB SYNC
counter requests by adding one obligation bit to the existing per-window state. Matching debug/release
120 suites / 1,241 cases / 92,352 assertions pass; no wall-time/syscall gain is claimed.
Negotiated-maximum PutImage batching was rejected because measured completion slowed.
RO-02b pipelines fixed WM atom startup requests without a new cache; final debug/release
120 suites / 1,242 cases / 92,353 assertions pass. Actual15-atom initialization medians
improve from76–104µs to11.5–15.9µs in the recorded Xvfb component. The bounded XCB pass
is complete with its negative audit results preserved; overall CPU/native acceptance remains open.
Existing completed/deferred work and operator-only gates remain unchanged.

**Completed automated slice — common Window dismissal and modal visibility.**
[Window Dismissal and Modal Visibility](window-dismissal.md) owns WD-01–04.
Common creation-time Hide/Destroy policy, default unconsumed-close destruction,
custom cancellation and configured-versus-active modality are implemented.
About AD-08 consumes the policy. Hide retires held input and the Window queue
callback rejects new ordinary input while hidden, preserving cleanup admission
and logical focus. Exact queue-delivery regressions cover this boundary.
Matching-source FreeBSD debug/release each pass 120 suites, 1,238 cases and
90,287 assertions plus all eleven downstream tasks; Clair/Cim sources remained
unchanged. Physical reuse/native-platform acceptance and broader stress/fault
coverage remain open in the detailed roadmap. The implementation was committed locally as `2d8c9a2`.
The WD-03 follow-up adds
128 cycles of four modal gate alternations across two independent Sessions,
exact identity/count preservation and peer reuse after one Session closes.
Final matching debug/release pass 120 suites/1,239 cases/92,337 assertions plus
the listed build/downstream tasks. This bounded regression does not close the remaining
publication-fault, resource-pressure or native acceptance goals.
A further WD-03 case now injects one snapshot publish rejection during actual Hide,
checks exact hidden-state recovery on consumer capacity return, balanced transport
and later modal reuse. Matching debug/release pass 120 suites / 1,240 cases /
92,348 assertions. Allocation/native failures and broader resource/race gates
remain open; the detailed roadmap owns the exact limits.
A retained-raster regression is complete: two Sessions share one
Runtime, Hide/Show preserves each real Skia renderer and four backing slots, and
explicit deferred cleanup reclaims the retired Window while the peer keeps drawing.
Reference realization and cleanup opportunities are fixture-supplied; this does not
close automatic/native presentation, pressure or fault gates.
Matching FreeBSD debug/release each pass 120 suites / 1,246 cases / 93,996
assertions plus twelve maintained tasks; production source is unchanged.

**Completed automated checkpoint — About transient relationship and modality (AD-07).**
[About Dialog](about-dialog.md#ad-07-explicit-context-immutable-transient-target-independent-modality)
now requires an explicit Session context and offers optional creation-only
transient_for plus independent modal=True. No is_live or new Session/Runtime owner
was added. XCB/Wayland/Windows/Cocoa mappings preserve independent native lifetimes;
DRM rejects a nonnull relationship (including the demo's parent-associated About),
while parentless Session-modal About remains available.
Matching-source FreeBSD debug/release each pass 120 suites, 1,232 cases and
90,208 assertions plus all eleven downstream gates. Focused validation passes
5 suites, 104 cases and 665 assertions; the 12-launcher matrix passes.
Independent source review is clear. At 2026-10-09 02:49:52 UTC the maintainer
confirmed that the existing parent-associated FreeBSD demo Help → About opens
and closes. Parentless and broader lifecycle acceptance, Windows/Cocoa native
build/runtime, and compositor-backed Wayland remain pending; no cross-platform
functional parity is inferred. AD-07 was committed locally as `5e2c345`.

**Completed user-priority checkpoint — common item-state presentation (DD-06).**
Menu, List_View and Combo rows share neutral paired item-state colors and
bounded inset-rounded hover/press/selection surfaces. Built-in Combo and
File_Dialog text follows the row foreground without rebinding; File_Dialog
measures and arranges its owned Label inside a bounded inset. Full row targets,
uniform heights and existing input/selection behavior are preserved.
Matching-source FreeBSD debug/release each pass 120 suites, 1,227 cases and
90,151 assertions, plus all eleven downstream gates. Focused validation passes
11 suites, 160 cases and 3,655 assertions; the 12-launcher fixture passes.
Independent source review is clear. At 2026-10-08 22:43:53 UTC the maintainer
accepted the reported screen appearance and behavior. Exhaustive Light/Dark,
platform or scale coverage is not inferred. Broader baseline-form review and
shared-column composition remain separate; custom-adapter content remains
application-owned.
The detailed roadmap owns policy, source hashes and evidence limits.

**Completed checkpoint — Combo popup natural width and placement.**
[Default UI Density and Layout](default-ui-density.md#current-checkpoint) owns
ordinary mixed-form defaults, developer composition friction and GTK/Qt/WPF/WinUI
comparison. The confirmed Combo popup content-fit repair is complete under
automated acceptance: content-preserving async preparation, coherent live
List/Window geometry, stale-input fencing and cleanup ownership are independently
reviewed. Matching-source FreeBSD debug/release each pass 120 suites, 1,217 cases
and 89,953 assertions, plus all eleven maintained build/SDK/Theme/ABI/smoke/tray/
cleanup gates. The 12-launcher fixture and isolated destructive-cleanup probes
also pass. The detailed roadmap owns exact manifests and evidence limits.
DD-05 content/anchor-derived width and available-side placement now pass
matching-source debug/release acceptance: 120 suites, 1,223 cases and 90,073
assertions each, plus all eleven downstream gates. Final focused integration is
7 suites, 110 cases and 906 assertions; zero-area paint/input and recovery are
covered. The detailed roadmap owns the policy, source hashes and evidence limits.
The maintainer confirmed the reported popup problem resolved on 2026-10-08
at 19:12 UTC, closing that bounded physical UI check. Exhaustive platform/theme/
scale coverage is not inferred. Native baseline-form evaluation and shared-column
composition remain next; no blanket density-value change is justified. The
2026-10-09 read-only shared-column review records current Grid/Label constraints,
GTK/Qt/WPF precedents and regression requirements. Container-local content columns
were the recommended scope; the later active DD-08 checkpoint selects Form and
content-derived whole-form stacking and owns its implementation/acceptance.
Existing focus validation and physical debts remain owned below; software rendering
is the next authorized track and GPU remains held behind its completion gate. The audit must preserve content-driven sizing and the existing
layout/Theme/LCBS boundaries rather than introduce per-application overrides.

**Active user-priority slice — focus indication audit and contract repair.**
[Focus Indication](focus-indication.md#current-checkpoint) owns the authorized
cross-control audit, toolkit comparison, regression-first state/paint fixes and
remaining policy/physical-review gates. FR-02, FR-03a/b/c and the FR-04 numeric/
zero-command slice pass final matching FreeBSD debug/release: 119 suites,
1,190 cases, 89,064 assertions and eleven maintained gates in each profile,
plus the twelve-launcher fixture. The full audit inventory and proven-defect
repairs are complete; broader input/target choices and native physical review
remain explicit in the detailed roadmap. Physical follow-up exposed missing
native ISO_Left_Tab admission (FR-03c); its producer alias fix and native-event
regressions pass refreshed canonical gates. The maintainer reports eight physical
checks passing in the current 4K/2x Nimf Settings environment, including repaired
reverse traversal/wraparound, symmetric toggle outline and pointer-to-Space
indication. This bounded session is closed; menu/other-control/theme/fractional-
scale visual reviews remain pending, without independent build/backend claims.
The 2026-10-08 explicitly approved FR-03d follow-up omits only Button/Image_Button
shadow underlay when a checked focus ring is emitted, retaining all geometry.
Focused regressions and final matching-source debug/release gates pass:
119 suites, 1,191 cases and 89,608 assertions per profile, plus all eleven
maintained tasks and the twelve-launcher fixture. At 2026-10-08 01:17:54 UTC the
maintainer reported the focused shadow gone and the appearance clean in the
current Nimf Settings 4K/2x context. This bounded appearance check is accepted;
physical shadow restoration and all-theme/platform coverage are not inferred.
Prior accepted checks retain their separate scope.
The authorized software-rendering track has completed its bounded XCB pass;
[Rendering Optimization](rendering-optimization-and-gpu-acceleration.md#current-checkpoint) owns its
current evidence and remaining scope. GPU introduction remains behind the
explicit software completion gate.

**Automated user-priority slice — Check_Box / Radio_Button density complete.**
[Theme Presets](theme-presets.md#current-checkpoint) owns the new shared
Window Theme vertical padding, canonically 4, and explicit compact policy.
Generic control padding and other controls remain unchanged. Matching-source
FreeBSD debug/release each pass 119 suites / 1,171 cases / 86,806 assertions,
all eleven maintained gates and the 12-launcher fixture. Independent review
is approved with no blockers. Exact resume is maintainer physical visual
acceptance. The maintainer authorized the local commit; pushing is out of scope.


**Completed automated user-priority slice — compact Expander header density.**
[Theme Presets](theme-presets.md#current-checkpoint) owns the generic Theme
minimum/padding policy and matching-source validation. Canonical header minimum
24 and vertical padding 2 preserve actual measured title/indicator requirements;
application layout gap remains application-owned. FreeBSD debug/release each
pass 119 suites / 1,169 cases / 86,288 assertions and all maintained downstream
gates. Independent review is approved with no blockers. Exact resume is
maintainer physical Light/Dark and integer/fractional-scale visual acceptance.
Existing Text_Editor/font work
below remains preserved. The maintainer authorized the local commit after
completed validation and review; pushing remains out of scope.

**Completed user-priority checkpoint — Demo Application audit repair.**
[Demo Application](demo-application.md#current-checkpoint) owns the completed
2026-10-06 DA-05a through DA-05f repair sequence. Teardown recovery, bounded
input logging, DnD composition, failure-atomic startup/page ownership and
automatic Text_Editor first-viewport staging are complete. DA-05f additionally
gives every demo-owned persistent Text_Field a visible persistent label, adds
direct Hyperlink and Frame gallery consumers plus sidebar entries, and
reconciles the coverage contract with the current public concrete Widget
surface. Abstract/shared bases and implementation-only helpers remain excluded
rather than being exposed as fake controls.

DA-05e matching-source debug/release `rake test-build` and `rake demo-build`
pass; its final debug Xvfb regression passes **119/119 suites, 1,156 cases and
85,728/85,728 assertions**, zero failures/errors/diagnostics. DA-05f final
debug/release `rake demo-build` also pass, and both binaries remain alive for
five seconds under fresh Xvfb with empty stdout/stderr until intentional
timeout. No production API or protocol owner changed in DA-05f.

**Completed user-priority checkpoint — Text_Editor continuity and native font ownership repair.**
[Text Editor](text-editor.md#current-checkpoint) is primary;
[Text Input](text-input-contract.md#current-checkpoint) is secondary.
Physical X11 IME ingress passed. Subsequent review reproduced an older worker
revoking a newer complete viewport; the repair retires old continuity authority
at every valid complete publication. Final validation then exposed native
FontCollection cache concurrency, now repaired within the existing Font,
Text Layout Provider and paragraph resource owners.

Matching-source FreeBSD debug and release each pass 119 suites / 1,167 cases /
86,090 assertions plus required builds, IME, SDK/theme/ABI/smoke/tray gates.
The 12-launcher regression and independent source review also pass. Exact source
aggregate and retained failure/green evidence are recorded in the primary roadmap.

At 2026-10-07 12:39 KST (03:39 UTC), the maintainer reported that the real
UI works in response to the requested typing/IME flicker recheck. The reported
issue is closed; this general confirmation does not supply separate
fixture/demo, phase, platform, theme or scale acceptance results.

**Exact resume:** no additional implementation is selected for this bounded
repair. Reopen only on a new concrete failure report. Native cache high-water
retention and FreeBSD-only automatic runtime verification remain qualified in
the owning contracts/checkpoint. Unrelated operator-only gates remain deferred.

**Completed automated implementation — Common Widget Border Policy.**
[Common Widget Border](common-widget-border.md#current-checkpoint) owns the
matching-source validation and exact deferred operator resume. Twelve declared
surfaces share local visibility/width/color intent; their border defaults remain
preserved and the demo explicitly selects Hidden inside its Frame. Canonical FreeBSD debug and
release each pass 119 suites, 1,155 cases and 85,725 assertions, with all maintained
downstream gates green. Independent review is complete. Physical Light/Dark and
integer/fractional visual acceptance remains the maintainer's deferred batch.
The inside-paint repair above is complete automatically; these historical counts
describe the earlier policy work.

**Completed bounded implementation — generic non-scrolling Frame.**
The field-free, nonfocusable single-child Frame is available through the Ada SDK
and C constructor. The demo's existing List View/Scroll Bar Row is a generic
consumer. [Layout](../architecture/layout-model.md#87-non-scrolling-frame) owns
the contract; no scrolling, input, lifetime or execution owner was added.

Current checkpoint: implementation and independent review are complete.
Matching-source FreeBSD canonical debug/release each pass **118/118 suites,
1,148 cases and 84,522/84,522 assertions**, with zero errors, diagnostics or
compiler warnings. Both profiles also pass demo, SDK/Theme, C ABI, static/shared C,
shared Ada, detached tray, tray acceptance-build and all 40 cleanup-failure
probes. The eleven-launcher fixture passes default, absolute and space-containing
output roots. Evidence and stable Guiyom/Clair/Cim source manifests are in
`build/tmp/frame/final3/`.

Focused Frame coverage passes 9 cases / 1,051 assertions, including structural
staging rollback, interrupted cleanup, finite/unbounded/extreme geometry,
Theme-boundary changes, focus overflow, and generic virtualized composition.
A native fractional-alpha regression first rejected separate edge fills;
the single inset-border contour passes the 160-case scale/alpha/extent matrix,
transparent-interior, inherited-clip, paint-restoration and malformed-command
checks. A full-fill mutation is rejected before the restored green run.
The rendering value adds no Skia binding helper or DCTR control operation.

Exact next resume: the [Demo Application](demo-application.md#current-checkpoint)
owns the remaining operator-run Light/Dark and HiDPI visual review of this outline.
No further autonomous Frame implementation is selected; earlier accepted
interaction/focus gates and other portfolio priorities remain unchanged.

**Completed bounded implementation — Image_Button semantic padding and minimum.**
[IB-06](image-button.md#current-checkpoint) owns the canonical padding 8 /
minimum-front 32 policy and exact validation/operator resume. Matching-source
FreeBSD debug/release canonical tests each pass 117/117 suites, 1,139 cases and
83,471 assertions, with all maintained downstream gates passing. Source/test
review found no blocker. New compact-size visual and existing named-icon
acceptance remain operator-owned; no further autonomous sizing unit is selected.
The preceding symmetric focus presentation was visually accepted by the
maintainer and remains unchanged.

**Completed bounded implementation — symmetric Button focus rings (2026-10-05).**
The maintainer selected an outside-shadow ring centered on the normal front:
expand that front uniformly by the resolved relief depth plus the existing
Theme focus centerline offset. The upper allowance mirrors the shadow depth;
Image_Button's ring must remain circular, and rectangular Button uses the same
rule. Press feedback does not move or reshape the ring. The 2026-10-08
maintainer-approved follow-up now omits the underlay while a checked positive-
stroke ring is actually emitted, preserving the same reserved geometry and gap.
This supersedes the former no-focus-shadow-change scope without adding a new
toggle or Visual_State; see FR-03d in the focus-indication roadmap.

Plan, recorded before production edits:
1. Review the shared chrome contract, actual stroke/radius renderer semantics,
   odd geometry, aggregate overflow and repaint/clipping coverage independently.
2. Add deterministic regressions that reject the old full-footprint geometry;
   preserve layout sizing, hit regions, content/resource ownership and interaction.
3. Implement one bounded shared geometry rule. Use the existing rendering values
   for exact circular geometry if integer radius cannot represent odd diameters.
   Do not silently saturate into an asymmetric ring or hide an internal failure.
4. Verify normal/hover/pressed/disabled keyboard-focus transitions, zero/flat/tiny,
   odd/asymmetric and extreme Theme/allocation cases, stroke clearance and paint
   overflow. Keep work constant per chrome and independent of widget count.
5. Run matching-source FreeBSD debug/release canonical tests and established
   demo, SDK/Theme, ABI, C/Ada and tray gates; review source/tests/docs independently,
   synchronize this checkpoint and commit locally only. Do not push.

Minimum-design boundary: extend the existing Button/Image_Button shared chrome
path; add no Widget/Theme API, resource owner, queue, global state, Protocol or
model. LCBS still resolves logical presentation; immutable render commands cross
EBRA, and no DCTR control behavior changes. Checked geometry and failure reporting
follow the existing architecture/failure model. A clipping or representation
conflict must be resolved explicitly before claiming the visual contract.
Current checkpoint: implementation, independent design/source review and native
automated validation are complete. Test-only canonical debug rejected the old
Button and Image_Button policy in exactly two assertions, with no errors or
diagnostics (`build/tmp/symmetric-focus/red/`). Independent review then exposed
the fractional corner excess of retained odd integer-radius circular fronts;
a deterministic red regression preceded the bounded parity-based clearance fix.

The five-logical-scale matrix now covers 13,440 shape/allocation/relief/border/
stroke/offset combinations and normal, hover, press, focus-loss and disabled
states. Native Skia probes cover even/odd rectangular and circular chrome with
canonical, thick-border and flat-even-border styles: four-sided paint overflow,
exact outer support, stationary ring commands and isolated ring pixels, focus-loss
clearing and explicit ancestor clipping. Adjacent antialiasing sample intensities
are diagnostic, not an invented bit-exact symmetry contract; no pixel snapping
or antialiasing workaround was added. Extreme-coordinate rejection preserves the
caller batch, and the large odd Float-radius regression remains discriminating.

Matching-source FreeBSD canonical debug and release each pass **117/117 suites,
1,138 cases and 81,395/81,395 assertions**, with zero errors, diagnostics or
`[ERROR]` lines. Both profiles pass the planned demo, SDK/Theme, C ABI/static/shared
C, shared Ada and detached tray/acceptance-build gates, plus all 40 maintained
cleanup failure probes. The 11-launcher fixture also passes default, absolute and
space-containing roots. Evidence: `build/tmp/symmetric-focus/final1/` contains
canonical logs, receipt and before/after Guiyom/Clair/Cim source manifests;
`focused12.log` and `odd-contour-red.log` retain the focused green/red evidence.
The stale demo halo duplicate now references the current Theme contract.

The maintainer visually accepted this focus presentation on 2026-10-05.
That geometry acceptance remains historical evidence. The 2026-10-08 focused
underlay omission is a separate authorized presentation follow-up whose tests
and current checkpoint are owned by FR-03d. The compact-size visual gate remains
owned by IB-06 above; unrelated portfolio gates below are unchanged.

**Completed bounded repair — cleanup progress and failure reporting.**
The maintainer activated this DCTR cleanup repair on 2026-10-04. An operator-run
test first reproduced stale completed entries in deferred cleanup/purge and
unconditional shutdown retry. Resource Pool now clears each successfully
reclaimed owning slot before another fallible release and compacts pinned
survivors only after the destruction pass succeeds. Factory preparation attempts
shutdown once and returns the existing unknown outcome after an exception.

An isolated native-close fixture then reproduced four lost Channel/Session
failure checks before the status-propagation fix. Channel retains its first
cleanup result; Session preserves it through existing teardown diagnostics and
failure ownership. A retired-descriptor external error permits remaining known
cleanup while remaining a failure; an ambiguous internal ownership violation
uses existing quarantine. Empty cleanup, strict lease release, single-close
protection and internal string finalization remain intact. The integrated
descriptor Event Source change retains `CALLBACK_FAILED` while removing its
duplicate log, matching the Windows failure-result behavior.

Final matching-source FreeBSD debug/release canonical `rake test` each pass
**117 suites, 1,135 cases and 23,362 assertions**, with zero failures, errors,
diagnostics or `[ERROR]` lines. Both profiles pass demo, SDK/Theme, C ABI,
static/shared C, shared Ada, detached tray, tray acceptance-build and the maintained
`control-cleanup-failure-probe`; the isolated probe passes **40 checks** per
profile. All eleven launcher fixtures pass default, absolute and space-containing
roots. Guiyom/Clair/Cim before/after source manifests match (Clair `7191de24`,
Cim `4d038227`). Independent source review and diff checks pass.
Evidence: `build/tmp/dctr-cleanup/`, including operator red metadata, isolated
`red-b/`, launcher evidence and `final1/receipt.json`.

The fixtures do not dereference reclaimed resources or claim a real OS close
failure. The internal-ownership guard is source-reviewed without deliberate
invariant corruption; other-platform native execution and new formal-model
validation are not claimed. Existing contracts and the maintained probe command
are owned by the architecture and build documents.
Exact resume: this bounded repair has no remaining autonomous step; return to
the existing portfolio below. Operator-only gates and broader lifecycle/RAII
deferrals remain unchanged.

**Completed bounded repair — snapshot-construction failure retry.**
The maintainer activated this narrow DCTR repair on 2026-10-04. Test-only
Session.Tester callback substitution reproduced both ordinary saturation losing
its pending obligation and capacity-resume construction failure losing its next
processing opportunity, before production changes. Session now reuses its
existing one-second recovery owner for construction resource failure, preserves
Command Channel capacity-return handoff and full-reconnect priority, and stops
automatic retry after an exposed internal contract failure. No Protocol/model,
production test branch, direct snapshot-construction optimization, or
control-lock cleanup change is included.

Ten regression scenarios cover current-target restoration, real Window-call
lease cleanup, repeated failure, DCTR token accounting, delayed duplicate
suppression, Window retirement, Session shutdown, explicit failed owner startup,
internal-failure cancellation and new system-failure precedence. Final matching-
source FreeBSD debug/release canonical `rake test` each pass **117 suites,
1,133 cases and 23,354 assertions**, with zero failures/errors/diagnostics.
Both profiles also pass demo, SDK/Theme, C ABI/static/shared C, shared Ada,
detached tray and tray acceptance-build gates against Clair `7191de24` and
Cim `4d038227`; the before/after source manifests match. Independent review
and diff checks pass. Evidence: `build/tmp/snapshot-capture-retry/`, including
both test-only red logs, `red-evidence.json`, and `final1/receipt.json`.

Capture-callback `Storage_Error` injection does not establish actual heap-
exhaustion or command-allocation-failure recovery. Current retry/failure
contracts remain in [Runtime Model](../architecture/runtime-model.md#6-session-lifecycle-and-display-recovery).
Exact resume: this bounded repair has no remaining autonomous step; return to
the existing portfolio below. Operator-only gates and deferred broad lifecycle/
RAII work remain unchanged.

**Completed user-priority checkpoint — Image_Button compact circular sizing.**
[Image Button IB-05](image-button.md#ib-05-compact-circular-sizing--automated-complete)
now separates Theme padding from opaque-content containment without another
Widget, sizing API or resource owner. The 24-unit image keeps its requested
presentation in a 48-unit face / 48 x 50 allocation instead of 69 x 71.
Final matching-source FreeBSD debug/release canonical runs each pass 117 suites,
1,123 cases and 23,271 assertions, with all existing demo, SDK/Theme, ABI,
C/Ada consumer and detached-tray gates passing. The detailed checkpoint owns
evidence and limits. Remaining Image_Button work is operator-only compact-control
visual review and IB-04 named-icon acceptance; no further autonomous
Image_Button unit is selected. Other operator gates and the Text Editor state
below are unchanged.

**Font acceptance checkpoint — native visual review remains open.**
The maintainer activated only [Semantic Font Sizes](semantic-font-sizes.md) on
2026-10-02. SF-01 through SF-03 and SF-04 automated FreeBSD gates now pass:
both debug/release runs complete 117 suites, 1,062 cases and 6,745 assertions
with zero failures, alongside demo, Skia, shared Ada and unchanged C ABI/smoke
checks. The remaining active gate is SF-04's real-desktop visual review.
The detailed roadmap owns exact evidence, limits and the operator procedure;
the Theme and lifecycle documents own the implemented contract.
Broad lifecycle/RAII audit and removal remain explicitly deferred.

**Completed checkpoint — Skia public-API boundary.**
The 2026-10-03 review is closed at implementation `46d9da6`.
All current binding operations map to the pinned Skia public declarations;
Guiyom line/filter/geometry/selection and font/text choices belong to their
existing concrete owners. Surface/PNG construction, image alpha, ownership,
borrowed lifetimes and native failure results are explicit. The final review
reconciles 103 bridge operations with 103 Ada imports, including target-selected
factories, with no nonpublic exception, unused bridge export or removed-name
consumer. The normative rule and exception process remain in
[Package Boundaries](../architecture/package-boundaries.md#skia-binding-boundary);
[Build System](../build-system.md) owns the maintained isolated probe commands.
Git history owns the completed detailed roadmap and implementation evidence.

Final FreeBSD debug/release warning-as-error test/demo, Skia public/pixel/failure
probes, Theme/SDK/Renderer guards, C ABI/static/shared smoke and Ada shared
consumer pass. Each full isolated Xvfb run passes **117 suites, 1,063 cases,
6,777 assertions**, zero failures/errors/diagnostics and exit 0.
Evidence remains at `build/tmp/skia-public-api/resource-final-*` and
`build/tmp/semantic-font/resource-final-*-tests.log`. The native-object Windows
export-definition check passes; it does not establish Windows compilation or
execution. Exception injection verifies ordinary C++ failure transport, not
aborting allocation recovery, leak freedom or a performance benchmark.
No DCTR/LCBS/EBRA authority changed and no new formal-model execution is claimed.
SF-04 physical font visuals, other native acceptance gates and the broad
lifecycle/RAII deferral remain unchanged.

**Active nonhuman checkpoint — Text_Editor minimum interaction completion.**
The maintainer reactivated continuous autonomous roadmap work on 2026-10-01.
[Text Editor](text-editor.md#current-checkpoint) TE-E owns the concrete remaining
wheel, caret-navigation/reveal, and selection interaction gaps identified against
its existing minimum contract. TE-E1's Session continuation and TE-E2 vertical
line/logical-distance wheel input, TE-E3a revision-exhaustion atomicity,
TE-E3b caret focus-authority fencing, TE-E3c preferred vertical x, and TE-E3d
durable staging ownership/quiescent teardown are complete. TE-E3e now adds
atomic Up/Down viewport-edge reveal, and TE-E3f recovers navigation from the
hidden semantic caret within its bounded origin contract. TE-E3g adds exact
Left/Right LF crossing within the first segment. TE-E4a adds the bounded
selected-paragraph renderer, TE-E4b publishes committed-selection geometry, and
TE-E4c atomically extends selection with Shift arrows. Final Linux debug/release
isolated Xvfb `-noreset` runs for TE-E4c pass 115 suites, 990 cases and 6,354
assertions; native renderer raster coverage remains included. The Text Editor
checkpoint preserves earlier default-reset XCB failures. TE-E4d1 supplies the
bounded owner-local pointer authority protocol. TE-E4d2 integrates exact live
capture routing, mandatory retirement, control/DnD provenance and independent
popup cleanup; replacement and nested reset no longer leave the old leaf armed.
Its final Linux debug/release runs pass 116 suites, 1,007 cases and 6,481 assertions.
TE-E4d3a now fixes synchronous focus transition lifetime and reentry; its final
Linux debug/release runs pass 117 suites, 1,014 cases and 6,501 assertions.
TE-E4d3b completes atomic editor focus preparation and off-LCBS delivery.
Final Linux debug/release runs pass 117 suites, 1,039 cases and 6,558 assertions,
with normal process exit; SDK/Theme/ABI/C smoke gates also pass. TE-E4d3c now
reserves exact provider-start ownership and publishes the existing Window hold
before foreign activation. Failed start/compensation retains exact retirement
authority and bounded diagnostics; stale roots cannot reserve or activate moved
targets. Final FreeBSD debug/release tests each pass 117 suites, 1,073 cases and
6,813 assertions, with zero errors/diagnostics and exit 0; test/demo, Theme/SDK,
C ABI/static/shared smoke and shared Ada gates also pass. The detailed roadmap
owns test-seam limits and evidence. Closing epochs cannot be fresh logical
activation. TE-E4d4a now preserves pointer-qualified coordinate-selection
provenance through atomic staging, including a hidden semantic caret.
TE-E4d4b now completes bounded native drag admission: the accepted press
establishes its own anchor before one coalesced endpoint continues through
Caret_Work. Exact publication receipts and atomic empty-check/unlink preserve
authority without retaining a worker for a held button alone.
TE-E4d5 now completes bounded vertical selection auto-scroll through existing
Window deadlines and Caret_Work publication, including continuous-motion
fairness, visible-edge selection and BOF/EOF limits.
Final FreeBSD debug/release runs each pass **117 suites, 1,082 cases and
7,181 assertions**, with the same build/consumer gates passing.
TE-E4 now completes composition-free committed-selection recovery under Session
admission and actual staging-slot pressure. One inline Editor seed and its
original Window owner carry real Session credits and non-stealable existing
staging reservations. The same Window list has an O(1) ready/waiting partition;
exact emitter/cleanup ownership survives cross-Session reparenting.
Native acceptance and immediate stale-overlay suppression are unchanged.
Final FreeBSD debug/release runs each pass **117 suites, 1,091 cases and
7,436 assertions**, with all build/consumer gates passing against matching
recorded native Guiyom/Clair/Cim input manifests.

Bounded active-composition recovery now covers both Session admission and all
ten occupied staging slots. One scalar-only unresolved seed waits for real
capacity, and existing stage ownership captures only exact current composition;
mixed replacement, claim and original-Window lifetime remain bounded. Final
matching-input FreeBSD debug/release canonical `rake test` runs each pass
**117 suites, 1,094 cases and 8,165 assertions**, with all build/consumer and
detached-tray gates passing. [Text Editor](text-editor.md#current-checkpoint)
owns the evidence, test limits and scoped maintainer confirmation of mouse and
keyboard-arrow selection; [System Tray](system-tray.md) owns the earlier
namespace/output-path compatibility results.

Native Shift-click now preserves the existing modifier observation through
mouse producers and qualified Caret_Work/drag admission. Known-active Shift
retains the semantic anchor through press, coalesced motion and auto-scroll;
unavailable facts are not fabricated. The 64-byte button value fits the unchanged
128-byte Event envelope. Final matching-input FreeBSD debug/release canonical
runs each pass **117 suites, 1,097 cases and 8,380 assertions**, with all the
same build/consumer gates passing. The detailed Text Editor checkpoint owns
backend source limits, tests and evidence. Cocoa/Windows changes are source-reviewed;
physical Shift-click and native Wayland/DRM device acceptance are not claimed.

Bounded hidden-origin Left/Right recovery is now complete through the existing
Caret_Work and first-segment exact-offset publisher. UTF-8 neighbor resolution
and target discovery preserve Shift anchors and reject unsupported later-segment
targets, including bounded rejection of a no-LF prefix near 4 TiB. Final canonical
FreeBSD debug/release runs each pass **117 suites, 1,099 cases and 8,694
assertions**, with the same build/consumer gates and matching native input
manifests. [Text Editor](text-editor.md#current-checkpoint) owns evidence and limits.

TE-E3i now completes shared first-segment horizontal translation. Keyboard
reveal publishes placement, viewport, caret and selection together; all rows,
pointer hit testing, composition and native-caret capture use the same transform.
Width and placement qualify delayed work. Final canonical FreeBSD debug/release
runs each pass **117 suites, 1,104 cases and 9,039 assertions**, with the same
build/consumer gates and matching native source manifests.
[Text Editor](text-editor.md#current-checkpoint) owns the contract, evidence and limits.

TE-E3j completes bounded later-segment navigation under the fixed-work and
complete-row contracts. Its provider-geometry follow-on validates zero-width,
negative and Coord-limit cells and repairs skipped caret range-box validation.
TE-E2c now completes bounded horizontal/diagonal wheel input through the
existing wheel owner and atomic per-quantum viewport publisher. Its local
horizontal stop policy does not claim a global document extent.
Final exact-source FreeBSD debug/release canonical regression each passes
117 suites, 1,118 cases and 9,218 assertions; all existing demo, SDK, Theme,
ABI, C/Ada consumer and tray gates also pass with matching source manifests.
[Text Editor](text-editor.md#current-checkpoint) owns exact evidence, bounds
and remaining acceptance limits. TE-E4d5 now also completes bounded horizontal/
diagonal drag selection through the existing deadline, work and atomic publisher.
Final exact-source FreeBSD debug/release canonical runs each pass 117 suites,
1,120 cases and 9,415 assertions, with all the same consumer gates and matching
source manifests. Independent source/test review passes; the detailed checkpoint
owns exact evidence and limits. No additional implementation unit is selected.
Provider/allocation readiness without a demonstrated progress event and
cross-Window pending-node migration remain excluded. No new
Protocol/model, polling loop or generic retry framework is included. Physical
wheel/trackpad acceptance and broad lifecycle/RAII deferrals remain unchanged.

**Native acceptance checkpoint — Cocoa regression repaired; macOS acceptance resumes.**
[Text Input](text-input-contract.md) owns the modifier delivery and native input-context
lifecycle repairs, plus the range/resource test's removal of incidental desktop-focus
dependence. Debug test/demo builds pass; full native regression passes **96/96 suites,
813 cases, 4,298/4,298 assertions**, zero errors/diagnostic failures. DCTR/LCBS/EBRA
source/diff review is complete; no new formal-model execution is claimed. The
maintainer reproduced the remaining source-switch symptom in the terminal, so current
evidence no longer isolates a Guiyom defect. The common symptom remains unresolved;
the separate pure Apple NSTextView IMK diagnostic comparison does not establish its
cause. Initial demo focus is accepted and the public Application package is removed.

Execute one validated, roadmap-synchronized and committed unit at a time:

1. complete [Demo Application](demo-application.md)'s physical mouse/trackpad,
   focus/modal and macOS HiDPI review, with actual device/display evidence;
2. run release regression and bounded repeated native IME/lifetime validation,
   recording the duration and limits rather than implying an unbounded soak;
3. complete macOS [C/Ada SDK](c-api.md) link/export and external-host acceptance;
4. validate the macOS [System Tray](system-tray.md) provider prerequisites and
   then its native consumer; and
5. implement/validate the macOS [Image Button](image-button.md) named-icon slice
   against a concrete native source and its existing unavailable outcome.

Reopen a Guiyom-specific Control+Space repair if distinguishing evidence arrives;
cross-application failure is not complete physical IME acceptance. Independent [SDK/foreign-host acceptance](c-api.md#current-checkpoint) now passes
native Mac Debug/Release C static/shared and Ada shared consumers, the export
boundary, deployment inspection and automated native-close lifecycles. The C
fixture owns its AppKit entry without changing SDK APIs or runtime scheduling;
premature-stop and early-failure cleanup gates also pass. Fifty deployment
fixtures and FreeBSD both-profile 122-suite canonical/consumer gates pass.
The SDK roadmap owns exact evidence and the remaining manual Window/close and
presentation gate. The historical deployment mismatch's cause and any
older-macOS support floor remain unproven.
Existing detailed roadmaps keep their other-platform states. A native acceptance
requiring operator interaction remains pending until that evidence arrives;
independent authorized work continues meanwhile. This activation supersedes older
macOS deferral wording below; it does not establish production backend support.

### 0. Pre-publication compatibility and consistency audit — complete

[Pre-Publication Compatibility And Consistency Audit](pre-publication-compatibility-audit.md)
is complete through PPCA-06. WB-06, the user-activated Clipboard spiral through
CLIP-E, DGA-04, and Guiyom System Tray native adapter acceptance on Linux and
FreeBSD are closed. The maintainer-requested FreeBSD validation spiral is also
complete on the current source: full X11 regression and C/Ada SDK/ABI/native-host
revalidation all pass. The maintainer explicitly reactivated File Dialog work on
2026-09-11. FDLG-03 and FDLG-04 are complete. The smaller 2026-09-12 Theme
follow-up from concrete Button focus/relief feedback was accepted: the focus
boundary encloses the full painted Button footprint and the shared focus color at
that checkpoint was medium blue `#4178B8`. A later 2026-09-12 visual review
moved the shared color to cool gray `#737A82`, which the maintainer judged unusual
but better, and then identified the dashed line style itself as the remaining
visual mismatch. The current reversible Light/Dark candidate keeps `#737A82` and
width 2, replaces focused Widget `Dashed_Round_Rect` emission with a solid
transparent-fill `Round_Rect` border, and moves canonical outward offset from 1
to 2; Button full-footprint focus geometry and relief remain unchanged. The
canonical Light/Dark neutral-control contrast stays above 3:1. Debug/release
direct warning-as-error test/demo builds PASS, and both Xvfb runs reach 96/97
suites and 3,601/3,602 assertions with only the existing `Tests.Thread_Stress`
native-size prerequisite failure. Native review accepts the solid form as the
then-current interim baseline because it was better than the dashed predecessor, while
noting that the remaining outline still looks somewhat visually busy. A future
Theme follow-up may investigate a quieter shadow/depth-based focus treatment, but
that work must preserve visible keyboard focus, contrast, stable geometry,
backend neutrality, and bounded render cost and is not part of this checkpoint.
The solid-ring slice was the committed baseline, and the later Button-only
focus-halo experiment was accepted as the then-current interim Button treatment.
Native review strongly prefers the halo shape and judges the muted sage
`#6A8066` follow-up better than the preceding cool gray, while explicitly
recording remaining visual dissatisfaction for a later Theme review. Button
replaces its solid focus border with two fill-only layers behind the painted
footprint: an outer 40%-alpha band extending to roughly three logical units and
an inner 75%-alpha band extending to roughly one. Their overlap yields about 85%
effective alpha in the inner visible band, keeping canonical Light/Dark `surface`
contrast at approximately 3.18:1 / 3.03:1. Other Widgets retain solid-ring
geometry but use the same sage focus color for semantic consistency.
Debug/release warning-as-error test/demo builds PASS and both Xvfb runs remain
96/97 suites with 3,601/3,602 assertions, with only the existing
`Tests.Thread_Stress` native-size prerequisite failure. Do not generalize the
halo to other Widgets without the later bounded Theme review. At that checkpoint
the focus slice closed and no longer owned the global resume.
The bounded 2026-09-24 focus-visible follow-up now supersedes that Button-only halo
as the current focus presentation. Guiyom separates semantic `is_focused` authority from
Widget-local `focus_visible`: keyboard traversal/programmatic keyboard focus shows one
solid external ring, while left-pointer focus preserves semantic focus without exposing
the keyboard ring. Same-target presentation changes do not synthesize focus handoffs,
and Text_Field/Text_Editor preserve caret/editing/Cim authority. Button_Base owns the
common pointer rule; non-ButtonBase interactive owners use the same policy at their
existing pointer boundary. The focus ring is one transparent-fill solid `Round_Rect`;
no modality manager, global state, DCTR command, EBRA owner, task, queue, or cache was added.
The debug full test graph links warning-as-error and the focus-relevant Xvfb suites pass;
canonical Rake remains blocked by the protected Skia `args.gn` boundary and unrelated
full-run Session/font/stress/XCB failures remain outside this slice. The authorized
2026-09-24 native `rake demo` review confirms the focus-visible behavior and normal
Text_Field/Text_Editor editing. The operator accepts the behavior but finds the current
focus-ring shape somewhat distracting, so ring-only visual refinement is explicitly
deferred to a later bounded Theme polish pass without reopening semantic focus or input
authority. The focus-visible slice is complete and no longer owns the global resume.
FDLG-05
was subsequently reactivated on FreeBSD and is now complete. The
production `Session.Event_Source` recurrence exposed `PROGRAM_ERROR: Guiyom.Widget:
measure requires an Alive widget`, proving a Guiyom Window-retirement/call-lease
race rather than a Clair Event Loop failure. `Window_Registry.retire` now honors
the existing `cleanup_step_is_runnable` gate before issuing logical cleanup, so an
already-issued Window call lease remains valid until its final `release_call` starts
the existing cleanup continuation. The deterministic regression fails before the
repair and passes afterward, and the authorized FreeBSD X11 six-stage fixture ends
in `[SUCCESS]` with no callback-failure diagnostic. Nimf's superficially identical
`CALLBACK_FAILED (-1000005)` was independently explained by a distinct Clair
Systray stand-alone-library elaboration defect and is not evidence for this File
Dialog root cause. Clair fixed that external defect in `e4b01dd` and completed the
FreeBSD static/static-pic SAL packaging follow-up in `4638026`; it is no longer a
Guiyom consumer blocker.
`Menus & Dialogs` was accepted at the 2026-09-07 spiral checkpoint after
retained-snapshot presentation, separator/divider refinement, Menu Bar border containment,
contiguous menu rhythm, Window-bounded popup placement, intrinsic-width demo preview,
distinct Action feedback, and bottom/right natural-size About dismissal were repaired and
validated. A concrete 2026-09-12 screenshot review reopened only the Menu Item
state-fill height: the 32-logical-unit interaction rows stay unchanged while
hover/pressed/disabled rounded fills receive a bounded two-logical-unit vertical inset.
Debug/release direct warning-as-error test/demo builds pass, and Xvfb
`Tests.Theme_Menu_Metrics` passes in both profiles. The maintainer accepts the resulting
height as correct in the native demo. A follow-up review immediately reopens only the paired
Menu Item state-color presentation because hover/open contrast and disabled-row treatment
produce coupled optical contrast and must be judged together. The accepted 32-logical-unit
row and two-unit vertical fill inset stay unchanged. Hover now uses the midpoint of the
existing neutral Normal and Pressed control backgrounds; disabled rows keep the flat menu
surface and de-emphasize only their label. Debug/release direct warning-as-error test/demo
builds pass and Xvfb `Tests.Theme_Menu_Metrics` passes in both profiles; full Xvfb remains
96/97 suites and 3,601/3,602 assertions with only the existing `Tests.Thread_Stress`
native-size prerequisite failure. The maintainer accepts the paired native result on
2026-09-12: the stronger hover/open contrast and flat disabled-row treatment read coherently
together without disturbing the already accepted state-fill height. This paired refinement is
closed and no longer owned the global resume at that checkpoint.
The subsequent focus-color review described above then became the next bounded
visual checkpoint; it is no longer the repository resume owner.
Active-menu sibling hover switching was deliberately deferred at that checkpoint;
the maintainer activated it on 2026-09-18 under the dedicated Menu Interaction
roadmap below.
Post-freeze build maintenance on 2026-09-07 also removes the repeated GPRbuild
stand-alone-library `not in the interface set` warnings without widening the supported
Ada SDK contract. The canonical build project necessarily makes the SAL support closure
build-visible. At that maintenance checkpoint `guiyom.gpr` kept 66 public
`SDK_Interface_Sources` separate from an implementation-only
`SAL_Interface_Closure_Sources` support set. Among later public additions are
`Guiyom.Widget.Tab_View`, `Guiyom.Widget.Dialog`, and now
`Guiyom.Widget.File_Dialog`, `Guiyom.DnD`, and `Guiyom.Widget.Image_Button`; the
current public allowlist is exactly 72 specs and File Dialog private-state dependency
remains only in the SAL support closure.
`rake verify-ada-sdk-interface` enforces disjointness and implementation classification;
shared symbol generation and the external Ada shared-consumer view still use only the
current public SDK specs, and PPCA-B10 must do the same for the eventual public
project/source installation. A 2026-09-19 follow-up found one later closure omission:
the internal `Guiyom.Widget.Window.Presentation` visible spec names
`Guiyom.Widget.Focus.Direction`, while `Guiyom.Widget.Focus` was still correctly
excluded from the supported Ada SDK but had not been added to the SAL support set.
`guiyom-widget-focus.ads` is now build-visible only through
`SAL_Interface_Closure_Sources`, and the verifier additionally rejects any normal
Guiyom dependency visible from a SAL closure spec that is absent from both the SDK and
SAL sets. A negative verifier check that temporarily removes the Focus entry from
both exact lists rejects the `Window.Presentation -> Widget.Focus` omission. Direct
canonical GPR debug/release builds complete through `libguiyom.a` with the former
interface-set warning absent. This bounded build-maintenance slice is closed and does
not change the global resume point.
Debug/release `rake test-build`, `rake demo-build`, static/shared
`rake c-smoke`, `rake verify-c-api-abi`, `rake ada-shared-smoke`, and
`rake systray-test` pass with the former GPRbuild warning absent. An authorized FreeBSD
15.1 `rake demo` recheck on 2026-09-07 also confirms that the same SAL interface-set
warning block is absent on the native target. This build-maintenance slice is therefore
closed. At that checkpoint the next DGA point was `Theme Review`.
Theme Review pre-native inspection has now repaired three bounded Widget-state gaps without
changing the accepted presets: Toggle_Base publishes focus state for Check_Box/Radio_Button/
Switch, Expander gains visible focus plus Space/Enter and transient-state cleanup, and an
expanded Combo_Box retains its focus ring while it still owns focus. Deterministic scale-2
coverage confirms the inherited scale reaches Expander while Widget geometry remains logical.
The new Theme interaction suite passes in both the restricted runner and Xvfb. The
authorized operator reports that the current Theme Review presentation is still not
acceptable, but explicitly defers that checkpoint without acceptance on 2026-09-07. The
pending Theme checklist remains recorded in the detailed demo roadmap; the global resume
point advances by operator decision to DGA-04 `Framework` native review.
Guiyom has never been externally released, so source
or ABI backward compatibility is not a constraint: obsolete aliases, tombstone APIs,
legacy signatures, package placements, and library identities are removed rather than
preserved solely for compatibility. PPCA-06A is complete: the unreleased Actions
destroy alias, raw Widget lock/unlock stubs, unused Widget physical-conversion wrapper,
no-op C run symbol, and compatibility Display Factory destroy wrappers are removed.
Maintained provider tests use the explicit two-phase release protocol; warning-as-error
test build, C ABI verification, and static/shared C smoke are clean aside from the known
Sonbal XCB authorization boundary during native unit execution. PPCA-06B1 also
completed the Scroll terminology correction: public geometry now uses `content_extent`
and exposes a distinct derived `get_max_offset`; test/demo builds pass and Scroll
contract regression is clean. PPCA-06B2 is also complete: C event IDs are fixed signed
32-bit values with explicit numeric identities, the unreleased inert Sync_Barrier slot
was removed, Ada/C decoding is explicit, and C ABI/smoke verification passes. PPCA-06B3
is complete as well: Widget and Expander C adoption now return status plus an explicit
transfer bit that survives post-adoption failure, with deterministic injected-failure
coverage. PPCA-06C1 is complete too: Radio_Button overrides direct checked-state
mutation, activation reuses the same path, peer selection is cleared before publishing
the new checked state, and C Toggle_Base dispatch is regression-covered. PPCA-06C2a
also seals Radio_Button Group as a non-polymorphic invariant owner, removes
its derived test seam, serializes selection/membership authority, and rejects moving a
checked button between groups; warning-as-error build, C ABI verification, C smoke, and
the Radio lifecycle regression pass. PPCA-06C2b completes PPCA-A07 by sealing
`Actions.Action` and `Menus.Menu_Model` as non-polymorphic limited private invariant
owners with specific access types. Maintained callers now use explicit package
operations rather than dispatch-capable prefixed calls. Warning-as-error test/demo
builds, detached systray tests, C ABI verification, and static/shared C smoke pass; the
local full runner reaches 67/88 suites, 491 cases, and 2,519/2,519 passing assertions,
with only the 21 known Sonbal XCB environment errors. PPCA-06C3 closes PPCA-A11: Menu
View and Menu Bar presentation now own retained immutable Menu snapshots, callbacks use
stable snapshot positions instead of borrowed model/action pointers, and Context Menu
uses an explicit caller-owned Attachment that retains its target and snapshot until
detach. Deterministic lifetime coverage destroys source models before exercising all
three presentation paths. Warning-as-error test/demo builds, detached systray tests, C
ABI verification, and static/shared C smoke pass; the restricted runner now reaches
68/89 suites, 495 cases, and 2,532/2,532 passing assertions with only the same 21 XCB
environment errors. PPCA-06C4 also closes PPCA-A08: Box orientation is now an
abstract read-only type semantic, Row is permanently horizontal, Column permanently
vertical, and the unreleased mutation API is removed. Test/demo builds and C ABI/smoke
verification pass; the restricted runner reaches 68/89 suites, 496 cases, and
2,533/2,533 assertions with only the same 21 XCB environment errors. PPCA-06C5 closes
PPCA-A10 without preserving the unreleased lifecycle shape: Display startup/shutdown
are non-overridable framework entrypoints, backends implement explicit startup/shutdown
hooks, common Resource-Pool teardown is mandatory and idempotent per startup epoch, and
backend completion is published only after common teardown succeeds. Windows keeps its
backend-thread-affine common phase through a private idempotent helper; Wayland can no
longer omit common teardown. Test/demo builds, detached systray tests, C ABI verification,
and static/shared C smoke pass; the restricted runner reaches 68/89 suites, 497 cases,
and 2,536/2,536 assertions with only the same 21 XCB environment errors. No Windows
cross compiler is present in the current local environment, so that body change is not
claimed as newly cross-compiled. PPCA-06C6 closes PPCA-A06: ordinary Widget tree,
listener, invalidation, visibility, scale, command-routing, and state operations are now
non-virtual class-wide entrypoints; Window terminates those paths through a private
`Root_Endpoint` role, Button_Base/List_View use explicit transient-input hooks, and Grid
uses a private preflight hook so rejected generic attachment cannot partially reparent a
child. Derived test-only invariant interception was migrated to a private root endpoint
probe rather than retained as public subclass authority. Test/demo builds, detached
systray tests, Theme boundary verification, C ABI verification, and static/shared C
smoke pass; the restricted runner reaches 68/89 suites, 497 executed cases, and
2,535/2,535 assertions with only the same 21 XCB environment errors. PPCA-06C7 then
closes PPCA-A02 and the Session portion of PPCA-A04: the visible `Guiyom.Session` API is
now limited to host lifecycle/diagnostics/event-loop/user-data contracts, while registry
leases/callbacks, Display access, command/render/event-queue work, and Widget reclamation
flow through the repository-internal `Guiyom.Session.Widget_Bridge` to the same existing
owners. Implementation-only Session dependencies are private context dependencies.
Test/demo builds, detached systray tests, Theme boundary verification, C ABI verification,
and static/shared C smoke pass; the restricted runner remains 68/89 suites, 497 cases,
and 2,535/2,535 passing assertions with only the same 21 XCB environment errors. The
PPCA-06D1a then moves application-facing native Window client limits and optional
observed client size into canonical root `Guiyom` value types; `Guiyom.Widget.Window` no
longer exposes `Guiyom.Protocol.Window_Control` in those signatures, while the protocol
retains subtype views for its revision/commit machinery. Test/demo builds, C ABI
verification, and static/shared C smoke pass; the restricted runner remains 68/89 suites,
497 cases, and 2,535/2,535 passing assertions with only the known 21 XCB environment
errors. PPCA-06D1b then moves overlay IDs, popup publication revisions/state, the
post-publication failure exception, overlay mutation, and conditional popup retirement
from the application-facing Window facade into the repository-internal
`Guiyom.Widget.Window.Presentation` child. Combo_Box/menu controls retain the same Window
registry and implementation authority without a parallel owner. PPCA-06D1c then closes
the remaining application/protocol signature leak by moving the immutable Window surface
observation value and its revision scalar types to the neutral `Guiyom` root;
`Guiyom.Events` no longer depends on `Guiyom.Protocol.Window_Control`, while the protocol
keeps subtype views and the same validation/commit authority. Test/demo builds, detached
systray tests, Theme boundary verification, C ABI verification, and static/shared C smoke
pass; the restricted runner remains 68/89 suites, 497 cases, and 2,535/2,535 passing
assertions with only the known 21 XCB environment errors. PPCA-A04 is complete.
PPCA-06D2 then freezes a 66-spec first-release Ada source allowlist in `guiyom.gpr`,
enforces it through `rake verify-ada-sdk-interface`, keeps implementation-only private
context dependencies outside that surface, and introduces neutral `Guiyom.Window_Control`
values so supported Display/Renderer/backend contracts do not require the internal
transition protocol. PPCA-06D3 resolves PPCA-A03 by replacing the duplicate Ada-core /
C-SDK artifacts with one canonical standalone `libguiyom`: `guiyom.gpr` now composes
`Guiyom_Objects` plus `Guiyom_C_Runtime`, its actual GPR interface closure consumes the
66-spec Ada allowlist plus only the C ABI/bootstrap/target callback artifact roots, and
`rake c-static` / `c-shared` build that same ordinary `build/lib` artifact. The duplicate
`guiyom_c_library.gpr` is removed. Internal white-box tests are now the independent
`Guiyom_Tests` / `guiyom_tests.gpr` project over `Guiyom_Objects`, avoiding duplicate
standalone-library objects while preserving direct implementation coverage. Warning-as-
error test/demo builds, detached systray tests, Theme/C ABI verification, static/shared
C smoke, and the C host build fixture pass; the restricted runner remains 68/89 suites,
497 cases, and 2,535/2,535
passing assertions with only the known 21 XCB authorization errors. PPCA-A01, PPCA-A03,
PPCA-A04, and PPCA-A05 are complete. PPCA-06D4 closes PPCA-A15 / PPCA-A16: Linux/FreeBSD
shared builds derive a restricted dynamic export allowlist from the current compiler's
66 Ada SDK interface objects plus the then-current 57-symbol C manifest. The measured
Linux dynamic table contracts from 9,356 to 8,833 definitions; that measured C
namespace is exactly 57/57, internal DRM callback/`guiyom_E` exports are local, and
measured `skia*` exports
are zero. Ada exports remain compiler-dependent linkage rather than a stable binary ABI.
The first public ELF shared ABI identity is `libguiyom.so.0`; ABI verification checks
the SONAME, full export table, and linker-name symlink, while `rake ada-shared-smoke`
proves an externally-built 66-spec Ada consumer has `DT_NEEDED=libguiyom.so.0` and runs
through explicit bootstrap/finalization. Debug and release warning-as-error test builds,
ABI verification, static/shared C smoke, and Ada shared-consumer smoke pass; debug demo
build, detached systray tests, Theme verification, and the C host fixture build also pass.
The release pass additionally removed two optimizer-only backend warnings by moving the
Wayland null guard before `Task_Data` dereference and storing the XCB watch handler as a
typed `IO_Handler_Access` rather than round-tripping it through `System.Address`. The
restricted runner remains 89 suites / 497 cases / 2,535 passing assertions plus the 21
known Sonbal XCB authorization errors, while the rebuilt Xvfb run is 88/89 with only the
known `Tests.Thread_Stress` native-size prerequisite failure. Linux/FreeBSD relocatable
GPR builds also fail closed when the generated symbol file is omitted, so the restricted
boundary cannot silently fall back to GPRbuild's broader automatic closure. The mandatory
A-class PPCA correction set is complete. PPCA-B10 remains a bounded install/discovery
decision for actual packaging,
not a reason to keep this audit as the active development gate.
The audit covers publication-sensitive repository/install layout, package hierarchy,
OOP and Widget hierarchy, extension principles, API naming/signatures, Ada/C
correspondence, and behavioral/terminology consistency.

The DGA-04 List View focus/key and Menus & Dialogs checkpoints were accepted on
2026-09-07. Theme Review was later explicitly deferred without acceptance; the current
DGA-04 native point is Framework. Neither PPCA nor WCNA converts that Theme deferral
into acceptance.

### 0a. Tab View — initial development complete; UI refinement deferred

[Tab View](tab-view.md) completed TV-A through the initial TV-D spiral on 2026-09-07.
The Widget owns ordered page/title state with explicit unattached admission/detach,
selected-page-only subtree work, exact-owner Typography resources, existing-role Theme
rendering, bounded horizontal header overflow, and focus repair through the existing
Window Focus authority rather than a parallel registry.

The gallery exposes a real twelve-tab consumer with focusable content, semantic
selection status, First/Last, title replacement, and Dynamic Tail add/detach.
Debug/release warning-as-error test builds, demo build, Ada SDK/Theme checks,
static/shared C smoke and ABI verification, external Ada shared-consumer smoke, and
systray tests pass. The restricted runner is 91 suites / 517 cases / 2,651 passing
assertions plus only the known 21 XCB environment errors. Xvfb is 90/91 suites / 629
cases / 3,332 of 3,333 assertions, with only the existing `Tests.Thread_Stress`
native-size prerequisite failure. The operator confirms the native Tab View behaves as
intended. Remaining UI/presentation quality work is explicitly deferred and is not
recorded as final visual acceptance. WB-06 native acceptance is now complete, so
DGA-04 `Framework` remains the demo return point; the user-activated Clipboard
spiral now owns the global execution point. Theme Review remains deferred without
acceptance.

### 0b. Wayland native size-control parity — complete

[Wayland Backend](wayland-backend.md) WB-06 was reactivated by the 2026-09-07
Debian GNOME Wayland `rake demo` failure at `Window.set_size_limits`. Wayland now
keeps ordinary exact client-size request unsupported but advertises size
limits/resizable policy, maps them to xdg-shell min/max hints with
client-versus-CSD geometry conversion, and common size-control delivery honors
capability bits independently. Debug/release, demo, SDK/ABI, C static/shared, Ada
shared-consumer, systray, targeted Wayland, restricted, and Xvfb gates are at the
recorded stable baseline. On 2026-09-08 the authorized operator reports the
previously specified Debian GNOME Wayland native WB-06 acceptance run complete
and passing. WB-06 is closed. DGA-04 `Framework` remains the demo return point;
Theme Review and Tab_View UI refinement remain deferred.

### 0c. Clipboard — CLIP-E complete

[Clipboard](clipboard.md) CLIP-A through CLIP-E are complete. XCB and Wayland production
plain-text backends are implemented, and `Guiyom.Clipboard` is the minimal Ada public
surface over an explicit Session owner. The authorized Debian GNOME Wayland run after the
public-facade migration at `e4d6d4b` reached final `[SUCCESS]` through all six stages and
three repeated lifecycle iterations.

CLIP-E then found and repaired three pre-publication boundary defects. First, XCB/Wayland
Clipboard wakeup failure was log-only after Session work had already been accepted; it now
uses the existing sticky Display terminal-failure and Session recovery path, preserving
pending work without a new Clipboard retry mechanism. Second, public Clipboard text is now
explicitly well-formed UTF-8: malformed application input is rejected and malformed native
text terminates as external failure. Third, public `Request_Id` is now an opaque
Session-bound token rather than the internal numeric sequence; wrong-owner and stale-
initialization cancellation is rejected, and the internal 64-bit identity space fails
closed on exhaustion instead of wrapping into ABA reuse.

Deterministic CLIP-E coverage adds backend-wakeup fault injection, Session FIFO saturation,
Display-recovery completion preservation, malformed UTF-8 rejection, cross-Session token
isolation, stale token rejection after reinitialize, and identity-exhaustion behavior.
No-display passes 2,829/2,829 assertions in the executable suites; its 22 errors remain the
known Sonbal XCB/display environment boundary. Xvfb passes `Tests.Clipboard`,
`Tests.Wayland_Contracts`, and `Tests.Xcb_Clipboard`; the sole full-run failure is the
pre-existing `Tests.Thread_Stress` native-size prerequisite at 3,542/3,543 assertions and
zero errors. Debug/release warning-as-error test and Wayland fixture builds, SDK-interface
verification, baseline Ada shared smoke, and C ABI verification pass. A Windows cross-build
attempt is environment-blocked before compilation because the current shell lacks the
required Skia Windows VC/SDK/Clang variables.

The audit also confirmed a deferred PPCA-B10 packaging constraint: a direct build-tree
source import of a public child such as `Guiyom.Clipboard` requires private/support
compiler dependencies of `Guiyom.Session` and Clair. Do not widen the supported Ada SDK to
paper over that; PPCA-B10 owns the eventual install source/ALI/dependency layout.

The authorized Debian GNOME Wayland current-source rerun after `4ace236` passes all six
operator stages and all three repeated Runtime/Session lifecycle iterations, ending with
`Result: [SUCCESS] Native Wayland Clipboard acceptance passed.` CLIP-E is complete and no
Clipboard acceptance gate remains. DGA-04 and the Guiyom Linux System Tray native
adapter acceptance are also closed. The maintainer has temporarily activated FreeBSD
validation, beginning with the now-unblocked Guiyom System Tray native adapter acceptance.
Do not expand the Clipboard C ABI without a concrete C consumer.

### 1. Comprehensive demo application — DGA-04 complete; navigation refresh active

A 2026-09-24 maintainer-requested post-DGA-04 visual slice is active because the flat
left page list does not expose the available Widgets clearly enough. The demo now uses a
Qt-Designer-inspired, scrollable category palette built only from existing Guiyom
Expander/Column/Scroll/Button controls and routes concrete Widget names to the existing
category pages. A 2026-09-25 native screenshot follow-up found that this new palette could
collapse to near-zero width. Contract/source review classifies that as demo composition,
not a production Box/Scroll defect: the Scroll_Viewport viewport intentionally has zero
intrinsic minimum and the demo had given its shell grow weight 1 with no horizontal size
policy. The shell now carries a 224-unit minimum and 240-unit preferred horizontal policy
with default zero grow, while the content Stack remains the horizontal surplus consumer.
No production toolkit API or navigation authority changed. Canonical debug `rake
demo-build` passes with the current build-owned Skia layout and a five-second Xvfb startup
smoke stays alive until timeout. A subsequent native screenshot accepted the repaired
palette width but exposed a shared Expander presentation issue: the existing two-Line
disclosure chevron was semantically correct and already centered over the full header,
but its 12-unit/2-unit-stroke form read too much like a heavy `>` glyph. The shared
Expander now preserves the Theme indicator slot and all layout/hit geometry while using
a 10-unit/1-unit-stroke chevron. Multiline regression coverage fixes full-header
vertical centering, with no new Theme/API/DCTR/LCBS/EBRA surface and the same constant two
render commands. The subsequent hover follow-up keeps the disclosure foreground on
`text_muted` across Normal/Hovered and leaves pointer hover to the rounded
`control_bg(Hovered)` header surface; Pressed/Disabled foreground semantics remain
unchanged. This adds no Theme/API/DCTR/LCBS/EBRA surface and intentionally leaves the separate
integer-coordinate chevron-symmetry question unresolved. Canonical debug test/demo
builds pass. In the current Xvfb run `Tests.Theme_Interaction_States` passes with the
stable-hover assertion; the three unrelated suite failures are two XCB connection
errors plus the existing `Tests.Thread_Stress` native-size prerequisite. Native demo
review subsequently rejects the current hover appearance visually, so that treatment is
explicitly deferred to a later bounded Light/Dark visual-polish pass rather than being
iterated further now. The separately identified chevron-symmetry question remains
deferred as well; density/category styling remains later bounded polish.

[Demo Application Roadmap](demo-application.md) records the completed DGA-01 through
DGA-04 acceptance checkpoint. Flow reflow is accepted. The
scale-2 logical 800x600 Images review exposed a stale width-sensitive measurement:
Flow had been measured at a broader grow-parent maximum and then arranged at a
narrower final allocation, collapsing the third row rather than creating real
vertical overflow. The approved project-architecture repair set is stable.

The vertical-only Scroll_Viewport policy now performs a bounded corrective remeasure
when its actual constrained allocation is narrower than its child-measure maximum.
Deterministic routing/remeasure coverage and Images-page adoption are complete.
Authorized FreeBSD scale-2 review at physical 1600x1200 / logical 800x600 now
accepts the corrected 2+1 Images layout: the complete Aspect Fill image is visible,
there is no horizontal drift, and the content fits the viewport, so no visible
Scroll_Bar or wheel movement is expected at that size. The Basics & Text page also
passes visual composition/text-fit review at the same logical minimum. Semantic
Button behavior, direct text entry, focus handoff, and Korean IME composition/commit
are accepted. The former pointer-transparent Button sample has now been replaced by
a real Disabled Button backed by the common Widget enabled contract; deterministic
input/focus/Theme coverage passes. Its accepted visual treatment removes Button
relief and lowers text/border contrast toward the Disabled background without
hatching; the authorized 2026-09-12 native recheck finds the disabled state
immediately legible. The current Cim
libhangul sample was selected explicitly for the native check, and composition
target handoff between both Text Fields completed without retargeting. Basics &
Text is therefore closed. Progress & Scroll now passes its 800x600 composition,
progress controls, horizontal drag, and vertical wheel/thumb interaction checks.
Its apparent `50`-position discrepancy was a demo-action mismatch: with viewport
20 and content extent 100, the legal offset range is 0..80, so offset 50 is not the
midpoint. The action now derives the midpoint from one coherent Scroll snapshot.
The authorized native recheck confirms that the corrected action centers the thumb,
so Progress & Scroll is closed. List View now passes its 800x600 composition,
pointer selection, wheel/thumb travel, and 10,000-row virtualization checks. Native
review exposed missing pointer-to-keyboard focus handoff: a clicked row selected,
but Up/Down/Home/End had no Window focus target. The focused List_View path is now
repaired with owning-Window focus request, explicit focus state, and a Theme focus
boundary; Combo_Box popup List_View remains deliberately non-focusable so its owner
retains popup authority. Deterministic regression covers pointer selection, focus,
focus-boundary rendering, and all four navigation keys. Authorized native recheck on
2026-09-07 confirms the outer focus boundary, Up/Down selection movement, End auto-
scroll to `Virtual Item # 10000`, and Home auto-scroll back to `Virtual Item # 1`.
List View is closed for DGA-04. Additional non-blocking bugs observed during the run
are intentionally deferred to later native review and do not reopen this completed
gate. Menus & Dialogs is also closed at the 2026-09-07 spiral checkpoint after its bounded
presentation repair. Theme Review remains explicitly deferred by operator decision.
WB-06 native acceptance is complete.

The Clipboard spiral through CLIP-E is complete. The authorized 2026-09-11 Framework
follow-ups now also accept DGA-04 at the current checkpoint: diagnostics refresh is observable,
real Action execution increments correctly, retained Menu snapshot contents are identifiable,
tray Show/Update/menu/Hide feedback is semantic, and the page plus shortened Button labels remain
usable at the 640x480 minimum. Further typography/layout polish is deliberately deferred rather
than kept as an acceptance blocker. DGA-04 closure advanced the then-current resume point to the
dedicated System Tray native adapter acceptance below; that gate is now complete as recorded in
the next section.

### 2. System tray / status indicator — Linux/FreeBSD native acceptance complete

[System Tray Roadmap](system-tray.md) records completed Guiyom adapter acceptance on
both maintained Unix targets. The authorized Debian GNOME and FreeBSD native runs on
2026-09-11 each complete the same `rake systray-acceptance` path through Action-driven
live presentation update, reentrant full-menu replacement, retained nested Action
dispatch, hide/reattach without adapter-state replacement, and guarded Quit after every
required callback, ending with final `[SUCCESS]`. No Linux/FreeBSD systray gate remains.

### 2a. File Dialog — FDLG-05 complete

[File Dialog](file-dialog.md) is complete through FDLG-05. Earlier FreeBSD X11
runs twice observed a production-`Session.Event_Source` `CALLBACK_FAILED
(-1000005)` around Stage-3 Save completion. Linux/Xvfb stress and stale-input/focus
regressions narrowed but did not reproduce it. On 2026-09-13 an authorized FreeBSD
X11 run finally captured the originating exception and traceback: Guiyom dispatched
a frame to a Window whose Widget lifecycle had already left `Alive`, reaching
`Window.on_paint` -> `resolve_pending_layout` -> `Widget.measure`.

The lifetime defect was in `Window_Registry.retire`. It published the Registry
entry as `Retiring` but immediately issued logical cleanup even when
`active_call_count > 0`, bypassing the Registry's existing rule that an admitted
Window call lease protects the operation until release. The existing
`release_call` path already owned direct cleanup after the last lease. The repair
therefore only makes `retire` honor `cleanup_step_is_runnable` before issuing a
claim; no new lock, queue, retry owner, lifecycle state, global state, or public API
was added. A deterministic Reference Runtime regression holds a Window call lease
across destroy: it observes the lifecycle incorrectly leave `Alive` before the fix
and verifies that it remains `Alive` until lease release afterward.

FreeBSD debug and release warning-as-error test builds pass. No-display runs now
execute 97 suites / 571 cases / 2,889 assertions with 2,889/2,889 assertions
passing; the unchanged 22 suite errors are only the Sonbal XCB/display authorization
boundary. The repaired debug native acceptance then completed all six FreeBSD X11
stages through the production Event Source, including operator retry paths, Save
replacement, delayed listing with single-click selection, File Dialog title-bar
Close, missing-directory feedback, and three repeated lifecycle cycles. It ended
with `[SUCCESS]` and no callback-failure diagnostic. The temporary completion-kind
print used to disambiguate the Stage-4 close action was removed after confirming
that title-bar Close publishes `Cancelled`. Ordinary visual/interaction use remains
in `guiyom-demo`; the standalone fixture remains useful for special worker
saturation and lifecycle regression orchestration, but no FDLG acceptance gate is
open.

### 2b. Tooltip — TT-03 complete; visual polish deferred

[Tooltip Roadmap](tooltip.md) records the TT-03 acceptance slice. TT-01 and TT-02
remain complete. TT-03 automated work, current Linux dependency/C-ABI closure,
authenticated Linux/FreeBSD unit-test acceptance, and corrected native Theme-demo
interaction acceptance are complete. TT-03 repaired short-Window
complete-content suppression,
moved null admission before source dereference, and closed a hot-path gap: Widget
Tooltip state now publishes a private monotonic semantic revision so unchanged
same-source motion returns in O(1) before copying the bounded text or rebuilding
presentation. The scale/stress suite covers exact 1,024-byte and malformed UTF-8
behavior, zero/narrow/short Windows, localized/bidirectional/fallback-font text,
Light/Dark, all canonical 100/125/150/175/200 percent scales, 2,048 dormant
Tooltip-bearing Widgets, 100,000 no-op motions, another 100,000 mixed
replace/retire/reactivate operations, and 20,000 concurrent mutations against
20,000 routing cycles delivered through the Session event queue. One private
view/overlay and bounded retain ownership are preserved without deadlock or stale
text.

The 2026-09-14 authenticated Debian run, corroborated by the maintainer's FreeBSD
X11 reproduction, exposed stale post-retirement expectations in
`Tests.Theme_Window` and `Tests.Window_Control_Races` plus a Tooltip XCB fixture
that wrote backend-owned `Event_Staging` from the test task. The lifecycle tests
now follow the 2026-09-13 call-lease contract and durable pending terminal-destroy
authority. `Tests.Tooltip_Xcb` now sends scale-aware synthetic pointer work through
the existing Session -> Display command boundary, primes the production XCB
Configure/Surface-observation path only when a real observation is absent, and
separates completed layout work from overlay-transparency geometry. No new queue,
manager, public API, or production mutation authority was added. The target XCB
fixture passes 100/100 consecutive Xvfb runs; `Tests.Session` separately passes
20/20 same-process repeats (500 cases, 1,480/1,480 assertions). Debug and release
warning-as-error test builds pass. Clean full Xvfb runs in both profiles reach
**104/105 suites, 769 cases, and 3,965/3,966 assertions**, with zero diagnostics
failures and only the pre-existing `Tests.Thread_Stress` native-size prerequisite
failing. `Tests.Theme_Window`, `Tests.Tooltip_Xcb`, and
`Tests.Window_Control_Races` pass in both profiles. The authenticated real-session
reruns now close the remaining unit-test gate: Linux Wayland passes **105/105
suites, 770 cases, 3,972/3,972 assertions**, while FreeBSD passes **105/105 suites,
769 cases, 3,970/3,970 assertions**; both report zero errors, diagnostics failures,
or other failures. Native Theme-demo review confirmed the keyboard-focus Tooltip on
`Focus this Text Field`, but the original four-button row made the pointer cases
ambiguous: `Tooltip Target` was not discoverable and hovering the visible disabled
label did not present a Tooltip. Review showed the row can be force-compressed while
Button labels retain preferred width, allowing visible text to extend outside the
actual hit rectangle. The demo now uses a dedicated two-button Tooltip QA row with
`Tooltip Target` and `Disabled Tooltip`. The corrected native rerun confirmed Tooltip
presentation on both dedicated pointer targets; the previously confirmed
`Focus this Text Field` keyboard-focus path also remains functional. The maintainer
accepted the feature as functionally usable while explicitly deferring color, shape,
and related appearance refinement to a later non-blocking visual-polish pass.

The 2026-09-14 authenticated Debian GNOME Wayland build pass closes the Linux
dependency side of TT-03: debug/release warning-as-error `test-build` and
`demo-build` pass, and debug `verify-c-api-abi` links relocatable `libguiyom.so`
with `-Wl,-z,defs`. The run exposed one Guiyom build-orchestration gap after Clair
made generated `clair-config.h` part of its core SAL interface. Guiyom now ensures
that missing native header through Clair's canonical `generate-config` task while
leaving cross-target generation explicit. An overlapping destructive Clair
artifact-transaction test initially removed the generated target directory; the
clean rerun after that independent test completed passed, so this was external
artifact concurrency rather than a Guiyom runtime failure. The previously recorded
FreeBSD `environ` shared-link issue remains separately owned by Clair and is not
hidden by weakening Guiyom's link policy. The Linux Wayland and FreeBSD 105/105
unit-test reruns remain complete. The corrected Theme-demo pointer QA row now also
passes in the maintained native desktop session, so TT-03 is complete. Tooltip visual
polish remains a non-blocking backlog item and must not introduce parallel ownership,
input, presentation, or native-surface machinery. The current Text Editor TE-D is
fully complete. On 2026-09-14 the maintainer ran the maintained
Linux/FreeBSD operator fixture directly in the authenticated FreeBSD X11/XCB session. A real
backend-delivered click reached deliberately paused Session caret work while UI dispatch
remained responsive; after resume, the operator confirmed visible caret publication and the
fixture exited successfully. That TE-D checkpoint required no additional local work before
the then-external TE-PC1 Cim 3 handoff. The handoff completed at `5cf336e` on 2026-09-22,
and the maintainer explicitly activated the remaining Guiyom-local TE-PC1 integration.
That integration completed on 2026-09-24. A bounded Tooltip regression repair was
temporarily reactivated after a 2026-09-24 authenticated X11 full run exposed
`Tests.Tooltip_Xcb` republishing a Tooltip after native button press. Pointer activation
correctly acquired semantic focus with `focus_visible = False`, but the focus-Tooltip
eligibility still matched only `Focus.Context`; the following native Window `Focus_In`
could therefore treat pointer focus as keyboard focus and republish the Tooltip that the
press had just retired. Focus Tooltip publication now requires both the exact semantic
focus target and `focus_visible = True`, with deterministic same-target pointer-hidden /
keyboard-visible coverage and no modality registry or backend special case. Full debug
Xvfb executes **112 suites / 927 cases / 4,809 assertions**, with **111 suites and 4,808
assertions passing**; Tooltip Presentation, Scale Stress, and XCB all pass, and only the
existing Xvfb `Thread_Stress` native-size prerequisite fails. The maintainer then reran
the current debug unit-test binary in the authenticated native X11 session and obtained
**112/112 suites, 927 cases, and 4,813/4,813 assertions passing**, with zero failures,
errors, or diagnostics failures. The bounded native regression gate is therefore closed.
**Exact global resume:** no Tooltip correctness or evidence gate remains active, and
visual polish stays explicitly deferred. Select the next work unit from an existing
roadmap or a newly reproduced concrete defect or consumer requirement.

### 2c. Scroll Bar — repeat repair complete; native review gates remain

[Scroll Bar Redesign](scroll-bar.md) retains the completed SB-01 through SB-05
ownership, interaction, and visual-consistency work. SB-06 established the traditional
interaction contract: arrow press moves one line immediately, track press moves one page
immediately, then the same captured region repeats after **400 ms** at **50 ms**
intervals. Thumb drag never repeats. The completed repeat-stall repair replaced
its original scheduling architecture; the detailed roadmap retains the evidence.

SB-06 originally reused the Session frame-like temporal pulse. The completed repeat-stall
repair supersedes that architecture: ScrollBar publishes absolute 400 ms / 50 ms
Window-local semantic deadlines to one lazy Session scheduler, and due work enters the
generation-checked targeted side channel rather than ordinary FIFO/global
`UI_Update_Tick`. LCBS still owns repeat state and releases LCBS before touching the
separately owned Scroll Context. Late deadlines coalesce to one action; eligibility
loss stops renewal; scheduler rejection preserves the already-committed immediate
action and retires optional continuation.

Animation now shares the same Window-targeted scheduler with independent elapsed-time
semantics. The scheduler uses one fixed 1,024-slot min-heap, not a task/timer per
Widget or purpose. The legacy Session pulse task has been removed completely, and
global `UI_Update_Tick` now retains only visual/paint responsibility until Slice 4.

Current Slice 3 validation keeps the 10,000-repeat ownership/work bound and passes the
expanded Scroll and Expander coverage. Full debug Xvfb executes **109 suites / 863
cases / 4,464 assertions**; totals are **107/109 suites, 4,463/4,464 assertions**,
with only the unrelated Theme Button geometry and native-size Thread_Stress baseline
failures. A 40-cycle real-time cadence run passes **1,001/1,001 assertions** with 840
sustained intervals, p99 55.982 ms and maximum 58.008 ms, all <=60 ms. Debug core/demo,
Skia, Theme/API/diff gates pass. The complete release test graph compiles
warning-as-error; release linking/native execution remains unavailable because local
release Skia/DRM artifacts are absent, and no third-party state is changed to bypass
that environment state.

Native review accepts the SB-06 interaction semantics but found a rare mid-stream
hesitation during otherwise steady held-arrow repeat. That timing-quality defect now
has its own durable roadmap:
[Scroll Bar Arrow Repeat Stall Investigation](scroll-bar-arrow-repeat-stall.md).
It intentionally chooses no fix in advance: automate observation first, establish a
baseline, form and falsify one evidence-backed hypothesis at a time, prove root cause,
and only then design the minimum principled repair.

Automated Phase A/B observation reproduces the cadence tail without human input, but H3
now proves that the Sonbal execution environment itself can produce >100 ms pauses in
a minimal Ada heartbeat process with no initialized Guiyom/Clair runtime (286.078 ms
maximum in the recorded control). That environmental tail cannot be used alone as
root-cause proof for the native Scroll_Bar symptom.

The exhaustive `UI_Update_Tick` audit and deterministic H4 regression now prove a
Guiyom-internal structural defect: a successfully queued visual tick can bury an
already-due held-control repeat behind the complete older FIFO backlog, while full
saturation takes the fallback path and services the same repeat on the second Session
opportunity. The generic tick also fans temporal work across every live Window.

Phase E Slices 1-5 are complete. The deadline scheduler is a fixed 1,024-slot binary
min-heap with O(log N) update/removal and O(1) next-deadline observation. Animation and
ScrollBar repeat own their LCBS deadlines, and ordinary Window paint is a separate
generation-checked Session-targeted obligation.

Targeted due/visual work uses fixed O(1) per-kind FIFOs with a combined 2,048-node
bound and bounded fairness against ordinary FIFO work. Exact visual dispatch takes one
Window Registry lease and never scans unrelated Z order. Renderer handoff recovery
returns the exact generated `Window_Handle`, which Session resolves through Display
back to the corresponding Window identity without teaching EBRA logical identity.

Slice 5 removes `UI_Update_Tick` from the internal event model and public Ada/C
surface. Maintenance and bootstrap are signal-only Session opportunities. Actual
`Input_Reset` remains Session-wide semantic work but changed widgets publish their own
Window repaint. DCTR snapshot retry retains one Session-local pending bit and is retried
only after the existing Command Channel reports the exact consumer capacity-return
edge; exceptional post-reconnect restoration stays with the existing single recovery
task until it can hand off to that edge.

The post-Slice-5 full debug Xvfb run executes 109 suites / 861 cases / 4,463 assertions;
the changed Scroll, Session/Event Source, Renderer, recovery, shutdown, stress and
Window-control boundaries pass. The only two suite failures remain the unrelated Theme
Button render-geometry and native-size Thread_Stress baselines. The 40-cycle cadence
gate passes 1,002/1,002 assertions, and the full release test graph compiles
warning-as-error.

The 2026-09-20 maintained GNOME Wayland operator pass now accepts the current
Scroll Bar behavior on Linux Wayland, including the SB-04 functional checklist and
the already specified SB-06 hold-repeat semantics. The maintainer intentionally did
not force the Xwayland/XCB path, so no Xwayland result is claimed.

**Exact resume:** the architecture repair and Linux Wayland acceptance are complete.
The only remaining SB-04 platform gate is Xwayland/XCB native/operator acceptance in
the Scroll Bar roadmap. Repository extreme-scale/lifecycle/fairness/debug/release/
cadence gates, Linux Wayland, and FreeBSD X11 are complete. Cosmetic SB-05
micro-tuning remains deferred.

### 2d. Drag and Drop (DnD) — DND-02A complete

[Drag And Drop Roadmap](dnd.md) records the maintainer-activated DnD slice. DND-01
provides one bounded same-Window transaction with a 256-byte owned UTF-8 Offer and no
manager/registry/task/timer/queue/native dependency. DND-02A now adds only default-no-op
accepted-target enter/leave hooks; the demo target owns one `drag_over` Boolean, uses
neutral `control_bg(Normal/Hovered)` roles, thickens its existing border from 1 to 3
logical units while accepted, and repaints only on state transition. Same-target motion still
returns before negotiation or presentation callbacks. The maintained debug/release DnD
suite now passes **11 cases / 28 assertions**. Beyond cancellation, teardown, Window
isolation, presentation, 100,000-motion and 100,000 full-transaction coverage, all six
application callback seams are failure-injected; the original failure remains primary,
ownership returns to baseline, and the next transaction succeeds. Full restricted runs
execute **106 suites / 663 cases** with **3,278/3,278 assertions passing** in both
profiles; only the unchanged 22 no-display XCB authorization errors remain.
Core/test/demo warning-as-error direct builds and the Ada SDK verifier pass. Canonical C
ABI verification is blocked only by protected Skia regeneration; direct use of the same
Rake build/verifier helpers on existing generated Skia artifacts passes the current
static/shared header, symbol, export, and SONAME contracts. Authorized Debian
Wayland/Xwayland visual acceptance on 2026-09-15 passed hover/leave, drop, cancel, and
Light/Dark review after a first Dark-mode failure led to the bounded neutral-hover plus
3-unit-border demo refinement. Debug/release warning-as-error demo builds pass and the
maintainer accepted the revised Dark result. DND-01/02A headless and native gates are
closed; native external DnD remains deferred DND-03 work rather than an active resume.

### 2e. Split Pane — functional native acceptance complete

[Split Pane Roadmap](split-pane.md) is maintainer-activated. SP-01 provides the public
`Guiyom.Widget.Split_Pane` as exactly one ordered two-child container with immutable
Horizontal/Vertical orientation, one leading-edge logical preferred split,
deterministic minimum clamping, and exact proportional forced compression. SP-02 adds
no child Widget or second input model: one committed geometry drives the 4-unit visual
divider, clipped 32-unit desktop activation band, pointer drag, focus indication, and
bounded 8-unit arrow-key adjustment. Existing child capture outranks divider hover;
reset, disable, detach, invalid geometry, and destruction retire transient state.

SP-03 headless validation is also closed. Divider/min/max/actual arrangement state is
now staged until both child arrangements succeed, so a later-child failure cannot
publish a completed Split_Pane geometry; the shared non-atomic subtree rule still
permits already-completed earlier-child work. Tests cover **100,000 drag adjustments**
with exact invalidation accounting and zero live-reference debt, **5,000 reparent/
teardown cycles** with **10,000/10,000 child finalizations and reclaims**, and a
depth-128 nested chain with one ordinary probe visit per measure/arrange traversal.

Debug/release warning-as-error test and direct demo builds pass. Restricted runners
execute **108 suites / 698 cases / 3,418 assertions** with **3,418/3,418 assertions
passing** in both profiles; only the unchanged 22 no-display XCB authorization/
peer-connection errors remain. Ada SDK and Theme boundary verification pass and the
public SDK remains **73 specs**. The canonical C-ABI task still crosses protected Skia
regeneration through `prepare-build`; without weakening that boundary, the same Rake
static/shared build and verifier helpers rebuild from existing generated artifacts and
pass the header manifest, static/shared symbols, export boundary, and SONAME checks in
both profiles. DCTR gains no transport, LCBS remains the existing Widget structural/
layout/input authority, and EBRA gains no execution boundary. The scrollable `Layouts`
page now contains Horizontal and Vertical Split_Pane fixtures with full-pane Button
children, drag/keyboard guidance, and tooltips; debug/release demo builds pass after
adding them. Authorized Debian acceptance on 2026-09-15 passed in a Wayland session
with `WAYLAND_DISPLAY=wayland-0` and `DISPLAY`, exercising the XCB backend through
Xwayland. Horizontal/Vertical drag and keyboard adjustment, Light/Dark presentation,
and non-unit scaling all passed without pane overlap or layout breakage. A visually
unsatisfactory focus indication is deferred to a later bounded UI/Theme polish review;
occasional child-Button flicker during drag was recorded without assigning a cause.
FreeBSD X11 functional native acceptance completed on 2026-09-17 against current
source. The maintainer reports the Split_Pane functional checklist PASS, 2x/non-unit
scale PASS, and no new diagnostics. This closes SP-03. Visual styling/focus/flicker
polish is intentionally outside this functional gate and remains separate UI/Theme
work. No divider child Widget, pane manager/registry, task/timer, queue, native control,
mutable global, ratio/weight persistence, cursor subsystem, or C API expansion is
admitted by this closure.

### 2f. DCTR/LCBS/EBRA runtime quiescence — complete on Linux and FreeBSD

[DCTR/LCBS/EBRA Technical Soundness](DCTR-LCBS-EBRA-technical-soundness.md) closed TS-08 after
the maintainer observed idle `guiyom-demo` consuming about one full core on both Linux
and FreeBSD. The defect was backend-neutral: a clean Z-order snapshot release
manufactured another maintenance `UI_Update_Tick`, and blocked bounded Command
publication used Session self-signaling as a polling retry policy. The repair keeps
the existing DCTR/LCBS/EBRA owners, triple-buffer transport, Session queue, and lock
boundaries; it adds no task/timer/queue/manager/global state. A single atomic
publication-resume request bit converts Command backpressure to a consumer
capacity-return wakeup, while Z snapshot release wakes maintenance only for actual
deferred reclaim.

Deterministic debug/release Session Event Source regression passes 4 cases / 21
assertions. Restricted full runs execute 108 suites / 700 cases / 3,428 assertions with
all assertions passing and only the unchanged 22 native-display authorization errors.
Debug/release demo builds and Ada SDK boundary verification pass. Maintained Debian
native acceptance on 2026-09-15 shows main/backend/renderer all sleeping at 0.0% CPU
with system CPU 98.8% idle, replacing the pre-fix sustained ~100% main-thread usage.
The implementation baseline is commit `194adc9` (`fix(session): eliminate idle
self-spin`). A follow-up naming-only cleanup at `d34c424` replaces ambiguous producer
`waiting/progress` identifiers with publication-resume terminology and renames the
Z-snapshot local result to `deferred_reclaim_ready` without changing the runtime
contract. On 2026-09-16 maintained FreeBSD 15.1-RELEASE-p3 X11/XFCE rebuilt `d34c424`;
two idle samples three seconds apart report all three threads at 0.0% CPU with
states `I+`, `S+`, and `I+`; the pre-fix one-core saturation does not recur. TS-08
is complete and no longer owns the global resume.


### 2g. XCB font DPI / Scale Trinity — FreeBSD native complete, Linux gate pending

The 2026-09-16 FreeBSD X11 SB-04 run changed XFCE Custom DPI from 96 to 144.
Scroll_Bar geometry and input remained correct, but Guiyom text did not grow.
XFS is explicitly activated under the minimum-design and failure-model
constraints.

XFS-01 is complete at `a307f60`. XCB separates `Gdk/WindowScalingFactor` from
font DPI, prefers `Gdk/UnscaledDPI` for scale-aware text, and uses
`Xft/DPI` only
as its fallback. The text factor is normalized against 96 DPI; effective font
scale is the exact checked product of display and text scale. Xft-only font
scaling therefore does not alter native geometry and equivalent setting order
does not alter the result.

XFS-02 is repository-complete. The existing immutable Surface observation ->
Window commit -> Widget snapshot path now preserves one coherent Scale Trinity
epoch. The fixed Event envelope remains 128 bytes: native observations carry
only bounded signed-32-bit display/text rational components, canonical commit
widens them to 64-bit rationals, and `font_scale` is derived rather than copied
through the Event. Protocol validation rejects an incoherent derived font scale.
XCB extends its existing per-Surface active/pending configure state to the full
Scale_Set while native resize, hints, and input normalization continue to use
only
`display_scale`. A display-only change does not relayout logical Widgets; a text
factor change schedules bounded relayout and Window/Widget snapshots expose the
committed axes directly. No new owner, queue, task, timer, manager, registry,
cache, poll loop, or mutable global scale state was added.

XFS-03 is repository-complete. Live XSETTINGS scale changes reuse the existing
XCB event-processing opportunity and bounded per-Surface scale scanner; no poll
loop or new retry owner was added. A font-only transition publishes the new
coherent Scale Trinity epoch through the existing Window resize-observation path
without `ConfigureWindow` or WM size-hint work. Queue saturation retains only
scale-transition observations in the existing single coalesced resize slot,
pauses further scanner/native ingress while that slot is occupied, and resumes
the bounded scan through the existing wakeup path after capacity returns. This
preserves multiple Window epochs without changing ordinary ConfigureNotify
backpressure semantics. Repeated equivalent live snapshots are no-ops, while
malformed snapshots preserve the last valid epoch.

Typography now consumes committed `text_scale_factor` through a private
LCBS-boundary scale snapshot. Label, Text_Field, and Tab_View derive scale-aware
logical font descriptions without changing geometry authority. Text_Editor adds
the text-scale factor to its existing paragraph/caret publication provenance,
rejects in-flight old-scale work as stale, suppresses stale paragraph drawing,
and republishes only a fresh current-scale paragraph set. Exact checked font-size
scaling covers fractional rounding and extreme rational values without a public
API expansion or mutable global cache.

Debug/release warning-as-error test and demo builds pass, as do
`rake verify-theme-boundaries` and `rake verify-ada-sdk-interface`. Restricted
debug/release runners each execute 108 suites / 708 cases / 3,460 assertions
with all 3,460 assertions passing; only the unchanged 22 no-display XCB/peer
authorization errors remain. Coverage includes the 128-byte Event invariant,
coherent live font-only publication, two-Surface queue backpressure/recovery,
repeated no-op and malformed live snapshots, scale-aware Label/Text_Field font
rebuilds, extreme font arithmetic, and Text_Editor stale-publication rejection.
The Windows body is not newly target-validated by this FreeBSD run.

XFS-04 repository validation is complete. A raw-XSETTINGS stress regression
alternates 96/144 DPI-equivalent text epochs 10,000 times on one live Surface;
every changed epoch produces exactly one coherent resize observation, returns to
an empty bounded queue, and performs zero native size-configure or WM size-hint
work. A separate 64-Surface churn case schedules one font-scale transition,
retires every odd Surface by DestroyNotify before the bounded scanner reaches
it, then proves exactly 32 close events and 32 surviving resize publications
with no stale pending state. Existing regressions cover extreme rational font
arithmetic, malformed/no-op live snapshots, queue saturation/recovery, and
simultaneous display/text configure sequencing. Restricted debug/release totals
are now 108 suites / 710 cases / 3,462 assertions with all assertions passing;
the unchanged 22 no-display XCB/peer authorization errors remain.

FreeBSD XFS-04 native acceptance is complete on 2026-09-16 at `bc34944`.
The same running XFCE X11 demo completed Custom DPI 96 -> 144 -> 96 without a
restart: text grew and returned while 1x Scroll_Bar/Button/Window geometry, hit
targets, and layout stayed stable. The same process then passed window scale 2x
+ Custom DPI 144 with no double scaling or hit-target drift, and Light/Dark
switching in that combined state preserved text, layout, and input behavior.

**Deferred XFS resume: XFS-04 Linux native acceptance.** The maintainer explicitly
deferred this gate on 2026-09-16. When reactivated on the maintained Debian GNOME
Wayland/Xwayland desktop, validate the applicable XCB/XSETTINGS scale transition
with the current demo. If the desktop exposes separate window/text scale controls,
cross-check that each axis is applied exactly once; if it does not, record that
combination as not applicable rather than manufacturing a new platform rule. The
deferral does not weaken the completed repository/FreeBSD evidence and does not block
the active consumer work below.


### 2h. Menu Interaction — complete

[Menu Interaction](menu-interaction.md) completed MI-01 through MI-05 on
2026-09-19. Top-level active-menu switching and bounded nested cascades share one Window
Presentation authority. The active cascade is a fixed root-to-leaf chain bounded to 16
simultaneously published popup nodes; the bound applies only to transient presentation
and does not constrain Menu/Snapshot topology. The detailed roadmap is no longer an
active execution owner; it remains temporarily only until its surviving generic
contracts are transferred to normative architecture/UI documentation under the roadmap
retirement rule.

MI-02 preserves ancestor popups while opening a child, replaces only descendant
suffixes on sibling changes, closes the complete chain on outside press/Action/root
replacement, rejects stale/depth/overlay-id failure before corrupting ancestors, and
tears active nodes down exactly once. Activation-disabled Action rows remain pointer
navigable without becoming activatable, preserving the generic Widget disabled-input
contract. DCTR and EBRA remain unchanged, and no global/Session menu manager or parallel
root authority was added.

MI-03 is complete. Menu activation, direct-row traversal, Menu_Bar root
entry/switching, nested Submenu Right/Left/Escape, and active-menu Tab/focus-return
all reuse the same Window-owned popup chain and `Focus.Context`.
Tab/Shift+Tab scopes the existing traversal to the deepest authoritative popup when the
root requests containment. One root popup may retain one same-Window invocation target;
cleanup expels focus from retiring popup storage before live-only restoration, while
root replacement and Window teardown suppress stale restoration. Menu_Bar headers,
Context_Menu previous focus, and standalone Menu_View invokers use that same bounded
policy. The closing entry-gesture audit adds no Menu-specific shortcut machinery:
Standard V1 has Alt but no closed-menu target discovery, and F10/context-key plus
printable mnemonic/accelerator identities are not portable Standard keys. Those gestures
remain explicit follow-up on a future generic shortcut normalization/routing contract.
No global menu-mode/focus-return/shortcut registry, second focus graph, DCTR/EBRA change, or
C boundary was added.

Current-head debug/release focused Xvfb validation passes **4 suites / 41 cases /
246 assertions**. MI-05 additionally pins committed Clair revision
`ffe611280ba947f4ece27ff43fbf437fa54da311` in a clean `build/tmp/`
export. Guiyom Display backends were aligned with that committed API by using the
already-canonical `Clair.IO.Descriptor` instead of the removed
`Clair.File` alias. Pinned-Clair restricted debug/release runs reach
**109 suites / 749 cases / 3,747 assertions**, with **3,747/3,747 assertions passing**
and only the unchanged 21 no-display errors. Pinned-Clair Xvfb `-noreset`
debug/release runs reach **109 suites / 855 cases / 4,349 assertions**, with
**107 suites and 4,348/4,349 assertions passing** and only the documented
Theme_Control_Metrics/Thread_Stress baselines. The opt-in Menu stress gate passes
**4 cases / 15 assertions** in both profiles at about **57.1s / 44.4s**.

MI-04's first three opt-in extreme-scale slices pass 100,000 equivalent active-header
hover events, 100,000 Window-routed root switches, and 100,000 Window-routed row
transitions with stable retain/overlay authority. Structural probes first measured
root work **4 -> 256** and fixed-two-child discovery **6 -> 258** as unrelated topology
grew. Snapshot now owns one shared safety contract (**16,384 total items, 4,096 direct
children, 64 semantic submenu edges, 4,096 label bytes**) plus immutable contiguous
child ranges. Re-running the same probes leaves root-local work **4 -> 256** and reduces
fixed-two-child work to **2 -> 2**. Menu_View subtree projection also keeps the selected
submenu's owned Snapshot length at **2 -> 2** for 4-root versus 256-root source
topology, so unrelated labels/Actions are no longer copied into popup views. Exact-bound
success, one-past transactional rejection, and independent projected Action ownership
are covered. A fourth stress case now executes **10,000 complete
open -> Action -> dismiss -> reopen cycles**, requiring exact per-cycle popup-zero,
focus-return, Menu_Bar/header Widget ref, and Action strong-ref baselines plus exactly
one final Action destruction. The dedicated stress gate is **4 cases / 15 assertions**
PASS in debug/release at about 58.9s / 44.9s. No mutable Menu cache/current authority,
DCTR/EBRA change, or C boundary was added.

A deterministic Menu Action callback reentry case now proves the old chain is retired
before callback entry, the executing Action hold remains live for callback duration,
and a callback-published newer popup stays authoritative after the old activation frame
returns. No stale cleanup or focus-return path rewrites it.

Action callback exception and callback-initiated Window destruction are now covered at
the semantic Menu activation boundary. Callback failure propagates after old-chain
retirement and releases the executing hold exactly once. Callback Window destruction
consumes the public Handle immediately, while active-dispatch teardown intentionally
keeps the Menu_Bar Snapshot hold until the dispatch lease unwinds: callback-time Action
ownership is observer + Menu_Bar Snapshot + executing hold (**3 refs**), and after
activation return only the observer remains (**1 ref**). The activation frame performs
no late Window access.

MI-04 closure audit is complete. Every extreme/failure bullet maps to maintained
deterministic evidence; the audit found only the callback-time teardown expectation
error corrected in `7fbaa8e`, not a production interaction defect. The maintainer
reactivated MI-05 on 2026-09-19 with two explicit execution rules: automated Guiyom
validation uses a clean export of committed Clair revision
`ffe611280ba947f4ece27ff43fbf437fa54da311` under `build/tmp/`, leaving the
concurrent dirty `../clair` worktree untouched; native desktop observations that
require the user's GNOME/Xwayland authorization are requested from the operator rather
than weakening the Sonbal service boundary.

The authenticated GNOME Wayland operator pass now proves pointer-hover submenu
cascade with parent preservation, exactly-once Nested Action execution with dismissal,
Light/Dark presentation, 200% HiDPI operation, and roughly 20 rapid open/switch/close
cycles without stale Menu presentation, crash, or diagnostics. Keyboard
navigation/containment/focus-return remains explicitly deferred for recheck; unreported
top-level sibling click/hot-tracking and outside-dismissal observations are not inferred.

The authenticated Xwayland/XCB operator pass also reports File/Edit/Help root
opening/switching, active-root pointer tracking, outside dismissal, Light/Dark,
200% HiDPI presentation, and rapid repeated interaction as working without stale Menu,
crash, or diagnostics.

On 2026-10-01 the previously unclassified popup-row hover observation became a
reproduced backend-neutral Window routing defect. Overlay `Mouse_Motion` was consumed
before the ordinary hover transition, so popup descendants never received the
`Mouse_Enter`/`Mouse_Leave` events that drive `Button_Base.hovered`. The repair uses the
same Window `hovered_widget` authority for base-tree and overlay targets, commits hover
ownership under LCBS, and retires hover before overlay destruction. Focused Menu
regression passes; the debug/release opt-in stress gate now passes
**5/5 cases / 18/18 assertions** in **75.098s / 56.589s**, including 100,000
Window-routed popup-row transitions, and the demo build passes. Current Xvfb
`-noreset` regression also passes **113/113 suites / 943 cases /
5,363/5,363 assertions**. DCTR and EBRA are unchanged.

MI-05 remains complete by maintainer decision on 2026-09-19. The Wayland
keyboard/focus native confirmation remains a non-blocking Menus & Dialogs follow-up.
The former Xwayland/XCB hover follow-up is implementation-closed by the 2026-10-01
deterministic reproduction and repair; a later authenticated native run is confirmation
only.

Menu Interaction MI-01 through MI-05 are complete. Reopen only the smallest relevant
widget/backend slice if later native follow-up demonstrates a concrete contract
violation.

### 2i. Raster allocation byte budget — implementation complete; RA-03 native gate deferred

[Raster Allocation Budget](raster-allocation-budget.md) owns the completed
implementation and the deferred RA-03 direct-device acceptance gate. It is not
the current global work owner. RA-01 established Runtime configuration and checked
raster arithmetic. RA-02 now owns one protected aggregate reservation authority in
each Runtime generation, shared by every Session and Window renderer under the
existing Session lease lifetime.

Renderer create reserves before allocation; growth reserves the sum of each fixed
slot's max(current concrete bytes, proposed target bytes) before resize; failed
partial ownership retains its conservative reservation until concrete destruction;
and shrink returns bytes only as successful frame-slot reuse proves old raster
storage retired. This closes the partial-shrink -> growth mixed-slot peak rather than
comparing only whole-frame-set totals. Stale reservation epochs are fenced, destroy
failure never advertises live bytes as free, and Runtime finalize terminally
quarantines nonzero reservations before provider release.

Temporary aggregate exhaustion is distinct from allocator Storage_Error. Each Session
owns one allocation-free waiter that may join the bounded intrusive FIFO already
inside Budget_Control after the Display resource lease is released. Capacity return
checks only the FIFO head and provisionally reserves its exact bytes before wakeup;
this keeps protected-state work O(1), prevents younger small requests from starving
an older large request, and introduces no polling or blind retry. Requests larger
than the whole Runtime budget fail immediately. Session admission and waiter admission
share the fixed MAX_RUNTIME_SESSIONS bound of 1,024. No new manager, task, timer,
parallel registry, heap waiter node, or mutable process-global accounting state was
added. Steady-state rendering still performs checked local extent arithmetic without
taking the Runtime-wide budget lock; protected accounting is entered only when
reservation or waiter ownership changes.

RA-02 final validation passes debug warning-as-error test build/link, release
warning-as-error production/test compile-only graphs, debug demo bind/link, release
demo compile-only, Ada SDK and Theme boundary checks, the generated Skia smoke
executable, and the isolated raster-budget suite (11 cases / 28 assertions). A final
clean Xvfb run executes **111 suites / 885 cases / 4,568 assertions**; 109 suites and
4,567 assertions pass. The only failures remain the unchanged
Theme_Control_Metrics Round_Rect baseline and Thread_Stress native-size prerequisite.
The canonical test-build path remains blocked only by the existing protected Skia
args.gn write boundary after dependency-generated configuration is prepared; no
permission workaround is used.

RA-03's Wayland slice is complete. Each Wayland Surface owns one aggregate
reservation for its four fixed SHM composition slots; initial allocation and growth
reserve the mixed live/target fixed-set bound before native allocation, retirement
returns only concretely released bytes, backend admission never blocks, and uncertain
native cleanup retains ownership for Runtime quarantine. The completed DRM
implementation slice now places both dumb/scanout buffers under the same authority
without inventing a pitch bound: before CREATE_DUMB it atomically reserves all
currently available capacity once the known packed minimum fits, then shrinks that
provisional reservation to the kernel-reported exact size or destroys the newly
created native buffer if the exact size cannot be admitted. Older queued waiters are
never bypassed, and uncertain native cleanup retains the corresponding reservation.

Current automated DRM evidence passes the isolated DRM provider suite (25 cases /
159 assertions), isolated Raster_Allocation suite (12 cases / 34 assertions), SDK and
Theme boundary checks, Skia smoke, and a fresh Xvfb regression at **111 suites /
888 cases / 4,585 assertions**. The regression has only the two unchanged
Theme_Control_Metrics Round_Rect and Thread_Stress native-size baselines.

The Clair Event_Loop dependency blocker is also closed. Clair's flat callback public
contract was already committed at 0312e0b; Guiyom now uses callback plus borrowed
context storage for Session event sources, XCB/Wayland watches, Wayland repeat timers,
and the affected tests. No callback owner or task lifetime changed. Debug and release
warning-as-error production, unit-test, and Scroll Bar cadence-stress compile graphs
pass, the canonical debug unit-test link passes, and a fresh Xvfb regression again
executes **111 suites / 888 cases / 4,585 assertions** with only the same two
baselines. One earlier Xvfb run lost an XCB connection; an isolated fresh-Xvfb
Display_XCB rerun passes 23 cases / 114 assertions and the final full rerun also
passes Display_XCB.

The Wayland uncertain-cleanup closure proof is also complete. The Tester child now
drives the real destroy_native_window path with a synthetic private Surface whose
cleanup is already uncertain, observes that its exact 64-byte raster reservation
remains live when destruction raises, then releases only the test fixture ownership.
The fresh regression is **111 suites / 889 cases / 4,586 assertions**, with only the
same two baselines. Debug warning-as-error test build/link and release warning-as-error
compile-only pass; release final link remains unavailable only because the protected
Skia build boundary has not produced release archives.

The remaining native check now has a maintained operator fixture. The
drm-acceptance task uses an explicit DRM Runtime, drives 120 bounded redraw
opportunities at 50 ms cadence, and requires clean retained teardown diagnostics
including flip drain and CRTC restoration. Its debug warning-as-error build/link and
release compile-only pass, and its executable stack is non-executable. Under Sonbal
the task correctly fails before native execution because /dev/dri/card0 is unreadable.

The authorized Debian/VirtualBox rerun identified the native failure precisely:
stage 9 Initial_Modeset, code -13 EACCES, with zero cleanup failure and zero unreleased
ownership. The guest uses vmwgfx with a connected Virtual-1 output while GNOME
Shell/Xwayland is active, so the raw DRM process is not the current DRM master. The
backend now checks drmIsMaster immediately after open and reports a dedicated stage 16
DRM_Master_Check before resource discovery or scanout allocation; it never attempts to
seize another compositor's master ownership. The isolated DRM suite passes 25 cases /
160 assertions and debug/release changed-unit validation passes.

The maintainer deferred the remaining RA-03 direct-device operator gate on
2026-09-21. Its exact acceptance procedure and evidence remain preserved in
[raster-allocation-budget.md](raster-allocation-budget.md); do not run or weaken that
gate until it is explicitly resumed. RA-03 is therefore not the current global work
owner.

### 3. Text Editor — TE-D and TE-PC1 complete

[Text Editor](text-editor.md) was explicitly activated by the maintainer on
2026-09-13. TE-A1 through TE-A5 are complete. The audit rejects `Text_Field`
whole-buffer/`Natural` internals as a large-document base, retains the existing
64-bit `Text_Input` transaction/focus authority, keeps document positions separate
from finite Scroll geometry, and records the narrow pre-TE-C snapshot/Typography
gaps rather than weakening their semantics. FreeBSD sparse seek/read at `2**42`
was verified directly.

TE-A5 selects a file-backed piece table indexed by a private deterministic
order-statistic AVL tree. Untouched source remains external, inserted blocks are
bounded, contiguous compatible pieces coalesce, and range materialization is
bounded independently by bytes and live piece spans. No full-file line index,
whole-file mmap requirement, plugin/provider, or Text Editor-specific worker pool
is introduced.

TE-B1 is complete. The implementation-only AVL piece index passes its dedicated
Clair Reporter suite (1 suite / 8 cases / 25 assertions), 20,000-operation
linear-model stress in debug/release, Valgrind invalid-access/leak checks, actual
Guiyom GPR warning-as-error unit compilation in both profiles, and the Ada SDK
boundary verifier. It preserves one 4 TiB source span without subdivision and
recoalesces compatible source halves after local edit removal.

TE-B2 is also complete. The implementation-only `Guiyom.Text_Document` now owns
serialized Context admission plus retained Holds, metadata-only native/synthetic open,
and bounded reads capped at 1 MiB / 256 spans per opportunity. Source I/O occurs after
structural authority is released. Synthetic 4 TiB no-read-open and fragmentation tests,
a real FreeBSD sparse read at `2**42`, 2,000 repeated lifetime cycles, debug/release
warning-as-error builds, Valgrind, and the SDK verifier pass. Windows native source code
is present but remains target-unverified on this FreeBSD host.

TE-B3 is complete. Immutable edit payloads are retained directly by live pieces/read
plans, ordered transactions are capped at 64 edits and 1 MiB aggregate inserted text,
and a bounded staging tree validates sequential UTF-8/range semantics before payload
and AVL-node preallocation. The authoritative root/revision is published only after
those recoverable checks; a 5,000-transaction linear model passes debug/release and
Memcheck, while concurrent read/delete stress passes Memcheck and Helgrind.

TE-B4 is complete. Bounded line discovery uses the existing 1 MiB / 256-span read
budget and publishes at most 256 LF-derived global anchors without a full-file line
index. Distinct-destination materialization uses the same bounded opportunities,
rejects existing/stale destinations without semantic mutation, preserves primary and
cleanup failures separately, and clears dirty state only after complete successful
materialization of the expected revision. FreeBSD debug/release headless acceptance,
Memcheck, and Helgrind pass; the Windows persistence branch remains target-unverified.

The TE-PC1 extreme-scale re-review corrected an earlier local-selection design error.
A bounded snapshot now carries global `text_start`, global `document_extent`, and global
committed selection; only the surrounding text bytes are window-local, with the focus
inside the window and a large selection anchor allowed outside it. Text_Field remains a
complete origin-zero snapshot. Revision/activation exhaustion is fail-closed before
mutation, and native-text internal callback failures remain visible as sticky terminal
diagnostics rather than ordinary rejection. The sibling Cim 3 snapshot ABI handoff is
now complete at `5cf336e`: Cim carries the same 64-bit origin/extent/global-selection
contract and its libhangul V3 path performs checked global/local surrounding mapping.
Cim debug/release `rake test` each pass 6/6 suites, 14 cases, and 52/52 assertions,
including an 8 GiB-origin surrounding/delete/commit regression.

The same review opened two Text_Field IME hardening items in `text-input-contract.md`;
both are complete. TI-H02 makes the logical commit final before derived presentation
work. TI-H01 now snapshots exact revision/activation plus the committed buffer under LCBS,
performs the <=64-edit / <=1 MiB candidate staging outside LCBS, and publishes only after
exact authority revalidation. TE-PC2 is also complete: Typography exposes one neutral
Layout-local coordinate-to-UTF-16-position query with affinity, Skia adapts its existing
direct paragraph hit primitive, and Text_Field no longer scans every UTF-16 position via
range rectangles. The Reference Typography provider preserves the same UTF-16 semantics.
TE-PC3 is also complete. The unreleased Typography policy surface was narrowed to the
implemented `Word`/`None` wrap contract rather than preserving inert alignment,
ellipsize, or character-wrap promises. Skia now uses an explicit infinite-width paragraph
layout for unconstrained/no-wrap requests instead of the finite `100000.0` sentinel, and
wrap mode participates in the concrete paragraph cache key. TE-PC4 is complete as an
architecture correction rather than a new shaping subsystem: Layout text is explicitly
one self-contained shaping paragraph, and arbitrarily long logical lines will use stable
document-revision/line-anchored shaping segments instead of viewport-dependent cuts or an
unbounded whole-line context scan. One segment is capped by the existing 1 MiB document
read-byte budget; omitted cross-segment Bidi/shaping context is not falsely advertised as
whole-line-equivalent. No new cache, manager, Provider, DCTR command, or EBRA resource path was
added. TE-C1 through TE-C5 are also complete. The implementation-only Text_Editor
retains its document lifetime, commits one bounded multi-line read-only viewport, moves that
viewport through bounded semantic line anchors, maps one caret interaction through only the
committed <=64 KiB shaping segment and one temporary Layout, and admits left-button caret
work through the existing bounded Session blocking-work owner. The headless document
adds suffix-oriented previous-line discovery capped at 1 MiB / 256 spans / 256 anchors; Text
Editor line movement is capped at 256 lines per request and resumes extremely long
predecessor/successor discovery through a tiny owner-local continuation. File/discovery/
shaping work remains outside Widget LCBS, and caret publication additionally revalidates exact
viewport generation, document revision, factory, Theme, geometry, line identity, and
lifecycle authority. No persistent Layout cache, new DCTR transport, private task/worker pool,
or new EBRA resource path was introduced.

TE-C5 keeps that native button callback bounded: potentially blocking source reads and
Typography shaping execute only in the existing Session worker pool. Request issue order is
assigned before worker execution, accepted authority advances only after bounded Session
admission, and a small per-work admission handoff prevents a fast worker from racing that
publication. Queue rejection does not supersede the newest accepted request, and admitted
work owns an explicit Widget live hold across teardown. No Text_Editor-specific execution
mechanism was introduced.

The in-tree feature gallery now also contains one explicitly development-only
`Text Editor` page for manual review. Because `Text_Document` and `Text_Editor` are
still pre-SDK units, `guiyom-demo.gpr` adds the object project only for this page while
retaining the canonical library dependency; the 72-spec Ada SDK allowlist is unchanged.
The page opens `demo/text-editor-sample.txt`, closes the owner Context after the editor
retains its Hold, and exposes `Load / Refresh`, bounded line navigation, pointer caret,
and unmodified arrow-key caret review. The first operator review found the missing
keyboard handler; Left/Right/Up/Down now reuse the existing bounded Session caret-work
owner, with one keyboard request in flight and scalar-safe visible-viewport movement.
Focused Text Editor coverage passes **21 cases / 139 assertions** and direct debug
test/demo links plus release changed-unit compilation and Xvfb startup pass. On
2026-09-22 the maintainer reran the development demo and confirmed visible caret
movement for the repaired unmodified arrow-key path, closing that native evidence gate.
Typing/IME is no longer externally blocked by Cim. Guiyom `Text_Field` now forwards
the new Cim `text_start` and `document_extent` fields directly from the validated
`Text_Input.Snapshot`; changed production/test units compile warning-as-error in debug
and release and Ada SDK verification passes. Canonical `rake test-build` is still
blocked before Guiyom compilation by the existing protected Skia `args.gn` write
boundary, so this checkpoint claims no new full Guiyom runner count.

Debug/release full runners execute 105 suites / 652 cases with **3,250/3,250 assertions
passing** and only the unchanged 22 display-environment errors; warning-as-error test
builds, debug/release demo builds, Skia smoke, and Ada SDK verification pass. The final
targeted Text_Editor runner passes 19 cases / 110 assertions. Memcheck reports no non-leak
memory errors while the known external/process-global GLib, Skia, and Fontconfig cache/
registry leak signal remains. Default Helgrind's only findings are Renderer-init lock-order
heuristics inside `Ada.Synchronous_Task_Control`; the same targeted suite with lock-order
tracking disabled reports **zero race errors**. TE-D repository-side acceptance also promotes
the maintained Linux/FreeBSD native source fixture to a real sparse 4 TiB positional-read
regression. The final maintained FreeBSD X11/XCB interaction run on 2026-09-14 passed: real
pointer admission reached paused Session work without blocking UI dispatch, the worker resumed,
and visible caret publication was operator-confirmed. TE-D and the 4 TiB Text Editor architecture
target are therefore complete. The external TE-PC1 Cim 3 snapshot ABI handoff is complete.
The maintainer explicitly activated the cross-repository follow-on on 2026-09-22, and the
remaining Guiyom-local TE-PC1 Text_Editor integration completed on 2026-09-24.
The retained-document mutation gate and the next semantic-staging gate are complete.
Text Editor now stages a bounded committed-text window directly from `Text_Document` through
existing Session blocking work, independently of visual viewport/layout/EBRA state. Publication
revalidates the exact request generation and document revision under Widget LCBS, and an extreme
fragmentation regression proves the 256-span read bound falls back to a minimal focus-local
window instead of widening or rescanning work. Debug/release changed units compile warning-
as-error; the linked debug full runner passes all 4,090 assertions across 797 cases, with the
21 suite errors unchanged at the unauthenticated XCB/display environment boundary. The
input-authority gate is now complete: Text Editor owns a separate input revision and
focus activation epoch, installs the existing Widget snapshot callback, and restages semantic
windows through the existing Session blocking-work owner after focus/caret changes.
`capture_snapshot` copies only committed staged state and rejects stale document/selection/
activation authority without source I/O. A bounded piece-tree batch reservation now also
moves edit-node allocation and removed-subtree reclamation outside the final publication
boundary. `Text_Document` now also has a one-shot prepare/commit transaction that performs
all source/boundary I/O and bounded allocation before final authority publication and rejects
stale commits without mutation. Text Editor transaction application is now complete as well:
the callback remains bound to the staged snapshot's document revision, uses nonblocking
prepared-commit admission under Widget LCBS, and atomically publishes the resulting logical
selection/composition state only after exact authority succeeds. The relinked debug runner now
passes all 4,113 assertions across 806 cases; the same 21 XCB/display environment errors remain.
Composition projection, bounded projection reads, and projected viewport staging are now
complete. Active composition keeps projected offsets separate from document authority and uses a
small intrusive atomic lease so outside-LCBS staging cannot race composition replacement or free.
The 4 TiB integration regression hides almost the whole document, stages only 20 visible bytes,
and publishes two paragraphs from composition LF without materializing the hidden range. The
projected-staging source was relinked and passed all 4,122 assertions across 809 cases; the same
21 XCB/display environment errors remain. Composition viewport restage/re-anchor admission is now
complete as well: text/composition authority changes capture a bounded seed under LCBS, reuse the
existing Session blocking-work owner for source/line/layout work, boundedly resolve hidden or
invalid projected anchors, fence stale work by exact provenance, and revoke stale publication
authority if async admission fails. Composition-local presentation is now complete as well:
selection/Highlight/Underline remain composition-local, visible intersections alone are mapped
through bounded Layout UTF-16 geometry, collapsed selection publishes the composition caret, and
derived geometry is bounded/fail-closed without a decoration owner or persistent Layout cache.
The latest pre-ingress maintainer-run Debian native regression passes **112/112 suites,
926 cases, and 4,792/4,792 assertions**. TE-PC1 then closed on 2026-09-24: Text_Editor now
uses the implementation-only shared `Widget.Text_Input_Cim` boundary for canonical key
events, bounded V3 transaction/snapshot callbacks, generated text, cursor publication,
external focus, and destroy quiescence while retaining its large-document authorities.
The complete debug `guiyom_tests.gpr` graph compiles/binds/links warning-as-error; Xvfb
`Tests.Text_Editor` and `Tests.Text_Field` pass, including direct Window-to-Cim focus
projection and stale-activation coverage; Ada SDK verification and `git diff --check` pass.
Canonical `rake test-build` is still blocked before Guiyom compilation by the already
documented protected Skia `args.gn` write boundary. A 2026-09-24 full-regression follow-up
then exposed one TE-PC1 retirement-order defect: Registry retirement had closed Window
admission and entered Widget `Destroying` before the derived external Cim focus projection
was retired, but synchronous provider focus-out may reenter Theme/scale/layout callbacks.
Window cleanup now retires semantic focus and external text focus first while the root
Widget is still `Alive`, then enters the existing destroy sequence; `Focus_Cleared` is
ordered as the first durable cleanup phase after `Destroy_Not_Started`. This adds no new
authority or retry mechanism. The repaired debug Xvfb full run is **112 suites / 927 cases /
4,808 assertions**, with **111 suites and 4,807 assertions passing**; only the documented
Xvfb `Thread_Stress` native-size prerequisite remains. File_Dialog, Font Provider,
Multi-Session Runtime, Skia Rendering Profile, Text Editor, Theme Text Field, and Tooltip
scale stress all pass. The Tooltip 100,000-transition fixture was also aligned with the
accepted pointer-focus contract so its independent Focus retain is not misclassified as a
Tooltip leak. Release warning-as-error compile/bind reaches link and is blocked only by
missing release Skia archives on this host; Ada SDK/Theme boundary verifiers and
`git diff --check` pass. TE-PC1 and the focus-visible slice remain complete and no
longer own the project-wide resume.
Do not introduce a virtual-document owner, second queue, writer/decorations manager,
persistent layout cache, duplicate Cim authority, or Text_Editor-specific worker pool.

### 3a. Image Button — named-icon slice active

[Image Button](image-button.md) now contains the public circular
`Guiyom.Widget.Image_Button`. The two shared Image prerequisites remain closed: LCBS does
not cover file/decode/native staging or cleanup, and immutable factory admission plus
typed load results bound/classify external assets.

**IB-01 is complete.** Image_Button derives from `Button_Base`, owns one passive Image
child, accepts logical content extent 1..512, and ignores intrinsic source dimensions
for control measurement. The historical IB-01 70-percent content square and preferred
diameter `ceil(10/7 * (content + 2*padding))` are superseded by
[IB-05 compact circular sizing](image-button.md#ib-05-compact-circular-sizing--automated-complete).
The current sizing separates Theme padding from opaque-content containment: canonical
16/24/32-unit content uses 40/48/56-unit face diameters and 42/50/58-unit total heights.
Constrained and asymmetric allocation still centers a true circle using the smaller
available axis.
Text Button and Image_Button now share a private stateless chrome implementation;
focus state ownership moved to `Button_Base`, so hover/pressed/disabled/focus/relief
policy is not duplicated and no public styling API was added. The public Ada SDK
allowlist is now exactly **72 specs**.

Final debug/release restricted runs execute **107 suites / 681 cases / 3,354
assertions** with **3,354/3,354 assertions passing**; `Tests.Image_Button` and the
existing Text Button relief suite both pass, and only the unchanged 22 no-display XCB
errors remain. Debug/release test+demo warning-as-error builds, Ada SDK verification, and
Theme boundary verification pass. Canonical `rake ada-shared-smoke` is still blocked
before Guiyom compilation by protected Skia regeneration; direct use of the same Rake
shared/external-consumer helpers with existing generated Skia artifacts builds the
shared library and successfully links/runs the 72-spec external Ada consumer.

**IB-02 repository validation is complete.** The expanded suite covers raster/SVG
ownership and batch retention, Light/Dark plus 100-200 percent scales, extreme geometry,
10,000 draw iterations, 100,000 activations, 2,048 dormant controls, 2,000 Provider
replacements, and 256 real-Skia PNG+SVG pairs. It also exposed a shared Image rollback
defect: failed A-to-B rebinding reloaded A despite the original A resource remaining
intact. The Image now keeps only exact producing-factory provenance backed by the active
resource's existing Provider acquisition, so exact rollback revalidates rather than
reloading. Debug/release headless runs execute **107 suites / 686 cases / 3,373
assertions** with **3,373/3,373 assertions passing**; only the unchanged 22 no-display
XCB authorization errors remain. Ada SDK and Theme boundary verification pass.

The IB-03 fixture includes active PNG and SVG Image_Buttons, a disabled SVG variant,
tooltips, and an activation counter; `demo/sample.png` is staged with `demo/sample.svg`.
On 2026-09-17 the maintainer ran the current demo in an authenticated FreeBSD desktop
session and reported the Image_Button functional checklist PASS, 2x behavior PASS, and
no new diagnostics. This closes IB-03 functional native acceptance. Visual appearance
(shape/contrast/focus/relief and other polish) is intentionally not accepted or rejected
here and remains separate UI/Theme work. **IB-01..IB-03 remain complete; IB-04 named-icon support is active.**


**IB-04 named-icon support is active as of 2026-09-24.** The Ada surface adds
`Image_Button.create_from_icon_name` with bounded exact opaque names; standard,
symbolic, application, and vendor names are not rewritten or restricted to a
built-in registry. The same Graphics Provider may expose optional
`Named_Icon_Factory` capability, and resolved resources carry only
`Original_Colors` or `Theme_Foreground`. Theme foreground RGBA is resolved in
Widget state and copied into the immutable render batch, so Light/Dark and
interaction-state changes do not reload the asset.

The Linux/FreeBSD production path now performs bounded freedesktop lookup through
selected/default theme inheritance, required `hicolor`, and unthemed fallback with
no global icon cache or registry. Current-source host and deterministic fixture
probes confirm exact `list-add-symbolic` and `list-remove-symbolic`, no automatic
`list-add` substitution, and arbitrary hicolor
`geany-build`. Debug/release warning-as-error unique-unit builds pass across the
changed Image/Button/Renderer/Skia closure, Skia C++ binding, and focused test units;
the force-rebuilt resolver suite passes 4/4 assertions in both profiles, and Ada SDK
and Theme boundary verifiers pass. The 2026-09-24 Clair/Cim integration transition
is now closed: current-source debug/release Guiyom static-library builds and test
compilation succeed against the updated dependencies, and the linked debug full suite
executes 113 suites / 818 cases / 4,180 assertions with all 4,180 assertions passing;
the remaining 21 errors are the known Sonbal no-display XCB/peer authorization
boundary. The repeated canonical Rake Skia regeneration was traced to a phony-task
timestamp dependency and repaired with content-driven GN-args tracking. Skia GN/Ninja
output now lives under `build/skia/out`, and FreeBSD applies its compatibility patch
only to a build-owned source overlay, so the tracked Skia submodule remains clean.

**2026-10-03 FreeBSD Skia bootstrap repair:** a clean dependency bootstrap could
finish all pinned external checkouts and then fail because upstream
`git-sync-deps` unconditionally ran `bin/fetch-gn`, whose platform map does not
accept FreeBSD. The old `partition_alloc.gni` sentinel was already present at
that point, so the second `rake prepare-build` incorrectly treated the partial
attempt as complete and happened to continue with the system GN. Rake now owns
a failure-atomic `build/deps/skia/deps-ready.txt` completion stamp fingerprinted
by the Skia revision/DEPS/sync helper/host patch; stale stamps are removed before
retry, and only a successful sync may publish the new stamp. The first repair
briefly added a `deps.lock`, but review against `AGENTS.md` found that build lock
to violate the repository's minimal-orchestration rule, so it was removed.
Concurrent bootstrap into one worktree/build root is intentionally not serialized
by Guiyom; independent concurrent builds require isolated worktrees. FreeBSD
runs a build-owned patched copy of `git-sync-deps` with explicit GN and EMSDK skips
after verifying the system GN, without dirtying the pinned Skia checkout.
Patch application, Ruby syntax, Rake task loading, diff checks,
failure-without-stamp behavior, the exact fingerprint stamp fast path, and an
isolated skip-helper fixture all pass after removing the build lock. The native
`rake prepare-build` attempt at that checkpoint stopped before the Skia stage in
sibling Clair because `clair-test-model.ads` was listed as a project interface
but was not a current Clair source. On 2026-10-04 the maintainer reported that
the initial source/dependency preparation and build had been tested successfully.
This is operator-reported closure of the cold-bootstrap confirmation point, not
a new Sonbal run; no additional command transcript or log is claimed.

Canonical Linux `rake build`, incremental reuse, `rake test-build`, Skia smoke, and
the existing 4,180-assertion headless suite evidence pass with the build-owned Skia
layout. Debug/release FreeBSD overlay and GN-graph generation also pass as Linux
cross-target probes without dirtying the submodule.

**Image_Button local resume: IB-04.** Run one authenticated Linux/FreeBSD native check using
`list-add-symbolic`, `list-remove-symbolic`, and an arbitrary hicolor name.
Windows/macOS native
named-icon resolution, live icon-theme replacement, caching, and a C API remain
separate future requirements.
### 4. Auxiliary Window delivery - completed qualified scope

Current contracts and backend exclusions belong to the
[popup profiles](../architecture/window-size-control.md#supported-popup-profiles).
The completion checkpoint under **Active Execution Order** owns final validation
scope and the reopen boundary. Historical AUX-04..06 consumer audits are outside
this Guiyom toolkit delivery and do not authorize Nimf changes.

### 5. EBRA technical preparation — completed

The historical technical preparation (PRE-01 through PRE-11) is complete.
It does not select or block independent engineering work.

### 6. Cocoa/macOS — pointer ingress repaired; interactive acceptance pending

The maintainer confirms Guiyom works well on Cocoa/macOS in actual use
(2026-10-11); [Demo Application](demo-application.md#current-checkpoint)
records that native functional report separately from itemized acceptance gates.
The M1 compiler/link and bounded native execution repair gates are complete.
Cocoa uses a host main-run-loop Display boundary; a Guiyom worker never owns
AppKit event dispatch. Pointer/wheel, focus cancellation, and close routing
have native regression coverage; the Demo roadmap owns their remaining
physical-device review. Keyboard/text/IME implementation and its current
native evidence are owned by
[Text Input](text-input-contract.md). Full interactive/HiDPI acceptance remains
before production support can be claimed.

## Completed Or Dormant Reference Roadmaps

These are not current prerequisites. Reopen only for a concrete defect, target
acceptance opportunity, or new requirement.

- [Theme Presets](theme-presets.md): current Light/Dark visual preset and native
  acceptance complete.
- [Progress Bar contract](../architecture/package-boundaries.md#progress-bar):
  PB-01 complete; its closed roadmap was retired after contract migration.
- [Public C API / SDK](c-api.md): Linux Wayland and FreeBSD 15.1 X11 native SDK
  acceptance are complete for the previously validated surface. CAPI-06 expanded the
  unreleased manifest to 59 functions for concrete usable-area/position consumers.
  CAPI-07 now exposes the existing auxiliary creation role plus live client-size request
  to maintained C consumers, revises the unreleased creation signature in place, and
  raises the manifest to 60 functions. Canonical macOS static/shared C and shared
  Ada artifact execution plus ABI/export checks pass; the Current Checkpoint owns
  the active deployment-version and external-host acceptance work. Windows
  native SDK acceptance remains deferred.
- [Wayland Backend](wayland-backend.md): WB-01 through WB-06 remain complete.
  The 2026-10-01 CSD control-geometry/circular-chrome refinement is
  deterministic-complete; its bounded GNOME Wayland visual confirmation remains
  pending without reopening those architecture milestones.
- [Key/Modifier Input Contract](key-modifier-input-contract.md): KEYMOD work is
  complete at the current contract checkpoint; remaining Windows text/IME visual
  QA is separate from modifier-contract completion.
- [Text Input Contract](text-input-contract.md): the canonical architecture/Cim 3
  ingress semantics remain accepted. The 2026-09-13 TI-H02/TI-H01 hardening is complete;
  Text_Field post-commit failure separation and maximum-budget LCBS staging latency are
  closed.
- [DCTR/LCBS/EBRA Technical Soundness](DCTR-LCBS-EBRA-technical-soundness.md):
  TS-01 through TS-08 are complete. TS-09 has implemented and validated
  bounded gates through TS-09v; its same-connection EOF/capacity result
  and remaining native limits are owned by its Current Checkpoint.
  It is not research-only and is not blanket backend acceptance.
  XFS repository work and FreeBSD native acceptance are
  complete; XFS-04 Linux native acceptance remains explicitly deferred until a
  later Debian GNOME Wayland/Xwayland opportunity.
- [Text Editor](text-editor.md): explicitly activated by the maintainer on
  2026-09-13. TE-A1..TE-A5 and TE-B1..TE-B4 are complete. The private deterministic
  AVL-indexed piece table, headless document, bounded line discovery, and persistence
  are implemented and validated through 4 GiB/4 TiB and the frozen resource budgets.
  Corrected Guiyom TE-PC1 snapshot mapping is implemented and sibling Cim commit `5cf336e`
  completes the matching snapshot ABI handoff. The extreme-scale IME
  review additionally opened TI-H02 commit-point separation and TI-H01 bounded LCBS
  staging; both are complete. TE-PC2 neutral direct hit testing, TE-PC3 truthful
  no-wrap layout policy, TE-PC4 bounded long-line shaping, TE-C1..TE-C5 bounded
  presentation/navigation/caret/pointer admission, and TE-D large-file/native interaction
  acceptance are complete. The 2026-09-14 maintained FreeBSD X11/XCB run closed the final
  pointer/focus/visible-caret gate. TE-PC1 native-input integration completed on
  2026-09-24; its detailed roadmap owns the accepted bounded snapshot/transaction
  contract and remaining explicitly deferred work.
- [Clipboard](clipboard.md): CLIP-A through CLIP-E are complete. `Guiyom.Clipboard` is
  the audited minimal Ada SDK surface over the explicit Session owner, with no new handle/
  context, capability registry, or C ABI. The current first-release Clipboard surface has
  completed deterministic, Xvfb XCB, and authorized Debian GNOME Wayland acceptance.

## Open Project-Wide Backlog

These remain valid future tracks but are not current global prerequisites:

- review and fix `Clair.Log` terminal output;
- build the plugin system on explicit Provider ownership only when a concrete
  plugin consumer requires it;
- implement additional application UI as concrete application work demands it;
- perform the deferred Tooltip visual-polish pass (color/contrast, shape, border/corner
  treatment, spacing, typography, shadow/relief, and related presentation details)
  without changing its existing ownership/input/presentation architecture unless a
  concrete defect requires it;
- enhance Display backends beyond currently required production slices;
- prepare the open-source release; and
- move reusable dependency-neutral Unicode handling from Guiyom to Clair when it
  can be done without dependency cycles or behavior change.

## Unscheduled Maintenance

- Production conversion audit complete as of 2026-09-22. Remaining
  `System.Address_To_Access_Conversions` and `Ada.Unchecked_Conversion` uses are
  retained only at classified native/C callback, opaque-implementation/resource,
  foreign-memory/wire-format, or public C ABI boundaries. Do not reopen this audit
  merely to reduce conversion counts; reopen only for a concrete lifetime,
  representation, or ownership defect, or when adding a new conversion site.
- 2026-09-22 Renderer Frontend audit slice complete. `Guiyom.Renderer.Frontend` no
  longer converts a `System.Address` back into `Renderer.Context`: its two internal
  operations borrow one `not null access Renderer.Context`, and Session plus the
  renderer snapshot-race fixture pass the existing aliased Context with checked
  `'Access`. The Context-owned Batch still lives under the existing producer
  serialization boundary; no owner, worker, DCTR/LCBS/EBRA authority, or SDK/C ABI surface
  changed. Debug/release warning-as-error compilation passes for Frontend, Session,
  and `Tests.Renderer_Snapshot_Races`; the focused runner passes 1/1 suite, 3 cases,
  and 36/36 assertions; Ada SDK, Theme-boundary, and diff gates pass.
- 2026-09-22 Renderer Backend Context slice complete. `spawn_worker` now borrows
  `not null access Renderer.Context` directly, the heap `Render_Task` stores that
  typed access discriminant, and `Renderer.start_loop` passes the already-aliased
  Context with checked `'Access`. This removes the Context-to-address conversion
  from `Guiyom.Renderer` and the matching address-to-Context conversion from
  `Guiyom.Renderer.Backend`. The stored `worker_task : System.Address` plus
  Backend `to_addr`/`to_ptr` remain intentionally: that value is the genuine opaque
  handle for a child-owned task type that the parent Context cannot name without
  exposing or reversing the current ownership boundary.
- Backend/Renderer debug and release warning-as-error compilation pass; the focused
  `Tests.Renderer_Snapshot_Races` runner exercises real worker start/stop and still
  passes 1/1 suite, 3 cases, and 36/36 assertions; Ada SDK, Theme-boundary, and diff
  gates pass. The later 2026-09-22 operator About review closed the prior native
  functional/evidence gate; visual/layout polish remains deferred.
- 2026-09-22 File Dialog close-owner audit slice complete. The private File_Dialog
  root is the modal Window's direct child, so `Window_Close` no longer publishes
  `self.all'Address` through listener `user_data` or reconstructs it with
  `System.Address_To_Access_Conversions`. The callback now snapshots the Window's
  direct File_Dialog child under the existing Widget LCBS boundary, takes one
  `retain_live` physical-lifetime hold, releases LCBS, executes the existing terminal
  `close_and_publish` path (including Window/tree destruction), then releases that hold
  through the same `release_dialog_owner` primitive used by Button callbacks. No
  registry, callback owner, allocation, new lock, or public API was added.
- File_Dialog production/test units compile warning-as-error in debug and release; the
  focused `Tests.File_Dialog` runner passes 1/1 suite, 6 cases, and 45/45 assertions.
  Native `Window_Close` coverage now also proves pending Widget-GC ownership returns to
  its pre-dialog baseline before the existing 16-cycle cancellation lifetime check.
  Ada SDK, Theme-boundary, and diff gates pass.
- The audit also classifies several remaining conversions as intentional boundaries:
  `Context_Menu.Attachment_Conversions` is the explicit caller-owned Attachment
  callback context whose detach operation linearizes listener lifetime; Text_Field's
  conversion is the Cim callback `user_data` boundary; Systray uses C-convention Clair
  callback context; and target-selected `Session.Event_Source` stores an opaque
  per-target Adapter while eventfd also supplies it to Clair's C callback. Do not
  replace these with different unchecked conversions merely to reduce grep counts.
- Final production classification: `Guiyom.Graphics.Skia` image/SVG conversions
  are the concrete side of the documented backend-neutral `Render_Resources` native
  handle contract; `Guiyom.Renderer.Skia` converts only those borrowed native resource
  handles or vendor Canvas handles at the Skia call boundary. Android, DRM, Wayland,
  XCB, and Windows Display conversions are C/native callback contexts, foreign
  pointers/reply buffers, opaque per-backend state, or bit-exact ABI/wire
  reinterpretations. `src/c/guiyom-c.adb` is the public C ABI adapter. Renderer
  Backend's remaining conversion is the intentionally opaque child-owned worker-task
  handle. No further pure-Ada production owner/address round-trip was found.
- With the production conversion audit closed, there is no new independent local
  implementation owner selected here. The 2026-09-22 operator About review subsequently
  closed the prior native functional/evidence gate while explicitly deferring
  layout/presentation polish. That audit no longer owns the project-wide resume. Text
  Editor TE-PC1 was subsequently activated and is now complete through input authority,
  transaction application, bounded composition projection, projected viewport staging,
  composition viewport restage/re-anchor, composition-local presentation, and final Cim
  IC/key-event/text-callback ingress. The independent focus-visible input/presentation
  slice also completed on 2026-09-24: semantic focus remains authoritative while pointer
  focus may suppress only the keyboard indicator. The current [Text Editor checkpoint](text-editor.md#current-checkpoint) and
  Active Execution Order own any remaining interaction work; completed TE-E history
  does not independently reactivate a slice.

## Roadmap Creation Rule

Create a dedicated roadmap only when work needs substantial design, multiple
phases, independent completion criteria, or a durable resume point. Do not create
roadmaps merely to pre-enumerate hypothetical widgets or features. Completed work
shall leave the active portfolio. Once its surviving contract is owned by normative
architecture/policy/API/feature documentation, remove the redundant roadmap and rely
on Git history for implementation chronology and obsolete intermediate plans.
