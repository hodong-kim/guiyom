DEPS_CFLAGS = -I../../clair/src `pkg-config --cflags x11 xft pangocairo` \
	-I/home/hodong/skia

defines = -DSKSL_ENABLE_TRACING -DNDEBUG -DSK_TRIVIAL_ABI=\[\[clang$:$:trivial_abi\]\] -DSK_R32_SHIFT=16 -DSK_ENABLE_SKSL -DSK_ENABLE_SKSL_IN_RASTER_PIPELINE -DSK_ENABLE_PRECOMPILE -DSK_GANESH -DSK_GAMMA_APPLY_TO_A8 -DSK_ALLOW_STATIC_GLOBAL_INITIALIZERS=1 -DGR_TEST_UTILS=1 -DSK_USE_VMA -DSKIA_IMPLEMENTATION=1 -DSK_TYPEFACE_FACTORY_FREETYPE -DSK_GL -DSK_VULKAN -DSK_SUPPORT_PDF -DSK_CODEC_DECODES_JPEG -DSK_CODEC_DECODES_JPEG_GAINMAPS -DSK_XML -DSK_ENABLE_ANDROID_UTILS -DSK_HAS_HEIF_LIBRARY -DSK_CODEC_DECODES_PNG -DSK_CODEC_DECODES_WEBP -DSK_HAS_WUFFS_LIBRARY
CFLAGS = -g -I../src $(DEPS_CFLAGS) $(defines)

LDFLAGS = `pkg-config --libs x11 xft fontconfig pangocairo glx x11-xcb` \
	../src/libguiyom.a ../../clair/src/libclair.a \
	-lstdc++ -lm -licuuc -lpng

test-guiyom: Makefile test-guiyom.c ../src/libguiyom.a
	clang16 -std=c23 $(CFLAGS) test-guiyom.c $(LDFLAGS) \
	../../../skia/out/Static/libskia.a \
	../../../skia/out/Static/libsvg.a \
	../../../skia/out/Static/libskshaper.a \
	../../../skia/out/Static/libskunicode.a \
	../../../skia/out/Static/libwindow.a \
	-o test-guiyom

clean:
	rm -f test-guiyom vgcore.*
