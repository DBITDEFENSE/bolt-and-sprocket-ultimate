extends GutTest
## T-295: the Duesenlaeufer (JetpackZombies, enemies.json "duesenlaeufer"). A world of its own (a SubViewport with
## own_world_3d) far from the origin (zone volumes are found by position in any world), with a floor, an open zone,
## a shut zone, a roofed shed and a wall; a real Ganger and a real player (bot-driven, so no input map).

const O: Vector3 = Vector3(3000, 0, 0)
const PID: int = 1

var _vp: SubViewport
var _host: Node3D
var _spawn: ZombieSpawn
var _j: JetpackZombies
var _round_before: int
var _phase_before: int
var _open_before: Dictionary
var _zones: Array[ZoneVolume] = []


func before_each() -> void:
	seed(7)
	GLSettings.values["gore"] = "off"
	_round_before = RoundManager.current_round
	RoundManager.current_round = 10
	_phase_before = GameState.phase
	GameState.phase = GameState.Phase.PLAYING
	GameState.god_mode = false
	GameState.gravity_scale = 1.0
	GameState.player_ids = [PID]
	Economy.reset([PID])
	_open_before = GameState.open_zones.duplicate()
	GameState.open_zones["T295_OPEN"] = true
	GameState.open_zones.erase("T295_SHUT")
	_vp = SubViewport.new()
	_vp.own_world_3d = true
	_vp.size = Vector2i(8, 8)
	_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child_autofree(_vp)
	_host = Node3D.new()
	_vp.add_child(_host)
	_box(O + Vector3(-40, -1, -40), O + Vector3(40, 0, 40))         # the floor
	_box(O + Vector3(-12, 3.0, -2), O + Vector3(-8, 3.2, 2))         # a shed's roof over x -12..-8 (3 m up)
	_box(O + Vector3(10, 0, -3), O + Vector3(10.3, 4.0, 3))          # a wall across x 10
	_zone("T295_OPEN", O + Vector3(-5, 0, 0), Vector3(50, 6, 40))
	_zone("T295_SHUT", O + Vector3(25, 0, 0), Vector3(10, 6, 40))
	_spawn = ZombieSpawn.new()
	_spawn.kind = &"ground"
	_host.add_child(_spawn)
	_j = JetpackZombies.new()
	_j.cfg = JetpackZombies.table().duplicate(true)
	_j.cfg["land_spread_m"] = 0.0
	_j.cfg["lead_s"] = 0.0
	_host.add_child(_j)
	_j.host = true
	# (T-331: this world's own navigation map has no regions, and a zombie's path query before its first
	# synchronization is an engine error that fails the test: it showed whenever this script ran after the flight
	# tests. The map is made active and synchronized here, before any zombie exists.)
	var nm: RID = _vp.find_world_3d().navigation_map
	NavigationServer3D.map_set_active(nm, true)
	if NavigationServer3D.has_method(&"map_force_update"):
		NavigationServer3D.call(&"map_force_update", nm)
	await get_tree().physics_frame
	await get_tree().physics_frame


func after_each() -> void:
	RoundManager.current_round = _round_before
	GameState.phase = _phase_before as GameState.Phase
	GameState.open_zones = _open_before
	for zv: ZoneVolume in _zones:
		if is_instance_valid(zv):
			zv.remove_from_group(&"zone_volumes")
	_zones.clear()


func _box(a: Vector3, b: Vector3) -> void:
	var body: StaticBody3D = StaticBody3D.new()
	var cs: CollisionShape3D = CollisionShape3D.new()
	var bs: BoxShape3D = BoxShape3D.new()
	bs.size = (b - a).abs()
	cs.shape = bs
	body.add_child(cs)
	_host.add_child(body)
	body.global_position = (a + b) * 0.5


func _zone(id: String, at: Vector3, size: Vector3) -> void:
	var zv: ZoneVolume = ZoneVolume.new()
	zv.zone_id = StringName(id)
	zv.size = size
	_host.add_child(zv)
	zv.global_position = at
	_zones.append(zv)


func _zombie(at: Vector3, hp: float = 400.0) -> Zombie:
	var z: Zombie = Zombie.new()
	_host.add_child(z)
	z.activate({"enemy_id": "ganger", "tier": "walk", "health": hp, "variant": "soldier"}, _spawn, null)
	z.global_position = at
	z._enter(Zombie.State.CHASE)
	return z


func _player(at: Vector3) -> Player:
	var p: Player = Player.new()
	p.player_id = PID
	p.bot_driven = true
	p.pk_test = true
	_host.add_child(p)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	p.global_position = at
	return p


