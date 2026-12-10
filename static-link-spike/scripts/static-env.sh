#!/usr/bin/env bash
# Runs a command in native/ against the static prefix only (no conda, no MISE_ENV=dev).
for v in $(env | grep -oE '^(__MISE[A-Z_]*|MISE_ENV|PKG_CONFIG[A-Z_]*|CARGO_TARGET_[A-Z0-9_]*_RUSTFLAGS|LIBRARY_PATH|LD_LIBRARY_PATH)='); do unset "${v%=}"; done
export MISE_ENV=static
B=${BUNDLE:-/workspace/work/prefix}
export PKG_CONFIG_LIBDIR=$B/lib/pkgconfig:$B/share/pkgconfig PKG_CONFIG_ALL_STATIC=1
export CARGO_TARGET_DIR=${CARGO_TARGET_DIR:-/workspace/work/target-static}
cd /workspace/work/immich-static/native && exec mise exec -- "$@"
