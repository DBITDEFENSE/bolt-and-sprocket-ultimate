#!/usr/bin/env python3
"""Steam trailers (Dec 2026): two in-engine cuts from the current build, with your own editor, cards and score.
  python -I tools/trailer/make_steam_trailers.py features|suspense|both

features: about 95 s, the gameplay/features trailer (the loop, the arsenal, takedowns, the tank, the V2, the horse and zip
          lines, the jet, the Totenvogel, the four fronts), a plain feature callout over each section.
suspense: about 65 s, the slow-burn trailer, ALL in-engine (the Nov teaser's Higgsfield live-action re-renders are not
          used: Steam wants trailers to show the game, and AI footage would need the AI disclosure).

Sources:  build/steam_trailers/src/<run>/<shot>.mp4    (clip_trailer.tscn on the GPU, build/steam_trailers/record_all.ps1)
          morning/screenshots/u27/trailer/takes/<name>.mp4 + .log   (tools/u27_trailer.py <name> --record, 60 fps)
Outputs:  build/steam_trailers/<name>_1080p.mp4 (Steam upload), <name>_720p.mp4, <name>_sheet.jpg, <name>_edit.json
The wordmark on the title card is WORD below: change it in one place when the public name changes.
"""
from __future__ import annotations

import json
import os
import re
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import cards                                  # noqa: E402
import edit as E                              # noqa: E402
import trailer_audio as TA                    # noqa: E402
import steam_suspense_audio as SA             # noqa: E402
from PIL import Image, ImageDraw, ImageFilter, ImageFont  # noqa: E402

ROOT = os.path.dirname(os.path.dirname(HERE))
B = os.path.join(ROOT, "build", "steam_trailers")
SRC = os.path.join(B, "src")
CARDS = os.path.join(B, "cards")
TAKES = os.path.join(ROOT, "morning", "screenshots", "u27", "trailer", "takes")

WORD = "CLAUDE ZOMBIES"        # the menu wordmark today (Game.GAME_MODE_NAME); swap here for the Steam name
SUB = ""                       # (no subtitle under the wordmark)
BLACK = os.path.join(CARDS, "black.png")


def src(run: str, shot: str) -> str:
    return os.path.join(SRC, run, shot + ".mp4")


_marks: dict = {}


def beat(take: str, name: str, offset: float = 0.0, fps: float = 60.0):
    """(clip, start s) of a u27 beat, from the take log's [trailer] BEGIN/END lines."""
    if take not in _marks:
        m = {}
        log = os.path.join(TAKES, take + ".log")
        if os.path.exists(log):
            for ln in open(log, encoding="utf-8", errors="replace"):
                r = re.match(r"\[trailer\] (BEGIN|END) (\w+) frame (\d+)", ln.strip())
                if r:
                    b = m.setdefault(r.group(2), [None, None])
                    b[0 if r.group(1) == "BEGIN" else 1] = int(r.group(3))
        _marks[take] = m
    b = _marks[take].get(name)
    if not b or b[0] is None:
        return os.path.join(TAKES, "__missing_%s_%s.mp4" % (take, name)), 0.0
    return os.path.join(TAKES, take + ".mp4"), b[0] / fps + offset


def u(take, name, offset, dur, **kw):
    path, st = beat(take, name, offset)
    d = {"src": path, "start": st, "dur": dur, "grade": "game"}
    d.update(kw)
    return d


def wordmark_card(path: str, line: str = "") -> None:
    """The title card: the game's own wordmark (gravelight/ui/wordmark/claude_zombies.png) on black with a soft glow."""
    W, H = cards.W, cards.H
    img = Image.new("RGBA", (W, H), (0, 0, 0, 255))
    wm = Image.open(os.path.join(ROOT, "gravelight", "ui", "wordmark", "claude_zombies.png")).convert("RGBA")
    lw = 1150
    wm = wm.resize((lw, int(wm.height * lw / wm.width)), Image.LANCZOS)
    x, y = (W - lw) // 2, int(H / 2 - wm.height / 2 - (40 if line else 0))
    glow = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    glow.alpha_composite(wm, (x, y))
    glow = glow.filter(ImageFilter.GaussianBlur(30))
    img.alpha_composite(glow)
    img.alpha_composite(wm, (x, y))
    if line:
        d = ImageDraw.Draw(img)
        cards._spaced(d, (W / 2, y + wm.height + 60), line, ImageFont.truetype(cards.TYPE, 36), (180, 172, 160, 230), 8)
    img.save(path)


