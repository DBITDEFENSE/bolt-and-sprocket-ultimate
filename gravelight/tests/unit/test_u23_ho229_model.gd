extends GutTest
## T-335 (UPDATE 23 §5): the rebuilt Ho 229 (assets/ours/world/ho229, tools_src/blender/world/ho229.py) and its
## Ho229Model: the pose contract (every key moves its node, missing keys keep their values, the eased rates, the gear's
## sequence), the anchors, the LOD budgets, the part nodes against Ho229Airframe.PART_NODES, the working needles, the
## effects off on a parked jet, the wreck, the airframe's wiring.

var _m: Ho229Model


func before_each() -> void:
	_m = null
	var inst: Node3D = WorldArt.instance("ho229", "Ho229Model")
	if inst == null or WorldArt.part(inst, "Elevon_I_L") == null:
		if inst != null:
			inst.free()
		return
	inst.set_script(Ho229Model)
	add_child_autofree(inst)
	_m = inst as Ho229Model


func _need() -> bool:
	if _m == null:
		pending("the rebuilt Ho 229 GLB is not imported in this checkout")
		return false
	return true


func _xf(nm: String) -> Transform3D:
	return _m.part(nm).transform


func _moved(a: Transform3D, b: Transform3D) -> bool:
	return not a.is_equal_approx(b)


func _angle_from_rest(nm: String) -> float:
	var n: Node3D = _m.part(nm)
	var r: Transform3D = n.get_meta(&"ho_rest")
	return rad_to_deg((r.basis.inverse() * n.transform.basis).get_rotation_quaternion().get_angle())


# ------------------------------------------------------------------ the contract

func test_every_pose_key_moves_its_node() -> void:
	if not _need():
		return
	var rows: Array = [
		["pitch", 1.0, ["Elevon_I_L", "Elevon_O_L", "Elevon_I_R", "Elevon_O_R", "Stick"]],
		["roll", 1.0, ["Elevon_I_L", "Elevon_O_R", "Stick"]],
		["yaw", 1.0, ["DragRudder_U_R", "DragRudder_D_R"]],
		["yaw", -1.0, ["DragRudder_U_L", "DragRudder_D_L"]],
		["flaps", 1.0, ["Flap_L", "Flap_R"]],
		["airbrake", 1.0, ["Airbrake_L", "Airbrake_R"]],
		["canopy", 1.0, ["Canopy_Hood"]],
		["gear", 0.0, ["NoseLeg", "MainLeg_L", "MainLeg_R"]],
		["nosewheel", 1.0, ["NoseSteer"]],
		["throttle", 1.0, ["Throttle_L", "Throttle_R"]],
	]
	for r: Array in rows:
		_m.set_pose({"pitch": 0.0, "roll": 0.0, "yaw": 0.0, "flaps": 0.0, "airbrake": 0.0, "canopy": 0.0, "gear": 1.0, "nosewheel": 0.0, "throttle": 0.5})
		_m.settle()
		var before: Dictionary = {}
		for nm: String in r[2]:
			assert_not_null(_m.part(nm), "node %s exists" % nm)
			before[nm] = _xf(nm)
		_m.set_pose({r[0]: r[1]})
		_m.settle()
		for nm2: String in r[2]:
			assert_true(_moved(before[nm2], _xf(nm2)), "%s = %s moves %s" % [r[0], r[1], nm2])
	# roll: the elevons go opposite ways; pitch: the same way
	_m.set_pose({"roll": 1.0, "pitch": 0.0, "throttle": 0.5, "gear": 1.0})
	_m.settle()
	var l: float = _signed("Elevon_O_L")
	var rr: float = _signed("Elevon_O_R")
	assert_lt(l * rr, 0.0, "roll deflects the elevons opposite ways")
	assert_gt(rr, 0.0, "roll right (right wing down): the right elevon's trailing edge up")
	_m.set_pose({"roll": 0.0, "pitch": 1.0})
	_m.settle()
	assert_gt(_signed("Elevon_O_L"), 0.0, "pitch up: both trailing edges up")
	assert_gt(_signed("Elevon_O_R"), 0.0)
	# spool spins the fans, speed on the ground turns the wheels
	var fan: Transform3D = _xf("Fan_L")
	var wh: Transform3D = _xf("MainWheel_L")
	_m.set_pose({"spool_l": 1.0, "speed": 20.0, "on_ground": true})
	_m.advance(0.1)
	assert_true(_moved(fan, _xf("Fan_L")), "spool_l spins the port intake fan")
	assert_true(_moved(wh, _xf("MainWheel_L")), "rolling on the ground turns the wheels")


