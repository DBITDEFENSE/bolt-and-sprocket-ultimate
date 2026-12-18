# UPDATE 40 audit: completeness critique

Read-only critique of the notes in `docs/u40/audit/` against `docs/work_orders/UPDATE_40.md` (196 lines, read in full),
written for the lead before `docs/u40/PLAN.md`. Checkout `.wt/u40-00`, branch `u40-00`, HEAD `cfb03e510`. Paths are
relative to the checkout root. "Order :N" is a line of the work order.

Nothing was run: no Godot, no tests, no network. Git was used read-only (`log`, `show`, `grep`, `diff`). One slip to
report: the first command of this run also held a `git status --short`, which is outside the allowed verbs; it changed
nothing. This file is the only file written.

Notes read: the sixteen named in the brief, plus three that were in the folder when this was written
(`polish_audio_feedback.md`, `polish_models_gallery.md`, `polish_menus_text.md`). Those three cite "the next order's
polish section" (polish_models_gallery.md:7-8) and "the owner's sentence" about voice lines (polish_audio_feedback.md:353).
Neither is in this checkout: the order has no line with "gallery" or "polish" and `docs/work_orders/` holds no later
order. Treat their checklists as a quality bar to hold, not as extra clauses of UPDATE 40, unless that text is supplied.

## Base state the plan must start from (git, checked again while writing)

