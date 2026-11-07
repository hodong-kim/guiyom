// Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
// Isolated executable: tests the actual ABI implementation and public getters.
// No test observer or fault state is linked into the Guiyom library.
#include "../src/bindings/skia/skia-bindings.cpp"
#include <cstring>
#include <cstdio>
#include <stdexcept>

static void require(bool result, const char* message)
{
  if (!result) throw std::runtime_error(message);
}

template<class Style>
static void check_families(Style* style,
  int (*setter)(Style*, const skiada_string_view*, size_t) noexcept)
{
  require(setter(style, nullptr, 0) == 0 &&
          style->getFontFamilies().empty(), "empty family vector");
  const char empty[] = "";
  const char bytes[] = {'A', '\0', 'B', char(0xc3), char(0xa9)};
  char copied[] = "first";
  skiada_string_view values[] = {
    {copied, 5}, {bytes, sizeof(bytes)}, {empty, 0}
  };
  require(setter(style, values, 3) == 0, "family list setter");
  copied[0] = 'x';
  const auto& actual = style->getFontFamilies();
  require(actual.size() == 3 && actual[0].equals("first") &&
          actual[1].size() == sizeof(bytes) &&
          std::memcmp(actual[1].data(), bytes, sizeof(bytes)) == 0 &&
          actual[2].size() == 0, "ordered copied family bytes");
  const auto previous = actual;
  const skiada_string_view invalid{nullptr, 1};
  require(setter(style, &invalid, 1) == 2 &&
          style->getFontFamilies() == previous, "invalid byte view");
  const skiada_string_view singleton{empty, 0};
  require(setter(style, &singleton, 1) == 0 &&
          style->getFontFamilies().size() == 1 &&
          style->getFontFamilies()[0].size() == 0, "empty singleton");
}

static void check_png_results()
{
  SkPngEncoder::Options* options = nullptr;
  require(skiada_pngencoder_options_create(&options) == 0 && options,
          "owned PNG Options");
  require(options->fZLibLevel == SkPngEncoder::Options().fZLibLevel &&
          options->fFilterFlags == SkPngEncoder::Options().fFilterFlags,
          "public default PNG Options");
  SkFILEWStream stream("/dev/null");
  SkPixmap empty;
  int encoded = 1;
  require(skiada_pngencoder_encode(&stream, &empty, options, &encoded) == 0 &&
          !encoded, "native PNG false separate from exception status");
  encoded = 1;
  require(skiada_pngencoder_encode(&stream, &empty, nullptr, &encoded) == 2 &&
          !encoded, "failed PNG argument clears result");
  encoded = 1;
  require(skiada_pngencoder_encode(nullptr, &empty, options, &encoded) == 2 &&
          !encoded, "null PNG destination is contract failure");
  skiada_pngencoder_options_destroy(options);
}

// Exercise the real C++ catch boundary without allocator overrides or globals.
class ThrowingCanvas final : public SkCanvas {
public:
  explicit ThrowingCanvas(bool allocation) : SkCanvas(8, 8), allocation_(allocation) {}
protected:
  void onDrawRect(const SkRect&, const SkPaint&) override {
    if (allocation_) throw std::bad_alloc{};
    throw std::runtime_error("drawRect test exception");
  }
private:
  bool allocation_;
};

static void check_exception_transport()
{
  SkPaint paint;
  ThrowingCanvas allocation(true);
  ThrowingCanvas other(false);
  require(skiada_canvas_draw_rect(&allocation, 0, 0, 4, 4, &paint) == 1,
          "native bad_alloc crosses only as allocation status");
  require(skiada_canvas_draw_rect(&other, 0, 0, 4, 4, &paint) == 2,
          "other native exception crosses only as failure status");
}

