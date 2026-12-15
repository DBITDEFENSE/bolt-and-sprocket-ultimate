extends GutTest
## UPDATE 27 (T-363): the Ho 229's assist levels (JetAssist, JetAssistMod, the Cfg switches, the settings), every Easy
## rule of the acceptance list, the aim pull, the look-at-target key, the pad layout and frame-rate independence. A
## world of its own (a SubViewport with own_world_3d: a 4 km flat floor) with the stand-in airframe; the flight is
## stepped by hand (JetFlight.manual), several steps a physics frame. The seeded random stick is test_u27_assist_random.

const DT: float = 1.0 / 60.0
const PID: int = 1
const START: Vector3 = Vector3(12, 0, 700)        # the threshold (the map's bounds are round (12, 20))
const MID: Vector3 = Vector3(12, 250, 600)        # an airborne start heading north (-z) with 13 s before the turn home

var _vp: SubViewport
var _host: Node3D
var _p: Player
var _af: JetStandIn
var _keep: Dictionary = {}
var _ended: Array = []


func before_each() -> void:
	seed(363)
	_keep = {}
	for k: String in ["jet_assist_level", "jet_aim_pull", "jet_assist", "jet_controls", "jet_auto_gear"]:
		_keep[k] = GLSettings.values.get(k)
	GLSettings.values["jet_assist_level"] = "easy"
	GLSettings.values["jet_controls"] = "mouse_aim"
	GLSettings.values["jet_aim_pull"] = true
	GLSettings.values["gore"] = "off"
	GameState.gravity_scale = 1.0
	_ended.clear()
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
	_p.bot_driven = true
	_host.add_child(_p)
	_af = JetStandIn.new()
	_host.add_child(_af)
	_af.global_position = START
	# (the strip as T-364 will grow it: the assist reads it from the airframe, never from constants; south of the
	# map's centre, so a take-off has the whole circle ahead of it)
	_af.strip = {"center": START + Vector3(0, 0, -170), "dir": Vector3(0, 0, -1), "length": 340.0, "width": 30.0}
	await get_tree().physics_frame


func after_each() -> void:
	for k: String in _keep.keys():
		GLSettings.values[k] = _keep[k]


func _fly(level: String = "easy") -> JetFlight:
	GLSettings.values["jet_assist_level"] = level
	var f: JetFlight = JetFlight.spawn_local(_p, _af, null)
	f.manual = true
	f.demons_enabled = false
	f.ended.connect(func(l: bool) -> void: _ended.append(l))
	return f


func _alive(f: JetFlight) -> bool:
	return is_instance_valid(f) and f.phase != JetFlight.Phase.DONE


## `seconds` of flight at `inp` (a Dictionary, or a Callable(f, t) -> Dictionary for an input that changes), `per`
## steps a physics frame, at `dt`. `watch` (Callable(f)) runs after every step.
func _run(f: JetFlight, inp: Variant, seconds: float, dt: float = DT, watch: Callable = Callable(), per: int = 20) -> void:
	var n: int = int(round(seconds / dt))
	var i: int = 0
	while i < n and _alive(f):
		await get_tree().physics_frame
		for k: int in per:
			if i >= n or not _alive(f):
				break
			f.input_override = (inp as Callable).call(f, float(i) * dt) if inp is Callable else inp
			f.step(dt)
			i += 1
			if watch.is_valid() and _alive(f):
				watch.call(f)


## In the air at `pos` on `fwd` at `speed`, trimmed, the gear and the flaps up, the engines settled at 60 %.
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


func _heading_deg(v: Vector3) -> float:
	return rad_to_deg(atan2(-v.x, -v.z))


func _bank_deg(f: JetFlight) -> float:
	return rad_to_deg(JetRules.bank_angle(f.s.basis))


# ================================================================== the setting and the levels

