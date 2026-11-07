// ============================================================================
// guiyom-text_layout-skia-native.cpp
// Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
// STRICTLY CONFIDENTIAL & PROPRIETARY
// ============================================================================
// Private implementation of Guiyom.Text_Layout.Skia, not a thin Skia binding.
// Borrows one stable, already laid-out Paragraph for this synchronous call.
// Public Skia traversals may populate paragraph/font caches; no handle escapes.
// The result bounds current stored paint operands, not shaping history or
// arbitrary future renderer transforms. The Ada owner constructs only solid
// color/optional underline with the same declared font size and forced strut;
// other style features are excluded by that owner precondition. Actual paint
// operations are independently qualified below, including fallback fonts.
#include "skia-config.h"
#include "include/core/SkFont.h"
#include "include/core/SkFontMetrics.h"
#include "include/core/SkPaint.h"
#include "include/core/SkSpan.h"
#include "include/core/SkTextBlob.h"
#include "modules/skparagraph/include/Paragraph.h"
#include "modules/skparagraph/include/ParagraphPainter.h"
#include <algorithm>
#include <array>
#include <cmath>
#include <cstdint>
#include <limits>
#include <new>
#include <stdexcept>
#include <variant>

static_assert(std::numeric_limits<SkScalar>::is_iec559 &&
              std::numeric_limits<SkScalar>::radix == 2 &&
              std::numeric_limits<SkScalar>::digits == 24,
              "numeric envelope requires IEEE binary32 SkScalar");

namespace {
using skia::textlayout::Paragraph;
using skia::textlayout::ParagraphPainter;

// Positive upper bounds, not rounded signed sums: cancellation cannot conceal
// an intermediate operand. Each addition rounds outward before reuse.
struct Envelope {
  bool available = true;
  double maximum = 0;

  double magnitude(double value) {
    if (!std::isfinite(value)) {
      available = false;
      return 0;
    }
    const double result = std::abs(value);
    maximum = std::max(maximum, result);
    return result;
  }

  double sum(double a, double b) {
    const double result = std::nextafter(a + b,
      std::numeric_limits<double>::infinity());
    magnitude(result);
    return result;
  }

  double product(double a, double b) {
    const double result = std::nextafter(a * b,
      std::numeric_limits<double>::infinity());
    magnitude(result);
    return result;
  }

  double rect(const SkRect& r) {
    return std::max({magnitude(r.left()), magnitude(r.top()),
                     magnitude(r.right()), magnitude(r.bottom())});
  }

  void placed_rect(const SkRect& r, double offset) {
    sum(rect(r), offset);
  }
};

class OperandPainter final : public ParagraphPainter {
  Envelope& envelope;
  double translation = 0;
  unsigned translate_operations = 0;
  struct SavedTransform { double magnitude; unsigned operations; };
  std::array<SavedTransform, 64> saved{};
  size_t depth = 0;

  void paint(const SkPaintOrID& value, bool explicitly_filled = false) {
    if (!std::holds_alternative<SkPaint>(value)) {
      envelope.available = false;
      return;
    }
    const SkPaint& p = std::get<SkPaint>(value);
    if ((!explicitly_filled && p.getStyle() != SkPaint::kFill_Style) ||
        p.getShader() ||
        p.getPathEffect() || p.getMaskFilter() || p.getImageFilter() ||
        p.getColorFilter()) {
      envelope.available = false;
    }
    envelope.magnitude(p.getStrokeWidth());
    envelope.magnitude(p.getStrokeMiter());
    const auto color = p.getColor4f();
    envelope.magnitude(color.fR);
    envelope.magnitude(color.fG);
    envelope.magnitude(color.fB);
    envelope.magnitude(color.fA);
  }

  void rectangle(const SkRect& rect) {
    envelope.placed_rect(rect, translation);
  }

public:
  explicit OperandPainter(Envelope& result) : envelope(result) {}
  void finish() {
    if (depth != 0) throw std::logic_error("unbalanced paragraph painter");
  }

  void drawTextBlob(const sk_sp<SkTextBlob>& blob, SkScalar x, SkScalar y,
                    const SkPaintOrID& p) override {
    paint(p);
    if (!blob) throw std::logic_error("null paragraph text blob");
    const double offset = envelope.sum(translation,
      std::max(envelope.magnitude(x), envelope.magnitude(y)));
    envelope.placed_rect(blob->bounds(), offset);
  }

  void drawRect(const SkRect& rect, const SkPaintOrID& p) override {
    paint(p);
    rectangle(rect);
  }

  void drawFilledRect(const SkRect& rect,
                      const DecorationStyle& style) override {
    // DecorationStyle describes stroked decorations in general, but this
    // callback explicitly emits a filled rectangle (solid underline).
    paint(SkPaintOrID(style.skPaint()), true);
    envelope.magnitude(style.getStrokeWidth());
    if (style.getDashPathEffect()) envelope.available = false;
    rectangle(rect);
  }

  void drawTextShadow(const sk_sp<SkTextBlob>&, SkScalar, SkScalar,
                      SkColor, SkScalar) override {
    envelope.available = false;
  }
  void drawPath(const SkPath&, const DecorationStyle&) override {
    envelope.available = false;
  }
  void drawLine(SkScalar, SkScalar, SkScalar, SkScalar,
                const DecorationStyle&) override {
    envelope.available = false;
  }

