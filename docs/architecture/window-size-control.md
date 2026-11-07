# Native Window Client-Size, Position, and Creation Control

## Scope

Native client-size, application-selected position, creation-time role/decoration, and
usable-area observation are Window and Display protocols. They are separate from Widget measurement, `Size_Policy`,
`Measure_Result`, arrangement, and committed Widget geometry. A Widget size policy
never emits a native resize or move command, and a native size/position request
never mutates Widget size policy or root geometry.

This document describes in-process state and command semantics. It does not
define a public C API or a serialized wire format.

## Requested and observed size

`request_client_size` submits a one-shot native request. The request remains
pending until a native resize observation reports an applied size-control
revision at least as new as the request revision. Repeating the same request
creates a new revision and command because a previous command may have been
lost or ignored.

Requested size is not authoritative. A Window manager may choose another size.
Only an actual backend native observation establishes `observed_client_size`. The first
valid observation schedules layout even when its numeric extent equals a prior
value, because availability changes from absent to present. Later identical
observations do not schedule redundant layout.

When native creation establishes a queryable client extent, the backend publishes
that first actual observation without requiring a later resize, mapping, or Window
manager action. It must not substitute the requested creation size for native
evidence. XCB retains creation completion and the observation in the Window's
existing Display resource until Session admission succeeds; they do not occupy
the native-input staging slot. Recovery creation follows the same rule.

On XCB, a checked equal-size request need not produce ConfigureNotify. An
ordered server geometry query may acknowledge that exact pending request only
when its actual physical extent matches the requested extent. The observation
uses the returned native dimensions, the pending scales and the current
size-control snapshot revision, not requested dimensions presented as observed
state or the preceding resource revision. A differing window-manager-controlled
extent leaves the existing pending ConfigureNotify path intact. Repeating an
equal request still creates a new revision; this is not an equality shortcut
around native acknowledgement.

A private per-surface query sequence floor rejects older queued ConfigureNotify
events before native-size or pending-epoch mutation. Equal or newer events remain
authoritative. The floor expires at a proved native queue read-through boundary
with no retained raw event, not at a fairness or backpressure exit, and resets
with the generated surface's retirement/reuse. This is bounded native ordering
state, not a new observation queue or public authority.

Query observations retain the existing per-Window pending resize obligation;
queue pressure does not discard them or borrow another Window's staging slot.
Existing command/native boundaries transfer that obligation when capacity
permits. Query, conversion, sequence-exhaustion and delivery failures propagate
rather than becoming successful observations. A retired or recycled generated
handle cancels publication through the existing lifecycle path; a still-live
handle with a mismatched pending request or scale epoch fails closed.

Native client width and height are strictly positive. Client-limit minima may
be zero, but finite maximum zero is invalid because no positive client extent
can satisfy it.

Window creation uses one typed `initial_client_size : Guiyom.Size`; it is an
initial logical client extent only, not a top-level placement request. Creation
contains no portable absolute `x/y`. Invalid zero extents and values outside the
maintained native creation range are rejected before Window registration or DCTR
publication. Recovery may reuse the initial client size when no authoritative
observed client size is available, but it carries no root Widget position.

## Popup interaction policies

The ordinary-menu and input-context policies share existing Window lifecycle,
presentation revisions and semantic controls; they do not introduce another
Window or menu framework. `Ordinary_Menu_Window` now names the ordinary role,
with a Reference-qualified logical owner. XCB advertises
`ordinary_menu_creation = True` through that same owner after native
admission/input/retirement qualification. Other production backends retain
`False`; unsupported creation rejects rather than substituting another role.

An ordinary menu may acquire native pointer/keyboard ownership. A normal single
outside click cancels the exact observed presentation without selecting an
Action and consumes both its press and matching release. Hiding or destroying
the menu must not release native ownership early enough to leak that matching
release. Escape, explicit dismissal and selection compete for the same logical
terminal outcome. Exactly-once selection, no selection on cancellation and
rejection of stale presentation/context observations are not relaxed.

The selected retirement policy uses ordinary asynchronous native ownership,
without synchronous device freezing. During terminal retirement, already
observed held-button obligations remain bounded and are not erased by logical
Hide, queue pressure or a newer Show. However, complete input-pair preservation
is **not guaranteed for overlapping/multiple-button interactions or a new press
already processed by the server but not observed when ownership is released**.
That normal-connection concurrency limitation is distinct from native connection
loss, which remains an explicit failure outcome rather than successful
retirement. It does not permit leaking the release of the normal single
outside click. The maintainer may revisit this tradeoff; adding a general
nonblocking native control plane is not a prerequisite chosen by this policy.