func test_the_setting_defaults_to_easy_and_an_old_file_gets_easy_once() -> void:
	var fresh: Node = (load("res://gravelight/autoload/settings.gd") as GDScript).new()
	var dv: Dictionary = fresh.get("values")
	assert_eq(str(dv["jet_assist_level"]), "easy", "Easy is the default")
	assert_eq(str(dv["jet_controls"]), "mouse_aim", "Direct defaults to aim point")
	assert_true(bool(dv["jet_aim_pull"]), "the aim help is on by default")
	fresh.free()
	var keep_path: String = GLSettings.path
	var keep_values: Dictionary = GLSettings.values.duplicate(true)
	var keep_over: Dictionary = GLSettings.overrides.duplicate(true)
	var tmp: String = "user://_t363_settings.cfg"
	GLSettings.path = tmp
	var cfg: ConfigFile = ConfigFile.new()
	cfg.set_value("settings", "jet_assist_level", "direct")
	cfg.save(tmp)
	GLSettings.load_settings()
	assert_eq(str(GLSettings.values["jet_assist_level"]), "easy", "an old file (no jet_assist_rev) gets Easy once")
	assert_eq(int(GLSettings.values["jet_assist_rev"]), 1)
	cfg.set_value("settings", "jet_assist_level", "direct")
	cfg.set_value("settings", "jet_assist_rev", 1)
	cfg.set_value("settings", "jet_controls", "direct")
	cfg.save(tmp)
	GLSettings.load_settings()
	assert_eq(str(GLSettings.values["jet_assist_level"]), "direct", "chosen after the migration: kept")
	assert_eq(str(GLSettings.values["jet_controls"]), "mouse_aim", "old Direct automatically wrote the stick")
	GLSettings.values["jet_controls"] = "direct"
	GLSettings.save_settings()
	GLSettings.values["jet_controls"] = "mouse_aim"
	GLSettings.load_settings()
	assert_eq(str(GLSettings.values["jet_controls"]), "direct", "a new explicit stick choice survives reload")
	cfg.set_value("settings", "jet_assist_level", "assisted")
	cfg.save(tmp)
	GLSettings.load_settings()
	assert_eq(str(GLSettings.values["jet_controls"]), "direct", "legacy stick opt-in on another level is unambiguous")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(tmp))
	GLSettings.path = keep_path
	GLSettings.values = keep_values
	GLSettings.overrides = keep_over


func test_the_settings_row_drives_jet_controls_and_jet_assist() -> void:
	MenuSettings.set_jet_level("direct")
	assert_eq(str(GLSettings.values["jet_assist_level"]), "direct")
	assert_eq(str(GLSettings.values["jet_controls"]), "mouse_aim")
	MenuSettings.set_jet_level("assisted")
	assert_eq(str(GLSettings.values["jet_controls"]), "mouse_aim")
	assert_true(bool(GLSettings.values["jet_assist"]))
	MenuSettings.set_jet_level("easy")
	assert_eq(str(GLSettings.values["jet_assist_level"]), "easy")
	assert_eq(str(GLSettings.values["jet_controls"]), "mouse_aim")


func test_each_level_sets_the_flight_up() -> void:
	var f: JetFlight = _fly("easy")
	assert_eq(JetAssist.of(f), &"easy")
	assert_not_null(f.easy, "Easy's state")
	assert_eq(f.control_mode, "mouse_aim")
	assert_almost_eq(f.fm.g_limit, 5.0, 0.001, "Easy: 5 G at most")
	assert_almost_eq(f.fm.start_s, 1.2, 0.001, "Easy: the quick start")
	assert_false(f.fm.hurt_overstress, "Easy: no overstress damage")
	assert_false(f.fm.hurt_overspeed, "Easy: no overspeed damage")
	assert_false(f.fm.hurt_gear, "Easy: no gear damage")
	assert_almost_eq(float(f._ic["floor_m"]), 40.0, 0.001, "Easy: the 40 m floor")
	assert_eq(int(f._ic["floor_look_s"]), 4, "... with a 4 s look-ahead")
	var base: FlightModel.Cfg = JetRules.cfg(GLData.table("jet"))
	JetAssist.apply(f, &"assisted")
	assert_null(f.easy)
	assert_eq(f.control_mode, "mouse_aim")
	assert_true(f.assist)
	assert_same(f.fm, base, "Assisted flies UPDATE 23's Cfg itself")
	assert_true(f.fm.hurt_overstress and f.fm.hurt_overspeed and f.fm.hurt_gear, "the damage switches default to today's")
	JetAssist.apply(f, &"direct")
	assert_eq(f.control_mode, "mouse_aim")
	assert_same(f.fm, base, "Direct too")
	GLSettings.values["jet_controls"] = "direct"
	JetAssist.apply(f, &"assisted")
	assert_eq(f.control_mode, "mouse_aim")
	JetAssist.cycle(f)
	assert_eq(f.control_mode, "direct", "the Direct stick option survives a level cycle")


func test_the_cockpit_key_cycles_the_level_in_flight() -> void:
	var f: JetFlight = _fly("easy")
	_airborne(f, Vector3(0, 200, 0), Vector3.FORWARD, 80.0)
	await _run(f, {"assist_cycle": true}, DT)
	assert_eq(JetAssist.of(f), &"assisted", "K: Easy -> Assisted")
	await _run(f, {}, 0.5)
	assert_eq(JetAssist.of(f), &"assisted", "held over ticks without the key: no more changes")
	await _run(f, {"assist_cycle": true}, DT)
	assert_eq(JetAssist.of(f), &"direct")
	await _run(f, {"assist_cycle": true}, DT)
	assert_eq(JetAssist.of(f), &"easy", "round the ring")
	assert_not_null(f.easy)
	assert_false(f.easy.takeoff, "back on Easy in the air: no take-off climb")


