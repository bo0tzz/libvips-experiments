#!/usr/bin/env bash
#MISE sources=["packages/pcre2/*", "tasks/*", "toolchain/*", "targets/**/*", "mise.*"]
#MISE outputs=["work/prefix/{{env.TARGET}}/lib/libpcre2-8.a"]
set -euo pipefail

mise run fetch packages/pcre2/source.json "$SRC/pcre2"
cd "$SRC/pcre2"
mise run cmake-install -DPCRE2_BUILD_PCRE2GREP=OFF -DPCRE2_BUILD_TESTS=OFF -DPCRE2_SUPPORT_JIT=ON
