extends "res://gravelight/tests/fixtures/u27_takedown_world.gd"
## UPDATE 27 section 1 (T-361): takedowns, the core: the setting, the key on an open body (one move end to end and a
## chain link), each open reason, the held-melee fallback (and the knife's timing when nothing is open), the flags,
## the respect list, the boss takedowns, the claim (two movers, one body) and pool reuse.


func test_the_setting_three_values_and_the_classic_rules_switch() -> void:
	assert_true(Takedowns.enabled_for({"takedowns": "auto", "classic_rules": false}), "auto: on in Story")
	assert_false(Takedowns.enabled_for({"takedowns": "auto", "classic_rules": true}), "auto: off under Classic Rules")
	assert_true(Takedowns.enabled_for({"takedowns": "on", "classic_rules": true}), "on")
	assert_false(Takedowns.enabled_for({"takedowns": "off", "classic_rules": false}), "off")
	assert_true(GLSettings.values.has("takedowns") and GLSettings.values.has("takedown_camera"), "the settings exist")


func test_one_move_end_to_end_and_a_chain_link() -> void:
	var p: Player = await _player()
	var a: Zombie = _staggered(Vector3(0, 0, -1.8))
	var b: Zombie = _zombie(Vector3(0.6, 0, -3.2))   # a chasing body facing the mover: open only by the chain
	assert_eq(Takedowns.open_reason(a, p), &"stagger")
	assert_eq(Takedowns.target_for(p), a, "the nearest open body in the cone")
	var started: Array = []
	var chained: Array = []
	GLBus.takedown_started.connect(func(pid: int, _z: Variant, mv: StringName) -> void: started.append([pid, mv]))
	GLBus.takedown_chain.connect(func(_pid: int, n: int) -> void: chained.append(n))
	var scrip0: int = Economy.get_scrip(PID)
	Takedowns.tick(p, DT, _intent({"takedown": true}))
	var st: Takedowns.State = Takedowns.state(p)
	assert_true(st.active, "the key started a move")
	assert_eq(a.state, Zombie.State.TAKEDOWN, "the body is claimed")
	assert_eq(a.taken_by, p)
	assert_almost_eq(CloseQuarters.lunge_covered(Vector2(p._lunge_t, p._lunge_vel.length()), p.get_physics_process_delta_time()),
		1.8 - float(Takedowns.sec("reach")["snap_m"]), 0.01,
		"the knife's exact-distance lunge carries the mover to the snap distance")
	assert_true(p.hit_interceptors.has(Takedowns.interceptor()), "protected while it runs")
	assert_true(Takedowns.blocks_grab(p), "no grabs while it runs")
	# to the cancel window, then the key again: the next link (b is open by the chain)
	while not st.can_cancel:
		Takedowns.tick(p, DT, _intent())
	assert_eq(a.state, Zombie.State.DEAD, "the impact killed it")
	var pay1: int = Economy.get_scrip(PID) - scrip0
	assert_gt(pay1, 0, "the kill pays (the melee kill's pay)")
	assert_eq(Takedowns.open_reason(b, p), &"chain", "the next body is open by the chain")
	Takedowns.tick(p, DT, _intent({"takedown": true}))
	assert_true(st.active and st.target == b, "cancelled straight into the next link")
	assert_ne(st.move_id, started[0][1], "not the same move again")
	_run_out(p)
	assert_eq(b.state, Zombie.State.DEAD)
	assert_eq(chained, [1, 2], "x2")
	var bonus: int = int(Takedowns.sec("rewards")["link_bonus"])
	assert_eq(Economy.get_scrip(PID) - scrip0, pay1 * 2 + bonus, "the second link pays the kill plus the link bonus")
	assert_false(st.active)
	assert_gt(st.window_left, 0.0, "the window is open after the last kill")
	_run(p, float(Takedowns.sec("chain")["window_s"]) + 0.05)
	assert_eq(st.chain, 0, "the chain ends when the window runs out")
	assert_gt(st.cooldown_left, 0.0, "then the cooldown")
	assert_false(p.hit_interceptors.has(Takedowns.interceptor()), "the protection is gone")
	assert_eq(p.extra_move_mult(), 1.0, "and the slow walk")


