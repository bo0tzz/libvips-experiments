# Findings: a static cargo registry for the libvips bundle

Spike from 2026-12-10, with cargo 1.99.1 (Immich's pin) and Renovate 45.28.0.
Everything ran against local static servers. One stands in for GitHub Pages. The other answers `/releases/download/…` with a 302 to a blob server, as github.com does.
Nothing was hosted on GitHub. Labels: **[run]** I ran it, **[read]** from docs or source, **[inferred]** reasoning only.

## Verdict: use the registry

With cargo 1.99.1, every mechanic I tested locally worked.
It took a few static files and a ~25-line publish script.
It needs these five rules:

1. Put the registry config in `.cargo/config.toml` at the repository root (see Renovate).
2. Fix the index URL before the first release, preferably on a custom domain. It is baked into every index entry and every lockfile.
3. Never replace a release asset. Lockfiles pin the checksums.
4. Refuse to publish a version that already exists with different build metadata.
5. Serialise index writes.

## Target filtering

- **[run]** `cargo build` for the host downloads only the front crate and the host's crate. Resolving the lockfile fetches the index entries for all targets but downloads no crates.
- **[run]** `cargo fetch` without `--target` and `cargo vendor` download every target. `cargo vendor` has no target filter.
- **[run]** `cargo fetch --target X` downloads only X's crate.
- **[run]** A cross build (`cargo build` or `check --target X`) also downloads the host's crate, though it never compiles it.
  So `cargo fetch --target X` followed by `cargo build --frozen --target X` fails.
  `cargo fetch --target X --target <host>` fixes it.
- **[run]** The aarch64-linux cross build linked (zig as linker), and the symbol is in the binary. I didn't execute it.
  The darwin crate was only checked, not linked.

## Optional and unsupported targets

- **[run]** With the feature off, Android and Windows resolve and check, with no crate downloads.
  The registry crates are in `Cargo.lock` for every target, which does no harm.
- **[run]** With the feature on, the front crate's build script fails with a clear message.
  It names the target, lists the targets that have a bundle, and says how to override.
  It still downloads the host's crate first.
- **[inferred]** `cargo clippy --workspace` on a Windows dev machine would hit that error, because `native_core_node` always turns `server` on.

## Integrity and offline use

- **[run]** The checksum lands in `Cargo.lock`. A crate file with one byte flipped is rejected ("failed to verify the checksum").
- **[run]** If both the index checksum and the file are swapped, a committed lockfile catches it ("checksum … changed between lock files").
  Without a lockfile, the swapped crate is accepted.
- **[run]** After `cargo fetch`, `--offline` and `--frozen` builds make zero requests.
  A lockfile regenerated offline came out identical.
- **[run]** Changing the requirement fails under `--locked`, as expected.

## Versioning

- **[run]** cargo sends the `+` unencoded in download URLs. The index, the lockfile and the 302 redirect all cope with it.
- **[read]** GitHub renames release assets whose names contain special characters.
- **[run]** GitHub accepts a raw `+` in the tag part of a download URL. I checked this against an existing public release (adoptium/temurin21-binaries).
- So the template that works keeps `+` in the tag only:
  `dl = https://github.com/<org>/<repo>/releases/download/v{version}/{crate}.crate`.
  That gives one release per bundle version, holding all of its crates.
- **[run]** An `=0.7.0` pin holds through `cargo update`. Moving it to `=0.7.1` needs `cargo update -p vips-bundle`, which changes 4 lockfile entries.
- **[run]** Build metadata in the requirement (`=0.7.1+vips.8.19.1`) only produces a warning that it is ignored.
- **[run]** A static registry doesn't refuse `0.7.1+vips.8.19.2` next to `0.7.1+vips.8.19.1`, and `=0.7.1` then picks the newer one.
  The release job must refuse such a version.
- **[run]** The `dl` template can change at any time. The lockfile stores only the index URL and the checksum.

## Local override

- **[run]** `[patch.immich] vips-bundle-<triple> = { path = … }` works, also when passed with `--config`. It skips the download.
- **[run]** A path patch always rewrites the lockfile entry (source and checksum removed), so `--locked` always fails.
  If the local version differs from the locked one, cargo reports the patch as unused until you run `cargo update -p`.
- **[run]** Better for CI: from 0.8.0 the front crate reads a `VIPS_BUNDLE_DIR` variable.
  It works with `--locked` and leaves the lockfile untouched. It can also supply a bundle for Android or Windows.
  The published crate is still downloaded.

## Docker (simulated: the pod had no Docker or BuildKit)

- I ran two builds, each with a fresh `CARGO_HOME` and a fresh target dir. They shared only `registry/`, as the Dockerfile's cache mount does.
- **[run]** The first build downloaded the bundle. The second made zero HTTP requests, not even to the index.
- The cache holds both the `.crate` and its unpacked copy, so it takes about twice the bundle size.

## Renovate (lookup run; lockfile step reproduced by hand)

- **[run]** Renovate on the `local` platform found the new version: `=0.7.1` → `=0.8.0`, branch `renovate/vips-bundle-0.x`.
  The `local` platform does only lookups. A full run with a local Gitea was blocked in the sandbox.
  So I never saw Renovate write `Cargo.toml` and `Cargo.lock` itself.
- **[run]** I ran by hand the exact `cargo update` commands from Renovate's `lib/modules/manager/cargo/artifacts.ts`.
  Both paths worked: a requirement bump followed by `--workspace`, and `--precise 0.7.1` without the build metadata.
- **[run] Blocker for Immich's layout:** Renovate reads only `.cargo/config.toml` at the repository root (`lib/modules/manager/cargo/utils.ts`).
  With the registry declared in `native/.cargo/config.toml`, the dependency is skipped as `unknown-registry`.
  Moving the file to the root fixed it, and cargo still finds it when run from `native/`.
- **[read]** The `CARGO_REGISTRIES_<NAME>_INDEX` variable also works, but only for a self-hosted Renovate.

## Publishing

- **Ordering [run]:** upload the per-target crates, add their index entries, then package the front crate.
  Even with `--no-verify`, `cargo package` resolves the front crate's dependencies against the index.
- **Packaging pitfall [run]:** `cargo package` writes the registry's index URL into the crate as `registry-index`.
  Overriding the URL to point at a staging index wrote the staging URL in.
  Source replacement (`[source.pub] replace-with = "staging"`) keeps the public URL and produced a byte-identical crate.
- **[run]** The per-target crates must be packaged with `--no-verify`. Their build script refuses other targets.
- **Concurrent releases [run]:** with the index as a git branch, the second push was rejected and its rebase conflicted.
  Nothing was lost silently, but a job needs an Actions `concurrency:` group, or must reset and re-add on rejection.
- **Storage:** per release, the index grows by about 1 KB for the front crate plus about 240 B per target.
  The crates are N targets × the bundle size. **[inferred]** That is around 0.3–0.5 GB per release once ~10 targets exist.
  Old releases can never be deleted while a lockfile points at them.
- **Limits [read]:** release assets must each be under 2 GiB, with at most 1000 per release and no limit on total size or bandwidth.
  Pages sites are capped at 1 GB, with a soft 100 GB/month bandwidth limit and a 10-minute deploy timeout. The index will never reach those.
- **Rate limits [inferred]:** downloads go through github.com's redirect, not the REST API, so the anonymous limit of 60 requests an hour doesn't apply.
  That the redirect works without login was [run].
- See `scripts/release-workflow.sketch.yml` for the release job. It was never run.

## The download-script alternative

I didn't build a prototype, so this is reasoning from what I observed.
The registry gives you, for free and tested:

- checksums in `Cargo.lock`
- offline, `--frozen` and vendoring
- one cache across target dirs, so the existing Docker cache mount just works
- Renovate updates

A download script would have to rebuild each of those.
Its pinned hash also can't be updated by the hosted Renovate app without `postUpgradeTasks`.
The script's real advantage is less infrastructure. You'd want the `VIPS_BUNDLE_DIR` override in either design.

## Costs I hit

- margo isn't usable as published. crates.io has a placeholder 0.0.1.
  Building from git needs network access to the authors' own GitHub Pages registry, used by its `conformance` member. Its HTML feature needs a UI build.
  I built 0.1.7 from git with `--no-default-features` after dropping that member.
- margo always copies the crate next to the index, and its download URL can't be configured.
  So `publish.sh` moves the files and `config.json` is rewritten by hand.
  Writing the index lines by hand would be about as easy.

## Aside

`native/crates/native_core/build.rs` in Immich checks `CARGO_FEATURE_IMAGE`, but `native_core` has no `image` feature.
So its pkg-config search never runs.
