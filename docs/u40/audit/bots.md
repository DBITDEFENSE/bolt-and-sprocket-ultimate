# UPDATE 40 audit: bots (kits, shopping, the egg planner, vehicle bots, the soak harness)

Read-only audit of `.wt/u40-00` at `cfb03e510` (branch `u40-00`). Nothing was run: no Godot, no tests, no soak.
Every "passes" below is what a document or a test file says, not something this audit observed.

## 1. Files read (path, lines)

| Path | Lines | Read |
|---|---|---|
| docs/work_orders/UPDATE_40.md | 196 | whole |
| docs/BOT_AI.md | 1336 | headings; 1-80, 160-266, 411-560, 761-860, 1010-1109, 1136-1336 |
| gravelight/bots/bot_squad.gd | 1594 | 1-774, 1460-1594; outline of the rest |
| gravelight/bots/bot_economy.gd | 1038 | 1-470; outline; bench lines 604-621 |
| gravelight/bots/bot_config.gd | 348 | 1-150, 218-258; outline |
| gravelight/bots/bot_ee_catalog.gd | 402 | whole |
| gravelight/bots/bot_ee.gd | 1840 | 1-135, 593-1172; outline |
| gravelight/bots/bot_ee_hub.gd | 1082 | 406-428, 533-590, 958-998; outline |
| gravelight/bots/bot_ee_knowledge.gd | 62 | not read (named in BOT_AI.md:770) |
| gravelight/bots/bot_crossroads.gd | 321 | whole |
| gravelight/bots/bot_brain.gd | 2050 | grep only (options, kit, crossroads, front) |
| gravelight/bots/bot_planner.gd | 511 | 1-30; outline |
| gravelight/bots/bot_metrics.gd | 738 | 626-700; outline |
| gravelight/bots/player_bot.gd | 596 | 1-80; outline |
| gravelight/bots/jet_bot_pilot.gd, tank_bot_driver.gd, front_pilot.gd, front_bot.gd | 987, 463, 143, 243 | headers (first 30-45 lines) + grep |
| tools_src/ai_soak.gd | 1270 | 1-1028 |
| tools_src/soak_dummy.gd | 559 | 1-135 |
| tools/ai_soak.sh, tools/u25_soak.sh, tools/run_smokes.sh | 19, 23, 38 | whole |
| data/gravelight/bots.json | 431 | 1-260 |
| data/gravelight/ai/ee.json, data/gravelight/bot_planner_learned.json | 63, 25 | whole |
| data/gravelight/ai/economy.json, player_bot.json, data/gravelight/vehicle_bots.json, squads.json | 202, 839, 176, 202 | key dump (values cut at about 200 characters) |
| data/gravelight/quests/map00_radio.json | 64 | whole |
| gravelight/tools_src/egg_guard.gd, gravelight/tests/unit/test_u11_egg_guard.gd | 60, 23 | whole; fixture `u11_egg_guard.json` (158): keys only |
| gravelight/tests/unit/test_bot_ee.gd | 550 | 1-86; test names |
| gravelight/player/muster.gd | 401 | 1-40, 284-401 |
| gravelight/maps/map_root.gd | 668 | 325-425; grep |
| gravelight/autoload/profile_save.gd | 2317 | 17-26, 70-80, 160-220, 553-566 |
| docs/u39/SECTION_7.md, docs/QA_REPORT_U08.md, docs/WORLD_LINKS.md | 95, 119, 33 | whole; 1-30 + 60-119; 14-27 |
| docs/ETHAN_PLAYTEST.md | 363 | grep only |
| docs/u39/soak_before.csv, _agents.csv, _protected.csv | 11, 7, 19 | header + soak_before whole |
| gravelight/tools_src/smoke_*.gd (ee_bots, bot_crossroads, botmode, bots_shop, late_kit, egg_mode, bot_ai, bots) | - | header comments only |

Line counts of the other bot scripts (all in gravelight/bots/): bot_locomotion 1958, bot_aim 1435, bot_trainer 1393, bot_actions 1020,
bot_setpieces 881, bot_move_adapter 866, bot_mark_task 737, bot_mark_orders 582, agent_plan 509, bot_tasks 505, bot_rocket_jump 495,
soldier_brain 425, training_route 420, soldier 292, bot_perception 280, soldier_kits 255, bot_blackboard 247, local_ai 242,
agent_crawler 199, bot_plates 196, bot_flak 194, bot_command_wheel 181, bot_debug_overlay 178, bot_utility 156, bot_prof 88,
bot_pings 86, bot_command_state 61, soldier_body 58, bot_ai_data 54. Total 26,411 in 45 files.

## 2. What exists today

### 2.1 Bot kits (all in BotSquad, host only)

