# UPDATE 40 audit: the player profile and how it is saved

Read-only audit of checkout `.wt/u40-00` (branch `u40-00`, tip `cfb03e510`). Paths are relative to the checkout root.
`PS` = `gravelight/autoload/profile_save.gd`. Nothing was run (no Godot, no tests); every claim is from reading.

## 1. Files read (path, lines)

| File | Lines | How read |
|---|---|---|
| docs/work_orders/UPDATE_40.md | 196 | whole |
| project.godot | 123 | whole |
| gravelight/autoload/profile_save.gd | 2317 | whole |
| core/save_profile.gd | 90 | whole |
| gravelight/progression/store_wallet.gd | 174 | whole |
| gravelight/progression/local_store_backend.gd | 159 | whole |
| gravelight/progression/store_backend.gd | 117 | whole |
| gravelight/autoload/game_state.gd | 341 | whole |
| docs/u22/t298_profile_sync.md | 52 | whole |
| gravelight/tests/unit/test_profile.gd / test_profile_v4.gd / test_playtime.gd / test_u28_profile_guard.gd | 24 / 74 / 35 / 36 | whole |
| gravelight/tools_src/smoke_playtime.gd | 60 | whole |
| launcher/src/playtime.js | 21 | whole |
| gravelight/world/web_profile.gd | 169 | whole (a render profile for the browser, NOT a save; unrelated to this area) |
| gravelight/net/friends_rules.gd | 389 | 128-215 + outline |
| gravelight/net/friends_service.gd | 969 | 95-160, 195-232 + grep |
| gravelight/net/player_identity.gd | 399 | 1-100, 121-146 + outline |
| gravelight/autoload/net.gd | 1622 | 828-900 + grep (identity, ProfileSave, classic_rules) |
| supabase/migrations/0004_friends.sql | 894 | 1-60, 269-292 + outline of tables / functions |
| docs/gravelight/MULTIPLAYER_PROGRESSION.md | 386 | 97-145 (section 4) |
| docs/DECISIONS.md | - | line 1341 (T-389) only |
| docs/ONLINE.md | 305 | 155-170 + headings |
| data/gravelight/progression.json | 797 | top-level keys and values by script; line numbers by grep |
| gravelight/tests/unit/test_profile_backup.gd | 351 | function list only |
| gravelight/tests/fixtures/profile_v3.json | 338 | top-level keys + `stats` |
| gravelight/ui/after_action.gd | 773 | 31-34, 116-156 |
| launcher/main.js | - | 18-28, 84-92, 204 |
| perk_manager.gd 687-710, bank_account.gd 78-92, custom_cards.gd 310-322, match_moments.gd 74-86, lobby_service.gd / quest_manager.gd / menu_stats.gd (grep hits) | - | parts |
| `git show --stat 79828d553`, `git show e1bc34da7 / c3fa6f83d -- PS`, `git log` on PS and master | - | read-only git |

## 2. What exists today

### 2.1 Two profile autoloads, both live

| Autoload | Script | File on disk | Version | Used by this mode? |
|---|---|---|---|---|
| `SaveProfile` (project.godot:27) | core/save_profile.gd | `user://profile.json` (core/save_profile.gd:6) | `VERSION = 1`, one migration 0->1 (:7-12, :75-79) | Only two readers: `core/game.gd:23` (`doc.input_overrides` -> InputSetup) and `gravelight/world/perk_machine.gd:737-741` (`doc.unlocks` has `fp_ch5_done`). No caller of `SaveProfile.save_profile()` found outside core. Its `gravelight` sub-block (:27-28) is dead: nothing in gravelight/ reads it. Loads at boot with NO headless guard (:18-19). |
| `ProfileSave` (project.godot:32) | gravelight/autoload/profile_save.gd | `user://gravelight_profile.json` (PS:7) | `CURRENT_VERSION = 6` (PS:8) | THE profile of Claude Zombies. 460 `.gd` files reference it. Everything below is this one. |

`user://` is a custom dir: `config/custom_user_dir_name="Godot/app_userdata/TERMS & CONDITIONS"` (macOS: `.../CLAUDE ZOMBIES`), project.godot:10-13. Every checkout, the installed game and the launcher share that one folder.

### 2.2 Files ProfileSave writes

| File | When | Evidence |
|---|---|---|
| `gravelight_profile.json` | every `save_profile()`: temp file then `DirAccess.rename_absolute` | PS:557-573 |
| `.tmp` | the temp file of a save | PS:562 |
| `.bak1` `.bak2` `.bak3` | rotated before each save, only if the current main file parses (`BACKUPS = 3`) | PS:11, 358-367 |
| `.corrupt` | copy of a main file that did not parse at load | PS:326 |
| `.pre_import` | copy of the profile before an import replaces it | PS:501 |
| `user://exports/gravelight_profile_<stamp>.json` | Export: `{"gravelight_profile_export": 1, "exported", "profile"}`; friends secret stripped via `FriendsRules.export_view` | PS:12-14, 374-394; friends_rules.gd:175-189 |
| `user://_headless_profile.json` | the profile of every run with no window (T-389) | PS:22, 71-72 |

