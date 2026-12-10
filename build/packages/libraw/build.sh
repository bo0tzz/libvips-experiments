#!/usr/bin/env bash
#MISE depends=["libjpeg-turbo:build", "zlib-ng:build", "lcms2:build"]
#MISE sources=["packages/libraw/*", "tasks/*", "toolchain/*", "targets/**/*", "mise.*"]
#MISE outputs=["work/prefix/{{env.TARGET}}/lib/libraw_r.a"]
set -euo pipefail

mise run fetch packages/libraw/source.json "$SRC/libraw"
cd "$SRC/libraw"
autoreconf --install
# zig has no OpenMP runtime.
mise run autotools-install --disable-examples --disable-openmp
