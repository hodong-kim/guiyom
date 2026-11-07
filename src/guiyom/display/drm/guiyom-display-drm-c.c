/* ========================================================================== */
/* guiyom-display-drm-c.c                                                     */
/* Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>                        */
/* STRICTLY CONFIDENTIAL & PROPRIETARY                                        */
/* ========================================================================== */

#include <errno.h>
#include <fcntl.h>
#include <poll.h>
#include <stdint.h>
#include <stdlib.h>
#include <string.h>
#include <sys/mman.h>
#include <unistd.h>

#include <libinput.h>
#include <libudev.h>
#include <xkbcommon/xkbcommon.h>
#include <xkbcommon/xkbcommon-keysyms.h>
#include <xf86drm.h>
#include <xf86drmMode.h>

#include "guiyom-display-drm-lifecycle.h"

#ifndef BTN_LEFT
#define BTN_LEFT 0x110
#define BTN_RIGHT 0x111
#define BTN_MIDDLE 0x112
#endif

extern void guiyom_on_mouse_motion(
    void *context,
    int x,
    int y,
    uint64_t timestamp);
extern void guiyom_on_mouse_button(
    void *context,
    int pressed,
    int button,
    int x,
    int y,
    uint32_t standard_known,
    uint32_t standard_active,
    uint64_t model_known,
    uint64_t model_active,
    uint64_t timestamp);
extern void guiyom_on_mouse_wheel(
    void *context,
    int delta_x,
    int delta_y,
    int x,
    int y,
    uint64_t timestamp);
extern void guiyom_on_key(
    void *context,
    int pressed,
    int code,
    uint32_t keyval,
    uint32_t standard_known,
    uint32_t standard_active,
    uint64_t model_known,
    uint64_t model_active,
    uint64_t timestamp);

extern int guiyom_on_drm_raster_reserve_available(
    void *context,
    int buffer_index,
    uint64_t minimum_amount);
extern int guiyom_on_drm_raster_commit_exact(
    void *context,
    int buffer_index,
    uint64_t exact_amount);

int guiyom_drm_cleanup(
    void *context_pointer,
    struct guiyom_drm_diagnostic *diagnostic);
int guiyom_drm_cleanup_partial_for_test(
    void *context_pointer,
    struct guiyom_drm_diagnostic *diagnostic);

struct drm_buffer {
    uint32_t handle;
    uint32_t pitch;
    uint64_t size;
    uint32_t fb_id;
    void *map;
};

typedef struct {
    int fd;
    uint32_t connector_id;
    uint32_t encoder_id;
    uint32_t crtc_id;
    drmModeModeInfo mode;
    drmModeRes *resources;
    drmModeCrtc *saved_crtc;
    uint32_t *saved_connectors;
    int saved_connector_count;
    int modeset_active;

    struct drm_buffer buffers[2];
    int active_buffer;
    int pending_buffer;
    int flip_pending;

    struct udev *udev;
    struct libinput *libinput;
    struct xkb_context *xkb_context;
    struct xkb_keymap *xkb_keymap;
    struct xkb_state *xkb_state;

    int mouse_x;
    int mouse_y;
    int screen_width;
    int screen_height;
    void *ada_context;

    int test_mode;
    int poll_failure_pending;
    struct guiyom_drm_lifecycle_tracker lifecycle;
} Guiyom_DRM_Context;

static int negative_errno(int fallback)
{
    return errno == 0 ? -fallback : -errno;
}

static int remember_failure(int current, int next)
{
    return current != 0 ? current : next;
}

static void copy_diagnostic(
    const Guiyom_DRM_Context *context,
    struct guiyom_drm_diagnostic *diagnostic)
{
    if (diagnostic != NULL) {
        *diagnostic = context->lifecycle.diagnostic;
    }
}

static int fail_startup_stage(
    Guiyom_DRM_Context *context,
    enum guiyom_drm_startup_stage stage,
    int fallback_code)
{
    int code;

    code = guiyom_drm_stage_failure(&context->lifecycle, stage, fallback_code);
    if (code != 0) {
        guiyom_drm_record_primary_failure(&context->lifecycle, stage, code);
    }
    return code;
}

static void reset_buffer(struct drm_buffer *buffer)
{
    memset(buffer, 0, sizeof(*buffer));
}

static uint64_t dumb_ownership(int buffer_index)
{
    return buffer_index == 0 ? GUIYOM_DRM_OWN_BUFFER_0_DUMB :
                               GUIYOM_DRM_OWN_BUFFER_1_DUMB;
}

static uint64_t framebuffer_ownership(int buffer_index)
{
    return buffer_index == 0 ? GUIYOM_DRM_OWN_BUFFER_0_FB :
                               GUIYOM_DRM_OWN_BUFFER_1_FB;
}

static uint64_t mapping_ownership(int buffer_index)
{
    return buffer_index == 0 ? GUIYOM_DRM_OWN_BUFFER_0_MAP :
                               GUIYOM_DRM_OWN_BUFFER_1_MAP;
}

static enum guiyom_drm_cleanup_operation unmap_operation(int buffer_index)
{
    return buffer_index == 0 ? GUIYOM_DRM_CLEANUP_BUFFER_0_UNMAP :
                               GUIYOM_DRM_CLEANUP_BUFFER_1_UNMAP;
}

static enum guiyom_drm_cleanup_operation remove_fb_operation(int buffer_index)
{
    return buffer_index == 0 ? GUIYOM_DRM_CLEANUP_BUFFER_0_REMOVE_FB :
                               GUIYOM_DRM_CLEANUP_BUFFER_1_REMOVE_FB;
}

static enum guiyom_drm_cleanup_operation destroy_operation(int buffer_index)
{
    return buffer_index == 0 ? GUIYOM_DRM_CLEANUP_BUFFER_0_DESTROY :
                               GUIYOM_DRM_CLEANUP_BUFFER_1_DESTROY;
}

static int destroy_dumb_buffer(
    Guiyom_DRM_Context *context,
    struct drm_buffer *buffer,
    int buffer_index)
{
    struct drm_mode_destroy_dumb request;
    enum guiyom_drm_cleanup_operation operation;
    int first_failure;
    int result;
    int injected;

    if (context == NULL || buffer == NULL) {
        return -EINVAL;
    }

    first_failure = 0;
    if (buffer->map != NULL && buffer->map != MAP_FAILED) {
        operation = unmap_operation(buffer_index);
        if (context->test_mode) {
            free(buffer->map);
            result = 0;
        } else {
            result = munmap(buffer->map, (size_t) buffer->size) == 0 ?
                     0 : negative_errno(EIO);
        }
        injected = guiyom_drm_cleanup_failure(
            &context->lifecycle, operation, -EIO);
        result = injected != 0 ? injected : result;
        guiyom_drm_record_release(
            &context->lifecycle,
            operation,
            mapping_ownership(buffer_index),
            result);
        first_failure = remember_failure(first_failure, result);
        buffer->map = NULL;
    }

    if (buffer->fb_id != 0 && context->fd >= 0) {
        operation = remove_fb_operation(buffer_index);
        result = context->test_mode ? 0 :
                 (drmModeRmFB(context->fd, buffer->fb_id) == 0 ?
                  0 : negative_errno(EIO));
        injected = guiyom_drm_cleanup_failure(
            &context->lifecycle, operation, -EIO);
        result = injected != 0 ? injected : result;
        guiyom_drm_record_release(
            &context->lifecycle,
            operation,
            framebuffer_ownership(buffer_index),
            result);
        first_failure = remember_failure(first_failure, result);
        buffer->fb_id = 0;
    }

    if (buffer->handle != 0 && context->fd >= 0) {
        operation = destroy_operation(buffer_index);
        memset(&request, 0, sizeof(request));
        request.handle = buffer->handle;
        result = context->test_mode ? 0 :
                 (drmIoctl(
                     context->fd,
                     DRM_IOCTL_MODE_DESTROY_DUMB,
                     &request) == 0 ? 0 : negative_errno(EIO));
        injected = guiyom_drm_cleanup_failure(
            &context->lifecycle, operation, -EIO);
        result = injected != 0 ? injected : result;
        guiyom_drm_record_release(
            &context->lifecycle,
            operation,
            dumb_ownership(buffer_index),
            result);
        first_failure = remember_failure(first_failure, result);
        buffer->handle = 0;
    }

    reset_buffer(buffer);
    return first_failure;
}

