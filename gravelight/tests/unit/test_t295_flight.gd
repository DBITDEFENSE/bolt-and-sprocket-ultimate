extends GutTest
## T-295: flying the Ho 229 (JetFlight, JetRules, Parachute, JetBomb) and the Nachtmahr's dogfight, in a world of its
## own (a SubViewport with own_world_3d: a 4 km flat floor), with the stand-in airframe (JetStandIn). The flight is
## stepped by hand (JetFlight.manual) inside physics frames, several steps a frame.
## UPDATE 23 (T-331): the flying is FlightModel now (test_u23_flight_model, test_u23_instructor); these tests keep what
## T-295 pinned of the game round the flight (the seat, the weapons, the demons, fuel, landing, crash, bail, the review's
## fixes), updated to the new model: placements are trimmed, the take-off rotates by lift, a landing needs the gear.

const DT: float = 1.0 / 60.0
const PID: int = 1

var _vp: SubViewport
var _host: Node3D
var _p: Player
var _af: JetStandIn
var _spawn: ZombieSpawn
var _round_before: int
var _phase_before: GameState.Phase


var _level_before: Variant


func before_each() -> void:
	seed(7)
	_level_before = GLSettings.values.get("jet_assist_level")
	GLSettings.values["jet_assist_level"] = "assisted"   # (UPDATE 27, T-363: these pin UPDATE 23's flight, which is the Assisted level)
	GLSettings.values["gore"] = "off"
	GameState.gravity_scale = 1.0
	_phase_before = GameState.phase
	GameState.phase = GameState.Phase.PLAYING   # (a hit on the pilot counts only in play)
	GameState.player_ids = [PID]
	var ids: Array[int] = [PID]
	Economy.reset(ids)
	_round_before = RoundManager.current_round
	RoundManager.current_round = 5
	_vp = SubViewport.new()
	_vp.own_world_3d = true
	_vp.size = Vector2i(8, 8)
	_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child_autofree(_vp)
	_host = Node3D.new()
	_vp.add_child(_host)
	_box(Vector3(-2000, -2, -2000), Vector3(2000, 0, 2000))
	_p = Player.new()
	_p.player_id = PID
	_p.bot_driven = true   # (the jet is spawned directly; bot mode keeps the body's own tick out of the way)
	_host.add_child(_p)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_af = JetStandIn.new()
	_host.add_child(_af)
	_af.global_position = Vector3(0, 0, 0)
	_af.strip = {"center": Vector3(0, 0, -100), "dir": Vector3(0, 0, -1), "length": 600.0, "width": 40.0}
	_spawn = ZombieSpawn.new()
	_spawn.kind = &"ground"
	_host.add_child(_spawn)
	await get_tree().physics_frame


func after_each() -> void:
	GLSettings.values["jet_assist_level"] = _level_before
	RoundManager.current_round = _round_before
	GameState.phase = _phase_before
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _box(a: Vector3, b: Vector3) -> void:
	var body: StaticBody3D = StaticBody3D.new()
	var cs: CollisionShape3D = CollisionShape3D.new()
	var bs: BoxShape3D = BoxShape3D.new()
	bs.size = (b - a).abs()
	cs.shape = bs
	body.add_child(cs)
	_host.add_child(body)
	body.global_position = (a + b) * 0.5


func _fly() -> JetFlight:
	var f: JetFlight = JetFlight.spawn_local(_p, _af, null)
	f.manual = true
	f.demons_enabled = false
	return f


## `seconds` of flight at `inp`, `per` steps a physics frame.
func _run(f: JetFlight, inp: Dictionary, seconds: float, per: int = 10) -> void:
	f.input_override = inp
	var n: int = int(seconds / DT)
	var i: int = 0
	while i < n and is_instance_valid(f) and f.phase != JetFlight.Phase.DONE:
		await get_tree().physics_frame
		for k: int in per:
			if i >= n or not is_instance_valid(f) or f.phase == JetFlight.Phase.DONE:
				break
			f.step(DT)
			i += 1


