"""Rebuild the Phase 0 visual item and wall-buy inventory with the imported game.

Run from the project root with python -I tools/audit/items.py <path-to-Godot>.
"""
import json
from pathlib import Path
import re
import subprocess
import sys

ROOT = Path(__file__).resolve().parents[2]
DATA = ROOT / "data/gravelight"
SCRATCH = ROOT / ".smoke_logs"


def read(path):
    return json.loads(path.read_text(encoding="utf-8-sig"))


def wall_instances():
    """Match the attached script. Node names and generated scene suffixes vary."""
    code = (ROOT / "gravelight/world/wall_buy.gd").read_text(encoding="utf8")
    default = re.search(r'@export var weapon_id: StringName = &"([^"]+)"', code)[1]
    for path in sorted((ROOT / "gravelight/maps").glob("*/*.tscn")):
        scene = path.read_text(encoding="utf8")
        resource = re.search(r'path="res://gravelight/world/wall_buy.gd" id="([^"]+)"', scene)
        if resource:
            for node in scene.split('[node name="')[1:]:
                if f'script = ExtResource("{resource[1]}")' not in node:
                    continue
                name = node.split('"', 1)[0]
                item = re.search(r'^weapon_id = &?"([^"]+)"', node, re.M)
                yield path.relative_to(ROOT).as_posix(), name, item[1] if item else default
        dynamic = DATA / (path.stem + ".json")
        if dynamic.exists():
            for row in read(dynamic).get("wall_buy_spawns", []):
                yield dynamic.relative_to(ROOT).as_posix(), row["name"], row["weapon"]


def configuration(walls):
    table = read(DATA / "weapons.json")
    primary = {k: v["upgraded"] for k, v in table["weapons"].items()}
    assert set(primary.values()) == set(table["upgraded"])
    return {
        "primary": primary,
        "extra": sorted(k for group in ("melee", "lethal", "tactical") for k in table[group]),
        "wall": sorted({k for _, _, k in walls}),
        "arms": ["dutch", "peg", "deacon", "wren"],
    }


def probe(exe, cfg):
    SCRATCH.mkdir(exist_ok=True)
    (SCRATCH / "items_input.json").write_text(json.dumps(cfg), encoding="utf8")
    dest = SCRATCH / "items_result.json"
    output = SCRATCH / "items_audit.log"
    with output.open("w", encoding="utf8") as log:
        code = subprocess.call([exe, "--headless", "--audio-driver", "Dummy", "--path", ".",
                                "--quit-after", "12", "res://tools/audit/items.tscn"],
                               cwd=ROOT, stdout=log, stderr=subprocess.STDOUT)
    log = output.read_text(encoding="utf8", errors="replace")
    if code or "Item audit measured" not in log or "ERROR:" in log:
        raise SystemExit(f"Inspect {output} for audit errors")
    return read(dest)

