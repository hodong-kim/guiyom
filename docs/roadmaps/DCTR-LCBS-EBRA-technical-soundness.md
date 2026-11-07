# Highest-Priority DCTR/LCBS/EBRA Technical Soundness Work

## Current Checkpoint

**2026-10-16 UTC TS-09v same-connection server loss with occupied
DCTR ready capacity — bounded native gate COMPLETE.** The maintainer's
explicit continuation opened the combination left untested by TS-09u.
The opt-in `xcb-server-loss-capacity-probe` extends the existing owned
Xvfb supervisor and native probe; no production code or API changed.

The original XCB executor pauses at its existing end-of-creation
barrier for one hidden witness Window. The ordinary Session producer
owns a real ready token and saturated staging. Exactly one injected
`try_publish` failure leaves a durable snapshot obligation, with no
retry across six ordinary host opportunities. The supervisor reaps
only its own Xvfb while that same executor remains held. EOF is pending
at this point; the test does not claim sticky failure has already
been classified.

After release, only the original consumer claims ready and publishes
the real capacity-return receipt. Before any Session recovery admission
or replacement, the fixture observes sticky external terminal code 5,
zero backend crashes, successful native loop/callback cleanup, balanced
original tokens, retained producer staging, and the unconsumed exact
capacity edge. The next host opportunity publishes one pending snapshot.
That is transport acceptance while the server is absent, not native
restoration. A later reconnect uses the existing single recovery owner
and a separate current-state snapshot. The visible parent/modal-child
pair regains native resources and its exact relationship; the unrelated
hidden witness retains its exact identity with lazy native realization.
Session and owned Runtime teardown complete with no live retry task.

The existing dead-server flush path prints `Failed to flush to X Server`
between release and terminal observation. This intentional-loss probe is
not diagnostic-free; sticky code 5 and crash count zero establish its
classification. No log suppression or production recovery change was
introduced.

**Evidence and fixture corrections:** command and aggregate logs are under
`build/tmp/ts09v-eof-capacity-20261016/` on their respective validation
hosts. Every isolated run also retains its complete `native.log` in
the supervisor's reported private directory.
- FreeBSD Debug/Release final probes: `freebsd-{debug,release}-final.log`,
  all ten phase receipts, PASS and normal process exit.
- Linux isolated Xvfb Debug/Release: `linux-{debug,release}-final.log`
  in `source-task-join-20261016`, all ten phase receipts, PASS and
  normal process exit.
- Linux canonical `rake test`, distinct authenticated GNOME lanes, Debug:
  native Wayland **121/121 suites, 1,301 cases, 103,042 assertions**;
  X11 through XWayland **121/121, 1,298, 103,010**. Both exit 0 with
  zero failures, errors or diagnostics. Receipts:
  `linux-native-wayland-debug.log`, `linux-xwayland-debug.log`,
  `linux-full.json`. These are shared regression lanes, not physical
  compositor-loss acceptance.
- macOS native GUI Debug canonical `rake test` in
  `guiyom-ts09n-20261016`: **104/104 suites, 1,164 cases, 101,983
  assertions**, zero failures, errors or diagnostics and exit 0.
  Receipts: `macos-native-debug.log` and `macos-full.json`.
  This verifies the shared test-child closure, not XCB EOF.
- FreeBSD canonical `rake test`, authenticated isolated Xvfb Debug/Release:
  **121/121 suites, 1,298 cases, 103,013 assertions** each, zero failures,
  errors or diagnostics, normal exits in 149.095 s and 138.114 s.
  Receipts: `full/{debug,release}-normal-1.log` and `full/campaign.json`.
- Existing default server-loss mode and 12-launcher build-runner checks
  pass: `freebsd-default-mode.log` and `build-runners.log`.
  Python/Ruby syntax and diff checks pass. The final 845 tracked
  non-document, non-third-party source/build/test files match byte-for-byte
  across canonical FreeBSD and both isolated validation trees
  (`final-code-manifest.json`). Only an isolated-probe assertion string's
  wrapping and Python/Rake formatting changed after the FreeBSD full runs;
  final probes use those exact bytes. Linux/macOS full Release and SDK/ABI
  were not rerun for this test-only unit.
- The first Debug attempt incorrectly required an unrelated hidden
  Window to regain a native XID. The second checked modality immediately
  after XID publication, before native Show completion. Both fixture
  failures are preserved in `freebsd-debug-first.log` and
  `freebsd-debug-corrected.log`, with full child logs in
  `ts09v-xcb-vjvqg5d9` and `ts09v-xcb-lkoy_onv`. The corrected oracle
  preserves lazy realization and waits for actual mapped/modal/transient
  facts within the existing deadline. Neither run establishes a
  production defect. Capacity-mode fatal paths fail-stop inside their
  owner scope after best-effort cleanup; they cannot unwind retained
  callback storage, including partial initialization.

**Exact resume and limits:** this closes only the approved overlap of
real owned-server loss and occupied ready capacity, with original
consumer attribution. Failed snapshot publication is still injected;
natural triple-token exhaustion, sticky EOF before consumer release,
physical GNOME compositor interruption, sustained OOM and indefinite
stress are not proved. FreeBSD desktop X11 remains authorization-blocked;
Xvfb, Linux native Wayland, Linux XWayland and Cocoa evidence remain
separate. Windows stays PAUSED. AD-12 design/implementation approval,
AD-11c operator acceptance, XFS-04 deferral and the historical
Anchor_Before result remain independent. No further autonomous TS
extension or unchanged repeat loop is selected.

The newest dated checkpoint governs current status. Earlier dated
research-only, next-step and unapproved labels below retain their
historical meaning; section 7 is reconciled to the completed bounded
work without claiming blanket backend acceptance.

**2026-10-16 TS-09u original XCB consumer capacity return after failed
snapshot publication — FreeBSD/Linux Debug/Release GREEN; macOS shared
Tester GREEN.** The last autonomous TS-09t same-XCB ready-token gate is
now exercised by the existing `Tests.Causality` scenario
`Real XCB consumer capacity return resumes one pending DCTR snapshot`.
It creates and logically retains one real XCB Window under isolated
Xvfb, removes its original physical realization using the existing
native resource tester and publishes an authentic
`Snapshot_Recovery` for that Window. The pre-existing XCB
realization-publication barrier pauses **the backend's original
Command Channel consumer** inside native command execution; no
second consumer is invented or borrowed.

During that exact backend pause, the host's normal Session producer
publishes one inert command into the **ready** token and retains a
second in **staging**. A narrowly scoped test-only read, explicitly
valid **only while the consumer is paused**, proves both counts
equal one and the three original DCTR tokens are accounted for.
A bounded staged-command overflow triggers the existing Session
snapshot-recovery path; the existing one-shot `try_publish` fault
injects exactly one failure while the real native ready buffer is
occupied. The test verifies durable pending state and **no**
retries across six host processing opportunities without a
consumer capacity return.

Releasing the existing native barrier allows **only that original
XCB executor** to call `Guiyom.Display_Commands.Channel.get`,
claim the held ready token, and publish its actual capacity-return
edge. The next Session opportunity publishes exactly one retained
current-state snapshot, and the original XCB Display restores a
non-null native Window resource. No test task directly calls the
live XCB Consumer endpoint; no production runtime, ABI, global,
queue, executor, or backend pause mechanism is changed. The new
read-only test witness does not run against an active/mutating
consumer. Failed `try_publish` is deliberately **fault-injected**;
actual ready ownership and its XCB-consumed capacity edge are
not simulated. This proves the requested same-instance handoff,
not a natural triple-token exhaustion failure.

**Exact matching-source results:**
- FreeBSD isolated Xvfb Debug/Release
  `build/tmp/ts09u-xcb-capacity-fbsd-{debug,release}-full.log`:
  **121/121 suites, 1,296 cases, 103,009 assertions** each,
  zero failures and diagnostics.
- Linux isolated Xvfb Debug/Release
  `build/tmp/ts09u-xcb-capacity-linux-{debug,release}-full.log`
  in the isolated `source-ts09p-20261016` validation tree:
  **121/121 suites, 1,296 cases, 103,007 assertions** each,
  zero failures and diagnostics.
- macOS isolated source Debug/Release
  `build/tmp/ts09u-xcb-capacity-macos-{debug,release}-full.log`
  in `guiyom-ts09n-20261016`:
  **104/104 suites, 1,163 cases, 101,982 assertions** each.
  macOS verifies the shared Session.Tester source closure,
  **not** a native XCB consumer.
- FreeBSD Ada SDK/C ABI checks:
  `build/tmp/ts09u-xcb-capacity-fbsd-abi.log`, exit zero.

**Boundary and remaining work:** This is one live XCB instance with
real DCTR ready/staged ownership and native capacity return.
Prior TS-09t isolated native server-loss/finalization and Reference
DCTR recovery gates remain valid, but these are separate runs:
**simultaneous** XCB EOF while its consumer is blocked on ready
capacity was not exercised at TS-09u. The separately approved TS-09v
checkpoint above now covers that bounded combination without a new
generic pause or fault framework.
Physical GNOME/Wayland compositor loss, sustained OOM, AD-11c
native UI/operator acceptance, and Windows hardware remain
independent OPEN/PAUSED gates. Any future combined-EOF test must
use a disposable display, preserve SPSC ownership and bound every
backend release; the user's live desktop must not be disrupted.
The next autonomous work package, if selected independently,
remains owned by its existing feature roadmap, not by an
invented TS-09 extension.

**2026-10-16 TS-09t DCTR consumer-capacity return and active recovery
publication/finalization serialization — deterministic FreeBSD/Linux/macOS
Debug/Release acceptance; physical same-XCB capacity pressure still OPEN.**

Resume baseline: `f2e328de` (previous two-loss and retry-owner gate).
The shared Session/DCTR transport itself is unchanged. The new
`Tests.Session_Event_Source` scenario constructs one live Window in a
Reference Runtime, retains *actual* ready and staged Command Channel
tokens, and forces exactly the first reconnect snapshot publication
to fail. The current Session observes the Reference backend's real
sticky terminal failure, retires old native-source authority, starts
the existing recovery owner and constructs its replacement Display.
Reference backend's one instance-owned *test-only* pre-start pause
flag ensures the replacement consumer cannot steal the ready token
before the test-controlled SPSC handoff. Ordinary Session turns do
not reconstruct the pending snapshot. A real consumer `get` returns
the occupied ready token, emits the existing exact capacity edge,
and the next Session opportunity republishes exactly one snapshot
containing the original Window's LCBS identity. The native-source
gate is reopened only on this successful publication, and all DCTR
credits balance. The existing simpler DCTR-only saturation tests
remain intact.

The isolated Xvfb `xcb-server-loss-publish-finalize-probe` uses the
previous real two-generation EOF and one-shot Display constructor
`Storage_Error` fixture. After retiring the two logical Windows, it
starts a third native server and pauses the *existing* periodic
recovery owner's real snapshot transition under
`display_recovery_mutex`. A second Ada task requests Session/owned
Runtime finalization; its stop gate must publish without completing
teardown while the original recovery owns the transition.
After the test releases that transition, one restoration publish
must complete before finalization settles. The Session must be
Closed with no live recovery task, no extra input reset or replay,
and no borrowed native callback owners. No extra recovery task,
queue, global state, Display ABI or production XCB hook was added.

**Verification receipts (matching source):** FreeBSD Debug and
Release full Xvfb: `build/tmp/ts09t2-freebsd-debug-full2.log` and
`build/tmp/ts09t2-freebsd-release-full.log`; each **121/121 suites,
1,295 cases, 103,000/103,000 assertions, zero failures**.
Linux isolated validation source
`source-ts09p-20261016` Debug/Release:
`build/tmp/ts09t2-linux-{debug,release}-unit-full.log`
(**121/121 suites, 1,295 cases, 102,998/102,998 assertions each**).
macOS ARM64 isolated validation source `guiyom-ts09n-20261016`
Debug/Release `build/tmp/ts09t2-macos-{debug,release}-full.log`
(**104/104 suites, 1,163 cases, 101,982/101,982 assertions each**).
FreeBSD native `build/tmp/ts09t2-freebsd-{debug,release}-publish-finalize-{1,2,3}.log`
and Linux matching native `build/tmp/ts09t2-linux-{debug,release}-publish-finalize-{1,2,3}.log`
prove three independent native publication/finalization successes
per platform/profile. FreeBSD SDK/C ABI verification:
`build/tmp/ts09t2-freebsd-interface-abi.log`.

**Earlier evidence boundary (superseded by TS-09u above):** That
checkpoint proved DCTR exact capacity return on the Reference
backend and native publication/finalization during isolated XCB
EOF in separate tests. The then-open same-XCB ready-token
handoff is now covered above with the existing native executor
barrier and original Consumer. It remains distinct from
simultaneous server EOF under held command capacity; physical
desktop, OOM and Windows gates remain operator-controlled.
AD-11c remains owned by docs/roadmaps/about-dialog.md.

**2026-10-16 TS-09t repeated real XCB source loss, transient Display
constructor failure and recovery-owner teardown — FreeBSD/Linux
native Debug/Release GREEN; FreeBSD/Linux/macOS shared Session
Debug/Release GREEN; real DCTR capacity/finalization race still OPEN.**

Authority: FreeBSD `main` at `61c30bfc559fe4fccec5cffc42b760351ae6a5e1`
(TS-09s), with no product-code change in this TS-09t work unit.
The opt-in `xcb-server-loss-multi-generation-probe` runs the
existing authenticated private Xvfb supervisor for three successive
XCB server generations. It leaves one native left-button packet in
the old Session FIFO before each of two real terminal EOFs, verifies
single Session-wide `Input_Reset` per source loss, and requires a
new right-button observation only after each Display replacement.
A one-shot `fail_display_creation_after_channels_once` injects
a real constructor `Storage_Error` on the second reconnect, which
must reuse the existing recovery owner and preserve the modal
Windows' exact LCBS identities. The independent
`xcb-server-loss-multi-finalize-probe` finalizes the same Session
with no replacement server after the second EOF and the injected
constructor failure while its recovery task remains live; Window,
backend, and timer ownership must be retired before the Session
publishes Closed. The supervisor never terminates the host desktop.

**Native GREEN:** FreeBSD Debug and Release individually pass
`multi-generation`, `multi-finalize` and the prior `generation`,
`backpressure`, and default native recovery modes (five per profile):
`build/tmp/ts09t-final-freebsd-{debug,release}-{multi-generation,multi-finalize,generation,backpressure,standard}.log`.
Source-synchronized Linux Debug and Release pass six consecutive
`multi-generation` and six `multi-finalize` runs **each**, plus
one prior TS-09q/r/s run per profile:
`build/tmp/ts09t-linux-{debug,release}-{multi-generation,multi-finalize,generation,backpressure,standard}.log`
in the isolated `source-ts09p-20261016` Linux validation tree.

**Backend-neutral non-terminal path:** one retained
`Tests.Session` scenario publishes native-origin FIFO observations
to a Reference Runtime and confirms a live Window listener first
receives baseline native input. An explicit `System_Error` admits
the original periodic recovery owner, and one old-source native
observation is queued before the real recovery timeout. The test
checks its retirement, one `Input_Reset`, the replacement resource's
exact logical Window owner, successful DCTR snapshot publication,
reopened native-source authority, and acceptance of one new native
observation. Reference native realization is *explicitly* set by
the fixture, not inferred from a platform's window-system events.
A narrow Session.Tester observation exposes only the atomic source
gate. The test waits for the second native press (not the baseline
count), so a rapid call cannot misreport a missing new delivery.
Final-source (including this last test-loop correction)
matching source receipts, all status **0**:

- FreeBSD Xvfb Debug and Release: **121/121 suites, 1,294 cases,
  102,994/102,994 assertions** each;
  `build/tmp/ts09t-verified-freebsd-{debug,release}-full.log`.
- Linux Xvfb Debug and Release: **121/121 suites, 1,294 cases,
  102,992/102,992 assertions** each;
  `build/tmp/ts09t-verified-linux-{debug,release}-full.log`
  in the isolated Linux validation tree.
- macOS ARM64 shared Session Debug and Release: **104/104 suites,
  1,162 cases, 101,976/101,976 assertions** each;
  `build/tmp/ts09t-verified-macos-{debug,release}-full.log`
  in the isolated Mac validation tree.
- FreeBSD Debug `rake verify-ada-sdk-interface verify-c-api-abi`
  passes (`build/tmp/ts09t-final-freebsd-boundaries.log`).
  The runtime/Event/C ABI has not changed; this unit adds only
  tests, native Xvfb supervisor modes, Rake targets and docs.

**Scope limitation / next exact gate:** A deliberately injected
`fail_next_snapshot_recovery_publish` in the real XCB flow without
a held ready consumer token left `is_snapshot_pending=True`
(`build/tmp/ts09t-freebsd-debug-multi-diag.log`). That test did
not create a legitimate DCTR consumer-capacity-return event,
so this is **invalid fault precondition, not product RED**.
The injection was removed from the successful multi-generation
mode. Existing `Tests.Session_Event_Source` independently tests
the real capacity-return retry. Next: combine real native
multi-generation loss with a genuinely occupied DCTR ready
buffer and a consumer release edge, then exercise a *concurrent*
Session finalization during paused recovery snapshot publication.
Require no premature native input gate reopening, exactly-once
reset, no old-native replay after snapshot retries, and bounded
teardown with no borrowed callbacks escaping their owner. Reuse
the existing `Guiyom.Session.Tester.pause_recovery_before_snapshot_publish`,
`wait_for_recovery_snapshot_publish_pause`,
`resume_recovery_snapshot_publish` and
`wait_for_display_finalization_request` gates to prove that the
host's finalization waits for the already-owned publication transition.
For publication pressure, model a real ready token and return it with
the existing Tester's control-consumer take path; an injected false
`try_publish` without consumer progress is not a retry oracle.
Keep this as the remaining TS-09t gate; physical GNOME/Wayland,
actual OOM, and Windows hardware remain separate operator gates.

**2026-10-16 TS-09s old-generation native input retirement on Display loss — real XCB RED, bounded FIFO/LCBS correction, FreeBSD/Linux Debug/Release GREEN, macOS shared Session GREEN; TS-09t OPEN.**

Source baseline: `a55ee42fabc65dda83c1eb01ecec885879b07d21` (TS-09r).
The existing private-cookie, isolated Xvfb supervisor has an explicit
`--generation` phase via `rake xcb-server-loss-generation-probe`.
An authenticated second XCB client sends one real native button press
to an existing modal Window and waits until the XCB backend confirms
it has read the packet. No Session event opportunity is granted, so
the press remains in the ordinary FIFO. The supervisor then kills
**only its own** Xvfb, allows the Session to classify terminal XCB EOF,
reconnects to a newly started server at the same display name, and
sends one new-generation button to the *same logical Window*.
A caller-owned event listener observes exact native press counts
and Session `Input_Reset`; it retains no global callback state.
The completed acceptance distinguishes the old server's **left**
button press from the replacement server's **right** button press:
no old press may leak during replacement realization, and only
the new right press may reach the listener.

**Actual RED:** with the TS-09r source, this fixture printed
`TS09S_READY=1`, `TS09S_PRIMED=1`, `TS09S_TERMINAL=1` and then raised
`TS09s: old XCB generation delivered a native button after EOF`.
Receipt: `build/tmp/ts09s-freebsd-debug-real-xcb-red.log`.
Direct backend producers put native `Guiyom.Events.Event` records
into the Session event queue with `sequence_id=0`, bypassing the
Session API's monotonic sequence stamping. Therefore the existing
`last_state_seq` guard cannot distinguish old native source
observations; the same LCBS Window identity can legitimately
survive Display generation replacement. A native sender's old
physical handle must not acquire input authority in the new Display.

**Minimal repair and fail model:** `Guiyom.Events.Queue` adds a
single internal `invalidate_native_observations` operation, protected
by the existing queue mutex. It rotates exactly the currently queued,
fixed-capacity FIFO entries in place and converts only `Native_Input`
observations into inert `None` records. It does **not** remove slots,
consume readiness, change synthetic events, reorder other work,
advance admitted/dequeued/completed delivery IDs, add another queue
or allocate anything. At the first sticky terminal Display
observation, the Session performs this bounded retirement **before**
the next normal FIFO dispatch; a simple atomic per-Session
`native_source_invalidated` gate rejects any late old-source event.
After the old backend execution and callbacks have fully stopped,
`release_display_for_reconnect` performs a second exact retirement
before allocating replacement native resources. This second
retirement covers old callbacks admitted between terminal
notification and quiescence. Initial Session startup with **no
prior Display** is not a native input-source loss and is excluded.

Actual native source loss publishes exactly one atomic Session-owned
pending `Input_Reset`. The host dispatches the reset outside the
recovery mutex before further FIFO input, cancelling held logical
pointer/key state. A recovery first initiated via non-terminal
`System_Error` also settles cancellation after its reconnect
transition and before the next FIFO event. Mere queue pressure
never synthesizes reset. On successful healthy replacement
snapshot publication, the atomic source gate reopens to permit
**new-generation** native input. Logical Window identities persist;
old physical events have no authority over them. No new
task, global registry, source/handle map, timer, event-record
layout, C ABI, transport capacity or per-event lock is added.
Normal dispatch incurs only an atomic native-source validity read;
the exceptional retirement scan is O(Session FIFO count), bounded
here by `MAX_EVENTS_PER_CYCLE * 4 = 256`.

**GREEN and invariants:** FreeBSD Debug TS-09s real Xvfb loss,
native old-input cancellation, exactly-once reset, and fresh
button delivery passed `build/tmp/ts09s-freebsd-debug-real-xcb-green2.log`.
A repeated Debug acceptance loop passed **30/30**:
`build/tmp/ts09s-freebsd-debug-native-repeat.log`.
The original TS-09q and TS-09r native modes still pass under
the same binary. The Queue's standalone
`Tests.Events_Queue` scenario checks interleaved old native
button press/release, synthetic pointer observation and reserved
`Window_Realized`. After two retirement passes, only native
entries are inert; synthetic FIFO position/order, exact
delivery identities/credits and later new native admission
remain valid. That scenario adds one case and thirty assertions.

**Final-source validation and receipts — all listed gates exit 0:**

- **FreeBSD authority, Debug and Release:** each passes full `rake test`
  **121/121 suites, 1,293 cases, 102,987/102,987 assertions**,
  zero failures/errors/diagnostics:
  `build/tmp/ts09s-final-freebsd-debug-full.log` and
  `build/tmp/ts09s-final-freebsd-release-full.log`. All
  three native TS-09q, TS-09r and TS-09s private Xvfb modes pass
  separately in both profiles:
  `build/tmp/ts09s-final-freebsd-debug-native.log` and
  `build/tmp/ts09s-final-freebsd-release-native.log`.
  The earlier real native TS-09s Debug repeated **30/30** independent
  terminate/restart cycles:
  `build/tmp/ts09s-freebsd-debug-native-repeat.log`.
  After strengthening the acceptance to require the exact
  **replacement right button, not the stale left button**,
  both Debug and Release pass again:
  `build/tmp/ts09s-final-witness-freebsd-debug-native.log`
  and `build/tmp/ts09s-final-witness-freebsd-release-native.log`.
  Debug C ABI, static/shared C consumers, Ada shared SDK
  consumer, XCB/Clair native-cleanup acceptance and Ada SDK
  interface verify pass under a disposable Xvfb:
  `build/tmp/ts09s-final-freebsd-sdk.log`.
- **Linux isolated Xvfb, Debug and Release:** final-source full
  suites each pass **121/121 suites, 1,293 cases,
  102,985/102,985 assertions**, no failures/errors/diagnostics:
  `build/tmp/ts09s-final-linux-debug-full.log`
  and `build/tmp/ts09s-final-linux-release-full.log`.
  All three native modes TS-09q/r/s independently pass in both
  profiles (`build/tmp/ts09s-final-linux-{debug,release}-
  {generation,default,backpressure}-native.log`, under the
  isolated `source-ts09p-20261016` Linux tree). The earlier
  native generation mode passed **20/20** in each Linux profile
  before the final atomic-flag annotation. After exact final
  test-witness synchronization and native probe rebuild, the
  stronger left-vs-right lineage acceptance passes **12/12**
  independent restarts in Debug **and** Release:
  `build/tmp/ts09s-distinct-linux-debug-native-repeat.log`
  and `build/tmp/ts09s-distinct-linux-release-native-repeat.log`.
  Builds reuse compatible previously prepared Linux target/profile
  Skia/Clair/Cim artifacts; no dependency source or user's
  original remote Git checkout is changed.
- **macOS Apple ARM64, shared Session, Debug and Release:** each
  passes **104/104 suites, 1,161 cases, 101,969/101,969
  assertions**, no failures/errors/diagnostics:
  `build/tmp/ts09s-final-macos-debug-full.log`
  and `build/tmp/ts09s-final-macos-release-full.log` in the
  source-synchronized `guiyom-ts09n-20261016` tree.
  This validates shared Queue/Session recovery semantics,
  **not** the Linux/FreeBSD-only XCB server-loss adapter.
- Syntax/style: `ruby -c Rakefile`, Python isolated-supervisor
  AST parsing and `git diff --check` pass. Both remote validation
  trees are isolated source copies; authoritative edits and final
  commit remain in the FreeBSD repository.

**Scope and exact completion:** Source-retirement and one-time
logical cancellation are proven against a real, independently
terminated XCB server, queued old-source input, replacement
Window native realization, bounded Queue delivery credits,
and the same stable LCBS Window identity. This is not a claim
of actual GNOME, compositor-wide XWayland/Wayland shutdown,
Windows physical input, forced native OOM or indefinite
resource-pressure survival.

**Exact next TS-09t gate:** stress successive native source losses,
non-terminal recovery initiation, snapshot publication failure,
task-owner retry and concurrent Session finalization. Require
per-loss exactly-once reset, no old-source input ingress across
failed/retried replacement generations, no premature reopening
before a healthy snapshot, and bounded producer/Queue teardown.
Do not add global generation registries or broaden the Event ABI
without contrary deterministic evidence. Actual desktop
GNOME/XWayland/Wayland compositor interruption, forced OOM,
physical input and Windows hardware are still operator
OPEN/PAUSED; isolated Xvfb evidence is not their replacement.

**2026-10-16 TS-09r XCB transport EOF with suspended input watch and saturated recovery FIFO — FreeBSD/Linux native Debug/Release GREEN; macOS shared Session GREEN; TS-09s OPEN.**

Source authority at start: FreeBSD commit
`58e8dda1e7f8883183ffc3cda8391bd64455fd06` (TS-09q).
The existing standalone `test_xcb_server_loss.adb` and private-cookie Xvfb
supervisor now support an explicit `--isolated-xvfb-backpressure` mode via
`rake xcb-server-loss-backpressure-probe`. Its independent XCB peer uses
`xcb_send_event_checked` to send real button input to the child XID while
the Session event FIFO is filled with the existing test-only saturation
boundary. Atomic raw-event/callback diagnostics prove the Display
suspends its XCB socket watch when discrete delivery is blocked. A
second real input packet must not be read or provoke a repeated socket
callback while that watch is suspended. The supervisor kills only its
own Xvfb; it never kills the user's compositor.

**First failed oracle was *not* a runtime defect:** when the native
watch is deliberately suspended, releasing a *single* Session FIFO
slot cannot necessarily clear all already-staged input. The first
`build/tmp/ts09r-freebsd-debug-native-red.log` failure was corrected by
allowing bounded, serialized legitimate Session opportunities. The
two-button workload needed **three** such opportunities to rearm the
native watch, detect XCB EOF and publish sticky terminal-failure
generation/code 5; this observed count is not a universal scheduler
bound. The test uses the existing one-shot recovery-owner allocation
failure control only while the old Display is borrowed for terminal
observation; no new product recovery hook was created.

