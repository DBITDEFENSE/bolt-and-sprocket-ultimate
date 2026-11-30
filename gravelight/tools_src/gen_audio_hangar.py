#!/usr/bin/env python3
"""GRAVELIGHT T-336: hangar two's lamps coming up on the field generator's power, synthesized from scratch (no
recordings, no samples).

gen_audio.py's DSP core, as gen_audio_duesen.py. License: Ours (original work). AirfieldLights plays them:

  af_lamp_hum      the loop under the powered lamps: a 50 Hz mains hum with its harmonics, a ballast's buzz, a faint
                   flutter (seamless loop, 4 s)
  af_lamp_strike   the power coming on: a breaker's clunk, a contactor's chatter, the first lamps ticking and pinging

The keys go into data/gravelight/audio.json as ONE block at the END of "sounds" (sorted), replacing keys already
there, so a three-way merge with another branch's audio.json never meets it.

Run from the repo root:   python gravelight/tools_src/gen_audio_hangar.py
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
attack, fit = A.attack, A.fit
reverb, emit = A.reverb, A.emit
SR = A.SR
WORLD = dict(bus="SFX", attenuation="world")


def gen_hum():
    r = A.rng_for("af_lamp_hum")
    sec = 4.6
    n = N(sec)
    t = tax(n)
    f0 = 50.0
    hum = (np.sin(2 * np.pi * f0 * t) * 0.5 + np.sin(2 * np.pi * 2 * f0 * t) * 0.8 + np.sin(2 * np.pi * 3 * f0 * t) * 0.3
           + np.sin(2 * np.pi * 4 * f0 * t) * 0.18 + np.sin(2 * np.pi * 6 * f0 * t) * 0.08)
    # the ballast's buzz: a clipped 100 Hz with a little noise riding it
    buzz = np.clip(np.sin(2 * np.pi * 2 * f0 * t) * 3.0, -1.0, 1.0) * 0.12
    buzz = bp(buzz + nrm(white(r, sec)) * 0.02, 300, 3000)
    flutter = 1.0 + 0.06 * np.sin(2 * np.pi * 0.7 * t) + 0.03 * np.sin(2 * np.pi * 2.3 * t + 1.0)
    x = (hum * 0.7 + buzz) * flutter
    x = lp(x, 2500)
    x = A.loopify(x, 0.6)
    emit("af_lamp_hum", "sfx/hangar/af_lamp_hum_01", x, -6.0, loop=True, volume_db=-4.0, max_voices=2, pitch=[1.0, 1.0], **WORLD)


def gen_strike():
    r = A.rng_for("af_lamp_strike")
    sec = 1.8
    n = N(sec)
    x = np.zeros(n)
    # the breaker: a heavy clunk
    k = N(0.25)
    tk = tax(k)
    clunk = (np.sin(2 * np.pi * 95 * tk) * np.exp(-tk * 30) * 0.9 + nrm(bp(white(r, 0.25), 600, 3500)) * np.exp(-tk * 60) * 0.5)
    x[:k] += clunk
    # the contactor's chatter, then lamps ticking on one by one with a small ping each
    for i in range(7):
        at = N(0.12 + i * 0.05 + r.uniform(0, 0.03))
        m = N(0.03)
        tm = tax(m)
        x[at:at + m] += nrm(hp(white(r, 0.03), 2000)) * np.exp(-tm * 200) * 0.35
    for i in range(4):
        at = N(0.45 + i * 0.28 + r.uniform(-0.05, 0.05))
        m = N(0.4)
        tm = tax(m)
        f = r.uniform(1800, 3200)
        x[at:at + m] += (np.sin(2 * np.pi * f * tm) * np.exp(-tm * 18) * 0.12 + nrm(hp(white(r, 0.4), 3000)) * np.exp(-tm * 120) * 0.25)
    x = reverb(x, r, 0.6, 0.2, 5000, 0.01, bright=0.3)
    emit("af_lamp_strike", "sfx/hangar/af_lamp_strike_01", fit(x, sec), -2.0, volume_db=-2.0, max_voices=2, pitch=[0.96, 1.04], **WORLD)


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
    d = os.path.join(A.GL, "audio", "sfx", "hangar")
    with open(os.path.join(d, "LICENSE.txt"), "w", encoding="utf-8", newline="\n") as f:
        f.write("Ours (original work)\n\nSynthesized for GRAVELIGHT by gravelight/tools_src/gen_audio_hangar.py (gen_audio.py's DSP core):\n"
                "no recordings, no samples. May be used, changed and shipped with the game like the project's own code.\n")
    with open(os.path.join(d, "SOURCE.txt"), "w", encoding="utf-8", newline="\n") as f:
        f.write("Title: GRAVELIGHT airfield hangar lamp sounds (T-336): the mains hum, the power coming on\n"
                "Author: GRAVELIGHT project (in-house, synthesized by Claude Code)\n"
                "Source: this repository (gravelight/tools_src/gen_audio_hangar.py, gen_audio.py's DSP core; no recordings, no samples)\n"
                "License: Ours (original work, in-house)\n"
                "Credit line: none needed\n"
                "Format: WAV (mono, generated)\n"
                "Downloaded: n/a (made 2026-11-29)\n"
                "Files used: af_lamp_hum_01.wav, af_lamp_strike_01.wav\n"
                "Game use: AirfieldLights (data/gravelight/audio.json keys af_lamp_hum, af_lamp_strike)\n")


def main():
    os.makedirs(os.path.join(A.GL, "audio", "sfx", "hangar"), exist_ok=True)
    gen_hum()
    gen_strike()
    write_manifest()
    write_paperwork()
    total = sum(s for _, s in A.STATS)
    print(f"gen_audio_hangar: wrote {len(A.STATS)} files ({total:.1f} s of audio), {len(A.KEYS)} keys merged into data/gravelight/audio.json")


if __name__ == "__main__":
    main()
