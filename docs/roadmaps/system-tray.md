# System Tray / Status Indicator Roadmap

## Current Checkpoint

- **2026-10-03 upstream namespace and output-path compatibility is complete.**
  Clair `2bb1745` renames its public owner to `Clair.System_Tray`. The adapter,
  demo and test fixtures consume that exact name; `Guiyom.Systray` and its
  optional artifact retain their existing names. The upstream specification is
  identical after namespace normalization, including callback conventions, menu
  ownership, types and operations. Guiyom already imports unified `clair.gpr` /
  `libclair`, so the rename needs no separate artifact or linker metadata.
  The stale proposed Menu child below is reconciled with the actual
  `Menu_Model` in the same public package.

  The detached gate exposed an existing output-path defect: nested test GPR
  paths and both Rake tray runners prepended relative prefixes to complete
  output paths. The shared GPR default now anchors `build/` to the configuration
  project directory; the nested consumer and both runners use the resulting
  paths directly. A focused nested-GPR compile/link probe passes with both the
  default and an explicit absolute build root. Its receipt is
  `build/tmp/composition-seed/output-root-probe/receipt.json`; no additional
  relative-root override contract is introduced.

  Final FreeBSD debug/release `rake systray-test`, `rake demo-build` and
  `rake systray-acceptance-build` pass as part of the Text Editor unit's complete
  matching-native-input gates. Evidence:
  `build/tmp/composition-seed/final10-{debug,release}-build.log` and
  `final10-receipt.json`; namespace contract comparison is recorded in
  `tray-namespace-review.json`. No new live tray acceptance or platform-support
  claim is made.
- Status: Clair's portable Systray semantics and raw Unix SNI/DBusMenu backend are
  natively accepted on both Linux and FreeBSD, including real-host acceptance.
  Guiyom-side Action/Menu lifetime, retained semantic snapshots, optional adapter
  packaging, detached-backend `Guiyom.Systray` implementation/testing, and native
  adapter acceptance are now complete on both Linux and FreeBSD. No Guiyom
  Linux/FreeBSD systray acceptance gate remains.
- 2026-09-25 Clair API compatibility maintenance is complete against sibling Clair
  HEAD `28ee812`. Clair commit `08c2905` normalized the owned Event Loop getter from
  `query_depth` to `get_depth`; the implementation still performs the same
  `validate_active_owner` process/thread/active-state check before returning
  `call_depth`. `Guiyom.Systray` now uses `get_depth` for both existing owner-thread
  preflights. No compatibility wrapper, fallback path, new state, or ownership layer
  was added. A source/test/demo audit finds no stale `query_depth` or other affected
  Clair owned-query spellings. Debug and release `rake demo-build` and
  `rake systray-test` pass; debug `rake systray-acceptance-build` and
  `rake test-build` also pass. The earlier Snapshot depth-bound fixture repair remains
  unchanged. This compatibility slice is closed.
- 2026-10-01 documentation reconciliation: the artifact contract below now matches
  `guiyom_systray.gpr`, the Rake task graph, and Clair's public `clair.gpr` /
  `clair.pc` contract. The optional Guiyom adapter consumes unified `libclair`;
  no separate Clair systray artifact or build is required. This documentation-only
  correction leaves Linux/FreeBSD acceptance and the Windows/macOS native
  provider/adapter prerequisites unchanged. Current Linux debug `rake systray-test`
  passes, including adapter build and detached-backend execution (exit 0);
  log: `build/tmp/autonomous-debug-systray-20261001.log`. No live tray acceptance
  was run in this documentation unit.
- Project shorthand: `systray`.
- Ownership decision: the portable/non-Widget facility belongs in Clair rather
  than Guiyom. Current upstream API name: `Clair.System_Tray`.
- Guiyom is only a consumer/integration layer when a Guiyom application needs
  tray behavior; it owns no duplicate native tray backend or Clair
  menu-generation/event lifetime model. `Guiyom.Systray` now exists only in the
  optional adapter artifact and owns Guiyom-side menu conversion and Action
  binding lifetime.
- The implementation follows the audited List_View Adapter handoff,
  `Guiyom.Protocol` transition rules, and LCBS boundary-target lifetime precedent
  without importing Widget/LCBS machinery into Actions or Clair.
