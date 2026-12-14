class_name PlayerCard
extends RefCounted
## UPDATE 22 section 2 (T-301; docs/gravelight/MULTIPLAYER_PROGRESSION.md, docs/u22/t301_player_card.md): the Player
## Card ("Service Record"). One renderer for every place a card shows: the lobby rows (SMALL), the Scoreboard, the
## toasts and the spectate line (MEDIUM), the editor, the exfil end card and later the After-Action Report (LARGE).
##
## A card is built from an identity (PlayerIdentity: Net.identity(pid)) plus a display name (Net.label_name(pid)):
## the calling card background, the emblem, [TAG] and name, the title, the rank badge (prestige colour, or "V<n>" past
## the last prestige), the favourite survivor's portrait and three showcase slots. Every size comes from the same
## layout (cards.json "layout", a 1000 x 200 unit card) scaled, so small / medium / large always carry the same
## fields (layout() lists them; smoke_card compares them).
##
## It is composed ONCE into an Image (native Image blits plus ImageText's glyph copies, no viewport: a headless
## SubViewport can't render, and one path means the card looks the same in tests, in the PNG export and in a window)
## and cached as an ImageTexture under a hash of the card fields + name + size. Nothing is drawn per frame: a UI just
## draws the cached texture. Animated backgrounds are FRAMES cached textures (the foreground composed once, laid
## over each background frame); texture_at(time) picks the frame, so only a card on screen ever asks for them.

enum Size { SMALL, MEDIUM, LARGE }

const CARDS: String = "res://data/gravelight/cosmetics/cards.json"
const ART_BG: String = "res://assets/ours/cards/bg/%s.jpg"
const ART_ANIM: String = "res://assets/ours/cards/bg/%s_anim.jpg"
const ART_EMBLEM: String = "res://assets/ours/cards/emblem/%s.png"
const ART_PORTRAIT: String = "res://assets/ours/cards/portrait/%s.png"
const SIZE_KEYS: PackedStringArray = ["small", "medium", "large"]
const CACHE_MAX: int = 96
const BORDER: Color = Color(0.72, 0.55, 0.25)
const KIND_WORDS: Dictionary = {"egg_": "Easter egg", "camo_": "Camo", "mapmedal_": "Map medal", "medal_": "Medal", "title_": "Title"}
const KIND_COLORS: Dictionary = {"stat_": Color(0.95, 0.86, 0.55), "egg_": Color(0.75, 0.55, 0.95), "camo_": Color(0.9, 0.75, 0.3),
	"mapmedal_": Color(0.55, 0.8, 0.95), "medal_": Color(0.95, 0.5, 0.4), "title_": Color(0.8, 0.8, 0.8)}

static var _cache: Dictionary = {}       # key -> ImageTexture
static var _order: Array = []            # keys, oldest first
static var _src: Dictionary = {}         # res path -> Image (RGBA8) or null
static var _scaled: Dictionary = {}      # "path|frame|w|h" -> Image
static var _fg: Dictionary = {}          # card key (no frame) -> Image (the foreground over a transparent card)
static var _data: Dictionary = {}        # cards.json (data())
## How many cards were composed (tests: a second ask for the same card must not compose again).
static var composed: int = 0


# ================================================================== the public API

## The card for an identity + name at a Size (SMALL / MEDIUM / LARGE), frame 0 for animated backgrounds. Cached.
static func texture(identity: Dictionary, display_name: String, size: int = Size.MEDIUM, frame: int = 0) -> Texture2D:
	return texture_px(identity, display_name, size_px(size), frame)


## The same at any pixel size (the PNG export, the exfil end card).
static func texture_px(identity_in: Dictionary, display_name: String, px: Vector2i, frame: int = 0) -> Texture2D:
	var identity: Dictionary = CustomCards.local_view(identity_in)   # T-405: the local player's own moment picture, on this screen only
	var f: int = posmod(frame, frame_count(identity))
	var key: String = cache_key(identity, display_name, px, f)
	var t: ImageTexture = _cache.get(key, null)
	if t != null:
		return t
	t = ImageTexture.create_from_image(compose(identity, display_name, px, f))
	_cache[key] = t
	_order.append(key)
	while _order.size() > CACHE_MAX:
		_cache.erase(_order.pop_front())
	return t


## The frame of an animated card for a moment `time_s` (frame 0 for a still one). Call it while drawing a visible card.
static func texture_at(identity: Dictionary, display_name: String, size: int, time_s: float) -> Texture2D:
	return texture(identity, display_name, size, frame_at(identity, time_s))