static int create_dumb_buffer(
    Guiyom_DRM_Context *context,
    int width,
    int height,
    struct drm_buffer *buffer,
    int buffer_index,
    enum guiyom_drm_startup_stage stage)
{
    struct drm_mode_create_dumb create_request;
    struct drm_mode_map_dumb map_request;
    uint32_t minimum_pitch;
    uint64_t minimum_size;
    uint64_t mapped_minimum_size;
    int budget_result;
    int result;

    if (context == NULL || buffer == NULL || width <= 0 || height <= 0) {
        return -EINVAL;
    }

    result = fail_startup_stage(context, stage, -EIO);
    if (result != 0) {
        return result;
    }

    if ((uint64_t) width > (uint64_t) UINT32_MAX / UINT64_C(4)) {
        result = -EOVERFLOW;
        guiyom_drm_record_primary_failure(&context->lifecycle, stage, result);
        return result;
    }
    minimum_pitch = (uint32_t) width * 4U;
    minimum_size = (uint64_t) minimum_pitch * (uint64_t) height;

    budget_result = guiyom_on_drm_raster_reserve_available(
        context->ada_context,
        buffer_index,
        minimum_size);
    if (budget_result != GUIYOM_DRM_RASTER_OK) {
        result = budget_result == GUIYOM_DRM_RASTER_BUDGET_REJECTED
            ? -ENOMEM
            : -EIO;
        guiyom_drm_record_primary_failure(&context->lifecycle, stage, result);
        return result;
    }

    reset_buffer(buffer);
    if (context->test_mode) {
        if (UINT64_MAX - minimum_size <
            context->lifecycle.plan.buffer_size_extra) {
            result = -EOVERFLOW;
            guiyom_drm_record_primary_failure(
                &context->lifecycle, stage, result);
            return result;
        }
        buffer->handle = (uint32_t) buffer_index + 1U;
        buffer->pitch = minimum_pitch;
        buffer->size =
            minimum_size + context->lifecycle.plan.buffer_size_extra;
        guiyom_drm_record_acquire(
            &context->lifecycle, dumb_ownership(buffer_index));

        budget_result = guiyom_on_drm_raster_commit_exact(
            context->ada_context,
            buffer_index,
            buffer->size);
        if (budget_result != GUIYOM_DRM_RASTER_OK) {
            result = budget_result == GUIYOM_DRM_RASTER_BUDGET_REJECTED
                ? -ENOMEM
                : -EIO;
            guiyom_drm_record_primary_failure(
                &context->lifecycle, stage, result);
            (void) destroy_dumb_buffer(context, buffer, buffer_index);
            return result;
        }

        buffer->fb_id = (uint32_t) buffer_index + 1U;
        guiyom_drm_record_acquire(
            &context->lifecycle, framebuffer_ownership(buffer_index));
        if (buffer->size > (uint64_t) SIZE_MAX) {
            result = -EOVERFLOW;
            guiyom_drm_record_primary_failure(
                &context->lifecycle, stage, result);
            (void) destroy_dumb_buffer(context, buffer, buffer_index);
            return result;
        }
        buffer->map = calloc(1, (size_t) buffer->size);
        if (buffer->map == NULL) {
            result = -ENOMEM;
            guiyom_drm_record_primary_failure(
                &context->lifecycle, stage, result);
            (void) destroy_dumb_buffer(context, buffer, buffer_index);
            return result;
        }
        guiyom_drm_record_acquire(
            &context->lifecycle, mapping_ownership(buffer_index));
        return 0;
    }

    memset(&create_request, 0, sizeof(create_request));
    create_request.width = (uint32_t) width;
    create_request.height = (uint32_t) height;
    create_request.bpp = 32;

    if (drmIoctl(
            context->fd,
            DRM_IOCTL_MODE_CREATE_DUMB,
            &create_request) < 0) {
        result = negative_errno(EIO);
        guiyom_drm_record_primary_failure(&context->lifecycle, stage, result);
        return result;
    }

    buffer->handle = create_request.handle;
    buffer->pitch = create_request.pitch;
    buffer->size = create_request.size;
    guiyom_drm_record_acquire(
        &context->lifecycle, dumb_ownership(buffer_index));

    mapped_minimum_size =
        (uint64_t) buffer->pitch * (uint64_t) height;
    if (buffer->pitch < minimum_pitch ||
        buffer->size < mapped_minimum_size ||
        buffer->size > (uint64_t) SIZE_MAX) {
        result = -EOVERFLOW;
        guiyom_drm_record_primary_failure(&context->lifecycle, stage, result);
        (void) destroy_dumb_buffer(context, buffer, buffer_index);
        return result;
    }

    budget_result = guiyom_on_drm_raster_commit_exact(
        context->ada_context,
        buffer_index,
        buffer->size);
    if (budget_result != GUIYOM_DRM_RASTER_OK) {
        result = budget_result == GUIYOM_DRM_RASTER_BUDGET_REJECTED
            ? -ENOMEM
            : -EIO;
        guiyom_drm_record_primary_failure(&context->lifecycle, stage, result);
        (void) destroy_dumb_buffer(context, buffer, buffer_index);
        return result;
    }

    result = drmModeAddFB(
        context->fd,
        (uint32_t) width,
        (uint32_t) height,
        24,
        32,
        buffer->pitch,
        buffer->handle,
        &buffer->fb_id);
    if (result != 0) {
        result = negative_errno(EIO);
        guiyom_drm_record_primary_failure(&context->lifecycle, stage, result);
        (void) destroy_dumb_buffer(context, buffer, buffer_index);
        return result;
    }
    guiyom_drm_record_acquire(
        &context->lifecycle, framebuffer_ownership(buffer_index));

    memset(&map_request, 0, sizeof(map_request));
    map_request.handle = buffer->handle;
    if (drmIoctl(
            context->fd,
            DRM_IOCTL_MODE_MAP_DUMB,
            &map_request) < 0) {
        result = negative_errno(EIO);
        guiyom_drm_record_primary_failure(&context->lifecycle, stage, result);
        (void) destroy_dumb_buffer(context, buffer, buffer_index);
        return result;
    }

    buffer->map = mmap(
        NULL,
        (size_t) buffer->size,
        PROT_READ | PROT_WRITE,
        MAP_SHARED,
        context->fd,
        map_request.offset);
    if (buffer->map == MAP_FAILED) {
        result = negative_errno(ENOMEM);
        buffer->map = NULL;
        guiyom_drm_record_primary_failure(&context->lifecycle, stage, result);
        (void) destroy_dumb_buffer(context, buffer, buffer_index);
        return result;
    }
    guiyom_drm_record_acquire(
        &context->lifecycle, mapping_ownership(buffer_index));

    memset(buffer->map, 0, (size_t) buffer->size);
    return 0;
}