- Existing Nimf sources under `modules/services/indicator/` provide direct
  SNI/sd-bus and DBusMenu implementation evidence and already integrate the bus
  descriptor with the Clair event loop.
- Required behavior is the useful cross-platform subset represented by Qt
  `QSystemTrayIcon`: a persistent status icon, tooltip, activation, visibility,
  and a context menu. On Linux/FreeBSD this must interoperate with the
  StatusNotifierItem/AppIndicator ecosystem.
- Read-only synchronization with the sibling Clair repository now shows the raw
  Unix SNI/DBusMenu backend accepted on both Linux and FreeBSD, including hostile/
  failure hardening and real-host release acceptance. Guiyom therefore no longer
  has a Clair-side prerequisite for FreeBSD adapter acceptance. Guiyom does not
  modify or duplicate Clair's backend work.
- A later Nimf callback failure exposed a separate Clair Systray SAL elaboration
  defect (`Access_Before_Elaboration` at `DBus_Runtime.on_io`). Clair fixed it in
  `e4b01dd` with binder-owned SAL initialization and completed the FreeBSD
  static/static-pic binder-bearing archive normalization in `4638026`. Current
  Clair documentation treats that Systray SAL boundary as resolved; it is not an
  active Guiyom integration blocker.
- Guiyom's resumed integration audit found the first concrete lifetime gap:
  `Guiyom.Menus.get_items` copies raw Action/Submenu access values, while an
  Action previously had no independent strong-reference hold. `Guiyom.Actions`
  now has explicit `retain` / `release`; `destroy` remains the compatibility
  spelling for releasing the caller reference. Final release clears the caller
  token before the external destroy callback, executes that callback outside the
  Action mutex, and frees storage exactly once. Callers that execute an Action
  must hold one strong reference through callback return.
- The Menu ownership prerequisite is now complete. `append_item` explicitly
  transfers one existing Action strong reference on success; `append_submenu`
  transfers exclusive child ownership and rejects null, shared-child, self, and
  ancestor-cycle topology. Menu item mutation/copy paths are exception-safe with
  respect to the model mutex. Root destruction consumes the caller token before
  any external Action destroy callback, releases transferred Action references
  outside Menu locks, and tears down arbitrarily deep valid submenu trees
  iteratively rather than through recursive calls. `Tests.Menus` includes a
  4,096-level teardown case.
- The protected Menu snapshot prerequisite is now complete in
  `Guiyom.Menus.Snapshots`. Capture iteratively flattens the owned tree into
  stable parent-position topology, deep-copies labels and enabled state, and
  acquires one Action strong hold while each source Menu mutex still protects the
  observed pointer. Snapshot lifetime is independent of later source Menu
  destruction. `clear` publishes empty ownership before releasing Actions, and
  `retain_action_at` creates a separate callback-duration hold that survives
  reentrant snapshot replacement. Capture validates child-parent provenance and
  duplicate/cyclic identity defensively; deterministic malformed-provenance
  injection proves a failure after an earlier Action retain rolls that hold back.
  `Tests.Menu_Snapshots` admits the exact shared semantic nesting ceiling of
  `MAX_NESTING_DEPTH = 64` iteratively and rejects one-past input transactionally.
- Warning-as-error core `rake test-build`, `rake demo-build`, and static/shared
  `rake c-smoke` pass. The current restricted core runner has 83 suites and 438
  cases with 2,261/2,261 assertions passing; its 21 errors remain only the known
  XCB authorization boundary.
- Optional adapter implementation is complete at the detached-backend checkpoint.
  `guiyom_systray.gpr` builds `libguiyom_systray` one-way over core `libguiyom`
  and Clair's unified production library; `rake systray-build`,
  `systray-test-build`, and native `systray-test` remain separate from core
  tasks. Artifact verification proves core `libguiyom.a` contains no
  Guiyom.Systray object while the optional archive contains `guiyom-systray.o`.
