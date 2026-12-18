# UPDATE 40 audit, gap 3: what a stored after-action report holds, how big the history and the grown profile are, and where the history lives

Read-only audit of checkout `.wt/u40-00`. Its tip is now `769181ead`, the same commit as local `master` (`git rev-list --count HEAD..master` = 0), so the first-round "7 behind" remarks are stale. Paths are relative to the checkout root. `PS` = `gravelight/autoload/profile_save.gd`, `AA` = `gravelight/ui/after_action.gd`, `MM` = `gravelight/world/match_moments.gd`.

Nothing was run in Godot. **Every size below is either MEASURED (bytes of a file in the checkout) or MODEL (a Python dictionary built from the shapes in the code, serialized the way `save_profile` writes: 2-space indent, sorted keys, numbers as floats because every loaded JSON number is a float).** The owner's real profile was not read. Key names in the models for new blocks are placeholders, not existing keys.

## 1. Files read (path, lines)

| File | Lines | How read |
|---|---|---|
| docs/work_orders/UPDATE_40.md | 196 | whole |
| docs/u40/audit/_critic.md | 586 | 290-460 + grep |
| docs/u40/audit/profile_save.md, stats_after_action.md | 261, 312 | whole |
| docs/u40/audit/online_friends_supabase.md | 364 | 255-364 |
| other first-round notes (menus_ui, weapons_core, progression_levels, challenges_medals_cards, perks, store_coupons) | - | grep for history, builds, loadouts, seen, v7 |
| gravelight/autoload/profile_save.gd | 2317 | whole |
| gravelight/ui/after_action.gd | 773 | whole |
| data/gravelight/after_action.json | 28 | whole |
| gravelight/autoload/net.gd | 1632 | 780-919 + grep (`summaries`, `_rpc_game_over`) |
| gravelight/world/match_moments.gd | 812 | 1-110, 730-812 + grep (`setup`, `finish`, `film_prompt`, `strip_items`) |
| gravelight/maps/map_root.gd | 668 | 560-649 |
| gravelight/progression/store_wallet.gd | 174 | whole |
| gravelight/net/friends_rules.gd | 389 | 100-229 |
| gravelight/net/friends_service.gd | 969 | 160-209 |
| gravelight/net/player_identity.gd | 399 | 140-160, 200-334 |
| gravelight/progression/custom_cards.gd | 480 | 1-40 |
| gravelight/net/lobby_rules.gd, lobby_service.gd | 225, - | 175-207; 701-719 |
| gravelight/net/net_match.gd, gravelight/autoload/game_state.gd | 1840, 341 | 1667-1668; 28-31, 270-280 (grep) |
| gravelight/tests/fixtures/profile_v3.json | 338 | whole + measured per key |
| gravelight/tests/unit/test_profile_v4.gd, test_profile_backup.gd, test_u28_profile_guard.gd, test_playtime.gd | 74, 351, 36, 35 | whole |
| gravelight/tests/unit/test_u30_store.gd, test_u30_friends.gd | 599, - | 306-342; 1044-1060 |
| launcher/src/playtime.js, launcher/main.js, launcher/tests/playtime.js | 21, 243, - | whole; grep; 1-40 |
| data: weapons.json, enemies.json, perks.json, medals.json, store.json, friends.json (16), moments.json (248), weapons/attachments.json (2956), cosmetics/*.json, online.json, net.json | - | row counts by script |

## 2. What exists today (precise: classes, functions, signals, data keys with example values, profile keys, tests)

### 2.1 The pieces a stored report could be made of

| Piece | Where it lives | Shape | Ready when | On the wire? |
|---|---|---|---|---|
| My XP summary | `ProfileSave.last_summary`, memory only, PS:1807-1823 | 29 keys: xp, ranks, progress, rank_ups, challenges, unlocks, medals, weapon_levels, camos, map_medals, cosmetics, tokens, deployment, challenge_progress, squad_orders, coupons ... | end of `finish_match` | trimmed copy only |
| The trimmed summary | `AfterAction.trim_summary`, AA:116-197 | the above WITHOUT `cosmetics`, `challenge_progress`, `coupons` (no branch copies them), plus `"v": 1` | on demand | yes, `Net.send_summary` net.gd:853-861 |
| Other players' summaries | `Net.summaries` (pid -> trimmed), net.gd:98, 874, 884-888 | as above | LATER: after each peer's screen is up; a missing one shows "(no XP report from this player)" after `wait_s` 6.0 (AA:511-513) | host relays, net.gd:866-889 |
| The host's match stats | argument of `GLBus.game_over`, built at map_root.gd:587-589 | `GameState.stats` (game_state.gd:28; its 9 keys as listed in stats_after_action.md:49, not re-read) + `players` = per-pid rows of 8 keys (`PLAYER_STAT_KEYS`, game_state.gd:31) + `squad_orders` | at game over only | `_rpc_game_over(stats, elapsed)`, net.gd:1578; NOT clamped on the client (net_match.gd:1667-1668) |
| Map name, round, seconds | arguments of `show_stats`, AA:333, 370-372; map_root.gd:612 | strings and numbers | at game over | with the stats |
| Names and cards | live `Net.label_name`, `Net.display_name`, `PlayerCard.for_pid` (AA:457, 465) | read from the roster while the match is alive | gone after the lobby or menu | - |
| What the screen really showed | `AfterAction.stats_in`, `shown_summaries`, `human_ids` (AA:41-44, 334, 515) | exactly the columns drawn | until the screen is freed | - |
| Awards | pure `AfterAction.awards(players, humans)`, AA:249-278 | recomputable from the rows | - | - |
| Moments | `MatchMoments.last_record` (static), MM:28, 783-784; `record()` MM:788-812 | v, match_id, map, date, round, seconds, squad names, up to 6 rows `{file, kind, round, seconds, score, line}`, film `{seconds, start_frame, kind, line, prompt}` | after `MatchMoments.finish()`; only when a still was kept (MM:767-769) | never |

A snapshot shape for a player's name and card already exists: `LobbyRules.mate_entry` = `{name (24), tag (4), code, card{bg, emblem, title}, survivor, map, date}` (lobby_rules.gd:175-180), used by `profile.recent_squad` (cap 20, lobby_service.gd:718).

### 2.2 Caps that already exist

| Cap | Value | Where | Applies to |
|---|---|---|---|
| `IMPORT_MAX_BYTES` | 2,097,152; a file of that size or more is refused | PS:15, 425-428 | the import FILE (an export is the profile nested one level deeper, indented) |
| `summary_max_bytes` | 8192, compared with `JSON.stringify(d).length()` (characters, not bytes) | after_action.json:15; net.gd:872 | one peer's summary before trimming |
| trim caps | `int_max` 1e8, `rank_max` 200, `level_max` 1000, `list_max` 12, `unlock_max` 12, `medal_max` 12, `order_max` 8, `weapon_levels_max` 6, `text_max` 90, `id_max` 48 | after_action.json:3-14; AA:124-196 | each trimmed summary |
| `trim_set` | pids 1..16, 16 entries | AA:201-208 | the shared set |
| humans per match | 4 | online.json:13, net.json:4 | columns |
| moments | 6 stills a match, 20 match folders kept, pruned by name | moments.json (`max_stills`, `keep_matches`); MM:781 | `user://moments/` |
| store ledger | 100 lines | store.json `ledger_max`; store_wallet.gd:113-117 | `profile.store.ledger` |
| friends cache | 100 friends + 50 incoming + 20 outgoing + 100 blocked | friends.json limits; friends_service.gd:167-173 | `profile.friends.cache` |
| custom cards | 24 | store.json `moments.cap`; custom_cards.gd:35, 70 | `profile.custom_cosmetics.items` |
| identity blob | 4096 | player_identity.gd:16, 212 | not a save |

Worst trimmed summary the caps allow: about 7.6 KB compact (MODEL: four string lists of 12 x 90 characters carry most of it). Typical: 2.2 KB untrimmed, 1.3 KB trimmed (MODEL).

### 2.3 How big the profile is today

| Profile | Indented (as saved) | Compact | Basis |
|---|---|---|---|
| The v3 fixture (rank 60, 656 matches, no v4/v5/v6 blocks) | 7,084 bytes | 5,311 | MEASURED; gzip of the compact text 2,319 (ratio 0.44) |
| A fresh v6 `new_profile()` | 2.6 KB | 1.7 KB | MODEL from PS:160-217, friends_rules.gd:140-143, store_wallet.gd:25-26 |
| A lived-in v6: the fixture plus filled v4/v5/v6 blocks (30 weapons' XP and counters, 15 medals, 7 maps' mastery, a full board, 20 recent squadmates, 9 cached people, 100 ledger lines, 5 custom cards) | 45.7 KB | 29.1 KB | MODEL |
| A cap-filled v6 (270 cached people, 24 custom cards, 400 unlocked ids, 200 intel ids) | 186 KB | 110 KB | MODEL |

Where the lived-in bytes sit (indented): `store` 13.0 KB (the ledger), `recent_squad` 6.0, `friends` 4.1, `weapon_challenges` 3.4, `challenge_board` 2.3, `custom_cosmetics` 2.2, `intel` 1.4, `unlocked` 1.1, `weapon_xp` 0.7, `weapon_kills` 0.6. In the cap-filled case `friends.cache` alone is 102 KB (about 380 bytes a person: `{code, name, card: lobby_card}`, friends_service.gd:178-185).

**So "the v3 fixture is 7 KB" (online_friends_supabase.md:271) understates a real v6 profile by 6 to 26 times.** The real file size remains not verified (the real save was not read).

### 2.4 The profile's sibling files and what covers them

| Mechanism | Evidence | Covers `gravelight_profile.json` | Covers `user://moments/` | Covers `user://custom_cards/` |
|---|---|---|---|---|
| Headless guard | PS:71-72, 553-561 | yes (path swap at start and again inside every save) | by its own rule: real folder only when `ProfileSave.path == PATH` and not headless (MM:79-82) | same rule (custom_cards.gd:32-33; `dir()` not re-read) |
| Atomic write | PS:562-573 (`.tmp` then rename) | yes | no (plain write, MM:773-776) | not verified |
| Backup rotation | PS:358-367, on EVERY save | yes, `.bak1..3` | no | no |
| Corrupt-file recovery | PS:322-338 | yes | no | no |
| Export | PS:374-394: one JSON `{gravelight_profile_export, exported, profile}` | yes, minus the friends secret and cache (friends_rules.gd:175-188) | no | no |
| Import | PS:418-453, 496-511: replaces `profile`, keeps `.pre_import` | yes | untouched | untouched |
| Launcher | launcher/src/playtime.js:7-19; main.js:27, 89-90, 204 | reads the whole file, returns `playtime_seconds` only; `fs.watchFile` every 4 s | no | no |
| Cloud | none exists (profile_save.md:132) | - | - | - |

## 3. How it is wired (who calls what and when; host or client authority; test and headless seams)

The end of a match, in order:

1. Host: `MapRoot._game_over` copies `GameState.stats`, adds `players` and `squad_orders`, sends `_rpc_game_over`, calls `show_game_over` (map_root.gd:582-592). Client: `NetMatch.on_game_over` -> `show_game_over` with the host's dictionary as received (net_match.gd:1667-1668).
2. `show_game_over` emits `GLBus.game_over(stats)` (map_root.gd:608). Handlers run in connection order:
   - `ProfileSave._on_game_over(_stats)` first (connected at boot, PS:86) -> `finish_match()` (PS:1722-1723). It ignores the argument, fills `last_summary`, saves (PS:1807-1826).
   - `LobbyService.record_recent_squad()` (lobby_service.gd:100) -> a second `save_profile()` (:719) in the same frame online.
   - `MatchMoments._on_game_over` -> `finish()` LAST (connected at map attach, MM:308, 364-365): only now is `last_record` final.
3. `AfterAction.show_stats` builds the columns (map_root.gd:610-612), sends this peer's trimmed summary (AA:409, 433-437). Other columns fill as `Net.summaries_changed` fires (AA:729-734).
4. `Net.summaries` is emptied at the next `_begin_match` and at `_to_lobby` (net.gd:572, 603).

Consequences for a stored report:
- Inside `finish_match` only my own summary exists. The other columns' XP summaries and the moments record do not exist yet. profile_save.md:176 ("build the record in `finish_match` right after `last_summary` is filled") can only give the own-summary level.
- The host's rows are available at that moment only if `_on_game_over` stops ignoring its argument.
- The two other ways out of a match never see a host dictionary: `_process` at the MENU phase (PS:153-155; a quit, or a host drop that sends the client to the menu, net.gd:917-919) and the next `match_started` (PS:1491-1492). A record written there can only use this peer's own counters.
- An untracked match returns early (PS:1744-1751): no record, which is right for practice.
- Authority: the history is local and private. Nothing in it needs to cross the wire that does not cross today.
- Seams: `ProfileSave.path` (every test and tool), `is_headless_run()`, `AfterAction.shown_summaries` and `column_count()` (smokes read them), `MatchMoments.setup(null, root)`, `CustomCards.dir_override`.

## 4. The work order against what exists (a table: clause | exists? | evidence path:line | what must be added)

| Clause | Exists? | Evidence | What must be added |
|---|---|---|---|
| :106 last 50 matches | no | `last_summary` is overwritten (PS:1494, 1807); moments keep 20 and skip matches with no still (MM:767-769, 781) | a ring of 50 records, its own file (7.2) |
| :106 "a full after-action report for each" | parts only, none stored | 2.1 | a record that carries its own names, card ids, rows, summaries and still names, because the live screen reads the roster (AA:457, 465) |
| :107 richer end screen | base | `STAT_ROWS` 5 rows (AA:29-30), `player_row` 8 keys (AA:227) | more keys in the host rows; the stored record should hold the same rows so one reader draws both |
| :105 best runs | no | only `best_round[map]` (PS:1740-1742) | a small block in the PROFILE, not derived from the ring (a best run older than 50 matches would vanish) |
| :109 launcher summary | hours only | playtime.js:11-19 | a few top-level numbers in the profile; the launcher must not need the history file |
| :110 sanity limits | for summaries only | AA:75-110 `_int`, `_frac`, `_text`, `_id` | the same clamps on every field copied from the host's dictionary into a record (it arrives unclamped) |
| :120 version and migrate | v1..v6 chain | PS:221-240 | 7.9 |
| :120 offline never loses progress | local saves are atomic with 3 backups | PS:557-573 | history is not progress: losing it must never block or fail a profile save |
| :169 "a save migrated from the old version" | pattern, v3 fixture only | test_profile_v4.gd; no v6 fixture in gravelight/tests/fixtures/ | a v6 fixture (synthesized, see 8) and the test |
| :38 the save and sync design | - | - | the table in 7 |
| :146 announced once | no store | menus_ui.md:107 | an unseen queue (7.11) |
| :135 a gun with a history | tally only | weapons_core.md:180 | a per-weapon block (7.10); no reader owned it |

## 5. Extension points (where new code and data should attach so nothing is rebuilt)

1. **The record builder: a pure static class** (the style of `StoreWallet`, `AfterAction.trim_summary`): `build(header, host_players, own_summary)`, `add_columns(record, shown_summaries, names)`, `add_moments(record, moments_record)`, `shape(record)` (clamp on read), `push(list, record, max)`. It takes dictionaries and returns dictionaries, so the unit tests need no map.
2. **First write: in `finish_match`'s tracked branch**, after `last_summary` (PS:1807-1823) and before `cur_match = {}` (PS:1825): header from `cur_match.map`, `.character`, `match_round()`, `match_round_from()`, `squad_now()`; the host rows by passing the `game_over` argument through `_on_game_over` (PS:1722) instead of dropping it; a `src` field saying `host` or `local`.
3. **Second write (the other columns and the stills): when the screen goes away**, `AfterAction._exit_tree` (AA:427-429). `stats_in`, `shown_summaries`, `human_ids` are exactly what was drawn, and `MatchMoments.last_record` is final by then. It patches the newest record by id. If the game closes first, the first write stands.
4. **The match id: reuse `MatchMoments.make_match_id(map_id, datetime)`** (MM:89-94) so a record and a moments folder share one key. Do not read `MatchMoments.match_id` from `finish_match`: the node may not exist (the Settings switch off, MM:74-75, 270-271).
5. **The file's path: derived from `ProfileSave.path` at write time**, after the same check `save_profile` makes (PS:558-561), with the profile's sibling naming (`path + ".tmp"`, `.bakN`, `.corrupt`, `.pre_import`; PS:353, 326, 501, 562). Then every `_qa_` profile, the headless profile and the two Play.bat test profiles (order :183) each get their own history with no new rule.
6. **The reader page**: reuse the pure statics `player_row` (AA:220), `awards` (AA:249), `fill_plan` (AA:283), `_thousands` (AA:718) and `MatchMoments.strip_items` (MM:252-263), which already skips a still that is gone.
7. **New profile blocks**: defaults merged in `new_profile()` (PS:178) so `shape_error` type-checks them on import (PS:458-480); a pure shaper per block; readers through one accessor that shapes, like `board()` (PS:1210-1213) and `FriendsRules.ensure` (friends_rules.gd:146-167).
8. **A shaper that runs on every load whatever the version**: the last line of `migrate()` (PS:239) already does this for `playtime_seconds`. `migrate()` runs from `load_profile` (PS:324, 330), `read_import` (PS:449) and `import_profile` (PS:502).
9. **Launcher**: extend `load()` in launcher/src/playtime.js:11-19 to return more top-level numbers from the same parse.
10. **Stills for 50 matches**: `keep_matches` in data/gravelight/moments.json (20 today).

## 6. Hazards (UPDATE 39 files, the egg guard, the real profile, performance, the web build, net authority, anything fragile)

| # | Hazard | Detail |
|---|---|---|
| 1 | **History inside the profile** | Every `save_profile` re-reads and parses the current file (PS:359), stringifies, writes, copies and renames, on the game thread. It fires at least twice at a match end online (PS:1826; lobby_service.gd:719), every 120 s of play (PS:144-145) and from about 20 scripts mid-match (profile_save.md:126). 50 reports add 0.2 to 1.2 MB to each of those (2.15 MB at the trim caps, 7.1). Cost per save in milliseconds: not measured. |
| 2 | **The 2 MB import cap** | An export nests the profile one level deeper, indented. Profile 0.1 to 0.3 MB plus 50 full reports 1.2 MB is under 2 MB; with four columns at the trim caps it is over, and `read_import` then refuses the player's own export (PS:425-428). |
| 3 | **Backups do not protect a history** | Rotation runs per save, not per session (PS:569), so `.bak1..3` are usually the last few minutes. In the profile the history would be stored five times (main, three backups, `.pre_import`) for no gain. |
| 4 | **The headless guard is inside `save_profile`** | A second file written by its own function before `save_profile` runs can still build its path from `PATH` when a careless test puts the real path back (the case test_u28_profile_guard.gd:24-36 pins). The history writer needs the same two lines as PS:558-561, or must be called after them. |
| 5 | **Rendered runs are not headless** | Off-screen rendered runs are approved by the order (:12). Any rendered smoke or capture that finishes a tracked match on the default path appends to the owner's real history, as it already writes the real profile (profile_save.md hazard 1). Each such tool must set `ProfileSave.path` first. |
| 6 | **The host's stats are unclamped on a client** | `on_game_over` hands the dictionary straight on (net_match.gd:1667-1668). Today only 8 keys are read through `int()` (AA:227-228) and `squad_apply` clamps the orders (PS:1349-1356). A record must copy field by field through a whitelist and clamps, never store `stats` as received. |
| 7 | **Other players' text reaches the disk** | A trimmed summary may hold 48 strings of 90 characters (2.2). The trim keeps them printable (AA:94-99) but a hostile peer can fill a column to 7.6 KB every match. Store other players' columns with a tighter storage cap (7.4). |
| 8 | **Names of other people** | A report holds squadmates' display names and card ids. The export deliberately drops the cached friends list as "other people's names" (friends_rules.gd:170-171, 183). Keep the history out of the export and out of any cloud table. `recent_squad` (names, codes) is already inside the export; that is existing behaviour. |
| 9 | **Stills expire before the report does** | Moments keep 20 match folders (MM:781); the history keeps 50. Reports 21 to 50 lose their stills unless `keep_matches` rises. Disk for 50 matches of 6 stills at 1280 px: not measured. Custom cards are copied out and are safe (custom_cards.gd:8-9). |
| 10 | **Import leaves the history behind** | `import_profile` replaces the profile only (PS:496-511). With a path-derived history file the old history then sits beside another person's profile. PLAN.md must say: the history is "matches played on this PC" and stays, or it is moved to a `.pre_import` sibling. |
| 11 | **A newer file through an older build** | An older build (one section behind, or the installed v6 game: same user folder, project.godot per profile_save.md:48) loads a newer file, keeps the version number and every unknown key (PS:222-240 only ever raise the version), and saves it back. It advances `playtime_seconds`, `stats`, `weapon_kills`, `weapon_xp` but none of the new blocks and writes no history. Back in the newer build the version is already current, so no step runs. Only a shaper that runs on every load can reconcile (5.8; critic W13). |
| 12 | **Version pins in tests** | The first new top-level key or version bump breaks test_u30_store.gd:315-316 (`== 6`), :326 and :327 (`keys4.size() + 1`, "exactly one new key"). test_profile_v4.gd:26-30 and test_u30_store.gd:317-319 require every fixture key unchanged: the fixture holds `equipped.m1911_pick` and `m1911_finish` (profile_v3.json:98-99), so the fold proposed in weapons_core.md:186 must COPY into the new builds block, not move. |
| 13 | **`newest_export` picks any `.json`** | PS:398-411. A separate history export placed in `user://exports/` would become "the newest export" and be refused as "doesn't look like a Claude Zombies profile" (PS:444-445). |
| 14 | **Stray files from tests** | 281 tools and tests use `_qa_` profile paths (profile_save.md:138) and clean up `path` and `.bak1` at best (test_playtime.gd:33-34). A path-derived history adds one more leftover file for each that finishes a tracked match. Harmless, but the cleanup helpers will not know it. |
| 15 | **Campaign** | `finish_match` runs once per campaign map (stats_after_action.md hazard 6), so one campaign run fills several of the 50 slots. PLAN.md should say whether that is one entry or several. |
| 16 | **The wire summary is not the local summary** | `trim_summary` drops `cosmetics`, `challenge_progress` and `coupons` (AA:116-197 has no branch for them). A stored own-report built from the trimmed copy loses the Coupons line the live screen shows (read straight from `last_summary`, AA:530-532) and the challenge progress rows, which `finish_match` fills (PS:1821) and `AfterAction` does not draw (grep of AA: no reader; other screens not checked). Store the own column from `last_summary` through a local clamp instead. |
| 17 | **Web build** | No web branch in profile_save.gd, match_moments.gd or gravelight/progression (grep: `OS.has_feature("web")` only in settings.gd:591 and stream_warm.gd:12). Whether a second `user://` file, `rename_absolute` and a 0.7 MB write persist and how long they take in the browser: not verified. |
| 18 | **UPDATE 39 files and the egg guard** | Nothing here needs the bell egg, the joined map, perk_layout.json or the flight code, and nothing reads or writes quest data, so the egg guard is not touched. `map_root.gd` is touched by nothing in 5 (the hooks are in PS and AA). |
| 19 | **Line drift in the brief** | The summary path is at net.gd:853-889 at this tip (cap check :872), not 843-879. PS line numbers are unchanged. |

## 7. "You decide" inputs (each open design call in your area: the options and your recommendation with one reason)

### 7.1 Sizes of a stored report (MODEL; 4 humans unless said)

| Level | Holds | One match, compact | 50, compact | 50, indented |
|---|---|---|---|---|
| L1 own | header (16 fields), my 8-key row, my untrimmed summary | 2.7 KB | 131 KB | 203 KB |
| L2 screen, solo | header, 1 column (name, card ids, row, summary), bots line | 3.0 KB | 147 KB | 262 KB |
| L2 screen, squad | header, 4 columns, awards, bots line, still file names | 8.5 KB | 415 KB | 738 KB |
| L3 everything | L2 + the host's stats block + a 25-number A5 ledger with by-weapon (8) and by-enemy (15) tables per player + 6 moment rows + the film prompt | 14.6 KB | 713 KB | 1.17 MB |
| L2 at the trim caps | 4 columns each at the 7.6 KB the caps allow | 32.4 KB | 1.58 MB | 2.15 MB |

### 7.2 Sizes of the new profile blocks (MODEL, every id filled: 33 guns + 4 melee, 9 maps, 15 enemies, 16 bosses, 15 perks, 10 quests, 6 vehicles, 20 consumables)

| Block | Indented | Compact |
|---|---|---|
| A5 stats (time by map / character / mode, kills by enemy and boss, combat, rounds solo and squad, economy, eggs with best times, vehicles, consumables, totals) | 6.0 KB | 4.2 KB |
| Best runs (9 maps x solo and squad x top 3, with date, squad size, death position for the fallen tags) | 16.9 KB | 9.3 KB |
| Per-weapon records, FULL (name, per-map and per-boss tables, 8 marks): 1.0 KB a weapon | 42.4 KB | 29.7 KB |
| Per-weapon records, SLIM (name, counts, first and last date, 8 marks) | 17.5 KB | 12.7 KB |
| Saved builds (33 guns x 6 slots as `slot:option` strings; 45 distinct option ids exist today) | 5.6 KB | 4.4 KB |
| 10 named loadouts | 4.5 KB | 2.8 KB |
| Vehicle loadouts and XP (3 vehicles x 3 sets) | 2.5 KB | 1.6 KB |
| Perk tracks (15) and consumable stock (20) | 1.0 KB | 0.8 KB |
| Unseen-unlock queue, capped at 64 ids | 2.1 KB | 1.9 KB |
| A seen-set of everything (about 700 ids) | 19.6 KB | 17.5 KB |

Totals: slim records + unseen queue = 56 KB indented (38 compact); full records + seen-set = 98 KB (70 compact). **The profile after UPDATE 40: about 100 to 145 KB lived-in, 240 to 285 KB cap-filled, 12 to 14 percent of the import cap at worst.** Each save writes about 2.2 to 3.1 times what it writes today.

### 7.3 Against the cloud cap (compact JSON, compressed at the fixture's measured ratio 0.44 and at an assumed 0.30)

| What is uploaded | Compact | Compressed |
|---|---|---|
| Whole lived-in v6 today | 29 KB | 9 to 13 KB |
| Whole cap-filled v6 today | 110 KB | 33 to 48 KB: over 32 KB before UPDATE 40 adds anything |
| Whole lived-in profile after UPDATE 40 | 81 KB | 24 to 36 KB |
| Progression subset, slim weapon records (no friends cache, ledger, recent squad, custom cards, session, history) | 51 KB | 15 to 22 KB |
| The same with full weapon records | 68 KB | 20 to 30 KB |
| 50 own-level reports | 131 KB | not a candidate |

At the 5000-player cap (friends.json `players_max`): 32 KB each = 156 MB; own-level history each = 640 MB.

### 7.4 The calls

| # | Call | Options | Recommendation and one reason |
|---|---|---|---|
| 1 | What "a full after-action report" stores | L1 own; L2 what the screen showed; L3 everything | **L2 plus the host's row for every player, with the still file names; no film prompt, no raw stats.** It redraws the screen the player saw, and the prompt is already in the moments folder. |
| 2 | Where the 50 live | in the profile; one sibling file; a folder of 50 files | **One sibling file, path derived from `ProfileSave.path`.** It follows the profile through the one seam every test, `_qa_` profile and the headless guard already use, and keeps 0.4 to 0.7 MB out of every profile save. |
| 3 | How it is written | indented like the profile; compact | **Compact, `{"v": 1, "matches": [newest first]}`, temp file then rename, no `.bak` rotation.** Compact is 40 percent smaller and nobody hand-edits it; a damaged file starts empty and says so. |
| 4 | Per-record ceiling | none; a byte ceiling with a fixed cut order | **16 KB compact a record; over it, cut other players' string lists to counts first.** It bounds the file at 0.8 MB whatever a peer sends (hazard 7). |
| 5 | Two writes or one | once in `finish_match`; once when the screen closes; both | **Both (5.2, 5.3).** The first survives a crash or a quit; only the second can hold the other columns and the stills (section 3). |
| 6 | Stills for 50 | keep 20; raise `keep_matches` to 50 | **Keep 20 and let older reports show without stills** until the disk cost is measured; the strip already hides missing files. |
| 7 | Export | profile only; profile plus history | **Profile only.** The history holds other people's names (hazard 8) and can push the file toward the 2 MB cap (hazard 2). |
| 8 | Import | history stays; history is set aside | **It stays, labelled as this PC's matches.** A report describes matches played on this machine, and no merge rule is needed. |
| 9 | Version steps (Contradiction 9) | (a) one step to 7 that fills every block inside `_migrate_to_7`; (b) one step per merged section; (c) one step to 7 with the first section, every block's shaper called from `migrate()`'s unconditional tail and from its accessor, each block carrying its own `"v"` | **(c).** (a) fails exactly as the critic says: a v7 file saved after A5 never gets A1's block (PS:237 pattern, PS:581). (b) works on the way up but does not repair a file an older build has written (hazard 11). The tail runs on every load at any version (PS:239 is the precedent, and `custom_cosmetics` was added with no step at all, custom_cards.gd:16), so it covers both, with one edit of PS:8 instead of nine. |
| 10 | Per-weapon record shape | full tables per map and boss; slim counts | **Slim.** It is 30 KB smaller, and the per-map and per-boss story can be told from engraving marks earned at the moment of the deed. |
| 11 | "Announced once" store | unseen queue, capped; seen-set of everything | **Unseen queue, capped at 64, oldest dropped as shown.** 2 KB against 20 KB, and nothing to backfill for a migrated save (a seen-set would announce 700 old unlocks at once). |
| 12 | Best runs | read from the ring; own block in the profile | **Own block.** A best run from match 51 would otherwise disappear, and the fallen tags and boards need it in the synced part. |
| 13 | What the cloud holds (Contradiction 8) | whole blob; progression subset | **Subset.** The whole profile can already pass 32 KB compressed today (7.3) because of the friends cache and the ledger, which are caches and logs, not progress. |
| 14 | How the cloud cap is expressed | 32 KB of client-compressed bytes; a limit on the JSON text length | **A text-length limit of 96 KB on a jsonb column** (twice the modelled subset). The service can then check keys and numbers; whether the client can gzip on the web build is not verified. Worst case 5000 x 96 KB = 469 MB before the database's own compression, so pair it with question 9.3. |
| 15 | History in the cloud | yes; no | **No.** 640 MB at the player cap (7.3), and it holds other players' names. |

## 8. Tests and smokes (what covers this area now; what new ones the order needs here)

Covering this area now: test_profile_v4.gd (6: v3 fixture, nothing lost, defaults, idempotent), test_profile_backup.gd (18: rotation, corrupt main, export and import round trip, 2 MB refusal at :211-215, the Settings flow), test_u28_profile_guard.gd (2), test_playtime.gd (2), test_u30_store.gd:310-339 and test_u30_friends.gd:1044-1060 (the v5 and v6 steps), test_after_action (trim, awards, fill; not re-read), launcher/tests/playtime.js. Nothing measures a profile's size or a save's duration. No v6 fixture exists.

New ones the order needs here:

| Kind | What |
|---|---|
| unit | the record builder: own level from a `last_summary`; columns added; a record over the ceiling is cut in the fixed order; NaN, negatives, floats and over-long text are clamped; unknown keys of the host dictionary are dropped |
| unit | the ring: 51 pushes keep 50, newest first; a patch finds its record by id; a damaged file loads as empty and the next write succeeds |
| unit | the guard, in the shape of test_u28_profile_guard.gd: with the real path put back in a headless run, the history is written beside the headless profile and the real history file's modified time does not change |
| unit | a tracked match writes one record; a practice match, a no-progress map and Easter Egg Mode write none; a Classic Rules match writes one with its flag |
| unit | size budget: a profile with every new block filled to its cap stays under a stated figure (for example 320 KB indented) and its export passes `read_import`; 50 records at the ceiling stay under 0.8 MB |
| unit | "a save migrated": a v6 fixture (synthesized: `migrate(profile_v3.json)` plus filled v4/v5/v6 blocks, a blank secret, the ad hoc keys of profile_save.md:101) reaches the new version with every v6 value unchanged, run twice |
| unit | a newer file through older eyes and back: a file with the new blocks, loaded and saved by code that ignores them with only the old totals advanced, then loaded again: the tail shaper leaves every block valid and no remainder negative |
| unit | export holds no history; import leaves the history file as it was |
| update | test_u30_store.gd:315-316, :326-327 (version and key-count pins) in the first section that adds a key |
| smoke | solo match on the first map with a `_qa_` profile: finish, reopen the Service Record, open the stored report, the numbers equal the live screen's `shown_summaries` |
| smoke | two-peer (extend smoke_webrtc): each peer's history holds one record with both columns after the screen closes |
| perf | one timed `save_profile` of the cap-filled profile and one history write at 0.8 MB on the min-spec profile, logged in the morning report (not measured by this audit) |
| launcher | the summary fields read from a profile with and without the new blocks; a missing history file changes nothing |

## 9. Open questions for the lead

1. Is "a full after-action report" satisfied by what the screen showed (7.4 call 1), or does the owner expect every stat of section A5 per player per match (L3, about 1.7 times larger)?
2. A campaign run is several `finish_match` calls. One history entry per map, or one per run?
3. Is the 5000-player cap still the planning figure? It decides whether any per-player cloud document larger than about 32 KB fits the free database.
4. May `keep_matches` rise to 50 so every stored report keeps its stills, once the disk cost of a match's stills has been measured?
5. Who owns the per-weapon record and the best-runs block? No first-round reader did (weapons_core.md:180; online_friends_supabase.md:361), and both must be in the save design before A5 is built.
6. The second write hangs off `AfterAction._exit_tree`. Is a hook in the screen acceptable, or should the screen hand its `shown_summaries` to `ProfileSave` through a call so the UI holds no save logic?
7. Should the installed game be rebuilt from `master` after the first section merges? Until then it is the "older build" of hazard 11 writing to the same folder.
