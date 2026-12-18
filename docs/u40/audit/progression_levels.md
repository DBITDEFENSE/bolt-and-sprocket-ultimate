# UPDATE 40 audit: rank, XP, prestige, Veteran Levels, weapon levels, the Loadout, Classic Rules

Read-only audit of checkout `u40-00` at `cfb03e510`. Serves A1 (all), A2 (weapon levels only), rule 3 (Classic Rules).
Paths are relative to the checkout root. "nv" = not verified.

## 1. Files read (path, lines)

| File | Lines | How much |
|---|---|---|
| docs/work_orders/UPDATE_40.md | 196 | whole |
| gravelight/progression/progress_math.gd | 174 | whole |
| data/gravelight/progression.json | 797 | whole |
| gravelight/autoload/profile_save.gd | 2317 | whole |
| gravelight/player/muster.gd | 401 | whole |
| data/gravelight/muster.json | 54 | whole |
| gravelight/progression/deployment.gd | 162 | whole |
| gravelight/progression/store_armory.gd | 39 | whole |
| gravelight/ui/menu_muster.gd | 444 | whole |
| gravelight/ui/menu_stats.gd | 177 | whole |
| docs/gravelight/PROGRESSION.md / MULTIPLAYER_PROGRESSION.md | 103 / 386 | whole |
| docs/u22/t297_core.md / t299_progression.md | 12 / 45 | whole |
| data/settings_defaults.json | 40 | whole |
| data/gravelight/deployments.json | 446 | parsed by script (header, reward kinds), not line by line |
| gravelight/autoload/net.gd | 1622 | 134-142, 296-354, 566-580, 756-782, 1008-1028, 1225-1275, 1338-1358 |
| gravelight/weapons/weapon_holder.gd | 4310 | 150-215, 612-632, 664-678, 730-742, 1650-1664 |
| gravelight/maps/map_root.gd | 668 | 160-232, 400-432 |
| gravelight/autoload/perk_manager.gd | 1521 | 100-126, 150-190, 258-296, 350-372, 765-790, 815-832, 870-890 |
| gravelight/autoload/game_state.gd | 341 | 180-219 |
| gravelight/bots/bot_squad.gd / data/gravelight/bots.json | 1594 / 431 | 205-287, 372-380 / 1-40 |
| gravelight/weapons/m1911_kit.gd / weapon_kit.gd | 266 / nv | 1-40, 215-266 / 1-30 |
| gravelight/net/player_identity.gd | 399 | 52-66, 160-175, grep of rank / veteran |
| gravelight/ui/menu_lobby.gd / net/lobby_service.gd | 1141 / 884 | 690-760, 1056-1078 / 290-300, 598-612 |
| gravelight/ui/rank_up_banner.gd / game_over.gd | 84 / 256 | 1-40 / 200-256 |
| gravelight/progression/cosmetic_unlocks.gd | 211 | 36-60, 104-116 |
| core/settings.gd, gravelight/autoload/settings.gd | 196, 961 | 1-60; 84-96, 300-322 |
| Classic Rules sites: zombie.gd, body_shield.gd, takedowns.gd, hard_truth.gd, bank_account.gd, menu_character.gd, pause_menu.gd, menu_settings.gd | - | the lines cited below only |
| data/gravelight/player.json, event_bus.gd (147), cards.json, camos.json, weapons.json (3545), attachments.json | - | cited lines, or key / count summaries by script |

Not read: challenge_board.gd, card_unlocks.gd, medal_judge.gd, store_wallet.gd / store_catalog.gd (grep only), test bodies (function names only), after_action.gd (grep only).

## 2. What exists today

### 2.1 Rank and XP (ProfileSave autoload, `gravelight/autoload/profile_save.gd`)

| Item | Value / function | Evidence |
|---|---|---|
| Curve | `rank_curve {base 800, linear 120, quad 6, max_rank 60}`; XP to next = base + linear*(n-1) + quad*(n-1)^2 | progression.json:3-8; `xp_to_next` profile_save.gd:615-617 |
| Curve functions | `total_for_rank` :621-625, `rank_for_xp` :628-638 (static), `rank()` :641, `rank_progress()` :650-656, `curve()` :611 | |
| Total XP to reach rank (computed from the data) | 2: 800; 5: 4,004; 10: 12,744; 20: 48,374; 25: 78,264; 30: 118,204; 40: 234,234; 50: 408,464; 60: 652,894 | agrees with PROGRESSION.md:78-79 |
| Rank is derived | `rank()` recomputes from `profile.xp`; `profile.rank` is a cache written in `_apply_xp` :710 and read raw by `PlayerIdentity.build_local` player_identity.gd:61 | |
| XP table | `kill 10, headshot_kill 15, round_mult 50, revive 100, door 25, egg_step 500, egg_complete 10000, intel 150` | progression.json:10-19 |
| Match XP is held, then committed | `_match_xp` :2126 adds to `cur_match.xp`; `finish_match` :1729 applies it once (`_apply_xp` :696) | |
| No progress | `no_progress_maps [test_range, test_gym]` progression.json:21-24; `practice` = those maps, Egg Mode, a deviating feel preset, a Cheats lobby :1497; `mark_practice` :1446 | |
| Rank unlock rows | 31 rows, ranks 1..60: calling_card 14, emblem 7, cap_style 5, menu_theme 3, stamp_ink 2 | progression.json:25-212 |
| Other rank rules | cards.json: 9 rows with `unlock.rank` (5..60), 45 with `veteran` (25..1000), `prestige` values 1,2,3,5,10 (script count) | evaluator cosmetic_unlocks.gd:45-53 |

