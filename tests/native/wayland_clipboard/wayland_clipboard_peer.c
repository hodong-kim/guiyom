/* ========================================================================== */
/* wayland_clipboard_peer.c */
/* Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com> */
/* STRICTLY CONFIDENTIAL & PROPRIETARY */
/* ========================================================================== */
#define _POSIX_C_SOURCE 200809L

#include <errno.h>
#include <fcntl.h>
#include <poll.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <strings.h>
#include <sys/mman.h>
#include <sys/stat.h>
#include <sys/types.h>
#include <unistd.h>

#include <wayland-client.h>
#include "xdg-shell-client-protocol.h"

#define PEER_WIDTH 360
#define PEER_HEIGHT 180
#define PEER_MAX_TEXT_BYTES (16U * 1024U * 1024U)
#define PEER_IO_CHUNK 16384U
#define PEER_IO_BUDGET 4U

#define PEER_PROGRESS_PENDING 0
#define PEER_PROGRESS_COMPLETE 1
#define PEER_PROGRESS_RESOURCE_LIMIT 2
#define PEER_PROGRESS_FAILURE 3

static const char peer_mime_utf8[] = "text/plain;charset=utf-8";
static const char peer_mime_plain[] = "text/plain";

void guiyom_wayland_clipboard_acceptance_peer_destroy(void *state_ptr);

typedef struct peer_state peer_state_t;

typedef struct {
    struct wl_data_offer *proxy;
    unsigned sequence;
    int offers_utf8;
    int offers_plain;
} peer_offer_t;

typedef struct {
    peer_state_t *owner;
    struct wl_data_source *proxy;
    char *text;
    size_t length;
} peer_source_t;

struct peer_state {
    struct wl_display *display;
    struct wl_registry *registry;
    struct wl_compositor *compositor;
    struct wl_shm *shm;
    struct wl_seat *seat;
    struct wl_data_device_manager *manager;
    struct xdg_wm_base *wm_base;
    struct wl_data_device *data_device;
    struct wl_keyboard *keyboard;
    struct wl_pointer *pointer;
    struct wl_surface *surface;
    struct xdg_surface *xdg_surface;
    struct xdg_toplevel *toplevel;
    struct wl_buffer *buffer;
    void *buffer_map;
    size_t buffer_size;

    int configured;
    int mapped;
    int closed;
    int keyboard_focus;
    int pointer_focus;
    uint32_t latest_serial;

    peer_offer_t *pending_offer;
    peer_offer_t *selection_offer;
    unsigned selection_change_count;
    unsigned offer_count;
    unsigned receive_offer_sequence;
    unsigned receive_selection_change_count;
    int receive_mime_rank;

    peer_source_t *source;
    int selection_armed;
    int selection_applied;
    int source_cancelled;

    int incoming_fd;
    char *incoming_data;
    size_t incoming_length;
    size_t incoming_capacity;
    int incoming_terminal;
    int stalled_fd;
};

static uint32_t bounded_version(uint32_t advertised, uint32_t maximum) {
    return advertised < maximum ? advertised : maximum;
}

static int mime_rank(const char *mime) {
    if (!mime) return 0;
    if (strcasecmp(mime, peer_mime_utf8) == 0) return 2;
    if (strcasecmp(mime, peer_mime_plain) == 0) return 1;
    return 0;
}

static int set_fd_nonblocking_cloexec(int fd) {
    int flags;
    if (fd < 0) return -1;
    flags = fcntl(fd, F_GETFL, 0);
    if (flags < 0 || fcntl(fd, F_SETFL, flags | O_NONBLOCK) < 0) return -1;
    flags = fcntl(fd, F_GETFD, 0);
    if (flags < 0 || fcntl(fd, F_SETFD, flags | FD_CLOEXEC) < 0) return -1;
    return 0;
}

static int make_pipe(int fds[2]) {
    if (!fds || pipe(fds) != 0) return -1;
    if (set_fd_nonblocking_cloexec(fds[0]) != 0 ||
        set_fd_nonblocking_cloexec(fds[1]) != 0) {
        close(fds[0]);
        close(fds[1]);
        fds[0] = -1;
        fds[1] = -1;
        return -1;
    }
    return 0;
}

typedef struct {
    char ch;
    uint8_t rows[7];
} peer_glyph_t;