func test_each_open_reason() -> void:
	var p: Player = await _player()
	var chase: Zombie = _zombie(Vector3(0, 0, -1.5))
	assert_eq(Takedowns.open_reason(chase, p), &"", "a chasing zombie facing the mover is not open")
	chase._react_len = 5.0
	chase._enter(Zombie.State.STAGGER)
	assert_eq(Takedowns.open_reason(chase, p), &"stagger")
	var down: Zombie = _zombie(Vector3(1, 0, -1.5))
	assert_true(down.knock_down(Vector3(1, 0, 0)))
	assert_eq(Takedowns.open_reason(down, p), &"stagger", "knocked down counts as staggered")
	var crip: Zombie = _zombie(Vector3(-1, 0, -1.5))
	crip.is_crawler = true
	assert_eq(Takedowns.open_reason(crip, p), &"crippled")
	var away: Zombie = _zombie(Vector3(0, 0, -1.5), false)
	assert_eq(Takedowns.open_reason(away, p), &"unaware", "its back to the mover")
	away._enter(Zombie.State.ATTACK)
	away.target = p
	assert_eq(Takedowns.open_reason(away, p), &"", "not while it swings at the mover")
	var held: Zombie = _staggered(Vector3(0, 0, -1.2))
	assert_true(held.grab(p))
	assert_eq(Takedowns.open_reason(held, p), &"held", "the mover's own body shield")
	assert_eq(Takedowns.target_for(p), held, "the held body first")
	for s: Zombie.State in [Zombie.State.EMERGE, Zombie.State.CLIMB, Zombie.State.LIFTED]:
		var z: Zombie = _zombie(Vector3(2, 0, -1.5), false)
		z.state = s
		assert_eq(Takedowns.open_reason(z, p), &"", "never in %s" % Zombie.State.keys()[s])


func test_reach_cone_and_sight() -> void:
	var p: Player = await _player()
	var far: Zombie = _staggered(Vector3(0, 0, -(float(Takedowns.sec("reach")["range_m"]) + 0.4)))
	assert_null(Takedowns.target_for(p), "out of reach")
	var aside: Zombie = _staggered(Vector3(2.0, 0, -0.5))
	assert_null(Takedowns.target_for(p), "outside the cone")
	far.queue_free()
	aside.queue_free()
	await get_tree().process_frame
	var hid: Zombie = _staggered(Vector3(0, 0, -2.2))
	_box(Vector3(-1, 0, -1.3), Vector3(1, 3, -1.1))
	await get_tree().physics_frame
	assert_null(Takedowns.target_for(p), "a wall between: no line of sight")
	assert_false(Takedowns.try_start(p), "nothing to take")
	assert_eq(hid.state, Zombie.State.STAGGER)


func test_the_held_melee_fallback_and_the_knifes_timing_when_nothing_is_open() -> void:
	var p: Player = await _player()
	# nothing open: the melee press passes on the same tick, untouched
	var i: Dictionary = _intent({"melee": true, "melee_held": true})
	Takedowns.tick(p, DT, i)
	assert_true(bool(i["melee"]), "no open body: the knife swings at once, as before")
	var z: Zombie = _staggered(Vector3(0, 0, -1.6))
	# an open body: a tap still swings (after the release), a hold takes it down
	i = _intent({"melee": true, "melee_held": true})
	Takedowns.tick(p, DT, i)
	assert_false(bool(i["melee"]), "the knife waits to see whether the key is held")
	i = _intent({"melee_held": false})
	Takedowns.tick(p, DT, i)
	assert_true(bool(i["melee"]), "let go early: the knife swings")
	assert_false(Takedowns.state(p).active)
	i = _intent({"melee": true, "melee_held": true})
	Takedowns.tick(p, DT, i)
	var hold: float = float(Takedowns.sec("reach")["hold_melee_s"])
	var t: float = 0.0
	while not Takedowns.state(p).active and t < hold + 0.2:
		Takedowns.tick(p, DT, _intent({"melee_held": true}))
		t += DT
	assert_true(Takedowns.state(p).active, "held: the takedown")
	assert_almost_eq(t, hold, DT * 1.5, "after reach.hold_melee_s")
	assert_eq(z.state, Zombie.State.TAKEDOWN)


