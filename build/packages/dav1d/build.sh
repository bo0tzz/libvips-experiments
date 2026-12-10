#!/usr/bin/env bash
set -euo pipefail
source build/env.sh

fetch dav1d
meson_install -Denable_tools=false -Denable_tests=false -Denable_examples=false
