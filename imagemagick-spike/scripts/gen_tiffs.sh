#!/bin/bash
# Extra samples made with libtiff's tiffcp (run in the pixi env, from samples/tiff)
set -e
tiffcp -c jpeg:90 -r 16 rgb8_none.tif rgb8_jpeg_ycbcr.tif          # tiffcp default: YCbCr 2x2 subsampled
tiffcp -c jpeg:r:90 -r 16 rgb8_none.tif rgb8_jpeg_rgb.tif           # JPEG, raw RGB colour
tiffcp -c jpeg:90 -t -w 256 -l 256 rgb8_none.tif rgb8_jpeg_tiled.tif
tiffcp -c jpeg:90 -r 16 cmyk8_icc.tif cmyk8_icc_jpeg.tif
tiffcp -c jpeg:90 -r 16 gray8.tif gray8_jpeg.tif
tiffcp -c g4 bilevel_none.tif bilevel_g4.tif
tiffcp -c lzw -8 rgb8_none.tif rgb8_bigtiff_lzw.tif
tiffcp -c jpeg:90 -r 16 orient6.tif orient6_jpeg.tif
