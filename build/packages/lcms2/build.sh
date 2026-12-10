#!/usr/bin/env bash
set -euo pipefail
source build/env.sh

fetch lcms2
meson_install -Dtests=disabled -Djpeg=disabled -Dtiff=disabled -Dutils=false
