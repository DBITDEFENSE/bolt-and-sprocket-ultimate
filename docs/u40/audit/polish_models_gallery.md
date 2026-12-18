# Polish bar for models and the gallery capture (UPDATE 40 audit, key: polish_models_gallery)

Read-only audit of checkout `.wt/u40-00` (branch `u40-00`, tip `cfb03e510`). Nothing was run: no Godot, Blender or tests.
Scope: scale, materials, LODs, clipping, how a new model sits next to the older ones, and the gallery record every new
model needs. Not repeated here: the attachment code path, ADS tools and the kit GLB recommendation
(`docs/u40/audit/weapon_models_ads.md`), smokes / GUT / perf / WSL basics (`docs/u40/audit/tests_tooling_perf.md`).
The "capture each in the gallery scene" wording comes from the next order's polish section; `docs/work_orders/UPDATE_40.md`
itself never says "gallery" (grep), it only says "through the modeling pipeline in UPDATE 39 section 1" (`:69`, `:130`).

## 1. Files read (path, lines)

Whole: `docs/work_orders/UPDATE_40.md` (196), `docs/ART_BIBLE.md` (418), `docs/WEAPON_MODELS.md` (128), `docs/u39/MODELS.md` (54),
`docs/AUDIT_MODELS.md` (26), `docs/gallery/front_armour/README.md`, `docs/gallery/front_perks/README.md` (+ both `asset_report.md`),
`tools/ZOMBIE_GALLERY.md` (59), `gravelight/tools_src/README.md` (65),
`gravelight/tools_src/gallery_front_armour.gd` (64), `gallery_front_perks.gd` (88), `gun_gallery.gd` (81), `vm_coverage.gd` (157),
`sight_clearance.gd` (81), `gravelight/ui/front_practice.gd` (128), `tools_src/blender/front_metal.py` (235),
`tools_src/blender/test_front_metal.py` (122), `tools_src/blender/world/front_armour.py` (269), `data/gravelight/front_armour_art.json`,
`gravelight/world/front_armour_art.gd` (153), `gravelight/world/world_art.gd` (252), `gravelight/world/material_library.gd` (207),
`tools_src/asset_report.gd` (341), `tools_src/apply_import_presets.gd` (169), `assets/import_presets/{weapon,prop,character,texture}.cfg`,
`gravelight/tests/unit/test_license_gate.gd` (191), `test_front_armour_art.gd` (52), `test_front_perk_art.gd` (62), `test_sight_clearance.gd` (29),
`tools/capture.sh`, `tools/wsl_capture.sh`, `tools/wsl_godot.sh`, `PreviewCast.bat`, `PreviewWinder.bat`.

Part: `gravelight/ui/menu_model_view.gd` (50-148, 196-312 of 312), `gravelight/tools_src/kit_shots.gd` (1-150 of 265),
`koloss_shots.gd` (104-162), `model_shots.gd`, `vm_shots.gd`, `bench_shots.gd`, `glb_fit_shots.gd`, `shots_machines.gd`, `u19_model_shots.gd`,
`sherman_shots.gd`, `ho229_shots.gd`, `jet_weapons_shots.gd`, `shots_menus.gd` (headers), `tools_src/capture.gd` (1-80 of 680),
`data/gravelight/capture_cams.json` (three sets), `tools/assets_manifest.py` (1-110 of 219), `tools/winder_gallery.gd` (1-80 of 196),
`gravelight/weapons/weapon_kit_models.gd` (1-120 + helpers of 701), `gravelight/weapons/weapon_holder.gd` (3116-3200),
`gravelight/world/airfield/ho229_model.gd` (28-46, 472-565 of 1121), `gravelight/world/sherman/sherman_mesh.gd` (1-56),
`tools_src/blender/world/wo_lib.py` (1-45 + outline), `front_perks.py` (1-30 + `main`), `convert_to_glb.py` (14-34),
`tools/wt_import_copy.sh` (1-18), `docs/u29/WORKER_RULES.md` (12-24), `tools_src/web_pack_lists.gd` (30-40), `docs/ASSETS.md` (316-324),
tests `test_u23_ho229_model.gd:247-262`, `test_u19_models.gd:13-41`, `test_weapon_glb.gd`, `test_weapon_models_intake.gd`,
`test_weapon_kit.gd:322-376`, `test_world_objects_visual.gd`; `.import` sidecars and `front_metal.json` reports by dump.

