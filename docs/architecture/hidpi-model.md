# HiDPI and Output Metrics Model

Status: normative backend-neutral architecture contract.

This document defines the minimum backend-neutral HiDPI and output-metrics
invariants.  It does not define concrete Ada declarations, a migration roadmap,
a universal cache, or platform-specific implementation procedures.

## 1. Scope

The minimum HiDPI capability is one coherent slice containing:

- Presentation-Surface-local observed metrics;
- distinct logical, physical-pixel, and native coordinate meanings;
- exact logical client and physical render extents when both are available;
- checked conversion with purpose-specific rounding;
- backend input normalization;
- logical `Render_Batch` production through the existing Renderer handoff;
- compatible render-target resize or recreation; and
- stale render and presentation rejection.

A backend shall not advertise this capability while mixing old and new
coordinate semantics. Platform-provided desktop text scaling that affects
ordinary font metrics is part of Surface configuration when a backend observes
it. Application zoom, application-defined accessibility text policy, remote and
print output, shared GPU domains, retained scenes, and advanced cache systems
are
outside the minimum capability.

Existing owners, contracts, and handoff objects shall be extended before a new
package, queue, task, ownership graph, scheduler, or cache layer is introduced.
Future flexibility alone is not sufficient justification.

## 2. Terminology

### 2.1 Presentation Surface

A Presentation Surface is an independently configured output target, such as a
native Window, native popup, offscreen target, headless target, or deterministic
test target.  A Widget overlay drawn into its hosting Window is not a separate
Presentation Surface.

### 2.2 Coordinate spaces

A logical coordinate describes layout, content, or normalized input independently
of raster density.

A physical-pixel coordinate addresses a raster target or another explicitly
pixel-backed resource.

A native coordinate has the meaning defined by one platform API or protocol.  It
may already be logical, may be physical, or may use a virtualized platform space.
It does not enter backend-neutral contracts without normalization or an explicit
native-coordinate representation.

These coordinate spaces are not interchangeable.

### 2.3 Effective display scale

Effective display scale maps one Presentation Surface's logical client space to
its raster target.  It is Surface-local.  There is no authoritative Session-wide
or process-wide display scale.

### 2.4 Text scale and effective font scale

A text scale factor changes logical typography metrics without becoming geometry
scale authority. The effective font scale is the exact product of effective
display scale and text scale factor. It is derived state, not an independent
source that may disagree with those two inputs.

A display-scale-only change does not change logical Widget or typography
metrics.
A text-scale change may require logical text remeasurement and layout while
leaving native Window geometry unchanged.

### 2.5 Render-target generation

A render-target generation identifies one concrete set of renderer and native
presentation resources.  It is distinct from logical metrics, rendering content,
and Window identity.

## 3. Authority and ownership

HiDPI does not change established Guiyom ownership boundaries.

- Display interprets native configuration and protocol obligations.
- Session validates observations and publishes canonical core-visible metrics.
- Window and Widget own mutable logical UI state under their LCBS boundaries.
- Renderer owns rendering execution and renderer-dependent resources.
- Resource pools own native display-resource lifetime through explicit leases.
- Providers retain their existing Runtime and Provider ownership contracts.

### 3.1 DCTR, LCBS, and EBRA mapping

The patent axes describe different responsibilities and do not become new
implementation layers.

- EBRA defines the Session, Display, and Renderer execution-boundary crossings.
  Display execution observes native Surface configuration, performs native
  protocol obligations, and owns native presentation-resource access.
- DCTR remains responsible only for HiDPI-related display-control commands that use
  the existing bounded command channel and its saturation-recovery contract.  It
  does not own Surface metrics or justify a HiDPI-specific queue.
- The LCBS Window boundary protects validation and commit of mutable logical
  Surface configuration together with the logical state that depends on it.
- Existing event and Renderer handoffs carry complete immutable values across the
  applicable EBRA boundaries.  Renderer execution owns concrete render-target
  resources and their generation.

These mappings preserve the existing owners and crossings.  HiDPI does not
create a fourth authority boundary or move native work into LCBS.

Renderer and Display consume committed immutable state and do not traverse the
live Widget tree.

Every mutable metric, revision, generation, retry flag, target, and presentation
resource belongs to an explicit owner.  HiDPI introduces no package-level,
process-global, function-static, or hidden thread-local state.  The font-cache
exception in `architecture-principles.md` does not apply to metrics, scale,
targets, revisions, retries, or presentation state.

## 4. Surface metrics

### 4.1 Observed configuration

A Display backend observes the platform facts required by its contract.  An
observation may include:

