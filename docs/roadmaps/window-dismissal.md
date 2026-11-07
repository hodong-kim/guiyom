# Window Dismissal and Modal Visibility Roadmap

## Current Checkpoint

2026-10-09: the bounded implementation and automated validation are complete;
physical/native acceptance and the broader stress/fault goals below remain open.
Baseline is 19f45aae8e488688abd783ff50b5cbf60628f2c9. The implementation was
committed locally as `2d8c9a2`; no push was performed.

Final FreeBSD debug and release each pass 120 suites / 1,238 cases / 90,287
assertions, with zero failures/errors/diagnostics, plus normal dependency
preparation and all eleven downstream tasks. All 804 source files and Clair/Cim
source manifests stayed unchanged across both profiles. Final source aggregate:
b6898e15f3c873ec2ad578eb173af1f081abdd18aa068c8ff695ec16652f40c3.
The existing 12-launcher / three-root fixture also passed. Independent source
review found no remaining blocker; native Windows/Cocoa compilation/runtime and
compositor-backed Wayland acceptance were not run.

The maintainer explicitly chose Destroy_On_Close as the default for an
unconsumed ordinary Window close request. Window.create and About_Dialog.create
accept the common creation-time dismissal_policy; Window.request_close invokes
the same path as native close. Ada/C consumed requests remain authoritative.
Hide preserves content and configured modality, releases the active gate, and
allows explicit reuse; changed visibility retires held pointer/keyboard input
without discarding the Window-local focus target.

Confirmed RED results before their corresponding fixes:
- Hiding a configured-modal Window left its gate registered.
- An unconsumed ordinary Window close request did not destroy it.
- A held Space press could activate on its old release after hide/reopen.

The held-key case is part of safe reuse, not a new keyboard framework. A further
queued-input regression waits for the exact Queue Delivery_Id to complete,
with visible and reopened positive controls. It reproduced a hidden focused
control receiving ordinary key activity. The Window queue callback now observes
visible + Alive under LCBS before ordinary input admission; cleanup, cancellation,
Focus_Out and lifecycle/close events remain routable. This is admission
linearization, not cancellation of previously admitted concurrent callbacks.

Earlier probes were inconclusive: one used a Window listener that did not receive
the visible positive control; another checked counters before the exact queued
event completed. They are not defect or correctness evidence. The valid RED is
`hidden-delivery-red.log`; the corresponding focused GREEN is
`hidden-delivery-fixed.log` (4 suites / 87 cases / 455 assertions), before the
last reopened-positive-control assertion. These use synthetic test events through
the real Session queue and reference runtime, not physical native input.

Focused tests also cover callback cancellation/reentry/retirement/errors,
both-policy supersession, repeated reuse, hidden-Live finalize rejection,
About License/scroll/focus retention and a failure after the visibility commit.
Receipts are under `build/tmp/window-dismissal/final/`; prior candidate evidence
and the earlier platform-only Clair drift attempt remain separately archived.

## WD-03 follow-up: bounded independent Session modal reuse

The maintained test_hide_policy_independent_sessions regression passed 128 cycles,
each with four gate alternations over two configured-modal Hide-on-close Windows
in each of two independently owned reference Sessions. Every conflicting Show
preserved active/waiting/peer visibility, configured modality, exact identities
and Registry counts. Hide allowed the waiting Window in the same Session to show
while the other Session retained its visible modal Window. After the first Session
closed, its peer reused the same identities and then finalized successfully.

This adds one case and 2,050 assertions without production changes or test hooks.
Focused validation passed 4 suites/88 cases/2,507 assertions before an assertion
wording-only refinement. Final debug/release each passed 120 suites/1,239 cases/
92,337 assertions and zero failures, with normal dependency preparation and all
listed build/downstream tasks. All 823 source files and Clair/Cim inputs
remained unchanged; source aggregate:
`e967e428d166186cb49be6f25de56216f43b2351a0fc6594a7626f65020b7c75`.
Receipt, matching logs and dependency artifact hashes are retained under
`build/tmp/window-dismissal-isolation/final/`.

This is a finite logical lifetime/isolation regression. The two reference fixtures
have independent Runtime owners; it does not establish shared-Runtime pressure,
forced concurrency, global fairness, injected publication/retirement failure,
native acceptance, retained-memory bytes, latency bounds or indefinite stress.
The cleanup fence preserves the primary exception and refuses uncertain destructive
retry; compound cleanup failures were not injected. Remaining WD-03 fault/stress
and WD-04 native gates below stay open. Exact next work is a separately scoped
publication-failure/resource-pressure or operator-native slice when activated;
this result does not authorize a new framework or claim the whole matrix complete.

