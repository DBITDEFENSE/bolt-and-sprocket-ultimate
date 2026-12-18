# UPDATE 40 audit: the front end (menus, controller, announcements, dev launcher, Electron launcher)

Reader key: `menus_ui`. Checkout `.wt/u40-00`, branch `u40-00`, HEAD `cfb03e510`. Read-only; nothing run.
All paths are relative to the checkout root. "nv" = not verified.

## 1. Files read (path, lines)

Read whole:

| File | Lines | File | Lines |
|---|---|---|---|
| docs/work_orders/UPDATE_40.md | 196 | gravelight/ui/main_menu.gd | 585 |
| gravelight/ui/menu_screen.gd | 400 | gravelight/ui/menu_kit.gd | 1152 |
| gravelight/ui/menu_stats.gd | 177 | gravelight/ui/menu_muster.gd | 444 |
| gravelight/ui/menu_model_view.gd | 312 | gravelight/ui/menu_cosmetics.gd | 554 |
| gravelight/ui/armorers_bench_ui.gd | 499 | gravelight/ui/menu_challenges.gd | 291 |
| gravelight/ui/menu_customize.gd | 57 | gravelight/ui/menu_character.gd | 370 |
| gravelight/ui/front_practice.gd | 128 | gravelight/ui/rank_up_banner.gd | 84 |
| ui/dev_launcher.gd | 714 | Play.bat / DevLauncher.bat | 9 / 14 |
| gravelight/ui/after_action.gd | 773 | | |
| data/gravelight/ui.json | 143 | gravelight/tools_src/smoke_menus.gd | 207 |
| gravelight/tools_src/smoke_front_shortcuts.gd | 99 | gravelight/tools_src/smoke_launcher.gd | 202 |
| launcher/main.js | 243 | launcher/README.md | 136 |
| launcher/src/playtime.js | 21 | docs/gravelight/UI_KIT.md | 123 |
| docs/u30/t397_menus.md | 356 | docs/u37/ui_audit.md, icons.md, claude_phase_a.md | 77, 69, 93 |

Read in part (ranges given), the rest by function outline only:

| File | Lines | Part read |
|---|---|---|
| gravelight/autoload/profile_save.gd | 2317 | 1-230, 310-569, 1970-1990, 2120-2175 + grep |
| gravelight/ui/menu_settings.gd | 756 | 1-150, 596-730 |
| gravelight/ui/menu_store.gd | 1128 | 1-260 |
| gravelight/ui/menu_lobby.gd | 1141 | 1-135 + outline |
| gravelight/ui/gl_icons.gd | 346 | 1-140 + outline |
| gravelight/tests/unit/test_menu_rework.gd | 506 | 1-110, 160-200 + test names |
| gravelight/tests/unit/test_menu_scene.gd | 185 | 148-176 + test names |
| gravelight/tools_src/smoke_menus_pad.gd | 365 | 1-40 + the screen list |
| gravelight/tools_src/play_u27.gd | 211 | 1-50 |
| gravelight/autoload/quest_manager.gd | 1247 | 1060-1100 |
| launcher/renderer/app.js, index.html | 856, 292 | 440-454; 205-218 + grep |
| launcher/tests/check.js, ui.js, playtime.js | 647, 126, 41 | grep hits only |
| launcher/src/manager.js | 1055 | grep hits only (:100, :667-678) |
| launcher/feed.json | 600 | parsed by script: keys, first item, counts |

Outline only (function list / header): menu_friends.gd 439, player_card.gd 628, menu_card_editor.gd 398,
squad_lineup.gd 493, invite_toast.gd 147, wallet_badge.gd 55, krad_garage_ui.gd 239, krad_preview.gd 135,
pause_menu.gd 891, game_over.gd 256, menu_motion.gd 256, gravelight/weapons/weapon_kit.gd 595,
gravelight/world/armorers_bench.gd 322, gravelight/player/muster.gd 401. `gravelight/ui/` holds 87 scripts,
28,573 lines in total.

## 2. What exists today (precise: classes, functions, signals, data keys with example values, profile keys, tests)

### 2.1 The page framework (all pages are built in code; no page .tscn layouts)