## The rotation about the node's own X (its hinge axis), degrees.
func _signed(nm: String) -> float:
	var n: Node3D = _m.part(nm)
	var r: Transform3D = n.get_meta(&"ho_rest")
	return rad_to_deg((r.basis.inverse() * n.transform.basis).get_euler().x)


func test_missing_keys_keep_their_values() -> void:
	if not _need():
		return
	_m.set_pose({"flaps": 1.0, "airbrake": 1.0, "canopy": 1.0, "gear": 0.0})
	_m.settle()
	_m.set_pose({"pitch": 0.4})
	_m.settle()
	assert_almost_eq(_m.current("flaps"), 1.0, 0.001, "flaps kept")
	assert_almost_eq(_m.current("airbrake"), 1.0, 0.001, "airbrake kept")
	assert_almost_eq(_m.current("canopy"), 1.0, 0.001, "canopy kept")
	assert_almost_eq(_m.current("gear"), 0.0, 0.001, "gear kept")
	_m.set_instruments({"ias_kmh": 400.0, "fuel": 0.3})
	_m.settle()
	_m.set_instruments({"alt_m": 120.0})
	_m.settle()
	assert_almost_eq(_m.current("ias_kmh"), 400.0, 0.01, "an instrument keeps its value too")
	assert_almost_eq(_m.current("fuel"), 0.3, 0.001)


func test_eased_rates() -> void:
	if not _need():
		return
	var rates: Dictionary = _m.cfg["rates"]
	assert_almost_eq(1.0 / float(rates["gear"]), 3.0, 0.2, "the gear takes about 3 s")
	assert_almost_eq(1.0 / float(rates["flaps"]), 2.0, 0.2, "the flaps about 2 s")
	assert_lt(1.0 / float(rates["airbrake"]), 1.0, "the airbrake under 1 s")
	assert_almost_eq(1.0 / float(rates["canopy"]), 1.5, 0.15, "the canopy about 1.5 s")
	_m.set_pose({"flaps": 0.0, "airbrake": 0.0, "canopy": 0.0})
	_m.settle()
	_m.set_pose({"flaps": 1.0, "airbrake": 1.0, "canopy": 1.0})
	_m.advance(0.5)
	assert_almost_eq(_m.current("flaps"), 0.5 * float(rates["flaps"]), 0.01, "flaps half-way in about 1 s")
	assert_almost_eq(_m.current("canopy"), 0.5 * float(rates["canopy"]), 0.01)
	assert_almost_eq(_m.current("airbrake"), minf(1.0, 0.5 * float(rates["airbrake"])), 0.01)
	_m.advance(2.0)
	assert_almost_eq(_m.current("flaps"), 1.0, 0.001, "and there")
	# the surfaces each at their own rate: pitch is fast, the gear is slow
	_m.set_pose({"pitch": 1.0, "gear": 0.0})
	_m.advance(0.1)
	assert_gt(_m.current("pitch"), 1.0 - _m.current("gear"), "the elevons outrun the gear")


