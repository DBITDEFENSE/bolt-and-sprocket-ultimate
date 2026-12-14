# Phase 0 · First-person and world item render assets

The game builds 31 base and 31 upgraded item assemblies. 25 IDs use GLBs and 6 use procedural geometry by default. The wall inventory contains 53 campaign placements and 55 test placements across 34 different item IDs.

This inventory measures the game before the immersion pass. Run `python -I tools/audit/items.py <path-to-Godot>` from the Phase 0 revision after importing in Godot 4.7.2. The headless probe builds each asset without entering gameplay. Counts use the standard look and default outfits, with greybox overrides disabled. Optional cosmetics and accessory combinations vary by profile.

**Read every cost as triangles / distinct materials / mesh surfaces.** The probe counts each mesh instance at full detail, including hidden parts, and multiplies MultiMesh geometry by instance count. It uses index counts or unindexed vertex counts and accounts for triangle strips. Materials are distinct active resource identities, including overrides and overlays. A shared material counts once per assembly. Surfaces count slots before visibility, batching, shadows or extra passes. Labels, particles, lights and collision shapes are excluded. These counts measure model complexity independently of per-frame draw calls.

## Held models

Each row covers both the first-person model in `gravelight/weapons/weapon_holder.gd` and the corresponding third-person model in `gravelight/player/remote_body.gd`. They share `WeaponModels.build` in `gravelight/weapons/weapon_models.gd`, which selects an imported scene through `gravelight/weapons/weapon_glb.gd` or a procedural builder. The crate reel, parcel, workbench and Crucible presentation reuse these render trees. Upgraded forms select the same source with the upgrade flag. The two measured costs account for any change to their geometry or materials.

The item nodes have zero embedded skeleton bones and zero AnimationPlayer clips. The holder drives a rigid Node3D hierarchy, arm IK, procedural transitions, movement, firing and the reload animation family in the final column. The third-person carrier supplies its own poses. `gravelight/weapons/wonder_look.gd` also drives the special material and part effects. The asset registry is `data/gravelight/weapons/models.json`. See decisions T-089, T-090 and T-248.

