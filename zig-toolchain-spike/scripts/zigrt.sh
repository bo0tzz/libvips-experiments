#!/usr/bin/env bash
# Extract zig's runtime archives (libc++, libc++abi, libunwind, compiler-rt) for a target into out/<arch>/lib/zigrt,
# so a consumer linking with a non-zig linker gets them without zig.
set -euo pipefail
A=$1; ROOT=/workspace/work; source $ROOT/tc/$A/env.sh
D=$PREFIX/lib/zigrt; mkdir -p $D; cd /workspace/tmp
printf '#include <string>\n#include <stdexcept>\nextern "C" int zigrt_probe(int n){ try { if(n) throw std::runtime_error("x"); } catch(...) {return 1;} return std::to_string(n).size(); }\n' > zigrt-probe.cc
$CXX -O2 -shared zigrt-probe.cc -o zigrt-probe-$A.so -v 2>&1 | tr ' ' '\n' | grep -E '/lib(c\+\+|c\+\+abi|unwind|compiler_rt|ubsan_rt)\.a$' | sort -u | while read f; do cp -v "$f" $D/; done
