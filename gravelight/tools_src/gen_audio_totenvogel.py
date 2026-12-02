#!/usr/bin/env python3
"""GRAVELIGHT T-369 (UPDATE 27 section 9): the airship TOTENVOGEL's sounds, synthesized from scratch.

No recordings and no samples: gen_audio.py's DSP core and gen_audio_bosses.py's building blocks, the way the jet and
the boss packs were made (gen_audio_jet.py). License: Ours (original work); the folder gravelight/audio/totenvogel/
carries SOURCE.txt + LICENSE.txt. The keys go into data/gravelight/audio.json as ONE block at the END of "sounds"
(every key starts "totenvogel_", sorted; a key already there is replaced).

  totenvogel_drone   the loop under the ship: four slow piston engines beating against each other, the envelope's
                     low hum (TotenvogelShip carries it with AudioDirector.make_loop_3d)
  totenvogel_horn    its foghorn: a low reedy two-note call (the arrival, the escort's tell)
  totenvogel_bell    the ship's bell, rung for the broadside and the boarding
  totenvogel_flak_1..3   a flak burst far off: a sharp crack, a hollow boom, a long echo
  totenvogel_groan   the frame groaning: girders bending, the envelope's fabric straining (the vent, the fall)
  totenvogel_whine   a falling whine (debris dropping, the tells of the broadside)

Run from the repo root:   python gravelight/tools_src/gen_audio_totenvogel.py
then reimport:             godot --headless --editor --quit-after 900 --path .
Needs numpy, scipy and ffmpeg on PATH.
"""
from __future__ import annotations

import os
import sys

sys.argv = sys.argv[:1]
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import gen_audio as A                        # noqa: E402
import gen_audio_bosses as B                 # noqa: E402
import gen_audio_jet as J                    # noqa: E402  (its manifest writer; nothing runs on import)
import numpy as np                           # noqa: E402

N, tax, white, pink, brown = A.N, A.tax, A.white, A.pink, A.brown
lp, hp, bp, sat = A.lp, A.hp, A.bp, A.sat
expenv, attack, place = A.expenv, A.attack, A.place
smooth_rand, reverb, echo, loopify, periodic = A.smooth_rand, A.reverb, A.echo, A.loopify, A.periodic
SR = A.SR
emit_ogg = B.emit_ogg
DIR = "totenvogel/"


def r_(name: str, i: int = 0):
    return A.rng_for("totenvogel_%s_%d" % (name, i))


def gen_drone():
    r = r_("drone")
    sec = 6.0
    n = N(sec)
    t = tax(n)
    x = np.zeros(n)
    # four engines: a firing rate each (a little apart, so they beat), a pulse train through a low resonance
    for k, rate in enumerate((21.0, 21.5, 22.0, 20.5)):
        f = periodic(rate, sec)
        pulse = np.maximum(0.0, np.sin(2 * np.pi * f * t + k * 1.3)) ** 6
        x += lp(pulse, 260) * (0.55 + 0.1 * k)
        x += np.sin(2 * np.pi * periodic(rate * 2.0, sec) * t + k) * 0.12
    # the propellers' slow thrum and the envelope's hum
    x += np.sin(2 * np.pi * periodic(7.0, sec) * t) * 0.15 * (1.0 + np.sin(2 * np.pi * periodic(0.5, sec) * t))
    x += np.sin(2 * np.pi * periodic(48.0, sec) * t) * 0.22
    x += lp(brown(r, sec), 140) * 0.5
    x *= 0.85 + 0.15 * smooth_rand(r, sec, 0.6, -1.0, 1.0)
    x = loopify(x, 0.6)
    emit_ogg("totenvogel_drone", DIR + "totenvogel_drone", x, peak_db=-5.0, loop=True, bus="SFX", volume_db=0.0, max_voices=2, attenuation="loud")


def gen_horn():
    r = r_("horn")
    sec = 4.2
    n = N(sec)
    t = tax(n)
    x = np.zeros(n)
    for start, dur, f0 in ((0.0, 1.5, 92.0), (1.7, 2.0, 73.0)):
        m = N(dur)
        tt = tax(m)
        tone = np.zeros(m)
        for h, a in ((1, 1.0), (2, 0.6), (3, 0.45), (4, 0.25), (5, 0.15), (7, 0.08)):
            tone += a * np.sin(2 * np.pi * f0 * h * tt * (1.0 + 0.002 * np.sin(2 * np.pi * 4.5 * tt)))
        tone = sat(tone * 0.6, 1.6) + bp(white(r, dur), 200, 900) * 0.05
        env = attack(m, 0.12) * np.minimum(1.0, (dur - tt) / 0.35)
        place(x, tone * env, start, 1.0)
    x = reverb(x, r, decay=3.0, wet=0.35, damp=1500)
    x = echo(x, 0.9, 0.25) if hasattr(A, "echo") else x
    emit_ogg("totenvogel_horn", DIR + "totenvogel_horn", x, peak_db=-2.0, bus="SFX", volume_db=0.0, max_voices=1, attenuation="loud")


