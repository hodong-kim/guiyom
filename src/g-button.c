/* -*- Mode: C; indent-tabs-mode: nil; c-basic-offset: 2; tab-width: 2 -*- */
/*
 * g-button.c
 * Copyright (C) 2023 Hodong Kim, All rights reserved.
 * Unauthorized copying of this software, via any medium is strictly prohibited.
 * Proprietary and confidential.
 * Written by Hodong Kim <hodong@nimfsoft.com>
 */
#include "g-button.h"
#include "c-mem.h"
#include <stdlib.h>
#include "c-str.h"
#include <string.h>
#include "guiyom.h"
#include "g-graphics.h"

void g_button_free (GButton* button)
{
  GWidget* widget = (GWidget*) button;

  if (widget->window)
    XDestroyWindow (g_display, widget->window);

  g_surface_free (button->surface);
  free (button->text);
  free (button);
  g_fini ();
}

void cb_button_expose (GWidget* widget, XEvent* event)
{
  GButton* button = (GButton*) widget;
  c_log_info ("cb_button_expose: %s", button->text);

  if (!button->surface)
  {
    c_log_info ("g_surface_new");
    button->surface = g_surface_new (g_display, widget->window);
  }

  GCanvas* canvas = g_canvas_new (button->surface);

  g_canvas_clear (canvas, SK_COLOR_WHITE);

  if (event->type == ButtonPress)
    g_canvas_set_color (canvas, sk_color_set_argb (0xff, 0x88, 0x88, 0x88));
  else
    g_canvas_set_color (canvas, sk_color_set_argb (0xff, 0xcc, 0xcc, 0xcc));

  sk_rect_t rect = { 0, 0, button->widget.width, button->widget.height };
  g_canvas_draw_rect (canvas, &rect);

  GFont font = { 0 };
  font.size = 14;

  g_canvas_set_color (canvas, sk_color_set_argb (0xff, 0x00, 0x00, 0x00));
  g_canvas_draw_simple_text (canvas, button->text, strlen (button->text),
                             kUTF8, 10, 20, &font);

  g_canvas_free (canvas);
  g_surface_flush (button->surface);

  XFlush (g_display);
}

static void cb_button_realize (GWidget* widget)
{
  c_log_info ("cb_button_realize");
  Window parent_window;
  GWidget* parent = widget->parent;

  while (parent && !parent->window)
  {
    c_log_info ("parent: %p", parent);
    parent = parent->parent;
  }

  if (parent)
  {
    parent_window = parent->window;
    c_log_info ("parent_window: %lu", (unsigned long) parent_window);
  }
  else
  {
    parent_window = DefaultRootWindow (g_display);
  }

  widget->window = XCreateSimpleWindow (g_display,
                            parent_window, widget->x, widget->y,
                            widget->width, widget->height, 0,
                            BlackPixel (g_display, DefaultScreen (g_display)),
                            WhitePixel (g_display, DefaultScreen (g_display)));
  XSelectInput (g_display, widget->window,
                ExposureMask | ButtonPressMask | ButtonReleaseMask);
  c_hash_map_insert (g_windows, C_UINT_TO_VOIDP (widget->window), widget);
  XMapWindow (g_display, widget->window);
}

GButton* g_button_new (const char* text)
{
  c_log_info ("g_button_new");
  g_init ();
  GButton* button = c_calloc (1, sizeof (GButton));
  button->text = c_strdup (text);
  button->widget.x = 0;
  button->widget.y = 0;
  button->widget.width  = 100;
  button->widget.height =  30;

  button->widget.realize   = cb_button_realize;
  button->widget.expose    = cb_button_expose;
  button->widget.free_func = (GWidgetFreeFunc) g_button_free;

  return button;
}