func test_data_and_rules() -> void:
	var c: Dictionary = JetpackZombies.table()
	assert_eq(str(c.get("kind", "")), "ganger_variant", "a tagged kit, not a pooled kind")
	assert_true((c["maps"] as Array).has("map00_crossroads"), "on Map 0")
	assert_eq(JetpackZombies.cap_for(c, 7), 0, "none before from_round")
	assert_eq(JetpackZombies.cap_for(c, 8), int(c["max_active"]))
	assert_eq(JetpackZombies.cap_for(c, 200), int(c["max_active_cap"]), "capped")
	var g: float = 9.8
	var from: Vector3 = Vector3(0, 0, 0)
	var to: Vector3 = Vector3(10, 1, 0)
	var air: float = JetpackZombies.air_seconds(c, 10.0)
	assert_between(air, float(c["air_min_s"]), float(c["air_max_s"]), "a quick hop")
	var v: Vector3 = JetpackZombies.arc_velocity(from, to, air, g)
	assert_almost_eq(JetpackZombies.arc_point(from, v, g, air).distance_to(to), 0.0, 0.001, "the arc lands where it aims")
	assert_almost_eq(JetpackZombies.slam_damage(c, 10, 0.0), minf(float(c["slam_damage"]) + 10.0 * float(c["slam_damage_per_round"]), float(c["slam_damage_max"])), 0.01)
	assert_lt(JetpackZombies.slam_damage(c, 10, float(c["slam_radius_m"]) * 0.99), JetpackZombies.slam_damage(c, 10, 0.0), "less at the edge")
	assert_eq(JetpackZombies.slam_damage(c, 10, float(c["slam_radius_m"]) + 0.1), 0.0, "nothing outside")
	assert_eq(JetpackZombies.slam_damage(c, 999, 0.0), float(c["slam_damage_max"]), "capped late")


func test_outdoors_it_plans_a_hop_that_lands_near_the_target() -> void:
	var z: Zombie = _zombie(O + Vector3(0, 0.05, 0))
	await get_tree().physics_frame
	var plan: Dictionary = _j.plan_hop(z, O + Vector3(8, 0, 1), Vector3.ZERO)
	assert_false(plan.is_empty(), "open ground, 8 m: a hop")
	if plan.is_empty():
		return
	var land: Vector3 = plan["land"]
	assert_lt(Vector2(land.x - (O.x + 8.0), land.z - 1.0).length(), 0.3, "it lands on the target's spot")
	assert_almost_eq(land.y, 0.0, 0.05, "on the floor")
	assert_eq(_j.plan_hop(z, O + Vector3(2, 0, 0), Vector3.ZERO), {}, "too close: no hop")
	assert_eq(_j.plan_hop(z, O + Vector3(0, 0, 19), Vector3.ZERO), {}, "too far: no hop")


func test_no_hop_indoors_or_under_a_roof() -> void:
	var under: Zombie = _zombie(O + Vector3(-10, 0.05, 0))   # under the shed's roof
	await get_tree().physics_frame
	assert_eq(_j.plan_hop(under, O + Vector3(-2, 0, 0), Vector3.ZERO), {}, "taking off under a roof: no")
	var out: Zombie = _zombie(O + Vector3(-2, 0.05, 6))
	await get_tree().physics_frame
	assert_eq(_j.plan_hop(out, O + Vector3(-10, 0, 0), Vector3.ZERO), {}, "landing under a roof: no")
	assert_gt(int(_j.counts["refused_roof"]), 0, "refused for the roof")


func test_no_hop_through_a_wall_or_into_a_shut_zone() -> void:
	var z: Zombie = _zombie(O + Vector3(5, 0.05, 0))
	await get_tree().physics_frame
	assert_eq(_j.plan_hop(z, O + Vector3(14, 0, 0), Vector3.ZERO), {}, "a 4 m wall in the arc: no")
	var z2: Zombie = _zombie(O + Vector3(15, 0.05, 10))
	await get_tree().physics_frame
	assert_eq(_j.plan_hop(z2, O + Vector3(23, 0, 10), Vector3.ZERO), {}, "the landing in a shut zone: no")