| Base ID | Upgraded ID | Source file or builder | Base cost | Upgraded cost | Animation family |
|---|---|---|---:|---:|---|
| `m1911` | `m1911_up` | `assets/third_party/opengameart/tt-m1911/model.glb` | 6,881 / 2 / 6 | 6,881 / 2 / 6 | `pistol` |
| `walther_p38` | `walther_p38_up` | `assets/third_party/opengameart/tt-walther-p38/model.glb` | 6,445 / 2 / 6 | 6,445 / 2 / 6 | `pistol` |
| `webley` | `webley_up` | `assets/third_party/opengameart/tt-webley-mkiv/model.glb` | 7,456 / 2 / 6 | 7,456 / 2 / 6 | `break` |
| `luger_p08` | `luger_p08_up` | `WeaponModels._w_luger_p08()` | 1,324 / 8 / 13 | 1,324 / 4 / 9 | `pistol` |
| `kar98k` | `kar98k_up` | `assets/third_party/sketchfab/kar98k-dsamuta/model.glb` | 10,071 / 6 / 6 | 10,071 / 6 / 6 | `bolt` |
| `m1_garand` | `m1_garand_up` | `assets/third_party/sketchfab/m1-garand-sky-hunter/model.glb` | 20,786 / 3 / 3 | 20,786 / 3 / 3 | `enbloc` |
| `gewehr43` | `gewehr43_up` | `assets/third_party/opengameart/tt-gewehr-43/model.glb` | 6,575 / 2 / 5 | 6,575 / 2 / 5 | `mag` |
| `m1_carbine` | `m1_carbine_up` | `assets/third_party/opengameart/tt-m1-carbine/model.glb` | 7,437 / 2 / 4 | 7,437 / 2 / 4 | `mag` |
| `mp40` | `mp40_up` | `assets/third_party/opengameart/tt-mp40/model.glb` | 13,396 / 2 / 5 | 13,396 / 2 / 5 | `mag` |
| `thompson` | `thompson_up` | `assets/third_party/sketchfab/thompson-artem-goyko/model.glb` | 20,886 / 13 / 13 | 20,886 / 13 / 13 | `mag` |
| `stg44` | `stg44_up` | `assets/third_party/opengameart/tt-stg44/model.glb` | 17,715 / 2 / 5 | 17,715 / 2 / 5 | `mag` |
| `trench_gun` | `trench_gun_up` | `assets/third_party/opengameart/tt-m1897-trench-gun/model.glb` | 15,322 / 2 / 4 | 15,322 / 2 / 4 | `shell` |
| `bar` | `bar_up` | `assets/third_party/opengameart/tt-bar-m1918/model.glb` | 10,991 / 2 / 4 | 10,991 / 2 / 4 | `mag` |
| `ppsh41` | `ppsh41_up` | `assets/third_party/opengameart/tt-ppsh41/model.glb` | 12,064 / 2 / 5 | 12,064 / 2 / 5 | `drum` |
| `mg42` | `mg42_up` | `assets/third_party/opengameart/tt-mg42/model.glb` | 28,449 / 3 / 5 | 28,449 / 3 / 5 | `belt` |
| `m1919` | `m1919_up` | `WeaponModels._w_m1919()` | 1,432 / 10 / 12 | 1,432 / 4 / 9 | `belt` |
| `sawed_off` | `sawed_off_up` | `assets/third_party/opengameart/tt-double-barrel/model.glb` | 5,738 / 3 / 4 | 5,738 / 3 / 4 | `break` |
| `type100` | `type100_up` | `assets/ours/weapons/type100/model.glb` | 21,144 / 1 / 4 | 21,144 / 1 / 4 | `mag` |
| `fg42` | `fg42_up` | `assets/third_party/opengameart/tt-fg42/model.glb` | 16,829 / 2 / 5 | 16,829 / 2 / 5 | `mag` |
| `mosin_nagant` | `mosin_nagant_up` | `assets/third_party/opengameart/tt-mosin-nagant/model.glb` | 5,679 / 2 / 4 | 5,679 / 2 / 4 | `bolt` |
| `bren` | `bren_up` | `assets/third_party/opengameart/tt-bren/model.glb` | 7,455 / 2 / 5 | 7,455 / 2 / 5 | `mag` |
| `sten` | `sten_up` | `assets/third_party/opengameart/tt-sten/model.glb` | 10,675 / 2 / 4 | 10,675 / 2 / 4 | `mag` |
| `ptrs41` | `ptrs41_up` | `WeaponModels._w_ptrs41()` | 1,076 / 8 / 10 | 1,076 / 5 / 8 | `mag` |
| `springfield` | `springfield_up` | `assets/third_party/opengameart/tt-springfield-m1903/model.glb` | 5,319 / 3 / 5 | 5,319 / 3 / 5 | `bolt` |
| `panzerschreck` | `panzerschreck_up` | `WeaponModels._w_panzerschreck()` | 1,094 / 6 / 8 | 1,094 / 5 / 8 | `rocket` |
| `flamethrower` | `flamethrower_up` | `WeaponModels._w_flamethrower()` | 684 / 7 / 7 | 684 / 6 / 6 | `fuel` |
| `ashlight` | `ashlight_up` | `assets/ours/wonder/ashlight/model.glb` | 24,416 / 7 / 11 | 24,416 / 7 / 11 | `capsule` |
| `totenglocke` | `totenglocke_up` | `assets/ours/wonder/totenglocke/model.glb` | 21,214 / 2 / 7 | 21,214 / 2 / 7 | `bell` |
| `elmsfeuer` | `elmsfeuer_up` | `assets/ours/wonder/elmsfeuer/model.glb` | 22,204 / 5 / 8 | 22,204 / 5 / 8 | `crank` |
| `lodestone` | `lodestone_up` | `assets/ours/wonder/lodestone/model.glb` | 13,020 / 5 / 11 | 13,020 / 5 / 11 | `lodestone` |
| `undertow` | `undertow_maelstrom` | `WeaponModels._w_undertow()` | 3,870 / 10 / 16 | 3,870 / 7 / 14 | `undertow` |

## Other item and viewmodel assemblies

The same zero-bone, zero-clip result applies here. Each arm entry is one complete pair with medium hand shapes, two cuffs and four sleeve segments. `gravelight/weapons/arms.gd` chooses the survivor library or falls back to Dutch. The watch is measured separately. The emplacement includes the ring, mount, lamp, tarp and effect meshes before crew spawn, using seed 1. The pooled flight effect is one body.