  void clipRect(const SkRect& rect) override { rectangle(rect); }
  void translate(SkScalar x, SkScalar y) override {
    // The caller's binary32 budget charges at most two native translate
    // operations per active paint path. Count even zero/canceling operands;
    // restoring a saved transform restores its operation history as well.
    if (translate_operations < 3) ++translate_operations;
    if (translate_operations > 2) envelope.available = false;
    translation = envelope.sum(translation,
      std::max(envelope.magnitude(x), envelope.magnitude(y)));
  }
  void save() override {
    if (depth == saved.size()) {
      // A supported paragraph exceeded this collector's fixed capability.
      // Throw only an internal policy tag; no allocation or partial output.
      throw StackCapacity{};
    }
    saved[depth++] = {translation, translate_operations};
  }
  void restore() override {
    if (depth == 0) throw std::logic_error("paragraph painter stack underflow");
    const auto state = saved[--depth];
    translation = state.magnitude;
    translate_operations = state.operations;
  }

  struct StackCapacity {};
};

void inspect_font(const SkFont& font, Envelope& envelope) {
  const double size = envelope.magnitude(font.getSize());
  envelope.product(size, envelope.magnitude(font.getScaleX()));
  envelope.product(size, envelope.magnitude(font.getSkewX()));
  SkFontMetrics metrics{};
  envelope.magnitude(font.getMetrics(&metrics));
  const float values[] = {
    metrics.fTop, metrics.fAscent, metrics.fDescent, metrics.fBottom,
    metrics.fLeading, metrics.fAvgCharWidth, metrics.fMaxCharWidth,
    metrics.fXMin, metrics.fXMax, metrics.fXHeight, metrics.fCapHeight,
    metrics.fUnderlineThickness, metrics.fUnderlinePosition,
    metrics.fStrikeoutThickness, metrics.fStrikeoutPosition
  };
  for (const auto value : values) envelope.magnitude(value);
}

void inspect_glyphs(Paragraph& paragraph, Envelope& envelope) {
  std::array<SkRect, 256> bounds{};
  paragraph.visit([&](int, const Paragraph::VisitorInfo* info) {
    if (!info) return; // Public end-of-line marker.
    if (info->count < 0 ||
        (info->count && (!info->glyphs || !info->positions))) {
      throw std::logic_error("invalid paragraph glyph visit");
    }
    inspect_font(info->font, envelope);
    envelope.magnitude(info->advanceX);
    const double origin = std::max(envelope.magnitude(info->origin.x()),
                                   envelope.magnitude(info->origin.y()));
    for (int first = 0; first < info->count;) {
      const size_t count =
        std::min(bounds.size(), static_cast<size_t>(info->count - first));
      info->font.getBounds(
        SkSpan<const SkGlyphID>(info->glyphs + first, count),
        SkSpan<SkRect>(bounds.data(), count), nullptr);
      for (size_t index = 0; index < count; ++index) {
        const SkPoint position = info->positions[first + static_cast<int>(index)];
        const double offset = envelope.sum(origin,
          std::max(envelope.magnitude(position.x()),
                   envelope.magnitude(position.y())));
        envelope.placed_rect(bounds[index], offset);
      }
      first += static_cast<int>(count);
    }
  });
}
} // namespace

extern "C" int guiyom_text_layout_skia_numeric_envelope(
  Paragraph* paragraph, int known_empty, float declared_font_size,
  int64_t* bound) noexcept
{
  if (!bound) return 2;
  *bound = -1;
  if (!paragraph || (known_empty != 0 && known_empty != 1)) return 2;
  if (!std::isfinite(declared_font_size) || declared_font_size <= 0) return 3;
  try {
    Envelope envelope;
    envelope.magnitude(declared_font_size);
    // The layout constraint itself may legitimately be +infinity for no-wrap;
    // inspect finite resulting geometry instead, including empty paragraphs.
    envelope.magnitude(paragraph->getMaxIntrinsicWidth());
    envelope.magnitude(paragraph->getMinIntrinsicWidth());
    envelope.magnitude(paragraph->getHeight());
    const auto lines = paragraph->lineNumber();
    const float longest = paragraph->getLongestLine();
    // Only a caller-proven empty input with no lines can carry this unused
    // Skia sentinel. A nonempty shaping failure must not receive a certificate.
    if (known_empty && lines == 0 &&
        longest == -std::numeric_limits<float>::max()) {
      // No line operand exists; finite empty height/baselines remain checked.
    } else {
      if ((!known_empty && lines == 0) || longest < 0) return 3;
      envelope.magnitude(longest);
    }
    envelope.magnitude(paragraph->getAlphabeticBaseline());
    envelope.magnitude(paragraph->getIdeographicBaseline());
    OperandPainter painter(envelope);
    paragraph->paint(&painter, 0, 0);
    painter.finish();
    inspect_glyphs(*paragraph, envelope);
    if (!envelope.available) return 3;
    const double rounded = std::ceil(envelope.maximum);
    // int64 max converts to 2^63 in double; comparing against that rounded
    // value with <= would admit an undefined out-of-range integer conversion.
    if (!std::isfinite(rounded) || rounded < 0 ||
        rounded >= std::ldexp(1.0, 63)) return 3;
    *bound = static_cast<int64_t>(rounded);
    return 0;
  } catch (const OperandPainter::StackCapacity&) {
    return 3;
  } catch (const std::bad_alloc&) {
    return 1;
  } catch (...) {
    return 2;
  }
}
