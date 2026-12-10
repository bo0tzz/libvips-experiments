#!/usr/bin/env bash
#MISE depends=["libjpeg-turbo:build"]
#MISE sources=["build/packages/libultrahdr/*", "build/*.sh", "build/toolchain/*", "build/targets/**/*", "mise.*"]
#MISE outputs=["work/prefix/{{env.TARGET}}/lib/libuhdr.a"]
set -euo pipefail
source build/functions.sh

fetch libultrahdr
cmake_install -DUHDR_BUILD_EXAMPLES=OFF -DUHDR_BUILD_TESTS=OFF -DUHDR_BUILD_BENCHMARK=OFF -DUHDR_BUILD_FUZZERS=OFF \
  -DUHDR_BUILD_JAVA=OFF -DUHDR_ENABLE_HEIF=OFF
