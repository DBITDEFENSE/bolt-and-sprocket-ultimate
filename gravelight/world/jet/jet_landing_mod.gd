class_name JetLandingMod
extends Node
## UPDATE 27 section 4 (T-364): the flight's landing help, hung on the flight through JetMods (data/gravelight/
## jet_landing.json `jet_mod`). One per flight.
##   the auto-land   key jet_autoland (L), or inp["autoland_key"] from a test: engages inside the approach cone of either
##                   end of the strip (JetAutoland.cone), flies the approach, the flare and the rollout, and hands the
##                   jet back on the stick keys or the mouse (past the dead zone for handback_s) or on the key again.
##                   While it flies it sets inp["autoland"] = true (T-363's code may read it). Levels: autoland_levels.
##   the glide guide a line of boxes down the 4 degree path to the touchdown point (Assisted and Easy), the callouts
##                   TOO HIGH / LOW / FAST / SLOW, and on Direct the GEAR warning when low and slow with the gear up.
##   the home marker where the field is (an arrow at the screen edge, the distance), and a mark on the minimap.
## It draws in its own Control on JetHud's layer (the HUD's own drawing is not touched), in the HUD's colours.

const PAPER: Color = Color(0.93, 0.89, 0.8)
const DIM: Color = Color(0.7, 0.67, 0.6)
const GOLD: Color = Color(0.95, 0.82, 0.45)
const AMBER: Color = Color(1.0, 0.68, 0.22)
const RED: Color = Color(0.95, 0.27, 0.2)
const DARK: Color = Color(0.03, 0.03, 0.04, 0.85)

var engaged: bool = false
var end_index: int = -1                 # which end (JetAutoland.ends) it is landing on
var status: String = ""                 # the line the pilot reads (also in tests)
var cone_state: Dictionary = {}         # JetAutoland.cone for the jet now
var guide_state: Dictionary = {}        # JetAutoland.guide for the nearest end in the cone ({} when none)
var landed_by_autoland: bool = false
var _flag_set: bool = false             # inp["autoland"] was written true by this mod on the last tick
var engages: int = 0                    # how many times it engaged this flight (tests)
var handbacks: int = 0                  # how many times the pilot took it back

var _flight: Node = null
var _al: Dictionary = {}
var _gd: Dictionary = {}
var _hm: Dictionary = {}
var _levels: Array = []
var _st: Dictionary = {}
var _key_prev: bool = false
var _take_t: float = 0.0
var _aim_prev: Vector3 = Vector3.ZERO
var _refuse_t: float = 0.0
var _refuse: String = ""
var _t: float = 0.0
var _overlay: Control = null
var _status_label: Label = null
var _call_label: Label = null
var _marker_ids: Array[int] = []


func jet_start(flight: Node) -> void:
	_flight = flight
	var t: Dictionary = GLData.table("jet_landing")
	_al = t.get("autoland", {})
	_gd = t.get("guide", {})
	_hm = t.get("home", {})
	_levels = t.get("autoland_levels", ["easy", "assisted"])
	var hud: Node = flight.get(&"hud")
	if hud != null and is_instance_valid(hud) and hud is CanvasLayer:
		_build_overlay(hud as CanvasLayer)
	if bool(_hm.get("minimap", true)) and flight.get(&"pilot") != null and (flight.get(&"pilot") as Player).is_local:
		_mark_minimap(flight)


func jet_end(_fl: Node, landed: bool) -> void:
	landed_by_autoland = landed and engaged
	engaged = false
	var ms: MapState = MapState.current()
	if ms != null:
		for id: int in _marker_ids:
			ms.remove_marker(id)
	_marker_ids.clear()


# ================================================================== the tick