# ================================================================== Easy: the ground

func test_easy_engine_start_idle_in_about_1_2_s_full_in_about_2_5_s() -> void:
	var f: JetFlight = _fly("easy")
	var t_idle: Array = [-1.0]
	var t_full: Array = [-1.0]
	var t: Array = [0.0]
	await _run(f, {"throttle": 1.0}, 4.0, DT, func(fl: JetFlight) -> void:
		t[0] += DT
		if t_idle[0] < 0.0 and fl.s.spool(0) >= fl.fm.idle_n * 0.98:
			t_idle[0] = t[0]
		if t_full[0] < 0.0 and fl.s.spool(0) >= 0.97:
			t_full[0] = t[0])
	assert_between(float(t_idle[0]), 0.9, 1.5, "idle in about 1.2 s (%.2f)" % t_idle[0])
	assert_between(float(t_full[0]), 2.0, 3.2, "full in about 2.5 s (%.2f)" % t_full[0])


func test_easy_takes_off_on_throttle_up_held_and_cleans_up() -> void:
	var f: JetFlight = _fly("easy")
	var start: Vector3 = f.s.pos
	var lift: Array = [Vector3.INF]
	await _run(f, {"throttle": 1.0}, 17.0, DT, func(fl: JetFlight) -> void:
		if lift[0] == Vector3.INF and fl.phase == JetFlight.Phase.AIR:
			lift[0] = fl.s.pos)
	assert_true(_alive(f) and f.phase == JetFlight.Phase.AIR, "in the air")
	var roll: float = ((lift[0] as Vector3) - start).length() if (lift[0] as Vector3).is_finite() else INF
	assert_lt(roll, float(_af.strip["length"]), "lift-off inside the strip (%.0f m of %.0f)" % [roll, float(_af.strip["length"])])
	assert_gt(f.agl, 50.0, "climbed away (%.0f m)" % f.agl)
	assert_false(f.s.gear_down, "the gear came up by itself")
	assert_eq(f.s.flap_detent, 0, "the flaps came up by itself")
	assert_lt(rad_to_deg(JetAssist.flat(f.s.fwd()).angle_to(Vector3.FORWARD)), 8.0, "on along the runway (heading %.0f)" % _heading_deg(f.s.fwd()))


func test_easy_takes_off_by_itself_after_waiting_and_throttle_down_holds_it() -> void:
	var f: JetFlight = _fly("easy")
	await _run(f, {"throttle": -1.0}, 6.0)
	assert_eq(f.phase, JetFlight.Phase.ROLL, "throttle down held: on its brakes")
	assert_lt(f.s.speed, 1.0)
	await _run(f, {}, 25.0)
	assert_true(_alive(f) and f.phase == JetFlight.Phase.AIR, "hands off: it goes after takeoff_wait_s and climbs away")
	assert_gt(f.agl, 40.0)


# ================================================================== Easy: in the air

func test_easy_hands_off_levels_the_wings_and_holds_the_height() -> void:
	var f: JetFlight = _fly("easy")
	_airborne(f, MID - Vector3(250, 0, 0), Vector3.FORWARD, 80.0)
	f.s.basis = f.s.basis.rotated(f.s.fwd(), deg_to_rad(40.0))
	f.aim_dir = (Vector3.FORWARD + Vector3.RIGHT * 0.5).normalized()
	f.easy.still_t = 0.0
	var h0: float = f.s.pos.y
	await _run(f, {}, 10.0)
	assert_true(_alive(f))
	assert_false(f.easy.home, "(still well inside the bounds)")
	assert_lt(absf(_bank_deg(f)), 5.0, "wings level (%.1f deg)" % _bank_deg(f))
	assert_lt(absf(f.s.pos.y - h0), 20.0, "height held (%.0f -> %.0f m)" % [h0, f.s.pos.y])
	assert_lt(absf(f.s.vel.y), 3.0, "not climbing or sinking (%.1f m/s)" % f.s.vel.y)


