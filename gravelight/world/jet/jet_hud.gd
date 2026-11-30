class_name JetHud
extends CanvasLayer
## T-295: the pilot's flight instruments (the pilot's machine only): speed, altitude, throttle, fuel (a bar, amber when
## low, red when critical), cannon rounds, bombs, the airframe's health; the gun cross where the cannon converges, the
## bomb sight where a bomb let go now would land, brackets on the demons in view and arrows to those behind; one line
## of warning in the middle (STALL, FUEL, BOUNDARY, ENGINES OUT); the how-to on the first flights.

var flight: Node = null
var warn: String = ""
var howto: String = ""
var _howto_t: float = 0.0
var _draw: Control = null
var _left: Label = null
var _right: Label = null
var _warn: Label = null
var _howto: Label = null


func _ready() -> void:
	layer = 6
	_draw = Control.new()
	_draw.set_anchors_preset(Control.PRESET_FULL_RECT)
	_draw.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_draw.draw.connect(_on_draw)
	add_child(_draw)
	_left = _label(Vector2(40, -210), HORIZONTAL_ALIGNMENT_LEFT, Control.PRESET_BOTTOM_LEFT)
	_right = _label(Vector2(-360, -210), HORIZONTAL_ALIGNMENT_RIGHT, Control.PRESET_BOTTOM_RIGHT)
	_warn = _label(Vector2(-300, 120), HORIZONTAL_ALIGNMENT_CENTER, Control.PRESET_CENTER_TOP)
	_warn.add_theme_color_override("font_color", Color(1.0, 0.35, 0.2))
	_warn.add_theme_font_size_override("font_size", 30)
	_howto = _label(Vector2(-420, -330), HORIZONTAL_ALIGNMENT_CENTER, Control.PRESET_CENTER_BOTTOM)
	_howto.size = Vector2(840, 150)
	_howto.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_howto.add_theme_font_size_override("font_size", 20)


func _label(off: Vector2, align: int, preset: int) -> Label:
	var l: Label = Label.new()
	l.set_anchors_preset(preset)
	l.position += off
	l.size = Vector2(320, 190)
	l.horizontal_alignment = align
	l.add_theme_font_size_override("font_size", 22)
	l.add_theme_color_override("font_color", Color(0.75, 1.0, 0.7))
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0))
	l.add_theme_constant_override("outline_size", 6)
	add_child(l)
	return l


func show_howto(text: String, seconds: float) -> void:
	howto = text
	_howto_t = seconds


func _process(delta: float) -> void:
	if flight == null or not is_instance_valid(flight):
		return
	var r: Dictionary = flight.call(&"hud_readout")
	var gear_txt: String = "TORN OFF" if bool(r.get("gear_broken", false)) else ("DOWN" if float(r.get("gear", 1.0)) > 0.95 else ("UP" if float(r.get("gear", 1.0)) < 0.05 else "..."))
	var flap_txt: String = str(["UP", "TAKE-OFF", "LANDING"][clampi(int(r.get("flaps", 0)), 0, 2)])
	_left.text = "SPD %d km/h
ALT %d m
THR %d%%  L %d  R %d
FUEL %d%%
G %.1f  AoA %d" % [int(float(r.get("speed_kmh", float(r["speed"]) * 3.6))), int(r["alt"]), int(float(r["throttle"]) * 100.0),
		int(float(r.get("spool_l", 0.0)) * 100.0), int(float(r.get("spool_r", 0.0)) * 100.0), int(r["fuel_pct"]), float(r.get("g", 1.0)), int(round(float(r.get("aoa", 0.0))))]
	_right.text = "CANNON %d
BOMBS %d
AIRFRAME %d%%
GEAR %s  FLAPS %s%s
DEMONS %d" % [int(r["ammo"]), int(r["bombs"]), int(r["hp_pct"]), gear_txt, flap_txt,
		"  BRAKE" if float(r.get("airbrake", 0.0)) > 0.3 else "", int(r["demons"])]
	var fp: float = float(r["fuel_pct"])
	_left.add_theme_color_override("font_color", Color(1.0, 0.3, 0.2) if fp <= float(r["fuel_crit"]) else (Color(1.0, 0.75, 0.2) if fp <= float(r["fuel_low"]) else Color(0.75, 1.0, 0.7)))
	_warn.text = str(r["warn"])
	if _howto_t > 0.0:
		_howto_t -= delta
		_howto.text = howto
	else:
		_howto.text = ""
	_draw.queue_redraw()


func _on_draw() -> void:
	if flight == null or not is_instance_valid(flight):
		return
	var cam: Camera3D = _draw.get_viewport().get_camera_3d()
	if cam == null:
		return
	var vp: Vector2 = _draw.get_viewport_rect().size
	var green: Color = Color(0.7, 1.0, 0.6, 0.9)
	# the aim circle (mouse-aim: where the pilot wants the nose; the gun cross below is where it points)
	if flight.has_method(&"aim_point") and bool((flight.call(&"hud_readout") as Dictionary).get("mouse_aim", false)):
		var ap: Vector3 = flight.call(&"aim_point")
		if not cam.is_position_behind(ap):
			var a2: Vector2 = cam.unproject_position(ap)
			_draw.draw_arc(a2, 22.0, 0.0, TAU, 32, Color(1.0, 1.0, 1.0, 0.85), 1.5)
			_draw.draw_circle(a2, 1.5, Color(1.0, 1.0, 1.0, 0.85))
	# the gun cross
	var gun: Vector3 = flight.call(&"gun_point")
	if not cam.is_position_behind(gun):
		var g: Vector2 = cam.unproject_position(gun)
		_draw.draw_arc(g, 14.0, 0.0, TAU, 24, green, 2.0)
		_draw.draw_line(g + Vector2(-26, 0), g + Vector2(-16, 0), green, 2.0)
		_draw.draw_line(g + Vector2(16, 0), g + Vector2(26, 0), green, 2.0)
		_draw.draw_line(g + Vector2(0, 16), g + Vector2(0, 24), green, 2.0)
	# the bomb sight
	var bomb: Vector3 = flight.call(&"bomb_point")
	if bomb.is_finite() and not cam.is_position_behind(bomb):
		var b: Vector2 = cam.unproject_position(bomb)
		var amber: Color = Color(1.0, 0.75, 0.25, 0.9)
		_draw.draw_rect(Rect2(b - Vector2(10, 10), Vector2(20, 20)), amber, false, 2.0)
		_draw.draw_line(b + Vector2(0, -20), b + Vector2(0, -12), amber, 2.0)
	# the demons
	var red: Color = Color(1.0, 0.25, 0.15, 0.95)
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
				for c: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
					var corner: Vector2 = s + c * k
					_draw.draw_line(corner, corner - Vector2(c.x * 8.0, 0.0), red, 2.0)
					_draw.draw_line(corner, corner - Vector2(0.0, c.y * 8.0), red, 2.0)
				continue
		# off screen or behind: an arrow on a ring round the centre, toward it
		var local: Vector3 = cam.global_transform.affine_inverse() * p
		var dir2: Vector2 = Vector2(local.x, -local.y).normalized()
		if dir2 == Vector2.ZERO:
			dir2 = Vector2.DOWN
		var at: Vector2 = centre + dir2 * minf(vp.x, vp.y) * 0.38
		var perp: Vector2 = Vector2(-dir2.y, dir2.x)
		_draw.draw_colored_polygon(PackedVector2Array([at + dir2 * 14.0, at - dir2 * 6.0 + perp * 9.0, at - dir2 * 6.0 - perp * 9.0]), red)
