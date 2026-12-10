#!/usr/bin/env bash
#MISE sources=["packages/dav1d/*", "*.sh", "toolchain/*", "targets/**/*", "mise.*"]
#MISE outputs=["work/prefix/{{env.TARGET}}/lib/libdav1d.a"]
set -euo pipefail
source functions.sh

fetch dav1d
meson_install -Denable_tools=false -Denable_tests=false -Denable_examples=false
