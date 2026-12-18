# UPDATE 39 and the playtest order: what they own, what they added, where UPDATE 40 collides

Checkout read: `.wt/u40-00`, branch `u40-00`, HEAD `cfb03e510` (2026-12-17 21:38). Read-only audit; nothing run.

**Headline (changes the premise of section 0):** in the local refs, `master` and `origin/master` are now `f2ad7d82f` "Merge One Front and Ethan's Crossroads playtest fixes into master" (21:44). It contains this HEAD plus 7 commits (`git log HEAD..master`), 0 behind. UPDATE 39 is therefore **merged**; one further commit `10bc845ff` (T-513, idle armour) sits only on `u39-07`. `u40-00` can fast-forward to master. Details in 3 and 6.

## 1. Files read (path, lines)

| Path | Lines | How read |
|---|---:|---|
| docs/work_orders/UPDATE_40.md | 196 | whole |
| docs/u39/PLAN.md, SECTION_3..7.md, REGRESSIONS.md, MODELS.md, wiki.md, BAR.md | 161, 22, 22, 16, 10, 95, 199, 54, 73, 36 | whole |
| docs/ETHAN_PLAYTEST.md | 363 | whole |
| docs/DECISIONS.md | 1664 | 1433-1664 whole; every T-number in the file indexed by grep |
| PROGRESS.md | 257 | 1-70 |
| morning/NEEDS_DEVIN.md | 380 | 1-150 |
| docs/NOT_DONE.md | 130 | whole |
| gravelight/tools_src/egg_guard.gd, egg_guard_snapshot.gd | 60, 12 | whole |
| gravelight/tests/unit/test_u11_egg_guard.gd, fixtures/u11_egg_guard.json | 23, 158 | whole |
| data/gravelight/quests/map00_radio.json, bell_ritual.json, perk_layout.json, world_links.json | 64, 38, 64, 39 | whole |
| data/gravelight/crucible_effects.json, range_sandbox.json, extractions.json, army_transport.json, front_practice.json | 32, 21, 12, 8, 12 | whole |
| gravelight/weapons/crucible_effects.gd, crucible_hit.gd | 270, 22 | whole |
| gravelight/maps/test_range/range_controls.gd, gravelight/ui/front_practice.gd | 125, 128 | whole |
| gravelight/world/front_valley.gd, world/extraction/extraction.gd | 263, 252 | 216-263; 1-40 plus function index |
| Play.bat, DevLauncher.bat, launcher/src/playtime.js | 9, 14, 21 | whole |
| `git diff 88a45bae9 HEAD` of profile_save.gd, game_state.gd, main_menu.gd, menu_character.gd, menu_lobby.gd, pause_menu.gd, map_cards.gd, quest_manager.gd, round_manager.gd, project.godot, feed.json, check.js, package.json, sherman.json, vehicle_bots.json, jet.json, rounds.json, map00.json, web_pack_lists.gd | | whole diffs |
| same diff of weapon_holder.gd (4310 lines) | | first 140 diff lines + all hunk headers |
| same diff of net.gd (1622), net_match.gd (1840), map_root.gd (668), lobby_service.gd, bot_ee.gd, bot_ee_hub.gd | | hunk headers only |
| `git diff HEAD u39-07` of DECISIONS, PROGRESS, SECTION_7, REGRESSIONS, MORNING_REPORT, ONLINE, net.json | | whole |

Not read (bodies): deep_bell.gd, bell_*.gd, the 24 front_*.gd, crucible_fx.gd, range_sandbox.gd, army_*.gd, net.gd, net_match.gd. Claims about them below are limited to what the diffs and greps show.

## 2. What exists today (precise: classes, functions, signals, data keys with example values, profile keys, tests)

### 2a. Size of the two orders (base `88a45bae9` = old origin/master, to HEAD)

723 files, +35,386 / -887. By folder: assets/ours 154, gravelight/tools_src 138, gravelight/world 120, gravelight/tests 55, data/gravelight 44, morning/screenshots 40, docs/u39 21, gravelight/enemies 18, gravelight/bots 15, gravelight/weapons 12, gravelight/ui 12, docs/ethan 12, gravelight/maps 11, gravelight/autoload 8, launcher 20 (all subfolders), root 4 (ASSETS.md, PROGRESS.md, Play.bat, project.godot), core/map 2.
Playtest order alone (`88a45bae9..79828d553`): 186 files. After it (UPDATE 39 plus playtest follow-ups): 567 files.