func test_easy_points_where_the_mouse_points() -> void:
	var f: JetFlight = _fly("easy")
	_airborne(f, Vector3(-600, 250, 300), Vector3.FORWARD, 80.0)
	# the mouse: 90 degrees right over half a second, then still
	var steps: int = 30
	await _run(f, func(_fl: JetFlight, t: float) -> Dictionary:
		return {"point": Vector2(-deg_to_rad(90.0) / steps, 0.0)} if t < steps * DT - 0.0001 else {}, 11.0)
	assert_true(_alive(f))
	var off: float = absf(wrapf(_heading_deg(f.s.fwd()) - (-90.0), -180.0, 180.0))
	assert_lt(off, 8.0, "the nose came round where it was pointed (heading %.0f)" % _heading_deg(f.s.fwd()))
	assert_lt(absf(_bank_deg(f)), 6.0, "and rolled out")


func test_easy_points_with_one_pad_stick() -> void:
	var f: JetFlight = _fly("easy")
	_airborne(f, Vector3(-500, 250, 300), Vector3.FORWARD, 80.0)
	await _run(f, {"stick": Vector2(1.0, 0.0)}, 3.0)
	assert_true(_alive(f))
	var turned: float = wrapf(_heading_deg(f.s.fwd()), -180.0, 180.0)
	assert_lt(turned, -45.0, "stick right: a right turn (heading %.0f)" % turned)
	var y0: float = f.s.pos.y
	await _run(f, {"stick": Vector2(0.0, 1.0)}, 4.0)
	assert_gt(f.s.pos.y, y0 + 30.0, "stick back: it climbs (%.0f -> %.0f)" % [y0, f.s.pos.y])
	await _run(f, {}, 6.0)
	assert_lt(absf(f.s.vel.y), 4.0, "centred: the height is held again (%.1f m/s)" % f.s.vel.y)


func test_easy_cannot_stall_or_spin_and_keeps_inside_5_g() -> void:
	var f: JetFlight = _fly("easy")
	_airborne(f, Vector3(0, 300, 0), Vector3.FORWARD, 62.0)
	var worst: Array = [0.0, 0.0]
	var watch: Callable = func(fl: JetFlight) -> void:
		worst[0] = maxf(float(worst[0]), fl.s.stall)
		worst[1] = maxf(float(worst[1]), absf(fl.s.r))
	await _run(f, {"aim": Vector3.UP, "throttle": -1.0}, 12.0, DT, watch)          # straight up, throttle back
	await _run(f, {"stick": Vector2(0.0, 1.0), "throttle": -1.0}, 8.0, DT, watch)  # full back stick, slow
	_airborne(f, Vector3(0, 450, 0), Vector3.FORWARD, 100.0)
	await _run(f, {"aim": (Vector3.FORWARD + Vector3.DOWN * 0.4).normalized().rotated(Vector3.UP, PI)}, 8.0, DT, watch)   # a hard reversal
	assert_true(_alive(f), "still flying")
	assert_lt(float(worst[0]), 0.2, "never stalled (%.2f at worst)" % worst[0])
	assert_lt(float(worst[1]), 1.2, "never spun (yaw rate %.2f rad/s at most)" % worst[1])
	assert_lt(f.max_g_seen, 5.3, "5 G at most (%.1f)" % f.max_g_seen)
	assert_lt(f.max_aoa_seen, f.fm.alpha_crit, "under the critical angle (%.1f of %.1f)" % [f.max_aoa_seen, f.fm.alpha_crit])


func test_easy_floor_40_m_with_a_look_ahead() -> void:
	var f: JetFlight = _fly("easy")
	_airborne(f, Vector3(300, 160, 300), Vector3.LEFT, 95.0)
	var low: Array = [INF]
	await _run(f, {"aim": (Vector3.LEFT + Vector3.DOWN).normalized()}, 12.0, DT, func(fl: JetFlight) -> void:
		low[0] = minf(float(low[0]), fl.agl))
	assert_true(_alive(f), "pointed at the ground: no crash")
	assert_gt(float(low[0]), 25.0, "the floor held it off the ground (%.0f m at the lowest)" % low[0])
	# off while the auto-land flies (T-364's inp["autoland"])
	var o: Dictionary = {"agl": 20.0, "floor": true}
	f.easy.autoland = true
	JetAssist.easy_floor(f, o)
	assert_false(bool(o["floor"]), "the auto-land flying: no floor")
	f.easy.autoland = false
	await _run(f, {"autoland": true}, DT)
	assert_true(f.easy.autoland, "inp[\"autoland\"] reaches the assist")
	assert_true(JetAssist.autoland(f))


