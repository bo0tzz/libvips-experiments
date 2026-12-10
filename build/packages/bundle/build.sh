#!/usr/bin/env bash
#MISE description="Link the libraries into work/dist/$TARGET: one shared library, its headers and the list of sources"
#MISE depends=["libvips:build"]
#MISE sources=["build/packages/bundle/*", "build/toolchain/*", "build/targets/**/*", "mise.*"]
#MISE outputs=["work/dist/{{env.TARGET}}/lib/libvips-bundle.so"]
set -euo pipefail

rm -rf "$DIST"
mkdir -p "$DIST/lib" "$DIST/include"

# Only libvips, GLib and GObject are the bundle's API. They go in whole; everything else is pulled in by reference
# and stays hidden.
api=("$PREFIX/lib/libvips.a" "$PREFIX/lib/libgobject-2.0.a" "$PREFIX/lib/libglib-2.0.a")
rest=()
for flag in $("$PKG_CONFIG" --libs vips); do
  case $flag in
    -lvips | -lgobject-2.0 | -lglib-2.0) ;;
    *) rest+=("$flag") ;;
  esac
done

"$CXX" -shared -o "$DIST/lib/libvips-bundle.so" \
  -Wl,-soname,libvips-bundle.so \
  -Wl,--version-script=build/packages/bundle/exports.map \
  -Wl,-Bsymbolic -Wl,-z,nodelete -Wl,--gc-sections -Wl,--no-undefined -s \
  -Wl,--whole-archive "${api[@]}" -Wl,--no-whole-archive \
  "${rest[@]}"

cp -a "$PREFIX/include/vips" "$PREFIX/include/glib-2.0" "$DIST/include/"
cp "$PREFIX/lib/glib-2.0/include/glibconfig.h" "$DIST/include/glib-2.0/"

jq -s 'map({(.name): {version, revision, sha256} | with_entries(select(.value != null))}) | add' \
  build/packages/*/source.json > "$DIST/sources.json"
