extends GutTest
## UPDATE 25 section 6 (T-355): the shove / kick (Zombie.shove, CloseQuarters): its distance at 30 / 60 / 144 Hz, the
## stagger, the flags of every enemy and boss, no Scrip per hit, the cooldown and the stamina cost, the ledge rule
## (a pit, and an authored gap through a rail) with its pay, the dive's knock, a bot's shove, and melee.json fling_fix
## (the Lodestone, the trample, the V2: what the fix changes). A world of its own (SubViewport, own_world_3d).

const PID: int = 1

var _vp: SubViewport
var _host: Node3D
var _spawn: ZombieSpawn
var _dir: Node
var _round_before: int


func before_each() -> void:
	seed(5)
	GLSettings.values["gore"] = "off"
	_round_before = RoundManager.current_round
	RoundManager.current_round = 5
	GameState.player_ids = [PID]
	GameState.map_id = &"test_u25"
	Economy.reset([PID])
	PerkManager.reset_match()
	Zombie.kill_plane_y = -15.0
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
	var gs: GDScript = GDScript.new()
	gs.source_code = "extends Node\nvar zs: Array = []\nfunc active_zombies() -> Array:\n\treturn zs.filter(func(z: Variant) -> bool: return is_instance_valid(z) and z.is_active())\nfunc free_count() -> int:\n\treturn 99\n"
	gs.reload()
	_dir = Node.new()
	_dir.set_script(gs)
	_dir.add_to_group(&"director")
	_host.add_child(_dir)


func after_each() -> void:
	RoundManager.current_round = _round_before
	GameState.map_id = &""
	CloseQuarters._ledge_cache.clear()
	GLData.table("melee")["fling_fix"] = true
	BodyShield.clear_all()


func _box(a: Vector3, b: Vector3, n: String = "") -> StaticBody3D:
	var body: StaticBody3D = StaticBody3D.new()
	if n != "":
		body.name = n
	var cs: CollisionShape3D = CollisionShape3D.new()
	var bs: BoxShape3D = BoxShape3D.new()
	bs.size = (b - a).abs()
	cs.shape = bs
	body.add_child(cs)
	_host.add_child(body)
	body.global_position = (a + b) * 0.5
	return body


func _zombie(at: Vector3, hp: float = 400.0, id: String = "ganger") -> Zombie:
	var z: Zombie = Zombie.new()
	_host.add_child(z)
	z.activate({"enemy_id": id, "tier": "walk", "health": hp, "variant": "soldier"}, _spawn, null)
	z.global_position = at
	z._enter(Zombie.State.CHASE)
	_dir.get("zs").append(z)
	return z


func _player(at: Vector3) -> Player:
	var p: Player = Player.new()
	p.player_id = PID
	p.bot_driven = true
	_host.add_child(p)
	p.global_position = at
	return p


func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


func test_a_shove_pushes_about_one_and_a_half_metres_at_30_60_and_144_hz_and_staggers() -> void:
	_box(Vector3(-30, -1, -30), Vector3(30, 0, 30))
	var p: Player = _player(Vector3(0, 0, 50))
	await get_tree().physics_frame
	await get_tree().physics_frame
	var S: Dictionary = CloseQuarters.shove_cfg()
	var i: int = 0
	for hz: float in [30.0, 60.0, 144.0]:
		var z: Zombie = _zombie(Vector3(i * 4.0 - 4.0, 0.0, 0.0))
		i += 1
		z.set_physics_process(false)
		await get_tree().physics_frame
		var from: Vector3 = z.global_position
		assert_true(z.shove(p, Vector3(0, 0, -1), float(S["push_m"]), float(S["stagger_s"]), 0.0))
		assert_eq(z.state, Zombie.State.STAGGER, "staggered")
		assert_almost_eq(z._react_len, float(S["stagger_s"]), 0.001, "for stagger_s")
		var dt: float = 1.0 / hz
		var n: int = 0
		while z._sp_total > 0.0 and n < 500:
			z._update_shove_push(dt)
			n += 1
		assert_almost_eq(_flat(z.global_position, from), float(S["push_m"]), 0.04, "%d Hz: %.3f m" % [int(hz), _flat(z.global_position, from)])
	assert_eq(float(S["push_m"]), 1.5, "the order's ~1.5 m")