func test_easy_turns_home_from_the_warn_line() -> void:
	var f: JetFlight = _fly("easy")
	var bc: Dictionary = GLData.table("jet")["bounds"]
	var c: Vector2 = Vector2(float(bc["center"][0]), float(bc["center"][1]))
	var out: Vector3 = Vector3(1, 0, 0)
	_airborne(f, Vector3(c.x + float(bc["warn_m"]) - 150.0, 200, c.y), out, 100.0)
	var far: Array = [0.0]
	var homed: Array = [false]
	var bank: Array = [0.0]
	var crossed: Array = [false]
	var back: Array = [false]
	await _run(f, {}, 30.0, DT, func(fl: JetFlight) -> void:
		var r0: float = Vector2(fl.s.pos.x - c.x, fl.s.pos.z - c.y).length()
		far[0] = maxf(float(far[0]), r0)
		crossed[0] = bool(crossed[0]) or r0 > float(bc["warn_m"])
		if fl.easy.home and not bool(crossed[0]):
			bank[0] = maxf(float(bank[0]), absf(_bank_deg(fl)))   # (the gentle turn, before UPDATE 23's hard one)
		back[0] = bool(back[0]) or (bool(crossed[0]) and r0 < float(bc["warn_m"]) - 200.0)
		homed[0] = bool(homed[0]) or fl.easy.home)
	assert_true(_alive(f))
	assert_true(bool(homed[0]), "it turned home (and the HUD says so)")
	# (flying straight out at the top of the band: the gentle turn starts before the warn line; past turn_m UPDATE 23's
	# hard turn takes over, so the furthest is under turn_m plus that turn's radius at band_max and the instructor's G)
	var vmax: float = f.easy.n("band_max", 105.0)
	var gm: float = float(f._ic["g_max"])
	var hard_r: float = vmax * vmax / (f.fm.g * sqrt(gm * gm - 1.0))
	assert_lt(float(far[0]), float(bc["turn_m"]) + hard_r, "never further than the hard turn's radius past turn_m (%.0f m at most, warn %.0f, turn %.0f + %.0f)" % [far[0], float(bc["warn_m"]), float(bc["turn_m"]), hard_r])
	assert_lt(float(bank[0]), 70.0, "a gentle turn before the warn line, under 3 G (%.0f deg of bank at most)" % bank[0])
	gut.p("turn home: furthest %.0f m, bank %.0f deg at most before the warn line" % [far[0], bank[0]])
	assert_true(bool(back[0]), "and back well inside")


func test_easy_throttle_band() -> void:
	var f: JetFlight = _fly("easy")
	_airborne(f, MID, Vector3.FORWARD, 80.0)
	assert_almost_eq(f.easy.set_speed, 80.0, 0.01)
	await _run(f, {}, 20.0)
	assert_almost_eq(f.s.speed, 80.0, 6.0, "the set speed held (%.1f m/s)" % f.s.speed)
	await _run(f, {"throttle": 1.0}, 5.0)
	assert_almost_eq(f.easy.set_speed, 105.0, 0.01, "throttle up: the top of the band")
	await _run(f, {}, 25.0)
	assert_almost_eq(f.s.speed, 105.0, 7.0, "... held (%.1f m/s)" % f.s.speed)
	await _run(f, {"throttle": -1.0}, 5.0)
	assert_almost_eq(f.easy.set_speed, 60.0, 0.01, "throttle down: the bottom")
	await _run(f, {}, 25.0)
	assert_almost_eq(f.s.speed, 60.0, 6.0, "... held (%.1f m/s)" % f.s.speed)
	# (the band's speeds clear the stall: clean stall well under band_min)
	assert_lt(FlightModel.stall_speed(1.0, f.fm) * 1.3, 60.0)


func test_easy_gear_and_flaps_come_down_lined_up_and_go_up_after() -> void:
	var f: JetFlight = _fly("easy")
	var strip: Dictionary = _af.strip
	var land: Vector3 = Vector3.BACK          # (landing toward +z: from the far end)
	var thr: Vector3 = (strip["center"] as Vector3) - land * float(strip["length"]) * 0.5
	_airborne(f, thr - land * 700.0 + Vector3.UP * 60.0, land, 75.0)   # (from the north, toward the far end)
	await _run(f, {"aim": (land + Vector3.DOWN * 0.06).normalized()}, 4.0)
	assert_true(f.easy.approach, "lined up low: the approach")
	assert_true(f.s.gear_down, "the gear came down by itself")
	assert_eq(f.s.flap_detent, 2, "the landing flap")
	# off the approach: pointing up and away
	await _run(f, {"aim": (land + Vector3.UP * 0.4).rotated(Vector3.UP, 1.0).normalized()}, 6.0)
	assert_false(f.easy.approach, "climbing away: off the approach")
	assert_false(f.s.gear_down, "the gear went up")
	assert_eq(f.s.flap_detent, 0, "the flaps went up")



