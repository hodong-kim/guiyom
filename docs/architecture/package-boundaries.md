# Package Boundaries

Status: normative architecture contract for package roles and dependency
direction.

This document applies `architecture-principles.md` to the Ada package hierarchy.
Current static linkage does not authorize a concrete implementation dependency
that would prevent alternate backend composition or future backend packaging.

Ada package names define the logical architecture of Guiyom.  Shared source
specifications and ordinary child units mirror the Ada package hierarchy.
A backend-neutral facade may have one target-selected package body in a platform
source directory. That body may choose among concrete backends valid for the
same target when the choice is explicit owner state derived at initialization,
such as native Wayland versus XCB on Unix desktops. Such a body is an
implementation/composition seam; the shared specification and its core clients
shall remain free of concrete backend dependencies.

## Role-Based Package Names

Guiyom package names are based on architectural roles.

Examples:

- `Guiyom.Display`
- `Guiyom.Graphics`
- `Guiyom.Fonts`
- `Guiyom.Text_Layout`
- `Guiyom.Theme`
- `Guiyom.Rendering_Profile`
- `Guiyom.Runtime`

Concrete implementations extend their role package, for example
`Guiyom.Display.XCB`, `Guiyom.Graphics.Skia`, and
`Guiyom.Rendering_Profile.Skia`.

One implementation library may implement multiple roles, but the role packages
remain separate.  A concrete Rendering Profile coordinates compatible role
implementations without creating a second backend architecture root.

## Ada SDK Package Boundary

The effective SDK and SAL sets are target-selected from exact common/native lists
in guiyom.gpr. Only Linux/FreeBSD SDKs add Wayland_Host and Wayland_Host_Contracts;
Wayland_Host_Storage stays SAL-only. Other targets neither export the facade nor
compile its backend-dependent body: spec/body live in the selected Wayland directory.
Rake reads this same rule and rejects duplicate/override/overlap/target drift.

Generic embedding reuses Session.register_event_sources with an explicit synchronous
caller registration_context, separate from the opaque dispatcher cookie.
Session.Event_Source remains internal; no Clair loop identity is exported.
Session.Descriptor/INVALID_DESCRIPTOR and Runtime.Status_Code/OK are supported
spellings of the exact existing provider types/constants, not new domains,
conversions or flattened failures. Provider specs needed for representation closure
are not callable SDK; direct Clair.IO/Status imports remain rejected. The low-level
Contracts spec keeps its existing descriptor spelling without a new Session
dependency; the public descriptor alias conforms to that same exact type.


The first-release Ada source SDK is the exact `SDK_Interface_Sources` allowlist in
`guiyom.gpr`. `rake verify-ada-sdk-interface` is the mechanical boundary check:
every listed source must resolve to one non-private production package, no listed
package may belong to an implementation-only namespace, and every normal `with
Guiyom...` dependency of a listed public spec must itself be listed. A `private
with` dependency may remain implementation-only because it is not part of the
visible source contract.

The allowlist defines source compatibility; it does not make every compiled unit
public. GPRbuild's stand-alone-library `Interfaces` set is build-visible and must also satisfy
the binder/ALI closure, so `guiyom.gpr` declares a separate
`SAL_Interface_Closure_Sources` implementation-support set. Those entries exist only to
make the canonical SAL build closure complete;
`rake verify-ada-sdk-interface` requires them to be disjoint from the SDK allowlist and
to belong to implementation-only namespaces. Shared Ada export generation and
the external Ada SDK smoke view's `Interfaces` consume only
`SDK_Interface_Sources`. Compiler source visibility also includes the private
representation and provider support described in [Build System](../build-system.md);
it does not add supported API or another library/elaboration owner.

Concrete backend packages, vendor bindings, `Guiyom.Protocol` transition packages,
Session/Widget implementation children, and analogous helpers therefore remain outside
the supported SDK even when a subset is build-visible through the canonical SAL support
closure. PPCA-B10's eventual public project/source installation must derive from the SDK
allowlist rather than from the full canonical `Interfaces` set. The optional
`Guiyom.Systray` library is a separate SDK component whose source directory exposes only
its single public spec.

