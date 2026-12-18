# Gap note: the unlock, cap and attachment row dump (what exists at 769181ead)

Second-round note. It gives the rows the first round only counted. Where it says PROPOSAL the column is my suggestion, not something in the repo. Rows were produced by a read-only script that parses the JSON and mirrors `WeaponKit._class_table / _merge_into / _resolve` (gravelight/weapons/weapon_kit.gd:85-174); the script flagged no unknown option key. Nothing was run in Godot.

## 1. Files read (path, lines)

| Path | Lines | How read |
|---|---|---|
| docs/work_orders/UPDATE_40.md | 196 | whole |
| docs/u40/audit/progression_levels.md, weapons_core.md | 280, 256 | whole |
| docs/u40/audit/_critic.md | 586 | :290-480 + grep (perks.md 243, store_coupons.md 271, challenges_medals_cards.md 342: grep only) |
| data/gravelight/weapons/attachments.json | 2956 | :1-700, :2296-2423, :2890-2956 by eye; every option row by script |
| data/gravelight/progression.json, muster.json, player.json, perks.json | 797, 54, 60, 791 | every row by script; anchors by grep |
| data/gravelight/cosmetics/cards.json, camos.json, charms.json, stamps.json, outfits.json, chalk.json, gestures.json, quick_chat.json, challenge_rewards.json | 3632, 225, 148, 90, 1253, 375, 73, 124, 511 | every row's unlock rule by script |
| data/gravelight/deployments.json, store.json, medals.json, challenges.json | 446, 108, 186, 1582 | every row by script |
| data/gravelight/weapons.json, economy.json, bank.json, crate.json, weapon_locker.json, dossiers.json | 3545, 81, 98, 151, 58, 326 | weapon rows (class, mag, reserve, wall price), tiers and cap keys by script and grep; not read whole |
| gravelight/weapons/weapon_kit.gd, m1911_kit.gd, weapon_instance.gd | 595, 266, 279 | whole |
| gravelight/weapons/weapon_kit_models.gd, m1911_kit_models.gd | 701, 395 | :1-230 / :120-185 + function outline |
| gravelight/progression/progress_math.gd | 174 | whole |
| gravelight/player/muster.gd | 401 | :86-135, :196-226, :296-330, :384-401 |
| gravelight/autoload/profile_save.gd | 2317 | :776-915 + grep of weapon_xp writers (:1505, :1570-1572, :1768, :1833-1837) |
| gravelight/autoload/perk_manager.gd, gravelight/maps/map_root.gd | 1521, 668 | :160-190 / :436-452 |
| gravelight/weapons/weapon_holder.gd | 4310 | :160-240, :326-340 |
| gravelight/world/armorers_bench.gd, gravelight/ui/armorers_bench_ui.gd | 322, 499 | :178-237 / grep |
| gravelight/net/player_identity.gd | 399 | consts + :70-86, :238-252 |
| gravelight/tests/unit/test_weapon_kit.gd, test_m1911_kit.gd | 384, 322 | :1-135, :148-187, :258-269, :322-384 / test names |

## 2. What exists today (precise: classes, functions, signals, data keys with example values, profile keys, tests)

### 2.1 Unlock rows: the rank ladder (every rank-gated row in every file, merged)

Sources: progression.json:25-212 (`unlocks`, 31 rows), muster.json:4-8 (`slots`), muster.json `pistols` and `habits`, and every cosmetics row whose `unlock` is `{rank: N}`. 85 rows. `[or ...]` is the alternative rule in muster.json (any one rule is enough, muster.gd:120-134). A player with prestige > 0 counts as max rank for Muster (muster.gd:113-116). Only the SIDEARM, HABIT and HABIT SLOT rows change gameplay; all others are cosmetic.

| Rank | Unlocks |
|---|---|
| 1 | card_ledger_stamp; HABIT SLOT 1; SIDEARM m1911; HABIT pay_packet {start_scrip 250}; HABIT whetstone {melee_damage_mult 1.25} |
| 2 | card_snow_fence; emblem_shovel_and_pick (emblem); HABIT full_haversack {start_reserve_mult 1.5} |
| 3 | card_kreuzweg_sign; chalk_arrow (chalk) |
| 4 | card_rail_spike; SIDEARM walther_p38; charm_dog_tag (charm); qc_cover_me (quick_chat) |
| 5 | card_ration_tin; emblem_broken_bell (emblem); HABIT boot_grenade {start_grenades 1}; title_private (title) |
| 6 | card_field_radio; HABIT carpenters_pencil {board_scrip 5} [or stat boards>=150]; gesture_tip_cap (gesture) |
| 7 | card_barbed_wire; HABIT field_dressing {bleedout_bonus_s 15.0} [or stat revives>=25]; qc_nice_shot (quick_chat) |
| 8 | card_pit_lamp; emblem_tally_mark (emblem); SIDEARM webley [or dossier 4]; charm_bottle_cap (charm); chalk_tally (chalk) |
| 9 | card_gate_pass |
| 10 | card_salt_lantern; emblem_cracked_lens (emblem); HABIT SLOT 2; HABIT cool_head {regen_delay_mult 0.75}; title_corporal (title); qc_watch_out (quick_chat) |
| 11 | cap_enamel (cap_style) |
| 12 | HABIT spare_record {start_tactical gramophone} [or 3 challenges done]; card_inn_taproom; charm_rabbits_foot (charm); gesture_beckon (gesture) |
| 14 | cap_rusted (cap_style); SIDEARM luger_p08 [or 4 challenges done]; chalk_cross (chalk) |
| 15 | HABIT quick_holster {pistol_draw_mult 0.65}; stamp_red (stamp); qc_fall_back (quick_chat) |
| 17 | cap_bakelite (cap_style) |
| 18 | HABIT long_march {sprint_duration_mult 1.25} [or stat rounds>=300]; charm_chalk_stub (charm); qc_hold_here (quick_chat) |
| 20 | cap_frosted (cap_style); title_sergeant (title) |
| 21 | theme_rail_yard_at_dawn (menu_theme); HABIT scrounger {ammo_price_mult 0.85} |
| 22 | card_kb_pylon; chalk_house (chalk) |
| 24 | charm_little_bell (charm); gesture_clap (gesture) |
| 25 | theme_the_salt_chapel (menu_theme); HABIT SLOT 3 |
| 26 | stamp_blue_black (stamp); qc_good_work (quick_chat) |
| 28 | HABIT steady_hands {revive_time_mult 0.8} [or stat revives>=100] |
| 30 | theme_generator_hall (menu_theme); title_staff_sergeant (title); charm_ration_key (charm); qc_sorry (quick_chat) |
| 31 | card_anim_turning_turbine |
| 34 | card_anim_falling_snow |
| 37 | card_anim_swinging_lantern |
| 38 | charm_horseshoe_nail (charm) |
| 40 | card_anim_flickering_sign; title_lieutenant (title) |
| 42 | ink_violet (stamp_ink); stamp_violet (stamp) |
| 45 | ink_amber (stamp_ink); stamp_amber (stamp) |
| 46 | emblem_the_ledger (emblem) |
| 48 | charm_spent_casing (charm) |
| 50 | emblem_hauptbuch (emblem); title_captain (title) |
| 55 | emblem_final_tally (emblem) |
| 60 | cap_gold (cap_style); title_major (title) |

`card_*` ids are calling cards. Ranks with no unlock at all (24 of 60): 13, 16, 19, 23, 27, 29, 32, 33, 35, 36, 39, 41, 43, 44, 47, 49, 51-54, 56-59. Nothing that changes gameplay unlocks after rank 28.

### 2.2 Unlock rows: every other source

