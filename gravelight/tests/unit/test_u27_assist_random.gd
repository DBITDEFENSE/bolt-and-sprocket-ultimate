extends GutTest
## UPDATE 27 (T-363): Easy under a seeded random stick. Several seeds, five simulated minutes each, stepped by hand
## (JetFlight.manual) in a world of its own (a SubViewport, a 4 km flat floor, the stand-in airframe and its strip):
## every second or so the "pilot" does something else at random (moves the mouse, works the pad's stick, points
## anywhere at all including straight down, lets go, works the throttle keys). Easy must never crash, never stall,
## never pull past its 5 G or the critical angle, keep off the ground (the floor; the approach's glide floor near the
## strip) and never get further out than UPDATE 23's hard turn allows. A landing (it can find the strip by chance) or
## a stop puts it back in the air and the run goes on. Fuel is topped up each minute (its endurance is tested on its
## own in test_u27_assist).

const DT: float = 1.0 / 60.0
const PID: int = 1
const SEEDS: Array[int] = [3631, 3632, 3633, 3634, 3635]
const MINUTES: float = 5.0
const START: Vector3 = Vector3(12, 0, 700)

var _vp: SubViewport
var _host: Node3D
var _p: Player
var _af: JetStandIn
var _keep: Variant
var _ended: Array = []


func before_each() -> void:
	_keep = GLSettings.values.get("jet_assist_level")
	GLSettings.values["jet_assist_level"] = "easy"
	GLSettings.values["gore"] = "off"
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
	_p.bot_driven = true
	_host.add_child(_p)
	_af = JetStandIn.new()
	_host.add_child(_af)
	_af.global_position = START
	_af.strip = {"center": START + Vector3(0, 0, -170), "dir": Vector3(0, 0, -1), "length": 340.0, "width": 30.0}
	await get_tree().physics_frame


func after_each() -> void:
	GLSettings.values["jet_assist_level"] = _keep


func _airborne(f: JetFlight, rng: RandomNumberGenerator) -> void:
	var fwd: Vector3 = Vector3.FORWARD.rotated(Vector3.UP, rng.randf_range(-PI, PI))
	f.phase = JetFlight.Phase.AIR
	f.chocked = false
	f.s.on_ground = false
	f.s.pos = Vector3(rng.randf_range(-300, 300), rng.randf_range(120, 400), rng.randf_range(-300, 300))
	f.s.basis = Basis.looking_at(fwd, Vector3.UP)
	f.s.gear_down = false
	f.s.gear_pos = 0.0
	f.s.flap_detent = 0
	f.s.flap_pos = 0.0
	FlightModel.trim_level(f.s, 80.0, f.fm)
	f.s.throttle = 0.6
	var n: float = f.fm.idle_n + (1.0 - f.fm.idle_n) * 0.6
	f.s.eng_n = [n, n]
	f.aim_dir = fwd
	f.easy.takeoff = false
	f.easy.approach = false
	f.easy.holding = false
	f.easy.started = true
	f.easy.set_speed = 80.0


## A new random input and how long it lasts.
func _pick(rng: RandomNumberGenerator) -> Array:
	var dur: float = rng.randf_range(0.4, 3.0)
	var thr: float = [-1.0, 0.0, 0.0, 1.0][rng.randi_range(0, 3)]
	var inp: Dictionary = {"throttle": thr}
	match rng.randi_range(0, 4):
		0:   # the mouse, a steady sweep (radians a tick)
			inp["point"] = Vector2(rng.randf_range(-2.0, 2.0), rng.randf_range(-1.0, 1.0)) * DT
		1:   # the pad's stick
			inp["stick"] = Vector2(rng.randf_range(-1.0, 1.0), rng.randf_range(-1.0, 1.0))
		2:   # points anywhere at all, straight down included
			var d: Vector3 = Vector3(rng.randf_range(-1, 1), rng.randf_range(-1, 1), rng.randf_range(-1, 1))
			if rng.randf() < 0.4:
				d = Vector3(rng.randf_range(-0.1, 0.1), -1.0, rng.randf_range(-0.1, 0.1))
			inp["aim"] = d.normalized() if d.length() > 0.05 else Vector3.DOWN
		_:   # hands off
			pass
	return [inp, dur]