func jet_input(flight: Node, inp: Dictionary, delta: float) -> void:
	_t += delta
	_refuse_t = maxf(0.0, _refuse_t - delta)
	var s: JetRules.State = flight.get(&"s")
	var strip: Dictionary = flight.get(&"strip")
	var phase: int = int(flight.get(&"phase"))
	var agl: float = _agl(flight, s)
	cone_state = JetAutoland.cone(s.pos, JetAutoland.flat(s.fwd()), agl, strip, _al) if phase == JetFlight.Phase.AIR else {"ok": false, "why": ""}
	# the key's press (the keys: the action; a test: inp["autoland_key"], a held value whose rising edge counts)
	var pressed: bool = false
	var held: bool = bool(inp.get("autoland_key", false))
	if held and not _key_prev:
		pressed = true
	_key_prev = held
	if not held and _real_pilot(flight) and InputMap.has_action(&"jet_autoland") and Input.is_action_just_pressed(&"jet_autoland"):
		pressed = true
	if pressed:
		if engaged:
			disengage(flight, "AUTO-LAND OFF")
		else:
			engage(flight)
	if engaged:
		_fly(flight, inp, delta, s, strip, phase, agl)
	# (T-363's contract: true on every tick this flies the jet. Not written false: another flier's flag is not ours to clear,
	# only our own from the last tick, which an input dictionary that outlives the tick would keep)
	if engaged:
		inp["autoland"] = true
		_flag_set = true
	elif _flag_set:
		inp.erase("autoland")
		_flag_set = false


## Engage now (the key, or a test). False, with the reason in `status`, when it will not.
func engage(flight: Node) -> bool:
	var s: JetRules.State = flight.get(&"s")
	var level: StringName = JetAssist.of(flight)
	var why: String = ""
	if not _levels.has(String(level)):
		why = "AUTO-LAND IS FOR EASY"
	elif int(flight.get(&"phase")) != JetFlight.Phase.AIR or s.on_ground:
		why = "AUTO-LAND: NOT FLYING"
	else:
		var cs: Dictionary = JetAutoland.cone(s.pos, JetAutoland.flat(s.fwd()), _agl(flight, s), flight.get(&"strip"), _al)
		cone_state = cs
		if not bool(cs["ok"]):
			why = "AUTO-LAND: " + str(cs["why"])
	if why != "":
		_refuse = why
		_refuse_t = 3.0
		status = why
		return false
	end_index = int(cone_state["end"])
	engaged = true
	engages += 1
	flight.set(&"_gear_manual", true)       # (the flight's auto-retract must not undo the gear the auto-land puts down)
	_st = {}
	_take_t = 0.0
	_aim_prev = (flight.get(&"aim_dir") as Vector3)
	status = "AUTO-LAND"
	return true


func disengage(flight: Node, msg: String = "AUTO-LAND OFF") -> void:
	if not engaged:
		return
	engaged = false
	_st = {}
	var s: JetRules.State = flight.get(&"s")
	flight.set(&"aim_dir", s.fwd())        # (the instructor carries on from where the nose is)
	status = msg
	_refuse = msg
	_refuse_t = 3.0


func _fly(flight: Node, inp: Dictionary, delta: float, s: JetRules.State, strip: Dictionary, phase: int, agl: float) -> void:
	if phase != JetFlight.Phase.AIR and phase != JetFlight.Phase.ROLLOUT:
		disengage(flight, "AUTO-LAND OFF")
		return
	if _pilot_wants_it_back(flight, inp, delta):
		handbacks += 1
		disengage(flight, "YOUR JET")
		return
	var ends: Array = JetAutoland.ends(strip)
	var e: Dictionary = ends[clampi(end_index, 0, ends.size() - 1)]
	var fm: FlightModel.Cfg = flight.get(&"fm")
	var r: Dictionary = JetAutoland.fly(s, fm, strip, e, _al, _st, agl)
	# the levers
	if not s.gear_down and not s.gear_broken:
		flight.call(&"set_gear", true)
	if s.flap_detent != int(r["flaps"]) and not s.on_ground:
		flight.call(&"set_flaps", int(r["flaps"]))
	s.airbrake = bool(r["airbrake"])
	inp["throttle_set"] = float(r["throttle"])
	inp["throttle"] = 0.0
	if s.on_ground:
		inp["pitch"] = 0.0
		inp["roll"] = 0.0
		inp["yaw"] = float(r["yaw"])
	else:
		var aim: Vector3 = r["aim"]
		var ic: Dictionary = GLData.table("jet").get("instructor", {})
		var st: Dictionary = JetInstructor.fly_to(s, aim, fm, ic, {"agl": agl, "floor": false})
		inp["pitch"] = st["pitch"]
		inp["roll"] = st["roll"]
		inp["yaw"] = st["yaw"]
		flight.set(&"aim_dir", aim)
		_aim_prev = aim
	var fr: Dictionary = JetAutoland.frame(s.pos, e)
	status = "AUTO-LAND  RWY %s  %s" % [str(e["name"]), ("%d m" % int(float(fr["dist"]))) if float(fr["back"]) > 0.0 else str(r["phase"]).to_upper()]