Not read (anything about them below is marked "not verified"): `gravelight/world/bell_guardian.gd` and the three bell boss
bodies, `weapon_shader.gd` / `weapon.gdshader`, `sight_picture.gd` beyond grep, `tools/look/material_audit.py`,
`tools/compare_shots.py`, `wonder_lib.py` beyond `finish`, `proc_kit.gd`, `ho229.py`, the Ho 229 material section.

## 2. The standard that exists today (rules, numbers, helpers, the best existing examples to match: precise, with path:line)

**2.1 Numbers.**

| Kind | Triangles | Textures | Texel density | LOD | Source |
|---|---|---|---|---|---|
| Viewmodel gun incl. everything on it | <= 25,000 (wonder <= 35,000) | 2K set; **1K for attachments** | 1024 px/m | none | `docs/ART_BIBLE.md:349`, `:320-324` |
| Prop | 200-3,000 | 1K (512 if smaller than a bucket) | 512 px/m touchable, 256 px/m else | auto past 1,000 tris | `docs/ART_BIBLE.md:352`, `:320-324` |
| Hard-surface set, `front_metal` default | 3,000 / 1,500 / 600, surfaces 12 / 10 / 8 | none in the GLB | library tile in metres | 3 authored files | `tools_src/blender/front_metal.py:208-209` |
| Front cabinets (15) | <= 3,000 / 1,500 / 600, surfaces 24 / 20 / 17 | none | as above | 3 files | `front_perks.py:504-505`, `test_front_perk_art.gd` |
| Front heavy tanks | <= 18,000 / 8,000 / 3,000, surfaces 18 / 14 / 11, switch 25 m and 60 m | none | as above | 3 files | `data/gravelight/front_armour_art.json` |
| Hero landmark | LOD0 <= 60,000, LOD1 <= 20,000, LOD2 <= 6,000 | 2K ceiling | - | 3 levels | `docs/ART_BIBLE.md:355` |
| Zombie / kit piece | <= 8,000 + <= 3,000 per piece; LOD1 15 m 50%, LOD2 35 m 25% | - | - | import LODs | `docs/ART_BIBLE.md:350` |
| Cast body + kit / boss | 11,000 default, 16,000 boss ceiling "after zone review" | - | - | 8,997 / 4,495 / 2,247 | `docs/u39/MODELS.md:38` |

"Draw calls and shadow casters are what art spends, not triangles", MultiMesh for repeats, no new omni shadow unless bigger
than a chair (`docs/ART_BIBLE.md:357-362`). Zone budget: see `tests_tooling_perf.md` (2500 draws, 400k tris desktop).

**2.2 Scale, frame, pivots.** 1 unit = 1 m; capsule r 0.35 h 1.80; eye 1.62; door 2.1 (`docs/ART_BIBLE.md:326-343`).
Guns: barrel -Z, +Y up, origin at the right-hand grip, metres (`docs/WEAPON_MODELS.md:9`); rifle 1.1-1.3 m, M1911 0.21 m
(`docs/ART_BIBLE.md:340`); real length +-10% is tested (`test_weapon_glb.gd:75`). World objects: metres, +Y up, front toward
-Z, **origin = floor centre of the footprint**, parts are flat children, a part's origin is its pivot, anchors are empties
(`tools_src/blender/world/wo_lib.py:8-16`). GLB node names are a contract (`docs/ART_BIBLE.md:364-380`).

**2.3 Materials.** Roughness floors: world 0.45, world metal 0.35, viewmodel gun metal 0.25 (`docs/ART_BIBLE.md:185-187`); no
clean plastic; grime never 0 (`:188-195`); albedo saturation < 0.30, value 0.04-0.90 (`:196-198`); no baked light (`:199`);
violet only for Nachtglas, no real-world emblem (`:157-181`, `:80-83`). Shader families: gun metal on the viewmodel roughness
0.25-0.55 metallic 1.0 through the weapon shader (`:313`), world iron 0.35-0.8 metallic 0.9 (`:312`); ORM = R occlusion,
G roughness, B metallic, normal OpenGL +Y (`:320-324`). World GLBs carry **no textures**: slots are named for game materials,
`lib_<key>[__rrggbb]`, `mats_<key>`, `enamel_/glass_/paint_/neon_<rrggbb>`, runtime slots `neon, backlight, lamp_glass, chalk`
(`gravelight/world/world_art.gd:12-15`); UVs are box-mapped 1 UV = 1 m (`wo_lib.py:21`); parts under `SHADOW_MIN_M = 0.45` cast no
shadow (`world_art.gd:24`, `:77-78`). `front_metal` paints with `lib_iron__<hex>` and `STEEL = "lib_iron"`; library `iron` is
`polyhaven/rusty-metal-04`, tile 1.0 m, rough [0.35, 0.85] (`data/gravelight/materials.json:154`). "One weapon shader for
every gun" (`docs/WEAPON_MODELS.md:91`): a `front_metal` GLB has world slots, so on a gun it must be re-dressed by the weapon
shader, not by WorldArt (how `WeaponShader` picks up an untextured slot: not verified).

