extends GutTest
## UPDATE 27b (T-373, flight performance): the bomb sight's cheaper prediction gives the old sweep's point over the
## real open country; the terrain cap is never under the ground; the marks a frame draws from the tick (the bomb
## sight's point) and the bombs themselves sit still on the drawn jet at a 144 Hz frame rate over a 60 Hz tick (no
## sawtooth). A world of its own for the flight (SubViewport, own_world_3d), the jet stepped by hand.

const DT: float = 1.0 / 60.0
const FRAME: float = 1.0 / 144.0
const PID: int = 1

var _vp: SubViewport
var _host: Node3D
var _p: Player
var _af: JetStandIn
var _phase_before: GameState.Phase
var _level_before: Variant
var _round_before: int


func before_each() -> void:
	seed(373)
	_level_before = GLSettings.values.get("jet_assist_level", "easy")
	_phase_before = GameState.phase
	GameState.phase = GameState.Phase.PLAYING
	GameState.player_ids = [PID]
	var ids: Array[int] = [PID]
	Economy.reset(ids)
	_round_before = RoundManager.current_round
	RoundManager.current_round = 5
	JetPerf.disabled = false
	JetPerf.budget_override = -1


func after_each() -> void:
	RoundManager.current_round = _round_before
	GameState.phase = _phase_before
	GLSettings.values["jet_assist_level"] = _level_before
	JetPerf.disabled = false
	JetPerf.budget_override = -1
	LandscapeTerrain.height_fn = Callable()


func _world() -> void:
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
	bs.size = Vector3(8000, 2, 8000)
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
	_af.strip = {"center": Vector3(0, 0, -100), "dir": Vector3(0, 0, -1), "length": 600.0, "width": 40.0}


func _fly(pos: Vector3, fwd: Vector3, speed: float) -> JetFlight:
	var f: JetFlight = JetFlight.spawn_local(_p, _af, null)
	f.manual = true
	f.set_process(false)
	f.demons_enabled = false
	f.assist_level = &"easy"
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
	f.s.throttle = 0.7
	var n: float = f.fm.idle_n + (1.0 - f.fm.idle_n) * 0.7
	f.s.eng_n = [n, n]
	f.aim_dir = fwd.normalized()
	f._xf_prev = f.xf_now()
	f._xf_cur = f.xf_now()
	return f


## The largest second difference of a per-frame series of points (a smooth path: about 0; a sawtooth: its step).
static func _jerk(pts: PackedVector3Array) -> float:
	var worst: float = 0.0
	for i: int in range(1, pts.size() - 1):
		worst = maxf(worst, (pts[i + 1] - 2.0 * pts[i] + pts[i - 1]).length())
	return worst


# ------------------------------------------------------------------ the prediction

func test_the_chunked_prediction_gives_the_old_sweeps_point_over_the_open_country() -> void:
	assert_false(LandscapeTerrain.height_fn.is_valid(), "the real open country")
	JetPerf.cap_clear()
	JetPerf.budget_override = 100000   # (every cell made at once: the cap is used everywhere it applies)
	var bc: Dictionary = GLData.table("jet_weapons").get("bombsight", {})
	var drag: float = float((GLData.table("jet").get("bombs", {}) as Dictionary).get("drag", 0.02))
	var cases: int = 0
	var worst: float = 0.0
	var samples_old: int = 0
	var samples_new: int = 0
	for i: int in 60:
		var at: Vector3 = Vector3(randf_range(-700.0, 700.0), 0.0, randf_range(-700.0, 700.0))
		at.y = LandscapeTerrain.ground_height(at.x, at.z) + randf_range(40.0, 480.0)
		var yaw: float = randf_range(0.0, TAU)
		var climb: float = deg_to_rad(randf_range(-20.0, 35.0))
		var v: Vector3 = Vector3(sin(yaw) * cos(climb), sin(climb), cos(yaw) * cos(climb)) * randf_range(35.0, 130.0)
		JetPerf.reset_counts()
		var old: Array = JetBombsight.predict_stepwise(null, at, v, 9.8, drag, DT, float(bc.get("chunk_s", 0.25)), float(bc.get("max_s", 30.0)), 1, [], true)
		samples_old += JetPerf.terrain
		JetPerf.reset_counts()
		var now: Array = JetBombsight.predict(null, at, v, 9.8, drag, DT, float(bc.get("chunk_s", 0.25)), float(bc.get("max_s", 30.0)), 1, [], true)
		samples_new += JetPerf.terrain
		var po: Vector3 = old[0]
		var pn: Vector3 = now[0]
		assert_eq(po.is_finite(), pn.is_finite(), "case %d: both meet the ground or neither does" % i)
		if po.is_finite() and pn.is_finite():
			var err: float = po.distance_to(pn)
			worst = maxf(worst, err)
			cases += 1
			assert_lt(err, 0.5, "case %d at %s, v %s: the same point (%.3f m apart)" % [i, str(at), str(v), err])
			assert_almost_eq(float(now[1]), float(old[1]), DT * 1.5, "case %d: the same time of fall" % i)
	assert_gt(cases, 40, "most cases land inside 30 s")
	assert_lt(samples_new * 5, samples_old, "far fewer terrain samples (%d against %d)" % [samples_new, samples_old])
	gut.p("chunked prediction: %d cases, worst %.4f m apart; terrain samples %d against the old sweep's %d" % [cases, worst, samples_new, samples_old])


