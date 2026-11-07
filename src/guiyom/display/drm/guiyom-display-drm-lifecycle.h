#ifndef GUIYOM_DISPLAY_DRM_LIFECYCLE_H
#define GUIYOM_DISPLAY_DRM_LIFECYCLE_H

#include <stdint.h>
#include <string.h>

#define GUIYOM_DRM_CLEANUP_ORDER_SLOTS 24U

enum guiyom_drm_raster_callback_result {
    GUIYOM_DRM_RASTER_OK = 0,
    GUIYOM_DRM_RASTER_BUDGET_REJECTED = 1,
    GUIYOM_DRM_RASTER_CONTRACT_FAILURE = 2
};

enum guiyom_drm_lifecycle_state {
    GUIYOM_DRM_LIFECYCLE_EMPTY = 0,
    GUIYOM_DRM_LIFECYCLE_DEVICE_OPENED = 1,
    GUIYOM_DRM_LIFECYCLE_RESOURCES_SELECTED = 2,
    GUIYOM_DRM_LIFECYCLE_PREVIOUS_STATE_SAVED = 3,
    GUIYOM_DRM_LIFECYCLE_BUFFER_0_READY = 4,
    GUIYOM_DRM_LIFECYCLE_BUFFER_1_READY = 5,
    GUIYOM_DRM_LIFECYCLE_MODESET_ACTIVE = 6,
    GUIYOM_DRM_LIFECYCLE_INPUT_READY = 7,
    GUIYOM_DRM_LIFECYCLE_RUNNING = 8,
    GUIYOM_DRM_LIFECYCLE_FAILED = 9,
    GUIYOM_DRM_LIFECYCLE_CLEANING = 10,
    GUIYOM_DRM_LIFECYCLE_CLEANED = 11
};

enum guiyom_drm_startup_stage {
    GUIYOM_DRM_STAGE_NONE = 0,
    GUIYOM_DRM_STAGE_CONTEXT_ALLOCATION = 1,
    GUIYOM_DRM_STAGE_DEVICE_OPEN = 2,
    GUIYOM_DRM_STAGE_RESOURCES_QUERY = 3,
    GUIYOM_DRM_STAGE_OUTPUT_SELECTION = 4,
    GUIYOM_DRM_STAGE_PREVIOUS_CRTC_QUERY = 5,
    GUIYOM_DRM_STAGE_PREVIOUS_CONNECTORS = 6,
    GUIYOM_DRM_STAGE_BUFFER_0 = 7,
    GUIYOM_DRM_STAGE_BUFFER_1 = 8,
    GUIYOM_DRM_STAGE_INITIAL_MODESET = 9,
    GUIYOM_DRM_STAGE_UDEV = 10,
    GUIYOM_DRM_STAGE_LIBINPUT = 11,
    GUIYOM_DRM_STAGE_SEAT_ASSIGNMENT = 12,
    GUIYOM_DRM_STAGE_XKB_CONTEXT = 13,
    GUIYOM_DRM_STAGE_XKB_KEYMAP = 14,
    GUIYOM_DRM_STAGE_XKB_STATE = 15,
    GUIYOM_DRM_STAGE_MASTER_CHECK = 16
};

enum guiyom_drm_cleanup_operation {
    GUIYOM_DRM_CLEANUP_NONE = 0,
    GUIYOM_DRM_CLEANUP_FREE_RESOURCES = 1,
    GUIYOM_DRM_CLEANUP_XKB_STATE = 2,
    GUIYOM_DRM_CLEANUP_XKB_KEYMAP = 3,
    GUIYOM_DRM_CLEANUP_XKB_CONTEXT = 4,
    GUIYOM_DRM_CLEANUP_LIBINPUT = 5,
    GUIYOM_DRM_CLEANUP_UDEV = 6,
    GUIYOM_DRM_CLEANUP_DRAIN_FLIP = 7,
    GUIYOM_DRM_CLEANUP_RESTORE_CRTC = 8,
    GUIYOM_DRM_CLEANUP_BUFFER_1_UNMAP = 9,
    GUIYOM_DRM_CLEANUP_BUFFER_1_REMOVE_FB = 10,
    GUIYOM_DRM_CLEANUP_BUFFER_1_DESTROY = 11,
    GUIYOM_DRM_CLEANUP_BUFFER_0_UNMAP = 12,
    GUIYOM_DRM_CLEANUP_BUFFER_0_REMOVE_FB = 13,
    GUIYOM_DRM_CLEANUP_BUFFER_0_DESTROY = 14,
    GUIYOM_DRM_CLEANUP_SAVED_CONNECTORS = 15,
    GUIYOM_DRM_CLEANUP_SAVED_CRTC = 16,
    GUIYOM_DRM_CLEANUP_CLOSE_DEVICE = 17,
    GUIYOM_DRM_CLEANUP_CONTEXT_STORAGE = 18
};

