extends GutTest
## T-410: the Krad (Motorcycle, MotorcycleRules, data/gravelight/motorcycle.json, MotorcycleMesh) as logic: it is
## clearly faster than the horse's gallop, the throttle, the brake, the boost and the roll back answer as asked, it
## cannot turn standing and turns wider the faster it goes, it leans into a turn, the rider's hands go to the bars at
## speed and the speed opens the cone, riding into a zombie needs speed and has a cooldown, it stands only in its open
## zones, bots never get on, a machine left alone goes back to its stand only with nobody near, Map 0's row is well
## formed and clear of the bots' routes, the model builds with its parts, and a bare machine in a test world drives,
## turns, leans, spins its wheels and lights its lamp only while ridden.

func _ride() -> Dictionary:
	return MotorcycleRules.block("ride")


func _run(speed0: float, throttle: float, boost: bool, seconds: float) -> float:
	var s: float = speed0
	for i: int in int(seconds * 60.0):
		s = MotorcycleRules.speed_step(s, throttle, boost, 1.0 / 60.0, _ride())
	return s


func test_the_table_is_there_and_faster_than_the_horse() -> void:
	var r: Dictionary = _ride()
	assert_false(r.is_empty(), "motorcycle.json has a ride block")
	var gallop: float = float(HorseRules.block("ride").get("gallop_speed", 9.5))
	assert_gt(float(r["top_speed"]), gallop * 1.4, "its top speed (%.1f) is well past the horse's gallop (%.1f)" % [float(r["top_speed"]), gallop])
	assert_gt(float(r["boost_speed"]), float(r["top_speed"]), "the boost is faster still")
	for key: String in ["fire", "trample", "crash", "park", "bounds", "body", "light", "sounds"]:
		assert_false(MotorcycleRules.block(key).is_empty(), "block %s" % key)
	for key2: String in ["engine", "start", "stop", "crash"]:
		assert_true(AudioDirector.has_sound(str(MotorcycleRules.block("sounds")[key2])), "the %s sound is in the bank" % key2)


func test_throttle_boost_brake_and_roll_back() -> void:
	var r: Dictionary = _ride()
	var top: float = float(r["top_speed"])
	var boost: float = float(r["boost_speed"])
	var s3: float = _run(0.0, 1.0, false, 3.0)
	assert_gt(s3, top * 0.75, "three seconds of throttle: most of the top speed (%.1f)" % s3)
	assert_almost_eq(_run(0.0, 1.0, false, 10.0), top, 0.01, "held on it settles at the top speed")
	assert_almost_eq(_run(0.0, 1.0, true, 10.0), boost, 0.01, "with the boost at the boost speed")
	assert_gt(_run(0.0, 1.0, true, 2.0), _run(0.0, 1.0, false, 2.0), "the boost pulls harder")
	var let_go: float = _run(boost, 1.0, false, 1.0)
	assert_true(let_go < boost and let_go > top, "the boost let go: it eases down toward the top speed (%.1f)" % let_go)
	assert_lt(_run(top, -1.0, false, top / float(r["brake"]) + 0.05), 0.5, "back brakes it to a stop in about a second")
	var coast: float = _run(top, 0.0, false, 1.0)
	assert_true(coast < top and coast > top * 0.6, "nothing held: it coasts down slowly (%.1f)" % coast)
	var back: float = _run(0.0, -1.0, false, 3.0)
	assert_almost_eq(back, -float(r["back_speed"]), 0.01, "back held at a stand rolls it back")
	assert_gt(_run(-2.0, 1.0, false, 0.5), -2.0, "forward while rolling back brakes first")