| Source (file:line) | Level or condition | What it gives |
|---|---|---|
| progression.json:213 `commendations` | prestige 1..10 (cap :9) | emblem `commendation_1`..`_10`; 1 Requisition Token each (:630-632) |
| cosmetics, rule `prestige` | 1 / 2 / 3 / 5 / 10 | P1: card_th_searchlight, title_commended, charm_ribbon_bar, stamp_chalk, chalk_crow, gesture_halt, qc_one_more. P2: title_twice_commended, 4 survivor `*_prestige` outfits. P3: card_kr_clouds, chalk_lamp. P5: card_ff_night_flight, title_old_guard. P10: card_p10_gold_ledger, title_iron_ledger |
| progression.json:551-628 `veteran` | Veteran Level 1 / 100 / 250 / 500 / 1000 | badges vet_badge_stripe, bronze, silver, gold, nachtglas |
| cards.json, rule `veteran` | every 25 levels | 15 cards (25, 100 x2, then every 75 to 1000), 14 emblems (25, 50, then every 75 to 950), 16 titles (25, 75, every 75 to 975, 500, 1000); charm_pocket_compass 25; stamp_gilt 50 |
| progression.json:275-303 camo chain | kills with one weapon 100 / 250 / 500 / 1000 / 2000 | olive_drab, winter, bronze, silver, gold on that weapon; `meta` nachtglas when every base weapon is Gold (Muster sidearms excluded) |
| camos.json:5-50 | per-weapon counters: headshots 150, crawlers 50, upgraded kills 200, set_piece kills 100 | camo_range_card, camo_low_crawl, camo_forge_scale, camo_blackout |
| camos.json:65-205 | every counted gun of a class at Gold | 11 class camos: pistol, bolt, rifle, smg, assault, shotgun, lmg, sniper, launcher, special, wonder |
| attachments.json:2312-2389 `finishes` | M1911 kills 0 / 25 / 100 / 250 / 500 / 1000 | Service Parkerized, blued, battle_worn, nickel, engraved, nachtglas_inlay |
| attachments.json:2390-2397 `loadout_pick` | M1911 kills 75 | one of `mag:extended` or `grip:checkered` pre-fitted on the starting pistol. This is the only attachment unlock in the game |
| progression.json:640-646 `weapon_levels` | weapon level 1..30 | nothing (only reader gravelight/ui/menu_stats.gd:69) |
| progression.json:309-522 map challenges | 14 rows, 3 active per map (:310) | XP 1500-5000 and one card each (card_last_orders ... card_demolitions); 5 titles in cards.json key on them (m0_round10, m0_knife, m1_noperk, any_powerups, any_boom) |
| progression.json:529-549 `map_unlock_rounds` | map00 r10; map01 r30; map02 r40; map04a r15; map04b r20 | map01_kaltenbrunn; map02_totenhafen; map04a_thalbach; map04b_kranich; map04c_groomlake |
| progression.json:523-527 `main_eggs` | map01_requiem done | unlocks map02_totenhafen; +1 tonic slot on map01 (`perk_slot_map`) |
| perks.json:764-789 `upgrades` | mastery points (1 per kill, 20 per round): 250 / 1200 / 1200; in-match round 8 / 15 / 15; power on | tonic tier II / III / IV may be bought (scope of the points, per tonic or per profile: see perks.md, not re-verified here) |
| dossiers.json:3-14 + cosmetics rule `dossier` | survivor level 3 / 5 / 7 / 10 (10 levels: 0, 3000, 8000, 15000, 25000, 38000, 55000, 75000, 100000, 130000 XP) | L3 emblem + winter outfit; L5 card + night outfit; L7 dress outfit; L10 title (x4 survivors); webley alt rule dossier 4 |
| cosmetics rule `best_round` | per map | emblems r10 (r5 on 04b, 04d); cards r15 (also r25 map02; r10 on 04b, 04d); titles r30 on map00/01/02, r25 04a, r20 04b/04c; 3 showcase tiles r30 |
| cosmetics rules `egg`, `exfil`, `mapmedal`, `mastery` | quest done / exfil / all map medals / survivor mastery | egg: 7 cards, 8 titles, 7 tiles. exfil: 1 card, 2 titles. mapmedal: 7 cards, 4 emblems, 27 tiles. mastery: 4 cards, 4 titles, 4 outfits |
| cosmetics rules `stat`, `weapon_kills`, `medal` | lifetime stats; wonder-weapon kills 100 / 250 / 1000 | stat: 1 card (doors 100), 2 emblems (rounds 250, revives 100), 9 titles (rounds 500; revives 50, 250; headshots 1000, 5000; boards 500; doors 200; kills 1000, 10000). weapon_kills: 5 emblems, 5 cards, 2 titles. medal_vogelfaenger: card_totenvogel |
| challenges.json (rotation :4-10) + challenge_rewards.json | daily 20 rows (3 a day), weekly 18 (5 a week), squad 13, career 27, sealed 26 | daily 500-900 XP and weekly 2200-3500 XP, no item; daily bonus 800 XP; weekly bonus 3000 XP + card_standing_orders; squad/career/sealed 2500-6000 XP with 29 cards, 10 emblems, 22 titles, 5 wonder charms; in other files: 4 charms, stamp_green, 4 `*_worn` outfits |
| deployments.json:3-11 | 50 tiers x 6000 XP, 2026-11-01 to 2027-02-28 | 22 cards, 8 emblems, 14 titles, outfits at tiers 12, 26, 33, 47, Requisition Tokens at 19 and 40 |
| store.json | Coupons | 19 items: 6 camos (500; Rose Brass 700), 4 outfits (900), 3 stamps (180), 3 chalks (240), 2 bundles, 1 dev weapon test row (`dev_items` false) |
| medals.json | 15 in-match medals (`bots_earn` false) | XP only: 50-500 |
| free (no rule) | none | emblem_dog_tag, title_recruit, title_survivor, stamp_black, chalk_kilroy, 4 gestures, 11 quick-chat lines, 10 showcase stat tiles |

### 2.3 Cap rows

| Cap | Value today | Where | Raised by |
|---|---|---|---|
| Rank | 60; curve base 800, linear 120, quad 6 | progression.json:3-8 | nothing |
| Prestige | 10 | progression.json:9 | nothing |
| Veteran Level | 1000 at 20000 XP each, milestone every 25 | progression.json:553-555; second copy as a constant `VETERAN_MAX` in gravelight/net/player_identity.gd:23 | nothing |
| Weapon level | 30; XP 10 per kill, 15 per headshot kill; step base 500 + 150 per level | progression.json:642-646; progress_math.gd:87-105 | nothing |
| Survivor dossier | 10 levels, 130000 XP | dossiers.json:3-14 | nothing |
| Tonics held | 6; Classic Rules 4 | perks.json:3-4; perk_manager.gd:166-181 | +1 on map01 or One Front after the Requiem egg, host only (perk_manager.gd:184; maps/map_root.gd:443-448) |
| Tonic tier | `max_tier` 4; `min_round` 8 / 15 / 15; `permanent_tier` 4 | perks.json:767-788 | nothing |
| Field Habit slots | 1 / 2 / 3 at rank 1 / 10 / 25; max 3 | muster.json:4-8; muster.gd:90-96 | prestige > 0 counts as max rank |
| Sidearm choice | 1 of 4 pistols | muster.json `pistols` | no |
| Grenades | start 2, max 4, +2 per round | player.json:33-39; weapons.json:59-72; weapon_holder.gd:331-338 | Peg trait +1 max (player.json:47); Packmule +1 (tier II +2); habit boot_grenade +1 at start, clamped to the max (muster.gd:390-401) |
| Tactical (gramophone) | max 3, 2 per pickup, +1 per round | weapons.json:2033-2045 | habit spare_record starts with at least 1 |
| Weapon slots | 2 | player.json:40; weapon_holder.gd:233-234 | Packmule Porter 3 (perks.json, 4000 Scrip) |
| Weapon locker | 1 gun kept on you, 500 Scrip to store, 0 to take | weapon_locker.json:4-6 | no |
| Attachment slots | 5 ids (mag, barrel, sights, grip, ammo), one option per slot; a gun shows 3-5 | attachments.json:3-9; weapon_kit.gd:343-356 | no |
| Crucible | upgrade 5000; tier II 7500 (damage x1.5, mag and reserve x1.25); tier III 10000 (x2.0, x1.5) | economy.json:23; weapons.json:3527 | no |
| Reserve ammo (carry cap) | per weapon `reserve`; kit `set.reserve` or `scale.reserve`; tier mult | weapon_instance.gd (`reserve_max`) | habit full_haversack x1.5 at start is applied to the count and can exceed `reserve_max` (muster.gd:390-401) |
| Starting Scrip | 500 | economy.json:3 | habit pay_packet +250 |
| Bank | 1000000, interest 0.01 per round | bank.json:5 | no |
| Squad Bonus XP | 5 % per other human, cap 15 %; +10 % same squad | progression.json:636-638; progress_math.gd:27-45 | no |
| Coupons | 6 per round survived, 20 per challenge, 30 first match of the day, 300 per match; grant 15 per rank + 400 per prestige, cap 3000 | store.json:14-25 | no |
| Moments | 24 kept; card 500, emblem 300 Coupons | store.json:26 | no |
| Deployment | 50 tiers | deployments.json:3 | no |
| Challenges shown | 3 daily, 5 weekly, 3 per map | challenges.json:4-5; progression.json:310 | no |
| Bleedout and self-revive | 45 s; 3 solo self-revives | player.json:42; perks.json:763 | habit field_dressing +15 s |
| Identity blob | 4096 bytes; 48 weapons; tally 999999; tag 4; 3 showcase tiles; 4 gestures; 8 quick-chat lines | player_identity.gd:16-23 | no |
| Hit damage accepted by the host | 200000 per hit | data/gravelight/net.json:20 | no |

