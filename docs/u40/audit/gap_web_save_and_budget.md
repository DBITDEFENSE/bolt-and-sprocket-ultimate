# UPDATE 40 audit, gap 6: the web build's save, service and download cost, and a frame budget for the first map that can pass

Read-only. Checkout `.wt/u40-00`, branch `u40-00`, HEAD `769181ead` (equal to `master` when read; the critic's
`cfb03e510` is behind it, so line numbers here are the fast-forwarded ones). Nothing was run: no Godot, no build,
no browser, no network. Git was used read-only (`log`, `show`, `grep`, `blame`, and, outside the allowed verb list, twice
`ls-files` and once `status`: both read-only, reported here as a slip). Sizes are byte counts of files in this checkout (`find`, `du`). Paths are relative to the root.

Two kinds of statement, kept apart:
- **V** = read in this checkout, with path:line.
- **E** = how Godot 4.x's web platform or a browser behaves, from general knowledge. The engine source is not in this
  checkout and the web build has never been opened in a browser (`docs/NOT_DONE.md:109`), so every E is **not verified**.

## 1. Files read (path, lines)

| Path | Lines | Read |
|---|---|---|
| docs/work_orders/UPDATE_40.md | 196 | whole |
| docs/u40/audit/_critic.md | 586 | whole |
| docs/u40/audit/{profile_save, online_friends_supabase, tests_tooling_perf, polish_models_gallery, polish_audio_feedback, polish_menus_text, stats_after_action, store_coupons, menus_ui, weapon_models_ads}.md | - | the web, save, sync and budget passages |
| docs/PERFORMANCE.md | 195 | whole |
| docs/NOT_DONE.md | 130 | whole |
| docs/BLOCKED.md | 9 | whole |
| docs/ONLINE.md | 307 | 240-307 |
| docs/gravelight/UI_KIT.md | 123 | 95-123 |
| docs/u39/SECTION_7.md | 134 | whole |
| docs/u27/t370_soaks.md | - | 66-80 |
| docs/perf/t266_render_2026-11.md | - | 36-44, 112-122, 170-196 |
| docs/DECISIONS.md | - | T-139 (:662), T-150 (:678), T-483 (:1612) |
| tools_src/web_pack_lists.gd | 463 | whole |
| tools/build_web.sh, tools/web_build.py, tools/serve_web.sh, tools/deploy_web.sh, tools/wsl_perf.sh | 58, 149, 10, 24, 31 | whole |
| export_presets.cfg | 224 | whole |
| web/shell.html, web/vercel.json, web/middleware.js | 88, 43, 38 | whole |
| addons/gl_web_export/web_texture_cap.gd | 84 | whole |
| gravelight/autoload/map_packs.gd | 288 | whole |
| gravelight/world/web_profile.gd | 169 | whole |
| gravelight/tests/unit/test_web_profile.gd | 241 | 1-22, 186-241, test list |
| gravelight/ui/menu_model_view.gd | 312 | whole |
| gravelight/ui/armorers_bench_ui.gd | 499 | whole |
| gravelight/weapons/weapon_models.gd | 2643 | 1-80, cache lines by grep |
| gravelight/weapons/weapon_glb.gd | 705 | 48-113 |
| gravelight/autoload/profile_save.gd | 2317 | 1-200, 300-600 |
| gravelight/net/supabase_friends_backend.gd | 117 | whole |
| gravelight/net/friends_service.gd | 969 | 192-221, 306-322, grep |
| gravelight/autoload/settings.gd | 961 | 44-58, 581-616, 706-732, grep |
| gravelight/ui/main_menu.gd, gravelight/ui/menu_scene.gd | - | 372-392, 572-577; 118-124, 962-1012 |
| gravelight/tools_src/perf_marks.gd | 1583 | 1-75, 1107-1135, 1498-1530 |
| data/gravelight/online.json, data/gravelight/weapons/models.json | 14, - | whole (keys masked); `glb` rows |

## 2. What exists today (precise: classes, functions, signals, data keys with example values, profile keys, tests)

### 2.1 The web build (V)

