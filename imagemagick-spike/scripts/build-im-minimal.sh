#!/usr/bin/env bash
# Build a minimal, static, module-less ImageMagick 7.1.2-21 (c86de049) into $1.
# $2 = "tiff" to keep the TIFF coder's libtiff delegate, anything else to drop it.
# Run inside the pixi env:  pixi run -m /workspace/work/lab/pixi.toml bash build-im-minimal.sh PREFIX tiff|notiff
set -euo pipefail
PREFIX=$1; MODE=$2
SRC=${IMSRC:-/workspace/work/lab/src/ImageMagick}
B=/workspace/work/lab/build/im-$MODE${IMTAG:-}
rm -rf "$B"; mkdir -p "$B"; cd "$B"
TIFF=--without-tiff; [ "$MODE" = tiff ] && TIFF=--with-tiff
set -x
"$SRC"/configure --prefix="$PREFIX" \
  --disable-shared --enable-static --with-pic \
  --with-modules=no --disable-openmp --without-x --with-magick-plus-plus=no \
  --without-utilities --disable-docs --disable-opencl \
  --with-zlib $TIFF \
  --without-bzlib --without-zstd --without-zip --without-xml \
  --without-fontconfig --without-freetype --without-raqm --without-djvu --without-dmr \
  --without-heic --without-jbig --without-jpeg --without-jxl --without-lcms --without-openjp2 \
  --without-lqr --without-lzma --without-openexr --without-pango --without-png --without-raw \
  --without-rsvg --without-webp --without-fftw --without-gslib --without-gvc --without-wmf \
  --without-uhdr --without-flif --without-fpx --without-autotrace --without-dps --without-perl \
  --without-jemalloc --without-tcmalloc --without-umem \
  CPPFLAGS="-DMAGICK_LIBRAW_VERSION_TAIL=202502" > configure.out 2>&1
make -j10 > make.out 2>&1
make install > install.out 2>&1
grep -A60 "Delegate Library Configuration" configure.out | head -60 > delegates.txt || true