func test_easy_no_approach_while_the_pilot_is_shooting() -> void:
	var f: JetFlight = _fly("easy")
	var strip: Dictionary = _af.strip
	var land: Vector3 = Vector3.BACK
	var thr: Vector3 = (strip["center"] as Vector3) - land * float(strip["length"]) * 0.5
	_airborne(f, thr - land * 900.0 + Vector3.UP * 70.0, land, 100.0)
	var aim: Vector3 = (land + Vector3.DOWN * 0.02).normalized()
	# lined up low, the trigger held (a rocket or a demon over the field): no gear, no flaps, no approach
	await _run(f, {"aim": aim, "fire": true}, 2.0)
	assert_false(f.easy.approach, "shooting: not the approach")
	assert_false(f.s.gear_down, "... the gear stays up")
	assert_eq(f.s.flap_detent, 0, "... the flaps stay up")
	# the trigger let go: still held off for the hold time, then the approach as before
	await _run(f, {"aim": aim}, 1.0)
	assert_false(f.easy.approach, "just after the last shot: still off")
	_airborne(f, thr - land * 700.0 + Vector3.UP * 60.0, land, 75.0)
	await _run(f, {"aim": (land + Vector3.DOWN * 0.06).normalized()}, 7.0)
	assert_true(f.easy.approach, "the hold ran out: the approach")
	assert_true(f.s.gear_down, "... and the gear came down")

func test_easy_no_overstress_overspeed_or_gear_damage() -> void:
	var f: JetFlight = _fly("easy")
	_airborne(f, Vector3(0, 500, 0), Vector3.FORWARD, f.fm.vne + 10.0)
	f.s.gear_down = true
	f.s.gear_pos = 1.0
	var hp0: float = f.health
	await _run(f, {"aim": Vector3.UP}, 3.0)
	assert_eq(f.health, hp0, "no damage from G, speed or the gear on Easy")
	assert_false(f.s.gear_broken, "the gear is whole")


func test_easy_fuel_lasts_1_6_times_as_long() -> void:
	var t: Dictionary = GLData.table("jet")
	var base: FlightModel.Cfg = JetAssist.cfg_for(&"assisted", t)
	var easy: FlightModel.Cfg = JetAssist.cfg_for(&"easy", t)
	var fb: Dictionary = t["fuel"]
	var ov: Dictionary = JetAssist.table()["model"]
	assert_almost_eq(float(fb["burn_idle"]) / float(JetAssist.at(&"easy", ov["fuel.burn_idle"])), 1.6, 0.01, "idle burn")
	assert_almost_eq(float(fb["burn_full"]) / float(JetAssist.at(&"easy", ov["fuel.burn_full"])), 1.6, 0.01, "full burn")
	assert_ne(base, easy)
	# flown: the same minute at the same lever burns 1/1.6 on Easy
	var burns: Array = []
	for lv: String in ["assisted", "easy"]:
		var f: JetFlight = _fly(lv)
		_airborne(f, MID + Vector3.UP * 50.0, Vector3.FORWARD, 80.0)
		var f0: float = f.s.fuel
		await _run(f, {"aim": Vector3.FORWARD, "throttle_set": 0.6} if lv == "assisted" else {"aim": Vector3.FORWARD}, 12.0)
		burns.append(f0 - f.s.fuel)
		f.queue_free()
		await get_tree().physics_frame
	assert_gt(float(burns[0]) / maxf(0.001, float(burns[1])), 1.35, "flown: Easy burns far less (%.2f vs %.2f)" % [burns[0], burns[1]])


# ================================================================== the aim help

func _dummy(at: Vector3) -> Node3D:
	var d: Node3D = (load("res://gravelight/tests/fixtures/jet_target_dummy.gd") as GDScript).new()
	_host.add_child(d)
	d.global_position = at
	autofree(d)
	return d


