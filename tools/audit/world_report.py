"""Render the Phase 0 interactable index from the headless world_inventory.tscn census."""
from collections import Counter, defaultdict
import json
from pathlib import Path
import re

ROOT = Path(__file__).resolve().parents[2]
LOG = ROOT / ".smoke_logs"
DATA = ROOT / "data/gravelight"


def read(path):
    return json.loads(path.read_text(encoding="utf-8"))


def model(row):
    return row["script"], tuple(sorted(row["files"]))


def stem(row):
    return Path(row["script"]).stem


def xyz(coords):
    return ", ".join(f"{value:.3f}".rstrip("0").rstrip(".") for value in coords)


def code(item):
    return "`" + str(item).removeprefix("res://") + "`" if item else "—"


def table(lines, *head):
    lines.extend(["", "| " + " | ".join(head) + " |", "|" + "---|" * len(head)])


def entry(lines, *cols):
    lines.append("| " + " | ".join(str(c).replace("|", "\\|") for c in cols) + " |")


def hooks(src):
    text = (ROOT / src.removeprefix("res://")).read_text(encoding="utf-8")
    methods = re.findall(r"^\s*func (\w+)\(", text, flags=re.M)
    names = [m for m in methods if re.search(
        r"anim|spin|bob|tick|process|tween|swing|pulse|glow|open|close|raise|lower|idle|pose|"
        r"flash|flicker|refresh|dispense|light|show_|hide_|play_|rotate|_move|_lift", m)]
    return ", ".join(map(code, dict.fromkeys(names))) or "No named motion hook"


def triggered(lines, extra):
    people = read(DATA / "people_extra.json")["people"]
    cases = defaultdict(list)
    for who, person in people.items():
        favour = person.get("favour", {})
        if "item_at" not in favour:
            continue
        key = "favour_" + favour["item"]
        if key not in extra["models"]:
            key = "favour_lamp"
        cases[key].append(f"{', '.join(person['maps'])} {who} ({favour['item']}) at {xyz(favour['item_at'])}")
    airship = read(DATA / "bosses/totenvogel.json")
    stations = airship["stations"]
    levers = read(DATA / "bosses/map02.json")["bosses"]["the_slender"]["lights"]["levers"]
    where = {
        "boat_key": ("world/map02/boat_key", "map02, Kielholer outcome"),
        "trial_offer": ("world/map04/trial_offer", "Account Manager drop"),
        "pauls_last_round": ("world/pauls_last_round", "map01, Paul reward"),
        "squad_pouch": ("world/squad_pouch", "At a fallen relief squad member"),
        "watch_room": ("world/watch_room", "Watch room local (−2.4, 1, −4.1), (2.6, 1, 0), (2.4, 1, −4.1)"),
        "slender_encounter": ("enemies/homage/slender_encounter",
                              "map02 fuse boxes " + " / ".join(xyz(x["at"]) for x in levers)),
        "totenvogel_gondola": ("enemies/totenvogel/totenvogel_gondola",
                              "map00 hatch, ship local " + xyz(airship["boarding"]["hatch"])),
        "totenvogel_station": ("enemies/totenvogel/totenvogel_station",
                               "map00 X, Z " + xyz(stations["flak_gun"]["pos"])),
        "totenvogel_light": ("enemies/totenvogel/totenvogel_station",
                             "map00 X, Z " + " / ".join(xyz(x["pos"]) for x in stations["searchlights"])),
    }
    lines.extend(["", "## Event and profile variants", "",
        "These are separate measurements of `build_greybox()` on isolated builders. "
        "They can overlap the map census. Do not add these costs to the startup counts. "
        "For favour items the script's default geometry is the lamp. Conditions, "
        "spawn transforms and random drops can vary with the session."])
    table(lines, "Variant", "Script below `gravelight/`", "Where or when", "Triangles", "Materials", "Surfaces", "Bones", "Clips")
    for key, row in extra["models"].items():
        src, location = where.get(key, ("world/extra_person", " / ".join(cases[key])))
        assert location and (ROOT / "gravelight" / (src + ".gd")).exists(), src
        entry(lines, code(key), code(src + ".gd"), location, row["tris"], row["materials"], row["surfaces"],
              row["bones"], ", ".join(row["clips"]) or "—")
    lines.extend(["", "Additional inherited and owner visuals in `gravelight/world/`", "",
        "- `fallen_crate.gd` and `squad_crate.gd` use `ammo_box.gd` at drop sites. "
        "The base `assets/ours/world/ammo_crate/model.glb` assembly has 7,984 triangles and 15 materials.",
        "- `weapon_parcel.gd` calls `WeaponModels.build(weapon_id)` at the drop site. "
        "See [world item assemblies](ITEMS.md) for each possible payload.",
        "- `companion_talk.gd` and `sherman/sherman_tank.gd` interaction triggers use their owners. "
        "The triggers have no independent model, skeleton or clips. "
        "`map02/holdout_station.gd` supplies shared behavior for the pump and diesel entries."])