### 2.4 Attachment rows: the class tables

Reading the columns. Benefits and drawback are the option's own multipliers (`stats`, `scale`, `set`, `limb`, `recoil`, `draw`, `props`); the square brackets hold `feel` values that change the look or sound only. Short names: dmg = `damage`, ads = `ads_time`, aim = `spread_ads`, hip = `spread_hip`, move = `move_mult`, range = `falloff_start` and `falloff_end` (same value), reload = `reload_partial` and `reload_empty`, recoil v/h/sw/p/rcv = `v`, `h`, `h_swing`, `punch`, `recover`. A drawback is a multiplier in the worse direction per `LOWER_BETTER` (weapon_kit.gd:31-32); **none** means there is none; "POWER gate" is `requires_power`. Model key is the `model` value that `WeaponKitModels.dress` matches (weapon_kit_models.gd:57-116); "none" = no `model` key, so nothing is drawn. Crucible block: the `upgraded` name, then either "all derived" (no numbers of its own: benefits x1.35, drawbacks shrunk to 60 %, weapon_kit.gd:236-271) or the numbers it sets itself. **L\* and D\* are PROPOSALS** (section 7): L\* = weapon level that would unlock the row, D\* = a drawback using a key the code already reads ("keep" = the row has one).

Class headers: pistol (walther_p38, luger_p08, webley), smg, assault (`like: smg`; shown as its 3 differences), rifle, bolt, sniper (`like: bolt`, no option differences: use the bolt rows), shotgun, lmg, launcher, special (no sights slot).

