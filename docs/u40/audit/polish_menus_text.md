# Polish bar: menus and player-visible text (UPDATE 40, second-round audit)

Read-only audit of checkout `.wt/u40-00` at `cfb03e510`. Nothing was run (no Godot, no tests): every claim below is
from reading files. Paths are relative to the checkout root. "Not verified" marks what was not read.
The page framework, extension points and the work order table are in `docs/u40/audit/menus_ui.md`; names and
tone are in `docs/u40/audit/canon_tone.md`. This note adds only the bar and how to hold it.

## 1. Files read (path, lines)

| Path | Lines | Read |
|---|---|---|
| docs/work_orders/UPDATE_40.md | 196 | whole |
| docs/u40/audit/menus_ui.md, canon_tone.md, tests_tooling_perf.md | 315, 369, 259 | whole |
| docs/u40/audit/u39_playtest_overlap.md | 216 | menu rows only (grep) |
| docs/gravelight/UI_KIT.md | 123 | whole |
| docs/u30/t397_menus.md, docs/u21/t267_menu.md | 356, 259 | whole |
| docs/u30/t398_friends.md, t399_store.md | - | "Not done" sections only (:395-405, :175-194) |
| docs/u36/GRAVELIGHT_LEFTOVERS.md, docs/u37/ui_audit.md | 191, 77 | whole |
| docs/gravelight/MULTIPLAYER_PROGRESSION.md, CANON_GRAVELIGHT_NAMES.md | 386, 124 | 1-130, whole |
| gravelight/ui/menu_kit.gd, menu_screen.gd, menu_friends.gd, menu_stats.gd | 1152, 400, 439, 177 | whole |
| gravelight/ui/main_menu.gd | 585 | 36-128 |
| gravelight/ui/menu_store.gd, menu_challenges.gd, menu_settings.gd, menu_muster.gd, menu_card_editor.gd, menu_lobby.gd, menu_cosmetics.gd | 1128, 291, 756, 444, -, -, - | outline + the lines cited |
| gravelight/net/player_identity.gd, gravelight/autoload/net.gd, gravelight/autoload/settings.gd | - | :1-35 and :318-380; :1032-1034, :927, :991; :65, :104, :276, :876-888 |
| data/gravelight/ui.json; cosmetics/name_filter.json, friends.json | 143; - | whole; head and limits rows |
| gravelight/tests/unit/test_u30_menus.gd, test_menu_rework.gd, test_game_mode_name.gd | 493, 506, 51 | whole |
| gravelight/tests/unit/test_menu_scene.gd, test_ui_theme.gd, test_tips.gd, test_player_card.gd, test_paul.gd, test_u30_friends.gd, test_u28_hitches.gd | - | the tests cited |
| gravelight/tools_src/smoke_menus.gd, smoke_menus_pad.gd, shots_front_door.gd | 207, 365, 340 | whole |
| project.godot, export_presets.cfg, launcher/renderer/index.html, launcher/package.json | - | the lines cited |

Not read: `shots_menus.gd`, `shots_friends.gd`, `shots_store.gd`, `smoke_friends.gd`, `smoke_store.gd`,
`smoke_customize.gd`, the page bodies beyond the cited lines, `docs/AUDIO_MIX.md` (another reader's area).

## 2. The standard that exists today (rules, numbers, helpers, the best existing examples to match: precise, with path:line)

### 2.1 Layout numbers (all from data, never typed into a page)

- One canvas, 1920x1080, stretch `canvas_items` (`project.godot:51-53`); aspect defaults to "fill" = EXPAND
  (`gravelight/autoload/settings.gd:878-888`). So **1280x720 and 1920x1080 are the same canvas**; a narrower or
  wider window only makes the canvas larger than 1920x1080, never smaller. The shapes that differ are 16:10
  (canvas 1920x1200) and ultrawide (`MenuKit.keep_centred` `gravelight/ui/menu_kit.gd:99-111`, `frame_inset` :93).
- The second real axis is the **Small text** setting: `ui_text_floor` 0 / 15 / 18 (`settings.gd:104`), set on
  to 15 on a handheld's first launch (`settings.gd:68`, :197), applied by `MenuKit.size()` :66 and `px()` :75.
  A page laid out at floor 0 can overflow at 18.
- Type scale (`data/gravelight/ui.json:19`, `docs/gravelight/UI_KIT.md:24-28`): fine 13, caption 15, body 18,
  body_large 20, button 24, subheading 26, heading 30, title_small 38, title 46. "body is the smallest size for a
  sentence a player must read over the 3D scene" (`menu_kit.gd:713-727`; unit-tested body >= 18,
  `test_u30_menus.gd:187`). Free sizes snap to `scale.steps` (`px()` :75).
