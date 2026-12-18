# UPDATE 40 audit: weapon models, viewmodels and markers, ads_check, Blender generators, the UPDATE 39 modeling pipeline

Read-only audit of checkout `.wt/u40-00` (branch `u40-00`, HEAD `cfb03e510`, 2026-12-17). Nothing was run: no Godot,
no tests, no Blender, no ads_check. Every count marked "computed offline" comes from a Python replay of the data
files, not from a tool run. Paths are relative to the checkout root.

## 1. Files read (path, lines)

| File | Lines | Read |
|---|---|---|
| `docs/work_orders/UPDATE_40.md` | 196 | whole |
| `docs/work_orders/UPDATE_39.md` | not counted | 20-65 (sections 0 and 1) |
| `docs/WEAPON_MODELS.md` | 128 | whole |
| `docs/u39/MODELS.md` | 54 | whole |
| `docs/ART_BIBLE.md` | 418 | headings + the weapon / budget lines (183-190, 293-415 by grep) |
| `docs/PERFORMANCE.md` | 195 | budget and browser lines by grep |
| `tools/ads_check.sh` | 24 | whole |
| `tools/env.sh` | 39 | whole |
| `tools/assets_manifest.py` | 219 | whole |
| `tools/apply_import_presets.sh`, `asset_report.sh`, `build_world_objects.sh`, `blender_shim.sh` | 21, 9, 15, 31 | whole |
| `tools/wonder_register.py` | 172 | 1-50 |
| `assets/import_presets/weapon.cfg` | not counted | 1-40 |
| `gravelight/tools_src/ads_check.gd` | 648 | whole |
| `gravelight/tools_src/sight_picture.gd` | 401 | whole |
| `gravelight/weapons/weapon_kit.gd` | 595 | whole |
| `gravelight/weapons/weapon_kit_models.gd` | 701 | whole |
| `gravelight/weapons/weapon_glb.gd` | 705 | whole |
| `gravelight/weapons/weapon_instance.gd` | 279 | whole |
| `gravelight/weapons/weapon_shader.gd` | 213 | whole |
| `gravelight/weapons/m1911_kit.gd` | 266 | whole |
| `gravelight/weapons/m1911_kit_models.gd` | 395 | 1-40 + function outline |
| `gravelight/weapons/weapon_cosmetics.gd` | 467 | 1-40 + function outline |
| `gravelight/weapons/weapon_models.gd` | 2643 | 1-330, 486-585, 745-904, 2560-2643 + outline |
| `gravelight/weapons/weapon_holder.gd` | 4310 | 1-230, 340-739, 1900-2339, 3080-3154 |
| `gravelight/ui/armorers_bench_ui.gd` | 499 | whole |
| `gravelight/ui/menu_model_view.gd` | 312 | whole |
| `gravelight/world/armorers_bench.gd` | 322 | whole |
| `gravelight/world/wall_buy.gd` | 323 | whole |
| `gravelight/world/weapon_locker.gd` | 417 | 1-60 |
| `gravelight/world/front_armour_art.gd` | 153 | 1-60 |
| `gravelight/player/remote_body.gd` | 1742 | 590-789 |
| `gravelight/player/muster.gd` | 401 | 1-30, 386-401 + outline |
| `gravelight/autoload/profile_save.gd` | not counted | 805-822, 895-950 |
| `data/gravelight/weapons/attachments.json` | 2956 | structure dump (every class, option, model key, price) |
| `data/gravelight/weapons/models.json` | 4151 | structure dump (`_doc`, `frame`, `greybox`, `extras`, four weapon rows, one asset row) |
| `data/gravelight/weapons/model_fit.json` | 1341 | `_doc` whole, two weapon rows, `frost_by_map` |
| `data/gravelight/weapons.json` | 3545 | structure dump (ids, classes, `feel`) |
| `data/gravelight/weapon_locker.json` | 58 | whole |
| `data/gravelight/melee.json` | not counted | 26-52 (the bayonet hook) |
| `tools_src/blender/front_metal.py` | 235 | whole |
| `tools_src/blender/test_front_metal.py` | 122 | whole |
| `tools_src/blender/world/front_armour.py` | 269 | 1-40 + outline |
| `tools_src/blender/guns/type100.py` | 377 | 1-70, 330-377 |
| `tools_src/blender/wonder/wonder_lib.py` | 1384 | 1-60 + outline |
| `tools_src/blender/world/wo_lib.py` | 537 | 1-45 + outline |
| Tests: `test_ads_alignment.gd` 165, `test_ads_sight_geometry.gd` 133, `test_sight_clearance.gd` 29, `test_weapon_kit.gd` 384, `test_m1911_kit.gd` 322, `test_weapon_glb.gd` 245, `test_weapon_models_intake.gd` 152, `test_wonder_models.gd` 255, `test_weapon_cosmetics.gd` 232, `test_license_gate.gd` | | headers + test names; `test_weapon_kit.gd` 318-384 and `test_ads_sight_geometry.gd` 10-108 whole |

Not read: `tools/intake_guns.py` (644), `tools/glb_sanitize.py` (84), `tools_src/blender/world/front_perks.py` (526),
`ho229.py`, `evac_bomber.py`, `gravelight/ui/menu_muster.gd` (444), `menu_cosmetics.gd` (554), `tools_src/web_pack_lists.gd`.

## 2. What exists today

### 2.1 Roster and model sources
- `weapons.json`: 33 guns + 33 upgraded rows; classes smg 6, wonder 5, pistol 4, rifle 4, lmg 4, bolt 2, assault 2,
  shotgun 2, sniper 2, launcher 1, special 1 (computed offline). Melee `trench_knife, etool, bowie, coal_shovel`.