static func frame_at(identity: Dictionary, time_s: float) -> int:
	var n: int = frame_count(identity)
	return 0 if n <= 1 else int(floor(time_s * anim_fps())) % n


## The card of a player in the session (online the roster copy, offline the local profile).
## T-405: the local player's card shows the picture of a calling card or emblem made from their own moment.
static func for_pid(pid: int, size: int = Size.MEDIUM, time_s: float = 0.0) -> Texture2D:
	var id: Dictionary = Net.identity(pid)
	if pid == Net.local_player_id() and not GameState.is_bot(pid):
		id = CustomCards.local_view(id, true)
	return texture_at(id, Net.label_name(pid), size, time_s)


static func size_px(size: int) -> Vector2i:
	var s: Array = (layout_cfg().get("sizes", {}) as Dictionary).get(SIZE_KEYS[clampi(size, 0, 2)], [360, 72])
	return Vector2i(int(s[0]), int(s[1]))


static func is_animated(identity: Dictionary) -> bool:
	return frame_count(identity) > 1


## 1, or the background's frame count when it is animated and its strip exists.
static func frame_count(identity: Dictionary) -> int:
	var bg: String = str((identity.get("card", {}) as Dictionary).get("bg", ""))
	if str(art_spec("calling_card", bg).get("anim", Cosmetics.row("calling_card", bg).get("anim", ""))) == "":
		return 1
	return int(layout_cfg().get("anim_frames", 8)) if ResourceLoader.exists(ART_ANIM % bg) else 1


static func anim_fps() -> float:
	return float(layout_cfg().get("anim_fps", 8.0))


static func clear_cache() -> void:
	_data = {}
	_cache.clear()
	_order.clear()
	_fg.clear()
	_scaled.clear()


## The cache key: a hash of what the card shows (tag, rank, prestige, veteran, the card block, bot) + name + size.
static func cache_key(identity: Dictionary, display_name: String, px: Vector2i, frame: int = 0) -> String:
	return "%d|%dx%d|%d" % [_fields_hash(identity, display_name), px.x, px.y, frame]


static func _fields_hash(identity: Dictionary, display_name: String) -> int:
	var sub: Dictionary = {"tag": identity.get("tag", ""), "rank": identity.get("rank", 1), "prestige": identity.get("prestige", 0),
		"veteran": identity.get("veteran", 0), "card": identity.get("card", {}), "bot": identity.get("bot", false), "name": display_name}
	return JSON.stringify(sub).hash()


# ================================================================== data

## cards.json, read once (clear_cache() reads it again). T-385: it was read from disk and parsed on every call, and a
## card asks for it several times (its size, its frames, the layout): 1.6 ms for a card already cached, which the
## squad feed paid on every line (a survivor down, revived, a door), and part of the 15 to 27 ms of a composition.
static func data() -> Dictionary:
	if _data.is_empty() or not HitchWarm.on:
		_data = GLData.load_json(CARDS)
	return _data


static func layout_cfg() -> Dictionary:
	return data().get("layout", {}) as Dictionary


## The art spec of a calling card or emblem (its row's "art", or the legacy tables for pre-UPDATE 22 ids).
static func art_spec(kind: String, id: String) -> Dictionary:
	var row: Dictionary = Cosmetics.row(kind, id)
	if row.get("art", null) is Dictionary:
		return row["art"]
	var legacy: Dictionary = data().get("legacy_art" if kind == "calling_card" else "legacy_emblem_art", {})
	return legacy.get(id, {}) if legacy.get(id, {}) is Dictionary else {}


## The text and pictures a card shows, before any fitting: {field: value}. The same for every size.
static func fields(identity: Dictionary, display_name: String) -> Dictionary:
	var card: Dictionary = identity.get("card", {}) if identity.get("card", {}) is Dictionary else {}
	var out: Dictionary = {}
	out["bg"] = str(card.get("bg", ""))
	out["emblem"] = str(card.get("emblem", ""))
	out["portrait"] = str(card.get("favorite", ""))
	var tag: String = str(identity.get("tag", ""))
	out["tag"] = ("[%s]" % tag) if tag != "" else ""
	out["name"] = display_name if display_name.strip_edges() != "" else "Player"
	var title: String = str(card.get("title", ""))
	out["title"] = str(Cosmetics.row("title", title).get("name", "")) if title != "" else ""
	out["rank"] = str(int(identity.get("rank", 1)))
	out["badge"] = badge_text(identity)
	var sc: Array = card.get("showcase", ["", "", ""]) if card.get("showcase", null) is Array else ["", "", ""]
	var vals: Array = card.get("values", [0, 0, 0]) if card.get("values", null) is Array else [0, 0, 0]
	for i: int in 3:
		var id: String = str(sc[i]) if i < sc.size() else ""
		var line: Array = showcase_lines(id, int(vals[i]) if i < vals.size() else 0)
		out["showcase%d_main" % i] = line[0]
		out["showcase%d_sub" % i] = line[1]
	return out


