"""Rebuild docs/audit/ACTORS.md from the Phase 0 game and imported GLBs.

First run tools/audit/actors.tscn headlessly at the audited revision.
Run this script from any folder with python -I tools/audit/actors.py.
"""
from pathlib import Path
import json
import struct

ROOT = Path(__file__).resolve().parents[2]
CHARS = ROOT / "assets/ours/characters"
RESULT = ROOT / "docs/audit/ACTORS.md"


def read(path):
    return json.loads(path.read_text(encoding="utf8"))


def data(name):
    return read(ROOT / f"data/gravelight/{name}.json")


def glb(path):
    body = path.read_bytes()
    assert body[:4] == b"glTF", f"Fetch the LFS asset {path}"
    size = struct.unpack_from("<I", body, 12)[0]
    doc = json.loads(body[20:20+size])
    parts = [part for node in doc["nodes"] if "mesh" in node
             for part in doc["meshes"][node["mesh"]]["primitives"]]
    assert all(p.get("mode", 4) == 4 for p in parts)
    tri = sum(doc["accessors"][p["indices"]]["count"] // 3 for p in parts)
    mats = len({p.get("material") for p in parts})
    bones = len(doc.get("skins", [{}])[0].get("joints", []))
    return tri, mats, bones, len(doc.get("animations", []))


def costs(row):
    return f'{row["tri"]:,} / {row["mat"]}'


def glcost(path):
    tri, mats, _, _ = glb(ROOT / path)
    return f"{tri:,} / {mats}"


def lods(row):
    return "/".join(map(str, row["lods"])) or "—"


def table(head, rows):
    lines = [head, ["---"] * len(head), *rows]
    assert all(len(line) == len(head) for line in lines)
    return "\n".join("| " + " | ".join(map(str, line)) + " |" for line in lines)


def human_path(key):
    return f"`people/char_person_{key}.glb`"


def base_path(stem, living=False):
    kind = "human" if living else "zombie"
    return f"`{kind}_base/char_{kind}_base_{stem}.glb`"


def kit_row(kit, stem, living=False):
    alias = "sailor" if kit in ("drowned", "drowned_diver") else kit
    return measured[("living/" if living else "") + stem + "/" + alias]


def stems(v):
    fem = v.get("female", 0)
    return [sex + "_" + build for sex, ok in (("m", fem < 1), ("f", fem > 0)) if ok
            for build in v["builds"]]


def body_summary(kit, options=None, living=False):
    choices = options or kits[kit]
    return ", ".join(f'{s} {kit_row(kit, s, living)["tri"]:,}' for s in stems(choices))


measured = read(ROOT / ".smoke_logs/actors_audit.json")
people = data("art/people")["people"]
sheets = read(ROOT / "tools_src/blender/characters/cast/designs.json")["sheets"]
kits = {k: v for k, v in data("anim")["kits"].items() if isinstance(v, dict)}
zombies = data("enemies")["enemies"]
squads = data("squads")["kits"]
actors = read(ROOT / "tools_src/blender/characters/rig.json")["bones"]
assert measured["bones"] == [bone["name"] for bone in actors]
mco = [name for name in measured["clips"] if name.startswith("mco_")]
text = ["""# Character and creature inventory · Phase 0

Baseline revision `e9dc80cfd`, 14 December 2026. The live actors and the separate gallery share a skeleton but use different meshes and different material, expression and damage paths. The rest of this page records that revision, even after integration.

**How to read the counts.** Paired figures give triangles at highest detail / distinct materials on the base body. Rows labeled with a kit use the post-merge mesh built by the game. Optional gear, temporary effects, additional boss costumes, decals, held items and VFX have separate costs. The numbers here describe the mesh, not the rendered frame. Paths beginning with `people/`, `zombie_base/`, `human_base/`, `cast/` or `winder/` resolve under `assets/ours/characters/`. Individual animation sets use the following conventions.

- **P** — `PersonRig` drives the shared 19-bone ZombieRig with a face driver and six expression shapes. `RemoteBody` supplies third-person movement, pitch, reload, sprint, crouch, downed, purchases, drink, repair, revive and survivor fidgets. `PatronBody` supplies social, seated, fear, fleeing and talking poses. A companion can transition between these paths. Jakub is always living.
- **S** — `SoldierBody` uses the living base on the same rig, driven by the remote puppet and faction outfit data.
- **C** — `CinemaPerson` uses the same rig and timeline-driven gestures, walking, kneeling and head movement. See `gravelight/world/cinema_sets/`.
- **Z** — `ZombieClips` and the state machine under `gravelight/enemies/zombie*.gd` drive ZombieRig. **B** adds boss-specific poses and bone attachments. A fallen named actor can use the risen version of P with Z motion where permitted by the story.
- **G** — gallery-only human clips `stand`, `walk` and `look_around`. Gallery zombies and bosses can use Z, including the installed recordings.

The shared bone order is """ + ", ".join(f"`{n}`" for n in measured["bones"]) + f""". The baseline loaded {len(measured['clips'])} clips, including {len(mco)} recorded conversions. Z uses authored locomotion by default, with recorded locomotion available through `--recorded-zombies`. Selected actions and turns have separate recorded aliases.

## Named people and actors sharing bodies

The 25 source models use `PeopleBodies.mesh()`. Its skin and clothing surfaces have different screen-space simplifications. The last column lists the number of additional index sets for skin / clothing, reported by the runtime merge before the mesh is instanced."""]
rows = []
for key, person in people.items():
    row = measured[key]
    record = glb(CHARS / f"people/char_person_{key}.glb")
    assert record[2] == 19 and row["mat"] == 2
    group = person["group"]
    rows.append([key, person["name"], group, human_path(key), costs(row),
                 "P + B" if group == "cousin" else "P", lods(row)])
text.append(table(["ID", "Name", "Role", "Live model", "Tris / mats", "Motion", "LODs"], rows))
rows = []
for game_map in ("map00", "map01", "map02"):
    for entry in data(game_map + "_survivors")["survivors"]:
        key = entry.get("person", entry["id"])
        rows.append([game_map, entry["id"], entry["name"], human_path(key), costs(measured[key]), "P"])
for code, entry in data("people_extra")["people"].items():
    for i, body in enumerate(entry["bodies"]):
        key = body["person"]
        actor = ["miners", "miner_b", "miner_c"][i] if code == "miners" else code
        rows.append(["extra", actor, entry["name"], human_path(key), costs(measured[key]), "P"])
text += ["Distinct NPC identities can point to the same source body. The inn's Agnes Pohl and the wireless operator Obergefreiter Pohl have different IDs. The extra named `pohl` uses the latter. Companion IDs from `companions.json` are " +
         ", ".join(data("companions")["companions"]) + ".",
         table(["Source", "ID", "Name", "Live model", "Tris / mats", "Motion"], rows)]

text += ["""## Modular bodies

Each row names one source file carrying the body, hair, face parts and several exclusive outfits. The GLB total would overcount invisible kits. The next tables use actual visible body triangles for each build. Every merged kit has two materials and 19 joints. The zombie shader applies infection, wardrobe slots and damage. The living shader uses the human skin texture set. Godot generates LOD index sets per surface at merge time. The source Body_LOD1 and Body_LOD2 are tool references at 50% and 25%, with design distances of 15 m and 35 m. The runtime picks the generated levels by screen coverage.""",
    table(["Build key", "Z / B source", "S / C source"],
          [[stem, base_path(stem), base_path(stem, True)]
           for stem in ("m_thin", "m_medium", "m_heavy", "f_thin", "f_medium", "f_heavy")])]
rows = []
for kit, opts in kits.items():
    geo = "sailor" if kit in ("drowned", "drowned_diver") else kit
    gear = list(opts.get("gear", {})) + list(opts.get("gear_one_of", {}))
    rows.append([kit, "Kit_" + geo, body_summary(kit), ", ".join(gear) or "—", "Z"])
text.append(table(["Zombie kit", "GLB part", "Allowed rolls and triangles", "Optional gear", "Motion"], rows))
text.append("The two drowned variants reuse the sailor geometry in the drowned palette. Each map draws ordinary Gänger outfits from `enemies.json`. The Returned can override a draw according to the map rules.")
rows = [["Default", ", ".join(zombies["ganger"]["variants"])]]
rows += [[k, ", ".join(v)] for k, v in zombies["ganger"]["variants_by_map"].items() if isinstance(v, dict)]
text.append(table(["Map", "Ordinary horde kits"], rows))
rows = []
for squad, opts in squads.items():
    for kit in opts["bases"]:
        live = squad != "airship_crew"
        rows.append([squad, kit, "human_base" if live else "zombie_base",
                     body_summary(kit, opts, live), "S" if live else "Z"])
text += ["""### Relief and airship crews

The columns above map the build key to the exact source file. `SoldierKits` reuses a faction palette and additional headgear on top of this geometry. Airship crew arrive risen.""",
         table(["Kit ID", "Base kit", "Folder", "Build and triangles", "Motion"], rows)]

text.append("### Cinema-only bodies")
rows = []
for key, opts in data("cutscenes_lazarus")["cast"].items():
    if not isinstance(opts, dict):
        continue
    stem = ("f_" if opts.get("female") else "m_") + opts.get("build", "medium")
    gear = ([opts["headgear"]] if opts.get("headgear") else []) + opts.get("extras", [])
    rows.append([key, base_path(stem, True), opts["base"], costs(kit_row(opts["base"], stem, True)),
                 ", ".join(gear) or "—", "C"])
text += ["These are the looks defined in `cutscenes_lazarus.json`. Stage aliases and reappearances use the same body. A cinema risen soldier uses the medium male soldier in the zombie table.",
         table(["Role", "Source", "Kit", "Tris / mats", "Extras", "Motion"], rows)]

text.append("""## Special forms, bosses and creatures

Gänger, Glasshide, burning and jump-pack overlays inherit the spawned body. Their base cost varies by map and build as shown above. The kit column records the designated kit in `enemies.json` where supplied. Explicit spawn overrides can select a different body. The shield cell hides its humanoid host. The Foreman bypasses the standard Zombie body builder entirely.""")
extra = measured["extras"]
rows = []
for enemy, cfg in zombies.items():
    kit = cfg.get("kit", {"bellringer":"bellringer", "screamer":"nurse"}.get(enemy))
    if kit:
        rows.append([enemy, "zombie_base • " + kit, body_summary(kit), 2, "B" if enemy=="screamer" else "Z"])
    elif enemy in ("shield_cell", "foreman"):
        x = extra["cell" if enemy == "shield_cell" else "foreman"]
        rows.append([enemy, "`enemies/map04/shield_cell.gd`" if enemy=="shield_cell" else "`enemies/foreman.gd`",
                     x["tri"], x["mat"], "chest orb, orbit" if enemy=="shield_cell" else "node pivots, scripted walk and actions"])
    else:
        rows.append([enemy, "zombie_base • map kit", "see kit rolls", 2, "Z"])
rows += [["fire_zombie", "pooled Gänger + `enemies/fire_zombie.gd`", "see kit rolls", 2, "Z"]]
text.append(table(["Form", "Body source", "Base triangles", "Mats", "Motion"], rows))

boss = {
    "der_koloss": ("soldier", "m_heavy"), "paul": ("soldier","m_heavy"),
    "the_slender": ("dockworker","m_thin"), "der_kielholer": ("drowned_diver",None),
    "kranfuehrer": ("technician","m_medium"), "bordwart": ("technician","m_thin"),
    "account_manager": ("villager","f_thin"), "testpilot": ("soldier","m_medium"),
    "totenross_fuhrmann": ("villager","m_medium")}
rows = []
for name in ("cousins","koloss","map01","map02","map03","map04","horse"):
    for cfg in data("bosses/"+name)["bosses"].values():
        key = cfg["boss_id"]
        if key == "totenross":
            continue
        if key.startswith("cousin_"):
            rows.append([name,key,human_path(key),costs(measured[key]),"P + B"])
            continue
        kit, stem = boss[key]
        source = base_path(stem) + " • " + kit if stem else "zombie_base • " + kit
        cost = costs(kit_row(kit,stem)) if stem else body_summary(kit) + " / 2"
        rows.append([name,key,source,cost,"B" if key != "totenross_fuhrmann" else "rider on HorseRig, B on foot"])
text += ["The Map 03 Slender record is a placeholder referring to the same actor as Map 02. The horse boss has a rider in its second form. The following figures cover the body under each costume.",
         table(["Boss table", "ID", "Source", "Tris / mats", "Motion"], rows)]
path = "assets/ours/world/nachtmahr/model.glb"
text.append(table(["Creature", "Path", "Tris / mats", "Skeleton and motion"], [
    [("Noriker" if key=="noriker" else "Totenross"), "`gravelight/world/horse/horse_mesh.gd`", costs(measured[key]),
     str(measured[key]["bones"]) + " HorseRig joints, HorseGait stand, walk, trot, gallop and scripted reactions"]
    for key in ("noriker","dead")] + [["Nachtmahr and Snatcher", f"`{path}`", glcost(path),
     "Rigid node pivots, scripted wing, dive, carry and banking motion"]]))
text.append("### Additional meshes")
path = "assets/ours/world/jetpack/model.glb"
text.append(table(["Attachment", "Tris / mats", "Source"], [
    [name, costs(extra[name]), "`gravelight/enemies/zombie.gd`"]
    for name in ("glass","glass_arm","lantern","suit","visor_crack")] + [
    ["jetpack", glcost(path), f"`{path}`"]]))
text.append("The suit entry includes the normally hidden visor crack. The separate back pack adds one box. Counts below come from `ZombieBody.zombie_gear_mesh` for both sexes.")
text.append(table(["Gear", "Attachment", "Male tris / mats", "Female tris / mats"],
                  [[key,row[0],costs(row[1]),costs(row[2])] for key,row in measured["gear"].items()]))

text.append("""## Gallery upgrades audited at af5960fc6

The gallery commit added one Winder operator plus 88 fitted bodies. All 89 GLBs have one material, one skinned mesh, one embedded base-colour atlas, 19 joints, no embedded animation and no expression morphs. The Winder has no previous dedicated game spawn. The creature entries reuse the three rigs above. The gallery index below is separate from the live model assignments.

### Rebuild recipe

1. Use the project's original reference files in `tools_src/blender/characters/winder/` and `cast/refs/`. The Winder uses front, back, side and two face views. The cast uses 22 four-person A-pose and portrait sheets plus 11 rear sheets. The prompt record is in `cast/designs.json` and facial and garment landmarks in `cast/fits.json`.
2. Run the Blender 5.1 scripts `winder/build.py` and `cast/build_cast.py`. Their source mesh is a set of closed quad-ring lofts around `rig.json` with end caps and separate fingers. The cast fits row spans, garment and head profiles to the references. Cleanup recalculates normals, checks all edges are manifold, rejects tiny faces at or below 1e-10 m² and checks nonnegative normalized weights, up to four influences. The triangle ceilings are 11,000 for the Winder and 11,500 for the fitted cast.
3. Open a rear seam per strip. Place cap triangles inside the UV margins. Blend the reference projections, bake a Cycles emission pass into a padded UV atlas and remove the temporary UV channels. The Winder uses 2,048² with seven pixels of padding and the cast 1,024² with three pixels. One opaque Principled material uses the packed colour image, roughness 0.74, no separate normal or ORM maps. The `.blend` retains editing bone directions.
4. Export glTF binary in metres facing −Z with arms down. Align the export bone axes to identity rest rotations. In Godot, remap named binds to ZombieRig indices. Live action recordings come from the existing local MoCap Online Zombie Starter 2.7 conversion. `tools/blender/zombie_anim_batch.py` retargets onto these rests at 30 fps. Preserve the root track, gait speeds, contacts and event timing from `data/gravelight/zombie_mocap.json`. No animation data needs duplicating in character GLBs.
5. Godot imports the gallery files as PackedScene with unit scale, tangents, generated LODs, shadow meshes, light baking 0, named skins, animation import disabled and embedded image handling 3. These automatic screen-space LODs have no explicit far impostor at baseline. The art bible calls for 50% at 15 m and 25% at 35 m on the horde, with the first hero reduction at 20 m. Assess LODs on the final assembled mesh.

### Fitted models""")
rows = []
keys = ["winder"] + [key for entries in sheets.values() for key,_ in entries]
for i,key in enumerate(keys):
    rel = "winder/char_zombie_winder.glb" if i==0 else "cast/char_"+key+".glb"
    path = CHARS / rel
    tri, mats, bones, clips = glb(path)
    assert mats == 1 and bones == 19 and clips == 0
    cfg = path.with_suffix(".glb.import").read_text(encoding="utf8")
    for flag in ("meshes/generate_lods=true","meshes/create_shadow_meshes=true","meshes/light_baking=0",
                 "skins/use_named_skins=true","animation/import=false","gltf/embedded_image_handling=3"):
        assert flag in cfg, (path,flag)
    rows.append([key,f"`{rel}`",f"{tri:,} / {mats}", "2,048²" if not i else "1,024²", "G" if 1<=i<=48 else "Z"])
assert len(set(keys)) == len(keys) == 89
text.append(table(["Preview ID", "Source", "Tris / mats", "Atlas", "Motion"], rows))
text += ["## Measured clip inventory", "Project clips — " + ", ".join(x for x in measured["clips"] if x not in mco),
         "MoCap Online — " + ", ".join(mco), """## Reproduce

At the Phase 0 revision with Git LFS assets and Godot imports present, run from the repository root.

```sh
godot --headless --audio-driver Dummy --path . res://tools/audit/actors.tscn
python -I tools/audit/actors.py
```

The scene reads live generated meshes and the animation library into `.smoke_logs/actors_audit.json`. The report generator combines those measurements with the binary glTF accessors, source assignments and import settings. Runtime base meshes and fixed attachments are measured separately to avoid counting the entire wardrobe as one draw."""]
RESULT.parent.mkdir(exist_ok=True,parents=True)
RESULT.write_text("\n\n".join(text)+"\n", encoding="utf8")
print("Wrote", RESULT)
