# UPDATE 40 audit: tests, smokes, performance budget, web build, trailers, wiki, reports, voice bake

Read-only audit of worktree `.wt/u40-00` (branch `u40-00`, tip `cfb03e510`). Nothing was run (no Godot, no tests).
Paths are relative to the checkout root. "Not verified" marks anything not read in this tree.

## 1. Files read (path, lines)

| File | Lines | Read |
|---|---|---|
| docs/work_orders/UPDATE_40.md | 196 | whole (untracked `??` in this worktree) |
| .gutconfig.json / run_tests.sh | 10 / 9 | whole |
| tools/run_smokes.sh / tools/u39_smokes.py | 38 / 78 | whole |
| gravelight/tools_src/check_scripts.gd / tools_src/check_scripts.gd | 35 / 35 | whole (diffed) |
| tools/env.sh / tools/wt_import_copy.sh / tools/wsl_godot.sh | 39 / 24 / 33 | whole |
| tools/capture.sh / tools/wsl_capture.sh / tools_src/capture.gd | 9 / 19 / 680 | whole / whole / 1-40 |
| data/gravelight/capture_cams.json | 19695 | structure only (`_doc`, `sets`) |
| docs/PERFORMANCE.md / docs/gravelight/PERFORMANCE.md | 195 / 81 | whole |
| docs/PERF_BASELINE.md / docs/PERF_RESULTS.md / docs/BLOCKED.md | 298 / 454 / - | 1-30 / 1-40 / top |
| tools/perf_census.sh, wsl_perf.sh, bot_perf.sh, hitch_probe.sh, ai_soak.sh, ads_check.sh, u25_soak.sh | 17, 31, 52, 28, 18, 24, 23 | whole |
| gravelight/tools_src/perf_marks.gd / tools_src/ai_soak.gd | 1583 / 1270 | 1-120 / grep of flags and metrics |
| tools/web_build.py / build_web.sh / deploy_web.sh / serve_web.py / serve_web.sh / test_web_reels.py | 149 / 58 / 24 / 43 / 10 / 44 | whole |
| tools_src/web_pack_lists.gd | 463 | whole |
| export_presets.cfg | 224 | the preset headers and filters |
| gravelight/autoload/map_packs.gd / gravelight/world/web_profile.gd | 288 / 169 | 1-170, 228-245 / 1-60 |
| web/vercel.json, web/middleware.js, docs/ONLINE.md | - | whole, 1-30, 262-312 |
| tools/trailer/one_front.py / record.sh / make_trailers.py / ethan_reel.py | 195 / 42 / - / - | whole / whole / 1-30 / 1-22 |
| gravelight/tools_src/clip_trailer.gd, smoke_front_bomber.gd (`_film`) | - | 1-25, 60-100 + 179-201 |
| launcher/feed.json / launcher/tests/check.js / launcher/README.md | 600 / 647 / 136 | 1-60 + parsed / 1-330, 549-617 / grep |
| launcher/main.js, package.json, src/playtime.js | - / - / 21 | 10-22, the build block, whole |
| docs/u39/wiki.md | 73 | whole |
| morning/MORNING_REPORT.md / morning/NEEDS_DEVIN.md | 702 / 380 | 1-48 + headings / 1-40 + headings |
| docs/VOICES.md / docs/VOICE_ACTING.md / docs/MOCAP_GUIDE.md | 246 / 77 / - | whole / whole / 90-102 |
| tools/voice.sh / tools/mocap.sh / tools/mocap/lipsync.py | 38 / 28 / 289 | whole / whole / 1-60 |
| gravelight/tools_src/gen_vo.py / tools/voice/add_variants.py / tools/voice/eleven.py | 1189 / 219 / 1369 | 1-75 / 1-60 / grep |
| gravelight/tests/unit/test_u11_egg_guard.gd / gravelight/tools_src/egg_guard.gd / egg_guard_snapshot.gd | 23 / 60 / 12 | whole |
| gravelight/tests/unit/test_license_gate.gd / test_u28_profile_guard.gd / test_vo.gd | 191 / 36 / - | whole / whole / 85-118 |
| gravelight/autoload/profile_save.gd | 2317 | outline + 16-30, 70-82, 550-566, 1440-1460 |
| gravelight/tools_src/smoke_evac_online.gd, smoke_claim_online.gd, smoke_front_online.gd, smoke_front_shortcuts.gd | 354, 32, 81, 99 | outline + 1-48, 71-90 / whole / 1-60 / 1-80 |
| gravelight/ui/main_menu.gd / gravelight/ui/front_practice.gd / Play.bat / DevLauncher.bat | 585 / 128 / 9 / 14 | 340-400 / 1-60 / whole / whole |
| PROGRESS.md | - | 1-30 |

## 2. What exists today

