class_name JetHud
extends CanvasLayer
## T-295, rebuilt in T-333 (UPDATE 23 §3): the pilot's flight instruments (the pilot's machine only), in the game's own
## look (docs/gravelight/UI_KIT.md: paper text on a dark outline, the mono face for numbers, gold for what the pilot
## steers by, amber for caution, the ink red for danger), on the 1920x1080 canvas and kept to the corners so the
## middle of the screen is the sky's (and §8's landing guide's, its own node on top of this one).
##   bottom left   speed (km/h, scaled: JetFlight.shown_kmh) and height over the ground, big; G and angle of attack
##                 small with the BUFFET / STALL lamps; the throttle lever with each engine's spool beside it (amber
##                 smoking, red burning, dark when out); fuel (a bar, amber low, red critical)
##   bottom right  the cannon's rounds and the bombs; GEAR / FLAPS / BRAKE lamps; the airframe by parts: a plan of the
##                 flying wing, each part tinted by what it has left (engines, wings, the elevons for the controls, the
##                 tank, the gear), an engine on fire flashing, one shot out crossed
##   centre        the aim circle (mouse-aim: where the pilot wants the nose) and the gun marker (where the guns meet,
##                 JetFlight.gun_point), the lead marker on the demon nearest the gun line (setting jet_lead_indicator:
##                 where a round fired now meets it, tied to its bracket), the bomb sight, brackets on the demons in view
##                 and arrows to the others
##   top centre    JetFlight.warn, the one warning line (STALL, PULL UP, BOUNDARY, FUEL, ...); the how-to on the first
##                 flights
## Sizes are canvas pixels from the type scale, never under the Small text floor (MenuKit.text_floor): at 1280x720 the
## smallest print is 12 real pixels. Nothing here copies another game's HUD.

const PAPER: Color = Color(0.93, 0.89, 0.8)
const DIM: Color = Color(0.7, 0.67, 0.6)
const GOLD: Color = Color(0.95, 0.82, 0.45)
const AMBER: Color = Color(1.0, 0.68, 0.22)
const RED: Color = Color(0.95, 0.27, 0.2)
const DARK: Color = Color(0.03, 0.03, 0.04, 0.85)
const AIM: Color = Color(0.96, 0.95, 0.92, 0.9)
const DEMON: Color = Color(1.0, 0.3, 0.2, 0.95)

var flight: Node = null
var warn: String = ""
var howto: String = ""
var last: Dictionary = {}               # the last readout drawn (tests)
var reticles_external: bool = false     # UPDATE 27 (T-363): the aim circle and the gun marker are drawn by JetAssistHud (Easy, Assisted)
var targets_drawn_elsewhere: bool = false   # UPDATE 27 (T-365): JetTargetHud draws the marks, the lead and the bomb point
var _howto_t: float = 0.0
var _draw: Control = null
var _warn: Label = null
var _howto: Label = null
var _t: float = 0.0
var _mono: Font = null
var _type: Font = null


func _ready() -> void:
	layer = 6
	_draw = Control.new()
	_draw.set_anchors_preset(Control.PRESET_FULL_RECT)
	_draw.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_draw.draw.connect(_on_draw)
	add_child(_draw)
	_mono = MenuKit.mono_font()
	_type = MenuKit.type_font()
	_warn = _label(Vector2(-450, 110), Vector2(900, 60), HORIZONTAL_ALIGNMENT_CENTER, Control.PRESET_CENTER_TOP, 30)
	_warn.add_theme_color_override("font_color", RED)
	_howto = _label(Vector2(-460, -390), Vector2(920, 150), HORIZONTAL_ALIGNMENT_CENTER, Control.PRESET_CENTER_BOTTOM, 20)
	_howto.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART


func _label(off: Vector2, sz: Vector2, align: int, preset: int, font_px: int) -> Label:
	var l: Label = Label.new()
	l.set_anchors_preset(preset)
	l.position += off
	l.size = sz
	l.horizontal_alignment = align
	l.add_theme_font_override("font", _type)
	l.add_theme_font_size_override("font_size", maxi(font_px, MenuKit.text_floor))
	l.add_theme_color_override("font_color", PAPER)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0))
	l.add_theme_constant_override("outline_size", 6)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(l)
	return l


func show_howto(text: String, seconds: float) -> void:
	howto = text
	_howto_t = seconds