static int choose_mode(const drmModeConnector *connector)
{
    int index;

    for (index = 0; index < connector->count_modes; index++) {
        if ((connector->modes[index].type & DRM_MODE_TYPE_PREFERRED) != 0) {
            return index;
        }
    }

    return 0;
}

static int crtc_is_in_use(
    Guiyom_DRM_Context *context,
    drmModeRes *resources,
    uint32_t crtc_id)
{
    drmModeEncoder *encoder;
    int index;
    int in_use;

    in_use = 0;
    for (index = 0; index < resources->count_encoders; index++) {
        encoder = drmModeGetEncoder(context->fd, resources->encoders[index]);
        if (encoder == NULL) {
            continue;
        }
        if (encoder->crtc_id == crtc_id) {
            in_use = 1;
        }
        drmModeFreeEncoder(encoder);
        if (in_use) {
            break;
        }
    }

    return in_use;
}

static int choose_crtc(
    Guiyom_DRM_Context *context,
    drmModeRes *resources,
    drmModeConnector *connector)
{
    drmModeEncoder *encoder;
    int encoder_index;
    int crtc_index;

    if (connector->encoder_id != 0) {
        encoder = drmModeGetEncoder(context->fd, connector->encoder_id);
        if (encoder != NULL) {
            if (encoder->crtc_id != 0) {
                context->encoder_id = encoder->encoder_id;
                context->crtc_id = encoder->crtc_id;
                drmModeFreeEncoder(encoder);
                return 0;
            }
            drmModeFreeEncoder(encoder);
        }
    }

    for (encoder_index = 0;
         encoder_index < connector->count_encoders;
         encoder_index++) {
        encoder = drmModeGetEncoder(
            context->fd,
            connector->encoders[encoder_index]);
        if (encoder == NULL) {
            continue;
        }

        for (crtc_index = 0;
             crtc_index < resources->count_crtcs && crtc_index < 32;
             crtc_index++) {
            if ((encoder->possible_crtcs & (1U << crtc_index)) != 0 &&
                !crtc_is_in_use(
                    context,
                    resources,
                    resources->crtcs[crtc_index])) {
                context->encoder_id = encoder->encoder_id;
                context->crtc_id = resources->crtcs[crtc_index];
                drmModeFreeEncoder(encoder);
                return 0;
            }
        }

        drmModeFreeEncoder(encoder);
    }

    return -ENODEV;
}

static int select_output(
    Guiyom_DRM_Context *context,
    drmModeRes *resources)
{
    drmModeConnector *connector;
    int connector_index;
    int mode_index;
    int result;

    for (connector_index = 0;
         connector_index < resources->count_connectors;
         connector_index++) {
        connector = drmModeGetConnector(
            context->fd,
            resources->connectors[connector_index]);
        if (connector == NULL) {
            continue;
        }

        if (connector->connection != DRM_MODE_CONNECTED ||
            connector->count_modes <= 0) {
            drmModeFreeConnector(connector);
            continue;
        }

        result = choose_crtc(context, resources, connector);
        if (result != 0) {
            drmModeFreeConnector(connector);
            continue;
        }

        mode_index = choose_mode(connector);
        context->connector_id = connector->connector_id;
        context->mode = connector->modes[mode_index];
        context->screen_width = context->mode.hdisplay;
        context->screen_height = context->mode.vdisplay;
        drmModeFreeConnector(connector);
        return 0;
    }

    return -ENODEV;
}

static int collect_saved_connectors(
    Guiyom_DRM_Context *context,
    drmModeRes *resources)
{
    drmModeConnector *connector;
    drmModeEncoder *encoder;
    uint32_t *connectors;
    int count;
    int index;

    connectors = calloc(
        (size_t) resources->count_connectors,
        sizeof(*connectors));
    if (connectors == NULL && resources->count_connectors > 0) {
        return -ENOMEM;
    }

    count = 0;
    for (index = 0; index < resources->count_connectors; index++) {
        connector = drmModeGetConnector(
            context->fd,
            resources->connectors[index]);
        if (connector == NULL || connector->encoder_id == 0) {
            if (connector != NULL) {
                drmModeFreeConnector(connector);
            }
            continue;
        }

        encoder = drmModeGetEncoder(context->fd, connector->encoder_id);
        if (encoder != NULL && encoder->crtc_id == context->crtc_id) {
            connectors[count++] = connector->connector_id;
        }

        if (encoder != NULL) {
            drmModeFreeEncoder(encoder);
        }
        drmModeFreeConnector(connector);
    }

    if (count == 0) {
        connectors[0] = context->connector_id;
        count = 1;
    }

    context->saved_connectors = connectors;
    context->saved_connector_count = count;
    return 0;
}

static int open_restricted(
    const char *path,
    int flags,
    void *user_data)
{
    int descriptor;

    (void) user_data;
    descriptor = open(path, flags | O_CLOEXEC);
    return descriptor < 0 ? -errno : descriptor;
}

static void close_restricted(int descriptor, void *user_data)
{
    (void) user_data;
    (void) close(descriptor);
}

static const struct libinput_interface libinput_interface = {
    .open_restricted = open_restricted,
    .close_restricted = close_restricted,
};

static int initialize_input(Guiyom_DRM_Context *context)
{
    struct xkb_rule_names names;
    int result;

    result = fail_startup_stage(context, GUIYOM_DRM_STAGE_UDEV, -ENOMEM);
    if (result != 0) {
        return result;
    }
    context->udev = context->test_mode ?
        (struct udev *) context : udev_new();
    if (context->udev == NULL) {
        result = -ENOMEM;
        guiyom_drm_record_primary_failure(
            &context->lifecycle, GUIYOM_DRM_STAGE_UDEV, result);
        return result;
    }
    guiyom_drm_record_acquire(&context->lifecycle, GUIYOM_DRM_OWN_UDEV);

    result = fail_startup_stage(context, GUIYOM_DRM_STAGE_LIBINPUT, -ENOMEM);
    if (result != 0) {
        return result;
    }
    context->libinput = context->test_mode ?
        (struct libinput *) context :
        libinput_udev_create_context(
            &libinput_interface,
            context,
            context->udev);
    if (context->libinput == NULL) {
        result = -ENOMEM;
        guiyom_drm_record_primary_failure(
            &context->lifecycle, GUIYOM_DRM_STAGE_LIBINPUT, result);
        return result;
    }
    guiyom_drm_record_acquire(
        &context->lifecycle, GUIYOM_DRM_OWN_LIBINPUT);

    result = fail_startup_stage(
        context, GUIYOM_DRM_STAGE_SEAT_ASSIGNMENT, -ENODEV);
    if (result != 0) {
        return result;
    }
    if (!context->test_mode &&
        libinput_udev_assign_seat(context->libinput, "seat0") != 0) {
        result = -ENODEV;
        guiyom_drm_record_primary_failure(
            &context->lifecycle,
            GUIYOM_DRM_STAGE_SEAT_ASSIGNMENT,
            result);
        return result;
    }

    result = fail_startup_stage(
        context, GUIYOM_DRM_STAGE_XKB_CONTEXT, -ENOMEM);
    if (result != 0) {
        return result;
    }
    context->xkb_context = context->test_mode ?
        (struct xkb_context *) context :
        xkb_context_new(XKB_CONTEXT_NO_FLAGS);
    if (context->xkb_context == NULL) {
        result = -ENOMEM;
        guiyom_drm_record_primary_failure(
            &context->lifecycle, GUIYOM_DRM_STAGE_XKB_CONTEXT, result);
        return result;
    }
    guiyom_drm_record_acquire(
        &context->lifecycle, GUIYOM_DRM_OWN_XKB_CONTEXT);

    result = fail_startup_stage(
        context, GUIYOM_DRM_STAGE_XKB_KEYMAP, -EINVAL);
    if (result != 0) {
        return result;
    }
    memset(&names, 0, sizeof(names));
    context->xkb_keymap = context->test_mode ?
        (struct xkb_keymap *) context :
        xkb_keymap_new_from_names(
            context->xkb_context,
            &names,
            XKB_KEYMAP_COMPILE_NO_FLAGS);
    if (context->xkb_keymap == NULL) {
        result = -EINVAL;
        guiyom_drm_record_primary_failure(
            &context->lifecycle, GUIYOM_DRM_STAGE_XKB_KEYMAP, result);
        return result;
    }
    guiyom_drm_record_acquire(
        &context->lifecycle, GUIYOM_DRM_OWN_XKB_KEYMAP);

    result = fail_startup_stage(
        context, GUIYOM_DRM_STAGE_XKB_STATE, -ENOMEM);
    if (result != 0) {
        return result;
    }
    context->xkb_state = context->test_mode ?
        (struct xkb_state *) context : xkb_state_new(context->xkb_keymap);
    if (context->xkb_state == NULL) {
        result = -ENOMEM;
        guiyom_drm_record_primary_failure(
            &context->lifecycle, GUIYOM_DRM_STAGE_XKB_STATE, result);
        return result;
    }
    guiyom_drm_record_acquire(
        &context->lifecycle, GUIYOM_DRM_OWN_XKB_STATE);
    context->lifecycle.diagnostic.lifecycle_state =
        GUIYOM_DRM_LIFECYCLE_INPUT_READY;
    return 0;
}

