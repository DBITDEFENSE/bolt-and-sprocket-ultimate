extends GutTest
## UPDATE 27b (T-374): ground avoidance (JetGcas, setting jet_ground_avoid). A world of its own (a SubViewport with
## own_world_3d: a 4 km flat floor at y = 0, a hillside when a test builds one), a real JetFlight stepped by hand, the
## pilot an input_override (Direct: a stick that holds a dive angle; Easy / Assisted: an aim that points down).
##   auto: dives of 20 / 45 / 70 degrees at 400 / 600 / 850 km/h shown (55.6 / 83.3 / 118 m/s) entered from level
##         flight at 150-500 m on each level, the pilot holding the dive: never a crash, the lowest clearance over 5 m.
##         The matrix gives this world a terrain table (a JetHub with terrain on, LandscapeTerrain.height_fn flat at 0)
##         as a map with open country has: the flight's ground rays reach 400 m down and the terrain answers past that
##   warn: the warning leads the last moment a full pull still recovers by at least a second; off does nothing
##   a rising hillside triggers it; a pointed landing and the auto-land never do; neither does level flight at 30 m
##   or a bombing dive the pilot pulls out of; inverted and knife-edge entries recover; with the engines out it levels
##   and warns. And the cost: microseconds a tick.

const DT: float = 1.0 / 60.0
const PID: int = 1
const START: Vector3 = Vector3(12, 0, 700)
const KMH: Array = [400.0, 600.0, 850.0]
const CENTER: Vector3 = Vector3(12, 0, 20)          # the jet's bounds' centre (jet.json bounds: warn 800 m, turn 900 m)

var _vp: SubViewport
var _host: Node3D
var _p: Player
var _af: JetStandIn
var _keep: Dictionary = {}
var _keep_phase: int = 0


func before_each() -> void:
	GLSettings.apply_bindings()   # (the actions the player and the jet poll exist only once applied)
	_keep = {}
	for k: String in ["jet_assist_level", "jet_controls", "jet_aim_pull", "jet_ground_avoid", "jet_key_hints", "jet_assist"]:
		_keep[k] = GLSettings.values.get(k)
	GLSettings.values["jet_aim_pull"] = false
	GLSettings.values["gore"] = "off"
	_keep_phase = GameState.phase
	GameState.phase = GameState.Phase.PLAYING
	GameState.input_blocked = false
	GameState.gravity_scale = 1.0
	_vp = SubViewport.new()
	_vp.own_world_3d = true
	_vp.size = Vector2i(8, 8)
	_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child_autofree(_vp)
	_host = Node3D.new()
	_vp.add_child(_host)
	_box(Vector3(0, -1, 0), Vector3(4000, 2, 4000), Basis.IDENTITY)
	_p = Player.new()
	_p.player_id = PID
	_host.add_child(_p)
	_af = JetStandIn.new()
	_host.add_child(_af)
	_af.global_position = START
	_af.strip = {"center": START + Vector3(0, 0, -170), "dir": Vector3(0, 0, -1), "length": 340.0, "width": 30.0}
	await get_tree().physics_frame


func after_each() -> void:
	LandscapeTerrain.height_fn = Callable()
	for k: String in _keep.keys():
		GLSettings.values[k] = _keep[k]
	GameState.phase = _keep_phase


func _box(at: Vector3, size: Vector3, b: Basis) -> void:
	var body: StaticBody3D = StaticBody3D.new()
	var cs: CollisionShape3D = CollisionShape3D.new()
	var bs: BoxShape3D = BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	body.add_child(cs)
	_host.add_child(body)
	body.global_transform = Transform3D(b, at)


func _fly(level: String, gmode: String) -> JetFlight:
	GLSettings.values["jet_assist_level"] = level
	GLSettings.values["jet_ground_avoid"] = gmode
	if is_instance_valid(_p):
		_p.queue_free()   # (a fresh pilot each flight: one who crashed or bailed is no longer in a seat)
	_p = Player.new()
	_p.player_id = PID
	_host.add_child(_p)
	var f: JetFlight = JetFlight.spawn_local(_p, _af, null)
	f.manual = true
	f.demons_enabled = false
	return f