- `Guiyom.Systray.Context` borrows the caller Event Loop, owns the Clair tray
  Context/embedded handler, optional activation Action hold, and current retained
  Menu Snapshot. Presentation setters delegate only after owner-thread preflight.
  Menu publication performs candidate Snapshot capture, linear nonrecursive Clair
  model conversion, Clair semantic commit, binding exchange, then old binding
  release. Null Action menu items remain valid inert presentation entries;
  snapshot capture marks them disabled, so Clair does not admit an action callback,
  while the adapter callback path still fails closed if invoked outside that
  admission rule.
- Detached-backend tests pass primary-activation independent ownership, reentrant
  menu replacement from an admitted Action callback, failed candidate capture
  rollback with the old binding still dispatchable, inert null-Action
  presentation/fail-closed direct dispatch, and conversion at the exact
  `MAX_NESTING_DEPTH = 64` Snapshot admission ceiling without recursive
  call-stack dependence.
- The native adapter fixture is `rake systray-acceptance`. It links the optional
  `Guiyom.Systray` artifact over Clair's accepted target-selected Unix backend and
  uses menu-only presentation rather than reopening primary activation policy.
  Before entering the Event Loop it publishes an ordinary Guiyom Menu, then destroys
  the caller-owned source Menu tree; subsequent native actions therefore exercise
  the adapter's retained semantic snapshot rather than borrowed caller storage.
  The numbered native path performs live presentation
  mutation, reentrant full-menu replacement, nested Action dispatch, hide/show
  reattachment, and guarded Quit. Quit is refused until every required callback
  has run. No production adapter/backend code or public API changed for this
  fixture. Debug and release `rake systray-acceptance-build`, native detached
  `rake systray-test`, and debug `rake test-build` pass.
- The authorized Debian GNOME native run on 2026-09-11 completes all five
  numbered actions in order: Guiyom Action-driven live presentation update,
  reentrant full-menu replacement, retained nested Action dispatch, native
  hide/reattach without adapter-state replacement, and guarded Quit after every
  required callback. It ends with `Result: [SUCCESS] Guiyom native Systray adapter
  acceptance passed.` Linux adapter acceptance is therefore complete.
- After removing the obsolete Linux-only Rake admission guard, debug and release
  `rake systray-acceptance-build` and detached `rake systray-test` pass on Linux;
  `rake -T` exposes the acceptance task as Linux/FreeBSD native. The fixture source
  contains no target-specific API or path and continues to delegate native behavior
  to Clair's target-selected systray backend.
- The authorized FreeBSD native run on 2026-09-11 completes the same five
  numbered actions in order: Guiyom Action-driven live presentation update,
  reentrant full-menu replacement, retained nested Action dispatch, native
  hide/reattach without adapter-state replacement, and guarded Quit after every
  required callback. It ends with `Result: [SUCCESS] Guiyom native Systray adapter
  acceptance passed.` FreeBSD adapter acceptance is therefore complete.
- Exact next Guiyom systray point: the namespace/output-path compatibility
  slice is closed. Existing Linux/FreeBSD live acceptance remains complete;
  further native acceptance reopens only for a concrete defect or newly claimed
  platform.

## Architecture Decision

Systray is an operating-system/desktop integration facility, not a Window or
rendering surface. Clair already owns caller-controlled event-loop and
system-programming abstractions, and the historical Nimf implementation directly
composes SNI with `clair_event_loop_t`. `Clair.System_Tray` is therefore a better
ownership boundary than `Guiyom.System_Tray`.

The minimum complete architecture is one explicit `Clair.System_Tray` owner with a
portable public facade and target-selected platform implementation. Do not add a
Provider hierarchy, loader, plugin registry, manager, singleton, hidden current
tray, or process-global item registry.

The owner contains all mutable registration state, native handles/connections,
callbacks, menu export state, retry/re-registration state, and diagnostics. No
mutable package-global or thread-local runtime state is permitted.

A tray item may exist without any Guiyom Runtime, Session, Window, renderer, or
Widget. Closing every Guiyom Window must not implicitly destroy an independently
owned tray item.

## Non-GUI Boundary

