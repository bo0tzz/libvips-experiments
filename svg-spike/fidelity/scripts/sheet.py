"""Contact sheet of the files where the two renderers differ most, per category.

Usage: python -I sheet.py <out-dir> <svg-root> <per-category> <sheet.png> <list.md>

Each row: reference (if any) | librsvg | resvg, at 160 px, with the file name in the list file.
"""

import json
import os
import sys

import pyvips

out, root, per, sheet, listing = sys.argv[1], sys.argv[2], int(sys.argv[3]), sys.argv[4], sys.argv[5]
rows = [json.loads(line) for line in open(os.path.join(out, "compare.jsonl"))]
cats = {}
for r in rows:
    if r["between"] is not None:
        cats.setdefault(r["category"], []).append(r)

SIZE = 160
blank = pyvips.Image.black(SIZE, SIZE, bands=3) + 128


def tile(path):
    if not os.path.exists(path):
        return blank
    im = pyvips.Image.thumbnail(path, SIZE, height=SIZE)
    if im.hasalpha():
        im = im.flatten(background=255)
    if im.bands == 1:
        im = im.bandjoin([im, im])
    return im.gravity("centre", SIZE, SIZE, extend="white")


tiles, lines = [], ["| # | category | file | % pixels differing (full / 100px) |", "|---|---|---|---|"]
n = 0
for cat in sorted(cats):
    worst = sorted(cats[cat], key=lambda r: -r["between"]["pct_over"])[:per]
    for r in worst:
        stem = r["file"][:-4]
        n += 1
        tiles += [
            tile(os.path.join(root, stem + ".png") if os.path.exists(os.path.join(root, stem + ".png")) else os.path.join(root, stem + "-ref.png")),
            tile(os.path.join(out, "rsvg", stem + ".png")),
            tile(os.path.join(out, "resvg", stem + ".png")),
        ]
        thumb = r.get("between_thumb") or {}
        lines.append(f"| {n} | {cat} | {r['file']} | {r['between']['pct_over']} / {thumb.get('pct_over')} |")

pyvips.Image.arrayjoin(tiles, across=3, shim=4, background=[60]).write_to_file(sheet)
open(listing, "w").write("Rows: reference | librsvg | resvg\n\n" + "\n".join(lines) + "\n")
print(f"{n} rows")
