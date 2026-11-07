/* ========================================================================== */
/* guiyom-xcb-usable-area.c                                                   */
/* Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>                       */
/* STRICTLY CONFIDENTIAL & PROPRIETARY                                        */
/* ========================================================================== */
#include <limits.h>
#include <stdint.h>
#include <stdlib.h>
#include <xcb/randr.h>
#include <xcb/xcb.h>

#if defined(__GNUC__) || defined(__clang__)
#define GUIYOM_INTERNAL __attribute__((visibility("hidden")))
#else
#define GUIYOM_INTERNAL
#endif

#define GUIYOM_AREA_AVAILABLE 0
#define GUIYOM_AREA_UNAVAILABLE 1
#define GUIYOM_AREA_UNSUPPORTED 2
#define GUIYOM_AREA_FAILED 3
#define GUIYOM_MAX_MONITORS 256U

static int
contains_point(const xcb_randr_monitor_info_t *monitor, int32_t x, int32_t y)
{
  int64_t left;
  int64_t top;
  int64_t right;
  int64_t bottom;

  if (monitor == NULL || monitor->width == 0U || monitor->height == 0U) {
    return 0;
  }

  left = (int64_t)monitor->x;
  top = (int64_t)monitor->y;
  right = left + (int64_t)monitor->width;
  bottom = top + (int64_t)monitor->height;
  return (int64_t)x >= left && (int64_t)x < right &&
         (int64_t)y >= top && (int64_t)y < bottom;
}

