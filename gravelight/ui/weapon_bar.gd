class_name WeaponBar
extends Control
## UPDATE 25 section 7 (T-356): the weapon bar across the top of the HUD. Your weapon slots (two, three with Packmule
## Porter) as side-on silhouettes with the active one framed, the Crucible tier as
## pips, then the knife and the grenades at the end. The HUD setting `weapon_bar` picks it: "top" (this bar; the
## active ammunition stays in the corner), "corner" (today's HUD, this bar hidden), "off" (neither).
##
## The bar polls the holder every frame and redraws only when what it shows changed, so a swap, a shot, a reload, a
## pick-up, a Crucible upgrade, a perk gained or lost (the third slot), the last stand's pistol, a carried body, a
## wonder weapon's heat or a teammate being watched all show without a signal to wire. It sits top centre at the HUD
## margin, between the minimap and the opposite edge, and publishes `layout_rect` / `layout_bottom` (as the Minimap
## does) so the boss bars, the AIR gauge and the card toast start under it. Pictures: assets/ours/ui/weapon_bar/
## (baked by tools_src/bake_weapon_icons.gd). Sizes and colours: ui.json "weapon_bar".

const ICON_DIR: String = "res://assets/ours/ui/weapon_bar/"
const INK: Color = Color(0.62, 0.09, 0.08)
const PAPER: Color = Color(0.93, 0.89, 0.8)

## Bottom edge (canvas px) and rect of the bar while it is shown, else 0 / empty.
static var layout_bottom: float = 0.0
static var layout_rect: Rect2 = Rect2()
static var _icons: Dictionary = {}

var hud: Hud = null
## Tests and tools: a Player to show instead of the HUD's own.
var player: Player = null
## The last model built (see model()).
var cells: Array = []
var _sig: Array = []
var _rect: Rect2 = Rect2()
var _vp: Vector2 = Vector2.ZERO
var _mm: Rect2 = Rect2()
var _txt_size: int = 0


## "top" / "corner" / "off" (anything else counts as "top").
static func mode() -> String:
	var m: String = str(GLSettings.values.get("weapon_bar", "top"))
	return m if m in ["top", "corner", "off"] else "top"


## Whether the classic corner readout (name, ammo, grenades) shows.
static func corner_shown() -> bool:
	return mode() == "corner"


## The y a HUD element that wants to sit at `top` must start at to clear the bar (the bar's bottom edge plus a gap while it shows).
static func clear_y(top: float) -> float:
	return maxf(top, layout_bottom + _c("under_gap")) if layout_bottom > 0.0 else top


static func _c(key: String) -> float:
	return float((MenuKit.cfg()["weapon_bar"] as Dictionary)[key])


## The picture of a weapon, melee or grenade id (upgraded rows use the base picture); null when none was baked.
static func icon(id: StringName) -> Texture2D:
	var base: String = String(id)
	if (GLData.table("weapons").get("upgraded", {}) as Dictionary).has(base):
		base = str(((GLData.table("weapons")["upgraded"] as Dictionary)[base] as Dictionary).get("base", base))
	if not _icons.has(base):
		var path: String = ICON_DIR + base + ".png"
		_icons[base] = load(path) as Texture2D if ResourceLoader.exists(path) else null
	return _icons[base]


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	name = "WeaponBar"
	visible = false


func _exit_tree() -> void:
	if layout_rect == _rect:
		layout_rect = Rect2()
		layout_bottom = 0.0


## Whose weapons the bar shows: the player (or the HUD's), or the teammate a bled-out player is watching.
func source() -> Player:
	var p: Player = player if player != null else (hud.player if hud != null else null)
	if p == null or not is_instance_valid(p) or p.weapons == null:
		return null
	if p.spectating and Net.session != null:
		var sp: int = Net.session.spectate_pid()
		if sp != 0 and Net.session.players.has(sp):
			var t: Player = Net.session.players[sp] as Player
			if t != null and t.weapons != null:
				return t
		return null
	return p