| Piece | Where | What it gives |
|---|---|---|
| `MenuScreen` (base page) | gravelight/ui/menu_screen.gd | `signal closed` :11; overrides `build()` :206, `build_side()` :212, `build_header()` :217, `page_key()` :187; `close()` :221; `rebuild(keep_focus, animate)` :251-298 keeps focus and scroll; `open_over(page)` :337-343, `has_page_over()` :347; title label is drawn as given (`MenuKit.label(_title, 46, ...)` :69); footer + key hints :128-139 |
| Controller support in the base | menu_screen.gd | right-stick scroll :166-182; `scroll.follow_focus = true` :106; `_settle_scroll` :152; `MenuMotion.stagger` :147 |
| `MenuKit` (widgets + theme) | gravelight/ui/menu_kit.gd | colours :14-20, :732-734; data `cfg()` :42, `size(key)` :66, `px(n)` :75, `gap(step)` :738, `menu(key, default)` :747; builders `button` :389, `panel` :405, `bar(value, width, color)` :428, `row` :451, `slider` :489, `switch_row` :540, `section` :597, `help` :617, `options` :627, `heading` :785, `primary` :800, `tile` :836, `row_button` :878, `mark_chosen` :902, `chip` :914, `card` :933, `plate` :943, `notice(text, kind, next)` :953, `empty_state` :981, `wire_row` :1004 |
| Key hints | menu_kit.gd | `HINT_KEYS` :1024 (accept ENTER/A, back ESC/B, tab "Q / E"/"LB / RB", scroll WHEEL/"R STICK", move ARROWS/D-PAD), `key_hints` :1041, `class KeyHints` :1047, `using_pad()` :1101. Text key caps only; no glyph images |
| On-screen keyboard | menu_kit.gd | `pad_keys(field, chars, per_row)` :660, `wants_pad_keys` :695 (needed for naming loadouts and guns on a pad) |
| Slots kept for later | menu_kit.gd | `slot_friends()` :1116, `slot_store()` :1121 |
| `MenuMotion` | gravelight/ui/menu_motion.gd | `SCREEN_S 0.2` :20, `reduced()` :35, `slide_in` :82, `stagger` :122, `feedback` :170, `pulse` :250 |
| `MenuModelView` (3D preview) | gravelight/ui/menu_model_view.gd | own World3D, MSAA 2X, `UPDATE_WHEN_VISIBLE`, no shadows or glow :54-63; `show_weapon(weapon_id, finish, pick, cosmetics)` :149-175; `show_character` :180; `show_node(n, key, view_mode)` :202; `make_interactive()` :291 (mouse drag, yaw only); `nudge(rad)` :298 |
| `GLIcons` | gravelight/ui/gl_icons.gd | `texture(id, px, accent)` :147, `badge` :214; 52 icons in data/gravelight/icons.json (tonic 15, buyable 9, place 8, people 5, vehicle 4, mark 8, badge 3); none for attachments, consumables or loadout slots |
| UI numbers | data/gravelight/ui.json | `scale.steps` :19, `space` :65-68, `menu` block :69-74 (`main_link 34`, `main_link_first 54`, `row_h 92`, `tile_h 116`, `strip_w 420`), `hud.toast_width 420` :95 |

### 2.2 The main menu and its pages

| Thing | Where | Facts |
|---|---|---|
| Main menu | gravelight/ui/main_menu.gd | `extends Control`, no class_name. Columns from `column_rows(which)` :351-391; one plain line per link in `LINK_HINTS` :47-75; `open_screen(script) -> MenuScreen` :509-513 |
| Main column today | main_menu.gd:385-391 | Play, Friends, Loadout, Customize, Store, Collection, Extras, Settings, Quit (Quit not on web :389). Comment "nine rows fit above the key hints" :416 |
| Sub-columns | main_menu.gd:353-383 | "play" (Solo, Co-op, Campaign, Back), "extras" (Cutscenes, Characters, Stats, Challenges, Credits, Shooting Range, Back), "quit", "One Front", three lesson columns |
| Top strip | main_menu.gd:241-276 | small Player Card, rank + gold `RankBar`, `WalletBadge`, `FriendsStrip` |
| Loadout page | gravelight/ui/menu_muster.gd | `MenuMuster`, title "Loadout", per survivor (dutch/peg/deacon/wren). One sidearm + starting perks ("habits") only. Side panel: `MenuModelView.new(Vector2i(636, 300))` :19, :96; four stat bars (Damage/Magazine/Fire rate/Reload) :21, :108-124, tweened 0.18 s :372-375; M1911 finish and attachment steps :195-228; Classic Rules note :136-137; "Next unlocks" from `Muster.upcoming` :46-75 |
| Stats page | gravelight/ui/menu_stats.gd | `MenuStats`, title "Stats". Flat lists: rank/prestige/XP :24-28, `_build_u22()` :86-140 (Veteran Level, tokens, Deployment, medals, map mastery), Career grid of the 10 `STAT_NAMES` :7-9, best round for map00 and map01 only :48-51, `ProfileSave.favorite_weapon()` :52, per-weapon level/kills/camo grid :66-71 |
| Challenges | gravelight/ui/menu_challenges.gd | tabs Daily/Weekly/Squad/Career/Sealed/Rewards :11; tab bar with Q/E + LB/RB :89-106; `static var last_tab` :15 |
| Store | gravelight/ui/menu_store.gd | Coupons only, "no way to pay" :8-10; `_init(open_item)` :58-71 opens on an item; shelf tabs :142-157; preview side panel with "< Turn"/"Turn >" :164-204 |
| Friends | gravelight/ui/menu_friends.gd | tabs friends/requests/recent/add :17 (body nv) |
| Customize | gravelight/ui/menu_customize.gd | `SECTIONS` :10-19, `PAGES` :23-24 -> Player Card editor, Squad editor, Cosmetics |
| Cosmetics | gravelight/ui/menu_cosmetics.gd | nearest analogue of a gunsmith page: pickers left, turnable model right :170-183, weapon picker :140, draft until Save :54, :518-532, locked cell shows its rule + "See it in the Store" :240-293 |
| Settings | gravelight/ui/menu_settings.gd | tabs :8; Classic Rules switch :142; Profile tab export/import with confirm :600-653, refused during a match :673-677 |
| Solo / Campaign | gravelight/ui/menu_character.gd | character step, then `WorldMap`; "Loadout: ..." button :266-283; bots :299-342 |
| Lobby | gravelight/ui/menu_lobby.gd | `open_mode(args)` :57, `consume_open_request()` :63, `auto_mode` :70; host settings incl. Classic Rules :837; `_open_muster(c)` :1070 |

