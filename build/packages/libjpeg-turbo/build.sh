#!/usr/bin/env bash
#MISE sources=["build/packages/libjpeg-turbo/*", "build/env.sh", "build/toolchain/*", "build/targets/**/*", "mise.lock"]
#MISE outputs=["work/prefix/{{env.TARGET}}/lib/libjpeg.a"]
set -euo pipefail
source build/env.sh

fetch libjpeg-turbo
cmake_install -DENABLE_SHARED=OFF -DWITH_TURBOJPEG=OFF -DWITH_TOOLS=OFF -DWITH_TESTS=OFF
