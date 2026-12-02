#!/usr/bin/env python3
"""UPDATE 27 (T-371): records and cuts the in-engine trailers (gravelight/tools_src/u27_trailer.gd drives the game).
   python -I tools/u27_trailer.py takedowns|jet|airship [--cut] [--record]
default = record, encode and cut. --cut = cut an existing take only (takes/<name>.mp4 + .log). --record = stop after the take.
Output (git-ignored, except the sheets): morning/screenshots/u27/trailer/u27_<name>_trailer.mp4 (1920x1080, 60 fps, H.264 + AAC)
and u27_<name>_trailer_sheet.png (a frame a second). One Godot at a time. A third trailer = a row in TRAILERS and in
BEATS of u27_trailer.gd."""
from __future__ import annotations

import os
import re
import subprocess
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, os.path.join(ROOT, "tools", "trailer"))
import cards  # noqa: E402
from PIL import Image, ImageDraw, ImageFilter, ImageFont  # noqa: E402

OUT = os.path.join(ROOT, "morning", "screenshots", "u27", "trailer")
FPS = 60
WORD = "CLAUDE ZOMBIES"          # the game's wordmark in its menus (Game.GAME_MODE_NAME), TERMS & CONDITIONS under it
UPDATE = "FINISH HIM, THEN FLY"
# per trailer: the title card's line, then [beat, caption, max seconds (0 = the beat's own length), seconds to skip at its start]
TRAILERS: dict = {
    "takedowns": {
        "line": "TAKEDOWNS AND CHAINS",
        "beats": [
            ["knife", "One button. A knife for the crawler.", 0, 0],
            ["gun", "Or the gun in your hand.", 0, 0],
            ["hands", "Or bare hands.", 0, 0],
            ["wall", "Or the room itself.", 0, 0],
            ["chain", "One button. Chain three.", 0, 0],
        ],
    },
    "jet": {
        "line": "THE EASIER JET",
        "cap_y": 0.78,   # (above the jet HUD's own hint line)
        "beats": [
            ["takeoff", "Easy: hold the throttle, point the nose.", 2.0, 0],
            ["liftoff", "The long runway does the rest.", 2.6, 1.0],
            ["demon", "Demons form up ahead. Shoot them down.", 3.6, 0],
            ["missile", "Lock. Fire.", 3.2, 0],
            ["bomb", "Bomb view. Line up. Drop.", 4.5, 3.2],
            ["rocket", "Shoot the rocket down in its climb.", 4.2, 7.0],
            ["land", "Auto-land brings you home.", 4.0, 8.5],
        ],
    },
    "totenvogel": {
        "line": "THE TOTENVOGEL",
        "beats": [
            ["arrival", "", 4.0, 5.0],
            ["engine", "Engines first.", 5.0, 0],
            ["flak", "The ground crew helps.", 3.5, 0],
            ["spine", "Then the spine.", 4.5, 0],
            ["fall", "Bring it down.", 7.0, 2.0],
        ],
    },
}
TITLE_S = 2.5
END_S = 3.0


def card(path: str, big_line: str, sub: str, line: str, size: int = 170) -> None:
    """The wordmark card (cards.title's look, at a size that fits the long wordmark)."""
    W, H = cards.W, cards.H
    img = Image.new("RGBA", (W, H), (0, 0, 0, 255))
    glow = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    big = ImageFont.truetype(cards.STENCIL, size)
    cards._spaced(ImageDraw.Draw(glow), (W / 2, H / 2 - 60), big_line, big, cards.BLOOD + (255,), 18)
    glow = glow.filter(ImageFilter.GaussianBlur(26))
    img.alpha_composite(glow)
    img.alpha_composite(glow)
    d = ImageDraw.Draw(img)
    cards._spaced(d, (W / 2, H / 2 - 60), big_line, big, cards.BONE + (255,), 18)
    d.line([(W / 2 - 520, H / 2 + 52), (W / 2 + 520, H / 2 + 52)], fill=cards.BLOOD + (255,), width=3)
    cards._spaced(d, (W / 2, H / 2 + 120), sub, ImageFont.truetype(cards.TYPE, 56), cards.BONE + (240,), 12)
    if line:
        cards._spaced(d, (W / 2, H / 2 + 200), line, ImageFont.truetype(cards.TYPE, 36), (180, 172, 160, 230), 8)
    img.save(path)


def run(cmd: list[str], log: str | None = None) -> None:
    if log:
        with open(log, "w", encoding="utf-8", errors="replace") as f:
            try:
                subprocess.run(cmd, cwd=ROOT, stdout=f, stderr=subprocess.STDOUT, check=False, timeout=1700)
            except subprocess.TimeoutExpired:
                print("[u27_trailer] the Godot run timed out")
    else:
        subprocess.run(cmd, cwd=ROOT, check=True)


def record(name: str, take: str) -> None:
    env_sh = os.path.join(ROOT, "tools", "env.sh")
    godot = subprocess.run(["sh", "-c", f". '{env_sh}'; printf %s \"$GODOT_W\""], capture_output=True, text=True, cwd=ROOT).stdout.strip()
    if not godot:
        sys.exit("[u27_trailer] no GODOT_W from tools/env.sh")
    run([godot, "--audio-driver", "Dummy", "--position", "-4000,-4000", "--resolution", "1280x720",
         "--write-movie", take + ".avi", "--fixed-fps", str(FPS), "--path", ".", "res://gravelight/tools_src/u27_trailer.tscn", "--",
         "--offscreen", "--feel=heavy", f"--trailer={name}"], log=take + ".log")
    run(["ffmpeg", "-v", "error", "-y", "-i", take + ".avi", "-c:v", "libx264", "-crf", "16", "-preset", "fast", "-pix_fmt", "yuv420p",
         "-c:a", "aac", "-b:a", "192k", take + ".mp4"])


