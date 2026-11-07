# Clipboard Roadmap

## Current Checkpoint

- Status: CLIP-A through CLIP-E are complete. XCB and Wayland production plain-text
  backends have native evidence, and the CLIP-E audit accepts the hardened
  `Guiyom.Clipboard` surface as the current first-release Ada Clipboard contract.
- Public package: `Guiyom.Clipboard`.
- Clipboard remains a backend-neutral system service, not a Widget. It has no
  measurement, arrangement, rendering, focus, hit-test, or Widget-tree role.
- The existing bounded Session-owned logical state, Session/Display bridge, optional
  Clipboard backend role, and deterministic reference backend remain the implementation
  seam. CLIP-D adds only the public semantic facade and places `guiyom-clipboard.ads` in
  `SDK_Interface_Sources`; it adds no Clipboard owner, registry, task, or native state.
- The deterministic slice proves text write/read/clear, changed-event coalescing,
  one outstanding read per Session, explicit request identity/cancellation,
  teardown terminalization, callback reentry, stale closed-Session rejection,
  resource-limit rejection, and multi-Session isolation. These internal shapes
  are evidence, not a frozen public API.
- The CLIP-E audit hardened and accepts the current first-release candidate. Future
  concrete consumer/backend evidence may reopen the smallest affected Clipboard slice,
  but no Clipboard work remains active merely for completeness.
- CLIP-B adds native XCB ownership/serving, external UTF8_STRING reads, XFixes
  change/owner-loss observation, bounded direct-transfer limits, teardown-safe
  request handling, and explicit malformed/INCR terminalization without exposing
  XCB concepts through a public application package.
- CLIP-C now binds the core `wl_data_device_manager`/seat on the exact existing
  Wayland Display connection, serves copied plain text through `wl_data_source`,
  receives external `wl_data_offer` text through bounded nonblocking pipes, and
  routes all native progress through the existing backend task/Clair Event Loop.
  No Clipboard thread, second display connection, process-global authority, or
  polling loop was introduced.
- Wayland supplied two concrete API-bias findings before publication: native
  selection mutation is input-serial gated, so accepted logical set/clear state
  can require later native realization; and external selection visibility is
  focus scoped, requiring an internal `Completion_Unavailable` result distinct
  from unsupported/no-text. These are implementation evidence, not frozen public
  semantics.
- The authorized Debian GNOME Wayland rerun after hardening the synthetic XCB
  clipboard owner is clean: `XDG_SESSION_TYPE=wayland`,
  `WAYLAND_DISPLAY=wayland-0`, `DISPLAY=:0`, 93/93 suites, 646 cases, and
  3,421/3,421 assertions with zero failures. This confirms the earlier mixed
  Wayland/XWayland failure was test-peer routing ambiguity rather than a product
  backend regression; production XCB/Wayland code was unchanged by the fix.
- The dedicated operator-assisted fixture is now `rake
  wayland-clipboard-acceptance`. It creates one Guiyom Wayland Session plus an
  independent raw Wayland clipboard peer, and requires real compositor input
  serials only at explicit click prompts. It exercises caller-lifetime-safe
  Guiyom ownership, external native paste/read/change, conditional clear,
  serial/focus behavior, peer-close and stalled-transfer handling, teardown, and
  repeated Runtime/Session lifecycle without changing production backend state or
  public API.
- The diagnostic reruns rejected stale-offer routing and identified the concrete
  press/release serial-order defect plus the focus-scoped fixture sequencing race.
  Commit `8863f0b` keeps Clipboard mutation serial authority on input presses and
  bounds the fixture's `Completion_Unavailable` retry to a newer selection-change
  observation.
- On 2026-09-11 the authorized Debian GNOME Wayland run after `8863f0b` passes all
  six native stages: serial-gated Guiyom ownership, external native paste, external
  set/change/read, conditional clear preserving an external owner, peer-close transfer,
  and teardown during a stalled transfer. Three subsequent Runtime/Session lifecycle
  iterations also pass, ending with `Result: [SUCCESS] Native Wayland Clipboard
  acceptance passed.` This closes the CLIP-C native gate.
- The first operator-error review correctly found no titlebar-to-Widget input leak:
  production CSD titlebar/control/resize hit regions return before client pointer
  dispatch. A later operator report exposed a different side effect: `pointer_button`
  published the Clipboard serial before `point_in_client`, so pressing or dragging the
  titlebar could satisfy Stage 1 and realize a pending `set_selection` even though that
  press belonged to backend-owned window management rather than application content.
- The production pointer path now computes client routing first and publishes a Clipboard
  serial only for client-content presses. Keyboard press serial admission is unchanged.
  CSD titlebar, control-button, and resize-border presses therefore remain exclusively
  window-management input. Deterministic Wayland coverage preserves both press-only
  ordering and the new client-only pointer rule.
