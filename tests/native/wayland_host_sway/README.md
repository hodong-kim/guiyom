# Owned headless Sway public-host acceptance

This test uses the existing public Ada Wayland_Host, Runtime, Session,
Menu_View, Window and Action owners. It is not a new product menu or input loop.
Ada owns serialized lifecycle admission. The C adapter owns three independent
Wayland protocol clients (in one process): borrowed host, text-input app and
virtual-device/output-capture control. Only the host client's dispatch enters
Guiyom's exact Turn. Callback qualification/role assignment never dispatches.

The first slice covers real text-input enter/enable/commit and IME done,
a fixed 240x192 menu recognized in actual 1280x720 output capture,
explicit Dismiss/revocation, target retirement and subsequent IME deactivation.
The optional pointer-select mode additionally sends a real virtual-pointer
press/release through the owned compositor to the captured single label row.
Its target is the center of bounded observed label ink inside the popup, not
a guessed viewport coordinate. The ordinary Action must fire exactly once
and the Window must hide without a selection/navigation shortcut.
An independent app receives ordered A/B/C key pairs before the popup, while it
is live, and after target retirement; exact keyboard enter/leave counters must
remain unchanged. Cancellation still delivers no Action.
The live-deactivate mode requests text-input disable while the popup is live,
waits for an actual inactive IME done with advanced epoch, then host policy
invokes the generic revoke_target contract in that dispatch Turn. Compositor
withdrawal plus host retirement must restore baseline and detach the target
before Window destruction. This does not attribute disappearance solely to
Guiyom: deactivation itself can unmap the compositor's popup. Requested logical
Window visibility is logged separately and remains True in the accepted path.
Two retained Action.execute probes verify the host's stale-effect guard only;
they are not actual late native callbacks. No built-in IME observer is implied.
The compositor-loss mode saves the completed baseline/menu captures, then
publishes an atomic exact readiness marker. Only the supervising owner may
terminate its own live Sway process group. The consumer accepts EPIPE/ECONNRESET
as expected transport loss, balances all prepared reads and irreversibly stops
Wayland dispatch/flush with no dispatch stack active. The borrowed displays
remain allocated. A pre-receipt retirement attempt must retain the exact role
and target; only the later explicit terminal-disposal receipt permits local
proxy retirement. Adapter proxies are also destroyed locally before all three
displays disconnect, with mappings released afterward. Post-stop pumping is
local Session/command work only. The supervisor audits the full wire log for
zero outgoing requests after the unique stop receipt; fixture counters alone
do not cover linked product requests. Early compositor death and unknown errors
remain failed containment, not reclamation. There is no post-loss capture.
This qualifies mapped-target loss retirement, not a deliberately delayed busy
buffer or actual late native callback. The distinct late-input mode below covers
one stale pointer sequence; delayed busy buffers, arbitrary callbacks, physical
display visibility and automatic outside-click dismissal remain unqualified. No unsupported
desktop fallback is added. Input devices connect only to the private instance.

Build with the existing canonical installed-SDK fixture:
```sh
ruby tests/native/wayland_host_sdk/build.rb static ABSOLUTE_FRESH_BUILD_TMP_STAGE sway
python3 -B tests/native/wayland_host_sway/run.py ABSOLUTE_STAGE/bin/consumer
python3 -B tests/native/wayland_host_sway/run.py --mode pointer-select ABSOLUTE_STAGE/bin/consumer
python3 -B tests/native/wayland_host_sway/run.py --mode live-deactivate ABSOLUTE_STAGE/bin/consumer
python3 -B tests/native/wayland_host_sway/run.py --mode compositor-loss ABSOLUTE_STAGE/bin/consumer
python3 -B tests/native/wayland_host_sway/run.py --mode late-input ABSOLUTE_STAGE/bin/consumer
python3 -B tests/native/wayland_host_sway/run.py --mode buffer-retirement ABSOLUTE_STAGE/bin/consumer
```
Use the repository's normal target/profile/dependency environment. Building
does not execute the test. Running requires explicitly authorized installed Sway
and an isolated test session; it never connects to an existing desktop socket.
The supervisor creates private runtime/config/artifacts under build/tmp, starts
only headless+pixman with an allowlisted environment, bounds each process group,
and preserves logs, captures and source/build receipts. Partial failures are not
successful ownership reclamation; failed consumers exit under the supervisor.

## Actual pending pointer delivery after revocation

The late-input mode uses the same captured row and independent APP A/B/C keyboard
witnesses. One fixture-owned private HOST queue temporarily holds Guiyom's default
queue; the existing Ada pump remains the only executor/reader. During this hold,
command/Session FDs are omitted from poll rather than spinning on level readiness.
CONTROL sends motion, button press/release and frames, then sync. After its exact
callback, an exact HOST Turn sends a second sync on the private HOST queue.