static void check_resource_results()
{
  SkPaint* paint = nullptr;
  require(skiada_paint_create(&paint) == 0 && paint, "owned Paint");
  skiada_paint_destroy(paint);
  SkData* data = reinterpret_cast<SkData*>(1);
  require(skiada_data_make_from_file_name(nullptr, &data) == 0 && !data,
          "native null path is a null Data result");
  require(skiada_data_make_from_file_name(
            "__guiyom_missing_data_probe__.png", &data) == 0 && !data,
          "native missing file is a null Data result");
  SkFILEStream* input = nullptr;
  require(skiada_filestream_create(nullptr, &input) == 0 && input &&
          !skiada_filestream_is_valid(input), "invalid stream is an object");
  skiada_filestream_destroy(input);
  SkImage* image = reinterpret_cast<SkImage*>(1);
  require(skiada_image_deferred_from_encoded_data(
            nullptr, 0, 0, &image) == 0 && !image,
          "native null encoded data result");

  const auto info = SkImageInfo::MakeN32Premul(4, 3);
  auto surface = SkSurfaces::Raster(info, 0, nullptr);
  require(bool(surface), "resource test Surface");
  surface->getCanvas()->clear(0x80402010);
  SkPixmap pixels;
  require(surface->peekPixels(&pixels), "resource test pixels");
  auto encoded = SkPngEncoder::Encode(pixels, SkPngEncoder::Options());
  require(bool(encoded), "resource test encoded image");
  for (const int alpha : {int(kPremul_SkAlphaType), int(kUnpremul_SkAlphaType)}) {
    require(skiada_image_deferred_from_encoded_data(
              encoded.get(), 1, alpha, &image) == 0 && image &&
            image->alphaType() == alpha, "explicit alpha semantics");
    require(!encoded->unique() && skiada_image_unique(image),
            "deferred image retains borrowed Data");
    skiada_image_unref(image);
  }
  require(skiada_image_deferred_from_encoded_data(
            encoded.get(), 1, kOpaque_SkAlphaType, &image) == 0 && !image,
          "native opaque-alpha rejection");
  require(skiada_image_deferred_from_encoded_data(
            encoded.get(), 0, kOpaque_SkAlphaType, &image) == 0 && image,
          "absent alpha is distinct from an explicit value");
  encoded.reset();
  unsigned char decoded[4 * 3 * 4] = {};
  require(image->readPixels(nullptr, info, decoded, 4 * 4, 0, 0),
          "deferred decode after caller Data release");
  skiada_image_unref(image);

  const char* path = "public-api-stream-probe.svg";
  {
    SkFILEWStream output(path);
    constexpr char svg[] =
      "<svg xmlns='http://www.w3.org/2000/svg' width='4' height='3'>"
      "<rect width='4' height='3' fill='red'/></svg>";
    require(output.write(svg, sizeof(svg) - 1), "owned SVG fixture write");
  }
  require(skiada_data_make_from_file_name(path, &data) == 0 && data,
          "owned mapped Data");
  skiada_data_unref(data);
  require(skiada_filestream_create(path, &input) == 0 && input &&
          skiada_filestream_is_valid(input), "owned read stream");
  SkSVGDOM* dom = nullptr;
  require(skiada_svgdom_make_from_stream(input, &dom) == 0 && dom,
          "concrete stream converts to its public base");
  skiada_filestream_destroy(input);
  require(skiada_svgdom_unique(dom) && dom->containerSize().width() == 4 &&
          skiada_svgdom_render(dom, surface->getCanvas()) == 0,
          "DOM renders after parse stream destruction");
  skiada_svgdom_unref(dom);
  require(std::remove(path) == 0, "SVG fixture cleanup");
}

static void check_surface_results()
{
  SkImageInfo* info = nullptr;
  SkSurface* surface = nullptr;
  SkPixmap* pixmap = nullptr;
  require(skiada_image_info_make_n32_premul(4, 3, &info) == 0 && info,
          "opaque ImageInfo");
  {
    const SkSurfaceProps props(0, kRGB_H_SkPixelGeometry);
    require(skiada_surface_raster(info, 64, &props, &surface) == 0 && surface &&
            surface->props().pixelGeometry() == kRGB_H_SkPixelGeometry,
            "explicit row bytes and copied Surface properties");
  }
  skiada_image_info_destroy(info);
  require(skiada_pixmap_create(&pixmap) == 0 && pixmap, "Pixmap descriptor");
  int observed = 0;
  require(skiada_surface_peek_pixels(surface, nullptr, &observed) == 0 &&
          observed, "nullable peek descriptor queries availability");
  require(skiada_surface_peek_pixels(surface, pixmap, &observed) == 0 &&
          observed && pixmap->rowBytes() == 64, "explicit stride preserved");
  auto empty = SkSurfaces::Null(4, 3);
  const auto pixels = pixmap->addr();
  require(skiada_surface_peek_pixels(empty.get(), pixmap, &observed) == 0 &&
          !observed && pixmap->addr() == pixels,
          "false native peek leaves prior descriptor unchanged");
  skiada_pixmap_reset(pixmap);
  require(skiada_surface_peek_pixels(empty.get(), pixmap, &observed) == 0 &&
          !observed && !pixmap->addr(), "reset prevents stale pixel observation");
  skiada_pixmap_destroy(pixmap);
  skiada_surface_unref(surface);
  require(skiada_image_info_make_n32_premul(0, 3, &info) == 0 && info,
          "invalid raster dimensions remain an ImageInfo value");
  surface = reinterpret_cast<SkSurface*>(1);
  require(skiada_surface_raster(info, 0, nullptr, &surface) == 0 && !surface,
          "native null is not an allocation exception");
  skiada_image_info_destroy(info);
}

