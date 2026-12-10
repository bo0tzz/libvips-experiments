#!/usr/bin/env bash
#MISE sources=["packages/libjpeg-turbo/*", "*.sh", "toolchain/*", "targets/**/*", "mise.*"]
#MISE outputs=["work/prefix/{{env.TARGET}}/lib/libjpeg.a"]
set -euo pipefail
source functions.sh

fetch libjpeg-turbo
cmake_install -DENABLE_SHARED=OFF -DWITH_TURBOJPEG=OFF -DWITH_TOOLS=OFF -DWITH_TESTS=OFF
