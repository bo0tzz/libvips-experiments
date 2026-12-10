"""Tile the *.side.png outputs (left: ImageMagick today, right: tiffload) into labelled sheets."""
import glob, os, sys
from PIL import Image, ImageDraw
d = sys.argv[1]; files = sorted(glob.glob(f"{d}/*.side.png"))
W, H = 600, 260
for k in range(0, len(files), 8):
    sheet = Image.new("RGB", (W * 2, (H + 20) * 4), "white"); dr = ImageDraw.Draw(sheet)
    for i, f in enumerate(files[k:k + 8]):
        im = Image.open(f).convert("RGB"); im.thumbnail((W - 10, H))
        x, y = (i % 2) * W, (i // 2) * (H + 20)
        sheet.paste(im, (x, y + 18)); dr.text((x + 2, y + 2), os.path.basename(f)[:-9] + "   [left: magickload | right: tiffload]", fill="black")
    sheet.save(f"{d}/sheet{k // 8}.png")
print(len(files))
