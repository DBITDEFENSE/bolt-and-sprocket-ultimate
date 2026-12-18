# UPDATE 40 audit: the first map's main Easter egg, the quest engine, the egg guard, the church and its bosses

Read-only audit of checkout `u40-00` (tip `cfb03e510`), 2026-12-17. Paths are relative to the checkout root. "nv" = not verified.

## 1. Files read (path, lines)

| File | Lines | Read |
|---|---|---|
| docs/work_orders/UPDATE_40.md | 196 | whole |
| gravelight/autoload/quest_manager.gd | 1247 | whole (3 chunks) |
| data/gravelight/quests/map00_radio.json | 64 | whole |
| gravelight/tools_src/egg_guard.gd / egg_guard_snapshot.gd | 60 / 12 | whole |
| gravelight/tests/unit/test_u11_egg_guard.gd; fixtures/u11_egg_guard.json | 23; 158 | whole; parsed |
| gravelight/tests/unit/test_quest_graph.gd, test_egg_rewards.gd | 180, 71 | whole |
| gravelight/tests/unit/test_egg_mode.gd, test_t411_church.gd, test_bot_ee.gd, test_objective_log.gd | 147, 266, 550, 359 | 1-60; 1-60; test list + 100-116; 40-75 + greps |
| gravelight/bots/bot_ee_catalog.gd | 402 | whole |
| gravelight/bots/bot_ee.gd, bot_ee_hub.gd, bot_crossroads.gd, front_bot.gd | 1840, 1082, 321, 243 | outline + header; 1-40; outline + 1-30; 30-51 |
| gravelight/world/choir_loft.gd, quest_note.gd, field_radio.gd, quest_interact.gd, quest_pickup.gd | 112, 120, 135, 64, 110 | whole |
| gravelight/world/bell_guardian.gd, deep_bell.gd, inn_deep.gd | 219, 221, 727 | 1-95 + 205-219; 1-60; outline + 68-130 + 457-485 |
| data/gravelight/bell_ritual.json, bell_guardians.json, bell_presence.json | 38, 67, 29 | whole |
| gravelight/maps/map_root.gd | 668 | 1-300 |
| gravelight/world/front_valley.gd | 263 | 1-41, 210-263 |
| gravelight/world/rocket/launch_desk.gd | 636 | 376-388, 514-527, 552-565 |
| gravelight/enemies/zombie_director.gd | 1567 | 777-871, 998-1017, 1508-1523 |
| gravelight/net/net_match.gd, gravelight/autoload/net.gd | 1840, 1622 | 42-54, 703-714, 795-812, 1020-1045, 1470-1479; 151-164, 1459-1462 |
| gravelight/autoload/profile_save.gd (2317), game_state.gd (341), vo_manager.gd (1963), event_bus.gd (147) | see left | 525-548, 1500-1535, 1665-1720; 85, 233-260; 1642-1649; signals |
| gravelight/net/chalk_rules.gd | 148 | 1-40 |
| docs/gravelight/EASTER_EGGS.md | 704 | 1-132, 226-261, 548-611 |
| docs/BOSS_REWORK.md; docs/HOMAGE_BOSSES.md | 196; 1423 | whole; headings, 107-145, 413-433 |
| docs/u36/DEEP_LAYOUT.md | 66 | whole |
| data/gravelight/objectives.json (1537), hints.json (130), map00.json (629), data/maps/map00_crossroads/mapdata.json, vo/lines.json (5950 ids), ai/ee.json (63), bosses/{koloss,cousins,horse}.json, enemies.json, rounds.json, progression.json, challenges.json, crossroads.json, story_props.json | | parsed; the Map 0 / egg blocks read |
| gravelight/tools_src/smoke_ee_bots.gd (285), smoke_front_quests.gd (131), smoke_choir.gd; tools_src/ai_soak.gd | | 1-60 + every check line; whole; 1-30; the egg parts |
| docs/u39/PLAN.md, SECTION_7.md, docs/work_orders/UPDATE_39.md, docs/NOT_DONE.md | | grep hits only |

## 2. What exists today (precise: classes, functions, signals, data keys with example values, profile keys, tests)

### 2.1 The egg itself: `map00_radio`, "Glasmacher Calling", version 2, TWO steps

Confirmed as the Crossroads Inn's main egg: the only entry of `quest_files` in `gravelight/maps/map00_crossroads/map00.tscn:26938` (set by `gravelight/tools_src/gen_map00.gd:5804`), the only id under `maps.map00_crossroads.easter_egg` in `data/gravelight/objectives.json:91-92`, and `map_mastery.maps.map00_crossroads.main_egg` in `data/gravelight/progression.json:677`. It is NOT in `progression.json` `main_eggs` (523-528: only `map01_requiem`).