**A second, real defect was observed:** Linux Debug sporadically
reached terminal publication with a *live recovery task* but
**no recovery attempts for six seconds**. A first old-source loop
failed on its fifth iteration without detailed state
(`build/tmp/ts09r-linux-debug-native-repeat.log`). A later run
with added diagnostics showed `absent=FALSE task_live=TRUE
transition=TRUE starts=1 attempts=0`, despite a valid terminal
and successful XCB owner cleanup
(`build/tmp/ts09r-linux-debug-backpressure-final-runner.log`).
This proved task *admission* was not the missing owner; the
periodic recovery obligation had not reached Session dispatch.
Earlier FreeBSD/Linux bounded successes did not rule out the race.

**Deterministic RED:** after admitting the same real recovery task,
the strengthened fixture deliberately fills the Session's *ordinary*
event FIFO again. It waits for the existing Ada task's **actual**
one-second timeout counter rather than guessing elapsed time, then
gives the host a legitimate processing opportunity. The original
task attempted to enqueue `Guiyom.Events.Recovery_Tick` into that
full FIFO, silently lost the periodic delivery opportunity, and
left recovery-attempt count zero. Receipt:
`build/tmp/ts09r-recovery-fifo-red.log`, with
`Recovery tick must progress despite saturated ordinary event FIFO`.
This is a distinct proven failure from the earlier one-dequeue
test-oracle error.

**Minimal structural correction:** keep the **same Session-owned**
periodic recovery task and the existing recovery mutex and
`process_recovery_tick` authority. On a timer expiry the task
publishes one fixed, coalesced `recovery_tick_due` bit under
`display_recovery_mutex` and uses the existing Session queue's
**signal-only** wakeup, not ordinary FIFO enqueue (nor the
Window_Realized-only reserved capacity). The host consumes that bit
within the same mutex acquisition as its existing
`recovery_dispatch_epoch` update and executes the existing recovery
transition outside the lock before processing one ordinary FIFO item.
No extra mutex acquisition is imposed on the hot Session event path.
Atomic early skip avoids taking a timer mutex when the Session is
not recovering. An unsuccessful wakeup leaves the due bit
owned/retryable. Multiple timeouts coalesce rather than accumulate
unbounded events; no additional queue, retry task, global registry,
timer, public API or C ABI change exists. The test-only
`Guiyom.Session.Tester` exposes the actual timeout count; its
recovery-task termination fixture now performs its stop rendezvous
**outside** the recovery mutex to avoid a new lock inversion
with the periodic timer publisher.

**Deterministic GREEN:** the same real Xvfb input-pressure, server-loss,
FIFO-resaturation and timer-fired scenario now performs the first
recovery attempt on the **next** host opportunity despite a full FIFO:
`build/tmp/ts09r-recovery-fifo-green-1.log` and
`build/tmp/ts09r-merged-lock-freebsd-debug-probe.log`.
The producer task then retains its exact single retry authority when
the first reconnect fails with the server absent; after the
supervisor restarts Xvfb it recreates the same logical parent/child
Window identities and exact mapped native modal/transient state.
The original TS-09q mode remains separately checked; in dead-Display
intervals the test retains 128 positive Skia measurements,
eight Hide/Show modal cycles and complete final teardown.
The backend callback count remains unchanged while its socket
watch is suspended, including after server EOF and before
capacity is legitimately returned.

**Validation and receipts (all source-current gates exit 0):** The
historical *pre-fix* bounded pressure runs — FreeBSD Debug 20/20,
Release 12/12, Linux Release 12/12, Linux Debug 20/20 plus 80/80 —
did not prove FIFO-independent recovery; the later Linux Debug
`task_live=TRUE attempts=0` failure and deterministic FreeBSD RED
are preserved as described above.

With the due-bit correction, an earlier Linux Release 40/40 and
Debug 140/140 native isolated Xvfb kill/restart soak passed:
`build/tmp/ts09r-fifo-green-linux-release-native-repeat.log` and
`build/tmp/ts09r-fifo-green-linux-debug-native-repeat.log`.
After the final atomic early-skip/merged-lock cleanup, the checksum-
synced Linux source tree independently rebuilt the TS-09r native
binary in **Debug and Release**, each passing **25/25** new
server-loss/backpressure/recovery cycles:
`build/tmp/ts09r-final-source-linux-debug-native-repeat.log`
and `build/tmp/ts09r-final-source-linux-release-native-repeat.log`.
Each profile additionally passed the original TS-09q native
server-loss mode on the same binary:
`build/tmp/ts09r-final-source-linux-debug-ts09q-mode.log`
and `build/tmp/ts09r-final-source-linux-release-ts09q-mode.log`.
The Linux full isolated Xvfb Debug and Release suites each pass
**121/121 suites, 1,292 cases, 102,955/102,955 assertions**,
zero failed cases/errors/diagnostics:
`build/tmp/ts09r-final-source-linux-debug-full.log` and
`build/tmp/ts09r-final-source-linux-release-full.log`.
Linux compilation used the previously prepared, target/profile-
matching Skia/Clair/Cim artifacts without rebuilding dependency
sources; complete native acceptance ran on the synchronized
`source-ts09p-20261016` isolated Linux tree. The user's active
desktop/XWayland compositor was not terminated.

On authoritative FreeBSD, both Debug and Release separately pass
the explicit TS-09r backpressure and original TS-09q Xvfb modes:
`build/tmp/ts09r-final-fbsd-debug-native.log` and
`build/tmp/ts09r-final-fbsd-release-native.log`. Each full
FreeBSD Xvfb suite passes **121/121 suites, 1,292 cases,
102,957/102,957 assertions**, zero failures/errors/diagnostics:
`build/tmp/ts09r-final-fbsd-debug-full.log` and
`build/tmp/ts09r-final-fbsd-release-full.log`. The FreeBSD
native XCB/Clair cleanup probe, C ABI/static/shared consumers and
Ada shared-SDK consumer complete without error:
`build/tmp/ts09r-final-fbsd-debug-sdk.log`.
`rake verify-ada-sdk-interface` also exits 0
(`build/tmp/ts09r-final-fbsd-ada-interface-verify.log`).
Ruby Rakefile syntax, isolated runner Python AST parsing, and
`git diff --check` pass.

The common Session recovery change is additionally validated on
the source-synchronized isolated macOS build tree: **Debug and
Release both pass 104/104 suites, 1,160 cases,
101,939/101,939 assertions**, zero failures/errors/diagnostics
(`build/tmp/ts09r-macos-debug-final.log` and
`build/tmp/ts09r-macos-release-final.log` under
`guiyom-ts09n-20261016`). These macOS results validate the shared
Session/Timer path, **not** the Unix-only XCB provider.

**Resolved working unit:** the proven FIFO-starvation defect is
corrected without any extra runtime task, recovery queue,
global authority, public API or new hot-path mutex acquisition.
Retain the deterministic native RED/GREEN probe as a standalone
Xvfb acceptance target. Next exact autonomous gate is TS-09s,
focused on native input packets queued under the old Display
generation and their cancellation/retargeting behavior around
replacement Display realization; do not infer that guarantee
from successful logical Window state recovery.

**Limits / next TS-09s:** FIFO-independent terminal recovery now
has higher scheduling priority than previously queued native input
events. Before claiming full cross-backend input continuity, test
whether events admitted before Display loss can be replayed against a
replacement generated Window handle, and require exact
generation/target input cancellation without weakening LCBS
logical identity. Also preserve physical GNOME/Wayland compositor
failure, real native OOM, extreme-duration load, Windows hardware
and AD-11c acceptance as independent OPEN/PAUSED gates. Never
replace these with simulated Xvfb-only claims.

**2026-10-16 TS-09q real XCB server-loss/Session native recovery — FreeBSD and Linux Debug/Release GREEN; suspended-input/other-compositor gates OPEN.**

Canonical FreeBSD starting commit: `dcbc0258812827f052af1e03ffd4e10636d09b81`.
A new standalone Ada acceptance program, `test_xcb_server_loss.adb`,
runs an explicit XCB-backed Session with a real native parent and
transient modal child. A small Python supervisor starts an
independent high-numbered Xvfb with a private, random 0600
MIT-MAGIC-COOKIE Xauthority file, waits for both realized native
resources, terminates **only its own X server**, waits for the
child's exact native terminal observation, then restarts a fresh
Xvfb at the same display name. Every phase handshake and local
eventual check is bounded by monotonic deadlines. The runner
never signals the user's active GNOME/Wayland/X11 compositor or
touches an existing X server PID/socket/lock.

**Actual RED:** with the unchanged TS-09p production XCB backend,
the fixture reported `READY` and then failed after real Xvfb
termination: `Native XCB EOF did not publish a sticky terminal
generation`. The XCB reader treated an `xcb_poll_for_event`
null result as an empty event queue, without distinguishing a
dead socket. Receipt:
`build/tmp/ts09q-freebsd-debug-native-red2.log`. A separate
initial xauth host-name-resolution error belonged only to the
test supervisor and is not product-defect evidence.

**Production repair:** after the native XCB read-ready callback's
existing bounded poll, the backend checks
`xcb_connection_has_error`. A disconnected transport publishes
one sticky owner-local terminal failure (classification code 5)
and returns `CALLBACK_FAILED` to the existing Clair event-loop
boundary. That loop stops and releases its native/command watches
through its existing task-owned cleanup path. The Session
processes the durable Display failure, retires the old native
Display and uses its existing **single periodic recovery task**
for retry. No new retry owner, queue, clock poller, public API,
global Display registry, or native resource lifetime policy
was added. The callback's native FD wakeup is the observation
opportunity; this is not periodic polling.

**Exact native GREEN witness:** the original Display reports a
nonzero sticky terminal generation with code 5, **zero**
backend-task crash count and successful native event-loop watch
finalization. After the initial server is unavailable, Session
retains exactly one live recovery owner despite a failed native
restart. The same two Window identities remain Live; 128
real Skia text measurements and eight configured-modal
Hide/Show reuse cycles succeed while that Display is absent.
A later server restart causes a second recovery attempt through
the same owner; both original logical identities acquire
resources in the replacement Display. The child becomes mapped
with `_NET_WM_STATE_MODAL` and exact native
`WM_TRANSIENT_FOR` to its parent, without inheriting a
terminal failure into the replacement. The fixture destroys
both Window objects and fully closes its Session. The
supervisor terminates only its owned Xvfb processes and retains
small per-run receipts in `build/tmp/ts09q-xcb-*`. The standalone
test is intentionally **not** part of generic `rake test`,
because it must control a disposable server's lifetime.
Use `rake xcb-server-loss-probe` to build and execute it, or
`rake xcb-server-loss-probe-build` for a build-only gate.

**Bounded verification and receipts:** FreeBSD native Debug
Xvfb-loss fixture passed **20/20 successive** independent
server terminate/restart cycles:
`build/tmp/ts09q-freebsd-debug-native-repeat.log`. FreeBSD
Release fixture passed independently:
`build/tmp/ts09q-freebsd-release-native.log` and
`build/tmp/ts09q-freebsd-release-native-final-polished.log`.
Final FreeBSD Xvfb full Debug/Release `rake test` each passes
**121/121 suites, 1,292 cases, 102,957/102,957
assertions**, zero failures/errors/diagnostics:
`build/tmp/ts09q-freebsd-debug-full.log` and
`build/tmp/ts09q-freebsd-release-full.log`.
Debug C ABI, C static/shared and Ada shared-consumer gates exit 0:
`build/tmp/ts09q-freebsd-debug-sdk.log`.

An isolated Linux Xvfb Release and Debug native fixture each
passed **12/12** independent server loss/restart cycles,
with final-run verification after test-supervisor cleanup
refinement: `build/tmp/ts09q-linux-release-native-repeat.log`,
`build/tmp/ts09q-linux-debug-native-repeat.log` and
`build/tmp/ts09q-linux-debug-native-final-polished.log`
on the `source-ts09p-20261016` isolated Linux build tree.
The Linux full Debug and Release suites independently pass
**121/121 suites, 1,292 cases, 102,955/102,955
assertions**, zero failures/errors/diagnostics:
`build/tmp/ts09q-linux-release-full.log` and
`build/tmp/ts09q-linux-debug-full.log`.
The Linux source/test files were synced from the authoritative
FreeBSD tree. To avoid an unrelated 944-object Skia recompilation
in a newly cloned validation location, Linux rebuilt only the
modified XCB/Test_Main units with the previously prepared
Skia/Clair/Cim output artifacts and explicit historical GPR
arguments; full suites then ran under independently owned
`xvfb-run` X servers. No dependency sources or original
remote Git checkout were changed.

**Scope and precise next TS-09r:** this is a real XCB server
transport EOF in a disposable native Xvfb and a bounded
logical/Skia text-layout workload. It does **not** prove OOM or native
raster-budget exhaustion, arbitrary-duration stress, a real
GNOME/XWayland compositor shutdown, or native Wayland/Windows
loss. Specifically not tested: XCB's native FD watch is
intentionally **suspended under full input-staging
backpressure**, then the server disappears before Session
capacity returns. TS-09r should reproduce that distinct
suppressed-watch loss in a disposable server, require durable
loss classification on a legitimate resumption opportunity,
verify no busy-spin or callback leaks, and only then decide
whether the existing event/command wakeup path needs a
structural correction. Keep actual desktop/compositor
interruption and AD-11c/Windows physical UI gates
operator-OPEN/PAUSED. No additional generic framework or
spontaneous watchdog is authorized by this result.

**2026-10-16 TS-09p GNOME XWayland native modal state and WM request ordering — source-current FreeBSD/Linux native GREEN; macOS shared Session regression GREEN.**

Canonical FreeBSD starting HEAD: `75a835086c18b197b7f188fe211a94e72a7bc2dc`.
Native Linux baseline `Tests.Display_Xcb` combined
`_NET_WM_STATE_MODAL` with `WM_TRANSIENT_FOR` in one immediate
post-Show assertion, assuming a checked XCB native request implied a
completed window-manager state transition. TS-09p split the native
observer into property-read validity, requested/actual modal atom,
exact transient XID, expected parent XID, and server map state.
The transient relationship was correct in the reproduced final
Hide/Show failure; the modal atom was not.

**Observed RED-to-GREEN and causal boundary.** An authenticated GNOME
Wayland/XWayland Release focused probe reproduced the original
combined assertion in 27 launches. With separate observations, the
20th launch retained `_NET_WM_STATE_MODAL` after requesting nonmodal
presentation (child unmapped at observation); another failure on
the second launch preserved a missing modal atom on an actually
mapped Window even 50 ms after an equal-state Show. Merely reasserting
the atom when `map_state` said mapped failed again on the fifth
launch with a stale modal atom still present after 50 ms and mapping.
A revised MapWindow-then-EWMH request sequence yielded an immediate
FALSE observation before mapping on the seventh launch, but the
native atom converged after mapping. These REDs are distinct
reproducible symptoms: a native XCB property query is neither the
latest WM policy authority nor an acknowledgement of an earlier
asynchronous EWMH request.

The XCB backend now reads and validates at most 128 premap atom
entries, preserving unrelated state atoms. It does not directly
overwrite WM-owned state when the server reports mapped. Every
explicit Show orders the checked MapWindow request **before** a
checked idempotent `_NET_WM_STATE_MODAL` add/remove ClientMessage
to the WM, regardless of a transiently matching property. This is
the latest native Show intent ordered on the existing serialized
XCB Display execution boundary; no new owner, task, queue, lock,
global registry, protocol field or public API was introduced.
Show acknowledgement remains native request acceptance, **not**
a claim that a WM asynchronously settled the property instantly.

The maintained native XCB test now uses a second, short-lived XCB
connection observing only the exact child Window's MapNotify and
PropertyNotify, without stealing events from the production backend
connection. It checks current native mapped state, modal membership
and exact/absent `WM_TRANSIENT_FOR` against the expected generation.
The oracle has at most 100 bounded observation rounds, with 128
native-event reads per round and a 20 ms POSIX poll between rounds;
only native event evidence plus correct properties establishes success. Timeout, malformed/missing replies, absent mapping
and wrong target fail closed. Repeated already-mapped Show checks
the state without fabricating a fresh mapping event. No delay-based
success oracle or persistent native observer was introduced.
A focused native one-scenario command was used **only** during
diagnosis and removed before final compilation so common
`test_main.adb` remains portable across all platforms.

**Adjacent independent TS-09o retry-observation recurrence.** The
first GNOME full Release attempt with the XCB correction passed
`Tests.Display_Xcb` but failed `Tests.Session_Event_Source`:
`captures=2 starts=1 attempts=1`. The production recovery owner
emits one tick per real second, while the test had counted six
`Event_Loop.iterate(500)` calls as an elapsed observation.
Unrelated Session wakeups can return immediately; iteration count
cannot establish the necessary duration. The test now observes the
same three real capture failures under a 3.5-second monotonic clock
deadline, still using the normal event loop, retaining the exact
single-owner/counter assertion, and failing if the capture never
occurs. Only this test's clock observation changed, not Session
recovery or DCTR/LCBS/EBRA state.

**Native validation:** FreeBSD canonical Xvfb Debug and Release
full `rake test` each pass **121/121 suites, 1,292 cases,
102,957/102,957 assertions**, zero failures/errors/diagnostics,
exit 0. FreeBSD Debug ABI, C static/shared and Ada shared consumer
checks exit 0. Actual authenticated Linux GNOME Wayland/XWayland
Debug and Release both pass **121/121 suites, 1,295 cases,
102,986/102,986 assertions**, zero failures/errors/diagnostics.
An additional isolated Linux Xvfb Release full suite passes
**121/121 suites, 1,292 cases, 102,955/102,955 assertions**.
Before dropping the transient focus-only command, Xvfb FreeBSD
150/150 and GNOME XWayland Release 350/350 native focused
probes passed with the event-based oracle and latest Map/EWMH
ordering; earlier RED logs remain available. The isolated macOS
Debug and Release native suites each pass **104/104 suites,
1,160 cases, 101,939/101,939 assertions** for the shared
monotonic Session Event Source test change. These macOS results
do not claim compiling the Linux/FreeBSD-only XCB backend.

Final evidence: FreeBSD
`build/tmp/ts09p-freebsd-debug-monotonic-final.log`,
`build/tmp/ts09p-freebsd-release-monotonic-final.log` and
`build/tmp/ts09p-freebsd-sdk-final.log`; isolated Linux
`build/tmp/ts09p-gnome-release-retry-observation.log`,
`build/tmp/ts09p-gnome-debug-retry-observation.log` and
`build/tmp/ts09p-linux-xvfb-release-final.log`; isolated macOS
`build/tmp/ts09p-macos-debug-retry-observation.log` and
`build/tmp/ts09p-macos-release-retry-observation.log`. The Linux source/test tree was
checksum-identical to the authoritative FreeBSD working source
before final GNOME builds. Isolated remote validation trees were
used; original remote Git checkouts were preserved.
Earlier isolated Linux RED receipts are retained as
`build/tmp/ts09p-gnome-release-focused.log`,
`build/tmp/ts09p-gnome-release-detailed.log`,
`build/tmp/ts09p-gnome-release-late-observation.log`,
`build/tmp/ts09p-gnome-release-mapped-reassert-focused.log`,
`build/tmp/ts09p-gnome-release-ordered-focused.log` and
`build/tmp/ts09p-gnome-release-final.log` (one independent
snapshot-retry timing oracle failure).

**Exact next TS-09q autonomous gate:** exercise an isolated
disposable X11/Wayland display-loss source under bounded
resource pressure, keeping the user's live desktop untouched.
Verify typed terminal failure, one existing recovery owner,
LCBS logical Window/modal state survival, EBRA resource
recreation/final release and callback owner cleanup after
server loss, across Debug/Release. Retain failure-order and
per-Window generation evidence; do not introduce additional
global retry authority or a generic timing/fault framework.
Long-duration physical compositor-loss, operator AD-11c
native UI acceptance and Windows hardware remain separate
OPEN/PAUSED gates. Matching native green runs establish
bounded evidence, not indefinite WM correctness.

**2026-10-16 TS-09o File Dialog native fixture completion and Session snapshot observation — FreeBSD/macOS/Linux native Debug/Release GREEN; independent XCB WM-ack repeatability OPEN.**

The TS-09m native Linux Debug failures came from separate fixtures:
File Dialog cancellation before an admitted filesystem worker ran
raised a retryable Session teardown diagnostic at
QUIESCE_WINDOW_REGISTRY, followed by unrelated Font Provider assertions;
another run failed the Session Event Source requirement for one
periodic recovery owner after repeated snapshot allocation failures.
The final TS-09m Debug rerun and Release had passed both, so neither
earlier intermittent assertion alone proved a production defect.

In the first File Dialog failure, releasing the test-only
Blocking_Gate did not prove that its occupied Session workers and
queued listing callback had returned. A later unchanged GNOME Release
rerun failed **a second** cancelled-while-validation-is-queued case
with the same retryable QUIESCE_WINDOW_REGISTRY diagnostic. These
two RED cases locate the missing completion barrier in the **common
File Dialog native test fixture**, not one cancellation handler.
The common fixture finalizer now observes the exact Session
blocking-worker pool's idle state, drains its retained completion
receipts through the existing Session owner, and requires **zero
logical outstanding work and zero completed receipts** (at most
5,000 checks, with ordinary Session opportunities and 1 ms yield
between unsuccessful checks).
This is stronger than Worker-Pool idle alone: the latter counts
neither completed handoff markers nor their logical retirement.
Only after that quiescence does fixture teardown retire its parent
Window and finalize Runtime/Session. Every native scenario retains
its test-owned gate and callback storage through the final borrow.
The cancellation-specific duplicate waiting was removed. Cleanup
exceptions in the original listing-cancel fixture preserve the
initiating failure separately.
This does not suppress a genuinely retryable Session shutdown or
change the File Dialog product implementation.

The snapshot retry fixture incremented a local Natural capture count
inside a callback potentially executed by the Session recovery task,
while the test owner read it on another Ada task. The counter is now
Atomic; its single-writer recovery/capture ordering and existing
one-periodic-owner assertion remain unchanged. On assertion failure
the diagnostic now includes capture, recovery-task start and recovery
attempt counts, without treating contract violations as retryable
external failures. No product DCTR, LCBS or EBRA state, new queue,
scheduler, lock or public API was introduced.

**Final native validation on the strengthened common fixture:**
FreeBSD Xvfb :99 Debug and Release canonical rake test each exit 0
with **121/121 suites, 1,292 cases and 102,956/102,956
assertions**; no failures or diagnostics. FreeBSD Debug C ABI,
static/shared C smoke and Ada shared SDK consumer checks exit 0.
The isolated macOS Debug and Release suites each pass **104/104,
1,160 cases, 101,939/101,939 assertions**, validating the common
Session Event Source change without claiming macOS Linux/FreeBSD
File Dialog fixture coverage. In the actual authenticated Linux
GNOME Wayland and XWayland native session, **both final Debug and
Release** pass **121/121 suites, 1,295 cases, 102,985/102,985
assertions**. Source and test files in the isolated Linux tree
were checksum-identical to the canonical FreeBSD worktree before
the final run. Existing remote Git checkouts were preserved; no
remote branches, commits or pushes were made.

Receipts: FreeBSD
build/tmp/ts09o-receipts-freebsd-{debug,release}.log and
build/tmp/ts09o-freebsd-sdk.log; isolated macOS
build/tmp/ts09o-mac-{debug,release}.log; isolated Linux
build/tmp/ts09o-receipts-linux-{release,debug}.log. These are
separate native profile gates, not Windows acceptance.

**Earlier RED and separate WM risk remain recorded:** TS-09m
authenticated Linux Debug failed cancellation-before-listing and
another run failed periodic snapshot owner observation (receipts
build/tmp/ts09m-linux-debug-{auth,second}.log). During the bounded
TS-09o matrix an intermediate Linux GNOME Release failed one
combined Tests.Display_Xcb modal/transient property assertion after
Hide/Show (120/121 suites, 1,284 cases, 102,922/102,923 assertions,
one assertion failure); a same-source Release rerun instead failed
cancellation-before-validation at QUIESCE_WINDOW_REGISTRY
(120/121 suites, 1,291 cases, 102,974/102,974 assertions, one
unhandled fixture error). The latter second RED prompted the
shared fixture lifetime fix. Original isolated Linux receipts:
build/tmp/ts09o-linux-gnome-{release-final,release-rerun}.log.
Both repaired File Dialog scenarios and the Session retry fixture
pass the final full matrix, as does the XCB case in the final
native runs. A later GREEN does not erase the independent
intermittent XCB native-state/WM acknowledgement gate or prove
arbitrary-load repeatability.

**TS-09o successor now completed:** TS-09p reproduced both XCB
modal/property timing and the independently recurring Session
retry-timer oracle, then verified the source-current native
Debug/Release corrections described at the top checkpoint.
Resource-pressure/compositor-loss work proceeds as TS-09q;
the TS-09o File Dialog fixture correction remains unchanged.

**2026-10-16 TS-09n Cocoa native callback borrow and retired Window provenance — macOS Debug/Release GREEN; FreeBSD regression rerun GREEN.**

Canonical FreeBSD base: ad968959. A real AppKit NSWindow close
callback is held on the main executor while a live Session accepts
a typed synthetic terminal generation and independently requests
Display recovery. The callback returns before main-thread detach can
reclaim the former Display; the test does not dereference the old
Display after releasing its hold. Recovery first fails with one bounded
existing retry owner, then restores a distinct native Window after
removing the startup fault. Retaining the original NSWindow prevents
pointer reuse: old-window close and delegated resize probes may not
reach either the replacement logical Window or an independent peer.
Fresh replacement and peer Windows each deliver one cancellable close
event. The previous TS-09m fixture also checks these stale callbacks
after a genuine CFRunLoop resource failure, retaining that separate
real exception-originated regression.

Implementation adds only owner-local atomic test controls in Cocoa
Display, narrow Tester hooks, and an Objective-C retained-resize probe.
Existing AppKit callback detachment, generation-bearing Window identity,
LCBS logical continuity and Session recovery ownership are reused.
Normal input has only an unarmed test branch. There is no new production
API, task, global registry, queue, callback owner or recovery mechanism.
Test cleanup preserves the first failure when cleanup also fails.
Test-task entry waits admit Ada terminate alternatives following early
fixture failures.

The separate macOS source tree at
guiyom-ts09n-20261016 received identical
FreeBSD source/test inputs (checksum dry-run reported directory
timestamps only); the older macOS checkout was preserved. Native macOS Debug and Release
rake test each exit 0: **104/104 suites, 1,160 cases, 101,939/101,939
assertions**, with no errors/diagnostics, including the new scenario.
macOS Debug rake verify-c-api-abi c-smoke ada-shared-smoke exits 0.
FreeBSD Xvfb :98 Release and a second Debug run each exit 0:
**121/121 suites, 1,292 cases, 102,956/102,956 assertions**,
with no errors/diagnostics. FreeBSD Debug ABI, C static/shared and Ada
shared SDK smokes exit 0. Evidence: FreeBSD build/tmp/ts09n-freebsd-
{release,debug-repeat,sdk}.log and isolated macOS
build/tmp/ts09n-mac-{debug-verified,release-verified,sdk}.log.

