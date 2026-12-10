#!/usr/bin/env bash
#MISE sources=["packages/libffi/*", "tasks/*", "toolchain/*", "targets/**/*", "mise.*"]
#MISE outputs=["work/prefix/{{env.TARGET}}/lib/libffi.a"]
set -euo pipefail

mise run fetch packages/libffi/source.json "$SRC/libffi"
cd "$SRC/libffi"
mise run autotools-install --disable-docs --disable-multi-os-directory --disable-exec-static-tramp