- `master` = `origin/master` = `769181ead` (2026-12-17 22:05:42 -0500, "Merge verified idle armour handling and One
  Front release checks"). `HEAD..master` = 12 commits, `master..HEAD` = 0. Every note that names a base is stale.
- All nine `u39-*` tips are inside master, and master's `PROGRESS.md:3` says One Front and the playtest pass are merged.
  So order :25 applies: branch from master. Fast-forward `u40-00` first: 18 files, +392 / -15, among them
  `gravelight/autoload/net.gd` (+12), `gravelight/bots/bot_perception.gd` (+23), `gravelight/world/front_armour.gd`
  (+4), `data/gravelight/net.json`, three tests and a new `gravelight/tools_src/smoke_front_reserve_online.gd/.tscn`.
  Line numbers the notes cite in `net.gd` and `bot_perception.gd` shift.
- `u39-07` and `u39-09` last moved at 22:02 and 22:05, after the notes were written. That session may still be
  committing: run `git log HEAD..master` at the start of every section.
- The order protects that session's branches and worktrees (order :24). Files it has merged are no longer off limits,
  which changes the "leave it alone" advice in tests_tooling_perf.md:212, store_coupons.md:214,
  polish_menus_text.md:323, polish_audio_feedback.md (7.3) and polish_models_gallery.md (4.E).
- T-numbers: the highest is T-514 (master, `docs/DECISIONS.md:1674`); HEAD stops at T-509. The first free number is
  T-515. Check again at each merge.
- `docs/work_orders/UPDATE_40.md` and `docs/u40/` are tracked on no branch (`git log --all -- <paths>` is empty).
  Commit them with PLAN.md by path.
- The only `u40` branch is the local `u40-00`; no `codex/*` branch is newer than 2026-12-14. Nothing in git shows a
  second session working on this order (its line 3 addresses another agent).
- master's morning report: the full suite passed 4,038 tests on `f2ad7d82f`; "Min-spec hardware, a live browser, an
  Internet lobby and two complete quest playthroughs still need verification".

## Clause coverage table

OK = the notes say what exists and where to extend, with a path and line. PART = what exists is established, but an
extension point, a number or a decision is missing, stale or contradicted. GAP = the notes are silent or only assert.

### Standing rules and the override (order :6-16)

| Order | Clause | Status | Established by | Missing, stale or wrong |
|---|---|---|---|---|
| :7 | Tuning in data | OK | every note names its data file | - |
| :8 | Tests and smokes; a branch and worktree per section; master launches | PART | tests_tooling_perf.md:143 (`tools/wt_import_copy.sh` once before any Godot pass), :186-195, :240-250 | `tools/run_smokes.sh` ignores RESULT lines (:202) and `check_scripts.gd` skips `gravelight/progression` (:201): "green" needs both closed or read by hand. No note says how a section reaches master without switching the shared main checkout; u39_playtest_overlap.md:76 only records that the other session used a detached `u39-publish` worktree. |
| :9 | PROGRESS.md resume line; next T-number | PART | u39_playtest_overlap.md:69, online_friends_supabase.md:351, progression_levels.md:280 | all stale: first free is T-515; master's `PROGRESS.md:3` holds UPDATE 39's resume line |
| :10 | Licensed assets, licence gate, no insignia | OK | polish_models_gallery.md (sections 3, 4.A); polish_audio_feedback.md:194-195 (own synthesis); menus_ui.md:223 (`tools/gen_icons_u37.py`); canon_tone | rows for `assets/ours` in docs/ASSETS.md are written by hand; the manifest check walks `assets/third_party` only |
| :11 | A trailer with every player-facing merge; the wiki picks up everything new | PART | menus_ui.md:226; tests_tooling_perf.md:168, :191, :223, :225; u39_playtest_overlap.md:135 (pins in `launcher/tests/check.js:132, 222, 593-610`) | open question at u39_playtest_overlap.md:216: one trailer at the finish (order :182) or one per merged section (order :11, eleven merges under :178). No note recommends. Needs a logged call. |
| :12 | Never kill a foreign Godot; off-screen rendered runs approved | OK | polish_models_gallery.md:232-235; tests_tooling_perf.md:213 | - |
| - | The real profile in windowed runs | OK | profile_save.md:137-138, :169, :218; menus_ui.md:154, :236; bots.md:183; challenges_medals_cards.md:271; tests_tooling_perf.md:203; quests_egg.md:216 | consistent: a windowed tool or test-profile button sets a `user://_qa_*` path before the first load and stays out of sync, boards and the live friends service |
| :14 | Egg guard override, first map's egg only | OK, scope corrected | quests_egg; bots.md:181; tests_tooling_perf.md:199-200 | three notes describe the guard too narrowly (W3). Settled here: `gravelight/tools_src/egg_guard_snapshot.gd:6-9` rewrites the whole fixture, which bots.md:181 left unverified. Procedure in "Facts in hand" 6. |
| :16 | Unattended; stand-ins; NEEDS_DEVIN | OK | owner-only steps are named across the notes | collected at the end of Gaps |

### Section 0 (order :22-40)

| Order | Clause | Status | Established by | Missing, stale or wrong |
|---|---|---|---|---|
| :24-26 | Branch rule | settled above | every note | stale everywhere (W5, W6) |
| :29-31 | Code and data to read | OK | challenges_medals_cards, store_coupons, progression_levels, online_friends_supabase, weapons_core.md:47, vehicles, perks | migration 0005 is written and not applied (owner) |
| :32 | Docs to read | PART | STORE, ONLINE, WEAPON_MODELS, PERFORMANCE and CANON have readers | `docs/THE_BAR.md` (1087 lines) was read by nobody: canon_tone.md:41 "grep hits / headings only", polish_audio_feedback.md:25 "grep only". Gap 7. |
| :33 | Tier effects and the range sandbox, if landed | OK | weapons_core.md:110 (tier effects, `f7621c1e2`), :135-137 | - |
| :36 | PLAN: what exists and what to add, per section | PART | sections below | the in-match side of A4 and of two A1 slots (Gap 1); A8 own ideas (Gap 7) |
| :37 | PLAN: every unlock, level curve and cap in one table | PART | progression_levels.md:47-55 (curve, totals, 31 rank rows by kind), :174-195; weapons_core.md:117-119, :133 | counts and examples, not rows; progression_levels.md:175 asks for the table instead of giving it; no note proposes a weapon level for any attachment option. Gap 4. |
| :38 | PLAN: the save and sync design | PART | profile_save.md:210-220; online_friends_supabase.md:299-314 | the two designs disagree (Contradictions 8, 9, 10, 15); Gaps 2, 3, 6 |
| :39 | PLAN: own ideas for A8 | GAP | - | see A8 |
| :40 | PLAN: an answer to every "you decide" | PART | every note ends with recommendations | cap, curve, prestige (order :55): progression_levels.md:174-176, :234-247. Loadout guns against the economy (:71): two different answers (Contradiction 4). Consumables' name (:86): canon_tone. Other crewed vehicles (:127): vehicles.md:170, :226. Which three A8 ideas (:134): open. |

### Part A rules (order :48-51)

| Order | Clause | Status | Established by | Missing, stale or wrong |
|---|---|---|---|---|
| :49 | Rule 1: never overpowered; capped; a new player still matters | OK | progression_levels.md:150-168, :182; bots.md:197-204 (paired runs, a pass rule fixed before the run, homage on and off) | bots.md:189: every Map 0 bot run with three bots ended on round 10, so "past round 10" needs runs that live past it; bots.md:204 answers it |
| :50 | Rule 2: earned by playing; no return timers | PART | store_coupons.md:181, :183, :236 | Contradiction 11. One call needed for the daily bonus, the Featured discount, the daily and weekly board and the Deployment window. |
| :51 | Rule 3: Classic Rules switches off every Part A gameplay bonus; stats and XP still recorded | OK | progression_levels.md:150-168, :192-193, :208, :216, :246, :263; store_coupons.md:254; u39_playtest_overlap.md:176 | what PLAN.md still has to write is in "Facts in hand" 3; perks.md:143 is wrong on one row (W2) |

### A1 (order :53-62)

| Order | Clause | Status | Established by | Missing, stale or wrong |
|---|---|---|---|---|
| :55 | Rank, XP, cap, curve, prestige | OK | progression_levels.md:47-55, :174-176, :234-247 | the table (Gap 4) |
| :57 | Starting weapon from a limited low-power list | PART | progression_levels.md:178, :237; store_coupons.md:238; weapons_core.md:226 | three different lists (Contradiction 3) |
| :58 | Starting perk, lowest tier, one late slot | OK | progression_levels.md:179; perks.md:157, :168 (grant after `PerkManager.reset_match`, map_root.gd:204) | wording (Contradiction 5, W4) |
| :59 | Starting consumable | GAP | progression_levels.md:180 ("kit key; depends on A4") | nothing behind the slot in a match (Gap 1). A1 is built before A4 (order :178): no note says whether the slot ships empty, hidden or stubbed. |
| :60 | A piece of equipment | PART | progression_levels.md:115, :181 | one lethal and one tactical exist; nobody audited input, HUD, net ops or bot use for a chosen piece (Gap 1) |
| :61 | Irrelevant by round 10 | OK | progression_levels.md:182; bots.md:203 | - |
| :62 | Several named loadouts, picked in the lobby; bots get loadouts | OK | progression_levels.md:183-185, :199; menus_ui.md:164; bots.md:196-199; polish_menus_text.md:221, :243 | the kit's rank is trusted by the host (progression_levels.md:219): see "Facts in hand" 2 |

### A2 (order :64-74)

| Order | Clause | Status | Established by | Missing, stale or wrong |
|---|---|---|---|---|
| :66 | Weapon level from kills, headshots, boss damage, rounds survived | PART | weapons_core.md:133, :163; progression_levels.md:186-189; challenges_medals_cards.md:235 | boss damage: `enemy_damaged` has no weapon id and fires on the host only (progression_levels.md:188; stats_after_action.md:117, :183), and "boss" has three definitions in code (Gap 5) |
| :67 | Attachment kinds, then a small Nachtglas set | PART | weapons_core.md:114-119, :165, :224; weapon_models_ads.md:110-115, :212-216, :285 | no level per option (progression_levels.md:190 names the need only). Gap 4. |
| :68 | Every attachment is a trade-off | PART | weapons_core.md:168, :225 | the recommended pass leaves bench-only parts without a drawback, which is not the clause as written (Contradiction 16); needs the per-option rows (Gap 4) |
| :69 | Model every attachment; first person, third person, wall buy, menus | PART | weapons_core.md:123, :169; weapon_models_ads; polish_models_gallery.md (2, 4.B, 5.2) | the wall buy mounts a plain gun today (weapons_core.md:137). Pipeline open: `front_metal` output or the wonder pipeline (polish_models_gallery.md:308-309). No written budget per part (proposal :303-304). Image-to-3D stack absent (owner). New GLBs under `assets/ours/weapons` land in the web main pack (Gap 6). |
| :70 | Gunsmith screen | OK | weapons_core.md:121, :124 (bench UI with stat bars, automatic orbit); menus_ui.md:243, :255; polish_menus_text.md:244 | cost on the web build and min-spec (Gap 6) |
| :71 | Loadout guns against the match economy | PART | store_coupons.md:237; weapons_core.md:186-187, :222 | Contradiction 4; the hook sites are under-counted and one re-entry is unsafe ("Facts in hand" 1) |
| :72 | Works with the Crucible and the tier effects | OK | weapons_core.md:110, :120, :147-150 | - |
| :73 | ads_check, every weapon, every sight, three FOVs | OK | weapon_models_ads.md:287-290; polish_models_gallery.md:246-247 | no run-time baseline |
| :74 | Camo and wear tied to mastery | PART | challenges_medals_cards.md:233, :295 | wear: `WeaponModels.camo_look` not verified (challenges_medals_cards.md:234) |

### A3 (order :76-81)

| Order | Clause | Status | Established by | Missing, stale or wrong |
|---|---|---|---|---|
| :78 | Menu upgrade track, paid with what is earned | OK | perks.md:199; store_coupons.md:183 | - |
| :79 | A behaviour or visible effect; own look and sound on trigger | OK | perks.md:98 (`perk_proc` is not networked), :134-138, :166, :188, :232; polish_audio_feedback.md:248-249 | - |
| :80 | Keep the two systems easy to tell apart | PART | progression_levels.md:238; perks.md:205 | Contradiction 5; W4 |
| :81 | Start slot uses the lowest tier | OK | perks.md:157, :168 | - |

### A4 (order :83-90)

| Order | Clause | Status | Established by | Missing, stale or wrong |
|---|---|---|---|---|
| :85 | Equipped before a match, triggered during it | GAP | equip side: progression_levels.md:199; store_coupons.md:186 | the trigger, the effect, the state and the HUD in a match (Gap 1) |
| :86 | Original name, look, fiction | OK | canon_tone (name options, candidate list, :192) | - |
| :87 | About twenty, in tiers | PART | canon_tone candidates | the effects are described; none is mapped to an existing primitive in code (Gap 1) |
| :88 | Earned by milestones, challenges, boss kills, egg steps, the Store | OK | challenges_medals_cards.md:236-239; store_coupons.md:215, :234-235; quests_egg.md:199 | boss kills need Gap 5 |
| :89 | A limited pack per match, cooldowns | PART | store_coupons.md:217, :257 (host-side caps as a principle) | where pack and cooldown state live and replicate (Gap 1) |
| :90 | None skips an egg step or trivialises a boss | PART | canon_tone.md:245 (the candidate list is written to the rule: "None opens a door, skips a step or touches a boss") | a design intent only; which effect primitives can reach a quest step or a boss, and how the code refuses them, is in Gaps 1 and 5 |

### A5 (order :92-110)

| Order | Clause | Status | Established by | Missing, stale or wrong |
|---|---|---|---|---|
| :95 | Time played: total, per map, character, mode | PART | profile_save.md:113; stats_after_action.md:270 | the proposed invariant at stats_after_action.md:292 cannot hold on a migrated save (W13) |
| :96 | Kills by weapon, enemy type, boss, headshot, melee, explosive, vehicle | PART | profile_save.md:151; stats_after_action.md:177 | which fields a client's kill carries to the host (Gap 2); the boss list (Gap 5); Sherman kills go to player 0 (stats_after_action.md:307) |
| :97 | Accuracy, damage dealt and taken, downs, revives, deaths | PART | profile_save.md:154; stats_after_action.md:148, :183, :185, :273-274 | which numbers the host can count itself (Gap 2) |
| :98-99 | Rounds, matches, Scrip, doors, perks, crate, Crucible | OK | stats_after_action.md:191-193, :267, :271 | - |
| :100 | Egg steps and completions, best times | OK | quests_egg.md:199; stats_after_action.md:275 | skipped steps must not count (menus_ui.md:239; quests_egg.md:216) |
| :101 | Vehicles: time, kills, flights, landings, crashes | OK | stats_after_action.md:148, :202-203, :242; vehicles.md:64, :143, :171-173, :203 | `landed` is the client's word outside One Front (vehicles.md:203) |
| :102 | Consumables used, challenges and medals earned | PART | challenges_medals_cards.md:231; profile_save.md:159 | Contradiction 12 |
| :105 | Profile screen | OK | menus_ui; challenges_medals_cards; polish_menus_text.md:80-84, :249 | "Service Record" is in `OLD_WORDS` (`gravelight/tests/unit/test_menu_rework.gd:7-8`) |
| :106 | Match history: the last 50, a full report each | PART | profile_save.md:161, :211; stats_after_action.md:217, :268, :294; menus_ui.md:187 | what a full report stores and how big 50 are (Gap 3); W10 |
| :107 | A richer end-of-match screen | OK | stats_after_action; polish_audio_feedback.md:226-230 | - |
| :108 | Leaderboards: per map, friends and global, solo and squad | PART | online_friends_supabase.md:303; stats_after_action.md:269; profile_save.md:217 | three trust designs (Contradiction 10); live tables need the owner |
| :109 | Launcher: hours and a short summary | OK | menus_ui.md:237 | rebuilding the launcher is an owner step |
| :110 | Recorded by the host or server; sanity limits | PART | stats_after_action.md:226, :249, :265-266, :272; profile_save.md:175, :217; challenges_medals_cards.md:198 | Gap 2; W12 |

### A6 (order :112-120)

| Order | Clause | Status | Established by | Missing, stale or wrong |
|---|---|---|---|---|
| :115 | Friends list, status, map and round, invite, join, recent players | OK | online_friends_supabase.md:126-129 | - |
| :116 | Parties that stay together | OK as a decision | online_friends_supabase (the lobby is the party; no host migration) | log it |
| :117 | Compare stats with a friend | PART | online_friends_supabase.md:198, :300 | the public summary row and its cap |
| :118 | Privacy and safety; migrations and RLS; no secret key in the client | PART | online_friends_supabase.md:190; polish_menus_text.md:204-232 | no mute exists; a name is saved unfiltered and filtered only when received (polish_menus_text.md:330), so each new upload path needs the filter and an SQL cap |
| :119 | A seam for Steam, no SDK | OK | online_friends_supabase; profile_save.md:214 | - |
| :120 | Save locally, sync when signed in; offline never loses; version and migrate | PART | profile_save.md:189-191, :210-220; online_friends_supabase.md:193, :299-314 | "signed in" is settled by both readers as the friends id and device secret; what is unsettled is in Contradictions 8, 9, 15 and Gaps 3, 6 |

### A7 (order :122-130)

| Order | Clause | Status | Established by | Missing, stale or wrong |
|---|---|---|---|---|
| :125-127 | Jet, Sherman, bomber and others | OK | vehicles.md:56, :170, :224, :226; polish_models_gallery.md (4.C) | the Ho 229 lod0 cap leaves 184 triangles (`test_u23_ho229_model.gd:252`) |
| :128 | Vehicle XP from flying, fighting, bringing it home | OK | vehicles.md:173, :203, :253 | - |
| :129-130 | Bots pick loadouts; visible parts modelled | OK | bots.md:208; polish_models_gallery.md (4.C) | - |

### A8 (order :132-140)

| Order | Clause | Status | Established by | Missing, stale or wrong |
|---|---|---|---|---|
| :134 | At least five own ideas, build three, log why | GAP | - | I found no A8 idea beyond the order's six starting points in any note |
| :135 | A gun with a history | PART | canon_tone.md:147; challenges_medals_cards.md:142, :242-243, :297; weapons_core.md:180 | the per-weapon record and name have no owner (weapons_core.md:180 "not my area") |
| :136 | Fallen tags | PART | canon_tone.md:146, :154, :311; online_friends_supabase.md:197, :310 | no bus signal carries where a run ended (`gravelight/autoload/event_bus.gd:10, :31`) |
| :137 | Squad kits | GAP | - | no note mentions it |
| :138 | A field workshop | OK | weapons_core.md:179, :228 | - |
| :139 | Crew roles | PART | vehicles.md:170, :224; stats_after_action.md:307 | - |
| :140 | Rivalries | PART | online_friends_supabase.md:198 | depends on the public summary row |

### A9 (order :142-146)

| Order | Clause | Status | Established by | Missing, stale or wrong |
|---|---|---|---|---|
| :144 | One front end, ten places | OK | menus_ui.md:164-167, :255-265; polish_menus_text.md:234-251 | pins to change in the same commit: `test_menu_scene.gd:148-169`, `smoke_menus.gd:195`, `smoke_menus_pad.gd:340`, `OLD_WORDS` |
| :145 | Fast, readable, good with a controller | PART | menus_ui.md:173; polish_menus_text.md (3.2, 5.1) | no open-time budget exists (proposal at polish_menus_text.md:347-348); Store and Friends tab bars have no shoulder-button handler; never tried with a real pad |
| :146 | Every unlock announced once, easy to find | OK | progression_levels.md:194; polish_audio_feedback.md (4.0, 4.1); polish_menus_text.md (4.5) | the "seen" list is new save data (Gap 3) |

### Part B (order :150-163)

| Order | Clause | Status | Established by | Missing, stale or wrong |
|---|---|---|---|---|
| :152 | Which egg | OK | quests_egg; bots.md:182; tests_tooling_perf.md:200: `map00_radio.json`, steps `s1_notes`, `s2_tune` | menus_ui.md:199 names the wrong egg (W1) |
| :154 | About twice as many steps; mixed kinds | PART | quests_egg.md:62 (step types), :180; bots.md:205 | two steps today, so twice is four, yet the same bullets ask seven kinds, four areas, a boss item and silly steps. PLAN.md needs a number and a logged reason. |
| :155 | The whole map | OK | quests_egg.md:123 and its zone table | - |
| :156 | An item taken from a boss in the church | OK | quests_egg.md:132, :208, :235-236; bots.md:207 | canon_tone and u39_playtest_overlap found no church boss (W9) |
| :157-159 | Silly steps; hinted; retry; solo and squad | OK | canon_tone.md:301; quests_egg.md:41, :180, :221 | - |
| :160 | Bots can finish; planner; soak | OK | bots.md:178-182, :205-209 | - |
| :161 | The final reward stays; a small part-way reward | OK | quests_egg.md:240 | hard check in "Facts in hand" 6 |
| :162 | Voice lines through bake and lip-sync | PART | tests_tooling_perf.md:127; polish_audio_feedback.md:232-247 | key and quota are the owner's; the stand-in is the `missing` list with a reason |
| :163 | Quest data, wiki, guard for this egg only | OK | bots.md:181 | "Facts in hand" 6 |

### Section 10 (order :167-172)

| Order | Clause | Status | Established by | Missing, stale or wrong |
|---|---|---|---|---|
| :169 | Full suite and every smoke | OK | tests_tooling_perf | see order :8 above |
| :169 | Smokes: weapon level and unlock; fit and see; loadout at spawn; perk upgrade; stats read back; save migrated; friends invite and join; vehicle loadout; every egg step | OK | weapons_core; weapon_models_ads; perks.md:232; profile_save.md:244; stats_after_action.md:285-295; vehicles.md:253; bots.md:209; tests_tooling_perf.md:240-250 | a real v6 save as fixture is an owner item (profile_save.md:259) |
| :169 | Smoke: a consumable used | GAP | named only (tests_tooling_perf.md:157; store_coupons.md:259) | Gap 1 |
| :169 | Smoke: two peers, both players' progress recorded | OK | stats_after_action.md:282 (`smoke_webrtc`) | settled here: `gravelight/tools_src/smoke_evac_online.gd:38` gives each role its own `user://_qa_*` profile; master adds `smoke_front_reserve_online` (a late guest, a drop, a rejoin). What it should assert depends on Gap 2. |
| :170 | Balance soak, new against max | OK | bots.md:184, :188-190, :201-204 | - |
| :171 | Performance: frame budget, min-spec, web | PART | tests_tooling_perf.md:206-210; polish_models_gallery.md (2.1) | map00 already draws 6,002 calls against a budget of 2,500 and the Inn is outside the browser budget (`docs/PERFORMANCE.md:18, :109-110, :193`), so the clause cannot pass literally: define it as no regression plus the menu budget. Min-spec hardware and a live browser were never verified. Gap 6. |
| :172 | Security pass | PART | online_friends_supabase.md:190 and its hazards | the tests are mock and SQL-text only; the live check is the owner's |

### Sections 11, 12 and DONE WHEN (order :174-196)

| Order | Clause | Status | Established by | Missing, stale or wrong |
|---|---|---|---|---|
| :176 | Commit, PROGRESS entry and RESUME HERE per section | OK | - | - |
| :178 | Order of sections; merge each when green | PART | profile_save.md:191, :212 | A1 lands before A3 and A4, so its slots need a stated interim; version steps (Contradiction 9); merge mechanics (order :8 above) |
| :182 | Trailer shots | PART | tests_tooling_perf.md:168, :191, :225 | the consumable shot depends on Gap 1 |
| :183 | Play.bat buttons | OK | menus_ui.md:197, :221, :239, :296; profile_save.md:218; quests_egg.md:188 | "step select" must target `map00_radio` (W1) |
| :184-186 | Merge, push, reports | OK | - | owner-only list at the end of Gaps |
| :190-196 | DONE WHEN | follows the rows above | - | - |

## Spot checks

47 claims, at least one from each of the 19 notes, were opened in the code or in git during this run. 35 held; 12
were wrong, misleading or stale. Line numbers are as read at HEAD `cfb03e510`.

| # | Note and claim | Evidence | Result |
|---|---|---|---|
| S1 | profile_save.md:189: this build keeps a newer file's version and unknown keys | `gravelight/autoload/profile_save.gd:221-227, :315-338`; import does refuse a newer file (:442-443) | holds |
| S2 | profile_save.md:191: no refill without a version bump | `profile_save.gd:580-582` | holds |
| S3 | profile_save.md:194; stats_after_action.md:268: a save is an indented rewrite plus a backup rotation | `profile_save.gd:557-577, :358-367` | holds |
| S4 | profile_save.md:151: kills credit the local player only, enemy id ignored | `profile_save.gd:1529-1536` | holds |
| S5 | stats_after_action.md:158: the host builds the game-over stats; each peer commits on `GLBus.game_over` | `gravelight/maps/map_root.gd:582-608`; `profile_save.gd:1722-1723` (the stats argument is unused) | holds |
| S6 | stats_after_action.md:102, :217: MatchMoments keeps 20 and only matches with a still | `gravelight/world/match_moments.gd:767-769, :781` | holds |
| S7 | stats_after_action.md:89: report caps | `data/gravelight/after_action.json:3-19`; `gravelight/ui/after_action.gd:116` | holds |
| S8 | stats_after_action.md:265: "`player_stats` is already replicated" | `gravelight/autoload/game_state.gd:30, :81, :295-300`; no reference in `gravelight/net/net_match.gd` | misleading (W12) |
| S9 | progression_levels.md:47: rank curve | `data/gravelight/progression.json:3-8` | holds |
| S10 | progression_levels.md:157: the Muster kit is off under Classic Rules, latched | `gravelight/player/muster.gd:316-334` | holds |
| S11 | progression_levels.md:216: the pause menu writes the live setting; the lobby value is applied at match start | `gravelight/ui/pause_menu.gd:672`; `gravelight/autoload/net.gd:1239-1250, :1265-1277` | holds |
| S12 | progression_levels.md:159: tonic cap 6, Classic 4, latched | `gravelight/autoload/perk_manager.gd:164-177` | holds |
| S13 | perks.md:143: the bots' bonus perk is off under Classic Rules | `gravelight/bots/bot_squad.gd:209-231, :282-285, :375-378`; `gravelight/bots/bot_config.gd:245-247` | wrong (W2) |
| S14 | perks.md:182: the egg guard hashes quest files only | `gravelight/tools_src/egg_guard.gd:33-60`; fixture `gravelight/tests/fixtures/u11_egg_guard.json:2-4` | wrong (W3) |
| S15 | perks.md:205: rename the loadout text to "Field Habit" | `gravelight/tests/unit/test_menu_rework.gd:7-8` | wrong (W4) |
| S16 | weapons_core.md:147: an op on a puppet holder is forwarded to its owner | `gravelight/weapons/weapon_holder.gd:597-602` | holds |
| S17 | weapons_core.md:149: the kit survives the Crucible | `gravelight/world/crucible.gd:507-519` | holds, with a consequence ("Facts in hand" 1) |
| S18 | weapons_core: the kit rides the net entry as "slot:option" strings | `gravelight/weapons/weapon_kit.gd:431-449` | holds |
| S19 | weapons_core.md:204: hit damage is clamped | `gravelight/net/net_match.gd:503-511` (200000) | holds |
| S20 | weapons_core.md:187: the build hook covers "wall, crate, bell claim and sandbox" | 16 `give_weapon(` calls in 12 files | misleading (W11) |
| S21 | weapon_models_ads.md:305: `test_m1911_kit.gd` has 20 tests | 19 | wrong (W8) |
| S22 | weapon_models_ads: the model fitter has a hard-coded slot list | `gravelight/weapons/weapon_kit_models.gd:61` | holds |
| S23 | store_coupons: earn numbers; nothing random | `data/gravelight/store.json:14-19` | holds |
| S24 | menus_ui, challenges_medals_cards: banned old menu words | `test_menu_rework.gd:7-8` | holds |
| S25 | online_friends_supabase.md:47-48: one writing PC; a move trades a one-use ticket; the old PC ends MOVED | `gravelight/net/friends_service.gd:33, :377, :441-448`; `supabase/migrations/0004_friends.sql:776-843` | holds |
| S26 | online_friends_supabase: auth and sweep functions | `0004_friends.sql:269, :352` | holds |
| S27 | menus_ui.md:243: the menu model stage | `gravelight/ui/menu_model_view.gd:54-63` | holds |
| S28 | menus_ui: main column; ten screens in the smokes | `gravelight/ui/main_menu.gd:351-361, :385-391, :416`; `gravelight/tools_src/smoke_menus.gd:195`, `smoke_menus_pad.gd:340` | holds |
| S29 | menus_ui.md:199: the first map's egg is `map01_requiem`, 13 steps | fixture `u11_egg_guard.json:5-15`: `map00_radio.json`, `s1_notes`, `s2_tune` | wrong (W1) |
| S30 | menus_ui.md:108: MatchMoments writes a `match.json` per match | `match_moments.gd:767-769` | misleading (W10) |
| S31 | vehicles: bomb damage source `jet_bomb` | `gravelight/world/jet/jet_flight.gd:1750, :1761`; `jet_crash` :1258 | holds |
| S32 | vehicles.md:3: 71 commits past master `88a45bae9` | git | stale (W6) |
| S33 | quests_egg.md:125: no ride signal on the bus | `gravelight/autoload/event_bus.gd` (no vehicle, ride or flight signal) | holds |
| S34 | quests_egg.md:132: the choir-loft Foreman | `gravelight/world/choir_loft.gd:82-101`; `map_root.gd:185-188` | holds |
| S35 | canon_tone.md:113: no boss tied to the church found | same | misleading (W9) |
| S36 | bots.md:182: the soak hard-codes the short egg | `tools_src/ai_soak.gd:307-309, :706-714, :857-860` | holds |
| S37 | bots.md:181; tests_tooling_perf.md:199-200: guard scope and file count | `gravelight/tests/unit/test_u11_egg_guard.gd:13, :20-23` | holds |
| S38 | tests_tooling_perf.md:206-208: web pack rules and headroom | `tools_src/web_pack_lists.gd:27-37, :57`; `docs/PERFORMANCE.md:51, :58` | holds |
| S39 | tests_tooling_perf.md:210: map00 is over the draw-call budget | `docs/PERFORMANCE.md:18, :193` | holds |
| S40 | u39_playtest_overlap.md:69: "UPDATE 40 starts at T-514" | master `docs/DECISIONS.md:1674` | stale (W7) |
| S41 | every note: master is `f2ad7d82f`, HEAD + 7 | git | stale (W5) |
| S42 | polish_audio_feedback.md (2.5): `play_2d`, `has_sound` | `gravelight/autoload/audio_director.gd:489, :136` | holds |
| S43 | polish_audio_feedback.md (B1): banner hold, fade and sound | `gravelight/ui/rank_up_banner.gd:10-11, :31` | holds |
| S44 | polish_menus_text.md (2.5): the masthead constant and the test that pins it | `core/game.gd:5`; `gravelight/tests/unit/test_game_mode_name.gd:11-12` | holds |
| S45 | polish_menus_text.md (2.2): kit helpers | `gravelight/ui/menu_kit.gd:660, :776, :800, :953, :981, :1004` | holds |
| S46 | polish_models_gallery.md (4.C): Ho 229 lod0 cap | `gravelight/tests/unit/test_u23_ho229_model.gd:252` | holds |
| S47 | polish_models_gallery.md:7-8: the order never says "gallery" | grep of the order | holds |

### Wrong, misleading or stale, with the correct fact

- **W1. menus_ui.md:199 and :309** name `map01_requiem` (13 steps) as the first map's egg for the step-select button
  (hedged at :309). That quest belongs to Kaltenbrunn. The first map's only quest file is `map00_radio.json`, two
  steps: `s1_notes`, `s2_tune`.
- **W2. perks.md:143** says the bots' bonus perk is off under Classic Rules. Only the late kit (`bot_squad.gd:282-285`)
  and the round-30 kit (:375-378) are gated. `_assign_bonus_perks` (:209-231) depends only on
  `BotConfig.bonus_enabled` (`bot_config.gd:245-247`). bots.md:145 and progression_levels.md:166 have it right.
- **W3. perks.md:182, stats_after_action.md:243, weapons_core.md:213** say the egg guard covers quest files only.
  `digest_all()` also adds a reduced `bell_ritual.json` entry (`egg_guard.gd:51-59`; fixture :2-4), and each quest
  file is pinned as a whole, per top-level key and per step, so reward ids inside a quest file are pinned (this
  answers the "not verified" at weapons_core.md:213). Keys that start with "_" are not hashed (`egg_guard.gd:13-20`).
- **W4. perks.md:205** recommends the wording "Field Habit". `OLD_WORDS` (`test_menu_rework.gd:7-8`) forbids it on
  every menu page, and `test_muster.gd:142-148` pins "Starting perks".
- **W5. The base.** profile_save.md:202, :254; stats_after_action.md:241, :305; perks.md:180; weapons_core.md:200;
  weapon_models_ads.md:260, :328; menus_ui.md:233, :303; online_friends_supabase.md:350; store_coupons.md:213;
  challenges_medals_cards.md:6-8; progression_levels.md:273; quests_egg.md:270; bots.md:233;
  u39_playtest_overlap.md:5, :76, :91, :168, :207 all say master is `f2ad7d82f`, 7 ahead. It is `769181ead`, 12
  ahead, and every `u39-*` tip is inside it. The notes that looked had the direction right; the tip has moved.
- **W6. vehicles.md:3** ("71 commits past master `88a45bae9`") was measured against an old origin/master. Master now
  contains HEAD and is ahead of it.
- **W7. T-numbers.** u39_playtest_overlap.md:69 ("UPDATE 40 starts at T-514"), online_friends_supabase.md:351
  ("T-512 or higher") and progression_levels.md:280 are stale: T-513 and T-514 are taken on master. Start at T-515.
  u39_playtest_overlap.md:78, :93, :129, :169-170, :208 still treat `front_armour.gd` and the T-513 commit as unmerged.
- **W8. weapon_models_ads.md:305**: `test_m1911_kit.gd` has 19 tests, not 20.
- **W9. canon_tone.md:113, :145, :362** ("No boss tied to the church was found") and **u39_playtest_overlap.md:107**
  ("Not verified which boss lives in the church"): `gravelight/world/choir_loft.gd:94-98` summons a `foreman` at the
  organ when a human reaches the choir-loft landing with the church open (attached at `map_root.gd:185-188`). It is
  human-only (:85) and fires once a match. quests_egg.md:132 has it right.
- **W10. menus_ui.md:108, :314**: MatchMoments does not write a `match.json` per match. It writes one only when a
  moment was kept and prunes to 20 (`match_moments.gd:767-769, :781`). It is not a match history.
- **W11. Smaller.** menus_ui.md:257 says "Optic slot"; the slot id is `sights`. profile_save.md:160 says nothing is
  to add for challenges and medals earned, while challenges_medals_cards.md:231 shows the totals are missing.
  weapons_core.md:187 lists four places for the saved-build hook; there are 16 call sites in 12 files.
- **W12. stats_after_action.md:265** ("`player_stats` is already replicated and shipped at game over"): every peer
  counts its own copy from relayed events. The host's copy is not in the periodic snapshot (no reference in
  `net_match.gd`) and reaches a client only inside `_rpc_game_over` (`map_root.gd:582-608`). The same note says a
  rejoining client's copy is not repaired (:249), and profile_save.md:175 says "not verified".
