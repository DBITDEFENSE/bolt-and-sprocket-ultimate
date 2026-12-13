#!/usr/bin/env python3
"""Loading-screen clips from the in-engine trailer recordings (Dec 2026).
  tools/venv python -I tools/trailer/make_loading_clips.py
Sources: build/steam_trailers/src/<run>/<shot>.mp4 (clip_trailer.tscn on the GPU; see make_steam_trailers.py).
Output:  assets/video/loading/<map_id>/load_01.ogv (that map only, LoadingClips.map_dir) and assets/video/loading/load_01.ogv
         (the shared draw for a map without its own folder). 1280x720, 24 fps, no audio, soft dissolves, no HUD shots.
KEYFRAME-ONLY (-g 1): Godot 4.7's Theora decoder (and ffmpeg's) broke the -g 12 files this PC's ffmpeg wrote into
coloured blocks and dropped frames (the Nov 2026 clips decoded ~40 of ~360 frames). -g 1 plays clean."""
import os
import subprocess

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
SRC = os.path.join(ROOT, "build", "steam_trailers", "src")
OUT = os.path.join(ROOT, "assets", "video", "loading")
GRADE = "eq=contrast=1.05:saturation=0.95:gamma=1.04,vignette=PI/5"
XF = 0.5

CLIPS = {   # map folder ("" = the shared draw) -> [(run, shot, start s, end s), ...]
    "map00_crossroads": [("teaser_m0", "t01_crossroads", 0.2, 5.7), ("teaser_m0", "t02_inn_front", 0.2, 4.7),
                         ("teaser_m0", "t09_treeline", 0.3, 5.3), ("teaser_m0", "t08_searchlight", 1.6, 4.6),
                         ("teaser_m0", "t11_horde_field", 0.8, 4.8)],
    "map01_kaltenbrunn": [("game_m1", "k01_yard_horde", 0.3, 4.0), ("game_m1", "k02_tank_gate", 0.3, 4.0),
                          ("game_m1", "k03_zip", 0.3, 4.0)],
    "map02_totenhafen": [("game_m2", "u01_pen_sweep", 0.3, 4.0), ("game_m2", "u02_tower_down", 0.2, 3.5),
                         ("game_m2", "u04_quay_horde", 0.2, 4.0)],
    "map04b_kranich": [("game_m4b", "f01_wing_sun", 0.2, 4.0), ("game_m4b", "f02_bomber_sun", 0.2, 3.5),
                       ("game_m4b", "f03_bay_drop", 0.3, 4.5), ("game_m4b", "f04_casing", 0.2, 3.5)],
    "map04d_mondlicht": [("game_m4d", "f05_earth", 0.2, 3.5), ("game_m4d", "f06_meteors", 0.2, 4.0)],
    "": [("game_m0", "g05_bomb_wide", 0.5, 3.8), ("game_m0", "g09_v2_ignite", 2.0, 7.0), ("game_m2", "u04_quay_horde", 0.2, 4.0),
         ("teaser_m0", "t11_horde_field", 0.8, 4.8), ("game_m4b", "f01_wing_sun", 0.2, 4.0)],
}


def build(folder, shots):
    ins, parts, fc = [], [], []
    for i, (run, shot, a, b) in enumerate(shots):
        ins += ["-i", os.path.join(SRC, run, shot + ".mp4")]
        fc.append("[%d:v]trim=%g:%g,setpts=PTS-STARTPTS,scale=1280:720:flags=lanczos,fps=24,format=yuv420p[s%d]" % (i, a, b, i))
        parts.append(b - a)
    last, t = "s0", parts[0]
    for i in range(1, len(shots)):
        fc.append("[%s][s%d]xfade=transition=fade:duration=%g:offset=%g[x%d]" % (last, i, XF, t - XF, i))
        last, t = "x%d" % i, t + parts[i] - XF
    fc.append("[%s]%s,fade=t=in:st=0:d=0.6,fade=t=out:st=%g:d=0.7,format=yuv420p[v]" % (last, GRADE, t - 0.7))
    d = os.path.join(OUT, folder) if folder else OUT
    os.makedirs(d, exist_ok=True)
    out = os.path.join(d, "load_01.ogv")
    script = os.path.join(ROOT, "build", "steam_trailers", "loadclip_%s.txt" % (folder or "shared"))
    open(script, "w").write(";".join(fc))
    subprocess.run(["ffmpeg", "-v", "error", "-y"] + ins + ["-filter_complex_script", script, "-map", "[v]", "-t", "%g" % t,
                    "-an", "-c:v", "libtheora", "-q:v", "7", "-g", "1", "-r", "24", out], check=True)
    n = subprocess.run(["ffprobe", "-v", "error", "-count_frames", "-select_streams", "v", "-show_entries", "stream=nb_read_frames",
                        "-of", "csv=p=0", out], capture_output=True, text=True).stdout.strip()
    print("%-20s %5.1f s  %s frames  %.1f MB" % (folder or "(shared)", t, n, os.path.getsize(out) / 1e6))


if __name__ == "__main__":
    for k, v in CLIPS.items():
        build(k, v)