#!/usr/bin/env bash
#MISE depends=["zlib-ng:build"]
set -euo pipefail
source build/env.sh

fetch libpng
cmake_install -DPNG_SHARED=OFF -DPNG_TESTS=OFF -DPNG_TOOLS=OFF -DPNG_FRAMEWORK=OFF