- **W13. stats_after_action.md:292** proposes the test "map / character / mode sums equal `playtime_seconds`". On a
  migrated save the hours before UPDATE 40 have no bucket, and an older build that loads the newer file keeps it and
  advances only the total (S1). Derive an "earlier" remainder as the total minus the buckets and test that it never
  goes negative.

## Contradictions

1. **The first map's egg.** menus_ui.md:199, :309 (`map01_requiem`) against quests_egg, bots.md:182, canon_tone,
   u39_playtest_overlap and tests_tooling_perf.md:200 (`map00_radio`, two steps). The second is right.
2. **The base.** vehicles.md:3 (71 past `88a45bae9`) against the others (`f2ad7d82f`, HEAD + 7). Both are stale.
3. **Starting weapon list (order :57).** store_coupons.md:238 (any gun with a wall price up to 600: Kar98k, Mosin, M1
   Carbine, M1 Garand) against weapons_core.md:226 (the four sidearms only; a free Kar98k deletes the first wall buy)
   against progression_levels.md:237 (the sidearm list grows; non-pistol rows capped in reserve ammo).
4. **Saved build against the match economy (order :71).** store_coupons.md:237 (the build arrives free) against
   weapons_core.md:222 (only sidegrade-flagged parts arrive free; the rest stay bench purchases with a one-press refit).
