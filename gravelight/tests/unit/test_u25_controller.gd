extends GutTest
## UPDATE 25 section 2 (T-351): the controller at 30, 60 and 144 physics ticks a second gives the 60 Hz result
## (distance in 2 s of walking and of sprinting, the stops, the jump's height and hang, the dive's distance and
## flight), for Classic and for Heavy; Heavy's numbers are the order's; Classic is today's to the centimetre; the
## pad's stick curve and aim-assist numbers moved to data at their old values and the stronger stage is a hook, off.
##
## How: a player in bot mode (Player.drive_bot with a MoveIntent) on a flat floor in its own physics world. Each
## run sets Engine.physics_ticks_per_second and steps the shared movement code one tick per physics frame's delta
## inside a physics frame (move_and_slide takes that delta). Tolerances and why: the movement code moves the body
## along the 60 Hz tick's own trajectory at any tick (Player._tick_corr, stop_step), so a straight walk, a stop and
## a jump's rise match to rounding; what cannot match is WHEN a landing is seen: a tick of 1/30 s finds the floor up
## to 1/30 s late (the body keeps its flight speed meanwhile), so air times are compared within one 30 Hz tick and
## the dive's distance within 4 %.

const RATES: Array = [30, 60, 144]

var _vp: SubViewport
var _p: Player
var _mi: MoveIntent
var _table: Dictionary = {}     # preset -> rate -> measures (printed for the note)


func before_all() -> void:
	GLSettings.apply_bindings()


func before_each() -> void:
	GameState.gravity_scale = 1.0
	GLSettings.values["prone_enabled"] = true
	GLSettings.values["sprint_mode"] = "hold"
	_vp = SubViewport.new()
	_vp.own_world_3d = true
	add_child_autofree(_vp)
	_box(Vector3(-200, -1, -400), Vector3(200, 0, 40))
	_p = Player.new()
	_p.bot_driven = true
	_vp.add_child(_p)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_mi = MoveIntent.new()
	await get_tree().physics_frame
	await get_tree().physics_frame


func after_each() -> void:
	Engine.physics_ticks_per_second = 60
	GLFeel.reset()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	await get_tree().physics_frame


func after_all() -> void:
	for preset: String in _table.keys():
		for hz: Variant in (_table[preset] as Dictionary).keys():
			gut.p("[controller] %s @ %s Hz: %s" % [preset, str(hz), JSON.stringify(_table[preset][hz])])


func _box(a: Vector3, b: Vector3) -> StaticBody3D:
	var body: StaticBody3D = StaticBody3D.new()
	var cs: CollisionShape3D = CollisionShape3D.new()
	var bs: BoxShape3D = BoxShape3D.new()
	bs.size = (b - a).abs()
	cs.shape = bs
	body.add_child(cs)
	_vp.add_child(body)
	body.global_position = (a + b) * 0.5
	return body


## Switches the physics tick and waits until move_and_slide sees the new delta.
func _rate(hz: int) -> void:
	Engine.physics_ticks_per_second = hz
	await get_tree().physics_frame
	await get_tree().physics_frame


func _place(pos: Vector3) -> void:
	_p.global_position = pos
	_p.velocity = Vector3.ZERO
	_p.rotation.y = 0.0
	_p.crouching = false
	_p.prone = false
	_p.sliding = false
	_p.sprinting = false
	_p.set("_stamina", 4.0)
	_p.set("_dive_cd", 0.0)
	_p.set("_slide_cd", 0.0)
	_mi.clear()


## `n` ticks of `dt` inside the current physics frame (move_and_slide uses the frame's delta = dt). A press lasts one tick.
func _steps(n: int, dt: float) -> void:
	await get_tree().physics_frame
	for i: int in n:
		_p.drive_bot(dt, _mi)
		_mi.jump_pressed = false
		_mi.prone_pressed = false
		_mi.crouch_pressed = false
		_mi.sprint_pressed = false


func _settle(dt: float) -> void:
	_mi.clear()
	await _steps(int(round(0.3 / dt)), dt)


