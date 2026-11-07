// ============================================================================
// skia-bindings.cpp
// Copyright (c) 2023-2026 Hodong Kim <hodong@nimfsoft.com>
// STRICTLY CONFIDENTIAL & PROPRIETARY
// ============================================================================
// MANDATORY: bind only identifiable public APIs of the pinned Skia version.
// No Guiyom-specific APIs or helpers absent from Skia's public API.
// ABI marshaling/exception transport is not permission to compose features.
// Unavoidable exceptions require explicit approval and documented scope.
// Policy: docs/architecture/package-boundaries.md#skia-binding-boundary
//
#include "skia-config.h"

#include "include/core/SkBlendMode.h"
#include "include/core/SkCanvas.h"
#include "include/core/SkColorFilter.h"
#include "include/core/SkData.h"
#include "include/core/SkImage.h"
#include "include/core/SkFontMgr.h"
#include "include/core/SkScalar.h"
#include "include/core/SkFontStyle.h"
#include "include/core/SkGraphics.h"
#include "include/core/SkPaint.h"
#include <cmath>
#include <new>
#include <optional>
#include "include/core/SkPixmap.h"
#include "include/core/SkRect.h"
#include "include/core/SkStream.h"
#include "include/core/SkSurface.h"
#include "include/encode/SkPngEncoder.h"
#include "modules/svg/include/SkSVGDOM.h"

#include "modules/skparagraph/include/FontCollection.h"
#include "modules/skparagraph/include/Paragraph.h"
#include "modules/skparagraph/include/ParagraphBuilder.h"
#include "modules/skparagraph/include/ParagraphStyle.h"
#include "modules/skparagraph/include/TextStyle.h"
#include "modules/skunicode/include/SkUnicode_icu.h"

#if defined(SK_BUILD_FOR_WIN)
#include "include/ports/SkTypeface_win.h"
#endif

#if defined(SK_BUILD_FOR_MAC)
#include "include/ports/SkFontMgr_mac_ct.h"
#endif

#if defined(__linux__) || defined(__FreeBSD__)
#include "include/ports/SkFontMgr_fontconfig.h"
#include "include/ports/SkFontScanner_FreeType.h"
#endif