5. **"Starting perk" wording (order :80).** progression_levels.md:238 (keep "Starting perks", name the new slot
   "Starting Tonic") against perks.md:205 (rename to "Field Habit", which a test forbids).
6. **Bots' bonus perk under Classic Rules.** perks.md:143 (off) against bots.md:145 and progression_levels.md:166
   (not gated). The code agrees with the second.
7. **Egg guard scope.** perks.md:182, stats_after_action.md:243, weapons_core.md:213 (quest files only) against
   quests_egg, bots.md:181, challenges_medals_cards, tests_tooling_perf.md:199 and u39_playtest_overlap (also
   `bell_ritual.json`). The second is right.
8. **What the cloud holds.** profile_save.md:216 (a private, size-capped blob of the whole save plus narrow rows)
   against online_friends_supabase.md:300 (a progression subset, hard cap about 32 KB compressed, because 5000 whole
   profiles do not fit the free database).
9. **Save version steps.** profile_save.md:212 (one step per merged section) against perks.md:169,
   weapons_core.md:186, online_friends_supabase.md:335, stats_after_action.md:291, progression_levels.md:195 and
   tests_tooling_perf (a single step to 7). Sections merge one by one and `_ensure_shape` acts only below
   `CURRENT_VERSION` (`profile_save.gd:580-582`), so only the per-section step, or a shaper on every read, works.
