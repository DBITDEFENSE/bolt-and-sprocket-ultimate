extends GutTest
## UPDATE 27b (T-375): flak at the edge (JetFlakMod, FlakBurst, jet_flak.json). The stages by distance and time, no
## hit inside the ring or on Easy's turn home, the chance curve, the pools' caps, the forced turn moved out to hard_m
## on Assisted and Direct, turning back ends the fire, frame-rate independence at 30 / 60 / 144 Hz. A world of its own
## (a SubViewport with own_world_3d: a 6 km flat floor) with the stand-in airframe; the flight is stepped by hand.

const DT: float = 1.0 / 60.0
const PID: int = 1
const START: Vector3 = Vector3(12, 0, 700)

var _vp: SubViewport
var _host: Node3D
var _p: Player
var _af: JetStandIn
var _keep: Dictionary = {}
var _c: Vector2
var _bc: Dictionary
var _ft: Dictionary


func before_each() -> void:
	seed(375)
	_keep = {}
	for k: String in ["jet_assist_level", "jet_aim_pull"]:
		_keep[k] = GLSettings.values.get(k)
	GLSettings.values["jet_aim_pull"] = false
	GameState.gravity_scale = 1.0
	_bc = GLData.table("jet")["bounds"]
	_c = Vector2(float(_bc["center"][0]), float(_bc["center"][1]))
	_ft = GLData.table("jet_flak")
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
	bs.size = Vector3(6000, 2, 6000)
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
	_af.strip = {"center": START + Vector3(0, 0, -170), "dir": Vector3(0, 0, -1), "length": 340.0, "width": 30.0}
	await get_tree().physics_frame


func after_each() -> void:
	for k: String in _keep.keys():
		GLSettings.values[k] = _keep[k]


func _fly(level: String) -> JetFlight:
	GLSettings.values["jet_assist_level"] = level
	var f: JetFlight = JetFlight.spawn_local(_p, _af, null)
	f.manual = true
	f.demons_enabled = false
	return f


func _mod(f: JetFlight) -> JetFlakMod:
	return JetMods.find(f, &"JetFlakMod") as JetFlakMod


func _alive(f: JetFlight) -> bool:
	return is_instance_valid(f) and f.phase != JetFlight.Phase.DONE


## In the air `r` metres out along `out` (flat unit), heading along `fwd`, at `speed`, trimmed.
func _airborne(f: JetFlight, r: float, out: Vector3, fwd: Vector3, speed: float, h: float = 260.0) -> void:
	f.phase = JetFlight.Phase.AIR
	f.chocked = false
	f.s.on_ground = false
	f.s.pos = Vector3(_c.x, h, _c.y) + out.normalized() * r
	f.s.basis = Basis.looking_at(fwd.normalized(), Vector3.UP)
	f.s.gear_down = false
	f.s.gear_pos = 0.0
	f.s.flap_detent = 0
	f.s.flap_pos = 0.0
	FlightModel.trim_level(f.s, speed, f.fm)
	f.s.throttle = 0.7
	var n: float = f.fm.idle_n + (1.0 - f.fm.idle_n) * 0.7
	f.s.eng_n = [n, n]
	f.aim_dir = fwd.normalized()
	if f.easy != null:
		f.easy.takeoff = false
		f.easy.started = true
		f.easy.set_speed = clampf(speed, f.easy.n("band_min", 60.0), f.easy.n("band_max", 105.0))


func _r(f: JetFlight) -> float:
	return Vector2(f.s.pos.x - _c.x, f.s.pos.z - _c.y).length()


## `seconds` at `inp` (Dictionary or Callable(f) -> Dictionary), `per` steps a physics frame, at `dt`.
func _run(f: JetFlight, inp: Variant, seconds: float, dt: float = DT, watch: Callable = Callable(), per: int = 30) -> void:
	var n: int = int(round(seconds / dt))
	var i: int = 0
	while i < n and _alive(f):
		await get_tree().physics_frame
		for k: int in per:
			if i >= n or not _alive(f):
				break
			f.input_override = (inp as Callable).call(f) if inp is Callable else inp
			f.step(dt)
			i += 1
			if watch.is_valid() and _alive(f):
				watch.call(f)


func _out_aim(f: JetFlight) -> Dictionary:
	var o: Vector3 = Vector3(f.s.pos.x - _c.x, 0.0, f.s.pos.z - _c.y).normalized()
	return {"aim": o, "throttle_set": 0.8}