func test_the_rocket_path_without_drag_matches_too() -> void:
	JetPerf.cap_clear()
	JetPerf.budget_override = 100000
	for i: int in 20:
		var at: Vector3 = Vector3(randf_range(-500.0, 500.0), 0.0, randf_range(-500.0, 500.0))
		at.y = LandscapeTerrain.ground_height(at.x, at.z) + randf_range(60.0, 300.0)
		var v: Vector3 = Vector3(randf_range(-1.0, 1.0), randf_range(-0.6, -0.05), randf_range(-1.0, 1.0)).normalized() * 380.0
		var old: Array = JetBombsight.predict_stepwise(null, at, v, 9.8, 0.0, DT, 0.25, 4.3, 1, [], true)
		var now: Array = JetBombsight.predict(null, at, v, 9.8, 0.0, DT, 0.25, 4.3, 1, [], true)
		assert_eq((old[0] as Vector3).is_finite(), (now[0] as Vector3).is_finite(), "rocket %d: the same verdict" % i)
		if (old[0] as Vector3).is_finite():
			assert_lt((old[0] as Vector3).distance_to(now[0]), 0.5, "rocket %d: the same point" % i)


func test_the_terrain_cap_is_never_under_the_ground() -> void:
	JetPerf.cap_clear()
	JetPerf.budget_override = 100000
	var under: int = 0
	var worst: float = INF
	for i: int in 12000:
		var x: float = randf_range(-1800.0, 1800.0)
		var z: float = randf_range(-1800.0, 1800.0)
		var cap: float = JetPerf.terrain_cap(x, z)
		var h: float = LandscapeTerrain.ground_height(x, z)
		worst = minf(worst, cap - h)
		if cap < h:
			under += 1
	assert_eq(under, 0, "the cap stands over the ground everywhere (closest %.2f m)" % worst)
	gut.p("terrain cap: 12,000 points, the closest %.2f m over the ground" % worst)
	assert_gt(JetPerf.cap_cells(), 100, "cells made")


func test_the_cap_is_unknown_past_the_budget_and_for_a_tests_own_terrain() -> void:
	JetPerf.cap_clear()
	JetPerf.budget_override = 0
	assert_eq(JetPerf.terrain_cap(12.0, 20.0), INF, "no cell may be made: not known")
	JetPerf.budget_override = 10
	assert_lt(JetPerf.terrain_cap(12.0, 20.0), INF, "made")
	LandscapeTerrain.height_fn = func(_x: float, _z: float) -> float: return 0.0
	assert_eq(JetPerf.terrain_cap(12.0, 20.0), INF, "a test's own terrain: never capped")
	LandscapeTerrain.height_fn = Callable()