## "P3", "V12" or "" (rank only).
static func badge_text(identity: Dictionary) -> String:
	var vet: int = int(identity.get("veteran", 0))
	if vet > 0:
		return "V%d" % vet
	var p: int = int(identity.get("prestige", 0))
	return ("P%d" % p) if p > 0 else ""


static func badge_color(identity: Dictionary) -> Color:
	var b: Dictionary = data().get("badge", {})
	var vet: int = int(identity.get("veteran", 0))
	if vet > 0:
		var col: Color = Color("#c8a0ff")
		for t: Variant in b.get("veteran_tiers", []):
			if t is Array and vet >= int((t as Array)[0]):
				col = Color(str((t as Array)[1]))
		return col
	var pc: Array = b.get("prestige_colors", [])
	var p: int = int(identity.get("prestige", 0))
	return Color(str(pc[clampi(p, 0, pc.size() - 1)])) if not pc.is_empty() else BORDER


## A showcase slot's two lines: [main, sub]. A stat shows its number over its name; anything else its name over
## what it is ("Easter egg", "Camo" ...). An empty slot shows a dash.
static func showcase_lines(id: String, value: int) -> Array:
	if id == "":
		return ["—", ""]
	var row: Dictionary = Cosmetics.row("showcase", id)
	if row.is_empty() and id.begins_with("title_"):
		row = Cosmetics.row("title", id)
	var nm: String = str(row.get("name", id.get_slice("_", 1).capitalize() if id.contains("_") else id))
	if id.begins_with("stat_"):
		return [_thousands(value), nm]
	for p: String in KIND_WORDS.keys():
		if id.begins_with(p):
			return [nm, str(KIND_WORDS[p])]
	return [nm, ""]


static func _thousands(n: int) -> String:
	var s: String = str(absi(n))
	var out: String = ""
	while s.length() > 3:
		out = "," + s.right(3) + out
		s = s.left(s.length() - 3)
	return ("-" if n < 0 else "") + s + out


static func _kind_color(id: String) -> Color:
	for p: String in KIND_COLORS.keys():
		if id.begins_with(p):
			return KIND_COLORS[p]
	return MenuKit.DIM


# ================================================================== layout (one list for every size)

