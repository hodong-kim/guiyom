/* src/guiyom/display/wayland/guiyom-display-wayland-c.c
 * Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
 * STRICTLY CONFIDENTIAL & PROPRIETARY
 */
/*
 * Guiyom Wayland protocol glue.
 * Handles XDG surface handshakes and wl_seat/wl_keyboard XKB ingress.
 */

#define _POSIX_C_SOURCE 200809L
#include <stdint.h>
#include <limits.h>
#include <errno.h>
#include <fcntl.h>
#include <pthread.h>
#include <signal.h>
#include <stdlib.h>
#include <string.h>
#include <strings.h>
#include <time.h>
#include <sys/mman.h>
#include <unistd.h>
#include <wayland-client.h>
#include <xkbcommon/xkbcommon.h>
#include "xdg-shell-client-protocol.h"
#include "viewporter-client-protocol.h"
#include "xdg-decoration-unstable-v1-client-protocol.h"
#include "cursor-shape-v1-client-protocol.h"
#include "fractional-scale-v1-client-protocol.h"

/* ----------------------------------------------------------------------------
 * [Ada Callbacks] Exported from guiyom-display-wayland.adb
 * ------------------------------------------------------------------------- */
extern void guiyom_wayland_on_keyboard_focus(
    void* ctx_ptr, uint64_t handle, int focused);
extern void guiyom_wayland_on_input_serial(
    void* ctx_ptr, uint32_t serial);
extern void guiyom_wayland_on_clipboard_changed(void* ctx_ptr);
extern void guiyom_wayland_on_keyboard_key(
    void* ctx_ptr,
    uint64_t handle,
    int pressed,
    uint32_t code,
    uint32_t keyval,
    uint32_t standard_known,
    uint32_t standard_active,
    uint64_t model_known,
    uint64_t model_active,
    uint32_t timestamp);
extern void guiyom_wayland_on_buffer_release(
    void* ctx_ptr, uint64_t handle, int redraw);
extern void guiyom_wayland_on_csd_redraw(
    void* ctx_ptr, uint64_t handle);
extern void guiyom_wayland_on_surface_configured(
    void* ctx_ptr, uint64_t handle);
extern void guiyom_wayland_on_surface_scale(
    void* ctx_ptr, uint64_t handle, uint32_t numerator, uint32_t denominator);
extern void guiyom_wayland_on_decoration_configure(
    void* ctx_ptr, uint64_t handle, uint32_t mode);
extern void guiyom_wayland_on_toplevel_configure(
    void* ctx_ptr, uint64_t handle, int32_t width, int32_t height);
extern void guiyom_wayland_on_toplevel_close(
    void* ctx_ptr, uint64_t handle);
extern void guiyom_wayland_on_pointer_focus(
    void* ctx_ptr, uint64_t handle, int focused, int32_t x, int32_t y);
extern void guiyom_wayland_on_pointer_motion(
    void* ctx_ptr, uint64_t handle, int32_t x, int32_t y, uint32_t time);
extern void guiyom_wayland_on_pointer_button(
    void* ctx_ptr, uint64_t handle, int pressed, uint32_t button,
    int32_t x, int32_t y, uint32_t standard_known,
    uint32_t standard_active, uint64_t model_known, uint64_t model_active,
    uint32_t time);
extern void guiyom_wayland_on_pointer_axis(
    void* ctx_ptr, uint64_t handle, int32_t delta_x, int32_t delta_y,
    int32_t x, int32_t y, uint32_t time);
extern void guiyom_wayland_on_registry_global(
    void* ctx_ptr, void* registry, uint32_t name,
    const char* interface_name, uint32_t version);
extern void guiyom_wayland_on_registry_global_remove(
    void* ctx_ptr, void* registry, uint32_t name);

void* guiyom_wayland_display_get_registry(void* display) {
  return wl_display_get_registry((struct wl_display*)display);
}

static void registry_global_forward(
    void* data,
    struct wl_registry* registry,
    uint32_t name,
    const char* interface_name,
    uint32_t version) {
  guiyom_wayland_on_registry_global(
      data, registry, name, interface_name, version);
}

static void registry_global_remove_forward(
    void* data, struct wl_registry* registry, uint32_t name) {
  guiyom_wayland_on_registry_global_remove(data, registry, name);
}

static const struct wl_registry_listener registry_listener = {
    .global = registry_global_forward,
    .global_remove = registry_global_remove_forward,
};

int guiyom_wayland_registry_add_listener(void* registry, void* data) {
  if (!registry || !data) return -1;
  return wl_registry_add_listener(
      (struct wl_registry*)registry, &registry_listener, data);
}

static uint32_t guiyom_wayland_bound_version(
    uint32_t advertised, uint32_t supported) {
  return advertised < supported ? advertised : supported;
}

void* guiyom_wayland_bind_compositor(
    void* registry, uint32_t name, uint32_t advertised) {
  if (!registry || advertised == 0) return NULL;
  return wl_registry_bind(
      (struct wl_registry*)registry,
      name,
      &wl_compositor_interface,
      guiyom_wayland_bound_version(advertised, 6));
}

void* guiyom_wayland_bind_shm(
    void* registry, uint32_t name, uint32_t advertised) {
  if (!registry || advertised == 0) return NULL;
  return wl_registry_bind(
      (struct wl_registry*)registry,
      name,
      &wl_shm_interface,
      guiyom_wayland_bound_version(advertised, 1));
}

void* guiyom_wayland_bind_wm_base(
    void* registry, uint32_t name, uint32_t advertised) {
  if (!registry || advertised == 0) return NULL;
  return wl_registry_bind(
      (struct wl_registry*)registry,
      name,
      &xdg_wm_base_interface,
      guiyom_wayland_bound_version(advertised, 1));
}

void* guiyom_wayland_bind_seat(
    void* registry, uint32_t name, uint32_t advertised) {
  if (!registry || advertised == 0) return NULL;
  return wl_registry_bind(
      (struct wl_registry*)registry,
      name,
      &wl_seat_interface,
      guiyom_wayland_bound_version(advertised, 7));
}

void* guiyom_wayland_bind_viewporter(
    void* registry, uint32_t name, uint32_t advertised) {
  if (!registry || advertised == 0) return NULL;
  return wl_registry_bind(
      (struct wl_registry*)registry,
      name,
      &wp_viewporter_interface,
      guiyom_wayland_bound_version(advertised, 1));
}

void* guiyom_wayland_bind_fractional_scale_manager(
    void* registry, uint32_t name, uint32_t advertised) {
  if (!registry || advertised == 0) return NULL;
  return wl_registry_bind(
      (struct wl_registry*)registry,
      name,
      &wp_fractional_scale_manager_v1_interface,
      guiyom_wayland_bound_version(advertised, 1));
}

void* guiyom_wayland_bind_decoration_manager(
    void* registry, uint32_t name, uint32_t advertised) {
  if (!registry || advertised == 0) return NULL;
  return wl_registry_bind(
      (struct wl_registry*)registry,
      name,
      &zxdg_decoration_manager_v1_interface,
      guiyom_wayland_bound_version(advertised, 1));
}

void* guiyom_wayland_bind_cursor_shape_manager(
    void* registry, uint32_t name, uint32_t advertised) {
  if (!registry || advertised == 0) return NULL;
  return wl_registry_bind(
      (struct wl_registry*)registry,
      name,
      &wp_cursor_shape_manager_v1_interface,
      guiyom_wayland_bound_version(advertised, 1));
}

void guiyom_wayland_registry_destroy(void* registry) {
  if (registry) wl_registry_destroy((struct wl_registry*)registry);
}

void guiyom_wayland_compositor_destroy(void* compositor) {
  if (compositor) wl_compositor_destroy((struct wl_compositor*)compositor);
}

void guiyom_wayland_shm_destroy(void* shm) {
  if (shm) wl_shm_destroy((struct wl_shm*)shm);
}

void guiyom_wayland_wm_base_destroy(void* wm_base) {
  if (wm_base) xdg_wm_base_destroy((struct xdg_wm_base*)wm_base);
}

void guiyom_wayland_viewporter_destroy(void* viewporter) {
  if (viewporter) wp_viewporter_destroy((struct wp_viewporter*)viewporter);
}

void guiyom_wayland_fractional_scale_manager_destroy(void* manager) {
  if (manager) {
    wp_fractional_scale_manager_v1_destroy(
        (struct wp_fractional_scale_manager_v1*)manager);
  }
}

void guiyom_wayland_decoration_manager_destroy(void* manager) {
  if (manager) {
    zxdg_decoration_manager_v1_destroy(
        (struct zxdg_decoration_manager_v1*)manager);
  }
}

void guiyom_wayland_cursor_shape_manager_destroy(void* manager) {
  if (manager) {
    wp_cursor_shape_manager_v1_destroy(
        (struct wp_cursor_shape_manager_v1*)manager);
  }
}

void* guiyom_wayland_compositor_create_surface(void* compositor) {
  return wl_compositor_create_surface((struct wl_compositor*)compositor);
}

void guiyom_wayland_surface_commit(void* surface) {
  wl_surface_commit((struct wl_surface*)surface);
}

void guiyom_wayland_surface_attach(
  void* surface, void* buffer, int32_t x, int32_t y) {
  wl_surface_attach((struct wl_surface*)surface,
                    (struct wl_buffer*)buffer,
                    x,
                    y);
}

void guiyom_wayland_surface_damage(
  void* surface, int32_t x, int32_t y, int32_t width, int32_t height) {
  wl_surface_damage((struct wl_surface*)surface, x, y, width, height);
}

void guiyom_wayland_surface_destroy(void* surface) {
  wl_surface_destroy((struct wl_surface*)surface);
}

void* guiyom_wayland_shm_create_pool(void* shm, int fd, int32_t size) {
  return wl_shm_create_pool((struct wl_shm*)shm, fd, size);
}

void* guiyom_wayland_shm_pool_create_buffer(
  void* pool, int32_t offset, int32_t width, int32_t height,
  int32_t stride, uint32_t format) {
  return wl_shm_pool_create_buffer((struct wl_shm_pool*)pool,
                                   offset,
                                   width,
                                   height,
                                   stride,
                                   format);
}

void guiyom_wayland_shm_pool_destroy(void* pool) {
  wl_shm_pool_destroy((struct wl_shm_pool*)pool);
}

void guiyom_wayland_buffer_destroy(void* buffer) {
  wl_buffer_destroy((struct wl_buffer*)buffer);
}

/* ----------------------------------------------------------------------------
 * [Window State Structure]
 * ------------------------------------------------------------------------- */
enum guiyom_surface_construction {
    GUIYOM_SURFACE_ALLOCATED,
    GUIYOM_SURFACE_COMMON_STARTED,
    GUIYOM_SURFACE_COMMON_READY,
    GUIYOM_SURFACE_XDG_STARTED,
    GUIYOM_SURFACE_XDG_READY,
    GUIYOM_SURFACE_INITIAL_COMMIT_ATTEMPTED,
    GUIYOM_SURFACE_NATIVE_RETIRED
};
enum guiyom_surface_result {
    GUIYOM_SURFACE_OK = 0,
    GUIYOM_SURFACE_INVALID_STATE = 1,
    GUIYOM_SURFACE_SETUP_FAILED = 2
};
typedef struct {
    enum guiyom_surface_construction construction;
    void* ctx_ptr;
    uint64_t handle;
    struct wl_compositor* compositor;
    struct wl_surface* wl_surface;
    struct xdg_surface* xdg_surface;
    struct xdg_toplevel* xdg_toplevel;
    struct wp_viewport* viewport;
    struct wp_fractional_scale_v1* fractional_scale;
    struct zxdg_toplevel_decoration_v1* decoration;
    int csd_active;
    int activated;
    int maximized;
    int fullscreen;
    int csd_hover_part;
    int csd_pressed_part;
    int32_t client_width;
    int32_t client_height;
    int size_limits_valid;
    int resizable;
    int size_limits_csd_visible;
    int32_t minimum_client_width;
    int32_t minimum_client_height;
    int32_t maximum_client_width;
    int32_t maximum_client_height;
} guiyom_wayland_window_t;

/* Common storage presence never establishes an initialized xdg role. */
static int window_xdg_ready(const guiyom_wayland_window_t* win) {
    return win && win->wl_surface && win->xdg_surface && win->xdg_toplevel &&
        win->construction == GUIYOM_SURFACE_INITIAL_COMMIT_ATTEMPTED;
}
int guiyom_wayland_xdg_role_ready(void* state) {
    return window_xdg_ready(state);
}


#define GUIYOM_CSD_BORDER 6
#define GUIYOM_CSD_TITLEBAR 28
#define GUIYOM_CSD_RADIUS 8
#define GUIYOM_CSD_BUTTON_SIZE 18
#define GUIYOM_CSD_BUTTON_GAP 3
#define GUIYOM_CSD_BUTTON_RELIEF 2

typedef struct {
    int32_t border;
    int32_t titlebar_height;
    int32_t radius;
    int32_t button_size;
    int32_t button_gap;
    int32_t button_relief;
    int32_t button_trailing_inset;
    int32_t button_top;
    int32_t keyline;
} guiyom_wayland_csd_layout_t;

typedef struct {
    int32_t left;
    int32_t top;
    int32_t width;
    int32_t height;
} guiyom_wayland_csd_rect_t;

_Static_assert(GUIYOM_CSD_BORDER > 0, "CSD border must be positive");
_Static_assert(GUIYOM_CSD_TITLEBAR > 0, "CSD titlebar must be positive");
_Static_assert(GUIYOM_CSD_RADIUS >= 0, "CSD radius must be non-negative");
_Static_assert(GUIYOM_CSD_BUTTON_SIZE > 0, "CSD button size must be positive");
_Static_assert(GUIYOM_CSD_BUTTON_GAP >= 0, "CSD button gap must be non-negative");
_Static_assert(GUIYOM_CSD_BUTTON_RELIEF >= 0, "CSD button relief must be non-negative");
_Static_assert(
    GUIYOM_CSD_BUTTON_RELIEF <= GUIYOM_CSD_BUTTON_SIZE / 2,
    "CSD button relief must fit inside the control allocation");
_Static_assert(
    GUIYOM_CSD_RADIUS <= INT32_MAX - GUIYOM_CSD_BUTTON_GAP,
    "CSD trailing inset must fit int32");
_Static_assert(
    GUIYOM_CSD_BORDER + GUIYOM_CSD_BUTTON_SIZE <= GUIYOM_CSD_TITLEBAR,
    "CSD button must fit below the top resize border");

static guiyom_wayland_csd_layout_t csd_layout_metrics(void) {
    guiyom_wayland_csd_layout_t layout;
    int32_t centered =
        (GUIYOM_CSD_TITLEBAR - GUIYOM_CSD_BUTTON_SIZE) / 2;

    layout.border = GUIYOM_CSD_BORDER;
    layout.titlebar_height = GUIYOM_CSD_TITLEBAR;
    layout.radius = GUIYOM_CSD_RADIUS;
    layout.button_size = GUIYOM_CSD_BUTTON_SIZE;
    layout.button_gap = GUIYOM_CSD_BUTTON_GAP;
    layout.button_relief = GUIYOM_CSD_BUTTON_RELIEF;
    layout.button_trailing_inset =
        GUIYOM_CSD_RADIUS + GUIYOM_CSD_BUTTON_GAP;
    layout.button_top =
        centered < GUIYOM_CSD_BORDER ? GUIYOM_CSD_BORDER : centered;
    layout.keyline = 1;
    return layout;
}

static int csd_button_rect(
    int32_t surface_width,
    const guiyom_wayland_csd_layout_t* layout,
    int index_from_right,
    guiyom_wayland_csd_rect_t* rect) {
    int64_t step;
    int64_t left;

    if (!layout || !rect || surface_width <= 0 ||
        index_from_right < 0 || index_from_right >= 3 ||
        layout->titlebar_height <= 0 || layout->button_size <= 0 ||
        layout->button_gap < 0 || layout->button_trailing_inset < 0 ||
        layout->button_top < 0 ||
        layout->button_top > layout->titlebar_height - layout->button_size) {
        return -1;
    }

    step = (int64_t)layout->button_size + (int64_t)layout->button_gap;
    left = (int64_t)surface_width -
        (int64_t)layout->button_trailing_inset -
        (int64_t)layout->button_size -
        (int64_t)index_from_right * step;
    if (left < 0 || left > INT32_MAX ||
        left + layout->button_size > surface_width) {
        return -1;
    }

    rect->left = (int32_t)left;
    rect->top = layout->button_top;
    rect->width = layout->button_size;
    rect->height = layout->button_size;
    return 0;
}

typedef struct {
    guiyom_wayland_csd_rect_t front;
    guiyom_wayland_csd_rect_t relief;
    int32_t radius;
    int32_t border_width;
    int32_t press_offset;
    int32_t visible_depth;
} guiyom_wayland_csd_button_visual_t;

static int csd_button_visual_geometry(
    const guiyom_wayland_csd_rect_t* rect,
    const guiyom_wayland_csd_layout_t* layout,
    int pressed,
    guiyom_wayland_csd_button_visual_t* visual) {
    int32_t relief;
    int32_t front_area_height;
    int32_t diameter;
    int32_t face_left;
    int32_t face_top;
    int32_t press_offset;
    int32_t border_width;

    if (!rect || !layout || !visual ||
        rect->width <= 0 || rect->height <= 0 ||
        layout->button_relief < 0 || layout->keyline <= 0) {
        return -1;
    }

    relief = layout->button_relief;
    if (relief > rect->height / 2) relief = rect->height / 2;
    front_area_height = rect->height - relief;
    diameter = rect->width < front_area_height ?
        rect->width : front_area_height;
    if (diameter <= 0) return -1;

    face_left = rect->left + (rect->width - diameter) / 2;
    face_top = rect->top + (front_area_height - diameter) / 2;
    press_offset = pressed ? layout->keyline : 0;
    if (press_offset > relief) press_offset = relief;
    border_width = layout->keyline;
    if (border_width > diameter / 2) border_width = diameter / 2;

    visual->front.left = face_left;
    visual->front.top = face_top + press_offset;
    visual->front.width = diameter;
    visual->front.height = diameter;
    visual->relief.left = face_left;
    visual->relief.top = face_top + relief;
    visual->relief.width = diameter;
    visual->relief.height = diameter;
    visual->radius = diameter / 2;
    visual->border_width = border_width;
    visual->press_offset = press_offset;
    visual->visible_depth = relief - press_offset;
    return 0;
}

typedef enum {
    GUIYOM_CSD_PART_NONE = 0,
    GUIYOM_CSD_PART_CLIENT = 1,
    GUIYOM_CSD_PART_TITLEBAR = 2,
    GUIYOM_CSD_PART_MINIMIZE = 3,
    GUIYOM_CSD_PART_MAXIMIZE = 4,
    GUIYOM_CSD_PART_CLOSE = 5,
    GUIYOM_CSD_PART_RESIZE_TOP = 6,
    GUIYOM_CSD_PART_RESIZE_BOTTOM = 7,
    GUIYOM_CSD_PART_RESIZE_LEFT = 8,
    GUIYOM_CSD_PART_RESIZE_RIGHT = 9,
    GUIYOM_CSD_PART_RESIZE_TOP_LEFT = 10,
    GUIYOM_CSD_PART_RESIZE_TOP_RIGHT = 11,
    GUIYOM_CSD_PART_RESIZE_BOTTOM_LEFT = 12,
    GUIYOM_CSD_PART_RESIZE_BOTTOM_RIGHT = 13
} guiyom_wayland_csd_part_t;

static int guiyom_wayland_csd_metrics(
    int32_t client_width,
    int32_t client_height,
    int32_t* surface_width,
    int32_t* surface_height,
    int32_t* client_x,
    int32_t* client_y) {
    guiyom_wayland_csd_layout_t layout;
    int64_t width;
    int64_t height;

    if (client_width <= 0 || client_height <= 0 || !surface_width ||
        !surface_height || !client_x || !client_y) {
        return -1;
    }

    layout = csd_layout_metrics();
    width = (int64_t)client_width + (2 * (int64_t)layout.border);
    height = (int64_t)client_height +
        (int64_t)layout.titlebar_height + (int64_t)layout.border;
    if (width > INT32_MAX || height > INT32_MAX) return -1;

    *surface_width = (int32_t)width;
    *surface_height = (int32_t)height;
    *client_x = layout.border;
    *client_y = layout.titlebar_height;
    return 0;
}

static int window_csd_visible(const guiyom_wayland_window_t* win);

static int size_limit_to_window_geometry(
    int32_t client_value, int32_t decoration_extent, int32_t* result) {
    int64_t value;

    if (!result || client_value < 0 || decoration_extent < 0) return -1;
    if (client_value == 0) {
        *result = 0;
        return 0;
    }

    value = (int64_t)client_value + decoration_extent;
    if (value > INT32_MAX) return -1;
    *result = (int32_t)value;
    return 0;
}

static int size_limits_to_window_geometry(
    int csd_active,
    int32_t minimum_width,
    int32_t minimum_height,
    int32_t maximum_width,
    int32_t maximum_height,
    int32_t* geometry_minimum_width,
    int32_t* geometry_minimum_height,
    int32_t* geometry_maximum_width,
    int32_t* geometry_maximum_height) {
    guiyom_wayland_csd_layout_t layout;
    int32_t width_decoration = 0;
    int32_t height_decoration = 0;

    if (csd_active) {
        layout = csd_layout_metrics();
        width_decoration = 2 * layout.border;
        height_decoration = layout.titlebar_height + layout.border;
    }

    if (size_limit_to_window_geometry(
            minimum_width, width_decoration, geometry_minimum_width) != 0 ||
        size_limit_to_window_geometry(
            minimum_height, height_decoration, geometry_minimum_height) != 0 ||
        size_limit_to_window_geometry(
            maximum_width, width_decoration, geometry_maximum_width) != 0 ||
        size_limit_to_window_geometry(
            maximum_height, height_decoration, geometry_maximum_height) != 0) {
        return -1;
    }

    if (*geometry_maximum_width > 0 &&
        *geometry_minimum_width > *geometry_maximum_width) {
        return -1;
    }
    if (*geometry_maximum_height > 0 &&
        *geometry_minimum_height > *geometry_maximum_height) {
        return -1;
    }
    return 0;
}

int guiyom_wayland_size_limits_to_geometry_for_test(
    int csd_active,
    int32_t minimum_width,
    int32_t minimum_height,
    int32_t maximum_width,
    int32_t maximum_height,
    int32_t* geometry_minimum_width,
    int32_t* geometry_minimum_height,
    int32_t* geometry_maximum_width,
    int32_t* geometry_maximum_height) {
    return size_limits_to_window_geometry(
        csd_active != 0, minimum_width, minimum_height,
        maximum_width, maximum_height,
        geometry_minimum_width, geometry_minimum_height,
        geometry_maximum_width, geometry_maximum_height);
}

static int window_buffer_metrics(
    guiyom_wayland_window_t* win,
    int32_t client_width,
    int32_t client_height,
    int32_t* surface_width,
    int32_t* surface_height,
    int32_t* client_x,
    int32_t* client_y);

typedef struct {
    int32_t surface_width;
    int32_t surface_height;
    int32_t client_x;
    int32_t client_y;
    int32_t client_width;
    int32_t client_height;
    int32_t right_border;
    int32_t bottom_border;
    guiyom_wayland_csd_layout_t layout;
} guiyom_wayland_physical_csd_metrics_t;

static int scale_floor_positive(
    int32_t value, uint32_t numerator, uint32_t denominator, int32_t* result) {
    uint64_t product;
    uint64_t scaled;
    if (value < 0 || numerator == 0 || denominator == 0 || !result) return -1;
    product = (uint64_t)(uint32_t)value * (uint64_t)numerator;
    scaled = product / denominator;
    if (scaled > INT32_MAX) return -1;
    *result = (int32_t)scaled;
    return 0;
}

static int scale_ceil_positive(
    int32_t value, uint32_t numerator, uint32_t denominator, int32_t* result) {
    uint64_t product;
    uint64_t scaled;
    if (value < 0 || numerator == 0 || denominator == 0 || !result) return -1;
    product = (uint64_t)(uint32_t)value * (uint64_t)numerator;
    scaled = product / denominator;
    if (product % denominator != 0) ++scaled;
    if (scaled > INT32_MAX) return -1;
    *result = (int32_t)scaled;
    return 0;
}