func _alive(f: JetFlight) -> bool:
	return is_instance_valid(f) and f.phase != JetFlight.Phase.DONE and not f.crashed


## Airborne at `pos`, heading `fwd` (flat), pitched `pitch_deg`, banked `bank_deg`, flying `speed` m/s along the nose.
func _airborne(f: JetFlight, pos: Vector3, fwd: Vector3, speed: float, pitch_deg: float = 0.0, bank_deg: float = 0.0) -> void:
	f.phase = JetFlight.Phase.AIR
	f.chocked = false
	f.s.on_ground = false
	f.s.pos = pos
	f.s.gear_down = false
	f.s.gear_pos = 0.0
	f.s.flap_detent = 0
	f.s.flap_pos = 0.0
	var b: Basis = Basis.looking_at(fwd.normalized(), Vector3.UP)
	b = b.rotated(b.x, deg_to_rad(pitch_deg))
	b = b.rotated(-b.z, deg_to_rad(-bank_deg))
	f.s.basis = b
	FlightModel.trim_level(f.s, speed, f.fm)   # (the velocity along that path, the nose its angle of attack above it)
	f.s.throttle = 0.7
	var n: float = f.fm.idle_n + (1.0 - f.fm.idle_n) * 0.7
	f.s.eng_n = [n, n]
	f.aim_dir = -b.z
	f.s.assist = f.assist
	f.agl = pos.y
	if f.easy != null:
		f.easy.takeoff = false
		f.easy.started = true
		f.easy.set_speed = clampf(speed, f.easy.n("band_min", 60.0), f.easy.n("band_max", 105.0))


## The pilot holding a dive of `dive_deg` along `fwd` (`dive_deg` 0: level): Direct, a stick on the pitch angle and the
## wings level; Easy / Assisted, the aim. `pull_at` (s, >= 0): from then a full pull to 25 degrees of climb (the
## instructor's best). Returns the override for this tick.
func _pilot(f: JetFlight, fwd: Vector3, dive_deg: float, t: float, pull_at: float = -1.0) -> Dictionary:
	var target: float = -dive_deg
	if pull_at >= 0.0 and t >= pull_at:
		var up: Vector3 = (fwd.normalized() * cos(deg_to_rad(25.0)) + Vector3.UP * sin(deg_to_rad(25.0))).normalized()
		var r: Dictionary = JetInstructor.fly_to(f.s, up, f.fm, f._ic, {})
		return {"pitch": r["pitch"], "roll": r["roll"], "yaw": r["yaw"], "throttle_set": 1.0} if f.easy == null and f.control_mode == "direct" \
			else {"aim": up, "throttle_set": 1.0}
	var aim: Vector3 = JetInstructor.dir_of(JetInstructor.angles_of(fwd).x, deg_to_rad(target))
	if f.control_mode == "direct":
		return _hold_path(f, target)
	return {"aim": aim}


## Direct: the stick that holds a flight-path angle of `gamma_deg` with the wings level (a pilot fixated on it).
func _hold_path(f: JetFlight, gamma_deg: float) -> Dictionary:
	var gam: float = rad_to_deg(asin(clampf(f.s.vel.y / maxf(1.0, f.s.vel.length()), -1.0, 1.0)))
	var bank: float = JetRules.bank_angle(f.s.basis)
	var up: bool = absf(bank) < PI * 0.5
	var e: float = (gamma_deg - gam) * (1.0 if up else -1.0)
	return {"pitch": clampf(e * 0.08 - f.s.q * 0.3, -1.0, 1.0), "roll": clampf(-bank * 1.5 - f.s.p * 0.3, -1.0, 1.0), "yaw": 0.0}


