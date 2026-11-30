# T-301: the Player Card (UPDATE 22 section 2)

Branch `u22-02-player-card`. Contract: `docs/gravelight/MULTIPLAYER_PROGRESSION.md` (sections 2, 3, 5). Decision: DECISIONS T-301.

## What shipped

**The renderer** (`gravelight/ui/player_card.gd`, `PlayerCard`): one card from an identity (`Net.identity(pid)`) plus a
display name (`Net.label_name(pid)`), in three sizes from one unit layout (`cards.json` `layout`, a 1000 x 200 card):
SMALL 360 x 72 (lobby rows, toasts), MEDIUM 600 x 120 (Scoreboard, spectate, exfil end card), LARGE 1200 x 240
(editor; the After-Action Report will use it). All share the 5:1 shape; positions and sizes scale, fonts never go
under `min_px` (8), text is cut with "..." to its box. `PlayerCard.layout()` lists the fields; `fields()` is the same
dictionary at every size.
- On the card: calling card background, emblem, `[TAG]` and name, title, rank badge (rank number; "P<n>" in the
  prestige colour, or "V<n>" in the Veteran tier colour past the last prestige, colours in `cards.json` `badge`),
  the favourite survivor's portrait, three showcase slots (a stat shows its number over its name; an egg / camo /
  map medal its name over what it is).
- Composed once into an `Image` and cached as an `ImageTexture` (key: a hash of tag, rank, prestige, veteran, the
  card block, bot flag and the name, plus the size and frame; 96 entries). **No viewport at all**: a headless
  SubViewport can't render (`texture_2d_get` on the dummy renderer returns null), so the one path is native Image
  blits plus `ImageText`, which copies glyphs out of the font's own CPU glyph cache (`font_get_texture_image`) after
  TextServer shaping. Same picture in tests, the PNG export and a window. Three sizes of a fresh card took 0.24 s headless
  (art loading included), an animated card's 8 medium frames 0.18 s; a cached card costs nothing.
- Animated backgrounds: an 8-frame strip per card; the foreground is composed once and laid over each frame;
  `texture_at(time)` / `PlayerCardView` step through the cached frames (8 fps) only while a card is on screen.
- **Save as PNG** (`export_png`): 1920 x 1080 and 1080 x 1920 (phone: big emblem, name, title, rank, the card, the
  showcase) to `user://cards/<name>_<date>_{landscape,portrait}.png`.

**Content** (`data/gravelight/cosmetics/cards.json`): 33 new calling cards (11 animated: Taproom Fire, Requiem,
Pylon Storm, Spring Flood, Harbour Searchlight, Thalbach Furnace, Above the Clouds, Range Radar, Fernflug,
Totenglocke, Sankt-Elmsfeuer) themed on the Crossroads Inn, Kaltenbrunn, Totenhafen, Werk Thalbach, the Kranich,
Groom Lake, Mondlicht, the survivors and the wonder weapons; 19 new emblems; 51 titles; 22 showcase rows (stats,
egg badges, camos, round-30 map medals). Art for every id, the 28 pre-UPDATE 22 cards and 18 old emblems included
(they had none): `tools/gen_card_art.py` draws them from each row's `art` spec (procedural shapes, gradients, noise,
no source images, no fonts) into `assets/ours/cards/{bg,emblem,portrait}/` (LICENSE / SOURCE: Ours). The four
portraits are crops of our own T-267 menu renders of the survivor models. Rerun:
`python -I tools/gen_card_art.py` (`--check` lists missing art, `--only <id>`).

