#!/bin/bash
# Compare loaders over a set of files. For each file:
#   IM  = current image (base-server-dev:commit-4a477e8) magickload
#   TIF = lab variant (libvips 8.19.0-rc3 + patches, -Dtiff=enabled) tiffload
#   MIN = lab variant magickload (minimal static ImageMagick)   [skipped if NOMIN=1]
# each tried with fail_on=error (Immich's default, strict) and, if that fails, fail_on=none.
# Usage: compare.sh OUTDIR LOADER_B files...   (LOADER_B defaults to tiffload)
. /workspace/work/env.sh
OUT=$1; LB=$2; shift 2; mkdir -p $OUT
T=/workspace/work/tools
load() { # runner loader file out -> prints "strict|lenient|FAIL: header"
  local run=$1 l=$2 f=$3 o=$4 r
  if r=$($run $l error "$f" "$o" 2>/dev/null); then echo "ok $r"; return; fi
  local e=$r
  if r=$($run $l none "$f" "$o" 2>/dev/null); then echo "lenient-only($e) $r"; return; fi
  echo "$r"
}
im()  { imgx $T/loadcmp-image dump "$@"; }
var() { vt $T/loadcmp-variant dump "$@"; }
for f in "$@"; do
  n=$(basename "$f"); n=${n%.*}
  a=$(load im magickload "$f" $OUT/$n.im.v)
  b=$(load var $LB "$f" $OUT/$n.tif.v)
  [ "${NOMIN:-0}" = 1 ] || c=$(load var magickload "$f" $OUT/$n.min.v)
  auto=$(vt $T/findload-variant "$f" 2>/dev/null | head -1 | cut -f2)
  ab=-; ac=-
  [ -f $OUT/$n.im.v ] && [ -f $OUT/$n.tif.v ] && ab=$(vt $T/loadcmp-variant cmp $OUT/$n.im.v $OUT/$n.tif.v 2>&1 | head -1)
  [ -f $OUT/$n.im.v ] && [ -f $OUT/$n.min.v ] && ac=$(vt $T/loadcmp-variant cmp $OUT/$n.im.v $OUT/$n.min.v 2>&1 | head -1)
  printf '%s\t%s\tIM: %s\t%s: %s\tIM-vs-%s: %s\tMIN: %s\tIM-vs-MIN: %s\n' "$n" "$auto" "$a" "$LB" "$b" "$LB" "$ab" "$c" "$ac"
  rm -f $OUT/$n.*.v
done