| Row (class.slot.option) | Name | Scrip | Benefits [look] | Drawback | Model key | Crucible block | L* | D* |
|---|---|---|---|---|---|---|---|---|
| pistol.mag.extended | Extended Mag | 750 | mag x1.5, reserve x1.2 | **none** | mag_ext ext=0.4 | Penitent's Magazine; all derived | 4 | reload x1.08 |
| pistol.barrel.compensator | Compensator | 1000 | recoil v0.7 h0.75 sw0.75 p0.8 rcv1.2 [flash x2.2] | **none** | comp | Choir Compensator; all derived | 7 | ads x1.05 |
| pistol.barrel.suppressor | Suppressor | 1000 | suppressed [flash x0.25, -9dB] | dmg x0.9 | can len=0.14 | Vow of Silence; own: head x1.15, suppressed, flash x0.2, -10dB | 7 | keep |
| pistol.sights.radium | Radium Night Sights | 600 | ads x0.8 | **none** | radium | Vigil Sights; all derived | 3 | sway x1.08 |
| pistol.grip.checkered | Checkered Grips | 500 | hip x0.7, draw x0.75 | **none** | none | Confessor's Grips; all derived | 2 | sway x1.08 |
| pistol.ammo.hollow_points | Hollow-Points | 1200 | head x1.3 | **none** | band band=red | Last Word Hollow-Points; own: head x1.45, neck x1.2 | 9 | arms x0.85, legs x0.85 |
| pistol.ammo.nachtglas | Nachtglas-Tipped | 2000 | dmg x1.2, slow 5%/0.3/1.5s | POWER gate | band band=nachtglas | Nachtglas Benediction; own: dmg x1.3, slow 10%/0.35/2s | 15 | reserve x0.8 |
| smg.mag.extended | Extended Mag | 1250 | mag x1.5, reserve x1.2 | reload x1.1 | mag_ext ext=0.4 | Litany Magazine; all derived | 9 | keep |
| smg.mag.drum | Drum Magazine | 2250 | mag x2.2, reserve x1.4 | reload x1.4, ads x1.25, move x0.96, draw x1.15 | drum r=0.06 w=0.05 | Rosary Drum; all derived | 13 | keep |
| smg.barrel.compensator | Cutts Compensator | 1000 | recoil v0.7 h0.75 sw0.75 p0.8 rcv1.2 [flash x2.2] | **none** | comp | Choir Compensator; all derived | 7 | ads x1.05 |
| smg.barrel.suppressor | Suppressor | 1500 | suppressed [flash x0.25, -9dB] | dmg x0.9 | can len=0.18 | Vow of Silence; own: head x1.15, suppressed, flash x0.2, -10dB | 11 | keep |
| smg.barrel.long_barrel | Long Barrel | 1000 | range x1.4, dmg x1.08 | ads x1.08 | barrel_ext | Vesper Barrel; own: pen +1 | 7 | keep |
| smg.sights.radium | Radium Night Sights | 600 | ads x0.8 | **none** | radium | Vigil Sights; all derived | 3 | sway x1.08 |
| smg.sights.aperture | Peep Sight Insert | 750 | aim x0.65 | ads x1.05 | none | Keyhole Sight; all derived | 4 | keep |
| smg.grip.foregrip | Vertical Foregrip | 900 | hip x0.75, recoil h0.75 sw0.75 | **none** | foregrip | Gravedigger's Handle; all derived | 6 | ads x1.05 |
| smg.grip.sling | Leather Sling | 600 | sway x0.6, draw x0.85 | **none** | sling | Pallbearer's Strap; all derived | 3 | reload x1.05 |
| smg.ammo.hollow_points | Hollow-Points | 1200 | head x1.3 | **none** | band band=red | Last Word Hollow-Points; own: head x1.45, neck x1.2 | 9 | arms x0.85, legs x0.85 |
| smg.ammo.ap | Armour-Piercing | 1200 | dmg x1.05, pen +1 | **none** | band band=black | Iron Psalm; own: pen +2 | 9 | reserve x0.85 |
| smg.ammo.nachtglas | Nachtglas-Tipped | 2500 | dmg x1.2, slow 5%/0.3/1.5s | POWER gate | band band=nachtglas | Nachtglas Benediction; own: dmg x1.3, slow 10%/0.35/2s | 15 | reserve x0.8 |
| assault.grip.quick_sling | Paratrooper Sling | 1000 | draw x0.92, sprint-reload | **none** | sling | Pilgrim's Sling; all derived | 7 | sway x1.12 |
| assault.mag.drum | (removed: the smg row does not apply) | | | | | | | |
| assault.sights.scope | ZG 1229 'Vampir' Scope | 2000 | range x1.25, aim x0.4, sway x0.85 [zoom 0.5] | ads x1.3 | scope scope=2.5 | Nightwatch Glass; own: zoom 0.45 | 13 | keep |
| rifle.mag.extended | Extended Magazine | 1250 | mag x1.6, reserve x1.2 | reload x1.1 | mag_ext ext=0.4 | Requiem Magazine; all derived | 9 | keep |
| rifle.barrel.flash_hider | Flash Hider | 900 | recoil v0.85 h0.85 [flash x0.5] | **none** | hider | Veil of Ashes; all derived | 6 | ads x1.04 |
| rifle.barrel.match | National Match Barrel | 1000 | range x1.35, dmg x1.1 | **none** | barrel_band | Vesper Barrel; own: pen +1 | 7 | ads x1.08 |
| rifle.barrel.suppressor | Suppressor | 1500 | suppressed [flash x0.25, -9dB] | dmg x0.9 | can len=0.2 | Vow of Silence; own: head x1.15, suppressed, flash x0.2, -10dB | 11 | keep |
| rifle.sights.scope | Rifle Scope | 1500 | range x1.25, aim x0.4, sway x0.85 [zoom 0.45] | ads x1.3 | scope scope=2.5 | Watchman's Glass; own: zoom 0.41 | 11 | keep |
| rifle.sights.radium | Radium Night Sights | 600 | ads x0.82 | **none** | radium | Vigil Sights; all derived | 3 | sway x1.08 |
| rifle.grip.quick_sling | Paratrooper Sling | 1000 | draw x0.92, sprint-reload | **none** | sling | Pilgrim's Sling; all derived | 7 | sway x1.12 |
| rifle.grip.sling | Leather Sling | 600 | sway x0.6, draw x0.85 | **none** | sling | Pallbearer's Strap; all derived | 3 | reload x1.05 |
| rifle.grip.cheek_pad | Cheek Pad | 700 | aim x0.7, recoil v0.85 | **none** | cheek_pad | Mourner's Rest; all derived | 4 | draw x1.08 |
| rifle.ammo.ap | Armour-Piercing | 1200 | dmg x1.05, pen +1 | **none** | band band=black | Iron Psalm; own: pen +2 | 9 | reserve x0.85 |
| rifle.ammo.incendiary | Incendiary Rounds | 1500 | ignite 12%/60dps/3s | **none** | band band=blue | Pyre Rounds; own: ignite 22%/90dps/3.5s | 11 | dmg x0.95 |
| rifle.ammo.nachtglas | Nachtglas-Tipped | 2500 | dmg x1.2, slow 5%/0.3/1.5s | POWER gate | band band=nachtglas | Nachtglas Benediction; own: dmg x1.3, slow 10%/0.35/2s | 15 | reserve x0.8 |
| bolt.mag.stripper | Stripper Clip Pouch | 750 | reload-part x0.75, reload-empty x0.8 | **none** | none | Rosary Bandolier; all derived | 4 | reserve x0.9 |
| bolt.barrel.match | Match Barrel | 1000 | range x1.35, dmg x1.1 | **none** | barrel_band | Vesper Barrel; own: pen +1 | 7 | ads x1.08 |
| bolt.barrel.flash_hider | Flash Hider | 900 | recoil v0.85 h0.85 [flash x0.5] | **none** | hider | Veil of Ashes; all derived | 6 | ads x1.04 |
| bolt.barrel.suppressor | Suppressor | 1500 | suppressed [flash x0.25, -9dB] | dmg x0.9 | can len=0.22 | Vow of Silence; own: head x1.15, suppressed, flash x0.2, -10dB | 11 | keep |
| bolt.sights.scope | Rifle Scope | 1500 | range x1.25, aim x0.4, sway x0.85 [zoom 0.32] | ads x1.3 | scope scope=4.0 | Watchman's Glass; own: zoom 0.29 | 11 | keep |
| bolt.sights.radium | Radium Night Sights | 600 | ads x0.82 | **none** | radium | Vigil Sights; all derived | 3 | sway x1.08 |
| bolt.grip.quick_sling | Paratrooper Sling | 1000 | draw x0.92, sprint-reload | **none** | sling | Pilgrim's Sling; all derived | 7 | sway x1.12 |
| bolt.grip.sling | Leather Sling | 600 | sway x0.6, draw x0.85 | **none** | sling | Pallbearer's Strap; all derived | 3 | reload x1.05 |
| bolt.grip.cheek_pad | Cheek Pad | 700 | aim x0.7, sway x0.85, recoil v0.85 rcv1.2 | **none** | cheek_pad | Mourner's Rest; all derived | 4 | draw x1.08 |
| bolt.ammo.ap | Armour-Piercing | 1200 | dmg x1.05, pen +1 | **none** | band band=black | Iron Psalm; own: pen +2 | 9 | reserve x0.85 |
| bolt.ammo.incendiary | Incendiary Rounds | 1500 | ignite 12%/60dps/3s | **none** | band band=blue | Pyre Rounds; own: ignite 22%/90dps/3.5s | 11 | dmg x0.95 |
| bolt.ammo.nachtglas | Nachtglas-Tipped | 2500 | dmg x1.25, slow 8%/0.3/1.5s | POWER gate | band band=nachtglas | Nachtglas Benediction; own: dmg x1.35, slow 16%/0.35/2s | 15 | reserve x0.8 |
| shotgun.mag.bandolier | Shell Bandolier | 750 | reload x0.78 | **none** | shell_belt | Pallbearer's Belt; all derived | 4 | move x0.98 |
| shotgun.mag.extended | Extended Tube | 1250 | mag x1.35, reserve x1.2 | **none** | tube_ext ext=0.4 | Longer Sermon; all derived | 9 | reload x1.08 |
| shotgun.barrel.choke | Full Choke | 900 | range x1.35, hip x0.7, aim x0.62 | **none** | choke | Narrow Gate; all derived | 6 | ads x1.05 |
| shotgun.barrel.compensator | Cutts Compensator | 1000 | recoil v0.7 h0.75 sw0.75 p0.8 rcv1.2 [flash x2.2] | **none** | comp | Choir Compensator; all derived | 7 | ads x1.05 |
| shotgun.sights.bead | Ivory Bead & Rib | 500 | ads x0.85, aim x0.85 | **none** | bead | Pale Eye; all derived | 2 | hip x1.06 |
| shotgun.sights.radium | Radium Night Sights | 600 | ads x0.8 | **none** | radium | Vigil Sights; all derived | 3 | sway x1.08 |
| shotgun.grip.quick_sling | Paratrooper Sling | 1000 | draw x0.92, sprint-reload | **none** | sling | Pilgrim's Sling; all derived | 7 | sway x1.12 |
| shotgun.grip.recoil_pad | Rubber Recoil Pad | 700 | recoil v0.8 p0.75 rcv1.2 | **none** | recoil_pad | Kneeler; all derived | 4 | draw x1.08 |
| shotgun.grip.sling | Leather Sling | 600 | sway x0.6, draw x0.85 | **none** | sling | Pallbearer's Strap; all derived | 3 | reload x1.05 |
| shotgun.ammo.magnum | Magnum Buckshot | 1250 | dmg x1.2 | recoil v1.15 p1.15 | band band=red | Gravedigger's Load; all derived | 9 | keep |
| shotgun.ammo.dragons_breath | Dragon's Breath | 1750 | ignite 30%/50dps/3s | **none** | band band=blue | Pyre Rounds; own: ignite 22%/90dps/3.5s | 12 | range x0.8 |
| shotgun.ammo.nachtglas | Nachtglas-Tipped | 2500 | dmg x1.2, slow 5%/0.3/1.5s | POWER gate | band band=nachtglas | Nachtglas Benediction; own: dmg x1.3, slow 10%/0.35/2s | 15 | reserve x0.8 |
| lmg.mag.extended | Extended Belt | 1750 | mag x1.6, reserve x1.2 | reload x1.15 | mag_ext ext=0.5 | Endless Litany; all derived | 12 | keep |
| lmg.barrel.flash_hider | Flash Hider | 1000 | recoil v0.85 h0.85 [flash x0.5] | **none** | hider | Veil of Ashes; all derived | 7 | ads x1.04 |
| lmg.barrel.heavy_barrel | Heavy Barrel | 1250 | range x1.25, hip x0.85, aim x0.75, heat-time x1.4 | move x0.97 | barrel_ext | Anvil Barrel; all derived | 9 | keep |
| lmg.sights.radium | Radium Night Sights | 600 | ads x0.8 | **none** | radium | Vigil Sights; all derived | 3 | sway x1.08 |
| lmg.sights.aa_sight | Spider-Web AA Sight | 900 | aim x0.75, ads x0.85 | **none** | aa_ring | Halo Sight; all derived | 6 | hip x1.1 |
| lmg.grip.quick_sling | Paratrooper Sling | 1250 | draw x0.92, sprint-reload | **none** | sling | Pilgrim's Sling; all derived | 9 | sway x1.12 |
| lmg.grip.bipod | Bipod | 1250 | sway x0.5, aim x0.75, recoil v0.75 h0.75 sw0.75 | move x0.97, draw x1.1 | bipod | Tripod of the Vigil; all derived | 9 | keep |
| lmg.grip.sling | Assault Sling | 900 | move x1.05, hip x0.85, draw x0.8 | **none** | sling | Pallbearer's Strap; all derived | 6 | reload x1.05 |
| lmg.ammo.tracer | Tracer Belt | 1000 | aim x0.8, hip x0.9 | **none** | band band=red | Lantern Belt; all derived | 7 | reserve x0.9 |
| lmg.ammo.ap | Armour-Piercing | 1250 | dmg x1.05, pen +1 | **none** | band band=black | Iron Psalm; own: pen +2 | 9 | reserve x0.85 |
| lmg.ammo.incendiary | Incendiary Rounds | 1750 | ignite 12%/60dps/3s | **none** | band band=blue | Pyre Rounds; own: ignite 22%/90dps/3.5s | 12 | dmg x0.95 |
| lmg.ammo.nachtglas | Nachtglas-Tipped | 3000 | dmg x1.2, slow 5%/0.3/1.5s | POWER gate | band band=nachtglas | Nachtglas Benediction; own: dmg x1.3, slow 10%/0.35/2s | 15 | reserve x0.8 |
| launcher.mag.ready_rack | Rocket Ready-Rack | 1500 | reserve x1.5 | move x0.97 | none | Reliquary Rack; all derived | 11 | keep |
| launcher.barrel.muzzle_ring | Muzzle Ring (54/1) | 1000 | sway x0.78, ads x0.88, move x1.03 | **none** | barrel_band | Censer Ring; all derived | 7 | draw x1.08 |
| launcher.sights.range_sight | Ranging Sight | 750 | aim x0.55, hip x0.8 | **none** | none | Psalter Sight; all derived | 4 | ads x1.1 |
| launcher.sights.radium | Radium Night Sights | 600 | ads x0.8 | **none** | radium | Vigil Sights; all derived | 3 | sway x1.08 |
| launcher.grip.quick_sling | Paratrooper Sling | 1000 | draw x0.92, sprint-reload | **none** | none | Pilgrim's Sling; all derived | 7 | sway x1.12 |
| launcher.grip.shoulder_pad | Padded Shoulder Rest | 600 | move x1.04, draw x0.8 | **none** | none | Yoke; all derived | 3 | sway x1.1 |
| launcher.ammo.heat | Hollow-Charge Rockets | 2000 | dmg x1.25 | **none** | band band=black | Thunder Psalm; all derived | 13 | reserve x0.8 |
| launcher.ammo.nachtglas | Nachtglas-Tipped | 3000 | dmg x1.2, slow 5%/0.3/1.5s | POWER gate | band band=nachtglas | Nachtglas Benediction; own: dmg x1.3, slow 10%/0.35/2s | 15 | reserve x0.8 |
| special.mag.extra_tank | Third Fuel Tank | 1750 | mag x1.5, reserve x1.25 | move x0.96 | none | Trinity Tanks; all derived | 12 | keep |
| special.barrel.long_nozzle | Long Nozzle | 1250 | reach 9m | **none** | nozzle | Long Arm of the Law; own: reach 11m | 9 | move x0.98 |
| special.grip.quick_sling | Paratrooper Harness | 1000 | draw x0.92, sprint-reload | **none** | none | Pilgrim's Harness; all derived | 7 | sway x1.12 |
| special.grip.harness | Pack Harness | 750 | move x1.05, draw x0.8 | **none** | none | Penitent's Yoke; all derived | 4 | sway x1.1 |
| special.ammo.napalm | Thickened Fuel | 2000 | dmg x1.25 | **none** | none | Brimstone; all derived | 13 | mag x0.85 |