JSON is written indented (`JSON.stringify(profile, "  ")`, PS:567). After a save `Net.invalidate_identity()` runs (PS:577).

### 2.3 Versions and migrations (`static func migrate`, PS:221-240)

| Step | What it does | Lines |
|---|---|---|
| v<1 | `new_profile()` merged under the old data, version 1 | 223-228 |
| ->2 `_migrate_to_2` | fills EVERY key `new_profile()` has that is missing; `xp_lifetime >= xp`; stat keys; dossiers as ints | 244-261 |
| ->3 `_migrate_to_3` | `muster` per survivor `{pistol: "m1911", habits: []}` | 265-272 |
| ->4 `_migrate_to_4` | `v4_defaults()` keys, append-only, one level of sub-keys filled | 278-288 |
| ->5 `_migrate_to_5` | `FriendsRules.ensure(data)` (the `friends` block) | 294-298 |
| ->6 `_migrate_to_6` | `StoreWallet.shape(data)` (the `store` block) | 306-309 |
| always | `playtime_seconds = play_seconds(...)` (missing or malformed -> 0.0); no version bump was made for it | 239, 130-133 |

All steps are `static` and pure except for reading data tables through the helper classes. `load_profile()` does NOT refuse a file whose version is above `CURRENT_VERSION` (PS:322-325: it migrates, which is a no-op); `read_import` does refuse it (PS:442-443). `_ensure_shape()` re-migrates only when `version < CURRENT_VERSION` or `challenges` is missing (PS:580-582).

### 2.4 The document: keys in `new_profile()` (PS:160-178, type-checked by `shape_error`, PS:458-480)

| Key | Blank value | Meaning |
|---|---|---|
| `version` | 6 | schema version |
| `playtime_seconds` | 0.0 | active match seconds, all maps together (commit 79828d553) |
| `xp`, `xp_lifetime`, `rank`, `prestige` | 0, 0, 1, 0 | rank XP (reset by prestige), lifetime XP, cached rank, Commendations |
| `dossiers` | `{dutch:0, peg:0, deacon:0, wren:0}` | XP per survivor |
| `weapon_kills` | `{}` | base weapon id (`_up` stripped, PS:808-809) -> kills |
| `maps_unlocked` | `["map00_crossroads"]` | |
| `best_round` | `{}` | map id -> best round (no solo / squad split) |
| `intel` | `[]` | Archive ids found |
| `stats` | `{matches, kills, headshots, downs, revives, eggs, scrip, rounds, boards, doors}` all 0 (PS:215-217) | career totals |
| `egg_rewards` | `{}` | main-egg quest id -> true |
| `unlocked` | `[]` | every cosmetic id granted |
| `equipped` | `{calling_card:"", emblem:"", cap_style:"", menu_theme:""}` | |
| `challenges`, `challenge_career`, `challenges_done` | `{}`, `{}`, `[]` | per-map active list, career counters, finished ids |
| `muster` | per survivor `{pistol:"m1911", habits:[]}` | the existing pre-match loadout (sidearm + Field Habits) |
| v4 (PS:182-204) `card`, `outfits`, `weapon_cosmetics`, `gestures`, `chalk`, `quick_chat`, `medals`, `veteran_xp`, `tokens`, `deployment`, `map_mastery`, `weapon_xp`, `weapon_challenges`, `challenge_board`, `recent_squad`, `records_opt_in` | see MULTIPLAYER_PROGRESSION.md:104-121 | `weapon_xp` = base weapon id -> XP (weapon levels already exist: max 30, progression.json:640); `medals` = id -> count; `records_opt_in: false` is written but read nowhere |
| v5 `friends` | `{id, code, secret, move, move_arm, move_secret, settings:{online:true, appear_offline:false, open_join:true}, cache:{friends, incoming, outgoing, blocked, at}}` | friends_rules.gd:140-143 |
| v6 `store` | `{wallet:0, owned:[], ledger:[], grant_done:false, earned:0, spent:0, last_earn_day:""}` | store_wallet.gd:25-26 (Coupons) |

