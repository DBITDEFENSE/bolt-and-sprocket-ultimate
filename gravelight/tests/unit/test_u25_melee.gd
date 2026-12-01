extends GutTest
## UPDATE 25 section 6 (T-355): the knife's lunge (CloseQuarters.lunge_plan, Player.lunge_toward), its target pick
## (range, cone, line of sight, a held body), the view magnetism, the Classic numbers kept and Heavy's overlay, the
## knife-upgrade hook. A world of its own (SubViewport, own_world_3d).

const PID: int = 1

var _vp: SubViewport
var _host: Node3D
var _spawn: ZombieSpawn


func before_each() -> void:
	GLSettings.values["gore"] = "off"
	GameState.player_ids = [PID]
	Economy.reset([PID])
	_vp = SubViewport.new()
	_vp.own_world_3d = true
	_vp.size = Vector2i(8, 8)
	_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child_autofree(_vp)
	_host = Node3D.new()
	_vp.add_child(_host)
	_spawn = ZombieSpawn.new()
	_spawn.kind = &"ground"
	_host.add_child(_spawn)


func after_each() -> void:
	GLFeel.reset()


func _box(a: Vector3, b: Vector3) -> StaticBody3D:
	var body: StaticBody3D = StaticBody3D.new()
	var cs: CollisionShape3D = CollisionShape3D.new()
	var bs: BoxShape3D = BoxShape3D.new()
	bs.size = (b - a).abs()
	cs.shape = bs
	body.add_child(cs)
	_host.add_child(body)
	body.global_position = (a + b) * 0.5
	return body


func _zombie(at: Vector3) -> Zombie:
	var z: Zombie = Zombie.new()
	_host.add_child(z)
	z.activate({"enemy_id": "ganger", "tier": "walk", "health": 400.0, "variant": "soldier"}, _spawn, null)
	z.set_physics_process(false)
	z.global_position = at
	z._enter(Zombie.State.CHASE)
	return z


func test_the_lunge_covers_its_distance_exactly_at_30_60_and_144_hz() -> void:
	for hz: float in [30.0, 60.0, 144.0]:
		var dt: float = 1.0 / hz
		for dist: float in [2.5, 2.1, 1.0]:
			var plan: Vector2 = CloseQuarters.lunge_plan(dist, 0.15, dt)
			assert_almost_eq(CloseQuarters.lunge_covered(plan, dt), dist, 0.0005, "%.1f m at %d Hz" % [dist, int(hz)])
	# what the old code did (a fixed 0.15 s timer and dist / 0.15): 2.78 m at 30 Hz
	assert_almost_eq(CloseQuarters.lunge_covered(Vector2(0.15, 2.5 / 0.15), 1.0 / 30.0), 2.78, 0.01, "the bug the plan fixes")


func test_the_player_lunge_uses_the_plan_and_starts_no_magnet_in_classic() -> void:
	var p: Player = Player.new()
	p.bot_driven = true
	_host.add_child(p)
	await get_tree().physics_frame
	p.lunge_toward(p.global_position + Vector3(0, 0, -3), 2.5)
	var dt: float = p.get_physics_process_delta_time()
	assert_almost_eq(CloseQuarters.lunge_covered(Vector2(p._lunge_t, p._lunge_vel.length()), dt), 2.5, 0.001)
	assert_lt(CloseQuarters.state_of(p).magnet_t, 0.0, "Classic: no view magnetism")
	p.queue_free()