func _home_aim(f: JetFlight) -> Dictionary:
	var o: Vector3 = Vector3(_c.x - f.s.pos.x, 0.0, _c.y - f.s.pos.z).normalized()
	return {"aim": o, "throttle_set": 0.8}


# ================================================================== the pure rules

func test_the_table_and_the_mod_are_wired() -> void:
	assert_eq(str(_ft.get("jet_mod", "")), "res://gravelight/world/jet/jet_flak_mod.gd", "jet_flak.json names its module")
	assert_true(JetMods.TABLES.has("jet_flak"))
	var st: Dictionary = _ft["stages"]
	assert_eq(float(JetAssist.at(&"easy", st["hard_m"])), float(_bc["turn_m"]), "Easy keeps the forced turn at turn_m")
	for lv: StringName in [&"assisted", &"direct"]:
		assert_gt(float(JetAssist.at(lv, st["hard_m"])), float(_bc["turn_m"]) + 300.0, "%s: the forced turn moves out past turn_m" % lv)
		assert_lt(float(JetAssist.at(lv, st["hard_m"])) + 700.0, float(LandscapeTerrain.FAR_R1), "%s: hard_m plus a wide turn stays inside the drawn far country" % lv)
	assert_false(bool(JetAssist.at(&"easy", st["aimed"])), "Easy: ranging fire only")


func test_stages_by_distance_and_time() -> void:
	var w: float = 800.0
	var am: float = 1100.0
	assert_eq(JetFlakMod.stage_for(700.0, 99.0, 0.0, true, w, am, 4.0, 3.0), JetFlakMod.Stage.NONE, "inside warn_m: nothing")
	assert_eq(JetFlakMod.stage_for(820.0, 0.5, 0.0, true, w, am, 4.0, 3.0), JetFlakMod.Stage.RANGING, "just past warn_m: ranging")
	assert_eq(JetFlakMod.stage_for(820.0, 4.0, 0.0, true, w, am, 4.0, 3.0), JetFlakMod.Stage.AIMED, "ranging_s of ranging: aimed")
	assert_eq(JetFlakMod.stage_for(1150.0, 0.5, 0.0, true, w, am, 4.0, 3.0), JetFlakMod.Stage.AIMED, "past aimed_m: aimed at once")
	assert_eq(JetFlakMod.stage_for(1150.0, 9.0, 0.0, false, w, am, 4.0, 3.0), JetFlakMod.Stage.RANGING, "a level without aimed fire (Easy) stays ranging")
	assert_eq(JetFlakMod.stage_for(1150.0, 9.0, 3.0, true, w, am, 4.0, 3.0), JetFlakMod.Stage.RELENT, "heading home relent_s: it stops")
	assert_eq(JetFlakMod.turn_state(850.0, 800.0, 1600.0), 1, "between warn_m and hard_m: warn, no forced turn")
	assert_eq(JetFlakMod.turn_state(1601.0, 800.0, 1600.0), 2, "past hard_m: the forced turn")
	assert_eq(JetFlakMod.turn_state(901.0, 800.0, 900.0), 2, "Easy's hard_m = turn_m: today's turn")
	var rg: Dictionary = _ft["ranging"]
	assert_almost_eq(JetFlakMod.ranging_miss(0.0, rg, 4.0), 150.0, 0.01, "ranging starts 150 m off")
	assert_almost_eq(JetFlakMod.ranging_miss(4.0, rg, 4.0), 60.0, 0.01, "and closes to 60 m")
	assert_lt(JetFlakMod.ranging_miss(2.0, rg, 4.0), JetFlakMod.ranging_miss(1.0, rg, 4.0), "closer by the second")


