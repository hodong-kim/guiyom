# Build System

## Purpose

The Guiyom build system produces target-specific Ada and C libraries without
allowing one source file to be owned by multiple compilation projects.

Build orchestration, including GPRbuild parallelism, is implemented by Rake.
Compilation ownership and library composition are expressed by GPR project
files.  Project-file warnings emitted by GPRbuild are fatal during build tasks.
Clean tasks remove known target artifact directories directly and do not parse
the GPR graph.  This keeps clean usable when project files or generated sources
are incomplete and prevents cleanup failures from being downgraded to warnings.

The default build profile is `debug` for both direct GPR invocation and Rake.
Target OS external values are lowercase and limited to `freebsd`, `linux`,
`darwin`, `windows`, and `android`.

## Non-installed diagnostic observer ownership

`guiyom_diagnostic_observers.gpr` is the sole compilation owner of the explicit
thread-CPU and heap-snapshot helper units used by Demo and tests. Both consumer
projects import it; `guiyom_tests.gpr` excludes those same source files from its
own source inventory. An explicit source-file list prevents importing unrelated
test fixtures merely because the observer project searches test directories.
Objects use the target/profile-specific `diagnostic-observers` directory.

Linux and FreeBSD select the native Ada/C helpers. Other supported target OS
values select the existing unsupported Ada bodies, not a silent substitute
measurement. This project is diagnostic-only and non-installed; the production
object project and SDK do not import it. Ordinary Demo operation is unchanged.
The explicit `--dd08-demo-cpu-probe` and `--dd08-demo-retained-probe` modes are
bounded observations of the actual Demo, not replacements for canonical tests.
Terminal success is emitted only after successful normal application cleanup.

## Descriptor Session source registration contract probe

Run `ruby tests/test_session_event_source_registration.rb` with native GPRbuild
available. It compiles byte-identical production descriptor adapter/spec and the
existing test cleanup helper against scripted Clair/Session contracts, separately
in Debug and Release, under `build/tmp/`. Each profile executes 10,000 mixed
no-acquisition, retained-failure, removal-failure/retry and successful callback
sequences with exact source/call counts. Separate processes prove status failure,
thrown removal and a closed diagnostic sink terminate without unwinding borrowed
stack owners. Source hashes and exact outcome markers are emitted.

This is deterministic adapter/fixture failure-contract evidence, not actual
kernel/Clair rollback-failure injection, native Windows execution, allocation-
failure coverage, heap-leak proof or long-duration acceptance. Canonical full
tests and Ada/C SDK consumers remain separate integration gates. Production
owners may preserve and retry a known-retained cleanup receipt; stack-owned test
fixtures instead terminate before dependent teardown when cleanup cannot finish.

## Focused Resource pool ownership probes

After canonical rake test-build, the built guiyom-unit-tests executable supports
--display-resource-pool-probe for the complete Resource_Pool suite and
--display-resource-transfer-repeat for 100 repetitions of the three durable
transfer scenarios. Use the canonical output-root/profile executable; these
selectors do not replace rake test.

The repeated selector emits 'PASS deferred-transfer iteration' exactly 100
times and 'PASS deferred-transfer repeat 100' once only after successful
reporter checks. Require both marker counts, process/framework success and
unchanged build-input manifests. The scenarios use actual pool/deferred owners,
full-capacity refusal/progress, notification failure and exact generated-handle
revision ordering; 100 bounded repetitions are not a long-duration guarantee.

## Generic native creation probes

Canonical `rake test` automatically registers Native_Creation and
Native_Creation_Session; Linux/FreeBSD additionally registers Native_Creation_Eventfd.
After `rake test-build`, `guiyom-unit-tests --native-creation-probe` runs the first
two suites only. `--native-creation-repeat` runs 1,000 ordinary actual-executor
pending-completion Session cases, checking exact provenance, snapshot watermark and
provider/task ownership balance per iteration. Require exactly 1,000
`PASS native-creation iteration` markers and one
`PASS native-creation repeat 1000`, framework/process success and matching frozen
inputs. The repeated selector excludes the separate one-second allocation-failure
scenario and supplements, never replaces, canonical tests.

Standalone cases exercise exact physical replacement, late/duplicate completion,
serial exhaustion, 1,024-node ancestry/cycle validation, Pending/refused effect and
revision gates, latest hidden intent, immediate-parent consistency and retirement.
The Session fixture uses the existing Reference Backend_Task, not a fake callback
thread. Its capacity variant injects one existing publication refusal (a ready
slot alone is replaceable), then requires the actual consumer capacity-return edge.
Its Storage_Error variant requires the existing recovery owner and real delayed
restoration. The Eventfd test owns the queue exclusively, retains its original
descriptor, substitutes an O_RDONLY endpoint to cause an actual failed write, then
restores the exact endpoint and proves one later durable event transfer.
Synthetic frame metadata is a present-admission oracle, not a pixels/Renderer proof.

Native backend fault acceptance is separate. The owned Wayland `surface` mode
below exercises actual construction-completion notification failure and exact owner
retention. Source review of other backend publication paths is not runtime proof.
Android remains outside supported acceptance: its existing hand-written C/Ada
layout integration needs a separate ABI/ownership correction before claiming this
contract there. No test here enables ordinary borrowed create/present or establishes
compositor focus/selection, 100,000-cycle or long-duration acceptance.

## Private borrowed Wayland test fixture

On Linux/FreeBSD, `guiyom_tests.gpr` compiles the test-only synthetic host/server
fixture and links `libwayland-server` in all applicable test main link contexts.
The production library does not acquire this server dependency. The existing
Wayland client headers/libraries remain the production native dependency.

The private borrowed same-display validation uses `wl_proxy_get_display`,
available since Wayland 1.23. With older headers it refuses the borrowed mode
before installation/native acquisition instead of referencing the missing symbol;
this does not raise the owned-connection backend's minimum by implication.
New headers with an older runtime library still have an ordinary ABI/load
dependency failure, not a runtime capability fallback. See the upstream
[client API](https://wayland.freedesktop.org/docs/html/apb.html).

Canonical `rake test-build` builds `test_wayland_borrowed_probe` on those targets,
and `rake test` includes the regular linked owner fixture. The probe supports
no arguments (regular), `install-unknown`, `removal-unknown`,
`disposal-unknown`, `disposal-deferred-unknown`, `slot-unknown`,
`slot-deferred-unknown`, `slot-scan`, and `repeat COUNT` (1–10,000).
Unknown modes deliberately exit 86 after containment checks. The two disposal
Unknown modes retain the exact active/deferred Resource after an injected owned-fd
close failure. Their fixture obtains a real backing descriptor at or above 64
before adoption and requires non-overwriting exact-number sentinel reuse;
insufficient fixture descriptor capacity fails rather than overwrites a live fd.
Regular runs include 17 binding paths, four uncommitted-SHM disposal paths and
four committed-slot physical lifetime paths. The two slot Unknown modes retain
active/deferred owners after an injected retirement-attach failure. `slot-scan`
tests exact handle generation reuse and measures empty, sparse and actual
1,024-active/511-deferred owner populations with 6,140 real slot leases.
It does not fabricate protocol callbacks or disable the circuit breaker.
Repetition uses one explicit test-host identity issuer; multiple repetitions
compare post-warm-up descriptor counts against the final count. The bounded scan refuses
descriptor limits over 4,194,304 rather than silently truncating observations.
Older-header canonical tests verify actual Unsupported startup and emit a
distinct marker; that is not positive borrowed-mode acceptance. Use an outer
supervisor for native probes: no fixture timeout authorizes unsafe owner release.
These extra probes do not replace canonical `rake test` or compositor gates.

### Private target adoption and cancellation probe

The borrowed executable additionally accepts `target`, `target-repeat COUNT`
(1–10,000), `target-unknown STAGE` (2–7), `target-return-unknown`, and
`target-return-unknown-throw`. Run each under an outer supervisor.

`target` exercises 28 paths: twenty construction/cancellation paths and eight
Running no-role target paths. They cover independent target closure, exact keys,
both callback/outer-return barriers, detached preparation reclamation before later
logical Window destruction, retained retry admission, actual descriptor wake
failure/recovery, real pressure thresholds and hidden snapshot/generation
recovery. Target and buffer settlement must not retry an already-failed host
signal inside the same outer-return boundary. The pressure oracle reaches 511
deferred owners while Running; ordinary destruction crosses the actual 512 stop
threshold, rather than fabricating a full Running array. It proves exact ownership
without enabling native creation, surface roles, content or a public target API.

Require all 28 case markers (20 borrowed-target and 8 borrowed-target-running)
and `PASS borrowed-target-regular` once per iteration, no `FAIL` lines,
successful process completion and unchanged
build-input manifests. For COUNT greater than one, additionally require one
`PASS borrowed-target-repeat COUNT` and one
`PASS borrowed-target-fd-baseline BEFORE AFTER` with equal nonnegative counts.
COUNT=1 emits only the regular case/completion markers. Descriptor equality
and bounded repetition are regression observations, not long-duration or
universal leak-freedom guarantees.

The six allocation-Unknown stages and two return-Unknown modes intentionally
exit 86 after exact retained-owner and no-retry checks. Require the matching
`PASS borrowed-target-unknown stage STAGE` or
`PASS borrowed-target-return-unknown TARGET_RETURN_UNKNOWN[_THROW]` marker.
These outcomes prove fail-stop containment, not successful reclamation.
The extra modes supplement canonical Debug/Release `rake test`; they are not
implicitly included by its ordinary borrowed-fixture registration and do not
replace compositor, focus-preservation or active-IME acceptance.

### Private exact host-role probe

The borrowed executable also supports `role`, `role-repeat COUNT` (1–10,000),
`role-unknown`, `role-retire-unknown`, and `role-shape-unknown STAGE` (1–6).
Use an outer supervisor. Regular role mode has 30 case markers plus two explicit
same-connection successor markers. One separate issuer-exhaustion marker covers
host request/epoch/done bounds. Repetition requires each of the 32 path markers
exactly COUNT times and one terminal `PASS borrowed-role-repeat COUNT FD B-> A`
with equal nonnegative warmed/final counts. A single iteration is not a repeated
descriptor-lifetime measurement.

The eight Unknown/shape modes deliberately exit 86 with exactly one matching
`PASS borrowed-role-unknown CASE`; they prove retained-owner/no-retry/Factory
containment, not reclamation. Tests cover real committed activation traces,
default/selected queues, final qualification/ownership outcomes, partial/throw
paths, Current returned after qualifier stop/target closure, post-acquisition
stop with ordered retirement, actual logical Window destruction inside qualifier
and assigner with an inactive handle but retained target self-pin, empty-lease
stale handling, retained retry barriers, durable wake failure,
connection loss and ordered role/common/target outer returns. A live-transport terminal case uses the existing
exact local-proxy observer and dispatch-free server FIFO watermark to distinguish
local consumption from protocol destructor requests. Queued late event disposal
does not establish concurrent already-selected callback reclamation.

The pinned `tests/platform/linux_freebsd/input-method-unstable-v2.xml` generates
client/server headers under the existing Wayland generated directory and
`test-input-method-protocol.c` under `build/tests/generated/<target>/`.
That C file is test-project-owned, not a production library dependency.
Frozen manifests include the XML, both headers, the actual linked generated C,
scanner and native headers/libraries. No normal borrowed Window realization,
content, keyboard-focus or compositor acceptance is inferred from these probes.

### Private fixed-content integration probe

The borrowed executable additionally supports `content`, `content-repeat COUNT`
(1–1,000), and `content-detach-unknown`. These are separate supervised native
probes, not implicit canonical `rake test` coverage or public SDK entry points.
Use the actual profile's executable after canonical `rake test-build`.

Each content iteration completes twenty cases: default/selected queues;
queued old native input across a fresh successor; first admitted Show, newer
Show and non-unit scale closure; qualifier/assigner/final-commit callbacks each
requesting stop, target closure or actual logical Window destruction; busy-buffer
terminal consumption; publication failure after real attach but before commit;
logical destruction before the first native owner work followed by a genuine
independent successor; and pending snapshot publication refusal across actual
connection loss with original-consumer retirement on selected and default queues.
The fixture reads real 64x48 ARGB8888 SHM pixels produced by the existing Renderer
and compares actual server effects. The exact native pointer assertions retain
one immutable admitted Show epoch; Window-generated synthetic hover Enter/Leave
have revision zero and are not counted as native wire events. Selected-queue tests
first prove old queued input is rejected while the closed Window remains logically
live, then across a new target/native instance, and finally prove genuine successor
input is delivered. Numeric protocol ID reuse is not treated as instance identity.

Require all twenty exact case markers COUNT times, no `FAIL` lines, successful
process completion and one `PASS borrowed-content-repeat COUNT CASES TOTAL FD B-> A`,
with TOTAL = 20 * COUNT and equal nonnegative warmed/final descriptor counts.
COUNT=1 checks cleanup/cardinality only, not repeated lifetime growth. Freeze and
compare build-input manifests before/after every probe. Bounded repetitions and
FD equality are not heap-leak, worst-case latency or long-duration proofs.

Post-attach failure must leave zero server content commits while retaining the
actual busy slot/lease; live null detach cannot invent a missing release obligation.
An exact terminal receipt consumes each tracked buffer proxy while its slot and
target holds remain valid, then permits mapping/Renderer/target reclamation.
Observed transport loss alone must not do so. In contrast, `content-detach-unknown`
injects failure during live cleanup after null attach. It intentionally exits 86
only after exact retained-owner, closed-admission, no-retry and Factory quarantine
checks, with `PASS borrowed-content-detach-unknown contained`. It proves containment,
not successful cleanup, and is never included in the reclaimed repetition count.

The additional `PASS borrowed-content-snapshot-pending-lost selected` and
`PASS borrowed-content-snapshot-pending-lost default` cases run in that order.
They use actual fixture queue creation, binding queue identity and host dispatch:
selected callbacks require the selected queue dispatch, while default callbacks
use the ordinary host sync. Queue identity is checked before role assignment;
the existing C fixture rejects mismatched queue provenance. Other terminal cases
retain their selected-queue default. After initial real content, actual public
Hide commands and original host work establish unread active/full ready/full
staging ownership; the first consumed Hide closes native admission before loss.
One existing snapshot-publication fault injection retains only the retry
obligation. A no-edge ordinary Session opportunity cannot retry. Capture all
still-busy exact buffer proxies after that prelude, under the existing Resource
observation lease; do not reuse an earlier server held-count as current proof.

The controlled peer then actually closes its Wayland client. Failed sync and a
nonzero libwayland error precede returned-stop and actual Session Native_Stopping/
ingress closure. Observe pending retry cancellation BEFORE any post-loss consumer
drain. Bounded original-consumer retirement exhausts active, witnesses the real
late ready-claim edge, then drains ready/active fully. Retry counters stay fixed;
the late bit and full producer staging remain inert under closed ingress.
Only now run the error-alone retention checks: backlog cannot explain them.
Without the separate stopped-dispatch/callback-return terminal-disposal receipt,
all tracked busy proxies, holds, mappings and target authority must remain.
After that receipt, existing pre/post proxy-destruction observers prove exact
holds remain valid until each local proxy consumption returns. Guiyom never
disconnects the borrowed display. Canonical Session finalization must empty the
retained staging/edge ledger and settle Runtime/Provider owners. This is genuine
peer transport loss with injected snapshot refusal on both supported queue modes,
not a hostile-compositor or full lifetime cross-product claim. No dispatch occurs
after the explicit terminal-disposal receipt.

The binding borrows host-observed same-display SHM/format/queue provenance without
installing competing global listeners. Tests use real libwayland client/server
libraries, not an independent compositor: these content probes do not establish
visible desktop pixels, application keyboard focus, menu selection/cancellation, external navigation,
public popup API support or general/NIM invocation support. Actual compositor,
large-list, capacity/starvation and declared long-duration gates remain separate.

### Private flat-menu integration probe

The same borrowed executable supports `menu` and `menu-repeat COUNT` (1–1,000).
Run the actual profile's `test_wayland_borrowed_probe` after canonical
`rake test-build`, under an outer supervisor. These selectors supplement rather
than run implicitly inside canonical `rake test`; they are repository-private
fixtures, not public SDK entry points.

Each iteration has seven cases on both default and selected queues. Require
`PASS borrowed-menu MENU_<CASE> default` and the corresponding `selected` marker
for each of `POINTER_SELECT`, `DISABLE_PRESSED`, `NAVIGATE`, `DISMISS_QUEUED`,
`STALE_SUCCESSOR`, `SNAPSHOT_LIFETIME` and `STALE_EFFECT`, exactly COUNT times each.
Also require exactly one `PASS borrowed-menu-repeat COUNT CASES TOTAL FD B-> A`,
with TOTAL = 14 * COUNT and equal nonnegative warmed/final descriptor counts,
no `FAIL` or unexpected case markers, successful process completion and unchanged
build-input manifests. COUNT=1 checks cardinality/cleanup, not repeated growth;
bounded repetition and FD equality do not establish heap-leak freedom or
long-duration acceptance. Record final campaign counts/timings only from its
terminal receipts and independently checked raw markers.

The existing real libwayland peer observes 240x192 ARGB8888 SHM content produced
by the ordinary Renderer. Its explicit typed test ABI uses 112-byte requests and
132-byte replies with version/size/framing checks, exact surface-instance identity
and bounded in-bounds ROIs. Actual background, glyph and hover ROI evidence is
separate from the unchanged strict solid-white content oracle; no font-specific
golden digest or fabricated Widget pixels are used. Wire pointer coordinates
come from the settled, measured rows/labels rather than hardcoded hit points or
installed synthetic geometry. Actual queued pointer input covers enabled selection,
disable between press/release, cancellation, old input rejection and a genuine
successor selection. Caller semantic navigation is a separate case, not native
keyboard delivery or a keyboard-focus guarantee.

The fixtures compose existing Menu_View, Action, Window and Focus with a private
flat root; they add neither a menu framework nor a public Wayland API. Model release
and exact final Action ownership are observed. A captured host request-effect
adapter admits its own request once; this is not a generic `Actions.execute`
once-only guarantee, and native target closure is not semantic effect authority.
Native construction probes distinguish known failures before/after attachment,
wrong-task calls during active initial compose, and published-dead owners outside
compose. Ordinary rollback is observed; ambiguous secondary add/hold-release
failures retain the source-reviewed quarantine contract but are not runtime-injected
by these probes. Do not report those untested failure interleavings as covered.

C2j-0 identifies an additional ownership-transport gap in the original private
attachment signature: ordinary scalar in-out copy-back did not preserve a cleared caller
root when attachment itself raised. Existing `menu` success and ordinary compose-error
probes do not establish that exceptional receipt. The isolated repair uses explicitly
aliased root formals, including forwarding chains, rather than changing quarantine or
suppressing the original exception.

A separate isolated negative oracle exercises the real child-attachment failure boundary
using an existing boundary-publication fault in an extra test subtree. That deliberately
failing root is never measured or shown and is not valid menu layout evidence. Require
the exact primary, caller receipt and actual retained Window/child-hold quarantine
before intentional containment; never retry or release the retained failure merely to
report reclamation. Its narrow Window.Tester observer uses a direct lock-free scalar
Window_Impl predicate under independent root/owner retains, not post-failure LCBS or
reference-count changes. The preliminary Debug baseline builds and exits 87 on the exact
missing-null receipt assertion; repaired Debug and Release use the same oracle and exit
86 only after containment assertions. The baseline is also contained without
cleanup/retry. Exactly five alias files differ between baseline and fixed inputs; the
complete frozen change includes seven additional observer/test files. The final
independent verifier accepted 34 matching-input receipts: 32 singleton gates followed by
menu-repeat 1,000 in both profiles (14,000 paths per profile, balanced warmed/final
descriptors), against 993 inputs and 12 source pins. Exactly two attachment exits are
retained containment; no other Unknown cases or non-menu repetitions were rerun. The
roadmap checkpoint records exact final and separate baseline/preliminary receipt IDs,
timings and reproduction hashes. This does not retroactively extend C2c coverage or
claim that all secondary add/release interleavings are runtime-tested.

The existing separate `rake menu-window-xcb` and `rake menu-window-xcb-wm` gates
exercise flat menus and input-application focus preservation in their owned Xvfb
environments, respectively without and with xfwm4. They do not establish Wayland
focus preservation. The synthetic Wayland peer is not an independent compositor;
actual compositor mapping/IME focus, public API/support delivery, large-list and
small-screen reachability, full pressure/starvation/failure and declared
long-duration gates remain separate.

### Generic exact finite Scroll construction prerequisite (C2j)

The independent verifier accepted 44 frozen receipts against 993 tested/current
inputs and six source pins: 42 singleton gates followed by menu-repeat 1,000 in each
profile. Exact totals, timings, final receipt paths and source hashes are recorded
in the C2j roadmap checkpoint. The existing Menu_Window scenario and canonical
registration validate generic exact Scroll construction, not native borrowed
large-list accessibility. Exactly two attachment results are retained containment;
no other Unknown or non-menu repetition coverage is renewed.

The earlier `pla5eyte` build failed on six `>=` sentinel-comparison warnings;
using exact `=` at the actual finite-domain endpoint preserves admission semantics
and removes those warnings. This failed build supplied no runtime result.
The subsequent Debug run `x_t9jlma` failed its Action cleanup assertion;
`xpsgrkga` localized the test's early-exit mistake (Z removal with Action still
alive), and diagnostic `ogoamoi7` observed completion through further existing
maintenance/GC opportunities. The corrected oracle permits a finite additional
16 opportunities and still requires actual Action destruction exactly once.
These preserved diagnostic runs are separate from final frozen acceptance;
production behavior and ownership rights were not changed to satisfy the oracle.

