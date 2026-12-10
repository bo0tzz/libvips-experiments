#!/usr/bin/env bash
set -euo pipefail
source build/env.sh

fetch expat
cd expat
cmake_install -DEXPAT_BUILD_TOOLS=OFF -DEXPAT_BUILD_EXAMPLES=OFF -DEXPAT_BUILD_TESTS=OFF -DEXPAT_BUILD_DOCS=OFF \
  -DEXPAT_SHARED_LIBS=OFF
