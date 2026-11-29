#!/usr/bin/env python3
"""GRAVELIGHT T-295: the Duesenlaeufer's rocket pack, synthesized from scratch (no recordings, no samples).

gen_audio.py's DSP core, as gen_audio_blast.py. License: Ours (original work). JetpackZombies plays them:

  duesen_whine_1..2    the tell: the pumps spool up, a rising whine with a sputtering pilot flame under it
  duesen_burst_1..2    the launch: a hard rocket roar with a crackle, tailing off as it arcs
  duesen_slam_1..2     the landing: a heavy body and a steel frame hitting the ground, dirt and a scrape
  duesen_sputter_1..2  shot in the air: the bottles fail, coughing bursts, a hiss, a pop

The keys go into data/gravelight/audio.json as ONE block at the END of "sounds" (sorted), replacing keys already
there, so a three-way merge with another branch's audio.json never meets it.

Run from the repo root:   python gravelight/tools_src/gen_audio_duesen.py
then reimport:             godot --headless --editor --quit-after 300 --path .
Needs numpy and scipy.
"""
from __future__ import annotations

import json
import os
import re
import sys

sys.argv = sys.argv[:1]
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import gen_audio as A                        # noqa: E402
import numpy as np                           # noqa: E402

N, tax, white, pink, brown = A.N, A.tax, A.white, A.pink, A.brown
lp, hp, bp, nrm, sat = A.lp, A.hp, A.bp, A.nrm, A.sat
attack, place, fit = A.attack, A.place, A.fit
reverb, emit, crackle = A.reverb, A.emit, A.crackle
SR = A.SR
WORLD = dict(bus="SFX", attenuation="world")
LOUD = dict(bus="SFX", attenuation="loud")


def gen_whine():
    for i in A.variants(2):
        r = A.rng_for("duesen_whine%d" % i)
        sec = 1.0
        n = N(sec)
        t = tax(n)
        rise = np.clip(t / 0.85, 0.0, 1.0) ** 1.6
        f = 380 + 1500 * rise + 30 * np.sin(2 * np.pi * 7.0 * t)
        ph = 2 * np.pi * np.cumsum(f) / SR
        tone = np.sin(ph) * 0.6 + np.sin(2 * ph) * 0.25 + np.sin(3.01 * ph) * 0.12
        pump = np.sign(np.sin(2 * np.pi * (14 + 30 * rise) * t)) * 0.12
        hiss = nrm(bp(white(r, sec), 1800, 7000)) * (0.15 + 0.45 * rise)
        pilot = crackle(r, sec, 60, 1.0, 500, 4000) * 0.35
        x = (tone + pump) * (0.25 + 0.75 * rise) + hiss + pilot
        x = x * attack(n, 0.05)
        x = reverb(x, r, 0.5, 0.15, 6000, 0.006, bright=0.3)
        emit("duesen_whine", "sfx/duesen/duesen_whine_%02d" % i, fit(x, sec), -2.0, volume_db=0.0, pitch=[0.95, 1.05],
             max_voices=3, **WORLD)


def gen_burst():
    for i in A.variants(2):
        r = A.rng_for("duesen_burst%d" % i)
        sec = 1.6
        n = N(sec)
        t = tax(n)
        env = attack(n, 0.012) * np.exp(-np.maximum(t - 0.55, 0.0) / 0.35)
        roar = nrm(lp(brown(r, sec), 900, 2)) * 0.9 + nrm(bp(pink(r, sec), 300, 5000, 2)) * 0.7
        f = 70 + 25 * np.exp(-t / 0.2)
        rumble = np.sin(2 * np.pi * np.cumsum(f) / SR) * 0.5
        crack = crackle(r, sec, 240, 1.0, 1500, 10000) * 0.5
        whoosh = A.sweep_noise(r, sec, 2500, 600, 3.0) * 0.4
        x = (roar + rumble + crack + whoosh) * env
        x = sat(x * 1.8, 1.0)
        x = reverb(x, r, 0.9, 0.22, 4500, 0.01, bright=0.25)
        emit("duesen_burst", "sfx/duesen/duesen_burst_%02d" % i, fit(x, sec), -0.5, volume_db=2.0, pitch=[0.92, 1.08],
             max_voices=3, **LOUD)


def gen_slam():
    for i in A.variants(2):
        r = A.rng_for("duesen_slam%d" % i)
        sec = 1.3
        n = N(sec)
        t = tax(n)
        thud = A.kick(r, 1.0, 120, 38, 0.22, sec)
        body = nrm(lp(white(r, sec), 400, 2)) * np.exp(-t / 0.06)
        clang = (np.sin(2 * np.pi * 410 * t) * 0.5 + np.sin(2 * np.pi * 1037 * t) * 0.3 + np.sin(2 * np.pi * 1730 * t) * 0.2)
        clang = clang * np.exp(-t / 0.18) * 0.45
        dirt = nrm(bp(white(r, sec), 900, 6000)) * np.exp(-t / 0.25) * attack(n, 0.01) * 0.4
        scrape = nrm(bp(white(r, sec), 1500, 4500)) * np.exp(-np.maximum(t - 0.08, 0.0) / 0.12) * 0.25
        x = sat((thud * 1.2 + body * 0.8 + clang + dirt + scrape) * 1.5, 1.0)
        x = reverb(x, r, 0.8, 0.2, 5000, 0.008, bright=0.2)
        emit("duesen_slam", "sfx/duesen/duesen_slam_%02d" % i, fit(x, sec), -0.5, volume_db=2.0, pitch=[0.92, 1.06],
             max_voices=3, **LOUD)


