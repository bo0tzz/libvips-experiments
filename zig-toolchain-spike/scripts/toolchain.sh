#!/usr/bin/env bash
# Generate per-target wrapper scripts, meson cross file and CMake toolchain file.
# usage: toolchain.sh <arch>   (x86_64 | aarch64)
set -euo pipefail
ARCH=$1
ROOT=/workspace/work
T=$ARCH-linux-gnu.2.28
TC=$ROOT/tc/$ARCH
P=$ROOT/out/$ARCH
mkdir -p $TC/bin $P
ZIG=$(mise -C $ROOT which zig)
# -fno-sanitize=all: zig cc enables UBSan trapping by default for non-release builds.
# -fPIC everywhere so archives can go into a cdylib.
for tool in cc c++; do
cat > $TC/bin/$tool <<W
#!/bin/sh
# zig cc bug: with both -E and -c it compiles instead of preprocessing (meson cc.preprocess passes both); drop -c
case " \$* " in *" -E "*)
  for a in "\$@"; do shift; [ "\$a" = "-c" ] || set -- "\$@" "\$a"; done ;;
esac
exec $ZIG $tool -target $T -fPIC -fno-sanitize=all "\$@"
W
done
for tool in ar ranlib objcopy strip; do
cat > $TC/bin/$tool <<W
#!/bin/sh
exec $ZIG $tool "\$@"
W
done
# static-only prefix: always resolve Requires.private/Libs.private (meson only asks for --static with static: true)
cat > $TC/bin/pkg-config <<W
#!/bin/sh
exec $(mise -C $ROOT which pkg-config) --static "\$@"
W
cat > $TC/bin/ld <<W
#!/bin/sh
exec $ZIG ld.lld "\$@"
W
chmod +x $TC/bin/*

case $ARCH in x86_64) CPU=x86_64;; aarch64) CPU=aarch64;; esac
SYSROOT_A64=$(mise -C $ROOT where conda:sysroot_linux-aarch64)/aarch64-conda-linux-gnu/sysroot
QEMU=$(mise -C $ROOT which qemu-aarch64)
if [ $ARCH = aarch64 ]; then EXEW="exe_wrapper = ['$QEMU', '-L', '$SYSROOT_A64']"; else EXEW=""; fi

cat > $TC/meson-cross.ini <<M
[binaries]
c = '$TC/bin/cc'
cpp = '$TC/bin/c++'
ar = '$TC/bin/ar'
ranlib = '$TC/bin/ranlib'
strip = '$TC/bin/strip'
pkg-config = '$TC/bin/pkg-config'
$EXEW

[built-in options]
c_args = ['-O2']
cpp_args = ['-O2']
pkg_config_path = ''

[properties]
pkg_config_libdir = '$P/lib/pkgconfig'

[host_machine]
system = 'linux'
cpu_family = '$CPU'
cpu = '$CPU'
endian = 'little'
M

cat > $TC/toolchain.cmake <<C
set(CMAKE_SYSTEM_NAME Linux)
set(CMAKE_SYSTEM_PROCESSOR $CPU)
set(CMAKE_C_COMPILER $TC/bin/cc)
set(CMAKE_CXX_COMPILER $TC/bin/c++)
set(CMAKE_AR $TC/bin/ar)
set(CMAKE_RANLIB $TC/bin/ranlib)
set(CMAKE_FIND_ROOT_PATH $P)
set(CMAKE_FIND_ROOT_PATH_MODE_PROGRAM NEVER)
set(CMAKE_FIND_ROOT_PATH_MODE_LIBRARY ONLY)
set(CMAKE_FIND_ROOT_PATH_MODE_INCLUDE ONLY)
set(CMAKE_FIND_ROOT_PATH_MODE_PACKAGE ONLY)
set(CMAKE_POSITION_INDEPENDENT_CODE ON)
C
if [ $ARCH = aarch64 ]; then echo "set(CMAKE_CROSSCOMPILING_EMULATOR $QEMU -L $SYSROOT_A64)" >> $TC/toolchain.cmake; fi

cat > $TC/env.sh <<E
export ARCH=$ARCH TARGET=$T PREFIX=$P TC=$TC
export CC=$TC/bin/cc CXX=$TC/bin/c++ AR=$TC/bin/ar RANLIB=$TC/bin/ranlib STRIP=$TC/bin/strip
export CFLAGS="-O2" CXXFLAGS="-O2" CPPFLAGS="-I$P/include" LDFLAGS="-L$P/lib"
export PKG_CONFIG_LIBDIR=$P/lib/pkgconfig PKG_CONFIG_PATH=
export PKG_CONFIG_ALLOW_CROSS=1
export CHOST=$ARCH-linux-gnu PKG_CONFIG=$TC/bin/pkg-config
E
echo "toolchain for $T in $TC"