**2.4 Five LOD mechanisms are in use; a new model picks the one its neighbour uses.**
- Viewmodel: none; the weapon preset turns import LODs off (`assets/import_presets/weapon.cfg:28-32`).
- `front_metal` sets: three files `model.glb`, `model_lod1.glb`, `model_lod2.glb` with identical node sets; the loader swaps
  meshes in place by camera distance against `lod_m` (`gravelight/world/front_armour_art.gd:108-113`).
- Ho 229: one GLB, nodes suffixed `_LOD1` / `_LOD2`, visibility ranges from `DEFAULT_CFG.lod` (lod1 70 m, lod2 260 m, margin
  12 m) (`gravelight/world/airfield/ho229_model.gd:44`, `:477`); `prepare_part(p)` gives a detached part the same ranges (`:513`).
- Sherman: code-built; `<part>_detail` inside `DETAIL_RANGE = 38.0`, `<part>_far` beyond `FAR_RANGE = 48.0`
  (`gravelight/world/sherman/sherman_mesh.gd:55-56`).
- Props and characters: import auto LOD (`assets/import_presets/prop.cfg:26`).

**2.5 The older models a new one is judged against.**
- Guns: Thompson 20,802, M1 Garand 20,702, Kar98k 9,987 tris are "the hero viewmodels" (`docs/WEAPON_MODELS.md:11`); the
  in-house Type 100 is 21,144 tris with a 2048 px baked set (`assets/ours/weapons/type100/SOURCE.txt`); wonder weapons
  13,020-24,416 tris at 2K (`tools_src/blender/wonder/reports/ashlight.json`: 24,416, `texture_size` 2048).
  Derived, not a written rule: under the 25,000 cap a full kit on the Thompson has 4,198 tris of room, on the Type 100 3,856.
- Vehicles: Tiger 10,728 / 5,136 / 1,288 and IS-2 9,764 / 5,212 / 1,196 imported tris (`docs/gallery/front_armour/README.md:17`);
  Ho 229 lod0 34,816, lod1 3,136, lod2 620 (`assets/ours/world/ho229/build_report.json`); Sherman near 35,000-48,000, far
  < 20,000 (`gravelight/tests/unit/test_u19_models.gd:30-32`).
- Cabinets: classic < 9,000 tris (`test_world_objects_visual.gd:98`); Front cabinets e.g. Ironhide Stout 2,682 / 1,402 / 460.

**2.6 The gallery record (the only written-down convention, set by UPDATE 39).** Per model set:
1. a rendered tool `gravelight/tools_src/gallery_<set>.gd/.tscn` with one fixed rig; it shoots **the older model first under
   the same camera and lights** (`gallery_front_armour.gd:43-46` subjects `before_is2, tiger, is2`; `gallery_front_perks.gd`
   shoots `classic` then `front`, then `vend` and `off` states), 8+ settle frames, JPG at 0.94 into `res://.smoke_logs/<set>/`
   (`gallery_front_armour.gd:6`, `:58`); it **quits 1 when headless** (`:10-11`);
2. the JPGs copied to `morning/screenshots/u39/<set>/` with their own `LICENSE.txt` + `SOURCE.txt` (Title, Author, Source =
   the gallery scene, License: Ours, Files used, Notes), force-added because `.gitignore:9` ignores the folder;
3. `docs/gallery/<set>/README.md`: before/after table, budgets per level, the explicit budget exceptions, a rebuild block;
4. a scoped `docs/gallery/<set>/asset_report.md`;
5. a hand-written row in `docs/ASSETS.md` outside the generated block (`docs/ASSETS.md:321-322`).