`Clair.System_Tray` shall not depend on Guiyom, Widget, Display, Session, Renderer,
Typography, Skia, or Cim merely to create, show, hide, activate, or destroy a
tray item. Guiyom menu/action objects cannot be part of the Clair contract
because that would reverse dependency direction. Systray should own only the
smallest menu/item/callback model required by native tray menus; Guiyom
applications may adapt their own actions to that boundary.

Clair publishes `Clair.System_Tray` through the unified `libclair` artifact and
source-owned `clair.gpr`; its `clair.pc` metadata owns the C-consumer link
closure. The accepted Unix transport is Clair-owned and requires no sd-bus,
basu, or libdbus client library. Guiyom consumes this provider contract rather
than defining a separate Clair systray artifact or duplicating native link policy.

Do not create a broader `Desktop` framework merely to host this feature. The
current demonstrated requirement is systray/status-item integration only.

## Guiyom.Systray Integration

`Guiyom.Systray` is the optional adapter above the stable Clair contract, not a
second tray implementation. It consumes `Guiyom.Menus` and `Guiyom.Actions`,
constructs a complete `Clair.System_Tray.Menu_Model` value snapshot, routes Clair
`Action_Id` values back to retained Guiyom Actions, and coordinates adapter
lifecycle for a Guiyom application. Clair remains the sole owner of native tray
backends, host recovery, backend item identities, and menu-generation admission.

The Clair-bound menu is a deep owned semantic snapshot. After conversion it
contains no `Guiyom.Actions.Action_Access`, `Guiyom.Menus.Menu_Model_Access`,
Widget access value, Guiyom callback pointer, caller `user_data`, mutex, or
borrowed Guiyom lifetime. The current `Guiyom.Menus.get_items` result is not
sufficient for this handoff because Action and Submenu access values still refer
to live owned objects.

Recursive semantic capture and strong Action-binding acquisition must therefore
be one protected lifetime handoff. The primary implementation precedent is
List_View's `retain_adapter_snapshot`: observe the published reference and take
the narrow retain while the owning LCBS/lifecycle boundary still protects it, then
leave that boundary before external or reentrant work. Cleanup shall likewise
detach local ownership before an external release so a failed cleanup cannot
ambiguously repeat the release.

Reuse the existing contracts rather than create a parallel lifetime framework:
`Guiyom.Protocol` owns complete snapshot/publication and guarded-transition
rules, while `docs/protocol/boundary-target-lifetime.md` and LCBS provide the
observation-to-lifetime-acquisition and physical-lifetime-versus-logical-admission
precedents. Do not copy the full Widget `Boundary_Lifetime` machinery into
Actions unless the Action audit proves those mechanisms are actually required.
The concrete Action ownership mechanism remains an implementation decision.

Action dispatch must hold its resolved Guiyom binding through callback return,
including a callback that reentrantly replaces the tray menu. Clair generation
retirement may stop future admission but does not own or preserve the Guiyom
Action, callback storage, or callback `user_data`.

Keep the three identities distinct:

- Clair `Action_Id` is application semantic command identity; the same value may
  appear on multiple items and across menu generations;
- Clair `Menu_Generation` identifies one published menu lifetime for stale-event
  admission; and
- native/backend item IDs identify one backend publication item.

Duplicate `Action_Id` values do not imply shared presentation state. Guiyom
shall not use backend IDs or Clair generations as Action ownership tokens.

The current Guiyom implementation sequence, now that Clair ST-01 is stable, is:

1. current `Clair.System_Tray` public contract audit: **COMPLETE**; the model deep
   copies semantic menu strings and deliberately does not retain application
   Action objects, so Guiyom must own those bindings independently;
2. `Guiyom.Actions` ownership audit and strong-reference prerequisite:
   **COMPLETE**; explicit retain/release now provides callback-duration storage
   lifetime without importing Widget/LCBS lifetime machinery into Actions;
3. Menu ownership/tree prerequisite: **COMPLETE**; Action-reference transfer,
   exclusive single-parent submenu ownership, cycle rejection, exception-safe
   item locking, and iterative deep-tree teardown are now explicit and tested;
4. protected Menu snapshot + strong Action-binding handoff: **COMPLETE**;
   iterative deep semantic capture, source-lock Action retain, independent
   snapshot lifetime, callback-duration holds, provenance validation, rollback,
   and exact-bound/one-past depth coverage for the current
   `MAX_NESTING_DEPTH = 64` contract are implemented in
   `Guiyom.Menus.Snapshots`;
