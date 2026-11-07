/* Test-owned XCB connection; no production fault or scheduling hook. */
#include <xcb/xcb.h>
#include <xcb/sync.h>
#include <sys/socket.h>
#include <stdint.h>
#include <stdlib.h>
#include <string.h>
xcb_connection_t *guiyom_xcb_sync_probe_open(uint32_t *counter) {
  *counter = 0;
  xcb_connection_t *c = xcb_connect(NULL, NULL);
  if (!c || xcb_connection_has_error(c)) { if (c) xcb_disconnect(c); return NULL; }
  xcb_generic_error_t *error = NULL;
  xcb_sync_initialize_reply_t *reply = xcb_sync_initialize_reply(
    c, xcb_sync_initialize(c, 3, 1), &error);
  if (!reply || error) { free(reply); free(error); xcb_disconnect(c); return NULL; }
  free(reply);
  uint32_t id = xcb_generate_id(c);
  xcb_sync_int64_t value = {0, 0};
  error = xcb_request_check(c, xcb_sync_create_counter_checked(c, id, value));
  if (error) { free(error); xcb_disconnect(c); return NULL; }
  *counter = id;
  return c;
}
int guiyom_xcb_sync_probe_value(xcb_connection_t *c, uint32_t counter,
                               uint32_t low, uint32_t high) {
  xcb_generic_error_t *error = NULL;
  xcb_sync_query_counter_reply_t *reply = xcb_sync_query_counter_reply(
    c, xcb_sync_query_counter(c, counter), &error);
  int valid = reply && !error && reply->counter_value.lo == low &&
    (uint32_t)reply->counter_value.hi == high;
  free(reply); free(error);
  return valid;
}
int guiyom_xcb_sync_probe_break(xcb_connection_t *c) {
  return shutdown(xcb_get_file_descriptor(c), SHUT_RDWR);
}
void guiyom_xcb_sync_probe_close(xcb_connection_t *c) {
  /* The connection owns the counter, including after intentional transport loss. */
  xcb_disconnect(c);
}

int guiyom_xcb_probe_atom_name(xcb_connection_t *c, uint32_t atom,
                               const char *name, size_t length) {
  xcb_generic_error_t *error = NULL;
  xcb_get_atom_name_reply_t *reply = xcb_get_atom_name_reply(
    c, xcb_get_atom_name(c, atom), &error);
  int valid = reply && !error &&
    (size_t)xcb_get_atom_name_name_length(reply) == length &&
    !memcmp(xcb_get_atom_name_name(reply), name, length);
  free(reply); free(error);
  return valid;
}
