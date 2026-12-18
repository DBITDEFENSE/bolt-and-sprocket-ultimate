# UPDATE 40 audit, gap 7: THE_BAR, the size of Part B, and what A8 can stand on

Read-only. Checkout `.wt/u40-00` at HEAD `769181ead` (= `master`; the critic read `cfb03e510`, so its `net.gd`
line numbers are 12 lower than mine). Nothing was run. Paths are relative to the checkout root. "Order :N" is a line
of `docs/work_orders/UPDATE_40.md`. "nv" = not verified. This file is the only file written. Shell use was read-only
(`wc`, `sed -n`, `grep`, `git grep`, `git log`); one `git rev-parse HEAD` was outside the allowed verb list.

## 1. Files read (path, lines)

| File | Lines | Read |
|---|---|---|
| docs/work_orders/UPDATE_40.md | 196 | whole |
| docs/THE_BAR.md | 1087 | whole |
| docs/u39/BAR.md | 36 | whole |
| docs/NOT_DONE.md | 130 | whole |
| docs/gravelight/MULTIPLAYER_PROGRESSION.md | 386 | 1-130 |
| docs/u40/audit/_critic.md | 587 | whole; and the cited lines of quests_egg, canon_tone, challenges_medals_cards, weapons_core, online_friends_supabase, vehicles, bots, progression_levels |
| gravelight/weapons/weapon_cosmetics.gd | 467 | whole |
| gravelight/autoload/profile_save.gd | 2317 | 1-345, 765-775, 800-1020, 1320-1870, 2160-2317 |
| gravelight/autoload/event_bus.gd | 147 | whole |
| gravelight/autoload/game_state.gd | 341 | whole |
| gravelight/autoload/scrip_bonuses.gd | 249 | whole |
| gravelight/world/scrip_tag.gd | 76 | whole |
| gravelight/player/muster.gd | 401 | whole |
| gravelight/progression/medal_judge.gd | 230 | whole |
| gravelight/progression/progress_math.gd | 174 | 1-110 |
| gravelight/net/friends_rules.gd | 389 | whole |
| gravelight/net/chalk_rules.gd | 148 | whole |
| gravelight/net/player_identity.gd | 399 | 1-122, 168-274, 326-345 |
| gravelight/net/squad_social.gd | 539 | function list, 404-424, 471-495 |
| gravelight/net/lobby_service.gd, lobby_rules.gd | 884, 225 | 696-747; 175-187 |
| gravelight/autoload/net.gd | 1632 | 296-310, 654-657, 1236-1370 |
| gravelight/maps/map_root.gd | 668 | 1-114, 150-279, 540-668 |
| gravelight/net/net_match.gd | 1840 | 760-772 |
| gravelight/world/zone_volume.gd, match_moments.gd | 77, 812 | 55-77; grep of `zone` |
| gravelight/maps/front_inn.tscn, front_valley.tscn | 9 each | whole |
| data/gravelight/muster.json, front_bomber.json, squad_social.json | 54, 24, 44 | whole |
| data/gravelight/cosmetics/stamps.json, quests/map00_radio.json | 90, 64 | whole |
| data/gravelight/progression.json, challenges.json, medals.json, traps.json, people_extra.json | 797, 1582, 186, 101, 445 | 521-530 and 632-682; 444-456; greps of keys |
| gravelight/tests/fixtures/u11_egg_guard.json | 158 | 1-16 |

## 2. What exists today

### 2.1 THE_BAR: what it is and the rules it scores by

- A per-map scorecard, 28 rows, 0 to 3, seven columns (docs/THE_BAR.md:35-71). Written 2026-11-01, re-scored
  2026-11-02 at `db4c9ef6` (:78-124). The Inn column was never scored again: the church, the crypt, the Deep, the
  airfield, the rocket site and the bell egg are in no cell. Treat "Inn 71" as the November Inn.
- Scale (:17-20): 0 none, 1 placeholder or unmeasured, 2 "a real, working version that is not what you remember the
  map by", 3 "the thing you tell someone about". "Unmeasured is scored 1, never guessed up" (:19). At the re-score:
  "a feature in data that no run, test, smoke or capture shows is 1" (:82, :1042).
- Shared systems are not scored (:829-836): the Crucible and its tiers, perk machines, the crate pool, the campaign
  carry, pause tabs, the menu. **All of Part A is a shared system. It moves no cell.** Only Part B, and any A8 piece
  that is placed on one map, can change the Inn column.
- "Only here" counts a feature only when a player can act on it, no other map has it, and a smoke, test, run or
  capture shows it (:864-866); the Inn has 6 (:870).
- Scoring notes for build work (:1003-1017): several 3s are cheap to copy: `MapAmbience` + JSON, `ExtraPerson` Talk
  cards, the `PowerSwitch` table, "the chandelier/ore-cart/live-wire trap scripts with an art `style`",
  `lighting/shots_<map>.json`. Captures are Compatibility software GL, which favours interiors (:1009-1013).
