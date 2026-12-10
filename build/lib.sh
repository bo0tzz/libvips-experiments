# Helpers for the recipes in sources/. Sourced by build.sh.

# Unpacks a pinned source into $SRC/<name>, applies sources/<name>-patches/*.patch, and changes into it.
fetch() {
  local name=$1 json=$ROOT/sources/$1.json dir=$SRC/$1 cache
  rm -rf "$dir"
  mkdir -p "$dir" "$DL"
  if [ "$(jq -r 'has("revision")' "$json")" = true ]; then
    local repository revision submodule
    repository=$(jq -r .repository "$json")
    revision=$(jq -r .revision "$json")
    cache=$DL/$name-$revision
    if [ ! -d "$cache" ]; then
      rm -rf "$cache.tmp"
      git init -q "$cache.tmp"
      git -C "$cache.tmp" remote add origin "https://github.com/$repository.git"
      git -C "$cache.tmp" fetch -q --depth 1 origin "$revision"
      git -C "$cache.tmp" checkout -q FETCH_HEAD
      for submodule in $(jq -r '.submodules // [] | .[]' "$json"); do
        git -C "$cache.tmp" submodule update -q --init --depth 1 "$submodule"
      done
      mv "$cache.tmp" "$cache"
    fi
    cp -a "$cache/." "$dir"
  else
    local url sha256
    url=$(jq -r .url "$json")
    sha256=$(jq -r .sha256 "$json")
    cache=$DL/${url##*/}
    [ -f "$cache" ] || curl -fsSL --retry 3 -o "$cache" "$url"
    echo "$sha256  $cache" | sha256sum -c --quiet
    tar xf "$cache" -C "$dir" --strip-components=1
  fi
  cd "$dir"
  local patch
  for patch in "$ROOT/sources/$name-patches"/*.patch; do
    [ -e "$patch" ] || continue
    patch -p1 < "$patch"
  done
}

meson_install() {
  meson setup _build --cross-file="$TC/meson.ini" --prefix="$PREFIX" --libdir=lib --default-library=static \
    --buildtype=release -Db_staticpic=true "$@"
  meson install -C _build
}

cmake_install() {
  cmake -S . -B _build -G Ninja -DCMAKE_TOOLCHAIN_FILE="$TC/toolchain.cmake" -DCMAKE_INSTALL_PREFIX="$PREFIX" \
    -DCMAKE_INSTALL_LIBDIR=lib -DCMAKE_BUILD_TYPE=Release -DBUILD_SHARED_LIBS=OFF "$@"
  cmake --build _build -j "$JOBS"
  cmake --install _build
}

autotools_install() {
  CFLAGS="-O2 $CFLAGS" CXXFLAGS="-O2 $CXXFLAGS" ./configure --build="$(uname -m)-pc-linux-gnu" --host="$CPU-linux-gnu" \
    --prefix="$PREFIX" --libdir="$PREFIX/lib" --enable-static --disable-shared --with-pic \
    --disable-dependency-tracking "$@"
  make -j "$JOBS"
  make install
}
