# T-397: the menus' looking pass

Branch `u30-1-menus`, base `9516c7c4` (`u30-lead`). Worktree `.wt/parkour`.

The owner: "make the multiplayer menus and main menus look better, i feel like they can use some work".

## DECISIONS paragraph (for the lead to copy)

**T-397 (UPDATE 30): the menus' looking pass.** Every menu screen and state was rendered under WSL before any
change (`tools_src/shots_front_door.tscn`: the hub, the main column and its sub-columns, every Co-op page, Find a
Game with 0 / 3 / 30 lobbies, the room with 1 / 2 / 4 players and as a guest, the other pages; 1920x1080 and
1280x720; a `_qa_` profile, the mock lobby service, fake peers, a 24-letter name and the longest map name), judged,
and a list written worst first (`docs/u30/t397_menus.md`). The worst item was not a look: **the lobby room with the
map vote on was wider than the screen, and `MenuKit.keep_centred` then fed on the page's own size until the script
stack overflowed, every frame** (the 4-player frame could not be made at all). `keep_centred` now reads the screen,
and the vote's buttons wrap. The look, in one design instead of per page: `MenuKit` names a **spacing scale**
(`gap("xs".."xxl")`, ui.json `space`), the **type steps** (ui.json `scale`, already there) and the menus' layout
numbers (`menu(key)`, ui.json `menu`), and makes the pieces every page is now built from: `primary()` (the one
filled action of a screen), `quiet_button()`, `tile()`, `row_button()`, `chip()`, `card()`, `plate()`, `heading()`,
`notice()` (what went wrong **and what to do next**), `empty_state()`, `key_hints()` (the keys or pad buttons for
the device in hand, one place), `one_line()` (text that is cut with an ellipsis instead of pushing its row wider),
`wire_row()`. Calls worth keeping: (1) **one accent, by job.** The focus is the dried-blood plate everywhere (it was
gold outline + red wash + gold underline + gold text at once); gold now only means chosen or earned (the open tab,
your character, your vote, the join code, the rank bar); violet is the brand's rule; brass is structure. On the main
menu the rule is violet again and the tagline dim paper, so the focused link is the only red. (2) **The thing to
press now is pinned.** `MenuScreen` has a bottom line that never scrolls: `footer` (the room's Ready / Start, with
the sentence that says who the squad is waiting for) and the key hints. Before, Ready and Start were the last rows
of a list longer than the screen. (3) **Co-op's first page is four tiles**, the two a player with a friend takes
first on top (Host a Game, Join with a Code), each with a plain line; LAN and Change name are small print. (4)
**PLAY is the biggest link** and the main column has room for nine rows, because Friends and Store are coming.
(5) **Places kept, not built:** `MenuKit.slot_friends()` and `MenuKit.slot_store()` return an empty `Control` that
takes no room (main menu top right, the lobby's side panel); `MenuKit.show_slots` labels them in frames only. (6)
Nothing a button does changed: no lobby rule, no net call, no profile key, no link renamed except the room's
"Campaign · Crossroads Inn > Kaltenbrunn > Totenhafen", which is now "Start the campaign" with the chain as its
tooltip (a button that starts a match should say so, and the chain did not fit the pinned line). Cost: no new
shader and no new full-screen pass; headless, the longest step of an ordinary second is the same before and after
(about 0.8 ms); opening Co-op's first page is one step of about 27 ms where it was about 12 (four tiles and your
Player Card, once).

## How the frames were made

`gravelight/tools_src/shots_front_door.tscn` (new, beside `shots_menus.gd`): every menu screen and state from one
run, at 1920x1080 and 1280x720 (`--suffix=_720`), under WSL + Xvfb, with a `_qa_` profile (card, rank 18, three
recent squadmates), the mock lobby service (never the live one) and fake peers. States: the hub, the main column
and its three sub-columns, Co-op's name / home / home with an error / host / find a game with 0, 3 and 30 lobbies /
join / LAN / busy, the room with 1, 2 and 4 players and as a guest, the Play Again vote, and Solo, Loadout,
Customize, Collection, Stats, Challenges, Settings. The 4-player room and the 30-lobby list carry a 24-letter name
("Maximilian Wolfeschlegel") and the longest map name ("Fernflug — Act I: Werk Thalbach"). `--slots` shows the
places kept for Friends and the Store; `--only=hub,main,coop,room,pages` picks groups; `--safe` leaves out the
4-player room (needed only for the code before this pass).

