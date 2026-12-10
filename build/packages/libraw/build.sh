#!/usr/bin/env bash
#MISE depends=["libjpeg-turbo:build", "zlib-ng:build", "lcms2:build"]
#MISE sources=["build/packages/libraw/*", "build/env.sh", "build/toolchain/*", "build/targets/**/*", "mise.lock"]
#MISE outputs=["work/prefix/{{env.TARGET}}/lib/libraw_r.a"]
set -euo pipefail
source build/env.sh

fetch libraw
autoreconf --install
# zig has no OpenMP runtime.
autotools_install --disable-examples --disable-openmp
