/* -*- Mode: C; indent-tabs-mode: nil; c-basic-offset: 2; tab-width: 2 -*- */
/*
 * skia-c.h
 * Copyright (C) 2023 Hodong Kim, All rights reserved.
 * Unauthorized copying of this software, via any medium is strictly prohibited.
 * Proprietary and confidential.
 * Written by Hodong Kim <hodong@nimfsoft.com>
 */
#ifndef __SKIA_C_H__
#define __SKIA_C_H__

#include "c-macros.h"

#include <X11/Xlib.h>

C_BEGIN_DECLS

/* This macro assumes all arguments are >=0 and <=255. */
#define sk_color_set_argb(a, r, g, b)   (((a) << 24) | ((r) << 16) | ((g) << 8) | (b))
#define sk_color_get_a(c)               (((c) >> 24) & 0xFF)
#define sk_color_get_r(c)               (((c) >> 16) & 0xFF)
#define sk_color_get_g(c)               (((c) >>  8) & 0xFF)
#define sk_color_get_b(c)               (((c) >>  0) & 0xFF)

#define SK_COLOR_WHITE  sk_color_set_argb(0xFF, 0xFF, 0xFF, 0xFF)
#define SK_COLOR_RED    sk_color_set_argb(0xFF, 0xFF, 0x00, 0x00)
#define SK_COLOR_GREEN  sk_color_set_argb(0xFF, 0x00, 0xFF, 0x00)

enum sk_text_encoding_t { kUTF8 , kUTF16 , kUTF32 , kGlyphID };
typedef enum sk_text_encoding_t sk_text_encoding_t;

struct _vk_window_context_t;
struct _sk_surface_t;
struct _sk_font_t;
struct _sk_paint_t;
struct _sk_stream_t;
struct _sk_svg_dom_t;

struct _sk_rect_t {
    float   left;
    float   top;
    float   right;
    float   bottom;
};

typedef struct _vk_window_context_t vk_window_context_t;
typedef struct _sk_surface_t sk_surface_t;
typedef struct _sk_canvas_t  sk_canvas_t;
typedef struct _sk_font_t    sk_font_t;
typedef struct _sk_paint_t   sk_paint_t;
typedef struct _sk_stream    sk_stream_t;
typedef struct _sk_svg_dom_t sk_svg_dom_t;
typedef struct _sk_rect_t    sk_rect_t;

typedef uint32_t sk_color_t;
typedef float    sk_scalar_t;

void sk_graphics_init ();

vk_window_context_t* vk_window_context_new  (Display* display, Window window);
void              vk_window_context_free (vk_window_context_t* vk_context);
void              vk_window_contex_swap_buffers (vk_window_context_t* vk_context);
sk_surface_t* vk_window_context_get_surface (vk_window_context_t* vk_context);

sk_canvas_t*  sk_surface_get_canvas (sk_surface_t* surface);
void          sk_surface_unref (sk_surface_t* surface);
void          sk_surface_flush (sk_surface_t* surface);

void          sk_canvas_clear (sk_canvas_t* canvas, sk_color_t color);
void sk_canvas_draw_simple_text (sk_canvas_t* canvas, const void* text,
                                 size_t byte_len, sk_text_encoding_t encoding,
                                 sk_scalar_t x, sk_scalar_t y,
                                 const sk_font_t* font,
                                 const sk_paint_t* paint);
void sk_canvas_draw_rect (sk_canvas_t*      ccanvas,
                          const sk_rect_t*  crect,
                          const sk_paint_t* cpaint);
void sk_canvas_save (sk_canvas_t* ccanvas);
void sk_canvas_restore (sk_canvas_t* ccanvas);

sk_paint_t* sk_paint_new ();
void sk_paint_free (sk_paint_t* paint);

void sk_paint_set_color (sk_paint_t* paint, sk_color_t color);

sk_stream_t* sk_stream_new_from_file (const char*  path);
void         sk_stream_free          (sk_stream_t* stream);
sk_svg_dom_t* sk_svg_dom_new_from_path (const char* path);
void          sk_svg_dom_free (sk_svg_dom_t* dom);
void sk_svg_dom_set_container_size (sk_svg_dom_t* dom, float w, float h);
void sk_svg_dom_render (sk_svg_dom_t* dom, sk_canvas_t* canvas);

C_END_DECLS

#endif /* __SKIA_C_H__ */