static const peer_glyph_t peer_font[] = {
    {' ', {0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00}},
    {'A', {0x0e, 0x11, 0x11, 0x1f, 0x11, 0x11, 0x11}},
    {'B', {0x1e, 0x11, 0x11, 0x1e, 0x11, 0x11, 0x1e}},
    {'C', {0x0f, 0x10, 0x10, 0x10, 0x10, 0x10, 0x0f}},
    {'D', {0x1e, 0x11, 0x11, 0x11, 0x11, 0x11, 0x1e}},
    {'E', {0x1f, 0x10, 0x10, 0x1e, 0x10, 0x10, 0x1f}},
    {'I', {0x1f, 0x04, 0x04, 0x04, 0x04, 0x04, 0x1f}},
    {'L', {0x10, 0x10, 0x10, 0x10, 0x10, 0x10, 0x1f}},
    {'N', {0x11, 0x19, 0x15, 0x13, 0x11, 0x11, 0x11}},
    {'O', {0x0e, 0x11, 0x11, 0x11, 0x11, 0x11, 0x0e}},
    {'P', {0x1e, 0x11, 0x11, 0x1e, 0x10, 0x10, 0x10}},
    {'R', {0x1e, 0x11, 0x11, 0x1e, 0x14, 0x12, 0x11}},
    {'W', {0x11, 0x11, 0x11, 0x15, 0x15, 0x15, 0x0a}},
    {'Y', {0x11, 0x11, 0x0a, 0x04, 0x04, 0x04, 0x04}},
};

static void peer_fill_rect(
    uint32_t *pixels, int x, int y, int width, int height, uint32_t color) {
    int x0;
    int y0;
    int x1;
    int y1;

    if (!pixels || width <= 0 || height <= 0) return;
    x0 = x < 0 ? 0 : x;
    y0 = y < 0 ? 0 : y;
    x1 = x + width > PEER_WIDTH ? PEER_WIDTH : x + width;
    y1 = y + height > PEER_HEIGHT ? PEER_HEIGHT : y + height;
    if (x0 >= x1 || y0 >= y1) return;

    for (int row = y0; row < y1; ++row) {
        for (int column = x0; column < x1; ++column) {
            pixels[(size_t)row * PEER_WIDTH + (size_t)column] = color;
        }
    }
}

static const uint8_t *peer_glyph_rows(char ch) {
    for (size_t i = 0; i < sizeof(peer_font) / sizeof(peer_font[0]); ++i) {
        if (peer_font[i].ch == ch) return peer_font[i].rows;
    }
    return peer_font[0].rows;
}

static int peer_text_width(const char *text, int scale) {
    size_t length;
    if (!text || scale <= 0) return 0;
    length = strlen(text);
    if (length == 0) return 0;
    if (length > (size_t)INT32_MAX / (size_t)(6 * scale)) return 0;
    return (int)length * 6 * scale - scale;
}

static void peer_draw_text(
    uint32_t *pixels, int x, int y, const char *text, int scale,
    uint32_t color) {
    int cursor = x;
    if (!pixels || !text || scale <= 0) return;

    for (const char *p = text; *p; ++p) {
        const uint8_t *rows = peer_glyph_rows(*p);
        for (int row = 0; row < 7; ++row) {
            for (int column = 0; column < 5; ++column) {
                if ((rows[row] & (uint8_t)(1U << (4 - column))) != 0) {
                    peer_fill_rect(
                        pixels,
                        cursor + column * scale,
                        y + row * scale,
                        scale,
                        scale,
                        color);
                }
            }
        }
        cursor += 6 * scale;
    }
}

static void paint_peer_buffer(peer_state_t *state) {
    static const char title[] = "WAYLAND CLIPBOARD PEER";
    static const char marker[] = "PEER";
    uint32_t *pixels;
    int width;

    if (!state || !state->buffer_map) return;
    pixels = (uint32_t *)state->buffer_map;

    peer_fill_rect(pixels, 0, 0, PEER_WIDTH, PEER_HEIGHT, UINT32_C(0xff111827));
    peer_fill_rect(
        pixels, 4, 4, PEER_WIDTH - 8, PEER_HEIGHT - 8, UINT32_C(0xffe5e7eb));
    peer_fill_rect(pixels, 4, 4, PEER_WIDTH - 8, 36, UINT32_C(0xff303846));

    width = peer_text_width(title, 2);
    peer_draw_text(
        pixels, (PEER_WIDTH - width) / 2, 15, title, 2, UINT32_C(0xffffffff));

    width = peer_text_width(marker, 5);
    peer_draw_text(
        pixels, (PEER_WIDTH - width) / 2, 72, marker, 5, UINT32_C(0xff303846));
}

static void offer_destroy(peer_offer_t *offer) {
    if (!offer) return;
    if (offer->proxy) {
        wl_proxy_set_user_data((struct wl_proxy *)offer->proxy, NULL);
        wl_data_offer_destroy(offer->proxy);
    }
    free(offer);
}

static void source_destroy(peer_source_t *source, int destroy_proxy) {
    if (!source) return;
    if (destroy_proxy && source->proxy) {
        wl_proxy_set_user_data((struct wl_proxy *)source->proxy, NULL);
        wl_data_source_destroy(source->proxy);
    }
    source->proxy = NULL;
    free(source->text);
    source->text = NULL;
    source->length = 0;
    free(source);
}

static void incoming_release(peer_state_t *state) {
    if (!state) return;
    if (state->incoming_fd >= 0) close(state->incoming_fd);
    state->incoming_fd = -1;
    free(state->incoming_data);
    state->incoming_data = NULL;
    state->incoming_length = 0;
    state->incoming_capacity = 0;
    state->incoming_terminal = PEER_PROGRESS_PENDING;
}

