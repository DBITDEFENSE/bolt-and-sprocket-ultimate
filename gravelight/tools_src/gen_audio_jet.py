#!/usr/bin/env python3
"""GRAVELIGHT T-333 (UPDATE 23 section 3): the Ho 229's sounds, synthesized from scratch.

No recordings and no samples: gen_audio.py's DSP core (oscillators, filtered noise, the noise-IR reverb) and
gen_audio_bosses.py's building blocks, the way the horse and boss packs were made. License: Ours (original work);
the folder gravelight/audio/jet/ carries SOURCE.txt + LICENSE.txt. The keys go into data/gravelight/audio.json as
ONE block at the END of "sounds" (every key starts "jet_", in sorted order; a key already there is replaced), so a
three-way merge with another branch's audio.json never meets it.

Loops (JetSound sets their level and pitch every tick; data/gravelight/jet.json "sound"):
  jet_turbine       an axial-flow jet's whine: the compressor's blade tone and its harmonics over a hiss, pitched by
                    the spool at run time (one per engine)
  jet_roar          the exhaust's broadband roar (by thrust)
  jet_wind          the airflow over the airframe (by speed)
  jet_buffet        the low judder of the airflow breaking away near the stall
  jet_rattle        panels and the canopy chattering past the never-exceed speed
  jet_gear_motor    the gear's hydraulic pump and the legs moving
  jet_flap_motor    the flaps' smaller electric motor
  jet_airbrake      the airbrake's roar
  jet_tyres         the tyres' rumble on packed snow and the strip
  jet_fire          an engine fire: roaring flame and crackle
One-shots:
  jet_creak_1..3    the airframe's spar and plywood groaning in a hard pull
  jet_gear_thunk_1..2   the gear locking up or down
  jet_cannon_1..3   the heavy nose cannon: a deep pneumatic thump with a short mechanical clack
  jet_cannon_far    the same far off: low, rounded, with an echo off the valley
  jet_touchdown_1..2    the tyres' chirp and the thump of the gear taking the weight
  jet_hit_1..3      a claw or a bolt on the airframe: a punch into sheet metal and plywood

Run from the repo root:   python gravelight/tools_src/gen_audio_jet.py
then reimport:             godot --headless --editor --quit-after 300 --path .
Needs numpy, scipy and ffmpeg on PATH.
"""
from __future__ import annotations

import json
import os
import re
import sys

sys.argv = sys.argv[:1]
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import gen_audio as A                        # noqa: E402
import gen_audio_bosses as B                 # noqa: E402  (its building blocks and its OGG emitter; nothing runs on import)
import numpy as np                           # noqa: E402

N, tax, white, pink, brown = A.N, A.tax, A.white, A.pink, A.brown
lp, hp, bp, reson, nrm, sat = A.lp, A.hp, A.bp, A.reson, A.nrm, A.sat
expenv, attack, adsr, place, fit = A.expenv, A.attack, A.adsr, A.place, A.fit
smooth_rand, reverb, echo, loopify, periodic = A.smooth_rand, A.reverb, A.echo, A.loopify, A.periodic
SR = A.SR
emit_ogg = B.emit_ogg


def r_(name: str, i: int = 0):
    return A.rng_for("jet_%s_%d" % (name, i))


def loop_emit(key: str, x, peak_db: float, volume_db: float = 0.0, xfade: float = 0.25):
    x = loopify(x, xfade)
    emit_ogg(key, "jet/" + key, x, peak_db=peak_db, loop=True, bus="SFX", volume_db=volume_db, max_voices=4, attenuation="loud")


# ─────────────────────────────────────────────────────────────── loops

def gen_engine():
    # the whine: a blade-passing tone (a few inharmonic partials, slowly beating), a hiss band round it, a low hum
    r = r_("turbine")
    sec = 3.0
    n = N(sec)
    t = tax(n)
    f0 = periodic(820.0, sec)
    x = np.zeros(n)
    for k, (mult, amp) in enumerate(((1.0, 1.0), (2.0, 0.42), (2.97, 0.22), (4.02, 0.12), (0.5, 0.25))):
        f = periodic(f0 * mult, sec)
        beat = 1.0 + 0.08 * np.sin(2 * np.pi * periodic(0.67 * (k + 1), sec) * t + k)
        x += amp * np.sin(2 * np.pi * f * t + r.uniform(0, 6.28)) * beat
    hiss = bp(white(r, sec), 1800, 7000) * 0.35 + bp(pink(r, sec), 500, 1800) * 0.25
    hum = np.sin(2 * np.pi * periodic(110.0, sec) * t) * 0.18
    x = x * 0.5 + hiss + hum
    loop_emit("jet_turbine", x, peak_db=-6.0, volume_db=-2.0)
    # the roar: pink and brown noise shaped low, a slow surge
    r = r_("roar")
    sec = 4.0
    x = lp(brown(r, sec), 900) * 0.8 + bp(pink(r, sec), 120, 2400) * 0.6 + bp(white(r, sec), 2000, 6000) * 0.08
    x *= 0.85 + 0.15 * smooth_rand(r, sec, 1.2, -1.0, 1.0)
    loop_emit("jet_roar", x, peak_db=-6.0, volume_db=-2.0, xfade=0.5)


