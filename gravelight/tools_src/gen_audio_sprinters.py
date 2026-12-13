"""Run after gen_audio.py and gen_audio_terror.py. Pass a folder containing
the two CC0 archives listed in audio/sfx/risen/SOURCE.txt. No network at runtime.
"""
import hashlib
import io
import json
from pathlib import Path
import re
import sys
from zipfile import ZipFile

import numpy as np
from scipy.io import wavfile
from scipy.signal import resample_poly

sources = Path(sys.argv.pop(1))
import gen_audio as A


def archive(name, digest):
    raw = (sources / name).read_bytes()
    if hashlib.sha256(raw).hexdigest() != digest:
        raise ValueError("Unexpected archive checksum: " + name)
    return ZipFile(io.BytesIO(raw))


z = archive("zombies.zip", "8096ceeb4dac35d9eef9bfe0cc6649778d1eebf141b208d394ac338b9e5be314")
v = archive("voices.zip", "041ef356efc5d947db903530d68eb55b7e6fbfb77b96fdd092ab81eb8be59d57")


def sample(name, rate=100):
    if isinstance(name, int):
        src = io.BytesIO(z.read(f"zombies/zombie-{name}.wav"))
    elif "/" not in name:
        src = io.BytesIO(v.read("Voice Effects Zombie-Skeleton-Monster Human Male/" + name + ".wav"))
    else:
        src = Path(A.GL, "audio/sfx", name + ".wav")
    sr, x = wavfile.read(src)
    assert sr == A.SR
    x = x.astype(float)
    if x.ndim == 2:
        x = x.mean(axis=1)
    return A.nrm(A.hp(resample_poly(x, 100, rate), 60))


def mix(key, i, length, layers, db, cap, profile="zombie"):
    # Place the dry articulation first. The second throat lags a few cycles.
    x = A.zeros(length)
    for offset, gain, wave in layers:
        A.place(x, wave, offset, gain)
    x = A.fade(A.sat(A.hp(x, 43), 1.35), .002, .075)
    x = A.reverb(x, A.rng_for(key + str(i)), .39, .105, 3800, .018)
    A.emit(key, f"sfx/risen/{key}_{i:02d}", A.fit(x, length + .21), -2.0,
           volume_db=db, max_voices=cap, bus="SFX", attenuation=profile,
           pitch=[.95, 1.05], vol_jitter_db=1.0)


for i, take in enumerate([16, 17, 18, 19, 20, 21, 15, 1], 1):
    throat = sample(take, 82 + i % 4 * 5)
    mix("zombie_groan", i, len(throat)/A.SR + .06, [
        (0, 1, throat), (.038, .32, sample(take, 68 + i % 4 * 4)),
        (.09, .18, sample(f"terror/zombie_wet_{i%5+1:02d}"))], -4, 6)

for i, take in enumerate([3, 4, 6, 7, 11, 13], 1):
    mix("zombie_attack", i, .66, [
        (0, .82, sample(f"zombieYell{i}", 83)), (.012, .9, sample(take, 92)),
        (.027, .24, sample(f"zombies/ganger_attack_{i:02d}"))], -4, 4)
    mix("zombie_death", i, 1.19, [
        (0, .94, sample(f"zombieDeath{i%4+1}", 78)), (.03, .82, sample(14+i, 87)),
        (.31, .23, sample(f"terror/zombie_gurgle_{i%4+1:02d}"))], -5, 4)
    # Two separate stresses per breath, deliberately out of time with the feet.
    mix("zombie_sprint", i, 1.1, [
        (0, .63, sample(f"zombieYell{11-i}", 89)), (.22, .4, sample(24, 96)),
        (.36, 1, sample(take, 106)), (.41, .27, sample(take, 74)),
        (0, .17, sample(f"terror/zombie_breath_close_{i%5+1:02d}"))], -4, 3)

for i, take in enumerate([9, 10, 12, 8], 1):
    edge = sample(f"terror/zombie_scream_{i:02d}", 93)
    mix("zombie_scream", i, 1.54, [
        (0, .34, edge), (.225, 1, sample(take, 87)),
        (.265, .58, sample(f"zombieYell{i+1}", 81)), (.61, .31, sample(14+i, 92))], -4, 2)
    # Clutch, teeth almost at the listener, then a high break over the low voice.
    mix("sprinter_scream", i, 1.02, [
        (0, .92, sample(f"zombieYell{i+2}", 79)), (.043, 1, sample(take, 97)),
        (.083, .48, sample(take, 68)), (.105, .48, edge[A.N(.28):]),
        (.41, .32, sample("humanDeath1" if i % 2 else "humanDeath2", 82))], -2, 2)

for i in range(1, 4):
    # A reversed rasp inhales into a bark. Leave a short gap before the
    # scream at contact (0.45 s) so a miss sounds different from a catch.
    gasp = sample(f"zombieYell{i+3}", 122)[:A.N(.21)][::-1]
    mix("sprinter_pounce", i, .40, [
        (0, .64, gasp), (0, .52, sample(f"player/cloth_sprint_start_{i:02d}", 131)),
        (.126, .91, sample(f"zombieYell{i+5}", 101)),
        (.15, .64, sample(24, 114))], -3, 3)
    mix("sprinter_vault", i, .54, [
        (0, .83, sample(f"player/grab_cloth_{i:02d}", 118)),
        (.026, .57, sample(f"player/shove_hit_{i:02d}", 125)),
        (.048, .64, sample(f"player/dive_whoosh_{i:02d}", 111)),
        (.11, .39, sample(f"player/gear_rattle_sprint_{i:02d}"))], -5, 3)
    t = A.tax(A.N(.32))
    weight = np.sin(2*np.pi*(44*t + 2.9*(1-np.exp(-t/.035)))) * np.exp(-t/.084)
    mix("sprinter_slam", i, .81, [
        (0, 1, sample(f"player/dive_thud_{i:02d}", 84)),
        (.016, .52, weight), (.042, .46, sample(f"player/gear_rattle_{i:02d}", 91)),
        (.091, .52, sample("humanYell3", 78+i*4)),
        (.173, .24, sample(f"player/grab_cloth_{i:02d}", 83))], -3, 2, "quiet")

# Keep hand tuning and the bank's key order intact on subsequent bakes.
path = Path(A.AUDIO_JSON)
text = path.read_text(encoding="utf-8")
bank = json.loads(text)["sounds"]
for key, entry in A.KEYS.items():
    if key in bank and "/risen/" in bank[key]["files"][0]:
        entry.update({k: val for k, val in bank[key].items() if k != "files"})
    block = '    "' + key + '": ' + json.dumps(entry, indent=2).replace("\n", "\n    ")
    if key in bank:
        text, n = re.subn(r'    "' + key + r'": \{.*?\n    \}', block, text, flags=re.S)
        assert n == 1
    else:
        pos = text.index('    "zombie_attack":')
        text = text[:pos] + block + ",\n" + text[pos:]
json.loads(text)
path.write_text(text, encoding="utf-8", newline="\n")
print(f"{len(A.STATS)} clips, {sum(duration for _, duration in A.STATS):.2f} seconds")
