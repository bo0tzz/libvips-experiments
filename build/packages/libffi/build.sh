#!/usr/bin/env bash
#MISE sources=["build/packages/libffi/*", "build/env.sh", "build/toolchain/*", "build/targets/**/*", "mise.lock"]
#MISE outputs=["work/prefix/{{env.TARGET}}/lib/libffi.a"]
set -euo pipefail
source build/env.sh

fetch libffi
autotools_install --disable-docs --disable-multi-os-directory --disable-exec-static-tramp