def make_cards() -> dict:
    os.makedirs(CARDS, exist_ok=True)
    c = {}
    cards.text_card(BLACK, " ", 10)
    # features: a plain callout per section (stencil, lower third)
    for key, txt in [
        ("f_rounds", "SURVIVE ROUND AFTER ROUND"),
        ("f_coop", "SOLO OR CO-OP"),
        ("f_takedown", "TAKEDOWNS: ONE BUTTON"),
        ("f_arsenal", "BRING EVERYTHING"),
        ("f_tank", "DRIVE THE SHERMAN"),
        ("f_v2", "STOP THE LAUNCH"),
        ("f_ride", "RIDE. ZIP. RUN."),
        ("f_jet", "TAKE TO THE SKY"),
        ("f_boss", "BRING DOWN THE GIANTS"),
        ("f_fronts", "FOUR FRONTS.|ONE NIGHT THAT NEVER ENDS."),
    ]:
        c[key] = os.path.join(CARDS, key + ".png")
        cards.text_card(c[key], txt, 92 if len(txt) < 22 else 64, bg=(0, 0, 0, 0), y=0.80, spacing=14, face="stencil")
    c["f_title"] = os.path.join(CARDS, "f_title.png")
    wordmark_card(c["f_title"], "SOLO OR CO-OP  ·  FOUR MAPS  ·  ROUND AFTER ROUND")
    c["f_tag"] = os.path.join(CARDS, "f_tag.png")
    cards.text_card(c["f_tag"], "WISHLIST NOW ON STEAM", 64)
    # suspense
    c["s_place"] = os.path.join(CARDS, "s_place.png")
    cards.text_card(c["s_place"], "SILESIA. WINTER, 1944.", 58)
    c["s_count"] = os.path.join(CARDS, "s_count.png")
    cards.text_card(c["s_count"], "THE DEAD ARE KEEPING COUNT.", 58)
    c["s_treeline"] = os.path.join(CARDS, "s_treeline.png")
    cards.text_card(c["s_treeline"], "SOMETHING AT THE TREELINE|HAS LEARNED YOUR NAME.", 58, bg=(0, 0, 0, 0), y=0.82)
    c["s_title"] = os.path.join(CARDS, "s_title.png")
    wordmark_card(c["s_title"], "")
    c["s_fence"] = os.path.join(CARDS, "s_fence.png")
    cards.text_card(c["s_fence"], "THE FENCE WILL NOT HOLD.", 50, color=(168, 18, 13))
    c["s_tag"] = os.path.join(CARDS, "s_tag.png")
    cards.text_card(c["s_tag"], "WISHLIST NOW ON STEAM", 52)
    return c


def finish(seg: list) -> list:
    for s in seg:
        if "card" in s and s["card"] is None:
            s["card"] = BLACK
        if "src" in s and not os.path.exists(s["src"]):
            print("missing %s (black stands in)" % s["src"])
            s["missing"] = s.pop("src")
            s["card"] = BLACK
    return seg


# ------------------------------------------------------------------ the features trailer (120 BPM: a bar is 2 s)

BPM = 120.0
G = "game"