XP grant sites (all through ProfileSave):

| Source | Amount | Where |
|---|---|---|
| Kill / head kill (local player's only) | 10 / 15 | `_on_enemy_killed` :1529-1553 (`by_player != local_id()` returns :1535) |
| Round start n>1 | 50*(n-1) | `_on_round_started` :1596-1597 |
| Revive given / door bought | 100 / 25 | :1675-1677 / :1686-1687 |
| Egg step / main egg done / new intel | 500 / 10,000 / 150 | :1665-1666 / :1711 / :1117 (`add_xp` :767) |
| Medal | medals.json `xp` | `award_medal` :2178-2191 |
| Map challenge / board row / period bonus | row `xp` | :1198, :1287, :1315 |
| Quest actions with `xp` | data | quest_manager.gd:1001, 1155 |
| Kuendigung ending | 40000 default | world/endings/cancel_ending.gd:423 |
| Squad Bonus on the match total | +5% per other human, cap 15%, +10% same squad | progression.json:634-639; :1770-1772; progress_math.gd:27-45 |

### 2.2 Prestige, Veteran Levels, tokens, Deployment

| Item | Facts | Evidence |
|---|---|---|
| Prestige ("Commendation") | `max_prestige 10`; at rank 60 `do_prestige()` sets xp 0, rank 1, grants `commendation_<n>` emblem and `tokens.per_prestige` (1) Requisition Token; manual, asked for on the Stats page | progression.json:9, 213-274, 630-633; profile_save.gd:659-678; menu_stats.gd:29-37 |
| Prestige never re-locks | `Muster.effective_rank` returns `max_rank` when prestige > 0; the same rule in the cosmetic evaluator | muster.gd:113-116; cosmetic_unlocks.gd:109-113 |
| Veteran Levels | only at prestige 10 and rank 60: XP past the cap fills `veteran_xp`; level = veteran_xp / 20000, max 1000; milestone every 25; badges at 1/100/250/500/1000 | progression.json:551-629; `split_veteran` :687-693; progress_math.gd:50-82 |
| Requisition Token | unlocks one muster.json sidearm or habit ahead of rank, for good; `spend_token` :1896-1914; `Muster.token_unlocked` muster.gd:149-154; Deployment tiers 19 and 40 also pay one | t299_progression.md:11 |
| Deployment | free 50-tier track, 6000 XP a tier, one row `dep01_road_north` 2026-11-01..2027-02-28, re-runs after its end; rewards: 22 cards, 8 emblems, 14 titles, 4 outfits, 2 tokens | deployment.gd:59-107; deployments.json (script) |
| A Deployment is cosmetic | rewards go to `profile.unlocked` or `tokens.available` only | profile_save.gd:2099-2110 |

Total XP to Veteran: 11 x 652,894 = about 7.18 M; Veteran 1000 is 20 M more (computed).

### 2.3 Weapon levels ("Range Book") and camos

| Item | Facts | Evidence |
|---|---|---|
| Config | `weapon_levels {xp_kill 10, xp_headshot 15, base 500, linear 150, max_level 30, challenges{headshots,crawlers,upgraded,set_piece}, set_piece_flags[9]}` | progression.json:640-672 |
| Math | `weapon_xp_to_next(l) = base + linear*(l-1)`, `weapon_level_for`, `weapon_kill_xp` | progress_math.gd:87-105 |
| Total XP to level (computed) | 2: 500; 5: 2,900; 10: 9,900; 15: 20,650; 20: 35,150; 25: 53,400; 30: 75,400 (7,540 body kills) | Gold camo (2,000 kills) lands near level 14 |
| XP sources today | kills and head kills only, local player's, guns in weapons.json `weapons` only (melee gets kills, no XP) | `_on_enemy_killed` :1548-1552; `_weapon_kill` :1569-1579 |
| Keyed by base id | `base_weapon` trims `_up` :808-809; committed at match end `_commit_weapons` :1831-1847 | |
| Readers of a weapon level | one: the Stats page row "Level N" | menu_stats.gd:69 (repo grep) |
| What a weapon level unlocks | nothing | no other reader |
| Announced | end of match only: "`<gun>`: weapon level N" in `last_summary.unlocks` and `last_summary.weapon_levels` | :1793-1794, :1816 |
| Kill camos | olive_drab 100, winter 250, bronze 500, silver 1000, gold 2000; meta `nachtglas` | progression.json:275-308 |
| Challenge camos | camo_range_card (headshots 150), camo_low_crawl (crawlers 50), camo_forge_scale (upgraded 200), camo_blackout (set_piece 100) | cosmetics/camos.json (script); `camo_unlocked_on` :888-908 |
| Mastery chain | 11 class_mastery camos, then Nachtglas; `camo_for` :839-848; `chain_camo` progress_math.gd:161-174 | |
| Weapons | 33 base rows in weapons.json `weapons`: pistol 4, bolt 2, rifle 4, smg 6, assault 2, shotgun 2, lmg 4, sniper 2, launcher 1, special 1, wonder 5; 3 are `muster_sidearm` (walther_p38, webley, luger_p08) | script count; weapons.json:464, 509, 548 |
| Attachments already exist | `WeaponKit` (T-074): five slots (mag, barrel, sights, grip, ammo), bought in-match at an Armorer's Bench, data in data/gravelight/weapons/attachments.json (class tables + 32 per-weapon entries); the kit lives on the `WeaponInstance` and survives the Crucible | weapon_kit.gd:1-22 (another reader's area) |

