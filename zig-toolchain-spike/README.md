# Spike: zig (via mise) as the toolchain for Immich's static libvips stack

Throwaway spike, 2026-12-10. Everything was run in a sloppod pod on x86-64. There was no container, no system packages and no root.
`RESULTS.md` has the verdict and the tables. This file says how to drive the scripts.

Parked from sloppod session 5208ca69. The scripts hard-code `ROOT=/workspace/work`, so change that before running them elsewhere.
Not included: the downloaded tarballs (`dl/`), the build trees, `out/`, and the `tc/` wrappers, which `toolchain.sh` regenerates.
`logs/<arch>/<lib>.log` holds the last build of each library. `logs/run-*.txt` holds every OK/FAIL line in order, including the failures described in RESULTS.md.

## Layout

| path | what |
|---|---|
| `mise.toml` | every tool used, pinned (zig, cmake, meson, ninja, rust, cargo-c, conda nasm/pkg-config/gperf/autotools, qemu-user, glibc-2.28 sysroots) |
| `scripts/toolchain.sh <arch>` | writes `tc/<arch>/`: cc/c++/ar/ranlib/pkg-config wrappers around zig, a meson cross file, a CMake toolchain file, `env.sh` |
| `scripts/build.sh <arch> <lib>...` | one `b_<lib>` function per library, installs into `out/<arch>`, log in `logs/<arch>/<lib>.log` |
| `scripts/run.sh <arch> <lib>...` | runs a snapshot of build.sh (safe to edit build.sh while a build runs), appends to `logs/run-<arch>.txt` |
| `scripts/zigrt.sh <arch>` | copies zig's `libc++.a`, `libc++abi.a`, `libunwind.a`, `libcompiler_rt.a` for the target into `out/<arch>/lib/zigrt` |
| `scripts/bundle.sh <arch>` | merges libvips + every static dep + zig's libc++/libc++abi/compiler-rt into `out/<arch>/bundle/libvips-bundle.a` |
| `scripts/smoke.sh <arch>` | builds `smoke/smoke-<arch>` (exe) and `out/<arch>/lib/libsmoke.a` (for the Rust test) |
| `scripts/rustlink.sh <arch> host\|sysroot\|zig` | builds the Rust cdylib in `rustlink/` that calls the smoke test, with different final linkers, and prints NEEDED + max GLIBC |
| `smoke/` | `smoke.c` (vips init + JPEG/PNG round trip, plus JXL/GIF/BMP-via-magick with `-DSMOKE_FULL`), `cxxprobe.cc` (C++ throw/catch), `loader.c` (dlopen the cdylib) |

## Build order used

```
for a in x86_64 aarch64; do
  ./scripts/toolchain.sh $a
  J=4 ./scripts/run.sh $a zlib ffi pcre2 glib expat png jpegturbo \
      highway brotli lcms2 jpegli jxl magick dav1d aom
  VIPS_EXTRA="-Djpeg-xl=enabled -Dlcms=enabled -Dmagick=enabled -Dhighway=enabled" ./scripts/run.sh $a vips
  J=3 ./scripts/run.sh $a freetype fontconfig harfbuzz pixman cairo fribidi pango xml2 rsvg
  ./scripts/zigrt.sh $a; ./scripts/bundle.sh $a
  SMOKE_CFLAGS=-DSMOKE_FULL ./scripts/smoke.sh $a
done
```
(`jpegturbo` is only there to start with. jpegli later overwrites `libjpeg.a` with a merged static archive.)

Keep `J` at 6 or below. The pod has a 4 GiB memory limit, and highway, jpegli and libjxl at -j20 got the whole container OOM-killed.

## Running the tests

```
./smoke/smoke-x86_64
qemu-aarch64 -L $(mise where conda:sysroot_linux-aarch64)/aarch64-conda-linux-gnu/sysroot ./smoke/smoke-aarch64
# real glibc 2.28 runtime for x86-64: the manylinux_2_28 image unpacked with crane (not run as a container)
R=/workspace/tmp/ml/rootfs/usr/lib64; $R/ld-linux-x86-64.so.2 --library-path $R ./smoke/loader-x86_64-228 <cdylib>
```
