# Raster Allocation Budget

## Status

Repository implementation and deterministic validation complete; RA-03 native
acceptance remains explicitly deferred. RA-04 remains blocked on that gate.

RA-01 and RA-02 are complete on 2026-09-20. RA-03 implementation is complete: renderer-owned
raster storage, Wayland's fixed SHM composition cache, and DRM's two dumb/scanout
buffers now share one bounded Runtime-generation aggregate reservation authority.
The DRM implementation, Wayland uncertain-cleanup proof, and deterministic
automated evidence are complete; RA-03 now waits only for bounded direct-device DRM
acceptance from an authorized operator session.

**Operator closure gate deferred by the maintainer on 2026-09-21.** When explicitly
resumed, perform the preserved RA-03 direct-device DRM validation in the
Debian/VirtualBox guest: use an active text VT, stop the graphical display manager so
the normal operator can become DRM master through the primary-node open, run
rake drm-acceptance without sudo, require the full startup/redraw/teardown/CRTC
restoration pass, then restart the display manager. Do not run or weaken this gate as
part of unrelated work.

## Goal

Bound Guiyom-owned raster memory by an explicit backend-neutral Runtime-generation
budget without confusing physical extent limits with memory limits.

The final contract shall cover both:

- renderer-owned fixed frame slots; and
- backend-owned composition/presentation raster buffers.

MAX_RENDER_FRAME_EXTENT remains a physical raster/presentation dimension bound.
It is not, and must not become, a byte budget.

Image decode/resource budgets are separate owners with separate failure models and
must not be silently merged into this runtime raster budget.

## Architectural Placement

- **DCTR** transports no budget semantics and gains no unbounded payload or queue.
- **LCBS** Widget/Window logical state does not own raster accounting.
- **EBRA** renderer and Display/native allocation owners consume the budget at their
  concrete storage lifetime boundaries.
- One Guiyom.Runtime generation owns one aggregate budget control. All Sessions
  from that Runtime borrow that same authority through their existing exact
  generation Session lease.
- No process-global mutable counter, new manager, task, timer, registry, or polling
  loop is introduced. RA-02 keeps one bounded intrusive FIFO of Session-owned waiters
  inside the existing Budget_Control; it adds no heap node or parallel lifetime owner.
- Guiyom.Raster_Allocation is Ada implementation/SAL-closure infrastructure, not
  Ada SDK. The SDK verifier classifies it implementation-only while allowing its
  spec in the standalone-library closure required by Runtime's private
  representation.

Ada remains the implementation language for checked arithmetic, protected aggregate
accounting, reservation fencing, and rollback/retirement ownership. C is appropriate
only where a native ABI itself supplies allocation facts that Ada cannot know in
advance, such as the DRM dumb-buffer ioctl boundary.

## Failure Model

The completed design preserves these rules:

1. zero or otherwise invalid Runtime configuration is rejected before provider
   acquisition;
2. width, height, pixel count, row bytes, buffer bytes, and fixed-buffer totals use
   checked bounded arithmetic;
3. aggregate reserved bytes never exceed the configured Runtime-generation capacity;
4. failed admission changes neither aggregate bytes nor the caller's reservation
   token;
5. reservation tokens are generation-epoch fenced, so stale ownership cannot release
   bytes from a later budget activation;
6. create failure before concrete renderer ownership returns its reservation
   immediately; partial-create cleanup returns bytes only after concrete destruction
   succeeds, and failed destruction retains both ownership and reservation;
7. renderer growth reserves the larger fixed-frame-set bound before resize. Because
   a backend resize may partially change storage before failing, failed growth keeps
   the conservative reservation until the invalid renderer is successfully destroyed;
8. renderer shrink does **not** return bytes merely because logical resize succeeded.
   A completed old frame slot may still be live. Each successful slot reuse proves
   concrete retirement, after which accounting may shrink to the sum of
   max(current-target bytes, actual-live-slot bytes) for all fixed slots;
9. final renderer destruction returns the remaining reservation only after concrete
   factory destruction succeeds. A null renderer with a live reservation is a
   contract violation;
10. Runtime finalization first requires aggregate reservations to reach zero.
    Nonzero bytes terminally quarantine the Runtime before provider references are
    released;
11. a request larger than the Runtime-generation capacity fails immediately as
    Budget_Limit_Exceeded and is never queued, because no capacity return can make it
    admissible;
