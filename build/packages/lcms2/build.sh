#!/usr/bin/env bash
#MISE sources=["packages/lcms2/*", "tasks/*", "toolchain/*", "targets/**/*", "mise.*"]
#MISE outputs=["work/prefix/{{env.TARGET}}/lib/liblcms2.a"]
set -euo pipefail

mise run fetch packages/lcms2/source.json "$SRC/lcms2"
cd "$SRC/lcms2"
mise run meson-install -Dtests=disabled -Djpeg=disabled -Dtiff=disabled -Dutils=false
