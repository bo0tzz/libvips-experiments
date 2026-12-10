# Spike: a prebuilt libvips bundle through a static cargo registry

This is throwaway spike work for Immich's plan to ship libvips as a prebuilt static bundle. The question was whether cargo can fetch that bundle from a registry made of static files. Everything here ran with cargo 1.99.1, the version Immich pins in its root `mise.toml`.
The findings are in [FINDINGS.md](FINDINGS.md). This file explains the layout and how to rerun things.

Generated files are not committed: the crates, the 150 MB of release assets, margo and the cargo homes. `registry-example/index/` is the index as the spike left it, with 3 releases. `consumer/Cargo.lock` is locked to 0.7.1. A rebuild makes new checksums (the padding is random), so delete the lockfile before you rerun.

## Layout

| Path | What |
|---|---|
| `native-src/` | Dummy C library: `int vips_dummy_version(void)` |
| `scripts/make-crates.sh VERSION [OUT]` | Builds the library for 3 targets (cc, plus zig for the aarch64 targets) and writes the per-target crates and the front crate. `PAD_MB` pads the x86_64 crate with random bytes. |
| `scripts/publish.sh FILE.crate…` | The release job against the local stand-ins. It "uploads" each crate to `registry/blobs/v<version>/<crate>.crate` and adds the index entry with margo. |
| `scripts/serve.py` | Logging static servers. `index` (:8001) stands in for Pages. `assets` (:8002) answers `/releases/download/…` with a 302, as github.com does. `blob` (:8003) serves the files. |
| `scripts/reqs.sh reset\|show` | Clears or prints the request logs in `logs/` |
| `scripts/env.sh` | Puts the toolchain on PATH without going through mise, so that `CARGO_HOME` can be set per experiment |
| `scripts/zigcc-aarch64-linux.sh` | Uses zig as the aarch64-linux linker |
| `scripts/release-workflow.sketch.yml` | A GitHub Actions release job. It was never run. |
| `scripts/rvlog.py` | Filters Renovate's JSON log |
| `crates/`, `crates-0.7.1/`, `crates-0.8.0/` | (not committed) Generated crate sources for 0.7.0+vips.8.19.0, 0.7.1+vips.8.19.1 and 0.8.0+vips.8.19.1 (0.8.0 adds `VIPS_BUNDLE_DIR`) |
| `registry-example/index/` | The sparse index (margo layout) and `config.json`. `scripts/publish.sh` writes to `registry/index/`. |
| `registry/blobs/` | (not committed) The "release assets": 3 releases × 4 crates, about 50 MB per release |
| `consumer/` | Workspace shaped like Immich's `native/`. `core` has a `server` feature that pulls in `vips-bundle`. `app` turns `server` on (like `native_core_node`), `mobile` doesn't (like `native_core_ffi`). |
| `local-bundle/` | (not committed) A "locally built" bundle (it returns 99999) for the override tests |
| `.tools/bin/margo` | (not committed) margo 0.1.7, built from git with `--no-default-features` (see costs) |

## Rerun

```sh
mise install                       # rust 1.99.1 with the cross targets, zig, python
# margo: needs the git version; crates.io only has a placeholder
git clone --depth 1 https://github.com/integer32llc/margo /tmp/margo
sed -i 's/^    "conformance",$//' /tmp/margo/Cargo.toml   # its registry isn't reachable from everywhere
cargo install --path /tmp/margo --root .tools --no-default-features
. scripts/env.sh
mkdir -p registry/blobs logs
margo init registry/index --base-url http://127.0.0.1:8001/ --defaults
sed -i 's/^enabled = true/enabled = false/' registry/index/margo-config.toml
echo '{"dl":"http://127.0.0.1:8002/releases/download/v{version}/{crate}.crate","auth-required":false}' > registry/index/config.json
mkdir -p crates/.cargo && printf '[registries.immich]\nindex = "sparse+http://127.0.0.1:8001/"\n' > crates/.cargo/config.toml
for s in "index 8001 registry/index" "assets 8002 registry/blobs 8003" "blob 8003 registry/blobs"; do
  set -- $s; nohup python3 scripts/serve.py $s >> logs/$1.log 2>&1 &
done
scripts/make-crates.sh 0.7.1+vips.8.19.1 crates
for c in crates/vips-bundle-*; do (cd $c && cargo package -q --allow-dirty --no-verify); done
scripts/publish.sh crates/vips-bundle-*/target/package/*.crate
(cd crates/vips-bundle && cargo package -q --allow-dirty --no-verify)
scripts/publish.sh crates/vips-bundle/target/package/*.crate
cd consumer && CARGO_HOME=$SPIKE/.cargo-homes/x cargo run -p app   # libvips from bundle: Some(81900)
```

Front crate design: the per-target crate holds `lib/` and `include/` and exports `DEP_VIPS_BUNDLE_<TRIPLE>_ROOT`.
The front crate picks one per-target crate with `cfg(...)` target dependencies (as windows-targets does).
Its build script adds the library search path, or fails with a clear message if no bundle exists for the target.
From 0.8.0 on, the front crate also accepts `VIPS_BUNDLE_DIR`. `make-crates.sh` now always writes that design, whatever version you give it.
