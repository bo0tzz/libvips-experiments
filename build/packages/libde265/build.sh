#!/usr/bin/env bash
#MISE sources=["build/packages/libde265/*", "build/*.sh", "build/toolchain/*", "build/targets/**/*", "mise.*"]
#MISE outputs=["work/prefix/{{env.TARGET}}/lib/libde265.a"]
set -euo pipefail
source build/functions.sh

fetch libde265
cmake_install -DENABLE_SDL=OFF -DENABLE_DECODER=OFF -DENABLE_ENCODER=OFF