| Piece | Fact | Evidence |
|---|---|---|
| Preset | "Web": feature `gl_web`, `include_filter="*.ogv"`, excludes `tools_src/*`, `gravelight/tools_src/*`, tests, docs, `addons/gut/*`, `assets/user_supplied/*`, `web/*`, `build/*`; no GDExtension, **no threads**; shell `res://web/shell.html`; PWA off | export_presets.cfg:66-75, :93-94, :98, :103 |
| Renderer | `rendering_method.web="gl_compatibility"`; `GLSettings.is_web()` = `OS.has_feature("web")`; `is_compat()` true on the web or on a desktop OpenGL run; first launch picks preset `web` | project.godot:69; settings.gd:590-591, :599-602, :708-711 |
| Preset `web` | no AA, 85 % 3D scale, low shadows, no AO/GI/SSR/fog, `gfx_lod` low, 1 ragdoll, 16 decals | settings.gd:54-56 |
| `WebProfile.apply(root)` | per scene: effects off, depth fog, sun 40 m in 2 cascades, MSAA off on the root's viewport, 4 shadowed lamps a zone (cube), particles and animation LOD halved. Called by `MapRoot` (twice) and `MenuScene` | web_profile.gd:19-22, :29-85; map_root.gd:300-302; menu_scene.gd:968-970 |
| Build | `tools/build_web.sh`: pack lists, a temporary `export_presets.cfg` (the committed one copied aside, restored by a trap), "Web Main" plus one "Web Pack <name>", then hashes, `packs/manifest.json`, the size table. A real run "needs about 20 minutes" | build_web.sh:34-57; web_build.py:43-73, :85-139; docs/u27/t370_soaks.md:73 |
| Texture cap | every VRAM-compressed texture over 1024 px is shrunk in a web export | addons/gl_web_export/web_texture_cap.gd:10, :41-59 |
| Loader | `MapPacks` (autoload): `ensure(map_or_scene)`, `pending()`, `knows()`, signals `progress`, `pack_ready`; packs are downloaded to `/tmp/cz_packs/` ("the browser's in-memory file system (not persisted)") and mounted with `load_resource_pack`; game packs fetch in the background after the menu | map_packs.gd:13-14, :79-84, :110-137, :142-148, :190, :197 |
| JS bridge | one use in the whole game: `window.location.href` for the pack base URL | map_packs.gd:236 (grep `JavaScriptBridge`: no other hit outside `addons/gut`) |
| Hosting | Vercel static files, hashed names cached for a year, a password gate in middleware | web/vercel.json:5-41; web/middleware.js:25-38 |
| State | never deployed, never opened in a browser, no FPS figure on min-spec or in a browser | docs/NOT_DONE.md:83, :100, :109; docs/ONLINE.md:272 |

### 2.2 Where a new file lands in the web download (V, `tools_src/web_pack_lists.gd`)

| Rule | Lines |
|---|---|
| `.gd`, `.json`, `.cfg` never leave the main pack | :61, :115, :180 |
| A map pack takes a file only when one map's scene closure needs it, nothing else needs it and no script or data file names it by path or uid | :114-147 |
| The deferred game packs take everything under `GAME_DIRS` (`gravelight/audio/vo`, `assets/third_party/{polyhaven, ambientcg, sketchfab, opengameart}`, `assets/ours/{wonder, world, arms}`, `assets/ours/characters/{people, human_base}`) and under `AUDIO_DIRS` (`gravelight/audio/{sfx, music, jingles}`), unless the start-up closure, a menu person or a menu sound holds it | :34-37, :43, :176-200 |
| A sound is a "menu sound" (main pack) when its `audio.json` key is in `MENU_SOUND_KEYS` or appears as a quoted literal in any `.gd` / `.tscn` under `res://ui` or `res://gravelight/ui` | :47-49, :370-391 |
| Game packs are cut at 60 MB of estimated export size, textures counted at 0.56 | :57-59, :203-222 |
| Everything else is in the main pack | header :12 |

Consequences for UPDATE 40 files:

| New file | Lands in | Unit size measured here |
|---|---|---|
| Lip-sync `data/gravelight/vo/lipsync/<ID>.json` | **main pack** | 394 bytes average (5,755 files, 2.27 MB) |
| Voice take `gravelight/audio/vo/...ogg` | game pack | 46.2 KB average (6,693 files, 301.8 MB) |
| Its rows in `data/gravelight/vo/audio_manifest.json` (6.77 MB) and `lines.json` (1.08 MB) | **main pack** | about 1 KB a line |
| A sound under `gravelight/audio/sfx` | game pack; **main pack** if a `gravelight/ui` script names its key. `hud.gd`, `rank_up_banner.gd`, `squad_feed.gd` and `after_action.gd` are all in `gravelight/ui`, so every unlock, level-up and medal sound played from them is a menu sound | 303 KB average as WAV (944 files), 114 KB as OGG (106 files) |
| A model under `assets/ours/weapons` | **main pack** (not in `GAME_DIRS`). Today it holds one folder, `type100`: 11.5 MB (three PNG maps 10.7 MB, the GLB 0.83 MB) | - |
| A model under `assets/ours/world` (where `ho229`, `front_armour` and the 15 `front_perk_*` cabinets live) | game pack | a scripted `front_metal` set is 313 KB: `model.glb` 180, `model_lod1.glb` 90, `model_lod2.glb` 43, no texture files (51 such GLBs total 6.1 MB) |
| Any data table, quest file, loadout or unlock JSON; any script | **main pack** | all 6,004 JSON files under `data/` are 13.3 MB today |

Guns: of the 59 `"glb"` rows in data/gravelight/weapons/models.json, 47 point under
`assets/third_party/opengameart` or `sketchfab` and 5 under `assets/ours/wonder` (all deferred), 1 under
`assets/ours/weapons` (:783, main pack) and 6 are null. So the gun bodies arrive with the game packs. `WeaponGLB.wants()` is
`ResourceLoader.exists(path)` (weapon_glb.gd:97-103): until the packs mount, `WeaponModels.build` makes the procedural
gun instead, under a different cache key (`"glb"` or `"gb"` prefix, weapon_models.gd:35), so nothing sticks there.
Attachment meshes are procedural today: `weapon_kit_models.gd` (701 lines) and `m1911_kit_models.gd` (395) hold no
`load(`, `preload(`, `.glb` or `res://assets` (grep). They cost zero download bytes.