func test_the_old_sweep_is_kept_behind_the_switch() -> void:
	JetPerf.cap_clear()
	JetPerf.budget_override = 100000
	JetPerf.disabled = true
	var at: Vector3 = Vector3(12.0, LandscapeTerrain.ground_height(12.0, 200.0) + 300.0, 200.0)
	JetPerf.reset_counts()
	JetBombsight.predict(null, at, Vector3(0, 0, -120), 9.8, 0.02, DT, 0.25, 30.0, 1, [], true)
	var old_n: int = JetPerf.terrain
	JetPerf.disabled = false
	JetPerf.reset_counts()
	JetBombsight.predict(null, at, Vector3(0, 0, -120), 9.8, 0.02, DT, 0.25, 30.0, 1, [], true)
	assert_gt(old_n, 300, "switched off: a sample every step of the fall")
	assert_lt(JetPerf.terrain, 60, "switched on: only near the ground (%d)" % JetPerf.terrain)


# ------------------------------------------------------------------ what a frame draws

func test_the_bomb_sights_point_sits_still_on_the_drawn_jet_at_144_hz() -> void:
	_world()
	await get_tree().physics_frame
	LandscapeTerrain.height_fn = func(_x: float, _z: float) -> float: return 0.0   # (the slab: the point moves only with the jet)
	var f: JetFlight = _fly(Vector3(0, 300, 0), Vector3(0, 0, -1), 125.0)
	f.input_override = {"aim": Vector3(0, 0, -1), "throttle_set": 0.7}
	var w: JetWeapons = JetMods.find(f, &"JetWeapons") as JetWeapons
	assert_not_null(w, "the weapons module")
	if w == null:
		return
	var drawn: PackedVector3Array = PackedVector3Array()
	var raw: PackedVector3Array = PackedVector3Array()
	var jet: PackedVector3Array = PackedVector3Array()
	var t_tick: float = 0.0
	var t: float = 0.0
	f.step(DT)
	var v0: Vector3 = f.s.vel
	var b0: Basis = f.s.basis
	for i: int in 144:
		t += FRAME
		while t - t_tick >= DT:
			t_tick += DT
			f.s.vel = v0   # (held steady: the point then moves against the jet only by what the drawing does)
			f.s.basis = b0
			f.step(DT)
		f.frac_override = (t - t_tick) / DT
		f.call(&"_process", FRAME)
		var j: Vector3 = f.xf_drawn().origin
		jet.append(j)
		drawn.append(w.sight.impact_drawn() - j)
		raw.append(w.sight.impact - j)
	assert_gt(_jerk(jet), -1.0, "series made")
	var jd: float = _jerk(drawn)
	var jr: float = _jerk(raw)
	assert_lt(jd, 0.3, "the drawn point keeps its place under the drawn jet (worst step %.3f m; what is left is the point's own tick-to-tick change)" % jd)
	assert_lt(jd * 5.0, jr, "a fifth of the tick's own point's sawtooth or less (%.3f against %.3f m)" % [jd, jr])
	assert_gt(jr, 1.0, "the tick's own point jumps a tick's travel against it (%.2f m): what was fixed" % jr)
	LandscapeTerrain.height_fn = Callable()
	f.queue_free()


func test_a_falling_bomb_is_drawn_between_its_ticks() -> void:
	_world()
	await get_tree().physics_frame
	var f: JetFlight = _fly(Vector3(0, 300, 0), Vector3(0, 0, -1), 125.0)
	f.drop_bomb()
	var b: JetFlight.JetBomb = null
	for c: Node in _host.get_children():
		if c is JetFlight.JetBomb:
			b = c
	assert_not_null(b, "a bomb away")
	if b == null:
		return
	var mesh: PackedVector3Array = PackedVector3Array()
	var node: PackedVector3Array = PackedVector3Array()
	var t_tick: float = 0.0
	var t: float = 0.0
	b.step(DT)
	for i: int in 144:
		t += FRAME
		while t - t_tick >= DT:
			t_tick += DT
			b.step(DT)
		b.frac_override = (t - t_tick) / DT
		b._process(FRAME)
		mesh.append(b.get_child(0).global_position)
		node.append(b.global_position)
	assert_lt(_jerk(mesh), 0.1, "the mesh moves smoothly (%.3f m)" % _jerk(mesh))
	assert_gt(_jerk(node), 1.0, "the node itself steps on the tick (%.2f m)" % _jerk(node))
	b.queue_free()
	f.queue_free()


