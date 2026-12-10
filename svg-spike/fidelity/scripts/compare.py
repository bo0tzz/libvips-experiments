"""Compares the two renderers' PNGs (and each against a reference PNG, when one exists).

Usage: python -I compare.py <out-dir> <svg-root> <categories-json>

Both images are flattened onto white, the smaller is resized to the larger's size when the
sizes differ (the size difference itself is reported), and the score is the share of pixels whose
largest channel difference is over 40/255, the level at which a difference is visible at a glance.
Reference comparisons and the "_thumb" score are taken at 100 px wide.
Writes <out-dir>/compare.jsonl and prints a per-category summary.
"""

import json
import os
import sys

import pyvips

out, root, cats = sys.argv[1], sys.argv[2], json.loads(sys.argv[3])
THRESHOLD = 40


def load(path):
    if not os.path.exists(path):
        return None
    image = pyvips.Image.new_from_file(path)
    if image.bands == 2 or image.bands == 4:
        image = image.flatten(background=255)
    if image.bands == 1:
        image = image.bandjoin([image, image])
    if image.bands > 3:
        image = image[0:3]
    return image.cast("uchar")


def diff(a, b, thumb=None):
    if a is None or b is None:
        return None
    if thumb:
        # Both brought to a thumbnail of `thumb` pixels wide first, so edge antialiasing and the
        # reference being rendered at another scale stop counting; what is left is visible at
        # thumbnail size.
        a = a.resize(thumb / a.width, vscale=thumb / a.height)
        b = b.resize(thumb / b.width, vscale=thumb / b.height)
    same_size = a.width == b.width and a.height == b.height
    if not same_size:
        b = b.resize(a.width / b.width, vscale=a.height / b.height)
    d = (a.cast("int") - b.cast("int")).abs()
    d = d[0].maxpair(d[1]).maxpair(d[2])
    over = (d > THRESHOLD).avg() / 255 * 100
    return {"pct_over": round(over, 2), "same_size": same_size}


rows = []
with open(os.path.join(out, "renders.jsonl")) as f:
    renders = [json.loads(line) for line in f if line.strip()]
by_file = {}
for r in renders:
    by_file.setdefault(os.path.relpath(r["file"], root), {})[r["renderer"]] = r

for rel, rs in sorted(by_file.items()):
    stem = rel[:-4]
    a = load(os.path.join(out, "resvg", stem + ".png")) if rs.get("resvg", {}).get("ok") else None
    b = load(os.path.join(out, "rsvg", stem + ".png")) if rs.get("rsvg", {}).get("ok") else None
    ref = load(os.path.join(root, stem + ".png")) or load(os.path.join(root, stem + "-ref.png"))
    category = next((c for c, prefixes in cats.items() if any(rel.startswith(p) for p in prefixes)), "other")
    rows.append({
        "file": rel,
        "category": category,
        "resvg_ok": a is not None,
        "rsvg_ok": b is not None,
        "resvg_error": rs.get("resvg", {}).get("error"),
        "rsvg_error": rs.get("rsvg", {}).get("error"),
        "resvg_size": rs.get("resvg", {}).get("out"),
        "rsvg_size": rs.get("rsvg", {}).get("out"),
        "between": diff(a, b),
        "between_thumb": diff(a, b, 100),
        "resvg_vs_ref": diff(ref, a, 100),
        "rsvg_vs_ref": diff(ref, b, 100),
    })

with open(os.path.join(out, "compare.jsonl"), "w") as f:
    for row in rows:
        f.write(json.dumps(row) + "\n")


def summary(rows):
    n = len(rows)
    def share(pred):
        return sum(1 for r in rows if pred(r))
    close = lambda key: lambda r: r[key] is not None and r[key]["pct_over"] < 1
    return {
        "files": n,
        "resvg_failed": share(lambda r: not r["resvg_ok"]),
        "rsvg_failed": share(lambda r: not r["rsvg_ok"]),
        "renderers_agree(<1%)": share(close("between")),
        "agree_at_100px(<1%)": share(close("between_thumb")),
        "renderers_differ(>=5%)": share(lambda r: r["between"] is not None and r["between"]["pct_over"] >= 5),
        "size_differs": share(lambda r: r["between"] is not None and not r["between"]["same_size"]),
        "resvg_matches_ref": share(close("resvg_vs_ref")),
        "rsvg_matches_ref": share(close("rsvg_vs_ref")),
    }


cats_seen = sorted({r["category"] for r in rows})
table = {c: summary([r for r in rows if r["category"] == c]) for c in cats_seen}
table["ALL"] = summary(rows)
cols = list(table["ALL"].keys())
print("| category | " + " | ".join(cols) + " |")
print("|---" * (len(cols) + 1) + "|")
for c, s in table.items():
    print(f"| {c} | " + " | ".join(str(s[k]) for k in cols) + " |")
