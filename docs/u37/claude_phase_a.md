# UPDATE 37, Phase A (Claude A): one icon system and better maps

Branch `u37-ui-a` in `.wt/u37-ui`, cut from master 11d3ebc5. **Committed, NOT merged, NOT pushed.**
Decisions: `docs/DECISIONS.md` T-432 (icons) and T-433 (maps). Audit: `docs/u37/ui_audit.md`. The set:
`docs/u37/icons.md`.

## What was built

- **A1:** before captures (`docs/captures/u37/before/`, 25 shots x 1080 + 2160, JPEG) and the UI audit (the icon
  inventory and 14 readability problems, ranked).
- **A2:** one SVG icon set (51 icons, 5 accent layers, `assets/ours/ui/icons/`), `data/gravelight/icons.json`, the
  `GLIcons` helper. Perk caps, the map key, the pause map, the minimap and the world map draw from it. The Bowie has
  its weapon-bar icon.
- **A3:**
  - **Sizes:** icon and text sizes come from `ui.json` `pause_map`.
  - **Zone names:** placed so they never cover another name, your arrow, the key or the tools; they move off
    icons.
  - **People:** the player arrow has a heading cone; the squad shows as portrait rings; marks are pins.
  - **The key:** built from icons.json; L / X hides it.
  - **States:** bought and no-power badges; doors read shut, open or locked.
  - **Moving:** zoom glides toward the cursor or the pad crosshair; C / Y centres on you; the pad cursor settles on
    icons.
  - **Floor tabs:** bigger, and the floor you are on carries your arrow.
  - **World map:** the name plates stay off the routes; the lock and Easter-egg badges come from the set; its key
    has a marks row.
- **A4:** after captures (`docs/captures/u37/after/`, the same 25 shots x 2 sizes), tests, this note.

## Before / after

Every pair also exists at 2160 (`_2160.jpg`). Paths are under `docs/captures/u37/`.

| Shot | Before | After | What changed |
|---|---|---|---|
| Map 0 pause map (opening view) | [before](../captures/u37/before/map00_pausemap_1080.jpg) | [after](../captures/u37/after/map00_pausemap_1080.jpg) | Tokens with distinct glyphs instead of same-size dots; the player is a big arrow with a cone, no longer buried under the bot squares; zone names clear of each other; the key in 3 columns from icons.json, with badges; bigger floor tabs; CENTRE ON ME / KEY buttons; mark pins in the side list |
| Map 0 zoomed | [before](../captures/u37/before/map00_pausemap_zoom_1080.jpg) | [after](../captures/u37/after/map00_pausemap_zoom_1080.jpg) | Zone names re-placed at the new scale (a still; the glide itself is not visible here) |
| Map 0 hover | [before](../captures/u37/before/map00_pausemap_hover_1080.jpg) | [after](../captures/u37/after/map00_pausemap_hover_1080.jpg) | Same tooltip, bigger text (`tip_px`) |
| Map 0 cellar | [before](../captures/u37/before/map00_pausemap_f0_cellar_1080.jpg) | [after](../captures/u37/after/map00_pausemap_f0_cellar_1080.jpg) | Perk caps show their tonic; green checks on what is bought |
| Map 0 ground floor | [before](../captures/u37/before/map00_pausemap_f1_ground_floor_1080.jpg) | [after](../captures/u37/after/map00_pausemap_f1_ground_floor_1080.jpg) | Doors read shut / open / locked |
| Map 0 upstairs | [before](../captures/u37/before/map00_pausemap_f2_upstairs_1080.jpg) | [after](../captures/u37/after/map00_pausemap_f2_upstairs_1080.jpg) | Icons of other floors faded, with an up / down chevron; the ground-floor tab carries your arrow |
| Map 0 attic | [before](../captures/u37/before/map00_pausemap_f3_attic_1080.jpg) | [after](../captures/u37/after/map00_pausemap_f3_attic_1080.jpg) | |
| Map 0 minimap | [before](../captures/u37/before/map00_minimap_1080.jpg) | [after](../captures/u37/after/map00_minimap_1080.jpg) | The same tokens at 0.8x; the bank is drawn brass, not white |
| Map 0 HUD | [before](../captures/u37/before/map00_hud_1080.jpg) | [after](../captures/u37/after/map00_hud_1080.jpg) | Perk caps with the set's glyphs |
| Map 0 HUD top / bottom | [top](../captures/u37/before/map00_hud_top_1080.jpg) · [bottom](../captures/u37/before/map00_hud_bottom_1080.jpg) | [top](../captures/u37/after/map00_hud_top_1080.jpg) · [bottom](../captures/u37/after/map00_hud_bottom_1080.jpg) | The Bowie's icon in the weapon bar (was its name in text) |
| Map 1 pause map | [before](../captures/u37/before/map01_pausemap_1080.jpg) | [after](../captures/u37/after/map01_pausemap_1080.jpg) | As Map 0; the opening fit is unchanged (see below) |
| Map 1 zoomed / hover | [zoom](../captures/u37/before/map01_pausemap_zoom_1080.jpg) · [hover](../captures/u37/before/map01_pausemap_hover_1080.jpg) | [zoom](../captures/u37/after/map01_pausemap_zoom_1080.jpg) · [hover](../captures/u37/after/map01_pausemap_hover_1080.jpg) | |
| Map 1 floors | [vault](../captures/u37/before/map01_pausemap_f0_core_vault_3_1080.jpg) · [level 2](../captures/u37/before/map01_pausemap_f1_level_2_1080.jpg) · [surface](../captures/u37/before/map01_pausemap_f2_surface_1080.jpg) · [admin](../captures/u37/before/map01_pausemap_f3_admin_upper_floor_1080.jpg) | [vault](../captures/u37/after/map01_pausemap_f0_core_vault_3_1080.jpg) · [level 2](../captures/u37/after/map01_pausemap_f1_level_2_1080.jpg) · [surface](../captures/u37/after/map01_pausemap_f2_surface_1080.jpg) · [admin](../captures/u37/after/map01_pausemap_f3_admin_upper_floor_1080.jpg) | |
| Map 1 minimap / HUD | [minimap](../captures/u37/before/map01_minimap_1080.jpg) · [HUD](../captures/u37/before/map01_hud_1080.jpg) | [minimap](../captures/u37/after/map01_minimap_1080.jpg) · [HUD](../captures/u37/after/map01_hud_1080.jpg) | |
| World map sheet | [before](../captures/u37/before/world_world_sheet_1080.jpg) | [after](../captures/u37/after/world_world_sheet_1080.jpg) | Plates placed off the routes and dots; set lock; egg badge; marks row in the key |
| World map (Solo, Kaltenbrunn / Der Kranich picked) | [Kaltenbrunn](../captures/u37/before/world_world_kaltenbrunn_1080.jpg) · [Kranich](../captures/u37/before/world_world_kranich_1080.jpg) | [Kaltenbrunn](../captures/u37/after/world_world_kaltenbrunn_1080.jpg) · [Kranich](../captures/u37/after/world_world_kranich_1080.jpg) | |

