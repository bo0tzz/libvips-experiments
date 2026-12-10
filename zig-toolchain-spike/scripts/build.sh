#!/usr/bin/env bash
# usage: build.sh <arch> <lib>...   builds each lib into out/<arch>, logs in logs/<arch>/<lib>.log
set -euo pipefail
ROOT=/workspace/work
ARCH=$1; shift
source $ROOT/tc/$ARCH/env.sh
CROSS=$TC/meson-cross.ini
TCF=$TC/toolchain.cmake
SRC=$ROOT/src/$ARCH
mkdir -p $SRC $ROOT/logs/$ARCH
J=${J:-4}; export CARGO_BUILD_JOBS=${CARGO_BUILD_JOBS:-$J}

unpack() { # name tarball
  rm -rf $SRC/$1; mkdir -p $SRC/$1
  tar xf $ROOT/dl/$2 -C $SRC/$1 --strip-components=1
  cd $SRC/$1
}
mesonb() { meson setup _build --cross-file=$CROSS --prefix=$PREFIX --libdir=lib --default-library=static --buildtype=release -Db_staticpic=true "$@"; meson install -C _build; }
cmakeb() { cmake -S . -B _build -G Ninja -DCMAKE_TOOLCHAIN_FILE=$TCF -DCMAKE_INSTALL_PREFIX=$PREFIX -DCMAKE_INSTALL_LIBDIR=lib -DCMAKE_BUILD_TYPE=Release -DBUILD_SHARED_LIBS=OFF "$@"; cmake --build _build -j$J; cmake --install _build; }
autob() { ./configure --host=$CHOST --build=x86_64-pc-linux-gnu --prefix=$PREFIX --enable-static --disable-shared --with-pic --disable-dependency-tracking "$@"; make -j$J; make install; }

b_zlib() { unpack zlib zlib-ng.tar.gz; cmakeb -DZLIB_COMPAT=ON -DBUILD_TESTING=OFF -DWITH_GTEST=OFF -DZLIB_ENABLE_TESTS=OFF; }
b_ffi() { unpack ffi libffi.tar.gz; autob --disable-docs --disable-multi-os-directory --disable-exec-static-tramp; }
b_pcre2() { unpack pcre2 pcre2.tar.bz2; cmakeb -DPCRE2_BUILD_PCRE2GREP=OFF -DPCRE2_BUILD_TESTS=OFF -DPCRE2_SUPPORT_JIT=ON; }
b_glib() { unpack glib glib.tar.xz
  mesonb -Dintrospection=disabled -Dnls=disabled -Dlibmount=disabled -Dselinux=disabled -Dsysprof=disabled -Dlibelf=disabled \
    -Dtests=false -Dglib_assert=false -Dglib_checks=false -Dglib_debug=disabled -Dxattr=false -Dman-pages=disabled -Ddocumentation=false; }
b_expat() { unpack expat expat.tar.xz; autob --without-docbook --without-examples --without-tests --without-xmlwf; }
b_png() { unpack png libpng.tar.gz; cmakeb -DPNG_SHARED=OFF -DPNG_TESTS=OFF -DPNG_TOOLS=OFF -DPNG_FRAMEWORK=OFF; }
b_jpegturbo() { unpack jpegturbo jpeg-turbo.tar.gz; cmakeb -DENABLE_SHARED=OFF -DWITH_TURBOJPEG=OFF -DWITH_TOOLS=OFF -DWITH_TESTS=OFF; }

b_vips() { unpack vips libvips.tar.gz
  for p in uhdr2scrgb-gamut uhdrsave-gainmap-keep uhdrload-base-options dcrawload-preview-unpack; do
    patch -p1 < /workspace/tmp/base-images/server/sources/libvips-patches/libvips-$p.patch; done
  mesonb -Dauto_features=disabled -Dmodules=disabled -Dintrospection=disabled -Dvapi=false -Ddeprecated=false \
    -Dexamples=false -Dtools=true -Dtests=false -Ddocs=false -Dcpp-docs=false -Dman=false -Dpo=false \
    -Djpeg=enabled -Dpng=enabled -Dzlib=enabled ${VIPS_EXTRA:-}; }