### 2.3 Save and file writes that would run in a browser (V)

| Path | Writer | Mechanism |
|---|---|---|
| `user://gravelight_profile.json` | `ProfileSave.save_profile()` | `FileAccess` write of `<path>.tmp`, `_rotate_backups()` (`DirAccess.remove_absolute`, `rename_absolute` x2, `copy_absolute`), then `DirAccess.rename_absolute(tmp, path)`; five files a save. profile_save.gd:557-577, :358-367 |
| `.bak1..3`, `.corrupt`, `.pre_import` | load and import | `DirAccess.copy_absolute`. :326, :501 |
| `user://exports/gravelight_profile_<stamp>.json` | `export_profile()` | `FileAccess`. :374-394 |
| `user://gravelight_settings.cfg` | `GLSettings.save_settings()` | `ConfigFile`. settings.gd:5, :292-293 |
| `user://moments/<match>/*.jpg`, `match.json`; `user://custom_cards/`; `user://cards/`; `user://feel_presets/`; `user://bot_ai/decisions.jsonl` | the five scripts cited at right | match_moments.gd:19; custom_cards.gd:32; player_card.gd:502; feel.gd:25; bot_planner.gd:19 |

- `ProfileSave`, the bench and `gravelight/weapons/*` have no platform branch (grep for `is_web`, `is_compat`,
  `has_feature`: 0 hits in those files). On the web `DisplayServer.get_name()` is not "headless", so the path is the
  real `PATH` (profile_save.gd:71-72, :553-554).
- Save triggers: 15 `save_profile()` calls inside profile_save.gd, 37 more in 20 other files (grep, tests and
  tools left out), and one every 120 s of play (`playtime_checkpoint_seconds`, data/gravelight/progression.json:20; profile_save.gd:144-145).
  `_exit_tree` saves pending playtime (:125-127).
- Nothing calls `OS.is_userfs_persistent()`; `web/shell.html` asks for no persistent storage; no close or
  visibility handler saves (grep: 0 hits for `is_userfs_persistent`, `storage.persist`, `beforeunload`,
  `visibilitychange`). No document in the repo says how `user://` persists in a browser (grep `IndexedDB` in
  docs: 0 hits).
- Export and import on the web: the export is written inside `user://exports/` and no code offers it as a browser
  download (the only `JavaScriptBridge` call is map_packs.gd:236). Import takes a typed path or the newest file in
  that folder (profile_save.gd:398-411, :418-421). So a browser profile can neither leave the browser nor take a file
  from a PC, and the move ticket of T-398 (which rides in the export, :387-393) cannot be used there.

### 2.4 The service from a browser (V)

| Fact | Evidence |
|---|---|
| Friends calls are single `HTTPRequest` POSTs to `/rest/v1/rpc/<fn>` with the anon key in two headers, 12 s timeout, no thread option set | supabase_friends_backend.gd:19, :68-92 |
| The lobby uses the same node type; signaling is a `WebSocketPeer`; the match transport is WebRTC, "always on the web" | supabase_lobby_backend.gd:101; supabase_signaling.gd:45; rtc_transport.gd:44-55 |
| Only a headless run is kept off the live service. A browser is not headless, so it talks to the live project | friends_service.gd:203-206 |
| The client holds only the anon and publishable keys, in a JSON file (main pack) | data/gravelight/online.json:3-5 |
| The device secret is 32 random bytes from `Crypto`, kept in the profile | friends_rules.gd:115-116; friends_service.gd:413-415 |
| LAN host and join build an `ENetMultiplayerPeer` | net.gd:285, :315 |
| "Friends was never checked in the browser"; "a browser peer against a desktop host" never tried | docs/u30/t398_friends.md:416; docs/NOT_DONE.md:108 |

### 2.5 The two model stages (V)

| | `MenuModelView` (menus) | `ArmorersBenchUI` (in a match) |
|---|---|---|
| Size, AA | 640 x 400 default, MSAA 2X | 600 x 430, MSAA 4X |
| World | own `World3D` | own world (`own_world_3d`) |
| Lights | 3 directional, no shadows, shadow atlas 0 | 1 spot with a shadow, 1 omni |
| Environment | flat ambient, filmic, no glow | glow on |
| Update | `UPDATE_WHEN_VISIBLE` | `UPDATE_ALWAYS` |
| Turning | slow sway; `make_interactive()`: mouse drag on X and `nudge(rad)` (yaw only, no pitch, no zoom) | automatic orbit |
| Rebuild | only when the key changes (id, finish, one pick, camo, charm, stamp, tally) | on every focus or hover of an option, skipped when the kit signature is unchanged |
| Lines | menu_model_view.gd:16, :54-63, :76-84, :149-154, :291-312 | armorers_bench_ui.gd:106-111, :161-219, :222-241, :349-350, :411 |
| Users | menu_character.gd:93, menu_cosmetics.gd:167, menu_muster.gd:96, menu_store.gd:171 | the bench |