static int scale_nearest_positive(
    int32_t value, uint32_t numerator, uint32_t denominator, int32_t* result) {
    uint64_t product;
    uint64_t scaled;
    if (value < 0 || numerator == 0 || denominator == 0 || !result) return -1;
    product = (uint64_t)(uint32_t)value * (uint64_t)numerator;
    scaled = product / denominator;
    if ((product % denominator) * 2U >= denominator) ++scaled;
    if (scaled > INT32_MAX) return -1;
    *result = (int32_t)scaled;
    return 0;
}

static int physical_csd_metrics(
    guiyom_wayland_window_t* win,
    int32_t logical_client_width,
    int32_t logical_client_height,
    int32_t physical_client_width,
    int32_t physical_client_height,
    uint32_t numerator,
    uint32_t denominator,
    guiyom_wayland_physical_csd_metrics_t* metrics,
    int32_t* logical_surface_width,
    int32_t* logical_surface_height) {
    int32_t logical_width;
    int32_t logical_height;
    int32_t logical_client_x;
    int32_t logical_client_y;
    int32_t scaled;
    int32_t max_button_top;
    int64_t trailing;
    guiyom_wayland_csd_layout_t logical_layout;

    if (!win || !metrics || !logical_surface_width || !logical_surface_height ||
        logical_client_width <= 0 || logical_client_height <= 0 ||
        physical_client_width <= 0 || physical_client_height <= 0 ||
        numerator == 0 || denominator == 0) {
        return -1;
    }
    if (window_buffer_metrics(
            win, logical_client_width, logical_client_height,
            &logical_width, &logical_height,
            &logical_client_x, &logical_client_y) != 0) {
        return -1;
    }

    memset(metrics, 0, sizeof(*metrics));
    *logical_surface_width = logical_width;
    *logical_surface_height = logical_height;

    if (!window_csd_visible(win)) {
        metrics->surface_width = physical_client_width;
        metrics->surface_height = physical_client_height;
        metrics->client_width = physical_client_width;
        metrics->client_height = physical_client_height;
        return 0;
    }

    if (scale_ceil_positive(
            logical_width, numerator, denominator,
            &metrics->surface_width) != 0 ||
        scale_ceil_positive(
            logical_height, numerator, denominator,
            &metrics->surface_height) != 0 ||
        scale_floor_positive(
            logical_client_x, numerator, denominator,
            &metrics->client_x) != 0 ||
        scale_floor_positive(
            logical_client_y, numerator, denominator,
            &metrics->client_y) != 0) {
        return -1;
    }

    metrics->client_width = physical_client_width;
    metrics->client_height = physical_client_height;
    if (metrics->client_x > metrics->surface_width - physical_client_width ||
        metrics->client_y > metrics->surface_height - physical_client_height) {
        return -1;
    }
    metrics->right_border =
        metrics->surface_width - metrics->client_x - physical_client_width;
    metrics->bottom_border =
        metrics->surface_height - metrics->client_y - physical_client_height;

    logical_layout = csd_layout_metrics();
    metrics->layout.border = metrics->client_x;
    metrics->layout.titlebar_height = metrics->client_y;

    if (scale_ceil_positive(
            logical_layout.radius, numerator, denominator,
            &metrics->layout.radius) != 0 ||
        scale_ceil_positive(
            logical_layout.button_size, numerator, denominator,
            &metrics->layout.button_size) != 0 ||
        scale_nearest_positive(
            logical_layout.button_gap, numerator, denominator, &scaled) != 0) {
        return -1;
    }
    metrics->layout.button_gap = scaled > 0 ? scaled : 1;

    if (scale_nearest_positive(
            logical_layout.button_relief, numerator, denominator, &scaled) != 0) {
        return -1;
    }
    metrics->layout.button_relief =
        logical_layout.button_relief > 0 && scaled == 0 ? 1 : scaled;

    trailing = (int64_t)metrics->layout.radius +
        (int64_t)metrics->layout.button_gap;
    if (trailing > INT32_MAX) return -1;
    metrics->layout.button_trailing_inset = (int32_t)trailing;

    if (scale_nearest_positive(
            logical_layout.button_top, numerator, denominator, &scaled) != 0) {
        return -1;
    }
    metrics->layout.button_top = scaled;
    max_button_top =
        metrics->layout.titlebar_height - metrics->layout.button_size;
    if (max_button_top < 0) return -1;
    if (metrics->layout.button_top > max_button_top) {
        metrics->layout.button_top = max_button_top;
    }

    if (scale_nearest_positive(
            logical_layout.keyline, numerator, denominator, &scaled) != 0) {
        return -1;
    }
    metrics->layout.keyline = scaled > 0 ? scaled : 1;
    return 0;
}

int guiyom_wayland_window_scaled_buffer_metrics(
    void* win_data_ptr,
    int32_t logical_client_width,
    int32_t logical_client_height,
    int32_t physical_client_width,
    int32_t physical_client_height,
    uint32_t numerator,
    uint32_t denominator,
    int32_t* physical_surface_width,
    int32_t* physical_surface_height,
    int32_t* physical_client_x,
    int32_t* physical_client_y,
    int32_t* logical_surface_width,
    int32_t* logical_surface_height) {
    guiyom_wayland_physical_csd_metrics_t metrics;
    if (!physical_surface_width || !physical_surface_height ||
        !physical_client_x || !physical_client_y ||
        physical_csd_metrics(
            (guiyom_wayland_window_t*)win_data_ptr,
            logical_client_width, logical_client_height,
            physical_client_width, physical_client_height,
            numerator, denominator, &metrics,
            logical_surface_width, logical_surface_height) != 0) {
        return -1;
    }
    *physical_surface_width = metrics.surface_width;
    *physical_surface_height = metrics.surface_height;
    *physical_client_x = metrics.client_x;
    *physical_client_y = metrics.client_y;
    return 0;
}

int guiyom_wayland_csd_scaled_metrics_for_test(
    int32_t logical_client_width,
    int32_t logical_client_height,
    int32_t physical_client_width,
    int32_t physical_client_height,
    uint32_t numerator,
    uint32_t denominator,
    int32_t* physical_surface_width,
    int32_t* physical_surface_height,
    int32_t* physical_client_x,
    int32_t* physical_client_y,
    int32_t* logical_surface_width,
    int32_t* logical_surface_height) {
    guiyom_wayland_window_t win;
    memset(&win, 0, sizeof(win));
    win.csd_active = 1;
    return guiyom_wayland_window_scaled_buffer_metrics(
        &win, logical_client_width, logical_client_height,
        physical_client_width, physical_client_height,
        numerator, denominator,
        physical_surface_width, physical_surface_height,
        physical_client_x, physical_client_y,
        logical_surface_width, logical_surface_height);
}

int guiyom_wayland_csd_scaled_button_rect_for_test(
    int32_t logical_client_width,
    int32_t logical_client_height,
    int32_t physical_client_width,
    int32_t physical_client_height,
    uint32_t numerator,
    uint32_t denominator,
    int index_from_right,
    int32_t* left,
    int32_t* top,
    int32_t* width,
    int32_t* height) {
    guiyom_wayland_window_t win;
    guiyom_wayland_physical_csd_metrics_t metrics;
    guiyom_wayland_csd_rect_t rect;
    int32_t logical_surface_width;
    int32_t logical_surface_height;

    if (!left || !top || !width || !height) return -1;

    memset(&win, 0, sizeof(win));
    win.csd_active = 1;
    if (physical_csd_metrics(
            &win, logical_client_width, logical_client_height,
            physical_client_width, physical_client_height,
            numerator, denominator, &metrics,
            &logical_surface_width, &logical_surface_height) != 0 ||
        csd_button_rect(
            metrics.surface_width, &metrics.layout,
            index_from_right, &rect) != 0) {
        return -1;
    }

    *left = rect.left;
    *top = rect.top;
    *width = rect.width;
    *height = rect.height;
    return 0;
}

int guiyom_wayland_csd_scaled_button_visual_for_test(
    int32_t logical_client_width,
    int32_t logical_client_height,
    int32_t physical_client_width,
    int32_t physical_client_height,
    uint32_t numerator,
    uint32_t denominator,
    int index_from_right,
    int pressed,
    int32_t* face_left,
    int32_t* face_top,
    int32_t* face_diameter,
    int32_t* relief_top,
    int32_t* visible_depth,
    int32_t* press_offset) {
    guiyom_wayland_window_t win;
    guiyom_wayland_physical_csd_metrics_t metrics;
    guiyom_wayland_csd_rect_t rect;
    guiyom_wayland_csd_button_visual_t visual;
    int32_t logical_surface_width;
    int32_t logical_surface_height;

    if (!face_left || !face_top || !face_diameter ||
        !relief_top || !visible_depth || !press_offset) {
        return -1;
    }

    memset(&win, 0, sizeof(win));
    win.csd_active = 1;
    if (physical_csd_metrics(
            &win, logical_client_width, logical_client_height,
            physical_client_width, physical_client_height,
            numerator, denominator, &metrics,
            &logical_surface_width, &logical_surface_height) != 0 ||
        csd_button_rect(
            metrics.surface_width, &metrics.layout,
            index_from_right, &rect) != 0 ||
        csd_button_visual_geometry(
            &rect, &metrics.layout, pressed != 0, &visual) != 0) {
        return -1;
    }

    *face_left = visual.front.left;
    *face_top = visual.front.top;
    *face_diameter = visual.front.width;
    *relief_top = visual.relief.top;
    *visible_depth = visual.visible_depth;
    *press_offset = visual.press_offset;
    return 0;
}

static int32_t csd_effective_radius(
    int32_t surface_width,
    int32_t surface_height,
    int32_t configured_radius) {
    int32_t radius = configured_radius;
    int32_t width_limit;
    int32_t height_limit;

    if (surface_width <= 0 || surface_height <= 0 || radius <= 0) return 0;
    width_limit = surface_width / 2;
    height_limit = surface_height / 2;
    if (radius > width_limit) radius = width_limit;
    if (radius > height_limit) radius = height_limit;
    return radius;
}

static int point_in_rounded_bounds(
    int32_t surface_width,
    int32_t surface_height,
    int32_t configured_radius,
    int32_t x,
    int32_t y) {
    int32_t radius;
    int32_t local_x;
    int32_t local_y;
    int64_t dx;
    int64_t dy;
    int64_t diameter;

    if (x < 0 || y < 0 || x >= surface_width || y >= surface_height) {
        return 0;
    }

    radius = csd_effective_radius(
        surface_width, surface_height, configured_radius);
    if (radius <= 0) return 1;

    local_x = x;
    if (x >= surface_width - radius) local_x = surface_width - 1 - x;
    local_y = y;
    if (y >= surface_height - radius) local_y = surface_height - 1 - y;

    if (local_x >= radius || local_y >= radius) return 1;

    dx = (int64_t)(2 * (radius - local_x) - 1);
    dy = (int64_t)(2 * (radius - local_y) - 1);
    diameter = (int64_t)(2 * radius);
    return dx * dx + dy * dy <= diameter * diameter;
}

static int32_t rounded_row_inset(
    int32_t surface_width,
    int32_t surface_height,
    int32_t configured_radius,
    int32_t y) {
    int32_t x;
    int32_t radius = csd_effective_radius(
        surface_width, surface_height, configured_radius);

    if (radius <= 0 || y < 0 || y >= surface_height) return 0;
    if (y >= radius && y < surface_height - radius) return 0;

    for (x = 0; x < radius; ++x) {
        if (point_in_rounded_bounds(
                surface_width, surface_height, radius, x, y)) {
            return x;
        }
    }
    return radius;
}

static int apply_csd_input_region(
    guiyom_wayland_window_t* win,
    int32_t surface_width,
    int32_t surface_height) {
    struct wl_region* region;
    guiyom_wayland_csd_layout_t layout;
    int32_t radius;
    int32_t y;

    if (!win || !win->wl_surface || !win->compositor ||
        surface_width <= 0 || surface_height <= 0) {
        return -1;
    }

    layout = csd_layout_metrics();
    region = wl_compositor_create_region(win->compositor);
    if (!region) return -1;

    radius = win->maximized ? 0 :
        csd_effective_radius(surface_width, surface_height, layout.radius);
    if (radius <= 0) {
        wl_region_add(region, 0, 0, surface_width, surface_height);
    } else {
        if (surface_height > 2 * radius) {
            wl_region_add(
                region, 0, radius,
                surface_width, surface_height - 2 * radius);
        }
        for (y = 0; y < radius; ++y) {
            int32_t inset = rounded_row_inset(
                surface_width, surface_height, radius, y);
            int32_t width = surface_width - 2 * inset;
            int32_t bottom = surface_height - 1 - y;

            if (width <= 0) continue;
            wl_region_add(region, inset, y, width, 1);
            if (bottom != y) {
                wl_region_add(region, inset, bottom, width, 1);
            }
        }
    }

    wl_surface_set_input_region(win->wl_surface, region);
    wl_region_destroy(region);
    return 0;
}

static void notify_csd_redraw(guiyom_wayland_window_t* win) {
    if (!win || !win->ctx_ptr || win->handle == 0) return;
    guiyom_wayland_on_csd_redraw(win->ctx_ptr, win->handle);
}

static void set_csd_hover_part(
    guiyom_wayland_window_t* win, guiyom_wayland_csd_part_t part) {
    if (!win || win->csd_hover_part == (int)part) return;
    win->csd_hover_part = (int)part;
    notify_csd_redraw(win);
}

static void set_csd_pressed_part(
    guiyom_wayland_window_t* win, guiyom_wayland_csd_part_t part) {
    if (!win || win->csd_pressed_part == (int)part) return;
    win->csd_pressed_part = (int)part;
    notify_csd_redraw(win);
}

static int is_csd_control_button(guiyom_wayland_csd_part_t part) {
    return part == GUIYOM_CSD_PART_CLOSE ||
        part == GUIYOM_CSD_PART_MAXIMIZE ||
        part == GUIYOM_CSD_PART_MINIMIZE;
}

static guiyom_wayland_csd_part_t guiyom_wayland_csd_hit_test_impl(
    int32_t client_width,
    int32_t client_height,
    int rounded,
    int32_t x,
    int32_t y) {
    guiyom_wayland_csd_layout_t layout;
    guiyom_wayland_csd_rect_t button_rect;
    int32_t surface_width;
    int32_t surface_height;
    int32_t client_x;
    int32_t client_y;
    int left;
    int right;
    int top;
    int bottom;
    int index;

    layout = csd_layout_metrics();
    if (guiyom_wayland_csd_metrics(
            client_width, client_height, &surface_width, &surface_height,
            &client_x, &client_y) != 0 ||
        x < 0 || y < 0 || x >= surface_width || y >= surface_height ||
        (rounded &&
         !point_in_rounded_bounds(
             surface_width, surface_height, layout.radius, x, y))) {
        return GUIYOM_CSD_PART_NONE;
    }

    left = x < layout.border;
    right = x >= surface_width - layout.border;
    top = y < layout.border;
    bottom = y >= surface_height - layout.border;

    if (top && left) return GUIYOM_CSD_PART_RESIZE_TOP_LEFT;
    if (top && right) return GUIYOM_CSD_PART_RESIZE_TOP_RIGHT;
    if (bottom && left) return GUIYOM_CSD_PART_RESIZE_BOTTOM_LEFT;
    if (bottom && right) return GUIYOM_CSD_PART_RESIZE_BOTTOM_RIGHT;
    if (top) return GUIYOM_CSD_PART_RESIZE_TOP;
    if (bottom) return GUIYOM_CSD_PART_RESIZE_BOTTOM;
    if (left && y >= client_y) return GUIYOM_CSD_PART_RESIZE_LEFT;
    if (right && y >= client_y) return GUIYOM_CSD_PART_RESIZE_RIGHT;

    if (x >= client_x && x < client_x + client_width &&
        y >= client_y && y < client_y + client_height) {
        return GUIYOM_CSD_PART_CLIENT;
    }

    if (y < layout.titlebar_height) {
        for (index = 0; index < 3; ++index) {
            if (csd_button_rect(
                    surface_width, &layout, index, &button_rect) != 0) {
                continue;
            }
            if (x >= button_rect.left &&
                x < button_rect.left + button_rect.width &&
                y >= button_rect.top &&
                y < button_rect.top + button_rect.height) {
                if (index == 0) return GUIYOM_CSD_PART_CLOSE;
                if (index == 1) return GUIYOM_CSD_PART_MAXIMIZE;
                return GUIYOM_CSD_PART_MINIMIZE;
            }
        }
        return GUIYOM_CSD_PART_TITLEBAR;
    }

    return GUIYOM_CSD_PART_NONE;
}

int guiyom_wayland_csd_metrics_for_test(
    int32_t client_width,
    int32_t client_height,
    int32_t* surface_width,
    int32_t* surface_height,
    int32_t* client_x,
    int32_t* client_y) {
    return guiyom_wayland_csd_metrics(
        client_width, client_height, surface_width, surface_height, client_x,
        client_y);
}

int guiyom_wayland_csd_hit_test_for_test(
    int32_t client_width, int32_t client_height, int32_t x, int32_t y) {
    return (int)guiyom_wayland_csd_hit_test_impl(
        client_width, client_height, 1, x, y);
}

int guiyom_wayland_csd_hit_test_mode_for_test(
    int32_t client_width,
    int32_t client_height,
    int rounded,
    int32_t x,
    int32_t y) {
    return (int)guiyom_wayland_csd_hit_test_impl(
        client_width, client_height, rounded != 0, x, y);
}

static int guiyom_wayland_csd_window_geometry(
    int32_t client_width,
    int32_t client_height,
    int32_t* geometry_x,
    int32_t* geometry_y,
    int32_t* geometry_width,
    int32_t* geometry_height) {
    int32_t client_x;
    int32_t client_y;

    if (!geometry_x || !geometry_y || !geometry_width || !geometry_height ||
        guiyom_wayland_csd_metrics(
            client_width, client_height, geometry_width, geometry_height,
            &client_x, &client_y) != 0) {
        return -1;
    }

    /* Functional CSD is part of the user's visible Window bounds. */
    *geometry_x = 0;
    *geometry_y = 0;
    return 0;
}

int guiyom_wayland_csd_window_geometry_for_test(
    int32_t client_width,
    int32_t client_height,
    int32_t* geometry_x,
    int32_t* geometry_y,
    int32_t* geometry_width,
    int32_t* geometry_height) {
    return guiyom_wayland_csd_window_geometry(
        client_width, client_height, geometry_x, geometry_y,
        geometry_width, geometry_height);
}

static guiyom_wayland_window_t* surface_window(struct wl_surface* surface) {
    if (!surface) return NULL;
    return (guiyom_wayland_window_t*)wl_surface_get_user_data(surface);
}

static int window_csd_visible(const guiyom_wayland_window_t* win) {
    return win && win->csd_active && !win->fullscreen;
}

static int csd_geometry_to_client_size(
    int32_t geometry_width,
    int32_t geometry_height,
    int32_t* client_width,
    int32_t* client_height) {
    guiyom_wayland_csd_layout_t layout;

    if (!client_width || !client_height || geometry_width < 0 ||
        geometry_height < 0) {
        return -1;
    }

    layout = csd_layout_metrics();
    *client_width = geometry_width;
    *client_height = geometry_height;

    if (geometry_width > 0) {
        if (geometry_width <= 2 * layout.border) return -1;
        *client_width = geometry_width - 2 * layout.border;
    }
    if (geometry_height > 0) {
        if (geometry_height <= layout.titlebar_height + layout.border) {
            return -1;
        }
        *client_height =
            geometry_height - layout.titlebar_height - layout.border;
    }
    return 0;
}

int guiyom_wayland_csd_geometry_to_client_for_test(
    int32_t geometry_width,
    int32_t geometry_height,
    int32_t* client_width,
    int32_t* client_height) {
    return csd_geometry_to_client_size(
        geometry_width, geometry_height, client_width, client_height);
}

static int csd_surface_to_client_coordinates(
    int32_t surface_x,
    int32_t surface_y,
    int32_t* client_x,
    int32_t* client_y) {
    guiyom_wayland_csd_layout_t layout;

    if (!client_x || !client_y) return -1;
    layout = csd_layout_metrics();
    *client_x = surface_x - layout.border;
    *client_y = surface_y - layout.titlebar_height;
    return 0;
}

static int window_point_to_client(
    guiyom_wayland_window_t* win,
    int32_t surface_x,
    int32_t surface_y,
    int32_t* client_x,
    int32_t* client_y) {
    if (!win || !client_x || !client_y) return 0;
    if (!window_csd_visible(win)) {
        *client_x = surface_x;
        *client_y = surface_y;
        return 1;
    }
    if (guiyom_wayland_csd_hit_test_impl(
            win->client_width, win->client_height, !win->maximized,
            surface_x, surface_y) !=
        GUIYOM_CSD_PART_CLIENT) {
        return 0;
    }
    return csd_surface_to_client_coordinates(
        surface_x, surface_y, client_x, client_y) == 0;
}

/* ----------------------------------------------------------------------------
 * wl_seat / wl_keyboard + XKB
 * ------------------------------------------------------------------------- */
#define GUIYOM_WAYLAND_MAX_KEYMAP_BYTES (4U * 1024U * 1024U)

typedef struct {
    void* ctx_ptr;
    int borrowed_pointer_only;
    uint64_t borrowed_focus_handle;
    uint64_t borrowed_focus_attempt;
    struct wl_seat* seat;
    struct wl_keyboard* keyboard;
    struct wl_pointer* pointer;
    struct wl_surface* pointer_focus_surface;
    int32_t pointer_x;
    int32_t pointer_y;
    int32_t axis_x;
    int32_t axis_y;
    int32_t axis_fallback_x;
    int32_t axis_fallback_y;
    uint32_t axis_time;
    uint32_t client_button_mask;
    int client_pointer_inside;
    guiyom_wayland_csd_part_t csd_pressed_part;
    struct wp_cursor_shape_manager_v1* cursor_shape_manager;
    struct wp_cursor_shape_device_v1* cursor_shape_device;
    uint32_t pointer_enter_serial;
    int pointer_enter_valid;
    uint32_t applied_cursor_shape;
    struct xkb_context* xkb_context;
    struct xkb_keymap* xkb_keymap;
    struct xkb_state* xkb_state;
    /* Allocation alone does not establish compositor modifier authority. */
    int xkb_modifiers_valid;
    struct wl_surface* focus_surface;
    int32_t repeat_rate;
    int32_t repeat_delay;
    uint64_t repeat_generation;
    uint32_t repeat_key;
    int repeat_active;
    int repeat_started;
} guiyom_wayland_input_t;

static int csd_part_is_resize(guiyom_wayland_csd_part_t part) {
    return part >= GUIYOM_CSD_PART_RESIZE_TOP &&
        part <= GUIYOM_CSD_PART_RESIZE_BOTTOM_RIGHT;
}

static uint32_t cursor_shape_for_csd_part(guiyom_wayland_csd_part_t part) {
    switch (part) {
        case GUIYOM_CSD_PART_RESIZE_TOP:
            return WP_CURSOR_SHAPE_DEVICE_V1_SHAPE_N_RESIZE;
        case GUIYOM_CSD_PART_RESIZE_BOTTOM:
            return WP_CURSOR_SHAPE_DEVICE_V1_SHAPE_S_RESIZE;
        case GUIYOM_CSD_PART_RESIZE_LEFT:
            return WP_CURSOR_SHAPE_DEVICE_V1_SHAPE_W_RESIZE;
        case GUIYOM_CSD_PART_RESIZE_RIGHT:
            return WP_CURSOR_SHAPE_DEVICE_V1_SHAPE_E_RESIZE;
        case GUIYOM_CSD_PART_RESIZE_TOP_LEFT:
            return WP_CURSOR_SHAPE_DEVICE_V1_SHAPE_NW_RESIZE;
        case GUIYOM_CSD_PART_RESIZE_TOP_RIGHT:
            return WP_CURSOR_SHAPE_DEVICE_V1_SHAPE_NE_RESIZE;
        case GUIYOM_CSD_PART_RESIZE_BOTTOM_LEFT:
            return WP_CURSOR_SHAPE_DEVICE_V1_SHAPE_SW_RESIZE;
        case GUIYOM_CSD_PART_RESIZE_BOTTOM_RIGHT:
            return WP_CURSOR_SHAPE_DEVICE_V1_SHAPE_SE_RESIZE;
        default:
            return WP_CURSOR_SHAPE_DEVICE_V1_SHAPE_DEFAULT;
    }
}

