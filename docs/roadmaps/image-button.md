# Image Button Roadmap

## Current Checkpoint

- **IB-06 semantic padding and desktop minimum is automated-complete
  (2026-10-05).** Design/roadmap preceded the test-only red reproduction and
  implementation. Existing Theme Metrics now owns Image_Button padding and
  minimum-front diameter; canonical Light/Dark explicitly use 8/32. Content
  1/8/16, 24 and 32 yields fronts 32, 40 and 48; 64 remains containment-bound
  at 92. The two zero-default custom metrics are independently validated,
  compared and classified as measurement changes by the existing Theme owner.
- Matching-source canonical FreeBSD debug and release each pass **117/117
  suites, 1,139 cases and 83,471/83,471 assertions**, zero failures/errors/
  diagnostics. Both pass demo-build, SDK/Theme, C ABI/static/shared C, shared
  Ada, detached tray/acceptance-build and all maintained cleanup-failure probes.
  The 11-launcher fixture passes default, absolute and space-containing roots.
  Evidence: `build/tmp/image-button-padding/final1/` contains receipts,
  logs, gate audit and matching before/after Guiyom/Clair/Cim manifests.
  `build/tmp/image-button-padding/red/` retains the test-only canonical
  missing-minimum assertion failure
  with zero errors/diagnostics. Independent source/test review found no blocker.
- Deterministic coverage checks all 512 admitted content extents under zero,
  canonical and odd-minimum policies (1,536 preferred allocations), the retained
  6,408 forced odd/even/asymmetric allocations by direct opaque-corner distance,
  five logical Surface scales, live metric changes/no-ops, invalid raw metrics,
  generic-padding independence and minimum-only/aggregate extreme bounds.
  Existing PNG/SVG/named-icon, failure-atomicity, batch-lifetime, repeated draw,
  activation and bounded resource-lifecycle tests remain green.
