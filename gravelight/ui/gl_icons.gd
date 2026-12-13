class_name GLIcons
extends RefCounted
## UPDATE 37 (T-432): the game's one icon set. data/gravelight/icons.json lists every icon (id -> an SVG under
## assets/ours/ui/icons/, its default tint, category and name); this helper rasterizes an icon at the size it is
## drawn at on the screen (canvas size x the canvas and window scale, so a 4K screen gets a 4K raster, never a 1080p
## bitmap stretched) and caches the texture per id and pixel size.
##
## Users: PerkCap (the tonic glyph on every cap), the pause map (legend, squad portraits, state badges) and, through
## MapIcons.draw_hook / player_hook (install()), every map icon on the minimap and the pause map in a GRAVELIGHT match:
## places as discs with their glyph, squad members as portrait rings, marks as pins with the mark's glyph, the
## player as an arrow with a heading cone (T-433). B&S keeps MapIcons' own drawing (the hooks pass on any other game).
##
## The SVGs are plain files (their .import says "keep"), read with FileAccess and rasterized by Image.load_svg_from_string.

const PATH: String = "res://data/gravelight/icons.json"
const GRID: float = 24.0
## Textures kept before the cache starts again (sizes are few: HUD, caps and map icons each use a handful).
const MAX_CACHE: int = 900

static var _cfg: Dictionary = {}
static var _svg: Dictionary = {}     # res path -> SVG text
static var _tex: Dictionary = {}     # "id|accent|px" -> ImageTexture (or null when it failed)
static var _warned: Dictionary = {}
static var _cols: Dictionary = {}    # "#rrggbb" -> Color


# ================================================================== the data

static func cfg() -> Dictionary:
	if _cfg.is_empty():
		_cfg = GLData.load_json(PATH)
	return _cfg


## Drops the parsed data and every cached texture (tests, or after icons.json changed).
static func reload() -> void:
	_cfg = {}
	_svg.clear()
	_tex.clear()
	_cols.clear()


static func ids() -> PackedStringArray:
	return PackedStringArray((cfg().get("icons", {}) as Dictionary).keys())


static func has(id: String) -> bool:
	return (cfg().get("icons", {}) as Dictionary).has(id)


static func entry(id: String) -> Dictionary:
	return (cfg().get("icons", {}) as Dictionary).get(id, {})


static func tint(id: String) -> Color:
	return _color(str(entry(id).get("tint", "#ffffff")))


static func category(id: String) -> String:
	return str(entry(id).get("category", ""))


static func display_name(id: String) -> String:
	return str(entry(id).get("name", id.capitalize()))


## The res:// path of an icon's SVG ("" when there is none); `accent` asks for its second-colour layer.
static func svg_path(id: String, accent: bool = false) -> String:
	var e: Dictionary = entry(id)
	var f: String = str((e.get("accent", {}) as Dictionary).get("svg", "")) if accent else str(e.get("svg", ""))
	if f == "":
		return ""
	return str(cfg().get("dir", "res://assets/ours/ui/icons/")).path_join(f)


## The icon a map kind (MapState POI / live kind) is drawn with ("" = none: MapIcons draws it).
static func for_map_kind(kind: String) -> String:
	return str((cfg().get("map_kinds", {}) as Dictionary).get(kind, ""))


## The glyph of a MapMarks kind ("go" -> "go_here"; "" when unknown).
static func for_mark(kind: String) -> String:
	return str((cfg().get("marks", {}) as Dictionary).get(kind, ""))


## The pause map's key: [[icon id, the map kind whose colour it takes ("" = the icon's tint), the word], ...].
static func legend() -> Array:
	return cfg().get("legend", []) as Array


## A number of icons.json "map" (the map style), with a default.
static func map_style(key: String, default: float) -> float:
	return float((cfg().get("map", {}) as Dictionary).get(key, default))


static func dark(a: float = 1.0) -> Color:
	var c: Color = _color(str((cfg().get("map", {}) as Dictionary).get("dark", "#1c1714")))
	c.a = a
	return c


