/* -*- Mode: C; indent-tabs-mode: nil; c-basic-offset: 2; tab-width: 2 -*- */
/*
 * c-window.c
 * Copyright (C) 2021,2022 Hodong Kim, All rights reserved.
 * Unauthorized copying of this software, via any medium is strictly prohibited.
 * Proprietary and confidential.
 * Written by Hodong Kim <hodong@nimfsoft.com>
 */
#include "g-window.h"
#include <stdio.h>
#include "guiyom.h"
#include <X11/Xatom.h>
#include <stdlib.h>

static void cb_window_expose (GWidget* widget, XEvent* event)
{
  GWidget* child = ((GWindow*) widget)->child;

  if (child && child->expose)
    child->expose (child, event);
}

void g_window_set_type (GWindow *window, GWindowType type)
{
  const char *atom_name;

  switch (type)
  {
    case C_WINDOW_TYPE_NORMAL:
      atom_name = "_NET_WM_WINDOW_TYPE_NORMAL"; break;
    case C_WINDOW_TYPE_DESKTOP:
      atom_name = "_NET_WM_WINDOW_TYPE_DESKTOP"; break;
    case C_WINDOW_TYPE_DOCK:
      atom_name = "_NET_WM_WINDOW_TYPE_DOCK"; break;
    case C_WINDOW_TYPE_TOOLBAR:
      atom_name = "_NET_WM_WINDOW_TYPE_TOOLBAR"; break;
    case C_WINDOW_TYPE_MENU:
      atom_name = "_NET_WM_WINDOW_TYPE_MENU"; break;
    case C_WINDOW_TYPE_UTILITY:
      atom_name = "_NET_WM_WINDOW_TYPE_UTILITY"; break;
    case C_WINDOW_TYPE_SPLASH:
      atom_name = "_NET_WM_WINDOW_TYPE_SPLASH"; break;
    case C_WINDOW_TYPE_DIALOG:
      atom_name = "_NET_WM_WINDOW_TYPE_DIALOG"; break;
    default:
      fprintf (stderr, "Unknown window type: 0x%x\n", type);
      atom_name = "_NET_WM_WINDOW_TYPE_NORMAL";
  }

  Atom data        = XInternAtom (g_display, atom_name, False);
  Atom window_type = XInternAtom (g_display, "_NET_WM_WINDOW_TYPE", False);
  XChangeProperty (g_display, window->widget.window, window_type,
                   XA_ATOM, 32, PropModeReplace, (unsigned char *) &data, 1);
}

void cb_window_realize (GWidget* widget)
{
  c_log_info ("cb_window_realize");
  GWindow* window = (GWindow*) widget;

  window->widget.window = XCreateSimpleWindow (g_display,
                  DefaultRootWindow (g_display), widget->x, widget->y,
                  widget->width, widget->height, 0,
                  BlackPixel (g_display, DefaultScreen (g_display)),
                  WhitePixel (g_display, DefaultScreen (g_display)));
  XMapWindow (g_display, window->widget.window);
  c_hash_map_insert (g_windows, C_UINT_TO_VOIDP (window->widget.window),
                     window);
  window->delete_window = XInternAtom (g_display, "WM_DELETE_WINDOW", False);
  XSetWMProtocols (g_display, window->widget.window,
                   &window->delete_window, 1);
  XSelectInput (g_display, window->widget.window, ExposureMask);
}

GWindow* g_window_new ()
{
  g_init ();
  GWindow* window = c_calloc (1, sizeof (GWindow));

  window->widget.width   = 400;
  window->widget.height  = 300;
  window->widget.realize = cb_window_realize;
  window->widget.expose  = cb_window_expose;

  return window;
}

void g_window_free (GWindow *window)
{
  window->child->free_func (window->child);
  c_hash_map_remove (g_windows, C_UINT_TO_VOIDP (window->widget.window));

  if (window->widget.window)
    XDestroyWindow (g_display, window->widget.window);

  free (window);
  g_fini ();
}

void g_window_set_child (GWindow* window, GWidget* child)
{
  if (!child->parent)
    child->parent = (GWidget*) window;
  else
    c_log_warning ("The child's parent already exists.");

  window->child = child;
}

void g_window_show (GWindow *window)
{
  GWidget* widget = (GWidget*) window;
  widget->realize (widget);

  GWidget* child = window->child;

  if (child && child->realize)
    child->realize (child);

  XFlush (g_display);
}

void g_window_hide (GWindow *window)
{
  XUnmapWindow (g_display, window->widget.window);
}

bool g_window_is_visible (GWindow *window)
{
  XWindowAttributes attrs;
  XGetWindowAttributes (g_display, window->widget.window, &attrs);

  return attrs.map_state == IsViewable;
}

void g_window_move (GWindow *window, int x, int y)
{
  XMoveWindow (g_display, window->widget.window, x, y);
}

void g_window_get_size (GWindow *window, int *width, int *height)
{
  unsigned w, h, dummy;
  Window root;

  XGetGeometry (g_display, window->widget.window, &root,
                (int *) &dummy, (int *) &dummy, &w, &h, &dummy, &dummy);
  *width  = w;
  *height = h;
}

void g_window_run (GWindow* window)
{
  CLoop* loop = c_loop_get_default ();
  c_loop_run (loop);
}
