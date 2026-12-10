#!/usr/bin/env bash
#MISE description="Configure, build and install the CMake project in the current directory into the prefix"
#MISE dir="{{cwd}}"
#MISE output="interleave"
set -euo pipefail

cmake -S . -B _build -G Ninja -DCMAKE_TOOLCHAIN_FILE="$MISE_PROJECT_ROOT/targets/$TARGET/toolchain.cmake" \
  -DCMAKE_FIND_ROOT_PATH="$PREFIX" -DCMAKE_INSTALL_PREFIX="$PREFIX" -DCMAKE_INSTALL_LIBDIR=lib \
  -DCMAKE_BUILD_TYPE=Release -DBUILD_SHARED_LIBS=OFF "$@"
cmake --build _build
cmake --install _build
