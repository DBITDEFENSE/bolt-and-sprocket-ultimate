extends GutTest
## UPDATE 27b (T-374): the keyboard in the Ho 229, flown with real key presses (Input.action_press / action_release,
## never a float), through the same path the keyboard takes (JetFlight._read_input with no input_override): a key turn
## is kept, the release does not overshoot, the ramps are exact at 30 / 60 / 144 Hz, W/S can be swapped, Q/E slip the
## nose without rolling the jet; and a keys-only pilot takes off, flies a circuit and lands with the auto-land on Easy.
## A world of its own (a SubViewport with own_world_3d: a 4 km flat floor), the flight stepped by hand.

const DT: float = 1.0 / 60.0
const PID: int = 1
const START: Vector3 = Vector3(12, 0, 700)
const MID: Vector3 = Vector3(12, 250, 600)
const MOVE: Array[StringName] = [&"move_left", &"move_right", &"move_forward", &"move_back", &"jet_yaw_left", &"jet_yaw_right",
	&"jet_throttle_up", &"jet_throttle_down", &"jet_autoland"]

var _vp: SubViewport
var _host: Node3D
var _p: Player
var _af: JetStandIn
var _keep: Dictionary = {}
var _keep_phase: int = 0
var _keep_pad: bool = false
var _solo: int = 0                       # _run_keys: physics frames still to step one tick only (a one-press key)


func before_each() -> void:
	seed(374)
	GLSettings.apply_bindings()   # (the jet's actions exist only once applied)
	_keep = {}
	for k: String in ["jet_assist_level", "jet_aim_pull", "jet_assist", "jet_controls", "jet_auto_gear", "jet_keys_w_climbs", "jet_ground_avoid", "jet_key_hints"]:
		_keep[k] = GLSettings.values.get(k)
	GLSettings.values["jet_aim_pull"] = false
	GLSettings.values["jet_controls"] = "mouse_aim"
	GLSettings.values["jet_keys_w_climbs"] = false
	GLSettings.values["gore"] = "off"
	_keep_phase = GameState.phase
	_keep_pad = GLSettings.using_pad
	GameState.phase = GameState.Phase.PLAYING
	GameState.input_blocked = false
	GLSettings.using_pad = false
	GameState.gravity_scale = 1.0
	_vp = SubViewport.new()
	_vp.own_world_3d = true
	_vp.size = Vector2i(8, 8)
	_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child_autofree(_vp)
	_host = Node3D.new()
	_vp.add_child(_host)
	var body: StaticBody3D = StaticBody3D.new()
	var cs: CollisionShape3D = CollisionShape3D.new()
	var bs: BoxShape3D = BoxShape3D.new()
	bs.size = Vector3(4000, 2, 4000)
	cs.shape = bs
	body.add_child(cs)
	_host.add_child(body)
	body.global_position = Vector3(0, -1, 0)
	_p = Player.new()
	_p.player_id = PID
	_host.add_child(_p)
	_af = JetStandIn.new()
	_host.add_child(_af)
	_af.global_position = START
	_af.strip = {"center": START + Vector3(0, 0, -170), "dir": Vector3(0, 0, -1), "length": 340.0, "width": 30.0}
	await get_tree().physics_frame


func after_each() -> void:
	_release_all()
	for k: String in _keep.keys():
		GLSettings.values[k] = _keep[k]
	GameState.phase = _keep_phase
	GLSettings.using_pad = _keep_pad


func _release_all() -> void:
	for a: StringName in MOVE:
		if InputMap.has_action(a):
			Input.action_release(a)


func _fly(level: String) -> JetFlight:
	GLSettings.values["jet_assist_level"] = level
	var f: JetFlight = JetFlight.spawn_local(_p, _af, null)
	f.manual = true
	f.demons_enabled = false
	return f


func _alive(f: JetFlight) -> bool:
	return is_instance_valid(f) and f.phase != JetFlight.Phase.DONE


