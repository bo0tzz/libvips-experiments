#!/usr/bin/env bash
#MISE depends=["pcre2:build", "libffi:build", "zlib-ng:build"]
#MISE sources=["build/packages/glib/*", "build/env.sh", "build/toolchain/*", "build/targets/**/*", "mise.lock"]
#MISE outputs=["work/prefix/{{env.TARGET}}/lib/libglib-2.0.a"]
set -euo pipefail
source build/env.sh

fetch glib
meson_install -Dintrospection=disabled -Dnls=disabled -Dlibmount=disabled -Dselinux=disabled -Dsysprof=disabled \
  -Dlibelf=disabled -Dxattr=false -Dtests=false -Dglib_debug=disabled -Dman-pages=disabled -Ddocumentation=false