enum guiyom_drm_ownership_bit {
    GUIYOM_DRM_OWN_CONTEXT = UINT64_C(1) << 0,
    GUIYOM_DRM_OWN_DEVICE = UINT64_C(1) << 1,
    GUIYOM_DRM_OWN_RESOURCES = UINT64_C(1) << 2,
    GUIYOM_DRM_OWN_SAVED_CRTC = UINT64_C(1) << 3,
    GUIYOM_DRM_OWN_SAVED_CONNECTORS = UINT64_C(1) << 4,
    GUIYOM_DRM_OWN_BUFFER_0_DUMB = UINT64_C(1) << 5,
    GUIYOM_DRM_OWN_BUFFER_0_FB = UINT64_C(1) << 6,
    GUIYOM_DRM_OWN_BUFFER_0_MAP = UINT64_C(1) << 7,
    GUIYOM_DRM_OWN_BUFFER_1_DUMB = UINT64_C(1) << 8,
    GUIYOM_DRM_OWN_BUFFER_1_FB = UINT64_C(1) << 9,
    GUIYOM_DRM_OWN_BUFFER_1_MAP = UINT64_C(1) << 10,
    GUIYOM_DRM_OWN_MODESET = UINT64_C(1) << 11,
    GUIYOM_DRM_OWN_UDEV = UINT64_C(1) << 12,
    GUIYOM_DRM_OWN_LIBINPUT = UINT64_C(1) << 13,
    GUIYOM_DRM_OWN_XKB_CONTEXT = UINT64_C(1) << 14,
    GUIYOM_DRM_OWN_XKB_KEYMAP = UINT64_C(1) << 15,
    GUIYOM_DRM_OWN_XKB_STATE = UINT64_C(1) << 16
};

struct guiyom_drm_test_plan {
    int enabled;
    int fail_stage;
    int fail_code;
    int poll_failure_code;
    int force_flip_pending;
    uint64_t cleanup_failure_mask;
    uint64_t buffer_size_extra;
};

struct guiyom_drm_diagnostic {
    int lifecycle_state;
    int primary_failure_stage;
    int primary_failure_code;
    int first_cleanup_failure_code;
    uint64_t acquired_mask;
    uint64_t released_mask;
    uint64_t cleanup_failure_mask;
    uint64_t cleanup_order_0;
    uint64_t cleanup_order_1;
    uint64_t cleanup_order_2;
    int cleanup_order_count;
    int rollback_order_start;
    int flip_drain_result;
    int restore_attempted;
    int restore_result;
    uint64_t unreleased_mask;
};

struct guiyom_drm_lifecycle_tracker {
    struct guiyom_drm_test_plan plan;
    struct guiyom_drm_diagnostic diagnostic;
    uint64_t live_mask;
};

static inline uint64_t guiyom_drm_cleanup_mask(
    enum guiyom_drm_cleanup_operation operation)
{
    if (operation <= GUIYOM_DRM_CLEANUP_NONE || operation > 63) {
        return 0;
    }
    return UINT64_C(1) << ((unsigned int) operation - 1U);
}

static inline void guiyom_drm_tracker_initialize(
    struct guiyom_drm_lifecycle_tracker *tracker,
    const struct guiyom_drm_test_plan *plan)
{
    memset(tracker, 0, sizeof(*tracker));
    tracker->diagnostic.lifecycle_state = GUIYOM_DRM_LIFECYCLE_EMPTY;
    if (plan != NULL) {
        tracker->plan = *plan;
    }
}

