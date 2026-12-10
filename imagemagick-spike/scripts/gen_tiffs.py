"""Generate a varied set of synthetic TIFF samples (run with the lab's python: pixi run python -I gen_tiffs.py OUTDIR).

Every sample is the same 640x480 scene (gradients + colour patches) so the loaders can be compared
pixel by pixel. JPEG-in-TIFF, YCbCr and some re-encodes are made afterwards with libtiff's tiffcp
(see gen_tiffs.sh).
"""
import os
import sys

import numpy as np
import tifffile

out = sys.argv[1]
os.makedirs(out, exist_ok=True)
PROF = "/workspace/work/lab/src/libvips/libvips/colour/profiles"
p3 = open(f"{PROF}/p3.icm", "rb").read()
cmyk_icc = open(f"{PROF}/cmyk.icm", "rb").read()
srgb = open(f"{PROF}/sRGB.icm", "rb").read()

W, H = 640, 480
y, x = np.mgrid[0:H, 0:W].astype(np.float64)
r = x / (W - 1)
g = y / (H - 1)
b = 1 - (x + y) / (W + H - 2)
rgbf = np.stack([r, g, b], -1)
# colour patches
patches = [(1, 0, 0), (0, 1, 0), (0, 0, 1), (1, 1, 0), (0, 1, 1), (1, 0, 1), (1, 1, 1), (0, 0, 0)]
for i, c in enumerate(patches):
    rgbf[20:80, 20 + i * 70:80 + i * 70] = c
# asymmetric marker (top-left) so orientation mistakes are visible
rgbf[100:140, 20:200] = (1, 0.5, 0)
alpha = np.clip(x / (W - 1) * 1.2, 0, 1)
grayf = (0.2126 * rgbf[..., 0] + 0.7152 * rgbf[..., 1] + 0.0722 * rgbf[..., 2])


def q(a, bits):
    return np.round(a * (2**bits - 1)).astype({8: np.uint8, 16: np.uint16, 32: np.uint32}[bits])


rgb8, rgb16, rgb32 = q(rgbf, 8), q(rgbf, 16), q(rgbf, 32)
rgba8 = np.dstack([rgb8, q(alpha, 8)])
rgba16 = np.dstack([rgb16, q(alpha, 16)])
gray8, gray16 = q(grayf, 8), q(grayf, 16)
k = 1 - rgbf.max(-1)
cmyf = np.where(k[..., None] < 1, (1 - rgbf - k[..., None]) / np.maximum(1 - k[..., None], 1e-9), 0)
cmyk8 = q(np.dstack([cmyf, k]), 8)
cmyk16 = q(np.dstack([cmyf, k]), 16)


def w(name, data, **kw):
    tifffile.imwrite(f"{out}/{name}.tif", data, **kw)


