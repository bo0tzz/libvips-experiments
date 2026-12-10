#!/usr/bin/env bash
#MISE sources=["packages/libde265/*", "tasks/*", "toolchain/*", "targets/**/*", "mise.*"]
#MISE outputs=["work/prefix/{{env.TARGET}}/lib/libde265.a"]
set -euo pipefail

mise run fetch packages/libde265/source.json "$SRC/libde265"
cd "$SRC/libde265"
mise run cmake-install -DENABLE_SDL=OFF -DENABLE_DECODER=OFF -DENABLE_ENCODER=OFF