## Puts a flight in the air at `pos`, flying along `fwd` at `speed`, the gear up, the engines settled at 70 %.
## `trim`: the nose is raised to the angle of attack that carries it (false: the nose exactly along `fwd`, for gunnery).
func _airborne(f: JetFlight, pos: Vector3, fwd: Vector3, speed: float, trim: bool = true) -> void:
	f.phase = JetFlight.Phase.AIR
	f.chocked = false
	f.s.on_ground = false
	f.s.pos = pos
	f.s.basis = Basis.looking_at(fwd.normalized(), Vector3.UP)
	f.s.gear_down = false
	f.s.gear_pos = 0.0
	f.s.flap_detent = 0
	f.s.flap_pos = 0.0
	if trim:
		FlightModel.trim_level(f.s, speed, f.fm)
	else:
		f.s.speed = speed
		f.s.p = 0.0
		f.s.q = 0.0
		f.s.r = 0.0
	f.s.throttle = 0.7
	var n: float = f.fm.idle_n + (1.0 - f.fm.idle_n) * 0.7
	f.s.eng_n = [n, n]
	f.aim_dir = fwd.normalized()
	f.global_transform = Transform3D(f.s.basis, f.s.pos)


func _zombie(at: Vector3, hp: float = 400.0) -> Zombie:
	var z: Zombie = Zombie.new()
	_host.add_child(z)
	z.activate({"enemy_id": "ganger", "tier": "walk", "health": hp, "variant": "villager"}, _spawn, null)
	z.global_position = at
	z._enter(Zombie.State.CHASE)
	# standing targets: this world has no navmesh, and a chasing zombie's path query before the map's first sync is an
	# engine error (in the full suite it fails the test)
	z.set_physics_process(false)
	return z


func test_data_and_controls() -> void:
	var t: Dictionary = GLData.table("jet")
	for k: String in ["flight", "aero", "engine", "handling", "gear", "flaps", "airbrake", "ground", "instructor", "fuel", "cannon", "bombs", "health", "bounds", "landing", "demons", "runway"]:
		assert_true(t.has(k), k)
	GLSettings.apply_bindings()
	for a: String in ["jet_engine", "jet_free_look"]:   # (T-332: keyboard only: a pad's right stick always looks round)
		assert_true(InputMap.has_action(StringName(a)), "%s in the input map" % a)
		assert_true(MenuSettings.ACTION_NAMES.has(a), "%s has a row in Settings > Controls" % a)
	for a: String in ["jet_throttle_up", "jet_throttle_down", "jet_yaw_left", "jet_yaw_right", "jet_bomb", "jet_camera", "jet_bail", "jet_gear", "jet_flaps", "jet_airbrake"]:
		assert_true(InputMap.has_action(StringName(a)), "%s in the input map" % a)
		var kb: bool = false
		var pad: bool = false
		for ev: InputEvent in InputMap.action_get_events(StringName(a)):
			kb = kb or ev is InputEventKey or ev is InputEventMouseButton
			pad = pad or ev is InputEventJoypadButton or ev is InputEventJoypadMotion
		assert_true(kb, "%s has a keyboard / mouse default" % a)
		assert_true(pad, "%s has a controller default" % a)
		assert_true(MenuSettings.ACTION_NAMES.has(a), "%s has a row in Settings > Controls" % a)
	var txt: String = JetFlight.howto_text(false)
	assert_string_contains(txt, "[%s]" % GLSettings.binding_label(&"jet_throttle_up", false), "the how-to names the bound key")
	assert_string_contains(JetFlight.howto_text(true), "[%s]" % MenuSettings.pad_name(GLSettings.binding_label(&"jet_bail", true)))