Keys written ad hoc, NOT in `new_profile()` (so never type-checked on import, no default, no migration):
`eggs_done` (PS:1702-1705), `endings_seen`, `fernflug_beaten` (PS:518-523), `watch_book` (slender_encounter.gd), `bank` `{balance, deposited, withdrawn, interest}` (bank_account.gd:82-85), `perk_mastery` perk id -> points (perk_manager.gd:689-698), `citations`, `hints_seen`, `cutscenes_seen`, `prologue_seen`, `seen_kuendigung`, `seen_london_window`, `slip_bag`, `display_name`, `online_session` `{code, token, dropped_at}` (lobby_service.gd:872-884), `custom_cosmetics` `{next, items}` (custom_cards.gd:27, 228-229), plus list keys named by quest data (quest_manager.gd:1025-1029, 1165-1169). The v3 fixture also holds `calling_cards`, `companion_jakub`, `dossier_pages`, `stencil_hint_shown`.

### 2.5 Runtime state and API

- State: `profile`, `path`, `load_note`, `cur_match`, `last_summary`, `practice`, `squad_totals`, `clock_override`, `today_override`, `live_banner`, `medal_judge` (PS:17-67). Signals `medal_awarded(pid, medal_id)`, `rank_up_live(level, veteran)` (PS:51, 53).
- `cur_match` shape (PS:1498-1510): `active, map, character, xp, kills, headshots, revives, weapon_kills, perks, doors, special, special_damage, challenge_progress, challenges, unlocks, weapon_xp, weapon_ch, medals, squad_start, live_rank, live_veteran, bp, touched, downed, purchased, jumped, round_from, round_hi, unpaid` (+ `snap`).
- `last_summary` shape (PS:1807-1823): `xp, rank_before/after, progress_before/after, rank_ups, prestige, challenges, unlocks, character, dossier_before/after, base_xp, squad_bonus_pct, squad_bonus_xp, same_squad, squad_others, veteran_before/after, medals, weapon_levels, camos, map_medals, cosmetics, tokens, deployment, challenge_progress, squad_orders, coupons`. It is overwritten by the next match; nothing keeps a history.
- Save / load: `load_profile`, `save_profile`, `parse_profile_text`, `backup_path`, `export_profile`, `newest_export`, `read_import`, `shape_error`, `import_summary`, `import_profile`, `is_headless_run` (PS:315-577).
- Tuning: `data/gravelight/progression.json` `rank_curve {base 800, linear 120, quad 6, max_rank 60}` (:3), `max_prestige 10` (:9), `xp {kill 10, headshot_kill 15, round_mult 50, revive 100, door 25, egg_step 500, egg_complete 10000, intel 150}` (:10), `playtime_checkpoint_seconds 120` (:20), `no_progress_maps ["test_range","test_gym"]` (:21), `weapon_levels {xp_kill 10, xp_headshot 15, base 500, linear 150, max_level 30}` (:640), `veteran {xp_per_level 20000, max_level 1000, milestone_every 25}` (:551), `squad_xp {per_other_human_pct 5, cap_pct 15, same_squad_pct 10}` (:634).

### 2.6 Playtime (commit 79828d553 + c3fa6f83d)

- `_process` (PS:148-152): the clock runs only while `GameState.phase == PLAYING`, not `practice`, `_tracked()`, `path != HEADLESS_PATH`, the current scene is a `MapRoot`, and it has no `ArrivalFade` node (loading / shader warm-up excluded).
- `_advance_playtime(now_ms, playing)` (PS:136-145): monotonic `Time.get_ticks_msec()`, adds to `profile.playtime_seconds`, saves when `_unsaved_play_ms >= playtime_checkpoint_seconds * 1000`.
- Pause resets the tick (`_notification`, PS:120-122); `_exit_tree` flushes unsaved time (PS:125-127); `load_profile`, `_on_match_started`, `finish_match` reset the tick.
- Launcher: `launcher/src/playtime.js:7-19` reads top-level `playtime_seconds` from `gravelight_profile.json` next to the graphics settings file; `launcher/main.js:27, 84-92, 204` watches the file every 4 s and serves `getPlaytime`. One total only: no per-map, per-character or per-mode time anywhere.

## 3. How it is wired

**Load.** `ProfileSave._ready` (PS:70-117): headless -> `path = HEADLESS_PATH`; loads progression / dossier / intel tables; `load_profile()`; makes 32 GLBus connections (PS:85-117).

**During a match.** `GLBus.match_started` -> `_on_match_started` (PS:1489-1517) builds `cur_match`; sets `practice` when the map is in `no_progress_maps`, `EggMode.on()`, `GLFeel.deviates()` or an online Cheats lobby (PS:1497). Event handlers add to `cur_match` only for `by_player == local_id()` (`Net.local_player_id()`, PS:1436-1437), e.g. kills PS:1529-1553. Nothing reaches `profile` until the commit, except: map unlocks (PS:593-602), `eggs_done` / `egg_rewards` (PS:1698-1719), intel, endings, medals' counts (PS:2185-2186), and the playtime checkpoint.

