#!/usr/bin/env bash
set -euo pipefail
source build/env.sh

fetch libde265
cmake_install -DENABLE_SDL=OFF -DENABLE_DECODER=OFF -DENABLE_ENCODER=OFF
