#!/usr/bin/env python
"""T-337 (UPDATE 23 section 7): night luma as a Markdown table.

Per frame: mean display luma (Rec. 709 weights on the 8-bit sRGB values, 0-255: the docs/ART_BIBLE.md section 3
scale, the same measure as tools/look/luma_stats.py), the 5th / 50th / 95th percentiles (the bible's floor / median /
ceiling) and the share of pixels under 16 (crushed). The whole 1280x720 frame (the u23_nights cameras shoot with
the HUD off); --crop=hud measures the centre 84% x 76% like luma_stats.py.

For a `<name>_z20.png` next to its `<name>.png` (the same view with one standing zombie 20 m out) it also reports the
zombie: the pixels that changed between the two frames (|delta luma| > 10, cleaned of single-pixel grain), their
count, their mean luma in the zombie frame and in the empty frame (what the zombie stands in front of) and the
difference (the bible's readability rule: at least 12 levels).

    python -I tools/luma_table.py <dir> [--crop=hud] [--json=<out>]
    python -I tools/luma_table.py --compare <before_dir|json> <after_dir|json> [--names=a,b]
"""
import json
import os
import sys

import numpy as np
from PIL import Image


def luma(path, crop=""):
    im = Image.open(path).convert("RGB")
    if crop == "hud":
        w, h = im.size
        im = im.crop((int(w * 0.08), int(h * 0.10), int(w * 0.92), int(h * 0.86)))
    a = np.asarray(im, dtype=np.float32)
    return 0.2126 * a[..., 0] + 0.7152 * a[..., 1] + 0.0722 * a[..., 2]


def stats(y):
    f = y.ravel()
    return {"mean": round(float(f.mean()), 1), "p5": round(float(np.percentile(f, 5)), 1),
            "p50": round(float(np.percentile(f, 50)), 1), "p95": round(float(np.percentile(f, 95)), 1),
            "crushed": round(100.0 * float((f < 16.0).mean()), 1)}


def zombie(y_with, y_without, box=None):
    if box is not None:
        # the capture saved where the zombie stands (<name>.json): only that rectangle (grown a little) counts, so the
        # falling snow, the clouds and the searchlights elsewhere in the frame do not
        h, w = y_with.shape
        x0, y0, x1, y1 = box
        pad = max(4, int((x1 - x0) * 0.25))
        x0, y0, x1, y1 = max(0, x0 - pad), max(0, y0 - pad), min(w, x1 + pad), min(h, y1 + pad)
        if x1 <= x0 or y1 <= y0:
            return {"z_px": 0, "z_luma": None, "z_bg": None, "z_delta": None}
        r = zombie(y_with[y0:y1, x0:x1], y_without[y0:y1, x0:x1])
        r["z_box"] = [x0, y0, x1, y1]
        return r
    d = np.abs(y_with - y_without) > 6.0
    # keep a pixel only when most of its 3x3 neighbourhood changed too (grain and fog noise are single pixels)
    n = np.zeros(d.shape, dtype=np.int32)
    for dy in (-1, 0, 1):
        for dx in (-1, 0, 1):
            n += np.roll(np.roll(d, dy, 0), dx, 1)
    m = d & (n >= 6)
    px = int(m.sum())
    if px < 30:
        return {"z_px": px, "z_luma": None, "z_bg": None, "z_delta": None}
    zl = float(y_with[m].mean())
    bl = float(y_without[m].mean())
    return {"z_px": px, "z_luma": round(zl, 1), "z_bg": round(bl, 1), "z_delta": round(zl - bl, 1)}


def collect(src, crop=""):
    if src.endswith(".json"):
        return json.load(open(src))
    out = {}
    names = sorted(n for n in os.listdir(src) if n.lower().endswith(".png"))
    ys = {}
    for n in names:
        k = os.path.splitext(n)[0]
        ys[k] = luma(os.path.join(src, n), crop)
        out[k] = stats(ys[k])
    for k in list(out):
        if k.endswith("_z20"):
            base = k[:-4]
            # the capture prefixes NN_ to every name: match the base view by its name without the index
            cand = [b for b in ys if b.split("_", 1)[-1] == base.split("_", 1)[-1] and not b.endswith("_z20")]
            if cand:
                bj = os.path.join(src, k + ".json")
                box = None
                if os.path.exists(bj):
                    uv = json.load(open(bj)).get("box_uv")
                    if uv:
                        h, w = ys[k].shape
                        box = [int(uv[0] * w), int(uv[1] * h), int(round(uv[2] * w)) + 1, int(round(uv[3] * h)) + 1]
                out[k].update(zombie(ys[k], ys[cand[0]], box))
    return out


def fmt_row(k, v):
    z = ""
    if "z_px" in v:
        z = " | %s px, %s on %s (%+.0f)" % (v["z_px"], v["z_luma"], v["z_bg"], v["z_delta"]) if v.get("z_delta") is not None else " | not found (%s px)" % v["z_px"]
    return "| %s | %.0f | %.0f | %.0f | %.0f | %.1f%s |" % (k, v["mean"], v["p5"], v["p50"], v["p95"], v["crushed"], z if z else " | ")


def main(argv):
    crop = "hud" if "--crop=hud" in argv else ""
    if argv and argv[0] == "--compare":
        a, b = collect(argv[1], crop), collect(argv[2], crop)
        print("| frame | mean | p5 | p50 | p95 | crushed % | zombie delta |\n|---|---|---|---|---|---|---|")
        for k in sorted(set(a) & set(b)):
            x, y = a[k], b[k]
            zd = ""
            if "z_px" in x or "z_px" in y:
                zd = "%s -> %s" % (x.get("z_delta"), y.get("z_delta"))
            print("| %s | %.0f -> %.0f | %.0f -> %.0f | %.0f -> %.0f | %.0f -> %.0f | %.1f -> %.1f | %s |" % (
                k, x["mean"], y["mean"], x["p5"], y["p5"], x["p50"], y["p50"], x["p95"], y["p95"], x["crushed"], y["crushed"], zd))
        return 0
    s = collect(argv[0], crop)
    js = [x for x in argv[1:] if x.startswith("--json=")]
    if js:
        json.dump(s, open(js[0][7:], "w"), indent=1)
    print("| frame | mean | p5 | p50 | p95 | crushed % | zombie 20 m: px, luma on ground (delta) |\n|---|---|---|---|---|---|---|")
    for k, v in s.items():
        print(fmt_row(k, v))
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