**Commit.** `finish_match()` (PS:1729-1826) runs from `GLBus.game_over` (PS:1722-1723), from `_process` when the phase goes back to MENU with a match open (PS:154-155), and from the next `match_started` (PS:1491-1492). It adds stats, weapon kills / XP / challenge counters, applies XP with the Squad Bonus, dossier XP, the Deployment, pays Coupons through `StoreBackend.current().pay_match` (PS:1806), fills `last_summary`, then `save_profile()`.

**Other save points** (callers of `ProfileSave.save_profile()` outside tests and tools, 20 scripts): bank_account.gd (6), quest_manager.gd (5), lobby_service.gd (4), menu_store / menu_squad_editor / menu_card_editor / cinema_theatre / local_store_backend (2 each), and one each in jet_flight, jet_controls_mod, jakub_companion, first_hints, citations, m1911_kit, menu_cosmetics, menu_challenges, lazarus_cinema, rocket_jump, muster, friends_service. Several fire in the middle of a match.

**Authority.** Each peer credits ITS OWN profile from events it hears ("host detects, everyone shows, each peer credits itself", MULTIPLAYER_PROGRESSION.md section 6). Host-judged pieces: medals (`MedalJudge` on the authority -> `Net.send_medal` -> `_rpc_medal` -> `receive_medal`, PS:2168-2173; net.gd:833-838) and Squad Order totals (`squad_state` / `squad_apply`, clamped 0..1000000, PS:1340-1356). The After-Action summary goes client -> host -> everyone through `Net.send_summary` / `_rpc_summary` / `_rpc_summaries`, trimmed and capped by `AfterAction.trim_summary` (net.gd:843-880; after_action.gd:116-156). Nothing verifies a profile: the file is trusted (local_store_backend.gd:7-9, docs/ONLINE.md:155-170, docs/STORE.md:107).

**What other players see.** `PlayerIdentity.build_local()` (player_identity.gd:53-94) builds a blob (cap 4096 bytes) from the profile: tag, friend code, rank, prestige, veteran, card, outfits, weapon cosmetics + tally, gestures, chalk, quick chat. The host sanitizes it into `Net.roster[pid].identity`; `Net.identity(pid)` is the only reader (net.gd:798-813). Stat showcase numbers come from `profile.stats` / `best_round` (player_identity.gd:123-144).

**Cloud.** There is NO profile storage in the cloud and NO account. The only online identity is `profile.friends.id` (uuid) + `secret` (256-bit, made locally), registered in `public.friend_players`, which keeps the secret's hash; every RPC is a SECURITY DEFINER function that checks it (`friends_auth`, 0004_friends.sql:269-290; security model :12-36). `friend_players` holds name, card (<= 600 bytes), status, map, round, players, slots, lobby, hidden (:41-59). Moving a profile between PCs is the export file + a one-use `move` ticket (friends_rules.gd:170-200; friends_service.gd:441-504). `supabase/migrations/` holds 0001, 0003, 0004, 0005 only.

**Classic Rules.** PS has zero references to `classic_rules`: a Classic Rules match records XP and stats exactly like any other. The setting is `GLSettings.values.classic_rules` (settings.gd:91; `GameState.traits_enabled()`, game_state.gd:200-201); online the host's lobby value replaces it for the match (net.gd:1245-1248).

**Test and headless seams.**
- T-389 guard (DECISIONS.md:1341): `is_headless_run()` = `DisplayServer.get_name() == "headless"` (PS:553-554); `_ready` starts on `HEADLESS_PATH` (PS:71-72); `save_profile` turns a headless save to `PATH` away with a warning (PS:558-561). Pinned by test_u28_profile_guard.gd.
- Convention: a test or tool sets `ProfileSave.path = "user://_qa_<name>.json"` (281 uses), `_test_` (28), `_shots_` (16), then `ProfileSave.profile = ProfileSave.new_profile()`. 35 test files and 310 tools_src files do it.
- Other code keys off the same rule "windowed AND `path == PATH`": `CustomCards.dir()` (custom_cards.gd:314-319), `MatchMoments.default_root()` (match_moments.gd:79-82), `StoreCatalog` `--store-dev` (store_catalog.gd:81), FriendsService never calls the live service headless (friends_service.gd:203-204).
- Pure seams to copy: `StoreWallet` (works on a dictionary handed in), `FriendsRules.ensure`, `StoreBackend.use(double)` (store_backend.gd:27-35), `LocalStoreBackend.now_override / date_override / save_after`, `ProfileSave.clock_override / today_override`.
- No command-line switch selects a profile for a windowed run (grep `--profile` finds only unrelated tool flags).

