#!/usr/bin/env python3
"""UPDATE 25 (T-353): the per-weapon recoil profile keys (feel.vm_*) of the weapon rows.

Default (Step A, Classic does not change): every base weapon row (weapons.json `weapons`) gets the eight profile
keys it lacks, at the value WeaponHolder.recoil_profile() resolves for it today: the row's own feel, else its class
(weapons.json `feel.classes[<class>]`, over `classes.default`), else the defaults recoil_profile() falls back to
(vm_back 0.03, vm_lift 0.12, vm_climb 4.0, vm_roll 2.0, vm_damp 0.55, vm_spring 20.0), and gunfeel.json
`recoil.side` (0.15) and `recoil.recover` (0.0). Keys a row already has are not touched.

--heavy (Step B): writes `presets.heavy` entries into data/gravelight/feel/weapons.json for the non-wonder,
non-pattern weapons of the rifle, pistol, smg, assault, bolt, sniper, lmg and shotgun classes, by the pattern gun of
their class (pistol m1911, smg thompson, rifle and assault m1_garand, bolt and sniper kar98k, lmg mg42, shotgun
trench_gun):
    heavy(w)[k] = classic(w)[k] * heavy(p)[k] / classic(p)[k]     (heavy(p)[k] when classic(p)[k] == 0)
rounded to 4 decimals and capped at 2 x heavy(p)[k]. A key the pattern gun's Heavy does not set (vm_spring) gets no
entry, so its Heavy value is the Classic one (the pattern guns do not set it either). Launcher and special weapons
(panzerschreck, flamethrower) and the wonder weapons get no Heavy entries. Existing entries are never touched:
a weapon that already has an entry makes the run stop. Writes docs/u25/t353_recoil_table.md.

Run from the repo root:
    python -I tools/u25_recoil_rows.py            (Step A)
    python -I tools/u25_recoil_rows.py --heavy    (Step B)
"""
import json
import os
import sys
from collections import OrderedDict

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
WEAPONS = os.path.join(ROOT, "data", "gravelight", "weapons.json")
FEEL = os.path.join(ROOT, "data", "gravelight", "feel", "weapons.json")
GUNFEEL = os.path.join(ROOT, "data", "gravelight", "gunfeel.json")
TABLE = os.path.join(ROOT, "docs", "u25", "t353_recoil_table.md")

KEYS = ["vm_back", "vm_lift", "vm_climb", "vm_side", "vm_roll", "vm_spring", "vm_damp", "vm_recover"]
HARD = {"vm_back": 0.03, "vm_lift": 0.12, "vm_climb": 4.0, "vm_roll": 2.0, "vm_damp": 0.55, "vm_spring": 20.0}
PATTERN_OF = {"pistol": "m1911", "smg": "thompson", "rifle": "m1_garand", "assault": "m1_garand",
              "bolt": "kar98k", "sniper": "kar98k", "lmg": "mg42", "shotgun": "trench_gun"}
PATTERNS = ["thompson", "m1_garand", "kar98k", "m1911", "mg42", "trench_gun"]


def load(path):
    with open(path, encoding="utf-8") as f:
        return json.load(f, object_pairs_hook=OrderedDict)


def dump(obj, path, indent):
    with open(path, "w", encoding="utf-8", newline="\n") as f:
        f.write(json.dumps(obj, indent=indent, ensure_ascii=False) + "\n")


def resolved_today(w, gun, wid):
    """The eight keys recoil_profile() resolves for base row `wid` today (raw JSON values)."""
    row = w["weapons"][wid]
    rf = row.get("feel", {})
    classes = w["feel"]["classes"]
    merged = {}
    merged.update(classes.get("default", {}))
    merged.update(classes.get(row["class"], {}))
    out = OrderedDict()
    for k in KEYS:
        if k in rf:
            out[k] = rf[k]
        elif k in merged:
            out[k] = merged[k]
        elif k == "vm_side":
            out[k] = gun["side"]
        elif k == "vm_recover":
            out[k] = gun["recover"]
        else:
            out[k] = HARD[k]
    return out


def step_a(w, gun):
    added = []
    for wid, row in w["weapons"].items():
        feel = row.setdefault("feel", OrderedDict())
        missing = [k for k in KEYS if k not in feel]
        if not missing:
            continue
        vals = resolved_today(w, gun, wid)
        for k in missing:
            feel[k] = vals[k]
        added.append((wid, row["class"], missing))
    for wid, cls, missing in added:
        print("%-16s %-10s + %s" % (wid, cls, ", ".join(missing)))
    if not added:
        print("every base row already carries the eight keys")
    for wid, row in w["weapons"].items():
        assert all(k in row["feel"] for k in KEYS), wid
        assert float(row["feel"]["vm_recover"]) == 0.0, "%s: Classic recovery is 0 today" % wid
    dump(w, WEAPONS, 1)
    print("Step A: %d rows got missing keys; wrote %s" % (len(added), WEAPONS))
    return 0