### 2.4 The Loadout that exists (class `Muster`, UI name "Loadout" since T-267)

| Item | Facts | Evidence |
|---|---|---|
| Kit shape | `{"pistol": id, "habits": [ids]}`; one per survivor: `profile.muster[dutch|peg|deacon|wren]` | muster.gd:9, 198-210; profile_save.gd:208-212 |
| Sidearms (4) | m1911 (rank 1), walther_p38 (rank 4), webley (rank 8 or dossier 4), luger_p08 (rank 14 or 4 challenges); sidegrades, round-1 DPS within 10% | muster.json:10-15; PROGRESSION.md:47-56 |
| Field Habits (12); the UI calls them "Starting perks" | pay_packet, whetstone, full_haversack, carpenters_pencil, boot_grenade, field_dressing, cool_head, spare_record, quick_holster, long_march, scrounger, steady_hands; ranks 1..28 | muster.json:16-53; menu_muster.gd:234; muster.gd:188 |
| Effect keys | start_scrip 250, melee_damage_mult 1.25, start_reserve_mult 1.5, board_scrip 5, start_grenades 1, bleedout_bonus_s 15, regen_delay_mult 0.75, start_tactical "gramophone", pistol_draw_mult 0.65, sprint_duration_mult 1.25, ammo_price_mult 0.85, revive_time_mult 0.8 | muster.json:17-52 |
| Slots | 1 at rank 1, 2 at rank 10, 3 at rank 25; `max_slots 3` | muster.json:4-9; `slots_for_rank` muster.gd:90-96 |
| Unlock rules | ANY of `{rank}`, `{stat,min}`, `{challenges}`, `{dossier}`; or a token | `rules_met` muster.gd:120-134 |
| Pure API | `clean`, `loadout_for`, `toggle_habit`, `set_pistol`, `summary`, `upcoming`, `unlocks_at_rank`, `save_loadout`, `profile_kits`, `sanitize_kits` | muster.gd:198-309 |
| Match API | `begin_match(online)`, `match_kits` (pid -> kit), `kit_of`, `has`, `start_pistol`, `value`, `mult`, `apply_match_start`, `apply_start_kit` | muster.gd:316-401 |
| M1911 "Loadout Pick" | one fitted attachment on the starting M1911: `profile.equipped.m1911_pick` = `mag:extended` / `grip:checkered` / `""`, unlocked at 75 M1911 kills; plus `m1911_finish` | m1911_kit.gd:224-246; attachments.json `weapons.m1911.loadout_pick` |
| Base start kit | `start_loadout {primary m1911, melee trench_knife, lethal frag, lethal_count 2, lethal_max 4}`, `weapon_slots 2` | data/gravelight/player.json:33-40 |
| Where it is chosen | main menu Loadout, Play > survivor > "Loadout: ..." (menu_character.gd:275-283), co-op lobby button (menu_lobby.gd:742-746) | menu_muster.gd:3-15 |
| Named or multiple loadouts | none: exactly one kit per survivor | muster.gd:214-224 |
| Bots | no Muster kit (`_muster_pid` returns 0 for bots and companions); their kit is bots.json `spawn_kit {weapons [thompson], hold thompson, perks [ironhide_stout, second_wind], restore_after_down true}` plus `bonus_perk`, `late_kit` (round 25), `r30_kit` | weapon_holder.gd:181-184; bots.json:6-40; bot_squad.gd:245-275 |

### 2.5 Profile (version 6) keys in this area

`CURRENT_VERSION = 6` (profile_save.gd:8). `new_profile()` :160-178: `xp, xp_lifetime, rank, prestige, dossiers, weapon_kills, best_round, stats{matches,kills,headshots,downs,revives,eggs,scrip,rounds,boards,doors}, unlocked[], equipped{calling_card,emblem,cap_style,menu_theme (+ m1911_pick, m1911_finish written later)}, challenges, challenge_career, challenges_done, muster`. v4 adds (:182-204): `veteran_xp 0, tokens{available,spent}, deployment{id,xp,claimed}, weapon_xp{}, weapon_challenges{}, medals{}, map_mastery{}, challenge_board, weapon_cosmetics{}, card, outfits`, and more. Example: `"weapon_xp": {"thompson": 2900}` is level 5. Migrations `_migrate_to_2..6` :244-309, append-only pattern in `_migrate_to_4` :278-288. Import refuses a version above CURRENT_VERSION :442 and wrong JSON types :458-480.

