#!/usr/bin/env bash
#MISE sources=["packages/expat/*", "tasks/*", "toolchain/*", "targets/**/*", "mise.*"]
#MISE outputs=["work/prefix/{{env.TARGET}}/lib/libexpat.a"]
set -euo pipefail

mise run fetch packages/expat/source.json "$SRC/expat"
cd "$SRC/expat/expat"
mise run cmake-install -DEXPAT_BUILD_TOOLS=OFF -DEXPAT_BUILD_EXAMPLES=OFF -DEXPAT_BUILD_TESTS=OFF \
  -DEXPAT_BUILD_DOCS=OFF -DEXPAT_SHARED_LIBS=OFF