Other things called "gallery" are not this: `tools/winder_gallery.tscn` (PreviewCast / PreviewWinder: interactive, args
`--actor=` `--clip=` only, no capture code found by grep), `tools/zombie_gallery.tscn` (`--capture`, zombies only: "Special
bosses and their bespoke rigs are not yet included", `tools/ZOMBIE_GALLERY.md`), and Play.bat's "Bell boss gallery", which is
a practice-fight menu (`gravelight/ui/front_practice.gd`, `gravelight/ui/main_menu.gd:355`), not a model view.

## 3. How it is enforced today (tests, smokes, tools, checklists) and what is NOT enforced

| Gate | Checks | Fails the run? |
|---|---|---|
| `test_license_gate.gd` | every file under `res://assets` has LICENSE.txt + SOURCE.txt in its folder or an ancestor; `License:` line allowed ("Ours" passes), no NC / editorial / NoAI; LICENSE.txt not empty | yes |
| `tools/assets_manifest.py --check`, `test_assets_manifest.gd` | generated block of `docs/ASSETS.md` + `data/credits_art.json`; walks **only `assets/third_party`** | yes, third party only |
| `front_metal.finish()` / `export_lods()` | no empty part, finite, floor at y 0 +-1 mm, envelope inside `size_m` +-1 mm (`:194-197`); tris and surfaces per level within budget, LODn same node dict and not more tris (`:219-223`); all-or-nothing write | yes, at build time |
| `tools_src/blender/test_front_metal.py` | reads the GLBs: nodes, parents, pivots, unit normals, no collapsed UV triangle (`:78-80`), no images, counts equal the report | yes (Blender) |
| `test_front_armour_art.gd`, `test_front_perk_art.gd` | 3 levels, tris decreasing and within cfg, floor at 0 +-3 mm, anchors, node sets, bounds in footprint, no collision in the GLB | yes |
| `test_u23_ho229_model.gd:247-262`, `smoke_ho229_canopy.gd:96` | lod0 between 25,000 and 35,000, lod1, lod2 bands, span, wheels on the ground | yes |
| `test_u19_models.gd:13-41` | Sherman tri bands, fixed material key list | yes |
| `test_weapon_glb.gd`, `test_weapon_models_intake.gd`, `test_wonder_models.gd` | length +-10%, contract metas, converter report match | yes |
| `test_sight_clearance.gd` + `sight_clearance.tscn` | nothing above the sight line; **plain base and upgraded GLB guns only** | yes |
| `tools_src/asset_report.gd` | tris, materials, VRAM, size, AABB min per model; notes "OVER tris budget" above 3,000 for any kind (`:270-272`) | **no: always `quit(0)`** (`:33`) |
| `vm_coverage.gd` | hip pose over 25% of the frame or opaque within 8 px of centre (`:133`); plain guns; needs a renderer | yes, rendered only |
| gallery scenes | a picture exists | only when a save fails |

**Not enforced anywhere (grep and reads):**
- The viewmodel budget (25,000 / 35,000): no test or tool compares it.
- Texture size, texel density, roughness floors, saturation on any model. `BUDGET_PROP_TEX = 1024` is printed, never compared
  (`asset_report.gd:15`). `tools/look/material_audit.py` exists; whether it reaches GLB / WorldArt models: not verified.
- Attachments: `test_weapon_kit.gd:322-376` checks markers and scope level only; no bounds, clipping or hand check.
  `SightClearance`, `vm_coverage` and `gun_gallery` never build a kit build.
- `gun_gallery.gd` saves pages 0-2 and quits (`:80`): 27 of the 38 ids in `WeaponModels.known_ids()`
  (`gravelight/weapons/weapon_models.gd:157-160`) are ever shot.
- That a new model has a gallery row at all; that screenshots have paperwork (they sit outside `res://assets`).
- `assets/ours` in the manifest: rows in `docs/ASSETS.md` are by hand.
- Import preset conformance. Of 310 tracked `*.glb.import` only the four wonder weapons carry the weapon preset's
  `force_disable_compression=true`. `assets/ours/weapons/type100/model.glb.import:27-31` (and the Sketchfab / OGA guns)
  hold prop values (`generate_lods=true`, shadow meshes on, compression allowed) although `weapon.cfg:12` matches their
  folders; `apply_import_presets.gd` keeps an existing sidecar unless `--force`. The Type 100 normal map sidecar also has
  `compress/mode=0`, no mipmaps. So "copy the Type 100" copies the wrong import settings.
- LOD pops, material read next to an old model, clipping in motion: eyes only.

## 4. What UPDATE 40's new work must do to meet it from the first commit (a concrete checklist a builder can follow, per kind of deliverable)

**A. Any new hard-surface model (the common steps, in order).**
1. Folder `assets/ours/world/<set>_<id>/` (world part) or `assets/ours/weapons/<set>/` (on a gun). New folders only: do not add
   to UPDATE 39's `front_armour/` or `front_perk_*/` folders or edit `front_metal.py`, `front_armour.py`, `front_perks.py`.
2. Config in a new data file (copy the shape of `data/gravelight/front_armour_art.json`): `size_m [w,h,d]`, `paint` (6 hex),
   `lod_tris`, `lod_surfaces`, `lod_m`. Budgets are data, so tests read the same numbers.
3. Generator `tools_src/blender/world/<set>.py`: `import front_metal as M`, a `build(a)` using `a.part / a.anchor / a.plate /
   a.fasteners / a.finish`, then `M.export_lods(folder, cfg, build)`; the generator writes `SOURCE.txt` and `LICENSE.txt` itself
   (pattern `tools_src/blender/world/front_armour.py:250-265`; "Sources and licences belong to the calling generator").
   SOURCE fields to copy from `assets/ours/world/front_armour/tiger/SOURCE.txt`: Title, Author, Source (generator + data file),
   `License: Ours (original work)`, Credit line, Format, Downloaded, Files used, Notes.
4. Node names `[A-Za-z_][A-Za-z_0-9]{0,62}`, unique, parent before child (`front_metal.py:83-89`); every LOD has the same nodes.
5. `finish()` demands floor at y 0 and a centred envelope. A part that hangs from a mount (pylon, bomb, drop tank, muzzle
   device) cannot have its origin at the mount. Without touching UPDATE 39's file: author it standing on y 0 and add an anchor
   (e.g. `Mount`) at the attach point; the loader places the part so `Mount` meets the socket. Anchors are in the API for
   exactly this ("An empty Node3D for runtime text, lights or weapon sockets").
6. Import: `apply_import_presets --root=<folder>` then `--import`; then **open the written `model.glb.import` and confirm the
   preset took** (world part: prop values; gun part: `generate_lods=false`, `create_shadow_meshes=false`,
   `force_disable_compression=true`). A gun part folder outside `*/weapons/*` needs `import_preset.txt` = `weapon`.
7. Loader: copy `gravelight/world/front_armour_art.gd` (levels by node name, `WorldArt._map_mesh`, MultiMesh for repeats via
   `_batch` `:78-90`, procedural fallback when the GLB is missing `:50-60`). Keep the old primitive as the fallback and as the
   "before" subject of the gallery.
8. Tests on day one: copy `test_front_armour_art.gd` (paperwork exists, 3 levels, tris decreasing and within cfg, surfaces
   within cfg, floor, anchors +-2 mm, all meshes mapped).
9. Scoped report: `asset_report.tscn -- --root=<folder> --out=res://docs/gallery/<set>/asset_report.md`; any "OVER tris budget"
   line must be named as an agreed exception in the README, as the tanks did (`docs/gallery/front_armour/README.md:22`).
10. Gallery scene + record (D below). Hand row in `docs/ASSETS.md`. `python -I tools/assets_manifest.py --check` stays green.
11. Commit: GLBs go to LFS (`.gitattributes:10-14`); `.import` sidecars under `assets/ours` are tracked (`.gitignore:28`), so
    commit them; `front_metal.json` is the committed build report.

**B. Weapon attachment models (A2).**
- Numbers: 1K set at most, 1024 px/m, no LODs, roughness >= 0.25, gun plus every fitted part <= 25,000 tris. Suggested
  working cap (derived in 2.5, for the lead to confirm): a full five-slot build adds <= 3,800 tris, one part <= 1,200.
- Frame: the gun's (barrel -Z, +Y up, metres). Each part positioned from the gun's markers (`Muzzle`, `SightPoint`,
  `FrontSight`, `LeftHand`, see `weapon_kit_models.gd:7`), never by eye per gun.
- Material: the weapon shader's metal and wood, so the part ages with the gun (frost, Crucible look are materials on the same
  mesh, `docs/WEAPON_MODELS.md:91`). No violet unless it is Nachtglas. No maker marks, no real brand text.
