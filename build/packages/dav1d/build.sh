#!/usr/bin/env bash
#MISE sources=["build/packages/dav1d/*", "build/*.sh", "build/toolchain/*", "build/targets/**/*", "mise.*"]
#MISE outputs=["work/prefix/{{env.TARGET}}/lib/libdav1d.a"]
set -euo pipefail
source build/functions.sh

fetch dav1d
meson_install -Denable_tools=false -Denable_tests=false -Denable_examples=false
