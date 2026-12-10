#!/usr/bin/env bash
# build smoke exe + libsmoke.a (smoke.c + cxxprobe.cc) for an arch
set -euo pipefail; A=$1; ROOT=/workspace/work; source $ROOT/tc/$A/env.sh; cd $ROOT/smoke
CF=$(pkg-config --cflags vips)
$CC -O2 ${SMOKE_CFLAGS:-} -DSMOKE_LIB -c smoke.c $CF -o smoke-$A.o
$CXX -O2 -c cxxprobe.cc -o cxxprobe-$A.o
rm -f $PREFIX/lib/libsmoke.a; $AR rcs $PREFIX/lib/libsmoke.a smoke-$A.o cxxprobe-$A.o
$CC -O2 ${SMOKE_CFLAGS:-} smoke.c cxxprobe-$A.o $CF $(pkg-config --static --libs vips) ${SMOKE_LIBS:-} -lc++ -o smoke-$A
echo "built smoke-$A; max $(readelf -V smoke-$A | grep -o 'GLIBC_[0-9.]*' | sort -uV | tail -1)"