- Spacing: xs 4, s 8, m 12, l 16, xl 24, xxl 40 (`ui.json:67`, `MenuKit.gap()` :738). Menu block (`ui.json:71-73`,
  `MenuKit.menu()` :747): `page_margin` 56, `page_pad` 28, `primary_w` 280, `primary_h` 60, `tile_h` 116,
  `row_h` 92, `back_w` 128, `back_h` 40.
- Colour by job (`menu_kit.gd:14-20`, :732-734): BLOOD = focus, GOLD = chosen or earned, VIOLET = brand rule,
  BRASS = structure, READY green. One primary button per screen (`MenuKit.primary` :800).
- Motion: press to settled <= 0.25 s, input never blocked (`docs/u21/t267_menu.md:115-125`,
  `test_menu_rework.gd:367-375`, :401). Menu scene: <= 1200 draw calls, <= 4 shadowed lights (`UI_KIT.md:110-111`).

### 2.2 Helpers that are the standard (use these; do not hand-roll)

| Need | Helper | Where |
|---|---|---|
| A string that may be long (names, map names) | `MenuKit.one_line(label)`: clip + ellipsis + expand | menu_kit.gd:776-781 |
| Nothing to show | `MenuKit.empty_state(title, line)`: node "Empty", heading + what to do | menu_kit.gd:981-998 |
| Something failed | `MenuKit.notice(text, kind, next)`: what happened + the next step | menu_kit.gd:953 |
| A row of buttons a pad can walk | `MenuKit.wire_row(row)` | menu_kit.gd:1004 |
| Typing on a pad | `MenuKit.pad_keys(field, chars, per_row)` when `wants_pad_keys()` | menu_kit.gd:660, :695 |
| Key hints | `MenuScreen.hints` + `MenuKit.HINT_KEYS` (accept, back, tab, scroll, move) | menu_screen.gd:27, :137; menu_kit.gd:1024-1027 |
| First focus, focus kept on rebuild | `_focus_start`, `rebuild(keep_focus, animate)` | menu_screen.gd:191, :251-298 |
| Long page on a pad | a focusable foot spacer + right-stick scroll | menu_friends.gd:231-234; menu_screen.gd:166-182 |
| Tabs on a pad | Q/E and LB/RB in `_unhandled_input` | menu_challenges.gd:89-106; menu_settings.gd:707-724 |
| A name drawn into an image | `ImageText.fit(font, text, px, max_w)` cuts with "..." | gravelight/ui/image_text.gd:20-27 |
| Subtitle | one line with ellipsis (a wrapping one made pages taller than the screen) | menu_screen.gd:77-84 |

### 2.3 The best screens to match, and the ones not to copy

- **Match:** the Co-op pages in `gravelight/ui/menu_lobby.gd` (home tiles, Find a Game, the lobby room). They are
  the only pages that use every helper: `empty_state` (:418, the only call site in the game), `one_line` on every
  player-supplied string (:165, :473, :476, :623, :690, :701, :816), `notice` with a next step (:215-216),
  `wire_row` (:289, :345, :428, :435, :741, :832). They are also the only pages with fit and reach tests (3.1).
- **Match for wording:** `menu_friends.gd`: empty lines say what to do next (:276, :325); destructive actions
  ask first in the row itself (:261-265, :396-406).
- **Do not copy:** `menu_stats.gd` (the page A9 calls Service Record). It is one long column of labels at raw
  sizes 17 to 30 (:26-71), has no tabs, no `one_line`, no empty state (a new profile shows zeros and "-", :54),
  "%s  -  %s" rows that can run off the page (:59), and a four-column weapon grid of plain labels (:62-71).
  `t397_menus.md` item 13 records that Settings, Solo, Loadout, Customize, Collection, Stats and Challenges got the
  shared pieces only (`docs/u30/t397_menus.md:80-94`).
- Older idiom: text tick boxes "[x]" / "[ ]" (`menu_muster.gd:241`) and "> " as the chosen mark on tabs
  (`menu_friends.gd:190`, `menu_store.gd:161`). Newer: `MenuKit.mark_chosen` :902 and `chip` :914.

### 2.4 Spelling and naming rules in one table

