#!/usr/bin/env bash
set -euo pipefail
source build/env.sh

fetch zlib-ng
cmake_install -DZLIB_COMPAT=ON -DBUILD_TESTING=OFF -DWITH_GTEST=OFF -DZLIB_ENABLE_TESTS=OFF