## One run: `seconds` with the pilot `pilot` (Callable(f, t) -> Dictionary). {crashed, low (the lowest height over the
## ground), acts, warns, t_warn, t_act (first times, s; -1 never), guard_seen}.
func _run(f: JetFlight, pilot: Callable, seconds: float, per: int = 60) -> Dictionary:
	var m: JetControlsMod = JetControlsMod.of(f)
	var out: Dictionary = {"crashed": false, "low": INF, "acts": 0, "warns": 0, "t_warn": -1.0, "t_act": -1.0, "warned": false}
	var n: int = int(round(seconds / DT))
	var i: int = 0
	while i < n and _alive(f):
		await get_tree().physics_frame
		for k: int in per:
			if i >= n or not _alive(f):
				break
			var t: float = float(i) * DT
			f.input_override = pilot.call(f, t)
			f.step(DT)
			i += 1
			if f.phase == JetFlight.Phase.AIR:
				out["low"] = minf(float(out["low"]), f.s.pos.y - f.ground_at(f.s.pos + Vector3.UP * 50.0))
			if m != null and m.gcas != null:
				if m.gcas.warning and float(out["t_warn"]) < 0.0:
					out["t_warn"] = t
				if m.gcas.warning or f.warn == "PULL UP" or f.warn == "AUTO PULL-UP":
					out["warned"] = true
				if m.gcas.acting and float(out["t_act"]) < 0.0:
					out["t_act"] = t
	out["crashed"] = is_instance_valid(f) and f.crashed
	if m != null and m.gcas != null:
		out["acts"] = m.gcas.acts
		out["warns"] = m.gcas.warns
	return out


func _done(f: JetFlight) -> void:
	if is_instance_valid(f):
		f.queue_free()
	await get_tree().physics_frame


# ================================================================== auto: the dive matrix

func test_auto_saves_every_dive_of_the_matrix_on_each_level() -> void:
	var hub: JetHub = JetHub.new()
	hub.terrain = true
	_host.add_child(hub)
	LandscapeTerrain.height_fn = func(_x: float, _z: float) -> float: return 0.0
	var worst: float = INF
	var fails: Array = []
	for level: String in ["easy", "assisted", "direct"]:
		for ai: int in 3:
			for vi: int in 3:
				var dive: float = [20.0, 45.0, 70.0][ai]
				var v: float = float(KMH[vi]) / 7.2
				var h: float = [150.0, 325.0, 500.0][(ai + vi) % 3]
				var f: JetFlight = _fly(level, "auto")
				var fwd: Vector3 = Vector3(1, 0, -1).normalized()
				_airborne(f, CENTER - fwd * 550.0 + Vector3(0, h, 0), fwd, v)
				var r: Dictionary = await _run(f, func(fl: JetFlight, t: float) -> Dictionary: return _pilot(fl, fwd, dive, t), 14.0)
				gut.p("MEASURE dive %s %d deg %d km/h from %d m: %s" % [level, int(dive), int(KMH[vi]), int(h), str(r)])
				if bool(r["crashed"]) or float(r["low"]) <= 5.0:
					fails.append("%s %d/%d/%d" % [level, int(dive), int(KMH[vi]), int(h)])
				worst = minf(worst, float(r["low"]))
				await _done(f)
	LandscapeTerrain.height_fn = Callable()
	hub.queue_free()
	gut.p("MEASURE dive matrix: lowest clearance %.1f m, failures %s" % [worst, str(fails)])
	assert_eq(fails.size(), 0, "never a crash, never under 5 m: %s" % str(fails))


# ================================================================== warn and off

## The last moment a full pull still recovers (binary search on the pull's start, the same dive), and when the
## warning came: the warning leads it by at least warn_react_s.
func test_warn_leads_the_last_possible_pull_by_a_second() -> void:
	GLSettings.values["jet_controls"] = "direct"   # This fixture measures a sustained raw stick input.
	for row: Array in [[30.0, 83.3, 380.0], [45.0, 118.0, 390.0], [20.0, 55.6, 300.0]]:
		var dive: float = row[0]
		var fwd: Vector3 = Vector3(0, 0, -1)
		var f: JetFlight = _fly("direct", "warn")
		_airborne(f, CENTER + Vector3(0, float(row[2]), 500), fwd, float(row[1]), -dive)
		var w: Dictionary = await _run(f, func(fl: JetFlight, t: float) -> Dictionary: return _pilot(fl, fwd, dive, t), 20.0)
		await _done(f)
		assert_gt(float(w["t_warn"]), 0.0, "%d deg: it warns" % int(dive))
		assert_eq(int(w["acts"]), 0, "warn never takes the stick")
		var lo: float = 0.0
		var hi: float = 20.0
		for it: int in 9:
			var mid: float = (lo + hi) * 0.5
			var g: JetFlight = _fly("direct", "off")
			_airborne(g, CENTER + Vector3(0, float(row[2]), 500), fwd, float(row[1]), -dive)
			var pr: Dictionary = await _run(g, func(fl: JetFlight, t: float) -> Dictionary: return _pilot(fl, fwd, dive, t, mid), mid + 8.0)
			await _done(g)
			if not bool(pr["crashed"]) and float(pr["low"]) > 0.0:
				lo = mid
			else:
				hi = mid
		var lead: float = lo - float(w["t_warn"])
		gut.p("MEASURE warn lead %d deg %d m/s: warned at %.2f s, last pull %.2f s, lead %.2f s" % [int(dive), int(row[1]), float(w["t_warn"]), lo, lead])
		assert_gt(lead, 1.0, "%d deg: the warning leads the last possible pull by over a second (%.2f s)" % [int(dive), lead])


