# File Dialog Roadmap

## Current Checkpoint

- **2026-10-16 native cancelled-worker teardown fixture hardening.**
  Two authenticated Linux GNOME Release/Debug runs independently
  failed cancellation-before-listing-worker and
  cancellation-before-validation-worker cases with a retryable
  Window Registry quiescence diagnostic. Releasing the respective
  Blocking_Gate had not proved the queued callback and occupied
  Session workers had completed. The **shared native fixture
  finalizer** waits for exact worker-pool idle, drains completed
  handoffs through Session's existing owner, and verifies zero
  outstanding logical work and zero completed receipts while
  pumping bounded ordinary Session opportunities. Parent Window
  and Session retire only afterward, preserving the stack-owned
  gates' lifetimes. The listing-cancel cleanup separately retains the
  first failure if cleanup also fails. Worker callbacks, File
  Dialog product contract and Session retryable teardown semantics
  are unchanged.
  The final source-current FreeBSD Xvfb and authenticated Linux
  GNOME Debug/Release native suites all pass. Earlier intermediate
  Linux RED receipts and the independent XCB WM-timing gate are
  owned by
  [TS-09](DCTR-LCBS-EBRA-technical-soundness.md#current-checkpoint).
  FDLG-05 remains complete; this is a fixture lifetime correction,
  not renewed operator File Dialog acceptance.

- Ordinary File Dialog presentation and interaction review is now integrated into
  the existing `guiyom-demo` application. Menus & Dialogs exposes public-API Open,
  Select Directory, and Save consumers with visible prompts/results inside a
  scrollable page. This supports pointer-selection versus explicit activation,
  navigation, Save replacement confirmation, Cancel/title-bar Close, resize,
  repeated open/close, and long-lived application use without a test-only Session
  hook. Initial-directory capture is target-selected and lossless: POSIX uses the
  current-directory byte path and Windows uses `GetCurrentDirectoryW` UTF-16. The
  completion preview is bounded and escapes non-printable/non-ASCII native units.
  An app-owned protected activity gate owns the active-dialog handoff and suppresses
  UI publication during shutdown; cleanup destroys any active modal before Session
  teardown. The standalone File Dialog acceptance fixture remains for focused
  orchestration an ordinary consumer should not own, currently worker saturation /
  delayed-listing and retained regression coverage for the Stage-3-post-completion
  lifecycle race. The 2026-09-13 FreeBSD X11 recurrence, root-cause repair, and
  six-stage native rerun described below close FDLG-05 without changing this
  application-facing split.
- Demo shutdown handling now also joins File Dialog completion callbacks that
  already passed the shutdown publication gate. `begin_completion` retires the
  active-dialog handoff and admits UI publication only while shutdown is open; an
  in-flight count then keeps cleanup from destroying page Widgets until every
  admitted callback has completed. Shutdown closes new publication first, destroys
  any still-active dialog, and waits for the admitted callbacks to drain. New
  manual-dialog admission is also closed while a completion callback is in flight,
  so a callback cannot overlap replacement-dialog publication. Counter overflow and
  underflow remain fail-fast contract violations. This is demo-lifecycle hardening;
  no public Guiyom API or File Dialog ownership contract changed. Debug and release
  warning-as-error `rake demo-build` both pass after the final admission checks.
  The later FDLG-05 recurrence was resolved independently in the Window Registry;
  this demo path remains ordinary application QA rather than an acceptance
  prerequisite.
- Debug/release warning-as-error `rake demo-build` and `rake test-build` pass with
  the demo integration. Both no-display runs execute 97 suites / 565 cases / 2,874
  assertions with 2,874/2,874 passing and only the unchanged 22 Sonbal XCB/display
  environment errors; all four File Dialog suites and `Tests.Session_Event_Source`
  pass in both profiles. No public Guiyom API changed.
- Historical FDLG-05 native-presentation acceptance first reproduced the defect.
  The first authorized
  FreeBSD 15.1 X11 run passed Stage 1 keyboard Open and Stage 2 constrained
  Select, then failed immediately after Stage 3 Save/text input: the host Event
  Loop returned `CALLBACK_FAILED` (`-1000005`) while XCB also reported a protected
  object operation after finalization. An immediate rerun completed all six stages,
  but a later production-`Session.Event_Source` run reproduced the same
  `CALLBACK_FAILED` immediately after Stage 3 passed. This established a real
  intermittent lifecycle/concurrency defect rather than a one-off anomaly. The
  2026-09-13 FreeBSD recurrence below finally captures its originating exception
  and closes that gate with a lifecycle-owner repair.
- A later authorized X11 run intentionally exercised Cancel and wrong operator
  input. Stages 1-3 correctly treated Cancel as retry, but Open-file dialogs in
  Stages 4 and 6 exposed a concrete interaction bug: one primary pointer click
  on a file row selected the row and immediately dispatched semantic activation,
  which was equivalent to selecting the file and pressing Open. Root cause was
  the generic `List_View` pointer-release path dispatching `on_item_activated`
  after selection, which File Dialog had interpreted as its Open/Select semantic
  action. Generic `List_View` behavior is unchanged. File Dialog now distinguishes
  pointer activation from explicit keyboard activation: Open/Select modes consume
  one pointer click as selection only, while Enter still runs the existing item
  activation path; Save preserves its prior single-click filename/navigation
  behavior. In Open mode, pressing the primary Open action on a selected directory
  now performs directory navigation. No public List View or File Dialog API surface
  changed.
- Deterministic regression now proves File Dialog semantics: one click on either a
  directory or file in Open mode only selects; Open on a selected directory
  navigates; and Enter on the selected file accepts it. The acceptance Stage 4
  instructions now require a one-click file-row check before Cancel. Once an
  acceptance failure is recorded, the fixture also rejects further stage launches
  while its Event Loop is quitting instead of accumulating follow-on noise.
- The next operator follow-up showed two fixture-level usability problems, not a
  new File Dialog product defect. Stage 2 had always required `Select` with no row
  selected to PASS and advance; `Cancel` deliberately retried the same stage, but
  the `CANCEL:` presentation was easy to read as the required finishing action.
  Stages 1-3 now label the advancing action as `PASS` and Cancel/file-dialog
  title-bar Close as `RETRY` that never advances. Stages 4-6 explicitly accept
  Cancel or the file-dialog title-bar Close as the required PASS path. The File
  Dialog's native Window-close behavior itself remains unchanged and is already
  covered by deterministic regression as exactly one `Cancelled` completion.
- Closing the separate acceptance host Window before completion previously called
  the fixture's failure path and therefore ended in a `PROGRAM_ERROR` traceback.
  The host close request now records a distinct operator abort, quits the Event
  Loop, performs normal cleanup, and returns a failing acceptance exit status with
  a concise `[ABORTED]` result instead of reporting a product/test failure or
  raising `PROGRAM_ERROR`. Host abort never counts as PASS, and a late completion
  cannot restart stage UI after abort. No production source or public API changed.
- The first authorized X11 rerun after that correction confirms the intended
  fixture control flow. Stage 1 passed; Stage 2 produced two `Cancelled` retries
  without advancing, then `Select` with no row selected advanced to Stage 3; Stage
  3 Save replacement passed; and closing the acceptance host produced the concise
  `[ABORTED]` result with normal cleanup and no `PROGRAM_ERROR` traceback. The
  completion log intentionally records only `Cancelled`, so it does not by itself
  distinguish the Cancel button from the File Dialog title-bar Close source. The
  remaining X11 gate is therefore one uninterrupted six-stage completion on the
  corrected fixture, not another host-abort/retry semantics probe.
- A further authorized X11 Stage 2 probe exposed a fixture oracle defect.
  `Select Directory` correctly accepts the current directory when no row is
  selected, so selecting immediately in the initial deep directory is valid,
  and selecting after `Up` correctly returns that parent directory. The fixture
  had hard-coded only the initial deep path as acceptable and therefore reported
  a false product failure after valid `Up` navigation. Stage 2 now creates a
  visible long-named child in the initial deep directory and has one deterministic
  path: resize and inspect the deep layout, click `Up` exactly once, leave the
  parent listing unselected, then `Select` the current parent directory. A valid
  but different accepted directory is an operator retry rather than a product
  failure. Known stage failures also terminate with a concise non-zero `[FAILURE]`
  result instead of adding a second `PROGRAM_ERROR` traceback after the recorded
  failure. No production source or public API changed. Debug and release
  warning-as-error acceptance builds pass.
- To capture the hidden originating exception, one temporary acceptance build
  replaced the target `Session.Event_Source` wrapper with a diagnostic handler that
  called the same Session processing entry point and printed escaping exceptions.
  That instrumented build completed all six X11 stages successfully, but the pass
  is not production-path closure evidence because the wrapper/timing changed. The
  temporary handler has been removed. The production eventfd `Session.Event_Source`
  now preserves its native diagnostic log and also emits callback-failure exception
  information to standard error. Normal processing is unchanged; only the already
  fatal `CALLBACK_FAILED` path gains terminal observability. The acceptance binder
  still retains GNAT tracebacks, so the next recurrence should expose the original
  exception and call chain without replacing the production adapter.
- The native regression suite retains the 64 repeated Save cycles that enter
  `existing.txt` incrementally through `Text_Field`, establish the first-Save
  replacement confirmation, accept on the second Save, and wait for both the
  Session blocking worker and dialog retirement to quiesce before the next cycle.
  The 2026-09-12 FDLG-05 reproduction follow-up closes a test-path gap in that
  scenario: post-completion retirement is no longer driven by the private
  `process_event_queue_opportunity_for_test` shortcut. The repeated Save path now
  registers the production eventfd `Guiyom.Session.Event_Source`, waits for the
  blocking worker to relinquish ownership without directly dispatching the
  Session, and requires the resulting maintenance/terminal-destroy/Widget-GC work
  to quiesce through the real Clair Event Loop callback. A second conditional
  64-cycle scenario uses the real XCB Runtime when `DISPLAY` is available, so
  Xvfb and native X11 exercise the exact XCB + production Event Source + worker
  completion combination implicated by the FreeBSD acceptance failure; ordinary
  no-display runs skip only that XCB-specific scenario explicitly.
  On Debian, debug and release no-display runs now execute 97 suites / 570 cases /
  2,887 assertions with 2,887/2,887 assertions passing and only the unchanged 22
  display/XCB environment errors. Xvfb executes 97 suites / 687 cases / 3,602
  assertions with `Tests.File_Dialog_Native` passing; 3,601/3,602 assertions pass
  and the sole failure remains the pre-existing `Tests.Thread_Stress` native-size
  prerequisite. Three additional consecutive debug Xvfb full runs repeat that
  result with zero `Guiyom Session Event Source: callback failed` diagnostics,
  and release Xvfb does the same. Debug/release warning-as-error `rake test-build`
  and `rake file-dialog-acceptance-build` pass. This narrows the defect rather
  than closing it: the production Event Source wrapper and ordinary XCB worker
  completion sequence do not reproduce the twice-observed FreeBSD failure under
  Linux/Xvfb. Real FreeBSD X11 timing/backend interaction therefore remains a
  historically high-value recurrence boundary, but it is no longer an immediate
  portfolio prerequisite.
  A second 2026-09-12 narrowing step targets the remaining Stage-3 differential:
  real native input/focus already staged when the validation worker destroys the
  dialog. The XCB child Tester now exposes the existing private production key
  projection helper without adding a public/runtime behavior path. In each XCB
  repeated-Save cycle the filename `Text_Field` is made the actual Widget focus
  owner, then one native XCB `Key_Release` and one native `Focus_Out` observation
  are staged but deliberately left undispatched before the second Save activation.
  The validation worker accepts the Save and destroys the dialog first; only then
  may the production `Session.Event_Source` process the now-stale input/focus plus
  retirement/GC work. Debug Xvfb `Tests.File_Dialog_Native` passes this 64-cycle
  path, three additional consecutive debug Xvfb full runs repeat the pass with
  zero callback-failure diagnostics, and release Xvfb does the same. Debug/release
  no-display runs remain 2,887/2,887 assertions PASS with only the existing 22
  display-environment errors. The canonical Rake build entry is temporarily
  blocked before Guiyom compilation by the external Clair worktree currently
  lacking `clair_common.gpr`; using the already-generated test registry, direct
  warning-as-error `gprbuild` compiles/links the changed debug and release test
  executables successfully. This further excludes ordinary stale XCB key/focus
  dispatch after worker-side dialog destruction on Linux/Xvfb, but still does not
  erase the twice-observed FreeBSD defect. On 2026-09-12 the maintainer deferred
  another FreeBSD X11 recurrence run because
  switching the then-current Wayland-oriented Sonbal environment was not worth
  blocking unrelated progress. On 2026-09-13 Sonbal was running on FreeBSD and an
  authorized production-`Session.Event_Source` acceptance finally reproduced the
  defect while the operator exercised repeated Stage 2 retries. The fatal wrapper
  exposed the originating exception as `PROGRAM_ERROR: Guiyom.Widget: measure
  requires an Alive widget`. The retained traceback resolves through
  `Session.Event_Source.on_io` -> `process_event_queue_opportunity` ->
  `process_frame_event` -> `dispatch_z_order_snapshot` -> Window dispatch ->
  `on_paint` -> `resolve_pending_layout` -> `Widget.measure`. Clair therefore
  delivered the Guiyom callback failure correctly; it was not the source of this
  File Dialog failure. The independent Nimf `CALLBACK_FAILED (-1000005)` was a
  distinct Clair Systray stand-alone-library elaboration failure, not evidence
  for this root cause. Clair subsequently fixed that external defect in `e4b01dd`
  and closed the FreeBSD static/static-pic SAL packaging follow-up in `4638026`.

  The Guiyom defect was in `Window_Registry.retire`: after publishing the Registry
  entry as `Retiring`, it issued the logical-cleanup claim even when an already
  issued Window call lease still held `active_call_count > 0`. That allowed logical
  destruction to race a previously admitted frame dispatch, which could reach
  `Window.on_paint` after the Widget had left `Alive`. The Registry already had the
  correct continuation: `release_call` starts direct cleanup when the final active
  lease returns. The repair therefore adds no new lock, queue, lifecycle state,
  retry loop, manager, or global authority. `retire` now issues its cleanup claim
  only when the existing `cleanup_step_is_runnable` gate confirms that no active
  call lease remains; otherwise the final `release_call` resumes the existing
  cleanup path.

  A deterministic Reference Runtime regression acquires a real Window call lease,
  requests Window destruction, and requires the Widget lifecycle to remain `Alive`
  until that lease is released. It failed before the repair (`expected TRUE`,
  `actual FALSE`) and passes afterward, while the last lease release still completes
  retirement. FreeBSD debug and release warning-as-error test builds pass. Their
  no-display runs execute 97 suites / 571 cases / 2,889 assertions with
  2,889/2,889 assertions passing; the unchanged 22 suite errors are only the Sonbal
  XCB/display authorization boundary. The repaired debug acceptance executable then
  completed all six authorized FreeBSD X11 stages through the production Event
  Source, including operator retry paths, Save replacement, delayed-listing
  single-click selection, File Dialog title-bar Close, missing-directory feedback,
  and three repeated lifecycle cycles, ending with `[SUCCESS]` and no callback-
  failure diagnostic. A temporary completion-kind print used only to distinguish
  the Stage-4 operator action was removed after it confirmed title-bar Close
  publishes `Cancelled`. No public SDK/ABI surface changed. This closes FDLG-05.
- The backend-neutral Linux/FreeBSD fixture covers ordinary/constrained layout,
  keyboard-only Open, deep/long-path Select, Save replacement confirmation,
  deterministically delayed listing feedback, missing-directory feedback,
  selection-only pointer behavior, and repeated open/cancel lifecycle. The
  constrained stage deliberately uses operator resize rather than
  `request_client_size`, because the accepted Wayland production contract does
  not provide ordinary client-selected exact sizing. Sonbal has no persistent
  `DISPLAY` or `WAYLAND_DISPLAY`, so operator presentation evidence remains
  external. Ordinary native interaction remains available through the production
  demo when an operator session is convenient, but it is not the current portfolio
  gate. The standalone fixture remains the targeted path for worker saturation and
  controlled defect reproduction. If any future practical native path prints
  `Guiyom Session Event Source: callback failed - ...`, preserve the full
  exception/traceback before changing lifecycle code; the 2026-09-13 repair does
  not justify weakening that diagnostic discipline.
- Status: **FDLG-05 complete**. FDLG-01 deterministic navigation, FDLG-02
  direct-rendered composition, FDLG-03 bounded native filesystem/failure semantics,
  and FDLG-04 public-contract/DCTR-EBRA audit are complete. FDLG-05 now adds the
  repaired Window-retirement/call-lease race, deterministic regression, and final
  authorized FreeBSD X11 six-stage native acceptance. No C File Dialog API is added
  without a concrete C consumer.
- Public `Guiyom.Widget.File_Dialog` now exposes only `Mode`, a lossless
  `Native_Path` value and kind-specific constructors/accessors, terminal
  `Completion`, `Completion_Handler`, and the native `create` operation returning
  the existing non-owning `Guiyom.Widget.Window.Handle`. The former deterministic
  construction overload is private and reachable only through the white-box test
  child. POSIX byte identity and Windows UTF-16 identity remain exact; display text
  is not part of application path identity. The returned dialog Handle is retired
  before terminal completion is invoked, so copied handles are stale by callback
  entry while the parent remains safely reentrant under its normal contract.
- `Guiyom.Session` now owns one lazily initialized, Session-local bounded internal
  executor by reusing `Clair.Worker_Pool`: two workers and eight pending jobs. No
  File Dialog-specific pool, process-global worker state, registry, scheduler, or
  cache was added. Successful submission transfers one heap work item to the
  Session; completions remain bounded and are reclaimed on later admission or
  Session teardown. Shutdown closes worker admission and drains accepted work
  before Session teardown completes. A native call that never returns can delay
  teardown of that Session, as allowed by the existing Worker Pool contract, but
  it holds no Widget/LCBS authority and consumes no worker capacity from another
  Session. File Dialog is the only current consumer of this internal handoff.
- Each native File Dialog owns at most one logical filesystem work item through
  `filesystem_work_in_flight`. The worker captures the dialog's current generation
  only after it receives execution time, so queued rapid navigation coalesces to
  the newest directory without queuing one job per click. If navigation changes
  while enumeration is already running, bounded batch publication rejects the
  stale generation, closes that cursor, and the same owned worker may continue
  with the new current generation. Cancel/Window teardown closes LCBS admission; a
  late worker retains only the dialog storage barrier long enough to observe that
  closure and cannot repopulate or re-complete the destroyed dialog.
- All `open`/`read_batch` and fresh `query_kind` filesystem operations execute
  without a Widget/LCBS lease. Only bounded result publication reacquires the dialog
  boundary. Listing publication validates the directory generation; validation
  publication additionally validates a monotonic per-dialog validation revision.
  The initiating callback now passes the exact directory generation captured with
  its selected path, so a navigation race cannot attach an older selection to a
  newer generation. Repeated native activation/acceptance requests coalesce to one
  dialog validation worker while a newer request invalidates an older result. A
  type change or disappearance refreshes the current directory instead of accepting
  a stale path. Cancel/teardown closes admission before a late result can navigate
  or publish terminal completion.
- The existing 128-entry / 512-KiB per-batch and 4,096-entry / 2-MiB retained
  listing budgets remain the memory and per-publication bounds. Resource exhaustion
  clears partial selectable state and produces visible controlled failure rather
  than retaining an arbitrary prefix. Validation retains one path/request record
  per dialog and shares the Session's existing bounded worker capacity. Save adds
  only one dialog-owned confirmation tuple `(generation, Native_Path)`: a missing
  leaf is accepted only after the exact parent is freshly observed as a directory;
  an existing regular file requires a distinct second Save activation, and that
  activation revalidates again before acceptance. A different candidate, navigation,
  type change, or failure cannot reuse the prior confirmation. File Dialog itself
  never creates, truncates, replaces, or writes the candidate.
- `Guiyom.File_Dialog_Filesystem` remains the target-neutral native boundary. POSIX
  uses `opendir`/`readdir` plus `fstatat` fallback and Windows uses the corresponding
  `FindFirstFileW`/`FindNextFileW` and attribute APIs. Canonical identity remains
  exact POSIX bytes or Windows UTF-16 units, while `display_text` may escape invalid
  presentation units. `parent_path` is lexical and root-aware; native operations
  reject relative paths rather than acquiring process-CWD authority.
- Debug and release `rake test-build` pass on the current FreeBSD target. The
  corresponding no-display runners now execute 97 suites / 564 cases with
  2,871/2,871 assertions passing; 75 suites pass and the same 22 errors remain only
  the known Sonbal XCB/display-environment boundary. `Tests.File_Dialog`,
  `Tests.File_Dialog_Filesystem`, `Tests.File_Dialog_Native`, and
  `Tests.File_Dialog_State` all pass. The native suite covers multi-batch real
  enumeration, child/Up navigation, missing-directory failure, deterministic
  queued-generation coalescing, cancellation before queued filesystem execution,
  fresh type-change rejection, successful Open/Select acceptance, latest-request
  validation coalescing, cancellation while validation is queued, missing Save
  candidates, existing-file confirmation/revalidation, candidate-scoped
  confirmation, directory collision, a vanished Save parent, process-enforced
  permission denial, and 64 consecutive native create/load/cancel/destroy cycles.
  The permission scenario explicitly avoids claiming evidence when run as effective
  root because root bypasses ordinary mode checks. `rake verify-ada-sdk-interface`
  also passes, confirming that this internal work does not widen the supported Ada
  SDK surface.
- The Windows branch of the native C shim previously compiled cleanly with
  `x86_64-w64-mingw32ucrt-gcc -Wall -Wextra -Werror`; full Windows native Guiyom
  validation still requires the external Windows Skia/toolchain inputs recorded by
  the project build roadmap and is not a blocker for this backend-neutral handoff.

## Goal And Minimum User Flow

The minimum File Dialog lets an application choose one existing file, choose one
existing directory, or choose a pathname for saving while retaining Guiyom's own
visual and interaction language.

A completed minimum dialog provides:

- one modal Guiyom-rendered child Window created through the existing Dialog path;
- an explicitly owned current-directory value and a visible current-location
  presentation;
- parent-directory navigation and activation of a listed child directory;
- a scrollable list of selectable child entries;
- a filename field only when `Save_File` requires one;
- one mode-specific primary action plus Cancel;
- predictable keyboard focus, activation, dismissal, and focus return through the
  existing Window/Dialog contracts;
- one terminal accepted/cancelled outcome without a nested synchronous event loop;
  and
- controlled error presentation for inaccessible, vanished, invalid, or
  resource-limited directory state.

The first slice does not need a breadcrumb framework, places sidebar, icon grid,
preview panel, toolbar framework, or custom file-manager shell. A plain current
location, Up action, entry list, optional filename field, and bottom action row are
sufficient.

## Ownership And Boundary Rules

The dialog must not change the host process current working directory. Navigation
is expressed entirely through explicit path values owned by the dialog instance.
There is no process-global "last directory", singleton file-dialog manager, hidden
current Session/Window, or thread-local navigation state.

The visible dialog is composed from ordinary Widgets under the Window/Session
lifetime model. Filesystem enumeration and metadata work are not performed while
Widget-tree/LCBS mutation authority is held. Slow or hostile filesystem behavior
must therefore be separated from Widget mutation and returned as bounded immutable
results or an equivalently ownership-controlled handoff.

Only one directory generation is current for a dialog. Navigating again or closing
the dialog invalidates older enumeration work. Late results from an older
navigation generation must not repopulate the new directory or retain the Window
past teardown.

The exact worker/event-loop mechanism is deliberately undecided until the
filesystem audit. Reuse an existing bounded owner and scheduling primitive if it
fits. Do not create a File_Dialog task pool, provider hierarchy, scheduler,
registry, or cache merely because asynchronous enumeration may be needed.

## Path And Filesystem Contract

Path representation is an implementation prerequisite, not something to guess
from the visual text field. The implementation audit must reuse an existing
portable, lossless path contract when one exists or establish the smallest such
value boundary when it does not. In particular:

- the application result must not be reconstructed from a lossy display string;
- POSIX byte-path and Windows native path semantics must not be silently collapsed
  into one backend-specific encoding assumption;
- path joining, parent traversal, root detection, and filename validation use the
  chosen path contract rather than ad-hoc string concatenation; and
- UI rendering may present a readable path form without claiming that the rendered
  text is the canonical filesystem identity.

The dialog enumerates one directory only. It does not recursively walk subtrees,
so symlink cycles do not justify a traversal graph or recursion framework.
Directory-entry type or existence may change between enumeration and activation;
the selected entry is revalidated at acceptance, and a mismatch becomes a normal
recoverable filesystem outcome.

Returning a pathname is not a security guarantee that the same filesystem object
will still exist when application code later opens it. The minimum dialog does not
claim to eliminate TOCTOU races after returning a path. If a future consumer needs
an already-open capability/handle with stronger authority, that is a distinct
requirement and shall not be smuggled into this pathname-selection contract.

## Bounded Enumeration And Scale

A directory may contain millions of entries or reside on a slow, failing, remote,
or adversarial filesystem. File_Dialog therefore must not synchronously enumerate,
stat, sort, allocate, or render an unbounded directory while holding Widget or
Session-critical authority.

The implementation shall establish explicit finite bounds for:

- entries admitted per enumeration batch;
- work performed per processing opportunity;
- retained entry/path/metadata bytes per dialog;
- outstanding filesystem work per dialog; and
- error/retry state retained after failure.

Navigation to a new directory cancels or invalidates obsolete work without waiting
for every stale result to become visible. A directory that exceeds the supported
retained-entry/metadata budget produces an explicit resource-limit presentation or
other controlled bounded behavior; it must not exhaust memory or freeze unrelated
Sessions.

The minimum list needs only enough metadata to identify a display name and whether
an entry is navigable/selectable for the current mode. File size, modification
columns, thumbnails, MIME sniffing, and per-entry icon discovery are not mandatory
for the first slice and must not become an O(N) metadata storm by default.

Global alphabetical sorting of an arbitrarily huge directory is likewise not an
implicit requirement. If implementation evidence shows that sorting is needed for
usable normal directories, it must still respect the same finite retained-work and
memory bounds rather than silently converting the dialog into an unbounded file
manager.

## Mode Semantics

`Open_File` accepts one currently valid existing file and does not accept a
directory as the terminal result. Activating a directory navigates into it.

`Select_Directory` accepts one currently valid directory. The exact interaction
for accepting the current directory versus a selected child directory should be
chosen by the smallest usable implementation and native review rather than frozen
in advance.

`Save_File` combines the current directory with a validated filename and returns a
candidate path; it does not itself create, truncate, or write the target. Existing
file replacement requires an explicit confirmation step before acceptance. That
confirmation reduces accidental overwrite but does not claim atomicity against
filesystem races after the path is returned.

Cancel performs no filesystem mutation. External Window close follows the same
terminal cancellation policy unless implementation evidence proves a stronger
reason to distinguish it.

Each presented dialog has at most one terminal application outcome. Completion is
delivered through ordinary Guiyom processing, not by running a private/nested main
loop. Exact callback/result/handle types remain implementation-derived until the
lifetime and reentry tests prove the smallest public shape.

## FDLG-01. Contract Audit And Deterministic Navigation Slice — COMPLETE

When activated:

- audit current Dialog, Window lifetime/modal behavior, List_View virtualization,
  Text_Field editing, Scroll, focus/keyboard activation, and Theme/layout contracts;
- audit existing portable filesystem/path primitives before adding any Guiyom
  filesystem abstraction;
- choose the canonical lossless path representation and explicit dialog owner;
- build deterministic directory data for navigation, stale-generation, failure,
  and huge-directory/resource-limit tests without requiring a native desktop; and
- keep the application API private while the ownership/result shape is still being
  tested.

Completion evidence: `Guiyom.File_Dialog_State` now owns the deterministic
slice. `Native_Path` preserves exact POSIX byte identity or Windows UTF-16 code
units independently of display text. `Batch` and `Context` enforce the finite
entry/byte budgets recorded above, generation-tagged publication rejects stale
work, resource exhaustion clears partial selection authority, cancellation
contains late results, and no worker/callback/native handle is introduced. The
four-scenario `Tests.File_Dialog_State` suite covers path identity, navigation and
staleness, selection/cancel/repeated lifetime, and failure/resource limits. FDLG-01
therefore meets its exit condition without depending on a native desktop.

The audit deliberately does **not** select a filesystem worker or enumeration API.
Current Clair offers useful Unix path metadata/open primitives but no portable
lossless bounded directory iterator; adding such a facility before FDLG-03 native
filesystem evidence would be speculative. FDLG-02 can consume deterministic
batches directly while composition semantics stabilize.

## FDLG-02. Direct-Rendered Dialog Composition — COMPLETE

Compose the minimum presentation from existing Guiyom controls:

- `Dialog.create` for the modal child Window;
- current-location presentation and one Up action;
- one scrollable `List_View` entry surface;
- `Text_Field` only for Save mode;
- Cancel and one mode-specific primary Button; and
- existing focus, theme, scale, layout, and Window-close behavior.

Do not add a dedicated file-row Widget, breadcrumb Widget, icon subsystem, custom
scroll implementation, or new modal framework unless an existing control proves
insufficient under a concrete test.

Completion evidence: the private `Guiyom.Widget.File_Dialog` composition now
uses only the controls listed above over `Guiyom.File_Dialog_State`. Its retained
List adapter and parent-chain callback retains keep the dialog owner storage valid
across reentrant List/Button callbacks; accepted/cancelled completion is terminal
and occurs after Window retirement. The deterministic five-scenario
`Tests.File_Dialog` suite covers mouse and keyboard navigation, Up, selection and
all three mode semantics, feedback, exact POSIX/Windows Save identity, modal
rollback, close/cancel, focus return, resize/scale propagation, and repeated
lifecycle. FDLG-02 therefore meets its exit condition without backend-specific
presentation code or a native desktop.

## FDLG-03. Real Filesystem Enumeration And Failure Semantics — COMPLETE

The native boundary, blocking-work handoff, listing/navigation, native
activation/acceptance revalidation, and Save revalidation/confirmation slices are
complete.
`Guiyom.File_Dialog_Filesystem` provides the bounded portable directory cursor,
lexical native parent traversal, stable presentation conversion, and fresh
`query_kind` path-kind observation described in the Current Checkpoint. The native
File Dialog drives these operations through the Session-local bounded worker
handoff; filesystem calls remain outside Widget/LCBS authority, while only bounded
generation/revision-checked results re-enter the dialog. Rapid queued navigation
and repeated validation each coalesce to one dialog-owned worker request. Stale
publication is rejected, and cancellation may retire the Window before delayed
filesystem work receives execution time.

Save preserves the same nonblocking LCBS rule: it freshly checks the exact parent
and candidate, confirms only an actually observed ordinary file, rechecks on the
confirmation activation, and treats disappearance/type change as a recoverable
filesystem outcome. It still makes no claim to eliminate TOCTOU races after the
returned pathname leaves the dialog. Native coverage now also drives a directory
whose process permissions deny enumeration to visible controlled failure, and 64
consecutive create/load/cancel/destroy cycles settle without a retained logical
listing/validation owner before each cancellation and finalize the shared Session
cleanly. Together with the deterministic resource-limit/stale-generation coverage,
this closes the FDLG-03 required coverage without adding another worker or failure
mechanism.

Required coverage includes:

- empty and ordinary directories;
- permission/access failure;
- entry disappearance or type change before activation;
- root/parent navigation boundaries;
- oversized/hostile directory resource limits;
- rapid repeated navigation with stale work still completing;
- dialog destruction during in-flight enumeration; and
- repeated create/open/cancel/destroy cycles without retained workers or handles.

Save mode adds candidate-path validation and explicit existing-file confirmation
without performing the application's actual write.

## FDLG-04. Public API Extraction And DCTR/LCBS/EBRA Audit — COMPLETE

The public contract is extracted from the proven FDLG-01 through FDLG-03
implementation rather than from the earlier provisional test surface.

`Guiyom.Widget.File_Dialog` now exposes the three proven modes, one lossless
`Native_Path` value that preserves exact POSIX bytes or Windows UTF-16 units, a
terminal Accepted/Cancelled result, one callback type, and one asynchronous native
`create` operation that returns the existing non-owning Window Handle. Initial
location is explicit; no process CWD, hidden current directory, synchronous nested
loop, filesystem provider hierarchy, or second dialog handle type is introduced.
The deterministic batch constructor remains private test support. The visible spec
depends only on the backend-neutral Window facade and `System`; internal navigation
state, filesystem cursor, Session worker handoff, and control composition remain
private dependencies.

The implementation-based authority audit closes as follows:

- **DCTR:** File Dialog adds no Display command transport or saturation-recovery
  mechanism. Widget invalidation/render publication continues through the existing
  Session/Display command path, so DCTR command-channel ownership and recovery are
  unchanged.
- **LCBS:** a worker lifetime retain preserves storage but grants no logical mutation
  authority. Native enumeration and `query_kind` execute without Widget/LCBS
  authority; the worker reacquires the existing cached Widget boundary only to
  snapshot or publish bounded generation/revision-checked state. Stale generation,
  stale validation revision, terminal teardown, and failed admission are rejected
  before mutation. The internal Blocking_Work_Item comment was corrected to state
  this already-implemented distinction explicitly.
- **EBRA:** the Session-local bounded worker is an internal blocking-work executor,
  not a third GUI authority boundary and not a required main/event-loop owner.
  Logical Widget work still obtains LCBS authority on the calling execution flow;
  Display-resource work still reaches the existing Display execution boundary
  through the ordinary Session/command paths. File Dialog therefore adds no new
  command channel, loop ownership rule, or backend execution authority.

Terminal completion commits `terminal` under LCBS, releases that authority, retires
the dialog Window, and only then invokes application code. Deterministic native
coverage now proves that a copied dialog Handle is stale at callback entry while a
parent Window call from the callback remains valid. Callback execution has no
promised main-loop or UI-thread affinity and remains subject to the ordinary
reentrancy contract of whichever Guiyom API it invokes.

The API is admitted to `SDK_Interface_Sources` as the 70th public Ada spec.
`Guiyom.File_Dialog_State` remains implementation-only and is present only in the
stand-alone-library support closure because it appears in the public package's
private representation. `rake verify-ada-sdk-interface` enforces that separation.
PPCA-B10 still owns eventual installed source/ALI/dependency layout; FDLG-04 does
not widen the SDK merely to make private build-tree dependencies public. No C API
is added without a concrete C consumer.

Validation on FreeBSD 15.1 passes debug and release warning-as-error
`rake test-build`, `rake verify-ada-sdk-interface`, `rake ada-shared-smoke`,
`rake verify-c-api-abi`, and static/shared `rake c-smoke`. Debug and release
no-display runners each execute 97 suites / 564 cases with 2,871/2,871 assertions
passing. The 22 suite errors remain the known Sonbal XCB/display authorization
boundary; all four File Dialog suites pass. This audit found no File Dialog change
required to the existing DCTR, LCBS, or EBRA patent source mappings.

## FDLG-05. Native Presentation And Acceptance

Because File_Dialog is deliberately Guiyom-rendered, final acceptance includes
real native presentation rather than only filesystem logic.

Validate at least the currently claimed desktop production paths for:

- useful minimum layout at ordinary and constrained Window sizes;
- scale/fractional-scale behavior;
- keyboard-only navigation and predictable initial focus;
- file/directory/save mode clarity;
- long names and deep paths without layout corruption;
- slow/erroring directory feedback without UI starvation; and
- repeated open/close with no native or Session lifetime leak.

Backend differences in filesystem/path behavior may require target-specific
filesystem primitives, but File_Dialog presentation and application semantics must
remain backend-neutral.

## Completion Criteria

The minimum File Dialog slice is complete only when:

- `Guiyom.Widget.File_Dialog` presents a fully Guiyom-rendered modal selection UI;
- Open File, Save File, and Select Directory modes have explicit tested terminal
  semantics;
- navigation never mutates the host process current working directory;
- application results preserve the chosen path without lossy display-string
  reconstruction;
- filesystem enumeration, metadata, pending work, retained entries, retries, and
  per-opportunity work have finite bounds;
- stale enumeration cannot repopulate a newer directory or outlive dialog teardown;
- slow or failed filesystem work does not execute while Widget/LCBS mutation
  authority is held;
- close/cancel/accept produces at most one terminal application outcome;
- repeated lifecycle, callback reentry, resource-limit, and rapid-navigation tests
  pass; and
- the final public API passes implementation-based DCTR/LCBS/EBRA audit plus native
  presentation review.

## Explicitly Deferred Until Concrete Demand

The minimum roadmap does not include:

- multiple-file selection;
- extension/MIME filters or a public filter-predicate framework;
- thumbnails, previews, rich metadata columns, or file-type icon discovery;
- bookmarks, recent files, favorites, places/sidebar, history, or search;
- creating, renaming, deleting, copying, moving, or otherwise managing files;
- hidden-file preference UI;
- network/cloud provider discovery or mount management;
- drag-and-drop;
- a native/portal picker fallback;
- persistent "last used directory" global state;
- a synchronous blocking `run`/`exec` API implemented with a nested event loop;
- a public filesystem provider/plugin hierarchy; or
- C API exposure without a concrete C consumer.