static void record_input_release(
    Guiyom_DRM_Context *context,
    enum guiyom_drm_cleanup_operation operation,
    uint64_t ownership)
{
    int result;

    result = guiyom_drm_cleanup_failure(
        &context->lifecycle, operation, -EIO);
    guiyom_drm_record_release(
        &context->lifecycle, operation, ownership, result);
}

static void finalize_input(Guiyom_DRM_Context *context)
{
    if (context->xkb_state != NULL) {
        if (!context->test_mode) {
            xkb_state_unref(context->xkb_state);
        }
        context->xkb_state = NULL;
        record_input_release(
            context,
            GUIYOM_DRM_CLEANUP_XKB_STATE,
            GUIYOM_DRM_OWN_XKB_STATE);
    }
    if (context->xkb_keymap != NULL) {
        if (!context->test_mode) {
            xkb_keymap_unref(context->xkb_keymap);
        }
        context->xkb_keymap = NULL;
        record_input_release(
            context,
            GUIYOM_DRM_CLEANUP_XKB_KEYMAP,
            GUIYOM_DRM_OWN_XKB_KEYMAP);
    }
    if (context->xkb_context != NULL) {
        if (!context->test_mode) {
            xkb_context_unref(context->xkb_context);
        }
        context->xkb_context = NULL;
        record_input_release(
            context,
            GUIYOM_DRM_CLEANUP_XKB_CONTEXT,
            GUIYOM_DRM_OWN_XKB_CONTEXT);
    }
    if (context->libinput != NULL) {
        if (!context->test_mode) {
            (void) libinput_unref(context->libinput);
        }
        context->libinput = NULL;
        record_input_release(
            context,
            GUIYOM_DRM_CLEANUP_LIBINPUT,
            GUIYOM_DRM_OWN_LIBINPUT);
    }
    if (context->udev != NULL) {
        if (!context->test_mode) {
            (void) udev_unref(context->udev);
        }
        context->udev = NULL;
        record_input_release(
            context,
            GUIYOM_DRM_CLEANUP_UDEV,
            GUIYOM_DRM_OWN_UDEV);
    }
}

static void xkb_modifier_state(
    Guiyom_DRM_Context *context,
    uint32_t *standard_known,
    uint32_t *standard_active,
    uint64_t *model_known,
    uint64_t *model_active)
{
    static const struct {
        const char *name;
        uint64_t bit;
    } real_modifiers[] = {
        { XKB_MOD_NAME_SHIFT, 1ULL << 0 },
        { XKB_MOD_NAME_CAPS,  1ULL << 1 },
        { XKB_MOD_NAME_CTRL,  1ULL << 2 },
        { "Mod1",  1ULL << 3 },
        { "Mod2",  1ULL << 4 },
        { "Mod3",  1ULL << 5 },
        { "Mod4",  1ULL << 6 },
        { "Mod5",  1ULL << 7 }
    };

    *standard_known = 0;
    *standard_active = 0;
    *model_known = 0;
    *model_active = 0;
    if (context == NULL || context->test_mode ||
        context->xkb_keymap == NULL || context->xkb_state == NULL) {
        return;
    }
    *standard_known = 0x03U;
    *model_known = 0x00ffULL;

    for (size_t index = 0;
         index < sizeof(real_modifiers) / sizeof(real_modifiers[0]);
         index++) {
        xkb_mod_index_t mod_index = xkb_keymap_mod_get_index(
            context->xkb_keymap,
            real_modifiers[index].name);

        if (mod_index != XKB_MOD_INVALID &&
            xkb_state_mod_index_is_active(
                context->xkb_state,
                mod_index,
                XKB_STATE_MODS_EFFECTIVE) > 0) {
            *model_active |= real_modifiers[index].bit;
        }
    }

    if ((*model_active & (1ULL << 0)) != 0) {
        *standard_active |= 0x01U;
    }
    if ((*model_active & (1ULL << 2)) != 0) {
        *standard_active |= 0x02U;
    }
}

int guiyom_drm_probe_default_alt_modifiers_for_test(
    uint32_t *standard_known,
    uint32_t *standard_active,
    uint64_t *model_known,
    uint64_t *model_active)
{
    Guiyom_DRM_Context context;
    struct xkb_context *xkb_context = NULL;
    struct xkb_keymap *xkb_keymap = NULL;
    struct xkb_state *xkb_state = NULL;
    xkb_keycode_t alt_keycode = XKB_KEYCODE_INVALID;
    int result = 0;

    if (standard_known == NULL || standard_active == NULL ||
        model_known == NULL || model_active == NULL) {
        return -EINVAL;
    }

    memset(&context, 0, sizeof(context));
    xkb_context = xkb_context_new(XKB_CONTEXT_NO_FLAGS);
    if (xkb_context == NULL) {
        return -ENOMEM;
    }

    xkb_keymap = xkb_keymap_new_from_names(
        xkb_context,
        NULL,
        XKB_KEYMAP_COMPILE_NO_FLAGS);
    if (xkb_keymap == NULL) {
        result = -EINVAL;
        goto cleanup;
    }

    xkb_state = xkb_state_new(xkb_keymap);
    if (xkb_state == NULL) {
        result = -ENOMEM;
        goto cleanup;
    }

    for (xkb_keycode_t keycode = xkb_keymap_min_keycode(xkb_keymap);
         keycode <= xkb_keymap_max_keycode(xkb_keymap);
         keycode++) {
        xkb_keysym_t keysym = xkb_state_key_get_one_sym(xkb_state, keycode);

        if (keysym == XKB_KEY_Alt_L || keysym == XKB_KEY_Alt_R) {
            alt_keycode = keycode;
            break;
        }
    }

    if (alt_keycode == XKB_KEYCODE_INVALID) {
        result = -ENOENT;
        goto cleanup;
    }

    (void) xkb_state_update_key(xkb_state, alt_keycode, XKB_KEY_DOWN);
    context.xkb_keymap = xkb_keymap;
    context.xkb_state = xkb_state;
    xkb_modifier_state(
        &context,
        standard_known,
        standard_active,
        model_known,
        model_active);

cleanup:
    if (xkb_state != NULL) {
        xkb_state_unref(xkb_state);
    }
    if (xkb_keymap != NULL) {
        xkb_keymap_unref(xkb_keymap);
    }
    xkb_context_unref(xkb_context);
    return result;
}