func test_a_wheels_turn() -> void:
	var r: Dictionary = _ride()
	assert_eq(MotorcycleRules.turn_rate(0.0, r), 0.0, "it cannot turn standing still")
	var slow: float = MotorcycleRules.turn_rate(3.0, r)
	assert_gt(slow, 0.5, "at walking pace it turns (%.2f rad/s)" % slow)
	assert_gte(3.0 / slow, float(r["min_radius"]) - 0.01, "never tighter than its smallest circle")
	var fast: float = MotorcycleRules.turn_rate(float(r["boost_speed"]), r)
	var radius_fast: float = float(r["boost_speed"]) / fast
	assert_true(radius_fast > 10.0 and radius_fast < 25.0, "flat out it turns wide, not like a tank (radius %.1f m)" % radius_fast)
	assert_gt(MotorcycleRules.turn_rate(8.0, r), fast, "it turns quicker in the middle of its range than flat out")
	assert_almost_eq(MotorcycleRules.turn_speed_cap(0.0, r), float(r["boost_speed"]), 0.001, "straight: no cap")
	assert_almost_eq(MotorcycleRules.turn_speed_cap(1.0, r), float(r["turn_top_speed"]), 0.001, "bars hard over: turn_top_speed")
	var st: float = 0.0
	for i: int in 30:
		st = MotorcycleRules.steer_step(st, 1.0, 1.0 / 60.0, r)
	assert_gt(st, 0.95, "the bars answer within half a second (%.2f)" % st)


func test_it_leans_into_the_turn() -> void:
	var r: Dictionary = _ride()
	assert_eq(MotorcycleRules.lean_for(12.0, 0.0, r), 0.0, "straight: upright")
	assert_gt(MotorcycleRules.lean_for(12.0, 0.8, r), 0.3, "a right turn at speed leans it right")
	assert_lt(MotorcycleRules.lean_for(12.0, -0.8, r), -0.3, "a left turn leans it left")
	assert_almost_eq(MotorcycleRules.lean_for(19.0, 3.0, r), deg_to_rad(float(r["max_lean_deg"])), 0.001, "never past max_lean_deg")
	assert_lt(absf(MotorcycleRules.lean_for(2.0, 0.6, r)), deg_to_rad(10.0), "slow, it hardly leans")
	assert_gt(absf(MotorcycleRules.fork_angle(1.0, 1.0, r)), absf(MotorcycleRules.fork_angle(1.0, 15.0, r)) * 3.0, "the front wheel turns far at walking pace, a little at speed")


func test_the_riders_gun() -> void:
	var f: Dictionary = MotorcycleRules.block("fire")
	var r: Dictionary = _ride()
	assert_false(MotorcycleRules.on_bars(3.0, false, 99.0, f), "slow: the gun is up")
	assert_true(MotorcycleRules.on_bars(12.0, false, 99.0, f), "fast, the weapon idle: the hands are on the bars")
	assert_false(MotorcycleRules.on_bars(12.0, true, 0.0, f), "fast, the weapon wanted: the gun comes up")
	assert_false(MotorcycleRules.on_bars(12.0, false, float(f["bars_after_s"]) - 0.1, f), "and stays up a moment after")
	assert_eq(MotorcycleRules.fire_spread(2.0, 0.0, f, r), 0.0, "calm: nothing added to the cone")
	assert_almost_eq(MotorcycleRules.fire_spread(float(r["boost_speed"]), 0.0, f, r), float(f["spread_deg"]), 0.001, "flat out: spread_deg")
	assert_almost_eq(MotorcycleRules.fire_spread(float(r["boost_speed"]), 1.0, f, r), float(f["spread_deg"]) * float(f["spread_ads_mult"]), 0.001, "down the sights: less")
	assert_gt(MotorcycleRules.shake(15.0, 0.0, f, r), MotorcycleRules.shake(5.0, 0.0, f, r), "the road shakes the view more the faster")


func test_riding_into_the_dead() -> void:
	var t: Dictionary = MotorcycleRules.block("trample")
	var r: Dictionary = _ride()
	assert_true(MotorcycleRules.trample(float(t["speed_min"]) - 0.5, 0.0, t, r).is_empty(), "too slow: nothing")
	assert_true(MotorcycleRules.trample(15.0, 0.2, t, r).is_empty(), "cooling down: nothing")
	var lo: Dictionary = MotorcycleRules.trample(float(t["speed_min"]), 0.0, t, r)
	var hi: Dictionary = MotorcycleRules.trample(float(r["boost_speed"]), 0.0, t, r)
	assert_almost_eq(float(lo["damage"]), float(t["damage"]), 0.01, "at speed_min: damage")
	assert_almost_eq(float(hi["damage"]), float(t["damage_fast"]), 0.01, "flat out: damage_fast")
	assert_false(bool(lo["lethal"]))
	assert_true(bool(hi["lethal"]))
	assert_true(float(MotorcycleRules.trample(3.0, 0.0, t, r)["damage"]) < 25.0)
	assert_true(float(hi["slow"]) > 0.0 and float(hi["slow"]) < 0.5, "it costs some of its speed")
	assert_false(MotorcycleRules.trample(-15.0, 0.0, t, r).is_empty(), "rolling back fast counts too (its speed, not its sign)")