12. temporary aggregate exhaustion is distinct from allocator Storage_Error. The
    requester registers its exact Session-owned waiter in the existing Budget_Control,
    releases the Display resource lease, and sleeps without consuming the generic
    one-shot allocation retry. Capacity return provisionally reserves bytes for the
    FIFO head before wakeup, so retry cannot lose its admitted capacity;
13. waiter admission is bounded by MAX_RUNTIME_SESSIONS, currently 1,024. Capacity
    return inspects only the FIFO head, keeping protected-state work O(1) and preventing
    younger small requests from starving an older large request. Teardown cancellation
    removes a queued waiter or returns an unconsumed provisional grant before wake/join;
14. rejection diagnostics saturate rather than wrap, and no failure falls back to an
    unbounded allocation, timer, polling, or blind capacity-return retry path.

For native APIs that reveal final pitch/size only as part of allocation, RA-03 must
document the safe provisional-admission and immediate rollback strategy before code
is accepted. Do not pretend a lower-bound estimate is an exact pre-allocation
guarantee.

## RA-01. Shared Contract and Renderer Frame-Set Preflight

Status: complete on 2026-09-20 at commit 68984e2.

Implemented:

- Guiyom.Runtime.Configuration owns raster_allocation_byte_budget for one Runtime
  generation. The current default is 1 GiB and zero is invalid before provider
  acquisition.
- Default Runtime owners pass the same configuration through Unix, Windows, Cocoa,
  and the Android stub path without mutable global state.
- Guiyom.Raster_Allocation provides allocation-free backend-neutral checked packed
  and explicit-strided arithmetic. Failure returns zeroed metrics rather than
  partial values.
- Display Resource Pool initially applied the configured limit to each renderer's
  fixed MAX_FRAMES_IN_FLIGHT RGBA frame set before create/resize.
- The contract deliberately did not reinterpret the existing 16,384-axis extent
  ceiling as memory accounting.

RA-01 validation recorded 111 suites / 874 cases / 4,516 assertions under Xvfb,
with 109 suites and 4,515 assertions passing. Its only failures were the unchanged
Tests.Theme_Control_Metrics Round_Rect baseline and Tests.Thread_Stress native-size
prerequisite.

RA-01 was intentionally only a per-owner preflight; RA-02 replaced the copied
per-Display byte value with shared aggregate reservation ownership.

## RA-02. Runtime-Generation Aggregate Reservation

Status: complete on 2026-09-20.

### Runtime owner and fencing

- Guiyom.Runtime owns one Budget_Control directly in its generation Context.
- Budget_Control uses one protected state with fixed capacity, reserved bytes,
  monotonic activation epoch, saturating rejection count, and an intrusive bounded
  FIFO of waiters. The queue allocates no nodes: each Session owns exactly one Waiter.
- Session initialization borrows the exact Budget_Control only while its existing
  Runtime Session lease matches owner and generation. Runtime Session admission and
  raster waiter admission share MAX_RUNTIME_SESSIONS (currently 1,024) as their fixed
  upper bound.
- Each Display binds that borrowed authority before any resource exists; each
  Window resource holds only the borrowed authority plus its own limited
  Reservation token.
- Multiple Sessions from one Runtime therefore contend on the same protected
  aggregate count without a process-global registry.
- A later Runtime activation advances the budget epoch. Token release/resize with
  a stale epoch is rejected before aggregate state changes.

### Renderer lifetime accounting

- Initial renderer create reserves the complete four-slot packed target bound before
  factory allocation.
- Aggregate exhaustion raises the internal Budget_Exhausted signal before factory
  create or renderer resize.
- Growth computes the exact mixed-slot upper bound before backend resize: for
  every fixed frame slot it reserves max(current concrete slot bytes, proposed
  target slot bytes), then sums those bounds. This covers shrink-then-grow
  transitions where older large slots coexist with a newer medium target and the
  required peak is larger than either whole-frame-set total alone.
- If resize fails after growth admission, the reservation remains enlarged because
  the renderer contract permits partial backend storage change. The next recovery
  must destroy that invalid renderer before a fresh reservation/create.
- Logical shrink retains the old conservative reservation. After each successful
  draw, Resource Pool observes all concrete slot extents and the current target.
  It releases only bytes proven retired by successful slot reuse.
- Renderer.begin_frame now documents the storage replacement contract needed by
  aggregate accounting: previous slot storage retires before replacement storage
  could exceed the greater old/current target extent, and successful return publishes
  truthful concrete slot dimensions.