- The fixture keeps the passive `Label`, requested-Window focus gating, and visually
  marked raw peer added by the preceding operator-flow hardening. Stage 1 explicitly
  instructs the operator to click the white client area rather than titlebar/chrome.
- The first native check after the client-only serial repair confirms a titlebar press and
  drag no longer advances Stage 1 while the button is held, but releasing the drag still
  changed the display to Stage 2. Source review confirms the release path does not publish
  a Clipboard serial; the remaining defect was the fixture using any generic Clipboard
  `changed` callback as Stage-1 success. A compositor selection/focus re-notification at
  the end of CSD movement can therefore satisfy that indirect condition without any
  client-content press.
- Stage 1 now observes the actual native `Mouse_Button_Press` routed to the full-client
  instruction Label and advances only after that client-content event. Generic Clipboard
  `changed` notifications no longer advance Stage 1; Stage 2 remains the independent raw
  peer proof that the Guiyom selection was actually exported. This adds no production
  state or polling mechanism.
- The authorized operator regression recheck after `58f0fce` confirms the intended
  interaction exactly: pressing, dragging, and releasing the Guiyom CSD titlebar leaves
  Stage 1 unchanged, and only a subsequent click in the white client area advances to
  Stage 2. This closes the post-acceptance Stage-1 regression gate.
- Debug/release `rake wayland-clipboard-acceptance-build` and debug `rake test-build`
  pass with warnings treated as errors after the Stage-1 repair. The no-display `rake
  test` run executes 96 suites / 539 cases with 2,793/2,793 assertions passing; the 22
  suite errors are the existing Sonbal XCB/display environment boundary, and
  `Tests.Wayland_Contracts` passes.
- CLIP-D now exposes `Guiyom.Clipboard` through `SDK_Interface_Sources` with the explicit
  Session as the only owner-facing parameter. Public-path deterministic coverage passes,
  while capability records, public size limits, additional listener machinery, and C ABI
  expansion remain deliberately absent.
- CLIP-E native-path migration is implemented: the Wayland operator fixture uses only
  `Guiyom.Clipboard` for application operations and public semantic result/callback types;
  XCB native interoperability operations also use the public facade while its two explicit
  implementation-capability probes remain internal tests.
- The authorized Debian GNOME Wayland public-facade run after `e4d6d4b` passes all six
  stages through final `[SUCCESS]`, including external paste/read/change, conditional
  clear, peer-close handling, stalled-transfer teardown, and three repeated lifecycle
  iterations. CLIP-E then intentionally reopened the unreleased API for the audit findings
  below. After hardening commit `4ace236`, the authorized current-source rerun again passes
  all six stages and all three repeated Runtime/Session lifecycle iterations, ending with
  `Result: [SUCCESS] Native Wayland Clipboard acceptance passed.` This closes the CLIP-E
  native gate and the Clipboard audit.
- The DCTR audit found that an XCB/Wayland Clipboard backend wakeup failure was logged while
  already-accepted Session work remained pending. With no unrelated native event, an
  accepted read could therefore remain dormant indefinitely. The internal Clipboard
  backend wake now returns a status; failure records the existing sticky Display terminal
  failure and requests a Session recovery opportunity. Pending work remains Session-owned
  and is rebound to the replacement Display rather than gaining a Clipboard-specific retry
  queue, worker, or recovery owner. Deterministic Wayland fault injection verifies the
  failed wake becomes terminal Display failure.
- Saturation/recovery tests now prove that changed/completion state retained while the
  Session FIFO is full is delivered from the next existing Session processing opportunity,
  and that an accepted read survives a terminal Display replacement and completes exactly
  once on the replacement generation. This preserves the existing DCTR/EBRA execution and
  recovery boundaries rather than adding another scheduling mechanism.
- The API/lifetime audit now makes Clipboard text explicitly UTF-8, rejects malformed
  application text as `Submission_Invalid_Text`, and converts malformed advertised native
  text to `Completion_External_Failure`. It also makes public `Request_Id` opaque and
  Session-bound, rejects wrong-owner and previous-initialization cancellation, and prevents
  internal 64-bit request sequence wrap by failing closed on identity exhaustion. The
  `Session.Context` is tagged limited, so its storage address is stable for the valid token
  lifetime; use after the owning Session object's physical lifetime remains a caller
  lifetime violation.
- The final deterministic no-display run passes `Tests.Clipboard` and
  `Tests.Wayland_Contracts` with 2,829/2,829 assertions; the 22 suite errors remain only the
  existing Sonbal XCB/display environment boundary. Linux Xvfb passes `Tests.Clipboard`,
  `Tests.Wayland_Contracts`, and `Tests.Xcb_Clipboard`; the sole full-run failure remains
  the pre-existing `Tests.Thread_Stress` native-size prerequisite at 3,542/3,543 assertions
  with zero errors. Debug/release warning-as-error test builds, debug/release Wayland
  acceptance builds, `rake verify-ada-sdk-interface`, baseline `rake ada-shared-smoke`, and
  `rake verify-c-api-abi` pass. The optional Windows cross-build attempt stops before
  compilation because the current shell lacks the documented Skia Windows SDK/VC/Clang
  environment variables; it is not product failure evidence.
