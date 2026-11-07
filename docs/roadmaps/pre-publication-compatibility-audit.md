# Pre-Publication Compatibility And Consistency Audit Roadmap

## Current Checkpoint

- Status: PPCA-01 through PPCA-06 are complete. The PPCA candidate source/ABI
  structure is frozen at that audit level; the later WCNA naming audit intentionally
  supersedes selected unreleased Widget names and C symbols without compatibility shims.
- Exact resume point: none inside PPCA or WCNA. The portfolio
  [Active Execution Order](README.md#active-execution-order) owns the current working
  set; the former TV-B and DGA-04 `Framework` return points are historical. Theme
  Review and Tab_View UI refinement remain explicitly deferred without acceptance.
  PPCA-B10 remains a bounded packaging/discovery decision to revisit before an actual
  installation/release workflow is published.
- PPCA-01 through PPCA-05 completed at source checkpoint `6d84209`; PPCA-06 then
  applied the approved source/ABI-breaking corrections under the pre-release policy
  because Guiyom has never been externally released and has no backward-compatibility
  obligation.
- Do not preserve aliases, tombstone APIs, legacy signatures, package placements, or
  library identities solely for compatibility. Preserve only behavior/contracts that
  remain part of the intended first public surface.
- The DGA-04 List View focus/key and Menus & Dialogs checkpoints were accepted on
  2026-09-07. Theme Review was later deferred without acceptance by operator decision;
  Framework was the DGA-04 return point at that checkpoint and has since closed.
  PPCA/WCNA do not close or weaken the deferred Theme gate.
- Post-freeze build maintenance on 2026-09-07 separates the exact 66-spec public Ada SDK
  allowlist from GPRbuild's required twelve-spec stand-alone-library support closure.
  The twelve support specs are implementation-only and mechanically checked as disjoint
  from the SDK. Debug/release test builds, demo build, static/shared C smoke, C ABI
  verification, external Ada shared-consumer smoke, and systray tests pass without the
  former `not in the interface set` GPRbuild warnings. An authorized FreeBSD 15.1
  `rake demo` recheck on 2026-09-07 confirms the warning block is absent on the native
  target as well. No source API or shared ABI is reopened by this maintenance.
- The later TV-A Tab_View ownership slice intentionally extends the audited public Ada
  source surface by exactly one supported spec, `Guiyom.Widget.Tab_View`. At that
  checkpoint `SDK_Interface_Sources` became 67 while the twelve-spec internal SAL
  support closure and exact 57-symbol C manifest remained unchanged. The later DLG-01
  slice adds only `Guiyom.Widget.Dialog`, bringing the current source allowlist to 68
  specs with the same SAL closure and C manifest. SDK/export generation and the external
  Ada shared consumer continue to derive from the current allowlist; these are direct
  pre-publication features, not compatibility aliases or a PPCA reopen.
- The later CLIP-A internal Clipboard slice adds exactly one implementation-only SAL
  support spec, `Guiyom.Protocol.Clipboard`, because `Guiyom.Display` and
  `Guiyom.Session` private representations depend on that protocol. The current SAL
  support closure is therefore thirteen specs. `SDK_Interface_Sources` remains 68 and
  the frozen C manifest is unchanged; Clipboard is not yet a supported public source
  API and this internal closure growth does not reopen PPCA compatibility policy.
- A later completed public naming audit deliberately
  revises the unreleased first-public candidate where naming evidence is stronger than
  the earlier freeze. It directly renames child-adoption, hit-test, Scroll geometry,
  layout weight/column, and C Radio Group construction vocabulary; normalizes public
  Widget formals; and removes two accidental Text_Field declarations. The exact C symbol
  manifest and all maintained consumers were updated in place, with no compatibility
  aliases. This is a pre-publication correction, not a compatibility layer.

## Objective

Audit Guiyom surfaces that become materially more expensive to change after public
release. The audit covers repository and install layout, Ada package hierarchy,
public/internal boundaries, OOP and Widget hierarchy, extension principles, API names
and signatures, Ada/C correspondence, and cross-surface consistency.

The audit shall prefer the smallest stable public contract. It shall not introduce
abstraction, compatibility machinery, aliases, registries, or versioning mechanisms
without a current requirement.

## Cross-Cutting Consistency Contract

Every audit phase applies these questions:

- Does the same concept use the same terminology, ownership rule, parameter ordering,
  lifecycle rule, and error convention across comparable APIs?
- Are distinct concepts kept visibly distinct rather than normalized only for naming
  symmetry?
- Does each exception to a common pattern have a semantic reason?
- Would a public consumer need repository knowledge or implementation knowledge to
  predict the API?
- Is the public contract smaller than, or equal to, the implementation surface required
  to support it?

Consistency includes behavior, not only spelling. Focus, selection, activation,
visibility, layout invalidation, observer registration, ownership transfer, callback
reentry, teardown, nullability, and failure behavior are reviewed where those concepts
appear on public surfaces.


## PPCA-01 Findings — Public-Surface Inventory

The current source tree contains 137 Ada package specs across production and optional
systray source. Only three top-level units are compiler-enforced private children
(`Guiyom.Boundary_Lifetime`, `Guiyom.Session.Window_Registry`, and
`Guiyom.Widget.Window_Impl`). Across all target variants, 134 package specs are
therefore directly nameable units when their source directories are available. The core
aggregate project has no `Library_Interface` allowlist, and the optional systray project
likewise exposes its source unit directly. There is currently no repository
install/uninstall task, so the first-release Ada installation surface has not yet been
frozen mechanically.

At the PPCA-01 checkpoint the C boundary was materially clearer: `include/guiyom.h`
was the declared public header, `tests/c-api/public-symbols.txt` the exact exported-symbol
manifest, and the then-separate C aggregate carried explicit interface roots.
PPCA-06D3 has since folded those roots into canonical `guiyom.gpr` while preserving the
header/manifest checks. Generated C metadata remains a build artifact, not a separately
promised install layout.

Current surfaces are classified for audit purposes as follows. This is a
compatibility-intent classification, not a claim that every currently nameable Ada unit
should remain public.

- **Application-facing contract candidates:** `Guiyom`; `Guiyom.Adapters`;
  `Guiyom.Actions`; `Guiyom.Menus` and `Guiyom.Menus.Snapshots`; `Guiyom.Theme` and the
  built-in theme preset; `Guiyom.Text_Input`; `Guiyom.Runtime`;
  `Guiyom.Default_Runtime`; the host-facing portion of `Guiyom.Session`;
  `Guiyom.Widget`, concrete Widget packages, layouts, menus, and toggles; and the
  optional `Guiyom.Systray` project. Advanced typography/font APIs remain candidate
  application/extension surfaces and are audited with their provider boundary rather
  than assumed stable by location alone.
- **Supported extension-contract candidates:** Provider identity and Provider
  interfaces, Rendering Profile and factories, backend-neutral Display, Graphics,
  Renderer, Font, Typography, image-resource, and text-layout roles required to supply
  independently owned Provider/backend implementations. This classification does not
  promote concrete backend helpers or authorize a plugin loader/registry/ABI.
- **Implementation-private intent despite current nameability:** low-level Skia and XCB
  binding units; C binding implementation units; lifecycle/registry, queue,
  reconciliation, present-slot, resource-pool, and similar implementation helpers that
  are not required by an application contract. Concrete backend implementation packages
  and protocol/render-command units require PPCA-02/03 dependency review before deciding
  whether they are supported extension surface or implementation-private.
- **Non-compatibility surfaces:** `demo/`, `tests/`, generated test units, build
  artifacts, and repository tooling. Their use in validation does not make them
  application APIs. `third-party/` remains outside this audit.

### PPCA-01 Classified Findings

**PPCA-A01 — Ada publication boundary is not mechanically delimited.** The core build
consumes a broad production source closure while almost all package specs are visible
units. Documentation distinguishes application, Provider, protocol, and implementation
responsibilities, but a future Ada SDK/install surface has no allowlist equivalent to
the C header/symbol manifest. Publishing the tree as-is would make accidental
dependencies on implementation packages easy and would make later package privatization
or relocation needlessly disruptive. PPCA-02 must define the smallest install/project
boundary before release; no compatibility shim should be added for units that were never
promised.

**PPCA-A02 — `Guiyom.Session` mixes host API and explicitly internal registry /
render-control operations in one visible package part.** The spec itself labels Window
Registry callbacks and widget-reclaim entry points internal, yet those operations are
directly callable by a normal `with Guiyom.Session`. This is a publication-boundary
defect, not a naming preference. PPCA-02/03 will determine the smallest
child-package/private-boundary split that preserves existing DCTR/LCBS/EBRA authority and
avoids a parallel owner.

PPCA-06C7 closes PPCA-A02 and the Session portion of PPCA-A04. `Guiyom.Session` now
exposes only host lifecycle, diagnostics, descriptor-style event-loop integration, and
caller user-data operations in its visible part. Window registry leases/callbacks,
Display access, command/render submission, deferred-render repair, event-queue mutation,
and Widget reclamation authority moved behind the repository-internal
`Guiyom.Session.Widget_Bridge`; cross-unit lease/callback representations live in
`Guiyom.Session_Internals`, which is explicitly classified as non-SDK implementation
support. The Session spec uses `private with` for implementation-only dependencies so
its visible dependency surface no longer advertises Display/Widget/protocol internals.
No new owner, registry, queue, or lifetime manager was introduced: the bridge forwards
to the same Session and Window_Registry authorities.

All production Widget/Window callers and white-box tests were migrated directly, with
no compatibility alias because Guiyom is unreleased. Warning-as-error `rake test-build`
and `rake demo-build`, detached `rake systray-test`, Theme boundary verification, C ABI
verification, and static/shared `rake c-smoke` pass. The restricted full runner reaches
89 suites, 497 executed cases, and 2,535/2,535 passing assertions; the 21 suite errors
remain only the known Sonbal XCB authorization boundary. PPCA-A02 is complete. PPCA-A04
remains open only for the non-Session application-visible protocol/control signatures
already identified in PPCA-02.

PPCA-06D1a removes the first remaining signature leak without adding another value
package. Native Window client limits and optional observed client size are now canonical
root `Guiyom` value types, alongside the existing logical `Size`/`Size_Policy` values.
`Guiyom.Widget.Window` accepts and returns those root types directly, so normal Window
size-control callers no longer need `Guiyom.Protocol.Window_Control`. The protocol keeps
only subtype/constant views of the same values while retaining revision, snapshot, and
commit authority; no duplicate state or conversion layer was introduced. The demo was
migrated to the application-facing names.

Warning-as-error `rake test-build` and `rake demo-build`, C ABI verification, and
static/shared `rake c-smoke` pass. The restricted full runner remains 89 suites, 497
executed cases, and 2,535/2,535 passing assertions with only the known 21 Sonbal XCB
authorization errors. PPCA-A04 remains open for Window popup/overlay authority and the
Event resize payload's direct Window-Control protocol dependency.

PPCA-06D1b removes popup/overlay publication authority from the application-facing
`Guiyom.Widget.Window` facade. Overlay identifiers, popup publication revisions/state,
the post-publication failure exception, raw overlay mutation, and conditional popup
retirement operations now belong to the repository-internal
`Guiyom.Widget.Window.Presentation` child. Combo_Box and menu controls call that child
explicitly while ordinary applications continue to use only their semantic control APIs.
The Presentation child owns no state of its own; it acquires the same Session registry
lease and forwards to the existing private Window implementation, preserving the current
popup ownership and reentrant teardown authority. Combo_Box keeps the dependency in its
private context because its retained publication revision is implementation state.

Warning-as-error `rake test-build` and `rake demo-build`, detached `rake systray-test`,
Theme boundary verification, C ABI verification, and static/shared `rake c-smoke` pass.
The restricted full runner remains 89 suites, 497 executed cases, and 2,535/2,535
passing assertions; the 21 suite errors remain only the known Sonbal XCB authorization
boundary. PPCA-A04 remains open only for the public `Guiyom.Events.Window_Resize_Event`
dependency on the Window-Control protocol.

PPCA-06D1c closes the remaining PPCA-A04 dependency without introducing an opaque
transport object, allocation, registry, or conversion layer. The canonical immutable
resize transport value and its size-control/observation revision scalar types now live in
the application-neutral `Guiyom` root as `Window_Surface_Observation`,
`Window_Size_Control_Revision`, and `Window_Surface_Observation_Sequence`.
`Guiyom.Events.Window_Resize_Event` embeds that root value directly and no longer `with`s
`Guiyom.Protocol.Window_Control`; Window-Control keeps subtype views and continues to own
validation, ordering, and LCBS commit semantics. Existing backend/event code therefore
keeps one value representation rather than copying between parallel payloads.

Warning-as-error `rake test-build` and `rake demo-build`, detached `rake systray-test`,
Theme boundary verification, C ABI verification, and static/shared `rake c-smoke` pass.
The restricted full runner remains 89 suites, 497 executed cases, and 2,535/2,535
passing assertions; the same 21 suite errors are the Sonbal XCB authorization boundary.
PPCA-A04 is complete.

PPCA-06D2 closes PPCA-A01 and PPCA-A05 at the package/source-contract boundary.
`guiyom.gpr` now owns one exact 66-spec `SDK_Interface_Sources` allowlist covering the
application-facing API plus the supported backend/provider/Widget extension contracts.
`rake verify-ada-sdk-interface` runs through `prepare-build` and rejects missing or
duplicate specs, private children, implementation/binding namespaces, and any normal
Guiyom dependency of an SDK spec that falls outside the allowlist. Implementation-only
private-context dependencies remain legal. The optional systray source boundary is also
checked and currently exposes exactly `Guiyom.Systray`.

The package split discovered while freezing that list is now explicit rather than
publishing transition internals. New backend-neutral `Guiyom.Window_Control` owns the
immutable Window-control values needed by `Display`, `Renderer`, `Commands`, `Snapshot`,
and backend-author contracts. `Guiyom.Protocol.Window_Control` keeps subtype views and
remains the implementation-only validation/LCBS transition authority. Widget lifecycle,
locking, initialization, popup-presentation, and wakeup dependencies that are used only
by private representations are now private context dependencies. Thus the allowlist does
not need to include `Guiyom.Protocol`, concrete Display/Skia packages, vendor bindings,
Session/Widget internals, or other incidental implementation units.

At the D2 checkpoint the allowlist was intentionally not yet assigned to aggregate GPR
`Interfaces`: a validation probe showed that doing so without C artifact roots could
omit callback implementation objects. PPCA-06D3 resolves that remaining packaging
choice rather than weakening the library.

PPCA-06D3 closes PPCA-A03 with one canonical artifact identity. `guiyom.gpr` now
combines `Guiyom_Objects` and `Guiyom_C_Runtime` into the same standalone `libguiyom`
for both Ada and C consumers; the duplicate `guiyom_c_library.gpr` project is removed.
The canonical GPR `Interfaces` consumes `SDK_Interface_Sources` plus only the non-Ada-SDK
artifact roots needed to keep the C ABI complete: `Guiyom.C`, the explicit C bootstrap
wrapper, and target callback adapters such as Linux/FreeBSD DRM. Static and shared
variants use separate aggregate/binder object directories but the same ordinary
`build/lib/<target>/<profile>/libguiyom.*` identity. C metadata and smoke executables
remain under `build/c-api`; no second C-only library is produced.

GPRbuild's standard SAL check later exposed one packaging-detail mismatch in D3:
the aggregate `Interfaces` set is build-visible and also has to contain the internal
binder/ALI support closure required by private representations and interface-unit
implementation closure.
The public 66-spec `SDK_Interface_Sources` remains unchanged. A separate exact
`SAL_Interface_Closure_Sources` list now contains thirteen implementation-only specs
reported/required by GPRbuild (`Wakeup`, Present/Resource support, Clipboard and other
Protocol/lifetime/locking support, and Window Presentation support). `rake verify-ada-sdk-interface` requires the two lists to
be disjoint and every SAL-support package to remain implementation-classified. Shared
symbol generation and the external Ada SDK consumer continue to use only the 66 public
SDK specs, so this removes the repeated GPRbuild closure warning without expanding the
supported first-release source or dynamic-export contract. PPCA-B10 must derive the
eventual public project/source installation from the 66-spec SDK allowlist, not from the
canonical build project's broader SAL `Interfaces` set.

The unified library keeps automatic Ada-library initialization disabled. Ada consumers
import `guiyom.gpr` and use binder coordination; C consumers call `guiyom_init` /
`guiyom_finalize`. Internal white-box tests no longer pretend to be a public child
consumer: `guiyom_tests.gpr` / `Guiyom_Tests` imports `Guiyom_Objects` directly so it can
exercise non-interface implementation units without duplicate standalone-library
objects. Linux/FreeBSD test-main linkage explicitly anchors the production DRM callback
object because that C-to-Ada edge has no Ada semantic dependency. This creates no
second installed library.

`rake verify-ada-sdk-interface` now also rejects a reintroduced duplicate C aggregate or
a canonical library that stops consuming the frozen SDK/interface roots. Warning-as-
error `rake test-build` and `rake demo-build`, detached `rake systray-test`, Theme
boundary verification, C ABI verification, static/shared `rake c-smoke`, and the
warning-as-error `rake c-host-build` fixture pass on Linux after the unification. The
restricted full runner remains 89 suites, 497 executed
cases, and 2,535/2,535 passing assertions; the same 21 suite errors are only the known
Sonbal XCB authorization boundary. PPCA-A01, PPCA-A03, PPCA-A04, and PPCA-A05 are
complete. System install/discovery paths remain PPCA-B10 rather than being invented
merely to close the identity defect.

PPCA-06D4 closes PPCA-A15 and PPCA-A16. On Linux/FreeBSD the canonical shared
library now uses GPR restricted-symbol policy with a build-generated allowlist. The Ada
portion is derived from the global `guiyom__*` definitions of the exact 66 SDK interface
objects for the current compiler, while the C portion is exactly the 57 names in
`tests/c-api/public-symbols.txt`. The Ada symbol spellings are toolchain-dependent
linkage required by Ada shared consumers; they are deliberately not checked in and are
not a compiler-independent ABI promise. The explicit allowlist reduced the Linux
candidate from 9,356 to 8,833 dynamic definitions: `guiyom__*` fell from 9,247 to 8,775,
the single-underscore C namespace fell from 62 to exactly 57/57 manifest symbols, the
four DRM callback exports plus `guiyom_E` became local, and measured `skia*` exports fell
from 52 to zero. `rake verify-c-api-abi` now rejects both missing and unexpected shared C
symbols and, on Linux/FreeBSD, compares the full dynamic table against the generated
Ada+C allowlist. ELF relocatable GPR builds require that explicit symbol file and fail
at project processing if it is omitted, preventing fallback to the broader automatic
restricted closure.

The first public ELF shared ABI major is frozen as `libguiyom.so.0`; GPRbuild emits that
versioned file plus the ordinary `libguiyom.so` linker-name symlink, and verification
requires `DT_SONAME` to be exactly `libguiyom.so.0`. A new `rake ada-shared-smoke`
constructs an externally-built GPR view with exactly the 66 SDK specs as its interface
set so GPRbuild cannot satisfy the consumer by copying Guiyom interface objects into the
executable. The smoke
requires `DT_NEEDED` on `libguiyom.so.0`, explicitly bootstraps the standalone library
through `guiyom_init`, calls an Ada SDK operation, finalizes, and exits successfully.
Static/shared C smoke, C host fixture build, warning-as-error test/demo builds, detached
systray tests, Theme boundary verification, and ABI verification pass. Debug and release
profiles both pass `verify-c-api-abi`, `c-smoke`, `ada-shared-smoke`, and warning-as-error
`test-build`. The release pass exposed and then removed two optimizer-only backend
warnings without suppressing diagnostics: Wayland now validates `Task_Data_Access`
before reading its Context, and XCB stores the watch callback as the typed
`Clair.Event_Loop.IO_Handler_Access` already required by Clair rather than converting a
`System.Address` back to an access value. The restricted full runner remains 89 suites /
497 cases / 2,535 assertions with all 2,535 assertions passing; its 21 suite errors are
exclusively the known Sonbal XCB authorization boundary. A rebuilt full Xvfb run reaches
88/89 suites, 608 cases, and 3,215/3,216 assertions; only the already-known
`Tests.Thread_Stress` native-size observation prerequisite fails there, while
`Tests.Display_Xcb`, `Tests.Session_Shutdown_Races`, and `Tests.Stress` pass. PPCA-06 and
the mandatory A-class correction set are complete. Remaining
B-class items are bounded future improvements and do not enlarge the frozen contract by
implication.

**PPCA-B01 — several foundational packages have mixed consumer and implementation roles
that need an explicit freeze decision.** `Guiyom` exposes synchronization and internal
capacity/resource constants alongside geometry and public value types; `Guiyom.Widget`
exposes application operations, subclass hooks, exact-LCBS lifetime primitives,
renderer-command helpers, and compatibility operations in one visible part. These are
not changed during inventory. PPCA-03/04 must decide which are real supported extension
contracts and which should move behind an internal boundary.

**PPCA-B02 — implementation-specific backend/protocol reachability is currently
ambiguous.** Concrete Display/Skia packages and protocol/render-command packages are
nameable through the source closure, while the architecture promises backend role
extensibility but not stability of every implementation helper. PPCA-02 must separate
the minimum backend-author contract from incidental implementation reachability.

The existing separate systray project, role-oriented Provider interfaces, three private
child packages, and exact C symbol manifest are positive boundary examples and should be
extended before inventing new compatibility machinery.

## PPCA-02 Findings — Layout And Package Hierarchy

The repository layout is generally responsibility-oriented rather than a literal
one-directory-per-Ada-child mirror. That is consistent with the repository policy:
`src/guiyom/providers`, `src/menus`, `src/typography`, platform-selected source
directories, and the separate optional systray project each have a concrete build
or dependency role. No evidence justifies reorganizing those directories merely
for visual namespace symmetry. File-name consistency also preserves the shared
object-output namespace: cross-language sources must not collapse to the same object
basename merely because their source extensions differ.

At the PPCA-02 checkpoint the publication boundary was less settled than the source
organization: the core aggregate and a separate C aggregate both produced a library
named `guiyom` in different build directories. PPCA-06D3 has since removed that duplicate
artifact; both languages now consume the canonical library under the ordinary
`build/lib/<target>/<profile>` identity. System installation discovery remains a separate
PPCA-B10 concern.

Several packages also demonstrate that nameability and supported extension status
are not the same thing. `Skia.*` binding units are implementation bindings compiled
into the core source closure. `Guiyom.Widget.Focus`, `Guiyom.Types`,
`Guiyom.Diagnostics.Session_Control`, `Guiyom.Display.Present_Slot`, and
`Guiyom.Display.Resource_Pool` have narrowly internal use despite visible package
declarations. Conversely, some low-level types cannot simply be hidden: external
Widget derivation currently depends on `Guiyom.Commands.Render_Batch`, and backend
roles depend on `Guiyom.Display`, Provider/factory contracts, events, and selected
protocol types. PPCA-03 therefore has to decide the supported extension model before
those units can be classified mechanically.

Application-visible signatures currently cross that intended boundary in concrete
places. `Guiyom.Events.Window_Resize_Event` embeds
`Guiyom.Protocol.Window_Control.Surface_Observation`; `Guiyom.Widget.Window` exposes
Window-Control size types and several popup/control-authority operations; and
`Guiyom.Session` exposes registry, command, display, render, and reclamation
operations alongside host lifecycle/event-loop operations. These dependencies mean
that an Ada install allowlist alone would not produce a coherent smaller application
API: visible signatures must first be separated according to actual responsibility.

### PPCA-02 Classified Findings

**PPCA-A03 — the Ada core and C SDK had an unresolved installed-library identity
collision.** At the audit checkpoint two independently built artifacts used the basename
`guiyom`, including distinct static archives. PPCA-06D3 resolves the defect by removing
the duplicate C aggregate and making the standalone `guiyom.gpr` artifact canonical for
both languages. There is now one `libguiyom` static/shared identity; C build tasks target
that same artifact rather than a parallel library.

**PPCA-A04 — intended internal package boundaries are crossed by application-visible
signatures.** The problem is broader than source-directory exposure. Session host
operations share a visible package part with registry/render internals, and
application event/window types directly mention protocol/control types. Hiding files
without changing those signatures would either fail to compile or force consumers to
depend on implementation contracts. Before release, the application-facing and
backend/extension-facing surfaces need a coherent split using existing owners and
child packages rather than a new parallel manager.

**PPCA-A05 — implementation bindings must not become accidental Ada SDK contracts.**
The core build directly compiles the root `Skia.*` binding namespace and other
backend-specific helpers. Project documentation treats Skia as one rendering
implementation, not as a separately supported public Ada Skia binding. The first
release packaging must therefore exclude such units from the promised Ada
compatibility surface unless a concrete supported consumer is explicitly identified.
No source move is required merely to achieve that exclusion.

**PPCA-B03 — the backend-author contract is presently wider and less explicit than
the Provider abstraction alone suggests.** A real external backend may need
backend-neutral `Display`, factory, channel/event, resource, renderer, and selected
protocol contracts. Those dependencies are legitimate if they are the smallest
complete backend extension surface, but incidental helper operations must not be
frozen with them. PPCA-03 will trace one concrete backend and one Widget extension
path to classify the exact OOP/primitive contract.

**PPCA-B04 — several root/foundational visible units mix public value types with
implementation facilities.** Examples include `Guiyom.Mutex` and capacity/resource
constants in `Guiyom`, exact-LCBS and renderer-command facilities in `Guiyom.Widget`,
and the public event queue in `Guiyom.Events`. They are not renamed or moved during
this read-only pass. PPCA-03/04 must distinguish required extension primitives from
implementation leakage before publication.

**PPCA-C01 — subsystem-oriented source directories do not need cosmetic
reorganization.** The current `providers`, `menus`, `typography`, target-specific
platform, and Widget subdirectories have clear build/responsibility ownership. A
literal directory mirror of every Ada child package would add churn without
changing the public namespace or compatibility contract.

**PPCA-C02 — GPR project naming was internally consistent with the documented rule at
the read-only checkpoint.** Independent projects used underscore names and public child
consumers used dotted names. PPCA-06D3 later gives the test project a concrete reason to
be independent: white-box tests must import `Guiyom_Objects` rather than the standalone
public library, so it is now `Guiyom_Tests` / `guiyom_tests.gpr`; `Guiyom.Demo` remains a
true dotted child consumer. This is an ownership distinction, not cosmetic renaming.

At PPCA-02 closure, the next stage was PPCA-03's audit of the OOP and Widget
hierarchies: external derivation and the primitive operations needed to preserve
lifecycle, locking, ownership, rendering, focus, and backend authority. That stage
is complete below.

## PPCA-03 Findings — OOP And Widget Hierarchy

The concrete Widget inheritance graph is intentionally shallow:

```text
Guiyom.Widget.Object
  -> Button_Base
       -> Button
       -> Combo_Box
       -> Menu_Item_View
       -> Toggle_Base
            -> Check_Box
            -> Radio_Button
            -> Switch
  -> Layout.Box
       -> Row
       -> Column
  -> Label / Image / Text_Field / List_View / Scroll_Viewport / Scroll_Bar
  -> Progress_Bar / Expander / Flow / Grid / Stack / Menu_Bar / Menu_View
```

`Window` is deliberately a generational facade rather than an application-visible
Widget subclass; its private implementation derives from `Widget.Object`. Scrolling
state is composed through `Widget.Scroll.Context`, virtualized data through
`List_Adapter`, and menu/action data through separate model objects. This avoids a
large multiple-inheritance capability tree.

The Provider side is also structurally sound in broad shape. Provider, factory, and
profile roles are limited interfaces, and concrete provider objects implement only
the role combinations they supply. `from_provider` resolves interface membership
without a process-global registry. Renderer and Typography Layout have explicit
abstract implementation boundaries, while common entry operations such as layout
setters and renderer batch execution already use class-wide NVI-style wrappers.

The audit nevertheless found several pre-publication OOP contract problems.

### PPCA-03 Classified Findings

**PPCA-A06 — `Widget.Object` exposes a much broader virtual surface than its NVI
contract intends.** `finalize`, `measure`, `arrange`, and `draw` correctly use
class-wide non-primitive entry points and dispatch to controlled hooks. In contrast,
`dispatch_event`, `add`, `invalidate`, `invalidate_layout`, `set_visible`,
`get_scales`, and many ordinary state/query operations are dispatching primitives.
Internal subclasses currently override some of them and manually chain to the parent:
`Button_Base` and `List_View` wrap `dispatch_event`, Grid overrides generic `add`, and
Window's private implementation overrides visibility/invalidation/scaling/event
operations. Tests can also derive from public concrete Widgets and override ordinary
invariant-bearing operations such as `invalidate_layout` and `get_scales`. A public
consumer can therefore replace behavior that owns tree topology, scheduling, listener
routing, or cached-boundary semantics instead of being limited to explicit extension
hooks. Before publication, invariant-bearing application entry points must be
separated from intentional polymorphic hooks. The correction should extend the
existing NVI pattern rather than introduce a second Widget manager or hierarchy.

PPCA-06C6 closes PPCA-A06 by making ordinary `Widget.Object` operations
non-virtual class-wide entrypoints while retaining only explicit semantic hooks as the
supported subclass surface. Tree mutation, listener dispatch, invalidation/layout
bubbling, visibility, scale lookup, control-command propagation, ordinary state access,
and related invariant-bearing operations can no longer be replaced by an application
derived type. `measure`, `arrange`, `draw`, and `finalize` continue the same NVI model.

The Window implementation no longer overrides those public entrypoints. It implements a
private `Root_Endpoint` role for native/session termination of visibility, paint/layout
invalidation, scale observation, and command routing; native Window event routing is an
explicit internal operation whose fallback enters the fixed Widget dispatcher.
`Button_Base` and `List_View` now express transient input behavior through explicit
`on_mouse_enter`, `on_mouse_leave`, and `on_input_reset` hooks instead of wrapping the
whole dispatcher. Grid generic attachment is rejected by a private structural preflight
hook before any old-parent detach, preserving reparent atomicity without making `add`
virtual.

Maintained fault/counting tests that previously derived Widgets only to replace
`invalidate`, `invalidate_layout`, or `get_scales` now use a test-only private root
endpoint probe. Two Combo_Box popup scenarios whose sole mechanism was overriding those
now-nonvirtual invariant operations were removed rather than preserving a production
extension seam for synthetic fault injection; semantic popup ownership/reentry coverage
remains. Warning-as-error `rake test-build` and `rake demo-build`, detached
`rake systray-test`, `rake verify-theme-boundaries`, `rake verify-c-api-abi`, and
static/shared `rake c-smoke` pass. The restricted full runner reaches 89 suites, 497
executed cases, and 2,535/2,535 passing assertions; all 21 errors are only the known
Sonbal XCB authorization boundary. `Tests.Combo_Box_Lifecycle`, `Tests.Ffi_Layout_Api`,
`Tests.Layout_Contract`, and `Tests.Scroll_Contract` pass. PPCA-A06 is complete.

**PPCA-A07 — invariant-owning model objects are unintentionally open for class-wide
substitution.** `Guiyom.Actions.Action`, `Guiyom.Menus.Menu_Model`, and
`Guiyom.Widget.Radio_Button.Group` are tagged private types with class-wide access
types, but none is documented as an application extension interface. The library
stores those class-wide references and makes dispatching calls through them. The
Action case is especially unsafe as an extension contract: retained snapshots call a
dispatching `retain`, while `release(Action_Access)` directly updates the base
reference count. A derived override can therefore make retain/release accounting
incoherent. Radio groups likewise dispatch `enforce_single_selection`, currently
used as a test injection seam, even though group exclusivity is an owned invariant.
Test fault injection is not sufficient reason to freeze these as public inheritance
points. Before release, these types need either non-polymorphic ownership semantics
or an explicitly justified extension protocol that cannot bypass lifetime/state
invariants.

PPCA-06C2a closes the Radio_Button Group portion. `Group` is now a non-tagged limited
private type with a specific `Group_Access`; public `Group.add` and dispatchable/public
`enforce_single_selection` are removed. The derived Group fault-injection seam was
removed from maintained tests rather than preserved as an extension promise. Group
selection owns a separate serialized authority, and same-task selection/group-change
reentry fails fast instead of self-deadlocking. Peer clearing uses the exact Toggle_Base
state mutation while that authority is held, avoiding cross-member lock nesting.

Membership changes are likewise serialized per button. A checked Radio_Button must be
cleared before moving to a different Group, so checked state cannot be silently carried
into another exclusivity domain; the lifecycle regression verifies rejection leaves both
group memberships unchanged and that an unchecked button can move normally.
Warning-as-error `rake test-build`, `rake verify-c-api-abi`, and static/shared
`rake c-smoke` pass. Local unit execution reaches 67/88 suites with 491 cases and
2,519/2,519 assertions passing; all 21 errors are the known Sonbal XCB authorization
boundary and `Tests.Radio_Button_Lifecycle` passes.

PPCA-06C2b closes the remaining PPCA-A07 work. `Actions.Action` and
`Menus.Menu_Model` are now non-tagged limited private types with specific access types,
so application code cannot substitute derived implementations for reference-count,
callback, item-storage, parent-chain, or destruction authority. `Action` lifetime and
state operations remain owned by `Guiyom.Actions`; Menu mutation and observation remain
owned by `Guiyom.Menus`. Maintained callers were converted from dispatch-capable
prefixed notation to explicit package operations, and `append_submenu` keeps only the
`aliased` receiver requirement needed to record its owning parent pointer. No alias or
compatibility wrapper was added because this surface has never been released.

Warning-as-error `rake test-build` and `rake demo-build` pass, detached-backend
`rake systray-test` passes, and `rake verify-c-api-abi` plus static/shared
`rake c-smoke` pass. The local full runner reaches 67/88 suites, 491 cases, and
2,519/2,519 passing assertions; all 21 errors are the known Sonbal XCB authorization
boundary. `Tests.Actions`, `Tests.Menu_Snapshots`, and `Tests.Menus` all pass.
PPCA-A07 is complete.

**PPCA-A08 — `Row` and `Column` type identity does not currently preserve its named
layout semantic.** Both are concrete subclasses of `Layout.Box`, but they inherit the
public `set_orientation` operation. Existing tests intentionally turn a `Row` into a
vertical box and back. A consumer therefore receives distinct public `Row` and
`Column` types whose defining orientation is only a constructor default, not a type
invariant. Before the hierarchy becomes a source contract, Guiyom must choose one
model: semantic Row/Column types with fixed orientation, or one orientation-configured
Box abstraction with Row/Column only as construction conveniences. The audit does not
choose the migration yet.

PPCA-06C4 chooses the semantic-type model. `Box.set_orientation` and the mutable
orientation field are removed; abstract `Box.get_orientation` is now the read-only
layout semantic supplied by concrete descendants. `Row` returns `Horizontal` and
`Column` returns `Vertical`, so their names can no longer diverge from runtime layout
behavior. No compatibility setter or alias is retained because this surface has never
been released. The remaining Box setters keep their existing invalidation/lifecycle
contract; orientation no longer creates invalidation work because it cannot mutate.

Deterministic `Tests.Layout_Contract` coverage now verifies the two fixed orientation
semantics, and obsolete orientation-mutation invalidation cases were removed.
Warning-as-error `rake test-build`, `rake demo-build`, `rake verify-c-api-abi`, and
static/shared `rake c-smoke` pass. The restricted full runner reaches 89 suites, 496
cases, and 2,533/2,533 passing assertions; all 21 errors remain only the known Sonbal
XCB authorization boundary. PPCA-A08 is complete.

**PPCA-A09 — `Radio_Button` inherited a public state mutator that bypassed the
derived selection invariant.** At the audit checkpoint `Toggle_Base.set_checked(True)`
committed the checked state without consulting a Radio_Button group, while
`Radio_Button.on_clicked` repaired exclusivity only after activation. Directly checking
two members could therefore create more than one selected member.

PPCA-06C1 resolves the substitutability defect. `Radio_Button` now overrides
`set_checked`; selecting a grouped radio clears peer selections before publishing the
new checked state, while explicit clearing remains allowed and selects no peer.
`on_clicked` delegates to that same state path instead of maintaining a second group
selection implementation. Calls dispatched through `Toggle_Base` therefore retain
Radio_Button semantics, including the C `guiyom_widget_toggle_set_checked` boundary.
The existing retained Group snapshot handoff remains in the centralized selection path
so managed Group lifetime survives callback-visible/reentrant work.

`Tests.Radio_Button_Lifecycle` now verifies direct selection, C Toggle_Base dispatch,
explicit clearing, activation idempotence, managed membership lifetime, and the existing
reentrant Group-snapshot lifetime case. Warning-as-error `rake test-build` passes. Local
unit execution reaches 67/88 suites with 492 cases and 2,518/2,518 assertions passing;
all 21 errors remain the known Sonbal XCB authorization boundary and the Radio_Button
suite passes. PPCA-A09's direct-state bypass is complete. Group-wide extension and
concurrency authority are reviewed next under PPCA-A07 rather than being hidden inside
this state-path correction.

**PPCA-A10 — the external Display subclass contract contains a manual parent-chaining
shutdown invariant.** `Display.Context.shutdown` owns common resource-pool
finalization, while every current concrete backend overrides `shutdown` and is
responsible for explicitly invoking the parent implementation after native cleanup.
Because external backend derivation is a supported future-facing role, omitting that
manual call would silently skip common resource teardown. Before publication of the
backend-author surface, common teardown authority should be non-bypassable, with
backend-specific shutdown expressed as an explicit hook/phase. The exact ordering and
retry semantics must preserve the current DCTR/EBRA failure model and are deferred to the
approved correction phase.

PPCA-06C5 removes that manual parent-chaining contract rather than preserving an
unreleased compatibility shape. `Display.startup` and `Display.shutdown` are now
non-overridable class-wide framework entrypoints. Backend implementations provide only
`startup_backend` / `shutdown_backend` hooks plus an optional `complete_shutdown` hook;
the framework owns common Resource-Pool finalization and publishes backend completion
only after that common phase succeeds. A base `common_shutdown_completed` epoch bit is
set only after successful pool finalization, making repeated shutdown idempotent while
leaving a failed common phase retryable. Framework startup reopens that common-teardown
epoch before invoking the backend hook, so repeated startup/shutdown and startup-failure
cleanup cannot inherit a completed prior epoch.

Windows retains its required backend-thread affinity without restoring parent chaining:
its backend task invokes the private idempotent `finalize_common_shutdown` phase before
accepting the stop rendezvous, and the outer non-overridable shutdown wrapper observes
that completion rather than running the phase twice. Wayland, which previously could
finish backend teardown without ever invoking the common parent shutdown, now necessarily
passes through the same common phase. Android, Cocoa, DRM, XCB, Windows, Wayland, the
reference backend, and test-only Display subclasses were migrated directly to the new
hook contract; no alias or compatibility wrapper was retained.

`Tests.Display_Resource_Pool` now includes a backend hook that deliberately performs no
common chaining and verifies that framework shutdown still destroys the common resource
exactly once, that repeated shutdown does not repeat completed teardown, and that a new
startup epoch reopens common teardown. Warning-as-error `rake test-build` and
`rake demo-build`, detached `rake systray-test`, `rake verify-c-api-abi`, and static/shared
`rake c-smoke` pass. The restricted full runner reaches 89 suites, 497 cases, and
2,536/2,536 passing assertions; all 21 errors remain only the known Sonbal XCB
authorization boundary. The local toolchain has no Windows cross compiler, so the
Windows body change is source-reviewed here but is not claimed as a current native or
cross-target Windows compile. PPCA-A10 is complete.

**PPCA-B05 — concrete Widget derivation intent is inconsistent and should be made
explicit.** `List_View` and `Combo_Box` deliberately expose class-wide `initialize`
operations and are actually derived in maintained tests/internal implementations.
Many other concrete Widgets expose class-wide access types but only constructors for
the exact base object; several legacy leaves instead expose specific access types.
This does not establish a coherent rule for which leaf Widgets applications may
subclass. PPCA-04/05 should define a small supported extension set: abstract shared
bases and any concrete type with an intentional reusable initialization/semantic
hook contract. Language-level derivability of other tagged private types need not be
promoted into a compatibility promise.

**PPCA-B06 — several owner/facade types are tagged mainly for object-style API use,
without a polymorphic role.** Examples include Session/Systray contexts and the
Window facade; Scroll is tagged necessarily through `Limited_Controlled`. Taggedness
alone should not imply that arbitrary application derivation is a supported
extension point. The publication contract should distinguish "tagged for prefixed
notation/finalization" from "supported subclass interface" rather than removing tags
solely for stylistic purity.

**PPCA-C03 — the existing shared Widget bases are justified; no new generic Control,
Selectable, Scrollable, or Container base is needed.** `Button_Base` owns common
activation/pressed/hovered/key behavior, `Toggle_Base` owns checked/toggled behavior,
and `Layout.Box` owns common linear-layout mechanics. Other capabilities are more
accurately represented by composition or local policy.

**PPCA-C04 — Expander, scrolling, virtualization, and menu presentation use
composition where inheritance would blur ownership.** Expander cannot reuse
`Button_Base` unchanged because only its header is the activation region while its
content remains independently interactive. Scroll contexts, adapter lifetimes, and
menu models similarly have owners independent of Widget identity. Keep those
composition boundaries.

**PPCA-C05 — Provider/factory multiple-interface composition is an appropriate
extension mechanism.** Concrete display/graphics/text providers implement the role
interfaces they actually supply, and Runtime/Rendering Profile compose those owners.
No registry, service locator, or additional abstract base is justified by this audit.

PPCA-03 and the subsequent PPCA-04 vocabulary/signature audit are complete. PPCA-04
records operation verbs, parameter names/order, access/nullability forms,
creation/destruction conventions, error channels, Ada/C correspondence, and
behavioral consistency against these hierarchy decisions.

## PPCA-04 Findings — API Naming, Signatures, And Behavioral Consistency

The strongest existing API patterns are coherent and should be treated as the
canonical vocabulary rather than replaced wholesale:

- `create`/`destroy` for heap-owned object identity;
- `initialize`/`finalize` for caller-owned storage or explicit owner/context state;
- `retain`/`release` for shared strong references and short-lived lifetime holds;
- `shutdown` for closing new admission before final resource release;
- `set_*` for committed logical state and `request_*` for asynchronous/native work;
- `is_*`/`has_*` for Boolean observation;
- `capture_*` or `Snapshot` when an owned/coherent observation is materially different
  from a borrowed live object;
- explicit `*_retained` or `retain_*` names when a returned reference transfers a
  lifetime obligation.

The audit should preserve semantic differences even when spelling differs by language.
For example, C `ref`/`unref` for reference-counted opaque handles is conventional and
maps cleanly to Ada `retain`/`release`; forcing identical words would not improve the
contract. Likewise Runtime `shutdown` and `finalize` intentionally describe different
state transitions and should remain distinct.

### PPCA-04 Classified Findings

**PPCA-A11 — menu presentation currently violates the library's own retained-snapshot
lifetime contract.** `Menu_View.create` copies `Menu_Model.get_items` and stores raw
borrowed Action pointers in Widget listener `user_data`; `Menu_Bar.create` similarly
stores borrowed Submenu pointers; and `Context_Menu.attach` stores a raw Menu_Model
pointer in a listener while discarding the listener id and exposing no detach or
lifetime token. Destroying the Menu tree or releasing its Actions while one of those
presentation objects remains live can therefore leave stale callback pointers. The
same repository already contains the correct semantic boundary:
`Guiyom.Menus.Snapshots.Snapshot` owns retained Action references, and `Guiyom.Systray`
uses it when publishing a menu. Before release, Widget menu presentation must use a
bounded owned lifetime handoff or an equally explicit attach/detach contract; it must
not rely on undocumented application lifetime ordering.

PPCA-06C3 resolves this lifetime defect through the existing retained-snapshot
boundary rather than adding a second menu owner. `Menu_View` and `Menu_Bar` now capture
and own immutable `Menus.Snapshots.Snapshot` state; listener `user_data` contains only
immutable snapshot positions, never borrowed Action or Menu_Model pointers. A Menu item
retains its Action from the owning snapshot before hiding a popup, so Window retirement
may destroy the popup and release its snapshot before the callback executes.
`Menus.Snapshots.copy` provides an exception-safe independent retained copy used when a
Menu_Bar or Context_Menu constructs a popup from an existing capture.

`Context_Menu.attach` is now an explicit caller-owned `Attachment` contract. The
attachment retains the target Widget, records the listener id, and owns its Menu
snapshot; the source Menu tree may therefore be destroyed immediately after attach.
`detach` removes the listener, releases the target retain, clears retained Actions, and
is idempotent. The caller serializes detach with dispatch on the same target and must
detach before reclaiming Attachment storage, avoiding a new manager/task/lifetime
layer. The demo owns one Attachment and detaches it during cleanup.

Deterministic `Tests.Menu_Presentation_Lifetime` coverage destroys source Menu trees
before exercising Menu_View item dispatch, Menu_Bar popup reconstruction, and Context
Menu listener routing; it also verifies copied-snapshot lifetime, logical target destroy
while an attachment retains storage, and idempotent detach. Warning-as-error
`rake test-build` and `rake demo-build`, detached `rake systray-test`,
`rake verify-c-api-abi`, and static/shared `rake c-smoke` pass. The local full runner
reaches 89 suites, 495 cases, and 2,532/2,532 passing assertions; the remaining 21
errors are only the known Sonbal XCB authorization boundary. PPCA-A11 is complete.

**PPCA-A12 — Scroll used `max_value` for a value that was not the maximum legal scroll
offset.** `Scroll.Snapshot` correctly called the field `content_extent`, while the
audited `set_geometry(page_size, max_value)` stored `max_value` directly as that content
extent and `get_max_value` returned it. The legal maximum offset is instead
`content_extent - page_size` after normalization. The recent demo midpoint defect was
a concrete example of how this vocabulary invited incorrect reasoning. Before
publication, the public Scroll geometry vocabulary needed to consistently use
`content_extent`; a maximum-offset query, if needed, needed to be named and derived as
such rather than overloading `max_value`.

PPCA-06B1 resolves this finding. `set_geometry` now takes `content_extent`;
`get_content_extent` reports the stored content extent; and `get_max_offset` derives the
clamped legal offset. The demo scroll-to-end path and List_View extreme-wheel regression
use `get_max_offset` directly instead of treating content size as a maximum. The two
public `set_value` formals were also normalized from `val` to `value` while this
unreleased surface was being edited, advancing PPCA-B07 without adding an alias.
Warning-as-error `rake test-build` and `rake demo-build` pass. Local unit execution
reaches 67/88 suites with 2,510/2,510 assertions passing; all 21 errors are the known
Sonbal XCB authorization boundary, and `Tests.Scroll_Contract` passes with explicit
content-extent/max-offset assertions. PPCA-A12 is complete.

**PPCA-A13 — C child-ownership transfer was inconsistent and could become ambiguous
on post-transfer failure.** At the audit checkpoint `guiyom_window_add` returned
`guiyom_status_t` plus a required `ownership_transferred_out`, while
`guiyom_widget_add(parent, child)` and Expander `set_content` were `void` even though
their Ada operations could commit structural adoption before a later invalidation or
cleanup step failed.

PPCA-06B3 resolves the C contract without compatibility overloads.
`guiyom_widget_add` and `guiyom_widget_expander_set_content` now return
`guiyom_status_t` and require `ownership_transferred_out`. The output is cleared before
validation, becomes true once caller ownership has structurally transferred, and stays
true across a later failure; callers must not destroy a child once that bit is true.
Both boundaries pin the involved live Widgets while validating and while observing
post-failure ownership, and an uncertain post-failure observation reports transfer
conservatively rather than risk double destruction. C adoption requires a live,
unattached child and caller serialization of structural ownership mutation. Expander
null content remains an explicit clear operation and transfers no new child ownership.

Deterministic FFI regression injects a failure after Widget adoption and another after
Expander content adoption, proving failure status plus `ownership_transferred_out =
true`; it also covers pre-validation output clearing, successful Expander adoption, and
null-content clearing. Warning-as-error `rake test-build`, `rake verify-c-api-abi`, and
static/shared `rake c-smoke` pass. Local unit execution reaches 67/88 suites with 491
cases and 2,513/2,513 assertions passing; all 21 errors are the known Sonbal XCB
authorization boundary and `Tests.Ffi_Layout_Api` passes. PPCA-A13 is complete.

**PPCA-A14 — unreleased compatibility-only entry points are candidates for removal
rather than first-release freezing.** The audited tree contained `Actions.destroy` as
a compatibility alias for `release`, fail-fast legacy `Widget.lock`/`unlock`, the
compatibility `Widget.to_physical` conversion despite the typed/rounding-explicit root
conversions, compatibility `Display_Factory.destroy_instance` wrappers around the
prepared release protocol, and the no-op C `guiyom_run` tombstone. Repository usage is
limited to compatibility tests or wrapper implementations rather than production
callers. If no supported out-of-repository consumer requires them, publishing these
names would create permanent surface without functionality. This finding does **not**
apply mechanically to representation tombstones whose numeric identity is part of an
approved C ABI; those are reviewed separately in PPCA-05.

PPCA-06A1 removed the unreleased `Actions.destroy` alias, raw `Widget.lock`/`unlock`
stubs and their rejection-only regression, the unused `Widget.to_physical` wrapper, and
the no-op C `guiyom_run` symbol/header/manifest/smoke surface. Maintained Action callers
now use `release`; C application hosting remains only the explicit Context API. Linux
warning-as-error `rake test-build`, `rake verify-c-api-abi`, and static/shared
`rake c-smoke` pass.

PPCA-06A2 removed both compatibility `Display_Factory.destroy_instance` wrappers.
Maintained provider tests now drive the explicit `prepare_instance_release` -> durable
diagnostic handoff -> `release_instance_storage` protocol, and EBRA source mapping names
the same two-phase ownership boundary. Warning-as-error `rake test-build` passes. A
local full unit-test execution reaches 67/88 suites with 2,508/2,508 assertions passing;
all 21 errors are the known Sonbal XCB authorization boundary. The directly affected
`Tests.Backend_Neutral_Contracts`, `Tests.Display_Drm_Provider`,
`Tests.Display_Wayland_Provider`, and `Tests.Display_Xcb_Provider` suites all pass.
PPCA-A14 is complete; no compatibility-only entry point identified by that finding
remains in production source.

**PPCA-B07 — Ada public formal-parameter names are not yet uniformly publication
quality.** Ada named association makes formal names part of practical source
compatibility. Comparable public operations mix `txt` and `text`, `val` and `value`,
`col` and `column`, and `btn` and `button`. Event-hook `ev` and implementation-local
abbreviations are not a concern by themselves; the correction target is application-
facing parameters where the long form is already the dominant vocabulary. Normalize
these before source freeze only where semantics are unchanged and the resulting name
matches the surrounding API.

The later WCNA completes the Widget-catalog portion of this finding: text-bearing public
formals use `text`, Grid uses `column` / `column_span`, Radio_Button uses `group`, and
Scroll geometry uses semantic `offset` / `viewport_extent` names rather than carrying
forward the intermediate `value` vocabulary. Broader non-Widget formal-name cleanup is
not implied by that bounded audit.

**PPCA-B08 — Widget-specific destruction convenience is inconsistent.** Generic
`Guiyom.Widget.destroy` is the lifecycle authority, but only Button, Combo_Box, and
List_View publish package-specific `destroy` overloads that accept their concrete
access types. Most other create-returning Widget packages do not. This is not a
lifecycle defect, but it makes caller cleanup style depend on which Widget was
constructed and intersects PPCA-B05's inconsistent class-wide access policy. The
approved correction should choose one rule rather than proliferating per-Widget
wrappers piecemeal.

**PPCA-B09 — borrowed-access getters need one explicit documentation rule.** Runtime,
Session, Widget, Scroll_Viewport, and backend/provider packages expose several `get_*`
operations returning access values. Some names encode retention explicitly (for
example `get_parent_retained`), while others rely on surrounding architecture text to
establish that the result is borrowed. The names need not all become `borrow_*`, but
every public access-returning getter should state whether the caller owns, retains, or
merely observes the returned reference. This is especially important for the future
backend-author surface.

**PPCA-C06 — `set_spacing` is already the consistent public layout term.** Box, Flow,
Grid, demo code, and the C layout API all use `spacing`. Architecture documentation may
use "gap" as a layout concept, but renaming a coherent API solely to mirror prose would
create churn without reducing ambiguity.

**PPCA-C07 — immediate setters and queued requests are already usefully distinct.**
Names such as `set_visible`, `set_size_policy`, and `set_selected_index` describe
logical state mutation, while `request_client_size`, `request_active_focus`, and
`request_visual_update` describe work whose native/execution completion is not the
call's return boundary. Preserve this distinction.

**PPCA-C08 — different C destruction signatures are justified where semantics really
differ.** Context and Window destruction are status-returning, retryable owner
transitions and therefore take pointer-to-pointer slots that remain non-null on
failure and are cleared on success. Immediate Widget destruction and final
`ref`/`unref` operations have different contracts; they need not be changed merely to
make all C functions visually identical. The ownership-transfer issue in PPCA-A13 is
separate.

PPCA-04 and the subsequent PPCA-05 publication-policy stage are complete. PPCA-05
records which names, signatures, project/library identities, install paths, extension
hooks, and C representation details belong to the first public compatibility
contract. That policy must keep accidental implementation reachability outside the
freeze and must not invent compatibility shims before the first release.

## PPCA-05 Findings — First-Publication Compatibility Contract

The first public release should freeze the smallest supported surface, not every unit
or symbol that happens to be reachable from the build. The following contract is the
recommended publication baseline.

### Ada source compatibility

Ada compatibility is a **source contract**, not a promise of compiler-independent
binary compatibility. Covered surfaces are the explicitly installed/allowlisted
application packages plus the separately identified extension packages and their
visible declarations. For those units, package names, public type names, public
operation names, formal parameter names/order/modes/defaults, generic formal parts,
exception/failure semantics, ownership rules, and supported primitive override hooks
are source-compatibility commitments.

Private parts, package bodies, representation choices not explicitly documented for
foreign ABI use, test/demo/tool units, generated units, concrete implementation
bindings, and non-installed internal child units are not compatibility commitments.
Language-level derivability of a tagged type is not itself a supported subclass
contract; only the extension points explicitly included in the publication surface are.

The Ada project/library name and installed public-spec layout are part of the source
SDK contract once released. PPCA-A01/A03/A04 must therefore be resolved before that
layout is frozen.

### C source and ABI compatibility

The C contract is `include/guiyom.h` plus the exact approved exported-symbol set. ABI
commitments include exported symbol names, calling conventions, opaque-handle pointer
shape, callback signatures, fixed-width status/listener identifiers, explicit numeric
constants, and the layout/alignment of public non-opaque structs such as
`guiyom_size_policy_t`. Opaque object layout and Ada implementation symbols are not
part of the C ABI.

The shared-library ABI needs a versioned binary identity appropriate to each platform
(ELF SONAME on ELF targets and the corresponding platform mechanism elsewhere). The
unversioned build filename may remain a development artifact; the installed public
identity must make incompatible ABI generations distinguishable.

After the first release, adding a new independent symbol or package declaration may be
backward compatible when it does not change existing overload resolution or semantics.
Removing or renaming covered declarations, changing Ada formal names used by named
association, changing C signatures/numeric ABI values/struct layout, or changing an
installed library identity is a compatibility break and requires the project's chosen
major-compatibility transition. This audit does not add a speculative shim/version
framework before such a transition is needed.

### Install and extension boundaries

`third-party/`, implementation Skia/XCB bindings, repository tests, demo helpers,
protocol/model-checking sources, and build output paths are not installed API. Provider
and backend extension packages are covered only to the extent required by one explicit
supported provider/backend authoring path; implementation helpers are excluded even if
currently nameable from the source tree.

The existing C symbol manifest and the eventual Ada interface/install allowlist should
be the mechanical freeze points. Documentation is explanatory evidence, not a
substitute for those build-time boundaries.

### PPCA-05 Classified Findings

**PPCA-A15 — the shared C library exports hundreds of implementation symbols beyond
the public manifest.** At the PPCA-05 audit checkpoint the Linux shared artifact
exported 419 global dynamic symbols, including 372 names beginning with `guiyom_`, while
the then-current public manifest contained 58 symbols. PPCA-06A later removed one
unreleased public symbol; PPCA-A15 must remeasure the final candidate surface before
closure. The ABI verifier checks that expected public symbols are present
but does not reject additional exports. Many extras are GNAT/Ada package symbols and
internal C/test seams. Documentation says those symbols are not public merely because
they are present, but dynamic visibility still lets consumers bind to them and creates
an unnecessary collision/interposition surface. Before publication, the shared SDK
must keep the C ABI namespace exact, retain only the compiler-generated Ada linkage
required by the frozen Ada SDK interface set, hide
implementation/backend symbols outside that closure, and make verification reject
accidental public-prefix or full-table exports rather than only missing names.

**PPCA-A16 — the current shared C artifact has no versioned shared-library identity.**
`readelf -d` on the built Linux `libguiyom.so` reports no `DT_SONAME`. Once applications
link against a public shared ABI, an unversioned identity makes incompatible future
releases difficult to distinguish safely. The first release needs a deliberate ABI
major identity; the exact filename/version value is a packaging decision for PPCA-06,
not a reason to add a general version manager.

PPCA-06D4 resolves PPCA-A15 and PPCA-A16. The Linux/FreeBSD shared export
boundary is mechanically generated from the frozen 66-spec Ada SDK interface set plus
the exact 57-symbol C manifest, and full dynamic-table verification rejects leakage from
Skia, internal callback bridges, and non-SDK implementation objects. Ada symbols retained
for shared-library use are compiler/toolchain linkage only, not part of the stable C ABI.
The first public shared ABI identity is `libguiyom.so.0`, with matching ELF `DT_SONAME`
and an unversioned linker-name symlink. A real externally-built Ada SDK consumer links
with `DT_NEEDED=libguiyom.so.0` and runs successfully through explicit
`guiyom_init`/`guiyom_finalize` bootstrap.

**PPCA-A17 — C event numeric identity was intended to be stable but was expressed by
implicit enum ordinals.** The audited `guiyom_event_type_t` kept an inert
`Sync_Barrier` slot solely to preserve old numbering while most constants still relied
on declaration order. Before ABI freeze, published event identity needed an explicit
fixed representation and regression coverage rather than an order-sensitive enum.

PPCA-06B2 resolves the finding under the no-backward-compatibility pre-release policy.
`guiyom_event_type_t` is now a fixed signed 32-bit ABI value and every published event
constant has an explicit `INT32_C` identity. The inert `Sync_Barrier` event was removed
instead of freezing an unreleased tombstone; `Input_Reset`, `Recovery_Tick`, and
`System_Error` now occupy 18, 19, and 20. `Guiyom.C` mirrors those fixed-width values
and explicitly decodes each C identity to the Ada event kind, so future internal Ada
enum reordering cannot silently change the C contract. C11 smoke `_Static_assert`s
verify the type width and every numeric value. Warning-as-error `rake test-build`,
`rake verify-c-api-abi`, and static/shared `rake c-smoke` pass. Local unit execution
reaches 67/88 suites with 2,508/2,508 assertions passing; all 21 errors are the known
Sonbal XCB authorization boundary, while `Tests.C_Host_Context`, `Tests.Listener`,
`Tests.Key_Input_Contract`, and `Tests.Protocol_Events` pass. PPCA-A17 is complete.

**PPCA-B10 — installation discovery metadata is not yet a compatibility contract.**
The repository currently builds artifacts and generated C link metadata but has no
install/uninstall target or frozen system install layout. The first release should
choose the minimal conventional header/library/Ada-project discovery layout required by
actual consumers. Do not promise build-tree paths or introduce multiple packaging
formats merely for completeness.

The 2026-09-11 CLIP-E audit adds one concrete acceptance constraint to that deferred work.
An experimental build-tree shared-consumer import of `Guiyom.Clipboard` showed that a
consumer compiling the public child spec from source also needs the compiler support
closure of its public `Guiyom.Session` dependency, including private Guiyom support specs
and the separately supplied Clair dependency. The experiment was reverted rather than
publishing those implementation namespaces. PPCA-B10 must therefore distinguish supported
`SDK_Interface_Sources` from any installed compiler-support source/ALI/dependency closure;
the latter may be required for compilation but must not silently become supported API.

**PPCA-C09 — the public C status and Size_Policy representations are already good ABI
patterns.** Status values use fixed signed-32-bit constants; size-policy tags and extent
fields use fixed-width types with a reserved field and zero-initialization contract.
Keep this explicit representation style for future C values that cross the ABI.

**PPCA-C10 — a single `guiyom.h` public header is sufficient for the present C
surface.** Splitting it into a hierarchy before a concrete size/ownership reason exists
would create install-path churn without improving compatibility. Internal native
callback declarations remain outside that header.

PPCA-05 completed the read-only audit; PPCA-06 subsequently completed the mandatory
A-class corrections and recorded validation above under the pre-release policy.
Guiyom has never been externally published, so backward compatibility is not a
constraint. The correction phase required full warning-as-error, C ABI, C
static/shared smoke, relevant deterministic suites, available cross-target
validation, and deferred native review before declaring the first-public surface
stable. Remaining B-class decisions and independent native gates retain their
explicit scope; they do not reactivate the completed audit.

## Compatibility Classes

Findings are classified by change cost after publication:

- **A — pre-publication correction**: a public layout, namespace, hierarchy, ownership,
  signature, or semantic contract is misleading, internally inconsistent, or likely to
  require a source/ABI-breaking correction after release.
- **B — bounded improvement candidate**: the current contract is viable, but a concrete
  consistency or maintainability improvement exists. Change only when migration cost and
  consumer impact justify it.
- **C — no change**: the difference is stylistic, intentional, implementation-private,
  or lacks evidence of consumer harm. Record only when needed to explain why no
  correction is required.

## Scope

### Repository And Install Layout

Review `src/`, public headers, project files, installed artifacts, demo/test/tool
boundaries, and file-placement rules. Verify that directory placement follows the
logical Ada package hierarchy and that public installation surfaces do not expose
accidental implementation structure.

### Ada Package Hierarchy

Review package ownership, child-package depth, naming, public/private child boundaries,
dependency direction, and whether package placement communicates the long-term contract
accurately.

### OOP And Extension Model

Review tagged types, abstract bases, class-wide operations, primitive operations, NVI
boundaries, extension points, inheritance-versus-composition decisions, and derived-type
authority over lifecycle/locking/ownership invariants.

The audit does not assume that more inheritance, fewer packages, interfaces, or
composition are preferable. Each mechanism must have a current semantic role.

### Widget Hierarchy

Review `Widget.Object` and concrete/abstract descendants for semantic `is-a`
relationships, duplicated authority, policy inherited where embedding context should
decide it, and capabilities such as focus, activation, selection, scrolling, popup
ownership, child ownership, input routing, and rendering state.

### Public API Names And Signatures

Review operation names, parameter names/order/types/modes/defaults, Boolean flags,
nullability, callback/user-data conventions, unit-bearing types, creation/destruction
verbs, request-versus-immediate semantics, snapshot-versus-live semantics, and
ownership-transfer visibility.

### Ada And C Surface Correspondence

Review whether the C API preserves Ada semantics for ownership, lifetime, nullability,
coordinates, enum meaning, failure reporting, callback lifetime, naming, and parameter
order without leaking Ada-only implementation details.

### Publication Compatibility Policy

Classify which package names, specs, project/library names, headers, symbols, enum
representations, and installation paths are intended compatibility contracts.
Internal/test/demo/tool surfaces remain outside compatibility guarantees unless
explicitly promoted.

## Audit Phases

### PPCA-01. Public-Surface Inventory

Build a bounded inventory of candidate public Ada units, public C headers/symbol groups,
library/project names, installation paths, and intended extension points. Classify each
as public contract, supported extension surface, implementation-private, test-only,
demo-only, or tool-only.

Completion criteria:

- every externally consumable surface has one classification;
- accidental exports or ambiguous boundaries are identified;
- the inventory does not duplicate full source listings.

### PPCA-02. Layout And Package Hierarchy Audit

Compare repository/install placement with Ada namespace ownership and architecture
package boundaries. Identify unstable or misleading hierarchy before publication.

Completion criteria:

- directory/package mapping exceptions are justified or classified;
- public versus internal package boundaries are explicit;
- no proposed move is based only on aesthetic directory symmetry.

### PPCA-03. OOP And Widget Hierarchy Audit

Review inheritance, composition, primitive dispatch, lifecycle NVI boundaries, extension
authority, and Widget capability placement.

Completion criteria:

- each abstract/intermediate Widget base has a semantic role;
- external subclassing intent is explicit for candidate public tagged types;
- derived types cannot silently bypass required lifecycle/ownership/locking authority;
- inheritance/composition findings are classified A/B/C.

### PPCA-04. API Naming, Signature, And Behavioral Consistency Audit

Review Ada public operations and corresponding C entry points for naming, parameter
design, type strength, nullability, error behavior, lifecycle verbs, and cross-package
consistency.

Completion criteria:

- repeated API concepts have a documented canonical vocabulary;
- inconsistent signatures with material consumer impact are classified;
- purely stylistic rename proposals are rejected.

### PPCA-05. Publication Compatibility Contract

Define the minimum source/ABI/install compatibility surface intended for the first
public release. Do not create compatibility shims merely because a surface exists today.

Completion criteria:

- compatibility-covered and non-covered surfaces are distinguishable;
- Ada source compatibility and C ABI compatibility are treated separately;
- enum representation, exported symbols, library/project names, and installation paths
  have explicit status where applicable.

### PPCA-06. Approved Corrections And Freeze Check

Guiyom has no released external surface, so PPCA-06 may make source- and ABI-breaking
changes without compatibility aliases or migration shims. The objective is the smallest
coherent first-release contract, not preservation of unreleased historical names.

Execute corrections in bounded units, updating consumers/tests/documentation and
running applicable deterministic/native/cross-target validation after each unit. Start
with removal of compatibility-only surface (PPCA-A14), then continue through the A
findings in dependency-safe order; include B findings when they naturally reduce the
first-release surface or eliminate an inconsistency without adding mechanism. Re-audit
the resulting public surface for naming and structural consistency before declaring the
publication structure stable.

This phase does not supersede DGA-04 native acceptance or other independent native
gates.

## Non-Goals

- redesigning internal implementation solely for aesthetic symmetry;
- speculative plugin/loader/ABI-version infrastructure;
- adding compatibility aliases before a released compatibility contract exists;
- reorganizing `third-party/`;
- replacing established architecture solely to match another GUI toolkit;
- expanding the Widget catalog;
- treating demo/test helper APIs as public contracts.
