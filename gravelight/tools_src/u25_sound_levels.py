#!/usr/bin/env python3
"""T-354: the loudness of the UPDATE 25 section 5 sounds against the footsteps (docs/AUDIO_MIX.md: footsteps are the
mix reference, -33.0 LUFS momentary, the loudest 400 ms of the footstep_* keys, key volume included).

    python gravelight/tools_src/u25_sound_levels.py [--apply] [--lock]

Prints every new key's momentary loudness (volume_db included) and where it sits against its target (an offset in dB
from the footstep reference). --apply sets each key's volume_db in audio.json so it lands on its target (rounded to
0.5 dB); the exit code is 1 when a key is more than TOL dB off its target. The brass tinks are listed at the level
the pool plays them at on stone, 1 m away, before the surface offset and the impact-speed scaling.
"""
import json
import math
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import amb_loudness as L  # noqa: E402

AUDIO = os.path.join(L.ROOT, "data", "gravelight", "audio.json")
TOL = 1.0
# key -> target offset from the footstep reference (dB). Footsteps themselves are the 0.
TARGETS = {
    "footstep_earth": 0.0, "footstep_water": 1.0,
    "brass_tink_stone": -11.0, "brass_tink_metal": -10.0, "brass_tink_wood": -13.0, "brass_tink_snow": -23.0,
    "brass_tink_hay": -24.0, "brass_tink_earth": -19.0, "brass_tink_water": -15.0,
    "hull_tink_stone": -11.0, "hull_tink_wood": -12.0, "hull_tink_metal": -11.0,
    "clip_land_stone": -8.0, "clip_land_wood": -10.0, "clip_land_metal": -8.0,
    "gear_rattle": -14.0, "gear_rattle_sprint": -10.0,
    "cloth_sprint_start": -11.0, "cloth_sprint_stop": -13.0, "cloth_aim_in": -14.0, "cloth_aim_out": -15.0,
    "shove_swing": 3.0, "shove_hit": 4.0, "grab_cloth": -6.0, "shield_break": 6.0, "shield_throw": 3.0,
    "dive_whoosh": -8.0, "dive_thud": 3.0, "dive_grunt": -4.0, "getup_cloth": -12.0,
}


def main() -> int:
    apply = "--apply" in sys.argv
    audio = json.load(open(AUDIO, encoding="utf-8"))
    sounds = audio["sounds"]
    ref = L.psum_mean([L.key_lufs(sounds, "footstep_" + s, True) for s in ["snow", "wood", "stone", "metal", "hay"]]) if hasattr(L, "psum_mean") else \
        10 * math.log10(sum(10 ** (L.key_lufs(sounds, "footstep_" + s, True) / 10) for s in ["snow", "wood", "stone", "metal", "hay"]) / 5)
    print("footstep reference (5 keys, loudest 400 ms): %.1f LUFS" % ref)
    bad = 0
    changed = {}
    for key, off in TARGETS.items():
        if key not in sounds:
            print("MISSING", key)
            bad += 1
            continue
        lufs = L.key_lufs(sounds, key, True)
        target = ref + off
        diff = target - lufs
        print("%-22s %7.1f LUFS  target %7.1f (%+5.1f vs steps)  %s" % (key, lufs, target, off, "ok" if abs(diff) <= TOL else "off %+.1f dB" % diff))
        if abs(diff) > TOL:
            bad += 1
            if apply:
                new = round((float(sounds[key].get("volume_db", 0.0)) + diff) * 2) / 2
                sounds[key]["volume_db"] = new
                changed[key] = new
    if apply and changed:
        text = open(AUDIO, encoding="utf-8", newline="").read()
        nl = "\r\n" if "\r\n" in text else "\n"
        import re
        t = text.replace("\r\n", "\n")
        for key, v in changed.items():
            rx = re.compile(r'(\n    "%s": \{.*?"volume_db": )(-?[\d.]+)' % re.escape(key), re.S)
            assert rx.search(t), key
            t = rx.sub(lambda m: m.group(1) + repr(float(v)), t, count=1)
        json.loads(t)
        open(AUDIO, "w", encoding="utf-8", newline="").write(t.replace("\n", nl))
        print("applied:", json.dumps(changed))
    return 1 if bad and not apply else 0


if __name__ == "__main__":
    sys.exit(main())
