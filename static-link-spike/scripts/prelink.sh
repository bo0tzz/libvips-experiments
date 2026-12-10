#!/usr/bin/env bash
# Prelinks a static bundle prefix into one relocatable object with only vips_* and g_* global.
# Usage: prelink.sh <bundle prefix> <output prefix>
set -euo pipefail
IN=$1 OUT=$2
mkdir -p $OUT/lib/pkgconfig $OUT/include
cp -a $IN/include/. $OUT/include/
cp -a $IN/lib/glib-2.0 $OUT/lib/ 2>/dev/null || true
# libpng.a is a copy of libpng16.a; pcre2-posix, girepository and gthread are not used by libvips.
ARCHIVES=$(ls $IN/lib/*.a | grep -vE '/lib(png|pcre2-posix|girepository-2.0|gthread-2.0)\.a$')
ld -r -o $OUT/lib/vips-bundle.o --whole-archive $ARCHIVES --no-whole-archive
# A second Rust std brings its own personality routine and its COMDAT group (DW.ref.*): rename both,
# or the final link keeps the host copy of the group and drops the one the bundle's .eh_frame points to.
objcopy --redefine-sym rust_eh_personality=vips_bundle_rust_eh_personality --redefine-sym DW.ref.rust_eh_personality=DW.ref.vips_bundle_rust_eh_personality $OUT/lib/vips-bundle.o
printf 'vips_*\ng_*\n!vips_bundle_*\n' > $OUT/keep.txt
objcopy --wildcard --keep-global-symbols=$OUT/keep.txt $OUT/lib/vips-bundle.o
ar rcs $OUT/lib/libvips-bundle.a $OUT/lib/vips-bundle.o
rm $OUT/lib/vips-bundle.o
cat > $OUT/lib/pkgconfig/vips.pc <<PC
prefix=$OUT
libdir=\${prefix}/lib
includedir=\${prefix}/include
Name: vips
Description: libvips and all its dependencies, prelinked; only vips_* and g_* are global
Version: 8.19.0
Libs: -L\${libdir} -lvips-bundle
Libs.private: -lstdc++ -lgcc_s -lutil -lrt -lpthread -lm -ldl -lc -latomic
Cflags: -I\${includedir} -I\${includedir}/glib-2.0 -I\${libdir}/glib-2.0/include
PC
echo "global defined: $(nm -g --defined-only $OUT/lib/libvips-bundle.a | grep -cE ' [A-Z] ')"
nm -g --defined-only $OUT/lib/libvips-bundle.a | awk 'NF==3{print $3}' | grep -vE '^(vips_|g_)' | head -5