static func paper(a: float = 1.0) -> Color:
	var c: Color = _color(str((cfg().get("map", {}) as Dictionary).get("paper", "#f3ead2")))
	c.a = a
	return c


## The glyph colour that reads on a fill of `bg`: paper on dark fills, the dark tone on light ones.
static func on(bg: Color) -> Color:
	return dark(bg.a) if bg.get_luminance() > 0.55 else paper(bg.a)


static func _color(hex: String) -> Color:
	var c: Variant = _cols.get(hex)
	if c == null:
		c = Color(hex)
		_cols[hex] = c
	return c


# ================================================================== rasters

## The icon rasterized at exactly `px` x `px`, white on transparent (the accent layer when asked); null if missing.
static func image(id: String, px: int, accent: bool = false) -> Image:
	var path: String = svg_path(id, accent)
	if path == "":
		return null
	var txt: String = str(_svg.get(path, ""))
	if txt == "":
		txt = FileAccess.get_file_as_string(path)
		if txt == "":
			if not _warned.has(path):
				_warned[path] = true
				push_warning("GLIcons: can't read %s" % path)
			return null
		_svg[path] = txt
	var img: Image = Image.new()
	if img.load_svg_from_string(txt, float(maxi(px, 1)) / GRID) != OK or img.is_empty():
		if not _warned.has(path + "#svg"):
			_warned[path + "#svg"] = true
			push_warning("GLIcons: can't rasterize %s" % path)
		return null
	return img


## The icon as a texture `px` physical pixels across (rounded; cached), or null when it is missing.
static func texture(id: String, px: float, accent: bool = false) -> Texture2D:
	var n: int = clampi(roundi(px), 4, 512)
	var key: String = "%s|%d|%d" % [id, int(accent), n]
	if _tex.has(key):
		return _tex[key]
	if _tex.size() >= MAX_CACHE:
		_tex.clear()
	var img: Image = image(id, n, accent)
	var tex: ImageTexture = ImageTexture.create_from_image(img) if img != null else null
	_tex[key] = tex
	return tex


## Canvas units -> physical pixels for `ci` (its canvas transform x the window's stretch): a 4K window with the
## 1080p canvas_items stretch gives 2.
static func screen_scale(ci: CanvasItem) -> float:
	if ci == null or not ci.is_inside_tree():
		return 1.0
	var k: float = absf(ci.get_global_transform_with_canvas().get_scale().x)
	var vp: Viewport = ci.get_viewport()
	if vp != null:
		k *= absf(vp.get_final_transform().get_scale().x)
	return k if k > 0.01 else 1.0


# ================================================================== drawing

## Draws icon `id` centred at `c`, `s` canvas units across, in `col`; a two-tone icon's accent layer in `accent`
## (alpha 0 = `col`). False when the icon is missing (the caller can fall back).
static func draw(ci: CanvasItem, id: String, c: Vector2, s: float, col: Color = Color.WHITE, accent: Color = Color(0, 0, 0, 0)) -> bool:
	if s <= 0.5 or col.a <= 0.0:
		return false
	var e: Dictionary = entry(id)
	if e.is_empty():
		return false
	var px: float = s * screen_scale(ci)
	var base: Texture2D = texture(id, px)
	if base == null:
		return false
	var r: Rect2 = Rect2(c - Vector2(s, s) * 0.5, Vector2(s, s))
	var ae: Dictionary = e.get("accent", {})
	var at: Texture2D = texture(id, px, true) if not ae.is_empty() else null
	var ac: Color = accent if accent.a > 0.0 else col
	var under: bool = bool(ae.get("under", false))
	if at != null and under:
		ci.draw_texture_rect(at, r, false, ac)
	ci.draw_texture_rect(base, r, false, col)
	if at != null and not under:
		ci.draw_texture_rect(at, r, false, ac)
	return true


## The icon's silhouette widened by `w` (eight offset copies) in `col`: a keyline / halo under a draw().
static func draw_halo(ci: CanvasItem, id: String, c: Vector2, s: float, col: Color, w: float) -> void:
	for i: int in 8:
		draw(ci, id, c + Vector2.from_angle(TAU * float(i) / 8.0) * w, s, col, col)