int main()
{
  try {
    check_exception_transport();
    check_surface_results();
    check_resource_results();
    check_png_results();
    using namespace skia::textlayout;
    TextStyle* text = nullptr;
    StrutStyle* strut = nullptr;
    require(skiada_text_style_create(&text) == 0 && text, "text style");
    require(skiada_strut_style_create(&strut) == 0 && strut, "strut style");
    check_families(text, skiada_text_style_set_font_families);
    check_families(strut, skiada_strut_style_set_font_families);
    for (int mask = 0; mask < 8; ++mask) {
      skiada_text_style_set_decoration(text, mask);
      require(static_cast<int>(text->getDecorationType()) == mask,
              "decoration mask");
    }
    require(std::isinf(skiada_scalar_infinity()) &&
            skiada_scalar_infinity() > 0, "public scalar infinity");
    FontCollection* collection = nullptr;
    require(skiada_font_collection_create(&collection) == 0 && collection,
            "font collection");
    require(skiada_font_collection_set_default_font_manager(
              collection, nullptr) == 0, "nullable manager forwarded");
    require(skiada_font_collection_set_default_font_manager(
              nullptr, nullptr) == 2, "invalid receiver rejected");
    SkFontMgr* manager = nullptr;
#if defined(__linux__) || defined(__FreeBSD__)
    SkFontScanner* scanner = nullptr;
    require(skiada_fontscanner_make_freetype(&scanner) == 0 && scanner,
            "FreeType scanner");
    require(skiada_fontmgr_new_fontconfig(nullptr, &scanner, &manager) == 0 &&
            !scanner && manager, "FontConfig transfer");
#elif defined(SK_BUILD_FOR_WIN)
    require(skiada_fontmgr_new_directwrite(nullptr, nullptr, &manager) == 0 &&
            manager, "DirectWrite factory");
#elif defined(SK_BUILD_FOR_MAC)
    require(skiada_fontmgr_new_coretext(nullptr, &manager) == 0 && manager,
            "CoreText factory");
#endif
    require(skiada_font_collection_set_default_font_manager(
              collection, manager) == 0, "retained manager");
    skiada_fontmgr_unref(manager);
    collection->ref();
    skiada_font_collection_unref(collection);
    require(collection->unique(), "collection owner unref keeps survivor");
    SkUnicode* unicode = nullptr;
    require(skiada_unicode_icu_make(&unicode) == 0 && unicode, "ICU factory");
    ParagraphStyle* style = nullptr;
    require(skiada_paragraph_style_create(&style) == 0 && style,
            "paragraph style");
    const char family[] = "sans-serif";
    const skiada_string_view family_view{family, sizeof(family) - 1};
    require(skiada_text_style_set_font_families(text, &family_view, 1) == 0,
            "layout family");
    require(skiada_paragraph_style_set_text_style(style, text) == 0,
            "paragraph text style");
    ParagraphBuilder* builder = nullptr;
    require(skiada_paragraph_builder_make(style, collection, unicode,
                                         &builder) == 0 && builder,
            "explicit builder");
    require(!collection->unique() && !unicode->unique(),
            "builder retains borrowed inputs");
    skiada_font_collection_unref(collection);
    skiada_unicode_unref(unicode);
    skiada_text_style_destroy(text);
    skiada_strut_style_destroy(strut);
    skiada_paragraph_style_destroy(style);
    const char content[] = "One two three four five six";
    require(skiada_paragraph_builder_add_text(builder, content,
                                             sizeof(content) - 1) == 0,
            "builder uses retained inputs");
    Paragraph* paragraph = nullptr;
    require(skiada_paragraph_builder_build(builder, &paragraph) == 0 &&
            paragraph, "paragraph transfer");
    skiada_paragraph_builder_destroy(builder);
    require(skiada_paragraph_layout(paragraph, skiada_scalar_infinity()) == 0 &&
            paragraph->lineNumber() == 1, "unconstrained single line");
    require(skiada_paragraph_layout(paragraph, 30) == 0 &&
            paragraph->lineNumber() > 1, "finite width wrapping");
    size_t count = 123;
    require(skiada_paragraph_get_rects_for_range(nullptr, 0, 1, 0, 0,
             nullptr, 0, &count) == 2 && count == 0,
            "range failure initializes result");
    require(skiada_paragraph_get_rects_for_range(paragraph, 0, 5, 0, 0,
             nullptr, 0, &count) == 0 && count > 0, "range query");
    skiada_paragraph_destroy(paragraph);
    std::puts("Skia public ABI domains, results and retained lifetimes passed");
    return 0;
  } catch (const std::exception& error) {
    std::fprintf(stderr, "%s\n", error.what());
    return 1;
  }
}
