# Renderer-Visible Resource Ownership

## Scope

This document defines the ownership contract currently implemented for
renderer-visible paragraph and raster-image/SVG resources.  It does not claim
support for glyph-run, font-face, path, shader, or other resource kinds that are
not present in the current renderer command model.

Paragraph and Image/SVG ownership are backend-neutral.  Core Widget, Command,
and Renderer packages retain only explicit resource tokens, immutable Provider
Identity and Resource Family metadata, or borrowed native handles reached from a
live batch-owned token.  Concrete construction and destruction stay behind the
Provider-selected factory or resource release procedure.

The private borrowed Wayland content path does not change these token families
or the Widget/Render_Batch ownership graph. Its Renderer remains owned by the
existing Window Resource. Three DCTR frame roles are distinct from the four
backend SHM cache slots, whose in-flight Resource leases and target self-pin
protect physical lifetime through native release and callback return. Their
[fixed-content retirement contract](runtime-model.md#private-fixed-content-target-integration)
owns detach, role/common consumption and terminal proxy-before-hold ordering;
it does not transfer Renderer ownership to the host or add a render-resource API.

## Ownership graph

```text
Text Layout Provider acquisition
  |
  `- Paragraph control block
       |- live-phase immutable native handle
       |- live-phase immutable Provider Identity
       |- live-phase immutable Resource Family Identity
       |- exact concrete release procedure
       `- reference count
            |- concrete Layout token
            |- temporary Widget draw token
            `- Render_Batch limited-list token
```

A `Paragraph_Reference` is one explicit, non-copyable ownership token.  It has
no `Adjust` or `Finalize` hook.  `create_paragraph`, `acquire`, `append_move`,
`swap`, and `clear` are the only public ownership operations.  Private
control-block retain and release helpers implement those operations without
exposing raw access.  No public raw access to the control block exists.

The provider acquisition is owned once per control block, not once per token.
The last token releases the native handle first and the provider acquisition
second.  A paragraph may outlive a Session only by extending the concrete Text
Layout Provider lifetime that owns its native resource family.

## Flow and responsibility

| Stage | Kind | Responsibility |
| --- | --- | --- |
| Native construction | owned handle | Layout transfers or destroys on failure |
| Control publication | explicit token | Block owns handle and provider |
| Layout current state | explicit token | Layout replaces or clears |
| Widget draw | acquired token | Moved into batch or cleared on failure |
| Batch side list | moved token | Batch clear or shutdown releases |
| Renderer snapshot | borrowed view | Valid while batch token lives |
| Final release | detached cleanup | Native then provider, outside locks |

1. A concrete layout creates a native paragraph and owns it locally.
2. `create_paragraph` acquires the Text Layout Provider and transfers the
   native handle into one control block and one caller-supplied empty token.
3. The concrete layout publishes that token as its current resource.
4. Widget draw asks the backend primitive to acquire an independent token while
   the effective Widget synchronization boundary is held.
5. Batch append moves that token into a non-copyable limited side list.
6. Layout replacement prepares the new resource before publishing it, then
   clears the old layout token.
7. Renderer preflight reads a coherent view while the batch owns
   the list entry.
8. Native draw reads another coherent view from the same batch-owned entry,
   which remains alive throughout validation and drawing.
9. Batch, layout, and Widget cleanup clear only their own explicit tokens.
10. The last releaser detaches the native and provider cleanup state under the
    control mutex, then performs both cleanup operations outside that mutex.

A Window can retain an unsent or rejected Render Batch in its owned paint
cache. That cache owns the batch's paragraph/image tokens even after the child
Widget and Layout have retired. Window finalization must explicitly clear the
cache after child cleanup and before committing logical Window destruction.
Pre-Registry Window construction rollback must clear its locally owned cache
too. This runs before Session Runtime-lease release and Runtime/Provider teardown. The batch has no implicit
finalizer; returning from a failed presentation or destroying the child Layout
does not discharge these independent token obligations.

A `Paragraph_Resource_View` is borrowed data.  Its native handle may be used
only while the token or limited list entry from which it was obtained remains
alive.  The view is coherent because its handle, provider identity, and
resource-family identity remain immutable while the control block is Live.
The final releaser detaches that payload only after the reference count reaches
zero, when no independent ownership token can still observe it.

## Paragraph native execution

A stable native handle and stable layout geometry do not imply physically
immutable native state. Skia paragraph paint lazily populates text-blob caches.
Each existing paragraph control block therefore has an execution mutex separate
from its short reference-count mutex. `Paragraph_Execution_Guard` is limited,
borrows one exact control from a live token/list entry, rejects empty sources
and guard reuse, and releases only that captured control. It adds no resource
owner or implicit finalization. One mutable native paragraph identity must
share that control through token acquisition; adopting the same mutable handle
into independent controls does not share execution exclusion. The Skia producer
creates a fresh native paragraph for each new control.

The source token/list entry must remain alive and unchanged until explicit
`end_execution`. Framework Renderer batch execution guards both plain and
selected paragraph drawing, including all selected-paint passes. Direct raw
Renderer hooks require the same guard when sharing a Guiyom-owned paragraph.
A backend exception releases execution before propagating into resource cleanup.
The current Guiyom.Mutex unlock is a nonallocating protected Boolean assignment.

No reference-count mutex is held while waiting for execution or invoking the
backend. Independent token retain/release and distinct paragraph execution can
progress while one paragraph paints. Code under the execution guard must not
acquire Widget LCBS, construct layouts, or recursively execute the same paragraph.
Token lifetime prevents final native cleanup while the borrowed guard is held.
Geometry operations may execute independently only where the concrete backend
proves their post-layout state safe; the pinned Skia implementation uses stable
shape data and SkOnce-protected UTF mapping.

## Selected paragraph regions

`Draw_Selected_Paragraph` retains the same batch-owned paragraph token as
`Draw_Paragraph`. Its selection region is an owned value vector of 1..4,096
positive, nonoverflowing paragraph-local rectangles. It contains no Layout,
borrowed geometry array, native path, or second paragraph resource. Command
copy/move and Batch swap/clear carry that geometry with the snapshot; caller
mutation cannot alter an admitted region.

Renderer preflight checks region count/geometry and the exact paragraph resource
index, Provider Identity and Resource Family before entering native drawing.
Malformed payloads revoke the frame's target provenance through the ordinary
failed-batch path. Direct concrete Renderer calls also validate the count before
allocating their bounded native temporary.

The native backend clips rectangles to the active viewport before constructing
their union. It paints normal paragraph pixels outside that union, fills the
selection background once, and paints the selected foreground once inside the
union. This avoids per-rectangle paragraph replay and translucent-overlap or
normal-glyph antialias halos. Work is bounded by region size plus at most two
paragraph paint passes. Temporary foreground layers are clipped to the active
viewport, never allocated from unbounded logical region extents. Local paint
objects and scoped canvas restoration contain all state on success and failure;
C++ allocation/other exceptions become the private Renderer implementation's
explicit failure result.

The foreground override deliberately tints all paragraph pixels, including color
glyphs. Glyph shaping, hit testing, and range geometry remain unchanged. An
opaque foreground preserves the original coverage mask; foreground alpha
multiplies that mask. Callers that need native multicolor glyph preservation must
not misdescribe this operation as preserving those colors.

This extends the existing SDK-visible `Render_Commands` and `Renderer` contracts
with one bounded drawing operation. It adds no new installed SDK unit, C API,
Provider/Runtime owner, or asynchronous executor. Renderer implementations provide
`draw_selected_paragraph`; ordinary paragraph drawing is unchanged.

## Image and SVG resource boundary

An image-capable Graphics Provider exposes `Guiyom.Image_Resource_Factory`
through the same exact Provider object.  The factory publishes one
`Image_Reference` containing a control block with the native handle, Provider
Identity, image Resource Family Identity, image kind, exact native release
procedure, one Graphics Provider acquisition, and a resource-local reference
count.  `Guiyom.Widget.Image` stores only the path, backend-neutral token, and
logical dimensions; it imports no concrete Skia package.

Widget-tree binding resolves the factory once from the Runtime-selected Graphics
Provider and propagates only the typed factory pointer plus binding revision while
Widget LCBS is held. Image resource construction and destruction are post-LCBS work. A
staging transition takes one short-lived usage reference on the exact Graphics
Provider that implements the factory, prepares one local candidate, then reacquires
Image LCBS and publishes only when lifecycle, binding revision, and factory identity
still match. Superseded or retiring candidates are released without publication.
The active Image also remembers the exact factory view that produced its current
resource while that resource's own Provider acquisition keeps the exact Provider
object alive. This is a borrowed provenance value, not another owner. If a failed
rebind rolls logical state back to that exact factory while the active resource is
still intact, the Image may advance only its binding/resource revision match and
reuse that resource; rollback does not repeat external file/decode/native work merely
to reconstruct identical ownership.

Each Image serializes resource staging/finalization with one Image-local transition
mutex; this mutex is not Widget LCBS and does not guard ordinary measure, draw, input,
or logical mutation. Publication swaps the active token with the candidate under LCBS,
then releases the detached old token outside LCBS. Structural attach may pre-stage a
child against the prospective parent factory before topology publication; structural
detach first publishes the null binding under LCBS and then releases Image/native
resources outside that boundary. No loader task, queue, manager, or global image
lifetime owner is introduced.

External file admission is bounded by the immutable `Image_Resource_Factory`
contract before expensive work: paths are at most 4 KiB; encoded raster and SVG
inputs are at most 16 MiB and 4 MiB respectively; raster geometry is limited to an
8192 axis, 16,777,216 pixels, and 128 MiB conservative decoded-byte accounting; SVG
container extent is at most 8192 per axis. These are admission ceilings, not cache or
allocation reservations. One synchronous transition has one active resource plus at
most one local unpublished candidate.

Factory loading reports a typed `Load_Result`. Missing/inaccessible assets, malformed
or unsupported data, configured budget rejection, and valid Provider failures are
external controlled outcomes and become `Widget.Image.Image_Load_Error` at the Ada
Widget surface. Allocation exhaustion becomes `Storage_Error`. Only invalid internal
request/resource ownership or impossible Provider/factory invariants are contract
violations and become `Program_Error`. A failed external candidate never publishes
partial resource metadata.

During `draw`, the Widget acquires one independent token by incrementing only the
resource-local control count.  The token is moved into
`Render_Batch.image_resources`; `Draw_Image` and `Draw_SVG` carry only the
side-list index.  `Render_Batch.swap` transfers commands and token ownership
without native or Provider reference churn.  The final token detaches cleanup
state under the resource mutex, releases the native object and then its Graphics
Provider acquisition outside that mutex, and reclaims the control block.

Renderer preflight rejects a null or malformed image snapshot, a command/image
kind mismatch, a Provider Identity different from the renderer's exact graphics
provider, or an unsupported image Resource Family before native drawing begins.
The renderer therefore performs no Runtime/Profile discovery on the hot path and
borrows the native handle only while the batch token is live.

## Concurrency invariants

1. A control-block mutex is reached only through a live explicit token or a
   private list entry that owns the corresponding reference count.  No
   borrowed or public raw control access can reach the mutex.
2. `acquire` increments the count before publishing the target token.
3. Final release cannot race with snapshot from an independent owned token.
4. Each ownership count is either moved or released exactly once.  Moving
   empties the source token, and `clear` on an already-empty token is a no-op.
5. The final releaser detaches exactly-once cleanup state while holding the
   control-block mutex.
6. Native destruction and provider release occur after that mutex is released.
7. Native destructor failure does not prevent provider release or control-block
   reclamation.
8. Reference-count overflow fails before increment and cannot wrap.
9. The renderer performs no Runtime or Rendering Profile lookup while
   validating or drawing a paragraph resource.
10. No global resource lock is added to the render path.  Count changes use
    only the affected control block.  Snapshots copy live-phase immutable
    fields without locking.  The supplying ownership token or list entry
    prevents the control block from entering final release during that copy.
11. `Render_Batch` and its paragraph/image side lists are limited, so
    accidental batch or ownership-list copying is rejected at compile time.
12. Image/SVG Widget-to-batch acquisition changes only the resource-local
    control count.  Native ownership and the Graphics Provider acquisition exist
    once per control block; renderer snapshot reads change neither.
13. Image/SVG renderer preflight validates kind, Provider Identity, and Resource
    Family before entering native drawing.

The same `Paragraph_Reference` or `Image_Reference` variable must not be
concurrently mutated by two tasks.  Independently acquired tokens are distinct
ownership references and may be cleared concurrently.

## Text Layout boundary

`Guiyom.Text_Layout.retain_paragraph_resource` is an NVI that fills a
caller-supplied empty `Paragraph_Reference`.  Its backend primitive is
`acquire_current_paragraph_reference`.  The primitive acquires an independent
token from the implementation's current token while the caller holds the
layout's effective Widget synchronization boundary.  There is no
borrowed-pointer-to-retain interval and no controlled function-return temporary.

## Render Batch and shutdown

`Render_Batch.paragraph_resources` and `Render_Batch.image_resources` are
limited ownership lists.  Commands carry only indices into those side lists.
`append_move` transfers a token without retain/release churn.  `clear` attempts
known cleanup across both resource families and preserves the first failure.
`swap` only transfers command and resource-list ownership between batches and
performs no retain or release operation.

Session shutdown stops and joins renderer workers before clearing Widget
resource bindings and releasing the Runtime lease.  A batch token therefore
remains alive through renderer or backend execution.  An explicit paragraph or
image token retained outside Session-owned objects keeps its exact Text Layout
or Graphics Provider acquisition alive until the token is explicitly cleared or
moved into another owning boundary.
If the bounded Renderer handoff defers a complete candidate for fairness,
Session swaps the batch and all of its tokens back to the submitting Window
cache before returning.  Rejection does not clear, duplicate, or transfer those
tokens.  A later coalesced retry clears that returned cache under Window
ownership and rebuilds the current complete snapshot before handoff.

Because tokens and lists have no implicit finalizer, every owning lifecycle
boundary must call `clear` before storage reclamation.  Renderer reset and stop,
layout finalization, Widget error paths, and deterministic tests exercise those
explicit cleanup points.