`WeaponModels._templates` keeps one built model per `kind|id|upgraded|camo|kit signature` and is cleared only by
`WeaponGLB.reload()` (weapon_models.gd:29, :35-37; weapon_glb.gd:62-69).

### 2.6 Budgets and the last measurements (V)

| Budget | Number | Evidence | Checked by a test? |
|---|---|---|---|
| Min spec | Iris Xe or Radeon 680M, 1920x1080, 16 GB | docs/PERFORMANCE.md:8-9 | never measured (NOT_DONE.md:100) |
| Desktop Low / browser | 60 FPS / 30+ FPS at round 15, 24 zombies, 3 bots, companions | PERFORMANCE.md:15-16 | no |
| Zone (C4) | 2,500 draw calls in view, 6 shadowed lights, 400k triangles (200k browser) | PERFORMANCE.md:18-19 | no test asserts 2,500 (`test_crucible_rooms.gd:21` budgets 30 a room) |
| Menu scene | 1,200 draw calls, 4 shadowed lights; on the web half the zombies, 1 shadowed light, depth fog | docs/gravelight/UI_KIT.md:110-111; menu_scene.gd:29-30 | shadowed lights and counts only (test_menu_scene.gd:46-56, :73-82); `census()["draw_calls"]` exists (menu_scene.gd:1007) and is 0 headless |
| Web size | under 150 MB to the menu, 70 MB a pack | PERFORMANCE.md:51 | printed by web_build.py:131, never asserted |
| Menu open time | none | polish_menus_text.md:347-348 proposes 50 / 100 ms | - |

Web size, every record in the repo:

| Date | Engine | Main pack | To the menu | Packs | First match | Source |
|---|---|---|---|---|---|---|
| 2026-11-01, before T-150 | - | - | 219.3 MB | game3 97.9 | - | docs/DECISIONS.md:678 |
| 2026-11-01, after T-150 | 37.7 | 97.8 | **135.8** | 13 packs, 395.6 | 420-441 | PERFORMANCE.md:53-62; ONLINE.md:280-289 |
| 2026-12-02 (UPDATE 27) | 37.7 | **520.7** | **about 558** (my sum) | 18 packs, 3,300.7 | about 2,800 | docs/u27/t370_soaks.md:73; morning/MORNING_REPORT.md:427 |
| today | not verified: no `build/` in this worktree, no build was run | | | | | |

Map 0 (the first map), every record:

| Measure | Value | Date | Source |
|---|---|---|---|
| `web` preset, Compatibility under WSL, all passes | 6,002 draw calls, 1,868k primitives | 2026-11-02 | PERFORMANCE.md:192-195 |
| Low, Forward+ under WSL, all passes | 7,042 draw calls, 7,161k primitives | 2026-11-01 | PERFORMANCE.md:121 |
| Low, the four heaviest views, after T-266 | 5,018 -> **1,849** (colour 1,800 -> 745, shadows 2,782 -> 656) | 2026-11-24 | docs/perf/t266_render_2026-11.md:178-183 |
| High, same views | 6,862 -> 4,074 | 2026-11-24 | same |
| Low, 1080p, fixed Inn view, RTX 5090 (UPDATE 39) | median 14.86 ms, p95 16.80 ms, **1,320 draws** | 2026-12-17 | docs/u39/SECTION_7.md:88 |
| Three-bot run | 1,199 of 3,900 frames over 16.7 ms, 1 % low 37.8 FPS | - | docs/BLOCKED.md:5 |
| Scripts, Low, headless | 2.59 ms a frame + 6.67 ms a tick | 2026-11-01 | PERFORMANCE.md:136 |
| Since the Deep | about 1.1 ms a frame slower, not profiled | - | docs/NOT_DONE.md:42 |

### 2.7 Corrections to the first-round notes and the critic

1. **"135.8 MB against 150, about 14 MB of headroom"** (tests_tooling_perf.md:206, :224; _critic.md:500) is the
   2026-11-01 figure. The last real build, 2026-12-02, had a 520.7 MB main pack. There is no headroom; the target
   is missed about 3.7 times over. `docs/PERFORMANCE.md:53-62` and `docs/ONLINE.md:280-289` still print the old table.
2. **"map00 draws 6,002 against 2,500, so the clause cannot pass"** (_critic.md:207; tests_tooling_perf.md:210) is
   the `web` preset before T-266. On Low the measured views have been inside 2,500 since 2026-11-24 (1,849) and
   read 1,320 on 2026-12-17. What still fails or is unknown is the web preset (not re-counted since), the triangle
   line, and the FPS line on real min-spec hardware. `docs/PERFORMANCE.md` was last edited 2026-11-12 and holds
   neither newer row.
3. **"1200 draw calls and 4 shadowed lights, halved on the web"** (_critic.md:502-503; menus_ui.md:200, :243): the
   document halves the zombies and allows 1 shadowed light on the web. It gives no second draw-call number, and no
   test checks 1,200.
4. **"A gunsmith opened early on the web can find a model missing"** (tests_tooling_perf.md:207): it finds the
   procedural gun (2.2). What can stay stale is the stage: `MenuModelView.show_weapon` returns early while its key
   is unchanged (menu_model_view.gd:151-154), so the stand-in stays until the selection changes.
