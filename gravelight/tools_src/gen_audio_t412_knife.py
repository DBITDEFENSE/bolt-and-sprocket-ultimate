#!/usr/bin/env python3
"""GRAVELIGHT T-412 (the owner, 2026-12-10: a melee perk, the Bowie knife, knifing animation, more knife gore): the
sounds, synthesized from scratch (no recordings). gen_audio.py's DSP core, as gen_audio_u27_takedowns.py. License: Ours
(original work).

  bowie_swing      the Bowie's heavier cut through the air: a lower, longer whoosh with a blade's ring (3)
  bowie_hit        the Bowie going in: a heavy wet chop, a bone knock (3)
  knife_slash      a slash opening a body (any knife): a wet tear, a spatter (3)
  knife_gush       the blade pulled out of a knife takedown: a suck and a gush (2)
  jingle_cutthroat_kirsch   the tonic's jingle: a chapel organ's four-chord cadence in D minor, a knife drawn
                   across a whetstone on the last chord, a small bell (1)
  perk_hum_cutthroat_kirsch the cabinet's hum: the mains, the neon and a low organ drone on D (loop)

The keys go into data/gravelight/audio.json as ONE block at the END of "sounds" (sorted); a key already there is
replaced.

Run from the repo root:   python gravelight/tools_src/gen_audio_t412_knife.py
then reimport:             godot --headless --editor --quit-after 900 --path .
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

N, tax, white = A.N, A.tax, A.white
lp, hp, bp = A.lp, A.hp, A.bp
expenv, attack, place, adsr = A.expenv, A.attack, A.place, A.adsr
emit, reverb, zeros = A.emit, A.reverb, A.zeros
SR = A.SR

LEVELS = {"bowie_swing": -4.0, "bowie_hit": -3.0, "knife_slash": -8.0, "knife_gush": -9.0}


def rings(t, parts):
    return sum(a * np.sin(2 * np.pi * f * t) * np.exp(-t / d) for f, a, d in parts)


def flesh(r, dur=0.25, lo=250, hi=2600, tau=0.05):
    return bp(white(r, dur), lo, hi) * expenv(N(dur), tau)


def whoosh(r, dur, lo, hi, peak):
    n = N(dur)
    t = np.linspace(0.0, 1.0, n)
    env = np.exp(-((t - peak) ** 2) / 0.02)
    return bp(white(r, dur), lo, hi) * env


def bowie_swing(r):
    dur = 0.45
    out = zeros(dur)
    place(out, A.nrm(whoosh(r, 0.4, 250, 2200, 0.45)), 0.0, 0.9)                            # the heavy blade's air
    place(out, A.nrm(whoosh(r, 0.3, 1800, 6000, 0.55)), 0.06, 0.25)                          # its edge
    t = tax(N(0.3))
    place(out, rings(t, [(r.uniform(3100, 3500), 1.0, 0.05), (r.uniform(5200, 5600), 0.5, 0.03)]) * attack(N(0.3), 0.01), 0.08, 0.05)
    return out


def bowie_hit(r):
    dur = 0.55
    out = zeros(dur)
    place(out, A.kick(r, 0.9, r.uniform(120, 150), 50, 0.08, 0.45), 0.0, 0.8)                # the weight of it
    place(out, flesh(r, 0.32, 220, 2000, 0.07), 0.0, 1.0)                                    # wet
    place(out, A.mech_click(r, r.uniform(1300, 1800), 0.06, 0.004), 0.025, 0.35)             # bone
    tear = bp(white(r, 0.14), 1200, 5200) * A.smooth_rand(r, 0.14, 110, 0.2, 1.0) * expenv(N(0.14), 0.045)
    place(out, tear, 0.01, 0.4)
    return out


def knife_slash(r):
    dur = 0.5
    out = zeros(dur)
    tear = bp(white(r, 0.22), 900, 4800) * A.smooth_rand(r, 0.22, 90, 0.1, 1.0) * expenv(N(0.22), 0.07)
    place(out, tear, 0.0, 0.8)                                                               # the cut opening
    for k in range(5):                                                                       # the spatter landing
        place(out, flesh(r, 0.06, 600, 3500, 0.012), 0.08 + k * 0.035 + r.uniform(0, 0.02), 0.3 * (1.0 - k * 0.12))
    return out


def knife_gush(r):
    dur = 0.8
    out = zeros(dur)
    n = N(0.18)
    suck = bp(white(r, 0.18), 300, 1600) * np.linspace(0.2, 1.0, n) ** 2 * expenv(n, 0.2)
    place(out, suck, 0.0, 0.7)                                                               # the blade comes out
    gush = lp(white(r, 0.6), 1400) * A.smooth_rand(r, 0.6, 9, 0.3, 1.0) * expenv(N(0.6), 0.25)
    place(out, gush, 0.12, 0.9)                                                              # and what follows it
    return out


def jingle(r):
    """Cutthroat Kirsch: a chapel organ's cadence in D minor (Dm, Gm, A, Dm) at a slow hymn pace, a knife drawn
    across a whetstone over the last chord, then one small bell."""
    hz = A.hz
    beat = 0.62
    chords = [["D3", "A3", "D4", "F4"], ["G2", "D3", "G3", "A#3"], ["A2", "E3", "A3", "C#4"], ["D3", "A3", "D4", "F4", "A4"]]
    total = beat * 5 + 2.6
    x = zeros(total)
    for k, ch in enumerate(chords):
        sec = beat * (2.2 if k == 3 else 1.05)
        for nm in ch:
            place(x, A.organ(r, hz(nm), sec, 0.05, 0.6, 0.8), k * beat, 0.16)
    hone = bp(white(r, 0.7), 2500, 9000) * A.smooth_rand(r, 0.7, 30, 0.3, 1.0) * adsr(N(0.7), 0.15, 0.1, 0.8, 0.25)
    place(x, hone, 3 * beat + 0.15, 0.12)                                                    # the whetstone
    place(x, A.bell(r, hz("A5"), 1.6, 2.2, 0.6, 1.0), 5 * beat, 0.22)                         # the small bell
    return reverb(lp(x, 8000), r, 1.4, 0.3)


def hum(r):
    hz = A.hz
    dur = 4.0
    n = N(dur)
    t = tax(n)
    mains = sum(a * np.sin(2 * np.pi * 50 * h * t + r.uniform(0, 6)) for h, a in [(1, 1.0), (2, 0.5), (3, 0.3), (4, 0.15)])
    neon = A.loopify(A.nrm(bp(white(r, dur + 0.3), 1800, 4500)), 0.3) * (0.5 + 0.5 * np.abs(np.sin(2 * np.pi * 50 * t))) * 0.1
    f = A.periodic(hz("D2"), dur)
    drone = (np.sin(2 * np.pi * f * t) + 0.4 * np.sin(2 * np.pi * 2 * f * t) + 0.2 * np.sin(2 * np.pi * 3 * f * t)) * (0.85 + 0.15 * np.sin(2 * np.pi * 0.25 * t))
    return 0.3 * mains + neon + 0.5 * drone


SOUNDS = [
    ("bowie_swing", bowie_swing, 3, 2, "quiet", "sfx/weapons"),
    ("bowie_hit", bowie_hit, 3, 2, "quiet", "sfx/weapons"),
    ("knife_slash", knife_slash, 3, 2, "world", "sfx/weapons"),
    ("knife_gush", knife_gush, 2, 2, "world", "sfx/weapons"),
]


def gen():
    for key, fn, cnt, mv, att, folder in SOUNDS:
        for i in A.variants(cnt):
            r = A.rng_for("t412%s%d" % (key, i))
            emit(key, "%s/%s_%02d" % (folder, key, i), fn(r), -1.5, bus="SFX", volume_db=LEVELS[key], pitch=[0.94, 1.06],
                 vol_jitter_db=1.0, max_voices=mv, attenuation=att)
    r = A.rng_for("t412_jingle")
    emit("jingle_cutthroat_kirsch", "jingles/cutthroat_kirsch_01", jingle(r), -2.0, bus="Jingles", volume_db=-4.0, max_voices=1,
         pitch=[1.0, 1.0], attenuation="world")
    r = A.rng_for("t412_hum")
    emit("perk_hum_cutthroat_kirsch", "sfx/world/perks/hum_cutthroat_kirsch", hum(r), -6.0, loop=True, bus="SFX", volume_db=-10.0,
         pitch=[1.0, 1.0], max_voices=1, attenuation="hum")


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


def main():
    gen()
    write_manifest()
    total = sum(s for _, s in A.STATS)
    print(f"gen_audio_t412_knife: wrote {len(A.STATS)} files ({total:.1f} s of audio), {len(A.KEYS)} keys merged into data/gravelight/audio.json")


if __name__ == "__main__":
    main()
