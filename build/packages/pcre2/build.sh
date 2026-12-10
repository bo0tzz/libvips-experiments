#!/usr/bin/env bash
set -euo pipefail
source build/env.sh

fetch pcre2
cmake_install -DPCRE2_BUILD_PCRE2GREP=OFF -DPCRE2_BUILD_TESTS=OFF -DPCRE2_SUPPORT_JIT=ON
