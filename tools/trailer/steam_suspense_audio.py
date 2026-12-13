#!/usr/bin/env python3
"""Steam suspense trailer score + sound design (Dec 2026). All sources are the game's own in-house audio
(gravelight/audio: score_dread_loop, stingers, ambience, horror, terror, world, zombies) plus an original piano motif
and string pad synthesized here, in the dread loop's own key (found from its chroma).
suspense(starts, dur) -> stereo float at 44.1 kHz; starts are the edit's segment start times (make_steam_trailers.py)."""
from __future__ import annotations

import os
import subprocess

import numpy as np
from scipy.signal import butter, fftconvolve, sosfilt

import trailer_audio as TA

A = TA.A
SR = TA.SR
AUD = TA.AUD
put, stereo, env_curve = TA.put, TA.stereo, TA.env_curve


def load2(rel: str):
    """A game sound as stereo float."""
    out = subprocess.run(["ffmpeg", "-v", "error", "-i", os.path.join(AUD, rel), "-f", "f32le", "-ac", "2", "-ar", str(SR), "-"],
                         capture_output=True, check=True).stdout
    return np.frombuffer(out, dtype=np.float32).astype(np.float64).reshape(-1, 2)


def L(rel: str):
    return TA.load(rel)


def n(sec):
    return int(round(sec * SR))


def lp(x, f, order=2):
    return sosfilt(butter(order, f, "low", fs=SR, output="sos"), x, axis=0)


def hp(x, f, order=2):
    return sosfilt(butter(order, f, "high", fs=SR, output="sos"), x, axis=0)


def reverb(x, sec=3.2, wet=0.45, seed=7):
    """Stereo plate-ish reverb: two decaying noise IRs."""
    r = np.random.default_rng(seed)
    k = n(sec)
    t = np.arange(k) / SR
    out = []
    for ch in range(2):
        ir = r.standard_normal(k) * np.exp(-t * 6.9 / sec)
        ir = lp(ir, 5200)
        ir /= np.sqrt(np.sum(ir ** 2)) + 1e-9
        src = x[:, ch] if x.ndim == 2 else x
        out.append(fftconvolve(src, ir)[:len(src) + k])
    w = np.stack(out, axis=1)
    dry = stereo(x) if x.ndim == 1 else x
    d = np.zeros_like(w)
    d[:len(dry)] = dry
    return d * (1 - wet) + w * wet


def root_hz(x):
    """The loop's tonal centre: the strongest pitch class in its spectrum, as a frequency in octave 3."""
    m = x.mean(axis=1) if x.ndim == 2 else x
    spec = np.abs(np.fft.rfft(m[: n(16)] * np.hanning(n(16))))
    f = np.fft.rfftfreq(n(16), 1 / SR)
    ok = (f > 55) & (f < 1800)
    pc = np.zeros(12)
    midi = 69 + 12 * np.log2(f[ok] / 440.0)
    np.add.at(pc, np.round(midi).astype(int) % 12, spec[ok] ** 2)
    k = int(np.argmax(pc))
    return 440.0 * 2 ** ((k + 48 - 69) / 12.0)      # pitch class k in octave 3


def piano(f, sec=3.5, vel=0.8):
    """A soft felt-piano note: decaying partials, a slight detune and a hammer tick."""
    t = np.arange(n(sec)) / SR
    x = np.zeros_like(t)
    for h, a in ((1, 1.0), (2, 0.42), (3, 0.2), (4, 0.11), (5, 0.06), (6, 0.03)):
        fh = f * h * (1 + 0.0004 * h * h)
        x += a * np.sin(2 * np.pi * fh * t + h) * np.exp(-t * (1.6 + 0.9 * h))
        x += 0.35 * a * np.sin(2 * np.pi * fh * 1.0015 * t) * np.exp(-t * (1.9 + 0.9 * h))
    x *= np.minimum(1, t / 0.004)
    tick = np.random.default_rng(int(f)).standard_normal(n(0.012)) * np.exp(-np.arange(n(0.012)) / n(0.003))
    x[: len(tick)] += hp(tick, 2500) * 0.05
    return lp(x, 3800) * vel