- `models.json` (`_doc`, `frame`, `weapons`, `greybox`, `assets`, `extras`): 27 guns have a GLB, 6 are procedural
  only (`greybox`: `luger_p08, m1919, ptrs41, panzerschreck, flamethrower, undertow`). Sources: `opengameart` (palette
  packs), `sketchfab`, `ours` (5 wonder weapons + `type100`). `extras.cartridges` is one GLB with 15 named nodes picked
  per gun (`casing_for`): the existing precedent for "one GLB, many parts by node name".
- Frame (`models.json frame`): barrel -Z, +Y up, origin at the right-hand grip, metres.
- Budgets: viewmodel gun <= 25,000 tris (wonder <= 35,000), 2K set, **"1K for attachments"**, no LODs
  (`docs/ART_BIBLE.md:349`); 1024 px/m on the viewmodel (`docs/ART_BIBLE.md:324`); gun metal roughness never below 0.25
  (`docs/ART_BIBLE.md:186`). Zone budget 2,500 draws, 400k tris desktop, 200k browser (`docs/PERFORMANCE.md:18-19`).

### 2.2 Model contract and builders
| Piece | Where | Facts |
|---|---|---|
| `WeaponModels.build(weapon_id, is_upgraded, camo_id, look_d)` | `gravelight/weapons/weapon_models.gd:32-42` | one cached template per key `"glb|gb"|id|up|camo|look.sig`; returns a duplicate. `_templates` is never trimmed (`:29`). |
| Procedural primitives | `weapon_models.gd` (`group, marker, box, tube, ball, ring, wedge, prof, xsec`); sight helpers `sight_mark` :761, `rear_notch` :778, `rear_aperture` :791, `rear_groove` :805, `front_blade` :815, `front_bead` :822, `front_post` :828, `scope_sight` :848 | every sight helper places `SightPoint` / `FrontSight` |
| `merge_static` | `weapon_models.gd:98` | bakes plain child meshes into one mesh per material; skips meshes with meta `"glb"` |
| `WeaponGLB.build` | `gravelight/weapons/weapon_glb.gd:186-350` | normalises the GLB by `models.json native` + `model_fit.json`, regroups into `Mag/Bolt/Slide/...`, marks meshes meta `"glb"` (`:298`), then `_m1911_kit` (`:335`) or `WeaponKitModels.dress` (`:337`), `merge_static`, `WeaponShader.apply`, `WonderLook.finish` |
| `WeaponGLB._borrow` | `weapon_glb.gd:489-526` | attaches a mesh from another converted asset: `model_fit borrow {Part: {asset, node, forward, scale, offset}}`, tagged meta `"glb"` (`:524`) |
| Named nodes / metas | `models.json _doc`, `model_fit.json _doc` | Marker3D `Muzzle, LeftHand, SightPoint, FrontSight`; parts `Mag, Bolt, Slide, Pump, Cover, Barrels, Crank, Rocket, Valve, Handle`; metas `reload, length, port, bore, grip_r, grip_r_radius, lh_axis, lh_radius, cylinder, scope, eye_relief, mag_dir, kit_muzzle0` |
| `WeaponShader` | `gravelight/weapons/weapon_shader.gd` (`assets/materials/shaders/weapon.gdshader`) | wraps only meta `"glb"` meshes; opts `upgraded, camo, finish, palette, scale, fit`; `display_material` for wall guns |
| `WeaponCosmetics.dress(model, base_id, entry, sig)` | `gravelight/weapons/weapon_cosmetics.gd:86` | charm + kill tally, mounts found from the model's own vertices |
| Import preset "weapon" | `assets/import_presets/weapon.cfg:1-13` | "viewmodel guns and attachments"; mesh compression off, no LODs, no shadow meshes; claims `*/weapons/*`, `*/sketchfab/*`, `*/opengameart/*` or a folder with `import_preset.txt` |

### 2.3 Attachments (the system the order's A2 extends)
- Rules/data: `class_name WeaponKit`, `gravelight/weapons/weapon_kit.gd`, table `data/gravelight/weapons/attachments.json`.
  Five slots `mag, barrel, sights, grip, ammo` (`slot_ids()` `:198-199`; slot "grip" is displayed as "Grip / Stock"),
  one option per slot. Class tables with a `like` chain plus per-weapon overrides; `m1911` has `own_table`.
- Size (computed offline): 304 option rows across the 33 base guns; 25 distinct model kinds; refusals for the wonder
  class, melee and the gramophone.
- Option example (`classes.smg.options.barrel.suppressor`): `{"name":"Suppressor","price":1500,"desc":...,"stats":{"damage":0.9},
  "feel":{"flash_light":0.25,"fire_db":-9.0},"flash":"suppressed","props":{"suppressed":true},"model":"can","len":0.18,
  "upgraded":{"name":"Vow of Silence",...}}`. Scope: `{"model":"scope","scope":2.5,"feel":{"ads_zoom":0.45,"eye_relief":0.12},
  "stats":{"ads_time":1.3,"spread_ads":0.4,...}}`. Nachtglas rounds: `{"requires_power":true,"stats":{"damage":1.2},
  "props":{"kit_slow":{"chance":0.05,...}},"tip":"nachtglas","model":"band","band":"nachtglas"}`.
- Prices are in-match Scrip (500-3,000). There is **no profile-side unlock gating** on any option except the M1911's
  `loadout_pick` (75 lifetime kills; choices `mag:extended`, `grip:checkered`; `ProfileSave.profile.equipped.m1911_pick`)
  and `finishes` (25/100/250/500/1000 kills; `equipped.m1911_finish`), read through `M1911Kit` (`m1911_kit.gd`).
- API used by everything else: `table`, `accepts`, `refusal`, `slot_order`, `options`, `option_def`, `variant` (`:236`,
  Crucible version, `upgrade_boost` 1.35), `price` (`:274`), `compile` (`:304` -> `{stats,set,scale,limb,recoil,feel,props,draw,flash,glow,tip}`),
  `check` (`:343`), `install` (`:368`), `encode` (`:431`), `decode` (`:441`, drops parts the gun does not take),
  `from_build("<id>[:slot=option,...,finish=<id>]")` (`:463`), `sight_stock_builds()` (`:488`), `signature` (`:507`),
  `stats(w, slot, option)` (`:531`, six bars `damage, range, recoil, ads, mobility, capacity`, each `{value,text}`).