**Unlocks** (`gravelight/progression/card_unlocks.gd`, `CardUnlocks`): every row has an `unlock` rule (rank, prestige,
veteran, challenge, egg, exfil, best_round, stat, dossier, weapon_kills, sealed, medal, camo, free), evaluated over a
profile and said in plain words ("Reach Prestige 3", "Finish Requiem for Kaltenbrunn", "Reach round 15 on
Totenhafen", "Get 250 kills with the Totenglocke"). Section 3's `ProfileSave.cosmetic_unlocked(kind, id)` is asked
first when it exists (stub hook: one `has_method` line), and anything in `profile.unlocked` is unlocked.

**The editor** (main menu -> **Customize** -> **Player Card**; `menu_customize.gd`, `menu_card_editor.gd`): the large
card live at the top (animated); tabs Calling card / Emblem / Title / Showcase / Tag and survivor; locked parts
greyed with the rule under them; the squad tag cleaned as you type (`PlayerIdentity.clean_tag`); favourite survivor
with portraits. Save writes `profile.card`, `equipped.calling_card`, `equipped.emblem` (a locked part is never
written) and calls `Net.send_identity()`. Save as PNG. Customize lists Outfits, Weapon Camos, Charms, Kill Stamps,
Gestures, Chalk Marks, Quick Chat as "coming soon" (section 5 / 7 make them live: a row in `SECTIONS`, a case in
`_open`).

**Where it shows:**
- Lobby slot rows (`menu_lobby.gd` `_build_squad`): a small card per player.
- Lobby browser: the host's card beside Join. The lobby row's `players[]` entries now carry `card`
  (`PlayerIdentity.lobby_card`: tag, rank, prestige, veteran, bg, emblem, title, favourite; ~200 bytes); readers use
  `LobbyService.host_card(row)`, which sanitizes it. `players` is jsonb: no migration.
- Scoreboard (`coop_hud.gd`): each player's and bot's row is their medium card, Scrip / kills / tonics beside it,
  the state word under Scrip; companions keep a name line. The plate is vertically centred when tall.
- Toasts: "X went down" (with the banner as before) and "X revived you" come with the mini card (`CoopHud.CardToast`).
- Spectate: the watched teammate's medium card under "watching X" (`NetMatch.spectate_pid()`).
- Exfil cutscene: the last shot shows "MADE IT OUT" and the squad's cards (`ExfilEndCard`).
- Hooks for later sections: the match-start lineup (section 7) and the After-Action Report (section 8) call
  `PlayerCard.texture(Net.identity(pid), Net.label_name(pid), PlayerCard.Size.LARGE)` or a `PlayerCardView`.

**Bots**: `bot_cards.json` gives each survivor's bot its own card (survivor card, emblem, title, three stat slots
with numbers).

**Section 4's rewards** (`cosmetics/challenge_rewards.json`, merged from master): they come through `Cosmetics.rows`, so
the editor lists them; `gen_card_art.py` gives every row without an `art` spec a deterministic one (`auto_spec`: a
palette and an icon by keyword, the map-mastery cards as skylines, Sealed Order rewards in violet), and a Sealed Order's
reward reads "???" with no picture until it is earned (`CardUnlocks.hidden`). Rule keys `challenge` (named from
`challenges.json`), `sealed` and `weekly_bonus` say themselves in plain words. My `title_field_medic` (revives) clashed
with section 4's reward of the same id: mine is now `title_first_aider` "First Aider"; `test_no_id_is_defined_twice`
guards every table.

## Contract changes (in the design doc)
- Identity `card.values`: three ints (0..9,999,999), the numbers under the stat showcase slots, built from the local
  profile (`PlayerIdentity.showcase_values`) and clamped by `sanitize` (a slot that isn't `stat_*` is 0). Chosen over
  "name for others, value for you" so the squad sees the numbers.
- Lobby rows: `players[].card` (`PlayerIdentity.lobby_card`), sanitized by readers.
- `cards.json` lives at `data/gravelight/cosmetics/cards.json` (the doc's section 2 table said `data/gravelight/cards.json`).

## Stubbed / honest state
- No GPU look: everything was checked headless (images written by the tests and the smoke and looked at as files).
  The cards in a window, the Scoreboard plate and the editor's layout at 1080p were not rendered.
- `cosmetic_unlocked` belongs to section 3; until it lands, rules are evaluated locally (same data).
- Map medals in the showcase are round-30 rows of our own (`mapmedal_<map>_round30`); section 3's medals fit the same
  `mapmedal_` / `medal_` prefixes and show by name.

## How to test
- `-gselect=test_player_card` (18), `-gselect=test_player_identity`, `-gselect=test_menu_rework`, `-gselect=test_online`
- `tools/run_smokes.sh .smoke_logs/x smoke_card` (all sizes, same fields, cache, frames, both PNGs), `smoke_webrtc`
  (each peer sees and renders the other's card; the Browse row carries the host's card).