def render():
    maps = read(LOG / "world_inventory.json")
    extra = read(LOG / "world_supplement.json")
    assert set(maps) == {"map00", "map01", "map02", "map04a", "map04b", "map04c", "map04d"}
    rows = [row for scene in maps.values() for row in scene["items"]]
    for row in rows:
        if not row["script"] and row["path"].startswith("Horses/"):
            row["script"] = "res://gravelight/world/horse/horse.gd"
        assert row["script"] and not row["clips"], row
    ids = {pair: f"M{i:03}" for i, pair in enumerate(sorted(set(map(model, rows))), 1)}
    totals = Counter(map(stem, rows))
    lines = [
        "# Phase 0 · Claude Zombies world interactions", "",
        f"The seven campaign scenes contain **{len(rows) - totals['perk_spot']} interaction nodes**, "
        f"including **{totals['wall_buy']} wall buys** and **{totals['perk_machine']} perk machines**. "
        f"The index also lists **{totals['perk_spot']} perk placement anchors**. "
        "Some interactions are initially hidden, disabled or mutually exclusive.",
        "",
        "The inventory uses the map list in `tools/tests/test_interactable_facing.gd`. "
        "It excludes developer test rooms. Each map ran for two process frames with no bots or automatic rounds, "
        "a QA profile, perk seed 1944 and an exfil point outside campaign mode. "
        "The selected perk at a shuffled anchor can change in another run.",
        "",
        "To reproduce on the imported Phase 0 checkout, create `.smoke_logs` and run these from the project root.",
        "", "```text",
        "godot --headless --audio-driver Dummy --path . res://tools/audit/world_inventory.tscn",
        "python -I tools/audit/world_report.py", "```", "",
        "Triangles use the full-resolution index or vertex arrays of all mesh descendants, including hidden geometry "
        "and all MultiMesh copies. Nested interactions have separate rows. Surfaces count slots before instancing. "
        "Materials count distinct effective resources per row, including the default if used. "
        "These are assembled asset costs. They exclude labels, particles, sprites, decals, lights and collision shapes. "
        "Zero means no owned mesh, often because a parent provides the surrounding prop or vehicle. "
        "Rows can include merged geometry whose GLB path is lost at runtime. Use the script for those builders.",
        "", "The measured assemblies have no AnimationPlayer clips. Motion and prompt changes are scripted. "
        "Inn survivors and the trapped pilot use the 19-bone runtime rig. Other measured interactions have no skeleton. "
        "See [actors](ACTORS.md) for their host models and [items](ITEMS.md) for held and dropped assets.",
    ]
    table(lines, "Scene", "Interactions", "Wall buys", "Machines", "Anchors")
    for scene in maps.values():
        counts = Counter(map(stem, scene["items"]))
        entry(lines, scene["title"], len(scene["items"]) - counts["perk_spot"], counts["wall_buy"],
              counts["perk_machine"], counts["perk_spot"])
    lines.extend(["", "## Perk cabinets", "",
        "The model code identifies the source in the index below. `gravelight/world/perk_machine.gd` "
        "selects `_build_cabinet` or `_build_procedural`. Costs include the assembled machine. "
        "Power and dispensing visuals share the interaction script."])
    motion = dict(barrel="Mascot and steam", cabinet="Turning dome bottle", crate="Paws and sign",
                  twin="Alternating arms", teardrop="Treadmill and rollers", periscope="Tracking head",
                  wagon="Swinging sign", safe="Turning wheel", coil="Coil arcs", glider="`_tick_glider`",
                  bandit="`_tick_bandit`", register="`_tick_register`")
    table(lines, "Name", "ID", "Shape", "Model", "Triangles", "Materials", "Scripted detail")
    for key, spec in read(DATA / "perks.json")["perks"].items():
        row = next(r for r in rows if stem(r) == "perk_machine" and r["id"] == key)
        entry(lines, spec["name"], code(key), spec["shape"], ids[model(row)], row["tris"], row["materials"],
              motion.get(spec["shape"], "Shared machine states"))
    lines.extend(["", "## Facing survey", "",
        "The Fernflug tool samples the saved geometry before map setup. Each row here is a review flag. "
        "An uncertain approach or a failed reachability sample alone does not establish a placement defect."])
    verdicts = Counter(r[0] for scene in maps.values() for r in scene["facing"].values())
    deep = Counter(r[0] for r in extra["facing"].values())
    for title, counts in [("Saved survey results by map and node name", verdicts),
                          ("Crossroads runtime checks after setup", deep)]:
        lines.extend(["", f"{title} ({counts.total()}) — " + ", ".join(f"{n} {k}" for k, n in sorted(counts.items())) + "."])
    lines.extend(["", "The table omits OK and layout-only rows. The runtime checks apply "
                  "`gravelight/tools_src/interactable_facing.gd` via `check_one` to The Deep, runtime wall buys "
                  "and other prompts at Y ≤ −8 m, using the live interaction volume. "
                  "Append `-- --dynamic` to the Godot command to refresh only `.smoke_logs/world_supplement.json`."])
    table(lines, "Scene", "Node", "Flag", "Existing test note")
    for key, scene in maps.items():
        for name, (verdict, _, _, known, path) in scene["facing"].items():
            if verdict not in ("OK", "LAYOUT"):
                entry(lines, key, code(path or name), verdict, "See `RUNNER.KNOWN`" if known else "—")
    for path, result in extra["facing"].items():
        if result[0] != "OK":
            entry(lines, "map00 runtime", code(path), result[0], "—")
    triggered(lines, extra)
    lines.extend(["", "## Model and script index", "",
        "Model codes identify a script and the GLB resources still attached to its descendants. "
        "A single builder can produce different shapes. See the individual rows for measured costs. "
        "Method names are a source lookup for motion and state changes. Some update prompts only."])
    table(lines, "Model", "Builder", "Attached GLBs", "Script hooks")
    seen = {}
    for (src, files), tag in ids.items():
        if src not in seen:
            seen[src] = (tag, hooks(src))
        first, methods = seen[src]
        entry(lines, tag, code(src), " · ".join(map(code, files)) or "—", methods if first == tag else "See " + first)
    lines.extend(["", "## Placements", "",
        "Paths are relative to the map root. World positions are X, Y, Z in metres rounded to the nearest millimetre. "
        "Yaw is the node's Y Euler angle in degrees. A wall buy includes the mounted display, backing and any owned "
        "chalk geometry. Use the model index above to resolve the source for every row."])
    groups = ["wall_buy", "perk_machine", "perk_spot"]
    for key, scene in maps.items():
        lines.extend(["", "### " + scene["title"], "", code(scene["scene"])])
        for group, title in zip(groups + ["other"], ["Wall buys", "Machines", "Perk anchors", "Other interactions"]):
            subset = [r for r in scene["items"] if (stem(r) if stem(r) in groups else "other") == group]
            if not subset:
                continue
            lines.extend(["", f"#### {key} · {title} ({len(subset)})"])
            table(lines, "Node", "Game ID", "Position", "Yaw", "Model", "Triangles", "Materials", "Surfaces", "Bones")
            for row in sorted(subset, key=lambda r: r["path"]):
                entry(lines, code(row["path"]), code(row["id"]), xyz(row["pos"]), xyz([row["yaw"]]),
                      ids[model(row)], row["tris"], row["materials"], row["surfaces"], row["bones"])
    output = ROOT / "docs/audit/INTERACTABLES.md"
    output.parent.mkdir(parents=True, exist_ok=True)
    output.write_text("\n".join(lines) + "\n", encoding="utf-8", newline="\n")
    print(f"{output} ({len(rows)} rows, {len(ids)} model sources)")


if __name__ == "__main__":
    render()
