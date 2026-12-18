# UPDATE 40 audit, gap 2: the host's ledger, a client's kill, and what is committed on each way out of a match

Read-only audit of checkout `.wt/u40-00` (branch `u40-00`, tip `769181ead`, which is now also `master`: `git log HEAD..master` is empty, so `smoke_front_reserve_online.gd` is in the tree). Paths are relative to the checkout root. "Host" = `Net.is_host()`; "authority" = `Net.is_authority()` (host, or the one machine offline, `gravelight/autoload/net.gd:151-152`). Nothing here was run: every behaviour below is read from the code. Where that matters it says "read, not run".

## 1. Files read (path, lines)

| Path | Lines | Read |
|---|---|---|
| docs/work_orders/UPDATE_40.md | 196 | whole |
| docs/u40/audit/_critic.md | 586 | 225-586 |
| docs/u40/audit/stats_after_action.md | 312 | whole |
| gravelight/autoload/game_state.gd | 341 | whole |
| gravelight/net/net_match.gd | 1840 | whole |
| gravelight/net/snapshot_budget.gd | 101 | whole |
| data/gravelight/net.json | 25 | whole |
| gravelight/autoload/net.gd | 1632 | 1-260, 420-1029, 1066-1100, 1148-1437, 1483-1526, 1570-1632; outline of the rest |
| gravelight/maps/map_root.gd | 668 | 60-92, 126-137, 150-269, 540-668 |
| gravelight/autoload/profile_save.gd | 2317 | 40-204, 1318-1397, 1425-1884, 2168-2205 |
| gravelight/autoload/event_bus.gd | 147 | 10-17, 28-33, 89-92 |
| gravelight/net/squad_social.gd | 539 | 150-264 |
| gravelight/net/coop_state.gd | 145 | 80-104 |
| gravelight/world/campaign.gd | 519 | 225-260, 320-346, 365-424 |
| gravelight/ui/after_action.gd | 773 | 1-16, 216-247; grep |
| gravelight/net/lobby_service.gd | 884 | 690-722, 780-808; grep `rejoin` |
| gravelight/progression/progress_math.gd | not counted | 13-45 |
| gravelight/enemies/zombie.gd | not counted | 535-556, 3541-3600, 3773-3780, 3815-3870, 6140-6175 |
| gravelight/player/player.gd | not counted | 3516-3550, 3574-3590 |
| gravelight/autoload/round_manager.gd | 532 | 260-280, 470-485 |
| gravelight/autoload/economy.gd | 173 | outline, 91-100 |
| gravelight/world/jet/jet_gunnery.gd | not counted | 315-340 |
| gravelight/world/exfil_point.gd | not counted | 470-504 |
| gravelight/ui/main_menu.gd, gravelight/ui/pause_menu.gd | not counted | 90-104; 695-715 |
| gravelight/tools_src/smoke_webrtc.gd | 1180 | 436-448, 764-780; grep |
| gravelight/tools_src/smoke_evac_online.gd | 354 | 30-42 |
| gravelight/tools_src/smoke_front_reserve_online.gd | 146 | whole |
| gravelight/tests/unit/test_u30_store_pay.gd | not counted | 95-200 |

## 2. What exists today

### 2.1 Four per-player numbers the host already owns, and how each reaches a client

