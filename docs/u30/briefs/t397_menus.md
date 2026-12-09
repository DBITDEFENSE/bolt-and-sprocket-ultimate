# T-397: the menus' looking pass (worktree `.wt/parkour`, branch `u30-1-menus`)

The owner: **"make the multiplayer menus and main menus look better, i feel like they can use some work"**. No more
detail than that, so the work starts by looking. Read `docs/u30/WORKER_RULES.md` first.

## What "the menus" are
- The Terms & Conditions hub (`ui/main_menu.gd`, `ui/ui_kit.gd`): the first screen, the door to CLAUDE ZOMBIES.
- The CLAUDE ZOMBIES main menu (`gravelight/ui/main_menu.gd` over `menu_scene.gd`; `MenuKit`, `MenuScreen`,
  `MenuMotion`, `MenuDread`): the column, its sub-columns, the hint line, the tagline.
- The multiplayer menus (`gravelight/ui/menu_lobby.gd`, `squad_lineup.gd`, `player_card_view.gd`): Co-op's first
  page, Quick Match, Create, Find a Game (the browser, tags), Join with a Code, LAN, the connecting and error states,
  **the lobby room** (the squad on its stage, cards, ready, host settings, the map vote, kick, share code), Play Again.
- Pages reached from them (Loadout, Customize, Collection, Stats, Challenges, Settings) are in scope **only** where a
  shared piece (`MenuKit`, `MenuScreen`, the theme) is at fault; do not redesign each.

## The order of work
1. **Render every screen before any change.** Extend `gravelight/tools_src/shots_menus.gd` (or a new tool beside it)
   so one run under WSL writes a frame of each screen and state above, at 1920x1080 and at 1280x720, with a `_qa_`
   profile that has a card, a rank and some recent squadmates; the lobby room with 1, 2 and 4 players (the mock lobby
   service and fake peers; never the live service); the browser with 0, 3 and 30 lobbies; a long player name and the
   longest map name. Keep the before frames (`morning/screenshots/u30/menus/before/` in the main checkout).
2. **Judge them and write the list, worst first**, in your note before fixing: for each screen what a player sees
   first, what they need first, and what is wrong (hierarchy, text too small or too dim on the 3D scene, crowding,
   misaligned edges, uneven spacing, a button that does not look like one, focus you cannot find with a controller,
   empty states that say nothing, a state that jumps or flashes, text that overflows). Look at it as a player who
   opened the game to play with a friend tonight: how many screens and how much reading until they are in a lobby?
3. **Fix worst first, in the shared pieces where possible** so every page gains: a type scale and spacing scale used
   everywhere (name the steps in `MenuKit`), one button and one panel style with clear focus / hover / disabled /
   pressed states, a readable panel behind text over the 3D scene, consistent headers and back hints, key and pad
   glyph hints in one place. Then the screens: the main column, Co-op's first page (the paths a player takes most
   should be the biggest things on it), the browser's rows, the lobby room (who is here, who is ready, what the host
   set, what I can press now), errors that say what to do next.
4. **Render again**, the same cameras; put pairs side by side in the note; keep six to ten pairs in
   `docs/captures/u30_menus/` for the news (JPEG, under 300 KB each).

## Direction (the lead's, so the result is one design and not a patchwork)
- Keep the identity: the live Inn at night behind the menu, the wordmark, dried-blood focus on a heartbeat, the violet
  rule, typewriter and stencil faces (the four bundled fonts, T-096). **Calmer and clearer, not louder**: fewer
  effects fighting the text, more air, one accent per screen. Dread comes from the scene and timing, not from red on
  everything.
- The words stay plain (T-267). Do not rename a link without a reason a player would feel.
- Room is needed for two things other workers are building, which the lead wires in after the merges: a **Friends**
  entry and a friends strip (main menu and lobby room: who is online, an invite toast), and a **Store** entry with the
  wallet's balance. Leave a place for them in the layout and show it in your frames with a labelled placeholder that
  is easy to remove (one function each, e.g. `MenuKit.slot_friends()` returning an empty `Control`); do not build
  them.
- Controller and keyboard work on every screen you touch exactly as before (`smoke_menus`, `smoke_menus_pad` pass).
- Nothing a button does changes: no lobby rule, no net call, no profile key. A look pass only. If you find a bug in
  behaviour, write it in the note for the lead; fix it only if it is one line and plainly a bug.
- Cost: the menu must not get slower to open or to draw; no new per-frame shader over the whole screen without
  measuring it (headless step time before and after is enough; say what you could not measure).

## Tests
`test_u30_menus.gd` for what can be tested without a screen (the scales exist and are used by the kit's makers, every
screen builds headless with no error at both sizes, no label wider than its box with the longest strings, the focus
order reaches every control). Script check; `-gselect=menu`; `tools/run_smokes.sh <dir> menus`; the lobby smokes you
find for `menu_lobby` (`smoke_lobby*` / `smoke_coop*`: run those whose screens you changed). Each once on the final
code.

## Hand back
Note `docs/u30/t397_menus.md` (DECISIONS paragraph first; the list worst first with done / not done; the pairs; what
software rendering could not show; the five settings to tweak first). Hand back short. A first hand-back after step 3
on the main menu and the Co-op screens is welcome: the lead reviews the frames and may send you back.
