#!/usr/bin/env bash
# usage: rustlink.sh <arch> <mode> [extra static libs...]
# mode: host   = rustc default linker (host cc, host glibc)
#       sysroot = host cc with conda glibc-2.28 sysroot (--sysroot)
#       zig    = zig cc as linker
set -euo pipefail
ROOT=/workspace/work; A=$1; MODE=$2; shift 2
source $ROOT/tc/$A/env.sh
RT=$A-unknown-linux-gnu
if [ -n "${BUNDLE:-}" ]; then LIBS="whole=smoke vips-bundle"; export VIPS_EXTRA_SEARCH=$PREFIX/bundle RUSTLINK_DYLIBS="dylib=m dylib=pthread dylib=dl dylib=resolv"
else LIBS="whole=smoke vips $* gio-2.0 gmodule-2.0 gobject-2.0 glib-2.0 pcre2-8 ffi expat jpeg png16 z"; fi
export VIPS_PREFIX=$PREFIX VIPS_LIBS="$LIBS ${RUSTLINK_DYLIBS:-}"
TV=$(echo $RT | tr a-z- A-Z_)
case $MODE in
  host) if [ $A = aarch64 ]; then echo "no host aarch64 gcc"; exit 1; fi ;;
  sysroot) SR=$(mise -C $ROOT where conda:sysroot_linux-$([ $A = x86_64 ] && echo 64 || echo aarch64))/$A-conda-linux-gnu/sysroot
           export RUSTFLAGS="-C link-arg=--sysroot=$SR ${RUSTFLAGS_EXTRA:-}"
           [ $A = aarch64 ] && export CARGO_TARGET_${TV}_LINKER=${AARCH64_GCC:?set AARCH64_GCC to an aarch64 cross gcc} ;;
  zig) printf '#!/bin/sh\nexec %s cc -target %s "$@"\n' "$(mise -C $ROOT which zig)" "$TARGET" > $TC/bin/zig-linker; chmod +x $TC/bin/zig-linker
       export CARGO_TARGET_${TV}_LINKER=$TC/bin/zig-linker RUSTFLAGS="${RUSTFLAGS_EXTRA:-}" ;;
esac
cd $ROOT/rustlink
cargo build --release --target $RT --target-dir $ROOT/rustlink/target-$MODE 2>&1 | tail -25
SO=$ROOT/rustlink/target-$MODE/$RT/release/libvipslink.so
echo "--- $SO"; readelf -d $SO | grep NEEDED
echo "max GLIBC: $(readelf -V $SO | grep -o 'GLIBC_[0-9.]*' | sort -uV | tail -1)"