## A place on the map: a disc `d` across in `fill` with a dark keyline and the glyph on it.
static func token(ci: CanvasItem, id: String, c: Vector2, d: float, fill: Color) -> void:
	var r: float = d * 0.5
	ci.draw_circle(c, r + maxf(1.0, d * map_style("keyline", 0.09)), dark(0.9 * fill.a), true, -1.0, true)
	ci.draw_circle(c, r, fill, true, -1.0, true)
	draw(ci, id, c, d * map_style("glyph", 0.64), on(fill))


## A state badge (lock, check, no_power) at the lower right of a disc `d` across centred at `c`.
static func badge(ci: CanvasItem, id: String, c: Vector2, d: float, fill: Color, a: float = 1.0) -> void:
	var b: float = d * map_style("badge", 0.56)
	var bc: Vector2 = c + Vector2(d * 0.36, d * 0.3)
	ci.draw_circle(bc, b * 0.5 + maxf(1.0, b * 0.1), paper(0.95 * a), true, -1.0, true)
	ci.draw_circle(bc, b * 0.5, Color(fill, a), true, -1.0, true)
	draw(ci, id, bc, b * 0.72, on(Color(fill, a)))


## A squad member: a ring in their colour round a dark portrait with their initial (Jakub: his shield).
static func person(ci: CanvasItem, kind: String, c: Vector2, d: float, col: Color, initial: String) -> void:
	var r: float = d * 0.5
	ci.draw_circle(c, r + maxf(1.0, d * 0.07), dark(0.9 * col.a), true, -1.0, true)
	ci.draw_circle(c, r, col, true, -1.0, true)
	ci.draw_circle(c, r * 0.7, dark(col.a), true, -1.0, true)
	if kind == "jakub" or initial == "":
		draw(ci, "jakub" if kind == "jakub" else "bot", c, d * 0.58, Color(col.lightened(0.25), col.a))
		return
	var f: Font = MenuKit.font("body_bold")
	var fs: int = maxi(7, int(d * 0.5))
	var t: String = initial.substr(0, 1).to_upper()
	var w: float = f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var at: Vector2 = c + Vector2(-w * 0.5, (f.get_ascent(fs) - f.get_descent(fs)) * 0.5)
	ci.draw_string(f, at, t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(col.lightened(0.35), col.a))


## A mark: the pin `d` tall in the mark's colour, its tip under `c`, the mark kind's glyph in the head.
static func pin(ci: CanvasItem, c: Vector2, d: float, col: Color, mark: String) -> void:
	draw_halo(ci, "mark_pin", c, d, dark(0.85 * col.a), maxf(1.0, d * 0.05))
	draw(ci, "mark_pin", c, d, col)
	var g: String = for_mark(mark)
	if g != "":
		draw(ci, g, c + Vector2(0.0, -d * 0.108), d * 0.44, on(col))


# ================================================================== the map hooks (T-433)

static func install() -> void:
	MapIcons.draw_hook = Callable(GLIcons, &"map_hook")
	MapIcons.player_hook = Callable(GLIcons, &"player_hook")


## Tools and tests: draw the map icons the set's way without a match running.
static var always: bool = false


## Only a GRAVELIGHT match's maps use the set (B&S shares MapIcons).
static func _ours() -> bool:
	if always:
		return true
	var ms: MapState = MapState.current()
	return ms != null and ms.game == "gravelight"


