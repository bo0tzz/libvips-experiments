#!/usr/bin/env bash
# Usage: run.sh <inner-toolchain> <outer-toolchain> <plain|localized>
# Builds inner (staticlib) and outer (cdylib linking inner), then loads outer from C and calls it.
set -u
. /workspace/work/env.sh
IN=$1; OUT=$2; MODE=$3
here=$(cd "$(dirname "$0")" && pwd)
T=$here/target-$IN-$OUT-$MODE; rm -rf "$T"; mkdir -p "$T"
cargo +$IN build -q --release --manifest-path "$here/inner/Cargo.toml" --target-dir "$T/inner" || exit 1
A=$T/inner/release/libinner.a
LIB=inner
if [ "$MODE" = localized ] || [ "$MODE" = renamed ]; then
  # Partial-link the whole archive into one object, then keep only the C entry point global.
  ld -r --whole-archive "$A" -o "$T/inner_all.o"
  if [ "$MODE" = renamed ]; then
    # The personality routine and its COMDAT pointer (DW.ref.*) match by name across both
    # runtimes, so the linker would merge them: give the inner copies their own names first.
    objcopy --redefine-sym rust_eh_personality=inner_rust_eh_personality \
      --redefine-sym DW.ref.rust_eh_personality=DW.ref.inner_rust_eh_personality "$T/inner_all.o"
  fi
  objcopy --keep-global-symbol=inner_render "$T/inner_all.o" "$T/inner_local.o"
  ar rcs "$T/libinner_local.a" "$T/inner_local.o"
  LIB=inner_local; A=$T/libinner_local.a
fi
echo "global defined symbols in the archive given to the cdylib: $(nm -g --defined-only "$A" 2>/dev/null | grep -c ' [TDBRVW] ')"
INNER_DIR=$(dirname "$A") INNER_LIB=$LIB cargo +$OUT build --release --manifest-path "$here/outer/Cargo.toml" --target-dir "$T/outer" > "$T/link.log" 2>&1
status=$?
if [ $status -ne 0 ]; then
  echo "LINK FAILED"; grep -E "multiple definition|duplicate symbol|error:" "$T/link.log" | sed 's/^ *//' | sort | uniq -c | sort -rn | head -8
  echo "(distinct multiply-defined symbols: $(grep -o 'multiple definition of `[^'"'"']*' "$T/link.log" | sort -u | wc -l))"
  exit 0
fi
cc -o "$T/main" "$here/main.c" -ldl
"$T/main" "$T/outer/release/libouter.so" 2>&1 | grep -v "panicked at\|note: run with"