Input-context UI instead preserves the input application's keyboard focus and
supports selection, explicit cancellation and authoritative context/request
invalidation. Automatic outside cancellation is only advertised for a verified
supported path. Ordinary-menu grabs must not be silently applied to this policy.
Neither policy invents placement authority, fitting geometry or backend support.
Existing native and logical owners retain their separate responsibilities under
DCTR, LCBS and EBRA; failure and support boundaries must be reported explicitly.

### Exact ordinary presentation ownership

`Menu_View.create_window` and `create_measured_window` accept the existing
`Window_Creation_Policy` as an optional trailing argument. Their default remains
`Non_Activating_Auxiliary_Window`; ordinary menus opt into `Ordinary_Menu_Window`.
`Ordinary_Window` is not a menu policy. A qualified input-context target accepts
only the non-activating role. Unsupported native roles fail existing creation
admission without fallback or taking the caller's model/Action ownership.

One Session admits at most **one ordinary root presentation**; hierarchy remains
inside its existing Window. This is not an application modal stack. A new Show
reserves an immutable attempt keyed by Display source, Registry identity,
generated Window handle and initial control revision. A second or repeated
explicit Show raises `Window.Presentation_Unavailable` before visibility commit
while that slot remains occupied. Internal same-attempt content-ready refresh
is distinct; its native stamp cannot overwrite an already observed cancellation.
Failed untouched reservation rolls back; committed publication failure retains
an exact cancellation obligation instead of silently freeing the attempt.

Native ordinary-menu input requires a nonzero presentation revision matching
the current visible Window control revision, together with the exact live
handoff. Logical-position ordinary menus do not use the legacy zero-revision
compatibility path. Explicit semantic navigation remains an existing Window/Menu
operation, not fabricated native input.

A fixed scalar handoff in existing `Display_Channels` is Session-owned and
borrowed by Display. It is not FIFO event payload, a callback container or a
second event loop. Native observation and logical terminal claim are serialized
by that protected owner. The Window transaction uses recovery → Registry Z →
LCBS ordering and validates the expected attempt inside the transaction.
Selection claims terminality only after fallible preparation; cancellation
observed between Menu's early precheck and this claim suppresses Action.
Selection committed first rejects a later cancellation. Any later exceptional
cleanup suppresses Action while retaining the committed terminal/native debt;
it does not authorize repeating the selection.

Logical terminality and native retirement are independent. Hide or Destroy
cannot discard matching-release debt, and native retirement cannot discard an
unsettled cancellation. The slot becomes reusable only after both settle.
Session consumes mandatory cancellation before ordinary input and full-reconnect
restoration, using an exact live Registry lease that allows terminal settlement
while native input admission is stopped, but never bypasses logical retirement
or quarantine. No vetoable `Window_Close` event substitutes for this obligation.

A failure before logical terminal commit is retained as `Failed_Unsettled` and
propagated once; semantic selection/navigation and full-reconnect restoration
remain closed. It is not retried by exception type or a fresh dispatch-time Hide.
An explicit current-attempt `Window.set_visible(False)` or Destroy can attempt
settlement. Menu Dismiss additionally requires its existing current strict scope;
a partial compact failure can invalidate that scope, so Dismiss is not a universal
recovery operation. Stale context and Window identity checks remain mandatory. Healthy snapshot-only
transport pressure does not cancel a live presentation or enter the full-reconnect
gate. Classified actual source loss closes the attempt even if acquiring a
recovery task fails; failed recovery admission on a healthy source does not.

Protected handoff storage normally follows the Session component lifetime after
native borrowers quiesce. Irreversible Session quarantine conservatively retains
at most one passive allocation, detaching its owner exactly once under the
existing finalization mutex while keeping the closed borrowed address valid.
Repeated quarantine/finalize/reinitialize refusal does not replace that address.
This is explicit failure retention, not successful cleanup or a new global
quarantine service. XCB integration exercises native grab admission, keyboard
routing, normal outside press/release consumption, actual source loss/recovery,
exact-client legacy repeat and foreign-grab modifier reseeding through this owner.
Installed public-only static/shared consumers additionally exercise selection,
outside cancellation, actual native destruction and grab retirement. The private
test flag controls diagnostics/fault hooks, not production role admission.
The supported profiles and their exclusions are defined below; installed SDK
qualification supplements, rather than replaces, native ownership validation.