def gen_bell():
    r = r_("bell")
    sec = 4.5
    x = np.zeros(N(sec))
    # three strokes of a ship's bell: inharmonic partials, a hard strike
    for k in range(3):
        m = N(3.2)
        tt = tax(m)
        s = np.zeros(m)
        for ratio, a, dec in ((1.0, 1.0, 1.6), (2.4, 0.55, 0.9), (2.98, 0.4, 0.7), (4.2, 0.25, 0.4), (5.4, 0.15, 0.3)):
            s += a * np.sin(2 * np.pi * 560.0 * ratio * tt + r.uniform(0, 6.28)) * np.exp(-tt / dec)
        s += lp(white(r, 3.2), 6000) * expenv(m, 0.006) * 0.6
        place(x, s, 0.55 * k, 1.0 - 0.08 * k)
    x = reverb(x, r, decay=2.2, wet=0.3, damp=3000)
    emit_ogg("totenvogel_bell", DIR + "totenvogel_bell", x, peak_db=-3.0, bus="SFX", volume_db=0.0, max_voices=1, attenuation="loud")


def gen_flak():
    for i in range(3):
        r = r_("flak", i)
        sec = 3.0
        n = N(sec)
        crack = lp(white(r, sec), 6000) * expenv(n, 0.006) * 1.2
        boom = B.sub_thump(r, 70 + 10 * i, 30, sec, 0.5) * 1.0 + bp(pink(r, sec), 80, 700) * expenv(n, 0.25) * 0.7
        x = sat(crack + boom, 1.4)
        x = reverb(x, r, decay=2.6, wet=0.45, damp=1400)
        emit_ogg("totenvogel_flak", DIR + "totenvogel_flak_%d" % (i + 1), x, peak_db=-2.0, bus="SFX", volume_db=0.0, pitch=[0.9, 1.08], max_voices=6, attenuation="loud")


def gen_groan():
    r = r_("groan")
    sec = 4.0
    n = N(sec)
    t = tax(n)
    # a girder bending: a low tone sliding down with a rough, stick-slip grain; the fabric's hiss over it
    f = 70.0 + 35.0 * np.exp(-t / 1.5) + 6.0 * smooth_rand(r, sec, 3.0, -1.0, 1.0)
    ph = 2 * np.pi * np.cumsum(f) / SR
    grain = 0.6 + 0.4 * (smooth_rand(r, sec, 28.0, 0.0, 1.0) > 0.45)
    tone = (np.sin(ph) + 0.5 * np.sin(2 * ph + 0.3) + 0.3 * np.sign(np.sin(3 * ph)) * 0.3) * lp(grain, 60)
    fabric = bp(white(r, sec), 900, 4000) * 0.12 * (0.5 + 0.5 * smooth_rand(r, sec, 1.5, 0.0, 1.0))
    creaks = A.crackle(r, sec, 9.0, 0.6, 400, 2500) * 0.35
    env = attack(n, 0.4) * np.minimum(1.0, (sec - t) / 0.8)
    x = (sat(tone * 0.7, 1.3) + fabric + creaks) * env
    x = reverb(x, r, decay=2.0, wet=0.3, damp=1800)
    emit_ogg("totenvogel_groan", DIR + "totenvogel_groan", x, peak_db=-3.0, bus="SFX", volume_db=0.0, pitch=[0.9, 1.05], max_voices=2, attenuation="loud")


def gen_whine():
    r = r_("whine")
    sec = 2.6
    n = N(sec)
    t = tax(n)
    f = 1400.0 * np.exp(-t / 1.6) + 260.0
    x = np.sin(2 * np.pi * np.cumsum(f) / SR) * 0.4 + bp(white(r, sec), 800, 3500) * 0.18
    x *= attack(n, 0.3) * np.minimum(1.0, (sec - t) / 0.3)
    emit_ogg("totenvogel_whine", DIR + "totenvogel_whine", x, peak_db=-6.0, bus="SFX", volume_db=0.0, pitch=[0.92, 1.06], max_voices=3, attenuation="loud")


def write_paperwork():
    d = os.path.join(A.GL, "audio", "totenvogel")
    os.makedirs(d, exist_ok=True)
    with open(os.path.join(d, "SOURCE.txt"), "w", encoding="utf-8", newline="\n") as fh:
        fh.write("Title: The airship Totenvogel's sounds (T-369, UPDATE 27 section 9)\n"
                 "Author: GRAVELIGHT (generated by gravelight/tools_src/gen_audio_totenvogel.py)\n"
                 "Source: gravelight/tools_src/gen_audio_totenvogel.py (numpy / scipy synthesis, ffmpeg libvorbis)\n"
                 "License: Ours (original work)\n"
                 "Credit line: none required (original work)\n"
                 "Format: OGG Vorbis, 44.1 kHz mono\n"
                 "Files used: every totenvogel_*.ogg in this folder\n"
                 "Notes: synthesized from oscillators and filtered noise; no recordings, no samples, nothing from another game.\n")
    with open(os.path.join(d, "LICENSE.txt"), "w", encoding="utf-8", newline="\n") as fh:
        fh.write("Ours (original work)\n\n"
                 "These sounds were made for GRAVELIGHT by the project itself: gravelight/tools_src/gen_audio_totenvogel.py\n"
                 "synthesizes every one from oscillators and filtered noise, with no recording, sample or third-party\n"
                 "sound. They may be used, changed and shipped with the game like the rest of the project's own code.\n")


def main():
    gen_drone()
    gen_horn()
    gen_bell()
    gen_flak()
    gen_groan()
    gen_whine()
    J.write_manifest()
    write_paperwork()
    total = sum(s for _, s in B.STATS)
    print(f"gen_audio_totenvogel: wrote {len(B.STATS)} files ({total:.1f} s of audio), {len(A.KEYS)} keys merged into data/gravelight/audio.json")


if __name__ == "__main__":
    main()
