# UPDATE 37 Phase A: UI audit (icons and maps), before the work

Captures: `docs/captures/u37/before/` (tool: `gravelight/tools_src/shots_u37.tscn`, off-screen, silent, `_qa_`
profile; `--part=map00|map01|world --size=1920x1080|3840x2160`). Every shot exists at 1080p (`_1080`) and 4K
(`_2160`): HUD (full, top strip, bottom strip), minimap, pause MAP tab (opening view, each floor, zoomed, a hover),
the Solo world map (Kaltenbrunn and Kranich selected, the whole sheet).

Note on 4K: the project stretches `canvas_items` from 1920x1080, so a 4K screen shows the 1080p layout at 2x. Lines
and text are drawn at the physical size and are sharp (crops `map00_pausemap_2160` vs the 1080p one doubled), so 4K
is not blurry; it is the same layout with the same proportions. Anything too small at 1080p is just as small at
4K on a 27-32 inch screen. "Scale with resolution" therefore means: sizes in `ui.json` that grow with the
canvas scale, textures rasterized at the physical size (never a 1080p bitmap upscaled), and sizes large enough at
1080p.

## 1. Every icon in use and where it is drawn (before)

| Where | What | Drawn by | Notes |
|---|---|---|---|
| HUD perk caps (bottom left), squad rows, bot name plates, pause loadout tab, perk machine sign | 14 tonic glyphs on a crimped cap | `gravelight/ui/perk_cap.gd` `_glyph()` + 14 `_g_*` functions (canvas primitives, unit coords) | `GLYPHS` list, `ENAMEL` colours, `tone()`; callers: `perk_hud.gd`, `coop_hud.gd` (x2), `bot_plates.gd`, `pause_menu.gd` (x2), `perk_machine.gd` |
| Weapon bar (top centre) | gun / melee / grenade silhouettes | `gravelight/ui/weapon_bar.gd` `icon(id)` -> `assets/ours/ui/weapon_bar/<id>.png` | baked by `tools_src/bake_weapon_icons.gd`; **the Bowie has no picture and shows the word "bowie"** (NOT_DONE E1) |
| Minimap | perk bottle, wall-buy diamond, ammo crate, door bar, crate "?", Crucible anvil, bench hexagon, trap triangle, bank pediment, power bolt, lift box, objective star, power-up spark, boss skull, zombie blip, ally disc / bot square / Jakub shield with initial, downed cross, mark pin with a letter, stairs chevrons, player arrow | `ui/map/map_icons.gd` `MapIcons.draw()` / `draw_player()` / `chevron()` via `ui/map/map_canvas.gd` `IconNode` | colours per kind from `data/maps/minimap.json` icons.ink; base size 16 px x `minimap_icon_scale` |
| Pause MAP tab | same set as the minimap | same, `canvas.icon_scale = 1.25` hard-coded in `pause_map_view.gd` | zone names drawn by `MapCanvas.MapLayer._zone_labels` at `13 * icon_scale` px |
| Pause MAP legend | 17 entries (Perk ... You) | `pause_map_view.gd` `Legend` inner class, `LEGEND` / `LEGEND_BS` constants, `MapIcons.draw` at 13 px, text 13 px | no state entries (locked, bought, no power) |
| Pause MAP side panel | squad portraits (bot square / Jakub shield with initial), mark list with mark letters (`MARK_LETTERS`) | `pause_map_view.gd` `Portrait`, `_refresh_side` | marks listed as "N Miners hiding", "$ Flak gun..." |
| Pause MAP radial | mark kinds as letters | `pause_map_view.gd` `Radial` | |
| Marks in the world (3D) | DANGER / NOTE / DOOR diamonds with words | `core/map/world_marks.gd` (`MARK_LETTERS`) | not part of the map; left as is |
| Power-up HUD | text only ("DOUBLE SCRIP 30") | `gravelight/ui/powerup_hud.gd` | no icon |
| Solo world map | stop numbers, lock glyph, egg-done lozenge (6 px violet diamond), route legs, plates | `gravelight/ui/world_map.gd` `_draw` | key explains the route kinds only |