- A direct `Guiyom.Clipboard` import added experimentally to the build-tree Ada shared smoke
  exposed the already-deferred PPCA-B10 source-install question: compiling a public child
  spec from source also needs private/support dependency specs such as Session's internal
  closure and Clair. The experiment was reverted rather than widening the supported SDK;
  PPCA-B10 must choose the installed source/support metadata layout before release while
  keeping `SDK_Interface_Sources` as the compatibility allowlist.
- Exact next point: Clipboard has no active follow-up gate. Follow the portfolio
  [Active Execution Order](README.md#active-execution-order); reopen Clipboard only for concrete consumer,
  backend, or defect evidence. C ABI expansion remains deferred without a concrete consumer.

## Goal And Scope

The minimum capability lets an application:

- obtain access to the ordinary system clipboard associated with an explicit
  Guiyom Session;
- request the current text without synchronously waiting for a native peer;
- replace the clipboard with Guiyom-owned text;
- clear Guiyom's ordinary clipboard content when the backend supports that
  semantic; and
- observe that the clipboard content or ownership has changed without eagerly
  transferring the content.

This roadmap is toolkit-level. A concrete consumer may trigger implementation,
but the API shall not encode download, URI recognition, media, application
activation, or another application-specific policy.

The service shall remain usable by independently owned hosts and multiple
Runtime/Session instances. No mutable package-global clipboard, hidden current
Session, process-global listener registry, or function-static owner is permitted.
An operating system may expose process-global clipboard facilities; Guiyom does
not mirror that external global state with hidden Guiyom authority.

## CLIP-D Public API Shape And Decisions

The extracted first-release Ada surface is:

```text
Guiyom.Clipboard

set_text(session, text, result)
clear(session, result)
request_text(session, callback, user_data, request, result)
cancel_request(session, request) -> Boolean
set_changed_callback(session, callback, user_data, result)
clear_changed_callback(session)
```

Every operation borrows the explicit `Guiyom.Session.Context` that already owns Clipboard
logical state. No `Clipboard.Context`, non-owning facade handle, stale-handle registry, or
hidden current Session is needed. A closed Session rejects new operation admission through
`Submission_Closed`.

Clipboard `String` payloads are well-formed UTF-8 byte sequences. Malformed application
text is rejected before admission as `Submission_Invalid_Text`; a native peer that
advertises text but supplies malformed UTF-8 terminates the read as
`Completion_External_Failure` without publishing invalid text to the application. The
internal 16 MiB bound is checked before UTF-8 validation so oversized input remains
bounded-cost rejection.

Explicit request identity and cancellation survive CLIP-D because a native text read is an
asynchronous transaction with one terminal result and can remain in flight while a peer,
Display, or Session lifetime changes. The public `Request_Id` is an opaque Session-bound
token rather than the backend sequence itself: wrong-owner cancellation is rejected, a
completed or previous-initialization token has no authority, and internal request identities
are never recycled within one physical Session storage lifetime. Exhausting the 64-bit
internal identity space fails closed as `Submission_Resource_Limit` instead of wrapping.
Tokens are discarded after terminal completion and must not outlive the owning Session
object's physical storage. `Completion_Unavailable` also survives because
Wayland can support text reads while focus-scoped native selection authority is temporarily
unavailable. `Completion_Unsupported`, `Completion_External_Failure`,
`Completion_Resource_Limit`, and `Completion_Cancelled` remain distinct terminal outcomes
because the native slices exercise those failure domains.

A public capability record and public maximum-text-size constant are deliberately omitted.
Support and write bounds can differ by backend and Display generation; admission and
completion already report `Submission_Unsupported`, `Submission_Resource_Limit`,
`Completion_Unsupported`, or `Completion_Resource_Limit` without exposing implementation
limits as application state. The fixed 16 MiB core safety ceiling remains internal.

Change observation remains one coalesced callback registration per Session. Current
requirements do not justify a second listener registry or listener-token namespace.
`clear_changed_callback` closes future admission but is not a callback join; callers that
allow concurrent Session processing retain responsibility for synchronizing the lifetime
of already-admitted callback code and `user_data`.

`request_text` remains asynchronous with respect to native transfer. Accepted callback text
is borrowed only for the completion callback duration. `set_text` copies accepted caller
text before returning; a later accepted set/clear may supersede an earlier pending write,
and empty text remains distinct from `clear`.

Public result and callback types are canonical values in `Guiyom.Clipboard`. The
implementation-only `Guiyom.Protocol.Clipboard` reuses those semantic values but keeps its
64-bit request sequence private; the public facade wraps that sequence in the opaque
Session-bound `Request_Id`. Internal work items, capability records, transfer bounds, and
the Session/Display callback seam remain implementation-only. No C API is added because no
concrete C consumer requires Clipboard yet.

## Ownership And Execution Constraints

The initial working ownership relation is:

```text
explicit Runtime
    |
    v
Session
    |
    +-- Session-side Clipboard logical state / facade lifetime
    |
    `-- exact Display instance
           |
           `-- backend-native clipboard transfer/ownership work
```

This diagram is a design constraint, not a requirement to add new objects for
all boxes. Reuse existing owners and handoff mechanisms where their contracts are
sufficient.

Clipboard content retained after `set_text`, pending request state, listener
state, native offer/source state, and any transfer buffer each require one exact
owner, finite lifetime, and teardown rule. Session shutdown must close new
admission, settle or cancel accepted work without ambiguous callbacks, stop
native entry, and release retained data before the supplying owner disappears.

Native peer data is untrusted external input. The implementation shall establish
finite bounds for outstanding work and accepted text bytes before public API
freeze. It shall not accumulate an unbounded request queue, changed-event history,
retry list, or native transfer buffer. Large transfers must either use a bounded
transfer strategy compatible with the text API or terminate with an explicit
resource-limit/external-failure result. The exact byte/count limits are selected
from implementation evidence rather than invented in this planning document.

## DCTR/LCBS/EBRA Conformance During Implementation

DCTR/LCBS/EBRA conformance is an implementation and validation gate, not a reason to
prematurely enlarge the API. Each vertical slice shall be reviewed against the
current source architecture and patent/source mappings before its public shape is
kept.

### DCTR: command transport and saturation recovery

Determine DCTR applicability per Clipboard operation rather than assuming every
operation is a display-control snapshot state.

- A `set_text`/`clear` path may represent latest desired clipboard ownership or
  content and may be able to reuse existing bounded non-blocking handoff/recovery
  semantics.
- A `request_text` operation is a transient transaction with a terminal outcome;
  it must not be silently discarded merely because a latest-state snapshot can
  replace display-control work.
- Reuse the existing Command Channel only when its ownership, saturation, and
  terminalization contracts are semantically correct for the operation.
- If concrete evidence proves that clipboard transfer needs a different handoff,
  add the smallest bounded mechanism and document why the existing one cannot
  satisfy the requirement. Do not create clipboard-specific snapshot recovery by
  analogy alone.

The producer path shall not wait for native clipboard progress merely to release
Guiyom logical authority. Saturation or native delay must have explicit bounded
ownership and a deterministic failure/recovery/cancellation outcome.

### LCBS: caller-flow logical-state safety

Clipboard is not part of the Widget tree. Do not make it a Widget or manufacture
Widget cached-lock-target state solely to obtain LCBS behavior.

Public operations that read or mutate Guiyom Clipboard logical state shall do so
under the correct explicit owner/concurrency boundary and, where their semantics
are synchronous, complete that logical access in the caller execution flow. A
main-loop/UI-thread marshal is not the authority condition for state safety.

If implementation introduces a Session-bound facade or internal object, its
lifetime pin/admission/teardown behavior must be explicit and must not permit a
stale handle, callback, or request to acquire new logical authority after the
owning Session begins retirement.

### EBRA: Session/Display execution-boundary separation

Native clipboard protocol work belongs to the backend-native execution authority
associated with the exact Session/Display lifetime. The application-facing
Clipboard facade shall not directly manipulate XCB selections, Wayland data
objects, Windows clipboard handles, Cocoa pasteboards, or equivalent native
resources from an arbitrary caller flow.

Forward native work must cross an explicit bounded handoff whose responsibility
transfer is unambiguous. Native completion and changed observations must return
through the Session-side processing model before application callbacks are
invoked; a Display/backend worker shall not directly call borrowed application
callbacks.

An external loop, Clair loop, native message loop, or toolkit-owned worker
provides processing opportunities only. Loop/thread identity does not replace
Session/Display validity, ownership, or native-resource authority.

## Implementation Sequence When Activated

### CLIP-A. Internal Contract And Deterministic Reference Slice — complete

Before exporting a public Clipboard spec:

- identify the exact existing Session/Display owners that can carry Clipboard
  logical and native state without a parallel hierarchy;
- implement the smallest internal text read/write/change path or deterministic
  reference seam needed to exercise ownership and completion;
- define accepted-request terminal outcomes, teardown ordering, and bounds; and
- add deterministic tests for multi-Session isolation, stale lifetime,
  cancellation/teardown races, callback reentry, resource-limit failure, and
  changed-event coalescing.

Do not add the package to `SDK_Interface_Sources` in this phase.

### CLIP-B. First Concrete Desktop Backend — complete

Implement the smallest production backend slice sufficient for plain text. XCB
is the current first candidate because it exposes delayed selection ownership,
request/reply, ownership change, and large-transfer pressure explicitly.

Validate native ownership after `set_text` returns, external-owner text reads,
owner change, unavailable/unsupported paths, peer exit, malformed/oversized
input, Session teardown during transfer, and repeated lifecycle.

If XCB-specific concepts begin leaking into the application surface, stop and
repair the backend-neutral contract before continuing.

### CLIP-C. Second Concrete Desktop Backend — complete

Implement the same semantic slice on Wayland or another materially different
production clipboard model. The current candidate is Wayland data-device/source/
offer transfer.

Use this second backend primarily as an API-bias test. If the first API shape
cannot express the second backend without hidden blocking, leaked native types,
new global authority, ambiguous cancellation, or weakened bounds, revise the
unreleased API instead of adding compatibility shims.

### CLIP-D. Public API Extraction And SDK Decision — complete

After the vertical slices stabilize:

- reduce the surviving application operations to the smallest public contract;
- decide whether request identity/cancellation, explicit capability queries, or
  resource-limit controls are actually required;
- document callback execution/lifetime and stale-handle behavior;
- add `Guiyom.Clipboard` to the Ada SDK allowlist only after visible dependencies
  are backend-neutral and supported; and
- expose C API only if a concrete C consumer requires it. Ada completion does not
  automatically require expanding the frozen C symbol surface.

### CLIP-E. Architecture And Acceptance Audit — complete

Before calling the API stable:

- audit the implementation against DCTR, LCBS, and EBRA using current source mappings
  rather than assumptions from this roadmap;
- run warning-as-error build and the applicable complete/restricted regression;
- run deterministic fault-injection, saturation, multi-Session, repeated
  initialize/finalize, callback-reentry, stale-generation, and oversized-input
  tests;
- run native interoperability against external clipboard owners on each claimed
  production backend; and
- update only the architecture/evidence mappings actually affected by the final
  implementation. Do not duplicate patent text or convert this roadmap into a
  second normative architecture document.

If the audit requires an API change, change the unreleased API and repeat the
relevant validation. DCTR/LCBS/EBRA conformance has priority over preserving a
pre-implementation signature.

## CLIP-D Completion Evidence 2026-09-11

- `Guiyom.Clipboard` is a thin backend-neutral Ada facade over the existing explicit
  Session owner. The public spec uses only `Guiyom.Session`, standard `Interfaces`, and
  `System`; its body delegates through the implementation-only Session Clipboard bridge.
- The SDK surface keeps `Request_Id`, cancellation, submission/completion outcomes, and one
  coalesced change callback. It deliberately omits a Clipboard handle/context, capability
  record, public transfer-size limit, multi-listener registry, and C API expansion.
- At CLIP-D extraction, `Guiyom.Protocol.Clipboard` reused the public semantic values.
  CLIP-E later keeps public result/callback semantics canonical while separating the
  internal numeric request sequence from the opaque Session-bound public request token.
  Internal work/capability/native-transfer structures remain private to the implementation.
- `Tests.Clipboard` exercises the public facade for changed registration, copied write,
  asynchronous read, clear/no-text, request cancellation, and closed-Session rejection.
  The current no-display run passes 2,803/2,803 assertions; its 22 suite errors remain the
  existing Sonbal XCB/display environment boundary and `Tests.Clipboard` passes.
- Debug and release warning-as-error `rake test-build`, `rake verify-ada-sdk-interface`,
  baseline `rake ada-shared-smoke`, and `rake verify-c-api-abi` pass. The SDK verifier now
  explicitly classifies `Guiyom.Session.Clipboard_Bridge` as implementation-only.
- CLIP-E has now migrated native application-operation paths to `Guiyom.Clipboard`.
  Wayland no longer imports the internal Clipboard protocol/bridge in its operator fixture;
  XCB retains the bridge only for implementation capability probes. Debug/release Wayland
  fixture builds pass, and Linux Xvfb passes all four `Tests.Xcb_Clipboard` scenarios
  through the public facade.
- The later public-facade Wayland operator run reaches final `[SUCCESS]`. CLIP-E then
  applies additional pre-publication lifetime/liveness hardening, whose current-source
  native rerun is tracked in the CLIP-E audit evidence below.

## CLIP-E Audit Evidence 2026-09-11

- DCTR: accepted Clipboard work is Session-owned and bounded; backend wake failure now enters
  the existing sticky Display-failure/Session-recovery path instead of being log-only.
  Session event-queue saturation retains callback state and does not move application
  callbacks onto Display execution.
- LCBS: Clipboard logical/request/callback state remains under the Session-owned Clipboard
  mutex; application callbacks are detached under the lock and invoked after release.
  Public tokens are owner-bound, wrong-owner/stale-generation cancellation is rejected, and
  request identity exhaustion cannot wrap into ABA reuse.
- EBRA: native Clipboard work still executes on the exact existing Display backend task and
  native connection. Recovery rebinds pending Session work using the exact source-Display
  identity; no second Display, Clipboard thread, process-global owner, or polling loop was
  introduced by the audit repairs.
- Failure/lifetime: malformed UTF-8 and oversized input have explicit bounded outcomes;
  cancellation and Session teardown retain exactly-one terminal completion; callback
  reentry, multi-Session isolation, repeated Session initialization, Display replacement,
  FIFO saturation, wakeup fault injection, identity exhaustion, and external peer failure
  all have deterministic coverage.
- API-excess review keeps the six-operation Ada surface, one changed callback registration,
  asynchronous request/cancellation, and explicit results. Capability records, native
  handles/MIME types, public transfer-size constants, synchronous nested-loop reads,
  additional listener registries, and C ABI expansion remain omitted.
- The audit reuses existing DCTR/LCBS/EBRA ownership/recovery mechanisms and does not change their
  patent/source-mapping core; no patent text or filing mapping is duplicated merely because
  Clipboard exercises those mechanisms.
- Automated validation and current-source native validation are complete. The authorized
  Debian GNOME Wayland rerun after `4ace236` passes all six operator stages and three
  repeated lifecycle iterations, ending with final `[SUCCESS]`; no CLIP-E acceptance gate
  remains.

## CLIP-A Completion Evidence 2026-09-08

- The active consumer request moved Clipboard from planning into the current
  spiral. CLIP-A is implemented without exposing a public Clipboard package.
- Ownership remains inside existing authorities: Session owns bounded logical
  request/write/listener state; the exact Display instance owns retained native
  serving state; the bridge carries work/completion across that existing boundary
  without a second Runtime, Display, Widget tree, manager, or process-global owner.
- The deterministic reference backend implements the optional internal Clipboard
  backend role and executes external-owner changes and Clipboard work on its managed
  backend task. Application completion/change callbacks are delivered only from a
  Session processing opportunity, never directly from Display execution.
- The first slice deliberately bounds each Session to one pending write and one
  outstanding read, bounds retained/transferred text to 16 MiB, coalesces changed
  observations, copies accepted write text into Guiyom ownership, and gives every
  accepted read one terminal completion including cancellation/teardown.
- Deterministic `Tests.Clipboard` covers text roundtrip/clear, changed coalescing
  and callback boundary, busy/cancel/teardown behavior plus closed-Session stale
  rejection, multi-Session isolation, completion callback reentry, and oversized
  text rejection/recovery.
- Debug and release warning-as-error `rake test-build`, debug `rake demo-build`,
  and `rake verify-ada-sdk-interface` pass. The current no-display runner executes
  92 suites / 526 cases with 2,694/2,694 assertions passing; its
  21 errors are the known XCB connection-environment failures and `Tests.Clipboard`
  passes. Xvfb executes 91/92 suites / 640 cases with 3,383/3,384 assertions; only
  the pre-existing `Tests.Thread_Stress` native-size prerequisite fails.
- The internal Clipboard protocol adds one implementation-only SAL closure spec;
  the public Ada SDK allowlist remains unchanged and no C ABI surface is added.
- CLIP-A is therefore closed. Its next point was CLIP-B XCB plain-text native
  ownership/transfer implementation. Public API extraction remains deferred to
  CLIP-D after native evidence.

## CLIP-B Completion Evidence 2026-09-09

- The production XCB Display now implements the internal Clipboard backend role
  on the exact existing XCB connection and backend event-loop authority. It owns
  one unmapped InputOnly requestor/owner window per Display instance; no second
  X connection, Clipboard task, process-global registry, Widget, or polling loop
  was introduced.
- `set_text` acquires the ordinary `CLIPBOARD` selection and retained text is
  served later to external peers through `TARGETS` and `UTF8_STRING`
  SelectionRequest handling after the caller's source lifetime has ended.
  `clear` performs an X-server-grabbed owner query plus conditional release so a
  concurrent external owner cannot be erased by a query/release race.
- External reads issue `ConvertSelection` asynchronously and complete only after
  the XCB backend observes SelectionNotify. XFixes selection-owner events drive
  changed hints and terminalize an in-flight read when its peer disappears. The
  tiny XFixes request shim uses only the existing core XCB dependency: it performs
  core `QueryExtension` plus raw protocol requests and keeps no mutable extension
  cache or process-global authority, so no `libxcb-xfixes` development dependency
  was added.
- Native write admission is bounded by the lesser of the internal 16 MiB text
  budget and the X server's direct-request capacity with conservative protocol
  overhead. This concrete evidence adds an implementation-only
  `max_text_bytes` capability used by Session admission; it is not a frozen public
  API decision. Incoming direct properties are capped at 16 MiB. Malformed type/
  format replies terminate as external failure, oversized replies terminate as
  resource limit, and X11 `INCR` streaming is deliberately not implemented in
  this minimum slice: an INCR offer terminates explicitly as resource limit and
  the hidden requestor window is reset so a hostile/stalled peer cannot retain an
  unbounded streaming transaction.
- If XFixes observation is unavailable, the XCB backend does not advertise
  asynchronous external text read/change-notification capability; core X11
  write/conditional-clear capability remains independently represented. This
  avoids pretending that a vanished peer can be terminalized without an owner-loss
  observation source.
- New native `Tests.XCB_Clipboard` covers retained ownership/serving to an
  independent XCB peer, conditional clear that preserves an external owner,
  external UTF8_STRING reads, XFixes owner-change and peer-exit terminalization,
  malformed reply rejection, explicit INCR resource limiting, Session teardown
  during an in-flight native read, backend-specific write admission bounds, and
  repeated initialize/finalize ownership recreation. Its synthetic external owner
  also behaves correctly when another X11 client requests TARGETS/UTF8 concurrently:
  only the request carrying Guiyom's dedicated conversion property is consumed by
  the scenario, while unrelated requests are served rather than mistaken for the
  transaction under test.
- Debug and release warning-as-error `rake test-build`, debug `rake demo-build`,
  `rake verify-ada-sdk-interface`, `rake verify-c-api-abi`, static/shared
  `rake c-smoke`, `rake ada-shared-smoke`, and `rake systray-test` pass. The
  project-local XFixes shim remains hidden from the public shared symbol surface.
- The no-display runner executes 93 suites / 527 cases with 2,694/2,694 assertions
  passing; its 22 errors are display-environment failures, including the new
  native XCB Clipboard suite being unable to open its peer connection without
  `DISPLAY`. Xvfb executes 92/93 suites / 644 cases with 3,407/3,408 assertions;
  the only failure is the pre-existing `Tests.Thread_Stress` native-size
  prerequisite. All four XCB Clipboard native scenarios pass there.
- Authorized FreeBSD 15.1 X11 current-source acceptance now passes 93/93
  suites, 645 cases, and 3,419/3,419 assertions with zero failures. In particular,
  all four native `Tests.XCB_Clipboard` scenarios pass against the real FreeBSD X
  server/XFixes environment, providing native cross-platform evidence beyond the
  Linux Xvfb and mixed Wayland/XWayland runs.
- CLIP-B is therefore closed. Its next point was CLIP-C Wayland plain-text
  native ownership/transfer implementation. The candidate application API remains
  private and intentionally unfrozen until the second backend tests it.

## CLIP-C Technical Implementation Evidence 2026-09-09

- The production Wayland Display now implements the same internal Clipboard
  backend role using the existing `wl_display`, registry, seat, backend task, and
  Clair Event Loop. It binds core `wl_data_device_manager` only when advertised
  and owns its data-device/source/offer state under that exact Display lifetime.
- `set_text` and `clear` keep only one latest desired native action. Wayland
  selection mutation is serial gated: key/button ingress records the native event
  serial, focus loss invalidates that authority, and the backend realizes the
  latest desired state only when it has usable serial authority. This avoids an
  unbounded retry/work queue while exposing a real API question for CLIP-D: an
  accepted logical write can temporarily lead native realization instead of
  implying an immediate compositor acknowledgement.
- Every accepted source text is copied into native-source lifetime before the
  Display work item can release its previous storage. A compositor `send` request
  copies the immutable payload into one of four fixed outgoing transfer slots.
  Each transfer is at most 16 MiB and each readiness callback performs at most
  four 16 KiB writes. Closed paste peers are handled with thread-local SIGPIPE
  masking/consumption around nonblocking writes; Guiyom does not alter the host
  process SIGPIPE disposition.
- External reads prefer `text/plain;charset=utf-8`, fall back to `text/plain`,
  and use one nonblocking pipe watched by the existing backend Event Loop. Input
  is capped at 16 MiB and each readiness callback performs at most four 16 KiB
  reads. Event-loop sources are removed before their fds are closed; teardown
  removes loop ownership first and then releases all retained transfer state.
- Core Wayland exposes the current selection offer only within the seat/focus
  visibility model. CLIP-C therefore adds the implementation-only
  `Completion_Unavailable` result for a supported Clipboard backend that cannot
  currently provide an authoritative external selection. Focus loss discards the
  borrowed offer view rather than pretending that stale data remains current.
- `clear` is conditional on Guiyom still retaining its current native source. A
  compositor cancellation/external replacement retires that source and emits a
  coalescible changed hint, so a later clear does not erase another owner's
  selection. Registry removal detaches data-device state before seat/manager
  destruction; later registry reappearance can reattach without a parallel owner.
- Deterministic `Tests.Wayland_Contracts` adds one Clipboard scenario covering
  absent/present capability shape, serial-gated latest desired state, MIME
  preference, fixed transfer/byte bounds, and closed-pipe SIGPIPE containment.
- Debug and release warning-as-error `rake test-build`, debug `rake demo-build`,
  `rake verify-ada-sdk-interface`, `rake verify-c-api-abi`, static/shared
  `rake c-smoke`, `rake ada-shared-smoke`, and `rake systray-test` pass. The
  Wayland Clipboard glue adds no exported public C symbols and the public Ada SDK
  surface remains unchanged.
- The no-display runner executes 93 suites / 528 cases with 2,701/2,701
  assertions passing; its 22 errors remain display-environment failures. Xvfb
  executes 92/93 suites / 645 cases with 3,414/3,415 assertions; the only failure
  remains the pre-existing `Tests.Thread_Stress` native-size prerequisite.
- This Sonbal environment has no Wayland compositor/`WAYLAND_DISPLAY`, so it
  cannot itself provide real compositor interoperability evidence. The authorized
  Debian GNOME Wayland rerun (`XDG_SESSION_TYPE=wayland`,
  `WAYLAND_DISPLAY=wayland-0`, `DISPLAY=:0`) now passes 93/93 suites, 646 cases,
  and 3,421/3,421 assertions after the test-only XCB peer-routing correction.
  Debug/release warning-as-error `rake test-build` pass and Xvfb remains at
  92/93 suites / 645 cases / 3,414/3,415 assertions with all XCB Clipboard
  scenarios passing and only the existing Thread_Stress native-size prerequisite
  failing.
- The dedicated native fixture is now implemented as a separate test-only project
  and Rake target. Its external peer opens an independent raw `wl_display` only
  inside the fixture, binds the minimum core protocol versions needed for one
  input serial and ordinary selection transfer, and owns bounded 16 MiB receive
  storage. The production Wayland backend still has exactly one Display connection
  and no Clipboard-specific thread or polling loop.
- Fixture callback observation state is one explicit main-owned protected object
  passed through the existing callback `user_data`; the harness adds no mutable
  package-global, process-global, or hidden current state.
- The fixture deliberately mutates and releases caller-owned Guiyom text before
  the external peer pastes it, verifies external selection read/change and
  conditional clear preservation, sends a 2 MiB Guiyom selection into a peer that
  closes its pipe, then leaves a second receive pipe stalled while Guiyom tears
  down. Transfer progress remains bounded by the production backend; teardown is
  required to finish within five seconds. Three additional Runtime/Session
  initialize/finalize cycles check for backend/callback diagnostics. Operator
  clicks provide actual compositor serial/focus transitions rather than synthetic
  protocol state.
- Debug and release `rake wayland-clipboard-acceptance-build` pass under
  warnings-as-errors. Current debug/release `rake test-build`, debug
  `rake demo-build`, `rake verify-ada-sdk-interface`, `rake verify-c-api-abi`,
  `rake c-smoke`, `rake ada-shared-smoke`, and `rake systray-test` pass; the public Ada
  SDK and C ABI remain unchanged. The run target also fails closed before building
  when `WAYLAND_DISPLAY` is absent.
- This Sonbal environment still has no persistent `WAYLAND_DISPLAY`, so compositor
  evidence is operator-supplied. The authorized CLIP-C titlebar/client regression, CLIP-D
  public-facade run, and final CLIP-E current-source rerun all reached their required
  successful checkpoints; no Clipboard native acceptance gate remains.

## Completion Criteria

The minimum Clipboard slice is complete only when all of the following hold:

- application code can set, request, and observe ordinary system clipboard text
  through a backend-neutral Guiyom surface;
- no Widget dependency or mutable Guiyom process-global clipboard authority is
  introduced;
- accepted text ownership survives the caller's source lifetime correctly;
- native reads do not synchronously block the caller on peer progress;
- pending requests, notifications, retained content, transfer bytes, retries,
  and teardown work have explicit finite bounds and failure semantics;
- Session teardown and native failure cannot produce use-after-free, duplicate
  terminal callbacks, silent request loss, or ambiguous ownership;
- multiple Sessions/Runtime contexts remain isolated according to their explicit
  owners even when they share an external OS clipboard facility;
- at least the claimed production backends pass native interoperability and
  lifecycle checks; and
- the final public API has passed the implementation-based DCTR/LCBS/EBRA audit.

## Explicitly Deferred Until Concrete Demand

The minimum slice does not include:

- X11 PRIMARY selection or macOS find pasteboard modes;
- images, rich text, HTML, files, URI lists, or arbitrary MIME/data formats;
- a public `Content_Provider`, `Transferable`, MIME registry, or format plugin
  system;
- drag-and-drop;
- clipboard history or persistence;
- synchronization across machines or Sessions;
- automatic parsing or activation behavior in response to clipboard changes;
- synchronous `get_text` implemented through nested event-loop execution;
- C API exposure without a concrete C consumer; or
- a Clipboard Widget, visual inspector, or settings UI.

Add any deferred capability only after a concrete consumer or backend requirement
proves it is part of the smallest sound next slice.