- Shown four ways: first person, third person, wall buy, menus. The menu stage refits its camera from the model's bounds
  (`gravelight/ui/menu_model_view.gd:103`, `:128`, `:136-142`), so a stock or suppressor shrinks the gun on screen: check it.
- Clipping checks to pass before commit: list in section 5.2.
- Web: `assets/ours/weapons` is not in `GAME_DIRS` (`tools_src/web_pack_lists.gd:34-37`), so the kit lands in the main pack.

**C. Vehicle parts (A7: pylons, bombs, drop tanks, skirts).**
- Jet: sockets exist: `Hardpoint_L`, `Hardpoint_R` (`ho229_model.gd:32-33`), at (+-3.2, 1.083, 0.6) per
  `assets/ours/world/ho229/build_report.json`. `lod_triangles()` counts **every** mesh under the model not named `_LOD1`,
  `_LOD2`, `Break_*`, `Fx_*` or under `Jacks` into lod0 (`:534-549`), and the pinned test allows 35,000 against 34,816 today:
  184 triangles of room. Parent stores to a node outside that count, or name their levels with the suffixes and agree a new
  number with the lead before the first commit. Use `prepare_part(p)` for the ranges, and the jet's distances (70 / 260 m).
- A store hangs from y 1.083 with wheels at y 0: its height plus sway must leave ground clearance (assert it, 5.2).
- Jet skin material: match the Ho 229's own skin set, not `lib_iron` (which slot name does that: not verified, read the
  material part of `ho229_model.gd` first).
