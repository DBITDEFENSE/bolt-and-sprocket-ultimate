#!/usr/bin/env python
"""T-337: a before/after sheet: every frame name found in both folders, BEFORE left and AFTER right (640x360 each),
the name and both mean lumas on top. A frame missing from <before> is looked up in the extra folders (in order).

    python -I tools/pair_sheet.py <before_dir> <after_dir> <out.jpg> [--extra=<dir>,<dir>] [--only=a,b]
"""
import os
import sys

import numpy as np
from PIL import Image, ImageDraw


def mean_luma(im):
    a = np.asarray(im.convert("RGB"), dtype=np.float32)
    return float((0.2126 * a[..., 0] + 0.7152 * a[..., 1] + 0.0722 * a[..., 2]).mean())


def main(argv):
    before, after, out = argv[0], argv[1], argv[2]
    extra = []
    only = []
    for a in argv[3:]:
        if a.startswith("--extra="):
            extra = [x for x in a[8:].split(",") if x]
        elif a.startswith("--only="):
            only = [x for x in a[7:].split(",") if x]
    names = sorted(n for n in os.listdir(after) if n.endswith(".png") and n != "zombie_crops.png")
    if only:
        names = [n for n in names if n[:-4].split("_", 1)[-1] in only]
    rows = []
    for n in names:
        src = None
        for d in extra + [before]:
            if os.path.exists(os.path.join(d, n)):
                src = os.path.join(d, n)
                break
        if src is None:
            continue
        b = Image.open(src).convert("RGB")
        a = Image.open(os.path.join(after, n)).convert("RGB")
        rows.append((n[:-4], b.resize((640, 360)), a.resize((640, 360)), mean_luma(b), mean_luma(a)))
    sheet = Image.new("RGB", (1290, 384 * max(1, len(rows))), (16, 16, 18))
    d = ImageDraw.Draw(sheet)
    for i, (n, b, a, mb, ma) in enumerate(rows):
        y = i * 384
        d.text((6, y + 5), "%s   BEFORE mean %.0f   ->   AFTER mean %.0f" % (n, mb, ma), fill=(235, 235, 235))
        sheet.paste(b, (0, y + 22))
        sheet.paste(a, (650, y + 22))
    sheet.save(out, quality=88)
    print(out, len(rows))
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
