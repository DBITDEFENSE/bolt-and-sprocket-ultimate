class_name Ho229Model
extends Node3D
## T-335 (UPDATE 23 §5): the Ho 229's model root (assets/ours/world/ho229/model.glb, tools_src/blender/world/ho229.py)
## brought to life: every moving part, the cockpit's instruments, the effects, the LODs and the states, from one script.
## Ho229Airframe puts it on the parked jet's model and on the copy build_flight_model() hands to the flight.
##
## The pose contract (docs/u23/WORKER_RULES.md; the flight calls these every frame once it has them):
##   set_pose(p)          optional keys: pitch -1..1 (+ nose up), roll -1..1 (+ right wing down), yaw -1..1 (+ nose
##                        right: that wing's drag rudders open), flaps 0..1, airbrake 0..1, gear 0 up..1 down, canopy
##                        0 shut..1 open, spool_l / spool_r 0..1, nosewheel -1..1, speed m/s, on_ground bool, vapour
##                        0..1, g, dmg {engine_l, engine_r: 0 fine / 1 smoke / 2 fire / 3 out; wing_l, wing_r 0..1;
##                        fuel_leak bool}; extra (ours): throttle / throttle_l / throttle_r 0..1 for the levers
##                        (else they follow the spools)
##   set_instruments(d)   ias_kmh, alt_m, slip -1..1, turn -1..1, fuel 0..1, rpm_l, rpm_r 0..1
## Missing keys keep their last value. Every surface eases toward its target at its own rate (jet.json model.rates:
## per second, of the whole travel), so the gear takes about 3 s with its doors sequenced (open, legs, close), the
## flaps about 2 s, the airbrake under 1 s, the canopy about 1.5 s.
##   set_state(s)         &"parked" (a dusting of snow on the top surfaces, the canopy may stand open), &"flying",
##                        &"wreck" (burnt, the starboard outer wing torn off, the gear gone, fire then smoke)
## Hinges: every moving node's local X is its hinge axis (ho229.py), so a part's pose is rest * Basis(X, angle).
## LODs: meshes named *_LOD1 / *_LOD2 get visibility ranges with a crossfade (Forward+; a hard switch on the
## Compatibility renderer), the cockpit's meshes only near (model.lod). Effects are built the first time they are
## needed and are off by default: a parked jet costs nothing but its meshes.
##
## JetFlight._gear_anim (until the lead removes it) hides and scales the nose_gear / main_gear nodes themselves: this
## script only moves their children, so the two never fight.

const TEX: String = "res://assets/ours/world/ho229/textures/"
const SURFACES: Array[String] = ["Elevon_I_L", "Elevon_O_L", "Elevon_I_R", "Elevon_O_R"]
const NEEDLES: Array[String] = ["Needle_ias", "Needle_alt", "Needle_alt_km", "Needle_turn", "Ball_slip", "Needle_fuel",
	"Needle_rpm_l", "Needle_rpm_r"]
const ANCHORS: Array[String] = ["Seat", "Eye", "Gunsight", "Gun_L", "Gun_R", "Exhaust_L", "Exhaust_R", "Hardpoint_L",
	"Hardpoint_R", "NoseTip", "TailCentre", "WingTip_L", "WingTip_R", "Wheel_N", "Wheel_L", "Wheel_R"]
## Pose keys eased toward their targets (the rest are read as they come).
const EASED: Array[String] = ["pitch", "roll", "yaw", "flaps", "airbrake", "gear", "canopy", "nosewheel", "throttle_l",
	"throttle_r"]
const DEFAULT_CFG: Dictionary = {
	"rates": {"pitch": 4.0, "roll": 4.0, "yaw": 3.0, "flaps": 0.5, "airbrake": 1.4, "gear": 0.3333, "canopy": 0.6667,
		"nosewheel": 2.5, "throttle_l": 2.0, "throttle_r": 2.0, "needles": 6.0},
	"angles_deg": {"elevon_pitch": 18.0, "elevon_roll": 15.0, "elevon_max": 24.0, "drag_rudder": 62.0, "flap": 48.0,
		"airbrake": 62.0, "canopy": 52.0, "gear_leg": 90.0, "gear_door": 86.0, "nosewheel": 30.0, "stick_pitch": 15.0,
		"stick_roll": 13.0, "throttle": 55.0, "fan_rad_s": 42.0},
	"gear_sequence": {"doors": 0.15},
	"lod": {"lod1_m": 70.0, "lod2_m": 260.0, "margin_m": 12.0, "cockpit_m": 30.0},
	"gauges": {"ias_max_kmh": 1000.0, "ias_deg": [-160.0, 160.0], "alt_m_per_turn": 1000.0, "alt_km_per_turn": 10000.0,
		"turn_deg": 40.0, "slip_deg": 26.0, "fuel_deg": [-120.0, 120.0], "rpm_deg": [-150.0, 150.0], "rpm_scale": 0.9},
	"parked": {"snow": 0.2, "canopy": 1.0},
	"damage": {"patch_at": [0.3, 0.55, 0.8], "holes": 0.45},
	"pilot": {"show": true, "hide_within_m": 0.6},
	"fx": {"haze_from": 0.3, "flame_from": 0.86, "start_smoke_s": 3.0, "dust_speed": 4.0, "vapour_from": 0.05},
	"wreck": {"drop": 0.95, "pitch_deg": -5.0, "roll_deg": 6.0, "tip_offset": [2.6, -1.62, 3.6], "tip_rot_deg": [0.0, 34.0, -8.0],
		"fire_s": 40.0, "elevon_deg": [14.0, -20.0, 9.0, -6.0]},
}

var cfg: Dictionary = {}
## Captures and tests: the frame's own easing stops (advance() still steps it).
var frozen: bool = false
var state: StringName = &"flying"
var snow: float = 0.0
## Current (eased) and target pose values; raw values (speed, spools, vapour, on_ground, dmg) live in _raw.
var _cur: Dictionary = {}
var _tgt: Dictionary = {}
var _raw: Dictionary = {"spool_l": 0.0, "spool_r": 0.0, "speed": 0.0, "on_ground": true, "vapour": 0.0, "g": 1.0,
	"dmg": {}}
var _ins_tgt: Dictionary = {"ias_kmh": 0.0, "alt_m": 0.0, "slip": 0.0, "turn": 0.0, "fuel": 1.0, "rpm_l": 0.0, "rpm_r": 0.0}
var _ins_cur: Dictionary = {}
var _n: Dictionary = {}           # node name -> Node3D (the parts this script moves)
var _rest: Dictionary = {}        # node name -> its rest Transform3D
var _fx: Dictionary = {}          # effect name -> node (built on demand)
var _wheel_rot: float = 0.0
var _fan_rot: Vector2 = Vector2.ZERO
var _start_t: Vector2 = Vector2(-1.0, -1.0)   # the start smoke's remaining seconds per engine
var _prev_spool: Vector2 = Vector2.ZERO
var _wreck_t: float = 0.0
var _tilt: Transform3D = Transform3D.IDENTITY
var _forced_lod: int = -1
var _overlay_snow: ShaderMaterial
var _overlay_char: ShaderMaterial
var _overlay_dmg: ShaderMaterial
## Show the seated pilot in flight (hidden whenever the current camera sits at the Eye: the cockpit view).
var show_pilot: bool = true
var _ready_done: bool = false


