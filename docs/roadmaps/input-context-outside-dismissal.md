# Input-Context Outside Dismissal Roadmap

## Scope

Qualify optional outside-action dismissal for a non-activating input-context
selection popup without taking keyboard focus or consuming, duplicating or
reinjecting the original application's pointer input. This is separate from
ordinary-menu grab/cancellation semantics and from context deactivation.

The current contract is owned by
[Host target authority and fitting](../architecture/runtime-model.md#host-target-authority-and-fitting)
and [Popup interaction policies](../architecture/window-size-control.md#popup-interaction-policies).
This roadmap tracks implementation evidence and remaining work; it does not
advertise a capability that those documents currently mark unsupported.

Nimf, Clair and Cim are outside the permitted modification scope. If a required
observation or lifecycle contract belongs there, specify its exact guarantees
and request operator coordination rather than implementing a toolkit workaround.

## Current Checkpoint

**OD-01: receiver overpaint repaired and automatically reproduced/verified;
paired input acceptance remains incomplete and manual trials paused (2026-11-05).**
The user selected this roadmap again. The existing outside-dismissal admission
conditions remain in force; DD stays paused. No production source or production
native observer has been implemented. The standalone diagnostic prepared below
is not feature support. Current public Menu factories supply explicit
navigation/Dismiss and non-activating construction, not automatic outside-click
observation. The existing Runtime contract already requires a trusted publisher,
complete menu-group coverage, exact target/activation/request identity and a
durable cancellation obligation in the existing request owner.

The initial evidence separates possible mechanisms from qualified support:

- XCB ordinary menus acquire pointer/keyboard ownership and consume a normal
  outside press/release pair. That policy cannot be reused unchanged here.
  XI2 RawButtonPress does not carry event-time root coordinates or target Window;
  querying the pointer later cannot prove the original event's target. A
  synchronous grab/replay alternative would require separate freeze, collision,
  release and delivery proof; it is not the current asynchronous grab path and
  is not an admitted implementation in this work.
- Wayland input-method-v2 input_popup_surface has no outside-click notification.
  Context revocation and pointer leave are not equivalent observations. A host
  adapter must supply independently authoritative coverage; the protocol alone
  remains unsupported.
- Cocoa local/global event monitors are candidate mechanisms, not current
  Guiyom auxiliary support. Delivery scope, monitor lifetime, callback ordering
  and permissions need verification before any capability claim.
- Windows low-level mouse observation remains unqualified. Its documented
  silent timeout/removal prevents the required loss guarantee, as recorded in
  the resumed review below. SetCapture is not global passive observation.
- A participating host can be authoritative for input it actually owns. A
  callback name does not give that host visibility into unrelated applications.
  Narrow application-local coverage must not be advertised as desktop-wide.

The initial matrix is source/protocol evidence. The bounded FreeBSD X11
feasibility measurements below do not qualify native popup acceptance. Linux
X11/Wayland, Cocoa and Windows feature acceptance remain unrun. The bounded
Cocoa tap-only trials below are not feature acceptance. Existing
access restrictions and operator-only tests remain in force; unavailable
automation is not proof of OS impossibility.

### Resumed Publisher Review (2026-11-05)

The retained FreeBSD X11 core and XI2 campaign receipts, witness sources and
binaries, output logs, and currently installed Xvfb/X11/Xtst/Xi inputs all rehash
to their recorded values. This is an integrity recheck, not a new input campaign.
The complete-XI2 coverage counterexample remains; source/binary identity does not
turn the core-only success into desktop-wide support. Recheck receipt:
build/tmp/input-context-outside-v1/resume-review-20261105T0800Z/result.json
(SHA-256 ce345cc92156b5aa2c0e39bc2e3ed2e0a8b0a057c714bb6c2c76ab6835a7444c).

The reviewed Windows WH_MOUSE_LL contract explicitly permits silent removal
after timeout, with no removal-detection API. Its cursor position and timestamp
therefore do not establish continuous coverage; UnhookWindowsHookEx success
also does not prove every already-running callback has returned. This rejects
that mechanism as a qualified publisher under the current loss/return contract,
not every possible Windows implementation.

macOS Quartz CGEventTap is a more specific unqualified candidate than an
NSEvent monitor: listen-only taps cannot modify/divert events, carry event
location and have disabled-event notifications; CFMachPortInvalidate provides
port/source invalidation. Those facts alone do not prove complete event-time
popup-group exclusion, target attribution, dropped-event detection or return of
an in-flight callback. Native receiver, loss and serialized teardown evidence
remain necessary.

The authorized SSH route to the macOS validation host is available. On macOS 27.0.1
(26A434), arm64, a warning-as-error standalone preflight build and run succeeded
under the Mac checkout's build/tmp/. For that exact SSH-launched CLI process,
CGPreflightListenEventAccess() returned False. No access-request API, event
tap, input observation or security-setting change was performed. This does not
describe permissions of Terminal, another process or every native launch route.
The CLI has only linker ad hoc signing (identifier preflight), no bundle or
TeamIdentifier; that signature is not proof of TCC's responsible application.
The current SSH identity inventory reports zero valid code-signing identities.
Do not guess Terminal/sshd attribution or create signing credentials implicitly.
The Mac checkout stayed clean at 20f37f3772c43c975d89e150efc1f46974552083;
no source synchronization or Mac full-regression result is claimed. Evidence:
build/tmp/od01-mac-preflight-QVsaEC/result.json
(SHA-256 990a04136cc9714e3019163a26d4c54e8a0ecd122de4c1546fe755fbf1c75af1).

A separate operator-facing native diagnostic is now prepared at
build/tmp/od01-input-observer-c9I37p/Guiyom OD01 Input Observer.app.
Its bundle identifier is org.guiyom.od01.InputObserver, with an explicit ad hoc
signature and no TeamIdentifier. The frozen CDHash is
e460b2182ef1e8f21941dfe080ada7264e7f6163; executable SHA-256 is
5c1f21eac48cec5ecc63ba9819f6cb26bbd20ff68fbbdec2f7d2b74f9e5b59e2.
Warning-as-error native compilation, pre/post-signing non-observing self-tests,
strict signature verification and independent source review pass. The agent has
not launched its GUI, requested access or observed input. The earlier CLI
preflight does not establish this app's TCC grant. No stable signing credential
was created; rebuilding/replacing this hash-bound artifact requires renewed
identity/access verification.

At preparation time, the user approved the exact app and intended to grant
access manually; the actual OS grant had not yet been verified. Launching the app
or refreshing its status
performs only a permission preflight; separate user buttons request access and
start a bounded stage-one test. The latter
records only six mouse-button down/up types, numeric time/coordinates/button/
window-under-pointer fields, at most 256 records and a 15-second admission window,
with local private results. It observes no keyboard, movement, text, titles or
application names and transmits nothing. Input Monitoring itself grants broader
OS access than that mask. Main-runloop stalls can delay actual invalidation;
receipts separate that elapsed time and retain uncertainty. Independent receiver,
complete popup-group/presentation and comprehensive loss qualification remain
unimplemented, and the diagnostic explicitly reports them unproven.

Preparation receipt:
build/tmp/input-context-outside-v1/resume-review-20261105T0800Z/prepared-app.json
(SHA-256 bf78f2c1ce7ac128911a0c1a461b2a8c85370fb21c45a05069b5c06b95a0f10a).
The Mac artifact directory retains source, README, build/self-test/signature logs
and manifest.sha256. The Mac source checkout remains clean; all artifacts are
under its build/tmp/. Full project regression and native input were not run
during preparation.

### Bounded macOS stage-one results (2026-11-05)

The operator subsequently reported permission enabled and the exact app showing
preflight true / idle, then performed owner-started bounded trials. The original
frozen executable SHA-256 still matches the preparation receipt. No additional
Terminal/sshd permission or observer rebuild was performed in this work.

The first supplied deadline receipt,
tmp/od01-C416A477-EF3B-4A86-B0B8-50F9AE0CB14E/result.json beneath the
Mac artifact directory above, contains one down/up pair and two callback
entries/returns. SHA-256:
2d502627d5032fd20b9adbd019557566f3c011e12ac64afff83ea106613f2dcb.
A later trial instructed three clicks; this is not an independent statement
of how many clicks the operator actually performed. Its receipt,
tmp/od01-3E3D7DF7-F138-4835-8F0F-4504086D9F71/result.json, records three
left-button down/up pairs and six callback entries/returns. SHA-256:
04af8b7fa59e4ce4a2188eaf8e5ef12466931b7802fe54d61d1bd53a732824e2.

Both receipts report session/headInsert/listenOnly, deadline stop, a 15-second
admission window, final callback depth zero, callback return before invalidation,
tap/source invalidated and teardown_safe true. Actual invalidation elapsed times
were respectively 15.001347666 and 15.003479417 seconds; the admission deadline
is not a hard real-time invalidation guarantee. Disabled-event and polled-loss
counters are zero, but global_dropped_events remains unknown. Every recorded
window_under_pointer is zero, so these trials supply no receiver attribution.
The independent receiver and popup-group/presentation stages are unimplemented;
receiver delivery, complete loss detection and production support remain unproven.
This is bounded mouse-button observation and reported teardown evidence, not
proof of original-app delivery, continuous focus, event-time target classification
or outside dismissal. No production or sibling source was modified.

### Prepared independent receiver (2026-11-05)

A separate own-view Cocoa diagnostic is frozen at
build/tmp/od01-own-view-receiver-IPpd3y/Guiyom OD01 Own-View Receiver.app.
Source SHA-256:
2b3f8373595253220f12cc85066bc2f044c035ce85739af7199cf73832ff84d1.
Executable SHA-256:
65224480e958dca4997a97b2dcc3c0a7076a41b02634289a6ce8bf08e3928594.
Its directory contains README, compiler/self-test logs, preparation.json and
manifest.sha256. Preparation receipt SHA-256:
4b3204f144e369bc2ed3c6a19be5c7be27340c80f12624d155226b3a44a2d082.
Manifest SHA-256:
ca79177d364b8e555b61fe4fcbd6f0de5229eb5f417e44aa89f01304b98a5822.

Warning-as-error ARC compilation, non-observing helper/persistence self-tests,
plist/manifest checks and independent source review pass. Self-tests cover
deadline/cap/stop, post-stop uncertainty, first-error preservation and private
0700/0600 output with atomic rename and file/directory fsync. They do not execute
NSApplication or native input. The executable has only linker ad-hoc signing;
resources/plist are not signature-bound and no signing credential was created.
GUI launch, actual delivery and native Close/Quit paths remain unrun.

One main-loop owner records only six mouse-button event types actually delivered
to its own test view: 15-second admission, 256 records, ten runs per launch.
Start is explicit; no global monitor, permission request, keyboard/motion capture,
injection or replay exists. Records retain scalar native event facts, not borrowed
event objects. Native NSEvent seconds and callback monotonic nanoseconds are
separate; no clock equivalence or CGEvent timestamp is asserted. Reentry, clock
and native-accessor failures retain capture uncertainty independently of the first
stop reason. Persistence failure retains the buffer and prevents ordinary exit.
Callback body exits and later timer settlement do not prove independent native
dispatch return or Window destruction. An unused failed clock sample after
admission closes may remain unmarked; it cannot admit another record.

### Receiver rendering failure and automatic repair (2026-11-05)

The later Observer receipt
tmp/od01-0B48101A-089D-43CC-A33A-FF3D20856460/result.json under the original
observer directory records three left-button pairs, six returned callbacks,
deadline stop and reported safe teardown at 15.001404666 seconds. SHA-256:
a26ed52963565330f6941e65ed0b71ba0b852b5f742ee6d52e5a12afea6498db.
The original receiver directory contained only four earlier self-test receipts,
not a receiver run or pending-result directory. This is missing receiver evidence,
not a zero-event delivery result or successful paired acceptance.

The operator's full-window screenshot showed the blue test view covering the
status and Start/Stop controls. This was a diagnostic drawing defect, not window
occlusion or an operator error. Native automatic reproduction found the default
NSView clipsToBounds false; filling the supplied dirtyRect painted outside the
receiver's nonoverlapping frame. The repaired receiver explicitly clips and
intersects its fill with its own bounds. The old artifact is retained but
superseded for future trials; neither the approved Observer nor product sources
were changed.

The repaired app is frozen under
build/tmp/od01-receiver-renderfix-GvAVQH/.
Source SHA-256:
c1483b6625ea9c8efb45a28685161d58cec116d1cfb13ed652bcea86f22a321f.
Executable SHA-256:
67f88d16e9d9a9fd34a7ed9431a645e60463dd543a032b4f1fbfba284d239cdd.
Preparation receipt SHA-256:
9723fb46a0ffb098df38cc2e9f2bdfd8c938ddcdd6eb948461d28b92052e8037.
The directory retains source, README, build/self-test logs, ui-fixed and
ui-legacy receipts/images and manifest.sha256.

Warning-as-error compilation, nonobserving helper/persistence tests, independent
source review and direct own-render image review pass. The same nonvisible native
content-view harness reproduced blue overpaint across all 384800 sampled upper
pixels in the legacy negative control; fixed upper overpaint was zero while
187600 sampled lower test-area pixels remained blue. Status and both buttons
have visible text and correct geometric hit targets. The receipt verifies idle,
zero runs/records, no timer and an invisible window. It neither calls Start nor
injects events, captures the desktop, changes permissions or observes input.
The opaque preview adds an explicit white background to native cached content;
it is an own-view rendering, not an on-screen screenshot.
Fixed UI receipt SHA-256:
f46a7873697dd8a63dc507f3dd639db7de2539b646a56d9fa8a39e42f89abb64.
Legacy negative-control receipt SHA-256:
c0404f4a58a9efbdc6c9aab5db406ad60de25cdb12785d44409b33ef17fe3521.

### Offline receipt comparison (2026-11-05)

The standard-library-only bounded comparator and tests are retained at
build/tmp/od01-receipt-compare-m73w8vt9/. Comparator SHA-256:
a8472e6481b647efde1bc5fac2454d07ef6f2748e89b7ad96f7210a829953ac5.
It rejects malformed/duplicate-key/nonfinite/oversized input, validates each
receipt's own schema and timing, and distinguishes payload concordance from
same-run identity, event identity, complete delivery and product acceptance.
Missing Receiver evidence is INCOMPLETE with unknown count, never zero events.
Empty or other matching payloads do not establish the intended three-click trial.

Independent source review and 24 synthetic-JSON unit tests pass, including a
native FreeBSD rerun. No application, native event or monitoring was started.
The exact later Observer bytes rehash to a26ed529... and validate as six recorded
events; with the missing Receiver, the actual comparison exits 2 / INCOMPLETE,
concordance null and same_run_proven false. The retained actual-comparison.json
SHA-256 is 85cf7062bd284dd5729ebe819981e86ddfe37bd1f45b0cc2eda2a220caf72ce1.
The initially unavailable sha256 shell command was replaced by Python hashlib;
the subsequent digest and real-input-file comparison checks completed. This is
offline receipt validation, not a new input trial.

**Exact resume:** remain in OD-01. Manual trials are paused; do not request more
operator actions in the current session. Continue only nonobserving preparation
and stored-receipt validation. A later explicitly coordinated trial must use the
repaired receiver, preserve the existing Observer, and retain both result paths.
No paired delivery acceptance is established by UI rendering or matching event
counts alone. Native timestamp equivalence, exact event identity, continuous
focus, global loss and complete popup-group classification remain unproven.
Before OD-02, separately select the concrete publisher/use case and complete
its qualification. Automatic outside dismissal remains unsupported. DD stays
paused, and Nimf, Clair and Cim remain unchanged.

### Maintainer Decision and Resume Conditions (2026-11-05)

Keep cancellation limited to authoritative input-context notifications and
existing explicit dismissal. Generic outside-click detection remains unsupported.
Do not add incomplete global observation, pointer/keyboard grabs or click replay.
Do not create a cooperating-application API before a real publisher and required
use case are confirmed. This decision adds no production implementation and does
not broaden any existing backend capability.

Retain this roadmap and its negative evidence. The later request resumes OD-01
evidence review as recorded above; production outside-dismissal implementation
remains deferred pending a qualified publisher and concrete use case. DD remains
separately paused. Nimf, Clair and Cim are not modification targets.

Resume implementation only when a concrete publisher and use case are identified
and the maintainer selects that implementation scope. Before implementing a path:

- State its actual application-local or desktop-wide coverage, prove event-time
  target/coordinates and complete popup-group exclusion, and keep unrelated-app
  clicks unsupported unless independently observable.
- Bind observations to the original host activation/request and Guiyom
  presentation/generation. Preserve original input delivery and focus, one
  selection/cancellation winner, loss notification and acknowledged removal/
  return barriers. Re-run stale, failure, ownership and native acceptance gates.
- Qualify Cocoa/Windows mechanisms on their real platforms before adding them;
  their current untested state is not a support claim or proof of impossibility.
  Respect the preserved permission/operator boundaries. If a sibling-project
  contract is needed, report the exact guarantees and obtain coordination first.

Until those conditions are met, do not start OD-02 or infer permission to resume
DD or modify a sibling repository from this roadmap.

### Bounded X11 RECORD feasibility (2026-11-05)

A private authenticated FreeBSD Xvfb advertised RECORD 1.13. A separate
native witness then created two owned X clients and recorded only delivered
core ButtonPress/ButtonRelease while the second client independently received
one synthetic pair. Target, root, timestamp, coordinates, detail and state
matched. Start/End receipts, observer disable/free, owned window/connection
cleanup and server exit were verified; the repository remained unchanged.
The before/after focus samples matched. This is not continuous focus evidence,
real desktop input, complete application coverage or qualified popup support.

Artifacts: `build/tmp/input-context-outside-v1/xrecord-core-at4uxl1r/result.json`
(SHA-256 `8b83efe33266aeea1c92973c8b49273156971189366764c04062a4dfbfd37e8c`).
The exact independently reviewed C witness was
`f2cb54394df67197acc64dc90c4c71cc0185d266e09534e3492e6ba3f704f46d`;
compiler exit was zero with no diagnostics.

The matched XI2-only campaign completed on the same pinned private Xvfb and
installed XInput2/RECORD libraries. The independent recipient received both XI2
button events with the expected target/coordinates, with no core button events.
RECORD selected core ButtonPress/Release and GenericEvent, yet returned zero
recorded chunks through its acknowledged EndOfData. This is a concrete coverage
counterexample on this server, not a claim that every X server is incapable.

Artifacts: `build/tmp/input-context-outside-v1/xrecord-xi2-cnr_a3c4/result.json`
(SHA-256 `5934bd77b57a59f77cdbe0b5a86f6b67bc2e357571298c59cedddecf40856a2e`).
The independently reviewed C witness was
`36327d4e5b7877b7d23f2d12399f294b992cabca9d352913edf4ce35a7766d52`;
compiler exit was zero without diagnostics. Measurement completion is not a
positive feature test: complete RECORD XI2 payload and production support
remain false. Both native campaigns used only owned windows, synthetic input
on private authenticated servers, and verified owned-process cleanup.

Installed `xXIDeviceEvent` places coordinates after the first 32 bytes. RECORD
device ButtonPress has only time/detail validity; later QueryPointer must not
substitute for missing event-time coordinates. Separate asynchronous recording
also supplies no application-processing acknowledgement or Guiyom presentation,
activation and request binding. Do not add a production RECORD observer or claim
arbitrary-application coverage on the strength of the core-only success.

Application request/activation remains host-owned. Guiyom owns Menu presentation
and Window generation/retirement. A late observation must not simply invoke
public `navigate(Dismiss)`, which captures the current presentation at call time
and can therefore dismiss a later Show. Both original authority domains must
be revalidated at effect; the observation is not new authority. Wayland's
borrowed Host facade already requires host qualification and request consumption,
but has no outside observation event or protocol guarantee.

The unresolved technical prerequisite is the publisher scope. A participating input host
may report clicks that it actually owns, but cannot promise unrelated-app input.
An arbitrary-application path needs a backend/compositor publisher with proven
event-time provenance and complete coverage, an explicit loss signal and an
acknowledged removal/return barrier. No such publisher is currently qualified.
Keep automatic outside dismissal unsupported until that contract is available;
do not create a callback API that merely moves the missing guarantee to its
caller. Cocoa has only the bounded tap-only evidence above; Windows native
feasibility remains unrun, not disproved, and Wayland input-method-v2 still supplies no outside event. Existing platform
access restrictions remain binding. No sibling-project change is authorized.

## Work Packages

- [ ] **OD-01: authority matrix.** Complete source-level owner mapping and
  bounded native feasibility checks for X11, Wayland, Cocoa and Windows. Distinguish
  implemented, observed, untested, permission-blocked and unsupported scopes.
- [ ] **OD-02: minimal qualified path.** Reuse the current request owner, exact
  presentation identity, Dismiss and retirement. Selection and cancellation
  have one terminal winner. At effect time, revalidate and consume the same
  exact target/generation, committed activation and pending request under the
  existing owner's admission/LCBS rules. Foreign effects run outside LCBS;
  native callbacks do not gain publication authority. DCTR publication and
  EBRA return barriers remain unchanged. Unknown removal or return retains
  existing callback/storage obligations without guessed cleanup or retry.
  Queued cleanup follows selection revocation and cannot hide a newer
  presentation. Retain obligations across wake/queue failure
  and preserve native/Port/callback/DSO return barriers. Ada owns logical authority;
  use native C/Objective-C only where the actual OS boundary requires it.
- [ ] **OD-03: deterministic failure/ownership proof.** Cover stale target and
  generation, repeated Show, owner destruction, delayed observations, selection
  races, queue pressure, failed wake, callback exceptions, partial setup and
  removal/return uncertainty. No Action on cancellation and no retry after an
  ambiguous effect. No mutable global observer, second queue or lifetime manager.
- [ ] **OD-04: native acceptance and duration.** Prove original-app press/release
  delivery and unchanged keyboard focus with independent application/client
  observation. Exercise inside-popup selection, outside actions, drag/release,
  rapid reopen, concurrent targets, connection loss and repeated create/destroy.
  Measure observer overhead and retained resources at large/repeated workloads.
  A bounded synthetic host proves only that host scope, not arbitrary apps.
- [ ] **OD-05: contract migration.** Update the single normative support owner
  only for qualified paths, record exact operator tests for blocked platforms,
  and close the roadmap only when its stated acceptance scope is satisfied.

## Validation and Stop Conditions

Use existing isolated builds, test hosts and exact source/binary receipts. A new
observer must not change ordinary menu behavior, caret placement, popup sizing,
Theme, user logo, Frame or scrollbar appearance. Test unsupported admission before
resource adoption and preserve original exceptions and ownership on failure.

A native witness needs at least two independently observed clients where the
platform permits it: the input application retains focus and receives the exact
original event pair; the popup cancellation runs no selection Action. Screen
position after the event, a hidden popup, or a successful API return alone is
insufficient. Exact stale-generation and pending-obligation tests supplement,
not replace, this native evidence.

Do not bypass platform permissions, inject/replay clicks as a substitute for
observation, or treat timeout/lost hooks as successful coverage. If a required
native test cannot run through the connected tools, provide the operator with
its bounded command, expected evidence and cleanup procedure. No installation,
security-setting change or sibling-project modification is implicit.

## Protocol References

- [XI2 raw event fields](https://xorg.freedesktop.org/archive/current/doc/inputproto/XI2proto.txt)
- [Xlib pointer ownership and ReplayPointer](https://www.x.org/releases/X11R7.6/doc/libX11/specs/libX11/libX11.html)
- [RECORD protocol](https://xorg.freedesktop.org/archive/X11R7.7/doc/recordproto/record.html)
- [RECORD library and valid fields](https://xorg.freedesktop.org/archive/current/doc/libXtst/recordlib.html)
- [Cocoa event monitoring](https://developer.apple.com/library/archive/documentation/Cocoa/Conceptual/EventOverview/MonitoringEvents/MonitoringEvents.html)
- [Windows LowLevelMouseProc constraints](https://learn.microsoft.com/en-us/windows/win32/winmsg/lowlevelmouseproc)
- [Windows low-level mouse event fields](https://learn.microsoft.com/en-us/windows/win32/api/winuser/ns-winuser-msllhookstruct)
- [Windows hook removal and callback lifetime](https://learn.microsoft.com/en-us/windows/win32/api/winuser/nf-winuser-unhookwindowshookex)
- [Quartz event-tap options](https://developer.apple.com/documentation/coregraphics/cgeventtapoptions)
- [Quartz event location](https://developer.apple.com/documentation/coregraphics/cgevent/location)
- [Quartz tap creation and access](https://developer.apple.com/documentation/coregraphics/cgevent/tapcreate(tap:place:options:eventsofinterest:callback:userinfo:))
- [Quartz tap disable notifications](https://developer.apple.com/documentation/coregraphics/cgevent/tapenable(tap:enable:))
- [Mach-port invalidation](https://developer.apple.com/documentation/corefoundation/cfmachportinvalidate(_:))
- [Apple TCC responsible-code attribution](https://developer.apple.com/forums/thread/678819)
- [Apple TCC signing guidance](https://developer.apple.com/forums/thread/125438)
- [macOS Input Monitoring settings](https://support.apple.com/en-asia/guide/mac-help/mchl4cedafb6/27/mac/27)
