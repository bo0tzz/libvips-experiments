# libvips bundle

Builds libvips and every library it needs into one shared library per target, and ships it as cargo crates.
A consumer adds one dependency and `cargo build` fetches the right bundle; nothing has to be installed on the
machine or in the image.

This is a working slice, not the finished thing. See [Status](#status) for what is and isn't covered.
The spikes that led here are on the `sloppod/*` branches.

## How it fits together

```
sources/<name>.json     pinned source (commit, or tarball and checksum)
sources/<name>.sh       how to build it
sources/<name>-patches/ patches applied on top, in order
        │  build/build.sh <target>
        ▼
work/prefix/<target>    everything as static, position-independent archives
        │  build/link.sh, build/check.sh
        ▼
work/dist/<target>      lib/libvips-bundle.so, include/, sources.json
        │  crate/make-crates.sh <version>
        ▼
vips-bundle-<target>    one crate per target, holding the files
vips-bundle             front crate: picks the target's crate and puts the library on the link and run path
```

**Toolchain.** `mise install` provides everything pinned: zig as the C and C++ compiler, cmake, meson, ninja, nasm,
pkg-config, jq, rust. zig targets glibc 2.28 whatever the host has, so there is no build container. The host still
needs `make`, `perl`, `git`, `curl`, `tar`, `patch`, autotools (libraw is built from git with `autoreconf`), and
binutils (`readelf`, `nm`) for the checks.

**The library.** libvips, GLib and GObject go in whole and are the only exported symbols (`vips_*`, `g_*`). Everything
else is linked in by reference and hidden, including the C++ runtime. At runtime it needs glibc and nothing else.
`build/check.sh` fails the build if any of that stops being true.

**The crates.** Cargo needs semver, and the bundle changes without libvips changing (a dependency bump, a patch), so
the bundle has its own version with libvips' as build metadata: `0.1.0+vips.8.19.0`. They are served from a static
registry: a sparse index of plain files, with the `.crate` files as release assets.

## Build

```sh
mise install
mise run build x86_64-unknown-linux-gnu
```

A clean build takes about five minutes on 20 cores. The next run rebuilds from the first library whose pin, recipe or
patches changed; `rm -rf work` starts over.

## Try it from a consumer

```sh
mise run crates 0.1.0     # writes work/crates
mise run registry         # packages them, publishes into work/registry, serves on 127.0.0.1:8650
```

In the consumer:

```toml
# .cargo/config.toml
[registries.immich]
index = "sparse+http://127.0.0.1:8650/index/"

# Cargo.toml
vips-bundle = { version = "=0.1.0", registry = "immich" }
```

The front crate copies the library into its `OUT_DIR` and adds that as a link search path, which also puts it on the
loader path of `cargo test` and `cargo run`. The crate that calls libvips emits
`cargo:rustc-link-lib=dylib=vips-bundle` from its own build script (`examples/rs-vips.patch`), which keeps the library
after its user on the link line, as `--as-needed` linkers require. Dependents of `vips-bundle` get
`DEP_VIPS_BUNDLE_LIBRARY`, the file to ship next to whatever links it, and `DEP_VIPS_BUNDLE_INCLUDE`.

To use a bundle that isn't published, point `VIPS_BUNDLE_DIR` at `work/dist/<target>`. `Cargo.lock` is untouched.

## Carrying a patch

Put it in `sources/<name>-patches/`. The next build applies it; a release then makes it everyone's libvips.

## Status

Done and checked on Linux x64:

- the build and its checks, plus the same round trip on a real glibc 2.28 system (Debian 10)
- crates through a local registry, including a second release and the pin bump that follows it
- Immich at `e8333e47b4`: all 69 native tests pass against the bundle from the registry. The Node addon loads it
  from its own directory and decodes, resizes and encodes in a plain `node:26.13.1-trixie-slim` container, which has
  neither libvips nor GLib. `examples/` has the changes that took: `immich.patch` and, for the rs-vips fork,
  `rs-vips.patch`. The registry URL and the rs-vips path in them are local stand-ins.

In the bundle: libvips 8.19.0 with zlib-ng, libffi, pcre2, GLib, expat, libexif, libpng, libjpeg-turbo, libwebp, lcms2,
highway, brotli, libjxl, libraw, libultrahdr, libde265, dav1d, aom and libheif.

Not done:

- **Parity with Immich's image.** Missing: jpegli in place of libjpeg-turbo, ImageMagick, librsvg with pango, cairo
  and fontconfig (SVG and text), and OpenJPEG. libraw is built without OpenMP, which zig does not ship.
- **Versions.** The libraries Immich builds itself are at Immich's pins. The rest are at the versions the toolchain
  spike built, not the ones Debian ships in Immich's image.
- **Targets.** Linux arm64 and macOS arm64.
- **Releases.** Nothing is hosted: no release workflow, no index, no Renovate rules.
- **Reproducibility.** GLib, lcms2 and libvips record the install prefix, so the path of `work/` ends up in the
  library and two builds in different directories differ. Releases need a fixed build path.
- **Licenses.** The crates carry no license metadata or notices yet.
