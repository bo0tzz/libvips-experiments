"""Decode each sample through Immich's own pipeline (native_core Bitmap::decode -> rgba(), via the
spike_decode example) twice: with the current base image's libvips (TIFF -> magickload) and with
the lab variant (TIFF -> tiffload). Compare the 8-bit sRGB outputs, write side-by-side PNGs of the
ones that differ, and print a TSV row per sample.

Run with the lab python:  pixi run python -I immich_compare.py OUTDIR files...
"""
import os
import resource
import subprocess
import sys

import numpy as np
from PIL import Image

BIN = "/workspace/work/lab/build/native-target/release/examples/spike_decode"
RUNNERS = {"im": ["/workspace/work/bin/imgx", BIN], "tif": ["/workspace/work/bin/vt", BIN]}
out = sys.argv[1]
os.makedirs(out, exist_ok=True)


def cap():
    resource.setrlimit(resource.RLIMIT_AS, (2_500_000_000, 2_500_000_000))


def run(which, path, dest):
    env = dict(os.environ)
    env.pop("SPIKE_LENIENT", None)
    r = subprocess.run(RUNNERS[which] + [path, dest], capture_output=True, text=True, env=env, preexec_fn=cap)
    if r.returncode == 0:
        return "ok", r.stdout.strip()
    strict_err = (r.stdout + r.stderr).strip().replace("\n", " ")[:160]
    env["SPIKE_LENIENT"] = "1"
    r = subprocess.run(RUNNERS[which] + [path, dest], capture_output=True, text=True, env=env, preexec_fn=cap)
    if r.returncode == 0:
        return "lenient-only", strict_err
    return "FAIL", strict_err


def read_pam(p):
    data = open(p, "rb").read()
    head, _, body = data.partition(b"ENDHDR\n")
    f = dict(line.split(b" ", 1) for line in head.split(b"\n")[1:] if b" " in line)
    w, h = int(f[b"WIDTH"]), int(f[b"HEIGHT"])
    return np.frombuffer(body, np.uint8).reshape(h, w, 4)


print("sample\tIM(today)\ttiffload\tresult\tdetail")
for path in sys.argv[2:]:
    name = os.path.splitext(os.path.basename(path))[0]
    res = {}
    for which in ("im", "tif"):
        dest = f"{out}/{name}.{which}.pam"
        if os.path.exists(dest):
            os.remove(dest)
        res[which] = run(which, path, dest)
    a, b = res["im"], res["tif"]
    detail = ""
    if os.path.exists(f"{out}/{name}.im.pam") and os.path.exists(f"{out}/{name}.tif.pam"):
        A, B = read_pam(f"{out}/{name}.im.pam"), read_pam(f"{out}/{name}.tif.pam")
        if A.shape != B.shape:
            result = "DIFF dims"
            detail = f"{A.shape[1]}x{A.shape[0]} vs {B.shape[1]}x{B.shape[0]}"
        else:
            d = np.abs(A.astype(np.int16) - B.astype(np.int16))
            mean, mx = d[..., :3].mean(), d[..., :3].max()
            amax = d[..., 3].max()
            result = "same" if mean < 0.5 and mx <= 8 and amax <= 1 else "DIFF pixels"
            detail = f"{A.shape[1]}x{A.shape[0]} rgb mean={mean:.2f} max={mx} alpha_max={amax}"
            detail += f" avgIM={A[..., :3].mean():.0f} avgTIF={B[..., :3].mean():.0f}"
        if result != "same":
            ia, ib = Image.fromarray(A), Image.fromarray(B)
            s = Image.new("RGBA", (ia.width + ib.width + 10, max(ia.height, ib.height)), (255, 255, 255, 255))
            s.paste(ia, (0, 0))
            s.paste(ib, (ia.width + 10, 0))
            s.thumbnail((1400, 700))
            s.save(f"{out}/{name}.side.png")
    else:
        result = "only one loads" if (a[0] == "FAIL") != (b[0] == "FAIL") else ("both fail" if a[0] == "FAIL" else "?")
        if a[0] == "FAIL" and b[0] != "FAIL":
            Image.fromarray(read_pam(f"{out}/{name}.tif.pam")).save(f"{out}/{name}.tifonly.png")
        if b[0] == "FAIL" and a[0] != "FAIL":
            Image.fromarray(read_pam(f"{out}/{name}.im.pam")).save(f"{out}/{name}.imonly.png")
    fmt = lambda r: r[0] if r[0] == "ok" else f"{r[0]}: {r[1]}"
    print(f"{name}\t{fmt(a)}\t{fmt(b)}\t{result}\t{detail}", flush=True)