The reference provider's real control consumer is paused before white-box
command inspection. It explicitly supports ordinary auxiliary/fixed-size
construction, and the test uses Window.Construction's default capability gate;
this is not a borrowed-provider capability bypass. Normal successes execute the
existing commands and real qualified surface/layout opportunities. Unexpected
giant numeric-failure Create commands are inspected/released without execution,
then fail the no-publication oracle rather than allocating a giant surface.

Validated generic observations include:

- Public maximum-based natural sizing versus exact larger-than-natural Create
  and snapshot extent; an empty exact root retains normal zero-row topology.
- Finite retained long-list topology, positive viewport, actual zero/one/two-bar
  range and visibility combinations, and semantic End/Home full-row reveal.
- Zero/saturated factory bounds and repeated Submenu refusal leave the source's
  sole counted Action alive; source destruction then destroys it exactly once,
  detecting leaked Snapshot ownership rather than only checking a null result.
- Invalid/mismatched attachment bounds, synchronized wrong-task calls and an
  occupied initial owner preserve the caller root before transfer.
- Known post-transfer minimum, real provider-backed numeric, explicit compose
  and both final-owner extent mismatch failures preserve the exact primary and
  null caller receipt, publish no Window/Create/Show, and settle ordinary Registry/Z
  ownership with exactly-once sole-Action destruction. Final-owner size mismatch
  is checked after callback copyback, distinct from pretransfer bound mismatch.

Normal cleanup consumes release/destroy rights once. Any unexpected scenario
exception prints its primary occurrence and immediately exits 87 without a second
command release, cleanup attempt or fixture finalization. Expected known rollback
branches are explicitly caught and alone claim ordinary cleanup. The separately
isolated C2j-0 retained uncertain attachment probe remains unchanged. No malloc,
ambiguous add/unlock/settlement injection or direct plan-heap accounting is claimed.

The accepted focused/canonical and owning X11/borrowed singleton receipts cover
existing public Reject/Compact/4096-row/numeric reflow and Window lifecycle
regressions on the frozen shared-preparation and strict Window extent changes.
The roadmap records their exact acceptance scope; final source review remains a
separate requirement, not an inference from passing tests. Native prepared
large-list wheel/clipping, all eligible IDs, real compositor/application focus,
public API/support delivery and broad long-duration/failure acceptance remain
separate. Generic semantic navigation is not native keyboard evidence.

### Private native finite-list Scroll probe (C2k)

The borrowed executable additionally accepts `scroll` and `scroll-repeat COUNT`
(1–1,000). Run the actual profile's executable after canonical `rake test-build`,
under an outer supervisor. These are test-only selectors, not public popup APIs
or implicit canonical-suite coverage. Choose a finite repetition count and runtime
budget from measured complete singletons in both profiles; the representable
1,000 bound is not a default or a long-duration claim.

Each iteration executes eight paths in this order: `WHEEL_COVERAGE_CANCEL`,
`SELECT_FIRST`, `SELECT_MIDDLE`, `SELECT_LAST`, each default then selected queue.
Require exactly `PASS borrowed-scroll MODE QUEUE` for each path, COUNT times.
Each sweep supplies one preceding diagnostic:

```
SCROLL coverage eligible 256 negatives 4 clip 1 down D up U causal-frames F
```

Require D and U in 2–1,040 and F > D + U. These scalar receipts supplement the
actual native identity-set assertions, not replace them. Require one terminal
pair, with TOTAL = 8 * COUNT and matching nonnegative descriptor values:

```
SCROLL descriptors initial I warmed W final F
PASS borrowed-scroll-repeat COUNT CASES TOTAL FD W-> F
```

The warmed sample follows the first complete eight-path iteration; final must
equal warmed. Initial may differ. COUNT=1 has no intervening warmed repetition
interval and cannot establish absence of growth. Larger counts remain bounded
descriptor observations, not heap-leak or indefinite-liveness proofs. Exact raw
marker multiplicity/order, no `FAIL` or unexpected success markers, successful
process completion, unchanged full build-input manifests and checked cleanup are
required. Preserve ordinary libwayland peer teardown diagnostics separately;
absence of a failing case marker is not a claim that every log line is silent.

The real 256x256 ARGB8888 SHM oracle covers all 256 enabled Action identities by
actual forward/reverse wheel traversal, both disabled rows and both separators,
nonvacuous clipping pixels/hit rejection, and captured-press cancellation. Actual
Snapshot/activation identities and current layout geometry are observed through
test-only owner-scoped queries. Three fresh requests separately select first,
middle and last using semantic reveal followed by actual native pointer input.
There is no all-identity activation or native keyboard claim.

Each sampled frame follows complete old-buffer/release/debt settlement, normal
Session delivery after host transfer, a fatal empty-FIFO check and one ordinary
repaint producing exactly one new held commit with unchanged geometry. A bounded
delivery pass does not itself prove quiescence. No old held frame, raw event
discard or released mapping substitutes for these checks. This validates current
pixels after explicit repaint, not automatic wheel-triggered publication.

All 258 Action destruction callbacks and existing target/role/buffer/raster
baselines must settle before callback storage ends. Unexpected failure is isolated
exit 87 without speculative cleanup/retry. The C peer retains its 112/132-byte
request/reply ABI and original operations 0–5; wheel operations 6/7 require exact
live surface-instance/focus, a live pointer and no held button. New malformed or
held-button wheel rejection branches have source review only unless separately
injected; successful sweeps do not establish those failure paths.