func test_the_aim_pull_by_level_capped_and_switchable() -> void:
	var rates: Dictionary = {}
	for lv: String in ["easy", "assisted", "direct"]:
		var f: JetFlight = _fly(lv)
		_airborne(f, Vector3(0, 300, 0), Vector3.FORWARD, 80.0)
		var gun: Vector3 = f.xf_now() * JetGunnery.gun_centre(f._cc)
		var gdir: Vector3 = (f.gun_point() - gun).normalized()
		var d: Node3D = _dummy(gun + gdir.rotated(Vector3.UP, deg_to_rad(3.0)) * 400.0)
		var a0: Vector3 = f.aim_dir
		var got: Object = JetAssist.aim_pull(f, DT)
		rates[lv] = rad_to_deg(a0.angle_to(f.aim_dir)) / DT
		if lv == "direct":
			assert_null(got, "Direct: no pull")
		else:
			assert_eq(got, d, "%s: pulled toward the target" % lv)
		d.queue_free()
		f.queue_free()
		await get_tree().physics_frame
	assert_gt(float(rates["easy"]), float(rates["assisted"]), "Easy pulls harder than Assisted (%.2f vs %.2f deg/s)" % [rates["easy"], rates["assisted"]])
	assert_lt(float(rates["easy"]), 6.01, "never more than 6 deg/s")
	assert_eq(float(rates["direct"]), 0.0)
	# outside the window: nothing; the setting off: nothing
	var f2: JetFlight = _fly("easy")
	_airborne(f2, Vector3(0, 300, 0), Vector3.FORWARD, 80.0)
	var gun2: Vector3 = f2.xf_now() * JetGunnery.gun_centre(f2._cc)
	var gdir2: Vector3 = (f2.gun_point() - gun2).normalized()
	var wide: Node3D = _dummy(gun2 + gdir2.rotated(Vector3.UP, deg_to_rad(9.0)) * 400.0)
	assert_null(JetAssist.aim_pull(f2, DT), "9 degrees off: no pull")
	wide.global_position = gun2 + gdir2.rotated(Vector3.UP, deg_to_rad(2.0)) * 400.0
	GLSettings.values["jet_aim_pull"] = false
	var a1: Vector3 = f2.aim_dir
	assert_null(JetAssist.aim_pull(f2, DT), "the settings row off: no pull")
	assert_eq(f2.aim_dir, a1)


func test_pull_step_is_capped_and_frame_rate_independent() -> void:
	var gun: Vector3 = Vector3.FORWARD
	var lead: Vector3 = Vector3.FORWARD.rotated(Vector3.UP, deg_to_rad(3.0))
	var ends: Array = []
	for hz: float in [30.0, 60.0, 144.0]:
		var aim: Vector3 = Vector3.FORWARD
		var g: Vector3 = gun
		for i: int in int(hz * 0.5):
			var na: Vector3 = JetAssist.pull_step(aim, g, lead, 0.35 * 4.0, deg_to_rad(6.0), 1.0 / hz)
			g = g.rotated(Vector3.UP, aim.signed_angle_to(na, Vector3.UP))   # (the gun line follows the aim)
			aim = na
		ends.append(rad_to_deg(Vector3.FORWARD.angle_to(aim)))
	assert_almost_eq(float(ends[0]), float(ends[2]), 0.05, "the same half second at 30 and 144 Hz (%.3f / %.3f / %.3f)" % ends)
	var big: Vector3 = JetAssist.pull_step(Vector3.FORWARD, Vector3.FORWARD, Vector3.RIGHT, 100.0, deg_to_rad(6.0), 0.1)
	assert_almost_eq(rad_to_deg(Vector3.FORWARD.angle_to(big)), 0.6, 0.01, "capped at 6 deg/s")


func test_look_at_target_turns_the_view_not_the_aim() -> void:
	var f: JetFlight = _fly("easy")
	_airborne(f, Vector3(0, 300, 0), Vector3.FORWARD, 80.0)
	var near: Node3D = _dummy(Vector3(300, 300, -100))
	var _far: Node3D = _dummy(Vector3(-900, 300, 0))
	assert_eq(JetAssist.look_target(f), near, "no weapons mod selection: the nearest hostile")
	var mod: JetAssistMod = JetMods.find(f, &"JetAssistMod") as JetAssistMod
	assert_not_null(mod, "the assist's mod is in the flight")
	await _run(f, {"look_target": true}, 0.5)
	assert_eq(mod.look_node, near, "held: the view turns to it")
	assert_lt(f.aim_dir.angle_to(Vector3.FORWARD), deg_to_rad(10.0), "the aim did not move to it")
	await _run(f, {}, DT)
	assert_null(mod.look_node, "let go: back to the aim")


# ================================================================== the HUD and the pad

func test_the_assist_hud_owns_the_reticles_on_easy_and_assisted() -> void:
	var f: JetFlight = _fly("easy")
	assert_true(JetAssistHud.owns_reticles(f))
	JetAssist.apply(f, &"assisted")
	assert_true(JetAssistHud.owns_reticles(f))
	JetAssist.apply(f, &"direct")
	assert_false(JetAssistHud.owns_reticles(f), "Direct: UPDATE 23's HUD as it was")