5. optional adapter packaging and explicit owner-lifecycle design: **COMPLETE**;
   `libguiyom_systray` is a one-way optional artifact over core Guiyom plus
   unified `libclair`; the caller Event Loop is borrowed, Clair Context/handler
   and Guiyom Action/Snapshot holds have explicit ordered lifetime, and menu
   publication is a candidate/commit/binding-swap transaction;
6. optional artifact plus deterministic detached-backend adapter lifecycle
   implementation/tests: **COMPLETE**; core artifact closure remains systray-free,
   candidate rollback preserves current binding, reentrant replacement retains
   admitted Action lifetime, and conversion at the canonical Snapshot
   nesting ceiling is iterative; and
7. Linux/FreeBSD native visible adapter smoke/acceptance over Clair's accepted Unix
   backend: **COMPLETE**. Authorized Debian GNOME and FreeBSD real-host runs on
   2026-09-11 complete all five numbered native menu actions through final `[SUCCESS]`.


## Optional Guiyom Adapter Artifact And Owner Contract

The Guiyom adapter remains a separate optional one-way artifact above core
Guiyom and Clair's unified production library:

```text
libguiyom
  -> core Guiyom, including Actions, Menus, and retained Menu snapshots

libguiyom_systray
  -> Guiyom.Systray adapter only
  -> depends on libguiyom
  -> consumes Clair.System_Tray from unified libclair

libguiyom -X-> libguiyom_systray
```

The project boundary is `guiyom_systray.gpr`, with adapter sources isolated under
`src/systray`. Core `rake build`, `test-build`, and the C SDK do not import
that project. `rake systray-build` depends on the ordinary core build and builds
the adapter against the prepared unified Clair production artifact. The demo
intentionally imports the optional adapter, so `rake demo-build` depends on
`systray-build`. Optional adapter tests use a separate GPR/test task; core
regression remains independent of the Guiyom adapter artifact. Clair's public
project and metadata continue to own its target-specific dependency closure.

The optional adapter may compile against Clair's unsupported target body, but
that does not create a native capability claim. Linux/FreeBSD acceptance follows
the applicable Clair ST-02 backend status. Windows and macOS Guiyom adapter
acceptance remains blocked on the corresponding Clair native backend acceptance;
Android/headless use remains unsupported rather than emulated.

One caller-owned `Guiyom.Systray.Context` has exactly these lifetime authorities:

- a borrowed, already initialized `Clair.Event_Loop.Context_Access`; the adapter
  never creates, runs, quits, or finalizes the host loop;
- one owned `Clair.System_Tray.Context`, initialized with an embedded adapter handler;
- an optional retained `Guiyom.Actions.Action_Access` for primary tray activation;
  a null activation Action selects Clair's menu-only mode; and
- one current `Guiyom.Menus.Snapshots.Snapshot` whose Action holds are the
  application-object lifetime authority corresponding to Clair's current semantic
  menu generation.

The embedded Clair handler is not an independently owned callback object. It is
part of the adapter Context and therefore remains valid until successful Clair
context finalization closes callback admission. No Runtime, Session, Window,
Display, Widget, hidden current Context, global registry, worker thread, or second
Event Loop belongs to the adapter.

Initialization order is: validate the caller Event Loop through Clair ownership,
retain the optional activation Action, bind the embedded handler to the adapter
Context, then initialize the owned Clair tray Context. Failure reverses only the
ownership actually acquired and leaves the adapter reusable. Finalization calls
`Clair.System_Tray.finalize` first. A non-OK result retains all Guiyom Action/snapshot
ownership for retry. After Clair finalization succeeds, adapter admission closes
before releasing Action holds; cleanup detaches all local ownership before any
external Action destroy callback and attempts every independent release before
propagating the first Ada cleanup exception.

Menu replacement is one candidate transaction:

1. owner-thread preflight occurs before touching application Action lifetime;
2. capture a candidate `Guiyom.Menus.Snapshots.Snapshot`, acquiring Action holds
   under the source Menu locks;