func test_classic_keeps_the_old_literals_and_heavy_shortens_the_lunge() -> void:
	var K: Dictionary = CloseQuarters.knife()
	assert_eq(float(K["lunge_cone_deg"]), 40.0)
	assert_eq(float(K["lunge_min_gap_mult"]), 0.8)
	assert_eq(float(K["lunge_stop_m"]), 0.9)
	assert_eq(float(K["lunge_seconds"]), 0.15)
	assert_eq(float(K["strike_delay_s"]), 0.13)
	assert_eq(float(K["strike_reach_pad_m"]), 0.4)
	assert_eq(float(K["strike_slack_m"]), 0.3)
	assert_eq(float(K["strike_max_dy_m"]), 1.6)
	assert_false(bool(K["magnet"]["enabled"]))
	assert_false(bool(K["needs_line_of_sight"]))
	var row: Dictionary = GLData.table("weapons")["melee"]["trench_knife"]
	assert_eq(WeaponHolder._knife_cap(float(row["lunge_range"]), K, "lunge_range_cap_m"), 3.5, "Classic: the knife's own 3.5 m")
	assert_eq(float(row["damage"]), 150.0, "the knife's damage is kept (one hit in round 1)")
	assert_true(GLFeel.apply_preset("heavy"))
	assert_eq(WeaponHolder._knife_cap(float(row["lunge_range"]), K, "lunge_range_cap_m"), 3.0, "Heavy: 3.0 m eye to chest")
	assert_eq(WeaponHolder._knife_cap(float(row["lunge_distance"]), K, "lunge_distance_cap_m"), 2.1, "Heavy: about 2 m of travel")
	assert_true(bool(K["magnet"]["enabled"]))
	assert_true(bool(K["needs_line_of_sight"]))
	assert_eq(float(row["damage"]), 150.0, "Heavy keeps the damage")


func test_pick_target_range_cone_line_of_sight_and_held_bodies() -> void:
	_box(Vector3(-20, -1, -20), Vector3(20, 0, 20))
	var near: Zombie = _zombie(Vector3(0, 0, -2.0))
	var far: Zombie = _zombie(Vector3(0, 0, -6.0))
	var side: Zombie = _zombie(Vector3(3.0, 0, -0.5))
	await get_tree().physics_frame
	var eye: Vector3 = Vector3(0, 1.6, 0)
	var zs: Array = [near, far, side]
	assert_eq(CloseQuarters.pick_target(zs, eye, Vector3.FORWARD, 3.5, 40.0), near, "the nearest in range and cone")
	assert_null(CloseQuarters.pick_target([far, side], eye, Vector3.FORWARD, 3.5, 40.0), "out of range / out of the cone")
	near._enter(Zombie.State.HELD)
	assert_null(CloseQuarters.pick_target([near], eye, Vector3.FORWARD, 3.5, 40.0), "a held body is nobody's target")
	near._enter(Zombie.State.CHASE)
	_box(Vector3(-1, 0, -1.2), Vector3(1, 3, -1.0))   # a wall between
	await get_tree().physics_frame
	var space: PhysicsDirectSpaceState3D = _host.get_world_3d().direct_space_state
	assert_eq(CloseQuarters.pick_target([near], eye, Vector3.FORWARD, 3.5, 40.0), near, "no line test: as before")
	assert_null(CloseQuarters.pick_target([near], eye, Vector3.FORWARD, 3.5, 40.0, space), "with the line test the wall hides it")


func test_the_view_magnetism_adds_up_to_the_capped_turn_at_any_rate() -> void:
	for hz: float in [30.0, 60.0, 144.0]:
		var dt: float = 1.0 / hz
		var t: float = 0.0
		var sum: float = 0.0
		while t < 0.12:
			var t1: float = minf(t + dt, 0.12)
			sum += CloseQuarters.magnet_k(t1, 0.12) - CloseQuarters.magnet_k(t, 0.12)
			t = t1
		assert_almost_eq(sum, 1.0, 0.00001, "%d Hz" % int(hz))
	var turn: Vector2 = CloseQuarters.magnet_turn(Basis.IDENTITY, Vector3.ZERO, Vector3(-3, 0, -1))
	assert_almost_eq(turn.x, deg_to_rad(10.0), 0.0001, "capped at max_turn_deg, toward the target (left = +yaw)")
	var small: Vector2 = CloseQuarters.magnet_turn(Basis.IDENTITY, Vector3.ZERO, Vector3(0.1, 0, -2))
	assert_lt(small.x, 0.0, "to the right: -yaw")
	assert_gt(small.x, deg_to_rad(-10.0))


func test_the_knife_upgrade_hook() -> void:
	assert_eq(CloseQuarters.best_melee(["trench_knife"]), &"trench_knife")
	assert_eq(CloseQuarters.best_melee(["trench_knife", "etool"]), &"etool", "the E-Tool is later in the order")
	assert_eq(CloseQuarters.best_melee(["trench_knife", "bayonet"]), &"trench_knife", "no bayonet while it is switched off (no model)")
	assert_eq(CloseQuarters.best_melee(["coal_shovel"]), &"", "not in the order")
	assert_false(bool(GLData.table("melee")["upgrade"]["bayonet"]["enabled"]))
