# Spike: how much ImageMagick does Immich need, and can libvips load TIFF itself?

Date: 2026-12-10. Pins checked: base-images `4a477e8` (libvips 8.19.0-rc3 `3e7d54a5` + 4 patches, ImageMagick 7.1.2-21 `c86de049`). Immich `40c93c25a`.

## Recommendation

Use **option 2**: let libvips load TIFF, and keep a trimmed, static, module-less ImageMagick for PSD and BMP only. Confidence: **high** on TIFF and BMP, **medium** on PSD. Plan dropping ImageMagick entirely (option 3) as a follow-up for when native_core can decode PSD itself.

Reasons:

- The reason TIFF was disabled no longer applies. RAW files now go to `dcrawload` even with tiffload built in. I checked this on 12 real RAW files.
- tiffload fixes more TIFFs than it breaks. Today, Immich shows several kinds of TIFF wrongly: 32-bit and float TIFFs come out white, strip YCbCr JPEG-in-TIFF comes out as stripes, Lab TIFFs have wrong colours, and a tiled CMYK JPEG TIFF comes out blank. tiffload decodes all of these correctly. The common cases give the same result with both loaders.
- A trimmed ImageMagick is small and still reads every PSD and BMP that today's build reads, except BMPs that contain embedded JPEG or PNG data.

Risks of option 2:

- A few rare TIFF layouts stop loading: tiled with separate planes, 12-bit, 64-bit float. Old-style JPEG and some damaged files load only when strict mode is off.
- Greyscale float TIFF is still wrong after the switch. It becomes black instead of white, because of native_core.
- ImageMagick stays in the stack, so its CVE stream continues, although the attack surface becomes much smaller.

## Lab

There is no Docker in the pod, and running the image under proot was refused. I set up the lab like this instead:

- I extracted the published `ghcr.io/immich-app/base-server-dev:commit-4a477e8…` image to `image/` and ran its binaries with its own `ld.so` (`bin/img`, `bin/imgx`). This is the "today" baseline.
- I built variants from source in a conda-forge (pixi) environment (`lab/`):
  - libvips 8.19.0-rc3 with the 4 patches and `-Dtiff=enabled` (`lab/prefix-vips-tiff*`, run with `bin/vt`).
  - Minimal static ImageMagick builds (`lab/prefix-im-*`).
- To get Immich's real output, I built native_core with a small example, `repos/immich/native/crates/native_core/examples/spike_decode.rs`. It calls `Bitmap::decode` (strict, sRGB) and then `rgba()`. I ran that one binary against both libvips builds.

Lab dependency versions differ from the image: libtiff 4.7.2 vs 4.7.0, libjpeg-turbo vs jpegli, and no uhdr or svg loaders.

## 1. What reaches ImageMagick today

Checked by running the image's own libvips (`tools/findload.c`). It calls `vips_foreign_find_load(path + "[]")` the way `vips.rs` does, and `vips_foreign_find_load_buffer` the way `Image::new_from_buffer` does. Results are in `results-route-image.txt`.

- **Path, by extension Immich accepts:** `.tif`, `.tiff`, `.bmp` and `.psd` go to magickload. Everything else goes to its own loader. RAW goes to `dcrawload`. This matches by suffix and runs at priority 100, which is above magickload's −100.
- **Content decides, not the extension.** Every loader except dcrawload sniffs the file's bytes. So any file with an accepted extension whose bytes ImageMagick recognises goes to magickload. Seen with TIFF, PSD, BMP, PCX, SGI, MIFF, XPM, DPX, FITS, TGA and PICT renamed to `.jpg`, `.png`, `.heic` or `.tif`. A JPEG named `.tif` goes to jpegload.
- **RAW with the wrong extension.** A NEF, DNG or CR2 named `.tif` goes to magickload, which reads the first IFD. For NEF and DNG that is the 160×120 thumbnail. tiffload behaves the same way.
- **The buffer path** is used for two inputs:
  1. Embedded RAW previews (`JpgFromRaw`, `JpgFromRaw2`, `PreviewJXL`, `PreviewImage`). See `media.service.ts` `extractImage`. These are JPEG or JXL in practice, so they go to jpegload or jxlload. A non-JPEG preview that ImageMagick recognises would go to `magickload_buffer`. I have not seen one.
  2. Video frames. ffmpeg outputs PNG (`media.ts:526`), so these go to pngload.

  The buffer path never sees a whole RAW file. If it did, it would land in `magickload_buffer`, not `dcrawload_buffer`.
- **`.psd` is in the `raw` mime list** (`mime-types.ts`). `isRaw()` is therefore true for PSD, so metadata extraction calls `imageDimensions` on it and preview generation tries embedded-image extraction. Both still decode through magickload.
- **Saving:** never. native_core only calls `jpegsave`, `webpsave` and `jxlsave` (`io.rs`). `magicksave` is built but unused. The server's `magick --version` call finds no binary in the image and falls back to `build-lock.json`.

