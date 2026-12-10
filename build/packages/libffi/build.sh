#!/usr/bin/env bash
set -euo pipefail
source build/env.sh

fetch libffi
autotools_install --disable-docs --disable-multi-os-directory --disable-exec-static-tramp