## Everything measured at one tick rate: walk / sprint distance in 2 s, walk / sprint stop (m, s), standing jump
## (apex m, air s), sprint dive (flight s, take-off to stop m, drop m).
func _measure(hz: int) -> Dictionary:
	await _rate(hz)
	var dt: float = 1.0 / float(hz)
	var out: Dictionary = {}
	for gait: String in ["walk", "sprint"]:
		_place(Vector3(0, 0.02, 0))
		await _settle(dt)
		var z0: float = _p.global_position.z
		_mi.move = Vector2(0, -1)
		_mi.sprint_held = gait == "sprint"
		_mi.sprint_pressed = gait == "sprint"
		await _steps(int(round(2.0 / dt)), dt)
		out[gait + "_2s_m"] = snappedf(absf(_p.global_position.z - z0), 0.001)
		out[gait + "_speed"] = snappedf(_p.horizontal_speed(), 0.001)
		var zs: float = _p.global_position.z
		_mi.move = Vector2.ZERO
		_mi.sprint_held = false
		var n: int = 0
		while _p.horizontal_speed() > 0.01 and n < int(2.0 / dt):
			await _steps(1, dt)
			n += 1
		out[gait + "_stop_m"] = snappedf(absf(_p.global_position.z - zs), 0.001)
		out[gait + "_stop_s"] = snappedf(float(n) * dt, 0.001)
	# time to 95 % walk speed
	_place(Vector3(0, 0.02, 0))
	await _settle(dt)
	_mi.move = Vector2(0, -1)
	var k: int = 0
	var walk_target: float = float(GLData.table("player")["walk_speed"]) * _p.weapons.move_mult()
	while _p.horizontal_speed() < walk_target * 0.95 and k < int(1.0 / dt):
		await _steps(1, dt)
		k += 1
	out["walk_95_s"] = snappedf(float(k) * dt, 0.001)
	# standing jump
	_place(Vector3(0, 0.02, 0))
	await _settle(dt)
	var y0: float = _p.global_position.y
	_mi.jump_pressed = true
	var apex: float = 0.0
	var air: int = 0
	var left: bool = false
	for i: int in int(2.0 / dt):
		await _steps(1, dt)
		apex = maxf(apex, _p.global_position.y - y0)
		if not _p.is_on_floor():
			left = true
			air += 1
		elif left:
			break
	out["jump_apex_m"] = snappedf(apex, 0.001)
	out["jump_air_s"] = snappedf(float(air) * dt, 0.001)
	# the dive out of a sprint
	_place(Vector3(0, 0.02, 0))
	await _settle(dt)
	_mi.move = Vector2(0, -1)
	_mi.sprint_held = true
	_mi.sprint_pressed = true
	await _steps(int(round(1.0 / dt)), dt)
	var zd: float = _p.global_position.z
	_mi.prone_pressed = true
	await _steps(1, dt)
	var dove: bool = _p.diving
	var flight: int = 1 if dove else 0
	while _p.diving and flight < int(3.0 / dt):
		await _steps(1, dt)
		flight += 1
	_mi.sprint_held = false
	_mi.move = Vector2.ZERO
	var g: int = 0
	while (_p.getup_k() > 0.0 or _p.horizontal_speed() > 0.01) and g < int(3.0 / dt):
		await _steps(1, dt)
		g += 1
	out["dive_started"] = dove
	out["dive_flight_s"] = snappedf(float(flight) * dt, 0.001)
	out["dive_m"] = snappedf(absf(_p.global_position.z - zd), 0.001)
	out["dive_prone_after"] = _p.prone
	return out


func _all_rates(preset: String) -> Dictionary:
	if preset != "classic":
		assert_true(GLFeel.apply_preset(preset))
	var res: Dictionary = {}
	for hz: int in RATES:
		res[hz] = await _measure(hz)
	_table[preset] = res
	return res


func _same(res: Dictionary, key: String, tol: float, rel: bool, what: String) -> void:
	var ref: float = float(res[60][key])
	for hz: int in [30, 144]:
		var v: float = float(res[hz][key])
		var lim: float = absf(ref) * tol if rel else tol
		assert_almost_eq(v, ref, lim, "%s at %d Hz: %.3f against %.3f at 60 Hz (within %.3f)" % [what, hz, v, ref, lim])