## `seconds` of flight with the keys `keys` (a Callable(f, t) -> Array of the actions held) pressed for real, `per`
## steps a physics frame at `dt`; `watch` (Callable(f, t)) after every step.
func _run_keys(f: JetFlight, keys: Callable, seconds: float, dt: float = DT, watch: Callable = Callable(), per: int = 20) -> void:
	var n: int = int(round(seconds / dt))
	var i: int = 0
	var held: Array = []
	while i < n and _alive(f):
		await get_tree().physics_frame
		for k: int in per:
			if i >= n or not _alive(f):
				break
			var want: Array = keys.call(f, float(i) * dt)
			for a: StringName in MOVE:
				var on: bool = want.has(a)
				if on and not held.has(a):
					Input.action_press(a)
					held.append(a)
				elif not on and held.has(a):
					Input.action_release(a)
					held.erase(a)
			f.input_override = null
			f.step(dt)
			i += 1
			if watch.is_valid() and _alive(f):
				watch.call(f, float(i) * dt)
			if _solo > 0:
				_solo -= 1
				break   # (Input's "just pressed" lasts the whole physics frame after the press: one tick in it)
	_release_all()


func _airborne(f: JetFlight, pos: Vector3, fwd: Vector3, speed: float) -> void:
	f.phase = JetFlight.Phase.AIR
	f.chocked = false
	f.s.on_ground = false
	f.s.pos = pos
	f.s.basis = Basis.looking_at(fwd.normalized(), Vector3.UP)
	f.s.gear_down = false
	f.s.gear_pos = 0.0
	f.s.flap_detent = 0
	f.s.flap_pos = 0.0
	FlightModel.trim_level(f.s, speed, f.fm)
	f.s.throttle = 0.6
	var n: float = f.fm.idle_n + (1.0 - f.fm.idle_n) * 0.6
	f.s.eng_n = [n, n]
	f.aim_dir = fwd.normalized()
	if f.easy != null:
		f.easy.takeoff = false
		f.easy.started = true
		f.easy.set_speed = clampf(speed, f.easy.n("band_min", 60.0), f.easy.n("band_max", 105.0))


static func _track_deg(f: JetFlight) -> float:
	return rad_to_deg(atan2(-f.s.vel.x, -f.s.vel.z))


static func _bank_deg(f: JetFlight) -> float:
	return rad_to_deg(JetRules.bank_angle(f.s.basis))


## A key turn: `key` held for `hold_s`, then 3 s hands off. {gain (deg at the release), lvl (deg when the wings are
## level again: the roll-out's run-on is lvl - gain), end (deg 3 s on), back (the most
## it swung back toward where it started, deg), over (the bank past level the other way after the release, deg),
## bank (the most bank in the turn)}. Turning right with D: the track's heading falls.
func _key_turn(level: String, key: StringName, hold_s: float, hz: float) -> Dictionary:
	var f: JetFlight = _fly(level)
	_airborne(f, MID, Vector3.FORWARD, 90.0)
	var dt: float = 1.0 / hz
	await _run_keys(f, func(_f: JetFlight, _t: float) -> Array: return [], 1.0, dt)
	var h0: float = _track_deg(f)
	var sgn: float = -1.0 if key == &"move_right" else 1.0
	var st: Dictionary = {"gain": 0.0, "max_after": -INF, "min_after": INF, "bank": 0.0, "over": 0.0, "end": 0.0}
	await _run_keys(f, func(_f: JetFlight, t: float) -> Array: return [key] if t < hold_s else [], hold_s + 3.0, dt,
		func(fl: JetFlight, t: float) -> void:
			var g: float = sgn * wrapf(_track_deg(fl) - h0, -180.0, 180.0)
			var b: float = _bank_deg(fl)
			if t <= hold_s + dt * 0.5:
				st["gain"] = g
				st["bank"] = maxf(float(st["bank"]), absf(b))
				st["bank_sign"] = signf(b) if absf(b) > 1.0 else float(st.get("bank_sign", 0.0))
			else:
				if not st.has("lvl") and absf(b) < 4.0:
					st["lvl"] = g
				st["max_after"] = maxf(float(st["max_after"]), g)
				st["min_after"] = minf(float(st["min_after"]), g)
				var bs: float = float(st.get("bank_sign", 0.0))
				if bs != 0.0 and signf(b) == -bs:
					st["over"] = maxf(float(st["over"]), absf(b))
			st["end"] = g)
	var out: Dictionary = {"gain": st["gain"], "lvl": st.get("lvl", INF), "end": st["end"], "back": float(st["gain"]) - float(st["min_after"]), "over": st["over"],
		"bank": st["bank"], "alive": _alive(f)}
	f.queue_free()
	await get_tree().physics_frame
	return out


