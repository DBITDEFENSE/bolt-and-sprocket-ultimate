# UPDATE 25 audit, part C2: §7 perk and UI hooks, §8 tuning (config, panel, gym), tooling for §9 / §10, assets

Read-only audit of branch `u25-lead` (c1896e42; game code and data identical to master 66b809a2), 2026-11-30. Paths are relative to the
repo root. `file:function:line` are today's lines. Nothing was run rendered; nothing was changed.
Shorthand: `player.gd` = `gravelight/player/player.gd`, `weapon_holder.gd` = `gravelight/weapons/weapon_holder.gd`,
`hud.gd` = `gravelight/ui/hud.gd`, `settings.gd` = `gravelight/autoload/settings.gd`, `net.gd` =
`gravelight/autoload/net.gd`; `tools_src/x` = `gravelight/tools_src/x`, except the root tools `tools_src/ai_soak.*`,
`tools_src/soak_dummy.gd`, `tools_src/capture.*` and `tools_src/blender/arms/make_arms.py`; `test_*.gd` =
`gravelight/tests/unit/test_*.gd`.
Verdicts: **keep** (leave it), **tune** (data only), **extend** (add to the existing function), **build** (new).

Contents: 1 audit table · 2 proposals (presets, panel gate, keys, gym, silhouettes, perk keys) · 3 collision map ·
4 open questions and surprises · 5 appendix (readers and caches, tests that pin things).

---

## 1. Audit table

### 1a. §7 perk hooks

How a perk effect works today: `data/gravelight/perks.json` `perks.<id>.effects` (+ `tiers."2".."4".effects`, merged
over the base by `PerkManager.effects_for`, `gravelight/autoload/perk_manager.gd:615`, cached in `_fx_cache`). A call
site asks `PerkManager.stat(pid, key, default)` (`perk_manager.gd:186`: the LAST owned perk that has the key wins) or
`stat_max` (`:200`, the largest). Tier marks and limits: `perks.json` `upgrades` (lines 646-672: `max_tier` 4,
`min_round` 8/15/15, `permanent_tier` 4). A second modifier source exists beside perks: Field Habits,
`Muster.mult(pid, key)` (`gravelight/player/muster.gd:370`; keys in use: `sprint_duration_mult`, `regen_delay_mult`,
`revive_time_mult`, `ammo_price_mult`).

