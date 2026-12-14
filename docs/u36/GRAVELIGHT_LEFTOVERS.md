# Claude Zombies: where "Gravelight" is left (T-422, 2026-12-13)

- **8 player-visible leftovers** were found; **4 are fixed in T-422** (the Player Card picture, the co-op invite line, the profile import error, the Second Wind story). **4 remain:** 3 launcher trailers end on a big GRAVELIGHT card, and the save-file names in Settings > Profile (they are the real file names).
- **Worst:** the trailers in the launcher's News. The anime trailer is the third item. Next worst is the invite line, which players paste to friends.
- **Rename order:** player-visible text and trailer cards first. Then docs, `_doc` notes, licence text and tool names (text only). Then the save files, with a migration. Then the mode id. Folders last.
- The story names were kept on purpose by T-140: the squad's call sign "Gravelight", "Operation Gravelight" and the plane GRAVELIGHT ONE. They are listed separately (1d) for the owner to decide.

How this was counted: `rg -i gravelight` on `u36-deep` at 43be3c5ca, skipping `.godot/`, `.smoke_logs/`, `.wt/`, `addons/`, `*.import` and binary files. That gives 14,716 matching lines in 2,049 files. All counts below are matching lines. For the launcher videos, frames were pulled with ffmpeg. The posters in `launcher/assets/news` carry no wordmark.