| Topic | Rule today | Evidence | Outliers found |
|---|---|---|---|
| Spelling | British with Oxford -ize in UI and narrator text | "Customize" main_menu.gd:57; "Colour" menu_settings.gd:563; "Cancelled." :388; "Favourite survivor" menu_card_editor.gd:235; "centre on me" pause_map_view.gd:80 | "Favorite weapon" menu_stats.gd:53; "Frame armor" data/gravelight/motorcycle.json:36; verb "Practice a single duel" main_menu.gd:50 (UPDATE 39 row; British verb is "practise") |
| Spoken lines | follow the speaker: Dutch and Deacon American, Peg and Wren British | data/gravelight/vo/lines.json:1470, :2615 "Armor" (DEA, DUT) vs :6369, :18575 "Armoured" (PEG, WRN) | none; do not "fix" these |
| Lore documents | follow the writer; mixed today | intel.json:100 "full-color", :195 "Laborer's Letter"; totals labor 26 / labour 15, program 21 / programme 4, metres 88 / meters 10 | owner's call (section 7) |
| The game's name | "CLAUDE ZOMBIES" / "Claude Zombies" | core/game.gd:7-8; test_game_mode_name.gd:9-10 | see 2.5 |
| Plain word first | menu names are plain; the in-world name is a subtitle | docs/u21/t267_menu.md:15-48; DECISIONS.md:906 | A9 asks for "Service Record", which `OLD_WORDS` bans (test_menu_rework.gd:7-8; test_player_card.gd:81-86) |
| Page title and subtitle | every page has a one-sentence subtitle; every main link a `LINK_HINTS` line | test_menu_rework.gd:79-103; main_menu.gd:47-75 | - |
| Case | main links and chips are upper-cased by the kit (menu_kit.gd:304, :914); buttons sentence case ("Send request", "Try again") | menu_friends.gd:131, :380 | - |
| Capitalised terms | Player Card, Coupons, Scrip, Requisition Token, Veteran Level, Prestige, Co-op, Loadout | menu_lobby.gd:164; main_menu.gd:57-59; menu_stats.gd:90, :100 | "easter egg" menu_character.gd:258 vs "Easter eggs" menu_stats.gd:8 |
| Money | Scrip "ǂ1500" or "1500 Scrip"; Coupons never cost money | CANON_GRAVELIGHT_NAMES.md:36; main_menu.gd:59; test_u30_store.gd:167 | - |
| Counts | "%d / %d" with spaces; "×%d"; plural by code ("reward%s") | menu_stats.gd:57, :126, :113 | - |
| Separators | "   ·   " between facts on a line | menu_stats.gd:26, :90, :127 | "  -  " menu_stats.gd:59; " - " in UPDATE 39 link names main_menu.gd:51-52 |
| Nothing chosen | "None", "No title", "No charm", "-" for a missing value | menu_card_editor.gd:15, :144; menu_cosmetics.gd:211; menu_stats.gd:54 | "Empty" menu_card_editor.gd:202; "none yet" menu_cosmetics.gd:227 |
| Failure lines | what happened, then the next step, a full sentence ending "." | test_u30_menus.gd:459-478; menu_kit.gd:953 | - |
| Confirmations | the question in gold, then "Yes, <what happens>" and "No" | menu_stats.gd:31-34; menu_friends.gd:397-403 | - |
| Borrowed names | none from commercial games, no brands | test_tips.gd:5-6 (tips only); MULTIPLAYER_PROGRESSION.md:94-95 | docs/work_orders/UPDATE_40.md:72 itself says "Pack-a-Punch": never copy it into game text |
| Ids vs names | ids snake_case, display names in data | CANON_GRAVELIGHT_NAMES.md:9 | 17 grep hits of a fallback that prints the raw id when a name is missing, e.g. menu_store.gd:268, :369; menu_stats.gd:82, :161; menu_muster.gd:241 |

### 2.5 "Gravelight" a player can still see today (fresh grep, beyond docs/u36/GRAVELIGHT_LEFTOVERS.md)

- **The main menu masthead prints it.** `core/game.gd:5` `GAME_TITLE = "GRAVELIGHT"` (was "TERMS & CONDITIONS"
  until commit `ffbfc123d`, 2026-12-13) is drawn under the wordmark at `gravelight/ui/main_menu.gd:123` and put in the window title at
  :107 ("CLAUDE ZOMBIES — GRAVELIGHT"). `test_game_mode_name.gd:11-12` asserts this value, so the one name
  guard currently protects the leftover.
- `export_presets.cfg:50` file description "CLAUDE ZOMBIES — GRAVELIGHT"; `project.godot:8` `config/name`;
  Settings > Profile shows "gravelight_profile.json" (`gravelight/ui/menu_settings.gd:614`, :618).
