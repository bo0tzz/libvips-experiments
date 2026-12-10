#!/usr/bin/env bash
# Renders every SVG listed on stdin (paths relative to $ROOT) with both renderers into $OUT/{resvg,rsvg}/,
# keeping the directory layout, and appends one JSON line per render to $OUT/renders.jsonl.
# Usage: render-all.sh <root> <out> <size or 0> <fonts-dir> < list
set -u
ROOT=$1; OUT=$2; SIZE=$3; FONTS=$4
BIN=/workspace/work/svg-proof/target/release/svg2vips
export LD_LIBRARY_PATH=/workspace/work/.tools/env/lib
export FONTCONFIG_FILE=/workspace/work/fidelity/fonts.conf
mkdir -p "$OUT"
one() {
  rel=$1
  for r in resvg rsvg; do
    dst="$OUT/$r/${rel%.svg}.png"; mkdir -p "$(dirname "$dst")"
    # 20 s and 1 GiB per render, so a pathological file cannot stall the run.
    line=$( (ulimit -v 1048576; timeout 20 "$BIN" $r "$ROOT/$rel" "$dst" "$SIZE" "$FONTS") 2>/dev/null)
    status=$?
    [ -n "$line" ] || line="{\"renderer\":\"$r\",\"file\":\"$ROOT/$rel\",\"ok\":false,\"error\":\"exit $status\"}"
    echo "$line"
  done
}
export -f one; export ROOT OUT SIZE FONTS BIN
xargs -P 4 -I{} bash -c 'one "$@"' _ {} >> "$OUT/renders.jsonl"