func test_the_switch_off_and_classic_rules() -> void:
	var p: Player = await _player()
	var z: Zombie = _staggered(Vector3(0, 0, -1.6))
	GLSettings.values["takedowns"] = "off"
	assert_false(Takedowns.try_start(p), "off")
	GLSettings.values["takedowns"] = "auto"
	GLSettings.values["classic_rules"] = true
	assert_false(Takedowns.try_start(p), "auto under Classic Rules")
	var i: Dictionary = _intent({"melee": true, "melee_held": true})
	Takedowns.tick(p, DT, i)
	assert_true(bool(i["melee"]), "off: the knife is untouched")
	assert_eq(z.state, Zombie.State.STAGGER)


func test_the_flags_per_enemy_id() -> void:
	var rows: Dictionary = Takedowns.sec("enemy_flags")
	var enemies: Dictionary = GLData.table("enemies")["enemies"] as Dictionary
	for id: Variant in enemies.keys():
		if str(id).begins_with("_") or not (enemies[id] is Dictionary):
			continue
		assert_true(rows.has(str(id)), "enemies.json %s has a takedown flag row" % id)
	for id: Variant in rows.keys():
		if str(id).begins_with("_"):
			continue
		var r: Dictionary = rows[id] as Dictionary
		assert_true(["full", "special", "immune"].has(str(r.get("flag", ""))), "%s: a known flag" % id)
		if str(r["flag"]) != "full":
			assert_true(str(r.get("why", "")) != "", "%s: says why" % id)
		if str(r["flag"]) == "special":
			assert_true(Takedowns.moves().has(str(r.get("special_move", ""))), "%s: its special move exists" % id)
	var p: Player = await _player()
	var glass: Zombie = _staggered(Vector3(0, 0, -1.4))
	glass.enemy_id = &"glasshide"
	assert_eq(Takedowns.legal_moves(p, glass), [&"special_glasshide"] as Array[StringName], "a Glasshide: only its own longer move")
	assert_gt(float(Takedowns.move_row(&"special_glasshide")["seconds"]), 1.1, "longer")
	var cell: Zombie = _staggered(Vector3(1, 0, -1.4))
	cell.enemy_id = &"backorder"
	assert_false(Takedowns.legal(cell), "an immune kind")
	assert_eq(Takedowns.open_reason(cell, p), &"")
	var wing: Zombie = _staggered(Vector3(-1, 0, -1.4))
	wing.set_meta("wing_climber", true)
	assert_false(Takedowns.legal(wing), "a wing climber (by its meta)")


func test_the_respect_list() -> void:
	var p: Player = await _player()
	for m: String in ["person", "hard_truth_pid"]:
		var z: Zombie = _staggered(Vector3(0, 0, -1.4))
		z.set_meta(m, "x" if m != "hard_truth_pid" else 2)
		assert_false(Takedowns.legal(z), "never a body carrying %s" % m)
		assert_false(Takedowns.try_start(p), "the key does nothing on it")
		z.queue_free()
		_dir.get("zs").erase(z)
	var scripted: Zombie = _staggered(Vector3(0, 0, -1.4))
	scripted.forced_target = p
	assert_false(Takedowns.legal(scripted), "a scripted body (Jakub's breakout zombie)")
	assert_false(Takedowns.legal(p), "a player (Jakub is one) is never a target")
	assert_false(Takedowns.legal(Node3D.new()), "nor any other node")
	var zscript: Script = load("res://gravelight/enemies/zombie.gd")
	for path: String in ["res://gravelight/player/player.gd", "res://gravelight/bots/soldier.gd", "res://gravelight/world/people/npc_life.gd",
			"res://gravelight/world/people/person_rig.gd", "res://gravelight/world/map_companion.gd"]:
		var s: Script = load(path)
		var chain_has_zombie: bool = false
		while s != null:
			if s == zscript:
				chain_has_zombie = true
			s = s.get_base_script()
		assert_false(chain_has_zombie, "%s is not a Zombie (companions, civilians, survivors, Jakub)" % path)
	var bosses: Dictionary = Takedowns.sec("boss")["bosses"] as Dictionary
	for id: String in ["cousin_hammer", "cousin_reach", "cousin_alix", "paul", "the_slender", "slender"]:
		assert_true(bosses.has(id), "%s has a row" % id)
		assert_false(bool((bosses[id] as Dictionary).get("ok", true)), "%s: no boss takedown (a real person's likeness)" % id)


