#!/usr/bin/env bash
#MISE sources=["packages/libexif/*", "tasks/*", "toolchain/*", "targets/**/*", "mise.*"]
#MISE outputs=["work/prefix/{{env.TARGET}}/lib/libexif.a"]
set -euo pipefail

mise run fetch packages/libexif/source.json "$SRC/libexif"
cd "$SRC/libexif"
mise run autotools-install --disable-nls --disable-docs
