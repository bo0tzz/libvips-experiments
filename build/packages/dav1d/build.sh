#!/usr/bin/env bash
#MISE sources=["packages/dav1d/*", "tasks/*", "toolchain/*", "targets/**/*", "mise.*"]
#MISE outputs=["work/prefix/{{env.TARGET}}/lib/libdav1d.a"]
set -euo pipefail

mise run fetch packages/dav1d/source.json "$SRC/dav1d"
cd "$SRC/dav1d"
mise run meson-install -Denable_tools=false -Denable_tests=false -Denable_examples=false
