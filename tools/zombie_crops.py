#!/usr/bin/env python
"""T-337: a contact sheet of the u23_nights zombie-at-20-m pairs, each the empty frame and the zombie frame side by
side, cropped round the zombie's box (<name>.json from the capture) and enlarged 3x, the box outlined. For looking,
next to tools/luma_table.py's numbers.

    python -I tools/zombie_crops.py <dir> <out.png>
"""
import json
import os
import sys

from PIL import Image, ImageDraw


def main(src, out):
    names = sorted(n[:-5] for n in os.listdir(src) if n.endswith("_z20.json"))
    rows = []
    for z in names:
        want = z.split("_", 1)[-1][:-4]
        base = [n[:-4] for n in os.listdir(src) if n.endswith(".png") and n[:-4].split("_", 1)[-1] == want]
        if not base:
            continue
        a = Image.open(os.path.join(src, base[0] + ".png")).convert("RGB")
        b = Image.open(os.path.join(src, z + ".png")).convert("RGB")
        uv = json.load(open(os.path.join(src, z + ".json")))["box_uv"]
        w, h = b.size
        bx = [int(uv[0] * w), int(uv[1] * h), int(uv[2] * w) + 1, int(uv[3] * h) + 1]
        cx, cy = (bx[0] + bx[2]) // 2, (bx[1] + bx[3]) // 2
        crop = (cx - 80, cy - 45, cx + 80, cy + 45)
        d = ImageDraw.Draw(b)
        d.rectangle([bx[0] - 3, bx[1] - 3, bx[2] + 3, bx[3] + 3], outline=(255, 0, 255))
        rows.append((z, a.crop(crop).resize((480, 270), Image.NEAREST), b.crop(crop).resize((480, 270), Image.NEAREST)))
    sheet = Image.new("RGB", (960, 290 * max(1, len(rows))), (20, 20, 20))
    dr = ImageDraw.Draw(sheet)
    for i, (z, a, b) in enumerate(rows):
        sheet.paste(a, (0, i * 290 + 20))
        sheet.paste(b, (480, i * 290 + 20))
        dr.text((4, i * 290 + 4), z + "  (left: empty, right: the zombie, its box in magenta)", fill=(230, 230, 230))
    sheet.save(out)
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1], sys.argv[2]))