func _process(delta: float) -> void:
	_t += delta
	if flight == null or not is_instance_valid(flight):
		return
	last = flight.call(&"hud_readout")
	warn = str(last.get("warn", ""))
	_warn.text = warn
	if _howto_t > 0.0:
		_howto_t -= delta
		_howto.text = howto
	else:
		_howto.text = ""
	_draw.queue_redraw()


static func sz(px: int) -> int:
	return maxi(px, MenuKit.text_floor)


func _text(at: Vector2, s: String, px: int, col: Color, align: int = HORIZONTAL_ALIGNMENT_LEFT, font: Font = null, width: float = -1.0) -> void:
	var fnt: Font = font if font != null else _mono
	var size_px: int = sz(px)
	_draw.draw_string_outline(fnt, at, s, align, width, size_px, 5, DARK)
	_draw.draw_string(fnt, at, s, align, width, size_px, col)


func _ring(c: Vector2, r: float, col: Color, w: float = 2.0) -> void:
	_draw.draw_arc(c, r, 0.0, TAU, 40, DARK, w + 2.0)
	_draw.draw_arc(c, r, 0.0, TAU, 40, col, w)


func _line(a: Vector2, b: Vector2, col: Color, w: float = 2.0) -> void:
	_draw.draw_line(a, b, DARK, w + 2.0)
	_draw.draw_line(a, b, col, w)


## A part's tint by its share left (0..1).
static func part_color(share: float) -> Color:
	if share <= 0.001:
		return Color(0.08, 0.07, 0.07, 0.95)
	if share < 0.34:
		return RED
	if share < 0.67:
		return AMBER
	return Color(DIM.r, DIM.g, DIM.b, 0.75)


func _on_draw() -> void:
	if flight == null or not is_instance_valid(flight) or last.is_empty():
		return
	var vp: Vector2 = _draw.get_viewport_rect().size
	var m: Vector2 = MenuKit.hud_margin(vp)
	_centre(vp)
	_left_cluster(Vector2(m.x, vp.y - m.y))
	_right_cluster(Vector2(vp.x - m.x, vp.y - m.y))


# ---------------------------------------------------------------- the middle

