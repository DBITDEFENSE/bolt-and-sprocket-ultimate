# UPDATE 40 audit: what is counted today (match stats, after-action, scoreboard, playtime, records)

Read-only audit of checkout `.wt/u40-00` (branch `u40-00`, tip `cfb03e510`). Paths are relative to the checkout root.
"Host" below means `Net.is_authority()` (the host online, or the one machine in solo / with bots).

## 1. Files read (path, lines)

| Path | Lines | Read |
|---|---|---|
| docs/work_orders/UPDATE_40.md | 196 | whole |
| gravelight/autoload/game_state.gd | 341 | whole |
| gravelight/autoload/round_manager.gd | 532 | whole |
| gravelight/autoload/event_bus.gd (autoload `GLBus`) | 147 | whole |
| core/event_bus.gd (autoload `EventBus`, Bolt & Sprocket) | 34 | whole |
| gravelight/autoload/profile_save.gd | 2317 | whole |
| gravelight/ui/after_action.gd | 773 | whole |
| data/gravelight/after_action.json | 28 | whole |
| docs/u22/t305_after_action.md | 36 | whole |
| gravelight/ui/menu_stats.gd | 177 | whole |
| gravelight/net/coop_state.gd | 145 | whole |
| gravelight/autoload/economy.gd | 173 | 18-137 |
| gravelight/net/net_match.gd | 1840 | 1-120, 496-545, 900-1054, 1335-1480, 1667-1675; grep for the rest |
| gravelight/autoload/net.gd | 1622 | 831-880, 1565-1597; function / rpc outline for the rest |
| gravelight/net/squad_social.gd | 539 | 1-260 |
| gravelight/ui/coop_hud.gd | 696 | 268-342; grep for the rest |
| gravelight/maps/map_root.gd | 668 | 180-264, 555-668 |
| gravelight/world/match_moments.gd | 812 | 1-70, 752-812; function outline for the rest |
| data/gravelight/moments.json | 248 | 1-40 |
| data/gravelight/progression.json | 797 | top-level keys and values (scripted dump) |
| data/gravelight/medals.json | 186 | keys and the 15 medal ids |
| data/gravelight/net.json | 24 | whole |
| launcher/src/playtime.js | 21 | whole (plus grep of main.js, app.js, index.html) |
| docs/gravelight/MULTIPLAYER_PROGRESSION.md | not counted | 30-60, 100-130, grep "record" |
| gravelight/enemies/zombie.gd | not counted | 3551-3566, 3585-3600, 3773-3832 |
| gravelight/player/player.gd | not counted | 3520-3550, 3576-3588 |
| gravelight/world/jet/jet_flight.gd | not counted | 1250-1335, 1628-1648 |
| gravelight/weapons/weapon_holder.gd | not counted | 952-964, 990-1008 |
| gravelight/world/campaign.gd | not counted | 236-250, 408-424 |
| tests: test_web_profile.gd (1-60), test_u28_profile_guard.gd (1-30), test_u11_egg_guard.gd (1-27) | | headers |