10. **Leaderboard trust.** online_friends_supabase.md:303 (the host registers the match, each player submits an own
    row, the service checks they agree) against stats_after_action.md:269 (each player submits an own row, sanity
    checks only) against profile_save.md:217, :260 (a host-authored block; friends-only boards first).
11. **Rule 2 timers.** store_coupons.md:236 (set the first-match-of-the-day bonus and the Featured discount to 0)
    against challenges_medals_cards.md:291 (pay consumables through daily and weekly rows and their all-done bonuses),
    which strengthens a return timer for gameplay items.
12. **Challenges and medals earned (order :102).** profile_save.md:160 ("nothing" to add) against
    challenges_medals_cards.md:231 (totals missing).
13. **MatchMoments as a record.** menus_ui.md:108, :314 against stats_after_action.md:102, :217. The second is right.
14. **A church boss.** canon_tone.md:113 and u39_playtest_overlap.md:107 (none found, not verified) against
    quests_egg.md:132, :235. The second is right.
15. **Merge against one writer.** profile_save.md:215 and online_friends_supabase.md:301 design a merge of two
    copies, while the identity has one writing PC (online_friends_supabase.md:47-48, :302; S25) and
    `import_profile` replaces the whole profile (`profile_save.gd:496-511`). After a move the old PC can never
    upload, so "offline never loses progress" holds for one active device only. PLAN.md must say what is merged with
    what, or state the one-device rule.
