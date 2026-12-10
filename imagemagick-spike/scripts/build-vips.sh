#!/usr/bin/env bash
# Build libvips 8.19.0-rc3 (3e7d54a5) + base-images' four patches into $1 with TIFF $2 (enabled|disabled),
# magick module linked against the static ImageMagick at $3. Run inside the pixi env.
set -euo pipefail
PREFIX=$1; TIFF=$2; IM=$3; NAME=$(basename "$PREFIX")
SRC=/workspace/work/lab/src/libvips
B=/workspace/work/lab/build/$NAME
export PKG_CONFIG_PATH=$IM/lib/pkgconfig:${PKG_CONFIG_PATH:-}
export PKG_CONFIG=/workspace/work/scripts/pkg-config-magick-static
rm -rf "$B"
set -x
meson setup "$B" "$SRC" --prefix="$PREFIX" --buildtype=release --libdir=lib \
  -Dintrospection=disabled -Dtiff=$TIFF -Dmagick=enabled -Dmagick-package=MagickCore -Dmagick-module=enabled \
  -Dmodules=enabled -Dcpp-docs=false -Ddocs=false -Dexamples=false > "$B.setup.log" 2>&1 || { cat "$B.setup.log" | tail -40; exit 1; }
ninja -C "$B" install > "$B.ninja.log" 2>&1