func test_rules_burn_stall_and_strip() -> void:
	var fc: Dictionary = GLData.table("jet")["fuel"]
	var r: Array = JetRules.burn(0.05, 1.0, 1.0, fc)
	assert_eq(float(r[0]), 0.0, "the tank runs dry")
	assert_false(bool(r[1]), "and the engines stop")
	var c: FlightModel.Cfg = JetRules.cfg()
	# (T-331: the stall is by angle of attack now: far too slow in the air the wing is past its critical angle)
	var s: JetRules.State = JetRules.State.new()
	s.on_ground = false
	s.gear_down = false
	s.gear_pos = 0.0
	s.basis = Basis.looking_at(Vector3(0, 0.2, -1).normalized(), Vector3.UP)
	s.speed = 20.0
	s.throttle = 0.0
	s.pos = Vector3(0, 200, 0)
	var before: float = JetRules.pitch_angle(s.basis)
	var stalled: bool = false
	var sink: float = 0.0
	for i: int in 180:
		JetRules.step_air(s, {"pitch": 1.0}, DT, c)   # (the raw stick held back)
		stalled = stalled or JetRules.stalled(s)
		sink = maxf(sink, -s.vel.y)
	assert_true(stalled, "far slower than the stall in the air: stalled")
	assert_lt(JetRules.pitch_angle(s.basis), before - 0.2, "a stall drops the nose")
	assert_gt(sink, 2.0, "and it sinks")
	var strip: Dictionary = {"center": Vector3.ZERO, "dir": Vector3(0, 0, -1), "length": 100.0, "width": 20.0}
	assert_true(JetRules.on_strip(Vector3(5, 0, 40), strip))
	assert_false(JetRules.on_strip(Vector3(15, 0, 40), strip), "off its side")
	assert_false(JetRules.on_strip(Vector3(0, 0, 60), strip), "past its end")
	assert_eq(JetRules.wave_size(1, GLData.table("jet")["demons"]), 2)
	assert_eq(JetRules.wave_size(99, GLData.table("jet")["demons"]), int(GLData.table("jet")["demons"]["cap"]), "capped")


func test_stick_right_banks_and_turns_right() -> void:
	var t: Dictionary = GLData.table("jet")
	var c: FlightModel.Cfg = JetRules.cfg(t)
	var ic: Dictionary = t["instructor"]
	var s: JetRules.State = JetRules.State.new()
	s.on_ground = false
	s.gear_down = false
	s.gear_pos = 0.0
	s.pos = Vector3(0, 300, 0)
	s.eng_n = [0.7, 0.7]
	s.throttle = 0.6
	FlightModel.trim_level(s, 70.0, c)
	for i: int in 30:
		JetRules.step_air(s, {"roll": 1.0}, DT, c)
	assert_gt(JetRules.bank_angle(s.basis), deg_to_rad(30.0), "stick right: the right wing goes down")
	assert_lt(s.basis.x.y, -0.4, "(its tip below the left)")
	for i: int in 90:
		JetRules.step_air(s, {"roll": 0.0, "pitch": 0.4}, DT, c)
	assert_gt(s.fwd().x, 0.2, "banked and pulled, the nose comes round to the right")
	# (T-331: the airframe no longer levels itself. Let go in a steep bank, it stays banked; the stability assist
	# levels only a small bank, JetInstructor.level_assist)
	var steep: float = JetRules.bank_angle(s.basis)
	assert_eq(JetInstructor.level_assist(s, 0.0, ic), 0.0, "the assist leaves a steep bank alone")
	assert_gt(absf(steep), deg_to_rad(25.0), "(it is steep)")
	var w: JetRules.State = JetRules.State.new()
	w.on_ground = false
	w.gear_down = false
	w.gear_pos = 0.0
	w.pos = Vector3(0, 300, 0)
	w.eng_n = [0.7, 0.7]
	w.throttle = 0.6
	w.basis = Basis.looking_at(Vector3.FORWARD, Vector3.UP).rotated(Vector3.FORWARD, deg_to_rad(12.0))
	FlightModel.trim_level(w, 70.0, c)
	assert_almost_eq(rad_to_deg(JetRules.bank_angle(w.basis)), 12.0, 1.0, "a 12 degree bank")
	for i: int in 240:
		JetRules.step_air(w, {"roll": JetInstructor.level_assist(w, 0.0, ic)}, DT, c)
	assert_lt(absf(JetRules.bank_angle(w.basis)), deg_to_rad(4.0), "with the assist a small bank comes back level")
	var u: JetRules.State = JetRules.State.new()
	u.on_ground = false
	u.gear_down = false
	u.gear_pos = 0.0
	u.pos = Vector3(0, 300, 0)
	u.eng_n = [0.7, 0.7]
	FlightModel.trim_level(u, 70.0, c)
	var p0: float = JetRules.pitch_angle(u.basis)
	for i: int in 60:
		JetRules.step_air(u, {"pitch": 1.0}, DT, c)
	assert_gt(JetRules.pitch_angle(u.basis), p0 + deg_to_rad(20.0), "stick back: the nose comes up")


