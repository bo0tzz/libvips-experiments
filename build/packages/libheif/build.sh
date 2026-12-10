#!/usr/bin/env bash
#MISE depends=["libde265:build", "dav1d:build", "aom:build", "libwebp:build"]
#MISE sources=["build/packages/libheif/*", "build/*.sh", "build/toolchain/*", "build/targets/**/*", "mise.*"]
#MISE outputs=["work/prefix/{{env.TARGET}}/lib/libheif.a"]
set -euo pipefail
source build/functions.sh

fetch libheif
cmake_install --preset=release-noplugins -DWITH_DAV1D=ON -DENABLE_PARALLEL_TILE_DECODING=ON -DWITH_LIBSHARPYUV=ON \
  -DWITH_LIBDE265=ON -DWITH_AOM_DECODER=OFF -DWITH_AOM_ENCODER=ON -DWITH_X265=OFF -DWITH_EXAMPLES=OFF \
  -DWITH_GDK_PIXBUF=OFF -DBUILD_TESTING=OFF -DBUILD_DOCUMENTATION=OFF
