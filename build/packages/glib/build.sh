#!/usr/bin/env bash
#MISE depends=["pcre2:build", "libffi:build", "zlib-ng:build"]
#MISE sources=["packages/glib/*", "tasks/*", "toolchain/*", "targets/**/*", "mise.*"]
#MISE outputs=["work/prefix/{{env.TARGET}}/lib/libglib-2.0.a"]
set -euo pipefail

mise run fetch packages/glib/source.json "$SRC/glib"
cd "$SRC/glib"
mise run meson-install -Dintrospection=disabled -Dnls=disabled -Dlibmount=disabled -Dselinux=disabled \
  -Dsysprof=disabled -Dlibelf=disabled -Dxattr=false -Dtests=false -Dglib_debug=disabled -Dman-pages=disabled \
  -Ddocumentation=false
