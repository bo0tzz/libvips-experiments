#!/usr/bin/env bash
#MISE description="Unpack the source pinned in a source.json into a directory and apply the patches next to the pin"
#MISE dir="{{cwd}}"
#MISE output="interleave"
#USAGE arg "<pin>" help="A package's source.json"
#USAGE arg "<dir>" help="Where the source goes. Replaced if it exists"
set -euo pipefail

pin=$(realpath "$usage_pin")
downloads=$MISE_PROJECT_ROOT/work/dl
rm -rf "$usage_dir"
mkdir -p "$usage_dir" "$downloads"
cd "$usage_dir"

if jq -e 'has("revision")' "$pin" > /dev/null; then
  cache=$downloads/$(jq -r '"\(.name)-\(.revision)"' "$pin")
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

for patch in "$(dirname "$pin")"/*.patch; do
  [ ! -e "$patch" ] || patch -p1 < "$patch"
done