- Final renderer destruction releases accounting only after factory destruction
  reports success. Failed create rollback or final destroy retains reservations
  whenever concrete renderer ownership remains.
- Pool teardown rejects the impossible renderer-null/reservation-live combination
  and clears its borrowed budget pointer only after all resources have been
  successfully retired.
- Normal steady-state draw reconciliation performs only checked local extent
  arithmetic and token reads. It does not snapshot or lock the Runtime-wide budget;
  the protected aggregate authority is entered only when reservation ownership
  actually changes (reserve/grow/shrink/release).

### Admission and retry policy

- Budget_Exhausted is deliberately separate from Storage_Error. A request larger than
  the complete Runtime-generation capacity is Budget_Limit_Exceeded and fails
  immediately without queueing.
- On temporary aggregate exhaustion, Session cb_render releases its Display resource
  lease before sleeping on the Session-owned Waiter already registered by the failed
  admission. It retries the same immutable renderer job only after capacity return
  provisionally reserves that exact request; the existing generic one-shot allocator
  retry remains untouched.
- Capacity return considers only the FIFO head. If the head does not yet fit, no
  younger request bypasses it. This intentionally prefers bounded O(1) protected-state
  work and starvation freedom over transient byte-utilization maximization.
- One Budget_Control therefore owns a bounded intrusive wait queue but no separate
  waiter manager or registry. Waiter storage belongs to Sessions, admission is capped
  by MAX_RUNTIME_SESSIONS, and no queue operation allocates memory.
- Teardown/recovery cancellation removes a queued waiter or returns an unconsumed
  provisional grant before waking/joining the renderer worker. Obsolete immutable work
  uses the same exact abandonment path.
- Renderer worker classification keeps Budget_Exhausted distinct and alive; no timer,
  polling loop, self-signaled retry, or blind capacity-return retry is introduced.

### Runtime teardown

- Runtime initialization activates the aggregate budget before publishing Ready.
- Failed initialization deactivates it before provider ownership is released.
- Runtime finalization deactivates the budget before provider release and refuses
  deactivation while reserved bytes remain.
- Nonzero reservation at finalize is a terminal contract failure: Runtime stays
  quarantined in Closing/faulted state and provider release is not attempted.

### Deterministic evidence

Coverage now proves:

- aggregate exact-boundary reserve/reject/grow/shrink/release transactions;
- 100,000 reserve/grow/shrink/release cycles with exact zero final accounting and
  no diagnostic drift;
- stale epoch release rejection and monotonic reactivation fencing;
- FIFO capacity-return fairness: an older request that does not yet fit blocks younger
  smaller requests, then receives the first provisional grant once it fits;
- blocked-task wakeup only after exact provisional admission, with no polling;
- queued-waiter cancellation and granted-waiter cancellation returning provisional
  capacity exactly;
- fixed waiter admission at MAX_RUNTIME_SESSIONS with exact cleanup to zero;
- two Sessions borrowing one Runtime budget and observing each other's reservations;
- multiple Windows whose individual frame sets fit but whose aggregate does not;
- budget rejection before renderer create/resize;
- capacity reuse after another owner is concretely destroyed;
- logical shrink retaining old live slots and returning each retired-slot delta only
  after successful reuse;
- partial shrink followed by growth, proving the mixed old-large/new-medium slot peak
  is reserved before resize rather than undercounted by whole-frame-set comparison;
- create failure before ownership, partial-create rollback success, partial-create
  cleanup failure, resize failure, invalid-renderer recovery, final destroy failure,
  and successful retry destruction;
- Runtime-generation configuration reset/reactivation and terminal quarantine when
  finalization sees live raster bytes before provider release.

### Validation

- canonical rake test-build prepared the required Clair generated configuration and
  then stopped only at the existing protected Skia args.gn write boundary; no
  permission/ACL workaround was attempted;
- direct debug warning-as-error full unit-test build/link after the FIFO fairness
  refinement: PASS, including recompilation of Guiyom.Raster_Allocation and its tests;
- release warning-as-error production object graph compile-only: PASS;
- release warning-as-error full unit-test graph compile-only: PASS;
- debug demo aggregate-library build/bind/link: PASS from the completed RA-02 build
  sequence after classifying Guiyom.Raster_Allocation as implementation-only SAL
  closure;
