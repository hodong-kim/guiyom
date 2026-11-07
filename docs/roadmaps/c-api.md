# Public C API / SDK Roadmap

## Current Checkpoint

- **2026-10-21 RESOLVED — Windows C-host native close/shutdown fixture race
  (CAPI-04).** The original C host timed out after both posted and
  synchronously dispatched `WM_CLOSE` and verified native title-bar close,
  despite an actual HWND and completed native close processing. A callback
  logging variant and, independently, an *atomics-only* C fixture variant
  both completed successfully with the same Windows library. The C host
  test had unsynchronized `bool close_requested` and `unsigned native_closes`
  accessed by foreign callbacks and its event loop, violating the caller's
  synchronization duty in
  [C API Ownership](../C-API-OWNERSHIP-AND-LIFETIME.md#callback-contracts).
  `tests/c-api/host_smoke.c` now uses C11 `atomic_bool` and `atomic_uint`,
  release/acquire for the close request, and relaxed count operations
  ordered by that request. The host prints its native-close count on
  Windows as well as macOS. No production Display, C API/ABI, DCTR/LCBS/
  EBRA authority or timeout was changed.

  Corrected C fixture SHA-256:
  `4a952b6ea8a956fbd2dc988c74a2b52a0fda3901654d69d88afb2b0c08b98b44`.
  Verified-archive Windows dependency source manifest:
  `ea8446cff6f5da0c991babdcb86a3506778313825a10f3ac2a90ce738b1b4c6a`.
  Both UCRT64 Debug and Release warning-as-error C11 static links passed,
  with executable SHA-256 Debug
  `cc4bc6138f408b529e2bba989e94732f774f151879d79854d3fed7c53ea62708`
  and Release
  `362eec3042d538ef687b25100f284d77683455a70b914fb6d60dba3c83bdaed6`.

  Windows 11 signed-in GUI Session 1 passed **10 native automated runs**:
  per profile, three bounded synchronous `WM_CLOSE`, one verified
  `HTCLOSE` title-bar click, and one Button click using `SendInput`.
  Native close produced exactly **one** public `Window_Close`; Button
  activation correctly produced **zero** native close events and used its
  Button listener. Each run completed ordered C-host teardown, actual
  process exit **0**, and reaping. The ten owning scheduled tasks exited
  0; all 20 temporary diagnostic/acceptance tasks were unregistered
  with zero remaining C-host processes. FreeBSD Debug/Release
  `rake c-host-build` pass; macOS native Clang C11 warnings-as-errors
  syntax-check of the identical corrected source passes.
  Evidence ZIP (49 entries, including original failure, variants, traces,
  native screenshots, cross-build provenance and owned-task settlement):
  `build/tmp/about-natural-height-20261020/windows-c-host-shutdown-diagnostic-20261021/windows-c-host-atomic-native-acceptance-20261021.zip`
  SHA-256 `7bb86968beedffd9b8926390a319f4980e47dc4454b8fece778bad1d575f6fd1`.

  **Exact resume:** automatic Windows C-host shutdown is complete at
  this frozen dependency/source scope. Physical hardware input,
  operator-reviewed appearance/scaling and the separate Windows Demo
  remain unaccepted; these must not be inferred from synthetic input.

- **2026-10-21 Windows physical C-host acceptance is executable-ready,
  not operator-accepted.** The independently preserved verified-archive
  Windows Guiyom/Clair/Cim source manifest SHA-256 is
  `ea8446cff6f5da0c991babdcb86a3506778313825a10f3ac2a90ce738b1b4c6a`.
  At initial staging, the public header and C host fixture matched the
  then-current checkout. The fixture was subsequently corrected with
  C11 atomics as recorded above; the original linked libraries remain
  attributed to that frozen Windows source snapshot. Debian used the exact
  existing Debug/Release static C metadata, the UCRT64 cross compiler and
  `-std=c11 -Wall -Wextra -Werror`. Both `host-smoke.exe` programs linked,
  and recursively inspected PE imports resolved only to Windows system
  libraries and the already proven `skiada.dll`, `libintl-8.dll`,
  `libiconv-2.dll` and `libwinpthread-1.dll`. `icudtl.dat` and these runtime
  files are included in each isolated operator ZIP, with source provenance,
  SHA-256 file inventory and a guarded PowerShell launch script.

  Debug ZIP SHA-256:
  `4c2fccd71abbc00c8b7df68d2107553eaea6b5c53ee633b55e1246418b5de6d2`.
  Release ZIP SHA-256:
  `70644ab1b8a096bc90f6a9fabd5d744a961068c76e9b3a6291e3d27bef684ca6`.
  FreeBSD evidence and reproducible build/packaging scripts are in
  `build/tmp/about-natural-height-20261020/windows-c-host-operator-20261021/`.
  Both ZIPs and all eight manifest-listed internal files per profile
  were hash-verified after staging in separate Windows NUC directories.
  PowerShell parsing passed; its noninteractive SSH guard failed closed
  (expected nonzero exit) without running the application. NUC staged
  receipt SHA-256:
  `adf1a0b154e0c91a917e72530d3fa3d8fd7cabdcde365605a09339575a3230ff`.
  The 13-artifact native acceptance Demo bundles were **not modified**.
  Initial packaging alone did not execute a graphical C host.
  The corrected native GUI acceptance is recorded above, but no
  actual hardware pointer/keyboard input has been accepted.

  **Remaining physical operator step:** use the **corrected** binary
  under `C:\Users\aibot\projects\guiyom-c-host-operator-20261021\corrected-release`
  or `corrected-debug`. From that directory in an interactive
  PowerShell console, launch `.\host-smoke.exe`; test actual hardware
  title-bar and `Close this window` button input separately and require
  `$LASTEXITCODE` 0. Native-close counts are 1 for title bar and 0 for
  the Button listener. Do not use the older, uncorrected
  `release`/`debug` manual sidecars as acceptance evidence.
  Operator-review the Windows Demo, Help/About focus and font/scale
  appearance independently.

- **2026-10-21 post-commit native C-host/Demo operator preflight.**
  Native macOS arm64 Debug/Release `demo-build c-host-build` passed
  on the frozen current 1,028-file Guiyom source (manifest SHA-256
  `04ac9d2ac0fde169075e470d3c98fa682cb453ae30ec116b61e6aac9da086dfc`)
  with pinned, independently hash-verified Clair/Cim sources. Each
  profile then passed three separate AppKit native `performClose` runs,
  requiring exactly one public `Window_Close`, C worker join, and
  clean native/context teardown. Early Context failure, premature
  native-loop stop, and invalid-mode rejection each exited 1 as
  expected. All seven build/execution steps per profile settled
  without timeout or surviving child process. The 16-file logs/
  receipts archive is in `build/tmp/about-natural-height-20261020/`,
  file `operator-preflight-c-host-and-demo-20261021.zip` (SHA-256
  `e7da6c40502e662af508c1b92b511aec849b6123274f3b49336b5f958d767a84`).
  These are automatic native events, **not** operator physical clicks.

  The Windows 11 NUC still retains both hash-matched native Demo
  bundles (13/13 artifact hashes per profile). An Explorer console
  session is present, but SSH PowerShell is noninteractive. The
  original Windows acceptance runner contains a Demo, but no
  `host-smoke.exe`; the separate verified native C-host sidecars above
  now fill this preparation gap. Operator console Demo input/presentation
  and **hardware** C-host click/close remain open. The separate
  current-source C-host machine-input acceptance above passes.
  The [About checkpoint](about-dialog.md#current-checkpoint) owns the
  two-profile FreeBSD Xvfb Help/License/Back screenshot evidence.

- **2026-10-21 Windows archived provenance and native SDK acceptance.**
  The producer-owned acceptance packager now supports either existing
  Git worktree provenance (format 1) or an explicitly selected frozen
  first-party SHA-256 manifest (format 2, verified_archive). It validates
  the complete Guiyom/Clair/Cim source inventory and rejects source
  mismatch, missing/extra files, escaping paths and symlinks; it never
  fabricates a clean Git tree or commit. A subsequent local verifier
  refinement prunes build, third-party and Git directories before descent
  for bounded large-build cost. Both Ruby archive-provenance and atomic
  bundle fixture checks pass; the prune refactor is later than the
  frozen Windows source snapshot.

  Debian Windows Debug/Release compiled/linked the separate sealed source
  (SHA-256 ea8446cff6f5da0c991babdcb86a3506778313825a10f3ac2a90ce738b1b4c6a),
  including the Check_Radio_Layout SAL closure repair; ABI, Ada SDK, theme
  and complete native bundle cross gates pass with no SAL warning.
  Windows 11 NUC hash-verified both 13-file bundles and completed 16
  automated steps per profile with zero timeouts or lingering processes.
  About Dialog roadmap owns exact canonical/native-Form assertion counts,
  expected fault exits, native sizes and evidence ZIP digest.

  Linux ~/projects/windows-acceptance exists as a separate Git transport,
  not the missing source-Git-metadata problem or a build requirement.
  Matching-source native acceptance was independently delivered with
  SHA-256-verified bundles. The optional transport subsequently published
  **only the verified Release profile**, preserving 13/13 source artifact
  hashes, as its local main commit f1a4f7b (Guiyom bundle subtree only).
  This made no branch, pull request or remote push; Debug remains retained
  under the separate immutable evidence/archive rather than replacing
  the sole transport slot.
  **Exact resume:** preserve frozen binary/source manifests and transport
  evidence separately. Physical/interactive Windows demo and C-host
  click/close remain operator-owned; do not claim full manual acceptance.

- **2026-10-20 SAL interface closure repair and isolated AD-12 Windows gate.**
  The separate About snapshot's Windows Debug cross-build compiled its
  maintained executables and SDK artifacts but could not publish the native
  acceptance bundle: the snapshot intentionally lacks a Git repository and
  the bundle's source provenance requires an actual `git rev-parse HEAD`.
  Earlier missing Clair Windows dependency preparation and overlapping
  output roots were resolved in the isolated lane. The corrected Debug
  source's `verify-ada-sdk-interface`, `verify-theme-boundaries` and
  `verify-c-api-abi` also exit 0. This does not establish Windows native
  acceptance or the same snapshot's Release cross-build.

  GPRbuild exposed a distinct legitimate stand-alone-library closure warning:
  `Guiyom.Widget.Switch`'s private representation requires the new private
  `Guiyom.Widget.Check_Radio_Layout` spec, absent from the
  `SAL_Interface_Closure_Sources` list. The authoritative local source
  adds only this implementation-support spec to that list and the existing
  Rake allowlist/classifier; the supported `SDK_Interface_Sources` and
  public symbols are unchanged. FreeBSD Ruby syntax and Debug/Release
  SDK interface validation, C ABI shared build and test-build pass.
  Follow-up matching-source FreeBSD Xvfb Debug/Release full `rake test`
  passes **122 suites, 1,354 cases, 133,294 assertions** per profile;
  owned Xvfb cleanup also passes. The receipts and full logs are
  `build/tmp/about-natural-height-20261020/sal-closure-{debug,release}-20261020*`.
  The correction is not
  included in the frozen Windows source and must be revalidated there.
  This is separate from the prior Windows Debug/Release native passing
  snapshot below.

  **Exact resume:** use an attributable Git-backed, manifest-verified
  source representation to publish a truthful native Windows bundle;
  never synthesize a commit or call an archive a clean Git tree.
  Verify the new internal SAL closure in Windows Debug/Release, then run
  matching-snapshot native acceptance. Retain previous frozen receipts and
  separate unrelated Cocoa UTF-16/physical gates.

- **2026-10-20 Windows automated native and SDK validation pass.**
  Debian UCRT64 cross-builds and Windows 11 x86_64 native runs pass in Debug
  and Release. Each canonical unit run passes **104 suites, 1,197 cases,
  132,008 assertions**, followed by Skia smoke. Each profile also passes five
  trace-free strict ThreadStress repeats with the original two-second native
  readiness bound and explicit no-terminal-failure/no-recovery assertions.
  Native Form positive runs pass **104 suites, 1,198 cases, 132,200 assertions**
  each; deliberate unregister-failure runs reach the injection-only exit **86**.
  Form coverage is the supported creation-width matrix, not runtime resize.

  First-party repairs cover the Windows C++ exception switch, compiler visibility,
  test fixture bootstrap/waitable and asset setup, bounded helper teardown, and
  native owner assignment. The latter validates the HWND owner lookup before
  skipping an equal-owner assignment, avoiding Win32's null-to-null error 1400
  without suppressing real setter failures. Native regression covers repeated
  null/equal owners, attach/change/detach, and invalid/destroyed handles.
  All temporary production tracing was removed.

  Both-profile actual PE export allowlists, canonical DLL/import-library identity,
  C static/shared and public-Ada consumer cross-links pass. Native C static,
  C shared, Ada shared and standalone Skia executables all exit 0. The SDK fix
  retains function/data export semantics without adding public API or changing
  vendor sources. All supervised Windows steps settle without timeout.

  Final FreeBSD Debug/Release thirteen-gate commands pass: **122 suites,
  1,348 cases, 133,171 assertions** each. Guiyom compiler-input SHA256 is
  `07a96e7f6a77b0e59b3ebcba3b44b2c6e41291b46b5461697bb9220737969e2f`.
  Broad repository drift guards still fail because parallel Clair Windows-only
  test files changed during each run; inspected build metadata excludes those
  files from these FreeBSD gates. Relevant captured source inputs and Cim remain
  unchanged. This is not a claim that the entire dependency checkout was frozen.

  Windows uses the preserved Clair `7e85c2d` plus captured WIP and Cim
  `4d03822`, not the concurrently updated FreeBSD Clair checkout. The exact
  1,847-file source manifest is `source-manifest-native-owner2.json` (SHA256
  `6c7197cb03b4da430d9b19ceb0ebe4a299b52c5026570eb1af3faef1341b46fd`).
  Evidence, owned-process receipts, failed diagnostic runs and final bundles:
  `build/tmp/windows-validation-20261019/`, including
  `owner-final-evidence.zip` and `owner-final-freebsd-*`.

  **Exact resume:** automated Windows validation is complete for that snapshot.
  `-SkipDemo` remains partial native acceptance; interactive demo, physical
  presentation/input and the real Windows C-host click/close remain
  operator-owned. Automatic C-host close is macOS-only. Do not infer acceptance
  for later Clair changes from this frozen Windows result.


- **2026-10-19 macOS foreign-C-host lifecycle and both-profile SDK gates pass.**
  The fixture supplies its own AppKit entry and keeps public-C Context lifecycle
  on one worker, with main-thread library bootstrap and join-before-finalize.
  No public API, library scheduler, DCTR/LCBS/EBRA authority or dependency changes
  were required. Modes and supervision are owned by
  [Build System](../build-system.md#c-api-abi-validation).

  Native Debug/Release `c-host-build verify-c-api-abi c-smoke ada-shared-smoke
  verify-ada-sdk-interface verify-theme-boundaries` pass with GNAT 16.1 and
  GPRbuild 26. Both profiles pass three independent automated native-close
  lifetimes, exactly one public `Window_Close` each; early failure, premature
  AppKit stop and unknown-mode negatives exit 1. Premature-stop runs exercise
  the cleanup drain. Every owned process group settles without timeout.
  All ten resulting library, host and C/Ada consumer Mach-O inspections report
  `minos 27.0.1`. Existing duplicate/deprecated-linker and prepared-provider
  search-directory warnings remain visible; they did not prevent these gates.

  FreeBSD Debug/Release canonical thirteen-gate regression/consumer sequences,
  including `c-host-build`, pass: **122 suites, 1,347 cases, 133,166 assertions**
  per profile. The deployment harness now uses fixture-owned GNAT support
  archives and verifies exact host sources/canonical linkage without implicit
  execution; all **50** deployment cases pass on FreeBSD and Mac. Build-runner
  fixtures pass twelve launchers in all three output-root configurations.
  Evidence: `build/tmp/c-host-cocoa-20261019/`, including frozen-source receipts
  and `remote-mac/native-final-audit.json`. The isolated native snapshot retains
  its prior Clair/Cim baseline; unrelated current Windows PathWatch source drift
  is recorded separately, not silently folded into the comparison.

  **Exact resume:** operator-run manual C-host Window/close and presentation
  acceptance remains distinct from this automated native-ingress gate. The
  historical deployment mismatch's cause and any older-macOS support floor
  remain unproven. No further SDK API or scheduler mechanism is selected.


- **2026-10-16 DD-08 Form integration in progress.** Four bounded Form operations
  extend the exact current manifest from 68 to 72 functions: create, single-cell
  adoption, spacing and padding. The existing ownership/status vocabulary and
  Widget lifetime remain unchanged. Ada/C consumer and ABI validation belongs to
  [DD-08](default-ui-density.md#current-checkpoint); older symbol counts below are
  dated checkpoints, not the current export inventory.


- **2026-10-04 macOS deployment build contract implemented and fixture-verified.**
  Guiyom resolves one validated standard `MACOSX_DEPLOYMENT_TARGET` and transports
  it explicitly through its compiler/linker, provider, Skia and current C/Ada
  consumer paths. Existing switch tracking and Skia contract invalidation handle
  changes; prepared dependencies remain read-only. Native host fallback is only
  a local build default, not a supported macOS floor. The owning contract and
  cross-Darwin limits are in [Build System](../build-system.md#macos-deployment-target).
  The historical 28.0-on-27.0 observation motivated this repair; its cause and
  today's installed compiler defaults remain unproven.

  All **45** deterministic deployment fixtures pass, including actual Clair/Cim
  Rake argument assembly and real native GPRbuild parser/switch tracking with a
  recording C driver. The existing ten build runners pass in all three output-root
  configurations. Final canonical FreeBSD debug and release `rake test` under
  owned Xvfb each pass **117/117 suites, 1,104 cases, 9,039/9,039 assertions**,
  zero errors/diagnostics and exit 0. Both also pass `demo-build
  verify-ada-sdk-interface verify-theme-boundaries verify-c-api-abi c-smoke
  ada-shared-smoke systray-test systray-acceptance-build`. Before/after native
  source manifests match for Guiyom, Clair and Cim. Evidence:
  `build/tmp/darwin-deployment/final-reviewed/receipt.json`, profile logs and source manifests;
  the deployment and runner fixture logs are recorded alongside them.
  Independent design/implementation review found no remaining blocker after the
  ld64 alias and equivalent-version operand corrections. No runtime ownership,
  public C/Ada API, Protocol or formal-model changes were made.

  The native deployment, both-profile SDK and automated foreign-host gates
  subsequently passed at the 2026-10-19 checkpoint above; that checkpoint owns
  the remaining manual acceptance and support-floor limits.

- **2026-10-01 Linux debug revalidation:** canonical `rake test-build` and
  `rake verify-c-api-abi c-smoke` pass at source `51092f8`, including static/shared
  C consumer execution. Isolated Xvfb full regression passes **113/113 suites,
  943 cases, 5,363/5,363 assertions**, with zero errors or diagnostic failures.
  The stale duplicated Clair link-policy description in `docs/build-system.md`
  now references its existing provider-owned dependency contract. This is a
  documentation consistency correction; no library, ABI, or ownership changes
  were made. The companion lifetime reference now distinguishes Widget destruction
  from potentially deferred physical reclamation, and package-boundary wording
  retains PPCA-B10 installation work without treating canonical `libguiyom` identity
  as unresolved. The macOS SDK exact resume below and all native/operator gates
  remain unchanged. Logs: `build/tmp/autonomous-debug-{build,xvfb,c-sdk}-20261001.log`.

- **2026-10-01 build-tree Ada consumer handoff:** the dependency-metadata
  convergence now covers top-level consumers that prepare Clair/Cim once.
  Absolute external roots are validated and consumed read-only, and static
  Guiyom builds publish `guiyom-static-consumer.json` with provider-owned GPR
  externals and binder ALI search directories. This removes the need for a
  downstream build to replace Guiyom's dependency task or duplicate its
  Skia/GPR link policy. Release `x86_64-pc-linux-gnu` `c-static` passes with
  Nimf-owned prepared roots and produces valid C plus Ada consumer metadata.
  This is a build-tree integration contract only; it does not widen the Ada SDK
  package allowlist or alter the macOS SDK exact resume below.

- **2026-10-01 dependency-metadata convergence:** current Cim separates
  library kinds under its provider-owned output layout, so the former Guiyom
  `CIM_STATIC_LIB` flat-path assumption could consume a stale archive or fail a
  clean build. Guiyom no longer names Cim or Clair archive paths for the C
  dependency closure. One `static-pic` selection now feeds provider preparation
  and imported GPR externals, while static/shared C linkage queries the selected
  Cim `cim.pc` in an isolated pkg-config search path. Cim's
  `Requires.private: clair` edge now owns the exact Cim archive, the Cim -> Clair
  relation, Clair native dependencies, and the matching target Ada runtime.
  Consequently cross-target static metadata no longer needs the duplicate
  `GUIYOM_GNAT_LIB_DIR` input.
  A clean release dependency build under `build/tmp/` produced only
  `.../static-pic/libcim.a` plus `cim.pc`; the exact Nimf-reported
  `x86_64-pc-linux-gnu/release` dependency preparation and metadata query also
  pass. Native Linux debug `verify-c-api-abi c-smoke` passes after the final
  change, covering static/shared link and execution. Windows UCRT dependency
  preparation and Cim metadata resolution pass and include the selected Windows
  Clair/native/GNAT closure; the full Windows `c-static` recheck is blocked in
  the Sonbal environment by the existing required
  `GUIYOM_SKIA_WIN_VC/SDK/CLANG_WIN` inputs before Guiyom linking. A release
  Linux C rerun was intentionally cancelled when it began a 944-object Skia
  rebuild; release dependency/metadata evidence is complete, but no new release
  Guiyom C-link claim is made. This build-contract repair does not change the
  macOS SDK **Exact resume** below.

- **2026-09-28 macOS SDK artifact repair complete:** the native attempt exposed
  missing matching-toolchain `gnatls` discovery, missing QuartzCore and GNAT
  compiler-runtime static linkage, unenforced GPR restricted exports, and an
  unusable automatic `adalib` runtime search path. Rake now uses its selected
  GNAT toolchain, publishes the complete static closure, gives ld64 the existing
  compiler-derived Ada+C allowlist, and records the real runtime path. Native
  `rake c-libraries c-host-build verify-c-api-abi`, `rake c-smoke`, and
  `rake ada-shared-smoke` pass in debug. Mach-O checks confirm the 60-function C
  boundary, the full generated Ada+C export boundary, dynamic C/Ada linkage and
  absence of embedded Guiyom Ada definitions in the Ada consumer. Ruby syntax and
  diff checks pass. The current native full regression, including C Host Context,
  passes 96/96 suites and 4,294/4,294 assertions (Text Input owns that run).
  This is artifact/basic-consumer acceptance, not external AppKit host acceptance.
  DCTR/LCBS/EBRA review found no runtime authority change; the shared symbol
  generator and existing smoke gates were extended without a packaging framework
  or duplicate symbol inventory.
  The current checkpoint above owns subsequent both-profile deployment/SDK and
  foreign-host results, remaining manual evidence and support limits. Existing
  duplicate-library/deprecated linker warnings are not a production-support claim.
- Status: CAPI-01 through CAPI-06 are complete at their recorded checkpoints.
  CAPI-07 now implements maintained-consumer C access for auxiliary Window creation
  and live client-size requests. Production adaptation, deterministic test source,
  fixed-width ABI surface, and focused warning-as-error compilation are complete;
  canonical macOS linked/runtime artifact evidence now passes as recorded above.
  The earlier dependency/cross-build convergence blocker is closed. CAPI-04A
  separates standalone-library bootstrap from Guiyom Runtime ownership, CAPI-04B
  defines the explicit host contract, CAPI-04C implements that owner/status
  surface, CAPI-04D adds the minimum context-owned Window facade, and CAPI-04E
  passes authorized native Wayland host lifecycle acceptance. FreeBSD 15.1 X11
  native SDK acceptance is also complete after the first native pass exposed and
  repaired the shared-export-control gap described below. Windows native SDK
  acceptance remains deferred and is not implied by the Linux/FreeBSD results.
- The current public C header is `include/guiyom.h`; Ada-side exported API
  ownership remains under `Guiyom.C`. PPCA-06D3 unified the former separate C
  aggregate into the canonical `guiyom.gpr`: Ada and C consumers now link the
  same `libguiyom`, while `rake c-static`, `rake c-shared`, and `rake c-smoke`
  remain the reproducible C build/link checks. `Guiyom_C_Runtime` remains only a
  constituent that supplies explicit C bootstrap symbols.
- WCNA-01 through WCNA-05 later revised selected unreleased C names in place,
  with no compatibility aliases: structural adoption is
  `guiyom_widget_add_child` / `guiyom_window_add_child`; Box proportional state uses
  `guiyom_widget_layout_box_set_child_grow_weight` /
  `guiyom_widget_layout_box_get_child_grow_weight`; and Radio Group lifecycle begins
  with `guiyom_radio_group_create`. That completed naming pass used the then-current
  57-symbol surface.
- WCR-02 corrected the unreleased Window creation signature in place at that
  checkpoint to `(context, width, height, title, window_out)`, with width/height as
  initial logical client extent and no creation-time absolute `x/y`. CAPI-07 later
  revises that same unreleased function in place rather than adding a compatibility
  alias: it adds a fixed semantic role and required `accepted_out` while preserving
  the initial-client-size and no-initial-placement contract.
- WCR-06 and N12-B4 originally kept live position and usable-area observation out of
  C because no maintained C consumer existed. The maintainer explicitly supplied
  that concrete C requirement on 2026-09-21, so CAPI-06 added exactly
  `guiyom_context_query_usable_area` and `guiyom_window_request_position`, raising the
  then-current manifest to 59 functions without aliases or new ownership machinery.
  CAPI-07 adds only `guiyom_window_request_client_size` and revises the unreleased
  `guiyom_window_create` signature in place, so that checkpoint manifest was **60 function
  symbols**.
- `guiyom_context_query_usable_area` returns a fixed 40-byte caller-owned value.
  C call status remains separate from the four Ada semantic query outcomes
  Available/Unavailable/Unsupported/Failed. `guiyom_window_request_position`
  retains the existing `guiyom_status_t` vocabulary and reports backend capability
  through required `accepted_out`; false is explicit unsupported capability, not
  successful native movement.
- CAPI-05 itself added no function symbol. `include/guiyom.h` exposes the
  backend-neutral Font Weight/Style/Stretch value vocabulary and caller-owned
  `guiyom_font_description_t`; `Guiyom.C` mirrors the native C representation.
  Weight uses the common OpenType 100..900 anchors and Stretch uses
  `usWidthClass` 1..9. The function manifest at CAPI-05 completion was 57 symbols;
  CAPI-06 later raised it to 59 and CAPI-07 raised that unreleased checkpoint surface to
  60.
- CAPI-01 found two build-graph defects before any API expansion: the aggregate
  interface list named a nonexistent Wayland callback package, and the C runtime
  wrapper shared `src/c` source ownership with `Guiyom_Objects`. The runtime
  wrapper now lives in `src/c/runtime`, owned only by `Guiyom_C_Runtime`.
- Linux/FreeBSD DRM native input callbacks now cross the C ABI through
  `Guiyom.C.DRM_Callbacks`. That target adapter owns the exported C symbols and
  forwards into internal `Guiyom.Display.DRM` handlers, so the canonical library
  can anchor the callback object without exposing a concrete Display backend as
  an Ada SDK interface.
- `rake c-smoke` now builds and executes both a static C consumer and a shared C
  consumer. The shared library also links with `-Wl,-z,defs`, so unresolved
  callback symbols fail the build rather than escaping into the SDK artifact.
  Current debug/release warning-as-error test builds, demo build, and
  static/shared `rake c-smoke` pass. The current restricted full regression has
  90 suites, 505 executed cases, and 2,563/2,563 passing assertions; its 21
  errors are only the existing XCB authorization boundary. Xvfb reaches 89/90
  suites and 3,244/3,245 assertions, with only the known `Tests.Thread_Stress`
  native-size observation prerequisite failure.
- FreeBSD 15.1 native SDK acceptance is complete. The first pass correctly
  rejected the shared artifact because FreeBSD GPRbuild did not apply
  `Library_Symbol_Policy => "restricted"`; internal DRM/Wayland callback/helper
  symbols remained dynamically exported. The build now uses the same generated
  Ada+C allowlist to emit an explicit anonymous GNU/LLD version script for both
  Linux and FreeBSD, removing ELF export correctness from platform-specific
  GPRbuild symbol-policy support. After that repair, authorized FreeBSD X11
  validation passes `rake c-smoke`, `rake ada-shared-smoke`, and `rake c-host-build`.
  The resulting real C11 `host-smoke` ran with `XDG_SESSION_TYPE=x11`, no
  `WAYLAND_DISPLAY`, and `DISPLAY=:0.0`; its native Window appeared, operator close
  delivered `Window_Close`, ordered teardown printed
  `Guiyom C host acceptance passed.`, and the process exited 0. Linux
  `ruby -c Rakefile`, `rake c-smoke`, `rake ada-shared-smoke`,
  `rake verify-c-api-abi`, and `rake test-build` also remain clean after the repair.
  Windows native SDK acceptance remains pending.
- A follow-up operator interaction found a test-fixture UX/coverage defect in
  `host_smoke.c`: the centered child was a real Button labelled as a close
  control, but the fixture had registered only the Window-level `Window_Close`
  callback, so clicking the Button could never terminate the acceptance loop.
  This does not invalidate the already observed FreeBSD Window-close lifecycle
  acceptance. The fixture now wires the existing public C Widget event listener
  before child ownership transfer so a mouse-button release on the centered Button
  requests the same orderly host teardown as the Window close event. No production
  Widget, backend, protocol, or C ABI surface changed. Linux warning-as-error
  `rake c-host-build` and static/shared `rake c-smoke` pass with the correction.
  Authorized FreeBSD 15.1 X11 follow-up then clicked the centered Close button;
  the fixture observed the close request, performed ordered host teardown, printed
  `Guiyom C host acceptance passed.`, and exited 0. The follow-up fixture gate is
  complete.
- CAPI-02 now makes the public header and built libraries mechanically
  auditable as one ABI surface. `tests/c-api/public-symbols.txt` owns the exact
  current public function names; Rake rejects header/manifest drift, verifies
  every expected static/shared symbol, and requires the C smoke translation unit
  to
  reference every public function with an explicit function-pointer type under
  warnings-as-errors. The smoke also creates and destroys a real Button.
- That executable smoke exposed one real ABI defect: `guiyom_widget_destroy` was
  exported from Ada with an `in out` address parameter, so the generated code
  expected a pointer-to-handle while `include/guiyom.h` correctly models an
  opaque handle value. The Ada export now accepts the handle by value; the C
  smoke passes and disassembly confirms the extra pointer dereference is gone.
- CAPI-03A closes the first memory boundary: returned C strings now have the
  additive `guiyom_string_free` release API. Static and shared C smoke consumers
  create a Text_Field, retrieve/verify its allocated text, release it through the
  SDK, and destroy the Widget. Direct caller `free()` is no longer the public
  contract, avoiding cross-runtime heap coupling.
- CAPI-03B closes Radio_Group ownership structurally. Managed groups now carry
  reference-counted lifetime; each attached Radio_Button owns one group
  reference, destruction detaches membership before releasing it, and selection
  snapshots retain live peer Widgets before dropping the group mutex. The C API
  adds `guiyom_radio_group_ref` / `guiyom_radio_group_unref`, so callers may
  release their initial reference before grouped buttons are destroyed.
- CAPI-03C establishes a narrow foreign-scalar rejection rule without weakening
  fail-fast ownership/lifecycle contracts. List_View now exposes an internal
  `try_set_selected_index` transaction for foreign callers; the C setter rejects
  negative and out-of-range indices without changing selection, and malformed
  splice scalars are rejected before `Positive`/`Natural` conversion.
- CAPI-03D closes callback/user-data ownership and callback-value semantics. C
  listeners now store the exact C function pointer rather than transmuting it
  through `System.Address`; null handlers and invalid event tags use the existing
  listener-ID-0 rejection sentinel. Listener removal closes new admission and
  clears registry-held callback/user-data values, but is explicitly not a join
  for an already admitted callback.
- List_View C adapters require all three callbacks at construction and preserve
  the exact external `user_data` while any adapter reference remains. Negative
  `get_count` results and null row Widgets are documented fail-fast callback
  contract violations rather than silent empty-list/skip fallbacks. Foreign
  callbacks must return normally; Guiyom does not claim portable containment of
  C++/SEH/`longjmp`-style unwinding through a C function pointer.
- Deterministic Ada tests exercise listener consume semantics, registration
  sentinels, exact `user_data`, adapter lifetime after caller unref, one-based
  binding, and invalid callback return domains. Static/shared C smoke also
  invokes a real C `get_count` callback after caller adapter unref.
- CAPI-04A completes the bootstrap semantic audit. `guiyom_init` and
  `guiyom_finalize` now call only the generated standalone Ada-library binder
  initialization/finalization routines; the no-op Ada
  `guiyom_runtime_initialize` / `guiyom_runtime_finalize` exports are removed.
  No process-global run-loop entry point is exported; application hosting is
  expressed only through explicit Context ownership and bounded iteration.
- CAPI-04B/04C establish the first explicit C application host. The public
  manifest now contains 52 functions, adding `guiyom_context_create`,
  `guiyom_context_destroy`, and `guiyom_context_iterate`. One context owns a
  target-selected Default Runtime owner, an explicit Session lease, a Clair Event
  Loop, and a `Session.Event_Source`; no mutable current-context state exists.
  Bounded iteration and teardown obey the Event Loop creating-thread affinity.
- `guiyom_status_t` is a fixed signed-32-bit Guiyom vocabulary rather than an
  exported Clair enum. Session lifecycle operations retain their first non-OK
  Clair status owner-locally so existing Ada exception surfaces do not erase
  failure provenance before C translation. Failed construction/destruction keeps
  a non-null context only when cleanup ownership remains.
- CAPI-04D extended the checked manifest with a distinct
  `guiyom_window_t` facade: create/destroy, child attach, visibility, and Window
  listener add/remove. The facade wraps generational `Window.Handle` state rather
  than pretending a Window is an owning `guiyom_widget_t`. Host-local protected
  accounting rejects Context teardown while a Window facade or admitted host
  operation remains. Per-Window call accounting prevents a successful destroy
  from racing an already-admitted facade operation.
- `guiyom_window_add_child` requires an unattached child and reports structural
  ownership separately from operation status. This closes the post-attach
  invalidation-failure ambiguity: once `ownership_transferred_out` is true the
  caller cannot free the child even if a later step reports failure.
- PPCA-06 extends that same first-release rule to `guiyom_widget_add_child` and
  `guiyom_widget_expander_set_content`: both now return `guiyom_status_t` plus a
  required `ownership_transferred_out`. A non-null adopted child must be live and
  unattached, and structural ownership mutation of one child is caller-serialized.
  The output is cleared before validation and remains authoritative across a
  post-adoption failure; uncertain post-failure observation fails safe to true.
  Expander null-content clearing transfers no new child ownership. Deterministic
  FFI tests inject failures after both Widget and Expander adoption.
- `Tests.C_Host_Context` deterministically covers malformed arguments,
  owner-thread iteration, wrong-thread teardown retention, exact Runtime lease
  ownership, injected initialization failure rollback/reuse, Window lifetime
  blocking Context teardown, child transfer, visibility, listener registration,
  and final Window/Context release. Current Linux warning-as-error `test-build`,
  `demo-build`, and static/shared `c-smoke` pass. Restricted regression registers
  80 suites, executes 428 cases, and passes 2,241/2,241 assertions; the same 21
  XCB authorization errors remain.
- CAPI-04E native Linux acceptance is complete. The corrected host fixture was
  run in the authorized Wayland desktop session with `XDG_SESSION_TYPE=wayland`,
  `WAYLAND_DISPLAY=wayland-0`, and `DISPLAY=:0`; a native Window appeared and
  remained available, operator close delivered `Window_Close`, ordered teardown
  completed, `Guiyom C host acceptance passed.` was printed, and the process
  exited 0. FreeBSD X11 native SDK acceptance is also complete as recorded above.
  This was the pre-CAPI-06 platform resume point. The concrete 2026-09-21 C
  consumer requirement later reopened only usable-area observation and live
  position. Current CAPI-06 evidence resume is recorded in its section below;
  Windows native SDK acceptance remains the next platform-only gate.

## Goal

Provide a stable C boundary that non-Ada consumers can compile, link, and use
without depending on Guiyom's internal Ada package hierarchy. Public ownership,
lifetime, callback, and memory rules remain defined by
`../C-API-OWNERSHIP-AND-LIFETIME.md`.

The C API is an external compatibility surface. Internal package names, concrete
Display backends, vendor bindings, and generated protocol implementation details
are not part of that surface merely because the standalone library contains
their code.

## CAPI-01. Standalone SDK Closure

Status: implemented; Linux deterministic validation complete.

Requirements:

- every production source has one compilation owner;
- the C standalone runtime wrapper is compiled exactly once and is absent from
  the ordinary Ada-facing aggregate library;
- target C-to-Ada callbacks needed by included native C code are anchored
  through narrow `Guiyom.C` adapters rather than exporting concrete backend
  packages;
- static and shared C consumers both link from `include/guiyom.h`; and
- shared SDK construction rejects unresolved symbols.

Current result:

- `src/c/runtime/guiyom-c-runtime.c` is owned only by `Guiyom_C_Runtime`;
- the stale nonexistent Wayland callback interface entry is removed;
- Linux/FreeBSD DRM callbacks are owned by `Guiyom.C.DRM_Callbacks`; and
- `rake c-smoke`, `rake test-build`, and `rake demo-build` pass on Linux.

## CAPI-02. Header / Export Synchronization

Status: implemented; Linux deterministic validation complete.

Build deterministic ABI checks around the existing API before adding breadth:

- compile a C translation unit that takes the address of every public function
  in `include/guiyom.h` with the declared function type;
- verify every expected public function symbol is present in static and shared
  SDK artifacts;
- keep an explicit expected public-symbol set so accidental omission is caught;
- do not interpret GNAT runtime symbols or internal native callback symbols as
  public SDK API merely because they are present in a binary;
- preserve the existing size-policy layout assertions and add fixed-size/layout
  assertions whenever another public record becomes ABI-visible; and
- keep the check target-independent where possible, with target-specific symbol
  spelling handled only at the build-tool boundary.

Current result:

- `tests/c-api/public-symbols.txt` established the public manifest at 46
  functions; later additive CAPI-03 ownership APIs extend the same checked
  manifest without changing the synchronization mechanism;
- `rake verify-c-api-abi` rejects header/manifest drift and missing public
  symbols in either standalone artifact;
- `rake c-smoke` compiles explicit C function-pointer assignments for every
  public function with `-Wall -Wextra -Werror` on the current GCC/Clang-style
  host path, then runs static and shared consumers;
- the smoke executes Button create/destroy so the opaque handle destroy ABI is
  exercised rather than only linked; and
- `guiyom_widget_destroy` now matches the public by-value opaque handle
  declaration instead of expecting an undocumented pointer-to-handle.

Completion requires the static/shared smoke checks plus the ordinary
warning-as-error build to pass.

## CAPI-03. Ownership, Error, and Memory Boundary Audit

Status: complete on Linux deterministic validation. CAPI-03A string allocator,
CAPI-03B Radio_Group ownership, CAPI-03C foreign-scalar rejection, and CAPI-03D
callback/user-data boundaries are complete. FreeBSD native acceptance is complete;
Windows native acceptance is still tracked separately below.

Audit each exported operation against the documented external contract:

- classify opaque handles as owning, transferred, retained/shared, or borrowed;
- verify no Ada exception crosses a C ABI boundary for APIs that promise status
  reporting or foreign-input validation;
- reconcile legacy no-op/fail-fast behavior with the documented contract rather
  than silently normalizing all APIs;
- verify callback lifetime and arbitrary external `user_data` ownership; and
- keep allocated-string release inside the SDK. `guiyom_string_free` is now the
  public release operation so dynamic-library callers do not depend on sharing
  the allocator's C runtime heap.

CAPI-03A current result:

- both public string getters direct callers to `guiyom_string_free`;
- the release implementation uses the same `Interfaces.C.Strings` allocator
  family as the getters and accepts null;
- the public manifest reached 47 functions at CAPI-03A; and
- static/shared `rake c-smoke` exercises allocation, value verification, SDK
  release, and Widget destruction under warnings-as-errors.

CAPI-03B current result:

- `Guiyom.Widget.Radio_Button.Managed_Groups` gives heap-managed groups one
  caller reference plus one retained reference per attached Radio_Button;
- `Radio_Button.on_destroying` removes the exact membership and releases the
  button-owned group reference before Widget storage can be reclaimed;
- single-selection snapshots take `retain_live` barriers for peer buttons while
  the group mutex still protects the membership vector, then release the mutex
  before calling peer Widget methods;
- `guiyom_radio_group_ref` / `guiyom_radio_group_unref` expose shared ownership
  to C callers, bringing the public manifest to 49 functions;
- static/shared C smoke releases caller group references before destroying the
  Radio_Button, proving the button-owned retain keeps the group alive; and
- `Tests.Radio_Button_Lifecycle` verifies exact managed reference/member counts,
  single-selection behavior, peer destruction, stale-member removal, and final
  release. Restricted full regression now registers 78 suites, executes 405
  cases, and passes 1,906/1,906 assertions; the 21 remaining errors are only the
  existing XCB authorization boundary.

CAPI-03C current result:

- direct Ada `List_View.set_selected_index` keeps its documented fail-fast
  out-of-range semantics, while the C boundary uses `try_set_selected_index` to
  reject an unrepresentable/unsupported foreign request without state change;
- negative List_View indices are rejected before `Natural` conversion;
- List_View splice updates reject non-positive positions and negative
  removed/added counts before Ada subtype conversion, while representable but
  semantically inconsistent splices remain contract violations; and
- `Tests.FFI_Adapter_Lifecycle` now creates a real C-facing List_View, releases
  the caller adapter reference, verifies malformed integer requests preserve
  selection, and confirms Widget destruction releases the retained adapter. The
  restricted full regression remains at 78 suites, now executes 406 cases, and
  passes 1,911/1,911 assertions with only the same 21 XCB authorization errors.

CAPI-03D current result:

- C listener registry entries retain the typed `C_Event_Handler` directly; the
  previous unchecked conversion through `System.Address` is removed;
- null listener callbacks and invalid event tags are rejected with listener ID 0,
  while invalid event tags on removal are a documented no-op boundary;
- listener `true` returns consume dispatch, exact caller `user_data` is preserved,
  and removal clears registry-held callback/context values while already-admitted
  callback lifetime remains caller-synchronized;
- all List_View adapter callbacks are required, their function pointers and
  `user_data` remain borrowed through final adapter release, and caller unref does
  not end that lifetime while a List_View retains the adapter;
- negative item counts and null row Widgets are explicit callback contract
  violations rather than implicit `Natural` conversion failures or silent
  fallback; and
- `rake test-build`, `rake demo-build`, and static/shared `rake c-smoke` pass.
  The restricted full regression registers 79 suites, executes 424 cases, and
  passes 2,217/2,217 assertions. `Tests.Ffi_Adapter_Lifecycle` and
  `Tests.Listener` both pass; the remaining 21 suite errors are solely the known
  Sonbal XCB authorization boundary.

CAPI-03 is complete at this deterministic Linux checkpoint. CAPI-04 is the next
C API implementation unit.

## CAPI-04. Functional Runtime Surface

Status: complete at the Linux checkpoint; CAPI-04A through CAPI-04E accepted.

CAPI-04A result:

- `guiyom_init` / `guiyom_finalize` are standalone Ada-library bootstrap calls
  only. They do not own a Guiyom Runtime, Session, Window, Display, Renderer, or
  event loop;
- the old no-op Ada exports `guiyom_runtime_initialize` and
  `guiyom_runtime_finalize` are removed rather than being mistaken for semantic
  Runtime lifecycle;
- PPCA-06 later removed the unreleased no-op `guiyom_run` tombstone rather than
  freezing a compatibility-only symbol; application hosting remains explicit;
- static/shared C smoke and `rake test-build` / `rake demo-build` remain the
  validation boundaries for the standalone C bootstrap; and
- the restricted full regression remains at 79 suites and 424 cases with
  2,217/2,217 assertions passing; the only 21 suite errors are the known Sonbal
  XCB authorization boundary.

CAPI-04B host-owner contract defines the existing opaque `guiyom_context_t` as
one caller-owned application host, never a hidden current context. Implementation
evidence in CAPI-04C refines the composition so the host directly owns one
target-selected `Default_Runtime.Owner` and gives its Runtime explicitly to one
Session. This preserves status-returning Runtime failure provenance before the
legacy no-argument Session compatibility wrapper can translate failures into Ada
exceptions. The host also owns one Clair Event Loop and one
`Session.Event_Source` adapter. It is driven through bounded iteration; arbitrary
foreign-loop attachment remains deferred rather than leaking target-specific
fd/HANDLE details.

CAPI-04C result:

- `guiyom_context_create`, `guiyom_context_destroy`, and
  `guiyom_context_iterate` extend the checked public manifest from 49 to 52
  functions;
- creation order is Event Loop -> target-selected default Runtime -> explicit
  Session -> Event Source. Destruction/rollback reverses that order and retains a
  non-null caller context whenever cleanup ownership remains. This retention
  permits retry only under the existing lifecycle/readiness conditions; it does
  not make a quarantined Session resumable. The implemented Ada-only
  [Session lifecycle observation](../architecture/runtime-model.md#6-session-lifecycle-and-display-recovery)
  adds no C query and does not replace separate lifetime receipts;
- `guiyom_status_t` defines eight fixed 32-bit result classes without exposing
  Clair numeric values or global/TLS error storage;
- Session records the first non-OK Clair status of each lifecycle attempt under
  its existing owner-local lifecycle lock. C translation consults that status
  before classifying an exception, preserving resource/external/internal failure
  provenance without string parsing;
- iteration rejects negative timeouts, clears its output before validation, and
  maps Clair owner-thread rejection to `GUIYOM_STATUS_INVALID_STATE`;
- wrong-thread destruction fails before consuming Event Source, Session, Runtime,
  or Event Loop ownership, so the original thread can complete teardown;
- deterministic `Tests.C_Host_Context` uses the Reference Display Provider to
  verify malformed inputs, one Runtime lease, bounded iteration, wrong-thread
  rejection/retention, injected `INTERNAL_ERROR` rollback with no leaked Display
  instance, reuse after rollback, and successful final release; and
- `rake test-build`, `rake demo-build`, and static/shared `rake c-smoke` pass.
  Restricted `rake test` registers 80 suites, executes 427 cases, and passes
  2,231/2,231 assertions; the 21 suite errors remain solely the known Sonbal XCB
  authorization boundary.

CAPI-04D result:

- `guiyom_window_t` is a heap-owned C facade around the existing generational
  `Window.Handle`, never a raw Window Widget ownership alias;
- six functions extend the public manifest from 52 to 58 entries: Window
  create/destroy, child attach, visibility, and listener add/remove;
- host-local protected accounting admits Context iteration/Window creation and
  counts live Window facades. Context teardown begins only when both counts are
  zero, so Session/Event Loop storage cannot disappear underneath a facade;
- each Window facade separately serializes ordinary calls against destruction. A
  failed destroy retains a closing facade for retry while blocking new calls;
- child attach accepts only an unattached Widget and has a required ownership
  result independent from status so a failure after structural attach cannot
  trick the caller into double destruction;
- Window event callbacks reuse the established typed callback/user-data lifetime
  contract. Their sender is the borrowed underlying Window Widget for the
  callback duration, not the owning C Window facade; and
- deterministic Reference Provider coverage in `Tests.C_Host_Context` proves
  invalid extent rejection, Context lifetime retention, child transfer,
  visibility, listener registration/removal, Window destruction, and final
  Context release. `rake test-build`, `rake demo-build`, and static/shared
  `rake c-smoke` pass; restricted full regression executes 428 cases and passes
  2,241/2,241 assertions with only the known 21 XCB authorization errors.

CAPI-04E fixture preparation is complete. `tests/c-api/host_smoke.c` is a real
standalone C11 consumer that uses only `include/guiyom.h`: it bootstraps the SDK,
creates a Context and Window, creates/attaches a Button with explicit ownership
transfer, registers a `Window_Close` callback, shows the Window, drives bounded
100 ms Context iterations for at most 60 seconds, and then tears down Window,
Context, and standalone-library runtime in dependency order. The fixture reports
public `guiyom_status_t` failures and cannot wait forever. `rake c-host-build`
links it statically under warnings-as-errors to
`build/c-api/bin/<target>/<profile>/host-smoke`; the current Linux build passes.

The first authorized Linux desktop execution on 2026-09-05 exposed a real
acceptance failure rather than a user-action timeout. Context creation, Window
creation, child transfer, listener registration, and the visibility request all
returned success, but no native Window appeared and no `Window_Close` arrived
before the bounded 60-second deadline; the fixture exited 1. Its former
`window is visible` message was therefore incorrect: that point proves only that
Guiyom accepted the logical visibility request. The fixture now says so explicitly
and prints `XDG_SESSION_TYPE`, `WAYLAND_DISPLAY`, and `DISPLAY` before bootstrap so
the selected Unix backend can be established from operator evidence.

Read-only comparison after the failure found no semantic distinction between the
demo's `Clair.Event_Loop.run` and the C host's repeated `iterate`: `run` itself is
a loop over the same `iterate` primitive. The explicit-Runtime Session overload
also converges on the same Session channels, Display creation, bootstrap event,
and Renderer startup as the compatibility overload. Wayland's xdg setup already
performs the required initial null-buffer `wl_surface_commit`, and the installed
xdg-shell/xdg-decoration protocol definitions place role/decor configure state in
the configure sequence completed by `xdg_surface.configure`. Do not patch those
boundaries on speculation.

The authorized diagnostic rerun establishes the selected backend and removes the
suspected native-path ambiguity. The environment was `XDG_SESSION_TYPE=wayland`,
`WAYLAND_DISPLAY=wayland-0`, and `DISPLAY=:0`; the client trace shows Wayland
surface creation, initial null-buffer commit, fractional scale 240/120, toplevel
configure, `xdg_surface.configure` acknowledgement, creation of a 984x548 SHM
buffer for the 492x274 logical surface at scale 2, viewport destination 492x274,
and final buffer attach/damage/commit. The trace therefore reaches the complete
native presentation submission path before teardown.

The actual defect was in the acceptance fixture's time bound. It treated 600
calls with a 100 ms *maximum wait* as 60 seconds of elapsed time. `iterate`
returns immediately whenever work is ready, so those calls can be consumed in a
small fraction of 60 seconds. In the diagnostic trace the final presentation
commit was followed almost immediately by the fixture's self-declared timeout
and teardown, leaving no stable operator observation window. This is not a C API
or Wayland backend failure.

The fixture now measures an actual 60-second deadline with a monotonic clock and
passes only the remaining time, capped at 100 ms, to each Context iteration.
Linux `rake c-host-build` passes under `-Wall -Wextra -Werror`; the same C source
also passes warning-as-error syntax checking with the installed UCRT64 MinGW
compiler. The corrected fixture then passed authorized native Wayland acceptance
on 2026-09-05: the Window appeared and remained available, operator close
produced `Window_Close`, ordered teardown printed
`Guiyom C host acceptance passed.`, and the process exited 0. CAPI-04 is complete
at the Linux checkpoint. Do not change the Wayland backend based on the earlier
fixture bug. FreeBSD 15.1 X11 native SDK acceptance is now complete, including
static/shared C smoke, external Ada shared-library use, the repaired shared-export
boundary, and the real C host lifecycle. Windows remains the next platform gate
unless a concrete consumer-driven defect appears first.

## CAPI-05. C Font Semantic Value Contract — Complete

Trigger: a concrete non-Ada consumer now requires the already-public
`Guiyom.Fonts.Description` semantics from C. This qualifies for C API expansion
under the minimum-design rule; the public contract itself remains application-
and consumer-neutral.

Scope is deliberately value-only:

- define fixed-width C semantic tags for Weight, Style, and Stretch;
- use the nine common OpenType Weight anchors as their numeric values
  (`100..900`) rather than Ada enum ordinals;
- use the OpenType `usWidthClass` values `1..9` for Stretch;
- define one caller-owned `guiyom_font_description_t` POD containing family,
  logical size, and those three semantic tags;
- keep family storage caller-owned and borrowed by the value rather than adding
  a Font allocator/lifetime protocol; and
- mirror the C ABI representation in `Guiyom.C` without exposing Ada enum
  ordinals or `Unbounded_String` representation.

No exported runtime function is required for this slice: no current Guiyom C
operation consumes a Font Description, so a constructor/free/setter/validation
API would add runtime mechanism without a corresponding operation. Future C
operations that accept the POD must validate the documented foreign-value domain
before Ada conversion and preserve the repository failure model.

Non-goals: no heap-owning Font Description handle, refcount, setters, font
manager/cache, numeric `1..1000` escape hatch, variable-font axes, compatibility
aliases for an external legacy vocabulary, or C Text Layout API expansion.

Validation covers fixed scalar widths, standard numeric identities, field
ordering, default initialization, Ada/C semantic parity, static/shared C
consumer compilation/execution, and the ordinary warning-as-error regression
gates. Because no function symbol is added, the public function manifest must
remain unchanged.

Result (2026-09-17): complete. The public header and `Guiyom.C` expose the same
fixed-width value vocabulary without any new runtime state or exported function.
`Tests.Font_Values` exhaustively maps all 9 Weight, 3 Style, and 9 Stretch values
across the Ada/C boundary; the C11 static/shared smoke asserts the standard
numeric identities, scalar widths, field ordering, and default initializer. A
C++17 warning-as-error header smoke also accepts the value initializer.

Debug/release warning-as-error `test-build` and static/shared `c-smoke` pass;
`verify-c-api-abi` confirms the 57-function symbol manifest is unchanged,
`verify-ada-sdk-interface` passes, and debug `demo-build` passes. Restricted
debug/release full runs each execute 109 suites / 718 cases with 3,485/3,485
assertions passing and diagnostics failure 0; the 22 suite errors are the
unchanged headless XCB/peer environment boundary. No native UI acceptance is
required because this slice adds only caller-owned values and no runtime/native
operation.

## CAPI-06. Usable Area And Window Position Consumer Parity

Status: **implementation and compile-time C/Ada ABI validation complete; focused
runtime and built-artifact ABI evidence pending external blockers** as of
2026-09-21.

Trigger: a concrete maintained C consumer now requires exact C access to the
already-public Ada `Guiyom.Session.query_usable_area` and
`Guiyom.Widget.Window.request_position` semantics. This satisfies the maintained-
subset rule that previously deferred both operations.

The minimum public surface is:

```c
guiyom_status_t guiyom_context_query_usable_area (
  guiyom_context_t                  *context,
  int64_t                            x,
  int64_t                            y,
  guiyom_usable_area_query_result_t *result_out);

guiyom_status_t guiyom_window_request_position (
  guiyom_window_t *window,
  int64_t          x,
  int64_t          y,
  bool            *accepted_out);
```

Usable-area observation reuses the Context-owned Session rather than exposing a
second Session handle. The result is a fixed 40-byte caller-owned POD with one
32-bit semantic status, one explicit zeroed reserved field, and four signed
64-bit logical rectangle values. Available/Unavailable/Unsupported/Failed remain
distinct. Non-Available results publish a zero rectangle, and no monitor/output
identity or native resource crosses the C boundary.

Window position reuses the existing `guiyom_window_t` call admission and Ada
Window/DCTR/LCBS/EBRA control path. `accepted_out` is required and cleared before
ordinary handle validation. `GUIYOM_STATUS_OK` plus false means the current
Display does not support absolute positioning and therefore committed no target;
true means the Ada request was accepted. No new `UNSUPPORTED` C status is needed
because unsupported capability is an operation result, not an FFI/lifetime
failure.

Both calls preserve existing destruction serialization. Context operation
accounting pins the Session owner during usable-area observation; Window call
accounting prevents successful facade destruction from overlapping an admitted
position call. No new lock, manager, registry, task, queue, cache, retry owner, or
mutable global state is introduced.

Validation completed in the current environment:

- debug and release warning-as-error compilation passes for `Guiyom.C`,
  `Tests.C_Host_Context`, and the test-only C facade configuration seam;
- C11 `-Wall -Wextra -Werror` compilation passes for the public header smoke,
  including exact 40-byte result size/field offsets and both new function-pointer
  signatures;
- the checked public manifest now contains exactly 59 function symbols and the
  build-free header/manifest synchronization check passes; and
- deterministic C-host test source covers all four usable-area outcomes, output
  clearing, null outputs, position capability false/true, and stale facade output
  clearing.

The former focused-runtime blocker is closed. Guiyom now adapts Text_Field's
validated `Unbounded_String` storage to Clair's intentionally flattened String-only
UTF-8 API without restoring Clair managed overloads. The focused Xvfb runner executes
`Tests.Text_Field` and `Tests.C_Host_Context` together: **2/2 suites, 21 cases,
183/183 assertions PASS**. CAPI-06 usable-area/position runtime coverage therefore
executes successfully on the current source.

CAPI-06 has no remaining implementation or focused-runtime work. Its former
protected-Skia/dependency blockers are closed; current canonical macOS artifact
evidence is recorded in the Current Checkpoint.

## CAPI-07. Auxiliary Creation And Live Client-Size C Parity

Status: **implementation, canonical macOS linked artifacts and normal native
C Host Context regression complete** as of 2026-09-28. External native host
acceptance and release validation follow the Current Checkpoint.

Trigger: a maintained C consumer requires two already-existing Ada Window semantics:
creation-time `Non_Activating_Auxiliary_Window` selection and bounded live
`request_client_size`. This is a C facade gap, not a new DCTR/LCBS/EBRA architecture.

The unreleased `guiyom_window_create` signature is revised in place. The C boundary
publishes a fixed 32-bit `guiyom_window_creation_role_t` with exactly `ORDINARY` and
`NON_ACTIVATING_AUXILIARY`. A required `accepted_out` separates ordinary C
call/lifetime failure from unsupported backend policy. Unknown role values are invalid
arguments. `GUIYOM_STATUS_OK` plus false means LCBS rejected the requested policy before
Window identity/registration or DCTR publication; the Window output remains null. True
means the existing Ada creation path admitted and owns the complete immutable policy.
No compatibility alias, C-side policy owner, decoration-bit set, native-hint surface, or
role registry is added.

`guiyom_window_request_client_size(window, width, height, accepted_out)` is the only new
function symbol. Width and height are positive signed-64-bit logical extents.
`accepted_out` is required and cleared before ordinary handle validation. OK plus false
means the current Display lacks `client_size_request` and the existing Ada LCBS path
committed no size-control revision or DCTR work. True means the one-shot request was
admitted; it does not promise that an external window manager/compositor applies the
exact requested extent. Existing `guiyom_window_t` call/destruction fencing is reused.

DCTR, LCBS, and EBRA remain unchanged: LCBS continues to own creation-policy and live-size
admission/commit, DCTR carries only the existing immutable bounded creation/recovery and
size-control values, and EBRA alone performs native realization/application. The C facade
adds no queue, task, retry owner, cache, capability registry, mutable global state, or
new revision domain.

Focused validation on current source:

- warning-as-error `Guiyom.C` production compilation passes;
- warning-as-error compilation passes for `Tests.C_Host_Context`, `Guiyom.C.Tester`,
  and the Reference Provider test seam;
- C11 `-Wall -Wextra -Werror` compilation of `static_link_smoke.c` passes with exact
  role width/value assertions and both changed/new function-pointer signatures;
- header/manifest comparison reports 60 header functions and 60 sorted unique manifest
  entries, with no missing/stale symbol and no public symbol absent from static smoke;
- deterministic C-host test source covers invalid role, unsupported auxiliary creation,
  accepted ordinary/auxiliary creation, invalid/unsupported/accepted client-size
  requests, and stale-facade output clearing; and
- `git diff --check` passes at the implementation checkpoint.

The previous dependency project-path/test-support blocker is closed. The Current
Checkpoint owns the completed native macOS artifact evidence and exact remaining
deployment/host/release acceptance; no CAPI-07 production API change is pending.

## Native Acceptance

When target access is available, validate the same C SDK contract against the canonical
`libguiyom` on FreeBSD and Windows. Native validation should use a real C consumer artifact and
shall not be replaced by a cross-build-only claim. Cocoa/macOS native work is now
active; its Current Checkpoint separates artifact, external-host and release gates
before any production SDK claim.

### PPCA-06 event ABI note

`guiyom_event_type_t` is a fixed signed 32-bit event identity. Every published value is
explicit in `guiyom.h`, the Ada bridge decodes values explicitly, and C smoke statically
verifies width and numeric identity. The unreleased inert `Sync_Barrier` tombstone was
removed before first publication.
