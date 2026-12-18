# UPDATE 40 audit: weapon data, the stat pipeline, the Crucible, wall buys, the crate, the arms locker, the range sandbox

Checkout: `.wt/u40-00` at `cfb03e510`. Read-only; nothing run. Paths are relative to the checkout root.
Headline: **an attachment system already exists end to end** (data, compile, models, bench UI, Crucible versions, co-op, bots, ads_check). UPDATE 40 A2 is an extension of `WeaponKit`, not a new system. What is missing is everything *outside* the match: saved builds, level gating, a menu gunsmith, the wall-buy display, and drawbacks on about half the parts.

## 1. Files read (path, lines)

| File | Lines | How read |
|---|---|---|
| docs/work_orders/UPDATE_40.md | 196 | whole |
| data/gravelight/weapons.json | 3545 | schema + every row by script, sample rows whole |
| data/gravelight/weapons/attachments.json | 2956 | whole |
| data/gravelight/weapons/models.json, model_fit.json | 4151, 1341 | top-level keys only |
| data/gravelight/crucible_effects.json | 32 | whole |
| data/gravelight/crucible_rooms.json | 217 | `_doc` + map00 row |
| data/gravelight/crate.json, weapon_locker.json, range_sandbox.json | 151, 58, 21 | whole |
| data/gravelight/melee.json | 377 | `upgrade` block + keys |
| data/gravelight/muster.json | 54 | whole (by script) |
| data/gravelight/gunfeel.json | 1913 | top-level keys |
| data/gravelight/feel/index.json, feel/weapons.json | 36, 327 | whole, head |
| data/gravelight/map00.json | not counted | `wall_buy_spawns` + key list |
| gravelight/weapons/weapon_instance.gd | 279 | whole |
| gravelight/weapons/weapon_kit.gd | 595 | whole |
| gravelight/weapons/m1911_kit.gd | 266 | whole |
| gravelight/weapons/weapon_holder.gd | 4310 | 1-1040, 1255-1464, 1491-1705, 2035-2334, 3085-3110, 3225-3370, 4138-4222; rest by outline |
| gravelight/weapons/crucible_effects.gd, crucible_hit.gd | 270, 22 | 1-130, whole |
| gravelight/weapons/weapon_kit_models.gd, m1911_kit_models.gd, weapon_cosmetics.gd | 701, 395, 467 | header + function outline |
| gravelight/weapons/weapon_models.gd | 2643 | 20-62 + grep |
| gravelight/world/armorers_bench.gd, wall_buy.gd | 322, 323 | whole |
| gravelight/world/crucible.gd, mystery_crate.gd, weapon_locker.gd | 550, 857, 417 | outline + the hand-over paths |
| gravelight/world/bell_claim.gd | 46 | whole (UPDATE 39 file, read only) |
| gravelight/ui/armorers_bench_ui.gd, range_sandbox.gd | 499, 225 | header, input, outline |
| gravelight/maps/test_range/range_controls.gd | 125 | outline + `equip` |
| gravelight/player/muster.gd | 401 | whole |
| gravelight/progression/store_armory.gd | 39 | whole |
| gravelight/autoload/feel.gd, crate_manager.gd | 482, 182 | 1-140, outline |
| gravelight/autoload/profile_save.gd | 2317 | 800-990, 1529-1600 + grep |
| gravelight/net/net_match.gd | 1840 | 56-62, 470-560, 736-760, 840-905, 1240-1280 |
| Other weapon scripts (line counts only) | | arms 262, bell_dome 170, bronze_shard 65, burning_ground 55, charm_sway 89, crucible_fx 183, explosion 70, gramophone 101, grenade 39, gun_fx 76, held_presentation 82, knife_anim 90, lodestone 535, m1911_kit_models 395, projectile 144, toll_mark 90, totenglocke 865, undertow 343, undertow_chain 87, undertow_whirl 142, weapon_glb 705, weapon_shader 213, wonder_look 476, wristwatch 156 |

Commits read: `f7621c1e2` (stat), `a02ae6105` (stat + the weapon_holder / game_state / profile_save hunks).

## 2. What exists today

### 2.1 weapons.json

Top-level keys: `default_limb_mults` {head 4, neck 2, torso 1, arms 0.9, legs 0.9}, `melee` (trench_knife, etool, bowie, coal_shovel), `lethal` (frag), `tactical` (gramophone), `feel` {viewmodel_fov 54, classes}, `weapons` (33), `upgraded` (33), `recoil` {classes, weapons}, `rifle_grenade`, `flame_spread`, `burning_ground`, `ricochet`, `chain`, `sound_layer`, `crucible_tiers`.

Row fields, all 33 rows: `name, class, damage, pellets, rpm, mode, mag, reserve, reload_partial, reload_empty, per_round_reload, ads_time, sway, penetration, move_mult, falloff_start, falloff_end, falloff_min, spread_hip, spread_ads, limb_mults, wall_price, upgraded, feel`. Optional: `muster_sidearm` (3), `bolt_time` (3), `overheat_seconds`/`overheat_cooldown` (m1919), `projectile` (3), `stream` (flamethrower), `buildable` (3), `bell`, `gravity`, `harpoon`, `flavor` (4), `properties` (elmsfeuer: `chain`). Upgraded rows add `base` and `properties` (26 distinct keys, e.g. `ricochet, fire_modes, stagger, head_mult, underbarrel, armor_piercing, incendiary, frost, no_overheat, hollow_point, headshot_pop, burning_ground, chain`). **No field named tier, variant, attachment, optic, level or unlock exists on a weapon row.** `bayonet_lug` is read by code (player/close_quarters.gd:152) but no row sets it.