/* libinput may deliver delayed timestamps. This is the current owner-local
 * XKB observation copied at callback ingress, not a historical reconstruction. */
static void emit_mouse_button(
    Guiyom_DRM_Context *context, int pressed, int button,
    int x, int y, uint64_t timestamp)
{
    uint32_t standard_known;
    uint32_t standard_active;
    uint64_t model_known;
    uint64_t model_active;

    xkb_modifier_state(
        context, &standard_known, &standard_active, &model_known, &model_active);
    guiyom_on_mouse_button(
        context->ada_context, pressed, button, x, y,
        standard_known, standard_active, model_known, model_active, timestamp);
}

int guiyom_drm_probe_pointer_modifiers_for_test(
    void *ada_context, int phase, int pressed)
{
    Guiyom_DRM_Context context;
    xkb_mod_index_t shift;
    int result = -EINVAL;

    if (ada_context == NULL || phase < 0 || phase > 5) return -EINVAL;
    memset(&context, 0, sizeof(context));
    context.ada_context = ada_context;
    if (phase != 0) {
        context.xkb_context = xkb_context_new(XKB_CONTEXT_NO_FLAGS);
        if (context.xkb_context == NULL) return -ENOMEM;
        context.xkb_keymap = xkb_keymap_new_from_names(
            context.xkb_context, NULL, XKB_KEYMAP_COMPILE_NO_FLAGS);
        if (context.xkb_keymap == NULL) goto cleanup;
        if (phase != 1) {
            context.xkb_state = xkb_state_new(context.xkb_keymap);
            if (context.xkb_state == NULL) goto cleanup;
            shift = xkb_keymap_mod_get_index(
                context.xkb_keymap, XKB_MOD_NAME_SHIFT);
            if (shift == XKB_MOD_INVALID || shift >= 32U) goto cleanup;
            if (phase >= 3) {
                (void) xkb_state_update_mask(
                    context.xkb_state, (xkb_mod_mask_t)1U << shift,
                    0, 0, 0, 0, 0);
            }
            if (phase == 4) {
                xkb_state_unref(context.xkb_state);
                context.xkb_state = NULL;
            }
            if (phase == 5) context.test_mode = 1;
        }
    }
    emit_mouse_button(&context, pressed, 0, 12, 23, 45);
    /* The queued observation must survive newer owner state and teardown. */
    if (context.xkb_state != NULL) {
        (void) xkb_state_update_mask(context.xkb_state, 0, 0, 0, 0, 0, 0);
    }
    result = 0;
cleanup:
    if (context.xkb_state != NULL) xkb_state_unref(context.xkb_state);
    if (context.xkb_keymap != NULL) xkb_keymap_unref(context.xkb_keymap);
    if (context.xkb_context != NULL) xkb_context_unref(context.xkb_context);
    return result;
}

static int normalized_button(uint32_t button)
{
    switch (button) {
    case BTN_LEFT:
        return 0;
    case BTN_MIDDLE:
        return 1;
    case BTN_RIGHT:
        return 2;
    default:
        return 3;
    }
}

static int nonzero_axis_value(double value)
{
    int converted;

    converted = (int) value;
    if (converted == 0 && value > 0.0) {
        return 1;
    }
    if (converted == 0 && value < 0.0) {
        return -1;
    }
    return converted;
}

static int process_input_events(Guiyom_DRM_Context *context)
{
    struct libinput_event *event;
    enum libinput_event_type type;
    int activity;
    int result;

    result = libinput_dispatch(context->libinput);
    if (result != 0) {
        return result < 0 ? result : -EIO;
    }

    activity = 0;
    while ((event = libinput_get_event(context->libinput)) != NULL) {
        type = libinput_event_get_type(event);

        if (type == LIBINPUT_EVENT_POINTER_MOTION) {
            struct libinput_event_pointer *pointer_event;
            int delta_x;
            int delta_y;

            pointer_event = libinput_event_get_pointer_event(event);
            delta_x = (int) libinput_event_pointer_get_dx(pointer_event);
            delta_y = (int) libinput_event_pointer_get_dy(pointer_event);
            context->mouse_x += delta_x;
            context->mouse_y += delta_y;

            if (context->mouse_x < 0) {
                context->mouse_x = 0;
            } else if (context->mouse_x >= context->screen_width) {
                context->mouse_x = context->screen_width - 1;
            }

            if (context->mouse_y < 0) {
                context->mouse_y = 0;
            } else if (context->mouse_y >= context->screen_height) {
                context->mouse_y = context->screen_height - 1;
            }

            guiyom_on_mouse_motion(
                context->ada_context,
                context->mouse_x,
                context->mouse_y,
                libinput_event_pointer_get_time_usec(pointer_event));
            activity++;
        } else if (type == LIBINPUT_EVENT_POINTER_BUTTON) {
            struct libinput_event_pointer *pointer_event;
            enum libinput_button_state button_state;

            pointer_event = libinput_event_get_pointer_event(event);
            button_state = libinput_event_pointer_get_button_state(
                pointer_event);
            emit_mouse_button(
                context,
                button_state == LIBINPUT_BUTTON_STATE_PRESSED,
                normalized_button(
                    libinput_event_pointer_get_button(pointer_event)),
                context->mouse_x,
                context->mouse_y,
                libinput_event_pointer_get_time_usec(pointer_event));
            activity++;
        } else if (
            type == LIBINPUT_EVENT_POINTER_SCROLL_WHEEL ||
            type == LIBINPUT_EVENT_POINTER_SCROLL_FINGER ||
            type == LIBINPUT_EVENT_POINTER_SCROLL_CONTINUOUS) {
            struct libinput_event_pointer *pointer_event;
            int delta_x;
            int delta_y;

            pointer_event = libinput_event_get_pointer_event(event);
            delta_x = nonzero_axis_value(
                libinput_event_pointer_get_scroll_value(
                    pointer_event,
                    LIBINPUT_POINTER_AXIS_SCROLL_HORIZONTAL));
            delta_y = nonzero_axis_value(
                libinput_event_pointer_get_scroll_value(
                    pointer_event,
                    LIBINPUT_POINTER_AXIS_SCROLL_VERTICAL));

            if (delta_x != 0 || delta_y != 0) {
                guiyom_on_mouse_wheel(
                    context->ada_context,
                    delta_x,
                    delta_y,
                    context->mouse_x,
                    context->mouse_y,
                    libinput_event_pointer_get_time_usec(pointer_event));
                activity++;
            }
        } else if (type == LIBINPUT_EVENT_KEYBOARD_KEY) {
            struct libinput_event_keyboard *keyboard_event;
            enum libinput_key_state key_state;
            xkb_keycode_t keycode;
            xkb_keysym_t keysym;
            uint32_t standard_known;
            uint32_t standard_active;
            uint64_t model_known;
            uint64_t model_active;
            uint32_t raw_code;
            int pressed;

            keyboard_event = libinput_event_get_keyboard_event(event);
            key_state = libinput_event_keyboard_get_key_state(
                keyboard_event);
            raw_code = libinput_event_keyboard_get_key(keyboard_event);
            keycode = (xkb_keycode_t) raw_code + 8U;
            pressed = key_state == LIBINPUT_KEY_STATE_PRESSED;

            keysym = xkb_state_key_get_one_sym(context->xkb_state, keycode);
            xkb_modifier_state(
                context,
                &standard_known,
                &standard_active,
                &model_known,
                &model_active);

            guiyom_on_key(
                context->ada_context,
                pressed,
                (int) raw_code,
                (uint32_t) keysym,
                standard_known,
                standard_active,
                model_known,
                model_active,
                libinput_event_keyboard_get_time_usec(keyboard_event));

            (void) xkb_state_update_key(
                context->xkb_state,
                keycode,
                pressed ? XKB_KEY_DOWN : XKB_KEY_UP);
            activity++;
        }

        libinput_event_destroy(event);
    }

    return activity;
}

