include ../config.mk

includedir     = $(prefix)/include
pkgconfigdir   = $(prefix)/libdata/pkgconfig
pkgconfig_DATA = guiyom.pc
defines = -DSKSL_ENABLE_TRACING -DNDEBUG -DSK_TRIVIAL_ABI=\[\[clang$:$:trivial_abi\]\] -DSK_R32_SHIFT=16 -DSK_ENABLE_SKSL -DSK_ENABLE_SKSL_IN_RASTER_PIPELINE -DSK_ENABLE_PRECOMPILE -DSK_GANESH -DSK_GAMMA_APPLY_TO_A8 -DSK_ALLOW_STATIC_GLOBAL_INITIALIZERS=1 -DGR_TEST_UTILS=1 -DSK_USE_VMA -DSKIA_IMPLEMENTATION=1 -DSK_TYPEFACE_FACTORY_FREETYPE -DSK_GL -DSK_VULKAN -DSK_SUPPORT_PDF -DSK_CODEC_DECODES_JPEG -DSK_CODEC_DECODES_JPEG_GAINMAPS -DSK_XML -DSK_ENABLE_ANDROID_UTILS -DSK_HAS_HEIF_LIBRARY -DSK_CODEC_DECODES_PNG -DSK_CODEC_DECODES_WEBP -DSK_HAS_WUFFS_LIBRARY

REQUIRES    = x11 pangocairo clair
DEPS_CFLAGS = `pkg-config --cflags x11 xft fontconfig pangocairo` -I$(top_srcdir)/../clair/src -I/home/hodong/skia
DEPS_LIBS   = `pkg-config --libs   x11 xft fontconfig pangocairo` \
	$(top_srcdir)/../clair/src/libclair.so.0

SKIA_DEPS_CFLAGS = $(defines) -I$(top_srcdir)/../clair/src -I/home/hodong/projects/skia \
	-I/usr/local/include

C_SOURCES = \
	guiyom.c \
	g-widget.c \
	g-window.c \
	g-label.c \
	g-button.c \
	g-grid.c \
	g-svg.c \
	g-surface.c

H_SOURCES = \
	guiyom.h \
	g-widget.h \
	g-window.h \
	g-label.h \
	g-button.h \
	g-grid.h \
	g-graphics.h \
	g-svg.h \
	g-surface.h

CFLAGS = \
	$(EXTRA_CFLAGS) \
	$(DEPS_CFLAGS) \
	-fPIC

LDFLAGS = $(EXTRA_LDFLAGS) -Wl,--as-needed $(DEPS_LIBS)

include_HEADERS = \
	guiyom.h \
	g-widget.h \
	g-window.h \
	g-label.h

all: skia-c.o g-graphics.o libguiyom.a libguiyom.so.$(ABI_VERSION) guiyom.pc

skia-c.o: Makefile skia-c.cpp skia-c.h
	$(CXX) -fPIC -std=c++17 $(SKIA_DEPS_CFLAGS) -c skia-c.cpp

g-graphics.o: Makefile g-graphics.cpp g-graphics.h
	$(CXX) -fPIC -std=c++17 $(SKIA_DEPS_CFLAGS) -c g-graphics.cpp

libguiyom.a: Makefile $(SOURCES) $(C_SOURCES:.c=.o) skia-c.o g-graphics.o
	$(AR) rcs libguiyom.a skia-c.o g-graphics.o $(C_SOURCES:.c=.o)

libguiyom.so.$(ABI_VERSION): $(C_SOURCES:.c=.o) $(H_SOURCES) Makefile
	$(CC) -shared -fPIC $(C_SOURCES:.c=.o) skia-c.o g-graphics.o $(LDFLAGS) \
		-Wl,-soname -Wl,libguiyom.so.$(MAJOR_VERSION) \
		-o libguiyom.so.$(ABI_VERSION)
	ln -sf libguiyom.so.$(ABI_VERSION) libguiyom.so
	ln -sf libguiyom.so.$(ABI_VERSION) libguiyom.so.$(MAJOR_VERSION)
	ln -sf libguiyom.so.$(ABI_VERSION) \
				 libguiyom.so.$(MAJOR_VERSION).$(MINOR_VERSION)