## The card's items at a pixel size: [{field, kind ("image" / "text" / "box"), rect (Rect2, px), text, full, px,
## font, color}]. Positions and sizes are the unit layout scaled; font sizes never go under layout min_px; text is
## fitted with "..." to its box (`full` keeps the unfitted value).
static func layout(identity: Dictionary, display_name: String, size: Vector2i) -> Array:
	var L: Dictionary = layout_cfg()
	var unit: Array = L.get("unit", [1000, 200])
	var s: float = float(size.x) / float(unit[0])
	var minpx: int = int(L.get("min_px", 8))
	var f: Dictionary = fields(identity, display_name)
	var items: Array = []
	var R: Callable = func(a: Array) -> Rect2:
		return Rect2(float(a[0]) * s, float(a[1]) * s, float(a[2]) * s, float(a[3]) * s)
	var P: Callable = func(v: float) -> int:
		return maxi(minpx, roundi(v * s))
	items.append({"field": "emblem", "kind": "image", "rect": R.call(L.get("emblem", [14, 14, 172, 172])), "full": f["emblem"]})
	items.append({"field": "portrait", "kind": "image", "rect": R.call(L.get("portrait", [818, 14, 168, 172])), "full": f["portrait"]})
	var tx: float = float(L.get("text_x", 200)) * s
	var nm: Dictionary = L.get("name", {})
	var tag_px: int = P.call(float((L.get("tag", {}) as Dictionary).get("px", 34)))
	var name_px: int = P.call(float(nm.get("px", 42)))
	var base_y: float = float(nm.get("baseline", 64)) * s
	var max_w: float = float(nm.get("max_w", 460)) * s
	var tag_font: Font = MenuKit.stamp_font()
	var name_font: Font = MenuKit.font("body_bold")
	var x: float = tx
	if f["tag"] != "":
		var tw: float = ImageText.width(tag_font, f["tag"] + " ", tag_px)
		items.append({"field": "tag", "kind": "text", "rect": Rect2(x, base_y - tag_px, tw, tag_px), "text": f["tag"], "full": f["tag"],
			"px": tag_px, "font": tag_font, "color": MenuKit.GOLD})
		x += tw
	else:
		items.append({"field": "tag", "kind": "text", "rect": Rect2(x, base_y - tag_px, 0, tag_px), "text": "", "full": "", "px": tag_px, "font": tag_font, "color": MenuKit.GOLD})
	var name_fit: String = ImageText.fit(name_font, f["name"], name_px, max_w - (x - tx))
	items.append({"field": "name", "kind": "text", "rect": Rect2(x, base_y - name_px, max_w - (x - tx), name_px), "text": name_fit, "full": f["name"],
		"px": name_px, "font": name_font, "color": MenuKit.PAPER})
	var ti: Dictionary = L.get("title", {})
	var title_px: int = P.call(float(ti.get("px", 26)))
	var title_font: Font = MenuKit.type_font()
	var tmax: float = float(ti.get("max_w", 460)) * s
	items.append({"field": "title", "kind": "text", "rect": Rect2(tx, float(ti.get("baseline", 102)) * s - title_px, tmax, title_px),
		"text": ImageText.fit(title_font, f["title"], title_px, tmax), "full": f["title"], "px": title_px, "font": title_font,
		"color": MenuKit.GOLD.darkened(0.12)})
	var br: Rect2 = R.call(L.get("badge", [676, 18, 128, 106]))
	var bcol: Color = badge_color(identity)
	items.append({"field": "badge_box", "kind": "box", "rect": br, "color": bcol, "full": ""})
	var head_px: int = P.call(float(L.get("badge_head_px", 14)))
	var rank_px: int = P.call(float(L.get("badge_rank_px", 50)))
	var sub_px: int = P.call(float(L.get("badge_sub_px", 18)))
	var mono: Font = MenuKit.font("mono_bold")
	items.append(_centred("badge_head", "RANK", br, br.position.y + br.size.y * 0.24, head_px, MenuKit.font("mono"), MenuKit.DIM))
	items.append(_centred("rank", f["rank"], br, br.position.y + br.size.y * 0.7, rank_px, MenuKit.stamp_font(), MenuKit.PAPER))
	items.append(_centred("badge", f["badge"], br, br.position.y + br.size.y * 0.93, sub_px, mono, bcol))
	var sc: Dictionary = L.get("showcase", {})
	var card: Dictionary = identity.get("card", {}) if identity.get("card", {}) is Dictionary else {}
	var ids: Array = card.get("showcase", ["", "", ""]) if card.get("showcase", null) is Array else ["", "", ""]
	for i: int in 3:
		var cx: float = (float(sc.get("x", 200)) + i * (float(sc.get("w", 152)) + float(sc.get("gap", 6)))) * s
		var cy: float = float(sc.get("y", 132)) * s
		var cw: float = float(sc.get("w", 152)) * s
		var ch: float = float(sc.get("h", 54)) * s
		var id: String = str(ids[i]) if i < ids.size() else ""
		items.append({"field": "showcase%d_box" % i, "kind": "box", "rect": Rect2(cx, cy, cw, ch), "color": _kind_color(id) if id != "" else MenuKit.DIM, "full": id})
		var stat: bool = id.begins_with("stat_")
		var main_px: int = P.call(float(sc.get("value_px", 26) if stat else sc.get("name_px", 18)))
		var lab_px: int = P.call(float(sc.get("label_px", 14)))
		var pad: float = 8.0 * s
		var mf: Font = mono if stat else MenuKit.font("body_bold")
		var main_t: String = str(f["showcase%d_main" % i])
		var sub_t: String = str(f["showcase%d_sub" % i])
		items.append({"field": "showcase%d_main" % i, "kind": "text", "rect": Rect2(cx + pad, cy + ch * 0.56 - main_px, cw - pad * 1.5, main_px),
			"text": ImageText.fit(mf, main_t, main_px, cw - pad * 1.5), "full": main_t, "px": main_px, "font": mf, "color": MenuKit.PAPER})
		items.append({"field": "showcase%d_sub" % i, "kind": "text", "rect": Rect2(cx + pad, cy + ch * 0.88 - lab_px, cw - pad * 1.5, lab_px),
			"text": ImageText.fit(MenuKit.font("mono"), sub_t, lab_px, cw - pad * 1.5), "full": sub_t, "px": lab_px, "font": MenuKit.font("mono"), "color": MenuKit.DIM.lightened(0.15)})
	return items


