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
UPDATE 27 (T-365), the missiles and the lock (`GEN_JET_ONLY=weapons` makes only these and merges only their keys):
  jet_lock_tone     the lock's search tone: short beeps (a loop; JetWeapons raises its pitch as the ring closes)
  jet_lock_solid    the solid lock: a steady two-tone (a loop)
  jet_missile_launch    the Irrlicht leaving its rail: an ignition crack and a rushing hiss that falls away
  jet_rocket_salvo  the Hagel ripple: six short motor hisses in quick succession
  jet_missile_burst_1..2    a warhead's burst in the air: a hard crack, a short boom and a scatter of fragments
UPDATE 27 (T-368b), the demons (`GEN_JET_ONLY=warn` makes only this and merges only its key):
  jet_demon_warn    BEHIND YOU: a short urgent double chirp, high to low, with a rough edge (one beep of the warning)
UPDATE 27b (T-376), the fall under the canopy (`GEN_JET_ONLY=fall` makes only these and merges only their keys):
  jet_fall_wind     the air round a falling pilot under a canopy: a low, gusting moan, the fabric fluttering (a loop)
  jet_fall_open     the canopy opening: a hard fabric crack, a whump and the harness taking the weight
  jet_fall_creak_1..3   the lines and the harness creaking and the nylon rubbing
  jet_fall_wingbeat_1..2    heavy leathery wingbeats going by, close, unseen
  jet_fall_tear_1..2    a canopy panel torn open: a rip of cloth
  jet_fall_flare    the seat pack's flare pistol: a pop and the flare's fizz
  jet_fall_screech_1..2   a demon's tell: a rasping shriek that falls, a growl under it (heard from where it is)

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


def gen_weapons():
    # the lock's search tone: 0.09 s beeps of a soft square at 1 kHz, eight a second; pitched up at run time
    r = r_("lock_tone")
    sec = 1.0
    n = N(sec)
    t = tax(n)
    f = periodic(1000.0, sec)
    tone = np.tanh(3.0 * np.sin(2 * np.pi * f * t)) * 0.6 + np.sin(2 * np.pi * f * 2.0 * t) * 0.12
    gate = ((t * 8.0) % 1.0 < 0.72).astype(float)
    gate = lp(gate, 300)
    loop_emit("jet_lock_tone", tone * gate, peak_db=-8.0, volume_db=-4.0, xfade=0.02)
    # the solid lock: a steady tone with a fifth over it, a slow shimmer
    r = r_("lock_solid")
    sec = 1.0
    n = N(sec)
    t = tax(n)
    x = np.tanh(2.2 * np.sin(2 * np.pi * periodic(1400.0, sec) * t)) * 0.55 + np.sin(2 * np.pi * periodic(2100.0, sec) * t) * 0.2
    x *= 0.9 + 0.1 * np.sin(2 * np.pi * periodic(6.0, sec) * t)
    loop_emit("jet_lock_solid", x, peak_db=-8.0, volume_db=-4.0, xfade=0.05)
    # the launch: a crack of ignition, then a rushing motor hiss that falls in pitch and level as it pulls away
    r = r_("missile_launch")
    sec = 2.2
    n = N(sec)
    crack = lp(white(r, sec), 5000) * expenv(n, 0.012) * 1.2 + B.sub_thump(r, 110, 50, sec, 0.09) * 0.7
    rush = np.zeros(n)
    for lo, hi, g in ((300, 1800, 0.6), (1500, 6000, 0.45)):
        band = bp(white(r, sec), lo, hi)
        rush += band * g
    env = attack(n, 0.04) * expenv(n, 0.9)
    whine = np.sin(2 * np.pi * np.cumsum(900.0 * np.exp(-tax(n) / 0.9) + 250.0) / SR) * 0.12 * env
    x = crack + rush * env + whine
    x = reverb(x, r, decay=0.8, wet=0.15, damp=3500)
    emit_ogg("jet_missile_launch", "jet/jet_missile_launch", x, peak_db=-2.0, bus="SFX", volume_db=0.0, pitch=[0.95, 1.05], max_voices=3, attenuation="loud")
    # the salvo: six motor hisses 0.06 s apart, each a short crack and a hiss
    r = r_("rocket_salvo")
    sec = 1.4
    n = N(sec)
    x = np.zeros(n)
    for k in range(6):
        m = N(0.6)
        one = (lp(white(r, 0.6), 4500) * expenv(m, 0.01) * 0.9 + bp(white(r, 0.6), 600, 4000) * attack(m, 0.01) * expenv(m, 0.22) * 0.7)
        place(x, one, 0.06 * k, 1.0 - 0.06 * k)
    x = reverb(x, r, decay=0.7, wet=0.14, damp=3000)
    emit_ogg("jet_rocket_salvo", "jet/jet_rocket_salvo", x, peak_db=-2.0, bus="SFX", volume_db=0.0, pitch=[0.95, 1.05], max_voices=2, attenuation="loud")
    # the burst: a hard crack, a short low boom and a scatter of fragments
    for i in range(2):
        r = r_("missile_burst", i)
        sec = 2.0
        n = N(sec)
        crack = lp(white(r, sec), 7000) * expenv(n, 0.008) * 1.3
        boom = B.sub_thump(r, 90 + 15 * i, 35, sec, 0.35) * 1.1 + lp(brown(r, sec), 400) * expenv(n, 0.5) * 0.8
        frags = A.crackle(r, sec, 60.0, 0.5, 1500, 9000) * expenv(n, 0.35) * 0.4
        x = sat(crack + boom + frags, 1.3)
        x = reverb(x, r, decay=1.6, wet=0.3, damp=2000)
        emit_ogg("jet_missile_burst", "jet/jet_missile_burst_%d" % (i + 1), x, peak_db=-1.0, bus="SFX", volume_db=2.0, pitch=[0.92, 1.06], max_voices=4, attenuation="loud")