### Supported popup profiles

| Backend / role | Current support and boundary |
| --- | --- |
| XCB ordinary menu | Qualified on FreeBSD and Linux, Debug/Release, bare Xvfb and owned xfwm4; public installed static/shared consumers select and cancel. The asynchronous concurrent-button retirement limitation above remains. |
| XCB non-activating auxiliary | Supported explicit selection/cancellation and qualified placement; does not acquire ordinary-menu outside-click ownership. |
| Wayland qualified input-context target | Public Ada host facade on Linux/FreeBSD, same borrowed connection and exact live host target. Actual IME mapping, pointer selection, focus preservation, deactivation and connection-loss acceptance use isolated Sway 1.12/wlroots 0.20.2. Fixed positive extent, unit scale and one-shot target; not arbitrary-edge fitting. |
| Inactive or unrelated input context / general invocation | No eligible IME target is inferred from a menu request; explicit unsupported admission, not an arbitrary parent or fallback. |
| General Wayland auxiliary / ordinary menu | Creation capability remains False. A future ordinary popup requires valid parent/input authority; no fabricated foreign parent, XWayland or role fallback. |
| Cocoa / Windows auxiliary and ordinary menu | Creation capabilities remain False; implementation/validation gaps, not a claim of operating-system impossibility. |
| Other compositors, physical displays, input_panel_v1 | Not qualified by the current evidence; no input_panel_v1 adapter or advertised support in the tested registry. |

Real-compositor evidence is Linux isolated headless Sway with pixman: the
legacy scene uses a 1280×720 output; the constrained scene uses a 320×240 output
and 240×192 unit-scale popup at application caret (20,20). These are explicit
fitting scenes, not physical-display or arbitrary-edge placement acceptance.