- Surface identity and generation;
- configure or DPI-change ordering information;
- effective scale source and normalized value;
- logical or native client extent;
- physical buffer or target extent when available;
- extent availability and presentation availability; and
- protocol serials or acknowledgements that must be processed in order.

An observation is an immutable bounded value.  It is not a borrowed view of live
native state.

### 4.2 Committed metrics

Session validates observation identity, generation, ordering, arithmetic, and
compatibility before publishing a committed metrics revision.

The committed state retains both of the following when the backend supplied
both:

- the logical client extent; and
- the exact observed physical render extent.

Neither value is reconstructed from the other.  A requested logical extent does
not become current merely because a command was accepted.

Output or Monitor information may inform backend policy, but it does not replace
the Presentation Surface's committed configuration.

### 4.3 Minimum committed configuration

The minimum core-visible configuration preserves these meanings as one coherent
commit:

- Surface lifetime identity or generation;
- committed configuration revision;
- effective display scale;
- text scale factor and its exact derived effective font scale;
- logical client extent when available;
- exact physical render extent when available; and
- extent and presentation availability.

This is a semantic value boundary, not a requirement for one new package or one
particular Ada record. Display scale, text scale factor, and effective font
scale belong to the same configuration revision so consumers cannot observe a
mixed scale epoch. Render-target generation remains Renderer-owned and separate
because target replacement may succeed or fail independently of a metrics
commit.

### 4.4 Extent and renderability

Unknown, unavailable, and available extents are distinct states.  `0 x 0` is not
a universal synonym for minimized, hidden, destroyed, or presentable.

Frame production and presentation require a positive validated physical extent
and a compatible target generation.  A backend-required dummy allocation does
not become the canonical extent or proof of presentability.

## 5. Coordinate rules

### 5.1 Logical authority

Widget geometry, Theme metrics, layout constraints, logical text geometry, and
ordinary drawing commands remain logical. Display scale alone does not rewrite
those logical values. A text scale factor may change logical typography metrics
and therefore trigger bounded remeasurement/layout, but it does not become
Window geometry scale.

Physical results are derived for a Presentation Surface and are not written back
as authoritative logical state. Effective font scale is derived exactly from
display and text scale before physical text rendering; it is not used as the
logical-to-physical scale for non-text geometry. Logical values are not
reconstructed repeatedly from rounded physical values.

### 5.2 Representation

HiDPI does not define one universal numeric representation.  It uses the
project's semantic logical position and extent contracts and keeps physical
extents as checked integers.

Positions may be negative.  Extents are non-negative.  Unspecified and unbounded
states are explicit rather than numeric sentinels.

Every multiplication, division, edge transform, stride calculation, pixel-count
calculation, and byte-size calculation is checked before publication or
allocation.  Silent overflow or saturation is not a valid geometry result.

### 5.3 Conversion and rounding

A conversion identifies its source space, destination space, applicable Surface
configuration, and rounding or failure policy.

There is no universal implicit `to_physical` rounding operation.

- general drawing may retain subpixel precision;
- damage and conservative coverage bounds round outward;
- physical target extents use a documented coverage-preserving rule;
- rectangles are converted by their edges rather than by independently rounding
  origin and size; and
- platform-native Window rectangles follow the applicable backend contract.

A rounded or snapped result is derived presentation state and is not persisted as
canonical Widget geometry.

Small symmetric contours retain fractional centers and vertices through the
render-command boundary. Integer placement and local floating geometry may be
carried separately to avoid losing small offsets at large logical positions.
Guiyom transforms the complete contour without independently rounding its
vertices. Raster coverage remains subject to the backend's sampling precision.
This does not require fractional Widget layout or pixel snapping of every
drawing primitive.

## 6. State flow

The minimum data flow is:

```text
platform or compositor
  -> Display observes native configuration
  -> immutable observation crosses to Session
  -> Session validates and commits Surface metrics
  -> Session classifies layout, paint, and resource invalidation
  -> immutable Render_Batch crosses through the existing Renderer handoff
  -> Renderer prepares or reuses a compatible target generation
  -> Display validates and presents, or rejects, the frame
```

Lifecycle, protocol acknowledgement, generation, and resource-retirement
obligations are processed in order.  Derived layout, repaint, metrics, and
unstarted render work may be coalesced only after those obligations are
preserved.

A latest-value shortcut never discards lifecycle or ownership work.

## 7. Rendering handoff

The existing limited `Render_Batch` carried by `Render_Job` is the committed
renderer-facing snapshot.  This model does not require a parallel Scene graph,
render transport, or recovery queue.

A batch is built privately and becomes immutable when published.  It owns its
renderer-visible resource tokens and does not retain the live Widget tree.