| ID | Source file or builder | Cost | Animation controller |
|---|---|---:|---|
| `arms_dutch` | `assets/ours/arms/dutch.glb` | 10,836 / 4 / 14 | Holder arm IK and hand-shape swaps |
| `arms_peg` | `assets/ours/arms/peg.glb` | 11,596 / 4 / 14 | Holder arm IK and hand-shape swaps |
| `arms_deacon` | `assets/ours/arms/deacon.glb` | 10,484 / 4 / 14 | Holder arm IK and hand-shape swaps |
| `arms_wren` | `assets/ours/arms/wren.glb` | 13,388 / 5 / 16 | Holder arm IK and hand-shape swaps |
| `watch` | `gravelight/weapons/wristwatch.gd` | 888 / 8 / 20 | Clock and round counter |
| `bowie` | `WeaponModels._w_bowie()` | 1,652 / 6 / 6 | KnifeAnim |
| `coal_shovel` | `gravelight/player/remote_body.gd → build_shovel` | 792 / 2 / 3 | Companion pose |
| `etool` | `WeaponModels._w_etool()` | 232 / 5 / 5 | KnifeAnim |
| `frag` | `WeaponModels._w_frag()` | 1,992 / 2 / 4 | Holder throw |
| `gramophone` | `WeaponModels._w_gramophone()` | 432 / 3 / 3 | Procedural prop builder |
| `trench_knife` | `WeaponModels._w_trench_knife()` | 1,176 / 5 / 5 | KnifeAnim |
| `gramophone_world` | `assets/ours/wonder/gramophone/model.glb` | 12,220 / 1 / 5 | Gramophone prop motion |
| `frag_world` | `gravelight/weapons/grenade.gd` | 4,224 / 1 / 1 | Rigid-body transform |
| `projectile_rocket` | `gravelight/weapons/projectile.gd` | 12 / 1 / 1 | Scripted motion |
| `projectile_bolt` | `gravelight/weapons/projectile.gd` | 4,224 / 1 / 1 | Scripted motion |
| `jet_body` | `gravelight/world/jet/jet_missiles.gd` | 96 / 1 / 1 | MultiMesh transforms |
| `flak_world` | `gravelight/world/flak_line/flak_emplacement_model.gd` | 19,212 / 19 / 155 | Procedural mount and effects |

## Wall-buy render assemblies

Each board uses `gravelight/world/wall_buy.gd → build_greybox` with the imported `assets/ours/world/wall_mount/model.glb` board, the chalk silhouette, a mounted copy from the source above, a dust overlay and mounting hardware. The display uses static nodes with no rig or clips. The table counts each placement separately. It reads saved script references, resolves the default ID for scenes with an omitted exported value, and adds `wall_buy_spawns` once. The generator input arrays named `wall_buys` already appear in saved scenes.

### `gravelight/maps/map00_crossroads/map00.tscn`

| Node | ID | Board assembly cost |
|---|---|---:|
| `WallBuy_gewehr43` | `gewehr43` | 13,714 / 8 / 16 |
| `WallBuy_kar98k` | `kar98k` | 20,706 / 12 / 18 |
| `WallBuy_m1_garand` | `m1_garand` | 42,136 / 9 / 12 |
| `WallBuy_mp40` | `mp40` | 27,356 / 8 / 16 |
| `WallBuy_trench_gun` | `trench_gun` | 31,208 / 8 / 14 |
| `WallBuy_thompson` | `thompson` | 42,336 / 19 / 32 |
| `WallBuy_bar` | `bar` | 22,546 / 8 / 14 |
| `WallBuy_frag` | `frag` | 4,548 / 8 / 14 |
| `WallBuy_sten` | `sten` | 21,914 / 8 / 14 |
| `WallBuy_stg44` | `stg44` | 35,994 / 8 / 16 |

### `data/gravelight/map00.json`

| Node | ID | Board assembly cost |
|---|---|---:|
| `WallBuy_bowie` | `bowie` | 3,868 / 12 / 18 |

### `gravelight/maps/map01_kaltenbrunn/map01.tscn`

| Node | ID | Board assembly cost |
|---|---|---:|
| `WallBuy_kar98k` | `kar98k` | 20,706 / 12 / 18 |
| `WallBuy_m1_carbine` | `m1_carbine` | 15,438 / 8 / 14 |
| `WallBuy_gewehr43` | `gewehr43` | 13,714 / 8 / 16 |
| `WallBuy_mp40` | `mp40` | 27,356 / 8 / 16 |
| `WallBuy_frag` | `frag` | 4,548 / 8 / 14 |
| `WallBuy_trench_gun` | `trench_gun` | 31,208 / 8 / 14 |
| `WallBuy_bar` | `bar` | 22,546 / 8 / 14 |
| `WallBuy_stg44` | `stg44` | 35,994 / 8 / 16 |
| `WallBuy_etool` | `etool` | 1,028 / 11 / 16 |
| `WallBuy_mosin_nagant` | `mosin_nagant` | 11,922 / 8 / 14 |

