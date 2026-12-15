"""Render the GRAVELIGHT one-shot sweeteners from deterministic, in-house synthesis."""
import math
import random
import struct
import wave
from pathlib import Path

RATE = 24000
OUTPUT = Path(__file__).resolve().parents[2] / "gravelight/audio/sfx/immersion"


def soft_hit(t, start, attack, decay):
    t -= start
    return 0.0 if t <= 0 else (1 - math.exp(-t / attack)) * math.exp(-t / decay)


def render(key, take, duration):
    rng = random.Random("gravelight/" + key + "/" + str(take))
    tone = rng.uniform(0.91, 1.08)
    taps = [(rng.uniform(0.03, 0.26), rng.uniform(0.25, 0.8)) for _ in range(11)]
    samples = []
    low = mid = body = 0.0
    for i in range(round(duration * RATE)):
        t = i / RATE
        phase = math.tau * t * tone
        noise = rng.uniform(-1.0, 1.0)
        low += 0.032 * (noise - low)
        mid += 0.27 * (noise - mid)
        body += 0.085 * (noise - body)
        if key == "stage_contact":
            # A springy dry double tap. Leave the very front of the original recording clear.
            first = soft_hit(t, 0.009, 0.0006, 0.009)
            second = soft_hit(t, 0.037 + 0.002 * take, 0.001, 0.014)
            steel = math.sin(phase * 1630) + 0.56 * math.sin(phase * 2723)
            x = ((noise - mid) + steel * 0.17) * first
            x += (mid + math.sin(phase * 462) * 0.35) * second * 1.2
        elif key == "stage_tear":
            # Coarse fibres part in clusters with individual short wooden resonances.
            cracks = sum(a * soft_hit(t, at, 0.0007, 0.012) for at, a in taps)
            wood = math.sin(phase * (312 - 62 * t)) + 0.4 * math.sin(phase * 593)
            x = (mid - low + wood * 0.22) * cracks + body * soft_hit(t, 0.01, 0.06, 0.09)
        else:
            # A low, damped room impact with decorrelated reflections. The open-air take
            # rolls off the high band and leaves a longer diffuse tail.
            far = key == "stage_horizon"
            attack = soft_hit(t, 0.002, 0.012 if far else 0.003, 0.096 if far else 0.042)
            bass = math.sin(phase * 62 + 6.0 * (1 - math.exp(-t * 42)))
            x = (bass * 0.33 + 1.4 * low + (0.2 if far else 0.66) * body) * attack
            tail = sum(a * soft_hit(t, at, 0.003, 0.093 if far else 0.049) for at, a in taps[:6])
            x += (low + body * 0.44 + (mid - body) * (0.055 if far else 0.16)) * tail * 0.65
        samples.append(x)
    mean = sum(samples) / len(samples)
    windowed = [(v - mean) * min(1, i / 24, (len(samples) - 1 - i) / 420) for i, v in enumerate(samples)]
    # Keep the take-to-take loudness stable and retain ample headroom for the dry cue.
    gain = 0.16 / math.sqrt(sum(v * v for v in windowed) / len(windowed))
    pcm = [round(24575 * math.tanh(gain * v)) for v in windowed]
    with wave.open(str(OUTPUT / f"{key}_{take:02d}.wav"), "wb") as f:
        f.setparams((1, 2, RATE, 0, "NONE", "not compressed"))
        f.writeframes(struct.pack(f"<{len(pcm)}h", *pcm))


if __name__ == "__main__":
    OUTPUT.mkdir(parents=True, exist_ok=True)
    for family, seconds in (("stage_contact", 0.155), ("stage_body", 0.46),
                            ("stage_horizon", 0.68), ("stage_tear", 0.43)):
        for variant in range(1, 4):
            render(family, variant, seconds)