## WD-03 follow-up: hidden snapshot publication recovery

The maintained hidden_modal_snapshot_survives_publish_failure case uses the
existing Event Source fixture and a paused reference consumer. Actual Hide-on-close
crosses a full control-staging boundary with one injected try_publish rejection.
Before capacity returns, the exact Window identity and newer hidden/configured-modal
state remain committed, with one pending retry, one attempt and zero successes.
Legitimate Window opportunities are drained within the existing eight-opportunity
bound; they do not poll the retry. The next empty opportunity remains quiescent.

Returning the consumer's occupied token permits exactly one successful retry.
The replacement snapshot contains both exact owner identities and current control
revisions/visibility/configured modality. No duplicate incremental command remains,
and channel ownership is empty and balanced. After transport recovery the sibling
modal Window can show, hide and yield to the original retained identity again.
Source unregistration precedes Window retirement and complete fixture teardown.

Focused validation passes 1 suite / 16 cases / 122 assertions. Matching final
debug/release each pass 120 suites / 1,240 cases / 92,348 assertions, zero failures,
normal dependency preparation and the listed build/downstream tasks. All
823 source files and Clair/Cim inputs remain unchanged; aggregate:
49869deedb5253141059af353defee865262579bc96b15dcc733170d02585f2f.
Receipt, logs and dependency artifact hashes are under
build/tmp/window-dismissal-publication/final/. Production source is unchanged.

The initial fixture incorrectly expected the first post-Hide event-loop opportunity
to be empty, ignoring ordinary Window work. Its failed log is retained separately;
the corrected bounded drain plus unchanged retry counters is not a production
self-spin fix. This case establishes one publish rejection/capacity-return path,
not command-allocation exceptions, native Hide completion, active-gate observation
during the pending interval, forced retirement races or ambiguous boundary recovery.
The remaining WD-03 fault/resource and WD-04 operator/native gates stay open.
Further work requires a distinct supported seam and concrete missing oracle;
this result does not call for new production pause hooks or a generic fault framework.

The existing XCB test_position_native_failure_preserves_revision case already
checks failed unmap leaving Hide revision uncommitted, successful retry and equal-
revision replay suppression; a parallel fake-Hide framework would duplicate it.
That direct backend test is not physical reusable-window acceptance. In this
bounded audit, no additional ready-made narrow seam was found for command-allocation
failure or uncertain boundary release. Those goals remain open rather than
justifying production pause hooks. Windows/Cocoa and compositor-backed Wayland
acceptance remain operator/native work. The relevant existing test is
[tests-display_xcb.adb](../../tests/platform/linux_freebsd/tests-display_xcb.adb).


## WD-03 follow-up: retained real raster resources

2026-10-10: the bounded regression and matching-source validation are complete.
Two actual Hide-on-close Window
identities belong to separate Sessions sharing one Runtime and its raster budget.
The existing Reference backend consumes Create/Show/Hide/Destroy commands. Its
consumer handoff and exact control revision/counters establish settled observation
points. The fixture configures a reference native handle and 64×48 surface on each
Window's existing resource, then materializes all four real Skia raster slots.

Eight Hide/Show cycles per Window compare renderer identity, all four backing
addresses, target generation, complete pixel contents and exact reservations.
Every resource lease and present guard is released before each transition, so the
fixture cannot keep a resource alive across Hide or Destroy by its own retain.
Hide/Show re-observes existing pixels; it does not create fresh frames each cycle.
Logical retirement is confirmed by resource lookup disappearance. Reference has
no automatic native reclamation opportunity, so the paused fixture then calls the
existing deferred cleanup once and requires one physical-destroy counter increment
and an empty deferred queue. After that Window is reclaimed and its Session
finalized, the peer paints
new black frames with the same renderer/backings. Exact peer-only reservation and
final zero bytes/waiters/grants complement the resource lookup/identity checks.
The initial fixture incorrectly expected reservation release at logical retirement;
its failing observation (98,304 instead of 49,152 bytes) was corrected by separating
that boundary from explicit reclamation, not by changing production code.

