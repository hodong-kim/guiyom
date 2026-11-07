// ============================================================================
// guiyom-renderer-skia-native.cpp
// Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
// STRICTLY CONFIDENTIAL & PROPRIETARY
// ============================================================================
// C++ implementation portion of Guiyom.Renderer.Skia, not a Skia binding.
// Only the concrete Ada Renderer body imports this private C ABI. It borrows
// the renderer's live Canvas/Paint and batch-owned Paragraph for this call.
// No handles are retained. Composition and temporary values belong here;
// every native operation uses a public declaration of the pinned Skia API.
// Stack values avoid heap wrappers solely for FFI; Skia itself may allocate.
// Failure invalidates the current frame through the existing Renderer path;
// drawing is not transactional, but paint and canvas state are preserved.
// See docs/architecture/package-boundaries.md#skia-renderer-native-implementation.
#include "skia-config.h"
#include "include/core/SkCanvas.h"
#include "include/core/SkColorFilter.h"
#include "include/core/SkPaint.h"
#include "include/core/SkPath.h"
#include "include/core/SkPathBuilder.h"
#include "include/core/SkRRect.h"
#include "include/effects/SkDashPathEffect.h"
#include "modules/skparagraph/include/Paragraph.h"
#include <cmath>
#include <new>

// Matches Renderer.Skia's private C-convention four-float value record.
struct GuiyomSelectionRect {
  float left;
  float top;
  float right;
  float bottom;
};