w("rgb8_none", rgb8, photometric="rgb")
w("rgb8_lzw", rgb8, photometric="rgb", compression="lzw")
w("rgb8_lzw_pred", rgb8, photometric="rgb", compression="lzw", predictor=True)
w("rgb8_deflate", rgb8, photometric="rgb", compression="adobe_deflate")
w("rgb8_packbits", rgb8, photometric="rgb", compression="packbits")
w("rgb8_zstd", rgb8, photometric="rgb", compression="zstd")
w("rgb8_lzma", rgb8, photometric="rgb", compression="lzma")
w("rgb8_webp", rgb8, photometric="rgb", compression="webp")
w("rgb8_planar", rgb8, photometric="rgb", planarconfig="separate")
w("rgb8_bigendian", rgb8, photometric="rgb", byteorder=">")
w("rgb8_bigtiff", rgb8, photometric="rgb", bigtiff=True)
w("rgb8_tiled", rgb8, photometric="rgb", tile=(256, 256), compression="adobe_deflate")
w("rgb16_none", rgb16, photometric="rgb")
w("rgb16_deflate_pred", rgb16, photometric="rgb", compression="adobe_deflate", predictor=True)
w("rgb16_bigendian", rgb16, photometric="rgb", byteorder=">")
w("rgb32_uint", rgb32, photometric="rgb")
w("rgb32_float", rgbf.astype(np.float32), photometric="rgb")
w("rgb32_float_hdr", (rgbf * 4).astype(np.float32), photometric="rgb")
w("rgb16_float", rgbf.astype(np.float16), photometric="rgb")
w("rgb64_float", rgbf.astype(np.float64), photometric="rgb")
w("gray8", gray8, photometric="minisblack")
w("gray16", gray16, photometric="minisblack")
w("gray32_float", grayf.astype(np.float32), photometric="minisblack")
w("gray8_miniswhite", 255 - gray8, photometric="miniswhite")
w("bilevel_none", (gray8 > 127), photometric="minisblack")
pal = np.zeros((3, 256), np.uint16)
pal[0] = np.linspace(0, 65535, 256)
pal[1] = np.linspace(65535, 0, 256)
pal[2] = 32768
w("palette8", gray8, photometric="palette", colormap=pal)
# alpha: unassociated (ExtraSamples=2) and associated / premultiplied (ExtraSamples=1)
w("rgba8_unassoc", rgba8, photometric="rgb", extrasamples=["unassalpha"])
pre = rgba8.astype(np.float64)
pre[..., :3] = np.round(pre[..., :3] * pre[..., 3:] / 255)
w("rgba8_assoc", pre.astype(np.uint8), photometric="rgb", extrasamples=["assocalpha"])
w("rgba16_unassoc", rgba16, photometric="rgb", extrasamples=["unassalpha"])
w("graya8", np.dstack([gray8, q(alpha, 8)]), photometric="minisblack", extrasamples=["unassalpha"])
w("rgb8_extra_unspecified", np.dstack([rgb8, q(alpha, 8)]), photometric="rgb", extrasamples=["unspecified"])
# ICC
w("rgb8_icc_p3", rgb8, photometric="rgb", iccprofile=p3)
w("rgb16_icc_p3", rgb16, photometric="rgb", iccprofile=p3)
w("rgb8_icc_srgb", rgb8, photometric="rgb", iccprofile=srgb)
w("rgbf_icc_p3", rgbf.astype(np.float32), photometric="rgb", iccprofile=p3)
w("cmyk8", cmyk8, photometric="separated")
w("cmyk8_icc", cmyk8, photometric="separated", iccprofile=cmyk_icc)
w("cmyk16_icc", cmyk16, photometric="separated", iccprofile=cmyk_icc)
w("cmyka8_icc", np.dstack([cmyk8, q(alpha, 8)]), photometric="separated", iccprofile=cmyk_icc,
  extrasamples=["unassalpha"])
# orientation tag (274) 1..8
for o in range(1, 9):
    w(f"orient{o}", rgb8, photometric="rgb", extratags=[(274, "H", 1, o, True)])
# multi-page: three different pages
with tifffile.TiffWriter(f"{out}/multipage3.tif") as t:
    t.write(rgb8, photometric="rgb")
    t.write(rgb8[::2, ::2][:, ::-1].copy(), photometric="rgb")
    t.write(gray8[:100, :100].copy(), photometric="minisblack")
# multi-page, same size (an "animation"/stack)
with tifffile.TiffWriter(f"{out}/multipage_samesize.tif") as t:
    for i in range(3):
        t.write(np.roll(rgb8, i * 50, axis=1), photometric="rgb")
# thumbnail first, then the real image (reduced-resolution subfile type on page 0)
with tifffile.TiffWriter(f"{out}/thumb_first.tif") as t:
    t.write(rgb8[::8, ::8].copy(), photometric="rgb", subfiletype=1)
    t.write(rgb8, photometric="rgb")
# pyramidal, SubIFD style (tifffile/OME/GDAL COG-like)
with tifffile.TiffWriter(f"{out}/pyramid_subifd.tif") as t:
    t.write(rgb8, photometric="rgb", tile=(128, 128), subifds=2, compression="adobe_deflate")
    t.write(rgb8[::2, ::2].copy(), photometric="rgb", tile=(128, 128), subfiletype=1, compression="adobe_deflate")
    t.write(rgb8[::4, ::4].copy(), photometric="rgb", tile=(128, 128), subfiletype=1, compression="adobe_deflate")
# pyramidal, page style (each level a page, as libvips tiffsave pyramid=true writes)
with tifffile.TiffWriter(f"{out}/pyramid_pages.tif") as t:
    t.write(rgb8, photometric="rgb", tile=(128, 128), compression="adobe_deflate")
    t.write(rgb8[::2, ::2].copy(), photometric="rgb", tile=(128, 128), subfiletype=1, compression="adobe_deflate")
    t.write(rgb8[::4, ::4].copy(), photometric="rgb", tile=(128, 128), subfiletype=1, compression="adobe_deflate")
# big image to look at memory/time (8000x6000 rgb8 deflate tiled)
big = np.tile(rgb8, (13, 13, 1))[:6000, :8000]
w("big_8000x6000_tiled", big, photometric="rgb", tile=(256, 256), compression="adobe_deflate", bigtiff=False)
w("big_8000x6000_strips", big, photometric="rgb", compression="lzw")
print("ok")