func test_takes_off_at_speed() -> void:
	var f: JetFlight = _fly()
	assert_eq(_p.carry, f, "the pilot rides it")
	assert_false(_af.visible, "the parked airframe gives way to the flying one")
	assert_eq(f.s.spool(0), 0.0, "the engines start as the pilot sits down")
	await _run(f, {"throttle": 1.0, "pitch": 1.0}, 2.0)
	assert_eq(f.phase, JetFlight.Phase.ROLL, "the stick does nothing while the engines come up")
	assert_true(f.chocked, "(the crew holds it on its brakes)")
	assert_lt(f.s.speed, 1.0, "... standing still")
	var secs: float = 2.0
	while f.phase == JetFlight.Phase.ROLL and secs < 40.0:
		await _run(f, {"throttle": 1.0, "pitch": 1.0}, 0.1)
		secs += 0.1
	assert_eq(f.phase, JetFlight.Phase.AIR, "stick back, it rotates and flies once the wing carries it (%.1f s)" % secs)
	assert_between(f.s.speed, 28.0, 45.0, "off the ground near the take-off flap's stall speed (%.1f m/s)" % f.s.speed)
	assert_lt(absf(f.s.pos.z), 80.0, "well inside the airfield's 104 m of strip (%.0f m)" % absf(f.s.pos.z))
	await _run(f, {"throttle": 1.0, "aim": Vector3(0, 0.2, -1).normalized()}, 5.0)
	assert_gt(f.s.pos.y, 15.0, "and climbs away")
	assert_false(f.crashed)
	assert_lt(f.s.gear_pos, 0.5, "the gear comes up by itself (the assist)")
	assert_true(_p.global_position.distance_to(f.s.pos) < 4.0, "the pilot's body goes with it")


func test_climbs_out_before_it_rolls() -> void:
	var f: JetFlight = _fly()
	await _run(f, {"use": true}, 0.1, 1)
	assert_false(is_instance_valid(f) and f.phase != JetFlight.Phase.DONE, "the flight is over")
	assert_null(_p.carry, "the pilot is out")
	assert_true(_af.visible, "the airframe stands there again")


func test_fuel_burns_to_empty_then_glides() -> void:
	var f: JetFlight = _fly()
	_airborne(f, Vector3(0, 400, 0), Vector3(0, 0, -1), 70.0)
	f.s.fuel = 0.3
	await _run(f, {"throttle": 1.0}, 2.0)
	assert_false(f.s.engine, "dry: the engines stop")
	assert_string_contains(f.warn, "ENGINES OUT")
	await _run(f, {"throttle": 1.0}, 4.0)
	assert_lt(f.s.spool(0) + f.s.spool(1), 0.1, "the spools wind down")
	assert_eq(f.s.thrust_l + f.s.thrust_r, 0.0, "no thrust")
	var speed0: float = f.s.speed
	var y0: float = f.s.pos.y
	await _run(f, {"throttle": 1.0, "aim": Vector3(0, -0.1, -1).normalized()}, 6.0)
	assert_eq(f.phase, JetFlight.Phase.AIR, "it glides on")
	assert_gt(f.s.speed, speed0 * 0.6, "trading height for speed, not falling out of the sky")
	assert_lt(y0 - f.s.pos.y, 80.0, "a glide, not a fall (%.0f m in 6 s)" % (y0 - f.s.pos.y))


func test_bomb_explodes_as_the_pilots() -> void:
	var f: JetFlight = _fly()
	var z: Zombie = _zombie(Vector3(0, 0, -40))
	f.test_zombies = [z]
	_airborne(f, Vector3(0, 30, 0), Vector3(0, 0, -1), 0.5, false)
	var seen: Array = []
	var cb: Callable = func(_e: StringName, _l: StringName, w: StringName, by: int) -> void: seen.append([w, by])
	GLBus.enemy_killed.connect(cb)
	var booms: Array = [0]
	var cb2: Callable = func(_pos: Vector3, _r: float) -> void: booms[0] += 1
	GLBus.explosion.connect(cb2)
	f.drop_bomb()
	assert_eq(f.bombs, int(GLData.table("jet")["bombs"]["count"]) - 1, "one bomb gone")
	# the bomb lands under the jet (a near-standstill drop); move the zombie under it
	z.global_position = Vector3(0, 0, 0)
	for i: int in 240:
		await get_tree().physics_frame
		if booms[0] > 0:
			break
	GLBus.enemy_killed.disconnect(cb)
	GLBus.explosion.disconnect(cb2)
	assert_gt(booms[0], 0, "the bomb burst")
	assert_false(z.is_active(), "and killed the dead under it")
	assert_eq(seen.size(), 1)
	if seen.size() == 1:
		assert_eq(seen[0][0], &"jet_bomb")
		assert_eq(int(seen[0][1]), PID, "as the pilot's kill")