def gen_air():
    # the wind: broadband with a whistle that wanders
    r = r_("wind")
    sec = 5.0
    x = bp(pink(r, sec), 200, 5000) * 0.7 + B.wind(r, sec, 300.0, 1600.0, 0.4) * 0.5 + hp(white(r, sec), 4000) * 0.06
    x *= 0.8 + 0.2 * smooth_rand(r, sec, 0.7, -1.0, 1.0)
    loop_emit("jet_wind", x, peak_db=-6.0, volume_db=-3.0, xfade=0.6)
    # the buffet: a low rumble chopped by an irregular judder (8-14 Hz)
    r = r_("buffet")
    sec = 3.0
    n = N(sec)
    rate = 11.0 * (1.0 + 0.25 * smooth_rand(r, sec, 3.0))
    ph = np.cumsum(rate) / SR
    judder = 0.45 + 0.55 * (0.5 + 0.5 * np.sin(2 * np.pi * ph)) ** 3
    x = (lp(brown(r, sec), 220) * 1.0 + bp(pink(r, sec), 80, 600) * 0.6) * judder
    loop_emit("jet_buffet", x, peak_db=-5.0, volume_db=-2.0, xfade=0.3)
    # the rattle: many small panel knocks at a fast irregular rate, a buzz under it
    r = r_("rattle")
    sec = 2.5
    n = N(sec)
    x = np.zeros(n)
    for j in range(260):
        tt = r.uniform(0.0, sec - 0.06)
        f = r.uniform(600, 2600)
        place(x, np.sin(2 * np.pi * f * tax(N(0.05))) * expenv(N(0.05), 0.008), tt, r.uniform(0.2, 0.7))
    buzz = bp(white(r, sec), 150, 1200) * (0.5 + 0.5 * np.sign(np.sin(2 * np.pi * periodic(31.0, sec) * tax(n)))) * 0.4
    x = x + buzz
    loop_emit("jet_rattle", x, peak_db=-7.0, volume_db=-3.0, xfade=0.2)
    # the airbrake: a deep turbulent roar with a flutter
    r = r_("airbrake")
    sec = 3.0
    n = N(sec)
    flut = 0.75 + 0.25 * np.sin(2 * np.pi * periodic(17.0, sec) * tax(n) + 0.3) * (0.6 + 0.4 * smooth_rand(r, sec, 2.0, 0.0, 1.0))
    x = (bp(pink(r, sec), 90, 1400) * 0.9 + lp(brown(r, sec), 300) * 0.6) * flut
    loop_emit("jet_airbrake", x, peak_db=-6.0, volume_db=-2.0, xfade=0.3)


def gen_motors():
    r = r_("gear_motor")
    sec = 2.0
    n = N(sec)
    t = tax(n)
    f = periodic(340.0, sec)
    whine = np.sin(2 * np.pi * f * t) * 0.5 + np.sin(2 * np.pi * periodic(f * 2.0, sec) * t) * 0.2
    pump = (0.6 + 0.4 * np.sin(2 * np.pi * periodic(9.0, sec) * t)) * bp(white(r, sec), 300, 2500) * 0.4
    x = whine * (0.8 + 0.2 * np.sin(2 * np.pi * periodic(9.0, sec) * t)) + pump + lp(brown(r, sec), 200) * 0.3
    loop_emit("jet_gear_motor", x, peak_db=-8.0, volume_db=-4.0, xfade=0.2)
    r = r_("flap_motor")
    sec = 2.0
    n = N(sec)
    t = tax(n)
    f = periodic(610.0, sec)
    x = np.sin(2 * np.pi * f * t) * 0.4 + saw_soft(periodic(f * 0.5, sec), sec) * 0.15 + bp(white(r, sec), 1500, 5000) * 0.12
    loop_emit("jet_flap_motor", x, peak_db=-10.0, volume_db=-5.0, xfade=0.2)