This is Window policy plus real raster lifetime coverage. Reference realization
is fixture-configured and native present is a no-op; automatic Session rendering,
physical screen completion, forced concurrent races, allocator ABA exclusion,
fault injection, saturation and indefinite memory behavior are not established.
The cleanup uncertainty fence is source-reviewed, not a recovery guarantee after
an injected destructive failure. Production source is unchanged.

Focused validation passed 1 suite / 5 cases / 902 assertions. Final FreeBSD debug
and release each passed 120 suites / 1,246 cases / 93,996 assertions and the twelve
listed dependency/build/downstream tasks, with zero failures, errors or diagnostics.
This unit adds one case and 880 assertions. All 824 source inputs and Clair/Cim
source manifests remained unchanged across both profiles. Source aggregate:
1dd158d8abff6dc22be127512ef49bb995c8c31e387fd01852ba8ce85dbb20a8.
Receipt, focused failure/success logs, final logs and dependency artifact hashes
are under build/tmp/wd03-raster-retention/final/ and its parent directory.
Only three test files and three roadmap files changed. Existing WD-03 pressure,
fault/stress and WD-04 native gates remain open; this completed bounded unit does
not create another automatic work item without a distinct supported requirement.

## Verified baseline and gap

At the baseline revision:

- `Widget.dispatch_event` has no default Hide/Destroy action for Window_Close
  (widget body, lines 4410–4445). Listeners are then admitted and invoked; a True
  result consumes dispatch (lines 4454–4500). Generic Dialog returns a hidden,
  empty Window and leaves dismissal to its caller. **About's current destroy
  behavior is not evidence of a generic Window default.**
- About's Close Button and Window_Close listener converge on
  `close_owning_window`, which calls Window.destroy
  (`guiyom-widget-about_dialog.adb`, lines 470–498).
- `Window_Impl.root_set_visible` commits visibility/control revision and pointer
  retirement under LCBS, then allocates/submits Show or Hide outside that boundary
  (lines 2849–2918). It does not release the registered modal target.
- Registry input/text routing checks the modal identity without visibility
  (`guiyom-session-window_registry.adb`, lines 3411–3419, 3505–3514,
  3553–3571). Thus replacing About destroy with hide alone leaves a default-modal
  About blocking other Windows in its Session.
- Hidden Live Windows still block Session finalization (Registry, lines
  3144–3150). A Handle is non-owning. Window.destroy clears its caller's facade
  only after retirement returns (Window body, lines 136–143); a failure after
  logical retirement can leave a nonnull stale facade.
- Changed Show already restacks and requests supported activation
  (`guiyom-display-command_execution.adb`, lines 51–79). Equal-revision Show is
  skipped. The existing request_active_focus operation handles an already-visible
  Window, subject to its capability result.
- Hide retains content, resources and internal state. Window paint admission
  checks realization/renderability, not simply logical visibility
  (Window_Impl, lines 3849–3896). Neither zero hidden work nor a performance gain
  has been established.

These are source observations, not new runtime results. Source locations are
baseline references; the functions and their existing owners remain authoritative.

## Implemented contract and review boundaries