The completed HOST barrier and a nonempty default queue are necessary but not
sufficient evidence. Before dispatching default events, the same Turn invalidates
the exact old request and revokes its target. First role retirement returns with
the common wl_surface retained through the outer-return boundary. No End_Turn,
after-return progression, owner work, Window destruction or second retirement
occurs before immediate default dispatch. Assertions require one consumed role,
zero target returns and zero Action effects. Only afterward does normal target
retirement destroy the surface. The empty private queue is explicitly destroyed;
unfinished callback/queue ownership remains contained on failure.

The supervisor requires a unique ordered hold/control/barrier/revoke/dispatch
sequence, an undiscarded enter for the exact retained surface, then the same
wl_pointer's actual 2501/2502 left-button press/release inside the post-revoke
dispatch interval. Earlier pointer dispatch, any discarded closure in that
interval, wrong identities, missing/duplicate events and early surface destruction
fail the audit. Required undiscarded native event log lines are emitted at
listener dispatch, not merely socket read. This is actual stale pointer delivery,
not a synthetic Action probe or libwayland dropping a destroyed target. The app's
keyboard focus, restored capture, exact cleanup and checked mapping release must
also pass. It does not claim arbitrary late callbacks or delayed busy releases.

Audit failures override an earlier consumer PASS in the supervisor's final
result. The deterministic main-path regression injects an audit exception after
PASS and requires passed=False/nonzero exit; process launch and settlement are
mocked there, while actual mode runs independently verify owned-group settlement.
Run supervisor units from the repository root with
python3 -B tests/native/wayland_host_sway/test_run.py.

### Causal source basis

This two-client ordering is not a generic promise that one client's sync drains
another client. The reviewed Sway 1.12 / installed Debian wlroots 0.20.2-1 path
synchronously posts HOST pointer events while handling CONTROL requests. Those
requests precede CONTROL sync; only its callback causes the later HOST sync.
Both earlier pointer events and HOST sync completion share the HOST outgoing FIFO.

