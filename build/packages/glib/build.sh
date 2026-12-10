#!/usr/bin/env bash
#MISE depends=["pcre2:build", "libffi:build", "zlib-ng:build"]
#MISE sources=["build/packages/glib/*", "build/*.sh", "build/toolchain/*", "build/targets/**/*", "mise.*"]
#MISE outputs=["work/prefix/{{env.TARGET}}/lib/libglib-2.0.a"]
set -euo pipefail
source build/functions.sh

fetch glib
meson_install -Dintrospection=disabled -Dnls=disabled -Dlibmount=disabled -Dselinux=disabled -Dsysprof=disabled \
  -Dlibelf=disabled -Dxattr=false -Dtests=false -Dglib_debug=disabled -Dman-pages=disabled -Ddocumentation=false
