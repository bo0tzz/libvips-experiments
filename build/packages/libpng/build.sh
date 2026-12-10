#!/usr/bin/env bash
#MISE depends=["zlib-ng:build"]
#MISE sources=["packages/libpng/*", "tasks/*", "toolchain/*", "targets/**/*", "mise.*"]
#MISE outputs=["work/prefix/{{env.TARGET}}/lib/libpng16.a"]
set -euo pipefail

mise run fetch packages/libpng/source.json "$SRC/libpng"
cd "$SRC/libpng"
mise run cmake-install -DPNG_SHARED=OFF -DPNG_TESTS=OFF -DPNG_TOOLS=OFF -DPNG_FRAMEWORK=OFF