```
sh tools/wsl_godot.sh --res=1920x1080 --path . res://gravelight/tools_src/shots_front_door.tscn -- --out=<dir>
```

Frames (main checkout, git-ignored): `morning/screenshots/u30/menus/before/` and `.../after/` (`*_720.png` are the
1280x720 set, `*_slots.png` the frames with the kept places labelled).

What exists:

- **Before:** 42 frames. At 1920x1080: the hub, the main column and its sub-columns, every Co-op page, the room
  with 1 and 2 players. At 1280x720: the same, plus the Play Again vote and the seven other pages.
- **After:** 27 frames at 1920x1080, 27 at 1280x720, and 19 with the kept places labelled (`*_slots.png`: the
  main column, the Co-op pages, the room).
- **Two gaps in the before set, both stated here and nowhere hidden.** (1) The room with 4 players and the room as
  a guest have no before frame: the old code could not draw them (item 1 of the list; the evidence was the log,
  38 "Stack overflow" errors in 5 s). (2) Play Again and the seven other pages have before frames at 1280x720
  only: the 1920x1080 run of them lost the shared render queue to the other workers twice and was dropped (the
  canvas is the same 1920x1080 at both sizes, so the layout is the same picture, smaller).

## The list, worst first (written before any fix; the last column was filled in afterwards)

A player who opened the game to play with a friend tonight, before: Terms & Conditions hub > CLAUDE ZOMBIES > PLAY
> CO-OP > (first time: type a name, OK) > a page of eight equal strips with a paragraph over them > Join by Code >
type > Join. Six screens, and on the Co-op page nothing said which of the eight strips to take. After: the same
six screens (the hub and the PLAY column are doors the lead did not ask me to remove), but the Co-op page is four
tiles with a line each and "Join with a Code" is top right; the code field is the only thing on its page, with
Join under it. The reading before the lobby went from a paragraph and eight labels to two tile titles.

