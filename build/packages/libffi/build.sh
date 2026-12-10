#!/usr/bin/env bash
#MISE sources=["build/packages/libffi/*", "build/*.sh", "build/toolchain/*", "build/targets/**/*", "mise.*"]
#MISE outputs=["work/prefix/{{env.TARGET}}/lib/libffi.a"]
set -euo pipefail
source build/functions.sh

fetch libffi
autotools_install --disable-docs --disable-multi-os-directory --disable-exec-static-tramp
