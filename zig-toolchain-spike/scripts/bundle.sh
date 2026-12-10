#!/usr/bin/env bash
# Merge libvips and every static dependency (per pkg-config --static), plus zig's libc++/libc++abi,
# into one archive: out/<arch>/bundle/libvips-bundle.a. Prints the system libs a consumer must add.
set -euo pipefail
A=$1; ROOT=/workspace/work; source $ROOT/tc/$A/env.sh
B=$PREFIX/bundle; mkdir -p $B; rm -f $B/libvips-bundle.a
LIBS=$($PKG_CONFIG --libs-only-l vips | tr ' ' '\n' | sed -n 's/^-l//p' | awk '!seen[$0]++')
SYS=""
{ echo "create $B/libvips-bundle.a"
  for l in $LIBS; do
    if [ -f $PREFIX/lib/lib$l.a ]; then echo "addlib $PREFIX/lib/lib$l.a"
    elif [ "$l" = "c++" ]; then :   # zig's libc++, added below
    else SYS="$SYS $l"; fi
  done
  echo "addlib $PREFIX/lib/zigrt/libc++.a"; echo "addlib $PREFIX/lib/zigrt/libc++abi.a"; echo "addlib $PREFIX/lib/zigrt/libcompiler_rt.a"
  echo save; echo end; } > $B/bundle.mri
$AR -M < $B/bundle.mri
$RANLIB $B/libvips-bundle.a
echo "$SYS" | tr ' ' '\n' | awk 'NF && !seen[$0]++' > $B/system-libs.txt
ls -la $B/libvips-bundle.a; echo "system libs: $(tr '\n' ' ' < $B/system-libs.txt)"
