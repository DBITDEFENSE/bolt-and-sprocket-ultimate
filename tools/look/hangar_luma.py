#!/usr/bin/env python
"""T-336: mean luma (Rec. 709, 0..255, on the sRGB values as saved) of every PNG in one or two capture folders.

    python -I tools/look/hangar_luma.py <dir>                 one column
    python -I tools/look/hangar_luma.py <before_dir> <after_dir> [--md]   before / after / delta, paired by file name

Self-contained (Pillow + numpy). Also prints the share of near-black pixels (luma < 16), which is what "too dark"
looks like when the mean is held up by a few bright lamps.
"""
import os
import sys

import numpy as np
from PIL import Image


def stats(path):
    a = np.asarray(Image.open(path).convert("RGB"), dtype=np.float32)
    y = 0.2126 * a[..., 0] + 0.7152 * a[..., 1] + 0.0722 * a[..., 2]
    return float(y.mean()), float((y < 16.0).mean() * 100.0)


def pngs(d):
    return sorted(f for f in os.listdir(d) if f.lower().endswith(".png"))


def main(argv):
    md = "--md" in argv
    dirs = [a for a in argv if not a.startswith("--")]
    if len(dirs) == 1:
        for f in pngs(dirs[0]):
            m, b = stats(os.path.join(dirs[0], f))
            print("%-32s %6.1f  black %5.1f%%" % (f[:-4], m, b))
        return 0
    a_dir, b_dir = dirs[0], dirs[1]
    names = sorted(set(pngs(a_dir)) | set(pngs(b_dir)))
    if md:
        print("| view | before | after | change | black % before | black % after |")
        print("|---|---:|---:|---:|---:|---:|")
    for f in names:
        pa, pb = os.path.join(a_dir, f), os.path.join(b_dir, f)
        sa = stats(pa) if os.path.exists(pa) else (float("nan"), float("nan"))
        sb = stats(pb) if os.path.exists(pb) else (float("nan"), float("nan"))
        if md:
            print("| %s | %.1f | %.1f | %+.1f | %.1f | %.1f |" % (f[:-4], sa[0], sb[0], sb[0] - sa[0], sa[1], sb[1]))
        else:
            print("%-32s %6.1f -> %6.1f (%+6.1f)  black %5.1f%% -> %5.1f%%" % (f[:-4], sa[0], sb[0], sb[0] - sa[0], sa[1], sb[1]))
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