static int create_shm_buffer(peer_state_t *state) {
    char name[96];
    int fd = -1;
    struct wl_shm_pool *pool = NULL;
    size_t count;

    if (!state || !state->shm) return -1;
    state->buffer_size = (size_t)PEER_WIDTH * (size_t)PEER_HEIGHT * 4U;
    if (snprintf(name, sizeof(name), "/guiyom-wl-clip-%ld-%p",
                 (long)getpid(), (void *)state) <= 0) {
        return -1;
    }

    fd = shm_open(name, O_RDWR | O_CREAT | O_EXCL, 0600);
    if (fd < 0) return -1;
    (void)shm_unlink(name);
    if (ftruncate(fd, (off_t)state->buffer_size) != 0) {
        close(fd);
        return -1;
    }

    state->buffer_map = mmap(NULL, state->buffer_size, PROT_READ | PROT_WRITE,
                             MAP_SHARED, fd, 0);
    if (state->buffer_map == MAP_FAILED) {
        state->buffer_map = NULL;
        close(fd);
        return -1;
    }

    count = state->buffer_size / sizeof(uint32_t);
    if (count != (size_t)PEER_WIDTH * (size_t)PEER_HEIGHT) {
        munmap(state->buffer_map, state->buffer_size);
        state->buffer_map = NULL;
        close(fd);
        return -1;
    }
    paint_peer_buffer(state);

    pool = wl_shm_create_pool(state->shm, fd, (int32_t)state->buffer_size);
    close(fd);
    if (!pool) return -1;
    state->buffer = wl_shm_pool_create_buffer(
        pool, 0, PEER_WIDTH, PEER_HEIGHT, PEER_WIDTH * 4,
        WL_SHM_FORMAT_ARGB8888);
    wl_shm_pool_destroy(pool);
    return state->buffer ? 0 : -1;
}

static void wm_ping(void *data, struct xdg_wm_base *wm_base, uint32_t serial) {
    (void)data;
    xdg_wm_base_pong(wm_base, serial);
}

static const struct xdg_wm_base_listener wm_listener = {
    .ping = wm_ping,
};

static void xdg_surface_configure(
    void *data, struct xdg_surface *surface, uint32_t serial) {
    peer_state_t *state = (peer_state_t *)data;
    if (!state) return;
    xdg_surface_ack_configure(surface, serial);
    state->configured = 1;
    if (!state->mapped && state->buffer) {
        wl_surface_attach(state->surface, state->buffer, 0, 0);
        wl_surface_damage(state->surface, 0, 0, PEER_WIDTH, PEER_HEIGHT);
        wl_surface_commit(state->surface);
        state->mapped = 1;
    }
}

static const struct xdg_surface_listener xdg_surface_listener = {
    .configure = xdg_surface_configure,
};

static void toplevel_configure(
    void *data, struct xdg_toplevel *toplevel, int32_t width, int32_t height,
    struct wl_array *states) {
    (void)data;
    (void)toplevel;
    (void)width;
    (void)height;
    (void)states;
}

static void toplevel_close(void *data, struct xdg_toplevel *toplevel) {
    peer_state_t *state = (peer_state_t *)data;
    (void)toplevel;
    if (state) state->closed = 1;
}

static const struct xdg_toplevel_listener toplevel_listener = {
    .configure = toplevel_configure,
    .close = toplevel_close,
};

static void source_target(
    void *data, struct wl_data_source *source, const char *mime) {
    (void)data;
    (void)source;
    (void)mime;
}

static void source_send(
    void *data, struct wl_data_source *source_proxy,
    const char *mime, int32_t fd) {
    peer_source_t *source = (peer_source_t *)data;
    size_t offset = 0;
    unsigned interrupted = 0;
    (void)source_proxy;

    if (fd < 0) return;
    if (!source || mime_rank(mime) == 0) {
        close(fd);
        return;
    }
    while (offset < source->length) {
        ssize_t count = write(fd, source->text + offset, source->length - offset);
        if (count > 0) {
            offset += (size_t)count;
            interrupted = 0;
            continue;
        }
        if (count < 0 && errno == EINTR && interrupted++ < 8U) continue;
        break;
    }
    close(fd);
}

static void source_cancelled(void *data, struct wl_data_source *source_proxy) {
    peer_source_t *source = (peer_source_t *)data;
    peer_state_t *state;
    (void)source_proxy;
    if (!source) return;
    state = source->owner;
    if (state && state->source == source) {
        state->source = NULL;
        state->source_cancelled = 1;
    }
    source_destroy(source, 1);
}

static const struct wl_data_source_listener source_listener = {
    .target = source_target,
    .send = source_send,
    .cancelled = source_cancelled,
};

static void note_input_serial(peer_state_t *state, uint32_t serial) {
    if (!state || serial == 0) return;
    state->latest_serial = serial;
    if (state->selection_armed && state->source && state->data_device) {
        wl_data_device_set_selection(
            state->data_device, state->source->proxy, state->latest_serial);
        state->selection_armed = 0;
        state->selection_applied = 1;
        (void)wl_display_flush(state->display);
    }
}

