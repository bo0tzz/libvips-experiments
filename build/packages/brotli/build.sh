#!/usr/bin/env bash
#MISE sources=["build/packages/brotli/*", "build/*.sh", "build/toolchain/*", "build/targets/**/*", "mise.*"]
#MISE outputs=["work/prefix/{{env.TARGET}}/lib/libbrotlicommon.a"]
set -euo pipefail
source build/functions.sh

fetch brotli
cmake_install -DBROTLI_BUILD_TOOLS=OFF -DBROTLI_DISABLE_TESTS=ON