func test_the_lead_comes_from_the_drawn_jet() -> void:
	_world()
	await get_tree().physics_frame
	var f: JetFlight = _fly(Vector3(0, 300, 0), Vector3(0, 0, -1), 125.0)
	f.input_override = {"aim": Vector3(0, 0, -1), "throttle_set": 0.7}
	f.step(DT)
	f.step(DT)
	f.frac_override = 0.25
	f.call(&"_process", FRAME)
	assert_true(f.xf_drawn().origin.distance_to(f.xf_now().origin) > 1.0, "drawn a share of a tick back")
	assert_almost_eq(f.drawn_shift().length(), f.xf_drawn().origin.distance_to(f.s.pos), 0.001, "the shift is the drawn jet's offset")
	f.queue_free()


# ------------------------------------------------------------------ the flight-time cut-off for small things

func _box_mesh(parent: Node, size: float, end: float = 0.0) -> MeshInstance3D:
	var mi: MeshInstance3D = MeshInstance3D.new()
	var bm: BoxMesh = BoxMesh.new()
	bm.size = Vector3.ONE * size
	mi.mesh = bm
	mi.visibility_range_end = end
	parent.add_child(mi)
	return mi


func test_small_things_are_cut_in_flight_and_put_back_after() -> void:
	# T-380: the cut is off by default (jet_perf.json small_props.on) until the boarding crash is found; this test
	# switches it on for itself and puts the table back.
	var sp: Dictionary = GLData.table("jet_perf")["small_props"]
	var on_before: Variant = sp.get("on", false)
	sp["on"] = true
	JetPerf._sp_frame = -1
	var vp: SubViewport = SubViewport.new()
	vp.own_world_3d = true
	vp.size = Vector2i(320, 180)
	add_child_autofree(vp)
	var map: Node3D = Node3D.new()
	map.name = "Map"
	vp.add_child(map)
	var props: Node3D = Node3D.new()
	props.name = "Gameplay"
	map.add_child(props)
	var crate: MeshInstance3D = _box_mesh(props, 1.0)          # no cut-off of its own: drawn to the horizon before
	var bottle: MeshInstance3D = _box_mesh(props, 0.2, 25.0)   # T-334 lifts its 25 m to 1.5 px; the cut takes it to 2 px
	var shed: MeshInstance3D = _box_mesh(props, 6.0)           # not small: untouched
	var target: Node3D = Node3D.new()
	target.add_to_group(JetTargets.GROUP)
	props.add_child(target)
	var target_part: MeshInstance3D = _box_mesh(target, 1.0)   # what the pilot fights: untouched
	var lamp: MeshInstance3D = _box_mesh(props, 0.4)
	lamp.add_to_group(&"airfield_glow")                         # drawn at any distance on purpose: untouched
	var ground: Camera3D = Camera3D.new()
	map.add_child(ground)
	var holder: Node3D = Node3D.new()
	map.add_child(holder)
	var jet: JetCamera = JetCamera.new()
	holder.add_child(jet)
	ground.make_current()
	var fv: FlightView = FlightView.attach(map)
	fv.set_process(false)
	jet.make_current()
	fv._process(0.016)
	assert_true(fv.active, "the profile is on")
	var want: float = maxf(float(GLData.table("jet_perf")["small_props"]["floor_m"]), 1.0 * JetPerf.small_reach(jet.fov))
	assert_almost_eq(crate.visibility_range_end, want, 0.5, "a 1 m crate is drawn only while it is a few pixels (%.0f m)" % want)
	var b_want: float = maxf(float(GLData.table("jet_perf")["small_props"]["floor_m"]), 0.2 * JetPerf.small_reach(jet.fov))
	assert_almost_eq(bottle.visibility_range_end, b_want, 0.5, "a plain cut-off: to where it is 2 px (%.0f m)" % b_want)
	assert_eq(shed.visibility_range_end, 0.0, "a 6 m shed is not small")
	assert_eq(target_part.visibility_range_end, 0.0, "a jet target keeps its range")
	assert_eq(lamp.visibility_range_end, 0.0, "an airfield lamp keeps its (none)")
	assert_eq(fv.small_cut, 2, "two things cut")
	ground.make_current()
	fv._process(0.016)
	assert_false(fv.active, "landed: the profile is off")
	assert_eq(crate.visibility_range_end, 0.0, "landed: the crate's value is back")
	assert_eq(bottle.visibility_range_end, 25.0, "and the bottle's")
	JetPerf.disabled = true
	jet.make_current()
	fv._process(0.016)
	assert_eq(crate.visibility_range_end, 0.0, "the switch off (JetPerf.disabled): nothing is cut")
	assert_eq(fv.small_cut, 0, "none")
	ground.make_current()
	fv._process(0.016)
	JetPerf.disabled = false