| id | class | wall | dmg x pellets | mag/reserve | crate tier | role |
|---|---|---|---|---|---|---|
| m1911 | pistol | 0 | 40 | 8/80 | none | start pistol (player.json start_loadout.primary); own attachment table |
| walther_p38 | pistol | 0 | 38 | 8/88 | none | muster sidearm, rank 4 |
| webley | pistol | 0 | 70 | 6/48 | none | muster sidearm, rank 8 or dossier 4 |
| luger_p08 | pistol | 0 | 38 | 8/80 | none (store dev item adds C/3) | muster sidearm, rank 14 or 4 challenges; the only store weapon item (`store_weapon_test`, dev switch) |
| kar98k | bolt | 200 | 100 | 5/50 | C | Map 0 scene wall (the WallBuy default id, wall_buy.gd:9) |
| mosin_nagant | bolt | 300 | 120 | 5/50 | C | |
| m1_garand | rifle | 600 | 105 | 8/96 | C | Map 0 scene wall |
| m1_carbine | rifle | 600 | 70 | 15/150 | C | |
| lamplighter | rifle | 700 | 70 | 15/150 | none | named M1 Carbine twin; Map 0 church tunnel wall |
| gewehr43 | rifle | 900 | 115 | 10/120 | C | Map 0 scene wall |
| sten | smg | 900 | 48 | 32/224 | C | Map 0 wall x2 (scene + json) |
| mp40 | smg | 1000 | 50 | 32/192 | C | Map 0 scene wall |
| thompson | smg | 1200 | 55 | 30/210 | B | Map 0 scene wall |
| stg44 | assault | 1200 | 65 | 30/210 | B | Map 0 scene wall |
| trench_gun | shotgun | 1500 | 40 x 8 | 6/54 | B | Map 0 scene wall |
| fg42 | assault | 1500 | 85 | 20/160 | B | Map 0 json wall x2 |
| bar | lmg | 1800 | 100 | 20/180 | B | Map 0 scene wall |
| bren | lmg | 1800 | 95 | 30/240 | B | Map 0 json wall |
| bellwether | smg | 1800 | 45 | 71/284 | none | named PPSh twin; Map 0 Salt Drift wall |
| ppsh41 | smg | 0 | 45 | 71/284 | A | crate only |
| type100 | smg | 0 | 52 | 30/240 | B | crate only |
| sawed_off | shotgun | 0 | 60 x 10 | 2/60 | B | crate only |
| springfield | sniper | 0 | 200 | 5/60 | B | crate only, scoped |
| mg42 | lmg | 0 | 90 | 125/500 | A | crate only |
| m1919 | lmg | 0 | 110 | 125/500 | A | crate only, overheats |
| ptrs41 | sniper | 0 | 1000 | 5/50 | A | crate only |
| panzerschreck | launcher | 0 | 1000 | 1/10 | A | crate only, projectile |
| flamethrower | special | 0 | 40 | 200/800 | B | crate only, stream |
| ashlight | wonder | 0 | 900 | 20/160 | A (w3) | wonder, crate |
| elmsfeuer | wonder | 0 | 1100 | 8/48 | A (w3) | wonder, crate |
| totenglocke | wonder | 0 | 3000 | 12/48 | none | wonder, buildable; **bell egg (UPDATE 39), sealed by bell_claim** |
| lodestone | wonder | 0 | 0 | 8/24 | none | wonder, buildable |
| undertow | wonder | 0 | 0 | 1/12 | none | wonder, buildable |

Class counts: smg 6, wonder 5, pistol 4, rifle 4, lmg 4, bolt 2, assault 2, shotgun 2, sniper 2, launcher 1, special 1. No boss or vehicle weapon lives in weapons.json (jet: jet_weapons.json, tank: sherman.json; not my area). Map 0 chalks: scene nodes kar98k, bar, gewehr43, m1_garand, mp40, sten, stg44, thompson, trench_gun, frag (map00.tscn); json `wall_buy_spawns` fg42 x2, bowie, lamplighter, sten, bellwether, bren.

### 2.2 The stat pipeline (WeaponInstance)