## What the bar shows now, one Dictionary per cell: {kind: gun|melee|nade|tactical, id, active, ammo, pips, tag, low,
## grey, w}. Pure data (the tests read it); _draw paints it.
func build_model(p: Player) -> Array:
	var out: Array = []
	var wh: WeaponHolder = p.weapons
	var slots_n: int = wh.slots.size()
	var shown: int = maxi(slots_n, clampi(wh.max_slots(), 1, int(_c("max_cells")))) if not wh.in_last_stand() else slots_n
	for i: int in shown:
		if i >= slots_n:
			out.append({"kind": "empty", "id": "", "active": false, "ammo": "", "pips": 0, "tag": "", "low": false, "grey": false, "w": _c("cell_w")})
			continue
		var w: WeaponInstance = wh.slots[i]
		var active: bool = i == wh.current_index
		var nm: String = w.display_name()
		var tag: String = ""
		var b: int = nm.find("[")
		if b >= 0 and active:
			tag = nm.substr(b + 1).trim_suffix("]")
		var grey: bool = p.carry_no_weapons or (wh.carry_limited and w.weapon_class() != &"pistol")
		out.append({"kind": "gun", "id": String(w.id), "active": active, "ammo": "",
			"pips": w.tier, "tag": tag, "low": w.mag <= int(ceil(w.mag_size() * _c("low_frac"))), "grey": grey, "w": _c("cell_w"),
			"name": nm})
	out.append({"kind": "melee", "id": String(wh.melee_id), "active": false, "ammo": "", "pips": 0, "tag": "", "low": false,
		"grey": p.carry_no_weapons, "w": _c("small_w"), "end": true})
	var cook: float = wh.cook_left()
	var gtxt: String = "x%d" % wh.grenades
	if cook >= 0.0 and GameState.has_trait(&"peg"):
		gtxt = "%.1f" % cook
	out.append({"kind": "nade", "id": "frag", "active": false, "ammo": gtxt, "pips": 0, "tag": "", "low": wh.grenades <= 0,
		"grey": p.carry_no_weapons, "w": _c("small_w")})
	if wh.tactical_id != &"":
		out.append({"kind": "tactical", "id": String(wh.tactical_id), "active": false, "ammo": "x%d" % wh.tactical_count, "pips": 0,
			"tag": "", "low": wh.tactical_count <= 0, "grey": p.carry_no_weapons, "w": _c("small_w")})
	return out


func _row_h() -> float:
	return float(MenuKit.size("hud_weapon")) + 2.0


## The bar's unscaled height.
func content_height() -> float:
	return _c("pad") + _c("icon_h") + _row_h() + 2.0


func content_width(m: Array) -> float:
	var w: float = 0.0
	for i: int in m.size():
		w += float((m[i] as Dictionary)["w"]) + (_c("gap") if i > 0 else 0.0)
		if bool((m[i] as Dictionary).get("end", false)):
			w += _c("end_gap") - _c("gap")
	return w


func _process(_delta: float) -> void:
	var p: Player = source() if mode() == "top" else null
	if p == null:
		_hide()
		return
	var m: Array = build_model(p)
	var vp: Vector2 = get_viewport_rect().size
	var mm: Rect2 = _minimap_rect()
	var ts: int = MenuKit.size("hud_weapon")
	if m != _sig or vp != _vp or mm != _mm or ts != _txt_size or not visible:
		_sig = m
		_vp = vp
		_mm = mm
		_txt_size = ts
		cells = m
		_place(vp, mm)
		visible = true
		queue_redraw()


func _hide() -> void:
	if visible:
		visible = false
	if layout_rect == _rect or not visible:
		layout_rect = Rect2()
		layout_bottom = 0.0
	_sig = []
	cells = []


func _minimap_rect() -> Rect2:
	if bool(GLSettings.values.get("classic_hud", false)):
		return Rect2()
	return Minimap.layout_rect


