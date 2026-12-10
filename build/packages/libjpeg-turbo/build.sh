#!/usr/bin/env bash
set -euo pipefail
source build/env.sh

fetch libjpeg-turbo
cmake_install -DENABLE_SHARED=OFF -DWITH_TURBOJPEG=OFF -DWITH_TOOLS=OFF -DWITH_TESTS=OFF