3. construct an independent `Clair.System_Tray.Menu_Model` in bounded iterative time;
4. call `Clair.System_Tray.set_menu`; failure leaves the old Clair generation and old
   Guiyom binding Snapshot authoritative and releases the candidate;
5. after successful Clair semantic commit, atomically exchange current/candidate
   Guiyom Snapshots before releasing the old Snapshot; and
6. finalize the temporary Clair builder after its deep copy is committed.

The flat Snapshot position of an Action item is sufficient as the adapter-local
`Clair.System_Tray.Action_Id`: position zero is already excluded, the value is unique
inside one candidate, and Clair generation provenance rejects stale events before
the adapter handler runs. Action Ids may therefore be reused by a later menu
snapshot without becoming lifetime tokens. Backend item IDs and Clair generations
remain inaccessible to Guiyom.

The Clair menu builder is stack-shaped while the Guiyom Snapshot is flat. The
adapter must derive first-child/next-sibling topology once in `O(items)` storage
and time, then walk it with an explicit continuation stack. Do not recursively
walk beyond the admitted `MAX_NESTING_DEPTH = 64` semantic menu ceiling and do
not repeatedly scan the flat Snapshot for children, which would make hostile/deep
menu publication quadratic.

On action dispatch the embedded handler first resolves the current Snapshot
position and acquires a fresh callback-duration Action hold. It then calls
`Action.execute` outside Menu/snapshot structural mutation. A callback may
reentrantly replace the tray menu; replacement can retire and release the old
Snapshot, but the admitted Action remains alive through callback return. The
temporary hold is always released afterward. Impossible Action IDs or non-Action
positions are adapter contract violations rather than stale-event fallbacks;
Clair has already performed stale generation/item admission before invoking the
handler.

The first adapter implementation slice should prove packaging and this lifecycle
headlessly without making the native tray visible: initialize an Event Loop and
adapter Context, publish/replace menus while the Clair backend is detached,
inject adapter-handler action dispatch through a Guiyom-only test child, verify
reentrant replacement and rollback, finalize, and confirm core-only artifacts do
not acquire systray objects or link dependencies. Native visible behavior remains
a later acceptance gate shared with the applicable Clair backend.

## Existing Nimf Implementation Evidence

Nimf already contains a historical direct implementation in
`modules/services/indicator/c-systray.c`, `c-systray.h`, `c-menu.c`, and
`c-menu.h`. It integrates `sd_bus` with the Clair event loop, selects systemd
`sd-bus` on Linux and `basu` on FreeBSD/OpenBSD, exports
`org.kde.StatusNotifierItem`, registers with `org.kde.StatusNotifierWatcher`, and
exports a `com.canonical.dbusmenu` menu. `test-systray.c` demonstrates that the
tray protocol itself can run with a Clair event loop without Guiyom or GTK; GTK
use in `nimf-indicator.c` is application-specific UI around that core.

The historical implementation is migration evidence, not code to copy
unchanged. It predates current Clair ownership and extreme-scale rules. In
particular:

- `c-menu.c` uses process-global mutable `c_menu_next_id` and `c_menu_ids`;
- menu lookup and lifetime are shared across instances instead of owned by one
  tray context;
- `sd_bus_process` drains in an unbounded loop per readiness callback;
- watcher registration uses synchronous D-Bus calls;
- only the KDE watcher/interface namespace is handled; and
- review found protocol-defect candidates requiring regression coverage,
  including status/tooltip signal naming and the `AboutToShowGroup` ID lookup.

ST-01 shall retain the proven SNI/DBusMenu knowledge while replacing these
historical ownership, bounded-work, recovery, and failure assumptions.

## Host Attachment And Recovery

The logical state and the desktop host attachment are separate:

- requested visibility belongs to the systray owner;
- native host registration is transient backend state;
- host loss invalidates only the native attachment;
- if visibility is still requested, host recovery re-establishes the item exactly
  once; and
- destruction cancels future re-registration before native resources are freed.

This rule covers both Linux StatusNotifierWatcher disappearance/reappearance and
Windows Explorer/taskbar recreation without inventing backend-specific lifetime
semantics in the public API.