func test_the_hop_flies_lands_and_slams() -> void:
	var p: Player = _player(O + Vector3(8, 0.05, 0))
	var bystander_far: Player = null
	var z: Zombie = _zombie(O + Vector3(0, 0.05, 0), 2000.0)
	await get_tree().physics_frame
	await get_tree().physics_frame
	_j.make(z)
	assert_true(_j.is_tagged(z), "tagged")
	assert_not_null(_j.packs[z]["pack"], "the pack is on")
	var plan: Dictionary = _j.plan_hop(z, p.global_position, Vector3.ZERO)
	assert_false(plan.is_empty(), "a hop")
	if plan.is_empty():
		return
	var d: Dictionary = _j.packs[z]
	_j.start_windup(z, d, plan)
	assert_eq(_j.state_of(z), JetpackZombies.S.WINDUP, "the tell first")
	assert_not_null(d["ring"], "a ring where it will land")
	var hp0: float = p.hp
	var t: float = 0.0
	var flew_high: float = 0.0
	while t < 4.0 and _j.state_of(z) != JetpackZombies.S.RECOVER:
		await get_tree().physics_frame
		_j.tick_one(z, d, 1.0 / 60.0, true)
		t += 1.0 / 60.0
		flew_high = maxf(flew_high, z.global_position.y)
	assert_eq(_j.state_of(z), JetpackZombies.S.RECOVER, "it landed and slammed (%.2f s)" % t)
	assert_gt(flew_high, 0.6, "it was in the air")
	var off: Vector3 = z.global_position - (O + Vector3(8, 0, 0))
	assert_lt(Vector2(off.x, off.z).length(), 1.2, "on or near the player")
	assert_lt(p.hp, hp0, "the slam hurt the player")
	assert_eq(int(_j.counts["slams"]), 1)
	assert_gt(float(d["cd"]), float(_j.cfg["cooldown_s"]) - 0.01, "a cooldown before the next")
	assert_null(bystander_far)


func test_slam_reaches_only_the_radius_and_knocks_back() -> void:
	var near: Player = _player(O + Vector3(1.0, 0.05, 0))
	var z: Zombie = _zombie(O + Vector3(0, 0.05, 0), 2000.0)
	await get_tree().physics_frame
	await get_tree().physics_frame
	_j.make(z)
	var d: Dictionary = _j.packs[z]
	d["s"] = JetpackZombies.S.AIR
	var hp0: float = near.hp
	_j.slam(z, d)
	assert_lt(near.hp, hp0, "within the radius: hurt")
	assert_gt(near._lunge_t, 0.0, "and knocked back")
	assert_gt(near._lunge_vel.x, 0.0, "away from the landing")
	near.hp = near.max_hp
	near.global_position = O + Vector3(float(_j.cfg["slam_radius_m"]) + 1.0, 0.05, 0)
	await get_tree().physics_frame
	d["s"] = JetpackZombies.S.AIR
	_j.slam(z, d)
	assert_eq(near.hp, near.max_hp, "outside the radius: untouched")


func test_shot_in_the_air_the_pack_fails_and_it_dies() -> void:
	var z: Zombie = _zombie(O + Vector3(0, 0.05, 0), 2000.0)
	await get_tree().physics_frame
	await get_tree().physics_frame
	_j.make(z)
	var plan: Dictionary = _j.plan_hop(z, O + Vector3(9, 0, 0), Vector3.ZERO)
	assert_false(plan.is_empty())
	if plan.is_empty():
		return
	var d: Dictionary = _j.packs[z]
	_j.start_windup(z, d, plan)
	_j.launch(z, d)
	assert_eq(_j.state_of(z), JetpackZombies.S.AIR, "airborne")
	z.take_damage(20.0, &"torso", &"m1_garand", PID, &"bullet")
	assert_true(z.is_active(), "one round does not kill it")
	_j.tick_one(z, d, 1.0 / 60.0, true)
	assert_false(z.is_active(), "the pack failed: it is dead")
	assert_eq(int(_j.counts["crashes"]), 1, "a crash")


func test_cooldown_holds_the_next_hop() -> void:
	var z: Zombie = _zombie(O + Vector3(0, 0.05, 0), 2000.0)
	var p: Player = _player(O + Vector3(8, 0.05, 0))
	await get_tree().physics_frame
	await get_tree().physics_frame
	_j.make(z)
	z.target = p
	var d: Dictionary = _j.packs[z]
	d["cd"] = 5.0
	_j.tick_one(z, d, 0.1, true)
	assert_eq(_j.state_of(z), JetpackZombies.S.GROUND, "still cooling down: it walks")
	d["cd"] = 0.0
	var mi: MoveIntent = MoveIntent.new()
	for i: int in 6:
		await get_tree().physics_frame
		p.drive_bot(1.0 / 60.0, mi)   # (bot-driven: the body moves, and lands, only through drive_bot)
	assert_true(p.is_on_floor() and z.is_on_floor(), "both stand")
	z._enter(Zombie.State.CHASE)
	_j.tick_one(z, d, 0.01, true)
	assert_eq(_j.state_of(z), JetpackZombies.S.WINDUP, "cooled down, the player in range: the tell")


