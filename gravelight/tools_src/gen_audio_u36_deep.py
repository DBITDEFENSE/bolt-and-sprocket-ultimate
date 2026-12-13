#!/usr/bin/env python3
"""Claude Zombies UPDATE 36 (The Deep): the new sounds, synthesized from scratch (no recordings). gen_audio.py's DSP
core, as gen_audio_t412_knife.py. License: Ours (original work).

  jingle_mole_rat_rum      T-418: the tonic's jingle, a miner's work song in A minor on a squeezebox over a bowed-saw
                           drone, a pick on stone counting four, a shovel scrape on the third beat, ending in a
                           trickle of earth and one low pick (1)
  perk_hum_mole_rat_rum    T-418: the cabinet's hum, the mains, the neon, a slow drip and a far-off scraping (loop)
  ambush_burst_ceiling     T-419: earth and roots tearing out of the roof, clods landing (3)
  ambush_burst_floor       T-419: hands out of packed earth, a wet suck (3)
  ambush_burst_wall        T-419: a coffin niche or crate stack bursting, wood and stone (3)
  ambush_grab_snarl        T-419: the thing's noise in your face, close, wet (4)
  ambush_struggle          T-419: cloth and boots and breath in a struggle (3)
  ambush_tell              T-419: the small wrong sound before a grab, a dribble of grit and a creak (4)
  deep_power_trip          T-419: the Deep's lamps dying down the corridor, a relay clunk and a hum that sags (1)
  deep_cave_in             T-419: a section of roof coming down, timbers cracking, a long settle (2)
  deep_tremor              T-418/T-419: Mole Rat II's tremor sense, a low pulse you feel more than hear (2)
  deep_far_voice           T-419: a voice from the wrong direction, a word you can't make out (3)
  player_gasp              T-421: a sharp intake of breath (4)
  player_breath_fast       T-421: quick shaky breathing after a scare (loop)
  chute_deploy             T-420: a canopy cracking open and filling (2)
  snatch_screech           T-420: the Nachtmahr's dive screech, far to near (2)

The keys go into data/gravelight/audio.json as ONE block at the END of "sounds" (sorted); a key already there is
replaced.

Run from the repo root:   python gravelight/tools_src/gen_audio_u36_deep.py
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


def squeeze(r, f, sec, vel=1.0):
    """A squeezebox reed pair: two saws a few cents apart and the octave reed, bellows swell, a little tremolo."""
    n = N(sec)
    t = tax(n)
    x = A.saw(f, sec) + A.saw(f * 1.0035, sec) + 0.35 * A.square(f * 2.0, sec)
    x = bp(x[:n], 180, 3600)
    x = x * adsr(n, 0.04, 0.08, 0.8, 0.12) * (0.9 + 0.1 * np.sin(2 * np.pi * 5.6 * t))
    return A.nrm(x) * vel


def pick(r, vel=1.0, low=False):
    """A pick striking stone: a hard click, a short stone knock."""
    out = zeros(0.25)
    place(out, A.mech_click(r, r.uniform(2400, 3200) if not low else r.uniform(900, 1200), 0.06, 0.003), 0.0, 0.7 * vel)
    place(out, A.thunk(r, r.uniform(160, 220) if not low else r.uniform(80, 110), 0.04, 0.2), 0.0, 0.8 * vel)
    return out


def shovel(r, vel=1.0):
    return A.scrape(r, 0.22, 500, 3200, 60.0) * expenv(N(0.22), 0.09) * vel


def trickle(r, sec=0.9, amp=1.0):
    return A.crackle(r, sec, 140.0, amp, 1200, 7000) * np.linspace(1.0, 0.0, N(sec)) ** 1.5


def jingle(r):
    """Mole Rat Rum: a miner's work song in A minor, 104 BPM. The pick counts four, the squeezebox plays two bars of
    the tune over a bowed-saw drone on A, a shovel scrapes on each bar's third beat, and the end is a trickle of earth
    and one low pick."""
    hz = A.hz
    beat = 60.0 / 104.0
    total = beat * 12 + 2.4
    x = zeros(total)
    for k in range(4):                                                                        # the count-in
        place(x, pick(r, 0.9 if k < 3 else 1.1), k * beat, 0.32)
    tune = [("A4", 1), ("C5", 1), ("E5", 1), ("D5", 0.5), ("C5", 0.5), ("B4", 1), ("G4", 1), ("A4", 2)]
    t0 = 4 * beat
    at = t0
    for nm, d in tune:
        place(x, squeeze(r, hz(nm), d * beat * 0.95), at, 0.2)
        place(x, squeeze(r, hz(nm) / 2, d * beat * 0.95, 0.5), at, 0.12)                       # the left hand
        at += d * beat
    for bar in range(2):
        place(x, shovel(r), t0 + (bar * 4 + 2) * beat, 0.22)
    saw_n = N(8 * beat + 1.2)
    t = tax(saw_n)
    f = hz("A2") * (1 + 0.004 * np.sin(2 * np.pi * 4.8 * t))
    bow = np.sin(2 * np.pi * np.cumsum(f) / SR) * adsr(saw_n, 0.6, 0.2, 0.8, 1.0) * 0.5
    bow += 0.3 * np.sin(2 * np.pi * np.cumsum(f * 2) / SR) * adsr(saw_n, 0.6, 0.2, 0.8, 1.0)
    place(x, bow, t0, 0.1)                                                                    # the bowed saw's drone
    place(x, trickle(r, 1.2, 1.0), t0 + 8 * beat + 0.1, 0.18)
    place(x, pick(r, 1.0, True), t0 + 8 * beat + 1.0, 0.36)                                     # one low pick
    return reverb(lp(x, 7500), r, 1.1, 0.28)


def hum(r):
    dur = 4.0
    n = N(dur)
    t = tax(n)
    mains = sum(a * np.sin(2 * np.pi * 50 * h * t + r.uniform(0, 6)) for h, a in [(1, 1.0), (2, 0.5), (3, 0.3), (4, 0.15)])
    neon = A.loopify(A.nrm(bp(white(r, dur + 0.3), 1800, 4500)), 0.3) * (0.5 + 0.5 * np.abs(np.sin(2 * np.pi * 50 * t))) * 0.1
    drip = zeros(dur)
    for k in range(3):                                                                         # water somewhere behind it
        place(drip, A.bell(r, r.uniform(1400, 1900), 0.4, 0.08, 0.9, 1.0), 0.4 + k * 1.33, 0.12)
    far = A.loopify(bp(white(r, dur + 0.3), 300, 1200), 0.3) * (0.3 + 0.7 * np.abs(np.sin(2 * np.pi * 0.5 * t)) ** 6) * 0.05
    return 0.3 * mains + neon + drip + far


def ceiling(r):
    """Earth and roots tearing out of the roof, then the clods landing."""
    out = zeros(1.3)
    tear = bp(white(r, 0.5), 200, 2400) * A.smooth_rand(r, 0.5, 60, 0.2, 1.0) * adsr(N(0.5), 0.02, 0.1, 0.7, 0.25)
    place(out, tear, 0.0, 0.9)
    for k in range(4):                                                                         # roots snapping
        place(out, A.mech_click(r, r.uniform(500, 900), 0.07, 0.01, 6), 0.03 + k * 0.07, 0.5)
    for k in range(9):                                                                         # clods landing
        place(out, A.thunk(r, r.uniform(90, 180), 0.04, 0.15), 0.28 + k * 0.07 + r.uniform(0, 0.05), 0.5 * (1 - k * 0.07))
    place(out, trickle(r, 0.9, 0.6), 0.35, 0.4)
    return out


def floor_hands(r):
    out = zeros(0.9)
    burst = lp(white(r, 0.25), 1200) * expenv(N(0.25), 0.06)
    place(out, burst, 0.0, 0.8)
    suck = bp(white(r, 0.3), 250, 1400) * np.linspace(0.3, 1.0, N(0.3)) ** 2 * expenv(N(0.3), 0.15)
    place(out, suck, 0.12, 0.6)
    for k in range(5):
        place(out, A.thunk(r, r.uniform(120, 200), 0.03, 0.12), 0.05 + k * 0.05, 0.35)
    return out


def wall_burst(r):
    out = zeros(1.0)
    place(out, A.kick(r, 0.8, r.uniform(90, 120), 45, 0.1, 0.5), 0.0, 0.7)
    for k in range(6):                                                                         # boards and stone
        place(out, A.mech_click(r, r.uniform(700, 1500), 0.08, 0.012, 8), 0.0 + k * 0.045, 0.45)
    place(out, bp(white(r, 0.6), 300, 3000) * expenv(N(0.6), 0.18), 0.02, 0.5)
    return out


def snarl(r):
    sec = r.uniform(0.9, 1.3)
    f0 = r.uniform(85, 120)
    v = A.voice(r, sec, f0, ["a", "o", "u"], shift=0.8, breath=0.5, rasp=0.8)
    wet = bp(white(r, sec), 400, 2400) * A.smooth_rand(r, sec, 25, 0.1, 1.0) * 0.25
    return A.sat(v + wet[:len(v)], 2.5)


def struggle(r):
    out = zeros(1.4)
    for k in range(6):                                                                         # cloth wrenched
        place(out, bp(white(r, 0.18), 800, 4000) * adsr(N(0.18), 0.02, 0.05, 0.5, 0.08), k * 0.21 + r.uniform(0, 0.05), 0.4)
    for k in range(3):                                                                         # boots on stone
        place(out, A.thunk(r, r.uniform(140, 200), 0.03, 0.1), 0.1 + k * 0.4, 0.5)
    place(out, A.voice(r, 0.5, r.uniform(150, 190), ["e", "a"], breath=0.9, rasp=0.2), 0.3, 0.4)
    return out


def tell(r):
    out = zeros(1.2)
    place(out, trickle(r, 0.8, 0.5), 0.0, 0.5)
    creak = A.saw(r.uniform(70, 110), 0.5)
    creak = bp(creak[:N(0.5)], 300, 1600) * A.smooth_rand(r, 0.5, 18, 0.0, 1.0) * expenv(N(0.5), 0.2)
    place(out, creak, 0.4, 0.4)
    return out


def power_trip(r):
    out = zeros(3.2)
    place(out, A.mech_click(r, 600, 0.12, 0.02, 4), 0.0, 0.9)                                  # the relay
    n = N(2.8)
    t = tax(n)
    f = 100 * np.exp(-t * 0.9) + 20
    sag = np.sin(2 * np.pi * np.cumsum(f) / SR) * np.exp(-t * 0.8)
    place(out, sag, 0.05, 0.5)
    for k in range(5):                                                                         # lamps going down the line
        place(out, A.mech_click(r, r.uniform(2500, 4000), 0.03, 0.003), 0.3 + k * 0.45, 0.3 * (1 - k * 0.12))
    return out


def cave_in(r):
    out = zeros(3.6)
    place(out, A.kick(r, 1.0, 70, 30, 0.4, 1.2), 0.0, 0.9)
    for k in range(7):                                                                         # timbers cracking
        place(out, A.mech_click(r, r.uniform(400, 900), 0.1, 0.02, 5), k * 0.11 + r.uniform(0, 0.04), 0.5)
    rubble = lp(white(r, 2.4), 900) * A.smooth_rand(r, 2.4, 8, 0.3, 1.0) * adsr(N(2.4), 0.05, 0.4, 0.6, 1.4)
    place(out, rubble, 0.1, 0.8)
    place(out, trickle(r, 1.4, 0.7), 2.0, 0.4)
    return out


def tremor(r):
    out = zeros(1.4)
    n = N(1.2)
    t = tax(n)
    pulse = np.sin(2 * np.pi * 34 * t) * (np.sin(np.pi * t / 1.2) ** 2) * (0.7 + 0.3 * np.sin(2 * np.pi * 7 * t))
    place(out, pulse, 0.0, 1.0)
    place(out, trickle(r, 0.6, 0.3), 0.5, 0.3)
    return out


def far_voice(r):
    sec = r.uniform(0.6, 0.9)
    v = A.voice(r, sec, r.uniform(110, 150), [r.choice(["a", "e", "o"]), r.choice(["u", "i"])], breath=0.6, rasp=0.1)
    return reverb(lp(v, 1400), r, 2.2, 0.6)


def gasp(r):
    sec = r.uniform(0.35, 0.5)
    n = N(sec)
    x = bp(white(r, sec), 900, 4200) * adsr(n, 0.05, 0.1, 0.6, 0.15) * np.linspace(0.6, 1.0, n)
    return A.formant(x, "a", r.uniform(1.0, 1.15))


def breath_fast(r):
    dur = 4.0
    out = zeros(dur)
    k = 0
    at = 0.0
    while at < dur - 0.3:
        sec = r.uniform(0.22, 0.3)
        x = bp(white(r, sec), 700 if k % 2 else 1100, 3800) * adsr(N(sec), 0.04, 0.05, 0.6, 0.1)
        place(out, A.formant(x, "o" if k % 2 else "a"), at, 0.5 if k % 2 else 0.4)
        at += sec + r.uniform(0.08, 0.16)
        k += 1
    return A.loopify(out, 0.2)


def chute(r):
    out = zeros(1.6)
    place(out, A.mech_click(r, 900, 0.06, 0.01, 6), 0.0, 0.6)                                  # the ripcord
    rip = bp(white(r, 0.3), 1200, 6000) * expenv(N(0.3), 0.08)
    place(out, rip, 0.05, 0.6)
    fill = lp(white(r, 1.0), 700) * A.smooth_rand(r, 1.0, 14, 0.2, 1.0) * adsr(N(1.0), 0.1, 0.3, 0.5, 0.5)
    place(out, fill, 0.15, 0.7)
    place(out, A.kick(r, 0.7, 80, 40, 0.15, 0.5), 0.55, 0.7)                                   # the canopy snapping full
    return out


def screech(r):
    sec = 1.6
    n = N(sec)
    t = tax(n)
    f = 900 + 700 * (t / sec) + 120 * np.sin(2 * np.pi * 11 * t)
    s = np.sin(2 * np.pi * np.cumsum(f) / SR) + 0.5 * np.sin(2 * np.pi * np.cumsum(f * 1.5) / SR)
    noise = bp(white(r, sec), 1500, 6000) * 0.5
    x = (s + noise[:n]) * np.linspace(0.2, 1.0, n) ** 2 * adsr(n, 0.05, 0.1, 1.0, 0.2)
    return A.sat(x, 2.0)


LEVELS = {"ambush_burst_ceiling": -2.0, "ambush_burst_floor": -4.0, "ambush_burst_wall": -3.0, "ambush_grab_snarl": -8.0,
          "ambush_struggle": -6.0, "ambush_tell": -12.0, "deep_cave_in": 0.0, "deep_tremor": -4.0, "deep_far_voice": -14.0,
          "player_gasp": -6.0, "chute_deploy": -3.0, "snatch_screech": -5.0}

SOUNDS = [
    ("ambush_burst_ceiling", ceiling, 3, 2, "world", "sfx/deep"),
    ("ambush_burst_floor", floor_hands, 3, 2, "world", "sfx/deep"),
    ("ambush_burst_wall", wall_burst, 3, 2, "world", "sfx/deep"),
    ("ambush_grab_snarl", snarl, 4, 2, "quiet", "sfx/deep"),
    ("ambush_struggle", struggle, 3, 2, "quiet", "sfx/deep"),
    ("ambush_tell", tell, 4, 2, "quiet", "sfx/deep"),
    ("deep_cave_in", cave_in, 2, 1, "world", "sfx/deep"),
    ("deep_tremor", tremor, 2, 1, "quiet", "sfx/deep"),
    ("deep_far_voice", far_voice, 3, 1, "world", "sfx/deep"),
    ("player_gasp", gasp, 4, 1, "quiet", "sfx/player"),
    ("chute_deploy", chute, 2, 2, "world", "sfx/deep"),
    ("snatch_screech", screech, 2, 2, "world", "sfx/deep"),
]


def gen():
    for key, fn, cnt, mv, att, folder in SOUNDS:
        for i in A.variants(cnt):
            r = A.rng_for("u36%s%d" % (key, i))
            emit(key, "%s/%s_%02d" % (folder, key, i), fn(r), -1.5, bus="SFX", volume_db=LEVELS[key], pitch=[0.94, 1.06],
                 vol_jitter_db=1.0, max_voices=mv, attenuation=att)
    r = A.rng_for("u36_jingle")
    emit("jingle_mole_rat_rum", "jingles/mole_rat_rum_01", jingle(r), -2.0, bus="Jingles", volume_db=-4.0, max_voices=1,
         pitch=[1.0, 1.0], attenuation="world")
    r = A.rng_for("u36_hum")
    emit("perk_hum_mole_rat_rum", "sfx/world/perks/hum_mole_rat_rum", hum(r), -6.0, loop=True, bus="SFX", volume_db=-10.0,
         pitch=[1.0, 1.0], max_voices=1, attenuation="hum")
    r = A.rng_for("u36_power")
    emit("deep_power_trip", "sfx/deep/deep_power_trip", power_trip(r), -2.0, bus="SFX", volume_db=-2.0, max_voices=1,
         pitch=[1.0, 1.0], attenuation="world")
    r = A.rng_for("u36_breath")
    emit("player_breath_fast", "sfx/player/player_breath_fast", breath_fast(r), -6.0, loop=True, bus="SFX", volume_db=-10.0,
         pitch=[1.0, 1.0], max_voices=1, attenuation="quiet")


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
    print(f"gen_audio_u36_deep: wrote {len(A.STATS)} files ({total:.1f} s of audio), {len(A.KEYS)} keys merged into data/gravelight/audio.json")


if __name__ == "__main__":
    main()
