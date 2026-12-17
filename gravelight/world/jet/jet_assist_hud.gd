class_name JetAssistHud
extends CanvasLayer
## UPDATE 27 (T-363): the assist levels' HUD pieces, the local pilot's only (JetAssistMod makes it when the flight has a
## JetHud), drawn in JetHud's colours and sizes (JetHud.sz). On Easy and Assisted it draws the two reticles in place
## of JetHud's (JetHud.reticles_external):
##   the aim marker   where the jet is going (the pilot's aim): a ring with two short wings and a fin, paper white
##   the gun marker   where the rounds meet (JetFlight.gun_point_drawn): a gold open cross (the gap holds T-365's lead ring), no ring, no dot
## On Direct JetHud draws its own, as in UPDATE 23. Also: a short note under the warning line (the level, the turn
## home) and, on Easy, the speed band's set speed and the approach state over the speed readout.

var flight: JetFlight = null
var mod: Node = null
var note: String = ""
var _note_t: float = 0.0
var _draw: Control = null
var _label: Label = null
var _mono: Font = null


func _ready() -> void:
	layer = 7
	_draw = Control.new()
	_draw.set_anchors_preset(Control.PRESET_FULL_RECT)
	_draw.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_draw.draw.connect(_on_draw)
	add_child(_draw)
	_mono = MenuKit.mono_font()
	_label = Label.new()
	_label.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_label.position += Vector2(-450, 160)
	_label.size = Vector2(900, 40)
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.add_theme_font_override("font", MenuKit.type_font())
	_label.add_theme_font_size_override("font_size", JetHud.sz(24))
	_label.add_theme_color_override("font_color", JetHud.GOLD)
	_label.add_theme_color_override("font_outline_color", Color(0, 0, 0))
	_label.add_theme_constant_override("outline_size", 6)
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_label)


func show_note(text: String) -> void:
	note = text
	_note_t = float((JetAssist.table().get("hud", {}) as Dictionary).get("note_s", 2.5))


## Does this level draw the two reticles here (true) or leave them to JetHud (false)?
static func owns_reticles(f: JetFlight) -> bool:
	return f != null and JetAssist.of(f) != &"direct"


func _process(delta: float) -> void:
	if flight == null or not is_instance_valid(flight):
		return
	if flight.hud != null and is_instance_valid(flight.hud):
		flight.hud.reticles_external = owns_reticles(flight)
	_note_t = maxf(0.0, _note_t - delta)
	var line: String = note if _note_t > 0.0 else ""
	if line == "" and flight.easy != null and flight.easy.home and flight.phase == JetFlight.Phase.AIR:
		line = "TURNING HOME"
	_label.text = line
	_draw.queue_redraw()


func _on_draw() -> void:
	if flight == null or not is_instance_valid(flight) or flight.phase == JetFlight.Phase.DONE:
		return
	var cam: Camera3D = _draw.get_viewport().get_camera_3d()
	if cam == null:
		return
	var hc: Dictionary = JetAssist.table().get("hud", {})
	if owns_reticles(flight):
		var ap: Vector3 = flight.aim_point()
		var gun: Vector3 = flight.gun_point_drawn()
		var show_gun := not cam.is_position_behind(gun)
		var at_gun := cam.unproject_position(gun) if show_gun else Vector2.ZERO
		if not cam.is_position_behind(ap) and (flight.instructor_on or flight.control_mode == "mouse_aim"):
			var at_aim := cam.unproject_position(ap)
			var gap := at_gun.distance_to(at_aim)
			# When the pointers coincide the gun alone reads cleanly.
			if not show_gun or gap > 35.0:
				aim_marker(_draw, at_aim, hc)
			if show_gun and gap > 92.0 and gap < 460.0:
				var dir := at_gun.direction_to(at_aim)
				_draw.draw_dashed_line(at_gun + dir * 35.0, at_aim - dir * 34.0, Color(JetHud.PAPER, 0.52), 1.5, 6.0)
		if show_gun:
			gun_marker(_draw, at_gun, hc)
			# Bank reference stays visible even in the level chase camera.
			var bank := JetRules.bank_angle(flight.s.basis)
			if flight.phase == JetFlight.Phase.AIR and absf(bank) > deg_to_rad(8.0):
				var axis := Vector2.RIGHT.rotated(bank)
				for side: float in [-1.0, 1.0]:
					var arm := axis * side
					_draw.draw_line(at_gun + arm * 42.0, at_gun + arm * 64.0, JetHud.DARK, 5.0, true)
					_draw.draw_line(at_gun + arm * 42.0, at_gun + arm * 64.0, JetHud.PAPER, 2.0, true)
	var e: JetAssist.Easy = flight.easy
	if e != null and flight.phase == JetFlight.Phase.AIR:
		var vp: Vector2 = _draw.get_viewport_rect().size
		var m: Vector2 = MenuKit.hud_margin(vp)
		var at: Vector2 = Vector2(m.x + 76.0, vp.y - m.y - 132.0)
		var txt: String = "AUTO-LAND" if e.autoland else ("APPROACH" if e.approach else "SET %d km/h" % int(e.set_speed * 3.6 * float((GLData.table("jet").get("hud", {}) as Dictionary).get("speed_scale", 2.0))))
		if e.holding and not e.approach and not e.autoland:
			txt += "   ALT HOLD"
		var px: int = JetHud.sz(18)
		_draw.draw_string_outline(_mono, at, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, px, 5, JetHud.DARK)
		_draw.draw_string(_mono, at, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, px, JetHud.GOLD if e.approach or e.autoland else JetHud.PAPER)


## The aim marker at `c`: a ring, two wings out to the sides, a fin on top (where the jet is going).
static func aim_marker(ci: CanvasItem, c: Vector2, hc: Dictionary) -> void:
	var r: float = float(hc.get("aim_r", 18.0))
	var w: float = float(hc.get("aim_wing", 16.0))
	for pass_i: int in 2:
		var col: Color = JetHud.DARK if pass_i == 0 else JetHud.AIM
		var lw: float = 4.0 if pass_i == 0 else 2.0
		ci.draw_arc(c, r, 0.0, TAU, 40, col, lw)
		ci.draw_line(c + Vector2(-r - w, 0), c + Vector2(-r, 0), col, lw)
		ci.draw_line(c + Vector2(r, 0), c + Vector2(r + w, 0), col, lw)
		ci.draw_line(c + Vector2(0, -r), c + Vector2(0, -r - w * 0.6), col, lw)


## The gun marker at `c`: an open cross, its gap round the point where the rounds meet.
static func gun_marker(ci: CanvasItem, c: Vector2, hc: Dictionary) -> void:
	var gap: float = float(hc.get("gun_gap", 7.0))
	var ln: float = float(hc.get("gun_len", 12.0))
	for pass_i: int in 2:
		var col: Color = JetHud.DARK if pass_i == 0 else JetHud.GOLD
		var lw: float = 6.0 if pass_i == 0 else 3.0
		for d: Vector2 in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
			ci.draw_line(c + d * gap, c + d * (gap + ln), col, lw)
	# (no dot in the middle: T-365's lead marker is a small gold ring with a dot, and it fits inside the cross's gap:
	# the cross over the ring is the shot)
