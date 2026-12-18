# UPDATE 40 audit: challenges, medals, citations, calling cards, cosmetics, moments, the Player Card

Read-only audit of checkout `.wt/u40-00` at `cfb03e510`. Paths are relative to the checkout root. "Parsed" means the
file was loaded whole with a script and summarised, not read line by line. Nothing was run in Godot.

**Branch fact the lead should check first.** The local `master` ref is `f2ad7d82f` ("Merge One Front and Ethan's
Crossroads playtest fixes into master", 2026-12-17 21:44). This checkout's tip is an ancestor of it: `git log
master..HEAD` is empty, `HEAD..master` has 7 commits. None of the files of this area differ between `HEAD` and
`master` (`git diff --stat HEAD master -- <area files>` is empty). Whether UPDATE 39 is finished is not verified.
In this worktree `docs/work_orders/UPDATE_40.md` and `docs/u40/` are untracked (not committed).

## 1. Files read (path, lines)

| File | Lines | How much |
|---|---|---|
| docs/work_orders/UPDATE_40.md | 196 | whole |
| gravelight/progression/challenge_board.gd | 362 | whole |
| gravelight/progression/medal_judge.gd | 230 | whole |
| gravelight/progression/cosmetic_unlocks.gd | 211 | whole |
| gravelight/progression/cosmetics.gd | 158 | whole |
| gravelight/progression/card_unlocks.gd | 239 | whole |
| gravelight/progression/custom_cards.gd | 480 | whole |
| gravelight/progression/progress_math.gd | 174 | whole |
| gravelight/progression/outfit_look.gd | 130 | outline only |
| gravelight/autoload/profile_save.gd | 2317 | 1-345, 456-484, 553-1022, 1120-2317 (not read: load/backup/export/import 346-552 except shape_error, intel 1023-1119) |
| gravelight/world/citations.gd | 111 | whole |
| gravelight/world/first_hints.gd | 178 | 126-178 only |
| gravelight/world/match_moments.gd | 812 | 1-135, 476-595, 748-812, outline of the rest |
| gravelight/net/player_identity.gd | 399 | 1-315 |
| gravelight/ui/menu_stats.gd | 177 | whole |
| gravelight/ui/menu_challenges.gd | 291 | whole |
| gravelight/ui/rank_up_banner.gd | 84 | whole |
| gravelight/ui/squad_feed.gd | 166 | whole |
| gravelight/ui/player_card.gd | 628 | 1-235, outline of the rest |
| gravelight/ui/menu_card_editor.gd | 398 | 1-135, outline |
| gravelight/ui/menu_cosmetics.gd | 554 | 93-117, outline |
| gravelight/ui/after_action.gd | 773 | 1-35, 112-200, 497-568, 628-675, outline |
| gravelight/weapons/weapon_cosmetics.gd | 467 | 53-130, outline |
| gravelight/ui/main_menu.gd | 585 | grep hits only |
| gravelight/tools_src/egg_guard.gd | 60 | whole |
| data/gravelight/medals.json | 186 | whole |
| data/gravelight/citations.json | 139 | whole |
| data/gravelight/cosmetics/camos.json | 225 | whole |
| data/gravelight/challenges.json | 1582 | 1-330 read, whole file parsed |
| data/gravelight/progression.json | 797 | parsed |
| data/gravelight/cosmetics/{cards 3632, challenge_rewards 511, charms 148, stamps 90, outfits 1253, chalk 375, gestures 73, quick_chat 124, bot_cards 77}.json | | parsed |
| data/gravelight/{moments 248, dossiers 326, cards_m4 148, store 108, after_action 28, deployments}.json | | parsed |
| docs/u22/t300_challenges.md, t301_player_card.md, t302_outfits.md | 53, 93, 89 | whole |
| docs/u32/t405_moment_cards.md | 171 | grep hits only |
| tests: test_challenge_board.gd 155-200, test_medal_judge.gd 18-33, test_citations.gd 36-66 | | those ranges |

Not read: name_filter.json, deployment.gd, store_*.gd, muster.gd (only 312-335), weapon_kit*.gd, menu_store.gd.

## 2. What exists today

### 2.1 Seven reward systems already in the tree

| System | Code | Data | Profile key | Counts |
|---|---|---|---|---|
| Challenge board | `ChallengeBoard` (static, pure) challenge_board.gd:1 | challenges.json | `challenge_board` {daily{key,progress,done,bonus}, weekly{...}, squad{id:n}, career{id:n}, sealed{id:n}, sealed_done[]} profile_save.gd:200-201, challenge_board.gd:197-215 | daily 20 (3 a day), weekly 18 (5 a week), squad 13, career 27, sealed 26 |
| Old map challenges | profile_save.gd:1124-1202 | progression.json `challenges.pool` (14 rows, 3 active a map) | `challenges`, `challenge_career`, `challenges_done` | 14; a test pins the pool at exactly 14 (test_challenge_board.gd:187-188) |
| Medals | `MedalJudge` medal_judge.gd:1 | medals.json | `medals` {id: count} profile_save.gd:193 | 15 rows, 10 rule types |
| Citations (achievements) | `Citations` citations.gd:1 | citations.json | `citations` {id: true}, created lazily citations.gd:81-83 | 17 rows, 6 event kinds |
| Map medals (Field Record) | `CosmeticUnlocks.map_medal_*` cosmetic_unlocks.gd:158-203 | progression.json `map_mastery.maps` (7 maps) | `map_mastery` {map:{exfil,egg,set_pieces[]}} + `best_round` | up to 4 a map |
| Weapon mastery | profile_save.gd:806-917, `ProgressMath` | progression.json `camos`, `weapon_levels`; cosmetics/camos.json | `weapon_kills`, `weapon_xp`, `weapon_challenges` {weapon:{headshots,crawlers,upgraded,set_piece}} | 5 kill camos, 4 challenge camos, 11 class camos, Nachtglas, 6 Store camos |
| Deployment track | `Deployment` (not read) | deployments.json (1 track, 50 tiers, 6000 XP a tier) | `deployment` {id,xp,claimed[]} | pays cards, emblems, titles, outfits, tokens |

### 2.2 Challenge rows (challenges.json)

Row keys: `id, name, desc, event, target, scope (total|match), xp, group?, filter?, maps?, reward?{kind,id,name}, hint?`.
Example: `{"id":"d_heads_30","name":"Clean Shots","event":"kill","target":30,"scope":"total","xp":700,"group":"heads","filter":{"headshot":true}}`.

| Item | Values today | Evidence |
|---|---|---|
| Events fed | kill, round (highest), round_survived, special_clean, boards, crate, powerup, upgrade, egg_step, egg_done, revive, revived, doors, perk, build, great_toll, exfil, intel | profile_save.gd:1553, 1601, 1606, 1608, 1644, 1650, 1656, 1662, 1667, 1674, 1678, 1688, 1695, 1638, 1633, 1397, 1118 |
| Filters | headshot, melee, weapon_prefix, weapon_class, weapon_in, base_in, survivor, quest, owned_min, all_alive, no_perks, no_doors, no_downs, no_purchase, no_jumps | challenge_board.gd:261-295; whitelist test_challenge_board.gd:191-198 |
| Kill info | weapon_id, weapon_base, weapon_class, headshot, melee. No enemy id, no boss flag, no explosive or vehicle flag | profile_save.gd:1557-1564 |
| Reward kinds | calling_card, emblem, title, charm only | challenge_board.gd:15; test_challenge_board.gd:176 |
| XP | daily 500-900, weekly 2200-3500, squad 2500-6000, career 3000-6000, sealed 3000-5000 | parsed |
| Bonuses | daily all-done 800 XP; weekly all-done 3000 XP + card `card_standing_orders` | challenges.json:7-17 |
| Rotation | hash sort of `salt\|key\|id`, one row per `group`; keys "YYYY-MM-DD" and "YYYY-Www" | challenge_board.gd:155-178, 92-113 |
| Sealed rule | only `public_view()` may reach a screen or the wire | challenge_board.gd:350-362 |
| Egg-tied rows | 10 sealed `egg_done` rows by quest id, `s_egg_radio` = map00_radio; weekly `w_eggstep_5` (5 steps); career `c_eggs_3` | parsed |

### 2.3 Medals (medals.json)

Row: `{id (medal_*), name, icon, desc, rule{type,...}, xp, cooldown_s}`; `bots_earn: false` (medals.json:3).
Judge rule types: clutch_revive, revive_under_fire, last_one_standing, carry, trade, door_crew, headshot_streak
(5, 10, 25), round_milestone (10, 20, 30, 50). Two rows are awarded outside the judge: `medal_v2_down`
(rule v2_intercept, medals.json:164-173) and `medal_vogelfaenger` (totenvogel_air, :174-184; caller
totenvogel_encounter.gd:533). XP 50 to 500 a medal. Judge input events: round_start, round_end, down, revive, hurt,
kill, door (medal_judge.gd:9-17).

### 2.4 Citations (citations.json)

Row: `{id, name, desc, map, event, enemy?|quest?|target?, guard_data?, guard_signal?}`. Events: wing_walk,
spring_tide, orbit, special_survived, boss_killed (2 rows: paul, the_slender), quest (10 rows, one per quest file;
`egg_map00_radio` "Glasmacher Calling", citations.json:58-64). No XP, no reward: a flag and a toast only
(citations.gd:77-86).

### 2.5 Cosmetics catalogue

`Cosmetics` (cosmetics.gd): KINDS = calling_card, emblem, title, showcase, camo, outfit, charm, stamp, chalk,
gesture, quick_chat (:22-23); FILES = cards, camos, outfits, charms, stamps, chalk, gestures, quick_chat,
challenge_rewards (:21); ids are 1-48 chars of a-z 0-9 _ (:26, :99-105); legacy rows folded in from progression.json
(:74-95).

| Table | Rows | Unlock keys in use |
|---|---|---|
| cards.json calling_card | 82 (11 with `anim`) | medal 1, best_round 8, rank 2, egg 7, exfil 1, stat 1, prestige 4, dossier 4, weapon_kills 5, veteran 15, mastery 4, mapmedal 7, deployment 22, custom 1 |
| cards.json emblem | 46 | best_round 7, weapon_kills 5, dossier 4, stat 2, veteran 14, deployment 8, mapmedal 4, custom 1 |
| cards.json title | 83 | rank 7, prestige 4, veteran 16, stat 9, challenge 5, egg 8, best_round 6, exfil 2, dossier 4, weapon_kills 2, mastery 4, deployment 14 |
| cards.json showcase | 49 (10 `stat_*`, 27 map medals, eggs, camos) | egg 7, camo 2, best_round 3, mapmedal 27 |
| challenge_rewards.json | 30 cards, 10 emblems, 22 titles, 5 charms | challenge, sealed (13+13, `sealed: true`), weekly_bonus |
| camos.json | 21 (4 challenge, 11 class_mastery, 6 store) + 5 kill tiers + Nachtglas folded in | per weapon, see 2.6 |
| charms.json | 14 | rank 8, challenge 4, prestige 1, veteran 1 |
| stamps.json | 11 inks | rank 4, challenge 1, prestige 1, veteran 1, store 3 |
| outfits.json | 32, all `kind: colourway` | dossier 12, challenge 4, mastery 4, deployment 4, prestige 4, store 4 |
| chalk 10, gestures 8, quick_chat 19 | | rank, prestige, store |
| progression.json unlocks | 31 by rank (14 cards, 7 emblems, 5 cap_style, 3 menu_theme, 2 stamp_ink) + 10 Commendation emblems | rank, prestige |

Two evaluators exist. `CosmeticUnlocks.rule_met` (cosmetic_unlocks.gd:35-94) knows rank, prestige, veteran,
challenge, sealed, medal(+count), mastery, dossier, mapmedal, store, custom, free; deployment and weekly_bonus are
grant-only; **an unknown key locks** (:92-93). `CardUnlocks._one` (card_unlocks.gd:51-103) adds egg, exfil,
best_round, stat, weapon_kills, camo and writes each rule in plain words (`describe`, :159-211). Entry point for
screens: `ProfileSave.cosmetic_unlocked(kind, id)` (profile_save.gd:1935-1958), also for "mapmedal" and "medal".

### 2.6 Weapon mastery, levels, tally (serves A2 and A8)

| Thing | Today | Evidence |
|---|---|---|
| Weapon XP | per base weapon; 10 a kill, 15 a head kill; nothing else pays it | profile_save.gd:1569-1572; progression.json `weapon_levels` |
| Weapon level | 1..30, XP to next = 500 + 150*(level-1) | progress_math.gd:87-101 |
| What a level unlocks | **nothing**. Read only by the Service Record and the match-end line | menu_stats.gd:69; profile_save.gd:1793-1794, 1835-1837 |
| Kill camos | olive_drab 100, winter 250, bronze 500, silver 1000, gold 2000 kills | progression.json `camos.thresholds` |
| Challenge camos | Range Card (headshots 150), Low Crawl (crawlers 50), Forge Scale (upgraded 200), Blackout (set_piece 100) | camos.json:4-63; counters profile_save.gd:1573-1579 |
| Class mastery camo | every counted weapon of the class Gold; all classes = Nachtglas | progress_math.gd:127-148; profile_save.gd:839-848 |
| Camo look | `look {tint[rgb], metal}` only: a tint, no pattern, no wear value | camos.json:2 |
| Equip | `weapon_cosmetics.<base>.{camo,charm,stamp}`; setter refuses a locked id | profile_save.gd:951-976 |
| Kill tally on the gun | one mark per 50 kills, groups of 5, max 20 (10 on a pistol), in the equipped ink; shown first person, third person, lineup, menu preview | weapon_cosmetics.gd:66-73, 86-128; stamps.json `tally`; weapon_holder.gd:2087; remote_body.gd:703; squad_lineup.gd:330; menu_model_view.gd:165 |
| Favourite weapon | most career kills | profile_save.gd:1007-1015 |
| Per-weapon history | only kills, XP and the 4 counters. No boss list, no maps, no name, no engraving | profile_save.gd:198-199, 166 |

### 2.7 Custom cards and moments (UPDATE 32)

- `MatchMoments` (match_moments.gd): one node a match on every peer; kinds multikill, takedown, boss_kill,
  airship_down, rocket_down, clutch, close_call, personal_best (moments.json `kinds`); keeps `max_stills` 6, prunes
  to `keep_matches` 20; writes `user://moments/<match id>/NN_<kind>.jpg`, `match.json`, `film_prompt.txt`
  (:752-785); `match.json` = {v, match_id, map_id, map_name, date, round, seconds, squad[], moments[{file, kind,
  round, seconds, score, line}], film{}} (:788-812). `last_record` is static, for the After-Action strip (:28).
- `CustomCards` (custom_cards.gd): a Store purchase crops a still to a calling card (1000 x 200) or emblem
  (256 x 256), saves `user://custom_cards/<id>.jpg`, adds a row under profile key `custom_cosmetics` {next,
  items[{id custom_card_N | custom_emblem_N, kind, file, line, map_id, map_name, date, made, crop, source}]}
  (:10-15). Prices 500 and 300 Coupons, cap 24 (store.json `moments`). **The picture never leaves the PC**: every
  outgoing identity sends the stand-in `card_field_photo` / `emblem_field_photo` (:31, :422-425); only the local
  screen swaps it back (`local_view`, :432-457). The key is added lazily, with no profile version step (:16).

### 2.8 The Player Card and the Service Record screen

- `PlayerCard` (player_card.gd): composed into an Image once, cached (96 entries, :27); sizes small 360 x 72,
  medium 600 x 120, large 1200 x 240; fields bg, emblem, portrait, tag, name, title, rank, badge (P n / V n), three
  showcase slots (:150-170). A showcase slot is a `stat_*` (number over name), or an id with prefix mapmedal_,
  camo_, egg_, medal_, title_ (player_identity.gd:27, :303-313). Stat values come from `profile.stats.<key>`,
  `best_round` (max over maps) or `prestige` (player_identity.gd:123-143). PNG export exists (player_card.gd:500).
- `MenuCardEditor`: Customize > Player Card; tabs Calling card, Emblem, Title, Showcase, Tag and survivor; custom
  cards listed first; Save writes `card`, `equipped.calling_card`, `equipped.emblem` and calls
  `Net.send_identity()` (menu_card_editor.gd:4-11, :55-80).
- `MenuStats` ("Stats", subtitle in code "Service record", menu_stats.gd:3): one scrolling page. Shows rank,
  prestige, lifetime XP, the Prestige button, Veteran Level, tokens, the Deployment with Claim, medal counts, map
  mastery n/m, the 10 career stats, best round for **two maps only** (:48-51), favourite weapon, citations, and a
  4-column grid of every weapon (level, kills, best camo) (:66-71). It does not show the Player Card, playtime,
  per-map or per-character numbers, or match history.
- Menu placement: Stats and Challenges sit under Extras (main_menu.gd:375-376); Customize and Store are main rows
  (:385-386).

### 2.9 How an unlock is surfaced today

| Channel | What it announces | Evidence |
|---|---|---|
| `RankUpBanner` in a match | rank up or Veteran Level, plus the first unlock of that rank; 2.6 s hold, sound `ui_rank_up` | profile_save.gd:2132-2161; rank_up_banner.gd:10, 22-32 |
| Squad feed line | "MEDAL <name>" with the player's mini card, every peer | squad_feed.gd:95-99 |
| HUD slip | "CITATION: <name>" through `GLBus.bonus_awarded` kind `citation` | citations.gd:85 |
| After-Action Report column | "Rank up", "Challenge complete: x", "<weapon>: weapon level n", "Unlocked: x"; **4 lines, then "+n more"** | after_action.gd:546-565; after_action.json `column_lines_max` 4 |
| `last_summary` | xp, rank_ups, challenges[], unlocks[], medals[], weapon_levels[], camos[], map_medals[], cosmetics[], deployment{}, challenge_progress[], squad_orders[], coupons{} | profile_save.gd:1807-1823 |
| Menus | locked rows greyed with the rule in words; Sealed rewards show "???" | card_unlocks.gd:144, :228; cosmetic_unlocks.gd:139-142 |

**There is no "new" marker anywhere.** No profile key records what the player has seen; a grep for unseen / new /
inbox / notification state in `gravelight/ui`, `gravelight/progression` and `profile_save.gd` found none. A reward
claimed from a menu (Deployment tier, Store item, Prestige) has no announcement beyond the screen rebuilding
(menu_stats.gd:149-152).

## 3. How it is wired

| Flow | Who | Evidence |
|---|---|---|
| All progress events | `ProfileSave` (autoload) connects to `GLBus` in `_ready` | profile_save.gd:85-117 |
| Daily, weekly, career, sealed | each peer counts **its own** local player's events into its own profile | profile_save.gd:1535-1536, 1264-1280 |
| Squad Orders | authority (host or solo) counts every human; totals ride the state broadcast; each peer credits its own profile at match end; a client clamps what it takes to known ids and 0..1,000,000 | profile_save.gd:1326-1336, 1349-1356, 1373-1389 |
| Medals | `MedalJudge` exists on the authority only; award goes `Net.send_medal` > `_rpc_medal` (host only) > `ProfileSave.receive_medal` on every peer; the owner peer credits count and XP | profile_save.gd:2199-2200, 2215-2220, 2168-2191; net.gd:833-838, 1592-1596 |
| Citations | `FirstHints` on each peer fires them from its own signals and polls | first_hints.gd:133-178 |
| Match XP and stats | held in `cur_match`, committed in `finish_match()` (game over, back to menu, restart); stats from `GameState.stats` and `cur_match` | profile_save.gd:1489-1517, 1729-1826, 148-155 |
| Unlock list of a match | `cosmetic_snapshot()` at start and end, diffed | profile_save.gd:1515, 1796-1799, 1977-2022 |
| Identity to others | `PlayerIdentity.build_local` > host `sanitize` (unknown id = default, numbers clamped, 4096-byte cap) | player_identity.gd:53-91, 208-260, :16 |
| After-Action sharing | each peer sends its own trimmed `last_summary`; the screen trusts each peer's numbers | after_action.gd:8-13, 116-198 |

**Authority, stated plainly:** only Squad Order totals, medal awards and the match ledger (`GameState.player_stats`)
are decided by the host. Rank, XP, challenge progress, citations, weapon kills and every cosmetic are each peer's own
profile, trusted (player_identity.gd:12-13). The profile is a local JSON file.

**Practice rule:** a match on a `no_progress_maps` map (test_range, test_gym), in Easter Egg Mode, with a changed
feel preset, or in a Cheats lobby writes nothing (profile_save.gd:1497, 1444-1449).

**Classic Rules today:** `GLSettings.values["classic_rules"]`; online the host's value is applied to everyone for the
match (net.gd:1239-1248). `ProfileSave` never reads it (0 hits), so XP, stats, challenges and medals already record
under Classic Rules. Existing gates: survivor traits (game_state.gd:199-201), the Loadout (muster.gd:317-319,
333-334), Store crate weapons (store_armory.gd:17), perk tiers and cap (perk_manager.gd:168, 778-779).

**Test and headless seams:** `ProfileSave.path` (a headless run is forced to `user://_headless_profile.json`,
profile_save.gd:22, 71-72, 558-561), `clock_override` (:46), `today_override` (:60), `live_banner` (:62),
`MedalJudge.judge(events)` pure (medal_judge.gd:63-71), `ChallengeBoard` all static, `CustomCards.dir_override` and
`moments_root_override` (custom_cards.gd:40-41), `MatchMoments.fake_now`, `capture_override` (match_moments.gd:42-43),
`PlayerCard.composed` counter (player_card.gd:40), `Cosmetics.reload()`, `ChallengeBoard.reload()`.

## 4. The work order against what exists

| Clause | Exists? | Evidence | What must be added |
|---|---|---|---|
| A5 profile screen with a service record | Partly: `MenuStats` | menu_stats.gd:23-75 | Player Card at the top, best runs for all 7 maps (today 2), playtime, per-map / per-character / per-mode blocks, sections or tabs instead of one long page, a link to match history |
| A5 favourite weapon | Yes | profile_save.gd:1007-1015; menu_stats.gd:52-54 | Show it with its level, kills, camo and tally; nothing new to compute |
| A5 calling card built from the existing custom cards | Yes, all of it | custom_cards.gd; menu_card_editor.gd:9-11, 62-66; player_card.gd:52 | Only to draw `PlayerCard` on the profile screen and link to the editor |
| A5 challenges and medals earned, as stats | Counts exist, not as stats | `medals` {id:n} profile_save.gd:2185-2186; `challenges_done`, board stores, `sealed_done` | Totals (challenges finished by tab, medals total, citations n/m) on the record; optional `stat_*` showcase rows |
| A5 kills by enemy type, by boss, melee, explosive, vehicle | No in this area | kill info has no enemy id: profile_save.gd:1557-1564; `_on_enemy_killed` drops `_enemy_id` :1529 | The stats reader owns the counters; challenges need `enemy`, `boss`, `explosive`, `vehicle` in the kill info to filter on them |
| A2 camo cosmetics tied to weapon mastery challenges | Yes: 4 challenge camos + kill tiers + class mastery + Nachtglas | camos.json:4-63; profile_save.gd:888-908 | More challenge counters and camo rows if wanted (boss damage, rounds survived with it, long shots); all data plus one counter line each |
| A2 wear cosmetics | **No.** A camo is a tint and a metal value | camos.json:2; outfits have `wear` (outfits.json `wear`), guns do not | A weapon finish or wear slot: data rows, a 4th key in `weapon_cosmetics.<w>`, the identity, the shader input. Not verified: what `WeaponModels.camo_look` can take |
| A2 weapon level from headshots, boss damage, rounds survived | Kills and headshots only | profile_save.gd:1571; progress_math.gd:104-105 | Extra XP sources in `weapon_levels` data and in `_weapon_kill` / a round hook |
| A4 consumables earned through challenges | No reward kind for it | challenge_board.gd:15; `_complete_row` grants an id into `unlocked` :1288-1290 | A reward that carries a count (kind consumable, id, count) and a grant path into an inventory key |
| A4 earned by boss kills | No reward on a boss kill | citations.gd:77-86 pays nothing; first_hints.gd:171-173 | A host-decided grant on `enemy_killed` for boss ids, sent like a medal |
| A4 earned by egg steps | XP only (500 a step) | profile_save.gd:1665-1667 | A grant in `_on_quest_step`, from a data table **outside** the quest files (see 6) |
| A4 earned by round milestones | Medals at 10, 20, 30, 50 pay XP | medals.json:115-162; medal_judge.gd:156-159 | Attach a consumable to a medal row (`reward`), or a new milestone table |
| A9 every new unlock announced once | No. Banner for rank only; the report shows 4 lines; no memory of what was shown | 2.9 | An "unseen" list in the profile, a queue that shows each item once (match end and menu entry) |
| A9 easy to find afterwards | Partly: Challenges > Rewards lists unlocked cards, emblems, titles, flat | menu_challenges.gd:184-206 | A "new" mark on rows and menu entries, cleared on view; a recent-unlocks list on the record |
| A8 gun with a history: tally marks | Yes (Kill Stamps) | weapon_cosmetics.gd:66-128 | Nothing for the marks themselves |
| A8 gun with a history: engravings from deeds, a name, a service record | No | 2.6 last row | Per-weapon record (bosses beaten, best round, maps, first and last used), a name with the name filter, engraving meshes beside the tally |
| A1 prestige, level cap | Rank 60, Prestige 10, Veteran 1000 exist; a Prestige pays a token and an emblem | progression.json; profile_save.gd:659-678 | Another reader's area; note that every cosmetic rule with `rank` treats Prestige > 0 as rank 60 (cosmetic_unlocks.gd:109-113) |

## 5. Extension points

| Need | Attach here | Why |
|---|---|---|
| New challenge events (boss kill, attachment fitted, consumable used, vehicle kill, weapon level reached) | one `_challenge_event("name", info)` call in a `ProfileSave` handler; rows in challenges.json | the same call drives old map challenges and the board (profile_save.gd:1168-1190) |
| New filters (enemy, boss, attachment, vehicle) | `ChallengeBoard.matches` (challenge_board.gd:261-295), `_kill_info` (profile_save.gd:1557-1564), and the whitelist in test_challenge_board.gd:191-194 | one filter set serves every challenge system |
| Weapon mastery challenges per gun | `weapon_levels.challenges` in progression.json + a pair in the loop at profile_save.gd:1575; a camos.json row `kind: challenge` | no new code path; `camo_unlocked_on` already reads the counter (:902-903) |
| Consumable as a challenge reward | `ChallengeBoard.KIND_NAMES` (:15), `ProfileSave.KIND_NAMES` (:761-763), a branch in `_complete_row` (:1288-1290) and `_check_period_bonus` (:1316-1318) | rewards are granted in exactly these two places plus `deployment_claim` (:2104-2108) |
| A consumable on a medal or a milestone | a `reward` key on medals.json rows, read in `award_medal` (profile_save.gd:2178-2191) | the host already decides the medal; the owner peer credits it |
| A boss-kill grant | a new judge-less medal row awarded by the encounter, as `medal_vogelfaenger` is (totenvogel_encounter.gd:533) | host authority and the feed line come free |
| New unlock rule keys (weapon_level, attachment, stat by weapon) | **both** `CosmeticUnlocks.RULE_KEYS` + `rule_met` and `CardUnlocks.RULE_KEYS` + `_one` + `describe` | two evaluators; a key missing in one locks the item (cosmetic_unlocks.gd:92-93) |
| "Announce once" and "new" marks | call sites `_grant_unlock` (profile_save.gd:730-735), the snapshot diff (:1796-1799), `award_medal`, `Citations.award`, `deployment_claim`, the Store grant; show through `RankUpBanner.show_on` (in a match) and a menu toast | every unlock passes one of these; nothing else needs touching |
| Service Record page | extend `MenuStats.build()`; draw the card with `PlayerCardView` as the editor does (menu_card_editor.gd:88-91, 110-114) | same screen class and kit |
| New stats on the card | cards.json `showcase` rows `{"id":"stat_x","stat":"x"}` + a case in `showcase_values` (player_identity.gd:134-141) when the value is not `profile.stats.x` | the prefix check already lets `stat_*` through (:27) |
| Gun history | new profile key per base weapon beside `weapon_challenges`; commit in `_commit_weapons` (profile_save.gd:1831-1847); draw in `WeaponCosmetics.dress` (:86-128) which already finds the stock mount | the mount and merge-mesh code exists |
| Weapon name | reuse `PlayerIdentity.clean_name` / `is_filtered` (player_identity.gd:343-355, not read in full) | the word filter exists |
| Match history with stills | `MatchMoments.record()` (match_moments.gd:788-812) already writes one record per match with moments | join it to the stats reader's history row by `match_id` |

## 6. Hazards

| Hazard | Detail | Evidence |
|---|---|---|
| Egg guard | Hashes every file in data/gravelight/quests/ and bell_ritual.json, per step and per top-level key. A consumable-per-egg-step reward written **into a quest file** breaks the guard for that egg. Keep A4's egg-step table in its own data file keyed by quest id and step id | egg_guard.gd:9, 32-58 |
| Part B and this area | Keep the quest id `map00_radio`: the citation (citations.json:58-64), sealed order `s_egg_radio`, showcase and card `egg` rules, cards.json `eggs`, and map mastery `main_egg` (progression.json map00) all key on it. A new quest file needs a citation or test_citations fails. More steps make weekly `w_eggstep_5` and the 500 XP a step easier and richer on that map | test_citations.gd:49-64; profile_save.gd:1665-1667 |
| UPDATE 39 files | Nothing in this area needs the bell egg, the joined map, perk_layout.json or flight code. `bell_ritual.json` is inside the egg guard; do not put rewards there | egg_guard.gd:50-58 |
| Real profile | Headless runs are redirected; a windowed tool or "Max-level test profile" button must set `ProfileSave.path` to a `_qa_` file first. `CustomCards.dir()` and `MatchMoments.default_root()` pick the real folders only for a windowed run on the real path | profile_save.gd:71-72, 558-561; custom_cards.gd:314-319; match_moments.gd:79-82 |
| Lazy profile keys | `citations`, `eggs_done`, `custom_cosmetics` are added on first write and are not in `new_profile()`, so `shape_error` on import never type-checks them. New keys should go in the defaults and get a migration step (version is 6) | citations.gd:81-83; profile_save.gd:1702-1703, 458-480, :8 |
| Identity size | 4096-byte cap on the whole blob; `fit_weapons` already drops weapon entries to fit. A weapon name, a wear id or engravings per weapon add bytes for up to 48 weapons | player_identity.gd:16, 21, 98-118 |
| Free text on the wire | Today the only free text is the squad tag. A named gun is new free text shown to others, and younger players use this (A6). Filter it, or keep names local | player_identity.gd:4-5 |
| Net authority | Challenge progress, weapon kills, XP and citations are client-side and trusted. A4 ties **gameplay items** to them; A5 wants host-recorded stats. A consumable inventory in the local JSON can be edited | 3, "Authority" |
| Coupon inflation | Each finished challenge pays 20 Coupons, capped 300 a match. Many new mastery challenges raise income | store.json `earn`; profile_save.gd:1806 |
| Two unlock evaluators | A new rule key added to one only either locks the item or shows no rule text | cosmetic_unlocks.gd:28-29; card_unlocks.gd:13-15 |
| Tests that pin data | old pool exactly 14; every reward paid once and mirrored in challenge_rewards.json; sealed reward kinds limited to 4; filter whitelist; medal ids must start `medal_` and need name, icon, rule, xp > 0, cooldown_s | test_challenge_board.gd:155-198; test_medal_judge.gd:18-31 |
| Performance | `Citations.fire` runs on every kill (boss_killed) and was already tuned once; `_board_event` loops four tabs per event with a cached id list; `cosmetic_snapshot` walks every cosmetic and weapon and must stay at match start and end only; a card composition costs 15-27 ms uncached | citations.gd:92-98; profile_save.gd:1264-1280, 1977-2005; player_card.gd:127-129 |
| After-Action cap | A column shows 4 lines. With weapon levels, attachments and consumables a match can unlock far more; the rest collapses to "+n more" | after_action.gd:558-565 |
| Web build | A Web export preset exists (export_presets.cfg:66). No file of this area checks for web. Moments use viewport readback and the WorkerThreadPool; custom cards and PNG export write JPEG/PNG under user://. Behaviour on web is not verified | match_moments.gd:11-13; custom_cards.gd:346-353 |
| Existing permanent bonus | The Kaltenbrunn egg grants an extra perk slot on that map for good, with no Classic Rules check. It predates Part A; rule 3 as written covers Part A bonuses only | profile_save.gd:1521-1526 |
| Citation toast and co-op | `bonus_awarded` is in NetMatch's relayed signal list. Whether a host's citation slip reaches clients is not verified | net_match.gd:52; citations.gd:85 |

## 7. "You decide" inputs

| Call | Options | Recommendation and reason |
|---|---|---|
| Where the Service Record lives | (a) extend `MenuStats`; (b) a new screen and retire Stats | (a), renamed "Service Record" and moved to a main row: the screen, its tests and the Deployment claim already work |
| How consumables are paid by challenges | (a) new reward kind with a count; (b) Coupons only, bought in the Store; (c) both | (c) with small counts: the order lists both sources, and the Store path already exists |
| Which challenges pay consumables | daily / weekly / squad / career / sealed | daily and weekly rows plus the two all-done bonuses: they have no cosmetic reward today (0 of 38 rows), so nothing is displaced and the reward-uniqueness test is untouched |
| Consumables under a client-trusted profile | (a) trust the local inventory; (b) host validates the equipped pack against a sanity cap; (c) server inventory | (b): matches rule 1 and A5's sanity limits without needing the cloud; the cap per match bounds any edit |
| Boss-kill reward shape | (a) a medal row per boss carrying a reward; (b) a citation reward; (c) a separate table | (a): host-decided, relayed, shown in the feed and the report already |
| "Announced once" mechanism | (a) profile list of unseen unlock ids + a queue; (b) a seen-set of everything; (c) session only | (a): small, survives a crash at match end, and gives the "new" marks for free |
| Weapon mastery challenge set | (a) keep the 4 counters; (b) add boss damage, rounds survived, long-range, no-reload streaks | (b) with 3 or 4 more, one camo each: the order names boss damage and rounds survived as weapon progress, and each is one counter |
| "Wear" cosmetics | (a) a finish slot (factory new to battle-worn) chosen by the player; (b) wear that grows with kills; (c) skip | (a) unlocked by weapon level: cosmetic only, and it gives weapon levels a second thing to unlock besides attachments |
| Gun history depth | (a) tally only (exists); (b) + bosses faced, best round, maps as engravings; (c) + a player-given name | (b) and (c), with the name shown to others only after the word filter: the mount and mesh code exist, and it is the one A8 idea already half built |
| Gun name on the wire | (a) local only; (b) filtered and sent | (a) first: no new free text for other players, no identity growth; (b) is a later data change |
| Citations and the new systems | (a) leave as the achievement list; (b) fold into challenges | (a): 17 rows, tested, one per quest; add rows for new bosses and eggs only |
| Old 14 map challenges | keep / retire | keep untouched: a test pins them and their ids are in saved profiles |
| Stat showcase rows for the new A5 stats | add `stat_*` rows / leave | add a few (playtime hours, medals, challenges done): one data row each and one `match` case |

## 8. Tests and smokes

Covering this area now (unit, GUT): test_challenge_board (26), test_medal_judge (11), test_citations (10),
test_player_card (20), test_player_identity (15), test_progression (12), test_progression_u22 (27), test_u32_cards
(19), test_u32_moments (16), test_weapon_cosmetics (10), test_outfits_data (10), test_after_action (11),
test_u30_store (23), test_deployment (5), test_profile_v4 (6), test_menu_rework (27), test_squad_social (34),
test_u11_egg_guard. Smokes (run_smokes.sh globs `gravelight/tools_src/smoke_*.tscn`): smoke_card, smoke_customize,
smoke_store, smoke_webrtc (card, outfit, camo and squad-order checks across two peers).

New ones the order needs here:

| New test or smoke | Checks |
|---|---|
| unit: consumable reward | a daily row with a consumable reward grants the count once; practice and Egg Mode grant nothing; Classic Rules still grants (earned, not used) |
| unit: boss-kill grant | host awards, client credits, bots never; one per boss per match |
| unit: egg-step grant | granted from the separate table; the egg guard digest is unchanged |
| unit: unlock announcements | an unlock enters the unseen list once, is shown once, clears on view; survives save and load |
| unit: new filters and events | `matches()` with enemy / boss / attachment / vehicle; whitelist test extended |
| unit: weapon mastery counters | each new counter fills, commits in `finish_match`, unlocks its camo on that weapon only |
| unit: both evaluators agree | for every rule key, `CosmeticUnlocks` and `CardUnlocks` give the same answer and `describe` is not empty |
| unit: gun history | record commits per weapon; name is filtered; identity stays under SIZE_CAP with 48 named weapons |
| unit: Service Record | builds headless with an empty profile and a max profile; shows all 7 maps |
| unit: migration | a v6 profile gains the new keys; `citations`, `eggs_done`, `custom_cosmetics` survive untouched |
| smoke: service record | opens from the menu, card drawn, every section present, controller focus reaches the bottom |
| smoke: two peers | extend smoke_webrtc: both peers get their own challenge and medal credit; a boss grant reaches the client |

## 9. Open questions for the lead

1. Local `master` already contains this checkout's tip and a merge named for One Front. Does section 0's "branch from
   master" now apply, and may A7 and Part B move up?
2. Who owns the kill-info extension (enemy id, boss, explosive, vehicle)? The stats reader and this area both need it
   in `_on_enemy_killed`; it should be added once.
3. Is the consumable inventory local-only in this update, or does it wait for the cloud sync design?
4. Does rule 2 ("unlocked with XP, challenges and the Coupons") allow consumables in the Store for Coupons from day
   one, given a new player gets a one-time Coupon gift by rank (store.json `grant`)?
5. Should the Kaltenbrunn egg's permanent perk slot be turned off under Classic Rules, or left as it is?
6. May a gun's name be shown to other players at all (younger players, A6), or is it local only?
7. Rename "Stats" to "Service Record" in the menu? The Player Card's own doc comment already uses that name
   (player_card.gd:3-4), so two things would share it.
8. Does the web build need moments and custom cards, or may they be switched off there?