static func _centred(field: String, text: String, box: Rect2, baseline: float, px: int, font: Font, col: Color) -> Dictionary:
	var t: String = ImageText.fit(font, text, px, box.size.x - 4.0)
	var w: float = ImageText.width(font, t, px)
	return {"field": field, "kind": "text", "rect": Rect2(box.position.x + (box.size.x - w) * 0.5, baseline - px, w, px), "text": t, "full": text,
		"px": px, "font": font, "color": col, "centred": true}


# ================================================================== composing

## The card as an Image (RGBA8), uncached. `frame`: the background frame of an animated card.
static func compose(identity: Dictionary, display_name: String, size: Vector2i, frame: int = 0) -> Image:
	composed += 1
	var bg_id: String = str((identity.get("card", {}) as Dictionary).get("bg", ""))
	var img: Image = _background(bg_id, size, frame)
	var fkey: String = "%d|%dx%d" % [_fields_hash(identity, display_name), size.x, size.y]
	var fg: Image = _fg.get(fkey, null)
	if fg == null:
		fg = _foreground(identity, display_name, size)
		if _fg.size() > CACHE_MAX:
			_fg.clear()
		_fg[fkey] = fg
	img.blend_rect(fg, Rect2i(Vector2i.ZERO, size), Vector2i.ZERO)
	return img


static func _background(bg_id_in: String, size: Vector2i, frame: int) -> Image:
	var bg_id: String = bg_id_in
	if CustomCards.is_custom_id(bg_id):   # T-405: a calling card made from the player's own moment (this screen only)
		var mine: Image = _custom_art(bg_id, size)
		if mine != null:
			return mine.duplicate()
		bg_id = Cosmetics.default_of("calling_card")   # its file is gone or unreadable: the stock default
	var anim: bool = frame > 0 or str(art_spec("calling_card", bg_id).get("anim", "")) != ""
	var path: String = ART_ANIM % bg_id if anim and ResourceLoader.exists(ART_ANIM % bg_id) else ART_BG % bg_id
	var frames: int = int(layout_cfg().get("anim_frames", 8)) if path.ends_with("_anim.jpg") else 1
	var key: String = "%s|%d|%d|%d" % [path, frame % frames, size.x, size.y]
	if _scaled.has(key):
		return (_scaled[key] as Image).duplicate()
	var src: Image = _source(path)
	var out: Image
	if src == null:
		out = Image.create(size.x, size.y, false, Image.FORMAT_RGBA8)
		out.fill(Color(0.1, 0.09, 0.08))
	else:
		var fh: int = src.get_height() / frames
		out = src.get_region(Rect2i(0, (frame % frames) * fh, src.get_width(), fh))
		out.resize(size.x, size.y, Image.INTERPOLATE_LANCZOS if size.x < src.get_width() else Image.INTERPOLATE_CUBIC)
	if _scaled.size() > 256:
		_scaled.clear()
	_scaled[key] = out
	return out.duplicate()


## An imported texture's pixels as RGBA8 (cached; null when missing).
static func _source(path: String) -> Image:
	if _src.has(path):
		return _src[path]
	var img: Image = null
	if ResourceLoader.exists(path):
		var t: Texture2D = load(path) as Texture2D
		if t != null:
			img = t.get_image()
			if img != null:
				img = img.duplicate()
				if img.is_compressed():
					img.decompress()
				img.convert(Image.FORMAT_RGBA8)
	_src[path] = img
	return img


## T-405: a custom calling card's or emblem's picture at `size` (RGBA8, cached), null when it cannot be read.
static func _custom_art(id: String, size: Vector2i) -> Image:
	var key: String = "custom|%s|%d|%d" % [id, size.x, size.y]
	if _scaled.has(key):
		return _scaled[key]
	var src: Image = CustomCards.image(id)
	if src == null or size.x < 1 or size.y < 1:
		return null
	var out: Image = src.duplicate()
	out.resize(size.x, size.y, Image.INTERPOLATE_LANCZOS if size.x < src.get_width() else Image.INTERPOLATE_CUBIC)
	if _scaled.size() > 256:
		_scaled.clear()
	_scaled[key] = out
	return out


## An emblem's picture at `size`: the stock art, a custom picture (T-405), or the default emblem when neither reads.
static func _emblem_art(id: String, size: Vector2i) -> Image:
	var em: Image = null
	if CustomCards.is_custom_id(id):
		em = _custom_art(id, size)
	elif id != "":
		em = _scaled_art(ART_EMBLEM % id, size)
	if em == null:
		em = _scaled_art(ART_EMBLEM % Cosmetics.default_of("emblem"), size)
	return em


