/* ========================================================================== */
/* host_smoke.c */
/* Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com> */
/* STRICTLY CONFIDENTIAL & PROPRIETARY */
/* ========================================================================== */
#include <stdbool.h>
#include <stdatomic.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#if defined(_WIN32)
#  define WIN32_LEAN_AND_MEAN
#  include <windows.h>
#else
#  include <time.h>
#endif
#include "guiyom.h"

#define HOST_ITERATION_TIMEOUT_MS  INT64_C(100)
#define HOST_ACCEPTANCE_TIMEOUT_MS INT64_C(60000)

typedef struct {
  atomic_bool close_requested;
  atomic_uint native_closes;
} host_state_t;

static const char *
status_name (guiyom_status_t status)
{
  switch (status) {
    case GUIYOM_STATUS_OK:                 return "OK";
    case GUIYOM_STATUS_INVALID_ARGUMENT:   return "INVALID_ARGUMENT";
    case GUIYOM_STATUS_INVALID_HANDLE:     return "INVALID_HANDLE";
    case GUIYOM_STATUS_INVALID_STATE:      return "INVALID_STATE";
    case GUIYOM_STATUS_CONTRACT_VIOLATION: return "CONTRACT_VIOLATION";
    case GUIYOM_STATUS_OUT_OF_MEMORY:      return "OUT_OF_MEMORY";
    case GUIYOM_STATUS_EXTERNAL_FAILURE:   return "EXTERNAL_FAILURE";
    case GUIYOM_STATUS_INTERNAL_ERROR:     return "INTERNAL_ERROR";
    default:                               return "UNKNOWN";
  }
}

static bool
on_acceptance_close (guiyom_widget_t      *sender,
                     const guiyom_event_t *event,
                     void                 *user_data)
{
  host_state_t *state = (host_state_t *) user_data;
  (void) sender;
  (void) event;


  if (state != NULL) {
    atomic_store_explicit (&state->close_requested, true, memory_order_release);
  }
  return true;
}

static bool
on_native_close (guiyom_widget_t *sender, const guiyom_event_t *event,
                 void *user_data)
{
  host_state_t *state = (host_state_t *) user_data;
  if (state != NULL) {
    atomic_fetch_add_explicit (&state->native_closes, 1u, memory_order_relaxed);
  }
  return on_acceptance_close (sender, event, user_data);
}

static const char *
environment_value (const char *name)
{
  const char *value = getenv (name);
  return value != NULL ? value : "<unset>";
}

static bool
monotonic_milliseconds (int64_t *value_out)
{
#if defined(_WIN32)
  uint64_t value;

  if (value_out == NULL) {
    return false;
  }

  value = (uint64_t) GetTickCount64 ();
  if (value > (uint64_t) INT64_MAX) {
    return false;
  }

  *value_out = (int64_t) value;
  return true;
#else
  struct timespec now;
  int64_t seconds;

  if (value_out == NULL || clock_gettime (CLOCK_MONOTONIC, &now) != 0) {
    return false;
  }

  seconds = (int64_t) now.tv_sec;
  if (seconds < 0 || seconds > INT64_MAX / INT64_C(1000)) {
    return false;
  }

  *value_out = seconds * INT64_C(1000) + now.tv_nsec / 1000000L;
  return true;
#endif
}

static int
report_failure (const char *operation, guiyom_status_t status)
{
  fprintf (stderr, "%s failed: %s (%d)\n",
           operation, status_name (status), (int) status);
  return 1;
}

#if defined(__APPLE__)
int guiyom_c_host_native_probe (void *native_host, bool request_close,
                               bool *realized);