Not read (other readers' areas): medal_judge.gd, progress_math.gd, challenge_board.gd, custom_cards.gd, player_card.gd, player_identity.gd (grep only), friends / lobby services, store.

## 2. What exists today

### 2.1 Three separate per-match counters (all fed by the same `GLBus` signals)

| Counter | Where | Keys | Scope | Who counts |
|---|---|---|---|---|
| `GameState.stats` | game_state.gd:28, reset at :79-80 | `kills, headshots, melee_kills, scrip_earned, doors, downs, boards, round, marke_kills`; later also `evacuated`, `extraction` (extraction.gd:126-127, evac_bomber.gd:355) | whole squad, bots included | every peer (signals are relayed); `round` only on the host (round_manager.gd:273, :479) |
| `GameState.player_stats` | game_state.gd:30-31, `_pbump` :292-300 | per pid: `kills, headshots, marke_kills, scrip, downs, revives, doors, boards` | per player and per bot; pid <= 0 dropped (:293) | every peer; the host's copy is shipped at game over (map_root.gd:588) |
| `SquadSocial.stats` | squad_social.gd:31, :165-197 | per pid: `kills, heads, downs, revives, medals` | per player | every peer; the host's copy overwrites a client's in the 5 Hz state (`"ss"`, net_match.gd:1030, :1474; squad_social.gd:238-260) |
| `ProfileSave.cur_match` | profile_save.gd:1498-1510 | `map, character, xp, kills, headshots, revives, weapon_kills{}, weapon_xp{}, weapon_ch{}, medals[], challenges[], unlocks[], squad_start[], round_from, round_hi, unpaid, downed, purchased, jumped, perks, doors` | the local player only (`by_player != local_id()` returns, :1535) | each peer for itself |

`GameState._bump` / `_pbump` only count while `phase == PLAYING` (game_state.gd:287, :293). `melee_kills` excludes Jakub's `coal_shovel` (:309).

### 2.2 The profile (`user://gravelight_profile.json`, `CURRENT_VERSION = 6`, profile_save.gd:7-8)

| Key | Example | Written by | Meaning |
|---|---|---|---|
| `playtime_seconds` | `5.25` (float) | `_advance_playtime` :136-145 | total seconds in tracked matches (see 2.5) |
| `stats` | `{"matches":0,"kills":0,"headshots":0,"downs":0,"revives":0,"eggs":0,"scrip":0,"rounds":0,"boards":0,"doors":0}` (:215-217) | `finish_match` :1755-1764; `eggs` at :1715 | career totals |
| `best_round` | `{"map00_crossroads": 17}` | :1740-1742 | one number per map, no solo / squad split |
| `weapon_kills` | `{"kar98k": 412}` (base id, `_up` stripped :808) | :1765-1767 | kills per gun / melee weapon |
| `weapon_xp`, `weapon_challenges` | `{"kar98k": 950}`, `{"kar98k": {"headshots": 40, "crawlers": 3, "upgraded": 12, "set_piece": 5}}` | `_commit_weapons` :1831-1847 | Weapon Level XP, challenge-camo counters |
| `medals` | `{"medal_clutch_revive": 2}` | `award_medal` :2185-2186 | count per medal id (15 ids in medals.json) |
| `eggs_done`, `egg_rewards` | `{"map01_requiem": true}` | :1702-1705, :1712-1714 | a bool per quest id, no count, no time |
| `challenges_done`, `challenge_career`, `challenge_board` | lists / progress maps | :1197, :1184-1187, `_board_event` :1264 | challenge completion, no "total earned" number |
| `map_mastery` | `{"map00_crossroads": {"exfil": false, "egg": true, "set_pieces": ["cousins"]}}` | :2031-2068 | map medals |
| `dossiers` | `{"dutch": 12000}` | :1779 | XP per survivor (not time) |
| `xp, xp_lifetime, rank, prestige, veteran_xp` | ints | `_apply_xp` :696-719 | rank |
| `records_opt_in` | `false` | default only (:203) | the one leftover of UPDATE 22 section 10 |
| `perk_mastery` | `{"ironhide_stout": 14}` | perk_manager.gd:692-698 | perk mastery points |
| `citations` | `{id: true}` | citations.gd:82 | achievements |
| `hints_seen.jet_flights` | `2` | jet_flight.gd:1639-1646 | a how-to counter that stops at `jet.json howto_flights`; not a stat |

`ProfileSave.last_summary` (:1807-1823, memory only, never saved): `xp, base_xp, squad_bonus_pct, squad_bonus_xp, same_squad, squad_others, rank_before, rank_after, progress_before, progress_after, rank_ups, prestige, veteran_before, veteran_after, character, dossier_before, dossier_after, challenges, unlocks, medals, weapon_levels, camos, map_medals, cosmetics, tokens, deployment, challenge_progress, squad_orders, coupons`. It holds no kills, time, map or round.

Helpers that exist: `best_round(map)` :605, `weapon_kills(w)` :812, `favorite_weapon()` :1007 (highest `weapon_kills`), `weapon_level(w)` :876, `match_round()` :1471, `squad_now()` :1861, `mark_practice()` :1446, `mark_unpaid()` :1455.

Save machinery: migrations one step per version (`migrate` :221-240, `_migrate_to_2..6`), atomic temp-file rename (:557-577), 3 rolling backups (:358-367), export / import with `shape_error` type checks (:458-480), headless guard (:71-72, :558-561).

### 2.3 After-Action Report (`AfterAction`, after_action.gd; data after_action.json)

- Built by `MapRoot.show_game_over` (map_root.gd:610-612) for every end, solo included. `GameOverScreen` (ui/game_over.gd, 256 lines) is unused (t305 doc :36).
- Per human column: card, name, `STAT_ROWS` = Kills, Headshots, Downs, Revives, Scrip (:29-30), medals, XP bar, up to `column_lines_max` 4 lines (:558). Bots: one summed line (:600-611).
- Awards from data (5 rows: mvp, medic, sharpshooter, quartermaster, survivor), humans only, none solo (`awards` :249-278).
- Title line: map name, round, `m:ss` (:370-372). "Best moments" strip from `MatchMoments.last_record` (:634-671).
- Pure, tested statics: `trim_summary` :116, `trim_set` :201, `player_row` :220 (hard-coded 8 keys :227), `awards` :249, `fill_plan` :283, `fill_at` :298.
- Caps (after_action.json:3-15): `int_max 100000000, rank_max 200, level_max 1000, list_max 12, unlock_max 12, medal_max 12, order_max 8, weapon_levels_max 6, text_max 90, id_max 48`, `summary_max_bytes 8192`.

### 2.4 Scoreboard

`CoopHud.board_rows(session, bot_squad, social)` (coop_hud.gd:279-314): per row `scrip, kills, heads, downs, revives, medals, ping, host`. Numbers from `SquadSocial.numbers(pid)` (squad_social.gd:201); fallback `BotSquad.kills` (bot_squad.gd:26) or `GameState.stats.kills`. Plain solo has a one-row board (map_root.gd:220).

### 2.5 Playtime (commit 79828d553, 2026-12-17)

- `_process` counts only when `phase == PLAYING and not practice and _tracked() and path != HEADLESS_PATH and current_scene is MapRoot and no "ArrivalFade" node` (profile_save.gd:148-152). Monotonic `Time.get_ticks_msec()`; pause resets the tick (:120-122); saved every `playtime_checkpoint_seconds` = 120 (progression.json:20; :144-145) and on exit (:125-127). `migrate` clamps it (:239, `play_seconds` :130).
- Launcher: `launcher/src/playtime.js:11-19` reads only `playtime_seconds` from the profile file; `main.js:204` (`getPlaytime`), `renderer/app.js:444-452`, `renderer/index.html:212-214` ("Hours played"). No other summary is shown.

### 2.6 Moments (`MatchMoments`, UPDATE 32)

Per match, local only, nothing on the wire. Writes `user://moments/<match id>/match.json` only when at least one still was kept (match_moments.gd:767-769): `{v, match_id, map_id, map_name, setting, date, round, seconds, squad[], moments[{file, kind, round, seconds, score, line}], film{...}}` (:788-812). Keeps the newest `keep_matches` 20 (moments.json:7). Headless / non-real profile writes under `user://_qa_moments/` (:14-16, :79-80). It is not a match history: no stats, and no record at all for a match without a kept still.

### 2.7 Records / leaderboards

Nothing was built. `docs/gravelight/MULTIPLAYER_PROGRESSION.md:47` planned `supabase/migrations/0002_records.sql` and `records_service.gd`; neither file exists (`supabase/migrations/` holds 0001, 0003, 0004, 0005). `docs/NOT_DONE.md:27`: "online records skipped". The only trace is profile key `records_opt_in: false` (profile_save.gd:203; asserted in test_profile_v4.gd:43).

### 2.8 `GLBus` signals relevant to A5 (gravelight/autoload/event_bus.gd)

R = in `NetMatch.RELAY` (net_match.gd:44-53), so the host's emit is re-emitted on every client (`on_event` :1370-1379).

| Signal (line) | Args | R | Emitted at |
|---|---|---|---|
| match_started (6) | map_id | no | map_root.gd:226, every peer |
| round_started (7) / round_ended (8) | round, is_special / round | R | round_manager.gd:274 / :449 |
| game_over (10) | stats | no | map_root.gd:608, every peer (host stats via `_rpc_game_over`) |
| enemy_damaged (14) | enemy_id, limb, amount, by_player | no | zombie.gd:3595, foreman.gd:592, homage_boss.gd:739 (host) |
| enemy_killed (15) | enemy_id, limb, weapon_id, by_player | R | zombie.gd:3825, foreman.gd:681, homage_boss.gd:835 |
| enemy_killed_at (16) | enemy_id, position, by_player | R | zombie.gd:3828 |
| enemy_hit_feedback (17) | by_player, killed, headshot | no | weapon_holder.gd:1006 and other weapons, shooter's machine |
| marke_kill (22) | by_player, enemy_id | no | zombie.gd:552 |
| boss_spawned (24) | enemy_id | R | zombie_director.gd:869-944, quest_manager.gd:778, encounters |
| player_damaged (30) | player, amount | no | player.gd:3547, the owner's machine |
| player_downed (31) | player | R | player.gd:3584 (host / solo), net_match.gd:668 (host, for a client) |
| player_revived (32) | player, by_player | R | player.gd:3650, net_match.gd:910 |
| self_revive (33) | player, uses_left | R | perk_manager.gd:336, :346 |
| scrip_changed (38) | player, total, delta | R | economy.gd:29, :65, :77, :87, :99, :129 |
| purchase_made (42) | player, item_id, cost | R | economy.gd:130 |
| door_opened (44) | door_id, by_player | R | door.gd:143 |
| board_repaired (46) | window_id, by_player | R | barricade.gd:141 |
| ammo_bought (47) | player, weapon_id | R | wall_buy.gd:151, :160, ammo_box.gd:141 |
| weapon_acquired (50) | player, weapon_id, source (`wall, crate, crucible, pilot, workbench, teammate, pickup, deep_bell`) | R | wall_buy.gd:155, mystery_crate.gd:719, crucible.gd:516, ... |
| perk_bought (51) | player, perk_id | R | perk_manager.gd:281 (also dev `grant_all` :294) |
| crate_opened (57) | player | R | mystery_crate.gd:598 |
| crate_result (58) | player, weapon_id, quality (`good, bad, wonder`) | R | mystery_crate.gd:699 |
| weapon_upgraded (61) | player, weapon_id | R | crucible.gd:515 (the player who takes the gun) |
| crucible_started (63) | player, weapon_id | no | crucible.gd:452 (the player who fed it) |
| crucible_ready (64) / crucible_expired (65) | weapon_id | no | crucible.gd:484 |
| powerup_collected (69) | powerup_id, by_player | R | powerup_manager.gd:406 |
| trap_activated (76) | trap_id, by_player | R | trap_lever.gd:81, wind_tunnel.gd:189 |
| quest_step_completed (78) | quest_id, step_id | R | quest_manager.gd:852 (no player) |
| quest_completed (79) | quest_id | R | quest_manager.gd:856 |
| quest_step_failed (80) | quest_id, step_id, reason | R | quest_manager.gd:381, :531 |
| item_picked_up (81) / buildable_completed (82) | id, by_player | R | quest_manager.gd:313, workbench.gd:129 |
| weapon_fired (91) | player, weapon_id, upgraded, origin, direction | no | weapon_holder.gd:961, wonder weapons, bot_aim.gd:742 (one per trigger pull) |
| takedown_* (142-147) | player_id, ... | no (each machine that shows it) | T-361 |

Not on the bus: bleed-out (death) (`CoopState.tick` returns the pids, coop_state.gd:87-100; `NetMatch._bleed_out` net_match.gd:914), vehicle enter / leave, flight start, landing, crash (`JetFlight.ended(landed)` is a node signal, jet_flight.gd:32, :1329; `_crash` :1254; `_land_end` :1274), consumables (no system), medals (`ProfileSave.medal_awarded(pid, medal_id)`, profile_save.gd:51).
`core/event_bus.gd` is the Bolt & Sprocket bus (`enemy_killed(enemy: Node, by_weapon)`, `weapon_leveled` ...); no gravelight stat code uses it.

## 3. How it is wired

1. **Match start**: `MapRoot` calls `GameState.reset_match` (stats zeroed, game_state.gd:79-82), then emits `GLBus.match_started` (map_root.gd:226) -> `ProfileSave._on_match_started` (:1489): commits a still-open match, sets `practice` (:1497: `no_progress_maps`, EggMode, `GLFeel.deviates()`, a Cheats lobby), builds `cur_match`, starts the host-only `MedalJudge` (:2199-2200).
2. **During the match**: gameplay emits on the host. `NetMatch._connect_relays` (host only, :118-119, :953-969) forwards every `RELAY` signal with `Net._rpc_event` (reliable); the client re-emits it on its own `GLBus` (:1370-1379). So `GameState`, `SquadSocial`, `ProfileSave`, `MatchMoments` run the same handlers on every peer.
3. **Kills are host-decided**: a client's hit goes `Net._rpc_hit` -> `NetMatch.on_hit` (:503-527): `validate_hit` (:531; shooter offset 4 m, range 240 m, ray slack 2.5 m, net.json:15-20), damage clamped to `max_damage_per_hit` 200000 (:511), then the host's zombie takes it and emits `enemy_killed`.
4. **Health is owner-decided** (D-065): the host forwards a hit to the owning client (player.gd:3526), the owner applies it and emits `player_damaged` locally (:3547); a client reports its own down (`report_downed`, :3580-3582), the host then emits `player_downed` (net_match.gd:668).
5. **Rounds**: only the host advances (round_manager.gd:218); a client mirrors `RoundManager.current_round` from the state (net_match.gd:1396-1404) and uses `cur_match.round_hi` (profile_save.gd:1471-1478).
6. **Game over**: host `MapRoot._game_over` (map_root.gd:582-592) copies `GameState.stats`, adds `players` = `player_stats` and `squad_orders`, sends `Net._rpc_game_over(stats, elapsed)` (net.gd:1567-1570) and calls `show_game_over` on itself; each peer emits `GLBus.game_over(stats)` (:608) -> `ProfileSave.finish_match` (:1722-1826) -> builds `AfterAction`.
7. **finish_match** commits to the local profile from the local counters, not from the host's `stats` argument (`_on_game_over(_stats)` ignores it, :1722). `kills, headshots, revives, weapon_kills` come from `cur_match` (own); `downs, scrip, boards, doors` come from `GameState.stats` (the whole squad's totals, :1759-1764); `rounds += match_round()` (:1762).
8. **Summaries**: each peer sends `ProfileSave.last_summary` through `trim_summary` to the host (`Net.send_summary` net.gd:843; `_rpc_summary` :855-866 checks host, in match, roster human, 8192 bytes), the host shares the set (`_rpc_summaries` :870-879, trimmed again). The report "trusts each peer's numbers" (after_action.gd:8-13).
9. **Quit / restart without game over**: `_process` commits when `phase == MENU` (:153-155); a new `match_started` commits the old match (:1491-1492).
10. **Seams**: `ProfileSave.path` (tests point it elsewhere), `clock_override`, `today_override`, `live_banner`; `HEADLESS_PATH` for every headless run; pure statics on `AfterAction`, `SquadSocial`, `RoundManager`; `MatchMoments.setup(null, root)` with `fake_now` / `capture_override`; `AfterAction.shown_summaries` and `column_count()` for smokes; `CoopHud.force_board`.

