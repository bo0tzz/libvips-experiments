#!/usr/bin/env bash
#MISE sources=["packages/libde265/*", "*.sh", "toolchain/*", "targets/**/*", "mise.*"]
#MISE outputs=["work/prefix/{{env.TARGET}}/lib/libde265.a"]
set -euo pipefail
source functions.sh

fetch libde265
cmake_install -DENABLE_SDL=OFF -DENABLE_DECODER=OFF -DENABLE_ENCODER=OFF
