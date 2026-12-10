#!/usr/bin/env bash
#MISE depends=["libjpeg-turbo:build", "zlib-ng:build", "lcms2:build"]
set -euo pipefail
source build/env.sh

fetch libraw
autoreconf --install
# zig has no OpenMP runtime.
autotools_install --disable-examples --disable-openmp
