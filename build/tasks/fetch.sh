#!/usr/bin/env bash
#MISE description="Unpack the source pinned in a source.json into a directory and apply the patches next to the pin"
#MISE dir="{{cwd}}"
#MISE output="interleave"
#USAGE arg "<pin>" help="A package's source.json"
#USAGE arg "<dir>" help="Where the source goes. Replaced if it exists"
set -euo pipefail

pin=$(realpath "$usage_pin")
rm -rf "$usage_dir"
mkdir -p "$usage_dir"
cd "$usage_dir"

if jq -e 'has("revision")' "$pin" > /dev/null; then
  git init -q
  git remote add origin "https://github.com/$(jq -r .repository "$pin").git"
  git fetch -q --depth 1 origin "$(jq -r .revision "$pin")"
  git checkout -q FETCH_HEAD
  for submodule in $(jq -r '.submodules[]?' "$pin"); do
    git submodule update -q --init --depth 1 "$submodule"
  done
else
  curl -fsSL --retry 3 -o source.tar "$(jq -r .url "$pin")"
  echo "$(jq -r .sha256 "$pin")  source.tar" | sha256sum -c --quiet
  tar xf source.tar --strip-components=1
  rm source.tar
fi

for patch in "$(dirname "$pin")"/*.patch; do
  [ ! -e "$patch" ] || patch -p1 < "$patch"
done