def gen_sputter():
    for i in A.variants(2):
        r = A.rng_for("duesen_sputter%d" % i)
        sec = 1.4
        n = N(sec)
        t = tax(n)
        x = np.zeros(n)
        at = 0.0
        while at < 0.85:
            g = r.uniform(0.04, 0.12)
            m = N(g)
            chunk = nrm(bp(pink(r, g), 200, 4000, 2)) * np.exp(-tax(m) / (g * 0.4)) * r.uniform(0.5, 1.0)
            place(x, chunk, at)
            at += g + r.uniform(0.02, 0.09)
        hiss = nrm(hp(white(r, sec), 3000)) * np.exp(-t / 0.5) * 0.35
        pop = A.kick(r, 0.8, 300, 80, 0.06, sec)
        y = np.zeros(n)
        place(y, pop[: N(0.5)], 0.95)
        x = sat((x + hiss + y * 0.9) * 1.4, 1.0)
        x = reverb(x, r, 0.7, 0.2, 5000, 0.008, bright=0.25)
        emit("duesen_sputter", "sfx/duesen/duesen_sputter_%02d" % i, fit(x, sec), -1.0, volume_db=0.0, pitch=[0.94, 1.06],
             max_voices=2, **WORLD)


def write_manifest():
    path = A.AUDIO_JSON
    text = open(path, encoding="utf-8", newline="").read()
    nl = "\r\n" if "\r\n" in text else "\n"
    text = text.replace("\r\n", "\n")
    for key in A.KEYS:
        text = re.sub(r',?\n    "%s": \{.*?\n    \}' % re.escape(key), "", text, flags=re.S)
    blocks = []
    for key in sorted(A.KEYS):
        body = json.dumps(A.KEYS[key], indent=2, ensure_ascii=False)
        body = "\n".join(("    " + ln) if i else ln for i, ln in enumerate(body.splitlines()))
        blocks.append('    "%s": %s' % (key, body))
    tail = "\n  }\n}"
    at = text.rstrip().rfind(tail)
    assert at > 0 and text.rstrip().endswith(tail)
    text = text[:at] + ",\n" + ",\n".join(blocks) + tail + "\n"
    json.loads(text)
    with open(path, "w", encoding="utf-8", newline="") as fh:
        fh.write(text.replace("\n", nl))


def write_paperwork():
    d = os.path.join(A.GL, "audio", "sfx", "duesen")
    with open(os.path.join(d, "LICENSE.txt"), "w", encoding="utf-8", newline="\n") as f:
        f.write("Ours (original work)\n\nSynthesized for GRAVELIGHT by gravelight/tools_src/gen_audio_duesen.py (gen_audio.py's DSP core):\n"
                "no recordings, no samples. May be used, changed and shipped with the game like the project's own code.\n")
    with open(os.path.join(d, "SOURCE.txt"), "w", encoding="utf-8", newline="\n") as f:
        f.write("Title: GRAVELIGHT Duesenlaeufer rocket pack sounds (T-295): whine, burst, slam, sputter\n"
                "Author: GRAVELIGHT project (in-house, synthesized by Claude Code)\n"
                "Source: this repository (gravelight/tools_src/gen_audio_duesen.py, gen_audio.py's DSP core; no recordings, no samples)\n"
                "License: Ours (original work, in-house)\n"
                "Credit line: none needed\n"
                "Format: WAV (mono, generated)\n"
                "Downloaded: n/a (made 2026-11-29)\n"
                "Files used: duesen_whine_01..02.wav, duesen_burst_01..02.wav, duesen_slam_01..02.wav, duesen_sputter_01..02.wav\n"
                "Game use: JetpackZombies (data/gravelight/audio.json keys duesen_whine, duesen_burst, duesen_slam, duesen_sputter)\n")


def main():
    os.makedirs(os.path.join(A.GL, "audio", "sfx", "duesen"), exist_ok=True)
    gen_whine()
    gen_burst()
    gen_slam()
    gen_sputter()
    write_manifest()
    write_paperwork()
    total = sum(s for _, s in A.STATS)
    print(f"gen_audio_duesen: wrote {len(A.STATS)} files ({total:.1f} s of audio), {len(A.KEYS)} keys merged into data/gravelight/audio.json")


if __name__ == "__main__":
    main()