def saw_soft(f: float, sec: float):
    return lp(A.saw(f, sec), 2200)


def gen_ground():
    r = r_("tyres")
    sec = 3.0
    n = N(sec)
    x = lp(brown(r, sec), 260) * 0.9 + bp(pink(r, sec), 200, 1800) * 0.35
    bumps = np.zeros(n)
    for j in range(40):
        place(bumps, B.sub_thump(r, r.uniform(70, 110), 40, 0.25, 0.06), r.uniform(0.0, sec - 0.3), r.uniform(0.1, 0.4))
    x += bumps + A.crackle(r, sec, 60.0, 0.15, 900, 5000)
    loop_emit("jet_tyres", x, peak_db=-7.0, volume_db=-3.0, xfade=0.3)
    for i in range(2):
        r = r_("touchdown", i)
        sec = 1.4
        n = N(sec)
        x = np.zeros(n)
        # the chirp: a short squeal as the wheels spin up, then the thump and the oleo's knock
        sq = N(0.22)
        f = np.geomspace(1400.0 + 200 * i, 800.0, sq)
        chirp = np.sin(2 * np.pi * np.cumsum(f) / SR) * expenv(sq, 0.08) + bp(white(r, 0.22), 1200, 4000) * expenv(sq, 0.05) * 0.6
        place(x, chirp, 0.0, 0.6)
        place(x, B.sub_thump(r, 95, 40, 0.8, 0.18), 0.03, 1.0)
        place(x, A.thunk(r, 260.0 + 30 * i, 0.04, 0.2), 0.08, 0.5)
        place(x, lp(brown(r, 1.0), 300) * np.linspace(1, 0, N(1.0)) ** 2, 0.1, 0.4)
        x = reverb(x, r, decay=0.8, wet=0.15, damp=3000)
        emit_ogg("jet_touchdown", "jet/jet_touchdown_%d" % (i + 1), x, peak_db=-2.0, bus="SFX", volume_db=-2.0, pitch=[0.94, 1.06], max_voices=2, attenuation="loud")


def gen_fire():
    r = r_("fire")
    sec = 3.0
    x = bp(pink(r, sec), 100, 1600) * (0.7 + 0.3 * smooth_rand(r, sec, 4.0, 0.0, 1.0)) + A.crackle(r, sec, 140.0, 0.8, 900, 7000) * 0.6
    x += lp(brown(r, sec), 180) * 0.5
    loop_emit("jet_fire", x, peak_db=-7.0, volume_db=-3.0, xfade=0.3)


# ─────────────────────────────────────────────────────────────── one-shots

def gen_airframe():
    for i in range(3):
        r = r_("creak", i)
        sec = 1.0 + 0.2 * i
        n = N(sec)
        groan = reson(A.scrape(r, sec, 120, 900, 14.0 + 4 * i), 180.0 + 40 * i, 7.0) * adsr(n, 0.12, 0.2, 0.6, 0.4)
        wood = reson(A.scrape(r, sec, 400, 2400, 30.0), 650.0 + 90 * i, 9.0) * adsr(n, 0.05, 0.3, 0.4, 0.3) * 0.5
        x = groan + wood
        x = reverb(x, r, decay=0.6, wet=0.18, damp=2500)
        emit_ogg("jet_creak", "jet/jet_creak_%d" % (i + 1), x, peak_db=-6.0, bus="SFX", volume_db=-5.0, pitch=[0.92, 1.08], max_voices=2, attenuation="world")
    for i in range(2):
        r = r_("thunk", i)
        sec = 0.6
        x = A.thunk(r, 150.0 + 25 * i, 0.06, sec) + B.metal_ring(r, 900.0 + 120 * i, sec, 0.08, (1.0, 2.6, 4.9), 0.5) * 0.3
        x += B.sub_thump(r, 90, 45, sec, 0.08) * 0.6
        emit_ogg("jet_gear_thunk", "jet/jet_gear_thunk_%d" % (i + 1), x, peak_db=-3.0, bus="SFX", volume_db=-3.0, pitch=[0.95, 1.05], max_voices=2, attenuation="world")
    for i in range(3):
        r = r_("hit", i)
        sec = 0.5
        n = N(sec)
        punch = B.sub_thump(r, 130 + 20 * i, 60, sec, 0.07) * 0.8
        sheet = B.metal_ring(r, 1300.0 + 260 * i, sec, 0.12, (1.0, 2.3, 3.9, 6.1), 0.6) * 0.45
        splinter = A.crackle(r, sec, 400.0, 0.7, 1200, 8000) * expenv(n, 0.06)
        x = punch + sheet + splinter
        emit_ogg("jet_hit", "jet/jet_hit_%d" % (i + 1), x, peak_db=-2.0, bus="SFX", volume_db=-2.0, pitch=[0.93, 1.07], max_voices=3, attenuation="world")