Counts: 82 distinct class rows; 64 have no numeric drawback (57 nothing at all, 7 only the power gate). weapons_core.md's "about half are pure upside" is too low: it is 78 % of class rows.

### 2.5 Attachment rows: the M1911's own table (`own_table`, attachments.json:1964-2302; boost 0, so every Crucible number is its own)

No row has a `model` key: the parts are hand-fitted in gravelight/weapons/m1911_kit_models.gd:126-181 (every option draws something; the two ammo options share one part). Base gun: mag 8, reserve 80.

| Row | Name | Scrip | Benefits [look] | Drawback | Model key | Crucible block | L* | D* |
|---|---|---|---|---|---|---|---|---|
| m1911.mag.extended | Extended Mag | 750 | mag=12 (base 8), reserve=96 (base 80) | **none** | none | Penitent's Magazine; own: mag=18, reserve=144 | 4 | reload x1.08 |
| m1911.mag.drum | Drum Mag | 1500 | mag=30 (base 8), reserve=150 (base 80) | reload x1.45, ads x1.35, move x0.97, draw x1.15 | none | Rosary Drum; own: mag=40, reserve=200, reload x1.3, ads x1.25, move x0.98, draw x1.1 | 11 | keep |
| m1911.barrel.match | Match Barrel | 1000 | range x1.5, dmg x1.15 | **none** | none | Vesper Match; own: range x1.8, dmg x1.25, pen +1 | 7 | ads x1.08 |
| m1911.barrel.compensator | Compensator | 1000 | rpm x1.1, recoil v0.6 h0.6 sw0.6 p0.6 rcv1.25 [flash x2.6] | **none** | none | Censer Compensator; own: rpm x1.15, recoil v0.5 h0.5 sw0.5 p0.5 rcv1.35, flare 6m/80dps/3s, flash x3.2 | 7 | ads x1.05 |
| m1911.barrel.suppressor | Suppressor | 1000 | suppressed [flash x0.25, -9dB] | dmg x0.9 | none | Vow of Silence; own: head x1.15, suppressed, flash x0.2, -10dB | 7 | keep |
| m1911.sights.radium | Radium Night Sights | 600 | ads x0.75 | **none** | none | Vigil Sights; own: ads x0.65, aim x0.8 | 3 | sway x1.08 |
| m1911.sights.raised_target | Raised Target Sight | 600 | aim x0.5 [zoom 0.86] | **none** | none | Steeple Sight; own: aim x0.35, sway x0.85, zoom 0.82 | 3 | ads x1.1 |
| m1911.grip.stock | Detachable Shoulder Stock | 900 | sway x0.4, aim x0.85, recoil v0.8 h0.75 sw0.75 | move x0.98, draw x1.25 | none | Pallbearer Stock; own: sway x0.3, aim x0.75, recoil v0.65 h0.65 sw0.65, move x0.99, draw x1.15 | 6 | keep |
| m1911.grip.checkered | Checkered Grips | 500 | hip x0.7, draw x0.75 | **none** | none | Confessor's Grips; own: hip x0.6, move x1.03, draw x0.65 | 2 | sway x1.08 |
| m1911.ammo.hollow_points | Hollow-Points | 1200 | head x1.35 | **none** | none | Last Word Hollow-Points; own: head x1.5, neck x1.2 | 9 | arms x0.85, legs x0.85 |
| m1911.ammo.nachtglas | Nachtglas-Tipped | 2000 | dmg x1.2, slow 6%/0.3/1.5s | POWER gate | none | Nachtglas Benediction; own: dmg x1.3, slow 12%/0.35/2s | 15 | reserve x0.8 |

### 2.6 Attachment rows: per-weapon overrides that change a number, a model or add a row (attachments.json:2399-2897)

| Gun | Row | Change | Name | Scrip | Benefits [look] | Drawback | Model key | Crucible block | L* |
|---|---|---|---|---|---|---|---|---|---|
| webley | mag.speedloader | added | Prideaux Speedloader | 750 | reload x0.65 | **none** | "" (blank) | Six Pallbearers; all derived | 4 |
| thompson | mag.drum | changed: set,scale,r,w,hide_mag,upgraded | 50-Round L Drum | 2250 | mag=50 (base 30), reserve=250 (base 210) | reload x1.4, ads x1.25, move x0.96, draw x1.15 | drum r=0.068 w=0.052 hide_mag=true | Chicago Lament: C Drum; own: mag=100, reserve=400 | 13 |
| thompson | grip.foregrip | changed: model | Grooved Foregrip | 900 | hip x0.75, recoil h0.75 sw0.75 | **none** | "" (blank) | Gravedigger's Handle; all derived | 6 |
| thompson | barrel.compensator | changed: model | Recut Cutts Compensator | 1000 | recoil v0.7 h0.75 sw0.75 p0.8 rcv1.2 [flash x2.2] | **none** | "" (blank) | Choir Compensator; all derived | 7 |
| mp40 | mag.drum | changed: scale,model,upgraded | Twin-Mag Slide (MP40/II) | 2250 | mag x2, reserve x1.4 | reload x1.4, ads x1.25, move x0.96, draw x1.15 | twin_mag r=0.06 w=0.05 | Twin Graves; all derived | 13 |
| ppsh41 | mag.extended | changed: price,set,scale,stats,model,upgraded | Sectional Box Magazine | 750 | reload x0.7, ads x0.88, move x1.03 | mag=35 (base 71), reserve=245 (base 284) | "" (blank) | Red Winter Box; own: mag=55, reserve=385 | 4 |
| bellwether | mag.extended | changed: price,set,scale,stats,model,upgraded | Sectional Box Magazine | 750 | reload x0.7, ads x0.88, move x1.03 | mag=35 (base 71), reserve=245 (base 284) | "" (blank) | Red Winter Box; own: mag=55, reserve=385 | 4 |
| bren | mag.extended | changed: upgraded | Long Box Magazine | 1750 | mag x1.6, reserve x1.2 | reload x1.15 | mag_ext ext=0.5 | Last Orders: Doubles; all derived | 12 |
| kar98k | mag.trench | added | Trench Magazine | 1500 | mag=25 (base 5), reserve=150 (base 50) | ads x1.15, move x0.97 | trench_mag | Final Verdict: Docket; own: mag=40, reserve=200 | 11 |
| m1_garand | mag.extended | changed: set,scale,model,upgraded | T20 Box Conversion | 1250 | mag=20 (base 8), reserve=160 (base 96) | reload x1.1 | trench_mag ext=0.4 | Eight-Ping Benediction: Twenty; own: mag=30, reserve=240 | 9 |
| gewehr43 | sights.scope | changed: scope,feel | ZF4 Scope | 1500 | range x1.25, aim x0.4, sway x0.85 [zoom 0.34] | ads x1.3 | scope scope=4.0 | Watchman's Glass; own: zoom 0.41 | 11 |
| m1_carbine | mag.extended | changed: scale | 30-Round Banana Mag | 1250 | mag x2, reserve x1.4 | reload x1.1 | mag_ext ext=0.4 | Requiem Magazine; all derived | 9 |
| lamplighter | mag.extended | changed: scale | 30-Round Banana Mag | 1250 | mag x2, reserve x1.4 | reload x1.1 | mag_ext ext=0.4 | Requiem Magazine; all derived | 9 |
| stg44 | mag.extended | changed: scale,stats,model | Twin-Pack Magazines | 1250 | reload-part x0.7, reload-empty x0.8, reserve x1.3 | **none** | twin_mag ext=0.4 | Litany Magazine; all derived | 9 |
| springfield | sights.high_power | added | Unertl 8x Glass | 1250 | aim x0.6 [zoom 0.2] | sway x1.1, ads x1.1 | none | Long Goodbye: Far Shore; own: zoom 0.18 | 9 |
| springfield | sights.radium | changed: model | Radium Reticle | 600 | ads x0.82 | **none** | "" (blank) | Vigil Sights; all derived | 3 |
| ptrs41 | barrel.muzzle_brake | added | Muzzle Brake | 1250 | recoil v0.65 p0.7 rcv1.25 | **none** | brake | Bear Tax: Exemption; all derived | 9 |
| bar | mag.extended | changed: scale | 40-Round Magazine | 1750 | mag x2, reserve x1.3 | reload x1.15 | mag_ext ext=0.5 | Endless Litany; all derived | 12 |
| mg42 | mag.extended | changed: scale,model | 250-Round Belt Box | 1750 | mag x2, reserve x1.3 | reload x1.15 | belt_box ext=0.5 | Endless Litany; all derived | 12 |
| mg42 | grip.bipod | changed: replace_legs | Heavy Zweibein | 1250 | sway x0.5, aim x0.75, recoil v0.75 h0.75 sw0.75 | move x0.97, draw x1.1 | bipod replace_legs=true | Tripod of the Vigil; all derived | 9 |
| m1919 | mag.extended | changed: scale,model | 250-Round Belt Box | 1750 | mag x2, reserve x1.3 | reload x1.15 | belt_box ext=0.5 | Endless Litany; all derived | 12 |
| m1919 | grip.bipod | changed: replace_legs | M2 Bipod | 1250 | sway x0.5, aim x0.75, recoil v0.75 h0.75 sw0.75 | move x0.97, draw x1.1 | bipod replace_legs=true | Tripod of the Vigil; all derived | 9 |
| m1919 | barrel.heavy_barrel | changed: stats,model | Spare Barrel & Asbestos Mitt | 1250 | heat-time x1.6, aim x0.8 | **none** | "" (blank) | Anvil Barrel; all derived | 9 |