Retries shall be event-driven and bounded. No polling loop, sleep retry, or
unbounded registration history is allowed.

## Platform Mapping

### Linux and FreeBSD

Primary implementation: the StatusNotifierItem protocol over the session D-Bus.
The protocol core is implemented once and remains independent of whether
application windows use XCB or Wayland. The current freedesktop specification
uses the `org.freedesktop.StatusNotifierItem`/`StatusNotifierWatcher` namespace,
while deployed KDE/Plasma integration still requires compatibility with the
`org.kde.StatusNotifierWatcher` family. Treat these as namespace/interoperability
variants of one SNI semantic contract, not as separate KDE and freedesktop tray
implementations.

The implementation should speak the StatusNotifierItem protocol directly rather
than depend on GTK, GLib, or an AppIndicator widget library merely for this
feature. The current Linux development host already provides `dbus-1` through
`pkg-config`, but target build probes must decide availability rather than assume
that host fact.

For a tray context menu, export the menu through the protocol expected by the
StatusNotifierItem host, including the minimal `com.canonical.dbusmenu` subset
required by the selected compatibility path. KDE Frameworks itself is not a Clair dependency.

Legacy XEmbed tray support is deferred. Add it only if a concrete supported X11
desktop lacks the StatusNotifierItem path and that compatibility requirement is
validated. Do not make XEmbed a prerequisite for Wayland or AppIndicator-style
support.

### Windows

Use the Windows notification-area contract based on `Shell_NotifyIconW`.
Implementation requirements include:

- explicit native icon identity and exactly-once add/remove ownership;
- a backend-owned message target for activation/context-menu callbacks;
- current notification-icon behavior/version negotiation;
- `TaskbarCreated` handling so Explorer/taskbar restart re-adds a still-visible
  icon; and
- DPI-appropriate icon material rather than assuming one fixed bitmap size.

The Windows systray event target is owned by the systray object, not by an
ordinary application Window, so closing all application Windows does not destroy
tray availability accidentally.

### macOS

Use AppKit `NSStatusItem` and native menu presentation. Native acceptance must
first establish the exact AppKit thread/run-loop requirements in the Clair
systray platform attachment; do not infer them from the Linux or Windows
implementation.

### Android, DRM, headless

No desktop systray semantic is currently required. Report unsupported
capability rather than emulating a tray with a Window or overlay.

## Menu And Action Rule

The Clair tray boundary needs a small owned value menu tree because DBusMenu and
native tray menus are part of the demonstrated systray requirement. The public
owner is `Clair.System_Tray`, including its `Menu_Model`; do not create a
public `Clair.Menu` or public `Clair.DBus`, depend on `Guiyom.Menus` or
`Guiyom.Actions`, or introduce a general application-command framework into
Clair solely for tray support. Internal D-Bus packages are justified only when
the concrete SNI implementation benefits from that split.

The portable menu vocabulary is the smallest current desktop-menu semantic set:

- Action: stable `Action_Id`, label, icon name, enabled, visible, `Menu_Toggle_Kind`
  (`Toggle_None`, `Toggle_Check`, or `Toggle_Radio`), and checked state;
- Separator; and
- Submenu: label, icon name, enabled, visible, and recursively owned children.

When `Toggle_Kind = None`, checked state has no semantic effect. A radio-group
ID is deferred until a concrete consumer requires it. Arbitrary native widgets
and protocol-specific properties remain outside the portable contract.

`Action_Id` is application command identity, not menu-item identity. The same
`Action_Id` may appear more than once in one snapshot and may be reused across
menu replacements. `Menu_Generation` is the lifetime identity of one published
snapshot, while each backend may use a separate internal item ID. Backend event
identity is therefore provenance from one `(generation, internal item)`
publication; D-Bus IDs, Win32 command IDs, native object pointers, and
equivalent backend identities never enter the public menu model.

Menu updates use complete snapshot replacement rather than a mutable public
object graph or incremental item mutation API. Each systray owner owns the
backend mapping for its current/candidate publication. Item IDs are owner-local,
not process-global. A successful `set_menu` commits one new semantic authority
and callback-admission generation; failure leaves the old semantic menu
authoritative. Native partial-publication rollback/recovery is a separate
backend concern and must not make an uncommitted candidate generation
callback-admissible.