def step_b(w, feel):
    heavy = feel["presets"]["heavy"]
    gun_keys = {}
    for pid in PATTERNS:
        gun_keys[pid] = {k: heavy["weapons.weapons.%s.feel.%s" % (pid, k)]
                         for k in KEYS if "weapons.weapons.%s.feel.%s" % (pid, k) in heavy}
    rows = []
    for wid, row in w["weapons"].items():
        cls = row["class"]
        if wid in PATTERNS or cls not in PATTERN_OF:
            continue
        for k in KEYS:
            if k not in row["feel"]:
                print("Step A has not run: %s lacks %s" % (wid, k))
                return 1
        pid = PATTERN_OF[cls]
        classic_w = {k: float(row["feel"][k]) for k in KEYS}
        classic_p = {k: float(w["weapons"][pid]["feel"][k]) for k in KEYS}
        entries = OrderedDict()
        heavy_w = OrderedDict()
        clamped = []
        for k in KEYS:
            hp = gun_keys[pid].get(k)
            if hp is None:
                heavy_w[k] = classic_w[k]          # the pattern gun's Heavy sets nothing: Heavy = Classic
                continue
            cp = classic_p[k]
            v = hp if cp == 0 else classic_w[k] * hp / cp
            v = round(v, 4)
            cap = round(2 * hp, 4)
            if v > cap:
                v = cap
                clamped.append(k)
            heavy_w[k] = v
            entries["weapons.weapons.%s.feel.%s" % (wid, k)] = v
        for key in entries:
            if key in heavy:
                print("refusing: %s already has a Heavy entry; restore the feel file first" % key)
                return 1
        rows.append((wid, cls, pid, classic_w, heavy_w, clamped, entries))
    for wid, cls, pid, cw, hw, clamped, entries in rows:
        for key, v in entries.items():
            heavy[key] = v
    print("%-16s %-10s %-11s %s" % ("weapon", "class", "pattern", "heavy vm_back .. vm_recover (clamped keys)"))
    for wid, cls, pid, cw, hw, clamped, entries in rows:
        print("%-16s %-10s %-11s %s %s" % (wid, cls, pid, " ".join("%g" % hw[k] for k in KEYS),
                                          ",".join(clamped) if clamped else "-"))
    write_table(rows, feel)
    dump(feel, FEEL, 2)
    print("Step B: %d weapons got Heavy entries; wrote %s and %s" % (len(rows), FEEL, TABLE))
    return 0


def fmt(v):
    return "%g" % v


def write_table(rows, feel):
    os.makedirs(os.path.dirname(TABLE), exist_ok=True)
    lines = ["# UPDATE 25 T-353: recoil profiles (the eight feel.vm_* keys per weapon)", "",
             "Classic = the row's values after Step A (today's resolved values). Heavy = Classic x the pattern gun's",
             "Heavy / Classic per key (rounded to 4 decimals, capped at 2 x the pattern gun's Heavy). vm_spring has no",
             "Heavy preset on the pattern guns, so its Heavy value is the Classic one. vm_recover is 0 in Classic",
             "(the stiffness is vm_spring), so the pattern gun's Heavy recovery time is used as it is. Launcher and",
             "special weapons and the wonder weapons keep their Classic values (no Heavy entries).", "",
             "| weapon | class | pattern | Classic: back, lift, climb, side, roll, spring, damp, recover | "
             "Heavy: back, lift, climb, side, roll, spring, damp, recover | clamped |",
             "|---|---|---|---|---|---|---|"]
    for wid, cls, pid, cw, hw, clamped, entries in rows:
        lines.append("| %s | %s | %s | %s | %s | %s |" % (
            wid, cls, pid, ", ".join(fmt(cw[k]) for k in KEYS), ", ".join(fmt(hw[k]) for k in KEYS),
            ", ".join(clamped) if clamped else "-"))
    lines += ["", "Hand adjustments: none yet (see the commit message and the report)."]
    with open(TABLE, "w", encoding="utf-8", newline="\n") as f:
        f.write("\n".join(lines) + "\n")


def main():
    w = load(WEAPONS)
    gun = load(GUNFEEL)["recoil"]
    if "--heavy" in sys.argv:
        return step_b(w, load(FEEL))
    return step_a(w, gun)


if __name__ == "__main__":
    sys.exit(main())
