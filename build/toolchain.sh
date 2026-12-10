#!/usr/bin/env bash
# Writes the compiler wrappers and the meson and CMake toolchain files for a target.
set -euo pipefail
source "$(dirname "$0")/env.sh" "$@"

mkdir -p "$TC/bin" "$PREFIX/lib/pkgconfig"
ZIG=$(command -v zig)
PKG_CONFIG_BIN=$(command -v pkg-config)

# -fno-sanitize=all: zig cc turns on UBSan traps unless the build is optimised.
for tool in cc c++; do
  cat > "$TC/bin/$tool" <<EOF
#!/bin/sh
# zig cc compiles when given both -E and -c, which meson's preprocess check passes; gcc and clang preprocess.
case " \$* " in *" -E "*)
  for a in "\$@"; do shift; [ "\$a" = "-c" ] || set -- "\$@" "\$a"; done ;;
esac
exec "$ZIG" $tool -target $ZIG_TARGET -fPIC -fno-sanitize=all "\$@"
EOF
done
for tool in ar ranlib objcopy; do
  printf '#!/bin/sh\nexec "%s" %s "$@"\n' "$ZIG" "$tool" > "$TC/bin/$tool"
done
# Everything in the prefix is a static archive, so every lookup needs the private dependencies too.
# meson only asks for them when the dependency is declared static.
printf '#!/bin/sh\nexec "%s" --static "$@"\n' "$PKG_CONFIG_BIN" > "$TC/bin/pkg-config"
chmod +x "$TC/bin"/*

cat > "$TC/meson.ini" <<EOF
[binaries]
c = '$TC/bin/cc'
cpp = '$TC/bin/c++'
ar = '$TC/bin/ar'
ranlib = '$TC/bin/ranlib'
pkg-config = '$TC/bin/pkg-config'

[built-in options]
c_args = ['-ffunction-sections', '-fdata-sections']
cpp_args = ['-ffunction-sections', '-fdata-sections']
pkg_config_path = ''

[properties]
pkg_config_libdir = '$PREFIX/lib/pkgconfig'

[host_machine]
system = 'linux'
cpu_family = '$CPU'
cpu = '$CPU'
endian = 'little'
EOF

cat > "$TC/toolchain.cmake" <<EOF
set(CMAKE_SYSTEM_NAME Linux)
set(CMAKE_SYSTEM_PROCESSOR $CPU)
set(CMAKE_C_COMPILER $TC/bin/cc)
set(CMAKE_CXX_COMPILER $TC/bin/c++)
set(CMAKE_AR $TC/bin/ar)
set(CMAKE_RANLIB $TC/bin/ranlib)
set(CMAKE_FIND_ROOT_PATH $PREFIX)
set(CMAKE_FIND_ROOT_PATH_MODE_PROGRAM NEVER)
set(CMAKE_FIND_ROOT_PATH_MODE_LIBRARY ONLY)
set(CMAKE_FIND_ROOT_PATH_MODE_INCLUDE ONLY)
set(CMAKE_FIND_ROOT_PATH_MODE_PACKAGE ONLY)
set(CMAKE_POSITION_INDEPENDENT_CODE ON)
EOF

cat > "$TC/env.sh" <<EOF
export CC=$TC/bin/cc CXX=$TC/bin/c++ AR=$TC/bin/ar RANLIB=$TC/bin/ranlib
export CFLAGS="-ffunction-sections -fdata-sections" CXXFLAGS="-ffunction-sections -fdata-sections"
export CPPFLAGS="-I$PREFIX/include" LDFLAGS="-L$PREFIX/lib"
export PKG_CONFIG=$TC/bin/pkg-config PKG_CONFIG_LIBDIR=$PREFIX/lib/pkgconfig PKG_CONFIG_PATH=
EOF