func test_every_enemy_and_boss_has_a_flag_row_and_the_rows_are_valid() -> void:
	var rows: Dictionary = CloseQuarters.flag_rows()
	for id: String in (GLData.table("enemies")["enemies"] as Dictionary).keys():
		assert_true(rows.has(id), "enemies.json %s has a flag row" % id)
	var dir: DirAccess = DirAccess.open("res://data/gravelight/bosses/")
	for f: String in dir.get_files():
		if not f.ends_with(".json"):
			continue
		var d: Dictionary = GLData.load_json("res://data/gravelight/bosses/" + f)
		for k: String in (d.get("bosses", {}) as Dictionary).keys():
			var bid: String = str((d["bosses"][k] as Dictionary).get("boss_id", k))
			assert_true(rows.has(bid), "bosses/%s %s has a flag row" % [f, bid])
			assert_eq(str((rows.get(bid, {}) as Dictionary).get("shove", "")), CloseQuarters.IMMUNE, "boss %s is immune" % bid)
			assert_false(bool((rows.get(bid, {}) as Dictionary).get("shield", true)), "boss %s is never a shield" % bid)
	for id2: String in rows.keys():
		if id2.begins_with("_"):
			continue
		assert_true(str(rows[id2].get("shove", "")) in [CloseQuarters.STAGGERED, CloseQuarters.RESISTED, CloseQuarters.IMMUNE], "%s: a known flag" % id2)
		if id2 != "ganger":
			assert_false(bool(rows[id2].get("shield", false)), "%s may not be a shield: only the ordinary risen" % id2)


func test_resisted_and_immune() -> void:
	_box(Vector3(-30, -1, -30), Vector3(30, 0, 30))
	var p: Player = _player(Vector3(0, 0, 50))
	await get_tree().physics_frame
	var g: Zombie = _zombie(Vector3(0, 0, 0), 400.0, "glasshide")
	var b: Zombie = _zombie(Vector3(5, 0, 0))
	b.enemy_id = &"paul"   # a boss's id on the shared body: immune by its row
	g.set_physics_process(false)
	b.set_physics_process(false)
	await get_tree().physics_frame
	assert_eq(CloseQuarters.shove_flag(g), CloseQuarters.RESISTED)
	assert_eq(CloseQuarters.shove_flag(b), CloseQuarters.IMMUNE)
	var gp: Vector3 = g.global_position
	assert_true(g.shove(p, Vector3(0, 0, -1), 1.5, 1.2, 0.0))
	assert_eq(g.state, Zombie.State.CHASE, "resisted: a flinch, no stagger")
	while g._sp_total > 0.0:
		g._update_shove_push(1.0 / 60.0)
	assert_almost_eq(_flat(g.global_position, gp), 1.5 * float(CloseQuarters.shove_cfg()["resisted_dist_mult"]), 0.04, "resisted: a shorter push")
	var bp: Vector3 = b.global_position
	assert_false(b.shove(p, Vector3(0, 0, -1), 1.5, 1.2, 15.0), "immune: nothing")
	assert_eq(b.hp, 400.0, "no damage")
	assert_eq(b.global_position, bp)
	var c: Zombie = _zombie(Vector3(-5, 0, 0))
	c._enter(Zombie.State.TO_WINDOW)
	assert_eq(CloseQuarters.shove_flag(c), CloseQuarters.IMMUNE, "on its way in: immune")
	c._enter(Zombie.State.CHASE)
	c.is_crawler = true
	assert_eq(CloseQuarters.shove_flag(c), CloseQuarters.RESISTED, "a crawler is slid, not stood up")


