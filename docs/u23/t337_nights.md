# T-337 — UPDATE 23 §7: nights you can play in (all maps)

Branch `u23-7-nights` (base `fca822fb`). Owner: "It's way too dark at night."

## DECISIONS paragraph

**T-337, 2026-11-29: nights you can play in (UPDATE 23 §7; the owner: "It's way too dark at night").** Branch `u23-7-nights`, note `docs/u23/t337_nights.md`. The art bible's §3 night rows (exterior mean 26-55, unpowered interior 30-60) are replaced by **45-75 / 50-80** and "Nights are darker than they were" goes. How: a **night table** in `data/gravelight/day_cycle.json` (`defaults.night`, `maps.<id>.night`, merged key by key) that `DayCycle` lays over the authored night before it blends the day in (`night_air` / `night_key` / `tiered` / `air_value`, pure and tested): moon energy x and a little cooler (`moon_energy` 1.1-2.6, `moon_tint` 25 %), on Totenhafen lowered to 25 degrees and turned 32 degrees (`moon_elevation`, `moon_turn`) so walls get a lit and a shadow side, its volumetric in-scatter x1.0-1.3, an ambient scale and floor, exposure per map, the fog colour's in-scatter (x1.1-1.5 plus a small add on Map 0, Kaltenbrunn and Thalbach), each in three tiers (out of doors, `_indoor` by DayCycle's roof ray, `_below` under `below_y` -0.5 m) because a cellar has no moon and the cold ambient lights almost nothing on brick: the interiors are carried by exposure (x1.1-2.6) and a neutral fill, not by a flat blue. Scenes, generators and the grades (`data/look`) are untouched; the day keeps T-259's numbers exactly and dusk / dawn blend with the same smoothsteps (no step: a test samples every value every 0.02 h). A **night rim** for the dead: a global `gl_night_rim` in `zombie_body.gd`'s skin and kit shaders (a cold fresnel edge that does not need pale cloth, `zombie_rim` x (1 - daylight)). **Night visibility** (Settings > Video beside Brightness: Off / Low / High, default Low; `GLSettings.night_visibility`, saved, live through `apply_visuals`, per player): a toe lift in the post pass, `c += tint * lift * night_w * (1 - luma/knee)^2` with lift <= knee/2 (monotone, nothing above the knee moves), `night_w` = 1 - daylight (or `night_fixed`: der Kranich 1, Groom Lake and Mondlicht 0), never on the menu or the reels; Low adds 3-8 to the 5th percentile and 0-3 to the mean, High 3-18 / 1-7; Off is the tuned look. Maps without a day keep their look. Measured on GPU captures (RTX 5090, Forward+, High, 1280x720, the owner's FOV 110, HUD off) of a new `u23_nights` set (21 cameras, a standing zombie 20 m out on each exterior; Kaltenbrunn's at 16 m, the Kaue closes the yard) with `tools/luma_table.py` and `tools/zombie_crops.py`: Map 0 grounds 40/41/35 -> 56/58/53, taproom 51 -> 55, Map 0 cellar 8 -> 30, Kaltenbrunn yard 43 -> 64, barracks 24 -> 51, Totenhafen quay 22 -> 48, pens 16 -> 40, cannery 8 -> 28, Thalbach 61 -> 67; crushed pixels 2-88 % -> 1-33 %; the 95th percentile rose with the floor (lamps and windows still the brightest things, nothing clipped wider). Every exterior is in range; the cellar (30), the pens (40) and the cannery (28) are under the interior target: they read (floor, walls, arches, the hall) but more would take a flat fill, which the lead's review of the first Totenhafen pass (ambient floor 2.0, exposure x1.5: the walls and the crane went to flat pale cut-outs, the sky darker than the ground) ruled out; Totenhafen now takes its light from a low, turned, stronger moon (the quay floor moonlit with crate shadows, the pen wall with a gradient, the lamp pools still the warm highlights), ambient floor 1.2, exposure x1.25, no fog lift. Hangar one with section 6's lamps (night, `u23_hangars`): door 85 (from the moonlit apron, exterior values), inside 64, jet close 80, after Map 0's indoor exposure went x1.2 -> x1.1 (they read 85 / 68 / 84 at x1.2); numbers to turn are in the note. Zombie at 20 m: the treeline one went from invisible (black on black) to a figure, Thalbach's from a smudge to an outlined silhouette, the quay's from dark-on-dark to a moonlit figure; the yard-by-the-gate one is still the weakest (dark on a dark gate). Easter eggs: no step depends on darkness (Letzte Fahrt's battery cell "in the dark" is mood; the bell, the columns and the sign are object states); `test_u11_egg_guard` green. Found on the way: Godot 4.7 no longer lists `--position` in `OS.get_cmdline_args()`, so `Settings._display_allowed()` let the owner's saved `windowMode="borderless"` put every "off-screen" tool render fullscreen on the owner's screen at 3440x1440 (and the window starts at (0, 0) anyway); `tools_src/capture.gd` now forces a 1280x720 window at -4000,-4000; the other tools and the shared fix are left to the lead.

## The table

GPU captures, RTX 5090, Forward+, **High** preset, 1280x720, the owner's FOV (110, from the owner's settings file),
HUD off, midnight (`DayCycle.hold_hour 0`), `night_visibility` **Off** (the tuned look) unless the column says Low /
High. Mean / p5 / p50 / p95 are Rec. 709 display luma of the whole frame (0-255, the bible's §3 measure); crushed =
share of pixels under 16. BEFORE is untouched master (`fca822fb` look; the two moved cameras and the zombie pairs
re-shot with `-- --nights=off --gl=night_visibility=off`, which matches master within 1 luma on the unchanged
cameras: yard 41/41, airfield 34/35, quay 22/22, street 60/61). Targets: exterior 45-75, unpowered interior 50-80.

| camera | space | BEFORE mean / p5 / p50 / p95 / crushed | AFTER (Off) mean / p5 / p50 / p95 / crushed | Low mean / p5 | High mean / p5 | my verdict |
|---|---|---|---|---|---|---|
| Map 0 grounds, to the treeline | ext | 40 / 0 / 42 / 81 / 20.9 % | **56** / 9 / 52 / 102 / 9.7 % | 57 / 15 | 59 / 23 | right |
| Map 0 grounds, the yard and the inn | ext | 41 / 0 / 44 / 68 / 14.6 % | **58** / 13 / 56 / 97 / 6.8 % | 60 / 18 | 61 / 26 | right |
| Map 0 airfield, the open field | ext | 35 / 0 / 41 / 59 / 22.2 % | **53** / 5 / 54 / 90 / 15.0 % | 54 / 12 | 57 / 22 | right (the hangar wall now reads) |
| the Inn's taproom, before the power | int | 51 / 14 / 49 / 97 / 6.2 % | **55** / 17 / 53 / 102 / 4.6 % (59 at indoor x1.2) | 59 / 22 (x1.2) | 61 / 28 (x1.2) | right |
| Map 0's cellar (vault), before the lever | int, below | 8 / 0 / 4 / 27 / 83.1 % | **30** / 2 / 28 / 68 / 32.5 % | 32 / 9 | 37 / 17 | too dark by the number (target 50), readable by eye: floor, walls, arches, the stair |
| Kaltenbrunn yard, toward the Kaue | ext | 43 / 0 / 39 / 104 / 31.8 % | **64** / 0 / 53 / 139 / 23.7 % | 67 / 8 | 70 / 18 | right (p5 0: the black shadow of the left building) |
| Kaltenbrunn barracks (unpowered) | int | 24 / 0 / 19 / 57 / 41.7 % | **51** / 4 / 47 / 94 / 9.2 % | 51 / 11 | 54 / 20 | right (low end) |
| Totenhafen quay (redone) | ext | 22 / 0 / 21 / 55 / 39.8 % | **48** / 4 / 39 / 116 / 10.7 % | 50 / 11 | 52 / 20 | right: moonlit floor with crate shadows, the pen wall lit at the far end and in shade near, the lamp pools the warm highlights; the far crenellated wall and the crane are flat far geometry (pale in the BEFORE too) |
| Totenhafen under the pen roof (redone) | roofed | 16 / 0 / 9 / 60 / 65.2 % | **40** / 4 / 33 / 105 / 20.7 % | 42 / 10 | 46 / 18 | a little dark (the roofed pen gets the indoor tier: exposure x2.4, a 2.0 neutral fill); reads |
| Totenhafen cannery (unpowered, redone) | int | 8 / 0 / 3 / 30 / 87.5 % | **28** / 2 / 26 / 68 / 32.5 % | 31 / 9 | 37 / 17 | too dark by the number (target 50); the lamps, the tables and the hall's lines read; more would be flat fill |
| Thalbach street | ext | 61 / 21 / 56 / 111 / 1.7 % | **67** / 28 / 60 / 120 / 1.2 % | 67 / 27 | 68 / 31 | right (it was already readable: ochre soot night) |
| Map 0 front, 05:30 / 18:30 (dawn / dusk) | ext | 69 / 1 / 77 / 110 | 78 / 5 / 86 / 119 | 78 / 11 | | smooth |
| Map 0 front, 06:30 / 17:30 | ext | 108 / 23 / 121 / 151 | 113 / 27 / 126 / 156 | 113 / 28 | | smooth (the lift is almost gone by then) |

**Zombie at 20 m** (`after/nights/zombie_crops.png`, `before/nights/zombie_crops.png`: empty frame left, zombie right,
the zombie's screen box in magenta, 3x). At FOV 110 a zombie at 20 m is about 24 px tall in a 720p frame.

| view | BEFORE | AFTER (Off) |
|---|---|---|
| Map 0 treeline | invisible: black coat on black pines (0 changed px) | a dark figure on the lifted pines and snow (+16 luma vs what it covers) |
| Map 0 yard by the gate | a faint smudge on the dark gate | a dark silhouette between the gate rails: readable when looked for, **the weakest view** |
| Map 0 airfield | moonlit figure on dark hangar (+22) | dark figure on moonlit snow (-15) |
| Kaltenbrunn yard (16 m) | dark figure on the lit Kaue | the same, the yard lighter |
| Totenhafen quay | dark on dark, faint | a moonlit figure against the shed's shadow, clear |
| Thalbach street | a smudge (-7.5) | silhouette with the cold rim on its edge |

**If it is still too dark** (the owner's turns, all in `data/gravelight/day_cycle.json` -> `maps.<map>.night`):
1. Settings > Video > **Night visibility: High** (no file edit; lifts only the darkest values).
2. `exposure_scale` (out of doors) / `exposure_scale_indoor` / `exposure_scale_below`: +0.1 is about +4-6 mean luma.
3. `moon_energy` (out of doors only): +0.3 is about +3-5 mean on the snow maps; on Totenhafen `moon_elevation` (25)
   and `moon_turn` (-32) decide which walls are lit: higher = more light on the quay floor, flatter walls.

**If it is now too flat**: lower `ambient_floor` (out of doors) or `exposure_scale_indoor` by 0.1-0.2; if the dead
glow, lower `zombie_rim` (0 = off).

## Every value changed (for the lead's re-measure after merging)

The night table multiplies the authored night; the authored values are untouched in the scenes and the grades.
Authored -> lifted (out of doors / indoor / below ground), from `gravelight/tools_src/night_census.tscn`
(`-- --nights=off` for the old values) and the table:

| map | exposure | ambient energy (floor) | ambient colour | fog colour | moon energy | moon colour | moon fog energy | zombie rim |
|---|---|---|---|---|---|---|---|---|
| Map 0 (`map00_crossroads`) | 1.0 -> 1.2 / 1.1 / 2.6 | 0.186 -> 0.37 (x2.0, floor 0.36) / 0.5 / 6.0 | #384566 -> 20 % toward #3d4f7a (out, indoor); 70 % toward neutral #5c574f below | #10161f -> #1a2332 (x1.5 + 0.006/0.008/0.014) | 0.42 -> 0.80 (x1.9) | #b9c6f2 -> #abbcf5 (25 % toward #809eff) | 0.35 -> 0.455 | 0 -> 3.0 |
| Kaltenbrunn (`map01_kaltenbrunn`, surface zone) | 1.05 -> 1.31 / 2.31 / 1.31 | 0.22 -> 0.6 (floor) / 5.0 / 0.8 | #384566 -> 20 % cooler out; 50 % toward neutral indoor; unchanged below | #10151f -> #1a2232 | 0.8 -> 1.76 (x2.2) | #8ca6f2 -> #89a4f5 | 0.5 -> 0.65 | 0 -> 2.0 |
| Totenhafen (`map02_totenhafen`, redone) | 1.7 -> 2.13 / 4.08 / 2.38 | 0.54 -> 1.2 (floor) / 2.0 / 1.5 | #38455c -> 20 % cooler out; 50 % toward grey-green #525954 indoor | #2a3a33 unchanged (x1.0) | 0.75 -> 1.95 (x2.6), **42 -> 25 degrees high, bearing turned -32 degrees** | #8099e6 -> #839ee9 | 1.0 -> 1.0 | 0 -> 1.5 |
| Thalbach (`map04a_thalbach`) | 1.7 -> 1.7 / 2.04 / 2.04 | 0.615 -> 0.615 / 0.9 / 0.9 | unchanged (tint 0) | #4a3a26 -> #53412a (x1.1 + warm add) | 0.75 -> 0.825 (x1.1) | #c2cbe6 -> #bbc6e8 (10 %) | 1.0 -> 1.3 | 0 -> 2.0 |
| der Kranich, Groom Lake, Mondlicht | unchanged (no day, no night table) | | | | | | | 0 |

Interior tiers that **no capture measured** (set conservatively, check on the owner's PC): Kaltenbrunn's mine (the
below tier: exposure x1.25, floor 0.8, the salt fill left alone), the U-boat's lower decks on Totenhafen (below:
x1.4, floor 1.5), Thalbach's cellars (indoor/below: x1.2, floor 0.9), Map 0's upstairs rooms, stable, attic and the
hangars (indoor: x1.1, floor 0.5).

**For the other UPDATE 23 workers:** §6's hangars on Map 0 are "indoor" by the roof ray: they get exposure x1.1 and
an ambient floor of 0.5 from this table. Measured after merging `u23-lead` (section 6's lamps in), `u23_hangars`
night, Off: `h1_door_night` 85 / p5 21 / p95 170 (an exterior camera on the apron: the moonlit snow and the lit
bay), `h1_inside_night` 64 / 23 / 103, `h1_jet_close_night` 80 / 44 / 114: inside the 50-80 interior range, the door
view at its top (§6 measured 46-78 before this table's lift; at indoor x1.2 they read 85 / 68 / 84, so Map 0's indoor
exposure went to x1.1 rather than touching the lamps). Captures in `after/nights_hangars/`. §4's
flight: a jet camera out of doors gets the exterior values (Map 0's fog colour is now #1a2332, not #10161f); a
flight-only fog profile should be written as a change over these, not over the old numbers. Neither touched here.

## How it works (what changed)

- **The night table** (`data/gravelight/day_cycle.json`: `defaults.night`, then `maps.<id>.night` merged key by key).
  `DayCycle` already blended the day over "the night as authored" (whatever the scene, LookGrade, LookZones and
  DepthGrade write each frame). It now lifts that authored night first and blends the day over the lifted value,
  so: the scenes, the generators and the grades (`data/look/*.json`) are untouched; the day keeps T-259's numbers
  exactly (at full daylight the lift is gone); dusk and dawn blend the lifted night into the day with the same
  smoothsteps as before (no new step; `test_u23_nights` samples every value every 0.02 h). Keys:
  `moon_energy` / `moon_tint` (+`_amount`) / `moon_fog`, `moon_elevation` / `moon_turn` (the moon lower and its bearing
  turned: a direction for the light instead of a flat lift; the swap to the sun is in the dark, so no step shows),
  `ambient_scale`, `ambient_floor`, `ambient_tint` (+`_amount`),
  `exposure_scale`, `fog_scale` / `fog_add`, and three tiers for the floor, the tint and the exposure: out of doors,
  `_indoor` (under a roof: DayCycle's existing roof ray) and `_below` (camera under `below_y`, default -0.5 m).
  `zombie_rim`: the cold sky rim on the zombies' silhouettes at night (`gl_night_rim`, registered by
  `ZombieBody.ensure_globals`, set by DayCycle, back to 0 when the map leaves).
  `DayCycle.night_value()` still returns the authored value, so LookZones restores the authored night and the lift
  is never applied twice.
- **Why exposure carries the rooms:** with Filmic, contrast 1.16-1.24 and the grade's brightness 0.855-0.874, a flat
  cold ambient on dark brick and tin barely shows (Map 0's cellar: ambient 0.19 -> 3 -> 8 moved the mean 18 -> 20;
  SSAO off changed nothing; Ultra and High read the same). Exposure lifts the lamps and the fill together, so the
  rooms keep their pools and their contrast; the 95th percentile rose with it (cellar 27 -> 68), no wider clipping.
  The indoor/below tints are neutral (a cellar has no moon to be blue).
- **Maps without a day** (der Kranich, Groom Lake, Mondlicht) keep their own look (each has a story hour, T-259);
  `night_fixed` tells the Night visibility setting how much it is night there.
- **Night visibility** (Settings > Video, beside Brightness: Off / Low / High, default **Low**; `GLSettings`
  `night_visibility`, saved with the other settings, applied at launch and live through `apply_visuals` ->
  `LookPost.refresh`, every map, each co-op player on their own machine): a toe lift in the one post pass
  (`look_post.gdshader`): `c += tint * lift * night_w * t^2`, `t = clamp(1 - luma / knee)`; `lift <= knee / 2` keeps
  the curve monotone (tested). `night_w` = 1 - DayCycle's daylight (or the map's `night_fixed`), polled ten times a
  second, so by day it does nothing (when it is the only thing the post draws, the post hides by day). Table:
  `night_visibility` in the same json (Low: lift 0.035, knee 0.22; High: 0.075, knee 0.30; tint cool, normalised to
  luma 1). The menu and the archive reels never get it.
- **`-- --nights=off`** (user arg) plays the night as authored before this section (the BEFORE frames, an A/B).

## The Easter eggs

Read `docs/LAZARUS.md` and every `data/gravelight/quests/*.json` for steps that depend on darkness: none does.
Letzte Fahrt s5 (the battery cell by pump 1 in the lower pens, "hold for 30 seconds in the dark (the searchlight
helps)") is mood, a hold zone that works lit or unlit; the pens are brighter now and the searchlight still reads in
them (`after/nights/17_m02_pens.png`). Requiem's "the bell was dark", Kündigung's "three columns read (all dark)" and
"the sign goes dark" are object states, not the light (and Mondlicht has no night table). Quest files untouched;
`test_u11_egg_guard` green (full suite below).

## Captures (main checkout, `morning/screenshots/u23/`)

- `before/nights/`: the BEFORE set (21 frames + the zombie boxes + `zombie_crops.png`); `before/nights_master_orig/`
  the first BEFORE run (two cameras later moved; kept for the record).
- `after/nights/` (Off, the tuned look; `zombie_crops.png`), `after/nights_low/` (the default Low, all 21),
  `after/nights_high/` (High, the 11 night views).
- Every frame looked at. Seen and not mine: a soft round blob mid-frame in the pens frames (a near-lens particle,
  in the dark before, visible now), Thalbach's fire-barrel pool changes between runs (its flicker; the same in two
  master-equivalent BEFORE runs), the "N <person> · NN m" world labels of the NPC markers (they are in every frame).

## Tools

- `tools/luma_table.py <dir>` / `--compare <before> <after>`: per frame mean (Rec. 709 luma on the 8-bit sRGB values,
  the whole frame: the bible's §3 measure, the same weights as `tools/look/luma_stats.py`), p5 / p50 / p95, the share
  under 16 (crushed), and for a `_z20` frame the zombie: its pixels (changed against the empty frame inside the box
  the capture saved) and their mean luma against what they cover. The number misses thin dark figures (the gate
  view): look at the crops.
- `tools/zombie_crops.py <dir> <out.png>`, `tools/pair_sheet.py <before> <after> <out.jpg>`.
- `gravelight/tools_src/night_census.tscn` (headless): the Environment and moon values each map ends up with at
  midnight (`--only=map00,...`, `--at=x,y,z` for a camera in a room, `--hour=h`, `--nights=off`).
- `tools_src/capture.gd`: `--gl=<setting>=<value>` (one GLSettings value for the run, never saved), a `kind: zombie`
  shot saves the zombie's screen box (`<name>.json`, fractions of the frame), `"snap": true` stands it on the floor,
  and the window is forced windowed 1280x720 at -4000,-4000 (see below).
- Capture set `u23_nights` in `data/gravelight/capture_cams.json` (21 cameras): run
  `"$GODOT" --audio-driver Dummy --position -4000,-4000 --resolution 1280x720 --path . res://tools_src/capture.tscn -- --set=u23_nights --label=after --preset=high --gl=night_visibility=off --out=<dir>`.

## Found on the way: "off-screen" renders were fullscreen on the owner's screen

Godot 4.7 no longer returns the engine's own arguments (`--position`, `--resolution`) from `OS.get_cmdline_args()`
(it returned `["res://tools_src/capture.tscn"]`), so `core/settings.gd` `_display_allowed()` no longer recognises a
tool run and applies the player's saved `windowMode` (the owner's file says `"borderless"`): every rendered tool run
went fullscreen on the owner's 3440x1440 screen and saved frames at that size. The window also reports (0, 0) at
autoload time, so a "window off-screen" test cannot replace the old check. `tools_src/capture.gd` now sets
`Settings.values.windowMode = "windowed"` in memory (never saved) and forces a 1280x720 window at -4000,-4000 every
frame it finds otherwise. **Not fixed for the other rendered tools** (`light_shots`, `perf_marks`, `clip_*`,
`shots_*`, `bake_minimap` ...) or in `core/settings.gd` (a shared file): the lead decides (a user arg such as
`--tool-run`, or an environment variable the tool scripts set).

## Tests and smokes

- `check_scripts`: 1095 scripts, 0 failed (after merging `u23-lead`).
- `test_u23_nights` 14/14 (the night table in range per map, only ever lifting, the tiers, the moon lowered/turned,
  the rim, dusk/dawn continuous and monotone over every value and the key light, the day keeps T-259's numbers, a
  running DayCycle writes the lifted night and the plain day, Night visibility defaults Low / saves / loads / reaches
  the post live / does nothing by day / never on the menu, the toe monotone); `test_day_cycle` 9/9 (the
  "authored night" test now checks the authored night through the night table); `test_look_post` 11/11;
  `test_gfx_settings` 5/5; `test_u11_egg_guard` 1/1.
- Full GUT once (before the Totenhafen redo and the merge): 2811 passing, 3 failing, 1 risky. Failing:
  `test_assets_manifest.test_assets_md_block_is_current` (the worktree's file sizes: LFS checkout, not this work),
  `test_online.test_webrtc_is_available_on_desktop_builds` (the worktree's webrtc DLL "is not a valid Win32
  application": LFS pointer), `test_t295_jetpack.test_the_hop_flies_lands_and_slams` (the jetpack zombie's hop; no
  light involved). Risky: `test_vo_voices.test_neural_lines_are_loudness_normalised` (the known one).
- Smokes, `tools/run_smokes.sh` `smoke_map0` + `smoke_map_detail` (before the redo): 29 of 30 PASS; the Totenhafen
  five again after the redo and the merge: `smoke_map02`, `_art`, `_opening`, `_survivors`, `_world` PASS.
  `smoke_map01_systems` FAILS (2-3 checks: "the core takes x3 (4000)", "the squad read: a hurt player in his sight is
  his target", once "the Nachtglas bursts out ... slowed"): the Foreman's core damage and the bot squad's target read;
  it fails the same with `-- --nights=off` (the night table not applied), so it is not this section's; for the lead.
