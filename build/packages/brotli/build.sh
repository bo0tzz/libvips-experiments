#!/usr/bin/env bash
#MISE sources=["packages/brotli/*", "*.sh", "toolchain/*", "targets/**/*", "mise.*"]
#MISE outputs=["work/prefix/{{env.TARGET}}/lib/libbrotlicommon.a"]
set -euo pipefail
source functions.sh

fetch brotli
cmake_install -DBROTLI_BUILD_TOOLS=OFF -DBROTLI_DISABLE_TESTS=ON
