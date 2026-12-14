extends GutTest
## T-420 (UPDATE 36 §7): the snatching Nachtmahr. The rules are pure (SnatchRules, the outcome by height, the deploy
## window); the carry, the three outcomes (kill low, kill high, time-out) and the freefall are stepped by hand in a
## world of their own (a SubViewport with a floor), the snatcher acting as the host.

const Snatcher := preload("res://gravelight/enemies/snatcher.gd")
const Fall := preload("res://gravelight/world/snatch_fall.gd")
const Director := preload("res://gravelight/enemies/snatch_director.gd")
const DT := 1.0 / 60.0

var world: SubViewport
var victim: Player
var saved: Array
var c: Dictionary


func before_each() -> void:
	c = GLData.table("snatch")
	SnatchRules.reset()


# ---------------------------------------------------------------- the rules

func test_the_table() -> void:
	for k: String in ["rounds", "place", "approach", "carry", "health", "outcomes", "fall", "caps", "lines"]:
		assert_true(c.has(k), k)
	assert_gt(float(c.carry.carry_alt_m), float(c.outcomes.kill_low_m), "it climbs past the crash height")
	assert_gt(float(c.outcomes.kill_low_m), float(c.fall.deploy_min_agl_m), "every kill high leaves a deploy window")
	assert_eq(int(c.caps.spare_rounds), 2, "never on someone snatched in the last two rounds")


func test_kill_low_crashes_kill_high_falls() -> void:
	var low: float = float(c.outcomes.kill_low_m)
	assert_eq(Snatcher.kill_outcome(low - 0.5, c), "crash")
	assert_eq(Snatcher.kill_outcome(low + 0.5, c), "fall")


func test_the_deploy_window() -> void:
	var m: float = float(c.fall.deploy_min_agl_m)
	assert_true(Fall.in_time(m + 0.1, c.fall))
	assert_false(Fall.in_time(m - 0.1, c.fall), "too low: the canopy would not open in time")
	# the shortest freefall (a kill just over kill_low_m) still gives a second to press DEPLOY
	var t: float = sqrt(2.0 * (float(c.outcomes.kill_low_m) - m) / float(c.fall.gravity))
	assert_gt(t, 1.0, "%.2f s to deploy from the lowest kill high" % t)


func test_round_chance() -> void:
	var first: int = int(c.rounds.first_round)
	assert_eq(SnatchRules.round_chance(first - 1, true, "nightmare", c), 0.0, "not before first_round")
	assert_gt(SnatchRules.round_chance(first, true, "normal", c), SnatchRules.round_chance(first, false, "normal", c), "special rounds more")
	assert_gt(SnatchRules.round_chance(first, false, "nightmare", c), SnatchRules.round_chance(first, false, "normal", c))
	assert_gt(SnatchRules.round_chance(first, false, "off", c), 0.0, "Off keeps the snatch (gameplay, not an extra)")


func test_spared_and_last_stand() -> void:
	assert_false(SnatchRules.spared(-1, 9, c), "never snatched")
	assert_true(SnatchRules.spared(7, 9, c), "two rounds ago: spared")
	assert_false(SnatchRules.spared(6, 9, c), "three rounds ago: fair game")
	assert_true(SnatchRules.last_stand(0, 0), "alone with no revive: never")
	assert_false(SnatchRules.last_stand(1, 0), "a teammate up")
	assert_false(SnatchRules.last_stand(0, 2), "a self-revive left")


func test_the_well_weighs_more() -> void:
	var w: Array = c.place.well
	assert_eq(SnatchRules.well_weight(Vector3(float(w[0]), 0, float(w[2]) + 1.0), c), float(c.place.well_bonus))
	assert_eq(SnatchRules.well_weight(Vector3(-30, 0, -30), c), 1.0)


func test_a_face_shot_hurts_more() -> void:
	var body: float = Snatcher.hit_damage(&"kar98k", false, false, c)
	assert_almost_eq(Snatcher.hit_damage(&"kar98k", false, true, c), body * float(c.health.face_mult), 0.01)


# ---------------------------------------------------------------- the carry and the outcomes

func _setup_world(with_mate: bool = true) -> void:
	saved = [GameState.phase, GameState.god_mode, GameState.player_ids.duplicate()]
	GameState.phase = GameState.Phase.PLAYING
	GameState.god_mode = false
	PerkManager.reset_match()
	world = SubViewport.new()
	world.own_world_3d = true
	add_child_autofree(world)
	var body := StaticBody3D.new()
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(400, 1, 400)
	col.shape = shape
	body.add_child(col)
	world.add_child(body)
	body.global_position = Vector3(0, -0.5, 0)
	victim = Player.new()
	victim.bot_driven = true
	world.add_child(victim)
	victim.position = Vector3(0, 0.01, 0)
	victim.set_physics_process(false)
	var ids: Array[int] = [1]
	if with_mate:
		var mate := Player.new()
		mate.player_id = 2
		mate.bot_driven = true
		world.add_child(mate)
		mate.position = Vector3(6, 0.01, 0)
		mate.set_physics_process(false)
		ids.append(2)
	GameState.player_ids = ids
	await get_tree().physics_frame
	await get_tree().physics_frame