extern "C" {
int guiyom_renderer_skia_draw_dashed_r_rect(SkCanvas* canvas,
                                          float left,
                                          float top,
                                          float right,
                                          float bottom,
                                          float rx,
                                          float ry,
                                          float stroke_width,
                                          SkPaint* paint) noexcept
{
  if (!canvas || !paint) return 2;
  try {
    const float effective_stroke = stroke_width < 1.0f ? 1.0f : stroke_width;
    const SkScalar intervals[] =
      {effective_stroke * 3.0f, effective_stroke * 2.0f};
    SkPaint dashed_paint(*paint);
    dashed_paint.setStyle(SkPaint::kStroke_Style);
    dashed_paint.setStrokeWidth(effective_stroke);
    dashed_paint.setPathEffect(SkDashPathEffect::Make(intervals, 0.0f));
    const SkRect rect = SkRect::MakeLTRB(left, top, right, bottom);
    canvas->drawRoundRect(rect, rx, ry, dashed_paint);

    return 0;
  } catch (const std::bad_alloc&) {
    return 1;
  } catch (...) {
    return 2;
  }
}

int guiyom_renderer_skia_fill_triangle(SkCanvas* canvas,
                                float origin_x, float origin_y,
                                float x1, float y1, float x2, float y2,
                                float x3, float y3, SkPaint* paint) noexcept
{
  if (!canvas || !paint) return 2;
  try {
    const SkPoint points[] = {{x1, y1}, {x2, y2}, {x3, y3}};
    const SkPath path = SkPath::Polygon({points, 3}, true,
                                       SkPathFillType::kWinding, true);
    SkPaint fill_paint(*paint);
    fill_paint.setStyle(SkPaint::kFill_Style);
    SkAutoCanvasRestore restore(canvas, true);
    canvas->translate(origin_x, origin_y);
    canvas->drawPath(path, fill_paint);

    return 0;
  } catch (const std::bad_alloc&) {
    return 1;
  } catch (...) {
    return 2;
  }
}

int guiyom_renderer_skia_r_rect_corners(SkCanvas* canvas,
                                         float left,
                                         float top,
                                         float right,
                                         float bottom,
                                         float top_left,
                                         float top_right,
                                         float bottom_right,
                                         float bottom_left,
                                         float stroke_width, int outline,
                                         SkPaint* paint) noexcept
{
  if (!canvas || !paint) return 2;
  try {
    const SkRect rect = SkRect::MakeLTRB(left, top, right, bottom);
    const SkVector radii[4] = {
      {top_left, top_left},
      {top_right, top_right},
      {bottom_right, bottom_right},
      {bottom_left, bottom_left},
    };
    SkRRect rrect;
    rrect.setRectRadii(rect, radii);
    SkPaint local_paint(*paint);
    if (outline) {
      local_paint.setStyle(SkPaint::kStroke_Style);
      local_paint.setStrokeWidth(stroke_width < 1.0f ? 1.0f : stroke_width);
    } else {
      local_paint.setStyle(SkPaint::kFill_Style);
    }
    canvas->drawRRect(rrect, local_paint);

    return 0;
  } catch (const std::bad_alloc&) {
    return 1;
  } catch (...) {
    return 2;
  }
}

// An ordinary outline is the difference of two rounded contours. SkRRect's
// public inset also normalizes asymmetric inner radii to the reduced extents.
// One coverage operation avoids alpha seams; local Paint leaves caller state
// unchanged. No retained native object, clip mutation or layer is introduced.
int guiyom_renderer_skia_inset_r_rect_border(
  SkCanvas* canvas, float left, float top, float right, float bottom,
  float top_left, float top_right, float bottom_right, float bottom_left,
  float width, SkPaint* paint) noexcept
{
  if (!canvas || !paint) return 2;
  if (width == 0) return 0;
  try {
    const SkVector radii[4] = {
      {top_left, top_left}, {top_right, top_right},
      {bottom_right, bottom_right}, {bottom_left, bottom_left}
    };
    SkRRect outer;
    outer.setRectRadii(SkRect::MakeLTRB(left, top, right, bottom), radii);
    SkPaint local(*paint);
    local.setStyle(SkPaint::kFill_Style);
    if (width >= (right - left) / 2 || width >= (bottom - top) / 2) {
      canvas->drawRRect(outer, local);
    } else {
      SkRRect inner;
      outer.inset(width, width, &inner);
      canvas->drawDRRect(outer, inner, local);
    }
    return 0;
  } catch (const std::bad_alloc&) {
    return 1;
  } catch (...) {
    return 2;
  }
}

// Selection rectangles are already provider-resolved paragraph-local geometry.
// Clip before building the union and before saveLayer: extreme logical extents
// must never become unbounded temporary raster allocations. No paragraph is
// replayed per rectangle; each call paints at most two paragraph passes.
// Foreground replacement deliberately tints color glyph pixels as well.
int guiyom_renderer_skia_draw_selected_paragraph(
  skia::textlayout::Paragraph* paragraph, SkCanvas* canvas, float x, float y,
  const GuiyomSelectionRect* rectangles, size_t count,
  SkColor background, SkColor foreground) noexcept
{
  if (!paragraph || !canvas || !rectangles || count == 0 || count > 4096 ||
      !std::isfinite(x) || !std::isfinite(y)) {
    return 2;
  }
  try {
    SkAutoCanvasRestore frame_restore(canvas, true);
    canvas->translate(x, y);
    SkRect clip;
    if (!canvas->getLocalClipBounds(&clip)) {
      return 0;
    }
    SkPathBuilder builder;
    for (size_t i = 0; i < count; ++i) {
      const auto& r = rectangles[i];
      if (!std::isfinite(r.left) || !std::isfinite(r.top) ||
          !std::isfinite(r.right) || !std::isfinite(r.bottom) ||
          r.left > r.right || r.top > r.bottom) {
        return 2;
      }
      SkRect bounded = SkRect::MakeLTRB(r.left, r.top, r.right, r.bottom);
      if (bounded.intersect(clip) && !bounded.isEmpty()) {
        builder.addRect(bounded);
      }
    }
    const SkPath region = builder.detach();
    if (region.isEmpty()) {
      paragraph->paint(canvas, 0, 0);
      return 0;
    }
    {
      SkAutoCanvasRestore normal_restore(canvas, true);
      canvas->clipPath(region, SkClipOp::kDifference, false);
      paragraph->paint(canvas, 0, 0);
    }
    SkPaint background_paint;
    background_paint.setColor(background);
    canvas->drawPath(region, background_paint);
    {
      SkAutoCanvasRestore selected_restore(canvas, true);
      canvas->clipPath(region, SkClipOp::kIntersect, false);
      SkRect layer_bounds;
      if (!canvas->getLocalClipBounds(&layer_bounds) || layer_bounds.isEmpty()) {
        return 0;
      }
      SkPaint foreground_paint;
      foreground_paint.setColorFilter(
        SkColorFilters::Blend(foreground, SkBlendMode::kSrcIn));
      canvas->saveLayer(layer_bounds, &foreground_paint);
      paragraph->paint(canvas, 0, 0);
    }
    return 0;
  } catch (const std::bad_alloc&) {
    return 1;
  } catch (...) {
    return 2;
  }
}

} // extern "C"