## W or S held `hold_s`, then hands off for 5 s: {vy (the climb rate at the release, m/s), dh (height gained at the
## release), peak (the most height above where it settles, after the release, m), settle (height change over the last
## second, m)}.
func _key_pitch(level: String, key: StringName, hold_s: float, hz: float) -> Dictionary:
	var f: JetFlight = _fly(level)
	_airborne(f, MID, Vector3.FORWARD, 90.0)
	var dt: float = 1.0 / hz
	await _run_keys(f, func(_f: JetFlight, _t: float) -> Array: return [], 1.0, dt)
	var y0: float = f.s.pos.y
	var st: Dictionary = {"vy": 0.0, "y_rel": 0.0, "ext": 0.0, "ys": []}
	var sgn: float = 1.0 if key == &"move_back" else -1.0
	await _run_keys(f, func(_f: JetFlight, t: float) -> Array: return [key] if t < hold_s else [], hold_s + 5.0, dt,
		func(fl: JetFlight, t: float) -> void:
			if t <= hold_s + dt * 0.5:
				st["vy"] = fl.s.vel.y
				st["y_rel"] = fl.s.pos.y
			else:
				st["ext"] = maxf(float(st["ext"]), sgn * (fl.s.pos.y - y0))
			(st["ys"] as Array).append(fl.s.pos.y))
	var ys: Array = st["ys"]
	var y_end: float = float(ys[ys.size() - 1])
	var y_1s: float = float(ys[maxi(0, ys.size() - 1 - int(hz))])
	var out: Dictionary = {"vy": st["vy"], "dh_rel": float(st["y_rel"]) - y0, "dh_end": y_end - y0,
		"after": sgn * (y_end - float(st["y_rel"])), "over": float(st["ext"]) - sgn * (y_end - y0), "settle": y_end - y_1s, "alive": _alive(f)}
	f.queue_free()
	await get_tree().physics_frame
	return out


# ================================================================== the measurements and the targets

func test_a_key_turn_is_kept_on_easy_and_assisted() -> void:
	for level: String in ["easy", "assisted"]:
		for hz: float in [30.0, 60.0, 144.0]:
			var r: Dictionary = await _key_turn(level, &"move_right", 2.0, hz)
			gut.p("MEASURE key_turn %s %d Hz: %s" % [level, int(hz), str(r)])
			assert_true(bool(r["alive"]), "%s %d Hz: still flying" % [level, int(hz)])
			assert_gt(float(r["gain"]), 5.0, "%s %d Hz: D for 2 s turns the jet (%.1f deg)" % [level, int(hz), float(r["gain"])])
			# (the brief's "within 10 %" is held from the moment the wings are level: the roll-out from some 70 degrees of
			# bank at 90 m/s turns the jet on a few degrees whatever the controls do; that run-on is bounded separately)
			assert_almost_eq(float(r["end"]), float(r["lvl"]), absf(float(r["gain"])) * 0.1 + 0.01, "%s %d Hz: the course the turn left is kept within 10 %% (%.1f at wings level -> %.1f 3 s after the release)" % [level, int(hz), float(r["lvl"]), float(r["end"])])
			assert_lt(float(r["lvl"]) - float(r["gain"]), 8.0, "%s %d Hz: the roll-out runs on less than 8 deg (%.1f -> %.1f)" % [level, int(hz), float(r["gain"]), float(r["lvl"])])
			assert_lt(float(r["back"]), 3.0, "%s %d Hz: it never swings back more than 3 deg (%.1f)" % [level, int(hz), float(r["back"])])
			assert_lt(float(r["over"]), 5.0, "%s %d Hz: the bank's overshoot past level under 5 deg (%.1f)" % [level, int(hz), float(r["over"])])


func test_a_key_turn_is_the_same_at_30_60_and_144_hz() -> void:
	for level: String in ["easy", "assisted"]:
		var g: Array = []
		for hz: float in [30.0, 60.0, 144.0]:
			var r: Dictionary = await _key_turn(level, &"move_left", 2.0, hz)
			g.append(float(r["end"]))
		gut.p("MEASURE key_turn_hz %s: %s" % [level, str(g)])
		assert_almost_eq(float(g[0]), float(g[1]), maxf(1.0, absf(float(g[1])) * 0.05), "%s: 30 Hz vs 60 Hz (%s)" % [level, str(g)])
		assert_almost_eq(float(g[2]), float(g[1]), maxf(1.0, absf(float(g[1])) * 0.05), "%s: 144 Hz vs 60 Hz" % level)