## Icon Representation

Clair does not currently have a reusable portable application/status icon value
comparable to Qt `QIcon`. Do not freeze a speculative icon hierarchy inside the
systray API.

ST-01 may use the smallest portable image input needed to prove one real backend,
but public API freeze must account for platform DPI/multi-size needs and avoid
leaking `HICON`, `NSImage`, D-Bus pixmap structures, or renderer-owned Skia
handles into the backend-neutral contract.

If later consumers demonstrate a shared application-icon requirement, introduce
one reusable value then. Do not create it solely from hypothetical future use.

## ST-01. Minimal Cross-Platform Contract

Initial required semantics:

- explicit create/destroy lifetime;
- set or replace icon material;
- set tooltip text;
- show/hide requested visibility;
- primary activation action;
- context menu backed by systray-owned menu/item callback semantics;
- query whether a usable native host is currently attached or available; and
- recover attachment after host restart while visibility remains requested.

Notification balloons/toasts are intentionally separate. Qt exposes message
notifications from `QSystemTrayIcon`, but the Linux StatusNotifierItem
specification is explicitly separate from desktop notifications and Windows/macOS
notification systems have different lifetimes and policy. Add a notification API
only as its own bounded capability when an application requires it.

## Failure And Concurrency Rules

- Systray semantic mutation and user activation/action callbacks are confined to
  the owning Clair Event Loop thread. A native/backend worker thread never calls
  user code or mutates semantic systray state directly.
- A backend-originated neutral event preserves the generation of the publication
  from which it originated before it crosses to the owner thread. Generation is
  never inferred from the current menu at dequeue time.
- The `set_menu` commit point serializes semantic authority and callback
  admission. After it succeeds, the old generation admits no new callback; a
  callback admitted before a reentrant replacement may finish normally.
- Candidate native state is not callback-admissible before semantic commit. If
  native publication partially succeeds and later fails, the old semantic menu
  remains authoritative while the backend rolls back or enters an explicit
  degraded/dirty state for bounded full recovery. Semantic rollback and native
  rollback are not assumed to be the same operation.
- Menu generation protects stale-event admission; it does not own Guiyom Action
  objects or other caller storage. Caller/adapter lifetime remains outside
  Clair's generation mechanism.
- Backend state is detached or marked closing before final teardown can admit
  new work. User callback invocation occurs outside backend/native locks.
- Native host unavailability is a supported state, not an internal invariant
  failure.
- Invalid ownership, duplicate internal registration, impossible generation, or
  callback after completed teardown is a contract violation and must not be
  silently treated as host unavailability.
- Registration/recovery work and pending native events are bounded per systray
  owner.
- No systray operation may require an ordinary Window to exist.

## Validation Plan

Before native backends are considered complete, add deterministic tests for:

- create/show/hide/destroy and repeated lifecycle;
- unavailable host followed by host appearance;
- host disappearance/reappearance while visibility remains requested;
- destroy racing activation/menu selection;
- menu ownership and selected callback dispatch;
- stale callback/native-registration rejection; and
- failure rollback without leaked native registration or callback authority.

Linux/FreeBSD should use an isolated D-Bus session plus a small fake
StatusNotifierWatcher/host so protocol/lifetime tests remain headless and do not
require X11 or Wayland authorization. Native desktop acceptance then verifies
actual KDE/GNOME/Xfce/etc. presentation separately.

Windows acceptance must include Explorer/taskbar restart recovery. macOS
acceptance must include actual menu-bar behavior and the verified AppKit
thread/run-loop contract.

## Deferred Until Concrete Demand

- XEmbed legacy tray fallback;
- desktop notifications/toasts;
- attention/blinking state;
- wheel/middle-click platform-specific activation reasons;
- tray geometry queries;
- dynamic rich DBusMenu widgets;
- multiple-icon shared-connection optimization; and
- a generic desktop-integration Provider framework.

These remain deferred because the current requirement is a reliable
QSystemTrayIcon/AppIndicator-like status icon and menu, not a general desktop
services subsystem.
