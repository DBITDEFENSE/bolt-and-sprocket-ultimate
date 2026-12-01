#!/usr/bin/env python3
"""GRAVELIGHT T-354 (UPDATE 25 section 5): brass, movement and dive sounds, synthesized from scratch (no recordings).

gen_audio.py's DSP core, the way the blast and Sherman packs were made. License: Ours (original work). Keys:

  brass_tink_<surface>   a spent case landing on snow / wood / stone / metal / hay / earth / water (3 each)
  hull_tink_<surface>    a shotgun hull (plastic tube, brass head) on stone / wood / metal (3 each)
  clip_land_<surface>    the Garand's en-bloc clip landing on stone / wood / metal (3 each)
  footstep_earth, _water the two footstep surfaces the shared table added (5 each)
  gear_rattle, gear_rattle_sprint   buckles, a sling swivel, a canteen on a walking soldier (5 each)
  cloth_sprint_start / _stop, cloth_aim_in / _out   a jacket and a sling taking up the move (3 each)
  dive_whoosh, dive_thud, dive_grunt, getup_cloth   the dolphin dive (3-4 each)
  shove_swing, shove_hit, grab_cloth, shield_break, shield_throw   the shove, the grab, the shield (UPDATE 25 section 6)

The keys go into data/gravelight/audio.json as ONE block at the END of "sounds" (sorted); a key already there is
replaced. `LEVELS` holds each key's volume_db: they were set from the loudness tool
(gravelight/tools_src/u25_sound_levels.py) against the footsteps (-33.0 LUFS momentary at their -12 dB).

Run from the repo root:   python gravelight/tools_src/gen_audio_u25_brass.py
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

N, tax, white, nrm = A.N, A.tax, A.white, A.nrm
lp, hp, bp, reson = A.lp, A.hp, A.bp, A.reson
expenv, attack, place, fit, adsr = A.expenv, A.attack, A.place, A.fit, A.adsr
emit, reverb, zeros = A.emit, A.reverb, A.zeros
SR = A.SR
QUIET = dict(bus="SFX", attenuation="quiet")

# volume_db per key (set from the measured momentary loudness; see u25_sound_levels.py)
LEVELS = {
    "brass_tink_stone": -28.5, "brass_tink_metal": -26.0, "brass_tink_wood": -23.0, "brass_tink_snow": -31.5,
    "brass_tink_hay": -31.0, "brass_tink_earth": -29.0, "brass_tink_water": -29.0, "hull_tink_stone": -22.0,
    "hull_tink_wood": -23.0, "hull_tink_metal": -23.5, "clip_land_stone": -27.5, "clip_land_wood": -22.0,
    "clip_land_metal": -27.5, "footstep_earth": -13.0, "footstep_water": -13.0, "gear_rattle": -26.0,
    "gear_rattle_sprint": -25.0, "cloth_sprint_start": -30.5, "cloth_sprint_stop": -28.0, "cloth_aim_in": -31.0,
    "cloth_aim_out": -32.5, "dive_whoosh": -27.5, "dive_thud": -13.0, "dive_grunt": -20.0, "getup_cloth": -32.0,
    "shove_swing": -14.0, "shove_hit": -11.0, "grab_cloth": -22.0, "shield_break": -13.0, "shield_throw": -15.5,
}


def rings(t, parts):
    """Decaying sine partials [(freq, amp, tau)] summed."""
    return sum(a * np.sin(2 * np.pi * f * t) * np.exp(-t / d) for f, a, d in parts)


def tink_brass(r, surface: str):
    if surface in ("stone", "metal"):
        dur = 0.5 if surface == "stone" else 0.62
        n = N(dur)
        t = tax(n)
        f0 = r.uniform(3300, 4300)
        parts = [(f0, 1.0, 0.07), (f0 * 1.62, 0.6, 0.05), (f0 * 2.38, 0.35, 0.035), (f0 * 3.1, 0.2, 0.02)]
        if surface == "metal":
            parts += [(r.uniform(900, 1500), 0.5, 0.12), (r.uniform(2100, 2700), 0.4, 0.1)]
        x = rings(t, parts) * attack(n, 0.0004)
        x += 0.5 * hp(white(r, dur), 2500) * np.exp(-t / 0.002)
        out = zeros(dur)
        place(out, x, 0.0)
        place(out, rings(t[: N(0.3)], [(f0 * 1.03, 0.7, 0.05), (f0 * 1.7, 0.4, 0.03)]) * 0.45, r.uniform(0.07, 0.1))
        return out
    if surface == "wood":
        dur = 0.3
        n = N(dur)
        t = tax(n)
        x = A.thunk(r, r.uniform(820, 1100), 0.012, 0.12) * 0.9
        x = np.concatenate([x, np.zeros(max(0, n - len(x)))])[:n]
        x += rings(t, [(r.uniform(3300, 3900), 0.18, 0.03)])
        x += 0.5 * bp(white(r, dur), 1800, 5000) * np.exp(-t / 0.004)
        out = zeros(dur)
        place(out, x, 0.0)
        place(out, x * 0.4, r.uniform(0.07, 0.09))
        return out
    if surface == "snow":
        dur = 0.18
        x = lp(white(r, dur), 1400) * np.exp(-tax(N(dur)) / 0.018)
        return x + 0.3 * fit(A.thunk(r, 90, 0.02, dur), dur)
    if surface == "hay":
        dur = 0.2
        grains = np.zeros(N(dur))
        cnt = int(r.integers(14, 30))
        pos = (r.beta(1.2, 3.0, cnt) * len(grains)).astype(int)
        grains[pos] = r.uniform(-1, 1, cnt)
        return bp(grains, 1800, 7000) * 1.0
    if surface == "earth":
        dur = 0.25
        n = N(dur)
        x = fit(A.thunk(r, r.uniform(140, 190), 0.018, dur), dur)
        grains = np.zeros(n)
        cnt = int(r.integers(10, 24))
        pos = (r.beta(1.2, 3.0, cnt) * N(0.15)).astype(int)
        grains[pos] = r.uniform(-1, 1, cnt)
        return x * 0.8 + 0.8 * bp(grains, 800, 4500)
    if surface == "water":
        dur = 0.35
        n = N(dur)
        t = tax(n)
        f = 650 + 1250 * np.minimum(t / 0.07, 1.0)
        plink = np.sin(2 * np.pi * np.cumsum(f) / SR) * np.exp(-t / 0.045) * attack(n, 0.001)
        splash = bp(white(r, dur), 1500, 6500) * np.exp(-t / 0.02)
        return plink * 0.8 + splash * 0.6
    raise KeyError(surface)


def tink_hull(r, surface: str):
    dur = 0.34
    n = N(dur)
    t = tax(n)
    f = r.uniform(380, 520)
    x = rings(t, [(f, 1.0, 0.022), (f * 2.7, 0.5, 0.012), (r.uniform(1000, 1250), 0.4, 0.012)]) * attack(n, 0.0005)
    x += 0.4 * lp(white(r, dur), 3000) * np.exp(-t / 0.006)
    x += rings(t, [(r.uniform(3000, 3600), 0.3, 0.05), (r.uniform(5200, 5900), 0.15, 0.03)])     # the brass head
    if surface == "metal":
        x += rings(t, [(r.uniform(1100, 1500), 0.4, 0.1), (r.uniform(2300, 2900), 0.25, 0.08)])
    if surface == "wood":
        x = lp(x, 4000) * 0.9
    out = zeros(dur)
    place(out, x, 0.0)
    place(out, x * 0.45, r.uniform(0.08, 0.1))
    return out


def clip_land(r, surface: str):
    dur = 0.85
    n = N(dur)
    t = tax(n)
    f0 = r.uniform(1700, 2000)
    parts = [(f0, 1.0, 0.22), (f0 * 1.74, 0.7, 0.16), (f0 * 2.7, 0.45, 0.1), (f0 * 4.1, 0.25, 0.06)]
    body = 1.0
    if surface == "wood":
        parts = [(f0 * 0.9, 0.5, 0.08), (f0 * 1.5, 0.3, 0.05)]
        body = 0.7
    if surface == "metal":
        parts += [(r.uniform(600, 900), 0.5, 0.2)]
    x = rings(t, parts) * attack(n, 0.0004) * body
    x += 0.7 * hp(white(r, dur), 2200) * np.exp(-t / 0.004)
    if surface != "metal":
        th = A.thunk(r, r.uniform(180, 260), 0.02, 0.1)
        x[: len(th)] += 0.8 * th
    out = zeros(dur)
    place(out, x, 0.0)
    place(out, x * 0.5, r.uniform(0.09, 0.13))
    place(out, x * 0.22, r.uniform(0.2, 0.26))
    return out


def footstep_new(r, surface: str):
    if surface == "earth":
        dur = 0.34
        x = zeros(dur)
        grains = np.zeros(N(0.22))
        cnt = int(r.integers(50, 90))
        pos = (r.beta(1.3, 2.4, cnt) * len(grains)).astype(int)
        grains[pos] = r.uniform(-1, 1, cnt)
        g = bp(grains, 500, 4200)
        g = nrm(g) * adsr(len(g), 0.01, 0.0, 1.0, 0.1)
        place(x, g, 0.0, 0.6)
        place(x, A.thunk(r, r.uniform(60, 80), 0.04, 0.14), 0.0, 0.9)
        return lp(x, 5200)
    if surface == "water":
        dur = 0.5
        n = N(dur)
        t = tax(n)
        x = zeros(dur)
        sp = bp(white(r, dur), 400, 3600) * (np.exp(-t / 0.07) * attack(n, 0.004))
        place(x, sp, 0.0, 0.7)
        place(x, A.thunk(r, r.uniform(70, 95), 0.03, 0.14), 0.0, 0.5)
        for k in range(int(r.integers(2, 4))):
            fb = r.uniform(500, 1100)
            m = N(0.08)
            tb = tax(m)
            bub = np.sin(2 * np.pi * np.cumsum(fb * (1 + 1.5 * tb / 0.08)) / SR) * np.exp(-tb / 0.03)
            place(x, bub, r.uniform(0.04, 0.22), 0.28)
        return x
    raise KeyError(surface)


def gear_rattle(r, sprint: bool):
    dur = 0.42 if sprint else 0.36
    x = zeros(dur)
    clicks = int(r.integers(9, 14)) if sprint else int(r.integers(4, 8))
    for _ in range(clicks):
        at = r.uniform(0.0, dur * 0.7)
        place(x, A.mech_click(r, r.uniform(2400, 5800), 0.04, 0.003, 14), at, r.uniform(0.15, 0.45))
    n = N(0.2)
    place(x, reson(white(r, 0.2) * expenv(n, 0.01), r.uniform(900, 1300), 10) * expenv(n, 0.05), r.uniform(0.0, 0.05), 0.3 if sprint else 0.18)   # a canteen knock
    rust = bp(white(r, dur), 1500, 5500) * A.smooth_rand(r, dur, 30, 0.2, 1.0) * adsr(N(dur), 0.01, 0, 1, 0.2)
    place(x, rust, 0.0, 0.35 if sprint else 0.2)
    return x


def cloth(r, kind: str):
    if kind == "sprint_start":
        dur = 0.34
        n = N(dur)
        x = bp(white(r, dur), 500, 4200) * (np.sin(np.pi * np.linspace(0, 1, n)) ** 1.5) * A.smooth_rand(r, dur, 35, 0.4, 1.0)
        out = zeros(dur)
        place(out, x, 0.0)
        place(out, A.thunk(r, 85, 0.04, 0.1), 0.0, 0.25)
        place(out, A.mech_click(r, 3300, 0.04, 0.003), r.uniform(0.04, 0.1), 0.15)
        return out
    if kind == "sprint_stop":
        dur = 0.3
        n = N(dur)
        x = bp(white(r, dur), 400, 3200) * expenv(n, 0.08) * attack(n, 0.01) * A.smooth_rand(r, dur, 40, 0.3, 1.0)
        out = zeros(dur)
        place(out, x, 0.0)
        place(out, A.mech_click(r, r.uniform(2600, 3600), 0.04, 0.003), r.uniform(0.02, 0.08), 0.22)
        return out
    if kind == "aim_in":
        dur = 0.2
        n = N(dur)
        x = bp(white(r, dur), 900, 6000) * (np.sin(np.pi * np.linspace(0, 1, n) ** 0.7)) * A.smooth_rand(r, dur, 50, 0.4, 1.0)
        out = zeros(dur)
        place(out, x, 0.0)
        place(out, A.thunk(r, 140, 0.015, 0.06), 0.1, 0.15)
        return out
    if kind == "aim_out":
        dur = 0.18
        n = N(dur)
        x = bp(white(r, dur), 700, 5000) * (np.sin(np.pi * np.linspace(0, 1, n))) * A.smooth_rand(r, dur, 45, 0.4, 1.0)
        return x
    raise KeyError(kind)


def dive_whoosh(r):
    dur = 0.55
    n = N(dur)
    x = A.sweep_noise(r, dur, 350, 1900, 3.0) * (np.sin(np.pi * np.linspace(0, 1, n) ** 0.8) ** 1.5)
    flap = bp(white(r, dur), 300, 2500) * A.smooth_rand(r, dur, 22, 0.2, 1.0) * adsr(n, 0.05, 0, 1, 0.3)
    return x * 0.8 + 0.4 * flap


def dive_thud(r):
    dur = 0.55
    n = N(dur)
    t = tax(n)
    out = zeros(dur)
    place(out, A.kick(r, 1.0, r.uniform(95, 120), 38, 0.12, dur), 0.0)
    place(out, lp(white(r, 0.3), 1200) * expenv(N(0.3), 0.05), 0.0, 0.5)              # the body flattening
    place(out, bp(white(r, 0.3), 500, 4000) * expenv(N(0.3), 0.07) * A.smooth_rand(r, 0.3, 40, 0.3, 1.0), 0.02, 0.35)   # cloth and gear
    place(out, A.mech_click(r, r.uniform(2400, 3400), 0.05, 0.004), 0.015, 0.25)
    place(out, A.mech_click(r, r.uniform(2000, 3000), 0.05, 0.004), 0.07, 0.2)
    return out


def dive_grunt(r):
    dur = 0.32
    f0 = A.pitch_curve(r, dur, r.uniform(105, 125), [(0, 1.0), (0.25, 1.12), (1, 0.7)], 0.04, 6, 0.01, 0.01)
    x = A.voice(r, dur, f0, ["ah", "o"], 0.95, 0.5, 0.5, 0.2, 1.6)
    x = x * adsr(N(dur), 0.015, 0.1, 0.55, 0.15)
    br = bp(white(r, dur), 700, 3500) * adsr(N(dur), 0.04, 0.0, 0.6, 0.18) * 0.35
    return lp(x, 4200) + br


def getup_cloth(r):
    dur = 0.6
    n = N(dur)
    x = bp(white(r, dur), 450, 4500) * A.smooth_rand(r, dur, 28, 0.15, 1.0) * (np.sin(np.pi * np.linspace(0, 1, n)) ** 1.2)
    out = zeros(dur)
    place(out, x, 0.0, 0.8)
    place(out, A.thunk(r, 95, 0.05, 0.12), 0.05, 0.3)
    place(out, A.mech_click(r, 3000, 0.05, 0.004), 0.3, 0.2)
    return out


def shove_swing(r):
    dur = 0.3
    n = N(dur)
    x = A.sweep_noise(r, dur, 400, 1700, 3.0) * (np.sin(np.pi * np.linspace(0, 1, n) ** 0.8) ** 1.4)
    flap = bp(white(r, dur), 500, 3500) * A.smooth_rand(r, dur, 30, 0.2, 1.0) * adsr(n, 0.04, 0, 1, 0.15)
    return x * 0.7 + 0.35 * flap


def shove_hit(r):
    dur = 0.5
    out = zeros(dur)
    place(out, A.kick(r, 1.0, r.uniform(115, 140), 48, 0.1, dur), 0.0)
    place(out, bp(white(r, 0.2), 350, 3200) * expenv(N(0.2), 0.035), 0.0, 0.8)                      # the slap on cloth and flesh
    place(out, A.mech_click(r, r.uniform(1500, 2300), 0.05, 0.004), 0.01, 0.3)                       # a bone knock
    place(out, bp(white(r, 0.25), 500, 4000) * expenv(N(0.25), 0.07) * A.smooth_rand(r, 0.25, 40, 0.3, 1.0), 0.03, 0.35)
    return out


def grab_cloth(r):
    dur = 0.34
    n = N(dur)
    x = bp(white(r, dur), 450, 3800) * A.smooth_rand(r, dur, 32, 0.25, 1.0) * adsr(n, 0.02, 0.1, 0.8, 0.12)
    out = zeros(dur)
    place(out, x, 0.0, 0.8)
    place(out, A.thunk(r, r.uniform(90, 120), 0.03, 0.1), 0.02, 0.35)
    place(out, A.mech_click(r, r.uniform(2400, 3200), 0.04, 0.003), 0.05, 0.12)                      # a buckle taken up in the fist
    return out


def shield_break(r):
    dur = 0.8
    out = zeros(dur)
    place(out, A.kick(r, 1.0, r.uniform(85, 105), 34, 0.15, dur), 0.0, 0.9)
    for k in range(int(r.integers(3, 6))):                                                            # cracks, one after another
        at = r.uniform(0.0, 0.25)
        place(out, A.mech_click(r, r.uniform(700, 1700), 0.06, 0.006, 8), at, r.uniform(0.3, 0.6))
    n = N(0.5)
    place(out, hp(white(r, 0.5), 1500) * np.sin(np.pi * np.linspace(0, 1, n) ** 0.7) * A.smooth_rand(r, 0.5, 45, 0.3, 1.0), 0.05, 0.4)   # cloth tearing
    place(out, lp(white(r, 0.4), 900) * expenv(N(0.4), 0.09), 0.02, 0.5)
    return out


def shield_throw(r):
    dur = 0.5
    n = N(dur)
    x = A.sweep_noise(r, dur, 300, 2200, 3.0) * (np.sin(np.pi * np.linspace(0, 1, n) ** 0.7) ** 1.3)
    out = zeros(dur)
    place(out, x, 0.0, 0.7)
    f0 = A.pitch_curve(r, 0.3, r.uniform(120, 140), [(0, 0.9), (0.3, 1.15), (1, 0.8)], 0.04, 6, 0.01, 0.01)
    g = A.voice(r, 0.3, f0, ["ah", "o"], 0.95, 0.5, 0.5, 0.2, 1.6) * adsr(N(0.3), 0.01, 0.08, 0.5, 0.12)
    place(out, lp(g, 4200), 0.05, 0.6)                                                                # the effort of the throw
    place(out, A.thunk(r, 100, 0.04, 0.1), 0.18, 0.3)
    place(out, bp(white(r, 0.3), 450, 3500) * expenv(N(0.3), 0.06), 0.1, 0.3)
    return out


def meta(key, **extra):
    d = dict(volume_db=LEVELS[key], max_voices=3, pitch=[0.96, 1.05], **QUIET)
    d.update(extra)
    return d


def gen():
    for surface in ["stone", "metal", "wood", "snow", "hay", "earth", "water"]:
        key = "brass_tink_" + surface
        for i in A.variants(3):
            r = A.rng_for("%s%d" % (key, i))
            emit(key, "sfx/brass/%s_%02d" % (key, i), reverb(tink_brass(r, surface), r, 0.25, 0.05, 6000), -1.5,
                 **meta(key, pitch=[0.9, 1.15], vol_jitter_db=2.0, max_voices=3))
    for surface in ["stone", "wood", "metal"]:
        key = "hull_tink_" + surface
        for i in A.variants(3):
            r = A.rng_for("%s%d" % (key, i))
            emit(key, "sfx/brass/%s_%02d" % (key, i), reverb(tink_hull(r, surface), r, 0.25, 0.05, 6000), -1.5,
                 **meta(key, pitch=[0.9, 1.1], vol_jitter_db=2.0))
        key = "clip_land_" + surface
        for i in A.variants(3):
            r = A.rng_for("%s%d" % (key, i))
            emit(key, "sfx/brass/%s_%02d" % (key, i), reverb(clip_land(r, surface), r, 0.3, 0.06, 6000), -1.5,
                 **meta(key, pitch=[0.95, 1.05], vol_jitter_db=1.0, max_voices=2))
    for surface in ["earth", "water"]:
        key = "footstep_" + surface
        for i in A.variants(5):
            r = A.rng_for("step_%s%d" % (surface, i))
            emit(key, "sfx/player/footstep_%s_%02d" % (surface, i), reverb(footstep_new(r, surface), r, 0.3, 0.06, 5000), -1.5,
                 bus="SFX", volume_db=LEVELS[key], pitch=[0.94, 1.06], vol_jitter_db=2.0, max_voices=3, attenuation="quiet")
    for sprint in (False, True):
        key = "gear_rattle_sprint" if sprint else "gear_rattle"
        for i in A.variants(5):
            r = A.rng_for("%s%d" % (key, i))
            emit(key, "sfx/player/%s_%02d" % (key, i), gear_rattle(r, sprint), -1.5,
                 bus="SFX", volume_db=LEVELS[key], pitch=[0.95, 1.06], vol_jitter_db=1.5, max_voices=2, attenuation="quiet")
    for kind in ["sprint_start", "sprint_stop", "aim_in", "aim_out"]:
        key = "cloth_" + kind
        for i in A.variants(3):
            r = A.rng_for("%s%d" % (key, i))
            emit(key, "sfx/player/%s_%02d" % (key, i), cloth(r, kind), -1.5,
                 bus="SFX", volume_db=LEVELS[key], pitch=[0.95, 1.06], vol_jitter_db=1.0, max_voices=1, attenuation="quiet")
    for key, fn, cnt, mv in [("dive_whoosh", dive_whoosh, 3, 1), ("dive_thud", dive_thud, 3, 1), ("dive_grunt", dive_grunt, 4, 1),
                             ("getup_cloth", getup_cloth, 3, 1), ("shove_swing", shove_swing, 3, 2), ("grab_cloth", grab_cloth, 3, 2)]:
        for i in A.variants(cnt):
            r = A.rng_for("%s%d" % (key, i))
            emit(key, "sfx/player/%s_%02d" % (key, i), fn(r), -1.5,
                 bus="SFX", volume_db=LEVELS[key], pitch=[0.96, 1.05], vol_jitter_db=1.0, max_voices=mv, attenuation="quiet")


    for key, fn, mv in [("shove_hit", shove_hit, 3), ("shield_break", shield_break, 2), ("shield_throw", shield_throw, 2)]:   # played in 3D (shove_hit, shield_break) or 2D by the shield code
        for i in A.variants(3):
            r = A.rng_for("%s%d" % (key, i))
            emit(key, "sfx/player/%s_%02d" % (key, i), reverb(fn(r), r, 0.3, 0.06, 6000), -1.5,
                 bus="SFX", volume_db=LEVELS[key], pitch=[0.92, 1.08], vol_jitter_db=1.0, max_voices=mv, attenuation="world" if key != "shield_throw" else "quiet")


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
    os.makedirs(os.path.join(A.GL, "audio", "sfx", "brass"), exist_ok=True)
    gen()
    write_manifest()
    total = sum(s for _, s in A.STATS)
    print(f"gen_audio_u25_brass: wrote {len(A.STATS)} files ({total:.1f} s of audio), {len(A.KEYS)} keys merged into data/gravelight/audio.json")


if __name__ == "__main__":
    main()
