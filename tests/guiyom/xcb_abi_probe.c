/* ========================================================================== */
/* xcb_abi_probe.c                                                            */
/* Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>                       */
/* STRICTLY CONFIDENTIAL & PROPRIETARY                                        */
/* ========================================================================== */
#include <stddef.h>
#include <stdint.h>
#include <xcb/sync.h>
#include <xcb/xcb.h>
#include <xcb/xcbext.h>
#include <xcb/xproto.h>
#include <xcb/xkb.h>

#define ABI_SIZE_FUNCTION(name, type)                 \
  size_t guiyom_xcb_abi_sizeof_##name(void)           \
  {                                                    \
    return sizeof(type);                               \
  }

ABI_SIZE_FUNCTION(generic_event, xcb_generic_event_t)
ABI_SIZE_FUNCTION(generic_error, xcb_generic_error_t)
ABI_SIZE_FUNCTION(intern_atom_reply, xcb_intern_atom_reply_t)
ABI_SIZE_FUNCTION(get_geometry_cookie, xcb_get_geometry_cookie_t)
ABI_SIZE_FUNCTION(get_geometry_reply, xcb_get_geometry_reply_t)
ABI_SIZE_FUNCTION(get_window_attributes_cookie,
                  xcb_get_window_attributes_cookie_t)
ABI_SIZE_FUNCTION(get_window_attributes_reply,
                  xcb_get_window_attributes_reply_t)
ABI_SIZE_FUNCTION(get_selection_owner_reply,
                  xcb_get_selection_owner_reply_t)
ABI_SIZE_FUNCTION(get_property_reply, xcb_get_property_reply_t)
ABI_SIZE_FUNCTION(void_cookie, xcb_void_cookie_t)
ABI_SIZE_FUNCTION(expose_event, xcb_expose_event_t)
ABI_SIZE_FUNCTION(client_message_event, xcb_client_message_event_t)
ABI_SIZE_FUNCTION(button_press_event, xcb_button_press_event_t)
ABI_SIZE_FUNCTION(motion_notify_event, xcb_motion_notify_event_t)
ABI_SIZE_FUNCTION(crossing_event, xcb_enter_notify_event_t)
ABI_SIZE_FUNCTION(focus_in_event, xcb_focus_in_event_t)
ABI_SIZE_FUNCTION(destroy_notify_event, xcb_destroy_notify_event_t)
ABI_SIZE_FUNCTION(property_notify_event, xcb_property_notify_event_t)
ABI_SIZE_FUNCTION(map_notify_event, xcb_map_notify_event_t)
ABI_SIZE_FUNCTION(configure_notify_event, xcb_configure_notify_event_t)
ABI_SIZE_FUNCTION(screen, xcb_screen_t)
ABI_SIZE_FUNCTION(screen_iterator, xcb_screen_iterator_t)
ABI_SIZE_FUNCTION(extension, xcb_extension_t)
ABI_SIZE_FUNCTION(query_extension_reply, xcb_query_extension_reply_t)
ABI_SIZE_FUNCTION(sync_int64, xcb_sync_int64_t)
ABI_SIZE_FUNCTION(sync_initialize_cookie, xcb_sync_initialize_cookie_t)
ABI_SIZE_FUNCTION(sync_initialize_reply, xcb_sync_initialize_reply_t)
ABI_SIZE_FUNCTION(xkb_per_client_flags_cookie,
                  xcb_xkb_per_client_flags_cookie_t)
ABI_SIZE_FUNCTION(xkb_per_client_flags_reply,
                  xcb_xkb_per_client_flags_reply_t)
ABI_SIZE_FUNCTION(xkb_get_state_cookie, xcb_xkb_get_state_cookie_t)
ABI_SIZE_FUNCTION(xkb_get_state_reply, xcb_xkb_get_state_reply_t)
ABI_SIZE_FUNCTION(query_keymap_cookie, xcb_query_keymap_cookie_t)
ABI_SIZE_FUNCTION(query_keymap_reply, xcb_query_keymap_reply_t)
ABI_SIZE_FUNCTION(xkb_state_notify_event, xcb_xkb_state_notify_event_t)

uint16_t guiyom_xcb_abi_config_window_x(void)
{
  return XCB_CONFIG_WINDOW_X;
}

uint16_t guiyom_xcb_abi_config_window_y(void)
{
  return XCB_CONFIG_WINDOW_Y;
}

uint32_t guiyom_xcb_abi_substructure_notify(void)
{
  return XCB_EVENT_MASK_SUBSTRUCTURE_NOTIFY;
}

uint32_t guiyom_xcb_abi_substructure_redirect(void)
{
  return XCB_EVENT_MASK_SUBSTRUCTURE_REDIRECT;
}

uint8_t guiyom_xcb_abi_sync_major_version(void)
{
  return XCB_SYNC_MAJOR_VERSION;
}

uint8_t guiyom_xcb_abi_sync_minor_version(void)
{
  return XCB_SYNC_MINOR_VERSION;
}