Primary release source inspected:
- [wlroots virtual pointer](https://sources.debian.org/data/main/w/wlroots/0.20.2-1/types/wlr_virtual_pointer_v1.c),
  motion/button/frame handlers (23-40, 62-77, 101-122);
  [pointer notification](https://sources.debian.org/data/main/w/wlroots/0.20.2-1/types/wlr_pointer.c)
  (71-82) and [cursor forwarding](https://sources.debian.org/data/main/w/wlroots/0.20.2-1/types/wlr_cursor.c)
  (718-723, 797-813) synchronously emit signals.
- [Sway 1.12 cursor](https://github.com/swaywm/sway/blob/1.12/sway/input/cursor.c),
  [default seat operation](https://github.com/swaywm/sway/blob/1.12/sway/input/seatop_default.c)
  and [pressed seat operation](https://github.com/swaywm/sway/blob/1.12/sway/input/seatop_down.c)
  route normal surface motion/press/release to
  [seat pointer notification/send](https://sources.debian.org/data/main/w/wlroots/0.20.2-1/types/seat/wlr_seat_pointer.c).
- [Wayland 1.26.0 server](https://sources.debian.org/data/main/w/wayland/1.26.0-1/src/wayland-server.c)
  executes mutable signal listeners synchronously (2548-2581), dispatches requests
  in order (411-502), and posts sync done (1100-1115).
  [Connection transport](https://sources.debian.org/data/main/w/wayland/1.26.0-1/src/connection.c)
  appends closures to each connection's outgoing FIFO (1431-1460, 570-602).
- [Wayland 1.26.0 client](https://sources.debian.org/data/main/w/wayland/1.26.0-1/src/wayland-client.c)
  queues incoming events by proxy queue (1666-1677); dispatch_event validates,
  logs and immediately invokes a live listener (1703-1734). Destroyed/listenerless
  events log discarded; unknown/zombie events may log discarded during reading.
  The audit rejects both, and uses the actual # object-ID syntax.

These facts are conditional on the normal focused surface route, no consuming
binding/custom grab and no fatal transport error. The runtime exact undiscarded
event witnesses reject an unmet route rather than treating pending-any-event as
proof. Other compositor/toolkit behavior is not inferred from this test.

## Real mapped-buffer retention and release callback lifetime

The buffer-retirement mode deliberately separates two claims:
1. The original single-use 240x192 SHM buffer is genuinely retained by the
   reviewed pixman texture path while the input popup is mapped.
2. An actual release callback is held in the HOST default queue after role/common
   native retirement; its slot lease and target cannot settle inside that Turn.

A successful visible capture and a normally dispatched HOST default-queue sync
precede retirement. The audited original attachment has no replacement, detach,
destruction or HOST release before this fence. Absence of a callback alone is
not ownership proof: the pinned source chain below establishes that pixman wraps
and locks the original SHM until texture destruction rather than copying it away.

With the existing default queue held, three separate public operations make
retention nonvacuous: revoke/role consumption plus outer return; common surface
consumption plus outer return; then another explicit target-retirement attempt.
Only this third attempt has passed both earlier native-return gates, and it must
still leave return_attempted=False. A private same-HOST sync then bounds actual
queued release delivery. Pending-only default dispatch performs no new read.
The supervisor requires the exact live, undiscarded HOST wl_buffer.release
inside that interval. Another target-retirement attempt in the same Turn must
still refuse return because the released slot's lease cannot settle until the
callback's outer return. After-return settlement followed by explicit progress
returns the target exactly once. Window remains logically live until this
isolated native lifetime proof completes; no extra facade-cancellation claim is
made. Focus, restored captures, no Action effects and checked mapping cleanup
remain required.

### Connection-qualified trace identity

Independent clients reuse numeric protocol IDs. The first candidate completed
its product assertions but correctly failed the initially numeric-only audit
because a CONTROL buffer had the HOST buffer's number. That failed receipt is
preserved; no retry, dummy allocation or ID padding is used to avoid collisions.

In this mode only, the existing APP and CONTROL clients own named queues
Sway App and Sway Control. Scoped display wrappers create registry/bootstrap
sync on each queue; ordinary constructor inheritance carries binds and children.
The original display queue is never mutated. Exact child queue pointers are
checked, including all foreign buffers. The same single Ada pump dispatches and
prepares those queues; this is not another event loop. All HOST buffer creation,
attachment, release and destruction checks require the actual Default Queue tag.
Equal foreign numbers are valid only under their distinct proven queue tags.
Foreign captures must be complete; allocation/destruction/reuse is frozen over
the audit interval. Children are consumed before owned queue destruction and
display disconnect, including known partial-open cleanup.

### Source-dependent platform qualification

This mode fails closed outside the reviewed source/renderer route. It records
the owned live Sway executable and loaded object paths, device/inode identity,
installed package checksums, versions and SHA-256; it re-pins the live executable
and mappings at the interval's end. Each pin has one five-second monotonic budget
shared by all package-query subprocesses, and each object is limited to 16 MiB.
The read itself is bounded to limit+1 bytes, then observed oversize/changed length
is rejected before hashing; before/after identity checks remain. Timeout,
exhausted budget, concurrent growth/shrink or identity mismatch refuses evidence. The selected Debian versions are sway1.12-1,
libwlroots-0.20 0.20.2-1, libwayland-server0/client0 1.26.0-1 and
libpixman-1-0 0.46.4-1+b2. Startup must show exactly one pixman renderer.
Sway's compile-time wlroots0.20.0 startup string is not used as the loaded
runtime patch-version witness. This pin is test evidence, not a product
dependency policy or a claim about every Sway installation.

Reviewed primary source:
- [pixman texture import/destruction](https://sources.debian.org/src/wlroots/0.20.2-1/render/pixman/renderer.c/)
  wraps original bits and locks the source (244-274), then unlocks on texture
  destruction (83-89). [Client buffers](https://sources.debian.org/src/wlroots/0.20.2-1/types/buffer/client.c/)
  own that texture; [scene rendering](https://sources.debian.org/src/wlroots/0.20.2-1/types/scene/wlr_scene.c/)
  reuses it rather than a hidden upload copy (1194-1198).
- [Surface state](https://sources.debian.org/src/wlroots/0.20.2-1/types/wlr_compositor.c/)
  retains the wrapper until null/replacement/common destruction (407-445,
  724-757); ordinary frames do not release that texture.
  [Last buffer unlock](https://sources.debian.org/src/wlroots/0.20.2-1/types/buffer/buffer.c/)
  synchronously emits release (55-72), and
  [SHM release](https://sources.debian.org/src/wlroots/0.20.2-1/types/wlr_shm.c/)
  sends the actual event for a live buffer resource (299-304).
- [Sway input popup](https://sources.debian.org/src/sway/1.12-1/sway/input/text_input.c/)
  uses the root popup layer, not saved view-content snapshots (520-528);
  role destruction immediately destroys that scene tree (455-466).
  [Role resource destruction](https://sources.debian.org/src/wlroots/0.20.2-1/types/wlr_input_method_v2.c/),
  recursive scene destruction and common surface destruction synchronously drop
  those references. [Pixman passes](https://sources.debian.org/src/wlroots/0.20.2-1/render/pixman/pass.c/)
  finish input access synchronously (39-200). Under the single-use/completed-
  capture restrictions, release is posted before the later HOST sync; the
  positive pending-only release witness remains mandatory.
- [Debian Sway patches](https://sources.debian.org/src/sway/1.12-1/debian/patches/)
  change only completions/meson.build and config.in, not the reviewed C paths.
  Debian/upstream1.12 text_input.c are byte-identical, 24,111 bytes, SHA-256
  9f9a35209ea4a101efe9defafd15afa850519d835ac8aa2a24a97ff8e3fdd846.
- [Wayland client1.26](https://sources.debian.org/src/wayland/1.26.0-1/src/wayland-client.c/)
  constructor children inherit factory queues (490-503, 554-567); wrapper docs
  and implementation (2743-2818), plus roundtrip_queue's own wrapper/sync pattern
  (1466-1472), justify scoped construction. Outgoing debug uses the sender queue
  (937-946); incoming dispatch debug uses the actual dispatch queue (1717-1718).

The mode does not force the compositor to retain a buffer after native detach,
cover shared buffers on other surfaces, GPU/renderer-loss behavior, arbitrary
external holders, out-of-order multiple buffers or unbounded server delay.
Controlled-peer tests retain their distinct saturation/out-of-order/failure
coverage. No private product API or production owner changes are introduced.

## Checked local mapping release

The narrow C helper releases existing image pointer/size fields only after
munmap succeeds; it adds no mapping registry or independent lifetime owner.
Ownership is published immediately after mmap, before fallible protocol setup.
Capture replacement consumes its buffer separately and never clears a failed
mapping. Final cleanup may release other independent images, but retains the
fixture and failed mapping fields on any failure and reports containment, not
successful cleanup. No production failure path retries the unmap.

A standalone unit needs no compositor or Wayland library:
```sh
cc -std=c11 -Wall -Wextra -Werror -O0 tests/native/wayland_host_sway/test_mapping_release.c -o ABSOLUTE_FRESH_BUILD_TMP/test_mapping_release
ABSOLUTE_FRESH_BUILD_TMP/test_mapping_release
```
Repeat with -O2. A refusing callback simulates release failure without changing
the actual mapping: fields remain exact and the memory remains writable, then
the test owner explicitly cleans it up. Separate checks cover successful actual
munmap, empty ownership and inconsistent inputs. This is a helper failure seam,
not injected kernel failure across every protocol-setup branch.

## Pinned test-only protocols

Original copyright/license notices remain inside each XML. None is added to
production protocol generation. These files provide ABI declarations only.

- wlr virtual pointer and screencopy:
  https://github.com/swaywm/wlr-protocols/tree/b010a03648b88d143236de193bddbfea0c08bc84/unstable
  - virtual pointer SHA-256:
    3ff6d540be0bc5228195bf072bde42117ea17945a5c2061add5d3cf97d6bb524
  - screencopy SHA-256:
    0f50f6187965b02782a12ba346ad950d6031454f6af6e1ac5b341a279ef16d56
- virtual keyboard:
  https://github.com/swaywm/wlroots/blob/0855cdacb2eeeff35849e2e9c4db0aa996d78d10/protocol/virtual-keyboard-unstable-v1.xml
  SHA-256:
  7ad7870003ecd592cae47dc19d277a609b7f18fd7b7be012623cf3225a7294f5

The existing pinned input-method-v2 XML is reused from tests/platform.
xdg-shell and text-input-v3 come from the selected installed wayland-protocols;
the staged build receipt hashes their exact bytes and the scanner executable.


## Constrained-output finite-list selection (slice A)

The separate scroll-select mode uses only the installed SDK's public exact
Menu_View Scroll_Overflow construction and existing caller-semantic navigation.
Its immutable model has 256 enabled Actions, two disabled Actions and two
separators in the C2k order. The model is released after construction; 258
independent immutable callback payloads and Action holds remain alive until
all destruction callbacks settle. --item 1..256 is the independent expected ID,
never the observed ID. First/Next or Last/Previous reveal does not inject native
keyboard input, execute an Action, request repaint or transfer application focus.

This representative scene has a 320x240 headless output, 240x192 popup, and a
real test-application text cursor rectangle at 20,20 (2x20). Actual popup bounds
are discovered in compositor pixels, not assumed from that anchor. The entire
240x192 rectangle must be present within the output. A deliberately rectangular
magenta focus cue must have exactly one closed outer perimeter and positive
enclosed ink. The test does not claim complete glyph outlines or inspect private
Widget geometry. Unrelated scrollbar chrome outside the cue is permitted.
The actual pointer hit lies strictly inside the captured cue. Only the separate
Action callback payload matching the requested ID, once after Hide, proves
selection; a stale/wrong/duplicate Action is terminal failure, never retried.
The shape predicate alone does not establish latest-frame identity.
All three app-key witnesses retain enters=1/leaves=0. Existing target/role,
outer-return, mapping and 258-payload destruction checks remain mandatory.

Build the canonical installed-SDK fixture as above, then run:

    python3 -B tests/native/wayland_host_sway/run.py --mode scroll-select --item 128 ABSOLUTE_STAGE/bin/consumer
    cc -std=c11 -Wall -Wextra -Werror tests/native/wayland_host_sway/test_capture_cue.c -o build/tmp/sway-cue-test
    build/tmp/sway-cue-test

The tiny capture_cue.h is fixture-only raster classification, not a new menu
framework or public observation API. Its deterministic tests reject open,
cropped, multiple or interior-corrupted cues, crossed edges, empty/oversized
layouts and undersized backing storage, and accept unrelated chrome,
padded stride and inverted captures. Source pins are checked at both ends.

### Preserved limits and failures

The initial real cursor at 100,100 did NOT fit automatically on 320x240: retained
capture99 shows only 220x120 pixels at 100,120..319,239. Changing the deliberate
test-app cursor to 20,20 validates a fitting scene, not general placement or
all-small-screen support. The ID128 classifier initially rejected unrelated
black scrollbar arrows despite a complete cue; that failed receipt is retained
and the corrected classifier explicitly tests unrelated chrome.

Failed-consumer containment also exposed a Sway 1.12-1 listener defect:
owned PID 475474's saved core stack enters wl_list_remove from Sway+0x3fd9c,
through wlr_surface_unmap and wlr_input_method_v2_send_done during client
destruction. Exact stripped-ELF disassembly maps these call sites to
input_popup_set_focus and the text-input destruction route. The reviewed
Sway source removes the focused_surface_unmap link then returns for an
unsupported/inert focus surface without reinitializing it; later removal uses
the cleared link. This is high-confidence external-compositor attribution,
not a debugger-symbolized source stack or a product workaround.
Primary source: [Sway input-popup focus](https://sources.debian.org/src/sway/1.12-1/sway/input/text_input.c/),
[wlroots xdg-surface lifetime](https://sources.debian.org/src/wlroots/0.20.2-1/types/xdg_shell/wlr_xdg_surface.c/)
and [Wayland list removal](https://sources.debian.org/src/wayland/1.26.0-1/src/wayland-util.c/).
Exact five
runtime object pins, raw logs, core metadata and disassembly are preserved in
build/tmp/sway-scroll-failures-v1. Consumer87/Sway-11 receipts remain failed;
settled groups do not mean a clean compositor exit. The supervisor now refuses
an unexpected compositor exit even after consumer PASS; only an exact recorded
owned loss injection additionally permits SIGTERM. Earlier failures remain
primary rather than being overwritten by a later missing audit or exit.
A retrospective check of the 22 previously accepted canonical late-pointer and
buffer-retirement receipts found Sway exit0 throughout, so those runs remain
valid under this stronger exit check. No compositor patch,
system configuration change or upstream report is part of this work.

Slice A proves caller-navigation reveal plus actual pointer identity, NOT
all-item wheel reachability, physical-keyboard menu navigation, clipping
correctness or disabled-hit/cancellation behavior for this larger real menu.
The separately reviewed slice B must cover native axis-driven automatic
publication, forward/reverse wheel evidence, disabled/separator hits,
nonvacuous clipping and press/Dismiss/late-release cancellation.

### Bounded canonical campaign

The retained build/tmp/sway-scroll-campaign-v2.py driver runs 256 fresh
one-shot selections per profile plus six existing modes per profile, sequentially.
Its reviewed budget is 1200 seconds including metadata and cleanup, a 90-second
individual client ceiling, a 1GiB between-case artifact threshold including
4MiB reserved metadata, and at least 2GiB free admission. The fixed artifact
inventory bounds one-case threshold overshoot below 64MiB. A process-local
16MiB RLIMIT_FSIZE is inherited by only the owned test children. Budget or
file-limit failure stops the campaign without retry. The supervisor remains
the sole owner of process settlement; no extra GUI loop is introduced.

Optional internal execution_deadline clamps metadata/startup/client phases.
Metadata queries use only the remaining shared budget, hashes stream bounded
chunks with 256MiB object admission and before/fd/after identity checks.
A 30-second reserve covers source re-pin and owned-group settlement; final wall
time is checked independently. The driver freezes source/stage hashes, checks
each exact owned group is gone, maintains its FD baseline, and independently
audits all observed IDs, raw pointer/key events, cue pixels and unique stages.
These are bounded fresh-owner tests, not same-owner indefinite-liveness or
heap-leak claims. Full canonical all-ID acceptance is recorded in the roadmap,
not implied by the representative samples.


## Native wheel automatic publication (slice B1)

The separate scroll-wheel mode uses the same public finite 260-row model and
fitting 320x240 scene. It sends one combined virtual-pointer axis_discrete
request per direction (vertical value +10/-10, discrete +1/-1), wheel source
and frame. It does not call navigation, repaint or sleep to produce a frame.
The initial pointer enters a capture-derived separator point before a CONTROL
sync and an explicit-Turn HOST default-queue sync. Subsequent wheel stages keep
that pointer stationary. Callback bodies record receipts only; the existing Ada
pump remains the sole native dispatcher. These fences qualify delivered input,
not completed rendering.

Public Theme colors expose one green separator and the following non-solid
black glyph motif on white. A complete motif must remain strictly inside the
captured popup. Antialias-only grey rows preserve glyph continuity, but at least
12 dark-core pixels and white gaps/surround are independently required.
Each wheel has a separate 10-second deadline and at most 64 real compositor
captures. Only unique, signed 1..64 pixel translation of the exact full motif
qualifies a changed frame; reverse must equal the original motif. Accepted
captures 10/11/12 are retained. The raw native audit requires the exact HOST
pointer/source/continuous/discrete/frame sequence before each accepted capture
and refuses pointer movement through the entire captured sequence.
The baseline copy is bounded at 307,200 bytes and owned by the native fixture.
No private Widget observation, product API, alternate menu owner or dispatcher
is introduced.

Run with the canonical installed-SDK build:

    python3 -B tests/native/wayland_host_sway/run.py --mode scroll-wheel ABSOLUTE_STAGE/bin/consumer
    cc -std=c11 -Wall -Wextra -Werror tests/native/wayland_host_sway/test_capture_wheel.c -o build/tmp/sway-wheel-raster
    build/tmp/sway-wheel-raster

The bounded candidate pair uses 300 seconds, 256MiB aggregate artifacts,
16MiB per-file cap, 2GiB free-space admission, source/stage rehash and driver FD
balance. It stops at the first failure. This is one forward/reverse wheel step,
not all-item wheel reachability, clipping correctness, disabled/separator hit
acceptance or press/Dismiss/late-release cancellation. Those remain separate
slices, as do general edge placement and trusted outside-action authority.

An initial candidate failed before wheel injection because dark-only band
discovery truncated a real glyph across its antialias-only middle row. The
failed capture is retained and replayed through the corrected classifier.
That failed client's abrupt disconnect again exposed the already-preserved
external Sway listener defect; consumer87/Sway-11 is not a clean result.
The corrected campaign is distinct from that failed attempt, not a claim that
the investigation had no failures.

## Disabled and separator native hits (slice B2)

The scroll-negative mode reuses B1's model, public theme, wheel witness and
single Ada Turn/pump. It clicks one actual cyan disabled-row glyph pixel, then
one actual green separator pixel after scrolling. Retained pre-input captures
10/11 independently verify each colored hit and complete target bounds. The
HOST enter/motion coordinates must resolve to that global pixel; the inferred
popup origin also equals the independently captured popup origin. No private
widget query or new product API supplies hit geometry.

Each real native press/release precedes one non-activating wheel sentinel.
Only the subsequent exact captured translation completes the negative check:
a CONTROL/HOST sync alone is not a Session completion barrier. After each
positive raster witness, the public caller checks Action0, pending/visible,
current request and Host_Running. There is no Hide/reparent/invalidation between
target admission and these checks. Exact native event counts, same pointer and
surface, no intervening focus change, and no motion after press are audited.
The pointer may move between B2 stages, unlike B1's whole-sequence stationarity.

The causal chain is the current Wayland handle_pointer_button/handle_pointer_axis
revision capture and ingest_native_event, discrete Event_Staging ordering,
Session FIFO dequeue -> process_session_event -> complete_delivery, and
synchronous Menu_Item_View.on_clicked -> Menu_View.activate_action_at ->
Actions.execute. See docs/architecture/runtime-model.md's native-observation
staging contract. The frozen SDK source manifest pins these implementations;
terminal delivery failure or input reset is not successful progress. A later
wheel cannot overtake an admitted button on this unchanged target. Unlike an
enabled-item probe, the sentinel cannot hide an earlier erroneous Action.

Use run.py --mode scroll-negative with a fresh canonical installed-SDK consumer.
The same 10-second/64-capture per-stage and 300-second/256MiB pair bounds apply.
Reverse and post-dismiss images equal their baselines; all 258 payloads retire
and the application retains keyboard focus. This covers exactly one disabled
row and one separator in the fitting scene, not every negative row, clipping,
press/Dismiss/late release, general placement or outside-action authority.

## Nonvacuous top viewport clipping (slice B3)

The scroll-clipping mode reuses B1's three stages and native fence/pump. One
combined wheel axis_discrete(value 30, discrete 3) moves content 120px; the inverse
restores it. A separately retained positive glyph motif stays fully inside and
must uniquely match that actual displacement. Another earlier positive ink band
straddles the known viewport top after projection. At least four dark pixels
must project on each side: inside pixels match the translated source exactly;
outside pixels equal PRE-scroll padding and differ from the projected source.
The complete checked padding strip must remain byte-identical. Disappearance
alone, a blank strip or a requested scroll amount is never sufficient.

This is a source-pinned fixed-scene boundary, not a public geometry API:
Menu_View.on_arrange owns the four-unit root inset; Scroll_Area.on_arrange places
its viewport at (0,0). Public Window.get_scales proves display 1/1 at each accepted
stage. Actual captured popup bounds 240x192 agree with the HOST pointer-derived
origin, so this scene's viewport top is popup_top+4. The flat Action/separator
model and default construction have no compact Back chrome. No private Widget
inspection or copied private C2k geometry is used.

Buffer scale remains Wayland's default 1 and transforms normal: the raw audit
rejects every buffer-scale/transform/viewport override. SHM allocation roles are
SOURCE-qualified by disjoint sizes, not numeric wl_buffer-ID joins across three
displays. APP/CONTROL image_create sites use 320x240; the public content target
and HOST renderer use 240x192. Every create_buffer request must match one of
those exact offset/stride/format layouts, with positive HOST-size allocation
and popup attach evidence. The frozen SDK/fixture manifest pins those sites.
Unknown layouts or ambiguous motif matches reject the case.

Use run.py --mode scroll-clipping with a fresh canonical installed-SDK consumer.
The fixed pixel buffers, 10-second/64-capture stages and 300s/256MiB pair bounds
are unchanged. Reverse pixels, post-dismiss restoration, app focus, zero Actions
and exact retirement remain checked. This is visual TOP-boundary clipping only:
other viewport edges, off-viewport hit testing, general screen-edge popup
placement, all-item wheel coverage and B4 press/cancel/late release remain open.


## Press, cancel, native retirement, then virtual release (slice B4a)

Use run.py --mode press-cancel with a fresh installed-SDK consumer. The fixture
reuses the existing four-state native fence and serialized explicit-Turn pump;
it adds no dispatch loop, menu framework or product API. Four bounded stages:

1. Move to the owned APP surface and require positive APP pointer entry plus
   APP/HOST receipts with zero buttons.
2. Move to the first enabled row's captured closed magenta cue. Retain that
   immutable ROI/hit and capture settled white hover with positive glyph ink.
3. Send only actual native press3102. Require yellow background and dark ink in
   that ROI. The native audit rejects motion, leave or early/extra buttons from
   settled hover through Dismiss. Pixel audit requires unchanged popup bounds
   and exact red/green glyph coverage from white to yellow, not arbitrary yellow.
4. Public Dismiss, normal revoke/destroy and exact target/role retirement precede
   full restored APP capture. Actual popup attach(nil)/destroy must precede
   CONTROL release3103. Joined APP/HOST receipts and final APP buttons0 are
   required; unconditional Action attempt/effect counters must remain zero.

Button_Base.on_button_press requests Hide_Indicator for pointer focus;
Menu_Item_View draws its focus ring only when focus_visible. Therefore the
pre-press captured cue establishes identity but is not required after press.
The first failed candidate's actual image is preserved and replayed against
this corrected oracle. The positive pressed image, not a HOST sync, proves
the original press reached the widget. Theme changes are caller-public only.

The APP listener observes rather than compensates for release routing. Any APP
orphan button latches a failure; normal bounded cleanup completes before the
failure is reported. Six app keyboard events preserve focus, all258 Action
payloads are destroyed, and callback attempts are counted before guarded Action
execution so rejection cannot mask an invocation. Each stage has a 10s deadline,
appearance stages at most64 captures, with90s cases and300s/256MiB pair budget.
Source/stage hashes,16MiB file limit,2GiB free-space admission and FD balance
are retained; no retry occurs within a pair.

This qualifies only isolated Sway compositor-native VIRTUAL release AFTER
retirement, not hardware input and not a late release reaching a live hidden
Menu_View. B4b remains OPEN: prove already-processed press then prequeued release
processed after Dismiss while old facade/surface remain alive, before explicit
revoke/destroy. Native HOST sync or fixed pump counts alone cannot establish
downstream Session completion. Existing generic late-input and final teardown
are not substitutes. Other compositor routing and outside-dismiss policy remain
separate.

## Processed press and held release through a hidden live facade (slice B4b)

The press-late mode reuses B4a's first three stages, theme, immutable captured
row ROI, actual press and exact yellow/glyph projection. It then establishes
source-qualified Session completion, rather than treating a HOST sync as a
downstream delivery barrier. This is a narrow fixed-scene normal-path test,
NOT a reusable public queue-drain API or wakeup-failure-injection claim.

Before requesting release, public Session readiness is drained and the actual
installed HOST work callback is invoked in its explicit Turn even if its fd
was idle. Its native-staging flush followed by empty Session/command descriptors
establishes quiescence. Poll only observes registered descriptors; it never reads
or writes them, synthesizes wakeups, or interprets poll errors as empty. Drains
are outcome-driven, at most512 callbacks and10s; work quiescence at most64 rounds.
These ceilings are failure bounds, not fixed-count absence oracles.

The existing private barrier queue then materializes exactly one native
release3104 while the HOST default queue, work and Session remain paused.
Public Dismiss commits hidden state without revoking or destroying the facade.
A Session-only drain settles the Hide publication/targeted signals, while native
work remains withheld. The same native target/Window handle is retained, request
qualification stays Current, and retirement/return/Action attempts remain zero.

One deliberate pending-only default-queue dispatch inside an exact Host.Turn
must contain the original HOST release/frame. No native read, roundtrip, nested
dispatch or extra input is performed. The incoming-event whitelist also permits
only buffer release and display delete-id; it does not mistake outgoing requests
for callbacks. No motion, scale/configure, deactivation, additional buttons,
surface commit/attach or role destruction may intervene. HOST work-call count
must remain unchanged from the release request through completion.

Source-qualified admission proof (pinned by the SDK/product-source manifest):

- Window_Impl.commit_visibility_state/apply_visibility updates logical
  visibility/control revision and queues Hide. Session Window_Registry only
  validates that commit/modal gate. Neither writes the native prepared_closed
  alias. Native admission closure and host_input_revision changes require the
  withheld backend work/revoke/scale paths. The original native target remains
  mapped/open with its old revision until the queued release callback.
- Wayland.capture_pointer_revision and handle_pointer_button validate the exact
  borrowed resource/generation/Turn and capture that original revision.
  ingest_native_event and Event_Staging.process_discrete_event flush at most
  three coalesced slots before enqueueing the discrete release. Initial empty
  FIFO and exclusive ingress fit within255 ordinary slots (256 total, one
  reserved). Other FIFO producer sites are Session enqueue/private wrappers
  (not invoked here), native Resource_Pool flush and reconciliation (work held);
  no other backend runs. Buffer callbacks defer redraw but cannot flush it.
- Async targeted/recovery/clipboard/maintenance producers may add signal-only
  readiness. That pulse alone is NOT admission evidence; the preceding source/
  ownership/capacity proof establishes release admission. They cannot remove
  readiness while an ordinary FIFO event remains.
- Events.Queue.enqueue signals empty-to-nonempty and rolls back hard wake
  failure. This case requires the same valid owned wakeup, no fault injection,
  positive readiness and no poll/native/runtime failure. Queue.dequeue consumes
  its wake only at count<=1 under the same mutex. Session dispatch processes and
  completes delivery synchronously before the public callback returns.

Accordingly, positive Session readiness after the native release, at least one
actual public dispatch, and not-ready afterward prove that known admitted release
completed. During this final drain no HOST work or native ingress runs; the old
hidden facade and native popup remain alive. Window input-current checks reject
hidden/stale-revision input before an Action invocation. Unconditional Action
attempts, effects, target identity, work count and sticky failure state are
checked before any explicit revoke/destroy. Only after the completion marker is
the private barrier returned and ordinary retirement resumed.

Both app-button observation and final Action counters remain zero; six app key
events,258 destructors and restored pixels retain their earlier meaning. Pair
budgets remain90s/case,300s/256MiB aggregate,16MiB/file,2GiB free admission,
source/stage freeze and balanced FDs, fail-first without retries. The proof does
not generalize to arbitrary concurrent FIFO producers, wakeup failure, pressure,
physical-after-cancel input or other compositors. B4a covers the separate actual
virtual release AFTER native retirement.

## Clipped top-boundary native hit routing (B3b)

The `clipped-hit` mode closes a distinct input-routing gap left by B3's visual
clipping proof. It uses the same fitting 320x240/unit-scale scene, not arbitrary
screen-edge placement. Public First_Item then two Next_Item operations select
immutable Action3; the closed focus cue binds the entire retained split glyph
to that row before any wheel input. It never invokes Activate.

A real +30/+3 wheel request moves content -120 pixels. A separate fully visible
motif proves translation while the original row's positive dark reference pixels
project across the source-qualified top viewport boundary. The negative target
is an actual retained ink pixel projected into popup padding, where the current
capture must equal original padding and differ from predicted ink. Native
press/release3221/3222 are audited at that exact HOST-local location. Subsequent
wheel3224 moves content +40; its observed raster publication is the existing
B2 FIFO completion witness, not merely a HOST sync or fixed pump count.
At this accepted checkpoint unconditional Action attempts/effects are zero,
the request remains pending and the same target stays current and visible.

Wheel3230 then moves -40, reconstructing the same split glyph and separate
motion witness from immutable source pixels. Only the focus ring may disappear
under pointer modality; neither row identity nor retained ink is rediscovered.
A real positive click2501/2502 at an original dark pixel projected INSIDE the
viewport must select exactly Action3 once, consume the request and Hide.
Finalization requires attempts1/effects1 and258 payload destructors. All stage
surfaces and the actual pointer identity remain equal; the positive interval
rejects any superseding motion/enter/leave or extra buttons. Six app key events
and restored baseline retain their existing focus/lifecycle meaning.

The fixed fixture pins Menu_View's four-pixel inset and Scroll_Area's viewport,
and Widget.find_child_at_retained's visible/live/hit-test child-allocation
boundary checks. This is source-qualified top viewport hit routing, not a
public per-glyph hit-test or generalized clipping API. All four accepted stages
require unit public scales and source-qualified SHM/capture extent evidence.
Budgets remain10s/64 captures per stage,90s/case,300s/256MiB per pair,
16MiB/file and2GiB free admission; frozen inputs, settled groups, balanced FDs
and fail-first behavior are mandatory. No other compositor or physical input
is implied.