func test_the_chance_curve() -> void:
	var am: Dictionary = _ft["aimed"]
	var ch: Array = am["chance"]
	var prev: float = -1.0
	for i: int in 11:
		var c: float = JetFlakMod.chance(float(i), 0.0, 1.0, 15.0, false, 1.0, 300.0, am)
		assert_true(c >= prev, "rises with the time under fire (%.2f at %d s)" % [c, i])
		prev = c
	assert_almost_eq(JetFlakMod.chance(0.0, 0.0, 1.0, 15.0, false, 1.0, 300.0, am), float(ch[0]), 0.001, "chance[0] at the start")
	assert_almost_eq(JetFlakMod.chance(float(am["ramp_s"]), 0.0, 1.0, 15.0, false, 1.0, 300.0, am), float(ch[1]), 0.001, "chance[1] after ramp_s")
	var base: float = JetFlakMod.chance(4.0, 0.0, 1.0, 15.0, false, 1.0, 300.0, am)
	assert_almost_eq(JetFlakMod.chance(4.0, 0.0, 1.0, 15.0, true, 1.0, 300.0, am), base * float(am["home_k"]), 0.001, "heading home cuts it")
	assert_almost_eq(JetFlakMod.chance(4.0, 0.0, 1.0, 15.0, false, 5.0, 300.0, am), base * float(am["jink_k"]), 0.001, "jinking hard cuts it")
	assert_almost_eq(JetFlakMod.chance(4.0, 0.0, 1.0, 15.0, false, 1.0, 30.0, am), base * float(am["low_k"]), 0.001, "flying very low cuts it")
	assert_almost_eq(JetFlakMod.chance(4.0, 15.0, 1.0, 15.0, false, 1.0, 300.0, am), 1.0, 0.001, "past kill_s outside: every burst")
	assert_almost_eq(JetFlakMod.chance(4.0, 15.0, 1.0, 15.0, true, 1.0, 300.0, am), base * float(am["home_k"]), 0.001, "past kill_s but turning for home: the ramped chance, cut by home_k")
	assert_eq(JetFlakMod.chance(8.0, 99.0, 0.0, 0.0, false, 1.0, 300.0, am), 0.0, "level_k 0 (Easy): never")
	assert_lt(JetFlakMod.chance(4.0, 0.0, 0.75, 20.0, false, 1.0, 300.0, am), base, "Assisted's level_k is under Direct's")


func test_the_batteries_are_seeded_per_map_and_beyond_the_edge() -> void:
	var bt: Dictionary = _ft["batteries"]
	var a: PackedVector3Array = JetFlakMod.batteries_for("map00_crossroads", _c, bt)
	var b: PackedVector3Array = JetFlakMod.batteries_for("map00_crossroads", _c, bt)
	var d: PackedVector3Array = JetFlakMod.batteries_for("some_other_map", _c, bt)
	assert_eq(a, b, "the same map, the same batteries")
	assert_ne(a, d, "another map, other batteries")
	assert_eq(a.size(), int(bt["map00_crossroads"]["count"]))
	var ring: Array = bt["map00_crossroads"]["ring_m"]
	for p: Vector3 in a:
		var r: float = Vector2(p.x - _c.x, p.z - _c.y).length()
		assert_true(r >= float(ring[0]) - 0.01 and r <= float(ring[1]) + 0.01, "a battery on its ring (%.0f m)" % r)
		assert_gt(r, float(_bc["warn_m"]), "beyond the edge")


# ================================================================== in flight

func test_nothing_fires_inside_the_ring() -> void:
	var f: JetFlight = _fly("direct")
	var m: JetFlakMod = _mod(f)
	assert_not_null(m, "the flak module is on the flight")
	# a circle at 600 m: never past warn_m
	_airborne(f, 600.0, Vector3.RIGHT, Vector3.FORWARD, 100.0)
	await _run(f, func(fl: JetFlight) -> Dictionary:
		var o: Vector3 = Vector3(fl.s.pos.x - _c.x, 0.0, fl.s.pos.z - _c.y).normalized()
		return {"aim": o.cross(Vector3.UP).normalized() * -1.0 + o * -0.15, "throttle_set": 0.6}, 12.0)
	assert_true(_alive(f))
	assert_eq(m.bursts, 0, "inside warn_m: no burst (furthest %.0f m)" % _r(f))
	assert_eq(f.health, 100.0)