func _centre(vp: Vector2) -> void:
	var cam: Camera3D = _draw.get_viewport().get_camera_3d()
	if cam == null:
		return
	var r: Dictionary = last
	# the aim circle
	if bool(r.get("mouse_aim", false)) and flight.has_method(&"aim_point") and not reticles_external:
		var ap: Vector3 = flight.call(&"aim_point")
		if not cam.is_position_behind(ap):
			var a2: Vector2 = cam.unproject_position(ap)
			_ring(a2, 22.0, AIM, 1.5)
			_draw.draw_circle(a2, 2.0, AIM)
	# the gun marker (where the guns meet)
	var gun: Vector3 = flight.call(&"gun_point_drawn") if flight.has_method(&"gun_point_drawn") else flight.call(&"gun_point")
	if not cam.is_position_behind(gun) and not reticles_external:
		var g: Vector2 = cam.unproject_position(gun)
		_ring(g, 12.0, GOLD, 2.0)
		_line(g + Vector2(-28, 0), g + Vector2(-16, 0), GOLD)
		_line(g + Vector2(16, 0), g + Vector2(28, 0), GOLD)
		_line(g + Vector2(0, 16), g + Vector2(0, 26), GOLD)
		_draw.draw_circle(g, 2.0, GOLD)
	if targets_drawn_elsewhere:
		return   # (UPDATE 27: the bomb point, the demons' marks and the lead are JetTargetHud's)
	# the bomb sight
	var bomb: Vector3 = flight.call(&"bomb_point")
	if bomb.is_finite() and flight.has_method(&"drawn_shift"):
		var ds: Vector3 = flight.call(&"drawn_shift")   # (T-373: moved with the drawn jet)
		bomb += Vector3(ds.x, 0.0, ds.z)
	if bomb.is_finite() and not cam.is_position_behind(bomb):
		var b: Vector2 = cam.unproject_position(bomb)
		_draw.draw_rect(Rect2(b - Vector2(11, 11), Vector2(22, 22)), DARK, false, 4.0)
		_draw.draw_rect(Rect2(b - Vector2(10, 10), Vector2(20, 20)), AMBER, false, 2.0)
		_line(b + Vector2(0, -22), b + Vector2(0, -12), AMBER)
	# the demons: brackets in view, arrows to the rest
	var centre: Vector2 = vp * 0.5
	for dv: Variant in flight.call(&"demon_list"):
		if not is_instance_valid(dv):
			continue   # (shot down and freed this frame)
		var d: Node3D = dv as Node3D
		var p: Vector3 = d.global_position
		if not cam.is_position_behind(p):
			var s: Vector2 = cam.unproject_position(p)
			if Rect2(Vector2.ZERO, vp).has_point(s):
				var k: float = 18.0
				for cc: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
					var corner: Vector2 = s + cc * k
					_line(corner, corner - Vector2(cc.x * 8.0, 0.0), DEMON)
					_line(corner, corner - Vector2(0.0, cc.y * 8.0), DEMON)
				continue
		var local: Vector3 = cam.global_transform.affine_inverse() * p
		var dir2: Vector2 = Vector2(local.x, -local.y).normalized()
		if dir2 == Vector2.ZERO:
			dir2 = Vector2.DOWN
		var at: Vector2 = centre + dir2 * minf(vp.x, vp.y) * 0.38
		var perp: Vector2 = Vector2(-dir2.y, dir2.x)
		var tri: PackedVector2Array = PackedVector2Array([at + dir2 * 14.0, at - dir2 * 6.0 + perp * 9.0, at - dir2 * 6.0 - perp * 9.0])
		_draw.draw_colored_polygon(tri, DEMON)
		_draw.draw_polyline(PackedVector2Array([tri[0], tri[1], tri[2], tri[0]]), DARK, 1.5)
	# the lead: where a round fired now meets the demon nearest the gun line
	var lead: Variant = r.get("lead", Vector3.INF)
	var lead_of: Variant = r.get("lead_of", Vector3.INF)
	if lead is Vector3 and (lead as Vector3).is_finite() and not cam.is_position_behind(lead):
		var l2: Vector2 = cam.unproject_position(lead)
		if lead_of is Vector3 and (lead_of as Vector3).is_finite() and not cam.is_position_behind(lead_of):
			var o2: Vector2 = cam.unproject_position(lead_of)
			if o2.distance_to(l2) > 26.0:
				_draw.draw_dashed_line(o2 + (l2 - o2).normalized() * 20.0, l2 - (l2 - o2).normalized() * 12.0, Color(GOLD.r, GOLD.g, GOLD.b, 0.55), 1.5, 6.0)
		var dia: PackedVector2Array = PackedVector2Array([l2 + Vector2(0, -11), l2 + Vector2(11, 0), l2 + Vector2(0, 11), l2 + Vector2(-11, 0), l2 + Vector2(0, -11)])
		_draw.draw_polyline(dia, DARK, 4.0)
		_draw.draw_polyline(dia, GOLD, 2.0)
		_draw.draw_circle(l2, 2.0, GOLD)


# ---------------------------------------------------------------- bottom left: flying

