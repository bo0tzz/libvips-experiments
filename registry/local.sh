#!/usr/bin/env bash
# Packages work/crates, publishes them into a registry under work/registry and serves it on 127.0.0.1:8650.
# The layout mirrors the hosted one: /index/ is the sparse index, /releases/download/v<version>/ holds the crates.
set -euo pipefail
ROOT=$(cd "$(dirname "$0")/.." && pwd)
WORK=${WORK:-$ROOT/work}
PORT=${PORT:-8650}
BASE=http://127.0.0.1:$PORT
INDEX_URL=sparse+$BASE/index/
WWW=$WORK/registry
CRATES=$WORK/crates

mkdir -p "$WWW/index" "$CRATES/.cargo"
echo "{\"dl\":\"$BASE/releases/download/v{version}/{crate}.crate\"}" > "$WWW/index/config.json"
printf '[registries.immich]\nindex = "%s"\n' "$INDEX_URL" > "$CRATES/.cargo/config.toml"

python3 -m http.server "$PORT" --bind 127.0.0.1 --directory "$WWW" > "$WORK/registry.log" 2>&1 &
server=$!
trap 'kill $server' EXIT
curl -fs --retry 10 --retry-connrefused -o /dev/null "$BASE/index/config.json" || { cat "$WORK/registry.log" >&2; exit 1; }

publish() {
  local dir=$1 crate manifest name version
  (cd "$dir" && cargo package --quiet --allow-dirty --no-verify)
  for crate in "$dir"/target/package/*.crate; do
    manifest=$(tar xzf "$crate" -O --wildcards '*/Cargo.toml')
    name=$(sed -n 's/^name = "\(.*\)"/\1/p' <<<"$manifest" | head -n 1)
    version=$(sed -n 's/^version = "\(.*\)"/\1/p' <<<"$manifest" | head -n 1)
    python3 "$ROOT/registry/add.py" "$WWW/index" "$INDEX_URL" "$crate"
    mkdir -p "$WWW/releases/download/v$version"
    cp "$crate" "$WWW/releases/download/v$version/$name.crate"
  done
}

# The front crate goes last: packaging it resolves the per-target crates against the index.
for dir in "$CRATES"/vips-bundle-*/; do
  publish "$dir"
done
publish "$CRATES/vips-bundle"

echo "serving $INDEX_URL, stop with ctrl-c"
wait $server