func test_where_it_may_be_ridden() -> void:
	var b: Dictionary = MotorcycleRules.block("bounds")
	assert_true(MotorcycleRules.may_stand(&"GROUNDS", true, 0.0, 0.0, ["GROUNDS"], b), "its zone, open")
	assert_false(MotorcycleRules.may_stand(&"GROUNDS", false, 0.0, 0.0, ["GROUNDS"], b), "its zone shut: no")
	assert_false(MotorcycleRules.may_stand(&"YARD", true, 0.0, 0.0, ["GROUNDS"], b), "the yard: not its zone")
	assert_false(MotorcycleRules.may_stand(&"", true, 0.0, 0.0, ["GROUNDS"], b), "no zone (off the map, a house): no")
	assert_false(MotorcycleRules.may_stand(&"GROUNDS", true, 1.5, 0.0, ["GROUNDS"], b), "up on something: no")
	assert_false(MotorcycleRules.may_stand(&"GROUNDS", true, -1.2, 0.0, ["GROUNDS"], b), "down a light well: no")


func test_who_gets_on_and_where_they_get_off() -> void:
	assert_true(MotorcycleRules.may_mount(false, true, false, false, false), "a live human on their feet")
	assert_false(MotorcycleRules.may_mount(true, true, false, false, false), "one rider")
	assert_false(MotorcycleRules.may_mount(false, false, false, false, false), "not the dead")
	assert_false(MotorcycleRules.may_mount(false, true, true, false, false), "not the downed")
	assert_false(MotorcycleRules.may_mount(false, true, false, true, false), "bots never")
	assert_false(MotorcycleRules.may_mount(false, true, false, false, true), "not someone already carried (a ladder, the horse)")
	var offs: Array[Vector3] = MotorcycleRules.dismount_offsets()
	assert_lt(offs[0].x, 0.0, "the left side first (the stand's side)")
	for o: Vector3 in offs:
		assert_true(o.length() > 0.8 and o.length() < 2.0, "each spot clear of the machine, close by (%s)" % str(o))


func test_left_alone_it_goes_back_only_unseen() -> void:
	var h: Dictionary = MotorcycleRules.block("park")
	var idle: float = float(h["idle_s"]) + 1.0
	assert_true(MotorcycleRules.return_due(idle, 30.0, false, 50.0, h), "left far off, nobody near: back to its stand")
	assert_false(MotorcycleRules.return_due(idle, 30.0, false, 5.0, h), "somebody near: it stays")
	assert_false(MotorcycleRules.return_due(idle, 30.0, true, 50.0, h), "ridden: never")
	assert_false(MotorcycleRules.return_due(idle, 0.5, false, 50.0, h), "on its stand already")
	assert_false(MotorcycleRules.return_due(5.0, 30.0, false, 50.0, h), "only after a while")


func test_the_engine_note_follows_the_speed() -> void:
	var s: Dictionary = MotorcycleRules.block("sounds")
	var r: Dictionary = _ride()
	var a: float = MotorcycleRules.engine_pitch(0.0, 0.0, s, r)
	var b: float = MotorcycleRules.engine_pitch(8.0, 0.0, s, r)
	var c: float = MotorcycleRules.engine_pitch(19.0, 1.0, s, r)
	assert_true(a < b and b < c, "idle %.2f < 8 m/s %.2f < flat out %.2f" % [a, b, c])
	assert_almost_eq(a, float(s["idle_pitch"]), 0.001, "standing: the idle")