### 2.6 Tests in this area (function names read, bodies not)

test_progression.gd (196 lines, 12 tests), test_progression_u22.gd (581, 27), test_muster.gd (309, 18), test_deployment.gd (90, 5), test_profile.gd (24, 2), test_profile_v4.gd (74, 6), test_profile_backup.gd (351, 18), test_u28_profile_guard.gd (36, 2), test_player_identity.gd, test_m1911_kit.gd, test_weapon_kit.gd, test_after_action.gd, test_lobby_t303.gd. Smokes: smoke_muster, smoke_lobby, smoke_webrtc, smoke_store, smoke_card (233 smoke scenes in gravelight/tools_src).

## 3. How it is wired

Match start order in `MapRoot._ready`:

| Line | Call | Note |
|---|---|---|
| map_root.gd:179 | `Muster.begin_match(_online)` | fills `match_kits`; returns at once under Classic Rules (muster.gd:318) |
| :180 | `_spawn_players()` | each holder runs `_set_start_loadout` (weapon_holder.gd:166-177): `Muster.start_pistol(pid)`, `_apply_profile_kit` (M1911 pick and finish), `Muster.apply_start_kit` |
| :201 | `Economy.reset` | |
| :202 | `Muster.apply_match_start(players, not Campaign.arriving(map_id))` | Pay Packet through `Economy.grant_raw` (authority only, muster.gd:385-386), bleed-out bonus |
| :204 | `PerkManager.reset_match()` | clears `_owned`, `_tiers`, the latched cap (perk_manager.gd:103-126) |
| :205 | `Campaign.on_players_spawned(self)` | carried weapons, Scrip and perks return |
| :226 | `GLBus.match_started.emit` | ProfileSave builds `cur_match` :1489-1517 and re-applies the Map 1 egg perk slot :1521-1526 |

- Respawn and last stand reuse the kit: `reset_loadout` weapon_holder.gd:671-678; last-stand pistol :625-627.
- Habit hooks read `Muster.value / mult` live: player.gd:292, 572, 1190, 2719; weapon_holder.gd:943, 1662; ammo_box.gd:59; barricade.gd:140; revive_point.gd:45; trapped_pilot.gd:111.
- Co-op: a client sends all four kits after the hello (`_rpc_kits` net.gd:766) and again after a lobby edit (`send_kits` :772-778, menu_lobby.gd:1070-1075). The host stores `Muster.sanitize_kits(kits)` in `roster[pid]["kits"]` and broadcasts (net.gd:1347-1353); refused once `in_match` (:1348). `begin_match` online: own kit fresh from the profile, the others from the roster, cleaned (muster.gd:320-328).
- Authority: the host checks structure only (known ids, at most `max_slots` habits). "The host trusts the peer's rank" (muster.gd:301). XP, weapon XP, stats and rank are credited by each peer to its own profile from relayed events (MULTIPLAYER_PROGRESSION.md:271-273, 275-282); medals are judged on the host and credited by the owner (profile_save.gd:2168-2173).
- Rank-up announcement: in the match `_check_live_rank` :2132-2155 emits `rank_up_live(level, veteran)` and shows `RankUpBanner` (title "RANK n", line = first unlock; sound `ui_rank_up`; rank_up_banner.gd:22-32); no game code listens to the signal outside ProfileSave (repo grep). At the end: game_over.gd:216-248 prints "+XP Rank n", "Unlocked: ..." per `last_summary.unlocks`; online the After-Action Report reads `last_summary` (after_action.gd:435-443).
- No "new, not yet seen" store exists for unlocks (grep for unseen / seen_unlock / new_badge in ui, progression and profile_save: no hits).
- Test seams: every Muster and ProgressMath function is static and takes the profile dictionary; `Muster.reload()` muster.gd:30; `ProfileSave.path`, `clock_override`, `today_override`, `live_banner` (profile_save.gd:18, 46, 60, 62); headless runs save to `user://_headless_profile.json` (:22, 71-72, 557-561).

### Classic Rules: one key, `GLSettings.values["classic_rules"]`

Default false (gravelight/autoload/settings.gd:91; data/settings_defaults.json:33; mirrored from the hub key through `GL_MAP` core/settings.gd:17). Set in Settings (menu_settings.gd:142), in the pause menu mid-match (pause_menu.gd:672), and online by the host: lobby `classic` (lobby_service.gd:297, 603-606), copied into every peer's GLSettings at `_begin_match` (net.gd:577, 1241-1250) and restored in the lobby (:1265-1275).