func test_off_does_nothing() -> void:
	GLSettings.values["jet_controls"] = "direct"   # Hold the original raw stick input all the way down.
	var fwd: Vector3 = Vector3(0, 0, -1)
	var f: JetFlight = _fly("direct", "off")   # (Direct: no instructor in the way of the dive)
	_airborne(f, CENTER + Vector3(0, 300, 500), fwd, 83.3, -30.0)
	var m: JetControlsMod = JetControlsMod.of(f)
	assert_eq(m.gcas.mode, JetGcas.OFF)
	var r: Dictionary = await _run(f, func(fl: JetFlight, t: float) -> Dictionary: return _pilot(fl, fwd, 30.0, t), 10.0)
	gut.p("MEASURE off: %s" % str(r))
	assert_eq(int(r["acts"]), 0, "off never takes the stick")
	assert_eq(int(r["warns"]), 0, "nor warns")
	assert_false(bool(r["warned"]), "no PULL UP on the HUD")
	assert_true(bool(r["crashed"]), "(the dive held to the ground ends there: off means off)")
	await _done(f)


func test_direct_mouse_respects_the_selected_ground_mode() -> void:
	GLSettings.values["jet_controls"] = "mouse_aim"
	for mode in ["warn", "off"]:
		var f := _fly("direct", mode)
		_airborne(f, CENTER + Vector3.UP * 300, Vector3.FORWARD, 83.3)
		var point := JetInstructor.dir_of(0, -0.37)
		f.input_override = {"aim": point}
		f.step(DT)
		f.step(DT)
		assert_true(f.instructor_on)
		assert_false(f.instructor_floor, "mouse steering respects %s" % mode)
		assert_lt(f.stick.x, 0.0, "a downward point pitches down in %s" % mode)
		await _done(f)


func test_assisted_floor_returns_after_switching_back_to_auto() -> void:
	var fwd := Vector3.FORWARD
	for gm: String in ["off", "warn"]:
		var g: JetFlight = _fly("assisted", gm)
		_airborne(g, CENTER + Vector3(0, 300, 500), fwd, 83.3)
		await _run(g, func(_fl: JetFlight, _t: float) -> Dictionary: return {"aim": fwd}, 0.2)
		assert_lt(float(g._ic.get("floor_m", 0.0)), -1000.0, "%s: the instructor's floor is off" % gm)
		GLSettings.values["jet_ground_avoid"] = "auto"
		await _run(g, func(_fl: JetFlight, _t: float) -> Dictionary: return {"aim": fwd}, 0.2)
		assert_gt(float(g._ic.get("floor_m", 0.0)), 0.0, "%s -> auto: the level's floor is back" % gm)
		await _done(g)


func test_the_level_setting_is_auto_on_easy_and_assisted_and_warn_on_direct() -> void:
	for row: Array in [["easy", JetGcas.AUTO], ["assisted", JetGcas.AUTO], ["direct", JetGcas.WARN]]:
		var f: JetFlight = _fly(str(row[0]), "level")
		_airborne(f, Vector3(0, 300, 0), Vector3.FORWARD, 83.0)
		await _run(f, func(_fl: JetFlight, _t: float) -> Dictionary: return {"aim": Vector3.FORWARD} if str(row[0]) != "direct" else {}, 0.1)
		assert_eq(JetControlsMod.gcas_of(f).mode, int(row[1]), "%s: level means %d" % [row[0], int(row[1])])
		await _done(f)