16. **The trade-off clause (order :68).** weapons_core.md:225 leaves bench-only parts without a drawback; :168 of the
    same note says about half of today's parts are pure upside; the order says every attachment costs something.
17. **Small drifts.** `test_m1911_kit.gd` 19 or 20 tests; `trim_summary` cited as 116-156 (profile_save) and 116-197
    (stats_after_action, menus_ui); the reason u39_playtest_overlap.md:169 gives for keeping A7 and Part B last is
    gone, though the order's own sequence (:178) still puts them late.

Checked and not contradictions: the slot model (weapons_core.md:224 `lug` and weapon_models_ads.md:285 agree on one
sixth slot for the bayonet); the "Service Record" title (menus_ui.md:256, challenges_medals_cards.md:289 and
polish_menus_text.md:339-341 agree, and all require editing `OLD_WORDS`); the two `jet_bomb` line numbers.

## Gaps

Seven topics no reader owned, the most plan-critical first. Each can be answered by reading this checkout. The key is
the file name for the follow-up note.

### 1. `consumable_runtime`

- **Topic.** How a player-triggered single-use item and a chosen piece of equipment run inside a match.
- **Blocks.** Order :85, :87, :89, :90 (A4); :59, :60 (A1); the "consumable used" smoke (:169); the trailer shot (:182).
- **Known.** The side before the match is covered: kit keys through `Muster.clean` and `sanitize_kits`
  (progression_levels.md:199), a stackable Store item with a carry cap (store_coupons.md:186, :234), host-side caps as
  a principle (:217), grants that listen to `quest_step_completed` (:215), bots not using them in the first build
  (bots.md:200), candidate effects written so that none skips a step or touches a boss (canon_tone.md:245). No note
  mentions `input_defaults.json` or `give_tactical` (grep: 0 hits); the tactical item appears only as a data key and
  a habit effect (weapons_core.md:47; progression_levels.md:109, :181).
- **Found while checking.** One lethal (`frag`, `data/gravelight/weapons.json:59`) and one tactical (`gramophone`,
  :2033-2034) exist. The holder has one tactical slot with `max` and `per_pickup` from data
  (`weapon_holder.gd:558-591`) and clears it at spawn (:166-177). The `_doc` of `data/gravelight/input_defaults.json`
  says every pad button is taken. `PowerupManager.apply(id, by_player)` (`powerup_manager.gd:375`) with its timers
  (:415, :438) and `gift_tonic` (:257) is the nearest effect primitive.
- **To answer.** The input action, its key and its pad chord. Whether a consumable is a second tactical-style slot on
  the holder or a host-side object. Where pack count and cooldown live, how they replicate and what happens on a down,
  a rejoin and the campaign carry. Which existing primitives the twenty effects can be built from. How each effect is
  kept from completing a quest step or deleting a boss. The HUD slot. What practice and Egg Mode do with stock
  (store_coupons.md:268). How a bot would trigger one later.
- **Where to look.** `data/gravelight/input_defaults.json` (`_doc`, `_t363_doc`);
  `gravelight/autoload/settings.gd:232-245, 406, 457-477`; `core/input_setup.gd:35-52`;
  `gravelight/weapons/weapon_holder.gd:60-62, 166-177, 558-602, 765`; `data/gravelight/weapons.json:59, 2033-2034`;
  `gravelight/weapons/grenade.gd`, `gramophone.gd`; `gravelight/autoload/powerup_manager.gd:89, 257, 327, 375, 415, 438`;
  `data/gravelight/powerups.json`; `gravelight/ui/powerup_hud.gd`; `gravelight/world/powerup_pickup.gd`;
  `gravelight/net/net_match.gd:56-58, 718, 1205-1214`; `_rpc_inv` and `_rpc_op` in `gravelight/autoload/net.gd`;
  `gravelight/bots/bot_aim.gd` (grep `tactical|grenade`); `gravelight/bots/bot_command_wheel.gd`;
  `gravelight/net/squad_social.gd`; `gravelight/ui/mark_ping.gd:40-54`; `gravelight/autoload/quest_manager.gd` (step
  types, `debug_complete` :1072); tests `test_u25_controller.gd`, `test_u27_assist.gd`, `test_mark_orders.gd`.

### 2. `host_ledger_exit_paths`

- **Topic.** Which numbers the host can count itself, when its ledger reaches a client, and what a client commits on
  each way out of a match.
- **Blocks.** Order :110 and with it :96-97; what the two-peer smoke asserts (:169); the security clause (:172);
  Contradiction 10.
- **Known.** stats_after_action.md:226, :249, :265-266, :272; profile_save.md:175 ("not verified"), :217;
  challenges_medals_cards.md:198 (Squad Order totals already ride the state broadcast and are clamped on the client).
- **Found while checking.** `GameState.player_stats` is counted on every peer and is not in the host's snapshot. The
  host's rows arrive only in `_rpc_game_over` (`map_root.gd:582-608`) and `ProfileSave._on_game_over(_stats)` ignores
  them (`profile_save.gd:1722-1723`). When the host drops, the client is sent to the main menu
  (`net.gd:888-909`) and `ProfileSave._process` then commits `cur_match` in the MENU phase (`profile_save.gd:148-155`):
  its own counters, no host block. Any other return to the menu with a match open reaches the same commit. No note
  traces these paths (grep: 0 hits); stats_after_action.md:266 only names a fallback "when no game over arrives".
- **To answer.** For each A5 number, which peer can count it without trusting anyone. Which fields a client's kill
  carries to the host (weapon id, headshot, melee, explosive, vehicle). The cheapest way to ship the host's ledger
  before game over. What is committed on game over, quit, host drop, rejoin and a campaign map change, and which of
  those a leaderboard may accept.