Keep accepted execution receipts, counts, timings and hashes separate from
preliminary failures; the [support matrix](architecture/window-size-control.md#supported-popup-profiles)
limits native claims independently. Synthetic peer evidence does not establish real
compositor/IME mapping, application keyboard focus, automatic outside dismissal,
public SDK support or broad small-screen/scale/failure/long-duration acceptance.


### Generic qualification bridge probe (AUX-11-A2)

The existing private borrowed fixture also accepts `qualification` and
`qualification-repeat N`. Each iteration uses fresh default/selected-queue
bindings and validates two complete content lifecycles through the generic
Window qualification bridge. Actual captured views reject same- and different-
Turn-storage replacement; unprepared/wrong-bound/default views, Session/extent/
policy mismatch, qualifier exceptions/expected refusal and qualifier/compose
reentry are checked before successful once-only construction. After native
release/detachment a new view to the spent target rejects without using its former
surface. This is not a freed-owner-storage test or single-owner long-aging test.

`qualification-menu` and `qualification-menu-repeat N` add ten complete paths
through public `Menu_View.create_window`: fixed Reject snapshot lifetime on both
queues, then exact Scroll wheel/cancel and first/middle/last selection on both
queues. They retain the existing causal frame/full-list coverage diagnostics and
actual buffer releases. Source models die before later presentation. Separate
internal `Window.Construction.create_qualified` ownership tests exercise
pre/post-attachment exceptions and final Size copy-back mismatch, preserving the
root receipt, original cause and exactly-once Action reclamation.
No second menu/host loop is used and no production fault argument is exported.

The `--menu-window-probe` unit scope separately uses the reference backend for
both default-qualification policies, all four exact scrollbar combinations,
selection/cancellation, source/Action lifetime and eight geometry/numeric/
hierarchy/fixed-size refusal cases. It does not establish compositor mapping.
Existing uncertain-cleanup/Unknown probes remain distinct containment gates.

Both native repeat modes enforce the existing bounded maximum of 1,000 requested
iterations. The accepted A2 frozen campaign repeats the lightweight core at
1,000 and the complete qualified-menu and existing Scroll paths at 20 per profile, matching
measured workload cost; it does not relabel those runs as 100,000+ cycles or a
declared long-duration campaign. A singleton's warmed/final descriptor equality
contains zero post-warm repetition samples. Neither descriptors nor private peer
pixels/input prove heap-leak absence or real compositor/application keyboard
focus. Native applicability follows the
[qualified popup profiles](architecture/window-size-control.md#supported-popup-profiles).


### Native facade and isolated SDK consumer (AUX-11-A4a)

The borrowed fixture accepts facade and facade-repeat N (1..1000). Its maintained
consumer uses public Wayland_Host/Runtime/Session/Menu, not Host_Binding,
Session.Event_Source or a private rendering test provider. An existing
Default_Runtime owner shares its rendering profile and outlives borrowed Runtime
release; it creates no default Session/second connection. One caller-owned poll
set/pump handles command and Session readiness; the C fixture only reports bounded
two-descriptor readiness and does not add a Guiyom loop/framework.

Each default/selected-queue binding exercises cancel and semantic navigate/select,
stale admission, nonempty raster SHM publication, exactly-once effect/Action
destruction, retirement, delayed buffer release and separate target return.
Registration deliberately throws a distinct caller exception after capturing
context/cookie; the exact exception/message crosses the actual library boundary,
and the retained capture is used then removed before Session finalization.
Canonical tests separately isolate two host/Session contexts from crossed user_data.

The build-only tests/native/wayland_host_sdk/build.rb takes static|relocatable and
a fresh build/tmp stage. It uses canonical libraries/export maps, exact target SDK
Interfaces, staged SAL/provider support specs/ALIs and provider-owned static link
metadata. Direct provider imports must fail. Consumer commands plus executable
and staged DSO lookup paths are audited with each artifact's own $ORIGIN; source/
object/producer fallback is forbidden. The peer calls its fixture/libwayland ABI,
not private Guiyom symbols. Build receipts require a separate execution receipt.
The consumer explicitly bootstraps guiyom_init/guiyom_finalize and scopes owners
inside that lifetime; Externally_Built does not initialize Library_Auto_Init=false.

The optional third builder selector sway stages the test-only public-host
consumer for an explicitly authorized isolated headless Sway instance. It is
static-only and uses the normal selected profile/dependency environment.
After building, run PYTHONDONTWRITEBYTECODE=1 python3 -B
tests/native/wayland_host_sway/run.py ABSOLUTE_STAGE/bin/consumer.
The supervisor never connects to an existing desktop socket; its private
runtime/config/output directory is below build/tmp. Require real committed IME
activation, recognized output capture, explicit cancellation/target retirement,
subsequent deactivation and settled owned process groups. The default capture-cancel
mode selects nothing. The optional --mode pointer-select requires real
compositor-routed press/release at the captured single label, exactly one Action,
and independent application key delivery with unchanged keyboard enter/leave
counts before, during and after the menu lifetime. The optional --mode
live-deactivate requires actual inactive IME done before host-policy generic
revocation, compositor withdrawal and exact target retirement before facade
destruction. Requested logical visibility is not a native visibility receipt.
Its two retained Action.execute probes test only the host stale-effect guard,
not actual late native callbacks. No built-in automatic IME observer, physical
display visibility or outside-click dismissal is qualified. The --mode compositor-loss path terminates only the supervisor-owned Sway after
an exact live-menu readiness marker. Real transport error plus irreversible
dispatch stop and returned/read-balanced ownership precede explicit terminal
authority; error alone must retain the target. Local proxy destruction precedes
display disconnect. Require zero outgoing wire requests after stop, exact
terminal return and settled groups; no post-loss capture or delayed-buffer/
late-native-callback claim is implied. Fourteen deterministic supervisor checks
are available with python3 -B tests/native/wayland_host_sway/test_run.py.
The fixture also stages mapping_release.h for checked local image release.
The standalone test_mapping_release.c runs without a compositor/Wayland library;
compile with cc -std=c11 -Wall -Wextra -Werror and -O0/-O2 into a fresh build/tmp
directory. Require its retained-failure/success/invalid-shape marker. Native
success requires SWAY_MAPPING_RELEASE remaining=0; failed unmap preserves the
existing mapping fields and fixture for containment, never success or blind retry.
The fixture README owns pinned test-only XML provenance. Its 17 C interface
globals are namespaced without changing wire names or core Wayland symbols.
Build receipts and runtime receipts remain separate; building alone is not
acceptance.

The optional third builder selector owner-reclamation uses a static-only
consumer with build-receipt.json's exact expected_out_of_memory argument.
It wraps malloc/native mutex calls with a fixed owner-thread ledger. Require six
ordered OWNER_RECLAIM records, five exact OWNER_FAILURE statuses and the terminal
PASS owner-reclamation cases 6; every fault fires once. Root allocation failure is
empty; later setup may retain the implementation and the consumer explicitly
finalizes it before native-balance and subsequent-reuse checks. The initial five
points are owner/provider setup, not all protected controls. Pin observed
allocation/count shape per selected build rather than historical eager offsets.
This counts native ownership, not live heap allocations. Preserve actual GNAT
wrapper linkage; shared interception is unsupported.

Build the internal regression with ruby tests/native/control_reclamation/build.rb
FRESH_STAGE under the selected normal build environment/profile. It emits
native_control_storage and native_factory_storage with separate map/binary hashes.
Run both: require 25 exact ordered CONTROL_ROOT/CONTROL_STORAGE/
CONTROL_STORAGE_RESULT triples and 7 exact factory triples (FACTORY_STORAGE_RESULT),
plus their respective terminal markers. Require exact fault indices, original
statuses/exceptions, all intended faults, same-root/provider reuse, zero final
live/error ledgers, and unchanged inputs. Build success or exit 0 alone is not
acceptance.

These static tests cover seven reviewed protected controls after root ownership
and host-disabled Wayland factory publication. Exact baseline address/size/native
sets exclude pre-ownership inline-root faults. Existing object projects and
semantic callback dependencies are used, not manually appended private objects.
Protected_Storage remains SAL semantic support, with direct SDK imports rejected.
Installed four-way host consumers remain the public-boundary gate.

Selection is semantic, not injected pointer acceptance. FD baseline follows the
first four-case iteration; singleton installed runs have no post-warm interval.
Singleton acceptance does not establish repetition or declared duration. Neither
singleton nor repeated controlled peers prove compositor mapping/focus,
outside-click dismissal or heap-leak absence.

#### Bounded persistent installed-consumer qualification

The maintained host consumer additionally accepts ITERATIONS PROGRESS_EVERY
RSS_LIMIT_BYTES (maximum 50,000 iterations). Each iteration completes cancel/
select on default/selected queues: four actual lifecycle paths, not four
qualification attempts. Resource snapshots are taken only after the iteration's
owners settle. The native observer fails on OS read/overflow errors and reports
monotonic elapsed/CPU, current RSS, virtual size and independently reported
lifetime RSS peak; it never purges or tunes the allocator.

Run python3 -B tests/native/wayland_host_sdk/soak.py STAGE FRESH_OUTPUT with
--iterations, --progress, --warmup, --rss-limit, --growth-limit, --min-seconds and
--timeout. STAGE must be a separately built isolated host consumer; FRESH_OUTPUT
must not exist and must be below build/tmp. Freeze repository source and the
supervisor before/after with the owning campaign. The supervisor pins build
receipt/executable/artifacts before and after, isolates HOME/XDG/temp variables,
samples external RSS, and requires exact ordered paths/checkpoints/terminal.
Maximum output is 64 MiB, maximum line 1 MiB; timeout is at most 3,540 seconds
to leave owned cleanup/receipt margin below a one-hour job limit.

Count and minimum active workload duration are conjunctive. A faster run that
misses the declared minimum is incomplete, not padded with idle sleep. Aborted,
timed-out, resource-exceeding, changed-artifact or uncertain-cleanup runs never
pass. A leader's exit does not prove descendant quiescence; owned groups must
settle. Run `PYTHONDONTWRITEBYTECODE=1 python3 -B tests/native/wayland_host_sdk/test_soak.py` for parser,
resource/duration, signal, timeout, orphan and assertion-cleanup regressions.

The selected FreeBSD Debug/Release campaign uses 25,000 iterations / 100,000
paths per profile, progress/warm-up 100, 512 MiB absolute RSS/peak, 256 MiB
post-warm current-RSS growth, minimum 2,700 active seconds and deadline 3,540.
Each profile owns one persistent process; profiles are sequential, not one
continuous run. These measured limits are test qualification, not a new product
resource guarantee or full hostile/compositor support. Retained campaign receipts
and Git history identify exact source/artifact inputs; current support is defined
by the [popup profiles](architecture/window-size-control.md#supported-popup-profiles).

### Public ordinary-menu SDK and compact duration probes

The existing SDK builder also accepts `ordinary-menu` as its third selector:
`ruby tests/native/wayland_host_sdk/build.rb static FRESH_STAGE ordinary-menu`
(or `relocatable`). Run each staged consumer with
`python3 -B tests/native/xcb/ordinary_menu_runner.py ABSOLUTE_STAGE/bin/consumer --sdk-select`
and `--sdk-cancel`. These use an isolated owned Xvfb, real native input and the
public Ada API; unsupported ordinary creation is a failure for a qualified XCB
profile, not fallback. Selection must occur once after hiding. Cancellation
holds the outside press through actual native destruction before releasing it,
then proves consumption, subsequent grab availability and a fresh foreign click.

Static/shared qualification must preserve distinct actual
`c-runtime-static/guiyom.lexch` and `c-runtime-relocatable/guiyom.lexch` state.
Alternating static/shared/static must not reuse the wrong SAL exchange or a stale
archive. Split archives permit bytewise XCB member/object equality; supported
partial-linked archives instead require their canonical metadata member,
exact object/exchange provenance and a targeted current capability-code check.
Do not demand a split member on every toolchain or permit duplicate definitions.
Host and Sway fixture protocol identifiers are independently namespaced at
compile time, preserving wire names/core wl symbols; symbol audits reject
unprefixed definitions and references.

Build the normal selected-profile unit executable with `rake test-build`.
`guiyom-unit-tests --menu-window-probe` retains the ordinary eight-cycle compact
scenario; `--menu-hierarchy-duration-probe` runs the same helper for 300 active
seconds on one Session. Require SUCCESS, the exact duration/phase metrics, every
cycle's terminal resource baseline and the 100,000-cycle/two-second convergence
bounds. The focused mode is not part of every canonical test run.
An external bounded supervisor samples current RSS at least 250 times, applies
1 GiB absolute and 128 MiB post-30-second growth limits, and separately records
Destroy admission/deferred-retirement means/maxima. Preserve failed/partial
receipts, unchanged source/dependency manifests and owned-process cleanup.
See [finite workload limits](architecture/layout-model.md#compact-hierarchy-cost-and-finite-duration-scope);
this is not an arbitrary-duration or all-platform guarantee.

### Bounded same-owner native aging slice

The same installed host consumer accepts a fourth argument `aged`, selected via
`soak.py --aged`. Unlike the ordinary four-path mode, `--iterations N` now means
N fresh one-shot target/Window cycles on one selected-queue connection, Provider,
Runtime, Session and registered host pump. Odd cycles cancel, even cycles select;
N is 2–50,000. No owner restart, allocator purge or artificial duration padding is
allowed. Prepared_Target/model/Action are fresh scoped cycle objects; the original
Port and monotonic native request/surface-incarnation counters are never reset.

Each cycle verifies actual nonempty Renderer pixels, exact selection/cancellation,
role/common retirement while real buffers remain held, actual release, target
return and Action destruction. The persistent host-owned surface is compared to
its exact baseline, not falsely required to disappear. Server role/surface/buffer/
pool children settle while the original owners remain running. This public native
ledger is not a private mapping/whole-heap census.

The bounded fixture consumes completed evidence explicitly through a typed `J`
receipt. Client authority qualifies the actual epoch/request and retired cookie;
the server independently verifies exact resource IDs/incarnation, destructor and
listener completion, role/optional-child-before-surface ordering, no held buffers
and no disconnect. Validation precedes consumption. Verified dead records fold
into monotonic object/cycle totals; global sequence and the live host listener
remain intact. Only then can dead ledger/cookie slots be reused. Fixed arrays are
not enlarged and live state is never reset. Ambiguous transport/receipt failure
is terminal, not retry permission. Legacy full-history verification refuses use
after streamed evidence consumption. Negative checks cover live role, exact dead
role with buffers still held, wrong incarnation and duplicate old cycle; rejected
checks cannot consume ownership or accepted totals.

`FACADE_AGED_LEDGER` records each full cycle/request/incarnation/order tuple before
subsequent reuse; its matching `PASS native-facade-aged` follows. Due
`FACADE_AGED_RESOURCE` checkpoints precede the next cycle ledger. The supervisor
checks this exact order, cumulative counts, immutable host identity, increasing
request/incarnation and bounded resource growth. Persistent post-cycle FD counts
and final pre-setup/post-teardown process FD balance are distinct scopes, carried
by `PASS native-facade-aged-repeat ... ACTIVE_FD ... FD ...`.

The declared first bounded slice uses 1,024 targets/profile (512 cancel, 512
select), progress/warmup 100, at least 90 active seconds and at most 300 wall
seconds, 512 MiB absolute current/peak RSS and 128 MiB post-warm growth. Both count
and duration must pass; source/artifact identity, external live RSS, 64 MiB log,
1 MiB line and owned-group settlement remain mandatory. This is a bounded
persistent-owner slice, not the earlier fresh-owner 100,000-path campaign, full
long-duration/hostile qualification or real compositor/focus acceptance.

Run `PYTHONDONTWRITEBYTECODE=1 python3 -B tests/native/wayland_host_sdk/test_soak.py`
for the maintained parser/resource/ordering/cancellation/cleanup regressions.

### Private host-owned foreign-surface ingress probe

The borrowed executable additionally supports `foreign` and
`foreign-repeat COUNT` (1–1,000), run under the existing outer supervisor after
the actual profile's canonical `rake test-build`. These separate native selectors
do not change canonical framework counts or the existing 14 menu/20 content
case markers.

Require exactly COUNT of each marker:

- `PASS borrowed-foreign FOREIGN_CAPTURED default`
- `PASS borrowed-foreign FOREIGN_CAPTURED selected`
- `PASS borrowed-foreign FOREIGN_QUEUED_SUCCESSOR selected`

Also require one `PASS borrowed-foreign-repeat COUNT CASES TOTAL FD B-> A`, with
TOTAL = 3 * COUNT, equal nonnegative warmed/final descriptor counts, no unexpected
case/success markers or FAIL, successful process completion, and unchanged frozen
inputs. The first full iteration warms the FD baseline; COUNT=1 establishes
cardinality/cleanup, not repeated-growth acceptance. Record counts/timings only
from terminal receipts and independently checked raw logs.

The existing fixture creates a real host-owned foreign surface on the default
or selected queue. Its unrelated user data is a live inaccessible PROT_NONE
mapping, not a readable fake Window record. The typed foreign request/reply/close
ABI uses 24/32/32-byte structures with version, framing and exact ID/server-instance
checks. Actual native press must set the Menu row's pressed state before the
foreign wire batch; captured paths must cancel that state without an Action,
then admit genuine new input. The queued selected path crosses an actual old
target revoke and successor presentation before dispatch, rejects foreign input
for both menus, and positively selects the successor afterward.

Foreign proxy and protected mapping outlive all queued callbacks. Checked close
consumes the proxy before disconnect and establishes successful server-thread
join while the mapping remains live; only afterward does checked unmap release
it. A failed join is immediate fixture fail-stop before shared storage cleanup,
not a successful close receipt or a retry. That failure branch has source review,
not runtime-injected join-failure coverage in this unit.

This peer injects ownership/ingress events; it is not a compositor focus oracle.
The roleless foreign surface need not be eligible for real desktop pointer focus.
No outside-click popup Dismiss, native keyboard ownership, public Wayland API,
large-list or long-duration support follows from these markers.

### Private live-menu control saturation probe

The selectors `control` and `control-repeat COUNT` (1–1,000) run ordinary
replacement, explicitly injected publication-refusal retry, and terminal
host-reported failure while publication is pending, in both queues.
Require exactly COUNT of each:

- `PASS borrowed-control default`
- `PASS borrowed-control selected`
- `PASS borrowed-control-injected-retry default`
- `PASS borrowed-control-injected-retry selected`
- `PASS borrowed-control-terminal-pending default`
- `PASS borrowed-control-terminal-pending selected`

Require one terminal `PASS borrowed-control-repeat COUNT CASES TOTAL FD B-> A`,
TOTAL = 6 * COUNT, balanced nonnegative FD counts, no extra PASS/FAIL markers,
successful process/framework completion and matching frozen inputs. Earlier
two/four-case count/duration receipts remain historical and do not qualify the
newer terminal path; the roadmap owns exact validation scope.

Let C be MAX_COMMANDS_PER_BUFFER and B the original Wayland control budget.
Ordinary replacement admits exactly 2*C+1 public Hide calls. With the host
consumer paused, observe ready C, ready/staging C, then one latest hidden
Snapshot_Recovery with exact Window owner/handle/revision, one publication
success and no pending snapshot.

The injected variant uses 3*C+2 Hide calls. Original host work first consumes B
commands, leaving C-B active; the first Hide already closes native admission.
Fill ready/staging C, then inject one existing publication refusal. Require one
failed attempt and retained pending obligation, not a retained Command object.
An ordinary Session opportunity before the ready-claim edge must not retry,
despite existing setter readiness. Bounded original-consumer work drains active;
only its next ready claim supplies the observed publication-resume edge.
A newer public Hide AFTER observing that edge must not itself attempt snapshot
recovery. The following ordinary Session opportunity consumes the edge once,
rebuilds the current revision and publishes exactly one snapshot. Another
opportunity cannot duplicate it; the original consumer drains older active work
before consuming the replacement. This is explicit failure injection under
pressure, not proof that stable full roles or socket EAGAIN cause refusal.

The terminal variant stops after injected refusal and its no-edge negative
control (3*C+1 Hide calls). A nonzero host failure (77), returned-stop receipt,
then ordinary Session processing must establish actual Native_Stopping and
closed control ingress, clear pending retry, and preserve failed-attempt counts.
The unremoved Returned_Stop binding retains its original endpoint storage.
Bounded retirement Turns drain B commands each under shutdown, first exhausting
active without an edge, then claiming ready to create a real late edge.
Ordinary closed Session opportunities cannot revive publication or new content.
The late bit stays inert: closed ingress does not consume it. Remaining active
commands drain to staging C / ready0 / active0; staging and the bit stay owned
until canonical Session finalization, never force-published or discarded by the
test. No successor is constructed in this terminal Session.

Native content-commit counts must remain unchanged; null detach commits are
legitimate cleanup. Actual releases/target return, source removal and finalization
must finish normally. A read-only post-finalize ledger checks detached endpoint
links, zero staging/active/ready/free tokens and resume bits, empty fixed command
slots, no resume-queue link and finalized wakeup/status. Its live-session negative
control prevents a vacuous success. Runtime/Provider live owners, raster,
Action and peer SHM obligations also return to baseline. This tests explicitly
injected host-reported failure, not a disconnected or hostile compositor.

The locked observer copies scalars only under original-consumer quiescence; it
never takes/releases commands, swaps tokens, signals wake or returns borrowed
snapshot storage. No manual retry, second consumer, new timer or product API is
admitted. Snapshot-construction failure has a separate recovery owner and is not
this injected publication stage.

A genuine old native Release emitted before saturation is read/dispatched only
after native closure. Successful-retry cases also consume the snapshot BEFORE
successor construction; terminal cases drain commands without executing them
and create no successor. Do not report queued-across-successor coverage or imply
the retry caused the earlier native closure. Successful cases use the fresh
target for positive pointer selection; terminal cases require no selection.
An explicit Resource lease protects old observations until its consuming
release; uncertain release is never retried.

All variants require real releases/outer returns, exact old peer/target
settlement and successor settlement where present, Action destruction and
raster/control/FD baselines.
Capture old peer settlement before server-slot reuse and query only the valid
successor afterward. Isolated failure containment is not healthy reclamation.
Broader allocation/wake failures and multi-caller/loss/starvation require their
own oracles; this probe alone establishes neither compositor focus nor automatic
outside dismissal. See the [support profiles](architecture/window-size-control.md#supported-popup-profiles).

### Private content-output pressure probe

The borrowed selectors `output` and `output-repeat COUNT` (1–1,000) run default
and selected queues. Require exactly COUNT of each per-path marker:

- `PASS borrowed-output default`
- `PASS borrowed-output selected`

Require one terminal `PASS borrowed-output-repeat COUNT CASES TOTAL FD B-> A`,
TOTAL = 2 * COUNT, balanced nonnegative FD counts, no extra PASS/FAIL markers,
successful process/framework status and unchanged frozen inputs. The final
campaign passes 88 singleton gates before output AND legacy burst repeats in
both profiles, 92 receipts total. Shared gate changes require this current burst
repetition; all other older repeat campaigns remain historical. Exact report
hashes, timings and source pins belong to the roadmap checkpoint. Positive cases
and earlier Unknown receipts do not establish injected failure coverage for new
OUTPUT_PAUSE branches.

Before pause, normal paints and real releases prewarm all three reachable cache
indices and return their holds; exact storage/reservation and NULL/-1
construction sentinels are checked. Strict raw-dequeue found=False and owner
quiescence precede the no-wake observation. Failed empty/setup premises fail the
isolated case rather than drain, fabricate capacity or grow bounds. This is not
an all-busy or initial SHM-construction output test.

The peer's copied ENTERED acknowledgment precedes bounded valid filler traffic.
First actual host flush EAGAIN precedes the single final paint-only request and
normal Session/Renderer/host-only publication. No parked ordinary RPC,
sync/read/dispatch, creation or normal cleanup is allowed. Paused snapshots are
copied baseline facts, not concurrent live server-ledger reads. Exact
available-to-busy buffer/hold/intended-pixel observations use existing
production owners.

After resume, each explicit host flush retry requires its own actual POLLOUT;
retain output interest on EAGAIN and clear it only on successful submission.
libwayland may flush internally while marshalling: explicit retry counters are
not total syscall counts or userspace/kernel residency proof. No unqualified
second flush is added to seek stronger evidence. After success, require an
actual ordered DISPLAY-stream sync acknowledgment before final CONTROL/C1
observation. CONTROL separately establishes handler return, not preceding
DISPLAY consumption. Require exact filler conservation and new intended-color
commit without another setter or manual redraw, followed by real releases/outer
returns and normal cleanup.

Shared OUTPUT_PAUSE close rejects every unresolved phase before ordinary
barriers, join or free; only VERIFIED admits cleanup. Failure before first
EAGAIN cannot misuse the FILL_BLOCKED-only resume helper as recovery. Fatal
containment is not reclamation or successful failure injection. Existing
NULL_DETACH behavior stays separate and must pass the new current burst
regressions. Public popup support, compositor focus, blocked retirement,
initial-buffer/FD-marshalling output pressure, general starvation and
long-duration guarantees remain outside this selector.

### Private busy-SHM redraw probe

The borrowed selectors `busy` and `busy-repeat COUNT` (1–1,000) run default
and selected queues. Only three Ada test files change; no C/ABI or production
changes are needed. Require exactly COUNT of each per-path marker:

- `PASS borrowed-busy default`
- `PASS borrowed-busy selected`

Require one terminal `PASS borrowed-busy-repeat COUNT CASES TOTAL FD B-> A`,
TOTAL = 2 * COUNT, balanced nonnegative FD counts, no extra PASS/FAIL markers,
successful process/framework status and matching frozen inputs. The final C2g
campaign passes 86 singleton gates before two 1,000-iteration busy repeats;
exact timings, source pins and verifier evidence are recorded in the roadmap
checkpoint. Existing selector inventories remain unchanged.

The probe uses actual paint-only theme requests and normal
Session/Renderer/host presentation to hold indices 0/1/2. Four cache entries
are not four reachable Renderer indices. Three fixed SHM mappings are copied
byte-by-byte into bounded 552,960-byte heap test storage, never a large
task-stack temporary; only fully initialized content without padding is
compared. Retained owners are mmap, wl_buffer, listener and Resource lease;
construction pool/fd are already consumed and must remain at NULL/-1, not be
asserted live. Exact bytes, scalar ownership, held IDs, reservation/budget and
unused cache entry state must remain stable while all three indices are busy.
No manufactured busy flags or synthetic publication can substitute for this
oracle.

Existing C1 reports the exact intended root background color and geometry.
After quietness proves no existing redraw or competing producer, one strict
existing dequeue_raw_event_for_test must find no event. A found event is
consumed and destructively fails the isolated probe, with no
drain-and-continue or recovery claim. Sample FD not-ready only after this
empty check and before real B releases and dispatch, avoiding a
capacity-signal confound. Real release dispatch must create fresh exact-handle
Resource redraw and host wake before outer return or any host/Session
opportunity. Only then may normal progress produce a NEW commit with the final
intended color, without an extra setter, manual redraw or pointer input.
Historical pixel values/digests and mere present-mask drain are insufficient.
Releasing all three is not single-credit fairness evidence.

The global B release count and held-count/failed result, not C1 per-surface C3
release accounting, establish these exact releases. Development `xu5q4372` and
diagnostic `s97dyjam` failures exposed the test-only pool/fd lifetime
expectation; clean `vr3sjzzm`/`0d1sz2h7` preliminary passes remain separate
from final evidence. Prior repetition campaigns remain historical. Runtime
raster/FD restoration does not prove listener heap freedom; failed ownership
or cleanup observations must stop the isolated case. Broader pressure/failure
injection, real compositor focus, automatic outside dismissal, public popup
and long-duration gates remain separate.

### Private single-credit recovery probe

Run rake wayland-single-credit on native Linux/FreeBSD. It builds but does not
alter the target-qualified SDK contract, then runs twelve process-isolated cases:
three actually held native slots, default/selected queues and recovery/cancel.
GUIYOM_SINGLE_CREDIT_OUTPUT optionally names a fresh directory below build/tmp/.
The maintained single_credit.py supervisor owns each process group, enforces a
30-second/1-MiB per-case bound, isolates native display/runtime environment,
checks exact ordered markers and exit status, and retains raw logs/result.json.
Run PYTHONDONTWRITEBYTECODE=1 python3 -B tests/native/wayland_host_sdk/test_single_credit.py
for its marker,
failed-exit and cancellation negative controls.

The single-credit selectors extend the busy-SHM fixture, not the installed
public host consumer. They release exactly one real buffer while retaining the
other two byte-for-byte, prove a pending rendered frame cannot reuse a
callback-owned lease during same-Turn work, and require ordinary after-return
progress to publish the final intended color in that exact released allocation.
No extra setter, manual redraw, role-index mutation or fourth allocation is
allowed. Releasing the original other two after recovery must not reproduce old
native redraw debt. Cancellation before deferred presentation must produce no
content commit or Action, then pass the existing exact buffer/target/raster
retirement checks. Failed baseline cases are process containment, not healthy
reclamation. These finite cases do not establish compositor focus, automatic
outside dismissal, arbitrary allocation fairness or indefinite starvation bounds.

### Private committed activation-burst probe

The borrowed selectors `burst` and `burst-repeat COUNT` (1–1,000) run default
and selected pointer-queue paths. Existing inventories remain unchanged. Require
exactly COUNT of each per-path marker:

- `PASS borrowed-burst default`
- `PASS borrowed-burst selected`

Require one terminal marker
`PASS borrowed-burst-repeat COUNT CASES TOTAL FD B-> A`, with TOTAL = 2 * COUNT.
Require exact marker inventories, successful process/framework status, matching
frozen inputs and balanced nonnegative FD baseline. Final C2f evidence has 84
singleton gates followed by two 1,000-iteration burst repeats; see the roadmap
checkpoint for exact profile timings and verifier hashes. Historical capacity,
foreign and menu repeats are not current burst-repeat evidence.

The fixture must establish real retained old Button_Release under ordinary FIFO
refusal before I4. One default pending dispatch delivers both actual done commits;
old Resource admission closes before the later active commit. Immutable staged
input is not forcibly discarded or retagged: closed-Resource rejection on eventual
Session routing and caller semantic Dismiss before FIFO delivery are separate
checks. The retained-Action negative control measures callback rejection separately
from host effect; genuine fresh successor input must still work.

The marker-only temporary queue does not reassign original proxies or dispatch
application queues. Its roundtrip is supervisor-bounded. The exact null-commit
gate copies ENTERED before detach effects and APPLIED afterward; a later same-thread
acknowledged ordinary response is separately required to prove handler return.
While parked, no ordinary control/pump/roundtrip/cleanup may substitute for dedicated
gate release. Observe role/common consumption while actual buffers and target hold
remain outstanding, then real release/outer-return settlement. Neither a gate
snapshot nor deadline expiry proves callback return or permits owner destruction.

Development `u2osy_07` failed C misleading-indentation warning-as-error compilation;
its formatting-only fix and clean preliminary `8pvpflo1`/`27err2nx` runs remain
separate from final acceptance. New gate timeout/condition/init, uncertain join
and close/cancel settlement branches are source-reviewed, not deliberately fault-
injected by these positive cases or by earlier Unknown regressions. No compositor
focus, automatic cancellation/outside-dismiss, public popup support, general
pressure or heap-leak/long-duration guarantees follow.

### Private retained-cancel capacity probe

The borrowed executable supports `capacity` and `capacity-repeat COUNT`
(1–1,000) for default/selected queue paths. Require exactly COUNT of each:

- `PASS borrowed-capacity default`
- `PASS borrowed-capacity selected`

Each case must be immediately preceded by one
`CAPACITY delivered opportunities N`, with N in 2..545 (the existing
8 * MAX_EVENTS_PER_CYCLE + 33 bound). Record exact diagnostic counts and their
minimum/maximum/distribution; require one terminal
`PASS borrowed-capacity-repeat COUNT CASES TOTAL FD B-> A`, TOTAL = 2 * COUNT,
equal nonnegative descriptor counts, no extra PASS or FAIL, successful process
completion and unchanged frozen inputs. A single warmup iteration is not repeated
growth evidence. Canonical/ABI/SDK and affected legacy gates remain separate.

The probe requires a real pressed Menu_View row, strict initial-empty check and
actual ordinary Session FIFO refusal. A real foreign input batch retains exactly
one owned Mouse_Cancel with the captured handle/Show revision and no remainder.
One real filler dequeue/complete_delivery returns capacity; only then must the
existing host command FD become readable. Host-work-only retry reads/dispatches
no new wire input. Ordinary Session FIFO delivery clears pressed state with zero
Action/effect; genuine input then restores one correct selection. Fresh Press
recovery waits at most 2 * MAX_EVENTS_PER_CYCLE normal opportunities for actual
pressed state, preserving the live exact target/epoch and zero effects. It neither
resends the Press nor resets native staging to force progress.

Quiet observations assume a sole serial producer, completed submit tails and no
concurrent setters/native dispatch/lifecycle or timer/recovery producers. Each
owner lock is observed separately; this is not a global atomic idle query. The
live channel bundle is retained transport ownership, not work debt. Strict
saturation consumes one residual event and fails before fill if the initial queue
is not empty; failure is deliberately destructive and cannot count as acceptance.
Runtime reserved-raster baseline and FD equality supplement actual target/role/
surface/buffer cleanup, but do not prove native listener or general heap freedom.

The current roadmap checkpoint owns exact final evidence and preserved diagnostic
failures. Previous C2d/C2c repeats are historical, not current capacity repetition
evidence. This single-cancel case does not establish multi-event staging pressure,
deactivate/reactivate under capacity starvation, output EAGAIN, full control or
all-busy SHM bounds, compositor focus, outside-click Dismiss, public popup support
or declared long-duration acceptance.

## Private owned Wayland retirement probe

On Linux/FreeBSD, `rake test-build` also builds `test_wayland_owned_probe`.
Run this standalone probe under an outer supervisor: no arguments runs eight
regular paths, `unknown` verifies retained abnormal-task containment and exits
86, and `repeat COUNT` accepts 1–10,000 repetitions with exact markers.
Multiple repetitions also compare warmed descriptor counts. The delayed-frame
case follows actual Window repaint through the three-role DCTR Renderer, verifies
slots 0..2 held and cache slot 3 idle, and observes automatic release-driven
retirement. Four-slot capacity is covered separately by the physical borrowed
oracle, not by changing Renderer rotation. A bounded three-page mapping-observer
regression checks mapped/mixed/unmapped outcomes; mincore storage is one byte per
single-page query, with alignment/length/arithmetic guards.
This extra probe is not implicitly executed by the canonical unit-test registry
and does not replace `rake test`.

The separate `surface` mode runs 26 paths: 22 construction failure/order/
duplicate-stage probes, one exact retained-cleanup refusal, actual three-frame
Renderer progress with real optional protocols, completed-construction notification
failure and an internal admitted-command violation. `surface-repeat COUNT` accepts
1–10,000 iterations with per-case/final markers and warmed descriptor equality.
The actual BackendTask pauses before/after rollback and alone submits/flushes
sync watermarks. The observer checks exact live server object lifetimes and
zero/one initial commits through the out-of-band channel. Separately captured
command-error diagnostics verify the original exception and secondary cleanup error.
The completion-failure probe holds the existing sole native callback before Window
publication and temporarily replaces only the Session queue endpoint with a retained
O_RDONLY descriptor. Actual write failure must preserve Completed, native Surface/
Renderer and exact pending realization until normal terminal teardown. Source/task
return precedes endpoint restoration and owner inspection. It requires causal EIO;
the malformed command requires INTERNAL_ERROR with no native acquisition, while
existing allocation/precompletion paths distinguish OUT_OF_MEMORY from EIO.
Unexpected fixture failures are isolated fail-stop errors, not safe-cleanup claims.
Require the two additional `PASS owned-surface completion-notification-failure`
and `PASS owned-surface internal-command-failure` markers per iteration.
Typed G ledger replies are interleaved with existing S statistics and W wire
snapshots to detect framing errors. Isolated pause/flush failure exits 87 and is
a failed test, never the successful Unknown-containment exit 86.

The fixture transfers one fresh socket descriptor through WAYLAND_SOCKET only
inside the isolated test child, not a user desktop socket. Test-only
`wayland_test_protocols` generates xdg, viewporter, fractional-scale and decoration
server headers from the same selected XML as production client definitions.
Evidence manifests include generated headers/protocol C, selected XML and scanner
identity. Real optional acquisitions in surface mode are distinct from the
existing optional-category local-proxy construction/terminal-cleanup coverage.

Test-project-only linker wrapping observes actual `wl_proxy_destroy` and
`wl_display_disconnect` calls while forwarding them unchanged. Positive
interposition and exact expected-address consumption are mandatory; unsupported
linker observation is not a zero-leak success. Production libraries gain neither
the server dependency nor a runtime observer registry. Local-destroy calls prove
explicit ownership release before disconnect, not immediate libwayland heap
reclamation while queued references remain. Unknown exit 86 is containment only.

## Project Naming

Independent top-level GPR projects use underscore-separated project names.
Dotted GPR names denote actual child projects, so only projects that import the
`Guiyom` parent use dotted names.  The root project files are:

```text
guiyom.gpr             / Guiyom
guiyom_config.gpr      / Guiyom_Config
guiyom_objects.gpr     / Guiyom_Objects
guiyom_c_runtime.gpr   / Guiyom_C_Runtime
guiyom_systray.gpr     / Guiyom_Systray
guiyom-demo.gpr        / Guiyom.Demo
guiyom_tests.gpr       / Guiyom_Tests
```

## Project Boundaries

`guiyom_config.gpr` is an abstract project.  It owns shared target, profile,
platform, generated-source, output-directory, compiler, linker, builder, and
naming configuration.  It owns no sources or build artifacts.

`guiyom_objects.gpr` is the standard production constituent project.  It owns
Guiyom core, providers, runtime, graphics, adapters, display backends,
protocols, renderer, session, widgets, menus, typography, bindings, the
`Guiyom.C` Ada ABI packages, and target-specific C callback Ada adapters.  On
non-Windows targets it also owns the Skia binding and the private native
`Guiyom.Renderer.Skia` implementation. A Windows target excludes both C++
sources from the GNAT/MinGW constituent because Rake compiles them once with
the Windows Skia clang-cl/MSVC ABI into the existing `skiada.dll` artifact.
The constituent consumes only that artifact's MinGW import library.  `Guiyom_Objects` imports Ada Clair and Cim and produces
implementation objects rather than a final library.

On Windows, `Guiyom_Objects` declares only Ada and C as GPR project languages.
The Windows Skia C++ sources are deliberately absent from that language/toolchain
graph because Rake and clang-cl own their compilation. Excluding
both C++ sources is still required, but exclusion alone is not
sufficient: GPR configures every declared project language and would otherwise
require a target C++ compiler before source exclusion applies.
Non-Windows targets continue to declare C++ because `Guiyom_Objects` owns and
compiles both sources there.

Cross-platform integer descriptor identity uses `Clair.IO.Descriptor`.
Platform filesystem packages such as `Clair.Unix.File` shall not appear in
common Guiyom contracts or Display backends merely to name an integer
descriptor. This preserves descriptor ABI and keeps descriptor identity
independent of filesystem ownership/API placement on every target.
`Guiyom.Wakeup` already follows this contract: descriptor-based targets expose
`get_fd`, while Windows exposes its borrowed waitable HANDLE through
`get_native_handle`.  The existing `Guiyom.Session.register_event_sources`
callback remains a descriptor-style compatibility surface and Windows shall not
fabricate an FD to satisfy it. `Guiyom.Session.Event_Source` is the
target-selected `Clair.Event_Loop` integration adapter: descriptor-based targets
register the Queue descriptor, while Windows registers the borrowed Queue HANDLE
through `Clair.Event_Loop.Windows.add_waitable` and rearms its one-shot source
after each successful processing opportunity. The adapter borrows both the
Session and Event Loop and must be unregistered before either is finalized.

`guiyom_c_runtime.gpr` is a separate standard constituent project. It owns
only `src/c/runtime/guiyom-c-runtime.c`. The canonical `Guiyom` aggregate uses
`Library_Auto_Init => false`, so that wrapper exposes `guiyom_init` /
`guiyom_finalize` as the C calls into the generated standalone Ada library
initialization/finalization routines. They are library bootstrap operations, not
Guiyom Runtime or Session ownership. Ada consumers import `guiyom.gpr` and let
their Ada binder coordinate the standalone library; C consumers call the explicit
bootstrap API. Application hosting remains explicit `guiyom_context_*` ownership
and iteration.

Target-specific C-to-Ada callback adapters live under the established
`Guiyom.C` boundary.  They do not introduce a new top-level Guiyom role or
mirror the display implementation hierarchy in the public C API.  Their specs
depend only on scalar C ABI types and the `Guiyom.C` parent package.  Listing
an adapter in `Interfaces` anchors its object in the standalone library without
promoting the complete display backend to the SDK interface closure. On Linux
and FreeBSD, `Guiyom.C.DRM_Callbacks` owns the DRM C-shim callback symbols and
forwards them to internal `Guiyom.Display.DRM` handlers.

`guiyom.gpr` is the one canonical core library project for both Ada and C
consumers. It collects `Guiyom_Objects` plus `Guiyom_C_Runtime` into the same
`libguiyom` static or shared artifact. The library is a standard standalone Ada
library with automatic initialization disabled: Ada callers import the GPR project,
while C callers use `guiyom_init` / `guiyom_finalize`. There is no second C-only
`libguiyom` artifact or duplicate aggregate library project. The optional systray
adapter remains separate.

The first-release Ada source surface is declared by the exact
`SDK_Interface_Sources` list in `guiyom.gpr`. `rake verify-ada-sdk-interface`
checks that list before normal builds: entries must resolve uniquely to public
production specs, implementation/binding namespaces are rejected, and every
normal Guiyom dependency visible from an SDK spec must also be allowlisted.
Private-context dependencies may remain internal. Exact common/native source lists
and one Linux/FreeBSD selection rule are shared by GPR and Rake; duplicate,
nonliteral reassignment, overlap and target drift fail closed.
test_ada_interface_targets.rb has 18 scripted cases, not native cross-target
execution evidence. The optional systray component
is checked separately and must expose only `guiyom-systray.ads` from its source
directory.

The canonical aggregate's GPR `Interfaces` is built from three deliberately
separate sets: the exact public `SDK_Interface_Sources`, the implementation-only
`SAL_Interface_Closure_Sources`, and the non-Ada-SDK artifact roots required to anchor
the C ABI. GPRbuild's standard stand-alone-library `Interfaces` set is build-visible and also
participates in the binder/ALI closure, so private representations and interface-unit
implementation closure require a small set of internal specs even though those packages
are not supported Ada source API. The current SAL support closure is the exact
implementation-support set recorded in `guiyom.gpr`; `rake verify-ada-sdk-interface`
requires it to be disjoint from the SDK allowlist and classified implementation-only.
The verifier also requires every normal `with Guiyom...` dependency visible from a SAL
closure spec to resolve through either the public SDK set or the SAL support set.
A private child named by the private representation of a public SDK spec can
also require membership in the implementation-only SAL support closure:
`Guiyom.Widget.Check_Radio_Layout` is the shared scalar/cache type
dependency of Check_Box, Radio_Button and Switch. It is not an Ada SDK
interface; GPRbuild's actual binder/ALI closure still validates this need. This
keeps the stand-alone-library interface closure mechanically complete without promoting
implementation packages such as `Guiyom.Widget.Focus` or
`Guiyom.Text_Input.Composition_Storage` into the supported Ada SDK.
The generic Window creation qualification similarly needs the normal sibling
`Guiyom.Window_Construction_Support` in private SAL closure only. Its limited
Window dependency and Window's private-with break the full-spec cycle without
exporting backend Context/Resource, Host_Binding or construction helpers. The
Window/Menu generic declarations remain visible through their existing SDK
specs; this does not publish the private native qualification initializer.
`guiyom.gpr` and `Rakefile` must mirror this support-closure entry; the SDK
verification explicitly forbids promoting it into the supported allowlist.

The SAL support closure is therefore an internal build surface of the canonical project,
not the compatibility contract. It must not be used as a source-install or export
allowlist. Shared Ada symbol generation and the externally-built shared-consumer
view's `Interfaces` derive only from `SDK_Interface_Sources`; eventual public
project/source installation must do the same. That consumer's compiler source
lookup also needs private SAL representation support and the target-selected
Clair/Cim source paths resolved by their public GPR graph. These source paths
do not import another provider library: Guiyom's SAL ALIs and shared artifact
remain the sole linkage owner. The smoke rejects embedded Guiyom, Clair or Cim
Ada definitions as well as a missing dynamic Guiyom dependency. `Guiyom.C`,
the C bootstrap wrapper, and target callback adapters remain binary/linkage
anchors rather than installed Ada source API. This separation keeps GPRbuild's
stand-alone closure complete without widening the first-release Ada SDK contract.

`guiyom_systray.gpr` is a separate optional library project. It owns only
`src/systray`, imports core `guiyom.gpr` plus Clair's public `clair.gpr`, and
builds `libguiyom_systray` over `Clair.System_Tray` in unified `libclair`.
Core Guiyom never imports
the optional adapter project. Clair's public project and metadata own its
target-specific dependency closure; no separate Clair systray artifact or
build is required. `rake systray-build` depends on the ordinary core build
and then builds the Guiyom adapter. `rake systray-test-build` builds a separate
headless adapter executable; native `rake systray-test` executes it without
requesting tray visibility. These tasks prove adapter ownership and conversion
without turning desktop presentation into a core test prerequisite. Linux and FreeBSD
share the operator-only `rake systray-acceptance-build` / `rake systray-acceptance`
pair. The build target links `guiyom_systray_acceptance.gpr` against the optional
adapter and Clair's target-selected systray implementation in unified `libclair`;
the run target presents
a real tray item and waits for the numbered menu actions. It is a native acceptance
gate, not an ordinary unit-test prerequisite.

Linux and FreeBSD also provide an operator-assisted Text Editor native acceptance pair:
`rake text-editor-acceptance-build` builds `guiyom_text_editor_acceptance.gpr`, while
`rake text-editor-acceptance` runs the maintained X11/desktop fixture with the same
current Cim sample-plugin resolver used by the demo and deterministic IME probe. The
fixture is white-box by design because Text_Editor remains implementation-only. It first
stalls one admitted caret worker, requires the native event loop to remain responsive,
resumes that worker, and checks visible caret publication plus exact Window-to-Cim provider
focus. It then keeps the editor focused while the operator uses a real keyboard to toggle
Hangul (Shift+Space or the Hangul key) and type `r k s`. The operator confirms visible
Korean preedit through a non-focusable control; the fixture simultaneously requires active
valid multibyte composition and proves the committed document is still unchanged. After
one physical Space, the final control requires composition retirement, the exact captured
preedit commit, exactly one fallback Space, and matching selection/document revision.
Closing before all stages complete is an abort. It is a native acceptance gate, not an
ordinary unit-test prerequisite, and a headless/Xvfb startup is not a substitute for the
operator's visual/physical confirmations.

Linux and FreeBSD additionally provide a deterministic current-plugin Text Editor
IME integration probe. `rake text-editor-ime-probe-build` builds
`guiyom_text_editor_ime_probe.gpr`; `rake text-editor-ime-probe` resolves the
same current Cim sample-plugin contract used by the development demo and runs the
probe with that exact `CIM_PLUGIN`. The probe sends model-qualified canonical X11
source-key, XKB logical-key and complete X11 core-modifier observations through
Text_Editor into the loaded libhangul provider. It requires multibyte preedit,
keeps the committed document unchanged during composition, then requires the
provider's V3 commit plus the unconsumed Space fallback to appear exactly once
with matching selection and document revision. An explicit valid `CIM_PLUGIN`
override is preserved; internally owned dependencies build
`sample_libhangul`, while an external Cim build root remains read-only.

This probe is a deterministic provider/adapter integration gate, not proof of
physical desktop input. It does not replace the operator-assisted fixture above:
real X11 key delivery, Window/provider focus projection and visibly rendered
preedit/caret still require native operator acceptance.

`rake c-static` and `rake c-shared` build the same canonical `guiyom.gpr`
artifact in static or relocatable form. C-specific metadata and smoke executables stay
under `build/c-api`, but the library itself lives only under the ordinary
`build/lib/<target>/<profile>` identity used by Ada callers.  Static C metadata includes
the public native link closure required by embedded project archives. The
provider-owned Cim/Clair closure and its isolated pkg-config lookup are defined
once under [Repository-Local Dependencies](#repository-local-dependencies);
Guiyom does not duplicate the providers' archive or transitive-link policy.
Native GNAT tool discovery follows the Ada compiler selected by GPRbuild for
both `gnatbind` and `gnatls`; explicit runtime overrides remain supported.
Darwin static C metadata includes QuartzCore and the selected GNAT installation's
`libheapt_w.a`, `libemutls_w.a`, and `libgcc.a` archives beside `adalib`.
The metadata generator requires these three files from the selected GNAT
compiler installation and appends them to the provider-owned link closure:
Apple Clang C consumers do not implicitly link GCC's heap-trampoline or
emulated-TLS support. The Darwin shared artifact records that exact
`adalib` runtime search path.

On Linux and FreeBSD, the first public shared ABI identity is
`libguiyom.so.0`. GPRbuild emits that versioned file and the unversioned
`libguiyom.so` linker name resolves to it. Rake derives one exact export allowlist from
the global `guiyom__*` symbols actually defined by the current compiler in the exact
`SDK_Interface_Sources` objects, then adds the exact 60 names from
`tests/c-api/public-symbols.txt`. For both ELF targets Rake converts that same allowlist
into an anonymous GNU/LLD version script and passes it explicitly with
`-Wl,--version-script=...`; `local: *` makes every non-allowlisted definition local.
This deliberately avoids depending on platform-specific GPRbuild
`Library_Symbol_Policy` support: the first FreeBSD native SDK run showed that the
restricted policy was not enforced there. The generated Ada names are
toolchain-dependent implementation linkage, not compiler-independent ABI promises and
are therefore not checked into the repository. Internal C callback names, Skia symbols,
and implementation objects outside the Ada SDK interface set are not admitted to the
dynamic export table. The ELF shared build is fail-closed: the Rake-managed flat
allowlist and generated version script are both mandatory before GPRbuild is invoked.
Darwin derives the same allowlist, normalizes Mach-O's leading underscore, and
passes an explicit ld64 exported-symbols list with GCC's automatic symbol exports
disabled. Both the flat allowlist and native export list must exist before linking;
the complete resulting export table is checked against the flat allowlist. The
GPR restricted-symbol policy is not relied on for Darwin either.

`guiyom-demo.gpr` remains a true child project of `Guiyom` and therefore validates
the public standalone library as an Ada consumer. `guiyom_tests.gpr` is intentionally
an independent white-box project over `Guiyom_Objects`: internal tests need
implementation units that are deliberately absent from the public standalone interface
set. On Linux/FreeBSD the test main explicitly links the production DRM callback-adapter
object because the C shim references those exported Ada callbacks without an Ada
semantic dependency. This white-box linkage is test-only and does not create another
installed library.

The official demo is deliberately a broader application consumer. It imports
both core `guiyom.gpr` and optional `guiyom_systray.gpr` so one executable can
exercise the current concrete Widget catalog together with Actions, Menus,
retained Menu snapshots, Runtime/Session/Provider diagnostics, Theme/Scroll
state, and the optional systray adapter. `rake demo-build` therefore depends on
`systray-build` before linking the demo. This optional-adapter dependency belongs
only to the demo consumer: core `libguiyom`, `guiyom_tests.gpr`, and C consumers
of the canonical library do not import `guiyom_systray.gpr`. Clair's public
project and metadata continue to own its target-specific dependency closure.

The generated test registry is target-specific. Suites whose implementation
requires the Linux/FreeBSD XCB, DRM, or eventfd contract live under
`tests/platform/linux_freebsd`; that directory is part of `Guiyom_Tests` only
for Linux and FreeBSD and is excluded from registry generation for other
targets. Target-selected test helper bodies live under `tests/platform/eventfd`
or `tests/platform/windows`, so common wakeup and Command Channel tests exercise
the selected platform primitive instead of assuming an integer descriptor.
Backend-neutral Runtime and Session tests remain in the common test set: the
shared Session fixture uses the target-selected `Guiyom.Default_Runtime`, tests
that need an explicit but backend-neutral Display Provider use the test-only
reference provider, and `Tests.Session_Event_Source` exercises repeated Event
Loop processing opportunities through the target-selected Session adapter. Do
not move a common contract test into the platform directory merely to make
another target compile.

## C API ABI Validation

`rake c-host-build` builds the native static C application-host acceptance
fixture from `tests/c-api/host_smoke.c` without executing it; Darwin additionally
compiles `tests/c-api/host_cocoa.m`. The C body uses only the public Guiyom API
in `include/guiyom.h`, links with the same generated canonical static-library
metadata as `c-static-smoke`, and is compiled under the same C11 warning-as-error
policy. Its output is
`build/c-api/bin/<target>/<profile>/host-smoke`. Runtime execution is intentionally
separate because a real desktop endpoint/authorization is part of the acceptance
contract; a restricted build agent shall not fabricate X/Wayland credentials.

On Darwin, this foreign-host fixture owns the main-thread AppKit loop. Library
initialization runs on main before one worker starts; Context creation, iteration
and destruction stay on that worker. Main services native teardown, joins the
worker, then finalizes the library. Premature AppKit termination remains a failure
while native cleanup drains. This executable-only entry neither links the
standalone adapter nor changes the public API or runtime scheduling.

`GUIYOM_C_HOST_MODE` defaults to `manual`. `automatic` observes native Window
realization, invokes AppKit `performClose`, and requires exactly one public
`Window_Close` callback. `early-failure` rejects before Context creation;
`premature-stop` exercises failed native-loop termination and cleanup. Both
negative modes must exit nonzero. Run these native modes under an external
process deadline: the fixture's close deadline does not bound blocked native
calls or teardown. Automated native ingress is not physical-input or
presentation acceptance.

`tests/c-api/public-symbols.txt` is the explicit public function-symbol manifest
for `include/guiyom.h`. `rake verify-c-api-abi` parses the public header, rejects
manifest drift, verifies every expected symbol in both canonical variants, and requires
the shared library's single-underscore `guiyom_*` namespace to match the
exact manifest. Linux/FreeBSD and Darwin additionally compare the complete dynamic export
table with the generated Ada+C allowlist. Linux/FreeBSD verify the `libguiyom.so.0` SONAME plus
the unversioned linker-name symlink. Thus internal Ada/runtime/backend symbols may exist
inside the binary, but only the compiler-derived Ada SDK linkage subset is dynamically
visible and none of those Ada names becomes part of the stable C ABI contract.

`rake ada-shared-smoke` builds a small Ada consumer through a generated externally-built
GPR view whose interface set is exactly `SDK_Interface_Sources` and whose library is the
canonical shared artifact. This prevents GPRbuild from satisfying the test by copying
Guiyom interface objects directly
into the executable. On Linux/FreeBSD the task requires the consumer's ELF `DT_NEEDED`
to name `libguiyom.so.0`, rejects embedded global `guiyom__*` definitions, and requires
at least one unresolved Ada `guiyom__*` reference that the shared library must satisfy.
Darwin enforces the same definition/import checks and requires the Mach-O consumer
to load `@rpath/libguiyom.dylib`; the C shared smoke checks that dependency too.
ELF shared Ada consumers use PIC so public data/tags keep one library identity,
not executable COPY relocations. Metadata explicitly names the selected shared
GNAT tasking runtime: optimized public-owner initialization can reference protected
support even when the main binder omits tasking. Actual SONAME and undefined
critical runtime-owner operations are checked in DSO and consumer, with strict
rejection of library-owned COPY relocations/definitions. No second static runtime
is appended. It then runs `guiyom_init`, calls an Ada SDK operation through the shared library, and
runs `guiyom_finalize`. Explicit bootstrap is required because
the standalone library deliberately keeps automatic initialization disabled.

`rake c-smoke` additionally compiles `tests/c-api/static_link_smoke.c` with
C warnings promoted to errors. The smoke assigns every public function to its
expected C function-pointer type, links and runs both static and shared
consumers, and exercises a real opaque-widget create/destroy pair. This catches
header signature drift and basic calling-convention mistakes that symbol-name
checks alone cannot detect.

## Build Output Root

Guiyom writes its own build state under one selected output root. The default is
the repository-local `build/` directory. A top-level consumer may instead set
`GUIYOM_BUILD_ROOT` to an absolute normalized path and compile the current
Guiyom working tree directly into that consumer-owned output root. The shared
GPR configuration anchors its default to the configuration project directory;
nested GPR consumers and Rake runners use the resulting complete output paths
directly rather than adding caller-relative prefixes. Native executable launches
use Ruby's explicit executable/argv-zero pair so spaces or shell metacharacters
in the selected path are not reinterpreted as a command string.

From the repository root on native Linux/FreeBSD,
`ruby tests/test_build_runners.rb` checks ten Rake launcher actions with default,
explicit absolute and space-containing output roots, environment forwarding and
failed-executable status propagation. It substitutes isolated executables and
build prerequisites; it does not establish end-to-end compilation in those
roots or native acceptance. The real `rake test` entry point remains an
integration gate in addition to direct test-binary execution.

An external build root must not own the Guiyom source tree. If it is inside the
Guiyom checkout, it must remain under the checkout's ordinary `build/`
directory. Externally supplied prepared `CLAIR_BUILD_ROOT` and
`CIM_BUILD_ROOT` values must not overlap the selected Guiyom build root in
either direction. These rules keep `rake clobber` bounded to Guiyom-owned output
state and prevent one dependency owner from reclaiming another provider's
artifacts.

All Guiyom object, library, executable, generated-source, C metadata, Ada
consumer metadata, Skia output/overlay, and Rake/GPR temporary paths derive from
the selected build root. GPR projects receive the same
`GUIYOM_BUILD_ROOT` value as Rake, so source discovery and object/library
placement cannot silently disagree.

When `GUIYOM_BUILD_ROOT` is external, the Guiyom checkout is a read-only source
authority for that consumer build. In particular, the build does not initialize
the Skia submodule, run `git-sync-deps`, rewrite nested Skia dependency Git
configuration, or fetch Darwin GN into the source checkout. The source checkout
must already contain the pinned Skia source/dependency checkpoint (and Darwin GN
unless `GN` is supplied); otherwise the build fails before compilation. Guiyom's
ordinary standalone build retains its existing bootstrap behavior.

This allows a larger top-level graph to share one working-tree snapshot while
keeping outputs isolated. For example, Nimf may compile sibling Guiyom source
into `nimf/build/deps/guiyom` while passing its already prepared
`nimf/build/deps/clair` and `nimf/build/deps/cim` roots read-only.
Uncommitted Guiyom source changes are then visible immediately without making
the consumer write into `../guiyom/build`.

## Offline Dependency Admission

`GUIYOM_OFFLINE=1` disables Guiyom's dependency bootstrap paths; unset or `0`
preserves the default behavior, and other values are rejected. Dependency
preparation requires explicit prepared `CLAIR_BUILD_ROOT` and `CIM_BUILD_ROOT`.
Test-registry generation likewise requires the prepared Clair root rather than
building its host tool.

Skia admission requires existing source, its dependency checkpoint, and an exact
existing dependency fingerprint (revision, DEPS, sync script and applicable
FreeBSD sync patch). A missing/stale stamp fails without rewriting it or running
submodule/sync commands, including with an external Guiyom build root. Darwin
requires an already installed GN executable; its bootstrap is not run.
Normal compilation, generated Guiyom metadata and build-local Skia overlays are
still permitted. This option is not an OS network sandbox and does not audit
network behavior hidden in caller-selected compilers or wrappers.
`ruby tests/test_offline_bootstrap.rb` checks prepared-state admission and failed
bootstrap guards with fixture files and prohibited command execution.

## Build Temporary Files

Rake routes GPRbuild temporary files through repository-local build storage rather
than the operating system temporary directory. Every GPRbuild invocation owned by
this Rakefile receives absolute `TMPDIR`, `TMP`, and `TEMP` values pointing at
`build/tmp/`. The separately generated Ada shared-consumer build uses the same
policy.

When Guiyom owns dependency production, provider tasks use the Guiyom-owned
output roots `build/deps/clair/tmp/` and `build/deps/cim/tmp/` for temporary
storage. If a top-level consumer supplies absolute `CLAIR_BUILD_ROOT` and
`CIM_BUILD_ROOT`, Guiyom treats those roots as prepared read-only inputs and
does not run provider probe, config, host-tool, build, or clean tasks against
them. The Clair and Cim source checkouts remain read-only source authorities.
Direct GPRbuild or nested provider Rake entry points must keep temporary state
under the owning build root rather than the host default `/tmp`.

Guiyom `prepare-build` also verifies the Clair target-generated inputs consumed by
`clair.gpr`. The existing probe gate owns `.probe-stamp`, `clair-errno.ads`, and
`clair-platform.ads`; `clair-config.h` is a separate Clair-generated C interface and
is therefore checked separately. For a native target, a missing config header is
regenerated through Clair's canonical `rake generate-config` task before Guiyom
invokes GPRbuild. Cross builds do not execute target generation implicitly: the
matching Clair target artifacts must already be prepared by the dependency owner.
Guiyom never copies, synthesizes, or mutates Clair source files to satisfy this gate.

## Repository-Local Dependencies

Standalone Guiyom owns dependency artifacts under:

    build/deps/clair/
    build/deps/cim/

The sibling `../clair` and `../cim` repositories are source authorities only.
`GUIYOM_CLAIR_SOURCE_ROOT` may explicitly select a different Clair source
authority, such as a pinned committed snapshot. An unset or empty value keeps
`../clair`. A supplied value must be an absolute normalized directory containing
`clair.gpr` and `Rakefile`, without control characters; the resolved directory is
used consistently for producer entry points, GPR lookup and SDK source discovery.
This does not verify source provenance or select its artifacts: the caller must
pair the source with compatible `CLAIR_BUILD_ROOT` metadata. The source and output
remain separate owners. `ruby tests/test_clair_source_root.rb` checks admission
without invoking provider build tasks.

When no external roots are supplied, Guiyom invokes each provider's supported
Rake entry point with the corresponding Guiyom-owned build root; it does not
clone, reset, clean, or build a second dependency source tree.

A top-level consumer may instead supply absolute `CLAIR_BUILD_ROOT` and
`CIM_BUILD_ROOT`. Supplying Cim without Clair is rejected because Cim's prepared
graph must reuse the same Clair root. In this mode Guiyom validates the exact
target/profile/library-kind artifacts it needs and consumes both roots read-only;
missing artifacts fail the build rather than triggering nested producer work.

Clair is otherwise prepared once into `build/deps/clair`. Cim receives that same
`CLAIR_BUILD_ROOT` read-only and writes only `build/deps/cim`. Guiyom uses one
`static-pic` dependency-library selection consistently for provider builds and
the imported GPR graph, then imports the providers' source-owned public projects
while marking the prepared libraries externally built.

C consumers do not derive provider archive paths. Guiyom queries Cim's published
`cim.pc` for the selected target/profile/library-kind and lets its
`Requires.private: clair` edge carry the Cim -> Clair static closure. That
metadata therefore owns the exact Cim archive location, Clair search/library
selection, Clair native dependencies, and the matching target Ada-runtime
closure. Guiyom and the static providers are built as one compatible target
toolchain graph, so the final C consumer reuses that one runtime closure instead
of independently discovering another GNAT runtime. Guiyom continues to own only
its own archive, Skia/platform closure, and final consumer ordering. An isolated
`PKG_CONFIG_LIBDIR` containing
only the selected Cim and Clair metadata directories prevents ambient host
pkg-config state from entering this dependency graph.

Ada/GPR compilation uses the providers' public GPR contracts. After a
static canonical Guiyom build,
`build/ada-sdk/<target>/<profile>/guiyom-static-consumer.json` publishes the
exact build-tree integration context for maintained static Ada consumers:
target/profile identity, canonical project/library paths, the provider-owned
GPR external argument vector, and the ALI search directories required by the
binder. Consumers shall treat this metadata as an opaque provider contract;
they shall not rediscover Skia GN targets, reconstruct Guiyom transitive link
options, or guess private object-directory paths. The binder directories may
include implementation ALI state needed by build-tree consumers and therefore
do not widen the supported Ada SDK source surface or define an installed SDK
layout.

On Linux/FreeBSD, canonical static SAL packaging removes only exact configured
producer object/Cim/Clair -L paths from the non-executable
.GPR.linker_options of either the separate binder object or GPRlib's single
partial-link aggregate. Accepted layouts are a unique `b__guiyom.o` among
ordinary object members, or exactly one `p__guiyom_N.o` (canonical nonnegative
decimal chunk counter). Mixed, duplicate and unknown layouts fail closed.
Runtime/library options and order are retained; concrete
dependencies remain in existing generated static link metadata. Other archive
members/order are byte-verified, and the entire metadata-owning object compares
byte-identically after
removing only that section. Index regeneration is deterministic, publication
atomic, and repeated normalization a byte-preserving no-op. Unknown paths/shapes
and tool failures fail before publication. This is canonical packaging, not a
fixture-copy patch. Producers must remain serialized: the pre-rename hash guard
is not an interprocess lock. The static metadata fixture covers 33 checks,
including a real partial link,
nonmetadata-symbol mutation rejection, deterministic/idempotent publication and
late-failure preservation for both layouts.

ELF shared builds use supported GPR -R to suppress inferred producer RUNPATH,
then retain explicit selected runtime/external system directories from existing
link metadata. They do not patch a copied DSO or use producer runtime fallback.
The shared runtime/path fixture covers 19 cases, including wrong SONAME, embedded
owner operation, missing tasking dependency and bad DSO lookup paths.
Cross-target shared metadata requires selected GUIYOM_GNAT_LIB_DIR, not a host
runtime guess. An actual diagnostic gprinstall copied the static archive
byte-for-byte and did not repair its embedded producer paths.

The direct `clair.pc` query retained below is limited to the separately
demonstrated native-Darwin GPR executable-link gap; it is not a second
Cim/Clair C-consumer dependency policy.

On native macOS, final Guiyom GPR executable links also query Clair's published
static `clair.pc` metadata. GPRbuild does not carry unit-level
`pragma Linker_Options` from the already-built external static SAL through the
`Guiyom_Objects` consumer into the final executable link. Guiyom therefore
forwards the provider-owned native dependency closure while removing the
`libgnat` and `libgnarl` archives already owned by the GPR/GNAT link. It does
not discover libintl, PCRE2, or libyaml itself and does not pass Clair's
producer-only `CLAIR_*_PREFIX` inputs.

The dependency output roots are disposable Guiyom build state. Guiyom does not
read or modify `../clair/build` or `../cim/build`.


## Parallel Compilation

Rake passes an explicit `-jN` option to every GPRbuild invocation.  The
`GUIYOM_BUILD_JOBS` environment variable selects `N` and must be a nonnegative
integer.  Its default value is `0`, which delegates maximum useful parallelism
to GPRbuild.  Constrained build hosts may select a fixed positive value.

Parallelism belongs to Rake orchestration rather than a synthetic
`Builder.Switches ("Default")` project entry.  The latter applies to a main
named `Default` and does not establish parallel compilation for aggregate
library builds.  A custom `GPRBUILD` command must not embed its own `-j` option;
use `GUIYOM_BUILD_JOBS` so one setting controls every Guiyom project build.

Host GPRbuild selection follows the same native macOS contract as Clair and
Cim. An explicit `GPRBUILD` value is authoritative, then PATH is searched.
Directly installed GNAT/GPRbuild toolchains (for example under `/opt/gnat`
and `/opt/gprbuild`) work through the invoking shell's PATH; Alire is not
required. If `gprbuild` is absent from PATH on macOS, Rake retains its existing
fallback to an installed Alire `gprbuild_*` toolchain. For native builds,
Rake pairs the selected GPRbuild with an appropriate GNAT compiler/binder
through GPRconfig or the existing Alire fallback. The invoking process PATH
is not modified. Noninteractive SSH shells may lack the user's configured
login PATH; use the host's login shell (for example `zsh -lic`) or supply
the native tool directories in PATH when running over SSH.

Cocoa native glue is a distinct Objective-C compilation unit with a `.m`
suffix and a unique object basename. `Guiyom_Objects` enables the
`Objective-C` language only for Darwin; `Guiyom_Config.Compiler` assigns that
language to `clang` with ARC. Ordinary C remains on the normal
GPRconfig-selected driver.

The Linux/FreeBSD `Tests.Causality` suite also runs a real-XCB
DCTR capacity-return scenario on an isolated Xvfb: the existing
Window-realization barrier pauses the concrete backend's **single**
Consumer while the Session Producer owns one ready and one staged
token. An injected `try_publish` failure retains a snapshot after
bounded staging overflow; without a capacity edge it cannot
retry. Releasing the barrier lets only the original XCB consumer
claim the ready token, resume Session and restore the native
Window. The test's read-only token witness requires that the
backend consumer is already paused; it must **never** be used as
a substitute consumer. This runs under ordinary `rake test` on
Linux/FreeBSD, unlike the opt-in server-loss acceptance modes.

The unit-test and demo projects compile `run_standalone` and its target-selected
body from `tools/standalone`, outside the library/SDK source closure. On macOS this
keeps the process main thread available to AppKit while their existing bodies run
in one scoped Ada task. `rake test-build` still only builds; `rake test` runs the
native executable in an authorized desktop session. Darwin-only Cocoa execution,
input, and lifetime regressions belong to `tests/platform/darwin` and are excluded
from other targets' registries. The Darwin test project also compiles its
Objective-C AppKit input probe with ARC; injection uses the test's own Windows
and requires no Accessibility permission. The native execution contract is owned by
`architecture/runtime-model.md`.

On native Linux and FreeBSD, `rake xcb-server-loss-probe-build` compiles the
explicit XCB Session acceptance executable; `rake xcb-server-loss-probe`
runs it under a private, disposable Xvfb instance. The supervisor launches
and terminates only that X server, waits for native loss/cleanup and Session
recovery handshakes, restarts the same private display, and verifies
native Window identity/modal restoration. Bounded tests/receipts are under
`build/tmp`. This fixture never terminates the host's desktop compositor.
It is not equivalent to operator-led physical GNOME/Wayland server loss.
The separate `rake xcb-server-loss-backpressure-probe` target uses the same
executable/supervisor with real peer-sent XCB button events and Session queue
saturation. It verifies native watch suspension, bounded capacity-return
resumption, terminal failure and native recovery after that server disappears.
It then saturates the ordinary FIFO a second time **after** the recovery owner
is admitted, waits for the actual periodic owner timeout diagnostic, and
requires the existing Session opportunity to run the pending recovery attempt
without ordinary FIFO capacity. The default `xcb-server-loss-probe` mode
remains unchanged; neither scenario runs implicitly in `rake test`.

The opt-in `rake xcb-server-loss-generation-probe` target runs an
additional mode of the same disposable-server test. A separate authenticated
XCB client sends a real button press to a live modal Window before its
server is terminated. The test holds that event in the Session queue, then
checks that the old-generation press is not delivered after server loss,
exactly one native-source `Input_Reset` cancels held logical input, and a
button sent through the replacement X server is delivered once to the same
logical Window listener. This is not an application-desktop shutdown
test and is not part of `rake test`; ordinary Queue FIFO/credit retirement
invariants remain covered by `Tests.Events_Queue`.

Two further opt-in native modes retain the same private Xvfb ownership:
`rake xcb-server-loss-multi-generation-probe` terminates two consecutive
servers while keeping the same Session and modal Window identities, injects
one replacement Display construction `Storage_Error`, and verifies that the
existing recovery owner retries, exactly one `Input_Reset` is delivered for
each real source loss, two old left-button observations are rejected, and
fresh right-button observations are admitted after each successful restore.
`rake xcb-server-loss-multi-finalize-probe` uses the same two-loss setup but
finalizes the Session with its retry owner still live and no replacement
server. Neither mode runs implicitly in `rake test`, and neither affects
the host compositor. The backend-neutral `Tests.Session` suite separately
validates native-origin FIFO retirement across an explicit `System_Error`
reconnect, with Reference Display logical realization established by the
test rather than inferred from native platform behavior. An injected
`try_publish` failure is not equivalent to actual Command Channel capacity
pressure: publication retry requires the consumer's exact capacity-return
edge, already tested in the detached DCTR contract fixture.

The opt-in `rake xcb-server-loss-publish-finalize-probe` extends the
same disposable Xvfb supervisor with one further two-loss branch.
After a deliberately failed replacement allocation and logical Window
retirement, it launches a third server, pauses the original recovery
transaction just before its snapshot publication, and has a separate
Ada task request owned Session finalization. The host-owned recovery
publish must settle before Session/Runtime teardown, with no active
retry task left. It does **not** emulate Command Channel consumer
backpressure. The cross-platform `Tests.Session_Event_Source` suite
instead exercises an actual retained ready token, an injected first
replacement-snapshot failure and an exact capacity-return continuation
using the Reference Display's test-only pre-start paused consumer.
The opt-in `rake xcb-server-loss-capacity-probe` holds the original XCB
consumer at the existing end-of-creation barrier with real ready and staged
tokens occupied. The supervisor reaps only its disposable server before
releasing that consumer. A one-shot injected snapshot publication failure
must stay pending until that original consumer returns the exact capacity
edge; its sticky EOF and completed native cleanup are observed before any
replacement is admitted. One capacity-resume publication and the later
reconnect restoration are separate receipts. The visible parent/modal-child
pair regains native resources; the unrelated hidden witness retains its exact
identity with lazy native realization. Full child output, including first
failures, is retained in each private receipt directory's `native.log`.
This proves overlapping server loss and ready pressure, not natural
triple-token exhaustion or sticky EOF classification before consumer release.
All XCB server-loss probes are opt-in; none runs as part of `rake test`.

The target-selected Fonts.Skia implementation selects CoreText on macOS.
The binding only exposes the corresponding public factory. An empty font manager
is not a macOS default: it can silently produce zero text geometry even when
shaping and linking succeed.

The Skia binding and private native Renderer implementation share one C++
compiler contract with Skia: Rake resolves `GUIYOM_SKIA_CXX` once and
passes the same compiler pathname to both Skia GN's `cxx` setting and the GPR
C++ driver. Native Linux and FreeBSD default to the C++ driver selected by the
`gprconfig` paired with the active GPRbuild, with the host `c++` only as a
fallback. Native macOS defaults to `clang++`; non-native non-Windows builds
must provide `GUIYOM_SKIA_CXX` explicitly.

Rake preserves the selected C++ driver pathname instead of dereferencing it to
another program name: driver modes such as `clang++` and `clang` can have
different C++ link behavior even when they resolve to the same executable.
Target/sysroot switches and `GUIYOM_SKIA_EXTRA_CXXFLAGS` are likewise shared
between Skia GN and the binding/Renderer GPR compilation. macOS adds
`-stdlib=libc++` to that shared set. The bridge also owns compiler-neutral GPR
include transport with `for Include_Switches ("C++") use ("-I")`. This
prevents a GPRconfig selected for GNAT/GCC from carrying its GNU-only
`Include_Switches_Via_Spec` mechanism into an explicitly selected Clang++
driver. GPRbuild otherwise materializes that mechanism as a temporary
`-specs=.../GNAT-TEMP-*.TMP` option, which Clang rejects under Guiyom's
warning-as-error build.

GPRbuild 26.0.1 was also observed to reuse `skia-bindings.o` when only the
configured C++ driver or its external switches changed. Rake therefore records
the selected driver pathname, resolved executable, compiler version, target,
and shared ABI-sensitive switches in
`build/gen/<target>/skia/cxx-contract-<profile>.json`. A contract change removes
only those two C++ objects and their dependency files before GPRbuild. The
same contract identity is added to Skia GN and both native C++ units, so a
compiler replacement or ABI-contract change invalidates both sides of the C++
boundary instead of leaving a stale mixed-toolchain object.

This keeps compiler, include transport, and standard-library ABI selection
consistent across the C++ boundary rather than relying on independent GN and
GPRconfig defaults. The Cocoa compiler selection remains target-local and does
not create a second portable build path.

The optional `rake skia-public-api-probe-build` builds the isolated native
C++ boundary probe for non-Windows native targets without running it. Execute
`build/bin/<target>/<profile>/skia-public-api-probe` explicitly. It compiles the
actual binding implementation into a test-only executable, uses public getters
to verify byte/value and ownership transport, and adds no production observer.
It uses the same Skia compiler, archive and system-link metadata, with RTTI
disabled for its test-only Canvas subclass to match Skia. Exceptions remain
enabled so that subclass can verify checked C++ exception transport.

On native Linux/FreeBSD ELF targets, `rake skia-peek-failure-probe-build`
builds `build/bin/<target>/<profile>/skia-peek-failure-probe` without running it.
This separate test executable wraps only Raster, getCanvas and peekPixels at
link time to check construction/observation failure classification, frame
provenance and same-slot recovery. The fixture is absent from production and
normal test links; neither probe adds production fault state.

The isolated native Linux/FreeBSD control-cleanup regression is built by
`rake control-cleanup-failure-probe-build` without execution. Run it with
`GUIYOM_BUILD_PROFILE=debug rake control-cleanup-failure-probe` and repeat with
`GUIYOM_BUILD_PROFILE=release`. Its test-only link wrapper closes an exclusively
owned valid descriptor once, then simulates `EIO`; it verifies failure
propagation, retained quarantine and no reclose after descriptor reuse. The
wrapper is absent from production and normal test links. This is deterministic
failure simulation, not evidence of an actual operating-system close failure.

## macOS Deployment Target

For a Darwin target, Rake resolves the standard `MACOSX_DEPLOYMENT_TARGET`
once. Explicit values must be `major.minor` or `major.minor.patch`; empty or
malformed values fail. Only a native Darwin build may default to
`sw_vers -productVersion`. That host-local build default is not a minimum
supported macOS version. `rake info` reports the resolved value.

The selected value enters Guiyom's Ada, C, C++, Objective-C, executable and
shared-library switches, the generated Ada shared consumer, direct C consumer
commands, and Skia's C/C++/assembly/link configuration. Darwin GPRbuild calls use
`-s` to check changed compilation switches. The existing Skia C++ contract and
GN-args snapshot carry the value through their existing invalidation paths.
Native Darwin Skia receives a versioned `--target=<cpu>-apple-macos<version>`
Clang argument in its C/C++/assembly/link flags, not a separate
`-mmacosx-version-min` flag: the upstream GN rules also supply
`-target <cpu>-apple-macos11`, which otherwise overrides the minimum and
silently produces macOS 11.0 objects. The explicit versioned target comes
after GN's default; the code-generation contract is verified in native
Mach-O `LC_BUILD_VERSION` metadata. This applies only to native Skia;
GNAT/GPRbuild, Cim, Clair and standalone C retain their supported explicit
minimum-version flags. No Skia source or GN overlay change is needed.
Clair receives the standard environment and uses its own deployment flags and
producer contract. Cim receives the selected GPRbuild command with explicit
compiler/linker arguments and a final `-gargs` parser reset; its existing
file-action prerequisites and `-s` keep changed switches eligible for rebuilding.
Clair/Cim source checkouts and sibling output trees are not modified.

A conflicting `CLAIR_MACOS_DEPLOYMENT_TARGET` is rejected. Rake also rejects
conflicting visible minimum-version, `-mtargetos`, versioned Apple macOS target
triple, and ld64 minimum-version options in the consumed command/flag overrides.
An `apple-darwin` kernel version is not a macOS deployment version.
Compiler wrappers and response files remain opaque; these checks do not audit
options hidden inside them.

Cross-Darwin builds require an explicit standard value and a prepared
`CLAIR_BUILD_ROOT`: Clair's producer shares its GPRbuild prefix with host tools,
so Guiyom cannot safely inject cross-target compiler flags there. A target-only
Cim build can consume that prepared Clair root. Prepared roots remain read-only;
their owner must supply compatible artifacts. Clair host-tool invocations retain
host identity and do not receive newly injected cross-target deployment settings.
This does not establish cross-Darwin support or validate cross-GN host-tool behavior.

Direct Darwin GPR callers must supply the same validated standard value and
use `-s`; an omitted value produces an invalid empty minimum-version switch.
C and Ada consumer metadata publish `macos_deployment_target`. The C
`static_link_args` and opaque Ada `gpr_external_args` retain the corresponding
flags; the Ada vector also carries `-s`. C consumers compiling separately from
their final link must apply the same minimum-version flag during compilation.

`ruby tests/test_darwin_deployment.rb` exercises resolution, conflicts, actual
provider Rake parser/action paths, argv/environment forwarding, and invalidation
with native build-machine fixtures. Its recording C driver removes Darwin-only
arguments before native compilation; this is not macOS code-generation evidence.
Selected-toolchain behavior, Mach-O deployment commands, installed GNAT/foreign
library compatibility and native runtime acceptance still require a Mac.
Lowering a build target alone does not establish compatibility with older macOS.

## Skia Link Metadata

Rake obtains Skia system link metadata with one JSON `gn desc` query per Skia
archive target.  The parsed descriptions are shared by all production, test,
demo, and C-library GPRbuild invocations in the same Rake process.  Missing
optional link properties are empty lists; malformed JSON, missing targets, and
non-string link values are build-configuration errors.

The cache is intentionally process-local.  A new Rake invocation reads the
current generated GN graph again, so no persistent metadata can outlive a
changed Skia configuration.

Skia GN regeneration is content-driven rather than tied to phony Rake task
timestamps. `compile_skia` sequences dependency preparation first, while the
`build.ninja` file task depends only on concrete configuration inputs: the
Rakefile build logic, the upstream Skia `BUILD.gn`, the build-owned dependency
completion stamp, the target/profile `gn-args-<profile>.txt` snapshot, and the
FreeBSD patch file on FreeBSD. Rake rewrites the GN-args snapshot only when the
resolved `skia_gn_args` string changes. Thus unchanged builds reuse the existing
GN graph, while toolchain/flag/target or source-view changes trigger `gn gen`.

GN deliberately creates its atomic `build.ninja`, `build.ninja.d`, and
`build.ninja.stamp` replacements with mode `0600`, independently of the caller's
umask. Guiyom does not patch GN for this host-integration detail. Instead, when a
Skia output directory is already group-writable, Rake treats that filesystem
state as an explicit shared-build contract and adds group read/write permission
to those three GN-owned metadata files after `gn gen`, before reuse of an
existing graph, and after every Ninja invocation. The post-Ninja repair runs from
an `ensure` boundary because Ninja may invoke GN regeneration internally before a
later compile failure. Non-group-writable output trees are left unchanged, and
Windows hosts do not use this POSIX permission normalization. This preserves GN's
atomic replacement model while allowing cooperating users in the output
directory's inherited group to reuse one build tree without weakening unrelated
file permissions. Pre-existing protected metadata created before this rule must be
regenerated once by its file owner; Rake reports that boundary explicitly instead
of unlinking, replacing, or changing ownership of another user's build output.

Skia dependency synchronization is failure-atomic at the Guiyom build boundary.
`build/deps/skia/deps-ready.txt` is written only after `git-sync-deps` returns
successfully and the required dependency checkpoint exists. Its content
fingerprints the pinned Skia revision, `DEPS`, the upstream sync helper, host OS,
and the FreeBSD sync patch. A mismatch removes the old stamp before any new
synchronization attempt, so an interrupted or failed update cannot be mistaken
for a completed dependency state on the next invocation. Individual files under
`third_party/externals` are validation checkpoints, not completion sentinels.

Guiyom deliberately does not add a build lock around dependency preparation.
Concurrent dependency bootstrap into the same worktree/build root is therefore
outside the supported build contract; callers that need parallel independent
builds must use isolated worktrees rather than serialize them through a
repository-owned lock. This keeps orchestration minimal and follows
`AGENTS.md` while preserving the failure-atomic retry contract above.

Tracked files in `third-party/skia` are immutable during normal builds; dependency
bootstrap may still populate Skia's ignored pinned third-party externals. Host
build tools that are available through the system package manager remain
system-managed and are resolved through the environment/PATH rather than
downloaded by Guiyom. On macOS this applies to Ninja and system libraries.
Native macOS Skia builds retain the build-owned source overlay with the
tracked `skia-darwin-system-prefix.patch`; no Skia source edits are needed
for the system-library path contract. Rake resolves `brew --prefix` (or the
explicit `GUIYOM_SKIA_SYSTEM_PREFIX`) and extends `PKG_CONFIG_PATH` with
package-manager `lib/pkgconfig`, `share/pkgconfig` and installed `opt/*`
metadata directories. One `DARWIN_SKIA_SYSTEM_PACKAGES` list owns `icu-uc`,
`harfbuzz`, `libpng`, `libjpeg` and `libwebp`: their pkg-config include
paths feed GN `extra_cflags`; their library search paths feed both GN
`extra_ldflags` and the final Guiyom consumer link. Missing package
metadata or package-manager configuration fails before the dependency/Skia
build. The unused `skia_system_prefix` GN argument is not sent because it
adds a warning to `gn desc --format=json` output. No Cellar version path or
additional package-specific Skia patch is hardcoded.
Final C/Ada metadata explicitly carries the C++ standard library selected by
Skia's actual compiler and ABI/sysroot/extra flags. A cached, preprocess-only
<cstddef> query identifies exactly _LIBCPP_VERSION or __GLIBCXX__; failure,
unknown or ambiguous identity is a configuration error, not an OS-based guess.
The same result feeds C runtime metadata and GPR dependency link options.
libc++ maps to -lc++ (Android requires libc++ and uses -lc++_shared);
libstdc++ maps to -lstdc++. Windows retains its separate skiada.dll contract
and performs no probe. No target program executes during this detection.
Clair's additional native Darwin system-library scope remains unchanged.
This runtime requirement is separate from Skia's GN system-library metadata.
`ruby tests/test_cxx_runtime_contract.rb` exercises nine scripted compiler/
metadata cases; those fixtures are not native cross-target execution evidence.

Darwin static links use normal archive member extraction rather than
`-force_load` for the Skia closure. Skia module archives such as `libsvg.a`
and `libsksg.a` are complete static archives whose members include transitive
core objects also present in `libskia.a`. Force-loading every archive therefore
loads the same object definitions multiple times. Linux, FreeBSD, and MinGW
retain linker groups; Darwin instead relies on the complete archives to pull
only members required by unresolved symbols. Static C API metadata keeps
dependent project archives in `Guiyom -> Cim -> Clair -> Skia` order so ld64's
normal left-to-right extraction also preserves the Cim-to-Clair dependency.
GN/Ninja output lives under `build/skia/out/<target>/<profile>` rather than
inside the submodule. Native macOS uses Skia's pinned checkout-local `bin/gn`
and runs Skia's `bin/fetch-gn` helper when that binary is absent unless the
operator explicitly sets `GN`. Other hosts use the system `gn` selected from
`GN`/`PATH`.

Skia's pinned `git-sync-deps` helper invokes `bin/fetch-gn` unconditionally,
but that upstream helper has no FreeBSD `sys.platform` mapping. On a FreeBSD
host, Guiyom therefore executes a build-owned patched copy of `git-sync-deps`
from `build/tmp`, using the tracked
`patches/skia-freebsd-skip-gn.patch`. The patch adds only a
`GIT_SYNC_DEPS_SKIP_GN` control analogous to Skia's existing
`GIT_SYNC_DEPS_SKIP_EMSDK`. Guiyom sets both controls on FreeBSD, verifies the
system GN before synchronization, and leaves the pinned Skia worktree
unmodified. Patch drift against a future Skia revision is a hard
configuration failure rather than a silent fallback.

FreeBSD uses a build-owned
`build/skia/source/<target>/<profile>` overlay: top-level source entries are symlinked
to the pinned checkout, while a copied `BUILD.gn` receives the FreeBSD compatibility
patch and resolves its `skia.h` helper to the currently selected GN executable.
`gn gen --root=<overlay>` therefore observes the FreeBSD adjustment without modifying
the tracked Skia worktree. Linux and Windows use the upstream source root
directly. `clean-skia` removes the selected output and any selected FreeBSD or
macOS overlay.

Linux, FreeBSD, macOS, and Windows Skia builds disable PDF and XPS document output
and PDF-only HarfBuzz subsetting. Guiyom does not currently consume Skia's PDF,
XPS, or `SkDocument` APIs, so
building those subsystems would add unused dependencies and platform surface.
A product requirement for document output must re-establish the required Skia
configuration explicitly rather than relying on Skia's upstream defaults.

## Source Ownership Invariants

Darwin descriptor wakeups use a nonblocking pipe. The read endpoint is the
wait descriptor exposed to the event loop, while the write endpoint is private
to signaling. Creation configures both endpoints close-on-exec and nonblocking,
and Darwin `F_SETNOSIGPIPE` is applied to the write endpoint so a teardown race
returns `EPIPE` rather than terminating the process. Wakeup release is one-shot:
after a native close operation has been attempted, Guiyom retires that numeric
descriptor or HANDLE locally even when the close reports an error. It preserves
the failure result but never retries an identity whose post-call validity is not
a supported retry contract. If release reports failure, or if a structural invariant
fails before release, the Wakeup enters terminal `Quarantined` state. The
Context cannot be reinitialized; the failure is not converted into a retryable
native identity.

- Every production source has exactly one target-specific compilation owner.
- `src/platform/descriptor/guiyom` owns descriptor-based Session event-source
  integration shared by Linux, FreeBSD, Darwin, and Android. It contains no
  eventfd-specific Wakeup implementation.
- `src/platform/eventfd/guiyom` owns only eventfd-specific production behavior;
  Darwin uses `src/platform/darwin/guiyom` for its pipe-backed Wakeup.
- `Guiyom_Objects` owns all core production sources except
  `src/c/runtime/guiyom-c-runtime.c`, the optional `src/systray` adapter source,
  and, on Windows, the Skia binding and native Renderer C++ sources.
- `Guiyom_Systray` exclusively owns `src/systray` and is imported only by
  optional systray consumers/tests, never by core `Guiyom_Objects`, `guiyom.gpr`,
  or C consumers of the canonical library.
- `Guiyom_C_Runtime` owns only `src/c/runtime/guiyom-c-runtime.c`.
- On Windows, Rake and clang-cl own the compilation of the Skia binding and
  private native Renderer C++ units; on every other target both remain owned
  by `Guiyom_Objects`. Separate objects share the same Skia ABI contract.
  Windows export generation includes vendor `skiada_*` symbols plus the exact
  private Renderer inventory checked by `rake verify-renderer-skia-boundary`.
  Sharing `skiada.dll` does not merge their architectural ownership or expose
  the Renderer seam through the supported Ada/C SDK.
- The runtime wrapper lives outside every `Guiyom_Objects` source directory, so
  source ownership is structural rather than relying on an exclusion entry.
- Linux/FreeBSD `Guiyom.C.DRM_Callbacks` belongs to the target production source
  closure and is also listed as a canonical library artifact root. This anchors
  the C-to-Ada callback object without making `Guiyom.Display.DRM` a public SDK
  interface.
- Aggregate projects compose constituent objects and own no sources directly.
- The Ada library contains production objects exactly once and contains no C
  stand-alone runtime wrapper object.
- The C SDK contains production objects and the C runtime object exactly once.
- Ada Clair, Cim, Skia, language runtimes, and system libraries remain explicit
  external link dependencies unless a future SDK contract states otherwise.

## Demo runtime assets

Opt-in actual-Demo CPU and retained measurements fence exactly three runtime
assets: canonical `assets/guiyom-logo.svg`, `demo/sample.png` and
`demo/text-editor-sample.txt`, paired with their staged copies under the
selected target/profile's `demo/` directory. The collector includes the
canonical SVG outside `demo/` in its input inventory. Missing or nonregular
files, symlink parents, paths outside the expected roots and byte mismatches
are refused before launching the measured child. Asset state is checked
before launch, after the run and after owned cleanup; the CPU driver applies
the same contract per profile. This Demo-only test-tool contract does not
expand the retained collector's four other scopes or alter production asset
loading.

`assets/guiyom-logo.svg` is the canonical Guiyom logo. `rake demo-build`
stages it as `build/bin/<target>/<profile>/demo/guiyom-logo.svg`, beside the
independent opaque PNG sample and Text Editor document. Both Demo About routes
and the Images gallery reuse this staged SVG. The historical `demo/sample.svg`
is removed; `demo/sample.png` remains an independent sample, not a rasterized
logo, and no new PNG is required. The self-contained wordmark SVG has intrinsic size 320 by
100 rather than the former sample's 16 by 16. Existing layout policies remain
unchanged: About aspect-fits the wordmark, while the Images examples retain
their explicit scaling modes; intrinsic-size-dependent wrapping may differ.

Keep the `build/bin/<target>/<profile>/demo/` asset directory
with the executable when moving the demo. The demo captures this absolute asset
base in its existing application context at startup. POSIX launches resolve the
command through PATH and normalize symlinks; Windows uses the native executable
filename and preserves UTF-16 for the Text Editor document. Image filenames use
the image API's path representation.

On native Linux and FreeBSD, `rake demo` also makes the development input
method runtime explicit. If the operator supplies `CIM_PLUGIN`, it must name a
regular file and that exact override is preserved. Otherwise, when Guiyom owns
its dependency outputs, the runner invokes Cim's narrow `sample_libhangul`
producer into the selected `build/deps/cim` target/profile/static-pic root and
sets `CIM_PLUGIN` only for the demo process. When `CIM_BUILD_ROOT` is
externally supplied, Guiyom keeps it read-only and requires the matching
prepared sample plugin or an explicit `CIM_PLUGIN` override. This behavior is
limited to the interactive `rake demo` runner; `rake demo-build` remains a
pure build-and-asset-staging entry point. Other target families keep their
existing native text-input ownership.

Asset loading does not change or search the process working directory. File
Dialog initial-directory selection still uses the caller's working directory.
A missing or unreadable packaged asset remains a load failure; repository-source
paths are not a fallback. Asset staging compares file contents, so restored source
files with older timestamps still replace stale staged copies.

## Artifact Layout

The paths below show the default `GUIYOM_BUILD_ROOT=build`. With an external
build root, replace the leading `build/` with that absolute root; the relative
layout is unchanged.

```text
build/obj/<target>/<profile>/objects
build/obj/<target>/<profile>/c-runtime-static
build/obj/<target>/<profile>/c-runtime-relocatable
build/obj/<target>/<profile>/aggregate-static
build/obj/<target>/<profile>/aggregate-shared
build/obj/<target>/<profile>/demo
build/obj/<target>/<profile>/tests
build/obj/<target>/<profile>/systray
build/obj/<target>/<profile>/systray-tests
build/obj/<target>/<profile>/systray-acceptance
build/lib/<target>/<profile>/libguiyom.*
build/lib/<linux-or-freebsd-target>/<profile>/libguiyom.so.0
build/lib/<target>/<profile>/libguiyom_systray.*
build/bin/<target>/<profile>/guiyom-systray-tests
build/bin/<linux-target>/<profile>/guiyom-systray-acceptance
build/bin/<target>/<profile>/guiyom-demo
build/bin/<target>/<profile>/guiyom-unit-tests
build/bin/<target>/<profile>/test-skia
build/bin/<windows-target>/<profile>/skiada.dll
build/skia/out/<target>/<profile>/build.ninja
build/skia/source/<freebsd-target>/<profile>/BUILD.gn
build/skia/lib/<target>/<profile>/libskia.a
build/skia/binding/<windows-target>/<profile>/skia-bindings.obj
build/skia/binding/<windows-target>/<profile>/guiyom-renderer-skia-native.obj
build/skia/binding/<windows-target>/<profile>/skiada.def
build/skia/binding/<windows-target>/<profile>/libskiada.dll.a
build/gen/<linux-or-freebsd-target>/<profile>/guiyom-shared-symbols.txt
build/c-api/gen/<target>/<profile>/guiyom-c.json
build/c-api/bin/<target>/<profile>/*-smoke
build/ada-sdk/<target>/<profile>/guiyom-static-consumer.json
build/ada-sdk/<target>/<profile>/guiyom_shared_external.gpr
build/ada-sdk/<target>/<profile>/guiyom_ada_shared_smoke.gpr
build/ada-sdk/<target>/<profile>/bin/guiyom-ada-shared-smoke
```

Static and shared canonical variants share position-independent production
objects. C runtime SAL exchange metadata and aggregate/binder objects use
variant-specific directories so alternating builds cannot reuse the other
variant's library exchange. Both
artifacts use the same `libguiyom` identity in the ordinary library directory. On
Linux/FreeBSD the shared link name is `libguiyom.so` and its first published ABI-major
identity is the `libguiyom.so.0` file/SONAME.
Constituent objects may be reused only when target, profile, generated sources,
dependency inputs, compiler switches, and all other build-context inputs are identical.
A changed build context requires cleaning or otherwise isolating the constituent object
directories.

The selected-target `rake clean` task removes the selected build root's
`obj/<target>/<profile>` directory, so it removes both the former `core`/`ffi`
directories and the current `objects` directory without parsing the GPR graph.
`rake clobber` removes the complete selected build root; build-root validation
therefore runs before tasks are admitted.

## Cross-Compilation Boundary

Target, profile, generated-source, package, and dependency settings enter the
GPR graph through external values supplied by Rake.  Host tools and target
artifacts must not share output directories.  Cross builds must not execute
target probe binaries implicitly.

Non-Windows Skia cross builds use the target/sysroot/compiler inputs described
in `README.md`.  Windows Skia instead uses Skia's MSVC-compatible GN toolchain.
Rake requires explicit `GUIYOM_SKIA_WIN_VC`, `GUIYOM_SKIA_WIN_SDK`, and
`GUIYOM_SKIA_CLANG_WIN` roots and passes them as `win_vc`, `win_sdk`, and
`clang_win`.  On a non-Windows host the LLVM root must contain executable
`clang-cl` and `lld-link` binaries.  Generic `GUIYOM_SKIA_TARGET`,
`GUIYOM_SKIA_SYSROOT`, `GUIYOM_SKIA_CC`, `GUIYOM_SKIA_CXX`, and
`GUIYOM_SKIA_EXTRA_CXXFLAGS` inputs are rejected for a Windows Skia target.
Its fixed Skia/clang-cl bridge does not implement the non-Windows shared C++
override contract.

Windows Skia builds use the pinned bundled third-party sources for ICU,
HarfBuzz, Expat, libjpeg-turbo, libpng, libwebp, and zlib.  They do not resolve
those dependencies from the build host's system search paths.

`rake compile_windows_skia_binding` compiles the existing
`src/bindings/skia/skia-bindings.cpp` source with the same clang-cl/MSVC ABI,
links `skiada.dll` against the MSVC-compatible Skia `.lib` archives, and derives
a MinGW import library from the bridge's `skiada_*` exports.  GNAT/MinGW links
only `libskiada.dll.a`; no Skia `.lib` enters that graph.  C++ objects
created by the bridge remain opaque to Ada and are destroyed by the same
bridge.  The bridge currently accepts only the x86_64 Windows target and
requires `clang-cl`, `lld-link`, `llvm-nm`, and `llvm-dlltool` from
`GUIYOM_SKIA_CLANG_WIN`.  Windows executables or shared libraries that use Skia
therefore require `skiada.dll` on their runtime DLL search path.

The two first-party C++ bridge translation units use clang-cl `/EHsc` so their
`noexcept` C boundaries can catch and translate C++ exceptions. This does not
change vendor Skia compilation or admit asynchronous Windows faults as ordinary
recoverable failures. `ruby tests/test_windows_skia_binding.rb` verifies both
Debug/Release compile-command contracts without executing target code.

The Windows shared SDK uses GPRbuild's `libguiyom.dll` name and a distinct GNU
`libguiyom.dll.a` import library, not the static `libguiyom.a`. Windows C metadata
records both `shared_library` and `shared_import_library`. Rake owns one explicit
DEF export list derived from the existing C manifest and public-Ada object
allowlist; Ada variables retain `DATA` import semantics. GPR/GNU automatic
exports are disabled. A changed generated DEF or missing import library forces
the generated DLL to relink; timestamp invalidation assumes normal generation,
not copied artifacts with preserved old timestamps.

Windows shared ABI validation reads the actual PE export directory with
`llvm-readobj --coff-exports`, rejecting missing, extra, malformed, duplicate,
forwarded or null-RVA exports. `GUIYOM_READOBJ` selects the tool explicitly;
otherwise PATH and the selected Windows LLVM toolchain are searched. A COFF
symbol table alone does not establish the DLL's public export surface.
`ruby tests/test_windows_shared_exports.rb` covers both-profile export/link
contracts; `ruby tests/test_windows_c_library_name.rb` covers artifact metadata.
`ruby tests/test_windows_acceptance_bundle.rb` checks the complete demo-asset
inventory and failure-atomic staging. Fixtures do not replace real cross-link
or native execution; the [C API checkpoint](roadmaps/c-api.md#current-checkpoint)
records the remaining validation.

On case-sensitive build hosts, Skia GN metadata may spell Windows SDK import
libraries with casing that differs from the files in the extracted SDK.  The
Windows bridge resolves bare `.lib` names against GN's ordered `lib_dirs`
case-insensitively and passes the matched file path to `lld-link`.  Explicit
paths and linker switches are preserved unchanged.  This keeps the build
independent of shell environment setup such as `msvcenv-native.sh` while
retaining the same Windows library search order.

The pinned Skia revision `f1b406860c5e3302c55a831eb02d6a5d57e42b61`
disables the custom FreeType font manager on Windows because
`skia_use_freetype=false`, while `skia_enable_fontmgr_win` is enabled for a
Windows target.  The C ABI bridge therefore uses `SkFontMgr::RefEmpty()` for
its explicit empty-manager operation and `SkFontMgr_New_DirectWrite()` for the
Windows default manager.  A DirectWrite lookup of the generic family name
`sans-serif` may return no typeface, so the bridge falls back to
`legacyMakeTypeface(nullptr, SkFontStyle())` to obtain the Windows system default
typeface without hard-coding a family such as Segoe UI.  Linux and FreeBSD keep
the FontConfig default path, macOS uses CoreText, and remaining targets use the
core empty manager as the existing fallback.

With `is_component_build=false`, Skia's `:skia` component is a complete static
library and already carries its `fontmgr_win` public dependency.  Do not enable
FreeType or add a separate custom-empty archive merely to satisfy the bridge;
that would duplicate GN dependency policy and add an unnecessary dependency
surface.

The current Debian cross-build checkpoint uses target
`x86_64-w64-mingw32ucrt`, MSVC 14.51.36231, Windows SDK 10.0.26100.0, and LLVM
21.  The builder layout used for that checkpoint is:

```text
GUIYOM_SKIA_WIN_VC=$HOME/toolchains/msvc/VC
GUIYOM_SKIA_WIN_SDK=$HOME/toolchains/msvc/Windows Kits/10
GUIYOM_SKIA_CLANG_WIN=/usr/lib/llvm-21
```

LLVM 21 is the accepted Windows Skia compiler for this checkpoint.  An operator
attempt with `/usr/lib/llvm-19` failed, so LLVM 19 is not a validated substitute
for this configuration even when it is installed on the same Debian host.

The Windows Skia archives were cross-built successfully with PDF/XPS disabled.
At commit `f2b31dd1b0c3089f42c15154c21955a3afeda2e7`, the Debian checkpoint also
completed `rake compile_windows_skia_binding` successfully after resolving
case-sensitive Windows SDK library names and selecting the pinned Skia
revision's native DirectWrite font-manager path.  This closes the bridge
construction/link gate for `skiada.dll` and its MinGW import library.

At Guiyom commit `1aa721a09f00ac81b936c3648786a2594d4b4336`, the same
Debian builder first completed the production-library `rake build` for
`x86_64-w64-mingw32ucrt`.  Subsequent commits completed executable linking,
runtime-data staging, native font/resize/input paths, and demo asset handling.
The PRE-02 source checkpoint `64541b7` was accepted on Microsoft Windows 11 with
61/61 unit suites, 372 cases, 1,667/1,667 assertions, the Skia smoke executable,
and the interactive widget-gallery demo. Current KEYMOD source was later
revalidated from `guiyom-bin` commit `f1e9088`: all managed SHA-256 entries
matched, `guiyom-unit-tests.exe` passed 62/62 suites, 392 cases, and
1,795/1,795 assertions with zero failures, `test-skia.exe` passed, and the demo
completed. This automated/native run does not replace IME-specific interactive
composition acceptance.

### Windows Executable Cross-Build and Native Acceptance

Windows cross builds are producer-owned. Guiyom prepares Clair into
`build/deps/clair`, passes that same root read-only to Cim, and prepares Cim into
`build/deps/cim`. Clair owns its Windows native dependencies and generated
GPR configuration. Guiyom, Cim, and Clair all use that generated
`clair-windows-toolchain.cgpr`, including the shared Windows linker policy; Guiyom
does not duplicate dependency-private toolchain or linker rules.

A Debian UCRT debug build uses:

```sh
export TARGET=x86_64-w64-mingw32ucrt
export GUIYOM_BUILD_PROFILE=debug
export GUIYOM_SKIA_WIN_VC="$HOME/toolchains/msvc/VC"
export GUIYOM_SKIA_WIN_SDK="$HOME/toolchains/msvc/Windows Kits/10"
export GUIYOM_SKIA_CLANG_WIN=/usr/lib/llvm-21

rake test-build
rake windows-acceptance-bundle
```

`test-build` cross-compiles and links the Windows unit and Skia test executables
without executing target code. `windows-acceptance-bundle` additionally builds
the demo and atomically publishes a self-contained execution bundle under:

```text
build/acceptance/<target>/<profile>/
```

The bundle contains the unit executable, Skia smoke executable, demo,
`skiada.dll`, `icudtl.dat`, demo assets, source provenance, the PowerShell
runner, and the recursively observed non-system PE DLL closure. Runtime DLLs are
resolved from the selected target compiler or Clair's provider-owned Windows
dependency root; no external transport repository participates in compilation or
bundle construction.

Ordinary Git-backed producers retain revision and dirty-worktree provenance
(`format=1`). An explicitly frozen, Git-less first-party source snapshot
can instead set `GUIYOM_WINDOWS_ACCEPTANCE_SOURCE_MANIFEST` to an absolute
regular JSON file with exactly `guiyom`, `clair`, and `cim` entries. Each
entry supplies its *reported* source-base `head` and a complete
relative-path-to-SHA-256 `files` map, excluding generated `build/`
outputs and `third-party/` vendor contents. The bundle generator
revalidates every declared file and the complete first-party inventory
before publication; missing, changed, extra, escaping, or symlinked
source entries fail closed. The bounded `format=2` provenance names
`verified_archive`, records the exact manifest SHA-256, and labels the
per-project base revisions as reported rather than proving a Git commit
or claiming a clean worktree. Normal Git-backed builds require no
manifest. The archive contract does not make the optional transport
repository a compiler dependency. Its deterministic fail-closed fixture
is `ruby tests/test_windows_archive_provenance.rb`.

The maintainer's optional unified `windows-acceptance` Git repository transports
complete Windows native-acceptance bundles for multiple producer projects.
Guiyom's generated bundle is published under `bundles/guiyom/`:

```sh
cd ../windows-acceptance
./publish.sh guiyom ../guiyom/build/acceptance/x86_64-w64-mingw32ucrt/<profile>
```

The publisher treats the completed bundle as opaque, preserves producer bytes,
and creates a transport commit without defining artifact membership, runtime
closure, test order, or acceptance semantics. Remote publication remains an
explicit maintainer action. Guiyom does not depend on the transport repository
and the same bundle may be transferred by any other suitable mechanism.

On the Windows execution host, update the unified transport checkout first and
then start the Guiyom-owned runner in a separate PowerShell invocation:

```powershell
git pull
.\bundles\guiyom\run.ps1
```

The runner creates bundle-local `build/tmp/` for test-generated assets, then
executes the unit suite and Skia smoke before starting the interactive demo. `-SkipDemo` is intentionally partial acceptance and may be passed to the
same `bundles/guiyom/run.ps1` runner. Cross-build success is not a native-runtime
success claim, and the transport repository remains an optional delivery
mechanism outside the Guiyom build contract.

## Direct DRM Backend

Linux and FreeBSD production builds include `src/guiyom/display/drm`.  Rake
resolves `libdrm`, `libinput`, and `libudev` together with the existing XCB,
Wayland, and XKB pkg-config dependencies and passes their compiler and linker
options into `guiyom_config.gpr`.

The DRM C implementation is owned by `guiyom_objects.gpr`.  It is not a public
C SDK adapter and does not belong to the `Guiyom.C` interface closure.

## Optional Formal Model Tool

The TLA+ models under `docs/protocol/` can be checked with an external TLA+
Tools JAR. Guiyom does not bundle this optional tool, and ordinary build and
Demo tasks do not require it. The tool previously included in this development
snapshot was TLA+ Tools 2.0 (2026-04-09), revision
`389440f896955514ef5555462ec671cefc4f2e38`, SHA-256
`4c1d62e0f67c1d89f833619d7edad9d161e74a54b153f4f81dcef6043ea0d618`. Obtain it separately and record the actual version and
hash when reproducing a finite-model result.