func _ready() -> void:
	cfg = load_cfg()
	for k: String in EASED:
		var v: float = 1.0 if k == "gear" else 0.0
		_cur[k] = v
		_tgt[k] = v
	for k2: String in _ins_tgt.keys():
		_ins_cur[k2] = float(_ins_tgt[k2])
	_collect()
	apply_lod_ranges(self, cfg)
	_reticle_mat()
	_glass_mat(self)
	_cabin_finish()
	show_pilot = bool((cfg["pilot"] as Dictionary).get("show", true))
	_ready_done = true
	_apply()
	set_state(state)
	set_process(false)
	if state == &"flying" and get_parent().is_in_group(&"jet_flights"):
		cycle_hood(false)


## jet.json's "model" over the defaults (one level of merging per section).
static func load_cfg() -> Dictionary:
	var out: Dictionary = DEFAULT_CFG.duplicate(true)
	var t: Dictionary = GLData.table("jet") if Engine.get_main_loop() != null else {}
	var m: Dictionary = t.get("model", {})
	for sec: Variant in m.keys():
		if str(sec).begins_with("_"):
			continue
		if out.get(sec) is Dictionary and m[sec] is Dictionary:
			(out[sec] as Dictionary).merge(m[sec], true)
		else:
			out[sec] = m[sec]
	return out


func _collect() -> void:
	_n = {}
	_rest = {}
	_fx = {}
	for c: Node in get_children():
		if String(c.name).begins_with("Fx_"):   # (a duplicate of a model whose effects were live)
			remove_child(c)
			c.queue_free()
	var names: Array[String] = []
	names.append_array(SURFACES)
	names.append_array(NEEDLES)
	names.append_array(["Flap_L", "Flap_R", "Airbrake_L", "Airbrake_R", "DragRudder_U_L", "DragRudder_D_L", "DragRudder_U_R",
		"DragRudder_D_R", "Door_N_L", "Door_N_R", "Door_M_LO", "Door_M_LI", "Door_M_RI", "Door_M_RO", "NoseLeg", "NoseSteer",
		"NoseWheel", "MainLeg_L", "MainLeg_R", "MainWheel_L", "MainWheel_R", "Canopy_Hood", "Stick", "Throttle_L",
		"Throttle_R", "Fan_L", "Fan_R", "Airframe", "WingOuter_R", "WingOuter_L", "engine_l", "engine_r", "canopy",
		"Break_R_stub", "Break_R_tip", "Reticle", "Cockpit", "Pilot", "Windscreen", "HoodGlass", "Eye",
		"Dmg_L_1", "Dmg_L_2", "Dmg_L_3", "Dmg_R_1", "Dmg_R_2", "Dmg_R_3"])
	for nm: String in names:
		var n: Node3D = find_child(nm, true, false) as Node3D
		if n == null:
			continue
		_n[nm] = n
		if not n.has_meta(&"ho_rest"):
			n.set_meta(&"ho_rest", n.transform)   # (meta survives duplicate(): a copy of a posed model keeps the true rest)
		_rest[nm] = n.get_meta(&"ho_rest")


## The node a part is (tests, the shots tool), or null.
func part(nm: String) -> Node3D:
	return _n.get(nm, find_child(nm, true, false)) as Node3D


# ================================================================== the contract

func set_pose(p: Dictionary) -> void:
	for k: Variant in p.keys():
		var key: String = str(k)
		match key:
			"throttle":
				_tgt["throttle_l"] = clampf(float(p[k]), 0.0, 1.0)
				_tgt["throttle_r"] = clampf(float(p[k]), 0.0, 1.0)
				_raw["has_throttle"] = true
			"throttle_l", "throttle_r":
				_tgt[key] = clampf(float(p[k]), 0.0, 1.0)
				_raw["has_throttle"] = true
			"dmg":
				var d: Dictionary = (_raw["dmg"] as Dictionary).duplicate()
				d.merge(p[k] as Dictionary, true)
				if d != _raw["dmg"]:   # (T-373: the flight sends it every frame; the patches and the skin's overlays were
					_raw["dmg"] = d    # set again every frame, ~0.2 ms; the overlay's model_inv follows in advance())
					_damage_changed()
			_:
				if _tgt.has(key):
					var lo: float = -1.0 if key in ["pitch", "roll", "yaw", "nosewheel"] else 0.0
					_tgt[key] = clampf(float(p[k]), lo, 1.0)
				else:
					_raw[key] = p[k]
	if not bool(_raw.get("has_throttle", false)):
		_tgt["throttle_l"] = clampf(float(_raw["spool_l"]), 0.0, 1.0)
		_tgt["throttle_r"] = clampf(float(_raw["spool_r"]), 0.0, 1.0)
	set_process(true)


func set_instruments(d: Dictionary) -> void:
	for k: Variant in d.keys():
		if _ins_tgt.has(str(k)):
			_ins_tgt[str(k)] = float(d[k])
	set_process(true)


func set_state(s: StringName) -> void:
	state = s
	if not _ready_done:
		return
	match s:
		&"parked":
			set_snow(float((cfg["parked"] as Dictionary).get("snow", 0.35)))
			_tgt["canopy"] = float((cfg["parked"] as Dictionary).get("canopy", 1.0))
			_tgt["gear"] = 1.0
			_raw["on_ground"] = true
			_wreck_pose(false)
		&"wreck":
			set_snow(0.0)
			_wreck_pose(true)
			_wreck_t = 0.0
		_:
			set_snow(0.0)
			_wreck_pose(false)
	_reticle_vis()
	_damage_changed()
	_pilot_vis()
	settle()
	set_process(true)


## Snow on the top surfaces (0 none .. 1 a thick fall): a shader overlay on the skin, none at 0.
func set_snow(amount: float) -> void:
	snow = clampf(amount, 0.0, 1.0)
	if not _ready_done:
		return
	if snow > 0.001 and _overlay_snow == null:
		_overlay_snow = _overlay(SNOW_SHADER)
	if _overlay_snow != null:
		_overlay_snow.set_shader_parameter(&"amount", snow)
		_overlay_snow.set_shader_parameter(&"origin", _origin())
	_apply_overlays()


## The skin's overlay: snow when there is snow, else the battle damage when a wing is hit, else none (the wreck's char
## is _wreck_pose's).
func _apply_overlays() -> void:
	if state == &"wreck" or not _ready_done:
		return
	var air: Node = _n.get("Airframe")
	if air == null:
		return
	var use: Material = null
	if snow > 0.001:
		use = _overlay_snow
	elif _wing_dmg() != Vector2.ZERO:
		if _overlay_dmg == null:
			_overlay_dmg = _overlay(DAMAGE_SHADER)
		var wd: Vector2 = _wing_dmg()
		_overlay_dmg.set_shader_parameter(&"dmg_l", wd.x * float((cfg["damage"] as Dictionary).get("holes", 0.45)) / 0.45)
		_overlay_dmg.set_shader_parameter(&"dmg_r", wd.y * float((cfg["damage"] as Dictionary).get("holes", 0.45)) / 0.45)
		_overlay_dmg.set_shader_parameter(&"model_inv", _model_inv())
		use = _overlay_dmg
	for mi: MeshInstance3D in WorldArt.meshes(air):
		var nm: String = String(mi.name)
		if nm.begins_with("Break_") or nm.begins_with("Dmg_") or _under(mi, "Cockpit") or _under(mi, "Pilot"):
			continue
		mi.material_overlay = use