| # | Where | What a player sees first / needs first / what was wrong | State |
|---|---|---|---|
| 1 | Lobby room | **A bug, not a look:** with the map vote on, the three vote buttons stood in one row that could not shrink; with the 720 px squad stage beside them the page was wider than the screen, and `MenuKit.keep_centred` then fed on its own size (margins > width > margins) until the script stack overflowed, every frame. The 4-player frame could not be made (38 "Stack overflow" errors in 5 s; the first try wrote a 9 GB log in two minutes). Any host who turned on Map vote with three long map names got this. | **fixed** (`keep_centred` reads the screen; the vote wraps; names and map names are cut with an ellipsis; a test builds the room with the longest strings at 16:9 and 16:10) |
| 2 | Lobby room | Needs first: who is here, who is ready, what do I press. Saw first: a gold sentence, then a full-width "Copy invite" strip. Start and Ready were the last rows of a list longer than the screen. Each squad row was one unaligned string with the name twice ("P1  Dutch   Dutch  (host) READY  (you)  M1911"). Nothing said why Start was grey. | **done**: a code strip (the code large, Copy invite beside it, the map, what the host set as chips); one card per seat (card, name, HOST / YOU, survivor and sidearm, READY / NOT READY, Kick); Ready / Start pinned under the list with "Waiting for Wren to be ready." beside it; the settings below, as rows |
| 3 | Lobby room | The squad stage was cropped: the panel is taller than the 720x430 it was drawn for and the vertical field of view was fixed, so P1 and P4 were cut by the panel's edges. The cards over the heads are 240 px wide on a 141 px pitch and overlapped; they also sat on the header's rule. | **done**: the camera keeps the stage's width in a tall panel; the cards stand in two rows at one height; the stage clips |
| 4 | Co-op home | Needs first: "host" or "join my friend". Saw: a paragraph, then eight strips of the same weight, each 1,760 px wide. The two paths a player with a friend takes were rows 2 and 4. | **done**: four tiles with a plain line each, Host a Game and Join with a Code on top; LAN and Change name as small print; your Player Card beside them |
| 5 | Co-op home, errors | "Couldn't reach the lobby service." was one small red line over the list and said nothing about what to do next. | **done**: a notice with the line and, under it, the next step (`MenuLobby.next_step`, a line for every failure the service and Net can give; tested) |
| 6 | Every page (`MenuScreen`) | A list at the top left of a full-screen dark panel; every button a strip as wide as the panel, so "OK", "Host", "Join" did not look like the thing to press; no key or pad hints on any page; Back a tall slab in the corner; switches at the panel's far edge, 1,400 px from their labels. | **done** for the shared parts: more padding, a compact Back, the bottom line with the key hints on every page, `primary()` for the one action. The lists of the other pages (Customize, Collection...) are still full-width strips: not done, see below |
| 7 | Focus and hover (theme) | Four signals at once on one button: a gold outline, a red wash, a gold underline growing from the left, gold text. Gold was also the open tab, the chosen value and the join code. | **done**: one dried-blood plate behind the button with a thin red edge; text stays paper; gold only for chosen / earned |
| 8 | Main menu | Seven links of one weight. Five reds at once (tagline, focus plate, the rule, RANK, the rank bar). The footer read "RANK 18 ▬ Sv Dutch". No place for Friends or the Store. | **done**: PLAY at 54 px, the rest at 34 (nine rows fit); the only red is the focus; your Player Card and rank top right on a dark plate, with the two kept places under it; key caps bottom left |
| 9 | Find a Game | Each lobby was the host's card and one dotted string; a full lobby only dimmer; "Played with you before" a prefix in the string; with no lobbies one grey sentence. With 30 lobbies the strings did not line up. | **done**: the list takes the whole width; each row is one button with columns (card, host over map, tags as chips, seats with JOIN / FULL); an empty list says so and offers Host a Game / Quick Match. Cost: 7 rows on screen where there were 9 |
| 10 | Name, Join, LAN, busy | The name field was 1,100 px wide; the join code was typed into an ordinary field in body size; "Connecting..." was a line at the top of an empty panel. | **done**: each page has a heading, its line, a field of sensible width (the code in large spaced capitals), one filled action with Back beside it; busy says what is happening and what happens next |
| 11 | Terms & Conditions hub | The drifting fine print ran behind the door titles and the footer at nearly their brightness; the footer's keys were a fixed string (keyboard and pad together). | **done**: a dark fall-off behind the title, the doors and the footer; the footer's keys follow the device |
| 12 | Play Again vote | Reads well. The three buttons mark the pick with "> " only. | not done (it gains the new focus look; nothing else) |
| 13 | Settings, Solo, Loadout, Customize, Collection, Stats, Challenges | Readable. | shared pieces only (focus, padding, Back, key hints). Their own layout is **not done**: Customize is still eight full-width strips with a line under each; Settings' rows have labels of different widths |

## Pairs

Ten pairs in `docs/captures/u30_menus/` (JPEG, 97 to 262 KB each; before on the left).

**Main menu.** PLAY is the biggest link; the focus is the only red; the tagline and the rule stepped back; your card and rank top right; key caps bottom left. The column has room for two more rows.

![Main menu](../captures/u30_menus/01_main.jpg)

**Co-op, first page.** Eight equal strips under a paragraph became four tiles with a line each, the two paths a player with a friend takes on top.

![Co-op, first page](../captures/u30_menus/11_coop_home.jpg)

**Co-op, the lobby service cannot be reached.** One small red line became a notice with the next step under it.

![Co-op, the lobby service cannot be reached](../captures/u30_menus/12_coop_home_error.jpg)

**Find a Game, no lobbies.** A grey sentence became a statement with the two things you can do.

![Find a Game, no lobbies](../captures/u30_menus/15_coop_browse_0.jpg)

**Find a Game, 30 lobbies (a 24-letter host name, the longest map name).** One dotted string per lobby became columns: host over map, tags, seats with JOIN / FULL. **The cost: 7 rows on screen where there were 9** (`menu.row_h` in ui.json, 92).