b_highway() { unpack highway highway.tar.gz; cmakeb -DHWY_ENABLE_TESTS=OFF -DHWY_ENABLE_EXAMPLES=OFF -DHWY_ENABLE_CONTRIB=OFF -DHWY_ENABLE_INSTALL=ON -DBUILD_TESTING=OFF; }
b_brotli() { unpack brotli brotli.tar.gz; cmakeb -DBROTLI_BUILD_TOOLS=OFF -DBROTLI_DISABLE_TESTS=ON; }
b_lcms2() { unpack lcms2 lcms2.tar.gz; mesonb -Dtests=disabled -Djpeg=disabled -Dtiff=disabled -Dutils=false; }
gitsrc() { rm -rf $SRC/$1; cp -a $ROOT/git/$1 $SRC/$1; cd $SRC/$1; }
b_jpegli() { gitsrc jpegli
  for p in empty-dht-marker icc-warning marker-list-order; do patch -p1 < /workspace/tmp/base-images/server/sources/jpegli-patches/jpegli-$p.patch; done
  cmakeb -DBUILD_TESTING=OFF -DJPEGLI_ENABLE_DOXYGEN=OFF -DJPEGLI_ENABLE_MANPAGES=OFF -DJPEGLI_ENABLE_BENCHMARK=OFF \
    -DJPEGLI_ENABLE_TOOLS=OFF -DJPEGLI_ENABLE_DEVTOOLS=OFF -DJPEGLI_ENABLE_FUZZERS=OFF -DJPEGLI_ENABLE_JNI=OFF \
    -DJPEGLI_ENABLE_OPENEXR=OFF -DJPEGLI_ENABLE_SJPEG=OFF -DJPEGLI_ENABLE_SKCMS=OFF -DJPEGLI_FORCE_SYSTEM_HWY=ON \
    -DJPEGLI_FORCE_SYSTEM_LCMS2=ON -DJPEGLI_ENABLE_JPEGLI_LIBJPEG=ON -DJPEGLI_INSTALL_JPEGLI_LIBJPEG=ON \
    -DJPEGLI_ENABLE_HWY_AVX3=ON -DJPEGLI_ENABLE_HWY_AVX3_ZEN4=ON -DJPEGLI_ENABLE_HWY_SVE=OFF -DJPEGLI_ENABLE_HWY_SVE2=OFF \
    -DJPEGLI_ENABLE_HWY_SVE2_128=ON -DJPEGLI_LIBJPEG_LIBRARY_SOVERSION=62 -DJPEGLI_LIBJPEG_LIBRARY_VERSION=62.3.0 \
    -DLIBJPEG_TURBO_VERSION_NUMBER=2001005
  # jpegli only builds libjpeg as a shared lib: make a static libjpeg.a = libjpeg wrapper objects + jpegli-static objects
  rm -f $PREFIX/lib/libjpeg.so* $PREFIX/lib/libjpeg.a
  { echo "create $PREFIX/lib/libjpeg.a"; echo "addlib _build/lib/libjpegli-static.a"
    for o in _build/lib/CMakeFiles/jpegli-libjpeg-obj.dir/jpegli/*.o; do echo "addmod $o"; done; echo save; echo end; } | $AR -M
  cp _build/lib/include/jpegli/jconfig.h lib/jpegli/jmorecfg.h $PREFIX/include/ 2>/dev/null || cp $PREFIX/include/jpegli/jconfig.h $PREFIX/include/jpegli/jmorecfg.h $PREFIX/include/
  sed -i 's|^Libs:.*|Libs: -L\${libdir} -ljpeg -ljpegli_cms -lhwy -llcms2 -lc++|' $PREFIX/lib/pkgconfig/libjpeg.pc
  echo "Version: 6.2.0" >/dev/null; }
b_jxl() { gitsrc libjxl
  cmakeb -DBUILD_TESTING=OFF -DJPEGXL_ENABLE_DOXYGEN=OFF -DJPEGXL_ENABLE_MANPAGES=OFF -DJPEGXL_ENABLE_BENCHMARK=OFF \
    -DJPEGXL_ENABLE_EXAMPLES=OFF -DJPEGXL_ENABLE_TOOLS=OFF -DJPEGXL_ENABLE_FUZZERS=OFF -DJPEGXL_ENABLE_DEVTOOLS=OFF -DJPEGXL_ENABLE_JPEGLI=OFF -DJPEGXL_ENABLE_SJPEG=OFF -DJPEGXL_ENABLE_SKCMS=OFF \
    -DJPEGXL_ENABLE_OPENEXR=OFF -DJPEGXL_ENABLE_JNI=OFF -DJPEGXL_ENABLE_PLUGINS=OFF -DJPEGXL_BUNDLE_LIBPNG=OFF \
    -DJPEGXL_FORCE_SYSTEM_BROTLI=ON -DJPEGXL_FORCE_SYSTEM_HWY=ON -DJPEGXL_FORCE_SYSTEM_LCMS2=ON -DJPEGXL_STATIC=OFF \
    -DJPEGXL_ENABLE_HWY_AVX3=ON -DJPEGXL_ENABLE_HWY_AVX3_ZEN4=ON -DJPEGXL_ENABLE_HWY_SVE=OFF -DJPEGXL_ENABLE_HWY_SVE2=OFF \
    -DJPEGXL_ENABLE_HWY_SVE2_128=ON; }

b_magick() { unpack magick imagemagick.tar.gz
  autob --with-modules=no --disable-openmp --without-x --with-magick-plus-plus=no --disable-docs --without-perl \
    --without-utilities --disable-hdri --with-quantum-depth=16 --without-fontconfig --without-freetype --without-xml \
    --without-lqr --without-djvu --without-fftw --without-gslib --without-gvc --without-openexr --without-pango \
    --without-rsvg --without-wmf --without-zstd --without-lzma --without-bzlib --without-tiff --without-webp \
    --without-openjp2 --without-raw --without-heic --without-jxl --without-uhdr \
    ${MAGICK_EXTRA:-} CPPFLAGS="$CPPFLAGS -DMAGICK_LIBRAW_VERSION_TAIL=202502"; }

b_dav1d() { unpack dav1d dav1d.tar.gz; mesonb -Denable_tools=false -Denable_tests=false -Denable_examples=false; }
b_aom() { unpack aom aom.tar.gz; mkdir -p _b; cd _b
  cmake .. -G Ninja -DCMAKE_TOOLCHAIN_FILE=$TCF -DCMAKE_INSTALL_PREFIX=$PREFIX -DCMAKE_INSTALL_LIBDIR=lib -DCMAKE_BUILD_TYPE=Release \
    -DBUILD_SHARED_LIBS=OFF -DENABLE_DOCS=0 -DENABLE_TESTS=0 -DENABLE_TESTDATA=0 -DENABLE_TOOLS=0 -DENABLE_APPS=0 -DENABLE_EXAMPLES=0 \
    -DCONFIG_PIC=1 -DENABLE_NASM=1 -DCONFIG_AV1_HIGHBITDEPTH=1 -DCONFIG_WEBM_IO=0 ${AOM_EXTRA:-}
  cmake --build . -j$J; cmake --install .; }

b_freetype() { unpack freetype freetype.tar.gz; mesonb -Dzlib=enabled -Dpng=enabled -Dbrotli=disabled -Dbzip2=disabled -Dharfbuzz=${FT_HB:-disabled}; }
b_fontconfig() { unpack fontconfig fontconfig.tar.gz
  sed -i "/subdir('its')/d" meson.build
  mesonb -Dcache-build=disabled -Ddoc=disabled -Dnls=disabled -Dtests=disabled -Dtools=disabled; }
b_harfbuzz() { unpack harfbuzz harfbuzz.tar.xz
  mesonb -Dgobject=disabled -Dicu=disabled -Dtests=disabled -Dintrospection=disabled -Ddocs=disabled -Dbenchmark=disabled -Dutilities=disabled -Dcairo=disabled -Dchafa=disabled; }
b_pixman() { unpack pixman pixman.tar.gz; mesonb -Dlibpng=disabled -Dgtk=disabled -Dopenmp=disabled -Dtests=disabled -Ddemos=disabled; }
b_cairo() { unpack cairo cairo.tar.gz
  mesonb -Dfreetype=enabled -Dfontconfig=enabled -Dtee=disabled -Dxcb=disabled -Dxlib=disabled -Dzlib=disabled -Dtests=disabled -Dspectre=disabled -Dsymbol-lookup=disabled -Dquartz=disabled; }
b_fribidi() { unpack fribidi fribidi.tar.gz; mesonb -Ddocs=false -Dbin=false -Dtests=false; }
b_pango() { unpack pango pango.tar.xz; sed -i "/subdir('utils')/{N;d;}" meson.build
  mesonb -Ddocumentation=false -Dbuild-testsuite=false -Dbuild-examples=false -Dintrospection=disabled -Dfontconfig=enabled; }
b_rsvg() { unpack rsvg librsvg.tar.xz
  sed -i "/image = /s/, \"gif\", \"webp\"//" rsvg/Cargo.toml
  sed -i "/cairo-rs = /s/, \"pdf\", \"ps\"//" librsvg-c/Cargo.toml rsvg/Cargo.toml
  sed -i "/^if host_system in \['windows'/s/, 'linux'//" meson.build
  sed -i "/subdir('rsvg_convert')/d" meson.build
  cargo update --workspace --offline 2>/dev/null || cargo update --workspace
  mesonb -Dintrospection=disabled -Dpixbuf=disabled -Dpixbuf-loader=disabled -Ddocs=disabled -Dvala=disabled -Dtests=false -Davif=disabled -Dtriplet=$ARCH-unknown-linux-gnu; }

b_xml2() { unpack xml2 libxml2.tar.xz; mesonb -Dminimum=true; }

for lib in "$@"; do
  echo "=== $ARCH $lib"; s=$(date +%s)
  set +e; ( set -e; b_$lib ) > $ROOT/logs/$ARCH/$lib.log 2>&1; rc=$?; set -e
  if [ $rc = 0 ]; then echo "OK $ARCH $lib $(( $(date +%s)-s ))s"; else echo "FAIL $ARCH $lib $(( $(date +%s)-s ))s (logs/$ARCH/$lib.log)"; grep -m5 -E 'error|Error' $ROOT/logs/$ARCH/$lib.log; tail -15 $ROOT/logs/$ARCH/$lib.log; exit 1; fi
done