## 4. The work order against what exists

| Clause | Exists? | Evidence | What must be added |
|---|---|---|---|
| A5 time played: total | Yes | PS:136-152, `playtime_seconds` | nothing |
| A5 time per map / character / mode | No | one float only | per-map, per-character, per-mode seconds; `_advance_playtime` knows `cur_match.map` / `.character` already. Practice matches and the range are not counted today (PS:149) |
| A5 kills total, headshots | Yes (local player) | PS:1757-1758 from `cur_match` | nothing |
| A5 kills by weapon | Yes | `weapon_kills`, PS:1765-1767 | `_up` variants fold into the base id; fine |
| A5 kills by enemy type, by boss | No | `_on_enemy_killed` ignores `_enemy_id` (PS:1529) | counters keyed by enemy id; a boss list |
| A5 melee / explosive / vehicle kills | No in profile | `GameState.stats.melee_kills` is match-wide (game_state.gd:309-310) | per-player counters; explosive and vehicle need a kill-source tag (not verified whether the signal carries one) |
| A5 accuracy, damage dealt / taken, deaths | No | no shots-fired / hit counter in PS; `player_damaged` amount is read only as a flag (PS:1611-1613) | new counters and their event sources |
| A5 downs, revives | Partly | revives local (PS:1760); downs = `GameState.stats.downs` = the whole squad incl. bots (PS:1759; game_state.gd:330-332) | per-player source (`GameState.player_stats[pid]`, game_state.gd:292-300) |
| A5 highest round per map, solo and squad | Partly | `best_round[map]`, no split (PS:1740-1742) | `solo` / `squad` split; old values cannot be split |
| A5 rounds, matches | Yes | PS:1756, 1762 | a campaign counts one match per map (match_started per map) |
| A5 Scrip earned / spent, doors, perks bought, crate pulls, Crucible uses | Partly | `stats.scrip` and `stats.doors` are squad-wide totals (PS:1761, 1764); the rest only feed challenges (PS:1647-1695) | per-player earned; spent, perks, crate, Crucible counters |
| A5 egg steps / completions with best times | Partly | `eggs_done`, `egg_rewards`, `stats.eggs` (main eggs only, PS:1715); no times, no step counts | per-quest steps, completions, best time (`GameState.elapsed_seconds()`, game_state.gd:277) |
| A5 vehicles, consumables | No | nothing in PS | new blocks |
| A5 challenges and medals earned | Yes | `challenges_done`, `challenge_board`, `medals` | nothing |
| A5 match history, last 50 with full report | No | `last_summary` is overwritten each match | a capped list of per-match records (see section 7) |
| A5 launcher: hours and a short summary | Hours only | launcher/src/playtime.js | a few more top-level fields the launcher reads |
| A5 stats recorded by host / server, sanity limits | No | self-credit; clamps exist only for summaries and squad totals | a host-authored per-player block at match end + limits in a data file |
| A6 saves locally | Yes | atomic write, 3 backups, corrupt-file recovery | nothing |
| A6 syncs to the cloud when signed in | No | no table, no RPC, no account | a store keyed by `friend_players.id`, RPCs that check the secret, a client queue |
| A6 offline never loses progress | Locally yes | saves are local first | a merge rule and a "dirty since last sync" marker |
| A6 version the save, migrate old saves | Yes | v1..v6 chain | step(s) from 6 upward, append-only |
| section 10: a save migrated from the old version | Pattern exists | test_profile_v4.gd with a real v3 fixture | a v6 fixture and its test (no v6 fixture exists) |
| section 12: "Max-level test profile", "New-player test profile" buttons | No seam | no profile switch for a windowed run | a start argument that names a `_qa_` profile before `load_profile()` |

## 5. Extension points