The normative common dismissal, active-modal and input-retirement contract is
owned by [runtime-model.md](../architecture/runtime-model.md#window-dismissal-and-active-modality).
[Package boundaries](../architecture/package-boundaries.md#about-construction-and-independent-window-modality)
owns About's use of that common policy. The existing architecture principles and
failure model remain authoritative; no second lifecycle manager, observer,
is_live API, queue, cache, Runtime owner or host orchestration has been added.

A Handle remains non-owning. An embedding owner can retain one Window for reuse,
but must close new admission, unregister future source delivery and establish
full callback/dispatch quiescence before retiring Windows and finalizing its
actual Session/Runtime owners. Hide does not imply idle work, released native
resources, bounded bytes or completed finalization. No reopen-speed, total-memory
or hidden-wakeup improvement is claimed from the identity/count regression.

Visibility retains the existing O(subtree) input-retirement walk; the atomic gate
transition holds the Session Z boundary for that walk, in addition to Window LCBS.
It adds no per-frame scan, task, cache or per-model allocation. The tradeoff is
Session-local serialization during explicit visibility transitions; no measured
latency bound for extreme widget counts is claimed.

The exact terminal-claim-to-Registry scheduling gap is source-reviewed rather
than forced by a new production pause hook. Existing control-race suites remain
part of validation. General ambiguous LCBS unlock failure has no new recovery
protocol here: the new dispatcher does not reacquire/retry its uncertain boundary,
and preserves the primary failure; this is not evidence of recoverable Session
quarantine. Allocation/publication and native failure evidence must be stated
separately from the injected postcommit local-retirement failure.

## Official toolkit evidence

Inspected 2026-10-09; these are design precedents, not claims of identical semantics
or new Guiyom platform validation.

- [GTK4 hide-on-close](https://docs.gtk.org/gtk4/property.Window.hide-on-close.html)
  explicitly chooses hiding instead of destruction; its documented default is
  False (the inspected API page identified library 4.23.4).
- [Qt Widgets 6.8 close](https://doc.qt.io/qt-6.8/qwidget.html#close)
  sends a close event, hides when accepted, and deletes only with
  WA_DeleteOnClose. An ignored event does not apply the close action.
- [WPF Window.Closing, .NET 9 documentation](https://learn.microsoft.com/en-us/dotnet/api/system.windows.window.closing?view=windowsdesktop-9.0)
  describes cancellation and a cancel-plus-Hide pattern for reusing one instance.
- AppKit separates [performClose delegate permission](https://developer.apple.com/documentation/appkit/nswindow/performclose(_:)),
  [orderOut hiding](https://developer.apple.com/documentation/appkit/nswindow/orderout(_:))
  and [release-on-close lifetime](https://developer.apple.com/documentation/appkit/nswindow/isreleasedwhenclosed).
  Native release defaults and ARC/window-controller ownership must not replace
  Guiyom's existing bridge/resource ownership.

The common lesson is explicit dismissal policy plus preserved cancellation and
lifetime boundaries, not a universal Hide or Destroy default.

## Execution phases and completion gates

1. **WD-01 — Audit and RED.** Inventory native Window_Close, ordinary/custom
   listeners, C listeners, concrete Close Buttons, generic Dialog, About and
   explicit host retirement. Settle generic opt-in/default behavior and callback
   ordering. Reproduce hidden modal input blocking, cancellation, duplicate and
   reentrant close, and late work across hide/reopen before implementation.
2. **WD-02 — Minimum common owner change.** Extend existing Window/Registry and
   Protocol transitions for the agreed policy and visible active gate. Let About
   select that policy; remove duplicate close decisions where proven redundant.
   Update the existing normative package/runtime/Window/lifecycle owners in the
   same implementation unit, referencing rather than duplicating their rules.
3. **WD-03 — Bounded regression coverage complete; broader stress/fault matrix open.**
   Current evidence covers the listed ordinary/reentrant close and modal cases,
   32 single-Window reuse cycles plus the follow-up 128-cycle independent-Session
   modal alternation, retained state, exact queued input, injected local
   postcommit retirement failure and the separate hidden-snapshot publication retry.
   The retained-raster follow-up adds actual Window/resource identity, four-slot
   storage and explicit deferred reclamation under a shared Runtime; it does not
   establish automatic native presentation or pressure/fault behavior.
   The remaining goals below are not claimed as
   completed stress, memory, publication-fault or native coverage. Cover default About destruction,
   both Hide paths, repeated reopen, modal/nonmodal siblings, conflicting Show,
   stale generations, retained License/scroll/focus, already-visible activation,
   hide publication failure, retirement ambiguity and callback quiescence.
   Exercise hidden-window recovery/lazy native realization, target retirement,
   resource saturation and failure storms. Assert bounded objects, bytes,
   references, queued work and per-opportunity progress across many owners;
   include multiple independent Sessions and long repeated cycles.
4. **WD-04 — Frozen-source automated integration complete; native acceptance open.** Run applicable
   focused tests, full debug/release suites and required downstream gates.
   Validate XCB hide/unmap/focus and recovery, compositor-backed Wayland
   unmap/remap, Windows native ownership/activation, and Cocoa main-thread
   delegate/orderOut/reopen behavior. Check DRM's existing unsupported transient
   capability independently of common dismissal semantics. Record native
   compilation/runtime gaps honestly; deterministic adapters are not native
   acceptance. Refresh source/dependency/doc receipts and obtain independent
   ownership/failure review before reporting implementation complete.

The earlier documentation-only commit did not implement this policy. AD-07's
FreeBSD demo open/close report covers its existing destroy behavior only and is
not acceptance of this planned reusable-window policy.