- **Where to look.** `gravelight/autoload/game_state.gd:29-31, 81, 292-341`; `gravelight/maps/map_root.gd:582-608, 620-642`;
  `gravelight/autoload/profile_save.gd:148-155, 1326-1389, 1489-1517, 1722-1823`;
  `gravelight/autoload/net.gd:843-909`; `gravelight/autoload/event_bus.gd:14-16, 91`;
  `gravelight/net/net_match.gd:44-53, 503-511, 914, 953-962, 1017-1021, 1412-1441`;
  `gravelight/net/snapshot_budget.gd`; `data/gravelight/net.json`; `gravelight/net/lobby_service.gd:703-719, 790`;
  `gravelight/world/campaign.gd:244, 416-419`; `gravelight/ui/after_action.gd:8-13`;
  `gravelight/tools_src/smoke_webrtc.gd:443-446, 771`; `gravelight/tools_src/smoke_evac_online.gd`; on master,
  `gravelight/tools_src/smoke_front_reserve_online.gd` (`git show master:<path>` until the fast-forward).

### 3. `history_save_volume`

- **Topic.** What a stored after-action report holds, how large fifty of them and the grown profile are, and where the
  history lives.
- **Blocks.** Order :106, :120; the "save migrated" smoke (:169); order :38; Contradictions 8 and 9.
- **Known.** Both readers recommend a separate history file (profile_save.md:211; stats_after_action.md:268). The
  caps are listed (stats_after_action.md:89, :254). A stored report needs a `MenuScreen` reader fed by the summary
  shape (menus_ui.md:187). The real profile size is "not verified (the v3 fixture is 7 KB)"
  (online_friends_supabase.md:271).
- **To answer.** Whether "a full report" is the player's own summary or every column plus the host's stats and the
  moments. Bytes per match and for fifty. Growth of the profile itself with the A5 blocks, per-weapon records, saved
  loadouts and builds, and the "seen" list. All of it against the 2 MB import cap, the 8192-byte summary cap and the
  proposed 32 KB cloud cap. Whether the history file is inside the headless guard, the backup rotation, the export
  and the sync. What a build one section behind does to a newer file (S1, S2).
- **Where to look.** `data/gravelight/after_action.json:3-19`; `gravelight/ui/after_action.gd:63-71, 116-220`;
  `gravelight/autoload/profile_save.gd:15, 160-178, 221-309, 356-367, 374-511, 553-582, 1807-1823`;
  `gravelight/autoload/net.gd:843-879`; `gravelight/world/match_moments.gd:79-82, 752-812`;
  `gravelight/tests/fixtures/profile_v3.json`; `gravelight/tests/unit/test_profile_v4.gd`, `test_profile_backup.gd`,
  `test_u28_profile_guard.gd`; `launcher/src/playtime.js`.

### 4. `unlock_attachment_table`

- **Topic.** A row dump of every existing unlock, curve and cap, and of every attachment option with its numbers.
- **Blocks.** Order :37; :67-68; Rule 1 numbers; Contradiction 16.
- **Known.** Counts and examples only: 31 rank rows by kind and the curve totals (progression_levels.md:47-55);
  options per class and slot, kinds present and missing (weapons_core.md:117-119); which parts have a drawback, by
  example (weapons_core.md:168); weapon level parameters (weapons_core.md:133); parts with no model
  (weapons_core.md:169; weapon_models_ads.md:212-216).
- **To answer.** One row per unlock that exists (source, level or condition, what it gives). One row per cap (rank,
  prestige, Veteran, weapon level, tonic cap, habit slots, grenades, weapon slots, Squad Bonus, carry caps). One row
  per attachment option per class and per override: stat multipliers, drawback or none, Scrip price, model key or
  none, Crucible block. That table is what a level per option and a drawback per option get written into.
- **Where to look.** `data/gravelight/progression.json:3-9, 25-308, 551-672`; `data/gravelight/muster.json:4-53`;
  `data/gravelight/player.json:33-40`; `data/gravelight/perks.json`; `data/gravelight/cosmetics/cards.json`,
  `camos.json`; `data/gravelight/deployments.json`; `data/gravelight/store.json`; `data/gravelight/medals.json`,
  `challenges.json`; `data/gravelight/weapons/attachments.json`; `gravelight/weapons/weapon_kit.gd:193-199, 236-271, 531-563`;
  `gravelight/weapons/weapon_kit_models.gd:49-61`; `gravelight/weapons/m1911_kit.gd`.

### 5. `boss_registry`