- How to re-score (:1019-1049): the same capture sets (`capture_cams.json`; new cameras join an existing set),
  `tools/ai_soak.sh --scenario=... --runs=3 --max-minutes=20`, "bot egg completions per map out of 3 runs", and a
  data count: quest files and steps per map, launcher buttons, smokes and GUT files per map.
- One Front has its own provisional card: 53/84, row 12 = 2, "pending a blind run, a split performance pass and full
  quest playthroughs" (docs/THE_BAR.md:1081-1087; docs/u39/BAR.md:3, :20). Rows at 1 there for lack of proof: 5, 14,
  15, 20, 21, 25, 27 (docs/u39/BAR.md:13, :22-23, :28-29, :33, :35).
- The blind review (section 6) was never done (:1075; docs/NOT_DONE.md:34).

### 2.2 Row 12 "A full main Easter egg": what earned each score

| Score | Map | Evidence cell (baseline, re-score) | Ingredients, checked in the quest data today |
|---|---|---|---|
| 3 | Kaltenbrunn | "Requiem: 13 steps, parallel threads, seeded bells, the Foreman's key, Heartstorm, an ending; bots 0/6 past s3" (:282); "honest bots 0/5" (:627) | `map01_requiem.json`: 13 `requires` lists; `random` x1 and `inputs_from` x2; `summon_boss` x2 and a `kill_condition`; a `holdout`; a `cutscene` step |
| 3 | Totenhafen | "LETZTE FAHRT 16 steps, seeded cipher, 3 holds, boss, sail, dive; bots 3/15" (:628) | `map02_letzte_fahrt.json`: 16 `requires`; `random` and `inputs_from`; `summon_boss`; 5 `hold_zone` bot tasks; a `cutscene` step; `scrip_all` |
| 2 | Inn | "Glasmacher Calling: 2 steps, a cutscene-lite, unlocks Map 2; bots 1/1" (:281, :626) | `map00_radio.json`: 2 steps, one `reset`, nothing seeded, no boss, no hold, no cutscene step |
| 2 | Acts I-IV | 5 or 6 steps each, a passing smoke, "never reached by a soak" (:284-287, :629-632) | 22 steps over four acts in `map04_kuendigung.json` |
| 0 | Totenhafen at baseline | "no quest file ... design only" (:283) | |

What a 3 required, read from the two 3s and section 3.1 ("a step graph like Requiem's gives row 12 its 3", :902-903):
1. thirteen or more steps; 2. a step graph with parallel threads, not a line; 3. one seeded element, so a second run
differs; 4. a boss whose drop is a quest item; 5. a timed stand; 6. an ending; 7. evidence that a run shows it.
**Bots finishing was not required** (Requiem held its 3 at 0/5). Five or six steps with a smoke scored 2 four times.

### 2.3 The Inn's low rows (re-score column, :92-120) and what could lift them

