#!/usr/bin/env bash
#MISE sources=["packages/lcms2/*", "*.sh", "toolchain/*", "targets/**/*", "mise.*"]
#MISE outputs=["work/prefix/{{env.TARGET}}/lib/liblcms2.a"]
set -euo pipefail
source functions.sh

fetch lcms2
meson_install -Dtests=disabled -Djpeg=disabled -Dtiff=disabled -Dutils=false