func test_the_pack_rides_on_the_back() -> void:
	var z: Zombie = _zombie(O + Vector3(0, 0.05, 0))
	await get_tree().physics_frame
	var pack: Node3D = JetpackZombies.attach_pack(z)
	await get_tree().process_frame
	var local: Vector3 = z.global_transform.affine_inverse() * pack.global_position
	assert_between(local.y, 0.9, 1.6, "at chest height (%.2f)" % local.y)
	assert_gt(local.z, 0.05, "behind the body: the dead face -Z (%.2f)" % local.z)
	assert_eq((pack.get_meta("flames", []) as Array).size(), 2, "two flames")


func test_moved_during_the_tell_it_does_not_hop() -> void:
	# (review: a blast or a shove during the tell moved it; the arc planned from the old spot would land off every check)
	var z: Zombie = _zombie(O + Vector3(0, 0.05, 0), 2000.0)
	await get_tree().physics_frame
	await get_tree().physics_frame
	_j.make(z)
	var plan: Dictionary = _j.plan_hop(z, O + Vector3(8, 0, 0), Vector3.ZERO)
	assert_false(plan.is_empty(), "a hop")
	if plan.is_empty():
		return
	var d: Dictionary = _j.packs[z]
	_j.start_windup(z, d, plan)
	z.global_position += Vector3(0.0, 0.0, JetpackZombies.MOVED_M + 0.5)   # shoved sideways during the tell
	_j.launch(z, d)
	assert_eq(_j.state_of(z), JetpackZombies.S.GROUND, "no hop: back to walking")
	assert_eq(int(_j.counts.get("cancelled", 0)), 1, "the tell was called off")
	assert_eq(int(_j.counts["jumps"]), 0, "it never took off")
	assert_null(d["ring"], "the ring is gone")
	assert_almost_eq(float(d["cd"]), float(_j.cfg["cooldown_s"]), 0.01, "the cooldown before the next try")
	# barely moved (under MOVED_M): the hop goes ahead
	var plan2: Dictionary = _j.plan_hop(z, z.global_position + Vector3(8, 0, 0), Vector3.ZERO)
	if not plan2.is_empty():
		_j.start_windup(z, d, plan2)
		z.global_position += Vector3(0.1, 0, 0)
		_j.launch(z, d)
		assert_eq(_j.state_of(z), JetpackZombies.S.AIR, "a nudge under the limit: it hops")


func test_a_corpse_holds_no_place_and_a_reborn_body_can_be_tagged() -> void:
	# (review: dead bodies counted until INACTIVE, filling the cap; a pooled body reborn before the next tick kept its
	# stale entry and could not be tagged again)
	_j.cfg["chance"] = 1.0
	var cap: int = JetpackZombies.cap_for(_j.cfg, RoundManager.current_round)
	assert_eq(cap, 1, "round 10: one at a time")
	var z: Zombie = _zombie(O + Vector3(0, 0.05, 0), 300.0)
	await get_tree().physics_frame
	_j.make(z)
	assert_eq(_j.active_count(), 1, "one live Duesenlaeufer")
	z.take_damage(z.hp + 10.0, &"head", &"m1_garand", PID, &"bullet")
	assert_eq(z.state, Zombie.State.DEAD, "dead (the body lies there)")
	assert_eq(_j.active_count(), 0, "its corpse holds no place under the cap")
	var other: Zombie = _zombie(O + Vector3(3, 0.05, 0))
	_j._on_enemy_spawned(&"ganger", other.get_instance_id())
	assert_true(_j.is_tagged(other), "so the next Ganger may become one")
	# the same pooled body reborn (a new life) before the controller's next tick
	other.take_damage(other.hp + 10.0, &"head", &"m1_garand", PID, &"bullet")
	z.activate({"enemy_id": "ganger", "tier": "walk", "health": 300.0, "variant": "soldier"}, _spawn, null)
	z.global_position = O + Vector3(0, 0.05, 0)
	z._enter(Zombie.State.CHASE)
	_j._on_enemy_spawned(&"ganger", z.get_instance_id())
	assert_true(_j.is_tagged(z), "the reborn body is tagged again")
	assert_eq(int((_j.packs[z] as Dictionary)["life"]), int(z.get("_life")), "for this life")
