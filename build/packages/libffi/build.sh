#!/usr/bin/env bash
#MISE sources=["packages/libffi/*", "*.sh", "toolchain/*", "targets/**/*", "mise.*"]
#MISE outputs=["work/prefix/{{env.TARGET}}/lib/libffi.a"]
set -euo pipefail
source functions.sh

fetch libffi
autotools_install --disable-docs --disable-multi-os-directory --disable-exec-static-tramp