func test_cannon_kills_the_dead_below() -> void:
	var f: JetFlight = _fly()
	var z: Zombie = _zombie(Vector3(0, 0, -80), 5000.0)
	f.test_zombies = [z]
	var at: Vector3 = Vector3(0, 30, 0)
	var aim: Vector3 = (z.global_position + Vector3.UP * 0.9) - (at + Vector3.UP * 1.4)
	_airborne(f, at, aim, 60.0, false)
	var hp0: float = z.hp
	for i: int in 20:
		f.fire_cannon_once()
	# (T-333: the rounds are projectiles with a time of flight: they reach the dead 80 m off a few ticks later)
	for i: int in 20:
		f.guns().tick(DT)
	assert_lt(z.hp, hp0, "the cannon hits the dead on its line")
	assert_eq(f.ammo, int(GLData.table("jet")["cannon"]["ammo"]) - 20, "rounds spent")


func test_cannon_shoots_a_demon_down() -> void:
	var f: JetFlight = _fly()
	_airborne(f, Vector3(0, 100, 0), Vector3(0, 0, -1), 60.0, false)
	var d: Nachtmahr = f.spawn_demon(Vector3(0, 101.4, -80))
	d.manual = true
	d.hp = 60.0
	var paid0: int = Economy.get_scrip(PID)
	for i: int in 30:
		f.fire_cannon_once()
	for i: int in 20:
		f.guns().tick(DT)   # (T-333: the rounds' time of flight)
	assert_false(d.is_alive(), "shot down")
	assert_eq(f.demon_kills, 1)
	assert_gt(Economy.get_scrip(PID), paid0, "it pays")


func test_a_demon_gets_on_the_tail_and_hits() -> void:
	var f: JetFlight = _fly()
	_airborne(f, Vector3(0, 150, 0), Vector3(0, 0, -1), 55.0)
	var d: Nachtmahr = f.spawn_demon(Vector3(30, 160, 160))
	d.manual = true
	var d0: float = d.global_position.distance_to(f.s.pos)
	var hp0: float = f.health
	var i: int = 0
	while i < 1500 and f.health >= hp0:
		await get_tree().physics_frame
		for k: int in 10:
			f.input_override = {"throttle_set": 0.35, "aim": Vector3(0, 0, -1)}   # (straight and level, slow: a sitting target)
			f.step(DT)
			if is_instance_valid(d):
				d.tick(DT)
			i += 1
	assert_true(is_instance_valid(d), "still hunting")
	assert_lt(f.health, hp0, "it clawed or burned the airframe")
	assert_true(d.claws + d.bolts_fired > 0, "by a claw pass or a bolt")
	assert_lt(d.global_position.distance_to(f.s.pos), d0, "it closed on the jet")


func test_shot_up_high_bails_low_crashes() -> void:
	var f: JetFlight = _fly()
	_airborne(f, Vector3(0, 120, 0), Vector3(0, 0, -1), 60.0)
	f.take_damage(500.0)
	assert_true(f.bailed, "high: the pilot is thrown clear")
	assert_true(_p.carry is Parachute, "under a canopy")
	var chute: Parachute = _p.carry
	chute.input_override = Vector2.ZERO
	for i: int in 3000:
		await get_tree().physics_frame
		if _p.carry == null:
			break
	assert_null(_p.carry, "down on the ground")
	assert_lt(_p.global_position.y, 1.0)
	# low: it rides it in
	var f2: JetFlight = _fly()
	_airborne(f2, Vector3(0, 6, 0), Vector3(0, 0, -1), 60.0)
	_p.hp = 150.0
	f2.take_damage(500.0)
	assert_true(f2.crashed, "low: a crash")
	assert_lt(_p.hp, 150.0, "and the pilot is hurt")
	assert_null(_p.carry)


