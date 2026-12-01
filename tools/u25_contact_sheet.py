#!/usr/bin/env python3
"""T-354: lays the frames of gravelight/tools_src/clip_brass.gd out as one contact sheet per sheet name: a row per frame
rate (30, 60, 144 fps), a column per time after the shot, so the three rates can be compared at a glance.
    python tools/u25_contact_sheet.py <dir with the PNGs> [--scale 0.4]"""
import glob
import os
import re
import sys

from PIL import Image, ImageDraw

d = sys.argv[1]
scale = float(sys.argv[sys.argv.index("--scale") + 1]) if "--scale" in sys.argv else 0.4
files = glob.glob(os.path.join(d, "*_*fps_*.png"))
rx = re.compile(r"(.+)_(\d+)fps_(\d+)\.png")
sheets = {}
for f in files:
    m = rx.match(os.path.basename(f))
    if m:
        sheets.setdefault(m.group(1), {}).setdefault(int(m.group(2)), {})[int(m.group(3))] = f
for name, rows in sheets.items():
    fps_list = sorted(rows)
    times = sorted({t for r in rows.values() for t in r})
    sample = Image.open(next(iter(next(iter(rows.values())).values())))
    w, h = int(sample.width * scale), int(sample.height * scale)
    pad = 28
    sheet = Image.new("RGB", (pad + w * len(times), pad + h * len(fps_list)), (20, 20, 24))
    dr = ImageDraw.Draw(sheet)
    for ci, t in enumerate(times):
        dr.text((pad + ci * w + 4, 6), "%.2f s" % (t / 1000.0), fill=(255, 230, 140))
    for ri, fps in enumerate(fps_list):
        dr.text((4, pad + ri * h + h // 2), "%d" % fps, fill=(255, 230, 140))
        for ci, t in enumerate(times):
            f = rows[fps].get(t)
            if f:
                sheet.paste(Image.open(f).convert("RGB").resize((w, h), Image.LANCZOS), (pad + ci * w, pad + ri * h))
    out = os.path.join(d, "sheet_%s.png" % name)
    sheet.save(out)
    print("wrote", out, sheet.size)