### Unit tests (GUT 9.6)
- Config `.gutconfig.json:2-8`: dirs `res://tests/unit/` and `res://gravelight/tests/unit/`, subdirs on, prefix `test_`, suffix `.gd`.
- 404 `test_*.gd` files under `gravelight/tests/unit`, 2 under `tests/unit` (counted). Last reported full run: "All 3,966 GUT tests passed" (`morning/MORNING_REPORT.md:13`); the count on this tip is not verified.
- `run_tests.sh:9`: 900 s timeout, no `--audio-driver Dummy` flag (CLAUDE.md's command adds it).
- Two more unit files sit outside the config: `tools/tests/test_interactable_facing.gd`, `tools/tests/test_story_prop_mounts.gd` (not in `.gutconfig.json` dirs).
- pytest suites: `tests/voice/` (7 files, run by `tools/voice.sh test`, `tools/voice.sh:33`), `tests/mocap/test_mocap_pipeline.py` (`tools/mocap.sh test`).
- Launcher: `npm run check` = `node tests/check.js && node --test tests/graphics.js tests/playtime.js` (`launcher/package.json:11`).

### Named guards
| Guard | File | What it pins |
|---|---|---|
| Egg guard | `gravelight/tests/unit/test_u11_egg_guard.gd` (one test, `test_every_quest_file_matches_the_snapshot`) | Digest of every `data/gravelight/quests/*.json` (one hash per file, per top-level key, per step id) plus a reduced `bell_ritual.json` hash, against `gravelight/tests/fixtures/u11_egg_guard.json` (`egg_guard.gd:9-10, 33-60`). Keys starting `_` are ignored (`egg_guard.gd:17`). Fails on any added or removed quest file (`test_u11_egg_guard.gd:13`), any changed part, any new part (`:23`). |
| Snapshot writer | `gravelight/tools_src/egg_guard_snapshot.gd` | Rewrites the whole fixture from `digest_all()` (`:7-9`). |
| Licence gate | `gravelight/tests/unit/test_license_gate.gd` (4 tests) | Every file under `res://assets` (except `assets/user_supplied`, minus its `cutscenes`) needs `LICENSE.txt` + `SOURCE.txt` in its folder or above, an allowed `License:` line (`:15-26`), no forbidden term (`:27`). `assets/third_party/<source>/<kebab-id>/` layout with a fixed source list (`:161-162`). |
| Asset manifest | `gravelight/tests/unit/test_assets_manifest.gd` (171 lines, not read) | Paired with `python -I tools/assets_manifest.py --check` (CLAUDE.md). |
| Profile guard | `gravelight/tests/unit/test_u28_profile_guard.gd` | A headless run never starts on or saves to `user://gravelight_profile.json`. |
| VO coverage | `gravelight/tests/unit/test_vo.gd:89-118` | Every id in `lines.json` (and each exchange part `<id>_p<n>`) is in `audio_manifest.json` `files` with a real file, or in `missing` with a reason. |

Fixture today: `map00_radio.json` has 9 parts, steps `s1_notes`, `s2_tune` only (read from the fixture and the quest file; top-level keys `id, display_name, map, version, _story, bot_knowledge, steps, on_complete`).

### Smokes
- A smoke is `gravelight/tools_src/smoke_<name>.tscn` (a Node with the script, e.g. `smoke_claim_online.tscn`) found by glob (`tools/run_smokes.sh:18`). 233 exist.
- `run_smokes.sh`: args `[log_dir] [name_filter] [feel_preset]`; 1200 s wall each (3900 s for `smoke_letzte_fahrt`, `:28-29`); a fail is exit code != 0 or any `SCRIPT ERROR` line (`:35`); the RESULT line is only printed, never parsed (`:34-36`). It passes no user args except `--feel` (`:14, 30`). No `--fixed-fps`.
- `tools/u39_smokes.py`: only `smoke_bell_*` and `smoke_front_*` (`:37-38`); stricter (exit 0 and `PASS` in the last RESULT line and no `SCRIPT ERROR` / `Parse Error`, `:66-68`); waits for 10 GB free RAM (15 GB for `*_online`, `:50`); `--fixed-fps 60` for non-network cases (`:54-55`); a port per network case (`:57-58`); writes `.smoke_logs/<label>/summary.json`.
- Two-peer base: `gravelight/tools_src/smoke_evac_online.gd`. Host starts a second headless Godot (`OS.create_process`, `:81-83`), each role gets its own profile `user://_qa_crossonline_<port>_<role>.json` (`:38-39`), overridable hooks `_host_tick`, `_client_tick`, helpers `_goto`, `_fail`, `_host_report`, `_client_finish`, `_qa_send`. `smoke_claim_online.gd` (32 lines) and `smoke_front_online.gd` extend it.
- Smokes that already touch this update's ground: `smoke_store`, `smoke_friends` (mock friends service), `smoke_lobby`, `smoke_webrtc`, `smoke_coop`, `smoke_coop_perks`, `smoke_customize`, `smoke_card`, `smoke_weapon_locker`, `smoke_weapon_bar`, `smoke_playtime`, `smoke_menus`, `smoke_menus_pad`, `smoke_range_sandbox`, `smoke_jet_weapons(_online)`, `smoke_sherman`, `smoke_ee_bots`, `smoke_egg_mode`, `smoke_front_shortcuts`, `smoke_launcher`.
- Known failing before this update: `smoke_totenvogel` (`docs/NOT_DONE.md:49`); `smoke_map01_systems` and `smoke_marks` (`PROGRESS.md:97`, an old note; current state not verified).

### Script check
- `gravelight/tools_src/check_scripts.gd:6-8` walks: `gravelight/autoload, player, weapons, enemies, world, ui, maps, tests, net, bots, tools_src` and `res://tests`. **It does not walk `res://gravelight/progression`, `res://ui`, `res://core` or `res://tools_src`.**
- `tools_src/check_scripts.gd:5-6` walks all of `res://core, res://gravelight, res://fineprint, res://ui, res://tests, res://tools_src`.

### Soaks
- `tools/ai_soak.sh` -> `res://tools_src/ai_soak.tscn` at `--fixed-fps 60`. Scenarios `player3, bots3, cousins, kaltenbrunn, totenhafen, ee_full, botmode, fernflug` (`tools_src/ai_soak.gd:267`). `ee_full` ends on `QuestManager.is_complete(&"map00_radio")` (`:488`); `--until-egg` prints EGG lines and EGG RATE (`tools/ai_soak.sh:10`). Metrics include rounds, downs, `scrip_per_round`, `p1_scrip_per_round` (`ai_soak.gd:797-800`). `--give=thompson,ironhide_stout` kits the player (`:132`). The soak always starts from `ProfileSave.new_profile()` at `user://_ai_soak_profile.json` (`:307-308`).
- Before/after pattern: `tools/u25_soak.sh <label>` (3 scenarios x 3 seeds, capped at round 12) and `tools/u25_soak_table.py`.
- `tools/ads_check.sh` -> `gravelight/tools_src/ads_check.tscn`; `--fovs=65,80,110`, `--feels=`, `--u25`, `--headless` (numbers only), exit code = misaligned weapons.

### Performance
| Item | Value | Evidence |
|---|---|---|
| Min spec | Iris Xe or Radeon 680M, 1920x1080, 16 GB | `docs/PERFORMANCE.md:8-9` |
| Desktop target | Low preset, 60 FPS, 24 zombies + 3 bots + companions, round 15, every map | `:15` |
| Browser target | `web` preset, 30+ FPS, same load | `:16` |
| Zone budgets (C4) | 2500 draw calls in view, 6 shadowed lights per zone, 400k triangles desktop / 200k browser | `:18-19` |
| Web size targets | under 150 MB to reach the menu, each pack <= 70 MB | `:51` |
| Last measured web sizes | engine 37.7, main pack 97.8, menu total 135.8 MB (2026-11-01) | `:53-58` |

- No per-system millisecond budget table exists in `docs/PERFORMANCE.md`: the "frame budget" is the FPS targets plus the C4 counts.
- Known misses already on record: map00 and map02 are over the C4 browser budget (`:109-112`, `:192-195`); the 60 FPS floor is unverified and 1,199 of 3,900 frames exceeded 16.7 ms in the last three-bot run (`docs/BLOCKED.md`, item 4.7); no Iris Xe laptop has ever been measured (`docs/ONLINE.md:272`).
- Tools: `gravelight/tools_src/perf_marks.tscn` (`--map=`, `--preset=low|medium|high|web`, `--breakdown`, `--probe`, `--hitch`, `--bots=N`, `--round=N`, `--live`, `--zombies=N`, `--flip=`, `--ab=`, `--seed=`; `perf_marks.gd:1-73`); `tools/perf_census.sh [maps] [preset]` (headless, logs to `.smoke_logs/u09/census`); `tools/wsl_perf.sh [maps] [presets]` (WSL Xvfb, `web` = opengl3, else vulkan); `tools/bot_perf.sh <tag>` + `tools/bot_perf_table.py`; `tools/hitch_probe.sh <tag>`; `python -I tools/audit/pass_bench.py` + `perf_report.py` (the four-seat matrix behind `docs/PERF_BASELINE.md`).
- Perf unit tests: `test_movement_perf.gd`, `test_t237_bot_perf.gd`, `test_t283_zombie_perf.gd`, `test_u27b_perf.gd`, `test_web_profile.gd` (9 tests, incl. `test_map_packs_on_the_desktop`, `test_both_front_starts_share_the_game_and_must_mount_both_maps`).

### Web build
- `tools/build_web.sh`: archive reels, then `tools_src/web_pack_lists.gd` -> `build/web_lists.json`, then `tools/web_build.py presets` writes a temporary `export_presets.cfg` (the committed file is copied aside and restored by a trap, `build_web.sh:38-42, 53`), exports "Web Main" and one "Web Pack <name>" each, then `web_build.py finish` hashes names, writes `packs/manifest.json`, prints the size table (`web_build.py:127-139`, target line `:131`).
- `export_presets.cfg:66-74` "Web": feature `gl_web`, `include_filter="*.ogv"`, excludes `tools_src/*, gravelight/tools_src/*, tests/*, gravelight/tests/*, docs/*, morning/*, voice_inbox/*, voice_scripts/*, tools/*, addons/gut/*, addons/gl_web_export/*, assets/user_supplied/*, web/*, build/*`. Single-threaded template (`:94`), shell `res://web/shell.html` (`:98`). The desktop presets do not exclude `gravelight/tools_src/*` (`:11, :125, :168`).
- Pack rules (`tools_src/web_pack_lists.gd`): map packs from each map scene's dependency closure (`MAPS`, `:15-23`); a file named by path or uid in any script or data file stays in the main pack (`:136-142`); `.gd`, `.json`, `.cfg` never leave the main pack (`:61`); the deferred game packs take everything under `GAME_DIRS` (`:34-37`: VO, polyhaven, ambientcg, sketchfab, opengameart, `assets/ours/wonder`, `assets/ours/world`, `assets/ours/arms`, people, human_base) and the audio dirs, unless the start-up closure (`STARTUP_SCENES` `:53-54` plus every autoload) or the menu needs it; chunks of 60 MB source (`:57`). `assets/ours/weapons` is not in `GAME_DIRS`.
- Runtime: `MapPacks` autoload (`gravelight/autoload/map_packs.gd`), `ensure(map_or_scene)` (`:110`), `pending()` (`:79`), signals `progress`, `pack_ready`; game packs mount in the background after the menu is up (`:142-148`). `--packs-from=<dir>` and `--packs-selftest` are the desktop test of a web build (`:40-44, 51-68`; command in `tools/serve_web.sh:6`).
- `WebProfile.apply(root)` (`gravelight/world/web_profile.gd:29`) and `addons/gl_web_export` (1024 px texture cap at export).
- Tests: `test_web_profile.gd`, `tools/test_web_reels.py <godot>` (pack boundary, on a tiny throwaway project). No smoke runs the real web export. No browser test exists.
- Web-only branches in menu code: `main_menu.gd:79, 380, 389, 575` (`OS.has_feature("web")`), so Play.bat shortcuts never show on the web.

### Trailers
- Latest recipe (T-490, `tools/trailer/one_front.py`): rendered smokes run with `-- --film` at fixed 60 Hz, 1280x720, and write JPG frames at 24 fps to `.smoke_logs/film/<tag>/NNNN.jpg` (`:1-5`; e.g. `smoke_front_bomber.gd:85-89, 179-201`, which refuses headless at `:184`). The script draws cards and captions (`compose`, `:114-149`), builds an original score from game sounds (`score`, `:37-92`), and encodes 24 s (`LENGTH = 4 + 4 * len(SHOTS)`, `:32`) to `launcher/media/merge/T-490.mp4` (must be under 15 MB, `:179`), a vertical cut to `build/trailers/merge/` (not shipped) and a 960x540 cover `launcher/assets/news/merge_T-490.jpg` (`:21-23, 190`). Needs numpy, scipy, Pillow, ffmpeg.
- Older recipe (T-285): `gravelight/tools_src/clip_trailer.tscn` + `trailer_shots.json`, recorded by `tools/trailer/record.sh <run>` under WSL Xvfb (refuses if another Xvfb runs or under 8 GB free, `:13-21`), cut by `tools/trailer/make_trailers.py`.
- Shipping: a `news[]` item with `"type": "video"` and `video {src: "repo:launcher/media/...mp4", label, duration}` in `launcher/feed.json` (`:4-22` is One Front); `.gitattributes:63` sends `launcher/media/**/*.mp4` to LFS; paperwork lines in `launcher/media/SOURCE.txt:28`, `launcher/media/merge/SOURCE.txt`, `launcher/assets/news/SOURCE.txt:46`.
- Pinned in `launcher/tests/check.js`: first stable item id `one-front` (`:132`); the first 11 ids in order (`:222`); `launcher/assets/news` under 6 MB total (`:161`); every JPEG 16:9 (`:158`); the bundled trailer test (`:593-617`) expects `trailers[0].id == 'one-front'`, duration `0:24`, `package.json` `extraResources[0]` = `media/merge/T-490.mp4` (`launcher/package.json:26`), and `launcher/main.js:16` `FEATURE = 'launcher/media/merge/T-490.mp4'`; posters of `last-call` and `one-front` exactly 960x540 and videos at most 15 MB (`:600-606`).

### The wiki
- There is no wiki site and no launcher wiki: `docs/NOT_DONE.md:14` (UPDATE 24 never ran), `morning/NEEDS_DEVIN.md:105`. `docs/site` does not exist.
- "The wiki" is one player-facing Markdown file per update: `docs/u25/wiki_controls.md`, `docs/u27/wiki.md`, `docs/u27b/wiki.md`, `docs/u39/wiki.md` (73 lines: plain second-person text, tables, a Play.bat section at `:65-73`). Worker notes carry a `## Wiki` section the lead lifts (`docs/u27/WORKER_RULES.md:37`).

### Reports
- `morning/MORNING_REPORT.md`: newest section on top under a `# <title> | <date>` heading, short paragraphs, links into docs, older sections kept below (`:1-15`).
- `morning/NEEDS_DEVIN.md`: `# NEEDS DEVIN`, then a `## <update> | <topic>` section on top (`:3`); older sections use `- [ ]` / `- [x]` checklists (`:25-31`). `tools/voice.sh plan` rewrites the `## UPDATE 11: ElevenLabs` section unless `--no-write` (`docs/VOICES.md:157-158`, `NEEDS_DEVIN.md:249`).

### Play.bat
- `Play.bat:9` starts `res://gravelight/ui/main_menu.tscn -- --one-front`. `main_menu.gd:79` turns that into `_shortcuts`; the "One Front" column rows are built in `column_rows` (`main_menu.gd:352-361`): Play, Bell boss gallery, Joined map (Inn), Joined map (Kaltenbrunn), Tank test, Air travel test, Main menu, Quit. Sub-columns come from `FrontPractice.LESSONS` (`front_practice.gd:5-19`) and launch through `FrontPractice.launch` (`:31-40`), which marks the match practice (`ProfileSave.mark_practice()`, `:49`).
- `DevLauncher.bat` opens `res://ui/dev_launcher.tscn` (the older button wall; `smoke_launcher` covers it).

### Voice bake and lip-sync
| Step | Command | Needs |
|---|---|---|
| 1. Add lines | edit `data/gravelight/vo/lines.json` (5,950 ids; row `{speaker, category, text}`), or `python -I tools/voice/add_variants.py <writer files> [--banter=<file>] [--dry-run]` (tags limited to `ALLOWED_TAGS`, no parentheses, forbidden names, `add_variants.py:28-40`) | nothing |
| 2. Bake | `tools/voice.sh bake --ids=A,B [--limit-chars=N] [--dry-run]` or `python gravelight/tools_src/gen_vo.py [--only=..]` (ElevenLabs first, then Kokoro / OneCore) | `ELEVENLABS_API_KEY` in the environment or the git-ignored `.env.local` of this or the main checkout (`tools/voice/eleven.py:25, 192-198`); quota (Creator plan, 131,000 chars a month, `docs/VOICES.md:191`); ffmpeg; `tools/venv` |
| 3. Lip-sync | `tools/mocap.sh lipsync --ids=A,B` (or `--all`) -> `data/gravelight/vo/lipsync/<ID>.json` `{id, duration, source, cues}` (5,755 files today) | Rhubarb 1.14.0 fetched from GitHub into `tools/dl_rhubarb/` at run time (`tools/mocap/lipsync.py:10-11, 37`); falls back to loudness cues if it cannot be fetched |
| 4. Import | `tools/voice.sh reimport` (headless editor pass) | Godot |
| 5. Check | `tools/voice.sh test`, GUT `test_vo.gd`, `test_vo_human.gd`, `test_vo_rooms.gd`, `test_vo_speech.gd`, `test_vo_voices.gd`, `test_vo_maps.gd` | pytest |

- All 6,693 manifest rows are `source: ai_eleven`; 86 ids sit in `missing` with reasons (read from `data/gravelight/vo/audio_manifest.json`).
- Without a key: `tools/voice.sh bake` prints the setup step and bakes nothing (`docs/VOICES.md:19-20`). Kokoro covers only DUT PEG DEA WRN JAK and is Windows-only with OneCore (`gen_vo.py:11-19, 49`).
- A new speaker needs a `data/voice/cast.json` entry (pytest `test_every_line_has_a_voice_or_a_reason`) and, if it has a channel in `data/voice/fx.json`, a `dry_speakers` entry (`docs/VOICES.md:243-244`). Every line id must be unambiguous when spoken (`tests/voice/test_voicelib.py:24`).
- Subtitles and lip flap need no data beyond the audio length (`docs/VOICE_ACTING.md:43-44`).

## 3. How it is wired

- Headless seam for saves: `ProfileSave._ready` moves a headless run to `HEADLESS_PATH = "user://_headless_profile.json"` (`profile_save.gd:22, 70-72`); `save_profile` refuses the real path headless (`:557-561`). Tests and smokes set their own `ProfileSave.path = "user://_qa_...json"` and `ProfileSave.profile = ProfileSave.new_profile()`.
- **A windowed run has no guard.** Windowed tools set the path by hand (`gravelight/tools_src/play_u27.gd:49`). `ProfileSave` reads no command-line profile switch (no `cmdline` use in the file).
- Practice seam: `ProfileSave.mark_practice()` (`profile_save.gd:1446`) stops a match reaching the profile; `mark_unpaid()` (`:1457`) stops Coupons only.
- Net authority in smokes: the two-peer base runs a real host and a real client process over ENet on 127.0.0.1; WebRTC and Supabase are mocked in process (`smoke_webrtc`, `smoke_friends`, `smoke_lobby` use `MockSignalServer`). No smoke talks to the live Supabase project.
- Worktree runs: `tools/env.sh:34-38` falls back to the main checkout's Godot; `tools/wt_import_copy.sh` must run once (`git lfs pull`, `.godot/imported`, sidecars) before any Godot pass.
- Rendered runs: `tools/wsl_godot.sh` (Linux Godot under WSL Xvfb, opengl3, 1800 s default); `tools/capture.sh` is the Windows off-screen form (`--position -4000,-4000`). The order approves off-screen rendered runs.
- Launcher: reads `launcher/feed.json` from the channel branch after a fetch (no rebuild for news); anything in `main.js`, `renderer/`, `package.json` needs a launcher rebuild (`launcher/README.md:125`). Hours played come from the real profile's `playtime_seconds` (`launcher/src/playtime.js:13`, IPC `getPlaytime` at `launcher/main.js:204`).

## 4. The work order against what exists

| Clause | Exists? | Evidence | What must be added |
|---|---|---|---|
| S10 full unit suite | yes | `.gutconfig.json`, `run_tests.sh` | New `test_u40_*.gd` files under `gravelight/tests/unit` |
| S10 every smoke | yes, 233 | `tools/run_smokes.sh:18` | A filtered U40 run plus one full pass at the finish; a list of smokes failing before U40 |
| S10 smoke: weapon level + attachment unlock | no | no such smoke in the list | `smoke_u40_weapon_level` |
| S10 smoke: attachment fitted and seen in a match | no | - | `smoke_u40_attachment_match` |
| S10 smoke: loadout applied at spawn | no | - | `smoke_u40_loadout_spawn` |
| S10 smoke: perk upgrade triggering | no (in-match tiers: `smoke_coop_perks`) | - | `smoke_u40_perk_upgrade` |
| S10 smoke: consumable used | no | - | `smoke_u40_consumable` |
| S10 smoke: stats written and read back | partly (`smoke_playtime`, `smoke_store`) | headers of both | `smoke_u40_stats` |
| S10 smoke: save migrated | unit only (`test_profile*.gd`, not read) | `profile_save.gd:221-308` | A v6 fixture profile and a migration test; a smoke that loads it from disk |
| S10 two-peer smoke, both players' progress recorded | base exists | `smoke_evac_online.gd:38-39, 81-83` | `smoke_u40_progress_online` extending it; both role profiles read back |
| S10 smoke: friends invite and join | partly | `smoke_friends` (336 lines), `smoke_lobby`, `smoke_webrtc` | Extend `smoke_friends` or add `smoke_u40_party` for the new party, block, mute, appear-offline rows |
| S10 smoke: vehicle loadout applied | no (`smoke_jet_weapons`, `smoke_sherman` exist) | - | `smoke_u40_vehicle_loadout` (touches U39's flight area: see Hazards) |
| S10 smoke: every new egg step | no | `smoke_ee_bots`, `ai_soak --scenario=ee_full` | One smoke per new step or one stepped smoke; the bot planner soak |
| S10 balance soak new vs max | tool exists, no profile input | `ai_soak.gd:307-308` | A `--profile=<file or new/max>` arg and a before/after table script |
| S10 perf on min-spec and web | tools exist; targets already missed on map00 | `docs/PERFORMANCE.md:15-19, 109-112` | Before/after `perf_marks` rows with U40 systems on and off; a menu-scene measurement for the gunsmith; web size table |
| S10 Supabase security pass | not in this area | - | See the net reader's note |
| A2 ads_check, every weapon, every sight, 3 FOVs | tool exists | `tools/ads_check.sh:5` | An `--attachments` or per-sight loop in `ads_check.tscn` (not verified that it can iterate sights) |
| S12 trailer 20 to 30 s | recipe exists | `tools/trailer/one_front.py` | `tools/trailer/service_record.py`, six `--film` hooks, feed item, cover, check.js pins |
| S12 Play.bat buttons (5) | column exists | `main_menu.gd:352-361` | Five rows; two scratch-profile launchers; a step-select page; `smoke_front_shortcuts` update |
| S12 MORNING_REPORT, NEEDS_DEVIN | yes | formats above | New top sections |
| Part B voice lines baked and lip-synced | pipeline exists | section 2 table | A key at run time, else `missing` rows and a NEEDS_DEVIN step |
| Part B egg guard for this egg only | guard exists | `test_u11_egg_guard.gd`, fixture | Replace only the `map00_radio.json` block of the fixture |
| Standing: wiki picks up everything new | convention only | `docs/u39/wiki.md` | `docs/u40/wiki.md` |
| Standing: licensed assets only | gate exists | `test_license_gate.gd` | `SOURCE.txt` + `LICENSE.txt` in each new asset folder, `python -I tools/assets_manifest.py`, `ASSETS.md` |
| A5 launcher shows hours and a short summary | hours yes | `launcher/src/playtime.js`, `renderer/app.js:452` | A summary field read from the profile; launcher rebuild is an owner step |

## 5. Extension points

| Need | Attach here | Why |
|---|---|---|
| New unit tests | `gravelight/tests/unit/test_u40_<area>.gd` | Picked up by `.gutconfig.json`; run one with `-gselect=test_u40_stats` |
| New smokes | `gravelight/tools_src/smoke_u40_<name>.gd` + `.tscn` | Found by the glob; `tools/run_smokes.sh .smoke_logs/u40 smoke_u40_` runs only these |
| A stricter U40 runner | Copy the pattern of `tools/u39_smokes.py` with the prefix list at `:37-38` widened to `smoke_u40_` | Memory guard, fixed fps, PASS parsing, `summary.json` |
| Two-peer progress smoke | `extends "res://gravelight/tools_src/smoke_evac_online.gd"`, override `_host_tick` / `_client_tick` | Per-role profile paths already set |
| Script check of new code | Add `"res://gravelight/progression"` (and `"res://ui"`) to `gravelight/tools_src/check_scripts.gd:6-8`, or run `res://tools_src/check_scripts.gd` | Today the documented check skips the folder UPDATE 40 mostly writes in |
| Balance soak | `tools_src/ai_soak.gd:307-308`: load a seeded profile when `--profile=` is given; reuse `scrip_per_round`, downs and rounds metrics; a `tools/u40_soak.sh` modelled on `tools/u25_soak.sh` | No new soak tool |
| Test profiles (max level, new player) | A generator writing `user://_qa_u40_max.json` / `_qa_u40_new.json`; the Play.bat rows set `ProfileSave.path` before loading | Same pattern as `play_u27.gd:49` |
| Play.bat rows | `main_menu.gd` `column_rows("One Front")`, appended after the existing six gameplay rows | `smoke_front_shortcuts.gd:42` presses `_links.get_child(i + 2)` for the two starts |
| Perf measurement | `perf_marks` `--ab=<name>` switches for U40 systems (stat recorder off, attachment visuals off) and `--flip=` for a same-load A/B | Existing convention (`--ab=t237_off`, `--flip=t281`) |
| Web: menu models | Keep gunsmith models out of `GAME_DIRS`, or gate the gunsmith on `MapPacks.pending()` | See decision 7.4 |
| Trailer | `tools/trailer/service_record.py` importing `font` from `ethan_reel` as `one_front.py:17` does; frames to `.smoke_logs/film/<tag>/` | Same cards, score and encode code |
| Feed | New first item in `launcher/feed.json` `news[]`; cover `launcher/assets/news/merge_T-<n>.jpg`; video `launcher/media/merge/T-<n>.mp4` | Matches T-442 and T-490 |
| Wiki | `docs/u40/wiki.md`, one `##` per menu page plus the egg | Same shape as `docs/u39/wiki.md` |
| Voice lines | `add_variants.py` writer files for squad lines; direct rows for the radio and quest lines | Numbering and checks are done by the tool |
| Unbaked lines | `data/gravelight/vo/audio_manifest.json` `missing` with a reason | Keeps `test_vo.gd:117` green without a key |

## 6. Hazards

1. **Egg guard fixture is shared with the bell egg.** `egg_guard_snapshot.gd` rewrites every block, including `bell_ritual.json` (`egg_guard.gd:52-59`), which UPDATE 39 owns and last changed in `f31a49223`. Run it, then keep only the `map00_radio.json` hunk; confirm no other block moved. A merge conflict in `gravelight/tests/fixtures/u11_egg_guard.json` is likely if UPDATE 39 touches the bell again.
2. **A new quest file fails the guard** (`test_u11_egg_guard.gd:13`, file count). Part B must extend `map00_radio.json` or add the new file to the fixture on purpose. Which file is "the main egg" is for the egg reader: only `map00_radio.json` (2 steps) belongs to map00 under `quests/`.
3. **`check_scripts` blind spot.** `gravelight/progression/*.gd` is not walked by the documented script check (`gravelight/tools_src/check_scripts.gd:6-8`). A parse error there passes the check.
4. **`run_smokes.sh` does not read RESULT.** A smoke that prints `RESULT FAIL` and exits 0 counts as passed (`:34-36`). New smokes must `quit(1)` on failure.
5. **The real profile in windowed runs.** The Play.bat test-profile buttons and any rendered trailer capture run with a window, where `ProfileSave` has no guard. Each must set `ProfileSave.path` to a `_qa_` file before anything loads or saves. The launcher reads the real file's `playtime_seconds` only.
6. **`tools/voice.sh plan` writes `morning/NEEDS_DEVIN.md`** unless `--no-write`.
7. **Voice bake needs a key and spends quota.** No key in this session means placeholders (Kokoro for the squad only) or `missing` rows. Rhubarb is a network download. Both go in NEEDS_DEVIN if they cannot run.
8. **Web main pack headroom.** The last measured menu total is 135.8 MB against 150 (`docs/PERFORMANCE.md:58`), measured 2026-11-01; today's size is not verified. `assets/ours/weapons` (12 MB on disk) stays in the main pack, so attachment models placed there add to the menu download. `.json` data always stays in the main pack (`web_pack_lists.gd:61`).
9. **Web: the menu before the game packs.** `assets/ours/arms` and `assets/ours/wonder` arrive with the game packs. A gunsmith opened in the first seconds on the web can find a model missing; `gravelight/weapons/arms.gd:41` already avoids caching a miss while `MapPacks.pending()`.
10. **Web: nothing under `gravelight/tools_src` ships** (`export_presets.cfg:74`). The gunsmith, service record, loadout and step-select scenes must live under `gravelight/ui` or `gravelight/progression`. Play.bat shortcuts are off on the web by design (`main_menu.gd:79`).
11. **`build_web.sh` swaps `export_presets.cfg` in place** during the build (`:38-42`). Never run it in a checkout another session is using; an interrupted run is restored by the trap, a killed one is not.
12. **Performance is already over budget on map00.** Any U40 per-frame cost (stat counters on every hit, attachment meshes on 4 players plus wall buys, perk upgrade effects) lands on the map that misses 60 FPS today. Stats must be counters flushed at round end, not per-frame writes.
13. **Launcher pins.** A U40 news item on top breaks `check.js:132`, `:222` and `:597-599` until updated. Changing the bundled feature also touches `launcher/main.js:16` and `launcher/package.json:26`, and only takes effect in a rebuilt launcher.
14. **UPDATE 39 files.** `gravelight/ui/main_menu.gd` and `Play.bat` were last changed by UPDATE 39 (`b23a91f92`); `smoke_front_shortcuts.gd` indexes the column's rows. The vehicle-loadout smoke and the jet-loadout trailer shot touch the flight code area the order says to leave for last (A7). `perk_layout.json` is read by `smoke_front_perks`: a perk-upgrade smoke should not edit it.
15. **WSL renders.** One software render at a time; `tools/trailer/record.sh:13-21` enforces it, `tools/wsl_godot.sh` does not.
16. **Untracked files in this worktree:** `docs/work_orders/UPDATE_40.md` is untracked. `addons/webrtc/lib/~libwebrtc_native.windows.template_debug.x86_64.dll` showed as untracked in one `git status` during this audit and was gone in the next: a Godot process was using this worktree at the time (not started by this reader). Never `git add -A`.
17. **T-numbers.** The highest in this tree is T-509 (`docs/DECISIONS.md:1662`); other branches may be higher (not verified).

## 7. "You decide" inputs

| # | Call | Options | Recommendation |
|---|---|---|---|
| 7.1 | Smoke naming and runner | (a) `smoke_u40_*` + `run_smokes.sh` filter; (b) also a `tools/u40_smokes.py` copy of the U39 runner | (b): it parses PASS and guards memory, which `run_smokes.sh` does not |
| 7.2 | Egg guard update | (a) run the snapshot tool and commit all; (b) run it and commit only the map00 block | (b): the order allows this one egg only |
| 7.3 | Bundled launcher trailer | (a) keep One Front as the bundled feature, U40 as a normal video item; (b) make U40 the bundled feature | (a): no launcher rebuild, three test lines to change instead of five files |
| 7.4 | Where attachment models live for the web | (a) `assets/ours/weapons/attachments` in the main pack; (b) a folder added to `GAME_DIRS` with the gunsmith waiting on `MapPacks.pending()` | (b): the menu total has about 14 MB of headroom and 1940s part sets will grow |
| 7.5 | Trailer capture method | (a) `--film` hooks in the new smokes (T-490 style); (b) `clip_trailer` + `trailer_shots.json` (T-285 style) | (a): menu screens (gunsmith, service record) are not map shots, and the smokes already stage them |
| 7.6 | Performance proof | (a) headless `perf_marks --probe` A/B on map00 low and web presets; (b) plus one `tools/wsl_perf.sh map00_crossroads web,low` draw-call row; (c) plus a rendered Windows run | (a)+(b): real FPS on min spec cannot be measured here; say so in the report |
| 7.7 | Balance soak size | (a) 3 seeds x 2 profiles to round 12; (b) to round 20 | (b) for map00 only: the rule is about past round 10, and `u25_soak_deep.sh` shows the longer form exists |
| 7.8 | Voice without a key | (a) Kokoro placeholders for squad lines; (b) `missing` rows, subtitles only | (a) for the squad, (b) for radio and NPC lines: matches UPDATE 36's handling (`NEEDS_DEVIN.md:28`) |
| 7.9 | Test-profile buttons | (a) fixed fixture JSON files in the repo; (b) generated at click time from the data tables | (b): a fixture goes stale when the level table changes |
| 7.10 | Launcher summary (A5) | (a) add a `summary` block to the profile and read it in `playtime.js`; (b) leave hours only and log it | (a) in code, with the rebuild as a NEEDS_DEVIN step |

## 8. Tests and smokes

Covering this area now: the guards in section 2; `test_web_profile.gd`; `tools/test_web_reels.py`; `launcher/tests/check.js` (feed, trailers, pins), `launcher/tests/playtime.js`; `tests/voice/*`; `test_vo*.gd`; `smoke_front_shortcuts` (Play.bat column), `smoke_launcher`; the perf unit tests.

New ones the order needs here:

| New test or smoke | Checks |
|---|---|
| `test_u40_egg_guard_scope.gd` (or an added case in the guard test) | Only the `map00_radio.json` block of the fixture differs from the pre-U40 fixture |
| `test_u40_classic_rules.gd` | With `classic_rules` true every Part A bonus resolves to its base value while stats and XP still record |
| `test_u40_no_real_money.gd` | No price in the new data tables names a currency other than XP, challenges or Coupons |
| `test_u40_profile_migration.gd` + a v6 fixture | v6 -> new version keeps every old key; a second migrate is a no-op |
| `test_u40_stat_limits.gd` | Impossible numbers are rejected |
| The eleven `smoke_u40_*` of section 4 | As listed in the order |
| `smoke_front_shortcuts` update | The five new rows exist; the two test-profile rows leave `ProfileSave.path` off the real file |
| `launcher/tests/check.js` update | New first id, new order list, the U40 trailer file and poster |
| `tools/u40_soak.sh` + table | Rounds reached, downs per round, Scrip per round, new vs max, before and after any pull-down |
| `ads_check` run | Every weapon x every sight x FOV 65 / 80 / 110, exit code 0 |
| Web checks | `tools/build_web.sh` size table under 150 MB and 70 MB a pack; `--packs-selftest`; `python tools/test_web_reels.py <godot>` |

## 9. Open questions for the lead

1. May `gravelight/tools_src/check_scripts.gd` gain `res://gravelight/progression` in its DIRS? It is a tool edit outside every feature section.
2. Is there an `ELEVENLABS_API_KEY` (or a main-checkout `.env.local`) available to this run? It decides 7.8.
3. Is a web build expected inside this update's run (several minutes, swaps `export_presets.cfg`), or only at the finish?
4. Should the U40 trailer replace One Front as `trailers[0]` if UPDATE 39's own merge is still pending when U40 merges? Both edit the same `check.js` lines.
5. The order says "Play.bat buttons"; the column is titled "One Front". Rename the column, or add a second "Service Record" column beside it?
6. Which smokes are accepted as failing before U40 (`smoke_totenvogel` is on record)? A baseline run of the full set on this tip would settle it before section A5 starts.