func test_direct_is_ranged_then_hit_and_flies_past_turn_m() -> void:
	var f: JetFlight = _fly("direct")
	var m: JetFlakMod = _mod(f)
	m.rng.seed = 7
	var out: Vector3 = Vector3(1, 0, 0.2).normalized()
	_airborne(f, float(_bc["warn_m"]) - 30.0, out, out, 110.0)
	var ranging_hit: Array = [false]
	var forced_early: Array = [false]
	var forced_late: Array = [false]
	var hard_m: float = float(JetAssist.at(&"direct", _ft["stages"]["hard_m"]))
	await _run(f, _out_aim, 14.0, DT, func(fl: JetFlight) -> void:
		var r: float = _r(fl)
		var home: Vector3 = Vector3(_c.x - fl.s.pos.x, 0.0, _c.y - fl.s.pos.z).normalized()
		if m.stage == JetFlakMod.Stage.RANGING and m.hits > 0:
			ranging_hit[0] = true
		if r > float(_bc["turn_m"]) + 20.0 and r < hard_m - 20.0 and fl.aim_dir.dot(home) > 0.9:
			forced_early[0] = true
		if r > hard_m + 30.0 and fl.aim_dir.dot(home) > 0.9:
			forced_late[0] = true)
	gut.p("direct straight out: " + m.summary())
	assert_gt(m.bursts, 5, "it was fired on")
	assert_almost_eq(m.first_burst_t, 0.5, 0.6, "the first ranging burst comes as it crosses warn_m")
	assert_false(bool(ranging_hit[0]), "no hit while it was only ranged")
	assert_gt(m.hits, 0, "aimed fire hit it")
	assert_gt(m.damage, 0.0)
	assert_lt(f.health, 100.0, "the airframe took the splinters")
	assert_false(bool(forced_early[0]), "Direct: no forced turn between turn_m and hard_m (the flak is the wall)")
	assert_true(bool(forced_late[0]) or _r(f) <= hard_m + 30.0 or not _alive(f), "past hard_m the forced turn takes it")


func test_staying_out_brings_direct_down() -> void:
	var f: JetFlight = _fly("direct")
	var m: JetFlakMod = _mod(f)
	m.rng.seed = 11
	var out: Vector3 = Vector3(0, 0, 1)
	_airborne(f, 1000.0, out, out.cross(Vector3.UP), 100.0)
	var ended: Array = [-1.0]
	var t: Array = [0.0]
	# circling out at ~1 km, never heading home for long (a turn round a point beyond the edge)
	await _run(f, func(fl: JetFlight) -> Dictionary:
		var o: Vector3 = Vector3(fl.s.pos.x - _c.x, 0.0, fl.s.pos.z - _c.y).normalized()
		return {"aim": (o.cross(Vector3.UP) + o * 0.25).normalized(), "throttle_set": 0.8}, 40.0, DT, func(fl: JetFlight) -> void:
		t[0] = float(t[0]) + DT
		if fl.phase != JetFlight.Phase.AIR and float(ended[0]) < 0.0:
			ended[0] = float(t[0]))
	gut.p("direct circling outside: %s, ended %.1f s, health %.0f" % [m.summary(), float(ended[0]), f.health if _alive(f) else 0.0])
	var kill_s: float = float(JetAssist.at(&"direct", _ft["stages"]["kill_s"]))
	assert_true(float(ended[0]) > 0.0 or not _alive(f), "the airframe was lost")
	assert_lt(float(ended[0]), kill_s + 8.0, "within about kill_s (%.0f s) outside" % kill_s)


func test_easy_turns_home_and_is_never_hit() -> void:
	var total_bursts: int = 0
	for run: int in 10:
		var f: JetFlight = _fly("easy")
		var m: JetFlakMod = _mod(f)
		m.rng.seed = 100 + run
		var a: float = TAU * float(run) / 10.0
		var out: Vector3 = Vector3(sin(a), 0, -cos(a))
		_airborne(f, float(_bc["warn_m"]) - 60.0, out, out, 100.0)
		await _run(f, _out_aim, 20.0)
		assert_true(_alive(f), "run %d: flying" % run)
		assert_eq(m.hits, 0, "run %d: never a hit on Easy" % run)
		assert_eq(m.damage, 0.0)
		if _alive(f):
			assert_eq(f.health, 100.0, "run %d: no damage" % run)
			assert_lt(_r(f), float(_bc["turn_m"]) + 400.0, "run %d: the assist turned it home" % run)
		total_bursts += m.bursts
		if _alive(f):
			f.queue_free()
		await get_tree().physics_frame
	assert_gt(total_bursts, 0, "Easy is ranged (the reason given for the turn): %d bursts in 10 runs" % total_bursts)


