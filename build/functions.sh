# Sourced by the package build scripts: the steps they repeat. Their environment comes from mise.toml.

# Unpacks the source pinned in build/packages/<name>/source.json into a fresh directory, applies the patches that sit
# next to it, and changes into it. Downloads are kept in work/dl.
fetch() {
  local name=$1 package=$MISE_PROJECT_ROOT/build/packages/$1 downloads=$MISE_PROJECT_ROOT/work/dl
  local src=$MISE_PROJECT_ROOT/work/src/$TARGET/$1 pin cache submodule patch
  pin=$package/source.json
  rm -rf "$src"
  mkdir -p "$src" "$downloads"
  cd "$src"

  if jq -e 'has("revision")' "$pin" > /dev/null; then
    cache=$downloads/$name-$(jq -r .revision "$pin")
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
    cache=$downloads/$(basename "$(jq -r .url "$pin")")
    if [ ! -f "$cache" ]; then
      curl -fsSL --retry 3 -o "$cache.partial" "$(jq -r .url "$pin")"
      mv "$cache.partial" "$cache"
    fi
    echo "$(jq -r .sha256 "$pin")  $cache" | sha256sum -c --quiet
    tar xf "$cache" --strip-components=1
  fi

  for patch in "$package"/*.patch; do
    [ ! -e "$patch" ] || patch -p1 < "$patch"
  done
}

meson_install() {
  meson setup _build --cross-file="$MISE_PROJECT_ROOT/build/targets/$TARGET/meson.ini" --prefix="$PREFIX" \
    --libdir=lib --default-library=static --buildtype=release -Db_staticpic=true "$@"
  meson install -C _build
}

cmake_install() {
  cmake -S . -B _build -G Ninja -DCMAKE_TOOLCHAIN_FILE="$MISE_PROJECT_ROOT/build/targets/$TARGET/toolchain.cmake" \
    -DCMAKE_FIND_ROOT_PATH="$PREFIX" -DCMAKE_INSTALL_PREFIX="$PREFIX" -DCMAKE_INSTALL_LIBDIR=lib \
    -DCMAKE_BUILD_TYPE=Release -DBUILD_SHARED_LIBS=OFF "$@"
  cmake --build _build
  cmake --install _build
}

autotools_install() {
  CFLAGS="-O2 $CFLAGS" CXXFLAGS="-O2 $CXXFLAGS" ./configure --build="$(uname -m)-pc-linux-gnu" --host="$GNU_HOST" \
    --prefix="$PREFIX" --libdir="$PREFIX/lib" --enable-static --disable-shared --with-pic \
    --disable-dependency-tracking "$@"
  make -j "$(nproc)"
  make install
}