- Sherman: it is code-built with ProcKit, not a GLB. Skirts and add-on armour either go in as new parts with `_detail` and
  `_far` forms and one of the allowed material keys (`od, od_dark, gear, gear_dark, steel, track, rubber, white, wood,
  canvas, glass, brass, lamp, snow`), staying inside the pinned bands (near < 48,000, far < 20,000), or as a separate
  `front_metal` GLB attached to the hull with its own budget and `lod_m` near 38 / 48 m so both pop together.
- Front tanks (Tiger, IS-2): UPDATE 39's files. New parts attach from UPDATE 40 code to anchors (`Rear`, `Muzzle` exist,
  `front_armour.py:46`, `:203`); a new anchor needs that session.
- Each part: budget 3,000 / 1,500 / 600 unless agreed otherwise; repeats (rockets, track guards) as one MultiMesh.

**D. The gallery scene and record for each new set.**
- New files `gravelight/tools_src/gallery_u40_<set>.gd/.tscn`, copied from `gallery_front_armour.gd`: same environment, two
  directional lights, floor, fixed cameras; subjects = the old look first, then the new one; a human-scale reference in
  frame (`koloss_shots.gd` uses a 1.8 m post); one shot per LOD forced; one shot per state (fitted, empty, damaged).
- Attachments additionally: the fitted gun beside the plain hero gun, both sides (`kit_shots.tscn -- --mode=models
  --builds=...`), first person hip and aimed (`--mode=fp`), bench (`--mode=ui`); the tool's defaults are M1911 only
  (`kit_shots.gd:15-16`), so pass the builds.
- Add a headless branch that the UPDATE 39 scenes lack: instead of `quit(1)`, print one census line per subject (tris per
  level, surfaces, size, AABB min, slot names, anchors) and `RESULT` (pattern `koloss_shots.gd:115-116`, `:150`).
- Record: `docs/gallery/u40_<set>/README.md` (before/after table, budgets, exceptions, rebuild block), scoped
  `asset_report.md`, JPGs in `morning/screenshots/u40/<set>/` with LICENSE.txt + SOURCE.txt, row in `docs/ASSETS.md`.

**E. UPDATE 39's models (bosses, cabinets, tanks) while that session runs:** read and capture only; list findings, do not
edit. All three bell bosses are "stand-ins pending cleared geometry" (`docs/u39/MODELS.md:3`); their only pictures come from a
rendered `smoke_bell_duel.gd:106` run, not from a gallery.

## 5. How to verify it headless (commands, existing tools to extend, new checks worth adding as tests)