int
guiyom_c_host_body (void *native_host)
#else
int
main (void)
#endif
{
  guiyom_context_t *context = NULL;
  guiyom_window_t *window = NULL;
  guiyom_widget_t *child = NULL;
  guiyom_listener_id_t close_listener = 0;
  guiyom_listener_id_t child_listener = 0;
  guiyom_status_t status = GUIYOM_STATUS_OK;
  host_state_t state = {ATOMIC_VAR_INIT(false), ATOMIC_VAR_INIT(0)};
  bool child_transferred = false;
  bool creation_accepted = false;
  bool dispatched = false;
  int64_t now_ms = 0;
  int64_t deadline_ms = 0;
  int64_t iteration_timeout_ms = 0;
  int exit_code = 1;
#if defined(__APPLE__)
  const char *mode = getenv ("GUIYOM_C_HOST_MODE");
  bool automatic = mode != NULL &&
    (strcmp (mode, "automatic") == 0 || strcmp (mode, "premature-stop") == 0);
  bool native_realized = false;
  bool close_sent = false;
  if (mode != NULL && strcmp (mode, "manual") != 0 && !automatic &&
      strcmp (mode, "early-failure") != 0) {
    fprintf (stderr, "Unknown GUIYOM_C_HOST_MODE\n");
    return 1;
  }
#endif

  printf ("XDG_SESSION_TYPE=%s\n", environment_value ("XDG_SESSION_TYPE"));
  printf ("WAYLAND_DISPLAY=%s\n", environment_value ("WAYLAND_DISPLAY"));
  printf ("DISPLAY=%s\n", environment_value ("DISPLAY"));
  fflush (stdout);

#if !defined(__APPLE__)
  guiyom_init ();
#endif
#if defined(__APPLE__)
  if (mode != NULL && strcmp (mode, "early-failure") == 0) {
    fprintf (stderr, "C host injected early failure before context creation\n");
    goto cleanup;
  }
#endif

  status = guiyom_context_create (&context);
  if (status != GUIYOM_STATUS_OK) {
    exit_code = report_failure ("guiyom_context_create", status);
    goto cleanup;
  }

  status = guiyom_window_create
    (context, 480, 240, "Guiyom C host acceptance",
     GUIYOM_WINDOW_CREATION_ROLE_ORDINARY, &creation_accepted, &window);
  if (status != GUIYOM_STATUS_OK) {
    exit_code = report_failure ("guiyom_window_create", status);
    goto cleanup;
  }
  if (!creation_accepted || window == NULL) {
    fprintf (stderr, "ordinary Window creation was not accepted\n");
    goto cleanup;
  }

  child = guiyom_widget_button_create ("Close this window");
  if (child == NULL) {
    fprintf (stderr, "guiyom_widget_button_create failed\n");
    goto cleanup;
  }

  child_listener = guiyom_widget_add_listener
    (child, GUIYOM_EVENT_MOUSE_BUTTON_RELEASE, on_acceptance_close, &state);
  if (child_listener == 0) {
    fprintf (stderr, "button close listener registration failed\n");
    goto cleanup;
  }

  status = guiyom_window_add_child (window, child, &child_transferred);
  if (child_transferred) {
    child = NULL;
  }
  if (status != GUIYOM_STATUS_OK) {
    exit_code = report_failure ("guiyom_window_add_child", status);
    goto cleanup;
  }

  status = guiyom_window_add_listener
    (window, GUIYOM_EVENT_WINDOW_CLOSE, on_native_close, &state,
     &close_listener);
  if (status != GUIYOM_STATUS_OK) {
    exit_code = report_failure ("guiyom_window_add_listener", status);
    goto cleanup;
  }

  status = guiyom_window_set_visible (window, true);
  if (status != GUIYOM_STATUS_OK) {
    exit_code = report_failure ("guiyom_window_set_visible", status);
    goto cleanup;
  }

  if (!monotonic_milliseconds (&now_ms) ||
      now_ms > INT64_MAX - HOST_ACCEPTANCE_TIMEOUT_MS) {
    fprintf (stderr, "Unable to establish the host acceptance deadline\n");
    goto cleanup;
  }
  deadline_ms = now_ms + HOST_ACCEPTANCE_TIMEOUT_MS;

  puts ("Guiyom accepted the Window visibility request.");
  puts ("A native Window must now appear; click its Close button or use the "
        "window-manager close control within 60 seconds to pass.");
  fflush (stdout);

  while (!atomic_load_explicit (&state.close_requested, memory_order_acquire)) {
    if (!monotonic_milliseconds (&now_ms)) {
      fprintf (stderr, "Unable to read the host acceptance clock\n");
      goto cleanup;
    }
    if (now_ms >= deadline_ms) {
      break;
    }

    iteration_timeout_ms = deadline_ms - now_ms;
    if (iteration_timeout_ms > HOST_ITERATION_TIMEOUT_MS) {
      iteration_timeout_ms = HOST_ITERATION_TIMEOUT_MS;
    }

#if defined(__APPLE__)
    if (!close_sent) {
      if (guiyom_c_host_native_probe
            (native_host, automatic, &native_realized) != 0) {
        fprintf (stderr, "C host native realization/close probe failed\n");
        goto cleanup;
      }
      close_sent = automatic && native_realized;
    }
#endif
    dispatched = false;
    status = guiyom_context_iterate
      (context, iteration_timeout_ms, &dispatched);
    if (status != GUIYOM_STATUS_OK) {
      exit_code = report_failure ("guiyom_context_iterate", status);
      goto cleanup;
    }
  }

  if (!atomic_load_explicit (&state.close_requested, memory_order_acquire)) {
    fprintf (stderr, "Window_Close was not observed within 60 seconds\n");
    goto cleanup;
  }

#if defined(__APPLE__)
  if (!native_realized ||
      (automatic &&
       (!close_sent ||
        atomic_load_explicit
          (&state.native_closes, memory_order_relaxed) != 1u))) {
    fprintf (stderr, "C host missing exact native realization/Window_Close witness\n");
    goto cleanup;
  }
#endif
  printf ("C host public Window_Close count=%u\n",
          atomic_load_explicit (&state.native_closes, memory_order_relaxed));
  puts ("Close request received; tearing down the C host.");
  exit_code = 0;

cleanup:
  if (child != NULL) {
    guiyom_widget_destroy (child);
    child = NULL;
  }

  if (window != NULL) {
    status = guiyom_window_destroy (&window);
    if (status != GUIYOM_STATUS_OK) {
      report_failure ("guiyom_window_destroy", status);
      exit_code = 1;
    }
  }

  if (context != NULL) {
    status = guiyom_context_destroy (&context);
    if (status != GUIYOM_STATUS_OK) {
      report_failure ("guiyom_context_destroy", status);
      exit_code = 1;
    }
  }

  if (window != NULL || context != NULL) {
    fprintf (stderr, "C host cleanup retains ownership; refusing library finalization\n");
    fflush (NULL);
    _Exit (2); /* Preserve live callback state until process termination. */
  }
#if defined(__APPLE__)
  {
    bool surviving_window = false;
    if (guiyom_c_host_native_probe (native_host, false, &surviving_window) != 0 ||
        surviving_window) {
      fprintf (stderr, "C host native Window survived context teardown\n");
      exit_code = 1;
    }
  }
#endif
#if !defined(__APPLE__)
  guiyom_finalize ();
#endif

  if (exit_code == 0) {
#if defined(__APPLE__)
    puts ("C host public lifecycle completed; awaiting native host join.");
#else
    puts ("Guiyom C host acceptance passed.");
#endif
  }
  return exit_code;
}