func test_direct_mouse_points_and_holds_direction_with_free_look_and_pad() -> void:
	var f := _fly("direct")
	_airborne(f, MID, Vector3.FORWARD, 90.0)
	f.agl = MID.y
	f._read_input(DT)
	_p.rotation.y -= 0.21
	_p.set_look_pitch(0.12)
	var inp := f._read_input(DT)
	var target := JetInstructor.dir_of(-0.21, 0.12)
	assert_true(f.instructor_on and f.showing_aim())
	assert_almost_eq(f.aim_dir, target, Vector3.ONE * 0.001)
	assert_gt(float(inp.roll), 0.01, "pointing right banks towards the ring")
	f._read_input(DT)
	assert_almost_eq(f.aim_dir, target, Vector3.ONE * 0.001, "no drift with the mouse still")
	Input.action_press(&"jet_free_look")
	_p.rotation.y += 0.37
	f._read_input(DT)
	Input.action_release(&"jet_free_look")
	assert_almost_eq(f.aim_dir, target, Vector3.ONE * 0.001)
	assert_gt(f.look.x, 0.3, "free look moves the camera only")
	GLSettings.using_pad = true
	_p.rotation.y += 0.11
	f._read_input(DT)
	assert_false(f.instructor_on or f.showing_aim(), "the pad retains manual steering and camera")
	GLSettings.using_pad = false
	_p.rotation.y += 0.07
	f._read_input(DT)
	assert_almost_eq(f.aim_dir, f.s.fwd().rotated(Vector3.UP, 0.07), Vector3.ONE * 0.001, "resume at the nose")


func test_direct_optional_mouse_stick_and_keyboard_handoff() -> void:
	var f := _fly("direct")
	_airborne(f, MID, Vector3.FORWARD, 90.0)
	f._read_input(DT)
	Input.action_press(&"move_right")
	f._read_input(DT)
	Input.action_release(&"move_right")
	assert_false(f.instructor_on, "manual keys take over")
	_p.rotation.y -= 0.2
	f._read_input(DT)
	assert_true(f.instructor_on, "the first mouse motion wins over the key release")
	GLSettings.values["jet_controls"] = "direct"
	JetAssist.apply(f, &"direct")
	_p.rotation.y -= 0.2
	var inp := f._read_input(DT)
	assert_false(f.instructor_on or f.showing_aim())
	assert_gt(float(inp.roll), 0.5, "the original mouse stick is still available")
	assert_almost_eq(f.aim_dir, f.s.fwd(), Vector3.ONE * 0.001)


func test_direct_keys_roll_and_hold_the_bank() -> void:
	for hz: float in [30.0, 60.0, 144.0]:
		var f: JetFlight = _fly("direct")
		_airborne(f, MID, Vector3.FORWARD, 90.0)
		var dt: float = 1.0 / hz
		await _run_keys(f, func(_f: JetFlight, _t: float) -> Array: return [], 0.5, dt)
		var st: Dictionary = {"rel": 0.0, "end": 0.0}
		await _run_keys(f, func(_f: JetFlight, t: float) -> Array: return [&"move_right"] if t < 0.35 else [], 2.5, dt,
			func(fl: JetFlight, t: float) -> void:
				if t <= 0.9:
					st["rel"] = _bank_deg(fl)   # (where the roll has stopped: the keys out by 0.45 s, the rate gone by 0.8)
				st["end"] = _bank_deg(fl))
		gut.p("MEASURE direct_bank %d Hz: %s" % [int(hz), str(st)])
		assert_gt(absf(float(st["rel"])), 25.0, "%d Hz: D tapped rolls it into a bank (%.1f)" % [int(hz), float(st["rel"])])
		assert_almost_eq(float(st["end"]), float(st["rel"]), 8.0, "%d Hz: let go, Direct holds its bank" % int(hz))
		f.queue_free()
		await get_tree().physics_frame


func test_easy_w_s_climb_and_dive_with_a_limit_and_level_off_without_overshoot() -> void:
	for key: StringName in [&"move_back", &"move_forward"]:
		var r: Dictionary = await _key_pitch("easy", key, 2.5, 60.0)
		gut.p("MEASURE easy_pitch %s: %s" % [key, str(r)])
		assert_true(bool(r["alive"]))
		var sgn: float = 1.0 if key == &"move_back" else -1.0
		assert_gt(sgn * float(r["vy"]), 5.0, "%s: a steady %s" % [key, "climb" if sgn > 0.0 else "dive"])
		assert_lt(absf(float(r["vy"])), 45.0, "a clear limit (%.1f m/s)" % float(r["vy"]))
		assert_lt(float(r["over"]), 3.0, "%s: letting go levels off without an overshoot back (%.1f m)" % [key, float(r["over"])])
		assert_lt(float(r["after"]), absf(float(r["vy"])) * 2.0, "%s: and levels within about two seconds of the climb (%.1f m after the release)" % [key, float(r["after"])])
		assert_lt(absf(float(r["settle"])), 3.0, "and it holds the height it levelled at (%.1f m in the last second)" % float(r["settle"]))