### 2.3 Gun-on-a-bench pieces that already exist

| Piece | Where | Facts |
|---|---|---|
| In-match bench UI | gravelight/ui/armorers_bench_ui.gd | `ArmorersBenchUI extends CanvasLayer` (layer 25). SubViewport 600x430 with bench, vise, cradle, orbiting camera :161-219; `_rebuild_gun` :222-263; slots from `WeaponKit.slot_order(w)`; rows from `ArmorersBench.options_for(player)`; six bars `BARS` :11-12 (damage, range, recoil, ads, mobility, capacity) from `WeaponKit.stats(w)` vs `WeaponKit.stats(w, slot, option)` :386-396; inner `class StatBar` :483-499 draws the green/red delta; Q/E, LB/RB switch slots, pad X buys :457-479 |
| Kit rules | gravelight/weapons/weapon_kit.gd (outline) | `slot_order` :193, `options` :217, `option_def` :223, `compile(of, kit, upgraded)` :304, `encode` :431, `decode` :441, `signature` :507, `describe` :517, `stats(w, slot, option)` :531 |
| Bench world object | gravelight/world/armorers_bench.gd (outline) | `buy(player, slot, option)` :183, `options_for` :222, `options_for_gun` :227 |
| Second turntable | gravelight/ui/krad_preview.gd | `show_fitted(source, levels)`, drag in `_gui_input` (outline only) |