| Row | Inn | Evidence today | Lifted by |
|---|---|---|---|
| 14 trap with a show | 0 | "none" (:305, :650); `traps.json` has 9 trap keys and no `map00` (grep, 0 hits) | a Part B step built on an existing trap script with a church `style` (the chandelier is Kaltenbrunn's, :306) |
| 10 holdout | 1 | "only the exfil window" (:257, :602) | the "defend" step, as a `holdout` in KIRCHE or KRYPTA |
| 11 buildable wonder weapon | 1 | "crate-only; nothing to build" (:269, :614) | not by Part B; at most a 2 from A8's "rare parts found in the world" if the part is placed on this map and built at the bench |
| 12 main egg | 2 | 2.2 | Part B, if the ingredients of 2.2 are met |
| 8 verticality | 2 | "cellar / ground / hayloft" (:233, :578); the loft and the Deep are unscored | a step at the organ loft and one in the Galleries |
| 9, 23, 25, 28 | 2 | :590, :758, :782, :821 | not Part B's business |

Rows Part B can lower: **row 7** "a mini-quest anyone can do" is a 3 on the Inn and cites the same file,
"`map00_radio`: 2 steps ... bots 1/1" (:221, :566). **Row 27** is a 3 because "108 M0 files, all baked" (:461, :809);
the acts sit at 2 for placeholder voices (:812-815).

### 2.4 The first map's egg, the facts Part B's size depends on

- Two engine steps, six player actions: `s1_notes` collect 3 (`data/gravelight/quests/map00_radio.json:10-13`),
  `s2_tune` sequence of 3 inputs (:31-34).
- The reward sits in two places: `s2_tune.on_complete` (flag `map00_complete`, `unlock_map`, `xp` 5000, `archive`;
  :50-56) and the quest's `on_complete` (`grant_all_perks`; :59-63). The guard pins `key:on_complete` and
  `step:s2_tune` separately (`gravelight/tests/fixtures/u11_egg_guard.json:11, :14`).
- Every finished step pays 500 XP by `add_xp` (`gravelight/autoload/profile_save.gd:1665-1667`;
  `data/gravelight/progression.json:16`) and feeds the weekly row `w_eggstep_5`, "Finish 5 steps of any Easter egg",
  3000 XP (`data/gravelight/challenges.json:447-454`).
- `map00_radio` is not in `main_eggs` (`progression.json:523-528` holds `map01_requiem` only), so
  `_on_quest_completed` returns before `egg_complete`, `egg_rewards` and `stats.eggs` (`profile_save.gd:1708-1715`).
  It writes `eggs_done[map00_radio] = true` (:1702-1706) and map mastery (:1707). No count, no time.
- **One Front runs the same egg.** `front_inn.tscn` and `front_valley.tscn` are instances of `map00.tscn` with
  `one_front = true` (each file :3-8). Neither sets `map_id`, whose default is `map00_crossroads`
  (`gravelight/maps/map_root.gd:18`), and `map00.tscn:26938` lists `map00_radio.json` as its quest file.

### 2.5 A8 "a gun with a history": per-weapon facts already saved

All keyed by base weapon id (`base_weapon` strips `_up`, `profile_save.gd:808-809`), one record per weapon type per
profile. Only the local player's kills count (:1535).

| Profile key | Shape and example | Written at | Notes |
|---|---|---|---|
| `weapon_kills` | `{"m1_garand": 412}`; guns and melee ids | new :166; match :1548-1550; commit :1765-1767 | feeds the tally (:944), camo tier (:848), favourite (:1007-1015), Nachtglas (:825-834) |
| `weapon_xp` | `{"m1_garand": 6150}` | :198; :1569-1572; commit :1833-1836 | guns only (:1551); 10 a kill, 15 a head; level cap 30 (`progression.json:642-646`) |
| `weapon_challenges` | `{"m1_garand": {"headshots": 90, "crawlers": 4, "upgraded": 31, "set_piece": 12}}` | :199; :1573-1579; commit :1840-1846 | `set_piece` = kills while `GameState.in_event()` or a `set_piece_flags` flag (:998-1004): kills during a boss fight are counted, the boss is not named |
| `weapon_cosmetics` | `{"m1_garand": {"camo": "", "charm": "charm_x", "stamp": "stamp_black"}}` | :189; :951-976 | dropped when all three are blank (:972-973) |
| derived | `weapon_level` :876, `camo_for` :839, `camos_earned` :912, `weapon_entry` {camo, charm, stamp, tally} :941-945 | | |
| on the wire | identity `weapons[base] = {camo, charm, stamp, tally}` | `gravelight/net/player_identity.gd:74-83`; sanitize :242-254 | ids only; `WEAPONS_MAX` 48, `TALLY_MAX` 999999, `SIZE_CAP` 4096 (:16-22); `fit_weapons` drops entries to fit (:98-118) |

Not saved anywhere: a name, bosses killed or faced, maps, rounds survived with it, best round, first and last use,
shots, damage, matches, Crucible uses, engravings.

The tally as built: one mark per 50 kills, groups of 5, at most 20 marks (10 on a pistol)
(`data/gravelight/cosmetics/stamps.json:3-8`; `weapon_cosmetics.gd:66-72`), so it is full at 1000 kills (500). It is
drawn only when a stamp is equipped and kills > 0 (`weapon_cosmetics.gd:98`); a blank stamp means "a clean gun, no
tally" (`stamps.json:2`). `dress()` adds two nodes, `Charm` and `Tally` (:15-16, :86-127), and is called from four
places: first person `weapon_holder.gd:2087`, third person `remote_body.gd:703`, the lineup `squad_lineup.gd:330`,
the menu `menu_model_view.gd:165`. The mount is computed from the model's vertices and cached per
`base|model|sig` (:101, :131-197).

Signals that already carry the missing facts: `enemy_killed(enemy_id, limb, weapon_id, by_player)`
(`gravelight/autoload/event_bus.gd:15`; ProfileSave ignores `enemy_id`, `profile_save.gd:1529`), emitted for
zombies, the Foreman and homage bosses (`zombie.gd:3825`, `foreman.gd:681`, `homage/homage_boss.gd:835`);
`boss_spawned(enemy_id)` (:24); `weapon_upgraded` (:61); `weapon_acquired(player, weapon_id, source)` (:50);
`crucible_started` (:63); `weapon_fired` (:91, once per shot).

### 2.6 A8 "fallen tags": where the position at the end of a run can be read

| Need | What exists | Evidence |
|---|---|---|
| A position on the bus | none: `game_over(stats)` and `player_downed(player)` carry no position; only `enemy_killed_at`, `explosion`, `player_jumped`, `weapon_fired`, `overclock_burst`, `magpie_drop` do | event_bus.gd:10, :16, :23, :31, :56, :84, :86, :91 |
| The game-over payload | `GameState.stats` + `players` rows + `squad_orders`; no position | map_root.gd:587-589 |
| A reader that works | `ProfileSave._pos_of(pid, tree)`: static, walks the `players` group, returns `[x, y, z]` or null | profile_save.gd:2223-2231 |
| Who calls it | only the host's medal judge, on a down | profile_save.gd:2253-2255 |
| The local player node | `MapRoot.players` pid to Player; alive in the tree when `game_over` is emitted | map_root.gd:44, :596-612 |
| The "best run" test | `r > best_round[map]`, not practice, not a no-progress map | profile_save.gd:1740-1742 |
| A zone name for the text | `ZoneVolume.zone_at(tree, p)`; `MatchMoments.zone_phrase("TAPROOM")` gives "in the taproom" | world/zone_volume.gd:63-65; world/match_moments.gd:143, :330-336 |
| A place check | `ChalkRules.near_egg` and `near_prompt` with `egg_pad_m` 1.5 and `prompt_pad_m` 0.7 | net/chalk_rules.gd:115-138; data/gravelight/squad_social.json:14-15 |
| A pickup that already is two dog tags | `ScripTag`: drifts to a standing survivor, host decides the pickup, 20 s life | world/scrip_tag.gd:1-76; scrip_bonuses.gd:220-238 |
| Showing a host-spawned node to clients | `Net.session.spawn_dynamic(node, script_path, props)` | scrip_bonuses.gd:232-233; net/net_match.gd:765 |
| The friend's name and card | the friends cache keeps `{code, name, card}` per friend, cleaned | net/friends_rules.gd:143, :218-228 |
| Is a friend in my squad | the identity carries `friend_code`; `recent_squad` rows keep `code` | player_identity.gd:60, :216; net/lobby_rules.gd:175-180 |

### 2.7 A8 "squad kits": what already detects a pairing across players

No code compares two players' kits. `Muster.match_kits` is read per player only, through `Muster.value` / `mult` /
`has`, at ten call sites (`player.gd:292, 572, 1190, 2719`; `weapon_holder.gd:943, 1662`; `ammo_box.gd:59`;
`barricade.gd:140`; `revive_point.gd:45`; `trapped_pilot.gd:111`). What a pairing can stand on:

| Seam | What it does today | Evidence |
|---|---|---|
| Every peer holds every human's kit | the host sanitizes a peer's kits into the roster and sends the whole roster to everyone; each peer fills `match_kits` for every pid | net.gd:1357-1363, :654-657; muster.gd:20, :316-329 |
| One read point for effects | `Muster.value(pid, key, default)`: `_mult` keys multiply, numbers add, a string replaces; 12 habit rows; the hook list is in `_doc` | muster.gd:353-366; data/gravelight/muster.json:2, :16-53 |
| Classic Rules | `begin_match` leaves `match_kits` empty, so anything computed from it is off | muster.gd:316-319, :333-334 |
| Same squad from start to end | `ProgressMath.squad_bonus(start, end, local_pid, cfg)`: +5 % per other human, cap 15, +10 same squad; XP only | progression/progress_math.gd:27-40; progression.json:634-638; profile_save.gd:1770-1772 |
| Two players, one event, on the host | MedalJudge rules: `trade` (a kill within `radius_m` and `window_s` of a teammate's down), `clutch_revive`, `revive_under_fire`, `door_crew`, `carry`, `last_one_standing` | progression/medal_judge.gd:137-206; medals.json rule types |
| A squad-wide count | Squad Orders: the host counts, the totals ride the state broadcast, clients clamp them | profile_save.gd:1326-1356; challenges.json:457-650 |
| A tonic effect that reaches teammates | `magpie_shared` on a Magpie Mead tier: the only one | perks.json:497, :530; perk_manager.gd:1128 |
| Proximity between squadmates | bosses read the squad (`alone`, `hurt`, `downed`); bots have `nearest_teammate` | enemies/foreman.gd:323; homage/paul.gd:593; bots/bot_ee_hub.gd:750 |

The other three starting points are covered: the field workshop is the Armorer's Bench (weapons_core.md:179), crew
roles stand on four named gun seats (`data/gravelight/front_bomber.json:12-17`; vehicles.md:170), rivalries read
friends' summaries (online_friends_supabase.md:198).

## 3. How it is wired

- **End of a match.** Host or solo: `_game_over()` builds the payload and sends `_rpc_game_over` (map_root.gd:582-592).
  Every peer: `show_game_over` applies the host's squad totals, emits `GLBus.game_over`, adds the report (:596-618).
  `ProfileSave._on_game_over` ignores the payload and calls `finish_match()` (profile_save.gd:1722-1723), which runs
  while the map and the players are still in the tree. A quit goes another way: `_to_menu` sets the MENU phase and
  changes the scene (map_root.gd:629-637) and `ProfileSave._process` commits on the MENU phase (:153-155); whether
  the players are still in the tree at that moment is nv.
- **Downs.** `player_downed(pid)` reaches every peer (a client hears it relayed, map_root.gd:553-555). ProfileSave's
  own handler sets `cur_match["downed"]` for the local id on every peer (:1616-1618); the position is read on the
  host only (:2253-2255).
- **Kits.** A peer sends `Muster.profile_kits()` at join; the host accepts kits in the lobby only (`in_match`
  refuses, net.gd:1358) and "trusts the peer's rank" (muster.gd:301). `begin_match` runs on every peer before the
  players spawn (map_root.gd:179). Classic Rules online is the host's lobby value copied into each peer's settings
  at match start (net.gd:1249-1260).
- **The gun's look.** Own gun: `ProfileSave.weapon_entry` (:941-945). A teammate's: the identity in the roster,
  sanitized by the host (`_rpc_identity`, net.gd:1342), lobby only.
- **Gestures.** A client asks, the host checks the wheel, the sender's state and the cooldown, then relays to every
  peer (squad_social.gd:412-422, :489-492). Bots are refused (:471-476).
- **Headless seam.** A headless run writes `user://_headless_profile.json` (profile_save.gd:22, :70-72). The pure
  pieces (`MedalJudge.judge`, `ProgressMath`, `Muster.clean`, `ChalkRules`, `WeaponCosmetics.compute_mount`,
  `tally_marks`) are tested without a scene.

## 4. The work order against what exists

| Clause | Exists? | Evidence | What must be added |
|---|---|---|---|
| :32 read THE_BAR | read now | section 2.1-2.3 | PLAN.md states: Part A moves no cell; Part B's target is row 12 by ingredients; rows 7 and 27 must not fall |
| :154 "roughly twice as many" | 2 steps, 6 actions | map00_radio.json:10-34 | a number and its reason (7.1) |
| :154 mixed kinds | the engine has `holdout`, `kill_count`, `sequence`, `collect`, `interact`, `chase`, `build`, `cutscene`; no time or ride type | quests_egg.md:55 | one of each kind in the step list; the seeded solve and the hold are also row 12 ingredients |
| :155 whole map | geography exists | quests_egg.md:123 | a loft step and a Galleries step also serve row 8 |
| :156 boss item | the choir Foreman, no item | quests_egg.md:132 | the item on death; this is ingredient 4 |
| :158 hinted, retry | per-type fail paths exist | quests_egg.md:62 | a prop or a line per step; row 27 needs the lines baked |
| :161 final reward stays | two action lists | map00_radio.json:50-63 | keep both lists byte-identical; do not add `map00_radio` to `main_eggs` (that would add 10000 XP and a `stats.eggs` count) |
| :100 egg steps and completions, best times | `eggs_done` is a flag; `stats.eggs` skips this egg | profile_save.gd:1702-1715 | per-quest step counts, completions and best time as new keys; never read `stats.eggs` for the Inn |
| :134 five own ideas, build three, log why | none in any note | _critic.md:168 | section 7.3 |
| :135 gun with a history | tally, four per-weapon keys | 2.5 | a per-weapon record block, a name, a third dressed node, the commit in `finish_match`, a migration step |
| :136 fallen tags | no position kept; the look, the pickup and the place check exist | 2.6 | a latch in `cur_match`, a per-map tag in the profile, the public row, a spawner, a reward |
| :137 squad kits | nothing compares kits; the data path exists | 2.7 | pair rows in `muster.json`, one pure resolver, the result stored in `match_kits` |
| :138, :139, :140 | covered by other notes | 2.7 last paragraph | |
| :49-51 rules 1 to 3 for A8 | Classic empties the Muster | muster.gd:318 | one Classic row per idea (7.3) |
| :169 "every new Easter egg step" smoke | `smoke_front_quests` pins the short egg | quests_egg.md H2 | per-step smokes; that smoke edited in the same commit |
| :183 "step select" button | `debug_skipto` exists | quests_egg.md:59 | also counts for row 26 (:1041) |

## 5. Extension points

**Squad kits.** Put `pairs` rows in `data/gravelight/muster.json` beside `habits`:
`{"id", "name", "needs": [habit_a, habit_b], "effects": {...}}`. Add one pure static, for example
`Muster.resolve_pairs(kits: Dictionary) -> Dictionary` (pid to extra effects), called once at the end of
`begin_match` (muster.gd:316-329) and stored on the kit as `kit["pair"]`. Have `value()` (:353-366) fold that
dictionary in after the habits. Result: no new net message, every peer agrees, Classic Rules is free, and the ten
existing hooks need no edit when a pair uses existing keys. `Muster.clean` (:198-210) and `sanitize_kits` (:302-309)
already bound what a peer can send. A pair that needs a new behaviour gets one new key and one hook.

**Fallen tags.** Latch, do not read at the end: in `ProfileSave._on_player_downed` (:1616-1618) and at the top of
`finish_match` (:1729), store `cur_match["last_pos"] = _pos_of(local_id(), get_tree())` with the zone id from
`ZoneVolume.zone_at` and a `joined` flag from `GameState.world_links`. Commit it inside the existing best-round
branch (:1740-1742) as `profile.fallen[map_key] = {pos, zone, round, joined}`. Spawner: one
`FallenTags.attach(self)` line in MapRoot's attach block (map_root.gd:221-255), a node that reads the friends
cache, checks each spot with `ChalkRules.near_egg` / `near_prompt`, and builds the look from the two-tag mesh of
`scrip_tag.gd:27-35` under its own class name. Reward through `ProfileSave.add_xp` (:767-773) or the Store's pay
path, local to the finder.

**A gun's record.** One new profile key, for example `weapon_record[base] = {name, bosses: {id: n}, maps: [ids],
rounds, best_round, first, last, deeds: [ids]}`, filled from `cur_match` in `_commit_weapons()` (:1831-1847) and
collected in `_on_enemy_killed` (:1529-1553), which already has `enemy_id` in hand, and `_on_round_ended`
(:1604-1608). Engravings: a third node beside `Charm` and `Tally` in `dress()` (weapon_cosmetics.gd:86-127), fed by
one more `entry` key; the four call sites pass `entry` through unchanged. On the wire: at most a few deed ids per
gun inside `weapons[base]`, added to `sanitize` (player_identity.gd:251-253) and to the drop order of `fit_weapons`.

**Vows, the Slate, On Loan, Witness Marks, the Understudy** (7.3): each names its seam there.

**Part B and THE_BAR.** The trap scripts with a `style` (THE_BAR.md:1006-1007), a `holdout` step, `random` +
`inputs_from` (both used by Requiem) and the existing `ExtraPerson` rows on this map (Lanz, Ebert, Hager:
`data/gravelight/people_extra.json:169, :196, :226`) are the cheap ingredients.

## 6. Hazards

| # | Hazard | Evidence | Consequence |
|---|---|---|---|
| H1 | Rows 7 and 12 of the Inn cite the same quest file | THE_BAR.md:221, :281 | a longer, harder egg can cost row 7 its 3 ("anyone can do") while row 12 gains one; keep an easy first act |
| H2 | New lines without the voice key ship as placeholders | THE_BAR.md:461, :812-815; NOT_DONE.md:40 | the Inn's row 27 falls from 3 to 2; the key is the owner's |
| H3 | One Front loads `map00_radio` too and runs as `map00_crossroads` | 2.4 last bullet | Part B changes the joined map; `smoke_front_quests` pins the short egg (quests_egg.md H2); UPDATE 39 still owes "two complete quest playthroughs" on the egg Part B rewrites (THE_BAR.md:1087) |
| H4 | `best_round`, a fallen tag and any board keyed by `GameState.map_id` mix the classic Inn and One Front | map_root.gd:18; front_inn.tscn:3-8; profile_save.gd:1732, :1742 | a tag from a 207 m joined map shown in a classic match, or the reverse; store the `joined` flag |
| H5 | `MapRoot.clamp_inside` uses `drop_bounds` = `Rect2(-20, -30, 80, 94)` | map_root.gd:55-67; map00.tscn:26939 | it would drag a tag from the church (z -47), the airfield or the Deep back to the inn; do not use it for tags (`drop_extra` contents nv) |
| H6 | A run can end in the air, in a vehicle, on the evac bomber, or while spectating | map_root.gd:583, :603; front_bomber.json:10 (`cruise_m` 73) | the last-down latch needs a ground check and a rule for an evacuated run (no tag, or the boarding spot) |
| H7 | A tag next to an egg part or a prompt | chalk_rules.gd:5-12 | reuse the chalk verdict; a refused spot moves to the nearest allowed one. `ChalkRules.egg_data()` reads every quest file at run time, so Part B widens the refused area by itself, and `test_chalk_rules.gd:61-64, :112` compare against the files, not a fixed count |
| H8 | The quit path commits after the phase flips to MENU | profile_save.gd:153-155; map_root.gd:629-637 | a position read in `finish_match` alone can be null; latch on the down |
| H9 | Identity blob: 4096 bytes, `fit_weapons` silently drops weapon entries | player_identity.gd:16, :98-118, :212-213 | engravings and names on the wire shrink what teammates see; a blob over the cap is rejected whole |
| H10 | A gun's name is new free text; younger players use this | order :118; player_identity.gd:4-5 ("the only free text is the squad tag") | keep names local first; anything shown to others goes through `clean_name` / `is_filtered` (:343-377) |
| H11 | Kits are accepted in the lobby only; a late guest and a dropped partner | net.gd:1358; _critic.md:205 | a pair can be half present; resolve against the humans in the match, and say what a late guest gets (nv) |
| H12 | `Muster.mult` runs every frame for stamina and health | player.gd:1190, :2719 | resolve pairs once at `begin_match`; never search the roster inside `value()` |
| H13 | Step XP: 500 a step, and `w_eggstep_5` | 2.4 | 8 steps pay 4000 a run where 2 paid 1000, and one Inn run finishes the weekly row; put it in the order :37 table |
| H14 | `cur_match["doors"]` is set by anyone's door | profile_save.gd:1681-1684 | a "no doors" vow needs its own flag for the wearer |
| H15 | Kills are counted on each player's own machine | profile_save.gd:1535; _critic.md W12 | a gun's record and a tag's round are self-reported, like every stat today; cap them where others see them (`TALLY_MAX` precedent) |
| H16 | `weapon_fired` fires on every shot | event_bus.gd:91 | per-weapon shots or accuracy must add in memory and commit at the end, never save per shot |
| H17 | On a client a homage boss is a generic zombie | NOT_DONE.md:21 | a client's boss deed may carry the wrong `enemy_id` (nv; gap 5) |
| H18 | The egg guard | _critic.md "Facts in hand" 6 | no A8 hook may add a key to a quest file; fallen tags and deeds listen on the bus |
| H19 | UPDATE 39 files | order :26 | none of these seams needs `perk_layout.json`, the bell egg or the flight code. The tag spawner adds one line to `map_root.gd`; crew roles (not this note) is the A8 item that edits One Front's bomber files |
| H20 | New profile keys | _critic.md Contradiction 9 | `fallen`, `weapon_record`, `slate`, `vows` each need the version step of the section that ships them |
| H21 | Fetching friends' tags at match start | the fetch path was not read (nv); presence rows carry no position, friends_rules.gd:248-260 | a network call at load must never block the start; offline shows the cached tags. The web build's friends path is nv (gap 6) |

## 7. "You decide" inputs

### 7.1 Part B

| Call | Options | Recommendation and one reason |
|---|---|---|
| How many steps | 4 (twice the engine steps) / 8 / 13 (the Requiem bar) | **8 engine steps, about 14 player actions against 6 today.** Four cannot hold seven kinds and a boss item, 5-6 steps scored 2 on four acts, and 13 is a new egg, not a longer one. Log it as "twice in what the player does". Agrees with quests_egg.md D1 |
| Row 12 target | "longer" only / write the 3's ingredients into PLAN.md as acceptance | **Ingredients:** a seeded solve, the boss item, one timed stand, two threads open at once, a payoff, and a smoke per step. They are what scored, the count is not |
| Row 7 | let the whole egg get harder / keep an easy first act | **Keep `s1_notes` as it is and put the small part-way reward right after one easy new step**, so "anyone can do" still has its evidence |
| Row 14 | no trap / one step that needs a lever trap in the church | **Optional, only if cheap:** the Inn's only 0. It must not kill the church boss (order :90 spirit) |
| The ending | leave / wire a short payoff | **Leave the reward; a payoff beat is allowed** (order :161 freezes the reward, not the staging). The egg cutscene `m0_glasmacher_calling` is unwired (NOT_DONE.md:15) and belongs to another order: do not wire it here |

### 7.2 The three starting points in this area

| Call | Options | Recommendation and one reason |
|---|---|---|
| What a "matching half" is | (a) two named habits; (b) a role tag per loadout; (c) weapon classes | **(a)** as `pairs` rows: the data path, the sanitizer and the Classic switch already exist for habits |
| Do bots' kits count | humans only / bots count | **Bots count once A1 gives them loadouts**, behind a data flag: a solo player must not be locked out of a whole feature |
| When a pair is live | always / both standing / within N metres | **Both standing.** A distance test is a per-frame cost and no existing rule polls positions (MedalJudge is event-driven) |
| Pair power | new numbers / a behaviour | **A behaviour neither has alone, with no damage or health number**, and listed in the round-10 soak |
| Where the tag lies | the game-over position / the last down | **The last down, latched, with its zone id**: it survives the quit path and is where the run was lost |
| Classic Inn and One Front | one tag per map id / split | **Split by a `joined` flag** (H4) |
| The tag's reward | Scrip / XP or Coupons | **A small XP or Coupon amount, local, once per friend per match**, as online_friends_supabase.md row 12 says: nothing for Classic Rules to switch off |
| The record's scope | per gun type / per bought instance | **Per type per profile**: every saved key is already per base id |
| The gun's name | local / sent | **Local first** (H10); agrees with challenges_medals_cards.md |
| The tally cap | raise it / leave it | **Leave it; deeds carry the long tail.** 20 marks is what fits the stock (`max_marks`) |

### 7.3 Five ideas of my own, each on a system that exists

| # | Idea | What the player does | Extends | Rule 1 | Classic Rules row | Cost |
|---|---|---|---|---|---|---|
| 1 | **Vows** | Puts one vow in a loadout slot ("no tonics before the power", "sidearm only to round 5", "never down"). Keeping it pays a match XP bonus and a cosmetic; the squad sees the vow on the card and sees it break | the per-match flags ProfileSave keeps: `perks`, `downed`, `purchased`, `jumped`, `special_damage` (profile_save.gd:1502, :1507, :1611-1628, :1691-1695); the bonus path of the Squad Bonus (`ProgressMath.with_bonus`, progress_math.gd:44; profile_save.gd:1770-1772); `Muster.clean` for the slot | the only idea that makes a max-level match harder; gives the balance soak a "max level with a vow" row | no gameplay bonus exists to switch off; the vow is still judged and its XP still recorded | small: data rows, one pure judge, one card badge |
| 2 | **Witness Marks** | When a boss falls to my gun, squadmates nearby have ten seconds to salute. Each salute engraves that player's 4-letter squad tag beside the deed on my gun. Solo, Jakub vouches | the gun's record (2.5); the host-checked gesture relay (squad_social.gd:412-422); `clean_tag`, the one free text already allowed on the wire (player_identity.gd:331-339); the third dressed node | cosmetic | nothing to switch off; recorded as a stat | medium: needs the record and gap 5's boss list |
| 3 | **On Loan** | In the lobby I put one saved build on loan. A lower-ranked squadmate who buys that gun gets it with my build and my marks on it. Their kills pay them weapon XP and me a share | kits in the roster (net.gd:1357-1363); `WeaponKit.encode` / `decode` (weapon_kit.gd:431-449); `weapon_acquired` (event_bus.gd:50); the dress entry | serves order :49 directly ("a brand-new player ... still matters"); the wall price is still paid; one loan per lender per match | off with every saved build (`Muster.classic_rules()`); both players' XP still recorded | medium: after A2's saved builds and the purchase-site hook (_critic.md "Facts in hand" 1) |
| 4 | **The Slate** | A revive chalks one on the slate between two players and it outlasts the match. Next time we play, the lineup says who owes whom; paying it back pays both XP, and a cleared slate earns a medal | `player_revived(player, by_player)` (event_bus.gd:32; profile_save.gd:1670-1678); `friend_code` in the identity and `code` in `recent_squad` (lobby_rules.gd:178); a MedalJudge rule (medal_judge.gd:163-175) | XP and a medal only, capped per pair per match in data | nothing to switch off | small: one profile key, one medal row, one HUD line; no server, both machines hear the same revive |
| 5 | **The Understudy** | Playing solo with bots, one bot wears a friend's card and name and carries their marked gun. It plays at the bot skill I chose | `PlayerIdentity.bot_identity` (player_identity.gd:176-200); the friends cache `{code, name, card}` (friends_rules.gd:143, :218-228); A1's bot loadouts | zero: skill and kit are the bot's | the card and name stay (cosmetic); the bot's loadout follows A1's bot row (off) | small for the local half; telling the friend needs the public row |

Spare: **Next of Kin** (a bled-out player's Scrip goes to a squadmate named before the match; gameplay, so off under
Classic Rules; touches the economy and NetMatch). **The Operator Remembers** (a radio slip at match start that
quotes the zone and round of my last run from the fallen-tag latch; text until lines are baked).

Which three to build, with the reason to log: **Vows** (cheapest, no server, and it answers rule 1 from the other
side), **the gun's record with Witness Marks** (the one starting point already half built, turned into a co-op deed),
**On Loan** (the only idea that gives a max-level player a reason to help a new one). If A2's saved builds slip,
**the Slate** replaces On Loan. Fallen tags need the public row and a migration only the owner can apply, so in this
run they can be shown working against the mock backend only; by THE_BAR's own rule that is "unmeasured".

## 8. Tests and smokes

| Covers this area now | Tests | What it pins |
|---|---|---|
| gravelight/tests/unit/test_muster.gd | 18 | kit cleaning, unlocks, slots, "sidearms are sidegrades at round one" |
| test_weapon_cosmetics.gd | 10 | mounts, tally marks, dress |
| test_medal_judge.gd | 11 | every rule from an event list |
| test_player_identity.gd | 15 | sanitize, the size cap, `fit_weapons` |
| test_scrip_bonuses.gd | 9 | salvage tags and bonuses |
| test_chalk_rules.gd | 8 | egg surfaces against the real quest files |
| test_squad_social.gd | 34 | gesture, chalk and quick-chat rules |
| test_u11_egg_guard.gd | 1 | the fixture |
| test_u32_moments.gd | 16 | zone phrases, moment lines |
| Smokes | | `smoke_front_quests`, `smoke_choir`, `smoke_squads`, `smoke_webrtc`, `smoke_egg_mode` |

New ones this area needs:
- Pure: `Muster.resolve_pairs` (both halves, one half, three players, a bot half, Classic Rules gives none); the vow
  judge from a flag set; the slate from a revive list; the record's commit from a scripted `cur_match`; the tag
  latch (down, quit, evacuated, in a vehicle) and the placement verdict beside an egg part.
- Profile: a v6 save gains each new key and loses nothing; the identity with deeds on 48 weapons stays under 4096.
- Guard: after Part B, `git diff` of the fixture touches the `map00_radio.json` block only, and a new test pins
  the two reward lists of 2.4.
- THE_BAR evidence for row 12: one smoke per new step, the bot soak's completions out of 3, and one capture camera
  per new step added to an existing set (:1023-1028).
- Balance soak rows: "max level with a pair live" and "max level with a vow".
- Two-peer smoke: both peers resolve the same pair, and the lender's and the borrower's weapon XP both record.

## 9. Open questions for the lead

1. Order :134 and :194: must the three built ideas be new ones, or may a starting point "beaten" by an own twist
   (the record with Witness Marks) count? I read it as: own ideas, which may build on a starting point.
2. Is a re-score of the Inn column wanted at the finish? The order does not ask for it; without it "row 12 becomes
   a 3" is a design aim, not a recorded score.
3. Part B changes One Front's egg as well (H3). Is editing `smoke_front_quests.gd` in the Part B commit accepted
   now that UPDATE 39 is merged, and who re-runs its "two complete quest playthroughs"?
4. Should a One Front run count toward the Inn's best round and fallen tag, or be kept apart (H4)?
5. May bots' kits complete a pair (7.2)?
6. What does a guest who joins a running match get: no kit, so no pair and no loan (H11)?
7. Step XP after Part B (H13): leave 500 a step, or lower `egg_step` so a full Inn run pays what it pays today?
   The order freezes the final reward, not the step pay.
8. If the new lines cannot be baked (H2), does Part B ship with subtitles and silence, or wait?
