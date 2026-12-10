#!/usr/bin/env bash
#MISE sources=["build/packages/highway/*", "build/env.sh", "build/toolchain/*", "build/targets/**/*", "mise.lock"]
#MISE outputs=["work/prefix/{{env.TARGET}}/lib/libhwy.a"]
set -euo pipefail
source build/env.sh

fetch highway
cmake_install -DBUILD_TESTING=OFF -DHWY_ENABLE_TESTS=OFF -DHWY_ENABLE_EXAMPLES=OFF -DHWY_ENABLE_CONTRIB=OFF