![Find a Game, 30 lobbies (a 24-letter host name, the longest map name)](../captures/u30_menus/17_coop_browse_30.jpg)

**Join with a Code.** The code field is the page; Join is the one filled button.

![Join with a Code](../captures/u30_menus/18_coop_join.jpg)

**Lobby room, two players (host).** The stage is no longer cropped; the code, the squad with READY / NOT READY, and Start pinned at the bottom with the reason it is grey.

![Lobby room, two players (host)](../captures/u30_menus/22_room_2.jpg)

**Lobby room, four players, map vote on, the longest names.** There is no before frame: the old code could not draw this state (item 1).

![Lobby room, four players, map vote on, the longest names](../captures/u30_menus/23_room_4.jpg)

**Terms & Conditions hub.** A shade behind the doors and the footer so the drifting fine print stops competing with them; the footer shows the keys of the device in hand. Otherwise untouched.

![Terms & Conditions hub](../captures/u30_menus/00_hub.jpg)

**Settings (shared pieces only; 1280x720 frames).** The focus look, the padding, the compact Back and the key hints. Its own layout was not touched.

![Settings (shared pieces only; 1280x720 frames)](../captures/u30_menus/36_settings_720.jpg)

## What software rendering could not show

- **Colour and bloom are not the game's.** The WSL frames are software GL: the 3D scene behind the panels is nearly
  greyscale and darker than on a GPU, there is no volumetric fog and no glow. How dark the page panel and the main
  menu's plate need to be over the *real* scene (ui.json `menu.panel_alpha` 0.9, `plate_alpha` 0.74,
  `shade_alpha` 0.6) is judged against a darker picture than the owner will see. If text is hard to read over the
  snow on the real card, these three numbers are the fix.
- **The heartbeat.** The focus plate on the main column throbs with `MenuDread`; a still frame shows one moment.
- **Motion.** The plate's fade (0.11 s), the page slide and the row stagger are unchanged code but nothing here
  shows them; a press now flashes the plate (to 0.64 and back), which no frame shows either.
- **Hover.** No frame has a mouse in it: the hover look is the same plate as focus plus the theme's hover box, by
  construction, not seen.
- **Real 1280x720 text sharpness.** The 720 frames are the 1080 canvas scaled down by the engine; they show the
  layout, and the 15 px chips as about 10 px. On a handheld "Small text" (the `ui_text_floor` setting) lifts them.

## Behaviour found, for the lead (not changed unless one line and plainly a bug)

Changed, because each was one small thing and plainly wrong:

1. **The room's stack overflow** (item 1 of the list). `MenuKit.keep_centred` now takes the screen's size, not the
   page's own; the map vote's buttons are in a flow container; every name and map name in the room and the list is
   cut with an ellipsis (`MenuKit.one_line`) instead of widening its row.
2. **A row of small buttons could be skipped by the D-pad.** Under a wide list the engine's guess for "down" from
   the last row landed on one button of the row below and "left / right" inside that row went back up to the list:
   on Find a Game with 30 lobbies "Refresh" could not be reached at all (found by the new test, on the new layout).
   `MenuKit.wire_row(row)` wires a row left to right; the lobby's action rows, the survivor row and the room's
   pinned line use it. Nothing else about the focus order was touched.
3. **The Loadout page was 32 px taller than a 1080 screen** once the bottom line was added (its pistol panel has a
   fixed height). The pistol view is 40 px lower (`menu_muster.gd` `VIEW_SIZE` 340 > 300).

Changed on purpose, for the look, and worth knowing:

4. The room's **"Campaign · Crossroads Inn > Kaltenbrunn > Totenhafen"** button reads **"Start the campaign"**
   (the chain is its tooltip). It is the same button, same call (`Lobbies.start_campaign`, host only). Reason: it
   now sits on the pinned line beside Start, where a label that is a list of maps read as information, not as a
   button that starts a match.
5. **The join-code field shows capitals** while you type. Display only: `Lobbies.join` already normalised the code.
6. **Find a Game has no side panel** (your Player Card): the list takes the whole width so host, map, tags and
   seats line up in columns.
7. A guest who is ready sees **"Not ready"** as an ordinary button, not the filled one: the filled button is the
   thing to press now, and after Ready there is nothing to press.