def features_edit(c):
    m0 = lambda s: src("game_m0", s)   # noqa: E731
    m1 = lambda s: src("game_m1", s)   # noqa: E731
    m2 = lambda s: src("game_m2", s)   # noqa: E731
    m4b = lambda s: src("game_m4b", s)  # noqa: E731
    m4d = lambda s: src("game_m4d", s)  # noqa: E731
    seg = [
        # A, the cold open (the tick bed): 8 s
        {"card": None, "dur": 1.0},
        {"src": m2("u01_pen_sweep"), "start": 0.5, "dur": 3.0, "grade": G, "fade_in": 0.6},
        {"src": m1("k01_yard_horde"), "start": 1.5, "dur": 2.0, "grade": G},
        {"src": m0("g02_window_out"), "start": 1.5, "dur": 2.0, "grade": G},
        # B, music A: the loop, the squad, the hands, the guns, the steel, the launch
        {"src": m0("g01_window_fight"), "start": 0.2, "dur": 3.5, "grade": G, "overlay": c["f_rounds"]},
        {"src": m0("g15_squad"), "start": 2.0, "dur": 2.5, "grade": G, "overlay": c["f_coop"]},
        {"src": m1("k04_eye_mg"), "start": 0.3, "dur": 2.0, "grade": G},
        {"src": m2("u02_tower_down"), "start": 0.5, "dur": 2.0, "grade": G},
        {"src": src("teaser_m0", "t11_horde_field"), "start": 1.0, "dur": 2.0, "grade": G},
        {"src": src("teaser_m0", "t13_lunge"), "start": 1.6, "dur": 2.0, "grade": G},
        {"src": m0("g03_grenade"), "start": 0.8, "dur": 2.0, "grade": G},
        {"src": m0("g04_shell_slowmo"), "start": 0.6, "dur": 2.5, "grade": G, "overlay": c["f_arsenal"]},
        {"src": m0("g05_bomb_wide"), "start": 1.2, "dur": 1.5, "grade": G},
        {"src": m0("g06_tank_drive"), "start": 0.8, "dur": 3.0, "grade": G, "overlay": c["f_tank"]},
        {"src": m0("g07_tank_fire"), "start": 0.6, "dur": 2.5, "grade": G},
        {"src": m0("g11_rocketman"), "start": 0.8, "dur": 1.5, "grade": G},
        {"src": m0("g09_v2_ignite"), "start": 2.6, "dur": 4.0, "grade": G, "overlay": c["f_v2"]},
        {"src": m0("g10_v2_climb"), "start": 2.2, "dur": 2.5, "grade": G},
        # C, music B (the drop): movement, the jet, the boss, the fronts
        {"src": m0("g12_horse_follow"), "start": 0.0, "dur": 2.4, "grade": G, "flash": 2, "overlay": c["f_ride"]},
        {"src": m0("g14_zip"), "start": 0.8, "dur": 2.6, "grade": G},
        {"src": m1("k03_zip"), "start": 0.9, "dur": 2.0, "grade": G},
        u("jet", "liftoff", 1.0, 2.6, overlay=c["f_jet"]),
        u("jet", "demon", 0.4, 2.4),
        u("jet", "missile", 0.6, 2.4),
        u("jet", "bomb", 3.4, 2.2),
        u("totenvogel", "arrival", 5.0, 3.0, overlay=c["f_boss"]),
        u("totenvogel", "flak", 0.6, 2.0),
        u("totenvogel", "fall", 2.4, 3.6),
        {"src": m2("u04_quay_horde"), "start": 0.8, "dur": 2.0, "grade": G},
        {"src": m4b("f01_wing_sun"), "start": 0.3, "dur": 3.0, "grade": G, "overlay": c["f_fronts"]},
        {"src": m4b("f03_bay_drop"), "start": 0.8, "dur": 2.0, "grade": G},
        {"src": m4d("f06_meteors"), "start": 1.0, "dur": 2.0, "grade": G},
        {"src": m0("g16_totenross"), "start": 0.5, "dur": 2.0, "grade": G},
        {"src": m0("g17_cousins"), "start": 0.5, "dur": 2.0, "grade": G},
        # D, the last montage: half a second each
        {"src": m0("g01_window_fight"), "start": 3.6, "dur": 0.5, "grade": G},
        {"src": m1("k04_eye_mg"), "start": 3.0, "dur": 0.5, "grade": G},
        {"src": m0("g07_tank_fire"), "start": 1.5, "dur": 0.5, "grade": G},
        u("jet", "missile", 2.0, 0.5),
        {"src": m0("g05_bomb_wide"), "start": 1.6, "dur": 0.5, "grade": G},
        {"src": m0("g15_squad"), "start": 4.0, "dur": 0.5, "grade": G},
        u("totenvogel", "fall", 4.5, 0.5),
        {"src": m0("g12_horse_follow"), "start": 1.0, "dur": 0.5, "grade": G},
        {"card": None, "dur": 0.6},
        {"card": c["f_title"], "dur": 6.0, "fade_in": 0.05, "fade_out": 0.8},
        {"card": c["f_tag"], "dur": 3.0, "fade_in": 0.4, "fade_out": 1.0},
    ]
    return seg

