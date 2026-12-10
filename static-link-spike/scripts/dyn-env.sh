#!/usr/bin/env bash
# Runs a command in native/ with the conda libvips dev setup (mise.dev.toml), like a developer machine.
for v in $(env | grep -oE '^(__MISE[A-Z_]*|PKG_CONFIG[A-Z_]*|CARGO_TARGET_[A-Z0-9_]*_RUSTFLAGS|LIBRARY_PATH|LD_LIBRARY_PATH)='); do unset "${v%=}"; done
export MISE_ENV=dev CARGO_TARGET_DIR=${CARGO_TARGET_DIR:-/workspace/work/target-dyn}
cd /workspace/work/immich-static/native && exec mise exec -- "$@"