func test_map00_row() -> void:
	var rows: Array = GLData.load_json("res://data/gravelight/map00.json").get("motorcycles", [])
	assert_eq(rows.size(), 1, "Map 0 has one motorcycle")
	if rows.is_empty():
		return
	var row: Dictionary = rows[0]
	assert_eq(str(row.get("name")), "Krad")
	assert_eq((row.get("pos") as Array).size(), 3, "pos [x, y, z]")
	assert_true(row.get("crossroads_routes", false))
	var area: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/maps/map00_crossroads/mapdata.json"))
	for zone: Dictionary in area["zones"]:
		assert_has(row["zones"], zone["id"])
	for zone: String in ["GALLERIES", "WORKINGS", "BOTTOM"]:
		assert_has(row["zones"], zone)
	var at: Vector2 = Vector2(float(row["pos"][0]), float(row["pos"][2]))
	# clear of the bots' patrol routes (its body stops them), the front steps and the yard's gate
	var jr: Dictionary = GLData.load_json("res://data/gravelight/ai/routes_map00.json")
	var nearest: float = INF
	for rt: Dictionary in jr.get("routes", []):
		var pts: Array = rt.get("points", [])
		for i: int in pts.size():
			var a: Vector2 = Vector2(float(pts[i][0]), float(pts[i][2]))
			var b: Vector2 = Vector2(float(pts[(i + 1) % pts.size()][0]), float(pts[(i + 1) % pts.size()][2]))
			nearest = minf(nearest, Geometry2D.get_closest_point_to_segment(at, a, b).distance_to(at))
	assert_gt(nearest, 1.9, "its middle is %.1f m from the nearest bot route" % nearest)
	assert_gt(at.distance_to(Vector2(20.0, 0.0)), 6.0, "clear of the front door")


func test_the_model_builds() -> void:
	for p: String in MotorcycleMesh.PARTS:
		var mk: Array = MotorcycleMesh.part(p)
		assert_gt((mk[0] as ArrayMesh).get_surface_count(), 0, "part %s has surfaces" % p)
	var total: int = 0
	for p2: String in ["body", "front", "stand"]:
		total += ProcKit.mesh_tris(MotorcycleMesh.part(p2)[0])
	total += 2 * ProcKit.mesh_tris(MotorcycleMesh.part("wheel")[0])
	assert_true(total > 3000 and total < 40000, "a detailed machine, not a heavy one (%d triangles)" % total)
	assert_true((MotorcycleMesh.part("front")[1] as Array).has("lamp"), "the headlamp's lens is its own surface")
	var u: Vector3 = MotorcycleMesh.steer_axis()
	assert_almost_eq(rad_to_deg(acos(u.dot(Vector3.UP))), MotorcycleMesh.RAKE_DEG, 0.01, "the steering axis is raked back")
	var sf: Transform3D = MotorcycleMesh.steer_frame()
	assert_almost_eq((sf.basis * Vector3.UP).dot(u), 1.0, 0.0001, "the front turns about it")
	# the front axle lies ahead of where the steering axis meets its height (a girder fork's trail is positive)
	var ground_hit: float = MotorcycleMesh.STEER_HEAD.z - u.z * (MotorcycleMesh.STEER_HEAD.y / u.y)
	assert_lt(ground_hit, MotorcycleMesh.FRONT_AXLE.z, "the steering axis meets the ground ahead of the front tyre (trail)")