def report(cfg, walls, results):
    models = read(DATA / "weapons/models.json")
    rows = cfg["primary"]
    assert set(rows) == set(models["weapons"])
    for key in rows:
        expected = models["weapons"][key].get("glb") or ""
        assert results[key]["glb"] == expected, key
        assert results[key]["motion"] == results[rows[key]]["motion"], key
    assert all(v["mat"] > 0 and v["tri"] > 0 for v in results.values())
    assert all(v["bones"] == v["clips"] == 0 for v in results.values())
    source_count = sum(bool(results[k]["glb"]) for k in rows)
    campaign = [p for p in walls if "/test_" not in p[0]]

    def cost(key):
        v = results[key]
        return f'{v["tri"]:,} / {v["mat"]} / {v["surfaces"]}'

    def fmt(key):
        return "`" + key.removeprefix("res://") + "`"

    def source(key):
        return fmt(results[key]["glb"] or f"WeaponModels._w_{key}()")

    lines = [
        "# Phase 0 · First-person and world item render assets",
        "",
        f"The game builds {len(rows)} base and {len(rows)} upgraded item assemblies. "
        f"{source_count} IDs use GLBs and {len(rows)-source_count} use procedural geometry by default. "
        f"The wall inventory contains {len(campaign)} campaign placements and {len(walls)-len(campaign)} "
        f"test placements across {len(cfg['wall'])} different item IDs.",
        "",
        "This inventory measures the game before the immersion pass. Run "
        "`python -I tools/audit/items.py <path-to-Godot>` from the Phase 0 revision after importing in Godot 4.7.2. "
        "The headless probe builds each asset without entering gameplay. Counts use the standard look and "
        "default outfits, with greybox overrides disabled. Optional cosmetics and accessory combinations vary by profile.",
        "",
        "**Read every cost as triangles / distinct materials / mesh surfaces.** The probe counts each mesh instance "
        "at full detail, including hidden parts, and multiplies MultiMesh geometry by instance count. It uses "
        "index counts or unindexed vertex counts and accounts for triangle strips. Materials are distinct active "
        "resource identities, including overrides and overlays. A shared material counts once per assembly. "
        "Surfaces count slots before visibility, batching, shadows or extra passes. Labels, particles, lights and "
        "collision shapes are excluded. These counts measure model complexity independently of per-frame draw calls.",
        "",
        "## Held models",
        "",
        "Each row covers both the first-person model in `gravelight/weapons/weapon_holder.gd` and the corresponding "
        "third-person model in `gravelight/player/remote_body.gd`. They share `WeaponModels.build` in "
        "`gravelight/weapons/weapon_models.gd`, which selects an imported scene through "
        "`gravelight/weapons/weapon_glb.gd` or a procedural builder. The crate reel, parcel, workbench and "
        "Crucible presentation reuse these render trees. Upgraded forms select the same source with the "
        "upgrade flag. The two measured costs account for any change to their geometry or materials.",
        "",
        "The item nodes have zero embedded skeleton bones and zero AnimationPlayer clips. The holder drives "
        "a rigid Node3D hierarchy, arm IK, procedural transitions, movement, firing and the reload animation "
        "family in the final column. The third-person carrier supplies its own poses. "
        "`gravelight/weapons/wonder_look.gd` also drives the special material and part effects. "
        "The asset registry is `data/gravelight/weapons/models.json`. See decisions T-089, T-090 and T-248.",
        "",
        "| Base ID | Upgraded ID | Source file or builder | Base cost | Upgraded cost | Animation family |",
        "|---|---|---|---:|---:|---|",
    ]
    for key, up in rows.items():
        lines.append(f"| {fmt(key)} | {fmt(up)} | {source(key)} | {cost(key)} | {cost(up)} | {fmt(results[key]['motion'])} |")
    lines.extend([
        "",
        "## Other item and viewmodel assemblies",
        "",
        "The same zero-bone, zero-clip result applies here. Each arm entry is one complete pair with medium hand "
        "shapes, two cuffs and four sleeve segments. `gravelight/weapons/arms.gd` chooses the survivor library "
        "or falls back to Dutch. The watch is measured separately. The emplacement includes the ring, mount, "
        "lamp, tarp and effect meshes before crew spawn, using seed 1. The pooled flight effect is one body.",
        "",
        "| ID | Source file or builder | Cost | Animation controller |",
        "|---|---|---:|---|",
    ])
    entries = [(f"arms_{k}", f"assets/ours/arms/{k}.glb", "Holder arm IK and hand-shape swaps") for k in cfg["arms"]]
    entries.append(("watch", "gravelight/weapons/wristwatch.gd", "Clock and round counter"))
    for k in cfg["extra"]:
        if k == "coal_shovel":
            entries.append((k, "gravelight/player/remote_body.gd → build_shovel", "Companion pose"))
        elif k == "gramophone":
            entries.append((k, "WeaponModels._w_gramophone()", "Procedural prop builder"))
        else:
            entries.append((k, f"WeaponModels._w_{k}()", "Holder throw" if k == "frag" else "KnifeAnim"))
    entries.extend([
        ("gramophone_world", models["extras"]["gramophone"]["glb"], "Gramophone prop motion"),
        ("frag_world", "gravelight/weapons/grenade.gd", "Rigid-body transform"),
        ("projectile_rocket", "gravelight/weapons/projectile.gd", "Scripted motion"),
        ("projectile_bolt", "gravelight/weapons/projectile.gd", "Scripted motion"),
        ("jet_body", "gravelight/world/jet/jet_missiles.gd", "MultiMesh transforms"),
        ("flak_world", "gravelight/world/flak_line/flak_emplacement_model.gd", "Procedural mount and effects"),
    ])
    for key, path, animation in entries:
        lines.append(f"| {fmt(key)} | {fmt(path)} | {cost(key)} | {animation} |")
    lines.extend([
        "",
        "## Wall-buy render assemblies",
        "",
        "Each board uses `gravelight/world/wall_buy.gd → build_greybox` with the imported "
        "`assets/ours/world/wall_mount/model.glb` board, the chalk silhouette, a mounted copy from the "
        "source above, a dust overlay and mounting hardware. The display uses static nodes with no rig or clips. "
        "The table counts each placement separately. It reads saved script references, resolves the default "
        "ID for scenes with an omitted exported value, and adds `wall_buy_spawns` once. The generator input "
        "arrays named `wall_buys` already appear in saved scenes.",
    ])
    last = None
    for path, name, key in walls:
        if path != last:
            lines.extend(["", f"### {fmt(path)}", "", "| Node | ID | Board assembly cost |", "|---|---|---:|"])
            last = path
        lines.append(f"| {fmt(name)} | {fmt(key)} | {cost('wall_' + key)} |")
    return "\n".join(lines) + "\n"


if __name__ == "__main__":
    placements = list(wall_instances())
    config = configuration(placements)
    capture = probe(sys.argv[1], config)
    doc = ROOT / "docs/audit/ITEMS.md"
    doc.parent.mkdir(exist_ok=True)
    doc.write_text(report(config, placements, capture), encoding="utf8", newline="\n")
    print(f"Measured {len(capture)} assemblies and indexed {len(placements)} wall-buys")