## Has the pilot's hand come back on the controls (the stick keys, or the mouse, or the override's stick)? For
## handback_s past the dead zone it counts as taking the jet back.
func _pilot_wants_it_back(flight: Node, inp: Dictionary, delta: float) -> bool:
	var over: bool = false
	var dead: float = float(_al.get("stick_dead", 0.35))
	var ov: Variant = flight.get(&"input_override")
	if ov is Dictionary:
		var d: Dictionary = ov
		over = absf(float(d.get("pitch", 0.0))) > dead or absf(float(d.get("roll", 0.0))) > dead
	elif _real_pilot(flight):
		var mv: Vector2 = Input.get_vector(&"move_left", &"move_right", &"move_forward", &"move_back", 0.15)
		over = absf(mv.x) > dead or absf(mv.y) > dead
		# the mouse: the aim the flight moved by the pilot's look this tick, in degrees a second
		var a: Vector3 = (flight.get(&"aim_dir") as Vector3)
		if _aim_prev.length() > 0.5:
			var moved: float = rad_to_deg(a.angle_to(_aim_prev)) / maxf(delta, 0.0001)
			if moved > float(_al.get("mouse_dead_dps", 25.0)):
				over = true
	if over:
		_take_t += delta
	else:
		_take_t = maxf(0.0, _take_t - delta * 2.0)
	return _take_t >= float(_al.get("handback_s", 0.3))


## The height over the ground now (the flight's own number is the last tick's: after a placement, or a take-off, it is stale).
func _agl(flight: Node, s: JetRules.State) -> float:
	if flight.has_method(&"_ground_y"):
		return s.pos.y - float(flight.call(&"_ground_y", s.pos, s.pos.y - 2000.0))
	return float(flight.get(&"agl"))


func _real_pilot(flight: Node) -> bool:
	var p: Variant = flight.get(&"pilot")
	return p != null and is_instance_valid(p) and (p as Player).is_local and not GameState.input_blocked and not (flight.get(&"input_override") is Dictionary)