func _teardown_world() -> void:
	GameState.phase = saved[0]
	GameState.god_mode = saved[1]
	GameState.player_ids = saved[2]


func _snatcher() -> Node3D:
	var s: Node3D = Snatcher.new()
	s.set(&"victim_pid", victim.player_id)
	s.set(&"manual", true)
	s.set(&"host_override", true)
	world.add_child(s)
	s.global_position = victim.global_position + Vector3.UP * 3.0
	return s


func _carry(s: Node3D, seconds: float) -> void:
	var n: int = int(seconds / DT)
	for i: int in n:
		s.call(&"step", DT)
		if int(s.get(&"state")) != Snatcher.St.CARRY:
			return


func _fall_node() -> Node3D:
	if victim.carry != null and is_instance_valid(victim.carry) and victim.carry.get_script() == Fall:
		return victim.carry as Node3D
	return null


func test_freed_while_carrying_it_lets_go() -> void:
	await _setup_world()
	var s: Node3D = _snatcher()
	s.call(&"_take", victim)
	assert_eq(victim.carry, s, "carried")
	s.free()
	assert_null(victim.carry, "the body is not left holding a freed carrier")
	_teardown_world()


func test_it_takes_you_up_and_you_face_it() -> void:
	await _setup_world()
	var s: Node3D = _snatcher()
	s.call(&"_take", victim)
	assert_eq(int(s.get(&"state")), Snatcher.St.CARRY)
	assert_eq(victim.carry, s, "carried by it")
	assert_true(victim._carry_no_ads(), "from the hip only")
	_carry(s, 2.0)
	assert_gt(victim.global_position.y, 5.0, "lifted (%.1f m)" % victim.global_position.y)
	assert_lt(victim.global_position.distance_to(s.global_position), float(c.carry.hang_m) + 1.0, "under its hands")
	assert_true(SnatchRules.spared(SnatchRules.last_round_of(victim.player_id), RoundManager.current_round, c), "spared for the next rounds")
	s.queue_free()
	_teardown_world()


func test_kill_it_low_and_it_crashes_with_you() -> void:
	await _setup_world()
	var s: Node3D = _snatcher()
	s.call(&"_take", victim)
	_carry(s, 0.4)
	var hp0: float = victim.hp
	s.call(&"take", 99999.0, 0)
	assert_eq(str(s.get(&"outcome")), "crash")
	assert_null(victim.carry, "let go")
	assert_lt(victim.global_position.y, 0.5, "on the ground")
	assert_almost_eq(victim.hp, hp0 - float(c.outcomes.crash_damage), 0.5, "a hard landing, not the fall's damage")
	assert_true(victim.has_status(&"knockdown"), "a stagger")
	assert_eq(int(s.get(&"state")), Snatcher.St.FALLING, "it falls and thrashes")
	s.queue_free()
	_teardown_world()


func test_kill_it_high_and_deploy_in_time() -> void:
	await _setup_world()
	var s: Node3D = _snatcher()
	s.call(&"_take", victim)
	_carry(s, 4.0)
	assert_gt(victim.global_position.y, float(c.outcomes.kill_low_m), "high")
	s.call(&"take", 99999.0, 0)
	assert_eq(str(s.get(&"outcome")), "fall")
	var f: Node3D = _fall_node()
	assert_not_null(f, "freefall")
	if f == null:
		_teardown_world()
		return
	f.set(&"manual", true)
	for i: int in 60:
		f.call(&"step", DT)
	assert_lt((f.get(&"vel") as Vector3).y, -1.0, "falling")
	f.set(&"deploy_press", true)
	f.call(&"step", DT)
	assert_eq(str(f.get(&"outcome")), "chute", "DEPLOY in time")
	assert_true(victim.carry is Parachute, "under the game's canopy")
	var ch: Parachute = victim.carry as Parachute
	assert_gte(ch.vel.y, -float(c.fall.chute_catch_mps) - 0.01, "the canopy bites")
	ch.manual = true
	var guard: int = 0
	while victim.carry == ch and guard < 60 * 30:
		ch.step(DT)
		guard += 1
	assert_null(victim.carry, "down on the canopy")
	assert_true(victim.is_alive(), "on your feet")
	s.queue_free()
	_teardown_world()


func test_too_late_downs_you_never_kills() -> void:
	await _setup_world(true)
	var s: Node3D = _snatcher()
	s.call(&"_take", victim)
	_carry(s, 4.0)
	s.call(&"take", 99999.0, 0)
	var f: Node3D = _fall_node()
	assert_not_null(f)
	if f == null:
		_teardown_world()
		return
	f.set(&"manual", true)
	var guard: int = 0
	while victim.carry == f and guard < 60 * 10:
		if guard > 0 and float(f.call(&"agl")) < float(c.fall.deploy_min_agl_m):
			f.set(&"deploy_press", true)   # a press too late does nothing
		f.call(&"step", DT)
		guard += 1
	assert_eq(str(f.get(&"outcome")), "downed", "the hard landing downs you")
	assert_true(victim.downed, "downed, a teammate can revive")
	assert_false(victim.spectating, "never an instant death")
	s.queue_free()
	_teardown_world()