**Independent first-run failure:** initial FreeBSD Debug rake test
failed one Tests.Text_Editor selection-autoscroll assertion
(Bottom reveal advances one logical anchor, Anchor_Before):
120/121 suites, 1,219 cases, 101,895/101,896 assertions. The same
source passed Release and the subsequent Debug rerun without Text
Editor changes. First failure: build/tmp/ts09n-freebsd-debug.log.
The separate repeatability gate is recorded in
[Text Editor](text-editor.md#current-checkpoint); causal relation
to Cocoa-only changes is not established.

**TS-09n successor:** the separate Linux File Dialog and Session
snapshot fixture audit is TS-09o at the current checkpoint above.
XWayland EWMH modal acknowledgement timing is the next native
repeatability investigation. Actual compositor loss, resource-pressure
campaigns, AD-11c native UI acceptance and Windows hardware testing
remain independently OPEN or operator-PAUSED.

**2026-10-15 TS-09m live native Cocoa executor loss, reconnect retry, and Window cached-batch resource retirement — macOS/FreeBSD/Linux native Debug and Release GREEN; separate Linux intermittent gates OPEN.**

Canonical FreeBSD base: `52358b1fe8f1f572e2186f1febe9bf1094bcdecc`.
The native Cocoa `Tests.Cocoa_Execution` regression induces a typed
`Storage_Error` *inside the real main-CFRunLoop service callback* with
a running Session, realized Window and Label, and an independent
peer Session. The terminal `OUT_OF_MEMORY` generation is observed
before allowing the host Session opportunity to admit the existing
periodic recovery owner. A test-only startup fault then proves
the retired Display is detached while failed reconnect retains one
bounded retry task. During Display absence, the Label changes and
measures text, the Window mutates hidden/modal/visible LCBS state,
and the peer keeps its own realized native Window. Removing the
startup fault allows the same recovery owner to create a replacement
Display and restore the current Window native resource. The test
checks that the Cocoa Provider has exactly one live replacement
instance, then retires the Window and Session and requires zero
Display instances/Runtime Session leases followed by successful
Rendering Profile/Provider owner destruction.

**RED-to-GREEN root cause:** Before the correction the Label variant
failed on macOS with a remaining Text Layout Provider reference at
Runtime owner finalization (`INVALID_STATE`), even though the
Session lease and Cocoa Display instance count were zero. An
already-produced, coalesced or unsent Window `cached_batch` retained
explicit paragraph resource tokens *after* child Layout retirement;
`Batch` has no implicit finalizer. The backend-neutral
`Guiyom.Widget.Window_Impl` now clears this exact cached batch after
children are finalized and before the logical Window destroy
commit, plus in pre-Registry Window rollback. Existing
`Guiyom.Render_Commands.clear` releases paragraph and image
tokens outside the Widget lock and preserves known cleanup failures.
No new backend branch, task, registry, Provider reference owner,
global state, retry mechanism or C API was added. The sole
normative resource ownership rule is in
[Renderer-Visible Resource Ownership](../architecture/render-resource-ownership.md).

**Verification on cleaned source:** FreeBSD Xvfb `:97` native
`rake test` Debug/Release each exit 0: **121/121 suites,
1,292 cases, 102,956/102,956 assertions**.
macOS actual AppKit/Cocoa Debug/Release each exit 0:
**104/104 suites, 1,159 cases, 101,930/101,930 assertions**.
Linux actual GNOME Wayland + authenticated XWayland Debug rerun
and Release each exit 0: **121/121 suites, 1,295 cases,
102,985/102,985 assertions**. FreeBSD/macOS Debug
`rake verify-c-api-abi c-smoke ada-shared-smoke` both exit 0.
Evidence in canonical `build/tmp/`:
`ts09m-final-freebsd-debug.log`, `ts09m-final-freebsd-release.log`,
`ts09m-final-freebsd-sdk.log`, `ts09m-final-mac-debug.log`,
`ts09m-final-mac-release.log`, `ts09m-final-mac-sdk.log`,
`ts09m-linux-debug-third.log`, and
`ts09m-final-linux-wayland-release.log`.

**Distinct repeated-run risks:** Linux's first attempted SSH run
lacked XWayland authorization and failed XCB connection; it is
not native acceptance evidence. With explicit authenticated XWayland
and real Wayland, the first full Debug run failed in the native
File Dialog cancellation/Window maintenance quiescence case,
subsequently cascading into Font/Text Layout Provider reference
assertions (`ts09m-linux-debug-auth.log`). A second full Debug run
passed File Dialog but failed an existing periodic snapshot-capture
retry assertion in `Tests.Session_Event_Source`
(`ts09m-linux-debug-second.log`). A third full Debug run and
Release both passed. Thus Linux source-current native acceptance
is GREEN, **but repeatability of these two non-Cocoa contracts is
not established**; investigate their own lifetime/timer boundaries
independently without relaxing real ownership invariants or adding
sleep-based oracles. The earlier intermittent GNOME XWayland
EWMH modal WM-ack assertion is also OPEN.

**TS-09m successor:** the TS-09n native callback-provenance gate
is complete at the current checkpoint above. Actual compositor loss,
resource pressure and AD-11c native About Dialog acceptance remain
separate OPEN gates; Windows native verification stays PAUSED.

**2026-10-15 TS-09l native Cocoa CFRunLoop callback failure and owner-driven teardown — macOS Debug/Release and C SDK GREEN; active-Session recovery gate OPEN.**

FreeBSD canonical source started at `19e854a7771f98b425b29fdf8b8add2ad6ed4cb0`.
The existing Cocoa Display's main-thread `service` callback now has one
bounded (at most 5,000 × 1 ms), owner-local test-only hold and one typed
resource-exhaustion injection, exposed only through its `Cocoa.Tester`
child. The real `CFFileDescriptor` source invokes that callback; no
new Cocoa queue, poller, execution task, global state, native bridge
or runtime owner was introduced. The normal path takes a false test
branch. Injected `Storage_Error` enters existing `fail_execution`,
publishes one sticky `OUT_OF_MEMORY` terminal generation, returns
failure through the C callback boundary without unwinding into AppKit,
and disables callback rearm before owner-driven native detach.

Two independent native regression scenarios are appended to
`Tests.Cocoa_Execution`:
- A directly owned attached Display is held in its actual CFRunLoop
  callback while another Ada worker calls `Display.shutdown`. The
  existing atomic `shutdown_requested` must become true while the
  callback remains held and shutdown remains unfinished. Injecting
  resource failure and releasing the callback then permits shutdown
  to finish; the native CF source must be detached, with one typed
  terminal generation, one execution-loss count and zero unrelated
  native-input callback failures.
- A *Session/Runtime-owned* Display undergoes the same race, but the
  finalization worker calls `Fixture.finalize` so the Display storage
  is physically released, not merely detached from a stack value.
  The worker cannot finish before callback return. After finalization,
  the test never dereferences the retired Display pointer; the
  surviving Session diagnostic must retain exactly one
  `OUT_OF_MEMORY` terminal failure and execution-loss observation.

The five modified Ada files were byte-identical (SHA-256) between
FreeBSD and the isolated macOS detached-HEAD source at `19e854a7`.
macOS native GNAT 16.1/GPRbuild 26 `rake test` Debug and Release
both returned exit 0: **104/104 suites, 1,158 cases,
101,913/101,913 assertions, zero errors/diagnostics**. Mac Debug
`rake verify-c-api-abi c-smoke ada-shared-smoke` also returned exit 0.
Canonical FreeBSD evidence:
`build/tmp/ts09l-mac-cocoa-owned-debug.log`,
`ts09l-mac-cocoa-owned-release.log` and `ts09l-mac-cocoa-c-sdk.log`.
The initial Cocoa tester build failed only because of redundant
Ada visibility clauses under warnings-as-errors; these were removed.
A second, Session-owned regression initially triggered the same
warnings-as-errors rule for assignments after reclamation; the
final test uses the cleanup path and passes. No new failure
invariant or source-management code was required.

**TS-09l successor:** Running-Session native Cocoa executor failure,
bounded failed-reconnect ownership, independent logical Widget progress
and successful native Window restoration are GREEN at TS-09m above.
Retired AppKit input/native Window callbacks, actual server loss,
manual AD-11c native approval, and separate XWayland WM acknowledgement
are still OPEN. **Windows stays PAUSED.**

**2026-10-15 TS-09k in-flight native Wayland callback borrow versus Display/Session retirement — FreeBSD Debug/Release and Linux native Debug/Release rerun GREEN; unrelated XCB EWMH WM-ack gate OPEN.**

Built on FreeBSD canonical `948b88edd73fd5c36a00d784848dd177882581aa`.
The *existing* Wayland `Backend_Task` now has two owner-local, atomic,
test-only observations: a bounded (5,000 × 1 ms maximum) hold inside
a **real Clair.Event_Loop control-descriptor callback**, and a
callback-entered observation. The `Guiyom.Display.Wayland.Tester` child
arms and releases this gate through the already-owned backend processing
wakeup. Ordinary execution takes one false branch; no new provider,
task, scheduler, queue, global authority, callback source, or Display
lifetime mechanism has been introduced.

One new `Tests.Wayland_Provider_Teardown` scenario first realizes
and fully retires an ordinary native Window while its Display is
healthy. This removes an unrelated DCTR native Destroy obligation
that could otherwise block Session finalization before backend
shutdown admission. The test then holds the *real* Wayland
control-descriptor callback while that callback borrows the Display,
and realizes an independent peer Session's Window. A separate Ada
task starts Session finalization. The test does **not** mistake
worker scheduling or elapsed time for an entered shutdown: it
observes the **existing atomic `shutdown_requested`** on that
concrete Display while the callback is still in flight, then
injects a sticky terminal generation during the admitted shutdown.
It requires the finalizer to remain incomplete until the callback
returns, then complete successfully. The old borrowed Display is
never dereferenced after callback release and the independent
peer continues running. No extra production shutdown flag is
introduced. This tests callback quiescence before owner reclamation,
not forced termination of the Ada backend task. In-flight native
Wayland *protocol* callbacks, actual compositor loss, and resource
pressure are separate gates.

The first native Linux test was RED because finalization was
requested while a Widget Window was still live, contrary to the
existing Session finalization admission contract. Its first fix
performed only logical Window retirement while the callback
was held. Final review found the oracle too weak: a scheduled
worker might still be waiting for native Window destruction rather
than native callback quiescence. The final deterministic test
completes native Window retirement *before* arming the hold and
checks backend shutdown admission explicitly. No product teardown
policy was weakened.

**Verification on final deterministic-shutdown fixture:** FreeBSD
Xvfb `:97` Debug and Release full `rake test` both exit 0 with
**121/121 suites, 1,292 cases, 102,956/102,956 assertions and
zero failures**. The same Wayland production code had already passed
FreeBSD `:91` Debug/Release; the final revision only strengthened
the test oracle. FreeBSD Debug `rake verify-c-api-abi c-smoke
ada-shared-smoke` exits 0. Linux `<linux-host-alias>` uses isolated source
at `948b88ed` plus the exact five modified Ada files; all five
SHA-256 hashes match the FreeBSD working tree. Actual GNOME Wayland
Debug and Release full `rake test` both exit 0 with **121/121 suites,
1,295 cases, 102,985/102,985 assertions** *after* adding the
existing-native-atomic shutdown admission observation. An earlier
Release run with the preliminary oracle had **120/121** because
of an intermittent existing `Tests.Display_Xcb` EWMH modal-hint
assertion; the new Wayland callback race passed in that run.
The GNOME XWayland failure remains an independent OPEN observation
problem; a successful rerun does not prove it fixed.

Preserved evidence in canonical `build/tmp/`:
`ts09k-strong-freebsd-debug.log`,
`ts09k-strong-freebsd-release.log`,
`ts09k-strong-freebsd-build.log`,
`ts09k-freebsd-c-sdk-smoke.log`,
`ts09k-strong-linux-wayland-debug.log`,
`ts09k-strong-linux-wayland-release.log`.
Earlier gate-red/oracle evidence is retained as
`ts09k-linux-wayland-callback-borrow-debug.log` (live-Window
finalization contract RED),
`ts09k-linux-wayland-callback-borrow-green-debug.log`,
`ts09k-linux-wayland-callback-borrow-release.log` (XCB WM assertion)
and `ts09k-linux-wayland-callback-borrow-release-repeat.log`.
Scoped Xvfb servers have been terminated; original remote Guiyom
checkouts and sibling Clair/Cim repositories remain untouched.
This work unit does not assert Cocoa native acceptance.

**TS-09k successor:** Cocoa native CFRunLoop callback vs physical
owner-driven teardown and typed failure diagnostics is GREEN at TS-09l
above. Active Session failure recovery, AppKit native input callbacks,
GNOME XWayland EWMH WM acknowledgment, physical/native UI acceptance,
and actual server failure remain OPEN. Windows stays PAUSED.

**2026-10-15 TS-09j Wayland event-loop failure and disconnected Session — FreeBSD/Linux native GREEN; GNOME XWayland modal-atom timing gate OPEN.**

The canonical FreeBSD source authority started at `ca5792bfd14525d6f7e1121de71cba6e676c1f8c`.
The existing Wayland Backend_Task now admits one narrow test-only atomic
fault at its task-owned DCTR control wakeup. The real `Clair.Event_Loop.run`
returns `CALLBACK_FAILED`, publishes the sticky terminal generation,
finalizes task-owned event-loop sources, and severs native transport.
A second atomic test observation is published *after* successful source
cleanup; the task remains owned until Session shutdown's existing `stop`
rendezvous. No extra task, retry owner, queue, global state, or public
API was added; a native callback is not silently reclassified as an
uncaught task exception. The already-used XCB test-injection pattern
is extended only to the Wayland backend.

`Tests.Wayland_Provider_Teardown` adds one real-GNOME-Wayland scenario
with two independent native Sessions and a realized Window with a
Window_Close listener. It proves error-loop completion, one pending
terminal generation, zero unrelated task-crash or native-callback-crash
counters, Session recovery owner admission, replacement startup
`Storage_Error` injection, detached old Display, continued bounded
retry ownership, 16 Skia Text Layout measurements, LCBS Hide/Modal/
Show transitions, exact Window retirement, rejection of new Window
admission with `Session.Display_Unavailable`, and an independent peer
Wayland Window still realizing. It never dereferences the original
Display after Session recovery begins. This is *actual executor-loop
loss*, not a forced Ada task abort or compositor disconnect; a callback
borrow concurrently in flight has **not** yet been tested.

The first Linux Debug RED was a **test-oracle error**, not a product
defect: the probe requested a modality change while its Window was
visible, contrary to `Guiyom.Protocol.Window_Control`. Moving the
transition after Hide and then exercising Show produced GREEN.
FreeBSD isolated Xvfb `:83` final Debug and Release `rake test` both
PASS **121/121 suites, 1,292 cases, 102,956/102,956 assertions,
zero failures, exit 0**. On Linux `<linux-host-alias>` the original development
checkout was preserved; an isolated detached-HEAD workspace with all
five modified source/test files matching the FreeBSD byte hashes ran
against the actual GNOME Wayland seat (`wayland-0`, the XWayland display).
Linux Debug PASS **121/121 suites, 1,294 cases,
102,980/102,980 assertions, exit 0**. Native Wayland teardown plus
the new executor-loss scenario both PASS.

Linux first GNOME Wayland Release `rake test` reported **120/121**
suites: the new native Wayland scenario PASS, but the existing
`Tests.Display_Xcb` case `XCB usable area and undecorated creation
contract` intermittently failed its immediate modal-hint assertion
after Hide→Show. The same unchanged source on separate Linux Xvfb
`:88` Release PASS **121/121, 1,292 cases, 102,954 assertions**,
and repeating Release in actual GNOME Wayland PASS **121/121,
1,294 cases, 102,980 assertions**. The EWMH request is asynchronous
for a mapped XCB Window; interaction with the real Window Manager
is a plausible but *unproven* explanation. Do not discard the first
failure, expand timing arbitrarily, or claim unconditional Linux
Release acceptance. Scope the XCB WM-atom timing oracle separately.

C ABI and consumer integration on the modified FreeBSD Debug source:
`rake verify-c-api-abi c-smoke ada-shared-smoke` PASS (exit 0).
Local evidence (all under `build/tmp/`):
`ts09-wayland-loop-failure-freebsd-final-debug.log`,
`ts09-wayland-loop-failure-freebsd-release.log`,
`ts09-wayland-loop-failure-freebsd-c-sdk.log`,
`ts09-wayland-loop-failure-linux-debug.log` (test-oracle RED),
`ts09-wayland-loop-failure-linux-debug-green.log`,
`ts09-wayland-loop-failure-linux-release.log` (XCB WM assertion),
`ts09-wayland-loop-failure-linux-xvfb-release.log`, and
`ts09-wayland-loop-failure-linux-release-gnome-repeat.log`.
The isolated Xvfb servers were terminated after the checks.

**TS-09j successor:** the in-flight Wayland callback vs owner-lifetime
gate is GREEN at TS-09k above. Cocoa native source/failure/teardown,
actual compositor disconnect, and independent XWayland WM-atom
acknowledgement remain OPEN. Windows stays PAUSED.

**2026-10-15 TS-09i source-identical Linux Wayland and macOS Cocoa native tests — Debug/Release GREEN; Darwin C SDK RED→GREEN.**

Canonical FreeBSD HEAD `2bdb407419186b116e89a8b1d0e5fa20ac966608`
was transferred by verified Git bundle to separate detached-HEAD worktrees
on `<linux-host-alias>` and `<macos-host-alias>` in isolated
`projects/guiyom-native-validation/source-2bdb4074` (under each home).
Their existing, clean Guiyom checkouts (`ec168ab` Linux; `dcb62cc`
macOS) remained untouched. Clair/Cim sibling sources were consumed
read-only; build dependencies stayed under each isolated `build/deps`.
There were no branches, pushes, or changes to remote originals.

**Linux actual GNOME Wayland seat:** `loginctl` confirmed
`Type=wayland` and `Active=yes`; the SSH test explicitly inherited
`XDG_RUNTIME_DIR=<desktop-runtime-dir>`, `WAYLAND_DISPLAY=wayland-0`,
`DISPLAY` with session-owned Xwayland authentication. Native
`libwayland-client` roundtrip returned 41, error 0, with
`wl_compositor`, `wl_shm`, and `xdg_wm_base` advertised. After
retrying an external Skia dependency HTTP 429, isolated Debug and
Release `rake test` each passed **121/121 suites, 1,293 cases,
102,955 assertions, zero failures, exit 0**. The native
`Tests.Wayland_Provider_Teardown` executed 32 real Wayland Window
realization, ordinary/native close callback, and resource-retirement
cycles. Older-source XCB WM-atom and BiDi test failures did not recur.
FreeBSD evidence: `build/tmp/ts09-native-cross-platform-2bdb4074/`
`linux-wayland-debug.log` and `linux-wayland-release.log`.

**macOS actual Cocoa console user:** native GNAT 16.1 and GPRbuild 26
Debug/Release `rake test` each passed **104/104 suites, 1,156 cases,
101,905 assertions, zero failures, exit 0**, including
`Tests.Cocoa_Execution`. SSH PATH explicitly included the installed
toolchains and Homebrew. FreeBSD evidence under the same evidence
directory: `mac-cocoa-debug.log` and `mac-cocoa-release.log`.

**Darwin standalone C ABI link RED→GREEN:** Although Cocoa unit
tests passed, the original macOS `c-static-smoke` failed at Apple
Clang link with missing `___gcc_nested_func_ptr_created` and
`___gcc_nested_func_ptr_deleted`. A diagnostic link/run probe located
these in the GNAT `libheapt_w.a` archive. The FreeBSD canonical
`Rakefile` now includes the selected GNAT compiler's
`libheapt_w.a`, `libemutls_w.a`, and `libgcc.a` in generated C
static-consumer link metadata, rather than patching a smoke-only
command. In the isolated Mac workspace with that exact `Rakefile`
diff, `rake c-smoke`, `verify-c-api-abi`, and `ada-shared-smoke`
passed (exit 0). The same modified Rakefile passed FreeBSD Debug
`rake verify-c-api-abi c-smoke ada-shared-smoke`. Evidence:
`mac-c-abi-link-red.log` and `mac-c-abi-fixed.log` under the
evidence directory, plus FreeBSD
`build/tmp/ts09-native-2bdb-plus-rake-freebsd-c-abi.log`.
Post-commit sync of `ca5792bf` completed in both isolated remote
workspaces with clean worktrees; original remote checkouts stayed untouched.

**TS-09i successor:** concrete Wayland event-loop failure with
DCTR/LCBS/EBRA Window retirement is GREEN at TS-09j above;
in-flight native callback borrows, actual Wayland server disconnect,
and equivalent Cocoa fatal/teardown remain OPEN. Physical input and
AD-11c native acceptance remain independent. Windows is PAUSED.

**2026-10-15 TS-09h reconnect failure classification and disconnected C Window — FreeBSD GREEN; native cross-platform gates OPEN.**

Deterministic RED (`build/tmp/ts09-reconnect-classification-red-debug.log`):
a replacement Display startup hook raises an internal `Program_Error`.
`Tests.Session` detects its incorrect conversion into periodic external
reconnect retry. The corrected recovery owner retries only explicit
`Guiyom.Display.External_Failure`, `Storage_Error`, or known-retained
`Retryable_Display_Release`. Other contract exceptions cancel retry, release
the recovery mutex, and escape the host-owned processing opportunity;
already-dequeued event delivery is settled exactly once. Provider
`OUT_OF_MEMORY` now retains its resource-failure identity. Concrete XCB,
DRM, and selected Wayland/Cocoa native startup failures publish the typed
backend-neutral external failure; broad or ambiguous backend contract
errors are not automatically reclassified. The common owner remains Session;
no new task, queue, registry, global state, or separate retry manager exists.

`Tests.C_Host_Context` now crashes a real Reference executor, rejects
replacement startup, waits for the Display instance to detach, and repeats
C Window admission eight times. Each attempt reports
`C_STATUS_EXTERNAL_FAILURE`, `accepted_out=False`, and no Window handle.
The C boundary's existing status mapping needed no additional API or
parallel state. The existing DRM/resource-injection tests were adjusted to
represent resource exhaustion as `Storage_Error` rather than `Program_Error`;
the XCB transport-loss probe retains its exact error-message oracle.

Matching final-source FreeBSD Xvfb `:79` Debug/Release
`rake test` both PASS **121/121 suites, 1,292 cases,
102,956/102,956 assertions, zero errors/diagnostics, exit 0**.
Evidence: `build/tmp/ts09-failure-model-verified-debug.log`,
`build/tmp/ts09-failure-model-verified-release.log`.
Debug canonical `rake verify-c-api-abi c-smoke` and
`rake ada-shared-smoke` both PASS (exit 0);
`build/tmp/ts09-failure-model-verified-c-abi-smoke.log` and
`build/tmp/ts09-failure-model-verified-ada-sdk-smoke.log`.
A prior Release run on Xvfb `:78` failed four unrelated XCB cases
after that test server's lifetime expired; restarting isolated Xvfb
restored all 121 suites without product changes. These checks prove
FreeBSD Reference/DRM/XCB logic and binary interfaces, not native
Linux Wayland or macOS Cocoa execution.

**Exact next execution:** validate source-identical FreeBSD HEAD in an
*isolated* Linux `<linux-host-alias>` working copy under the already-active
Wayland login session; preserve both remote Git worktrees, capture the
real `XDG_RUNTIME_DIR` and `WAYLAND_DISPLAY` boundaries, and record
build plus native executor-loss evidence. Then validate the same HEAD
on `<macos-host-alias>` for Cocoa; investigate backend-specific ambiguous native
startup failure status by typed cause, not blanket exception retry.
XCB callback/cleanup-pending pressure and AD-11c physical/launcher
acceptance remain independent. **Windows native/build verification stays
PAUSED until the physical Windows PC is ready.**

**2026-10-15 operator platform routing — Windows PAUSED; FreeBSD authoritative.**
The FreeBSD local `main` checkout is the canonical source and work record
(`d7ae15f6` at this inspection, clean). Windows native/build acceptance is
explicitly **deferred** until the physical Windows test machine is ready; it
must not be represented as failed, passed, or replaced by a VM/cross-build.
Use the configured SSH aliases `<linux-host-alias>` and `<macos-host-alias>` as nonauthoritative
test hosts, not as sources for Git history or code changes. Both SSH connections
passed in batch mode and both remote worktrees were clean. Linux `ec168ab`
and macOS `dcb62cc` are ancestors of the canonical FreeBSD HEAD, not
source-current checkouts; no remote checkout or Git state was changed.

The Linux desktop user’s seat0 GNOME session is active and `Type=wayland`, with
`wayland-0` under its user runtime directory; an SSH-launched Unix socket
connection succeeded. A fresh SSH shell identifies as `tty` and does not
inherit `WAYLAND_DISPLAY`, so selecting the real logged-in session context
and retaining its authorization are separate requirements for graphical
acceptance. The macOS `<macos-host-alias>` SSH login works and the desktop user owns the
console, but no Cocoa native Guiyom acceptance was run. These are host
availability checks only, **not** TS-09/AD-11c test passes.

**Next platform execution:** first obtain a source-identical, isolated
validation of the FreeBSD canonical commit on the Linux Wayland and macOS
hosts while preserving their existing repositories and changes; record the
exact commit, session credentials/authorization boundary and command/output
for every native test. The FreeBSD internal/external recovery-failure RED
and C disconnected-Session test are completed at the TS-09h checkpoint above.
Keep the Windows gate on hold until the operator announces physical
hardware readiness.

**2026-10-15 TS-09e real XCB executor-loss Session logic — FreeBSD Debug/Release GREEN; other native gates OPEN.**

The new `Tests.Causality` scenario uses two independently owned native XCB
Sessions. After actual first-backend startup, it injects an unexpected fatal
into that XCB executor and proves task termination, exactly one crash count,
and a pending sticky Display terminal generation before the host pumps an
event. The host then admits its existing recovery owner; a test-only
`Storage_Error` on replacement startup represents transient external resource
failure. A recovery-mutex-protected test observation proves the dead Display
instance has actually been detached while the bounded retry owner persists.
The surviving Session still performs 32 Skia Text Layout measures, Window
modality, Show/Hide, and retirement; new Window admission reports
`Session.Display_Unavailable`, while an independent XCB Session still admits
its own native Window. Fixture finalization completes. No production code,
new queue, manager, global state, or runtime interface was required.

An initial run (`build/tmp/ts09-xcb-live-debug.log`) incorrectly expected
`is_recovering` to become false after failed reconnect. That assertion failed
because retaining retry ownership is intentional; it is **test-oracle RED,
not evidence of a product defect**. The final probe checks the actual
detachment under `display_recovery_mutex` and retains the expected retry
state. Source-current FreeBSD Xvfb `:1` Debug and Release `rake test` both
PASS **121/121 suites, 1,290 cases, 102,945/102,945 assertions, zero
errors/diagnostics, exit 0**. Evidence:
`build/tmp/ts09-xcb-final-debug.log`,
`build/tmp/ts09-xcb-native-release.log`, and the completed Debug/Release
build steps in those logs. This is real native XCB task-loss evidence in
isolated Xvfb, **not** a physical mouse/keyboard acceptance, a real
display-server disconnect, or validation of other concrete backends.

**TS-09e successor note:** reconnect internal/external failure
classification and disconnected C Window publication are GREEN at TS-09h
above. Real XCB callback/source cleanup pressure, Linux Wayland, macOS
Cocoa, and independent AD-11c native acceptance remain open; Windows
verification is paused until the physical machine is ready.

**2026-10-15 TS-09g Window creation versus Display replacement — FreeBSD Debug/Release GREEN (bounded checkpoint).**

Deterministic RED: `build/tmp/ts09-create-red-debug.log` fails the Window construction admission/reconnect test (120/121 suites, one assertion failure). The constructor previously observed capabilities while holding only the Window finalization lock, then allocated a native handle from a possibly retired Display after lengthy Widget initialization.

Repair: admission obtains the recovery owner lock before reading the selected Display's capabilities and reserving the constructing Registry identity; Widget initialization remains outside that lock. Final native publication revalidates capabilities on the current Display and atomically allocates the generation-bearing handle, queues the immutable Create command, and commits the Registry while holding the recovery lock. On command-channel saturation, recovery snapshots are built only after the Registry commit; failed construction aborts without publishing an orphan, while post-commit failures retire the Live identity. No new global authority, queue, thread, or speculative headless Window admission was introduced. The narrow transaction respects recovery -> Window finalization/Registry or control lock ordering and avoids expensive Widget construction under recovery exclusion.

Matching-source existing FreeBSD Xvfb logs: `build/tmp/ts09-create-green2-debug.log` passes 121/121 suites, 1,288 cases, 102,901 assertions; `build/tmp/ts09-create-saturation-debug.log` and `build/tmp/ts09-create-release.log` each pass 121/121 suites, 1,289 cases, 102,903 assertions, zero diagnostics/errors. Release build: `build/tmp/ts09-create-release-build.log`. `git diff --check` passes. The additional local `rake test-build verify-c-api-abi c-smoke` attempt initiated a 942-object Skia rebuild and was cancelled to avoid confusing an incomplete rebuild with a fresh passing gate. Thus this source has recorded full-suite acceptance, but a *new* C consumer/ABI execution result is not claimed.

**Exact next TS-09 resume:** independently verify native Display executor-loss/lifetime semantics on real XCB/Wayland/Cocoa/Windows (including physical input, launcher and callback teardown); perform C-disconnected-Session mapping injection and the independent AD-11c native About gate. If an additional local test-build is desired, use a prepared/matching Skia artifact root and rerun C ABI/static/shared smoke. Do not equate Reference executor-loss determinism with native platform acceptance.

**2026-10-15 TS-09f transferred native-retirement watermark — Debug/Release GREEN.**

RED: build/tmp/ts09-dctr-red-debug.log. The new Tests.Session scenario
kills the Reference executor, rejects reconnect, transfers a Window Destroy
command to DCTR (pending table zero), saturates four command buffers with
Show/Hide updates, then restores the Display. The recovered Display shows
only the surviving Window, but reusing the retired native slot originally
reissued its old generation. A transferred Destroy may be superseded by a
newer DCTR snapshot, losing the only pending-retirement evidence.

FIX: Session.Window_Registry now retains the highest transferred retirement
generation/revision per native slot under display_recovery_mutex. Both
immediate and deferred Destroy channel transfers update its fixed-capacity
array. Replacement Display startup merges this scalar history with pending
Destroy entries before consuming commands. No new queues, tasks or global
state; docs/widget-lifecycle.md owns the contract.

VALIDATION: FreeBSD Debug/Release rake test-build and isolated Xvfb full
regressions both PASS: 121/121 suites, 1,286 cases, 102,891/102,891
assertions, zero errors/diagnostics, exit 0. Logs:
build/tmp/ts09-dctr-green-debug.log,
build/tmp/ts09-dctr-release-build.log,
build/tmp/ts09-dctr-green-release.log. Debug C ABI/static/shared smoke passes.
The initial full RED run also had an unrelated File Dialog failure with
downstream Font Provider accounting failures; only the targeted generation
assertion constitutes defect evidence.

**Exact next TS-09 unit:** deterministic RED for Window.create racing
Display reconnect/disposal across capability admission, Registry begin,
native-handle allocation and DCTR publication. Validate lifetime pins,
rollback, native generations, and lock order without inventing new authority.
Real XCB/Wayland/Cocoa/Windows executor-loss and physical acceptance remain
OPEN. AD-11c native About gate remains independent.

**2026-10-15 TS-09d admitted failed recovery: existing Window progress and
external new-Window admission — FreeBSD Debug/Release GREEN; DCTR replay
OPEN.**

Current requirement is progress for already-admitted logical Window/Widget
owners while the Display executor is unavailable, not speculative creation of
new native Window instances without a Display. Window construction currently
needs the selected Display's actual creation-policy capabilities and its
generation-bearing Resource Pool handle, separate from Session Registry
identity. Simply bypassing the null guard would violate that ownership and
native replay contract. No cached backend capabilities, alternate handle
allocator, new queue, task or speculative headless Window publication were
introduced. A logically Running Session with no Display after failed reconnect
now reports `Guiyom.Session.Display_Unavailable` before Registry admission or
DCTR publication. Unsupported policy with a live Display remains a distinct
result; invalid Session lifetime still raises `Program_Error`. The existing C
boundary maps the new exception to `GUIYOM_STATUS_EXTERNAL_FAILURE` and
retains false `accepted_out` and a null Window slot, not OK/unsupported.

RED-first evidence: `build/tmp/ts09-next-red-debug.log` recorded the expected
`Tests.Session` assertion failure for old `Program_Error` classification. The
original Reference backend executor was actually terminated; a Session
recovery owner was admitted, the existing test-only Display startup hook
repeatedly rejected replacement, and the foreign host pumped real Session
processing opportunities. GREEN verifies 32 Skia text/layout measures, the
existing Window's hidden modality, logical Show/Hide and retirement, peer
Session Window construction, and explicit refusal of new native Window
construction in the failed Session without an internal-contract exception. A
test-only attempt to observe a null Display through the non-nullable
`get_display_for_test` accessor was corrected before final acceptance; it was
not a product defect.

Matching-source FreeBSD Debug and Release `rake test-build` pass. Isolated
native Xvfb `-noreset` full regressions for each profile pass **121/121
suites, 1,285 cases, 102,884/102,884 assertions, zero errors and diagnostics,
exit 0**. Evidence: `build/tmp/ts09-unavailable-final-debug.log`,
`build/tmp/ts09-unavailable-release.log` and
`build/tmp/ts09-unavailable-release-build.log`. Debug `rake verify-c-api-abi
c-smoke` passes for C static/shared link and execution; evidence
`build/tmp/ts09-unavailable-c-abi-smoke.log`. This C smoke verifies
ABI/linkage, not the particular runtime disconnected-Session status mapping,
which follows the reviewed existing generic exception mapping.

**Exact next unattended TS-09 unit:** use deterministic producer-capacity
pressure while an admitted failed reconnect has no command consumer, then
restore the Reference Display and prove bounded latest-state snapshot
publication, including that a retired Window is not resurrected by stale
identity/handle or a queued obsolete command. Separately gate simultaneous
Window creation and Display replacement with a lifetime/ownership RED test
before changing the existing capability-observation and handle-allocation
boundary. New Window creation without any Display remains outside the present
minimum contract absent an actual product requirement and sound handle
authority. Real XCB/Wayland/Cocoa/Windows executor-loss and physical
input/launcher acceptance remain OPEN; AD-11c native About gate is
independent.

**2026-10-15 TS-09d failed-reconnect Window construction RED — architectural
admission boundary OPEN.**

A scoped extension of the admitted-and-failed Reference recovery regression
tried to create and mutate a new Window in the failed Session, after the
recovery tick had attempted and failed Display startup. The FreeBSD Debug Xvfb
run reached Tests.Session and failed with Program_Error: Guiyom.Session:
Window construction is not admitted (build/tmp/ts09-test-debug-3.log). The
guard is in Session.try_begin_window_construction: it rejects when self.conn
is null and reads native window capabilities from that Display on the
successful path. The reconnect transaction first releases the old Display;
failed replacement can therefore leave a live Session without conn. This is a
genuine uncovered capability/admission boundary, not evidence that existing
Window logical mutation or Text Measure failed. The experimental failing
scenario was removed from the default test suite pending a contract-level
repair; committed Debug GREEN from the preceding checkpoint remains the
accepted baseline.

**Exact next structural decision:** define whether a live Session must admit
Window creation while a Display replacement is unavailable, and if yes where
owner-local validated native capability provenance and deferred native
publication live without a second authority or speculative queue. Trace the
Window factory, Window Registry construction/abort, native command publication
and DCTR recovery path before altering the guard. Add RED tests that separate
logical construction, retirement and later native snapshot replay, including
stale identity suppression and bounded saturation. Do not bypass the null
guard without solving those dependencies. Native platforms, Release, and full
post-repair acceptance remain OPEN.

**2026-10-15 TS-09d admitted-but-unavailable Reference recovery — FreeBSD
Debug GREEN; deeper pressure/replay still OPEN.**

A new Tests.Session regression crashes the real Reference executor, admits the
existing recovery task, and rejects replacement startup using the existing
test hook. The host-owned event queue is pumped explicitly; a recovery timer
enqueue alone cannot run the Session reconnect transaction. During failed
reconnect, 32 logical text/font-size mutations and Skia text measurements
complete, and an independent Session creates a Window. There are no production
or API changes. Initial RED was a test-oracle error (missing host queue
processing), not a proven production defect. FreeBSD Debug rake test-build and
isolated Xvfb -noreset full regression PASS: 121/121 suites, 1,285 cases,
102,879/102,879 assertions, zero errors/diagnostics, exit 0. Evidence:
build/tmp/ts09-test-debug-2.log.

**Exact next unattended TS-09 work:** test logical Window mutation and
retirement within the failed Session, bounded DCTR publication under absent
consumption, and latest-state reconciliation after successful replacement
without reviving retired Window identity. This fixture does not establish
actual native XCB/Wayland/Cocoa executor-loss or long-pressure acceptance.
Release profile remains unrun for this unit; AD-11c native About gate remains
independent.

**2026-10-15 TS-09e cross-host Linux source-identified native tests GREEN;
Display executor recovery work still OPEN.**

The [Text Editor checkpoint](text-editor.md#current-checkpoint) owns the
Linux native BiDi EOF test-oracle repair. GNOME Wayland/Xwayland and Xvfb,
each with fresh Debug and Release `ec168abc` Linux builds and the two
canonical **test-only** changes, passed all **121/121 suites** (GNOME
1,284 cases / 102,836 assertions; Xvfb 1,283 cases / 102,835 assertions).
The ninth right-arrow request was correctly refused by **both** Editor
owners at document EOF offset 14 while translated caret geometry and
affinity still agreed. The original ten-successful-moves assumption was
invalid for native-provider-specific visual BiDi stops. The separate
XCB EWMH skip-state atom-order test-oracle repair also passes GNOME.
No Guiyom production source, Clair/Cim dependency, or runtime recovery
semantics changed. The Linux canonical-hash test overlay was returned to
its clean `ec168abc` worktree, and both original binaries rebuilt.
Logs: `build/tmp/ts09-te-cross-20261015/` on authoritative FreeBSD.

FreeBSD Xvfb Debug/Release each pass **121 suites / 1,284 cases /
102,844 assertions**, plus seven per-profile XCB cleanup/API/consumer
gates. **Not accepted by these results:** longer-duration Linux drag
stress, actual Wayland/Cocoa/Windows user input, Cocoa source-current
binaries, or a real Display task loss while a recovery task is admitted
but cannot reconnect. **Exact next TS-09 work:** bound logical
Session/Window/Widget/Measure progress and DCTR publication under an
admitted-but-stuck Display recovery owner, then prove latest-state
reconciliation cannot revive retired Windows. AD-11c physical native
About acceptance remains a separately active gate.

**2026-10-15 TS-09e Linux GNOME/Xwayland versus Xvfb source-current regression — XCB test
oracle FIXED; native Text Editor gate OPEN.**

Canonical FreeBSD HEAD before this checkpoint: `543087df`. Linux `<linux-host-alias>` had a clean
`ec168abc` worktree; `git diff ec168abc..543087df` changes only two roadmaps and the extra
`Tests.Session` regression, so the first-party **production sources are identical**. Linux
`GUIYOM_BUILD_PROFILE=debug/release rake test-build` rebuilt new x86_64 binaries on
2026-10-15 with exit 0. A live active GNOME Wayland session runs the Xwayland display with valid
GUI user authorization; separate `xvfb-run -a` executions used the **same rebuilt Linux
binary** per profile. Initial rebuilt results (all returned test exit 1): Debug GNOME
**119/121 suites, 99,091/99,093 assertions**, Debug Xvfb **120/121, 98,840/98,841**;
Release GNOME **119/121, 98,813/98,815**, Release Xvfb **120/121, 99,155/99,156**. GNOME's
`Tests.Display_Xcb` alone consistently failed the parentless modal/auxiliary state-atom
preservation oracle, while that suite passed Xvfb. `Tests.Text_Editor` was the other failed
suite and its *individual case varied* across Debug/Release and GNOME/Xvfb; see the [Text Editor checkpoint](text-editor.md#current-checkpoint). Complete receipts on
canonical FreeBSD:
`build/tmp/ts09-linux-rebuild-20261015/{debug,release}-{gnome-wayland,xvfb}.log`.

**Proven XCB test-only defect and correction:**
`tests/guiyom/guiyom-display-xcb-tester.adb` incorrectly required the mapped window's
`_NET_WM_STATE` reply to have `value_len = 2` with skip-taskbar and skip-pager as the first
two atoms. A compliant WM can insert/reorder `_NET_WM_STATE_MODAL` and other atoms on a
mapped utility window. The corrected test observer checks both required atoms via the
**existing bounded `observer_atom_property_contains`** instead of assuming property
length/order; redundant special-purpose two-atom decoding is removed. Linux native GNOME
**RED -> GREEN for `Tests.Display_Xcb` on both Debug and Release**, using a
single-test-file temporary overlay, each full suite **120/121** with Text Editor the only
failure (**99,156/99,157 assertions**). Overlay logs:
`build/tmp/ts09-linux-rebuild-20261015/{debug,release}-gnome-xcb-oracle-probe.log`. Linux
`ec168abc` tracked source was byte-for-byte restored (SHA-256 `255fc110...`) in a `finally`
block, both ordinary Debug/Release binaries recompiled back to original sources (exit 0),
Git remained clean; no remote commits, branches or push. The test-only patch is applied
*only to the FreeBSD canonical worktree*. Production XCB behavior and EWMH policy were
**not changed**.

FreeBSD isolated Xvfb Debug and Release `rake test` each **121/121 suites, 1,284 cases,
102,844/102,844 assertions**, zero failures/errors/diagnostics;
`build/tmp/ts09-xcb-state-20261015/{debug,release}.log`. Each profile passes six maintained
gates: `verify-ada-sdk-interface`, `verify-theme-boundaries`, `verify-c-api-abi`,
`c-smoke`, `ada-shared-smoke`, `demo-build`, recorded under that same directory. This
closes the GNOME/Xwayland *XCB test false-negative*, **not** the failing Linux Text Editor
suite nor native Wayland acceptance, macOS source-current validation, Windows acceptance,
or TS-09 reconnect/command-pressure headless progress.

**Exact next action:** run bounded focused Linux Text Editor fault instrumentation for
native BiDi horizontal caret translation and pointer-drag repeat/selection, recording caret
offset/affinity, horizontal residual, published viewport generation, selection anchor/focus
and worker/admission/deadline state for the first failing step; repeat on same binary
against GNOME/Xwayland and Xvfb (Debug and Release) to separate timing from text metrics
before changing any production code. TS-09 Session progress with an *admitted but
unable-to-reconnect* recovery owner remains separately OPEN; do not conflate the XCB
test-oracle closure with executor-loss recovery acceptance. AD-11c real native UI remains
independently active.

**2026-10-15 TS-09e Linux `<linux-host-alias>` SSH Wayland GUI-session probe — CONNECTED; prebuilt native Debug regression 118/120, two assertion failures.**

FreeBSD Sonbal is the canonical Guiyom worktree/Git authority. Using the user-supplied SSH alias `<linux-host-alias>`, noninteractive SSH connected successfully to Linux (x86_64), using the configured desktop account, with its existing clean Guiyom repository at `ec168ab` (`main` ahead 18). Unlike the SSH shell (`XDG_SESSION_TYPE=tty`), `loginctl show-session <session-id>` verifies a **live active GNOME Wayland user session**: `Type=wayland`, `Active=yes`, `XDG_RUNTIME_DIR=<desktop-runtime-dir>`, Wayland socket `$XDG_RUNTIME_DIR/wayland-0`, D-Bus socket `$XDG_RUNTIME_DIR/bus` and the Xwayland display with its session-owned XAUTHORITY file. `gprbuild` and `rake` are installed on Linux. The existing Debug binary was built 2026-10-12 07:12 KST, before the Linux repo's 2026-10-14 `ec168ab` commit and earlier than the FreeBSD canonical changes: current-source identity **not proved**.

Under SSH with the actual session's `WAYLAND_DISPLAY=wayland-0`, `XDG_RUNTIME_DIR`, `XDG_SESSION_TYPE=wayland`, `DBUS_SESSION_BUS_ADDRESS`, `DISPLAY` and Xwayland authentication, the already-built `guiyom-unit-tests` ran natively to completion. It returned exit 1: **120 suites, 118 passed, 2 failed; 1,126 cases; 90,300/90,302 assertions passed; no other errors/diagnostics**. Failures: `Tests.Display_Xcb` case `XCB usable area and undecorated creation contract` (parentless modal hints preserve unrelated auxiliary state atoms), and `Tests.Text_Editor` case `Text_Editor native BiDi pointer geometry round-trips translation` (boundary/affinity must remain stable across horizontal translation). `Tests.Display_Wayland_Provider`, `Tests.Xcb_Clipboard`, and `Tests.Xcb_Key_Input_Contract` passed. The two failing cases' causes are **not yet attributed** to Xwayland, fonts, existing stale binaries, or source defects; no fix has been made. Original Linux log: `build/tmp/ssh-wayland-20261015/debug-tests.log`; a copy is preserved in canonical FreeBSD `build/tmp/ts09-ssh-wayland-20261015/debug-tests.log`. No tracked files, commits or branches on Linux were changed and no push performed.

**Exact next Linux Wayland gate:** reproduce these two assertions against a source-identified *fresh* Linux Debug/Release build without overwriting user changes, and compare GNOME/Xwayland versus isolated Xvfb to distinguish platform/window-manager behavior; separately run a true native Wayland acceptance fixture only after confirming its user-session prerequisites. Then rerun TS-09 crash/lifetime acceptance under that same verified source. This SSH execution is a real Linux GNOME Wayland desktop session running an existing native binary, but **not** proof of latest FreeBSD code acceptance, real mouse/keyboard interaction, or a clean Linux suite. macOS prebuilt Cocoa 103/103 Debug/Release acceptance remains a separate older-source record; AD-11c physical/native gating remains open.

**2026-10-15 TS-09e macOS Cocoa SSH native prebuilt regression — Debug/Release GREEN, source-current acceptance OPEN; Linux Wayland host unresolved.**

From the authoritative FreeBSD Sonbal workspace, SSH alias `<macos-host-alias>` connected under the configured desktop account to arm64 macOS 27.0.1 with a live `gui/<UID>` launchd GUI domain, WindowServer, loginwindow and Finder. Existing native Mach-O `guiyom-unit-tests` executables were run directly (not `rake test`, which would rebuild). The Debug and Release runs each exited 0 and passed **103/103 suites, 1,120 cases, 93,042/93,042 assertions, no failures/errors/diagnostics**. Explicit `Tests.Cocoa_Execution` (approximately 12 s), `Tests.About_Dialog`, `Tests.Session`, and `Tests.Window_Control_Races` are among the passing suites. Each test was invoked by SSH in its GUI-owning user account, without an interactive operator or source edits. Mac-host logs remain at `build/tmp/ssh-cocoa-20261015/{debug,release}-tests.log`, and copies on canonical FreeBSD are `build/tmp/ts09-ssh-cocoa-20261015/{debug,release}-tests.log`. This is **automatic native-process regression evidence**, not mouse/keyboard/desktop acceptance.

**Source identity limitation:** The Mac repository is clean at `dcb62cc` (`main`, `origin/main` ahead 2), unlike the canonical FreeBSD `b270e193` (ahead 24). The existing Mac binaries were last modified 2026-10-12 08:18/08:20 KST, before Mac's 08:23 KST commit `dcb62cc`; their exact source inclusion and the newer FreeBSD changes are therefore **not established**. No `gprbuild` is available on Mac's SSH PATH or standard Homebrew Cellar search, so this SSH pass did not compile current Mac or FreeBSD source. Neither machine's tracked worktree was changed for the native runs; no remote commit/branch/push or source synchronization occurred.

**Linux Wayland:** the user confirmed an active Linux Wayland desktop accessible by SSH, but the FreeBSD Sonbal SSH configuration currently declares only `<macos-host-alias>`; Mac's SSH config and known-host entries supplied no Linux destination. Without a grounded Linux hostname/IP plus remote login name, no Wayland SSH connection or native GUI/test process was attempted. Reachability and GUI session permission are distinct. Do not treat missing alias as lack of Linux or Wayland capability.

**Exact next cross-platform gate:** obtain the Linux SSH target (`user@host` or configured alias); use SSH to verify live Wayland user session (`XDG_RUNTIME_DIR`, `WAYLAND_DISPLAY`, compositor socket ownership), inspect the remote worktree state, then execute a version-identified native Wayland suite/acceptance fixture without changing the FreeBSD source authority. On Mac, make a source-current native test build available through an approved arm64 Ada toolchain/staged tree and rerun Cocoa, followed by real About launcher/resize UI acceptance. Keep AD-11c manual/native acceptance and non-Reference TS-09 executor-loss recovery gates OPEN until independently observed.

**2026-10-14 TS-09d bounded logical Window/Widget/Text Measure after genuine Reference executor loss — FreeBSD Debug/Release GREEN; deeper recovery/native gates OPEN.**

The new `Tests.Session` scenario `Reference dead Display preserves logical Window and Measure` starts two independent Runtime-backed Reference Sessions with their existing Skia Text Layout Factory. The first Session owns an existing Window and an attached Label and performs a positive real Text Layout/Measure while its Display executor is alive. It then terminates the **actual Reference backend task** using the previously verified test-only fatal entry (crash count 1, owner-local terminal `valid/pending`). At the next Session processing opportunity, a deliberately failed recovery-task allocation keeps the pending terminal generation unacknowledged and **no live recovery task**; this proves the subsequent work is performed without a replacement native executor.

During that dead-Display interval the same Window-owned Label performs 32 independent text mutations, numeric font-size changes, and positive Text Layout/Measure results. A new Window is logically created, its title read, and it is destroyed without a native consumer. A separate peer Session creates a Window and attached Label and completes its own real Text Layout/Measure. Both Sessions and their Window owners are cleaned up via existing public lifetimes. The resulting test passed **on its first execution**; no production bug was reproduced and no production source changes or alternative recovery framework were necessary.

FreeBSD isolated Xvfb Debug and Release full `rake test` each passed **121/121 suites, 1,284 cases, 102,844/102,844 assertions, 0 failures/errors/diagnostics**; receipts `build/tmp/ts09-headless/debug-first.log` and `release-test.log`. Debug/Release both pass the prior isolated `xcb-clair-cleanup-probe` and all six maintained SDK/Theme/ABI/consumer gates: `verify-ada-sdk-interface`, `verify-theme-boundaries`, `verify-c-api-abi`, `c-smoke`, `ada-shared-smoke`, `demo-build`; receipts `build/tmp/ts09-headless/<profile>-<gate>.log`. The old XCB native cleanup owner/fatal/startup and Factory unknown-release results still stand; this new test adds logical progress evidence only for the Reference worker and bounded non-recovery interval.

**Not proved / next precise TS-09d work:** after recovery task **admission**, exercise logical Window mutation/retirement and Skia text Measure while reconnect fails and while a generation is replaced; prove stale native snapshot/retired identity never reappears and bounded DCTR publication under missing consumer cannot stall logic. Distinguish the Reference no-replacement interval from native XCB task/connection loss, a Session initially built without any Display, real desktop input and long-pressure tests. Do not declare full headless API bootstrap or cross-backend TS-09 complete. FreeBSD Sonbal local repository remains the source/Git authority; Linux Wayland and macOS Cocoa are separate SSH validation targets; AD-11c remains the independent native About acceptance gate.

**2026-10-14 TS-09c XCB fatal/startup cleanup-pending owner + real Provider quarantine — FreeBSD Debug/Release GREEN.**

After the earlier native delete-failure RED/GREEN (commit 2cb30fd2), the isolated FreeBSD XCB/Clair fixture now admits actual post-startup owner Ada Program_Error **before cleanup**, and a separate Program_Error **after both native watches register but before startup acknowledgement**. Both are combined with a test-only `-Wl,--wrap=kevent` EIO at the real kqueue EV_DELETE boundary (not naturally generated OS EIO). The original exception and startup failure paths called Clair finalize unsuccessfully and then allowed task-local callback handler data to retire. Deterministic isolated probe RED: `--fatal` showed `NATIVE_DELETE_FAILURES=2`, `FINALIZE_OK=FALSE`, followed by `Failed retry must retain the original native callback owner`. The startup-failure branch shared that missing owner-retention contract; both are now GREEN.

Bounded correction: XCB `Backend_Task` retains its task body for stop-rendezvous retries when Clair finalization fails in either the outer Ada exception or the post-watch startup exception path. The pending Clair loop and callback storage stay on the original owner until finalization succeeds. A startup failure answers `started(False)` before accepting retry; a loop which never initialized and registered no sources can report completion without borrowing callbacks. The already-verified normal path is unchanged, and the test-only flag is one boolean on the XCB instance. No second manager, extra task, mutable production global or Clair dependency change was introduced. Ada requires the retrying `accept stop` statements directly in the task body; the duplicated exceptional loop is intentional.

Real Provider Factory classification: the isolated `--factory` mode acquires a genuine XCB Provider Owner, creates and starts an actual factory instance, injects three EIO native deletes, then calls `Guiyom.Display_Factory.prepare_instance_release` exactly once. It returns status OK with `Release_Outcome_Unknown`, shutdown_failure_count=1, the same live instance and provider instance count, and an unterminated task still owning callback data. Per the terminal-unknown Factory contract, storage is **not consumed or retried** by Factory; the isolated fixture exits its child process to reclaim quarantined native resources only in the test harness. This is distinct from the authorized direct-XCB same-owner retry.

Evidence on FreeBSD isolated Xvfb, identical source: Debug and Release full `rake test` each GREEN 121/121 suites, 1,283 cases, 102,837/102,837 assertions, no failures/errors/diagnostics. Both profiles pass `xcb-clair-cleanup-probe` all five cases (baseline retry, pending retry, outer fatal, startup fatal, Provider unknown), plus `verify-ada-sdk-interface`, `verify-theme-boundaries`, `verify-c-api-abi`, `c-smoke`, `ada-shared-smoke`, `demo-build`. Logs: `build/tmp/ts09-fatal-cleanup/<profile>-<task>.log`. Bounded pressure: 12 separate processes for each of five modes in each profile = **120/120 successful executions** under Xvfb, receipt `build/tmp/ts09-fatal-cleanup/repeat-probe.log`. The native fault interceptor is statically linked only into the isolated test executable, not the product Guiyom/Clair libraries.

**Remaining / exact next work:** headless logical Session/Window/Widget/Measure progress after a real Display execution loss remains OPEN. Probe persistence when native cleanup never succeeds over longer duration and resource pressure, including authorization/quarantine reporting; audit true asynchronous fatal and early-before-watch initialization failure ownership separately. Linux Wayland, macOS Cocoa and Windows native owner/teardown acceptance have not been run as part of this slice (FreeBSD local Git is canonical; remote hosts are test targets only). Resume with a bounded headless-progress-after-terminal-failure RED design/test without relaxing native cleanup ownership; the AD-11c native About gate is independently active.

**2026-10-14 TS-09c XCB owner-thread Clair cleanup-pending RED -> GREEN (FreeBSD Debug/Release accepted for bounded retry; cross-backend and fatal cleanup lanes OPEN).**

FreeBSD local Guiyom Git/worktree remains authoritative. A new isolated FreeBSD-only Rake target `xcb-clair-cleanup-probe` compiles `tests/cleanup_fixtures/kevent_delete_failure.c` into a **non-installable standalone test executable**, linking through `-Wl,--wrap=kevent`; it intercepts precisely the XCB command-watch descriptor's `EV_DELETE` *before* the kernel call, returning synthetic EIO. This is a deterministic **native syscall-boundary fault**, **not** a claim that the FreeBSD kernel spontaneously produced EIO. Neither Guiyom nor Clair production artifacts link the wrapper; the separate local Clair source tree remains untouched.

**RED evidence:** with one injected deletion failure, Clair's own finalize retried the still-owned watch successfully (native failures=1, retry successes=1, finalization OK). With two failed native deletion attempts, the real XCB owner observed `finalize` non-OK, no successful deletion, and a pending source. A strengthened third-failure test rejected the original XCB shutdown path because it did *not* preserve the original callback-owning task after failed stop (isolated child process exit 1; Sonbal observed `Failed retry must retain the original native callback owner`). The first error did not establish permission to destroy Clair's task-local borrowed callback context.

**GREEN implementation:** XCB `Backend_Task.cleanup_event_loop` preserves pending handles/flags and retries `Clair.Event_Loop.finalize` on the same owner after failed cleanup instead of clearing successful-cleanup bookkeeping. The Context now publishes an atomic native finalization receipt distinct from task termination. `Backend_Task.stop (safe_to_release)` returns `False` when cleanup remains pending and keeps that task alive to own its callback storage; `stop_backend_task` propagates a bounded failure **without freeing the task or continuing XCB connection teardown**, and a later shutdown retries on the same owner, freeing only after a successful finalization receipt. A duplicate start is rejected rather than overwriting existing task ownership. The existing Display Factory `shutdown_and_capture` source contract treats a thrown shutdown as unknown—not a prepared/consumed instance—but explicit Provider-native injected release acceptance was **not run**.

**Evidence:** the native Rake probe's one-failure and three-failure-then-retry modes pass on isolated Xvfb FreeBSD in **both Debug and Release** (logs `build/tmp/ts09-native-cleanup/{debug,release}-xcb-clair-cleanup-probe.log`). For three failures: first two fail the initial Clair remove/finalize, first stop retry also fails and retains the owner, and second stop retries successfully. Matching-source full `rake test` passes both profiles, **121/121 suites, 1,283 cases, 102,837/102,837 assertions, zero failures/errors/diagnostics**, receipts `build/tmp/ts09-native-cleanup/{debug,release}.log`. Six gates in each profile pass: `verify-ada-sdk-interface`, `verify-theme-boundaries`, `verify-c-api-abi`, `c-smoke`, `ada-shared-smoke`, `demo-build`, with per-profile logs in that directory.

**Remaining gates / exact next work:** inject the same native cleanup failure on the **outer Ada executor-exception and startup-failure** cleanup paths: those paths still need an explicit proof that a task with retained callback borrows cannot terminate and that owner quiescence is preserved under arbitrary exception. Add a bounded real Provider Factory release-preparation test demonstrating `Release_Outcome_Unknown` and unchanged storage on failed native shutdown; distinguish that single-attempt factory quarantine from the explicit same-owner direct-backend retry. Then exercise multiple pressure cycles and native Linux Wayland / Cocoa / Windows platform-specific teardown checks separately. This test does not certify callbacks under arbitrary runtime crashes, headless Session Widget progress, or non-FreeBSD support. AD-11c remains independent top-level native acceptance priority.

**2026-10-14 TS-09c XCB non-OK Event_Loop.run RED -> GREEN — FreeBSD Debug/Release passed; native cleanup-pending still OPEN.**

On the canonical FreeBSD worktree, a per-XCB-Display test-only atomic request is consumed by the existing command wakeup callback, which returns `Clair.Status.CALLBACK_FAILED` to the *actual* Clair loop without throwing an Ada task exception. The backend's post-`run` observation flag is set only after a non-OK return. The two-assertion regression distinguishes that return (crash count stays zero) from the separate sticky terminal `valid/pending/code=3` publication. Under isolated Xvfb, the first and then the narrowed tests were **RED**, because `run` returned non-OK but no terminal generation existed: `build/tmp/ts09-xcb-run-status/red.log` and `red-isolated.log`. The minimal production correction calls the existing `publish_terminal_failure (ctx, 3)` before marking error observed; no parallel manager or new queue. Fixed-source FreeBSD Debug and Release full suites **both GREEN**: 121/121 suites, 1,283 cases, 102,837/102,837 assertions, zero failures/errors/diagnostics; logs `build/tmp/ts09-xcb-run-status/{debug,release}-green.log`. Warning-as-error Debug `rake test-build` and all six maintained Debug/Release SDK, Theme, ABI, C smoke, Ada shared smoke, Demo gates passed with per-profile receipts in that directory.

Clair source authority provides non-installable `Clair.Event_Loop.Testing.inject_cleanup_pending` and `query_resource_snapshot` (`../clair/tests/clair-event_loop-testing.*`). `inject_cleanup_pending` transitions Clair's real logical source-list state; it does **not** itself force a native `remove` or `finalize` syscall failure. It is not part of Guiyom's production Clair interface. A successful retry after this injection is not proof of safety under a retained native callback borrow. Thus XCB `cleanup_event_loop` still clears watch/loop flags on actual cleanup failure and retains the unresolved task-local callback lifetime hazard; **no cleanup-pending RED/GREEN was executed or claimed**.

SSH target status: FreeBSD remains the sole code/Git authority. Read-only SSH to `<macos-host-alias>` confirmed Darwin, a GUI launchd domain and Guiyom/Clair checkout/build directories, but `gprbuild` was not in its SSH PATH. No Cocoa runtime tests were run. The Linux Wayland SSH alias/session is not yet identified and no Linux native acceptance run occurred.

**Exact next work:** build a *non-installable* Clair owner-thread cleanup-failure fixture that can preserve and report an actual failed removal/finalize status, retry handle and native callback borrow; admit it into XCB only when the production library dependency boundary remains intact. Then run XCB cleanup-pending RED against retained callback storage and exact Provider release/quarantine classification before changing teardown ownership. Other backend native and headless Widget progress gates remain OPEN; AD-11c retains its separate native priority.

**2026-10-14 TS-09c cleanup-pending ownership checkpoint: OPEN.**

FreeBSD Sonbal local worktree/Git is authoritative. Linux Wayland and macOS are independent SSH-reachable native validation targets, not source authorities; desktop-session accessibility remains to be verified.

Clair Event Loop normative contract requires caller callback/context borrows and owner thread to remain alive until removal or finalization succeeds. XCB Backend_Task cleanup_event_loop currently clears watch and loop flags even when Clair remove/finalize returns non-OK; callback handlers, handles, and context are task-local. A mock non-OK status after actual successful cleanup would be an invalid fault test. The existing Shutdown_Tester covers present barriers, not this Clair callback/source lifetime gate. There is not yet a verified real cleanup-failure seam, so no cleanup-pending RED/GREEN or safe native release classification can be claimed.

Next: obtain Clair-side deterministic remove/finalize cleanup failure with actual pending handle and retry semantics on the owner thread. Only then build XCB RED asserting callback storage retention, actual native release outcome, and bounded retry/quarantine, without creating a second manager. Keep the callback data pinned until successful finalization. Verify remote Wayland/macOS GUI-session availability independently of SSH connectivity. No source code or native test executed for this slice.

**2026-10-14 TS-09c XCB owner-task exception RED -> GREEN — FreeBSD Debug/Release completed, Clair cleanup failure gate OPEN.**

A bounded per-Display atomic `executor_fatal_requested_for_test` flag in the native XCB Context, exposed only by the existing `Guiyom.Display.XCB.Tester`, admits a fault via the *existing* XCB control-channel wakeup. The real owner callback quits its `Clair.Event_Loop`, then the actual `Backend_Task` executes the existing cleanup and throws an injected Program_Error **outside** the callback exception handler. This exercises the backend task's outer exception boundary rather than the healthy command-execution-failure publication path. No new owner, queue, global or SDK entry was added. The owner-local test entry has a bounded termination observer. Normal cleanup is attempted before the exception; this test does **not** inject remove/finalize failure or establish native callback-borrow lifetime under `Cleanup_Pending`.

**RED:** Under FreeBSD Xvfb, the new `Tests.Display_Xcb` scenario captured a real `Backend_Task Crash: raised PROGRAM_ERROR : injected XCB backend owner fatal`, with `get_backend_crash_count` advancing but the sticky terminal failure snapshot missing. Evidence `build/tmp/ts09-xcb/red.log` (Display_Xcb FAIL, test abort expected). The first nominal GREEN run was also RED because the exception handler publication edit had not actually been applied; evidence `build/tmp/ts09-xcb/debug-green.log` and a subsequent source inspection. **Repair:** both startup and outer XCB backend-task exception handlers now call the existing `publish_terminal_failure(ctx, 2)` following their crash accounting. This helper stores `valid/pending/generation` first and only then signals Session's queue. No new path treats abnormal task termination as proof of cleanup. The task-only scenario then passed. Matching-source FreeBSD isolated Xvfb Debug and Release `rake test` each passed **121/121 suites, 1,282 cases, 102,835/102,835 assertions, zero failures/errors/diagnostics, exit 0**. Logs `build/tmp/ts09-xcb/{debug,release}-retake.log`. The six maintained Debug and Release gates each passed (`verify-ada-sdk-interface`, `verify-theme-boundaries`, `verify-c-api-abi`, `c-smoke`, `ada-shared-smoke`, `demo-build`) with receipts `build/tmp/ts09-xcb/<profile>-<gate>.log`.

**Unresolved:** this passing outer-task-exception lane is **not** a RED/GREEN for non-OK `Clair.Event_Loop.run`, failed `remove/finalize`, retained source handles, native callback quiescence, or recovered Session logical UI state while XCB is dead. XCB `cleanup_event_loop` still drops `watch_*_added/loop_initialized` flags on failure and its `stop_backend_task` unconditionally frees the task after caught exceptions. Therefore cleanup-pending borrower safety remains a high-priority follow-up. Do not infer XCB native cleanup safety or call TS-09 complete. Windows/Cocoa/Wayland/DRM operator acceptance remains separately open.

**Exact next TS-09c action:** inject one Clair Event Loop remove/finalize non-OK cleanup outcome *on the real XCB owner task*, capture the status/cleanup-pending source identity before owner task stack storage retires, and assert the Provider release is retained/unknown unless callback borrows are demonstrably quiescent. Add non-OK Event_Loop.run publication regression separately; do not repair by blindly freeing handles or adding a second manager. AD-11c remains the top-level native acceptance priority.

**2026-10-14 TS-09c XCB owner-fatal probe admission checkpoint — RED implementation not yet run.**

Confirmed in local source that XCB's `Backend_Task` constructs `local_loop`, `watch_xcb`, `watch_cmd`, `task_data`, and callback handler records as *task-local* objects at `src/guiyom/display/xcb/guiyom-display-xcb.adb:4500-4512`, registers both callbacks in the owner's startup path at `:4570-4614`, and calls `Clair.Event_Loop.run` at `:4630-4638`. An unexpected non-OK `run` return currently only logs; both startup and outer exception handlers count crashes without invoking the already-existing `publish_terminal_failure` (`:2956-2974`). In turn that helper first records the sticky generation and only then tries the Event Queue signal. The source-level terminal-publication omission is reproducible *in principle* but has not yet been demonstrated by a controlled XCB task-owner crash.

**Critical seam distinction:** calling Ada `abort` on the XCB task or merely returning `CALLBACK_FAILED` from its `on_io` adapter (`:4471-4498`) would not demonstrate an unexpected Ada exception across the backend outer handler: the adapter catches exceptions and maps them to a status code. A credible RED injection must be executed by the actual XCB backend owner *after* startup and must independently report (1) status/exception exit, (2) crash counter, (3) sticky terminal valid/pending/generation, (4) Event Loop remove/finalize return and handle cleanup-pending identity, and (5) whether task-local callback storage and native XCB connection are still borrowed. `stop_backend_task:4994-5016` currently suppresses stop failures and consumes the task object even after an abnormal exit; this must not be treated as proof that failed Clair cleanup released callback borrows.

**Admission refinement:** `on_command_event` (`xcb.adb:4383-4425`) catches its own exceptions, while `process_control_queue:2976-3004` already publishes terminal failure for *command execution failures*. A test that merely injects a failing command would therefore exercise this existing healthy failure path, **not** the missing owner-task outer-fatal path. The RED seam must instead make `Clair.Event_Loop.run` return non-OK after post-startup callback execution or explicitly admit an owner-task fatal outside that callback catch, and it must expose the real Clair return/cleanup outcome.

**Smallest next execution scope:** admit a test-only owner-task fault through the existing XCB control-channel wakeup and owner callback (rather than a new task or global manager). Keep the fault opt-in and instance-local, use the existing `Display.XCB.Tester` boundary, measure the exact terminal generation and cleanup outcome *before* native Provider shutdown, and keep all faulted native resources quarantined if cleanup cannot be proved. First reproduce RED and record its exit/teardown evidence; only then connect failure publication through the existing backend helper and validate Debug/Release. Do not implement speculative native teardown shortcuts, swallow a cleanup-pending handle, or mark XCB GREEN based on the Reference fixture. Until that seam is safe, no production source edits are justified. Next step: inspect the existing on-command callback and per-instance probe synchronization to choose a non-racy owner task fault admission and bounded teardown ownership before editing.

This checkpoint is source-only; no new test execution, XCB crash injection, native acceptance, or production repair is claimed. The previous Reference RED/GREEN and 121-suite full validation remain valid only for their committed source state.
**2026-10-14 TS-09c Reference unexpected-executor-exit RED -> GREEN (native backends OPEN).**

The test-only `Guiyom.Display.Reference_Provider.Backend_Task` now exposes one explicit `crash_for_test` entry which raises `Program_Error` from the live backend task after successful startup; `crash_backend_for_test` waits with a bounded 1,000 x 1 ms termination check. `Tests.Session` initializes a genuine Reference Runtime/Session, kills the actual executor through that entry, independently asserts `get_backend_crash_count = 1` and the Display's `valid/pending` sticky terminal failure, and finalizes all existing owners. Initial matching-source Debug Xvfb run was **RED** in `build/tmp/ts09-executor/red.log`: backend worker counted the crash without publishing a terminal generation. The existing Reference task exception handler now uses production `Guiyom.Display.record_terminal_failure` after crash accounting, with no new manager, queue or global state. Reference `shutdown_backend` skips the `stop` entry on an already terminated task, still waits for termination and frees only its own test-task storage. This does not imply that a crashed XCB/Windows task can safely free native callbacks or resources.

Warning-as-error Debug `rake test-build` passed. Fixed-source Xvfb Debug and Release full `rake test` each pass **121/121 suites, 1,281 cases, 102,834/102,834 assertions, zero failures/errors/diagnostics, exit 0**. Evidence `build/tmp/ts09-executor/{debug,release}-green.log`. Both profiles pass all six maintained gates (`verify-ada-sdk-interface`, `verify-theme-boundaries`, `verify-c-api-abi`, `c-smoke`, `ada-shared-smoke`, `demo-build`), with separate receipts under `build/tmp/ts09-executor/{debug,release}-<gate>.log`. No production `src/` files or SDK API changed; the Reference Provider is a `tests/` fixture.

**Exact next TS-09c resume:** deterministic XCB real owner-task fatal after successful startup and native Event Loop cleanup-pending failure probe. Assert sticky terminal generation and native callback/borrow lifetime separately before proposing any XCB fix. Windows' already-terminated shutdown and native callback release require their own non-FreeBSD acceptance. Do not mark TS-09 terminal recovery, logical Widget progress under a dead executor, or physical platform acceptance complete. AD-11c remains the independent top-level native gate.

**2026-10-14 TS-09c Session recovery owner admission regression — FreeBSD Debug/Release GREEN (executor-death RED still open).**

Added `Tests.Session` scenario using only existing Reference Runtime fixture and `Session.Tester.fail_next_display_recovery_task_allocation/start`. After recording a terminal failure on a live Reference Display, a Session processing opportunity with forced allocation failure preserves the exact `valid/pending/generation` snapshot and does not start recovery; forced task-start failure does likewise. A later unforced opportunity admits exactly one recovery task. This tests acknowledgement ordering across both existing admission failures, not native backend crash publication, dropped queue notification or native cleanup quarantine. No production code/API altered.

Matching FreeBSD isolated-Xvfb Debug and Release `rake test` both pass 121/121 suites, 1,280 cases, 102,833/102,833 assertions, zero failures/errors/diagnostics, exit 0. Debug warning-as-error `rake test-build` passed; six gates per profile pass: `verify-ada-sdk-interface`, `verify-theme-boundaries`, `verify-c-api-abi`, `c-smoke`, `ada-shared-smoke`, `demo-build`. Evidence: `build/tmp/ts09-owner/{debug,release}.log` and per-profile gate logs.

**Exact next TS-09c action:** controlled Reference backend unexpected-executor-exit RED which asserts owner-local crash counter **and** sticky terminal generation independently, preserving task/native cleanup authority; later XCB native Event Loop cleanup-pending RED. Do not interpret healthy Reference recovery as production backend acceptance or mark TS-09 complete. AD-11c priority unchanged.

**2026-10-14 TS-09c first bounded regression — Display terminal generation invariant (partial; backend executor-loss RED still OPEN).**

Added a focused Tests.Display_Present_Slot scenario against production Guiyom.Display.Terminal_Failure_Control with two distinct Display-derived test owners. It checks the initially empty snapshot, first pending generation, duplicate suppression, rejection of stale acknowledgement, exact acknowledgement preserving history, next-generation increment, and unaffected peer Display. This proves only owner-local sticky failure-control behavior. It does not reproduce backend executor death, demonstrate Session recovery owner admission, inject a lost queue notification, test cleanup-pending native callbacks, or prove logical progress with a dead executor. No production source or new API changed.

FreeBSD warning-as-error Debug test-build and matching Debug/Release isolated Xvfb full rake test both passed: 121/121 suites, 1,279 cases, 102,829/102,829 assertions, zero errors/failures/diagnostics, exit 0 in each profile. Both profiles pass verify-ada-sdk-interface, verify-theme-boundaries, verify-c-api-abi, c-smoke, ada-shared-smoke and demo-build. Logs: build/tmp/ts09/{debug,release}.log and per-profile gate logs.

**Exact next resume:** use existing Session.Tester recovery-task allocation/start failure seams for acknowledgement-after-owner admission. Only after separate narrow authorization add a Reference or XCB unexpected-executor-exit RED seam that can measure native callback quarantine. TS-09c is not complete; TS-09b's minimum design remains the authority.

**2026-10-14 TS-09b bounded isolation design (design approved by next-work request; TS-09c implementation still separate).**

This pass advances the **TS-09b design only**, not backend code/injection. Existing `Guiyom.Display.record_terminal_failure` is the single durable failure owner, whereas XCB `publish_terminal_failure` (`xcb.adb:2956-2974`) and Windows `publish_terminal_failure` (`windows.adb:2508-2526`) already use queue signaling only after recording. The exceptional backend-task paths (`xcb.adb:4615-4624,4649-4658`, `windows.adb:2673-2676`) are the minimal points needing a RED proof: backend crash accounting must not be mistaken for terminal-generation publication. No new fault manager, thread, queue or recovery task is required.

**Minimal state transition proposal:** (1) the owning Display records exactly one sticky valid/pending terminal generation for an unexpected executor exit after initialization, separately from native-cleanup status; queue-signal failure must not revoke that generation; (2) the Session `observe_display_terminal_failure` (`session.adb:5555-5588`) admits its existing recovery task before acknowledging the observed exact generation, preserving pending when task allocation/start fails; (3) the existing `process_recovery_tick` (`:5590+`) attempts `stop_renderer_for_display_replacement`, `release_display_for_reconnect`, `create_display`, and `start_renderer_for_display` (`:3254-3263`). A terminated executor is **not** evidence of successful native teardown. Only `Release_Prepared` with an actual consumed Provider instance authorizes replacement; retryable retained state stays owned, unknown ownership stays quarantined. (4) ordinary LCBS Widget mutation/measure has no synchronous obligation to wait for native replacement; native commands may report unavailable or bounded backpressure, never forged success. This is a proposed minimal implementation proof obligation, not demonstrated end-to-end behavior.

**RED test acceptance matrix (subtasks retain separate ownership):** A. After startup, inject one executor-owner fatal in a controlled Reference test seam, then later in XCB and Windows native seams. Assert `get_backend_crash_count`, terminal `valid/pending/generation`, and one Session recovery task admission independently; failed queue notification and a full control channel cannot erase the sticky generation. B. Force existing `fail_next_display_recovery_task_allocation/start` Session tester seams (`tests/guiyom/guiyom-session-tester.ads:59-61`) and assert acknowledgement does not precede ownership admission, then accept on a bounded later processing opportunity. C. Arrange a terminated task before shutdown and inject removal/finalize cleanup failure; record returned Clair cleanup-pending source handle and held callback/context borrow, then verify Factory `Storage_Retained` versus `Storage_Outcome_Unknown` without wrong-owner release or free. XCB's task-local Event_Loop cleanup (`xcb.adb:4500-4554`) currently clears flags on non-OK, so source lifetime must remain alive until retry or be quarantined—never cleared merely because callback dispatch stopped. D. In two separately initialized Sessions, bound LCBS mutations, Scroll_Area Measure, real Text Layout Measure, logical Window retirement and unaffected peer progress while executor A is dead; track bounded time, exact generation and latest Window snapshot on restored Display. A healthy Reference probe cannot substitute for XCB/Windows/Cocoa native acceptance.

**Scope and no-overdesign decision:** implement only backend-owner terminal publication where RED reproduces the lost-generation case and existing owner-local source-retirement accounting where RED reproduces a live cleanup obligation. Reuse `Session.Tester` allocation/start and saturation helpers and `Display.XCB.Tester` crash/diagnostic probes; add only narrowly scoped backend fault hooks if an existing seam cannot reach the needed path. Do **not** change Provider/Session APIs speculatively, fabricate headless bootstrap, introduce a shared callback manager, force task abort, or mark a quarantined Display healthy. Cocoa's main-thread `glue_detach` and Wayland's retained event-loop handles remain independent backend acceptance lanes. New fault injection/production implementation is **TS-09c and must be separately approved**.

**Exact next work:** TS-09c RED-first implementation authorization for the smallest Reference+Session generation/owner-admission test, followed by one backend-native executor termination and Clair cleanup-pending source probe; only then decide on code repair, full Debug/Release and platform-native gates. No runtime commands/tests were run in this design-only pass.

**2026-10-14 TS-09a Clair owner-contract evidence — confirmed specification, native failure reproduction still OPEN.**

Read the separate **local Clair source-authority** repository at `../clair` in a read-only Sonbal workspace, obeying its `AGENTS.md`, `README.md`, `docs/README.md`, and `docs/architecture/event-loop.md`. No Guiyom `third-party/` content and no mutable Clair artifacts were traversed. Clair's **normative** Event Loop contract says: (1) callback code and user-context storage are caller-owned and borrowed until a source lifetime and any active callback invocation have ended; (2) accepted logical removal forbids *new* callback entries, but native cleanup failure preserves reachable cleanup state plus a retryable source handle, consumed only by successful removal or successful context finalization; (3) `Cleanup_Pending` on failed `finalize` must not permit unloading/freeing callback code or caller storage still referenced by retained state; (4) source `remove` and context `finalize` are owner-thread operations; (5) an in-progress callback can outlive its accepted logical removal until the invocation returns. These requirements distinguish callback *non-dispatchability* from physical lifetime and successful teardown.

**Concrete Guiyom implication:** `src/guiyom/display/xcb/guiyom-display-xcb.adb:4514-4554` logs unsuccessful `Clair.Event_Loop.remove` or `finalize` but clears `watch_cmd_added`, `watch_xcb_added`, and `loop_initialized` regardless, suppressing exceptions. Its Event Loop and callback handler records are task-local (`:4500-4512`). When Clair returns a cleanup-pending handle or failed context finalize, the XCB path can lose its own cleanup bookkeeping before exiting the owner task. **This is a source-level contract mismatch candidate**, not a demonstrated callback UAF or a test-proven release defect: whether the particular non-OK return retained any native subscription must be observed. Wayland's `cleanup_loop` (`wayland.adb:3185-3223`) deliberately retains source handles on unsuccessful finalize and is a useful ownership comparator, not an automatic patch template.

**Minimum TS-09b RED admission, pending explicit authorization:** run a deterministic owner-thread Clair remove/finalize cleanup-failure case that reports returned status, original handle validity/retryability, `Cleanup_Pending`, whether an already-active callback completed, and whether caller storage must remain pinned. Then bind that precise outcome to XCB's callback-bearing cleanup branch; assert no task-local callback/context storage is retired until the last pending source is consumed by a successful retry/finalize. Independently check terminal-failure generation admission and native release outcome, without pretending a cleanup failure is recoverable success. Do not invent failure hooks or implement repair until scope is approved. A successful native removal is not the interesting case; the measurable target is cleanup-pending ownership under injected failure.

**Exact next status:** TS-09a normative dependency contract **confirmed**. Evidence is the read-only local Clair `docs/architecture/event-loop.md` Source Identity/Ownership and Finalization sections, plus Guiyom source paths above; no new runtime tests were run. TS-09b design and TS-09c instrumentation/repair remain deferred without explicit approval. The overall AD-11c native acceptance gate remains top-level and unchanged.

**2026-10-14 TS-09a fourth contract pass — Cocoa native detach and Clair contract visibility (research-only).**

Cocoa native glue `src/guiyom/display/cocoa/guiyom-display-cocoa-native.m:35-49,56-121` confirms `guiyom_cocoa_invoke` executes the lifecycle callback directly on AppKit main thread or by synchronous `dispatch_sync` to that queue; `service_display` holds an attachment whose `owner` and service callback are borrowed, and `guiyom_cocoa_detach` requires main thread and non-null attachment, invalidates its CFRunLoop source and CFFileDescriptor, releases both CF objects, and frees the attachment. Ada `detach` (`guiyom-display-cocoa.adb:1189-1219`) rejects re-entrance when `servicing`, clears the Ada attachment pointer only after glue returns success, then releases retained key events and finalizes common Display shutdown. This gives a concrete *main-thread-serialized normal path* and prevents returning success early on a rejected glue call. A native fault-injection run is still required to establish every callback-borrow quiescence case; host main-loop starvation can also stall the synchronous lifecycle call and is a separate liveness domain.

For Clair, the Guiyom normative `docs/architecture/runtime-model.md` and `docs/build-system.md` specify a borrowed `Clair.Event_Loop` source callback/context integration and registration/unregistration order for the separate Session adapter. These documents **do not** prove whether a failed `Clair.Event_Loop.remove` or `finalize` retains a callable source or an inaccessible-but-live source, nor that XCB's task-local stack callback storage is safe after a failed remove. The immediately testable XCB suspect remains `xcb.adb:4514-4554`: it clears `watch_xcb_added`, `watch_cmd_added` and `loop_initialized` even after non-OK removal/finalize, whereas Wayland retains handles on failed finalize (`wayland.adb:3185-3223`). Do not translate that difference into a confirmed use-after-free without examining Clair's owner implementation and running a failure probe. Third-party dependency code is outside the authorized repository search scope; no Clair dependency source was inspected.

**Bounded test admission recommendation (NOT implementation approval):** first obtain an authoritative Clair Event_Loop remove/finalize result/lifetime statement from its owner; inject a non-OK removal where XCB's callback contexts are stack-local and assert whether callback invocation remains possible after task exit. Independently inject Cocoa main-thread detach rejection and completion while one callback is in service; require attachment pointer retained on failure and key-event release/common shutdown only on successful detach. Record timeout/host-pump availability as a separate condition; do not force thread abort. Then combine with durable terminal generation admission and an unaffected peer Session logical-progress oracle. No new polling, global control state or production code is justified by this source audit.

**Exact next step:** TS-09a dependency contract evidence for Clair and bounded desktop/host callback fault-injection prerequisites; until explicitly authorized, TS-09b remains deferred and TS-09c RED fixture/repair remains not authorized. The existing AD-11c priority is unchanged. No runtime validation was performed in this documentation-only pass.

**2026-10-14 TS-09a third boundary audit — XCB/Wayland event-source cleanup and Cocoa host callback release (research only).**

Concrete source findings, with failures **not** yet injected:
- XCB `Backend_Task.cleanup_event_loop` (`src/guiyom/display/xcb/guiyom-display-xcb.adb:4514-4554`) attempts command-watch removal, XCB-watch removal and `Clair.Event_Loop.finalize`; on non-OK results it logs but clears `watch_*_added` and `loop_initialized` anyway. Its catch-all also suppresses exceptions. Since callback handler records are task-local (`:4500-4512`), a failed source removal/finalize is a **potential** retained callback/context lifetime violation; whether Clair retains/invalidates the callback must be proved independently. `shutdown_backend:6260-6278` stops/frees the backend task, then destroys pending native event, clipboard/XKB and disconnects XCB. Task termination alone does not prove removal success.
- Wayland `Backend_Task.cleanup_loop` (`src/guiyom/display/wayland/guiyom-display-wayland.adb:3185-3223`) instead calls `Clair.Event_Loop.finalize`, reports errors, and **only** clears source handles/generations on success. Its post-loop cleanup (`:3225-3235`) waits until loop source authority is gone before aborting clipboard pipe transfers or severing the connection. `shutdown_backend:3753-3891` requires a successful stop/cleanup result before `free_task`, then destroys native protocol resources; wakeup cleanup error is reported after independent native cleanup, keeping that owner-local failure retryable. This is not evidence that an unexpectedly terminated backend is recoverable, only a more explicit cleanup boundary.
- Cocoa `service` (`src/guiyom/display/cocoa/guiyom-display-cocoa.adb:1124-1150`) sets `servicing` while consuming bounded DCTR work on AppKit main-thread callbacks, and calls existing `fail_execution` on exceptions. `attach:1152-1187` registers `service'access` with the native attachment; `detach:1189-1219` refuses detach while servicing, requires successful native `glue_detach` before nulling the attachment, frees retained key events, then calls `finalize_common_shutdown`. The native glue detach success must prove all callback borrows have quiesced; a failed detach is NOT proof of completion. `invoke_lifecycle:1221-1237` preserves the callback's original exception.

**Smallest deterministic RED probes proposed after authorization:** (1) XCB inject a non-OK `remove` or `finalize` outcome for the task-local callback-bearing Event_Loop; assert source lifetime/ownership is retained or provably quiesced before task-local handlers disappear and before XCB connection disposal, with sticky terminal generation recorded on fatal. (2) Wayland inject `Clair.Event_Loop.finalize` failure, then wakeup-finalize failure independently; assert no premature backend deallocation on loop failure and correct owner-local wakeup retention/diagnostic on the latter. (3) Cocoa inject `glue_detach` rejection while a service callback is admitted; verify no attachment pointer clearing, no retained input-key release, and no common shutdown completion; successful subsequent detach must have a concrete callback-quiescence receipt. No new global manager, worker, polling owner or parallel queue is proposed.

**Logical-progress oracle (not run):** start two independently initialized Reference Runtime Sessions with live Window roots. For affected A, pause/terminate only the Display executor *after startup*; via a separately bounded task perform Widget state mutation and `Scroll_Area.measure/arrange` plus real Font/Text Layout construction and Measure. Also complete one peer Session B mutation/Measure and independent finalize. Each operation must return within a deadline with exact logical content/geometry and error classification, without waiting for native Display acknowledgement. Native-only calls must report unavailable, not fictitious success. Confirm that A's terminal `valid/pending/generation` is durable even under a dropped queue signal, is acknowledged only after the Session's exact recovery owner is admitted, and that Factory release outcomes remain consumed/retryable/unknown as actually observed. A Reference-only success is NOT proof of production XCB/Wayland/Cocoa native behavior. The existing Session initialization still depends on Display; headless bootstrap is a separate decision, not implemented.

**TS-09a stop boundary:** source evidence now narrows all three requested callback cleanup sites. TS-09b design and TS-09c injection/implementation remain **not authorized**. Exact next work is an explicit authorization decision on the bounded failure-injection fixtures; if still research-only, trace Clair Event_Loop `remove/finalize` callback lifetime contract and Cocoa native glue detach completion semantics before choosing a production change. Do not claim a defect reproduces, an executor-loss regression passes, or logical independence is proven without the corresponding run. AD-11c portfolio native priority and XFS-04 deferral are unchanged.

**2026-10-14 TS-09a second ownership pass — research only; implementation remains unapproved.**

The current Session reconnect path is `stop_renderer_for_display_replacement` -> `release_display_for_reconnect` -> `create_display` -> `start_renderer_for_display` (`src/guiyom/session/guiyom-session.adb:3254-3263`). Release is a two-stage owner transaction: `prepare_display_release:2507-2570` calls `conn.shutdown`, then the Provider Factory's `prepare_instance_release`. Only `Release_Prepared` permits `release_prepared_display_storage:2572-2612`. `Storage_Retained` is retryable; unknown outcomes quarantine through `release_display_storage:2633-2677`, not as a safe reusable Display. The Factory shutdown preparation (`src/guiyom/providers/guiyom-display_factory.adb:10-59`) attempts shutdown once and does not establish success from a thrown exception. This prevents unsafe duplicate release but also means an executor crash can block replacement if its native owner remains ambiguous.

**Backend ownership distinctions (source-based, not native failure execution):**
- Windows: `stop_backend_task:2716-2737` refuses an already-terminated task with `Program_Error`. The Provider storage release calls `free_display_instance` only after successful preparation (`windows.adb:2435-2489`). *Crash observed, native storage/borrow uncertain => unknown/quarantine*, not an automatic successful stop.
- XCB: `stop_backend_task:4994-5016` skips rendezvous when the task is already terminated, suppresses stop exceptions, and frees its task object. `shutdown_backend:6260-6278` then retires pending event/XKB/clipboard/connection state. This is a different strategy, but swallowed stop exceptions are not proof that a native callback has completed; classify the retained pending-event and Event_Loop callback lifetime separately before treating the stop as safe.
- Wayland: `shutdown_backend:3720+` owns an extended cleanup transaction: either already-quiescent rendezvous or shutdown wakeup, followed by backend-loop/native ownership cleanup. Failure of a wakeup is recorded as teardown failure and terminal signal; do not treat it as safe storage consumption. A stopped task and a stopped Wayland callback/source are distinct facts.
- DRM: `shutdown_backend:1141-1183` waits/frees its task, then calls native cleanup and reconciles scanout reservations. An injected partial shutdown failure occurs before native cleanup and needs existing failure accounting; a completed task alone is not equivalent to completed native cleanup.
- Cocoa: `shutdown_backend:1244-1251` delegates detach through `invoke_lifecycle` on the AppKit/host execution boundary instead of assuming a separate backend task; `fail_execution:438-465` is the independently identified sticky terminal route. Main-thread callback borrows must be quiesced by lifecycle detach before storage reclamation.
- All five Provider implementations separately report `Storage_Retained`, `Storage_Outcome_Unknown`, or `Storage_Consumed` through their existing instance-release contract. Consumed applies only after the Provider's actual `free_display_instance` succeeds; it must not be inferred from counter increments or task termination.

**Logical independence: qualified source finding.** Ordinary Widget local arrange/measure paths, including `Widget` and `Scroll_Area`, do not directly call the Session Display connection, consistent with the documented LCBS separation. Session native identity callback (`session.adb:2693-2712`) explicitly borrows only the matching live Display instance and requires callback quiescence before replacing storage. This source audit does **not** prove every Font/Text Layout initialization or high-level Window operation works while Display executor is stopped; Session initialization still creates Display, and queue/backpressure/recovery mutex transitions need a controlled failure test. Do not claim headless Session bootstrap or native capability is implemented.

**Decision boundary before implementation:** terminal generation must be published by the exact Display owner *even when event notification fails*, but Session may only acknowledge that generation after admitting the existing recovery owner. Neither acknowledgement nor a terminated backend task licenses freeing possibly borrowed callbacks/native storage. Classify the native release as consumed, retryable, or unknown using the current Factory contract; leave Session quarantine for demonstrably uncertain ownership, and distinguish it from ordinary logical UI unavailability. This is a research decision hypothesis, **not** a TS-09b approval or validated repair.

**Next TS-09a research:** map the precise XCB pending-event and Wayland retained-source teardown failure boundaries, and Cocoa host callback detach/deferred-resource acknowledgements. Specify minimal deterministic injection locations with a measurable logical-progress oracle (LCBS mutation, ordinary Window/Scroll_Area Measure, actual Font/Text Layout, peer Session), plus terminal-generation and Factory release outcome oracle. Then seek explicit TS-09b/TS-09c authorization before code or RED instrumentation. No runtime tests or native failure injection were performed this pass; earlier passing suite logs do not verify a stopped executor.

**2026-10-14 TS-09a source-path audit — bounded research checkpoint (implementation NOT authorized).**

Read-only code tracing against local `971598d6` confirms two independent Windows failure-admission risks. At `src/guiyom/display/windows/guiyom-display-windows.adb:2673-2676`, the outer Backend_Task exception increments `backend_task_crash_count` but does not publish a `Terminal_Failure_Snapshot`; `stop_backend_task:2724-2726` separately raises `Program_Error` if the task has already terminated. `Guiyom.Display_Factory.shutdown_and_capture:10-59` calls shutdown once and correctly reports `Release_Outcome_Unknown` on failure rather than blindly retrying. No evidence yet proves native storage/borrow safety after an unexpected task exit: do not equate task termination with successful Display cleanup.

XCB's Backend_Task startup exception (`src/guiyom/display/xcb/guiyom-display-xcb.adb:4615-4624`), Event_Loop non-OK return (`:4630-4638`), and outer exception (`:4649-4658`) currently log/count failures without clearly publishing the sticky terminal failure. Its `stop_backend_task:4994-5016` instead skips stop for an already-terminated task and suppresses shutdown exceptions before freeing the task object; this cannot establish cleanup of native resources or prove safe recovery. Do not copy either backend's task cleanup behavior into the other.

The Session admission path is concrete: `observe_display_terminal_failure` (`src/guiyom/session/guiyom-session.adb:5555-5588`) requires a valid *pending* terminal generation, starts the existing recovery owner, and acknowledges only after owner admission; the observation occurs in `process_event_queue_opportunity:5745-5755`. A backend crash counter is not that durable generation. `process_recovery_tick:5590-5665` uses the existing reconnect/snapshot owner, retaining retry obligations if reconnect fails. `Cocoa.fail_execution:438-465` shows owner-local sticky recording and notification separation; Reference task outer exception (`tests/guiyom/guiyom-display-reference_provider.adb:689-703`) merely records a worker crash. Wayland's `record_task_failure` (`src/guiyom/display/wayland/guiyom-display-wayland.adb:3172-3183`) counts/logs, while its other failure paths need separate accounting; DRM's fault-injection evidence remains a comparator. These observations are *source findings*, not executed failure-reproduction evidence or proof that a Session actually wedges.

**TS-09a proposed deterministic RED suite (design only):** (A) with one live Session and one still-operable peer, inject a backend-owned fatal *after successful startup* and before normal stop; capture counter, terminal `valid/pending/generation`, unique recovery-task admission, and bounded peer logical mutation/Measure separately. (B) independently interrupt native executor while task has already terminated, then call owner shutdown; assert exactly one release attempt, exact native-ownership outcome and no false assertion that cleanup succeeded. (C) repeat with control queue saturated and event signal dropped: pending generation must remain observable on a later Session processing opportunity, and acknowledgement must be fenced to one admitted recovery owner/generation. (D) after reconnect with changed Window state, validate latest logical snapshot and ensure retired Windows are never replayed. Inject via existing backend/task and Session tester boundaries only after explicit TS-09c implementation approval. Neither a worker crash counter nor a fake Reference status alone counts as a native backend RED.

**Next autonomous research step:** inspect the exact `reconnect_display`/Factory/Provider release result classification and the Windows/XCB/Wayland/DRM/Cocoa storage and borrowed-callback lifetime paths; write an ownership table per backend distinguishing safe release, delayed release and quarantine, and prove that LCBS Widget mutation and Font/Text Layout/Measure have no synchronous dependency on Display execution. Decide what the recovery owner may acknowledge while native release is uncertain. No new poller, manager, mutable global, API or speculative recovery implementation. Global AD-11c remains the active native acceptance priority; TS-09b remains deferred, TS-09c not authorized.

- **2026-10-12 TS-09 Display execution loss isolation and headless logical progress:
  design/defect identification OPEN, implementation not approved.** Runtime/Session/Widget logical state
  must not depend on Display execution task or native Window survival as a prerequisite for authority.
  Specifically, after abnormal Display task termination, safe LCBS logical changes,
  Text Layout/Measure, and Window logical lifetime management must remain possible.
  Source review confirmed that outermost task exception paths in Windows/XCB
  record only crash counts and do not publish sticky terminal failure.
  Windows shutdown rejection for an already terminated task may lead to subsequent Display
  release and Session quarantine, requiring independent ownership verification.
  Wayland/DRM/Cocoa/Reference paths must each be compared with the common invariants.
  Detailed defect evidence, failure domains, staged acceptance criteria, and exact
  resume point: [TS-09](#7-ts-09-display-execution-loss-isolation-and-headless-logical-progress).
  This work updates only the roadmap; no tests or native validation were executed.
  Existing global AD-11c execution priority and XFS-04 deferral remain unchanged.

- Status: TS-01 through TS-08 complete; XFS repository work and FreeBSD native acceptance complete.
  XFS-04 applicable Linux native acceptance deferred to lower priority by maintainer instruction.
- Active implementation package: none. Only TS-09 investigation gate OPEN; Linux XFS native gate
  deferred until explicitly reactivated.
- Last completed work: 2026-09-29 XCB initial Surface observation and creation completion delivery improvements.
- Next XFS work: on maintainer reactivation, verify applicable XCB/XSETTINGS
  scale transitions with the current demo in the maintained Debian GNOME
  Wayland/Xwayland environment. If separate window/text scale controls are exposed, cross-check that each axis is applied exactly
  once; otherwise record the combination as not-applicable
  evidence.
- Blocker: none. The Linux native desktop gate is not blocked by the environment, but
  explicitly deferred by the maintainer.
- XFS-04 FreeBSD native acceptance source baseline: `bc34944`
- XFS-01 completion baseline commit: `a307f60`
- TS-08 implementation/repository validation baseline commit: `194adc9`
- TS-08 final native acceptance source baseline: `d34c424`
- Prior TS-07 completion baseline: `bfde5f833d630bec627e1ebae523342173af16c4`
- TS-01 through TS-07 remain complete; a current runtime defect
  reactivated this roadmap as TS-08.
- TS-08 Linux restricted debug/release full regression each executed 108 suites / 700 cases /
  3,428 assertions; 3,428/3,428 assertions passed, and the remaining 22 errors
  match the existing no-display XCB/peer-connection authorization boundary.
- 2026-09-23 maintainer-run Debian native `rake test` passed all 112/112 suites, 924 cases,
  4,780/4,780 assertions. This exposed a test-harness defect in the Thread_Stress release
  barrier, which guaranteed task admission but not actual worker scheduling/participation.
  It was strengthened with a second bounded barrier requiring all 1000
  workers to complete their first successful mutation before the timed barrage begins.
  Production LCBS/runtime ownership and scheduling policy were unchanged.
- The 2026-09-26 Reference Runtime teardown regression was classified as a fixture EBRA defect:
  unlike production backends, the test Reference Display did not run the DCTR control consumer,
  so bounded channel capacity was not returned. The existing Reference backend task was fixed
  to own the same `Channel.get` -> `Display.Command_Execution.execute_and_release`
  boundary as production, with bounded pause/resume rendezvous to specify single-consumer authority
  explicitly for deterministic channel-inspection tests. No new queue, worker,
  polling owner, or production Session retry was added. The maintainer native
  run passed all 113/113 suites, 935 cases, 4,845/4,845 assertions; the original
  `Tests.Text_Editor` teardown failure also passed and the runner automatically
  exited with `TEST_EXIT=0`.

- **2026-09-29 Xvfb native-size and saturation regression fixes complete.** Under Xvfb without a WM,
  creation/mapping succeeded but ConfigureNotify was absent at both 300ms and 5 seconds, leaving initial size
  unobserved. Attaching xfwm4 to the same Xvfb produced observation at 300ms. The XCB EBRA creation
  boundary now reads the actual GetGeometry response and forwards it through the existing Surface observation sequence
  and the LCBS commit path of `Protocol.Window_Control`.
- The defect duplicating creation completion in input `Protocol.Event_Staging` and the resource-local pending slot
  was also fixed. In a reproduction creating 128 hidden Windows under saturation,
  the old path completed only the first; the current path uses existing Display resources as the sole
  redelivery owner and delivers the distinct initial sizes of all 128. Native
  input ordering/pause rules, bounded queue, and DCTR recovery owner remain unchanged.
  Separating rollback of creation preparation failures from post-commit publication prevents rollback from destroying native resources
  of already delivered successful observations. Lease return and preservation of causal
  exceptions were also checked.
- Thread_Stress now waits for actual native-size observation and root layout completion instead of a fixed 300ms,
  within a 2-second monotonic deadline. The existing 1000-worker first-mutation barrier
  remains. Two XCB scale tests were also updated to align the values before task start with actual Surface scale,
  removing a scheduling race in the tests themselves.
- Linux isolated Xvfb debug/release full regression each passed **113/113 suites, 942 cases,
  5,314/5,314 assertions**, with 0 errors/diagnostics failures. Release used
  `GUIYOM_THREAD_STRESS_SOAK_SECONDS=10`; all 1000 workers participated,
  completing at least 36 mutations per worker and 40,399 total. This bounded
  10-second run without physical input is not extended to long-duration or native desktop acceptance.
  Debug demo build, SDK/Theme boundary checks, and diff validation also passed.
  Following final cleanup exception ordering review, debug/release rebuild and debug focused regression
  (About/XCB/Causality/Thread_Stress: 4 suites, 53 cases, 409 assertions) also passed.
- Reproduction/verification logs: `build/tmp/xcb-probe-comparison.log`,
  `build/tmp/about-font-reproduction.log`, `build/tmp/native-readiness-*-test.log`.
  After `gprbuild_project` debug/release builds using existing prepared dependencies,
  `env -u WAYLAND_DISPLAY TMPDIR="$PWD/build/tmp" xvfb-run -a -s '-screen 0 1280x1024x24 -noreset -nolisten tcp'`
  was used to run each profile's `guiyom-unit-tests --verbose`.
- Exact next check: run native `rake test` on FreeBSD using the latest source and
  record the About and Thread_Stress results. [About](about-dialog.md#current-checkpoint)
  owns the font/compressed-layout regression. This Linux run does not replace FreeBSD/macOS revalidation
  or reactivate the deferred XFS gate or portfolio macOS priority.

## 1. Purpose

This document governs the highest-priority technical soundness gate for resolving current confirmed issues
directly related to the core DCTR, LCBS, and EBRA mechanisms ahead of other feature improvements.

The existing TS-01 through TS-07 gates are complete, but the roadmap was reactivated as TS-08
after idle self-spin was discovered in the current native runtime on 2026-09-15.
Existing completion records preserve evidence and scope determinations. TS-09, added 2026-10-12, is a separate research gate
for logical-state isolation upon loss of Display execution and does not retroactively alter
historical TS-01–08 completion evidence.

This gate covers the following eight issues.

1. XCB realization is coupled to `MapNotify`, conflating native surface creation completion
   with window-manager mapping/visibility policy.
2. `Window_Realized` can be lost when the event queue is saturated.
3. Separate verification is required that concrete recovery completes lifecycle delivery correctly
   after recreating native resources.
4. The LCBS TLA+ model does not fully model actual hierarchical cached concurrency-boundary
   transitions.
5. The liveness stall observed when `Tests.Thread_Stress` overlapped with external window-system
   interaction was separated into bounded callback latency and shared-boundary hit-test
   starvation, reproduced, corrected, and verified.
6. Verify further that List_View Adapter observation/lifetime and activation
   admission following reentrant selection callbacks comply with LCBS and Widget lifecycle contracts.
7. Verify List_View and Combo_Box indexed item/selection semantics, Combo_Box owner
   lifetime/LCBS access, popup authority/failure ownership, and interaction semantics
   against common Protocol and Widget lifecycle contracts.
8. Verify that idle Session processing does not regenerate `UI_Update_Tick` without actual work,
   and bounded Command Channel backpressure does not turn into Session self-polling that keeps the host
   Event Loop continuously occupying one core.

## 2. Technical Validation and Documentation Consistency Policy

- First determine whether the defect is in production implementation, regression tests, formal models, source mapping,
  or evidence.
- Do not conclude that a defect in implementation or validation materials is an architectural error.
  Change only the minimum scope required for technical correctness.
- If verification results conflict with existing technical descriptions, review the design according to the evidence,
  and ensure consistency among architecture, implementation, source mapping, and formal models.
- In all cases, intellectual honesty and actual implementation/verification evidence take precedence over document convenience.

## 3. Work Principles

### 3.1 Establish semantic boundaries first

Treat `realized`, `mapped/visible`, and `presentation_available` as distinct states.
Do not allow external window manager, compositor, workspace, or main-loop policy
to decide whether native resource creation is complete.

### 3.2 Do not lose lifecycle signals due to saturation

Maintain a bounded queue but do not silently drop lifecycle completion signals. Reuse the existing
owner and bounded deferred-delivery path first; do not create a new unbounded
queue or global retry state.

### 3.3 Recovery reuses the same contract as normal creation

Do not introduce weaker lifecycle semantics specifically for recreating native resources
during snapshot recovery. Normal and recovery creation use the same native-creation completion
contract and delivery reliability rules.

### 3.4 Explicitly close the abstraction limits of the formal model

Do not treat the existing abstract LCBS model as identical to the actual implementation. Strengthen
the concurrency invariants required for hierarchical cached-boundary update, acquisition, and release
through a model or equivalent deterministic verification.

## 4. Work Packages

### TS-01. Align XCB realization semantics with the native creation boundary

#### Objective

Restore `Window_Realized` as the native surface creation completion signal and distinguish XCB
`MapNotify` from window-manager mapping observation.

#### Work

- Identify the success boundary for native XCB window creation, protocol/hint installation, resource association,
  and XID registration.
- Generate `Window_Realized` after that boundary completes.
- Ensure `MapNotify` generates no realization event and serves only mapping diagnostics or
  visibility observation.
- Maintain distinct readiness contracts for `presentation_available` and `is_renderable`.
- Verify that Xwayland, virtual workspaces, and iconified state do not permanently block
  native creation completion.
- Check whether recovery recreation can reuse the same create-window
  contract.

#### Documentation Impact

- First align the production XCB contract with backend-neutral architecture.
- Do not automatically modify the central DCTR/LCBS technical mechanisms because of this change.
- Reconcile EBRA technical descriptions if they incorrectly conflate realization, mapping,
  or display-boundary semantics.

#### Completion Criteria

- XCB `Window_Realized` does not depend on receiving `MapNotify`.
- One successful native creation produces one realization completion;
  the same creation attempt does not generate duplicate realizations.
- Mapping/visibility and presentation readiness are distinct from realization.
- The contract is consistent in FreeBSD X11 and Linux GNOME Wayland/Xwayland regression tests.
- Affected architecture, source mapping, and testing documentation are updated together.

### TS-02. Guarantee saturation tolerance of `Window_Realized`

#### Objective

Ensure deterministic delivery of native creation completion to the Session even when
the event queue is full.

#### Work

- Turn the conditions under which lifecycle events are lost in current `process_discrete_event` failure paths
  into a fixed regression test.
- First review `defer_window_event` and `flush_pending_events`; assign bounded durable retry
  required for lifecycle delivery to the existing owner.
- Specify cancellation and stale-event rejection conditions when retry competes with destroy,
  Session shutdown, and resource retirement.
- Prevent duplicate dispatch for one native creation attempt.
- Distinguish new native creation due to recovery so it can be delivered
  as a separate completion fact.

#### Documentation Impact

- Treat this problem first as an implementation and reliability contract defect.
- Consider changing the central DCTR/LCBS technical mechanisms only if an actual technical error is confirmed.
- Strengthen EBRA's reverse lifecycle observation or boundary-crossing description
  within the necessary scope if insufficient or inaccurate.

#### Completion Criteria

- Queue saturation alone does not permanently lose `Window_Realized`.
- Retry state and storage are bounded and managed by an explicit Window/Display
  owner.
- Realization is not applied to stale or retired Windows.
- Destroy and shutdown deterministically terminate retry ownership.
- Fault-injection or deterministic saturation tests verify normal delivery
  and recovery.

#### Completion Record

TS-02 is complete.

- `Tests.Causality` deterministically saturates the bounded event queue and then
  verifies direct `Window_Realized` enqueue failure in XCB native creation and eventual
  deferred delivery.
- XCB direct enqueue failure is assigned to the existing Window resource-local `pending_realize`
  slot.
- Session dequeue progress rearms the existing Display execution boundary;
  if the queue saturates again, Display waits for the next dequeue progress
  without self-spin.
- Pending delivery proceeds in bounded batches, with realization taking priority
  over redraw.
- Production changes were applied at implementation commit `501cda2d7798d96d30874b2a80189497eb961c74`;
  61 suites, 361 cases, and 1,841 assertions on FreeBSD and Linux
  all passed.

### TS-03. Verify lifecycle delivery after concrete recovery

#### Objective

Verify that, after DCTR snapshot recovery recreates missing native resources, the logical Window and
Display resource lifecycle states are aligned again.

#### Work

- Deterministically reproduce the path where `needs_creation` holds in a recovery
  snapshot.
- Verify the sequence of realization delivery, surface observation,
  and redraw/layout resumption after recovery `create_window` succeeds.
- Perform recovery creation with a saturated event queue and verify that the TS-02 path also works
  during actual recovery.
- Verify races among recovery, destroy, stale snapshots, and Session shutdown.
- Do not conflate logical realization with `presentation_available`.

#### Documentation Impact

- First verify that the current core DCTR recovery structure remains valid.
- If the issue is limited to concrete lifecycle delivery, strengthen only implementation, tests, source mapping,
  and evidence.
- Record separately the need for minimal design corrections only if a technical error in the core DCTR structure
  is confirmed.
- Update the EBRA execution boundary description if recovery observation requires reconciliation.

#### Completion Criteria

- When a missing native resource is recreated, the corresponding creation completion is delivered to the Session.
- Recovery lifecycle delivery eventually completes even after queue saturation.
- Stale recovery or retired Windows do not resurrect current logical state.
- Recovery failure remains consistent with DCTR's bounded retry/reconciliation responsibilities.
- DCTR source mapping and regression evidence reflect the actual verification path.

#### Completion Record

TS-03 is complete.

- A fixed regression deterministically exercises concrete XCB recovery through the `needs_creation` path
  for missing native resources and verifies reuse of the same realization delivery contract
  as normal `create_window`.
- Queue saturation, stale recovery, destroy, and Session finalization races
  were verified within existing bounded recovery/lifecycle ownership.
- DCTR source mapping was added in commit
  `d814f0445168e72def83133ad81408d5b22bca5e`; no technical contradiction with the core DCTR recovery
  structure was identified.
- Subsequent commit `aa04ca648bd784c2611d1d0587af66d74b6d0b93` deterministically established
  the normal intermediate state between recovery realization publication completion and subsequent
  visibility restoration using a per-Context test barrier. The prior regression's
  scheduling-dependent assertion observing both completion points at the same time was removed,
  and visibility restoration itself is verified as a separate bounded completion condition.
  The production recovery contract and TS-03 completion determination remain unchanged.
### TS-04. Strengthen formal verification of LCBS hierarchical cached-boundary

#### Objective

Close the verification gap in the LCBS formal model currently reduced to a single abstract lock owner,
aligning it with actual hierarchical cached concurrency-boundary transitions.

#### Model or Equivalent Verification Scope

- Parent changes and subtree reparent
- cached lock-target propagation/update
- Boundary changes and concurrent acquire
- Store the actual acquired target in the acquire token
- Release the token's target without retraversing the current parent chain during release
- Lifetime overlap between old and new boundaries
- Races between Widget retirement/destruction and active tokens

#### Required Invariants

- Logical state access is performed only within a validly acquired concurrency
  boundary.
- The release target always equals the actual target acquired by the corresponding acquire.
- Release after reparent does not unlock the wrong lock based on the new parent
  chain.
- Boundary storage referenced by an active token is not reclaimed before token
  release.
- Even during cached target update, two boundary authorities do not concurrently permit logical
  mutation.

#### Documentation Impact

- Do not immediately treat the formal model's abstraction gap itself as an LCBS architecture error.
- If the problem is that the model expresses the technical structure in less detail, strengthen only the companion model,
  deterministic race tests, source mapping, and evidence.
- Consider the minimum necessary design change only when actual verification reveals an LCBS technical contradiction
  or an essential configuration that cannot be implemented.

#### Completion Criteria

- Extend existing `LCBS_thread_safe.tla` or add a companion model to represent the transitions above
  explicitly.
- Bounded TLC exploration reports no violation of relevant safety invariants.
- Documentation specifies model abstraction limitations and concrete source mapping.
- Deterministic regression tests enforce reparent/acquire/release orderings.
- Do not unnecessarily narrow the core LCBS protection mechanism to a particular lock implementation.

#### Completion Record

- TS-04 investigation identified a composition gap between lifetime-safe pin and logical mutation
  authority. A staged acquire pinning the old target before reparent could acquire the old mutex after
  reparent and become `Active` without additional verification.
- Even when the target transitioned to `Retiring` following a staged pin, the old pin could be promoted
  to new logical authority.
- Detach propagated a null target to a non-boundary subtree, potentially opening independent self-boundary
  authority for Widgets updated first during O(N) propagation.
- The improvements are limited to revalidating source publication and target Live state after acquiring the exact target mutex,
  stale/retiring acquire rollback/retry, one new boundary for the detached subtree root, and
  a publication handoff holding
  both old and new authorities.
- The implementation improvement was applied in commit `df000d72b5f88452ec09a5e8650d9bfe8a6092a3`.
- The companion safety model specifies `CHECK_DEADLOCK FALSE` so bounded terminal states are not mistaken for
  liveness deadlock; this setting does not weaken safety
  invariants. That improvement was applied in commit
  `260c30a880e40ff03263116038b005f60e8d18d6`.
- TLC2 2026.04.09.014118 on FreeBSD 15.1 explored 43,668 states generated,
  12,778 distinct states, to depth 24, completing without errors.
- Related FreeBSD and Linux regressions passed; LCBS source mapping records the concrete
  authority handoff and division of model roles.
- Current evidence has not identified a technical contradiction in the core LCBS structure or need
  for a design correction.

### TS-05. Investigate Thread_Stress liveness stalls during external interaction

#### Priority

TS-01 through TS-04 are complete, so this is the active package of highest priority. Do not resume
lower-priority feature roadmaps or EBRA-PRE-02 until TS-05 is complete.

#### Objective

Deterministically reproduce the cause of indefinite progress stalls when `Tests.Thread_Stress` overlaps
with external window-system activity or stress window interaction, distinguishing scheduler delays from
deadlock, livelock, starvation, or lost wakeups within Guiyom.

Meanwhile, correct the already measured and confirmed bounded callback latency defect first, independently of
confirmation of the persistent hang's root cause. Track the increase in total FreeBSD run time from about
12 seconds previously to approximately 23 seconds now as a separate performance dimension, without assuming
that the three phenomena share a cause.

#### Currently Confirmed Facts

- A normal FreeBSD run currently completes in about 23 seconds. However, an actual persistent liveness failure
  was observed during a run overlapping external/window-system interaction, with UI logical progress
  disappearing and elapsed time increasing to approximately 2,000 seconds.
- The persistent failure was not reproduced on VirtualBox Linux, and Linux absolute
  wall-clock time is not used as the FreeBSD performance baseline.
- Linux runtime forensics confirmed bounded callback monopolization: one `Guiyom.Session.dispatch_event` callback
  consecutively processed up to 64 expensive events and did not return to the Event Loop
  for approximately 18.764 seconds.
- Even after a 1-second stop timer called `Clair.Event_Loop.quit`, the same `iterate`
  started the next already retained Session I/O callback, consuming approximately 18.288 additional seconds;
  this shutdown boundary defect was confirmed.
- A representative normal slow-path stack is
  `Session.dispatch_event -> Window dispatch -> on_paint -> draw_visible_children`
  A lock convoy was observed at this point, with main holding Window LCBS while 1,000 workers waited on that LCBS.
  This in itself is not evidence of deadlock or starvation.
- The 5-second watchdog in past experiment A is invalid as a persistent hang reproducer because even normal callbacks
  can exceed 5 seconds. Experiment B's hit-test optimization was not proven to resolve TS-05.
  The current baseline has both A and B removed.

#### TS-05A. Confirmed bounded processing-latency defect

- When a callback successfully requests `quit` within Clair `run`, finish the current callback's
  release/cleanup and do not start new timer/I/O/idle callbacks within the same `run`.
  Retain ownership of events not yet dispatched.
- One Guiyom Session event-loop callback dequeues/dispatches no more than one queued Session
  event. Do not reduce the global `MAX_EVENTS_PER_CYCLE`, queue capacity, or recovery
  contract to the number 1.
- Do not execute an additional signal-only synthetic visual pass in a callback that processed a queued
  event. Explicitly assign visual updates whose queue admission failed to Session-local fallback
  ownership; alternate queued event and fallback visual opportunities even during persistent queue
  saturation so neither starves.
- Queue/Wakeup does not generate a duplicate signal if a queued item already owns readiness;
  guarantee a coalesced processing opportunity only when fallback alone remains after the
  last queued item.
- A single `UI_Update_Tick` can fan out to multiple Windows, so do not claim `event 1 = paint
  1` as an invariant. The confirmed scope of this correction is removal of 64-event continuous
  callback monopolization; evaluate whether bounded continuation is needed for extreme-scale cost
  of fan-out within a single event only when separate measurement evidence is available.
- Do not decompose the LCBS frame snapshot critical section in this correction.

#### TS-05A Completion Record

TS-05A is complete.

- After a callback successfully requests `quit`, Clair `run` completes the current callback's
  release/cleanup, then stops further callback admission within the same run and preserves
  undispatched retained event ownership.
- A Guiyom Session callback processes at most one queued Session event;
  during queue saturation, visual fallback and FIFO work progress through separate processing
  opportunities.
- Lifecycle completion uses bounded reserved admission distinct from ordinary producers;
  Display deferred event ownership is commit-cleared only after the Session queue actually accepts it,
  eliminating the handoff gap.
- Full 61-suite regression on FreeBSD and Linux passed.
- The 1000-worker Thread_Stress verifies actual mutation participation by every worker.
  FreeBSD observed 1000/1000 workers over 1.595 seconds, at least 3 mutations each, 3,139 total;
  Linux observed 1000/1000 workers over 1.713 seconds, at least 3 mutations each, 3,966 total
  mutations.
- These results verify removal of bounded callback monopolization but are not evidence of the same
  cause as the historical FreeBSD persistent liveness failure.

#### Work

- Separate stress run time into at least the following phases and record wall-clock times and progress
  counters:
  - Worker creation and start barrier
  - 1-second timed stress interval
  - Worker completion after shutdown request
  - Window/Session/backend cleanup
- Separately reproduce observed conditions one at a time, such as external Window switching, input/work in another
  Window, stress Window movement, resizing, or focus changes.
- On a hang, record the last progress points of main Session dispatch, Display backend, Renderer worker,
  and Widget mutation worker.
- Check mutex/condition/wakeup ownership and wait direction to distinguish deadlock, livelock,
  starvation, and lost wakeup.
- Do not conceal defects by merely increasing the timeout, reducing worker count, or lowering stress
  intensity.
- Once a deterministic reproducer is available, fix it as a regression test or tester diagnostic before
  production changes.
- If a production-path regression is confirmed, bisect between the last known good and current baselines
  to narrow down the first regression commit.

#### TS-05B. FreeBSD persistent liveness failure

- During an actual persistent FreeBSD stall, collect main/event-loop, representative worker,
  and renderer/display stacks at intervals.
- Use the 2,000-second observation as evidence of persistent failure without asserting mathematical
  infinity or a particular deadlock cause without evidence.
- Even if symptoms disappear after TS-05A correction, do not automatically infer the same cause;
  determine causality using repeated verification under identical conditions and blocking/wait-for evidence.

The first TS-05B reproduction step uses an opt-in soak that does not change the default 1-second
regression.

- Without `GUIYOM_THREAD_STRESS_SOAK_SECONDS`, retain the existing 1-second timed stress.
- Extend the stress interval only in executions with that value specified, allowing time for a person to apply
  one type of external interaction per run, such as focus switching, input in another Window,
  or moving/resizing the stress Window.
- If Thread_Stress has not finished beyond the specified interval plus a small shutdown allowance, collect all-thread stacks
  from the same process at least three times at intervals.
- Compare wait targets and progress of the main/event-loop, Display/Renderer, and representative workers across
  repeated stacks to narrow candidates for deadlock, starvation, livelock, or lost
  wakeup.

#### TS-05B Completion Record

TS-05B is complete.

- In a FreeBSD 60-second soak, the baseline without external interaction completed in 60.599 seconds;
  repeated focus/window switching alone reproduced a visual progress stall and a black frame upon
  re-exposing the Window. That run exceeded the 70-second diagnostic boundary and ultimately
  finished in 80.410 seconds. Time after debugger attachment includes pauses caused by all-thread backtraces;
  do not interpret the entire 20.410-second period as natural stall time.
- Worker participation in the reproduction was 1000/1000, at least 863 mutations each, 879,211 total.
  The visual progress stall was not caused by exhaustion of the workers'
  10,000-iteration limit.
- In two LLDB all-thread snapshots taken 5 seconds apart, the host/main thread in both
  `on_mouse_motion -> find_child_at_retained -> release_live -> acquire_lock_target`
  paths waited to acquire the same Window cached LCBS boundary. XCB backend was in native
  event wait and Renderer in new frame wait; workers kept competing for the same Window LCBS
  and circulating lock ownership between snapshots. Thus,
  host event-loop service starvation caused by shared-boundary lock convoy, rather than
  closed deadlock, livelock, or lost wakeup, matched runtime evidence.
- The cause was an O(N) path in which `find_child_at_retained` snapshot-retained a wide child set,
  released parent LCBS, and repeatedly reacquired the same Window LCBS for every child during
  visibility/interactivity/geometry observations and `release_live`. It is not classified as a defect
  of the LCBS cached-boundary model itself.
- A deterministic regression dispatching synthetic `Mouse_Motion` directly with 1000-worker shared-LCBS contention
  was added without external window-system interaction. Before the correction,
  pointer dispatch failed at 5.045650400 seconds, exceeding the 5-second bound.
- The production fix retains parent's active LCBS authority throughout the hit-test scan,
  examines children that share the same cached boundary under that authority, and performs separate boundary acquisition
  only for children with independent nested boundaries. Only the selected child
  owns a live-reference barrier.
- After correction, the same synthetic regression completed in 0.208982696 seconds with 1000/1000 workers
  participating. The full synthetic-mode regression passed all 61 suites, 374 cases, and 1,937
  assertions.
- Full default FreeBSD regression without environment variables also passed all 61 suites, 374 cases, and 1,935
  assertions.
- Repeating the same 60-second focus/window-switching soak after the correction did not reproduce either a visual stall
  or black frame, and completed in 60.648 seconds. Observed 1000/1000 workers, minimum
  402 mutations, 415,636 total; the 70-second diagnostic boundary was not exceeded, so LLDB
  stack capture did not occur.
- Thus, the failure mechanism reproduced and verified in TS-05B is not Window LCBS itself, but
  repeated reacquisition of the same cached boundary starving the host event loop under extreme
  contention. It matches the user-visible symptom and interaction conditions of the historical
  approximately 2,000-second observation; however, the exact internal stack of that single past run
  cannot be proven retrospectively, so neither mathematically infinite stall nor exact identity of that
  run is claimed.

#### TS-05C. FreeBSD normal runtime regression — Closed

- Preserve the earlier difference of about 12 seconds versus approximately 23 seconds as a historical performance
  observation from the time of investigation.
- The latest current FreeBSD baseline confirms resolution of the approximately 23-second normal Thread_Stress
  issue. This closure record does not retrospectively claim the first commit or precise
  single cause of the historical difference.
- Current production correctness and liveness are the acceptance target for this gate.
  Rebuilding an already resolved historical baseline against the current Clair/API is excluded
  from completion requirements.
- If wall-clock regression recurs on the current baseline later, instrument worker startup,
  timed stress, callback latency, shutdown, and cleanup phases directly in the current code.
  Use source history as supplementary evidence only if necessary at that point.

#### Completion Criteria

- A deterministic regression verifies that Clair stops callback admission within the same `run` after `quit`
  and undispatched retained events resume exactly once in subsequent `iterate`.
- Deterministic regression verifies no more than 1 queued event dequeue per Guiyom Session callback,
  no overlap of queued event and synthetic visual fallback in one callback, continued progress of FIFO and
  fallback visual work without mutual starvation even under persistent queue saturation,
  and no loss
  of wakeup ownership.
- Existing queue saturation, realization/recovery durability, and maintenance regressions
  remain valid under the new scheduling contract.
- After TS-05A correction, separately verify on FreeBSD and Linux that timer lateness and additional Session
  callback entry following `quit` are structurally removed in Thread_Stress.
- Deterministically reproduce the persistent hang observed on FreeBSD, or reproduce the same progress defect
  through a narrower test seam, and identify the stall cause from runtime evidence.
- If the defect is internal to Guiyom, state the failure mechanism among deadlock/livelock/starvation/lost wakeup
  and the ownership boundary explicitly.
- After correction of the persistent failure's root cause, timed stress and worker shutdown
  complete within bounds under the same reproduction
  conditions.
- Preserve 1000-worker stress intensity and coverage of core concurrency/lifecycle
  invariants.
- The previous approximately 23-second normal Thread_Stress issue is not reproduced in the current
  FreeBSD baseline, and current production-path acceptance is satisfied without reconstructing
  the historical environment.

#### TS-05 Completion Record

- TS-05A bounded queued event admission per callback and callback admission following `quit`,
  and passed all related regressions.
- TS-05B identified and corrected host event-loop starvation caused by repeated reacquisition of the same cached LCBS
  boundary, and passed deterministic pointer regression and the 60-second FreeBSD
  interaction soak.
- The historical approximately 23-second TS-05C performance phenomenon was confirmed resolved on the current
  baseline, without retrospectively asserting the exact historical cause.
- TS-05 is complete within the Thread_Stress scope defined at that time. The completion record is not retroactively
  altered because of the TS-06 finding.

### TS-06. List_View LCBS and lifecycle coherence

#### TS-06A. Adapter observation/finalization lifetime

- Verify paths such as `set_selected_index`, `reload`, `items_changed`, and `on_key_press` that
  observe/call Adapter outside the LCBS boundary, and paths such as `item_index_at_viewport_y`
  that snapshot a raw Adapter pointer within the boundary and use it outside
  the boundary.
- The final Adapter lifetime reference must not be released while an Adapter
  callback/operation is in progress.
- Do not execute external Adapter code under the Widget LCBS mutex more than necessary.
- If an Adapter callback must execute outside the boundary, protect its temporary lifetime with the existing Adapter retain/release
  contract, and if Widget state commit is required,
  reacquire the boundary and revalidate Alive/publication state.
- Do not automatically classify hooks such as `on_arrange`, for which the Widget NVI already holds LCBS authority,
  as the same defect.

#### TS-06B. Activation admission following self-destruction

- If pointer release first changes selection and its callback destroys the List_View,
  do not newly call `on_item_activated` upon return.
- Distinguish physical storage lifetime from logical Alive admission before and after
  the selection callback.
- Preserve exactly-once retain/release and the LCBS boundary without accidentally depending on the event-dispatch
  outer retain.

#### TS-06 Verification Order

1. Reproduce both defects with deterministic regressions before changing production
   source.
2. Use protected synchronization/fault-free barriers instead of sleep-based stress to enforce the
   required interleaving.
3. Ensure the Adapter test's separate Adapter ownership does not obscure the final-release
   race.
4. Use actual mouse press/release dispatch for the self-destruction test and verify
   activation count must be 0.
5. After confirming the regression fails for the expected reason, design the production fix.
6. Pass the new regression and the existing full warning-as-error suite.

#### TS-06 Completion Record

TS-06 is complete.

- When an Adapter operation was deliberately paused, a deterministic regression reproduced the defect where List_View
  destruction released the final Adapter reference.
- Actual mouse dispatch reproduced the defect where activation count became
  `expected 0`, `actual 1` after a selection callback destroyed the List_View.
- The production fix hands off Adapter publication lifetime under LCBS through a temporary retain,
  performs the external Adapter operation outside the boundary, and
  revalidates Alive/publication before the required state commit.
- Activation following a selection callback is performed only if new logical admission is
  acquired; Adapter release cleanup first updates the caller-visible ownership token to
  avoid duplicate release even on exceptional paths.
- Implementation and regression were applied in commit `fd98b85e5a698da99d18007a5d14cc9da89c6b0d`
  (`fix(list-view): protect adapter and callback lifetimes`).
- In supported FreeBSD and Linux XCB execution environments, warning-as-error build and
  all 61 suites, 388 cases, 1,991 assertions passed.
- Even if List_View indexed selection logic is compared with the common Protocol later in TS-07,
  TS-06 completion scope and lifetime regression evidence are not retroactively altered.

### TS-07. Indexed control protocol and Combo_Box coherence

#### Objective

Organize the indexed item/selection transitions actually shared by List_View and Combo_Box into
the smallest backend-neutral Protocol contract, and verify Combo_Box LCBS/lifetime,
popup authority/failure ownership, and interaction semantics under the same Widget lifecycle
principles.

A comprehensive audit of Widget package naming, inheritance/composition, and base-class architecture
is not added to this package's completion criteria.

#### TS-07A. Indexed item/selection protocol and API contract

- Apply existing `Guiyom.Protocol` transition rules to establish the meaning of `0 = no selection`,
  `1 .. item_count = valid selection`, and out-of-range requests.
- Distinguish revalidation upon model shrinkage from invalid selection requests
  by the user/API.
- Distinguish ordinal movement of the same semantic item after a splice from semantic selection change caused by
  removal/replacement of the actual selected item.
- Within the minimum scope of actual transitions shared by current List_View and Combo_Box,
  finalize the responsibilities and names of `Guiyom.Protocol.Indexed_Items` and `Guiyom.Protocol.Indexed_Selection`
  and first write Protocol unit tests.
- Add a separate Widget initialization Protocol only when derived-control initialization state machines
  actually share an identical contract between both controls.
- Reuse existing `Guiyom.Adapters.List_Adapter` for Adapter lifetime, existing `Guiyom.Protocol.Widget_Lifecycle`
  for Widget logical admission, and LCBS for state coherence,
  without creating duplicate Protocol.
- Do not create a popup Protocol before establishing the authority/capability model.

#### TS-07B. List_View protocol conformance

- Compare current `items_changed` splice validation, overflow guard, and selected/pressed/
  hovered index rebasing with pure Protocol transitions.
- Verify that protocol extraction does not weaken TS-06 Adapter temporary lifetime, callback admission,
  or exactly-once release contracts.
- If public behavior must change, first establish semantics in TS-07A and fix them with a
  deterministic regression before changing implementation.

#### TS-07C. Combo_Box API/LCBS/lifetime coherence

- Review `initialize/create/destroy` lifecycle consistent with extensible tagged types
  and share single-attempt initialization only if it is an actual common requirement.
- Invoke semantic selection change callbacks outside LCBS after commit and define a contract
  permitting reentry/self-destruction.
- Ensure `items` publication and all observations/changes pass owner LCBS and Widget lifecycle admission,
  eliminating raw observation outside the boundary as in `require_items`.
- Ensure retain/release of the embedded Combo Adapter actually protects owner storage lifetime,
  and do not access owner state raw from Adapter callbacks.
- Verify partial failure rollback and exactly-once ownership for popup row/list/panel
  construction.
- Include the minimum guard needed to prevent the existing C wrapper from propagating Ada exceptions across the C ABI
  due to invalid Combo index, without expanding scope to general C API
  enhancement.

#### TS-07C Completion Record

TS-07C is complete.

- Combo_Box has a single-attempt `initialize` appropriate for extensible tagged types,
  `create` with allocation rollback, and the `destroy/finalize` boundary reusing
  Widget lifecycle.
- Semantic selection callbacks execute outside LCBS after selection commit and internal layout/paint/popup
  work, allowing reentry and self-destruction. Owner storage lifetime and
  logical Alive admission are separated to avoid reuse of prior logical admission upon callback
  return.
- Public observation/change of `items` and the popup Adapter's count/bind observations
  occur under owner LCBS and initialization/lifecycle admission; external Widget
  mutation occurs outside owner LCBS.
- Retain/release of the embedded popup Adapter actually holds the Combo_Box owner's Widget lifetime
  reference; owner physical storage is not reclaimed while List_View holds the
  Adapter.
- Popup List_View initialization and popup-height calculation failure, popup panel construction failure, and
  partial popup row/Label construction failure have been organized to roll back their respective acquired
  ownership. Panel/list and row/Label cleanup preserves exactly-once destruction boundaries,
  including already attached cases.
- The C selected-index wrapper rejects negative foreign indices before conversion to Ada `Natural`,
  and converts nonnegative out-of-range requests into nonexceptional results in the same
  owner LCBS selection transaction. It does not blanket-catch valid selection callbacks or other
  internal exceptions.
- The final TS-07C production change was applied through
  `ea9c59ceb94ecdaeeafedadc79e9da4f838e561f`, and C ABI
  containment in `6016a1db92369a420e0869e7a7bef5444bb1c50b`.
- Latest FreeBSD warning-as-error full regression passed all 65 suites, 426 cases,
  2,059 assertions. Final latest regression on both FreeBSD/Linux required to close
  TS-07 overall will be rerun after TS-07D/TS-07E complete.

#### TS-07D. Popup authority and failure ownership

- Clarify the authoritative owner between Combo_Box local expanded state and actual Window popup
  publication.
- Examine whether popup open must provide identity/capability to the caller, and
  prevent a stale owner from closing a popup subsequently published by another control.
- Distinguish pre-/post-publication failure and ownership transfer of `show_popup` to prevent a caller
  from arbitrarily destroying ambiguous ownership.
- Verify with deterministic regression that raw owner callbacks are not invoked if Combo_Box becomes logically Destroyed
  during deferred overlay teardown.
- Do not add a speculative Popup Protocol package before actual shared transition types/validation
  arise.

#### TS-07D Completion Record

TS-07D is complete.

- Use Window popup publication revision/owner snapshot as authoritative state;
  a deterministic regression fixes the path where a stale Combo_Box close cannot remove a replacement
  published by another owner.
- Combo_Box retains the Window Handle and publication revision of the actual popup publisher
  as its capability. Even upon subsequent reparenting to another Window, reconciliation and
  close follow the actual publication authority rather than current parent traversal.
- Revision-aware conditional close prevents stale close from removing not only another owner's replacement,
  but also a popup replaced by a newer revision of the same owner.
- Pre-publication `show_popup` failure is distinguished from post-ownership-transfer
  `Popup_Published_Failure`, preventing ambiguous destruction by the caller.
- The lifetime path avoiding raw reconciliation callbacks to a logically Destroyed Combo_Box owner during
  deferred overlay teardown was verified.
- Live-only query/hide paths were placed in the existing Window facade so popup finalizer, Combo_Box finalization,
  and Focus_Out during Window retirement do not require new Window call admission,
  retaining teardown ownership in Window cleanup.
- LLDB traced the path where Window teardown causes Focus_Out while a callback has reopened the popup via reentry,
  confirming strict call admission to a Retiring Window as the first cause
  of Session quarantine.
- reparent authority, stale revision close, same-owner replacement, callback
  reentry, self-destruction, and publication failure regressions all remain valid.
- No generic Popup Protocol package was added.
- Major changes were applied through `a8e5af5b874613c20b4f0fac3a93a69382aabb54`,
  `365135643b3380075eb142e03c49cd9a3a5b8c02`,
  `697b57127a637e7c1edc0f4e4b4d55f1d4b31db4`, and
  `bfde5f833d630bec627e1ebae523342173af16c4`.

#### TS-07E. Combo_Box interaction semantics

- Initial selection and scroll position of popup List_View reflect Combo_Box committed
  selection.
- Align Space/Enter activation with Button_Base keyboard activation protocol without unnecessary divergence,
  and prevent repetitive open/close
  behavior from key repeat.
- Define the order of selection commit, repaint/layout scheduling, popup close, and semantic callbacks
  deterministically even with self-destruction and reentry.
- For Button_Base-wide mouse-button policy and repository-wide Widget hierarchy/OOP
  audit, perform only the minimum corrections necessary for Combo_Box correctness, leaving a separate
  follow-up audit.

#### TS-07E Completion Record

TS-07E is complete.

- Popup List_View reuses existing List_View selection/ensure-visible contracts to reflect
  Combo_Box committed selection and initial scroll position; List_View production API was
  not expanded with Combo_Box-specific features.
- Space/Enter reuse Button_Base key press/release activation protocol so key repeat presses do not repeatedly
  open/close the popup, and there is only one activation
  per release.
- Popup item activation completes semantic selection commit, layout/paint scheduling, and
  existing popup dismissal before the callback. Callback self-destruction and
  popup reopen reentry do not result in stale activation work executing.
- Even on selection scheduling failure, retain already committed selection, continue attempting old
  popup cleanup, and preserve the first causative failure.
- Commit `selected_index` as semantic authority before label projection so
  Label invalidation failure does not leave the selection transaction at the old value.
- Major changes were applied through `14f3924f22f8d3744dea3fe152659af74ee22a11`,
  `14fbc3230dc980599125fe04188d375a739be10a`, and
  `038e2dc789f145e3f70ab9c566106dd2491c2beb`; the latest reported full
  regression passed. Final cross-platform regression for the entire TS-07 will be rerun after TS-07D
  completes.

#### TS-07 Completion Criteria

- Required Protocol child packages express only currently shared invariants and do not absorb responsibilities for state owner,
  lock, Adapter ownership, or callback execution.
- Pure unit tests verify accepted/rejected transitions, overflow, splice rebasing, and
  semantic-change distinctions of the indexed item/selection Protocol.
- Combo_Box LCBS/lifetime, popup authority/failure ownership, and self-destruction
  paths are fixed by sleep-free deterministic regressions.
- TS-06 List_View lifetime regressions and existing semantic behavior remain intact.
- Full warning-as-error regressions pass in supported FreeBSD and Linux XCB execution
  environments.

#### TS-07 Completion Record

TS-07 is complete.

- All TS-07A through TS-07E completion criteria for Protocol, LCBS/lifetime, popup authority/failure
  ownership, and interaction semantics were met.
- Combo_Box popup publication capability reuses existing Window Handle and publication
  revision without introducing separate global state or a speculative
  manager/protocol.
- Final warning-as-error full regression on both FreeBSD and Linux supported XCB environments
  passed all 65 suites, 436 cases, 2,116 assertions.
- TS-07D popup capability changes are limited to internal Widget/Window authority and regression
  scope; they do not alter the core DCTR/LCBS/EBRA mechanisms or separate formal-model
  contracts.
- Completion baseline commit:
  `bfde5f833d630bec627e1ebae523342173af16c4`.

### TS-08. Idle Session self-spin and control backpressure quiescence

#### Discovery and Failure Mechanism

- The maintainer observed about 100% CPU in idle `guiyom-demo` on Linux and FreeBSD.
  Linux live stack showed only the main GUI thread runnable/100%; Display backend was sleeping in
  `epoll_wait` and Renderer worker in frame wait.
- A temporary Linux demo with System Tray removed reproduced 100%, ruling out Systray/DBus as the
  cause. Event Loop pending event, idle source, and timer counts were also 0.
- A backend-neutral Reference Session/Event Source regression deterministically reproduced the loop failing
  to become quiescent after startup work. The first structural defect was that
  `release_z_snapshot` treated the final Z snapshot release as potential maintenance regardless of
  actual deferred reclaim and scheduled a new `UI_Update_Tick`.
  Thus `UI_Update_Tick -> Z snapshot release -> maintenance UI_Update_Tick`
  could circulate indefinitely. This conflicted with the `widget-lifecycle.md` contract that "snapshot release removes only
  the corresponding blocker".
- Fixing the first defect isolated the second regression. When staged producer work remained while the Command Channel ready slot
  was occupied, `flush_control_commands` immediately self-signaled the Session
  queue and repeated `publish -> blocked -> self-wakeup` polling.
  The lock-free triple-buffer primitive itself was bounded, but its upper-level retry policy turned
  backpressure into busy polling.

#### Minimal Structural Corrections

- Z snapshot release does not create work merely because this is the last reader.
  Allow the existing maintenance wakeup only when `deferred_window_ready_head` actually exists and the reclaim owner can
  progress. Do not add a reclamation owner/state.
- Add only atomic 1-bit `publication_resume_requested` to the existing bounded Relay
  of Command Channel. When the producer observes an occupied ready slot,
  record the publication-resume request first and then recheck the slot to close
  the capacity-return race.
- Consume the publication-resume request bit and send a coalesced processing hint once to the existing Session event
  queue only when the consumer actually claims `ready_token`, returning publication
  capacity. Without a resume request, consumer
  progress does not wake the Session.
- Reuse existing SPSC triple-buffer, `control_mutex`, Session queue, and Display execution owner.
  Do not add tasks, timers, queues, managers, registries, mutable global state, or
  sleep/yield/rate-limit workarounds.
- The Session queue owns no commands, providing only progress readiness.
  Command Channel is finalized before Session queue, so borrowed notifier lifetime is also
  closed by teardown order. Wakeup failure does not discard command ownership;
  bounded resume-request ownership is retained and a subsequent valid processing/progress
  opportunity can retry.

#### Verification Record

- Before production changes, deterministic regressions showed idle Session Event Source remained non-quiescent
  after bounded drain; following the first fix, the blocked control publication
  self-rearm assertion failed as expected, separating the two defects.
- Final `Tests.Session_Event_Source` passes all 4 cases / 21 assertions each in debug/release.
  It verifies startup quiescence, blocked producer non-polling wait, consumer capacity-return
  wakeup, resumed publication exactly once, and post-progress
  quiescence.
- Restricted debug/release full regressions including `Tests.Command_Transfer_Failures`
  each executed 108 suites / 700 cases / 3,428 assertions; 3,428/3,428 assertions
  passed. The remaining 22 errors match existing no-display XCB/peer-connection authorization
  boundary; new assertion failures are 0.
- Debug/release warning-as-error demo build and `rake verify-ada-sdk-interface`
  passed.
- At idle acceptance of Linux native current-source debug demo, all 3 threads were
  sleeping, main/backend/renderer each at `%CPU 0.0`, system CPU
  98.8% idle. The same main thread continuously occupied about 100% before correction.
- The reproducible baseline commit for TS-08 production implementation, deterministic regression, restricted debug/release full
  validation, and Linux native acceptance is `194adc9`
  (`fix(session): eliminate idle self-spin`).
- Follow-up naming review aligned `producer_waiting`/`progress` names that suggested lock/blocking
  with publication-resume semantics. `publication_resume_requested`,
  `publication_resume_queue`, `record/clear_publication_resume_request`,
  `signal_publication_resume_if_requested`, and `deferred_reclaim_ready` directly express actual
  ownership/readiness semantics without changing the behavioral contract.
- After naming cleanup, debug/release warning-as-error test/demo build passed;
  restricted full regressions each passed 3,428/3,428 assertions over 108 suites / 700 cases / 3,428
  assertions. `rake verify-ada-sdk-interface` also passed.
- On 2026-09-16 in a maintained FreeBSD 15.1-RELEASE-p3 X11/XFCE native session,
  current source `d34c424` was rebuilt as the canonical debug demo. Idle PID
  `57614` was measured twice three seconds apart; all 3 threads were at `%CPU 0.0`.
  Thread states were `I+`, `S+`, `I+` and cumulative CPU times remained
  `0:00.10`, `0:00.01 -> 0:00.02`, and `0:00.01`; the previous
  continuous one-core occupation was not reproduced. This closes the final FreeBSD operator gate and
  TS-08.

#### TS-08 Completion Criteria

- Idle Session Event Source reaches an actually blockable quiescent state after bounded
  startup work.
- Z snapshot release schedules maintenance only when it unblocks actual deferred
  reclaim.
- A blocked Command producer does not self-rearm Session until consumer capacity progress;
  staged work resumes exactly once after capacity return without a lost wakeup
  or duplicate.
- Idle demo does not continuously occupy one core on Linux and FreeBSD maintained native
  sessions.

## 5. Gate Closure Criteria

The following are historical closure criteria for existing TS-01–08. The newly opened TS-09 must
separately satisfy [TS-09 completion criteria](#7-ts-09-display-execution-loss-isolation-and-headless-logical-progress),
without retroactively marking earlier completion records as failures.

1. TS-01 through TS-08 are all complete.
2. Related deterministic, saturation, recovery, and concurrency regression tests
   pass.
3. Full warning-as-error regression passes in supported FreeBSD and Linux XCB execution
   environments.
4. Core DCTR/LCBS/EBRA technical mechanisms and implementation semantics do not conflict.
5. If changes are needed to the core DCTR/LCBS mechanisms, they are limited to the minimum
   required for technical accuracy.
6. Verified EBRA technical structure and architecture documentation agree.
7. Architecture, source mapping, formal models, and regression evidence
   agree with the changed contract.
8. Temporary XCB WM/EWMH diagnostic code is removed except required permanent diagnostics, or promoted
   to a formal diagnostic contract.

## 6. Active Concrete Defect — XCB Font DPI / Scale Trinity (XFS)

### XFS Current State

- Status: XFS-01 through XFS-03 complete, XFS-04 repository validation and FreeBSD native
  acceptance complete. The remaining XFS work is applicable Linux native acceptance only.
- Discovery conditions: on 2026-09-16, on FreeBSD X11/XFCE, changing Custom DPI from 96 to 144
  retained normal Scroll_Bar geometry and hit target/interaction,
  but Guiyom text size did not change.
- XFS-01 separated XSETTINGS geometry scale and font DPI.
  `Gdk/WindowScalingFactor` is display geometry, `Gdk/UnscaledDPI` is the preferred font-DPI source
  for a scale-aware client, and `Xft/DPI` is the font-DPI fallback.
- XFS-02 preserves the three display/text/font axes as a single configuration revision along the existing
  Surface observation -> Window commit -> Widget snapshot path.
  `font_scale` is not an independent input, but the exact derived `display * text` value; protocol
  validation fails closed for inconsistent Scale_Set.
- The fixed Event envelope remains 128 bytes. Native observation transmits only display/text
  rational components as bounded signed 32-bit values, promoting them to 64-bit
  canonical rational before commit. `font_scale` is not duplicated in the Event.
- XCB's existing per-Surface configure sequencing owner preserves full Scale_Set epoch
  in active/pending state. Pre-request ConfigureNotify carries all three previous axes,
  and applying ConfigureNotify carries all three new axes together. No new owner/state machine.
- Display-only changes do not republish logical layout; text-factor changes request bounded relayout
  in the same Window LCBS commit. Window/Widget `get_scales`
  snapshots the committed Scale_Set without reconstruction.
- Through XFS-03, debug/release warning-as-error test/demo build,
  `rake verify-theme-boundaries`, and Ada SDK verifier passed. Restricted
  debug/release runners each executed 108 suites / 710 cases / 3,462 assertions;
  3,462/3,462 assertions passed, and the remaining 22 errors match the existing no-display XCB/peer
  authorization boundary. Coverage includes the Event 128-byte regression, incoherent-scale
  rejection, coherent XCB epoch, Window->Widget text-scale handoff, live font-only
  publication, two-Surface queue backpressure/recovery, no-op/malformed recovery,
  scale-aware Label/Text_Field, and Text_Editor stale-publication rejection.
- The FreeBSD build does not newly verify the Windows production body, so Windows target
  verification remains unchanged.
- On 2026-09-16 under FreeBSD 15.1-RELEASE-p3 XFCE X11, performed a Custom DPI 96 -> 144 -> 96
  live transition without restarting the `bc34944` current demo. Text enlarged
  then returned to original size, and at display scale 1x Scroll_Bar/Button/Window
  geometry, hit targets, and layout remained unchanged. Applying window scale 2x +
  Custom DPI 144 simultaneously in the same demo confirmed geometry/text scaled exactly once each,
  without double scaling or hit-target drift; switching Light/Dark in that state also did
  not break text/layout/input.
- No new manager/registry/task/timer/queue/global scale state was added.

### XFS-01. Platform Semantics And Deterministic Reproduction — complete

Upstream X11/GTK semantics resolve the ambiguity that motivated this package:
window/device scaling and font resolution are separate values. Scale-aware GTK
uses `Gdk/UnscaledDPI` when available and falls back to `Xft/DPI`;
`Gdk/WindowScalingFactor` remains the window/device scale. The repository
therefore does not require an authenticated raw desktop snapshot to define the
implementation contract; native snapshots remain useful XFS-04 acceptance
evidence rather than a parser-design prerequisite.

Completed repository contract:

1. `Gdk/WindowScalingFactor` selects `display_scale` only.
2. `Gdk/UnscaledDPI / 96 DPI` selects `text_scale_factor` when valid; otherwise
   `Xft/DPI / 96 DPI` is the fallback. Neither value becomes geometry authority.
3. `font_scale` is the exact rational product of display and text scale after
   cross-cancellation; unrepresentable products fail before publication.
4. parser tests cover non-unit GDK with scaled Xft plus unscaled DPI, big-endian
   Xft fallback, equivalent setting-order permutations, and
   missing/malformed/default behavior. Existing parser bounds and
   last-valid-state recovery remain intact.
5. deterministic XSETTINGS cases run before native XKB startup so
   restricted/headless environments still exercise them before the expected
   display authorization error.

### XFS-02. Minimal Scale Ownership And Handoff — complete

Integrated the three axes of `Scale_Set` into existing Surface configuration authority
without a new subsystem.

1. Neutral `Window_Surface_Observation` carries display/text scale rationals as bounded
   signed 32-bit components. This explicitly limits native observation scope
   while retaining the existing fixed 128-byte Event envelope.
2. Protocol commit promotes components to 64-bit canonical `Rational_Scale` before
   calculating the exact cross-cancelled product in `compose_scales`.
   `Surface_Configuration.scales` preserves display, text, and derived font in one revision,
   failing closed for directly supplied incoherent Scale_Set.
3. Only `display_scale` is Presentation Surface logical-to-physical geometry
   authority.
   Display-only changes do not invalidate logical layout.
   `text_scale_factor` changes request logical relayout at Window LCBS commit.
4. Extended existing bootstrap/pending authority of XCB `Surface_Scale_State` to full Scale_Set
   epoch. Existing configure sequence/reissue/wrap handling and mutex owner remain unchanged;
   no new state machine or queue. The Resource Pool input
   normalization hot path continues to retain only display scale.
5. Window root `get_scales` returns the committed Scale_Set directly. Deterministic
   regression verifies display 3/2 + text 3/2 reaches Widget and derived font 9/4
   and relayout are observed together.
6. Wayland/Windows observation provides the existing text factor 1 semantics, so
   derived font scale equals display scale. This work does not invent a new text-scale
   source for those backends.
7. debug/release warning-as-error test/demo build, Ada SDK verifier, restricted
   debug/release runner passed. Both runners passed all assertions in 108 suites / 704 cases /
   3,441 assertions, leaving only 22 existing no-display errors.
   The 128-byte Event regression in `Tests.Key_Input_Contract` also passed.

### XFS-03. Live XSETTINGS Transition And Typography Propagation — complete

Completed contract:

1. Parse XSETTINGS property changes only during existing XCB event processing opportunities
   and reuse the existing bounded scale-transition scanner. No frame/layout/paint polling
   or new task/timer/queue/manager/retry owner.
2. If full Scale_Set is unchanged and no retry obligation exists, live update is a no-op.
   Deterministic replay regression verifies absence of scanner restart, Surface event, native configure,
   and WM hint write.
3. A font-only change with unchanged display scale directly publishes a coherent Surface observation retaining current native/logical
   extent. `ConfigureWindow` and size-hint writes
   number 0; only Typography/layout consume the new text epoch.
4. When event queue saturates, preserve only the scale-transition observation in the existing single coalesced resize
   staging slot. Scanner and native ingress stop until the slot empties, preventing
   another Window from overwriting it; after capacity recovery, the existing wakeup
   resumes scanning. The ordinary ConfigureNotify existing clear/drop backpressure semantics remain unchanged.
5. Malformed live XSETTINGS is not parsed/applied, preserving last valid target/active epoch
   and not escalating to a Session/Display lifetime failure.
6. Widget private LCBS primitive snapshots committed Scale_Set at the same effective boundary as
   Theme. The private exact font scaler preserves family/weight/style, nearest-rational scales only font size,
   and fails closed on overflow/non-positive results.
7. Label, Text_Field, Tab_View use scale-aware logical font. Text_Editor includes `text_scale_factor` in existing
   paragraph/caret provenance, rejects in-flight old-scale work as
   `Stale`, suppresses stored paragraph draw inconsistent with current scale, and publishes only fresh
   paragraph sets.
8. Debug/release restricted runners each passed 3,460/3,460 assertions in 108 suites / 708 cases / 3,460 assertions,
   leaving only 22 existing no-display XCB/peer errors.
   Debug/release warning-as-error test/demo build, Theme boundary verifier, and Ada SDK verifier also
   passed.

### XFS-04. Extreme, Regression, And Native Acceptance — FreeBSD complete, Linux pending

Repository validation — complete:

- Debug/release warning-as-error build passed; restricted runners each passed
  3,462/3,462 assertions in 108 suites / 710 cases / 3,462 assertions.
  Only 22 existing no-display XCB/peer authorization errors remain.
- Apply actual raw XSETTINGS 96 <-> 144 DPI-equivalent snapshots alternately 10,000 times to one
  live Surface. Each changed epoch publishes exactly one Surface resize,
  the bounded scanner and event queue return to quiescence each time, and native size configure and
  WM size-hint writes remain 0.
- Schedule transitions on 64 Surfaces; retire 32 odd-indexed Surfaces via DestroyNotify before
  scanner execution. The result is exactly 32 Window_Close + 32 surviving Window_Resize,
  no pending scale state remains in destroyed Surfaces, and all surviving Surfaces
  commit the target epoch.
- Retain XFS-03 malformed/no-op/backpressure regressions, XFS-02 simultaneous display/text
  configure sequencing, and HiDPI extreme rational font arithmetic to verify stale/duplicate/
  lost publication and overflow contracts.
- No new owner, queue, task, timer, manager, registry, or mutable global state.

FreeBSD native acceptance — complete:

- On 2026-09-16 under FreeBSD 15.1-RELEASE-p3 XFCE X11, changed Custom DPI 96 -> 144 -> 96
  without restarting the `bc34944` current demo. Text noticeably enlarged,
  then returned to its original size.
- At display scale 1x, font-only transition did not enlarge or misalign Scroll_Bar, Button, or Window logical
  geometry or hit targets, and layout remained unchanged.
- In the same running demo, applied window scale 2x + Custom DPI 144 simultaneously.
  Geometry and text each scaled exactly once; no double scaling, hit-target
  drift, or layout corruption observed.
- In that non-unit display/text state, switching Light/Dark preserved text size, layout,
  and normal Button/Scroll_Bar input.

Linux native acceptance — deferred by maintainer on 2026-09-16:

- Where the same XSETTINGS semantics are applicable on maintained Linux X11/Xwayland, verify the same
  contract. If the Desktop exposes separate window/text scale controls, also check combinations
  of the two axes. If those controls or equivalent semantics are unavailable, explicitly record that portion as
  not applicable; do not force other backend scale sources into the Xft model.
  This gate does not block other repository work until explicitly reactivated.

### XFS Completion Criteria

1. Remove the current collapse that selects GDK window scale and Xft font DPI as a single value.
2. Preserve each Scale Trinity axis end-to-end through an explicit owner and immutable
   handoff.
3. Font-only changes are reflected in text/Typography without corrupting display geometry
   authority.
4. Live transitions are bounded and idempotent, preserving the last valid state during
   failure/recovery.
5. FreeBSD native 96 -> 144 -> 96 acceptance and applicable Linux acceptance pass.
6. No new global state, poll loop, task, queue, manager, or speculative scale
   subsystem.

## 7. TS-09. Display Execution Loss Isolation and Headless Logical Progress

Status: **TS-09 in progress; the scope specified below for TS-09a–u and the separate
TS-09v simultaneous EOF/ready-capacity verification unit approved on 2026-10-16 are complete**.
The latest results and exact resume point are owned by this document's **Current Checkpoint**.
The 2026-10-12 research-only and implementation-not-approved labels reflect the status at that time,
not current approval or validation scope. Retain the historical investigation records below and
distinguish them from subsequent completion evidence and remaining platform limitations.
The sole normative owners of Runtime/Session/Display recovery contracts are
[Runtime Model](../architecture/runtime-model.md),
[Display Provider Ownership](../architecture/display-provider-ownership.md),
and [Failure Model](../architecture/failure-model.md).
This section manages work scope and remaining validation limits; it defines no new normative contract
or a 2nd recovery state machine.

### Objectives and Failure Domains

The Display backend is the executor of native presentation/input, not the owner of logical GUI.
Even if the Display execution task of an already Running Session fails
or the native connection is lost, **ownership-safe logical Window/Widget
state and LCBS synchronization, Theme/fonts/Text Layout, Measure, and logical mutation/termination**
must remain usable. Output, native input, and actual size observation may be
explicitly unavailable/degraded. Do not treat external Display failure as successful termination of
the whole Guiyom, falsely report native success, or make Display recreation
a synchronous prerequisite for logical access.

The following are separate verification problems.

1. **Continuation after execution loss:** logical API/Measure/cleanup progress in an existing Running Session
   without its Display execution boundary, and redelivery of latest state during recovery.
2. **Initial configuration without Display:** do not confuse the current requirement of Session.initialize
   for Display creation/startup with an intrinsic requirement of headless layout.
   Verify Display independence of pure logical measurement; if bootstrapping a Session without native
   Display becomes necessary, select a separately approved scope under existing Provider/
   Session lifetime contracts. **Do not claim it is already
   implemented.** Plugin loader/unload/hot-reload is out of scope.
3. **Types of interruption:** reported backend fatal/connection loss, internal task exception and
   unexpected termination, an unresponsive task, and lack of host processing opportunities
   have distinct observation/recovery conditions. Without event-loop
   processing opportunities, work based on that loop may be delayed,
   but this does not mean LCBS logical authority is lost. There is no required guarantee of
   unconditional recovery from arbitrary forced thread abort or process memory
   corruption.

### Defect Candidates at the 2026-10-12 Investigation (Historical Checkpoint)

The following are source investigation records from that time. Reference/XCB terminal publication,
actual cleanup-pending ownership, Wayland/Cocoa callback lifetime, and Session recovery
progressed in the subsequent TS-09c–u completion records. Do not interpret present-tense wording
in this historical list as unresolved defects in the current source or restart completed work.

- **Windows:** The outermost Backend_Task exception increments only
  backend_task_crash_count. Explicit command execution errors publish
  sticky terminal failure, but the task exception-exit path does not
  follow the same route. Program_Error in stop_backend_task for an already terminated task
  and unknown release outcome of Display_Factory may escalate
  to Session quarantine. Verify detection omission and cleanup ownership
  uncertainty as **distinct problems**.
- **XCB:** There are paths where outermost Backend_Task exception and abnormal Event_Loop return
  merely log/count. Contrast this with native XCB errors or
  command execution failures publishing sticky failure.
- **Wayland:** Event_Loop failure has a path publishing transport terminal failure,
  but the outermost exception records only crash/teardown
  diagnostics. Do not treat retained native ownership in Event_Loop cleanup
  as unconditional success or safe restart.
- **DRM:** An actual fault-injection test exists where backend task exception propagates to System_Error
  and sticky fatal. Use this path as a detection comparator, not as substitute
  evidence for recovery success of other backends.
- **Cocoa:** AppKit main CFRunLoop is the EBRA execution boundary; do not assume the existence of a separate
  Display task. Verify current
  fail_execution sticky failure and native callback return safety;
  distinguish interruption of the entire GUI main thread from Display instance
  failure.
- **Reference:** Task exception currently has a path recording diagnostics only.
  Deterministic failure/termination simulation must test production terminal
  failure/reconnect contracts; successful fake backend alone does not establish
  native support.
- **Shared Session:** observe_display_terminal_failure creates a recovery owner only when a sticky pending
  generation exists and observes it during a Session processing
  opportunity. Event Queue notification is a readiness hint only,
  not owner of failure state. If release unknown/quarantine during recovery closes
  safely retained logical state as well, distinguish the cause and correct the structure.
  Provider/Factory lease and shutdown concurrency cannot be omitted.

These items were **defect candidates based on code at that time**. Current evidence is separated
by backend in Current Checkpoint. Recorded actual execution boundary
verification of XCB/Wayland/Cocoa is complete, but full backend parity, Windows hardware,
physical GNOME compositor interruption, and unlimited failure/resource pressure remain unverified.

### Design Conditions for DCTR / LCBS / EBRA / Failure Model

- **LCBS:** Separate existing Window/Widget logical ownership, Theme,
  Typography/Measure, internal mutation/retirement from whether the Display execution task is alive.
  Do not fabricate arbitrary scale/actual-size/render success merely because native
  observation is absent. Retain accurate
  Boundary Lease/generation/Session/Factory lifetime verification.
- **DCTR:** Specify owner and saturation state of command/paint obligations while native Display
  is stopped. A producer must not accumulate work without bounds or wait based on assumed
  consumer progress when there is no new native consumer.
  Reuse existing bounded latest-state snapshot/reconciliation/retirement
  watermark; do not resurrect already retired Windows during recovery.
  Notification loss is not equivalent to loss of separate terminal
  observation.
- **EBRA:** Distinguish backend task, event loop, main-thread AppKit callback,
  Renderer workers, and Session logical boundaries. The existing Display owner
  durably publishes termination/error observation and delivers it to the exact
  generation recovery owner of the Session. Verify actual owning task/handle state
  before declaring task death; do not introduce host main loop
  blocking, self-spin, deadlock, or synchronous native callback
  wait.
- **Failure Model:** Do not disguise external Display fatal and resource shortage as internal invariant
  violations, or hide internal ownership violations as harmless external failures.
  Separate lost native resources and accessible logical resources into the smallest possible
  isolation domains. However, if it is unclear whether native
  storage retains a Session callback/borrow, do not release prematurely or declare logical
  state safe. The first failure,
  bounded cleanup diagnostics, and exact-once release/quarantine take precedence.
- **Scale/Maintainability:** Preserve independent failures for each Runtime/Session/Display/Provider owner.
  Across thousands of creation/destruction cycles, multiple Sessions, queue
  saturation, and cross-generation failures, keep work/memory/retries/diagnostics
  bounded. Extend existing failure owners; do not add a separate poll thread,
  watchdog, scheduler, global state, recovery queue, or plugin loader
  without justification. If additional structure is unavoidable, justify it first with failure
  reproduction and alternative comparison.

### Work Packages and Verification Gates (Current Status)

Update the 2026-10-12 research plan with the subsequently approved and executed scope below.
Original plan and its then-unexecuted status are preserved in Git and the dated checkpoints above.

1. **TS-09a — Ownership/reproduction research: bounded scope COMPLETE.**
   Research separating ownership of Session, Provider, native callback/loop, and task storage
   underlies TS-09b/c and respective backend checkpoints.
2. **TS-09b — Minimal isolation design: corresponding implementation scope COMPLETE.**
   Use existing owner-local terminal state, one Session recovery owner,
   typed external retry, and known-retained/unknown release distinction.
   This is not approval or implementation of initial Session bootstrap without Display
   or a general recovery framework.
3. **TS-09c — Implementation/fault injection: recorded Reference/XCB scope COMPLETE.**
   Verified terminal generation, recovery admission, actual XCB owner-task
   failure/Clair cleanup-pending, and one-attempt Factory quarantine.
   Follow-up Wayland/Cocoa evidence is in TS-09j–n.
   Do not substitute these results for new Windows or DRM native acceptance.
4. **TS-09d — Logical progress/regression: bounded gates COMPLETE.**
   Existing Window LCBS mutation, Skia Measure, peer Session progress,
   admitted-but-failed reconnect, retirement, current-state snapshot, and
   DCTR retry passed within respective specified TS-09d–u scopes.
   New Window creation during Display absence is controlled unavailable and does not fabricate
   success. Initial headless bootstrap, actual sustained OOM,
   and indefinite resource/CPU limits were not verified.
5. **TS-09e — Actual backend verification: PARTIAL.**
   FreeBSD/Linux disposable Xvfb EOF/recovery, Linux native Wayland and
   separate XWayland, and macOS Cocoa corresponding execution/callback/teardown verification
   are recorded. Each checkpoint is limited to distinct source/profile/failure
   conditions. FreeBSD desktop X11 is unexecuted due to Sonbal authorization limits;
   Xvfb is not accepted as substitute completion. Actual compositor interruption,
   operator UI/input, DRM direct-device, and Windows independent gates
   retain their existing deferred/approval status.

### Overall TS-09 Completion Criteria (Partial Verification; Not Blanket Completion)

These are the overall objectives. Use the completion scope above and actual latest checkpoint results
as evidence for each condition; do not automatically close remaining native/long-duration limitations.

1. Normal fatal and unexpected execution termination of each supported backend are
   distinguished/detected owner-locally, and the Session acknowledges a terminal generation
   only after securing the exact surviving
   recovery owner. Failure notification saturation/loss does not permanently lose
   detection itself.
2. With Display execution stopped, independent LCBS logical access,
   actual Font/Text Layout-based Measure, and safe Window/Widget lifetime changes
   progress without unbounded native waits.
   Native-only functions are distinguished as controlled unavailable/failure without publishing
   false success.
3. When the backend task has already terminated, accurately classify ownership of existing native storage,
   callback borrowing, and Provider leases,
   and prove safe cleanup or minimal isolation. Do not leave a path
   where executor failure alone closes the entire Session
   logical state.
4. Verify bounded retry, stale rejection, current logical snapshot replay, independent Session progress,
   and long-duration resource/CPU limits during DCTR saturation, Display generation replacement,
   and races between restart failure
   and Window retirement.
5. Separately record deterministic Reference/DRM reproduction and actual execution-boundary verification
   for XCB/Wayland/Win32/Cocoa; complete Debug/Release,
   independent testing/architecture and required formal/source mapping
   checks. Do not declare unexecuted native gates complete.

**Exact next resume point:** Follow this document's Current Checkpoint above.
Do not repeat TS-09a research from scratch or invalidate completed TS-09c–u based on historical
unapproved wording. The approved TS-09v scope is the combination of
server termination on the same disposable Xvfb connection while ready capacity is occupied,
and verification of original consumer return/recovery/cleanup. Do not select new generalization
outside this scope, indefinite stress, or interruption of a live desktop/compositor.
[About AD-12](about-dialog.md#ad-12-one-shot-pre-native-about-content-height)
design selection/implementation approval, AD-11c native acceptance, XFS-04 user deferral, and
Windows PAUSED status remain independent.