def strings(f, sec):
    """A dark bowed pad: detuned saws, low-passed, slow swell."""
    t = np.arange(n(sec)) / SR
    x = np.zeros_like(t)
    for d in (-0.006, -0.002, 0.003, 0.007):
        ph = (f * (1 + d) * t + np.random.default_rng(int(f * 100 + d * 1e4)).random()) % 1.0
        x += 2 * ph - 1
    x = lp(x * (1 + 0.15 * np.sin(2 * np.pi * 5.1 * t)), 900, 4)
    return x * env_curve(len(x), [(0, 0), (0.35, 1), (0.85, 1), (1, 0)]) / 4


def loop_bed(src, sec, xfade=2.0):
    """Loop a stereo bed to sec with crossfades."""
    out = np.zeros((n(sec), 2))
    pos, step = 0, len(src) - n(xfade)
    fade = np.linspace(0, 1, n(xfade))[:, None]
    while pos < len(out):
        seg = src.copy()
        seg[: n(xfade)] *= fade if pos > 0 else 1
        seg[-n(xfade):] *= fade[::-1]
        k = min(len(seg), len(out) - pos)
        out[pos:pos + k] += seg[:k]
        pos += step
    return out


def gain_env(sec, pts):
    """Absolute-time envelope [(t, g), ...] over sec."""
    t = np.arange(n(sec)) / SR
    return np.interp(t, [p[0] for p in pts], [p[1] for p in pts])[:, None]