| Read | Formula | Evidence |
|---|---|---|
| `f(key)` | `data[key]` x (tier >= 2: `damage_mult` on damage, `reload_mult` on reload_partial/empty) x `_kit_stats[key]` | weapon_instance.gd:184-195 |
| `mag_size()` | kit `set.mag` else `data.mag`; x kit `scale.mag`; x tier `mag_mult` (ceil) | :150-155 |
| `reserve_max()` | same with reserve | :158-163 |
| `limb_mult(limb)` | property `head_mult` or row `limb_mults` or default; x1.5 limbs with `hollow_point`; x kit `limb` | :209-222 |
| `property(key)` | kit `props` first, then row `properties` | :47-50 |
| `draw_mult()` | kit `draw` | :82-83 |
| `falloff(dist)` | from f() keys | :199-206 |
| recoil pattern | `recoil.classes.default < class < recoil.weapons[base] < row.recoil < upgraded row.recoil`, then `WeaponKit.apply_recoil` | weapon_holder.gd:3306-3320 |
| feel | `feel.classes.default < class < base row feel < upgraded row feel < kit feel` | weapon_holder.gd:3088-3107 |
| ADS time | `f("ads_time")` x perk `ads_time_mult`, floor `gunfeel.ads.min_time` | weapon_holder.gd:4179-4185 |
| ADS zoom | feel `ads_zoom`, cached by `id + kit_sig()` | weapon_holder.gd:394-399 |
| move speed | `f("move_mult")` in `Player` target speed | weapon_holder.gd:402-404, player/player.gd:888 |
| spread | `f("spread_hip")`, `f("spread_ads")` x perk sway | weapon_holder.gd:365-379 |
| penetration | `data.penetration + property("kit_penetration")` | weapon_holder.gd:1362 |
| damage per hit | `f("damage") x falloff x limb_mult` (x perk head mult), then x `PerkManager.shot_mult` | weapon_holder.gd:1405, :987-999 |
| sprint reload | `property("sprint_reload")` else movement.json | weapon_holder.gd:429-438 |

Crucible tiers: `tier` 0 base, 1 = the `_up` row, 2/3 = same row scaled by `crucible_tiers` [{tier 2, " II", damage 1.5, mag 1.25, reserve 1.25, reload 0.9}, {tier 3, " III", 2.0, 1.5, 1.5, 0.8}] (weapon_instance.gd:104-123). Prices: economy.json `crucible_upgrade` 5000, `crucible_upgrade_tiers` {2: 7500, 3: 10000}. Tier effects (f7621c1e2): crucible_effects.json tiers `""`, Ember [burn], Storm [burn, shock], Wild [burn, shock, freeze, blast, turn]; rolled on the host per confirmed hit, per-shooter cooldowns (crucible_effects.gd:24-96, crucible_hit.gd:6-11); keyed on `w.tier` and `w.upgraded` only, never on the kit.

### 2.3 Attachments (WeaponKit, T-068 / T-074)

