#!/usr/bin/env bash
#MISE sources=["build/packages/libde265/*", "build/env.sh", "build/toolchain/*", "build/targets/**/*", "mise.lock"]
#MISE outputs=["work/prefix/{{env.TARGET}}/lib/libde265.a"]
set -euo pipefail
source build/env.sh

fetch libde265
cmake_install -DENABLE_SDL=OFF -DENABLE_DECODER=OFF -DENABLE_ENCODER=OFF
