#!/usr/bin/env bash
#MISE sources=["build/packages/expat/*", "build/*.sh", "build/toolchain/*", "build/targets/**/*", "mise.*"]
#MISE outputs=["work/prefix/{{env.TARGET}}/lib/libexpat.a"]
set -euo pipefail
source build/functions.sh

fetch expat
cd expat
cmake_install -DEXPAT_BUILD_TOOLS=OFF -DEXPAT_BUILD_EXAMPLES=OFF -DEXPAT_BUILD_TESTS=OFF -DEXPAT_BUILD_DOCS=OFF \
  -DEXPAT_SHARED_LIBS=OFF