func test_the_ramp_is_exact_at_any_frame_rate() -> void:
	# (a key held for 1/3 s, then the other way: sampled on the grid all three rates share, every 1/6 s)
	var kc: Dictionary = GLData.table("jet_controls").get("keys", {})
	var vals: Array = []
	for hz: int in [30, 60, 144]:
		var v: float = 0.0
		var dt: float = 1.0 / float(hz)
		var at: Array = []
		for i: int in hz:
			var target: float = 1.0 if i < hz / 3 else -1.0
			v = JetControlsMod.ramp(v, target, 0.25, 0.15, dt)
			if (i + 1) % (hz / 6) == 0:
				at.append(v)
		vals.append(at)
	gut.p("MEASURE ramp (every 1/6 s): %s" % str(vals))
	for k: int in (vals[1] as Array).size():
		assert_almost_eq(float(vals[0][k]), float(vals[1][k]), 0.0001, "30 vs 60 Hz at %d/6 s" % (k + 1))
		assert_almost_eq(float(vals[2][k]), float(vals[1][k]), 0.0001, "144 vs 60 Hz at %d/6 s" % (k + 1))
	assert_almost_eq(float(vals[1][0]), 2.0 / 3.0, 0.0001, "in: a straight ramp, 0.25 s to full")
	assert_almost_eq(float(vals[1][2]), -(0.5 - 1.0 / 3.0 - 0.15) / 0.25, 0.0001, "the other way: out to nothing over 0.15 s first, then in at 1 / 0.25 a second")
	assert_true(kc.has("ramp_in_s") and kc.has("ramp_out_s"), "the ramps are in jet_controls.json")


func test_w_climbs_setting_swaps_w_and_s() -> void:
	for flip: bool in [false, true]:
		GLSettings.values["jet_keys_w_climbs"] = flip
		var r: Dictionary = await _key_pitch("assisted", &"move_forward", 1.0, 60.0)
		gut.p("MEASURE w_climbs=%s W: %s" % [flip, str(r)])
		if flip:
			assert_gt(float(r["dh_rel"]), 2.0, "W climbs with the setting on")
		else:
			assert_lt(float(r["dh_rel"]), -2.0, "W dives by default (S is the stick pulled back)")


func test_q_e_slip_the_nose_without_rolling_the_jet_over() -> void:
	for level: String in ["assisted", "direct"]:
		var f: JetFlight = _fly(level)
		_airborne(f, MID, Vector3.FORWARD, 90.0)
		await _run_keys(f, func(_f: JetFlight, _t: float) -> Array: return [], 0.5)
		var h0: float = rad_to_deg(atan2(-f.s.fwd().x, -f.s.fwd().z))
		var st: Dictionary = {"bank": 0.0, "slip": 0.0}
		await _run_keys(f, func(_f: JetFlight, t: float) -> Array: return [&"jet_yaw_right"] if t < 1.5 else [], 1.5, DT,
			func(fl: JetFlight, _t: float) -> void:
				st["bank"] = maxf(float(st["bank"]), absf(_bank_deg(fl)))
				st["slip"] = maxf(float(st["slip"]), absf(fl.s.slip)))
		var nose: float = wrapf(rad_to_deg(atan2(-f.s.fwd().x, -f.s.fwd().z)) - h0, -180.0, 180.0)
		gut.p("MEASURE yaw %s: nose %.1f deg, %s" % [level, nose, str(st)])
		assert_gt(absf(nose), 1.0, "%s: E slips the nose round (%.1f deg)" % [level, nose])
		assert_lt(float(st["bank"]), 30.0, "%s: without rolling the jet over (%.1f deg of bank)" % [level, float(st["bank"])])
		f.queue_free()
		await get_tree().physics_frame


# ================================================================== the keys-only circuit