func test_boss_rows_and_a_boss_takedown() -> void:
	var bosses: Dictionary = Takedowns.sec("boss")["bosses"] as Dictionary
	for id: Variant in bosses.keys():
		if str(id).begins_with("_"):
			continue
		var r: Dictionary = bosses[id] as Dictionary
		if not bool(r.get("ok", false)):
			assert_true(str(r.get("why", "")) != "", "skipped boss %s says why" % id)
		else:
			assert_true(str(r.get("move", "")) != "", "boss %s has its move's name" % id)
	var p: Player = await _player()
	var boss: HorseBoss = HorseBoss.new()
	_host.add_child(boss)
	boss.spawn_horse(Vector3(0, 0, -3.0), 1000.0)
	boss.set_physics_process(false)
	boss.global_position = Vector3(0, 0, -3.0)
	boss.look_at(Vector3(0, 0, 0), Vector3.UP)
	_dir.get("zs").append(boss)
	assert_true(CloseQuarters.is_boss(boss))
	assert_true(bool(Takedowns.boss_row(boss).get("ok", false)), "the Totenross has a boss takedown (%s)" % CloseQuarters.flag_id(boss))
	assert_true(Takedowns.legal(boss))
	boss.bstate = HomageBoss.B.MOVE
	assert_eq(Takedowns.open_reason(boss, p), &"", "not outside its weak phase")
	boss.bstate = HomageBoss.B.STAGGER
	assert_eq(Takedowns.open_reason(boss, p), &"stagger", "staggered in its weak phase")
	assert_eq(Takedowns.pick_move(p, boss), Takedowns.BOSS_MOVE)
	var hp0: float = boss.hp
	assert_true(Takedowns.try_start(p))
	assert_eq(boss.taken_by, p, "claimed, its own state machine kept")
	assert_ne(boss.state, Zombie.State.TAKEDOWN)
	_run_out(p)
	var frac: float = float(Takedowns.sec("boss")["health_frac"])
	assert_almost_eq(hp0 - boss.hp, boss.max_hp * frac, 0.01, "exactly boss.health_frac of its health, never an instant kill")
	assert_gt(boss.hp, 0.0)
	assert_null(boss.taken_by)
	Takedowns.state(p).cooldown_until = -1000.0
	_run(p, float(Takedowns.sec("chain")["window_s"]) + 0.1)
	Takedowns.state(p).cooldown_until = -1000.0
	boss.bstate = HomageBoss.B.STAGGER
	boss.taken_by = null
	assert_false(Takedowns.boss_ready(boss), "its own cooldown")
	assert_false(Takedowns.try_start(p), "no second one inside boss.cooldown_s")


func test_the_claim_two_movers_one_body() -> void:
	var p: Player = await _player()
	var q: Player = Player.new()
	q.player_id = 2
	q.bot_driven = true
	_host.add_child(q)
	q.global_position = Vector3(0.5, 0, 0)
	await get_tree().physics_frame
	q.set_physics_process(false)
	var z: Zombie = _staggered(Vector3(0.2, 0, -1.6))
	assert_true(Takedowns.try_start(p), "the first mover gets it")
	assert_eq(z.taken_by, p)
	assert_eq(Takedowns.open_reason(z, q), &"", "closed to the second")
	assert_false(z.begin_takedown(q, &"knife_front"), "the claim refuses a second mover")
	assert_false(Takedowns.try_start(q))
	_run_out(p)
	assert_eq(z.state, Zombie.State.DEAD)
	assert_false(Takedowns.state(q).active)


func test_pool_reuse_clears_the_claim() -> void:
	var p: Player = await _player()
	var z: Zombie = _staggered(Vector3(0, 0, -1.6))
	assert_true(Takedowns.try_start(p))
	assert_eq(z.state, Zombie.State.TAKEDOWN)
	z.takedown_boss_at = 5.0
	z.deactivate()
	assert_null(z.taken_by, "reuse clears the mover")
	assert_eq(z.taken_move, &"")
	assert_eq(z.takedown_boss_at, -1000.0)
	z.activate({"enemy_id": "ganger", "tier": "walk", "health": 400.0, "variant": "soldier"}, _spawn, null)
	assert_ne(z.state, Zombie.State.TAKEDOWN)
	_run(p, 0.2)
	assert_false(Takedowns.state(p).active, "the move let go of a body that went back to the pool")