func test_the_pad_layout_covers_the_jet_and_leaves_the_guarded_buttons() -> void:
	var t: Dictionary = GLData.table("input_defaults")
	var acts: Dictionary = t.get("actions", t)
	var pads: Dictionary = {}
	for name: Variant in acts.keys():
		var a: Variant = acts[name]
		if str(name).begins_with("jet_") and a is Dictionary:
			var pad: Variant = (a as Dictionary).get("pad", (a as Dictionary).get("pad_axis", null))
			if pad != null:
				pads[str(name)] = str(pad)
	for need: String in ["jet_fire", "jet_bomb", "jet_missile", "jet_airbrake", "jet_gear", "jet_flaps", "jet_target_next", "jet_target_nearest", "jet_look_target", "jet_autoland"]:
		if acts.has(need):
			assert_true(pads.has(need), "%s has a pad button" % need)
	for n: String in pads.keys():
		assert_false(pads[n].contains("DPAD_UP") or pads[n].contains("DPAD_LEFT"), "%s stays off D-pad up / left (%s)" % [n, pads[n]])


# ================================================================== frame-rate independence

func test_easy_flies_the_same_at_30_60_and_144_hz() -> void:
	var ends: Array = []
	for hz: float in [30.0, 60.0, 144.0]:
		var f: JetFlight = _fly("easy")
		_airborne(f, Vector3(-500, 250, 400), Vector3.FORWARD, 80.0)
		var dt: float = 1.0 / hz
		await _run(f, func(_fl: JetFlight, t: float) -> Dictionary:
			if t < 1.0:
				return {"stick": Vector2(0.8, 0.4), "throttle": 0.5}
			return {}, 10.0, dt)
		ends.append([_heading_deg(f.s.fwd()), f.s.pos.y, f.easy.set_speed, f.s.speed])
		f.queue_free()
		await get_tree().physics_frame
	for i: int in [0, 2]:
		assert_almost_eq(float(ends[i][0]), float(ends[1][0]), 6.0, "heading at %s vs 60 Hz (%s)" % [["30", "", "144"][i], str(ends)])
		assert_almost_eq(float(ends[i][1]), float(ends[1][1]), 10.0, "height")
		assert_almost_eq(float(ends[i][2]), float(ends[1][2]), 1.0, "the set speed")
		assert_almost_eq(float(ends[i][3]), float(ends[1][3]), 3.0, "the speed")


func test_the_pure_steps_are_frame_rate_independent_and_the_home_turn_is_gentle() -> void:
	var ec: Dictionary = JetAssist.table()["easy"]
	var bc: Dictionary = GLData.table("jet")["bounds"]
	var bands: Array = []
	for hz: float in [30.0, 60.0, 144.0]:
		var sp: float = 80.0
		for i: int in int(hz):
			sp = JetAssist.band_step(sp, 0.5, ec, 1.0 / hz)
		bands.append(sp)
	assert_almost_eq(float(bands[0]), float(bands[2]), 0.01, "the band (%s)" % str(bands))
	assert_almost_eq(float(bands[1]), 87.5, 0.01, "half throttle for a second: +7.5 m/s")
	# the home turn is stateless (no rate x delta to get wrong): from the track toward home, at most home_lead_deg
	var c: Vector3 = Vector3(float(bc["center"][0]), 200.0, float(bc["center"][1]))
	var lead: float = float(ec["home_lead_deg"])
	var inside: Vector3 = c + Vector3(100, 0, 0)
	assert_eq(JetAssist.home_turn(Vector3.RIGHT, inside, Vector3.RIGHT * 80.0, bc, ec), Vector3.RIGHT, "well inside: the aim is the pilot's")
	var near: Vector3 = c + Vector3(float(bc["warn_m"]) - 200.0, 0, 0)
	var t1: Vector3 = JetAssist.home_turn(Vector3.RIGHT, near, Vector3.RIGHT * 80.0, bc, ec)
	assert_almost_eq(rad_to_deg(Vector3.RIGHT.angle_to(t1)), lead, 0.5, "4 s from the warn line heading out: it starts turning, home_lead_deg off the track")
	var past: Vector3 = c + Vector3(float(bc["turn_m"]) - 1.0, 0, 0)
	var t2: Vector3 = JetAssist.home_turn(Vector3.RIGHT, past, Vector3.RIGHT * 80.0, bc, ec)
	assert_almost_eq(rad_to_deg(Vector3.RIGHT.angle_to(t2)), lead * float(ec["home_max_k"]), 1.0, "at turn_m: home_max_k times that")
	var homeward: Vector3 = JetAssist.home_turn(Vector3.LEFT, near, Vector3.LEFT * 80.0, bc, ec)
	assert_eq(homeward, Vector3.LEFT, "already heading home: left alone")
