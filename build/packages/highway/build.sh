#!/usr/bin/env bash
set -euo pipefail
source build/env.sh

fetch highway
cmake_install -DBUILD_TESTING=OFF -DHWY_ENABLE_TESTS=OFF -DHWY_ENABLE_EXAMPLES=OFF -DHWY_ENABLE_CONTRIB=OFF
