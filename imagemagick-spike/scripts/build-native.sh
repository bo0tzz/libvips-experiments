#!/bin/bash
# Build the spike_decode example of Immich's native_core against the lab libvips (run in the pixi env).
P=/workspace/work/lab/prefix-vips-tiff; E=/workspace/work/lab/.pixi/envs/default
export PKG_CONFIG_PATH=$P/lib/pkgconfig:$E/lib/pkgconfig
export RUSTFLAGS="-L $P/lib -L $E/lib -C link-arg=-Wl,-rpath-link,$E/lib"
export CARGO_TARGET_DIR=/workspace/work/lab/build/native-target CARGO_HOME=/workspace/work/.cargo
cd /workspace/work/repos/immich/native
PATH=/workspace/home/.cargo/bin:$PATH MISE_DISABLE_TOOLS=1 /workspace/home/.cargo/bin/cargo build --release -p native_core --features server --example spike_decode