uint32_t guiyom_wayland_csd_cursor_shape_for_test(
    int32_t client_width, int32_t client_height, int32_t x, int32_t y) {
    return cursor_shape_for_csd_part(
        guiyom_wayland_csd_hit_test_impl(
            client_width, client_height, 1, x, y));
}

static void destroy_cursor_shape_device(guiyom_wayland_input_t* input) {
    if (!input || !input->cursor_shape_device) return;
    wp_cursor_shape_device_v1_destroy(input->cursor_shape_device);
    input->cursor_shape_device = NULL;
    input->applied_cursor_shape = 0;
}

static void ensure_cursor_shape_device(guiyom_wayland_input_t* input) {
    if (!input || input->cursor_shape_device || !input->cursor_shape_manager ||
        !input->pointer) {
        return;
    }
    input->cursor_shape_device = wp_cursor_shape_manager_v1_get_pointer(
        input->cursor_shape_manager, input->pointer);
    input->applied_cursor_shape = 0;
}

static void apply_cursor_shape(
    guiyom_wayland_input_t* input, uint32_t shape) {
    if (!input || !input->pointer || !input->pointer_enter_valid) return;
    ensure_cursor_shape_device(input);
    if (!input->cursor_shape_device || input->applied_cursor_shape == shape) {
        return;
    }
    wp_cursor_shape_device_v1_set_shape(
        input->cursor_shape_device, input->pointer_enter_serial, shape);
    input->applied_cursor_shape = shape;
}

static void update_pointer_cursor(
    guiyom_wayland_input_t* input, guiyom_wayland_window_t* win) {
    guiyom_wayland_csd_part_t part = GUIYOM_CSD_PART_CLIENT;

    if (!input || !win || !input->pointer || !input->pointer_enter_valid) {
        return;
    }

    if (window_csd_visible(win)) {
        if (input->csd_pressed_part != GUIYOM_CSD_PART_NONE) {
            part = input->csd_pressed_part;
        } else {
            part = guiyom_wayland_csd_hit_test_impl(
                win->client_width,
                win->client_height,
                !win->maximized,
                input->pointer_x,
                input->pointer_y);
        }
        if (!win->resizable && csd_part_is_resize(part))
            part = GUIYOM_CSD_PART_TITLEBAR;
        if (!win->resizable && part == GUIYOM_CSD_PART_MAXIMIZE)
            part = GUIYOM_CSD_PART_TITLEBAR;
    }
    apply_cursor_shape(
        input,
        win->maximized && csd_part_is_resize(part)
            ? WP_CURSOR_SHAPE_DEVICE_V1_SHAPE_DEFAULT
            : cursor_shape_for_csd_part(part));
}

void guiyom_wayland_input_set_cursor_shape_manager(
    void* input_ptr, void* manager_ptr) {
    guiyom_wayland_input_t* input = (guiyom_wayland_input_t*)input_ptr;
    struct wp_cursor_shape_manager_v1* manager =
        (struct wp_cursor_shape_manager_v1*)manager_ptr;
    guiyom_wayland_window_t* win;

    if (!input) return;
    if (input->cursor_shape_manager != manager) {
        destroy_cursor_shape_device(input);
        input->cursor_shape_manager = manager;
    }
    ensure_cursor_shape_device(input);

    win = surface_window(input->pointer_focus_surface);
    if (win) update_pointer_cursor(input, win);
}

static uint64_t surface_handle(struct wl_surface* surface) {
    guiyom_wayland_window_t* win = surface_window(surface);
    return win ? win->handle : 0;
}

static uint32_t repeat_period_ms(int32_t rate) {
    uint64_t positive_rate;

    if (rate <= 0) return 0;
    positive_rate = (uint32_t)rate;
    return (uint32_t)((1000ULL + positive_rate - 1ULL) / positive_rate);
}

static void cancel_repeat(guiyom_wayland_input_t* input) {
    if (!input || !input->repeat_active) return;
    input->repeat_active = 0;
    input->repeat_started = 0;
    input->repeat_generation++;
}

static void start_repeat(guiyom_wayland_input_t* input, uint32_t key) {
    if (!input || input->repeat_rate <= 0) return;
    input->repeat_key = key;
    input->repeat_active = 1;
    input->repeat_started = 0;
    input->repeat_generation++;
}

static void clear_xkb_state(guiyom_wayland_input_t* input) {
    if (!input) return;
    input->xkb_modifiers_valid = 0;
    if (input->xkb_state) {
        xkb_state_unref(input->xkb_state);
        input->xkb_state = NULL;
    }
    if (input->xkb_keymap) {
        xkb_keymap_unref(input->xkb_keymap);
        input->xkb_keymap = NULL;
    }
}

