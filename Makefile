include ../config.mk

includedir     = $(prefix)/include
pkgconfigdir   = $(prefix)/libdata/pkgconfig
pkgconfig_DATA = clair-gui.pc

REQUIRES    = x11 pangocairo clair
DEPS_CFLAGS = -g `pkg-config --cflags x11 pangocairo` -I$(top_srcdir)/libclair
DEPS_LIBS   = `pkg-config --libs x11 pangocairo` $(top_srcdir)/libclair/libclair.so.$(CLAIR_MAJOR)

C_SOURCES = \
	clair-gui.c \
	c-widget.c \
	c-window.c \
	c-label.c

H_SOURCES = \
	clair-gui.h \
	c-widget.h \
	c-window.h \
	c-label.h

CFLAGS = \
	$(EXTRA_CFLAGS) \
	$(DEPS_CFLAGS) \
	-fPIC

LDFLAGS = $(DEPS_LIBS) $(EXTRA_LDFLAGS)

include_HEADERS = \
	clair-gui.h \
	c-widget.h \
	c-window.h \
	c-label.h

all: libclair-gui.so.$(CLAIR_VERSION) clair-gui.pc

libclair-gui.so.$(CLAIR_VERSION): $(C_SOURCES:.c=.o) $(H_SOURCES) Makefile
	$(CC) -shared -fPIC $(C_SOURCES:.c=.o) -Wl,--as-needed $(LDFLAGS) \
		-Wl,-soname -Wl,libclair-gui.so.$(CLAIR_MAJOR) \
		-o libclair-gui.so.$(CLAIR_VERSION)
	ln -sf libclair-gui.so.$(CLAIR_VERSION) libclair-gui.so
	ln -sf libclair-gui.so.$(CLAIR_VERSION) libclair-gui.so.$(CLAIR_MAJOR)
	ln -sf libclair-gui.so.$(CLAIR_VERSION) libclair-gui.so.$(CLAIR_MAJOR).$(CLAIR_MINOR)

.SUFFIXES: .c .o
.c.o: $(top_srcdir)/libclair/libclair.so.$(CLAIR_MAJOR)
	$(CC) -fPIC -c -o $@ $< $(CFLAGS)

clair-gui.pc: ../config.mk Makefile
	echo "prefix=$(prefix)"                                  > clair-gui.pc
	echo "exec_prefix=$$"{prefix}""                         >> clair-gui.pc
	echo "libdir=$$"{exec_prefix}"/lib"                     >> clair-gui.pc
	echo "includedir=$$"{prefix}"/include"                  >> clair-gui.pc
	echo                                                    >> clair-gui.pc
	echo "Name: Clair GUI"                                  >> clair-gui.pc
	echo "Description: GUI Toolkit for c"                   >> clair-gui.pc
	echo "Version: $(VERSION)"                              >> clair-gui.pc
	echo "Requires: $(REQUIRES)"                            >> clair-gui.pc
	echo "Libs: -L$$"{libdir}" -lclair -lclair-gui"         >> clair-gui.pc
	echo "Cflags: -I$$"{includedir}"/clair"                 >> clair-gui.pc

install-dev-files:
	# Install header files
	mkdir -p $(DESTDIR)$(includedir)/clair
	install -m 644 $(include_HEADERS) $(DESTDIR)$(includedir)/clair

	# install pkgconfig data file
	mkdir -p $(DESTDIR)$(pkgconfigdir)
	install -m 644 $(pkgconfig_DATA) $(DESTDIR)$(pkgconfigdir)

uninstall-dev-files:
	# remove header files
	for header in $(include_HEADERS); do rm -f $(DESTDIR)$(includedir)/clair/"$$header"; done
	-rmdir -p $(DESTDIR)$(includedir)/clair
	# remove pkgconfig data file
	for file in $(pkgconfig_DATA); do rm -f $(DESTDIR)$(pkgconfigdir)/"$$file"; done
	-rmdir -p $(DESTDIR)$(pkgconfigdir)

install:
	# install library files
	mkdir -p $(DESTDIR)$(libdir)
	install -m 755 libclair-gui.so.$(CLAIR_VERSION) $(DESTDIR)$(libdir)
	ln -sf libclair-gui.so.$(CLAIR_VERSION) $(DESTDIR)$(libdir)/libclair-gui.so
	ln -sf libclair-gui.so.$(CLAIR_VERSION) $(DESTDIR)$(libdir)/libclair-gui.so.$(CLAIR_MAJOR)
	ln -sf libclair-gui.so.$(CLAIR_VERSION) $(DESTDIR)$(libdir)/libclair-gui.so.$(CLAIR_MAJOR).$(CLAIR_MINOR)

uninstall:
	# remove library files
	rm     -f $(DESTDIR)$(libdir)/libclair-gui.so \
	          $(DESTDIR)$(libdir)/libclair-gui.so.$(CLAIR_MAJOR) \
	          $(DESTDIR)$(libdir)/libclair-gui.so.$(CLAIR_MAJOR).$(CLAIR_MINOR) \
	          $(DESTDIR)$(libdir)/libclair-gui.so.$(CLAIR_VERSION)
	-rmdir -p $(DESTDIR)$(libdir)

CLEANFILES = $(C_SOURCES:.c=.o) $(pkgconfig_DATA) \
	libclair-gui.so.$(CLAIR_VERSION) \
	libclair-gui.so.$(CLAIR_MAJOR) \
	libclair-gui.so.$(CLAIR_MAJOR).$(CLAIR_MINOR) \
	libclair-gui.so clair-gui.pc

clean:
	rm -rf $(CLEANFILES)