## 2. Why TIFF is disabled

- The flag comes from immich-app/immich **#3655**, "fix(server): build vips without tiff" by Mert, merged 2023-08-13 as commit `13564fbc`. It changed `server/bin/build-libvips.sh` and removed libtiff from the Dockerfile. https://github.com/immich-app/immich/pull/3655
- The PR's reasoning, quoted: "While libvips now supports CR2 images, NEF images are still processed incorrectly as it only converts the embedded thumbnail in these formats instead of the full image. Until this is fixed, it's better to rely on Imagemagick for these files as it's more reliable." It fixes #3068 (https://github.com/immich-app/immich/issues/3068). #3648 (https://github.com/immich-app/immich/pull/3648) was the alternative it replaced.
- The flag was carried into base-images unchanged in October 2023. Related later work: base-images **#312**, "feat: use rawload, drop imagemagick" (Mert). It measured a 76 MB smaller image and 16% faster RAW decoding. It was closed on 2026-11-12 with this comment: "Dropping imagemagick drops a few supported formats like BMP". The PR did not touch the TIFF flag, so TIFF would have stopped loading too.
- **The reason is obsolete.** libvips 8.14 had no RAW loader. Now `dcrawload` wins on suffix for all RAW extensions. With tiffload enabled, all 12 RAW files in `immich-app/test-assets` (CR2, NEF, DNG, ARW, RAF, RW2) still went to dcrawload at full size (`results-route-variant.txt`).

## 3. tiffload vs magickload

Both runs used Immich's own pipeline (`spike_decode`), comparing the 8-bit sRGB output. There were 170 samples:

- 62 synthetic, generated by `scripts/gen_tiffs.py` and `gen_tiffs.sh`.
- 104 from Pillow's test suite.
- 3 RAW files renamed to `.tif`.
- 1 broken by my generator (`rgb8_planar`, not counted).

Results: `results-immich-tiff.tsv`. Side-by-side renders (left magickload, right tiffload): `render/immich/sheet*.png`. Raw libvips header comparison: `results-tiff-compare.tsv`.

**Same output (128).** These cover:

- 8 and 16-bit RGB and grey; palette; 1-bit G3/G4 including the fill-order and orientation variants.
- Compressions: none, LZW with and without predictor, Deflate, PackBits, Zstd, LZMA, WebP, JPEG with RGB colour, tiled JPEG YCbCr.
- Big-endian; BigTIFF.
- Strips and tiles; strip planar.
- CMYK 8 and 16-bit, with and without ICC, including CMYK JPEG strips and CMYK with alpha.
- Embedded ICC: P3 and sRGB.
- Alpha: associated, unassociated, grey + alpha.
- Orientation tag 1–8, identical after autorot.
- Multi-page (6 variants): both take page 0.
- Pyramids, SubIFD style and page style: both take the full-resolution page 0.
- A reduced-resolution thumbnail stored as page 0: both pick the thumbnail (80×60).
- 8000×6000 strips and tiles; NEF and DNG renamed `.tif`.

