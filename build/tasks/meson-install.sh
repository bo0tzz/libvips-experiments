#!/usr/bin/env bash
#MISE description="Configure, build and install the meson project in the current directory into the prefix"
#MISE dir="{{cwd}}"
#MISE output="interleave"
set -euo pipefail

meson setup _build --cross-file="$MISE_PROJECT_ROOT/targets/$TARGET/meson.ini" --prefix="$PREFIX" \
  --libdir=lib --default-library=static --buildtype=release -Db_staticpic=true "$@"
meson install -C _build
