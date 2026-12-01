extends Node
## T-354: what the brass costs a frame, headless (UPDATE 25 section 9 asks for it separately). Two ways to move 64
## casings, measured the same way: the pool (CasingPool: a swept ray per live casing per 1/60 s step, MultiMesh draw
## not measured here) and the same number of RigidBody3D with a box shape and continuous collision (the engine's
## physics time per tick). Scenarios: 0, 16 and 64 casings live and in flight, 64 lying still, on the high profile
## (cap 64), Low (24) and the web profile (16).
##   godot --headless --audio-driver Dummy --fixed-fps 60 --path . res://gravelight/tools_src/bench_casings.tscn
## Prints one `[bench]` line per scenario (mean and p95 of the milliseconds per 60 Hz frame) and a `[bench-summary]`.

const FRAMES: int = 180
const BATCH: int = 64

var _pool: CasingPool
var _world: Node3D
var _out: PackedStringArray = []


func _ready() -> void:
	AudioServer.set_bus_mute(0, true)
	seed(354)
	_run.call_deferred()


func _frames(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


func _make_floor() -> void:
	var body: StaticBody3D = StaticBody3D.new()
	body.collision_layer = 1
	var cs: CollisionShape3D = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()
	box.size = Vector3(80.0, 2.0, 80.0)
	cs.shape = box
	body.add_child(cs)
	body.position = Vector3(0, -1.0, 0)
	_world.add_child(body)


func _stats(ms: PackedFloat64Array) -> String:
	var s: PackedFloat64Array = ms.duplicate()
	s.sort()
	var sum: float = 0.0
	for v: float in s:
		sum += v
	return "mean %.3f ms  p95 %.3f ms  max %.3f ms" % [sum / maxf(1.0, float(s.size())), s[int(float(s.size()) * 0.95)], s[s.size() - 1]]


func _throw(n: int, rng: RandomNumberGenerator) -> void:
	for i: int in n:
		var p: Vector3 = Vector3(rng.randf_range(-3, 3), rng.randf_range(0.8, 1.4), rng.randf_range(-3, 3))
		var v: Vector3 = Vector3(rng.randf_range(-1, 3), rng.randf_range(1.0, 2.5), rng.randf_range(-1, 1))
		_pool.eject("9mm" if i % 3 != 0 else "3006", p, v, Basis.IDENTITY)


func _pool_scenario(name: String, quality: String, compat: int, flying: int, rest: bool) -> void:
	GLSettings.values["vfx_quality"] = quality
	GLSettings.compat_override = compat
	_pool.clear_all()
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 1
	var times: PackedFloat64Array = PackedFloat64Array()
	if rest:   # throw a full pool and let it all come to rest (5 s) before measuring
		_throw(64, rng)
		for i: int in 300:
			_pool.advance(1.0 / 60.0)
	var flying_sum: int = 0
	for f: int in FRAMES:
		if not rest and flying > 0:   # keep `flying` casings in the air: replace each one that lands
			var need: int = flying - _pool.flying_count()
			if need > 0:
				_throw(need, rng)
		var t0: int = Time.get_ticks_usec()
		_pool.advance(1.0 / 60.0)
		times.append(float(Time.get_ticks_usec() - t0) / 1000.0)
		flying_sum += _pool.flying_count()
		await get_tree().physics_frame
	_out.append("[bench] pool %-30s in flight %4.1f live %2d lying %2d cap %2d  %s" % [name, float(flying_sum) / float(FRAMES), _pool.live_count(), _pool.lying_count(), _pool.cap(), _stats(times)])
	print(_out[-1])


func _frame_ms(frames: int) -> PackedFloat64Array:
	var out: PackedFloat64Array = PackedFloat64Array()
	var prev: int = Time.get_ticks_usec()
	for f: int in frames:
		await get_tree().physics_frame
		var now: int = Time.get_ticks_usec()
		out.append(float(now - prev) / 1000.0)
		prev = now
	return out


func _mean(a: PackedFloat64Array) -> float:
	var s: float = 0.0
	for v: float in a:
		s += v
	return s / maxf(1.0, float(a.size()))


func _rigid_scenario(n: int) -> void:
	await _frames(30)
	var base: float = _mean(await _frame_ms(120))
	var bodies: Array[RigidBody3D] = []
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 1
	var mat: PhysicsMaterial = PhysicsMaterial.new()
	mat.bounce = 0.4
	mat.friction = 0.6
	for i: int in n:
		var rb: RigidBody3D = RigidBody3D.new()
		rb.collision_layer = 0
		rb.collision_mask = 1
		rb.mass = 0.01
		rb.continuous_cd = true
		rb.physics_material_override = mat
		var cs: CollisionShape3D = CollisionShape3D.new()
		var box: BoxShape3D = BoxShape3D.new()
		box.size = Vector3(0.012, 0.012, 0.06)
		cs.shape = box
		rb.add_child(cs)
		rb.position = Vector3(rng.randf_range(-3, 3), rng.randf_range(0.8, 1.4), rng.randf_range(-3, 3))
		_world.add_child(rb)
		rb.linear_velocity = Vector3(rng.randf_range(-1, 3), rng.randf_range(1.0, 2.5), rng.randf_range(-1, 1))
		rb.angular_velocity = Vector3(rng.randf_range(-20, 20), rng.randf_range(-6, 6), rng.randf_range(-25, 25))
		bodies.append(rb)
	var active: float = _mean(await _frame_ms(60))   # the first second: in flight, bouncing
	await _frames(300)
	var asleep: float = _mean(await _frame_ms(120))
	var sleeping: int = 0
	for rb: RigidBody3D in bodies:
		sleeping += 1 if rb.sleeping else 0
		rb.queue_free()
	_out.append("[bench] rigid %2d RigidBody3D  empty frame %.3f ms, first second +%.3f ms, at rest (%d asleep) +%.3f ms" % [n, base, active - base, sleeping, asleep - base])
	print(_out[-1])
	await _frames(5)


func _run() -> void:
	_world = Node3D.new()
	get_tree().root.add_child(_world)
	_make_floor()
	_pool = CasingPool.new()
	_pool.setup(GLData.table("gunfeel")["brass"])
	_world.add_child(_pool)
	_pool.set_process(false)   # after entering the tree (a script with _process turns it back on at ready)
	await _frames(5)
	print("[bench] frame budget at 60 FPS: 16.667 ms")
	await _pool_scenario("0 live (high)", "high", 0, 0, false)
	await _pool_scenario("16 in flight (high)", "high", 0, 16, false)
	await _pool_scenario("64 in flight (high)", "high", 0, 64, false)
	await _pool_scenario("64 lying (high)", "high", 0, 0, true)
	await _pool_scenario("24 in flight (low)", "low", 0, 24, false)
	await _pool_scenario("24 lying (low)", "low", 0, 0, true)
	await _pool_scenario("16 in flight (web)", "high", 1, 16, false)
	await _pool_scenario("16 lying (web)", "high", 1, 0, true)
	await _rigid_scenario(16)
	await _rigid_scenario(64)
	GLSettings.compat_override = 0
	print("[bench-summary] done, %d lines" % _out.size())
	get_tree().quit(0)