| Switched off today | Check | Evidence |
|---|---|---|
| Survivor traits | `GameState.traits_enabled()` | game_state.gd:200-201, used by `has_trait` / `player_has_trait` :204-219 |
| The whole Muster kit (sidearm, habits, Pay Packet) | `Muster.classic_rules()`; latched: `match_kits` stays empty | muster.gd:318, 333-334 |
| Store weapons in the crate | `Muster.classic_rules()` | store_armory.gd:17 |
| Tonic cap 6 becomes 4, latched per match | `base_cap()` / `data_cap` | perk_manager.gd:166-177; perks.json:3-4 |
| Tonic tiers (buy, egg raise, award) | raw read | perk_manager.gd:778, 824, 880 |
| Marke Scrip bonus | raw read | zombie.gd:537-539 |
| Savings bank | `closed_reason()` returns "classic" | bank_account.gd:104-106 |
| Body shield, takedowns, Hard Truth when set to "auto" | pure `enabled_for(values)` | body_shield.gd:35-41; takedowns.gd:134-140; hard_truth.gd:48-54 |
| Bots' late kit and round-30 kit | pure, `settings_values` | bot_squad.gd:282-285, 375-378 |

Not switched off today: the M1911 Loadout Pick and finish (`_apply_profile_kit` weapon_holder.gd:189-192 has no Classic check; no "classic" in m1911_kit.gd), the Map 1 egg perk slot (profile_save.gd:1521-1526), the bots' spawn kit and bonus perk (bot_squad.gd:245-275; bot_config.gd:246-247), the weapon locker (weapon_locker.gd:8).

Stats and XP under Classic Rules: profile_save.gd, progress_math.gd and the store pay path hold no reference to `classic_rules` (grep), so rank XP, weapon XP, stats, medals, challenges and Coupons already record. No test pins that.

## 4. The work order against what exists

| Clause | Exists? | Evidence | What must be added |
|---|---|---|---|
| A1 extend rank and XP | yes: rank 1-60, 8 XP sources, Squad Bonus | 2.1 | only what the plan decides (see 7.1) |
| A1 level cap and curve "you decide" | cap 60 x 11 passes, then Veteran 1000 | progression.json:3-9, 551-555 | a decision; a table of every unlock by level for PLAN.md |
| A1 prestige "only if real" | yes, 10 Commendations, each pays an emblem and a token | profile_save.gd:664-678 | nothing required; say so in PLAN.md |
| A1 loadout slots open by level | partly: habit slots at 1/10/25 | muster.json:4-9 | slot rows for starting weapon list, tonic, consumable, equipment |
| A1 starting weapon from a low-power list | partly: 4 sidearms only | muster.json:10-15 | decide whether the list grows beyond pistols; data rows; `clean` validates against `pistol_ids()` only (muster.gd:201) |
| A1 a starting perk at its lowest tier, one slot, late | no. "Starting perks" today are Field Habits, not tonics | menu_muster.gd:234 | a kit key, a late rank row, a grant after `PerkManager.reset_match` (map_root.gd:204), a rule for the cap, a down and Campaign carry |
| A1 a starting consumable | no | - | kit key; depends on A4 |
| A1 a piece of equipment | partly: habits give +1 frag or one gramophone | muster.json:29-31, 38-40 | an equipment slot (lethal / tactical choice) with data |
| A1 irrelevant by round 10 | sidearms are sidegrades; habits last all match (ammo -15%, regen, sprint) | PROGRESSION.md:47 | caps in data and a soak; today no test measures round-10 relevance |
| A1 several saved, named loadouts | no: one per survivor | muster.gd:214-224 | profile key, names, UI, lobby picker |
| A1 picked in the lobby | partly: the lobby opens the one Loadout screen and resends kits | menu_lobby.gd:742-746, 1070-1075 | a picker over the saved list |
| A1 bots get loadouts | no Muster kit; fixed spawn kit | weapon_holder.gd:181-184; bots.json:6-17 | bot kit rows and a host-side fill of `match_kits` for bot pids |
| A2 every weapon has a level | 33 guns yes; melee, lethal, tactical no | profile_save.gd:1548-1552 | decide on melee; nothing else |
| A2 earned by kills, headshots | yes, 10 / 15 | progression.json:642-643 | - |
| A2 earned by boss damage | no | `enemy_damaged(enemy_id, limb, amount, by_player)` carries no weapon id, event_bus.gd:14 | a source with a cap per boss |
| A2 earned by rounds survived with it | no | `_on_round_ended` :1604-1608 has no weapon | read the held gun at round end |
| A2 weapon levels unlock attachments | no: levels gate nothing; attachments are bought in-match for Scrip | menu_stats.gd:69; weapon_kit.gd:4-5 | unlock level per attachment option (data), one evaluator |
| A2 camo tied to mastery challenges | yes: kill tiers, 4 challenge camos, class mastery, Nachtglas | 2.3 | wear cosmetics; more challenge rows if wanted |
| Rule 3 Classic Rules turns every Part A bonus off | the mechanism exists for the Muster kit | muster.gd:318 | every new bonus behind the same latch; close the M1911 pick gap or log it |
| Rule 3 stats and XP still recorded | yes | section 3 | a test that pins it |
| A9 every unlock announced once, easy to find | partly: banner (rank only) and the end list | 3 | weapon level-up moment; a seen / unseen store |
| A6 version the save, migrate | pattern exists, v6 | profile_save.gd:221-240 | v7 step and a v6 fixture test |

