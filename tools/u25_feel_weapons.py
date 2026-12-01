#!/usr/bin/env python3
"""UPDATE 25 (T-353): writes the Heavy ADS times into data/gravelight/feel/weapons.json.

Every weapon row and its upgraded row (62 writes) gets the Heavy `ads_time` of its class (the lead's call 8):
0.2 s for pistols and SMGs, 0.3 s for rifles, bolt-actions, assault rifles and MGs. Shotguns, snipers, the
launcher, the flamethrower and the wonder weapons keep theirs (no write). Other entries in the file's
`presets.heavy` (recoil profiles, one_handed, ...) are kept as they are. Run from the repo root:
    python -I tools/u25_feel_weapons.py [--check]
--check: exit 1 when the file is not what this script would write (the unit test checks the same rule).
"""
import json
import sys
from collections import OrderedDict

WEAPONS = "data/gravelight/weapons.json"
FEEL = "data/gravelight/feel/weapons.json"
HEAVY_ADS = {"pistol": 0.2, "smg": 0.2, "rifle": 0.3, "bolt": 0.3, "assault": 0.3, "lmg": 0.3}


def main() -> int:
    w = json.load(open(WEAPONS, encoding="utf-8"), object_pairs_hook=OrderedDict)
    feel = json.load(open(FEEL, encoding="utf-8"), object_pairs_hook=OrderedDict)
    heavy = feel["presets"]["heavy"]
    want = OrderedDict((k, v) for k, v in heavy.items() if not k.endswith(".ads_time"))
    writes = OrderedDict()
    for wid, row in w["weapons"].items():
        cls = row.get("class", "")
        if cls not in HEAVY_ADS:
            continue
        writes["weapons.weapons.%s.ads_time" % wid] = HEAVY_ADS[cls]
    for uid, row in w.get("upgraded", {}).items():
        base = uid[:-3] if uid.endswith("_up") else row.get("base", "")
        cls = row.get("class", w["weapons"].get(base, {}).get("class", ""))
        if cls not in HEAVY_ADS:
            continue
        writes["weapons.upgraded.%s.ads_time" % uid] = HEAVY_ADS[cls]
    out = OrderedDict(writes)
    out.update(want)
    if "--check" in sys.argv:
        ok = dict(out) == dict(heavy)
        print("feel/weapons.json Heavy ads_time:", "ok" if ok else "out of date", "(%d writes)" % len(writes))
        return 0 if ok else 1
    feel["presets"]["heavy"] = out
    with open(FEEL, "w", encoding="utf-8", newline="\n") as f:
        f.write(json.dumps(feel, indent=2, ensure_ascii=False) + "\n")
    print("wrote %d ads_time writes into %s" % (len(writes), FEEL))
    return 0


if __name__ == "__main__":
    sys.exit(main())