1. **New data: one new top-level block per feature, each with a pure shaper.** Copy `StoreWallet` (`KEY`, `defaults()`, `profile_defaults()`, `shape(prof)`) or `FriendsRules.ensure`. Add it to the `.merged(...)` chain in `new_profile()` (PS:178) so `shape_error` type-checks it on import for free, and add `_migrate_to_N` that only calls the shaper (PS:306-309 is the model). Leave the flat `stats` keys as they are: `menu_stats.gd:39`, `PlayerIdentity.showcase_values` (player_identity.gd:127-143), `StoreWallet.grant_once` (store_wallet.gd:170-171), `import_summary` (PS:484-490) and old builds read them.
2. **Counting:** add fields to the `cur_match` literal (PS:1498-1510), bump them in the existing handlers (PS:1529-1719) or new GLBus connections in `_ready`, and commit them in `finish_match` next to PS:1755-1768. `_weapon_kill` / `_commit_weapons` (PS:1569-1579, 1831-1847) is the model for a per-key table held for the match and added at the end.
3. **Per-player numbers from the host:** `GameState.player_stats[pid]` already has kills, headshots, marke_kills, scrip, downs, revives, doors, boards per player (game_state.gd:29-31, 292-341) and reaches the game-over stats as `st["players"]` (map_root.gd:588). Whether a client's copy matches the host's: not verified.
4. **Match history:** build the record in `finish_match` right after `last_summary` is filled (PS:1807-1823), inside the tracked branch only (the untracked branch returns at PS:1744-1751).
5. **Playtime split:** inside `_advance_playtime` (PS:136-145); it already runs only in a tracked match.
6. **Cloud sync:** a `ProfileSync` seam shaped like `StoreBackend` (`current()` / `use()`), a local no-op default, a mock for tests, a Supabase backend that reuses `friends.id` + `secret` (`FriendsService._auth`, friends_service.gd:224-227) and the mock / headless rule at friends_service.gd:199-206. Trigger after `save_profile()` succeeds (PS:574-577) through a debounced flag, never inside the save.
7. **Secrets:** anything new that proves identity must be blanked in `FriendsRules.export_view` (friends_rules.gd:175-189) and handled in `keep_own_secret` (:193-200).
8. **Launcher summary:** extend `launcher/src/playtime.js` `load()`; it already parses the whole file.
9. **Test profile switch:** in `ProfileSave._ready` before `load_profile()` (PS:71-84), next to the T-389 line.
10. **Sanity limits:** `AfterAction.cfg()` caps (`int_max`, `list_max`, `level_max`, `rank_max`, `summary_max_bytes`; after_action.gd:63-71, 124-131) are the existing data-driven pattern.

## 6. Hazards

| # | Hazard | Detail |
|---|---|---|
| 1 | **The real save** | Only a headless run is protected (PS:71-72, 558-561). Off-screen RENDERED runs are approved by the order and are not headless: any rendered tool, capture or smoke that does not set `ProfileSave.path` writes the owner's `gravelight_profile.json`. Three tools_src scripts use ProfileSave without setting a path: `shots_zombie_terror.gd`, `smoke_map04b_world.gd`, `smoke_sail.gd` (whether they write: not verified). New files (history, sync queue) must derive their path from `ProfileSave.path`, or they escape the guard. |
| 2 | **Shared user folder, mixed versions** | The installed game, the launcher, the other live session and this branch all open the same file (project.godot:12). A v7 file WILL be opened by v6 code: `load_profile` accepts it (PS:322-325) and v6 code keeps unknown keys and writes the file back. So every step must be append-only; renaming or restructuring an existing key breaks the older builds silently. An older build's `read_import` refuses a newer file (PS:442). |
| 3 | **`_migrate_to_2` copies all of `new_profile()`** | PS:245-248: a v1 file gets every current default, including future v7 blocks, before the v7 step runs. Steps must be idempotent (shaper style). |
| 4 | **No refill without a version bump** | `_ensure_shape` only acts below `CURRENT_VERSION` (PS:580-582). A sub-key added later inside an existing block is filled only if every reader goes through a shaper. Sections merge to master one by one, so a profile saved by a half-finished master must still migrate cleanly. |
| 5 | **JSON numbers come back as floats** | store_wallet.gd:43-44; the v3 fixture has `eggs: 0.0`. Every new counter needs `int()` on read and a shaper that repairs types. |
| 6 | **Old stats are not per-player** | `stats.downs`, `scrip`, `boards`, `doors` are squad-wide incl. bots since they were added (PS:1759-1764); the fixture shows `downs 1766`, `boards 36782` over 656 matches. No migration can split them; a compare-with-friend screen that uses them compares apples with oranges. |
| 7 | **Save cost on the game thread** | Each save parses the whole current file (rotation check PS:359), stringifies, writes, copies and renames, synchronously, then clears the identity cache (PS:577). It fires mid-match from about 20 scripts plus every 120 s. Detailed tables and 50 after-action reports inside this file make every one of those hitches bigger. Import refuses files of 2 MB or more (PS:15, 426). |
| 8 | **Identity size** | `PlayerIdentity.SIZE_CAP = 4096`; the host drops an oversized blob. `friend_players.card` is capped at 600 bytes. Stats do not belong in either. |
| 9 | **Net authority** | Profiles are self-credited and unverified. Anything shown to others (leaderboards, compare, fallen tags) built from the local file can be forged by editing JSON. The order wants host-recorded stats; in solo the "host" is the same PC, so a global board can never be fully trusted without a server-side rule. |
| 10 | **Import vs sync** | `import_profile` replaces the whole profile (PS:496-511). With a cloud copy, an import of an old export must not be undone by the next sync, and must not push inflated numbers to a board. |
| 11 | **Web build** | PS has no web-specific code. On the web `is_headless_run()` is false, so the path is `PATH`. Whether `DirAccess.rename_absolute` / `copy_absolute` with `ProjectSettings.globalize_path("user://...")` and the 5 files per save persist in the browser: not verified. `_exit_tree` (PS:125-127) is not guaranteed on a closed tab, so up to 120 s of playtime can be lost there. |
| 12 | **Practice gating** | New stats must respect `_tracked()` / `practice` (PS:1440-1441, 1497), or the range, Easter Egg Mode, tuned-feel and Cheats lobbies leak into the record. `mark_unpaid` (PS:1455-1457) is a third state: XP counts, Coupons do not. |
| 13 | **finish_match runs from three places** | game over, MENU phase in `_process`, next match start. A history append or sync trigger must sit in the tracked branch, once. |
| 14 | **UPDATE 39** | UPDATE 39 edited PS (commit e1bc34da7: `front_inn` / `front_valley` always unlocked, PS:588-589). Keep those lines. PS is not on the order's keep-out list, but `main_eggs`, `map_unlock_rounds` and `map_mastery` in progression.json name maps and quests the joined map and the eggs own; this area needs no edit there. Nothing here needs the bell egg, perk_layout.json or the flight code. |
| 15 | **Local `master` has moved** | `git merge-base HEAD master` = `cfb03e510` = this checkout's tip; local `master` is `f2ad7d82f` "Merge One Front and Ethan's Crossroads playtest fixes into master" (2026-12-17 21:44), 7 commits ahead. None of the 7 touch PS, gravelight/progression, gravelight/net, progression.json, supabase or the launcher's playtime reader (`git diff --stat HEAD master` on those paths is empty). The brief's "UPDATE 39 is not merged" may be out of date. |
| 16 | **Live Supabase** | The repo and the SQL are public (0004_friends.sql:12); only the anon key is in the client. Applying a migration is an owner step; unattended runs can only prove the sync against a mock. |
| 17 | **`core/save_profile.gd`** | Reads `user://profile.json` at boot even headless (core/save_profile.gd:18-19); read-only in practice. Do not extend it: its `gravelight` block is dead. |