## 5. Extension points

1. **The kit dictionary.** Add keys beside `pistol` and `habits` (for example a tonic id, a consumable list, an equipment id, the gun builds). `Muster.clean` (muster.gd:198-210) returns only the keys it knows, so each new key needs a line there with a hard bound; `sanitize_kits` (:302-309) and the online branch of `begin_match` (:327) then carry it with no net change. `loadout_for` (:214-224) is the one place locked items are dropped.
2. **Unlock rules.** New kit items can reuse the `unlock` list and `rules_met` (muster.gd:120-134), `unlock_text` (:162-174), `upcoming` (:263-280) and `unlocks_at_rank` (:179-192); the last one already feeds the banner and the game-over list (profile_save.gd:718, 2146). Requisition Tokens (`spend_token` :1896) accept only pistol and habit ids today.
3. **Slot table.** `muster.json` `slots` (rank -> habit slots) is the model for "slots open as you level"; a per-slot table in the same file keeps the tuning in data.
4. **Effects.** A new number is one `effects` key plus one `Muster.value / mult` read at the hook (PROGRESSION.md:81-86). Spawn-time items go in `apply_start_kit` (muster.gd:390-401), which also runs on a respawn.
5. **Starting tonic.** `PerkManager.grant(player, perk_id, quiet)` (perk_manager.gd:263-282) gives tier 1 unless a kept or egg-free tier applies. It must run after map_root.gd:204. `apply_match_start` (:202) runs before the reset, so a grant there is wiped. `grant_bonus` (:356-364) is the existing "free, outside the cap, kept on a down" path (bots); whether the cap counts bonus perks for humans is nv.
6. **Named loadouts.** Keep `profile.muster[survivor]` as the resolved active kit so `loadout_for`, `profile_kits`, menu_character.gd:275, menu_lobby.gd:698-700, 742 and squad_lineup.gd:154 stay as they are; store the named list in a new profile key and copy the picked one in.
7. **Bots.** `Muster.match_kits` is keyed by pid; the host can fill bot pids in `begin_match`. The guard to change is `_muster_pid()` (weapon_holder.gd:181-184). Bot rank and card come from `PlayerIdentity.bot_identity` / data/gravelight/bot_cards.json (player_identity.gd:175, nv beyond the comment).
8. **Weapon XP sources.** `_weapon_kill` (profile_save.gd:1569-1579) is the single writer into `cur_match.weapon_xp`; new sources belong beside it with numbers in `progression.json` `weapon_levels`. `ProgressMath.weapon_*` (progress_math.gd:87-105) are the pure functions the tests pin.
9. **Attachment gating.** `ProfileSave.weapon_level(id)` (:876) is the read; the natural home for "option X needs level N" is the option rows in attachments.json, checked where a saved build is applied, never in `WeaponKit`'s in-match bench path (keeps the bench and the Crucible untouched).
10. **Classic Rules.** Everything that rides in `match_kits` is off for free at muster.gd:318 and is latched for the match. A bonus that cannot ride in the kit should read one new latched flag set in `begin_match` rather than the live setting (see 6.3).
11. **Announcement.** `RankUpBanner.show_on(root, title, line)` (rank_up_banner.gd:22) is reusable for a weapon level-up; `last_summary.weapon_levels` already reaches the After-Action Report.
12. **Profile v7.** Add `_migrate_to_7` after :237-238 in the `_migrate_to_4` style, defaults in `new_profile()`, a v6 fixture next to gravelight/tests/fixtures/profile_v3.json.

## 6. Hazards