func test_gear_sequence_ends_fully_up_and_down() -> void:
	if not _need():
		return
	var leg_max: float = float((_m.cfg["angles_deg"] as Dictionary)["gear_leg"])
	_m.set_pose({"gear": 1.0})
	_m.settle()
	assert_almost_eq(_angle_from_rest("NoseLeg"), 0.0, 0.01, "down: the legs at rest")
	assert_almost_eq(_angle_from_rest("Door_M_LO"), 0.0, 0.01, "down: the bay doors shut")
	_m.set_pose({"gear": 0.0})
	_m.advance(0.3)
	assert_gt(_angle_from_rest("Door_M_LO"), 20.0, "the doors open first")
	assert_lt(_angle_from_rest("MainLeg_L"), 1.0, "before the legs move")
	for i: int in 12:
		_m.advance(0.1)
	assert_gt(_angle_from_rest("Door_M_LO"), 80.0, "mid-travel the doors stand open")
	assert_between(_angle_from_rest("MainLeg_L"), 10.0, leg_max - 10.0, "and the legs are swinging")
	for i2: int in 20:
		_m.advance(0.1)
	assert_almost_eq(_m.current("gear"), 0.0, 0.0001)
	assert_almost_eq(_angle_from_rest("MainLeg_L"), leg_max, 0.1, "up: the legs fully retracted")
	assert_almost_eq(_angle_from_rest("NoseLeg"), leg_max, 0.1)
	assert_almost_eq(_angle_from_rest("Door_M_LO"), 0.0, 0.01, "up: the doors shut again")
	assert_almost_eq(_angle_from_rest("Door_N_L"), 0.0, 0.01)
	# the retracted wheels are inside the wing (above the lower skin's lowest point there)
	var w: Node3D = _m.part("MainWheel_L")
	assert_gt(w.global_position.y - _m.global_position.y, 1.1, "the retracted main wheel sits up in the wing")
	_m.set_pose({"gear": 1.0})
	for i3: int in 32:
		_m.advance(0.1)
	assert_almost_eq(_angle_from_rest("MainLeg_L"), 0.0, 0.01, "down again: the legs at rest")
	assert_almost_eq(_angle_from_rest("Door_M_RO"), 0.0, 0.01, "and the doors shut")


func test_never_touches_the_gear_parts_jetflight_scales() -> void:
	if not _need():
		return
	var ng: Node3D = _m.part("nose_gear")
	var mg: Node3D = _m.part("main_gear")
	ng.scale = Vector3.ONE * 0.5   # (JetFlight._gear_anim, until the lead removes it)
	var xa: Transform3D = ng.transform
	var xb: Transform3D = mg.transform
	_m.set_pose({"gear": 0.0, "nosewheel": 1.0})
	_m.advance(1.0)
	_m.settle()
	assert_eq(ng.transform, xa, "nose_gear's own transform is JetFlight's")
	assert_eq(mg.transform, xb)


# ------------------------------------------------------------------ the instruments

func test_instruments_move_their_needles() -> void:
	if not _need():
		return
	var g: Dictionary = _m.cfg["gauges"]
	_m.set_instruments({"ias_kmh": 0.0, "alt_m": 0.0, "turn": 0.0, "slip": 0.0, "fuel": 0.0, "rpm_l": 0.0, "rpm_r": 0.0})
	_m.settle()
	var rest: Dictionary = {}
	for nm: String in Ho229Model.NEEDLES:
		assert_not_null(_m.part(nm), "needle %s" % nm)
		rest[nm] = _xf(nm)
	_m.set_instruments({"ias_kmh": 250.0, "alt_m": 250.0, "turn": 1.0, "slip": 0.5, "fuel": 0.5, "rpm_l": 1.0, "rpm_r": 0.5})
	_m.settle()
	for nm2: String in Ho229Model.NEEDLES:
		assert_true(_moved(rest[nm2], _xf(nm2)), "%s moves" % nm2)
	var ias: Array = g["ias_deg"]
	assert_almost_eq(_m.dial_deg("Needle_ias"), lerpf(float(ias[0]), float(ias[1]), 0.25), 0.5, "250 km/h on the airspeed dial")
	assert_almost_eq(_m.dial_deg("Needle_alt"), 90.0, 0.5, "250 m: a quarter turn")
	assert_almost_eq(_m.dial_deg("Needle_turn"), float(g["turn_deg"]), 0.5, "a full-rate turn")
	assert_almost_eq(_m.dial_deg("Needle_fuel"), 0.0, 0.5, "half a tank: straight up")
	var rd: Array = g["rpm_deg"]
	assert_almost_eq(_m.dial_deg("Needle_rpm_l"), lerpf(float(rd[0]), float(rd[1]), float(g["rpm_scale"])), 0.5, "full rpm")
	assert_lt(_m.dial_deg("Needle_rpm_r"), _m.dial_deg("Needle_rpm_l"), "the other engine lower")
	# they ease (not snap) between frames
	_m.set_instruments({"ias_kmh": 750.0})
	_m.advance(0.05)
	assert_between(_m.current("ias_kmh"), 251.0, 749.0, "the needle swings, it does not jump")


