/* -*- Mode: C; indent-tabs-mode: nil; c-basic-offset: 2; tab-width: 2 -*- */
/*
 * g-graphics.h
 * Copyright (C) 2023 Hodong Kim, All rights reserved.
 * Unauthorized copying of this software, via any medium is strictly prohibited.
 * Proprietary and confidential.
 * Written by Hodong Kim <hodong@nimfsoft.com>
 */
#ifndef __G_GRAPHICS_H__
#define __G_GRAPHICS_H__

#include "c-macros.h"
#include "skia-c.h"
#include "g-svg.h"

C_BEGIN_DECLS

typedef struct _GCanvas  GCanvas;
struct _GCanvas
{
  sk_canvas_t* sk_canvas;
  sk_paint_t*  sk_paint;
};

typedef struct _GFont  GFont;
struct _GFont
{
  int size;
};

typedef sk_color_t  g_color_t;
typedef sk_rect_t   GRect;
typedef enum sk_text_encoding_t g_text_encoding_t;

void sk_paint_free (sk_paint_t* paint);

GCanvas*  g_canvas_new   (GSurface* surface);
void      g_canvas_free  (GCanvas*  canvas);
void      g_canvas_clear (GCanvas*  canvas, g_color_t color);
void      g_canvas_set_color (GCanvas* canvas, g_color_t color);
void      g_canvas_draw_rect (GCanvas* canvas, GRect* rect);
void g_canvas_draw_simple_text (GCanvas* canvas, const char* text,
                                size_t text_len, g_text_encoding_t encoding,
                                float x, float y, GFont* font);
void g_canvas_draw_svg (GCanvas* canvas, GSvg* svg);

C_END_DECLS

#endif /* __G_GRAPHICS_H__ */