## dmg.wing_l / wing_r (0..1).
func _wing_dmg() -> Vector2:
	var d: Dictionary = _raw.get("dmg", {})
	return Vector2(clampf(float(d.get("wing_l", 0.0)), 0.0, 1.0), clampf(float(d.get("wing_r", 0.0)), 0.0, 1.0))


func _model_inv() -> Transform3D:
	return global_transform.affine_inverse() if is_inside_tree() else transform.affine_inverse()


## The wings' wounds: the shot-away sections (Dmg_<side>_<n>, more as the value grows past damage.patch_at) and the
## bullet holes and scorch of the overlay. The wreck shows them all.
func _damage_changed() -> void:
	if not _ready_done:
		return
	var wd: Vector2 = _wing_dmg() if state != &"wreck" else Vector2.ONE
	var at: Array = (cfg["damage"] as Dictionary).get("patch_at", [0.3, 0.55, 0.8])
	for i: int in 3:
		for sd: String in ["L", "R"]:
			var n: Node3D = _n.get("Dmg_%s_%d" % [sd, i + 1])
			if n != null:
				n.visible = (wd.x if sd == "L" else wd.y) >= float(at[mini(i, at.size() - 1)])
	_apply_overlays()


## Wing damage drawn now (tests): how many shot-away sections show per side.
func damage_patches_shown() -> Vector2i:
	var out: Vector2i = Vector2i.ZERO
	for i: int in 3:
		var l: Node3D = _n.get("Dmg_L_%d" % (i + 1))
		var r: Node3D = _n.get("Dmg_R_%d" % (i + 1))
		if l != null and l.visible:
			out.x += 1
		if r != null and r.visible:
			out.y += 1
	return out


func _pilot_vis() -> void:
	var p: Node3D = _n.get("Pilot")
	if p == null:
		return
	var on: bool = state == &"flying" and show_pilot
	if on and is_inside_tree():
		var cam: Camera3D = get_viewport().get_camera_3d()
		var eye: Node3D = _n.get("Eye")
		if cam != null and eye != null and cam.global_position.distance_to(eye.global_position) < float((cfg["pilot"] as Dictionary).get("hide_within_m", 0.6)):
			on = false
	p.visible = on


## Jumps every eased value to its target (captures, a freshly placed jet).
func settle() -> void:
	for k: String in EASED:
		_cur[k] = float(_tgt[k])
	for k2: String in _ins_tgt.keys():
		_ins_cur[k2] = float(_ins_tgt[k2])
	_apply()


## Fitting and returning open the parked hood. Boarding closes it on the flight copy.
func cycle_hood(open: bool) -> void:
	_cur["canopy"] = 0.0 if open else 1.0
	_tgt["canopy"] = 1.0 if open else 0.0
	_apply()
	set_process(true)


## One step of the easing (the frame's _process; tests and the shots tool call it directly).
func advance(dt: float) -> void:
	var rates: Dictionary = cfg["rates"]
	var moving: bool = false
	for k: String in EASED:
		var c: float = float(_cur[k])
		var t: float = float(_tgt[k])
		if not is_equal_approx(c, t):
			_cur[k] = move_toward(c, t, float(rates.get(k, 2.0)) * dt)
			if k == "canopy" and dt > 0.0 and not frozen and is_visible_in_tree():
				var hinge: Node3D = _n.get("Canopy_Hood")
				if hinge != null and hinge.is_visible_in_tree():
					if c == 0.0 or c == 1.0:
						AudioDirector.play_3d("reload_bolt_back", hinge.global_position, -9.0, 0.04)
					if _cur[k] == t:
						AudioDirector.play_3d("jet_gear_thunk", hinge.global_position, -8.0, 0.04)
			moving = true
	var kn: float = 1.0 - exp(-float(rates.get("needles", 6.0)) * dt)
	for k2: String in _ins_tgt.keys():
		var a: float = float(_ins_cur[k2])
		var b: float = float(_ins_tgt[k2])
		if absf(a - b) > 1e-4:
			_ins_cur[k2] = lerpf(a, b, kn)
			moving = true
	var ang: Dictionary = cfg["angles_deg"]
	var sp: Vector2 = Vector2(float(_raw["spool_l"]), float(_raw["spool_r"]))
	_fan_rot += sp * float(ang.get("fan_rad_s", 42.0)) * dt
	if bool(_raw.get("on_ground", false)) and float(_cur["gear"]) > 0.9:
		_wheel_rot -= float(_raw.get("speed", 0.0)) / 0.3 * dt
	_apply()
	if _overlay_dmg != null and snow <= 0.001 and _wing_dmg() != Vector2.ZERO:
		_overlay_dmg.set_shader_parameter(&"model_inv", _model_inv())
	_pilot_vis()
	var fx_on: bool = _effects(dt)
	if not moving and not fx_on and sp == Vector2.ZERO and (float(_raw.get("speed", 0.0)) < 0.1 or not bool(_raw.get("on_ground", false))):
		set_process(false)


func _process(delta: float) -> void:
	if not frozen:
		advance(delta)


## The eased value of a pose key (tests).
func current(key: String) -> float:
	if _cur.has(key):
		return float(_cur[key])
	if _ins_cur.has(key):
		return float(_ins_cur[key])
	return float(_raw.get(key, 0.0))


## The gear's sequence at g (0 up .. 1 down): [door opening 0..1, leg extension 0..1].
func gear_phase(g: float) -> Vector2:
	var dd: float = float((cfg["gear_sequence"] as Dictionary).get("doors", 0.15))
	var door: float = clampf(minf(g / dd, (1.0 - g) / dd), 0.0, 1.0)
	var leg: float = smoothstep(0.0, 1.0, clampf((g - dd) / (1.0 - 2.0 * dd), 0.0, 1.0))
	return Vector2(door, leg)


# ================================================================== posing the nodes

func _rot(nm: String, angle_rad: float, axis: Vector3 = Vector3.RIGHT) -> void:
	var n: Node3D = _n.get(nm)
	if n == null:
		return
	var r: Transform3D = _rest[nm]
	n.transform = Transform3D(r.basis * Basis(axis, angle_rad), r.origin)