- release demo compile-only: PASS from the completed RA-02 build sequence;
- rake verify-ada-sdk-interface: PASS;
- rake verify-theme-boundaries: PASS;
- generated debug test-skia executable smoke: PASS;
- isolated Raster_Allocation regression: 1 suite / 11 cases / 28 assertions, all PASS,
  including 100,000 accounting cycles, FIFO fairness, blocked wakeup, cancellation,
  and the fixed waiter bound;
- File_Dialog_Native teardown isolation after two transient integrated-run failures:
  five fresh-Xvfb runs, 18 cases / 40 assertions each, all PASS;
- final clean debug Xvfb regression: 111 suites / 885 cases / 4,568 assertions,
  109 suites pass and 4,567 assertions pass. The only failures remain the unchanged
  Tests.Theme_Control_Metrics missing-Round_Rect baseline and Tests.Thread_Stress
  native-size prerequisite;
- git diff --check: PASS before final roadmap/diff review.

No native desktop acceptance is required for RA-02 because it changes backend-neutral
renderer accounting without changing a native backend allocation owner. Native/backend
acceptance becomes relevant in RA-03.

## RA-03. Backend Composition Buffers

Status: Wayland SHM and DRM accounting implementations are complete. The
remaining direct-device DRM acceptance is deferred by the maintainer; resume
only through the operator procedure below when explicitly reactivated.

Move concrete backend raster owners onto the same Runtime-generation reservation
authority without changing their native lifetime model.

Initial known owners:

- Wayland decorated SHM cache: four fixed composition buffers;
- DRM scanout: two dumb buffers using native pitch/size ownership.

### Wayland checkpoint

One Surface now owns one aggregate reservation for its fixed four-slot SHM composition
cache. Before any initial SHM allocation or growth, admission reserves the sum of each
slot's max(concrete live bytes, proposed target bytes). This prevents partial
allocation from escaping the Runtime budget and covers mixed old/new slot generations
during resize.

Display backend work never sleeps on the Session renderer waiter channel. Temporary
aggregate exhaustion joins the existing bounded FIFO only long enough to preserve its
fairness rule, withdraws the backend-local stack waiter synchronously, and terminally
reports the allocation failure. No backend waiter owner, task, timer, polling path, or
blind retry was added.

Successful slot retirement reconciles the Surface reservation only after native
storage is concretely gone. Successful allocation rollback drops target-only capacity
and retains bytes still owned by other slots. munmap failure and ambiguous close
failure retain the affected size and aggregate reservation; an anomalous native
failure that yields errno zero is normalized to INTERNAL_ERROR rather than being
misclassified as successful cleanup. Final Surface destruction releases the aggregate
reservation only after all four cache entries retire successfully. Otherwise the
Surface ownership and reservation remain live so Runtime teardown quarantines the
generation instead of advertising uncertain bytes as free.

Wayland validation:

- canonical rake test-build again reaches only the existing protected Skia args.gn
  write boundary after generated Clair configuration is prepared; no permission
  workaround was used;
- direct debug warning-as-error full unit-test build/link: PASS;
- release warning-as-error production object graph compile-only: PASS;
- release warning-as-error full unit-test graph compile-only: PASS;
- rake verify-ada-sdk-interface: PASS;
- rake verify-theme-boundaries: PASS;
- generated debug test-skia smoke: PASS;
- isolated Wayland contracts: 1 suite / 22 cases / 150 assertions, all PASS, including
  exact synchronous reserve/grow/shrink/release, immediate waiter withdrawal on
  aggregate exhaustion, capacity reuse, and exact zero retirement;
- the first integrated Xvfb run encountered the already-observed transient
  File_Dialog_Native teardown failure and dependent Font/Profile count fallout;
  a fresh rerun completed at 111 suites / 886 cases / 4,574 assertions with
  109 suites and 4,573 assertions passing. Its only failures are the unchanged
  Tests.Theme_Control_Metrics missing-Round_Rect baseline and
  Tests.Thread_Stress native-size prerequisite;
- git diff --check: PASS after roadmap synchronization.

### DRM checkpoint

The two DRM scanout buffers now own independent Runtime-generation reservations.
CREATE_DUMB has no invented pitch or alignment upper bound. Before entering the native
allocation, the known packed minimum (width * 4 * height) must fit and the budget
atomically claims all capacity that is currently unreserved. This provisional claim
never queues and never bypasses an older FIFO waiter. It deliberately prevents any
other Guiyom raster owner from consuming bytes while the kernel-reported final size is
unknown.