static func _scaled_art(path: String, size: Vector2i) -> Image:
	var key: String = "%s|0|%d|%d" % [path, size.x, size.y]
	if _scaled.has(key):
		return _scaled[key]
	var src: Image = _source(path)
	if src == null or size.x < 1 or size.y < 1:
		return null
	var out: Image = src.duplicate()
	out.resize(size.x, size.y, Image.INTERPOLATE_LANCZOS if size.x < src.get_width() else Image.INTERPOLATE_CUBIC)
	_scaled[key] = out
	return out


## Everything over the background, on a transparent card: the shade, the frame, emblem, portrait, badge, showcase
## boxes and the text.
static func _foreground(identity: Dictionary, display_name: String, size: Vector2i) -> Image:
	var L: Dictionary = layout_cfg()
	var unit: Array = L.get("unit", [1000, 200])
	var s: float = float(size.x) / float(unit[0])
	var fg: Image = Image.create(size.x, size.y, false, Image.FORMAT_RGBA8)
	fg.fill(Color(0, 0, 0, 0))
	# the shade: darker on the left (emblem and name) and along the showcase band
	var sh: Dictionary = L.get("shade", {})
	var band_y: int = roundi(float(sh.get("band_y", 124)) * s)
	for x: int in size.x:
		var a: float = lerpf(float(sh.get("left", 0.62)), float(sh.get("right", 0.12)), float(x) / float(size.x))
		fg.fill_rect(Rect2i(x, 0, 1, band_y), Color(0, 0, 0, a))
		fg.fill_rect(Rect2i(x, band_y, 1, size.y - band_y), Color(0, 0, 0, maxf(a, float(sh.get("band", 0.55)))))
	var items: Array = layout(identity, display_name, size)
	for it: Dictionary in items:
		var r: Rect2i = Rect2i(Vector2i(roundi(it["rect"].position.x), roundi(it["rect"].position.y)),
			Vector2i(maxi(1, roundi(it["rect"].size.x)), maxi(1, roundi(it["rect"].size.y))))
		match str(it["kind"]):
			"box":
				_box(fg, r, it["color"] as Color, s, str(it["field"]).begins_with("showcase"))
			"image":
				if str(it["field"]) == "emblem":
					var em: Image = _emblem_art(str(it["full"]), r.size)
					if em != null:
						fg.blend_rect(em, Rect2i(Vector2i.ZERO, r.size), r.position)
						if CustomCards.is_custom_id(str(it["full"])) and CustomCards.image(str(it["full"])) != null:
							_frame(fg, r, maxi(1, roundi(3.0 * s)), BORDER)   # T-405: a square photo gets the card's frame
				else:
					_portrait(fg, r, str(it["full"]), s)
	for it2: Dictionary in items:
		if str(it2["kind"]) == "text" and str(it2.get("text", "")) != "":
			var rr: Rect2 = it2["rect"]
			ImageText.draw(fg, it2["font"] as Font, str(it2["text"]), Vector2(rr.position.x, rr.position.y + float(it2["px"])),
				int(it2["px"]), it2["color"] as Color, true)
	# the frame
	var bw: int = maxi(1, roundi(float(L.get("border", 3)) * s))
	_frame(fg, Rect2i(Vector2i.ZERO, size), bw, BORDER)
	_frame(fg, Rect2i(Vector2i(bw * 2, bw * 2), size - Vector2i(bw * 4, bw * 4)), 1, Color(BORDER, 0.35))
	return fg


static func _frame(img: Image, r: Rect2i, w: int, col: Color) -> void:
	img.fill_rect(Rect2i(r.position, Vector2i(r.size.x, w)), col)
	img.fill_rect(Rect2i(r.position + Vector2i(0, r.size.y - w), Vector2i(r.size.x, w)), col)
	img.fill_rect(Rect2i(r.position, Vector2i(w, r.size.y)), col)
	img.fill_rect(Rect2i(r.position + Vector2i(r.size.x - w, 0), Vector2i(w, r.size.y)), col)


## A dark plate with a coloured rim (the badge) or a coloured left bar (a showcase slot).
static func _box(img: Image, r: Rect2i, col: Color, s: float, chip: bool) -> void:
	var plate: Image = Image.create(r.size.x, r.size.y, false, Image.FORMAT_RGBA8)
	plate.fill(Color(0.04, 0.035, 0.03, 0.72 if chip else 0.82))
	img.blend_rect(plate, Rect2i(Vector2i.ZERO, r.size), r.position)
	var w: int = maxi(1, roundi(3.0 * s))
	if chip:
		img.fill_rect(Rect2i(r.position, Vector2i(w, r.size.y)), col)
		_frame(img, r, 1, Color(col, 0.35))
	else:
		_frame(img, r, w, col)
		_frame(img, r.grow(-w * 2), 1, Color(col, 0.5))


