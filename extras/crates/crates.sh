#!/usr/bin/env bash
set -euo pipefail

version=${1:?usage: mise run crates <version>}
full_version=$version+vips.$(jq -r .version build/packages/libvips/source.json)
out=work/crates

cfg_for() {
  case $1 in
    x86_64-unknown-linux-gnu) echo 'all(target_arch = "x86_64", target_os = "linux", target_env = "gnu")' ;;
    aarch64-unknown-linux-gnu) echo 'all(target_arch = "aarch64", target_os = "linux", target_env = "gnu")' ;;
    aarch64-apple-darwin) echo 'all(target_arch = "aarch64", target_os = "macos")' ;;
    *) echo "no cfg known for $1" >&2; return 1 ;;
  esac
}

rm -rf "$out"
mkdir -p "$out"

# One crate per built target, holding the library and headers.
dependencies=""
targets=()
for dist in work/dist/*/; do
  target=$(basename "$dist")
  cfg=$(cfg_for "$target")
  name=vips-bundle-$target
  targets+=("$target")
  mkdir -p "$out/$name/src"
  cp -a "$dist/lib" "$dist/include" "$dist/sources.json" "$out/$name/"
  sed -e "s/@NAME@/$name/g" -e "s/@VERSION@/$full_version/g" -e "s/@TRIPLE@/$target/g" \
    -e "s/@LINKS@/${name//-/_}/g" extras/crates/target/Cargo.toml > "$out/$name/Cargo.toml"
  sed -e "s/@NAME@/$name/g" -e "s/@TRIPLE@/$target/g" extras/crates/target/build.rs > "$out/$name/build.rs"
  echo '#![no_std]' > "$out/$name/src/lib.rs"
  dependencies+="
[target.'cfg($cfg)'.dependencies]
$name = { version = \"=$version\", registry = \"immich\" }
"
done
[ ${#targets[@]} -gt 0 ] || { echo "nothing built under work/dist" >&2; exit 1; }

# The front crate, which depends on whichever of those matches the target being compiled.
mkdir -p "$out/vips-bundle/src"
{
  sed -e "s/@VERSION@/$full_version/g" extras/crates/front/Cargo.toml
  echo "$dependencies"
} > "$out/vips-bundle/Cargo.toml"
sed -e "s/@TARGETS@/${targets[*]}/" extras/crates/front/build.rs > "$out/vips-bundle/build.rs"
echo '#![no_std]' > "$out/vips-bundle/src/lib.rs"

echo "$full_version: ${targets[*]}"