5. **"Every new line adds an audio file and a lip-sync file to the web download"** (polish_audio_feedback.md:331-332):
   the audio goes to a deferred game pack; only the lip-sync file and the manifest rows reach the menu download,
   about 1.4 KB a line.
6. **"A web build takes several minutes"** (tests_tooling_perf.md:256): about 20 (docs/u27/t370_soaks.md:73).

## 3. How it is wired (who calls what and when; host or client authority; test and headless seams)

**Boot in a browser.** `shell.html` checks features and calls `engine.startGame` (web/shell.html:68-84), which
fetches the engine and the main pack. The main menu shows. `MapPacks._ready` sees a split build and starts
`_start_background()` (map_packs.gd:45-46, :142-148): `game1..N` one after another. Play goes through
`LoadingScreen`, which awaits `MapPacks.ensure(scene)` (loading_screen.gd:342-347); `Net` and `Campaign` do the same
(gravelight/autoload/net.gd:590; gravelight/world/campaign.gd:359). Every pack stays in the page's memory for the session (map_packs.gd:190). E: a 32-bit
WebAssembly page has a memory ceiling of a few GB, so a first match that needed 2.8 GB of packs (2.6) could not load.

**A save in a browser, step by step.**
1. E: `user://` is `/userfs`, an IndexedDB-backed folder the engine mounts before the game starts. If the browser
   refuses IndexedDB (some private windows, storage blocked inside another page), the folder is memory only and
   `OS.is_userfs_persistent()` is false. The game never asks (2.3).
2. V: `save_profile()` writes the temp file, rotates, renames (profile_save.gd:562-570), all in one call.
3. E: the engine marks the folder for a sync when a file under `/userfs` that was opened for writing is closed (the
   temp file, and the copy inside `copy_absolute`), and runs the sync from the main loop afterwards. A rename or a
   remove alone marks nothing. The writes of step 2 mark it and the sync runs after the call returns, so the
   state it stores is the one after the final rename. So the present order is **expected to persist**. A new save
   path whose last step is a bare `DirAccess` rename, copy-free, would not be picked up until the next write.
4. E: the sync is asynchronous and walks the whole folder (2.3 lists what else lives there, the Moments stills
   included). A tab closed in the same instant loses that save; `_exit_tree` is not promised on a closed tab.
5. E: IndexedDB belongs to one origin. Each Vercel preview address is its own origin, so each starts with an empty
   profile; the browser may also clear storage it was never asked to keep.

**The service in a browser.** `FriendsService._sync_backend` builds the live backend (friends_service.gd:203-206).
E: `HTTPRequest` becomes a browser fetch, so the service must allow the page's origin (CORS); Supabase's REST and
Realtime endpoints are built for browser clients, so a new RPC for cloud saves follows the same path as the eleven
that exist (supabase_friends_backend.gd:21-33). E: ENet does not exist in a web export, so LAN rows fail there.
Authority is unchanged by the platform: the host counts, each client writes its own profile.

**Seams that need no browser.**
- `--packs-from=<dir>` and `--packs-selftest` with `--main-pack`: the split build mounted on the desktop, one
  RESULT line (map_packs.gd:40-44, :51-68; tools/serve_web.sh:6).
- `GLSettings.compat_override` (settings.gd:596) and `MenuScene`'s web variant (test_menu_scene.gd:73).
- `perf_marks --preset=web|low`, `--probe`, `--hitch`, `--ab=<name>`, `--flip=<name>` (one map load, the two sides
  sharing the machine second by second), `--views=t266_m00` (perf_marks.gd:8-73, :1107, :1506-1512). It sets its
  own `_perf_marks_profile.json` (:248).
- `tools/wsl_perf.sh <maps> web,low`: the real Compatibility renderer under WSL Xvfb; counts are real, FPS is not
  (tools/wsl_perf.sh:2-10). One render at a time on this PC.
- `tools/pck_sizes.py <pck>`: a pack listed by folder (docs/PERFORMANCE.md:39-40).
- `tools/test_web_reels.py <godot>`: the pack boundary on a tiny throwaway project, not the real build.
- No test reads `web_pack_lists.gd`'s rules (grep in `gravelight/tests`: 0 hits for `GAME_DIRS`, `web_lists`).

## 4. The work order against what exists (a table: clause | exists? | evidence path:line | what must be added)