static void page_flip_handler(
    int descriptor,
    unsigned int frame,
    unsigned int seconds,
    unsigned int microseconds,
    void *user_data)
{
    Guiyom_DRM_Context *context;

    (void) descriptor;
    (void) frame;
    (void) seconds;
    (void) microseconds;

    context = user_data;
    if (context == NULL || !context->flip_pending) {
        return;
    }

    context->active_buffer = context->pending_buffer;
    context->pending_buffer = -1;
    context->flip_pending = 0;
}

static int handle_drm_event(Guiyom_DRM_Context *context)
{
    drmEventContext event_context;

    memset(&event_context, 0, sizeof(event_context));
    event_context.version = DRM_EVENT_CONTEXT_VERSION;
    event_context.page_flip_handler = page_flip_handler;

    if (drmHandleEvent(context->fd, &event_context) != 0) {
        return negative_errno(EIO);
    }

    return 0;
}

static int wait_for_pending_flip(
    Guiyom_DRM_Context *context,
    int timeout_ms)
{
    struct pollfd descriptor;
    int result;

    if (context->test_mode) {
        context->flip_pending = 0;
        context->pending_buffer = -1;
        return 0;
    }

    while (context->flip_pending) {
        descriptor.fd = context->fd;
        descriptor.events = POLLIN;
        descriptor.revents = 0;

        result = poll(&descriptor, 1, timeout_ms);
        if (result < 0) {
            if (errno == EINTR) {
                continue;
            }
            return negative_errno(EIO);
        }
        if (result == 0) {
            return -ETIMEDOUT;
        }
        if ((descriptor.revents & (POLLERR | POLLHUP | POLLNVAL)) != 0) {
            return -EIO;
        }
        if ((descriptor.revents & POLLIN) != 0) {
            result = handle_drm_event(context);
            if (result != 0) {
                return result;
            }
        }
    }

    return 0;
}

static int drain_pending_flip(Guiyom_DRM_Context *context)
{
    int injected;
    int result;

    if (!context->flip_pending) {
        return 0;
    }

    result = wait_for_pending_flip(context, 100);
    injected = guiyom_drm_cleanup_failure(
        &context->lifecycle,
        GUIYOM_DRM_CLEANUP_DRAIN_FLIP,
        -ETIMEDOUT);
    result = injected != 0 ? injected : result;
    context->lifecycle.diagnostic.flip_drain_result = result;
    guiyom_drm_record_release(
        &context->lifecycle,
        GUIYOM_DRM_CLEANUP_DRAIN_FLIP,
        0,
        result);
    context->flip_pending = 0;
    context->pending_buffer = -1;
    return result;
}

static int restore_crtc(Guiyom_DRM_Context *context)
{
    int injected;
    int result;

    if (context->fd < 0 || context->saved_crtc == NULL ||
        !context->modeset_active) {
        return 0;
    }

    context->lifecycle.diagnostic.restore_attempted = 1;
    if (context->test_mode) {
        result = 0;
    } else if (context->saved_crtc->mode_valid) {
        result = drmModeSetCrtc(
            context->fd,
            context->saved_crtc->crtc_id,
            context->saved_crtc->buffer_id,
            context->saved_crtc->x,
            context->saved_crtc->y,
            context->saved_connectors,
            context->saved_connector_count,
            &context->saved_crtc->mode) == 0 ? 0 : negative_errno(EIO);
    } else {
        result = drmModeSetCrtc(
            context->fd,
            context->saved_crtc->crtc_id,
            0,
            0,
            0,
            NULL,
            0,
            NULL) == 0 ? 0 : negative_errno(EIO);
    }

    injected = guiyom_drm_cleanup_failure(
        &context->lifecycle,
        GUIYOM_DRM_CLEANUP_RESTORE_CRTC,
        -EIO);
    result = injected != 0 ? injected : result;
    context->lifecycle.diagnostic.restore_result = result;
    guiyom_drm_record_release(
        &context->lifecycle,
        GUIYOM_DRM_CLEANUP_RESTORE_CRTC,
        GUIYOM_DRM_OWN_MODESET,
        result);
    context->modeset_active = 0;
    return result;
}

static int release_resources(Guiyom_DRM_Context *context)
{
    int result;

    if (context->resources == NULL) {
        return 0;
    }

    if (!context->test_mode) {
        drmModeFreeResources(context->resources);
    }
    context->resources = NULL;
    result = guiyom_drm_cleanup_failure(
        &context->lifecycle,
        GUIYOM_DRM_CLEANUP_FREE_RESOURCES,
        -EIO);
    guiyom_drm_record_release(
        &context->lifecycle,
        GUIYOM_DRM_CLEANUP_FREE_RESOURCES,
        GUIYOM_DRM_OWN_RESOURCES,
        result);
    return result;
}

static void release_saved_connectors(Guiyom_DRM_Context *context)
{
    int result;

    if (context->saved_connectors == NULL) {
        return;
    }

    free(context->saved_connectors);
    context->saved_connectors = NULL;
    context->saved_connector_count = 0;
    result = guiyom_drm_cleanup_failure(
        &context->lifecycle,
        GUIYOM_DRM_CLEANUP_SAVED_CONNECTORS,
        -EIO);
    guiyom_drm_record_release(
        &context->lifecycle,
        GUIYOM_DRM_CLEANUP_SAVED_CONNECTORS,
        GUIYOM_DRM_OWN_SAVED_CONNECTORS,
        result);
}

static void release_saved_crtc(Guiyom_DRM_Context *context)
{
    int result;

    if (context->saved_crtc == NULL) {
        return;
    }

    if (!context->test_mode) {
        drmModeFreeCrtc(context->saved_crtc);
    }
    context->saved_crtc = NULL;
    result = guiyom_drm_cleanup_failure(
        &context->lifecycle,
        GUIYOM_DRM_CLEANUP_SAVED_CRTC,
        -EIO);
    guiyom_drm_record_release(
        &context->lifecycle,
        GUIYOM_DRM_CLEANUP_SAVED_CRTC,
        GUIYOM_DRM_OWN_SAVED_CRTC,
        result);
}

static void close_device(Guiyom_DRM_Context *context)
{
    int injected;
    int result;

    if (context->fd < 0) {
        return;
    }

    result = context->test_mode ? 0 :
             (close(context->fd) == 0 ? 0 : negative_errno(EIO));
    injected = guiyom_drm_cleanup_failure(
        &context->lifecycle,
        GUIYOM_DRM_CLEANUP_CLOSE_DEVICE,
        -EIO);
    result = injected != 0 ? injected : result;
    context->fd = -1;
    guiyom_drm_record_release(
        &context->lifecycle,
        GUIYOM_DRM_CLEANUP_CLOSE_DEVICE,
        GUIYOM_DRM_OWN_DEVICE,
        result);
}

void *guiyom_drm_init(
    void *ada_context,
    const struct guiyom_drm_test_plan *test_plan,
    struct guiyom_drm_diagnostic *diagnostic)
{
    struct guiyom_drm_lifecycle_tracker initial_tracker;
    Guiyom_DRM_Context *context;
    const char *device_path;
    int primary_code;
    int result;