## The favourite survivor's portrait in a frame; no favourite: an empty plate.
static func _portrait(img: Image, r: Rect2i, survivor: String, s: float) -> void:
	var w: int = maxi(1, roundi(3.0 * s))
	var pic: Image = _scaled_art(ART_PORTRAIT % survivor, r.size) if survivor != "" else null
	if pic != null:
		img.blit_rect(pic, Rect2i(Vector2i.ZERO, r.size), r.position)
	else:
		var plate: Image = Image.create(r.size.x, r.size.y, false, Image.FORMAT_RGBA8)
		plate.fill(Color(0.05, 0.045, 0.04, 0.6))
		img.blend_rect(plate, Rect2i(Vector2i.ZERO, r.size), r.position)
	_frame(img, r, w, BORDER)


# ================================================================== PNG export (Save as PNG)

## Writes the card as a 1920 x 1080 picture and a 1080 x 1920 one for phones to user://cards/ (or `dir`). Returns
## {"landscape": path, "portrait": path} (absolute OS paths) or {} on failure.
static func export_png(identity: Dictionary, display_name: String, dir: String = "") -> Dictionary:
	var ex: Dictionary = layout_cfg().get("export", {})
	var folder: String = dir if dir != "" else str(ex.get("dir", "user://cards/"))
	if DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(folder)) != OK and not DirAccess.dir_exists_absolute(folder):
		return {}
	var stamp: String = Time.get_datetime_string_from_system(false, false).replace(":", "").replace("-", "").replace("T", "_")
	var base: String = folder.path_join("%s_%s" % [file_safe(display_name), stamp])
	var land: Array = ex.get("landscape", [1920, 1080])
	var port: Array = ex.get("portrait", [1080, 1920])
	var out: Dictionary = {}
	var a: Image = export_image(identity, display_name, Vector2i(int(land[0]), int(land[1])))
	var b: Image = export_image(identity, display_name, Vector2i(int(port[0]), int(port[1])))
	if a.save_png(base + "_landscape.png") != OK or b.save_png(base + "_portrait.png") != OK:
		return {}
	out["landscape"] = ProjectSettings.globalize_path(base + "_landscape.png")
	out["portrait"] = ProjectSettings.globalize_path(base + "_portrait.png")
	return out


static func file_safe(s: String) -> String:
	var o: String = ""
	for ch: String in s:
		if (ch >= "a" and ch <= "z") or (ch >= "A" and ch <= "Z") or (ch >= "0" and ch <= "9") or ch == "_" or ch == "-":
			o += ch
	return o if o != "" else "player"


