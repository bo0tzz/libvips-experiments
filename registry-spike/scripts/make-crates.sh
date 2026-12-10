#!/usr/bin/env bash
# Build the dummy static library per target and lay out the crates.
#   make-crates.sh <bundle-version> [out-dir]      e.g. make-crates.sh 0.7.0+vips.8.19.0
# Writes <out-dir>/vips-bundle-<triple>/ and <out-dir>/vips-bundle/.
set -euo pipefail
VERSION=$1
OUT=${2:-$(dirname "$0")/../crates}
SRC=$(cd "$(dirname "$0")/../native-src" && pwd)
PAD_MB=${PAD_MB:-50}          # padding added to the x86_64 crate to see a realistic size
REGISTRY=${REGISTRY:-immich}  # registry name the front crate's dependencies point at

# triple  cfg  compiler
TARGETS=(
  "x86_64-unknown-linux-gnu|all(target_arch = \"x86_64\", target_os = \"linux\", target_env = \"gnu\")|cc"
  "aarch64-unknown-linux-gnu|all(target_arch = \"aarch64\", target_os = \"linux\", target_env = \"gnu\")|zig cc -target aarch64-linux-gnu"
  "aarch64-apple-darwin|all(target_arch = \"aarch64\", target_os = \"macos\")|zig cc -target aarch64-macos"
)

mkdir -p "$OUT"
front_deps=""
for t in "${TARGETS[@]}"; do
  IFS='|' read -r triple cfg compiler <<<"$t"
  name="vips-bundle-$triple"
  dir="$OUT/$name"
  rm -rf "$dir"; mkdir -p "$dir/lib" "$dir/include" "$dir/src"
  tmp=$(mktemp -d)
  $compiler -c -O2 -fPIC -o "$tmp/vipsdummy.o" "$SRC/vipsdummy.c"
  zig ar rcs "$dir/lib/libvipsdummy.a" "$tmp/vipsdummy.o"
  rm -rf "$tmp"
  cp "$SRC/vipsdummy.h" "$dir/include/"
  if [[ $triple == x86_64-unknown-linux-gnu && $PAD_MB -gt 0 ]]; then
    # Random bytes, so gzip in the .crate can't shrink it.
    head -c "$((PAD_MB * 1024 * 1024))" /dev/urandom > "$dir/lib/padding.bin"
  fi
  links=${name//-/_}
  cat > "$dir/Cargo.toml" <<TOML
[package]
name = "$name"
version = "$VERSION"
edition = "2021"
description = "Prebuilt static libvips bundle for $triple (spike dummy)"
license = "MIT"
links = "$links"
include = ["build.rs", "src/**", "lib/**", "include/**"]

[lib]
path = "src/lib.rs"
TOML
  cat > "$dir/build.rs" <<RS
use std::{env, path::PathBuf};

fn main() {
    let target = env::var("TARGET").unwrap();
    // The front crate only pulls this in for its own target; this guards direct use.
    if target != "$triple" {
        panic!("$name holds libvips for $triple and cannot link into {target}");
    }
    let root = PathBuf::from(env::var("CARGO_MANIFEST_DIR").unwrap());
    // The front crate adds lib/ to the search path, so that VIPS_BUNDLE_DIR can replace it.
    // Read by the front crate's build script as DEP_${links^^}_ROOT and _INCLUDE.
    println!("cargo:root={}", root.display());
    println!("cargo:include={}", root.join("include").display());
}
RS
  echo '#![no_std]' > "$dir/src/lib.rs"
  front_deps+="
[target.'cfg($cfg)'.dependencies]
$name = { version = \"=${VERSION%%+*}\", registry = \"$REGISTRY\" }
"
done

dir="$OUT/vips-bundle"
rm -rf "$dir"; mkdir -p "$dir/src"
cat > "$dir/Cargo.toml" <<TOML
[package]
name = "vips-bundle"
version = "$VERSION"
edition = "2021"
description = "Links the prebuilt static libvips bundle for the target (spike dummy)"
license = "MIT"
links = "vips_bundle"
$front_deps
TOML
cat > "$dir/build.rs" <<'RS'
use std::env;

fn main() {
    // VIPS_BUNDLE_DIR points at a locally built bundle (lib/, include/) and wins over the
    // published one, without touching Cargo.lock. Meant for CI jobs testing a bundle PR.
    println!("cargo:rerun-if-env-changed=VIPS_BUNDLE_DIR");
    let target = env::var("TARGET").unwrap();
    let root = match env::var("VIPS_BUNDLE_DIR") {
        Ok(dir) => dir,
        Err(_) => {
            // Exactly one vips-bundle-<triple> dependency is active for a supported target;
            // its build script exports DEP_VIPS_BUNDLE_<TRIPLE>_ROOT.
            let Some((_, root)) = env::vars()
                .find(|(k, _)| k.starts_with("DEP_VIPS_BUNDLE_") && k.ends_with("_ROOT"))
            else {
                panic!(
                    "\n\nvips-bundle has no prebuilt libvips for the target `{target}`.\n\
                     Bundles exist for: x86_64-unknown-linux-gnu, aarch64-unknown-linux-gnu, aarch64-apple-darwin.\n\
                     Turn off the feature that needs libvips for this target, or set VIPS_BUNDLE_DIR\n\
                     to a bundle built for it.\n\n"
                );
            };
            root
        }
    };
    println!("cargo:rustc-link-search=native={root}/lib");
    println!("cargo:root={root}");
    println!("cargo:include={root}/include");
}
RS
cat > "$dir/src/lib.rs" <<'RS'
#![no_std]
//! Links the prebuilt libvips bundle for the target. The library search path comes from the
//! per-target crate's build script, as in windows-targets.

use core::ffi::c_int;

#[link(name = "vipsdummy", kind = "static")]
unsafe extern "C" {
    fn vips_dummy_version() -> c_int;
}

/// The libvips version the bundle was built from, as major*10000 + minor*100 + patch.
pub fn version() -> i32 {
    // SAFETY: takes no arguments and only returns a constant.
    unsafe { vips_dummy_version() }
}
RS
echo "crates written to $OUT"
