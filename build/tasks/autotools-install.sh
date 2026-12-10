#!/usr/bin/env bash
#MISE description="Configure, build and install the autotools project in the current directory into the prefix"
#MISE dir="{{cwd}}"
#MISE output="interleave"
set -euo pipefail

CFLAGS="-O2 $CFLAGS" CXXFLAGS="-O2 $CXXFLAGS" ./configure --build="$(uname -m)-pc-linux-gnu" --host="$GNU_HOST" \
  --prefix="$PREFIX" --libdir="$PREFIX/lib" --enable-static --disable-shared --with-pic \
  --disable-dependency-tracking "$@"
make -j "$(nproc)"
make install