extern "C" {

// ----------------------------------------------------------------------------
// System Initialization
// ----------------------------------------------------------------------------
void skiada_graphics_init()
{
  SkGraphics::Init();
}

int skiada_graphics_purge_all_caches() noexcept
{
  try {
    SkGraphics::PurgeAllCaches();
    return 0;
  } catch (const std::bad_alloc&) { return 1; }
    catch (...) { return 2; }
}

// ----------------------------------------------------------------------------
// ImageInfo and Surface Bindings
// ----------------------------------------------------------------------------
int skiada_image_info_make_n32_premul(int w, int h,
                                    SkImageInfo** result) noexcept
{
  if (!result) return 2;
  *result = nullptr;
  try {
    *result = new SkImageInfo(SkImageInfo::MakeN32Premul(w, h));
    return 0;
  } catch (const std::bad_alloc&) { return 1; }
    catch (...) { return 2; }
}

void skiada_image_info_destroy(SkImageInfo* info)
{
  delete info;
}

int skiada_surface_raster(const SkImageInfo* info, size_t row_bytes,
                          const SkSurfaceProps* props,
                          SkSurface** result) noexcept
{
  if (!result) return 2;
  *result = nullptr;
  if (!info) return 2;
  try {
    *result = SkSurfaces::Raster(*info, row_bytes, props).release();
    return 0;
  } catch (const std::bad_alloc&) { return 1; }
    catch (...) { return 2; }
}

void skiada_surface_unref(SkSurface* surface)
{
  if (surface)
    surface->unref();
}

int skiada_surface_get_canvas(SkSurface* surface, SkCanvas** result) noexcept
{
  if (!result) return 2;
  *result = nullptr;
  if (!surface) return 2;
  try {
    *result = surface->getCanvas();
    return 0;
  } catch (const std::bad_alloc&) { return 1; }
    catch (...) { return 2; }
}

int skiada_surface_peek_pixels(SkSurface* surface, SkPixmap* pixmap,
                              int* observed) noexcept
{
  if (!observed) return 2;
  *observed = 0;
  if (!surface) return 2;
  try {
    *observed = surface->peekPixels(pixmap) ? 1 : 0;
    return 0;
  } catch (const std::bad_alloc&) { return 1; }
    catch (...) { return 2; }
}

// ----------------------------------------------------------------------------
// Pixmap Bindings
// ----------------------------------------------------------------------------
int skiada_pixmap_create(SkPixmap** result) noexcept
{
  if (!result) return 2;
  *result = nullptr;
  try {
    *result = new SkPixmap();
    return 0;
  } catch (const std::bad_alloc&) { return 1; }
    catch (...) { return 2; }
}

void skiada_pixmap_reset(SkPixmap* pixmap)
{
  pixmap->reset();
}

void skiada_pixmap_destroy(SkPixmap* pixmap)
{
  delete pixmap;
}

const void* skiada_pixmap_get_addr(SkPixmap* pixmap)
{
  return pixmap->addr();
}

size_t skiada_pixmap_get_row_bytes(SkPixmap* pixmap)
{
  return pixmap->rowBytes();
}

int skiada_pixmap_get_width(SkPixmap* pixmap)
{
  return pixmap->width();
}

int skiada_pixmap_get_height(SkPixmap* pixmap)
{
  return pixmap->height();
}

// ----------------------------------------------------------------------------
// Paint Bindings
// ----------------------------------------------------------------------------
int skiada_paint_create(SkPaint** result) noexcept
{
  if (!result) return 2;
  *result = nullptr;
  try {
    *result = new SkPaint();
    return 0;
  } catch (const std::bad_alloc&) { return 1; }
    catch (...) { return 2; }
}

void skiada_paint_destroy(SkPaint* paint)
{
  delete paint;
}

void skiada_paint_set_color(SkPaint* paint, SkColor color)
{
  paint->setColor(color);
}

void skiada_paint_set_style(SkPaint* paint, int style)
{
  paint->setStyle(static_cast<SkPaint::Style>(style));
}

void skiada_paint_set_stroke_width(SkPaint* paint, float width)
{
  paint->setStrokeWidth(width);
}

// SkPaint::getStrokeWidth(), getStrokeCap(), and setStrokeCap().
float skiada_paint_get_stroke_width(SkPaint* paint)
{
  return paint->getStrokeWidth();
}

int skiada_paint_get_stroke_cap(SkPaint* paint)
{
  return static_cast<int>(paint->getStrokeCap());
}

void skiada_paint_set_stroke_cap(SkPaint* paint, int cap)
{
  paint->setStrokeCap(static_cast<SkPaint::Cap>(cap));
}

void skiada_paint_set_antialias(SkPaint* paint, int antialias)
{
  paint->setAntiAlias(antialias != 0);
}

// SkColorFilters::Blend(SkColor, SkBlendMode), with exception transport only.
int skiada_color_filter_blend(SkColor color, int mode,
                              SkColorFilter** result) noexcept
{
  if (!result) return 2;
  *result = nullptr;
  try {
    *result = SkColorFilters::Blend(
      color, static_cast<SkBlendMode>(mode)).release();
    return 0;
  } catch (const std::bad_alloc&) {
    return 1;
  } catch (...) {
    return 2;
  }
}

void skiada_color_filter_unref(SkColorFilter* filter)
{
  if (filter) filter->unref();
}

// SkPaint::setColorFilter retains the borrowed input; null clears the filter.
int skiada_paint_set_color_filter(SkPaint* paint,
                                  SkColorFilter* filter) noexcept
{
  try {
    paint->setColorFilter(sk_ref_sp(filter));
    return 0;
  } catch (const std::bad_alloc&) {
    return 1;
  } catch (...) {
    return 2;
  }
}

// ----------------------------------------------------------------------------
// Canvas Bindings
// ----------------------------------------------------------------------------
int skiada_canvas_clear(SkCanvas* canvas, SkColor color) noexcept
{
  try {
    canvas->clear(color);
    return 0;
  } catch (const std::bad_alloc&) { return 1; }
    catch (...) { return 2; }
}

int skiada_canvas_draw_rect (SkCanvas* canvas,
                              float left,
                              float top,
                              float right,
                              float bottom,
                              SkPaint* paint) noexcept
{
  try {
    SkRect rect = SkRect::MakeLTRB(left, top, right, bottom);
    canvas->drawRect(rect, *paint);
    return 0;
  } catch (const std::bad_alloc&) { return 1; }
    catch (...) { return 2; }
}



// SkCanvas::drawLine(x0, y0, x1, y1, const SkPaint&).
// Status transports C++ failures only; paint semantics remain caller-owned.
int skiada_canvas_draw_line(SkCanvas* canvas,
                            float x1, float y1, float x2, float y2,
                            SkPaint* paint) noexcept
{
  try {
    canvas->drawLine(x1, y1, x2, y2, *paint);
    return 0;
  } catch (const std::bad_alloc&) {
    return 1;
  } catch (...) {
    return 2;
  }
}

int skiada_canvas_draw_image_rect(SkCanvas* canvas,
                                   void* image,
                                   float left,
                                   float top,
                                   float right,
                                   float bottom,
                                   int filter_mode,
                                   int mipmap_mode,
                                   SkPaint* paint) noexcept
{
  try {
    SkRect dest = SkRect::MakeLTRB(left, top, right, bottom);
    SkSamplingOptions sampling(
      static_cast<SkFilterMode>(filter_mode),
      static_cast<SkMipmapMode>(mipmap_mode));

    canvas->drawImageRect(
      static_cast<SkImage*>(image),
      dest,
      sampling,
      paint);
    return 0;
  } catch (const std::bad_alloc&) { return 1; }
    catch (...) { return 2; }
}

int skiada_canvas_draw_round_rect(SkCanvas* canvas,
                                   float left,
                                   float top,
                                   float right,
                                   float bottom,
                                   float rx,
                                   float ry,
                                   SkPaint* paint) noexcept
{
  try {
    SkRect rect = SkRect::MakeLTRB(left, top, right, bottom);
    canvas->drawRoundRect(rect, rx, ry, *paint);
    return 0;
  } catch (const std::bad_alloc&) { return 1; }
    catch (...) { return 2; }
}



// SkCanvas::save returns the stack count usable by restoreToCount.
int skiada_canvas_save(SkCanvas* canvas)
{
  return canvas->save();
}

// SkCanvas::saveLayer(const SkRect&, const SkPaint*).
int skiada_canvas_save_layer(SkCanvas* canvas,
                                float left,
                                float top,
                                float right,
                                float bottom,
                                SkPaint* paint,
                                int* count) noexcept
{
  if (!count) return 2;
  *count = 0;
  try {
    const SkRect bounds = SkRect::MakeLTRB(left, top, right, bottom);
    *count = canvas->saveLayer(bounds, paint);
    return 0;
  } catch (const std::bad_alloc&) { return 1; }
    catch (...) { return 2; }
}

int skiada_canvas_restore(SkCanvas* canvas) noexcept
{
  try {
    canvas->restore();
    return 0;
  } catch (const std::bad_alloc&) { return 1; }
    catch (...) { return 2; }
}

int skiada_canvas_get_save_count(SkCanvas* canvas)
{
  return canvas->getSaveCount();
}

int skiada_canvas_restore_to_count(SkCanvas* canvas, int save_count) noexcept
{
  try {
    canvas->restoreToCount(save_count);
    return 0;
  } catch (const std::bad_alloc&) { return 1; }
    catch (...) { return 2; }
}

int skiada_canvas_scale(SkCanvas* canvas, float sx, float sy) noexcept
{
  try {
    canvas->scale(sx, sy);
    return 0;
  } catch (const std::bad_alloc&) { return 1; }
    catch (...) { return 2; }
}

int skiada_canvas_translate(SkCanvas* canvas, float dx, float dy) noexcept
{
  try {
    canvas->translate(dx, dy);
    return 0;
  } catch (const std::bad_alloc&) { return 1; }
    catch (...) { return 2; }
}

// SkCanvas::clipRect(const SkRect&, SkClipOp, bool).
int skiada_canvas_clip_rect(SkCanvas* canvas,
                             float left,
                             float top,
                             float right,
                             float bottom,
                             int operation,
                             int antialias) noexcept
{
  try {
    const SkRect rect = SkRect::MakeLTRB(left, top, right, bottom);
    canvas->clipRect(rect, static_cast<SkClipOp>(operation), antialias != 0);
    return 0;
  } catch (const std::bad_alloc&) { return 1; }
    catch (...) { return 2; }
}

// ----------------------------------------------------------------------------
// SkData, SkImage & SVGDOM Bindings
// ----------------------------------------------------------------------------
int skiada_data_make_from_file_name(const char* path, SkData** result) noexcept
{
  if (!result) return 2;
  *result = nullptr;
  try {
    *result = SkData::MakeFromFileName(path).release();
    return 0;
  } catch (const std::bad_alloc&) { return 1; }
    catch (...) { return 2; }
}

void skiada_data_unref(void* data)
{
  if (data)
    static_cast<SkData*>(data)->unref();
}

static_assert(kUnknown_SkAlphaType == 0 && kOpaque_SkAlphaType == 1 &&
              kPremul_SkAlphaType == 2 && kUnpremul_SkAlphaType == 3);
int skiada_image_deferred_from_encoded_data(SkData* data,
                                             int has_alpha, int alpha,
                                             SkImage** result) noexcept
{
  if (!result) return 2;
  *result = nullptr;
  try {
    const std::optional<SkAlphaType> alpha_type =
      has_alpha ? std::optional<SkAlphaType>(static_cast<SkAlphaType>(alpha))
                : std::nullopt;
    *result = SkImages::DeferredFromEncodedData(
      sk_ref_sp(data), alpha_type).release();
    return 0;
  } catch (const std::bad_alloc&) { return 1; }
    catch (...) { return 2; }
}

void skiada_image_unref(void* image)
{
  if (image)
    static_cast<SkImage*>(image)->unref();
}

int skiada_image_unique(void* image)
{
  return static_cast<SkImage*>(image)->unique() ? 1 : 0;
}

int skiada_image_get_width(void* image)
{
  return static_cast<SkImage*>(image)->width();
}

int skiada_image_get_height(void* image)
{
  return static_cast<SkImage*>(image)->height();
}

int skiada_filestream_create(const char* path, SkFILEStream** result) noexcept
{
  if (!result) return 2;
  *result = nullptr;
  try {
    *result = new SkFILEStream(path);
    return 0;
  } catch (const std::bad_alloc&) { return 1; }
    catch (...) { return 2; }
}

int skiada_filestream_is_valid(void* stream)
{
  return static_cast<SkFILEStream*>(stream)->isValid() ? 1 : 0;
}

void skiada_filestream_destroy(void* stream)
{
  delete static_cast<SkFILEStream*>(stream);
}

int skiada_svgdom_make_from_stream(SkFILEStream* stream,
                                    SkSVGDOM** result) noexcept
{
  if (!result) return 2;
  *result = nullptr;
  if (!stream) return 2;
  try {
    SkStream* input = stream;
    *result = SkSVGDOM::MakeFromStream(*input).release();
    return 0;
  } catch (const std::bad_alloc&) { return 1; }
    catch (...) { return 2; }
}

void skiada_svgdom_unref(void* dom)
{
  if (dom)
    static_cast<SkSVGDOM*>(dom)->unref();
}

int skiada_svgdom_unique(void* dom)
{
  return static_cast<SkSVGDOM*>(dom)->unique() ? 1 : 0;
}

void skiada_svgdom_set_container_size(void* dom, float w, float h)
{
  static_cast<SkSVGDOM*>(dom)->setContainerSize(SkSize::Make(w, h));
}

void skiada_svgdom_get_container_size(void* dom, float* w, float* h)
{
  SkSize size = static_cast<SkSVGDOM*>(dom)->containerSize();

  if (w)
    *w = size.width();

  if (h)
    *h = size.height();
}

int skiada_svgdom_render(void* dom, SkCanvas* canvas) noexcept
{
  try {
    static_cast<SkSVGDOM*>(dom)->render(canvas);
    return 0;
  } catch (const std::bad_alloc&) { return 1; }
    catch (...) { return 2; }
}

// ----------------------------------------------------------------------------
// Public font-manager factories. Target selection belongs to Fonts.Skia.
// Factory outputs transfer one owned reference. No default-selection wrapper.
// ----------------------------------------------------------------------------
// Public SkRefCntBase::ref inherited by SkFontMgr. One native retain only.
void skiada_fontmgr_ref(SkFontMgr* manager)
{
  if (manager) manager->ref();
}

void skiada_fontmgr_unref(SkFontMgr* manager)
{
  if (manager) manager->unref();
}

#if defined(__linux__) || defined(__FreeBSD__)
int skiada_fontscanner_make_freetype(SkFontScanner** result) noexcept
{
  if (!result) return 2;
  *result = nullptr;
  try {
    *result = SkFontScanner_Make_FreeType().release();
    return 0;
  } catch (const std::bad_alloc&) {
    return 1;
  } catch (...) {
    return 2;
  }
}

// The scanner is consumed on every valid call, including null/throwing results.
// FcConfig ownership follows SkFontMgr_New_FontConfig's public contract.
int skiada_fontmgr_new_fontconfig(FcConfig* config,
                                  SkFontScanner** scanner,
                                  SkFontMgr** result) noexcept
{
  if (!scanner || !result) return 2;
  *result = nullptr;
  std::unique_ptr<SkFontScanner> owned_scanner(*scanner);
  *scanner = nullptr;
  try {
    *result = SkFontMgr_New_FontConfig(
      config, std::move(owned_scanner)).release();
    return 0;
  } catch (const std::bad_alloc&) {
    return 1;
  } catch (...) {
    return 2;
  }
}
#endif

#if defined(SK_BUILD_FOR_WIN)
int skiada_fontmgr_new_directwrite(IDWriteFactory* factory,
                                   IDWriteFontCollection* collection,
                                   SkFontMgr** result) noexcept
{
  if (!result) return 2;
  *result = nullptr;
  try {
    *result = SkFontMgr_New_DirectWrite(factory, collection).release();
    return 0;
  } catch (const std::bad_alloc&) {
    return 1;
  } catch (...) {
    return 2;
  }
}
#endif

#if defined(SK_BUILD_FOR_MAC)
int skiada_fontmgr_new_coretext(CTFontCollectionRef collection,
                               SkFontMgr** result) noexcept
{
  if (!result) return 2;
  *result = nullptr;
  try {
    *result = SkFontMgr_New_CoreText(collection).release();
    return 0;
  } catch (const std::bad_alloc&) {
    return 1;
  } catch (...) {
    return 2;
  }
}
#endif

// ----------------------------------------------------------------------------
// SkParagraph Bindings
// Checked construction/layout operations return 0 on success, 1 for allocation
// failure, and 2 for other failures; their C++ exceptions stay inside the ABI.
// ----------------------------------------------------------------------------
struct skiada_string_view
{
  const char* data;
  size_t size;
};

float skiada_scalar_infinity() noexcept
{
  return SK_ScalarInfinity;
}

int skiada_unicode_icu_make(SkUnicode** result) noexcept
{
  if (!result) return 2;
  *result = nullptr;
  try {
    *result = SkUnicodes::ICU::Make().release();
    return 0;
  } catch (const std::bad_alloc&) {
    return 1;
  } catch (...) {
    return 2;
  }
}

void skiada_unicode_unref(SkUnicode* unicode)
{
  if (unicode) unicode->unref();
}

int skiada_text_style_create(skia::textlayout::TextStyle** result) noexcept
{
  if (!result) return 2;
  *result = nullptr;
  try {
    *result = new skia::textlayout::TextStyle();
    return 0;
  } catch (const std::bad_alloc&) {
    return 1;
  } catch (...) {
    return 2;
  }
}

void skiada_text_style_destroy (skia::textlayout::TextStyle* style)
{
  delete style;
}

void skiada_text_style_set_font_size (skia::textlayout::TextStyle* style,
                                      float size)
{
  style->setFontSize(size);
}

void skiada_text_style_set_font_style(
  skia::textlayout::TextStyle* style,
  int weight,
  int width,
  int slant)
{
  style->setFontStyle(
    SkFontStyle(weight, width, static_cast<SkFontStyle::Slant>(slant)));
}

// Thin ABI bridge for TextStyle::setFontFamilies().
int skiada_text_style_set_font_families(
  skia::textlayout::TextStyle* style,
  const skiada_string_view* values, size_t count) noexcept
{
  if (!style || (count && !values)) return 2;
  try {
    std::vector<SkString> families;
    families.reserve(count);
    for (size_t i = 0; i < count; ++i) {
      if (values[i].size && !values[i].data) return 2;
      families.emplace_back(values[i].data, values[i].size);
    }
    style->setFontFamilies(families);
    return 0;
  } catch (const std::bad_alloc&) {
    return 1;
  } catch (...) {
    return 2;
  }
}

void skiada_text_style_set_color(skia::textlayout::TextStyle* style,
                                 uint32_t color)
{
  style->setColor(color);
}

void skiada_text_style_set_decoration(
  skia::textlayout::TextStyle* style, int decoration)
{
  style->setDecoration(
    static_cast<skia::textlayout::TextDecoration>(decoration));
}

int skiada_strut_style_create(skia::textlayout::StrutStyle** result) noexcept
{
  if (!result) return 2;
  *result = nullptr;
  try {
    *result = new skia::textlayout::StrutStyle();
    return 0;
  } catch (const std::bad_alloc&) {
    return 1;
  } catch (...) {
    return 2;
  }
}

void skiada_strut_style_destroy(skia::textlayout::StrutStyle* strut_style)
{
  delete strut_style;
}

int skiada_strut_style_set_font_families(
  skia::textlayout::StrutStyle* style,
  const skiada_string_view* values, size_t count) noexcept
{
  if (!style || (count && !values)) return 2;
  try {
    std::vector<SkString> families;
    families.reserve(count);
    for (size_t i = 0; i < count; ++i) {
      if (values[i].size && !values[i].data) return 2;
      families.emplace_back(values[i].data, values[i].size);
    }
    style->setFontFamilies(families);
    return 0;
  } catch (const std::bad_alloc&) {
    return 1;
  } catch (...) {
    return 2;
  }
}

void skiada_strut_style_set_font_size(skia::textlayout::StrutStyle* strut_style,
                                  float size)
{
  strut_style->setFontSize(size);
}

void skiada_strut_style_set_font_style(
  skia::textlayout::StrutStyle* strut_style,
  int weight,
  int width,
  int slant)
{
  strut_style->setFontStyle(
    SkFontStyle(weight, width, static_cast<SkFontStyle::Slant>(slant)));
}

void skiada_strut_style_set_strut_enabled(
  skia::textlayout::StrutStyle* strut_style,
  int enabled)
{
  strut_style->setStrutEnabled(enabled != 0);
}

void skiada_strut_style_set_force_strut_height(
  skia::textlayout::StrutStyle* strut_style,
  int force)
{
  strut_style->setForceStrutHeight(force != 0);
}

int skiada_paragraph_style_set_strut_style(
  skia::textlayout::ParagraphStyle* paragraph_style,
  skia::textlayout::StrutStyle* style) noexcept
{
  if (!paragraph_style || !style) return 2;
  try {
    paragraph_style->setStrutStyle(*style);
    return 0;
  } catch (const std::bad_alloc&) {
    return 1;
  } catch (...) {
    return 2;
  }
}

int skiada_paragraph_style_create(
  skia::textlayout::ParagraphStyle** result) noexcept
{
  if (!result) return 2;
  *result = nullptr;
  try {
    *result = new skia::textlayout::ParagraphStyle();
    return 0;
  } catch (const std::bad_alloc&) {
    return 1;
  } catch (...) {
    return 2;
  }
}

void skiada_paragraph_style_destroy(
  skia::textlayout::ParagraphStyle* paragraph_style)
{
  delete paragraph_style;
}

int skiada_paragraph_style_set_text_style(
  skia::textlayout::ParagraphStyle* paragraph_style,
  skia::textlayout::TextStyle* style) noexcept
{
  if (!paragraph_style || !style) return 2;
  try {
    paragraph_style->setTextStyle(*style);
    return 0;
  } catch (const std::bad_alloc&) {
    return 1;
  } catch (...) {
    return 2;
  }
}

int skiada_font_collection_create(
  skia::textlayout::FontCollection** result) noexcept
{
  if (!result) return 2;
  *result = nullptr;
  try {
    *result = new skia::textlayout::FontCollection();
    return 0;
  } catch (const std::bad_alloc&) {
    return 1;
  } catch (...) {
    return 2;
  }
}

void skiada_font_collection_unref(
  skia::textlayout::FontCollection* collection)
{
  if (collection) collection->unref();
}

int skiada_font_collection_set_default_font_manager(
  skia::textlayout::FontCollection* collection,
  SkFontMgr* font_mgr) noexcept
{
  if (!collection) return 2;
  try {
    collection->setDefaultFontManager(sk_ref_sp(font_mgr));
    return 0;
  } catch (const std::bad_alloc&) {
    return 1;
  } catch (...) {
    return 2;
  }
}

int skiada_paragraph_builder_make(
  skia::textlayout::ParagraphStyle* paragraph_style,
  skia::textlayout::FontCollection* font_collection,
  SkUnicode* unicode,
  skia::textlayout::ParagraphBuilder** result) noexcept
{
  if (!result) return 2;
  *result = nullptr;
  if (!paragraph_style || !font_collection) return 2;
  try {
    auto builder = skia::textlayout::ParagraphBuilder::make(
      *paragraph_style, sk_ref_sp(font_collection), sk_ref_sp(unicode));
    *result = builder.release();
    return 0;
  } catch (const std::bad_alloc&) {
    return 1;
  } catch (...) {
    return 2;
  }
}

void skiada_paragraph_builder_destroy(
  skia::textlayout::ParagraphBuilder* builder)
{
  delete builder;
}

int skiada_paragraph_builder_add_text(
  skia::textlayout::ParagraphBuilder* builder,
  const char* text, size_t len) noexcept
{
  if (!builder || !text) return 2;
  try {
    builder->addText(text, len);
    return 0;
  } catch (const std::bad_alloc&) {
    return 1;
  } catch (...) {
    return 2;
  }
}

int skiada_paragraph_builder_build(
  skia::textlayout::ParagraphBuilder* builder,
  skia::textlayout::Paragraph** result) noexcept
{
  if (!result) return 2;
  *result = nullptr;
  if (!builder) return 2;
  try {
    auto paragraph = builder->Build();
    *result = paragraph.release();
    return 0;
  } catch (const std::bad_alloc&) {
    return 1;
  } catch (...) {
    return 2;
  }
}

void skiada_paragraph_destroy(skia::textlayout::Paragraph* paragraph)
{
  delete paragraph;
}

int skiada_paragraph_layout(skia::textlayout::Paragraph* paragraph,
                            float max_width) noexcept
{
  if (!paragraph) return 2;
  try {
    paragraph->layout(max_width);
    return 0;
  } catch (const std::bad_alloc&) {
    return 1;
  } catch (...) {
    return 2;
  }
}


float skiada_paragraph_get_max_intrinsic_width(
  skia::textlayout::Paragraph* paragraph)
{
  return paragraph->getMaxIntrinsicWidth();
}

float skiada_paragraph_get_height(skia::textlayout::Paragraph* paragraph)
{
  return paragraph->getHeight();
}

size_t skiada_paragraph_get_line_count(skia::textlayout::Paragraph* paragraph)
{
  return paragraph->lineNumber();
}

int skiada_paragraph_get_glyph_position_at_coordinate(
  skia::textlayout::Paragraph* paragraph,
  float dx,
  float dy,
  int32_t* out_position,
  int32_t* out_affinity) noexcept
{
  if (!out_position || !out_affinity) return 2;
  *out_position = 0;
  *out_affinity = 0;
  if (!paragraph) return 2;
  try {
    const auto pos = paragraph->getGlyphPositionAtCoordinate(dx, dy);
    *out_position = pos.position;
    *out_affinity = static_cast<int32_t>(pos.affinity);
    return 0;
  } catch (const std::bad_alloc&) { return 1; }
    catch (...) { return 2; }
}

struct skiada_paragraph_text_box
{
  float left;
  float top;
  float right;
  float bottom;
  int direction;
};

int skiada_paragraph_get_rects_for_range(
  skia::textlayout::Paragraph* paragraph,
  unsigned start,
  unsigned end_idx,
  int height_style,
  int width_style,
  skiada_paragraph_text_box* out_rects,
  size_t out_rect_capacity, size_t* result) noexcept
{
  if (!result) return 2;
  *result = 0;
  if (!paragraph) return 2;
  try {
    auto rects = paragraph->getRectsForRange(
      start,
      end_idx,
      static_cast<skia::textlayout::RectHeightStyle>(height_style),
      static_cast<skia::textlayout::RectWidthStyle>(width_style));

    if (out_rects)
    {
      size_t count = std::min(rects.size(), out_rect_capacity);

      for (size_t i = 0; i < count; ++i)
      {
        out_rects[i].left = rects[i].rect.fLeft;
        out_rects[i].top = rects[i].rect.fTop;
        out_rects[i].right = rects[i].rect.fRight;
        out_rects[i].bottom = rects[i].rect.fBottom;
        out_rects[i].direction =
          rects[i].direction == skia::textlayout::TextDirection::kRtl
            ? 1
            : 0;
      }
    }

    *result = rects.size();
    return 0;
  } catch (const std::bad_alloc&) {
    return 1;
  } catch (...) {
    return 2;
  }
}


int skiada_paragraph_paint(skia::textlayout::Paragraph* paragraph,
                        SkCanvas* canvas,
                        float x,
                        float y) noexcept
{
  try {
    paragraph->paint(canvas, x, y);
    return 0;
  } catch (const std::bad_alloc&) { return 1; }
    catch (...) { return 2; }
}

// ----------------------------------------------------------------------------
// Stream Bindings
// ----------------------------------------------------------------------------
int skiada_filewstream_create(const char* path, SkFILEWStream** result) noexcept
{
  if (!result) return 2;
  *result = nullptr;
  if (!path) return 2;
  try {
    *result = new SkFILEWStream(path);
    return 0;
  } catch (const std::bad_alloc&) { return 1; }
    catch (...) { return 2; }
}

int skiada_filewstream_is_valid(void* stream)
{
  return static_cast<SkFILEWStream*>(stream)->isValid() ? 1 : 0;
}

void skiada_filewstream_destroy(void* stream)
{
  delete static_cast<SkFILEWStream*>(stream);
}

// ----------------------------------------------------------------------------
// Encoder Bindings
// ----------------------------------------------------------------------------
int skiada_pngencoder_options_create(SkPngEncoder::Options** result) noexcept
{
  if (!result) return 2;
  *result = nullptr;
  try {
    *result = new SkPngEncoder::Options();
    return 0;
  } catch (const std::bad_alloc&) { return 1; }
    catch (...) { return 2; }
}

void skiada_pngencoder_options_destroy(SkPngEncoder::Options* options)
{
  delete options;
}

int skiada_pngencoder_encode(void* stream, const SkPixmap* pixmap,
                            const SkPngEncoder::Options* options,
                            int* encoded) noexcept
{
  if (!encoded) return 2;
  *encoded = 0;
  if (!stream || !pixmap || !options) return 2;
  try {
    SkFILEWStream* file = static_cast<SkFILEWStream*>(stream);
    SkWStream* destination = file;
    *encoded = SkPngEncoder::Encode(destination, *pixmap, *options) ? 1 : 0;
    return 0;
  } catch (const std::bad_alloc&) { return 1; }
    catch (...) { return 2; }
}

}  // extern "C"