    guiyom_drm_tracker_initialize(&initial_tracker, test_plan);
    result = guiyom_drm_stage_failure(
        &initial_tracker,
        GUIYOM_DRM_STAGE_CONTEXT_ALLOCATION,
        -ENOMEM);
    if (ada_context == NULL && result == 0) {
        result = -EINVAL;
    }
    if (result != 0) {
        guiyom_drm_record_primary_failure(
            &initial_tracker,
            GUIYOM_DRM_STAGE_CONTEXT_ALLOCATION,
            result);
        if (diagnostic != NULL) {
            *diagnostic = initial_tracker.diagnostic;
        }
        errno = -result;
        return NULL;
    }

    context = calloc(1, sizeof(*context));
    if (context == NULL) {
        result = -ENOMEM;
        guiyom_drm_record_primary_failure(
            &initial_tracker,
            GUIYOM_DRM_STAGE_CONTEXT_ALLOCATION,
            result);
        if (diagnostic != NULL) {
            *diagnostic = initial_tracker.diagnostic;
        }
        errno = ENOMEM;
        return NULL;
    }

    context->lifecycle = initial_tracker;
    context->test_mode = context->lifecycle.plan.enabled != 0;
    context->fd = -1;
    context->pending_buffer = -1;
    context->ada_context = ada_context;
    context->poll_failure_pending =
        context->lifecycle.plan.poll_failure_code;
    guiyom_drm_record_acquire(
        &context->lifecycle, GUIYOM_DRM_OWN_CONTEXT);

    result = fail_startup_stage(
        context, GUIYOM_DRM_STAGE_DEVICE_OPEN, -EIO);
    if (result != 0) {
        goto fail;
    }
    device_path = getenv("GUIYOM_DRM_DEVICE");
    if (device_path == NULL || device_path[0] == '\0') {
        device_path = "/dev/dri/card0";
    }
    context->fd = context->test_mode ?
        100 : open(device_path, O_RDWR | O_CLOEXEC);
    if (context->fd < 0) {
        result = negative_errno(EIO);
        guiyom_drm_record_primary_failure(
            &context->lifecycle, GUIYOM_DRM_STAGE_DEVICE_OPEN, result);
        goto fail;
    }
    guiyom_drm_record_acquire(
        &context->lifecycle, GUIYOM_DRM_OWN_DEVICE);
    context->lifecycle.diagnostic.lifecycle_state =
        GUIYOM_DRM_LIFECYCLE_DEVICE_OPENED;

    result = fail_startup_stage(
        context, GUIYOM_DRM_STAGE_MASTER_CHECK, -EACCES);
    if (result != 0) {
        goto fail;
    }
    if (!context->test_mode && !drmIsMaster(context->fd)) {
        result = -EACCES;
        guiyom_drm_record_primary_failure(
            &context->lifecycle,
            GUIYOM_DRM_STAGE_MASTER_CHECK,
            result);
        goto fail;
    }

    result = fail_startup_stage(
        context, GUIYOM_DRM_STAGE_RESOURCES_QUERY, -EIO);
    if (result != 0) {
        goto fail;
    }
    context->resources = context->test_mode ?
        (drmModeRes *) context : drmModeGetResources(context->fd);
    if (context->resources == NULL) {
        result = negative_errno(EIO);
        guiyom_drm_record_primary_failure(
            &context->lifecycle,
            GUIYOM_DRM_STAGE_RESOURCES_QUERY,
            result);
        goto fail;
    }
    guiyom_drm_record_acquire(
        &context->lifecycle, GUIYOM_DRM_OWN_RESOURCES);

    result = fail_startup_stage(
        context, GUIYOM_DRM_STAGE_OUTPUT_SELECTION, -ENODEV);
    if (result != 0) {
        goto fail;
    }
    if (context->test_mode) {
        context->connector_id = 1;
        context->encoder_id = 1;
        context->crtc_id = 1;
        context->screen_width = 640;
        context->screen_height = 480;
        memset(&context->mode, 0, sizeof(context->mode));
        context->mode.hdisplay = 640;
        context->mode.vdisplay = 480;
        result = 0;
    } else {
        result = select_output(context, context->resources);
    }
    if (result != 0) {
        guiyom_drm_record_primary_failure(
            &context->lifecycle,
            GUIYOM_DRM_STAGE_OUTPUT_SELECTION,
            result);
        goto fail;
    }
    context->lifecycle.diagnostic.lifecycle_state =
        GUIYOM_DRM_LIFECYCLE_RESOURCES_SELECTED;

    result = fail_startup_stage(
        context, GUIYOM_DRM_STAGE_PREVIOUS_CRTC_QUERY, -EIO);
    if (result != 0) {
        goto fail;
    }
    context->saved_crtc = context->test_mode ?
        (drmModeCrtc *) context :
        drmModeGetCrtc(context->fd, context->crtc_id);
    if (context->saved_crtc == NULL) {
        result = negative_errno(EIO);
        guiyom_drm_record_primary_failure(
            &context->lifecycle,
            GUIYOM_DRM_STAGE_PREVIOUS_CRTC_QUERY,
            result);
        goto fail;
    }
    guiyom_drm_record_acquire(
        &context->lifecycle, GUIYOM_DRM_OWN_SAVED_CRTC);

    result = fail_startup_stage(
        context, GUIYOM_DRM_STAGE_PREVIOUS_CONNECTORS, -ENOMEM);
    if (result != 0) {
        goto fail;
    }
    if (context->test_mode) {
        context->saved_connectors = calloc(1, sizeof(uint32_t));
        if (context->saved_connectors != NULL) {
            context->saved_connectors[0] = context->connector_id;
            context->saved_connector_count = 1;
            result = 0;
        } else {
            result = -ENOMEM;
        }
    } else {
        result = collect_saved_connectors(context, context->resources);
    }
    if (result != 0) {
        guiyom_drm_record_primary_failure(
            &context->lifecycle,
            GUIYOM_DRM_STAGE_PREVIOUS_CONNECTORS,
            result);
        goto fail;
    }
    guiyom_drm_record_acquire(
        &context->lifecycle, GUIYOM_DRM_OWN_SAVED_CONNECTORS);
    context->lifecycle.diagnostic.lifecycle_state =
        GUIYOM_DRM_LIFECYCLE_PREVIOUS_STATE_SAVED;

    result = release_resources(context);
    if (result != 0) {
        guiyom_drm_record_primary_failure(
            &context->lifecycle,
            GUIYOM_DRM_STAGE_PREVIOUS_CONNECTORS,
            result);
        goto fail;
    }

    result = create_dumb_buffer(
        context,
        context->screen_width,
        context->screen_height,
        &context->buffers[0],
        0,
        GUIYOM_DRM_STAGE_BUFFER_0);
    if (result != 0) {
        goto fail;
    }
    context->lifecycle.diagnostic.lifecycle_state =
        GUIYOM_DRM_LIFECYCLE_BUFFER_0_READY;

    result = create_dumb_buffer(
        context,
        context->screen_width,
        context->screen_height,
        &context->buffers[1],
        1,
        GUIYOM_DRM_STAGE_BUFFER_1);
    if (result != 0) {
        goto fail;
    }
    context->lifecycle.diagnostic.lifecycle_state =
        GUIYOM_DRM_LIFECYCLE_BUFFER_1_READY;

