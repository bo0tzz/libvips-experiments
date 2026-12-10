#!/usr/bin/env bash
#MISE depends=["zlib-ng:build"]
#MISE sources=["packages/libpng/*", "*.sh", "toolchain/*", "targets/**/*", "mise.*"]
#MISE outputs=["work/prefix/{{env.TARGET}}/lib/libpng16.a"]
set -euo pipefail
source functions.sh

fetch libpng
cmake_install -DPNG_SHARED=OFF -DPNG_TESTS=OFF -DPNG_TOOLS=OFF -DPNG_FRAMEWORK=OFF
