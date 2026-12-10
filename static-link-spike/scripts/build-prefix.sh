#!/usr/bin/env bash
# Builds a minimal static libvips prefix (PIC) with the host compiler. Flags follow lovell/sharp-libvips build/posix.sh.
set -euxo pipefail
SRC=/workspace/work/src
P=/workspace/work/prefix
mkdir -p $P $SRC
export FLAGS="-O2 -fPIC -ffunction-sections -fdata-sections"
export CFLAGS="$FLAGS" CXXFLAGS="$FLAGS"
export CPPFLAGS="-I$P/include" LDFLAGS="-L$P/lib"
export PKG_CONFIG_LIBDIR="$P/lib/pkgconfig:$P/share/pkgconfig"
unset PKG_CONFIG_PATH
export PATH="$P/bin:$PATH" MAKEFLAGS="-j$(nproc)"
CM="-G Ninja -DCMAKE_INSTALL_PREFIX=$P -DCMAKE_INSTALL_LIBDIR=lib -DCMAKE_BUILD_TYPE=Release -DBUILD_SHARED_LIBS=FALSE -DCMAKE_POSITION_INDEPENDENT_CODE=ON"
MS="--default-library=static --buildtype=release --prefix=$P --libdir=lib"
get() { local d=$SRC/$1; [ -d $d ] && return 0; local f=$SRC/$1.tar.${2##*.}; curl -fsSL --retry 3 -o $f "$2"; mkdir -p $d; tar xf $f -C $d --strip-components=1; }
done_() { [ -f $P/.done-$1 ]; }; mark() { touch $P/.done-$1; }

done_ zlib || { get zlib https://github.com/zlib-ng/zlib-ng/archive/2.3.3.tar.gz; cd $SRC/zlib
  cmake -B _b $CM -DBUILD_TESTING=FALSE -DZLIB_COMPAT=TRUE && cmake --build _b && cmake --install _b; mark zlib; }
done_ ffi || { get ffi https://github.com/libffi/libffi/releases/download/v3.5.2/libffi-3.5.2.tar.gz; cd $SRC/ffi
  ./configure --prefix=$P --libdir=$P/lib --enable-static --disable-shared --disable-dependency-tracking --disable-multi-os-directory --disable-docs --with-pic && make && make install; mark ffi; }
done_ pcre2 || { get pcre2 https://github.com/PCRE2Project/pcre2/releases/download/pcre2-10.46/pcre2-10.46.tar.bz2; cd $SRC/pcre2
  cmake -B _b $CM -DPCRE2_BUILD_PCRE2GREP=OFF -DPCRE2_BUILD_TESTS=OFF -DPCRE2_SUPPORT_JIT=ON && cmake --build _b && cmake --install _b; mark pcre2; }
done_ glib || { [ -d $SRC/glib ] || { mkdir $SRC/glib; tar xJf $SRC/glib-2.86.3.tar.xz -C $SRC/glib --strip-components=1; }; cd $SRC/glib
  meson setup _b $MS --force-fallback-for=gvdb -Dintrospection=disabled -Dnls=disabled -Dlibmount=disabled -Dsysprof=disabled \
    -Dlibelf=disabled -Dselinux=disabled -Dxattr=false -Dtests=false -Dglib_assert=false -Dglib_checks=false -Dglib_debug=disabled \
    -Dman-pages=disabled -Ddocumentation=false -Dbsymbolic_functions=false
  meson install -C _b --tag bin-devel,devel; mark glib; }
done_ expat || { get expat https://github.com/libexpat/libexpat/releases/download/R_2_7_3/expat-2.7.3.tar.xz; cd $SRC/expat
  ./configure --prefix=$P --libdir=$P/lib --enable-static --disable-shared --with-pic --without-docbook --without-xmlwf --without-examples --without-tests && make && make install; mark expat; }
done_ jpeg || { get jpeg https://github.com/libjpeg-turbo/libjpeg-turbo/releases/download/3.1.2/libjpeg-turbo-3.1.2.tar.gz; cd $SRC/jpeg
  cmake -B _b $CM -DENABLE_SHARED=FALSE -DENABLE_STATIC=TRUE -DWITH_TURBOJPEG=FALSE -DWITH_JPEG8=1 -DWITH_TOOLS=FALSE -DWITH_TESTS=FALSE && cmake --build _b && cmake --install _b; mark jpeg; }
done_ png || { get png https://github.com/pnggroup/libpng/archive/v1.6.50.tar.gz; cd $SRC/png
  ./configure --prefix=$P --libdir=$P/lib --enable-static --disable-shared --with-pic --disable-dependency-tracking --disable-tools --without-binconfigs --disable-unversioned-libpng-config && make && make install; mark png; }
done_ webp || { get webp https://storage.googleapis.com/downloads.webmproject.org/releases/webp/libwebp-1.6.0.tar.gz; cd $SRC/webp
  ./configure --prefix=$P --libdir=$P/lib --enable-static --disable-shared --with-pic --disable-dependency-tracking --enable-libwebpmux --enable-libwebpdemux \
    --disable-gl --disable-sdl --disable-png --disable-jpeg --disable-tiff --disable-gif --disable-wic && make && make install; mark webp; }
done_ lcms || { get lcms https://github.com/mm2/Little-CMS/releases/download/lcms2.17/lcms2-2.17.tar.gz; cd $SRC/lcms
  meson setup _b $MS -Djpeg=disabled -Dtiff=disabled && meson install -C _b; mark lcms; }
done_ hwy || { get hwy https://github.com/google/highway/archive/1.3.0.tar.gz; cd $SRC/hwy
  cmake -B _b $CM -DBUILD_TESTING=0 -DHWY_ENABLE_CONTRIB=0 -DHWY_ENABLE_EXAMPLES=0 -DHWY_ENABLE_TESTS=0 && cmake --build _b && cmake --install _b; mark hwy; }
done_ vips || { [ -d $SRC/vips ] || { mkdir $SRC/vips; tar xJf $SRC/vips-8.19.0.tar.xz -C $SRC/vips --strip-components=1; }; cd $SRC/vips
  # PKG_CONFIG with --static so meson sees private deps of static libs
  meson setup _b $MS -Dexamples=false -Dcplusplus=false -Ddocs=false -Dcpp-docs=false -Dmodules=disabled -Dintrospection=disabled \
    -Dauto_features=disabled -Dzlib=enabled -Djpeg=enabled -Dpng=enabled -Dwebp=enabled -Dlcms=enabled -Dhighway=enabled \
    -Dtools=false -Dtests=false -Dman=false -Dpo=false 2>&1 | tail -80
  meson install -C _b --tags devel,runtime; mark vips; }
