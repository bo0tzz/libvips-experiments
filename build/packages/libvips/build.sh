#!/usr/bin/env bash
#MISE depends=[
#MISE   "glib:build", "expat:build", "zlib-ng:build", "libexif:build", "lcms2:build", "highway:build",
#MISE   "libjpeg-turbo:build", "libpng:build", "libwebp:build", "libjxl:build", "libheif:build",
#MISE   "libultrahdr:build", "libraw:build",
#MISE ]
#MISE sources=["packages/libvips/*", "tasks/*", "toolchain/*", "targets/**/*", "mise.*"]
#MISE outputs=["work/prefix/{{env.TARGET}}/lib/libvips.a"]
set -euo pipefail

mise run fetch packages/libvips/source.json "$SRC/libvips"
cd "$SRC/libvips"
mise run meson-install -Dauto_features=disabled -Dmodules=disabled -Dintrospection=disabled -Dcplusplus=false \
  -Ddeprecated=false -Dexamples=false -Dcpp-docs=false -Ddocs=false -Dzlib=enabled -Djpeg=enabled -Dpng=enabled \
  -Dwebp=enabled -Dlcms=enabled -Dhighway=enabled -Dexif=enabled -Djpeg-xl=enabled -Dheif=enabled -Duhdr=enabled \
  -Draw=enabled