func test_too_late_alone_never_ends_the_run() -> void:
	await _setup_world(false)
	var s: Node3D = _snatcher()
	s.call(&"_take", victim)
	_carry(s, 4.0)
	s.call(&"take", 99999.0, 0)
	var f: Node3D = _fall_node()
	if f == null:
		fail_test("no freefall")
		_teardown_world()
		return
	f.set(&"manual", true)
	var guard: int = 0
	while victim.carry == f and guard < 60 * 10:
		f.call(&"step", DT)
		guard += 1
	assert_eq(str(f.get(&"outcome")), "spared")
	assert_false(victim.downed, "not downed: nobody could revive them")
	assert_almost_eq(victim.hp, 1.0, 0.01)
	s.queue_free()
	_teardown_world()


func test_left_alive_it_drops_you_from_full_height() -> void:
	await _setup_world()
	var s: Node3D = _snatcher()
	s.call(&"_take", victim)
	_carry(s, float(c.carry.carry_s) + 0.5)
	assert_eq(str(s.get(&"outcome")), "drop")
	assert_eq(int(s.get(&"state")), Snatcher.St.LEAVE, "it flies off")
	var f: Node3D = _fall_node()
	assert_not_null(f, "the same freefall")
	assert_gt(victim.global_position.y, float(c.carry.carry_alt_m) * 0.7, "from high up (%.1f m)" % victim.global_position.y)
	s.queue_free()
	_teardown_world()


func test_squad_fire_brings_it_down() -> void:
	await _setup_world()
	var s: Node3D = _snatcher()
	s.call(&"_take", victim)
	_carry(s, 0.2)
	var hp: float = float(s.get(&"hp"))
	s.call(&"shot", &"kar98k", false, 2, true)
	assert_lt(float(s.get(&"hp")), hp, "a squadmate's face shot")
	s.queue_free()
	_teardown_world()


func test_the_caps_alone() -> void:
	await _setup_world(false)
	assert_eq(SnatchRules.refusal(victim, [victim], c, true), "last_stand", "alone, no Second Wind: never")
	_teardown_world()


func test_the_caps_in_a_squad() -> void:
	await _setup_world(true)
	var all: Array = get_tree().get_nodes_in_group(&"players")
	assert_eq(SnatchRules.refusal(victim, all, c, true), "")
	assert_eq(SnatchRules.refusal(victim, all, c, false), "roof", "never indoors")
	SnatchRules.note_snatched(victim.player_id)
	assert_eq(SnatchRules.refusal(victim, all, c, true), "spared")
	_teardown_world()


func test_the_director_sends_one_at_a_time() -> void:
	await _setup_world()
	var map_stub := MapRoot.new()
	var d: Node = Director.new()
	add_child_autofree(d)
	d.set(&"map", map_stub)
	map_stub.players = {1: victim}
	assert_eq(d.call(&"pick"), null, "alone with no revive: nobody")
	map_stub.free()
	_teardown_world()


func test_online_only_the_owner_moves_the_body() -> void:
	await _setup_world()
	var s: Node3D = _snatcher()
	victim.is_local = false   # another machine's player: its own machine carries it
	s.call(&"_net_carry", victim.player_id, 0.0)
	assert_eq(int(s.get(&"state")), Snatcher.St.CARRY, "every peer's copy knows it carries")
	assert_null(victim.carry, "a remote body is not moved here (its snapshots move it)")
	victim.is_local = true
	s.call(&"_net_carry", victim.player_id, 0.0)
	assert_eq(victim.carry, s, "the owner's machine carries its own body")
	s.call(&"_net_release", victim.player_id, "crash", Vector3.ZERO)
	assert_null(victim.carry, "and lets go on the host's word")
	s.queue_free()
	_teardown_world()


func test_planned_drop_avoids_a_rooftop() -> void:
	await _setup_world()
	var roof := StaticBody3D.new()
	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(10, 1, 10)
	col.shape = box
	roof.add_child(col)
	world.add_child(roof)
	roof.position = Vector3(0, 10, -24)
	await get_tree().physics_frame
	await get_tree().physics_frame
	var s := _snatcher()
	s.call(&"_take", victim)
	s.set(&"_drop_dir", Vector3.FORWARD)
	s.call(&"_plan_drop", victim)
	_carry(s, 8.0)
	var fall := _fall_node()
	assert_not_null(fall)
	if fall != null:
		var v: Vector3 = fall.get("vel")
		assert_almost_eq(Vector2(v.x, v.z).length(), 0.0, 0.01)
		var at := fall.global_position
		assert_true(absf(at.x) > 5.0 or absf(at.z + 24.0) > 5.0, "a squadmate can reach the ground below")
	_teardown_world()