func test_lands_on_the_strip_and_rolls_out() -> void:
	var f: JetFlight = _fly()
	# over the strip at 2.5 m, the gear and the landing flap down, a little over the stall, settling
	_airborne(f, Vector3(0, 2.5, 0), Vector3(0, 0, -1), 34.0)
	f.s.gear_down = true
	f.s.gear_pos = 1.0
	f.s.flap_detent = 2
	f.s.flap_pos = 1.0
	f.s.basis = Basis.looking_at(Vector3(0, 0, -1), Vector3.UP)
	FlightModel.trim_level(f.s, 34.0, f.fm)
	f.s.vel += Vector3.DOWN * 1.5
	f.s.throttle = 0.0
	f.s.eng_n = [f.fm.idle_n, f.fm.idle_n]
	await _run(f, {"throttle_set": 0.0}, 25.0)
	assert_eq(f.touchdowns, 1, "it touched down once")
	assert_lt(f.last_touchdown_sink, 5.0, "gently enough (%.1f m/s)" % f.last_touchdown_sink)
	assert_true(f.landed, "a slow, level touchdown on the strip, on its wheels, lands")
	assert_false(f.crashed)
	assert_eq(_af.returned, 1, "the airframe is told where it stopped")
	assert_true(_af.visible)
	assert_null(_p.carry, "the pilot climbs out")


func test_a_touchdown_with_the_gear_up_is_a_crash() -> void:
	var f: JetFlight = _fly()
	_airborne(f, Vector3(0, 2.5, 0), Vector3(0, 0, -1), 36.0)
	f.s.vel += Vector3.DOWN * 1.5
	_p.hp = 150.0
	await _run(f, {"throttle_set": 0.0}, 15.0)   # (it floats in the ground effect until the speed is gone)
	assert_true(f.crashed, "no wheels under it: a crash")
	assert_false(f.landed)


func test_a_touch_and_go_takes_off_again() -> void:
	var f: JetFlight = _fly()
	_airborne(f, Vector3(0, 2.0, 0), Vector3(0, 0, -1), 36.0)
	f.s.gear_down = true
	f.s.gear_pos = 1.0
	f.s.flap_detent = 1
	f.s.flap_pos = 0.5
	f.s.basis = Basis.looking_at(Vector3(0, 0, -1), Vector3.UP)
	FlightModel.trim_level(f.s, 36.0, f.fm)
	f.s.vel += Vector3.DOWN * 1.2
	f.s.throttle = 0.0
	f.s.eng_n = [f.fm.idle_n, f.fm.idle_n]
	var secs: float = 0.0
	while f.touchdowns == 0 and secs < 15.0 and is_instance_valid(f):
		await _run(f, {"throttle_set": 0.0}, 0.1)
		secs += 0.1
	assert_eq(f.touchdowns, 1, "the wheels touch")
	assert_eq(f.phase, JetFlight.Phase.ROLLOUT, "rolling out")
	await _run(f, {"throttle_set": 1.0, "pitch": 0.6}, 8.0)
	assert_eq(f.phase, JetFlight.Phase.AIR, "throttle forward: it flies again (a touch-and-go)")
	assert_false(f.landed, "the flight goes on")
	assert_false(f.crashed)


func test_a_fast_dive_into_the_ground_crashes() -> void:
	var f: JetFlight = _fly()
	_airborne(f, Vector3(0, 20, 0), Vector3(0, -0.6, -1), 95.0, false)
	_p.hp = 150.0
	await _run(f, {"throttle": 1.0, "pitch": -0.5}, 5.0)
	assert_true(f.crashed, "into the ground at speed: a crash")
	assert_false(f.landed)
	assert_lt(_p.hp, 150.0)


# ------------------------------------------------------------------ the T-295 review's fixes

func test_one_jet_one_flight() -> void:
	assert_false(JetFlight.airframe_busy(get_tree(), _af), "parked: free")
	var f: JetFlight = _fly()
	assert_true(JetFlight.airframe_busy(get_tree(), _af), "out on a flight: nobody else may take it")
	assert_false(_af.solid, "its Use area and collider are off while it is out")
	await _run(f, {"use": true}, 0.1, 1)
	await get_tree().process_frame
	assert_false(JetFlight.airframe_busy(get_tree(), _af), "back: free again")
	assert_true(_af.solid, "and solid again")