func _check_rates(res: Dictionary, preset: String) -> void:
	_same(res, "walk_2s_m", 0.005, true, preset + ": distance walked in 2 s")
	_same(res, "sprint_2s_m", 0.005, true, preset + ": distance sprinted in 2 s")
	_same(res, "walk_stop_m", 0.02, false, preset + ": walk stopping distance (m)")
	_same(res, "sprint_stop_m", 0.03, false, preset + ": sprint stopping distance (m)")
	_same(res, "jump_apex_m", 0.015, false, preset + ": jump height (m)")
	_same(res, "jump_air_s", 1.0 / 30.0 + 0.001, false, preset + ": jump hang time (s)")
	_same(res, "dive_flight_s", 1.0 / 30.0 + 0.001, false, preset + ": dive flight time (s)")
	_same(res, "dive_m", 0.04, true, preset + ": dive distance, take-off to stop")
	for hz: int in RATES:
		assert_true(bool(res[hz]["dive_started"]), "%s at %d Hz: sprint + prone dives" % [preset, hz])
		assert_true(bool(res[hz]["dive_prone_after"]), "%s at %d Hz: the dive ends prone (the Prone setting on, sprint let go)" % [preset, hz])


func test_classic_is_the_same_at_30_60_and_144_hz_and_is_todays_controller() -> void:
	var res: Dictionary = await _all_rates("classic")
	_check_rates(res, "classic")
	var r60: Dictionary = res[60]
	# today's numbers (smoke_move_feel's BEFORE: 7 ticks to 95 %, walk stop 0.35 m, sprint stop 0.70 m, apex 0.67 m)
	assert_almost_eq(float(r60["walk_speed"]), 4.5, 0.01, "Classic walk 4.5 m/s")
	assert_almost_eq(float(r60["sprint_speed"]), 6.8, 0.01, "Classic sprint 6.8 m/s")
	assert_almost_eq(float(r60["walk_95_s"]), 7.0 / 60.0, 0.001, "Classic: 95 % walk speed on the 7th tick")
	assert_almost_eq(float(r60["walk_stop_m"]), 0.35, 0.02, "Classic walk stop 0.35 m")
	assert_almost_eq(float(r60["sprint_stop_m"]), 0.70, 0.02, "Classic sprint stop 0.70 m")
	assert_almost_eq(float(r60["jump_apex_m"]), 0.67, 0.015, "Classic jump apex 0.67 m")


func test_heavy_is_the_same_at_30_60_and_144_hz_and_has_the_orders_numbers() -> void:
	var res: Dictionary = await _all_rates("heavy")
	_check_rates(res, "heavy")
	var r60: Dictionary = res[60]
	assert_almost_eq(float(r60["walk_speed"]), 4.8, 0.01, "Heavy walk 4.8 m/s")
	assert_almost_eq(float(r60["sprint_speed"]), 7.0, 0.01, "Heavy sprint 7.0 m/s")
	assert_lt(float(r60["walk_95_s"]), 0.11, "Heavy: a fast start (95 % walk speed within 0.1 s)")
	assert_lt(float(r60["walk_stop_m"]), 0.35, "Heavy: a quicker walk stop than Classic's 0.35 m")
	assert_lt(float(r60["sprint_stop_m"]), 0.70, "Heavy: a quicker sprint stop than Classic's 0.70 m")
	assert_almost_eq(float(r60["jump_apex_m"]), 0.67, 0.015, "Heavy keeps the jump (the lead's call 2)")
	var cfg: Dictionary = GLData.table("player")
	var mv: Dictionary = GLData.table("movement")
	assert_almost_eq(float(cfg["crouch_speed"]), 3.0, 0.001, "Heavy crouch 3.0")
	assert_almost_eq(float((mv["prone"] as Dictionary)["speed"]), 1.2, 0.001, "Heavy prone 1.2")
	assert_almost_eq(float(cfg["walk_speed"]) * float(mv["ads_move_mult"]), 2.88, 0.01, "Heavy ADS walk 0.6 x 4.8 = 2.9")
	assert_almost_eq(float(cfg["sprint_recharge_delay"]), 1.0, 0.001, "Heavy stamina refill delay 1 s")
	assert_almost_eq(float((mv["jump"] as Dictionary)["buffer_time"]), 0.1, 0.001, "Heavy jump buffer 0.1 s")
	assert_almost_eq(float(mv["air_accel"]), 5.0, 0.001, "Heavy keeps the air control (the lead's call 4)")