static void keyboard_keymap(
    void *data, struct wl_keyboard *keyboard,
    uint32_t format, int32_t fd, uint32_t size) {
    (void)data;
    (void)keyboard;
    (void)format;
    (void)size;
    if (fd >= 0) close(fd);
}

static void keyboard_enter(
    void *data, struct wl_keyboard *keyboard, uint32_t serial,
    struct wl_surface *surface, struct wl_array *keys) {
    peer_state_t *state = (peer_state_t *)data;
    (void)keyboard;
    (void)serial;
    (void)surface;
    (void)keys;
    if (state) state->keyboard_focus = 1;
}

static void keyboard_leave(
    void *data, struct wl_keyboard *keyboard, uint32_t serial,
    struct wl_surface *surface) {
    peer_state_t *state = (peer_state_t *)data;
    (void)keyboard;
    (void)serial;
    (void)surface;
    if (state) state->keyboard_focus = 0;
}

static void keyboard_key(
    void *data, struct wl_keyboard *keyboard, uint32_t serial,
    uint32_t time, uint32_t key, uint32_t key_state) {
    peer_state_t *state = (peer_state_t *)data;
    (void)keyboard;
    (void)time;
    (void)key;
    if (state && key_state == WL_KEYBOARD_KEY_STATE_PRESSED) {
        note_input_serial(state, serial);
    }
}

static void keyboard_modifiers(
    void *data, struct wl_keyboard *keyboard, uint32_t serial,
    uint32_t depressed, uint32_t latched, uint32_t locked, uint32_t group) {
    (void)data;
    (void)keyboard;
    (void)serial;
    (void)depressed;
    (void)latched;
    (void)locked;
    (void)group;
}

static void keyboard_repeat_info(
    void *data, struct wl_keyboard *keyboard, int32_t rate, int32_t delay) {
    (void)data;
    (void)keyboard;
    (void)rate;
    (void)delay;
}

static const struct wl_keyboard_listener keyboard_listener = {
    .keymap = keyboard_keymap,
    .enter = keyboard_enter,
    .leave = keyboard_leave,
    .key = keyboard_key,
    .modifiers = keyboard_modifiers,
    .repeat_info = keyboard_repeat_info,
};

static void pointer_enter(
    void *data, struct wl_pointer *pointer, uint32_t serial,
    struct wl_surface *surface, wl_fixed_t x, wl_fixed_t y) {
    peer_state_t *state = (peer_state_t *)data;
    (void)pointer;
    (void)serial;
    (void)surface;
    (void)x;
    (void)y;
    if (state) state->pointer_focus = 1;
}

static void pointer_leave(
    void *data, struct wl_pointer *pointer, uint32_t serial,
    struct wl_surface *surface) {
    peer_state_t *state = (peer_state_t *)data;
    (void)pointer;
    (void)serial;
    (void)surface;
    if (state) state->pointer_focus = 0;
}

static void pointer_motion(
    void *data, struct wl_pointer *pointer,
    uint32_t time, wl_fixed_t x, wl_fixed_t y) {
    (void)data;
    (void)pointer;
    (void)time;
    (void)x;
    (void)y;
}

static void pointer_button(
    void *data, struct wl_pointer *pointer, uint32_t serial,
    uint32_t time, uint32_t button, uint32_t button_state) {
    peer_state_t *state = (peer_state_t *)data;
    (void)pointer;
    (void)time;
    (void)button;
    if (state && button_state == WL_POINTER_BUTTON_STATE_PRESSED) {
        note_input_serial(state, serial);
    }
}

static void pointer_axis(
    void *data, struct wl_pointer *pointer,
    uint32_t time, uint32_t axis, wl_fixed_t value) {
    (void)data;
    (void)pointer;
    (void)time;
    (void)axis;
    (void)value;
}

static const struct wl_pointer_listener pointer_listener = {
    .enter = pointer_enter,
    .leave = pointer_leave,
    .motion = pointer_motion,
    .button = pointer_button,
    .axis = pointer_axis,
};

static void seat_capabilities(
    void *data, struct wl_seat *seat, uint32_t capabilities) {
    peer_state_t *state = (peer_state_t *)data;
    if (!state) return;
    if ((capabilities & WL_SEAT_CAPABILITY_KEYBOARD) && !state->keyboard) {
        state->keyboard = wl_seat_get_keyboard(seat);
        if (state->keyboard) {
            wl_keyboard_add_listener(state->keyboard, &keyboard_listener, state);
        }
    }
    if ((capabilities & WL_SEAT_CAPABILITY_POINTER) && !state->pointer) {
        state->pointer = wl_seat_get_pointer(seat);
        if (state->pointer) {
            wl_pointer_add_listener(state->pointer, &pointer_listener, state);
        }
    }
}

