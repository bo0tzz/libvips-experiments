#!/usr/bin/env bash
set -euo pipefail
source build/env.sh

lib=$DIST/lib/libvips-bundle.so
fail() {
  echo "check failed: $*" >&2
  exit 1
}

needed=$(readelf -d "$lib" | sed -n 's/.*(NEEDED).*\[\(.*\)\]/\1/p')
for n in $needed; do
  case $n in
    libc.so.6 | libm.so.6 | libpthread.so.0 | libdl.so.2 | librt.so.1 | libresolv.so.2 | ld-linux-*.so.*) ;;
    *) fail "needs $n at runtime" ;;
  esac
done

glibc=$(readelf -V "$lib" | grep -o 'GLIBC_[0-9.]*' | sort -uV | tail -n 1)
[ "$(printf '%s\n' GLIBC_2.28 "$glibc" | sort -V | tail -n 1)" = GLIBC_2.28 ] || fail "needs $glibc, baseline is 2.28"

readelf -d "$lib" | grep -q NODELETE || fail "not linked with -z nodelete"

exported=$(nm -D --defined-only "$lib" | awk '{print $NF}')
stray=$(grep -v -E '^(vips_|g_)' <<< "$exported" || true)
[ -z "$stray" ] || fail "exports symbols outside the API: $(head -n 5 <<< "$stray" | tr '\n' ' ')"
! grep -qx g_param_spec_types <<< "$exported" || fail "exports g_param_spec_types"

smoke=$ROOT/work/smoke-$TARGET
"$CC" -O1 -o "$smoke" "$ROOT/extras/check/smoke.c" -I"$DIST/include" -I"$DIST/include/glib-2.0" \
  -L"$DIST/lib" -lvips-bundle -Wl,-rpath,"$DIST/lib"
"$smoke"

echo "$(du -h "$lib" | cut -f1), $(wc -l <<< "$exported") exported symbols, $glibc, needs $(tr '\n' ' ' <<< "$needed")"