| Item | Exists today (file:function:line, value, data key) | Target (§7) | Verdict | Notes and risks |
|---|---|---|---|---|
| Perks change sprint speed | `player.gd:_update_movement:648` `target_speed *= ... PerkManager.stat(pid,"move_speed_mult",1.0)`; bots `bots/bot_move_adapter.gd:729`. Marathon `move_speed_mult` 1.1 (II 1.13); revive / dodge boosts multiply inside `stat()` (`perk_manager.gd:193`) | exists | keep | A Heavy preset moves the base (4.5 → 4.8 walk); the multiplier rides on top unchanged. |
| Perks change stamina | `player.gd:844-855`: `unlimited_sprint` (Marathon base, `perks.json:186`) skips the drain; cap `player.json sprint_duration` 4.0 x `Muster.mult(sprint_duration_mult)`; refill wait `sprint_recharge_delay` 1.5; refill rate `delta * 1.5` is a literal (`:855`) | "Marathon: more stamina" | keep | Marathon already gives unlimited sprint at tier I: "more stamina" is met and cannot be raised. The literal 1.5 refill rate is a §2 straggler (C1's file). If the shove spends stamina, an unlimited-sprint player still has a `_stamina` pool: the shove must read its own key (next row), not `unlimited_sprint`. |
| Marathon: shove costs no stamina | nothing (no shove) | new effect key | build | Add `"shove_stamina_mult": 0.0` to `marathon_malt.effects` (`perks.json:185`); §6's shove reads `stat(pid,"shove_stamina_mult",1.0)`. Only Marathon carries the key, so `stat()`'s last-wins rule is safe. |
| Marathon: dive ends in a faster get-up | nothing (no dive) | new effect key | build | `"dive_getup_mult"` in `marathon_malt.effects` (+ optional smaller values in tiers 2-4; a tier value replaces the base value, `effects_for:623`). §2's dive reads `stat(pid,"dive_getup_mult",1.0)`. |
| Blastproof: dive from height makes a shockwave | Slide shockwave only: `player.gd:_start_slide:1884-1893` (`slide_shockwave_damage` 450, `slide_shockwave_radius` 3.3; tiers II 675, III `slide_shockwave_round_mult` 0.6 + stagger + 3.8 m, IV `slide_shockwave_mult` 2.0, 5 m, crawlers) through `PerkManager.slide_shock_damage` (`:1255`) and `slide_hit` (`:1264`) | BO1 nod on a dive landing | extend | Cheapest: the dive landing runs the same block as `_start_slide` 1884-1893 with new keys `dive_shockwave_damage` / `dive_shockwave_radius` / `dive_shockwave_min_fall_m` in `blastproof_bock.effects`, passed through `slide_shock_damage()` and `slide_hit()` so tiers II-IV scale it with no new tier keys. Proc for the HUD cap: `PerkManager.note_proc(pid,&"blastproof_bock",&"dive_shock")` (`:884`). Host decides the damage (`take_damage` on the host; the slide's block already runs where the player lives: check how it reaches the host for a client, same path). |
| Blastproof: dive takes no fall damage | `perks.json:318` `"fall_damage_immune": true` is declared and its desc says "a long fall can't hurt you", but **no code reads it and the game has no player fall damage at all** (grep `fall_damage` in `gravelight/`, `core/`: only the doc comment `perk_manager.gd:7`). Landing: `player.gd:_on_landed:860-887` does shake, head dip, speed loss only | "fall damage rules apply ... unless a perk says otherwise" | build (in §2) | §2 must build fall damage before this hook means anything. The reader then is `stat(pid,"fall_damage_immune",false)`; Skyhook's `safe_landing` (`perks.json:425`, read at `player.gd:863`) should count too. New fall damage changes difficulty on maps with drops (Kaltenbrunn headframe, Totenhafen quay, the Kranich wing): soak it, and bots need the same nav guards. |
| Trigger Tonic: reload speed | `player.gd:reload_mult:2548-2549` → `weapon_holder.gd:1402, 1446`; bots `bots/bot_aim.gd:1071`. `reload_time_mult` 0.45 (II 0.4) | exists | keep | |
| Twin Barrel: fire rate | `weapon_holder.gd:_fire:904` `rpm * stat("fire_rate_mult")`; bots `bot_aim.gd:630`. 1.5 (II 1.6, + `recoil_mult` 0.7 at `weapon_holder.gd:2826`) | exists | keep | Twin Barrel II's `recoil_mult` scales `crouch_k` in the recoil pattern (`:2826`): §4's new recoil profiles must keep reading it. |
| Hawkeye Brandy: faster ADS | `weapon_holder.gd:tick:773` and bot presentation `:3154`: `ads_time = max(0.05, w.f("ads_time",0.25) * stat("ads_time_mult",1.0))`; `hawkeye_brandy.effects.ads_time_mult` 0.7 (`perks.json:232`), `sway_mult` 0.45 (read at `weapon_holder.gd:333, 2437`) | "faster ADS" | keep | Already there, same at every tier. Lowering it per tier would change an existing effect: don't. §4 must keep both reads when ADS moves onto a spring / new curve. |
| Packmule Porter: third slot | `weapon_holder.gd:max_slots:211-212` `stat("weapon_slots", player.json weapon_slots = 2)`; `enforce_slot_limit:287`; `packmule_porter.effects.weapon_slots` 3 (`perks.json:274`) | exists | keep | The weapon bar reads `max_slots()` for the empty third box. |
| Ironhide Stout: tougher body shield | nothing (no shield). Ironhide today: `max_health` 275 / 330, iron skin, last stand (`perk_manager.gd:filter_hit:1042-1074`) | new effect key | build | `"shield_health_mult"` in `ironhide_stout.effects` and tiers; §6 reads `stat(pid,"shield_health_mult",1.0)` on the host when the grab starts. |
| Tiers I-IV scale the new effects | `effects_for` merges tiers 2..n over the base (`:615-625`); test `test_perk_tiers.gd:48` wants every tier to add at least one key the base lacks (already true for all 13) | scale the new keys | tune | Put the base value in `effects`, stronger values in `tiers.N.effects`. `_fx_cache` (`:75`) is cleared only in `reset_match` (`:122`): a live edit of perks.json values would not show for tier ≥ 2 holders (perks are not in the panel's section list, so fine). |
| "Don't change any existing perk effect" | Values pinned by tests: `test_perks.gd:101-108` (275, 0.45, 3, 13 perks at `:146`), `test_perk_tiers.gd:148-153` (330), `test_perk_tier4.gd:186` (5.0 m), `test_perk_skyhook.gd:54`; desc pins: `test_t294_climb.gd:113` ("climb" in Marathon's desc), `test_t294_rocket_man.gd:84`, `test_perk_tier4.gd:67` (tier IV desc starts "Permanent") | only add | keep | Adding keys breaks none of them. Descs will want one clause more (`perks.json` `desc`; the pause list `PauseMenu.perk_desc`): keep "climb" in Marathon's and "Permanent" first in tier IV's. |

### 1b. §7 weapon bar and HUD setting

The HUD is built in code, no scene: `gravelight/ui/hud.gd` (`class_name Hud`, CanvasLayer 10, group `hud`), grid and
sizes from `data/gravelight/ui.json` (`hud`, `scale`) through `MenuKit.hud()` / `MenuKit.size()`
(`gravelight/ui/menu_kit.gd:88, 66`).

| Item | Exists today | Target (§7) | Verdict | Notes and risks |
|---|---|---|---|---|
| Weapon name | `hud.gd:_ready:210` `_weapon_label` in the bottom-right column `_br` (`:197-216`); text `hud.gd:_process:347` = `WeaponInstance.display_name()` (`weapon_instance.gd:137`: name + tier suffix + `[OVERHEATED]` / `[HEAT n%]` / `[GRENADE n]` / `[SEMI]`); size `ui.json scale.hud_weapon` 20 | stays as "classic corner" | keep | The state suffixes (heat, fire mode, underbarrel) live only in this string: the top bar must show them too or they are lost in "top bar" mode. |
| Ammo | `hud.gd:211` `_ammo_label`, `:348` `"%d | %d" % [w.mag, w.reserve]`, red under 25 % (`:349-350`); `hud_ammo` 46 | ammo under each slot | extend | Per slot: `player.weapons.slots[i].mag / .reserve` (`weapon_holder.gd:49`), active = `current_index` (`:50`). |
| Slots as silhouettes, active one highlighted | No per-weapon icon or silhouette texture anywhere (`assets/ours/` has arms, cards, characters, env, textures, vfx, weapons/type100, wonder, world; `ui.json` has no icon table). Closest: the wall-buy chalk outline `WeaponModels.build_chalk` (`weapons/weapon_models.gd:2514`, a 3D model flattened to 0.06 on Z, used at `world/wall_buy.gd:140`) | 2 or 3 silhouettes | build | See 2.5. Slot count `WeaponHolder.max_slots()` (`:211`). Downed last stand swaps the loadout (`_last_stand_stash`, `:130`), carriers hide weapons (`player.carry_no_weapons`, `player.carry_sight`; the crosshair already hides on it at `hud.gd:372`): the bar must hide or grey the same way. |
| Crucible tier as pips | `WeaponInstance.tier` (`weapon_instance.gd:13`): 0 base, 1 taught (`_up` row), 2-3 from `weapons.json crucible_tiers` (II: damage x1.5, mag / reserve x1.25, reload x0.9; III: x2.0 / x1.5 / x0.8); `WeaponInstance.max_tier()` (`:109`) = 3 | pips | build | 3 pips, `tier` filled. Today the tier shows only as the name suffix " II" / " III" (`:138`). |
| Melee and grenades at the end | Grenades: `hud.gd:212` `_nade_label`, `:352-357` (`◆` per `weapons.grenades`, tactical `♫xN`, `COOK n.n` for Peg); max `WeaponHolder.grenade_max()` (`:295`: `weapons.json lethal.frag.max` 4 + Peg + Packmule). Melee: not on the HUD at all (`weapons.melee_id`, `:51`, `trench_knife` / `etool`). Rocket Man line `hud.gd:213, 358-360` | at the end of the bar | build | Tactical count, the cook timer and the Rocket Jump line must move with the grenades or stay in the corner. |
| Fits the existing HUD style | Fonts / outline via `MenuKit` (`stamp_font`, `type_font`, `mono_font`, `outline(l,"hud")`, `hud.gd:284-293`); colours `INK`, `PAPER`, `SCRIP_COL` (`hud.gd:9-11`); every size is a `ui.json scale` key (`MenuKit.SIZE_KEYS`, `menu_kit.gd:25`, checked by `test_ui_theme.gd:16`) | same style | extend | New sizes (`hud_bar_ammo` ...) go in `ui.json scale` AND `MenuKit.SIZE_KEYS`, or use existing keys. `test_ui_theme.gd:98` forbids `SystemFont.new()` in `gravelight/ui` and `ui/map`. |
| Fits the minimap (top-left) | `ui/map/minimap.gd:_layout:294-328`: diameter `data/maps/minimap.json size_px` 250 x setting `minimap_size` (0.6-1.6, default 1.0), bezel `ui.json minimap.ring_px` 16, placed from `MenuKit.hud_margin` (`ui.json hud.margin` [56, 44], `safe_frac` 0.03): at 1920x1080 the bezel covers about x 40-322, y 28-310, then the zone stamp and floor line under it. It publishes `Minimap.layout_rect` / `layout_bottom` (`:36-37`, read by `hud.gd:392`, `coop_hud.gd:215`, `bot_debug_overlay.gd:79`). Setting `minimap_position` "tl" / "tr", `classic_hud` = no minimap | bar beside it | extend | The top edge is not empty: boss bars top centre (`ui/boss_hud.gd:_ready:36-45`, `ui.json hud.boss_top` 22, `boss_width` 560, stacked, three for the Cousins), the AIR gauge top centre (`hud.gd:110-120`, y 28, 220 wide, Map 4 Act IV), `EggModeTag` (`ui/egg_mode_tag.gd:20`, y 4), `CardToast` at 16 % height (`coop_hud.gd:642`), `rank_up_banner.gd:44`, the Mondlicht clock (`mondlicht_controller.gd:310`), the flight row (`world/map04/flight_controller.gd:820`), the jet HUD (`world/jet/jet_hud.gd:53`), the squad feed in the corner opposite the minimap from y = margin + 64 (`ui/squad_feed.gd:origin:127-130`), the dev console (top, 380 high). A bar "across the top" collides with the boss bars first. Proposal in 4 (Q3). |
| HUD setting: top bar / classic corner / off | No such key. Settings live in the dict literal `GLSettings.values` (`gravelight/autoload/settings.gd:68-137`); only keys in that literal are loaded back (`load_settings:222-223`). HUD-ish keys today: `classic_hud` (`:122`), `minimap_*` (`:123-132`), `squad_feed` (`:133`). Rows: `MenuSettings._minimap_rows` (`ui/menu_settings.gd:620-642`, called from `_gameplay:178`) | new setting | build | Declare `"weapon_bar": "top"` (top / corner / off) at `settings.gd:~133`; row `MenuKit.row("Weapon bar", MenuKit.options([...]))` in a new "HUD" section before `_minimap_rows()` (`menu_settings.gd:178`). The name `classic_hud` is taken and means "no minimap": do not reuse it. "off" hides name, ammo and grenades; say so in the help line. The pause menu's quick settings (`ui/pause_menu.gd:652-664`) do not need it (it opens the full `MenuSettings` at `:754`). |
| Weapon bar smoke | none (HUD shots: `tools_src/shots_hud.gd`, rendered; unit: `test_hud_stamp_perks.gd`, `test_ui_theme.gd:76`) | §9 smoke | build | A headless smoke can build `Hud`, give 3 guns + a tier III gun, flip the setting and assert nodes / rects (no overlap with `Minimap.layout_rect` and the boss bar rect at 1280x720, 1920x1080, 3440x1440). |

### 1c. §8 one config, presets

| Item | Exists today | Target (§8) | Verdict | Notes and risks |
|---|---|---|---|---|
| Movement and camera numbers in `movement.json` / `player.json` | `GLData` (`gravelight/autoload/data.gd`) loads the tables once (`reload:33`, never called again anywhere); `table(name)` (`:39`) returns the live Dictionary. `Player` keeps the references `_cfg` / `_mv` (`player.gd:252-253`, `297-298`) and reads values at use (32 `_cfg` reads, 30 `_mv` reads). Speeds: `player.json` `walk_speed` 4.5, `sprint_speed` 6.8, `crouch_speed` 2.4, `sprint_duration` 4.0, `sprint_recharge_delay` 1.5, `jump_velocity` 4.2, `slide.*`; feel: `movement.json` `accel_time` 0.12, `decel_time` 0.17, `air_accel` 5.0, `ads_move_mult` 0.6, `prone.speed` 1.1, `sprint_out.*`, `camera.*`, `jump.*`, `step.*`, `mantle.*`, `parkour.*` | stay there | keep | Dead key: `player.json ironhide_max_health` 250 (no reader; Ironhide's 275 is `perks.json`). Literals still in `player.gd`: constants `:24-32` (GRAVITY 14.0 fallback, STAND_HEIGHT 1.8, CROUCH_HEIGHT 1.1, EYE_STAND 1.62, EYE_CROUCH 1.0, INTERACT_RANGE 2.3, STRIDE 2.1), pad look `:407-418` (deadzone 0.15, curve, 2.8, 0.55, 0.6), stamina refill 1.5 (`:855`), landing spring 14.0 (`:2386`), `floor_max_angle` 46 (`:257`). C1 lists the rest. |
| `data/gravelight/gunfeel.json` for the spring layers | Does not exist. Spring and pose numbers live in `weapons.json feel` (`viewmodel_fov` 54, `classes.default`..: hip, sprint_pos / rot, reload pose, `cam_*`, `vm_spring` 20, `vm_damp` 0.55, `vm_back` 0.03, ...), `weapons.json recoil` (classes + `weapons`), `movement.json camera` (bob, roll, inertia), and as constants in `weapon_holder.gd` (`:15-17` RECOIL / ADS_ZOOM tables, `:43-44` FIRE_BUFFER 0.12, SWAP_TIME 0.42, `:1793-1795` VM_COMPRESS 0.25, WALL_PULL_REACH 0.85 / FULL 0.4, `:1629-1636` grenade poses, `:1735-1738` arm lengths) | new table | build | Add `"gunfeel"` to `GLData.TABLES` (`data.gd:6-24`; `table()` asserts on an unknown name). Decide what moves: only layer numbers that are literals today; leave `weapons.json feel` where it is (the order says per-weapon profiles stay in each weapon's `feel` block). |
| Per-weapon profiles in each weapon's `feel` block | `WeaponHolder.feel_for(w)` (`weapon_holder.gd:2647-2666`): `feel.classes.default` < `classes[<class>]` < base row `feel` < upgraded row `feel` < attachments. Keys in use on weapon rows today: `ads_zoom, cam_keep, cam_pitch, cam_recover, cam_yaw, casing, eye_relief, fire_db, flash_light, fov_punch, hip, hip_rot, reload_pos, reload_tilt, shake, smoke, smoke_k, sprint_pos, sprint_rot, sway_mult, vm_back, vm_climb, vm_roll, vm_spring, wall_rot`. Recoil pattern is a separate chain: `recoil_for(w)` (`:2786`): `recoil.classes` < `recoil.weapons[<id>]` < the row's `recoil` | all 31 get a recoil profile in data | extend | Two homes for "recoil" exist (the `feel` kick keys and the `recoil` pattern block). The contract must say which keys are "the profile" (kick back, rise, side jitter, roll, stiffness, damping, recovery) and whether they sit in `feel` (as the order says) or `recoil`. `test_weapons.gd:5` only requires 13 fields: new keys are free. |
| No magic numbers; a test greps for stragglers | No such test. Pattern to copy: source greps in tests (`test_ui_theme.gd:98-111`, `test_t294_rocket_man.gd:229`) | new test | build | A regex for bare float literals will hit hundreds of harmless lines (`0.5`, `1.0`, `clampf(x, 0.0, 1.0)`; `weapon_holder.gd` has 44 `lerp / move_toward(... delta` lines alone). Make it an allow-list test: literals other than 0, 0.5, 1, 2 in the functions the update touched need a `# literal-ok: <why>` tag. |
| Presets "Heavy" and "Classic" | None. The only "preset" code is graphics (`GLSettings.PRESETS`, `settings.gd:23-45`) | two shipped presets | build | See 2.1. Base files = today's values = "Classic". |
| User presets in `user://` | Nothing. `user://` files today: `gravelight_settings.cfg` (`settings.gd:5`), `gravelight_profile.json` (`profile_save.gd:7`), `exports/`, `cards/` | saved presets | build | Plain JSON under `user://feel_presets/`. Tests must point the folder elsewhere (as `GLSettings.path`, `ProfileSave.path` do). |

### 1d. §8 the tuning panel

| Item | Exists today | Target (§8) | Verdict | Notes and risks |
|---|---|---|---|---|
| F1 opens it | F1 is free: the only F-key bound is F6 (`input_defaults.json` `bot_mode`, pinned by `test_player_bot.gd:51-56`); no `KEY_F*` in `gravelight/`, `core/`, `ui/`; the core table (`data/input_defaults.json`) uses none. `GLSettings._keycode` (`settings.gd:422`) resolves "F1" through `OS.find_keycode_from_string` | F1 | build | Add action `tuning_panel` `{"key": "F1"}` + a row name in `MenuSettings.ACTION_NAMES` (`menu_settings.gd:11`). In the browser build F1 opens the browser's help: give the panel a console command too (`tune`). |
| Dev builds: on; release builds: behind a setting | **No build detection exists.** The only `has_feature` uses are "web" and "template" in a log line (`settings.gd:212, 528`). Play.bat, DevLauncher.bat and the **Electron launcher all run the Godot editor binary on a git clone** (`Play.bat:12`, `launcher/src/manager.js:103, 652-658`), so `OS.has_feature("editor")` and `OS.is_debug_build()` are true for every player too. The dev console (`gravelight/ui/dev_console.gd`, autoload `GLConsole`) is open in every build, to everyone (`_unhandled_input:63`) | gate | build | Define "dev" explicitly (2.2). Precedent for cheat tools leaving the profile alone: `ProfileSave.practice` (`profile_save.gd:33, 1340`), `GameState.god_mode` stops perk mastery (`perk_manager.gd:748`), `progression.json no_progress_maps`. |
| Never in online matches unless every player is in a private lobby with cheats on | No cheats flag. Lobby privacy exists: `Net.lobby["is_public"]` (`net/lobby_service.gd:create:271-279`, `set_public:672`, the check box `ui/menu_lobby.gd:443`); a direct ENet join has `Net.lobby == {}` (`net.gd:61`). Host rules reach every peer through lobby settings: `LobbyService.default_settings:294`, `clean_settings:301` (unknown keys dropped), `Net.share_lobby:954`, `Net.apply_lobby_rules:1182` (called at `net.gd:569`: sets `classic_rules`, `egg_mode` for the match) and `restore_own_rules:1194` | gate | build | Add lobby settings `cheats` (bool) and `feel` (shipped preset name) the same way (2.2). **Today any client can run any console command on the host in any lobby, public too**: `dev_console.gd:110-113` → `Net._rpc_console` (`net.gd:1385-1390`, `any_peer`, no check; it runs `GLConsole.run(text)` with the default pid 1, i.e. as the host's player). The panel's gate would be stricter than the console next to it; say in the contract whether the console takes the same gate (it is outside UPDATE 25's list). Each peer simulates its own Player, so a client-side speed change is real movement: without the gate the panel is a speed hack. |
| Live sliders for every value, grouped (move, camera, sway, bob, ADS, recoil, brass, melee) | Widgets exist: `MenuKit.slider(lo,hi,step,value,cb,fmt)` (`menu_kit.gd:487`), `row:449`, `switch_row:538`, `section:593`, `options:623`, tab bar pattern `MenuSettings._refresh_tabs` (`menu_settings.gd:57`). No slider ranges exist for the tuning data | sliders | build | Needs a schema (min, max, step, section, label) per key: 2.1. Values cached by readers must be refreshed (appendix 5a): `WeaponHolder._feel` and friends, the casing pool's config. Input: the panel must free the mouse and block game input as the console does (`GameState.input_blocked`, `Input.mouse_mode`; `dev_console.gd:toggle:69-79`) but keep the game running (sliders while moving need a "pinned" mode: mouse captured again, panel still drawn, values readable). |
| Per-weapon tab for the gun in your hands | Resolved values: `WeaponHolder.feel_for(current())`, `recoil_for(...)`, `w.f("ads_time")`, `w.f("sway")`; `WeaponInstance.data` is the table's own row (`weapon_instance.gd:31-33`), so a write to the row is live for `w.f()` | tab | build | Writes go to the base row (`weapons.weapons.<base_id>...`); an upgraded gun reads its `_up` row for `ads_time` (`data` is the `upgraded` row) but its `feel` falls back to the base row (`feel_for:2661-2663`): the tab must show where a value comes from. |
| Layer switches (feel each layer alone) | One all-or-nothing switch: `WeaponHolder.steady` (`weapon_holder.gd:1766`, used at `:2520` by `ads_check`: no sway / bob / breathing / kick). Class-level multipliers `sway_mult`, `bob_mult` in `feel` | per-layer on / off | build | §4 owns the layers; §8 needs each one to read a `gunfeel.layers.<name>.on` (or a multiplier) so the switch is one data write. Put the names in the contract before §4 and §8 start. |
| Presets: save, load, reset, "copy as JSON" | nothing | buttons | build | "Copy as JSON" = `DisplayServer.clipboard_set` of the diff against the base files (2.1). In the browser build the clipboard needs a user gesture; fine for a button press. |
| A/B: hold a key to flip between two presets | nothing | hold key | build | Needs a free key that can be held while moving and aiming (2.3). Flipping = two `apply_preset` calls; must be cheap (a few hundred leaf writes + one `changed` signal). |
| Readouts: speed, stamina, spring states, frame time | Speed `Player.horizontal_speed()`; stamina is private (`player.gd:111 _stamina`, no accessor); springs are private members of `Player` (`_rk`, `_land_dip`, `:2380-2386`) and `WeaponHolder` (`_inertia`, `_vk_*`, `_sway*`); frame time: the HUD debug line (`hud.gd:385-386`, console `fps`), `tools_src/frame_log.gd` (`--frame-log`) | readouts | build | Add small read-only accessors (`Player.stamina_fraction()`, `WeaponHolder.spring_state() -> Dictionary`) instead of reaching into privates from UI. |
| Panel smoke | none | §9 | build | Headless: open, move one slider, assert the table changed and `changed` fired, apply Heavy / Classic, save and load a user preset in a temp folder, the online gate (mock lobby: public → refused, private + cheats → allowed). |

### 1e. §8 the checker test map and its button

| Item | Exists today | Target (§8) | Verdict | Notes and risks |
|---|---|---|---|---|
| `gravelight/maps/test_range` | `test_range.tscn` (21 KB) made by `gravelight/tools_src/gen_test_range.gd` (SceneTree script; `W` 44, `D` 30, `H` 6 at `:7-9`): floor, four walls, roof, four 1.5 x 1.1 x 1 m cover blocks (`:35`), flat-colour `StandardMaterial3D` per colour (`_mat:67`), navmesh baked in the script (`agent_max_climb` 0.25, `:45`), `MapRoot` with `map_id` `test_range`, `power_on_at_start`, `auto_rounds` false (`:113-120`), a perk machine per perk (`:147-149`), a wall-buy per gun (`:152-164`), frag and e-tool buys, the Crucible, a crate, 4 ground spawns (`:170`). **The scene is stale**: it holds 8 perk machines and 20 gun buys (the M2 migration commit 108f8269 is the only commit on either file); the data now has 13 perks and 31 guns, and the generator's layout does not fit them: perk i sits at x = 4 + 5 i (i = 8 is on the east wall at x 44, 9-12 are outside), south-wall guns at x = 4 + 4.5 (i - 12) run to x 85.5 (10 guns outside) and overlap the frag / e-tool buys at x 38 / 41.5. A plain regen breaks it (and `tools/tests/test_interactable_facing.gd:25`) | corridor, open room, ledge over a pit, stairs and kerbs, low walls, wall-run wall, lane with targets at 10 / 25 / 50 m, a surface per footstep and casing sound, 5 resettable dummies | build a new `test_gym` | 2.4. Users of the range that hard-code its coordinates: `clip_feel.gd:14-19, 47` (segments at (14, 28), (22, 25), (10.75, 21.2)), `smoke_feel.gd:22, 101-106, 112-264` (adds its own TallWall / Platform / SillWall boxes and vaults `Cover0`), `ads_range.gd:11`, `shots_range.gd:19`, the menu's "Shooting Range" (`gravelight/ui/main_menu.gd:22, 311`), the dev launcher (`ui/dev_launcher.gd:12`). By map id: `progression.json:20-22` (`no_progress_maps`), `vo_rooms.json:29`, `maps/map_root.gd:343`, `world/jakub_companion.gd:234`, `test_horse_boss.gd:28`, `test_sherman.gd:29`, `test_progression.gd:138`, `test_progression_u22.gd:110`, `test_zone_ambience.gd:142`. |
| Grey checker materials with distance marks | No checker / grid / prototype material in the repo (`materials.json` library, `assets/`). Lettering on walls: `SurfaceText.make(parent, text, pos, size_px, color, look)` (`gravelight/world/surface_text.gd:102`, used by wall-buys) | checker + marks | build | A world-space checker is a 20-line shader or a generated `ImageTexture` (1 m cells, a bolder line every 5 m): our own work, no asset folder, no licence file needed if it is code. Distance marks = `SurfaceText` labels every 5 m on the lane floor and walls. |
| Surfaces for every footstep sound | Footsteps: `Player._footstep:1800` plays `footstep_<surface>`; `Player._floor_surface:1814` / `_classify_floor:1840`: a `"surface"` meta on the collider or its parent wins, then name hints (`METAL_HINTS`, `HAY_HINTS`, `STONE_HINTS`, `WOOD_HINTS`, `player.gd:38-43`), "ground*" = snow in the open. **Five surfaces have sounds**: `snow, wood, stone, hay, metal` (`audio.json sounds.footstep_*`, files `gravelight/audio/sfx/player/footstep_{hay,metal,snow,stone,wood}_NN.wav`; listed in `movement.json footsteps._doc`). Gait offsets `movement.json footsteps` (`walk_db` 0, `sprint_db` 4, `crouch_db` -6, `prone_db` -9, `sprint_stride_mult` 1.25); stride `STRIDE` 2.1 m is a constant (`player.gd:30`) | one pad per surface | build | In the gym: five 4 x 4 m pads, each a StaticBody with `set_meta("surface", "<name>")` (as `gen_map00.gd:1838` does). A meta naming a surface without a sound (e.g. "water", set at `world/map02/kielholer_controller.gd:82` on a spawn) would play a missing `footstep_water`: the gym is the place a test can assert every tagged surface has a sound. |
| Surfaces for every casing sound | One tink for every surface: `vfx.json casings.tink` = `casing_tink` (+ `shell_soft` in `audio.json`); pool config `vfx.json casings` (`per_kind` 16, `life` 2.4, `bounce` 0.3, `tink_min_gap` 0.05; `world/vfx/casing_pool.gd`, set up once at `effects.gd:137`). Bullet impacts use a second, wider surface table: `Effects.surface_of` (`effects.gd:1149`), `vfx.json surfaces.name_hints` (103 pairs) and `impacts`: `wood, plaster, stone, snow, earth, metal, glass, hay, cloth` | per-surface tink (§5) "the same surface table as footsteps" | extend (§5) | Two tables exist (5 footstep surfaces by hard-coded hints in `player.gd`; 9 impact surfaces by data in `vfx.json`). §5 must pick one resolver for casings; the gym then needs a pad for each surface of that table. The meta `"surface"` is honoured by both, so tagged gym pads work with either. |
| 5 dummy zombies, resettable (idle, walking toward you, one staggered) | Pieces exist: `ZombieDirector.spawn_burst(points, n)` and the "still figure" recipe in `clip_trailer.gd:_stand:683-704` (spawn, wait 5 s, place, `hp = 1e9`, `set_physics_process(false)`), `ZombieDirector.debug_spawn:1237`, `kill_all(true)`, `Zombie.deactivate()`, `Zombie.force_stagger:2283` (only from CHASE / ATTACK; it ends by itself), console `spawn`, `kill_all`, `crawlers` (`dev_console.gd:315-337`) | a resettable set | build | A small `GymDummies` node under the gym: 5 marked points with a mode each, a "Reset dummies" interactable (and a console verb). The held stagger needs a loop or a hold flag on `Zombie` (the state times out). Zombies fall to their death only below `Zombie.kill_plane_y` (static, -15.0, `zombie.gd:183`; Groom Lake sets -25 at `world/map04/groom_controller.gd:184`) and only when pushed with `land_damage > 0` (`zombie.gd:external_push:1955`, `_update_push:1996`): the pit must go below the kill plane or the gym must set the plane, and §6 must say what "the fall rules" are for a shove. |
| A `Play.bat` button for it | `Play.bat:12` now starts the game's main menu (since T-203). The buttons are in the dev launcher: `DevLauncher.bat` → `ui/dev_launcher.tscn`, `ui/dev_launcher.gd` (`class_name DevLauncher`): maps in the const `GL_MAPS` (`:7-13`, the Test Range is entry 5), per-update button tables (`U10_BUTTONS:53`, `U11_BUTTONS:70`, `U12_BUTTONS:81`) built in `_ready:101-243` with `_hinted(col, text, hint, action)` (`:246`); starts: `_start_gl(scene, round, boss, bots)` (`:513`), `_start_tool_scene(scene)` (`:597`, in-process, used for `gravelight/tools_src/play_*.tscn`), `_spawn_tool(scene, args, headless)` (`:606`, a second process). `smoke_launcher.gd:122-153` walks the tables and checks every target resolves. The last update that added buttons is UPDATE 12 | "Gun feel gym (checker map)" | extend | Add a `U25_BUTTONS` table + `_add_u25_buttons`, and its loop in `smoke_launcher`. Start the buttons **in-process** (`_start_gl` / `_start_tool_scene`): since T-330 any process whose command line names a `tools_src/` scene is forced windowed at (-4000, -4000) (`core/settings.gd:is_tool_run:190-196`, `_display_allowed:174-182`), so `_spawn_tool(..., false)` "watch" windows (`dev_launcher.gd:186, 188, 201, 209, 366`) now open off-screen (read from the code, not run). |

### 1f. §9 tests, smokes, the soak: tooling

| Item | Exists today | Target (§9) | Verdict | Notes and risks |
|---|---|---|---|---|
| Framerate independence at 30 / 60 / 144 Hz | `gravelight/player/tick_spring.gd` (`advance`, 60 Hz grid, `H` 1/60, `MAX_STEPS` 8); `test_movement_perf.gd:64-246` (spring identical at 30 / 60 / 144 / 240, recoil kick and landing dip, eases, pad turn, gun sway); `tools_src/feel_probe.gd:68` (shots in 2 s at 30 / 60 / 144, recoil peak / leftover, kick settle, buffered click; prints `[feel] RESULT`); `smoke_move_feel.gd` (time to top speed, stop distance, jump apex / hang, coyote / buffer ticks, kerbs, stairs; 60 Hz only, `DT` 1/60 at `:11`) | every spring layer and the controller at 3 rates: settle time, peak offset, distance in 2 s, jump height, dive distance | extend | The controller runs in `_physics_process` at 60 ticks; "30 and 144 Hz" for it means render frames per tick (smooth view, `player.gd:set_smooth_view`) or `Engine.physics_ticks_per_second`: the contract must say which. New layers and the dive go into `test_u25_*` in the style of `test_movement_perf.gd`. |
| ADS alignment, all 31 weapons, three FOVs | `tools/ads_check.sh` → `tools_src/ads_check.gd`: every base + upgraded gun and every sight / stock build, markers and triangle geometry (`SightPicture`), `--headless --no-shots` works without a GPU; fixed `BASE_FOV` 80 (`:30, 167, 292`), 1280x720 (`:28-29`). Unit: `test_ads_alignment.gd:94` (all guns at 80) and `:102` (65 / 80 / 110 x compress 1.0 / 0.25 / 0.1, five guns), `test_ads_sight_geometry.gd` | 31 guns x 65 / 80 / 110, with the viewmodel pass | extend | Add `--fov=65,80,110` (loop `BASE_FOV`) and widen `test_ads_alignment.gd:102` to every id. With a separate viewmodel camera the maths in `WeaponHolder.sight_marks_camera` / `project_offset_px` must use the viewmodel camera's FOV: §3 / §4 own that; the tool only loops. |
| `smoke_move_feel`, `smoke_feel` extended | both exist (`tools_src/smoke_move_feel.gd` 519 lines, own arena; `smoke_feel.gd` 280 lines, on the Test Range) and run in `tools/run_smokes.sh` (every `gravelight/tools_src/smoke_*.tscn`, 125 scenes; 1,200 s wall each) | extended | extend | Both assert today's behaviour (ADS-walk slower than 0.7 x walk at `smoke_feel.gd:167`, 2.4 m wall refused, ...). They read speeds from the tables, so a preset changes what they measure: pin the preset in each (2.1). |
| Smokes: dive, shove, body shield, off-hand, casing cap, Garand ping, weapon bar, panel | none | new smokes | build | One `RESULT` line each (`tools/run_smokes.sh` prints the log's last `RESULT` line and counts a non-zero exit or a `SCRIPT ERROR` as a failure). Harness to copy: `smoke_feel.gd` (real Player driven through input actions on a loaded map, temp profile, god mode). |
| Two-peer online smoke | Pattern exists: `smoke_coop.gd` (host starts a second headless Godot as the client with `OS.create_process`, 127.0.0.1), `smoke_coop_perks.gd` (same, 531 lines), `smoke_lobby`, `smoke_webrtc`, mock lobby backend (`net/mock_lobby_backend.gd`, `--mock-online-serve=28500`) | shove / grab / shield decided by the host, seen by the client; the panel's gate | build | Copy `smoke_coop_perks.gd`. Two Godot processes at once: fine headless, but the worker rule is one rendered Godot at a time. |
| Controller: stick response curves, dive and shove binds | Look: `player.gd:_pad_look:406-423`: deadzone 0.15, curve `v * v.length()` (quadratic), rate `2.8 * pad_sensitivity` rad/s, x0.55 when aimed; setting `pad_sensitivity` 1.0 (0.2-3.0, `menu_settings.gd:127`). Move: `Input.get_vector(..., 0.2)` (`:539`), no curve. The jet has its own curve setting (`jet_pad_curve` 1.6, `settings.gd:100`). `test_movement_perf.gd:184` pins that the stick turns by the frame time. Every pad button is bound (2.3) | same feel on a pad | extend | Move the four literals to data (`movement.json pad: {deadzone, curve_exp, rate, ads_mult}`) and add a "stick curve" setting like the jet's. Binds: chords or shared buttons only (2.3). |
| Aim-assist slowdown as a hook, off by default | **It already exists and is always on for a pad**: `player.gd:_pad_look:415-418` (`_pad_assist = _crosshair_on_enemy()`; `rate *= 0.6`), per-frame variant `_pad_assist_tick:427`. No data key, no setting. (`core/aim_assist.gd`, autoload `AimAssist`, is Bolt & Sprocket's; GRAVELIGHT does not call it) | "data and an empty function with a test stub, off by default" | tune (lead's call) | The order's wording assumes it is absent. Options: (a) keep it on (it is a working system pad players have today) and only move 0.6 to data with a setting; (b) follow the order literally and ship it off, which changes how a pad feels today. Log the call in DECISIONS. |
| The soak, before and after, Crossroads Inn and Kaltenbrunn | `tools/ai_soak.sh` → `tools_src/ai_soak.tscn` / `ai_soak.gd` (1,177 lines; headless `--fixed-fps 60`, about 6-7x real time on Map 0, `docs/BOT_AI.md:146-158, 189`). Scenarios (`:251`): `player3` (Map 0, 3 bots + the scripted player `tools_src/soak_dummy.gd`, to the wipe), `bots3`, `cousins`, `kaltenbrunn` (player3 on Map 1, rounds 1-20, `:267-268`), `totenhafen`, `ee_full`, `botmode` (the local Player played by `PlayerBot` through the human controller, `--map=map01` for Kaltenbrunn, `--bots=N`), `fernflug`. Output `logs/ai_runs/` (git-ignored): `<run>.csv`, `summary_<scenario>.csv`, `<batch>.md` | rounds reached, downs per round, Scrip per round, before / after per preset | extend | Columns today (`_write_table:889-910`, `BotMetrics.summary`, `gravelight/bots/bot_metrics.gd:637-643`): **rounds reached** `round_reached`: yes. **Downs per round**: `bot_downs_per_round` and `human_downs` (botmode: `pb_downs_per_round`, `:830`): yes. **Scrip per round**: no column; the raw numbers exist: P1's cumulative Scrip earned at each round end (`_earned_by_round`, `:159, 323-328`, written as `extra.earned_r<N>` at `:721` and printed at `:722`), bots' `scrip_spent`, `scrip_end`. Add `scrip_per_round` = earned / rounds to the summary and the table, and a `--feel=<preset>` argument (the soak applies it before the map loads). Bots read the same tables (`bots/bot_move_adapter.gd:82`, `bot_brain.gd:171`, `bot_trainer.gd:477-1024` read `walk_speed` / `sprint_speed`), so a preset does change them. Seeds are not bit-repeatable (`ai_soak.gd` header): compare means of ≥ 3 runs per map and preset. Time: `player3` baseline runs ended at rounds 7-9 (`docs/BOT_AI.md:86`); at 6-7x a run is roughly 5-15 minutes of wall time, so 2 maps x 2 presets x 3 runs is about 1-3 hours, one soak at a time (two soaks sharing the CPU skew each other, `BOT_AI.md:382`). The 150-minute game-time cap has been hit by a stalled round before (`BOT_AI.md:402`): pass `--max-round` or `--max-minutes`. `botmode` is the closest thing to a human on the new controller; `player3`'s scripted player walks a loop. |
| Performance: frame budget on the min-spec profile and the web build; viewmodel pass and 64 casings measured separately | Budgets: `docs/PERFORMANCE.md:6-19`: min spec Iris Xe / Radeon 680M at 1080p; Desktop Low 60 FPS and Browser (`web` preset, Compatibility) 30+ FPS at round 15 with 24 zombies, 3 bots, companions; per zone ≤ 2,500 draw calls, 6 shadowed lights, 400k triangles (200k browser). Tools: `tools_src/perf_marks.tscn` (`--map=`, `--preset=low|medium|high|web`, `--breakdown`, `--probe`, `--hitch`), `tools/perf_census.sh` (headless CPU), `tools/wsl_perf.sh [maps] [presets]` (WSL + Xvfb: real draw calls / triangles on the Compatibility renderer, FPS not real), `tools/tick_perf.sh` + `tick_perf_table.py` (T-265 scenarios), `tools/bot_perf.sh`, `--frame-log` (`tools_src/frame_log.gd`: FPS, p99, CPU / GPU ms, draw calls on the owner's GPU), benches `bench_explosions`, `bench_blast_deaths`, `bench_zombie_smooth`, `tools/build_web.sh` + `pck_sizes.py`. Casings scale with the VFX quality (`vfx.json quality.low.casings` 0.5, `effects.gd:915`) | two measured numbers | extend | No bench for casings or for a second camera. Add `bench_casings` (copy `bench_explosions.gd`: headless `--fixed-fps 60`, eject 64 and time the frames; physics cost shows headless) and measure the viewmodel pass as an A/B: draw calls and passes from `wsl_perf.sh map00_crossroads web,low` with the pass on / off, and real GPU ms from one `--frame-log` run on the owner's PC (rendered runs are approved for this update). There is no min-spec machine: the laptop numbers are estimates from the census (as PERFORMANCE.md says). |
| Full unit suite, every smoke, the egg guard | `run_tests.sh`; GUT config `.gutconfig.json` (dirs `tests/unit`: 17 test files, `gravelight/tests/unit`: 287); `tools/run_smokes.sh`; `gravelight/tests/unit/test_u11_egg_guard.gd` digests the quest files only (`tools_src/egg_guard.gd`) | at FINISH | keep | Nothing in §7 / §8 touches a quest file. |

### 1g. §10 finish: tooling

| Item | Exists today | Target (§10) | Verdict | Notes and risks |
|---|---|---|---|---|
| AFTER clips matching the BEFORE set, side by side | `tools_src/clip_feel.gd` (four scripted segments through real input on the Test Range: sprint → fire, ADS strafe, slide, mantle; `--write-movie`, `--tag=`), `feel_probe`, `tools/compare_shots.py` (stills, same file names), `tools/pair_sheet.py` (before / after sheet), ffmpeg `hstack` for clips | BEFORE / AFTER pairs in `morning/screenshots/u25/` | extend | The BEFORE set needs segments the tool lacks today (turn, stop, full magazine, reload, melee): whoever takes BEFORE (branch `u25-0-baseline`) must add them first, or the AFTER set has nothing to pair with. Keep the range's geometry frozen until both sets are taken (another reason for a separate gym). |
| The trailer, 20-30 s | UPDATE 24's `tools/trailer/merge_trailer.py`, `docs/trailers/merge/`, `docs/trailers/MERGE_TRAILERS.md` **do not exist** (UPDATE 24 has not run; no `u24-*` branch). What exists (T-285, `docs/trailers/t285_trailers.md`): `tools_src/clip_trailer.gd` + `trailer_shots.json` (runs: a map scene path, shots with a `free` / `eye` / `tank` / `keep` camera, ops), `tools/trailer/record.sh <run>` (WSL + Xvfb, frames → `build/trailers/src/<run>/<shot>.mp4`; refuses when another Xvfb runs or under 8 GB free), `edit.py` (`build(edit, audio, out_1080, out_720, work)`), `cards.py` (`title`, `text_card`), `trailer_audio.py`, `make_trailers.py` (hard-wired to the two T-285 trailers), `tools/wsl_clip.sh` (a walked tour clip). The launcher plays a feed item with `"type": "video"`, `"video": {"src": "repo:launcher/media/<file>.mp4"}` (`launcher/README.md:62-76`; `launcher/media/**/*.mp4` is Git LFS; `launcher/tests/check.js:476` checks existence, LFS, ≤ 80 MB) | one merge trailer | extend | `clip_trailer`'s `eye` camera glides the player from A to B and presses only `fire` (`:582-585`): it cannot sprint, aim, dive, shove or grab. Add ops `press:<action>` / `release:<action>` and an eye mode driven by real input (as `clip_feel` does), a run on the gym, and a ~60-line cut script on `edit.py` + `cards.py`. Do not build UPDATE 24's pipeline here (the order: leave it for its own run); put the video where UPDATE 24 will look (`launcher/media/merge/T-359.mp4`, poster `launcher/assets/news/merge_T-359.jpg`) and add the feed item by hand. If it cannot render: `morning/NEEDS_DEVIN.md` with the one command. |
| `Play.bat` buttons: "Gun feel gym (checker map)", "Tuning panel — Heavy vs Classic", "Body shield test", "Dive test" | see 1e (dev launcher tables, `play_*.tscn` tool scenes: `play_tier4`, `play_ledger`, `play_marks`, `play_botmode`, `play_ee_full`, `play_jakub`) | four buttons | extend | `U25_BUTTONS` = [label, hint, kind, target]: the gym scene via `_start_gl`; three `gravelight/tools_src/play_u25_*.tscn` scenes (gym + panel open + A/B armed; gym at the dummies with a staggered one; gym at the ledge with sprint held hint) via `_start_tool_scene`. |
| The wiki picks up the new controls, the shove, the shield, the dive | **No wiki exists**: no `tools/wiki/`, no `launcher/wiki/`, launcher is 1.2.0 (`launcher/package.json:4`), `launcher/src` has only `manager.js`, `proc.js` | wiki entries | blocked on UPDATE 24 | Leave what UPDATE 24's generator will read: the data (`input_defaults.json` actions with `MenuSettings.ACTION_NAMES` labels, perk descs, new `tips.json` lines) and a short `docs/u25/wiki_notes.md`; say so in NEEDS_DEVIN. |
| Merge-trailer rule in CLAUDE.md | not there (UPDATE 24 adds it) | n/a | keep | Not UPDATE 25's to add. |

### 1h. Assets paragraph

| Item | Exists today | Verdict | Notes |
|---|---|---|---|
| Synty POLYGON pack | **Absent.** No file or folder named synty / polygon under `assets/` (this worktree and the main checkout's ignored `assets/user_supplied/`), none in any `SOURCE.txt` | missing → NEEDS_DEVIN | Nothing to route through the pipeline. |
| MoCap Online pack with first-person / hand / arm animation | **Present but zombies only**: `assets/user_supplied/mocap_online/zombie_starter_2_7/` (tracked in git LFS: `Animation/In_Place` 26 FBX, `Animation/Root_Motion` 26 FBX, `MotusMan_v55` rig, the animation list PDF). Every clip is a zombie move (idle, walk, chase, attack, crawl, death, turn, knock-back, on-fire, stand-to-X). No first-person, hand, arm, reload, melee, grab or shove clip. `ASSETS.md:4-42` records it (received 2026-11-09). `docs/ZOMBIE_PROGRESS.md:388` ("pack absent") is older than that | use for zombies only | `Zombie_Walk_F_1_KnockBack_Walk` and `Zombie_Chase_1_KnockBack_Chase` are in the pack: candidates for the shoved / staggered zombie (§6) if not already mapped (`data/gravelight/zombie_mocap.json`). |
| Other user-supplied folders | Main checkout only (git-ignored by `.gitignore:17` `assets/user_supplied/*`): `packs/opengameart-ultimate-low-poly-guns-ww2` (zip + LICENSE + SOURCE), `vehicles/sketchfab-c47-manilov`, `weapons/sketchfab-{kar98k-dsamuta, m1-garand-sky-hunter, thompson-artem-goyko}` (GLB + textures + LICENSE / SOURCE). This worktree holds only their `.import` sidecars. `cutscenes/` is tracked (a README and two files per reel) | keep | Guns only; no arms, no animation. |
| First-person arms model / rig | `assets/ours/arms/{dutch,peg,deacon,wren,bolt,vendelin}.glb` (ours, generated by `tools_src/blender/arms/make_arms.py`, T-089; `SOURCE.txt`): **rigid pieces, no skeleton**: `HandR_fist|trigger_{s,m,l}`, `HandL_fist|open_{s,m,l}` (three grip radii 14 / 19 / 27 mm), `Forearm`, `Sleeve`. `gravelight/weapons/arms.gd` hands them to `WeaponHolder`'s two-bone IK in code (shoulders and arm lengths are constants, `weapon_holder.gd:1735-1738`: SHOULDER_R / L, UPPER_ARM 0.34, FOREARM 0.34). No fingers that move, no wristwatch, no "reach / push / take" hand poses | build on these | The off-hand's world gestures need new left-hand pose meshes (open palm, point / reach, hold-a-bottle, grab) from `make_arms.py`, and the watch is a new small model on the left forearm (our own, no brand). |
| List for `morning/NEEDS_DEVIN.md` | | | (1) No Synty POLYGON pack in the repo. (2) The MoCap Online pack here is Zombie Starter 2.7 only: no first-person arms / hands set (reloads, melee, grab, shove), so the arms stay code-driven rigid hands. (3) If wanted: a rigged first-person arms model with fingers, and a first-person animation set. (4) The Field Manual entries wait for UPDATE 24's generator. (5) The trailer command if it could not render. |

---

## 2. Proposals

### 2.1 The preset mechanism (fewest edits to existing readers)

**Principle: mutate the loaded tables in place.** Every movement / player reader already holds the table's own
Dictionary and reads at use (`player.gd:252-253`, the bots, `WeaponInstance.data`), and a tool already does this
(`tools_src/vm_shots.gd:59`, `test_ads_alignment.gd:105` write `GLData.table("weapons")["feel"]["viewmodel_compress"]`).
So a preset is a list of leaf writes into `GLData`'s tables, and no reader of `movement.json` / `player.json` changes.
Never replace a Dictionary (that orphans the references readers hold); write leaves only.

Files:
- `data/gravelight/movement.json`, `player.json`, `weapons.json`, `vfx.json` stay as they are **= "Classic"** (today's
  values; every existing test, smoke and soak baseline keeps meaning what it meant).
- `data/gravelight/gunfeel.json` (new table, added to `GLData.TABLES`): the layer numbers that are literals in
  `weapon_holder.gd` / `player.gd` today, at today's values, plus `layers.<name>.on`.
- `data/gravelight/feel_presets.json` (new, loaded by GLFeel, not a GLData table):
  `{"default": "classic", "order": ["heavy", "classic"], "presets": {"classic": {"label": "Classic", "set": {}},
  "heavy": {"label": "Heavy", "set": {"player.walk_speed": 4.8, "player.sprint_speed": 7.0,
  "weapons.weapons.mp40.ads_time": 0.2, "gunfeel.sway.pos_m": 0.025, ...}}},
  "schema": {"player.walk_speed": {"section": "move", "min": 2, "max": 8, "step": 0.05, "label": "Walk speed"}, ...}}`.
  A path is `<table>.<key>[.<key>...]`, an array element by index (`weapons.feel.classes.pistol.hip.0`).
  After the soak the default flips with one word (`"default"`), not by rewriting four files.
- `user://feel_presets/<name>.json`: `{"name", "based_on": "heavy", "set": {path: value}}` (only the differences
  from the base files). The chosen preset: one new settings key `feel_preset` in `GLSettings.values`.

API (autoload `GLFeel`, `gravelight/autoload/feel.gd`, after `GLData` and `GLSettings` in `project.godot`):

```gdscript
signal changed(path: String)            # "" = many values (a preset or a reset)
func f(path: String, default: float = 0.0) -> float      # NOT get(): Object.get is native and cannot be overridden
func value(path: String, default: Variant = null) -> Variant
func set_live(path: String, v: Variant) -> void          # one leaf write into the GLData table + changed(path)
func apply_preset(name: String) -> bool                  # reset to the base, overlay the preset's "set", changed("")
func reset() -> void                                     # back to the files' values
func current() -> String
func presets() -> PackedStringArray                      # shipped, then the user's
func save_user_preset(name: String) -> String            # writes user://feel_presets/<name>.json, returns the path
func delete_user_preset(name: String) -> bool
func diff() -> Dictionary                                # path -> value where it differs from the base
func to_json() -> String                                 # "copy as JSON": the diff, sorted, pretty
func set_ab(a: String, b: String) -> void
func hold_b(on: bool) -> void                            # the A/B key: b while held, a on release
func describe(path: String) -> Dictionary                # the schema row (section, min, max, step, label)
func layer_on(name: String) -> bool
func panel_allowed() -> bool                             # 2.2
```

`GLFeel` keeps a deep copy of each table at start (the base) for `reset`, `diff` and removing keys a preset added.
The suggested `GLFeel.get("move.walk_speed")` cannot be the name: a script method called `get` clashes with
`Object.get`.

Edits to existing code (all of them):
1. `gravelight/autoload/data.gd:6-24`: add `"gunfeel"` to `TABLES`.
2. `gravelight/weapons/weapon_holder.gd`: one `refresh_feel()` connected to `GLFeel.changed`, re-running lines
   1902-1906 (`_feel`, `_hip`, `_hip_rot`, `_reload_tilt`, `_sprint_style`) and clearing `_zoom_cache` (`:353`) and
   `_recoil_id` (`:122`). Everything else in it reads through `_feel.get(...)` (26 reads) or the tables.
3. `gravelight/autoload/effects.gd:137`: the casing pool's config is handed over once; re-run `casings.setup(...)`
   on `changed` for `vfx.casings.*` (or let §5 read live).
4. `gravelight/autoload/net.gd:apply_lobby_rules:1182` / `restore_own_rules:1194` and
   `gravelight/net/lobby_service.gd:default_settings:294` / `clean_settings:301`: the lobby's `feel` (and `cheats`).
5. Tools: `--feel=<name>` in `tools_src/ai_soak.gd`, `clip_feel.gd`, `feel_probe.gd`; smokes and tests that assert
   today's absolute numbers call `GLFeel.apply_preset("classic")` first (known: `test_feel_u02.gd:58-65, 109`
   pin the sprint-out table and the SMG's 0.18 s ADS; `smoke_feel.gd`, `smoke_move_feel.gd`, `feel_probe.gd`,
   `test_move_feel.gd`, `test_parkour.gd`, `test_ads_alignment.gd` measure through the tables).
6. New literals moved to data read `GLFeel.f("gunfeel....")` or the table directly; both work.

No edit: `player.gd`'s 62 table reads, the bots (`bot_move_adapter.gd:82`, `bot_brain.gd:171`, `bot_trainer.gd`),
`WeaponInstance.f()`, `WeaponHolder.sprint_out_time` / `ads_move_mult` / `spread_deg` (they call `GLData.table` each
time).

Risks: (a) tests that mutate a table and forget to restore now leak into GLFeel's "current" (use `GLFeel.reset()` in
`after_each` of the new tests); (b) `max_hp` and `_stamina` are set once at `Player._ready` (`:259, 261`): a live
`max_health` change shows only after the next `perks_changed` (`:2556-2562`): leave health out of the panel;
(c) online, the preset must be the host's for everyone (item 4) or two players run at different speeds.

### 2.2 The panel's gate

- **Dev run** = any of: the process was started on the dev launcher scene (set a static `DevLauncher.used = true`
  in `ui/dev_launcher.gd:_ready`), the user argument `--dev`, or the environment variable `GL_DEV`. Not
  `OS.has_feature("editor")` (true for every launcher player). In a dev run F1 works offline at once.
- **Any other run**: a setting `tuning_panel` (off by default) in `GLSettings.values`, a row under a new
  "Developer" section of Settings > Gameplay. With it on, F1 works offline.
- **Online** (`Net.is_online()`): allowed only when `Net.lobby.get("cheats", false)` is true and the lobby is not
  public (`not bool(Net.lobby.get("is_public", true))`, or a direct ENet session with `Net.lobby` empty and the host's
  `cheats` flag sent in the state snapshot). The host turns `cheats` on in the lobby screen (a check box beside
  "Classic Rules", `ui/menu_lobby.gd:444`, greyed while "Public" is on; turning "Public" on clears it). Every player
  sees it in the lobby summary line (`menu_lobby.gd:306, 471`), which is the "every player is in" part: joining a
  lobby that shows CHEATS is the consent.
- A match where the panel changed a value, or that runs a user preset, is a practice match
  (`ProfileSave.practice = true`: no XP, no records, as Easter Egg Mode does).
- Without cheats an online match uses the host's shipped preset name (lobby setting `feel`), never a user preset.

### 2.3 Keys: what is free, and defaults for §8

`data/gravelight/input_defaults.json`: 50 actions; one `key`, one `mouse`, one `pad`, one `pad_axis` per action
(`GLSettings.apply_input_defaults`, `settings.gd:390-416`); no chord support in the table (a chord is code).

- **Keyboard, taken:** W A S D, Space, C, Shift, X, Q, E, V, G, Z, B, R, F, T, N, H, Y, U, J, I, Tab, Escape, `` ` ``,
  1 2 3, Ctrl, Alt, CapsLock, F6. Of these I (`jet_engine`), Alt (`jet_free_look`) and CapsLock (`jet_gunsight`) act
  only in the Ho 229's cockpit; H (`visor`) only on the Moon.
- **Keyboard, free:** letters **K L M O P**; digits **4 5 6 7 8 9 0**; **F1-F5, F7-F12**; Enter, Backspace, Insert,
  Delete, Home, End, PgUp, PgDn, the arrows, `, . / ; ' \`; `[ ]` (used by the dev weapon range only,
  `ads_range.gd`), `- =` (pause map zoom only, `pause_map_view.gd:511-513`). On foot also Alt and CapsLock.
- **Mouse:** left fire, right aim, middle ping (pinned to ping alone, `test_mark_orders.gd:342-351`), wheel = swap
  (`swap_weapon.wheel`). **Thumb buttons (X1, X2) are free**, but `GLSettings.MOUSE_BUTTONS` (`settings.gd:6`) only
  knows LEFT / RIGHT / MIDDLE: two dictionary entries to add.
- **Pad: every one of the 14 buttons and both triggers is bound.** A jump, B crouch, X reload + use, Y swap,
  LB tactical, RB grenade, L3 sprint, R3 knife, D-up ping (alone, pinned), D-down squad orders (hold = wheel),
  D-left minimap zoom + Rocket Jump (shared, pinned by `test_t294_rocket_man.gd:220-229`), D-right alt-fire, Menu
  pause, View scoreboard (hold), LT aim, RT fire. Free: nothing. Ways in: a chord (hold one, press another), or a
  shared button that yields by context as D-left does. D-right's alt-fire only does something on a few guns
  (`weapon_holder.gd:_alt_fire:1102`: the Lodestone, the Bell Dome, a `volley` gun, a select-fire / underbarrel row
  such as `m1_garand_up`).
- **Pins to respect:** X shared with no other action (`test_t294_rocket_man.gd:197-201`), F6 (`test_player_bot.gd:51`),
  H for the visor (`test_mondlicht_u10.gd:61`), D-up and middle mouse for ping alone, every new action needs a label
  in `MenuSettings.ACTION_NAMES` (`menu_settings.gd:11-30`; tests check it for visor, bot_mode, rocket_jump, jet_*).
- **There is no `prone` action today**: prone is "hold Crouch 0.45 s" behind the setting (`movement.json prone.hold`,
  `player.gd:767`). "Sprint + the prone key" needs a new action; the usual key, Ctrl, is the scoreboard's.

Defaults proposed for §8 (C1 proposes shove / dive / prone; these avoid the obvious picks for those):

| Action | Keyboard | Pad | Why |
|---|---|---|---|
| `tuning_panel` | **F1** | none (bind in Settings) | free, the order's own pick; dev tool |
| `tuning_ab` (hold) | **F2**; suggest the owner rebinds it to a thumb mouse button | none | must be holdable while moving and aiming; F2 is next to F1 for a first try, a thumb button is the comfortable one |
| `check_watch` (hold) | **O** | hold View (shared with the scoreboard: the wrist comes up while the squad panel shows) | free letter; on a pad nothing is free, and the scoreboard hold is the natural moment to look at the round |
| shove (C1's) | free candidates: thumb mouse button X1, Alt, 4, K | D-right when the held gun has no alt-fire; or a chord (L3 + R3) | listed only |

### 2.4 The gym: a new `test_gym`, leave `test_range` alone

Recommend **a new map** `gravelight/maps/test_gym/test_gym.tscn`, `map_id` `test_gym`, generated by a new
`gravelight/tools_src/gen_test_gym.gd`. Reasons:
1. `test_range.tscn` is stale against its own generator (8 of 13 perks, 20 of 31 guns) and the generator's layout
   no longer fits the data (1e): extending it means first repairing it, re-checking `test_interactable_facing` and
   every tool that hard-codes its coordinates.
2. `clip_feel` (the BEFORE / AFTER set), `smoke_feel`, `ads_range` and `shots_range` stand on the range's floor
   plan: BEFORE and AFTER must be filmed on identical geometry.
3. A 44 x 30 m hall cannot hold a 50 m lane, a pit and a wall-run wall; the gym wants about 70 x 40 m with a 6-8 m
   ceiling and an outdoor strip (snow footsteps need open sky: `_floor_surface:1823-1829` casts a ray up).
4. The range stays the players' "Shooting Range" (`main_menu.gd:311`); the gym is a dev place.

What the generator can reuse: `gen_test_range.gd`'s navmesh bake (`_process:38-63`), `_box:76`, `_node:101` and `MapRoot` setup (`_gameplay:113-170`);
`smoke_move_feel.gd:_build:99-116` (kerbs 0.05-0.45 m, a 0.18 x 0.30 m staircase, wall, box corner, doorway, 2 m
ledge, ramp: already the "stairs and kerbs" set); `smoke_feel.gd:101-106` (2.4 m wall, 0.9 m platform, sill).
Layout: spawn hall → a 3 m wide, 30 m corridor (distance marks every 5 m) → open room 20 x 20 m with the five
surface pads, low walls 0.9 / 1.1 / 1.5 / 2.0 m, the staircase and kerb row, a 3 m tall, 12 m long wall-run wall
(needs `parkour.wallrun_min_height` clearance) → a ledge over a pit whose floor is below the zombie kill plane (or the
gym sets `Zombie.kill_plane_y`) → a 55 m firing lane with targets at 10 / 25 / 50 m and a wall-buy board for all
31 guns laid out on a grid that fits → the dummy bay (5 marked points, a reset board).
Navmesh: bake as the range does, but `agent_max_climb` 0.25 will not link the pit or the low walls (good: dummies stay
put); the "walking toward you" dummy needs a flat path.

Wiring a new map id needs: `progression.json no_progress_maps` (`:20`), `vo_rooms.json` (`:29`, a "dry" row),
`maps/map_root.gd:343` (no intel), `world/jakub_companion.gd:234`, the exclusion lists in `test_horse_boss.gd:28`
and `test_sherman.gd:29` if those systems key on known maps, `tools/tests/test_interactable_facing.gd:25`,
`vfx.json surfaces` defaults (unknown map id falls back to stone / snow, fine), `DevLauncher.GL_MAPS`. No minimap
bake (the range has none either).

### 2.5 Weapon silhouettes

Nothing to reuse as a 2D picture. Three ways, in order of preference:
1. **Bake once, headless, from the game's own models** (recommended): a tool scene
   `gravelight/tools_src/bake_weapon_icons.gd` builds each gun with `WeaponModels.build(id)` (the call
   `build_chalk` wraps, `weapon_models.gd:2515`), collects its triangles (as `tools_src/sight_picture.gd:_tris:27`
   does), projects them side-on (barrel along +X, as `build_chalk:2526`), and fills them into an `Image`
   (256 x 96, white on transparent, 2x supersampled) → `assets/ours/ui/weapon_bar/<base_id>.png` + `SOURCE.txt` /
   `LICENSE.txt` ("ours: silhouettes drawn from the game's weapon models by tools_src/bake_weapon_icons.gd"; note the
   three CC-BY Sketchfab hero models' credits already in `assets/third_party/sketchfab`). No GPU, deterministic, runs
   in the cloud; the precedent for composing pictures without a viewport is `ui/player_card.gd:13-15`. A unit test
   checks one PNG per weapon id (31 base; upgraded rows use the base picture through `WeaponInstance.base_id()`).
   Run `python -I tools/assets_manifest.py --check` after.
2. Render them with a GPU through an orthographic `SubViewport` and an unshaded white override (`menu_model_view.gd`
   shows how a model sits in its own world): prettier edges, but needs a rendered run and cannot run headless
   ("a headless SubViewport can't render", `player_card.gd:13`).
3. Draw at run time from cached projected triangles (`Control.draw_colored_polygon` / a 2D mesh): no files, but the
   hero GLB guns have tens of thousands of triangles: too heavy to rebuild per HUD.

Melee (trench knife, e-tool) and the grenade get the same bake (`weapons.json melee`, `lethal`); wonder weapons keep
their own outline. The same PNGs serve UPDATE 24's wiki later.

### 2.6 Perk keys to add (suggested starting values; "add only")

| Perk (`perks.json` id, lines) | Today, tier I → IV (effects only) | Add (key: I / II / III / IV) | Reader |
|---|---|---|---|
| Marathon Malt (`marathon_malt`, 180-224) | I `unlimited_sprint`, `move_speed_mult` 1.1, `climb_max_h` 3.0 · II `move_speed_mult` 1.13, `sprint_out_mult` 0.35 · III `sprint_dodge_cooldown` 8, `_boost_mult` 1.15, `_boost_seconds` 1.5 · IV `sprint_knockdown_radius` 1.4, `_cooldown` 2.0 | `shove_stamina_mult`: 0.0 (all tiers) · `dive_getup_mult`: 0.7 / 0.6 / 0.5 / 0.4 | §6 shove cost · §2 dive get-up |
| Blastproof Bock (`blastproof_bock`, 311-357) | I `self_explosive_immune`, `fall_damage_immune` (unread), `slide_shockwave_damage` 450, `_radius` 3.3 · II `blast_heal` 25, damage 675 · III `_round_mult` 0.6, `_stagger`, radius 3.8 · IV `slide_shockwave_mult` 2.0, radius 5.0, `slide_kills_crawlers` | `dive_shockwave_damage`: 450 · `dive_shockwave_radius`: 3.3 · `dive_shockwave_min_fall_m`: 2.0 (tiers scale through `slide_shock_damage` / `slide_hit`) | §2 dive landing; fall damage reads `fall_damage_immune` |
| Trigger Tonic (`trigger_tonic`, 96-139) | I `reload_time_mult` 0.45 · II 0.4, `swap_time_mult` 0.6 · III fresh clip · IV shock rounds | nothing | exists |
| Twin Barrel (`twin_barrel`, 140-179) | I `fire_rate_mult` 1.5 · II 1.6, `recoil_mult` 0.7 · III `ammo_save_chance` 0.25 · IV `double_hit_every` 10 | nothing | exists |
| Hawkeye Brandy (`hawkeye_brandy`, 225-267) | I `sway_mult` 0.45, `ads_time_mult` 0.7, `head_damage_mult` 1.4 · II refund · III patience · IV chain | nothing | exists (`weapon_holder.gd:773`) |
| Packmule Porter (`packmule_porter`, 268-310) | I `weapon_slots` 3, `grenade_bonus` 1 · II `ammo_price_mult` 0.5, `grenade_bonus` 2 · III / IV round resupply | nothing | exists (`weapon_holder.gd:212`) |
| Ironhide Stout (`ironhide_stout`, 7-48) | I `max_health` 275 · II 330, `regen_delay_mult` 0.6 · III iron skin 0.3 / 2 s / 40 s · IV `last_stand_invuln_seconds` 3.0 | `shield_health_mult`: 1.5 / 1.75 / 2.0 / 2.5 | §6 shield health (host) |

Rules for whoever adds them: one perk per key (`stat()` returns the last owned perk's value; a key shared by two
perks needs `stat_max` or a product helper); a boolean default of `false` / a multiplier default of `1.0` at the
call site so nothing changes without the perk; Classic Rules keeps tiers off (`can_upgrade:774`) but the base
effects stay on; bots hold perks too (bonus perk, the round-30 kit): a bot with Marathon gets the free shove.

---

## 3. Collision map (files §7 and §8 edit that other sections also edit)

| File | §7 (T-356) | §8 (T-357) | Also edited by | How to keep it calm |
|---|---|---|---|---|
| `data/gravelight/perks.json` | new effect keys | | nobody else should | §7 owns it; §2 / §6 only read the keys named in the contract. |
| `gravelight/autoload/perk_manager.gd` | maybe a `stat` helper, proc names | | §6 (shield, shove procs) | Prefer zero edits: readers call `PerkManager.stat` at their own call sites. |
| `gravelight/player/player.gd` | perk reads at the dive / fall-damage sites | readouts accessor (`stamina_fraction`) | **§2 (controller, dive), §3 (camera), §6 (lunge, shove, shield speed)** | The hottest file. §7 and §8 hand their two small reads to §2's worker as contract lines instead of editing it. |
| `gravelight/weapons/weapon_holder.gd` | (none; ADS perk read stays at `:773, 3154`) | `refresh_feel()`, `spring_state()` | **§4 (everything), §5 (eject), §6 (melee, one-handed fire)** | §4 owns it; §8's two functions go in §4's branch or land after it. |
| `gravelight/ui/hud.gd` | weapon bar (better: a new `gravelight/ui/weapon_bar.gd` that `Hud` adds; `hud.gd` only hides `_weapon_label` / `_ammo_label` / `_nade_label` by the setting) | readouts overlay (better: the panel's own CanvasLayer) | §6 (shield health, shove cooldown prompt?), §4 (watch is 3D, not HUD) | Keep new UI in new files; one small block in `hud.gd` each. |
| `gravelight/ui/boss_hud.gd`, `ui/squad_feed.gd` | shift under / beside the bar | | nobody | §7 only. |
| `data/gravelight/ui.json`, `gravelight/ui/menu_kit.gd` (`SIZE_KEYS`) | bar sizes | panel sizes | nobody | Separate keys; merge by hand. |
| `gravelight/autoload/settings.gd` (`values`) | `weapon_bar` | `tuning_panel`, `feel_preset` | **§2 (`prone_enabled` default flips, a prone-off setting), §3 (FOV, "Reduce camera motion"), §6 (body shield switch), §9 (pad curve, aim assist)** | One dict literal, many one-line adds: the contract lists every new key and its line order; each branch adds only its own lines. |
| `gravelight/ui/menu_settings.gd` | "HUD" section row; `ACTION_NAMES` | "Developer" section row; `ACTION_NAMES` | §2 / §3 / §6 / §9 rows and action names | Same: the contract names the section each row goes in. `ACTION_NAMES` is one dict: add lines, never reflow. |
| `data/gravelight/input_defaults.json` | | `tuning_panel`, `tuning_ab` | **§2 (prone / dive), §4 (`check_watch`), §6 (shove, shield throw)** | The contract assigns every key and pad button before anyone edits (2.3); JSON merges badly: one action per line block, append at the end. |
| `gravelight/autoload/data.gd` (`TABLES`) | | `"gunfeel"` | §4 / §5 if they add tables | One line each. |
| `data/gravelight/movement.json`, `player.json`, `weapons.json` | | none (presets overlay them) | **§2, §3, §4, §5, §6** | §8 must not edit them: Heavy's numbers live in `feel_presets.json`. Other sections add NEW keys at today's-equivalent (Classic) values and put their Heavy targets in the preset file: this is the rule that keeps "Classic = today". |
| `data/gravelight/gunfeel.json`, `feel_presets.json` (new) | | owns the files and the loader | §2-§6 add keys and Heavy values | §8 lands the empty tables + `GLFeel` first (day one), others fill them. |
| `gravelight/autoload/net.gd`, `net/lobby_service.gd`, `ui/menu_lobby.gd` | | lobby `feel` + `cheats` | **§6 (host-decided shove / grab / shield RPCs)** | Different functions (`apply_lobby_rules` vs new RPCs); merge by hand. |
| `ui/dev_launcher.gd`, `tools_src/smoke_launcher.gd` | | gym + panel buttons | §10 (the other two buttons), §6 / §2 test scenes | One `U25_BUTTONS` table owned by §8; others send rows. |
| `gravelight/tools_src/gen_test_gym.gd`, `maps/test_gym/` (new) | | owns | §2 (dive ledge, bot nav guards), §5 (surface pads), §6 (dummies, pit) ask for features | Requests through the lead; one owner regenerates. |
| `tools_src/ai_soak.gd`, `gravelight/bots/bot_metrics.gd` | | `--feel` | §9 (Scrip per round) | §9 owns; §8 gives the one-line preset call. |
| `gravelight/tools_src/clip_feel.gd`, `feel_probe.gd`, `ads_check.gd` | | `--feel` | lead (BEFORE), §9 (FOV loop), §10 (AFTER) | Freeze `clip_feel`'s segments once BEFORE is taken. |
| `data/gravelight/progression.json`, `vo_rooms.json`, `maps/map_root.gd` | | `test_gym` id | nobody | §8 only. |

---

## 4. Open questions and surprises

Surprises (things the work order assumes that the code does not match):
1. **The game has no player fall damage.** Blastproof's `fall_damage_immune` (`perks.json:318`) is read by nothing;
   `_on_landed` (`player.gd:860`) only shakes. "Fall damage rules apply" (§2 dive) and "takes no fall damage" (§7)
   both need the system built first, and it changes every map with a drop.
2. **Aim-assist slowdown is already on** for pads (`player.gd:415-418`, x0.6, no setting). The order asks for an
   empty hook, off by default.
3. **Marathon Malt already gives unlimited sprint**, and **Hawkeye already speeds ADS by 30 %**: two of §7's
   suggestions are met today.
4. **"Dev build" is not detectable**: every way of starting the game, the players' launcher included, runs the
   editor binary on a clone. The panel's gate needs its own definition (2.2).
5. **The dev console has no online gate at all**: a client's command runs on the host (`net.gd:1385-1390`), in a
   public lobby too, and as the host's player (pid 1). The panel's "private lobby with cheats" rule would sit next
   to an open back door.
6. **`test_range.tscn` is stale** (8 perks, 20 guns) and its generator would now place 5 perk machines and 10 gun
   buys outside the hall.
7. **UPDATE 24 has not run**: no `merge_trailer.py`, no wiki, launcher 1.2.0. §10's trailer needs the T-285 tools
   plus new input ops in `clip_trailer`; §10's wiki line cannot be done here.
8. **The MoCap Online pack is in the repo** (Zombie Starter 2.7), contrary to the note the order quotes, but it has
   zombie clips only: nothing for first-person arms.
9. **`Play.bat` has no buttons**: it starts the main menu. The buttons are `DevLauncher.bat`'s
   (`ui/dev_launcher.gd`), and its "watch in a new window" buttons probably open off-screen since T-330
   (`core/settings.gd:190-196`); read from the code, not run.
10. **No `prone` action and no pad button left**: the dive's "sprint + prone key" needs a new action; on a pad it
    can only be a hold or a chord.
11. Two surface tables (5 footstep surfaces by name hints in `player.gd`, 9 impact surfaces in `vfx.json`), one
    casing tink for all of them.
12. `GLFeel.get(...)` as an API name is not possible (`Object.get`).
13. Dead data key `player.json ironhide_max_health` 250.

Open questions for the lead's contract:
- Q1. Is "Classic" the files and "Heavy" an overlay (2.1), or the other way round after the soak? Proposed: files
  stay Classic for good; the default is a word in `feel_presets.json`. Then tests that assert today's numbers pin
  `classic`; everything else runs the default.
- Q2. Which keys make up a weapon's "recoil profile", and do they live in the row's `feel` (the order's words) or
  its `recoil` block (where the pattern lives today)?
- Q3. Where does the top bar sit when a boss bar is up? Proposed: the bar is top centre at the HUD margin
  (y 44, about 64 px high, between the minimap's right edge and the squad feed's column); it publishes
  `WeaponBar.layout_bottom` (as the minimap does) and `BossHud`, the AIR gauge and `CardToast` start under it; with
  `minimap_position` "tr" the layout mirrors. Check at 1280x720 and ultrawide (`max_aspect` 2.4).
- Q4. Does "off" hide Scrip too? Proposed: no; only the weapon name, ammo, grenades.
- Q5. Does the console take the panel's online gate in this update?
- Q6. Online without cheats: is the match's preset the host's (lobby `feel`) or always the shipped default?
- Q7. Aim-assist: keep it on and make it data + a setting, or switch it off as written?
- Q8. Is a match with the panel used a practice match (no profile progress)? Proposed: yes.
- Q9. Do bots with Marathon / Blastproof / Ironhide get the new effects? `stat()` gives them by default; bots do not
  dive or use shields (the order), so only the free shove applies.
- Q10. The controller "at 30 and 144 Hz": render rate over the 60-tick physics, or the physics tick rate itself?
- Q11. Fall damage for zombies shoved off a ledge: today only a push with `land_damage > 0` that ends below
  `Zombie.kill_plane_y` (-15 m) kills. Does a shove off the Totenhafen quay (a few metres) kill? That is a new rule,
  not an existing one.

---

## 5. Appendix

### 5a. Readers of the tuning tables, and what they cache

| Reader | Table | Cached at start? | A live panel must |
|---|---|---|---|
| `player/player.gd:252-253, 297-298` (`_cfg`, `_mv`) | player, movement | The Dictionary reference only; values read at use. Cached values: `max_hp` (`:259`, refreshed by `_on_perks_changed:2556`), `_stamina` (`:261`), `floor_max_angle` / `floor_snap_length` literals (`:257-258`), capsule sizes from constants | nothing (in-place writes are seen) |
| `weapons/weapon_holder.gd:334-340` (`spread_deg`), `:373` (`ads_move_mult`), `:380` (`sprint_out_time`), `:398` (`sprint_reload_allowed`), `:2852` (camera), `:2878` (jump dip), `:212, 299, 562, 1535` | movement, player | no: `GLData.table(...)` each call | nothing |
| `weapons/weapon_holder.gd:_rebuild_gun:1902-1906` | weapons `feel` | **yes**: `_feel` is a merged copy per held gun (`feel_for:2647` builds a new Dictionary); `_hip`, `_hip_rot`, `_reload_tilt`, `_sprint_style` | call `refresh_feel()` |
| `weapons/weapon_holder.gd:ads_zoom:353-363` | weapons `feel.ads_zoom` | **yes**: `_zoom_cache` per weapon id + kit | clear it |
| `weapons/weapon_holder.gd:recoil_cfg:2803-2810` | weapons `recoil` | **yes**: `_recoil` per weapon id + kit | reset `_recoil_id` |
| `weapons/weapon_holder.gd:_update_rig_scale:2687` | weapons `feel.viewmodel_fov`, `viewmodel_compress` | no | nothing |
| `weapons/weapon_instance.gd:31-33` (`data`), `f():184` | weapons rows | reference to the row; read at use | nothing (never replace a row) |
| `weapons/weapon_kit.gd:543-557` | recoil (bench bars) | computed when the bench UI opens | nothing |
| `bots/bot_move_adapter.gd:82`, `bots/bot_brain.gd:171` (`_pcfg`) | player | reference | nothing |
| `bots/bot_trainer.gd:477, 584, 782, 940, 1024`, `bots/bot_aim.gd:1180, 1233` | player | no | nothing |
| `world/jet/jet_flight.gd:1140`, `world/bounds_guard.gd:181`, `world/interactable.gd:61`, `world/revive_point.gd:44`, `net/net_match.gd:200, 750`, `maps/map_root.gd:432`, `ui/coop_hud.gd:327`, `core/map/map_state.gd:766` | player / movement | no | nothing |
| `autoload/effects.gd:137` → `world/vfx/casing_pool.gd` | vfx `casings` | **yes**: `setup()` once | re-run setup (or §5 reads live) |
| `autoload/perk_manager.gd:_fx_cache:75` | perks tiers | **yes**, until `reset_match` | not in the panel |
| `ui/menu_kit.gd:_cfg:33` | ui.json | **yes** (static) | not in the panel |
| Tools and tests: `tools_src/move_rates.gd:111`, `smoke_feel.gd:118, 167`, `smoke_move_feel.gd:131`, `ads_check.gd:373`, `ads_range.gd:110`, `vm_shots.gd:59` | | read at run | pin a preset |

### 5b. Tests and smokes that pin things §7 / §8 touch

- **Input defaults:** `test_t294_rocket_man.gd:185-201` (X shared with no action; has a key and a pad button; an
  `ACTION_NAMES` row), `:220-229` (D-left only for rocket_jump and minimap_zoom); `test_mark_orders.gd:342-351`
  (ping = middle mouse and D-up, nothing else on either; alt-fire has no mouse button); `test_player_bot.gd:48-58`
  (F6 only for bot_mode); `test_mondlicht_u10.gd:60-62` (visor = H); `test_bots_u02.gd:176` (bot_command exists);
  `test_t295_flight.gd:138, 148` (every jet action has a name); `test_squad_panel.gd:104`. No test counts the
  actions: adding is safe.
- **Settings:** no test counts keys. `test_gfx_settings.gd` (graphics presets), `test_ui_polish_t218.gd:66`
  (three subtitle sizes). `smoke_menus`, `smoke_menus_pad` open Settings by simulated input (new rows are fine).
- **HUD:** `test_hud_stamp_perks.gd` (reads `Hud._stamp_label`, `_stamp_panel`; the perk row comes back),
  `test_ui_theme.gd:16-35` (ui.json has the listed blocks; every `MenuKit.SIZE_KEYS` and `FONT_KEYS` entry exists),
  `:64-96` (the HUD root carries the theme), `:98-111` (no `SystemFont.new()`), `:114-138` (HUD margin, ultrawide),
  `test_gunfeel.gd:64-78` (hit marker), `test_squad_social.gd`, `test_squad_panel.gd`, `test_player_card.gd`,
  `test_t265_tick.gd:187`. Rendered: `tools_src/shots_hud.gd`, `shots_squad_hud.gd`.
- **Perks data:** `test_perks.gd:144-163` (13 perks, required fields, unique shapes, 2-letter abbr, a cap glyph),
  `:101-108` (values), `test_perk_caps.gd:26, 53, 73` (one glyph per perk), `test_perk_layout.gd:114, 142, 193, 199`
  (13 dealt), `test_perk_tiers.gd:48-64` (tiers 2-3: cost rises, name, desc, a new key), `:148-153`,
  `test_perk_tier4.gd:67, 186`, `test_perk_skyhook.gd:51-54`, `test_perk_magpie.gd`, `test_rocket_man.gd`,
  `test_t245_companion_perks.gd`, `test_t294_climb.gd:113-114`. Adding effect keys breaks none; adding a 14th perk
  would break five.
- **Weapons / feel data:** `test_weapons.gd:5-13` (13 required fields, > 10 weapons), `test_feel_u02.gd:58-65`
  (the sprint-out table by class), `:109` (SMG ADS 0.18 s), `test_ads_alignment.gd`, `test_ads_sight_geometry.gd`,
  `test_m1911_kit.gd`, `test_weapon_kit.gd`, `test_reload_sprint.gd`, `test_move_feel.gd:68-78` (ranges for
  coyote / buffer / fall gravity / turn boost; steps end under the mantle's `min_h`; `step.bots` false),
  `test_movement_perf.gd:64-246` (TickSpring), `test_parkour.gd`, `test_horse_gait.gd:131-132` and
  `test_horse_boss.gd:123` (a gallop outruns a sprint, a horse's walk is slower than a man's, the horse boss is
  slower than a sprint: relations a faster Heavy preset must still satisfy if it is the default).
- **Maps / launcher:** `tools/tests/test_interactable_facing.gd:25` (loads `test_range.tscn`),
  `test_progression.gd:138`, `test_progression_u22.gd:110`, `smoke_launcher.gd:122-153`, `smoke_feel.gd`.
- **Egg guard:** `test_u11_egg_guard.gd` (quest files only).