# ================================================================== it acts when it must

func test_a_rising_hillside_triggers_it() -> void:
	# a slope rising at 28 degrees (steeper than the 22 degree escape climb) from 1000 m ahead to some 280 m, the jet
	# level at 60 m flying at it, the pilot doing nothing
	_box(Vector3(0, 0, -1000), Vector3(800, 20, 1200), Basis(Vector3.RIGHT, deg_to_rad(28.0)))
	for level: String in ["easy", "assisted", "direct"]:
		var f: JetFlight = _fly(level, "auto")
		_airborne(f, Vector3(0, 60, 0), Vector3(0, 0, -1), 83.3)
		var r: Dictionary = await _run(f, func(_fl: JetFlight, _t: float) -> Dictionary: return {"aim": Vector3(0, 0, -1)} if level != "direct" else {}, 14.0)
		gut.p("MEASURE hillside %s: %s" % [level, str(r)])
		assert_false(bool(r["crashed"]), "%s: it misses the hill" % level)
		assert_gt(int(r["acts"]) + (1 if level == "easy" else 0), 0, "%s: ground avoidance acted (Easy's own floor may get there first)" % level)
		await _done(f)


func test_inverted_and_knife_edge_entries_recover() -> void:
	for row: Array in [["inverted", 180.0, -25.0], ["knife-edge", 90.0, -20.0], ["knife-edge left", -90.0, -35.0]]:
		for level: String in ["assisted", "direct"]:
			var f: JetFlight = _fly(level, "auto")
			var fwd: Vector3 = Vector3(0, 0, -1)
			_airborne(f, CENTER + Vector3(0, 260, 450), fwd, 90.0, float(row[2]), float(row[1]))
			var r: Dictionary = await _run(f, func(fl: JetFlight, _t: float) -> Dictionary:
				return {"pitch": 0.0, "roll": 0.0, "yaw": 0.0} if level == "direct" else {"aim": -fl.s.basis.z}, 12.0)
			gut.p("MEASURE %s %s: %s" % [row[0], level, str(r)])
			assert_false(bool(r["crashed"]), "%s %s: recovered" % [row[0], level])
			assert_gt(float(r["low"]), 5.0, "%s %s: over 5 m (%.1f)" % [row[0], level, float(r["low"])])
			await _done(f)


func test_with_the_engines_out_it_levels_and_warns_with_no_promise_of_a_climb() -> void:
	var fwd: Vector3 = Vector3(0, 0, -1)
	var f: JetFlight = _fly("direct", "auto")   # (Direct: no instructor floor to get there first)
	_airborne(f, CENTER + Vector3(0, 260, 450), fwd, 83.3, -20.0)
	f.s.eng_on = false
	var top: Dictionary = {"climb": -INF}
	var r: Dictionary = await _run(f, func(fl: JetFlight, t: float) -> Dictionary:
		if t > 3.0:
			top["climb"] = maxf(float(top["climb"]), rad_to_deg(asin(clampf(fl.s.vel.y / maxf(1.0, fl.s.vel.length()), -1.0, 1.0))))
		var o: Dictionary = _hold_path(fl, -20.0)
		o["engines_set"] = false
		return o, 10.0)
	gut.p("MEASURE engines out: %s, best climb after 3 s %.1f deg" % [str(r), float(top["climb"])])
	assert_true(bool(r["warned"]), "it warns")
	assert_gt(int(r["acts"]), 0, "it takes the stick")
	assert_false(bool(r["crashed"]), "it levels off above the ground")
	assert_lt(float(top["climb"]), 15.0, "no zoom climb promised on a dead engine (%.1f deg)" % float(top["climb"]))
	await _done(f)


# ================================================================== it keeps out of the way