static inline int guiyom_drm_stage_failure(
    const struct guiyom_drm_lifecycle_tracker *tracker,
    enum guiyom_drm_startup_stage stage,
    int fallback_code)
{
    if (!tracker->plan.enabled || tracker->plan.fail_stage != (int) stage) {
        return 0;
    }
    return tracker->plan.fail_code != 0
        ? tracker->plan.fail_code
        : fallback_code;
}

static inline int guiyom_drm_cleanup_failure(
    const struct guiyom_drm_lifecycle_tracker *tracker,
    enum guiyom_drm_cleanup_operation operation,
    int fallback_code)
{
    if (!tracker->plan.enabled ||
        (tracker->plan.cleanup_failure_mask &
         guiyom_drm_cleanup_mask(operation)) == 0) {
        return 0;
    }
    return tracker->plan.fail_code != 0
        ? tracker->plan.fail_code
        : fallback_code;
}

static inline void guiyom_drm_record_primary_failure(
    struct guiyom_drm_lifecycle_tracker *tracker,
    enum guiyom_drm_startup_stage stage,
    int code)
{
    if (tracker->diagnostic.primary_failure_code == 0) {
        tracker->diagnostic.primary_failure_stage = (int) stage;
        tracker->diagnostic.primary_failure_code = code;
    }
    tracker->diagnostic.lifecycle_state = GUIYOM_DRM_LIFECYCLE_FAILED;
}

static inline void guiyom_drm_record_acquire(
    struct guiyom_drm_lifecycle_tracker *tracker,
    uint64_t ownership)
{
    tracker->diagnostic.acquired_mask |= ownership;
    tracker->live_mask |= ownership;
}

static inline void guiyom_drm_pack_cleanup_operation(
    struct guiyom_drm_diagnostic *diagnostic,
    enum guiyom_drm_cleanup_operation operation)
{
    unsigned int index;
    unsigned int shift;
    uint64_t value;

    index = (unsigned int) diagnostic->cleanup_order_count;
    if (index >= GUIYOM_DRM_CLEANUP_ORDER_SLOTS) {
        return;
    }

    shift = (index % 8U) * 8U;
    value = (uint64_t) ((unsigned int) operation & 0xffU) << shift;
    if (index < 8U) {
        diagnostic->cleanup_order_0 |= value;
    } else if (index < 16U) {
        diagnostic->cleanup_order_1 |= value;
    } else {
        diagnostic->cleanup_order_2 |= value;
    }
    diagnostic->cleanup_order_count++;
}

static inline void guiyom_drm_begin_cleanup(
    struct guiyom_drm_lifecycle_tracker *tracker)
{
    tracker->diagnostic.lifecycle_state = GUIYOM_DRM_LIFECYCLE_CLEANING;
    tracker->diagnostic.rollback_order_start =
        tracker->diagnostic.cleanup_order_count;
}

static inline void guiyom_drm_record_release(
    struct guiyom_drm_lifecycle_tracker *tracker,
    enum guiyom_drm_cleanup_operation operation,
    uint64_t ownership,
    int code)
{
    guiyom_drm_pack_cleanup_operation(&tracker->diagnostic, operation);
    tracker->live_mask &= ~ownership;

    if (code == 0) {
        tracker->diagnostic.released_mask |= ownership;
        return;
    }

    tracker->diagnostic.cleanup_failure_mask |=
        guiyom_drm_cleanup_mask(operation);
    tracker->diagnostic.unreleased_mask |= ownership;
    if (tracker->diagnostic.first_cleanup_failure_code == 0) {
        tracker->diagnostic.first_cleanup_failure_code = code;
    }
}

static inline void guiyom_drm_finish_cleanup(
    struct guiyom_drm_lifecycle_tracker *tracker)
{
    tracker->diagnostic.unreleased_mask |= tracker->live_mask;
    tracker->diagnostic.lifecycle_state = GUIYOM_DRM_LIFECYCLE_CLEANED;
}

#endif