func test_turning_back_ends_the_fire() -> void:
	var f: JetFlight = _fly("direct")
	var m: JetFlakMod = _mod(f)
	m.rng.seed = 3
	var out: Vector3 = Vector3(-1, 0, 0)
	_airborne(f, 1050.0, out, out, 100.0)
	await _run(f, _out_aim, 3.0)
	assert_eq(m.stage, JetFlakMod.Stage.AIMED, "aimed fire past aimed_m")
	var n0: int = m.bursts
	await _run(f, _home_aim, 12.0)
	assert_true(_alive(f))
	assert_true(m.stage == JetFlakMod.Stage.RELENT or m.stage == JetFlakMod.Stage.NONE, "heading home: the batteries stop (%s)" % JetFlakMod.STAGE_NAMES[m.stage])
	var relent: float = float(_ft["stages"]["relent_s"])
	assert_lt(m.last_burst_t, 3.0 + relent + 4.0, "no burst after it had turned and held for home (last at %.1f s)" % m.last_burst_t)
	assert_gt(m.bursts, n0 - 1)
	var n1: int = m.bursts
	await _run(f, _home_aim, 3.0)
	assert_eq(m.bursts, n1, "and none while it flies home")


func test_the_warning_line() -> void:
	var f: JetFlight = _fly("direct")
	var out: Vector3 = Vector3(0, 0, -1)
	_airborne(f, float(_bc["warn_m"]) + 20.0, out, out, 100.0)
	await _run(f, _out_aim, 0.5)
	assert_string_starts_with(f.warn, "FLAK: TURN BACK, HOME 180", "the line names the bearing home (south): '%s'" % f.warn)
	var e: JetFlight = null
	f.queue_free()
	await get_tree().physics_frame
	e = _fly("easy")
	_airborne(e, float(_bc["warn_m"]) + 20.0, out, out, 100.0)
	await _run(e, _out_aim, 0.5)
	assert_eq(e.warn, str(_ft["hud"]["warn_easy"]), "Easy: the assist turns home")


func test_the_pools_have_caps() -> void:
	var fb: FlakBurst = FlakBurst.of(_host)
	await get_tree().process_frame
	var caps: Vector3i = fb.caps()
	assert_eq(caps, Vector3i(int(_ft["fx"]["puffs"]), int(_ft["fx"]["tracers"]), int(_ft["fx"]["flashes"])))
	for i: int in 200:
		fb.tracer(Vector3(0, 2, 0), Vector3(i, 300, 0), 1.0)
		fb.tick(0.05)
		var lv: Vector3i = fb.live()
		assert_true(lv.x <= caps.x and lv.y <= caps.y and lv.z <= caps.z, "never past the caps")
	assert_same(FlakBurst.of(_host), fb, "one pool per map")
	# the puffs and the flashes are billboards sized by their node's scale: a billboard drops it unless kept
	for c: Node in fb.get_children():
		if c is MeshInstance3D and (c as MeshInstance3D).mesh is QuadMesh:
			var bm: StandardMaterial3D = (c as MeshInstance3D).material_override as StandardMaterial3D
			assert_true(bm != null and bm.billboard_keep_scale, "billboard %s keeps its scale (else every puff is a 1 m quad)" % c.name)
	# the module's shells are a fixed ring too
	var f: JetFlight = _fly("direct")
	var m: JetFlakMod = _mod(f)
	_airborne(f, 1100.0, Vector3.RIGHT, Vector3.RIGHT, 100.0)
	for i: int in 100:
		m.shoot(true)
	assert_lte(m.max_live_shells, JetFlakMod.SHELLS)
	await _run(f, _out_aim, 0.2)
	assert_lte(m.max_live_shells, JetFlakMod.SHELLS, "the shell ring never grows")


func test_frame_rate_independence() -> void:
	var rows: Array = []
	for hz: float in [30.0, 60.0, 144.0]:
		var f: JetFlight = _fly("direct")
		var m: JetFlakMod = _mod(f)
		m.rng.seed = 42
		var out: Vector3 = Vector3(0.6, 0, 0.8).normalized()
		_airborne(f, float(_bc["warn_m"]) - 20.0, out, out, 100.0)
		await _run(f, _out_aim, 7.0, 1.0 / hz, Callable(), int(hz / 2.0))
		rows.append([hz, m.bursts, m.aimed_bursts, m.first_burst_t, m.out_t, m.aim_t])
		gut.p("%.0f Hz: %s" % [hz, m.summary()])
		if _alive(f):
			f.queue_free()
		await get_tree().physics_frame
	var r60: Array = rows[1]
	for r: Array in rows:
		assert_almost_eq(int(r[1]), int(r60[1]), 1, "%.0f Hz: the same bursts (%d vs %d)" % [r[0], r[1], r60[1]])
		assert_almost_eq(int(r[2]), int(r60[2]), 1, "%.0f Hz: the same aimed bursts" % r[0])
		assert_almost_eq(float(r[3]), float(r60[3]), 1.0 / 30.0 + 0.001, "%.0f Hz: the first burst at the same time" % r[0])
		assert_almost_eq(float(r[4]), float(r60[4]), 0.1, "%.0f Hz: the same time out" % r[0])
		assert_almost_eq(float(r[5]), float(r60[5]), 0.1, "%.0f Hz: the same time under aimed fire" % r[0])


