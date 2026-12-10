#!/usr/bin/env bash
# publish.sh <file.crate>...  — what a release job does, against the local stand-ins:
#   1. "upload" each .crate as a release asset: $BLOBS/v<version>/<crate>.crate
#      (asset name has no '+'; the '+' only appears in the tag, which GitHub keeps as is)
#   2. add the index entries with margo (it computes the sha256 and writes the index line)
# The front crate must come after the per-target crates (cargo package resolves its deps).
set -euo pipefail
SPIKE=${SPIKE:-$(cd "$(dirname "$0")/.." && pwd)}
INDEX=${INDEX:-$SPIKE/registry/index}
BLOBS=${BLOBS:-$SPIKE/registry/blobs}
for f in "$@"; do
  manifest=$(tar xzf "$f" -O --wildcards '*/Cargo.toml')
  name=$(sed -n 's/^name = "\(.*\)"/\1/p' <<<"$manifest" | head -1)
  version=$(sed -n 's/^version = "\(.*\)"/\1/p' <<<"$manifest" | head -1)
  mkdir -p "$BLOBS/v$version"
  cp "$f" "$BLOBS/v$version/$name.crate"
  margo add --registry "$INDEX" "$f" 2>&1 | grep -v -e Warning -e 'HTML feature' -e '^$' || true
  echo "  asset: v$version/$name.crate  sha256 $(sha256sum "$f" | cut -c1-16)…"
done
# margo also copies the .crate next to the index; the crates live in releases instead
rm -rf "${INDEX:?}/crates"