| Clause | Exists? | Evidence | What must be added |
|---|---|---|---|
| :120 saves locally | yes on the desktop; in a browser expected, never observed | profile_save.gd:557-577; NOT_DONE.md:109 | nothing platform-specific in the write order. A notice when the browser cannot keep files (5.1). The history file written through the same function, ending in a file write |
| :120 syncs when signed in | no sync exists; the transport it would use runs in a browser in principle | supabase_friends_backend.gd:68-92 | the sync backend as plain `HTTPRequest` POSTs with a body cap; no thread, no file on disk as a step |
| :120 offline never loses progress | desktop: local file first. Browser: only while the site's storage lives | 2.3; section 3 | state the limit in the plan; do not promise it for the browser |
| :120 version and migrate | yes, platform-neutral | profile_save.gd:8, :580-582 | nothing here |
| :70 gunsmith, mouse and controller | stage exists (yaw only); bench panel exists | 2.5 | pitch and zoom, right-stick turn, a Compatibility branch (MSAA off), a debounce, a refresh on `MapPacks.pack_ready` |
| :69 model every attachment | all procedural today, 0 bytes | 2.2 | a folder that the pack rules defer, and a byte budget per part |
| :145 fast | no open-time budget | 2.6 | adopt one number and a test |
| :162 voice lines through bake and lip-sync | pipeline exists | polish_audio_feedback.md:232-247 | nothing for the web beyond 1.4 KB a line in the main pack |
| :171 frame budget on the min-spec profile | draw-call line met on Low on measured views; FPS never measured on min spec | 2.6 | the definition in 7.1; before and after rows |
| :171 frame budget on the web build | not met before UPDATE 40: web draw calls last 6,002; menu download about 558 MB; never run in a browser | 2.6 | a no-regression rule (7.1), one real build at section 10, the miss written down |
| :172 no secrets in the client | only public keys ship | online.json:3-5 | keep new keys out of `data/`; every JSON there is in the public main pack |

## 5. Extension points (where new code and data should attach so nothing is rebuilt)

1. **A browser that cannot keep files.** `ProfileSave.load_note` is already shown in Settings > Profile
   (profile_save.gd:23-25). In `_ready`, after `load_profile()` (:84): when `GLSettings.is_web()` and
   `OS.is_userfs_persistent()` is false, set a note. One line, no new screen.
2. **The history file.** Derive its path from `ProfileSave.path` (profile_save.md:188) and write it with the
   temp-then-rename pair that `save_profile` uses, without the three backups: in a browser every changed file is
   stored again whole.
3. **Cloud save calls.** New rows in `SupabaseFriendsBackend.RPC` and `MockFriendsBackend.FUNCTIONS`
   (supabase_friends_backend.gd:21-33); the pins that count functions are listed in
   online_friends_supabase.md (hazard 9).
4. **Attachment and vehicle part models.** `assets/ours/world/<name>/` is deferred already. For guns, create
   `assets/ours/weapons/attachments/` and add `res://assets/ours/weapons` to `GAME_DIRS`
   (tools_src/web_pack_lists.gd:34-37): one line, and it also moves the 11.5 MB `type100` set out of the menu
   download. The procedural parts in `weapon_kit_models.gd` are the stand-in until the pack mounts.
5. **The gunsmith stage.** Extend `MenuModelView` (menu_model_view.gd:291-312 for input, :54-63 for the viewport)
   rather than the bench viewport; set `msaa_3d` from `GLSettings.is_compat()`; connect `MapPacks.pack_ready` and
   clear `model_key` so the real model replaces the stand-in.
6. **A/B switch for the perf proof.** One static flag read by the new listeners (stats ledger, weapon XP,
   consumables, perk upgrade effects), a `"u40"` row in `perf_marks._flip_apply()` (:1506-1512) and a `u40_off`
   name in `_apply_ab()` (:1107).
7. **Menu budget test.** `MenuScene.census()` (menu_scene.gd:1000-1012) and `load_ms` (:1042) already return what
   a budget test needs in a rendered run; `gravelight/tools_src/shots_menus.gd:91-96` prints it.
8. **Web size check.** `web_build.py finish` already prints the table (:127-139); `build/web_lists.json` holds
   `bytes` per pack and `kept_named`, `kept_shared`, `kept_startup` counts before any export
   (web_pack_lists.gd:241).

## 6. Hazards (UPDATE 39 files, the egg guard, the real profile, performance, the web build, net authority, anything fragile)

