# Results: zig as the toolchain for Immich's static libvips stack

## Verdict: go, with caveats

From an x86-64 Linux host, with no container and only mise-managed tools, zig 0.17.1 (clang 22) built the whole list. That includes librsvg, the item expected to be hardest. Every library built as a static PIC archive for both `x86_64-linux-gnu.2.28` and `aarch64-linux-gnu.2.28`.
On both targets libvips links into a smoke test and into a Rust cdylib, and both need GLIBC_2.28 at most. On x86-64 they run on a real glibc 2.28 runtime (AlmaLinux 8 libraries from the manylinux_2_28 image). On aarch64 they run under qemu-user against the glibc 2.28 sysroot. In both cases the test loads and saves JPEG (jpegli), PNG, JXL, GIF and BMP (through ImageMagick), loads an SVG (through librsvg), and throws and catches a C++ exception.

The caveats are below. None of them blocks. Each one cost minutes, not hours.
1. **The final link decides the glibc baseline, not the compile.** rustc's default linker on a new host links against that host's glibc, and the result needs GLIBC_2.35. It fails to load on 2.28. The final link must target glibc 2.28: either gcc with `--sysroot=<glibc 2.28 sysroot>` or zig cc as the linker. Both work; details are in the linking section.
2. **A zig upgrade is also a clang upgrade.** zig 0.17's clang 22 dropped `evex512`. That broke highway 1.3.0's x86 dynamic dispatch, and highway 1.4.0 fixes it. SIMD C++ code (highway, jpegli, libjxl) is the part most likely to break on a zig bump.
3. **zig needs a few wrapper workarounds** (listed below). The `-E -c` one is a real zig bug.

## Per library and target

All rows were built with zig cc/c++ 0.17.1, `-fPIC -fno-sanitize=all`, static only. Times are wall-clock at `-j3`–`-j6` on a shared, contended node, so treat them as rough.

| library (version) | build system | x86_64 | aarch64 | workarounds / notes |
|---|---|---|---|---|
| zlib-ng 2.3.3 (compat) | CMake | ✅ ~5s | ✅ 5s | none |
| libffi 3.5.2 | autotools | ✅ ~25s | ✅ 17s | none |
| pcre2 10.47 | CMake | ✅ 8s | ✅ 10s | none |
| glib 2.86.3 | meson | ✅ 32s | ✅ 29s | none. For aarch64, meson's run checks go through the `exe_wrapper` (qemu-user + glibc 2.28 sysroot, both from conda via mise) |
| expat 2.7.3, libpng 1.6.53, libjpeg-turbo 3.1.3 | autotools/CMake | ✅ | ✅ | none. turbo's x86 SIMD uses conda nasm |
| highway **1.4.0** | CMake | ✅ 13s | ✅ 13s | **1.3.0 fails on x86-64**: clang 22 removed `evex512`, so highway's `#pragma clang attribute target(...)` is ignored and the AVX code doesn't compile. 1.4.0 handles clang ≥ 22 |
| brotli 1.2.0, lcms2 2.17 | CMake/meson | ✅ | ✅ | none |
| jpegli @031a007 + 3 Immich patches | CMake | ✅ 35s | ✅ 25s | jpegli only builds `libjpeg` as a shared library. Make a static `libjpeg.a` by merging `libjpegli-static.a` and the `jpegli-libjpeg-obj` wrapper objects (`zig ar -M` MRI script). Copy jpegli's `jconfig.h`/`jmorecfg.h` and add `-ljpegli_cms -lhwy -llcms2 -lc++` to `libjpeg.pc`. This confirms the earlier wasm note |
| libjxl 0.13.0 | CMake | ✅ 134s | ✅ 139s | **must pass `-DJPEGXL_ENABLE_FUZZERS=OFF`** (and DEVTOOLS=OFF). libjxl turns fuzzers on when the compiler accepts `-fsanitize=fuzzer-no-link`. zig's clang accepts it but ships no libFuzzer, so the link fails with `undefined symbol: main` |
| ImageMagick 7.1.2-21 | autotools/libtool | ✅ 78s | ✅ 138s | `--with-modules=no --disable-openmp --without-x --with-magick-plus-plus=no` plus most delegates off. **No `ac_cv_lib_jpeg_jpeg_read_header=yes` needed**, even cross: it's a link test, and it passes once `libjpeg.pc` carries the C++ runtime. Delegates: jpeg (jpegli), png, lcms, zlib |
| libvips 8.19.0-rc3 @3e7d54a + 4 Immich patches | meson | ✅ 36s | ✅ 62s | `-Dmodules=disabled`, with jpeg, png, zlib, lcms, jpeg-xl, magick, highway and rsvg enabled. **Use `pkg-config --static`** (a wrapper in the toolchain): meson doesn't pass it for static builds, so link checks silently fail (`png_set_chunk_malloc_max` came out NO) and libjxl→brotli failed to link. That is a static-build recipe issue, not a zig one |
| dav1d 1.5.2 | meson + nasm | ✅ 26s | ✅ 12s | none. x86 asm is assembled by conda nasm. The `.a` links into a `.so` with no TEXTREL |
| aom 3.13.1 | CMake + nasm | ✅ 126s | ✅ 110s | none (`-DCONFIG_PIC=1 -DENABLE_NASM=1`). No TEXTREL |
| freetype 2.14.1, fribidi 1.0.16, pixman 0.46.4, cairo 1.18.4, pango 1.57.1, libxml2 2.14.6 | meson | ✅ | ✅ | none |
| fontconfig 2.17.1 | meson | ✅ 8s | ✅ 10s | **zig bug**: `zig cc -E ... -c` compiles instead of preprocessing. gcc and `zig clang` both let `-E` win. meson's `cc.preprocess()` passes both flags. Workaround: the cc wrapper drops `-c` when `-E` is present. Needs conda `gperf` |
| harfbuzz 12.2.0 (C++) | meson | ✅ 82s | ✅ 94s | sharp's flags are for harfbuzz 15: drop `-Draster/-Dvector/-Dgpu...` for 12.x |
| librsvg 2.60.3 (Rust, cargo-c via meson) | meson + cargo-c 0.10.28 | ✅ 98s | ✅ 102s | Cross-compiles to aarch64 with no Rust linker setup, because the staticlib isn't linked by cargo. Needs libxml2 and `PKG_CONFIG_ALLOW_CROSS=1`. Remove `subdir('rsvg_convert')`: cairo is built without zlib, so it has no PDF surface, and rsvg-convert doesn't compile. Use `-Davif=disabled`. The `.a` is ~540 MB unstripped |