func test_easy_survives_a_random_stick() -> void:
	var report: PackedStringArray = []
	for sd: int in SEEDS:
		var rng: RandomNumberGenerator = RandomNumberGenerator.new()
		rng.seed = sd
		var f: JetFlight = JetFlight.spawn_local(_p, _af, null)
		f.manual = true
		f.demons_enabled = false
		_ended.clear()
		f.ended.connect(func(l: bool) -> void: _ended.append(l))
		_airborne(f, rng)
		var bc: Dictionary = GLData.table("jet")["bounds"]
		var c: Vector2 = Vector2(float(bc["center"][0]), float(bc["center"][1]))
		# (past turn_m UPDATE 23's hard turn brings it back on every level: the furthest it may get is turn_m plus that
		# turn's radius at the instructor's G and the fastest Easy lets it go before the airbrake opens)
		var vmax: float = f.easy.n("band_max", 105.0) + f.easy.n("airbrake_over", 15.0)
		var gm: float = float(f._ic["g_max"])
		var limit_r: float = float(bc["turn_m"]) + vmax * vmax / (f.fm.g * sqrt(gm * gm - 1.0))
		var crit: float = f.fm.alpha_crit
		var worst_stall: float = 0.0
		var max_g: float = 0.0
		var max_aoa: float = 0.0
		var far: float = 0.0
		var low: float = INF
		var landings: int = 0
		var crashed: bool = false
		var inp: Dictionary = {}
		var left: float = 0.0
		var n: int = int(MINUTES * 60.0 / DT)
		var i: int = 0
		while i < n and not crashed:
			await get_tree().physics_frame
			for k: int in 60:
				if i >= n:
					break
				if left <= 0.0:
					var pk: Array = _pick(rng)
					inp = pk[0]
					left = pk[1]
				left -= DT
				f.input_override = inp
				f.step(DT)
				i += 1
				if not is_instance_valid(f) or f.phase == JetFlight.Phase.DONE:
					crashed = _ended.is_empty() or not bool(_ended[-1])
					if crashed:
						break
					# (landed and stopped: a new flight)
					if is_instance_valid(f):
						f.queue_free()
					f = JetFlight.spawn_local(_p, _af, null)
					f.manual = true
					f.demons_enabled = false
					f.ended.connect(func(l: bool) -> void: _ended.append(l))
				if f.phase != JetFlight.Phase.AIR:
					# a landing (or a touch on the strip): back in the air, on with the run
					landings += 1
					_ended.clear()
					_airborne(f, rng)
					continue
				if i % int(60.0 / DT) == 0:
					f.s.fuel = float((GLData.table("jet")["fuel"] as Dictionary)["max"])
				worst_stall = maxf(worst_stall, f.s.stall)
				max_g = maxf(max_g, f.s.g_load)
				max_aoa = maxf(max_aoa, f.s.aoa)
				far = maxf(far, Vector2(f.s.pos.x - c.x, f.s.pos.z - c.y).length())
				if not f.easy.approach:
					low = minf(low, f.agl)
		var line: String = "seed %d: %.1f min, crashed %s, stall %.2f, %.1f G, %.1f deg AoA (crit %.1f), furthest %.0f m (limit %.0f), lowest %.0f m off the approach, %d back in the air" % [
			sd, float(i) * DT / 60.0, str(crashed), worst_stall, max_g, max_aoa, crit, far, limit_r, low, landings]
		report.append(line)
		gut.p(line)
		assert_false(crashed, "seed %d: no crash" % sd)
		assert_gte(float(i) * DT, MINUTES * 60.0 - 0.1, "seed %d: the whole five minutes" % sd)
		assert_lt(worst_stall, 0.25, "seed %d: never stalled (%.2f)" % [sd, worst_stall])
		assert_lt(max_g, 5.3, "seed %d: 5 G at most (%.1f)" % [sd, max_g])
		assert_lt(max_aoa, crit, "seed %d: under the critical angle (%.1f of %.1f)" % [sd, max_aoa, crit])
		assert_lt(far, limit_r, "seed %d: never further out than the hard turn allows (%.0f of %.0f m)" % [sd, far, limit_r])
		assert_gt(low, 15.0, "seed %d: kept off the ground away from the strip (%.0f m)" % [sd, low])
		if is_instance_valid(f):
			f.queue_free()
		await get_tree().physics_frame
	print("[t363] random stick: " + " | ".join(report))