def gen_cannon():
    # the heavy nose cannon: a low pneumatic thump, a hard transient, the breech's clack; no long ring
    for i in range(3):
        r = r_("cannon", i)
        sec = 0.55
        n = N(sec)
        boom = B.sub_thump(r, 120 + 12 * i, 48, sec, 0.11) * 1.1
        blast = lp(white(r, sec), 3200) * expenv(n, 0.018) * 0.9 + bp(white(r, sec), 300, 1500) * expenv(n, 0.06) * 0.5
        clack = np.zeros(n)
        place(clack, A.mech_click(r, 2100.0 + 150 * i, 0.04, 0.005, 12) * 0.5, 0.045)
        x = sat(boom + blast + clack, 1.4)
        x = reverb(x, r, decay=0.5, wet=0.12, damp=4000)
        emit_ogg("jet_cannon", "jet/jet_cannon_%d" % (i + 1), x, peak_db=-1.5, bus="SFX", volume_db=0.0, pitch=[0.95, 1.05], max_voices=4, attenuation="loud")
    # far off: the thump rounded by distance, a slap back off the valley and a long tail
    r = r_("cannon_far")
    sec = 2.2
    n = N(sec)
    x = np.zeros(n)
    for k in range(3):
        place(x, lp(B.sub_thump(r, 95, 40, 0.6, 0.14), 900), 0.11 * k, 1.0 - 0.15 * k)
    x = echo(x, 0.42, 0.45, 1200.0, 3)
    x = reverb(x[:n] if len(x) > n else x, r, decay=2.0, wet=0.4, damp=1500)
    emit_ogg("jet_cannon_far", "jet/jet_cannon_far", x, peak_db=-3.0, bus="SFX", volume_db=-2.0, pitch=[0.94, 1.04], max_voices=2, attenuation="loud")


# ─────────────────────────────────────────────────────────────── the manifest: one block at the end of "sounds"

def write_manifest():
    path = A.AUDIO_JSON
    text = open(path, encoding="utf-8").read()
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
    d = os.path.join(A.GL, "audio", "jet")
    os.makedirs(d, exist_ok=True)
    with open(os.path.join(d, "SOURCE.txt"), "w", encoding="utf-8", newline="\n") as fh:
        fh.write("Title: The Ho 229's sounds (T-333, UPDATE 23 section 3)\n"
                 "Author: GRAVELIGHT (generated by gravelight/tools_src/gen_audio_jet.py)\n"
                 "Source: gravelight/tools_src/gen_audio_jet.py (numpy / scipy synthesis, ffmpeg libvorbis)\n"
                 "License: Ours (original work)\n"
                 "Credit line: none required (original work)\n"
                 "Format: OGG Vorbis, 44.1 kHz mono\n"
                 "Files used: every jet_*.ogg in this folder\n"
                 "Notes: synthesized from oscillators and filtered noise; no recordings, no samples, nothing from another game.\n")
    with open(os.path.join(d, "LICENSE.txt"), "w", encoding="utf-8", newline="\n") as fh:
        fh.write("Ours (original work)\n\n"
                 "These sounds were made for GRAVELIGHT by the project itself: gravelight/tools_src/gen_audio_jet.py\n"
                 "synthesizes every one from oscillators and filtered noise, with no recording, sample or third-party\n"
                 "sound. They may be used, changed and shipped with the game like the rest of the project's own code.\n")


def main():
    gen_engine()
    gen_air()
    gen_motors()
    gen_ground()
    gen_fire()
    gen_airframe()
    gen_cannon()
    write_manifest()
    write_paperwork()
    total = sum(s for _, s in B.STATS)
    print(f"gen_audio_jet: wrote {len(B.STATS)} files ({total:.1f} s of audio), {len(A.KEYS)} keys merged into data/gravelight/audio.json")


if __name__ == "__main__":
    main()