func _apply() -> void:
	if _n.is_empty():
		return
	var a: Dictionary = cfg["angles_deg"]
	var pitch: float = float(_cur["pitch"])
	var roll: float = float(_cur["roll"])
	var yaw: float = float(_cur["yaw"])
	var emax: float = float(a["elevon_max"])
	if state != &"wreck":
		for nm: String in SURFACES:
			var s: float = 1.0 if nm.ends_with("_R") else -1.0
			var d: float = clampf(pitch * float(a["elevon_pitch"]) + roll * float(a["elevon_roll"]) * s, -emax, emax)
			_rot(nm, deg_to_rad(d))
	for sd: String in ["L", "R"]:
		var s2: float = 1.0 if sd == "R" else -1.0
		var open: float = maxf(0.0, yaw * s2) * deg_to_rad(float(a["drag_rudder"]))
		_rot("DragRudder_U_" + sd, open)
		_rot("DragRudder_D_" + sd, open)
		_rot("Flap_" + sd, float(_cur["flaps"]) * deg_to_rad(float(a["flap"])))
		_rot("Airbrake_" + sd, float(_cur["airbrake"]) * deg_to_rad(float(a["airbrake"])))
	_rot("Canopy_Hood", smoothstep(0.0, 1.0, float(_cur["canopy"])) * deg_to_rad(float(a["canopy"])))
	# the gear: the doors open, the legs swing, the doors close (forward retraction, about each leg's local X)
	var ph: Vector2 = gear_phase(float(_cur["gear"]))
	var door: float = ph.x * deg_to_rad(float(a["gear_door"]))
	for dn: String in ["Door_N_L", "Door_N_R", "Door_M_LO", "Door_M_LI", "Door_M_RI", "Door_M_RO"]:
		_rot(dn, door)
	var leg: float = (1.0 - ph.y) * deg_to_rad(float(a["gear_leg"]))
	for ln: String in ["NoseLeg", "MainLeg_L", "MainLeg_R"]:
		_rot(ln, leg)
	_rot("NoseSteer", -float(_cur["nosewheel"]) * deg_to_rad(float(a["nosewheel"])) * ph.y, Vector3.UP)
	for wn: String in ["NoseWheel", "MainWheel_L", "MainWheel_R"]:
		_rot(wn, _wheel_rot * (0.3 / 0.27 if wn == "NoseWheel" else 0.3 / 0.32))
	# the cockpit
	var st: Node3D = _n.get("Stick")
	if st != null:
		var r: Transform3D = _rest["Stick"]
		st.transform = Transform3D(r.basis * Basis(Vector3.RIGHT, pitch * deg_to_rad(float(a["stick_pitch"]))) *
			Basis(Vector3.BACK, -roll * deg_to_rad(float(a["stick_roll"]))), r.origin)
	_rot("Throttle_L", (0.5 - float(_cur["throttle_l"])) * deg_to_rad(float(a["throttle"])))
	_rot("Throttle_R", (0.5 - float(_cur["throttle_r"])) * deg_to_rad(float(a["throttle"])))
	_rot("Fan_L", _fan_rot.x, Vector3.BACK)
	_rot("Fan_R", -_fan_rot.y, Vector3.BACK)
	_needles()


func _needles() -> void:
	var g: Dictionary = cfg["gauges"]
	var ias_d: Array = g["ias_deg"]
	var f: float = clampf(float(_ins_cur["ias_kmh"]) / float(g["ias_max_kmh"]), 0.0, 1.0)
	_dial("Needle_ias", lerpf(float(ias_d[0]), float(ias_d[1]), f))
	var alt: float = maxf(0.0, float(_ins_cur["alt_m"]))
	_dial("Needle_alt", fposmod(alt, float(g["alt_m_per_turn"])) / float(g["alt_m_per_turn"]) * 360.0)
	_dial("Needle_alt_km", fposmod(alt, float(g["alt_km_per_turn"])) / float(g["alt_km_per_turn"]) * 360.0)
	_dial("Needle_turn", clampf(float(_ins_cur["turn"]), -1.0, 1.0) * float(g["turn_deg"]))
	_dial("Ball_slip", -clampf(float(_ins_cur["slip"]), -1.0, 1.0) * float(g["slip_deg"]))
	var fd: Array = g["fuel_deg"]
	_dial("Needle_fuel", lerpf(float(fd[0]), float(fd[1]), clampf(float(_ins_cur["fuel"]), 0.0, 1.0)))
	var rd: Array = g["rpm_deg"]
	for e: String in ["l", "r"]:
		var rpm: float = clampf(float(_ins_cur["rpm_" + e]), 0.0, 1.0) * float(g["rpm_scale"])
		_dial("Needle_rpm_" + e, lerpf(float(rd[0]), float(rd[1]), rpm))


## A needle at `deg` clockwise from 12 o'clock as the pilot sees the dial (its node's local Z faces the pilot).
func _dial(nm: String, deg: float) -> void:
	_rot(nm, -deg_to_rad(deg), Vector3.BACK)


## A needle's angle as the pilot reads it (degrees clockwise from 12 o'clock; tests).
func dial_deg(nm: String) -> float:
	var n: Node3D = _n.get(nm)
	if n == null:
		return NAN
	var r: Transform3D = _rest[nm]
	var local: Basis = r.basis.inverse() * n.transform.basis
	return -rad_to_deg(local.get_euler().z)


# ================================================================== LODs

## Visibility ranges for every mesh under `root` by name: *_LOD1 / *_LOD2 the far bands, the cockpit's meshes only
## near, the rest (LOD0) up to lod1_m. Self fade (a dithered crossfade on Forward+). Static: Ho229Part's pickups use
## it too (a part node carries its LODs).
static func apply_lod_ranges(root: Node, c: Dictionary = {}, forced: int = -1) -> void:
	var l: Dictionary = (c.get("lod", {}) as Dictionary) if not c.is_empty() else (DEFAULT_CFG["lod"] as Dictionary)
	var l1: float = float(l.get("lod1_m", 70.0))
	var l2: float = float(l.get("lod2_m", 260.0))
	var mg: float = float(l.get("margin_m", 12.0))
	var ck: float = float(l.get("cockpit_m", 30.0))
	for mi: MeshInstance3D in WorldArt.meshes(root):
		var nm: String = String(mi.name)
		var lod: int = 2 if nm.ends_with("_LOD2") else (1 if nm.ends_with("_LOD1") else 0)
		mi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
		var b: float = 0.0
		var e: float = 0.0
		var bm: float = 0.0
		var em: float = 0.0
		if forced >= 0:
			if lod != forced:
				b = 0.0
				e = 0.001     # (a range that never holds: hidden)
		elif lod == 0:
			e = ck if _under(mi, "Cockpit") else l1
			em = mg * (0.4 if _under(mi, "Cockpit") else 1.0)
		elif lod == 1:
			b = l1
			bm = mg
			e = l2
			em = mg * 2.5
		else:
			b = l2
			bm = mg * 2.5
		mi.visibility_range_begin = b
		mi.visibility_range_begin_margin = bm
		mi.visibility_range_end = e
		mi.visibility_range_end_margin = em


## Standalone pickups use the same glazing and range limits as the assembled aircraft.
static func prepare_part(p: Node3D) -> void:
	apply_lod_ranges(p)
	_glass_mat(p)


static func _under(n: Node, ancestor: String) -> bool:
	var p: Node = n
	while p != null:
		if String(p.name) == ancestor:
			return true
		p = p.get_parent()
	return false


## Captures and tests: show only LOD `i` at any distance (-1: the ranges again).
func force_lod(i: int) -> void:
	_forced_lod = i
	apply_lod_ranges(self, cfg, i)


## The triangles of each LOD (and the jacks) under this model: {lod0, lod1, lod2, jacks}.
func lod_triangles() -> Dictionary:
	var out: Dictionary = {"lod0": 0, "lod1": 0, "lod2": 0, "jacks": 0}
	for mi: MeshInstance3D in WorldArt.meshes(self):
		var nm: String = String(mi.name)
		var t: int = _own_tris(mi)
		if _under(mi, "Jacks"):
			out["jacks"] += t
		elif nm.begins_with("Break_") or nm.begins_with("Fx_"):
			continue
		elif nm.ends_with("_LOD2"):
			out["lod2"] += t
		elif nm.ends_with("_LOD1"):
			out["lod1"] += t
		else:
			out["lod0"] += t
	return out


