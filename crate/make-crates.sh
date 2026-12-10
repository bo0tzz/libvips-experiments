#!/usr/bin/env bash
# make-crates.sh <bundle version>
# Writes one crate per built target (work/dist/*) and the front crate that picks between them into work/crates.
# The libvips version becomes build metadata: 0.1.0 is written as 0.1.0+vips.8.19.0.
set -euo pipefail
ROOT=$(cd "$(dirname "$0")/.." && pwd)
WORK=${WORK:-$ROOT/work}
BUNDLE_VERSION=${1:?usage: make-crates.sh <bundle version>}
VERSION=$BUNDLE_VERSION+vips.$(jq -r .version "$ROOT/sources/libvips.json")
OUT=$WORK/crates

cfg_for() {
  case $1 in
    x86_64-unknown-linux-gnu) echo 'all(target_arch = "x86_64", target_os = "linux", target_env = "gnu")' ;;
    aarch64-unknown-linux-gnu) echo 'all(target_arch = "aarch64", target_os = "linux", target_env = "gnu")' ;;
    aarch64-apple-darwin) echo 'all(target_arch = "aarch64", target_os = "macos")' ;;
    *) echo "no cfg known for $1" >&2; return 1 ;;
  esac
}

rm -rf "$OUT"
mkdir -p "$OUT"
dependencies=""
targets=()
for dist in "$WORK"/dist/*/; do
  triple=$(basename "$dist")
  cfg=$(cfg_for "$triple")
  name=vips-bundle-$triple
  targets+=("$triple")
  mkdir -p "$OUT/$name/src"
  cp -a "$dist/lib" "$dist/include" "$dist/sources.json" "$OUT/$name/"
  sed -e "s/@NAME@/$name/g" -e "s/@VERSION@/$VERSION/g" -e "s/@TRIPLE@/$triple/g" -e "s/@LINKS@/${name//-/_}/g" \
    "$ROOT/crate/target/Cargo.toml" > "$OUT/$name/Cargo.toml"
  sed -e "s/@NAME@/$name/g" -e "s/@TRIPLE@/$triple/g" "$ROOT/crate/target/build.rs" > "$OUT/$name/build.rs"
  echo '#![no_std]' > "$OUT/$name/src/lib.rs"
  dependencies+="
[target.'cfg($cfg)'.dependencies]
$name = { version = \"=$BUNDLE_VERSION\", registry = \"immich\" }
"
done
[ ${#targets[@]} -gt 0 ] || { echo "nothing built under $WORK/dist" >&2; exit 1; }

mkdir -p "$OUT/vips-bundle/src"
{
  sed -e "s/@VERSION@/$VERSION/g" "$ROOT/crate/front/Cargo.toml"
  echo "$dependencies"
} > "$OUT/vips-bundle/Cargo.toml"
sed -e "s/@TARGETS@/${targets[*]}/" "$ROOT/crate/front/build.rs" > "$OUT/vips-bundle/build.rs"
echo '#![no_std]' > "$OUT/vips-bundle/src/lib.rs"

echo "$VERSION: ${targets[*]}"
