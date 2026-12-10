#!/usr/bin/env bash
#MISE sources=["build/packages/lcms2/*", "build/env.sh", "build/toolchain/*", "build/targets/**/*", "mise.lock"]
#MISE outputs=["work/prefix/{{env.TARGET}}/lib/liblcms2.a"]
set -euo pipefail
source build/env.sh

fetch lcms2
meson_install -Dtests=disabled -Djpeg=disabled -Dtiff=disabled -Dutils=false