# ------------------------------------------------------------------ the model

func test_anchors() -> void:
	if not _need():
		return
	var a: Dictionary = _m.anchor_positions()
	for nm: String in Ho229Model.ANCHORS:
		assert_true(a.has(nm), "anchor %s" % nm)
	var eye: Vector3 = a["Eye"]
	var sight: Vector3 = a["Gunsight"]
	assert_lt(sight.z, eye.z, "the sight is ahead of the eye")
	assert_between(eye.y - sight.y, 0.0, 0.15, "the sight's glass just under the line of sight (the middle stays clear)")
	assert_lt(a["Gun_L"].z, -3.0, "the muzzles in the leading edge")
	assert_gt(a["Exhaust_R"].z, 2.9, "the exhausts at the trailing edge")
	assert_almost_eq(a["WingTip_R"].x, 8.35, 0.2, "the wingtips at the span's end")
	assert_almost_eq(a["Wheel_N"].y, 0.0, 0.01, "the tyres touch the floor")
	assert_lt(a["WingTip_L"].x, 0.0, "port is -X")
	assert_lt(a["NoseTip"].z, a["TailCentre"].z, "the nose toward -Z")


func test_frame_and_span() -> void:
	if not _need():
		return
	var box: AABB = WorldArt.local_aabb(_m.part("Airframe"))
	assert_almost_eq(box.size.x, 16.8, 0.15, "span 16.8 m")
	var all: AABB = WorldArt.local_aabb(_m)
	assert_almost_eq(all.position.y, 0.0, 0.03, "the wheels touch y = 0")


func test_lod_budgets_and_ranges() -> void:
	if not _need():
		return
	var t: Dictionary = _m.lod_triangles()
	gut.p("Ho 229 triangles: %s" % str(t))
	assert_between(int(t["lod0"]), 25000, 35000, "LOD0 within the 25-35 k budget")
	assert_between(int(t["lod1"]), 1500, int(t["lod0"]) / 3, "LOD1 a fraction of it")
	assert_between(int(t["lod2"]), 200, int(t["lod1"]) / 2, "LOD2 a fraction of LOD1")
	var l: Dictionary = _m.cfg["lod"]
	var a1: GeometryInstance3D = _m.part("Airframe_LOD1") as GeometryInstance3D
	var a0: GeometryInstance3D = _m.part("Airframe") as GeometryInstance3D
	assert_almost_eq(a1.visibility_range_begin, float(l["lod1_m"]), 0.01, "LOD1 from lod1_m")
	assert_almost_eq(a0.visibility_range_end, float(l["lod1_m"]), 0.01, "LOD0 up to it")
	assert_eq(a0.visibility_range_fade_mode, GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF, "crossfaded, no pop")
	assert_gt(a0.visibility_range_end_margin, 0.0, "over a margin")
	var stick: GeometryInstance3D = _m.part("Stick") as GeometryInstance3D
	assert_almost_eq(stick.visibility_range_end, float(l["cockpit_m"]), 0.01, "the cockpit only near")