| # | Hazard | Detail |
|---|---|---|
| 1 | **The web build is not a working target today** | Never opened in a browser, never deployed, last built 2026-12-02 at about 558 MB to the menu and 2.8 GB before a match (2.6). Any clause that says "on the web build" is unprovable in this run. |
| 2 | **Stale documents steer the plan** | `docs/PERFORMANCE.md` and `docs/ONLINE.md` print the 2026-11-01 sizes and pre-T-266 draw calls (2.7). Three notes and the critic repeated them. |
| 3 | **The 3.3 GB figure may be mostly one bug** | Before T-483 every pack preset inherited `include_filter="*.ogv"` and took the cinema reels (web_build.py:62-65; docs/DECISIONS.md:1612; docs/u39/SECTION_7.md:20). 105 `.ogv` files under `assets/` are 216.9 MB. The fix (commit `1ae647117`, 2026-12-17) was proved on a throwaway project only, so the real total after it is **not verified**. |
| 4 | **Web Main still keeps every `.ogv`** | export_presets.cfg:73; "The main pack retains its original reels" (SECTION_7.md:20). 81.6 MB of them are loading clips the browser never plays (`LoadingClips.wanted` is false on the web, gravelight/ui/loading_clips.gd:47-48, :106). Not checked against a pack listing. The 150 MB target cannot be met while they ship. |
| 5 | **Other large folders the rules leave in the main pack** | `audio/vo` (2,867 `.ogg`, 156 MB on disk: The Fine Print and Bolt & Sprocket takes; no `.gd` or `.json` names `res://audio/vo`, only tools/voice/voicelib.py:46), `assets/ours/characters/cast` (151 MB), `gravelight/audio/vo_lang` (8 MB; `GAME_DIRS` matches `gravelight/audio/vo/` only). Whether each is exported: **not verified**; `tools/pck_sizes.py` on a real build answers it. Not UPDATE 40's work, but it explains the 520 MB. |
| 6 | **`.json` and `gravelight/ui` are main-pack magnets** | Every table, loadout, unlock list, lip-sync file and any sound named from a HUD or menu script lands in the menu download (2.2). Twenty feedback sounds as WAV would add about 6 MB there. |
| 7 | **Textured part sets do not scale** | One textured gun folder is 11.5 MB; a scripted set is 0.3 MB (2.2). An image-to-3D pass with its own maps per attachment multiplies the first number by the part count. |
| 8 | **The stage on the Compatibility renderer** | The bench viewport asks for MSAA 4X, glow and a shadowed spot and has no Compatibility branch (2.5); `WebProfile.apply` only walks the map root it is given (web_profile.gd:29-85). Whether the bench layer sits under that root: not verified. |
| 9 | **Model cache growth** | Each previewed kit combination stays in `WeaponModels._templates` for the session (2.5). A gunsmith with many slots and options, browsed for minutes, grows it without limit; in a browser that memory is the page's. |
| 10 | **Saves trigger whole-folder syncs in a browser (E)** | 52 call sites plus one every 120 s (2.3). Adding per-hit or per-kill saves for the new stats would multiply IndexedDB work; keep the single commit at match end. |
| 11 | **Export, import and the move ticket do not exist for a browser player** | 2.3. Cloud sync would be the only way in or out, and the identity has one writing device (_critic.md, contradiction 15). |
| 12 | **`build_web.sh` swaps `export_presets.cfg` in place** | build_web.sh:38-42, restored by a trap, not after a kill. Run it only in a worktree nobody else uses. |
| 13 | **UPDATE 39 files** | `tools_src/web_pack_lists.gd` (commit `16e149b3a`) and `tools/web_build.py` (`1ae647117`) were changed by One Front on 2026-12-17; both are inside master now. `MapPacks.SCENE_MAP` has 9 entries pinned by test_web_profile.gd:209. Nothing in this area needs the bell egg, the joined map, `perk_layout.json` or the flight code. |
| 14 | **The real profile** | A browser run uses the browser's own storage, never the owner's file. The desktop pack test must stay `--headless` (serve_web.sh:6); a windowed `--packs-from` run would open the real save. |
| 15 | **Egg guard** | Untouched by this area. New lip-sync and voice rows for Part B add files, not quest keys. |
| 16 | **Threads** | The web export has none (export_presets.cfg:94). match_moments.gd:694, zombie_body.gd:1201 and rocket/surface_damage.gd:196 use `WorkerThreadPool`; only the zombie paths check for the web (zombie_body.gd:1189, :1608, :1632). New background work (history write, sync, model builds) must not assume a second thread. |

## 7. "You decide" inputs (each open design call in your area: the options and your recommendation with one reason)

### 7.1 What "inside the frame budget" means for the first map

Options: (a) the literal targets of `docs/PERFORMANCE.md`; (b) no regression against the tip UPDATE 40 starts from,
plus the count budgets where they can be read, plus a written list of what was not measured.

Recommendation: **(b)**, as six gates. Reason: (a) fails before UPDATE 40 adds a line (2.6), and UPDATE 39 closed the
same clause the same way ("Browser play, real min-spec hardware and an Internet lobby remain unmeasured",
docs/u39/SECTION_7.md:126). The thresholds below are proposals; the baseline run on the starting tip fixes them.

| Gate | Run | Passes when |
|---|---|---|
| G1 scripts, min-spec profile | headless `perf_marks --map=map00_crossroads --preset=low --probe --hitch --flip=u40` at `--fixed-fps 60`, round 15 and round 25 | the on side costs at most 0.30 ms a tick more than the off side, and frames over 16.7 ms do not rise by more than the spread between repeats |
| G2 scripts, web preset | the same with `--preset=web` | the same |
| G3 draw calls, Low | rendered off-screen, `--preset=low --views=t266_m00`, squad holding guns with full builds | average at most 2,500 (C4), and at most 5 % above the same run with `u40` off |
| G4 draw calls, Compatibility | `tools/wsl_perf.sh map00_crossroads web`, before and after | at most 5 % above the before row. The absolute 2,500 is recorded as a miss that predates this update |
| G5 menu and gunsmith | `MenuScene.census()` with the gunsmith open (rendered); a headless test of the stage's settings | at most 1,200 draw calls in all; one viewport, no shadowed light, `UPDATE_WHEN_VISIBLE`; page open within the adopted time |
| G6 web download | `build/web_lists.json` at every section (no export needed), one full `tools/build_web.sh` at section 10 | UPDATE 40 adds at most 3 MB to the main pack; no pack over 70 MB; the 150 MB line reported as it stands |
| Not gated | FPS on an Iris Xe laptop and in a browser | goes to `morning/NEEDS_DEVIN.md` with the two commands (PERFORMANCE.md:27-31; `tools/serve_web.sh`) |