## After the airframe moved: the guide for the nearest end in the cone, the GEAR warning on Direct.
func jet_step(flight: Node, _inp: Dictionary, _delta: float) -> void:
	var s: JetRules.State = flight.get(&"s")
	var strip: Dictionary = flight.get(&"strip")
	var phase: int = int(flight.get(&"phase"))
	guide_state = {}
	if phase != JetFlight.Phase.AIR:
		_update_labels(flight)
		return
	var fm: FlightModel.Cfg = flight.get(&"fm")
	var ends: Array = JetAutoland.ends(strip)
	var cs: Dictionary = JetAutoland.cone(s.pos, JetAutoland.flat(s.fwd()), 1000.0, strip, _al)
	if int(cs["end"]) >= 0:
		guide_state = JetAutoland.guide(s, fm, strip, ends[int(cs["end"])], _al, _gd)
		guide_state["end"] = int(cs["end"])
	var level: StringName = JetAssist.of(flight)
	var agl: float = float(flight.get(&"agl"))
	# GEAR: low and slow with the gear up, on any level (the way Direct is told, the others have it put down for them)
	if not s.gear_down and not s.gear_broken and agl < float(_gd.get("gear_warn_agl_m", 120.0)) and s.speed < float(_gd.get("gear_warn_speed", 48.0)) and s.vel.y < 1.0:
		if str(flight.get(&"warn")) == "":
			flight.set(&"warn", "GEAR: PUT THE GEAR DOWN")
	# Assisted: the crew puts the gear and the flaps down on the approach. (Easy's own assist, JetAssistMod, owns the
	# gear, the flaps, the speed and the flare lever there: one owner for each behaviour, not doubled here.)
	if level == &"assisted" and not engaged and not guide_state.is_empty():
		_approach_levers(flight, s, agl, guide_state, cs)
	_update_labels(flight)


## The gear and the landing flap down on the approach (Assisted; Easy has JetAssistMod): within gear_within_m of a threshold and inside
## the cone, low enough and slow enough; never raised again here (the climb-out has its own rule).
func _approach_levers(flight: Node, s: JetRules.State, agl: float, g: Dictionary, cs: Dictionary) -> void:
	var back: float = float(g["back"])
	if back <= 0.0 or back > float(_al.get("gear_within_m", 900.0)) or agl > float(_al.get("gear_below_agl_m", 260.0)):
		return
	if bool(flight.get(&"_gear_manual")):
		return
	if not s.gear_down and not s.gear_broken and s.speed < (flight.get(&"fm") as FlightModel.Cfg).gear_limit * 0.95:
		flight.call(&"set_gear", true)
	var fm: FlightModel.Cfg = flight.get(&"fm")
	if s.speed < fm.flap_limit * 0.92 and s.flap_detent < 2 and back < float(_al.get("flaps_within_m", 700.0)):
		flight.call(&"set_flaps", 2)


# ================================================================== what is drawn

func _build_overlay(hud: CanvasLayer) -> void:
	_overlay = _Overlay.new()
	(_overlay as _Overlay).mod = self
	_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(_overlay)
	_status_label = _label(Vector2(-450, 168), Vector2(900, 40), Control.PRESET_CENTER_TOP, 24)
	_call_label = _label(Vector2(-300, 250), Vector2(600, 50), Control.PRESET_CENTER_TOP, 30)


func _label(off: Vector2, sz: Vector2, preset: int, font_px: int) -> Label:
	var l: Label = Label.new()
	l.set_anchors_preset(preset)
	l.position += off
	l.size = sz
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_override("font", MenuKit.type_font())
	l.add_theme_font_size_override("font_size", maxi(font_px, MenuKit.text_floor))
	l.add_theme_color_override("font_color", PAPER)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0))
	l.add_theme_constant_override("outline_size", 6)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay.get_parent().add_child(l)
	return l


## The key's name for the hint (the first event bound to jet_autoland).
static func key_name() -> String:
	if InputMap.has_action(&"jet_autoland"):
		for ev: InputEvent in InputMap.action_get_events(&"jet_autoland"):
			if ev is InputEventKey:
				return (ev as InputEventKey).as_text_physical_keycode().replace(" (Physical)", "")
	return "L"


func _update_labels(flight: Node) -> void:
	var line: String = ""
	var col: Color = GOLD
	var phase: int = int(flight.get(&"phase"))
	if engaged:
		line = status
	elif _refuse_t > 0.0:
		line = _refuse
		col = AMBER
	elif phase == JetFlight.Phase.AIR and bool(cone_state.get("ok", false)) and _levels.has(String(JetAssist.of(flight))):
		line = "%s  AUTO-LAND" % key_name()
		col = DIM
	if _status_label != null:
		_status_label.text = line
		_status_label.add_theme_color_override("font_color", col)
	var calls: Array = guide_state.get("call", []) as Array if not engaged else []
	if _call_label != null:
		_call_label.text = "  ".join(PackedStringArray(calls.map(func(c: Variant) -> String: return str(c))))
		_call_label.add_theme_color_override("font_color", AMBER)
	if _overlay != null:
		_overlay.queue_redraw()