- Launcher: title bar `launcher/renderer/index.html:23` "GRAVELIGHT", :251 "Gravelight will download the game",
  :257 "public Gravelight repository" (all from commit `d495811e44`, 2026-12-13).
- Kept on purpose as story names (T-140): "Gravelight One", "Operation Gravelight", the call sign in
  `objectives.json:902`, intel titles (`GRAVELIGHT_LEFTOVERS.md` 1d). These are an allow-list, not a licence for
  new text.

### 2.6 Placeholders a player can still see today

- "%s  (coming soon)" `gravelight/ui/menu_customize.gd:35`; "Weapons: coming soon" `menu_store.gd:233`;
  "%s  (place kept)" `menu_kit.gd:1140` (only with `show_slots`, a dev flag).
- No "TODO / TBD / lorem / FIXME" in quoted strings under `gravelight/ui`, `gravelight/progression`,
  `gravelight/net`, or in the name / desc / text fields of `data/gravelight/*.json` (one grep each, this audit).

## 3. How it is enforced today (tests, smokes, tools, checklists) and what is NOT enforced

### 3.1 Enforced

| Bar | Check | Covers |
|---|---|---|
| Fits the screen at two shapes, with 0 / 3 / 30 rows and the longest strings | `test_u30_menus.gd:343-411` using `_stage` :62-68, `_assert_fits` :130-143, `LONG_NAME` :13, `SIZES` :15 | **MenuLobby only** |
| Every control reachable by D-pad | `_reachable` :147-157, `_assert_all_reached` :160-169, test :433-454 | **MenuLobby only**; Loadout alone in test_menu_rework.gd:330-346 |
| "Empty" node only when there is nothing | test_u30_menus.gd:343-372 | Find a Game only |
| Page not taller or wider than the viewport | test_menu_rework.gd:168-189 | 8 older pages, default viewport, default profile |
| No old menu words | test_menu_rework.gd:61-76 (`_texts` :42-50) | 8 pages; Label.text, Button.text, Button.tooltip only |
| Subtitle and link hint exist | test_menu_rework.gd:79-103 | all pages listed there |
| Main column contents | test_menu_scene.gd:148-169 (pins the nine links, three columns) | must change with A9 |
| Kit numbers and theme | test_ui_theme.gd:16, :53, :98; test_u30_menus.gd:174-338 | the kit |
| Motion <= 0.25 s, never blocks | test_menu_rework.gd:367-401 | the kit |
| Names cleaned | test_u30_friends.gd:893; `PlayerIdentity` tests in test_player_card.gd (not read) | friends, cards |
| Pages open and survive input | smoke_menus.gd (10 screens, :195), smoke_menus_pad.gd (real pad events, :340) | not Friends, Store, Customize |
| Friends page builds every tab with 40 friends | test_u30_friends.gd:1558-1601 | Friends |
| Each page builds headless | shots_front_door.gd:19, :120-123 | Solo, Loadout, Customize, Collection, Stats, Challenges, Settings (:165-172) |

### 3.2 NOT enforced (each is a gap the ten screens would fall through)

1. **No fit test** for Loadout, Stats, Challenges, Store, Friends, Customize, Settings at 16:10, with long strings, or with Small text.
2. **No reach test** for any page but MenuLobby and Loadout. Store and Friends tab bars have no Q/E or LB/RB
   handler (grep of `KEY_Q|SHOULDER` hits only menu_challenges.gd and menu_settings.gd), and no page sets
   `hints`, so no page shows the "tab" or "scroll" hint (`grep "\.hints"`: only menu_screen.gd:27, :137).
3. **No empty-profile and max-profile render test** for any page.
4. **No open-time test.** The only numbers are a scratch probe: Co-op first page 25.4 / 29.7 ms, Settings
   56-66 ms, one headless step (`docs/u30/t397_menus.md:207-212`). `MenuModelView` has no `load_threaded` call
   (grep), so a model page pays its load in the opening frame (body not read: not verified).
5. **No scan for banned substrings** in built screens: `BANNED` covers tips only (test_tips.gd:17-19),
   `OLD_WORDS` covers 8 pages, placeholder checks cover three bosses' names (test_paul.gd:219,
   test_slender.gd:204, test_homage_cousins.gd:252). `_texts` misses RichTextLabel, LineEdit placeholder,
   OptionButton items and non-button tooltips.