## A stand-in for a set piece (RocketLaunch's `armed` / `target_mode`, HomageEncounter's `phase`), read by duck type.
func _set_piece(group: StringName, src: String) -> Node:
	var gs: GDScript = GDScript.new()
	gs.source_code = src
	gs.reload()
	var n: Node3D = Node3D.new()
	n.set_script(gs)
	n.add_to_group(group)
	_host.add_child(n)
	return n


## (the v2 intercept regression, merge of u27b-lead): a rocket launch holds the batteries and puts the edge back to the
## instructor's turn at turn_m on every level; its end plus after_s lets them open up again; the airship holds them too.
func test_set_pieces_hold_the_batteries() -> void:
	var hc: Dictionary = _ft["hold_fire"]
	var rl: Node = _set_piece(&"rocket_launch", "extends Node3D\nvar armed: bool = true\nfunc target_mode() -> StringName:\n\treturn &\"pad\" if armed else &\"off\"\n")
	assert_eq(JetFlakMod.set_piece_live(get_tree(), hc), "rocket", "an armed launch is a live set piece")
	var f: JetFlight = _fly("direct")
	var m: JetFlakMod = _mod(f)
	var turn_m: float = float(GLData.table("jet")["bounds"]["turn_m"])
	_airborne(f, turn_m + 150.0, Vector3.RIGHT, Vector3.RIGHT, 100.0)
	var inp: Dictionary = {}
	m.jet_input(f, inp, DT)
	assert_eq(m.hold, "rocket", "held for the rocket")
	assert_eq(int(inp.get("bounds_b", -1)), 2, "held: past turn_m the instructor turns it home, as before the flak (Direct's hard_m is %s)" % str(_ft["stages"]["hard_m"]["direct"]))
	await _run(f, _out_aim, 4.0)
	assert_eq(m.bursts, 0, "no burst while the launch is live")
	assert_false(f.has_meta(&"flak_warn"), "the plain boundary line while held")
	assert_lt(_r(f), float(_ft["stages"]["hard_m"]["direct"]), "the edge behind it stays shut (r %.0f)" % _r(f))
	# the launch is over: after_s later the batteries open up on a jet still outside
	rl.set(&"armed", false)
	_airborne(f, float(_ft["stages"]["aimed_m"]) + 50.0, Vector3.RIGHT, Vector3.RIGHT, 100.0)
	await _run(f, _out_aim, float(hc["after_s"]) - 1.0)
	assert_eq(m.bursts, 0, "still held inside after_s")
	await _run(f, _out_aim, 1.5)
	assert_eq(m.hold, "", "the hold ends after_s past the launch")
	# (held, the instructor turned it home at turn_m: put it back outside, flying out)
	_airborne(f, float(_ft["stages"]["aimed_m"]) + 50.0, Vector3.RIGHT, Vector3.RIGHT, 100.0)
	await _run(f, _out_aim, 2.0)
	assert_gt(m.bursts, 0, "and the batteries open up again (%d bursts)" % m.bursts)
	rl.queue_free()
	var ship: Node = _set_piece(&"totenvogel_encounter", "extends Node3D\nvar phase: int = %d\n" % int(hc["airship_phase"]))
	assert_eq(JetFlakMod.set_piece_live(get_tree(), hc), "airship", "the airship's active encounter is a live set piece")
	assert_eq(int(hc["airship_phase"]), int(TotenvogelEncounter.Phase.ACTIVE), "airship_phase is HomageEncounter.Phase.ACTIVE")
	ship.set(&"phase", 0)
	assert_eq(JetFlakMod.set_piece_live(get_tree(), hc), "", "an idle encounter holds nothing")