1. **master moved.** Local `master` and `origin/master` are `f2ad7d82f` "Merge One Front and Ethan's Crossroads playtest fixes into master" (2026-12-17 21:44 -0500). It contains this checkout's HEAD and 7 more commits (16 files, +342/-13). master's PROGRESS.md now starts "One Front and the nine Ethan phases are integrated. Confirm final GUT totals and the round-25 valley timing...". In this area only net.gd differs (+12/-2 in `_front_transport`, near :685). Whether the UPDATE 39 session is finished is nv; `u40-00` is 7 commits behind.
2. **UPDATE 39 files this area would touch.** One Front commits of 2026-12-17 last changed profile_save.gd, map_root.gd, weapon_holder.gd, net.gd, menu_lobby.gd, game_state.gd, player.gd, weapons.json and progression.json (git log). `Muster.begin_match` sits inside the joined-map block of map_root.gd (:162-192). A1 needs edits in map_root.gd (tonic grant after :204), weapon_holder.gd (:166-184) and possibly net.gd. perk_layout.json is not needed: a starting tonic is a grant, not a machine.
3. **Classic Rules can change mid-match.** The pause menu writes the live setting (pause_menu.gd:672); traits and tier checks read it live, the Muster and the tonic cap are latched. Online each peer's GLSettings is overwritten only at `_begin_match`, so a mid-match toggle on one peer splits host and client views. `apply_lobby_rules` returns when the lobby has neither `classic` nor `egg_mode` (net.gd:1242); whether a LAN lobby carries `classic` is nv.
4. **Rule 3 gap today.** The M1911 Loadout Pick (Extended Mag or Checkered Grips) still applies under Classic Rules (weapon_holder.gd:189-192). Saved gun builds would follow the same path unless gated.
5. **Changing the curve re-ranks every profile.** Rank is recomputed from `xp`. Raising `max_rank` also changes `effective_rank` for every prestige holder (muster.gd:113-116), the Veteran split cap (`total_for_rank(max_rank)` profile_save.gd:700, 2136), the Store's one-time gift (`per_rank` 15, store.json:22; local_store_backend.gd:49) and 31 + 9 rank-keyed unlock rows. `PlayerIdentity.VETERAN_MAX = 1000` is a constant (player_identity.gd:23), not the data's `max_level`.
6. **Net authority.** Kits are structurally checked but the sender's rank and unlocks are trusted (muster.gd:301). With starting weapons, tonics and consumables in the kit, a tampered client can bring anything in the tables. XP and stats are self-credited per peer, which conflicts with A5's "recorded by the host". A co-op client's crawler flag is not relayed (t299_progression.md:30-31).
7. **Version skew online.** An older host's `clean` drops unknown kit keys silently; a newer client then spawns without its new slots while its own UI shows them.
8. **Named loadouts are player text.** Keep the names local; if they ever go on the wire they need `PlayerIdentity.clean_name` and data/gravelight/name_filter.json (MULTIPLAYER_PROGRESSION.md:238-239).
9. **Naming clash.** The UI and the unlock strings already say "Starting perk" for Field Habits (menu_muster.gd:234; muster.gd:188, 191); test_muster.gd:142-148 pins "Starting perk slot 2" and "Starting perk: Grenade in the Boot". A1's "starting perk at its lowest tier" is a tonic.
10. **Bots already start far above a new player.** Thompson, Ironhide Stout and Second Wind free at spawn, a bonus perk, and kits at rounds 25 and 30. The "new player against max-level player" soak must hold the bot kit constant, and "bots get loadouts" must not stack on it.
11. **The real profile.** A headless run is kept off the owner's save (profile_save.gd:71-72, 557-561), a windowed tool is not. The "Max-level test profile" and "New-player test profile" Play.bat buttons need their own `ProfileSave.path`. No profile was read or written in this audit.
12. **Performance.** `Muster.value` scans the kit's habits and does a linear `habit_def` lookup on every call (muster.gd:65-69, 353-366) and is read from the player's stamina and health-regen code (player.gd:1190, 2719; which callback, and so how often, is nv). More kit items multiply that; compile the effects once per pid in `begin_match`. `cosmetic_snapshot()` walks every cosmetic and every weapon's camos at match start and end (profile_save.gd:1977-2005). `save_profile` rewrites the whole JSON and rotates three backups (:557-577), also every 120 s of play (:144-145), so a profile that grows (per-weapon records, 50-match history) costs more per save.
13. **Web build.** profile_save.gd has no web branch (grep); `save_profile` uses `DirAccess.rename_absolute` / `copy_absolute` on globalized `user://` paths. Behaviour in the browser is nv.
14. **Egg guard and Part B.** Nothing in this area touches gravelight/tests/fixtures/u11_egg_guard.json. Doubling the first map's egg steps doubles that egg's `egg_step` XP (500 each, profile_save.gd:1665-1666).
15. **Wonder and special guns have levels but refuse attachments** (weapon_kit.gd:8 "refuse"), so their levels would unlock nothing unless they get cosmetics.

## 7. "You decide" inputs