## One mesh instance's own triangles (WorldArt.triangles counts the whole subtree).
static func _own_tris(mi: MeshInstance3D) -> int:
	if mi.mesh == null or mi.mesh.get_surface_count() == 0:
		return 0
	var t: int = 0
	for s: int in mi.mesh.get_surface_count():
		var arr: Array = mi.mesh.surface_get_arrays(s)
		var idx: Variant = arr[Mesh.ARRAY_INDEX]
		t += ((idx as PackedInt32Array).size() if idx != null else (arr[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()) / 3
	return t


# ================================================================== the wreck

func _wreck_pose(on: bool) -> void:
	var w: Dictionary = cfg["wreck"]
	var tilt: Transform3D = Transform3D.IDENTITY
	if on:
		var piv: Vector3 = Vector3(0.0, 1.4, 0.0)
		var b: Basis = Basis.from_euler(Vector3(deg_to_rad(float(w["pitch_deg"])), 0.0, deg_to_rad(float(w["roll_deg"]))))
		tilt = Transform3D(Basis.IDENTITY, Vector3(0.0, -float(w["drop"]), 0.0)) * Transform3D(Basis.IDENTITY, piv) * Transform3D(b, Vector3.ZERO) * Transform3D(Basis.IDENTITY, -piv)
	_tilt = tilt
	for nm: String in ["Airframe", "engine_l", "engine_r", "canopy"]:
		var n: Node3D = _n.get(nm)
		if n != null:
			n.transform = tilt * (_rest[nm] as Transform3D)
	var tip: Node3D = _n.get("WingOuter_R")
	if tip != null:
		var r: Transform3D = _rest["WingOuter_R"]
		if on:
			var tr: Array = w["tip_rot_deg"]
			var to: Array = w["tip_offset"]
			var want: Transform3D = Transform3D(Basis.from_euler(Vector3(deg_to_rad(float(tr[0])), deg_to_rad(float(tr[1])), deg_to_rad(float(tr[2])))),
				r.origin + Vector3(float(to[0]), float(to[1]), float(to[2])))
			tip.transform = tilt.affine_inverse() * want
		else:
			tip.transform = r
	for bn: String in ["Break_R_stub", "Break_R_tip"]:
		var b2: Node3D = _n.get(bn)
		if b2 != null:
			b2.visible = on
	for gn: String in ["NoseLeg", "MainLeg_L", "MainLeg_R", "Canopy_Hood"]:
		var g: Node3D = _n.get(gn)
		if g != null:
			g.visible = not on
	if on:
		var ed: Array = w["elevon_deg"]
		for i: int in SURFACES.size():
			_rot(SURFACES[i], deg_to_rad(float(ed[i % ed.size()])))
		if _overlay_char == null:
			_overlay_char = _overlay(CHAR_SHADER)
		_overlay_char.set_shader_parameter(&"origin", _origin())
	for mi: MeshInstance3D in WorldArt.meshes(self):
		if on:
			mi.material_overlay = _overlay_char
		elif mi.material_overlay == _overlay_char:
			mi.material_overlay = null
	if not on:
		_fx_off(["WreckFire", "WreckFire2", "WreckSmoke"])


# ================================================================== effects

func _effects(dt: float) -> bool:
	var fx: Dictionary = cfg["fx"]
	var any: bool = false
	var dmg: Dictionary = _raw.get("dmg", {})
	var flying: bool = state != &"wreck"
	var sp: Vector2 = Vector2(float(_raw["spool_l"]), float(_raw["spool_r"]))
	for i: int in 2:
		var side: String = "L" if i == 0 else "R"
		var eng: String = "engine_l" if i == 0 else "engine_r"
		var level: int = int(dmg.get(eng, 0))
		var s: float = sp[i] if level < 3 else 0.0
		var en: Node3D = _n.get(eng)
		var fitted: bool = en == null or en.is_visible_in_tree()
		# heat haze and a faint flame at high spool
		var haze: float = clampf((s - float(fx["haze_from"])) / (1.0 - float(fx["haze_from"])), 0.0, 1.0) if flying and fitted else 0.0
		if haze > 0.0 or _fx.has("Haze_" + side):
			var h: MeshInstance3D = _haze(side)
			h.visible = haze > 0.0
			(h.material_override as ShaderMaterial).set_shader_parameter(&"strength", haze)
			any = any or haze > 0.0
		var flame: float = clampf((s - float(fx["flame_from"])) / (1.0 - float(fx["flame_from"])), 0.0, 1.0) if flying and fitted else 0.0
		if flame > 0.0 or _fx.has("Flame_" + side):
			var fl: MeshInstance3D = _flame(side)
			fl.visible = flame > 0.0
			(fl.material_override as ShaderMaterial).set_shader_parameter(&"strength", flame)
			any = any or flame > 0.0
		# start-up smoke when a spool rises from zero
		if _prev_spool[i] <= 0.02 and s > 0.02 and fitted:
			_start_t[i] = float(fx["start_smoke_s"])
		if _start_t[i] > 0.0:
			_start_t[i] -= dt
			any = true
		_emit("Start_" + side, "Exhaust_" + side, "start", _start_t[i] > 0.0)
		# damage: smoke, then fire, then a thin dark trail from a dead engine
		_emit("Smoke_" + side, "Exhaust_" + side, "smoke", level == 1 or level == 3)
		_emit("Fire_" + side, "Exhaust_" + side, "fire", level == 2)
		_emit("FireSmoke_" + side, "Exhaust_" + side, "smoke_dark", level == 2)
		any = any or level > 0
		_prev_spool[i] = s
	var leak: bool = bool(dmg.get("fuel_leak", false))
	_emit("Leak", "TailCentre", "leak", leak and flying)
	any = any or leak
	var vap: float = float(_raw.get("vapour", 0.0))
	for side2: String in ["L", "R"]:
		_emit("Vapour_" + side2, "WingTip_" + side2, "vapour", vap > float(fx["vapour_from"]) and flying, vap)
	any = any or vap > float(fx["vapour_from"])
	var dusty: bool = flying and bool(_raw.get("on_ground", false)) and float(_raw.get("speed", 0.0)) > float(fx["dust_speed"]) and float(_cur["gear"]) > 0.9
	for w: String in ["N", "L", "R"]:
		_emit("Dust_" + w, "Wheel_" + w, "dust", dusty, clampf(float(_raw.get("speed", 0.0)) / 30.0, 0.2, 1.0))
	any = any or dusty
	if state == &"wreck":
		_wreck_t += dt
		var burning: bool = _wreck_t < float((cfg["wreck"] as Dictionary).get("fire_s", 40.0))
		_emit("WreckFire", "", "fire_big", burning, 1.0, _tilt * Vector3(0.6, 1.9, 0.6))
		_emit("WreckFire2", "", "fire", burning, 1.0, _tilt * Vector3(5.45, 1.75, 1.1))
		_emit("WreckSmoke", "", "smoke_column", true, 1.0 if burning else 0.5, _tilt * Vector3(0.5, 2.4, 0.8))
		if _overlay_char != null:
			_overlay_char.set_shader_parameter(&"ember", 1.0 if burning else 0.25)
		any = true
	return any


## Where the model stands (the overlays' noise is laid out from here: small numbers, no precision blocks).
func _origin() -> Vector3:
	return global_position if is_inside_tree() else position


func _notification(what: int) -> void:
	if what == NOTIFICATION_ENTER_TREE and _ready_done:
		if _overlay_snow != null:
			_overlay_snow.set_shader_parameter(&"origin", _origin())
		if _overlay_char != null:
			_overlay_char.set_shader_parameter(&"origin", _origin())


func _fx_off(names: Array) -> void:
	for nm: Variant in names:
		var p: Node = _fx.get(str(nm))
		if p is GPUParticles3D:
			Effects.smoke_budget.stop(p)


func _anchor_pos(an: String) -> Vector3:
	var a: Node3D = find_child(an, true, false) as Node3D if an != "" else null
	return a.position if a != null else Vector3.ZERO


## An emitter on (built the first time) or off. `amount` scales its density (0..1).
func _emit(nm: String, an: String, kind: String, on: bool, amount: float = 1.0, at: Vector3 = Vector3.INF) -> void:
	var p: GPUParticles3D = _fx.get(nm) as GPUParticles3D
	if p == null:
		if not on:
			return
		p = _particles(kind)
		p.name = "Fx_" + nm
		p.position = at if at.is_finite() else _anchor_pos(an)
		add_child(p)
		_fx[nm] = p
	if kind in ["start", "smoke", "smoke_dark", "smoke_column", "vapour"]:
		# A displaced loop is still requested. Don't evict another emitter
		# every frame while waiting for a slot. Stop cancels queued loops too.
		if on != (p.emitting or Effects.smoke_budget.waiting.has(p)):
			if on:
				Effects.smoke_budget.start(p)
			else:
				Effects.smoke_budget.stop(p)
	elif p.emitting != on:
		p.emitting = on
	p.amount_ratio = clampf(amount, 0.05, 1.0)


# ---- the emitters: [colour, size m, lifetime s, speed m/s, gravity y, spread deg, amount, additive, world space, grow]
const KINDS: Dictionary = {
	"start": [Color(0.32, 0.3, 0.28, 0.22), 0.9, 0.85, 3.0, 0.6, 25.0, 14, false, true, 2.6],
	"smoke": [Color(0.42, 0.42, 0.42, 0.3), 1.0, 1.7, 1.5, 0.4, 12.0, 26, false, true, 3.0],
	"smoke_dark": [Color(0.12, 0.11, 0.1, 0.4), 1.2, 2.0, 1.5, 0.6, 14.0, 26, false, true, 3.2],
	"fire": [Color(1.0, 0.5, 0.15, 0.9), 0.7, 0.55, 2.0, 1.5, 18.0, 50, true, true, 0.5],
	"fire_big": [Color(1.0, 0.45, 0.12, 0.9), 1.6, 0.9, 2.2, 2.5, 30.0, 70, true, true, 0.6],
	"smoke_column": [Color(0.1, 0.095, 0.09, 0.26), 2.4, 3.0, 2.6, 1.4, 14.0, 24, false, true, 3.5],
	"leak": [Color(0.85, 0.88, 0.9, 0.28), 0.35, 1.4, 0.6, 0.0, 6.0, 50, false, true, 4.0],
	"vapour": [Color(0.95, 0.97, 1.0, 0.2), 0.22, 0.45, 7.0, 0.0, 2.0, 48, false, true, 2.2],
	"dust": [Color(0.6, 0.56, 0.5, 0.45), 0.8, 1.4, 1.8, -0.5, 60.0, 30, false, true, 2.2],
}


func _particles(kind: String) -> GPUParticles3D:
	var k: Array = KINDS[kind]
	var p: GPUParticles3D = GPUParticles3D.new()
	p.amount = int(k[6])
	p.lifetime = float(k[2])
	p.local_coords = not bool(k[8])
	p.emitting = false
	p.visibility_aabb = AABB(Vector3(-30, -10, -30), Vector3(60, 40, 60))
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var pm: ParticleProcessMaterial = ParticleProcessMaterial.new()
	pm.direction = Vector3(0, 0.3, 1).normalized() if kind in ["start", "smoke", "smoke_dark", "fire", "leak"] else Vector3.UP
	if kind == "vapour":
		pm.direction = Vector3.BACK   # (aft: a streak even before the jet's own speed stretches it)
	if kind == "dust":
		pm.direction = Vector3(0, 0.5, 1).normalized()
	pm.spread = float(k[5])
	pm.initial_velocity_min = float(k[3]) * 0.6
	pm.initial_velocity_max = float(k[3]) * 1.3
	pm.gravity = Vector3(0, float(k[4]), 0)
	pm.damping_min = 0.4
	pm.damping_max = 1.2
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	pm.emission_sphere_radius = 0.6 if kind in ["fire_big", "smoke_column"] else 0.12
	pm.scale_min = 0.7
	pm.scale_max = 1.3
	var sc: Curve = Curve.new()
	sc.add_point(Vector2(0.0, 0.35))
	sc.add_point(Vector2(1.0, 1.0))
	var st: CurveTexture = CurveTexture.new()
	st.curve = sc
	pm.scale_curve = st
	pm.scale_max = float(k[9]) * 0.5 + 0.8
	var ramp: Gradient = Gradient.new()
	ramp.set_color(0, Color(1, 1, 1, 0.0))
	ramp.add_point(0.12, Color(1, 1, 1, 1.0))
	ramp.set_color(ramp.get_point_count() - 1, Color(1, 1, 1, 0.0))
	var gt: GradientTexture1D = GradientTexture1D.new()
	gt.gradient = ramp
	pm.color_ramp = gt
	pm.color = k[0]
	p.process_material = pm
	var q: QuadMesh = QuadMesh.new()
	q.size = Vector2(float(k[1]), float(k[1]))
	q.material = _puff_mat(k[0], bool(k[7]))
	if kind in ["smoke", "smoke_dark"]:
		# The chase camera needs to see the damaged engine at close range.
		p.set_meta(&"damage_smoke", true)
		var mat := q.material as StandardMaterial3D
		mat.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_ALPHA
		mat.distance_fade_min_distance = 1.5
		mat.distance_fade_max_distance = 5.0
	p.draw_pass_1 = q
	return p


static var _puff_tex: GradientTexture2D
static var _puff_cache: Dictionary = {}


static func _puff_mat(c: Color, add: bool) -> StandardMaterial3D:
	var key: String = "%s%s" % [c.to_html(), add]
	if _puff_cache.has(key):
		return _puff_cache[key]
	if _puff_tex == null:
		_puff_tex = GradientTexture2D.new()
		_puff_tex.fill = GradientTexture2D.FILL_RADIAL
		_puff_tex.fill_from = Vector2(0.5, 0.5)
		_puff_tex.fill_to = Vector2(1.0, 0.5)
		var g: Gradient = Gradient.new()
		g.set_color(0, Color(1, 1, 1, 1))
		g.add_point(0.5, Color(1, 1, 1, 0.45))
		g.set_color(g.get_point_count() - 1, Color(1, 1, 1, 0))
		_puff_tex.gradient = g
		_puff_tex.width = 64
		_puff_tex.height = 64
	var m: StandardMaterial3D = StandardMaterial3D.new()
	m.albedo_texture = _puff_tex
	m.albedo_color = Color(1, 1, 1, 1)
	m.vertex_color_use_as_albedo = true
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED if add else BaseMaterial3D.SHADING_MODE_PER_PIXEL
	if add:
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_puff_cache[key] = m
	return m


const HAZE_SHADER: String = """shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
uniform float strength = 0.0;
void fragment() {
	float edge = pow(clamp(abs(dot(NORMAL, VIEW)), 0.0, 1.0), 1.2);
	float along = 1.0 - UV.y;
	vec2 off = vec2(sin(TIME * 31.0 + UV.y * 47.0 + UV.x * 13.0), cos(TIME * 27.0 + UV.y * 41.0)) * 0.006 * strength * edge * along;
	ALBEDO = textureLod(screen_tex, SCREEN_UV + off, 0.0).rgb;
	ALPHA = clamp(strength * edge * along * 1.6, 0.0, 1.0);
}
"""

const FLAME_SHADER: String = """shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_add, shadows_disabled;
uniform float strength = 0.0;
void fragment() {
	float along = UV.y;
	float edge = pow(clamp(abs(dot(NORMAL, VIEW)), 0.0, 1.0), 2.0);
	float flick = 0.8 + 0.2 * sin(TIME * 60.0 + UV.x * 20.0);
	vec3 core = mix(vec3(0.55, 0.65, 1.0), vec3(1.0, 0.55, 0.2), smoothstep(0.0, 0.6, along));
	ALBEDO = core * 2.2 * flick;
	ALPHA = strength * edge * (1.0 - smoothstep(0.2, 1.0, along)) * 0.75;
}
"""

const SNOW_SHADER: String = """shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_back;
uniform float amount = 0.0;
uniform vec3 origin = vec3(0.0);
varying vec3 wpos;
varying vec3 wnrm;
float h21(vec2 p) { vec3 p3 = fract(vec3(p.xyx) * 0.1031); p3 += dot(p3, p3.yzx + 33.33); return fract((p3.x + p3.y) * p3.z); }
float vnoise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h21(i), h21(i + vec2(1, 0)), f.x), mix(h21(i + vec2(0, 1)), h21(i + vec2(1, 1)), f.x), f.y);
}
void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz - origin;
	wnrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}
void fragment() {
	float up = smoothstep(0.45, 0.9, wnrm.y);
	float n = vnoise(wpos.xz * 2.3) * 0.55 + vnoise(wpos.xz * 9.0) * 0.3 + vnoise(wpos.xz * 31.0) * 0.15;
	float cover = smoothstep(1.0 - amount * 0.72, 1.12 - amount * 0.72, n + up * 0.08);
	ALBEDO = vec3(0.84, 0.87, 0.92) * (0.92 + 0.08 * n);
	ROUGHNESS = 0.82;
	SPECULAR = 0.3;
	ALPHA = clamp(cover * up * min(1.0, amount * 2.5), 0.0, 0.94);
}
"""

const DAMAGE_SHADER: String = """shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_back;
uniform float dmg_l = 0.0;
uniform float dmg_r = 0.0;
uniform mat4 model_inv = mat4(1.0);
varying vec3 mpos;
float h21(vec2 p) { vec3 p3 = fract(vec3(p.xyx) * 0.1031); p3 += dot(p3, p3.yzx + 33.33); return fract((p3.x + p3.y) * p3.z); }
float vnoise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h21(i), h21(i + vec2(1, 0)), f.x), mix(h21(i + vec2(0, 1)), h21(i + vec2(1, 1)), f.x), f.y);
}
void vertex() { mpos = (model_inv * (MODEL_MATRIX * vec4(VERTEX, 1.0))).xyz; }
void fragment() {
	float d = (mpos.x < 0.0 ? dmg_l : dmg_r) * smoothstep(1.5, 2.1, abs(mpos.x));
	if (d <= 0.001) { discard; }
	vec2 g = mpos.xz / 0.2;
	vec2 cell = floor(g);
	vec2 f = fract(g) - 0.5;
	float h = h21(cell + 3.7);
	vec2 off = vec2(h21(cell + 17.3), h21(cell + 41.7)) - 0.5;
	float r = 0.06 + 0.07 * h21(cell + 5.1);
	float dist = length(f - off * 0.5);
	float burst = smoothstep(0.35, 0.75, vnoise(mpos.xz * 0.9 + 7.0));
	float hit = step(h, d * 0.5 * burst);
	float hole = hit * (1.0 - smoothstep(r * 0.65, r, dist));
	float ring = hit * clamp((1.0 - smoothstep(r, r * 1.45, dist)) - hole, 0.0, 1.0);
	float n = vnoise(mpos.xz * 1.2) * 0.6 + vnoise(mpos.xz * 4.3) * 0.4;
	float scorch = d * smoothstep(0.66 - d * 0.22, 0.88, n);
	vec3 col = vec3(0.08, 0.072, 0.06);
	col = mix(col, vec3(0.3, 0.25, 0.18), clamp(ring * 1.5, 0.0, 1.0));
	col = mix(col, vec3(0.012), hole);
	ALBEDO = col;
	ROUGHNESS = 0.9;
	ALPHA = clamp(max(max(hole, ring * 0.7), scorch * 0.6), 0.0, 1.0);
}
"""

const CABIN_NOISE: String = """
varying vec3 lpos;
float h21(vec2 p) { vec3 p3 = fract(vec3(p.xyx) * 0.1031); p3 += dot(p3, p3.yzx + 33.33); return fract((p3.x + p3.y) * p3.z); }
float vnoise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h21(i), h21(i + vec2(1, 0)), f.x), mix(h21(i + vec2(0, 1)), h21(i + vec2(1, 1)), f.x), f.y);
}
void vertex() { lpos = VERTEX; }
"""

const CABIN_SHADER: String = """shader_type spatial;
uniform vec3 enamel = vec3(0.021, 0.025, 0.026);
""" + CABIN_NOISE + """
void fragment() {
	// The panel's origin is the instrument datum. The lip rubs through before the centre does.
	vec2 p = vec2(lpos.x, dot(lpos.yz, vec2(0.9703, -0.2419)));
	float border = min(0.302 - abs(p.x), 0.125 - abs(p.y - 0.01));
	float edge = (1.0 - smoothstep(0.0, 0.012, abs(border))) * (1.0 - smoothstep(0.04, 0.08, abs(lpos.z)));
	float grain = vnoise(UV * 216.0);
	float chips = smoothstep(0.74, 0.86, grain * 0.52 + vnoise(UV * 55.0) * 0.36 + edge * 0.33);
	float patina = vnoise(UV * 15.0);
	ALBEDO = mix(enamel * (0.69 + 0.45 * patina + 0.32 * grain), vec3(0.31, 0.29, 0.25), chips);
	ROUGHNESS = 0.5 + 0.23 * patina - 0.27 * chips;
	METALLIC = 0.18 + 0.65 * chips;
}
"""

const GLASS_SHADER: String = """shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
uniform vec3 tint = vec3(0.079, 0.17, 0.20);
""" + CABIN_NOISE + """
void fragment() {
	float fr = pow(1.0 - clamp(abs(dot(NORMAL, VIEW)), 0.0, 1.0), 2.7);
	// Object-space marks follow both panes in flight. Keep the pilot's sight line clear.
	vec2 p = vec2(lpos.x + lpos.z * 0.63, lpos.y - lpos.z * 0.27);
	float dust = 1.0 - smoothstep(-0.035, 0.21, lpos.y);
	float flecks = vnoise(p * 130.0);
	float film = vnoise(p * 8.0) * (0.4 + 0.6 * flecks);
	float hair = abs(fract(dot(p, vec2(17.1, 8.8)) + film * 0.016) - 0.5);
	float scratch = (1.0 - smoothstep(0.003, 0.018, hair)) * smoothstep(0.49, 0.79, film) * 0.42;
	float wear = (dust * film + scratch) * (1.0 - smoothstep(4.0, 9.0, length(VERTEX)));
	ALBEDO = mix(tint, vec3(0.54, 0.51, 0.4), 0.45 * wear);
	ROUGHNESS = 0.105 + film * 0.08 + wear * 0.22;
	SPECULAR = FRONT_FACING ? 0.64 : 0.28;
	EMISSION = vec3(0.20, 0.36, 0.44) * fr + vec3(0.22) * scratch;
	ALPHA = FRONT_FACING ? 0.125 + 0.46 * fr + 0.22 * wear : 0.024 + 0.07 * fr + 0.06 * wear;
}
"""

const CHAR_SHADER: String = """shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_back;
uniform float amount = 1.0;
uniform float ember = 1.0;
uniform vec3 origin = vec3(0.0);
varying vec3 wpos;
float h21(vec2 p) { vec3 p3 = fract(vec3(p.xyx) * 0.1031); p3 += dot(p3, p3.yzx + 33.33); return fract((p3.x + p3.y) * p3.z); }
float vnoise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h21(i), h21(i + vec2(1, 0)), f.x), mix(h21(i + vec2(0, 1)), h21(i + vec2(1, 1)), f.x), f.y);
}
void vertex() { wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz - origin; }
void fragment() {
	vec2 p = mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8)) * (wpos.xz + vec2(wpos.y * 0.7, -wpos.y * 0.4));
	float n = vnoise(p * 0.9) * 0.5 + vnoise(p * 2.7) * 0.3 + vnoise(p * 8.1) * 0.2;
	float e = vnoise(p * 5.0 + vec2(TIME * 0.15, 0.0));
	ALBEDO = mix(vec3(0.018, 0.016, 0.015), vec3(0.11, 0.095, 0.08), smoothstep(0.45, 0.85, n));
	ROUGHNESS = 0.96;
	EMISSION = vec3(1.0, 0.32, 0.06) * smoothstep(0.86, 0.97, e) * smoothstep(0.42, 0.25, n) * ember * 2.5;
	ALPHA = clamp(amount * (0.8 + 0.2 * smoothstep(0.3, 0.7, n)), 0.0, 1.0);
}
"""


static func _overlay(code: String) -> ShaderMaterial:
	var sh: Shader = Shader.new()
	sh.code = code
	var m: ShaderMaterial = ShaderMaterial.new()
	m.shader = sh
	return m


func _haze(side: String) -> MeshInstance3D:
	var nm: String = "Haze_" + side
	if _fx.has(nm):
		return _fx[nm]
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = "Fx_" + nm
	var cm: CylinderMesh = CylinderMesh.new()
	cm.top_radius = 0.26
	cm.bottom_radius = 0.75
	cm.height = 4.2
	cm.cap_top = false
	cm.cap_bottom = false
	cm.radial_segments = 12
	mi.mesh = cm
	mi.material_override = _overlay(HAZE_SHADER)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.rotation_degrees = Vector3(90.0, 0.0, 0.0)   # local +Y (the cone's top) toward -Z: the narrow end at the nozzle
	mi.position = _anchor_pos("Exhaust_" + side) + Vector3(0.0, 0.0, 2.1)
	add_child(mi)
	_fx[nm] = mi
	return mi


func _flame(side: String) -> MeshInstance3D:
	var nm: String = "Flame_" + side
	if _fx.has(nm):
		return _fx[nm]
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = "Fx_" + nm
	var cm: CylinderMesh = CylinderMesh.new()
	cm.top_radius = 0.2
	cm.bottom_radius = 0.02
	cm.height = 1.3
	cm.cap_top = false
	cm.cap_bottom = false
	cm.radial_segments = 10
	mi.mesh = cm
	mi.material_override = _overlay(FLAME_SHADER)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	mi.position = _anchor_pos("Exhaust_" + side) + Vector3(0.0, 0.0, 0.6)
	add_child(mi)
	_fx[nm] = mi
	return mi


## How many effect nodes exist and how many are live (tests: a parked jet has none).
func fx_live() -> int:
	var n: int = 0
	for k: Variant in _fx.keys():
		var p: Node = _fx[k]
		if p is GPUParticles3D and (p as GPUParticles3D).emitting:
			n += 1
		elif p is MeshInstance3D and (p as MeshInstance3D).visible:
			n += 1
	return n


func fx_count() -> int:
	return _fx.size()


# ================================================================== the sight

func _reticle_mat() -> void:
	var r: MeshInstance3D = _n.get("Reticle") as MeshInstance3D
	if r == null:
		return
	var m: StandardMaterial3D = StandardMaterial3D.new()
	if ResourceLoader.exists(TEX + "ho229_reticle.png"):
		m.albedo_texture = load(TEX + "ho229_reticle.png")
	m.albedo_color = Color(1.0, 0.75, 0.4)
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	r.material_override = m
	r.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## Change only the paint slots on this cockpit. The dial atlas and moving needles remain untouched.
func _cabin_finish() -> void:
	var cabin := _n.get("Cockpit") as MeshInstance3D
	if cabin == null or cabin.mesh == null:
		return
	var panel := WorldArt.mat("mats_black_paint@local")
	var shell := WorldArt.mat("paint_3a3c39")
	for i: int in cabin.mesh.get_surface_count():
		var base := cabin.mesh.surface_get_material(i)
		if base == panel or base == shell:
			var finish := _overlay(CABIN_SHADER)
			if base == shell:
				finish.set_shader_parameter(&"enamel", Vector3(0.046, 0.051, 0.042))
			cabin.set_surface_override_material(i, finish)


## Both pane origins coincide at rest so finish and dirt match on either side of the bow.
static func _glass_mat(root: Node3D) -> void:
	var glass: ShaderMaterial
	for nm: String in ["Windscreen", "HoodGlass"]:
		var g := root.find_child(nm, true, false) as MeshInstance3D
		if g == null:
			continue
		if glass == null:
			glass = _overlay(GLASS_SHADER)
		g.material_override = glass
		g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _reticle_vis() -> void:
	var r: Node3D = _n.get("Reticle")
	if r != null:
		r.visible = state == &"flying"


## Every anchor's position in the model's frame (the lead reads jet.json's cockpit / eye / muzzles from these).
func anchor_positions() -> Dictionary:
	var out: Dictionary = {}
	for a: String in ANCHORS:
		var n: Node3D = find_child(a, true, false) as Node3D
		if n != null:
			out[a] = n.position
	return out