def marks(log: str) -> dict:
    """beat -> (first frame, last frame) from the log's BEGIN / END lines."""
    out: dict = {}
    for ln in open(log, encoding="utf-8", errors="replace"):
        m = re.match(r"\[trailer\] (BEGIN|END) (\w+) frame (\d+)", ln)
        if m:
            b = out.setdefault(m.group(2), [None, None])
            b[0 if m.group(1) == "BEGIN" else 1] = int(m.group(3))
    return out


def cut(name: str, take: str) -> None:
    spec = TRAILERS[name]
    mk = marks(take + ".log")
    os.makedirs(OUT, exist_ok=True)
    card(os.path.join(OUT, f"{name}_title.png"), WORD, UPDATE, spec["line"])
    card(os.path.join(OUT, f"{name}_end.png"), WORD, UPDATE, "TERMS & CONDITIONS")
    inputs: list[str] = ["-loop", "1", "-t", str(TITLE_S), "-i", os.path.join(OUT, f"{name}_title.png"),
                         "-f", "lavfi", "-t", str(TITLE_S), "-i", "anullsrc=r=48000:cl=stereo"]
    fc: list[str] = [f"[0:v]format=yuv420p,setsar=1,fps={FPS},fade=t=in:st=0:d=0.5,fade=t=out:st={TITLE_S - 0.5}:d=0.5[v0]",
                     "[1:a]aformat=sample_rates=48000:channel_layouts=stereo[a0]"]
    labels = ["[v0][a0]"]
    idx = 2
    for i, (beat, caption, cap_s, skip_s) in enumerate(spec["beats"], start=1):
        b = mk.get(beat)
        if not b or b[0] is None:
            print(f"[u27_trailer] no BEGIN {beat} in the log: beat left out")
            continue
        start = b[0] / FPS + skip_s
        dur = ((b[1] - b[0]) / FPS - skip_s) if b[1] else 3.5
        if cap_s:
            dur = min(dur, cap_s)
        cap = os.path.join(OUT, f"{name}_cap{i}.png")
        cards.text_card(cap, caption, size=56, bg=(0, 0, 0, 0), y=spec.get("cap_y", 0.88), spacing=4)
        inputs += ["-ss", f"{start:.4f}", "-t", f"{dur:.4f}", "-i", take + ".mp4", "-loop", "1", "-t", f"{dur:.4f}", "-i", cap]
        v, c = idx, idx + 1
        idx += 2
        fc.append(f"[{v}:v]setpts=PTS-STARTPTS,fps={FPS},format=yuv420p,setsar=1[bv{i}];[{c}:v]format=rgba,fade=t=in:st=0.3:d=0.3:alpha=1,"
                  f"fade=t=out:st={max(0.4, dur - 0.4):.3f}:d=0.3:alpha=1[cp{i}];[bv{i}][cp{i}]overlay=0:0:format=auto,format=yuv420p[v{i}]")
        fc.append(f"[{v}:a]asetpts=PTS-STARTPTS,aformat=sample_rates=48000:channel_layouts=stereo,afade=t=in:st=0:d=0.02,"
                  f"afade=t=out:st={dur - 0.02:.3f}:d=0.02[a{i}]")
        labels.append(f"[v{i}][a{i}]")
    n = len(labels) + 1
    inputs += ["-loop", "1", "-t", str(END_S), "-i", os.path.join(OUT, f"{name}_end.png"), "-f", "lavfi", "-t", str(END_S), "-i", "anullsrc=r=48000:cl=stereo"]
    e = idx
    fc.append(f"[{e}:v]format=yuv420p,setsar=1,fps={FPS},fade=t=in:st=0:d=0.5,fade=t=out:st={END_S - 0.5}:d=0.5[vend];[{e + 1}:a]aformat=sample_rates=48000:channel_layouts=stereo[aend]")
    labels.append("[vend][aend]")
    fc.append("".join(labels) + f"concat=n={n}:v=1:a=1[v][a]")
    mp4 = os.path.join(OUT, f"u27_{name}_trailer.mp4")
    run(["ffmpeg", "-v", "error", "-y", *inputs, "-filter_complex", ";".join(fc), "-map", "[v]", "-map", "[a]", "-r", str(FPS),
         "-c:v", "libx264", "-crf", "18", "-preset", "medium", "-pix_fmt", "yuv420p", "-c:a", "aac", "-b:a", "192k", mp4])
    run(["ffmpeg", "-v", "error", "-y", "-i", mp4, "-vf", "fps=1,scale=384:216,tile=6x5", "-frames:v", "1", os.path.join(OUT, f"u27_{name}_trailer_sheet.png")])
    run(["ffprobe", "-v", "error", "-show_entries", "format=duration:stream=codec_type,codec_name,width,height", "-of", "default=nw=1", mp4])


def main() -> None:
    args = [a for a in sys.argv[1:] if not a.startswith("--")]
    name = args[0] if args else "takedowns"
    if name not in TRAILERS:
        sys.exit(f"[u27_trailer] unknown trailer {name}: {', '.join(TRAILERS)}")
    os.makedirs(os.path.join(OUT, "takes"), exist_ok=True)
    take = os.path.join(OUT, "takes", name)
    if "--cut" not in sys.argv:
        record(name, take)
    if "--record" not in sys.argv:
        cut(name, take)


if __name__ == "__main__":
    main()