func _mark_minimap(flight: Node) -> void:
	var ms: MapState = MapState.current()
	if ms == null:
		return
	var hub := flight.get(&"hub") as JetHub
	if hub != null and hub.front != null:
		for field: Dictionary in hub.front.strips:
			_marker_ids.append(ms.add_marker({"pos":field.center, "kind":"go", "label":str(field.airport) + "  /  RUNWAY", "color":GOLD, "owner":0, "target":"me"}))
		return
	var strip: Dictionary = (flight.get(&"strip") as Dictionary)
	var ends: Array = JetAutoland.ends(strip)
	var c: Vector3 = strip.get("center", Vector3.ZERO)
	var nm: String = "%s / %s" % [str(ends[1]["name"]), str(ends[0]["name"])]
	_marker_ids.append(ms.add_marker({"pos": c, "kind": "go", "label": "Runway " + nm, "color": Color(0.85, 0.72, 0.38), "owner": 0, "target": "me"}))


## The overlay's drawing: the boxes on the path, the home marker.
func paint(c: Control) -> void:
	if _flight == null or not is_instance_valid(_flight):
		return
	var cam: Camera3D = c.get_viewport().get_camera_3d()
	if cam == null or int(_flight.get(&"phase")) != JetFlight.Phase.AIR:
		return
	var s: JetRules.State = _flight.get(&"s")
	var strip: Dictionary = _flight.get(&"strip")
	var level: StringName = JetAssist.of(_flight)
	var vp: Vector2 = c.size
	if (level == &"easy" or level == &"assisted") and not guide_state.is_empty():
		_paint_boxes(c, cam, s, strip)
	_paint_home(c, cam, s, strip, vp)
	var hub := _flight.get(&"hub") as JetHub
	if hub != null and hub.front != null and strip.has("side"):
		_paint_home(c, cam, s, hub.front.strip(1 - int(strip.side)), vp, true)


func _paint_boxes(c: Control, cam: Camera3D, s: JetRules.State, strip: Dictionary) -> void:
	var e: Dictionary = JetAutoland.ends(strip)[int(guide_state["end"])]
	var back_now: float = float(guide_state["back"])
	var n: int = int(_gd.get("boxes", 9))
	var step: float = float(_gd.get("box_step_m", 90.0))
	var half_w: float = float(_gd.get("box_half_w_m", 12.0))
	var half_h: float = float(_gd.get("box_half_h_m", 6.0))
	var al: Dictionary = _al
	var cy: float = (strip.get("center", Vector3.ZERO) as Vector3).y
	var right: Vector3 = (e["dir"] as Vector3).cross(Vector3.UP)
	var off_path: bool = absf(float(guide_state["v_err_deg"])) > float(_gd.get("high_deg", 1.0)) or absf(float(guide_state["lat_err_deg"])) > 3.0
	for k: int in n:
		var back: float = back_now - 70.0 - float(k) * step
		if back < -float(al.get("aim_in_m", 40.0)):
			break
		var p: Vector3 = (e["thr"] as Vector3) - (e["dir"] as Vector3) * back
		p.y = cy + JetAutoland.path_height(back, al)
		if cam.is_position_behind(p):
			continue
		var sc: Vector2 = cam.unproject_position(p)
		var pr: Vector2 = cam.unproject_position(p + right * half_w)
		var pu: Vector2 = cam.unproject_position(p + Vector3.UP * half_h)
		var hw: float = absf(pr.x - sc.x)
		var hh: float = absf(pu.y - sc.y)
		if hw < 2.0 or hw > 900.0:
			continue
		var col: Color = (AMBER if (off_path and k == 0) else GOLD)
		col.a = lerpf(0.9, 0.3, float(k) / float(maxi(1, n - 1)))
		var pts: PackedVector2Array = PackedVector2Array([sc + Vector2(-hw, -hh), sc + Vector2(hw, -hh), sc + Vector2(hw, hh), sc + Vector2(-hw, hh), sc + Vector2(-hw, -hh)])
		c.draw_polyline(pts, DARK, 5.0)
		c.draw_polyline(pts, col, 2.0)