func test_a_shove_pays_no_scrip_per_hit_and_its_kill_is_never_a_knife_kill() -> void:
	var p: Player = _player(Vector3(0, 0, 50))
	var z: Zombie = _zombie(Vector3(0, 0, 0), 400.0)
	z.set_physics_process(false)
	var before: int = Economy.get_scrip(PID)
	var melee_before: int = int(GameState.stats.get(&"melee_kills", 0))
	assert_true(z.shove(p, Vector3(0, 0, -1), 1.5, 1.2, 15.0))
	assert_almost_eq(z.hp, 385.0, 0.01, "the shove's damage")
	assert_eq(Economy.get_scrip(PID), before, "no Scrip for the hit (a knife or a bullet pays hit_nonlethal)")
	var w: Zombie = _zombie(Vector3(3, 0, 0), 10.0)
	w.set_physics_process(false)
	w.shove(p, Vector3(0, 0, -1), 1.5, 1.2, 15.0)
	assert_eq(w.state, Zombie.State.DEAD)
	var econ: Dictionary = GLData.table("economy")
	assert_eq(Economy.get_scrip(PID) - before, Economy.kill_value(&"torso", false, econ), "the normal body kill, not the melee kill")
	assert_eq(int(GameState.stats.get(&"melee_kills", 0)), melee_before, "not a knife kill")


func test_the_cooldown_and_the_stamina_cost() -> void:
	_box(Vector3(-30, -1, -30), Vector3(30, 0, 30))
	var p: Player = _player(Vector3(0, 0, 0))
	await get_tree().physics_frame
	var z: Zombie = _zombie(Vector3(0, 0, -1.2))
	z.set_physics_process(false)
	await get_tree().physics_frame
	var S: Dictionary = CloseQuarters.shove_cfg()
	var st: CloseQuarters.State = CloseQuarters.state_of(p)
	st.clock = 10.0
	GLSettings.values["body_shield"] = "off"   # (no grab in this test)
	var full: float = p.stamina_seconds()
	assert_eq(CloseQuarters.press_local(p, st), &"shove")
	assert_almost_eq(p.stamina_seconds(), full - float(S["stamina_cost_s"]), 0.001, "stamina_cost_s of sprint")
	assert_true(p.action_blocks.has(&"shove"), "a beat of action block")
	assert_eq(z.state, Zombie.State.STAGGER)
	assert_eq(CloseQuarters.press_local(p, st), &"", "inside the cooldown: nothing")
	st.clock += float(S["cooldown_s"])
	z._enter(Zombie.State.CHASE)
	z.global_position = Vector3(0, 0, -1.2)
	assert_eq(CloseQuarters.press_local(p, st), &"shove", "after the cooldown")
	p._stamina = float(S["min_stamina_s"]) * 0.5
	st.clock += float(S["cooldown_s"])
	assert_eq(CloseQuarters.press_local(p, st), &"", "too tired: refused")
	assert_true(CloseQuarters.cooldown_ready(0.0, 0.9, 0.9))
	assert_false(CloseQuarters.cooldown_ready(0.0, 0.5, 0.9))
	GLSettings.values["body_shield"] = "auto"


func test_a_pit_ledge_kills_for_the_pusher_with_the_normal_pay_and_the_body_falls() -> void:
	_box(Vector3(-10, -1, -1.0), Vector3(10, 0, 10))   # a floor whose edge is at z = -1
	_box(Vector3(-10, -9, -20), Vector3(10, -8, -1.0))   # the pit's bottom, 8 m down
	var p: Player = _player(Vector3(0, 0, 6))
	await get_tree().physics_frame
	var z: Zombie = _zombie(Vector3(0, 0, -0.3), 5000.0)
	await get_tree().physics_frame
	var before: int = Economy.get_scrip(PID)
	z.shove(p, Vector3(0, 0, -1), 1.5, 5.0, 0.0)
	var died: bool = false
	for i: int in 120:
		await get_tree().physics_frame
		if z.state == Zombie.State.DEAD:
			died = true
			break
	assert_true(died, "dropped kill_drop_m below where it was shoved: dead")
	assert_eq(Economy.get_scrip(PID) - before, Economy.kill_value(&"torso", false, GLData.table("economy")), "the normal kill only (no returned_kill)")
	assert_true(z._fall_ragdoll and z._ladder_fall, "it goes on falling and ragdolls at once")
	var y: float = z.global_position.y
	await get_tree().physics_frame
	await get_tree().physics_frame
	assert_true(z.global_position.y <= y, "still falling (or the ragdoll has it)")