The existing bounded Renderer exchange preserves these rules:

- reusable storage and pending handoff slots remain bounded;
- a complete unconsumed batch may be superseded only by a newer complete batch
  for the same generated Surface;
- a batch acquired by Renderer execution is not overwritten or reclaimed;
- a superseded batch returns to one owner and is cleared exactly once; and
- a partial candidate is never published.

When another Surface reaches an occupied handoff, the first rejected generated
Surface handle becomes one bounded deferred priority.  Same-Surface updates may
continue to coalesce in the occupied slot, but after Renderer consumes that slot
no unrelated Surface may refill it before the deferred Surface either publishes
or is canceled.  Renderer releases one coalesced Session retry opportunity when
the occupied slot is consumed.  If a retry wave reaches a later pending Surface
before the priority owner, that rejection schedules one follow-up wave instead
of taking the empty slot.  Window destruction or loss of a renderable snapshot
cancels only the exact generated handle that owned the priority.

Deferral does not transfer batch ownership.  Session swaps the complete
candidate back to its Window-owned cache before returning, and the next
coalesced UI update retries from current Window configuration.  This adds no
parallel queue and retains at most one handle-sized fairness priority per
Renderer Context.  A saturated Session event queue retains the visual-dirty
state and signals existing queue work; each dispatch cycle admits at most one
synthetic retry pass.  Display replacement clears the Renderer-local priority
and re-arms Window-owned pending snapshots through the coalesced Session
visual-update opportunity.

Only provenance required for stale-work rejection is added to existing handoff
records.  New recovery machinery requires demonstrated failure of the existing
invalidation and bounded exchange to preserve progress.

## 8. Presentation compatibility

A frame is accepted only when its submission is compatible with the current:

- Display and Surface lifetime;
- committed raster-configuration revision;
- render-target generation; and
- device or graphics-context generation where applicable.

The first three are independent guards.  Window-handle or Surface generation
prevents use after retirement or slot reuse.  Configuration revision prevents a
frame produced for an earlier scale or logical/physical mapping from being
presented after a newer commit.  Render-target generation prevents a completed
frame from naming resources replaced under the same Surface configuration.
Physical-extent equality does not replace either revision or generation check.

Content provenance, such as rendering revision and frame sequence, remains
separate from target identity.

An old frame shall never be presented into an incompatible Surface or target
generation.  Metrics state and target state need not be forced into one record;
the consuming boundary validates their compatibility explicitly through the
existing render and present handoffs.

## 9. Surface transitions

Initial creation, resize, scale change, output movement, display-mode change,
hotplug, and Display recovery use the same observation-to-publication rules.

A backend may obtain usable metrics immediately or only after native creation,
configure exchange, mapping, or compositor acknowledgement.  No frame is
submitted until the required metrics and target state are usable.

A metrics change does not imply that a compatible target already exists.
Depending on backend capability, a new target may be prepared before activation
or the old target may require destructive replacement.  Failure leaves the
Surface explicitly non-presentable or recovering; it does not authorize use of
incompatible old resources.

Retired targets and resources are reclaimed only after logical ownership is
detached and renderer, GPU, compositor, and native protocol use has ended.
Reclamation work remains bounded per processing opportunity.

## 10. Input and outbound geometry

Display normalizes input according to the coordinate meaning supplied by the
platform at observation time.

- Platform logical Surface coordinates are not divided by scale again.
- Native or physical coordinates use the qualified observation-time Surface
  configuration.
- Session and Widget consume normalized logical coordinates.

An input observation carries enough identity and generation provenance to reject
wrong-lifetime events without reinterpreting historical input using current
metrics.

IME caret, accessibility bounds, drag-and-drop geometry, popup anchors, and
similar outbound requests originating in Widgets are captured as logical geometry
under the applicable LCBS boundary. Conversion requires compatible Surface and
metrics provenance. A new scale is not applied silently to an old unqualified
rectangle.

An explicit native interoperability import is different: Session.X11_Anchors
accepts an already physical X11-root rectangle qualified by source Session and
Display lifetime. Its producer must guarantee matching server/root origin. The
anchor stays physical through immutable position publication and EBRA placement;
it is not divided by a Display scale and later multiplied by a Surface scale.
The backend observes native extent and physical usable area at application time.
This one-shot observation neither tracks subsequent producer movement nor proves
external coordinate freshness. Unsupported or invalidated provenance does not
fall back to a logical rectangle; see window-size-control.md.

## 11. Resources and caches

Scale-dependent renderer resources record only the dependencies needed to reject
incompatible reuse, such as source version, density, target generation, device
generation, or resource-family identity.