6. **No "Gravelight" scan**; the one guard asserts the leftover (2.5). **No spelling check** of any kind.
7. **No raw-id check**: a missing `name` prints the id (2.4 last row).
8. Never tried: a real pad in a window, hover, 16:10 rendered, colour over the live scene
   (`t397_menus.md:140-153`, :300-310, :356; `t399_store.md:186`; `t398_friends.md:401`). Tool gaps
   (`run_smokes.sh` ignores RESULT lines, and so on) are in `docs/u40/audit/tests_tooling_perf.md`.

## 4. What UPDATE 40's new work must do to meet it from the first commit (a concrete checklist a builder can follow, per kind of deliverable)

### 4.1 Any new or reworked page (a `MenuScreen` subclass)

- [ ] `super._init("<plain title>")`, a one-sentence `subtitle`, a `LINK_HINTS` line (main_menu.gd is edited by
      UPDATE 39's session: hand the line to the lead).
- [ ] Sizes only through `MenuKit.text(role, ...)`, `size(key)`, `gap(step)`, `menu(key)`. No bare pixel numbers
      for type; no sentence under "body".
- [ ] Every string that comes from data or from a player goes through `MenuKit.one_line` (or `ImageText.fit` in
      a drawn card). Design against: 24-letter name, the longest weapon / perk / attachment / vehicle / medal /
      challenge name **computed from the data table in the test**, not typed in.
- [ ] Every list has an `MenuKit.empty_state(title, line)` whose line says how to get the first item; every
      failure uses `MenuKit.notice(text, "error", next)` with `next` a full sentence.
- [ ] One `MenuKit.primary` per screen; destructive actions confirm in place ("Yes, ..." / "No").
- [ ] Button rows pass through `MenuKit.wire_row`; tabs answer Q/E and LB/RB and the page sets
      `hints = [["accept","select"],["back","back"],["tab","section"]]` (add `["scroll","scroll"]` when long).
- [ ] A long page ends with a focusable foot spacer; `rebuild(true)` on every data change so focus stays; a
      list fed by a signal never rebuilds while a field or its pad keys has focus (menu_friends.gd:80-90).
- [ ] The page builds from a brand-new profile and from a maxed one without an error or a blank panel.
- [ ] Open cost: build only the open tab; other tabs on demand (`page_key()`); cap rows
      (`page_rows` 100, friends.json:15); model previews set after the first frame.
- [ ] Locked items say what unlocks them, in one line, in the same place on every screen. No raw id on
      screen: a missing display name is a test failure, not a fallback.

### 4.2 Any new player-visible string (data or code)

- [ ] British spelling, -ize; spoken lines by speaker (2.4). Full sentences end with a full stop; labels do not.
- [ ] Plain word first; in-world name as subtitle; check `canon_tone.md` 2.2 for the name already in use.
- [ ] None of: "Gravelight" (outside the allow-list), anything in `BANNED` (test_tips.gd:5-6), "Pack-a-Punch",
      `OLD_WORDS`, "coming soon", "TODO", "TBD", "placeholder", "lorem", a "%" or "{" left unfilled, a file name
      or `res://` / `user://` path, a snake_case id.
- [ ] Counts use the code plural; "0" states read as words where a sentence is shown ("No medals yet").
- [ ] A name appears with the same capitals everywhere (table 2.4).

### 4.3 Any player-typed string (the word filter list)

Existing fields and their state:

| String | Field | Limit | Cleaning today |
|---|---|---|---|
| Display name | menu_lobby.gd:296 | 24 | saved with `Net.clean_name` only (lobby_service.gd:258; net.gd:1032-1034: trim + 24, no filter); filtered when it reaches others: net.gd:927, :991, friends_rules.gd:228, friends_service.gd:791, friend_row.gd:51 |
| Squad tag | menu_card_editor.gd:225 | field 8, rule 4 (`TAG_MAX`, player_identity.gd:17) | `PlayerIdentity.clean_tag` :249, :70 |
| Friend code | menu_friends.gd:364-368 | code_len + 4 | own alphabet, no vowels (friends.json:2); not free text |
| Join code, LAN address | menu_lobby.gd `_line_edit` :969-980 | per field | not free text |
| Map-mark note | pause_map_view.gd:1192-1193 | 28 (data/maps/marks.json:34) | **no `is_filtered` call found** in pause_map_view.gd or core/map/map_marks.gd (grep; the send path was not read) |
| Profile import path | menu_settings.gd:615 | - | local only, never shown to others |

New in UPDATE 40, each needs the full treatment below:

| String | Clause | Seen by |
|---|---|---|
| Loadout name | UPDATE_40.md:62 | self; the squad if the lobby shows the pick |
| A weapon's own name | UPDATE_40.md:135 | self; friends if a card, feed or leaderboard shows it |
| Fallen-tag name | UPDATE_40.md:136 | friends, in their matches |
| Leaderboard row name | UPDATE_40.md:108 | everyone (global) |
| Display name on the service | UPDATE_40.md:118 | friends and global boards |

Treatment for every row: (1) cap the length in the field and again where it is read; (2) strip control
characters and anything not printable; (3) `PlayerIdentity.is_filtered` (player_identity.gd:355) on save **and**
on every string received from another player or the service, with a neutral fallback ("Player", "Loadout 2",
the weapon's own name); (4) `MenuKit.one_line` wherever it is shown; (5) `MenuKit.pad_keys` under the field for
a controller; (6) for strings stored on the service, the same cap and character rule in SQL (the client is
public). The filter file is `data/gravelight/cosmetics/name_filter.json` (not `data/gravelight/name_filter.json`).

### 4.4 Per-screen acceptance checklist (the ten places of A9, UPDATE_40.md:142-146)

Common to all ten: C1 fits 1920x1080, 1920x1200 and Small text 18; C2 no label wider than its box; C3 every
control reachable from the first focus; C4 Back / B closes and returns focus to the link that opened it; C5 new
profile renders; C6 max profile renders; C7 open time in budget; C8 banned-text scan clean; C9 hints honest; C10 no raw id.

| Screen | Today | First focus | Empty state (new profile) | Max state / longest strings | Screen-specific |
|---|---|---|---|---|---|
| Play | column in main_menu.gd (UPDATE 39 rows :49-55) | the mode last played | no saved lobby, offline: Co-op says so with a next step | 30 lobbies; longest map name | UPDATE 39's " - " link names and "Practice" verb are theirs to fix |
| Loadouts | one per survivor, menu_muster.gd | the active loadout | one default loadout, named; empty slots say what fits | max saved loadouts, each with a 24-char name | rename by pad keys; filter (4.3); delete asks first; the lobby picker shows the same names |
| Gunsmith | none (in-match bench only) | the first slot of the equipped gun | a level-1 gun: every slot visible, locked ones say the level needed | every slot filled; longest attachment name; a gun with a typed name | stat bars: number + bar, change shown as +/- and colour never alone; rotate with right stick without stealing scroll; model loads after the page |
| Perks | none | the first track | nothing upgraded: each track shows step 1 and its cost | all tracks maxed: says "Complete", no dead Upgrade button | names from the perks data, never typed twice; in-match name and menu name identical |
| Consumables | none | the first owned item, else the first slot | owns none: says where they come from | 99+ of an item: the count does not widen the tile | icons do not exist yet (menus_ui.md table) : text-only tile must still pass C2 |
| Vehicles | none (in-match garage only) | the first vehicle | none unlocked: silhouette + how to unlock | all owned, all upgrades | `key_hints` idiom as krad_garage_ui.gd:102 |
| Challenges | menu_challenges.gd (Q/E + LB/RB :89-106) | the open tab | "Nothing unlocked yet..." :198 is the pattern | every challenge done; 4-digit progress numbers | add the "tab" hint; announce-once state must not re-fire on open |
| Service Record | menu_stats.gd as "Stats" | the first tab | zeros read as a sentence, not a wall of 0 and "-" | 7-digit kills, Prestige max + Veteran Level, 40+ weapons, long medal lists | needs tabs; fix "Favorite" :53 and "  -  " :59; title vs `OLD_WORDS` (section 7) |
| Friends | menu_friends.gd | the open tab's first row | lines :276, :301, :309, :325 exist; move to `empty_state` | 100 rows (`page_rows`), 24-char names, every row with 4 buttons | add LB/RB + hint; block and mute confirm in place; names filtered on read |
| Store | menu_store.gd | the first item of the shelf | "Nothing on this shelf yet." :417 | every item owned: no Buy button left focusable; 6-digit wallet | add LB/RB + hint; "Weapons: coming soon" :233 goes or gets real text |

### 4.5 Unlock announcements as text (A9 "announced once, clearly, easy to find afterwards")

- [ ] One line: what, then where to find it ("New: Olive Drab camo. Loadout > Camos."). Names from data.
      The HUD toast is 420 wide at size 22 (`ui.json:95`, :41): the longest unlock name must fit or ellipsize.
- [ ] The "new" mark on the menu link, the tab and the item clears when seen, and a test proves it shows once.

## 5. How to verify it headless (commands, existing tools to extend, new checks worth adding as tests)

Commands (from the checkout root, after `. tools/env.sh`; the builder runs these, this audit did not):

```
G="$GODOT --headless --audio-driver Dummy --path ."
$G --script res://gravelight/tools_src/check_scripts.gd
$G -s addons/gut/gut_cmdln.gd -gconfig=res://.gutconfig.json -gselect=test_u40_screens   # also test_u30_menus, test_menu_rework
tools/run_smokes.sh .smoke_logs/u40 smoke_menus
$G res://gravelight/tools_src/shots_front_door.tscn -- --only=pages   # headless: builds each page, saves nothing
```

### 5.1 Write once, run on every screen: `gravelight/tests/unit/test_u40_screens.gd` (new file, UPDATE 40's own)

A table `PAGES = [[name, Callable that makes the page, tab ids], ...]` for the ten screens, and these loops. Lift
`_stage`, `_assert_fits` and the reach helpers (`test_u30_menus.gd:62-68`, :130-143, :147-169) into one shared script.

| # | Check | How | Fails when |
|---|---|---|---|
| S1 | Inside the parent | for every visible Control under `content`, `header`, `side`, `footer`: global rect inside its parent's global rect (+1 px); skip children of a ScrollContainer on the scroll axis | anything pokes out |
| S2 | No overflow | `_assert_fits` as written: unclipped Label and Button minimum width <= size + 1; content minimum width <= scroll width | a long name widens the page |
| S3 | Shapes | S1 + S2 at `Vector2i(1920,1080)`, `Vector2i(1920,1200)`, `Vector2i(2580,1080)`; then again with `MenuKit.text_floor = 18` (restore after). 1280x720 needs no own row: same canvas (2.1) | 16:10, ultrawide or Small text breaks |
| S4 | Reach | from the control that has focus after 3 frames, BFS over `find_valid_focus_neighbor`; every enabled `MenuKit.focusables(page)` reached; per tab | a control only a mouse can press |
| S5 | Back | send `ui_cancel`: the page closes; a page over it closes first (`has_page_over`) | a trap |
| S6 | Two profiles | build each page from `_empty_profile()` (`ProfileSave` defaults) and `_max_profile()` (every unlock, 9,999,999 stats, max saved loadouts, 100 friends, every name at its cap); no error, child count > 0, an "Empty" node exactly where the list is empty | blank or crashing state |
| S7 | Long strings | the max profile's names are 24 x "W"; data names are the longest in each table (computed) | ellipsis missing |
| S8 | Open time | `Time.get_ticks_usec()` around `add_child(page)` + 2 frames, median of 5, per page and per tab | over budget (section 7 for the number; suggested: 50 ms list page, 100 ms any page, headless) |
| S9 | Banned text | collect Label, Button, RichTextLabel (`get_parsed_text()`), LineEdit `placeholder_text`, OptionButton items, every `tooltip_text`; lower-case; none contains a `BANNED_ALL` entry; allow-list empty for these ten | a leftover or placeholder |
| S10 | No raw id | no collected text matches `\b[a-z0-9]+_[a-z0-9_]+\b`, "res://", "user://", ".json", "<null>", "Nil" | a name fallback fired |
| S11 | Hints honest | a page with a tab bar has "tab" in `hints` and answers `JOY_BUTTON_RIGHT_SHOULDER` | LB/RB dead |
| S12 | One primary | at most one `MenuKit.primary` button visible | two calls to action |

`BANNED_ALL` = test_tips.gd `BANNED` + "gravelight", "coming soon", "todo", "tbd", "fixme", "lorem", "placeholder",
"(place kept)", "pack a punch" + the `OLD_WORDS` the lead keeps banned.

### 5.2 Data-side text test: `gravelight/tests/unit/test_u40_text.gd` (new)

- Walk UPDATE 40's own JSON tables; for every `name`, `desc`, `text`, `title`, `hint`, `subtitle`, `line`
  value: `BANNED_ALL` scan; no American form from a short list (color, armor, favorite, center, gray, meters,
  canceled, harbor, honor, defense) unless the row is a spoken line with a `speaker` of dutch or deacon;
  sentences end with punctuation; no double space; no leading or trailing space; length under the field's cap.
- Every id that a screen can show has a non-empty display name (closes the raw-id fallbacks for new tables).
- Typed strings: table-driven test that each new setter rejects a filtered word, a control character, and a
  25th character, and that a received dirty value is replaced by the fallback.

### 5.3 Existing tools to extend (small edits, none in UPDATE 39's files)

- `smoke_menus.gd` / `smoke_menus_pad.gd` expect exactly 10 screens (:195, :340) and walk the old column; they
  change with A9's regroup. Add Friends and Store while there; have the pad smoke press RB on every tabbed page.
- `shots_front_door.gd` pages group (:165-172): add the new pages so the headless "still builds" pass and the
  WSL frames cover them; it already has `demo_profile()` :74-95 to grow into `_max_profile()`.
- A one-time repo check worth keeping as a test: the "Gravelight" scan of 2.5 with the T-140 allow-list.

## 6. Hazards and what needs a rendered run or the owner's eyes or ears

- **Headless proves geometry, not looks.** Rect and minimum-size checks pass on a page whose text is unreadable
  over the lit scene, whose focus colour vanishes, or whose ellipsis hides the one word that matters. Needs
  frames (WSL + Xvfb, one render at a time) and the owner's eyes: contrast over the 3D scene, hover, motion,
  720p sharpness, 16:10, ultrawide (`t397_menus.md:140-153`).
- **No one has used these menus with a pad in a hand.** Smokes send events; they do not feel stick repeat,
  focus jumps across a wide grid, or a model view eating the right stick. Owner or a windowed run.
- **Headless open time is not rendered open time.** S8 catches regressions only; model pages need one rendered timing.
- **`OLD_WORDS` and `test_main_menu_columns` will fail** the moment A9's names and column land
  (test_menu_rework.gd:7-8; test_menu_scene.gd:148-169). Change them in the same commit, on purpose.
- **`main_menu.gd` belongs to UPDATE 39's session** (49 changed lines; u39_playtest_overlap.md:148). The masthead
  "GRAVELIGHT", the " - " link names and the "Practice" verb are in that file.
- **`test_game_mode_name.gd:11-12` asserts the leftover.** Removing "GRAVELIGHT" from the masthead means
  changing that test too; the user data folder name must not move (`project.godot:10-13`).
- **Small text 15 / 18 changes every layout** and no page test sets it. Handhelds start at 15 (settings.gd:197).
- **The word filter is a short list plus leetspeak flattening** (player_identity.gd:355). It will miss things
  and will block innocent substrings; with younger players (UPDATE_40.md:118) the owner should read the list.
- **A name saved locally is not filtered** (lobby_service.gd:258); it is filtered when others receive it. Any
  new path that uploads the raw profile value (leaderboards, fallen tags) skips the filter unless it calls it.
  Map-mark notes look unfiltered (4.3) and reach the squad.
- **Spelling has no tool.** The short American-forms list (5.2) catches the common ones only.
- **The real profile.** The max-profile fixture must be built in memory; never read or write the owner's save.
- **Launcher text and three trailers** still say GRAVELIGHT (2.5; GRAVELIGHT_LEFTOVERS.md); trailers need a re-render.

## 7. Open questions for the lead

1. **"Service Record" as a page title.** A9 names it; T-267 banned it and two tests enforce the ban. Options:
   title "Service Record" and drop it from `OLD_WORDS`; or title "Stats" with "Service Record" as the subtitle.
   Recommendation: the owner's newest order wins; update both tests in the same commit.
2. **Is the masthead "GRAVELIGHT" (main_menu.gd:123, window title :107) wanted?** It was set on 2026-12-13
   when the project became standalone, after UPDATE 36 said no Gravelight in anything players see. Needs the
   owner's word; the file is UPDATE 39's.
3. **Spelling of the outliers:** fix "Favorite weapon" and "Frame armor" to British now? Leave the US-authored
   lore documents as they are? Recommendation: UI British, lore by writer, list the writer in the data.
4. **Open-time budget number.** No documented budget exists. Proposed: 50 ms for a list page, 100 ms for any
   page, headless median of 5, model previews excluded and loaded after the first frame.
5. **Squad tag field allows 8 characters, the rule is 4** (menu_card_editor.gd:224-228 vs `TAG_MAX`): set the
   field to 4? Its placeholder "e.g. DBIT" looks like a real handle: replace with a neutral example?
6. **May new text use the call sign "Gravelight" in-world**, or is the allow-list closed? Recommendation:
   closed for menus, open only inside found documents.
7. **Do weapon and loadout names leave the player's machine?** If friends or boards show them they need the
   filter on read and a SQL rule; if not, a local filter is enough.
8. **Map-mark notes:** add `PlayerIdentity.is_filtered` in UPDATE 40, or log it for later?
9. **"coming soon" in Customize and Store** (2.6): remove the rows, or do UPDATE 40's weapons fill them?
10. **Who fixes UPDATE 39's menu text** (" - " link names, "Practice" as a verb) while their files are off
    limits: a list handed over, or after their merge?
