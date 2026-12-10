#!/usr/bin/env bash
#MISE sources=["packages/aom/*", "tasks/*", "toolchain/*", "targets/**/*", "mise.*"]
#MISE outputs=["work/prefix/{{env.TARGET}}/lib/libaom.a"]
set -euo pipefail

mise run fetch packages/aom/source.json "$SRC/aom"
cd "$SRC/aom"
mise run cmake-install -DENABLE_DOCS=0 -DENABLE_TESTS=0 -DENABLE_TESTDATA=0 -DENABLE_TOOLS=0 -DENABLE_EXAMPLES=0 \
  -DCONFIG_PIC=1 -DENABLE_NASM=1 -DCONFIG_AV1_DECODER=0 -DCONFIG_AV1_HIGHBITDEPTH=1 -DCONFIG_WEBM_IO=0