def features_cues(seg):
    st = E.starts(seg)
    dur = E.total(seg)
    i_title = len(seg) - 2
    t_b = st[4]
    i_c = next(i for i, s in enumerate(seg) if s.get("flash"))
    t_c = st[i_c]
    i_d = i_title - 9
    t_d = st[i_d]
    q = [
        (0.0, "tick_bed", t_b),
        (st[3], "groans", 2.0),
        (t_b - 1.5, "roll", 1.5),
        (t_b, "boom", None),
        (t_b, "music_a", t_c - t_b),
        (st[4], "gun", ("fire_thompson", 12, 0.09)),
        (st[4] + 1.7, "gun", ("fire_thompson", 12, 0.09)),
        (st[5], "gun", ("fire_stg44", 8, 0.12)),
        (st[6], "gun", ("fire_mg42", 16, 0.06)),
        (st[7] + 0.6, "hit", None),
        (st[8] + 0.5, "hit", None),
        (st[9] + 0.7, "hit", None),
        (st[10] + 1.0, "blast", "big"),
        (st[11] + 0.25, "blast", "big"),
        (st[12] + 0.2, "blast", "big"),
        (st[13], "engine", 3.0 + 2.5),
        (st[14] + 0.8, "tank_gun", None),
        (st[14] + 0.9, "blast", "big"),
        (st[16] + 0.2, "rocket", 6.5),
        (t_c - 2.0, "roll", 2.0),
        (t_c, "boom", None),
        (t_c, "music_b", t_d - t_c),
        (st[i_c], "horse", 2.4),
        (st[i_c + 1], "zip", 2.6),
        (st[i_c + 2], "zip", 2.0),
        (st[i_c + 3], "whoosh", 0.6),
        (st[i_c + 4] + 0.8, "blast", "big"),
        (st[i_c + 5] + 1.4, "blast", "big"),
        (st[i_c + 6] + 1.0, "blast", "big"),
        (st[i_c + 7], "roar", 2),
        (st[i_c + 9] + 1.2, "blast", "big"),
        (st[i_c + 10], "groans", 2.0),
        (st[i_c + 11], "whoosh", 0.6),
        (st[i_c + 13] + 0.6, "blast", "big"),
        (st[i_c + 14], "horse_scream", None),
        (st[i_c + 15], "roar", 2),
        (t_d, "music_b", st[i_title - 1] - t_d),
    ]
    for k in range(4, i_title - 1):
        if k < i_d:
            q.append((st[k], "hit", None) if k in (4, 7, 13, 16, i_c, i_c + 3, i_c + 7, i_c + 11) else (st[k], "whoosh", 0.25))
        else:
            q.append((st[k], "stab", (k * 5) % 12))
    q += [
        (st[i_d], "gun", ("fire_thompson", 5, 0.09)),
        (st[i_d + 2], "tank_gun", None),
        (st[i_d + 4], "blast", "big"),
        (st[i_title - 1], "silence", 0.6),
        (st[i_title], "boom", None),
        (st[i_title] + 0.4, "tick_bed", dur - st[i_title] - 0.4),
    ]
    return q, dur


# ------------------------------------------------------------------ the suspense trailer (in-engine only)

def suspense_edit(c):
    T = "teaser"
    s = lambda n: src("teaser_m0", n)   # noqa: E731
    return [
        {"card": c["s_place"], "dur": 3.0, "fade_in": 0.8, "fade_out": 0.8},
        {"src": s("t01_crossroads"), "start": 0.2, "dur": 5.0, "fade_in": 1.2, "grade": T, "letterbox": True, "zoom": 1.04},
        {"src": s("t02_inn_front"), "start": 0.2, "dur": 4.6, "grade": T, "letterbox": True, "zoom": 1.05},
        {"src": s("t03_taproom"), "start": 0.4, "dur": 5.0, "grade": T, "letterbox": True},
        {"src": s("t04_radio"), "start": 0.3, "dur": 3.6, "grade": T, "letterbox": True},
        {"src": s("t06_gate_open"), "start": 0.3, "dur": 3.6, "grade": T, "letterbox": True},
        {"src": s("t05_window_torn"), "start": 0.3, "dur": 4.4, "grade": T, "letterbox": True, "fade_out": 0.4},
        {"card": c["s_count"], "dur": 2.8, "fade_in": 0.5, "fade_out": 0.6},
        {"src": s("t09_treeline"), "start": 0.3, "dur": 4.8, "grade": T, "letterbox": True, "overlay": c["s_treeline"], "overlay_fade": 0.6, "zoom": 1.06},
        {"src": s("t08_searchlight"), "start": 1.6, "dur": 3.2, "grade": T, "letterbox": True},
        # the build: faster and faster
        {"src": s("t11_horde_field"), "start": 0.8, "dur": 2.6, "grade": T, "letterbox": True},
        {"src": src("steam_eye", "t10_eye_mid"), "start": 0.6, "dur": 1.6, "grade": T, "letterbox": True},
        {"src": s("t12_boards"), "start": 1.5, "dur": 1.5, "grade": T, "letterbox": True},
        {"src": s("t11_horde_field"), "start": 3.6, "dur": 1.1, "grade": T, "letterbox": True},
        {"src": s("t13_lunge"), "start": 1.6, "dur": 0.8, "grade": T, "letterbox": True},
        {"src": src("steam_eye", "t10_eye_mid"), "start": 3.4, "dur": 0.7, "grade": T, "letterbox": True},
        {"src": s("t12_boards"), "start": 3.2, "dur": 0.6, "grade": T, "letterbox": True},
        {"src": s("t11_horde_field"), "start": 4.4, "dur": 0.5, "grade": T, "letterbox": True},
        {"src": s("t13_lunge"), "start": 2.4, "dur": 1.4, "grade": T, "letterbox": True},
        {"card": None, "dur": 1.4},
        {"card": c["s_title"], "dur": 6.5, "fade_in": 0.05, "fade_out": 1.2},
        {"card": None, "dur": 1.6},
        {"src": src("steam_eye", "t10_eye_mid"), "start": 4.0, "dur": 0.9, "grade": T, "letterbox": True, "flash": 2},
        {"card": c["s_fence"], "dur": 2.6, "fade_in": 0.3, "fade_out": 1.0},
        {"card": c["s_tag"], "dur": 2.8, "fade_in": 0.5, "fade_out": 1.0},
    ]

