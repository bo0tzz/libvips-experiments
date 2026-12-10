#!/usr/bin/env bash
#MISE depends=["zlib-ng:build"]
#MISE sources=["build/packages/libpng/*", "build/*.sh", "build/toolchain/*", "build/targets/**/*", "mise.*"]
#MISE outputs=["work/prefix/{{env.TARGET}}/lib/libpng16.a"]
set -euo pipefail
source build/functions.sh

fetch libpng
cmake_install -DPNG_SHARED=OFF -DPNG_TESTS=OFF -DPNG_TOOLS=OFF -DPNG_FRAMEWORK=OFF