### `gravelight/maps/map02_totenhafen/map02.tscn`

| Node | ID | Board assembly cost |
|---|---|---:|
| `WallBuy_kar98k` | `kar98k` | 20,706 / 12 / 18 |
| `WallBuy_m1_carbine` | `m1_carbine` | 15,438 / 8 / 14 |
| `WallBuy_trench_gun` | `trench_gun` | 31,208 / 8 / 14 |
| `WallBuy_frag` | `frag` | 4,548 / 8 / 14 |
| `WallBuy_mp40` | `mp40` | 27,356 / 8 / 16 |
| `WallBuy_stg44` | `stg44` | 35,994 / 8 / 16 |
| `WallBuy_etool` | `etool` | 1,028 / 11 / 16 |
| `WallBuy_bar` | `bar` | 22,546 / 8 / 14 |
| `WallBuy_thompson` | `thompson` | 42,336 / 19 / 32 |
| `WallBuy_bren` | `bren` | 15,474 / 8 / 16 |

### `gravelight/maps/map04_fernflug/map04a.tscn`

| Node | ID | Board assembly cost |
|---|---|---:|
| `WallBuy_kar98k` | `kar98k` | 20,706 / 12 / 18 |
| `WallBuy_m1_carbine` | `m1_carbine` | 15,438 / 8 / 14 |
| `WallBuy_mp40` | `mp40` | 27,356 / 8 / 16 |
| `WallBuy_thompson` | `thompson` | 42,336 / 19 / 32 |
| `WallBuy_m1_garand` | `m1_garand` | 42,136 / 9 / 12 |
| `WallBuy_stg44` | `stg44` | 35,994 / 8 / 16 |
| `WallBuy_bar` | `bar` | 22,546 / 8 / 14 |
| `WallBuy_fg42` | `fg42` | 34,222 / 8 / 16 |

### `gravelight/maps/map04_fernflug/map04b.tscn`

| Node | ID | Board assembly cost |
|---|---|---:|
| `WallBuy_kar98k` | `kar98k` | 20,706 / 12 / 18 |
| `WallBuy_mp40` | `mp40` | 27,356 / 8 / 16 |
| `WallBuy_thompson` | `thompson` | 42,336 / 19 / 32 |
| `WallBuy_stg44` | `stg44` | 35,994 / 8 / 16 |
| `WallBuy_bar` | `bar` | 22,546 / 8 / 14 |

### `gravelight/maps/map04_fernflug/map04c.tscn`

| Node | ID | Board assembly cost |
|---|---|---:|
| `WallBuy_m1_carbine` | `m1_carbine` | 15,438 / 8 / 14 |
| `WallBuy_m1_garand` | `m1_garand` | 42,136 / 9 / 12 |
| `WallBuy_thompson` | `thompson` | 42,336 / 19 / 32 |
| `WallBuy_bar` | `bar` | 22,546 / 8 / 14 |
| `WallBuy_springfield` | `springfield` | 11,202 / 9 / 16 |

### `gravelight/maps/map04_fernflug/map04d.tscn`

| Node | ID | Board assembly cost |
|---|---|---:|
| `WallBuy_kar98k` | `kar98k` | 20,706 / 12 / 18 |
| `WallBuy_thompson` | `thompson` | 42,336 / 19 / 32 |
| `WallBuy_springfield` | `springfield` | 11,202 / 9 / 16 |
| `WallBuy_bar` | `bar` | 22,546 / 8 / 14 |

### `gravelight/maps/test_gym/test_gym.tscn`