**5.1 Commands (all headless unless marked; `. tools/env.sh` first; add `< /dev/null`).**
```
blender --background --factory-startup --python-exit-code 1 --python tools_src/blender/world/<set>.py
blender -b --factory-startup --python-exit-code 1 -P tools_src/blender/test_front_metal.py        # [metal] RESULT PASS
"$GODOT" --headless --audio-driver Dummy --path . --script res://tools_src/apply_import_presets.gd -- --root=res://assets/ours/world/<folder>
"$GODOT" --headless --audio-driver Dummy --path . --import
"$GODOT" --headless --audio-driver Dummy --path . res://tools_src/asset_report.tscn -- --root=res://assets/ours/world/<folder> --out=res://docs/gallery/u40_<set>/asset_report.md
"$GODOT" --headless --audio-driver Dummy --path . res://gravelight/tools_src/sight_clearance.tscn [-- --only=a,b]
"$GODOT" --headless --audio-driver Dummy --path . -s addons/gut/gut_cmdln.gd -gconfig=res://.gutconfig.json -gselect=test_license_gate
python -I tools/assets_manifest.py --check
# rendered, one at a time, behind the lock .smoke_logs/wsl_render.lock of the main checkout (docs/u29/WORKER_RULES.md:16-19):
sh tools/wsl_godot.sh --res=1280x720 --path . res://gravelight/tools_src/gallery_u40_<set>.tscn
# or off-screen on Windows (UPDATE_40.md:12 "Off-screen rendered runs are approved"):
"$GODOT" --windowed --position -4000,-4000 --resolution 1280x720 --audio-driver Dummy --path . res://gravelight/tools_src/gallery_u40_<set>.tscn
```
The asset report prints `[asset_report] <label> tris N mats N lods N size x y z min x y z` per model (`asset_report.gd:333`):
size and AABB min give a scale and pivot check without a picture. In a fresh worktree run `sh tools/wt_import_copy.sh`
before any import (LFS pointers flip tracked sidecars to invalid, `tools/wt_import_copy.sh:12-15`).

**5.2 Clipping checks that can be automated headless (none exists for attachments today).**
- Against the gun mesh: build plain and dressed, compare `WeaponKitModels.bounds(model)` (`weapon_kit_models.gd:223`): the box
  may grow only on the side the slot owns (muzzle parts toward -Z, magazines toward -Y, stocks toward +Z, sights toward +Y)
  and each part's own box must touch the gun (gap <= 2 mm) without swallowing it. `underside(model, z0, z1)` (`:229`) gives
  the lowest point for bench rests and bipods.
- Sight line: run `SightClearance.blocked(model)` (`gravelight/tools_src/sight_clearance.gd`) over every kit build, not only
  plain guns; scoped builds return `[]`, so scopes need the level/centre asserts of `test_weapon_kit.gd:351-376`.
- Hands: the part's box against the grip sphere and the left-hand axis from the contract metas (`grip_r`, `grip_r_radius`,
  `lh_axis`, `lh_radius`, checked to exist by `test_weapon_glb.gd`) and the `LeftHand` marker (`weapon_kit_models.gd:626`);
  only a grip option may overlap, and it must move `LeftHand`.
- Camera near plane, first person: the rig is scaled `Vector3(k, k, 1.0) * _vm_compress` with `VM_COMPRESS = 0.25`, clamp
  0.05-1.0 (`gravelight/weapons/weapon_holder.gd:1945`, `:3130-3132`) and the player camera near is 0.01
  (`gravelight/player/player.gd:307`). So a vertex nearer than 0.01 / 0.25 = 0.04 m to the eye in gun metres is cut at
  default (arithmetic from the code, not run). Assert the nearest vertex of each part in rig space at hip, aimed, sprint and
  reload end poses. `sight_picture.gd:22`, `:162` already drops geometry in front of `NEAR`; reuse that walk.
- Screen coverage without a renderer: project the dressed gun's box corners through the hip pose and apply
  `vm_coverage.gd:133`'s limits (25% of the frame, 8 px from centre) as an estimate; the real number needs the rendered tool
  extended to kit builds.
- Menu stage: `MenuModelView.bounds_of` + `fit_distance` are pure and static (`menu_model_view.gd:103`, `:128`): assert the
  dressed gun still fills a minimum share of the frame and the stage near stays above 0.01 (`:141`).
- Vehicle parts: store box min y in jet space above ground clearance with gear down; store box against gear and wheel boxes
  (`WorldArt.local_aabb`, `world_art.gd:163`); skirt box against the wheel / track MultiMesh boxes; turret gun swept 360
  degrees in steps against add-on armour boxes.

**5.3 New tests worth adding (cheap, data-driven).**
1. `test_u40_model_budgets`: for every `front_metal.json` under UPDATE 40 folders, levels within the data file's caps, node
   sets equal, surfaces within cap; for every kit build on every gun, `WorldArt.triangles(model)` (`world_art.gd:150`) <=
   25,000 (35,000 wonder). This is the first test of the viewmodel budget.