func test_a_60hz_tick_moves_exactly_as_before() -> void:
	# the correction is nothing at 60 Hz, and the stop's own curve is the old one tick for tick
	assert_eq(Player._tick_corr(Vector3(3.0, -14.0, 1.0), 1.0 / 60.0), Vector3.ZERO, "no correction at the 60 Hz tick")
	assert_ne(Player._tick_corr(Vector3(0.0, -14.0, 0.0), 1.0 / 30.0), Vector3.ZERO, "a 30 Hz tick moves along the 60 Hz curve")
	var h: Vector3 = Vector3(0, 0, -6.8)
	var old: Vector3 = h
	var rate: float = maxf(4.5, old.length()) / 0.17
	old = old.move_toward(Vector3.ZERO, rate / 60.0)
	assert_almost_eq(Player.stop_step(h, 4.5, 0.17, 1.0 / 60.0).z, old.z, 0.000001, "one 60 Hz step of the stop above walk speed")
	var two60: Vector3 = Player.stop_step(Player.stop_step(h, 4.5, 0.17, 1.0 / 60.0), 4.5, 0.17, 1.0 / 60.0)
	assert_almost_eq(Player.stop_step(h, 4.5, 0.17, 1.0 / 30.0).z, two60.z, 0.000001, "one 30 Hz step is two 60 Hz steps")
	assert_eq(Player.stop_step(Vector3(0, 0, -0.01), 4.5, 0.17, 1.0 / 60.0), Vector3.ZERO, "and comes to rest")


func test_the_pad_numbers_are_data_at_their_old_values_and_the_extra_stage_is_a_hook() -> void:
	var pad: Dictionary = (GLData.table("gunfeel") as Dictionary)["pad"]
	assert_almost_eq(float(pad["look_deadzone"]), 0.15, 0.0001)
	assert_almost_eq(float(pad["look_curve"]), 2.0, 0.0001, "the quadratic curve")
	assert_almost_eq(float(pad["look_rate"]), 2.8, 0.0001)
	assert_almost_eq(float(pad["look_ads_mult"]), 0.55, 0.0001)
	assert_almost_eq(float(pad["aim_assist_slow"]), 0.6, 0.0001, "the aim-assist slowdown stays on at x0.6 (the lead's call 9)")
	assert_false(bool(pad["aim_assist_extra"]), "the stronger stage ships off")
	assert_almost_eq(float(pad["look_sway_per_s"]), 480.0, 0.0001)
	var v: Vector2 = Vector2(0.6, 0.3)
	assert_almost_eq(Player.pad_curve(v, 2.0).x, (v * v.length()).x, 0.000001, "curve 2 = v x |v| as before")
	assert_almost_eq(Player.pad_curve(v, 1.0).x, v.x, 0.000001, "curve 1 = linear")
	assert_eq(Player.pad_curve(Vector2.ZERO, 2.0), Vector2.ZERO)
	assert_eq(_p.aim_assist_extra_mult(), 1.0, "the hook: an empty stage (1.0 = no change)")
	# the stub stays inert when switched on
	pad["aim_assist_extra"] = true
	Input.action_press(&"look_right", 1.0)
	_p.rotation.y = 0.0
	_p.call("_pad_look", 1.0 / 60.0, false)
	var on_turn: float = _p.rotation.y
	pad["aim_assist_extra"] = false
	_p.rotation.y = 0.0
	_p.call("_pad_look", 1.0 / 60.0, false)
	Input.action_release(&"look_right")
	assert_almost_eq(on_turn, _p.rotation.y, 0.0000001, "with nothing under the crosshair the switch changes nothing")


func test_the_controller_literals_are_data_at_their_old_values() -> void:
	var ct: Dictionary = (GLData.table("movement") as Dictionary)["controller"]
	assert_almost_eq(float(ct["forward_stick"]), -0.3, 0.0001)
	assert_almost_eq(float(ct["stamina_refill"]), 1.5, 0.0001)
	assert_almost_eq(float(ct["crouch_stride_mult"]), 0.8, 0.0001)
	assert_almost_eq(float(ct["capsule_rate"]), 12.0, 0.0001)
	assert_almost_eq(float(ct["floor_stick_speed"]), 0.5, 0.0001)
	assert_almost_eq(float(ct["knockback_s"]), 0.25, 0.0001)
	assert_almost_eq(float(ct["land_dip_from_mps"]), 1.5, 0.0001)