Rough total per target, serially: about 15 minutes of wall-clock on this node, plus about a minute the first time zig builds libc++/libunwind/compiler-rt into its cache. Not measured: a clean, uncontended run.

## glibc baseline proof

- `smoke/smoke-{x86_64,aarch64}` are linked by zig with everything static except glibc. `readelf -V` gives a highest version of **GLIBC_2.28** on both.
- Rust cdylib (`rustlink/`, calls the same smoke test):

| final linker | x86_64 max GLIBC | runs on glibc 2.28? | aarch64 |
|---|---|---|---|
| rustc default (host gcc against host glibc 2.41) | **2.35** (`pthread_*@2.34`, `hypot@2.35`, `log/exp/pow@2.29`, `stat64@2.33`) | ❌ `GLIBC_2.29 not found` | n/a (no host cross gcc) |
| host gcc + `--sysroot` (conda `sysroot_linux-64` 2.28) | 2.28 | ✅ AlmaLinux 8 ld.so/libc | ✅ with conda `gcc_impl_linux-aarch64` 14.3 as the linker + `--sysroot` 2.28, under qemu |
| zig cc as rustc linker (`-target …-gnu.2.28`) | 2.28 | ✅ | ✅ under qemu |

"Runs on glibc 2.28" for x86-64 means this: a zig-built `loader` (2.28 baseline) `dlopen`s the cdylib, started through the manylinux_2_28 image's own `ld-linux-x86-64.so.2 --library-path <image>/usr/lib64`. That is real AlmaLinux 8 glibc 2.28 and libgcc_s, though not in a container. I did not boot a real 2.28 system.

Debian's gcc with `--sysroot` alone still picked up host `libc.so`/`crti.o` through its multiarch paths. It also needed `-B$SR/usr/lib64 -L$SR/usr/lib64 -L$SR/lib64`. A self-contained cross gcc (conda's) doesn't have that problem.

## The linking question

