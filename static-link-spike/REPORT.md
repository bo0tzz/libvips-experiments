# Spike: can Immich's Rust native core link libvips statically?

Run on 2026-12-10 against immich-app/immich `40c93c2`, Linux x86-64 (Debian trixie, gcc 14.2, glibc 2.41),
rustc 1.99.1, Node 26.15.

## Verdict

**Viable, with caveats.** With no code changes, `native_core` and the Node addon link a static libvips from a
local prefix. `cargo test` passes everything the small build's loaders can serve, and Node loads the addon and
decodes, resizes and encodes a JPEG. The `.node` file needs no libvips or glib at runtime and exports only
`napi_register_module_v1`.

The caveats are about how the bundle is packaged:

- A Rust static library in the bundle (librsvg) and real dav1d (next to rav1d) both break the link unless the
  bundle is prelinked into one object with only `vips_*` and `g_*` global, with the bundled Rust
  `rust_eh_personality` renamed.
- rs-vips crashes when it calls an operation the bundle left out. It needs a two-line NULL check
  (`patches/rs-vips-null-operation.patch`).

There is no reason to fall back to a shared library shipped next to the addon.

## How the link flags reach rustc

The cheapest route works. The bundle's `.pc` files plus `PKG_CONFIG_ALL_STATIC=1` (or `VIPS_STATIC=1`, which
the pkg-config crate reads the same way for this one probe) make the rs-vips fork's `pkg_config::probe_library("vips")`
emit `rustc-link-lib=static=…` for every archive. No build script of our own was needed, the fork never reaches
its bare `-lvips -lglib-2.0 -lgobject-2.0` fallback, and the fork needs no new switch. A prelinked bundle (one
`libvips-bundle.a` behind one `vips.pc`) goes through the same probe.

Found along the way:

- `native/crates/native_core/build.rs` is dead code: it returns unless `CARGO_FEATURE_IMAGE` is set, and
  `native_core` has no `image` feature. Delete it.
- The committed `.miserc.toml` sets `env = ["dev"]`, so every mise command in a checkout loads
  `native/mise.dev.toml` (conda libvips, `PKG_CONFIG_PATH`, rpath `RUSTFLAGS`). The first static attempt
  silently linked conda's libvips because of this. The switch has to remove those entries.
- The pkg-config crate only links an archive as `static` when its directory is outside a system root (`/usr`
  on Linux, `is_static_available` in pkg-config 0.3.34). The bundle has to be unpacked outside `/usr`, e.g.
  under `/opt`. *Read in the crate's code, not tested.*
- rustc copies the static archives into the `rs_vips` rlib (`+bundle`). The rlib grows from 19 MB to 35–39 MB.

## Bundle contents and link line (the minimum set built here)

Built with `scripts/build-prefix.sh`, PIC, flags after lovell/sharp-libvips `build/posix.sh`:

| Library | Version | Notes |
|---|---|---|
| zlib-ng | 2.3.3 | `ZLIB_COMPAT` |
| libffi | 3.5.2 | |
| pcre2 | 10.46 | glib's GRegex kept (sharp patches it out) |
| glib | 2.86.3 | `-Dglib_checks=false -Dglib_assert=false`, like sharp-libvips |
| expat | 2.7.3 | libvips 8.19 requires it |
| libjpeg-turbo | 3.1.2 | |
| libpng | 1.6.50 | |
| libwebp | 1.6.0 | with mux and demux |
| lcms2 | 2.17 | |
| highway | 1.3.0 | puts C++ inside libvips |
| libvips | 8.19.0 | `-Dmodules=disabled -Dcplusplus=false -Dauto_features=disabled`, only the formats above |

Archives: `libvips libgio-2.0 libgmodule-2.0 libgobject-2.0 libglib-2.0 libpcre2-8 libffi libexpat libz libjpeg
libpng16 libwebp libwebpmux libwebpdemux libsharpyuv liblcms2 libhwy`.

Link line, as `pkg-config --static --libs vips` gives it:

```
-lvips -lgio-2.0 -lgmodule-2.0 -lgobject-2.0 -lglib-2.0 -lpcre2-8 -lffi -lexpat -lz -ljpeg -lpng16 \
-lwebpmux -lwebpdemux -lwebp -lsharpyuv -llcms2 -lhwy -latomic -lm -pthread
```

System libraries the bundle's `.pc` must declare: `-lstdc++ -lgcc_s -lm -lpthread -ldl -lrt -lutil -lc -latomic`.
The final addon's `NEEDED` entries were only `libm`, `libgcc_s`, `libc` and `ld-linux`.

`vips.pc` does **not** declare `-lstdc++`. The link worked only because the one highway object libvips pulls in
(`targets.cc.o`) needs nothing from libstdc++. The other highway objects need `operator new` and `__cxa_*`, and
so will libjxl, libheif, libultrahdr and libraw. The bundle must declare it (or link libstdc++ statically into
the prelinked object).

## Tests

Dynamic baseline (conda libvips 8.19.0): **69 passed, 0 failed.**

Static: **50 passed, 19 failed.** Every failure is a library left out of the small build:

| Missing | Tests |
|---|---|
| libraw (`dcrawload`) | `raw::tests::develops_a_dng_as_libraw_does`, `raw::tests::derives_the_same_adjustments_at_every_size`, `develops_camera_raw_as_hdr`, `keeps_camera_raw_upright_at_any_size` |
| libheif | `keeps_the_colours_of_sdr_images`, `keeps_the_light_of_hdr_images`, `keeps_hdr_for_the_formats_that_carry_it` |
| libjxl (`jxlsave`) | `writes_each_format_with_its_profile_alone` |
| libultrahdr | `carries_the_light_of_hdr_images_in_a_gain_map`, `keeps_the_light_of_ultra_hdr_images`, and in `tests/image.rs`: `a_gain_map_follows_the_orientation_of_its_file`, `a_gain_map_carries_no_metadata`, `a_gain_map_covers_every_gain`, `a_gain_map_follows_its_image`, `a_gain_map_is_made_anew_in_either_primaries`, `a_flat_image_gets_the_coarsest_map`, `jpeg_carries_hdr_as_a_gain_map`, `jpeg_xl_declares_the_peak_of_its_image`, `outputs_share_the_peak_of_their_image` |

The `gainmap-*` fields are set only in libvips' `uhdrload.c`, `uhdrsave.c` and the uhdr branch of `jpegsave.c`.

**One real bug.** The first static run segfaulted in two of those tests. rs-vips `call_option_string` does not
check `vips_operation_new` for NULL. With glib built `-Dglib_checks=false` there is no `g_return_if_fail` left to
catch it. The NULL check in `patches/rs-vips-null-operation.patch` turns both crashes into errors. The fork needs
it before Immich ships any bundle that leaves out a loader.

Node: `scripts/node/smoke.mjs` decodes a JPEG from a path and from a buffer, resizes it, and encodes JPEG and
WebP. It passes with the dynamic, static and prelinked addons.

## Symbol hygiene

- Static and prelinked addons: `nm -D --defined-only` gives one symbol, `napi_register_module_v1`.
  rustc's export list for the cdylib already hides the C libraries.
- `readelf -d`: no libvips, glib or libstdc++ entries.

**rav1d against real dav1d.** rav1d defines the same C names as dav1d: its API (`dav1d_open`,
`dav1d_send_data`, `dav1d_version`, …) is `#[no_mangle]`, so are its tables (`dav1d_sgr_x_by_x`, …), and its x86
assembly is built with `private_prefix=dav1d`. The server addon does not link rav1d today (only
`native_core_ffi` turns on `codecs/avif`). But `cargo test --workspace` unifies features, so the `native_core`
test binaries link the rav1d rlib together with libvips. Tested with dav1d 1.5.1 static in the bundle and a C
function in `libvips.a` calling `dav1d_version()`, the way libheif would:

- Plain archives: the link fails with duplicate `dav1d_*` symbols (API and tables).
- Prelinked bundle: it links, rav1d decodes an AVIF, and the bundle's C code reaches the real dav1d
  (`"1.5.1"`, not rav1d's `"966d63c1"`).

## Rust static library in the bundle (librsvg stand-in)

Stand-in: `rsvg-stub/`, a `staticlib` crate (release, LTO, one codegen unit, unwinding) that allocates, formats,
spawns a thread and catches its own panic, behind `rsvg_stub_render`. A C function `vips_stub_svgload`
(`rsvg-stub/shim.c`) calls it and was added as an object to `libvips.a`; `vips.pc` gained `Requires: rsvg-stub`.
Immich's Rust side calls `vips_stub_svgload` (`native_core::vips::rsvg_stub`, behind `RSVG_STUB=1`).

What the staticlib exports: the allocator shims, `rust_begin_unwind` and `__rust_start_panic` are local in
staticlibs from current rustc. `rust_eh_personality` is global and unmangled. `__rust_probestack`,
compiler-builtins and many std symbols are global but carry a per-toolchain hash in their mangled names.

| Stand-in built by | Plain archives | Prelinked, symbol localized only | Prelinked, personality renamed |
|---|---|---|---|
| rustc 1.99.1 (same as Immich) | fails: duplicate `rust_eh_personality`, `std::panicking::EMPTY_PANIC`, `ARGV_INIT_ARRAY`, … | fails: relocation to discarded section `DW.ref.rust_eh_personality` | **links, all tests pass** |
| rustc 1.90.0 | fails: duplicate `rust_eh_personality` only | fails, same | **links, all tests pass** |

- It fails even for test binaries that never call librsvg. rustc bundles the stand-in's single LTO object into
  the `rs_vips` rlib, which comes before `libstd` on the link line, so the linker pulls that object in to
  resolve `rust_eh_personality`.
- Localizing is not enough. `DW.ref.rust_eh_personality` sits in a COMDAT group named after it, and the host's
  std has a group with the same name. The final linker keeps the host's group and drops the bundle's, which
  leaves the bundle's `.eh_frame` pointing into a discarded section.
- The fix: `objcopy --redefine-sym rust_eh_personality=vips_bundle_rust_eh_personality --redefine-sym
  DW.ref.rust_eh_personality=DW.ref.vips_bundle_rust_eh_personality` (a group's signature is a symbol, so the
  group follows), then keep only `vips_*` and `g_*` global (`scripts/prelink.sh`).
- Also enough, even with the same rustc: prelink only the Rust staticlib (keep `rsvg_*` global, rename the
  personality) and leave the C archives as they are.
- In Node, `rsvgStub(3)` returns the expected value, the stand-in's own panic is caught inside it, and the host's
  error path still works.
- Side effect: librsvg's panics go through its own std's panic hook; an Immich `std::panic::set_hook` won't see them.

**Recommendation:** the bundle build should prelink everything into one object with only `vips_*` and `g_*`
global and the bundled personality renamed. That handles librsvg, any future Rust or C clash, and dav1d in one
step, and it hides what sharp-libvips hides with `--exclude-libs`.

**Second Rust std, size:** about 0.29–0.32 MB for the stand-in (11.85 MB against 11.56 MB with only the staticlib
prelinked; 13.17 MB against 12.85 MB with the full prelink). Real librsvg uses more of std, so expect more.
*That is an estimate.*

Real librsvg was not built: it needs cairo, pango, harfbuzz, freetype, fontconfig, pixman and libxml2 first. The
mechanism is the same.

## Unloading

- Node does dlclose addons: a minimal C addon (`scripts/node/mini/`) is unmapped as soon as the worker that
  loaded it exits.
- Immich's addon already has `NODELETE`: napi-build 2.3.1 adds `-Wl,-z,nodelete` on every glibc target (for
  rust-lang/rust#134820). The static addon shows `FLAGS_1: NOW NODELETE`. No Immich change is needed.
- With `NODELETE` cleared by hand (`scripts/clear-nodelete.py`), both the dynamic and the static addon still
  stayed mapped after their worker exited (`scripts/node/unload.mjs`). Something else pins them, probably the
  Rust TLS destructor registration through `__cxa_thread_atexit_impl`. *Cause not confirmed.* Treat that as
  incidental; a CI check that `NODELETE` is present would be cheap.

## Cost

| | Dynamic (conda) | Static | Prelinked | Prelinked + Rust staticlib |
|---|---|---|---|---|
| `.node` size | 7.10 MB (plus the conda libraries) | 11.56 MB | 12.85 MB | 13.17 MB |
| Addon release build, cold | 5m27s | 4m23s | 3m39s | — |
| Addon release build, incremental | 2m11s | 1m56s | — | — |
| `cargo test --no-run`, incremental | 9–10 s | 10–12 s | — | — |
| Test binary (e.g. `tests/image`, debug) | 304 MB | 309 MB | — | — |

The incremental addon build is dominated by fat LTO, not the bundle. Each prelinked build adds about 1.3 MB over
plain archives, because `--whole-archive` merges members that `--gc-sections` can't all drop.

## Minimal Immich diff

`patches/immich-minimal.diff` (a sketch; the bundle URL is a placeholder):

- `native/mise.toml`: add `http:vips-bundle`, `PKG_CONFIG_PATH` at its `lib/pkgconfig`, `VIPS_STATIC=1`.
- Delete `native/mise.dev.toml` (conda libvips, `PKG_CONFIG_PATH`, rpath `RUSTFLAGS`, and libintl, which on
  macOS belongs inside the bundle).
- Delete `native/crates/native_core/build.rs`.
- Update the line in `native/README.md`.
- `server/Dockerfile`: install the bundle in the `rust` stage. *Untested:* the `native` stage builds with pnpm
  outside mise, so it also needs the bundle copied over and the two variables set. `mise.lock` needs the new tool.

Outside the Immich repo: base-images can drop libvips-dev, and the rs-vips fork needs the NULL check.

`patches/immich-spike.diff` is the throwaway spike branch: `[patch]` to a local rs-vips path, the stand-in
probes behind `RSVG_STUB=1` and `DAV1D_STUB=1`, and their tests.

## Linux-specific parts

- `-z nodelete` comes from napi-build on glibc targets; on macOS napi-build uses `-undefined dynamic_lookup`.
- The prelink uses GNU `ld -r` and `objcopy`, and the personality fix depends on ELF COMDAT groups.
  On macOS, Apple `ld -r -exported_symbols_list` should do the hiding; Mach-O has no COMDAT, so hiding the
  personality may be enough there. *Inferred, not tried.*
- `scripts/node/unload.mjs` reads `/proc/self/maps`.

## Hazards hit

- `.miserc.toml` silently re-enabled conda libvips.
- rustc leaves a crate out of the link when the binary never names it; the first dav1d probe linked no bundle.
- Static target directories are large (5–10 GB each) because every rlib carries the archives.
- ptrace is blocked in the sandbox, so no gdb backtraces.

## Reproducing

The scripts use absolute paths from the sandbox they ran in (`/workspace/work/...`); adjust them.

1. `scripts/build-prefix.sh` builds the static prefix (needs cmake, meson, ninja, nasm and python on `PATH`).
2. `scripts/static-env.sh <cmd>` runs a command in Immich's `native/` against the prefix (`BUNDLE=<prefix>` picks
   another one); `scripts/dyn-env.sh <cmd>` runs it with the conda setup.
3. `scripts/prelink.sh <prefix> <out>` makes a prelinked bundle.
4. For the librsvg probe: build `rsvg-stub/` as a staticlib, add `shim.c` as an object to `libvips.a`, write an
   `rsvg-stub.pc` and add it to `vips.pc`'s `Requires`, apply `patches/immich-spike.diff`, and run with
   `RSVG_STUB=1`. The dav1d probe is the same with `dav1d-shim.c`, real dav1d and `DAV1D_STUB=1`.
