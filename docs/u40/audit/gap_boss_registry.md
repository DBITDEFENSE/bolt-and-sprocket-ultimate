# UPDATE 40 audit, gap 5: one list of boss ids, and who a hit and a kill on a boss belong to

Read-only. Checkout `.wt/u40-00`, HEAD `769181ead` (the branch now equals master, so some lines the critic cited have
moved: `BotPerception.is_boss` is at `bot_perception.gd:208`, not :201). Nothing was run. This file is the only file
written. Paths are relative to the checkout root. "Order :N" is a line of `docs/work_orders/UPDATE_40.md`.

## 1. Files read (path, lines)

| Path | Lines | Read |
|---|---|---|
| docs/work_orders/UPDATE_40.md | 196 | whole |
| docs/u40/audit/_critic.md; quests_egg.md; stats_after_action.md | 586; 279; 312 | whole; 96-145; 105-194; plus a grep for "boss" over all notes |
| gravelight/enemies/homage/homage_boss.gd | 1007 | whole |
| gravelight/enemies/homage/homage_encounter.gd | 467 | whole |
| gravelight/world/choir_loft.gd; bell_guardian.gd | 112; 219 | whole |
| gravelight/autoload/event_bus.gd | 147 | whole |
| data/gravelight/ai/ai_counters.json | 43 | whole |
| data/gravelight/moments.json | 248 | 1-130 |
| gravelight/enemies/zombie_director.gd | 1567 | 20-130, 238-241, 336-392, 690-1030, 1405-1416, `make_puppet_extra` |
| gravelight/enemies/foreman.gd | 1162 | 1-130, 545-720, 1075-1162 |
| gravelight/enemies/zombie.gd | 6290 | 3540-3609, 3768-3842, 3990-3999, 6005-6054, 6150-6209 (not whole) |
| gravelight/net/net_match.gd | 1840 | 39-58, 318-345, 498-560, 945-990, 1066-1075, 1136-1170, 1214-1232, 1362-1382, 1636-1650 |
| gravelight/autoload/quest_manager.gd | 1247 | 14-19, 505-603, 722-800 |
| gravelight/world/match_moments.gd; gravelight/ui/boss_hud.gd | 812; 460 | 300-449; 1-130 |
| gravelight/enemies/homage/horse_round.gd; koloss_round.gd; cousins_round.gd | 276; 236; 963 | 1-160, 196-232; 1-120; 75-79, 355-380, 440-475, 936-947 |
| gravelight/enemies/screamer.gd; map04/shield_cell.gd; homage/paul.gd | 335; 182; 1949 | 228-262; 1-20, 125-160; 1712-1728 |
| The six predicates: bots/bot_perception.gd; player/close_quarters.gd; weapons/lodestone.gd, totenglocke.gd, undertow.gd; world/sherman/sherman_tank.gd | 295; 688; 535; 865; 343; 1612 | the predicate and its neighbours only, plus one `git grep` of every call site |
| gravelight/autoload/profile_save.gd; net.gd; game_state.gd; powerup_manager.gd | 2317; 1632; 341; 443 | 724-740, 1045-1066, 1489-1500, 1525-1585, 2160-2176; 838-870; `_on_enemy_killed`; 384-392 |
| gravelight/world/first_hints.gd; citations.gd; maps/map_root.gd; weapons/crucible_effects.gd; bots/bot_ai_data.gd | 178; 111; 668; 270; - | 155-180; 70-100; 176-192, 232-246; 55-66, 108-118; 40-58 |
| gravelight/enemies/totenvogel/totenvogel_encounter.gd; totenvogel_ship.gd; world/front_armour.gd | 642; 634; 528 | 380-400, 505-540; 428-450; 1-30 and a grep (not whole) |
| data/gravelight/bosses/*.json (9 files) | 2248 | a script dump of every boss block's id, map, round, health and rewards; not read line by line |
| data/gravelight/enemies.json; map00.json; map01.json; map04a-d.json; bell_guardians.json; melee.json; takedowns.json; citations.json | 747; 629; 372; -; 67; 377; 608; 139 | the boss rows only (dumped or by line) |
| gravelight/tests/unit/test_u25_shove.gd; test_u27_takedown.gd; test_u32_moments.gd; tools_src/smoke_choir.gd | 346; 283; 353; 77 | 108-135; 192-226; 222-236; grep |
| docs/NOT_DONE.md | 130 | grep (:21) |

## 2. What exists today

### 2.1 Four boss classes and what each peer holds

| Class | Evidence | `enemy_id` | On the host | On a client |
|---|---|---|---|---|
| `Foreman` extends `Zombie` | foreman.gd:1-2, :74 | `foreman` | not pooled, made by the director (zombie_director.gd:925-935) | a real `Foreman` puppet (`kind_class` 1: net_match.gd:1143; `make_puppet_extra`) |
| `Screamer` extends `Zombie` | screamer.gd:33 | `screamer` | zombie_director.gd:936-945 | a real `Screamer` puppet (`kind_class` 2) |
| `HomageBoss` extends `Zombie`, 12 subclasses | homage_boss.gd:1-2, :341 | the block's `boss_id` | `add_extra` (zombie_director.gd:833-838) | **a plain `Zombie` puppet** wearing the boss id (`kind_class` 0; zombie.gd:6016). No bar, no title card (homage_boss.gd:19; NOT_DONE.md:21) |
| `ShieldCell` extends `Zombie` | shield_cell.gd:1-2, :43 | `shield_cell` | the Account Manager's orbiting cells, regrown after `regen_seconds` (account_manager.gd:635-638) | a plain `Zombie` puppet |

Not a `Zombie` at all: the Totenvogel airship (parts with their own hp, totenvogel_ship.gd:430-448). `ShermanEvent`
uses a `BossHud` bar for a friendly tank (sherman_event.gd:681-691). UPDATE 39's hostile armour calls itself "a
hazard, never ... a second boss" (front_armour.gd:2-3).

`HomageBoss` subclasses and their ids: `CousinHammer` / `CousinReach` / `CousinAlix` (`cousin_hammer`, `cousin_reach`,
`cousin_alix`, cousins.json:78, :95, :115), `HorseBoss` (`totenross`, `totenross_fuhrmann`, horse_boss.gd:299),
`Koloss` (`der_koloss`, koloss.gd:203), `Paul` (`paul`, paul.gd:244), `Slender` (`the_slender`, slender.gd:226),
`Kielholer` (`der_kielholer`, kielholer.gd:245), `Kranfuehrer`, `Bordwart`, `TestPilot`, `AccountManager`
(kranfuehrer.gd:152, bordwart.gd:137, testpilot.gd:171, account_manager.gd:160).

### 2.2 The predicates: six functions, three definitions, and five more hard-coded id lists

| Predicate | Definition | Call sites (one `git grep`) |
|---|---|---|
| `BotPerception.is_boss(z)` bot_perception.gd:208-209 | `ai_counters` row has `boss: true`, or `HomageBoss`, `Foreman`, `Screamer` | 23 (bot_aim.gd 9, bot_perception.gd 4, bot_actions.gd 2, bot_trainer.gd 3, bot_squad.gd 2, agent_crawler.gd 1, relief_squad.gd:439, tank_bot_driver.gd not counted here); host only |
| `CloseQuarters.is_boss(z)` close_quarters.gd:217-218 | `Foreman`, `Screamer`, `HomageBoss`, **`ShieldCell`** | 27: takedowns.gd (10), cutthroat.gd (3), takedown_anim.gd (2), zombie.gd:2996, :3068, :3383, body_shield.gd:151, turned_ally.gd:32, crucible_effects.gd:62, :114, front_armour.gd:98, :335, :417, match_moments.gd:357, bot_actions.gd (1) |
| `Lodestone.is_boss` lodestone.gd:50-51; `Totenglocke.is_boss` totenglocke.gd:56-57; `Undertow.is_boss` undertow.gd:36-37; `ShermanTank.is_boss` sherman_tank.gd:704-705 | `Foreman`, `Screamer`, `HomageBoss` | each weapon's own sweeps, bell_dome.gd:161, :165, undertow_whirl.gd:112, tank_bot_driver.gd:184 |

Hard-coded id lists beside them: `PerkManager.OVERCLOCK_BOSSES = ["foreman", "underwriter"]` (perk_manager.gd:55,
used :544); `VOManager.BOSS_TOKENS` (vo_manager.gd:40); `QuestManager.summon_boss`'s
`[foreman, screamer, der_kielholer, testpilot]` (quest_manager.gd:748); `spawn_range`'s `[foreman, screamer]`
(zombie_director.gd:965); the big-body test `z.enemy_id == &"foreman"` in hit validation (net_match.gd:508).

**Every class test is wrong on a client for a homage boss and a shield cell** (the puppet is a plain `Zombie`, 2.1).
Only a test on `enemy_id` gives the same answer on both peers.

### 2.3 Data lists keyed by boss id: eight, not two

| # | List | Rows | Read by | Peer | Holes |
|---|---|---|---|---|---|
| 1 | moments.json:60-127 `bosses`: id -> `{name, score, special?}` | 16: `foreman`, `screamer` (special), `shield_cell` (special), the three cousins, `paul`, `the_slender`, `der_kielholer`, `totenross`, `totenross_fuhrmann`, `der_koloss`, `kranfuehrer`, `bordwart`, `account_manager`, `testpilot` | `MatchMoments.on_kill` (match_moments.gd:371-373) from the relayed `enemy_killed` | every peer | no airship (it never fires `enemy_killed`) |
| 2 | ai/ai_counters.json:27-42 `"boss": true` | 13 | `BotPerception.is_boss`, bot aim | host | no `totenross`, `totenross_fuhrmann`, `shield_cell`; key `slender` (:34) never matches the real id `the_slender`, and `BotAIData.counter` has no alias (bot_ai_data.gd:46-53), so that row is dead |
| 3 | melee.json `enemy_flags` | a row per enemy and per boss id, plus `boss_default` | `CloseQuarters.flag_row` (close_quarters.gd:208-214) | every peer | the only list a test forces complete against `bosses/*.json` (test_u25_shove.gd:115-126); no "is a boss" field |
| 4 | takedowns.json:432 `boss.bosses` | 17 `{ok, move, why}`, incl. a stale `slender` | takedowns.gd:168 | every peer | - |
| 5 | bosses/*.json `bosses.<key>.boss_id` | cousins (3), horse (2), koloss, map01 `paul`, map02 `the_slender` + `der_kielholer`, map04 (4); map03 is a placeholder | each boss class; test_u25_shove walks the folder | - | block key differs from id for the Cousins (`hammer` -> `cousin_hammer`); likeness.json rows are likeness slots (`devin` -> `boss_id: slender`), not bosses; no Foreman or Screamer |
| 6 | audio.json `events.boss_spawned` | `foreman`, `screamer`, `der_koloss` | audio_director.gd:819-820 | every peer | - |
| 7 | citations.json rows 5, 6 `event: boss_killed` | `paul`, `the_slender` | `Citations.fire` from first_hints.gd:171-173 | every peer | - |
| 8 | enemies.json `enemies.foreman / screamer / shield_cell` | stats and `maps` | director | host | - |

Also: range_sandbox.json (`foreman`, `screamer`, `boss_cap` 3), bell_guardians.json `guardians[].kind`, each map
json's `round_bosses`, each Fernflug act's `boss` block.

### 2.4 Inventory: every boss id that can spawn, where, and how it is summoned

"Joined" = the One Front map: `map_id` stays `map00_crossroads` and `GameState.world_links` is set (map_root.gd:78).

| Id | Map 0 alone | Joined map adds | Other maps | Summoned by | `boss_spawned`? | Bar | Pays on death |
|---|---|---|---|---|---|---|---|
| `foreman` | (1) the choir-loft ambush, once a match (choir_loft.gd:94-95). (2) bell guardians Rail Warden and Last Toll (bell_guardian.gd:70; bell_guardians.json). (3) the range sandbox. **No scheduled Foreman**: `enemies.foreman.maps` = map01, map02 (zombie_director.gd:351, :377-379) | the scheduled Foreman (first round 12-14, then every 5-7; `_map_allows` passes when `world_links` is set, :379); Requiem's bell and Heartstorm summons (quest_bell.gd:104-106; map01_requiem.json:499, :530; shifted by front_valley.gd:241-243) | map01, map02: scheduled, Requiem | `ZombieDirector.summon_boss` :925-935; quests go through `summon_mobile` (quest_manager.gd:748-760) | yes (:934) | none | 500 Scrip to every player if `by_player > 0` (foreman.gd:663-665); one random power-up unless `bell_combat` (:666-668) |
| `screamer` | only The Cantor (guardian) and the range | scheduled from round 20, chance 0.35 rising to 0.75 (zombie_director.gd:357-359; enemies.json `screamer`) | map01, map02 | zombie_director.gd:936-945; `_update_screamer` :815-829 | yes (:944) | none | kill Scrip row |
| `cousin_hammer`, `cousin_reach`, `cousin_alix` | round 10, setting `homage_bosses`, not in Egg Mode; back 5 rounds after a fail-safe | same | - | `CousinsRound` (zombie_director.gd:82-85; cousins_round.gd:355-364) | **no** | 3 | 400 / 300 / 500 each per player; round clear: 1500 each, drops, 3 unlocks |
| `der_koloss` | round 12, then every 8 (koloss.json schedule) | same | map01: 11, every 8 | `KolossRound.attach` (map_root.gd:240) | yes (`adopt`, homage_encounter.gd:297) | 1 | 1500 each, `resupply`, flag `koloss_down` |
| `totenross`; `totenross_fuhrmann` | round 20; round 25 with the Sherman (map00.json:422-440) | same | map01 rounds 20, 25 (map01.json:64-80) | `HorseRound.attach` (map_root.gd:239; horse_round.gd:53-77) | yes | 1 each | 2000 / 3000 each, drops, flags |
| `paul` | - | round 15 (the director builds map01's encounter, zombie_director.gd:87) | map01 round 15 | `PaulEncounter` | yes | 1 | 2000 each, 3 unlocks, intel |
| `the_slender` | - | - | map02 round 25 (campaign 45) | `SlenderEncounter` | yes | 1 | 2500 each, 4 unlocks |
| `der_kielholer` | - | - | map02 round 20 (campaign 40) and Letzte Fahrt (map02_letzte_fahrt.json:69) | kielholer_controller.gd:97-99, :504; zombie_director.gd:872-884 | yes | own | 1500 each |
| `kranfuehrer`, `bordwart`, `testpilot`, `account_manager` | - | - | map04a round 13, 04b round 4, 04c round 6, 04d on zone `F_CORE` | act controllers (act_controller.gd:124-134; mondlicht_controller.gd:215) | yes | own | 1500 each (Account Manager 0) |
| `shield_cell` | - | - | map04d | the Account Manager | no | - | 0 Scrip; regrows |
| `totenvogel` (not an enemy id) | after the jet has flown, from round 14, every 12 (totenvogel.json schedule) | same | - | `TotenvogelEncounter.attach` (map_root.gd:241) | yes (totenvogel_encounter.gd:181) | 1 | per-player plan and a medal through `Net.send_medal` (:505-533) |

`boss_spawned` also carries a non-boss id, `account_manager_escalated` (account_manager.gd:785).

### 2.5 Where a hit and a death are announced

| Event | Emitted at | Arguments | Reaches a client? | Limits |
|---|---|---|---|---|
| `GLBus.enemy_damaged` (event_bus.gd:14) | zombie.gd:3595 (also Screamer and ShieldCell, through `super`), foreman.gd:592, homage_boss.gd:739, paul.gd:1724 (an IV bottle, limb `bottleN`, not his health) | `enemy_id, limb, amount, by_player` | no (not in `RELAY`, net_match.gd:44-53) | no weapon, no kind, no instance; `amount` is not clamped to the health left (zombie.gd:3591-3595; foreman.gd:590-592; homage_boss.gd:738-739). One production listener (zombie_director.gd:76, :238) |
| `Zombie.damaged` (zombie.gd:32), per instance | zombie.gd:3596; a Foreman emits it **only when `bell_combat` is set** (foreman.gd:593-594); a `HomageBoss` never | `amount, limb, by_player, kind` | no | no weapon |
| `GLBus.enemy_killed` (:15) | zombie.gd:3825, foreman.gd:681 (a helmet kill reports `head`, :680), homage_boss.gd:835 | `enemy_id, limb, weapon_id, by_player` | yes, relayed | no instance, no kind; `by_player` is 0 for a world kill. 19 production listeners, 37 uses in tests and tools |
| `GLBus.enemy_killed_at` (:16) | right after each | `enemy_id, position, by_player` | yes | - |
| `HomageBoss.died_boss(boss)` (homage_boss.gd:26, :839) and `event.on_cousin_died(self)` (:842-843) | host | the node | no | homage bosses only |
| `GLBus.boss_spawned` (:24) | 2.4 | `enemy_id` | yes | not for the Cousins |

**The weapon is already at every hit site.** `take_damage(amount, limb, weapon_id, by_player, kind, armor_piercing)`
is the signature of all three (zombie.gd:3551, foreman.gd:565, homage_boss.gd:727). A client's hit brings it:
`Zombie._puppet_damage` -> `NetMatch.send_hit(z, amount, limb, weapon_id, kind, piercing)` (zombie.gd:6171;
net_match.gd:1218-1228) -> `NetMatch.on_hit(pid, net_id, dmg, limb, weapon_id, kind, ...)` (:503) -> `validate_hit`,
clamp to 200000 (:508-511) -> `z.take_blast` or `z.take_damage(dmg, limb, weapon_id, pid, kind, piercing)` (:521-524). Only the bus
signal drops it. The host alone knows the real damage: it applies the boss's limb and state multipliers
(homage_boss.gd:715-724, :737; foreman.gd:573-590) to the raw amount the client sent.

Per-player damage is already kept for one boss: `part.damagers[by_player] += dmg` (totenvogel_ship.gd:444-445), paid
out through a reward plan and `Net.send_medal` (totenvogel_encounter.gd:505-533).

### 2.6 What marks one particular boss

| Boss | Mark | Evidence |
|---|---|---|
| A bell guardian | meta `bell_stage` on the actor; a `BellCombat` child; flag `bell_duel` carries `actor: net_id` to clients; the encounter watches **its own instance** ("even if another boss of the same type died"); a kill is credited only when `pid > 0 and kind != &"world"` | bell_guardian.gd:75, :79-82, :155-157, :162-174 |
| A homage boss | `event` back-reference, `died_boss`, group `homage_bosses` | homage_boss.gd:40, :319, :839-843 |
| **The church (choir-loft) Foreman** | **nothing on the actor.** Only `ChoirLoft.boss` (a host-side variable) and flag `choir_awakened`, set once and never cleared. No meta, no group, no bar, no death listener. Its death is `enemy_killed(&"foreman", ...)`, the same as any Foreman | choir_loft.gd:7, :10, :95-98 |

More on the choir Foreman: human-only trigger (:85); health = `2500 x round x [1, 1.75, 2.5, 3.25]`
(zombie_director.gd:932; round_manager.gd:104-107; enemies.json `foreman`); it holds the round open as an extra
(`take_extra_spawn`, :931; pinned by smoke_choir.gd:67); the loft stops ticking once the boss is dead (:50-52) or
after it drops the boss into the aisle (:72-79), so nothing there can notice the death today.
`QuestManager.boss_alive` reads group `bosses` (quest_manager.gd:781-784), which no node joins; it then falls back
to an id match on active zombies (:785-789).

### 2.7 What already deletes or spares a boss (the baseline for order :90)

| Effect | Zombie, Screamer, ShieldCell | Foreman | HomageBoss | Evidence |
|---|---|---|---|---|
| Blackout power-up (`kill_all(true)` -> `kill_silently`) | dies, `by_player` 0, kind `world` | **dies outright** (no override) | loses 25% of max health | powerup_manager.gd:387-390; zombie_director.gd:1411-1414; zombie.gd:3996-3999; homage_boss.gd:801-803 |
| Death's Door flag | one hit kills, unless meta `bell_stage` | no effect (no branch) | damage x2 | zombie.gd:3591-3592; foreman.gd:565-617; homage_boss.gd:722-723 |
| Crucible tier effects | full | x0.35, no turn or freeze | same | crucible_effects.gd:62-65, :113-115 |
| Boss takedown | - | 12% of max health where the row says `ok` | same | takedowns.gd:1031; takedowns.json:432 |
| Lodestone, Totenglocke, Undertow, shove | hit | skipped | skipped | 2.2; melee.json `boss_default` |
| Easter Egg Mode | no scheduled Foreman, Screamer or boss round | | | zombie_director.gd:349-350; homage_boss.gd:85-86; koloss_round.gd:60-61 |

Profile keys about bosses today: `citations.beat_paul`, `citations.beat_hafenwaechter`, and whatever ids a reward
plan pushed into `unlocked`. No kill-by-boss counter (`_on_enemy_killed` ignores the id, profile_save.gd:1529).

## 3. How it is wired

1. **Authority.** Every boss is simulated by the host or solo machine. Encounters exist only there
   (zombie_director.gd:82-90 `not puppet_mode`; horse_round.gd:55-56; koloss_round.gd:66-67; choir_loft.gd:41;
   bell_guardian.gd:58).
2. **Spawn.** An encounter or script calls `ZombieDirector.summon_boss(id, at)` or `add_extra` + `spawn_homage`.
   Extras get `net_id = 100 + counter % 150` (net_match.gd:1070-1072), so a net id is reused after 150 extras.
3. **A hit.** Host or solo: the weapon calls `take_damage` directly. Client: 2.5. After the hit the host emits
   `enemy_damaged` and pays `hit_nonlethal` Scrip (foreman.gd:600-601; homage_boss.gd:748-749).
4. **A death.** `_die` / `_boss_die` emit `enemy_killed` and `enemy_killed_at`; the host relays both, and every peer
   runs its own listeners: `GameState` counts, `ProfileSave._on_enemy_killed` (own kills only, :1535),
   `MatchMoments` (boss line from list 1), `FirstHints` -> `Citations.fire("boss_killed", {map, enemy})`
   (first_hints.gd:171-173; a citation goes to **everyone in the match**, not to the killer).
5. **Rewards.** The encounter pays Scrip to every pid and calls `ProfileSave._grant_unlock` (homage_encounter.gd:449-457;
   cousins_round.gd:586-587). `_grant_unlock` writes the local profile (profile_save.gd:730-735) and the encounter
   runs on the host only, so **today a client never receives a boss's unlocks.** The one per-player channel that
   does reach its owner is `Net.send_medal(pid, id)` -> `ProfileSave.receive_medal` (net.gd:843-848;
   profile_save.gd:2168-2172).
6. **Seams for tests.** `HomageBoss.debug_kill(by_player)` (:807-809), `Foreman.debug_enrage` (:546-548), the dev
   console's `spawn_boss` (dev_console.gd:474), `HomageBoss.boss_damage` (pure, :715), `HomageEncounter.reward_plan`
   (pure, :461), `NetMatch.validate_hit` (pure, :531).

## 4. The work order against what exists

| Clause | Exists? | Evidence | What must be added |
|---|---|---|---|
| :66 weapon XP from boss damage | No. The host sees every hit with its weapon; the signal drops the weapon and never leaves the host | 2.5 | a host-side tally per (boss instance, player, base weapon), clamped to health actually lost; a way to hand each player their own row; a cap per boss per match (5.2, 5.3) |
| :88 consumables from boss kills | A per-boss `rewards` block and a reward plan exist, but the grant reaches the host's profile only | homage_encounter.gd:449-467; 3.5 | a `consumables` key in the same `rewards` block, granted per pid on the medal-style channel; rows for `foreman` and `screamer`, which have no block |
| :90 none trivialises a boss | Partly. Two existing power-ups already do: Blackout kills a Foreman outright, Death's Door one-shots a Screamer | 2.7 | one refusal rule in the consumable effect code, keyed on the roster id and on an instance tag; say in PLAN.md that the two power-ups keep today's behaviour |
| :96 kills by boss | No counter. The id and the killer reach every peer | 2.5; profile_save.gd:1529 | a `boss_kills{id}` counter beside `weapon_kills`, fed from the relayed event; a decision on last hit against squad credit (7.3); the airship needs its own emit |
| :110 recorded by the host | Yes for kills (the host decides the death). No for damage | net_match.gd:503-526 | the tally in 5.2 is the host's; a client never reports its own boss damage |
| :135 a gun's record of bosses faced | No | challenges_medals_cards.md:142 | "killed with" comes from `enemy_killed`'s weapon id; "faced with" comes from the tally row (a minimum share, in data) |
| :156 an item taken from a church boss | The boss exists; nothing tells it apart and nothing hears its death | 2.6 | an instance tag, a death notice that carries it, a rule for a world kill, a bot-reachable summon (5.4) |
| :169 smokes | `smoke_choir`, `smoke_guardian_online`, `smoke_webrtc` | section 8 | section 8 |

## 5. Extension points

### 5.1 The single list: promote `moments.json` `bosses`, do not write a ninth

It is the only list that (a) holds every id a boss class emits on `enemy_killed`, (b) is read on every peer, (c)
already splits full bosses from lesser kills (`special`), and (d) carries a display name a test keeps free of real
people's names (test_u32_moments.gd:229-231), which the service record and a gun's engraving need. Keep the file and
the key. Add one static reader (for example `BossRoster.has(id)`, `.row(id)`, `.is_full(id)`) and point new code at
it. `MatchMoments` reads `name`, `score` and `special` only (match_moments.gd:423-429), so extra keys on a row are
safe: `map` or `maps` for the service record's grouping, `xp_cap`, `drop`.

Do not rewrite the six class predicates. They decide physics (what a wonder weapon may lift) and their call sites
are tested (test_u27_takedown.gd:224; test_brute_boss.gd:174). Bind them with one new parity test instead (section 8).

### 5.2 A hit that carries the weapon: tally inside the boss classes, not on the bus

The four boss-only `take_damage` bodies are the cheapest hook: `Foreman.take_damage` (foreman.gd:565),
`HomageBoss.take_damage` (homage_boss.gd:727), `Screamer.take_damage` (screamer.gd:232) and `ShieldCell.take_damage`
(shield_cell.gd:131). Each has `weapon_id`, `by_player` and `kind` in hand and can take health before and after, so
overkill and Death's Door clamp themselves. One static call per hit on a boss; nothing is added to
`Zombie.take_damage`, which runs for every hit on the horde and is profiled (`BotProf` sections, zombie.gd:3594-3601).
Skip `by_player <= 0`, kind `world`, a retreating boss (homage_boss.gd:735 already returns) and Paul's bottles.

The alternative, two more arguments on `enemy_damaged`, touches four emitters and three listeners
(zombie_director.gd:238; tools_src/clip_bots.gd:237; tools_src/playtest_gl.gd:145) and then needs a listener that
runs on every horde hit. Do not widen `enemy_killed`: 19 listeners, and the relay has no five-argument form
(`_relay0` to `_relay4`, net_match.gd:953-988).

### 5.3 Getting the tally to its owner

Key the host tally by instance id (not net id, 3.2) and flush on the boss's death, on its fail-safe exit
(`leave`, homage_encounter.gd:316; `_vanish`, homage_boss.gd:663-673) and at game over. Send each human their
own row the way a medal travels (`Net.send_medal`, net.gd:843-848): a host-decided, reliable, per-pid message that
every peer may show and only the owner credits. `NetMatch.notify_player(pid, op, args)` (net_match.gd:1363) is a
second candidate; its op table (`_apply_op`, :1318) was not read. The exit paths are gap 2's topic
(`host_ledger_exit_paths`); this tally should ride whatever ledger that note settles.

### 5.4 A death that names its boss: one new relayed signal

Add `GLBus.boss_defeated(boss_id, tag, weapon_id, by_player)`: four arguments, so `_relay4` carries it once the name
is in `RELAY` (net_match.gd:44-53). Emit it from the same three death functions that emit `enemy_killed`
(zombie.gd:3825 guarded by the roster; foreman.gd:681; homage_boss.gd:835). `tag` = `get_meta(&"boss_tag", &"")`.
Then:
- stats (:96) and the gun record (:135) listen on every peer and need no list walk per horde kill;
- the choir loft sets `boss.set_meta(&"boss_tag", &"choir_foreman")` next to choir_loft.gd:95-98;
- Part B's step can be the existing `flag` step type (quest_manager.gd:17) on a flag the host sets when the tagged
  boss falls, with `on_complete: [{"item": ...}]`. No `kill_condition` on `foreman`, so no other Foreman can complete
  it and none can fire its fail actions (quest_manager.gd:567-576; quests_egg.md H3).

### 5.5 Rewards

Per-boss `rewards` blocks (`scrip_per_player`, `drops`, `unlocks`, `intel`, `flag`) and the pure
`HomageEncounter.reward_plan` are where "what a boss gives" already lives. The Foreman and Screamer have no block;
their reward is inline (foreman.gd:663-668). A roster row is the natural place for their consumable drop.

## 6. Hazards

| # | Hazard | Evidence | Consequence |
|---|---|---|---|
| H1 | UPDATE 39 touched `foreman.gd` (`bell_combat`, the `damaged` emit), `screamer.gd`, `zombie.gd:3591` and owns `bell_guardian.gd`, `bell_combat.gd`, `bell_guardians.json` | `git log`: f31a49223, f47189af1 | 5.2 and 5.4 add lines to `foreman.gd` and `screamer.gd`. Keep them outside the `bell_combat` branches, and run `test_bot_bell`, `smoke_guardian_online` and the guard test after. Do not edit `bell_guardian.gd` |
| H2 | Bell guardians are Foremen and a Screamer by id | bell_guardian.gd:70; bell_guardians.json | "kills by boss" would count The Rail Warden as `foreman`. Read their `bell_stage` meta in the emit to tag them (`cantor`, `rail_warden`, `last_toll`, the ids in bell_ritual.json) without touching UPDATE 39's files, or accept the merge and log it |
| H3 | A Blackout kills the choir Foreman with `by_player` 0 | 2.7 | It is summoned once a match (flag never cleared). If the item needs a credited kill, the step can soft-lock; if it does not, the boss was not "fought". See 7.4 |
| H4 | The choir ambush is human-only, and the loft stops ticking after the boss dies or drops | choir_loft.gd:50-52, :79, :85 | Bots cannot wake it; a death check cannot live in that loop as written |
| H5 | Class tests fail on a client for homage bosses and shield cells | 2.1, 2.2 | Any Part A rule written with `is_boss(z)` behaves differently for a client. Use the roster id |
| H6 | Farming | koloss.json (every 8 rounds); horse and Paul return after a fail-safe; shield cells regrow (account_manager.gd:635-638); an abandoned guardian can be fought again (bell_guardian.gd:200-206) | weapon XP from boss damage needs a cap per boss id per match, and `shield_cell` should give none |
| H7 | Practice | `no_progress_maps` = `test_range`, `test_gym` (progression.json:21-24); `practice` also covers Egg Mode, a feel preset and a Cheats lobby (profile_save.gd:1495-1497) | the tally must honour `ProfileSave._tracked()` on the receiving peer; the range can spawn three bosses at will |
| H8 | The host's profile is the only one a boss's unlocks reach | 3.5 | do not copy `grant_plan` for consumables; fixing it for the existing unlocks is a change to shipped behaviour (question 9.3) |
| H9 | `enemy_killed` weapon ids are not always guns | `none`, `debug`, `takedown`, perk and vehicle ids; `ProfileSave` keeps only `weapons.json` rows (profile_save.gd:1541-1552) | a gun's boss record must go through the same `base_weapon` filter |
| H10 | The airship is outside every list and every kill signal | 2.1, 2.4 | "kills by boss" misses it unless its encounter emits `boss_defeated` itself. That file is not flight code, but confirm against the vehicles note first |
| H11 | A dead data row: `ai_counters.slender` | 2.3 row 2 | bots give the Slender default counters (no `never_melee`). Not UPDATE 40's to fix, but the parity test will flag it |
| H12 | Rule 3 | order :51 | counters and XP from bosses still record under Classic Rules; a consumable **granted** by a boss is stock, not a match bonus, so it is granted too. Say so in the Classic Rules table |
| H13 | Performance | zombie.gd:3594-3601, :3814-3832 | no new listener on `enemy_damaged`; the roster check in `Zombie._die` is one dictionary read per death |
| H15 | Five homage subclasses override `take_damage` | paul.gd:1669 (returns early for a bottle hit and for a puppet), slender.gd:1006, account_manager.gd:716, bordwart.gd:492, testpilot.gd:640; each calls `super.take_damage` on some path (every path not verified) | a tally placed in `HomageBoss.take_damage` (:727) sees only the hits a subclass passes up, which is the wanted behaviour for bottles and immune phases, but each override must be read before 5.2 is trusted. The tally must also return early when `puppet` |
| H14 | The egg guard | _critic.md "Facts in hand" 6 | nothing here touches a quest file except the first map's own egg |

## 7. "You decide" inputs

| # | Call | Options | Recommendation |
|---|---|---|---|
| 7.1 | The single list | (a) `moments.json` `bosses` plus a reader; (b) a new `bosses/registry.json`; (c) a walk of `bosses/*.json` at run time | **(a)**: it is the only complete, every-peer, name-carrying list; (b) is a ninth list; (c) misses the Foreman and Screamer and needs a folder walk in an exported build |
| 7.2 | How a hit carries the weapon | (a) a static call in the four boss `take_damage` bodies; (b) widen `enemy_damaged` | **(a)**: no cost on horde hits and the damage is clamped by construction |
| 7.3 | Who gets "a boss kill" | (a) last hit only; (b) everyone alive in the match ("defeats"); (c) both counters | **(c)**: `kills` from `by_player`, `defeats` for the squad. Citations already pay everyone, and a new player in a squad "still matters" (order :49) |
| 7.4 | A world kill on the tagged church boss | (a) the item drops whoever or whatever killed it; (b) credited kills only, with a re-summon; (c) the tagged boss shrugs off Blackout as a homage boss does (25%) | **(c) plus (a)**: the fight cannot be skipped by a power-up or a consumable built on one, and no path soft-locks. It changes one tagged instance, not Foremen in general |
| 7.5 | Weapon XP from a boss | per point of damage; a flat award per boss faced; a capped share | **a capped share**: XP = cap x (your damage with that gun / the boss's max health), the cap per boss id per match in `progression.json` `weapon_levels`. It matches progression_levels.md:244 and cannot be farmed (H6) |
| 7.6 | Lesser bosses | count `screamer` and `shield_cell` as bosses or as enemy types | **enemy types**: the roster's `special` flag already says so; `shield_cell` gives no boss XP |
| 7.7 | Bell guardians in the service record | under `foreman` / `screamer`; or as three named rows | **three named rows** read from the `bell_stage` meta, if H2's read-only approach holds; otherwise merged, and logged |
| 7.8 | "Faced" for a gun's record | any hit; a minimum share; kills only | **a minimum share** (for example 10% of the boss's health with that gun), in data: a single stray bullet should not earn an engraving |

## 8. Tests and smokes

Covering this area now:

| Test or smoke | Pins |
|---|---|
| test_u25_shove.gd:115-133 | every enemy and every `bosses/*.json` id has a melee flag row; bosses are shove-immune |
| test_u27_takedown.gd:200-226 | likeness bosses never take a takedown; `CloseQuarters.is_boss(HorseBoss)` |
| test_u32_moments.gd:229-231 | no real name in a boss line |
| test_bot_u10.gd:230-235; test_brute_boss.gd:53, :174; test_bot_u10_eggs.gd:230 | `ai_counters` boss flags; `BotPerception.is_boss` |
| test_homage_cousins, test_paul, test_slender, test_kielholer, test_horse_boss, test_brute_boss, test_kranfuehrer, test_testpilot, test_account_manager, test_boss_rework_w2 / w3, test_boss_fx | each boss's data and rules (not read) |
| test_citations.gd | the `boss_killed` citations (not read) |
| smoke_choir.gd:57-76 | no attack below, one boss counted, it pursues into the nave, no duplicate |
| test_bot_bell.gd; smoke_guardian_online.gd | UPDATE 39's guardians (not read) |

New ones this area needs:

| Kind | What |
|---|---|
| unit, parity | roster ids == (`boss_id` of every block in `bosses/*.json` that a class sets, minus likeness.json and map03) + `foreman`, `screamer`, `shield_cell`; every `ai_counters` row with `boss: true` is in the roster (fails today on `slender`: fix the key or list the exception); every roster id has a melee flag row |
| unit, tally | a hit with a weapon id adds to (instance, pid, base weapon); overkill is clamped to health lost; Death's Door, `world`, pid 0, a bottle hit and a retreating boss add nothing; the cap per boss per match holds; `shield_cell` gives no XP |
| unit, notice | `boss_defeated` fires once per death with the id, the tag, the weapon and the killer; a Blackout death carries pid 0; a tagged Foreman and an untagged one are told apart |
| unit, counters | `boss_kills` and `boss_defeats` in the match record; nothing in a practice match; unchanged under Classic Rules |
| unit, refusal | every consumable effect row is run against one boss of each class and leaves its health and state as the rule says (order :90) |
| unit, church boss | the tagged Foreman drops the item once; an untagged Foreman killed in `KIRCHE` does not; a Blackout does not remove it (if 7.4 c) |
| smoke, two peers | extend `smoke_webrtc` or `smoke_guardian_online`: a client's hits on a boss reach the client as its own tally row, with the weapon; the host's row differs; both record the kill |
| smoke | extend `smoke_choir`: tag present, `boss_defeated` heard, the flag set, the loft's existing checks still pass |

## 9. Open questions for the lead

1. May UPDATE 40 add lines to `foreman.gd` and `screamer.gd` (5.2, 5.4)? Both were changed by UPDATE 39's bell work,
   which is merged, but they are the bell egg's seams.
2. Is the airship a "boss" for order :96? If yes, its encounter must emit the new notice (H10).
3. Should the existing boss unlocks (`card_carried_my_share`, `card_night_shift`, `card_the_game_is_over` and the
   rest) start reaching clients, or does that wait for another order (H8)?
4. Are bell guardians listed as three named bosses in the service record (7.7), given their data is UPDATE 39's?
5. Does the "boss kill" consumable grant go to the squad or to the killer (7.3 applied to order :88)?
6. Does the choir Foreman keep its human-only ambush once the egg can summon it, or does the egg's summon replace
   the ambush (H4; quests_egg.md D3)?
7. Not verified here: whether Requiem's steps run in the joined map as shipped (only the parameter shifting in
   front_valley.gd:227-243 was read); `NetMatch._apply_op`'s op table; whether any bot code special-cases the Slender.