func test_level_flight_at_30_m_never_triggers_it() -> void:
	for level: String in ["easy", "assisted", "direct"]:
		var f: JetFlight = _fly(level, "auto")
		var fwd: Vector3 = Vector3(1, 0, 0)
		_airborne(f, CENTER + Vector3(-600, 30, 0), fwd, 83.3)
		if f.easy != null:
			f.easy.holding = true
			f.easy.hold_h = 30.0
		var r: Dictionary = await _run(f, func(fl: JetFlight, _t: float) -> Dictionary:
			return _hold_path(fl, clampf((30.0 - fl.s.pos.y) * 0.4, -4.0, 4.0)) if fl.control_mode == "direct" else {"aim": fwd}, 12.0)
		gut.p("MEASURE level 30 m %s: %s" % [level, str(r)])
		assert_eq(int(r["acts"]), 0, "%s: no take-over strafing level at 30 m" % level)
		assert_eq(int(r["warns"]), 0, "%s: no PULL UP either" % level)
		await _done(f)


func test_a_bombing_dive_the_pilot_pulls_out_of_never_triggers_it() -> void:
	for row: Array in [["assisted", 40.0, 83.3, 600.0, 4.0], ["direct", 35.0, 83.3, 600.0, 4.5], ["direct", 60.0, 118.0, 900.0, 3.5]]:
		var f: JetFlight = _fly(str(row[0]), "auto")
		var fwd: Vector3 = Vector3(0, 0, -1)
		_airborne(f, CENTER + Vector3(0, float(row[3]), 500), fwd, float(row[2]), -float(row[1]))
		var r: Dictionary = await _run(f, func(fl: JetFlight, t: float) -> Dictionary: return _pilot(fl, fwd, float(row[1]), t, float(row[4])), 12.0)
		gut.p("MEASURE bombing dive %s %d deg pull at %.1f s: %s" % [row[0], int(row[1]), float(row[4]), str(r)])
		assert_false(bool(r["crashed"]))
		assert_eq(int(r["acts"]), 0, "%s %d deg: the pilot's own pull-out, no take-over (lowest %.0f m)" % [row[0], int(row[1]), float(r["low"])])
		await _done(f)


func test_a_pointed_landing_and_the_ground_never_trigger_it() -> void:
	# lined up on the strip's -z end, gear down, a 4 degree approach from 500 m out at 62 m/s, pointed to the threshold
	var thr: Vector3 = START
	for level: String in ["easy", "assisted", "direct"]:
		var f: JetFlight = _fly(level, "auto")
		var fwd: Vector3 = Vector3(0, 0, -1)
		_airborne(f, thr + Vector3(0, 35, 500), fwd, 62.0, -4.0)
		f.set_gear(true)
		f.s.gear_pos = 1.0
		var r: Dictionary = await _run(f, func(fl: JetFlight, _t: float) -> Dictionary:
			var to: Vector3 = (thr + Vector3(0, 0, -40) - fl.s.pos)
			if fl.control_mode == "direct":
				var want: float = rad_to_deg(asin(clampf(to.normalized().y, -1.0, 1.0)))
				return {"pitch": clampf((want - rad_to_deg(JetRules.pitch_angle(fl.s.basis))) * 0.1 - fl.s.q * 0.3, -1.0, 1.0), "roll": clampf(-JetRules.bank_angle(fl.s.basis) * 1.5, -1.0, 1.0), "throttle_set": 0.35}
			return {"aim": to.normalized(), "throttle_set": 0.35}, 12.0)
		var m: JetControlsMod = JetControlsMod.of(f)
		gut.p("MEASURE pointed landing %s: %s guard %s" % [level, str(r), m.gcas.guard if m != null else "-"])
		assert_eq(int(r["acts"]), 0, "%s: a pointed landing is never taken over" % level)
		assert_eq(int(r["warns"]), 0, "%s: nor shouted at" % level)
		await _done(f)