static void seat_name(void *data, struct wl_seat *seat, const char *name) {
    (void)data;
    (void)seat;
    (void)name;
}

static const struct wl_seat_listener seat_listener = {
    .capabilities = seat_capabilities,
    .name = seat_name,
};

static void offer_mime(
    void *data, struct wl_data_offer *offer, const char *mime) {
    peer_offer_t *item = (peer_offer_t *)data;
    int rank;
    (void)offer;
    if (!item) return;
    rank = mime_rank(mime);
    if (rank == 2) item->offers_utf8 = 1;
    if (rank == 1) item->offers_plain = 1;
}

static const struct wl_data_offer_listener offer_listener = {
    .offer = offer_mime,
};

static void device_data_offer(
    void *data, struct wl_data_device *device, struct wl_data_offer *id) {
    peer_state_t *state = (peer_state_t *)data;
    peer_offer_t *offer;
    (void)device;
    if (!id) return;
    if (!state) {
        wl_data_offer_destroy(id);
        return;
    }
    offer = (peer_offer_t *)calloc(1, sizeof(*offer));
    if (!offer) {
        wl_data_offer_destroy(id);
        return;
    }
    offer->proxy = id;
    offer->sequence = ++state->offer_count;
    if (wl_data_offer_add_listener(id, &offer_listener, offer) != 0) {
        wl_data_offer_destroy(id);
        free(offer);
        return;
    }
    offer_destroy(state->pending_offer);
    state->pending_offer = offer;
}

static void device_enter(
    void *data, struct wl_data_device *device, uint32_t serial,
    struct wl_surface *surface, wl_fixed_t x, wl_fixed_t y,
    struct wl_data_offer *offer) {
    (void)data;
    (void)device;
    (void)serial;
    (void)surface;
    (void)x;
    (void)y;
    (void)offer;
}

static void device_leave(void *data, struct wl_data_device *device) {
    (void)data;
    (void)device;
}

static void device_motion(
    void *data, struct wl_data_device *device,
    uint32_t time, wl_fixed_t x, wl_fixed_t y) {
    (void)data;
    (void)device;
    (void)time;
    (void)x;
    (void)y;
}

static void device_drop(void *data, struct wl_data_device *device) {
    (void)data;
    (void)device;
}

static void device_selection(
    void *data, struct wl_data_device *device, struct wl_data_offer *id) {
    peer_state_t *state = (peer_state_t *)data;
    peer_offer_t *next = NULL;
    (void)device;
    if (!state) return;
    if (id && state->pending_offer && state->pending_offer->proxy == id) {
        next = state->pending_offer;
        state->pending_offer = NULL;
    } else if (id) {
        wl_data_offer_destroy(id);
    }
    offer_destroy(state->selection_offer);
    state->selection_offer = next;
    ++state->selection_change_count;
}

static const struct wl_data_device_listener data_device_listener = {
    .data_offer = device_data_offer,
    .enter = device_enter,
    .leave = device_leave,
    .motion = device_motion,
    .drop = device_drop,
    .selection = device_selection,
};

static void registry_global(
    void *data, struct wl_registry *registry, uint32_t name,
    const char *interface, uint32_t version) {
    peer_state_t *state = (peer_state_t *)data;
    if (!state || !interface) return;
    if (strcmp(interface, wl_compositor_interface.name) == 0 && !state->compositor) {
        /* The acceptance peer intentionally binds only the oldest protocol
         * versions sufficient for clipboard ownership and one input serial.
         * This keeps its event surface smaller than the production backend. */
        state->compositor = wl_registry_bind(
            registry, name, &wl_compositor_interface, bounded_version(version, 1));
    } else if (strcmp(interface, wl_shm_interface.name) == 0 && !state->shm) {
        state->shm = wl_registry_bind(
            registry, name, &wl_shm_interface, 1);
    } else if (strcmp(interface, wl_seat_interface.name) == 0 && !state->seat) {
        state->seat = wl_registry_bind(
            registry, name, &wl_seat_interface, bounded_version(version, 1));
        if (state->seat) wl_seat_add_listener(state->seat, &seat_listener, state);
    } else if (strcmp(interface, wl_data_device_manager_interface.name) == 0 &&
               !state->manager) {
        state->manager = wl_registry_bind(
            registry, name, &wl_data_device_manager_interface,
            bounded_version(version, 1));
    } else if (strcmp(interface, xdg_wm_base_interface.name) == 0 && !state->wm_base) {
        state->wm_base = wl_registry_bind(
            registry, name, &xdg_wm_base_interface, bounded_version(version, 1));
        if (state->wm_base) {
            xdg_wm_base_add_listener(state->wm_base, &wm_listener, state);
        }
    }
}

static void registry_remove(
    void *data, struct wl_registry *registry, uint32_t name) {
    (void)data;
    (void)registry;
    (void)name;
}

static const struct wl_registry_listener registry_listener = {
    .global = registry_global,
    .global_remove = registry_remove,
};