8. The cards over the squad stage stand **at one height, in two rows** (they stood over each survivor's own head;
   with four players the short survivor's card lay across its neighbours').
9. The main menu's bottom-left line "RANK 18 ▬ Sv Dutch" is gone; the rank is top right under your card. The line
   under it that shows `Net.last_error` (why you were sent back to the menu) is where it was.
10. **The theme's focus colour changed for everything that uses `gravelight_theme.tres`**, not only the menus: the
    pause menu, the Armorer's Bench, the in-match panels get the red edge instead of the gold one.
    `MenuMotion.feedback(button)` with no accent now draws the plate; a caller that passes its own accent (the map
    cards' violet) looks as before. I did not render the in-match screens.

Seen, not changed:

- With two players the survivors stand in seats 1 and 2 of four, left of the stage's middle. The stage keeps a
  place per seat so nobody moves when someone joins; centring them is a design call, not a fix.
- When the host cannot start yet, the focus opens on "Copy invite" (the first control that takes it), because a
  disabled Start cannot hold the focus. A guest's focus opens on Ready.
- Customize's eight strips, Settings' uneven label widths (item 13).

## Cost

No shader was added and no full-screen pass: the hub got two gradient `TextureRect`s (the technique the main menu
already uses), every page one more row (the key hints), the main menu one small plate with your card.

Headless step time, measured before and after with one scratch probe (the main menu up, Co-op opened, then 3,200
frames; `Performance.TIME_PROCESS`, which is the longest step of each second; base commit and this branch, two runs
each, back to back; the PC was shared with the other workers' renders):

| | Before | After |
|---|---|---|
| The longest step of an ordinary second, Co-op's first page open | 0.67 to 1.03 ms | 0.67 to 1.41 ms (median of all seconds 0.81 and 0.83 before, 0.79 and 1.13 after; the 1.13 run was the one with another job rendering) |
| A slow second (it comes every several seconds, on both) | 4.6 and 5.4 ms (2 of 30 seconds) | 3.8 to 6.2 ms (7 of 30 seconds: 5 in the run with another job rendering, 2 in the quiet one) |
| The step that opens Co-op's first page | 11.2 and 12.1 ms | 25.4 and 29.7 ms |
| The step that opens Settings (an earlier run of the same kind) | 56 to 62 ms | 56 to 66 ms |

Read plainly: **per frame nothing I can measure changed; opening Co-op's first page costs one step of about 27 ms
where it cost about 12.** The extra is the four tiles and composing your Player Card for the side panel (the card
is cached after it is made). That is under two frames at 60 FPS, once, while the page slides in; I left it. To get
it back, drop the card from `MenuLobby._fill_you()`.

The slow second every few seconds was there before and I did not chase it (it is the menu behind the page: the
tagline typing its next line is my guess, not something I checked). Two runs each cannot say whether it comes more
often now: the quiet run after had as many as the first run before, the loaded run had more.

I also hid the page's parts one at a time (side panel, list, key hints, the page's own `_process`): no variant was
cheaper than the whole page, so nothing on it costs per frame.

Not measured: real GPU frame time. A focused button now draws one plate where it drew a wash, an underline and an
outline, so I do not expect a cost, but it was not seen.

## For the lead: Friends and the Store

- **The strips.** `MenuKit.slot_friends()` is called in two places: `gravelight/ui/main_menu.gd` `_build_strip()`
  (main menu, top right, under the card) and `gravelight/ui/menu_lobby.gd` `build_side()` (the lobby's side panel,
  under the squad stage and under "What your squad sees"). `MenuKit.slot_store()` is called once, in
  `_build_strip()`. Each returns an empty `VBoxContainer` named `SlotFriends` / `SlotStore` that takes no room.
  To fill one, add the strip to it at the call site (`slot.add_child(FriendsStrip.new())`) or replace the call.
  To remove the placeholders for good, delete `show_slots`, `_slot()` and the two functions (one block at the end
  of `menu_kit.gd`).
- **The links.** A main-menu entry is one row in `column_rows()` plus one line in `LINK_HINTS` (both in
  `gravelight/ui/main_menu.gd`). The column was measured for nine rows. Where they would stand is in the
  `*_slots.png` frames (FRIENDS under PLAY, STORE over EXTRAS): that order is a suggestion, not built.
  `test_menu_scene.test_main_menu_columns` pins the main column's seven labels and will need the two new ones.
- **New pages** get the bottom line (key hints, `footer`) and the padding from `MenuScreen` without doing anything.
  The one action of a page: `MenuKit.primary(text, cb)`. A list row that is a button: `MenuKit.row_button(cb)` and
  `MenuKit.row_body(b)` for its columns. A balance or a state word: `MenuKit.chip(text, color, filled)`. No function
  of `MenuKit` or `MenuScreen` was renamed or removed and no argument changed (`MenuMotion.feedback`'s default
  accent value changed from gold to the focus plate).

## Five settings to tweak first

| What | File | Key | Now |
|---|---|---|---|
| How dark the page panel is over the scene | `data/gravelight/ui.json` | `menu.panel_alpha` (and `menu.shade_alpha` for the shade behind it) | 0.9 / 0.6 |
| How strong the focus plate is | `data/gravelight/ui.json` | `menu.focus_alpha` | 0.34 |
| How big PLAY is against the other links | `data/gravelight/ui.json` | `menu.main_link_first` / `menu.main_link` | 54 / 34 |
| The air between things, everywhere | `data/gravelight/ui.json` | `space` (`xs`..`xxl`) | 4, 8, 12, 16, 24, 40 |
| The size of Co-op's four tiles and of the one filled action | `data/gravelight/ui.json` | `menu.tile_h`, `menu.primary_w` / `menu.primary_h` | 116, 280 / 60 |

The focus colour itself is two constants (`MenuKit.BLOOD`, `MenuKit.BLOOD_EDGE`) and four lines of
`gravelight/ui/gravelight_theme.tres` (`sb_focus`, `sb_focus_plain`, `sb_lineedit_focus`, `sb_button_hover`).

## Tests

Each once on the final code (`b71f69cd`; only the two `.gd.uid` files and this note came after):

| What | Result |
|---|---|
| Script check | 1,344 scripts, 0 failed |
| `gravelight/tests/unit/test_u30_menus.gd` (new, 14 tests) inside `-gselect=menu` | 4 scripts, 55 tests, 55 passed, 13,328 asserts |
| `-gselect=test_lobby_t303`, `test_online`, `test_ui_theme`, `test_ui_polish_t218` (they build the lineup, the lobby page, the theme) | 24, 32, 8 and 9 tests, all passed |
| `smoke_menus`, `smoke_menus_pad` | PASS (10 screens each) |
| `smoke_lobby` | PASS (14 T-303 checks) |
| `smoke_match_start` (starts from the main menu) | PASS (42 checks) |
| The frames tool under WSL, 1920x1080 and 1280x720 | 27 frames each, 0 script errors |

Not run: the full unit suite, the other smokes (testing in proportion).

What `test_u30_menus.gd` holds:

- the spacing scale and the type steps exist in ui.json and `MenuKit`'s makers use them (a tile, a primary button, a
  chip, a card, a notice read their sizes from the tables);