Overrides that only rename or re-describe a class row (numbers, price, model and level as the class row): mosin_nagant scope "PU Scope"; kar98k scope "ZF39 Scope" and suppressor text; m1_garand scope "M84 Scope (M1C)"; gewehr43 mag "Twenty-Round Box"; m1_carbine and lamplighter scope "Weaver 330 Scope"; ptrs41 scope "PE Scope"; sawed_off recoil pad text; bar bipod "M1918A2 Bipod"; mg42 flash hider name; bren mag "Long Box Magazine" (Crucible name "Last Orders: Doubles").
Rows removed per gun: webley mag.extended; ppsh41, bellwether, type100, sten mag.drum (fg42 lists it too, its class has none); springfield sights.scope; ptrs41 barrel.suppressor, barrel.flash_hider, mag.stripper (so the PTRS has no mag slot); sawed_off mag.extended, barrel.compensator. panzerschreck and flamethrower have empty entries (`{}`, :2898-2899).
Refused, no table: ashlight, totenglocke, elmsfeuer (:2900-2907), lodestone, undertow (`refuse_classes` wonder, :2922), trench_knife, etool, coal_shovel, gramophone (:2909-2919).

### 2.7 What each gun ends up with (resolved table per gun)

Full kit = one option per slot. Damage stack = best `damage` product over slots (body) and best `damage x limb.head` (head), base parts. Upgraded column = the same stack with Crucible blocks (derived x1.35 or own numbers).

| Gun(s) | Class | Options | No numeric drawback | Cheapest / dearest full kit (Scrip) | Body dmg stack (base / upgraded) | Head stack | Mag: base to best option |
|---|---|---|---|---|---|---|---|
| m1911 | pistol (own) | 11 | 8 | 4050 / 6000 | x1.38 / x1.625 | x1.5525 | 8 to 30 (drum; 40 upgraded) |
| walther_p38, luger_p08 | pistol | 7 | 6 | 4050 / 4850 | x1.2 / x1.3 | x1.3 | 8 to 12 |
| webley | pistol | 7 | 6 | 4050 / 4850 | x1.2 / x1.3 | x1.3 | 6 (speedloader only) |
| mp40, thompson | smg | 12 | 7 | 4650 / 7900 | x1.296 / x1.44 | x1.404 | 32 to 64; 30 to 50 (100 upgraded) |
| ppsh41, bellwether | smg | 11 | 7 | 4150 / 6400 | x1.296 / x1.44 | x1.404 | 71 (its "extended" row is a 35-round box) |
| type100, sten | smg | 11 | 7 | 4650 / 6900 | x1.296 / x1.44 | x1.404 | 30 to 45; 32 to 48 |
| stg44, fg42 | assault | 13 | 9, 8 | 4650 / 8250 | x1.296 / x1.44 | x1.404 | 30 (twin-pack: reserve and reload only); 20 to 30 |
| m1_garand, gewehr43, m1_carbine, lamplighter | rifle | 12 | 9 | 4550 / 7750 | x1.32 / x1.476 | x1.32 | 8 to 20; 10 to 16; 15 to 30; 15 to 30 |
| kar98k | bolt | 13 | 10 | 4050 / 8000 | x1.375 / x1.532 | x1.375 | 5 to 25 (40 upgraded) |
| mosin_nagant | bolt | 12 | 10 | 4050 / 7250 | x1.375 / x1.532 | x1.375 | 5 |
| springfield | sniper | 12 | 10 | 4050 / 7000 | x1.375 / x1.532 | x1.375 | 5 |
| ptrs41 | sniper | 10 (4 slots) | 9 | 3400 / 6250 | x1.375 / x1.532 | x1.375 | 5 |
| trench_gun, sawed_off | shotgun | 12, 10 | 11, 9 | 4000 / 6350, 4000 / 5750 | x1.2 / x1.3 | x1.2 | 6 to 8; 2 |
| bar, bren | lmg | 12 | 9 | 5250 / 8150 | x1.2 / x1.3 | x1.2 | 20 to 40; 30 to 48 |
| mg42, m1919 | lmg | 12 | 9, 10 | 5250 / 8150 | x1.2 / x1.3 | x1.2 | 125 to 250 |
| panzerschreck | launcher | 8 | 7 | 5700 / 7250 | x1.25 / x1.3375 | x1.25 | 1 (reserve x1.5) |
| flamethrower | special | 5 (4 slots) | 4 | 5750 / 6000 | x1.25 / x1.3375 | x1.25 | 200 to 300 |

Totals over the 28 guns that take parts: 304 gun-option pairs, 228 (75 %) with no numeric drawback. Wall prices for scale: kar98k 200, mosin 300, m1_garand and m1_carbine 600, mp40 1000, thompson and stg44 1200.

### 2.8 Facts the rows expose

