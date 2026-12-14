# The icon set (UPDATE 37, T-432)

One set of icons for GRAVELIGHT's HUD, pause map, minimap, world map and perk caps. Drawn by us; no bought or
generated art in it.

## Where it lives

| What | Where |
|---|---|
| The drawings (the source) | `tools/gen_icons_u37.py`: run `python -I tools/gen_icons_u37.py` from the repo root |
| The SVGs | `assets/ours/ui/icons/<id>.svg`, plus `<id>_accent.svg` for the five two-tone tonic glyphs |
| The list | `data/gravelight/icons.json` |
| The helper | `gravelight/ui/gl_icons.gd` (`GLIcons`) |
| The test | `gravelight/tests/unit/test_gl_icons.gd` |
| Preview | `gravelight/tools_src/u37_icon_preview.tscn` (off-screen, writes `.smoke_logs/u37/`), `gravelight/tools_src/icon_sheet.gd` |

## The rules of the set

- **A 24 x 24 grid** (`viewBox 0 0 24 24`). A silhouette fills the 1.5 to 22.5 square. Strokes are 2 px (rails,
  rims), stencil cuts 1.0 to 1.4 px.
- **One bold shape at 16 px.** Details are cut-outs (negative space), never thin lines that vanish when small.
- **One colour.** Every shape is white and the game tints it (`icons.json` `tint`, or the colour the caller
  passes). A cut is an SVG mask, a real hole, so the enamel, the map or the paper shows through it.
- **Two-tone tonics** keep their second tone in `<id>_accent.svg`. The cap draws it under or over the base in its
  role colour (`ink2` = the cap's other tone, `gold`, `copper`).
- **The 14 tonic glyphs** are traced from PerkCap's T-183 glyph geometry (unit g = 10.5 px), so the caps the owner
  approved keep their silhouettes.
- **Every glyph differs in shape.** Colour is a second cue, never the only one (colour-blind players), which is why
  the tokens no longer carry letters.

## icons.json

- `icons`: id → `svg`, `tint`, `category` (tonic, buyable, place, people, vehicle, mark, badge), `name` (the word
  in the key and the tooltips), optional `accent` {`svg`, `role`, `under`}.
- `map`: sizes for the map drawings, as multiples of the canvas's icon size: `token` 1.3, `glyph` 0.64 (of the
  token), `person` 1.3, `pin` 1.55, `player` 1.5, `badge` 0.56; the heading cone (`cone_len` 3.4, `cone_deg` 32,
  `cone_alpha` 0.45); `minimap` 0.8 (the minimap draws everything at that share); the `dark` and `paper` inks.
- `map_kinds`: a map POI or live kind (MapState) → the icon it is drawn with.
- `marks`: a MapMarks order → the glyph inside its pin.
- `legend`: the pause map's key in order, `[icon, kind whose minimap colour it takes, word]`. A badge row has kind
  `""` and is drawn as a small token.

## Loading and drawing

- The SVGs have `.import` files with `importer="keep"`, so Godot copies the source into an export untouched and
  `GLIcons` reads it with `FileAccess`. A `--import` pass leaves them alone.
- `GLIcons.texture(id, px)` rasterizes at the exact pixel size (`Image.load_svg_from_string`, scale px / 24) and
  caches it by id and size (900 entries, then the cache is cleared).
- `GLIcons.screen_scale(ci)` is the canvas transform times the window's stretch. A caller asks for
  `size * screen_scale` pixels and draws them at `size`, so a 4K screen gets a sharp 2x raster, never an
  upscaled bitmap.
- Drawing helpers: `draw` (with the accent), `draw_halo`, `token` (dark disc, keyline, glyph), `badge` (lower
  right), `person` (ring, dark centre, initial; Jakub's shield), `pin` (a mark's pin with its glyph), `on(bg)` (a light
  or dark glyph by the background's luminance).

## The map hook

`ui/map/map_icons.gd` is shared with Bolt & Sprocket. It has two optional callables, `draw_hook` and
`player_hook`, that are tried first. GRAVELIGHT's HUD calls `GLIcons.install()`, which sets them. The hooks
draw only when `MapState.current()` is GRAVELIGHT (or `GLIcons.always` is set, for tools and tests). They return
false for zombies, downed players, other games and unknown kinds, so those keep the old drawing.

## Adding an icon

1. Draw it in `tools/gen_icons_u37.py` (a function under `@icon("<id>")`), run the script (`python -I
   tools/gen_icons_u37.py <id>` writes only that one).
2. Copy any `assets/ours/ui/icons/*.svg.import` next to the new SVG under the new name (the keep importer).
3. Add the id to `icons.json` `icons` (and `map_kinds` / `marks` / `legend` if the map uses it).
4. Run `test_gl_icons` and `python -I tools/assets_manifest.py`.