func test_a_bare_machine_drives_turns_and_lights_up() -> void:
	var world: Node3D = Node3D.new()
	add_child_autofree(world)
	var floor_body: StaticBody3D = StaticBody3D.new()
	var cs: CollisionShape3D = CollisionShape3D.new()
	var bs: BoxShape3D = BoxShape3D.new()
	bs.size = Vector3(200, 1, 200)
	cs.shape = bs
	cs.position = Vector3(0, -0.5, 0)
	floor_body.add_child(cs)
	world.add_child(floor_body)
	var m: Motorcycle = Motorcycle.new()
	m.home_pos = Vector3.ZERO
	world.add_child(m)
	assert_true(m.is_in_group(&"motorcycles"), "in its group")
	assert_eq(m.collision_layer, Motorcycle.LAYER_EDGE, "on the map-edge layer only: zombies and shots pass")
	assert_eq(m.collision_layer & (Zombie.LAYER_WORLD | Zombie.LAYER_PLAYER | Zombie.LAYER_ZBODY | Zombie.LAYER_DOOR | Hitbox.LAYER_HITBOX), 0, "on none of the zombies' or the shots' layers")
	assert_ne(m.collision_layer & Player.MASK_MOVE, 0, "players are stopped by it")
	assert_false(m.has_method("take_damage"), "it cannot be hurt")
	assert_true(m.use is Interactable and m.use.is_in_group(&"interactables"), "a Use point")
	assert_false(m.lamp_on(), "parked: the lamp is off")
	assert_eq(m.mode, Motorcycle.Mode.PARKED)
	await wait_physics_frames(4)
	# ridden without a rider (drive() directly, its own parked tick off): forward, a right turn, the lean, the wheels
	m.set_physics_process(false)
	var spin0: float = m.rear_wheel.rotation.x
	for i: int in 90:
		m.drive(1.0, 0.0, false, 1.0 / 60.0)
		await wait_physics_frames(1)
	assert_gt(m.speed, 8.0, "1.5 s of throttle: %.1f m/s" % m.speed)
	assert_gt(-m.global_position.z, 6.0, "it went north, the way it faces (z %.1f)" % m.global_position.z)
	assert_ne(m.rear_wheel.rotation.x, spin0, "the wheels turn")
	var yaw0: float = m.rotation.y
	for i2: int in 30:
		m.drive(1.0, 1.0, false, 1.0 / 60.0)
		await wait_physics_frames(1)
	assert_lt(wrapf(m.rotation.y - yaw0, -PI, PI), -0.2, "steered right it turns right (%.0f deg)" % rad_to_deg(wrapf(m.rotation.y - yaw0, -PI, PI)))
	assert_gt(m.lean, 0.15, "and leans right (%.0f deg)" % rad_to_deg(m.lean))
	m.call("_engine_on")
	assert_true(m.lamp_on(), "ridden: the lamp is lit")
	assert_false(m.headlight.shadow_enabled, "a light without a shadow")
	m.call("_engine_off")
	assert_false(m.lamp_on(), "off again when parked")


func test_spawn_all_reads_the_map_rows() -> void:
	var root: Node3D = Node3D.new()
	add_child_autofree(root)
	var made: Array[Motorcycle] = Motorcycle.spawn_all(root, &"map00")
	assert_eq(made.size(), 1, "Map 0: one machine")
	if made.is_empty():
		return
	assert_eq(String(made[0].name), "Krad")
	assert_eq(made[0].get_parent().name, &"Motorcycles", "under its holder")
	assert_almost_eq(made[0].rotation.y, deg_to_rad(25.0), 0.001, "facing as its row says")
	assert_true(Motorcycle.spawn_all(root, &"map_nothing").is_empty(), "a map without rows: none")


func test_crashes_use_normal_speed_and_ignore_small_bumps() -> void:
	var cfg := MotorcycleRules.block("crash")
	assert_eq(MotorcycleRules.crash_damage(2.0, cfg), 0.0)
	assert_gt(MotorcycleRules.crash_damage(6.0, cfg), 0.0)
	assert_almost_eq(MotorcycleRules.crash_damage(12.0, cfg), 2.0 * MotorcycleRules.crash_damage(6.0, cfg), 0.001)


func test_garage_levels_apply_to_riding_and_hits_without_mutating_defaults() -> void:
	var base := MotorcycleRules.block("ride")
	var initial := float(base.top_speed)
	var tc := MotorcycleRules.block("trample")
	var tuned := MotorcycleRules.tuned_ride({"ram": 3, "engine": 3, "brakes": 3})
	var engine_only := MotorcycleRules.tuned_ride({"engine": 3})
	assert_gt(float(tuned.boost_speed), float(base.boost_speed))
	assert_gt(MotorcycleRules.speed_step(0.0, 1.0, false, 0.1, tuned), MotorcycleRules.speed_step(0.0, 1.0, false, 0.1, base))
	assert_lt(MotorcycleRules.speed_step(12.0, -1.0, false, 0.1, tuned), MotorcycleRules.speed_step(12.0, -1.0, false, 0.1, base))
	var hit := MotorcycleRules.trample(6.0, 0.0, tc, base)
	assert_eq(hit, MotorcycleRules.trample(6.0, 0.0, tc, engine_only))
	assert_almost_eq(float(MotorcycleRules.trample(6.0, 0.0, tc, tuned).damage), float(hit.damage) * 1.75, 0.001)
	assert_true(MotorcycleRules.trample(9.0, 0.0, tc, tuned).lethal)
	assert_false(MotorcycleRules.trample(9.0, 0.0, tc, base).lethal)
	assert_eq(float(MotorcycleRules.block("ride").top_speed), initial)
