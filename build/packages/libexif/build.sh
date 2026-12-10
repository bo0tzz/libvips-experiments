#!/usr/bin/env bash
#MISE sources=["build/packages/libexif/*", "build/*.sh", "build/toolchain/*", "build/targets/**/*", "mise.*"]
#MISE outputs=["work/prefix/{{env.TARGET}}/lib/libexif.a"]
set -euo pipefail
source build/functions.sh

fetch libexif
autotools_install --disable-nls --disable-docs