| Node | ID | Board assembly cost |
|---|---|---:|
| `WallBuy_m1911` | `m1911` | 14,326 / 8 / 18 |
| `WallBuy_walther_p38` | `walther_p38` | 13,454 / 8 / 18 |
| `WallBuy_webley` | `webley` | 15,476 / 8 / 18 |
| `WallBuy_luger_p08` | `luger_p08` | 3,212 / 14 / 32 |
| `WallBuy_kar98k` | `kar98k` | 20,706 / 12 / 18 |
| `WallBuy_m1_garand` | `m1_garand` | 42,136 / 9 / 12 |
| `WallBuy_gewehr43` | `gewehr43` | 13,714 / 8 / 16 |
| `WallBuy_m1_carbine` | `m1_carbine` | 15,438 / 8 / 14 |
| `WallBuy_mp40` | `mp40` | 27,356 / 8 / 16 |
| `WallBuy_thompson` | `thompson` | 42,336 / 19 / 32 |
| `WallBuy_stg44` | `stg44` | 35,994 / 8 / 16 |
| `WallBuy_trench_gun` | `trench_gun` | 31,208 / 8 / 14 |
| `WallBuy_bar` | `bar` | 22,546 / 8 / 14 |
| `WallBuy_ppsh41` | `ppsh41` | 24,692 / 8 / 16 |
| `WallBuy_mg42` | `mg42` | 57,462 / 9 / 16 |
| `WallBuy_m1919` | `m1919` | 3,428 / 16 / 30 |
| `WallBuy_sawed_off` | `sawed_off` | 12,040 / 9 / 14 |
| `WallBuy_type100` | `type100` | 42,852 / 7 / 14 |
| `WallBuy_fg42` | `fg42` | 34,222 / 8 / 16 |
| `WallBuy_mosin_nagant` | `mosin_nagant` | 11,922 / 8 / 14 |
| `WallBuy_bren` | `bren` | 15,474 / 8 / 16 |
| `WallBuy_sten` | `sten` | 21,914 / 8 / 14 |
| `WallBuy_ptrs41` | `ptrs41` | 2,716 / 14 / 26 |
| `WallBuy_springfield` | `springfield` | 11,202 / 9 / 16 |
| `WallBuy_panzerschreck` | `panzerschreck` | 2,752 / 12 / 22 |
| `WallBuy_flamethrower` | `flamethrower` | 1,932 / 13 / 20 |
| `WallBuy_ashlight` | `ashlight` | 49,396 / 13 / 28 |
| `WallBuy_totenglocke` | `totenglocke` | 42,992 / 8 / 20 |
| `WallBuy_elmsfeuer` | `elmsfeuer` | 44,972 / 11 / 22 |
| `WallBuy_lodestone` | `lodestone` | 26,604 / 11 / 28 |
| `WallBuy_undertow` | `undertow` | 8,304 / 16 / 38 |
| `WallBuy_frag` | `frag` | 4,548 / 8 / 14 |
| `WallBuy_etool` | `etool` | 1,028 / 11 / 16 |

### `gravelight/maps/test_range/test_range.tscn`

| Node | ID | Board assembly cost |
|---|---|---:|
| `WallBuy_m1911` | `m1911` | 14,326 / 8 / 18 |
| `WallBuy_kar98k` | `kar98k` | 20,706 / 12 / 18 |
| `WallBuy_m1_garand` | `m1_garand` | 42,136 / 9 / 12 |
| `WallBuy_gewehr43` | `gewehr43` | 13,714 / 8 / 16 |
| `WallBuy_m1_carbine` | `m1_carbine` | 15,438 / 8 / 14 |
| `WallBuy_mp40` | `mp40` | 27,356 / 8 / 16 |
| `WallBuy_thompson` | `thompson` | 42,336 / 19 / 32 |
| `WallBuy_stg44` | `stg44` | 35,994 / 8 / 16 |
| `WallBuy_trench_gun` | `trench_gun` | 31,208 / 8 / 14 |
| `WallBuy_bar` | `bar` | 22,546 / 8 / 14 |
| `WallBuy_ppsh41` | `ppsh41` | 24,692 / 8 / 16 |
| `WallBuy_mg42` | `mg42` | 57,462 / 9 / 16 |
| `WallBuy_m1919` | `m1919` | 3,428 / 16 / 30 |
| `WallBuy_sawed_off` | `sawed_off` | 12,040 / 9 / 14 |
| `WallBuy_type100` | `type100` | 42,852 / 7 / 14 |
| `WallBuy_ptrs41` | `ptrs41` | 2,716 / 14 / 26 |
| `WallBuy_springfield` | `springfield` | 11,202 / 9 / 16 |
| `WallBuy_panzerschreck` | `panzerschreck` | 2,752 / 12 / 22 |
| `WallBuy_flamethrower` | `flamethrower` | 1,932 / 13 / 20 |
| `WallBuy_ashlight` | `ashlight` | 49,396 / 13 / 28 |
| `WallBuy_frag` | `frag` | 4,548 / 8 / 14 |
| `WallBuy_etool` | `etool` | 1,028 / 11 / 16 |
