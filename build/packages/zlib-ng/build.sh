#!/usr/bin/env bash
#MISE sources=["packages/zlib-ng/*", "tasks/*", "toolchain/*", "targets/**/*", "mise.*"]
#MISE outputs=["work/prefix/{{env.TARGET}}/lib/libz.a"]
set -euo pipefail

mise run fetch packages/zlib-ng/source.json "$SRC/zlib-ng"
cd "$SRC/zlib-ng"
mise run cmake-install -DZLIB_COMPAT=ON -DBUILD_TESTING=OFF -DWITH_GTEST=OFF -DZLIB_ENABLE_TESTS=OFF
