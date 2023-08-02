/* -*- Mode: C; indent-tabs-mode: nil; c-basic-offset: 2; tab-width: 2 -*- */
/*
 * skia-c.cpp
 * Copyright (C) 2023 Hodong Kim, All rights reserved.
 * Unauthorized copying of this software, via any medium is strictly prohibited.
 * Proprietary and confidential.
 * Written by Hodong Kim <hodong@nimfsoft.com>
 */
#include "skia-c.h"
#include "include/core/SkGraphics.h"
#include "tools/window/unix/WindowContextFactory_unix.h"
#include "tools/window/DisplayParams.h"
#include "tools/window/WindowContext.h"
#include "tools/window/VulkanWindowContext.h"
#include "include/core/SkSurface.h"
#include "include/core/SkCanvas.h"
#include "include/core/SkFont.h"
#include "include/core/SkStream.h"
#include "modules/svg/include/SkSVGDOM.h"
#include "modules/svg/include/SkSVGSVG.h"

static inline const SkPaint& AsPaint(const sk_paint_t& cpaint)
{
  return reinterpret_cast<const SkPaint&>(cpaint);
}

static const SkRect& AsRect(const sk_rect_t& crect) {
  return reinterpret_cast<const SkRect&>(crect);
}

static SkCanvas* AsCanvas(sk_canvas_t* ccanvas) {
  return reinterpret_cast<SkCanvas*>(ccanvas);
}

void sk_graphics_init ()
{
  SkGraphics::Init ();
}

vk_window_context_t* vk_window_context_new (Display* display, Window window)
{
  skwindow::XlibWindowInfo winInfo;
  winInfo.fDisplay    = display;
  winInfo.fWindow     = window;
  winInfo.fFBConfig   = nullptr;
  winInfo.fVisualInfo = nullptr;

  XWindowAttributes attrs;
  if (XGetWindowAttributes (display, window, &attrs))
  {
    winInfo.fWidth  = attrs.width;
    winInfo.fHeight = attrs.height;
  }
  else
  {
    winInfo.fWidth = winInfo.fHeight = 0;
  }

  std::unique_ptr<skwindow::WindowContext> context;
  context = skwindow::MakeVulkanForXlib (winInfo, skwindow::DisplayParams ());

  if (context)
    return (vk_window_context_t*) context.release();

  return nullptr;
}

void vk_window_context_free (vk_window_context_t* vk_context)
{
  delete reinterpret_cast<skwindow::WindowContext*>(vk_context);
}

sk_surface_t* vk_window_context_get_surface (vk_window_context_t* vk_context)
{
  skwindow::WindowContext* context = reinterpret_cast<skwindow::WindowContext*>(vk_context);
  sk_sp<SkSurface> surface = context->getBackbufferSurface();
  return (sk_surface_t*) surface.release();
}

void vk_window_contex_swap_buffers (vk_window_context_t* vk_context)
{
  skwindow::WindowContext* context = reinterpret_cast<skwindow::WindowContext*>(vk_context);
  context->swapBuffers ();
}

sk_canvas_t* sk_surface_get_canvas (sk_surface_t* surface)
{
  SkSurface* surf = (SkSurface*) surface;
  return (sk_canvas_t*) surf->getCanvas();
}

void sk_surface_flush (sk_surface_t* surface)
{
  (reinterpret_cast<SkSurface*>(surface))->flush ();
}

void sk_surface_unref (sk_surface_t* surface)
{
  SkSafeUnref ((SkSurface*) surface);
}

void sk_canvas_draw_rect (sk_canvas_t*      ccanvas,
                          const sk_rect_t*  crect,
                          const sk_paint_t* cpaint)
{
  AsCanvas(ccanvas)->drawRect(AsRect(*crect), AsPaint(*cpaint));
}

void sk_canvas_clear (sk_canvas_t* canvas, sk_color_t color)
{
  (reinterpret_cast<SkCanvas*>(canvas))->clear (color);
}

void sk_canvas_save(sk_canvas_t* ccanvas)
{
  AsCanvas(ccanvas)->save();
}

void sk_canvas_restore (sk_canvas_t* ccanvas)
{
  AsCanvas(ccanvas)->restore();
}

void sk_canvas_draw_simple_text (sk_canvas_t* canvas, const void* text,
                                 size_t byte_len, sk_text_encoding_t encoding,
                                 sk_scalar_t x, sk_scalar_t y,
                                 const sk_font_t* font,
                                 const sk_paint_t* paint)
{
  SkTextEncoding encoding2;

  switch (encoding)
  {
    case kUTF8:
      encoding2 = SkTextEncoding::kUTF8;    break;
    case kUTF16:
      encoding2 = SkTextEncoding::kUTF16;   break;
    case kUTF32:
      encoding2 = SkTextEncoding::kUTF32;   break;
    case kGlyphID:
      encoding2 = SkTextEncoding::kGlyphID; break;
    default:
      ;
  }

  (reinterpret_cast<SkCanvas*>(canvas))->drawSimpleText (
                                     text, byte_len, encoding2, x, y,
                                     reinterpret_cast<const SkFont&>(*font),
                                     reinterpret_cast<const SkPaint&>(*paint));
}

sk_paint_t* sk_paint_new ()
{
  return (sk_paint_t*) new SkPaint;
}

void sk_paint_free (sk_paint_t* paint)
{
  delete reinterpret_cast<SkPaint*>(paint);
}

void sk_paint_set_color (sk_paint_t* paint, sk_color_t color)
{
  reinterpret_cast<SkPaint*>(paint)->setColor (color);
}

sk_stream_t* sk_stream_new_from_file (const char* path)
{
  std::unique_ptr<SkStream> stream = SkStream::MakeFromFile (path);

  return (sk_stream_t*) stream.release();
}

void sk_stream_free (sk_stream_t* stream)
{
  delete reinterpret_cast<SkStream*>(stream);
}

sk_svg_dom_t* sk_svg_dom_new_from_path (const char* path)
{
  SkFILEStream stream (path);
  sk_sp<SkSVGDOM> dom = SkSVGDOM::MakeFromStream (stream);

  return (sk_svg_dom_t*) dom.release();
}

void sk_svg_dom_free (sk_svg_dom_t* dom)
{
  delete reinterpret_cast<SkSVGDOM*>(dom);
}

void sk_svg_dom_set_container_size (sk_svg_dom_t* dom, float w, float h)
{
  SkSVGDOM* svgdom = reinterpret_cast<SkSVGDOM*>(dom);
  svgdom->setContainerSize (SkSize::Make (w, h));

  svgdom->getRoot()->setWidth(SkSVGLength(w));
  svgdom->getRoot()->setHeight(SkSVGLength(h));
}

void sk_svg_dom_render (sk_svg_dom_t* dom, sk_canvas_t* canvas)
{
  SkSVGDOM* svgdom    = reinterpret_cast<SkSVGDOM*>(dom);
  SkCanvas* sk_canvas = reinterpret_cast<SkCanvas*>(canvas);
  svgdom->render (sk_canvas);
}
