/* -*- Mode: C; indent-tabs-mode: nil; c-basic-offset: 2; tab-width: 2 -*- */
/*
 * c-window.c
 * Copyright (C) 2021,2022 Hodong Kim, All rights reserved.
 * Unauthorized copying of this software, via any medium is strictly prohibited.
 * Proprietary and confidential.
 * Written by Hodong Kim <hodong@nimfsoft.com>
 */
#include "c-window.h"
#include <stdio.h>
#include "clair-gui.h"
#include <X11/Xatom.h>
#include <stdlib.h>

void on_window_expose (CWidget *widget, XEvent *event)
{
  CWindow *window = (CWindow *) widget;

  for (int i = 0; i < window->children->len; i++)
  {
    CWidget *child = window->children->data[i];

    if (child->expose)
      child->expose (child, event);
  }
}

void c_window_set_type (CWindow *window, CWindowType type)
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

  Atom data        = XInternAtom (c_gui_display, atom_name, False);
  Atom window_type = XInternAtom (c_gui_display, "_NET_WM_WINDOW_TYPE", False);
  XChangeProperty (c_gui_display, window->widget.window, window_type,
                   XA_ATOM, 32, PropModeReplace, (unsigned char *) &data, 1);
}

CWindow *c_window_new ()
{
  CWindow *window = c_calloc (1, sizeof (CWindow));
  window->widget.window = XCreateSimpleWindow (c_gui_display,
                  DefaultRootWindow (c_gui_display), 0, 0, 400, 300, 0,
                  BlackPixel (c_gui_display, DefaultScreen (c_gui_display)),
                  WhitePixel (c_gui_display, DefaultScreen (c_gui_display)));
  c_hash_map_insert (c_gui_windows, C_UINT_TO_VOIDP (window->widget.window),
                     window);
  window->children = c_array_new ((CFreeFunc) c_widget_free, true);

  window->delete_window = XInternAtom (c_gui_display, "WM_DELETE_WINDOW", False);
  XSetWMProtocols (c_gui_display, window->widget.window,
                   &window->delete_window, 1);
  XSelectInput (c_gui_display, window->widget.window, ExposureMask);

  window->widget.expose = on_window_expose;

  return window;
}

void c_window_free (CWindow *window)
{
  c_array_free (window->children);
  c_hash_map_remove (c_gui_windows, C_UINT_TO_VOIDP (window->widget.window));
  XDestroyWindow (c_gui_display, window->widget.window);
  free (window);
}

void c_window_add (CWindow *window, CWidget *widget)
{
  int width;
  int height;

  widget->window = window->widget.window;

  if (widget->get_size)
  {
    c_widget_get_size (widget, &width, &height);
  }
  else
  {
    Window root;
    unsigned w, h, dummy;
    XGetGeometry (c_gui_display, window->widget.window, &root,
                  (int *) &dummy, (int *) &dummy, &w, &h, &dummy, &dummy);
    width  = w;
    height = h;
  }

  if (width < 1)
    width = 400; /* TODO: default size */

  if (height < 1)
    height = 300;  /* TODO: default size */

  XResizeWindow (c_gui_display, window->widget.window, width, height);

  c_array_add (window->children, widget);
}

void c_window_show (CWindow *window)
{
  XMapWindow (c_gui_display, window->widget.window);
}

void c_window_hide (CWindow *window)
{
  XUnmapWindow (c_gui_display, window->widget.window);
}

bool c_window_is_visible (CWindow *window)
{
  XWindowAttributes attrs;
  XGetWindowAttributes (c_gui_display, window->widget.window, &attrs);

  return attrs.map_state == IsViewable;
}

void c_window_move (CWindow *window, int x, int y)
{
  XMoveWindow (c_gui_display, window->widget.window, x, y);
}

void c_window_get_size (CWindow *window, int *width, int *height)
{
  unsigned w, h, dummy;
  Window root;

  XGetGeometry (c_gui_display, window->widget.window, &root,
                (int *) &dummy, (int *) &dummy, &w, &h, &dummy, &dummy);
  *width  = w;
  *height = h;
}