def suspense(st, dur):
    r = A.rng_for("steam_suspense")
    N = n(dur)
    music = np.zeros((N, 2))
    sfx = np.zeros((N, 2))
    # the edit's landmarks (make_steam_trailers.suspense_edit)
    t_build, t_black, t_title, t_black2, t_eye, t_fence, t_tag = st[10], st[19], st[20], st[21], st[22], st[23], st[24]

    # 1. the game's dread score, looped, swelling into the build, cut dead at the black
    dread = loop_bed(load2("music/score_dread_loop.wav"), t_black + 0.05)
    g = gain_env(len(dread) / SR, [(0, 0), (2.5, 0.38), (st[7], 0.42), (st[7] + 0.3, 0.26), (st[8], 0.3),
                                    (t_build, 0.55), (t_black - 0.4, 0.85), (t_black, 0.0)])
    put(music, dread * g, 0.0)
    R = root_hz(load2("music/score_dread_loop.wav"))

    # 2. the piano motif (natural minor + the raised 7th), in the loop's key
    semis = {"1": 0, "2": 2, "b3": 3, "4": 5, "5": 7, "b6": 8, "7": 11, "8": 12, "b10": 15, "9": 14}
    phrase_a = ["8", "b10", "9", "8", "5", "b6", "5", "7"]
    phrase_b = ["8", "b10", "9", "8", "5", "b6", "7", "1"]
    keys = []
    t = st[1] + 0.8
    for ph, step, vel in ((phrase_a, 0.9, 0.55), (phrase_b, 0.9, 0.6), (phrase_a, 0.9, 0.62), (phrase_b, 0.85, 0.66)):
        for i, d in enumerate(ph):
            if t > st[7] - 0.5:
                break
            keys.append((t, R * 2 * 2 ** (semis[d] / 12.0), vel * (1.0 if i % 4 else 1.15)))
            t += step
    t = st[8] + 0.4                       # after the card: the motif again, an octave lower doubling, a little faster
    while t < t_build - 0.2:
        for d in phrase_a:
            if t >= t_build - 0.2:
                break
            f = R * 2 * 2 ** (semis[d] / 12.0)
            keys.append((t, f, 0.6))
            keys.append((t, f / 2, 0.35))
            t += 0.6
    pno = np.zeros((N, 2))
    for (tk, f, v) in keys:
        put(pno, piano(f, 3.2, v), tk, 1.0, float(np.clip((np.log2(f / R) - 1.5) * 0.4, -0.5, 0.5)))
    put(music, reverb(pno, 3.6, 0.5)[:N], 0.0, 0.32)
    # the last note hangs alone over the card
    put(music, reverb(stereo(piano(R * 2 * 2 ** (11 / 12), 5.0, 0.7)), 4.5, 0.6), st[7] + 0.2, 0.3)

    # 3. a low string pad (root, then a minor-second rub in the build)
    put(music, stereo(strings(R / 2, st[7] - st[1] + 1.0), -0.2), st[1], 0.20)
    put(music, stereo(strings(R / 2 * 2 ** (7 / 12), st[7] - st[1] + 1.0), 0.2), st[1] + 0.4, 0.12)
    put(music, stereo(strings(R / 2, t_black - st[8]), -0.3), st[8], 0.22)
    put(music, stereo(strings(R / 2 * 2 ** (1 / 12), t_black - t_build), 0.3), t_build, 0.16)

    # 4. the build: a pulse speeding up on the root, the old riser, ticks, a hit on every cut
    tt, bpm = t_build, 96.0
    while tt < t_black - 0.1:
        k = (tt - t_build) / (t_black - t_build)
        put(music, A.kick(r, 1.0, R * 0.8, R / 4, 0.3, 0.6), tt, 0.5 + 0.4 * k)
        tt += 60.0 / bpm
        bpm = 96 + 104 * k
    put(music, TA.riser(r, t_black - t_build - 1.0), t_build + 1.0, 0.33)
    for k in range(10, 19):
        put(music, TA.boom(r, 2.0, 42.0), st[k], 0.45)
        put(sfx, TA.tick(r), st[k], 0.22, 0.2)
    # 5. place: wind, bells, the inn, the radio, the gate, the torn window
    w = loop_bed(stereo(L("sfx/ambience/wind_howl.wav")), dur)
    put(sfx, w * gain_env(dur, [(0, 0), (1.5, 0.30), (st[3], 0.3), (st[3] + 0.5, 0.10), (st[6] - 0.3, 0.1),
                                (st[6] + 0.3, 0.32), (st[9] + 3, 0.34), (t_black, 0.22), (t_black, 0), (t_title + 0.3, 0),
                                (t_title + 1.5, 0.18), (t_eye, 0.18), (t_eye, 0), (t_fence + 0.4, 0), (t_fence + 1.4, 0.2), (dur, 0.12)]), 0.0)
    put(sfx, L("sfx/ambience/wind_gust_01.wav"), st[1] + 0.5, 0.35, -0.5)
    put(sfx, L("sfx/ambience/church_bell_far.wav"), st[1] + 2.2, 0.42, 0.3)
    put(sfx, L("sfx/ambience/wind_gust_02.wav"), st[2] + 1.0, 0.3, 0.5)
    put(sfx, L("sfx/ambience/stable_creak_02.wav"), st[3] + 0.9, 0.45, -0.4)
    put(sfx, L("sfx/ambience/c47_creak_03.wav"), st[3] + 3.1, 0.35, 0.4)
    put(sfx, L("sfx/world/radio_tune_01.wav"), st[4] + 0.1, 0.45, 0.35)
    put(sfx, L("sfx/world/radio_static_01.wav"), st[4] + 1.2, 0.35, 0.35)
    put(sfx, L("sfx/world/door_creak_02.wav"), st[5] + 0.3, 0.55, -0.2)
    put(sfx, L("sfx/ambience/wind_gust_03.wav"), st[5] + 1.6, 0.3, 0.4)
    put(sfx, L("sfx/terror/zombie_breath_close_02.wav"), st[6] + 1.0, 0.4, 0.3)
    put(sfx, L("sfx/world/board_break_02.wav"), st[6] + 2.6, 0.6, 0.1)
    put(sfx, L("sfx/horror/whisper_02.ogg"), st[6] + 3.4, 0.35, -0.4)
    put(sfx, L("sfx/horror/whisper_04.ogg"), st[7] + 0.9, 0.3, 0.5)
    put(sfx, L("sfx/horror/bell_far_02.ogg"), st[8] + 0.3, 0.35, -0.3)
    put(sfx, L("sfx/terror/zombie_growl_low_02.wav"), st[8] + 2.4, 0.55, 0.2)
    put(sfx, L("sfx/horror/whisper_05.ogg"), st[8] + 3.2, 0.3, 0.5)
    put(sfx, L("sfx/ambience/kranich_creak_02.wav"), st[9] + 0.6, 0.35, -0.3)
    # heartbeat under the second half, quickening
    tt = st[7] + 0.6
    while tt < t_black - 0.2:
        k = (tt - st[7]) / (t_black - st[7])
        put(music, TA.heartbeat(r), tt, 0.35 + 0.35 * k)
        tt += 60.0 / (54 + 76 * k)
    # the horde
    put(sfx, L("sfx/terror/horde_swell_01.wav"), t_build - 0.3, 0.6)
    put(sfx, L("sfx/terror/horde_swell_02.wav"), st[13], 0.55)
    put(sfx, L("sfx/terror/zombie_breath_close_04.wav"), st[11], 0.6, -0.2)
    put(sfx, L("sfx/world/board_slam_01.wav"), st[12] + 0.2, 0.6, 0.3)
    put(sfx, L("sfx/terror/zombie_scream_02.wav"), st[14] + 0.1, 0.55, -0.2)
    put(sfx, L("sfx/terror/zombie_breath_close_05.wav"), st[15], 0.55, 0.2)
    put(sfx, L("sfx/world/board_break_04.wav"), st[16], 0.6, -0.3)
    put(sfx, L("sfx/terror/zombie_growl_low_04.wav"), st[17], 0.5)
    put(sfx, L("sfx/terror/zombie_scream_01.wav"), st[18] + 0.15, 0.75)

    # 6. the black, the title, the eye, the fence
    a, b = n(t_black), n(t_title)
    ramp = n(0.025)
    for buf in (music, sfx):
        buf[a:a + ramp] *= np.linspace(1, 0, ramp)[:, None]
        buf[a + ramp:b] = 0.0
    put(music, TA.boom(r, 7.0), t_title, 0.95)
    put(music, load2("music/stinger_round_start.wav"), t_title + 0.25, 0.8)
    put(music, stereo(strings(R / 2, t_black2 - t_title + 1.0)), t_title + 0.5, 0.14)
    put(sfx, L("sfx/terror/zombie_breath_close_01.wav"), t_black2 + 0.4, 0.5)
    put(sfx, L("sfx/zombies/screamer_scream_01.wav"), t_eye + 0.02, 0.8)
    put(music, TA.boom(r, 1.8, 44.0), t_eye, 0.75)
    a = n(t_eye + 0.9)
    for buf in (music, sfx):
        buf[a:a + ramp] *= np.linspace(1, 0, ramp)[:, None]
        buf[a + ramp:n(t_fence + 0.3)] = 0.0
    go = load2("music/stinger_game_over.wav")[: n(dur - t_fence)]
    go *= np.linspace(1, 0, len(go))[:, None] ** 0.7
    put(music, go, t_fence + 0.3, 0.6)
    put(sfx, L("sfx/horror/bell_far_03.ogg"), t_tag + 0.2, 0.3)

    out = music + sfx
    out = hp(out, 28)
    return TA.limit(out, 0.89)


def write_loud(path, x, lufs=-16.0):
    """Write the WAV, then loudness-normalise it in place for the web (ffmpeg loudnorm, true peak -1 dB)."""
    tmp = path + ".raw.wav"
    TA.write_wav(tmp, x)
    subprocess.run(["ffmpeg", "-v", "error", "-y", "-i", tmp, "-af", "loudnorm=I=%g:TP=-1.0:LRA=14" % lufs, "-ar", str(SR), path], check=True)
    os.remove(tmp)