    result = fail_startup_stage(
        context, GUIYOM_DRM_STAGE_INITIAL_MODESET, -EIO);
    if (result != 0) {
        goto fail;
    }
    if (!context->test_mode &&
        drmModeSetCrtc(
            context->fd,
            context->crtc_id,
            context->buffers[0].fb_id,
            0,
            0,
            &context->connector_id,
            1,
            &context->mode) != 0) {
        result = negative_errno(EIO);
        guiyom_drm_record_primary_failure(
            &context->lifecycle,
            GUIYOM_DRM_STAGE_INITIAL_MODESET,
            result);
        goto fail;
    }
    context->modeset_active = 1;
    guiyom_drm_record_acquire(
        &context->lifecycle, GUIYOM_DRM_OWN_MODESET);
    context->lifecycle.diagnostic.lifecycle_state =
        GUIYOM_DRM_LIFECYCLE_MODESET_ACTIVE;

    result = initialize_input(context);
    if (result != 0) {
        goto fail;
    }

    context->mouse_x = context->screen_width / 2;
    context->mouse_y = context->screen_height / 2;
    context->flip_pending = context->test_mode &&
        context->lifecycle.plan.force_flip_pending != 0;
    context->lifecycle.diagnostic.lifecycle_state =
        GUIYOM_DRM_LIFECYCLE_RUNNING;
    copy_diagnostic(context, diagnostic);
    return context;

fail:
    primary_code = context->lifecycle.diagnostic.primary_failure_code;
    (void) guiyom_drm_cleanup(context, diagnostic);
    errno = primary_code < 0 ? -primary_code : EIO;
    return NULL;
}

int guiyom_drm_cleanup_partial_for_test(
    void *context_pointer,
    struct guiyom_drm_diagnostic *diagnostic)
{
    Guiyom_DRM_Context *context;
    int first_failure;

    context = context_pointer;
    if (context == NULL) {
        return 0;
    }
    if (!context->test_mode) {
        return -EINVAL;
    }

    guiyom_drm_begin_cleanup(&context->lifecycle);
    first_failure = drain_pending_flip(context);
    finalize_input(context);
    first_failure = remember_failure(
        first_failure,
        context->lifecycle.diagnostic.first_cleanup_failure_code);
    copy_diagnostic(context, diagnostic);
    return first_failure;
}

int guiyom_drm_cleanup(
    void *context_pointer,
    struct guiyom_drm_diagnostic *diagnostic)
{
    Guiyom_DRM_Context *context;
    int first_failure;
    int injected;
    int result;

    context = context_pointer;
    if (context == NULL) {
        return 0;
    }

    guiyom_drm_begin_cleanup(&context->lifecycle);
    first_failure = drain_pending_flip(context);
    finalize_input(context);
    first_failure = remember_failure(first_failure, restore_crtc(context));
    first_failure = remember_failure(
        first_failure, destroy_dumb_buffer(context, &context->buffers[1], 1));
    first_failure = remember_failure(
        first_failure, destroy_dumb_buffer(context, &context->buffers[0], 0));

    release_saved_connectors(context);
    release_saved_crtc(context);
    if (context->resources != NULL) {
        first_failure = remember_failure(
            first_failure, release_resources(context));
    }
    close_device(context);

    injected = guiyom_drm_cleanup_failure(
        &context->lifecycle,
        GUIYOM_DRM_CLEANUP_CONTEXT_STORAGE,
        -EIO);
    result = injected != 0 ? injected : 0;
    guiyom_drm_record_release(
        &context->lifecycle,
        GUIYOM_DRM_CLEANUP_CONTEXT_STORAGE,
        GUIYOM_DRM_OWN_CONTEXT,
        result);
    first_failure = remember_failure(first_failure, result);
    guiyom_drm_finish_cleanup(&context->lifecycle);
    first_failure = remember_failure(
        first_failure,
        context->lifecycle.diagnostic.first_cleanup_failure_code);
    copy_diagnostic(context, diagnostic);
    free(context);
    return first_failure;
}

int guiyom_drm_flush(
    void *context_pointer,
    const void *pixels,
    int width,
    int height)
{
    Guiyom_DRM_Context *context;
    struct drm_buffer *back_buffer;
    const uint8_t *source;
    uint8_t *destination;
    size_t source_stride;
    int back_index;
    int row;
    int result;

    context = context_pointer;
    if (context == NULL || pixels == NULL) {
        return -EINVAL;
    }
    if (width != context->screen_width ||
        height != context->screen_height ||
        width <= 0 || height <= 0) {
        return -EINVAL;
    }
    if (context->test_mode) {
        return 0;
    }

    result = wait_for_pending_flip(context, 1000);
    if (result != 0) {
        return result;
    }

    back_index = context->active_buffer ^ 1;
    back_buffer = &context->buffers[back_index];
    source = pixels;
    destination = back_buffer->map;
    source_stride = (size_t) width * 4U;

    if (destination == NULL ||
        source_stride > (size_t) back_buffer->pitch) {
        return -EOVERFLOW;
    }

    for (row = 0; row < height; row++) {
        memcpy(destination, source, source_stride);
        destination += back_buffer->pitch;
        source += source_stride;
    }

    if (drmModePageFlip(
            context->fd,
            context->crtc_id,
            back_buffer->fb_id,
            DRM_MODE_PAGE_FLIP_EVENT,
            context) != 0) {
        return negative_errno(EIO);
    }

    context->pending_buffer = back_index;
    context->flip_pending = 1;
    return 0;
}

int guiyom_drm_poll_events(void *context_pointer, int timeout_ms)
{
    Guiyom_DRM_Context *context;
    struct pollfd descriptors[2];
    int descriptor_count;
    int input_index;
    int result;
    int activity;

    context = context_pointer;
    if (context == NULL || context->fd < 0 || context->libinput == NULL) {
        return -EINVAL;
    }
    if (context->test_mode) {
        if (context->poll_failure_pending != 0) {
            result = context->poll_failure_pending;
            context->poll_failure_pending = 0;
            return result;
        }
        (void) poll(NULL, 0, timeout_ms);
        return 0;
    }

    descriptor_count = 1;
    input_index = -1;
    descriptors[0].fd = context->fd;
    descriptors[0].events = POLLIN;
    descriptors[0].revents = 0;

    result = libinput_get_fd(context->libinput);
    if (result >= 0) {
        input_index = descriptor_count;
        descriptors[descriptor_count].fd = result;
        descriptors[descriptor_count].events = POLLIN;
        descriptors[descriptor_count].revents = 0;
        descriptor_count++;
    }

    result = poll(descriptors, (nfds_t) descriptor_count, timeout_ms);
    if (result < 0) {
        return errno == EINTR ? 0 : negative_errno(EIO);
    }
    if (result == 0) {
        return 0;
    }

    activity = 0;
    if ((descriptors[0].revents & (POLLERR | POLLHUP | POLLNVAL)) != 0) {
        return -EIO;
    }
    if ((descriptors[0].revents & POLLIN) != 0) {
        result = handle_drm_event(context);
        if (result != 0) {
            return result;
        }
        activity++;
    }

    if (input_index >= 0) {
        if ((descriptors[input_index].revents &
             (POLLERR | POLLHUP | POLLNVAL)) != 0) {
            return -EIO;
        }
        if ((descriptors[input_index].revents & POLLIN) != 0) {
            result = process_input_events(context);
            if (result < 0) {
                return result;
            }
            activity += result;
        }
    }

    return activity;
}

int guiyom_drm_get_size(
    void *context_pointer,
    int *width,
    int *height)
{
    Guiyom_DRM_Context *context;

    context = context_pointer;
    if (context == NULL || width == NULL || height == NULL) {
        return -EINVAL;
    }

    *width = context->screen_width;
    *height = context->screen_height;
    return 0;
}