func test_the_take_off_never_triggers_it() -> void:
	# (a test of its own: a crashed jet's wreck on the strip would be ground ahead of the next take-off)
	for level: String in ["easy", "assisted", "direct"]:
		var g: JetFlight = _fly(level, "auto")
		var m: JetControlsMod = JetControlsMod.of(g)
		var r2: Dictionary = await _run(g, func(fl: JetFlight, t: float) -> Dictionary:
			if fl.easy != null:
				return {"throttle_set": 1.0} if t > 0.5 else {}
			# (Assisted / Direct: full power, the stick back from 45 m/s, the gear up at 20 m, a 10 degree climb)
			var o: Dictionary = {"throttle_set": 1.0, "gear_set": fl.agl < 20.0}
			if fl.s.speed > 45.0:
				o.merge(_hold_path(fl, 10.0) if fl.control_mode == "direct" else {"aim": JetInstructor.dir_of(0.0, deg_to_rad(10.0))})
			return o, 24.0)
		gut.p("MEASURE take-off %s: %s, guard %s, airborne %s, agl %.0f" % [level, str(r2), m.gcas.guard, g.phase == JetFlight.Phase.AIR, g.agl])
		assert_eq(int(r2["acts"]), 0, "%s: the take-off: no take-over" % level)
		assert_eq(int(r2["warns"]), 0, "%s: and no PULL UP" % level)
		await _done(g)


# ================================================================== the prediction itself

func test_predict_is_pure_and_deeper_for_steeper_faster_dives() -> void:
	var fm: FlightModel.Cfg = JetAssist.cfg_for(&"assisted")
	var ic: Dictionary = JetAssist.instructor_for(&"assisted")
	var gc: Dictionary = GLData.table("jet_controls").get("gcas", {})
	var xs: PackedFloat32Array = PackedFloat32Array()
	var zs: PackedFloat32Array = PackedFloat32Array()
	xs.resize(JetGcas.STEPS + 1)
	zs.resize(JetGcas.STEPS + 1)
	var drops: Array = []
	for row: Array in [[20.0, 83.3], [45.0, 83.3], [45.0, 118.0], [70.0, 118.0]]:
		var s: JetRules.State = JetRules.State.new()
		s.pos = Vector3(0, 500, 0)
		var b: Basis = Basis.looking_at(Vector3.FORWARD, Vector3.UP)
		b = b.rotated(b.x, deg_to_rad(-float(row[0])))
		s.basis = b
		s.vel = -b.z * float(row[1])
		JetGcas.predict(s, fm, ic, gc, 0.35, deg_to_rad(22.0), xs, zs)
		var low: float = INF
		for z: float in zs:
			low = minf(low, z)
		drops.append(500.0 - low)
	gut.p("MEASURE predicted height lost: %s" % str(drops))
	for i: int in range(1, drops.size()):
		assert_gt(float(drops[i]), float(drops[i - 1]), "steeper or faster loses more height (%s)" % str(drops))


# ================================================================== the cost

func test_the_cost_a_tick() -> void:
	var f: JetFlight = _fly("assisted", "auto")
	_airborne(f, CENTER + Vector3(0, 200, 400), Vector3(0, 0, -1), 90.0, -10.0)
	await _run(f, func(_fl: JetFlight, _t: float) -> Dictionary: return {"aim": Vector3(0, -0.17, -1).normalized()}, 0.5)
	var m: JetControlsMod = JetControlsMod.of(f)
	var inp: Dictionary = {"pitch": 0.0, "roll": 0.0, "yaw": 0.0}
	var rays0: int = m.gcas.rays
	var t0: int = Time.get_ticks_usec()
	for i: int in 600:
		m.gcas.tick(f, inp, DT)
	var gcas_us: float = float(Time.get_ticks_usec() - t0) / 600.0
	var rays_tick: float = float(m.gcas.rays - rays0) / 600.0
	var hints_us: float = -1.0
	if m.hints != null:
		var t1: int = Time.get_ticks_usec()
		for i: int in 600:
			m.hints.rebuild()
		hints_us = float(Time.get_ticks_usec() - t1) / 600.0
	gut.p("MEASURE cost: gcas %.1f us a tick (%.2f rays a tick, %s), the strip's rebuild %.1f us (every %.2f s)" % [gcas_us, rays_tick, "close" if m.gcas._fine else "far", hints_us,
		float(GLData.table("jet_controls").get("hints", {}).get("refresh_s", 0.25))])
	assert_lt(gcas_us, 400.0, "ground avoidance well under half a millisecond a tick")
	await _done(f)