## 7. "You decide" inputs

| # | Call | Options | Recommendation and one reason |
|---|---|---|---|
| 1 | Where the A5 stats live | (a) more flat keys in `stats`; (b) a new nested block in the same file; (c) a second file | (b) a new top-level block with its own shaper; flat `stats` untouched. Reason: older builds and the readers listed in 5.1 depend on the flat keys, and append-only is the only safe change in a shared folder. |
| 2 | Where the 50-match history lives | in the profile; or its own file next to it (path derived from `ProfileSave.path`) | Its own file. Reason: the profile is rewritten and re-parsed mid-match many times; 50 full reports there make every save slower and push toward the 2 MB import cap. |
| 3 | Version numbering | one jump 6->7 for all of UPDATE 40; or one step per merged section | One step per merged section, each a shaper call. Reason: the order merges each section to master separately, so intermediate saves exist. |
| 4 | Old squad-wide totals (downs, scrip, boards, doors) | keep adding to them; reinterpret them; freeze them and start per-player counters in the new block | Freeze as "legacy totals", count per-player in the new block from the new version on. Reason: they cannot be split and a friend comparison needs like-for-like numbers. |
| 5 | What "signed in" means | (a) the friends id + secret; (b) Supabase Auth with email; (c) wait for Steam | (a), behind a `ProfileSync` seam. Reason: it exists, needs no email (the order's privacy rule), and Steam can replace the backend later. |
| 6 | Conflict rule between PCs | last write wins; or merge field by field | Merge: counters and XP take the larger, lists union, flags OR, choices (equipped, loadouts) by newest `saved_at`. Reason: "offline never loses progress" fails under last-write-wins when two PCs both played. The Coupon wallet needs care (`wallet == earned - spent`, store_wallet.gd:15): see question 3. |
| 7 | What is uploaded | the whole profile blob; or a blob plus narrow stat rows | Both: a private, size-capped blob for the save, and small per-map rows for boards and compare. Reason: boards need indexed rows and must never expose the blob (friends cache, ledger, session token live in it). |
| 8 | Host-recorded stats | keep self-credit; or the host sends each player its block at match end and the client stores that, clamped | Host block, clamped by limits in a data file. Reason: the order asks for it and `GameState.player_stats` plus the summaries RPC pattern are already there. |
| 9 | Test profiles for the Play.bat buttons | overwrite the real save; or a start argument naming a `_qa_` profile | A start argument handled in `ProfileSave._ready`, with generated fixture profiles whose `friends.settings.online` is false. Reason: a windowed run otherwise writes the owner's save and registers a test player on the live friends service. |
| 10 | Classic Rules in the record | mix with normal matches; or tag each match and history row | Tag (`classic: true`) and keep one set of totals. Reason: rule 3 says stats and XP still record, and the tag lets a board filter later without a second schema. |
| 11 | Crash safety of a long match | commit only at match end (today); or checkpoint the match in progress | Keep the single commit, state the limit. Reason: `finish_match` computes the Squad Bonus, unlock diff and Coupons once from `cur_match`; a partial commit risks double credit. |

## 8. Tests and smokes

**Covering this area now** (test function counts from the files):

| File | Tests | Covers |
|---|---|---|
| gravelight/tests/unit/test_profile.gd | 2 | unversioned -> current; unlock + save / load round trip |
| test_profile_v4.gd | 6 | real v3 fixture -> nothing lost, v4 defaults, idempotent, append-only |
| test_profile_backup.gd | 18 | rotation, corrupt main -> bak1..3, export / import round trip, `.pre_import`, bad files refused, Settings > Profile flow, identity cache |
| test_playtime.gd | 2 | missing / malformed playtime; pause, checkpoint, exit flush |
| test_u28_profile_guard.gd | 2 | T-389: headless start path; a save to the real path is turned away |
| test_u30_store.gd / test_u30_store_pay.gd | 23 / 16 | v6 step, wallet, ledger, pay rules |
| test_u30_friends.gd | 58 | v5 step, secrets, export view, the SQL file's rules |
| test_progression.gd / test_progression_u22.gd | 12 / 27 | XP, rank, prestige, weapon levels, medals, Deployment, commit |
| test_muster.gd, test_player_identity.gd, test_u32_cards.gd | 18 / 15 / 19 | v2/v3 step, identity build and sanitize, custom cards in the profile |
| tests/unit/test_core.gd | - | the core `SaveProfile` |
| smokes: smoke_playtime, smoke_store, smoke_webrtc, smoke_range_sandbox | - | playtime on a real map; the store; both peers credit their own profile (medals, Squad Orders, recent squad); the range writes nothing |
| launcher/tests/playtime.js, launcher/tests/ui.js | - | the launcher's hours |

**New ones the order needs here:**
1. A v6 fixture (lived-in: bank, perk_mastery, store ledger, friends block with a blank secret, the ad hoc keys of 2.4) and `test_profile_v7`: nothing lost, new blocks at defaults, idempotent, run twice, and a v1 / v3 file still reaches the top version.
2. "A newer file through older eyes": a document with unknown blocks survives a load + save by code that ignores them (protects hazard 2).
3. Stats written and read back: unit (pure, per counter, practice match writes nothing, Classic Rules match does write) and a smoke on a real map with a `_qa_` profile.
4. History: capped at 50, newest first, survives a corrupt file, never written headless to a real path.
5. Guard test extended to every new file (same shape as test_u28_profile_guard.gd).
6. Sync: pure merge tests (two diverged documents, offline on both, an import in between), the queue while offline, a mock backend round trip; a test that reads the new SQL like test_u30_friends does (RLS on, no policy, no grant, a wrong secret refused, player A cannot write player B).
7. Export strips every new secret; import of a file with absurd numbers is clamped or refused.
8. Two-peer smoke: extend smoke_webrtc so host and client each end with their own host-recorded block in their own profile.
9. Launcher test for the summary fields; a missing or older file still shows hours.

## 9. Open questions for the lead

1. Local `master` (`f2ad7d82f`) already contains this checkout's tip and is 7 commits ahead. Should UPDATE 40 branch from `master` after all (order section 0, first bullet)?
2. Is "signed in" the friends id + secret (the only identity that exists), accepting that a lost profile file with no export loses the cloud copy too?
3. Coupons across two PCs: the wallet is `earned - spent` with a 100-line ledger. Merge by larger `earned` and larger `spent`, or keep the wallet local and out of sync? Either choice needs logging.
4. May the meaning of `stats.downs / scrip / boards / doors` change, or must they be frozen (decision 4)? The profile screen shows them today (menu_stats.gd:39).
5. Who owns the sync backend and SQL: this area or the friends (A6) area? They share `FriendsService._auth` and the rate-limit tables.
6. A real, scrubbed v6 profile for the fixture needs the owner (the real save must not be read by an unattended run). Is a synthesized one acceptable for section 10?
7. Global leaderboards from solo matches cannot be host-verified. Friends-only boards first, global behind limits and marked unverified?
8. Should time in the shooting range and Easter Egg Mode count as "time per mode"? Today no practice match counts at all (PS:149).
