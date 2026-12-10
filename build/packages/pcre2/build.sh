#!/usr/bin/env bash
#MISE sources=["build/packages/pcre2/*", "build/env.sh", "build/toolchain/*", "build/targets/**/*", "mise.lock"]
#MISE outputs=["work/prefix/{{env.TARGET}}/lib/libpcre2-8.a"]
set -euo pipefail
source build/env.sh

fetch pcre2
cmake_install -DPCRE2_BUILD_PCRE2GREP=OFF -DPCRE2_BUILD_TESTS=OFF -DPCRE2_SUPPORT_JIT=ON