## MapIcons.draw_hook: draws `kind` the set's way and returns true, or false to leave it to MapIcons (zombie blips,
## the downed cross with its bleed-out ring, B&S kinds, another game).
static func map_hook(ci: CanvasItem, kind: String, p: Vector2, s: float, col: Color, opts: Dictionary) -> bool:
	if kind == "zombie" or kind == "downed" or not _ours():
		return false
	var id: String = for_map_kind(kind)
	if id == "" or not has(id):
		return false
	if _on_minimap(ci):   # the 250 px minimap: smaller discs so the squad and the marks round you stay apart
		s *= map_style("minimap", 0.8)
	var d: float = s * map_style("token", 1.3)
	match kind:
		"ally", "bot", "jakub":
			d = s * map_style("person", 1.3)
			person(ci, kind, p, d, col, str(opts.get("initial", "")))
		"marker":
			d = s * map_style("pin", 1.55)
			pin(ci, p, d, col, str(opts.get("mark", "")))
		"door", "gate":
			if bool(opts.get("open", false)):   # open: a hollow ring, the glyph in the door's colour
				var r: float = d * 0.5
				ci.draw_circle(p, r + maxf(1.0, d * map_style("keyline", 0.09)), dark(0.5 * col.a), true, -1.0, true)
				ci.draw_circle(p, r, paper(0.92 * col.a), true, -1.0, true)
				ci.draw_arc(p, r - maxf(1.0, d * 0.06), 0.0, TAU, 24, col, maxf(1.5, d * 0.12), true)
				draw(ci, id, p, d * map_style("glyph", 0.64), col)
			else:
				token(ci, id, p, d, col)
				if bool(opts.get("locked", false)):
					badge(ci, "lock", p, d, dark(), col.a)
		"perk":
			var sub: String = str(opts.get("sub", ""))
			if sub != "" and PerkCap.has_glyph(StringName(sub)):   # the tonic's own cap, as on the HUD
				PerkCap.draw_cap(ci, p, d * 0.56, StringName(sub), false, null, col.a)
			else:
				token(ci, id, p, d, col)
		_:
			token(ci, id, p, d, col)
	if bool(opts.get("up", false)) or bool(opts.get("down", false)):
		MapIcons.chevron(ci, p + Vector2(d * 0.42, d * 0.34), s * 0.55, bool(opts.get("up", false)), Color(col.r, col.g, col.b, maxf(0.6, col.a)))
	return true


## Whether `ci` draws on the minimap (a MapCanvas that pins icons to its rim; the pause map doesn't).
static func _on_minimap(ci: CanvasItem) -> bool:
	var n: Node = ci.get_parent()
	for i: int in 3:
		if n == null:
			return false
		if n is MapCanvas:
			return (n as MapCanvas).clamp_to_rim
		n = n.get_parent()
	return false


## MapIcons.player_hook: the heading cone (a fan fading out ahead, with its two edges) and the arrow with a paper
## halo, so it stays on top of the squad's rings.
static func player_hook(ci: CanvasItem, p: Vector2, dir: Vector2, s: float, col: Color) -> bool:
	if not _ours() or not has("player"):
		return false
	var f: Vector2 = dir.normalized() if dir.length() > 0.001 else Vector2.UP
	var length: float = s * map_style("cone_len", 3.4)
	var half: float = deg_to_rad(map_style("cone_deg", 32.0))
	var a0: float = map_style("cone_alpha", 0.45) * col.a
	var pts: PackedVector2Array = PackedVector2Array([p])
	var cols: PackedColorArray = PackedColorArray([Color(col, a0)])
	for i: int in 13:
		var a: float = -half + 2.0 * half * float(i) / 12.0
		pts.append(p + f.rotated(a) * length)
		cols.append(Color(col, 0.0))
	ci.draw_polygon(pts, cols)
	for sgn: float in [-1.0, 1.0]:   # the edges, fading out
		ci.draw_polyline_colors(PackedVector2Array([p, p + f.rotated(half * sgn) * length]),
			PackedColorArray([Color(col, a0 * 1.4), Color(col, 0.0)]), maxf(1.0, s * 0.05), true)
	var d: float = s * map_style("player", 1.5) / 1.15   # MapCanvas hands the player 1.15 x the icon size
	ci.draw_set_transform(p, Vector2.UP.angle_to(f), Vector2.ONE)
	draw_halo(ci, "player", Vector2.ZERO, d, paper(0.95 * col.a), maxf(1.5, d * 0.1))
	draw_halo(ci, "player", Vector2.ZERO, d, dark(0.9 * col.a), maxf(0.8, d * 0.04))
	draw(ci, "player", Vector2.ZERO, d, col)
	ci.draw_set_transform_matrix(Transform2D.IDENTITY)
	return true
