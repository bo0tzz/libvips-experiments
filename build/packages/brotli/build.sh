#!/usr/bin/env bash
#MISE sources=["packages/brotli/*", "tasks/*", "toolchain/*", "targets/**/*", "mise.*"]
#MISE outputs=["work/prefix/{{env.TARGET}}/lib/libbrotlicommon.a"]
set -euo pipefail

mise run fetch packages/brotli/source.json "$SRC/brotli"
cd "$SRC/brotli"
mise run cmake-install -DBROTLI_BUILD_TOOLS=OFF -DBROTLI_DISABLE_TESTS=ON