## The export picture: the background blown up and darkened behind the card, laid out for the shape asked for.
static func export_image(identity: Dictionary, display_name: String, size: Vector2i) -> Image:
	var bg_id: String = str((identity.get("card", {}) as Dictionary).get("bg", ""))
	var src: Image = _background(bg_id, Vector2i(1000, 200), 0)
	var aspect: float = float(size.x) / float(size.y)
	var cw: int = clampi(roundi(200.0 * aspect), 8, 1000)
	var back: Image = src.get_region(Rect2i((1000 - cw) / 2, 0, cw, 200))
	back.resize(maxi(8, size.x / 24), maxi(8, size.y / 24), Image.INTERPOLATE_BILINEAR)
	back.resize(size.x, size.y, Image.INTERPOLATE_BILINEAR)
	var dark: Image = Image.create(size.x, size.y, false, Image.FORMAT_RGBA8)
	dark.fill(Color(0.02, 0.015, 0.01, 0.62))
	back.blend_rect(dark, Rect2i(Vector2i.ZERO, size), Vector2i.ZERO)
	var f: Dictionary = fields(identity, display_name)
	var stamp: Font = MenuKit.stamp_font()
	var body: Font = MenuKit.font("body_bold")
	var mono: Font = MenuKit.font("mono")
	if size.x >= size.y:
		var w: int = size.x - 160
		var card_img: Image = compose(identity, display_name, Vector2i(w, w / 5))
		var y: int = (size.y - w / 5) / 2
		back.blit_rect(card_img, Rect2i(Vector2i.ZERO, card_img.get_size()), Vector2i(80, y))
		ImageText.draw(back, stamp, "PLAYER CARD", Vector2(80, y - 36), 44, MenuKit.GOLD)
		ImageText.draw(back, mono, "CLAUDE ZOMBIES  ·  Player Card", Vector2(80, y + w / 5 + 64), 26, MenuKit.DIM)
	else:
		var em: Image = _emblem_art(str(f["emblem"]), Vector2i(440, 440))
		if em != null:
			back.blend_rect(em, Rect2i(0, 0, 440, 440), Vector2i((size.x - 440) / 2, 150))
		var cy: float = 690.0
		if str(f["tag"]) != "":
			_centre_line(back, stamp, str(f["tag"]), cy, 54, MenuKit.GOLD)
			cy += 90.0
		_centre_line(back, body, ImageText.fit(body, str(f["name"]), 76, size.x - 80), cy, 76, MenuKit.PAPER)
		cy += 70.0
		if str(f["title"]) != "":
			_centre_line(back, MenuKit.type_font(), str(f["title"]), cy, 42, MenuKit.GOLD.darkened(0.1))
		cy += 70.0
		var rk: String = "Rank %s" % f["rank"] + (("  ·  " + _badge_words(identity)) if str(f["badge"]) != "" else "")
		_centre_line(back, mono, rk, cy, 36, badge_color(identity))
		var w2: int = size.x - 80
		var card_img2: Image = compose(identity, display_name, Vector2i(w2, w2 / 5))
		back.blit_rect(card_img2, Rect2i(Vector2i.ZERO, card_img2.get_size()), Vector2i(40, int(cy) + 50))
		var sy: float = cy + 50.0 + w2 / 5.0 + 90.0
		for i: int in 3:
			var main_t: String = str(f["showcase%d_main" % i])
			if main_t == "—":
				continue
			_centre_line(back, body, main_t, sy, 52, MenuKit.PAPER)
			_centre_line(back, mono, str(f["showcase%d_sub" % i]), sy + 42.0, 28, MenuKit.DIM)
			sy += 120.0
		var pic: Image = _scaled_art(ART_PORTRAIT % str(f["portrait"]), Vector2i(300, 300)) if str(f["portrait"]) != "" else null
		if pic != null and sy + 320.0 < size.y:
			back.blit_rect(pic, Rect2i(0, 0, 300, 300), Vector2i((size.x - 300) / 2, int(sy)))
			_frame(back, Rect2i((size.x - 300) / 2, int(sy), 300, 300), 4, BORDER)
		_centre_line(back, mono, "CLAUDE ZOMBIES  ·  Player Card", size.y - 70.0, 26, MenuKit.DIM)
	_frame(back, Rect2i(Vector2i.ZERO, size), 6, BORDER)
	return back


static func _badge_words(identity: Dictionary) -> String:
	var vet: int = int(identity.get("veteran", 0))
	return ("Veteran %d" % vet) if vet > 0 else ("Prestige %d" % int(identity.get("prestige", 0)))


static func _centre_line(img: Image, font: Font, text: String, baseline: float, px: int, col: Color) -> void:
	var w: float = ImageText.width(font, text, px)
	ImageText.draw(img, font, text, Vector2((img.get_width() - w) * 0.5, baseline), px, col)


# ================================================================== pickers (the card editor)

static var _thumbs: Dictionary = {}


## A calling card's background or an emblem's picture at `size` (the editor's pickers), cached.
static func art_texture(kind: String, id: String, size: Vector2i) -> Texture2D:
	var key: String = "%s|%s|%dx%d" % [kind, id, size.x, size.y]
	if _thumbs.has(key):
		return _thumbs[key]
	var img: Image = null
	if kind == "calling_card":
		img = _background(id, size, 0)
	elif kind == "emblem":
		var e: Image = _emblem_art(id, size) if CustomCards.is_custom_id(id) else _scaled_art(ART_EMBLEM % id, size)
		img = e.duplicate() if e != null else null
	elif kind == "portrait":
		var p: Image = _scaled_art(ART_PORTRAIT % id, size)
		img = p.duplicate() if p != null else null
	var t: Texture2D = ImageTexture.create_from_image(img) if img != null else null
	_thumbs[key] = t
	return t


## A part's name as the player reads it (T-267 plain words: the old Commendation emblems read "Prestige N").
static func item_name(kind: String, id: String) -> String:
	if id == "":
		return "None"
	if CustomCards.is_custom_id(id):   # T-405
		return CustomCards.display_name(ProfileSave.profile, id)
	if kind == "emblem" and id.begins_with("commendation_"):
		return "Prestige %s" % id.trim_prefix("commendation_")
	var row: Dictionary = Cosmetics.row(kind, id)
	return str(row.get("name", id)).replace(" (animated)", "")