func test_an_authored_gap_lets_the_body_over_the_rail_and_a_flat_shove_does_not() -> void:
	_box(Vector3(-10, -1, -1.0), Vector3(10, 0, 10))
	var rail: StaticBody3D = _box(Vector3(-10, 0, -1.05), Vector3(10, 1.05, -0.95), "TestRail_U25")
	var p: Player = _player(Vector3(0, 0, 6))
	await get_tree().physics_frame
	# no gap: the rail stops it
	var a: Zombie = _zombie(Vector3(3, 0, 0.0), 5000.0)
	await get_tree().physics_frame
	a.shove(p, Vector3(0, 0, -1), 1.5, 5.0, 0.0)   # (a long stagger: no AI runs here)
	for i: int in 90:
		await get_tree().physics_frame
	assert_ne(a.state, Zombie.State.DEAD, "the rail held it")
	assert_gt(a.global_position.z, -1.0, "on the floor side of the rail")
	# a gap over x -2..2
	CloseQuarters._ledge_cache["test"] = [{"name": "gap", "a": [-2.0, -1.0], "b": [2.0, -1.0], "y": 0.0, "normal": [0, -1], "rails": ["TestRail_U25"]}]
	var row: Dictionary = CloseQuarters.ledge_crossing(CloseQuarters.ledges_for(GameState.map_id), Vector3(0, 0, 0), Vector3(0, 0, -1), 2.0)
	assert_eq(str(row.get("name", "")), "gap", "the push's line crosses the gap")
	assert_true(CloseQuarters.ledge_crossing(CloseQuarters.ledges_for(GameState.map_id), Vector3(0, 0, 0), Vector3(1, 0, 0), 2.0).is_empty(), "along the rail: not out through it")
	assert_true(CloseQuarters.ledge_crossing(CloseQuarters.ledges_for(GameState.map_id), Vector3(5, 0, 0), Vector3(0, 0, -1), 2.0).is_empty(), "beside the gap")
	var b: Zombie = _zombie(Vector3(0, 0, 0.0), 5000.0)
	await get_tree().physics_frame
	var before: int = Economy.get_scrip(PID)
	b.shove(p, Vector3(0, 0, -1), 1.5, 5.0, 0.0)
	assert_eq(b._ledge_rails.size(), 1, "the gap's rail opened for this body")
	var died: bool = false
	for i2: int in 120:
		await get_tree().physics_frame
		if b.state == Zombie.State.DEAD:
			died = true
			break
	assert_true(died, "through the gap, over the edge, dead")
	assert_gt(Economy.get_scrip(PID), before, "paid to the pusher")
	assert_true(rail != null)


func test_the_dive_knock_with_a_player_placed_by_hand() -> void:
	_box(Vector3(-30, -1, -30), Vector3(30, 0, 30))
	var p: Player = _player(Vector3(0, 0, 0))
	await get_tree().physics_frame
	var close: Zombie = _zombie(Vector3(0.8, 0, 0))
	var far: Zombie = _zombie(Vector3(4, 0, 0))
	close.set_physics_process(false)
	far.set_physics_process(false)
	await get_tree().physics_frame
	assert_eq(CloseQuarters.dive_knock(p), 1, "the one within radius_m")
	assert_eq(close.state, Zombie.State.STAGGER)
	assert_eq(far.state, Zombie.State.CHASE)
	var from: Vector3 = close.global_position
	while close._sp_total > 0.0:
		close._update_shove_push(1.0 / 60.0)
	assert_almost_eq(_flat(close.global_position, from), float(CloseQuarters.dive_cfg()["push_m"]), 0.05, "knocked back push_m, away from the diver")
	assert_gt(close.global_position.x, from.x)