The minimum capability does not define a universal cache, epoch object,
eviction algorithm, or shared-device scheduler.

A scale change shall not synchronously scan an unbounded Session-wide cache.
Owners reject incompatible entries during lookup and reclaim them through their
existing bounded maintenance paths.  A resource class that can create unbounded
derived variants defines a budget before that capability is enabled.

Renderer-visible resources continue to follow
`render-resource-ownership.md`.  HiDPI does not create a second ownership model.

## 12. Failure and performance

HiDPI follows `failure-model.md` and `architecture-principles.md`.

Internal ownership, generation, arithmetic, and lifecycle violations are not
converted into ordinary retries or stale-work rejection.  External platform,
allocation, Surface, and device failures preserve their original cause and remain
isolated to the narrowest valid owner.

Retry is explicit, bounded, directed at the newest compatible revision, and
cancelled by destruction or a newer terminal state.  Fallback is never silent.

Hot paths shall not perform Provider or Rendering Profile discovery, acquire a
Session-wide lock for coordinate conversion, scan unbounded tables, or rewrite a
large Widget tree after a scale-only change.

Queues, retries, retired generations, diagnostics, and per-opportunity
maintenance are bounded.  One Surface's resize or input storm shall not
monopolize unrelated Session or Renderer progress.

Allocation validates target dimensions, pixel count, stride, byte count,
buffering count, and configured budgets before allocation.  Capability success
does not imply allocation success.

## 13. Validation

A backend claiming the minimum capability has deterministic tests covering:

- checked conversion and purpose-specific rounding;
- negative, fractional, and extreme coordinates;
- exact logical and physical extent retention;
- scale-only logical-layout stability;
- input normalization;
- ordered protocol obligations with coalesced derived work;
- stale metrics, batch, target, and frame rejection;
- bounded handoff saturation and progress;
- allocation failure during target transitions; and
- unknown, unavailable, zero, and extreme extent states.

A deterministic backend can prescribe metrics, configuration ordering, exposure,
and injected failures without depending on host display hardware.

Capability-specific tests become mandatory only when the corresponding optional
capability is implemented.

## 14. Deferred decisions and non-goals

The following remain deferred until required by an implementation stage:

- exact package and type names;
- exact logical numeric precision;
- record layouts and revision widths;
- cache container and eviction policy;
- public C ABI additions;
- native placement persistence;
- shared mutable GPU-device domains;
- retained scenes or fragment caches;
- software-renderer fallback; and
- backend support claims without build and regression evidence.

This document does not define color management, HDR, animation, accessibility as
a whole, remote transport, printing, a specific GPU API, or immediate production
support for every Display backend.

## 15. Related contracts

This model refines, but does not replace:

- `architecture-principles.md` for minimality, ownership, boundedness, and global
  state rules;
- `runtime-model.md` for Runtime, Provider, Rendering Profile, and execution
  ownership;
- `layout-model.md` for logical position, extent, and constraint semantics;
- `window-size-control.md` for requested and observed client-size control;
- `theme-model.md` for logical Theme metrics;
- `render-resource-ownership.md` for renderer-visible resource lifetime;
- `../protocol/transition-protocol.md` for guarded publication;
- `../protocol/boundary-target-lifetime.md` for storage-safe LCBS acquisition;
- `failure-model.md` and `diagnostics.md` for failure and bounded diagnostics; and
- `../policies/TESTING-POLICY.md` for deterministic and fault-injection testing.

A HiDPI change that conflicts with another contract reports and resolves the
conflict in the same change rather than creating a parallel model.

## About construction typography before an observed Surface

About's one-shot initial measurement captures a typed initial typography
observation from the current Display during Session construction admission.
Ready carries an exact positive logical text factor; Not_Ready, Query_Failed and
Unsupported are not silently converted to unit scale. The query is scalar-only,
with no text Provider work under DR/WF. XCB captures its coherent configured
factor/source under its existing pool lock; the other currently unit-policy
backends explicitly report that policy, not an unimplemented OS accessibility
setting.

The capture belongs to the exact Session, constructing Window identity and a
checked, nonwrapping Display lifetime generation. Publication revalidates that
provenance before native handle allocation. Replacement rejects this creation;
there is no automatic retry. A same-generation settings change does not rewrite
the already captured initial-size decision. The first accepted actual Surface
observation takes over typography and invalidates layout if its factor differs,
even when it equals the previous unobserved default.

For this initial logical measurement, display normalization is one and font
scale equals the captured logical text factor. This is not a fabricated
Surface_Configuration, native extent, raster density or presentation-valid
cache. Later native changes do not automatically resize About.
