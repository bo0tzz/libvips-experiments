# Wiring option C into `native_core`

Every place an SVG reaches libvips today, and what would route it to resvg instead. Paths are in
github.com/immich-app/immich at the revision cloned for this spike.

## How an SVG is recognised today

Not by extension. `vips::loader(path)` (`native/crates/native_core/src/vips.rs`) calls
`vips_foreign_find_load`, which runs every loader's `is_a` sniff; `svgload`'s matches `<svg` in the
first 1000 bytes (after inflating gzip), with only printable bytes before it. Buffers go through
`Image::new_from_buffer`, which sniffs the same way. So any accepted upload whose bytes look like
SVG is rendered as SVG, whatever its extension. `.svg` is in the server's accepted extensions
(`server/src/utils/mime-types.ts`, `image/svg`); `.svgz` is not, but gzip inside a `.svg` is accepted.

With libvips built without `svgload`, the sniff disappears with the loader, so recognition has to
move into Rust: `svg_proof::is_svg` is the same test.

## Paths that would change

1. `image::Bitmap::decode`, `Source::File` (`src/image.rs`): after `raw::develop` returns `None`,
   if the file sniffs as SVG, read it (bounded), `svg::parse`, `svg::render(tree, options.size)`,
   `vips::owned(rgba, w, h, 4, Uchar)` then `copy` with `interpretation = srgb`, and continue
   exactly as for a loaded image (`Colour::of`, `Linear::new`, `load`). The `Fit::Outside` resize
   inside `load` becomes a no-op, because resvg already rendered at that size.
2. `image::Bitmap::decode`, `Source::Buffer` → `Source::open` (`src/io.rs`): sniff the buffer the
   same way before `Image::new_from_buffer`. Used by profile pictures
   (`server/src/utils/profile-image.ts`) and embedded previews.
3. `io::Source::dimensions` → `Source::open` (`src/io.rs`): for SVG, parse only and return
   `tree.size()`; no pixels. Called from `MediaRepository.getImageMetadata`
   (`server/src/repositories/media.repository.ts`), which the server uses for RAW files and embedded
   previews, so in practice SVG reaches it only if those paths start accepting it.
4. `vips::load`'s `strict` (`fail_on`): resvg has no partial decode; a parse error is an error in both
   modes. Warnings (unknown elements, missing fonts) are logged by usvg through `log`, not returned.

Nothing else in `native_core` opens files. `raw.rs`, `gain.rs` and `colour.rs` work on the image
`decode` produced and need no change. `AssetService` already refuses edits to `.svg`
(`server/src/services/asset.service.ts`).

## What the native code has to own

- The font directory and the generic-family names (see the report's font section).
- The image resolver: `data:` only. usvg's default reads any absolute or relative path.
- Bounds: inflated size (usvg's own svgz inflate is unbounded), canvas pixels, and time (none
  available; see the report).
- DPI 72, to keep the dimensions `svgload` reports today for SVGs sized in absolute units.
- `NOTICES`: resvg and its crates (all permissive; list in the report).