## A jet coming in is not flakked: no fire opens on an inbound, closing track (the long final from 830 m out); nothing
## fires in the strip's approach corridor, even flying out along it, low; the same jet high over the lane, or flying out
## beside it, draws fire as before; and fire already open on a jet that turns home still relents by relent_s.
func test_inbound_jets_are_left_alone() -> void:
	var ib: Dictionary = _ft["inbound"]
	var al: Dictionary = GLData.table("jet_landing")["autoland"]
	# the pure rules
	assert_true(JetFlakMod.coming_in(Vector3(_c.x + 830.0, 60, _c.y), Vector3(-50, -3, 0), _c, float(ib["track_deg"]), float(ib["closing_mps"])), "a long final from 830 m out is coming in")
	assert_false(JetFlakMod.coming_in(Vector3(_c.x + 830.0, 60, _c.y), Vector3(0, 0, 60), _c, float(ib["track_deg"]), float(ib["closing_mps"])), "a crossing track is not")
	assert_false(JetFlakMod.coming_in(Vector3(_c.x + 830.0, 60, _c.y), Vector3(-25, 0, 60), _c, float(ib["track_deg"]), float(ib["closing_mps"])), "nor one 67 degrees off the line home")
	var st: Dictionary = _af.strip
	var thr: Vector3 = st["center"] - (st["dir"] as Vector3) * float(st["length"]) * 0.5   # (the end landed on heading -z: the lane runs out along +z)
	var cm: float = float(ib["corridor_m"])
	assert_true(JetFlakMod.in_corridor(thr + Vector3(60, 0, cm - 50.0), 100.0, st, ib, al), "low in the lane near its far end")
	assert_false(JetFlakMod.in_corridor(thr + Vector3(60, 0, cm - 50.0), JetAutoland.path_height(cm - 50.0, al) + float(ib["corridor_above_m"]) + 20.0, st, ib, al), "not high over it")
	assert_false(JetFlakMod.in_corridor(thr + Vector3(float(ib["corridor_half_w_m"]) + 20.0, 0, 900.0), 80.0, st, ib, al), "not beside it")
	assert_false(JetFlakMod.in_corridor(thr + Vector3(0, 0, cm + 60.0), 80.0, st, ib, al), "not past corridor_m")
	# flown: a long final from 830 m out, on Direct: not one burst
	var f: JetFlight = _fly("direct")
	var m: JetFlakMod = _mod(f)
	_airborne(f, float(_bc["warn_m"]) + 30.0, Vector3.RIGHT, Vector3.LEFT, 70.0, 80.0)
	await _run(f, func(_x: JetFlight) -> Dictionary: return {"aim": Vector3.LEFT, "throttle_set": 0.4}, 3.0)
	assert_eq(m.bursts, 0, "the long final draws no fire (%s)" % m.summary())
	assert_gt(m.quiet_ticks, 0, "quiet past warn_m because it is coming in (%d ticks)" % m.quiet_ticks)
	# flying out along the lane, low, past warn_m: nothing (the corridor), then the same leg out beside the lane: fire
	m.reset()
	_airborne(f, 0.0, Vector3.BACK, Vector3.BACK, 85.0, 100.0)
	f.s.pos = Vector3(thr.x, 100.0, _c.y + sqrt(maxf(0.0, pow(float(_bc["warn_m"]) + 20.0, 2.0) - pow(thr.x - _c.x, 2.0))))
	await _run(f, func(_x: JetFlight) -> Dictionary: return {"aim": Vector3.BACK, "throttle_set": 0.6}, 4.0)
	assert_gt(m.radius, float(_bc["warn_m"]) + 100.0, "out past warn_m along the lane (r %.0f)" % m.radius)
	assert_eq(m.bursts, 0, "nothing fires in the approach corridor (%s)" % m.summary())
	assert_eq(m.quiet, "corridor", "quiet because of the corridor")
	m.reset()
	_airborne(f, float(_bc["warn_m"]) + 20.0, Vector3.RIGHT, Vector3.RIGHT, 85.0, 100.0)
	await _run(f, _out_aim, 3.0)
	assert_gt(m.bursts, 0, "beside the lane, flying out, the batteries open (%d)" % m.bursts)
	# open fire, then the turn home: it relents by relent_s (the inbound rule never cuts open fire)
	await _run(f, _home_aim, float(_ft["stages"]["relent_s"]) + 4.0)
	var b0: int = m.bursts
	await _run(f, _home_aim, 2.0)
	assert_eq(m.bursts, b0, "turned home, the open fire has relented")
	assert_true(m.opened, "and it was the relent, not the inbound rule, that stopped it (opened %s)" % m.opened)