func test_a_pilot_downed_in_the_air_is_set_down() -> void:
	var f: JetFlight = _fly()
	_airborne(f, Vector3(0, 80, 0), Vector3(0, 0, -1), 60.0)
	await _run(f, {"throttle": 0.5}, 0.1, 1)
	_p.downed = true
	await _run(f, {"throttle": 0.5}, 0.1, 1)
	assert_ne(_p.carry, f, "released from the seat")
	assert_null(_p.carry)
	assert_lt(_p.global_position.y, 1.0, "set down on the ground, not dragged along at 80 m")
	assert_true(not is_instance_valid(f) or f.phase == JetFlight.Phase.PILOTLESS, "the jet goes on empty")
	_p.downed = false


func test_an_empty_jet_does_not_steer_the_bailed_pilot() -> void:
	var f: JetFlight = _fly()
	_airborne(f, Vector3(0, 150, 0), Vector3(0, 0, -1), 60.0)
	f.bail()
	assert_true(_p.carry is Parachute)
	f.input_override = null
	_p.rotation.y = 1.0
	_p.set_look_pitch(0.3)
	for i: int in 10:
		await get_tree().physics_frame
		if is_instance_valid(f) and f.phase != JetFlight.Phase.DONE:
			f.step(DT)
	assert_almost_eq(_p.rotation.y, 1.0, 0.001, "the gliding jet leaves the pilot's heading alone")
	assert_almost_eq(_p.look_angles().x, 0.3, 0.001, "and their view")


func test_landing_spots_follow_the_guard() -> void:
	var open_z: ZoneVolume = ZoneVolume.new()
	open_z.zone_id = &"T295_FIELD"
	open_z.size = Vector3(100, 20, 100)
	_host.add_child(open_z)
	open_z.global_position = Vector3(0, -1, 0)
	var shut: ZoneVolume = ZoneVolume.new()
	shut.zone_id = &"T295_SHUT"
	shut.size = Vector3(40, 20, 40)
	_host.add_child(shut)
	shut.global_position = Vector3(120, -1, 0)
	GameState.open_zone(&"T295_FIELD")
	var home: Vector3 = Vector3(5, 0.1, 5)
	var a: Vector3 = JetFlight.landing_spot(_af, Vector3(10, 30, -10), home)
	assert_almost_eq(a.x, 10.0, 0.01, "inside an open zone: where it came down")
	assert_lt(a.y, 1.0, "on the ground")
	assert_eq(JetFlight.landing_spot(_af, Vector3(120, 30, 0), home), home, "a shut zone: home")
	assert_eq(JetFlight.landing_spot(_af, Vector3(400, 30, 0), home), home, "outside every zone (a roof, beyond the map): home")
	GameState.open_zones.erase(&"T295_FIELD")


func test_demon_kills_are_paid_only_for_a_live_flights_demons() -> void:
	var hub: JetHub = JetHub.new()
	_host.add_child(hub)
	var s0: int = Economy.get_scrip(PID)
	hub.net_by_demon_kill(PID)
	assert_eq(Economy.get_scrip(PID), s0, "no flight: nothing")
	var fo: JetHub.JetFollower = JetHub.JetFollower.new()
	fo.pilot = _p
	fo.airframe = _af
	_host.add_child(fo)
	hub.flights[PID] = fo
	hub.net_by_demon_kill(PID)
	assert_eq(Economy.get_scrip(PID), s0, "a flight but no demons risen: nothing")
	hub.net_by_wave(PID, 99)
	var cap: int = JetRules.wave_size(RoundManager.current_round, GLData.table("jet")["demons"])
	assert_eq(fo.allowed, cap, "a wave counts no more than a wave's size")
	hub.net_by_wave(PID, 99)
	assert_eq(fo.allowed, cap, "and not again straight away")
	for i: int in cap + 2:
		hub._paid_at.clear()
		hub.net_by_demon_kill(PID)
	assert_eq(fo.paid, cap, "paid for the demons that rose, no more")
	assert_gt(Economy.get_scrip(PID), s0, "and it paid")