- Data: data/gravelight/weapons/attachments.json. `slot_ids` = mag, barrel, sights, grip, ammo; one option per slot. `classes` (pistol, smg, assault like smg, rifle, bolt, sniper like bolt, shotgun, lmg, launcher, special) + per-weapon `weapons` overrides (null removes, dict merges); `m1911` has `own_table`. Wonder weapons, melee and the gramophone carry a `refuse` line.
- Option keys: `name, price, desc, stats{f-key: mult}, scale{mag,reserve}, set{mag,reserve}, limb{}, recoil{v,h,h_swing,punch,recover}, feel{}, draw, props{}, requires_power, locked_text, model (+ r,w,len,ext,band,scope,hide_mag,replace_legs), flash, glow, tip, upgraded{}`. Example: smg `mag.drum` price 2250, scale mag 2.2 / reserve 1.4, stats reload x1.4, ads_time x1.25, move_mult x0.96, draw 1.15.
- Props the code reads: `suppressed, kit_slow, kit_flare, kit_ignite, kit_penetration, sprint_reload, reach`.
- Options per class (mag/barrel/sights/grip/ammo): pistol 1/2/1/1/2, smg 2/3/2/2/3, rifle 1/3/2/3/3, bolt 1/3/2/3/3, shotgun 2/2/2/3/3, lmg 1/2/2/3/4, launcher 1/1/2/2/2, special 1/1/0/2/1. Prices 500 to 3000 Scrip.
- Already present from the A2 list: scopes (rifle, bolt, assault "Vampir", sniper 8x), iron-sight variants (radium, aperture, bead, AA ring, ranging, raised target), muzzle devices (compensator, suppressor, flash hider, choke, brake), barrels (long, match, heavy), stock / grip / sling / bipod (all inside the one `grip` slot), magazines and drums, ammunition types (hollow-point, AP, incendiary, tracer, magnum, dragon's breath, HEAT, napalm), and one Nachtglas experimental part with an effect (`ammo.nachtglas`: +20 to 25% damage, `kit_slow`, `requires_power`, refused by Jakub via `companion_refuses`).
- Missing from the A2 list: a bayonet (melee.json `upgrade.bayonet.enabled` false, "no bayonet model in the repo"); separate slots for optic vs irons, muzzle vs barrel, stock vs grip vs sling vs bipod.
- Crucible version: every option has an `upgraded` block (own name and text); numbers it leaves out are derived with `upgrade_boost` 1.35 (benefits x1.35, drawbacks to 60%) (weapon_kit.gd:236-271).
- Class `WeaponKit` (weapon_kit.gd): `table/accepts/refusal/slot_order/options/option_def/variant/price/compile/apply_recoil/check/install/held/gun_of/companion_accepts/encode/decode/copy/from_build/sight_stock_builds/signature/describe/stats/on_hit/suppressed_sound`. `stats()` returns six 0..1 bars (damage, range, recoil, ads, mobility, capacity) with an optional preview slot/option (:531-563).
- Instance state: `WeaponInstance.kit` (slot -> option), `finish`, `_kit_mods` (:21-24).
- Models: `WeaponKitModels.dress` builds every part procedurally from the option's `model` key against the gun's markers (weapon_kit_models.gd:57; called at weapon_models.gd:79 and weapon_glb.gd:337); the M1911 has hand-fitted parts (m1911_kit_models.gd:158). Shown in first person, on the third-person `RemoteBody` gun (player/remote_body.gd:702, :760) and in the bench close-up. A scope moves SightPoint / FrontSight so the ADS pose aims through it.
- Bench: `ArmorersBench` (world/armorers_bench.gd) in the map 00, 01, 02 and 04a scenes (04b-d scenes hold none); `buy(player, slot, option)` (:183), `options_for` (:222), `options_for_gun` (:227), `buy_for` host RPC (:166), console `kit` (:249). UI `ArmorersBenchUI` (ui/armorers_bench_ui.gd): the gun in a SubViewport with an **automatic** orbit, slot tabs, option list, six stat bars with green/red preview, BUY; mouse, keyboard (Q/E) and pad (LB/RB, X).
- M1911-only meta (m1911_kit.gd): five kill-gated finishes (`finishes.rows`, 25 to 1000 kills) and the **Loadout Pick** (`loadout_pick`: 75 kills, choices `mag:extended` or `grip:checkered`), profile keys `equipped.m1911_finish`, `equipped.m1911_pick`; set in ui/menu_muster.gd:424-429 and ui/menu_settings.gd:243-253.

### 2.4 Start kit (the Muster, T-079)

`Muster` (player/muster.gd): per survivor `{pistol, habits[]}` in `profile.muster`; 4 sidearms (m1911 rank 1, walther_p38 rank 4, webley rank 8, luger_p08 rank 14) and 12 Field Habits, 1/2/3 slots at rank 1/10/25. `begin_match` (:316) returns empty under Classic Rules (:318); `start_pistol` (:346); `apply_start_kit` (:390); host `sanitize_kits` (:302, "the host trusts the peer's rank"). `WeaponHolder._set_start_loadout` (weapon_holder.gd:166-177) builds one pistol, trench knife, 2 frags; `max_slots()` = player.json `weapon_slots` 2 via PerkManager (:233).

### 2.5 Weapon progression already in the profile (CURRENT_VERSION 6, profile_save.gd:8)

`weapon_kills{base}`, `weapon_xp{base}`, `weapon_challenges{base:{headshots,crawlers,upgraded,set_piece}}`, `weapon_cosmetics{base:{camo,charm,stamp}}`. `weapon_level(id)` = 1..30 from progression.json `weapon_levels` {xp_kill 10, xp_headshot 15, base 500, linear 150, max_level 30} (profile_save.gd:871-877; `_weapon_kill` :1569). Kill camos at 100/250/500/1000/2000 kills, class mastery camos, Nachtglas meta camo, challenge camos, charms, stamps, the kill tally on the gun (`weapon_entry` :941; applied at weapon_holder.gd:2079-2087). **Weapon level currently unlocks nothing.** XP source is kills only (no boss damage, no rounds survived).

### 2.6 Wall buy, crate, locker, sandbox

- `WallBuy` (world/wall_buy.gd): `weapon_id` export; modes frag / melee / ammo / buy; buy = `player.weapons.give_weapon(weapon_id)` + `GLBus.weapon_acquired(pid, id, &"wall")` (:161-164); ammo price = wall_price x 0.5, upgraded 4500 (:28-33). Shows a chalk silhouette (`WeaponModels.build_chalk`) and a mounted **plain** gun `WeaponModels.build(weapon_id, false, &"")` (:263). `spawn_all` builds json rows (:62).
- Crate: `CrateManager.pool()` = crate.json pool + `StoreArmory.host_rows` (crate_manager.gd:30-35); cost 950; `MysteryCrate._give` = `give_weapon(_result)` (mystery_crate.gd:714-719).
- Arms locker (T-263): one compartment per player, **match only, never the profile** (`_stored` static, weapon_locker.gd:31); stores a `net_entry` so tier, kit, finish, ammo survive; 500 Scrip to store, 0 to take; has no UI script of its own (prompt + card only).
- Range sandbox (a02ae6105): ui/range_sandbox.gd + maps/test_range/range_controls.gd; offline test_range only; pickers for survivor, ability, gun + Crucible tier (`equip`, :89-115), damage multiplier, money, enemy spawns. **No attachment picker.** The range has wall buys and a Crucible (tools_src/gen_test_range.gd:164-167); an ArmorersBench there: not found by grep.

## 3. How it is wired

| Event | Path | Authority |
|---|---|---|
| Match start | `MapRoot` -> `Muster.begin_match` -> `WeaponHolder.setup` -> `_set_start_loadout` -> `_apply_profile_kit` -> `M1911Kit.apply_start` (local human only) | each peer builds its own holder; kits sent at join and cleaned by the host |
| Wall / crate purchase | Interactable on the host: `try_purchase` then `give_weapon`; on a puppet holder `_forward_op(&"give_weapon")` sends the op to the owner (weapon_holder.gd:597-602; net_match.gd INV_OPS :56) | host decides and charges; owner's real holder also runs the op |
| Bench purchase | client UI -> `Net.session.request_call(bench, &"buy_for")` (armorers_bench.gd:194-200) -> host `buy` -> `Economy.spend` -> `fit_attachment` -> forwarded to owner | host |
| Crucible | host `interact` reads `w.kit`, `w.finish` (crucible.gd:433-434), `_forge` mirrored, `_take` = `give_weapon(id, tier)` + `set_kit` (:511-514) | host |
| Inventory replication | owner sends `to_net()` on a structural change or every 0.5 s of ammo change (net_match.gd:1245-1257); entry = `[id, mag, reserve, fire_mode, ub_on, ub_ammo, tier, kit list, finish]` (weapon_holder.gd:692-694); host `on_inventory` applies and rebroadcasts (:476-481) | **the owner is trusted**: `apply_net` only checks the id exists, clamps tier, and drops parts the gun does not take (weapon_holder.gd:698-727) |
| Damage | the shooter's machine computes it (`_trace`), a client reports via `send_hit`; host `on_hit` checks plausibility and clamps to net.json `hit_validate.max_damage_per_hit` 200000 (net_match.gd:503-511) | client computes, host bounds |
| Crucible tier effects | host only (`Net.is_authority()` in crucible_hit.gd:9) | host |
| Feel presets | `GLFeel` writes leaves **in place** into the weapons table (autoload/feel.gd header, TABLES :28); `WeaponHolder.refresh_feel` on `GLFeel.changed` | local; online the host's preset |

Composition with GLFeel: Heavy writes `weapons.weapons.<id>.ads_time` and feel keys on the row; the kit multiplies whatever the row holds, so **attachment multipliers compose with Classic and Heavy without new code**. Kit `feel` keys are absolute overrides (e.g. scope `ads_zoom` 0.45), so they win over a preset's value for that key.

Test and headless seams: `WeaponKit.from_build("mp40:mag=drum,sights=radium")` (weapon_kit.gd:463); `WeaponKit.reload()` / `M1911Kit.reload()` / `Muster.reload()`; `ArmorersBench.buy` without UI (interact returns early headless, :157); console `kit free <slot> <option>`; `WeaponHolder.camo_override`; `ProfileSave` keeps headless runs off the real save (T-389, test_u28_profile_guard.gd).

## 4. The work order against what exists

| Clause | Exists? | Evidence | What must be added |
|---|---|---|---|
| A2 every weapon has its own level | Yes (1..30, kills only) | profile_save.gd:871-877, :1569; progression.json `weapon_levels` | XP from boss damage and rounds survived with it; decide the cap; host-recorded source (A5) |
| A2 levels unlock attachments | No | no `level`/`unlock` key in attachments.json | an unlock key per option (e.g. `"level": N`) + `WeaponKit.unlocked(of, slot, option, profile)`; decide whether the in-match bench obeys it |
| A2 optics, irons, muzzle, barrel, stock, grip, sling, bipod, magazines, ammo | Mostly, in 5 slots | attachments.json classes; §2.3 | split slots or keep 5 (see §7); fill thin classes (pistol 7 options, special 5) |
| A2 bayonet | Hook only | melee.json `upgrade.bayonet.enabled` false; close_quarters.gd:136-153; takedowns.gd:592 | weapons.json `melee.bayonet`, `bayonet_lug` on rows, a model, a slot or option |
| A2 Nachtglas experimental parts with an effect | One (`ammo.nachtglas`) | attachments.json:183-216; weapon_kit.gd:570-581 | a small set more; each needs a `props` flag read by code (pattern: `kit_slow`, `kit_flare`, `kit_ignite`) |
| A2 every attachment is a trade-off | **About half are pure upside** | e.g. radium sights (ads_time 0.8 only), hollow-points, checkered grips, stripper pouch, foregrip, compensator, cheek pad, AP; drawbacks exist on drum, scope, long barrel, bipod, suppressor, heavy barrel | a drawback on each (data only; `stats`, `recoil`, `scale`, `draw`); today the Scrip price is the only cost |
| A2 model every attachment, first and third person, menus | First, third, bench: yes (procedural) | weapon_kit_models.gd header; remote_body.gd:702 | UPDATE 39 section 1 pipeline for higher-detail parts; parts with no model today: stripper, speedloader, ranging sight, launcher slings, flamethrower harness and tanks, ready-rack, several `"model": ""` overrides |
| A2 shown on the wall buy | No | wall_buy.gd:263 builds the plain gun | pass a `look_d` for the local player's saved build (local-only presentation) |
| A2 gunsmith screen in the menu, rotate, stat bars, sight preview | In-match bench UI only; auto-orbit; no sight preview | armorers_bench_ui.gd:1-9, :296-305 | a menu screen reusing `WeaponKit.stats`, `WeaponModels.build(..., look_d)`, `MenuModelView` (ui/menu_muster.gd header); manual rotate; an ADS picture preview |
| A2 a gun bought in a match arrives with my saved build | No; pinned the other way | weapon_kit.gd:12-13; test_weapon_kit.gd:258-265 ("the new gun comes plain") | saved builds in the profile + one hook in `give_weapon` (see §5); update that test |
| A2 attachments work with the Crucible | Yes | crucible.gd:433-436, :511-514; test_weapon_kit.gd:188, :215; test_m1911_kit.gd:150, :177 | nothing for carry-over; new options need an `upgraded` block (name and text at least) |
| A2 attachments work with the tier effects | Yes by construction (effects key on tier only) | crucible_effects.gd:54-66 | a test that a kitted tier-1..3 gun still rolls effects; check `kit_ignite` + Ember burn do not stack past intent |
| A2 ads_check every weapon x every sight x 3 FOVs | Yes | tools/ads_check.sh (`--fovs=65,80,110`, `--u25`); WeaponKit.sight_stock_builds (weapon_kit.gd:488); test_weapon_kit.gd:378 | new sight options are picked up automatically if they sit in the `sights` slot; a new optic slot needs `sight_stock_builds` extended |
| A2 camo and wear tied to mastery | Camos, charms, stamps, tally: yes; wear: no | profile_save.gd:812-941; weapon_cosmetics.gd | "wear" look; mastery challenges beyond the four counters |
| A1 limited low-power starting weapon list | Yes: 4 sidearms | muster.json `pistols`; test_muster.gd:79 "sidearms are sidegrades at round one" | whether the list grows beyond pistols (see §7) |
| A1 a loadout applied at spawn; bots get loadouts | Humans yes; bots none | muster.gd:314-329; weapon_holder.gd:181-184 (`_muster_pid` 0 for bots) | named multiple loadouts; bot kits (host-side) |
| A8 field workshop bench, refit mid-match for Scrip | **Yes, this is the Armorer's Bench** | armorers_bench.gd; attachments.json prices | only the "rare parts found in the world" half is new: a gate like `requires_power` (weapon_kit.gd:352) keyed on a found-part flag |
| A8 a gun with a history / tally / name | Tally marks exist | weapon_cosmetics.gd:66, :247; `weapon_entry.tally` | per-weapon record and name in the profile (not my area) |
| Rule 3 Classic Rules off-switch | Muster and store weapons: yes. **M1911 Loadout Pick: no** | muster.gd:318; store_armory.gd:17; no `classic` anywhere in gravelight/weapons or armorers_bench.gd; weapon_holder.gd:189-192 applies the pick unconditionally | gate every saved-build application on `Muster.classic_rules()`; decide the bench under Classic (it is match economy, pre-dates Part A) |

## 5. Extension points

1. **Unlock gating**: add `level` (and for world parts `requires_flag`) to option rows; one pure function beside `WeaponKit.check` (weapon_kit.gd:343) returning a new reason code; `REASONS` (:33) gets the text. `ArmorersBench.options_for_gun` (:227) already surfaces `reason` per row to the UI, bots and map marks.
2. **Saved builds**: profile key e.g. `weapon_builds{base: ["mag:drum", ...]}` in `WeaponKit.encode` shape, read through `WeaponKit.decode(list, of)` (already drops parts the gun does not take, :441). Bump `CURRENT_VERSION` 6 -> 7 with a `_migrate_to_7` that folds `equipped.m1911_pick` into it (the lead's save design decides).
3. **A gun arrives with the build**: in `WeaponHolder.give_weapon` right after `WeaponInstance.create` (weapon_holder.gd:460), mirroring `_apply_profile_kit` (:189): only on the owner's real holder (`not mirror`, local human), so wall, crate, bell claim and sandbox all pass through one place and the result reaches the host through the existing `to_net` snapshot (kit is in `net_signature`, :753). Bots: host side, same hook, from a data table.
4. **More slots**: `slot_ids` + `slots` in attachments.json; `compile` iterates `slot_order(of)` so new slots need no compile change; `WeaponKitModels._part(b, slot)` / `dress` (weapon_kit_models.gd:49-57) and `sight_stock_builds` (:488-503, hard-codes `sights` and `grip`) do.
5. **New effect parts**: a `props` flag + a branch in `WeaponKit.on_hit` (:570) or a read at the use site (`property("kit_...")`). Host/client note: `on_hit` runs on the shooter's machine and calls `z.apply_frost` / `z.ignite` on what may be a puppet (how those forward to the host: not verified here; `on_zombie_effect` exists at net_match.gd:552).
6. **Menu gunsmith**: `WeaponKit.stats(w, slot, option)` for the bars, `WeaponKit.from_build` for a gun without a player, `WeaponModels.build(id, up, camo, WeaponKitModels.look_of(w))` for the model, `WeaponHolder.sight_marks_camera` / `project_offset_px` (weapon_holder.gd:2307-2323) for a sight preview. `ArmorersBenchUI._pistol()` binds to `WeaponKit.gun_of(player)`; a menu version needs a weapon source that is not a Player.
7. **Wall-buy display**: `WallBuy._gun_model` (:261) takes no look; add the local build's `look_d`. Chalk outline (`build_chalk`) stays the base silhouette (readability, navmesh and prompts untouched).
8. **Weapon XP sources**: `ProfileSave._weapon_kill` (:1569) holds XP in `cur_match["weapon_xp"]`, committed in `finish_match` (:1729); add boss-damage and rounds-with-it there.
9. **Sandbox**: add a build row to `range_controls.equip` (:89) using `WeaponKit.from_build`-style input; the sandbox is the natural gunsmith test bed and a practice map (`no_progress_maps`), so it cannot farm XP.
10. **Bench as the A8 workshop**: `ArmorersBench.buy` already charges per part and is used by bots (bots/bot_economy.gd:610, bot_tasks.gd:161, bot_mark_task.gd:459). A "refit to my saved build [sum]" action is one loop over `buy`.

## 6. Hazards

| Hazard | Detail |
|---|---|
| UPDATE 39 state | In this repository's refs `master` is `f2ad7d82f` "Merge One Front and Ethan's Crossroads playtest fixes into master" (2026-12-17 21:44), 7 commits ahead of this checkout, and this checkout's HEAD is its ancestor. None of the 7 touch the files in §1 (`git diff --stat HEAD master` over them is empty). Whether UPDATE 39 is finished and pushed: not verified. The lead should re-check section 0's branch choice. |
| Bell egg files | `bell_claim.gd` is called from `WeaponHolder.give_weapon` (:450), `give_instance` (:479), `apply_net` (:704), `WeaponKit.companion_accepts` (weapon_kit.gd:417), `Crucible._take` (crucible.gd:508); `net_match.on_hit` has a `bell_stage` branch (:512-519). The build hook in §5.3 sits in the same function as the bell permit check: add after it, change nothing in it. `totenglocke` already refuses attachments (attachments.json:2903); keep it so. |
| map00.json / joined map | Adding a chalk or a bench spot on Map 0 means `wall_buy_spawns` in map00.json or the map generators. A2 and A8 need neither if the existing bench is the workshop. A world-found rare part needs a placed pickup on the map: that touches map data (leave for after UPDATE 39, or place on the Kaltenbrunn / Totenhafen side first). |
| perk_layout.json | Not needed by anything in this area. |
| Net authority | Kits ride in the owner's inventory snapshot and the host only checks that the part exists for that gun (`decode`). A level gate enforced only on the owner is advisory; a modified client can claim any part and any damage up to 200000 per hit. Same trust level as rank today ("the host trusts the peer's rank", muster.gd:301). If the order's "not trusted from a client" is to cover unlocks, the host needs each peer's unlock set at join (the `Net._rpc_kits` path) and must filter in `apply_net`. |
| Rule 1 (never overpowered) | Stacking five pure-upside parts for free at every wall buy removes 3000 to 9000 Scrip of bench spend per gun. Nachtglas ammo is +20 to 25% damage with no drawback but its price and the power gate. Upgraded parts shrink drawbacks to 60% (weapon_kit.gd:268-271), so a trade-off fades after the Crucible by design. |
| Rule 3 gap today | The M1911 Loadout Pick and finish apply under Classic Rules (weapon_holder.gd:189-192; no Classic check in m1911_kit.gd). Small today, but the saved-build hook must not copy that. |
| Pinned tests | test_weapon_kit.gd:46 (`m1911 table is unchanged`), :107 (`prices per class and overrides`), :258 (new gun comes plain), test_m1911_kit.gd:36 (prices), :277 (Loadout Pick choices) will fail on purpose-changes: edit them deliberately, in the same commit. |
| The real profile | New profile keys go through ProfileSave only; headless runs are kept off the owner's save (T-389). `M1911Kit._equip` saves the profile directly (m1911_kit.gd:249-253): any new setter must follow the same guard path. |
| Performance | `_rebuild_gun` is a measured site (`BotProf gun.rebuild`, weapon_holder.gd:2036-2038). `WeaponModels._templates` caches one built model per `id|up|camo|kit signature` and never evicts (weapon_models.gd:29-41): a menu gunsmith that previews every combination grows it without bound; preview with a bounded cache or free on close. Each new template is a full build on first use (a hitch on first wall buy with a build: prebuild at match start). |
| Web build | No `has_feature("web")` branch in gravelight/weapons, the bench or ProfileSave (grep). SubViewport model previews and procedural part building on web: not verified. |
| GLFeel | The unit runner boots Classic; Heavy rewrites `ads_time` on 22+ rows. Trade-off numbers tuned under one preset shift under the other (a x1.25 ADS drum is +0.05 s on a Heavy SMG, +0.045 s Classic). `GLFeel.deviates()` makes a match practice: a tuning panel must not be the way attachments are tested for progression. |
| Kit feel overrides | `feel` keys in a kit are absolute, not multipliers (weapon_holder.gd:3105-3106): two parts that both set `ads_zoom` or `flash_light` do not combine, the later slot wins (`compile` merge order = slot order). More slots make this easier to hit. |
| Egg guard | test_u11_egg_guard.gd pins the quest files only (tools_src/egg_guard.gd digest). Weapon and attachment data are outside it; whether the digest includes weapon ids named by quest rewards: not verified. |
| Last stand / respawn | `enter_last_stand` creates a fresh plain pistol when none is held (:625-628) and `reset_loadout` rebuilds the start kit (:671-679): decide whether a saved build re-applies there (it would be a free refit each respawn). |

Process note: besides log / show / diff I ran three other read-only git queries on this checkout (`branch --list`, `rev-list --count`, `merge-base --is-ancestor`) to establish the UPDATE 39 row above. Nothing was changed.

## 7. "You decide" inputs

| Call | Options | Recommendation (one reason) |
|---|---|---|
| How loadout guns meet the match economy | (a) saved build arrives free on every purchase; (b) arrives, each part auto-charged in Scrip; (c) nothing arrives, the bench gets a one-press "fit my build [sum]"; (d) parts flagged as sidegrades arrive free, the rest stay bench purchases with the one-press refit | **(d)**: the order's default is honoured for trade-off parts while the bench, its Scrip sink and the power-gated Nachtglas parts keep mattering after round 10. |
| Does the in-match bench obey weapon-level unlocks | (a) yes, locked parts greyed; (b) no, the bench sells everything for Scrip as today, levels only decide what a saved build may hold | **(b)**: a new player in a max-level squad can still buy any part, so rule 1's "a brand-new player still matters" holds and bots need no profile. |
| Slot model | (a) keep 5 slots, add options; (b) split to optic / irons / muzzle / barrel / stock / grip-sling-bipod / mag / ammo / bayonet | **(a) plus one new `lug` slot for the bayonet**: five exclusive slots already force trade-offs between parts, every model fitter, the net entry, ads_check and the bots are built on them. |
| Trade-off pass on existing parts | (a) add a drawback to every pure-upside option; (b) leave bench-only parts as paid upgrades and require drawbacks only on parts a saved build may carry | **(b)**: it changes no number an existing soak measured and gives the `loadout` flag in (d) a clear meaning. |
| Starting weapon list (A1) | (a) the four sidearms only; (b) add a few low-tier long guns (kar98k 200, mosin 300) as late unlocks with cut reserve | **(a)**, extended by saved builds on the sidearm: test_muster.gd:79 already proves these are sidegrades at round 1, and a free Kar98k deletes the first wall buy. |
| Classic Rules and attachments | (a) saved builds off, bench stays; (b) both off | **(a)**: the bench is match economy that pre-dates Part A (and the locker's doc makes the same split), while everything from the profile goes off. |
| Field workshop (A8) | (a) count the existing Armorer's Bench and add world-found parts; (b) build a second bench type | **(a)**: rebuilding it breaks section 0, and the new content is the found parts. |
| Weapon level cap and XP sources | keep 30 / raise; kills only / add boss damage and rounds | Keep 30 and add the two sources at low weight: the curve (500 + 150 per level) is already tested (test_progression_u22.gd, not read in detail). |
| Upgraded parts shrinking drawbacks | keep 0.6 / set to 1.0 | Keep: it is the Crucible's reward and is paid for in Scrip in the match. |

## 8. Tests and smokes

Covering this area now (gravelight/tests/unit): test_weapon_kit (16 tests: tables, refusals, prices, slot exclusivity, stats, Crucible carry, Jakub, campaign and co-op carry, swap loses kit, bench buy, sling, models for every option on every gun, scope sight line, ads_check coverage), test_m1911_kit (19), test_weapon_locker (18), test_muster (18), test_crate (7), test_crucible_effects, test_crucible_control, test_crucible_fx, test_crucible_rooms, test_u28_crucible, test_bot_crucible_tiers, test_upgrades, test_weapons, test_gunfeel, test_ads_alignment, test_ads_sight_geometry, test_u28_wallbuys, test_t412_bowie_knife, test_u30_store (store weapon -> crate, client cannot bring one), test_range_character, test_reload_sprint, test_u25_gun_layers, test_online, test_coop. Smokes and tools (gravelight/tools_src): smoke_crucible_rounds, smoke_crucible_online, smoke_range_sandbox, smoke_weapon_locker, smoke_muster, smoke_weapon_bar, smoke_weapon_grips, smoke_late_kit; ads_check (+ tools/ads_check.sh), kit_shots, bench_shots, vm_shots, crate_shots, shots_range.

New ones the order needs here (section 10 wording in brackets):
- unit: an option's unlock level against a profile, and the reason code [levelling a weapon and unlocking an attachment];
- unit: a saved build round-trips the profile, drops unknown parts, migrates from v6 (`m1911_pick`) [a save migrated];
- unit: `give_weapon` applies the build on the owner's holder only; not on a mirror, not for a bot without a kit, not under Classic Rules; ammo consistent after `install`;
- unit: wall buy, crate, Crucible (tiers 1 to 3) and locker each keep or apply the build as decided; replace test_weapon_kit.gd:258's last assertion;
- unit: every option a saved build may carry has at least one drawback (data lint), and every new option has an `upgraded` name;
- unit: a kitted tier-3 gun still rolls Crucible effects on the host; `kit_ignite` with Ember;
- unit: `apply_net` rejects parts above the sender's unlock set (if the host-filter option is taken);
- smoke: buy a gun at a Map 0 chalk with a saved build and read the kit in the match [fitting an attachment and seeing it in a match]; a two-peer variant where the client's build shows on the host's puppet;
- ads_check `--u25 --headless` over the grown `sight_stock_builds` list (every new sight, 65 / 80 / 110, Classic and Heavy);
- balance soak input: bots with and without full builds (needs the bot-kit table).

## 9. Open questions for the lead

1. `master` in this repository already holds a "Merge One Front ... into master" commit made today. Is UPDATE 39 done, and should UPDATE 40 branch from `master` instead of this tip?
2. Does "stats are recorded by the host, not trusted from a client" extend to unlock state (weapon levels, attachment unlocks)? If yes the host needs each peer's unlock set at join and a filter in `apply_net`; if no, a level gate is client-side only, like rank today.
3. Is the M1911 Loadout Pick applying under Classic Rules intended, or a bug to fix while adding saved builds?
4. Should the existing M1911 finishes and Loadout Pick fold into the new build system (one screen), or stay as they are beside it?
5. Do bots get attachment builds from a data table, or keep buying at the bench as they do now (bot_economy.gd:610)?
6. The order asks for attachments "on the wall buy": every player sees their own build on the chalk (local-only presentation), or one shared look?
7. For "rare parts that can only be found in the world": is a pickup on the Map 0 side acceptable before UPDATE 39 settles, given it means map data?