| Kit | Data (data/gravelight/bots.json) | Code | Classic Rules gate |
|---|---|---|---|
| Spawn kit | `spawn_kit` :6 = weapons `["thompson"]`, hold `thompson`, perks `["ironhide_stout","second_wind"]`, `restore_after_down` true | `apply_kit(p, weapons)` bot_squad.gd:245-275; pure helpers `BotConfig.kit_weapons_missing` :58 / `kit_perks_missing` :68 (bot_config.gd) | none |
| Bonus perk ("trait") | `bonus_perk` :18 (enabled, exclude, triggers, fallback_round 4) | `_assign_bonus_perks` bot_squad.gd:209-231; `BotConfig.pick_bonus_perks` bot_config.gd:223-243 | none; only the `bot_bonus_perk` setting (bot_config.gd:246-247) |
| Late kit | `late_kit` :36 = round 25, perk_tier 3, weapon `thompson_up`, crucible_tier 2 | `late_kit_due` bot_squad.gd:282-285 (pure), `apply_late_kit` :308-355 | yes (:285) |
| Round-30 kit | `r30_kit` :45 = from_round 30, perks "all", weapon_tier 2, fallback `thompson_up`, on_revive false, companions false | `r30_kit_due` :375-378, `r30_perk_ids` :383-394, `r30_gun_plan` :401-416, `apply_r30_kit` :444-481, `_r30_teach` :486-506 | yes (:378) |

- Per-brain switches: `BotBrain.options` default `{"perks": true, "bonus_perk": true, "shopping": true, "kit": true, "accuracy_mult": 1.0, ...}` (bot_brain.gd:34). Jakub and the bot-mode agent pass `kit: false` (BOT_AI.md:543-545; player_bot.json `brain` :7).
- `_r30_teach` already carries a gun's attachments and finish across a teaching (`WeaponKit.encode(w.kit)` :492, `p.weapons.set_kit(up, kit, fin)` :497). Attachments exist in a match today (gravelight/weapons/weapon_kit.gd:1-22: five slots, bought at an Armorer's Bench).
- No "loadout" concept for bots: `git grep -i loadout -- gravelight/bots` finds one comment (bot_squad.gd:244). The human's loadout today is the Muster (gravelight/player/muster.gd): a sidearm plus Field Habits per survivor, `ProfileSave.profile["muster"]`. "Bots and Jakub have none" (muster.gd:12); `begin_match` fills `match_kits[1]` only in solo (:316-329).
- A campaign arrival keeps its carried kit instead of the spawn kit (bot_squad.gd:139-142).

### 2.2 Shopping (BotEconomy, data/gravelight/ai/economy.json)

- Pure rules, all static: `want_tier` :34, `tier_of` :44 (unknown gun defaults to tier 2.0), `reteach_save` :55, `gun_allowed` :66, `reserve_scrip` :72, `perk_wanted` :81, `upgrade_wanted` :111, `gun_wanted` :139, `crate_wanted` :169, `door_allowed` :180, `egg_door_allowed` :194, `may_touch` :207, `self_led_door_ok` :223, `wonder_wanted` :240, `value_of` :247, `plan_with_first` :290, `egg_gun_ok` :305 (bot_economy.gd).
- On the map: `best(now)` :310 (cached 1 s; slots repair / buy / crate / resupply), `candidates(anc, range_mult)` :347 returns `{node, kind, value 0..1, label, cost}`.
- Data keys with values: `perk_plan` economy.json:3 (ironhide_stout, second_wind, ledger_lager, "@weapon", ...); `weapon_tiers` :65 (m1911 0.5, thompson 3.6); `weapon_max_round` :102 (kar98k 10, mosin_nagant 12, m1_carbine 14, m1_garand 18); `want_tier_by_round` :108 `[[1,0.5],[4,2.0],[8,3.0],[12,3.6],[18,4.2],[25,5.0]]`; `reserve` :60; `crate` :140; `priorities` :174 (crucible 1.0, flak 0.97, perk 0.95, ammo_box 0.9, gun 0.8, bench 0.6, door 0.45, bank 0.3).
- Bots already choose attachments in a match: `ArmorersBench.options_for_gun` + `BotMarkOrders.pick_bench_option(rows, prefs, scrip)` (bot_economy.gd:610-621; bot_mark_orders.gd:214) with the order in `marks.json` `bench_prefs` :35 (`[["grip","checkered"],["mag","extended"],["sights","radium"],...]`).
- Personality files carry per-survivor taste: `aim.class_pref` (Dutch: lmg 1.45, assault 1.2, bolt 0.7), `economy.save_bias`, `economy.perk_order` (data/gravelight/ai/personality_dutch.json).

### 2.3 The Easter egg planner: two separate systems on Map 0

