/* -*- Mode: C; indent-tabs-mode: nil; c-basic-offset: 2; tab-width: 2 -*- */
/*
 * guiyom.h
 * Copyright (C) 2021-2023 Hodong Kim, All rights reserved.
 * Unauthorized copying of this software, via any medium is strictly prohibited.
 * Proprietary and confidential.
 * Written by Hodong Kim <hodong@nimfsoft.com>
 */
#include <X11/Xlib.h>
#include "guiyom.h"
#include "c-hash-map.h"
#include "c-loop.h"
#include "c-log.h"
#include "g-window.h"
#include <fontconfig/fontconfig.h>
#include "skia-c.h"

Display*  g_display;
CHashMap* g_windows;
static int g_display_ref_count;
CSource*  xsource;

static bool g_dispatch (CSource* source)
{
  static int count;
  count++;
  c_log_info ("%d g_loop", count);

  while (XPending (g_display) > 0)
  {
    XEvent event;
    XNextEvent (g_display, &event);

    if (event.xclient.data.l[0] == XInternAtom (g_display, "WM_DELETE_WINDOW", False))
    {
      c_log_info ("WM_DELETE_WINDOW");
      CLoop* loop = c_loop_get_default ();
      c_loop_quit (loop);
    }

    if (event.type == Expose)
    {
      c_log_info ("Expose");
      GWidget* widget;
      widget = c_hash_map_lookup (g_windows,
                                  C_UINT_TO_VOIDP (event.xany.window));
      if (widget && widget->expose)
        widget->expose (widget, &event);
    }
    else if (event.type == ClientMessage)
    {
      c_log_info ("ClientMessage");
      GWindow* window;
      window = c_hash_map_lookup (g_windows,
                                  C_UINT_TO_VOIDP (event.xany.window));
      if (event.xclient.data.l[0] == window->delete_window)
      {
        CLoop* loop = c_loop_get_default ();
        c_loop_quit (loop);
      }
    }
    else if (event.type == ButtonPress)
    {
      c_log_info ("ButtonPress");
      GWidget* widget;
      widget = c_hash_map_lookup (g_windows,
                                  C_UINT_TO_VOIDP (event.xany.window));
      if (widget && widget->expose)
      {
        widget->expose (widget, &event);
      }
    }
    else if (event.type == ButtonRelease)
    {
      c_log_info ("ButtonRelease");
      GWidget* widget;
      widget = c_hash_map_lookup (g_windows,
                                  C_UINT_TO_VOIDP (event.xany.window));
      if (widget && widget->expose)
      {
        widget->expose (widget, &event);
      }
    }
    else
    {
      c_log_info ("%d not processed", (int) event.type);
    }
  }

  return true;
}

bool g_pending (CSource* source)
{
  return XPending (g_display) > 0;
}

void g_init ()
{
  g_display_ref_count++;

  if (g_display_ref_count == 1)
  {
    g_display = XOpenDisplay (nullptr);
    g_windows = c_hash_map_new (c_ptr_hash, c_ptr_equal, nullptr, nullptr);

    xsource = c_source_new ();
    xsource->fd        = ConnectionNumber (g_display);
    xsource->events    = POLLIN;
    xsource->pending   = g_pending;
    xsource->dispatch  = g_dispatch;
    xsource->user_data = nullptr;

    CLoop* loop = c_loop_get_default ();
    c_loop_add_source (loop, xsource);
    sk_graphics_init ();
  }
}

void g_fini ()
{
  g_display_ref_count--;

  if (g_display_ref_count == 0)
  {
    if (g_display)
    {
      CLoop* loop = c_loop_get_default ();
      c_loop_remove_source (loop, xsource);
      c_loop_free (loop);
      XCloseDisplay (g_display);
      g_display = nullptr;
    }

    if (g_windows)
    {
      c_hash_map_free (g_windows);
      g_windows = nullptr;
    }

    FcFini ();
  }
}
