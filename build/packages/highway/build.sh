#!/usr/bin/env bash
#MISE sources=["packages/highway/*", "tasks/*", "toolchain/*", "targets/**/*", "mise.*"]
#MISE outputs=["work/prefix/{{env.TARGET}}/lib/libhwy.a"]
set -euo pipefail

mise run fetch packages/highway/source.json "$SRC/highway"
cd "$SRC/highway"
mise run cmake-install -DBUILD_TESTING=OFF -DHWY_ENABLE_TESTS=OFF -DHWY_ENABLE_EXAMPLES=OFF -DHWY_ENABLE_CONTRIB=OFF