Input-context automatic outside dismissal is not advertised: the current
protocol/host path lacks a qualified outside-action observation. Generic explicit
Dismiss and authoritative context/request revocation remain available. Missing
configure/fitting information is separate from this input limitation; the
[host authority contract](runtime-model.md#host-target-authority-and-fitting)
defines what an integration must prove. Capability support does not authorize
unsupported sizing, scale adaptation or arbitrary input-context association.
No GTK-specific/layer-shell protocol or custom compositor extension is used.
Nimf consumer porting is outside this toolkit support statement.

## Creation role and decoration

`Window.create` accepts one immutable backend-neutral `Window_Creation_Policy`.
The default policy is `Ordinary_Window` with `Decorated` native presentation.
`Ordinary_Window` carries the existing `Window_Decoration_Mode`; `Undecorated`
still means an ordinary window-manager-managed top-level without native decorations
from the first native publication. It does not mean override-redirect, unmanaged
placement, popup semantics, or post-creation style mutation.

`Non_Activating_Auxiliary_Window` is a strong creation role rather than a collection
of caller-selectable native hints. A backend that advertises
`non_activating_auxiliary_creation` must implement the complete role:

- Show does not request ordinary application activation or native keyboard focus;
- the native focus contract rejects ordinary keyboard-focus assignment where the
  platform provides such a contract;
- the Window is excluded from ordinary taskbar, pager, and application-switcher/window
  list presentation where those concepts exist;
- ordinary native title-bar/window-frame decoration is absent;
- pointer interaction remains available; non-activating does not mean
  pointer-transparent; and
- the same role is preserved across Display recovery/recreation.

An auxiliary role does not imply modal state, a transient/parent relationship, an input
context, or ownership of another subsystem's lifetime. In particular,
`WM_TRANSIENT_FOR` is not part of the XCB auxiliary-role contract. The independent creation-only `transient_for` argument now expresses that
relationship without changing the role contract. It defaults to no target, accepts
only an already-live same-Session Window, and cannot be changed after creation.
A retired exact target resolves to no native relationship; slot reuse cannot
substitute a different generation.

The creation policy is immutable for the Window lifetime. LCBS validates it against the
current Display capability before Window identity allocation/registration or DCTR
publication. Unsupported application requests raise `Unsupported_Creation_Policy`
without mutating admitted Window state. A logically Running Session that
has no Display instance after failed reconnection instead raises
`Guiyom.Session.Display_Unavailable` before Window identity allocation or
DCTR publication. This external failure does not claim a policy is unsupported
or fabricate backend native capabilities. `set_activation_mode (Activate)` and
`request_active_focus` are contract violations for an admitted auxiliary Window and
raise `Program_Error` before publishing DCTR work.

Display generation is protected at both construction admission points.
Initial creation-policy validation and Registry reservation hold the Session
recovery mutex outside the slower Widget construction interval. Once the Widget
is prepared, one recovery-mutex transaction revalidates the selected Display
and its role/relationship capabilities, allocates its generated native handle,
submits the immutable create command and commits the Window Registry identity.
If the command channel is full, the transaction commits the complete logical
Window before constructing the replacement snapshot. A lost or newly
incompatible Display between admission and publication raises
`Guiyom.Session.Display_Unavailable` and rolls back the Constructing identity;
it neither borrows retired Display storage nor reports a newly unsupported
application request. Internal failure after the Registry reaches Live retires
that exact identity. Slow Widget preparation and Widget LCBS mutation stay
outside the recovery mutex.

DCTR carries the fixed-size policy only in `Create_Window` and the bounded recovery
snapshot; there is no role setter, role revision, role queue, or role manager. EBRA
revalidates the admission invariant and applies the complete policy before native
resource attachment and `Window_Realized` publication. An unsupported policy reaching
DCTR execution, recovery, or a concrete backend after successful LCBS admission is an
internal contract violation and raises `Program_Error`. A native operation failure
after valid admission remains an external EBRA failure and follows ordinary construction
rollback without publishing a usable realization.

`Native_Window_Capabilities.undecorated_creation` admits only ordinary undecorated
creation. `non_activating_auxiliary_creation` independently admits the complete
auxiliary role. XCB currently provides both. For the auxiliary role it installs checked
ICCCM/EWMH/Motif properties before native publication: `WM_HINTS` with InputHint false,
`_NET_WM_WINDOW_TYPE_UTILITY`,
`_NET_WM_STATE_SKIP_TASKBAR`, `_NET_WM_STATE_SKIP_PAGER`, and the existing
`_MOTIF_WM_HINTS` no-decoration request. It does not use `override_redirect`.
Missing required role atoms or a failed property request aborts creation rather than
degrading to an ordinary Window.

Wayland and the other backends remain auxiliary-capability false until they can satisfy
the complete role truthfully. In particular, the current Wayland `xdg_toplevel` path
does not approximate this contract with a generic popup or an input-method-specific
surface protocol.

## Usable desktop area observation

`Session.query_usable_area (x, y)` returns one bounded current observation for a point in
logical desktop coordinates. It does not create a monitor abstraction or durable
placement state. LCBS owns no mutable query result and DCTR carries no query command; Session
pins the current Display generation for the synchronous call and EBRA owns the native
observation.

The result distinguishes four states:

- `Usable_Area_Available`: `area` is a finite positive logical `Rect`;
- `Usable_Area_Unavailable`: the backend implements the query but current native state
  cannot resolve a finite area for that point;
- `Usable_Area_Unsupported`: the selected backend does not implement the contract; and
- `Usable_Area_Failed`: a native/environment query failed.

Only `Available` gives meaning to `area`. The other states carry the zero rectangle.
Calling through a non-running Session is a lifecycle contract error and raises
`Program_Error`.

The XCB implementation performs a bounded one-shot RandR/EWMH observation. It selects
the RandR monitor containing the physical projection of the requested point, reads only
the current desktop's `_NET_WORKAREA`, intersects those rectangles, and converts the
physical edges inward to logical coordinates exactly once. At most 256 reported monitors
are admitted. Replies are released before return and no monitor registry or cache is
retained. Missing/old RandR capability reports `Unsupported`; missing usable evidence
reports `Unavailable`; protocol failure reports `Failed`. Guiyom does not scan struts,
invent work areas, or return the whole X screen as a successful fallback. The logical
conversion snapshots one complete current display scale under the existing Display
`pool_mutex`; live XSETTINGS scale publication uses the same mutex. The mutex is
released before the native RandR/EWMH request/reply, so the query cannot observe a torn
scale and does not serialize unrelated native progress.

## Limits and resizability

`Guiyom.Client_Size_Limits` owns the application-facing explicit minimum and
maximum values for each axis. `Guiyom.Widget.Window` accepts and returns these
root value types directly; applications do not depend on the internal
`Guiyom.Protocol.Window_Control` package. Maximum is either finite or explicitly
unbounded. Finite maximum must be at least minimum. Invalid limits are rejected
before Window state changes.

Limits are persistent relationship-independent Window control state. Setting an
identical value and clearing an already-default value are no-ops. A pending
request outside proposed limits causes transactional rejection; an already
observed size outside new limits does not.

When resizability is disabled, the effective native minimum and maximum are a
single fixed anchor. The anchor is selected atomically in this order:

1. pending requested size;
2. observed client size;
3. initial client size.

Explicit limits are preserved while fixed and are restored when resizability is
re-enabled. A request while fixed is allowed and becomes the new anchor.

Native Window capabilities are independent. A backend may support size limits
and fixed/resizable policy without supporting an ordinary exact client-size
request. `request_client_size`, `set_size_limits`, `clear_size_limits`, and
`set_resizable` return `False` only when the active Display does not support the
requested native capability. Unsupported admission does not change LCBS state,
consume a size-control revision, or publish DCTR work. Invalid input, stale/dead
Window identity, lifecycle violations, and revision exhaustion remain contract
errors rather than being converted to `False`.

The native protocol may still treat limits as policy hints: capability means
Guiyom can issue the corresponding native constraint faithfully, not that an
external compositor/window manager is forced to obey it. Once a supported
request has been admitted, a reported native failure remains an external EBRA
failure and cannot commit the resource's applied size-control revision.

## Live absolute position

`request_position (x, y)` submits one application-selected absolute placement
intent. The coordinates are backend-neutral `Guiyom.Coord` values and may be
negative. The request does not change root Widget geometry and does not create an
observed native-position value or getter. An external window manager may move a
Window independently; Guiyom does not mirror that external state into the
application target.

The operation returns `False` only when the active Display does not advertise
`absolute_position_request`. Unsupported admission does not change the durable
position target, consume a position revision, or publish DCTR work. Lifecycle,
identity, ownership, and revision-exhaustion violations remain contract errors.
Repeating an equal target creates a new revision because an earlier incremental
command may have been lost before native application.

The Window owns exactly one latest target and one independent
`Position_Control_Revision`. One immutable `Apply_Window_Position` command crosses
DCTR. The native resource stores the applied position revision, target kind, and
placement readiness. Native move failure leaves that resource revision unchanged,
so the same logical revision remains recoverable/retryable.

For ordinary logical targets, incremental commands apply only when strictly newer
than the resource revision. Recovery of an existing native resource also applies
only a strictly newer logical position revision: an equal snapshot is intentionally not reissued, because doing
so could fight a user/window-manager move after Guiyom already applied that target.
A recreated resource starts with the initial applied revision and therefore
replays the latest durable target once before restored visibility.

DCTR saturation adds no position-specific queue or retry owner. When an incremental
command cannot be retained, existing bounded snapshot replacement reconstructs
the Window from its current LCBS state, so stale position commands collapse to the
single latest target/revision together with the other recovery state.

## Qualified native desktop anchors

`Guiyom.Session.X11_Anchors.capture` is an explicit interoperability boundary:
the caller supplies an X11 root identifier and a rectangle already expressed in
that root's physical pixel coordinates. The caller guarantees that the producer
used the same X server and root as the receiving Session. Numeric root equality
does not prove server identity, authenticate a producer, or establish that an
external observation is still current. The result distinguishes Available,
Unavailable, Unsupported, and Failed. Only Available carries an anchor.

The copied, fixed-size `Guiyom.Desktop_Anchor` owns no native resource. It is
qualified by the source Session storage identity and existing Display lifetime
generation; it must not outlive that Session's storage. A Display replacement
invalidates it even when a later server reuses the same root identifier.
Capture pins the current Display through the existing recovery mutex; native
observation stays in EBRA. No output registry, monitor cache, or second Session
owner is introduced.

The supported consumer is a non-activating auxiliary Window.
`request_anchor` commits the qualified position target and its visibility
dependency under the existing Window LCBS and Session visibility owner. A
visible update preserves desired visibility; a hidden update remains hidden.
`invalidate_anchor` atomically tombstones the target and requests Hide.
Neither operation creates a keyboard/pointer grab or changes activation policy.
An ordinary logical `request_position` can leave anchored mode only while
hidden. A tombstoned Window rejects public Show until a fresh target replaces
it; replacing a tombstone does not itself show the Window.

Anchor updates, invalidation, and repeated anchored Show retire held Window
input before publishing the new visibility revision. Native user-input events
carry the admitted existing control revision as an immutable observation.
Window dispatch rejects old or unqualified input while anchored, including
events already queued in Session. The independent 64-bit presentation revision
and the qualified content observation make the fixed Event value 152 bytes
(Key_Event remains 88 bytes). The content-ready addition increases the former
136-byte Event by 16 bytes, or 4 KiB for the default 256-entry FIFO, with no new
allocation per event. After return to logical placement it rejects
old tagged anchored input. Already-admitted observer callbacks may finish;
this is not retroactive callback rollback.

XCB closes input admission before anchored native Show and reopens it only
after draining events already read through the checked native request boundary.
It uses XCB's queued-only event polling, not a wrapping request-sequence
comparison or a client-message marker. Each pass drains at most 64 queued barrier
events, plus at most one previously retained raw event, then requests
continuation through the existing command wake-up path.
Staged backpressure and delayed key-release handling retain closed admission
until their preceding observations are settled. No new queue, allocation,
timer or global owner is added. Connection/terminal failure does not reopen
admission. Returning a previously anchored resource to logical mode uses the
same barrier before accepting unqualified input. This is an input admission
boundary, not native focus ownership or authentication of other X clients.

Show carries the complete position snapshot captured with its visibility
admission. EBRA applies that dependency before mapping even if concurrent
command publication delivered Show before its position command. Anchored Show
requires the exact current anchored revision and successful placement; a
newer invalidation or another target cannot authorize an old Show. Ordinary
logical Show may use a newer successfully applied logical target. An unavailable
or stale anchored target hides the native Window and records non-ready state;
it never falls back to a previous rectangle or a magic zero position.

XCB observes the current native client extent and border with a checked geometry
reply, then fits the anchor against the physical monitor/work-area intersection.
It prefers below the anchor, then above, then bounded clamping. Oversized windows
or unavailable area/identity evidence remain hidden. Checked integer arithmetic
precedes native submission. Physical root coordinates are sent directly to the
native configure request, without conversion through Display or Surface logical
scale. The observation covers native requests already issued, not an atomic
transaction with concurrently queued size requests, and is not a guarantee
against later window-manager or output changes.

An equal anchored revision is revalidated/repositioned before an explicit Show
or recovery, unlike ordinary logical placement. This observes a changed native
extent after hidden resizing. Native resource recreation clears applied
position/readiness metadata; recovery orders size, anchored placement, then
non-activating visibility. Stale Display-qualified anchors remain hidden until
the caller captures and submits a fresh anchor.

Placement and visible updates are explicit one-shot requests, not automatic
external anchor tracking, arbitrary cross-server coordinate conversion, Wayland
input-popup support, or a complete standalone menu API. Producers remain
responsible for invalidation when their external observation becomes stale.
The desired Hide/update is immediate in LCBS; native presentation follows
asynchronously through the existing command/failure/recovery contract.

## Visibility and activation

Incremental Show captures the current activation policy and complete position
snapshot in its immutable control command. `No_Activate` must never request active focus. `Activate` may request
focus only when the active Display advertises the capability, and the common
execution order is Show, restack, then optional focus. The control revision is
committed only after every required native step succeeds.

Recovery deliberately does not synthesize activation. A visible recovered Window
is shown with `No_Activate`, its bounded Session Z-order is restored, and no active
focus request is issued. This keeps recovery from stealing focus while preserving
the application's explicit future-Show policy.

### Strict content-ready presentation

A Window opting into strict pane validation preserves desired visibility while
its native resource is realized hidden. Show and recovery carry a bounded,
immutable content-readiness value: required/ready, Display source generation,
full Window handle incarnation, observation sequence, configuration revision,
and physical extent (the handle is in the surrounding command/snapshot).
The proof is captured only after the current root layout passes strict content
validation under Window LCBS. Generic Windows do not acquire this requirement.
No public budget query or automatic usable-area resizing is implied. Validation
means the selected content policy: complete natural content for Reject, or the
admitted finite viewport and full-row minimum for opt-in flat Scroll menus.

Only that built-in Scroll composition narrows dirty-layout input retirement:
the captured content path and exact focused built-in row are retired without
scanning all menu items. Two fixed Bar witnesses qualify allocation, range,
metrics and scales; offset-only movement preserves Bar capture, while changed
geometry or range retires it. Default strict menus retain whole-root retirement.
A dirty terminal left release cancels owned input without hit-testing stale
geometry or invoking an Action. Existing Hide, native/control invalidation and
teardown still revoke input normally.

An internal post-layout hook retains the exact root and focus observation,
delivers Widget-owned reset obligations outside LCBS, and revalidates
control/layout/focus generation at the existing Scroll pair commit. Reset
listeners may destroy, reparent or reopen the Window; an old observation cannot
reveal a newer request. No borrowed ticket is stored as persistent Menu state;
local exact-owner holds cover off-lock delivery, and superseded tickets reject.

Display EBRA checks the exact live resource and source generation, latest issued
qualified observation, configuration revision, presentation availability, and
physical extent before mapping. XCB additionally checks current native client
geometry; mismatch publishes a fresh qualified observation and keeps the resource
hidden. Native query failure is an external failure, not an unbounded retry.
Creation/recovery still realizes resources for desired-visible Windows, so waiting
for readiness does not prevent the first actual native observation.

Every native observation is qualified by the active Display's bind-once source
generation. Window rejects a foreign/older source before changing its sequence
domain. A new current source can restart at sequence one; a recycled native handle
cannot inherit a cached proof. Native resource clearing invalidates the cached
observation even when the logical Window handle remains live.

A rejected Show retains one scalar rejected control revision in the existing
native resource. The existing bounded deferred Resize slot carries its qualified
negative receipt; queue backpressure preserves its wake obligation. Equal
rejections coalesce, and later native observations carry the sticky receipt until
successful Show or Hide clears it. Window rearms only a matching current rejection
or source transition, performs ordinary layout, and conditionally submits a new
existing control revision. Equal-metrics ordinary observations update provenance
without generating a Show/configure loop. There is no separate queue or polling
worker, and saturation fails rather than wrapping an ordering counter.

This is ordered DCTR admission, not instantaneous revocation across domains. A
valid immutable Show accepted before a later logical Theme/root mutation may map
before that mutation's settlement. Existing strict paint/input guards reject
invalid content, and normal layout failure conditionally hides the Window without
closing a newer presentation. Native mismatch observed before execution prevents
mapping. No claim is made that every possible late race eliminates all transient
native visibility, or that external producer coordinates remain automatically fresh.

## Independent ordering domain

Published visibility and destroy operations use `Control_Revision`. Modal and
activation values are Show policy: changing them alone consumes no control
revision, and a subsequent explicit Show captures the current values in its
immutable command. A changed Session-modal Boolean is admitted only while the
Window is hidden. Hidden configuration does not reserve the active input gate;
visibility admission and dismissal are defined in [runtime-model.md](runtime-model.md).
Native size control uses the independent `Size_Control_Revision`, while live
application placement uses `Position_Control_Revision`. Visibility, size, and
position revisions do not stale commands in another domain. Visibility still
requires its captured position dependency to be ready as specified above; this
is not a shared revision counter.

Every size command owns an immutable full `Size_Control_Snapshot` containing
the handle, full-state revision, pending request and its request revision,
explicit limits, resizable state, and fixed anchor. The snapshot contains no
Window pointer. Revision exhaustion fails before state mutation.

The full snapshot is retained even for a backend with partial capability. Public
operation gating prevents unsupported state from being admitted for that Window,
and command/recovery delivery must not reject a valid supported mutation merely
because another capability bit is false. A snapshot that actually contains a
pending exact-size request still requires `client_size_request` support.

A backend resource validates the handle generation before revision ordering.
Incremental size commands apply only when strictly newer. Recovery may reapply
an equal revision. Native failures do not commit the resource revision, so a
later recovery can reapply the full snapshot.

## Native observation and rendering

The backend updates its resource extent before enqueuing a resize event. The
immutable cross-boundary payload is the backend-neutral
`Guiyom.Window_Surface_Observation` value; `Guiyom.Events.Window_Resize_Event`
embeds that root value directly and therefore does not depend on the internal
`Guiyom.Protocol.Window_Control` package. Window-Control retains validation,
ordering, and commit authority through subtype views of the same value and
revision types. One event contains the logical observed client extent, the exact
backend render target extent, and the last successfully applied size-control
revision. Window event handling commits both extents under the Window boundary
and never reads Display resource size. An old event may update the observed
authority but cannot clear a newer pending request.

Window layout and arrangement use the captured logical client extent. The
render job uses the exact captured backend render target extent. These values
may differ under display scaling and must not be reconstructed from each other.
Renderer creation or resize follows the render target; submitting a native size
request does not resize the renderer speculatively.

Layout and paint are deferred until both extents are available. A changed
logical extent invalidates layout. A changed render target with the same
logical extent schedules paint without remeasurement.

The root measurement interval is exact: both minima and finite maxima equal the
captured observed size. `Window.on_measure` loosens that interval only for child
measurement and never derives measurement input from committed root geometry.

## Recovery

Window recovery snapshots capture initial size, optional observed size, the full
size-control snapshot, the latest optional application position target/revision,
the immutable creation policy, and visibility control state under the same
Window boundary. They do not derive
native size or native placement from root Widget geometry.

A missing native resource selects its creation size in this order:

1. pending requested size;
2. observed client size;
3. initial client size.

Visibility, size-control, and position revisions are reconciled independently. A
lost pending size request is retransmitted by full-state recovery. A latest
logical position target is applied only when newer on an existing resource and
is replayed once on a recreated resource. Anchored targets are revalidated even
at equal revision, and stale or invalidated targets suppress visibility. Recovery commits each revision only after the
corresponding native operations succeed. When recreating a visible resource, the
ordering is create with the durable creation policy, size control, position, then
non-activating visibility restore.

## Backend-specific implementation

Concrete backend capability claims, native protocol mappings, and validation
status belong in the owning backend documentation, source, and tests.  Backend
presence alone does not establish support.  Every implementation shall preserve
the generic ordering, observation, recovery, checked-conversion, and failure
contracts above.


## Transient relationship and native lifetime

The immutable transient target is independent of visibility, role, decoration and
the mutable hidden-only modal Boolean. About defaults to Session modality even
without a target; a target can also be supplied with `modal=False`. The existing
wire/snapshot `parent_handle` field carries this generated transient target.
It does not transfer Guiyom Window ownership. No public post-creation target setter
or process-wide modal scope is provided.

EBRA applies the native relation using retained resource leases outside the pool
mutex: XCB `WM_TRANSIENT_FOR`, Wayland xdg toplevel parent, Windows owner HWND,
and Cocoa child-window relationship. A resource-local possible-native-parent
scalar is a conservative teardown barrier installed before the native attempt,
not a success receipt. Active and deferred dependents are scanned once and
detached before the target native resource is destroyed or reused. Failed detach
prevents that destruction. The scan retains one dependent lease at a time.

XCB keeps modality separate from `WM_TRANSIENT_FOR`. Before native mapping,
a matching modal atom is a no-op; an initial property update preserves unrelated
atoms and uses a bounded 128-atom admission check. Malformed, truncated, or
excessive state fails explicitly before mapping. An already mapped window's
state property remains WM-owned and is not overwritten directly. Each explicit
Show orders its checked MapWindow request before a checked, idempotent EWMH
`_NET_WM_STATE_MODAL` add/remove client message, even if the instantaneous
property matches the requested value. This preserves the latest Show intent
across a preceding asynchronous map/unmap or WM request without treating an
XCB request check or property read as a WM acknowledgement. Native WM acceptance
may be asynchronous; ordinary Show is a native-request boundary, not a
guarantee of immediate WM property convergence.

Wayland may ignore a parent while that target is unmapped. Required hidden
targets are realized without being made visible. The first successful content
commit after map/remap reapplies retained dependent relationships; ordinary
frames do not scan. Failed restoration does not publish the mapped-transition
receipt. Cocoa order-out removes a native child relationship, so every Show
reestablishes current intent. Neither backend forces a hidden target visible.

Recovery uses fixed caller-local required/created/missing arrays and a parent-index
array. It attempts native construction for visible Windows and required hidden
target ancestors before any Show, retaining explicit Pending/final-refusal
outcomes rather than fabricating realization. Unrelated hidden Windows remain lazy.
Required-ancestor traversal and cycle rejection are structural validation, not a
requirement that all ancestors be mapped or complete.

Both incremental commands and recovery require their own completed Resource and
the exact immediate current native parent before relationship-dependent effects.
A Completed hidden B may serve C while B's relation to Pending A remains unapplied:
C still names B, never A, a root or an arbitrary fallback. An exact terminal parent
detaches the relationship even if an older snapshot still contains it; a current
parent's physical gap, Pending or final refusal blocks instead. Own-target Hide
remains independent of parent availability. Protocol-specific stricter role
qualification is a backend obligation, not an inferred generic ancestry rule.

Control/size/position revisions advance only after admitted native effects; Pending
or refused work cannot acknowledge them. The latest snapshot intent is applied
after exact completion through the existing Session recovery owner. Exact lookup,
parent-index construction and the existing restack pass are cold, bounded O(N²);
no persistent graph, per-frame scan, queue or scheduler is introduced. See the
[exact creation contract](runtime-model.md#exact-native-creation-disposition-and-reconciliation).
