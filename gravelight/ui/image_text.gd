class_name ImageText
extends RefCounted
## UPDATE 22 section 2 (T-301): text drawn straight into an Image, no viewport and no renderer, so a Player Card
## composes the same way headless (tests, smokes, PNG export) and in a window. The string is shaped by the
## TextServer (kerning, fallbacks, the font's variation), and each glyph is copied out of the font's own glyph cache
## image (FreeType rasterises it on the CPU; font_get_texture_image works without a GPU), tinted once per
## font/size/colour (cached) and alpha-blended with Image.blend_rect.

static var _tinted: Dictionary = {}   # "rid|px|glyph|color" -> Image (RGBA8), or null for an empty glyph
const TINT_CACHE_MAX: int = 4096


## Width in pixels of `text` at `px` in `font` (what draw() will cover).
static func width(font: Font, text: String, px: int) -> float:
	if font == null or text == "":
		return 0.0
	return font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x


## `text` cut with "..." so it is at most `max_w` pixels wide (max_w <= 0: unchanged).
static func fit(font: Font, text: String, px: int, max_w: float) -> String:
	if max_w <= 0.0 or width(font, text, px) <= max_w:
		return text
	var t: String = text
	while t.length() > 1 and width(font, t + "...", px) > max_w:
		t = t.left(t.length() - 1)
	return t.strip_edges() + "..."


## Draws `text` with its baseline's left end at `pos` into `img` (RGBA8). `shadow`: a dark copy 1 px (scaled) down
## and right first, for legibility over a busy background. Returns the advance (pixels).
static func draw(img: Image, font: Font, text: String, pos: Vector2, px: int, color: Color, shadow: bool = true) -> float:
	if font == null or text == "" or px <= 0:
		return 0.0
	if shadow:
		var off: float = maxf(1.0, roundf(px / 18.0))
		_draw_run(img, font, text, pos + Vector2(off, off), px, Color(0, 0, 0, color.a * 0.75))
	return _draw_run(img, font, text, pos, px, color)


static func _draw_run(img: Image, font: Font, text: String, pos: Vector2, px: int, color: Color) -> float:
	var ts: TextServer = TextServerManager.get_primary_interface()
	var sh: RID = ts.create_shaped_text()
	ts.shaped_text_add_string(sh, text, font.get_rids(), px)
	var glyphs: Array = ts.shaped_text_get_glyphs(sh)
	var x: float = pos.x
	for g: Dictionary in glyphs:
		var adv: float = float(g.get("advance", 0.0)) * float(g.get("repeat", 1))
		var gi: int = int(g.get("index", 0))
		var frid: RID = g.get("font_rid", RID())
		if gi != 0 and frid.is_valid() and (int(g.get("flags", 0)) & TextServer.GRAPHEME_IS_VIRTUAL) == 0:
			var fs: int = int(g.get("font_size", px))
			var gimg: Image = _glyph(ts, frid, fs, gi, color)
			if gimg != null:
				var size2: Vector2i = Vector2i(fs, 0)
				var off: Vector2 = ts.font_get_glyph_offset(frid, size2, gi)
				var go: Vector2 = g.get("offset", Vector2.ZERO)
				var dst: Vector2i = Vector2i(roundi(x + off.x + go.x), roundi(pos.y + off.y + go.y))
				img.blend_rect(gimg, Rect2i(Vector2i.ZERO, gimg.get_size()), dst)
		x += adv
	ts.free_rid(sh)
	return x - pos.x


## A glyph as a tinted RGBA8 image (alpha = coverage x color.a), cached; null for blank glyphs.
static func _glyph(ts: TextServer, frid: RID, fs: int, gi: int, color: Color) -> Image:
	var key: String = "%d|%d|%d|%s" % [frid.get_id(), fs, gi, color.to_html(true)]
	if _tinted.has(key):
		return _tinted[key]
	var size2: Vector2i = Vector2i(fs, 0)
	var tex_i: int = ts.font_get_glyph_texture_idx(frid, size2, gi)
	var out: Image = null
	if tex_i >= 0:
		var uv: Rect2 = ts.font_get_glyph_uv_rect(frid, size2, gi)
		var atlas: Image = ts.font_get_texture_image(frid, size2, tex_i)
		if atlas != null and uv.size.x >= 1.0 and uv.size.y >= 1.0:
			var r: Rect2i = Rect2i(Vector2i(roundi(uv.position.x), roundi(uv.position.y)), Vector2i(roundi(uv.size.x), roundi(uv.size.y)))
			var src: Image = atlas.get_region(r)
			if src.get_format() != Image.FORMAT_LA8:
				src.convert(Image.FORMAT_LA8)
			var data: PackedByteArray = src.get_data()
			var n: int = r.size.x * r.size.y
			var px: PackedByteArray = PackedByteArray()
			px.resize(n * 4)
			var cr: int = int(color.r8)
			var cg: int = int(color.g8)
			var cb: int = int(color.b8)
			var ca: float = color.a
			for i: int in n:
				var j: int = i * 4
				px[j] = cr
				px[j + 1] = cg
				px[j + 2] = cb
				px[j + 3] = int(float(data[i * 2 + 1]) * ca)
			out = Image.create_from_data(r.size.x, r.size.y, false, Image.FORMAT_RGBA8, px)
	if _tinted.size() >= TINT_CACHE_MAX:
		_tinted.clear()
	_tinted[key] = out
	return out