## Top centre at the HUD margin, inside the band between the minimap and the opposite margin; shrunk to fit.
func _place(vp: Vector2, mm: Rect2) -> void:
	var mg: Vector2 = MenuKit.hud_margin(vp)
	var left: float = mg.x
	var right: float = vp.x - mg.x
	if mm.size.x > 0.0:
		if mm.get_center().x < vp.x * 0.5:
			left = maxf(left, mm.end.x + _c("edge_gap"))
		else:
			right = minf(right, mm.position.x - _c("edge_gap"))
	var cw: float = content_width(cells)
	var k: float = clampf((right - left) / maxf(1.0, cw), _c("min_scale"), 1.0)
	var w: float = cw * k
	var x: float = clampf(vp.x * 0.5 - w * 0.5, left, maxf(left, right - w))
	size = Vector2(cw, content_height())
	scale = Vector2(k, k)
	pivot_offset = Vector2.ZERO
	position = Vector2(x, mg.y)
	_rect = Rect2(position, size * k)
	layout_rect = _rect
	layout_bottom = _rect.end.y


## Screen rect of cell i (tests).
func cell_rect(i: int) -> Rect2:
	var x: float = 0.0
	for j: int in i:
		x += float((cells[j] as Dictionary)["w"]) + (_c("end_gap") if bool((cells[j + 1] as Dictionary).get("end", false)) else _c("gap"))
	var k: float = scale.x
	return Rect2(position + Vector2(x, 0.0) * k, Vector2(float((cells[i] as Dictionary)["w"]), size.y) * k)


