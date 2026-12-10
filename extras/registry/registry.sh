#!/usr/bin/env bash
# The layout mirrors the hosted one: /index/ is the sparse index, /releases/download/v<version>/ holds the crates.
set -euo pipefail

here=$(cd "$(dirname "$0")" && pwd)
root=$PWD
base=http://127.0.0.1:8650
index_url=sparse+$base/index/
www=$root/work/registry
crates=$root/work/crates

mkdir -p "$www/index" "$crates/.cargo"
echo "{\"dl\":\"$base/releases/download/v{version}/{crate}.crate\"}" > "$www/index/config.json"
printf '[registries.immich]\nindex = "%s"\n' "$index_url" > "$crates/.cargo/config.toml"

python3 -m http.server 8650 --bind 127.0.0.1 --directory "$www" > "$root/work/registry.log" 2>&1 &
server=$!
trap 'kill $server' EXIT
curl -fs --retry 10 --retry-connrefused -o /dev/null "$base/index/config.json" || {
  cat "$root/work/registry.log" >&2
  exit 1
}

publish() {
  local dir=$1 crate manifest name version
  (cd "$dir" && cargo package --quiet --allow-dirty --no-verify)
  for crate in "$dir"/target/package/*.crate; do
    manifest=$(tar xzf "$crate" -O --wildcards '*/Cargo.toml')
    name=$(sed -n 's/^name = "\(.*\)"/\1/p' <<< "$manifest" | head -n 1)
    version=$(sed -n 's/^version = "\(.*\)"/\1/p' <<< "$manifest" | head -n 1)
    python3 "$here/add.py" "$www/index" "$index_url" "$crate"
    mkdir -p "$www/releases/download/v$version"
    cp "$crate" "$www/releases/download/v$version/$name.crate"
  done
}

# The front crate goes last: packaging it resolves the per-target crates against the index.
for dir in "$crates"/vips-bundle-*/; do
  publish "$dir"
done
publish "$crates/vips-bundle"

echo "serving $index_url, stop with ctrl-c"
wait $server
