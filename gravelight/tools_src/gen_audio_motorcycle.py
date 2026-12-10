#!/usr/bin/env python3
"""GRAVELIGHT T-410: the Krad's sounds (the dispatch rider's motorcycle), synthesized from scratch.

No recordings and no samples: gen_audio.py's DSP core with gen_audio_bosses.py's building blocks and
gen_audio_sherman.py's piston engine, the way the Sherman pack was made. License: Owned (our own work). The keys go
into data/gravelight/audio.json as ONE block at the END of "sounds" (sorted); a key already there is replaced.

  krad_engine   a flat twin at a fast idle, lumpy exhaust beats and tappet chatter (loop; the game raises its pitch
                with the speed: 0.85 at a stand to 2.0 at full boost)
  krad_start    the kick: the lever's clank, two turns over compression, the catch and a blip of throttle
  krad_stop     the ignition off: the beat runs down, a pop in the silencer, a tick of hot metal

Run from the repo root:   python gravelight/tools_src/gen_audio_motorcycle.py
then reimport:             godot --headless --editor --quit-after 300 --path .
Needs numpy, scipy and ffmpeg on PATH.
"""
from __future__ import annotations

import os
import sys

sys.argv = sys.argv[:1]
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import gen_audio as A                        # noqa: E402
import gen_audio_bosses as B                 # noqa: E402
import gen_audio_sherman as S                # noqa: E402
import numpy as np                           # noqa: E402

N, tax, white, pink, brown = A.N, A.tax, A.white, A.pink, A.brown
lp, hp, bp, nrm, sat = A.lp, A.hp, A.bp, A.nrm, A.sat
expenv, place, smooth_rand, reverb = A.expenv, A.place, A.smooth_rand, A.reverb
SR = A.SR
emit_ogg = B.emit_ogg


def r_(name: str, i: int = 0):
    return A.rng_for("krad_%s_%d" % (name, i))


def twin(r, sec: float, rpm, rough: float = 0.18):
    """A flat twin: an even beat once a turn (rpm / 60 Hz), the exhaust's barks loud against the mechanical hum."""
    n = N(sec)
    f = rpm / 60.0
    ph = 2 * np.pi * np.cumsum(f) / SR
    body = S.engine_tone(r, sec, rpm, cyl=2, rough=rough)
    barks = np.maximum(0.0, np.sin(ph)) ** 10
    bark = lp(white(r, sec), 1600) * barks * 2.2 + lp(brown(r, sec), 400) * barks * 1.6
    chatter = hp(white(r, sec), 2500) * (np.maximum(0.0, np.sin(ph * 4 + 1.0)) ** 30) * 0.25
    return lp(body, 1800) * 0.7 + bark + chatter + 0.05 * bp(pink(r, sec), 120, 600) * np.ones(n)


def gen_engine():
    r = r_("engine")
    sec = 4.0
    rpm = 1500 + 60 * np.sin(2 * np.pi * tax(N(sec)) * 2 / sec) + smooth_rand(r, sec, 1.5, -35, 35)
    x = twin(r, sec, rpm)
    x = A.loopify(x, 0.4)
    emit_ogg("krad_engine", "motorcycle/krad_engine", x, peak_db=-6.0, loop=True, bus="SFX", volume_db=-4.0, attenuation="loud")


def gen_start():
    r = r_("start")
    sec = 2.2
    n = N(sec)
    x = np.zeros(n)
    # the kick lever: a clank and the crank turning over compression twice
    clank = B.metal_ring(r, 520, 0.25, 0.03, (1.0, 2.4, 4.2), 0.5) * 0.5 + lp(white(r, 0.25), 2000) * expenv(N(0.25), 0.012) * 0.7
    place(x, clank, 0.0, 1.0)
    for k, t0 in enumerate([0.12, 0.3]):
        chuff = lp(white(r, 0.14), 700) * expenv(N(0.14), 0.04) * 0.6 + lp(brown(r, 0.14), 200) * expenv(N(0.14), 0.05)
        place(x, chuff, t0, 0.7 + 0.2 * k)
    # it catches: a few uneven beats, a blip up and settling to the idle
    t0 = 0.48
    m = n - N(t0)
    tt = np.arange(m) / SR
    rpm = 900 + 2600 * np.exp(-((tt - 0.35) / 0.2) ** 2) + 600 * (1 - np.exp(-tt / 0.3))
    eng = twin(r, m / SR, rpm, rough=0.3)
    eng *= np.minimum(1.0, tt / 0.03)
    place(x, eng, t0, 1.0)
    x = reverb(x, r, decay=0.7, wet=0.12, damp=4000)
    emit_ogg("krad_start", "motorcycle/krad_start", x, peak_db=-3.0, bus="SFX", volume_db=-2.0, attenuation="loud")


def gen_stop():
    r = r_("stop")
    sec = 1.4
    n = N(sec)
    tt = tax(n)
    rpm = np.maximum(120.0, 1500 * np.exp(-tt / 0.28))
    x = twin(r, sec, rpm, rough=0.35) * np.exp(-tt / 0.45)
    pop = B.sub_thump(r, 140, 50, 0.4, 0.05) * 0.6 + hp(white(r, 0.4), 1400) * expenv(N(0.4), 0.008) * 0.5
    place(x, pop, 0.55, 0.8)
    tick = B.metal_ring(r, 3100, 0.12, 0.01, (1.0, 2.7), 0.6) * 0.12
    place(x, tick, 1.05, 1.0)
    emit_ogg("krad_stop", "motorcycle/krad_stop", x, peak_db=-5.0, bus="SFX", volume_db=-4.0, attenuation="world")


def main():
    gen_engine()
    gen_start()
    gen_stop()
    S.write_manifest()
    total = sum(s for _, s in B.STATS)
    print(f"gen_audio_motorcycle: wrote {len(B.STATS)} files ({total:.1f} s of audio), {len(A.KEYS)} keys merged into data/gravelight/audio.json")


if __name__ == "__main__":
    main()
