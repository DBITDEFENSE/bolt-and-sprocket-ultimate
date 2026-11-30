# T-337 — UPDATE 23 §7: nights you can play in (all maps)

Branch `u23-7-nights` (base `fca822fb`). Owner: "It's way too dark at night."

## DECISIONS paragraph

(filled in at the end)

## The table

(filled in at the end)

## How it works (what changed)

- **The night table** (`data/gravelight/day_cycle.json`: `defaults.night`, then `maps.<id>.night` merged key by key).
  `DayCycle` already blended the day over "the night as authored" (whatever the scene, LookGrade, LookZones and
  DepthGrade write each frame). It now lifts that authored night first and blends the day over the lifted value,
  so: the scenes, the generators and the grades (`data/look/*.json`) are untouched; the day keeps T-259's numbers
  exactly (at full daylight the lift is gone); dusk and dawn blend the lifted night into the day with the same
  smoothsteps as before (no new step; `test_u23_nights` samples every value every 0.02 h). Keys:
  `moon_energy` / `moon_tint` (+`_amount`) / `moon_fog` (the key light at night, its colour a little cooler, its
  volumetric in-scatter), `ambient_scale` and `ambient_floor` (never under it), `ambient_tint` (+`_amount`),
  `exposure_scale`, `fog_scale` / `fog_add` (the fog colour's in-scatter: the far field reads as air), and three
  tiers for the floor, the tint and the exposure: out of doors, `_indoor` (under a roof: DayCycle's existing roof
  ray) and `_below` (camera under `below_y`, default -0.5 m: a cellar, the mine). `zombie_rim`: the cold sky rim on
  the zombies' silhouettes at night (a new global `gl_night_rim` in `zombie_body.gd`'s skin and kit shaders, set by
  DayCycle, x (1 - daylight)): a dark coat in front of a dark wall still has an edge.
- **Maps without a day** (der Kranich, Groom Lake, Mondlicht) keep their own look (no night table: each has a story
  hour, T-259); `night_fixed` tells the Night visibility setting how much it is night there (Kranich 1, Groom Lake
  and Mondlicht 0: first light and the vacuum's designed black).
- **Night visibility** (Settings > Video, beside Brightness: Off / Low / High, default **Low**; `GLSettings`
  `night_visibility`, saved with the other settings, applied at launch and live through `apply_visuals` ->
  `LookPost.refresh`, every map, each co-op player on their own machine). A toe lift in the one post pass
  (`look_post.gdshader`): `c += tint * lift * night_w * t^2`, `t = clamp(1 - luma / knee)`, so a black pixel gains
  `lift`, the knee and everything brighter nothing; `lift <= knee / 2` keeps the curve monotone (a darker pixel never
  ends brighter; tested). `night_w` = 1 - DayCycle's daylight (or the map's `night_fixed`), so by day it does nothing.
  The table is `night_visibility` in the same json (Low: lift 0.035, knee 0.22; High: 0.075, knee 0.30; tint cool).
  The menu and the archive reels never get it (`LookPost.night_settings` needs a map the night table knows).
- **`-- --nights=off`** (user arg) plays the night as authored before this section (the BEFORE frames, an A/B).

## Tools

- `tools/luma_table.py <dir>` / `--compare <before> <after>`: per frame mean (Rec. 709 luma on the 8-bit sRGB values,
  the whole frame: the bible's §3 measure, the same weights as `tools/look/luma_stats.py`), p5 / p50 / p95, the share
  under 16 (crushed), and for a `_z20` frame the zombie: its pixels (changed against the empty frame inside the box
  the capture saved) and their mean luma against what they cover.
- `tools/zombie_crops.py <dir> <out.png>`: the zombie pairs side by side, cropped round the box, enlarged.
- `gravelight/tools_src/night_census.tscn` (headless): the Environment and moon values each map ends up with at
  midnight (`--only=map00,...`, `--at=x,y,z` for a camera in a room, `--hour=h`).
- `tools_src/capture.gd`: `--gl=<setting>=<value>` (one GLSettings value for the run, never saved), the zombie's
  screen box saved next to a `kind: zombie` shot, and the capture window forced windowed 1280x720 at -4000,-4000.
- Capture set `u23_nights` in `data/gravelight/capture_cams.json` (21 cameras).
