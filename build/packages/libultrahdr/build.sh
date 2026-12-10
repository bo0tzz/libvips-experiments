#!/usr/bin/env bash
#MISE depends=["libjpeg-turbo:build"]
#MISE sources=["packages/libultrahdr/*", "tasks/*", "toolchain/*", "targets/**/*", "mise.*"]
#MISE outputs=["work/prefix/{{env.TARGET}}/lib/libuhdr.a"]
set -euo pipefail

mise run fetch packages/libultrahdr/source.json "$SRC/libultrahdr"
cd "$SRC/libultrahdr"
mise run cmake-install -DUHDR_BUILD_EXAMPLES=OFF -DUHDR_BUILD_TESTS=OFF -DUHDR_BUILD_BENCHMARK=OFF \
  -DUHDR_BUILD_FUZZERS=OFF -DUHDR_BUILD_JAVA=OFF -DUHDR_ENABLE_HEIF=OFF
