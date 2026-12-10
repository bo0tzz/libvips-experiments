#!/usr/bin/env bash
#MISE sources=["packages/highway/*", "*.sh", "toolchain/*", "targets/**/*", "mise.*"]
#MISE outputs=["work/prefix/{{env.TARGET}}/lib/libhwy.a"]
set -euo pipefail
source functions.sh

fetch highway
cmake_install -DBUILD_TESTING=OFF -DHWY_ENABLE_TESTS=OFF -DHWY_ENABLE_EXAMPLES=OFF -DHWY_ENABLE_CONTRIB=OFF