| Sample(s) | magickload (today) | tiffload | Verdict |
|---|---|---|---|
| `rgb8_jpeg_ycbcr`, `orient6_jpeg`, Pillow `tiff_strip_ycbcr_jpeg_{1x1,2x2}_sampling` (strip JPEG, YCbCr) | Horizontal stripe garbage or wrong colours | Correct | **tiffload right.** ImageMagick 7.1.2-21 bug, also seen with MagickCore alone. Fixed upstream in 6a40f2662, first in 7.1.2-30 (checked against IM main). |
| `rgb32_float`, `rgb16_float`, `rgb32_float_hdr`, `rgbf_icc_p3` | All white (float returned scaled to 0–65535 and tagged sRGB, then clipped) | Image shown; float read as linear scRGB (Photoshop convention) | **tiffload right** for real float/HDR TIFFs. My synthetic data was sRGB-encoded, so it looks lighter than the source. |
| `rgb32_uint` | White | Wrong colours | Both wrong |
| `gray32_float` | White | Black | Both wrong. native_core's `Linear::from_curves` converts untagged B_W float with `colourspace(Rgb16)`, which assumes a 0–255 scale. This needs a native_core fix if TIFF moves to tiffload. |
| `hopper.Lab`, `lab`, `lab-red`, `lab-green` (CIELab TIFF) | Wrong colours | Correct | **tiffload right** |
| `tiff_tiled_cmyk_jpeg` | Blank | Correct ("RED") | **tiffload right** |
| `tiff_gray_2_4_bpp_hopper{2,4}I{,R}` (2/4-bit) | Inverted | Correct | **tiffload right** |
| `old-style-jpeg-compression{,-no-samplesperpixel}` (OJPEG) | Bottom half black | Correct, but only with `fail_on=none`. Strict (Immich's default) fails on "Unknown pseudo-tag". | Regression under strict mode. OJPEG is legacy (pre-1995 writers). |
| `tiff_overflow_rows_per_strip` (damaged) | Image | Strict fails; lenient gives black | Regression for this damaged file |
| `cr2_as` (CR2 renamed `.tiff`) | 1728×1152 preview | Strict fails on IFD0; lenient gives the same preview | Edge case. Strict mode loses the preview of a misnamed RAW. |
| `tiff_tiled_planar_{raw,lzw,16bit_RGB,16bit_RGBa}` | Loads | Fails: "tiled separate planes not supported" | **Regression.** Rare outside GIS and scientific files. |
| `12bit.cropped` | Loads | Fails | Regression, rare |
| `rgb64_float` | Loads | Fails: "samples out of range" | Regression, rare |
| `no_rows_per_strip` | Fails | Loads | tiffload better |
| `separate_planar_extra_samples`, `hopper_unknown_pixel_mode`, `16bit.s`, `child_ifd` | Differ | Differ | Odd fixtures. Not judged. |
| `10ct_32bit_128`, `libtiff_segfault`, `seek_too_large` | Fail | Fail | Same |

Point 3 is not fully covered. These were not tested: Photoshop-written TIFFs with layers (tag 37724), LogLuv/SGILog, JPEG 2000 in TIFF, JBIG. All my alpha and ICC samples are synthetic. I did not measure speed or memory per loader. The 8000×6000 files loaded under a 2.5 GB cap with both loaders.

## 4. Minimal ImageMagick

Configure line, tested (`scripts/build-im-minimal.sh`):

```
./configure --disable-shared --enable-static --with-pic \
  --with-modules=no --disable-openmp --without-x --with-magick-plus-plus=no \
  --without-utilities --disable-docs --disable-opencl \
  --with-zlib --with-tiff \
  --without-bzlib --without-zstd --without-zip --without-xml --without-fontconfig --without-freetype \
  --without-raqm --without-djvu --without-dmr --without-heic --without-jbig --without-jpeg --without-jxl \
  --without-lcms --without-openjp2 --without-lqr --without-lzma --without-openexr --without-pango \
  --without-png --without-raw --without-rsvg --without-webp --without-fftw --without-gslib --without-gvc \
  --without-wmf --without-uhdr --without-flif --without-fpx --without-autotrace --without-dps \
  --without-perl --without-jemalloc --without-tcmalloc --without-umem
```

Configure reports `DELEGATES = tiff zlib` (`zlib` only with `--without-tiff`). I linked it statically into libvips' `vips-magick.so` (libvips meson `-Dmagick-module=enabled`, with `pkg-config --static` for MagickCore, see `scripts/pkg-config-magick-static`).

- **Remaining dependencies** (NEEDED entries of `vips-magick.so`): libvips, glib/gobject, libz, libm, libpthread, libc, plus libtiff for the TIFF variant. libltdl, libgomp, X11, xml2, freetype, fontconfig, bz2, lzma and jbig are no longer needed. Neither are ImageMagick's own heif, jxl, raw, openjp2, webp, png and jpeg delegates.
- **Sizes:**
  - Today, ImageMagick in `/usr/local/lib` is 73 MB on disk: 19.3 MB of `.so` (with debug info, including the unused MagickWand and Magick++), 41.6 MB of static `.a` that ships to prod, and 12.1 MB of `modules-Q16HDRI` (132 coders). Stripped, the needed parts are about 7.1 MB (Core 3.1 MB plus modules 4.0 MB). base-images #312 measured 76 MB off the prod image.
  - Minimal static build, stripped `vips-magick.so`: **3.77 MB** with TIFF, **3.73 MB** without.
  - Trimming `coders/coders-list.h` to BMP, PSD and TIFF (a one-file patch, `scripts/im-coders-trim.patch`): **2.25 MB** with TIFF, **2.13 MB** without. The trim also stops ImageMagick sniffing PCX, SGI, MIFF, XPM and DPX. Renamed files in those formats are then rejected instead of decoded. That is a large cut in attack surface.
- **Load checks** compare today's magickload with the minimal build (and with the trimmed build), over 125 PSDs (psd-tools fixtures and Pillow) and 71 BMPs (bmpsuite and Pillow). See `results-psdbmp-min.tsv` and `results-psdbmp-trim.tsv`.
  - 166 files give identical output.
  - 28 fail in both. These are fuzz files and bad BMPs, plus 1-bit bitmap, indexed and 16-bit greyscale PSDs.
  - 2 are lost: `q/rgb24jpeg.bmp` and `q/rgb24png.bmp`, BMPs with embedded JPEG or PNG. Adding `--with-jpeg --with-png` would restore them.
  - For TIFF, the minimal build matched today's magickload on every TIFF sample, including its bugs. JPEG-compressed samples differed slightly (mean difference under 1), because the image's libtiff uses jpegli and the lab's uses libjpeg-turbo.
- **Policy file:** it still takes effect without modules. With `MAGICK_CONFIGURE_PATH` pointing at a copy of `server/policy.xml` that adds `<policy domain="coder" rights="none" pattern="BMP"/>`, BMP loads are refused (`IsCoderAuthorized`). A `domain="module"` rule is also enforced, through `RegisterStaticModule`, so the shipped policy works as-is. For a relocatable static bundle there are two choices:
  - keep setting `MAGICK_CONFIGURE_PATH`, since the compiled-in config path will point at the build prefix; or
  - build with `--enable-zero-configuration`, which compiles `config/policy.xml` in as `ZeroConfigurationPolicy` and ignores files at runtime. Immich's policy would have to be copied into the source tree first. (I read this in the source; I did not build it.)

## 5. Without ImageMagick

- **libvips 8.19** has no BMP or PSD loader. `libvips/foreign` has none, and BMP only appears as a magicksave alias.
- **BMP is feasible in Rust.** The `image` crate's BMP decoder (0.25, `features = ["bmp"]`) read 52 of the 57 BMPs that ImageMagick reads, plus 3 that ImageMagick rejects. It fails on embedded JPEG or PNG, OS/2 v2 headers and one bad-RLE file. `zune-bmp` is an alternative I did not test. (`tools/rustprobe`, `results-rust-probe.tsv`.)
- **PSD is the hard part.**
  - `zune-psd` 0.5 read 94 of the 111 PSDs that ImageMagick reads (plus 5 it rejects). It reads only the merged composite: 8 and 16-bit RGB, grey or CMYK, with no ICC.
  - It fails on 32-bit PSDs (12 fixtures), Lab, duotone/multichannel, CMYK with spot channels, and one RLE edge case. It does not do PSB, which Immich does not accept anyway.
  - The `psd` crate is 8-bit RGB only and has had no release since January 2024.
  - A Rust path would need a small loader in native_core (`codecs` already hosts Rust decoders and hands pixels to libvips via `vips::owned`). It would also need ICC extraction from image resource 1039, a CMYK conversion, and a fallback or error for unsupported modes.
  - Files saved without "Maximize compatibility" have no usable composite. Every composite-only reader has that problem; ImageMagick probably does too (inferred, not tested).
- The `magick --version` fallback and the `imagemagick` field in `ServerBuildVersions` would need updating.

## Other findings

- **The ImageMagick pin is stale.** 7.1.2-21 is from 2026-04-21; 7.1.2-37 shipped 2026-12-06. The pin was last bumped in base-images #334 on 2026-05-07. `git log 7.1.2-21..main` has 312 subjects referencing GHSA advisories, several of them in `coders/tiff.c`. Whichever option is chosen, this should be bumped.
- `liblqr-1-0` and `libopenexr` are installed in prod, but no ImageMagick binary links them: there is no exr coder and the Core does not use lqr. Inferred from NEEDED only; something else might use them.

## Files in this directory

This directory holds the report and what you need to reproduce it. The lab itself was not kept: the extracted image, builds and samples were in a sloppod pod under `/workspace/work`. The scripts still use those paths.

- `scripts/`: setting up and running the lab.
  - `pixi.toml`: the conda-forge environment.
  - `env.sh`, `img`, `imgx`, `vt`: runners for the extracted image and the lab variant.
  - `build-im-minimal.sh`, `build-vips.sh`, `pkg-config-magick-static`, `build-native.sh`: builds.
  - `im-coders-trim.patch`: cuts ImageMagick's coder list to BMP, PSD and TIFF.
  - `gen_tiffs.py`, `gen_tiffs.sh`: synthetic TIFF samples.
  - `compare.sh`, `immich_compare.py`, `sheet.py`: comparisons and render sheets.
- `tools/`:
  - `findload.c`: which loader libvips picks for a path or a buffer.
  - `loadcmp.c`: loads with a named loader and diffs the outputs.
  - `imconvert.c`: decodes with MagickCore alone.
  - `rustprobe/`: decodes the BMP and PSD samples with Rust crates.
- `native_core/spike_decode.rs`: copy this into `immich/native/crates/native_core/examples/` to decode through Immich's own pipeline.
- `results/`: raw outputs. `results-immich-tiff.tsv` is the main table for point 3.
- `renders/`: side-by-side sheets, magickload on the left and tiffload on the right.

The samples came from Pillow `Tests/images`, psd-tools `tests/psd_files` and immich-app/test-assets `formats/`. They are not copied here.