| # | Call | Options | Recommendation and one reason |
|---|---|---|---|
| 7.1 | Level cap and curve | (a) keep rank 60, prestige 10, Veteran 1000 unchanged; (b) raise `max_rank`; (c) one displayed "Level" that folds prestige in | (a). Rank is derived from XP, so any curve change silently re-ranks every existing save and moves the Store gift, the Veteran cap and 40 unlock rows (hazard 5). |
| 7.2 | Prestige | keep as is; add more tiers; make it reset loadout unlocks | Keep as is. It already gives something real (an emblem and a Requisition Token) and keeps unlocks, which the owner's earlier design chose (muster.gd:111-112). |
| 7.3 | Where the new slots open | spread on ranks 1-60; or behind prestige / Veteran | Ranks 1-60 only, the tonic slot late (near 40-50). A first-pass player reaches rank 25 at 78 k XP, so prestige-gated slots would be out of reach for most players. |
| 7.4 | What "starting weapon" is | (a) the sidearm slot, list grows with more low-power guns; (b) a second, primary slot | (a), with any non-pistol rows capped in reserve ammo in data. The last stand, the respawn and `weapon_slots 2` all assume one start gun (weapon_holder.gd:166-177, 625-627). |
| 7.5 | Name of the tonic slot | rename Field Habits; or name the new slot differently | Call the new slot "Starting Tonic" and leave "Starting perks" on the habits. T-267 labels and test_muster.gd:142-148 stay valid. |
| 7.6 | Starting tonic and the cap | counts toward the cap; or free outside it (as `grant_bonus`) | Counts toward the cap, tier 1, lost on a down like a bought tonic. It then buys an early start only and cannot matter at round 10 beyond its machine price. |
| 7.7 | Saved loadouts: scope | per survivor; or one global named list (N in data) with a pick per survivor | Global named list, the picked one copied into `profile.muster[survivor]`. Every reader and the wire format stay unchanged (extension point 6). |
| 7.8 | Do habits stay all match | keep; or fade them after a round in data | Keep, and prove rule 1 in the soak. They are shipped, tested behaviour; turn numbers down only if the soak shows a gap past round 10. |
| 7.9 | Bot loadouts | (a) kit rows for bots in data, filled into `match_kits` by the host; (b) call the existing spawn kit the bot loadout | (a), limited to habits and a sidearm, with no change to the Thompson spawn kit. It reuses every hook and keeps bot power where the soaks measured it. |
| 7.10 | Weapon level cap | keep 30; raise | Keep 30. Level 30 is 7,540 kills, already far past Gold (2,000 kills); spread attachment unlocks over levels 2 to about 20. |
| 7.11 | New weapon XP sources | boss damage per point; per boss kill share; per round held | A flat amount per round survived holding the gun and a capped amount per boss, both in `weapon_levels`. Per-point damage XP has no weapon id on the bus today (event_bus.gd:14). |
| 7.12 | Melee weapon levels | add; leave out | Leave out of levels, keep their kill counts. They take no attachments, so a level would unlock nothing. |
| 7.13 | How a bonus checks Classic Rules | raw setting; `Muster.classic_rules()`; a flag latched in `begin_match` | Ride in `match_kits` where possible, else one latched flag set in `begin_match`. A mid-match toggle then cannot split peers (hazard 3). |
| 7.14 | M1911 Loadout Pick under Classic Rules | leave; gate it | Gate it with the saved builds. Rule 3 says every gameplay bonus, and it is one line at weapon_holder.gd:189-192. |

## 8. Tests and smokes

Covers this area now: the files in 2.6. Pinned numbers to expect breakage on: the rank curve (test_progression `test_rank_curve`), weapon levels (`test_weapon_levels_and_challenge_counters`), slots and unlock strings (test_muster), profile shape (test_profile_v4 `test_new_profile_is_v4_with_every_key`), identity clamps (test_player_identity).

New ones the order needs here:

| Need | Kind |
|---|---|
| Slot table: each slot opens at its rank, stays open after a prestige | unit, pure |
| `clean` / `sanitize_kits` bound every new kit key; unknown ids and oversize lists are dropped | unit, pure |
| Named loadouts: save, rename, pick, per-survivor pick, survive a reload | unit |
| A v6 profile migrates to v7 with nothing lost (real v6 fixture) | unit |
| Starting tonic is tier 1, present after `PerkManager.reset_match`, obeys the chosen cap rule | unit + smoke |
| Classic Rules: every new kit item and the gun builds are off, and rank XP, weapon XP and stats still record | unit (none pins the second half today) |
| Classic Rules latched: a mid-match toggle changes no Part A bonus | unit |
| Weapon XP from a round survived and from a boss, with the caps | unit |
| Attachment option locked below its weapon level, open at it | unit |
| Bot kit applied on the host, never above the data's limits | unit |
| A loadout applied at spawn (order section 10): extend smoke_muster | smoke |
| Two peers: each peer's kit reaches the host, is cleaned, and both profiles record: extend smoke_webrtc / smoke_lobby | smoke |
| New player against max level on the first map, rounds, downs and Scrip per round | bot soak |

## 9. Open questions for the lead

1. master (`f2ad7d82f`) now holds the One Front merge and is 7 commits ahead of `u40-00`. Rebase the section branches onto master before building, or stay on this tip?
2. Is "player level" in A1 the existing rank 1-60 (recommended), or does the owner expect a new, higher number on screen?
3. Does A1's "starting perk" mean a tonic (as read here), given that the UI already calls Field Habits "Starting perks"?
4. May the kit keep trusting the sender's rank online, or must the host re-check unlocks now that the kit carries more than a sidearm? The host has no copy of a client's profile today.
5. Should the M1911 Loadout Pick be folded into the new gun builds and removed as a separate system, or kept beside them?
6. Who owns `Muster.begin_match` and the map_root.gd lines 179-205 while One Front's follow-up items are open?
7. Are bots meant to gain kit power from "bots get loadouts", or only the same choice of sidearm and habits a player has?
8. The highest T-number: master's PROGRESS.md mentions T-512; a grep of docs/DECISIONS.md in this checkout found 509. Which number does UPDATE 40 start from?