func _left_cluster(bl: Vector2) -> void:
	var r: Dictionary = last
	var x: float = bl.x
	var y: float = bl.y
	# the throttle and the spools: three bars, bottom-aligned
	var bar_h: float = 132.0
	var bx: float = x
	var by: float = y - bar_h
	_bar(Rect2(bx, by, 16.0, bar_h), float(r.get("throttle", 0.0)), GOLD)
	for i: int in 2:
		var lvl: int = int(r.get("eng_level_l" if i == 0 else "eng_level_r", 0))
		var col: Color = PAPER
		if lvl == 1:
			col = AMBER
		elif lvl == 2:
			col = RED if fmod(_t, 0.5) < 0.3 else AMBER
		elif lvl == 3:
			col = Color(0.3, 0.28, 0.27)
		_bar(Rect2(bx + 24.0 + 14.0 * i, by, 9.0, bar_h), float(r.get("spool_l" if i == 0 else "spool_r", 0.0)), col)
		_text(Vector2(bx + 22.0 + 14.0 * i, y + 24.0), "LR"[i], 18, DIM)
	_text(Vector2(bx - 2.0, by - 10.0), "THR %d" % int(round(float(r.get("throttle", 0.0)) * 100.0)), 20, PAPER)
	# speed and height
	var nx: float = bx + 76.0
	_text(Vector2(nx, y - 92.0), "SPEED", 18, DIM, HORIZONTAL_ALIGNMENT_LEFT, _type)
	_text(Vector2(nx, y - 52.0), "%d" % int(float(r.get("speed_kmh", 0.0))), 40, PAPER)
	_text(Vector2(nx + 112.0, y - 52.0), "km/h", 18, DIM)
	_text(Vector2(nx + 196.0, y - 92.0), "HEIGHT", 18, DIM, HORIZONTAL_ALIGNMENT_LEFT, _type)
	_text(Vector2(nx + 196.0, y - 52.0), "%d" % int(float(r.get("alt", 0.0))), 40, PAPER)
	_text(Vector2(nx + 290.0, y - 52.0), "m", 18, DIM)
	# G and the angle of attack, the buffet / stall lamps
	var g: float = float(r.get("g", 1.0))
	var gcol: Color = RED if absf(g) > 7.5 else (AMBER if absf(g) > 5.5 else PAPER)
	_text(Vector2(nx, y - 14.0), "G %.1f" % g, 22, gcol)
	var aoa: float = float(r.get("aoa", 0.0))
	_text(Vector2(nx + 100.0, y - 14.0), "AoA %d°" % int(round(aoa)), 22, AMBER if float(r.get("buffet", 0.0)) > 0.25 else PAPER)
	if float(r.get("stall", 0.0)) > 0.25:
		_lamp(Vector2(nx + 232.0, y - 34.0), "STALL", RED if fmod(_t, 0.4) < 0.25 else Color(0.5, 0.15, 0.1))
	elif float(r.get("buffet", 0.0)) > 0.25:
		_lamp(Vector2(nx + 232.0, y - 34.0), "BUFFET", AMBER)
	# fuel
	var fp: float = float(r.get("fuel_pct", 100.0))
	var fcol: Color = RED if fp <= float(r.get("fuel_crit", 10.0)) else (AMBER if fp <= float(r.get("fuel_low", 25.0)) else PAPER)
	var fy: float = by - 52.0
	_text(Vector2(bx - 2.0, fy), "FUEL", 18, DIM, HORIZONTAL_ALIGNMENT_LEFT, _type)
	var frect: Rect2 = Rect2(bx + 62.0, fy - 14.0, 190.0, 12.0)
	_draw.draw_rect(frect.grow(2.0), DARK)
	_draw.draw_rect(Rect2(frect.position, Vector2(frect.size.x * clampf(fp / 100.0, 0.0, 1.0), frect.size.y)), fcol)
	_text(Vector2(frect.end.x + 10.0, fy), "%d%%" % int(fp), 20, fcol)
	if bool(r.get("leaking", false)):
		_text(Vector2(frect.end.x + 70.0, fy), "LEAK", 18, RED if fmod(_t, 0.6) < 0.4 else AMBER, HORIZONTAL_ALIGNMENT_LEFT, _type)


func _bar(rect: Rect2, v: float, col: Color) -> void:
	_draw.draw_rect(rect.grow(2.0), DARK)
	var h: float = rect.size.y * clampf(v, 0.0, 1.0)
	_draw.draw_rect(Rect2(rect.position.x, rect.end.y - h, rect.size.x, h), col)


func _lamp(at: Vector2, s: String, col: Color) -> void:
	var font_px: int = sz(18)
	var w: float = _type.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, font_px).x + 14.0
	var rect: Rect2 = Rect2(at, Vector2(w, font_px + 10.0))
	_draw.draw_rect(rect, DARK)
	_draw.draw_rect(rect, col, false, 2.0)
	_draw.draw_string(_type, at + Vector2(7.0, font_px + 3.0), s, HORIZONTAL_ALIGNMENT_LEFT, -1, font_px, col)


# ---------------------------------------------------------------- bottom right: weapons, levers, the airframe