## 4. The work order against what exists

### 4.1 One row per stat in A5

| Stat | Tracked today? | Where | Signal / function that can feed it | Missing |
|---|---|---|---|---|
| Time played, total | yes | profile `playtime_seconds`, profile_save.gd:136-152 | `_advance_playtime` | nothing (launcher reads it) |
| Time per map | no | - | same tick + `cur_match.map` (:1500) | a per-map bucket in the tick |
| Time per character | no (`dossiers` is XP, :1779) | - | same tick + `cur_match.character` (:1500) | bucket |
| Time per mode | no | - | same tick + `GameState.is_solo()` (game_state.gd:85), `bot_ids`, `Campaign.active`, `world_links` (:24), `classic_rules` | a mode key (see 7.6) and bucket |
| Kills, total | yes, own kills | `stats.kills`, :1757 | `enemy_killed` | - |
| Kills by weapon | yes, guns + melee only | `weapon_kills`, :1548-1550, :1765-1767 | `enemy_killed` arg 3 | ids outside `weapons.json` `weapons` / `melee` are dropped (grenades, `jet_cannon`, `""`) |
| Kills by enemy type | no | - | `enemy_killed` arg 1 (15 ids in enemies.json plus boss ids) | counter |
| Kills by boss | no | - | `enemy_killed` with a boss id (foreman.gd:681, homage_boss.gd:835); `boss_spawned`; `MatchMoments._boss_kill` already classifies (match_moments.gd:423) | a boss id list in data, counter |
| Headshots | yes, own | `stats.headshots` :1758; per weapon `weapon_challenges.<w>.headshots` :1575 | `enemy_killed` limb `head` | - |
| Melee kills | match only, squad-wide | `GameState.stats.melee_kills` game_state.gd:309-310 | `Cutthroat.is_melee(weapon_id)` | per player, and into the profile |
| Explosive kills | no | - | `kind` is known in `Zombie._die` (zombie.gd:3773) but is not an `enemy_killed` argument | carry `kind` (see 5.4) |
| Vehicle kills | no | - | `enemy_killed` weapon id: `jet_cannon` (jet_gunnery.gd:333), `jet_bomb` (jet_flight.gd:1761), `jet_crash` (:1258), `sherman_75 / sherman_mg / sherman_tracks` (sherman_tank.gd:778, :818, :1522, :1544), `m1919` bomber guns (front_bomber_guns.gd:103), Krad ram `""` kind `ram` (motorcycle.gd:754) | a weapon-id -> vehicle map in data; Sherman kills carry `by_player 0` |
| Accuracy | no | - | `weapon_fired` (shooter's machine, per trigger pull), `enemy_hit_feedback` (shooter's machine); host sees a client's `_rpc_fire` (net.gd:1411) and `on_hit` | shots and hits counters, a definition (7.10) |
| Damage dealt | no | - | `enemy_damaged` (host only, not relayed; amount includes overkill, zombie.gd:3591-3595) | host counter, clamp to hp lost |
| Damage taken | no | - | `player_damaged` (owner's machine only); host knows the amount it forwards (player.gd:3526) | counter; authority choice |
| Downs | yes, but the squad's total | `stats.downs` :1759 from `GameState.stats.downs` | per player exists: `player_stats[pid].downs` | commit own row instead |
| Revives | yes, own (as reviver) | `stats.revives` :1760, :1675-1677 | `player_revived` | - |
| Deaths | no | - | `CoopState.tick` (coop_state.gd:87), `NetMatch._bleed_out` (net_match.gd:914); solo game over | a signal or direct call, counter |
| Highest round per map | yes, one number | `best_round[map]` :1740-1742 | `match_round()` | solo / squad split |
| Rounds played | yes | `stats.rounds += r` :1762 | - | over-counts in a campaign (6.6) |
| Matches played | yes | `stats.matches` :1756 | - | per map / per mode if wanted |
| Scrip earned | yes, but the squad's total | `stats.scrip` :1761 from `GameState.stats.scrip_earned` | per player: `player_stats[pid].scrip` (game_state.gd:319-322) | commit own row; `grant_raw` refunds count as earned (economy.gd:83-87) |
| Scrip spent | no | - | `purchase_made(player, item_id, cost)` | counter |
| Doors opened | yes, but the squad's total | `stats.doors` :1764 | `player_stats[pid].doors` | commit own row |
| Perks bought | no (`cur_match.perks` is a bool, :1693) | - | `perk_bought(player, perk_id)` | counter, per perk id |
| Crate pulls | no | - | `crate_opened(player)`, `crate_result(player, weapon, quality)` | counter |
| Crucible uses | no (`weapon_ch.upgraded` counts kills) | - | `weapon_upgraded` (relayed) or `crucible_started` (not relayed) | counter |
| Egg steps | no (500 XP each to every peer, :1665-1667) | - | `quest_step_completed(quest, step)` | counter per quest; no player in the signal |
| Egg completions | partly | `eggs_done{quest: true}` :1702-1705; `stats.eggs` counts only `progression.json main_eggs` (one entry, `map01_requiem`) :1708-1715 | `quest_completed(quest)` | a count per quest |
| Egg best times | no | - | `GameState.elapsed_seconds()` (game_state.gd:277) at `quest_completed` | a time per quest, rules for practice / round jumps |
| Vehicle time in each | no | - | none on the bus | enter / leave hooks per vehicle |
| Vehicle kills from each | no | - | weapon ids above | as "Vehicle kills" |
| Flights | no (`hints_seen.jet_flights` stops at the how-to count) | - | no flight-start signal | a hook at flight start |
| Landings | no | - | `JetFlight.ended(true)` (jet_flight.gd:1329), `_land_end` :1274 | counter |
| Crashes | no | - | `JetFlight._crash` :1254 (`crashed = true`) | counter |
| Consumables used | no (A4 does not exist yet) | - | - | A4 must emit one signal |
| Challenges earned | partly | `challenges_done`, `challenge_board.*.done`, `last_summary.challenges` | `_complete_challenge` :1193, `_complete_row` :1284 | a running total |
| Medals earned | yes | `medals{id: count}` :2185-2186 | `ProfileSave.medal_awarded` | - |

### 4.2 The other A5 clauses

| Clause | Exists? | Evidence | What must be added |
|---|---|---|---|
| Profile screen with a service record | partly | `MenuStats` (menu_stats.gd:23-75): rank, 10 career numbers, best round for 2 maps only (:48-51), favourite weapon (:52-54), citations, weapon table, medals, map mastery | the new stats, all maps, best runs, the card |
| Favourite weapon | yes | `ProfileSave.favorite_weapon()` :1007 | - |
| Best runs | no | only `best_round` | from match history |
| Calling card from the custom cards | exists elsewhere | `PlayerCard.for_pid` used at after_action.gd:457 | not verified (another reader's area) |
| Match history, last 50, full report each | no | `last_summary` is memory only; `MatchMoments` keeps 20 and only matches with a still | a saved ring of 50 reports |
| Richer end-of-match screen | base exists | `AfterAction` 5 stat rows (:29-30) | more rows; raise `player_row` keys (:227) and caps |
| Leaderboards per map, friends / global, solo / squad | no | 2.7 | tables, RLS, a service, a screen |
| Launcher: hours and a short summary | hours yes | launcher/src/playtime.js:11-19 | summary fields over the same IPC |
| Recorded by the host, not trusted from a client | partly | kills, Scrip, doors, perks, revives are host-decided and relayed; each peer then writes its own profile from its own counters and sends an unverified summary (after_action.gd:8-13) | commit from the host's ledger; decide for damage taken / shots (owner-side today) |
| Basic sanity limits | partly | `trim_summary` clamps (after_action.gd:116-197), `squad_apply` clamp 0..1000000 (profile_save.gd:1355), `validate_hit` (net_match.gd:531), `play_seconds` (:130) | limits on the stat ledger itself |

## 5. Extension points

1. **The per-player ledger**: `GameState.player_stats` is already the host-counted, per-pid, shipped-at-game-over structure (game_state.gd:30, map_root.gd:588). Add keys there (or a pure `StatLedger` class owned by `GameState`, in the style of `MedalJudge` / `ChallengeBoard`: static rules, unit-tested). Three lists must grow together: `PLAYER_STAT_KEYS` (game_state.gd:31), `AfterAction.player_row` (:227), `SquadSocial.apply_net` (:258).
2. **Commit**: `ProfileSave.finish_match` stat block (:1755-1767) is the one place totals reach the profile; `cur_match` (:1498-1510) is where own-player counters wait.
3. **Profile v7**: add `_migrate_to_7` after :238, append-only like `_migrate_to_4` (:278-288); defaults go into `new_profile()` (:160-178) so `shape_error` (:458) type-checks an import. Keep the flat `stats` keys as they are: `PlayerIdentity` showcase slots read `stats.<key>` (player_identity.gd:121-136) and `MenuStats.STAT_NAMES` (:7-9).
4. **Kill kind** (explosive / melee / ram): follow the existing side channel `ProfileSave.last_kill_crawler` (set at zombie.gd:3824, read once at profile_save.gd:1530-1531), or add a new 5-argument signal plus a `_relay5`. Do not add a 5th argument to `enemy_killed`: `_connect_relays` indexes `[_relay0.._relay4]` by argument count (net_match.gd:954, :959-960).
5. **New relayed events**: add the signal to `GLBus`, add its name to `RELAY` (net_match.gd:44-53); at most 4 arguments, plain values (event_bus.gd:3).
6. **Deaths**: `NetMatch._bleed_out` (net_match.gd:914) and the solo branch of `MapRoot._on_player_downed` (map_root.gd:567-571).
7. **Time buckets**: inside `_advance_playtime` (:136-145), which already has the guarded delta.
8. **Sanity caps**: a data file next to `after_action.json` `caps`; reuse `AfterAction._int` / `_frac` (:75-90), which already reject NaN and clamp.
9. **Match history**: build the report from the host's `stats` dictionary passed to `show_game_over` (map_root.gd:596) plus `last_summary`; `MatchMoments.record()` (:788) shows the shape and the QA-root rule to copy.
10. **Screens**: `MenuStats.build` (:23) and `AfterAction._build_column` (:448) / `_build_extras` (:580).
11. **Launcher**: `playtime.js load()` (:11-19) returns one number; return an object with the same validation style.
12. **Vehicles** (A7 comes last): count from outside the flight code by connecting to `JetFlight.ended` and by mapping kill weapon ids; a flight-start hook has no outside seam today.

## 6. Hazards

1. **Branch state.** In this repo `master` is `f2ad7d82f` "Merge One Front and Ethan's Crossroads playtest fixes into master" (2026-12-17 21:44) and this checkout's tip `cfb03e510` is its ancestor, 7 commits behind (`git log HEAD..master`). The brief says UPDATE 39 is not merged; the refs say a One Front merge reached `master`. In my area only `gravelight/autoload/net.gd` differs (an ENet timeout drain near :685). The lead should re-check section 0's branch rule before cutting section branches.
2. **UPDATE 39 files.** Vehicle stats (time in each, flights, landings, crashes) need hooks in the vehicles' flight code (`gravelight/world/jet/*`, `sherman_tank.gd`, `front_bomber*.gd`). Only `JetFlight.ended` can be used without editing those files. Leave these rows for the A7 phase. Egg steps and best times need no edit to the bell egg, the joined map or `perk_layout.json`: `quest_step_completed` / `quest_completed` are enough.
3. **Egg guard.** `test_u11_egg_guard.gd` digests the quest JSON files only (:1-27). Listening to quest signals is safe; adding a "timer" or "stat" field to a quest file is not.
4. **The real profile.** Headless runs are moved to `user://_headless_profile.json` (profile_save.gd:71-72, :558-561); windowed tools are not. Any new file (match history, a leaderboard queue) needs the same rule; derive its path from `ProfileSave.path`, as `MatchMoments.default_root` does (:79-80). Playtime is deliberately not counted on the headless path (:150), so a headless smoke cannot see time buckets move without a seam (smoke_playtime.gd drives it; not read in full).
5. **Relay argument count.** A relayed signal with 5 arguments indexes past `fns` (net_match.gd:954-960).
6. **Existing numbers are already inconsistent.** (a) `stats.downs, scrip, boards, doors` are the squad's totals while `kills, headshots, revives` are the player's own (:1757-1764). (b) In a campaign `GameState.stats` is carried to the next map (campaign.gd:244, :416-419) and `finish_match` runs per map, so the carried `downs / scrip_earned / boards / doors` are added again, and `rounds += r` adds the cumulative round each map (:1762). Read from the code; not reproduced by a run. Old totals cannot be repaired; new keys should be clean.
7. **Sherman, air-raid and hostile-armour kills carry `by_player 0`** (sherman_tank.gd:778, :818, :1522, :1544; air_raid.gd:400; front_armour.gd:414): they raise `GameState.stats.kills` but no player row (game_state.gd:293), and no profile.
8. **`m1919` is both the bomber gun's kill id and a real `weapons.json` weapon** (front_bomber_guns.gd:103): bomber kills count as M1919 weapon kills and weapon XP today.
9. **Client rejoin.** A rejoining client missed the relayed events; `SquadSocial` is repaired by the host's state (`"ss"`), `GameState.player_stats` on the client is not, and `cur_match` restarts. Another reason to commit from the host's ledger.
10. **Owner-side facts.** Damage taken and shots fired exist only on the owning machine today; taking them from the client breaks "not trusted from a client", counting them on the host means the host's view (pre-perk-filter damage, `_rpc_fire` shots).
11. **Performance.** `enemy_damaged` fires per hit (per pellet, per flame tick) and `weapon_fired` per shot; the damage path is profiled (`BotProf`, zombie.gd:3594-3597). Handlers must be one dictionary add, no allocation per event, no save. `ProfileSave` already has about 30 bus connections (:85-117).
12. **Save size and writes.** The profile is written indented, with a full copy into `.bak1` each save (:358-367, :567), every 120 s of play. Nested per-weapon / per-enemy maps are fine; 50 full match reports inside the profile would be copied 4 times and re-read by the launcher on every change.
13. **Web build.** How `user://` persists in the browser build was not verified (test_web_profile.gd covers graphics only). Backup rotation uses `DirAccess.rename_absolute / copy_absolute` (:361-367); behaviour on web not verified.
14. **Summary caps.** A richer report through `trim_summary` is cut by `weapon_levels_max 6`, `list_max 12`, `summary_max_bytes 8192` (after_action.json:3-15) unless the data is raised with it.
15. **Practice gate.** `GLFeel.deviates()` makes a match practice with no stats (:1497). If any Part A bonus is delivered through a `GLFeel` overlay, every such match would stop recording. `deviates()` itself not read.
16. **Classic Rules.** Stats and XP already record under Classic (the practice test at :1497 does not include it), so rule 3's second half holds today. There is no single gate for "Part A bonuses off": existing checks are `GameState.traits_enabled()` (game_state.gd:200) and `Muster.classic_rules()` (muster.gd:333). Online, the host's lobby value overwrites the client's setting for the match (net.gd:1245-1248).
17. **JSON numbers.** A loaded profile's numbers are floats; every read uses `int()`. New clamps must accept floats and reject NaN / inf (as `AfterAction._int` does).
18. **Dev paths.** `perk_bought` also fires from the console's `grant_all` (perk_manager.gd:294); `debug_set_round` itself marks the match unpaid, not practice (round_manager.gd:520; its comment says the console's `round` command also marks practice): a tool's or launcher's round jump still writes `best_round` and stats.
19. **Bots** have rows in `player_stats`; awards and columns already filter to humans (after_action.gd:249, :318-327). A leaderboard row must do the same.

## 7. "You decide" inputs

| # | Call | Options | Recommendation and one reason |
|---|---|---|---|
| 1 | Where the detailed ledger lives | (a) more keys in `GameState.player_stats`; (b) a new pure `StatLedger` owned by `GameState`; (c) inside `ProfileSave.cur_match` | (b): `player_stats` is already replicated and shipped at game over, and a pure class can be unit-tested without a map |
| 2 | Which numbers the profile commits | (a) local counters (today); (b) the host's final row for my pid from `_rpc_game_over`, local counters only as the fallback when no game over arrives | (b): one source, closes the rejoin gap, and is what "recorded by the host" asks |
| 3 | Downs / Scrip / doors / boards: own or squad | keep squad totals; switch to own; keep both | own numbers in new keys, old `stats.*` left as they are: the service record is "per player" |
| 4 | Where match history is stored | in the profile; a separate `user://` file next to it | separate file, versioned, ring of 50: the profile is rewritten and copied to a backup every 120 s |
| 5 | Leaderboard trust (there is no dedicated server; the host is a player) | (a) each player submits their own row, sanity-checked on the server; (b) the host submits for the squad; (c) both and the server compares | (a): section 10 requires that one player cannot write another player's stats |
| 6 | Mode keys for "time per mode" | solo / squad; solo / solo+bots / squad / campaign / One Front; plus a Classic flag | `solo, bots, squad` and a separate `classic` bucket: the code can tell these apart today |
| 7 | What "solo" means for best round | one human with no bots; one human (bots allowed) | one human, bots allowed: the Squad Bonus already counts humans only (`squad_now`, :1861-1864) |
| 8 | Sanity limits | hard-coded; a data file | data: kills per minute, headshots <= kills, hits <= shots, round and time ceilings, per-match Scrip ceiling; a breach drops the match from leaderboards but still saves locally |
| 9 | What a "death" is | bleed-out only; bleed-out plus the match-ending down | both, counted once each: solo has no bleed-out |
| 10 | Accuracy | pellets; trigger pulls that hit at least one enemy / trigger pulls, bullets only | trigger pulls: `weapon_fired` is already one per pull and shotguns stay comparable |
| 11 | Egg best time clock | from match start (`elapsed_seconds`); from the first step | match start to `quest_completed`, not in practice and not after a round jump (`cur_match.unpaid`): one existing clock |
| 12 | Profile shape | grow `stats`; add one new block | a new top-level block for nested numbers, flat `stats` untouched: identity showcase and the menu read `stats.<key>` |
| 13 | Old inflated totals (6.6) | leave; reset; estimate | leave and say so in the morning report: there is no data to repair them from |

## 8. Tests and smokes

Covering this area now (unit, `gravelight/tests/unit/`): `test_after_action` (11 tests: trim, awards, fill), `test_playtime` (2), `test_profile` (2), `test_profile_v4` (6, real v3 fixture), `test_profile_backup`, `test_u28_profile_guard`, `test_progression` (12), `test_progression_u22`, `test_medal_judge`, `test_squad_social` (34), `test_squad_panel`, `test_coop` (23), `test_economy`, `test_u30_store_pay`, `test_u32_moments` (16), `test_player_identity`. Launcher: `launcher/tests/playtime.js`, `launcher/tests/ui.js`.
Smokes (`gravelight/tools_src/`): `smoke_playtime`, `smoke_webrtc` (`after_action_report_host_both_summaries` :443-446, `after_action_report_client_both_summaries` :771, scoreboard row :1087), `smoke_coop`, `smoke_campaign`, `smoke_menus`, `smoke_menus_pad`.
No test asserts a `GameState.player_stats` value end to end, and none covers the campaign carry in 6.6 (grep of the test names; test bodies not read).

New ones the order needs here (section 10: "stats written and read back", "a save migrated from the old version", "a two-peer smoke where both players' progress is recorded"):

| Kind | What |
|---|---|
| unit | the ledger's pure rules: every A5 key from a scripted event list, bots and pid 0 handled |
| unit | sanity limits: each cap rejects an impossible value, NaN, a negative, a float |
| unit | v6 -> v7 migration with a v6 fixture: every v6 value intact, new block present, runs twice safely, `shape_error` clean |
| unit | time buckets: map / character / mode sums equal `playtime_seconds` |
| unit | solo and squad best round are written separately; practice and no-progress maps write nothing |
| unit | match history: ring of 50, oldest dropped, a damaged file starts empty, headless path guard |
| unit | campaign: two maps in a row do not double count |
| unit | `AfterAction.player_row` and `trim_summary` with the new keys and caps |
| smoke | solo match on the first map: kill, buy, open a door, pull the crate, go down; quit; reload the profile; every number read back |
| smoke | two-peer (extend `smoke_webrtc`): both profiles hold their own numbers and they match the host's ledger rows |
| smoke | Service Record screen and the richer report open with mouse and pad (extend `smoke_menus*`) |
| launcher | summary fields validated like `playtime.js` |
| security | Supabase: a player cannot write another player's leaderboard row (the lead's Supabase section) |

## 9. Open questions for the lead

1. Is UPDATE 39 merged? `master` = `f2ad7d82f` contains this checkout's tip plus 7 commits (6.1). Should section branches be cut from `master` instead?
2. Do vehicle stats wait for A7 (they need hooks in UPDATE 39's flight files), with A5 shipping the keys and the screen rows at zero?
3. Who gets Sherman kills (`by_player 0` today): the driver, the crew, or nobody? This also decides A8 "crew roles".
4. Is the bomber gun's `m1919` id meant to feed the M1919's weapon kills and level (6.8)?
5. Leaderboards need live Supabase tables. Earlier runs required the owner's word for live writes: migrations written and listed in `morning/NEEDS_DEVIN.md`, with the mock backend used in tests?
6. Which reader owns the match-history file format: this area or the save / sync design (A6)? They must agree on one versioned shape before A5 is built.
7. Should the launcher summary come from the profile file (as hours do) or from the history file?
8. Web build: is a second `user://` file acceptable there, and is backup rotation known to work in the browser (6.13)?