- Models: `class_name WeaponKitModels`, `gravelight/weapons/weapon_kit_models.gd`. `dress(b)` (`:57-116`) walks the hard-coded
  slot list `["mag","barrel","sights","grip","ammo"]` (`:61`) and dispatches the option's `"model"` string to 25 builders:
  `can, comp, hider, choke, brake, barrel_ext, barrel_band, nozzle, mag_ext, drum, twin_mag, trench_mag, belt_box, tube_ext,
  shell_belt, scope, radium, bead, aa_ring, bipod, foregrip, sling, cheek_pad, recoil_pad, band`. **All are GDScript
  primitives** fitted to each gun from its own markers and a vertex scan (`_muzzle, _bore, _muzzle_to, _mark, _bounds,
  _slice, _gun_bounds`). No attachment is a Blender asset. `_scope` (`:522-550`) moves `SightPoint` / `FrontSight` to the
  eyepiece / objective and sets meta `"scope"`. The M1911 has hand-fitted parts in `M1911KitModels.dress` (`m1911_kit_models.gd:158`).
- Options with no model at all (computed offline): `aperture, high_power, raised_target (class table), range_sight, checkered,
  stripper, speedloader, ready_rack, shoulder_pad, harness, extra_tank, napalm`, and the launcher/special `quick_sling`.