static int peer_pump(peer_state_t *state, int timeout_ms) {
    struct pollfd pfd;
    int result;
    if (!state || !state->display) return -1;
    if (wl_display_dispatch_pending(state->display) < 0) return -1;
    while (wl_display_prepare_read(state->display) != 0) {
        if (wl_display_dispatch_pending(state->display) < 0) return -1;
    }
    if (wl_display_flush(state->display) < 0 && errno != EAGAIN) {
        wl_display_cancel_read(state->display);
        return -1;
    }
    pfd.fd = wl_display_get_fd(state->display);
    pfd.events = POLLIN;
    pfd.revents = 0;
    result = poll(&pfd, 1, timeout_ms < 0 ? 0 : timeout_ms);
    if (result < 0) {
        wl_display_cancel_read(state->display);
        return errno == EINTR ? 0 : -1;
    }
    if (result > 0 && (pfd.revents & POLLIN)) {
        if (wl_display_read_events(state->display) < 0) return -1;
    } else {
        wl_display_cancel_read(state->display);
        if (result > 0 && (pfd.revents & (POLLERR | POLLHUP | POLLNVAL))) return -1;
    }
    if (wl_display_dispatch_pending(state->display) < 0) return -1;
    if (wl_display_flush(state->display) < 0 && errno != EAGAIN) return -1;
    return 0;
}

void *guiyom_wayland_clipboard_acceptance_peer_create(void) {
    peer_state_t *state = (peer_state_t *)calloc(1, sizeof(*state));
    if (!state) return NULL;
    state->incoming_fd = -1;
    state->stalled_fd = -1;
    state->display = wl_display_connect(NULL);
    if (!state->display) goto fail;
    state->registry = wl_display_get_registry(state->display);
    if (!state->registry ||
        wl_registry_add_listener(state->registry, &registry_listener, state) != 0) {
        goto fail;
    }
    if (wl_display_roundtrip(state->display) < 0 ||
        !state->compositor || !state->shm || !state->seat ||
        !state->manager || !state->wm_base) {
        goto fail;
    }
    if (wl_display_roundtrip(state->display) < 0) goto fail;
    state->data_device = wl_data_device_manager_get_data_device(
        state->manager, state->seat);
    if (!state->data_device ||
        wl_data_device_add_listener(
            state->data_device, &data_device_listener, state) != 0) {
        goto fail;
    }
    if (create_shm_buffer(state) != 0) goto fail;
    state->surface = wl_compositor_create_surface(state->compositor);
    if (!state->surface) goto fail;
    state->xdg_surface = xdg_wm_base_get_xdg_surface(state->wm_base, state->surface);
    if (!state->xdg_surface ||
        xdg_surface_add_listener(
            state->xdg_surface, &xdg_surface_listener, state) != 0) {
        goto fail;
    }
    state->toplevel = xdg_surface_get_toplevel(state->xdg_surface);
    if (!state->toplevel ||
        xdg_toplevel_add_listener(
            state->toplevel, &toplevel_listener, state) != 0) {
        goto fail;
    }
    xdg_toplevel_set_title(state->toplevel, "Wayland Clipboard Peer");
    xdg_toplevel_set_app_id(state->toplevel, "nimfsoft.guiyom.clipboard-peer");
    wl_surface_commit(state->surface);
    if (wl_display_flush(state->display) < 0 && errno != EAGAIN) goto fail;
    for (unsigned i = 0; i < 200U && !state->mapped; ++i) {
        if (peer_pump(state, 10) != 0) goto fail;
    }
    if (!state->mapped) goto fail;
    return state;

fail:
    guiyom_wayland_clipboard_acceptance_peer_destroy(state);
    return NULL;
}

void guiyom_wayland_clipboard_acceptance_peer_destroy(void *state_ptr) {
    peer_state_t *state = (peer_state_t *)state_ptr;
    if (!state) return;
    incoming_release(state);
    if (state->stalled_fd >= 0) close(state->stalled_fd);
    state->stalled_fd = -1;
    offer_destroy(state->pending_offer);
    offer_destroy(state->selection_offer);
    source_destroy(state->source, 1);
    state->source = NULL;
    if (state->buffer) wl_buffer_destroy(state->buffer);
    if (state->buffer_map) munmap(state->buffer_map, state->buffer_size);
    if (state->toplevel) xdg_toplevel_destroy(state->toplevel);
    if (state->xdg_surface) xdg_surface_destroy(state->xdg_surface);
    if (state->surface) wl_surface_destroy(state->surface);
    if (state->keyboard) {
        if (wl_keyboard_get_version(state->keyboard) >= WL_KEYBOARD_RELEASE_SINCE_VERSION)
            wl_keyboard_release(state->keyboard);
        else
            wl_keyboard_destroy(state->keyboard);
    }
    if (state->pointer) {
        if (wl_pointer_get_version(state->pointer) >= WL_POINTER_RELEASE_SINCE_VERSION)
            wl_pointer_release(state->pointer);
        else
            wl_pointer_destroy(state->pointer);
    }
    if (state->data_device) {
        if (wl_data_device_get_version(state->data_device) >=
            WL_DATA_DEVICE_RELEASE_SINCE_VERSION)
            wl_data_device_release(state->data_device);
        else
            wl_data_device_destroy(state->data_device);
    }
    if (state->manager) wl_data_device_manager_destroy(state->manager);
    if (state->seat) {
        if (wl_seat_get_version(state->seat) >= WL_SEAT_RELEASE_SINCE_VERSION)
            wl_seat_release(state->seat);
        else
            wl_seat_destroy(state->seat);
    }
    if (state->wm_base) xdg_wm_base_destroy(state->wm_base);
    if (state->shm) wl_shm_destroy(state->shm);
    if (state->compositor) wl_compositor_destroy(state->compositor);
    if (state->registry) wl_registry_destroy(state->registry);
    if (state->display) wl_display_disconnect(state->display);
    free(state);
}