Immediately after CREATE_DUMB, the backend validates the returned pitch/size and
size_t representability. The provisional token then shrinks transactionally to the
exact kernel-reported byte count. If the exact size is larger than the provisional
claim, startup records the primary allocation failure and destroys the newly acquired
native buffer before accounting is reconciled. The second scanout repeats the same
rule against the capacity remaining after the first buffer's exact shrink.

The C boundary uses two exception-contained Ada callbacks: one claims all currently
available capacity after checking the known minimum, and one commits the reported
exact size. Cleanup reconciliation consumes the existing native ownership diagnostic:
a certainly retired buffer releases its reservation, while any unreleased framebuffer,
mapping, or dumb-buffer ownership retains the entire corresponding reservation so
Runtime finalization quarantines uncertain bytes instead of advertising them as free.
No new manager, task, timer, polling path, waiter owner, or process-global raster state
was added.

Deterministic DRM test mode can increase the kernel-reported buffer size without
hardware. Coverage proves exact two-buffer accounting, exact zero retirement,
final-size growth beyond provisional capacity with complete native/accounting rollback,
and a dumb-buffer destroy failure that retains exactly the affected scanout
reservation. Guiyom.Raster_Allocation.try_reserve_available separately proves that
the provisional all-available claim is atomic, rejects a known minimum beyond
capacity, cannot bypass an older FIFO waiter, and shrinks exactly to the final native
size.

DRM automated validation on 2026-09-21:

- isolated Display_DRM_Provider: 1 suite / 25 cases / 159 assertions, all PASS;
- isolated Raster_Allocation: 1 suite / 12 cases / 34 assertions, all PASS;
- fresh Xvfb regression: 111 suites / 888 cases / 4,585 assertions, with 109 suites
  and 4,584 assertions passing; the only failures are the unchanged
  Tests.Theme_Control_Metrics missing-Round_Rect baseline and Tests.Thread_Stress
  native-size prerequisite;
- release warning-as-error compilation of every RA-03-changed production and test
  unit: PASS;
- rake verify-ada-sdk-interface: PASS;
- rake verify-theme-boundaries: PASS;
- generated debug test-skia smoke: PASS;
- git diff --check: PASS before roadmap synchronization.

The earlier whole-graph Clair Event_Loop API blocker is closed. Inspection showed
that the flat callback contract was already committed in Clair at 0312e0b; only
Clair backend implementation work remained modified. Guiyom migrated its Linux/FreeBSD
Session, XCB, Wayland, and test consumers from borrowed handler interfaces to the
committed callback plus System.Address context contract without changing owner
lifetimes. Validation after that migration:

- debug warning-as-error production graph: PASS;
- debug warning-as-error unit-test graph: PASS;
- debug warning-as-error Scroll Bar cadence-stress graph: PASS;
- release warning-as-error production graph: PASS;
- release warning-as-error unit-test graph: PASS;
- release warning-as-error Scroll Bar cadence-stress graph: PASS;
- canonical debug unit-test bind/link through the Rake-owned GPR arguments: PASS;
- isolated Display_XCB after one transient Xvfb connection failure:
  1 suite / 23 cases / 114 assertions, all PASS;
- final fresh Xvfb regression: 111 suites / 888 cases / 4,585 assertions, with
  109 suites and 4,584 assertions passing; only the unchanged Theme_Control_Metrics
  missing-Round_Rect and Thread_Stress native-size baselines remain;
- rake verify-ada-sdk-interface: PASS;
- rake verify-theme-boundaries: PASS.

The Wayland cleanup-retention closure proof is now deterministic. The private
Cached_Buffer/Surface_Context representation moved from the parent body to the parent
private part only, so the existing Tester child can construct a synthetic Surface
without a production test branch or public API change. The test reserves 64 bytes,
marks one cache slot's cleanup ownership uncertain, and calls the real
destroy_native_window path with no live Wayland connection. Native destruction raises
before Surface_Context release, and the test observes the exact 64-byte reservation
still active before explicitly cleaning its fixture.

Validation after this proof:

- canonical rake test-build again stops only at the protected Skia args.gn write
  boundary; no permission or ACL workaround was attempted;
- direct debug warning-as-error unit-test graph build/bind/link: PASS;
- fresh Xvfb regression: 111 suites / 889 cases / 4,586 assertions, with 109 suites
  and 4,585 assertions passing; only the unchanged Theme_Control_Metrics
  missing-Round_Rect and Thread_Stress native-size baselines remain;
