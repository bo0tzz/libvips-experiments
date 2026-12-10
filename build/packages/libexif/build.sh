#!/usr/bin/env bash
set -euo pipefail
source build/env.sh

fetch libexif
autotools_install --disable-nls --disable-docs