- No `level`, `unlock` or `rank` key exists on any option, class or weapon entry in attachments.json, and `WeaponKit.REASONS` (weapon_kit.gd:33-38) and `check` (:343-356) know only no_gun, wrong_weapon, unknown, installed, needs_power, refused (+ no_scrip in gravelight/world/armorers_bench.gd:202).
- Type coverage against the order's list: optics (scope, high_power, Vampir scope); iron-sight variants (radium, aperture, bead, aa_sight, range_sight, raised_target); muzzle devices (compensator, suppressor, flash_hider, choke, muzzle_brake, muzzle_ring); barrels (long_barrel, match, heavy_barrel, long_nozzle); stocks (m1911 stock only; cheek_pad, recoil_pad, shoulder_pad sit in the grip slot); grips (foregrip, checkered); slings (sling, quick_sling, harness); bipods (lmg only); magazines and drums (extended, drum, trench, stripper, bandolier, speedloader, ready_rack, extra_tank); ammunition (hollow_points, ap, incendiary, magnum, dragons_breath, tracer, heat, napalm). **Bayonets: none.** Nachtglas: one option, `ammo.nachtglas` (kit_slow), on 7 class tables and the M1911.
- Effects that are not a plain number already have hooks: `kit_slow`, `kit_flare`, `kit_ignite` in `WeaponKit.on_hit` (weapon_kit.gd:570-581), `kit_penetration`, `suppressed`, `sprint_reload`, `reach` as props.
- Options that draw nothing (no `model` key or `""`): pistol checkered; smg and assault aperture; bolt and sniper stripper; launcher ready_rack, range_sight, quick_sling, shoulder_pad; special extra_tank, quick_sling, harness, napalm; webley speedloader; thompson foregrip and compensator; ppsh41 and bellwether sectional box; springfield high_power and radium; m1919 heavy_barrel. 18 distinct rows, 30 gun-option pairs.
- Data oddities: Dragon's Breath's Crucible block is named "Pyre Rounds" and lowers the ignite chance from 30 % to 22 % (attachments.json:1352-1370; the block equals the incendiary one). The m1919 `heavy_barrel` override replaces the whole `stats` group and so loses the class row's move x0.97 (:2886). stg44 "Twin-Pack Magazines" (:2723) swaps the class row's reload x1.1 drawback for reload x0.7 / x0.8 and keeps no cost. The gewehr43 ZF4 override sets `feel.ads_zoom` 0.34 on the base row only (:2658-2669); the Crucible block it inherits carries its own `feel` (0.41), and `variant()` takes the upgraded block's group whole (weapon_kit.gd:239, :259-261), so the upgraded Gewehr 43 scope zooms less than the base one. The kar98k trench magazine turns a 200-Scrip, 5-round rifle into 25 rounds (:2592).
- Weapon level cost (progress_math.gd:87-105): total XP to reach L2 500, L3 1150, L4 1950, L6 4000, L7 5250, L9 8200, L11 11750, L12 13750, L13 15900, L15 20650, L20 35150, L30 75400. At 10 XP a kill that is 50, 115, 195, 400, 525, 820, 1175, 1375, 1590, 2065, 3515, 7540 kills. L15 is almost exactly the Gold camo (2000 kills).

## 3. How it is wired (who calls what and when; host or client authority; test and headless seams)

- Buying a part: `ArmorersBench.buy` (gravelight/world/armorers_bench.gd:183-217) -> `WeaponKit.gun_of` -> `WeaponKit.check(w, slot, option, power_on, companion)` -> on a client `Net.session.request_call(bench, &"buy_for", ...)` and returns "pending" (:194-200); on the host `Economy.spend` then `WeaponHolder.fit_attachment` (weapon_holder.gd:522-527, which calls `WeaponKit.install`). The host decides; the only non-test callers of `check` are armorers_bench.gd:188 and :237.
- Other readers of the option list and price: armorers_bench_ui.gd:367, :386-387 (stat bars preview), ui/pause_map_view.gd:997-1001 (bench order list on the map), bots/bot_mark_orders.gd:422 and bots/bot_mark_task.gd:346 (bots buy parts).
- Numbers reach the gun through `WeaponKit.compile` (weapon_kit.gd:304-324) into `WeaponInstance._kit_mods`; `WeaponInstance.f(key)` multiplies any weapon data key by `stats[key]`, `limb_mult` multiplies by `limb[<head|neck|torso|arms|legs>]` (weapon_instance.gd:209-221), so a new drawback on any existing key needs no code.
- The one profile-driven kit: `WeaponHolder._apply_profile_kit` (weapon_holder.gd:189-192) -> `M1911Kit.apply_start` (m1911_kit.gd:257-266), local human only, bots, Jakub and mirrors skipped; it has no Classic Rules check.
- Weapon XP: collected in `cur_match["weapon_xp"]` (profile_save.gd:1570-1572), added to `profile["weapon_xp"]` at match end (`_commit_weapons`, :1768, :1833-1837), keyed by base weapon (:872). A level therefore never changes during a match.
- What the host knows about a peer's guns: the identity blob's `weapons[wid]` = `{camo, charm, stamp, tally}` and only for guns that have a cosmetics entry (player_identity.gd:74-83, cleaned at :242-252). No XP, no level. Muster already works on trust: "the host trusts the peer's rank" (muster.gd:301-309).
- Seams: `WeaponKit.from_build("kar98k:mag=trench")` (weapon_kit.gd:463-477) builds any kit without a scene; `sight_stock_builds` (:488-503) feeds tools/ads_check; the frozen table gravelight/tests/fixtures/m1911_attachments_t068.json.

## 4. The work order against what exists (a table: clause | exists? | evidence path:line | what must be added)

| Clause | Exists? | Evidence | What must be added |
|---|---|---|---|
| :37 every unlock, curve and cap in one table | data only, in 20 files | sections 2.1-2.3 | the PLAN table: these rows plus the new columns |
| A2 every weapon has its own level | yes, 30 levels | progression.json:640-646 | XP only from kills and headshot kills; "boss damage, rounds survived with it" have no key |
| A2 weapon levels unlock attachments | no | no level key; weapon_kit.gd:33-38, :343-356; menu_stats.gd:69 | a level per row (L*), a `locked` reason, the peer's level sent to the host, a rule for bots and Jakub |
| A2 period-correct types | 10 of 11 type groups | 2.8 | bayonets (no slot, no option); stocks are thin outside the M1911 |
| A2 experimental Nachtglas set with an effect | one ammo option | 2.4 rows `ammo.nachtglas` | the set itself; hooks exist (on_hit, props) |
| A2 every attachment is a trade-off | no: 228 of 304 pairs have none | 2.4-2.7 | a drawback on 64 class rows, 8 M1911 rows and the override rows marked **none** (D*) |
| A2 model every attachment | 25 model keys; 18 rows draw nothing | weapon_kit_models.gd:57-116; 2.8 | models for the 18 rows and every new row |
| A2 stat bars that move | yes, six bars | weapon_kit.gd:531-563; armorers_bench_ui.gd:386-387 | reuse in the menu gunsmith |
| A2 works with the Crucible | yes, every row has an `upgraded` block | test_weapon_kit.gd:70-88 | decide the fade: drawbacks shrink to 60 % after the Crucible (weapon_kit.gd:268-271) |
| A2 loadout guns meet the economy | prices only | 2.7 | a full saved build is worth 3400-8250 Scrip per gun (Crucible upgrade: 5000) |
| A1 slots open as you level | Habit slots 1/2/3 at rank 1/10/25 | muster.json:4-8 | 24 ranks have no unlock; nothing gameplay after rank 28 |
| Rule 1 caps are stated and tunable | all but two are data | 2.3 | `VETERAN_MAX` constant (player_identity.gd:23) and the 0.6 drawback factor (weapon_kit.gd:270) are code |
| Rule 3 Classic Rules | Muster off in Classic | muster.gd:316-329 | the M1911 pick and any new saved build must be switched off too (weapon_holder.gd:189-192) |

## 5. Extension points (where new code and data should attach so nothing is rebuilt)

- **Level per row:** a sibling table next to `options`, for example `"unlock_levels": {"mag.extended": 4, ...}` on each class entry and each weapon entry (override wins, same order as `_merge_into`, weapon_kit.gd:149-174). Do not put the key inside the M1911's option dicts: test_weapon_kit.gd:46-50 compares `cfg["options"]` byte for byte with the frozen fixture (a sibling key is not compared). If the key goes inside option dicts instead, add it to the keys `variant()` copies from the base block (`price`, `requires_power`, `locked_text`, weapon_kit.gd:240-242).
- **The lock:** one new reason in `REASONS` and one branch in `WeaponKit.check` behind a new optional argument (default: unlocked), so the two callers in armorers_bench.gd pass the buyer's level and nothing else changes. `ArmorersBench.options_for_gun` already returns a `reason` per row (:227-240) that the UI and the pause map print.
- **Drawbacks:** add keys to the existing `stats`, `recoil`, `limb`, `scale` groups or `draw`; `variant()` derives the Crucible number for class rows automatically. M1911 rows need the upgraded number written by hand (boost 0).
- **The fade factor:** read 0.6 from attachments.json next to `upgrade_boost` (:32).
- **A sixth slot (bayonet lug):** `slot_ids` (attachments.json:3-9) plus the literal slot list in `WeaponKitModels.dress` (weapon_kit_models.gd:61) plus test_weapon_kit.gd:80 (`assert_between(slots.size(), 3, 5)`). A bayonet inside the existing `barrel` slot needs none of that but then competes with the muzzle devices.
- **The peer's weapon level:** one more int in the identity blob's `weapons[wid]` entry next to `tally` (player_identity.gd:78-80, clamp at :242-252), filled for the guns in the player's saved builds rather than all 28 (blob cap 4096 bytes).
- **Rank ladder:** the 24 empty ranks in 2.1. **Weapon ladder:** levels 16-30 are free for new parts in the L* proposal.
- **The M1911 pick:** `loadout_pick.kills` 75 and `finishes` (attachments.json:2312-2397) are the existing kill-gated rows to fold into, or leave beside, weapon levels.