| Host-side structure | Keys | Reaches a client | Client treats it as | Evidence |
|---|---|---|---|---|
| `GameState.player_stats` (pid -> row) | `kills, headshots, marke_kills, scrip, downs, revives, doors, boards` | once, inside `_rpc_game_over` as `stats.players` (all pids, bots too) | read by the report screen only; never copied into the client's `GameState.player_stats`, never read by `ProfileSave` | `game_state.gd:30-31, 292-300`; `map_root.gd:587-591`; `after_action.gd:391`; `profile_save.gd:1722-1723` |
| `SquadSocial.stats` (pid -> row) | `kills, heads, downs, revives, medals` | 5 Hz, key `"ss"` of the state broadcast | the host's count replaces the client's (ints only, no clamp) | `net_match.gd:1009-1011, 1030, 1474`; `squad_social.gd:238-263` |
| `ProfileSave.squad_totals` (order id -> squad total) | Squad Order ids | 5 Hz, key `"sq"`; final copy in `stats.squad_orders` at game over | id whitelist + `clampi(0, 1000000)`; refused on the authority | `net_match.gd:1028, 1475-1476`; `map_root.gd:589, 600`; `profile_save.gd:1340-1356` |
| Medals (host's `MedalJudge`) | medal id | one reliable RPC per award to every peer; the owner credits it | `_from_host()` check, unknown ids dropped | `profile_save.gd:2199-2200, 2168-2173`; `net.gd:843-848, 1602-1606` |

Also in the 5 Hz state: Scrip balance per pid (`"sc"`, `net_match.gd:1018, 1405-1407`), the round (`"r"`, :1016, :1396-1404), co-op life states (`"co"`, :1026, :1469). `"ph"` (the host's phase, :1027) is sent and never read (grep: one hit in `gravelight/`).

The state is not applied while a client is rejoining (`net.gd:1521-1524`) and, on the joined map, goes only to loaded peers (`net_match.gd:1040-1052`).

### 2.2 `GameState.player_stats` is counted on every peer, and the copies differ

Every peer runs the same handlers (`game_state.gd:52-59`) on events the host relays (`net_match.gd:44-53, 953-994, 1370-1379`). The client's copy is not the host's:

| Cause | Evidence |
|---|---|
| `marke_kill` is not in `RELAY`: a client's `marke_kills` row counts only what it emitted itself | `net_match.gd:44-53`; `game_state.gd:314-316`; `zombie.gd:549-552` |
| `Economy.moving` is a host-side flag: a relayed bank withdrawal counts as Scrip earned on a client | `economy.gd:91-100`; `game_state.gd:319-322` (read, not run) |
| a client that is loading or rejoining has no session, so relayed events are dropped | `net.gd:1515-1518` |
| a rejoin runs `reset_match` on the client: its copy restarts at zero, the host's goes on | `net.gd:1298-1303`; `game_state.gd:79-81` |
| `_pbump` needs `phase == PLAYING` on that peer | `game_state.gd:292-294` |

No code repairs the client's copy. stats_after_action.md:265 ("already replicated") is wrong in that sense; :50 of the same note ("the host's copy is shipped at game over") is right.

### 2.3 What `ProfileSave.finish_match` commits, and from where (`profile_save.gd:1729-1826`)

| Profile field | Source | Own or squad | Line |
|---|---|---|---|
| `stats.kills, headshots, revives`, `weapon_kills`, `weapon_xp`, `weapon_challenges` | `cur_match` (this peer's handlers, `by_player == local_id()`) | own | :1757-1758, :1760, :1765-1768; filter at :1535 |
| `stats.downs, scrip, boards, doors` | this peer's `GameState.stats` | squad total | :1759, :1761, :1763-1764 |
| `stats.rounds`, `best_round[map]`, Coupons | `match_round()` (:1471-1478) and `GameState.map_id` | - | :1732-1733, :1740-1742, :1762, :1806 |
| Squad Orders | `squad_totals` (host's last copy on a client) | squad | :1752, :1373-1389 |
| XP with the Squad Bonus | `cur_match.xp`, `squad_now()`, `local_id()` | own | :1770-1772, :1861-1864 |

The host's `stats` argument is unused (`_on_game_over(_stats)`, :1722). `finish_match` has three callers only: `_process` in the MENU phase (:153-155), `_on_match_started` when a match is still tracked (:1491-1492), `_on_game_over` (:1722-1723). Grep finds no other caller outside tests.

### 2.4 The summary channel (the one client-to-host progress message)

`Net.send_summary` -> `_rpc_summary` (`any_peer`; host checks in-match, sender in roster and human, 8192 bytes) -> `_rpc_summaries` to all (`net.gd:853-889`). It carries `ProfileSave.last_summary` (XP, rank, unlocks, medals; no kills, no time, `profile_save.gd:1807-1823`). "The screen trusts each peer's numbers" (`after_action.gd:8-13`).

## 3. How it is wired

### 3.1 A client's kill, field by field

Client: any `take_damage` on a puppet zombie by the local player becomes `send_hit` (`zombie.gd:6158-6171`; `net_match.gd:1218-1228`) -> `Net._rpc_hit(net_id, dmg, limb, weapon_id, kind, piercing, origin, dir)` (`net.gd:1427-1430`, reliable). Host: `on_hit(pid = _sender_pid(), ...)` (`net_match.gd:503-527`) -> `validate_hit` (:531-549) -> `take_damage` / `take_blast` -> `Zombie._die(limb, weapon_id, by_player, kind)` (`zombie.gd:3773`) -> `GLBus.enemy_killed(enemy_id, limb, weapon_id, by_player)` (:3825), relayed.

| Fact about the kill | Carried to the host? | Who decides it | Host check today | On the bus? |
|---|---|---|---|---|
| who | not in the args: `_sender_pid()` | host | sender maps to a roster pid, not spectating (:504-506) | yes, `by_player` |
| which zombie, that it died | `net_id` | host (its own hp) | zombie active (:506) | yes, `enemy_id` |
| damage | `dmg` | client | clamp 0..`max_damage_per_hit` 200000 (`net.json:20`; :510-511) | `enemy_damaged`, host only, not relayed |
| headshot | `limb` (`&"head"`, or `&"marke"`) | client | none, except the bell boss's weak-limb ray (:512-519) | yes, `limb` |
| weapon id | `weapon_id` | client | none. `find_weapon` at :526 is only for the Crucible confirm | yes, `weapon_id` |
| melee | `kind == &"melee"`, and the weapon id | client | none: no distance check (range 240 m only, `net.json:19`); the ray check is for `bullet` only (:540) | only through the weapon id (`Cutthroat.is_melee`, `game_state.gd:309`) |
| explosive | `kind == &"explosive"` | client (its own grenade) | shooter origin within 4 m of its body, range (:535-539) | no. `kind` stops at `_die`; it goes to clients only as the death-animation arg of `_rpc_zev "die"` (`net_match.gd:1152-1156`) |
| vehicle | no field | - | - | only inferable from the weapon id: `jet_cannon` (`jet_gunnery.gd:333`), `jet_bomb`, `m1919`, `""` with kind `ram` (stats_after_action.md:181) |
| position, time | `origin`, `dir`; none | client; host clock | finite, offset, range, ray slack | `enemy_killed_at` (host position) |

So "the host decides the kill" is true for who and what died. Headshot, weapon, melee and explosive are the client's word, bounded only by the damage clamp. `kind` is any StringName the client sends (`&"world"` included). A client pilot's jet hit takes the same path (`jet_gunnery.gd:333` -> `take_damage` on a puppet); whether such hits pass `validate_hit` (the origin must be within 4 m of the shooter's body) is not verified.

### 3.2 Other owner-side facts

- Health (D-065): the host sends the raw amount (`player.gd:3518-3526`), the owner applies its perk filter and emits `player_damaged` locally (:3532-3547). A client reports its own down (`player.gd:3580-3582` -> `_rpc_pev` -> `net_match.gd:658-668`). The host cannot see a down that is not reported.
- Shots: `local_fired` -> `_rpc_fire`, unreliable (`net_match.gd:845-852`; `net.gd:1421-1424`). The host can count what arrives, nothing more.
- Host-run for clients too: interactions (buy, door, crate, perk, Crucible: `net_match.gd:637-649`), revives (:896-911), bleed-outs (:201-205, :914-928), rounds, quests, Scrip (trick-shot Scrip is client-claimed, capped at 400 a slip, :1764-1778).

### 3.3 Every way out of a match, and what the commit reads (read, not run)

`Net.leave()` sets `mode = OFFLINE` and `local_pid = 1` and clears the roster (`net.gd:466-470`). `match_round()` returns `GameState.stats.round` when `Net.is_authority()` (`profile_save.gd:1472-1474`), and a client never writes that key (`round_manager.gd:273, 479` are host-only; `reset_match` sets 0, `game_state.gd:79-80`). `squad_now()` offline is `[local_id()]` (:1861-1864), so the Squad Bonus is 0 (`progress_math.gd:27-40`).

| # | Way out | Path | Net mode at the commit | Round `r` | Host row in hand | Notes |
|---|---|---|---|---|---|---|
| 1 | Game over, host or solo | `map_root.gd:582-592, 596-608` | unchanged | right | own copy | - |
| 2 | Game over, client | `net.gd:1577-1580` -> `net_match.gd:1667-1668` -> `show_game_over(stats)` | CLIENT | right (`round_hi`) | yes, 8 keys, ignored | squad totals taken first (:600) |
| 3 | Host: "Back to lobby (everyone)" in a match | `map_root.gd:629-635` -> `net.gd:564-568, 1393-1395, 602-622` -> `main_menu.gd:100` -> `_process` | HOST / CLIENT | right | none sent | no stats RPC on this path |
| 4 | Client: "Leave the game" | `pause_menu.gd:711-712` -> `map_root.gd:629-637`: phase MENU, then `Net.leave("")` | OFFLINE, pid 1 | **0** | none | Squad Bonus 0; no best round; `pay_match(0, ...)` |
| 5 | Host: "End the game" | `pause_menu.gd:705-709` -> `net.gd:454-455` (`_rpc_bye`) | host OFFLINE; client OFFLINE (`net.gd:1291-1294, 898-919`) | host right; client **0** | none | host's Squad Bonus 0 |
| 6 | Host drops or crashes | `net.gd:898-919` -> `main_menu.gd:100` -> `profile_save.gd:153-155` | OFFLINE, pid 1 | **0** | none | commits the client's own counters |
| 7 | Client's own link dies | as 6 with `LOST_HOST`; the session token is kept (`lobby_service.gd:798-801`) | OFFLINE, pid 1 | **0** | none | host keeps the row; a bot may play the pid (`net.gd:729-743`; `net_match.gd:233-245, 263-272`) |
| 8 | Rejoin inside 60 s (`online.json:11`) | `net.gd:1000-1019, 1298-1303`; `net_match.gd:221-226, 301-349, 353-368` | CLIENT | counts from the first round seen (`profile_save.gd:1582-1586`) | none | a second `cur_match`; the client's `player_stats` restarts at 0; host row is cumulative |
| 9 | Late guest takes a bot's seat (joined map) | `net.gd:943-958, 983-997` | CLIENT | as 8 | none | the pid's host rows (`player_stats`, `SquadSocial.stats`) hold the bot's numbers; nothing resets them (grep: only smokes listen to `player_rejoined`) |
| 10 | Campaign map change | `exfil_point.gd:479-486` -> `campaign.gd:324-331` -> `net.gd:554-560, 1386-1390` -> new MapRoot | unchanged | host **0**; client right | none | see 3.4 |
| 11 | Restart in a match (solo reload, host "Restart (everyone)") | `map_root.gd:620-626` | unchanged | host / solo **0**; client right | none | same ordering as 10 |
| 12 | Play again after game over | `net.gd:1213-1220` | - | - | - | already committed at 1 / 2 |
| 13 | Window closed in a match | `profile_save.gd:125-127` saves playtime only | - | nothing committed | - | no close-request handler outside smokes (grep) |
| 14 | Kick | lobby only (`net.gd:1069-1070` refuses in a match) | - | - | - | no match open |

`test_u30_store_pay.gd:95-135` covers rows 2 and 7/8 by calling `finish_match()` with `Net.mode` still CLIENT, so the OFFLINE case of rows 4-7 is not tested.

### 3.4 The commit on a map change runs after the reset (rows 10, 11)

`MapRoot` calls `GameState.reset_match` in `_enter_tree` and `_ready` (`map_root.gd:75-76, 90, 135`), restores the carry (:205), then emits `match_started` (:226). `ProfileSave._on_match_started` commits the map before at that point (`profile_save.gd:1491-1492`). So that commit reads:

- `GameState.map_id` = the new map (`game_state.gd:64`; `profile_save.gd:1732`);
- `GameState.stats` = zeros, plus on the authority the carried squad totals of every map so far, without the round (`campaign.gd:244, 415-419`);
- on the host or solo `r = 0`: no best round for the map just left, no rounds added, `pay_match(0, ...)`.

This corrects stats_after_action.md:246 in one point: on the host the round is not added again at each map, it is lost at each map change and counted once, cumulatively, at the final game over. `player_stats` is not carried at all (`game_state.gd:81`; `campaign.gd:229-254`).

## 4. The work order against what exists

| Clause | Exists? | Evidence | What must be added |
|---|---|---|---|
| :110 recorded by the host, not trusted from a client | part | host rows: `game_state.gd:292-300`; shipped once: `map_root.gd:588-591`; ignored: `profile_save.gd:1722-1723` | a host-only ledger; its row sent to its owner before game over; `finish_match` commits that row; local counters only as a marked fallback |
| :110 basic sanity limits | part | hit clamp `net_match.gd:510-511`; `squad_apply` :1349-1356; `trim_summary` | caps on the ledger row on receipt (per key, per minute, per round), in data |
| :96 kills by weapon | part, client's word | 3.1 | host check of the weapon id against its copy of the shooter's kit or a vehicle id list |
| :96 by enemy type, by boss | host fact, not counted | `zombie.gd:3825`; foreman / homage emit sites (stats_after_action.md:118) | counters on the authority |
| :96 headshots | client's word | `net_match.gd:503-524` | cap (headshots <= kills) and a ratio flag; cannot be made a host fact |
| :96 melee, explosive | client's word; `kind` not on the bus | `zombie.gd:3773, 3825` | pass `kind` to the ledger at `_die`; a melee distance check on the host |
| :96 vehicle | no field | 3.1 | weapon-id map in data; who simulates a client's vehicle is not verified here |
| :97 accuracy | no | `net.gd:1421-1424` unreliable | owner-reported, marked so; never on a board |
| :97 damage dealt | host fact, not counted | `zombie.gd:3590-3595` | host counter, clamped to hp lost |
| :97 damage taken | owner fact | `player.gd:3518-3547` | host can count the amount it sent (before perks) |
| :97 downs | owner-reported | `net_match.gd:658-668` | accept (under-reporting only) |
| :97 revives, deaths | host fact | `net_match.gd:896-928` | deaths counter |
| :98-99 rounds, Scrip, doors, perks, crate, Crucible | host fact | 3.2 | per-player counters on the authority |
| :169 two-peer smoke, both players' progress recorded | seam only | `smoke_evac_online.gd:38`; `smoke_webrtc.gd:142, 443-446, 771` assert summaries, not profile numbers | assertions in section 8 |
| :172 one player cannot write another's stats | in-game: yes by RPC mode | `_rpc_game_over` and `_rpc_medal` are `authority` RPCs (`net.gd:1577, 1602`) | keep the new row RPC `authority`, sent with `rpc_id` to the owner only; on Supabase each player writes its own row |
| :108 leaderboards (trust) | no | Contradiction 10 | section 7, call 1 |

## 5. Extension points

1. **Count on the authority only.** A pure `StatLedger` (stats_after_action.md 5.1) fed from the same bus signals, guarded by `Net.is_authority()` as `_squad_event` is (`profile_save.gd:1326-1329`). That guard also gives the human / bot split for free: on the host a dropped player's pid is in `GameState.bot_ids` while a bot plays it (`net_match.gd:268-274`), and `_squad_event` already skips non-humans (:1329).
2. **The kill's `kind`.** One direct call beside `ProfileSave.last_kill_crawler = is_crawler` (`zombie.gd:3824`), where `limb, weapon_id, by_player, kind` are all in scope, plus the two boss emit sites. No fifth argument on `enemy_killed` (`net_match.gd:954-960`).
3. **Ship the row.** A new `authority`, reliable RPC on `Net` beside `_rpc_medal` (`net.gd:1602-1606`), sent with `rpc_id(Net.peer_of(pid))`, own row only. Send points, all host-side and outside UPDATE 39's files: round end (the host already hooks rounds at `net_match.gd:121, 931`); `MapRoot._game_over` (:587-591, already carries `players`); `Net.return_to_lobby` (`net.gd:564-568`); `Net.leave` for a host with peers, before `_rpc_bye` (:454-458, same reliable channel, 0.6 s linger :92; that the linger always flushes is not verified); `Net.travel` and `Net.start_match` (:512-523, :554-560); `NetMatch.resync_peer` (`net_match.gd:301-313`, add the row to `d`).
4. **Receive.** A function shaped like `squad_apply` (`profile_save.gd:1349-1356`): refused on the authority, key whitelist, clamps, rejects a row that goes down.
5. **Commit.** `finish_match` stat block (`profile_save.gd:1755-1767`). Latch at `_on_match_started` (:1498-1510) what the commit must not read live: `cur_match.pid`, `cur_match.client`, `cur_match.squad_end` beside the existing `map`, `character`, `squad_start`. Then rows 4-7 and 10-11 of 3.3 stop depending on `Net` and `GameState` at commit time (`match_round` :1471-1478, `map_key` :1732, `squad_now` :1771).
6. **A match key.** `Net.match_seed` is the same on every peer and survives a rejoin (`net.gd:515, 1018, 1298-1303`); it changes on travel and Play Again (:557, :515). With the lobby code (`Net.lobby`, `{}` on ENet and offline, :60-61) it identifies a match for de-duplication and for a server-side comparison. Solo needs a local id.
7. **A commit baseline per match key.** The host row is cumulative for the match; a client that committed at a drop and rejoins must commit the difference. Keep `{match key: committed row}` beside the rejoin session, which the profile already holds (`lobby_service.gd:869`).

## 6. Hazards

1. **UPDATE 39 files.** Nothing in 5.1-5.7 touches the bell egg, the joined map, `perk_layout.json` or flight code. Vehicle kills and vehicle authority do (jet, Sherman, bomber): leave them to A7.
2. **Net authority is the host, and the host is a player.** A host can forge every row, its own included. "Recorded by the host" stops a lying client, not a lying host. Solo has no second party.
3. **The host can now write into a client's profile.** Today it already can (medals, squad totals). A full row widens that: clamp on receipt and never let a row lower a career total.
4. **Rows 4-7, 10, 11 of 3.3** lose the round, the best round, the round Coupons and the Squad Bonus today. Fixing them raises Coupon income (store balance) and is not covered by a test; treat it as a logged decision.
5. **Double count across a drop.** Commit at the drop plus a cumulative host row after the rejoin counts the first part twice without 5.7.
6. **Bot time on a human's pid** (row 7) and **a bot's history on a late guest's pid** (row 9) sit in the same host row today.
7. **The state packet.** The world state is compressed at 640 bytes and the joined map watches a 1180-byte datagram (`snapshot_budget.gd:5, 13-27`). A wide ledger for four pids at 5 Hz does not belong there.
8. **Performance.** `enemy_damaged` fires per pellet and flame tick inside a profiled path (`zombie.gd:3594-3597`): one dictionary add, no allocation.
9. **The real profile.** Online smokes set their own `user://_qa_*` path per role (`smoke_evac_online.gd:38`; `smoke_webrtc.gd:142`); a new smoke must do the same before anything is committed.
10. **Old peers.** An older client ignores an unknown RPC only if the RPC list matches; mixed builds are not verified.
11. **The egg guard and the web build:** not touched by this area.

## 7. "You decide" inputs

| # | Call | Options | Recommendation and one reason |
|---|---|---|---|
| 1 | Leaderboard trust (Contradiction 10) | (a) host registers the match, each player submits an own row, the service compares; (b) own row, sanity limits only; (c) host-authored block | (a) for squad boards, (b) for solo boards, never (c) as a write of other players' rows: (a) needs only 5.3 and 5.6, solo has nobody to compare with, and (c) breaks order :172 |
| 2 | When the host row reaches a client | every state tick; a reliable RPC at round end and on each host-side exit; game over only | round end plus exits: one small message a round, and a host crash costs at most one round |
| 3 | No host row at commit (host crash before round 1 ends, old host) | drop the match; commit local counters marked local | commit, marked local, never sent to a board: playing must not lose progress |
| 4 | Which exits a board accepts | all; game over only; game over, evacuation and host-ended exits with a host row | the third: a host quitting must not void the squad's run, a local fallback must not rank |
| 5 | Bot time on a dropped human's pid | counts for the human; frozen | frozen: `_squad_event` already ignores non-humans |
| 6 | A late guest on a bot seat | inherits the row; starts at zero | zero from entry: the numbers are not theirs |
| 7 | Client-claimed kill fields | accept as today; verify weapon id and melee range on the host | verify both, unknown weapon id counts the kill under "other": cheap, and it protects per-weapon levels (A2) |
| 8 | Headshots, accuracy, damage taken after perks | host fact; owner-reported and marked | owner-reported, capped, off the boards: the host cannot see them |
| 9 | Fix for the commits that read `Net` after `leave()` | commit inside `Net.leave`; latch at match start | latch (5.5): no ordering rule to keep |
| 10 | Campaign | one record per map; one per run | per map, committed at departure from the host's row, plus a run id: best round per map needs it |

## 8. Tests and smokes

Covering this area now: `test_u30_store_pay.gd` (client round and rejoin pay, mode kept CLIENT), `test_squad_social`, `test_coop`, `test_after_action`; `smoke_webrtc` (both summaries on both peers, drop, rejoin, host leaving), `smoke_evac_online`, `smoke_front_reserve_online` (late guest, drop, token rejoin; no stat assertion). Nothing asserts a `player_stats` value or a profile number across two peers.

| Kind | New |
|---|---|
| unit | ledger rules: a scripted event list gives the expected row per pid; pid 0 and bots handled; a pid in `bot_ids` is frozen |
| unit | receive: unknown keys dropped, each cap, NaN, a negative, a row that goes down, a call on the authority |
| unit | commit with `Net.mode` OFFLINE and `local_pid` 1 after a client match: round, best round, Coupons and Squad Bonus are still the client's (rows 4-7) |
| unit | commit after `reset_match` for a new map: the old map's id and round are used (rows 10, 11) |
| unit | drop, commit, rejoin, game over: totals equal the host row once |
| unit | `validate_hit`: melee beyond reach refused; unknown weapon id falls to "other" |
| smoke, two peers (order :169) | each role on its own `user://_qa_*` profile; scripted host kills, client kills through `_rpc_hit`, a client purchase, a client down and revive; at a round end the client's received row equals the host's row for its pid; after game over each profile file holds its own row and not the squad's |
| smoke, host leaves mid-match | extend the `host_leaving` step (`smoke_webrtc.gd:477, 575`): the client's profile holds the last round-end row and a best round above 0 |
| smoke, late guest | extend `smoke_front_reserve_online`: the guest's row starts at zero and the bot's history is not in it |
| security | a client that calls the row RPC is ignored; a hit of 1e9 damage is clamped and the row stays inside its caps |

## 9. Open questions for the lead

1. Are rows 4-7, 10 and 11 of 3.3 to be fixed in A5? It is a behaviour change (more Coupons paid, best rounds that were lost) and should be confirmed by one run first.
2. Is a host's own row good enough for a global squad board, given the host can forge it?
3. Do LAN / ENet matches (no lobby row) feed any online board?
4. Who simulates a client's jet, Sherman and bomber gun (vehicles reader)? It decides whether vehicle kills are host facts.
5. Does the roster identity carry a stable online id the host could list in a match registration (friends reader)? Not verified here.
6. Should the host row replace `SquadSocial.stats` on the wire (same five numbers twice), or stay separate?
