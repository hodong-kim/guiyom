# Text Input Ingress and Cim Co-Design

## Current Checkpoint

- **2026-10-21 Cocoa candidate-caret test sequencing corrected; no
  production text-input change.** The full native Cocoa composition test
  had conflated immediate UTF-16 projection (marked 2,3 and selected 5,0,
  always correct) with asynchronous caret geometry (unavailable until the
  existing Session event loop progressed; subsequently height 14).
  The pre-About-AD-12 baseline had the same fixture failure. The test
  now verifies ranges immediately and requires native candidate geometry
  by at most 256 bounded existing event opportunities without recreating
  the client, relaxing ranges or accepting absent geometry. No new queue,
  callback, fallback or DCTR/LCBS/EBRA authority was introduced.

  The full native macOS Debug/Release suites both pass **105 suites,
  1,220 cases, 132,265 assertions**, plus C ABI, SDK, theme and focused
  failure/lifetime acceptance on the 1,028-file current Guiyom source
  (manifest SHA-256 04ac9d2ac0fde169075e470d3c98fa682cb453ae30ec116b61e6aac9da086dfc)
  with verified pinned Clair/Cim sources. The
  [AD-12 checkpoint](about-dialog.md#current-checkpoint) owns evidence
  archive SHA and outstanding manual acceptance. Physical IME/source
  selection and candidate-window presentation remain operator-owned.

- **2026-10-07 current repair verification is owned by Text Editor.**
  The primary text-editor.md checkpoint now includes a deterministic older-worker
  supersession regression and a separately diagnosed native FontCollection
  concurrency failure from the final gate. The bounded Provider cache and
  paragraph execution repair changes neither Cim ingress nor Text_Input commit
  authority. Final matching-source FreeBSD debug/release gates each pass
  119 suites / 1,167 cases / 86,090 assertions, required builds, current-libhangul
  probes and SDK/theme/ABI/smoke/tray checks. Independent review is clear.
  Physical ingress remains passed. At 2026-10-07 12:39 KST (03:39 UTC), the
  maintainer reported that the real UI works after the requested typing/IME
  flicker recheck, closing the reported issue. This was a general success
  report, not itemized per-scenario/platform/scale evidence. The primary roadmap
  owns the exact closeout and unchanged FreeBSD automatic validation limits.


- **2026-10-07 physical IME ingress passed; subsequent flicker is a Text_Editor presentation-continuity issue, not an input-contract failure.**
  The maintainer's real X11 acceptance passed native pointer/focus/provider
  projection, visible Korean preedit and exactly-once physical commit: preedit
  bytes were 3 at replacement range `[75, 75)`, and the final caret was 79 at
  document revision 3. The typing-time flicker observed during that successful
  run was reproduced as an empty intermediate Text_Editor publication between a
  valid text transaction and its admitted asynchronous viewport replacement.

  The repair does not alter `Key_Event`, Cim callbacks, Text_Input transaction
  authority, composition semantics or commit ordering. Text_Editor only keeps
  its last complete presentation while the exact current input revision has an
  immediately admitted replacement worker; publication swaps atomically, while
  admission failure, stale worker completion, exception or cancellation revokes
  the temporary continuity fence and remains fail-closed. Fresh debug Xvfb
  regression passes **119/119 suites, 1,159 cases and 85,748/85,748
  assertions**. Debug/release test/demo/acceptance builds and current-libhangul
  IME probes pass. Exact resume is the maintainer's post-repair visual rerun,
  followed by the demo consumer check.

- **2026-10-07 actual Cim sample-provider integration is deterministic:** the
  new Linux/FreeBSD `text-editor-ime-probe` loads the selected current
  `im-libhangul.so` and feeds complete canonical X11 source-key, XKB
  logical-key and X11 core-modifier observations through Text_Editor. Hangul
  toggle plus `r/k/s` must publish valid multibyte composition without mutating
  committed text; Space must drive the provider's V3 commit and then Guiyom's
  unconsumed printable fallback exactly once. Final bytes, selection and
  document/input revision authority are checked. Debug and release both pass
  against freshly built `sample_libhangul`; canonical warning-as-error
  debug/release `rake test-build` pass as well. The 12-launcher runner regression
  also proves repository-local/external build-root and explicit-plugin launch
  contracts. No production text/key representation or execution owner changes.
  Physical OS key delivery, Window-to-provider focus projection and visible
  preedit remain a separate operator acceptance gate.

- **2026-10-07 Cim-declined Text_Editor edit keys repaired:** Backspace,
  Delete and Enter now reuse Text_Editor's existing Text_Input transaction
  authority after Cim declines them. Enter is one LF range replacement;
  Backspace/Delete use the current selection or, for a collapsed caret, inspect
  at most four adjacent candidate byte positions through Text_Document's bounded
  UTF-8 scalar-boundary validator. All source reads/preparation remain outside
  Widget LCBS and the existing activation/input/document revision fences still
  guard commit. The regression uses a four-byte U+1F600 scalar and verifies exact
  backward deletion, forward deletion, LF insertion, caret and document revision.
  Final FreeBSD debug Xvfb regression passes **119/119 suites, 1,158 cases and
  85,737/85,737 assertions**; warning-as-error debug/release test/demo builds
  pass. No key-as-text representation, new queue/worker, public API or additional
  ownership domain is introduced. The remaining gate is physical native/demo
  Korean composition/preedit acceptance with the explicit current plugin.

- **2026-10-07 Linux/FreeBSD XKB compatibility-text repair:** the
  maintainer's Text_Editor typing report exposed a gap after the accepted
  key/text split rather than a V3 transaction failure. Cim's libhangul sample
  starts in English mode and declines ordinary English keys; Text_Editor then
  discarded those unconsumed keys, while Text_Field still carried a private
  compatibility scalar decoder. The implementation-only
  `Widget.Text_Input_Cim` adapter now owns that bounded decoder and both widgets
  reuse it. A declined printable XKB observation is converted to at most one
  UTF-8 scalar and enters each widget's existing generated-text/text-transaction
  path; the canonical `Key_Event` representation remains text-free and a
  consumed Cim key is never duplicated. The Text_Editor regression forces Cim
  non-consumption independently of host plugin state and proves one exact
  revision/content commit. Final FreeBSD debug Xvfb regression passes
  **119/119 suites, 1,157 cases and 85,731/85,731 assertions**; debug/release
  warning-as-error test/demo builds pass. The development `rake demo` runner
  separately ensures a current libhangul sample plugin on native Linux/FreeBSD
  without mutating externally supplied dependency roots. Remaining work is
  deliberately narrower: Cim-declined non-printing edit keys and physical
  IME/preedit acceptance. No new text-in-key contract, public API or execution
  owner is introduced.

- **2026-10-01 Text_Editor caret focus-authority repair:** accepted caret work
  now captures and revalidates input authority at issue, post-submit, staging and
  publication. Focus transitions retire old logical caret barriers immediately
  while Session retains the underlying jobs/Widget holds through completion.
  The existing issue frontier prevents old work reviving in a still-live Cim
  closing epoch, so synchronous provider deactivation snapshots/flush authority
  remain available. Window reconciliation signals existing input readiness
  outside LCBS before serialized foreign focus work, under its existing
  Window/Session lifetime owner. [Text Editor](text-editor.md#current-checkpoint)
  owns the implementation and Linux debug/release deterministic evidence.
  This does not close native Cocoa input/IME acceptance gates below.
- **2026-09-28 Cocoa range/resource regression stabilized:** the reported
  `tests-cocoa_execution.adb:1273` failure conflated unavailable editor admission
  with a failed invalid-payload probe. Injecting focus loss before client capture
  reproduces the same fixture failure with `Stale_Activation`; the original
  uncontrolled occurrence was not captured. The test now keeps its native Window
  hidden, waits for observed realization with a bounded deadline, and establishes
  logical focus through the existing Window tester's guarded dispatch. It checks
  unfocused rejection before restoring focus and exercising all three original
  range/text/attribute rejection checks. The native probe preserves preparation
  status and exception diagnostics. No foreground grant or fixed sleep count is
  treated as editor authority. Temporary production IME tracing is removed.
  Debug test/demo builds pass; focused native regression passes **2/2 suites,
  36 cases, 210/210 assertions**, and the full native run passes **96/96 suites,
  813 cases, 4,298/4,298 assertions**, zero errors/diagnostic failures and normal
  exit. Final DCTR/LCBS/EBRA source/diff review preserves command transport,
  Registry/Window lock and lifetime admission, and main-thread native execution
  outside LCBS. No production behavior, owner, queue or formal model changes;
  no new TLA execution, release or other-platform validation is claimed.
- **Input-source attribution corrected by operator evidence:** after the
  lifecycle repair below, the maintainer still observed intermittent switching
  failure/mismatch, then reproduced the same behavior in the terminal. Current
  evidence does not isolate a Guiyom defect. The earlier pure Apple NSTextView
  reproduction concerns the IMK diagnostic; a common macOS/input-method cause is
  plausible but not established. No diagnostic suppression or speculative
  source-switch workaround is added. This common symptom does not block the
  portfolio's independent macOS acceptance work or establish complete IME acceptance.
- **2026-09-28 Control+Space modifier delivery repaired:** the maintainer reported that
  the input-source chooser opens and cycles, but releasing the shortcut does not
  select the language; menu-bar selection works. Cocoa discarded `flagsChanged`,
  including the Control release required by the native input context. Modifier
  events now retain their native carrier in the existing bounded Display FIFO,
  pass through its editor readiness handoff, and retire after native interpretation
  without a public key event or Session receipt. Ordinary key releases retain
  their independent delivery during asynchronous caret work. Objective-C owns
  AppKit event handling; Ada keeps the existing staging and readiness authority.
  No queue, owner, global modifier state or input-source switching API was added.
  The deterministic native-context probe reproduced missing modifier delivery
  before the repair. After it, queue-pressure Control press / Space / Control
  release ordering, exactly-once public keys and paused-caret release delivery
  pass: **2/2 suites, 35 cases, 206/206 assertions**, zero errors/diagnostic failures.
  Debug warning-as-error test/demo builds and Ada SDK verification pass. The full
  native run passes **96/96 suites, 812 cases, 4,294/4,294 assertions**, zero
  errors/diagnostic failures, and exits normally. Physical revalidation rejects
  closure: with A, Dv and Korean installed, switching succeeds intermittently and
  the chooser selection can disagree with the selected source. When it fails,
  the menu-bar source remains unchanged and its icon flashes. The maintainer
  suspects a connection with the IMK message; the prior reference diagnostic
  alone neither proves nor excludes that connection. The later terminal comparison
  and current attribution are recorded above.
  Final diff review preserves DCTR's existing notification/command boundary,
  LCBS's exact editor transaction admission and EBRA's host execution ownership.
  The same 256-slot capacity, native carrier release/teardown and single readiness
  handoff apply. Review removed key-up retention because it unnecessarily delayed
  unrelated releases; no second mechanism or formal-model change is needed.
  `git diff --check` passes; no new TLA execution is claimed.
- **Input-context lifecycle follow-up implemented:** Cocoa called the
  `NSTextInputContext.activate`/`deactivate` override points directly, contrary to
  Apple's documented system-owned activation contract. Client replacement now
  rebinds the same native first responder after closing old mutation admission;
  stable editor authority keeps the current client and does not churn native
  focus. No new native View, owner or callback channel is introduced. The new
  native responder-lifetime regression fails on the previous implementation and
  passes after the repair, including unchanged-context reuse and final retirement.
  Focused native validation passes **2/2 suites, 36 cases, 207/207 assertions**.
  Debug warning-as-error test/demo builds and Ada SDK verification pass; full native
  regression passes **96/96 suites, 813 cases, 4,295/4,295 assertions**, zero
  errors/diagnostic failures, with normal process exit. Physical source-switch
  revalidation still found intermittent failures; the later terminal reproduction
  is recorded above and does not undo the independently proven lifecycle repair.
  Final source/diff review keeps the existing View/client lifetime, closes old
  callback admission before native handoff, retains owned state across native
  failures and runs AppKit calls outside LCBS. DCTR ordering/readiness and EBRA
  execution ownership are unchanged. No new owner or queue was needed; diff
  checks pass and no new TLA execution is claimed.
- **2026-09-28 Cocoa prerequisites complete:** Session dispatch completion and
  asynchronous Text Editor caret completion are distinct; the existing native
  FIFO waits through `Pending` without spinning. Native text callbacks borrow
  their source Display through backend quiescence, compare the Session's atomic
  connection identity, and enter the existing Registry/Widget admission path
  without waiting on recovery's join mutex. Transaction statuses are preserved
  end to end; contained contract/resource failures remain explicit. No new
  queue, task, registry, logical owner, or DCTR/EBRA authority was introduced.
- **Editor observation complete:** the existing Guiyom snapshot now owns bounded
  composition state, multiline capability and optional current caret geometry.
  Text Field reuses a local logical cursor observation; Text Editor reuses its
  published caret. CIM converts the same observation to physical coordinates
  and calls its provider after leaving LCBS. Revision, layout/Theme, text scale and geometry
  checks reject stale observations; native snapshot capture performs no layout
  provider query. Tests cover owned composition, projected caret agreement,
  placement/Theme changes and resize invalidation. macOS arm64 debug
  warning-as-error build and full native regression pass **96/96 suites, 808
  cases, 4,275/4,275 assertions**, zero errors/diagnostic failures. Ada SDK and
  diff checks pass. DCTR/LCBS/EBRA/TLA ownership assumptions remain intact; no new
  formal execution or Windows runtime result is claimed. Cim's existing wire
  snapshot remains unchanged; Guiyom's additional observations serve its native
  adapters.
- **Cocoa native IME implemented (2026-09-28):** a View-owned input client is
  bound to one editor activation. Bounded UTF-16 replacement/composition ranges
  map to canonical atomic transactions; interpretation follows Session dispatch
  and semantic caret readiness. Native callbacks only append to the existing
  FIFO; consumed keys remain observable without a second Widget default action.
  Tests cover Hangul/supplementary text, partial/disjoint marked replacement,
  empty/cancel/unmark, stale focus/revision/Window callbacks, invalid scalar and
  resource bounds, stable projection despite surrounding-window movement, and
  exactly-once ordinary text, Command+A and Backspace. Focused native regression
  passes **2/2 suites, 34 cases, 203/203 assertions**; the final full run passes
  **96/96 suites, 811 cases, 4,291/4,291 assertions**, zero errors/diagnostic failures.
  Debug test/demo builds and Ada SDK verification pass. Other targets, release
  execution and new TLA execution are not claimed.
- **Audit follow-up — Cocoa restart:** a prior execution's unfinished dispatch
  receipt survived successful shutdown/startup and could gate new input forever.
  Startup now clears the existing protected handoff before native attachment.
  The new direct Display restart regression and all focused Cocoa/resource-pool
  scenarios pass **2/2 suites, 35 cases, 204/204 assertions** with zero errors or
  failed diagnostics; strict debug compilation passes. Common startup already
  permits repeated execution; this repair adds no owner, queue or lifetime token.
- **All-today audit complete:** reviewed every source/build/test change since
  `762979c`, including earlier commits, the added-then-removed Application package,
  its SDK/build entries, executable helpers and the final follow-up fixes. The
  second finding was silently ignored Windows `GUIYOM_SKIA_EXTRA_CXXFLAGS`:
  unsupported overrides now fail explicitly, preserving the fixed clang-cl ABI.
  A Ruby probe verifies native shared compiler identity, default Windows flags
  and override rejection. A native CoreGraphics probe verifies that the retained
  image preserves its pixels after bitmap-context release and caller-buffer
  overwrite; no additional frame-copy mechanism is needed for that API boundary.
  The architecture and TLA source review checks DCTR command ownership/recovery
  separately from discrete input retention, LCBS logical admission separately
  from physical callback/resource lifetime, and EBRA render/present ownership
  separately from host execution opportunities. Native adapters retain explicit
  Display/Window owners; the executable helper adds no library loop requirement.
  Excess review retains the existing FIFO, completion handoff and editor owners;
  no second registry, retry service or mutable global was introduced. The audit
  found no further concrete violation in the reviewed changes. This is source
  review plus bounded regression evidence, not a new formal-model execution.
- **Final validation:** macOS arm64 debug warning-as-error test/demo builds and
  Ada SDK verification pass. The full native run passes **96/96 suites, 812 cases,
  4,292/4,292 assertions**, zero errors/diagnostic failures, and exits normally.
  Ruby syntax/configuration and final diff checks pass. Release execution,
  non-Darwin runtime and long-duration native IME soak were not performed.
- **Earlier native operator evidence:** the maintainer confirmed initial demo focus
  and normal input/input-source switching before the later Control+Space reports.
  The minimal Apple
  NSTextView program, which contains no Guiyom code, also emits
  `IMKCFRunLoopWakeUpReliable` on the first switch to Korean, or on the first
  keystroke when Korean is initially selected; initial English typing does not
  emit it. This closes the Guiyom-specific diagnostic investigation on current
  evidence. The message remains observable; its internal platform cause is not
  established, and no suppression/workaround was added.
- **Exact resume:** continue the portfolio's physical device/HiDPI acceptance,
  then release and bounded repeated native IME/lifetime validation. Reopen a
  Guiyom-specific source-switch repair when a distinguishing reproduction is
  available; current cross-application symptoms alone do not justify one.
  The earlier all-today audit remains the baseline, supplemented by the lifecycle
  and test-fixture DCTR/LCBS/EBRA reviews above. The common IME symptom remains
  unresolved and is not recorded as a successful physical source-switch acceptance.
- **Status.** The six architectural decisions in Section 7, the concrete
  representation, the Cim 3 callback and runtime boundary, the Guiyom adapter
  migration and native FreeBSD/X11 acceptance are complete. The joint design
  gate with Cim is closed. The checkpoint above covers ongoing Cocoa text
  work. `key-modifier-input-contract.md` covers key observation.
- **Design authority.** Guiyom and Cim jointly define the contract. Nimf
  will implement and conform to the finalized Cim 3 contract and imposes
  no constraints on the current design.
- **Concrete representation.** Canonical positions, revisions and activations
  are all 64-bit values. Text positions are UTF-8 byte offsets and must fall
  on Unicode scalar boundaries. The only edit primitive is ordered range
  replacement. Insertion and deletion are special cases. A transaction
  publishes the resulting committed selection together with any composition
  replacement range, text, selection and presentation data.
- **Bounds.** V3 currently allows up to 1,048,576 bytes of transaction-owned
  text, 1,048,576 bytes per surrounding text snapshot, 64 ordered edits and
  256 preedit presentation attributes. Operations fail without truncation if
  they exceed these limits, contain invalid UTF-8 or specify positions that
  do not fall on Unicode scalar boundaries.
- **Validation.** The Cim snapshot ABI checkpoint is `5cf336e`. Cim passed
  `rake test PROFILE=debug` and `PROFILE=release` with 6/6 suites, 14 cases
  and 52/52 assertions in each profile. Coverage included V3 mapping of
  surrounding text, deletion and commit operations at an 8 GiB origin.
  The previously accepted Guiyom FreeBSD/X11 V3 integration evidence
  remains valid. As of 2026-09-23, Guiyom's canonical native `rake test`
  on Debian passed 112/112 suites, 926 cases and 4,792/4,792 assertions
  with zero failures, errors or diagnostics. The final Text Editor production
  and test units also compiled in release mode with warnings treated as
  errors. Ada SDK verification passed as well.
- 2026-09-22 Clair compatibility repair complete: Clair commit `2afd642` intentionally
  removed managed `Unbounded_String` UTF-8 overloads from its public Ada surface.
  Guiyom now keeps that public boundary flat and shares one implementation-only
  `Guiyom.Widget.Validated_UTF8_Storage` adapter between `Text_Field` and
  `Text_Editor` for already-validated internal `Unbounded_String` storage. The
  adapter performs no whole-buffer String materialization and owns no mutable state,
  cache, task, or public API; Clair remains the ingress UTF-8 validation/policy owner.
  The former Text_Field-local traversal was removed rather than copied into
  Text_Editor. Debug/release production and focused-test warning-as-error compilation
  pass. Focused Xvfb `Tests.Text_Field` + `Tests.Text_Editor` passes **2/2 suites,
  36 cases, 265/265 assertions**. A direct full debug `guiyom_tests.gpr` graph and
  direct full debug `guiyom-demo.gpr` both compile, bind, and link successfully.
  Canonical `rake demo` remains independently blocked before Guiyom compilation by
  the protected Skia `args.gn` generation boundary.
- 2026-09-30 Cim API convergence: current Cim removed the unreleased legacy
  `CimCallbacks.notify` member and expanded the reserved tail from five to six
  entries. `Text_Field` and `Text_Editor` now initialize the current callback
  record directly, with no compatibility shim or locally retained notification
  slot. The same Cim update also pruned speculative Win32 key-model IDs; that
  key-boundary consequence is owned by
  [Key/Modifier Input](key-modifier-input-contract.md). Debug/release direct
  warning-as-error test graphs compile and link against current Cim. Debug Xvfb
  executes 113 suites / 932 cases / 5,290 assertions with
  `Tests.Key_Input_Contract`, `Tests.Text_Field`, and `Tests.Text_Editor`
  passing; its sole suite failure is an unrelated XCB connection error in
  `Tests.Display_Xcb`. Release Xvfb also passes
  `Tests.Key_Input_Contract`; its full run is not a release baseline because
  unrelated XCB/teardown environment errors affect 12 suites and the failed run
  required cancellation after printing its summary. Canonical
  `rake test-build` still reaches current Cim successfully but is independently
  blocked by the protected Skia `build.ninja` ACL in the Sonbal environment.

- 2026-09-24 TE-PC1 ingress closure: `Widget.Text_Input_Cim` factors only generic
  same-IC serialization, key conversion, bounded foreign transaction copy, snapshot
  storage, cursor/focus calls, and destroy quiescence out of Text_Field; Text_Editor
  retains its own large-document transaction/snapshot/projection authority. Window
  logical focus remains LCBS-owned while external Cim focus is a serialized derived
  projection executed after LCBS release. Debug warning-as-error full test-graph link
  passes; Xvfb `Tests.Text_Editor` and `Tests.Text_Field` pass with direct
  Window-to-Cim focus projection coverage; Ada SDK verification and `git diff --check`
  pass. Canonical Rake remains independently blocked at the pre-existing protected Skia
  `args.gn` write boundary.
- 2026-09-24 Window-retirement regression closure: the maintainer-run full debug
  regression exposed Session quarantine when a focused text Widget was destroyed with
  its Window. The first failure was not Session or Font ownership: Window cleanup had
  already moved the root Widget to `Destroying` before retiring the Window-owned external
  Cim focus projection. Cim focus-out may synchronously reenter its Widget callback, so
  that ordering made otherwise-valid Theme/scale/layout access fail with
  `Theme boundary is not Alive`. Cleanup now closes semantic focus and the derived
  external text-focus projection as the first durable retirement step while Registry
  call admission is already closed but the Window Widget is still `Alive`; only after
  that completes does the existing Widget destroy transition begin. `Focus_Cleared` is
  ordered accordingly in `Protocol.Window_Lifecycle`; no second focus owner, retry
  manager, task, queue, cache, or widened public API was added. The repaired full debug
  Xvfb run executes **112 suites / 927 cases / 4,808 assertions** with **111 suites and
  4,807 assertions passing**; the only remaining failure is the pre-existing Xvfb-only
  `Tests.Thread_Stress` native-size prerequisite. The formerly failing File_Dialog,
  Fonts_Skia_Provider, Multi_Session_Runtime, Rendering_Profile_Skia, Text_Editor, and
  Theme_Text_Field_Metrics suites all pass. Release warning-as-error compilation/bind
  succeeds and reaches link, where this host lacks release Skia archives. Canonical
  `rake test-build` remains blocked at the protected Skia `args.gn` write boundary;
  Ada SDK/Theme boundary verifiers and `git diff --check` pass.
- 2026-09-02 geometry acceptance: authorized FreeBSD 15.1 X11 regression exposed a common Skia text-box rounding defect in preedit presentation. Native floating rectangle origin and size had been rounded independently, contrary to the edge-conversion invariant in `architecture/hidpi-model.md`. The conversion now rounds left/right and top/bottom edges first and derives extents from those rounded edges. The repaired current source passes 72/72 suites, 478 cases, and 2,360/2,360 assertions with zero errors, diagnostics failures, or total failures.
- exact resume: the accepted Text_Field callback/runtime gate remains closed. The Cim
  TE-PC1 ABI handoff, retained-document mutation authority, viewport-independent semantic
  staging, Text Editor input authority/snapshot ingress, bounded piece-tree reservation,
  and prepared `Text_Document` transaction are complete. Text Editor now also applies
  bounded `Text_Input.Transaction` values atomically with logical selection/composition
  state. Transactions stay bound to the document revision carried by the staged snapshot;
  a later external document mutation is stale, not a new edit base. Final document commit
  uses nonblocking gate admission while Widget LCBS is held and releases/yields/revalidates
  on contention. The private composition projection primitive and bounded projection
  reader are also complete: presentation stays at most committed-prefix / composition /
  committed-suffix spans, reads traverse those spans directly, and arbitrarily large
  replacement ranges are skipped by coordinate. Projected viewport staging is now
  complete as well: active composition is rendered through the existing bounded layout
  path with projected coordinates kept separate from document authority. Composition
  viewport restage/re-anchor admission is now complete too: composition/document changes
  submit bounded restage seed state to the existing Session blocking-work owner, stale
  publication is fenced by request/input/document/composition provenance, hidden or
  invalidated anchors use bounded previous-line discovery, and rejected async admission
  revokes old publication provenance so presentation fails closed. The maintainer-run
  Debian native regression passes 112/112 suites, 926 cases, and 4,792/4,792 assertions.
  **TE-PC1 is complete**: bounded composition-local selection/Highlight/Underline
  geometry remains limited to visible projected intersections, and Text_Editor now also
  owns a real Cim input context through the shared implementation-only
  `Widget.Text_Input_Cim` adapter. Canonical key events, V3 transaction/snapshot
  callbacks, generated text, cursor publication, focus activation, and destroy
  quiescence reuse the accepted Text_Input/Window/Cim boundary without importing
  Text_Field's whole-buffer or single-line presentation model. Key/modifier backend work
  remains a separate completed track owned by `key-modifier-input-contract.md`.
- Text Editor closure: the extreme-scale TE-PC1 re-review supersedes the earlier
  window-local-selection proposal. Guiyom snapshots carry global `text_start`, global
  `document_extent`, and global committed selection; only snapshot text itself is a
  bounded local window, with the focus required inside it. Cim commit `5cf336e` carries
  the same shape through `CimTextSnapshot` and the V3 libhangul path. Both Text_Field
  and Text_Editor now use the common bounded Cim adapter while retaining their distinct
  document/presentation authorities.

## 1. Non-Negotiable Invariants

- Key_Press and Key_Release events do not carry generated text. A single
  keystroke can produce zero, one or many Unicode scalars. Text can also
  arrive without a key event.
- Text mutations must preserve the target identified at observation time.
  Do not redirect them to the widget that has focus at delivery time.
- Crossing an asynchronous boundary must not implicitly extend the lifetime
  of strings, attribute arrays or Widget pointers borrowed from native APIs
  or Cim.
- Logical text mutations must appear atomic within the Guiyom LCBS boundary.
  The existing backend retains authority over native and display mutations.
- Do not hold Widget LCBS authority while waiting for a callback, a reply
  or progress in the main loop.
- same Cim input-context API calls shall not overlap or re-enter unless a future Cim contract
  explicitly changes that rule.
- Bound the payload size, attribute count, operation count and surrounding
  text snapshot size. Never truncate data to report success.
- After focus loss, context closure or Widget destruction, never apply a
  stale text operation to a different target.

## 2. Current Guiyom/Cim Boundary

`Widget.Text_Input_Cim` owns bounded foreign copies, same-IC serialization and
callback lifetime for both editors. The editors retain their separate logical
text/presentation ownership. Section 6.1 owns the migrated callback contract;
`key-modifier-input-contract.md` owns key observations. The former pre-V3 audit
notes describing calls under LCBS and printable-key insertion are obsolete and
remain in Git history.

## 3. Cross-Platform Text Semantics

### Wayland

`text-input-v3` separates editor state requests from incoming preedit/commit/delete operations and
applies incoming changes at `done`. The required order is old-preedit replacement, surrounding
deletion, commit insertion, surrounding-state calculation, new-preedit insertion and cursor
placement. Protocol text is UTF-8 and positions are byte offsets. This is evidence that independent
commit/preedit events are insufficient as the only canonical model.

### Cocoa/AppKit

`NSTextInputClient` exposes `insertText:replacementRange:` and
`setMarkedText:selectedRange:replacementRange:`. `NSString` ranges are UTF-16 code-unit ranges. The
native contract therefore contains explicit replacement/composition ranges rather than only a
committed string at the current cursor.

### Android

`InputConnection` supports commitText, setComposingText/Region, selection, surrounding
deletion/query and nested batch edit. Soft IME text may arrive without a hardware KeyEvent. Android
Java character positions are UTF-16 code-unit based for the legacy methods, while code-point
deletion also exists.

### Windows

TSF gives text services controlled access to an application text store through document locks/edit
sessions. Composition is temporary editable text state and text-store mutation uses explicit
character ranges. The important common fact is edit authority + range/state transaction, not any one
Windows integer namespace.

### X11/XIM and direct XKB paths

XIM has explicit input-context IDs and preedit/commit callback semantics. Direct XKB key translation
remains a key/logical-symbol path and must not be treated as the complete IM/text contract.
Compatibility text generated from XKB may feed the same Guiyom text ingress, but it is not Key_Press
payload.

## 4. Remaining Work

The Current Checkpoint owns active native validation and audit work. The original
lifecycle, callback reentry, semantic-loss and stale-revision findings are repaired;
sections 6.1–6.3 own their surviving contracts and verification limits.

## 5. Accepted Minimum Architecture

### 5.1 Exact editor context, not generic Window event routing

Text-input delivery is bound to an exact editor/input-context object. It is not routed as a generic
Window event that resolves the focused Widget at dequeue time. A context may use a lifetime-safe
target attachment, generation or equivalent mechanism. The text-state representation is now
concrete in section 6; section 6.1 owns callback attachment/lifetime machinery.

Guiyom LCBS already permits public logical mutation from arbitrary caller execution contexts. The
contract is to copy and validate foreign/Cim payload first, then acquire the
exact editor LCBS boundary and commit the logical edit directly instead of forcing committed text
through the bounded generic Session event queue. This avoids queue-saturation text loss and
focus-retarget races. The edit path must not call Cim, a native text service, or another external
provider while LCBS authority is held; outbound cursor/surrounding/native publication is detached and
performed after the logical commit under its existing execution/lifetime contract.

Native ingress callers borrow their source Display through the complete synchronous
call. Backend shutdown quiesces those callbacks before reclaiming the source or
publishing a replacement. Session validates the source against one atomic read of its
existing connection pointer; that comparison supplies neither lifetime nor logical
authority. The source resolves the generated native handle to a Window identity, then
Registry call admission and exact editor retention supply the existing LCBS path.
A native callback must not wait on the recovery mutex, whose holder may need that
native executor to finish shutdown. Transaction results preserve the canonical status;
Pending, stale authority, allocation failure, and contained contract defects are distinct.

### 5.2 Atomic text edit transaction

Cim 3.x and Guiyom should share equivalent semantics for one atomic editor mutation unit. The
recommended abstraction is a bounded ordered edit transaction over one exact editor context, plus
the resulting selection/composition state and bounded presentation attributes. A single range
replacement, pure deletion and pure insertion are simple cases; the representation must not assume
that every native batch can always be losslessly collapsed to one range replacement.

This is a semantic sketch, not a frozen record. It exists to preserve Wayland `done` ordering,
Cocoa replacement ranges, Android composing/batch edits and TSF edit-session/range mutations
without exposing those native APIs directly. All transaction input is validated before publication;
operations belonging to one accepted transaction become visible as one logical LCBS commit rather
than exposing intermediate partial editor states.

### 5.3 Editor snapshot + revision

Range-sensitive IM operations require a bounded editor snapshot containing surrounding committed
text, selection/cursor information and a monotonically changing editor revision or equivalent
validity token. Any mutation whose coordinates were derived from such a snapshot must carry the
expected revision (or an equivalent already-validated edit authority) and fail as stale on mismatch;
it must not silently rebase old offsets onto newer editor state. Operations whose meaning is
explicitly independent of a prior snapshot need not invent a fake revision dependency.

The Guiyom snapshot additionally carries separate bounded composition state and
multiline capability. Its optional caret rectangle describes the snapshot's focused
position (composition-local when composing) in Window-client logical coordinates.
It is exposed only while its editor/layout/Theme/text-scale provenance remains
current. Unavailable geometry does not invalidate semantic edit authority. Snapshot
capture reuses editor-owned observations without calling a layout/native provider;
Adapters convert coordinate units at their boundary; native/provider calls
occur after leaving LCBS.
Composition text has its own 1 MiB transaction-text budget, independently of the
1 MiB committed-text window; attribute count remains bounded at 256. This extends
Guiyom observations, not the Cim wire snapshot. Native coordinate/index units are
converted at the adapter boundary before entering the canonical text model.

#### Cocoa native projection

A native client owns one `NSTextInputContext` and one bounded UTF-16 observation
for an exact editor activation. A retired client closes mutation admission before
AppKit discard/deactivation and cannot bind to a later activation. The View retains
it until deactivation succeeds; Window callbacks detach before native close.
AppKit owns context activation through the native first responder. Replacing or
retiring a client temporarily releases and restores that same responder when it
owns native focus; stable client authority does not rebind it. Guiyom never calls
the input context's system-owned
[`activate`/`deactivate` override points](https://developer.apple.com/documentation/appkit/nstextinputcontext/activate%28%29?changes=l_2)
directly. This native
handoff does not change Guiyom's logical focus or editor activation identity.

The projection contains at most the committed window plus composition (each at
most 1 MiB UTF-8). It never mirrors a whole Text Editor document. Explicit native
ranges address that projection; hidden document ranges stay canonical 64-bit byte
ranges. Same-revision surrounding-window movement cannot rebase coordinates
already exposed to AppKit. Accepted native edits stage the next bounded projection
before applying the canonical transaction; only current geometry is refreshed
without changing that coordinate domain. Split surrogates, invalid ranges and
budget excess fail explicitly, without truncation or replay. Partial/disjoint
marked replacement materializes the old mark and applies the new operation in one
transaction; replacing the whole mark preserves its original committed range.

Cocoa waits for the existing dispatch/caret readiness before interpretation. It
releases each retained key after one interpretation even if subsequent Session
queue admission must wait. Invalid native text or resource failure becomes an
owner-local Display failure; stale activation/revision is rejected. AppKit work
runs outside LCBS. This adds no text-event queue or alternate editor authority.

### 5.4 Callback and focus lifecycle

Cim callback code may validate/copy payload and enter Guiyom logical state, but must not call the
same Cim IC before returning. Any outbound cursor/surrounding update caused by the edit is detached
from the callback and flushed later through a safe non-reentrant path.

Focus activation and context destruction have different liveness requirements and shall not be
collapsed into one blocking quiescence rule. The recommended common model gives each focus
activation an epoch/generation (or equivalent identity). Focus-out/deactivation closes that
activation's admission without waiting on arbitrary foreign progress; a late operation from an old
epoch cannot mutate a newer activation. A provider may complete semantically admitted deactivation
work before the epoch is closed, but this must be explicit rather than inferred from delivery-time
focus.

Context destroy/close is the actual lifetime quiescence boundary: it closes new callback admission
and does not permit callback/user-data state to be reclaimed until callbacks already admitted by the
Cim contract have completed or have been safely cancelled. No Widget LCBS authority is held while
waiting for that foreign quiescence.

### 5.5 Bounded ownership

All text crossing an async or foreign boundary is valid UTF-8 with explicit byte length and finite
maximum size. Attribute arrays and transaction operation/state counts are bounded. Borrowed
native/Cim payloads are never stored after their documented lifetime. Overflow or invalid encoding
is an explicit failure; no truncation is reported as success. The current V3
constants are fixed in section 6 and may change only with an explicit contract review.

## 6. Concrete Representation — Implemented

`Cim.Text` provides the Ada-native V3 semantics, `Cim.C.Text`/`CimText*` provide the C ABI binding, and backend-neutral `Guiyom.Text_Input` owns the equivalent Guiyom semantics. The development API intentionally permits this ABI break; the V3 callback migration is complete as described in section 6.1.

The common representation is:

- `Offset`, editor `Revision`, and focus `Activation_Epoch` are unsigned 64-bit values; zero revision/activation means no valid authority and is not accepted for a range-bearing transaction.
- Every position is a UTF-8 byte offset constrained to a Unicode scalar boundary. Native UTF-16/scalar/other units are converted and validated at adapters.
- One primitive `Edit` replaces committed range `[start_offset, end_offset)` with bounded UTF-8. Zero-length target inserts and empty replacement deletes. Multiple edits are interpreted in order against the committed result of every preceding edit.
- One transaction carries nonzero expected revision and activation epoch, ordered
  edits, resulting committed selection, and optional composition state. Active
  composition has a replacement range in the post-edit committed buffer, separate
  UTF-8 composition text, selection offsets within that composition text, and bounded
  presentation ranges. Snapshot text contains committed text only. `text_start` and
  `document_extent` describe its bounded window in the global document domain, while
  snapshot selection remains global so a large selection anchor may lie outside that
  window; the focus/caret must remain inside it. For the accepted `Text_Field`, snapshot
  text is still the complete origin-zero committed buffer. Cim `5cf336e` carries the
  same global origin/extent shape across its C ABI, and `4d4b836` makes that bounded
  window explicitly presentation-neutral while removing libhangul's unnecessary
  anchor-localization restriction. Text Editor stages its semantic window directly
  from `Text_Document`, independently of its visual viewport. Input revision/activation,
  transaction application, projected composition presentation, bounded restaging, and
  the real Text_Input/Window/Cim ingress for its Cim input context are complete.
- Current bounds are 1 MiB aggregate transaction text, 1 MiB snapshot text, 64 ordered edits, and 256 preedit presentation attributes. These are safety/resource bounds, not truncation thresholds.
- Foreign C slices/arrays are borrowed only for the carrying call. Any async adapter must make an owned bounded copy before returning. Guiyom's internal transaction owns its Ada strings/vectors.

`Text_Field.apply_text_transaction` validates shape, UTF-8, count/byte bounds, exact activation, expected revision, sequential range validity, final selection, composition replacement range, composition selection and presentation ranges before making the accepted logical state visible. A later invalid edit cannot publish earlier edits. Each accepted editor-state mutation advances the revision; focus-in assigns a fresh activation epoch and focus-out closes it without reusing the old target authority.

Deterministic regression covers sequential edits, no partial publication after a later invalid edit, missing/stale revision, stale activation after focus-out, UTF-8 continuation-byte rejection, malformed UTF-8 payload, operation bound, committed/preedit separation and presentation-attribute retention. This completes the representation decision.

## 6.1 Callback / Runtime Migration — Implemented

Cim 3 now exposes a dedicated `CimTextCallbacks` table with two required operations: atomic transaction application and revisioned committed-text snapshot capture. Allocation/internal callback failures have explicit C/Ada status values. The native libhangul producer prefers this V3 path for commit, preedit, surrounding query and surrounding deletion; when no V3 table is installed it retains the legacy text callbacks as compatibility fallback, and when V3 is installed it does not duplicate legacy text delivery.

Guiyom `Text_Field` copies borrowed C strings/arrays by explicit length before they can outlive the callback and rejects aggregate transaction payloads above the 1 MiB bound before allocation. A per-context Cim operation gate serializes client-originated same-IC calls. Event filtering, focus calls, cursor publication and context destruction occur only after LCBS authority is released. Cursor geometry is snapshotted under LCBS and flushed afterward; callback-driven edits therefore cannot re-enter the same IC through cursor notification.

Widget retirement now has a non-throwing logical admission probe: physical reclamation pins may remain available during `Destroying`, but new text mutation admission requires lifecycle `Alive`. V3 callbacks therefore return stale activation instead of raising during retirement. Legacy plugin callbacks use the same logical admission rule so compatibility input cannot mutate a retiring editor. Context teardown closes the Cim gate, waits for an in-flight same-IC client call, invokes `cim_ic_destroy()` outside LCBS as the callback quiescence boundary, then reclaims callback-owned snapshot storage.

Focus-out keeps the closing activation epoch live only across the synchronous provider deactivation call so admitted flush/commit work can finish. It closes that epoch afterward only if no newer focus activation replaced it. This preserves exact target identity without blocking focus loss on arbitrary later provider progress. Deterministic regression covers explicit-length borrowed copies, source-memory release after callback, composition attribute ownership, invalid/null arrays, pre-copy resource bounds, and non-throwing `Destroying` admission rejection.

## 6.2 Extreme-Scale IME Reliability Re-Review — 2026-09-13

The large-document TE-PC1 audit was repeated against long-running and extreme-state
requirements. It corrected the bounded snapshot coordinate model and found additional
Text_Field reliability work rather than treating 64-bit width alone as sufficient.

Closed in the current Guiyom work unit:

- revision exhaustion is checked before text/preedit/selection publication; an exhausted
  activation no longer exposes a mutation snapshot, and revision reseeding occurs only
  under a successfully-created new activation epoch;
- simultaneous revision/activation exhaustion does not partially publish a new authority
  tuple;
- legacy preedit payload allocation is staged before semantic composition publication;
- native-text callback `Program_Error` and successful-but-malformed snapshots become
  sticky `CONTRACT_VIOLATION` at the common Display boundary while foreign callbacks
  remain non-unwinding.

Hardening findings and completion evidence:

**TI-H02 — complete (2026-09-13): logical commit remains final when derived
presentation refresh fails.** `Text_Field.apply_text_transaction_internal` now has an
explicit semantic commit point. All ordinary rejection paths finish before committed
buffer, selection/composition, and editor revision publication. The commit then publishes
one Text_Field-owned refresh revision and invalidates any cursor rectangle derived from
the older text. From that point onward the transaction result remains `Applied`; layout,
UTF-16/cursor geometry, scroll state, native cursor staging, and paint publication are
derived work and cannot reverse the logical mutation.

The repair adds no manager, queue, task, global registry, or same-input-context retry. A
Text_Field owns at most one coalescing refresh obligation identified by editor revision.
The first post-commit reconciliation runs outside the transaction critical section, then
normal measure/arrange/draw and Cim cursor-flush opportunities reuse the same bounded
owner state. A newer semantic commit subsumes an older pending refresh. Completion and
diagnostic publication are exact-revision checked so an older repaint attempt cannot
clear or claim failure ownership for a newer commit. One unresolved failure streak is
reported once through the existing logging path; successful completion clears that
diagnostic ownership. Persistent derived failures remain visible on their later
presentation opportunity rather than being misreported as text mutation rejection.

Deterministic fault injection proves both sides of the post-commit boundary. A derived
layout/cursor refresh failure and a repaint-publication failure both preserve `Applied`,
retain exactly one logical text/revision advance, reject replay of the already committed
transaction as `Stale_Revision`, and settle through an ordinary later draw. A second
transaction supersedes an older failed refresh without losing either commit. The existing
Cim adapter also remains `Ok` when its logical commit succeeds and the injected refresh
then fails. A 10,000-transaction long-run alternates one-byte replacements while injecting
periodic refresh/repaint failures; all 10,000 commits remain `Applied`, revision advances
exactly 10,000 times, and no refresh/diagnostic obligation remains at the end.

Current FreeBSD validation passes strict warning-as-error `rake test-build` in debug and
release, and both no-display executions reach **104 suites / 626 cases / 3,100 of 3,100
assertions passed with zero assertion failures**. The remaining 22 suite errors are the
unchanged Sonbal XCB/display authorization boundary. `rake verify-ada-sdk-interface` also
passes. TI-H02 adds no public text-input operation or C surface.

**TI-H01 — complete (2026-09-13): maximum-budget Text_Field transaction staging no
longer holds LCBS.** Transaction shape validation still occurs before LCBS. The first LCBS
opportunity now validates lifecycle/focus/activation/revision, captures one independent
committed-buffer value plus the exact revision/activation tuple, and releases the Widget
boundary immediately. Composition publication payloads, all sequential edit application,
UTF-8 scalar-boundary/range validation, final selection validation, and the potentially
expensive <=64-edit / <=1 MiB candidate reconstruction then run outside LCBS. Candidate
editing uses the owned `Unbounded_String` value directly rather than materializing the
entire candidate as a `String` for every edit.

Publication reacquires LCBS and revalidates the exact captured authority. A lifecycle/focus
or activation change returns `Stale_Activation`; an intervening semantic mutation returns
`Stale_Revision`. Only an unchanged authority publishes the pre-staged buffer, selection,
composition, and revision atomically, after which the TI-H02 derived-presentation
obligation proceeds normally. No queue, worker, cache, global registry, runtime-private
string representation hook, or Text Editor-specific mechanism was introduced. The
small-buffer Text_Field staging algorithm remains explicitly unsuitable as the Text Editor
storage architecture. Current supported GNAT 16 `Unbounded_String` assignment uses
implicit sharing/copy-on-write, so snapshot and final value publication do not rebuild the
payload while LCBS is held. No private runtime representation is used; if a future Ada
runtime implements those value assignments as deep copies, revalidate this latency
invariant before treating TI-H01 as preserved on that toolchain.

Deterministic regression covers the existing extreme bounds. One transaction with exactly
64 sequential edits and exactly 1,048,576 replacement bytes commits successfully as one
revision. A test-only staging pause proves another task can capture a Text_Field snapshot
while that maximum-budget transaction is between its initial LCBS snapshot and final publish.
An intervening `set_text` causes the staged maximum-budget candidate to fail final
revalidation as `Stale_Revision` without overwriting the newer text. A focus-out/focus-in
cycle while staging is paused replaces the activation epoch and causes `Stale_Activation`
even though focus is live again at publication time.

Current FreeBSD strict warning-as-error `rake test-build` passes in debug and release. Both
no-display binaries execute **104 suites / 628 cases / 3,112 of 3,112 assertions passed
with zero assertion failures**; the remaining 22 suite errors are the unchanged Sonbal
XCB/display authorization boundary. `rake verify-ada-sdk-interface` passes. TI-H01 adds no
public Ada operation or C surface.

**Historical next phase:** TE-C4 bounded caret hit testing and interaction geometry
in `text-editor.md`, now complete. TE-PC2..TE-PC4/TE-C1..TE-C3/TI-H02/TI-H01
preserved the accepted canonical transaction/revision/activation semantics while
closing failure-atomicity and bounded-LCBS latency hardening. The Current Checkpoint
and [portfolio index](README.md) own the current resume.

## 6.3 DCTR/LCBS/EBRA Impact Audit

The 2026-08-30 audit does not currently justify changing the core DCTR/LCBS/EBRA architecture direction. The impact is asymmetric:

- **DCTR:** no change candidate. DCTR owns bounded snapshot recovery and Display reconciliation. The text-input/editor lifetime problem does not alter its producer-side retry, recovery snapshot or native reconciliation invariants.
- **LCBS:** core direction remains valid and is directly useful. The filed/current LCBS text already requires logical invalidation to block new execution-path reference acquisition before physical reclamation. The ordinary non-Window Widget implementation and contradictory lifecycle prose were repaired to conform to that direction; deterministic regressions now cover admission closure and interrupted-phase resume. This remains evidence for LCBS, not a reason to weaken or redesign it.
- **LCBS formal evidence gap:** `LCBS_thread_safe.tla` models destruction as one logical invalidation step and therefore does not expose a state where derived resources are partially torn down while new logical admission is still possible. `widget_state_machine.tla` models `Destroying`, tree membership and pinned references, but not derived-resource teardown/admission composition. Deterministic evidence now covers the missing seam: no derived teardown may begin while the Widget remains logically admissible as `Alive`, for both access-based `destroy` and direct public `finalize`. A small companion model, `LCBS_widget_teardown_admission.tla`, has been added instead of broadening the main LCBS model. TLC execution is still pending because no external `TLA_JAR` is configured and project rules keep `third-party/` out of this work.
- **EBRA:** no core change candidate. EBRA explicitly defines text as GUI logical state and defines the Session execution boundary as a technical safety condition rather than a particular main loop or thread. A Cim callback or other foreign processing opportunity may therefore enter the applicable logical boundary after validation; it does not have to become a generic queued Session event merely because it originated outside the host loop. Native/provider work remains outside that logical boundary and follows the existing Display/provider execution contracts.

The lifecycle repair confirms **implementation + focused formal/regression evidence**, not a DCTR/LCBS/EBRA redesign. If later text-input implementation contradicts a filed invariant or formal assumption, stop and reopen that specific P package rather than forcing compatibility.

## 7. Architecture Approval Checkpoint

The user directly approved all six architecture choices on 2026-08-30. The approved meaning is:

1. text operations target an exact editor context and normally commit logical state directly under
   LCBS rather than through the generic Session Event queue; no foreign/native call runs while that LCBS
   authority is held;
2. Cim 3.x / Guiyom use a bounded atomic ordered text-edit transaction plus explicit resulting
   selection/composition/preedit state, without prematurely freezing the primitive-operation record;
3. range-sensitive operations derived from editor snapshots use an expected editor revision or
   equivalent validity authority so stale offsets fail rather than silently retarget/rebase;
4. focus activations use an explicit epoch/generation (or equivalent identity), while only context
   destroy/close is a callback-lifetime quiescence boundary; focus-out itself does not block on
   arbitrary provider progress;
5. repair the non-Window common Guiyom Widget lifecycle so `Destroying` admission closure precedes
   derived owned-resource teardown, preserving the already-staged Window lifecycle behavior;
6. choose canonical UTF-8 byte offsets at scalar boundaries. The concrete implementation now fixes the width at 64 bits.

The representation-stage decisions listed at the approval point are resolved for offsets, revision/activation width, primitive range replacement, V3 bounds and composition/snapshot shape. The text callback/runtime signatures and Guiyom adapter lifetime machinery are now implemented as the focused V3 migration described above; key/candidate surfaces remain separate KEYMOD/compatibility work.

Production order after approval: ordinary Widget lifecycle repair, concrete Cim 3 / Guiyom text representation, and the text callback/runtime + adapter migration are complete with deterministic regressions. Cim validation passes 52/52 assertions and the accepted text/callback Guiyom source passed FreeBSD X11 at 69/69 suites, 446 cases, and 2,191/2,191 assertions. The text-input gate is closed; subsequent KEYMOD implementation state is owned by `key-modifier-input-contract.md`.