## 6. Hazards (UPDATE 39 files, the egg guard, the real profile, performance, the web build, net authority, anything fragile)

- **UPDATE 39:** nothing in this area needs perk_layout.json, the joined map or flight code. The Totenglocke (bell egg) is refused by the bench in data (attachments.json:2900-2907); leave that entry alone. A "bought gun arrives with my saved build" hook lands in or beside `WeaponHolder.give_weapon` (weapon_holder.gd:449), which already carries the bell egg's `bell_claim` check (:450, also :479 and :704; gravelight/world/bell_claim.gd is an UPDATE 39 file): add the hook after that check and land it late.
- **Egg guard:** untouched here. Note only that the sealed challenge `s_egg_radio` (quest map00_radio, reward card_sealed_dial) already exists for Part B's egg.
- **Pinned tests:** frozen M1911 table (test_weapon_kit.gd:46-66: every option, price and compiled number, base and upgraded); class prices and names (:107-128); numbers (:148-176: mp40 extended 48 and drum 64, choke hip x0.7, bipod sway x0.5 and recoil x0.75, kar98k trench 25, ready rack reserve 15, scope zoom 0.32); thompson drum 50 (:131-135); slots 3-5 (:80); more than 200 model builds (:344); test_m1911_kit.gd:36 prices, :277 loadout pick. Adding a drawback to an M1911 row means re-freezing the fixture on purpose; adding a `damage` or `mag` drawback to the rows above breaks those asserts.
- **Trade-offs fade:** after the Crucible every class drawback shrinks to 60 % while benefits grow x1.35, so "no obvious best" must be checked on the upgraded numbers too.
- **Rule 1 numbers:** today's full kit adds x1.2 to x1.38 body damage before the Crucible and x1.3 to x1.625 after, on top of tier II and III (x1.5, x2.0). Magazine rows are the larger effect (kar98k x5, m1_garand x2.5, thompson x1.67 and x3.3 upgraded).
- **Net authority:** the host has no weapon level for a peer; a lock checked on the client only is advisory. Bots and Jakub have no profile (weapon_holder.gd:189-191), so a lock that reads the buyer's profile would stop them buying parts (bot_mark_orders.gd:422, bot_mark_task.gd:346).
- **Real profile:** `M1911Kit._equip` saves the profile directly (m1911_kit.gd:249-253); weapon XP lives in the profile. Probes must stay on the headless profile (profile_save.gd:22).
- **Classic Rules asymmetry:** a level lock is a restriction, not a bonus. If Classic turns "Part A" off wholesale, a new player has more bench options in Classic than outside it.
- **Carry cap leak:** full_haversack multiplies the starting reserve past `reserve_max` (muster.gd:390-401); a reserve drawback on ammo rows interacts with it.
- **Performance and web build:** nothing new; the tables are read from one JSON. Whether `WeaponKit.table` caches the resolved table was not verified.

## 7. "You decide" inputs (each open design call in your area: the options and your recommendation with one reason)

1. **Which level unlocks which row.** Options: (a) by price, one ladder for every gun: Scrip <= 500 L2, <= 600 L3, <= 750 L4, <= 900 L6, <= 1000 L7, <= 1250 L9, <= 1500 L11, <= 1750 L12, <= 2250 L13, any `requires_power` row L15 (the L* column); (b) hand-set per gun; (c) the same ladder squeezed to L10. **Recommend (a):** the price already encodes the designers' ranking, slots open in a readable order (sights and sling L3, magazine L4, barrel L6-7, ammunition L7-9, scopes and suppressors L11, drums L13, Nachtglas L15 = about the Gold camo), and it is one rule to test. Levels 16-30 then carry the new period parts and the experimental Nachtglas set.
2. **The drawback per row.** The D* column gives one per row from keys the code already reads (reload, `ads_time`, `sway`, `draw`, `move_mult`, `scale.reserve`, `limb.arms/legs`, range). **Recommend adopting D* as the starting numbers** and keeping every one small (4-20 %): the reason is that no new stat code is needed and the bench stat bars already show them.
3. **Do the drawbacks apply at the bench too (critic Contradiction 16)?** Options: bench-bought parts stay pure upgrades, or one table for both. **Recommend one table:** order :68 says every attachment; two rule sets for the same part cannot be shown in one gunsmith screen.
4. **The Crucible fade.** Options: keep 0.6, or 1.0 (drawbacks never shrink). **Recommend 0.8, in data:** the Crucible should still feel like a reward, but 0.6 with x1.35 benefits removes most trade-offs by round 15.
5. **Saved build on a bought gun (critic Contradiction 4).** Options: (a) free, worth 3400-8250 Scrip a gun; (b) charged in full on top of the wall price; (c) free only for rows flagged as sidegrades, the rest waits at the bench at its price. **Recommend (c) with a per-row flag `bench_only`** on every damage ammunition row, every magazine row of x2 or more (drum, trench, T20, belt box, banana) and Nachtglas: the bench and the round economy keep their job, which is what the order asks to protect.
6. **Locks for bots, Jakub and Classic.** **Recommend: bots and Jakub are never locked; in Classic Rules the bench behaves exactly as today (no locks, no saved build, no M1911 pick):** Classic then means "the game before Part A" and needs one flag.
7. **The M1911 pick (75 kills).** Fold into M1911 weapon level 3-4 (115-195 kills) or keep. **Recommend keep the data and gate it by Classic only:** it is pinned by test_m1911_kit.gd:277 and already a capped start bonus.
8. **Fix the four data oddities in 2.8** (Dragon's Breath upgrade, m1919 heavy barrel, twin-pack, Gewehr 43 upgraded zoom) while the table is open. **Recommend yes:** each is a one-line data change and each breaks "no obvious best".

## 8. Tests and smokes (what covers this area now; what new ones the order needs here)

Now: gravelight/tests/unit/test_weapon_kit.gd (16 tests: tables or refusals for every gun, prices, exclusivity, stats, Crucible carry, Jakub hand-over, campaign and co-op carry, bench API, models for every option, scope sight line, ads_check build list), test_m1911_kit.gd (19 tests), test_muster.gd (309 lines), test_progression.gd (196), test_progression_u22.gd (581), test_perk_caps.gd, test_perk_tiers.gd, test_perk_tier4.gd, test_deployment.gd, test_u30_store.gd, test_weapon_cosmetics.gd; smoke gravelight/tools_src/smoke_muster.gd. Not run by me.

New, for this area:
- every option on every gun has an unlock level between 2 and `max_level`, and every slot of every gun has at least one row at L5 or lower;
- every option has at least one drawback by the `LOWER_BETTER` rule, base and upgraded (the classifier used for 2.4, as a GUT test), and the `requires_power` gate does not count as one;
- caps: body damage stack per gun, base and upgraded, under a number the PLAN fixes; best magazine under a multiple the PLAN fixes;
- the lock: `check` returns the new reason below the level, "" at it; bots and Jakub are not locked; Classic Rules gives today's bench;
- the host: a client with a forged level gets whatever the PLAN decides (trusted like rank, or refused);
- the M1911 fixture re-frozen once, with the diff reviewed;
- the PLAN table generated from data by a tool and compared in a test, so the table cannot drift from the JSON.

## 9. Open questions for the lead

1. Is a level lock enforced at the in-match bench (every player, every map), or only in the menu gunsmith for saved builds? The rows support either; the first changes the live game for every existing player with low weapon levels.
2. Existing players keep their weapon XP: with ladder (a) a player with Gold on a gun has every current part at once. Acceptable?
3. May the M1911's frozen T-068 table be changed (drawbacks, levels), given the test that pins it?
4. Bayonet: a sixth `lug` slot (touches weapon_kit_models.gd:61 and the 3-5 slot test, test_weapon_kit.gd:80) or a row in `barrel`?
5. Should weapon XP gain the order's other sources (boss damage, rounds survived with the gun), and at what rate against 10 per kill?
6. Do the 18 rows that draw nothing get models in this update, or only the new rows?
7. Is `bench_only` (decision 5) acceptable as the answer to both critic contradictions 4 and 16?