func test_part_nodes_match_the_airframe() -> void:
	if not _need():
		return
	for pid: StringName in Ho229Airframe.PARTS:
		var n: Node3D = WorldArt.part(_m, str(Ho229Airframe.PART_NODES[pid]))
		assert_not_null(n, "%s's node" % pid)
		assert_gt(WorldArt.meshes(n).size(), 0, "%s's node draws something (the pickup shows it)" % pid)
	assert_not_null(_m.part("Jacks"))
	assert_not_null(_m.part("Airframe"))
	# a pickup's part carries its LODs: the static range setter hides the far ones up close
	var eng: Node3D = WorldArt.part(_m, "engine_l")
	Ho229Model.apply_lod_ranges(eng)
	var e1: GeometryInstance3D = eng.find_child("engine_l_LOD1", true, false) as GeometryInstance3D
	assert_gt(e1.visibility_range_begin, 10.0, "the pickup's LOD1 is not drawn over its LOD0")


func test_effects_off_when_parked() -> void:
	if not _need():
		return
	_m.set_state(&"parked")
	_m.advance(0.5)
	assert_eq(_m.fx_count(), 0, "a parked jet builds no effects")
	assert_gt(_m.snow, 0.0, "parked: a dusting of snow")
	assert_almost_eq(_m.current("canopy"), float((_m.cfg["parked"] as Dictionary)["canopy"]), 0.001, "the canopy as parked")
	_m.set_state(&"flying")
	assert_eq(_m.snow, 0.0, "no snow in flight")
	_m.set_pose({"spool_l": 1.0, "spool_r": 1.0, "vapour": 1.0, "dmg": {"engine_l": 2, "fuel_leak": true}})
	_m.advance(0.1)
	assert_gt(_m.fx_live(), 4, "haze, flame, fire, vapour and the leak are live")
	_m.set_pose({"spool_l": 0.0, "spool_r": 0.0, "vapour": 0.0, "dmg": {"engine_l": 0, "fuel_leak": false}})
	_m.advance(0.1)
	assert_eq(_m.fx_live(), 2, "only the start smoke (the spools rose from zero a moment ago) still puffs")
	_m.advance(float((_m.cfg["fx"] as Dictionary)["start_smoke_s"]))
	assert_eq(_m.fx_live(), 0, "and then all off again")


func test_start_smoke_when_a_spool_rises_from_zero() -> void:
	if not _need():
		return
	_m.set_pose({"spool_l": 0.0})
	_m.advance(0.1)
	_m.set_pose({"spool_l": 0.2})
	_m.advance(0.1)
	var p: GPUParticles3D = _m.find_child("Fx_Start_L", true, false) as GPUParticles3D
	assert_not_null(p, "the start smoke")
	assert_true(p.emitting)


func test_wreck_state() -> void:
	if not _need():
		return
	var tip: Transform3D = _xf("WingOuter_R")
	_m.set_state(&"wreck")
	assert_true(_m.part("Break_R_stub").visible, "the torn ends show")
	assert_true(_moved(tip, _xf("WingOuter_R")), "the starboard outer wing lies apart")
	assert_false(_m.part("NoseLeg").visible, "the gear is gone")
	assert_not_null((_m.part("Airframe") as GeometryInstance3D).material_overlay, "burnt")
	_m.advance(0.2)
	assert_gt(_m.fx_live(), 1, "it burns")
	_m.set_state(&"flying")
	assert_false(_m.part("Break_R_stub").visible, "a fresh airframe again")
	assert_true(_xf("WingOuter_R").is_equal_approx(tip))
	assert_null((_m.part("Airframe") as GeometryInstance3D).material_overlay)


# ------------------------------------------------------------------ the airframe's wiring