- No focus/chrome implementation, resource owner, allocation path, cache or
  DCTR/LCBS/EBRA mechanism changed. Minimum front excludes relief and focus
  overflow; parent-forced allocation remains authoritative. The preceding
  symmetric focus presentation was visually accepted by the maintainer and its
  current geometry remains owned by
  [Theme Metrics](../architecture/theme-model.md#34-metrics).
- Exact next Image_Button point: operator visual review of the new compact
  padding/minimum sizes in PNG/SVG controls at supported scales, and the existing
  authenticated IB-04 named-icon acceptance. Automated/Xvfb evidence does not
  claim these physical/native visual gates. No additional autonomous sizing
  implementation is selected.

- **IB-05 compact circular sizing is automated-complete (2026-10-04).**
  Design/roadmap and independent design review preceded implementation.
  IB-05 used 40/48/56-unit front diameters for canonical 16/24/32-unit content
  and 42/50/58-unit total heights, preserving requested image presentation.
  Padding and opaque-corner containment are independent bounds; integer
  centering has a bounded parity correction. Source/resource ownership,
  public signatures, Theme schema and rectangular hit geometry were unchanged
  by IB-05; IB-06 now specializes the Theme sizing policy.
- Final exact-source FreeBSD debug and release canonical `rake test` each pass
  **117 suites, 1,123 cases, 23,271 assertions**, zero failures/errors/
  diagnostics and exit 0. Both also pass `demo-build`, SDK/Theme verification,
  C ABI/static/shared C, shared Ada, detached tray and tray acceptance-build
  gates. Source manifests match before/after and between profiles, with
  Clair `7191de24` and Cim `4d038227`. Evidence is in
  `build/tmp/image-button-sizing/final2/`; the unchanged pre-change debug
  baseline is in `build/tmp/image-button-sizing/baseline/`.
- Deterministic coverage retains all 512 admitted content extents at preferred
  zero-padding geometry and checks 6,408 odd/even/asymmetric constrained
  allocations by direct squared opaque-corner distances. Live asymmetric Theme
  padding, forced parent limits and extreme saturated bounds add no image reload.
  Existing source-kind/scale, failure-atomicity, interaction, batch-lifetime and
  resource-stress coverage passes at the compact natural size.
- IB-05's historical operator resume is now superseded by IB-06 above:
  authenticated IB-04 named-icon acceptance and compact PNG/SVG visual review,
  including keyboard focus, press relief and non-unit scale. These require operator evidence and are not
  claimed by deterministic/Xvfb tests. No additional autonomous Image_Button
  implementation unit is selected; Windows/macOS named-icon resolution and live
  icon-theme replacement retain their existing scope limits. No new formal-model
  execution, benchmark, unbounded soak or physical-device acceptance is claimed.
- Status: **IB-PRE-01, IB-PRE-02, IB-01, IB-02, and IB-03 remain complete;
  IB-04 named-icon support is active** as of 2026-09-24. The Ada API, exact-name
  contract, immutable color-treatment metadata, renderer tint path, Unix
  freedesktop resolver, and focused debug/release compilation are implemented.
  The 2026-09-24 Clair/Cim integration transition is now closed for this slice:
  current-source Guiyom production and test compilation succeeds against both
  updated dependencies. Windows/macOS native named-icon resolution and live
  icon-theme replacement remain outside this Unix-first slice.
- User requirement: Guiyom shall support a first-class image button whose visible
  button face is circular and whose foreground content may come from PNG or SVG.
- Public widget name: `Guiyom.Widget.Image_Button`. The feature is named for its
  content kind rather than `Icon_Button`; the source asset is not required to be a
  semantic icon.
- Existing `Guiyom.Widget.Image`, `Guiyom.Image_Resource_Factory`,
  `Guiyom.Render_Resources.Image_Reference`, and `Render_Batch.image_resources`
  remain the renderer-visible ownership path. Image_Button shall not introduce a
  second image loader, resource manager, cache, provider registry, render queue, or
  ownership graph.
- IB-PRE-01 is closed. Factory pointer/revision propagation remains short LCBS work;
  Image file/decode/native construction and detached-resource destruction now run
  outside Widget LCBS under one exact Graphics Provider usage pin and one Image-local
  transition mutex. One local candidate is revision/lifecycle/factory revalidated
  before publication; stale replacement and retirement candidates are discarded.
  Structural attach pre-stages against the prospective parent factory and structural
  detach publishes the null binding before post-LCBS resource cleanup. Window overlays
  and direct Grid/Tab/Expander attachment paths follow the same contract. No loader
  task, queue, manager, registry, or global image owner was added.
- IB-PRE-01 deterministic evidence is green in debug and release. Full restricted
  runs execute **106 suites / 674 cases / 3,333 assertions** with **3,333/3,333
  assertions passing** in both profiles; only the unchanged 22 Sonbal no-display XCB
  authorization errors remain. `Tests.Render_Resources` proves temporary Provider-pin
  balance, blocked staging and blocked native cleanup both permit concurrent Image LCBS
  mutation, tree attach/detach ownership returns to baseline, and superseding bind plus
  Widget retirement reject stale candidates with exactly-once cleanup. Debug/release
  core and demo warning-as-error builds and `rake verify-ada-sdk-interface` pass.
  Canonical `verify-c-api-abi` remains blocked before Guiyom ABI verification because
  the protected Skia `args.gn` cannot be rewritten; no C API source changed and the ACL
  was not weakened.
- IB-PRE-02 is closed. `Image_Resource_Factory` now owns immutable admission
  limits: **4 KiB path**, **16 MiB raster encoded input**, **4 MiB SVG input**,
  **8192 raster axis**, **16,777,216 raster pixels**, **128 MiB conservative
  decoded-byte accounting at 8 bytes/pixel**, and **8192 SVG container extent**.
  One Image transition still owns at most one local candidate in addition to the
  active resource. Skia checks path/file size before decode/parse and checks raster
  dimensions or SVG container extent before resource publication.
- Image factory loading now returns a typed `Load_Result`: unavailable, malformed or
  unsupported, budget-rejected, and valid Provider failures are controlled external
  outcomes; allocation exhaustion maps to `Storage_Error`; only broken caller/factory
  invariants map to `Program_Error`. `Guiyom.Widget.Image.Image_Load_Error` is the
  public Ada failure for controlled external asset loads. Debug/release restricted
  runs execute **106 suites / 677 cases / 3,343 assertions** with **3,343/3,343
  assertions passing**; only the unchanged 22 Sonbal no-display XCB errors remain.
  Real Skia tests cover missing, overlong, malformed PNG/SVG, and oversized SVG
  admission, while neutral tests cover exact/one-past encoded and geometry arithmetic
  plus external/OOM/contract failure mapping. Debug/release core+demo warning-as-error
  builds and Ada SDK verification pass.
- IB-01 is closed. `Guiyom.Widget.Image_Button` is a public 72-spec Ada SDK
  member, derives interaction/focus from `Button_Base`, owns one passive `Image` child,
  and accepts a logical content extent only in **1 .. 512**. Measurement ignores source
  intrinsic dimensions. Its original padded-square enlargement is superseded by
  the compact content/padding contract in IB-05.
  Asymmetric allocations center a true `min(axis)` circle; tiny allocations clamp image
  content to zero without underflow or ellipse creation. Text Button and Image_Button
  share one private stateless chrome implementation for state colors, relief, press
  displacement, disabled treatment, and focus halo; focus admission itself now belongs
  to `Button_Base`. No public styling API or generic content container was added.
- IB-01 debug/release restricted runs execute **107 suites / 681 cases / 3,354
  assertions** with **3,354/3,354 assertions passing**; `Tests.Image_Button` and
  `Tests.Theme_Button_Relief` both pass and only the unchanged 22 Sonbal no-display XCB
  errors remain. Debug/release test+demo warning-as-error builds, Ada SDK verification,
  and Theme-boundary verification pass. Canonical `rake ada-shared-smoke` remains
  blocked before Guiyom compilation by protected Skia `args.gn`; using the same Rake
  shared-library/external-consumer helpers with existing generated Skia artifacts builds
  `libguiyom.so`, links the 72-spec external Ada consumer, and runs it successfully.
- IB-02 exposed and closed one shared Image failure-atomicity defect: a failed
  A-to-B factory rebind left the A resource intact but rollback advanced the binding
  revision and reloaded A. Image now retains only the borrowed exact producing-factory
  provenance already kept alive by the resource's Provider acquisition; exact rollback
  revalidates the intact resource without repeating file/decode/native work. No second
  resource owner, cache, manager, or retry mechanism was introduced.
- IB-02 deterministic/stress evidence covers raster and SVG neutral ownership, batch
  retention after Widget destruction, exact Provider/resource cleanup, content extents
  1 and 512, tiny/asymmetric/`Coord'Last` allocation, Light/Dark Theme, canonical
  100/125/150/175/200 percent scales, 10,000 bounded draw iterations with no Provider
  or load churn, 100,000 activations, 2,048 dormant create/destroy cycles, 2,000 exact
  Provider replacements, and failed-rebind preservation of the original active
  resource. A real Skia run additionally performs 256 PNG+SVG pairs (512 native
  load/draw/Widget-destroy/batch-destroy transfers) with Provider ownership returning
  to the same baseline every cycle.
- Final debug and release headless runs execute **107 suites / 686 cases / 3,373
  assertions** with **3,373/3,373 assertions passing** in both profiles. The only
  remaining 22 errors are the unchanged Sonbal no-display XCB authorization boundary;
  diagnostics failures are zero. Direct warning-as-error builds using the exact
  Rake-derived generated-source/library/link inputs pass in both profiles,
  `rake verify-ada-sdk-interface` and `rake verify-theme-boundaries` pass, and the
  normal Rake build entry remains environment-blocked before Guiyom compilation by
  the protected Skia `args.gn` regeneration boundary rather than a source failure.
- IB-03 repository fixture contains active PNG and SVG Image_Buttons, a disabled SVG
  variant, tooltips, and a shared activation counter. `demo/sample.png` is a
  deterministic opaque 96x64 RGB asset and `demo-build` stages it with `demo/sample.svg`.
  Debug/release FreeBSD warning-as-error demo builds, Ada SDK verification, and Theme
  boundary verification pass. On 2026-09-17 the maintainer ran the current demo in an
  authenticated FreeBSD desktop session and reported the Image_Button functional
  checklist PASS, 2x behavior PASS, and no new runtime/resource/lifecycle diagnostics.
  This closes IB-03 functional native acceptance. Shape/color/focus/relief/contrast and
  other visual-quality judgments are intentionally excluded and remain separate UI/Theme
  polish work.
- Separate operator-only resume after IB-05: **IB-04 named-icon native closure**.
  The Ada API, Unix resolver, color-mode contract, current Clair/Cim integration, canonical build/test
  paths, and current-source debug full-suite execution are validated. Run one
  authenticated Linux/FreeBSD native named-icon check.

## Goal

The first release slice provides one ordinary Button interaction target with one
image child:

```text
Image_Button
  -> Button_Base interaction semantics
  -> circular button chrome
  -> passive Image content
       -> PNG or SVG through the existing Image_Resource_Factory
       -> explicit Image_Reference ownership
       -> Render_Batch image side list
       -> Renderer
```

The image is foreground content, not an unbounded background/scene facility. Its
logical presentation size is independent of the source file's pixel dimensions or
SVG container size. The first slice uses aspect-fit behavior and a bounded logical
content extent so a 16x16 PNG, a 4096x4096 PNG, and an SVG do not silently create
different Widget layout policy merely because their source dimensions differ.

The circular front face is a Widget presentation rule. It shall use the existing
backend-neutral rounded-rectangle render primitive with a radius derived from the
committed face diameter; no circle-specific renderer command or native Widget is
required.

## Non-Negotiable Architecture Rules

1. **One image ownership model.** PNG/SVG construction, Provider lifetime,
   renderer compatibility, batch retention, and final release continue through
   `Image_Resource_Factory` and `Image_Reference`. Image_Button owns no raw Skia,
   native image, SVG DOM, Provider, or Renderer handle.
2. **No expensive or foreign work under LCBS.** File access, encoded-data reads,
   raster decode, SVG parse/DOM construction, Provider/native resource creation,
   and native destruction do not execute while the Image_Button/Window logical
   LCBS authority is held.
3. **Exact publication after staging.** Candidate resources are prepared outside
   LCBS under an explicit lifetime-safe owner/lease, then published only after the
   exact factory/lifecycle/binding authority captured before staging is
   revalidated. Stale candidates are released through their exact owner and never
   overwrite newer state.
4. **Bounded synchronous work.** The first slice does not add an asynchronous
   loader, worker pool, queue, retry loop, scheduler, or progress state. Resource
   loading may remain synchronous in the caller execution flow, but the admitted
   path, decoded dimensions, pixel count, encoded input, parser/native resource
   work, and allocation must be covered by explicit bounds or controlled failure.
5. **No mutable global image state.** No process-global icon/image cache, registry,
   current provider, hidden Runtime, or thread-local image context is permitted.
   If repeated-resource cost later proves material, a bounded Provider-owned cache
   requires separate measured evidence and architecture review.
6. **No per-frame resource creation.** Draw acquires only an independent
   resource-local `Image_Reference` token and moves it into the batch. It performs
   no file I/O, decode, SVG parse, Runtime/Profile discovery, or Graphics Provider
   acquisition.
7. **Checked geometry and allocation.** Source dimensions, logical extents,
   padding, relief, pixel counts, strides, byte counts, and any scale conversion
   are checked before allocation or state publication. Numeric overflow is never
   a clipping or fallback policy.
8. **Failure atomicity.** Construction, rebinding, staging, publication, and
   teardown have one unambiguous owner at every point. A failed candidate does not
   damage the active resource. Cleanup preserves the first causative failure and
   does not pretend ambiguous ownership was consumed.
9. **Backend neutrality.** The neutral Widget/API contract knows PNG/SVG only as
   image resource kinds/capabilities. It does not expose Skia types or infer
   semantics from a concrete backend name.
10. **Existing Button semantics remain authoritative.** Pointer, keyboard,
    hover, pressed, disabled, focus, cancellation, and click behavior come from
    the existing Button interaction model rather than a second Image_Button event
    state machine.

## DCTR / LCBS / EBRA Mapping

### DCTR

Image selection, logical image size, Button state, and repaint are not Display
control operations. Image_Button adds no DCTR command type, image-specific command
queue, saturation-recovery path, snapshot retry owner, or Display reconciliation
state. If ordinary Window/Display control is triggered elsewhere, it continues to
use the existing DCTR transport for that operation only.

### LCBS

Image_Button logical state is ordinary Widget state protected by the exact cached
Widget boundary. LCBS owns coherent publication of Button state, image binding
identity/revision needed for revalidation, logical content extent, and Geometry.

LCBS is deliberately short-lived. A typical resource transition is:

```text
validate bounded request
  -> acquire exact LCBS authority
  -> snapshot exact binding/lifecycle authority
  -> release LCBS
  -> pin the exact resource owner
  -> perform bounded file/decode/native staging
  -> reacquire exact LCBS authority
  -> revalidate binding/lifecycle authority
  -> publish candidate or classify it stale
  -> release LCBS
  -> release detached/stale resource outside LCBS
```

A borrowed factory access value must not simply escape LCBS and be used while its
Provider may be replaced or retired. IB-PRE-01 must prove an explicit lifetime-safe
handoff. If the current Provider/Factory surface cannot express that pin safely,
only the narrowest explicit lease/ownership operation may be added; a manager,
registry, or parallel Provider hierarchy is prohibited.

### EBRA

Image_Button does not change GUI authority or main-loop ownership. Session/Widget
execution commits logical state; the existing Renderer handoff carries a complete
`Render_Batch` with owned image tokens; Renderer consumes that immutable batch
without traversing the live Widget tree; Display retains its existing native
presentation authority.

No Image_Button-specific main loop, callback thread, renderer queue, or Display
execution path is introduced. A caller may invoke the synchronous operation from
an independently owned host execution flow subject to the same LCBS/EBRA contracts as
other Widget APIs.

## IB-PRE-01. Stage Image Resources Outside LCBS — Complete

### Former gap

At this checkpoint, `Guiyom.Widget.bind_image_resource_factory` calls
`on_image_resource_factory_changed` while Widget LCBS authority is held.
`Guiyom.Widget.Image` may then call `Image_Resource_Factory.create_from_file`, and
the Skia implementation performs file access, PNG/raster resource construction or
SVG stream parsing/DOM construction. Therefore a slow file, large/costly asset, or
backend operation can extend LCBS hold time by external resource work.

That behavior is acceptable neither for Image_Button nor for the existing Image
Widget under the repository's large/extreme-scale requirements.

### Minimum closure

- Introduce no new loader subsystem. Refactor the existing Image transition into
  snapshot/stage/revalidate/publish phases.
- Capture only the bounded logical/binding state required to identify the exact
  candidate authority while LCBS is held.
- Establish an explicit lifetime-safe pin on the exact Graphics Provider/factory
  owner before foreign staging can outlive the LCBS snapshot. Provider replacement
  or teardown must not invalidate a raw borrowed factory pointer in flight.
- Perform path access, resource creation, decode/parse, and candidate validation
  outside LCBS.
- Reacquire LCBS and require exact lifecycle/binding equality before publication.
  A newer factory binding, Widget retirement, or superseding image state rejects
  the old candidate as stale rather than publishing it.
- Detach the previous active resource atomically when the candidate commits, then
  perform final potentially foreign destruction outside LCBS.
- Preserve the existing exact Provider Identity / Resource Family / Image Kind
  checks before a resource can reach a Render_Batch.
- Keep the current explicit `Image_Reference` ownership token model. Do not add
  implicit finalization to make the transition easier.

### Validation gate — Closed

A deterministic reference factory pauses resource construction and native release.
While either foreign operation is blocked, ordinary Image LCBS mutation completes before
the gate is released. A superseding null bind during paused construction advances the
binding revision, so the older candidate is released exactly once and never published;
Widget retirement closes logical admission and likewise causes the in-flight candidate
to be discarded. Tree attach/detach tests verify pre-stage/publication/post-LCBS cleanup
and exact Provider/native ownership balance. The debug/release totals and build gates
are recorded in Current Checkpoint.

## IB-PRE-02. Bound Asset Admission And Correct Failure Semantics

Image_Button shall not make arbitrary external assets an unbounded CPU/memory or
failure-classification path. This work applies to the shared Image resource path,
not to a second Image_Button-only loader.

Before implementation, freeze explicit first-release limits for at least:

- caller-supplied path bytes before owned path allocation;
- encoded raster/SVG input admitted for one synchronous load;
- raster width, height, pixel count, stride/decoded byte arithmetic, and native
  resource dimensions;
- SVG input size and a Provider-enforceable parse/resource budget sufficient to
  prevent an unbounded document from being accepted as ordinary button content;
- logical Image_Button content extent and resulting control geometry; and
- any retained pending candidate count. The intended first-release count is one
  active plus at most the bounded transition candidate required by the
  strong-publication contract, not a queue of historical versions.

Limits belong to an explicit Provider/factory or immutable contract owner. They
do not become mutable process globals. Capability success never means unlimited
allocation.

The current Image path also requires a failure-model audit. A missing file,
malformed PNG/SVG, unsupported external asset, configured resource-budget
exhaustion, or valid Provider failure is an external/controlled failure; it must
not be collapsed into `Program_Error`, which is reserved for internal contract
violations. `Storage_Error` remains the allocation-failure class where the public
Ada contract uses that exception. The concrete public failure surface must be
selected consistently with existing Widget construction/binding APIs before
Image_Button is exported.

Failure injection shall cover candidate allocation, Provider acquisition, file
read/decode/parse failure, publication races, active-resource detach, candidate
cleanup, and final release. Cleanup continues where ownership is known and retains
the first causative failure.

No background loader is added merely to hide synchronous latency. The bounded
synchronous path is validated first; asynchronous loading becomes a separate
feature only if a concrete consumer proves it necessary.

### Closure

IB-PRE-02 is complete. The immutable limits and typed load-result contract recorded
in Current Checkpoint are implemented by the shared factory path and enforced by the
Skia Provider before expensive publication. Path admission occurs before owned path
allocation in `Widget.Image`; encoded-size admission occurs before Skia decode/SVG
parse; dimension/accounting admission occurs before the native reference is adopted.
The synchronous path remains bounded and no worker, retry queue, cache, or global
resource budget owner was added.

## IB-01. Circular `Guiyom.Widget.Image_Button`

### Semantic surface

The first slice adds one concrete Widget named `Guiyom.Widget.Image_Button`.
Exact Ada signatures are frozen only after IB-PRE-01/02 prove the ownership and
failure path, but the public semantic surface is intentionally small:

- construction from one local PNG/SVG path and one bounded logical image/content
  extent;
- ordinary Button activation/click callback semantics;
- inherited Widget enabled/disabled, focus, visibility, size policy, Tooltip, and
  lifecycle operations; and
- destruction through the ordinary Widget ownership path.

The first slice does **not** add runtime path replacement merely for API symmetry.
A setter is added later only when a concrete consumer requires changing the image
of an existing button and its failure/publication semantics are specified.

### Interaction and ownership

`Image_Button` derives its interaction behavior from `Button_Base`. Its internal
`Image` child is visible but non-focusable and hit-test transparent so the parent
owns the complete activation state. Child destruction follows ordinary Widget-tree
ownership and Image resource finalization rules.

Image_Button does not turn `Button` into a generic arbitrary-content container.
That broader API is not required by the current PNG/SVG circular-button goal.
Likewise, Image_Button does not duplicate Button interaction semantics.

### Circular geometry

- The first supported Image_Button face is circular. A public general-purpose
  shape/style enum is deferred until a concrete consumer requires another
  Image_Button shape.
- The front face remains a true circle under ordinary allocation. If a parent
  forces asymmetric geometry, the face diameter is the checked minimum of the
  available axes and is centered deterministically rather than stretching into
  an ellipse.
- Existing bounded Button relief adds a vertical painted depth outside the
  normal front. Shared symmetric focus geometry is owned by
  [Theme Metrics](../architecture/theme-model.md#34-metrics); it stays centered
  on that front and does not redefine rectangular activation geometry.
- Front and relief retain the existing integer-radius `Round_Rect` representation,
  including its half-unit rounding for odd diameters. Focus uses existing
  floating per-corner radii to keep the ring circular for odd as well as even
  diameters. No new renderer action, path, mask or backend-native button command
  is introduced.
- The image is centered and aspect-fit inside a bounded content viewport that is
  guaranteed to remain inside the circular face. The first slice does not rely on
  transparent PNG/SVG corners for correctness and does not require a new rounded
  clip primitive.
- The source image's intrinsic dimensions do not determine control size. Logical
  content extent plus existing Theme padding/relief and the Widget Size Policy
  determine measurement with checked arithmetic.
- The ordinary Widget hit-test region remains the current rectangular Geometry
  unless a concrete product requirement demonstrates that shape-exact hit testing
  is necessary. The first slice does not introduce a general shaped-hit-test
  subsystem.

### Shared Button chrome

Text `Button` and `Image_Button` must not grow independent copies of the large
hover/pressed/disabled/focus/relief rendering policy. Implementation shall first
look for the smallest internal stateless/value-based extraction of the existing
Button chrome geometry/rendering that both concrete Widgets can call.

Any such extraction is implementation-only unless independent public use is
proven. It owns no mutable state, Provider, callback, queue, cache, or lifecycle.
If source inspection demonstrates that a smaller reuse mechanism is sufficient,
use it instead of creating a new package. Public `Button_Base` is not broadened
with styling API merely to share implementation code.

### Closure

IB-01 is complete. The concrete public Widget, shared private Button chrome extraction,
Button_Base focus ownership, bounded 1..512 content geometry, circular/asymmetric/tiny
layout, pointer/keyboard activation, focus, disabled rendering, debug/release regression,
and public Ada SDK boundary are deterministic and repository-verified. The source image
continues through the existing Image resource path; IB-01 adds no new DCTR transport, EBRA
execution owner, resource manager, worker, queue, cache, or renderer command.

### Theme and scaling

Image_Button uses existing semantic Theme roles for normal/hovered/pressed/
disabled background, foreground-compatible presentation, border, focus, padding,
corner-independent circle geometry, and relief. No Image_Button-specific palette
or Theme schema is added in the first slice.

All layout remains in logical units. Raster density and native scale do not mutate
canonical Widget geometry. PNG and SVG presentation follows the existing
Surface-local rendering/HiDPI path. Image_Button performs no Session-global scale
lookup and creates no scale-keyed Widget cache.

## IB-02. Deterministic, Stress, And Extreme Validation

The feature is not complete with a screenshot or one successful click. Validation
must prove the shared resource path and the concrete control under repeated,
concurrent, failing, and extreme use.

Minimum deterministic coverage:

- PNG-kind and SVG-kind reference factories exercising the same neutral Widget,
  resource token, batch side-list, and Renderer-compatibility contract;
- missing/malformed/unsupported asset and every frozen load-budget boundary;
- maximum accepted raster dimensions/pixel arithmetic without wrap;
- bounded SVG admission and provider failure at/beyond its accepted budget;
- allocation failure before candidate publication and during ownership setup;
- paused outside-LCBS staging with concurrent logical access, newer factory binding,
  Widget retirement, and stale-candidate cleanup;
- active resource preserved when replacement/staging fails;
- batch ownership retaining the exact image/provider after Widget destruction;
- no per-frame Provider acquisition/native retain churn beyond the existing
  resource-local control-count operation;
- normal, hovered, pressed, disabled, focused, focus-loss, pointer cancellation,
  keyboard activation, and click callback behavior;
- equal logical state updates remaining no-ops where applicable;
- Light/Dark Theme and canonical 100/125/150/175/200 percent Surface scales;
- very small/forced/asymmetric allocations, extreme `Extent` values, and checked
  content/padding/relief arithmetic;
- transparent and fully opaque image corners, proving the circular face does not
  depend on asset transparency; and
- repeated create/draw/destroy and provider replacement with no leaked native,
  Provider, Widget, or batch ownership.

Scale/stress evidence shall include a cheap backend-neutral/reference-provider run
with thousands of dormant controls and at least 10,000 lifecycle/draw transitions,
plus repeated real Skia PNG/SVG resource transfer/cleanup sufficient to expose
reference-count or native-lifetime growth. Exact stress counts may be increased
when measurements show a smaller run cannot expose the relevant failure mode;
they are not a license to make the product path unbounded.

Validation includes debug and release warning-as-error builds, focused suites,
applicable full no-display runs, `rake verify-ada-sdk-interface`, resource/lifetime
instrumentation or Valgrind where available, and `git diff --check`. A new C API is
not part of IB-01, so the C ABI manifest changes only if the maintainer separately
activates C exposure.

Performance acceptance must establish constant bounded draw-command count per
Image_Button, no file/decode work per frame, no broad Runtime/Session/provider
lookup on draw, no global image lock, and no growth in retained pending resources
across long repeated transitions.

## IB-03. Demo And Native Acceptance

After deterministic closure, add a small Theme/demo example that exercises at
least one PNG and one SVG circular Image_Button with an explanatory Tooltip where
the image meaning is not universally obvious. The demo is validation, not a
second styling API.

Functional native review shall check:

- pointer activation of PNG and SVG buttons;
- keyboard activation through the ordinary Button contract;
- disabled-button non-activation;
- repeated activation and page/demo lifecycle behavior;
- maintained non-unit/2x scale hit and activation behavior; and
- absence of new runtime/resource/lifecycle diagnostics.

Circle aesthetics, image presentation quality, relief/focus appearance, contrast, and
other visual judgments are not part of this functional gate. They remain separate
UI/Theme polish work.

A restricted Sonbal environment without X11/Wayland authorization is recorded as
an environment gate, not as evidence that native presentation is unavailable.
Native acceptance is performed in an authorized maintained environment when that
checkpoint becomes active.

## IB-04. Exact Named Icons And Theme Foreground — Active

### Public and resource contract

`Guiyom.Widget.Image_Button.create_from_icon_name` accepts a bounded opaque exact
identity plus the existing content extent and optional Image resource factory. Icon
names are not paths and are not restricted to the standard naming set: `list-add`,
`list-add-symbolic`, `geany-build`, and vendor/application names share the same
contract. Names are limited to 255 bytes and reject `/`, backslash, and NUL before
external lookup. Guiyom core performs no regular/symbolic name substitution.

The same exact Graphics Provider may implement the optional `Named_Icon_Factory`
capability. Named icons therefore reuse `Image_Resource_Factory`, `Image_Reference`,
Provider provenance, batch ownership, and cleanup rather than introducing another
loader or resource manager. A resolved resource carries one immutable color mode:
`Original_Colors` or `Theme_Foreground`. The actual Theme foreground RGBA is resolved
by Image_Button for the current Normal/Hovered/Pressed/Disabled state and copied into
the immutable render command. Renderer/EBRA never reads a live Theme.

Light/Dark and interaction-state changes therefore repaint the same resource without
repeating icon lookup, file I/O, SVG parse, native construction, or Provider
acquisition.

### Unix resolver and bounds

The Linux/FreeBSD target-selected resolver follows freedesktop exact-name lookup:
selected/default theme, explicit inheritance, required `hicolor`, then unthemed
fallback. PNG is considered before SVG. File-based XFCE/KDE/GTK icon-theme settings
are observed when available; otherwise the conventional `default` alias is tried
before the mandatory `hicolor` fallback. Historical symbolic naming is interpreted
only by the Unix resolver and becomes `Theme_Foreground` metadata; it is not a core
Guiyom naming rule.

`index.theme` and desktop configuration reads are size-bounded; base-directory, theme
directory, inheritance, recursion-depth, declared-size, scale, and resolved-path
inputs are bounded. There is no mutable global theme, cache, task, queue, or manager.
Lookup runs only during the existing outside-LCBS resource staging path. The first
slice uses icon scale 1 because the current Image_Button resource contract has no
independent icon-scale binding or scale-change reload transition.

### DCTR / LCBS / EBRA

- **DCTR:** no icon-specific command, snapshot, retry state, or transport change.
- **LCBS:** bounded source identity and revision/lifecycle/factory publication only;
  filesystem lookup, decode, native construction, and cleanup remain outside LCBS.
- **EBRA:** immutable batches carry the existing image token plus resolved foreground;
  Renderer performs no Theme, desktop, filesystem, Runtime, or Provider discovery.

### Current evidence and remaining gate

On the Linux host, exact `list-add-symbolic` resolves through `default -> Adwaita` as
`Theme_Foreground`; exact `list-add` remains unavailable rather than substituting the
symbolic sibling. A deterministic `build/tmp` fixture resolves arbitrary
`geany-build` from `hicolor` as `Original_Colors`, verifies inheritance and exact
symbolic identity, and selects the closest declared directory.

Current-source debug and release warning-as-error unique-unit compilation passes for
the complete changed Image/Button/Renderer/Skia named-icon closure, the Skia C++
binding, `Tests.Image_Button`, `Tests.Icon_Theme_Resolver`, and the renderer tester.
The standalone resolver suite is force-rebuilt from current source in both profiles and
passes 1/1 case and 4/4 assertions. `rake verify-ada-sdk-interface`,
`rake verify-theme-boundaries`, and `git diff --check` pass. A current-source host
probe resolves exact `list-add-symbolic` and `list-remove-symbolic` to Adwaita as
`Theme_Foreground` while exact `list-add` remains unavailable.

The 2026-09-24 Clair/Cim integration blocker is closed. Guiyom now follows the
current Clair raw-buffer `Clair.IO.Read`/`Write` formal name (`buffer`) in the
eventfd Wakeup path and its direct tests. Reusing the existing generated Skia
artifacts, current-source debug and release standalone `libguiyom.a` builds complete
through Clair, Cim, Guiyom bind/archive; debug and release test sources compile with
warnings as errors. The current-source debug test executable binds and links, and its
full run executes **113 suites / 818 cases / 4,180 assertions** with **4,180/4,180
assertions passing**; the only 21 errors are the known Sonbal no-display XCB/peer
authorization boundary and diagnostics failures are zero. `Tests.Events_Queue_Eventfd`,
`Tests.Wakeup_Eventfd`, `Tests.Icon_Theme_Resolver`, and `Tests.Image_Button` pass.
The debug Skia smoke also succeeds.

The repeated canonical `rake build` Skia gate was traced to a build-graph defect:
the former phony patch task was a timestamp prerequisite of the `build.ninja`
`FileTask`, so Rake considered the GN graph stale on every invocation. Rake now
records resolved target/profile GN args with write-if-changed semantics and keeps all
GN/Ninja output under `build/skia/out`. The tracked Skia checkout is no longer a
writable build area. FreeBSD prepares a build-owned source overlay with the exact
compatibility patch applied only to the overlay `BUILD.gn`; the upstream submodule
remains clean. Debug/release FreeBSD overlay plus `gn gen` succeed in the Linux
cross-target probe, and repeated preparation preserves unchanged overlay/build-graph
mtimes. On Linux, canonical `rake build` succeeds from the new build-owned output,
a subsequent unchanged build omits `gn gen` and reports Ninja `no work to do`,
`rake test-build` succeeds, and the Skia smoke passes. The linked debug suite remains
**113 suites / 818 cases / 4,180 assertions** with **4,180/4,180 assertions passing**;
the 21 errors remain only the known headless XCB/peer environment boundary.
`rake verify-ada-sdk-interface`, `rake verify-theme-boundaries`, and
`git diff --check` remain required.

Windows/macOS target bodies currently report named icons unavailable rather than
guessing Unix semantics. Live icon-theme replacement of already loaded Widgets, a
named-icon cache, Windows/macOS native resolution, multi-color symbolic palettes, and
a C Image_Button API remain deferred until a concrete consumer or measured need.

## IB-05. Compact Circular Sizing — Automated Complete

### Diagnosis and toolkit evidence

The source already separated the requested image display extent from PNG pixels,
SVG intrinsic size and named-icon resolution. The excessive size came from
`ceil(10/7 * (content + 2 * max(horizontal, vertical padding)))`.
With canonical padding 12/6 and relief 2, a 24-unit image requested 69 x 71;
the demo's 32-unit image requested 80 x 82. Parent allocation remains a separate
authority and may still enlarge or constrain the painted face.

Official comparisons support separating image display size, control padding,
shape and input allocation rather than introducing another circular widget:

- [Qt Control layout](https://doc.qt.io/qt-6/qml-qtquick-controls-control.html#control-layout)
  composes content plus padding with background implicit bounds;
  [RoundButton](https://doc.qt.io/qt-6/qml-qtquick-controls-roundbutton.html#radius-prop)
  derives circular appearance from equal axes and half-size radius.
- [Qt AbstractButton iconSize](https://doc.qt.io/qt-6/qabstractbutton.html#iconSize-prop)
  is an explicit maximum icon size, separate from the button allocation.
- [libadwaita's circular button style](https://raw.githubusercontent.com/GNOME/libadwaita/main/src/stylesheet/widgets/_buttons.scss)
  uses a compact themed minimum and zero padding. Its current 34-pixel minimum
  is an implementation detail, not a Guiyom contract.
- [Flutter IconButton iconSize](https://api.flutter.dev/flutter/material/IconButton/iconSize.html)
  distinguishes icon presentation from arbitrary Image content;
  [tapTargetSize](https://api.flutter.dev/flutter/material/ButtonStyle/tapTargetSize.html)
  distinguishes a transparent input margin from painted control size.
  Guiyom does not need a new touch-target mechanism to repair this desktop size.

These cases do not prove that a padded square fits inside a circle. Guiyom keeps
its stronger opaque-image containment requirement without clipping.

### Chosen geometry contract

Retain the existing Image_Button, bounded logical content extent `c` in 1..512,
passive aspect-fit Image child, shared Button chrome and ordinary rectangular
Widget hit region. IB-06 specializes Theme Metrics as defined by
[Theme Metrics](../architecture/theme-model.md#34-metrics), without adding a
shape, loader or ownership API.

Let `p = image_button_padding` and `m = image_button_minimum_diameter`.
Padding constrains the square viewport's axis clearance independently of the
circle containment bound. Preferred front diameter starts at
`D = max(m, c + 2*p, ceil(10*c/7))`, using saturated layout sums. Define
`safe(D) = floor(7*D/10)` with decomposed nonoverflowing integer arithmetic.
If `safe(D) = c` and `D-c` is odd, increase D by one. This compensates for
integer-floor centering without changing the requested image extent.
Preferred allocation is `D x (D + relief)`; it is not an elliptical face.
Drawing retains equal-axis Round_Rect chrome with integer radius
`floor(D/2)`; odd diameters keep the existing half-unit radius quantization.
The opaque-corner bound is conservative against the ideal circle.

Arrangement retains the centered `min(width, height - clamped relief)` face.
Begin with `s = min(c, max(D - 2*p, 0), safe(D))`. For a nonempty viewport,
if `s = safe(D)` and `D-s` is odd, reduce s by one. Then
`s + ((D-s) mod 2) <= safe(D)` proves that even the furthest opaque corner
remains within the circle despite half-unit center mismatch. Zero viewports
remain valid and never decrement below zero. No floating point or search is
needed. At preferred allocation the full requested c is preserved when the
layout aggregates are representable. Saturated extreme Theme padding/relief
may force clipping even at the saturated preferred allocation.

Canonical examples (front diameter / total allocation):
1/8/16: 32 / 32 x 34;
24: 40 / 40 x 42;
32: 48 / 48 x 50;
64: 92 / 92 x 94 (containment dominates padding).
Tiny/forced allocation may reduce the image to zero. Larger parent allocations
may enlarge chrome but never upscale the viewport beyond c. Generic horizontal
and vertical control padding no longer affect Image_Button. The themed minimum
is an intrinsic recommendation; arrangement does not override parent geometry.
Border, stationary symmetric focus ring and reserved relief geometry retain
the shared chrome contract and do not create another minimum or an invisible
hit margin. The 2026-10-08 focus-indication FR-03d follow-up omits only the shadow
underlay while an actual positive-stroke focus ring is emitted. It preserves
the front/image origin, allocation, press travel and ring geometry, including
the reserved gap; hiding the ring restores the underlay. This does not reopen
IB-06 sizing or image-resource policy.
The maintainer reported the observed focused shadow gone and the appearance
clean at 2026-10-08 01:17:54 UTC in the current Nimf Settings 4K/2x context.
That bounded acceptance does not establish physical shadow restoration or
all-control/theme/platform coverage; FR-03d retains the exact evidence scope.

### Authority and failure limits

This is constant-work logical measure/arrange geometry under existing LCBS.
No retained state, allocation, resource reload, Provider lookup, DCTR command,
EBRA owner, Protocol/model or mutable global is added. Theme mutation uses
existing measure invalidation and lazy observation; Surface scale leaves
canonical logical geometry unchanged. Source loading failures still use the
existing Image controlled failure/strong-publication path, including preservation
of an existing active resource on failed rebind. Resource ownership and immutable
Render_Batch publication remain as defined above.

### Automated closure gate — Passed

- Reproduce old preferred geometry before production changes.
- Check 16/24/32 examples, all 1..512 extents at preferred zero-padding
  allocation, every small odd/even diameter, zero/tiny/asymmetric allocations,
  parent-forced constraints, extreme padding/relief and Extent bounds.
- Check opaque-corner containment directly using widened integer squared
  distances, rather than asserting only a copy of the implementation formula.
- Retain PNG/SVG/named-icon source independence, failed-load/rebind preservation,
  Theme mutation, Surface scales, shared interaction/chrome, batch lifetime and
  bounded hot-path/resource stress coverage.
- Run canonical FreeBSD debug/release `rake test`, demo, SDK/Theme,
  C ABI/static/shared C, shared Ada and detached-tray gates against stable
  Guiyom/Clair/Cim source manifests. Update this roadmap and portfolio resume,
  review the exact final diff independently, then commit locally.
- Physical visual acceptance and IB-04 native named-icon acceptance remain
  explicit operator gates; cold Skia bootstrap was reported working by the
  maintainer and is not repeated here.

## Completion Criteria

Image_Button is complete only when all of the following are true:

1. PNG and SVG use the existing backend-neutral Image resource ownership path.
2. No file I/O, decode, parse, native resource construction, or native destruction
   occurs while Widget LCBS authority is held.
3. The exact resource owner remains lifetime-safe during outside-LCBS staging and a
   stale candidate cannot publish after rebinding or retirement.
4. External asset/resource failures are bounded and correctly classified; internal
   ownership/lifecycle violations remain fail-fast.
5. The circular face, image viewport, relief, focus, and hit behavior are
   deterministic under normal, constrained, scaled, and extreme geometry.
6. Draw performs bounded O(1) Widget-local command/resource work with no per-frame
   decode, provider discovery, or global lock.
7. Long-running lifecycle/resource tests show no unbounded pending work, retained
   candidate history, native/provider leak, or reference-count growth.
8. Text Button behavior and styling remain regression-clean after any internal
   chrome reuse refactor.
9. DCTR adds no new transport mechanism, LCBS remains short and exact, and EBRA continues
   to transfer only committed batch/resource ownership across execution boundaries.
10. Roadmap, SDK-boundary documentation, and demo/native evidence are updated
    before the implementation work unit is committed.

## Deferred Until Concrete Demand

The first slice intentionally excludes:

- generic arbitrary Widget content inside `Button`;
- rectangular/pill/custom-path Image_Button styles and a public shape framework;
- image-as-background or aspect-fill behavior requiring rounded/path clipping;
- hover/pressed/disabled image variants or sprite/state-image policy;
- remote/network image sources;
- encoded-memory/stream construction API beyond the current file-backed
  requirement;
- animation, animated PNG/SVG, video, or timer-driven resources;
- asynchronous/background image loading and progress callbacks;
- a process-global image/icon cache, registry, resource manager, or loader pool;
- a C Image_Button API;
- a dedicated accessibility Provider/bridge. Existing Tooltip semantics may
  explain unfamiliar image-only controls, but a future accessibility bridge must
  expose an accessible name rather than treating Tooltip text as a universal
  substitute; and
- shaped pointer hit testing as a framework-wide feature.

Add one of these only for a demonstrated consumer or measured failure, then extend
this roadmap with the smallest complete bounded slice rather than prebuilding a
general image-control framework.