| # | id | type | Trigger (who calls what) | Where | Hint in the world | Voice ids | Fail / retry | Solo / squad | Reward |
|---|---|---|---|---|---|---|---|---|---|
| 0 | (no step) | | the radio's round lines, `condition` text in lines.json (`FAS_M0_R1_01` "round 2 start" ... `FAS_M0_R7_01` "round 7 start") | TAPROOM bar | the radio calls the squad's call sign; `FAS_M0_R7_01` says notes are in the house | FAS_M0_R1/R3/R4/R5/R6/R7/R8/R10/R12/R15/R20_01 | none | same | none |
| 1 | `s1_notes` | `collect` `{tag: radio_note, count: 3}`, requires [] (map00_radio.json:10-29) | `QuestNote.interact` -> `QuestManager.collect(tag, item_id, pid)` (quest_note.gd:102) | NoteA (12.5, 1.51, 0.55) TAPROOM mantel; NoteB (11, 4.31, 0.85) UPSTAIRS; NoteC (8, 3.51, 29) STABLE hayloft (gen_map00.gd:5956-5958) | rim highlight on each note (quest_note.gd:26), glint light, numerals I-III; squad beats | on_start: `M0_EGG_HEARD`, `M0_EGG_LOOK` after `FAS_M0_R1_01` / `FAS_M0_R7_01`; on_item: `M0_EGG_NOTE` (actor), `M0_EGG_NOTE_FIRST`, `M0_EGG_NOTE_TWO`; on_complete retires `FAS_M0_R7_01` | cannot fail; duplicates ignored (quest_manager.gd:336) | identical | 500 XP `egg_step` (profile_save.gd:1665-1667) |
| 2 | `s2_tune` | `sequence` `{target: radio_m0, inputs: ["3.120","5.785","7.440"]}`, requires [s1_notes] (map00_radio.json:31-57) | radio dial UI -> `FieldRadio.lock_frequency(freq)` -> `QuestManager.submit` (field_radio.gd:96-97) | FieldRadio (3.7, 2, 4.9) TAPROOM back bar | `FAS_M0_NOTES_01` "lowest first"; the radio answers `FAS_M0_IDLE_01` before the notes (field_radio.gd:82-85) | on_start `FAS_M0_NOTES_01`, `M0_EGG_NOTES_DONE` x2; locks `FAS_M0_FREQ1/2/3_01` (vo_manager.gd:1642-1649), `M0_EGG_LOCK1/2`; reset `FAS_M0_WRONG_01/02`, `M0_EGG_WRONG`, `OPR_M0_WRONG_01` | wrong lock: progress to 0, static burst, +2 zombies in a round (field_radio.gd:113-120), `quest_step_failed(wrong_input)`; retry at once | identical | on_complete: flag `map00_complete`, `unlock_map map01_kaltenbrunn`, `xp 5000`, `archive glasmacher_calling`, then `OPR_M0_FIRST_01`, `M0_EGG_DONE` x2 |
| end | quest `on_complete` (map00_radio.json:59-63) | | chained on `OPR_M0_FIRST_01` -> `OPR_M0_CREDIT_01` (+2.5 s) | | banner "THE LEDGER CREDITS YOUR ACCOUNT" | `OPR_M0_CREDIT_01`, `M0_EGG_TONICS` | | every player | `grant_all_perks` (every tonic, slot-free, this match) |

- No cutscene step. `m0_glasmacher_calling` appears only in `docs/NOT_DONE.md:15` ("not wired"); no runner, no reel data in this tree.
- Squad beat categories `M0_EGG_*` (11 categories) exist for DUT, PEG, DEA, WRN, JAK, 4-5 lines each (lines.json; e.g. `DUT_SQ7_M0_EGG_HEARD_01` at :8091). Operator ids on Map 0: `OPR_M0_WRONG_01` (:1572), `OPR_M0_FIRST_01` (:8496), `OPR_M0_CREDIT_01` (:8501). Script: `docs/gravelight/VO_SCRIPT.md:2195` (section 24).
- Objectives text: `objectives.json:872` `quests.map00_radio.steps.{s1_notes,s2_tune}` with `story`, `said`, `done`, `hint`, `guide`, `where`, `nodes` (["NoteA","NoteB","NoteC"], ["FieldRadio"]) and an `alternate` block `when {flag: inn_destroyed}` for the ruined inn.
- `bot_knowledge`: `frequencies` on_collect `{tag: radio_note, count: 3}`; bot tasks: s1 `collect` (class QuestNote where tag), s2 `interact_sequence` (class FieldRadio, method `lock_frequency`, needs frequencies, `final`, `commit: last_input`).

### 2.2 Engine: `QuestManager` (autoload, `extends Node`)

