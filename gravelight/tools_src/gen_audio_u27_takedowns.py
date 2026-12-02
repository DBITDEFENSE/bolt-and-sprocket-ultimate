#!/usr/bin/env python3
"""GRAVELIGHT T-362 (UPDATE 27 section 2): the takedown sounds, synthesized from scratch (no recordings).

gen_audio.py's DSP core, the way gen_audio_u25_brass.py made the shove and shield sounds. License: Ours (original
work). One distinct sound per takedown kind (TakedownAnim plays them; takedown_fx.json moves.<id>.fx names the key):

  takedown_knife     a blade driven in: a wet thud, a short cloth tear, a bone tick (3)
  takedown_gun       a point-blank shot into a body: a muffled body thump under the gun's own report (3)
  takedown_hands     a bare-handed blow: a heavy fist on bone, a grunt of breath (3)
  takedown_neck      a neck turned: a cloth grip and a dry crack (3)
  takedown_world     a body against the world: a heavy slam with wood and grit in it (3)
  takedown_shield    the held body finished: a slam and a blade (3)
  takedown_special   the special and the wonder weapon: a glassy, ringing hit (3)
  takedown_boss      the boss's finisher: a deep, long impact (2)
  takedown_cloth     the move's start: a jacket and a grip taken (3)
  takedown_meter     the combo meter's tick: a short rising bell note (TakedownHud raises its pitch per link) (1)
  takedown_reward    a chain reward at x3 / x5 / x8: a bright two-note chime (1)

The keys go into data/gravelight/audio.json as ONE block at the END of "sounds" (sorted); a key already there is
replaced. LEVELS holds each key's volume_db, set against the shove sounds (shove_hit -11, shove_swing -14).

Run from the repo root:   python gravelight/tools_src/gen_audio_u27_takedowns.py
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

N, tax, white = A.N, A.tax, A.white
lp, hp, bp = A.lp, A.hp, A.bp
expenv, attack, place, fit, adsr = A.expenv, A.attack, A.place, A.fit, A.adsr
emit, reverb, zeros = A.emit, A.reverb, A.zeros
SR = A.SR

LEVELS = {
    "takedown_knife": -10.0, "takedown_gun": -12.0, "takedown_hands": -10.0, "takedown_neck": -12.0,
    "takedown_world": -9.0, "takedown_shield": -10.0, "takedown_special": -11.0, "takedown_boss": -7.0,
    "takedown_cloth": -18.0, "takedown_meter": -14.0, "takedown_reward": -13.0,
}


def rings(t, parts):
    return sum(a * np.sin(2 * np.pi * f * t) * np.exp(-t / d) for f, a, d in parts)


def flesh(r, dur=0.25, lo=250, hi=2600, tau=0.05):
    return bp(white(r, dur), lo, hi) * expenv(N(dur), tau)


def knife(r):
    dur = 0.6
    out = zeros(dur)
    place(out, A.kick(r, 0.8, r.uniform(150, 180), 60, 0.07, 0.4), 0.0, 0.7)              # the hand meets the body
    place(out, flesh(r, 0.3, 300, 2400, 0.06), 0.0, 0.9)                                     # wet entry
    tear = bp(white(r, 0.12), 1500, 6000) * A.smooth_rand(r, 0.12, 120, 0.2, 1.0) * expenv(N(0.12), 0.04)
    place(out, tear, 0.012, 0.45)                                                            # the cloth parts
    place(out, A.mech_click(r, r.uniform(1800, 2600), 0.05, 0.003), 0.02, 0.25)             # a rib
    return out


def gun(r):
    dur = 0.7
    out = zeros(dur)
    place(out, A.kick(r, 1.0, r.uniform(90, 110), 40, 0.12, 0.6), 0.0, 1.0)                 # the muzzle against the body
    place(out, lp(white(r, 0.3), 1200) * expenv(N(0.3), 0.05), 0.0, 0.8)
    place(out, flesh(r, 0.35, 200, 1800, 0.08), 0.005, 0.7)
    return out


def hands(r):
    dur = 0.55
    out = zeros(dur)
    place(out, A.kick(r, 1.0, r.uniform(120, 150), 50, 0.08, 0.4), 0.0, 1.0)
    place(out, bp(white(r, 0.18), 400, 3500) * expenv(N(0.18), 0.03), 0.0, 0.8)            # knuckles on skin
    place(out, A.mech_click(r, r.uniform(1300, 1900), 0.06, 0.005), 0.008, 0.4)             # bone
    breath = bp(white(r, 0.22), 600, 2400) * adsr(N(0.22), 0.01, 0.05, 0.6, 0.14)
    place(out, breath, 0.03, 0.25)
    return out


def neck(r):
    dur = 0.5
    out = zeros(dur)
    grip = bp(white(r, 0.2), 450, 3800) * A.smooth_rand(r, 0.2, 40, 0.3, 1.0) * adsr(N(0.2), 0.02, 0.05, 0.7, 0.1)
    place(out, grip, 0.0, 0.5)
    for i in range(3):                                                                       # the crack: a few dry ticks
        place(out, A.mech_click(r, r.uniform(1600, 3000), 0.04, 0.0025), 0.06 + 0.012 * i + r.uniform(0, 0.004), 0.7 - 0.15 * i)
    place(out, A.thunk(r, 140, 0.03, 0.12), 0.06, 0.4)
    return out


def world(r):
    dur = 0.9
    out = zeros(dur)
    place(out, A.kick(r, 1.0, r.uniform(80, 100), 36, 0.18, 0.8), 0.0, 1.0)                 # the body hits
    place(out, A.thunk(r, r.uniform(180, 240), 0.05, 0.3), 0.004, 0.6)                       # wood / stone
    grit = np.zeros(N(0.4))
    cnt = int(r.integers(30, 60))
    pos = (r.beta(1.2, 4.0, cnt) * len(grit)).astype(int)
    grit[pos] = r.uniform(-1, 1, cnt)
    place(out, bp(grit, 1200, 7000), 0.01, 0.5)                                             # grit and splinters
    place(out, flesh(r, 0.3, 200, 2000, 0.07), 0.0, 0.6)
    return out


def shield(r):
    dur = 0.7
    out = zeros(dur)
    place(out, A.kick(r, 1.0, r.uniform(100, 130), 45, 0.12, 0.6), 0.0, 0.9)
    place(out, knife(r)[: N(0.4)], 0.08, 0.8)
    return out


def special(r):
    dur = 1.0
    n = N(dur)
    t = tax(n)
    f0 = r.uniform(1100, 1400)
    ring = rings(t, [(f0, 1.0, 0.25), (f0 * 2.76, 0.5, 0.15), (f0 * 5.4, 0.3, 0.08)]) * attack(n, 0.001)
    out = zeros(dur)
    place(out, ring, 0.0, 0.5)
    place(out, A.kick(r, 0.9, r.uniform(110, 140), 45, 0.1, 0.5), 0.0, 0.8)
    place(out, hp(white(r, 0.2), 3000) * expenv(N(0.2), 0.02), 0.0, 0.5)                    # the shards
    return out


def boss(r):
    dur = 1.6
    out = zeros(dur)
    place(out, A.kick(r, 1.0, r.uniform(60, 70), 28, 0.4, 1.4), 0.0, 1.0)
    place(out, lp(white(r, 0.8), 900) * expenv(N(0.8), 0.18), 0.0, 0.7)
    place(out, knife(r), 0.0, 0.6)
    return out


def cloth(r):
    dur = 0.32
    n = N(dur)
    x = A.sweep_noise(r, dur, 500, 1600, 3.0) * (np.sin(np.pi * np.linspace(0, 1, n) ** 0.7) ** 1.5)
    rustle = bp(white(r, dur), 700, 4500) * A.smooth_rand(r, dur, 36, 0.2, 1.0) * adsr(n, 0.03, 0.05, 0.8, 0.12)
    return x * 0.6 + rustle * 0.5


def bell(f0, dur):
    n = N(dur)
    t = tax(n)
    return rings(t, [(f0, 1.0, 0.18), (f0 * 2.0, 0.35, 0.1), (f0 * 3.01, 0.15, 0.06)]) * attack(n, 0.002)


def meter(_r):
    out = zeros(0.4)
    place(out, bell(880.0, 0.4), 0.0, 1.0)
    return out


def reward(_r):
    out = zeros(0.8)
    place(out, bell(988.0, 0.5), 0.0, 0.8)
    place(out, bell(1318.5, 0.6), 0.09, 1.0)
    return out


SOUNDS = [
    # key, fn, variants, max_voices, attenuation, reverb
    ("takedown_knife", knife, 3, 2, "world", True),
    ("takedown_gun", gun, 3, 2, "world", True),
    ("takedown_hands", hands, 3, 2, "world", True),
    ("takedown_neck", neck, 3, 2, "world", True),
    ("takedown_world", world, 3, 2, "world", True),
    ("takedown_shield", shield, 3, 2, "world", True),
    ("takedown_special", special, 3, 2, "world", True),
    ("takedown_boss", boss, 2, 1, "world", True),
    ("takedown_cloth", cloth, 3, 2, "quiet", False),
    ("takedown_meter", meter, 1, 2, "quiet", False),
    ("takedown_reward", reward, 1, 1, "quiet", False),
]


def gen():
    for key, fn, cnt, mv, att, rv in SOUNDS:
        ui = key in ("takedown_meter", "takedown_reward")
        for i in A.variants(cnt):
            r = A.rng_for("%s%d" % (key, i))
            x = fn(r)
            if rv:
                x = reverb(x, r, 0.35, 0.08, 6000)
            emit(key, "sfx/player/%s_%02d" % (key, i), x, -1.5,
                 bus="SFX", volume_db=LEVELS[key], pitch=[1.0, 1.0] if ui else [0.94, 1.06],
                 vol_jitter_db=0.0 if ui else 1.0, max_voices=mv, attenuation=att)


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
    os.makedirs(os.path.join(A.GL, "audio", "sfx", "player"), exist_ok=True)
    gen()
    write_manifest()
    total = sum(s for _, s in A.STATS)
    print(f"gen_audio_u27_takedowns: wrote {len(A.STATS)} files ({total:.1f} s of audio), {len(A.KEYS)} keys merged into data/gravelight/audio.json")


if __name__ == "__main__":
    main()