Three separate icon vocabularies (perk-cap glyphs, map primitives, weapon PNGs) with no shared id, size rule or
palette; perks on the map are all the same red bottle, so Ironhide and Hawkeye look identical until hovered.

## 2. Map readability problems, ranked (worst first)

1. **Every perk machine is the same red bottle** (map and minimap). You can't find "your" tonic without hovering
   each one. Same for wall-buys (one diamond for every gun).
2. **Stacked people hide the player.** The player arrow is about 18 px, drawn under the bots' squares when the
   squad stands together (minimap `map00_minimap`, pause map `map01_pausemap`: P, D, W squares on top of the
   arrow). There is no heading cone, so which way you face is a 6 px tip.
3. **Zone labels collide** with each other and with icons ("THE OLD CELLAR" through a chevron, "HELVETIA CELLAR"
   under the crate, "MAINTENANCE STAIRS" over "LIFT SHAFT", "THE LAGERING VAULT" over "THE DYNAMO ROOM"). No
   collision avoidance; 16 px, grey on a hatched floor.
4. **States are not readable at a glance.** A bought perk or wall-buy looks the same as an unbought one (the
   tooltip says "Bought (you have it)"); unpowered POIs are only half transparent (reads as "far away" or "other
   floor"); a locked door differs from a closed one by a thin white X inside a 7 px bar; open doors are a hollow
   bar that vanishes on the hatched floor.
5. **Icons are small at 1080p**: 16-20 px on a 1500 px wide map, POI silhouettes such as the bench hexagon, the
   power-up spark and the Crucible anvil are guesswork without the legend. Doors are 9 px tall bars.
6. **The legend covers the map** (opaque 250 x 175 box bottom left, 13 px text) and has no entries for the states
   it would need (locked, bought, no power) or for marks by type.
7. **Floor tabs are tiny** (15 px text, 22 px tall) and "the floor I am viewing" (red fill) vs "the floor I am on"
   (a "●" prefix) are easy to confuse; nothing says which floor holds what.
8. **Opening view wastes the panel on Map 1**: the fitted view uses about a third of the map panel
   (`map01_pausemap_1080`); objectives on other floors show as faint stars spread around.
9. **Squad markers**: bots are coloured squares with a letter, the same shape for all three; the side panel
   shows the same squares. There is no portrait ring linking map marker and the panel row.
10. **Marks**: the pin is 17 px with a 10 px letter (G, D, !, N, $); squad marks and yours look alike; the side
    panel title says "YOUR MARKS 1 / 3" over a list of 9 marks (yours and the squad's together).
11. **Pan and zoom feel**: zoom snaps (no easing), the wheel zooms at the cursor but keyboard +/- and the pad
    triggers zoom at the centre; panning has no inertia; the pad cursor moves at one speed and does not settle on
    icons, so the pad has to aim at an 18 px target; "C / pad Y: centre on me" is only in the help text.
12. **Controller reach**: the side panel's remove-mark buttons (✕) and the floor tabs can't be reached by the pad
    focus; the D-pad changes floors but nothing on screen says so except the help text.
13. **HUD draws over the pause page**: the weapon bar shows through the top bar, "DOUBLE SCRIP 30" and the Scrip
    readout sit on the map's bottom edge, the rank-up banner ("RANK 4 / Unlocked: Rail Spike") over the map.
    (The HUD layers sit above the pause page; noted, outside the map code.)
14. **World map (Solo page)**: plates cover route lines (Totenhafen and Werk Thalbach plates over legs, the
    selected Kaltenbrunn plate overlaps its neighbour); the egg-done mark is a 6 px violet diamond; the lock is a
    small drawn padlock; the key at the top explains route kinds but not lock / number / egg; plate text is 14 px.

## 3. What the fix must keep

- `MapMarks` behaviour, the marking radial and their tests (`test_map_marks*`, `test_pause_map*`, smokes).
- Gameplay timings, hitboxes, navmesh and prompts don't change (UI only).
- B&S still uses `ui/map/` (its kinds vendor / save / checkpoint / exit / ship / npc): its drawing must not change.
- `PerkCap` public API (`GLYPHS`, `ENAMEL`, `has_glyph`, `enamel`, `tone`, `draw_cap`): referenced by tests and
  `perk_machine.gd` (U36's directory, not edited).
