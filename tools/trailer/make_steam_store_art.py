#!/usr/bin/env python3
"""Steam store art (Dec 2026) from the in-engine trailer recordings + the menu wordmark.
  tools/venv python -I tools/trailer/make_steam_store_art.py
Input:  build/steam_trailers/store/cand/NN_*.png (frames pulled from build/steam_trailers/src/<run>/<shot>.mp4)
Output: build/steam_trailers/store/  screenshots/ss_NN.png (1920x1080), capsule_header_920x430.png, capsule_small_462x174.png,
        capsule_main_1232x706.png, capsule_vertical_748x896.png, library_capsule_600x900.png, library_header_920x430.png,
        library_hero_3840x1240.png (no text, Steam's rule), library_logo.png (transparent)."""
import glob
import os
import sys

from PIL import Image, ImageDraw, ImageEnhance, ImageFilter, ImageFont

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import cards  # noqa: E402

ROOT = os.path.dirname(os.path.dirname(HERE))
S = os.path.join(ROOT, "build", "steam_trailers", "store")
WORDMARK = os.path.join(ROOT, "gravelight", "ui", "wordmark", "claude_zombies.png")
SUB = ""
SCREENS = ["01", "16", "04", "08", "23", "19", "18", "20", "12", "22"]   # candidate numbers, in store order
KEY = "23"          # the horde at the church: the key art
TALL = "08"         # the V2 tower: the tall art


def cand(n):
    return Image.open(glob.glob(os.path.join(S, "cand", n + "_*.png"))[0]).convert("RGB")


def cover(img, w, h, fx=0.5, fy=0.5):
    """Scale to cover w x h, crop around (fx, fy)."""
    s = max(w / img.width, h / img.height)
    im = img.resize((round(img.width * s), round(img.height * s)), Image.LANCZOS)
    x = int((im.width - w) * fx)
    y = int((im.height - h) * fy)
    return im.crop((x, y, x + w, y + h))


def grade(im):
    im = ImageEnhance.Contrast(im).enhance(1.12)
    im = ImageEnhance.Color(im).enhance(1.05)
    w, h = im.size
    v = Image.new("L", (w, h), 0)
    ImageDraw.Draw(v).ellipse((-w * 0.25, -h * 0.35, w * 1.25, h * 1.35), fill=255)
    v = v.filter(ImageFilter.GaussianBlur(min(w, h) * 0.18))
    return Image.composite(im, Image.new("RGB", (w, h), (0, 0, 0)), v)


def shade(im, top=0.0, bottom=0.65):
    """Darken toward the bottom (and top) so the logo reads."""
    w, h = im.size
    g = Image.new("L", (1, h))
    for y in range(h):
        t = y / max(1, h - 1)
        g.putpixel((0, y), int(255 * max(top * (1 - t) ** 3, bottom * t ** 1.6)))
    g = g.resize((w, h))
    return Image.composite(Image.new("RGB", (w, h), (0, 0, 0)), im, g)


def logo(im, width_frac, cy_frac, sub=True):
    w, h = im.size
    wm = Image.open(WORDMARK).convert("RGBA")
    lw = int(min(w * width_frac, h * (0.86 if not sub else 0.62) * wm.width / wm.height))
    wm = wm.resize((lw, int(wm.height * lw / wm.width)), Image.LANCZOS)
    base = im.convert("RGBA")
    glow = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    a = wm.split()[3].point(lambda v: int(v * 0.85))
    sh = Image.new("RGBA", wm.size, (0, 0, 0, 255))
    sh.putalpha(a)
    x = (w - lw) // 2
    y = int(h * cy_frac - wm.height / 2)
    glow.alpha_composite(sh, (x, y + max(2, h // 200)))
    base.alpha_composite(glow.filter(ImageFilter.GaussianBlur(max(3, h // 90))))
    base.alpha_composite(wm, (x, y))
    if sub and h >= 300:
        d = ImageDraw.Draw(base)
        size = max(14, int(lw * 0.045))
        cards._spaced(d, (w / 2, y + wm.height + size * 0.9), SUB, ImageFont.truetype(cards.TYPE, size), cards.BONE + (235,), max(2, size // 5))
    return base.convert("RGB")


def main():
    os.makedirs(os.path.join(S, "screenshots"), exist_ok=True)
    for i, n in enumerate(SCREENS, 1):
        cand(n).save(os.path.join(S, "screenshots", "ss_%02d.png" % i))
    key, tall = cand(KEY), cand(TALL)
    out = {
        "capsule_header_920x430.png": logo(shade(grade(cover(key, 920, 430, 0.5, 0.45))), 0.62, 0.62),
        "capsule_main_1232x706.png": logo(shade(grade(cover(key, 1232, 706, 0.5, 0.45))), 0.56, 0.66),
        "capsule_small_462x174.png": logo(shade(grade(cover(key, 462, 174, 0.5, 0.4)), 0.0, 0.8), 0.92, 0.5, sub=False),
        "capsule_vertical_748x896.png": logo(shade(grade(cover(tall, 748, 896, 0.5, 0.5)), 0.0, 0.75), 0.86, 0.8),
        "library_capsule_600x900.png": logo(shade(grade(cover(tall, 600, 900, 0.5, 0.5)), 0.0, 0.75), 0.86, 0.8),
        "library_header_920x430.png": logo(shade(grade(cover(key, 920, 430, 0.5, 0.45))), 0.62, 0.62),
        "library_hero_3840x1240.png": grade(cover(key, 3840, 1240, 0.5, 0.42)),
    }
    for name, im in out.items():
        im.save(os.path.join(S, name))
    wm = Image.open(WORDMARK).convert("RGBA")
    wm.resize((1280, int(wm.height * 1280 / wm.width)), Image.LANCZOS).save(os.path.join(S, "library_logo.png"))
    # one preview sheet
    names = list(out) + ["library_logo.png"]
    sheet = Image.new("RGB", (1840, 1500), (24, 24, 24))
    x = y = 0
    row_h = 0
    for nm in names:
        im = Image.open(os.path.join(S, nm)).convert("RGBA")
        sc = min(600 / im.width, 440 / im.height)
        im = im.resize((int(im.width * sc), int(im.height * sc)))
        if x + im.width > 1840:
            x, y, row_h = 0, y + row_h + 20, 0
        sheet.paste(im, (x, y), im)
        ImageDraw.Draw(sheet).text((x + 4, y + 4), nm, fill=(255, 255, 0))
        x += im.width + 20
        row_h = max(row_h, im.height)
    sheet.crop((0, 0, 1840, y + row_h)).save(os.path.join(S, "store_art_sheet.jpg"), quality=88)
    print("store art ok:", S)


if __name__ == "__main__":
    main()