Already clean: the window title, the exe/app/installer/shortcut names (CLAUDE ZOMBIES / ClaudeZombies), the Credits, the hub, `launcher/feed.json` text, the launcher UI and `web/`. There is no published store or Steam text in the repo (`docs/STORE.md` is the in-game store's design).

---

## 1. Player-visible

### 1a. Bugs: the mode name where a player meets it

1. **Teaser trailer.** `launcher/media/teaser_720p.mp4`, about 0:56 to 1:02, shows a full-screen "GRAVELIGHT / TERMS & CONDITIONS" card. It is the launcher News item "Teaser: The Fence Will Not Hold" (`launcher/feed.json:193`). It was made by `tools/trailer/make_trailers.py:50`, which calls `tools/trailer/cards.py:33` `title()` with its default `word="GRAVELIGHT"`.
2. **Gameplay trailer.** `launcher/media/gameplay_720p.mp4`, about 1:18 to the end, shows "GRAVELIGHT / TERMS & CONDITIONS / SOLO OR CO-OP · FOUR MAPS · ROUND AFTER ROUND". It is the News item "Gameplay trailer" (`launcher/feed.json:209`), made by `make_trailers.py:60`.
3. **Anime trailer.** `launcher/media/u33_anime_trailer_720p.mp4` ends with "GRAVELIGHT / TERMS & CONDITIONS" (violet) for its last 3 to 4 s. It is the News item "Der Koloss, a motorcycle, glowing eyes and gorier hits" (`launcher/feed.json:37`). This is not fixed on master: 7558a9925 re-cut only U34 and U35. `launcher/media/SOURCE.txt:24` also says "the GRAVELIGHT title card".
4. **Fixed in T-422 (now CLAUDE ZOMBIES).** **Player Card picture.** `gravelight/ui/player_card.gd:549` and `:580` draw "GRAVELIGHT  ·  Player Card" into both exported card PNGs (1920x1080 and 1080x1920). These are the pictures the Card editor's export writes (`gravelight/ui/menu_card_editor.gd:295` → `PlayerCard.export_png`), and players share them.
5. **Fixed in T-422 ("Join my squad in Claude Zombies: ...").** **Co-op invite.** `data/gravelight/lobby.json:15` `invite_line` reads "Join my squad in GRAVELIGHT: open Co-op > Join with a Code and type %s". It appears in the lobby's "Copy invite" tooltip (`gravelight/ui/menu_lobby.gd:613`) and goes onto the clipboard (`gravelight/net/lobby_service.gd:662-664`), so players paste it to friends. `test_lobby_t303` only needs the code and "Join with a Code" to stay.
6. **Fixed in T-422 ("...a Claude Zombies profile.").** **Profile import error.** `gravelight/autoload/profile_save.gd:406` reads "That file doesn't look like a GRAVELIGHT profile." Settings > Profile shows it when an import file has no xp, stats or rank (`gravelight/ui/menu_settings.gd:664`, drawn at `:631`).
7. **Fixed in T-422** ("in the field"; the repo path is gone from the game text; `docs/JINGLES.md` and `perk_lore.json` both changed, so a rebuild keeps it). **Second Wind's story in the Archive.** `data/gravelight/perk_lore.json:36` (`second_wind.human_story`) says: "Every Second Wind cabinet players meet in Gravelight follows the spare's pattern." The same text ends with a repo path: "it is the Map 2 hook in docs/gravelight/LORE.md." Players see it under Collection > Helvetia Automaten AG > "Conditions of Use: Second Wind" (`profile_save.gd:996-998`). The JSON is generated: fix `docs/JINGLES.md:131`, then rerun `tools/build_perk_lore.py`. Otherwise the next build overwrites the fix.
8. **Save-file names in Settings > Profile** (`gravelight/ui/menu_settings.gd`):
   - `:594` (help text): "Type the path of a profile file (an export, or a copied gravelight_profile.json), ..."
   - `:598` (placeholder): "...\exports\gravelight_profile_....json"
   - `:606`, the button "Use the newest export  (gravelight_profile_<date>.json)", and `:639`, "Exported to ...\gravelight_profile_<date>.json". The export name comes from `profile_save.gd:339` and `:342`.
   - `:674-675` (after an import): "Your old one is kept as gravelight_profile.json.pre_import"
   - The help text, the placeholder and the export name can change now. `newest_export()` takes any `.json`, and import checks the key inside the file. The `.pre_import` name follows the profile's own file name, which is part of the save format (section 2).

### 1b. Fixed on master, not yet on this branch

- `launcher/media/u34_dead_trailer_720p.mp4` and `u35_church_trailer_720p.mp4` still end on a GRAVELIGHT card here. Master's 7558a9925 swapped both for the CLAUDE ZOMBIES card. They arrive with the end-of-run master merge; nothing else is needed.

### 1c. Unsure

- **Bot remarks with the local AI.** Both LLM system prompts say "You are %s, a survivor in GRAVELIGHT, ..." (`gravelight/bots/bot_planner.gd:318` and `:326`). The model's short `say` remark is shown as a subtitle (`bot_planner.gd:183-190` → `GLBus.vo_line_started`), so a bot could say "Gravelight" on screen. This only happens with the opt-in local AI (Ollama). T-140 kept the prompts because players don't see them, but the remark is shown.
- **The Bolt & Sprocket dev console.** At `core/dev_console.gd:143`, `help` lists "points - Gravelight", "round - Gravelight" and so on (7 verbs). Every B&S level adds this console (`bs/bs_level.gd:134`), and the ` key opens it in any build. It is a dev tool, but players can reach it.
- **Launcher Patch notes.** The tab lists master's last 40 first-parent commit subjects (`launcher/src/manager.js:553-564`). One says GRAVELIGHT today: 7558a9925, "T-414: the trailers' end cards say CLAUDE ZOMBIES (the wordmark), not GRAVELIGHT". History stays. Keep the word out of future master subjects, the U36 merge included.
- **`project.godot:12`** `config/description="Bolt & Sprocket (remade) + GRAVELIGHT + THE FINE PRINT."` Godot shows this in its Project Manager, not in the game. Exports take their names from `export_presets.cfg`, which says CLAUDE ZOMBIES everywhere. Players probably never see it.
- **Save files in Explorer.** The folder is `%APPDATA%\Godot\app_userdata\TERMS & CONDITIONS\` (on macOS, `CLAUDE ZOMBIES`, from `config/name.macos`), not Gravelight. The files in it are named `gravelight_profile.json` (+ `.bak1..3`, `.pre_import`), `gravelight_settings.cfg` and `exports\gravelight_profile_*.json`. Only someone who opens the folder sees them.
- **The install folder.** The launcher installs the game as a git clone in `%LOCALAPPDATA%\ClaudeZombies\game` (`launcher/main.js:22`), so the `gravelight/` and `data/gravelight/` folders are visible there in Explorer.

### 1d. Story names, kept on purpose by T-140 (the owner's call)

T-140 (DECISIONS, 2026-11-01) kept the call sign, the operation and the plane as story, not as the game's name. Renaming the call sign means re-recording 15 voiced lines.

- **Subtitles and spoken lines with the call sign,** in `data/gravelight/vo/lines.json`. Glasmacher/Fasbender: `:858, 864, 894, 900, 906, 924, 929, 934, 959, 1015, 1021, 3085`. Dutch, Peg, Wren: `:8094, 8104, 8124`. Example (`:3085`): "Glasmacher calling Gravelight. Please, if anyone is alive on that aircraft... please answer."
- **The Map 0 radio quest,** in `data/gravelight/objectives.json`. `:877` (story): "...calling the squad by its own call sign: "Glasmacher calling Gravelight."" `:893` (hint): "The radio behind the bar keeps calling for Gravelight. ..."
- **Intel titles,** in `data/gravelight/intel.json`. `:34` "Flight Log, GRAVELIGHT ONE" and `:245` "SOE Briefing Extract: GRAVELIGHT".
- **The Archive heading "Operation Gravelight"** over the 4 intel rows filed under "all" (`gravelight/ui/menu_archive.gd:6`, drawn at `:48`). This is the most UI-like item in this list.
- **The cutscene's name.** The Archive button `gravelight/ui/menu_archive.gd:22` reads "Cutscenes  (the films: Lazarus Saturday, Fourth Day, Staub, Gravelight One, Moscow 1953, the campaign)". The gallery title is `data/gravelight/cutscenes_lazarus.json:28` "Gravelight One". The in-film card at `:294` reads "GRAVELIGHT ONE / a C-47 out of Brindisi · over the Silesian front".
- **A dossier,** `data/gravelight/dossiers.json:137`: "DIRECTIVE LANTERN (supersedes GRAVELIGHT operational orders where in conflict)".
- **A maker's plate,** `data/gravelight/machine_lore.json:115`: "Beutewaffe (amerik.) · off GRAVELIGHT ONE". It is generated from `docs/gravelight/PERKS_LORE.md` by `tools/build_perk_lore.py`.
- **On the plane itself.** The main menu's wreck has a Label3D reading "GRAVELIGHT ONE" (`gravelight/ui/menu_inn.tscn:5446`). The C-47 decal atlas stencils "GRAVELIGHT ONE" under the cockpit (`tools/c47/make_decals.py:96`), and that texture is used on Map 0's wreck and in the flight cutscene.

---

## 2. Internal, keep for now (the rename list)

### Folders and file names
- `gravelight/`: 10,100 tracked files (1,414 `.gd`, 340 `.tscn`).
- `data/gravelight/`: 2,716 tracked JSON files.
- `docs/gravelight/`: 22 docs. Two are named for it: `GDD_GRAVELIGHT.md` and `CANON_GRAVELIGHT_NAMES.md`.
- Single files: `gravelight/ui/gravelight_theme.tres` and `tools/migrate_gravelight.py`.
- Referenced but not tracked: `assets/user_supplied/mocap/gravelight_one/` (the owner's mocap takes).

### `res://` paths
- `res://gravelight/` appears in **7,697 lines in 145 game and data files**:
  - data JSON: 7,111 (mostly the VO and sound manifests, capture cams and the campaign's scene list)
  - `.tscn`: 335
  - `.gd`: 221
  - `project.godot`: 20
  - shaders: 7
  - `export_presets.cfg`: 2
  - `Play.bat`: 1
- It also appears in tools (1,663 lines in 720 files), tests (353 in 148) and docs (471 in 62).
- `res://data/gravelight/`: game 180 lines in 127 files, tests 343 in 136, tools 107 in 55.
- The Python and shell tools also build these paths by hand (`os.path.join(ROOT, "gravelight", ...)`, `gravelight/tools_src/...`). That accounts for most of their 481 `.py` and 67 `.sh` lines.

### Names in code
- **Class names:** none contain "Gravelight".
- **Autoloads:** none contain it either. All 20 zombie autoloads load from `res://gravelight/...` (`project.godot:29-48`). Six use the GL prefix: GLBus, GLData, GLSettings, GLFeel, GLVO and GLConsole (5,506 lines in 940 files). Renaming the prefix is optional and a separate job.
- **`Game.Mode.GRAVELIGHT`** (`core/game.gd:11`): 5 uses.
- **The mode id string `"gravelight"`:** 57 lines in 29 files. That includes:
  - `"game": "gravelight"` in the 7 `data/maps/*/mapdata.json`
  - the keys in `data/maps/minimap.json:5` and `data/maps/bake_config.json:31`
  - the compares in `ui/map/minimap.gd` (11), `core/map/map_state.gd` (6), `core/map/map_bake.gd` (5) and `gravelight/ui/mark_ping.gd` (5)
- **Functions and consts:** `launch_gravelight` and `GRAVELIGHT_MENU` (`ui/main_menu.gd`); `Settings.pull_from_gravelight` and `_push_gravelight` (`core/settings.gd`); `_gravelight` (`core/dev_console.gd`); `ObjectiveSnapshot.gravelight()`.
- **The cutscene id `gravelight_one`:** 40 uses (cutscenes_lazarus.json, cinema_direction.json, mocap shots, the dev launcher, tests). It is also saved; see the save format below.
- **Environment variables in the voice tools:** `GRAVELIGHT_WHISPER_PY`, `GRAVELIGHT_WHISPER_MODEL`, `GRAVELIGHT_WHISPER_DEVICE` and `GRAVELIGHT_SKIP_WHISPER`. `tools/migrate_gravelight.py` uses `GRAVELIGHT_MIGRATE_SRC`.
- **Test names:** `test_gravelight_floors_match_the_brief` and `test_every_gravelight_row_names_its_source_and_its_file_exists`.
- **A node name:** "GravelightOne" in `data/look/_materials.json:95` (`skip_nodes`).

### Save keys and `user://` files
- `user://gravelight_profile.json` (`profile_save.gd:7`), with `.bak1..3` (`:11`) and `.pre_import` (`:455`). It holds rank, unlocks, cosmetics, the store wallet and intel.
- `user://gravelight_settings.cfg` (`gravelight/autoload/settings.gd:5`).
- Exports, `user://exports/gravelight_profile_<date>.json`, which carry the key `gravelight_profile_export` inside (`profile_save.gd:13`, `:339-342`).
- The `"gravelight"` section of the core profile, `user://profile.json` (`core/save_profile.gd:27`).
- The profile's `cutscenes_seen` list stores `"gravelight_one"` (see `gravelight/tests/fixtures/profile_v3.json:73`).
- **Settings keys:** none contain it.

### Supabase
- No table, column, function or channel name contains it. The 6 lines in `supabase/` (`README.md`, migrations 0003 and 0004) name `data/gravelight/*.json` in comments.

### Launcher, export presets, launch scripts
- `launcher/package.json:21`, the appId `dev.gravelight.claudezombies.launcher`. Players never see it. **Keep it:** a new appId makes Windows treat the launcher as a new app, giving a second install and a stale uninstall entry.
- `launcher/config.json:26`, mainScene `res://gravelight/ui/main_menu.tscn`. Also `launcher/README.md:23` and `Play.bat:12`.
- `export_presets.cfg`: the exclude filters name `gravelight/tests/*` and `gravelight/tools_src/*` (lines 11, 74, 125, 168). The icon paths are at `:43` and `:190`.

### Licence and source text ("made for GRAVELIGHT")
- **The template:**
  - `tools_src/blender/world/wo_lib.py:515` ("This model was made for GRAVELIGHT by the project itself ...") and `:521` ("Author: GRAVELIGHT (generated by ...)")
  - `tools_src/blender/world/kranich_shell.py:1111`, `:1114`
  - `tools/c47/build_c47.py:1072`, `:1076`, `:1139`, `:1173`
- **Other scripts that write it:**
  - `tools/wonder_register.py:51`, `:55`, `:115`
  - `tools/gen_card_art.py:33`, `:39`, `:40`
  - `tools/mocap/mocap.py:199`
  - `gravelight/tools_src/gen_audio_{duesen,flak,hangar,jet,totenvogel}.py`
  - `tools/migrate_gravelight.py`
  - `tools_src/blender/wonder/wonder_lib.py:832` also writes "GRAVELIGHT wonder_lib.py" into each wonder GLB's `generator` field.
- **The generated files:** "made for GRAVELIGHT" is in 37 files. In all, 66 `LICENSE.txt` and 74 `SOURCE.txt` files name it: 120 under `assets/`, 19 under `gravelight/audio/` and 1 in `launcher/media/`. The 4 Google font `SOURCE.txt` "Game use: the GRAVELIGHT ..." lines are ours to edit.
- **None of it is shown in game.** The Credits read `data/credits_art.json`, which has no hits. The C-47 credit line is empty for our stand-in (`c47_art.gd:404-412`).
- After any edit, run `python -I tools/assets_manifest.py --check`.

### Comments, notes, tools
- **Game code comments:** 358 lines in 255 files (`.gd` and shaders).
- **Data `_doc` and note fields that use the word itself (not a path): 31.**
  - Nine name the mode: `data/settings_defaults.json`, `data/gravelight/ui.json`, `data/maps/marks.json` (2), `data/maps/bake_config.json`, `data/voice/cast.json` (3) and `data/voice/fx.json`.
  - The rest name the plane: capture cams, the C-47 files, `pilot.json`, `materials.json`, `props_library.json`, `routes_map00.json`, `cc0_assets.json`, `voice_cast.json`, `data/look/map00_crossroads.json`.
  - Another 172 `_doc` fields only cite paths.
- **Tools and tests:**
  - tool `.gd`: 1,479 lines in 379 files
  - `.py`: 481 lines in 109 files
  - `.sh`: 67 lines in 38 files
  - tool `.tscn`: 314 lines
  - tests: 843 lines
- **Voice-actor material.** `data/voice/cast.json:913`, `:930` and `:947` name "Bolt (Gravelight cameo)", "Sprocket (Gravelight cameo)" and "Vendelin (Gravelight cameo)". Only the voice tools read this file. The names reach the recording sheets `voice_scripts/slot_{blt,spr,ven}/*.csv` and `voice_scripts/COUNTS.txt`, which actors see and players don't.
- **The dev launcher** (`DevLauncher.bat`, not reachable from the game): `ui/dev_launcher.gd:77` and `:89` have "GRAVELIGHT ONE" in two button labels.
- **Trailer tooling:** `tools/trailer/cards.py:33` defaults to `word="GRAVELIGHT"`; also `tools/trailer/readme.py:38`.

### What a rename must touch together, and what breaks
1. **Player-visible fixes (now).**
   - Edit the 1a strings and `docs/JINGLES.md:131`, then rerun `build_perk_lore.py`.
   - Re-cut the 3 trailers' end cards the way 7558a9925 did.
   - Change `cards.py`'s default word and the bot prompts.
   - Nothing breaks.
2. **Save format (one commit, with a migration).** This covers the profile file (with its backups and `.pre_import`), the settings file, the core profile key, the export key and the `gravelight_one` id in `cutscenes_seen`.
   - Without a migration every player starts over: rank, unlocks, cosmetics, wallet and settings are gone, and the gallery forgets Gravelight One.
   - The migration should read the old name when the new one is missing, write the new one, and keep importing old exports.
   - The headless guard (T-389, `profile_save.gd:22`, `:68`, `:519`) compares against `PATH`, so it follows the change.
   - The owner's notes still name the old file: `owner_last_own_save.json`, `docs/NOT_DONE.md` item 5 and `morning/NEEDS_DEVIN.md:39`.
3. **Mode id (one commit).** This covers `Game.Mode.GRAVELIGHT`, the `"gravelight"` strings in code, the 7 `mapdata.json` files, `minimap.json` and `bake_config.json`.
   - The id is not saved and not sent over the network (`gravelight/net` was searched).
   - If code and data disagree, nothing errors. The minimap and pings quietly take the Bolt & Sprocket look (`minimap.gd`: `game == "gravelight"` else HOLO).
4. **Folders (last, the biggest).**
   - Moving `gravelight/` means changing every `res://gravelight/` line above. Moving `data/gravelight/` means every `res://data/gravelight/` line plus the Python `os.path.join(ROOT, "data", "gravelight")` calls.
   - In the same commit: `project.godot` (20 autoloads), `export_presets.cfg` (the icons, and the exclude filters, or tests and tools ship in the build), `Play.bat` and `launcher/config.json`.
   - **Launchers already installed have the old mainScene built in.** Put `mainScene` in `launcher/feed.json` in the same commit (the feed overrides it, per `config.json`'s `_comment`). Otherwise PLAY opens nothing.
   - `.tscn` `uid://` references survive a move made inside the Godot editor. JSON and GDScript string paths don't.
   - Every checkout needs a full reimport: `.godot/` and the 4,193 untracked `.import` sidecars hold the old paths.
   - Players get the move with their next launcher update (a git pull).
5. **Optional:** the GL prefix of the autoloads (5,506 lines).

---

## 3. Docs

### Counts
- `docs/` Markdown: 2,265 lines in 247 files. Across all Markdown, 617 hits are the word itself; 2,282 are in paths or names.
- The biggest single file is `docs/DECISIONS.md` (229 lines). It is history; leave it.
- `docs/` folders by lines:
  - `u25/`: 387 (39 files; 182 of the lines are logs)
  - `gravelight/`: 313 (22)
  - `work_orders/`: 134 (22)
  - `u27/`: 114
  - `u29/`: 85
  - `u30/`: 69
- Non-Markdown under `docs/` is all generated: `docs/captures/` (242 lines of JSON, logs and txt) and `docs/u25/` logs (182 lines).
- Markdown outside `docs/`: 64 lines in 8 files. These are `CLAUDE.md`, `PROGRESS.md`, `README.md`, `gravelight/tools_src/README.md`, `launcher/README.md`, `morning/MORNING_REPORT.md`, `morning/NEEDS_DEVIN.md` and `supabase/README.md`.
- UPDATE 36's own docs (`docs/u36/`) use it only in paths. This file adds its own hits.

### Doc titles (first heading) that still say Gravelight: 32
- **Already done by T-140** ("CLAUDE ZOMBIES (code name GRAVELIGHT)"): `docs/gravelight/GDD_GRAVELIGHT.md` and `docs/gravelight/UI_KIT.md`.
- **The owner's work-order copies; leave as written:** `docs/work_orders/ULTIMATE_PROMPT.md`, `ULTIMATE_PROMPT_V2.md`, `ULTIMATE_PROMPT_V3_BOSSES.md` and `UPDATE_12_LOOK_AND_CUTSCENES.md` (that title names the plane).
- **Project instructions:** `CLAUDE.md`, "# CLAUDE.md — TERMS & CONDITIONS (GRAVELIGHT + Bolt & Sprocket), Godot 4.7.2".
- **To retitle (25):**
  - `docs/`: `ART_BIBLE.md`, `BOT_AI.md`, `BRIEF.md` (same heading as `ULTIMATE_PROMPT.md`, so it may be the owner's text), `CHARACTER_PIPELINE.md`, `HOMAGE_BOSSES.md`, `MAP3_MORGENROT.md`, `MAP4_FERNFLUG.md`, `PLAYTEST_GL_MAP0.md`
  - `docs/gravelight/`: `BOTS.md`, `CANON_GRAVELIGHT_NAMES.md`, `CHARACTERS.md`, `EASTER_EGGS.md`, `ECONOMY.md`, `ENEMIES.md`, `JINGLES.md`, `LORE.md`, `MAPS.md`, `MULTIPLAYER_PROGRESSION.md`, `OBJECTIVES.md`, `PERFORMANCE.md`, `PERKS_LORE.md`, `PROGRESSION.md`, `VFX.md`, `VO_SCRIPT.md`, `WEAPONS.md`