zig compiles C++ against its own libc++ (`std::__1`), so the C++ parts (jpegli, highway, libjxl, harfbuzz, libvips' highway kernels, the probe) need libc++ and libc++abi at the final link.

**What the final link needs, verified by `nm` on the merged archive and a `-Wl,-z,defs` link:**
- zig's **`libc++.a` + `libc++abi.a`**. They can be bundled: `scripts/zigrt.sh` lifts them out of zig's cache by linking a probe with `-v`.
- **compiler-rt builtins**: `__extendhfsf2`, `__divti3`, `__cpu_model`/`__cpu_indicator_init`. libgcc ≥ 12 and Rust's `compiler_builtins` cover most of these. gcc 8's libgcc lacks `__extendhfsf2`. I bundled zig's `libcompiler_rt.a` to be safe. Archive members are only pulled in when undefined, so it doesn't clash.
- **an unwinder**: not bundled. libc++abi's `_Unwind_*` resolve to the system **libgcc_s**, which Rust's `*-linux-gnu` std links anyway. A C++ throw/catch inside the zig-built code works with AlmaLinux 8's libgcc_s. Bundling zig's libunwind as well would give two unwinders in one process, so I left it out.
- **from glibc**: `m pthread dl resolv`. `libresolv` is easy to miss: glib's `.pc` doesn't list it, and without it the cdylib links (undefined symbols are allowed in a `.so`) but fails `dlopen` on 2.28. `-Wl,-z,defs` catches that kind of mistake. Pass it. `-latomic` from glib's `.pc` turned out not to be needed.
- `stat`/`fstat`/`atexit` etc. are undefined in the archive. glibc 2.28's `libc_nonshared.a` provides them, and any 2.28 sysroot link pulls that in automatically.

**Result:** `scripts/bundle.sh` merges libvips, all ~40 static deps (including librsvg), libc++, libc++abi and compiler-rt into one `libvips-bundle.a` per target. rustc builds a cdylib from it plus `-lm -lpthread -ldl -lresolv`, with gcc + a glibc 2.28 sysroot as the linker and **no zig anywhere in the consumer's build**. The cdylib exports only the Rust `#[no_mangle]` symbol, so libc++ doesn't leak.

The bundle is ~840 MB unstripped. Most of that is librsvg (~540 MB) and debug and symbol info. The cdylib is 26–30 MB.

**Two Rust std copies:** librsvg is a Rust staticlib with its own copy of std, and the cdylib has another. With the same rustc (1.92) on both sides it linked with no duplicate-symbol errors and works. I did not test different rustc versions on the two sides.

## Fallback comparison (manylinux_2_28 + gcc)

**Not run.** This pod has no container runtime and no unprivileged user namespaces, and ptrace is blocked, so proot can't run either. I used the manylinux_2_28 image only as a glibc 2.28 runtime, unpacked with `crane export`.

Nothing failed in a way that needed it. Each zig-specific failure was traced directly:
- The `-E -c` bug: gcc and `zig clang` both behave correctly, `zig cc` doesn't.
- The highway/evex512 break: a clang-version issue, known upstream and fixed in highway 1.4.0.
- The libjxl fuzzer default: zig's clang accepts a flag it can't link.

The other failures (pkg-config `--static`, harfbuzz options, rsvg-convert without PDF) would hit gcc in manylinux too.

My rough sense of manylinux: it removes the zig-specific items (wrappers, `-E -c`, fuzzers, clang-bump exposure, libc++ bundling, because gcc uses libstdc++ and manylinux's devtoolset links it statically into the final link). It keeps the static recipe issues. It also needs a container per arch, and arm64 builds then run under emulation or on arm runners.

A container-free middle ground also works: conda-forge's `gcc_impl_linux-*` with `sysroot_linux-* = 2.28`, installed through mise. I used it only as the aarch64 linker, not to build the stack.

## Remaining risks / not verified

- **Not run**: a real arm64 machine (only qemu-user), a real glibc 2.28 OS boot, a different rustc on each side of the librsvg/cdylib link, a clean uncontended timing run, other zig versions (0.15 has clang 20 and would not hit the evex512 issue).
- **Not built**: libheif, libultrahdr, libraw, libde265, libwebp, libtiff, libspng, cgif, OpenJPEG, libexif, libgsf, libimagequant. They are all plain C or C++ with CMake or meson, so I expect them to behave like the rest, but that is inferred.
- **SIMD dispatch correctness under zig** isn't tested beyond the smoke round trips. In particular, the AVX3_ZEN4 and SVE2_128 settings in jpegli and libjxl are untested.
- **Size**: strip and/or `-ffunction-sections` + `--gc-sections` before shipping. librsvg dominates.
- **zig bumps** move clang. Pin zig, and re-test highway-based code on every bump.
- Fonts: librsvg and pango text rendering ran with no fontconfig configuration. Behaviour with real fonts isn't checked.
- Tooling notes: autoconf, automake, libtool and m4 come from conda but no step actually ran autoreconf. Host tools used: `make` and `perl` (ImageMagick and libffi configure), `/bin/sh`, `tar`, `curl`. Hosts needing grants: ziglang.org (mise's zig), conda.anaconda.org (conda backend), download.gnome.org, gitlab.freedesktop.org. GitHub release assets returned 504 for a while, so codeload `archive/` tarballs were used instead.