int guiyom_wayland_clipboard_acceptance_peer_pump(
    void *state_ptr, int timeout_ms) {
    return peer_pump((peer_state_t *)state_ptr, timeout_ms);
}

int guiyom_wayland_clipboard_acceptance_peer_is_closed(void *state_ptr) {
    peer_state_t *state = (peer_state_t *)state_ptr;
    return state && state->closed ? 1 : 0;
}

int guiyom_wayland_clipboard_acceptance_peer_has_keyboard_focus(
    void *state_ptr) {
    peer_state_t *state = (peer_state_t *)state_ptr;
    return state && state->keyboard_focus ? 1 : 0;
}

unsigned guiyom_wayland_clipboard_acceptance_peer_selection_change_count(
    void *state_ptr) {
    peer_state_t *state = (peer_state_t *)state_ptr;
    return state ? state->selection_change_count : 0U;
}

unsigned guiyom_wayland_clipboard_acceptance_peer_offer_count(void *state_ptr) {
    peer_state_t *state = (peer_state_t *)state_ptr;
    return state ? state->offer_count : 0U;
}

unsigned guiyom_wayland_clipboard_acceptance_peer_selection_offer_sequence(
    void *state_ptr) {
    peer_state_t *state = (peer_state_t *)state_ptr;
    return state && state->selection_offer ? state->selection_offer->sequence : 0U;
}

unsigned guiyom_wayland_clipboard_acceptance_peer_receive_offer_sequence(
    void *state_ptr) {
    peer_state_t *state = (peer_state_t *)state_ptr;
    return state ? state->receive_offer_sequence : 0U;
}

unsigned guiyom_wayland_clipboard_acceptance_peer_receive_selection_change_count(
    void *state_ptr) {
    peer_state_t *state = (peer_state_t *)state_ptr;
    return state ? state->receive_selection_change_count : 0U;
}

int guiyom_wayland_clipboard_acceptance_peer_receive_mime_rank(void *state_ptr) {
    peer_state_t *state = (peer_state_t *)state_ptr;
    return state ? state->receive_mime_rank : 0;
}

int guiyom_wayland_clipboard_acceptance_peer_arm_selection(
    void *state_ptr, const void *text_ptr, size_t length) {
    peer_state_t *state = (peer_state_t *)state_ptr;
    peer_source_t *source;
    if (!state || !state->manager || !state->data_device || state->source ||
        length > PEER_MAX_TEXT_BYTES || (length > 0 && !text_ptr)) {
        return -1;
    }
    source = (peer_source_t *)calloc(1, sizeof(*source));
    if (!source) return -1;
    source->owner = state;
    source->length = length;
    if (length > 0) {
        source->text = (char *)malloc(length);
        if (!source->text) {
            free(source);
            return -1;
        }
        memcpy(source->text, text_ptr, length);
    }
    source->proxy = wl_data_device_manager_create_data_source(state->manager);
    if (!source->proxy ||
        wl_data_source_add_listener(source->proxy, &source_listener, source) != 0) {
        source_destroy(source, source->proxy != NULL);
        return -1;
    }
    wl_data_source_offer(source->proxy, peer_mime_utf8);
    wl_data_source_offer(source->proxy, peer_mime_plain);
    state->source = source;
    state->selection_armed = 1;
    state->selection_applied = 0;
    state->source_cancelled = 0;
    return wl_display_flush(state->display) < 0 && errno != EAGAIN ? -1 : 0;
}

int guiyom_wayland_clipboard_acceptance_peer_selection_applied(void *state_ptr) {
    peer_state_t *state = (peer_state_t *)state_ptr;
    return state && state->selection_applied ? 1 : 0;
}

int guiyom_wayland_clipboard_acceptance_peer_source_cancelled(void *state_ptr) {
    peer_state_t *state = (peer_state_t *)state_ptr;
    return state && state->source_cancelled ? 1 : 0;
}