func _draw() -> void:
	var x: float = 0.0   # literal-ok: drawing detail (alphas, line widths) of the bar
	var h: float = size.y
	var font: Font = MenuKit.font("mono_bold")
	var fs: int = MenuKit.size("hud_weapon")
	var tfs: int = MenuKit.size("hud_debug")
	var pad: float = _c("pad")
	var ih: float = _c("icon_h")
	for i: int in cells.size():
		var c: Dictionary = cells[i]
		var w: float = float(c["w"])
		if i > 0:
			x += _c("end_gap") if bool(c.get("end", false)) else _c("gap")
		var active: bool = bool(c["active"])
		var grey: float = _c("grey") if bool(c["grey"]) else 1.0   # literal-ok: drawing detail (alphas, line widths) of the bar
		var r: Rect2 = Rect2(x, 0.0, w, h)   # literal-ok: drawing detail (alphas, line widths) of the bar
		draw_rect(r, Color(0.05, 0.04, 0.03, (_c("plate_active_a") if active else _c("plate_a")) * (1.0 if grey >= 1.0 else 0.8)))   # literal-ok: drawing detail (alphas, line widths) of the bar
		var fp: float = _c("frame_px")
		if active:
			draw_rect(r.grow(-fp * 0.5), PAPER, false, fp)   # the active slot: a frame, a bigger picture, full brightness   # literal-ok: drawing detail (alphas, line widths) of the bar
		else:
			draw_rect(r.grow(-0.5), Color(PAPER, 0.25 * grey), false, 1.0)   # literal-ok: drawing detail (alphas, line widths) of the bar
		var kind: String = str(c["kind"])
		if kind == "empty":
			draw_string(font, Vector2(x, pad + ih * 0.7 + 4.0), "—", HORIZONTAL_ALIGNMENT_CENTER, w, fs, Color(PAPER, 0.35))   # literal-ok: drawing detail (alphas, line widths) of the bar
			x += w
			continue
		var tex: Texture2D = icon(StringName(str(c["id"])))
		var dim: float = (1.0 if active else _c("dim")) * grey   # literal-ok: drawing detail (alphas, line widths) of the bar
		var isz: Vector2 = Vector2(ih * _c("icon_aspect"), ih)
		var cap: float = (w - pad * 2.0)   # literal-ok: drawing detail (alphas, line widths) of the bar
		var sc: float = (1.0 if active else _c("inactive_icon"))   # literal-ok: drawing detail (alphas, line widths) of the bar
		if kind != "gun":
			isz = Vector2(ih * _c("small_icon") * _c("icon_aspect"), ih * _c("small_icon"))
		isz *= sc
		if isz.x > cap:
			isz *= cap / isz.x
		var ipos: Vector2 = Vector2(x + (w - isz.x) * 0.5, pad + (ih - isz.y) * 0.5)   # literal-ok: drawing detail (alphas, line widths) of the bar
		if kind == "gun":
			ipos.y = (h - isz.y) * 0.5
		if kind == "gun" and int(c["pips"]) > 0:
			ipos.x = minf(ipos.x, x + w - pad - isz.x - 2.0 * _c("pip") - 2.0)   # literal-ok: drawing detail (alphas, line widths) of the bar
			ipos.x = maxf(ipos.x, x + pad)
			if isz.x > w - pad * 2.0 - _c("pip") * 3.0:   # literal-ok: drawing detail (alphas, line widths) of the bar
				isz *= (w - pad * 2.0 - _c("pip") * 3.0) / isz.x   # literal-ok: drawing detail (alphas, line widths) of the bar
		if tex != null:
			draw_texture_rect(tex, Rect2(ipos, isz), false, Color(PAPER, dim))
		else:
			draw_string(font, Vector2(x, pad + ih * 0.7), str(c.get("name", c["id"])), HORIZONTAL_ALIGNMENT_CENTER, w, tfs, Color(PAPER, dim))   # literal-ok: drawing detail (alphas, line widths) of the bar
		# Crucible tier: diamonds down the right side, filled for each tier held, hollow for the rest (shape, not colour)
		if kind == "gun":
			ipos.y = (h - isz.y) * 0.5
		if kind == "gun" and int(c["pips"]) > 0:
			var np: int = WeaponInstance.max_tier()
			var ps: float = _c("pip")
			for t: int in np:
				var cx: float = x + w - pad - ps
				var cy: float = pad + ps + float(np - 1 - t) * (ps * 2.4) + (ih - float(np) * ps * 2.4) * 0.5   # literal-ok: drawing detail (alphas, line widths) of the bar
				var pts: PackedVector2Array = [Vector2(cx, cy - ps), Vector2(cx + ps, cy), Vector2(cx, cy + ps), Vector2(cx - ps, cy)]
				if t < int(c["pips"]):
					draw_colored_polygon(pts, Color(0.95, 0.86, 0.55, grey))   # literal-ok: drawing detail (alphas, line widths) of the bar
				pts.append(pts[0])
				draw_polyline(pts, Color(0.95, 0.86, 0.55, grey), 1.2)   # literal-ok: drawing detail (alphas, line widths) of the bar
		# the wonder weapons' heat / the underbarrel / the fire mode (what the corner readout shows after the name)
		if str(c["tag"]) != "":
			var tg: String = str(c["tag"])
			var tw: float = font.get_string_size(tg, HORIZONTAL_ALIGNMENT_LEFT, -1, tfs).x
			draw_rect(Rect2(x + 2.0, 2.0, tw + 6.0, float(tfs) + 2.0), Color(0, 0, 0, 0.6))   # literal-ok: drawing detail (alphas, line widths) of the bar
			draw_string(font, Vector2(x + 5.0, 2.0 + float(tfs) * 0.9), tg, HORIZONTAL_ALIGNMENT_LEFT, -1, tfs,   # literal-ok: drawing detail (alphas, line widths) of the bar
				Color(1.0, 0.68, 0.36) if tg.begins_with("HEAT") or tg == "OVERHEATED" else PAPER)   # literal-ok: drawing detail (alphas, line widths) of the bar
		var txt: String = str(c["ammo"])
		if txt != "":
			var col: Color = INK.lightened(0.25) if bool(c["low"]) else PAPER   # literal-ok: drawing detail (alphas, line widths) of the bar
			col.a = dim if not active else 1.0   # literal-ok: drawing detail (alphas, line widths) of the bar
			var ty: float = h - 4.0 - float(fs) * 0.18   # literal-ok: drawing detail (alphas, line widths) of the bar
			var oc: Color = Color(0, 0, 0, 0.8)   # literal-ok: drawing detail (alphas, line widths) of the bar
			draw_string_outline(font, Vector2(x, ty), txt, HORIZONTAL_ALIGNMENT_CENTER, w, fs, 3, oc)   # literal-ok: drawing detail (alphas, line widths) of the bar
			draw_string(font, Vector2(x, ty), txt, HORIZONTAL_ALIGNMENT_CENTER, w, fs, col)
		x += w