**A. Data-driven (`bot_task`), used by the egg Part B changes.**
- Types: `BotEECatalog.TYPES` = collect, shoot_target, hold_zone, carry, interact_sequence, kill_with_weapon, escort, turn_key (bot_ee_catalog.gd:22); plus an internal `scout` plan (bot_ee.gd:859-860, 867).
- Task keys: `player_only` (cutscene / final / choice / handoff), `needs`, `find`, `final`, `commit: "last_input"`, `risky`, `full_partner`, `touches`, `think_s`, `priority`, `pause_pressure`, node specs `{"group"}` or `{"class", "where"}` (bot_ee_catalog.gd:4-17, 86-98).
- Modes: setting `bot_ee_help` = off / ask / full; default full (ee.json:3; bot_ee_catalog.gd:23-41).
- Files: BotEECatalog (pure rules), BotEEKnowledge, BotEE (one bot's task: `snapshot` :655, `plan` :839, `plan_<type>` :867-1082, `_execute` :1087), BotEEHub (`assign` :84, `try_brain` :186, `_full_partner` :537, `pick_for` :958). Public API on BotSquad: `ee_assign`, `ee_can_assign`, `ee_task_of`, `ee_cancel`, `ee_assign_node` (bot_squad.gd:551-579).
- Tuning in ee.json: `full_commit_after_s` 45 (:5), `full_final_wait_s` 60 (:7), `full_max_bots` 2 (:10), `shop_break` (:16), `together` (:20), `hold_rally` (:22), `egg_gun` (:26), `pause` (:28), `value` (:39), `scores` (:40: main_quest 100, side_quest 52, per_m 0.25).
- The first map's main egg today: `map00_radio` "Glasmacher Calling", **two steps** (`s1_notes` collect 3 notes, `s2_tune` sequence of 3 frequencies), `bot_knowledge.frequencies` (map00_radio.json:7, 10-12, 31-34). Map 0 loads only this quest file (gravelight/maps/map00_crossroads/map00.tscn:26938).

**B. Hand-coded (`bot_crossroads.gd`, 321 lines): the bell egg, the Deep and the Ho 229 build.** Not data. It preloads `bell_claim.gd`, `deep_bell.gd`, `deep_passage.gd` (:4-6), changes floors through shaft Interactables (`_change_floor` :200-231), rings the bells in order (`_mine` :234-261; several branches only for `brain.is_player_bot`, :81, 89, 104, 107), builds the jet (`_airfield` :154-190). It becomes the brain's action `"crossroads"` (bot_brain.gd:626-635, 450-451). Six commits on 2026-12-17, all UPDATE 39 or its playtest.

### 2.4 Vehicle bots

| Who | Code | Data (data/gravelight/vehicle_bots.json) |
|---|---|---|
| Bot mode (F6) in the Ho 229 | `JetBotPilot` (jet_bot_pilot.gd; states WAIT..DONE :23), goes in only through `JetFlight.input_override` (:4-5) | `jet` :41 (about 100 numbers), `jet_mod` "" :3, `board_jet` false :15 |
| Bot mode in the Sherman | `TankBotDriver` (tank_bot_driver.gd; writes `input_override`, `aim_override`, `fire_wanted`, `mg_wanted`, `dismount_wanted` :4-7) | `tank` :143, `board_tank` false :16 |
| One Front escort wingmen | `front_pilot.gd` `extends JetBotPilot` (:1); made in gravelight/world/jet/front_wing.gd:4, 107 (tuning read at :55) | `front_escort` :4, `front_flak` :14 |

- Weapon choice today: the jet pilot sets `ov["weapon_set"] = 0` once and fires a missile on a lock (jet_bot_pilot.gd:541-551); bombs and cannon by `f.bombs` / `f.ammo` (:184, 207). The tank driver takes targets from `ShermanRules.pick_shell` / `pick_mg` (tank_bot_driver.gd:186-196). No loadout or shell-type choice was found in these files; ShermanRules and JetWeapons were not read (not verified).
- Squad bots (BotBrain) do not pilot; the hub skips a bot riding the train, the bomber or a JetFlight (bot_ee_hub.gd:563).

### 2.5 The soak harness

- Entry: `tools/ai_soak.sh` = `"$GODOT" --headless --audio-driver Dummy --fixed-fps 60 --path . res://tools_src/ai_soak.tscn -- "$@"` (ai_soak.sh:19).
- Scenarios (ai_soak.gd:267): player3, bots3, cousins, kaltenbrunn, totenhafen, ee_full, botmode, fernflug.
- Maps (`MAPS` :56-65): front (the joined map, `front_inn.tscn`), map00, map01, map02, map04a-d.
- Flags (:196-266): `--scenario --runs --seed --max-round --speed --max-minutes --skill --map --god --until-egg --trace --orders --player-kit=baseline|realistic|bots --bots-alone --skip-to-act --egg / --ee=off|ask|full --start-round --character --homage --bots (botmode only, :392) --open-doors --power --give --egg-mode --egg-from --egg-know --posdump --loop --loco --census --tour --local-ai --takedowns`; also `--no-trainer` (:520) and `--feel` (:195).
- Profile and settings: `ProfileSave.path = "user://_ai_soak_profile.json"`, `ProfileSave.profile = ProfileSave.new_profile()`, `GLSettings.path = "user://_ai_soak_settings.cfg"` (:307-309). So every soak is a brand-new rank 1 profile. There is no flag to load another profile.
- Outputs: `logs/ai_runs/` (git-ignored, .gitignore:12): `<run>.csv` long format `run,scenario,seed,section,round,pid,name,key,value,detail` (bot_metrics.gd:689-696), `summary_<scenario>.csv` appended forever (:721-733), `<batch>.md` (ai_soak.gd:1026). Stdout: `[soak] ...`, `[ai_metrics] SUMMARY ...`. The soak does not write to `.smoke_logs`; smokes do (run_smokes.sh:9).
- Metrics already there for section 10: `round_reached`, `bot_downs_per_round`, `human_downs` (bot_metrics.gd:637-639); `all_downs_per_round`, `team_scrip_earned`, `scrip_per_round`, `p1_scrip_per_round`, `team_earned_by_round` (ai_soak.gd:796-810); per-round per-player downs and kills in the CSV's `round` section (tools/u25_soak_table.py:14-22).
- docs/u39/soak_before*.csv: header `round,downs,gross_scrip,ticks,p50_ms,p95_ms`, one row per round. No code writes them: they are copied from the `[front_soak] round= downs= gross= ticks= p50_ms= p95_ms=` lines printed only with `--map=front` (ai_soak.gd:436-443, 761-770). Command: docs/WORLD_LINKS.md:27. soak_before.csv ends at round 10 (a wipe, 4 downs).

### 2.6 Tests in this area (names from the files; none run here)

Unit (gravelight/tests/unit): test_bots (21 tests), test_bots_u02 (19), test_bot_brain (33), test_bot_ee (34), test_bot_u10_eggs (24), test_bot_u10 (22), test_bot_planner (20), test_bot_locomotion (19), test_bot_tuning (16), test_bot_metrics (13), test_bot_late_kit (3), test_bot_r30_kit (6), test_bots_shop_t177 (5), test_bot_ee_shop_break (3), test_player_bot, test_u27b_vehicle_bots, test_front_pilot, test_ai_soak_fernflug, test_u11_egg_guard.
Smokes (gravelight/tools_src): smoke_bots, smoke_bot_ai, smoke_ee_bots (`-- --full`), smoke_bot_crossroads, smoke_botmode (+ _jet, _tank, _rocket), smoke_bots_shop (+ _m0), smoke_late_kit, smoke_egg_mode, smoke_front_bot, smoke_bots_u10, smoke_flak_line_bots.

## 3. How it is wired

| Moment | Call chain | Authority |
|---|---|---|
| Solo match with bots | `MapRoot._assign_bots` (map_root.gd:340-351) gives pids 2.. to the survivors the human did not pick; `_start_bot_session` (:354-366) makes NetMatch + BotSquad; `BotSquad.setup` (bot_squad.gd:90-123) adds a brain per `GameState.bot_ids`, then bonus perks, planner, egg hub, marks | offline = authority |
| Online | bots are simulated on the host, puppets on clients (map_root.gd:146, 408); `ensure_online_squad` (:371) | every kit function returns early unless `Net.is_authority()` (bot_squad.gd:211, 246, 309, 445) |
| Spawn | `add_brain` -> `apply_kit(p, true)` unless `kit` false or a campaign arrival (bot_squad.gd:139-142) | host |
| Revive / respawn | `BotBrain` -> `squad.apply_kit(player, _was_out)` when `restore_after_down` (bot_brain.gd:405) | host |
| Round start | `_on_round_started` -> `apply_late_kit`, `apply_r30_kit` (bot_squad.gd:1508-1520) | host |
| Human loadout | `Muster.begin_match(_online)` before spawn (map_root.gd:179); `apply_match_start` (:202). Online a peer's kit is "structurally checked"; "the host trusts the peer's rank" (muster.gd:301-309) | host |
| Egg, Full Partner | `BotEEHub._process` -> `_full_partner` -> `pick_for` -> `try_brain` (gate) -> `start_on` -> `BotEE.start`; the brain's utility action `ee_task` (actions.json:145, weight 0.88) runs `BotEE.run` | host |
| Egg, bot mode | `AgentPlan.tick_egg` with player_bot.json `plans.map00.egg` (:67): quest `map00_radio`, after `door_cellar`, from_round 2 (BOT_AI.md:1022-1029) | solo or host only (BOT_AI.md:804) |
| Bot mode toggle | action `bot_mode` (F6), pause menu, console `botmode on/off`, `--botmode`, `PlayerBot.pending_on` (player_bot.gd:14-16, 32-34, 131) | solo or host |

**One step taught to the planner, worked through (`map00_radio/s1_notes`).**
1. Data: `"bot_task": {"type": "collect", "targets": {"class": "QuestNote", "where": {"tag": "radio_note"}}, "id_prop": "item_id", "what": "the radio notes", "ping": "NOTE"}` (map00_radio.json:12). The quest's `bot_knowledge.frequencies` is learned `on_collect` of 3 `radio_note` (:7); `s2_tune` lists `"needs": ["frequencies"]` (:33).
2. Validation: `BotEECatalog.validate` (bot_ee_catalog.gd:55-98). The data test walks every step of the quests in its `QUESTS` list and checks a valid task, the `PLAYER_ONLY` list and that each `needs` key is in `bot_knowledge` (test_bot_ee.gd:7-11, 48-60).
3. Pick: `pick_for` scores `main_quest 100 + scores[type] + priority - 0.25 x metres` (bot_ee_hub.gd:989), after `BotEECatalog.gate` (mode, step state, player-only, needs, risky, final; bot_ee_catalog.gd:110-151).
4. Plan: `snapshot` for "collect" lists the resolved nodes with `ok`, `retry`, distance and the quest's own progress (bot_ee.gd:665-679); `plan_collect` returns `{"do": "use", "node": ...}`, `wait`, `done` or `fail not_found` (:883-907).
5. Execute: `_execute` -> `_do_use` (a BotTasks errand: walk, hold use; :1097-1098, 1196). A closed door on the way is bought with the bot's own Scrip (`_try_door` :1561; ee.json `open_blocking_doors`).
6. Knowledge: `BotEEHub.entry_due` returns "collect" when 3 notes are in (bot_ee_hub.gd:406-415), which opens the gate of `s2_tune`.
7. Safety: a bot only makes the input the sequence expects (`safe_input` bot_ee_catalog.gd:205-208); the last input waits 45 s for the player (`commit_open` :219-222); a quest shootable reacts to a bot's bullet only when the plan aims at it this frame (`shot_allowed` bot_ee.gd:560).

So a new step needs: a `bot_task` in the quest JSON, any new `bot_knowledge` key, a `PLAYER_ONLY` entry if it is the player's, and world nodes the specs can resolve (a script class or a group, with matching properties). No planner code changes when the step fits one of the eight types.

**Test and headless seams.** Pure static planners take a snapshot dictionary (tests use fakes; bot_ee.gd:9-10). `--egg-from=<step>` completes earlier steps with their world effects (ai_soak.gd:671-699). `--egg-know` seeds knowledge (:664-667). `EGG_DEBUG` prints plan changes (bot_ee.gd:607-613). `QuestManager.debug_skipto` (ai_soak.gd:673). `BotProf` for brain cost (BOT_AI.md:1309-1311).

## 4. The work order against what exists

| Clause | Exists? | Evidence | What must be added |
|---|---|---|---|
| A1 "Bots get loadouts too" | No. A fixed free kit for every bot; no slots, no names, no levels | bots.json:6-17; bot_squad.gd:245-275; muster.gd:12 | A bot loadout source (data), applied through `apply_kit`; a pure picker; a Classic Rules gate; tests |
| A1 slots: starting weapon / perk / consumable / equipment for bots | Weapon and perks yes (free kit); consumable no; equipment only as grenades and a tactical for humans | bot_squad.gd:249-273; muster.gd:390-401 | Bot handling of whatever the consumable and equipment slots become (owned by the A1 / A4 readers) |
| A1 "irrelevant by round 10", rule 1 | Bots' own kit is already strong: Thompson tier 3.6 against a round-8 want of 3.0, plus Ironhide (250 HP) and Second Wind | economy.json:65, 108; bots.json:6-17 | A decision on whether bot loadouts may exceed today's kit (section 7) |
| Rule 3 Classic Rules for bots | Partly: late and round-30 kits are gated; the spawn kit and the bonus perk are not | bot_squad.gd:285, 378; bot_config.gd:246-247 | Every new bot bonus must read the same toggle; one shared helper is missing (`Muster.classic_rules()` exists, muster.gd:333) |
| A2 "a gun bought in a match arrives with my saved build" for bots | Bots fit parts at the bench by a fixed preference list | bot_economy.gd:610-621; marks.json:35 | If saved builds apply to bots, a per-bot build table; else nothing |
| A7 "Bots pick sensible vehicle loadouts" | No vehicle loadouts found in the bot files; the pilot always selects weapon set 0 | jet_bot_pilot.gd:541-543; vehicle_bots.json:3-16 | A loadout pick per bot pilot role in data, read where the pilot or wingman is made; touches flight code (section 6) |
| Part B "Bots can still help and still finish it" | Yes for today's two steps, by data | map00_radio.json:12, 33; BOT_AI.md:781-791, 1029 | A `bot_task` for every new step; PLAYER_ONLY entries; possibly new reach (the Deep, the crypt) and a boss-item pickup |
| Part B "Teach the bot planner the new steps" | The teaching path is data + eight types | bot_ee_catalog.gd:22 | Kinds with no type today: **time** (a timed step) and **ride** (a vehicle, horse or shaft leg). find, carry, defend, solve and shoot map onto collect / scout, carry, hold_zone, interact_sequence (`think_s`), shoot_target |
| Part B "keep the bot egg-completion soak passing" | Three candidates, all hard-wired to the two steps: `ai_soak --scenario=ee_full`, `ai_soak --scenario=botmode --map=map00`, `smoke_ee_bots -- --full` | BOT_AI.md:781, 1029-1032; ai_soak.gd:488, 704-714, 856-862 | Generalise the harness to the longer egg; current pass state not verified |
| Part B "works solo" for the agent | The agent takes steps through `pick_for` as the player | player_bot.json:67; bot_ee_catalog.gd:122-126 | Review `after`, `from_round` and the break-only timing for a longer egg |
| Section 10 balance soak: new against max-level | Metrics exist; the profile switch does not | ai_soak.gd:307-308, 796-810 | A profile flag or fixture, a kit mode that keeps the loadout, a paired before/after batch script and table |
| Section 10 "every new Easter egg step" smoke | smoke_ee_bots covers the two steps | smoke_ee_bots.gd header | New checks per step; `--egg-from` makes single-step soaks possible (ai_soak.gd:137-140) |

## 5. Extension points

| Need | Attach here | Why |
|---|---|---|
| Bot loadout data | A new block in bots.json beside `spawn_kit` (or per survivor in `ai/personality_<id>.json`, which already holds `aim.class_pref` and `economy.perk_order`) | Tuning stays in data; BotConfig already has the pure "what is missing" helpers (bot_config.gd:58, 68) |
| Applying it | Inside `BotSquad.apply_kit` (bot_squad.gd:245-275), which already runs at spawn, respawn and revive and is host-only | One place; smoke_late_kit and soak_dummy already call it (soak_dummy.gd:106-110) |
| The Classic gate | A pure `static func ..._due(settings_values, cfg)` like `late_kit_due` (bot_squad.gd:282-285) | Matches the tested pattern in test_bot_late_kit / test_bot_r30_kit |
| Bot gun builds | `BotMarkOrders.pick_bench_option` and `marks.json bench_prefs`; kit carry in `_r30_teach` (bot_squad.gd:492-497) | Bots already buy parts; new attachments need rows the picker can rank |
| New weapons in the shop logic | `economy.json weapon_tiers` (:65); a missing id silently counts as tier 2.0 (bot_economy.gd:45) | Every new starting or unlock gun needs a tier or the bots misjudge it |
| New egg steps | `bot_task` per step in map00_radio.json; new knowledge keys in its `bot_knowledge`; ee.json for shared numbers | No code when the type exists |
| A new task type (timed, ride) | Add to `TYPES` (bot_ee_catalog.gd:22), `validate` (:65-85), `snapshot` (bot_ee.gd:664), `plan` (:842-861), `_execute` (:1096), `verb` (bot_ee_catalog.gd:314), a planner test in test_bot_ee | The existing seven-place pattern; `scout` shows an internal type added the same way |
| Reaching another floor for an egg step | A "passage on the way" leg in BotEE beside `_try_door` / `_door_on_way` (bot_ee.gd:1561, 1623) | Today only bot_crossroads.gd knows the shafts; BotEE's `preview` returns "unreachable" when there is no stand point and no blocking door (bot_ee.gd:637-638) |
| Soak profile | A `--profile=new|max|<path>` flag at ai_soak.gd:307-308 that loads a generated fixture into `ProfileSave.profile` | The only line that decides the profile |
| Soak kit | A `--player-kit` mode that gives nothing (soak_dummy.gd:106-120 hands out the bots' kit or a free Thompson) | Otherwise the starting loadout is masked |
| Before/after batch | Copy the shape of tools/u25_soak.sh + tools/u25_soak_table.py (label folder, seeds 1-3, two-folder comparison) | Already produces rounds, downs per round and Scrip per round side by side |
| Vehicle loadout for bot pilots | vehicle_bots.json (a block per role) read where `JetBotPilot.new` / `TankBotDriver.new` are called (player_bot.gd:369, 372) and where wingmen are made (front_wing.gd:107) | Keeps the choice in data and out of the flight model |

## 6. Hazards

1. **`master` has moved.** Local `master` and `origin/master` are both `f2ad7d82f` "Merge One Front and Ethan's Crossroads playtest fixes into master" (2026-12-17 21:44), seven commits ahead of this checkout's `cfb03e510` (21:38). `git merge-base HEAD master` is HEAD itself. From local refs only (no fetch). If that merge is UPDATE 39's, section 0 says to branch from `master`. In this area the seven commits change `gravelight/bots/bot_perception.gd` (+19 -4), `gravelight/tests/unit/test_bot_brain.gd` (+15) and add `docs/u39/soak_after.csv` and `soak_after_agents.csv`, which this tree lacks.
2. **UPDATE 39 files in this area** (commits since 2026-12-14): bot_brain.gd (7), bot_crossroads.gd (6), bot_ee.gd (3), bot_economy.gd (3), bot_aim.gd (3), bot_ee_hub.gd (2), bot_actions.gd (2), bot_planner.gd (2), bot_locomotion.gd (2), front_bot.gd (2), front_pilot.gd (2), vehicle_bots.json (2), jet_bot_pilot.gd, player_bot.gd, training_route.gd, bot_perception.gd, tools_src/ai_soak.gd, egg_guard.gd, the guard fixture, perk_layout.json, bell_ritual.json (1 each). Needs that touch them:
   - A1 bot loadouts: `apply_kit` is in bot_squad.gd, which is not on that list. Safe.
   - A7 bot vehicle loadouts: jet_bot_pilot.gd, front_pilot.gd, front_wing.gd and vehicle_bots.json are UPDATE 39's flight code. Leave for last, as the order says.
   - Part B reach into the Deep or the crypt: the only shaft logic is in bot_crossroads.gd (the bell egg's file). Do not edit it; add the leg in BotEE.
   - Part B planner changes land in bot_ee.gd and bot_ee_hub.gd, both edited by UPDATE 39 (`brain.front` checks, bot_ee.gd:635; bot_ee_hub.gd:189, 563, 575). Expect merge conflicts unless based on the merged master.
3. **Two planners compete on Map 0.** `bot_crossroads.choose` yields to an egg task only when it is holding or was ordered (bot_crossroads.gd:61-62); otherwise it can replace the brain's pick with "crossroads" (bot_brain.gd:634-635), and a human-led bot follows its leader between floors first (:69-75). A Full Partner bot sent to the church or the Deep by the new egg can be pulled off by the bell-egg planner. Not traced further than these lines.
4. **The egg guard.** The test fails on a changed, missing or new part and on a changed file count (test_u11_egg_guard.gd:13-23). `bot_task` is inside each step's hash, so no other egg's bot task may be edited. `bell_ritual.json` is hashed too (egg_guard.gd:52-59). After Part B the fixture diff must show `map00_radio.json` entries only. A second quest file for the Crossroads would change the file count. `egg_guard_snapshot.gd` (12 lines) was not read: whether it rewrites the whole fixture is not verified.
5. **The harness hard-codes the short egg.** `ee_full` ends on `map00_radio` complete with max round 12 (ai_soak.gd:288-291, 488); `_tick_ee` locks `"7.440"` once `s2_tune` progress is 2 (:704-714); the extras read `s1_notes` / `s2_tune` (:856-862). If the radio is no longer the last step, or step ids change, these silently stop meaning "egg complete".
6. **The real profile.** The soak points ProfileSave at its own file (ai_soak.gd:307). Other headless tools rely on the T-389 guard (profile_save.gd:71-72, 558-561), which only covers headless runs (:553-554). A windowed "Max-level test profile" button must set its own `user://_qa_*` path and build the profile from data; never copy the owner's save.
7. **Saved settings can leak into a soak.** The soak changes `GLSettings.path` and then sets only some values (homage, egg mode, bot AI, takedowns; ai_soak.gd:309-314, 346-347). `classic_rules`, `bot_bonus_perk` and `bot_ee_help` are not pinned. Whether the settings autoload has already read the owner's file by then is not verified. A balance soak must pin them.
8. **Net authority.** Bot kits are host-side only. A human peer's Muster kit is clamped by structure but its rank is trusted (muster.gd:301). A bot's loadout must come from host data, never from a client. Bot mode runs only solo or on the host.
9. **Performance.** The brain budget is 0.5 ms per bot per frame (BOT_AI.md:792); T-237 allows one think per physics tick (BOT_AI.md:1294-1296). Kit code runs at spawn, revive and round start only: keep it there. The errand list is rebuilt once a second per calm bot (BOT_AI.md:1297-1299); more shop kinds (a field workshop, consumable vendors) add to it.
10. **Web build.** The planner brain is forced to "builtin" on the web (bot_config.gd:95-97). The soak and Ollama do not exist there. Bot loadouts must be plain data with no profile or network read per bot.
11. **Soak noise and bookkeeping.** Bots roll their own RNG, so single runs are not repeatable (BOT_AI.md:193-194). Runs started in the same second shared a run id and overwrote each other's CSV (QA_REPORT_U08.md:19-20). `summary_<scenario>.csv` accumulates across every soak (u25_soak.sh:7-8).
12. **Reaching "past round 10".** With Homage Bosses on, every Map 0 bot-mode run with three bots ended at the Cousins on round 10 (BOT_AI.md:852); the joined-map baseline wiped on round 10 (soak_before.csv); "no soak reached round 30" in UPDATE 08 (QA_REPORT_U08.md:111). The clause "clearly easier past round 10" needs runs that live past it.
13. **Fixed assertions on the current kit.** smoke_bot_ai checks "spawns holding the Thompson" (smoke_bot_ai.gd:122); the soak's "baseline" player kit is the bots' kit (soak_dummy.gd:12-14). Replacing the spawn kit breaks both and every earlier soak baseline.

## 7. "You decide" inputs

| Call | Options | Recommendation and reason |
|---|---|---|
| What a bot loadout is | (a) named data presets per survivor; (b) bots mirror the host's unlocks; (c) keep the kit, add nothing | (a), capped by what the host has unlocked. It keeps the choice on the host and deterministic for the soak |
| Fate of today's free bot kit | (a) keep it as the base and add Classic-gated extras; (b) replace it with a level-driven loadout | (a). It is not a Part A bonus, three smokes and every soak baseline assume it |
| May a bot's loadout exceed a new player's | yes / no | No. Rule 1 says a new player "still matters"; bots already start above a human (Thompson + two tonics against a sidearm) |
| Bot gun builds | (a) reuse `bench_prefs`; (b) a small per-survivor build table | (b) falling back to (a). Personality files already carry class taste, and trade-off attachments need a per-role choice |
| Bots and consumables (A4) | (a) bots never use them; (b) one tactical-tier item with a simple trigger; (c) full use | (a) for the first build, (b) later. Squad-wide plays fired by a bot would decide rounds for the player |
| Balance soak shape | (a) paired A/B runs, same seeds, P1 on a new or a max profile; (b) one match with both; (c) two-peer online | (a) as the gate. Only pid 1 reads a profile today (muster.gd:329); (b) needs a per-pid kit seam that does not exist |
| Which simulated player | scripted player (`player3`) or the agent (`botmode --bots=3`) | The agent. Its brain takes no free kit (player_bot.json:7) and it plays the human's own start kit (muster.gd:12-13) |
| Pass rule for "clearly easier" | set after the fact, or fixed before the run | Fix it before: for example mean round reached up by 1.5 or downs per round from round 10 down by a quarter over five paired seeds. Otherwise run noise decides |
| Getting past round 10 in the soak | homage on (default) / `--homage=0` / `--start-round=10` with matched Scrip | Report both homage on and `--homage=0`. The Cousins end most runs at 10 and would hide the answer |
| Egg steps with no task type (time, ride) | (a) new types; (b) express with existing types; (c) player-only with bots covering | (b) first, (a) for at most one type, (c) as the per-step fallback. Each new type costs seven edit points and a test |
| Egg steps on another floor | (a) call bot_crossroads; (b) a passage leg in BotEE; (c) player-only | (b), after branching from the merged master. (a) edits the bell egg's file |
| The boss-item step | bots may fight and fetch / player-only pickup | Bots fight as normal combat and a `carry` task takes the drop. The agent must be able to finish solo |
| Bot vehicle loadouts | a fixed preset per role in data / a scored pick | A preset per role. The flight code is UPDATE 39's; reading one table at spawn touches the least |
| The longer egg's soak limits | keep max round 12 / raise | Raise and end on the main quest's completion (`_main_quest()`, ai_soak.gd:751-753), not on a step id |

## 8. Tests and smokes

**Covering this area now** (listed in 2.6). The ones the new work is most likely to break: test_bot_ee (the data test and the radio commit tests :48, 414, 506), test_u11_egg_guard, smoke_ee_bots, smoke_bot_ai, smoke_late_kit, test_bot_late_kit, test_bot_r30_kit, test_player_bot, test_u27b_vehicle_bots, test_front_pilot.

**New ones the order needs here.**

| Need | Kind |
|---|---|
| The bot loadout picker: slots, caps, Classic Rules off, no two bots the same where intended | unit, pure |
| A loadout applied at bot spawn, kept through revive and respawn, stacking under the late and round-30 kits | smoke (extend smoke_late_kit or a new one) |
| Classic Rules: every new bot bonus off, the old kit unchanged | unit + one smoke check |
| Every new egg step has a valid bot task; PLAYER_ONLY updated | test_bot_ee data test (lists at :7-11) |
| A planner test per new or reused type with the new step's data | unit, pure, with fakes |
| Egg guard fixture: only map00_radio entries differ | review of the fixture diff + test_u11_egg_guard |
| Each new step done by a bot, one at a time | soak with `--egg-from=<step> --open-doors=all --give=...` (BOT_AI.md:1195-1197) or smoke checks |
| The whole longer egg by bots alone and by the agent solo | `ai_soak --scenario=ee_full`, `--scenario=botmode --map=map00 --until-egg`; `smoke_ee_bots -- --full` |
| The balance soak, new against max, before and after | a batch script + table like u25_soak; output committed under docs/u40 |
| Bot vehicle loadout applied | unit for the pick; a check in smoke_botmode_jet / _tank |
| Brain cost unchanged | the soak's `brain_ms_per_bot_frame` extra (ai_soak.gd:883) against the 0.5 ms budget |

## 9. Open questions for the lead

1. Is `f2ad7d82f` on `master` the UPDATE 39 merge? If so, should UPDATE 40 be rebased onto it before any bot work, given seven commits (one bot script) are missing here?
2. Which run is "the bot egg-completion soak" the order means: `ee_full`, `botmode --map=map00 --until-egg`, or `smoke_ee_bots -- --full`? What is its last recorded result on the current tip? (Not verified here.)
3. Does the longer egg stay in the one file `map00_radio.json` with the radio as its last step? The harness and the guard both depend on the answer.
4. Is "the first map" for the balance soak `map00` or the joined map (`--map=front`)? The u39 CSVs are from the joined map.
5. Will the new loadout system keep `Muster.match_kits` (per pid) as its match-time store? A mixed new and max squad in one soak needs a per-pid entry for a non-local player.
6. Are the church crypt and the Deep on one connected navmesh with the Inn, or reached only through Interactables? (Not verified; decides whether BotEE needs a passage leg.)
7. Should bots count for A5 stats (their kills, downs and Scrip are tracked only by the soak's BotMetrics today)?