Repository-private Window.Construction, Window_Impl and Session.Widget_Bridge
may forward the neutral Resource_Pool.Window_Preparation through their existing
construction path. Public Window/Session specs name it only through private
context dependencies. Backend owners stay private; only reviewed callback receipts
are exposed through native Wayland_Host_Contracts. These resource/constructor
internals are not SDK or consumer-specific API. The [prepared-target contract](runtime-model.md#private-prepared-target-adoption-and-cancellation)
owns adoption, cancellation and physical lifetime. Its private fixed-content
extension carries an immutable generic auxiliary-policy/fixed-configuration
witness through the existing Resource, Window and Renderer paths. It is not a
Provider-wide capability, consumer-specific API or another Window/menu framework.
Ada owns exact admission, one-shot input revision and failure/retirement state;
C supplies only libwayland child acquisition, queue selection, listener plumbing
and native disposal. DCTR, LCBS and EBRA owners remain unchanged. The supported
public facade reuses these internals; native acceptance is limited to the
[qualified popup profiles](window-size-control.md#supported-popup-profiles).

The existing Window SDK spec now provides the generic tagged limited opaque
`Creation_Qualification`; its private Wayland extension borrows exact native
owner storage and an immutable Turn witness. `Guiyom.Window_Construction_Support`
is a normal sibling in private SAL closure only, explicitly excluded from the
SDK allowlist. A limited Window dependency plus Window's private-with avoids a
full-spec cycle. This fixed whole-constructor bridge does not expose a backend
registration facility or the native initializer. The [generic qualification
contract](runtime-model.md#generic-creation-qualification-and-exact-flat-factory)
owns admission, synchronous borrow lifetime and failure classification. The
native source/export acceptance remains separate from compositor/role mapping,
application focus and outside-dismissal support qualification.

Native Wayland_Host_Contracts is a Linux/FreeBSD SDK entry;
Wayland_Host_Storage remains implementation-only SAL support. The former owns the
single existing callback/limited-receipt declarations; the latter owns exact
existing limited representation without depending on the concrete backend spec. Wayland
and its private Host_Binding use those same types. Typed neutral Context/Provider
references and an abstract limited surface representation permit checked backend
narrowing without exporting Context, Surface fields or an Address-handle registry.
The [native representation contract](runtime-model.md#existing-typed-native-owner-representation)
owns admission-before-tag access and exact existing deallocation semantics.
The narrow Guiyom.Wayland_Host facade wraps those exact inline
owners. Its normal backend Host_Adapter body may call private Host_Binding;
the facade spec does not depend on the backend. Both paths initialize the same
typed creation view and fixed constructor invoker. The facade and native Contracts
are target-qualified SDK entries; adapter/Storage/backend/fault hooks remain
private. Installed canonical consumption is bounded acceptance, not compositor
or universal desktop support.

Executable entry support under `tools/standalone` belongs to the demo/test
builds, outside the Guiyom library and SDK. Runtime/Session do not own the
application main loop; their internally managed execution paths do not imply
such ownership. The distinction between application/host Session dispatch,
Guiyom-managed execution, and EBRA authority is defined in
[Runtime processing opportunities](runtime-model.md#7-processing-opportunities-and-execution-boundaries);
Cocoa's native main-executor requirements are defined in
[Cocoa host execution](runtime-model.md#cocoa-host-execution).

`Guiyom.Window_Control` is the backend-neutral immutable value boundary shared by
public Events, Display/Renderer contracts, Commands/Snapshot values, and backend
author extensions. `Guiyom.Protocol.Window_Control` remains implementation-only and
owns validation and LCBS transition/commit authority; it may reuse the neutral value
types but shall not be required by an application or supported backend-author spec.

Live Window client sizing and absolute placement follow the same boundary. The public
Ada Window handle admits generic capability-gated `request_client_size` and
`request_position` operations; the C facade exposes the same request semantics without
owning another control state. LCBS owns each logical target/revision, DCTR carries only
immutable bounded incremental/snapshot values, and EBRA/Display alone performs native
application and commits the resource revision after success. Unsupported backends report
the capability as false rather than implementing a silent path. No public
backend-specific Window control API, live native-position mirror, or parallel
position/size manager is part of the package contract. The explicitly named
`Guiyom.Session.X11_Anchors` interoperability importer accepts a caller-qualified
physical X11 root rectangle and returns a copied opaque `Desktop_Anchor`; it does
not expose Display resources or native ownership. The generic Window
`request_anchor` / `invalidate_anchor` operations reuse the existing position
state, DCTR snapshot and EBRA application owner. Session/display lifetime and
producer-origin preconditions are defined in `window-size-control.md`.

Creation-time native role/decoration and desktop usable-area observation remain generic
Window/Display contracts rather than consumer-specific presentation APIs. A Window owns
one immutable `Window_Creation_Policy`: `Ordinary_Window` carries the existing
decoration mode, while `Non_Activating_Auxiliary_Window` is the strong role defined by
`window-size-control.md`. Unsupported creation policy is rejected before Window
identity/LCBS registration or DCTR publication; DCTR carries the fixed value in
`Create_Window` and recovery snapshots, and EBRA applies it before native realization can
be published. There is no post-creation role/decoration mutation manager, role revision
domain, auxiliary registry, or input-context owner in Guiyom core. The creation-only `Window.create(transient_for => ...)` relationship is
independent of role, decoration and Session modality. Its exact target must already
be live in the same Session; the Window facade holds the existing Registry call
lease through admission. The scalar generated target is captured by Show and
recovery; it is not Widget ownership or a retained caller Handle. Backend native
relationship support is admitted through the existing default-false capability
record. XCB, Wayland, Windows and Cocoa implement it; DRM rejects a nonnull request
before construction instead of silently discarding it. A maintained C consumer now requires the
ordinary and non-activating auxiliary roles, so the C facade exposes exactly those two
fixed role values and maps them to the same immutable Ada creation policy. It does not
expose independent native hints or a second role owner. Unsupported creation remains a
pre-admission outcome: the C call returns its ordinary call status separately from a
required `accepted_out`, and false publishes no Window identity or DCTR work.

`Guiyom.Session.query_usable_area` is a one-shot observation of the finite logical
desktop area usable at one logical desktop point. Session pins the current Display
instance for the call, while EBRA alone observes native output/window-manager state. The
result is a fixed-size value and no monitor/output object, native handle, cache, registry,
or DCTR command crosses the boundary. `Unavailable`, `Unsupported`, and `Failed` remain
distinct outcomes; lifecycle/ownership violations remain contract errors. XCB derives
the observation conservatively from the point-containing RandR monitor intersected with
the current EWMH work area and never fabricates an infinite or screen-wide success when
that evidence is absent. XCB snapshots the conversion scale under the existing Display
`pool_mutex`, with live scale publication using the same lock; native query work occurs
after the lock is released.

`Guiyom.Clipboard` is the application-facing ordinary-text Clipboard surface. It
borrows an explicit `Guiyom.Session.Context` for every operation rather than creating a
second Clipboard owner, handle registry, or hidden current Session. Clipboard `String`
payloads are well-formed UTF-8; malformed application input is rejected before admission
and malformed advertised native text is not published as application text. Public
`Request_Id` is an opaque Session-bound cancellation token, while the implementation-only
protocol retains its own numeric request sequence. Public result/callback values remain
backend-neutral; `Guiyom.Protocol.Clipboard`, `Guiyom.Session.Clipboard_Bridge`, and
concrete native Clipboard machinery remain implementation-only. Backend capability details
and native text-size limits are reported through operation results rather than exposed as
vendor-shaped public state.

`Guiyom.Widget.File_Dialog` is the application-facing local filesystem selection
surface. Its visible contract exposes only mode/result values, a lossless native path
identity, the existing non-owning Window Handle, and caller-owned completion/user data.
POSIX byte paths and Windows UTF-16 paths remain distinct identity forms; display text is
not an identity source. Directory cursors, bounded listing state, Session blocking-work
handoff, validation revisions, and confirmation state are implementation-only. The
private `Guiyom.File_Dialog_State` spec may appear in the SAL implementation-support
closure without becoming an Ada SDK package. A C File Dialog surface is not reserved or
added without a concrete C consumer.

The canonical Ada/C library identity is `libguiyom`, as defined in
`../build-system.md`. The exact installed Ada artifact and source-install layout
remain a PPCA-B10 packaging concern owned by `../roadmaps/README.md`. The SDK
allowlist shall be the input to that packaging step rather than expanding the
public contract to match the full object-project source closure.

## Theme Package Boundary

`Guiyom.Theme.Guiyom` provides the current backend-neutral Theme definitions.
No other preset package name is reserved by this contract.

Theme packages contain backend-neutral values.  They do not depend on Display,
Renderer, Provider factories, concrete Providers, vendor bindings, native theme
handles, operating-system Widget types, or renderer resources.  Host integration
may observe external appearance settings and publish a valid Theme Definition.

The complete Theme ownership, revision, provider-separation, and publication
contract is defined in `theme-model.md`.

## Widget Presentation Boundary

`Guiyom.Widget.Scroll_Area` is the public high-level ordinary-content
scroll container: it arranges one separately usable `Scroll_Viewport` and
the existing horizontal/vertical `Scroll_Bar` Widgets. The viewport alone
owns the two `Scroll.Context` instances; bars hold borrowed Context leases.
Scroll Area owns only presentation/visibility policy and its fixed-count
Widget composition, not another Scroll state, native backend, task, or
virtualization system. The geometry and failure contract is owned by
[Layout](layout-model.md#scroll_area-composition-current-implementation).

`Guiyom.Widget.Window` is the application-facing generational Window facade.
Popup/overlay publication authority is toolkit-internal: concrete controls that
compose popups use `Guiyom.Widget.Window.Presentation`, which forwards through
the same Window registry lease and Window implementation owner. Popup controls
may also use this child for scoped keyboard-focus movement and bounded
popup-local Tab/focus-return policy needed by their presentation. Those
operations delegate to the existing Window-owned `Guiyom.Widget.Focus.Context`
and Window overlay lifetime owner; the Presentation child owns no focus state,
return-target registry, or parallel focus graph. It owns no parallel Window
state, registry, task, or lifetime manager and is excluded from the supported
Ada SDK surface.

Root popups have separate, default-off internal opt-ins for live anchor-based
layout and an after-layout callback. Live refresh follows ordinary child
arrangement, uses the incoming client extent, and preserves publication and
focus authority. The callback runs at most once per existing Window visual
opportunity, after painting returns successfully, outside LCBS while the Registry
lease remains active. Both paths validate the exact root publication and hosting
boundary. Callback capture independently retains the popup and owner before
releasing that boundary; the callback must revalidate its captured publication
before claiming work. Replacement, closure or movement prevents stale commits.
Failed refresh preserves committed popup placement; layout failure and hold
cleanup follow `layout-model.md` and `failure-model.md`.

For the anchor-based opt-in, Window captures client and anchor geometry under
the same boundary. Horizontal constraints use the anchor width as a floor,
bounded by the client width. Placement prefers below when the desired height
fits, then above when it fits, otherwise the roomier side with below on a tie.
Height is capped to that side; placement does not slide across the anchor.
Current leading alignment is left, clamped within the client. Zero available
area supplies zero allocation. The internal worker observation validates the
exact publication and Window lease before returning committed width constraints;
it never substitutes the popup's resolved width for its original inputs.

Combo content preparation uses the existing Session blocking-work owner with
one active preparation per popup and exact publication/dependency validation.
Preparation first finds the capped natural width, then measures wrapped height
at that fixed width; reaching the client cap may terminate the width pass.
It retains one item buffer and one scratch Layout through the captured provider;
changed demand supersedes stale results without a parallel scheduler or permanent
per-item cache. Item copying is chunked under LCBS; whole-item shaping occurs
outside that boundary and remains a non-preemptible provider call. Admission
failure leaves an explicit dismissible failure shell; close/reopen or a new valid
demand can recover. Destructive cleanup uncertainty retains the exact obligation
under the existing failure/quarantine contract rather than retrying release.

Application Widget packages shall expose semantic control operations rather than
Window overlay identifiers, popup publication revisions, or conditional popup
retirement capabilities. Internal presentation children may depend on those
capabilities when required to preserve ownership and reentrant teardown rules.

### Standalone Menu Window

`Guiyom.Widget.Menu_View.create_window` composes an existing Session-owned
non-activating auxiliary Window with one independently retained immutable Menu
snapshot. The returned Window Handle is nonowning; ordinary Window destruction
and Session teardown remain its lifetime authority. Construction is hidden and
uses Hide_On_Close. The original overload accepts flat Action/Separator models;
Submenu rejects before Window admission. The hierarchical overload additionally
requires a finite positive root pane extent within the supplied client extent.
It opts only that Window into strict nonoverlapping in-client columns; ordinary
Windows and hosted menus retain their existing placement behavior.

The SDK-excluded `Guiyom.Widget.Menu_View.Construction` child shares the fixed
flat factory's detached-root construction; it is not a public popup API.
`create_flat_root` returns a fresh standalone Action/Separator root owning an
independent immutable Snapshot and its retained Actions. The caller may release
the source model immediately, but owns ordinary detached Widget cleanup until
attachment. Submenu rejects before Window admission without changing the model;
failed detached construction uses the existing cleanup path and preserves the
original error. Preserving that primary error does not prove reclamation after
a secondary destruction failure. The helper creates no Window, target, event
loop or capability, and neither measures nor changes the caller's finite client
extent.

`attach_initial` admits only the exact Alive unpublished Window in its active
initial-composition callback on the owning task, and a fresh detached built-in
flat root. It uses the existing initial-child hold and rollback/quarantine owner,
not a runtime attachment service. Its transfer and exceptional-settlement rules
are defined by [Widget lifecycle](../widget-lifecycle.md#51-private-standalone-menu-initial-attachment).
The fixed flat public factory accepts optional `overflow` and class-wide
`qualification`; null qualification with Reject retains its original behavior.
Exact Scroll forwards the same detached root through measured initial attachment,
existing four-candidate viewport solver, complete-row/numeric admission and final
exact extent checking. It does not substitute maximum sizing. Qualified Reject
uses existing live complete-fit admission, not a measured pre-Create fit proof.
The complete prepared constructor remains the sole native operation borrower;
all consuming root forwarders remain aliased in-out. Hierarchical and maximum-
measured factories remain unqualified. This private composition grants no public
Wayland or provider-wide auxiliary capability. Existing conditional Hide and
Action semantics remain unchanged: `Actions.execute` supplies no generic
once-only request or stale-host-token authorization. Such application-effect
admission belongs to the caller's exact request contract, independently of
native presentation retirement.

The `create_measured_window` factory accepts a positive finite logical
client budget and optional `overflow : Overflow_Policy := Reject_Overflow`.
The default still requires the complete natural extent to fit. Opt-in
`Scroll_Overflow` retains Menu_View as the sole Window root and composes its
existing immutable rows inside Scroll_Area; it introduces no second menu or
focus owner. Reject rejects Submenu before native creation. Measured Scroll
with a Submenu uses the existing compact hierarchy described by
[Layout](layout-model.md#compact-hierarchical-scrolling-pane), rather than the
explicit cascade layout. Both policies reject unrepresentable natural extents
before native creation. The caller still owns and may release its model; the
returned ordinary Window Handle remains nonowning.

Measurement uses existing Label preparation and Menu_Item/Column planning, not
a second text-size formula. One bounded scalar heap plan and the existing
Window-owned candidate slots cover at most 4096 direct rows; no automatic retry
owner is added. Initial layout/theme/scale identities
and individual Label freshness are revalidated before adoption. About retains its
separate eight-leaf admission contract. Provider preparation and candidate settlement for this initial measurement run
outside LCBS; existing attachment binding and later legacy layout retain their
documented boundaries. Ordinary failed construction retires through existing
Registry maintenance; uncertain release retains the exact Window/candidate/child
obligation under the terminal failure model, not a promise of immediate cleanup.

The supplied budget is not an automatic screen/workarea observation. A Session
logical usable-area value does not prove a particular Window/anchor conversion;
native anchor fitting remains a separate physical-space operation. Zero or the
saturated maximum extent is rejected as a factory budget. Scrolling is never
implicit: Reject preserves its complete-natural-content contract. Scroll uses
the existing four-configuration scrollbar solver and a finite viewport whose
flat-path minimum includes a complete tallest row, padding and visible scrollbar
chrome. Compact hierarchy uses its separate chrome and positive viewport floor;
part of an oversized row may be exposed, with its remainder reachable through
scrolling and viewport-page commands.
Long labels may scroll horizontally; no actionable row is silently dropped.
Scroll paint is contained in each full natural row allocation, including its
existing text padding; it is not clipped to the narrower viewport width.
Only this exact built-in composition admits viewport-intersection culling before
row command emission. Ordinary Label and Reject paint behavior is unchanged.
Private [content reuse](layout-model.md#flat-scrolling-content-reuse) keeps
bounded exact witnesses without a second semantic owner. It is not a virtualized
model or a constant-time performance guarantee.
Natural overflow is rejected before viewport clamping. Unsupported initial
typography/fixed-size capability fails explicitly. For measured Scroll,
`Unsupported_Fixed_Size` also includes unavailable or rejected numeric evidence
under the [fixed-composition policy](layout-model.md#fixed-scrolling-menu-numeric-admission).
There is no new public exception family or generic precision-capability API.
An internal expected-result exception crosses existing Layout/Label/Window
preparation only; the factory maps it after successful candidate settlement,
before native Create. Cleanup uncertainty remains an actual failure.
Later invalid fit, including numeric reflow rejection, hides the Window through
the existing qualified strict-root owner; it does not resize or recreate it.
Create a new measured Window explicitly when a new extent is wanted. This is
not virtualization. The compact hierarchy's retained panes, Back control,
fit and input rules are owned by the linked Layout contract; the existing
explicit-size flat Reject and cascade paths preserve their previous behavior;
the explicit-size flat Scroll opt-in follows the exact construction contract above.

Scrolling item navigation admits logical focus and schedules reveal; True does not
mean layout, rendering or native presentation has completed. The existing
Focus/Window owners qualify the exact control, layout and focus generation at
offset admission. Explicit First/Last also reveal an already-focused row;
ordinary wheel motion does not snap back to unchanged focus.

`Scroll_Page_Up`, `Scroll_Page_Down`, `Scroll_Page_Left` and `Scroll_Page_Right`
move the active scrolling pane by one current arranged viewport extent. They
preserve selected item/focus and do not schedule reveal. An effective accepted
manual viewport move supersedes older pending selection reveal at the same
offset commit, before observers; a subsequent focus/reflow request still reveals
normally. Rejected and clamped no-op movement does not consume pending reveal.
Exact pane/control/popup
publication and current Scroll geometry are qualified together at offset commit;
a freshly settled layout may supply the extent, while stale/unready admission
fails. False means unsupported non-scrolling policy, rejected admission or no
effective clamped movement. Off-lock observer failure does not roll back an
accepted offset. No native key synthesis or borrowed Scroll pointer is exposed.

Manual movement in the built-in scrolling composition uses one immutable
source-only internal admission/commit hook on the existing Viewport and Bars.
Its preflight qualifies current ownership/readiness under the root LCBS; changed
offsets acknowledge the existing reveal witness before off-lock observers. A
single owner-local active-reveal flag revokes older in-flight reveal; only the
serialized, nonreentrant Session visual operation may arm it. Programmatic
ensure-visible, geometry clamp and no-op movement do not acknowledge manual
intent. The synchronous Focus observation borrows only the existing Window-owned
Focus hold and cannot escape that LCBS interval. No extra selection owner or
stored Menu pointer is introduced.

Authority remains route-specific: Page qualifies its captured Window control
and popup publication; Bar pointer movement retains its existing exact claim;
wheel preserves the existing rule that already-admitted callbacks may finish
across concurrent Hide. The wheel precommit check rejects a currently invalid
owner/readiness, but does not invent retrospective Hide/Show ABA rejection for
an already-admitted ordinary wheel callback. Anchored native input retains its
separate presentation qualification. These distinctions are not Wayland support.

For the explicit cascade overload, the root counts toward sixteen active menu
levels (at most fifteen overlays).
Each child is fully measured before publication and fits to the right of its
parent within the current client; no horizontal overlap, clipped actionable
rows, automatic client resizing or new scrolling mechanism is substituted.
Insufficient space or depth returns non-admission without replacing the parent
or its selection. Submenu hover and parent click share the same publication;
a standalone parent press does not toggle a hover-opened child closed.
Live client/theme/configuration changes invalidate the fit proof before input
or paint. The Window owner retires an invalid child suffix, with one focus return
to its surviving opening row, or conditionally requests Hide if the root no
longer fits. Settlement occurs outside layout LCBS, uses the original control
and publication identity, and cannot close a newer reentrant presentation.
Native Hide remains asynchronous. A new valid layout permits explicit recovery;
there is no automatic external anchor tracking. Exhausted layout revision is
permanent admission closure: input remains rejected, the Window settles hidden
without a recurring layout retry, and recovery requires a new Window.

`Menu_View.navigate` supplies Previous/Next/First/Last, Activate_Current and
Dismiss as semantic caller operations, not synthesized native keys.
Enter_Submenu and Leave_Submenu operate on the deepest active pane; Back at the
root is an unaccepted no-op. Activate_Current on a submenu enters it without
invoking an Action. Selection
uses the existing Window Focus.Context, without a parallel selected-index owner.
Hidden, stale-fit or superseded presentations, absent eligible rows, and
unfittable/exhausted child admission return False;
stale Handles and altered standalone-root topology are contract errors.
Dismiss never invokes an Action. Semantic Activate_Current retains the Action
and conditionally requests logical Hide for the exact Window, sole root, control
revision, popup publication, active pane and current focused row before invoking
it outside LCBS if still enabled. The old chain is logically retired first.
Pointer activation shares the conditional Window/root/revision Hide and Action
path without requiring keyboard focus. True reports semantic acceptance, not an
Action-executed or native-completion receipt. There is no trailing Hide that can
close a callback's newer Show. Callback exceptions propagate; committed logical visibility is not
rolled back and native Hide completion is not awaited.

The composition adds no manager, registry, task, timer, queue, callback ticket
or global state. Model-sized storage and Window admission retain their existing
limits; navigation scans the existing rows rather than retaining a second index.
The Ada implementation keeps semantic ownership beside Menu_View and Window.
Existing [failure](failure-model.md) and
[Widget lifecycle](../widget-lifecycle.md) contracts govern cleanup and retained
obligations. Native role, placement, input retirement and recovery use
[Window control](window-size-control.md); an anchor is optional, and stale
external observations still require explicit invalidation by the producer.

This is an externally navigated selection surface, not a native keyboard-owning
menu: there is no native keyboard grab, global outside-click/replay policy,
native focus transfer, multiple native submenu windows or C facade. Unsupported auxiliary
backends reject rather than substitute an activating Window.

That explicit-selection behavior remains the default non-activating policy.
The same factories can explicitly opt into the qualified `Ordinary_Menu_Window`
role on XCB; unsupported backends reject it without fallback.
The owning [popup interaction contract](window-size-control.md#popup-interaction-policies)
distinguishes ordinary-menu outside-consumption/focus permission from
input-context focus preservation and states the concurrent-button retirement
limitation. Opting into ordinary native ownership does not change the default
or authorize ordinary grabs on an input-context target.

## Progress Bar

`Guiyom.Widget.Progress_Bar` is a non-interactive horizontal determinate indicator,
not an operation owner. Its create/set_progress/get_progress API uses an unsigned
64-bit Amount pair: total > 0 and completed <= total. Creation starts at (0, 1),
visible, non-focusable and without hit testing. Invalid input raises
Constraint_Error before mutation; equal input is a no-op. A changed pair commits
atomically under the existing Widget LCBS and requests repaint after release.
Progress changes do not invalidate measured geometry. Per-Widget arithmetic and
state work are bounded; proportional fill avoids intermediate multiplication
overflow, emits no fill at zero and reaches the full track at completion.

[Theme](theme-model.md#progress-bar-presentation) owns its measurement and paint
mapping. No timer, queue, worker, callback, separate model or completion/cancel
semantics are introduced. Indeterminate/vertical/text/buffered/segmented modes,
operation orchestration, dedicated accessibility infrastructure and C API exposure
are outside the current capability; add them only for a concrete requirement.

## Contract Packages

Backend-neutral contracts use role-specific package names.

Examples:

- `Guiyom.Display_Provider`
- `Guiyom.Renderer_Factory`
- `Guiyom.Text_Layout_Factory`
- `Guiyom.Image_Resource_Factory`
- `Guiyom.Graphics_Provider`
- `Guiyom.Font_Provider`
- `Guiyom.Text_Layout_Provider`
- `Guiyom.Rendering_Profile`
- `Guiyom.Provider_Identity`

Contract packages shall not depend on concrete backend implementations or
vendor binding packages.  Role packages shall not re-export types or constants
from other role packages unless the re-export is part of a documented public
interface.

Provider Identity, Profile Identity, and Resource Family Identity are
backend-neutral values.  Native handles and vendor-defined resource types shall
not be used as identity values in core contracts.

## Dependency Direction

Core packages depend on backend-neutral role contracts and values, not concrete
implementations.

- Core packages do not depend on concrete implementation names, vendor strings,
  vendor types, or concrete backend packages.
- Provider selection, compatibility validation, and factory resolution occur
  through explicit owners outside execution hot paths.  Session and Widget hot
  paths use validated cached typed access values.
- `Guiyom.Runtime` and its helper children depend only on backend-neutral
  Provider and Rendering Profile contracts.
- A target-selected compatibility composition may depend on concrete Providers
  only in the selected implementation body.  Concrete names shall not enter the
  shared facade specification, Session specification, or Runtime specification.
- Renderer construction and destruction pass through
  `Guiyom.Renderer_Factory`; `Guiyom.Renderer` does not select a concrete
  graphics implementation.
- Text Layout construction and destruction pass through the exact
  `Guiyom.Text_Layout_Factory` that owns the implementation.
- Image/SVG resource construction passes through the exact
  `Guiyom.Image_Resource_Factory` resolved from the Runtime-selected Graphics
  Provider.  `Guiyom.Widget.Image` does not select or import a vendor backend.
- Session does not initialize or finalize Graphics, Font, or Text Layout
  Providers directly.
- Rendering Profiles coordinate compatible Providers without exposing vendor
  types through core packages.
- Cross-boundary operations use immutable values or ownership-controlled
  objects; raw mutable implementation state does not cross a role boundary.
- Application-visible event and Window signatures do not name `Guiyom.Protocol`
  units. Backend-neutral immutable values that must cross both application and
  protocol boundaries are owned by an application-neutral value surface such as
  the `Guiyom` root, while protocol packages retain validation/commit authority.

The following core packages and their descendants shall not depend on vendor
bindings or concrete backends unless a descendant is itself that concrete role
implementation:

- `Guiyom.Runtime`
- `Guiyom.Session`
- `Guiyom.Renderer`
- `Guiyom.Fonts`
- `Guiyom.Text_Layout`
- `Guiyom.Theme`
- `Guiyom.Text_Input`
- `Guiyom.Render_Resources`
- `Guiyom.Render_Commands`
- `Guiyom.Protocol`
- backend-neutral `Guiyom.Display` contracts

`Guiyom.Render_Commands` may carry backend-neutral value geometry such as
per-corner floating radii and three local triangle vertices with an integer origin,
but it must not expose `SkRRect`, `SkPath`, Skia handles, or
other provider-owned objects. Concrete renderers translate those immutable
values at the backend boundary; temporary native geometry remains local to the
draw call.
`Round_Rect_Corners` and `Filled_Triangle` geometry validity is owned by the
render-command contract and checked during Renderer batch preflight, before native
frame entry. Invalid geometry is an internal contract failure, not a request for
backend normalization.

Concrete implementation packages may depend on vendor bindings. `Guiyom.Fonts`
therefore owns the backend-neutral Font `Description`, `Weight`, `Style`, and
`Stretch` values, validation, construction, and the pure checked rational
font-size transform. `Weight` exposes the nine common OpenType `usWeightClass`
named anchors: `Thin` 100, `Extra_Light` 200, `Light` 300, `Normal` 400,
`Medium` 500, `Semi_Bold` 600, `Bold` 700, `Extra_Bold` 800, and `Black` 900.
It does not expose arbitrary 1..1000 or variable-font axis values without a
concrete consumer requirement. `Stretch` retains the nine-step OpenType `usWidthClass`
semantic. The Font value owner also owns `Semantic_Size`, the bounded
default/named/numeric
`Size_Request` value, its validation, and the allocation-free checked scalar
`scale_size` used by `scale_description`. Theme owns named-size resolution policy
through the contract in `theme-model.md`. These Font values have no hidden scale
state or backend handle.
`Guiyom.Text_Layout` owns the
backend-neutral wrapping, direction, affinity, hit/range geometry semantics and
the abstract Layout object consuming `Guiyom.Fonts.Description`.  The concrete
Skia font-manager cache and its bounded process-wide share accounting belong
to `Guiyom.Fonts.Skia`; there is no Guiyom raw-font registry or raw metrics/
measurement API. Manager creation, final destruction and share transitions are
synchronized. While an acquired Font Provider share exists, Text Layout may
borrow the published target-selected `SkFontMgr`. First Text Layout Provider
acquisition instead captures one owned native manager reference under the Font
owner mutex. That exact manager is pinned until final Text Layout Provider
release, independently of later Font share release or global manager recreation.
All cache rotations and oversized constructions use this captured identity.
Concrete managers must support concurrent font matching, and returned typefaces
are immutable shared resources.
The qualification is implementation-specific to the pinned Skia revision
f1b406860c5e3302c55a831eb02d6a5d57e42b61: FontConfig and DirectWrite protect their
typeface caches with mutexes, FontConfig/FreeType serialize the corresponding
library paths, and CoreText uses fixed manager state with operation-local native
objects. SkTypeface is immutable. The public SkFontMgr interface alone is not a
blanket thread-safety promise; a new backend or pin must revalidate this closure.
Source anchors: [FontConfig](https://skia.googlesource.com/skia/+/f1b406860c5e3302c55a831eb02d6a5d57e42b61/src/ports/SkFontMgr_fontconfig.cpp),
[DirectWrite](https://skia.googlesource.com/skia/+/f1b406860c5e3302c55a831eb02d6a5d57e42b61/src/ports/SkFontMgr_win_dw.cpp),
and [CoreText](https://skia.googlesource.com/skia/+/f1b406860c5e3302c55a831eb02d6a5d57e42b61/src/ports/SkFontMgr_mac_ct.cpp).
This lifetime borrow does not grant concurrent access to a mutable
`FontCollection`.

Each acquired Skia Text Layout Provider lazily owns one current mutable
`FontCollection`. Its construction mutex covers builder creation, shaping,
layout, strut and fallback matching; it is released before paragraph resource
publication, Provider reference transitions or old-resource cleanup. Independent
Providers do not share this mutex or collection. No construction path may enter
LCBS while holding it. Text_Editor shapes outside LCBS; existing synchronous
Label shaping can wait on this mutex while holding its Widget token.

The owner rotates its collection before exceeding 1,024 construction attempts or
1 MiB of cumulative UTF-8 text plus family input charge. An oversized request
uses a private temporary collection, does not enter the retained cache, and
does not acquire the current-collection construction mutex.
Checked subtraction precedes addition. This bounds admitted cache history, not
native RAM: font payloads, glyphs, active constructions and retained live paragraphs remain
payload-dependent. Native paragraphs retain their exact collection and manager;
old collections disappear when their last live paragraph disappears. There is
no retired-collection list, global shaping lock, worker-local cache or hidden TLS.
Rotation uses existing public create/set-manager/unref operations and avoids
`clearCaches`' process-global HarfBuzz purge.

Native typeface caches remain governed by Skia's count-triggered,
reference-sensitive eviction policy. At the pinned default threshold of 1,024,
insertion attempts to purge cache-only faces but can still grow beyond the
threshold while other owners retain them. Releases alone do not trim an earlier
high-water population. FontConfig/DirectWrite use manager-member caches;
CoreText also has a separate static cache, so manager rotation is not a universal
purge. Neither native cache population nor total native font memory is a hard
bound supplied by this repair. See the
[pinned cache implementation](https://skia.googlesource.com/skia/+/f1b406860c5e3302c55a831eb02d6a5d57e42b61/src/core/SkTypefaceCache.cpp#23).

A replacement collection is fully initialized before replacing the current
owner reference. Allocation/setup failure preserves that current collection;
failed admitted attempts still consume history charge. Native temporary cleanup
settles before releasing the construction mutex, and resource adoption occurs
after unlocking. The existing Layout candidate/publication path preserves its
previous committed paragraph on failure. Final Provider release destroys the
current collection before releasing the generation's captured manager.

Published paragraphs have stable geometry but native paint may mutate lazy
text-blob caches. The exact resource execution/lifetime contract belongs to
[Renderer-Visible Resource Ownership](render-resource-ownership.md#paragraph-native-execution).
At the pinned Skia version, post-layout geometry uses stable shape data and
SkOnce-protected UTF mapping; it does not mutate the collection caches.

Foreign library objects whose C ABI identity or layout is not pointer-equivalent
remain owned by the C or vendor-binding boundary. Concrete Ada backend code may
consume opaque handles and semantic wrapper operations, but it shall not model a
foreign struct data symbol as `System.Address` merely because a native call
needs
the address of that object. The binding layer is responsible for constructing
the correctly typed address passed across that ABI.

## Skia Binding Boundary

The Skia bindings are a thin language/ABI mapping of the pinned Skia public
API. This rule applies to `src/bindings/skia/` and any shim supplying its
operations.

- Do not add Guiyom-specific APIs to the Skia bindings.
- Do not add helper operations that have no corresponding Skia public API.
  Calling several public APIs inside a helper does not make that helper a
  public Skia API.
- In the ordinary binding surface, every exposed operation shall identify its
  corresponding public declaration in the pinned Skia version. Private/internal
  Skia declarations are forbidden.
  Preserve the public operation's argument, result, ownership, and lifetime
  semantics; do not hide a policy choice behind a binding name.
- Language/ABI adaptation is limited to mechanical representation and transport,
  such as opaque handles, value/array marshaling, and C++ exception containment.
  It does not authorize a new exported convenience operation, default-provider
  selection, rendering algorithm, cache, or Guiyom policy.
- Required composed behavior belongs to its existing Guiyom consumer owner,
  using public Skia operations through the thin bindings. Remove unnecessary
  helpers rather than preserving compatibility aliases.

An unavoidable operation without a public Skia counterpart is an exception,
not implicit permission. Before implementing one, report the concrete need,
public-API alternatives and why they are insufficient, the smallest proposed
surface, and its ownership/failure/test contract; obtain explicit maintainer
approval. Record an approved exception beside its declaration with that
rationale and scope. Convenience or Guiyom-specific behavior alone does not
justify an exception. No existing helper is grandfathered by this rule.

Review the Ada surface and its C/C++ implementation together. A rename, a
`skiada_` prefix, or placement in another file does not exempt an operation
from this boundary. The active roadmap records existing violations and their
repair; this normative rule is not a claim that unaudited code already complies.

## Skia Renderer Native Implementation

`Guiyom.Renderer.Skia` owns its composed geometry and selected-paragraph
algorithms. Its Ada body and renderer-directory C++ implementation form one
concrete Renderer; the private C entry points are imported only by that body.
They are not Skia binding operations or supported SDK surface. The vendor
binding neither depends on nor re-exports them. The build checks the exact
private export inventory and rejects other source consumers.

The native implementation borrows the existing Renderer Canvas/Paint and
batch-owned Paragraph only for the call. Operation-local native values preserve
paint/canvas state without heap wrapper objects added for language transport.
Skia's own path/effect/layer allocations remain possible. Exceptions are
contained at this private C seam and classified by the Ada owner; a failed draw
does not promise pixel rollback and follows the existing failed-frame contract.
Selected-region ownership and bounds remain defined in
`render-resource-ownership.md`.

Inside rounded outlines reuse this concrete Renderer owner and public Skia
rounded-rectangle inset/difference operations. Their geometry is a bounded
immutable render value, with no Widget pointer, native handle or new resource
token. Scalar/corner endpoints are checked before frame entry; the same
endpoint representation is used for fill and outline. Local native values keep
paint state unchanged. Ordinary border semantics are owned by
[Theme](theme-model.md#38-widget-border-intent), rather than implicit clipping in
the generic Widget draw path.

## Skia Text Layout Native Implementation

`Guiyom.Text_Layout.Skia` owns its opt-in completed-paragraph numeric inspection.
Its Ada body and `src/typography/guiyom-text_layout-skia-native.cpp` form one
concrete Text Layout implementation. The private C entry point is imported only
by that body and appears in the exact native export/consumer inventory; it is
neither a thin Skia binding operation nor supported SDK surface. It uses pinned
public Skia paragraph, painter and font APIs, not private vendor declarations.

The adapter borrows the existing unpublished paragraph for one call, contains
C++ exceptions, and returns only a complete scalar envelope or explicit
unavailability/failure status. It creates no new paragraph lifetime token,
provider registry or Widget dependency. The Ada owner classifies allocation and
native failures and publishes evidence only through the existing Layout
completion authority. Ordinary unrequested layouts perform no inspection.
Backend-neutral Label/Window code consumes the internal Layout-owned scalar
contract, never a Skia handle or concrete implementation dependency.
Numeric policy, failure transport and its limited precision claims are owned by
[Layout](layout-model.md#fixed-scrolling-menu-numeric-admission); this boundary
does not authorize a generic composed helper in `src/bindings/skia/`.

## Resource-Boundary Rules

Widget packages retain backend-neutral factory interfaces, frontend Layout
access values, and renderer-resource tokens.  They do not import concrete
Text Layout or image implementations.

Renderer-visible resources cross package boundaries only through explicit
ownership-controlled tokens and immutable metadata.  Raw native handles or
control-block access values do not become core or Widget ownership surfaces.
The complete ownership and release contract is defined in
`render-resource-ownership.md`.

## Separation Rules

Display, Graphics, Font, and Text Layout are separate implementation axes.

- Display does not define Graphics, Font, or Typography behavior and does not
  access mutable GUI logical state directly.
- Graphics does not own native Display resources.
- Font and Text Layout Providers do not manipulate Display resources.
- A Rendering Profile validates compatible Providers without absorbing their
  role-specific APIs into one vendor-facing core interface.
- A Graphics Provider may implement `Guiyom.Renderer_Factory` and, when it
  advertises image capability, `Guiyom.Image_Resource_Factory`, without creating
  a concrete Graphics dependency in Renderer, Display, Session, or Widget code.
- Mutable GUI object state is not owned by concrete role implementations or a
  Rendering Profile.

## C API Boundary

The public C API is exposed through the single public header `include/guiyom.h`.

The C API does not mirror the internal Ada package hierarchy.  It provides a
stable external boundary for non-Ada language bindings. The public C Font value
contract mirrors the backend-neutral `Guiyom.Fonts.Description` semantics
field-by-field: Weight uses the common OpenType 100..900 anchors, Stretch uses
OpenType `usWidthClass` 1..9, Style uses explicit fixed tags, and the caller owns
the family string storage. It does not expose Ada enum ordinals,
`Unbounded_String` layout, backend font handles, or a second Font owner.
Target-specific `Guiyom.C` callback adapters may be retained in the standalone
library solely to close native C-to-Ada callback linkage; those adapters and
concrete Display packages are not public header surface. Its ownership and
lifetime contract is defined in `../C-API-OWNERSHIP-AND-LIFETIME.md`.

Item row presentation remains split between existing owners: Theme supplies
paired semantic colors and inset metrics, Widget resolves bounded paint geometry,
and List_View/Menu_Item_View own their state surfaces. Internal
List_View.Presentation exposes a coherent read-only row color observation;
Label.Presentation projects built-in owned text color without scheduling.
Combo and File_Dialog use those internal seams; custom adapters retain content
authority. Neither child is a supported Ada SDK unit. See
[Theme Model](theme-model.md#item-surfaces) for the single presentation contract.


## Window default-line metrics

Window owns one bounded current default-font line-height result and one temporary
Layout for automatic List_View sizing. A root query under LCBS only reads a
current scalar or records demand. Existing visual dispatch, holding its exact
Window call lease, captures font/factory/theme identity under LCBS, performs font
work and temporary Layout destruction outside LCBS, then publishes only if the
captured identity is still current. Stale work is discarded and the existing
visual obligation is rearmed; this adds no worker, queue or global metric owner.
Every visual opportunity checks demand under LCBS; font shaping occurs only for
an admitted demand. List geometry keeps arithmetic uniform virtualization.

A failed current-key preparation does not poll or self-retry. A changed key may
admit new work at this metric owner only if existing Session/Window admission
remains valid. A production visual callback failure still follows the existing
Session terminal policy; the metric state does not authorize recovery or bypass
that policy. An uncertain scratch destruction retains the exact Window-owned
pointer and blocks typography resource cleanup; it is not retried. Primary
failure identity is preserved, and a secondary settlement failure is reported.
An uncertain LCBS release forbids further admission from this tail; this does
not establish recovery from the existing terminal boundary-contract failure.
Detached/custom roots without this capability report unavailable automatic
metrics and can still use explicit heights. Runtime/Provider lifetime remains
owned by the existing Window/Session leases, not by a second font service.

## About construction and independent Window modality

About has one constructor with an explicit Session context, optional immutable
transient target and independent `modal` Boolean. `modal=True` selects the existing
Session input gate while visible; it does not introduce process-wide application modality or a
native modal loop. `Window.set_modal(Boolean)` admits changes only while hidden
and preserves equal-value no-op behavior. Generic Dialog remains the narrower
parent-required hidden/empty modal constructor.

About first admits a hidden Window, then uses the existing internal
`Window.Presentation.try_acquire_window` dispatch lease across construction.
The lease defers Window cleanup but grants no LCBS authority. The root remains
hidden until complete. Private field publication uses exact LCBS transactions;
child adoption runs outside an outer LCBS lease so existing provider staging
retains its off-lock boundary. Body, actions, logo and License content share one
root-owned pending-child slot. A successful adoption transfers ownership to the
tree; exceptional adoption is resolved from the actual relationship before
cleanup. Close and native-close select the common Window dismissal path. About
defaults to Destroy_On_Close; Hide_On_Close preserves its content, License/scroll
state and logical focus. It supplies no cache or Session/Runtime lifetime owner.
The common cancellation, modality and revision contract is owned by
[runtime-model.md](runtime-model.md).

About Website carries one immutable URI at construction, using generic
Hyperlink input/focus semantics. Activation copies that URI into one admitted
Session-owned bounded blocking-work item and returns to the GUI processing
opportunity without invoking the Desktop launcher inline. The worker calls
the portable Clair Desktop handoff and logs a failed result without the URI.
It retains no Widget, Window, borrowed callback, host loop or browser lifetime.
Only Session shutdown joins accepted work; rejection retains and releases the
unsubmitted allocation with no launcher attempt or implicit retry.
This preserves the same default behavior when Session dispatch is driven
by an embedded foreign-host pump or an application-owned event loop (including
the optional Clair adapter); the public About constructor exposes no specific
event-loop or executor type.

The first causative exception survives cleanup failures. An ambiguous boundary
release performs no further Registry/Widget admission or destructive retry; the
already-issued call/pin barriers remain retained as terminal containment. This is
not a claim of completed Session quarantine or recoverable teardown. No new
observer, drain API, Session/Runtime policy owner or construction manager is added.