## A keys-only pilot on Easy, a teardrop inside the map's bounds onto the strip's far end: throttle up (the take-off is
## Easy's), on the climb-out the throttle down to the slow end of the band, upwind to a seeded point past the far
## threshold, D held round until the track points at that threshold (released a seeded reaction late), L once inside
## the approach cone; the auto-land lands it. Every decision reads the jet as a pilot reads the screen; every input is a
## real key press. {landed, crashed, leg, acts (ground avoidance's take-overs)}.
func _circuit(rng: RandomNumberGenerator) -> Dictionary:
	var f: JetFlight = _fly("easy")
	var m: JetControlsMod = JetControlsMod.of(f)
	var lm: JetLandingMod = JetMods.find(f, &"JetLandingMod") as JetLandingMod
	var turn_z: float = rng.randf_range(-400.0, -250.0)
	var late: float = rng.randf_range(0.0, 0.3)
	var release_deg: float = rng.randf_range(3.0, 10.0)
	var thr: Vector3 = START + Vector3(0, 0, -340.0)      # the far end's threshold (landing heading +z)
	var st: Dictionary = {"leg": "takeoff", "slow_t": -1.0, "l_at": -1.0, "turn_done": -1.0}
	var keys: Callable = func(fl: JetFlight, t: float) -> Array:
		var hd: float = _track_deg(fl)
		match str(st["leg"]):
			"takeoff":
				if fl.phase == JetFlight.Phase.AIR and fl.agl > 40.0:
					st["leg"] = "upwind"
					st["slow_t"] = t
				return [&"jet_throttle_up"] if t < 4.0 else []
			"upwind":
				if fl.s.pos.z < turn_z:
					st["leg"] = "turn"
				return [&"jet_throttle_down"] if t - float(st["slow_t"]) < 1.6 else []
			"turn":
				var to: Vector3 = thr - fl.s.pos
				var want: float = rad_to_deg(atan2(-to.x, -to.z))
				var off: float = absf(wrapf(hd - want, -180.0, 180.0))
				if absf(wrapf(hd, -180.0, 180.0)) > 90.0 and off < release_deg and float(st["turn_done"]) < 0.0:
					st["turn_done"] = t
				if float(st["turn_done"]) >= 0.0 and t - float(st["turn_done"]) >= late:
					st["leg"] = "final"
					return []
				return [&"move_right"]
			"final":
				if lm != null and lm.engaged:
					return []
				if lm != null and bool(lm.cone_state.get("ok", false)):
					# (a press is one tick: the test steps 60 ticks a physics frame and Input reads a press as "just
					# pressed" for the whole frame after it, which would toggle the auto-land on and off; _solo steps
					# that frame one tick, as a player's frame is)
					if float(st["l_at"]) < 0.0:
						st["l_at"] = t
						_solo = 2
						return [&"jet_autoland"]
				return []
		return []
	await _run_keys(f, keys, 150.0, DT, func(fl: JetFlight, t: float) -> void:
		if OS.has_environment("T374_TRACE") and int(round(t / DT)) % 300 == 0:
			gut.p("  t %.0f leg %s pos %s hd %.0f agl %.0f v %.0f bank %.0f home %s gcas %s al %s %s jp %s" % [t, st["leg"], str(fl.s.pos.round()), _track_deg(fl), fl.agl, fl.s.vel.length(), _bank_deg(fl), fl.easy.home if fl.easy != null else false, m.gcas.acting, lm.engaged, lm.status, Input.is_action_pressed(&"jet_autoland")]), 60)
	var out: Dictionary = {"landed": f.landed, "crashed": f.crashed, "leg": st["leg"], "turn_z": turn_z, "cone": lm.cone_state.get("why", "") if lm != null else "", "acts": m.gcas.acts if m != null else -1,
		"engaged_once": float(st["l_at"]) >= 0.0}
	f.queue_free()
	await get_tree().physics_frame
	return out


## Five seeded circuits, each in a fresh world (GUT's parameters: before_each per seed); all five must land.
func test_a_keys_only_pilot_flies_a_circuit_and_lands_with_the_auto_land_on_easy(seed_n: int = use_parameters([3740, 3741, 3742, 3743, 3744])) -> void:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = seed_n
	var r: Dictionary = await _circuit(rng)
	gut.p("MEASURE circuit seed %d: %s" % [seed_n, str(r)])
	assert_true(bool(r["landed"]) and not bool(r["crashed"]), "seed %d: the circuit ends in a landing (%s)" % [seed_n, str(r)])
	assert_eq(int(r["acts"]), 0, "seed %d: ground avoidance never took the stick on a normal circuit" % seed_n)
