#!/usr/bin/env bash
set -euo pipefail
source build/env.sh

fetch brotli
cmake_install -DBROTLI_BUILD_TOOLS=OFF -DBROTLI_DISABLE_TESTS=ON