- **Topic.** One list of boss ids, and how damage and kills on a boss are attributed on the host and on a client.
- **Blocks.** Order :66 (boss damage), :88 and :90 (A4), :96 (kills by boss), :135 (A8), :156 (Part B's boss item).
- **Known.** Two notes propose "a boss id list in data" (stats_after_action.md:177; profile_save.md:151).
  `enemy_damaged` has no weapon id and fires on the host only (progression_levels.md:188; stats_after_action.md:117,
  :183). A `kill_condition` on `foreman` would see every Foreman (quests_egg.md:208).
- **Found while checking.** No note mentions `is_boss` (grep: 0 hits). There are six predicates with three
  definitions: `gravelight/bots/bot_perception.gd:201-202` (a data flag or three classes),
  `gravelight/player/close_quarters.gd:217-218` (four classes, with ShieldCell), and three classes each in
  `gravelight/weapons/lodestone.gd:50-51`, `totenglocke.gd:56-57`, `undertow.gd:36-37` and
  `gravelight/world/sherman/sherman_tank.gd:704-705`. There are two data lists: `data/gravelight/moments.json:60` on
  (`bosses`) and `data/gravelight/ai/ai_counters.json:27-42` (13 rows with `"boss": true`, one for an enemy "not in
  the game yet"). A new list would be the third.
- **To answer.** Which list becomes the single one. Every boss id that can spawn on each map and how it is summoned.
  Where a boss's death is announced with an id and a killer. How a hit on a boss can carry the weapon. What marks one
  particular boss (the church Foreman) apart from others of its class.
- **Where to look.** `data/gravelight/bosses/*.json`; `data/gravelight/enemies.json`; `data/gravelight/map00.json:422-431`;
  `data/gravelight/moments.json:60` on; `data/gravelight/ai/ai_counters.json:27-42`; the six predicates above;
  `gravelight/autoload/event_bus.gd:14-16, 24`; `gravelight/enemies/zombie.gd:3591-3595, 3825-3828`;
  `gravelight/enemies/foreman.gd:592, 681`; `gravelight/enemies/homage/homage_boss.gd:739, 835`;
  `gravelight/enemies/zombie_director.gd:844`; `gravelight/autoload/quest_manager.gd:567-576, 744`;
  `gravelight/world/match_moments.gd:371-373, 423`; `gravelight/world/choir_loft.gd:82-101`;
  `gravelight/world/bell_guardian.gd:70-75`; `gravelight/ui/boss_hud.gd`; `docs/NOT_DONE.md` (A14).

### 6. `web_save_and_budget`

- **Topic.** Whether and how the web build keeps `user://` and reaches the service, and what the gunsmith stage and
  the new models may cost there and on the min-spec profile.
- **Blocks.** Order :120 on the web build; :171; :70; :145.
- **Known.** Three notes say the web save path is not verified (profile_save.md:198; stats_after_action.md:253;
  store_coupons.md:225). Pack rules and headroom: the menu is reached at 135.8 MB against a 150 MB target, and
  `assets/ours/weapons` is in the main pack (tests_tooling_perf.md:206-208; polish_models_gallery.md:185). The stage
  runs its own world at 2x MSAA with no shadows (menus_ui.md:243). Menu budget: 1200 draw calls and 4 shadowed
  lights, halved on the web (`docs/gravelight/UI_KIT.md:110-111`). No open-time budget exists
  (polish_menus_text.md:347-348).
- **To answer.** Whether the web export persists `user://`, and whether `DirAccess.rename_absolute` and
  `copy_absolute` in the save path work there. Whether the friends backend runs in the browser today. What the
  bench stage costs today and what the gunsmith may add. How many megabytes of GLB, audio and lip-sync files the main
  pack can still take, and which new folders could go in a deferred pack instead. A definition of "inside the frame
  budget" for map00 that can pass.
- **Where to look.** `docs/PERFORMANCE.md:8-19, 51-58, 109-110, 193`; `docs/gravelight/UI_KIT.md:110-111`;
  `tools_src/web_pack_lists.gd:27-61`; `tools/build_web.sh`; `export_presets.cfg` (Web preset); `web/shell.html`;
  `gravelight/autoload/map_packs.gd`; `gravelight/world/web_profile.gd`; `gravelight/tests/unit/test_web_profile.gd`;
  `gravelight/ui/menu_model_view.gd:54-63`; `gravelight/ui/armorers_bench_ui.gd:161-219`;
  `gravelight/weapons/weapon_models.gd:29-41`; `gravelight/autoload/profile_save.gd:125-127, 356-367, 557-577`;
  `gravelight/net/supabase_friends_backend.gd`; `gravelight/autoload/settings.gd:591`; `docs/ONLINE.md:262-312`;
  `docs/NOT_DONE.md` (C17, D1); `docs/BLOCKED.md`; greps for `OS.has_feature("web")` and `JavaScriptBridge`.

### 7. `the_bar_a8_seams`

- **Topic.** What `docs/THE_BAR.md` asks of the first map's egg and of new features, and what each A8 starting point
  can stand on.
- **Blocks.** Order :32 (a named document nobody read); :39 and :134 (five own ideas); :137 (squad kits, no reader);
  the size of Part B (:154).
- **Known.** THE_BAR was grepped only (canon_tone.md:41; polish_audio_feedback.md:25). Its scorecard gives the Inn's
  main egg a 2 and Kaltenbrunn's a 3 (`docs/THE_BAR.md:52`, re-score :103). For A8: the tally exists
  (`gravelight/weapons/weapon_cosmetics.gd:66-128`), the bench is the field workshop (weapons_core.md:179), the bomber
  has four named gun seats (vehicles.md:170), rivalries read friends' summaries (online_friends_supabase.md:198).
- **To answer.** What a 3 on row 12 required, and what the scoring notes ask of build work. Which low rows a new idea
  could lift. For squad kits: what in the code already detects a pairing across players. For fallen tags: where the
  position at the end of a run can be read. For a gun's record: which per-weapon facts are already saved. Five
  candidate ideas of the reader's own, each with the system it extends and its Classic Rules row.
- **Where to look.** `docs/THE_BAR.md:35-60, 78-111` (scorecard and re-score), `:141-828` (evidence per cell, row 12),
  `:883-1002`, `:1003-1050`, `:1081-1087`; `docs/NOT_DONE.md`; `docs/gravelight/MULTIPLAYER_PROGRESSION.md:46-95`;
  `gravelight/weapons/weapon_cosmetics.gd:66-128, 247`; `gravelight/autoload/profile_save.gd:198-199, 1326-1389`
  (per-weapon keys; Squad Orders, the one host-counted squad total); `data/gravelight/muster.json:17-52`;
  `gravelight/autoload/event_bus.gd:10, 31-32`; `gravelight/maps/map_root.gd:582-608`;
  `gravelight/autoload/scrip_bonuses.gd:238`; `data/gravelight/front_bomber.json:12-17`;
  `gravelight/net/friends_rules.gd`; `data/gravelight/squad_social.json`.

### Facts in hand (cross-cutting, no further reading needed)

1. **A saved build on a bought gun.** `give_weapon(` is called from 16 places in 12 files outside tests and tools:
   `bots/bot_squad.gd:259, 342, 472`; `ui/dev_console.gd:371`; `ui/front_practice.gd:92, 98, 99`;
   `world/bell_claim.gd:44`; `world/crucible.gd:511`; `world/dig_spot.gd:111`; `world/jakub_companion.gd:853`;
   `world/map_companion.gd:131`; `world/mystery_crate.gd:718`; `world/wall_buy.gd:163`; `world/weapon_parcel.gd:106`;
   `world/workbench.gd:119`. The Crucible hands a gun back through `give_weapon` and restores its kit only when that
   kit or a finish is non-empty (`crucible.gd:511-514`), so a build applied inside `give_weapon` (the hook
   weapons_core.md:187 proposes after `weapon_holder.gd:460`) is granted again, free, to a gun that went in bare.
   Bots, companions and the console come through the same door. Give the hook a source argument or put it at the
   purchase sites, one decision per site. `apply_carry` (`weapon_holder.gd:732-741`) and `give_instance` (:476-489)
   take a finished instance and are safe. The owner's own holder applies the build; the kit reaches the host through
   the net entry and the owner is trusted (weapons_core.md:204).
2. **What a client can forge today.** Any kit as a list of "slot:option" strings (unknown parts are dropped, nothing
   checks ownership or level, `weapon_kit.gd:441-449`). Up to 200000 damage a hit (`net_match.gd:503-511`). A loadout
   whose rank and unlocks the host does not check (progression_levels.md:219; store_coupons.md:217). Its whole
   profile file (profile_save.md:196). Its own Classic Rules setting in mid-match (`pause_menu.gd:672`). The existing
   precedent is "trusted like a client's hits" (perks.md:136). PLAN.md needs one sentence that states where UPDATE 40
   keeps that precedent (unlocks a player brings) and where it does not (anything shown to other players).
3. **Classic Rules.** The mechanism and the recommendation are in progression_levels.md:208, :216, :246: ride in the
   match kits where possible, otherwise one flag latched at match start. Today's leaks are listed at
   progression_levels.md:166 and bots.md:145: the M1911 pick and finish, the Map 1 egg perk slot, the bots' spawn kit
   and bonus perk, the weapon locker. Two more from this check: no vehicle file reads the setting, and the pause menu
   lets any peer flip it in a match (`pause_menu.gd:672`). PLAN.md still needs one row per new bonus of A1 to A4, A7
   and A8, and a call on each leak (close it or log it). Not verified by anyone: whether a LAN lobby carries
   `classic` (progression_levels.md:216).
4. **Controller.** Covered by polish_menus_text.md (3.2, 4.1, 5.1): reach tests exist for the lobby and Loadout pages
   only, Store and Friends tabs ignore the shoulder buttons, no page sets hints. The one new fact is in Gap 1: no pad
   button is free for a consumable.
5. **Two-peer smoke.** The seam exists (`smoke_evac_online.gd:38` per-role profile path; `smoke_webrtc`; master's
   drop-and-rejoin smoke). What it asserts depends on Gap 2.
6. **The egg guard override, as a procedure.** Run the guard test before touching the egg; it must be green. Change
   `map00_radio.json` only. Run `egg_guard_snapshot.gd`, which rewrites the whole fixture. Then `git diff` the
   fixture: only the `map00_radio.json` block (:5-15) may differ, the `bell_ritual.json` block (:2-4) must not, and
   the file count must be unchanged, so no second quest file for the Crossroads. "The final reward stays" has a hard
   check: the `key:on_complete` hash (:11) must not change. A reward on `s2_tune.on_complete` sits inside
   `step:s2_tune` and stops being protected once that step is re-snapshotted, so pin it in a new test. No Part A hook
   may add a key or a field to any other quest file.
7. **Sign-in.** Both readers settle on the friends id and device secret (profile_save.md:214;
   online_friends_supabase.md:299). What is open is Contradiction 15.

### Only the owner or a run can answer

Applying migration 0005 and the new ones, and the live security check. Rebuilding the launcher. The voice key and its
quota. The image-to-3D stack. A real v6 save for the fixture. Min-spec hardware and a live browser. A real pad in a
hand. Whether the masthead "GRAVELIGHT" is wanted (polish_menus_text.md:342-344). How a section reaches master while
the main checkout is shared.