.SUFFIXES: .c .o
.c.o: $(top_srcdir)/../clair/src/libclair.so.0
	$(CC) -fPIC $(CFLAGS) -c $< -o $@

guiyom.pc: ../config.mk Makefile
	echo "prefix=$(prefix)"                       > guiyom.pc
	echo "exec_prefix=$$"{prefix}""              >> guiyom.pc
	echo "libdir=$$"{exec_prefix}"/lib"          >> guiyom.pc
	echo "includedir=$$"{prefix}"/include"       >> guiyom.pc
	echo                                         >> guiyom.pc
	echo "Name: Guiyom"                          >> guiyom.pc
	echo "Description: GUI Toolkit for C"        >> guiyom.pc
	echo "Version: $(VERSION)"                   >> guiyom.pc
	echo "Requires: $(REQUIRES)"                 >> guiyom.pc
	echo "Libs: -L$$"{libdir}" -lclair -lguiyom" >> guiyom.pc
	echo "Cflags: -I$$"{includedir}"/guiyom"     >> guiyom.pc

install-dev-files:
	# Install header files
	mkdir -p $(DESTDIR)$(includedir)/guiyom
	install -m 644 $(include_HEADERS) $(DESTDIR)$(includedir)/guiyom

	# install pkgconfig data file
	mkdir -p $(DESTDIR)$(pkgconfigdir)
	install -m 644 $(pkgconfig_DATA) $(DESTDIR)$(pkgconfigdir)

uninstall-dev-files:
	# remove header files
	for header in $(include_HEADERS); \
		do rm -f $(DESTDIR)$(includedir)/guiyom/"$$header"; \
	done
	-rmdir -p $(DESTDIR)$(includedir)/guiyom
	# remove pkgconfig data file
	for file in $(pkgconfig_DATA); \
		do rm -f $(DESTDIR)$(pkgconfigdir)/"$$file"; \
	done
	-rmdir -p $(DESTDIR)$(pkgconfigdir)

install:
	# install library files
	mkdir -p $(DESTDIR)$(libdir)
	install -m 755 libguiyom.so.$(ABI_VERSION) $(DESTDIR)$(libdir)
	ln -sf libguiyom.so.$(ABI_VERSION) $(DESTDIR)$(libdir)/libguiyom.so
	ln -sf libguiyom.so.$(ABI_VERSION) \
				 $(DESTDIR)$(libdir)/libguiyom.so.$(MAJOR_VERSION)
	ln -sf libguiyom.so.$(ABI_VERSION) \
				 $(DESTDIR)$(libdir)/libguiyom.so.$(MAJOR_VERSION).$(MINOR_VERSION)

uninstall:
	# remove library files
	rm     -f $(DESTDIR)$(libdir)/libguiyom.so \
	          $(DESTDIR)$(libdir)/libguiyom.so.$(MAJOR_VERSION) \
	          $(DESTDIR)$(libdir)/libguiyom.so.$(MAJOR_VERSION).$(MINOR_VERSION) \
	          $(DESTDIR)$(libdir)/libguiyom.so.$(ABI_VERSION)
	-rmdir -p $(DESTDIR)$(libdir)

CLEANFILES = $(C_SOURCES:.c=.o) $(pkgconfig_DATA) \
	libguiyom.so.$(ABI_VERSION) \
	libguiyom.so.$(MAJOR_VERSION) \
	libguiyom.so.$(MAJOR_VERSION).$(MINOR_VERSION) \
	libguiyom.so guiyom.pc libguiyom.a

clean:
	rm -rf $(CLEANFILES) skia-c.o g-graphics.o
