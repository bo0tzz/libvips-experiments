#!/usr/bin/env bash
#MISE sources=["build/packages/libexif/*", "build/env.sh", "build/toolchain/*", "build/targets/**/*", "mise.lock"]
#MISE outputs=["work/prefix/{{env.TARGET}}/lib/libexif.a"]
set -euo pipefail
source build/env.sh

fetch libexif
autotools_install --disable-nls --disable-docs
