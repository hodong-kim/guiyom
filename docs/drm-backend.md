# DRM Display Backend

## Scope

The DRM backend is a direct-display provider for Linux and FreeBSD systems that
expose legacy DRM/KMS dumb-buffer and page-flip interfaces.  It owns one DRM
card, one connected connector, one CRTC, and one fullscreen Guiyom Window per
Display instance.

The backend uses host-readable XRGB8888 dumb buffers.  Rendering remains in the
Guiyom host-raster resource family, and the native backend copies a committed
frame into the inactive scanout buffer before requesting a page flip.

## Runtime Ownership

The host owns a limited `Guiyom.Display.DRM.Provider_Owner`.  It creates the DRM
Provider object, lends a borrowed Provider access to Runtime, and destroys the
object only after all acquired Runtime references and Session-created Display
instances have been released.  Runtime never owns Provider object storage.

Distinct DRM owners create distinct Provider objects even though those objects
publish the same stable DRM Provider identity.  Each Display instance records
the exact Provider object that created it; a foreign Provider Factory cannot
prepare or release that instance.

The explicit-owner contract was validated on 2026-07-26 by the full
warning-as-error build and regression suite: 59 of 59 suites passed, 320 cases
executed, and 1,575 of 1,575 assertions passed with no failures, errors, or
diagnostics.

All DRM, KMS, libinput, udev, and XKB resources are created, used, and released
inside the Display backend task.  Ada callbacks receive the owning Display
Context address, not the native C context address.  No callback may propagate an
exception across the C boundary.

Startup publishes success only after all of the following have succeeded:

1. open the DRM device
2. select a connected connector, mode, encoder, and unused CRTC
3. save the previous CRTC state and connector set
4. create and map both dumb buffers
5. perform the initial modeset
6. initialize libinput and XKB state

Any failure rolls back all successfully acquired resources in reverse order.
Shutdown first drains an outstanding page flip, then releases input ownership,
restores the previous CRTC state, then releases framebuffer and mapping,
dumb-buffer, DRM-object, and file descriptor ownership.  Cleanup is attempted
exactly once;
a failed release remains visible as unreleased ownership in the lifecycle
snapshot rather than being retried after the native context is destroyed.

## Lifecycle Diagnostics

The backend preserves a task-safe snapshot containing the primary startup or
presentation failure, acquired and released ownership masks, cleanup failures,
page-flip drain and CRTC restore results, and any ownership that could not be
released.  Cleanup failures never replace the primary failure.

Display teardown follows the sole-Factory preparation and exact-instance
receipt contract in [Display Provider Ownership](architecture/display-provider-ownership.md#display-instance-contract).
The validated Factory attempts shutdown once and captures final live diagnostics;
Session does not precede it with another shutdown. An exception reports Unknown,
retaining the instance and dependent ownership under Session quarantine rather
than retrying partial native destruction or freeing storage. A known-retained
storage result retries storage release without repeating successful preparation.

Shutdown failure and diagnostic-capture failure remain distinct observations.
The bounded final summary preserves Factory attempt/failure counts, native
cleanup results and the capture-failed bit. Successful preparation captures this
summary before instance storage is consumed. These diagnostics do not authorize
another shutdown attempt or prove reclamation after an Unknown outcome.

Fatal backend state is sticky and does not depend on a Window handle or a
successful Event Queue enqueue.  The backend signals the queue event descriptor
once after a notification failure, and Session consumes one terminal-failure
generation only after a live recovery task owner has been established.  Recovery
task allocation, activation, and start failure leave the fatal generation
pending for a later processing opportunity.  A transient replacement creation,
startup, or renderer-restart failure retains the same recovery task and retries
the complete reconnect on its next periodic Session processing opportunity,
independent of ordinary event FIFO admission; it does not depend on observing
the acknowledged fatal generation again. The shared scheduling contract is
owned by [Runtime Model](architecture/runtime-model.md).  Recovery ownership ends
only after reconnect and the first restoration-publication result.  Failure
after reconnect transfers only restoration to the bounded pending retry.
Finalization cancels either retry state and cannot release Display, command
transport, or Window/Z-order lifetime during an in-flight transition.  Backend
task exceptions, callback boundary failures, and notification failures use
separate counters.

Deterministic tests use a per-Display native test plan.  The test adapter never
opens hardware and cannot affect another Display instance; production startup
and cleanup continue to call the native DRM, libinput, udev, and XKB operations.

## Device Selection

The backend opens `/dev/dri/card0` by default.  Set `GUIYOM_DRM_DEVICE` to an
absolute DRM card path to select another device:

```sh
GUIYOM_DRM_DEVICE=/dev/dri/card1 ./application
```

The process must have permission to open the card, become DRM master, and access
the selected libinput seat.

## Build Dependencies

Linux and FreeBSD builds require pkg-config metadata for:

- `libdrm`
- `libinput`
- `libudev`
- `wayland-client`
- `xcb`
- `xcb-sync`
- `xkbcommon`
- `xkbcommon-x11`

## Hardware Validation

The maintained operator fixture for the changed scanout lifetime is
rake drm-acceptance. Run it from an authorized direct-device session.
GUIYOM_DRM_DEVICE selects a non-default card. The task never changes device
permissions: it fails before launch when the selected card is not readable by the
current operator. The fixture uses an explicit DRM Runtime rather than changing Unix
Default Runtime selection, creates one fullscreen Window, drives 120 bounded redraw
opportunities at 50 ms cadence, and then requires clean Session teardown with
successful pending-flip drain and CRTC restoration diagnostics.

The direct DRM backend requires its primary-node descriptor to be the current DRM
master before it performs resource discovery or allocates scanout buffers. Immediately
after open it checks drmIsMaster and fails with the dedicated DRM_Master_Check startup
stage when another compositor/display server owns the device. It does not call
drmSetMaster to seize ownership. A normal direct-device acceptance run should therefore
use an active text VT with the graphical display manager stopped, or another operator
environment that already grants the process current DRM-master ownership.

If native startup fails, the DRM initialization exception includes the retained native
startup stage, negative errno-style failure code, first cleanup failure code, and
unreleased ownership mask so an operator run does not collapse distinct
master/modeset/hardware/seat failures into one generic initialization error.

Automated tests cover Provider and Factory ownership, every native startup
stage, reverse exactly-once rollback, cleanup failure diagnostics, sticky fatal
state, and retry after failed startup without opening hardware.  A release claim
additionally requires direct-device validation for:

- Intel, AMD, and virtio DRM drivers
- preferred-mode and first-mode fallback selection
- multiple connected connectors
- repeated startup and shutdown with CRTC restoration
- sustained page flips without reusing a pending scanout buffer
- DRM master loss and device-disconnection failure reporting
- pointer, button, wheel, and keyboard input
- non-default devices selected through `GUIYOM_DRM_DEVICE`
