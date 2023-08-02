/* -*- Mode: C; indent-tabs-mode: nil; c-basic-offset: 2; tab-width: 2 -*- */
/*
 * g-svg.c
 * Copyright (C) 2023 Hodong Kim, All rights reserved.
 * Unauthorized copying of this software, via any medium is strictly prohibited.
 * Proprietary and confidential.
 * Written by Hodong Kim <hodong@nimfsoft.com>
 */
#include "g-svg.h"
#include <stdlib.h>
#include "guiyom.h"
#include "g-graphics.h"

static void cb_svg_realize (GWidget* widget)
{
  c_log_info ("cb_svg_realize");
  GSvg*    svg = (GSvg*) widget;
  Window   parent_window;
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
  XSelectInput (g_display, svg->widget.window, ExposureMask);
  c_hash_map_insert (g_windows, C_UINT_TO_VOIDP (widget->window), widget);
  XMapWindow (g_display, widget->window);
}

void cb_svg_expose (GWidget* widget, XEvent* event)
{
  c_log_info ("cb_svg_expose");
  GSvg* svg = (GSvg*) widget;

  if (!svg->surface)
  {
    c_log_info ("g_surface_new");
    svg->surface = g_surface_new (g_display, widget->window);
  }

  GCanvas* canvas = g_canvas_new (svg->surface);
  g_canvas_clear (canvas, SK_COLOR_WHITE);
  g_canvas_draw_svg (canvas, svg);
  g_canvas_free (canvas);
  g_surface_flush (svg->surface);

  XFlush (g_display);
}

void g_svg_free (GSvg* svg)
{
  sk_svg_dom_free (svg->dom);
  free (svg);
}

GSvg* g_svg_new (const char* path)
{
  g_init ();
  GSvg* svg = c_calloc (1, sizeof (GSvg));
  svg->dom = sk_svg_dom_new_from_path (path);

  svg->widget.x = 0;
  svg->widget.y = 0;
  svg->widget.width  = 128;
  svg->widget.height = 128;

  g_svg_set_size (svg, svg->widget.width, svg->widget.height);

  svg->widget.realize   = cb_svg_realize;
  svg->widget.expose    = cb_svg_expose;
  svg->widget.free_func = (GWidgetFreeFunc) g_svg_free;

  return svg;
}

void g_svg_set_size (GSvg* svg, float w, float h)
{
  sk_svg_dom_set_container_size (svg->dom, w, h);
}