- `STEP_TYPES` = collect, sequence, flag, kill_count, interact, kill_condition, holdout, chase, build, cutscene (quest_manager.gd:17-18). `validate()` rejects any other type (1198-1199).
- Signals: `quest_loaded`, `sequence_progress`, `sequence_reset`, `holdout_changed` (12-15). Bus: `GLBus.quest_step_completed`, `quest_completed`, `quest_step_failed` (event_bus.gd:78-80).
- World API: `collect(tag, item_id, by)` 326; `submit(target, value)` 351; `interact(target, by)` 413; `interact_ready` 437; `missing_flags` 463; `give_item` 309 / `take_item` 316 / `has_item` 305 (items are GameState flags `item_<id>`); `fail(qid, sid, reason)` 522; `complete_step` 656; `on_flag` 615; `summon_boss` 744; `boss_alive` 781; `is_chase_armed` 295.
- Queries: `quest_ids`, `steps_of`, `definition`, `status`, `is_active`, `is_step_done`, `is_complete`, `progress`, `step_def`, `describe`, `random_value(s)`, `reveal` (181-291).
- Debug: `debug_complete` 1071, `debug_skipto` 1079 (runs each prerequisite's `on_complete`), `debug_reset` 1089; console `quest skip|skipto|reset` (gravelight/ui/dev_console.gd:399-407).
- Tests seam: `advance(delta)` 938, `pending_beats()` 933, `pending_seed` 21.

| Step type | Completes when | Params read by the engine | Fail and retry |
|---|---|---|---|
| collect | `count` distinct ids of `tag` | tag, count | never fails; `fail()` clears progress (529) |
| sequence | ordered `inputs` or `inputs_from` (a `random` key) on `target` | target, inputs, inputs_from, repeat_ok | wrong input: progress 0, `reset.actions`, `quest_step_failed` (375-382) |
| flag | a GameState flag / any / all / zone open | flag, any, all, zone | none |
| interact | `interact(target)` with item and flags met | target, requires_item, requires_flags | none |
| kill_condition | enemy id killed in `zone` (or within `near_m` of `near`) with `world_flag` | enemy, zone, near, near_m, world_flag | a kill that misses the condition calls `fail(conditions_unmet)` (576): actions only, state unchanged, next kill retries |
| kill_count | N player kills | weapon, center+radius, zone, world_flag, count, per_extra_player | none; `on_out_of_range` once |
| holdout | `duration` s survived after `interact(start_target)` | start_target, zone, duration, abort_after, wave_every, wave_special(+_solo/_coop), wave_gangers, points, timeline | nobody alive in `zone` for `abort_after` s: `fail(abandoned)`; restart at the start target (708-718) |
| chase | `item` picked up (`GLBus.item_picked_up`) | actor, item (seconds/solo_mult are read by the actor script, not the engine) | the actor script calls `fail` (quest_drummer.gd:103) |
| build | `buildable_completed(buildable)` | buildable | none |
| cutscene | its `runner` script calls `complete_step` | runner, seconds | missing runner: completes at once (830-832) |

- Actions (`_do_action`, 943-1055): flag, exfil_now, act_event, scrip_all, tier_gift, perks_max, tier_all, perk_tier_grant, vo, vo_list, vo_category, vo_player, save_point, unlock_map, xp, archive, item, take_item, banner(+banner_s), grant_all_perks, egg_reward, profile_list, dossier_page, summon_boss [id,x,y,z], shake, vo_squad / vo_actor (+exclude_last, hold, patience), vo_retire. Filters and timers on any action: at_n, while_active, after / delay, on_vo (+after_end, expire_s) (882-903).
- Random kinds (`roll_random`, 117-146): pick_per_group, digits, permutation, cipher. One match seed, one RNG per (quest, key). Map 0 uses none.
- Squad scaling in the engine today: only `kill_count.per_extra_player` (591-593) and `wave_special_solo` / `wave_special_coop` via `GameState.is_solo()` (732-734).

### 2.3 Quest world objects that already exist

| Class (file) | Does | Reusable for |
|---|---|---|
| `QuestNote` (gravelight/world/quest_note.gd) | pickup -> `collect`; kinds note/file/tag/model; `set_flag`; text from a seeded random (`random_key`, digits) | find; a code half found in the world |
| `QuestPickup` (quest_pickup.gd) | `item_id` -> `give_item`; `collect_tag`; `interact_target` | find, carry pickup |
| `QuestInteract` (quest_interact.gd) | hold-use -> `interact(target)`; prompt shows missing flags | carry delivery, solve switch, holdout start |
| `FieldRadio` (field_radio.gd) | dial -> `submit`; exports `quest_target`, `quest_id`, `notes_step` (default `s1_notes`); `_payoff()` banner on "done" | the finale |
| `QuestBell` (quest_bell.gd, 242) | shootable; hard-codes `submit(&"four_bells", ...)` at :122 | Requiem only |
| `Switchboard`, `Crucible`, `AltarReliquary`, `QuestRadio`, `QuestDrummer` | Map 1 / 2 specific | patterns only |

### 2.4 The egg guard (T-189)

- Test `gravelight/tests/unit/test_u11_egg_guard.gd` compares `egg_guard.gd digest_all()` with `gravelight/tests/fixtures/u11_egg_guard.json`.
- Digest per quest file: sha256 of the parsed JSON with keys sorted and every key starting with `_` stripped: `_file` (whole file), `key:<top-level key>` for every key but `steps`, `step:<id>` per step (egg_guard.gd:13-50).
- The test also asserts the number of files is unchanged (test:13) and that no part was added (test:22-23).
- Pinned for this egg (9 parts): `_file`, `key:bot_knowledge`, `key:display_name`, `key:id`, `key:map`, `key:on_complete`, `key:version`, `step:s1_notes`, `step:s2_tune`.
- UPDATE 39's override: commit `f31a49223` (2026-12-17) added 9 lines to `egg_guard.gd` (51-59) that digest `data/gravelight/bell_ritual.json` as `[echoes, claim, require_power_before_sidings, cache_substitutes_for_echoes, [[bell id, reward]...]]`, and added one fixture key `"bell_ritual.json": {"_file": "e2b78886..."}`. The ten quest entries were not changed (docs/u39/SECTION_7.md:18). Guard files' whole history: `f1a8e7378` (2026-11-07) and `f31a49223`.
- Snapshot writer: `egg_guard_snapshot.gd` rewrites the whole fixture (all 11 entries).

### 2.5 The bell egg (UPDATE 39): the fence

- Data: `data/gravelight/bell_ritual.json`, `bell_guardians.json`, `bell_presence.json`. Scripts: `gravelight/world/deep_bell.gd`, `bell_guardian.gd`, `bell_combat.gd`, `bell_presence.gd`, `bell_claim.gd`; bots: `gravelight/bots/bot_crossroads.gd`; tests and smokes: `test_bot_bell.gd`, `smoke_bell_*`, `smoke_guardian_online`.
- It is scripted outside QuestManager and lives in the Deep, not in the church: bells at (21.23, -10, 10.91) Chapel, (18, -19, 21.28) Sidings, (26, -27, 8) Bottom (deep_bell.gd:17-21).
- Flags it owns: `deep_bell_chapel`, `deep_bell_sidings`, `deep_bell_bottom`, `deep_bell_echoes`, `deep_bell_guardian`, `deep_bell_guardian_hp`, `bell_duel`, `deep_lit_once`, `deep_cache` (deep_bell.gd:6-15, 36-44; bell_guardian.gd:7-10).
- Guardians are summoned with `dir.summon_boss(row.kind)` where kind is `screamer` / `foreman` / `foreman` (bell_guardian.gd:70, bell_guardians.json). They keep the enemy id `foreman` / `screamer` and carry meta `bell_stage` (bell_guardian.gd:75). Each drops a power-up on death (`PowerupManager.spawn`, :217).

### 2.6 Map 0 geography (zones from the baked map data, 19 surface zones, plus the Deep)

| Zone id (name) | Box x / z, floor | Doors in (cost) | Interactables and rides |
|---|---|---|---|
| TAPROOM | 0..24 / 0..16, y 0 | start | FieldRadio, NoteA, Marathon Malt, Kar98k, M1 Garand, ammo, Crate_Hearth, bar hatch ladder |
| UPSTAIRS (Guest Rooms) | same, y 3.8 and 7.1 | Door_Upstairs | NoteB, Twin Barrel, Ironhide, MP40, BAR, frag, Crate_GuestBed |
| STABLE | 4.5..25.5 / 16..34 | Door_Stable | NoteC, Trench Gun, Armorer's Bench, Crate_TackRoom, ammo |
| YARD | 2..34 / 34..48 | Door_Yard, Door_Gate | YardHorse (24.15, 0, 37.2), watchtower ladders, 3 zip lines from the tower top (YardZip, InnZip, BankZip), well (10, 42) down to the Deep, Crate_Well, Thompson, perks |
| CELLAR / LAGERKELLER / MASCHINENRAUM | under the east wing, y -3.2 / -4.1 | Door_Cellar, Door_Lager, Door_Dynamo | power lever, Crucible (42, -4.1, 31.9), 4 perks |
| OLD_CELLAR | -3..24 / 0..21.3, y -3.2 | Door_OldCellar | Jakub's cage, Sten, Gewehr 43, Second Wind, west blast wall `arch` |
| SCHMUGGLERGANG (tunnel) | 16.3..24.7 / -42..0, y -3.2 | Door_Tunnel 1500 (also opens KRYPTA) | store room |
| KRYPTA (crypt) | 13..30.4 / -51.6..-42, y -3.2 | Door_Krypta 1250 | ossuary shaft (26, -46) to the Deep, founder's tomb |
| KIRCHE (church) | 2.4..31.6 / -51.6..-42 | Door_Kirche + Door_KircheTower 1000 (bought together) | Cutthroat Kirsch (27.2, 0.3, -49), ChoirFoot ladder to the organ loft (9.75, 4.2, -43.1), ChoirLoft ambush |
| FRIEDHOF (churchyard) | -13..53 / -58..-30 | Door_Kirchhof + Door_KirchhofEast 1250 | graves |
| GROUNDS (The Crossroads) | -27..67 / -37..71 | Door_Front | Krad (27.5, 0, -3.6), bank (-4.5, 0, 58.8), ammo, Sherman route |
| FORSTWEG / STELLUNG (launch site) | 60..133 / 11..69 | Door_Rocket | rocket launch, launch desk, Rocket Man, STG-44, ammo |
| SCHNEISE / FLUGFELD / HALLE_EINS / HALLE_ZWEI | west, x down to -473 | Door_Airfield, Door_Hangar2(+West) | jets, FG 42, ammo, C-47 wreck |
| Deep: GALLERIES (-10), WORKINGS (-19), BOTTOM (-27) | built at match start by `inn_deep.gd` | well, ossuary, west arch, lift, winze; blast walls (map00.json:4) | ore cart and lift (`crossroads.json` rail: fare 250, ride_s 9.0, cooldown_s 20.0), dig spots, Tally ammo, Mole Rat Rum, the three bells |

- Rides on Map 0: horse (`map00.json:332`), Krad (`:376`), 3 zip lines (`:185`), ladders (`:48`), ore cart / lift (the Deep). The horse and Krad `zones` lists include KIRCHE, KRYPTA, SCHMUGGLERGANG, GALLERIES, WORKINGS, BOTTOM. None of the rides emits a bus signal or sets a flag when used (grep of horse.gd, motorcycle.gd, zip_line.gd, crossroads_line.gd); a mounted player is `p.carry is Horse / Motorcycle` (choir_loft.gd:60).
- The inn can be destroyed in a match (flag `inn_destroyed`, launch_desk.gd). The radio and NoteA / NoteB move to the ruins' shelf (:521-527); only FieldRadio, QuestNote, MysteryCrate, LadderClimb, RocketLaunch and CellarTrapdoor subtrees survive (`_salvaged`, :558-565).

### 2.7 Bosses in or next to the church today

| Boss | Where and when | Id seen by the quest engine | Drop today | Usable for "an item taken from a boss in the church" |
|---|---|---|---|---|
| Choir loft Foreman (`gravelight/world/choir_loft.gd`) | KIRCHE organ (9.65, 4.23, -47.25); once per match when a human (not a bot, :85) lands on the loft; flag `choir_awakened`; drops to the aisle if everyone leaves (:68-80) | `foreman` | none beyond `kill_scrip` 500 | yes: the only boss that is in the church; HP = 2500 x round x [1, 1.75, 2.5, 3.25] (enemies.json foreman) |
| DER KOLOSS (bosses/koloss.json:13) | Map 0 round 12, then every 8; a boss round anywhere near the squad | nv | nv | too late (round 12+) and not tied to the church |
| THE COUSINS (bosses/cousins.json) | Map 0 round 10, the inn, only with setting `homage_bosses` | hammer / reach / alix | Death's Door, Resupply, 1500 Scrip, ice cellar | wrong place; optional setting |
| Totenross (map00.json:422) | round 20, arena YARD ... | nv | nv | no |
| Bell guardians (2.5) | the Deep | `screamer`, `foreman`, `foreman` | one power-up each | NO: UPDATE 39's, and not in the church |
| Scheduled Foreman / Screamer | `maps`: map01, map02 only (enemies.json) | `foreman` | | not on Map 0 alone; in the joined map nv |

- Shared framework: `HomageBoss` (gravelight/enemies/homage/homage_boss.gd; move clock, costume helpers, BossHud bars, title card), `BossFx` / `DreadFx` kit and the `dread` data block (docs/BOSS_REWORK.md:58-107), HP `base x (1 + 0.75 x (players - 1))` (docs/HOMAGE_BOSSES.md:110). The Foreman has its own body (BOSS_REWORK.md:23).
- How a boss "drops an item" today: there is no generic boss-drop. Requiem uses `kill_condition` + `on_complete: [{"item": "overseers_key"}]`, then `interact` with `requires_item` (map01_requiem.json s4_key / s5_reliquary). Bell guardians spawn a power-up in their own script.

### 2.8 Bots on the egg

- Task types: collect, shoot_target, hold_zone, carry, interact_sequence, kill_with_weapon, escort, turn_key (bot_ee_catalog.gd:22); pure planners `plan_<type>` (bot_ee.gd:839-1085). No "fight a boss", "ride" or "timed" task.
- Setting `bot_ee_help` off / ask / full, default full (ee.json). `full_max_bots` 2, `full_commit_after_s` 45, `full_final_wait_s` 60, `open_blocking_doors` true, shop breaks.
- Bot-mode agent's egg block: `data/gravelight/ai/player_bot.json:136` (`quest: map00_radio`, `after: [door_cellar]`, `from_round: 2`).
- Jakub does only collect, hold_zone, carry, escort (ee.json `jakub`).

### 2.9 Profile keys the egg writes

`maps_unlocked` (unlock_map), XP (`xp` 5000 + 500 per step), `intel` (`archive glasmacher_calling`), `eggs_done.map00_radio` (profile_save.gd:1703-1707), challenge events `egg_step` / `egg_done` (`s_egg_radio` "Dial Tone", challenges.json:1402-1414, 5000 XP + card), map medal via `note_main_egg`. `egg_rewards` holds only `map01_perk_slot_5` / `map01_requiem` (quest_manager.gd:54-55); Map 0's egg writes nothing there. Practice (Egg Mode) blocks all of it (profile_save.gd:1701-1702).

## 3. How it is wired (who calls what and when; host or client authority; test and headless seams)

- Load: `MapRoot._ready` emits `GLBus.match_started` (map_root.gd:226), which runs `QuestManager.clear()` and rolls the seed (quest_manager.gd:47-50); then `for q in quest_files: QuestManager.load_quest(q)` (map_root.gd:256-257). `load_quest` validates, builds state, runs `_refresh` on the authority (78-104).
- Joined map (One Front): `front_valley.mount` appends Kaltenbrunn's quest files to the Inn's (front_valley.gd:14-17), so `map00_radio` and the three `map01_*` quests run in one match. `front_valley.quest()` only rewrites ids starting `map01_` (:216-218).
- Authority: every mutating entry returns early on a client (`Net.is_authority()`, e.g. 310, 327, 414, 523). A client's dial uses `predict_submit` (1116) and sends `Net.session.request_call(self, "lock_frequency", [freq])`; the host accepts only methods a node lists in `net_callable()` (net_match.gd:703-713).
- Sync: the host snapshot carries `"q": QuestManager.net_state()` = `{s: _state, c: checkpoints, h: _holdouts}` when its hash changes or every 2 s (net_match.gd:1033-1037); clients `apply_net_state` (:1478). Flags, zones and power ride the same snapshot (`"f"`, `"z"`, `"pw"`). Bus events `quest_step_completed`, `quest_completed`, `quest_step_failed`, `item_picked_up`, `radio_tuned` are relayed to clients (net_match.gd:44-52).
- Presentation on clients: `client_subset(a)` (1136-1142) is mirrored as `_quest_actions` and run by `run_client_actions` (1146): vo_category, vo_player, unlock_map, xp, archive, egg_reward, profile_list, banner, shake, vo_squad / vo_actor, vo_retire. Each client writes its own profile. `vo` and `vo_list` are not in the subset (nv how story lines reach clients).
- World objects replicate their own look with `Net.mirror(node, method)` (quest_note.gd:113); this needs the same node path on every peer.
- Bots: `BotEEHub` reads each step's `bot_task`, gates with `BotEECatalog.gate`, starts a `BotEE` task; in the joined map `front_bot.gd:40-50` lets a bot work a quest only when the id prefix matches its district (`map00_` at the Inn) and never from the apron or strip.
- Headless seams: `ProfileSave.path` redirect (every test and smoke), `GLVO.always_pass_chance`, `QuestManager.pending_seed`, `advance()`, `debug_skipto`, `ai_soak --egg-from= / --egg-know= / --until-egg`, Egg Mode `--egg-mode=`.

## 4. The work order against what exists (a table: clause | exists? | evidence path:line | what must be added)

| Clause (Part B) | Exists? | Evidence | What must be added |
|---|---|---|---|
| Roughly twice as many steps | 2 steps today | map00_radio.json:8-58 | new steps in the same file; bump `version` |
| find | yes | `collect`, quest_manager.gd:326; QuestNote / QuestPickup | data + placed objects |
| carry | yes | `item` action + `interact.requires_item` (421); bot `carry` | a delivery object (QuestInteract) |
| defend | yes | `holdout` (667-721) | zone id, spawn `points`, a start object; KIRCHE / KRYPTA have ZoneVolumes (test_t411_church.gd:46-66) |
| solve | yes | `sequence` + `random` digits / permutation / cipher | an input object with `net_callable`; hint props |
| shoot | partly | `kill_count` with `weapon`; `GLBus.shootable_hit` (event_bus.gd:88); QuestBell is Requiem-only | a generic shootable that calls `submit` |
| time | no generic timer | `chase` leaves timing to its actor; holdout has `duration` | a time limit: engine param or a small world timer that calls `fail()` |
| ride | no | rides emit nothing (2.6) | a mounted-arrival sensor that sets a flag or calls `interact` |
| Whole map incl. church, crypt, Deep, grounds | geography exists | 2.6 | steps placed there; doors cost 1250 + 1000 + 1250 before the church and crypt open |
| Item from a church boss that has to be fought | boss exists, no item, human-only, once | choir_loft.gd:7, 82-104 | a quest-owned summon, an item on death, a re-summon path |
| Silly steps in our characters' voice | squad beat system exists | `vo_squad` / `vo_actor`, 1059-1066 | new categories for DUT, PEG, DEA, WRN, JAK, plus FAS / OPR lines |
| Every step hinted in the world | partly | on_start beats; objectives hint / guide; rim highlight; story props (story_props.json, `hidden_until_flag`) | per step: a radio or squad line, a prop, objectives.json texts |
| Failed step retried without a restart | yes for every type | 375-382, 522-531, 708-718 | fail beats; a re-summon for the boss step |
| Solo and squad scaling | only kill_count and holdout specials | 591-593, 732-734 | per-step solo values in data (see 6: bots count as players) |
| Bots can help and finish; soak passes | 8 task types | bot_ee_catalog.gd:22 | `bot_task` on every new step; boss, ride and timed tasks; Deep travel; new soak ending |
| Final reward stays | on s2_tune + quest on_complete | map00_radio.json:50-63 | keep those two action lists byte-identical |
| Small part-way reward | actions exist | `scrip_all`, `tier_gift`, `xp` (958-971, 1000) | one action on a middle step |
| Voice lines baked with lip sync | pipeline exists | `tools/voice.sh bake`; `tools/mocap.sh lipsync`; gate test_vo.gd:90 | lines.json rows, audio, manifest rows, lipsync JSON |
| Quest data, wiki, guard for this egg only | guard pins 9 parts | 2.4 | new fixture block for `map00_radio.json` only; EASTER_EGGS.md section 4; a docs/u40 wiki page |
| Bell egg untouched | separate system | 2.5 | nothing; stay out of the files in 2.5 |
| Play.bat "step select" (order section 12) | `debug_skipto` | quest_manager.gd:1079 | a launch arg; must not write the real profile (see 6) |

## 5. Extension points (where new code and data should attach so nothing is rebuilt)

1. **Data first:** add steps to `data/gravelight/quests/map00_radio.json` (same id, same file). Five of the seven kinds need no engine code: collect, interact + item, holdout, sequence + random, kill_count.
2. **World objects at run time, not in the scene:** follow `choir_loft.gd` / `inn_deep.gd` / `field_case.gd`: one new script (for example `gravelight/world/inn_egg.gd`) added by `MapRoot` for `map00_crossroads` with a fixed node name, reading positions from a new data file (for example `data/gravelight/map00_egg.json`). This avoids regenerating `map00.tscn` and editing `gen_map00.gd`. It still needs one line in `map_root.gd` (near :185-188).
3. **Reuse the classes in 2.3** for the placed objects (QuestNote, QuestPickup, QuestInteract); set exports from the data file.
4. **The church boss:** let the quest summon it (`{"summon_boss": ["foreman", 9.65, 4.23, -47.25]}` exists as an action, but for `foreman` it goes through `summon_mobile` and ignores the position when not in the joined map, quest_manager.gd:748-760). Safer: the new world script calls `map.director.summon_boss(&"foreman", ORGAN)` as `choir_loft.gd:95` does, tags the actor with its own meta, and on its death calls `QuestManager.give_item(...)` or sets a flag for a `flag` step. That keeps `kill_condition` out of it (see 6, H3).
5. **Timed and ride steps:** either a tiny generic addition to `quest_manager.gd` (an optional `time_limit_s` with a solo multiplier, ticking in `_process` next to the holdouts at 685-721 and calling `fail(qid, sid, &"timeout")`), or sensors in the world script that call `QuestManager.interact(target, pid)` / `fail(...)`. Both leave the frozen eggs' digests unchanged (the guard hashes data, not code).
6. **Hints:** `story_props.json` rows with `hidden_until_flag` (intel must exist in intel.json), `on_start` squad beats, `objectives.json` `quests.map00_radio.steps.<id>` (`story`, `said`, `done`, `hint`, `guide`, `where`, `nodes` or `pos`, `alternate` for `inn_destroyed`), `objective_highlight.set_live`.
7. **Bots:** a `bot_task` per step with existing types where possible; new types go in `BotEECatalog.TYPES` + `validate` + a pure `plan_<type>` in `bot_ee.gd` + `task_value` / `scores` in `ee.json`. `bot_knowledge` triggers (on_collect, on_vo, on_step, on_flag, on_seen) cover "the squad must have found the hint first".
8. **Part A hooks that already fire per step:** `GLBus.quest_step_completed` and `quest_completed` (relayed to clients), `ProfileSave._on_quest_step` (500 XP + `egg_step` challenge event). Stats with best times (A5) and consumable drops from egg steps (A4) can listen there; nothing in QuestManager needs to change for them.
9. **Guard update:** change only the `"map00_radio.json"` block of `gravelight/tests/fixtures/u11_egg_guard.json`. Running `egg_guard_snapshot.gd` is fine if `git diff` then shows only that block.

## 6. Hazards (UPDATE 39 files, the egg guard, the real profile, performance, the web build, net authority, anything fragile)

| # | Hazard | Evidence | Consequence |
|---|---|---|---|
| H1 | **`master` already contains this checkout's tip plus 7 commits.** `git merge-base HEAD master` = HEAD; `master` = `origin/master` = `f2ad7d82f` "Merge One Front and Ethan's Crossroads playtest fixes into master" (2026-12-17 21:44). 16 files differ, none of the egg's core files (only `test_map00_art.gd`, `bot_perception.gd`, `net.gd`, a new smoke, docs). master's PROGRESS says One Front is integrated; T numbers reach T-512 there (T-509 here). | git log HEAD..master | The brief's "UPDATE 39 is not merged" looks out of date. Section 0 says to branch from master in that case. Branch `u39-09` still exists, so whether UPDATE 39 is finished is nv. |
| H2 | UPDATE 39's joined-map smoke pins the short egg: three notes, three locks, then `QuestManager.is_complete(INN)`. | smoke_front_quests.gd:44-47, :63-64, :130 | Any lengthening breaks it; it must be edited (a joined-map file). `smoke_front_session.gd:69` only checks the quest exists. |
| H3 | A `kill_condition` on `foreman` would see every Foreman: the bell guardians (Rail Warden, Last Toll), Requiem's Foreman in the joined map, the Heartstorm's. A miss calls `fail(conditions_unmet)` and runs the fail actions. Requiem's own s4 would likewise fire its fail banner when a church Foreman dies. | quest_manager.gd:567-576; bell_guardian.gd:70; map01_requiem.json s4_key | Wrong banners and false "failed step" counts in both eggs. Avoid `kill_condition` for the church boss. |
| H4 | The choir Foreman is once per match, starts only for a human, and can be killed before the egg reaches its step. | choir_loft.gd:50, 82-104 | The item must not depend on step order, and bots alone need another way to start the fight. |
| H5 | The inn can blow up. Interactables inside it are removed unless they are QuestNote / FieldRadio. | launch_desk.gd:514-527, 558-565; objectives.json `alternate` | Put new objects outside the inn, or extend `_salvaged` (a playtest-session file) and add `alternate` texts. |
| H6 | The guard counts files and digests `bell_ritual.json` (UPDATE 39's). | test_u11_egg_guard.gd:13; egg_guard.gd:51-59 | A new quest file adds a key (not "this egg only"). If UPDATE 39 changes a bell id or reward again, the guard fails for a reason outside UPDATE 40. |
| H7 | Hot files of UPDATE 39 and the playtest session, all changed on 2026-12-17: `map00.tscn`, `gen_map00.gd`, `map_root.gd`, `map00.json`, `quest_manager.gd` (`e1bc34da7`), `bot_ee.gd`, `bot_ee_hub.gd`, `zombie_director.gd`, `foreman.gd`, `net_match.gd`, `inn_deep.gd`, `bot_crossroads.gd`. `perk_layout.json` pins the church's perk spot. | git log per file | Merge conflicts; keep edits small and late (the order puts Part B last). |
| H8 | `BotEE` has no travel between Deep floors; that lives in `bot_crossroads.gd` (the bell egg's bot file) and in `inn_deep.bot_step` followers. | bot_brain.gd:83, 450, 629-635; inn_deep.gd:457-485 | A step in the Deep may be unreachable for an egg bot unless that code is reused or edited. |
| H9 | `ChalkRules` treats every `group`, `class` and `where` pair named in the quest files as an egg surface. | chalk_rules.gd:5-12 | A bot_task spec such as `{"class": "Horse"}` or `{"class": "BuyDoor"}` would ban chalk on all of them. Use dedicated groups. |
| H10 | The soak and smokes hard-code this egg: `ai_soak.gd:704-713` locks "7.440" once `s2_tune` progress is 2 and ends `ee_full` at round 12 by default; `smoke_ee_bots.gd` expects exactly three bot inputs and a 300 s timeout; `smoke_m2.gd:258-265`; `smoke_marks.gd:301`. | files cited | All need the new step list; the soak needs more rounds and Scrip for 3,500 of doors. |
| H11 | `debug_skipto` runs every skipped step's `on_complete`, including profile actions. | quest_manager.gd:1071-1086 | The "step select" button must run in practice (Egg Mode) or on a `_qa_` profile, never the owner's save. |
| H12 | Bots are in `GameState.player_ids`. | map_root.gd:347-349; game_state.gd:85 | `per_extra_player` and `is_solo()` count bots as players: a human with three bots gets four-player numbers. |
| H13 | Each completed step pays 500 XP and an `egg_step` challenge event. | profile_save.gd:1665-1667 | More steps means more XP per run; feed this into Part A's level curve. |
| H14 | `FieldRadio._payoff()` shows "GLASMACHER CALLING / Kaltenbrunn is unlocked" on the third lock, and `interact` gates only on `notes_step`. | field_radio.gd:80-85, 121-123, 126-135 | If the tune is not the last step, or new steps sit between the notes and the tune, the banner and the gate are wrong. |
| H15 | Net: runtime objects need the same path on every peer; a rejoining client needs taken pickups resent (launch_desk does this by hand for the notes). The joined map packs the snapshot under a byte budget. | launch_desk.gd:383-387; net_match.gd:1038 | New pickups need a late-join restore; keep per-step progress small. |
| H16 | `save_point` appends the quest id, not the step id. | quest_manager.gd:994-997 | `checkpoints` is not usable as "last step reached"; do not build retry on it. |
| H17 | Setting `hint_mode` has no reader besides its two toggles (grep). EASTER_EGGS.md:8 describes a 3-minute "ledger note". | settings.gd:94; menu_settings.gd:172; pause_menu.gd:671 | "Hinted in the world" cannot lean on Hint Mode. |
| H18 | Voice bake uses ElevenLabs (key, quota, network). The gate needs every line in the manifest `files` or `missing` with a reason. | tools/voice.sh:10-11; test_vo.gd:90-110 | May end as a stand-in plus a NEEDS_DEVIN line. Each line adds an .ogg and a lipsync JSON to the web pack. |
| H19 | Egg Mode feeds only `kill_count` steps and suppresses boss rounds. | rounds.json:17 `feed_step_types` | A boss or defend step must bring its own enemies or it cannot be practised. |
| H20 | Performance: new props should use shadowless lights and fade ranges as `choir_loft.gd:19-27` does; the church sits in the culled-rooms set (`645bc8477`). | choir_loft.gd | Check the frame budget in the church and the Deep. |
| H21 | No wiki generator is in this tree (`tools/wiki`, `launcher/wiki` absent); wiki pages are `docs/<update>/wiki.md`. | git ls-files | "Update the wiki" means a docs page plus EASTER_EGGS.md. |
| H22 | The bell egg counts kills below ground toward its echoes (task text "Kill enemies below"). | deep_bell.gd:52 (counter code nv) | A defend step in the Deep would advance the bell egg as a side effect. |

## 7. "You decide" inputs (each open design call in your area: the options and your recommendation with one reason)

| # | Call | Options | Recommendation and reason |
|---|---|---|---|
| D1 | How many steps | 4 (literal double) / 6 / 8 | **8 engine steps** (the 2 today + 6): the only count that fits one step of each of the seven kinds plus the boss item; in player actions it is about 6 to 14, close to "twice". |
| D2 | Where the new steps go | after the tune / between notes and tune / in front of the notes | **Between**, with `s1_notes` first and `s2_tune` last and their action lists unchanged: the reward chain, `FieldRadio._payoff`, the soak's last lock and three tests keep working. |
| D3 | Which church boss | the choir Foreman as is / the same Foreman, quest-summoned and named / a new HomageBoss / Koloss | **The existing choir-loft Foreman, summoned by the egg's own script at the organ and given a name and a `dread` look in data**: it is already in the church and replicated; a new boss is a model, a smoke and a balance pass. |
| D4 | How the kill becomes an item | `kill_condition` / own script + `flag` step / own script + `give_item` | **Own script tags the actor, gives the item on death and re-summons at the organ while the item is missing**: avoids H3 and H4 and makes the step retryable. |
| D5 | Engine changes | none (sensors only) / small generic additions | **One small addition: an optional time limit that calls `fail`**, pure and unit-tested; everything else is data and one world script. Reason: a timer in world code would be re-invented per step. |
| D6 | Scene or run time | regenerate map00 / run-time script + data file | **Run time**: `map00.tscn` and `gen_map00.gd` were changed all day by another session. |
| D7 | One quest file or two | extend `map00_radio.json` / add a second file | **Extend, `version: 3`**: the guard pins the file count and bots only plan `map00_` ids at the Inn. |
| D8 | Part-way reward | `scrip_all` / `tier_gift` / a Part A consumable / a power-up | **`scrip_all` of a few hundred at the boss item** (the action exists; Scrip helps pay the crypt door and cannot make round 30 easier); switch to a consumable once A4 exists. |
| D9 | A step in the Deep | none / Galleries only (-10) / deeper | **One step, Galleries level, reachable from the crypt's ossuary shaft**, after checking that an egg bot can get down (H8); deeper floors need the lift, mine power and blast walls. |
| D10 | Solo and squad numbers | one value / per-player tables counting bots / counting humans only | **Per-step `solo` values in data and a helper that counts humans plus weighted bots**: `player_ids` includes bots (H12). |
| D11 | Bots and the boss | new `fight` task / `hold_zone` at the organ while the boss lives / escort | **`hold_zone` near the organ loft with a `while` condition for the boss**: the bots' normal combat fights it; smallest planner change. |
| D12 | Guard update method | hand-edit / run the snapshot tool | **Run the tool, then require that the diff touches only the `map00_radio.json` block.** |

Illustration only, one kind per step, all on existing zones (the lead decides the fiction): find = the three notes (kept); solve = a seeded code read from a prop in the crypt, keyed at a new input; boss + carry = the organ loft Foreman's item carried to its socket; defend = a `holdout` in KRYPTA or KIRCHE; shoot = a `kill_count` or a shot sequence in the churchyard; time + ride = a horse or Krad run from the church to the launch site or airfield inside a limit; finale = the tune (kept).

## 8. Tests and smokes (what covers this area now; what new ones the order needs here)

| Covers today | What it pins |
|---|---|
| test_quest_graph.gd | validity; the whole flow (`s1_notes` active, `s2_tune` locked, wrong lock resets, third lock completes, `map00_complete`), every beat in order, the tonic credit |
| test_u11_egg_guard.gd | 2.4 |
| test_bot_ee.gd | every step has a valid `bot_task` (:48); `s2_tune` is `final` + `commit: last_input` (:111-112); knowledge from collecting, not from skips (:187); radio commit rules (:414, :506) |
| test_objective_log.gd | every step has done / hint / guide (:44); ruined-inn texts (:309); story + said per Map 0 step (:332-336, lists the two ids) |
| test_chalk_rules.gd | egg surfaces from the quest files |
| test_egg_mode.gd, test_egg_rewards.gd | Egg Mode rules; Requiem and Letzte Fahrt rewards; Classic Rules keeps tiers off |
| test_t411_church.gd | church doors, prices, zones, navmesh both ways |
| test_vo.gd:90, test_player_bot.gd:269-294, test_progression_u22.gd:413, test_menu_scene.gd, test_world_map.gd | audio gate; the agent's egg block; map medal; menu cards |
| smoke_ee_bots (`--full`), `ai_soak --scenario=ee_full` / `--until-egg` | bots finish the egg alone; no step failed |
| smoke_m2, smoke_marks, smoke_choir, smoke_u36_deep, smoke_inn_ruins, smoke_egg_mode, smoke_front_quests, smoke_front_session | the egg by hand; map marks on notes; the loft ambush; the Deep; the ruins; practice; both eggs in the joined map |

New ones the order needs here:
- GUT: the new graph (validate, order, each step's happy path and its fail then retry); the time-limit rule if added (pure); solo against squad values per step; the boss item given once, re-summon while missing, no reaction to a bell guardian's or Requiem Foreman's death; final reward lists unchanged (compare the two action lists with the old ones); every new voice id exists and is baked or listed; objectives texts incl. `alternate`; new bot task planners with fakes; guard fixture changes only one block.
- Smokes: one per new step (order section 10), each using `debug_skipto` on a `_qa_` profile; the whole egg solo by a scripted player; `smoke_ee_bots --full` rewritten for the long egg; a two-peer run where the client does a pickup, an input and a delivery; the egg with `inn_destroyed` set; the egg in the joined map (update `smoke_front_quests`).
- Soak: `ee_full` with a higher `--max-round`, the completion rate and minutes before and after.

## 9. Open questions for the lead

1. `master` (= `origin/master`, `f2ad7d82f`) already holds One Front and is 7 commits ahead of `u40-00`. Re-cut the UPDATE 40 worktrees from it? Is UPDATE 39 finished (branch `u39-09` still exists)?
2. Does "twice as many" count engine steps (2 today) or what the player does (3 pickups + 3 locks)?
3. May Part B edit `smoke_front_quests.gd` (UPDATE 39's joined-map smoke)? It cannot pass with a longer Inn egg otherwise.
4. Should the egg stay finishable after the inn is destroyed? If yes, every new object stays outside the inn's footprint or `launch_desk._salvaged` is extended.
5. Does a scheduled Foreman ever appear on the Inn side of the joined map (enemies.json lists only map01 / map02)? Not verified; it matters for H3.
6. Wire the unbuilt cutscene `m0_glasmacher_calling` (NOT_DONE item 8) into the longer egg, or leave it out?
7. If the ElevenLabs bake cannot run unattended, which stand-in is acceptable: Kokoro takes, or subtitle-only lines listed under the manifest's `missing`?
8. Where does "the wiki" live for this update: a new `docs/u40/wiki.md` only?
9. May the egg's script reuse `bot_crossroads.gd`'s floor travel read-only, or must egg bots stay above the Deep?
10. Is Bolt / Vendelin voiced for squad beats? The `M0_EGG_*` categories exist only for DUT, PEG, DEA, WRN, JAK.