func test_the_airframe_wears_the_model() -> void:
	var jet: Ho229Airframe = Ho229Airframe.new()
	add_child_autofree(jet)
	if not (jet.model_root() is Ho229Model):
		pending("the rebuilt Ho 229 GLB is not imported in this checkout")
		return
	assert_eq((jet.model_root() as Ho229Model).state, &"parked", "the hangar's jet is parked")
	var fm: Node3D = jet.build_flight_model()
	assert_true(fm is Ho229Model, "the flight's copy is a Ho229Model too")
	add_child_autofree(fm)
	assert_eq((fm as Ho229Model).state, &"flying")
	assert_almost_eq((fm as Ho229Model).current("canopy"), 0.0, 0.001, "shut for the flight")
	var hood: Node3D = (fm as Ho229Model).part("Canopy_Hood")
	assert_true(hood.transform.is_equal_approx(hood.get_meta(&"ho_rest")), "the copy's canopy at its true rest (not the parked jet's open pose)")
	assert_true(fm.has_method(&"set_pose") and fm.has_method(&"set_instruments"), "the contract the flight calls")


func test_wing_damage_draws_with_the_value() -> void:
	if not _need():
		return
	_m.set_state(&"flying")
	assert_eq(_m.damage_patches_shown(), Vector2i.ZERO, "a sound airframe")
	_m.set_pose({"dmg": {"wing_r": 0.6}})
	assert_eq(_m.damage_patches_shown(), Vector2i(0, 2), "0.6 on the right wing: two sections shot away there")
	assert_not_null((_m.part("WingOuter_R") as GeometryInstance3D).material_overlay, "bullet holes and scorch")
	_m.set_pose({"dmg": {"wing_l": 1.0}})
	assert_eq(_m.damage_patches_shown(), Vector2i(3, 2), "and the left wing at 1.0: all three")
	var lod1: Node3D = _m.part("Dmg_L_1").find_child("Dmg_L_1_LOD1", true, false) as Node3D
	assert_not_null(lod1, "a darker patch for the far view")
	assert_gt((lod1 as GeometryInstance3D).visibility_range_begin, 10.0, "drawn only from LOD1's range")
	_m.set_pose({"dmg": {"wing_l": 0.0, "wing_r": 0.0}})
	assert_eq(_m.damage_patches_shown(), Vector2i.ZERO, "repaired")
	assert_null((_m.part("Airframe") as GeometryInstance3D).material_overlay, "no overlay left")


func test_the_pilot_rides_in_flight_and_hides_from_the_cockpit_view() -> void:
	if not _need():
		return
	var pl: Node3D = _m.part("Pilot")
	assert_not_null(pl, "the pilot figure")
	_m.set_state(&"parked")
	assert_false(pl.visible, "nobody sits in the parked jet")
	_m.set_state(&"flying")
	assert_true(pl.visible, "in flight he sits there (seen from the chase camera)")
	var cam: Camera3D = Camera3D.new()
	add_child_autofree(cam)
	cam.global_position = _m.part("Eye").global_position
	cam.make_current()
	_m.advance(0.016)
	assert_false(pl.visible, "the cockpit view does not look out through his head")
	cam.global_position += Vector3(0, 4, 15)
	_m.advance(0.016)
	assert_true(pl.visible)


func test_the_intakes_are_closed_cowls() -> void:
	if not _need():
		return
	# no chrome hoop of the engine hangs ahead of the wing: the lip is the airframe's cowl, the fan sits deep inside
	var air: Node3D = _m.part("Airframe")
	var cowl_front: float = WorldArt.local_aabb(air).position.z
	var eng: AABB = WorldArt.local_aabb(_m.part("engine_l"))
	assert_gt(eng.position.z + _m.part("engine_l").position.z, cowl_front + 0.2, "the engine starts well inside the cowl")
	var fan: Node3D = _m.part("Fan_L")
	assert_gt(fan.position.z, cowl_front + 0.3, "the fan is deep in the duct")
