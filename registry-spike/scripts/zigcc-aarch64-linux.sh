#!/bin/sh
# zig as a cross linker for aarch64-unknown-linux-gnu; drops flags zig doesn't take.
for a in "$@"; do
  shift
  case "$a" in -Wl,--fix-cortex-a53-843419|-fuse-ld=lld|-B*gcc-ld) ;; *) set -- "$@" "$a" ;; esac
done
exec zig cc -target aarch64-linux-gnu.2.28 "$@"