2. `test_u40_kit_clipping`: the five checks of 5.2 over `every option on every gun`.
3. `test_import_presets_hold`: every `*.glb.import` under UPDATE 40 folders carries its preset's three mesh flags.
4. `test_u40_gallery_complete`: every new model key appears in a gallery scene's subject list and has a README row and a
   JPG with paperwork beside it.
5. Texture rule for any baked set: longest side <= 1024 for attachment sets (read the PNG header, no import needed).
6. Extend `gun_gallery.gd` (or the new gallery) so all 38 ids and kit builds are paged; today it stops at 27.

## 6. Hazards and what needs a rendered run or the owner's eyes or ears

- **Pinned tests break silently-added geometry:** Ho 229 lod0 cap (184 tris left), Sherman bands and material key list,
  cabinet and tank caps. Decide the numbers before modelling, change test and data in the same commit.
- **UPDATE 39 ownership:** `front_metal.py`, its test, `front_armour*.py/.gd/.json`, `front_perks.py`, both gallery scenes and
  `docs/gallery/front_*` are that session's. Import them, do not edit them; add U40 files beside them.
- **The asset report never fails** and its only flag is the 3,000-triangle prop line, also on guns and tanks: a clean exit
  proves nothing. Its LOD column is the import flag, not the authored levels (`asset_report.gd:148-154`).
- **Import settings:** the committed gun sidecars do not match the weapon preset (section 3). A new kit folder gets the
  preset only if no stale sidecar exists; a prop-preset kit GLB gets auto LODs, shadow meshes and compressed vertices.
- **Draw calls:** every GLB part is its own draw and wall buys skip merging for GLB guns (first audit); 25 attachment kinds
  across four views can cost more draws than triangles.
- **World slots on a viewmodel:** `front_metal` output is untextured `lib_iron` slots with box UVs in metres; on a gun at
  1024 px/m it needs the weapon shader or a baked 1K set, or it will look flatter than the hero guns.
- **Screenshots folder is ignored** (`.gitignore:9`): captures vanish from the commit unless force-added with paperwork.
- **Gallery scenes cannot run headless** and the tree has no headless picture path. WSL software rendering: one render at a
  time, lock + `free -m` (run time not measured here); a fresh worktree needs import data first.
- **Needs eyes (rendered run or the owner):** material read beside the old model under the same light; unlit or undrawn
  faces (no geometry check sees them); LOD pops at 25 / 60 m, 38 / 48 m, 70 / 260 m; clipping during reload, sprint, inspect
  and recoil; hand placement on new grips; hip coverage with a scope or drum fitted; night readability; emissive strength;
  whether an attachment reads at wall-buy distance; scale against a person. Nothing here needs ears.
- **Stand-in bosses:** capturing them "in the gallery" records stand-ins; say so in the record rather than polishing them.

## 7. Open questions for the lead

1. Which scene is "the gallery scene"? Proposal: one new `gallery_u40_<set>` per set in the UPDATE 39 pattern (2.6), plus the
   headless census branch. PreviewCast cannot capture and holds only the cast.
2. Budgets nobody has written: per attachment (proposal 1,200 tris each, 3,800 per build, 1K shared atlas or shader-only),
   per jet store and per skirt set (proposal 3,000 / 1,500 / 600 each).
3. Do stores count against the Ho 229's 35,000 (then the cap must move), or sit outside `lod_triangles()`?
4. May UPDATE 40 ask the UPDATE 39 session for a mount-origin option in `front_metal.finish()`, or is the `Mount` anchor
   workaround (4.A.5) the rule?
5. Attachments through `front_metal` (world slots) or through the wonder pipeline (`wonder_lib.py`, baked set, weapon
   preset, `tools/wonder_register.py`)? The second matches how every in-house gun-class model shipped; not read in full.
6. Fix the Type 100 / third-party gun sidecars to the weapon preset now (re-import of 20+ guns, `--force`) or leave them?
7. Where do UPDATE 40 captures live: `morning/screenshots/u40/<set>/` (force-added) as UPDATE 39 did, or `docs/captures/`?
8. Rendered runs: `UPDATE_40.md:12` approves off-screen runs; confirm Windows off-screen versus WSL only for the galleries.
9. Are the three bell boss stand-ins in scope for a model capture now, or only once cleared geometry exists?