static int begin_receive(peer_state_t *state, int keep_stalled) {
    int fds[2] = {-1, -1};
    const char *mime;
    int rank;
    if (!state || !state->selection_offer || state->incoming_fd >= 0 ||
        state->stalled_fd >= 0) {
        return -1;
    }
    if (state->selection_offer->offers_utf8) {
        mime = peer_mime_utf8;
        rank = 2;
    } else if (state->selection_offer->offers_plain) {
        mime = peer_mime_plain;
        rank = 1;
    } else {
        return -1;
    }
    if (make_pipe(fds) != 0) return -1;
    state->receive_offer_sequence = state->selection_offer->sequence;
    state->receive_selection_change_count = state->selection_change_count;
    state->receive_mime_rank = rank;
    wl_data_offer_receive(state->selection_offer->proxy, mime, fds[1]);
    close(fds[1]);
    if (keep_stalled) {
        state->stalled_fd = fds[0];
    } else {
        incoming_release(state);
        state->incoming_fd = fds[0];
        state->incoming_terminal = PEER_PROGRESS_PENDING;
    }
    return wl_display_flush(state->display) < 0 && errno != EAGAIN ? -1 : 0;
}

int guiyom_wayland_clipboard_acceptance_peer_begin_receive(void *state_ptr) {
    return begin_receive((peer_state_t *)state_ptr, 0);
}

static int incoming_reserve(peer_state_t *state, size_t needed) {
    size_t capacity;
    char *replacement;
    if (!state || needed > PEER_MAX_TEXT_BYTES) return -1;
    if (needed <= state->incoming_capacity) return 0;
    capacity = state->incoming_capacity ? state->incoming_capacity : 4096U;
    while (capacity < needed) {
        if (capacity >= PEER_MAX_TEXT_BYTES / 2U) {
            capacity = PEER_MAX_TEXT_BYTES;
            break;
        }
        capacity *= 2U;
    }
    replacement = (char *)realloc(state->incoming_data, capacity);
    if (!replacement) return -1;
    state->incoming_data = replacement;
    state->incoming_capacity = capacity;
    return 0;
}

int guiyom_wayland_clipboard_acceptance_peer_receive_progress(void *state_ptr) {
    peer_state_t *state = (peer_state_t *)state_ptr;
    unsigned char chunk[PEER_IO_CHUNK];
    unsigned work = 0;
    unsigned interrupted = 0;
    if (!state || state->incoming_fd < 0) return PEER_PROGRESS_FAILURE;
    if (state->incoming_terminal != PEER_PROGRESS_PENDING)
        return state->incoming_terminal;
    while (work < PEER_IO_BUDGET) {
        ssize_t count = read(state->incoming_fd, chunk, sizeof(chunk));
        if (count > 0) {
            size_t amount = (size_t)count;
            if (amount > PEER_MAX_TEXT_BYTES - state->incoming_length ||
                incoming_reserve(state, state->incoming_length + amount) != 0) {
                state->incoming_terminal = PEER_PROGRESS_RESOURCE_LIMIT;
                return state->incoming_terminal;
            }
            memcpy(state->incoming_data + state->incoming_length, chunk, amount);
            state->incoming_length += amount;
            ++work;
            continue;
        }
        if (count == 0) {
            state->incoming_terminal = PEER_PROGRESS_COMPLETE;
            return state->incoming_terminal;
        }
        if (errno == EAGAIN || errno == EWOULDBLOCK)
            return PEER_PROGRESS_PENDING;
        if (errno == EINTR && interrupted++ < 8U) continue;
        state->incoming_terminal = PEER_PROGRESS_FAILURE;
        return state->incoming_terminal;
    }
    return PEER_PROGRESS_PENDING;
}

const void *guiyom_wayland_clipboard_acceptance_peer_receive_data(
    void *state_ptr) {
    peer_state_t *state = (peer_state_t *)state_ptr;
    return state ? state->incoming_data : NULL;
}

size_t guiyom_wayland_clipboard_acceptance_peer_receive_length(void *state_ptr) {
    peer_state_t *state = (peer_state_t *)state_ptr;
    return state ? state->incoming_length : 0;
}

void guiyom_wayland_clipboard_acceptance_peer_receive_release(void *state_ptr) {
    incoming_release((peer_state_t *)state_ptr);
}

int guiyom_wayland_clipboard_acceptance_peer_receive_and_close(void *state_ptr) {
    peer_state_t *state = (peer_state_t *)state_ptr;
    int fds[2] = {-1, -1};
    const char *mime;
    if (!state || !state->selection_offer) return -1;
    if (state->selection_offer->offers_utf8)
        mime = peer_mime_utf8;
    else if (state->selection_offer->offers_plain)
        mime = peer_mime_plain;
    else
        return -1;
    if (make_pipe(fds) != 0) return -1;
    wl_data_offer_receive(state->selection_offer->proxy, mime, fds[1]);
    close(fds[1]);
    close(fds[0]);
    return wl_display_flush(state->display) < 0 && errno != EAGAIN ? -1 : 0;
}

int guiyom_wayland_clipboard_acceptance_peer_begin_stalled_receive(
    void *state_ptr) {
    return begin_receive((peer_state_t *)state_ptr, 1);
}