func _right_cluster(br: Vector2) -> void:
	var r: Dictionary = last
	var x: float = br.x
	var y: float = br.y
	_text(Vector2(x - 300.0, y - 14.0), "CANNON", 18, DIM, HORIZONTAL_ALIGNMENT_LEFT, _type)
	_text(Vector2(x - 300.0, y - 14.0), "%d" % int(r.get("ammo", 0)), 26, PAPER if int(r.get("ammo", 0)) > 40 else AMBER, HORIZONTAL_ALIGNMENT_RIGHT, null, 172.0)
	_text(Vector2(x - 110.0, y - 14.0), "BOMBS", 18, DIM, HORIZONTAL_ALIGNMENT_LEFT, _type)
	_text(Vector2(x - 110.0, y - 14.0), "%d" % int(r.get("bombs", 0)), 26, PAPER, HORIZONTAL_ALIGNMENT_RIGHT, null, 110.0)
	# the levers
	var ly: float = y - 64.0
	var gear: float = float(r.get("gear", 1.0))
	var gear_s: String = "GEAR TORN" if bool(r.get("gear_broken", false)) else ("GEAR DOWN" if gear > 0.95 else ("GEAR UP" if gear < 0.05 else "GEAR ..."))
	var gear_c: Color = RED if bool(r.get("gear_broken", false)) else (GOLD if gear > 0.95 else (DIM if gear < 0.05 else AMBER))
	var flap_s: String = "FLAPS " + str(["UP", "T/O", "LAND"][clampi(int(r.get("flaps", 0)), 0, 2)])
	var lamps: Array = [[gear_s, gear_c], [flap_s, DIM if int(r.get("flaps", 0)) == 0 else GOLD]]
	if float(r.get("airbrake", 0.0)) > 0.3:
		lamps.append(["BRAKE", AMBER])
	var lx: float = x
	for i: int in range(lamps.size() - 1, -1, -1):
		var s: String = lamps[i][0]
		var w: float = _type.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, sz(18)).x + 14.0
		lx -= w
		_lamp(Vector2(lx, ly), s, lamps[i][1])
		lx -= 8.0
	# the airframe by parts
	_plan(Vector2(x - 130.0, y - 160.0), r.get("dmg", {}), r)
	_text(Vector2(x - 300.0, y - 205.0), "AIRFRAME %d%%" % int(float(r.get("hp_pct", 100.0))), 18, PAPER if float(r.get("hp_pct", 100.0)) > 30.0 else RED, HORIZONTAL_ALIGNMENT_LEFT, _type)


## The flying wing from above, centred on `c`, each part tinted by its share left.
func _plan(c: Vector2, d: Dictionary, r: Dictionary) -> void:
	var k: float = 1.05
	var P := func(pts: Array) -> PackedVector2Array:
		var out: PackedVector2Array = PackedVector2Array()
		for p: Vector2 in pts:
			out.append(c + p * k)
		return out
	var wl: PackedVector2Array = P.call([Vector2(-36, -14), Vector2(-116, 14), Vector2(-116, 24), Vector2(-36, 25)])
	var wr: PackedVector2Array = P.call([Vector2(36, -14), Vector2(116, 14), Vector2(116, 24), Vector2(36, 25)])
	var body: PackedVector2Array = P.call([Vector2(-36, -14), Vector2(0, -32), Vector2(36, -14), Vector2(36, 25), Vector2(12, 31), Vector2(0, 27), Vector2(-12, 31), Vector2(-36, 25)])
	_poly(body, Color(DIM.r, DIM.g, DIM.b, 0.35))
	_poly(wl, part_color(float(d.get("wing_l", 1.0))))
	_poly(wr, part_color(float(d.get("wing_r", 1.0))))
	# the elevons (the controls) along both trailing edges
	var cc: Color = part_color(float(d.get("controls", 1.0)))
	_draw.draw_line(c + Vector2(-112, 26) * k, c + Vector2(-58, 28) * k, cc, 4.0)
	_draw.draw_line(c + Vector2(58, 28) * k, c + Vector2(112, 26) * k, cc, 4.0)
	# the tank, the engines
	_poly(P.call([Vector2(-8, -6), Vector2(8, -6), Vector2(8, 18), Vector2(-8, 18)]), part_color(float(d.get("fuel", 1.0))))
	for i: int in 2:
		var sx: float = -1.0 if i == 0 else 1.0
		var share: float = float(d.get("engine_l" if i == 0 else "engine_r", 1.0))
		var lvl: int = int(r.get("eng_level_l" if i == 0 else "eng_level_r", 0))
		var col: Color = part_color(share)
		if lvl == 2:
			col = RED if fmod(_t, 0.5) < 0.3 else AMBER
		var eng: PackedVector2Array = P.call([Vector2(sx * 14, -10), Vector2(sx * 30, -10), Vector2(sx * 30, 24), Vector2(sx * 14, 24)])
		_poly(eng, col)
		if lvl == 3:
			_draw.draw_line(eng[0], eng[2], RED, 2.0)
			_draw.draw_line(eng[1], eng[3], RED, 2.0)
	# the gear: three dots
	var gc: Color = part_color(float(d.get("gear", 1.0)))
	for gp: Vector2 in [Vector2(0, -22), Vector2(-24, 6), Vector2(24, 6)]:
		_draw.draw_circle(c + gp * k, 3.5, DARK)
		_draw.draw_circle(c + gp * k, 2.5, gc)


func _poly(pts: PackedVector2Array, col: Color) -> void:
	_draw.draw_colored_polygon(pts, col)
	var loop: PackedVector2Array = pts.duplicate()
	loop.append(pts[0])
	_draw.draw_polyline(loop, DARK, 1.5)