def suspense_cues(seg):
    st = E.starts(seg)
    dur = E.total(seg)
    i_build, i_black, i_title, i_sting = 10, 19, 20, 22
    q = [
        (0.0, "wind", st[i_black]),
        (0.5, "drone", st[i_black] - 0.5),
        (st[1] + 2.0, "bell", None),
        (st[3] + 0.8, "creak", 120.0),
        (st[4] + 0.2, "radio", 3.0),
        (st[5] + 0.3, "creak", 200.0),
        (st[6] + 1.5, "whisper", 2),
        (st[7], "hit", None),
        (st[7] + 0.6, "heart", (52, 120, st[i_black] - st[7] - 0.6)),
        (st[8] + 0.5, "whisper", 4),
        (st[9], "cluster", st[i_black] - st[9]),
        (st[i_build] - 0.2, "groans", st[i_black] - st[i_build] + 0.2),
        (st[i_build] + 2.6, "riser", st[i_black] - st[i_build] - 2.6),
    ]
    for k in range(i_build, i_black):
        q.append((st[k], "tick", None))
    for k in (11, 14, 18):
        q.append((st[k], "hit", None))
    q += [
        (st[i_black], "silence", 1.4),
        (st[i_title], "boom", None),
        (st[i_title] + 0.1, "wind", 7.0),
        (st[i_sting] + 0.02, "sting", None),
        (st[i_sting] + 0.9, "silence", 0.5),
        (st[i_sting] + 1.3, "wind", dur - st[i_sting] - 1.3),
    ]
    return q, dur


# ------------------------------------------------------------------ build

def build(name: str, seg: list, cues_fn, score_fn):
    seg = finish(seg)
    cues, dur = cues_fn(seg)
    wav = os.path.join(B, name + "_score.wav")
    score = score_fn(cues, dur)
    if name == "suspense":
        SA.write_loud(wav, score)
    else:
        TA.write_wav(wav, score)
    o1080 = os.path.join(B, name + "_1080p.mp4")
    length = E.build(seg, wav, o1080, os.path.join(B, name + "_720p.mp4"), os.path.join(B, "work_" + name))
    json.dump({"segments": seg, "cues": [list(map(str, x)) for x in cues]}, open(os.path.join(B, name + "_edit.json"), "w"), indent=1)
    E.sheet(o1080, os.path.join(B, name + "_sheet.jpg"), 1.5)
    print("%s: %.2f s -> %s" % (name, length, o1080))


if __name__ == "__main__":
    what = sys.argv[1] if len(sys.argv) > 1 else "both"
    c = make_cards()
    if what in ("features", "both"):
        build("features", features_edit(c), features_cues, lambda q, d: TA.gameplay(q, d, BPM))
    if what in ("suspense", "both"):
        s = suspense_edit(c)
        build("suspense", s, suspense_cues, lambda q, d: SA.suspense(E.starts(s), d))
