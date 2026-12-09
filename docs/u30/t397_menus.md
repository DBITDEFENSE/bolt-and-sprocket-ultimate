# T-397: the menus' looking pass

Branch `u30-1-menus`, base `9516c7c4` (`u30-lead`). Worktree `.wt/parkour`.

The owner: "make the multiplayer menus and main menus look better, i feel like they can use some work".

## DECISIONS paragraph (for the lead to copy)

(written at the end of the section)

## How the frames were made

`gravelight/tools_src/shots_front_door.tscn` (new, beside `shots_menus.gd`): every menu screen and state from one
run, at 1920x1080 and 1280x720 (`--suffix=_720`), under WSL + Xvfb, with a `_qa_` profile (card, rank 18, three
recent squadmates), the mock lobby service (never the live one) and fake peers. States: the hub, the main column
and its three sub-columns, Co-op's name / home / home with an error / host / find a game with 0, 3 and 30 lobbies /
join / LAN / busy, the room with 1, 2 and 4 players and as a guest, the Play Again vote, and Solo, Loadout,
Customize, Collection, Stats, Challenges, Settings. The 4-player room and the 30-lobby list carry a 24-letter name
("Maximilian Wolfeschlegel") and the longest map name ("Fernflug — Act I: Werk Thalbach"). `--slots` shows the
places kept for Friends and the Store; `--only=hub,main,coop,room,pages` picks groups.

Before frames: `morning/screenshots/u30/menus/before/` in the main checkout (42 frames). Two gaps, both stated here
rather than hidden: (1) the 4-player room could not be rendered before the fix at all (item 1 below: it is the
bug); (2) the Play Again panel and the seven other pages have their before frame at 1280x720 only.

## The list, worst first (written before any fix)

A player who opened the game to play with a friend tonight, before: Terms & Conditions hub > CLAUDE ZOMBIES > PLAY
> CO-OP > (first time: type a name, OK) > a page of eight equal strips with a paragraph over them > Join by Code >
type > Join. Six screens, and on the Co-op page nothing says which of the eight strips is the one to take.

| # | Where | What a player sees first / needs first / what is wrong | State |
|---|---|---|---|
| 1 | Lobby room | **A bug, not a look:** with the map vote on, the three vote buttons stand in one row that cannot shrink; with the 720 px squad stage beside them the page is wider than the screen, and `MenuKit.keep_centred` then feeds on its own size (margins > width > margins) until the script stack overflows, every frame. The 4-player frame could not be made (38 "Stack overflow" errors in 5 s; the first try wrote a 9 GB log in two minutes). Any host who turns on Map vote with three long map names gets this. | to do |
| 2 | Lobby room | Needs first: who is here, who is ready, what do I press. Sees first: a gold sentence, then a full-width "Copy invite" strip (which also takes the focus). Start and Ready are the last rows of a list longer than the screen: a guest scrolls past the survivor row to find Ready, the host past twelve settings to find Start. Each squad row is one unaligned string with the name twice ("P1  Dutch   Dutch  (host) READY  (you)  M1911"). Nothing says why Start is grey. | to do |
| 3 | Lobby room | The squad stage is cropped: the panel is taller than the 720x430 it was drawn for, the vertical field of view is fixed, so P1 and P4 are cut by the panel's edges. The cards over the heads are 240 px wide on a 141 px pitch: with two neighbours they overlap; they also sit on the header's rule. | to do |
| 4 | Co-op home | Needs first: "host" or "join my friend". Sees: a paragraph, then eight strips of the same weight, each 1,760 px wide in a panel that is otherwise empty. The two paths a player with a friend takes (Create Lobby, Join by Code) are rows 2 and 4. | to do |
| 5 | Co-op home, errors | "Couldn't reach the lobby service." is one small red line over the list, easy to miss, and says nothing about what to do next. | to do |
| 6 | Every page (`MenuScreen`) | A list at the top left of a full-screen dark panel; every button is a strip as wide as the panel, so "OK", "Host", "Join" do not look like the thing to press; no key or pad hints on any page (only the main column has them); the Back button is a tall slab in the corner; switches sit at the panel's far edge, 1,400 px from their labels (Host a game). | to do |
| 7 | Focus and hover (theme) | Four signals at once on one button: a gold outline, a red wash, a gold underline growing from the left, gold text. Gold is also the colour of the open tab, the chosen value and the join code, so "where am I" and "what is chosen" look the same. | to do |
| 8 | Main menu | Seven links of one weight: PLAY is not bigger than QUIT. Five reds at once (tagline, focus plate, the rule, RANK, the rank bar), so the focus is not the one accent. The footer reads "RANK 18 ▬ Sv Dutch": the calling card's name as a loose word. No place for Friends or the Store. | to do |
| 9 | Find a Game | Each lobby is the host's card and then one dotted string ("Peg · Crossroads Inn · 1/4 · bots · Casual"); a full lobby is only dimmer; "Played with you before" is a prefix in the same string; with no lobbies the page is one grey sentence. With 30 lobbies the strings do not line up, so the list cannot be read down a column. | to do |
| 10 | Name, Join, LAN, busy | The name field is 1,100 px wide; the join code is typed into an ordinary field in body size; "Connecting..." is a line at the top of an empty panel. | to do |
| 11 | Terms & Conditions hub | The drifting fine print runs behind the door titles and the footer at nearly their brightness; the footer's keys are a fixed string (keyboard and pad together). | to do |
| 12 | Play Again vote | Reads well. The three buttons mark the pick with "> " only. | not planned |
| 13 | Settings, Solo, Loadout, Customize, Collection, Stats, Challenges | Readable. They gain from the shared pieces (focus, header, hints); Customize is eight full-width strips with a line under each. Their own layout is not part of this pass. | shared pieces only |
