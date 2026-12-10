#!/usr/bin/env bash
#MISE sources=["packages/libexif/*", "*.sh", "toolchain/*", "targets/**/*", "mise.*"]
#MISE outputs=["work/prefix/{{env.TARGET}}/lib/libexif.a"]
set -euo pipefail
source functions.sh

fetch libexif
autotools_install --disable-nls --disable-docs