def gen_warn():
    # BEHIND YOU: two 0.09 s chirps 0.13 s apart, each sliding 1900 -> 1250 Hz, a square-ish tone with a touch of
    # rasp (a narrow noise band) so it reads over the engines and is not the lock's clean beep
    r = r_("demon_warn")
    sec = 0.42
    n = N(sec)
    x = np.zeros(n)
    for k in range(2):
        m = N(0.09)
        tt = tax(m)
        f = 1900.0 - 650.0 * (tt / 0.09)
        ph = 2 * np.pi * np.cumsum(f) / SR
        tone = np.tanh(2.5 * np.sin(ph)) * 0.6 + np.sin(2.0 * ph) * 0.15
        rasp = bp(white(r, 0.09), 1400, 2600) * 0.18
        env = attack(m, 0.004) * expenv(m, 0.07)
        place(x, (tone + rasp) * env, 0.13 * k, 1.0 if k == 0 else 0.85)
    x = reverb(x, r, decay=0.25, wet=0.08, damp=5000)
    emit_ogg("jet_demon_warn", "jet/jet_demon_warn", x, peak_db=-6.0, bus="SFX", volume_db=-2.0, max_voices=2)


def gen_fall():
    # the wind under the canopy: a slower, lower air than the jet's, gusting, with the fabric's flutter in it
    r = r_("fall_wind")
    sec = 6.0
    n = N(sec)
    gust = 0.65 + 0.35 * smooth_rand(r, sec, 0.35, -1.0, 1.0)
    moan = B.wind(r, sec, 180.0, 700.0, 0.5) * 0.7
    body = bp(pink(r, sec), 90, 1400) * 0.6 + lp(brown(r, sec), 250) * 0.5
    flutter = bp(white(r, sec), 300, 2200) * (0.5 + 0.5 * np.sin(2 * np.pi * periodic(13.0, sec) * tax(n) + smooth_rand(r, sec, 1.5) * 2.0)) ** 4 * 0.25
    x = (moan + body) * gust + flutter * (0.4 + 0.6 * gust)
    loop_emit("jet_fall_wind", x, peak_db=-6.0, volume_db=-4.0, xfade=0.8)
    # the canopy opening: a crack of fabric (a short dense noise burst), a deep whump, the harness creaking under the load
    r = r_("fall_open")
    sec = 1.4
    n = N(sec)
    crack = bp(white(r, sec), 700, 6000) * attack(n, 0.002) * expenv(n, 0.05) * 1.0
    whump = B.sub_thump(r, 85, 40, sec, 0.12) * 0.9 + lp(brown(r, sec), 300) * expenv(n, 0.25) * 0.5
    creak = np.zeros(n)
    place(creak, reson(A.scrape(r, 0.6, 150, 900, 18.0), 240.0, 8.0) * adsr(N(0.6), 0.05, 0.2, 0.5, 0.3), 0.18, 0.5)
    x = reverb(crack + whump + creak, r, decay=0.8, wet=0.15, damp=3000)
    emit_ogg("jet_fall_open", "jet/jet_fall_open", x, peak_db=-2.0, bus="SFX", volume_db=0.0, max_voices=1)
    for i in range(3):
        r = r_("fall_creak", i)
        sec = 0.9 + 0.25 * i
        n = N(sec)
        rope = reson(A.scrape(r, sec, 200, 1400, 22.0 + 6 * i), 330.0 + 70 * i, 10.0) * adsr(n, 0.15, 0.2, 0.6, 0.35)
        rub = bp(white(r, sec), 1500, 5000) * adsr(n, 0.2, 0.2, 0.4, 0.3) * 0.12
        x = reverb(rope + rub, r, decay=0.4, wet=0.1, damp=3500)
        emit_ogg("jet_fall_creak", "jet/jet_fall_creak_%d" % (i + 1), x, peak_db=-8.0, bus="SFX", volume_db=-6.0, pitch=[0.9, 1.1], max_voices=2)
    for i in range(2):
        r = r_("fall_wingbeat", i)
        sec = 1.5
        n = N(sec)
        x = np.zeros(n)
        for k in range(3):
            m = N(0.32)
            beat = (B.sub_thump(r, 70 + 8 * k, 38, 0.32, 0.09) * 0.8 + bp(pink(r, 0.32), 120, 900) * attack(m, 0.03) * expenv(m, 0.12) * 0.9
                    + bp(white(r, 0.32), 900, 3000) * attack(m, 0.02) * expenv(m, 0.05) * 0.15)
            place(x, beat, 0.08 + k * (0.38 + 0.04 * i), 1.0 - 0.15 * k)
        x = reverb(x, r, decay=0.7, wet=0.12, damp=2500)
        emit_ogg("jet_fall_wingbeat", "jet/jet_fall_wingbeat_%d" % (i + 1), x, peak_db=-3.0, bus="SFX", volume_db=-1.0, pitch=[0.9, 1.08], max_voices=3, attenuation="world")
    for i in range(2):
        r = r_("fall_tear", i)
        sec = 0.8
        n = N(sec)
        dens = np.linspace(0.3, 1.0, n) * expenv(n, 0.5)
        rip = A.crackle(r, sec, 900.0 + 300 * i, 0.9, 500, 7000) * dens + bp(white(r, sec), 400, 4000) * dens * 0.5
        x = reverb(rip, r, decay=0.3, wet=0.08, damp=5000)
        emit_ogg("jet_fall_tear", "jet/jet_fall_tear_%d" % (i + 1), x, peak_db=-2.0, bus="SFX", volume_db=1.0, pitch=[0.92, 1.06], max_voices=2, attenuation="world")
    for i in range(2):
        r = r_("fall_screech", i)
        sec = 1.0
        n = N(sec)
        tt = tax(n)
        f = (1500.0 + 200 * i) * np.exp(-tt * (0.9 + 0.3 * i)) + 380.0
        f = f * (1.0 + 0.03 * np.sin(2 * np.pi * 37.0 * tt) + 0.02 * smooth_rand(r, sec, 20.0, -1.0, 1.0))
        ph = 2 * np.pi * np.cumsum(f) / SR
        saw = np.tanh(3.0 * np.sin(ph) + 1.2 * np.sin(2.01 * ph) + 0.6 * np.sin(3.03 * ph))
        voice = reson(saw, 1100.0 + 150 * i, 4.0) * 0.6 + reson(saw, 2600.0, 6.0) * 0.35
        rasp = bp(white(r, sec), 1200, 4500) * (0.5 + 0.5 * np.sin(2 * np.pi * 61.0 * tt)) * 0.35
        gph = 2 * np.pi * np.cumsum(np.full(n, 75.0 + 10 * i) * (1.0 + 0.1 * smooth_rand(r, sec, 9.0, -1.0, 1.0))) / SR
        growl = np.tanh(2.0 * np.sin(gph)) * lp(white(r, sec), 400) * 0.0 + lp(np.tanh(2.0 * np.sin(gph)), 600) * 0.35
        env = attack(n, 0.03) * adsr(n, 0.02, 0.25, 0.7, 0.35)
        x = reverb((voice + rasp + growl) * env, r, decay=0.9, wet=0.2, damp=3000)
        emit_ogg("jet_fall_screech", "jet/jet_fall_screech_%d" % (i + 1), x, peak_db=-1.0, bus="SFX", volume_db=2.0, pitch=[0.9, 1.08], max_voices=3, attenuation="loud")
    r = r_("fall_flare")
    sec = 1.8
    n = N(sec)
    pop = B.sub_thump(r, 160, 70, sec, 0.06) * 0.8 + bp(white(r, sec), 800, 5000) * attack(n, 0.001) * expenv(n, 0.03) * 0.7
    fizz = bp(white(r, sec), 2000, 9000) * attack(n, 0.05) * expenv(n, 0.8) * 0.35 * (0.8 + 0.2 * smooth_rand(r, sec, 25.0, -1.0, 1.0))
    x = reverb(pop + fizz, r, decay=0.6, wet=0.12, damp=4000)
    emit_ogg("jet_fall_flare", "jet/jet_fall_flare", x, peak_db=-3.0, bus="SFX", volume_db=0.0, max_voices=2, attenuation="world")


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
    if os.environ.get("GEN_JET_ONLY", "") == "fall":
        gen_fall()
        write_manifest()
        print(f"gen_audio_jet: the fall only, {len(A.KEYS)} keys merged into data/gravelight/audio.json")
        return
    if os.environ.get("GEN_JET_ONLY", "") == "warn":
        gen_warn()
        write_manifest()
        print(f"gen_audio_jet: the demon warning only, {len(A.KEYS)} keys merged into data/gravelight/audio.json")
        return
    if os.environ.get("GEN_JET_ONLY", "") == "weapons":
        gen_weapons()
        write_manifest()
        print(f"gen_audio_jet: weapons only, {len(A.KEYS)} keys merged into data/gravelight/audio.json")
        return
    gen_engine()
    gen_air()
    gen_motors()
    gen_ground()
    gen_fire()
    gen_airframe()
    gen_cannon()
    gen_weapons()
    gen_warn()
    gen_fall()
    write_manifest()
    write_paperwork()
    total = sum(s for _, s in B.STATS)
    print(f"gen_audio_jet: wrote {len(B.STATS)} files ({total:.1f} s of audio), {len(A.KEYS)} keys merged into data/gravelight/audio.json")


if __name__ == "__main__":
    main()