# ------------------------------------------------------------------ the bomb sight's rate
	sp["on"] = on_before
	JetPerf._sp_frame = -1


func test_the_carried_point_is_where_the_bomb_lands() -> void:
	_world()
	await get_tree().physics_frame
	var worst: float = 0.0
	var drops: int = 0
	# a climbing turn, a diving turn, level: the bomb let go on a carried tick lands where the mark was
	for case: Array in [[Vector3(0.6, 0.25, -1.0), 110.0], [Vector3(-0.7, -0.3, -1.0), 125.0], [Vector3(0.0, 0.0, -1.0), 90.0]]:
		var f: JetFlight = _fly(Vector3(0, 260, 0), Vector3(0, 0, -1), float(case[1]))
		f.input_override = {"aim": (case[0] as Vector3).normalized(), "throttle_set": 0.9}
		var w: JetWeapons = JetMods.find(f, &"JetWeapons") as JetWeapons
		if w == null:
			fail_test("the weapons module")
			return
		w.sight.view_on = false
		var full_before: int = w.sight.predictions
		var ticks: int = 0
		for drop_at: int in [39, 68, 101]:   # (carried ticks at 10 Hz: 2, 1 and 4 after a full prediction; past gap_s)
			while ticks < drop_at:
				f.step(DT)
				ticks += 1
			assert_true(w.sight._since > 0, "tick %d: a carried point (not a full prediction)" % ticks)
			var mark: Vector3 = w.sight.impact
			var exact: Array = JetBombsight.predict_for(f, w.sight.bc, w.sight.bombs_c)
			f.drop_bomb()
			var b: JetFlight.JetBomb = null
			for c: Node in _host.get_children():
				if c is JetFlight.JetBomb and not c.is_queued_for_deletion() and (c as JetFlight.JetBomb).burst_at == Vector3.INF:
					b = c
			if b == null:
				fail_test("the bomb is away")
				return
			var t: float = 0.0
			while b.burst_at == Vector3.INF and t < 30.0:
				b.step(DT)
				t += DT
			var err: float = b.burst_at.distance_to(mark)
			worst = maxf(worst, err)
			drops += 1
			assert_lt(err, 3.0, "case %s, tick %d: the burst within 3 m of the mark (%.2f m; the full prediction there %.2f m)" % [str(case[0]), ticks, err, b.burst_at.distance_to(exact[0])])
			b.queue_free()
		assert_lt(w.sight.predictions - full_before, ticks / 2, "full predictions at the lower rate (%d in %d ticks)" % [w.sight.predictions - full_before, ticks])
		f.queue_free()
	gut.p("carried bomb point: %d drops, worst %.2f m from the burst" % [drops, worst])


func test_the_bomb_view_predicts_every_tick() -> void:
	_world()
	await get_tree().physics_frame
	var f: JetFlight = _fly(Vector3(0, 260, 0), Vector3(0, 0, -1), 110.0)
	f.input_override = {"aim": Vector3(0, 0, -1), "throttle_set": 0.8}
	var w: JetWeapons = JetMods.find(f, &"JetWeapons") as JetWeapons
	w.sight.view_on = true
	var n0: int = w.sight.predictions
	for i: int in 20:
		f.step(DT)
	assert_eq(w.sight.predictions - n0, 20, "the view open: a full prediction every tick")
	w.sight.view_on = false
	f.bombs = 0
	n0 = w.sight.predictions
	for i: int in 20:
		f.step(DT)
	assert_eq(w.sight.predictions - n0, 0, "no bombs aboard: none at all")
	assert_false(w.sight.impact.is_finite(), "and no point")
	f.queue_free()
