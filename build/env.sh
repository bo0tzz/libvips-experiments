# Sourced by the build tasks. Says where things go under work/, makes zig the toolchain for $TARGET, and has the
# few steps every recipe repeats.

ROOT=$MISE_PROJECT_ROOT
source "$ROOT/build/targets/$TARGET/env"

DOWNLOADS=$ROOT/work/dl
SRC=$ROOT/work/src/$TARGET
PREFIX=$ROOT/work/prefix/$TARGET
DIST=$ROOT/work/dist/$TARGET
JOBS=$(nproc)

export ZIG_TARGET
export CC=$ROOT/build/toolchain/cc
export CXX=$ROOT/build/toolchain/c++
export AR=$ROOT/build/toolchain/ar
export RANLIB=$ROOT/build/toolchain/ranlib
export CFLAGS="-ffunction-sections -fdata-sections"
export CXXFLAGS=$CFLAGS
export CPPFLAGS=-I$PREFIX/include
export LDFLAGS=-L$PREFIX/lib
export PKG_CONFIG=$ROOT/build/toolchain/pkg-config
export PKG_CONFIG_LIBDIR=$PREFIX/lib/pkgconfig
unset PKG_CONFIG_PATH

# Unpacks the source pinned in build/packages/<name>/source.json into a fresh directory, applies the patches that sit
# next to it, and changes into it. Downloads are kept in work/dl.
fetch() {
  local name=$1 pin=$ROOT/build/packages/$1/source.json cache submodule patch
  rm -rf "$SRC/$name"
  mkdir -p "$SRC/$name" "$DOWNLOADS"
  cd "$SRC/$name"

  if jq -e 'has("revision")' "$pin" > /dev/null; then
    cache=$DOWNLOADS/$name-$(jq -r .revision "$pin")
    if [ ! -d "$cache" ]; then
      rm -rf "$cache.partial"
      git init -q "$cache.partial"
      git -C "$cache.partial" remote add origin "https://github.com/$(jq -r .repository "$pin").git"
      git -C "$cache.partial" fetch -q --depth 1 origin "$(jq -r .revision "$pin")"
      git -C "$cache.partial" checkout -q FETCH_HEAD
      for submodule in $(jq -r '.submodules[]?' "$pin"); do
        git -C "$cache.partial" submodule update -q --init --depth 1 "$submodule"
      done
      mv "$cache.partial" "$cache"
    fi
    cp -a "$cache/." .
  else
    cache=$DOWNLOADS/$(basename "$(jq -r .url "$pin")")
    if [ ! -f "$cache" ]; then
      curl -fsSL --retry 3 -o "$cache.partial" "$(jq -r .url "$pin")"
      mv "$cache.partial" "$cache"
    fi
    echo "$(jq -r .sha256 "$pin")  $cache" | sha256sum -c --quiet
    tar xf "$cache" --strip-components=1
  fi

  for patch in "$ROOT/build/packages/$name"/*.patch; do
    [ ! -e "$patch" ] || patch -p1 < "$patch"
  done
}

meson_install() {
  meson setup _build --cross-file="$ROOT/build/targets/$TARGET/meson.ini" --prefix="$PREFIX" --libdir=lib \
    --default-library=static --buildtype=release -Db_staticpic=true "$@"
  meson install -C _build
}

cmake_install() {
  cmake -S . -B _build -G Ninja -DCMAKE_TOOLCHAIN_FILE="$ROOT/build/targets/$TARGET/toolchain.cmake" \
    -DCMAKE_FIND_ROOT_PATH="$PREFIX" -DCMAKE_INSTALL_PREFIX="$PREFIX" -DCMAKE_INSTALL_LIBDIR=lib \
    -DCMAKE_BUILD_TYPE=Release -DBUILD_SHARED_LIBS=OFF "$@"
  cmake --build _build -j "$JOBS"
  cmake --install _build
}

autotools_install() {
  CFLAGS="-O2 $CFLAGS" CXXFLAGS="-O2 $CXXFLAGS" ./configure --build="$(uname -m)-pc-linux-gnu" --host="$GNU_HOST" \
    --prefix="$PREFIX" --libdir="$PREFIX/lib" --enable-static --disable-shared --with-pic \
    --disable-dependency-tracking "$@"
  make -j "$JOBS"
  make install
}