No sight or ADS preview exists in any menu (nv for tools: `ads_check` is another reader's area).

### 2.4 Announcements and the end of a match

| Piece | Where | Facts |
|---|---|---|
| Rank-up banner | gravelight/ui/rank_up_banner.gd:22-32 | `RankUpBanner.show_on(root, title, line)`; one at a time, a second call replaces the text. Only caller `ProfileSave._banner` (profile_save.gd:2158-2161) from `_check_live_rank` :2130-2155: in a match only |
| Unlock lines | profile_save.gd:718, :730-735 | unlock names are appended as strings to `cur_match["unlocks"]`; `cosmetic_snapshot()` :1975-1977 is diffed by `finish_match` |
| After-Action Report | gravelight/ui/after_action.gd | `AfterAction extends CanvasLayer`, created only at gravelight/maps/map_root.gd:610. Five stat rows per player :29-30; `trim_summary` :116-197 clamps every peer's summary; `player_row` :220; `awards` :249; XP bar fill :283-318; unlock lines capped at `column_lines_max` 4 with "+N more" :546-565; Best moments strip :634; buttons :675. Header: "The screen trusts each peer's numbers" :10-12 |
| Invite toast | gravelight/ui/invite_toast.gd | CanvasLayer toast added once by the main menu (main_menu.gd:181); the only menu-side toast |
| Seen / new markers | - | none: grep for `unseen`, `new_unlock`, `announced`, `"seen"` in profile_save.gd, gravelight/progression, gravelight/ui found only cutscene and shader uses |
| Match history | - | no profile key. Commit 29f8bfb2c says `MatchMoments` writes a `match.json` per match and prunes to 20 (code nv) |

### 2.5 Dev entry points

| Entry | Where | Facts |
|---|---|---|
| Play.bat | Play.bat:9 | starts `res://gravelight/ui/main_menu.tscn -- --one-front`. Its "buttons" are the rows of the main menu's "One Front" column |
| One Front column | main_menu.gd:79, :159, :353-361 | `_shortcuts` true only off-web with `--one-front`; rows Play, Bell boss gallery, Joined map (Inn), Joined map (Kaltenbrunn), Tank test, Air travel test, Main menu, Quit; lesson columns from `FrontPractice.LESSONS` :362-367 |
| Dev launcher | ui/dev_launcher.gd (DevLauncher.bat) | const button tables (`U25_BUTTONS` :90-98, `U27_BUTTONS` :102-116) -> `_hinted` :276-281 -> `_press_u27(mode)` :357-360 sets `Engine.set_meta(&"u27_play", mode)` -> `_start_tool_scene` :642-646; "Muster" button opens the page in place :260; `_spawn_main_menu(args)` :510-514 |
| Tool scene pattern | gravelight/tools_src/play_u27.gd:1-50 | `MODES` dict, mode from Engine meta or `--mode=`, `--probe` switches to `user://_qa_play_u27_profile.json` |
| Quest step seams | gravelight/autoload/quest_manager.gd:1071-1099 | `debug_complete(qid, sid)`, `debug_skipto(qid, sid)` (completes every prerequisite), `debug_reset`; authority only. Used at ui/dev_launcher.gd:443 |
| Profile seams | profile_save.gd | `var path`; `HEADLESS_PATH`; `is_headless_run()` :553; `save_profile()` :557; `mark_practice()` :1446; `read_import(file)` :418-453; `import_profile(p)` :496-511; `new_profile()` :160-178. No command-line flag for a profile path exists |

### 2.6 The Electron launcher (launcher/, version 1.3.2, package.json:4)

| Piece | Where | Facts |
|---|---|---|
| Hours played | launcher/src/playtime.js:1-21 | reads only `playtime_seconds` from `gravelight_profile.json` next to the settings file; invalid -> 0. Header: "Only the saved match duration crosses IPC" |
| Wiring | launcher/main.js:27, :86-92, :204 | `PROFILE_FILE`; `fs.watchFile` every 4 s sends `playtimeChanged`; IPC `getPlaytime` |
| Shown | launcher/renderer/index.html:212-215; app.js:444-453 | footer line "Hours played 0 h 00 min"; refreshed at app.js:722, :729, :844, :849 |
| Written by the game | profile_save.gd:136-155 | `_advance_playtime` writes `profile["playtime_seconds"]` only while PLAYING, tracked, not practice, not the headless path |
| Feed | launcher/feed.json | keys `_comment, news, upcoming, links`; 31 news items; a trailer is a news item with `"type": "video"` and `video: {src: "repo:launcher/media/...", label, duration}` (README.md:77-84) |
| Game args | launcher/src/manager.js:667-678; README.md:48-49 | Settings "extra arguments": anything after `--` goes to the game after the scene |
| Limits | launcher/README.md:59-60, :124-125 | only feed.json changes without a rebuild; a changed launcher UI needs a new Setup exe (`npm run dist`) |

## 3. How it is wired (who calls what and when; host or client authority; test and headless seams)

| Flow | Path |
|---|---|
| A page opens | `main_menu.column_rows()` row -> `open_screen(Script)` main_menu.gd:509-513 -> `_show_screen` :534-548 hides the column and strip -> page `closed` -> `_on_closed` :555-564. A page opens another with `MenuScreen.open_over` menu_screen.gd:337-343 (Customize uses plain `add_child`) |
| A page from a launch flag | `--open=online` -> `MenuLobby.open_mode` menu_lobby.gd:57 -> `consume_open_request()` read in `main_menu._ready` :166. The only "open this page at start" precedent |
| Loadout to match | `MenuMuster` -> `Muster.save_loadout` (menu_muster.gd:231-251) -> profile; applied at spawn by `Muster` (gravelight/player/muster.gd, nv here; tests in test_muster.gd:215-303) |
| Bench purchase | `ArmorersBenchUI` BUY -> `ArmorersBench.buy(player, slot, option)` armorers_bench_ui.gd:443 -> armorers_bench.gd:183; `buy_for(pid, ...)` :166 is the net call (authority nv) |
| End of match | `map_root.gd:610` creates `AfterAction`; each peer's summary arrives over the net and is clamped by `trim_summary` (after_action.gd:116-197); the screen trusts the peer's own numbers :10-12 |
| Rank up | `ProfileSave._check_live_rank` -> `_banner` (needs `live_banner` and phase PLAYING) profile_save.gd:2130-2161 |
| Hours in the launcher | game `save_profile()` -> file replaced -> launcher `fs.watchFile` -> `getPlaytime` -> footer text |

Authority: every menu page is local and reads `ProfileSave.profile` directly. Nothing in the menus is host-checked;
Classic Rules is a local setting on Solo (menu_settings.gd:142) and a host setting in the lobby (menu_lobby.gd:837).

Test and headless seams:

| Seam | Where |
|---|---|
| Smokes set their own profile and settings | `ProfileSave.path = "user://_qa_...json"`, `GLSettings.path = ...` smoke_menus.gd:21-23, smoke_launcher.gd:28-30, smoke_front_shortcuts.gd:10-13 |
| Unit tests save and restore the profile | test_menu_rework.gd:17-39 |
| Headless runs cannot write the real save | `save_profile()` forces `HEADLESS_PATH` (profile_save.gd:553-557, T-389). A windowed Play.bat run is not headless and has no such guard |
| Menu input by action events | smoke_menus.gd:46-56 (`InputEventAction`); real pad events in smoke_menus_pad.gd:1-8 |
| Dev launcher tables are consts | so `smoke_launcher` checks labels and modes without a window (smoke_launcher.gd:163-178) |
| Launcher tests | `CZ_LAUNCHER_DATA` overrides the data folder (main.js:20); tests/playtime.js, tests/ui.js:66-74, tests/check.js:135-163 |

## 4. The work order against what exists (a table: clause | exists? | evidence path:line | what must be added)

| Clause | Exists? | Evidence | What must be added |
|---|---|---|---|
| A9 Play | yes | main_menu.gd:368-373 | nothing |
| A9 Loadouts (several, named, picked in the lobby: A1) | part | one loadout per survivor: menu_muster.gd:231-251; lobby link menu_lobby.gd:1070 | list of named loadouts, rename (pad: `MenuKit.pad_keys`), slot rows for weapon/perk/consumable/equipment, lobby picker, bot loadouts |
| A9 Gunsmith | no menu page | in-match only: armorers_bench_ui.gd | a `MenuScreen` page (section 5) |
| A9 Perks (upgrade tracks) | no | grep: no perk page in gravelight/ui | new page; `MenuKit.tile` + `GLIcons` tonic icons (15 exist) |
| A9 Consumables | no | - | new page + icons (none exist: icons.json) |
| A9 Vehicles | no | krad_garage_ui.gd is in-match (outline only) | new page; `MenuModelView.show_node` :202 can show a vehicle |
| A9 Challenges | yes, under Extras | main_menu.gd:374-377; menu_challenges.gd | move to the main column |
| A9 Service Record | part, as "Stats" under Extras | menu_stats.gd | tabs, new sections (rows below), move to main column |
| A9 Friends, Store | yes | main_menu.gd:385-391 | nothing structural |
| A9 one front end, ten places | no | main column holds 9 rows, sized for nine: main_menu.gd:416, t397_menus.md:239 | regroup (section 7a) |
| A9 fast | part | Settings opens in 56-66 ms (t397_menus.md:212); motion 0.2 s (menu_motion.gd:20) | build long lists lazily (50 matches, every weapon) |
| A9 good with a controller | part | base support (2.1); never tried on a real pad (t397_menus.md:356, claude_phase_a.md:91) | every new page in `smoke_menus_pad`; stick-turn for the gun |
| A9 existing UI style | yes | UI_KIT.md, t397_menus.md | use `MenuKit` only |
| A9 every unlock announced once | no | in-match banner + end-of-match lines only (2.4) | profile-backed queue + menu toast |
| A9 easy to find afterwards | no | no seen markers (2.4) | "NEW" chip per item, cleared on focus; count on the menu link |
| A2 gun on a bench that rotates | part | bench scene armorers_bench_ui.gd:161-219; drag-turn menu_model_view.gd:291 | menu version; pitch/zoom; right-stick turn |
| A2 slots | part | `WeaponKit.slot_order` weapon_kit.gd:193 | locked-by-weapon-level state per option (lock rule text as menu_cosmetics.gd:240-289) |
| A2 stat bars that move | yes in-match | `StatBar` armorers_bench_ui.gd:483-499; tween precedent menu_muster.gd:372-375 | move `StatBar` to a shared file and reuse |
| A2 preview of the sights | no | - | new (section 7c) |
| A2 mouse and controller | part | Q/E, LB/RB, X in the bench :457-479 | same keys on the menu page, shown through `MenuKit.key_hints` |
| A5 profile screen: service record | part | menu_stats.gd | per-map, per-character, per-mode, per-enemy, vehicle, accuracy sections |
| A5 favourite weapon | yes | menu_stats.gd:52 | show the model (`MenuModelView.show_weapon`) |
| A5 best runs | part | map00 and map01 only: menu_stats.gd:48-51 | every map, solo and squad |
| A5 calling card from custom cards | part | `PlayerCard` + `PlayerCardView` exist (player_card.gd); not on the Stats page | add the LARGE card at the top of the page |
| A5 match history, last 50, full report each | no | - | history list + a report page; `AfterAction` is a CanvasLayer bound to live `Net`/`GameState`, so a stored report needs a `MenuScreen` reader fed by the same summary dictionary shape (after_action.gd:116-197) |
| A5 richer end-of-match | part | five rows after_action.gd:29-30 | more rows, weapon and vehicle lines, records broken, every unlock |
| A5 leaderboards per map | no | - | tab in the Service Record; friends/global, solo/squad |
| A5 launcher: hours | yes | launcher/src/playtime.js; index.html:212-215 | nothing |
| A5 launcher: short summary | no | only `playtime_seconds` crosses IPC (playtime.js:1-3) | extend `load()` to return a small fixed object; footer or Home card; new launcher build |
| A5 stats recorded by host/server | no (UI side) | after_action.gd:10-12 | the end screen must show host-recorded numbers, not each peer's own summary |
| A6 compare with a friend | no | menu_friends.gd tabs :17 | a two-column view in the Service Record, opened from a friend row |
| A6 appear offline, block, mute | nv | menu_friends.gd body not read | UI rows; Settings switch |
| 12 "Gunsmith" button | no | - | section 7f |
| 12 "Service record" button | no | - | section 7f |
| 12 "Max-level test profile" | no | no profile-swap code in main_menu.gd or dev_launcher.gd | generated profile at a `_qa_` path |
| 12 "New-player test profile" | no | `ProfileSave.new_profile()` profile_save.gd:160-178 | same |
| 12 "First map Easter egg - step select" | no | `QuestManager.debug_skipto` quest_manager.gd:1079; quest `map01_requiem` has 13 steps today (data/gravelight/quests/map01_requiem.json) | a step list read from the quest file |
| 10 web build performance | part | menu scene halves on web (UI_KIT.md:110-111); `MenuModelView` is cheap by design :54-63 | measure the gunsmith view on web |

## 5. Extension points (where new code and data should attach so nothing is rebuilt)

| Need | Attach here | Why |
|---|---|---|
| A new page | `class_name MenuX extends MenuScreen`; one row in `column_rows()` (main_menu.gd:351-391); one line in `LINK_HINTS` (:47-75) | `test_every_main_menu_link_has_a_plain_line` requires the hint (test_menu_rework.gd:89-103) |
| Tabs inside a page | copy `MenuChallenges` :11-15, :85-106 or `MenuSettings._refresh_tabs` :63-98 + `_unhandled_input` :707-724 | Q/E + LB/RB already documented in `HINT_KEYS` |
| Gunsmith page | new `MenuGunsmith`: list from `WeaponKit.slot_order/options/option_def`; bars from `WeaponKit.stats(w, slot, option)`; a detached `WeaponInstance` (`WeaponKit.from_build` weapon_kit.gd:463, nv) instead of a `Player` | `ArmorersBench.options_for` needs a player and Scrip prices (armorers_bench.gd:222-227); the menu needs level locks instead |
| Gun preview with a full kit | add `MenuModelView.show_kit(weapon_id, kit: Dictionary, finish)` beside `show_weapon` :149-175 | `show_weapon` only applies an M1911 pick/finish through `M1911Kit.apply_start` |
| Bench look | lift `_build_scene` (armorers_bench_ui.gd:161-219) into a shared builder, or `ArmorersBench.bench_art(g)` (armorers_bench.gd:74) under `MenuModelView.show_node` | one bench model in both places |
| Moving stat bars | move `ArmorersBenchUI.StatBar` (:483-499) to its own file; keep `BARS` (:11-12) as the one bar list | the Loadout page uses a different four-bar set (menu_muster.gd:21) |
| Pad rotate | in the page's `_process`, read the right stick and call `view.nudge()` (menu_model_view.gd:298) while the view has the focus; `MenuScreen` uses the right stick for scroll (menu_screen.gd:166-182), so gate one against the other |
| Named loadouts | extend `MenuMuster` (the survivor tabs stay); names typed with `MenuKit.pad_keys` (menu_kit.gd:660) | lobby already opens it (menu_lobby.gd:1070), Solo too (menu_character.gd:266-283) |
| Service Record | extend `MenuStats` into tabs (Record, Weapons, Maps, Vehicles, History, Leaderboards); card from `PlayerCard.texture`/`PlayerCardView` | page, smokes and tests already exist for it |
| Match report reader | a `MenuScreen` that draws one stored summary; reuse the pure statics `AfterAction.trim_summary`, `player_row`, `awards` (after_action.gd:116-249) | they are static and already unit-tested (test_after_action.gd) |
| End-of-match rows | `AfterAction.STAT_ROWS` :29-30, `player_row` :220, caps in data/gravelight/after_action.json | data-driven caps already exist (`column_lines_max`, `list_max`) |
| Unlock queue | where unlocks are already named: `ProfileSave._grant_unlock` :730-735 and the `cur_match["unlocks"]` appends (:601, :707, :718) | one choke point for "announce once" |
| Menu toast | model on `InviteToast` (CanvasLayer, added once in `main_menu._ready` :181); sizes `hud.toast_width`, `hud_toast` in ui.json:41, :95 | `test_layout_again_adds_no_toast` guards double-adding (test_menu_scene.gd:174) |
| "NEW" marks | `MenuKit.chip` :914 on a row; count on the main link | - |
| Deep links | Store precedent `MenuStore.new("<item>")` (menu_store.gd:58-71) -> give `MenuGunsmith._init(weapon_id := "")` the same shape, so an unlock toast can open the right page |
| Open a page from a flag | `--open=online` path (menu_lobby.gd:57-63, main_menu.gd:166) | Play.bat buttons and the trailer capture can use `--open=gunsmith` |
| Dev buttons | a new const table `U40_BUTTONS` + `_add_u40_buttons` in ui/dev_launcher.gd, mirrored on `U27_BUTTONS` :102-116, :351-360; tool scene `gravelight/tools_src/play_u40.tscn` on the `play_u27.gd` pattern | `smoke_launcher` can check the table |
| Icons | `tools/gen_icons_u37.py` + `.import` + an icons.json entry (docs/u37/icons.md:63-69) | attachments, consumables, loadout slots have none |
| Sizes | new keys in ui.json `menu` block, read with `MenuKit.menu(key, default)` | `test_ui_table_has_every_key` (test_ui_theme.gd:16) pins the table |
| Launcher summary | `launcher/src/playtime.js` `load()` + `tests/playtime.js`; `index.html:212-215`; `preload.js:6` already lists `getPlaytime` | one IPC call, one test file |
| Launcher trailer | a `"type": "video"` item in launcher/feed.json + file in launcher/media/ (README.md:77-84) | checked by tests/check.js:135-163, :550-557 |

## 6. Hazards (UPDATE 39 files, the egg guard, the real profile, performance, the web build, net authority, anything fragile)

| # | Hazard | Evidence | Consequence |
|---|---|---|---|
| 1 | UPDATE 39 files in this area | commit b23a91f92 changed Play.bat, gravelight/ui/main_menu.gd (+47), menu_character.gd (+17), added front_practice.gd and smoke_front_shortcuts.gd | the section 12 buttons, if added to the "One Front" column, edit UPDATE 39 lines. `smoke_front_shortcuts` presses `menu._links.get_child(i + 2)` by index (:40-42): a row inserted above index 2 breaks it; the column has 8 rows today (main_menu.gd:353-361), so one more still fits the nine-row limit. Do not edit front_practice.gd or `FrontPractice.LESSONS` |
| 2 | Is UPDATE 39 merged? | HEAD `cfb03e510` is an ancestor of local `master` `f2ad7d82f` ("Merge One Front and Ethan's Crossroads playtest fixes into master"), which is 7 commits ahead; `git diff --stat HEAD master` over gravelight/ui, ui, launcher, Play.bat, DevLauncher.bat, ui.json is empty | the lead must settle the branch base (section 9) |
| 3 | Tests forbid the words "Service Record" on a page | `OLD_WORDS` includes "Service Record", "Muster", "Dossier", "Citation", "Commendation" (test_menu_rework.gd:7-8); checked on page labels :61-76 and on link names :89-103 | a page titled or labelled "Service Record" fails the unit suite until the list is changed on purpose. "Service record" (small r) and "SERVICE RECORD" do not match the case-sensitive check |
| 4 | Pinned menu lists | main/play/extras labels in test_menu_scene.gd:152-154; titles in test_menu_rework.gd:79-86 ("Loadout", "Stats"); `smoke_menus` and `smoke_menus_pad` each expect exactly 10 screens (smoke_menus.gd:195, smoke_menus_pad.gd:340) and reach links with at most 10 ui_down presses (smoke_menus.gd:65-70) | regrouping the menu means updating all five in the same commit |
| 5 | The real profile | windowed runs are not covered by the headless guard (profile_save.gd:553-557). `ProfileSave.path` is a plain var | a "test profile" button must set `ProfileSave.path` to a `user://_qa_*.json` file before the first save and never call `import_profile` (that overwrites the file at `path`, :496-511). It must also be kept out of cloud sync, leaderboards and `Net.send_identity()` |
| 6 | Launcher reads the real profile only | playtime.js:7-9 | hours and summary never reflect a test profile (good); a summary read must stay tolerant of old profiles (tests/playtime.js cases) |
| 7 | Launcher changes ship separately | README.md:59-60, :124-125 | "launcher shows a short summary" needs a new launcher build and exe from the owner's PC; older launchers will not show it |
| 8 | Egg step select | `debug_complete` needs `Net.is_authority()` (quest_manager.gd:1072); the egg guard's expected data is another reader's area (nv) | the button must run as a solo host on a `_qa_` profile so skipped steps never count as egg progress, medals or best times; it reads step ids from the quest file so Part B's new steps appear without code changes |
| 9 | Net authority at the end screen | after_action.gd:10-12 | A5 wants host-recorded stats; the richer screen must change the source of its numbers, not only add rows |
| 10 | Unlock list is capped at the end screen | `column_lines_max` 4 (after_action.json), after_action.gd:546-565 | with attachments per weapon level, most unlocks would fall under "+N more": the queue and the "NEW" marks carry the rest |
| 11 | Banner has no queue | rank_up_banner.gd:22-32 | several unlocks at once overwrite each other |
| 12 | Performance, min-spec and web | bench viewport uses MSAA 4X, glow, a shadowed spot, `UPDATE_ALWAYS` (armorers_bench_ui.gd:161-219); `MenuModelView` uses 2X, no shadows, `UPDATE_WHEN_VISIBLE` (:54-63); menu budget 1200 draw calls, 4 shadowed lights, halved on web (UI_KIT.md:110-111) | build the menu gunsmith on `MenuModelView`, not on the in-match viewport. Rebuilding the gun on every focus move costs a model build each time: debounce |
| 13 | Page build cost | Settings opens in 56-66 ms (t397_menus.md:212); `rebuild()` frees and rebuilds all content (menu_screen.gd:251-298) | 50 history rows or every weapon x attachment in one `build()` will hitch; page or virtualise |
| 14 | Text sizes snap | `MenuKit.px` snaps to `scale.steps` (menu_kit.gd:75; ui.json:19) | odd sizes silently change |
| 15 | Focus colour is shared with in-match panels | t397_menus.md:185-187 | a theme tweak for the new pages changes the pause menu and the bench too |
| 16 | Never tried on a real pad | t397_menus.md:356; claude_phase_a.md:91 | "good with a controller" can only be shown by `smoke_menus_pad` events; say so in the report |
| 17 | Name on screen | CLAUDE.md memory: players see CLAUDE ZOMBIES, never Gravelight | Settings still prints "gravelight_profile.json" (menu_settings.gd:614); do not add more |
| 18 | perk_layout.json, the vehicles' flight code, the bell egg, the joined map | none read or needed for the menus | Perks and Vehicles pages must read perk and vehicle data without writing those files |

## 7. "You decide" inputs (each open design call in your area: the options and your recommendation with one reason)

| # | Call | Options | Recommendation and one reason |
|---|---|---|---|
| a | How ten places fit a nine-row column | (1) an "Armory" sub-column holding Loadouts, Gunsmith, Perks, Consumables, Vehicles; main = Play, Armory, Challenges, Service Record, Friends, Store, Extras, Settings, Quit. (2) one tabbed hub page. (3) more rows, smaller type | (1): sub-columns already exist (main_menu.gd:353-383) and each page keeps its own side panel. Customize and Collection move under Extras |
| b | The words "Service Record" | keep "Stats"; or rename and edit `OLD_WORDS` | rename to "Service Record" and remove that one entry from `OLD_WORDS`: the order names the page and the Play.bat button |
| c | Sight preview | (1) a second small SubViewport with a camera at the gun's aim point; (2) a baked picture per sight | (1): one code path covers every sight and every later attachment; show it only while the Optic slot is open |
| d | Gunsmith build | (1) new `MenuScreen` on `WeaponKit` + shared `StatBar` + `MenuModelView.show_kit`; (2) open the in-match `ArmorersBenchUI` from the menu | (1): the in-match UI needs a `Player`, Scrip and closes on damage (armorers_bench_ui.gd) |
| e | Unlock announcement | (1) profile list `unseen` filled at `_grant_unlock`, drained by a menu toast queue, plus "NEW" chips; (2) end-of-match lines only | (1): it survives a quit and makes "easy to find afterwards" a data question |
| f | Where the five buttons live | (1) rows in the UPDATE 39 "One Front" column; (2) a new "Service Record tests" row in that column leading to a U40-owned sub-column; (3) dev launcher only | (2): one new row placed after "Air travel test" (index 6); `smoke_front_shortcuts` reads only indexes 2 and 3 and the column then holds nine rows. It is still one edit inside UPDATE 39's lines of main_menu.gd, so land it last (hazard 1). Mirror the table in ui/dev_launcher.gd |
| g | Test profiles | (1) checked-in JSON fixtures; (2) generated in code from the unlock tables at press time | (2): a fixture goes stale at the next save-version bump (`CURRENT_VERSION = 6` today) |
| h | Match history page | (1) tab in the Service Record with a report page via `open_over`; (2) its own main-menu link | (1): keeps the main column at nine rows |
| i | Launcher summary | hours + level + matches + best round; or a full card | the four numbers in the footer line: only whitelisted numeric keys cross IPC, as playtime.js does today |
| j | Controller glyphs | keep text key caps; or draw glyph icons | keep text caps: one source (`HINT_KEYS`) and the existing style |
| k | Richer end screen | extend `AfterAction`; or a new screen | extend: its trimming, awards and fill are unit-tested (test_after_action.gd, 11 tests) |

## 8. Tests and smokes (what covers this area now; what new ones the order needs here)

Covering this area now:

| Test / smoke | Lines | Covers |
|---|---|---|
| gravelight/tests/unit/test_menu_scene.gd | 185 | pinned column labels :148-169; one toast :174 |
| gravelight/tests/unit/test_menu_rework.gd | 506 | old words :61-76; titles :79-86; hint per link :89-103; every page fits the screen :168-197; Loadout view and focus :201-349; motion :367-401 |
| gravelight/tests/unit/test_u30_menus.gd | 493 | 14 tests: scales, one focus look, key hints, row wiring, co-op pages fit, D-pad reaches every control :433 |
| test_ui_theme.gd 156, test_ui_polish_t218.gd 100, test_u30_review_fixes.gd 728, test_gl_icons.gd 94 | - | ui.json keys, fonts, theme, icons (bodies nv) |
| test_after_action.gd | 149 | trim, awards, fill plan, late summary (11 tests) |
| test_muster.gd 309, test_weapon_kit.gd 384 | - | loadout rules; kit rules (bodies nv) |
| smoke_menus.gd | 207 | 10 screens by action events, Solo war map walk |
| smoke_menus_pad.gd | 365 | the same by real pad events, right-stick scroll, on-screen keys |
| smoke_front_shortcuts.gd | 99 | Play.bat's column and every rehearsal; `ProfileSave.practice` holds :72, :95 |
| smoke_launcher.gd | 202 | dev launcher tables and targets |
| Also present, not read | - | smoke_muster, smoke_store, smoke_friends, smoke_lobby, smoke_customize, smoke_card, smoke_after_launch; test_u30_store, test_u30_friends, test_player_card, test_challenge_board |
| launcher/tests | - | check.js (feed, images, video rules), playtime.js, ui.js (footer text at three sizes) |

New ones the order needs here:

| New | What it proves |
|---|---|
| unit `test_u40_menus.gd` | the regrouped columns; every new page builds, fits the screen, has a hint line; D-pad reaches every control on Gunsmith, Loadouts, Perks, Consumables, Vehicles, Service Record |
| unit `test_u40_gunsmith.gd` | a locked option cannot be fitted; bars equal `WeaponKit.stats`; the preview's kit signature equals the saved build; Classic Rules note shown |
| unit `test_u40_unlock_queue.gd` | an unlock is queued once, shown once, survives save and load, "NEW" clears on focus |
| unit `test_u40_history.gd` | 51 matches keep 50; a stored report draws without a live match |
| smoke `smoke_gunsmith` | open by pad events, change slot with RB, fit, save, reopen: the build is there (feeds the order's "fitting an attachment and seeing it in a match" smoke) |
| extend `smoke_menus`, `smoke_menus_pad` | new screen count and labels |
| extend `smoke_front_shortcuts` or a new `smoke_u40_buttons` | the five buttons exist; both test profiles load at a `_qa_` path and the real file's modified time is unchanged; step select lists every step of the quest file |
| extend `smoke_launcher` | `U40_BUTTONS` labels and modes |
| launcher `tests/playtime.js`, `tests/ui.js` | the summary object tolerates old, damaged and missing profiles; the footer fits at 1080x660 |
| WSL capture of each new page | T-397 found layout faults only in renders (t397_menus.md); one render at a time |

## 9. Open questions for the lead

1. Branch base: local `master` (`f2ad7d82f`) is 7 commits ahead of this checkout and its message says One Front
   was merged. Is UPDATE 39 counted as merged, so UPDATE 40 branches from `master` and the "One Front" column is
   free to edit, or do main_menu.gd and menu_character.gd stay off limits until the end?
2. May "Service Record" return as a player-facing name (it was removed on purpose in T-267, test_menu_rework.gd:7-8)?
3. Do Customize and Collection move under Extras to make room, or does the owner want them kept on the main column?
4. Is a launcher rebuild in scope for this update (the "short summary"), given only the owner's PC can ship it?
5. Which quest is "the first map's main Easter egg" for the step-select button: `map01_requiem` (13 steps today)?
   Not verified against Part B's reader.
6. The data shape of a stored match (who writes it, where, size limit) belongs to the stats reader; the history
   page and the report reader need its key list before they are built.
7. Should the Gunsmith be reachable in a lobby room (between matches of a party), or from the main menu only?
8. `MatchMoments` already keeps a per-match `match.json` for 20 matches (commit 29f8bfb2c, code not read): fold it
   into the 50-match history or keep the two apart?