- Bayonet: only a disabled hook. `data/gravelight/melee.json:29-37` (`upgrade.bayonet.enabled: false`; its `_doc`: "There is
  no bayonet model in the repo (two guns have lugs only): add weapons.json melee.bayonet, a WeaponModels builder and
  `bayonet_lug` on the guns' rows"); takedown `gun_bayonet` is "off until a bayonet model exists" (`data/gravelight/takedown_fx.json:1427`).

### 2.4 Viewmodel, ADS and the check
- ADS pose is solved from the markers: `WeaponHolder._compute_ads_pose()` (`gravelight/weapons/weapon_holder.gd:2270-2279`):
  the `SightPoint -> FrontSight` line is rotated onto the camera axis and `SightPoint` put `eye_relief` ahead of the eye.
  A sight of any height is therefore centred by construction; `eye_relief` comes from the model meta or `feel`.
- Rig: `VM_LAYER = 1<<19`, `VM_COMPRESS = 0.25`, `_update_rig_scale()` (`:3124`, `feel.viewmodel_fov`; `weapons.json feel.viewmodel_fov` = 54),
  `fov_mult()` (`:382`), `ads_zoom(w)` (`:394`), `scoped()` (`:361`), `feel_for(w)` (`:3088`, class < base row < upgraded row < kit `feel`).
- Marks for tools: `sight_marks_model(rest)` (`:2284`), `sight_marks_camera(live)` (`:2307`), `static project_offset_px(p, fov_deg, height)` (`:2319`).
- `tools/ads_check.sh [out_dir] [--only=...] [--tol=1.5] [--no-shots] [--fovs=65,80,110] [--feels=classic,heavy] [--u25]`
  (`tools/ads_check.sh:1-24`); `--headless` runs `res://gravelight/tools_src/ads_check.tscn` with no window and implies `--no-shots`.
  Exit code = number of misaligned builds; last line `[ads_check] RESULT n/n aligned, k failed`.
- `gravelight/tools_src/ads_check.gd`: `BASE_FOV = 80`, 1280x720, tolerances 1.5 px (markers) and 2.0 px (geometry) (`:32-38, :72`).
  Default id set = `all_weapon_ids()` (`:211-218`) + `WeaponKit.sight_stock_builds()` (`:174-177`). Matrix = feels x fovs x ids
  (`:200-203`). `--u25` = FOV 65/80/110 x classic/heavy. Pass = worst marker offset <= tol AND `SightPicture.measure(...).err <= geo_tol` (`:358-365`).
- `class_name SightPicture` (`gravelight/tools_src/sight_picture.gd`): a ray per pixel through the real triangles of gun + arms in the
  pure ADS pose; reports `post_x, post_tip, rear_x, hole_y, err, blocked`. **A build with meta `"scope"` returns `scoped: true`,
  err 0 (`:291-295`)**: optics get the marker check only.
- Build count today (computed offline from the two data files): 66 ids + 366 sight x grip builds = **432 builds**; x3 FOV = 1,296
  rows; x2 feels = 2,592. Last recorded runs: 400/400 at one FOV (`docs/u25/baseline/ads_check.txt:405`), `--u25` 2,400 of 2,400
  (`morning/MORNING_REPORT.md:476`). Current pass count and run time: not verified.

### 2.5 Where a gun is shown
| Place | Code | Shows the kit today? |
|---|---|---|
| First person | `WeaponHolder._rebuild_gun_now` `weapon_holder.gd:2041` (`WeaponKitModels.look_of(w)` -> `WeaponModels.build`) | yes |
| Third person | `RemoteBody.set_weapon` `gravelight/player/remote_body.gd:647-716`, `_owner_look` `:755-760` | yes |
| Armorer's Bench close-up (in match) | `gravelight/ui/armorers_bench_ui.gd` | yes, with preview of the hovered option |
| Wall buy | `WallBuy._gun_model` `gravelight/world/wall_buy.gd:258-271` (`WeaponModels.build(weapon_id, false, &"")`), chalk `:189` | **no**: plain gun, no kit, no camo; a bought gun arrives plain (`:163`) |
| Menus | `MenuModelView.show_weapon(weapon_id, finish, pick, cosmetics)` `gravelight/ui/menu_model_view.gd:149-175` | **only the M1911 pick** (`M1911Kit.apply_start`, `:158`) |
| Squad line-up, crate, parcel, Crucible | `squad_lineup.gd:325`, `mystery_crate.gd:769`, `weapon_parcel.gd:36`, `crucible.gd:262` | plain builds (not verified line by line) |
| Weapon bar icons | `gravelight/tools_src/bake_weapon_icons.gd` -> `assets/ours/ui/weapon_bar/<id>.png` | plain gun silhouettes |
| Arms locker | `gravelight/world/weapon_locker.gd` + `data/gravelight/weapon_locker.json` | a Label3D card, no 3D gun |

### 2.6 The in-match gunsmith screen that already exists
`class_name ArmorersBenchUI extends CanvasLayer` (`gravelight/ui/armorers_bench_ui.gd`): SubViewport 600x430 (`:107`), own World3D
(`:108`), MSAA 4x (`:109`), glow, shadowed spot; the gun in a vise or cradle (`_frame_long_gun` `:269`); slot buttons, option
buttons with price / FITTED / LOCKED, a description, six stat bars (`BARS` `:11`) comparing `WeaponKit.stats(w)` with
`WeaponKit.stats(w, slot, preview)`; BUY through `ArmorersBench.buy`. Pad: LB/RB slots, X buys (`:474-478`). The camera
**auto-orbits** (`_orbit_t * 0.32`, `:301-302`); the player cannot turn the gun. **No sight preview.** It needs a live
`Player`, `GameState.phase == PLAYING` and Scrip, and closes on damage. Test seams: `start_slot`, `start_option` (`:17-18`), `orbit_phase` (`:310`).

`class_name MenuModelView extends SubViewportContainer` (`gravelight/ui/menu_model_view.gd`): the menu stage (own World3D, MSAA 2x `:60`,
`UPDATE_WHEN_VISIBLE` `:61`, no shadows or glow; written to give the same picture on Forward+ and the Compatibility renderer).
`make_interactive()` (`:291`, mouse-drag yaw), `nudge(rad)` (`:298`), `set_time`, pure statics `sphere_of, bounds_of, fit_distance, yaw_at`.
Yaw only: no pitch, no zoom, no stick input.

### 2.7 Blender generators and the UPDATE 39 pipeline
| Tool | Purpose | Contract |
|---|---|---|
| `tools_src/blender/wonder/wonder_lib.py` (1384) | guns and wonder weapons | `Model(id, tex=)`; `lathe, cyl, tube, torus, box, prism, sweep, helix, dome, rivets, bolt_heads, text, strokes, instance, deform, finish`; one smart-UV atlas, Cycles CPU bakes (AO, curvature, albedo/roughness/metallic, normal), ORM pack, PNGs in `<out>/textures/`, report JSON, optional turntable; args `--out --turntable --tex --fast --samples` |
| `tools_src/blender/guns/type100.py` (377) | the one in-house real gun | authored in the game frame, prints a `FIT` dict in `model_fit.json` key format; 21,144 tris, one material `type100_atlas`; run: `blender -b --factory-startup -P tools_src/blender/guns/type100.py -- --out assets/ours/weapons/type100 [--turntable png] [--fast]` |
| `tools/wonder_register.py` | paperwork + `import_preset.txt` ("weapon") + `models.json` rows + `docs/WEAPON_MODELS.md` rows | wonder entries only (1-50 read) |
| `tools_src/blender/world/wo_lib.py` (537) | world objects into `assets/ours/world/<object>/model.glb` | named material slots resolved by `gravelight/world/world_art.gd`; `Part, anchor, box, obox, cyl, lathe, sphere, dot, torus, tube, strut, rivets, prism`; writes LICENSE.txt + SOURCE.txt |
| `tools_src/blender/front_metal.py` (235, UPDATE 39 commit `a6057633c`) | hard-surface LOD exporter | `export_lods(directory, config, build)`; config `size_m [w,h,d]`, `paint` required; `lod_tris` default 3000/1500/600, `lod_surfaces` 12/10/8; `Assembly.part, anchor, plate, sign, fasteners, finish`; checks: floor at y 0, envelope inside `size_m`, tri and surface budgets, identical node set and pivots across LODs; writes `model.glb, model_lod1.glb, model_lod2.glb, front_metal.json` atomically; WorldArt material slots, no textures in the GLB |
| `tools_src/blender/test_front_metal.py` (122) | its test | `blender -b --factory-startup --python-exit-code 1 -P tools_src/blender/test_front_metal.py` -> `[metal] RESULT PASS` |
| `tools_src/blender/world/front_armour.py` (269), `front_perks.py` (526) | the two real users of `front_metal` | tanks: anchors `Rear` (`:46`), `Muzzle` (`:203`); loaded by `gravelight/world/front_armour_art.gd:35` which swaps `""`, `_lod1`, `_lod2` meshes in place |
| `docs/u39/MODELS.md` | UPDATE 39 section 1 record | characters only (`finish_mz.py`, `check_mz.py`); `:3` "No model weights were downloaded, no gated terms accepted and no generator output shipped"; `:49` no generation stack found; `:51-54` licence blockers for TRELLIS.2 (gated DINOv3, non-commercial RMBG-2.0, research-only nvdiffrast) and Hunyuan3D 2.1 (output distribution limits) |

No TRELLIS / Hunyuan setup exists under `tools/`, `tools_src/` or `gravelight/` (grep; only two unrelated binary hits).

## 3. How it is wired

- **Data to model.** `WeaponInstance.kit` (slot -> option) and `finish` live on the gun (`weapon_instance.gd`). `WeaponKitModels.look_of(w)`
  returns `{kit, finish, sig, id}`; `WeaponModels.build(base, up, camo, look)` keys the template on `look.sig`.
- **Fitting in a match.** `ArmorersBench.interact` opens the UI on the local machine only (skipped headless,
  `gravelight/world/armorers_bench.gd:157-158`). `ArmorersBench.buy(player, slot, option)` (`:183-216`): a client calls
  `Net.session.request_call(bench, &"buy_for", ...)`; the host runs `Economy.spend` then `player.weapons.fit_attachment` (`weapon_holder.gd:522`).
  `net_callable() -> ["buy_for"]`. Host authority over the purchase; the kit itself is plain data.
- **Net.** `WeaponHolder.net_entry(w)` (`weapon_holder.gd:692`) = `[id, mag, reserve, fire_mode, underbarrel_active, underbarrel_ammo, tier,
  WeaponKit.encode(kit), finish]`; `apply_net` (`:698`) decodes with `WeaponKit.decode` (unknown parts dropped). `set_kit(weapon_id, kit_list, finish)` (`:533`)
  and `fit_attachment` go through `_forward_op` (`:597`). `_kit_changed` (`:545`) rebuilds the viewmodel and calls `player.remote_body.refresh_weapon()`.
  **No host-side check that the sender has unlocked a part exists**, because no unlock exists.
- **Match start.** `_set_start_loadout()` (`weapon_holder.gd:166`) reads `GLData.table("player")["start_loadout"]`, `Muster.start_pistol(pid)`,
  `Muster.apply_start_kit` (`gravelight/player/muster.gd:390`: reserve, grenades, tactical only). `_apply_profile_kit(w)` (`:189`) applies the M1911 pick and
  finish for the local human only. Classic Rules today: `GLSettings.values["classic_rules"]` (`gravelight/autoload/game_state.gd:201`), `Muster.classic_rules()` (`muster.gd:333`).
- **Losing the kit.** A wall-buy or crate swap gives a plain gun (`test_weapon_kit.gd:258` `test_wall_buy_or_crate_swap_loses_the_kit`); the Crucible, Jakub hand-over,
  campaign and co-op carry it (`test_weapon_kit.gd:188-236`).
- **Cosmetics.** `cosmetic_entry(base)` (`weapon_holder.gd:2175`): `ProfileSave.weapon_entry(base)` for the local human (`profile_save.gd:941`: camo, charm, stamp, tally),
  else `Net.identity(pid)["weapons"]`.
- **Headless seams.** `ads_check` builds a `Player.new()` that is never added to the tree plus a `WeaponHolder` under a `Camera3D`, `steady = true`
  (`ads_check.gd:189-196`); `WeaponKit.from_build` makes any build from a string; `WeaponGLB.reload()`, `WeaponKit.reload()`, `WeaponShader.reset()`
  drop caches; `GLSettings.values["greybox_guns"]` forces procedural guns (`weapon_glb.gd:101`); `MenuModelView.swaps` counts model swaps for tests.
- **Asset paperwork.** `test_license_gate.gd` walks all of `res://assets` (needs LICENSE.txt + SOURCE.txt in the folder or above, allowed licence incl. "Ours").
  `tools/assets_manifest.py` walks **only `assets/third_party`** (`:26, :94`), so `assets/ours/...` never appears in `docs/ASSETS.md` or the credits.

## 4. The work order against what exists

| Clause | Exists? | Evidence | What must be added |
|---|---|---|---|
| A2 "Every non-wonder gun takes attachments" | yes | `attachments.json` classes + `refuse_classes.wonder`; `test_weapon_kit.gd:70` | nothing structural |
| A2 list: optics | partly | sights options `scope, high_power, aperture, radium, bead, aa_sight, raised_target, range_sight` | more optics per class; models for `aperture, high_power, range_sight`; a geometry check for optics |
| A2 list: iron-sight variants | partly | `radium, aperture, bead, raised_target` | variants as real geometry built with the `rear_*` / `front_*` helpers so markers follow |
| A2 list: suppressors, muzzle devices, barrels | yes | kinds `can, comp, hider, choke, brake, barrel_ext, barrel_band, nozzle` | Blender-made versions |
| A2 list: stocks | partly | inside slot `grip` ("Grip / Stock"): `stock` (M1911), `cheek_pad, recoil_pad` | a stock slot or more stock options (see 7.3) |
| A2 list: grips, bipods | yes | `foregrip, bipod, sling, quick_sling, checkered` | models for `checkered`, launcher/special slings |
| A2 list: magazines and drums | yes | `mag_ext, drum, twin_mag, trench_mag, belt_box, tube_ext, shell_belt` | models for `stripper, speedloader, ready_rack, extra_tank` |
| A2 list: ammo types | yes (stats) | `hollow_points, ap, incendiary, tracer, magnum, dragons_breath, heat, napalm, nachtglas`; model = a painted `band` | nothing in this area beyond the band |
| A2 list: slings | yes | `sling, quick_sling` | Blender-made version |
| A2 list: bayonets where the gun had one | no | `melee.json:29-37` hook disabled, no model | a bayonet model, `bayonet_lug` per gun, a slot or the melee hook (7.3) |
| A2 list: experimental Nachtglas attachments | minimal | only `ammo.nachtglas` (+ flash kind `censer`, M1911 `nachtglas_inlay` finish) | new options and models; none exist to extend beyond the ammo row |
| A2 "Model every attachment through the modeling pipeline in UPDATE 39 section 1" | **no** | all 25 kinds are GDScript primitives (`weapon_kit_models.gd:57-116`) | a Blender attachment generator + a GLB path in `WeaponKitModels` (7.1) |
| A2 "image-to-3D pass where it adds detail" | **cannot run** | `docs/u39/MODELS.md:3, :49-54`; no tooling in repo | a decision: record as not available (7.2) |
| A2 shows in first person | yes | `weapon_holder.gd:2041` | keeps working for any new kind that goes through `dress` |
| A2 shows in third person | yes | `remote_body.gd:647-716` | same |
| A2 shows on the wall buy | **no** | `wall_buy.gd:258-271` builds the plain gun | a decision what a wall buy shows (7.4) + code |
| A2 shows in the menus | **no** (M1911 pick only) | `menu_model_view.gd:149-175` | a kit-aware `show_weapon` / `show_build` |
| A2 "ads_check on every weapon with every sight at three FOVs" | mostly | `--u25` / `--fovs=65,80,110`; `sight_stock_builds()` covers every sights option alone and with each modelled grip | new slots that touch the sight line added to the build list; an optics check (scoped builds return err 0); a recorded run |
| A2 gunsmith bench: rotatable gun | partly | bench UI auto-orbits; `MenuModelView` drags yaw only | user rotation (mouse + stick), pitch/zoom |
| A2 gunsmith bench: slots, stat bars | yes (in match) | `armorers_bench_ui.gd`, `WeaponKit.stats` | a menu-side screen not tied to a live Player / Scrip |
| A2 gunsmith bench: sight preview | **no** | none | an ADS picture for the selected sight (7.6) |
| A2 "good with mouse and controller" | partly | bench: LB/RB + X; no stick rotation | stick rotate, focus order; checked by the UI reader's area |
| A7 visible vehicle parts through the same pipeline | generator exists, parts do not | `front_metal.py`, `front_armour.py` anchors `Rear`, `Muzzle` | part generators + anchors on the vehicles; touches UPDATE 39 files (6) |
| Section 10 smoke "fitting an attachment and seeing it in a match" | partly | unit `test_weapon_kit.gd:270` (bench buys), no smoke that asserts the model node | a headless smoke (8) |
| Section 12 Play.bat "Gunsmith" button | no | no "gunsmith" in code besides a map icon comment (`core/map/map_scan.gd:148`) and a VO line | a launch flag that opens the screen |

## 5. Extension points

1. **New option = data first.** Add rows to `attachments.json` (class table or per-weapon override). Keys the model layer already copies:
   `COPY_KEYS = ["model","r","w","len","ext","band","hide_mag","replace_legs","scope"]` (`weapon_kit.gd`). `test_weapon_kit.gd:322` then builds
   every option on every gun automatically (asserts one `Muzzle`, one `SightPoint`, one `FrontSight`).
2. **New model kind = one branch in `WeaponKitModels.dress`** (`weapon_kit_models.gd:57-116`) plus a builder that uses the existing fit helpers
   (`_muzzle`, `_bore`, `_bounds`, `_slice`, `_gun_bounds`), so one builder fits all 33 guns without per-gun numbers.
3. **Blender-made parts attach at the same seam.** Inside a builder, instantiate a node from a GLB instead of calling primitives, parent it where the
   primitive would go, and `set_meta("glb", true)` so `WeaponShader.apply` covers it and `merge_static` leaves it alone. Precedents: `WeaponGLB._borrow`
   (`weapon_glb.gd:489-526`) and `models.json extras.cartridges` (one GLB, nodes by name).
4. **Sights must be built with the sight helpers or move the markers like `_scope`** (`weapon_kit_models.gd:522-550`). Then `_compute_ads_pose` centres them with no per-sight tuning.
5. **New slot.** `attachments.json slot_ids` + `slots` (name, sound) drive `WeaponKit.slot_ids()`, `encode` and the bench. Two hard-coded lists must change with it:
   `weapon_kit_models.gd:61` and `weapon_glb.gd:566` (M1911 path). `ads_check` only enumerates `sights` x `grip` (`weapon_kit.gd:488-503`).
6. **Generator home.** `tools_src/blender/guns/` (uses `wonder_lib`, baked atlas, prints a FIT dict, `--turntable`) is the weapon-side pattern; output under
   `assets/ours/weapons/...` is claimed by the weapon import preset by path. `tools/wonder_register.py` shows how paperwork and `import_preset.txt` are written.
7. **Menu gun stage.** `MenuModelView.show_node(n, key, view_mode)` (`menu_model_view.gd:202`) takes any built model; a kit-aware call needs only
   `WeaponKit.from_build` + `WeaponKitModels.look_of` + `WeaponModels.build`. Stat bars: `WeaponKit.stats`. The `StatBar` widget lives in the bench UI.
8. **ads_check matrix.** `--only=` accepts build strings (`;`-separated when builds contain commas); `--fovs=`, `--feels=` exist. A new slot only needs
   `sight_stock_builds()` extended.
9. **Vehicle parts (A7).** `front_metal.Assembly.anchor(name, pos, parent=)` is documented for "weapon sockets"; `front_armour_art.gd:35` already swaps LOD meshes by node name.
10. **Icons.** `bake_weapon_icons.gd` projects any built model to a silhouette headless: reusable for attachment icons without a GPU.

## 6. Hazards

| Hazard | Detail |
|---|---|
| The brief says UPDATE 39 is not merged; git says otherwise | `master` is `f2ad7d82f` "Merge One Front and Ethan's Crossroads playtest fixes into master", 7 commits ahead of this checkout (`git log HEAD..master`), 0 behind. In this area those 7 commits only add `gravelight/tools_src/smoke_front_reserve_online.*`. The lead should confirm the base before planning A7 / Part B. |
| UPDATE 39 files in this area | `front_metal.py`, `test_front_metal.py`, `front_armour.py`, `front_perks.py`, `front_armour_art.gd`, `docs/u39/MODELS.md` are UPDATE 39's. `weapon_holder.gd` was touched by "One Front 5" (+2 lines) and "One Front 7" (1 line). A7's visible vehicle parts would edit the vehicle generators and art loaders: do last, as the order says. Nothing in A2 here needs the bell egg, the joined map or `perk_layout.json`. |
| Optics bypass the geometry check | `sight_picture.gd:291-295` gives any `"scope"` build err 0; `test_ads_sight_geometry.gd` skips `scoped` rows. A new optic with a mis-set tube passes ads_check today as long as the two markers exist. |
| The marker check is true by construction | `_compute_ads_pose` centres whatever the markers say. A Blender sight whose markers are not on its real notch / post passes the marker check; only `SightPicture` catches it (and only for irons). |
| Template cache never shrinks | `weapon_models.gd:29-37`: one permanent template per id x upgraded x camo x kit signature. More slots and options multiply signatures; each template of a GLB gun holds shader materials. Bench previews build one per hovered option. |
| Draw calls per gun | `merge_static` skips meta `"glb"` meshes; every GLB attachment adds at least one draw per visible gun (six players + bots + wall guns). PERFORMANCE.md calls the scene CPU-bound (draws, not tris). |
| Non-uniform fit | The primitive builders size parts per gun (`r`, `len`, `w`). Stretching a baked GLB to those sizes distorts its detail and texel density. |
| Web build | New texture sets enter the main pack (weapons are shared; `tools_src/web_pack_lists.gd`, not read). The bench UI's viewport uses MSAA 4x + glow + a shadowed light; `MenuModelView` is the one written for the Compatibility renderer. |
| LFS-pointer worktrees | GLB attachments cannot load where assets are pointers; the primitive builder must stay as the fallback (as `greybox_guns` does for guns). |
| Mesh compression | Attachment GLBs must take the "weapon" preset (compression off) or markers drift about 1 mm (`weapon.cfg:1-3`). Path under `*/weapons/*` or an `import_preset.txt`. |
| Licence gate | Every new `assets/ours/...` folder needs LICENSE.txt + SOURCE.txt (`test_license_gate.gd`). Image-to-3D output has no allowed licence path today (`docs/u39/MODELS.md:51-54`). |
| Art rule | `docs/WEAPON_MODELS.md:91`: real guns are "downloaded only (never modelled)", Type 100 the one exception. Attachments are parts, not guns. Six guns are still procedural only (`models.json greybox`), so their Blender parts sit on primitive bodies. |
| The real profile | `M1911Kit._equip` writes `ProfileSave.profile["equipped"]` and saves. A gunsmith screen that saves builds will write the profile: probes and smokes must run headless (kept off the owner's save since T-389) or on a `_qa_` profile. |
| Net authority | Kit lists are accepted from a client's holder after `decode` (shape check only). Once parts are earned, the host must check the sender's unlocks; today nothing does. |
| Classic Rules | The bench is in-match Scrip and is open in Classic Rules today (not verified in code that it is; the locker's data says "open in Classic Rules"). A profile-carried starting build is a Part A gameplay bonus and must be stripped at `_set_start_loadout` when `classic_rules` is on, without touching stats. |
| M1911 special path | `own_table`, `M1911KitModels`, `model_fit kit_offset`, and `test_m1911_table_is_unchanged` (`test_weapon_kit.gd:46`). Changing M1911 rows breaks pinned tests. |
| Bench tests pin prices and slots | `test_weapon_kit.gd:107` (prices), `:131` (slot exclusivity), `test_m1911_kit.gd:36`. |
| Run cost | 432 builds x 3 FOV (x2 feels with `--u25`) already; each new sights option adds (1 + modelled grips) x 2 x 3 rows per gun that takes it. Full-run time: not verified. |

## 7. "You decide" inputs

| # | Call | Options | Recommendation (one reason) |
|---|---|---|---|
| 7.1 | How attachments are "modelled through the pipeline" | (a) keep primitives, restyle; (b) one Blender GLB per kind per gun; (c) one Blender-generated kit GLB with a node per kind, one shared atlas, placed by the existing per-gun fit code, primitives kept as fallback | **(c)**: it meets the order with one generator and one material, keeps the fit code that already works on 33 guns, and keeps a fallback for pointer worktrees. Author each kind at unit size along -Z with a plain mid-section so length can stretch without smearing detail. |
| 7.2 | Image-to-3D pass | (a) install TRELLIS.2 / Hunyuan3D now; (b) scripted generators only, record the blocker | **(b)**: UPDATE 39 already found no stack and licence blockers (`docs/u39/MODELS.md:49-54`); attachments are simple lathes and boxes a script does better. Log in NEEDS_DEVIN. |
| 7.3 | Stocks and bayonets | (a) new slots `stock` and `bayonet`; (b) stocks stay options of `grip`, bayonet becomes a `barrel`-independent sixth slot; (c) bayonet through the existing melee hook only | **(b)**: `grip` is already "Grip / Stock" with pinned tests, and a bayonet must not exclude a muzzle device on guns that carried both; drive the melee swap from the fitted bayonet through the `melee.json upgrade.bayonet` hook that was left for it. Needs `bayonet_lug` per gun (lead to pick the guns from history: Kar98k, Mosin, Garand, Springfield, Type 100, Sten are candidates; not verified in data). |
| 7.4 | What a wall buy shows | (a) the plain gun (today); (b) the local viewer's saved build; (c) plain gun + the build named in the prompt | **(b) if the saved build is applied on purchase, else (a)**: the wall model must show what the player will get. The wall gun is a local visual (not synced), so per-viewer dressing needs no net change. Depends on the loadout reader's decision on whether builds apply to wall-bought guns. |
| 7.5 | Where the gunsmith screen lives | (a) extend `ArmorersBenchUI`; (b) a new menu screen on `MenuModelView`; (c) one shared panel used by both | **(c)**: lift the slot list, option list and stat bars out of the bench UI into a panel that takes a `WeaponInstance` and a "commit" callback; the bench passes Scrip buying, the menu passes "save to profile". Use `MenuModelView` as the stage in the menu (web-safe) and add pitch, zoom and right-stick rotate there. |
| 7.6 | Sight preview | (a) a second camera at the eye using the ADS pose math; (b) a 2D picture from `SightPicture.classify`; (c) a baked PNG per sight | **(a)**, by extracting the pose solve of `_compute_ads_pose` into a static that takes a model and a feel: the preview then shows exactly what ads_check verifies. The rig scale of `_update_rig_scale` must be applied too or sizes will not match the match (not verified that it can be skipped). |
| 7.7 | ads_check scope for A2 | (a) `--u25` (3 FOV x 2 feels) on everything; (b) 3 FOV, Heavy only, changed guns only during work, full matrix once before merge | **(b)**: matches the owner's "no verification marathons" rule; Heavy is the default feel. |
| 7.8 | Optics check | (a) leave scoped builds marker-only; (b) add a tube-axis check: both markers on the lens centres found from the mesh, eyepiece clear of the camera near plane, nothing between the lenses | **(b)**: the order says "no misaligned sights" and new optics are the riskiest parts. |
| 7.9 | Template cache | (a) leave; (b) cap `_templates` for kit-signature entries (LRU), keep plain guns pinned | **(b)** once menu previews exist: every hovered option is a new permanent template today. |
| 7.10 | A7 vehicle parts | (a) extend `front_armour.py` / `ho229.py` in place; (b) separate part generators exporting part GLBs that attach at anchors | **(b)**: keeps UPDATE 39's generators and their pinned reports untouched; only new `anchor()` calls are needed there. |
| 7.11 | Greybox guns | (a) attachments on greybox guns as they are; (b) exclude them from Blender parts | **(a)**: `dress` already runs on procedural guns (`weapon_models.gd:58-93`); a GLB part on a primitive gun still gets the weapon shader through meta `"glb"`. |

## 8. Tests and smokes

Covers this area now:

| Test | What it proves |
|---|---|
| `gravelight/tests/unit/test_ads_alignment.gd` (7 tests) | markers on every gun; sights on centre within 1.5 px for every weapon, across FOVs, compressions, wall pull and shake |
| `test_ads_sight_geometry.gd` (5 tests) | real sight picture within 2 px for every gun, every `sight_stock_builds()` build (`:92`, asserts > 100 builds), every survivor's arms; scoped rows skipped (`:79-80`) |
| `test_sight_clearance.gd` (2) | no model part above the sight line |
| `test_weapon_kit.gd` (16) | tables, prices, exclusivity, stats, Crucible / Jakub / campaign carry, bench buying, **a model for every option on every gun, base and upgraded** (`:322`), scopes keep the sight line (`:349`), ads_check covers the sight builds (`:378`) |
| `test_m1911_kit.gd` (20) | the M1911 table, finishes by kills, loadout pick, bench stat-bar preview (`:136`) |
| `test_weapon_glb.gd` (11), `test_weapon_models_intake.gd` (4), `test_wonder_models.gd` (7) | contract nodes, parts, timings unchanged, greybox fallback, scale sanity |
| `test_weapon_cosmetics.gd`, `test_menu_rework.gd` | charms / tally; `MenuModelView` (16 references) |
| `test_license_gate.gd`, `test_assets_manifest.gd` | paperwork |
| `tools_src/blender/test_front_metal.py` | the hard-surface exporter (Blender, not GUT) |
| Tools: `tools/ads_check.sh`, `gravelight/tools_src/{kit_shots, bench_shots, glb_fit_shots, vm_shots, vm_coverage, wonder_shots, bake_weapon_icons}` | captures need a window except `ads_check --headless`, `bake_weapon_icons`, `smoke_weapon_grips` |
| Smokes: `smoke_weapon_grips`, `smoke_weapon_locker`, `smoke_weapon_bar`, `smoke_late_kit` | none asserts an attachment model in a running match |

New ones the order needs here:

1. GUT: every option's model resolves to a Blender node when the kit GLB is present and to the primitive when it is not (both paths build; one `Muzzle`, `SightPoint`, `FrontSight`).
2. GUT: every new slot / option appears in `sight_stock_builds()` when it can touch the sight line (bayonet under the muzzle, stocks at the cheek).
3. GUT: optics tube-axis check (7.8) for every scoped build.
4. GUT: the kit shows in each place of 2.5 that the plan says must show it (wall buy, menu stage, squad line-up): find the option's node by name under the built model.
5. GUT: the sight-preview pose equals `WeaponHolder`'s ADS pose for the same build (same marker projection within 1.5 px).
6. GUT: Blender kit report budgets (tris per kind, one material, <= 1K per ART_BIBLE or one shared 2K) read from the generator's report JSON.
7. Smoke (section 10): headless match, fit an attachment through `ArmorersBench.buy` and through the new saved build, assert `WeaponInstance.kit`, the viewmodel node and the `RemoteBody` gun node; two-peer variant asserting the client sees the host's part (the kit rides `net_entry` index 7).
8. Smoke: Classic Rules on -> the saved build is not applied, kills still counted.
9. `tools/ads_check.sh --headless --fovs=65,80,110` over the changed builds; the full matrix once before merge. Rendered sheets (`kit_shots`, `ads_check` with shots) need the owner's OK or WSL Xvfb, one render at a time.
10. Blender: a `test_`-style check for the attachment generator next to `test_front_metal.py` (node names, origin at the attach point, axis -Z, no flipped normals).

## 9. Open questions for the lead

1. Base branch: `master` already contains this checkout's tip plus 7 commits (the merge of One Front). Is UPDATE 40 to rebase on `master`, and does "A7 and Part B land after UPDATE 39" still hold?
2. Does the order's "model every attachment through the pipeline" accept one generated kit GLB placed by the existing fit code (7.1 c), or must each gun get its own authored parts?
3. Is "image-to-3D not available, scripted only" acceptable for A2 as UPDATE 39 section 1 line 60 allows for stand-ins, or must the stack be installed first (owner's licence call)?
4. Do saved builds apply to guns bought from a wall or drawn from the crate, or only to the starting kit? That decides 7.4 and how much of the "wall buy" clause is a model change.
5. Are attachments earned per weapon (weapon level) in the profile and still bought with Scrip at the bench in a match, or does the bench only fit what is earned? The data today has prices only.
6. Which guns get a bayonet (`bayonet_lug`), and is the bayonet a slot or the melee upgrade only?
7. May the M1911's pinned table and tests be changed (it is the only gun with `own_table`, finishes and a loadout pick), or does it keep its own path?
8. Rendered checks: is a WSL Xvfb `ads_check` sheet run acceptable for the sight pictures, or headless numbers only?
9. The current ads_check pass count and run time were not verified in this audit (no runs allowed). Someone must take a baseline before A2 changes anything.