The captures come from `gravelight/tools_src/shots_u37.tscn` (off-screen, silent, the `_qa_` profile):
`"$GODOT_W" --audio-driver Dummy --position -4000,-4000 --path . res://gravelight/tools_src/shots_u37.tscn --
--part=map00|map01|world --out=<dir> --size=1920x1080`.

## Checks

Run on the branch, 2026-12-13 (headless, `--audio-driver Dummy`):

- Import pass (`--import`): clean; the keep `.import` files were left unchanged.
- `check_scripts.gd`: 1,401 scripts, 0 failed.
- `python -I tools/assets_manifest.py --check`: current (117 folders).
- **Full GUT suite:** 4,050 tests, 4,049 passing, 1 failing.
  - The failure is `test_movement_perf` `test_a_dressed_body_merged_ahead_is_the_body_merged_on_the_spot`
    (living false: a zombie body merged on a worker thread differs from the one merged on the spot). It fails again
    when run alone. `ZombieBody` and the body GLBs are unchanged from the base commit 11d3ebc5, so the failure is
    not from this branch; it is not on the known list either.
  - The two known reds (`test_npc_life` warm hands, `test_progression` challenge XP) passed this time.
  - The last layout edit came after the suite, so its tests were rerun: `test_mark_orders` 29/29, `test_ui_theme`
    8/8, `test_gl_icons` 8/8.
- **Smokes:**
  - PASS: `smoke_marks`, `smoke_map_companions`, `smoke_menus` (10 screens), `smoke_menus_pad` (10 screens),
    `smoke_weapon_bar` (17 checks), `smoke_radar_ping` (the minimap), `smoke_companion_perks`, `smoke_coop_perks`,
    `smoke_map01_perks`.
  - FAIL (run twice, both times): `smoke_map_detail`, 1 of 125 checks: "map01: nothing else within 2.5 m of the
    horse or its rail (nearest: FinePrintPanel at 2.4 m)". This is Map 1's world data, which this branch does not
    touch.
- New test: `test_gl_icons.gd` (8 tests: icons load, perks have icons, legend entries have icons and colours, the
  marks and map kinds resolve, keep imports and licence files, the hooks pass on, screen_scale).

## Not done, and for the lead

- **The HUD draws over the pause page** (rank banner, DOUBLE SCRIP, Scrip, the weapon bar show through the map
  page). That is how the pause menu and the HUD are layered, not the map; it belongs to whoever owns the pause
  menu (Claude B's menus).
- **The side panel's ✕ buttons are not reachable by pad.** B on a mark on the map removes it, so nothing is lost.
- **Map 1's opening view** still fits all built zones of every floor (the surface is small in the middle).
  `PauseMapView.built_rect` would have to fit the shown floor only; left alone because the T-096 fit is tested.
- **Shared code touched** (outside GRAVELIGHT's folders; minimal, B&S unchanged): `ui/map/map_icons.gd` (two
  optional hooks), `ui/map/map_canvas.gd` (a perk spot passes its perk id), `data/maps/minimap.json` (the bank's
  colour). Codex's `ui/` list (hub, ui_kit, dev_launcher, settings_menu, ui/bs) was not touched.
- **Never tried with a real pad or a real mouse**, nor on the owner's card at 4K on a real monitor (the 2160
  captures are a 3840x2160 window).
- `docs/work_orders/UPDATE_37/PLAN.md` is only in the main checkout (untracked); not copied here.