func test_a_cornered_bot_shoves_and_never_grabs() -> void:
	_box(Vector3(-30, -1, -30), Vector3(30, 0, 30))
	var p: Player = _player(Vector3(0, 0, 0))
	p.is_bot = true
	await get_tree().physics_frame
	var z: Zombie = _zombie(Vector3(0, 0, -1.0))
	z.set_physics_process(false)
	await get_tree().physics_frame
	assert_true(CloseQuarters.bot_shove(p, z))
	assert_eq(z.state, Zombie.State.STAGGER)
	assert_false(CloseQuarters.bot_shove(p, z), "min_gap_s between shoves")
	assert_null(BodyShield.held_by(p), "a bot never grabs")
	assert_true(bool(BotAIData.table("combat")["shove"]["enabled"]))


## melee.json fling_fix (the lead's call 13): each existing fling with its real numbers on a zombie that has chased for
## 2 s, fixed and not. Prints the table the lead logs.
func test_fling_fix_on_the_lodestone_the_trample_and_the_v2() -> void:
	_box(Vector3(-60, -1, -60), Vector3(60, 0, 60))
	await get_tree().physics_frame
	var lg: Dictionary = GLData.table("weapons")["weapons"]["lodestone"]["gravity"]
	var v2: Dictionary = {}
	var cases: Array = [
		["lodestone", Lodestone.fling_velocity(Vector3.FORWARD, Lodestone.fling_distance(lg, 1.0)), Lodestone.fling_seconds(), 250.0],
		["horse_trample", Vector3(0, 0, -1) * 7.0, 0.5, 90.0],
		["totenross_kick", Vector3(0, 0, -1) * 7.0, 0.5, 60.0],
		["v2_throw", Vector3(0, 0, -1) * 9.0 + Vector3.UP * 3.0, 0.6, 60.0],
	]
	var x: float = -40.0
	for c: Array in cases:
		var res: Array = []
		for fixed: bool in [false, true]:
			GLData.table("melee")["fling_fix"] = fixed
			var z: Zombie = _zombie(Vector3(x, 0, 0), 10000.0)
			x += 6.0
			z.set_physics_process(false)
			await get_tree().physics_frame
			await get_tree().physics_frame
			z._state_t = 2.0   # it has been chasing
			var from: Vector3 = z.global_position
			z.external_push(c[1] as Vector3, float(c[2]), PID, &"test", float(c[3]))
			var peak: float = 0.0
			var ticks: int = 0
			while z.is_pushed() and ticks < 400:
				z._state_t += 1.0 / 60.0
				z._update_push(1.0 / 60.0)
				peak = maxf(peak, z.global_position.y - from.y)
				ticks += 1
			res.append([_flat(z.global_position, from), peak, ticks, 10000.0 - z.hp])
		gut.p("fling_fix %s: old %.2f m (hop %.2f m, %d ticks, %.0f dmg) -> fixed %.2f m (hop %.2f m, %d ticks, %.0f dmg)" % [c[0],
			res[0][0], res[0][1], res[0][2], res[0][3], res[1][0], res[1][1], res[1][2], res[1][3]])
		v2[c[0]] = res
		assert_lt(float(res[0][0]), 0.5, "%s: the bug moved it under half a metre" % c[0])
		assert_gt(float(res[1][0]), float(res[0][0]) + 1.0, "%s: fixed, it is thrown" % c[0])
		assert_almost_eq(float(res[1][3]), float(c[3]), 0.5, "%s: the land damage is the same, dealt on landing" % c[0])