func _paint_home(c: Control, cam: Camera3D, s: JetRules.State, strip: Dictionary, vp: Vector2, alternate := false) -> void:
	var ctr: Vector3 = strip.get("center", Vector3.ZERO)
	var dist: float = Vector2(ctr.x - s.pos.x, ctr.z - s.pos.z).length()
	if dist < float(_hm.get("min_dist_m", 120.0)):
		return
	var target: Vector3 = ctr + Vector3.UP * 12.0
	var behind: bool = cam.is_position_behind(target)
	var sp: Vector2 = cam.unproject_position(target)
	var m: float = float(_hm.get("edge_margin", 90.0))
	var mid: Vector2 = vp * 0.5
	var on_screen: bool = not behind and sp.x > m and sp.x < vp.x - m and sp.y > m and sp.y < vp.y - m
	var txt: String = "%s  %s" % [strip.get("airport", "HOME"), ("%.1f km" % (dist / 1000.0)) if dist >= 1000.0 else ("%d m" % int(dist))]
	var font: Font = MenuKit.mono_font()
	var col := Color(0.67, 0.83, 0.94, 0.86) if alternate else Color(GOLD.r, GOLD.g, GOLD.b, 0.9)
	if on_screen:
		var d: float = 11.0
		var pts: PackedVector2Array = PackedVector2Array([sp + Vector2(0, -d), sp + Vector2(d, 0), sp + Vector2(0, d), sp + Vector2(-d, 0), sp + Vector2(0, -d)])
		c.draw_polyline(pts, DARK, 5.0)
		c.draw_polyline(pts, col, 2.0)
		_text(c, font, sp + Vector2(0, d + 21.0 if alternate else -d - 8.0), txt, 18 if alternate else 20, col)
		return
	# off screen: an arrow on the edge, toward it (a point behind the camera is mirrored through the centre)
	if behind:
		sp = mid - (sp - mid)
	var dirv: Vector2 = (sp - mid)
	if dirv.length() < 1.0:
		dirv = Vector2(0, 1)
	dirv = dirv.normalized()
	var k: float = minf((vp.x * 0.5 - m) / maxf(0.001, absf(dirv.x)), (vp.y * 0.5 - m) / maxf(0.001, absf(dirv.y)))
	var at: Vector2 = mid + dirv * k
	var perp: Vector2 = Vector2(-dirv.y, dirv.x)
	var tri: PackedVector2Array = PackedVector2Array([at + dirv * 16.0, at - dirv * 10.0 + perp * 11.0, at - dirv * 10.0 - perp * 11.0, at + dirv * 16.0])
	c.draw_colored_polygon(tri, col)
	c.draw_polyline(tri, DARK, 2.0)
	_text(c, font, at - dirv * 30.0 + Vector2(0, (-6.0 if dirv.y > 0.0 else 22.0) + (24.0 if alternate else 0.0)), txt, 18 if alternate else 20, col)


static func _text(c: Control, font: Font, at: Vector2, s: String, px: int, col: Color) -> void:
	var w: float = font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	var p: Vector2 = at - Vector2(w * 0.5, 0.0)
	c.draw_string_outline(font, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, px, 6, Color(0, 0, 0))
	c.draw_string(font, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, px, col)


class _Overlay extends Control:
	var mod: JetLandingMod = null

	func _draw() -> void:
		if mod != null and is_instance_valid(mod):
			mod.paint(self)
