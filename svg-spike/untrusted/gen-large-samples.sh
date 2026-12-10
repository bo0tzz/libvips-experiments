#!/usr/bin/env bash
# Regenerates the samples too large to commit (and the files outside the sample directory that the
# path-traversal samples point at). Run from this directory; needs libvips' `vips` CLI for the photo.
set -eu
cd "$(dirname "$0")/samples"
S='xmlns="http://www.w3.org/2000/svg" xmlns:xlink="http://www.w3.org/1999/xlink"'
# Targets of image-absolute-path / image-file-url-outside / image-parent-dir / xxe-file. The samples use
# absolute paths under /workspace/work/untrusted/elsewhere; adjust them if you run elsewhere.
mkdir -p ../elsewhere; cp sub/sibling.png ../elsewhere/other-user-photo.png; echo "SECRET-ENTITY" > ../elsewhere/secret-entity.txt
# 100,000 nested groups
{ echo "<svg $S width=\"100\" height=\"100\">"; for i in $(seq 100000); do printf '<g>'; done; echo '<rect width="100" height="100" fill="blue"/>'; for i in $(seq 100000); do printf '</g>'; done; echo '</svg>'; } > deep-nesting-100000.svg
# 1.2 M elements, over both renderers' 1 M limit (54 MB)
{ echo "<svg $S width=\"1000\" height=\"1000\">"; awk 'BEGIN{for(i=0;i<1200000;i++) printf "<rect x=\"%d\" y=\"%d\" width=\"1\" height=\"1\"/>\n", i%1000, int(i/1000)%1000}'; echo '</svg>'; } > many-elements.svg
# gzip bomb: ~1 GB of spaces in a comment
{ printf "<svg $S width=\"100\" height=\"100\"><!--"; head -c 1000000000 /dev/zero | tr '\0' ' '; printf -- '--><rect width="100" height="100"/></svg>'; } | gzip -9 > gzip-bomb.svgz
# 20,000 random paths at 4000x3000 (also used by perf/)
{ echo "<svg $S viewBox=\"0 0 4000 3000\" width=\"4000\" height=\"3000\">"; awk 'BEGIN{srand(1); for(i=0;i<20000;i++){x=rand()*4000;y=rand()*3000; printf "<path d=\"M%.1f %.1f q %.1f %.1f %.1f %.1f t %.1f %.1f\" stroke=\"#%06x\" stroke-width=\"%.1f\" fill=\"none\" opacity=\"0.6\"/>\n",x,y,rand()*200-100,rand()*200-100,rand()*200-100,rand()*200-100,rand()*200-100,rand()*200-100,int(rand()*16777215),rand()*8+1}}'; echo '</svg>'; } > large-20k-paths.svg
cp large-20k-paths.svg ../../perf/samples/
# perf/: a 6000x4000 noise JPEG embedded as base64 (17 MB)
T=$(mktemp -d)
vips gaussnoise $T/noise.v 6000 4000 --sigma 40 --mean 128
vips bandjoin "$T/noise.v $T/noise.v $T/noise.v" $T/noise3.v
vips copy $T/noise3.v "$T/photo.jpg[Q=85]" --interpretation srgb
{ printf "<svg $S width=\"6000\" height=\"4000\"><image width=\"6000\" height=\"4000\" xlink:href=\"data:image/jpeg;base64,"; base64 -w0 $T/photo.jpg; printf '"/></svg>'; } > ../../perf/samples/embedded-photo-6000x4000.svg
rm -rf "$T"