**Untouched since the base (0 changed files):** `gravelight/progression/` (whole folder), `supabase/`, `data/gravelight/weapons.json, weapon_locker.json, store.json, challenges.json, medals.json, friends.json, perks.json, jet_weapons.json`, `gravelight/autoload/perk_manager.gd`, `weapons/weapon_instance.gd`, `weapons/weapon_models.gd`, `ui/hud.gd, menu_kit.gd, menu_stats.gd, menu_challenges.gd, menu_friends.gd, menu_store.gd, menu_muster.gd`, `player/muster.gd`, `net/squad_social.gd, signaling.gd`, `DevLauncher.bat`, `ui/dev_launcher.gd`, `docs/STORE.md, PERFORMANCE.md, CANON.md, WEAPON_MODELS.md, NOT_DONE.md`. `gravelight/net/friends.gd` and `gravelight/net/identity.gd` do not exist under those names (the order's list is loose; not verified where they live).

### 2b. (a) What UPDATE 39 owns

| Group | Files and tables |
|---|---|
| **Bell egg** (Drowned Bell, Inn side) | data: `bell_ritual.json` (keys `echoes` 5, `claim` "totenglocke", `require_power_before_sidings` true, `cache_substitutes_for_echoes` true, `bells[] {id, intro_s, reward, opening}`), `bell_guardians.json`, `bell_presence.json`. code: `gravelight/world/deep_bell.gd, bell_claim.gd, bell_guardian.gd, bell_combat.gd, bell_presence.gd, quest_bell.gd, inn_deep.gd`, `weapons/totenglocke.gd`, the claim checks in `weapons/weapon_holder.gd:450,479,704`, `weapons/weapon_kit.gd:417`, `world/weapon_parcel.gd`, `world/crucible.gd`, stand-in actors `enemies/screamer.gd, foreman.gd`, `bots/bot_crossroads.gd`. scene `maps/practice_bell.tscn`. tests `test_bell_claim.gd, test_bot_bell.gd`; smokes `smoke_bell_cantor/rail_warden/last_toll.tscn` (script `smoke_bell_duel.gd`), `smoke_claim_online`, `smoke_guardian_online`, `smoke_u36_deep`. Guard: `tools_src/egg_guard.gd:51-59` + fixture key `bell_ritual.json` |
| **Joined map** | scenes `maps/front_inn.tscn, front_valley.tscn, practice_front.tscn`; `maps/map_root.gd` (`@export var one_front` :14, about a dozen `one_front` branches); data `world_links.json` (keys `valley_origin` [190,0,150], `road/train/bomber/fighter {type, points, cost(s), cooldown, duration, requires}`, `horde`, `stream`, `chart`, `crossing*`); `front_road.json, front_train.json, front_strip.json, front_landscape.json, front_war.json, front_armour.json, front_armour_art.json, front_bomber.json, front_fighter.json, front_cabinets.json, front_practice.json`; code `gravelight/world/front_*.gd` (21 files) + `world/jet/front_fighter.gd, front_wing.gd`, `world/landscape/front_relief.gd`, `bots/front_bot.gd, front_pilot.gd`, `ui/front_practice.gd`; `core/map/map_data.gd, map_state.gd`, `autoload/map_packs.gd`, `net/snapshot_budget.gd`, `autoload/quest_manager.gd:55-58,80-81,749-760`; docs `docs/WORLD_LINKS.md`, `docs/u39/*`; tools `tools/u39_smokes.py`, `tools/trailer/one_front.py`, `tools/test_web_reels.py`, `tools_src/blender/front_metal.py, world/front_armour.py, world/front_perks.py`, `tools_src/web_pack_lists.gd`; assets `assets/ours/world/front_armour` (18 files), 15 folders `front_perk_<perk>` (9 files each); 11 unit scripts `test_front_*.gd`; 19 smokes `smoke_front_*.tscn` |
| **perk_layout and cabinets** | `data/gravelight/perk_layout.json:9-26` block `one_front` (perk id -> `{inn, valley}` spot ids, 15 rows); `front_cabinets.json`; `world/perk_layout.gd` (33 lines changed), `world/perk_machine.gd` (51 lines changed), `world/front_perks.gd, front_cabinet.gd`; tests `test_front_perks.gd, test_front_perk_art.gd`; smokes `smoke_front_perks, smoke_front_cabinets`; `gallery_front_perks.gd` |
| **Vehicles' flight code** | U39 edits: `world/jet/jet_flight.gd, jet_hub.gd, jet_autoland.gd, jet_landing_mod.gd, jet_instructor.gd`, `world/airfield/ho229.gd`, `bots/jet_bot_pilot.gd`, `world/flak_line/flak_emplacement.gd`, `world/sherman/sherman_event.gd, sherman_tank.gd, air_raid.gd, stuka_plane.gd`, `world/motorcycle/motorcycle.gd`, data `jet_assist.json, sherman.json, vehicle_bots.json` (new blocks `front_escort`, `front_flak`). Playtest edits: `jet_flight.gd, jet_missiles.gd, jet_targets.gd, jet_assist_hud.gd, jet_target_hud.gd, jet_controls_mod.gd`, `airfield/ho229_model.gd, evac_bomber.gd`, `sherman/fire_patch.gd`, data `jet.json, jet_assist.json, jet_controls.json`. `jet_weapons.json` untouched |
| **Schedule changes** (data, already live) | Sherman arrives round **25** (was 30), dive bomber round **35** (was 40): `data/gravelight/map00.json` `sherman_event.arrive_round/stuka_round`, T-471. Army convoy vote stays round 30. Hostile Tiger/IS-2 from round 16 on One Front (T-472) |

### 2c. (d) What the playtest order added that UPDATE 40 builds on

| Feature | Data | Code and entry points | Tests |
|---|---|---|---|
| **Crucible tier effects** (T-440) | `data/gravelight/crucible_effects.json`: `tiers[4]` (""/Ember/Storm/Wild with `effects`), `boss_damage_mult` 0.35, `wild_chance` 0.55, blocks `burn, shock, freeze, blast, turn` each with `chance, cooldown_s, damage, health_fraction` + own keys | `weapons/crucible_hit.gd:6` `confirmed(p, w, z, before, origin, point)` and `:14` `projectile(z, before, pid, id, origin)`; resolver `weapons/crucible_effects.gd:54` `hit(...)` (host only: `Net.is_authority()` :55; needs `w.upgraded and w.tier >= 1`), `:24` `roll(tier, sample, blocked, tick)`, `:17` `tier_name`; per-shooter cooldowns in Player meta `crucible_cooldowns` (:5, :60-75). Call sites: `weapon_holder.gd:1000, 1178, 1304`, `net/net_match.gd:527` (remote hits), `bots/bot_aim.gd:727`, `weapons/projectile.gd:70, explosion.gd:32, totenglocke.gd:202, undertow.gd:191,196`. FX `crucible_fx.gd` via `Net._rpc_fx_of` kind `crucible` (`net_match.gd:832`). Tier on the gun: `WeaponInstance.tier` (`weapon_instance.gd:13`), `max_tier()` :109; `give_weapon(id, tier)` `weapon_holder.gd:449`; net entry index 6 = tier, index 7 = kit (`weapon_holder.gd:714-717`); forge `world/crucible.gd:430-441, 511` | `test_crucible_effects.gd, test_crucible_control.gd, test_crucible_fx.gd`; `smoke_crucible_rounds`, `smoke_crucible_online` |
| **Shooting-range sandbox** (T-441) | `data/gravelight/range_sandbox.json`: `min_damage` 0.1, `max_damage` 100, `max_money` 999999, `max_count` 24, `boss_cap` 3, `enemies{9}` | commands `maps/test_range/range_controls.gd` (`available, options, set_damage, set_money, set_character, set_ability, equip(id, tier), spawn(id, count)`; guard `_map()` :9-21 = offline, authority, scene is test_range); UI `ui/range_sandbox.gd` (signal `resume_requested`), opened from `ui/pause_menu.gd:647-654, 765`; state `GameState.range_damage, range_ability` (`autoload/game_state.gd:13-14, 145-195`), applied at `enemies/zombie.gd:3555`, `foreman.gd:569`; `ZombieDirector.spawn_range` `zombie_director.gd:955` | `test_range_character.gd`; `smoke_range_sandbox` (132 loadouts = 33 weapons x 4 tiers) |
| **Round-30 exfil** (T-439) | `data/gravelight/extractions.json` (`army {map, round 30, transport, seconds{arriving 5, offer 45, leaving 5, evacuating 7}}`), `army_transport.json` | `world/extraction/extraction.gd` (host clock; `request_vote`, `net_by_vote`, `resync_peer`; sets `GameState.stats["evacuated"] = true` :126), `army_transport.gd, army_lorry.gd`, `ui/extraction_ballot.gd`; shared lock `MapRoot.claim_departure` `map_root.gd:575` | `smoke_army_exfil`, `smoke_army_online` |
| **Saved playtime** (T-442) | `data/gravelight/progression.json` `playtime_checkpoint_seconds` 120 | profile key **`playtime_seconds`** (float): `autoload/profile_save.gd:136-145` `_advance_playtime`, `:148-152` gate (PLAYING, not practice, tracked, not headless path, scene is MapRoot, no `ArrivalFade`), `:163` new profile, `:239` migrate (clamped, **no version bump: `CURRENT_VERSION` stays 6**, :8). Launcher: `launcher/src/playtime.js` reads only that key from `gravelight_profile.json`; `main.js, preload.js, renderer/app.js, index.html, styles.css` | `test_playtime.gd`, `smoke_playtime`, `launcher/tests/playtime.js` |
| **Practice / no-progress rule** | `progression.json` `no_progress_maps` ["test_range","test_gym"] | `profile_save.gd:1495-1499`: `practice = no_prog.has(map) or EggMode.on() or GLFeel.deviates() or cheats lobby`; `cur_match.active = not practice`; `mark_practice()` :1446; headless guard :70-72, :554-561 (`HEADLESS_PATH` "user://_headless_profile.json") | `test_progression.gd` (edited by the playtest) |
| **Play.bat shortcuts** (T-489) | `front_practice.json` | Play.bat passes `-- --one-front`; `ui/main_menu.gd:79` `_shortcuts`, `:159` opens column "One Front", `:353-367` rows; `ui/front_practice.gd` `LESSONS` const + `launch()` (calls `ProfileSave.mark_practice()` :50); `ui/menu_character.gd` `FRONTS`, `start_on_front` | `smoke_front_shortcuts` |

### 2d. Classic Rules today (the toggle rule 3 leans on)

Setting key `classic_rules` (default false: `gravelight/autoload/settings.gd:91`, `data/settings_defaults.json:33`). Label today: "Classic Rules (no character traits)" (`ui/menu_settings.gd:142`, `ui/pause_menu.gd:672`). Central helpers: `GameState.traits_enabled()` `game_state.gd:200`, `Muster.classic_rules()` `player/muster.gd:333`. Gates found: `perk_manager.gd:168, 778, 824, 880`, `bot_squad.gd:285, 378`, `zombie.gd:538`, `body_shield.gd:41`, `takedowns.gd:140`, `hard_truth.gd:54`, `bank_account.gd:105`, `progression/store_armory.gd:17`, `muster.gd:318`. Online: host value rides the lobby (`net/lobby_service.gd:297` `"classic"`) and is applied to clients for the match and restored after (`autoload/net.gd:1245-1248`).

### 2e. (c) T-numbers

- Highest in this checkout: **T-509** (`docs/DECISIONS.md:1662`). On master: **T-512**. On `u39-07`: **T-513**. No ref holds a higher one. **UPDATE 40 starts at T-514.**
- The file is not in numeric order: the last paragraph is T-490 (:1664); T-416 follows T-433 (:1436). Find the maximum by grep, never by tail.
- Numbers that appear nowhere on any local or remote-tracking ref: **T-423..T-431** and **T-488**. Older gaps: T-132, T-169, T-308..T-319, T-321..T-329, T-340..T-348.
- Numbers with two different bold paragraphs: T-051, 060, 071, 266, 272, 273, 276, 289, 297, 350, 353, 358, 360, 368, 369, 370, 371, 374, 375, 377, 380, 391, 416, 417, 418.

## 3. How it is wired (who calls what and when; host or client authority; test and headless seams)

- **Branch state** (`git rev-list --count`): master/origin/master `f2ad7d82f` = HEAD + 7; `u39-09` `b17d39c00` = HEAD + 6 (inside master); `u39-07` `10bc845ff` = master + 1; `u39-00..06` and `playtest/ethan-crossroads` (`3a15e9cd6`) are fully inside HEAD. Worktrees exist for `u39-00..07, u39-09, u39-publish` (detached at master), `ethan-verify`, and `C:/Users/Devin/PROJECTS/gravelight` (branch `playtest/ethan-crossroads`, tip already in HEAD; its uncommitted state not read).
- **What master has that HEAD lacks** (16 files, +342/-13): `gravelight/autoload/net.gd` (+12, ENet drain T-511), `data/gravelight/net.json` (`enet_drain_s` 6.0), `bots/bot_perception.gd` (T-510), `tests/unit/test_bot_brain.gd, test_map00_art.gd` (navmesh fingerprints T-512), new `smoke_front_reserve_online`, `docs/DECISIONS.md` (+T-510..512 appended at end of file), `PROGRESS.md` (new RESUME line), `morning/MORNING_REPORT.md` (+26 at top), `docs/ONLINE.md`, `docs/u39/REGRESSIONS.md, SECTION_7.md, soak_after*.csv`.
- **What only u39-07 has** (6 files): `gravelight/world/front_armour.gd` (+4), `tests/unit/test_front_armour.gd`, `PROGRESS.md`, `docs/DECISIONS.md` (T-513), `docs/u39/REGRESSIONS.md, SECTION_7.md`. PROGRESS there: "Collect the fresh master GUT result and merge the idle-armour guard."
- **Egg guard:** `test_u11_egg_guard.gd:13` asserts the file count equals the fixture's; `:20-23` every part equal and no new part. `egg_guard.gd:33-50` hashes every `data/gravelight/quests/*.json` whole (`_file`), every top-level key (`key:<k>`) and every step (`step:<id>`), keys starting `_` stripped. `egg_guard_snapshot.gd` rewrites the **whole** fixture from `digest_all()`.
- **First map's main egg:** `data/gravelight/quests/map00_radio.json`, `version` 2, **two steps** (`s1_notes` collect 3 `radio_note`; `s2_tune` sequence on `radio_m0` with inputs 3.120 / 5.785 / 7.440). Final rewards sit on `s2_tune.on_complete` (:51 `flag map00_complete`, `unlock_map map01_kaltenbrunn`, `xp 5000`, `archive glasmacher_calling`) and the quest's `on_complete` (:59-63 `grant_all_perks`). Map 1 also unlocks by round 10 (`data/unlocks.json:11`, `ui/menu_character.gd:27`).
- **The same egg file runs in One Front:** `smoke_front_session.gd:69` expects both `map00_radio` and `map01_requiem` loaded; `smoke_front_quests.gd:6`; `ui/map_cards.gd:41` gives both front starts `"egg":"map00_radio"`. `front_valley.quest()` (`front_valley.gd:216-217`) only rewrites quests whose id begins `map01_`.
- **Ids keyed on `map00_radio`:** `progression.json:677` (`main_egg`), `challenges.json:1410`, `data/unlocks.json:11`, `objectives.json:92, 872`, `ai/player_bot.json:136`, `cosmetics/cards.json` (5 hits), `citations.json`, `ui/menu_scene.gd:157`, `world/field_radio.gd`, tests `test_bot_ee.gd` (21 hits), `test_quest_graph.gd` (19), `test_objective_log.gd` (17), `test_bot_planner.gd`, `test_player_bot.gd`, `smoke_ee_bots.gd` (12), `tools_src/ai_soak.gd` (10).
- **Authority:** Crucible effects, forged tiers, the extraction clock and vote, bell claims are host-resolved (`crucible_effects.gd:55`, `extraction.gd:28`, T-437). Playtime is counted locally per peer (`profile_save.gd:148`).
- **Headless seam:** a run with no window can never write the real profile (`profile_save.gd:554-561`). A **rendered** run (off-screen included) is not covered by that guard.
- **Smoke runners:** `tools/run_smokes.sh` runs every `gravelight/tools_src/smoke_*.tscn` serially (233 scenes now), 1,200 s wall each (3,900 for letzte_fahrt), third argument = feel preset. `tools/u39_smokes.py --godot PATH [--only ...]` runs `smoke_bell_*` and `smoke_front_*` and writes `.smoke_logs/front/summary.json`. GUT dirs: `.gutconfig.json` (`res://tests/unit/`, `res://gravelight/tests/unit/`; 403 scripts in the second).

## 4. The work order against what exists (a table: clause | exists? | evidence path:line | what must be added)

| Clause | Exists? | Evidence | What must be added / done |
|---|---|---|---|
| S0 "If UPDATE 39 has merged to master, branch from master" | Yes, merged | master `f2ad7d82f` contains HEAD | Fast-forward `u40-00` (clean, HEAD is an ancestor) before the first commit; watch for `10bc845ff` landing |
| S0 "do not touch its branches or worktrees" | 10 u39 worktrees present | `git worktree list` | Read-only towards `.wt/u39-*`; new worktrees `.wt/u40-*` |
| S0 "stay out of the files it is changing" | Lists in 2b | | Still applies to `gravelight/world/front_armour.gd` + its test until T-513 merges |
| S0 "Pack-a-Punch tier effects ... if they have landed" | Landed | 2c row 1 | A2 attachments must pass through `crucible_hit.confirmed`; tune only in `crucible_effects.json` |
| S0 "shooting-range sandbox ... if landed" | Landed | 2c row 2 | Gunsmith preview / test-fire can reuse `range_controls.equip`; it has no attachment argument today |
| Rule 3 Classic Rules turns every Part A bonus off, stats and XP still record | Toggle exists, lobby-synced | 2d | One helper for all Part A gates (suggest `Muster.classic_rules()`); label text needs widening; stats path must not sit behind the gate |
| A1 "extend the existing rank and XP" | `progression.json` (797 lines) untouched by U39 | 2a | Other readers |
| A5 "time played total / per map / per character / per mode" | Only a total | `profile_save.gd:142` | Per-map, per-character, per-mode split at the same call; keep `playtime_seconds` (the launcher reads it) |
| A5 "launcher shows hours played and a short summary" | Hours only | `launcher/src/playtime.js:13` | Extra keys through the same IPC file read; `launcher/tests/playtime.js` |
| A5 "save migrated from the old version" | v6, migrations 2..6 | `profile_save.gd:8, 244-306` | v7 migration; playtime was added without a bump, so v6 files exist with and without it |
| A7 Sherman loadouts, vehicle XP | Sherman schedule moved | `map00.json` sherman_event 25/35 | Build on round 25; `sherman.json`, `vehicle_bots.json` now carry U39 blocks |
| A7 "bots pick sensible vehicle loadouts" | `front_escort` bots fly their own Ho 229s | `vehicle_bots.json` | Loadout pick must cover escort bots (`bots/front_pilot.gd`) as well as `jet_bot_pilot.gd` |
| Part B "about twice as many steps" | 2 steps today | `map00_radio.json:9-57` | About 4+ steps; final rewards move to the new last step unchanged |
| Part B "separate from the bell egg ... do not touch" | Bell egg = `bell_ritual.json` + bell code | 2b | Leave the `bell_ritual.json` fixture key byte-identical |
| Part B "update the egg guard's expected data for this egg only" | Snapshot tool rewrites all | `egg_guard_snapshot.gd:7-9` | Run it, then confirm the fixture diff touches only the `map00_radio.json` block |
| Part B "teach the bot planner; keep the bot egg-completion soak passing" | `bot_task` per step; `bot_knowledge` | `map00_radio.json:7, 12, 33` | `bot_ee.gd` / `bot_ee_hub.gd` were edited by U39 (74 and 10 lines changed); `smoke_ee_bots`, `smoke_egg_mode`, `ai_soak.gd` |
| Part B "needs an item from a boss in the church" | Not verified which boss lives in the church | | Other reader; co-op clients see homage bosses as plain zombies (NOT_DONE A14) |
| S10 "full unit suite and every smoke" | 233 smokes; ledger run of 209 summed 31,669 s (8.8 h) | `u39-07:docs/u39/REGRESSIONS.md` | Budget a night; expect the known reds in 8 |
| S10 "performance inside the frame budget" | Baseline already misses on One Front | `docs/u39/SECTION_7.md` tables, `SECTION_3.md:20` | Prove a before/after delta on the same scene, not an absolute pass |
| S12 "Play.bat buttons" x5 | Play.bat = main-menu column behind `--one-front` | `main_menu.gd:79, 353-367` | New rows + a lessons-style table; test like `smoke_front_shortcuts` |
| S12 trailer in the launcher | Feed order and bundled film are pinned by tests | `launcher/tests/check.js:132, 222, 593-610`, `launcher/package.json` `extraResources` | Three assertions + `extraResources` change with each new lead trailer |

## 5. Extension points (where new code and data should attach so nothing is rebuilt)

- **Part A gate:** call one helper (`Muster.classic_rules()`, `player/muster.gd:333`) from every new bonus; `progression/store_armory.gd:17` already does this for a Store bonus, which is the pattern to copy.
- **Attachments vs Crucible:** the tier travels as `give_weapon(id, tier)` and net entry index 6; the existing kit travels at index 7 through `WeaponKit.decode` (`weapon_holder.gd:714-717`) and in `kit_sig()` (:753). Add attachment data inside the kit entry, not as a new array index, so joined-match snapshots (`net_match.gd:1038` `pack_world`) keep their shape.
- **Stats hooks already firing:** `GameState.stats["evacuated"]` (`extraction.gd:126`); Crucible effect damage reaches `Zombie.take_damage` with the shooter's pid, the gun id and a kind (`&"shock"`, `&"explosive"`, `&"fire"`, `&"shatter"`: `crucible_effects.gd:118, 159, 172, 250, 258`), so kills by effect credit the weapon without new plumbing.
- **Per-map/character/mode time:** inside `_advance_playtime` (`profile_save.gd:136`), where `elapsed` is already known and gated.
- **Test profiles and shortcuts:** follow `ui/front_practice.gd` (a const table + `launch()`), one extra `match` arm in `main_menu.gd:column_rows`, hints via `LESSONS[..][2]` (`main_menu.gd:465`), no new hard-coded rows in `LINK_HINTS`.
- **Part B data:** extend `map00_radio.json` in place (same `id`, `version` 3) because every consumer keys on the id (3, "Ids keyed on"). New step types need `QuestManager.validate` (`quest_manager.gd:82`, not read).
- **New smokes:** name them `smoke_*.tscn` in `gravelight/tools_src/` so `run_smokes.sh` picks them up; two-peer ones follow `smoke_crucible_online` / `smoke_army_online` (each starts its own second process).
- **Web packs:** new model folders need an owner in `tools_src/web_pack_lists.gd` (U39 added `FRONT_STARTS` and the joined pack union, :25, :90-97, :233-238).

## 6. Hazards (UPDATE 39 files, the egg guard, the real profile, performance, the web build, net authority, anything fragile)

| # | Hazard | Evidence | Mitigation |
|---|---|---|---|
| 1 | **Stale base.** Work begun on `cfb03e510` misses 7 master commits, among them `net.gd` and `DECISIONS.md` | 3 | Fast-forward first; `docs/u40/` and `docs/work_orders/UPDATE_40.md` are untracked here and absent from master, so they survive it |
| 2 | **T-513 still outside master**, touching `front_armour.gd`, `PROGRESS.md`, `DECISIONS.md` end-of-file | 3 | Do not edit `front_armour.gd`; expect one more end-of-file conflict in DECISIONS/PROGRESS |
| 3 | **Egg guard is all-or-nothing.** A new file in `quests/` fails the count assert; the snapshot tool rewrites every block | `test_u11_egg_guard.gd:13`, `egg_guard_snapshot.gd` | Extend the existing file; review the fixture diff by block; a drifted hash elsewhere must be investigated, not snapshotted |
| 4 | **Part B changes One Front too** (same quest file) | `smoke_front_session.gd:69`, `map_cards.gd:41` | Rerun `smoke_front_quests`, `smoke_front_session`; new step positions must be Inn-side or handled by a joined-map path that U39 owns |
| 5 | **Real profile in rendered runs.** The guard covers headless only; the order approves off-screen rendered runs; the owner's save was altered before and a restore is still pending his word | `profile_save.gd:554-561`; `morning/NEEDS_DEVIN.md:69`; NOT_DONE C5 | Every rendered tool and the two "test profile" buttons set their own `ProfileSave.path` (a `_qa_`-style file) before load; never copy over the real file |
| 6 | **Magic-number guard on hot files.** `test_u25_no_magic_numbers.gd:167` scans listed functions of `weapon_holder.gd` (55 functions over three entries), `player.gd` (59), `zombie.gd` (25), `net_match.gd`, `net.gd`, `lobby_service.gd`, `bot_aim.gd`, `effects.gd` | `tests/unit/data/u25_magic_scope.json` | Numbers go to JSON (the order says so anyway) or carry `# literal-ok: why` |
| 7 | **Source-scanning tests.** `test_transitions.gd:64-76` reads `net.gd`, `menu_character.gd`, `exfil_point.gd`; `test_u28_power.gd:82` and `test_u25_gym.gd:52` read `map_root.gd`; `test_u25_gun_layers.gd:352` reads `weapon_holder.gd` | | Renaming or moving code in those files can fail tests with no behaviour change |
| 8 | **Launcher feed is pinned.** First id, the first 11 ids in order, trailer `[0]` id and duration, one bundled film | `check.js:132, 222, 593-610` | One feed change per trailer; update the three asserts and `package.json` together |
| 9 | **Net packet budget.** Joined matches had 1,440-1,568 byte packets on a 1,392 path before T-499; player entries now also carry tier | SECTION_7 "Joined smoke inventory"; `weapon_holder.gd:753` | Loadout/attachment state in the per-player snapshot must stay small; rerun `test_snapshot_budget.gd`, `smoke_front_online` |
| 10 | **Performance baseline is already red.** One Front 2+2 round 25 on a 5090: 38.8 FPS mean under load, 73.0 mean / 26.4 1% low alone; Crossroads round 25 High 720p averaged about 29-31 ms | `u39-07:docs/u39/SECTION_7.md`; `docs/ETHAN_PLAYTEST.md:15-17` | Section 10 claim = delta against the same scene and seed |
| 11 | **Shader worker cap and native crashes.** `worker_pool/max_threads.windows=2` (`project.godot`); heap-corruption exits 0xC0000374 not explained (jet boarding T-380, Store, cold map entry) | `ETHAN_PLAYTEST.md:7-11, 75`; NOT_DONE B1, B2 | A crash in a rendered Store / jet-loadout run is not automatically new; record exit code and step |
| 12 | **Web build:** never opened in a browser; district packs and film ownership were just reworked (T-479, T-483) | NOT_DONE C17, D1; SECTION_6:10 | Gunsmith models and new menus add to the main pack; only dry pack-list checks exist |
| 13 | **Bot code churn.** `bot_ee.gd, bot_ee_hub.gd, bot_brain.gd, bot_economy.gd, bot_actions.gd, bot_aim.gd, bot_crossroads.gd, bot_locomotion.gd, bot_perception.gd` all changed in the last day | 2a | Bot loadouts (A1) and egg steps (Part B) land on fresh code; rebase before each bot section |
| 14 | **Sherman / exfil timing shifted** under the balance soak: Sherman 25-34, vote 30, dive 35, hostile armour from 16 on One Front | T-471, T-472 | Soak on classic `map00_crossroads` with the vote declined, or the run ends at 30 |
| 15 | **NOT_DONE.md is stale** (dated 2026-12-11, unchanged by either order) | 2a | Treat B17/B18 reds as "possibly fixed": PROGRESS:34 records GUT 3,966/3,966 on 12-17; not verified here |

**(b) Shared hot files and how to keep merges small**

| File | What U39/playtest did | Advice |
|---|---|---|
| `gravelight/ui/main_menu.gd` (585) | 49 lines changed: `LINK_HINTS` rows :49-55, `_shortcuts` :79, column arms :353-373, hint :465, cancel :573 | New pages as their own scripts opened by `open_screen`; add rows by one `match` arm and one table; do not reorder `LINK_HINTS` |
| `gravelight/weapons/weapon_holder.gd` (4310) | 75 lines changed: claim checks, `give_weapon(id, tier)`, tier in `apply_net`/`net_signature`, 3 `crucible_hit` calls, `_refresh_grips` | Attachment logic in a new file called from a few one-line hooks; do not reformat; mind hazard 6 |
| `gravelight/autoload/round_manager.gd` (532) | 1 line (:222) | Subscribe to `GLBus` round signals from new autoloads rather than editing |
| `gravelight/autoload/net.gd` (1622) | 79 lines changed here, 12 more on master (`_rpc_hello`, `_rejoin_peer`, `start_match`, `_process`, `_rpc_resync`, `_rpc_loaded`) | Highest conflict risk. New RPCs in a new node/script; if `net.gd` must change, add at the end of the file |
| `gravelight/net/net_match.gd` (1840) | 69 lines changed (`on_hit`, `resync_peer`, `_send_state`, `_send_players`) | Same: register a provider (as `Extraction.resync_peer` is called at :320-322) instead of inline code |
| `gravelight/autoload/profile_save.gd` (2317) | 64 lines changed (playtime, practice rule, front maps unlocked :588) | New stats in a new module that owns its sub-dictionary; touch only `new_profile`, `migrate`, `finish_match` hooks |
| `gravelight/maps/map_root.gd` (668) | 71 lines changed (`one_front`) | Spawn-time loadout via a child node or signal, not more branches in `_ready` |
| `Play.bat` (9) | one start line now ends `-- --one-front` | Keep the single line; add buttons in-game |
| `DevLauncher.bat` (14), `ui/dev_launcher.gd` | untouched | Free to extend |
| `launcher/feed.json` (600) | 2 items prepended | Prepend one item, last, in one commit with `check.js` + `package.json` |
| `launcher/tests/check.js` (647) | pins listed in hazard 8 | Same commit as the feed |
| `PROGRESS.md` (257) | new entries inserted under line 1; the RESUME line is :3 | Replace only line 3; put the UPDATE 40 log in one block directly under it |
| `docs/DECISIONS.md` (1664) | appended at end of file by every branch | Add a `## Service Record` heading once and append only under it; conflicts stay "keep both" |
| `morning/MORNING_REPORT.md` (702), `NEEDS_DEVIN.md` (380) | new section prepended at the top | Write both once, at the finish, after the last master merge |
| `data/gravelight/perk_layout.json`, `progression.json`, `sherman.json`, `vehicle_bots.json`, `jet.json`, `map00.json` | small edits (2b) | A3 perk-upgrade data in a new file, not `perk_layout.json`; vehicle loadout data in new files beside `jet_weapons.json` |

## 7. "You decide" inputs (each open design call in your area: the options and your recommendation with one reason)

| # | Call | Options | Recommendation and one reason |
|---|---|---|---|
| 1 | Base | stay on `cfb03e510` / fast-forward to master `f2ad7d82f` / wait for T-513 | **Fast-forward now**; the order's own rule for the merged case, and it removes the `net.gd` and DECISIONS drift before any edit |
| 2 | Order of A7 and Part B | as written (last) / earlier now that U39 is merged | **Keep them last**; `u39-07` still has an unmerged flight-adjacent commit and the order's sequence already puts them there |
| 3 | First T-number | T-514 / reuse T-423..431, T-488 | **T-514 upward**; reusing holes makes the file harder to search and another session may still claim them |
| 4 | Part B shape | extend `map00_radio.json` / add a second chained quest file | **Extend in place**, version 3; a new file trips the guard's count assert and splits the id that 10+ data files and tests key on |
| 5 | Longer egg in One Front | same file there too / classic only | **Same file**; a classic-only variant means editing U39's joined-map loader |
| 6 | Where the five "Play.bat buttons" live | same `--one-front` shortcut column / second flag / DevLauncher | **Same shortcut menu, a second column**; Play.bat already opens it and one test pattern (`smoke_front_shortcuts`) covers it |
| 7 | Test-profile buttons and saves | separate profile file / `mark_practice` on the real profile | **Separate file**; a max-level profile must be loaded, which practice mode on the real save cannot do safely |
| 8 | Trailer cadence | one film at section 12 / a film per merged section | **One at the finish**, logged as a call; the launcher bundles exactly one lead film and its tests pin the order |
| 9 | Classic Rules label | keep "(no character traits)" / widen | **Widen the text** (same key); the toggle will switch off loadouts, attachments, perk upgrades and consumables |
| 10 | Balance soak map | classic Crossroads / One Front | **Classic Crossroads**, vote declined; One Front's own soak wiped at round 10 on one seed and reached 31 on the repeat, too noisy to judge a bonus |

## 8. Tests and smokes (what covers this area now; what new ones the order needs here)

**Covers this area now:** egg guard `test_u11_egg_guard.gd`; bell `test_bell_claim.gd`, `test_bot_bell.gd`, 3 bell smokes, `smoke_claim_online`, `smoke_guardian_online`; joined map 11 `test_front_*.gd` + 19 `smoke_front_*` + `smoke_front_reserve_online` (master only); Crucible 3 unit scripts + 2 smokes; sandbox `test_range_character.gd`, `smoke_range_sandbox`; exfil 2 smokes; playtime `test_playtime.gd`, `smoke_playtime`, launcher `tests/playtime.js`; launcher `tests/check.js` (44 checks), `tests/ui.js`; first-map egg with bots `smoke_ee_bots`, `smoke_egg_mode`, `test_bot_ee.gd`, `test_quest_graph.gd`, `test_objective_log.gd`.

**(f) Known reds and flakes on this base (not new breakage)**

| Item | Status | Source |
|---|---|---|
| The 209-scene sweep was pinned to `79828d553`, never rerun on one final commit | 180 direct passes, 29 exceptions, each passed only in a focused follow-up | `u39-07:docs/u39/REGRESSIONS.md:3-4`, SECTION_7 "Earlier smoke coverage" |
| At this HEAD the ledger shows 192 of 209 rows; `smoke_shop_floors` has no follow-up and `smoke_letzte_fahrt` follow-up is FAIL | Both pass on master's ledger (`engine`, `curtainFullReviveE`) | `docs/u39/REGRESSIONS.md:105, 175` |
| First-run failures fixed by test or data changes (expect green, rerun alone if red): after_launch, ammo_box, arrival, body_view, bot_loco, bots, bots_shop_m0, bots_u10, brute_boss, flak_line, flak_line_bots_agent, jakub, m2, map01_sherman, map02, map04a_world, map04c, map_companions, map_detail, polish, ride_routes, score_pressure, sherman, story_props, strike_routes, u28_tonic_places, v2_intercept | | same ledger |
| `smoke_letzte_fahrt` | 3,375 s; passed after four wipes, with a protected observer | `ETHAN_PLAYTEST.md:353-355` |
| `smoke_bots_shop_m0` "no squad bot did 'bench'" | intermittent, about 1 pass in 3 | `NEEDS_DEVIN.md:106` (T-271) |
| `smoke_totenvogel` | fails under load / on Assisted | NOT_DONE B5 |
| `smoke_bot_loco` | a run missed a randomised horde-distance threshold; repeat on a fresh seed | `ETHAN_PLAYTEST.md:275` |
| `test_bot_locomotion` | first run can sample an empty navigation map; passes on repeat | `ETHAN_PLAYTEST.md:339` |
| `test_map00_art` navigation fingerprints | red at this HEAD's inputs until master's T-512 pin | SECTION_7 "Navigation baseline" (master) |
| `test_npc_life` (warm hands), `test_progression` (challenge XP 2100 vs 1500), `test_movement_perf` | listed red on 12-11; later full runs report all green; **not verified** | NOT_DONE B17, B18; PROGRESS:34 |
| `tests/voice` 50/52 | two fail on master too | PROGRESS:62 |
| Full GUT on merged master | no result recorded yet | `u39-07:PROGRESS.md:3` |
| Noise in passing runs: 3-9 ObjectDB instances at exit, GUT orphan nodes, Vulkan "light unpairing" errors at teardown, dummy-renderer null-material messages, `test_range` missing-minimap warning | | SECTION_4:20, SECTION_6:7-9, SECTION_7, ETHAN:65 |
| Valley gramophone quest: a bot's Cylinder2 pickup timed out; Cylinder2/3 reported unreachable in a forced split | open | SECTION_7:45 and its "Merged checkout" part on u39-07 |
| Bot soaks: about a quarter stall at the 150-minute cap; rounds can stall on a last zombie | open | NOT_DONE B3, B4 |

**New ones the order needs here:** a guard test that the fixture's `bell_ritual.json` block and the nine other quest blocks are unchanged after the Part B snapshot; a smoke per new first-map egg step plus the bot completion soak, on classic Crossroads and in `smoke_front_quests`; a shortcut smoke for the five new buttons that also asserts the real profile file is untouched; a Classic Rules matrix test (each Part A bonus off, stats and XP recorded); a snapshot-size test with a full loadout on every seat; launcher `check.js` updates for the new lead film and a `playtime.js` case for the new summary keys.

## 9. Open questions for the lead

1. Master moved to `f2ad7d82f` after this worktree was cut. Fast-forward `u40-00` before the first commit? (Recommended; nothing is committed on `u40-00` yet beyond `cfb03e510`.)
2. `10bc845ff` (T-513) is not on master. Wait for it, or proceed and absorb one more small merge?
3. (e) **Supabase:** `supabase/migrations/` holds 0001, 0003, 0004, 0005; 0005 (friends limits) is waiting for the owner's word and 0003 may not be applied; the live history records only 0004 (NOT_DONE C3, C21, F6; `NEEDS_DEVIN.md:37, 49, 125`). New A6 migrations (0006+) cannot assume 0005 is live. Write them to apply cleanly either way, and list them in NEEDS_DEVIN?
4. (e) **Friends were never run between two PCs** on the live service, and the free project pauses when idle (NOT_DONE D9, C9; `NEEDS_DEVIN.md:44, 61`). Is the stand-in service the accepted proof for "friends invite and join" in section 10?
5. (e) **Store:** colours "too loud?", Coupon prices and pay are guesses, the weapon shelf is empty, the Store crash is unexplained (`NEEDS_DEVIN.md:34, 45-48`; NOT_DONE A18, B2). A3/A4 spend Coupons: reuse the guessed prices as the scale?
6. (e) **T-380** (heap corruption boarding the Ho 229) is open with no cause (NOT_DONE B1). A7's jet-loadout smokes board the jet; log a crash there as known unless the step differs?
7. (e) **Saves:** the owner's restore ("put my save back", `NEEDS_DEVIN.md:69`) is unanswered. A v7 migration changes his file on first launch; the three `.bak` copies rotate on every save (`profile_save.gd:11`). Keep a one-time pre-v7 copy outside the rotation?
8. (e) Other NOT_DONE lines that meet this order: A16 (bot mode never drops bombs; `board_jet` not built) vs A7 bots; A20 (online records skipped at the owner's word) vs A5 leaderboards; A21 (no bayonet model) and A28 (five grey-box guns) vs A2 models and ads_check; A17 (seven menu pages only brushed) vs A9; A14 (co-op clients see homage bosses as plain zombies) vs the Part B church boss; C1 (repo public with the purchased mocap pack).
9. Does the longer first-map egg also apply inside One Front (same quest file), given U39's own two-quest playthrough there is still unverified (BAR row 12)?
10. One trailer at the finish, or one per merged section as the standing rule reads?