- release warning-as-error unit-test graph compile-only: PASS;
- release bind succeeds, while final link cannot run because release Skia archives are
  absent behind the same protected Skia build boundary;
- rake verify-ada-sdk-interface: PASS;
- rake verify-theme-boundaries: PASS;
- git diff --check: PASS before roadmap synchronization.

A maintained direct-device fixture now owns the remaining native check. The
drm-acceptance Rake task instantiates Runtime.Default_Generic directly with the DRM
Provider and Skia Rendering Profile, so Unix Default Runtime selection remains
unchanged. It creates one fullscreen DRM Window, schedules 120 bounded Label redraw
opportunities at 50 ms cadence, then finalizes the Session and requires retained
diagnostics to show zero backend/callback/notification failures, successful pending-
flip drain, successful CRTC restoration, no cleanup failure, and no unreleased native
ownership. The task checks GUIYOM_DRM_DEVICE (default /dev/dri/card0) for operator
readability before build/run and never changes permissions.

Fixture validation without opening DRM hardware:

- Rake task discovery exposes drm-acceptance and drm-acceptance-build;
- direct debug warning-as-error fixture compile/bind/link: PASS;
- direct release warning-as-error fixture compile-only: PASS;
- the linked debug executable has a non-executable GNU_STACK (RW, not RWE);
- rake verify-ada-sdk-interface: PASS;
- rake verify-theme-boundaries: PASS;
- git diff --check: PASS before roadmap synchronization;
- invoking rake drm-acceptance through Sonbal fails closed before native execution
  because /dev/dri/card0 is not readable by the Sonbal account.

Direct-device DRM acceptance therefore remains intentionally outside the Sonbal
security boundary. /dev/dri/card0 exists, but the Sonbal account is not in video or
render, the device ACL grants the operator account rather than Sonbal, and
test -r /dev/dri/card0 fails. No ACL, group, ownership, or privilege workaround was
attempted.

The first authorized Debian/VirtualBox operator run on 2026-09-21 built and linked the
fixture successfully and passed the Rake device-readability gate, but real native
startup failed before the redraw exercise. After startup diagnostics were exposed, the
second run reported stage 9 (Initial_Modeset), code -13 (EACCES), cleanup 0, and
unreleased 0. The VM exposes vmwgfx on card0, card0-Virtual-1 is connected with modes,
and GNOME Shell/Xwayland is active. Linux DRM modeset operations require the calling
primary-node file to be the current DRM master, so this evidence identifies compositor
master ownership rather than raster-budget exhaustion, cleanup failure, or missing
device permission.

The backend now fails earlier and more cheaply. Immediately after the primary node is
opened it checks drmIsMaster; if another display server owns the device it reports the
new DRM_Master_Check startup stage with EACCES before resource discovery and before
either dumb/scanout buffer can be allocated. It deliberately does not call drmSetMaster
to seize ownership. Existing numeric startup stages 1 through 15 are unchanged and the
new check is stage 16. Injected startup-stage coverage now includes this stage; the
isolated Display_DRM_Provider suite passes 25 cases / 160 assertions. The debug
acceptance fixture relinks successfully and the changed production/test units compile
warning-as-error in release mode.

### Exact remaining RA-03 work

1. in the Debian/VirtualBox guest, switch to an active text VT, log in as the normal
   operator, stop the graphical display manager so GNOME/Mutter releases DRM master,
   and rerun rake drm-acceptance without sudo; the Rake readability guard must still
   pass for that active operator session;
2. require the fixture to complete both scanout buffers, bounded redraw/page-flip
   exercise, teardown, pending-flip drain, and CRTC restoration without diagnostics;
3. preserve the PASS/failure evidence, restart the display manager after the native
   check, and only after a successful direct-device run declare RA-03 complete and
   enter RA-04.

Backend-local hard-coded memory caps are not an acceptable substitute for the shared
Runtime budget. Do not broaden this slice to XCB/Windows/Cocoa unless inspection proves
that Guiyom itself owns additional persistent raster storage there.

## RA-04. Closure

Status: blocked on RA-03.

Before closing this roadmap:

- run debug/release warning-as-error builds and applicable full regression;
- stress aggregate renderer + composition-buffer allocation and lifecycle churn;
- validate maintained native backends whose composition ownership changed;
- transfer the surviving budget/lifetime contract into normative architecture
  documentation;
- remove this roadmap from the active portfolio once no resumable implementation
  work remains.