- one focus look: `MenuMotion.feedback` draws the plate behind the button and nothing else, the theme's Button
  focus edge is the same red, the focused text is not gold, a chosen button is;
- the key hints come from one place (`MenuKit.hint_text`, keyboard and pad), follow the device in hand, and every
  `MenuScreen` page has the line and an empty `footer`;
- the kept places are empty and take no room until `show_slots`;
- `keep_centred` follows the screen, not the page (the stack overflow's cause);
- every Co-op page (name, home, home with an error, host, find a game with 0 / 3 / 30, join, LAN) builds with no
  error at 1920x1080 and at 1920x1200 (the 16:10 handheld canvas), is exactly as tall and wide as the screen, and
  has no label or button wider than its box, with a 24-letter name and the longest map name;
- the room does the same as host and as guest with four players and the map vote on;
- Start is lit when everyone is ready and the pinned line says who the squad is waiting for when not;
- the D-pad reaches every control on every Co-op page and in the room (a walk over the four directions);
- every failure line the lobby service and Net can give has a next step.

One thing the brief asked that the test does differently: "both sizes" there are 16:9 and 16:10, not 1920x1080 and
1280x720, because the project stretches one 1920x1080 canvas (1280x720 is the same layout in canvas units, so a
second run would test nothing). The main menu, the hub and the other pages are built headless by the frames tool
(`--out` to nowhere: 27 screens, 0 errors) and by `smoke_menus`, not by this unit test.

## Not done

- **The other pages' own layouts** (item 13): Customize, Collection, Stats, Challenges, Settings, Solo, Loadout got
  the shared pieces only. Customize's eight full-width strips are the next thing I would do.
- **Play Again vote** (item 12): only the new focus look.
- **Friends and Store**: places kept and shown, nothing built (as briefed).
- **Not rendered:** hover, the controller's version of the key hints (tested as text: "A  select      B  back"),
  the 16:10 handheld shape (built headless at 1920x1200 by the tests, and it fits; no frame), the in-match screens
  that share the theme (pause menu, Armorer's Bench).
- **The two gaps in the before set** (above).
- **A look on the real card.** Every frame is software rendering; see "What software rendering could not show".

## Wiki

- **Co-op.** The Co-op page now opens on four choices: Host a Game, Join with a Code, Quick Match, Find a Game.
  Local Network (LAN) and Change name are under them.
- **The lobby.** The join code is at the top with Copy invite beside it. Every seat shows the player's card, their
  survivor and sidearm, and READY or NOT READY. Ready (or the host's Start) stays at the bottom of the screen; the
  line beside it says who the squad is waiting for.
- **Find a Game.** Each public game is one row: the host, the map, its tags, and how many seats are taken. A full
  game is marked FULL. A game hosted by someone you played with recently is marked "Played with you before".
- **When something goes wrong** the lobby says what happened and what you can do next.
- **Keys.** Every menu page shows the keys for what you are holding (keyboard or controller) at the bottom right.

## Morning report lines

- Menus: one look for every page. Co-op opens on four big choices; the lobby shows who is here and who is ready,
  with Ready / Start always on screen; Find a Game reads like a table; errors say what to do next.
- Fixed a real bug found on the way: turning on Map vote in a lobby could make the page wider than the screen and
  flood the log with errors every frame.
- Main menu: PLAY is the biggest link, your card and rank are top right, and there is room kept for Friends and
  Store.
- To look at: `docs/captures/u30_menus/` (before / after pairs). The colours are from software rendering; the real
  ones need a look on the PC.

## Review fixes (T-404)

**What was wrong.** The review found five menu defects around the friends controls: the label of a greyed
`MenuKit.switch_row` still toggled it (E); the main menu's player panel (`_strip`) was placed once and not again when
its friends line grew (F); closing Friends or the Loadout opened from the lobby left the focus nowhere (D2); a lobby
rebuild under an open page took the focus from it (D3); a greyed Start in the pinned row sent the focus to the top
of the page (D4).

**What changed.** `switch_row`'s label checks `disabled`. `main_menu._ready` connects
`_strip.minimum_size_changed` to `_layout` (`_layout` itself still adds and connects nothing, T-401).
`MenuScreen.open_over(page)` records the opener (and its path, for a button the rebuild makes again) and gives the
focus back when the page closes; `has_page_over()` stops `rebuild`, `_focus_start` and `_refocus` from grabbing while
a page is on top; a pinned-row control that cannot hold the focus hands it to the next enabled one in the row (or the
first). `MenuLobby` opens Friends (strip and invite list) and the Loadout with `open_over`.

**Calls I made.** For a host whose Start and Campaign are both greyed, the next enabled pinned button can be
"Close the game"; I kept the rule simple (next enabled in the row) rather than special-casing it. The lead may prefer
Leave or Ready there.

**Ran.** check_scripts 0 failed; GUT `test_menu` 42/42, `test_lobby` 24/24, `test_u30` (with `test_u30_review_fixes`:
the greyed switch, the panel re-layout, focus back after Friends and the Loadout, the room under a page, the greyed
Start). **Not proven:** nothing with a real pad or in a window.