### 7.2 Other calls

| # | Call | Options | Recommendation and one reason |
|---|---|---|---|
| 1 | The web build's standing in UPDATE 40 | a shipping target; or "not made worse, not broken" | The second. It has never run in a browser, so nothing here can prove more. |
| 2 | The save path in a browser | leave it; add a web-only direct write; add only a notice | Leave the write order and add the notice (5.1). A second code path nobody can run is a bigger risk than an unverified one that should work. |
| 3 | The history file in a browser | same folder with backups; same folder, one file | One file, written last by a file write. Every backup is another whole file stored again. |
| 4 | Where attachment models live | main pack; a deferred folder | Deferred (5.4). The gun bodies they sit on are deferred already, so the menu gains nothing from having the parts early. |
| 5 | How parts are built | a textured set each; scripted generator output with shared materials | Scripted, shared materials or one shared atlas. 0.3 MB against 11.5 MB a set (2.2). |
| 6 | Feedback sounds | WAV as the bank mostly is; OGG | OGG for anything a HUD or menu script names, since those land in the menu download. |
| 7 | The gunsmith stage | the bench viewport in the menu; `MenuModelView` extended | `MenuModelView`, with MSAA off on Compatibility and a size cap of 960 x 600. It was written to look the same on both renderers (menu_model_view.gd:9-12). |
| 8 | Stage rebuilds | on every focus move; debounced | Debounce about 80 ms and build previews without adding a template. Focus moves fast on a pad. |
| 9 | The stale tables in `docs/PERFORMANCE.md` and `docs/ONLINE.md` | leave; mark stale now; replace at section 10 | Mark stale in the plan now, replace with the section 10 build. The plan should not cite numbers the repo already contradicts. |
| 10 | Open-time budget | none; 50 ms list page and 100 ms any page, headless median of five | Adopt polish_menus_text.md:347-348 as written. One number already proposed is better than a second. |

## 8. Tests and smokes (what covers this area now; what new ones the order needs here)

Covers it now:
- `test_web_profile.gd`: the `web` preset, adapter detection, `WebProfile` on a synthetic scene, the texture cap,
  `MapPacks` on the desktop and the joined starts (:22, :40, :68, :125, :160, :174, :190, :202, :227).
- `test_menu_scene.gd:46-82`: menu scene counts, desktop and web variant.
- `test_profile_backup.gd`, `test_profile_v4.gd`, `test_u28_profile_guard.gd`: the save path on the desktop
  (profile_save.md lists them). None runs a browser file system.
- `tools/test_web_reels.py`: the pack boundary for films.
- No smoke exports the real web build; no browser test exists (tests_tooling_perf.md:102).

Needed here:

| New check | Kind | Asserts |
|---|---|---|
| `test_u40_web_packs.gd` | unit, pure | every new UPDATE 40 asset folder is under a `GAME_DIRS` or `AUDIO_DIRS` prefix; no new audio key named from `gravelight/ui` points at a `.wav` |
| `test_u40_save_order.gd` | unit | the profile save and the history save both end with a temp file written through `FileAccess`; the history path is derived from `ProfileSave.path`; a save while `path` is a `_qa_` file touches no other folder |
| `test_u40_gunsmith_stage.gd` | unit | one `SubViewport`, own world, shadow atlas 0, no light with a shadow, `UPDATE_WHEN_VISIBLE`, MSAA off under `compat_override = 1`; twenty option changes add no entry to `WeaponModels._templates` beyond the fitted build |
| menu open time | unit | each new page under the adopted budget, median of five |
| `perf_marks --flip=u40` | tool row | G1 and G2 in 7.1; the table goes in the section 10 report |
| `--packs-selftest` after the section 10 build | tool run | RESULT PASS for all nine scenes |
| web size | tool run | G6; the table replaces the stale one in `docs/PERFORMANCE.md` |

Not possible in this run: a save that survives a browser reload, the service reached from a page, FPS in a
browser or on an Iris Xe.

## 9. Open questions for the lead

1. Is the browser build inside UPDATE 40's proof at all, or is "not made worse, and the miss written down" the
   accepted reading of order :171? The repo has no browser run to compare with.
2. May section 10 spend about 20 minutes on one real `tools/build_web.sh` in its own worktree? Without it the
   download size after T-483 stays unknown.
3. May UPDATE 40 add `res://assets/ours/weapons` to `GAME_DIRS`? It moves the Type 100 set out of the menu
   download as a side effect, which is a change to a file One Front edited on 2026-12-17.
4. Should UPDATE 40 remove the loading clips and the unused `audio/vo` takes from the web export, or only report
   them? They are the likely bulk of the 520 MB and none of them is this order's content.
5. Is a browser player meant to reach cloud sync in this update? It is the only way a browser profile can move,
   and it meets the one-writing-device rule the critic raised.
6. For `morning/NEEDS_DEVIN.md`: an Iris Xe or 680M laptop run with `--frame-log`, and one visit to
   `tools/serve_web.sh` in Chrome to check that a profile is still there after a reload.
