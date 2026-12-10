#!/usr/bin/env bash
#MISE sources=["packages/libjpeg-turbo/*", "tasks/*", "toolchain/*", "targets/**/*", "mise.*"]
#MISE outputs=["work/prefix/{{env.TARGET}}/lib/libjpeg.a"]
set -euo pipefail

mise run fetch packages/libjpeg-turbo/source.json "$SRC/libjpeg-turbo"
cd "$SRC/libjpeg-turbo"
mise run cmake-install -DENABLE_SHARED=OFF -DWITH_TURBOJPEG=OFF -DWITH_TOOLS=OFF -DWITH_TESTS=OFF
