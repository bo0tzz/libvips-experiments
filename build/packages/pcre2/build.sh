#!/usr/bin/env bash
#MISE sources=["packages/pcre2/*", "*.sh", "toolchain/*", "targets/**/*", "mise.*"]
#MISE outputs=["work/prefix/{{env.TARGET}}/lib/libpcre2-8.a"]
set -euo pipefail
source functions.sh

fetch pcre2
cmake_install -DPCRE2_BUILD_PCRE2GREP=OFF -DPCRE2_BUILD_TESTS=OFF -DPCRE2_SUPPORT_JIT=ON