GUIYOM_INTERNAL int
guiyom_xcb_query_usable_area(xcb_connection_t *connection,
                             xcb_window_t root,
                             xcb_atom_t workarea_atom,
                             xcb_atom_t current_desktop_atom,
                             int32_t point_x,
                             int32_t point_y,
                             int32_t *area_x,
                             int32_t *area_y,
                             uint32_t *area_width,
                             uint32_t *area_height)
{
  const xcb_query_extension_reply_t *extension;
  xcb_get_property_cookie_t desktop_cookie;
  xcb_get_property_reply_t *desktop_reply = NULL;
  xcb_generic_error_t *desktop_error = NULL;
  const uint32_t *desktop_value;
  uint32_t desktop;
  uint32_t workarea_offset;
  xcb_randr_get_monitors_cookie_t monitors_cookie;
  xcb_get_property_cookie_t workarea_cookie;
  xcb_randr_get_monitors_reply_t *monitors_reply = NULL;
  xcb_get_property_reply_t *workarea_reply = NULL;
  xcb_generic_error_t *monitors_error = NULL;
  xcb_generic_error_t *workarea_error = NULL;
  xcb_randr_monitor_info_iterator_t iterator;
  const xcb_randr_monitor_info_t *selected = NULL;
  int selected_primary = 0;
  const uint32_t *workarea;
  int64_t monitor_left;
  int64_t monitor_top;
  int64_t monitor_right;
  int64_t monitor_bottom;
  int64_t work_left;
  int64_t work_top;
  int64_t work_right;
  int64_t work_bottom;
  int64_t left;
  int64_t top;
  int64_t right;
  int64_t bottom;
  int result = GUIYOM_AREA_FAILED;

  if (connection == NULL || root == XCB_WINDOW_NONE ||
      workarea_atom == XCB_ATOM_NONE ||
      current_desktop_atom == XCB_ATOM_NONE || area_x == NULL ||
      area_y == NULL || area_width == NULL || area_height == NULL) {
    return GUIYOM_AREA_FAILED;
  }

  *area_x = 0;
  *area_y = 0;
  *area_width = 0;
  *area_height = 0;

  if (xcb_connection_has_error(connection) != 0) {
    return GUIYOM_AREA_FAILED;
  }

  extension = xcb_get_extension_data(connection, &xcb_randr_id);
  if (extension == NULL) {
    return GUIYOM_AREA_FAILED;
  }
  if (!extension->present) {
    return GUIYOM_AREA_UNSUPPORTED;
  }

  desktop_cookie = xcb_get_property(connection, 0, root,
                                    current_desktop_atom, XCB_ATOM_CARDINAL,
                                    0, 1);
  desktop_reply = xcb_get_property_reply(connection, desktop_cookie,
                                         &desktop_error);
  if (desktop_error != NULL) {
    goto cleanup;
  }
  if (desktop_reply == NULL) {
    result = GUIYOM_AREA_FAILED;
    goto cleanup;
  }
  if (desktop_reply->type != XCB_ATOM_CARDINAL ||
      desktop_reply->format != 32 ||
      xcb_get_property_value_length(desktop_reply) < (int)sizeof(uint32_t)) {
    result = GUIYOM_AREA_UNAVAILABLE;
    goto cleanup;
  }

  desktop_value = (const uint32_t *)xcb_get_property_value(desktop_reply);
  if (desktop_value == NULL || desktop_value[0] > UINT32_MAX / 4U) {
    result = GUIYOM_AREA_UNAVAILABLE;
    goto cleanup;
  }
  desktop = desktop_value[0];
  workarea_offset = desktop * 4U;

  monitors_cookie = xcb_randr_get_monitors(connection, root, 1);
  workarea_cookie = xcb_get_property(connection, 0, root, workarea_atom,
                                    XCB_ATOM_CARDINAL, workarea_offset, 4);

  monitors_reply = xcb_randr_get_monitors_reply(connection, monitors_cookie,
                                                 &monitors_error);
  workarea_reply = xcb_get_property_reply(connection, workarea_cookie,
                                          &workarea_error);

  if (monitors_error != NULL) {
    result = monitors_error->error_code == XCB_REQUEST
               ? GUIYOM_AREA_UNSUPPORTED
               : GUIYOM_AREA_FAILED;
    goto cleanup;
  }
  if (workarea_error != NULL) {
    result = GUIYOM_AREA_FAILED;
    goto cleanup;
  }
  if (monitors_reply == NULL || workarea_reply == NULL) {
    result = GUIYOM_AREA_FAILED;
    goto cleanup;
  }
  if (monitors_reply->nMonitors == 0U) {
    result = GUIYOM_AREA_UNAVAILABLE;
    goto cleanup;
  }
  if (monitors_reply->nMonitors > GUIYOM_MAX_MONITORS) {
    result = GUIYOM_AREA_FAILED;
    goto cleanup;
  }
  if (workarea_reply->type != XCB_ATOM_CARDINAL ||
      workarea_reply->format != 32 ||
      xcb_get_property_value_length(workarea_reply) <
        (int)(4U * sizeof(uint32_t))) {
    result = GUIYOM_AREA_UNAVAILABLE;
    goto cleanup;
  }

  iterator = xcb_randr_get_monitors_monitors_iterator(monitors_reply);
  while (iterator.rem > 0 && iterator.data != NULL) {
    if (contains_point(iterator.data, point_x, point_y) &&
        (selected == NULL || (!selected_primary && iterator.data->primary))) {
      selected = iterator.data;
      selected_primary = iterator.data->primary != 0;
    }
    xcb_randr_monitor_info_next(&iterator);
  }
  if (selected == NULL) {
    result = GUIYOM_AREA_UNAVAILABLE;
    goto cleanup;
  }

  workarea = (const uint32_t *)xcb_get_property_value(workarea_reply);
  if (workarea == NULL || workarea[2] == 0U || workarea[3] == 0U) {
    result = GUIYOM_AREA_UNAVAILABLE;
    goto cleanup;
  }

  monitor_left = (int64_t)selected->x;
  monitor_top = (int64_t)selected->y;
  monitor_right = monitor_left + (int64_t)selected->width;
  monitor_bottom = monitor_top + (int64_t)selected->height;
  work_left = (int64_t)workarea[0];
  work_top = (int64_t)workarea[1];
  work_right = work_left + (int64_t)workarea[2];
  work_bottom = work_top + (int64_t)workarea[3];

  left = monitor_left > work_left ? monitor_left : work_left;
  top = monitor_top > work_top ? monitor_top : work_top;
  right = monitor_right < work_right ? monitor_right : work_right;
  bottom = monitor_bottom < work_bottom ? monitor_bottom : work_bottom;
  if (right <= left || bottom <= top || left < INT32_MIN ||
      left > INT32_MAX || top < INT32_MIN || top > INT32_MAX ||
      (uint64_t)(right - left) > UINT32_MAX ||
      (uint64_t)(bottom - top) > UINT32_MAX) {
    result = GUIYOM_AREA_UNAVAILABLE;
    goto cleanup;
  }

  *area_x = (int32_t)left;
  *area_y = (int32_t)top;
  *area_width = (uint32_t)(right - left);
  *area_height = (uint32_t)(bottom - top);
  result = GUIYOM_AREA_AVAILABLE;

cleanup:
  free(desktop_error);
  free(desktop_reply);
  free(monitors_error);
  free(monitors_reply);
  free(workarea_error);
  free(workarea_reply);
  return result;
}


/* Observe the current server extent after preceding resize requests, not the
 * asynchronously delivered ConfigureNotify cache. Output is unchanged on failure. */
GUIYOM_INTERNAL int
guiyom_xcb_query_window_extent(xcb_connection_t *connection, xcb_window_t window,
                               xcb_window_t root, uint32_t *width, uint32_t *height)
{
  xcb_generic_error_t *error = NULL;
  xcb_get_geometry_reply_t *reply;
  uint32_t w, h;
  if (!connection || !window || !root || !width || !height)
    return GUIYOM_AREA_FAILED;
  reply = xcb_get_geometry_reply(connection, xcb_get_geometry(connection, window),
                                 &error);
  if (error || !reply) {
    free(error);
    free(reply);
    return GUIYOM_AREA_FAILED;
  }
  if (reply->root != root || reply->width == 0 || reply->height == 0) {
    free(reply);
    return GUIYOM_AREA_UNAVAILABLE;
  }
  w = (uint32_t)reply->width + 2U * (uint32_t)reply->border_width;
  h = (uint32_t)reply->height + 2U * (uint32_t)reply->border_width;
  free(reply);
  *width = w;
  *height = h;
  return GUIYOM_AREA_AVAILABLE;
}