static void xkb_modifier_state(
    const guiyom_wayland_input_t* input,
    uint32_t* standard_known,
    uint32_t* standard_active,
    uint64_t* model_known,
    uint64_t* model_active) {
    static const struct {
        const char* name;
        uint64_t bit;
    } real_modifiers[] = {
        { XKB_MOD_NAME_SHIFT, 1ULL << 0 },
        { XKB_MOD_NAME_CAPS,  1ULL << 1 },
        { XKB_MOD_NAME_CTRL,  1ULL << 2 },
        { "Mod1",             1ULL << 3 },
        { "Mod2",             1ULL << 4 },
        { "Mod3",             1ULL << 5 },
        { "Mod4",             1ULL << 6 },
        { "Mod5",             1ULL << 7 }
    };

    *standard_known = 0;
    *standard_active = 0;
    *model_known = 0;
    *model_active = 0;
    if (!input || !input->xkb_keymap || !input->xkb_state ||
        !input->xkb_modifiers_valid) return;

    *standard_known = 0x03U;
    *model_known = 0x00ffULL;

    for (size_t index = 0;
         index < sizeof(real_modifiers) / sizeof(real_modifiers[0]);
         index++) {
        xkb_mod_index_t mod_index = xkb_keymap_mod_get_index(
            input->xkb_keymap, real_modifiers[index].name);

        if (mod_index != XKB_MOD_INVALID &&
            xkb_state_mod_index_is_active(
                input->xkb_state,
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

static void keyboard_keymap(
    void* data,
    struct wl_keyboard* keyboard,
    uint32_t format,
    int32_t fd,
    uint32_t size) {
    guiyom_wayland_input_t* input = (guiyom_wayland_input_t*)data;
    void* mapping = MAP_FAILED;
    struct xkb_keymap* keymap = NULL;
    struct xkb_state* state = NULL;

    (void)keyboard;
    if (!input) {
        if (fd >= 0) close(fd);
        return;
    }

    if (format == WL_KEYBOARD_KEYMAP_FORMAT_XKB_V1 &&
        size > 0 && size <= GUIYOM_WAYLAND_MAX_KEYMAP_BYTES) {
        mapping = mmap(NULL, size, PROT_READ, MAP_PRIVATE, fd, 0);
        if (mapping != MAP_FAILED && ((const char*)mapping)[size - 1] == '\0') {
            if (!input->xkb_context) {
                input->xkb_context = xkb_context_new(XKB_CONTEXT_NO_FLAGS);
            }
            if (input->xkb_context) {
                keymap = xkb_keymap_new_from_string(
                    input->xkb_context,
                    (const char*)mapping,
                    XKB_KEYMAP_FORMAT_TEXT_V1,
                    XKB_KEYMAP_COMPILE_NO_FLAGS);
                if (keymap) state = xkb_state_new(keymap);
            }
        }
    }

    if (mapping != MAP_FAILED) munmap(mapping, size);
    if (fd >= 0) close(fd);

    if (!keymap || !state) {
        if (state) xkb_state_unref(state);
        if (keymap) xkb_keymap_unref(keymap);
        cancel_repeat(input);
        clear_xkb_state(input);
        return;
    }

    cancel_repeat(input);
    clear_xkb_state(input);
    input->xkb_keymap = keymap;
    input->xkb_state = state;
}

static void keyboard_enter(
    void* data,
    struct wl_keyboard* keyboard,
    uint32_t serial,
    struct wl_surface* surface,
    struct wl_array* keys) {
    guiyom_wayland_input_t* input = (guiyom_wayland_input_t*)data;
    uint64_t handle;

    (void)keyboard;
    (void)serial;
    (void)keys;
    if (!input) return;
    input->xkb_modifiers_valid = 0;
    if (input->focus_surface != surface) cancel_repeat(input);
    input->focus_surface = surface;
    handle = surface_handle(surface);
    if (handle != 0) {
        guiyom_wayland_on_keyboard_focus(input->ctx_ptr, handle, 1);
    }
}

static void keyboard_leave(
    void* data,
    struct wl_keyboard* keyboard,
    uint32_t serial,
    struct wl_surface* surface) {
    guiyom_wayland_input_t* input = (guiyom_wayland_input_t*)data;
    uint64_t handle;

    (void)keyboard;
    (void)serial;
    if (!input) return;
    input->xkb_modifiers_valid = 0;
    handle = surface_handle(surface);
    if (handle != 0) {
        guiyom_wayland_on_keyboard_focus(input->ctx_ptr, handle, 0);
    }
    if (input->focus_surface == surface) {
        cancel_repeat(input);
        input->focus_surface = NULL;
    }
}

static int emit_keyboard_key(
    guiyom_wayland_input_t* input,
    int pressed,
    uint32_t key,
    uint32_t timestamp) {
    uint32_t keyval = 0;
    uint32_t standard_known;
    uint32_t standard_active;
    uint64_t model_known;
    uint64_t model_active;
    uint64_t handle;

    if (!input || !input->focus_surface) return 0;
    if (input->xkb_state && input->xkb_modifiers_valid &&
        key <= UINT32_MAX - 8U) {
        keyval = xkb_state_key_get_one_sym(input->xkb_state, key + 8U);
    }
    xkb_modifier_state(
        input,
        &standard_known,
        &standard_active,
        &model_known,
        &model_active);

    handle = surface_handle(input->focus_surface);
    if (handle == 0) return 0;
    guiyom_wayland_on_keyboard_key(
        input->ctx_ptr,
        handle,
        pressed,
        key,
        keyval,
        standard_known,
        standard_active,
        model_known,
        model_active,
        timestamp);
    return 1;
}

/* Clipboard mutation is applied after the current Wayland dispatch batch.
 * Keep the press trigger serial so a same-batch release cannot supersede it. */
static int clipboard_input_press_supplies_serial(int pressed) {
    return pressed != 0;
}

/* Backend-owned CSD interactions are window-management input, not application
 * clipboard intent.  Only pointer presses routed through client content may
 * supply the deferred Clipboard mutation serial. */
static int clipboard_pointer_press_supplies_serial(
    int pressed, int client_content) {
    return clipboard_input_press_supplies_serial(pressed) && client_content != 0;
}

static void keyboard_key(
    void* data,
    struct wl_keyboard* keyboard,
    uint32_t serial,
    uint32_t time,
    uint32_t key,
    uint32_t key_state) {
    guiyom_wayland_input_t* input = (guiyom_wayland_input_t*)data;
    int pressed;
    int repeatable = 0;

    (void)keyboard;
    if (!input || !input->focus_surface) return;
    if (key_state != WL_KEYBOARD_KEY_STATE_PRESSED &&
        key_state != WL_KEYBOARD_KEY_STATE_RELEASED) return;

    pressed = key_state == WL_KEYBOARD_KEY_STATE_PRESSED;
    if (clipboard_input_press_supplies_serial(pressed)) {
        guiyom_wayland_on_input_serial(input->ctx_ptr, serial);
    }
    if (!emit_keyboard_key(input, pressed, key, time)) return;

    if (input->xkb_keymap && key <= UINT32_MAX - 8U) {
        repeatable = xkb_keymap_key_repeats(input->xkb_keymap, key + 8U);
    }
    if (pressed && repeatable > 0) {
        start_repeat(input, key);
    } else if (!pressed && input->repeat_active &&
               input->repeat_key == key) {
        cancel_repeat(input);
    }
}

static void keyboard_modifiers(
    void* data,
    struct wl_keyboard* keyboard,
    uint32_t serial,
    uint32_t depressed,
    uint32_t latched,
    uint32_t locked,
    uint32_t group) {
    guiyom_wayland_input_t* input = (guiyom_wayland_input_t*)data;

    (void)keyboard;
    (void)serial;
    if (input && input->xkb_state) {
        (void)xkb_state_update_mask(
            input->xkb_state, depressed, latched, locked, 0, 0, group);
        input->xkb_modifiers_valid = 1;
    }
}

static void keyboard_repeat_info(
    void* data,
    struct wl_keyboard* keyboard,
    int32_t rate,
    int32_t delay) {
    guiyom_wayland_input_t* input = (guiyom_wayland_input_t*)data;
    int32_t new_rate;
    int32_t new_delay;

    (void)keyboard;
    if (!input) return;
    new_rate = rate >= 0 ? rate : 0;
    new_delay = delay >= 0 ? delay : 0;
    if (new_rate == input->repeat_rate &&
        new_delay == input->repeat_delay) return;

    input->repeat_rate = new_rate;
    input->repeat_delay = new_delay;
    if (input->repeat_active) {
        if (new_rate == 0) {
            cancel_repeat(input);
        } else {
            input->repeat_generation++;
        }
    }
}

static const struct wl_keyboard_listener keyboard_listener = {
    .keymap = keyboard_keymap,
    .enter = keyboard_enter,
    .leave = keyboard_leave,
    .key = keyboard_key,
    .modifiers = keyboard_modifiers,
    .repeat_info = keyboard_repeat_info,
};

static int keyboard_focus_end_required(
    guiyom_wayland_input_t* input, int notify_focus) {
    return input && notify_focus && input->focus_surface != NULL;
}

static void destroy_keyboard(
    guiyom_wayland_input_t* input, int notify_focus) {
    if (!input) return;
    cancel_repeat(input);
    if (keyboard_focus_end_required(input, notify_focus)) {
        uint64_t handle = surface_handle(input->focus_surface);
        if (handle != 0) {
            guiyom_wayland_on_keyboard_focus(input->ctx_ptr, handle, 0);
        }
    }
    input->focus_surface = NULL;
    if (input->keyboard) {
        if (wl_keyboard_get_version(input->keyboard) >=
            WL_KEYBOARD_RELEASE_SINCE_VERSION) {
            wl_keyboard_release(input->keyboard);
        } else {
            wl_keyboard_destroy(input->keyboard);
        }
        input->keyboard = NULL;
    }
    clear_xkb_state(input);
}

static int32_t pointer_axis_sign(wl_fixed_t value) {
    return value < 0 ? -1 : (value > 0 ? 1 : 0);
}

static uint32_t client_button_bit(uint32_t button) {
    if (button >= 0x110 && button < 0x130) {
        return 1U << (button - 0x110);
    }
    return 0;
}

static int csd_resize_edge(guiyom_wayland_csd_part_t part, uint32_t* edge) {
    if (!edge) return 0;
    switch (part) {
        case GUIYOM_CSD_PART_RESIZE_TOP:
            *edge = XDG_TOPLEVEL_RESIZE_EDGE_TOP;
            return 1;
        case GUIYOM_CSD_PART_RESIZE_BOTTOM:
            *edge = XDG_TOPLEVEL_RESIZE_EDGE_BOTTOM;
            return 1;
        case GUIYOM_CSD_PART_RESIZE_LEFT:
            *edge = XDG_TOPLEVEL_RESIZE_EDGE_LEFT;
            return 1;
        case GUIYOM_CSD_PART_RESIZE_RIGHT:
            *edge = XDG_TOPLEVEL_RESIZE_EDGE_RIGHT;
            return 1;
        case GUIYOM_CSD_PART_RESIZE_TOP_LEFT:
            *edge = XDG_TOPLEVEL_RESIZE_EDGE_TOP_LEFT;
            return 1;
        case GUIYOM_CSD_PART_RESIZE_TOP_RIGHT:
            *edge = XDG_TOPLEVEL_RESIZE_EDGE_TOP_RIGHT;
            return 1;
        case GUIYOM_CSD_PART_RESIZE_BOTTOM_LEFT:
            *edge = XDG_TOPLEVEL_RESIZE_EDGE_BOTTOM_LEFT;
            return 1;
        case GUIYOM_CSD_PART_RESIZE_BOTTOM_RIGHT:
            *edge = XDG_TOPLEVEL_RESIZE_EDGE_BOTTOM_RIGHT;
            return 1;
        default:
            return 0;
    }
}

static void reset_pointer_axis(guiyom_wayland_input_t* input) {
    if (!input) return;
    input->axis_x = 0;
    input->axis_y = 0;
    input->axis_fallback_x = 0;
    input->axis_fallback_y = 0;
    input->axis_time = 0;
}

/* Private borrowed ingress: Ada validates current existing Resource membership
 * before C may inspect its record. The returned record is borrowed only through
 * this serialized callback. Scalar focus provenance never owns native storage. */
extern int guiyom_wayland_host_resolve_pointer(
    void* ctx, void* surface, uint64_t expected_handle,
    uint64_t expected_attempt, uint64_t* handle_out,
    uint64_t* attempt_out, void** record_out);

static void clear_borrowed_pointer(guiyom_wayland_input_t* input) {
    input->pointer_focus_surface = NULL;
    input->borrowed_focus_handle = 0;
    input->borrowed_focus_attempt = 0;
    input->pointer_x = 0;
    input->pointer_y = 0;
    input->client_pointer_inside = 0;
    input->client_button_mask = 0;
    input->pointer_enter_serial = 0;
    input->pointer_enter_valid = 0;
    input->applied_cursor_shape = 0;
    input->csd_pressed_part = GUIYOM_CSD_PART_NONE;
    reset_pointer_axis(input);
}

/* Native Hide/revocation discards captured transport state, independently of
 * the Ada-owned logical cancellation and queued-event revision filter. */
void guiyom_wayland_borrowed_pointer_forget_surface(
    void* input_ptr, void* surface_ptr) {
    guiyom_wayland_input_t* input = input_ptr;
    if (input && input->borrowed_pointer_only && surface_ptr &&
        input->pointer_focus_surface == (struct wl_surface*)surface_ptr)
        clear_borrowed_pointer(input);
}

static guiyom_wayland_window_t* resolve_borrowed_pointer(
    guiyom_wayland_input_t* input, struct wl_surface* surface, int fresh) {
    uint64_t handle = 0;
    uint64_t attempt = 0;
    void* record = NULL;
    if (!input || !input->borrowed_pointer_only) return NULL;
    if (!surface || (!fresh &&
            (surface != input->pointer_focus_surface ||
             !input->borrowed_focus_handle || !input->borrowed_focus_attempt)) ||
        guiyom_wayland_host_resolve_pointer(
            input->ctx_ptr, surface,
            fresh ? 0 : input->borrowed_focus_handle,
            fresh ? 0 : input->borrowed_focus_attempt,
            &handle, &attempt, &record) != 0 ||
        !handle || !attempt || !record ||
        (!fresh && (handle != input->borrowed_focus_handle ||
                    attempt != input->borrowed_focus_attempt))) {
        clear_borrowed_pointer(input);
        return NULL;
    }
    if (fresh) {
        input->pointer_focus_surface = surface;
        input->borrowed_focus_handle = handle;
        input->borrowed_focus_attempt = attempt;
    }
    return (guiyom_wayland_window_t*)record;
}

static int borrowed_pointer_inside(
    const guiyom_wayland_input_t* input,
    const guiyom_wayland_window_t* win) {
    return win && input->pointer_x >= 0 && input->pointer_y >= 0 &&
        input->pointer_x < win->client_width &&
        input->pointer_y < win->client_height;
}

static void emit_client_focus(
    guiyom_wayland_input_t* input,
    guiyom_wayland_window_t* win,
    int focused) {
    if (!input || !win || win->handle == 0) return;
    guiyom_wayland_on_pointer_focus(
        input->ctx_ptr, win->handle, focused, 0, 0);
}

static int point_in_client(
    guiyom_wayland_window_t* win,
    int32_t surface_x,
    int32_t surface_y,
    int32_t* client_x,
    int32_t* client_y) {
    return window_point_to_client(
        win, surface_x, surface_y, client_x, client_y);
}

static void update_csd_hover(
    guiyom_wayland_input_t* input, guiyom_wayland_window_t* win) {
    guiyom_wayland_csd_part_t part = GUIYOM_CSD_PART_NONE;

    if (input && win && window_csd_visible(win)) {
        part = guiyom_wayland_csd_hit_test_impl(
            win->client_width,
            win->client_height,
            !win->maximized,
            input->pointer_x,
            input->pointer_y);
        if (!win->resizable && part == GUIYOM_CSD_PART_MAXIMIZE)
            part = GUIYOM_CSD_PART_NONE;
        if (!is_csd_control_button(part)) {
            part = GUIYOM_CSD_PART_NONE;
        }
    }
    set_csd_hover_part(win, part);
}

static void emit_pointer_axis(guiyom_wayland_input_t* input) {
    guiyom_wayland_window_t* win;
    int32_t delta_x;
    int32_t delta_y;
    int32_t client_x;
    int32_t client_y;

    if (!input || !input->pointer_focus_surface) {
        reset_pointer_axis(input);
        return;
    }
    if (input->borrowed_pointer_only) {
        win = resolve_borrowed_pointer(input, input->pointer_focus_surface, 0);
        if (win && borrowed_pointer_inside(input, win)) {
            delta_x = input->axis_x != 0 ? input->axis_x : input->axis_fallback_x;
            delta_y = input->axis_y != 0 ? input->axis_y : input->axis_fallback_y;
            if (delta_x || delta_y)
                guiyom_wayland_on_pointer_axis(input->ctx_ptr,
                    input->borrowed_focus_handle, delta_x, delta_y,
                    input->pointer_x, input->pointer_y, input->axis_time);
        }
        reset_pointer_axis(input);
        return;
    }
    win = surface_window(input->pointer_focus_surface);
    if (!win || win->handle == 0 ||
        !point_in_client(
            win, input->pointer_x, input->pointer_y, &client_x, &client_y)) {
        reset_pointer_axis(input);
        return;
    }

    delta_x = input->axis_x != 0 ? input->axis_x : input->axis_fallback_x;
    delta_y = input->axis_y != 0 ? input->axis_y : input->axis_fallback_y;
    if (delta_x != 0 || delta_y != 0) {
        guiyom_wayland_on_pointer_axis(
            input->ctx_ptr,
            win->handle,
            delta_x,
            delta_y,
            client_x,
            client_y,
            input->axis_time);
    }
    reset_pointer_axis(input);
}

static void pointer_enter(
    void* data,
    struct wl_pointer* pointer,
    uint32_t serial,
    struct wl_surface* surface,
    wl_fixed_t surface_x,
    wl_fixed_t surface_y) {
    guiyom_wayland_input_t* input = (guiyom_wayland_input_t*)data;
    if (input && input->borrowed_pointer_only) {
        guiyom_wayland_window_t* target;
        /* A foreign enter cannot leave an earlier accepted capture behind.
         * Resolve the old exact target, never the incoming foreign userdata. */
        target = resolve_borrowed_pointer(input, input->pointer_focus_surface, 0);
        if (target && input->client_pointer_inside)
            emit_client_focus(input, target,
                input->client_button_mask ? -1 : 0);
        clear_borrowed_pointer(input);
        target = resolve_borrowed_pointer(input, surface, 1);
        if (!target) return;
        input->pointer_x = wl_fixed_to_int(surface_x);
        input->pointer_y = wl_fixed_to_int(surface_y);
        input->client_pointer_inside = borrowed_pointer_inside(input, target);
        if (input->client_pointer_inside) emit_client_focus(input, target, 1);
        return;
    }
    guiyom_wayland_window_t* win;
    int32_t client_x;
    int32_t client_y;
    (void)pointer;

    if (!input) return;
    input->pointer_enter_serial = serial;
    input->pointer_enter_valid = 1;
    input->applied_cursor_shape = 0;
    input->pointer_focus_surface = surface;
    input->pointer_x = wl_fixed_to_int(surface_x);
    input->pointer_y = wl_fixed_to_int(surface_y);
    input->client_button_mask = 0;
    input->csd_pressed_part = GUIYOM_CSD_PART_NONE;
    input->client_pointer_inside = 0;

    win = surface_window(surface);
    if (win) {
        update_csd_hover(input, win);
        update_pointer_cursor(input, win);
    }
    if (win && win->handle != 0 &&
        point_in_client(
            win, input->pointer_x, input->pointer_y, &client_x, &client_y)) {
        input->client_pointer_inside = 1;
        emit_client_focus(input, win, 1);
    }
}

static void pointer_leave(
    void* data,
    struct wl_pointer* pointer,
    uint32_t serial,
    struct wl_surface* surface) {
    guiyom_wayland_input_t* input = (guiyom_wayland_input_t*)data;
    if (input && input->borrowed_pointer_only) {
        guiyom_wayland_window_t* target =
            resolve_borrowed_pointer(input, surface, 0);
        if (target && input->client_pointer_inside)
            emit_client_focus(input, target,
                input->client_button_mask ? -1 : 0);
        clear_borrowed_pointer(input);
        return;
    }
    guiyom_wayland_window_t* win;
    (void)pointer;
    (void)serial;

    if (!input) return;
    win = surface_window(surface ? surface : input->pointer_focus_surface);
    if (win && win->handle != 0 && input->client_pointer_inside) {
        emit_client_focus(
            input, win, input->client_button_mask != 0 ? -1 : 0);
    }
    if (win) {
        set_csd_hover_part(win, GUIYOM_CSD_PART_NONE);
        set_csd_pressed_part(win, GUIYOM_CSD_PART_NONE);
    }
    input->pointer_focus_surface = NULL;
    input->pointer_enter_serial = 0;
    input->pointer_enter_valid = 0;
    input->applied_cursor_shape = 0;
    input->client_pointer_inside = 0;
    input->client_button_mask = 0;
    input->csd_pressed_part = GUIYOM_CSD_PART_NONE;
    reset_pointer_axis(input);
}

static void pointer_motion(
    void* data,
    struct wl_pointer* pointer,
    uint32_t time,
    wl_fixed_t surface_x,
    wl_fixed_t surface_y) {
    guiyom_wayland_input_t* input = (guiyom_wayland_input_t*)data;
    if (input && input->borrowed_pointer_only) {
        guiyom_wayland_window_t* target = resolve_borrowed_pointer(
            input, input->pointer_focus_surface, 0);
        int inside_target;
        if (!target) return;
        input->pointer_x = wl_fixed_to_int(surface_x);
        input->pointer_y = wl_fixed_to_int(surface_y);
        inside_target = borrowed_pointer_inside(input, target);
        if (!input->client_button_mask &&
            inside_target != input->client_pointer_inside) {
            input->client_pointer_inside = inside_target;
            emit_client_focus(input, target, inside_target);
        }
        if (inside_target || input->client_button_mask)
            guiyom_wayland_on_pointer_motion(input->ctx_ptr,
                input->borrowed_focus_handle,
                input->pointer_x, input->pointer_y, time);
        return;
    }
    guiyom_wayland_window_t* win;
    int32_t client_x;
    int32_t client_y;
    int inside;
    (void)pointer;

    if (!input || !input->pointer_focus_surface) return;
    input->pointer_x = wl_fixed_to_int(surface_x);
    input->pointer_y = wl_fixed_to_int(surface_y);
    win = surface_window(input->pointer_focus_surface);
    if (!win || win->handle == 0) return;
    update_csd_hover(input, win);
    update_pointer_cursor(input, win);
    if (input->csd_pressed_part != GUIYOM_CSD_PART_NONE) return;

    inside = point_in_client(
        win, input->pointer_x, input->pointer_y, &client_x, &client_y);

    if (input->client_button_mask != 0) {
        if (window_csd_visible(win)) {
            if (csd_surface_to_client_coordinates(
                    input->pointer_x, input->pointer_y,
                    &client_x, &client_y) != 0) {
                return;
            }
        } else {
            client_x = input->pointer_x;
            client_y = input->pointer_y;
        }
        guiyom_wayland_on_pointer_motion(
            input->ctx_ptr, win->handle, client_x, client_y, time);
        return;
    }

    if (inside && !input->client_pointer_inside) {
        input->client_pointer_inside = 1;
        emit_client_focus(input, win, 1);
    } else if (!inside && input->client_pointer_inside) {
        input->client_pointer_inside = 0;
        emit_client_focus(input, win, 0);
    }

    if (inside) {
        guiyom_wayland_on_pointer_motion(
            input->ctx_ptr, win->handle, client_x, client_y, time);
    }
}

static void perform_csd_button_action(
    guiyom_wayland_input_t* input,
    guiyom_wayland_window_t* win,
    guiyom_wayland_csd_part_t part) {
    if (!input || !win || !win->xdg_toplevel) return;
    switch (part) {
        case GUIYOM_CSD_PART_CLOSE:
            if (win->ctx_ptr && win->handle != 0) {
                guiyom_wayland_on_toplevel_close(win->ctx_ptr, win->handle);
            }
            break;
        case GUIYOM_CSD_PART_MAXIMIZE:
            if (win->resizable && !win->fullscreen) {
                if (win->maximized) {
                    xdg_toplevel_unset_maximized(win->xdg_toplevel);
                } else {
                    xdg_toplevel_set_maximized(win->xdg_toplevel);
                }
            }
            break;
        case GUIYOM_CSD_PART_MINIMIZE:
            xdg_toplevel_set_minimized(win->xdg_toplevel);
            break;
        default:
            break;
    }
}

/* Copy the latest received XKB observation at button ingress. It is not a
 * reconstruction at the pointer event's historical compositor timestamp. */
static void emit_pointer_button(
    guiyom_wayland_input_t* input, uint64_t handle, int pressed,
    uint32_t button, int32_t x, int32_t y, uint32_t time) {
    uint32_t standard_known;
    uint32_t standard_active;
    uint64_t model_known;
    uint64_t model_active;

    xkb_modifier_state(
        input, &standard_known, &standard_active, &model_known, &model_active);
    guiyom_wayland_on_pointer_button(
        input->ctx_ptr, handle, pressed, button, x, y,
        standard_known, standard_active, model_known, model_active, time);
}

static void pointer_button(
    void* data,
    struct wl_pointer* pointer,
    uint32_t serial,
    uint32_t time,
    uint32_t button,
    uint32_t state) {
    guiyom_wayland_input_t* input = (guiyom_wayland_input_t*)data;
    if (input && input->borrowed_pointer_only) {
        guiyom_wayland_window_t* target = resolve_borrowed_pointer(
            input, input->pointer_focus_surface, 0);
        uint32_t held_bit;
        int is_pressed;
        int inside_target;
        if (!target || (state != WL_POINTER_BUTTON_STATE_PRESSED &&
                        state != WL_POINTER_BUTTON_STATE_RELEASED)) return;
        held_bit = client_button_bit(button);
        is_pressed = state == WL_POINTER_BUTTON_STATE_PRESSED;
        inside_target = borrowed_pointer_inside(input, target);
        if (is_pressed ? inside_target :
            ((held_bit && (input->client_button_mask & held_bit)) ||
             (!held_bit && inside_target))) {
            guiyom_wayland_on_pointer_button(input->ctx_ptr,
                input->borrowed_focus_handle, is_pressed, button,
                input->pointer_x, input->pointer_y, 0, 0, 0, 0, time);
            if (is_pressed) input->client_button_mask |= held_bit;
            else input->client_button_mask &= ~held_bit;
        }
        if (!is_pressed && !input->client_button_mask &&
            !inside_target && input->client_pointer_inside) {
            input->client_pointer_inside = 0;
            emit_client_focus(input, target, 0);
        }
        return;
    }
    guiyom_wayland_window_t* win;
    uint32_t bit;
    int pressed;
    int32_t client_x;
    int32_t client_y;
    int inside;
    (void)pointer;

    if (!input || !input->pointer_focus_surface) return;
    win = surface_window(input->pointer_focus_surface);
    if (!win || win->handle == 0) return;
    if (state != WL_POINTER_BUTTON_STATE_PRESSED &&
        state != WL_POINTER_BUTTON_STATE_RELEASED) return;

    bit = client_button_bit(button);
    pressed = state == WL_POINTER_BUTTON_STATE_PRESSED;
    inside = point_in_client(
        win, input->pointer_x, input->pointer_y, &client_x, &client_y);
    if (clipboard_pointer_press_supplies_serial(pressed, inside)) {
        guiyom_wayland_on_input_serial(input->ctx_ptr, serial);
    }

    if (!pressed && bit != 0 && (input->client_button_mask & bit) != 0) {
        if (window_csd_visible(win) &&
            csd_surface_to_client_coordinates(
                input->pointer_x, input->pointer_y,
                &client_x, &client_y) != 0) {
            return;
        }
        emit_pointer_button(
            input,
            win->handle,
            0,
            button,
            client_x,
            client_y,
            time);
        input->client_button_mask &= ~bit;
        if (input->client_button_mask == 0 && !inside &&
            input->client_pointer_inside) {
            input->client_pointer_inside = 0;
            emit_client_focus(input, win, 0);
        }
        return;
    }

    if (window_csd_visible(win) && button == 0x110) {
        guiyom_wayland_csd_part_t part = guiyom_wayland_csd_hit_test_impl(
            win->client_width,
            win->client_height,
            !win->maximized,
            input->pointer_x,
            input->pointer_y);
        if (!win->resizable && part == GUIYOM_CSD_PART_MAXIMIZE)
            part = GUIYOM_CSD_PART_TITLEBAR;
        if (pressed && part != GUIYOM_CSD_PART_CLIENT) {
            uint32_t edge;
            input->csd_pressed_part = part;
            set_csd_pressed_part(
                win,
                is_csd_control_button(part) ?
                    part : GUIYOM_CSD_PART_NONE);
            update_pointer_cursor(input, win);
            if (part == GUIYOM_CSD_PART_TITLEBAR) {
                if (!win->fullscreen && input->seat) {
                    xdg_toplevel_move(win->xdg_toplevel, input->seat, serial);
                }
            } else if (csd_resize_edge(part, &edge)) {
                if (win->resizable && !win->maximized &&
                    !win->fullscreen && input->seat) {
                    xdg_toplevel_resize(
                        win->xdg_toplevel, input->seat, serial, edge);
                }
            } else if (part == GUIYOM_CSD_PART_CLOSE ||
                       part == GUIYOM_CSD_PART_MAXIMIZE ||
                       part == GUIYOM_CSD_PART_MINIMIZE) {
                input->csd_pressed_part = part;
            }
            return;
        }

        if (!pressed && input->csd_pressed_part != GUIYOM_CSD_PART_NONE) {
            guiyom_wayland_csd_part_t pressed_part = input->csd_pressed_part;
            input->csd_pressed_part = GUIYOM_CSD_PART_NONE;
            set_csd_pressed_part(win, GUIYOM_CSD_PART_NONE);
            update_csd_hover(input, win);
            update_pointer_cursor(input, win);
            if (part == pressed_part) {
                perform_csd_button_action(input, win, part);
            }
            return;
        }

        if (!inside) return;
    }

    if (!inside && window_csd_visible(win)) return;

    if (pressed && bit != 0) input->client_button_mask |= bit;
    if (!input->client_pointer_inside) {
        input->client_pointer_inside = 1;
        emit_client_focus(input, win, 1);
    }
    emit_pointer_button(
        input,
        win->handle,
        pressed,
        button,
        client_x,
        client_y,
        time);
}

static int32_t saturating_axis_add(int32_t current, int32_t delta) {
    if (delta > 0 && current > INT32_MAX - delta) return INT32_MAX;
    if (delta < 0 && current < INT32_MIN - delta) return INT32_MIN;
    return current + delta;
}

int32_t guiyom_wayland_axis_add_for_test(int32_t current, int32_t delta) {
    return saturating_axis_add(current, delta);
}

static void pointer_axis(
    void* data,
    struct wl_pointer* pointer,
    uint32_t time,
    uint32_t axis,
    wl_fixed_t value) {
    guiyom_wayland_input_t* input = (guiyom_wayland_input_t*)data;
    if (input && input->borrowed_pointer_only &&
        !resolve_borrowed_pointer(input, input->pointer_focus_surface, 0))
        return;
    int32_t fallback;
    (void)pointer;

    if (!input) return;
    fallback = pointer_axis_sign(value);
    input->axis_time = time;
    if (axis == WL_POINTER_AXIS_HORIZONTAL_SCROLL) {
        input->axis_fallback_x = saturating_axis_add(
            input->axis_fallback_x, fallback);
    } else if (axis == WL_POINTER_AXIS_VERTICAL_SCROLL) {
        input->axis_fallback_y = saturating_axis_add(
            input->axis_fallback_y, fallback);
    }

    if (input->pointer &&
        wl_pointer_get_version(input->pointer) <
            WL_POINTER_FRAME_SINCE_VERSION) {
        emit_pointer_axis(input);
    }
}

static void pointer_frame(void* data, struct wl_pointer* pointer) {
    guiyom_wayland_input_t* input = (guiyom_wayland_input_t*)data;
    (void)pointer;
    emit_pointer_axis(input);
}

static void pointer_axis_source(
    void* data, struct wl_pointer* pointer, uint32_t source) {
    (void)data;
    (void)pointer;
    (void)source;
}

static void pointer_axis_stop(
    void* data, struct wl_pointer* pointer, uint32_t time, uint32_t axis) {
    (void)data;
    (void)pointer;
    (void)time;
    (void)axis;
}

static void pointer_axis_discrete(
    void* data,
    struct wl_pointer* pointer,
    uint32_t axis,
    int32_t discrete) {
    guiyom_wayland_input_t* input = (guiyom_wayland_input_t*)data;
    if (input && input->borrowed_pointer_only &&
        !resolve_borrowed_pointer(input, input->pointer_focus_surface, 0))
        return;
    (void)pointer;

    if (!input) return;
    if (axis == WL_POINTER_AXIS_HORIZONTAL_SCROLL) {
        input->axis_x = saturating_axis_add(input->axis_x, discrete);
    } else if (axis == WL_POINTER_AXIS_VERTICAL_SCROLL) {
        input->axis_y = saturating_axis_add(input->axis_y, discrete);
    }
}

static const struct wl_pointer_listener pointer_listener = {
    .enter = pointer_enter,
    .leave = pointer_leave,
    .motion = pointer_motion,
    .button = pointer_button,
    .axis = pointer_axis,
    .frame = pointer_frame,
    .axis_source = pointer_axis_source,
    .axis_stop = pointer_axis_stop,
    .axis_discrete = pointer_axis_discrete,
};

static int pointer_cancel_required(
    guiyom_wayland_input_t* input, int notify_cancel) {
    return input && notify_cancel && input->pointer_focus_surface &&
        (input->client_pointer_inside || input->client_button_mask != 0);
}

static void destroy_pointer(
    guiyom_wayland_input_t* input, int notify_cancel) {
    uint64_t handle;

    if (!input) return;
    if (pointer_cancel_required(input, notify_cancel)) {
        handle = surface_handle(input->pointer_focus_surface);
        if (handle != 0) {
            guiyom_wayland_on_pointer_focus(
                input->ctx_ptr,
                handle,
                -1,
                input->pointer_x,
                input->pointer_y);
        }
    }
    input->pointer_focus_surface = NULL;
    input->pointer_enter_serial = 0;
    input->pointer_enter_valid = 0;
    input->applied_cursor_shape = 0;
    destroy_cursor_shape_device(input);
    if (input->pointer) {
        if (wl_pointer_get_version(input->pointer) >=
            WL_POINTER_RELEASE_SINCE_VERSION) {
            wl_pointer_release(input->pointer);
        } else {
            wl_pointer_destroy(input->pointer);
        }
        input->pointer = NULL;
    }
    input->axis_x = 0;
    input->axis_y = 0;
    input->axis_fallback_x = 0;
    input->axis_fallback_y = 0;
    input->client_button_mask = 0;
    input->client_pointer_inside = 0;
    input->csd_pressed_part = GUIYOM_CSD_PART_NONE;
}

int guiyom_wayland_input_teardown_notifications_for_test(
    int runtime_detach, int pointer_focused, int pointer_inside,
    uint32_t button_mask, int keyboard_focused,
    int* pointer_cancel, int* keyboard_focus_out) {
    guiyom_wayland_input_t input;

    if (!pointer_cancel || !keyboard_focus_out) return -1;
    memset(&input, 0, sizeof(input));
    input.pointer_focus_surface = pointer_focused ? (struct wl_surface*)1 : NULL;
    input.client_pointer_inside = pointer_inside != 0;
    input.client_button_mask = button_mask;
    input.focus_surface = keyboard_focused ? (struct wl_surface*)1 : NULL;
    *pointer_cancel = pointer_cancel_required(&input, runtime_detach != 0);
    *keyboard_focus_out = keyboard_focus_end_required(
        &input, runtime_detach != 0);
    return 0;
}

static void seat_capabilities(
    void* data,
    struct wl_seat* seat,
    uint32_t capabilities) {
    guiyom_wayland_input_t* input = (guiyom_wayland_input_t*)data;

    if (!input) return;
    if ((capabilities & WL_SEAT_CAPABILITY_KEYBOARD) != 0) {
        if (!input->keyboard) {
            input->keyboard = wl_seat_get_keyboard(seat);
            if (input->keyboard) {
                wl_keyboard_add_listener(
                    input->keyboard, &keyboard_listener, input);
            }
        }
    } else {
        destroy_keyboard(input, 1);
    }

    if ((capabilities & WL_SEAT_CAPABILITY_POINTER) != 0) {
        if (!input->pointer) {
            input->pointer = wl_seat_get_pointer(seat);
            if (input->pointer &&
                wl_pointer_add_listener(
                    input->pointer, &pointer_listener, input) != 0) {
                destroy_pointer(input, 0);
            } else {
                ensure_cursor_shape_device(input);
            }
        }
    } else {
        destroy_pointer(input, 1);
    }
}

static void seat_name(
    void* data, struct wl_seat* seat, const char* name) {
    (void)data;
    (void)seat;
    (void)name;
}

static const struct wl_seat_listener seat_listener = {
    .capabilities = seat_capabilities,
    .name = seat_name,
};

void* guiyom_wayland_input_create(void* seat_ptr, void* ctx_ptr) {
    guiyom_wayland_input_t* input;

    if (!seat_ptr || !ctx_ptr) return NULL;
    input = calloc(1, sizeof(*input));
    if (!input) return NULL;
    input->ctx_ptr = ctx_ptr;
    input->seat = (struct wl_seat*)seat_ptr;
    if (wl_seat_add_listener(input->seat, &seat_listener, input) != 0) {
        free(input);
        return NULL;
    }
    return input;
}

/* Private no-Window borrowed owner. Arguments must already be live proxies.
 * Older headers do not provide a same-display proof: reject before acquisition.
 * New-header/old-runtime ABI mismatch is not a runtime fallback contract. */
int guiyom_wayland_borrowed_pointer_validate(void* display_ptr, void* seat_ptr) {
#if WAYLAND_VERSION_MAJOR > 1 || \
    (WAYLAND_VERSION_MAJOR == 1 && WAYLAND_VERSION_MINOR >= 23)
    struct wl_proxy* seat = (struct wl_proxy*)seat_ptr;
    uint32_t version;
    if (!display_ptr || !seat ||
        strcmp(wl_proxy_get_class(seat), "wl_seat") != 0 ||
        wl_proxy_get_display(seat) != (struct wl_display*)display_ptr)
        return 1;
    version = wl_proxy_get_version(seat);
    return version >= 3 && version <= 7 ? 0 : 1;
#else
    (void)display_ptr;
    (void)seat_ptr;
    return 1;
#endif
}

int guiyom_wayland_borrowed_pointer_create(
    void* display_ptr, void* seat_ptr, void* queue_ptr,
    void* ctx_ptr, void** result) {
    guiyom_wayland_input_t* input;
    struct wl_seat* wrapper;
    if (!result) return 1;
    *result = NULL;
    if (!ctx_ptr ||
        guiyom_wayland_borrowed_pointer_validate(display_ptr, seat_ptr) != 0)
        return 1;
    input = calloc(1, sizeof(*input));
    if (!input) return 3;
    input->ctx_ptr = ctx_ptr;
    input->seat = (struct wl_seat*)seat_ptr;
    input->borrowed_pointer_only = 1;
    wrapper = wl_proxy_create_wrapper(input->seat);
    if (!wrapper) { free(input); return 3; }
    wl_proxy_set_queue((struct wl_proxy*)wrapper, queue_ptr);
    input->pointer = wl_seat_get_pointer(wrapper);
    wl_proxy_wrapper_destroy(wrapper);
    if (!input->pointer) {
        free(input);
        return 3;
    }
    /* Fresh owned child: no borrowed seat listener, keyboard, XKB or cursor. */
    if (wl_pointer_add_listener(input->pointer, &pointer_listener, input) != 0) {
        wl_pointer_release(input->pointer);
        free(input);
        return 1;
    }
    *result = input;
    return 0;
}

/* Only trusted live proxies reach this private boundary. The host supplies
 * queue membership/lifetime; no proxy layout or post-construction queue change. */
int guiyom_wayland_borrowed_surface_create(
    void* display_ptr, void* compositor_ptr, void* queue_ptr, void** result) {
#if WAYLAND_VERSION_MAJOR > 1 || \
    (WAYLAND_VERSION_MAJOR == 1 && WAYLAND_VERSION_MINOR >= 23)
    struct wl_proxy* factory = compositor_ptr;
    struct wl_compositor* wrapper;
    uint32_t version;
    if (!result) return 1;
    *result = NULL;
    if (!display_ptr || !factory ||
        strcmp(wl_proxy_get_class(factory), "wl_compositor") != 0 ||
        wl_proxy_get_display(factory) != (struct wl_display*)display_ptr)
        return 1;
    version = wl_proxy_get_version(factory);
    if (version < 1 || version > (uint32_t)wl_compositor_interface.version)
        return 1;
    wrapper = wl_proxy_create_wrapper(factory);
    if (!wrapper) return 3;
    wl_proxy_set_queue((struct wl_proxy*)wrapper, queue_ptr);
    *result = wl_compositor_create_surface(wrapper);
    wl_proxy_wrapper_destroy(wrapper);
    return *result ? 0 : 3;
#else
    (void)display_ptr; (void)compositor_ptr; (void)queue_ptr;
    if (result) *result = NULL;
    return 1;
#endif
}

/* Host attests format observation and storage lifetime separately. */
int guiyom_wayland_borrowed_shm_validate(void* display_ptr, void* shm_ptr) {
#if WAYLAND_VERSION_MAJOR > 1 || \
    (WAYLAND_VERSION_MAJOR == 1 && WAYLAND_VERSION_MINOR >= 23)
    struct wl_proxy* shm = shm_ptr;
    uint32_t version;
    if (!display_ptr || !shm || strcmp(wl_proxy_get_class(shm), "wl_shm") != 0 ||
        wl_proxy_get_display(shm) != (struct wl_display*)display_ptr)
        return 1;
    version = wl_proxy_get_version(shm);
    return version >= 1 && version <= (uint32_t)wl_shm_interface.version ? 0 : 1;
#else
    (void)display_ptr;
    (void)shm_ptr;
    return 1;
#endif
}

int guiyom_wayland_borrowed_shm_create_pool(
    void* display_ptr, void* shm_ptr, void* queue_ptr,
    int fd, int32_t size, void** result) {
    struct wl_shm* wrapper;
    if (!result) return 1;
    *result = NULL;
    if (fd < 0 || size <= 0 ||
        guiyom_wayland_borrowed_shm_validate(display_ptr, shm_ptr) != 0)
        return 1;
    wrapper = wl_proxy_create_wrapper((struct wl_shm*)shm_ptr);
    if (!wrapper) return 3;
    wl_proxy_set_queue((struct wl_proxy*)wrapper, queue_ptr);
    *result = wl_shm_create_pool(wrapper, fd, size);
    wl_proxy_wrapper_destroy(wrapper);
    return *result ? 0 : 3;
}

void guiyom_wayland_borrowed_pointer_destroy(void* input_ptr, int terminal) {
    guiyom_wayland_input_t* input = (guiyom_wayland_input_t*)input_ptr;
    if (!input) return;
    /* Sole native executor, after exact host dispatch/return proof for terminal
     * disposal. Unlike input_abandon, this destroys the still-live local proxy. */
    if (terminal)
        wl_proxy_destroy((struct wl_proxy*)input->pointer);
    else
        wl_pointer_release(input->pointer);
    input->pointer = NULL;
    input->pointer_focus_surface = NULL;
    free(input);
}

static void destroy_input(
    guiyom_wayland_input_t* input, int notify_runtime_detach) {
    if (!input) return;
    destroy_pointer(input, notify_runtime_detach);
    destroy_keyboard(input, notify_runtime_detach);
    if (input->xkb_context) xkb_context_unref(input->xkb_context);
    input->xkb_context = NULL;
    free(input);
}

void guiyom_wayland_input_detach(void* input_ptr) {
    destroy_input((guiyom_wayland_input_t*)input_ptr, 1);
}

void guiyom_wayland_input_destroy(void* input_ptr) {
    destroy_input((guiyom_wayland_input_t*)input_ptr, 0);
}

void guiyom_wayland_input_abandon(void* input_ptr) {
    guiyom_wayland_input_t* input = (guiyom_wayland_input_t*)input_ptr;

    if (!input) return;
    cancel_repeat(input);
    input->keyboard = NULL;
    input->pointer = NULL;
    input->focus_surface = NULL;
    input->pointer_focus_surface = NULL;
    clear_xkb_state(input);
    if (input->xkb_context) xkb_context_unref(input->xkb_context);
    input->xkb_context = NULL;
    free(input);
}

/* Owned connection only, after native callbacks and sources have returned.
 * No protocol requests or synthesized focus callbacks at this boundary. */
void guiyom_wayland_input_destroy_local(void* input_ptr) {
    guiyom_wayland_input_t* input = (guiyom_wayland_input_t*)input_ptr;
    if (!input) return;
    if (input->cursor_shape_device)
        wl_proxy_destroy((struct wl_proxy*)input->cursor_shape_device);
    input->cursor_shape_device = NULL;
    if (input->pointer) wl_proxy_destroy((struct wl_proxy*)input->pointer);
    input->pointer = NULL;
    if (input->keyboard) wl_proxy_destroy((struct wl_proxy*)input->keyboard);
    input->keyboard = NULL;
    input->seat = NULL;
    input->cursor_shape_manager = NULL;
    guiyom_wayland_input_abandon(input);
}

int guiyom_wayland_repeat_snapshot(
    void* input_ptr,
    uint64_t* generation,
    int* active,
    int* started,
    uint32_t* delay_ms,
    uint32_t* period_ms) {
    guiyom_wayland_input_t* input = (guiyom_wayland_input_t*)input_ptr;

    if (!generation || !active || !started || !delay_ms || !period_ms) {
        return -1;
    }
    *generation = 0;
    *active = 0;
    *started = 0;
    *delay_ms = 0;
    *period_ms = 0;
    if (!input || !input->repeat_active || input->repeat_rate <= 0) return 0;

    *generation = input->repeat_generation;
    *active = 1;
    *started = input->repeat_started;
    *delay_ms = input->repeat_delay > 0 ?
        (uint32_t)input->repeat_delay : 1U;
    *period_ms = repeat_period_ms(input->repeat_rate);
    return *period_ms > 0 ? 1 : 0;
}

int guiyom_wayland_repeat_fire(void* input_ptr, uint64_t generation) {
    guiyom_wayland_input_t* input = (guiyom_wayland_input_t*)input_ptr;

    if (!input || !input->repeat_active ||
        input->repeat_generation != generation) return 0;
    /* Client-generated repeat has no compositor event timestamp. */
    if (!emit_keyboard_key(input, 1, input->repeat_key, 0)) {
        cancel_repeat(input);
        return 0;
    }
    input->repeat_started = 1;
    return 1;
}

void guiyom_wayland_seat_destroy(void* seat_ptr) {
    struct wl_seat* seat = (struct wl_seat*)seat_ptr;

    if (!seat) return;
    if (wl_seat_get_version(seat) >= WL_SEAT_RELEASE_SINCE_VERSION) {
        wl_seat_release(seat);
    } else {
        wl_seat_destroy(seat);
    }
}

/* Deterministic callback ingress with no compositor/seat connection.
 * Each phase exercises the production validity transitions before publication. */
int guiyom_wayland_probe_pointer_modifiers_for_test(
    void* ctx_ptr, uint64_t handle, int phase, int pressed) {
    guiyom_wayland_input_t input;
    xkb_mod_index_t shift;
    xkb_mod_mask_t mask;

    if (!ctx_ptr || handle == 0 || phase < 0 || phase > 8) return -1;
    memset(&input, 0, sizeof(input));
    input.ctx_ptr = ctx_ptr;
    if (phase != 0) {
        input.xkb_context = xkb_context_new(XKB_CONTEXT_NO_FLAGS);
        if (!input.xkb_context) return -1;
        input.xkb_keymap = xkb_keymap_new_from_names(
            input.xkb_context, NULL, XKB_KEYMAP_COMPILE_NO_FLAGS);
        if (!input.xkb_keymap) goto failed;
        input.xkb_state = xkb_state_new(input.xkb_keymap);
        if (!input.xkb_state) goto failed;
        shift = xkb_keymap_mod_get_index(
            input.xkb_keymap, XKB_MOD_NAME_SHIFT);
        if (shift == XKB_MOD_INVALID || shift >= 32U) goto failed;
        mask = (xkb_mod_mask_t)1U << shift;

        if (phase >= 2) keyboard_modifiers(&input, NULL, 0, mask, 0, 0, 0);
        if (phase == 3) keyboard_modifiers(&input, NULL, 0, 0, 0, 0, 0);
        if (phase == 4 || phase == 8) keyboard_leave(&input, NULL, 0, NULL);
        if (phase == 5) keyboard_enter(&input, NULL, 0, NULL, NULL);
        if (phase == 6) {
            keyboard_keymap(&input, NULL, WL_KEYBOARD_KEYMAP_FORMAT_NO_KEYMAP,
                            -1, 0);
        }
        if (phase == 7) destroy_keyboard(&input, 0);
        if (phase == 8) keyboard_modifiers(&input, NULL, 0, mask, 0, 0, 0);
    }
    emit_pointer_button(&input, handle, pressed, 0x110, 12, 23, 45);
    /* Later state synchronization and teardown cannot alter the copied event. */
    keyboard_modifiers(&input, NULL, 0, 0, 0, 0, 0);
    clear_xkb_state(&input);
    if (input.xkb_context) xkb_context_unref(input.xkb_context);
    return 0;
failed:
    clear_xkb_state(&input);
    xkb_context_unref(input.xkb_context);
    return -1;
}

int guiyom_wayland_probe_key_for_test(
    uint32_t key,
    int shift_active,
    uint32_t* keyval,
    uint32_t* standard_known,
    uint32_t* standard_active,
    uint64_t* model_known,
    uint64_t* model_active) {
    guiyom_wayland_input_t input;
    xkb_mod_index_t shift;
    xkb_mod_mask_t depressed = 0;

    if (!keyval || !standard_known || !standard_active ||
        !model_known || !model_active || key > UINT32_MAX - 8U) return -1;

    memset(&input, 0, sizeof(input));
    input.xkb_context = xkb_context_new(XKB_CONTEXT_NO_FLAGS);
    if (!input.xkb_context) return -1;
    input.xkb_keymap = xkb_keymap_new_from_names(
        input.xkb_context, NULL, XKB_KEYMAP_COMPILE_NO_FLAGS);
    if (!input.xkb_keymap) {
        xkb_context_unref(input.xkb_context);
        return -1;
    }
    input.xkb_state = xkb_state_new(input.xkb_keymap);
    if (!input.xkb_state) {
        clear_xkb_state(&input);
        xkb_context_unref(input.xkb_context);
        return -1;
    }

    if (shift_active) {
        shift = xkb_keymap_mod_get_index(input.xkb_keymap, XKB_MOD_NAME_SHIFT);
        if (shift == XKB_MOD_INVALID || shift >= 32U) {
            clear_xkb_state(&input);
            xkb_context_unref(input.xkb_context);
            return -1;
        }
        depressed = (xkb_mod_mask_t)1U << shift;
    }
    keyboard_modifiers(&input, NULL, 0, depressed, 0, 0, 0);

    *keyval = xkb_state_key_get_one_sym(input.xkb_state, key + 8U);
    xkb_modifier_state(
        &input,
        standard_known,
        standard_active,
        model_known,
        model_active);

    clear_xkb_state(&input);
    xkb_context_unref(input.xkb_context);
    return 0;
}

int guiyom_wayland_probe_repeat_for_test(
    uint32_t key,
    int32_t rate,
    int32_t delay,
    int* repeatable,
    uint32_t* delay_ms,
    uint32_t* period_ms) {
    struct xkb_context* context;
    struct xkb_keymap* keymap;

    if (!repeatable || !delay_ms || !period_ms || key > UINT32_MAX - 8U) {
        return -1;
    }
    *repeatable = 0;
    *delay_ms = delay > 0 ? (uint32_t)delay : 1U;
    *period_ms = repeat_period_ms(rate);

    context = xkb_context_new(XKB_CONTEXT_NO_FLAGS);
    if (!context) return -1;
    keymap = xkb_keymap_new_from_names(
        context, NULL, XKB_KEYMAP_COMPILE_NO_FLAGS);
    if (!keymap) {
        xkb_context_unref(context);
        return -1;
    }

    *repeatable = xkb_keymap_key_repeats(keymap, key + 8U) > 0;
    xkb_keymap_unref(keymap);
    xkb_context_unref(context);
    return 0;
}

/* ----------------------------------------------------------------------------
 * XDG WM Base (Ping-Pong Keep-Alive)
 * ------------------------------------------------------------------------- */
static void xdg_wm_base_ping(void* data, struct xdg_wm_base* xdg_wm_base,
                             uint32_t serial) {
    xdg_wm_base_pong(xdg_wm_base, serial);
}

static const struct xdg_wm_base_listener xdg_wm_base_listener = {
    .ping = xdg_wm_base_ping,
};

int guiyom_wayland_add_wm_base_listener(void* wm_base_ptr) {
    struct xdg_wm_base* wm_base = (struct xdg_wm_base*)wm_base_ptr;
    if (!wm_base) return -1;
    return xdg_wm_base_add_listener(wm_base, &xdg_wm_base_listener, NULL);
}

/* ----------------------------------------------------------------------------
 * Surface-local scale observation
 * ------------------------------------------------------------------------- */
static void surface_enter(
    void* data, struct wl_surface* surface, struct wl_output* output) {
    (void)data;
    (void)surface;
    (void)output;
}

static void surface_leave(
    void* data, struct wl_surface* surface, struct wl_output* output) {
    (void)data;
    (void)surface;
    (void)output;
}

static void surface_preferred_buffer_scale(
    void* data, struct wl_surface* surface, int32_t factor) {
    guiyom_wayland_window_t* win = (guiyom_wayland_window_t*)data;
    (void)surface;

    if (!win || win->fractional_scale || factor <= 0 ||
        !win->ctx_ptr || win->handle == 0) {
        return;
    }
    guiyom_wayland_on_surface_scale(
        win->ctx_ptr, win->handle, (uint32_t)factor, 1U);
}

static void surface_preferred_buffer_transform(
    void* data, struct wl_surface* surface, uint32_t transform) {
    (void)data;
    (void)surface;
    (void)transform;
}

static const struct wl_surface_listener surface_listener = {
    .enter = surface_enter,
    .leave = surface_leave,
    .preferred_buffer_scale = surface_preferred_buffer_scale,
    .preferred_buffer_transform = surface_preferred_buffer_transform,
};

static void fractional_scale_preferred(
    void* data, struct wp_fractional_scale_v1* fractional_scale,
    uint32_t scale) {
    guiyom_wayland_window_t* win = (guiyom_wayland_window_t*)data;
    (void)fractional_scale;

    if (!win || scale == 0 || !win->ctx_ptr || win->handle == 0) return;
    guiyom_wayland_on_surface_scale(win->ctx_ptr, win->handle, scale, 120U);
}

static const struct wp_fractional_scale_v1_listener fractional_scale_listener = {
    .preferred_scale = fractional_scale_preferred,
};

/* ----------------------------------------------------------------------------
 * XDG Surface (Configure & Ack)
 * ------------------------------------------------------------------------- */
static void xdg_surface_configure(void* data, struct xdg_surface* xdg_surface,
                                  uint32_t serial) {
    guiyom_wayland_window_t* win = (guiyom_wayland_window_t*)data;

    xdg_surface_ack_configure(xdg_surface, serial);
    if (win && win->ctx_ptr && win->handle != 0) {
        guiyom_wayland_on_surface_configured(win->ctx_ptr, win->handle);
    }
}

static const struct xdg_surface_listener xdg_surface_listener = {
    .configure = xdg_surface_configure,
};

/* ----------------------------------------------------------------------------
 * XDG Toplevel (Resize, Close)
 * ------------------------------------------------------------------------- */
static void xdg_toplevel_configure(void* data,
                                   struct xdg_toplevel* xdg_toplevel,
                                   int32_t width, int32_t height,
                                   struct wl_array* states) {
    guiyom_wayland_window_t* win = (guiyom_wayland_window_t*)data;
    uint32_t* state;
    int previous_activated = win ? win->activated : 0;
    int previous_maximized = win ? win->maximized : 0;
    int previous_fullscreen = win ? win->fullscreen : 0;
    int visual_state_changed = 0;
    (void)xdg_toplevel;

    if (win) {
        win->activated = 0;
        win->maximized = 0;
        win->fullscreen = 0;
        if (states) {
            wl_array_for_each(state, states) {
                if (*state == XDG_TOPLEVEL_STATE_ACTIVATED) {
                    win->activated = 1;
                } else if (*state == XDG_TOPLEVEL_STATE_MAXIMIZED) {
                    win->maximized = 1;
                } else if (*state == XDG_TOPLEVEL_STATE_FULLSCREEN) {
                    win->fullscreen = 1;
                }
            }
        }
        visual_state_changed =
            previous_activated != win->activated ||
            previous_maximized != win->maximized ||
            previous_fullscreen != win->fullscreen;
    }

    if (win && win->ctx_ptr && win->handle != 0) {
        int32_t client_width = width;
        int32_t client_height = height;

        /* xdg_toplevel.configure dimensions are expressed in window-geometry
         * coordinates. Guiyom's public/native size contract is client-area
         * based, so strip backend-owned CSD extents before crossing into Ada.
         * Zero remains the protocol's client-chooses sentinel for that axis. */
        if (window_csd_visible(win) &&
            csd_geometry_to_client_size(
                width, height, &client_width, &client_height) != 0) {
            return;
        }
        guiyom_wayland_on_toplevel_configure(
            win->ctx_ptr, win->handle, client_width, client_height);
        if (visual_state_changed) {
            notify_csd_redraw(win);
        }
    }
}

static void xdg_toplevel_close(void* data, struct xdg_toplevel* xdg_toplevel) {
    guiyom_wayland_window_t* win = (guiyom_wayland_window_t*)data;
    (void)xdg_toplevel;

    if (win && win->ctx_ptr && win->handle != 0) {
        guiyom_wayland_on_toplevel_close(win->ctx_ptr, win->handle);
    }
}

static const struct xdg_toplevel_listener xdg_toplevel_listener = {
    .configure = xdg_toplevel_configure,
    .close = xdg_toplevel_close,
};

/* ----------------------------------------------------------------------------
 * xdg-decoration (Server-side preference; CSD fallback is backend-owned)
 * ------------------------------------------------------------------------- */
static void decoration_configure(
    void* data,
    struct zxdg_toplevel_decoration_v1* decoration,
    uint32_t mode) {
    guiyom_wayland_window_t* win = (guiyom_wayland_window_t*)data;
    (void)decoration;

    if (win && win->ctx_ptr && win->handle != 0) {
        guiyom_wayland_on_decoration_configure(
            win->ctx_ptr, win->handle, mode);
    }
}

static const struct zxdg_toplevel_decoration_v1_listener decoration_listener = {
    .configure = decoration_configure,
};

static int window_buffer_metrics(
    guiyom_wayland_window_t* win,
    int32_t client_width,
    int32_t client_height,
    int32_t* surface_width,
    int32_t* surface_height,
    int32_t* client_x,
    int32_t* client_y) {
    if (!win || client_width <= 0 || client_height <= 0 || !surface_width ||
        !surface_height || !client_x || !client_y) {
        return -1;
    }
    if (window_csd_visible(win)) {
        return guiyom_wayland_csd_metrics(
            client_width,
            client_height,
            surface_width,
            surface_height,
            client_x,
            client_y);
    }
    *surface_width = client_width;
    *surface_height = client_height;
    *client_x = 0;
    *client_y = 0;
    return 0;
}

static int window_apply_size_limits(
    guiyom_wayland_window_t* win,
    int32_t minimum_width,
    int32_t minimum_height,
    int32_t maximum_width,
    int32_t maximum_height,
    int commit_surface) {
    int32_t native_minimum_width;
    int32_t native_minimum_height;
    int32_t native_maximum_width;
    int32_t native_maximum_height;

    if (!window_xdg_ready(win)) return -1;
    if (size_limits_to_window_geometry(
            window_csd_visible(win),
            minimum_width, minimum_height, maximum_width, maximum_height,
            &native_minimum_width, &native_minimum_height,
            &native_maximum_width, &native_maximum_height) != 0) {
        return -1;
    }

    /* Both values are double-buffered. Clear the pending pair first so a
     * transition between two valid ranges cannot transiently violate the
     * protocol's min <= max relation. Only the final pair is committed. */
    xdg_toplevel_set_min_size(win->xdg_toplevel, 0, 0);
    xdg_toplevel_set_max_size(win->xdg_toplevel, 0, 0);
    xdg_toplevel_set_min_size(
        win->xdg_toplevel, native_minimum_width, native_minimum_height);
    xdg_toplevel_set_max_size(
        win->xdg_toplevel, native_maximum_width, native_maximum_height);

    if (commit_surface != 0) wl_surface_commit(win->wl_surface);
    return 0;
}

int guiyom_wayland_surface_apply_size_limits(
    void* wl_surface_ptr,
    int32_t minimum_width,
    int32_t minimum_height,
    int32_t maximum_width,
    int32_t maximum_height,
    int resizable) {
    struct wl_surface* surface = (struct wl_surface*)wl_surface_ptr;
    guiyom_wayland_window_t* win;

    if (!surface) return -1;
    win = (guiyom_wayland_window_t*)wl_surface_get_user_data(surface);
    if (window_apply_size_limits(
            win, minimum_width, minimum_height, maximum_width, maximum_height,
            1) != 0) {
        return -1;
    }

    win->minimum_client_width = minimum_width;
    win->minimum_client_height = minimum_height;
    win->maximum_client_width = maximum_width;
    win->maximum_client_height = maximum_height;
    win->size_limits_csd_visible = window_csd_visible(win);
    win->size_limits_valid = 1;
    if (win->resizable != (resizable != 0)) {
        win->resizable = resizable != 0;
        if (!win->resizable) {
            if (win->csd_hover_part == GUIYOM_CSD_PART_MAXIMIZE)
                set_csd_hover_part(win, GUIYOM_CSD_PART_NONE);
            if (win->csd_pressed_part == GUIYOM_CSD_PART_MAXIMIZE)
                set_csd_pressed_part(win, GUIYOM_CSD_PART_NONE);
        }
        notify_csd_redraw(win);
    }
    return 0;
}

int guiyom_wayland_window_apply_decoration(
    void* win_data_ptr,
    int client_side,
    int32_t client_width,
    int32_t client_height) {
    guiyom_wayland_window_t* win =
        (guiyom_wayland_window_t*)win_data_ptr;

    if (!window_xdg_ready(win) || client_width <= 0 || client_height <= 0) {
        return -1;
    }

    win->csd_active = client_side != 0;
    win->client_width = client_width;
    win->client_height = client_height;
    if (window_csd_visible(win)) {
        int32_t geometry_x;
        int32_t geometry_y;
        int32_t geometry_width;
        int32_t geometry_height;

        if (guiyom_wayland_csd_window_geometry(
                client_width, client_height,
                &geometry_x, &geometry_y,
                &geometry_width, &geometry_height) != 0) {
            return -1;
        }

        /* xdg_surface window geometry is the user's visible window bounds,
         * not the application content rectangle. Functional CSD such as the
         * titlebar and resize borders belongs inside this geometry; only
         * non-functional effects such as drop shadows should sit outside it. */
        xdg_surface_set_window_geometry(
            win->xdg_surface, geometry_x, geometry_y,
            geometry_width, geometry_height);
        if (apply_csd_input_region(
                win, geometry_width, geometry_height) != 0) {
            return -1;
        }
    } else {
        xdg_surface_set_window_geometry(
            win->xdg_surface, 0, 0, client_width, client_height);
        wl_surface_set_input_region(win->wl_surface, NULL);
    }

    if (win->size_limits_valid &&
        win->size_limits_csd_visible != window_csd_visible(win)) {
        if (window_apply_size_limits(
                win,
                win->minimum_client_width,
                win->minimum_client_height,
                win->maximum_client_width,
                win->maximum_client_height,
                0) != 0) {
            return -1;
        }
        win->size_limits_csd_visible = window_csd_visible(win);
    }
    return 0;
}

int guiyom_wayland_window_buffer_metrics(
    void* win_data_ptr,
    int32_t client_width,
    int32_t client_height,
    int32_t* surface_width,
    int32_t* surface_height,
    int32_t* client_x,
    int32_t* client_y) {
    return window_buffer_metrics(
        (guiyom_wayland_window_t*)win_data_ptr,
        client_width,
        client_height,
        surface_width,
        surface_height,
        client_x,
        client_y);
}

static void fill_rect(
    uint32_t* pixels,
    int32_t surface_width,
    int32_t surface_height,
    int32_t x,
    int32_t y,
    int32_t width,
    int32_t height,
    uint32_t color) {
    int32_t row;
    int32_t col;
    int32_t x0 = x < 0 ? 0 : x;
    int32_t y0 = y < 0 ? 0 : y;
    int32_t x1 = x + width > surface_width ? surface_width : x + width;
    int32_t y1 = y + height > surface_height ? surface_height : y + height;

    if (!pixels || x0 >= x1 || y0 >= y1) return;
    for (row = y0; row < y1; ++row) {
        uint32_t* line = pixels + ((size_t)row * (size_t)surface_width);
        for (col = x0; col < x1; ++col) line[col] = color;
    }
}

static void draw_diag(
    uint32_t* pixels,
    int32_t surface_width,
    int32_t surface_height,
    int32_t x0,
    int32_t y0,
    int32_t x1,
    int32_t y1,
    uint32_t color) {
    int32_t dx = x1 >= x0 ? x1 - x0 : x0 - x1;
    int32_t sx = x0 < x1 ? 1 : -1;
    int32_t dy_abs = y1 >= y0 ? y1 - y0 : y0 - y1;
    int32_t dy = -dy_abs;
    int32_t sy = y0 < y1 ? 1 : -1;
    int32_t err = dx + dy;

    for (;;) {
        if (x0 >= 0 && x0 < surface_width && y0 >= 0 && y0 < surface_height) {
            pixels[(size_t)y0 * (size_t)surface_width + (size_t)x0] = color;
        }
        if (x0 == x1 && y0 == y1) break;
        if (2 * err >= dy) {
            err += dy;
            x0 += sx;
        }
        if (2 * err <= dx) {
            err += dx;
            y0 += sy;
        }
    }
}

static void draw_rounded_rect_outline(
    uint32_t* pixels,
    int32_t surface_width,
    int32_t surface_height,
    int32_t x,
    int32_t y,
    int32_t width,
    int32_t height,
    int32_t radius,
    uint32_t color);

static void draw_diag_thick(
    uint32_t* pixels,
    int32_t surface_width,
    int32_t surface_height,
    int32_t x0,
    int32_t y0,
    int32_t x1,
    int32_t y1,
    int32_t thickness,
    uint32_t color) {
    int32_t offset;
    if (thickness < 1) thickness = 1;
    for (offset = 0; offset < thickness; ++offset) {
        draw_diag(
            pixels, surface_width, surface_height,
            x0, y0 + offset, x1, y1 + offset, color);
    }
}

static void draw_rounded_rect_outline_thick(
    uint32_t* pixels,
    int32_t surface_width,
    int32_t surface_height,
    int32_t x,
    int32_t y,
    int32_t width,
    int32_t height,
    int32_t radius,
    int32_t thickness,
    uint32_t color) {
    int32_t inset;
    if (thickness < 1) thickness = 1;
    for (inset = 0; inset < thickness; ++inset) {
        int32_t inner_width = width - 2 * inset;
        int32_t inner_height = height - 2 * inset;
        int32_t inner_radius = radius > inset ? radius - inset : 0;
        if (inner_width <= 0 || inner_height <= 0) break;
        draw_rounded_rect_outline(
            pixels, surface_width, surface_height,
            x + inset, y + inset, inner_width, inner_height,
            inner_radius, color);
    }
}

static uint32_t gray_color(uint8_t value) {
    return 0xff000000U |
        ((uint32_t)value << 16) |
        ((uint32_t)value << 8) |
        (uint32_t)value;
}

static uint32_t interpolate_gray(
    uint8_t first, uint8_t last, int32_t index, int32_t count) {
    int32_t value;

    if (count <= 1) return gray_color(first);
    value = (int32_t)first +
        (((int32_t)last - (int32_t)first) * index) / (count - 1);
    if (value < 0) value = 0;
    if (value > 255) value = 255;
    return gray_color((uint8_t)value);
}

static void fill_rounded_rect(
    uint32_t* pixels,
    int32_t surface_width,
    int32_t surface_height,
    int32_t x,
    int32_t y,
    int32_t width,
    int32_t height,
    int32_t radius,
    uint32_t color) {
    int32_t row;
    int32_t col;

    if (!pixels || width <= 0 || height <= 0) return;
    for (row = 0; row < height; ++row) {
        for (col = 0; col < width; ++col) {
            int64_t dx;
            int64_t dy;
            int64_t diameter;
            int32_t local_x = col;
            int32_t local_y = row;
            int inside = 1;

            if (radius > 0) {
                if (local_x >= width - radius) local_x = width - 1 - col;
                if (local_y >= height - radius) local_y = height - 1 - row;
                if (local_x < radius && local_y < radius) {
                    dx = (int64_t)(2 * (radius - local_x) - 1);
                    dy = (int64_t)(2 * (radius - local_y) - 1);
                    diameter = (int64_t)(2 * radius);
                    inside = dx * dx + dy * dy <= diameter * diameter;
                }
            }
            if (!inside) continue;
            if (x + col >= 0 && x + col < surface_width &&
                y + row >= 0 && y + row < surface_height) {
                pixels[(size_t)(y + row) * (size_t)surface_width +
                       (size_t)(x + col)] = color;
            }
        }
    }
}

static int point_in_local_rounded_rect(
    int32_t width,
    int32_t height,
    int32_t radius,
    int32_t x,
    int32_t y) {
    int32_t local_x;
    int32_t local_y;
    int64_t dx;
    int64_t dy;
    int64_t diameter;

    if (x < 0 || y < 0 || x >= width || y >= height) return 0;
    if (radius <= 0) return 1;
    if (radius > width / 2) radius = width / 2;
    if (radius > height / 2) radius = height / 2;
    local_x = x >= width - radius ? width - 1 - x : x;
    local_y = y >= height - radius ? height - 1 - y : y;
    if (local_x >= radius || local_y >= radius) return 1;
    dx = (int64_t)(2 * (radius - local_x) - 1);
    dy = (int64_t)(2 * (radius - local_y) - 1);
    diameter = (int64_t)(2 * radius);
    return dx * dx + dy * dy <= diameter * diameter;
}

static void draw_rounded_rect_outline(
    uint32_t* pixels,
    int32_t surface_width,
    int32_t surface_height,
    int32_t x,
    int32_t y,
    int32_t width,
    int32_t height,
    int32_t radius,
    uint32_t color) {
    int32_t row;
    int32_t col;

    if (!pixels || width <= 0 || height <= 0) return;
    for (row = 0; row < height; ++row) {
        for (col = 0; col < width; ++col) {
            if (!point_in_local_rounded_rect(
                    width, height, radius, col, row)) {
                continue;
            }
            if (point_in_local_rounded_rect(
                    width, height, radius, col - 1, row) &&
                point_in_local_rounded_rect(
                    width, height, radius, col + 1, row) &&
                point_in_local_rounded_rect(
                    width, height, radius, col, row - 1) &&
                point_in_local_rounded_rect(
                    width, height, radius, col, row + 1)) {
                continue;
            }
            if (x + col >= 0 && x + col < surface_width &&
                y + row >= 0 && y + row < surface_height) {
                pixels[(size_t)(y + row) * (size_t)surface_width +
                       (size_t)(x + col)] = color;
            }
        }
    }
}

static void clear_outside_rounded_frame_scaled(
    uint32_t* pixels, int32_t surface_width, int32_t surface_height,
    int32_t radius) {
    int32_t x;
    int32_t y;
    if (!pixels || radius <= 0) return;
    if (radius > surface_width / 2) radius = surface_width / 2;
    if (radius > surface_height / 2) radius = surface_height / 2;
    for (y = 0; y < radius; ++y) {
        for (x = 0; x < radius; ++x) {
            int32_t right = surface_width - 1 - x;
            int32_t bottom = surface_height - 1 - y;
            if (point_in_local_rounded_rect(
                    surface_width, surface_height, radius, x, y)) {
                continue;
            }
            pixels[(size_t)y * (size_t)surface_width + (size_t)x] = 0;
            pixels[(size_t)y * (size_t)surface_width + (size_t)right] = 0;
            pixels[(size_t)bottom * (size_t)surface_width + (size_t)x] = 0;
            pixels[(size_t)bottom * (size_t)surface_width +
                   (size_t)right] = 0;
        }
    }
}

static int rounded_outline_boundary(
    int32_t width, int32_t height, int32_t radius, int32_t x, int32_t y) {
    if (!point_in_local_rounded_rect(width, height, radius, x, y)) return 0;
    return !point_in_local_rounded_rect(width, height, radius, x - 1, y) ||
        !point_in_local_rounded_rect(width, height, radius, x + 1, y) ||
        !point_in_local_rounded_rect(width, height, radius, x, y - 1) ||
        !point_in_local_rounded_rect(width, height, radius, x, y + 1);
}

static void draw_outer_rounded_outline_scaled(
    uint32_t* pixels, int32_t surface_width, int32_t surface_height,
    int32_t radius, int32_t thickness, uint32_t color, uint64_t* work) {
    int32_t inset;

    if (surface_width <= 0 || surface_height <= 0 ||
        (!pixels && !work)) {
        return;
    }
    if (thickness < 1) thickness = 1;

    for (inset = 0; inset < thickness; ++inset) {
        int32_t width = surface_width - 2 * inset;
        int32_t height = surface_height - 2 * inset;
        int32_t inner_radius = radius > inset ? radius - inset : 0;
        int32_t straight_width;
        int32_t straight_height;
        int32_t x;
        int32_t y;

        if (width <= 0 || height <= 0) break;
        if (inner_radius > width / 2) inner_radius = width / 2;
        if (inner_radius > height / 2) inner_radius = height / 2;

        straight_width = width - 2 * inner_radius;
        straight_height = height - 2 * inner_radius;
        if (straight_width > 0) {
            if (pixels) {
                fill_rect(
                    pixels, surface_width, surface_height,
                    inset + inner_radius, inset, straight_width, 1, color);
                if (height > 1) {
                    fill_rect(
                        pixels, surface_width, surface_height,
                        inset + inner_radius, inset + height - 1,
                        straight_width, 1, color);
                }
            }
            if (work) {
                *work += (uint64_t)straight_width * (height > 1 ? 2U : 1U);
            }
        }
        if (straight_height > 0) {
            if (pixels) {
                fill_rect(
                    pixels, surface_width, surface_height,
                    inset, inset + inner_radius, 1, straight_height, color);
                if (width > 1) {
                    fill_rect(
                        pixels, surface_width, surface_height,
                        inset + width - 1, inset + inner_radius,
                        1, straight_height, color);
                }
            }
            if (work) {
                *work += (uint64_t)straight_height * (width > 1 ? 2U : 1U);
            }
        }

        for (y = 0; y < inner_radius; ++y) {
            for (x = 0; x < inner_radius; ++x) {
                int32_t right;
                int32_t bottom;

                if (work) ++*work;
                if (!rounded_outline_boundary(
                        width, height, inner_radius, x, y)) {
                    continue;
                }
                if (!pixels) continue;

                right = inset + width - 1 - x;
                bottom = inset + height - 1 - y;
                pixels[(size_t)(inset + y) * (size_t)surface_width +
                       (size_t)(inset + x)] = color;
                pixels[(size_t)(inset + y) * (size_t)surface_width +
                       (size_t)right] = color;
                pixels[(size_t)bottom * (size_t)surface_width +
                       (size_t)(inset + x)] = color;
                pixels[(size_t)bottom * (size_t)surface_width +
                       (size_t)right] = color;
            }
        }
    }
}

uint64_t guiyom_wayland_outer_outline_work_for_test(
    int32_t surface_width, int32_t surface_height,
    int32_t radius, int32_t thickness) {
    uint64_t work = 0;
    if (surface_width <= 0 || surface_height <= 0 || radius < 0 ||
        thickness <= 0) {
        return UINT64_MAX;
    }
    draw_outer_rounded_outline_scaled(
        NULL, surface_width, surface_height, radius, thickness, 0, &work);
    return work;
}

static void draw_outer_square_outline_scaled(
    uint32_t* pixels,
    int32_t surface_width,
    int32_t surface_height,
    int32_t thickness,
    uint32_t color) {
    if (!pixels || surface_width <= 0 || surface_height <= 0) return;
    if (thickness < 1) thickness = 1;
    if (thickness > surface_width) thickness = surface_width;
    if (thickness > surface_height) thickness = surface_height;
    fill_rect(
        pixels, surface_width, surface_height,
        0, 0, surface_width, thickness, color);
    fill_rect(
        pixels, surface_width, surface_height,
        0, surface_height - thickness, surface_width, thickness, color);
    fill_rect(
        pixels, surface_width, surface_height,
        0, 0, thickness, surface_height, color);
    fill_rect(
        pixels, surface_width, surface_height,
        surface_width - thickness, 0, thickness, surface_height, color);
}

static void draw_csd_button_scaled(
    uint32_t* pixels,
    const guiyom_wayland_physical_csd_metrics_t* metrics,
    guiyom_wayland_window_t* win,
    int index_from_right,
    guiyom_wayland_csd_part_t part) {
    guiyom_wayland_csd_rect_t rect;
    guiyom_wayland_csd_button_visual_t visual;
    const guiyom_wayland_csd_layout_t* layout;
    uint32_t button_bg;
    uint32_t button_border;
    uint32_t button_relief;
    uint32_t glyph;
    int32_t normal_gray;
    int hovered;
    int pressed;
    int32_t cx;
    int32_t cy;
    int32_t glyph_half;

    if (!pixels || !metrics || !win) return;
    layout = &metrics->layout;
    if (csd_button_rect(
            metrics->surface_width, layout, index_from_right, &rect) != 0) {
        return;
    }

    hovered = win->csd_hover_part == (int)part;
    pressed = win->csd_pressed_part == (int)part && hovered;
    if (csd_button_visual_geometry(
            &rect, layout, pressed, &visual) != 0) {
        return;
    }

    /*
     * Keep CSD backend-owned, but mirror Guiyom's circular Image_Button chrome:
     * one bottom-only relief underlay, one circular front face, and one logical
     * pixel of press travel.  The surrounding control rectangle remains the
     * existing CSD hit/spacing geometry.
     */
    normal_gray = win->activated ? 0xf2 : 0xdc;
    button_bg = pressed ? gray_color(win->activated ? 0xde : 0xc2) :
        (hovered ? gray_color(win->activated ? 0xfe : 0xeb) :
                   gray_color(normal_gray));
    button_border = gray_color(win->activated ? 0x80 : 0x9b);
    button_relief = gray_color((normal_gray * 4) / 5);
    glyph = gray_color(win->activated ? 0x00 : 0x55);

    if (visual.visible_depth > 0) {
        fill_rounded_rect(
            pixels, metrics->surface_width, metrics->surface_height,
            visual.relief.left, visual.relief.top,
            visual.relief.width, visual.relief.height,
            visual.radius, button_relief);
    }

    fill_rounded_rect(
        pixels, metrics->surface_width, metrics->surface_height,
        visual.front.left, visual.front.top,
        visual.front.width, visual.front.height,
        visual.radius, button_bg);
    draw_rounded_rect_outline_thick(
        pixels, metrics->surface_width, metrics->surface_height,
        visual.front.left, visual.front.top,
        visual.front.width, visual.front.height,
        visual.radius, visual.border_width, button_border);

    glyph_half = visual.front.width / 4;
    if (glyph_half < 2) glyph_half = 2;
    cx = visual.front.left + visual.front.width / 2;
    cy = visual.front.top + visual.front.height / 2;
    if (part == GUIYOM_CSD_PART_CLOSE) {
        draw_diag_thick(
            pixels, metrics->surface_width, metrics->surface_height,
            cx - glyph_half, cy - glyph_half,
            cx + glyph_half, cy + glyph_half, layout->keyline, glyph);
        draw_diag_thick(
            pixels, metrics->surface_width, metrics->surface_height,
            cx + glyph_half, cy - glyph_half,
            cx - glyph_half, cy + glyph_half, layout->keyline, glyph);
    } else if (part == GUIYOM_CSD_PART_MINIMIZE) {
        fill_rect(
            pixels, metrics->surface_width, metrics->surface_height,
            cx - glyph_half, cy + glyph_half / 2,
            2 * glyph_half + 1, layout->keyline, glyph);
    } else if (part == GUIYOM_CSD_PART_MAXIMIZE) {
        if (win->maximized) {
            int32_t box_size = 2 * glyph_half;
            int32_t shift = layout->keyline * 2;
            int32_t back_left = cx - glyph_half + shift;
            int32_t back_top = cy - glyph_half;

            /*
             * Restore keeps the familiar two-window metaphor without drawing
             * two complete overlapping boxes.  Paint only the rear window's
             * top/right edges, then the full foreground window.
             */
            fill_rect(
                pixels, metrics->surface_width, metrics->surface_height,
                back_left, back_top,
                box_size, layout->keyline, glyph);
            fill_rect(
                pixels, metrics->surface_width, metrics->surface_height,
                back_left + box_size - layout->keyline, back_top,
                layout->keyline, box_size, glyph);
            draw_rounded_rect_outline_thick(
                pixels, metrics->surface_width, metrics->surface_height,
                cx - glyph_half, cy - glyph_half + shift,
                box_size, box_size, 0, layout->keyline, glyph);
        } else {
            draw_rounded_rect_outline_thick(
                pixels, metrics->surface_width, metrics->surface_height,
                cx - glyph_half, cy - glyph_half,
                2 * glyph_half + 1, 2 * glyph_half + 1,
                0, layout->keyline, glyph);
        }
    }
}

int guiyom_wayland_window_compose_buffer_scaled(
    void* win_data_ptr,
    void* destination,
    const void* client_pixels,
    int32_t logical_client_width,
    int32_t logical_client_height,
    int32_t physical_client_width,
    int32_t physical_client_height,
    uint32_t numerator,
    uint32_t denominator) {
    guiyom_wayland_window_t* win =
        (guiyom_wayland_window_t*)win_data_ptr;
    guiyom_wayland_physical_csd_metrics_t metrics;
    int32_t logical_surface_width;
    int32_t logical_surface_height;
    size_t client_row_bytes;
    int32_t row;

    if (!win || !destination || !client_pixels ||
        physical_csd_metrics(
            win, logical_client_width, logical_client_height,
            physical_client_width, physical_client_height,
            numerator, denominator, &metrics,
            &logical_surface_width, &logical_surface_height) != 0) {
        return -1;
    }
    (void)logical_surface_width;
    (void)logical_surface_height;
    if ((size_t)physical_client_width > SIZE_MAX / sizeof(uint32_t)) return -1;
    client_row_bytes = (size_t)physical_client_width * sizeof(uint32_t);

    if (!window_csd_visible(win)) {
        if ((size_t)physical_client_height > SIZE_MAX / client_row_bytes) {
            return -1;
        }
        memcpy(destination, client_pixels,
               client_row_bytes * (size_t)physical_client_height);
        return 0;
    }

    for (row = 0; row < metrics.client_y; ++row) {
        fill_rect(
            (uint32_t*)destination, metrics.surface_width, metrics.surface_height,
            0, row, metrics.surface_width, 1,
            interpolate_gray(
                win->activated ? 0xfa : 0xe8,
                win->activated ? 0xd9 : 0xd0,
                row, metrics.client_y));
    }
    fill_rect(
        (uint32_t*)destination, metrics.surface_width, metrics.surface_height,
        0, metrics.client_y, metrics.client_x, metrics.client_height,
        gray_color(win->activated ? 0xd9 : 0xd0));
    fill_rect(
        (uint32_t*)destination, metrics.surface_width, metrics.surface_height,
        metrics.client_x + metrics.client_width, metrics.client_y,
        metrics.right_border, metrics.client_height,
        gray_color(win->activated ? 0xd9 : 0xd0));
    fill_rect(
        (uint32_t*)destination, metrics.surface_width, metrics.surface_height,
        0, metrics.client_y + metrics.client_height,
        metrics.surface_width, metrics.bottom_border,
        gray_color(win->activated ? 0xd9 : 0xd0));

    for (row = 0; row < physical_client_height; ++row) {
        uint8_t* dst = (uint8_t*)destination +
            (((size_t)(metrics.client_y + row) *
              (size_t)metrics.surface_width + (size_t)metrics.client_x) *
             sizeof(uint32_t));
        const uint8_t* src = (const uint8_t*)client_pixels +
            (size_t)row * client_row_bytes;
        memcpy(dst, src, client_row_bytes);
    }

    fill_rect(
        (uint32_t*)destination, metrics.surface_width, metrics.surface_height,
        metrics.client_x - metrics.layout.keyline,
        metrics.client_y - metrics.layout.keyline,
        metrics.client_width + 2 * metrics.layout.keyline, metrics.layout.keyline,
        gray_color(win->activated ? 0xa5 : 0xad));
    fill_rect(
        (uint32_t*)destination, metrics.surface_width, metrics.surface_height,
        metrics.client_x - metrics.layout.keyline, metrics.client_y,
        metrics.layout.keyline, metrics.client_height,
        gray_color(win->activated ? 0xa5 : 0xad));
    fill_rect(
        (uint32_t*)destination, metrics.surface_width, metrics.surface_height,
        metrics.client_x + metrics.client_width, metrics.client_y,
        metrics.layout.keyline, metrics.client_height,
        gray_color(win->activated ? 0xa5 : 0xad));
    fill_rect(
        (uint32_t*)destination, metrics.surface_width, metrics.surface_height,
        metrics.client_x - metrics.layout.keyline,
        metrics.client_y + metrics.client_height,
        metrics.client_width + 2 * metrics.layout.keyline, metrics.layout.keyline,
        gray_color(win->activated ? 0xa5 : 0xad));

    draw_csd_button_scaled(
        (uint32_t*)destination, &metrics, win, 0, GUIYOM_CSD_PART_CLOSE);
    if (win->resizable)
        draw_csd_button_scaled(
            (uint32_t*)destination, &metrics, win, 1, GUIYOM_CSD_PART_MAXIMIZE);
    draw_csd_button_scaled(
        (uint32_t*)destination, &metrics, win, 2, GUIYOM_CSD_PART_MINIMIZE);

    if (win->maximized) {
        draw_outer_square_outline_scaled(
            (uint32_t*)destination, metrics.surface_width, metrics.surface_height,
            metrics.layout.keyline, gray_color(win->activated ? 0x78 : 0x8b));
    } else {
        clear_outside_rounded_frame_scaled(
            (uint32_t*)destination, metrics.surface_width, metrics.surface_height,
            metrics.layout.radius);
        draw_outer_rounded_outline_scaled(
            (uint32_t*)destination, metrics.surface_width, metrics.surface_height,
            metrics.layout.radius, metrics.layout.keyline,
            gray_color(win->activated ? 0x78 : 0x8b), NULL);
    }
    return 0;
}

static void destroy_window_scale_objects(guiyom_wayland_window_t* win) {
    if (!win) return;
    if (win->fractional_scale) {
        wp_fractional_scale_v1_destroy(win->fractional_scale);
        win->fractional_scale = NULL;
    }
    if (win->viewport) {
        wp_viewport_destroy(win->viewport);
        win->viewport = NULL;
    }
}

int guiyom_wayland_window_apply_scale(
    void* win_data_ptr, uint32_t numerator, uint32_t denominator,
    int32_t logical_width, int32_t logical_height) {
    guiyom_wayland_window_t* win =
        (guiyom_wayland_window_t*)win_data_ptr;
    uint32_t version;

    if (!win || !win->wl_surface || numerator == 0 || denominator == 0 ||
        logical_width <= 0 || logical_height <= 0) {
        return -1;
    }

    version = wl_proxy_get_version((struct wl_proxy*)win->wl_surface);
    if (win->fractional_scale && win->viewport) {
        if (version >= 3U) wl_surface_set_buffer_scale(win->wl_surface, 1);
        wp_viewport_set_destination(
            win->viewport, logical_width, logical_height);
        return 0;
    }

    if (denominator != 1U || numerator > INT32_MAX || version < 3U) {
        return numerator == denominator ? 0 : -1;
    }
    wl_surface_set_buffer_scale(win->wl_surface, (int32_t)numerator);
    return 0;
}

/* ----------------------------------------------------------------------------
 * Setup & Teardown APIs
 * ------------------------------------------------------------------------- */
/* Allocate only inert local storage. The Ada Surface_Context records this
 * pointer before any listener or native child can be acquired. */
void* guiyom_wayland_allocate_surface_state(int fail_allocation_for_test) {
    if (fail_allocation_for_test) return NULL;
    return calloc(1, sizeof(guiyom_wayland_window_t));
}

/* Result describes this attempt, never consumption of earlier acquired fields.
 * Partial state remains in the caller-owned record for authorized rollback. */
int guiyom_wayland_initialize_common_surface(
    void* state_ptr, void* compositor_ptr, void* surface_ptr,
    void* viewporter_ptr, void* fractional_scale_manager_ptr,
    void* ctx_ptr, uint64_t handle, int fault_stage_for_test) {
    guiyom_wayland_window_t* win = state_ptr;
    struct wp_viewporter* viewporter = viewporter_ptr;
    struct wp_fractional_scale_manager_v1* fractional = fractional_scale_manager_ptr;
    if (!win || !compositor_ptr || !surface_ptr || !ctx_ptr || !handle ||
        win->construction != GUIYOM_SURFACE_ALLOCATED)
        return GUIYOM_SURFACE_INVALID_STATE;
    win->construction = GUIYOM_SURFACE_COMMON_STARTED;
    win->ctx_ptr = ctx_ptr;
    win->handle = handle;
    win->resizable = 1;
    win->compositor = compositor_ptr;
    win->wl_surface = surface_ptr;
    wl_surface_set_user_data(win->wl_surface, win);
    if (fault_stage_for_test == 2 ||
        wl_surface_add_listener(win->wl_surface, &surface_listener, win) != 0)
        return GUIYOM_SURFACE_SETUP_FAILED;
    if (fault_stage_for_test == 3) return GUIYOM_SURFACE_SETUP_FAILED;

    /* Preserve the existing paired optional-scale admission. */
    if (viewporter && fractional) {
        if (fault_stage_for_test == 4) return GUIYOM_SURFACE_SETUP_FAILED;
        win->viewport = wp_viewporter_get_viewport(viewporter, win->wl_surface);
        if (!win->viewport || fault_stage_for_test == 5)
            return GUIYOM_SURFACE_SETUP_FAILED;
        win->fractional_scale =
            wp_fractional_scale_manager_v1_get_fractional_scale(fractional, win->wl_surface);
        if (!win->fractional_scale || fault_stage_for_test == 6)
            return GUIYOM_SURFACE_SETUP_FAILED;
        if (fault_stage_for_test == 7 ||
            wp_fractional_scale_v1_add_listener(
                win->fractional_scale, &fractional_scale_listener, win) != 0)
            return GUIYOM_SURFACE_SETUP_FAILED;
        if (fault_stage_for_test == 8) return GUIYOM_SURFACE_SETUP_FAILED;
    }
    win->construction = GUIYOM_SURFACE_COMMON_READY;
    return GUIYOM_SURFACE_OK;
}

/* Fixed client-owned geometry for the private host-selected role. This is
 * neither an xdg configure acknowledgement nor a native content commit. */
int guiyom_wayland_initialize_host_geometry(
    void* state_ptr, int32_t width, int32_t height) {
    guiyom_wayland_window_t* win = state_ptr;
    if (!win || win->construction != GUIYOM_SURFACE_COMMON_READY ||
        !win->wl_surface || !win->ctx_ptr || !win->handle ||
        win->xdg_surface || win->xdg_toplevel || win->decoration ||
        win->viewport || win->fractional_scale ||
        win->client_width || win->client_height || width <= 0 || height <= 0)
        return GUIYOM_SURFACE_INVALID_STATE;
    win->client_width = width;
    win->client_height = height;
    win->csd_active = 0;
    win->resizable = 0;
    return GUIYOM_SURFACE_OK;
}

int guiyom_wayland_initialize_xdg_role(
    void* state_ptr, void* wm_base_ptr, void* decoration_manager_ptr,
    const char* title, int fault_stage_for_test) {
    guiyom_wayland_window_t* win = state_ptr;
    struct xdg_wm_base* wm_base = wm_base_ptr;
    struct zxdg_decoration_manager_v1* decoration_manager = decoration_manager_ptr;
    if (!win || !wm_base || !win->wl_surface ||
        win->construction != GUIYOM_SURFACE_COMMON_READY)
        return GUIYOM_SURFACE_INVALID_STATE;
    win->construction = GUIYOM_SURFACE_XDG_STARTED;
    if (fault_stage_for_test == 9) return GUIYOM_SURFACE_SETUP_FAILED;
    win->xdg_surface = xdg_wm_base_get_xdg_surface(wm_base, win->wl_surface);
    if (!win->xdg_surface || fault_stage_for_test == 10)
        return GUIYOM_SURFACE_SETUP_FAILED;
    if (fault_stage_for_test == 11 ||
        xdg_surface_add_listener(win->xdg_surface, &xdg_surface_listener, win) != 0)
        return GUIYOM_SURFACE_SETUP_FAILED;
    if (fault_stage_for_test == 12) return GUIYOM_SURFACE_SETUP_FAILED;
    win->xdg_toplevel = xdg_surface_get_toplevel(win->xdg_surface);
    if (!win->xdg_toplevel || fault_stage_for_test == 13)
        return GUIYOM_SURFACE_SETUP_FAILED;
    if (fault_stage_for_test == 14 ||
        xdg_toplevel_add_listener(win->xdg_toplevel, &xdg_toplevel_listener, win) != 0)
        return GUIYOM_SURFACE_SETUP_FAILED;
    if (fault_stage_for_test == 15) return GUIYOM_SURFACE_SETUP_FAILED;
    if (decoration_manager) {
        win->decoration = zxdg_decoration_manager_v1_get_toplevel_decoration(
            decoration_manager, win->xdg_toplevel);
        if (!win->decoration || fault_stage_for_test == 16)
            return GUIYOM_SURFACE_SETUP_FAILED;
        if (fault_stage_for_test == 17 ||
            zxdg_toplevel_decoration_v1_add_listener(
                win->decoration, &decoration_listener, win) != 0)
            return GUIYOM_SURFACE_SETUP_FAILED;
        if (fault_stage_for_test == 18) return GUIYOM_SURFACE_SETUP_FAILED;
        zxdg_toplevel_decoration_v1_set_mode(
            win->decoration, ZXDG_TOPLEVEL_DECORATION_V1_MODE_SERVER_SIDE);
    }
    if (title) xdg_toplevel_set_title(win->xdg_toplevel, title);
    win->construction = GUIYOM_SURFACE_XDG_READY;
    return GUIYOM_SURFACE_OK;
}

int guiyom_wayland_commit_initial_xdg(void* state_ptr) {
    guiyom_wayland_window_t* win = state_ptr;
    if (!win || !win->wl_surface || !win->xdg_surface || !win->xdg_toplevel ||
        win->construction != GUIYOM_SURFACE_XDG_READY)
        return GUIYOM_SURFACE_INVALID_STATE;
    /* One attempt, not a compositor acceptance receipt or retry API. */
    win->construction = GUIYOM_SURFACE_INITIAL_COMMIT_ATTEMPTED;
    wl_surface_commit(win->wl_surface);
    return GUIYOM_SURFACE_OK;
}

/* Test-only executor watermark: no listener, dispatch, or extra IO owner. */
uint32_t guiyom_wayland_surface_watermark_for_test(void* display_ptr) {
    struct wl_display* display = display_ptr;
    struct wl_callback* callback = wl_display_sync(display);
    if (!callback) return 0;
    uint32_t id = wl_proxy_get_id((struct wl_proxy*)callback);
    wl_callback_destroy(callback);
    return wl_display_flush(display) < 0 ? 0 : id;
}

int guiyom_wayland_surface_state_phase_for_test(void* state_ptr) {
    guiyom_wayland_window_t* win = state_ptr;
    return win ? (int)win->construction : -1;
}

void guiyom_wayland_destroy_surface_state(void* state_ptr) {
    guiyom_wayland_window_t* win = state_ptr;
    if (!win) return;
    if (win->wl_surface) wl_surface_set_user_data(win->wl_surface, NULL);
    destroy_window_scale_objects(win);
    if (win->decoration) zxdg_toplevel_decoration_v1_destroy(win->decoration);
    win->decoration = NULL;
    if (win->xdg_toplevel) xdg_toplevel_destroy(win->xdg_toplevel);
    win->xdg_toplevel = NULL;
    if (win->xdg_surface) xdg_surface_destroy(win->xdg_surface);
    win->xdg_surface = NULL;
    free(win);
}

int guiyom_wayland_set_toplevel_parent(
    void* child_data_ptr, void* parent_data_ptr) {
  guiyom_wayland_window_t* child =
      (guiyom_wayland_window_t*)child_data_ptr;
  guiyom_wayland_window_t* parent =
      (guiyom_wayland_window_t*)parent_data_ptr;

  if (!window_xdg_ready(child) || (parent && !window_xdg_ready(parent)))
      return GUIYOM_SURFACE_INVALID_STATE;
  xdg_toplevel_set_parent(
      child->xdg_toplevel, parent ? parent->xdg_toplevel : NULL);
  return GUIYOM_SURFACE_OK;
}

/* Retire only native children. Surface ownership remains with the Ada
 * Resource; the C record remains valid until ordinary local-storage cleanup. */
void guiyom_wayland_retire_surface_proxies(void* win_data_ptr) {
    guiyom_wayland_window_t* win = (guiyom_wayland_window_t*)win_data_ptr;
    if (!win) return;
    if (win->wl_surface) wl_surface_set_user_data(win->wl_surface, NULL);
    if (win->decoration) wl_proxy_destroy((struct wl_proxy*)win->decoration);
    win->decoration = NULL;
    if (win->fractional_scale)
        wl_proxy_destroy((struct wl_proxy*)win->fractional_scale);
    win->fractional_scale = NULL;
    if (win->viewport) wl_proxy_destroy((struct wl_proxy*)win->viewport);
    win->viewport = NULL;
    if (win->xdg_toplevel) wl_proxy_destroy((struct wl_proxy*)win->xdg_toplevel);
    win->xdg_toplevel = NULL;
    if (win->xdg_surface) wl_proxy_destroy((struct wl_proxy*)win->xdg_surface);
    win->xdg_surface = NULL;
    win->wl_surface = NULL;
    win->compositor = NULL;
    win->construction = GUIYOM_SURFACE_NATIVE_RETIRED;
}

/* Exact Ada target authority precedes this helper. Native consumption keeps
 * listener storage alive until its separate outer-return/local-owner boundary. */
int guiyom_wayland_retire_roleless_surface(
    void* state_ptr, void* surface_ptr, int terminal) {
    guiyom_wayland_window_t* win = state_ptr;
    struct wl_surface* surface = surface_ptr;
    if (!win || (terminal != 0 && terminal != 1) ||
        win->xdg_surface || win->xdg_toplevel || win->decoration ||
        (win->wl_surface && win->wl_surface != surface) ||
        win->construction > GUIYOM_SURFACE_COMMON_READY)
        return GUIYOM_SURFACE_INVALID_STATE;
    if (surface) wl_surface_set_user_data(surface, NULL);
    if (win->fractional_scale) {
        if (terminal) wl_proxy_destroy((struct wl_proxy*)win->fractional_scale);
        else wp_fractional_scale_v1_destroy(win->fractional_scale);
        win->fractional_scale = NULL;
    }
    if (win->viewport) {
        if (terminal) wl_proxy_destroy((struct wl_proxy*)win->viewport);
        else wp_viewport_destroy(win->viewport);
        win->viewport = NULL;
    }
    if (surface) {
        if (terminal) wl_proxy_destroy((struct wl_proxy*)surface);
        else wl_surface_destroy(surface);
    }
    win->wl_surface = NULL;
    win->compositor = NULL;
    win->construction = GUIYOM_SURFACE_NATIVE_RETIRED;
    return GUIYOM_SURFACE_OK;
}

int guiyom_wayland_free_retired_surface_state(void* state_ptr) {
    guiyom_wayland_window_t* win = state_ptr;
    if (!win || win->construction != GUIYOM_SURFACE_NATIVE_RETIRED ||
        win->wl_surface || win->compositor || win->xdg_surface ||
        win->xdg_toplevel || win->decoration ||
        win->fractional_scale || win->viewport)
        return GUIYOM_SURFACE_INVALID_STATE;
    free(win);
    return GUIYOM_SURFACE_OK;
}

void guiyom_wayland_abandon_surface_state(void* win_data_ptr) {
  free(win_data_ptr);
}

/* ----------------------------------------------------------------------------
 * wl_buffer Listener (Explicit Sync)
 * ------------------------------------------------------------------------- */
typedef struct {
    int* busy_flag;
    void* ctx_ptr;
    uint64_t handle;
    int redraw_requested;
} guiyom_wayland_buffer_listener_t;

static void buffer_release(void* data, struct wl_buffer* wl_buffer) {
    guiyom_wayland_buffer_listener_t* state =
        (guiyom_wayland_buffer_listener_t*)data;
    (void)wl_buffer;
    if (!state) return;
    if (state->busy_flag) *state->busy_flag = 0;
    int redraw = state->redraw_requested;
    state->redraw_requested = 0;
    /* Every release advances physical retirement, even with no logical handle
     * or redraw request. Ada only publishes demand; no hold is dropped here. */
    guiyom_wayland_on_buffer_release(state->ctx_ptr, state->handle, redraw);
}

static const struct wl_buffer_listener buffer_listener = {
    .release = buffer_release
};

void* guiyom_wayland_buffer_listener_create(
    void* buffer_ptr, int* busy_flag, void* ctx_ptr, uint64_t handle) {
    struct wl_buffer* buf = (struct wl_buffer*)buffer_ptr;
    guiyom_wayland_buffer_listener_t* state;

    if (!buf || !busy_flag || !ctx_ptr || handle == 0) return NULL;
    state = calloc(1, sizeof(*state));
    if (!state) return NULL;
    state->busy_flag = busy_flag;
    state->ctx_ptr = ctx_ptr;
    state->handle = handle;
    if (wl_buffer_add_listener(buf, &buffer_listener, state) != 0) {
        free(state);
        return NULL;
    }
    return state;
}

void guiyom_wayland_buffer_listener_set_redraw(void* listener_ptr, int requested) {
    guiyom_wayland_buffer_listener_t* state =
        (guiyom_wayland_buffer_listener_t*)listener_ptr;
    if (state) state->redraw_requested = requested != 0;
}

void guiyom_wayland_buffer_listener_destroy(void* listener_ptr) {
    free(listener_ptr);
}


/* ----------------------------------------------------------------------------
 * Clipboard / wl_data_device plain-text support
 * ------------------------------------------------------------------------- */
#define GUIYOM_WAYLAND_CLIPBOARD_MAX_TEXT_BYTES (16U * 1024U * 1024U)
#define GUIYOM_WAYLAND_CLIPBOARD_SEND_SLOTS 4U
#define GUIYOM_WAYLAND_CLIPBOARD_IO_CHUNK 16384U
#define GUIYOM_WAYLAND_CLIPBOARD_IO_BUDGET 4U

#define GUIYOM_WAYLAND_CLIPBOARD_RECEIVE_STARTED 0
#define GUIYOM_WAYLAND_CLIPBOARD_RECEIVE_NO_TEXT 1
#define GUIYOM_WAYLAND_CLIPBOARD_RECEIVE_UNAVAILABLE 2
#define GUIYOM_WAYLAND_CLIPBOARD_RECEIVE_RESOURCE_LIMIT 3
#define GUIYOM_WAYLAND_CLIPBOARD_RECEIVE_EXTERNAL_FAILURE 4

#define GUIYOM_WAYLAND_CLIPBOARD_PROGRESS_PENDING 0
#define GUIYOM_WAYLAND_CLIPBOARD_PROGRESS_COMPLETE 1
#define GUIYOM_WAYLAND_CLIPBOARD_PROGRESS_RESOURCE_LIMIT 2
#define GUIYOM_WAYLAND_CLIPBOARD_PROGRESS_EXTERNAL_FAILURE 3

#define GUIYOM_WAYLAND_CLIPBOARD_SET_APPLIED 0
#define GUIYOM_WAYLAND_CLIPBOARD_SET_UNAVAILABLE 1
#define GUIYOM_WAYLAND_CLIPBOARD_SET_RESOURCE_LIMIT 2
#define GUIYOM_WAYLAND_CLIPBOARD_SET_EXTERNAL_FAILURE 3
#define GUIYOM_WAYLAND_CLIPBOARD_CLEAR_NO_OWNERSHIP 2

static const char guiyom_clipboard_mime_utf8[] = "text/plain;charset=utf-8";
static const char guiyom_clipboard_mime_plain[] = "text/plain";

typedef struct guiyom_wayland_clipboard guiyom_wayland_clipboard_t;

typedef struct {
    guiyom_wayland_clipboard_t* owner;
    struct wl_data_source* proxy;
    char* text;
    size_t length;
} guiyom_wayland_clipboard_source_t;

typedef struct {
    struct wl_data_offer* proxy;
    int offers_utf8;
    int offers_plain;
} guiyom_wayland_clipboard_offer_t;

typedef struct {
    int fd;
    char* data;
    size_t length;
    size_t offset;
    int terminal;
} guiyom_wayland_clipboard_send_t;

struct guiyom_wayland_clipboard {
    void* ctx_ptr;
    struct wl_data_device_manager* manager;
    struct wl_data_device* data_device;
    guiyom_wayland_clipboard_offer_t* pending_offer;
    guiyom_wayland_clipboard_offer_t* selection_offer;
    guiyom_wayland_clipboard_source_t* current_source;
    int selection_known;
    int incoming_fd;
    char* incoming_data;
    size_t incoming_length;
    size_t incoming_capacity;
    int incoming_terminal;
    guiyom_wayland_clipboard_send_t outgoing[GUIYOM_WAYLAND_CLIPBOARD_SEND_SLOTS];
};

static int clipboard_mime_rank(const char* mime_type) {
    if (!mime_type) return 0;
    if (strcasecmp(mime_type, guiyom_clipboard_mime_utf8) == 0) return 2;
    if (strcasecmp(mime_type, guiyom_clipboard_mime_plain) == 0) return 1;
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

static int create_nonblocking_pipe(int fds[2]) {
    if (!fds) return -1;
    fds[0] = -1;
    fds[1] = -1;
    if (pipe(fds) != 0) return -1;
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

/*
 * A Wayland data-source send fd may be a pipe. A plain write to a closed pipe
 * can deliver process-fatal SIGPIPE, so block SIGPIPE only on this backend
 * thread around the nonblocking write. Consume only the signal generated by
 * this write, never a signal that was already pending for the host.
 */
static ssize_t clipboard_write_no_sigpipe(int fd, const void* data, size_t length) {
    sigset_t block_set;
    sigset_t old_set;
    sigset_t pending_set;
    struct timespec zero_timeout = {0, 0};
    ssize_t result;
    int saved_errno;
    int had_pending = 0;
    int mask_result;

    sigemptyset(&block_set);
    sigaddset(&block_set, SIGPIPE);
    mask_result = pthread_sigmask(SIG_BLOCK, &block_set, &old_set);
    if (mask_result != 0) {
        errno = mask_result;
        return -1;
    }

    if (sigpending(&pending_set) == 0) {
        had_pending = sigismember(&pending_set, SIGPIPE) > 0;
    }

    result = write(fd, data, length);
    saved_errno = errno;

    if (result < 0 && saved_errno == EPIPE && !had_pending) {
        int wait_result;
        do {
            wait_result = sigtimedwait(&block_set, NULL, &zero_timeout);
        } while (wait_result < 0 && errno == EINTR);
    }

    mask_result = pthread_sigmask(SIG_SETMASK, &old_set, NULL);
    if (mask_result != 0) {
        errno = mask_result;
        return -1;
    }

    errno = saved_errno;
    return result;
}

enum clipboard_proxy_disposal {
    CLIPBOARD_PROXY_ABANDON = 0,
    CLIPBOARD_PROXY_PROTOCOL = 1,
    CLIPBOARD_PROXY_LOCAL = 2
};

static void clipboard_offer_dispose(
    guiyom_wayland_clipboard_offer_t* offer, int destroy_proxy) {
    if (!offer) return;
    if (destroy_proxy && offer->proxy) {
        wl_proxy_set_user_data((struct wl_proxy*)offer->proxy, NULL);
        if (destroy_proxy == CLIPBOARD_PROXY_LOCAL)
            wl_proxy_destroy((struct wl_proxy*)offer->proxy);
        else
            wl_data_offer_destroy(offer->proxy);
    }
    offer->proxy = NULL;
    free(offer);
}

static void clipboard_source_dispose(
    guiyom_wayland_clipboard_source_t* source, int destroy_proxy) {
    if (!source) return;
    if (destroy_proxy && source->proxy) {
        wl_proxy_set_user_data((struct wl_proxy*)source->proxy, NULL);
        if (destroy_proxy == CLIPBOARD_PROXY_LOCAL)
            wl_proxy_destroy((struct wl_proxy*)source->proxy);
        else
            wl_data_source_destroy(source->proxy);
    }
    source->proxy = NULL;
    free(source->text);
    source->text = NULL;
    source->length = 0;
    free(source);
}

static void clipboard_incoming_release(guiyom_wayland_clipboard_t* state) {
    if (!state) return;
    if (state->incoming_fd >= 0) close(state->incoming_fd);
    state->incoming_fd = -1;
    free(state->incoming_data);
    state->incoming_data = NULL;
    state->incoming_length = 0;
    state->incoming_capacity = 0;
    state->incoming_terminal = GUIYOM_WAYLAND_CLIPBOARD_PROGRESS_PENDING;
}

static void clipboard_outgoing_release(
    guiyom_wayland_clipboard_t* state, unsigned slot) {
    guiyom_wayland_clipboard_send_t* transfer;

    if (!state || slot >= GUIYOM_WAYLAND_CLIPBOARD_SEND_SLOTS) return;
    transfer = &state->outgoing[slot];
    if (transfer->fd >= 0) close(transfer->fd);
    free(transfer->data);
    transfer->fd = -1;
    transfer->data = NULL;
    transfer->length = 0;
    transfer->offset = 0;
    transfer->terminal = GUIYOM_WAYLAND_CLIPBOARD_PROGRESS_PENDING;
}

void guiyom_wayland_clipboard_abort_transfers(void* state_ptr) {
    guiyom_wayland_clipboard_t* state =
        (guiyom_wayland_clipboard_t*)state_ptr;
    unsigned slot;

    if (!state) return;
    clipboard_incoming_release(state);
    for (slot = 0; slot < GUIYOM_WAYLAND_CLIPBOARD_SEND_SLOTS; ++slot) {
        clipboard_outgoing_release(state, slot);
    }
}

static void clipboard_detach_native(
    guiyom_wayland_clipboard_t* state, int destroy_proxy) {
    if (!state) return;

    clipboard_source_dispose(state->current_source, destroy_proxy);
    state->current_source = NULL;
    clipboard_offer_dispose(state->pending_offer, destroy_proxy);
    state->pending_offer = NULL;
    clipboard_offer_dispose(state->selection_offer, destroy_proxy);
    state->selection_offer = NULL;
    state->selection_known = 0;

    if (state->data_device) {
        if (destroy_proxy) {
            wl_proxy_set_user_data((struct wl_proxy*)state->data_device, NULL);
            if (destroy_proxy == CLIPBOARD_PROXY_LOCAL) {
                wl_proxy_destroy((struct wl_proxy*)state->data_device);
            } else if (wl_data_device_get_version(state->data_device) >=
                       WL_DATA_DEVICE_RELEASE_SINCE_VERSION) {
                wl_data_device_release(state->data_device);
            } else {
                wl_data_device_destroy(state->data_device);
            }
        }
        state->data_device = NULL;
    }
    state->manager = NULL;
}

static void clipboard_offer_mime(
    void* data, struct wl_data_offer* offer, const char* mime_type) {
    guiyom_wayland_clipboard_offer_t* item =
        (guiyom_wayland_clipboard_offer_t*)data;
    int rank;

    (void)offer;
    if (!item) return;
    rank = clipboard_mime_rank(mime_type);
    if (rank == 2) item->offers_utf8 = 1;
    if (rank == 1) item->offers_plain = 1;
}

static void clipboard_offer_source_actions(
    void* data, struct wl_data_offer* offer, uint32_t actions) {
    (void)data;
    (void)offer;
    (void)actions;
}

static void clipboard_offer_action(
    void* data, struct wl_data_offer* offer, uint32_t action) {
    (void)data;
    (void)offer;
    (void)action;
}

static const struct wl_data_offer_listener clipboard_offer_listener = {
    .offer = clipboard_offer_mime,
    .source_actions = clipboard_offer_source_actions,
    .action = clipboard_offer_action,
};

static void clipboard_source_target(
    void* data, struct wl_data_source* source, const char* mime_type) {
    (void)data;
    (void)source;
    (void)mime_type;
}

static void clipboard_source_send(
    void* data,
    struct wl_data_source* source_proxy,
    const char* mime_type,
    int32_t fd) {
    guiyom_wayland_clipboard_source_t* source =
        (guiyom_wayland_clipboard_source_t*)data;
    guiyom_wayland_clipboard_t* state;
    guiyom_wayland_clipboard_send_t* transfer = NULL;
    unsigned slot;

    (void)source_proxy;
    if (fd < 0) return;
    if (!source || !source->owner || clipboard_mime_rank(mime_type) == 0 ||
        source->length > GUIYOM_WAYLAND_CLIPBOARD_MAX_TEXT_BYTES) {
        close(fd);
        return;
    }

    if (source->length == 0) {
        close(fd);
        return;
    }
    if (set_fd_nonblocking_cloexec(fd) != 0) {
        close(fd);
        return;
    }

    state = source->owner;
    for (slot = 0; slot < GUIYOM_WAYLAND_CLIPBOARD_SEND_SLOTS; ++slot) {
        if (state->outgoing[slot].fd < 0) {
            transfer = &state->outgoing[slot];
            break;
        }
    }
    if (!transfer) {
        close(fd);
        return;
    }

    transfer->data = malloc(source->length);
    if (!transfer->data) {
        close(fd);
        return;
    }
    memcpy(transfer->data, source->text, source->length);
    transfer->fd = fd;
    transfer->length = source->length;
    transfer->offset = 0;
    transfer->terminal = GUIYOM_WAYLAND_CLIPBOARD_PROGRESS_PENDING;
}

static void clipboard_source_cancelled(
    void* data, struct wl_data_source* source_proxy) {
    guiyom_wayland_clipboard_source_t* source =
        (guiyom_wayland_clipboard_source_t*)data;
    guiyom_wayland_clipboard_t* state;

    (void)source_proxy;
    if (!source) return;
    state = source->owner;
    if (state && state->current_source == source) {
        state->current_source = NULL;
        guiyom_wayland_on_clipboard_changed(state->ctx_ptr);
    }
    clipboard_source_dispose(source, 1);
}

static void clipboard_source_dnd_drop(
    void* data, struct wl_data_source* source) {
    (void)data;
    (void)source;
}

static void clipboard_source_dnd_finished(
    void* data, struct wl_data_source* source) {
    (void)data;
    (void)source;
}

static void clipboard_source_action(
    void* data, struct wl_data_source* source, uint32_t action) {
    (void)data;
    (void)source;
    (void)action;
}

static const struct wl_data_source_listener clipboard_source_listener = {
    .target = clipboard_source_target,
    .send = clipboard_source_send,
    .cancelled = clipboard_source_cancelled,
    .dnd_drop_performed = clipboard_source_dnd_drop,
    .dnd_finished = clipboard_source_dnd_finished,
    .action = clipboard_source_action,
};

static void clipboard_device_data_offer(
    void* data,
    struct wl_data_device* data_device,
    struct wl_data_offer* id) {
    guiyom_wayland_clipboard_t* state =
        (guiyom_wayland_clipboard_t*)data;
    guiyom_wayland_clipboard_offer_t* offer;

    (void)data_device;
    if (!id) return;
    if (!state) {
        wl_data_offer_destroy(id);
        return;
    }
    offer = calloc(1, sizeof(*offer));
    if (!offer) {
        wl_data_offer_destroy(id);
        return;
    }
    offer->proxy = id;
    if (wl_data_offer_add_listener(id, &clipboard_offer_listener, offer) != 0) {
        wl_data_offer_destroy(id);
        free(offer);
        return;
    }

    clipboard_offer_dispose(state->pending_offer, 1);
    state->pending_offer = offer;
}

static void clipboard_device_enter(
    void* data,
    struct wl_data_device* data_device,
    uint32_t serial,
    struct wl_surface* surface,
    wl_fixed_t x,
    wl_fixed_t y,
    struct wl_data_offer* id) {
    guiyom_wayland_clipboard_t* state =
        (guiyom_wayland_clipboard_t*)data;

    (void)data_device;
    (void)serial;
    (void)surface;
    (void)x;
    (void)y;
    if (!state || !id) return;
    if (state->pending_offer && state->pending_offer->proxy == id) {
        clipboard_offer_dispose(state->pending_offer, 1);
        state->pending_offer = NULL;
    } else if (!state->selection_offer || state->selection_offer->proxy != id) {
        wl_data_offer_destroy(id);
    }
}

static void clipboard_device_leave(void* data, struct wl_data_device* device) {
    (void)data;
    (void)device;
}

static void clipboard_device_motion(
    void* data,
    struct wl_data_device* device,
    uint32_t time,
    wl_fixed_t x,
    wl_fixed_t y) {
    (void)data;
    (void)device;
    (void)time;
    (void)x;
    (void)y;
}

static void clipboard_device_drop(void* data, struct wl_data_device* device) {
    (void)data;
    (void)device;
}

static void clipboard_device_selection(
    void* data,
    struct wl_data_device* data_device,
    struct wl_data_offer* id) {
    guiyom_wayland_clipboard_t* state =
        (guiyom_wayland_clipboard_t*)data;
    guiyom_wayland_clipboard_offer_t* next = NULL;

    (void)data_device;
    if (!state) return;

    if (id && state->pending_offer && state->pending_offer->proxy == id) {
        next = state->pending_offer;
        state->pending_offer = NULL;
    } else if (id) {
        /* The protocol requires data_offer first. If local allocation failed,
         * reject the opaque offer instead of retaining an untracked proxy. */
        wl_data_offer_destroy(id);
    }

    clipboard_offer_dispose(state->selection_offer, 1);
    state->selection_offer = next;
    state->selection_known = 1;
    guiyom_wayland_on_clipboard_changed(state->ctx_ptr);
}

static const struct wl_data_device_listener clipboard_data_device_listener = {
    .data_offer = clipboard_device_data_offer,
    .enter = clipboard_device_enter,
    .leave = clipboard_device_leave,
    .motion = clipboard_device_motion,
    .drop = clipboard_device_drop,
    .selection = clipboard_device_selection,
};

void* guiyom_wayland_bind_data_device_manager(
    void* registry_ptr, uint32_t name, uint32_t advertised) {
    struct wl_registry* registry = (struct wl_registry*)registry_ptr;
    if (!registry || advertised == 0) return NULL;
    return wl_registry_bind(
        registry,
        name,
        &wl_data_device_manager_interface,
        guiyom_wayland_bound_version(advertised, 3));
}

void guiyom_wayland_data_device_manager_destroy(void* manager_ptr) {
    struct wl_data_device_manager* manager =
        (struct wl_data_device_manager*)manager_ptr;
    if (manager) wl_data_device_manager_destroy(manager);
}

void* guiyom_wayland_clipboard_create(void* ctx_ptr) {
    guiyom_wayland_clipboard_t* state;
    unsigned slot;

    if (!ctx_ptr) return NULL;
    state = calloc(1, sizeof(*state));
    if (!state) return NULL;
    state->ctx_ptr = ctx_ptr;
    state->incoming_fd = -1;
    for (slot = 0; slot < GUIYOM_WAYLAND_CLIPBOARD_SEND_SLOTS; ++slot) {
        state->outgoing[slot].fd = -1;
    }
    return state;
}

int guiyom_wayland_clipboard_attach(
    void* state_ptr, void* manager_ptr, void* seat_ptr) {
    guiyom_wayland_clipboard_t* state =
        (guiyom_wayland_clipboard_t*)state_ptr;
    struct wl_data_device_manager* manager =
        (struct wl_data_device_manager*)manager_ptr;
    struct wl_seat* seat = (struct wl_seat*)seat_ptr;

    if (!state || !manager || !seat) return -1;
    if (state->data_device) return 0;

    state->manager = manager;
    state->data_device = wl_data_device_manager_get_data_device(manager, seat);
    if (!state->data_device) {
        state->manager = NULL;
        return -1;
    }
    if (wl_data_device_add_listener(
            state->data_device, &clipboard_data_device_listener, state) != 0) {
        if (wl_data_device_get_version(state->data_device) >=
            WL_DATA_DEVICE_RELEASE_SINCE_VERSION) {
            wl_data_device_release(state->data_device);
        } else {
            wl_data_device_destroy(state->data_device);
        }
        state->data_device = NULL;
        state->manager = NULL;
        return -1;
    }
    state->selection_known = 0;
    return 0;
}

void guiyom_wayland_clipboard_detach(void* state_ptr) {
    clipboard_detach_native((guiyom_wayland_clipboard_t*)state_ptr, 1);
}

void guiyom_wayland_clipboard_destroy(void* state_ptr) {
    guiyom_wayland_clipboard_t* state =
        (guiyom_wayland_clipboard_t*)state_ptr;
    if (!state) return;
    clipboard_detach_native(state, 1);
    guiyom_wayland_clipboard_abort_transfers(state);
    free(state);
}

void guiyom_wayland_clipboard_abandon(void* state_ptr) {
    guiyom_wayland_clipboard_t* state =
        (guiyom_wayland_clipboard_t*)state_ptr;
    if (!state) return;
    clipboard_detach_native(state, 0);
    guiyom_wayland_clipboard_abort_transfers(state);
    free(state);
}

void guiyom_wayland_clipboard_destroy_local(void* state_ptr) {
    guiyom_wayland_clipboard_t* state =
        (guiyom_wayland_clipboard_t*)state_ptr;
    if (!state) return;
    clipboard_detach_native(state, CLIPBOARD_PROXY_LOCAL);
    guiyom_wayland_clipboard_abort_transfers(state);
    free(state);
}

void guiyom_wayland_clipboard_set_keyboard_focus(void* state_ptr, int focused) {
    guiyom_wayland_clipboard_t* state =
        (guiyom_wayland_clipboard_t*)state_ptr;
    if (!state || focused) return;
    clipboard_offer_dispose(state->selection_offer, 1);
    state->selection_offer = NULL;
    clipboard_offer_dispose(state->pending_offer, 1);
    state->pending_offer = NULL;
    state->selection_known = 0;
}

int guiyom_wayland_clipboard_set_text(
    void* state_ptr,
    const void* text_ptr,
    size_t length,
    uint32_t serial) {
    guiyom_wayland_clipboard_t* state =
        (guiyom_wayland_clipboard_t*)state_ptr;
    guiyom_wayland_clipboard_source_t* source;
    guiyom_wayland_clipboard_source_t* previous;

    if (!state || !state->data_device) {
        return GUIYOM_WAYLAND_CLIPBOARD_SET_UNAVAILABLE;
    }
    if (length > GUIYOM_WAYLAND_CLIPBOARD_MAX_TEXT_BYTES ||
        (length > 0 && !text_ptr)) {
        return GUIYOM_WAYLAND_CLIPBOARD_SET_RESOURCE_LIMIT;
    }

    source = calloc(1, sizeof(*source));
    if (!source) return GUIYOM_WAYLAND_CLIPBOARD_SET_RESOURCE_LIMIT;
    source->owner = state;
    source->length = length;
    if (length > 0) {
        source->text = malloc(length);
        if (!source->text) {
            free(source);
            return GUIYOM_WAYLAND_CLIPBOARD_SET_RESOURCE_LIMIT;
        }
        memcpy(source->text, text_ptr, length);
    }
    if (!state->manager) {
        clipboard_source_dispose(source, 0);
        return GUIYOM_WAYLAND_CLIPBOARD_SET_UNAVAILABLE;
    }
    source->proxy = wl_data_device_manager_create_data_source(state->manager);
    if (!source->proxy) {
        clipboard_source_dispose(source, 0);
        return GUIYOM_WAYLAND_CLIPBOARD_SET_EXTERNAL_FAILURE;
    }
    if (wl_data_source_add_listener(
            source->proxy, &clipboard_source_listener, source) != 0) {
        wl_data_source_destroy(source->proxy);
        source->proxy = NULL;
        clipboard_source_dispose(source, 0);
        return GUIYOM_WAYLAND_CLIPBOARD_SET_EXTERNAL_FAILURE;
    }
    wl_data_source_offer(source->proxy, guiyom_clipboard_mime_utf8);
    wl_data_source_offer(source->proxy, guiyom_clipboard_mime_plain);

    previous = state->current_source;
    state->current_source = source;
    wl_data_device_set_selection(state->data_device, source->proxy, serial);
    clipboard_source_dispose(previous, 1);
    return GUIYOM_WAYLAND_CLIPBOARD_SET_APPLIED;
}

int guiyom_wayland_clipboard_clear_own(void* state_ptr, uint32_t serial) {
    guiyom_wayland_clipboard_t* state =
        (guiyom_wayland_clipboard_t*)state_ptr;
    guiyom_wayland_clipboard_source_t* previous;

    if (!state || !state->data_device) {
        return GUIYOM_WAYLAND_CLIPBOARD_SET_UNAVAILABLE;
    }
    if (!state->current_source) {
        return GUIYOM_WAYLAND_CLIPBOARD_CLEAR_NO_OWNERSHIP;
    }

    wl_data_device_set_selection(state->data_device, NULL, serial);
    previous = state->current_source;
    state->current_source = NULL;
    clipboard_source_dispose(previous, 1);
    return GUIYOM_WAYLAND_CLIPBOARD_SET_APPLIED;
}

int guiyom_wayland_clipboard_owns_selection(void* state_ptr) {
    guiyom_wayland_clipboard_t* state =
        (guiyom_wayland_clipboard_t*)state_ptr;
    return state && state->current_source ? 1 : 0;
}

int guiyom_wayland_clipboard_begin_receive(void* state_ptr) {
    guiyom_wayland_clipboard_t* state =
        (guiyom_wayland_clipboard_t*)state_ptr;
    const char* mime_type;
    int fds[2];

    if (!state || !state->data_device || !state->selection_known) {
        return GUIYOM_WAYLAND_CLIPBOARD_RECEIVE_UNAVAILABLE;
    }
    if (state->incoming_fd >= 0) {
        return GUIYOM_WAYLAND_CLIPBOARD_RECEIVE_EXTERNAL_FAILURE;
    }
    if (!state->selection_offer) {
        return GUIYOM_WAYLAND_CLIPBOARD_RECEIVE_NO_TEXT;
    }

    if (state->selection_offer->offers_utf8) {
        mime_type = guiyom_clipboard_mime_utf8;
    } else if (state->selection_offer->offers_plain) {
        mime_type = guiyom_clipboard_mime_plain;
    } else {
        return GUIYOM_WAYLAND_CLIPBOARD_RECEIVE_NO_TEXT;
    }

    if (create_nonblocking_pipe(fds) != 0) {
        return GUIYOM_WAYLAND_CLIPBOARD_RECEIVE_EXTERNAL_FAILURE;
    }

    state->incoming_fd = fds[0];
    state->incoming_length = 0;
    state->incoming_capacity = 0;
    state->incoming_terminal = GUIYOM_WAYLAND_CLIPBOARD_PROGRESS_PENDING;
    free(state->incoming_data);
    state->incoming_data = NULL;

    wl_data_offer_receive(state->selection_offer->proxy, mime_type, fds[1]);
    close(fds[1]);
    return GUIYOM_WAYLAND_CLIPBOARD_RECEIVE_STARTED;
}

int guiyom_wayland_clipboard_incoming_fd(void* state_ptr) {
    guiyom_wayland_clipboard_t* state =
        (guiyom_wayland_clipboard_t*)state_ptr;
    return state ? state->incoming_fd : -1;
}

static int clipboard_incoming_reserve(
    guiyom_wayland_clipboard_t* state, size_t needed) {
    size_t capacity;
    char* replacement;

    if (!state || needed > GUIYOM_WAYLAND_CLIPBOARD_MAX_TEXT_BYTES) return -1;
    if (needed <= state->incoming_capacity) return 0;

    capacity = state->incoming_capacity ? state->incoming_capacity : 4096U;
    while (capacity < needed) {
        if (capacity >= GUIYOM_WAYLAND_CLIPBOARD_MAX_TEXT_BYTES / 2U) {
            capacity = GUIYOM_WAYLAND_CLIPBOARD_MAX_TEXT_BYTES;
            break;
        }
        capacity *= 2U;
    }
    replacement = realloc(state->incoming_data, capacity);
    if (!replacement) return -1;
    state->incoming_data = replacement;
    state->incoming_capacity = capacity;
    return 0;
}

int guiyom_wayland_clipboard_incoming_progress(void* state_ptr) {
    guiyom_wayland_clipboard_t* state =
        (guiyom_wayland_clipboard_t*)state_ptr;
    unsigned char chunk[GUIYOM_WAYLAND_CLIPBOARD_IO_CHUNK];
    unsigned work = 0;
    unsigned interrupted = 0;

    if (!state || state->incoming_fd < 0) {
        return GUIYOM_WAYLAND_CLIPBOARD_PROGRESS_EXTERNAL_FAILURE;
    }
    if (state->incoming_terminal != GUIYOM_WAYLAND_CLIPBOARD_PROGRESS_PENDING) {
        return state->incoming_terminal;
    }

    while (work < GUIYOM_WAYLAND_CLIPBOARD_IO_BUDGET) {
        ssize_t count = read(state->incoming_fd, chunk, sizeof(chunk));
        if (count > 0) {
            size_t amount = (size_t)count;
            if (amount > GUIYOM_WAYLAND_CLIPBOARD_MAX_TEXT_BYTES -
                    state->incoming_length ||
                clipboard_incoming_reserve(
                    state, state->incoming_length + amount) != 0) {
                state->incoming_terminal =
                    GUIYOM_WAYLAND_CLIPBOARD_PROGRESS_RESOURCE_LIMIT;
                return state->incoming_terminal;
            }
            memcpy(state->incoming_data + state->incoming_length, chunk, amount);
            state->incoming_length += amount;
            ++work;
            continue;
        }
        if (count == 0) {
            state->incoming_terminal =
                GUIYOM_WAYLAND_CLIPBOARD_PROGRESS_COMPLETE;
            return state->incoming_terminal;
        }
        if (errno == EAGAIN || errno == EWOULDBLOCK) {
            return GUIYOM_WAYLAND_CLIPBOARD_PROGRESS_PENDING;
        }
        if (errno == EINTR && interrupted++ < 8U) continue;
        state->incoming_terminal =
            GUIYOM_WAYLAND_CLIPBOARD_PROGRESS_EXTERNAL_FAILURE;
        return state->incoming_terminal;
    }
    return GUIYOM_WAYLAND_CLIPBOARD_PROGRESS_PENDING;
}

const void* guiyom_wayland_clipboard_incoming_data(void* state_ptr) {
    guiyom_wayland_clipboard_t* state =
        (guiyom_wayland_clipboard_t*)state_ptr;
    return state ? state->incoming_data : NULL;
}

size_t guiyom_wayland_clipboard_incoming_length(void* state_ptr) {
    guiyom_wayland_clipboard_t* state =
        (guiyom_wayland_clipboard_t*)state_ptr;
    return state ? state->incoming_length : 0;
}

void guiyom_wayland_clipboard_incoming_release(void* state_ptr) {
    clipboard_incoming_release((guiyom_wayland_clipboard_t*)state_ptr);
}

int guiyom_wayland_clipboard_outgoing_fd(void* state_ptr, unsigned slot) {
    guiyom_wayland_clipboard_t* state =
        (guiyom_wayland_clipboard_t*)state_ptr;
    if (!state || slot >= GUIYOM_WAYLAND_CLIPBOARD_SEND_SLOTS) return -1;
    return state->outgoing[slot].fd;
}

int guiyom_wayland_clipboard_outgoing_progress(void* state_ptr, unsigned slot) {
    guiyom_wayland_clipboard_t* state =
        (guiyom_wayland_clipboard_t*)state_ptr;
    guiyom_wayland_clipboard_send_t* transfer;
    unsigned work = 0;
    unsigned interrupted = 0;

    if (!state || slot >= GUIYOM_WAYLAND_CLIPBOARD_SEND_SLOTS) {
        return GUIYOM_WAYLAND_CLIPBOARD_PROGRESS_EXTERNAL_FAILURE;
    }
    transfer = &state->outgoing[slot];
    if (transfer->fd < 0) {
        return GUIYOM_WAYLAND_CLIPBOARD_PROGRESS_EXTERNAL_FAILURE;
    }
    if (transfer->terminal != GUIYOM_WAYLAND_CLIPBOARD_PROGRESS_PENDING) {
        return transfer->terminal;
    }

    while (work < GUIYOM_WAYLAND_CLIPBOARD_IO_BUDGET &&
           transfer->offset < transfer->length) {
        size_t remaining = transfer->length - transfer->offset;
        size_t amount = remaining < GUIYOM_WAYLAND_CLIPBOARD_IO_CHUNK ?
            remaining : GUIYOM_WAYLAND_CLIPBOARD_IO_CHUNK;
        ssize_t count = clipboard_write_no_sigpipe(
            transfer->fd, transfer->data + transfer->offset, amount);
        if (count > 0) {
            transfer->offset += (size_t)count;
            ++work;
            continue;
        }
        if (count < 0 && (errno == EAGAIN || errno == EWOULDBLOCK)) {
            return GUIYOM_WAYLAND_CLIPBOARD_PROGRESS_PENDING;
        }
        if (count < 0 && errno == EINTR && interrupted++ < 8U) continue;
        transfer->terminal = GUIYOM_WAYLAND_CLIPBOARD_PROGRESS_EXTERNAL_FAILURE;
        return transfer->terminal;
    }

    if (transfer->offset == transfer->length) {
        transfer->terminal = GUIYOM_WAYLAND_CLIPBOARD_PROGRESS_COMPLETE;
        return transfer->terminal;
    }
    return GUIYOM_WAYLAND_CLIPBOARD_PROGRESS_PENDING;
}

void guiyom_wayland_clipboard_outgoing_release(void* state_ptr, unsigned slot) {
    clipboard_outgoing_release(
        (guiyom_wayland_clipboard_t*)state_ptr, slot);
}

int guiyom_wayland_clipboard_input_press_supplies_serial_for_test(int pressed) {
    return clipboard_input_press_supplies_serial(pressed);
}

int guiyom_wayland_clipboard_pointer_press_supplies_serial_for_test(
    int pressed, int client_content) {
    return clipboard_pointer_press_supplies_serial(pressed, client_content);
}

int guiyom_wayland_clipboard_mime_rank_for_test(const char* mime_type) {
    return clipboard_mime_rank(mime_type);
}

uint32_t guiyom_wayland_clipboard_send_slot_count_for_test(void) {
    return GUIYOM_WAYLAND_CLIPBOARD_SEND_SLOTS;
}

uint32_t guiyom_wayland_clipboard_max_text_bytes_for_test(void) {
    return GUIYOM_WAYLAND_CLIPBOARD_MAX_TEXT_BYTES;
}

int guiyom_wayland_clipboard_safe_write_closed_pipe_for_test(void) {
    int fds[2];
    const char byte = 'x';
    ssize_t result;
    int saved_errno;

    if (create_nonblocking_pipe(fds) != 0) return 0;
    close(fds[0]);
    result = clipboard_write_no_sigpipe(fds[1], &byte, 1);
    saved_errno = errno;
    close(fds[1]);
    return result < 0 && saved_errno == EPIPE ? 1 : 0;
}

/* Narrow opaque-owner test access, like the callback probes above. These valid
 * local proxies have no server protocol role; only local retirement is tested.
 * Call exclusively after the real owned backend task/source boundary. */
int guiyom_wayland_owned_optional_proxies_for_test(
    void* factory_ptr, void* input_ptr, void* window_ptr, void** clipboard_ptr,
    void** cursor_manager_ptr, void** data_manager_ptr, unsigned limit) {
    struct wl_proxy* factory = (struct wl_proxy*)factory_ptr;
    guiyom_wayland_input_t* input = input_ptr;
    guiyom_wayland_window_t* window = window_ptr;
    guiyom_wayland_clipboard_t* clipboard;
    unsigned created = 0;
    if (!factory || !input || !window || !clipboard_ptr ||
        !cursor_manager_ptr || !data_manager_ptr ||
        *clipboard_ptr || *cursor_manager_ptr || *data_manager_ptr) return -1;
#define LOCAL_PROXY(field, type) do {     if (created == limit) return 0;     if (field) return -1;     field = (void*)wl_proxy_create(factory, &type##_interface);     if (!field) return -1;     ++created; } while (0)
    LOCAL_PROXY(*cursor_manager_ptr, wp_cursor_shape_manager_v1);
    input->cursor_shape_manager = *cursor_manager_ptr;
    LOCAL_PROXY(input->cursor_shape_device, wp_cursor_shape_device_v1);
    LOCAL_PROXY(input->keyboard, wl_keyboard);
    LOCAL_PROXY(window->viewport, wp_viewport);
    LOCAL_PROXY(window->fractional_scale, wp_fractional_scale_v1);
    LOCAL_PROXY(window->decoration, zxdg_toplevel_decoration_v1);
    LOCAL_PROXY(*data_manager_ptr, wl_data_device_manager);
    if (created == limit) return 0;
    clipboard = guiyom_wayland_clipboard_create(input->ctx_ptr);
    if (!clipboard) return -1;
    *clipboard_ptr = clipboard; /* publish owner before later fallible work */
    clipboard->manager = *data_manager_ptr;
    LOCAL_PROXY(clipboard->data_device, wl_data_device);
    if (created == limit) return 0;
    clipboard->current_source = calloc(1, sizeof(*clipboard->current_source));
    if (!clipboard->current_source) return -1;
    clipboard->current_source->owner = clipboard;
    LOCAL_PROXY(clipboard->current_source->proxy, wl_data_source);
    if (created == limit) return 0;
    clipboard->pending_offer = calloc(1, sizeof(*clipboard->pending_offer));
    if (!clipboard->pending_offer) return -1;
    LOCAL_PROXY(clipboard->pending_offer->proxy, wl_data_offer);
    if (created == limit) return 0;
    clipboard->selection_offer = calloc(1, sizeof(*clipboard->selection_offer));
    if (!clipboard->selection_offer) return -1;
    LOCAL_PROXY(clipboard->selection_offer->proxy, wl_data_offer);
#undef LOCAL_PROXY
    return 0;
}

int guiyom_wayland_owned_proxy_addresses_for_test(
    void* input_ptr, void* window_ptr, void* clipboard_ptr,
    void** output, unsigned capacity) {
    guiyom_wayland_input_t* input = input_ptr;
    guiyom_wayland_window_t* window = window_ptr;
    guiyom_wayland_clipboard_t* clipboard = clipboard_ptr;
    unsigned count = 0;
    if (!output) return -1;
#define EXPECT_PROXY(proxy) do {     if (proxy) { if (count == capacity) return -1; output[count++] = proxy; } } while (0)
    if (input) {
        EXPECT_PROXY(input->keyboard);
        EXPECT_PROXY(input->pointer);
        EXPECT_PROXY(input->cursor_shape_device);
    }
    if (window) {
        EXPECT_PROXY(window->viewport);
        EXPECT_PROXY(window->fractional_scale);
        EXPECT_PROXY(window->decoration);
        EXPECT_PROXY(window->xdg_toplevel);
        EXPECT_PROXY(window->xdg_surface);
    }
    if (clipboard) {
        EXPECT_PROXY(clipboard->data_device);
        if (clipboard->current_source) EXPECT_PROXY(clipboard->current_source->proxy);
        if (clipboard->pending_offer) EXPECT_PROXY(clipboard->pending_offer->proxy);
        if (clipboard->selection_offer) EXPECT_PROXY(clipboard->selection_offer->proxy);
    }
#undef EXPECT_PROXY
    return (int)count;
}
