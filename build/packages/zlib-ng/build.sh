#!/usr/bin/env bash
#MISE sources=["packages/zlib-ng/*", "*.sh", "toolchain/*", "targets/**/*", "mise.*"]
#MISE outputs=["work/prefix/{{env.TARGET}}/lib/libz.a"]
set -euo pipefail
source functions.sh

fetch zlib-ng
cmake_install -DZLIB_COMPAT=ON -DBUILD_TESTING=OFF -DWITH_GTEST=OFF -DZLIB_ENABLE_TESTS=OFF
