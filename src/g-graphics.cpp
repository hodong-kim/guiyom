/* -*- Mode: C; indent-tabs-mode: nil; c-basic-offset: 2; tab-width: 2 -*- */
/*
 * g-graphics.cpp
 * Copyright (C) 2023 Hodong Kim, All rights reserved.
 * Unauthorized copying of this software, via any medium is strictly prohibited.
 * Proprietary and confidential.
 * Written by Hodong Kim <hodong@nimfsoft.com>
 */
#include "g-graphics.h"
#include "skia-c.h"
#include "c-mem.h"
#include <stdlib.h>
#include "include/core/SkFont.h"
#include "include/core/SkCanvas.h"

GCanvas* g_canvas_new (GSurface* surface)
{
  GCanvas* canvas = (GCanvas*) c_calloc (1, sizeof (GCanvas));
  surface->sk_surface = vk_window_context_get_surface (surface->vk_context);
  canvas->sk_canvas = sk_surface_get_canvas (surface->sk_surface);
  canvas->sk_paint  = sk_paint_new ();
  return canvas;
}

void g_canvas_free (GCanvas* canvas)
{
  if (canvas->sk_paint)
    sk_paint_free (canvas->sk_paint);

  free (canvas);
}

void g_canvas_clear (GCanvas* canvas, g_color_t color)
{
  sk_canvas_clear (canvas->sk_canvas, SK_COLOR_WHITE);
}

void g_canvas_set_color (GCanvas* canvas, g_color_t color)
{
  sk_paint_set_color (canvas->sk_paint, color);
}

void g_canvas_draw_rect (GCanvas* canvas, GRect* rect)
{
  sk_canvas_draw_rect (canvas->sk_canvas, rect, canvas->sk_paint);
}

void g_canvas_save (GCanvas* canvas)
{
  sk_canvas_save (canvas->sk_canvas);
}

void g_canvas_restore (GCanvas* canvas)
{
  sk_canvas_restore (canvas->sk_canvas);
}

void g_canvas_draw_simple_text (GCanvas* canvas, const char* text,
                                size_t text_len, g_text_encoding_t encoding,
                                float x, float y, GFont* font)
{
  SkFont sk_font;
  sk_font.setSubpixel (true);
  sk_font.setSize (font->size);
  sk_canvas_draw_simple_text (canvas->sk_canvas, text, text_len, encoding,
                              x, y, (sk_font_t*) &sk_font, canvas->sk_paint);
}

void g_canvas_draw_svg (GCanvas* canvas, GSvg* svg)
{
  SkCanvas* skcanvas = reinterpret_cast<SkCanvas*>(canvas->sk_canvas);
  skcanvas->scale (4, 4);
  sk_svg_dom_render (svg->dom, canvas->sk_canvas);
  skcanvas->resetMatrix ();
}
