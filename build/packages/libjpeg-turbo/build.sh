#!/usr/bin/env bash
#MISE sources=["build/packages/libjpeg-turbo/*", "build/*.sh", "build/toolchain/*", "build/targets/**/*", "mise.*"]
#MISE outputs=["work/prefix/{{env.TARGET}}/lib/libjpeg.a"]
set -euo pipefail
source build/functions.sh

fetch libjpeg-turbo
cmake_install -DENABLE_SHARED=OFF -DWITH_TURBOJPEG=OFF -DWITH_TOOLS=OFF -DWITH_TESTS=OFF
