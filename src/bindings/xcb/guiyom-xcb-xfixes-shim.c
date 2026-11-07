/* ========================================================================== */
/* guiyom-xcb-xfixes-shim.c                                                   */
/* Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>                       */
/* STRICTLY CONFIDENTIAL & PROPRIETARY                                        */
/* ========================================================================== */
#include <stddef.h>
#include <stdint.h>
#include <stdlib.h>
#include <sys/uio.h>
#include <xcb/xcb.h>
#include <xcb/xcbext.h>

#if defined(__GNUC__) || defined(__clang__)
#define GUIYOM_INTERNAL __attribute__((visibility("hidden")))
#else
#define GUIYOM_INTERNAL
#endif

struct guiyom_xfixes_query_version_request {
  uint8_t major_opcode;
  uint8_t minor_opcode;
  uint16_t length;
  uint32_t major_version;
  uint32_t minor_version;
};

struct guiyom_xfixes_select_selection_input_request {
  uint8_t major_opcode;
  uint8_t minor_opcode;
  uint16_t length;
  xcb_window_t window;
  xcb_atom_t selection;
  uint32_t event_mask;
};

GUIYOM_INTERNAL int
guiyom_xcb_xfixes_select_selection_input(xcb_connection_t *connection,
                                          xcb_window_t window,
                                          xcb_atom_t selection,
                                          uint32_t event_mask,
                                          uint8_t *first_event)
{
  static const char extension_name[] = "XFIXES";
  xcb_query_extension_cookie_t extension_cookie;
  xcb_query_extension_reply_t *extension_reply;
  struct guiyom_xfixes_query_version_request query = {0};
  struct guiyom_xfixes_select_selection_input_request select = {0};
  struct iovec query_parts[4];
  struct iovec select_parts[4];
  xcb_protocol_request_t query_protocol;
  xcb_protocol_request_t select_protocol;
  xcb_generic_error_t *error = NULL;
  xcb_void_cookie_t select_cookie;
  void *version_reply;
  unsigned int sequence;
  uint8_t extension_opcode;

  if (connection == NULL || first_event == NULL) {
    return 0;
  }

  /* QueryExtension is a core request and therefore needs no process-global
     xcb_extension_t cache object. Keeping extension identity local to this
     exact XCB connection avoids hidden mutable authority and repeated-cache
     growth when a requestor window is deliberately reset after bad peers. */
  extension_cookie = xcb_query_extension(
      connection, (uint16_t)(sizeof(extension_name) - 1U), extension_name);
  extension_reply = xcb_query_extension_reply(connection, extension_cookie, NULL);
  if (extension_reply == NULL || !extension_reply->present) {
    free(extension_reply);
    return 0;
  }
  extension_opcode = extension_reply->major_opcode;
  *first_event = extension_reply->first_event;
  free(extension_reply);

  /* Selection observation exists in XFixes 1.0. Negotiate against the current
     protocol version so older servers clamp the reply without changing the
     request semantics used below. With ext == NULL, xcb_send_request writes
     protocol.opcode as the major opcode and retains the request's minor byte. */
  query.minor_opcode = 0;
  query.major_version = 5;
  query.minor_version = 0;
  query_parts[2].iov_base = &query;
  query_parts[2].iov_len = sizeof(query);
  query_parts[3].iov_base = NULL;
  query_parts[3].iov_len = (size_t)(-(ptrdiff_t)sizeof(query)) & 3U;
  query_protocol.count = 2;
  query_protocol.ext = NULL;
  query_protocol.opcode = extension_opcode;
  query_protocol.isvoid = 0;
  sequence = xcb_send_request(connection, XCB_REQUEST_CHECKED,
                              &query_parts[2], &query_protocol);
  version_reply = xcb_wait_for_reply(connection, sequence, &error);
  if (error != NULL) {
    free(error);
    free(version_reply);
    return 0;
  }
  if (version_reply == NULL) {
    return 0;
  }
  free(version_reply);

  select.minor_opcode = 2;
  select.window = window;
  select.selection = selection;
  select.event_mask = event_mask;
  select_parts[2].iov_base = &select;
  select_parts[2].iov_len = sizeof(select);
  select_parts[3].iov_base = NULL;
  select_parts[3].iov_len = (size_t)(-(ptrdiff_t)sizeof(select)) & 3U;
  select_protocol.count = 2;
  select_protocol.ext = NULL;
  select_protocol.opcode = extension_opcode;
  select_protocol.isvoid = 1;
  select_cookie.sequence = xcb_send_request(connection, XCB_REQUEST_CHECKED,
                                             &select_parts[2], &select_protocol);
  error = xcb_request_check(connection, select_cookie);
  if (error != NULL) {
    free(error);
    return 0;
  }

  return 1;
}
