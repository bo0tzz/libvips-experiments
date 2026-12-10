#!/usr/bin/env bash
# build.sh <target triple> [library...]
# Builds every library in sources/ as a static archive, then links them into one shared library in work/dist.
# A library is skipped while its pin, recipe and patches are unchanged and nothing before it in the order was rebuilt.
# Naming libraries rebuilds just those and skips the link.
set -euo pipefail
HERE=$(dirname "$0")
source "$HERE/env.sh" "$@"
shift

ORDER=(
  zlib-ng libffi pcre2 glib expat libexif libpng libjpeg-turbo libwebp lcms2 highway
  brotli libjxl libraw libultrahdr libde265 dav1d aom libheif
  libvips
)

"$HERE/toolchain.sh" "$TRIPLE"
source "$TC/env.sh"
source "$HERE/lib.sh"
mkdir -p "$SRC" "$LOGS" "$PREFIX/.built"

names=("$@")
[ $# -gt 0 ] || names=("${ORDER[@]}")

rebuilt=false
for name in "${names[@]}"; do
  stamp=$PREFIX/.built/$name
  key=$(shopt -s nullglob; cat "$ROOT/sources/$name.json" "$ROOT/sources/$name.sh" "$ROOT/sources/$name-patches"/*.patch | sha256sum)
  if [ $# -eq 0 ] && [ $rebuilt = false ] && [ "$(cat "$stamp" 2>/dev/null)" = "$key" ]; then
    continue
  fi
  rebuilt=true
  start=$SECONDS
  # Not under `if`: bash ignores set -e inside a command whose status is being tested.
  set +e
  (set -e; fetch "$name"; source "$ROOT/sources/$name.sh") > "$LOGS/$name.log" 2>&1
  status=$?
  set -e
  if [ $status -ne 0 ]; then
    echo "$name failed, see $LOGS/$name.log" >&2
    tail -n 15 "$LOGS/$name.log" | cut -c 1-300 >&2
    exit 1
  fi
  echo "$key" > "$stamp"
  echo "$name $(jq -r .version "$ROOT/sources/$name.json") built in $((SECONDS - start))s"
done

if [ $# -eq 0 ]; then
  "$HERE/link.sh" "$TRIPLE"
  "$HERE/check.sh" "$TRIPLE"
fi
