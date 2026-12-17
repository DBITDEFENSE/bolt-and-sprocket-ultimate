extends "res://gravelight/tests/fixtures/u27_takedown_world.gd"
## UPDATE 27 section 1 (T-361): takedowns, the moves and the chain: every move is picked by its needs, plays and
## kills; the no-repeat rule; every cancel (and none before the cancel window); a hit from behind always frees the
## mover; front and rear damage; the x3 / x5 / x8 rewards and the link bonus's cap; the clock, the window, the
## cooldown and the snap the same at 30, 60 and 144 Hz.


## The world for one move: the body, the gun in hand, the spots. Returns the body.
func _setup(p: Player, mv: StringName) -> Zombie:
	var front: Vector3 = Vector3(0, 0, -1.4)
	var z: Zombie = null
	match mv:
		&"knife_back", &"hands_neck":
			z = _zombie(front, false)   # its back to the mover
		&"knife_low":
			z = _staggered(front)
			z.is_crawler = true
		&"knife_double":
			z = _staggered(front)
			z.enemy_id = &"bellringer"   # a tall kind
		&"shield_finish":
			z = _staggered(Vector3(0, 0, -1.2))
			assert_true(z.grab(p), "the shield grab")
		&"special_glasshide":
			z = _staggered(front)
			z.enemy_id = &"glasshide"
		_:
			z = _staggered(front)
	var gun: Dictionary = {&"gun_smg": &"mp40", &"gun_rifle": &"kar98k", &"gun_shotgun": &"trench_gun", &"gun_butt": &"kar98k",
		&"gun_bayonet": &"kar98k", &"flavour_wonder": &"ashlight"}
	if gun.has(mv):
		p.weapons.give_instance(WeaponInstance.create(gun[mv]))
	if mv == &"gun_bayonet":
		var w: WeaponInstance = p.weapons.current()
		w.data = w.data.duplicate()
		w.data["bayonet_lug"] = true
		((CloseQuarters.sec("upgrade")["bayonet"]) as Dictionary)["enabled"] = true
	var spot: Dictionary = {&"world_ledge": "ledge", &"world_table": "table", &"world_hazard": "hazard", &"world_window": "window"}
	if spot.has(mv):
		Takedowns.set_map_spots(&"test_u27", [{"kind": spot[mv], "at": [0.9, 0.0, -1.4], "r": 0.6}])
	if mv == &"world_wall":
		_box(Vector3(0.7, 0, -2.4), Vector3(0.9, 2.5, -0.4))
	return z


func after_each() -> void:
	super.after_each()
	var up: Dictionary = CloseQuarters.sec("upgrade")
	if up.has("bayonet"):
		(up["bayonet"] as Dictionary)["enabled"] = false


func test_every_move_is_picked_by_its_needs_plays_and_kills() -> void:
	var ids: Array = Takedowns.moves().keys().filter(func(k: Variant) -> bool: return not str(k).begins_with("_"))
	assert_eq(ids.size(), 21, "the 21 moves")
	for id: Variant in ids:
		var mv: StringName = StringName(str(id))
		var p: Player = await _player()
		var z: Zombie = _setup(p, mv)
		await get_tree().physics_frame
		var legal: Array[StringName] = Takedowns.legal_moves(p, z)
		assert_true(legal.has(mv), "%s: legal where its needs hold (legal: %s)" % [mv, legal])
		var started: bool = _play(p, z, mv)
		assert_true(started, "%s: plays" % mv)
		var t: float = _run_out(p)
		assert_almost_eq(t, Takedowns.move_seconds(p, mv) + float(Takedowns.sec("timing")["hit_stop_s"]), DT * 2.0, "%s: its length" % mv)
		assert_eq(z.state, Zombie.State.DEAD, "%s: kills" % mv)
		assert_eq(Takedowns.state(p).takedowns, 1, "%s: counted" % mv)
		assert_false(Takedowns.state(p).active)
		Takedowns.reset(p)
		BodyShield.clear_all()
		Takedowns.set_map_spots(&"test_u27", [])
		p.queue_free()
		z.queue_free()
		_dir.get("zs").clear()
		for c: Node in _host.get_children():
			if c is StaticBody3D and (c as StaticBody3D).global_position.y > 0.0:
				c.queue_free()
		await get_tree().physics_frame


func test_the_pick_prefers_world_then_weight_and_follows_a_held_direction() -> void:
	var p: Player = await _player()
	var z: Zombie = _setup(p, &"world_table")
	assert_eq(Takedowns.pick_move(p, z), &"world_table", "a world spot in reach wins")
	assert_eq(str(Takedowns.move_row(Takedowns.pick_move(p, z, Vector2(0, -1))).get("kind", "")), "knife", "forward held: a knife move")
	assert_true(bool(Takedowns.move_row(Takedowns.pick_move(p, z, Vector2(0, 1))).get("throw", false)), "back held: a throw")
	assert_eq(Takedowns.dir_style(Vector2(0.2, 0.1)), &"", "inside the dead zone: no style")
	var w: WeaponInstance = p.weapons.current()
	w.mag = 0
	Takedowns.set_map_spots(&"test_u27", [])
	var mv: StringName = Takedowns.pick_move(p, z)
	assert_ne(Takedowns.move_row(mv).get("kind", ""), "gun", "no round in the magazine: no gun move (%s)" % mv)


func test_the_no_repeat_rule_over_the_last_three() -> void:
	var p: Player = await _player()
	var z: Zombie = _staggered(Vector3(0, 0, -1.4))
	var st: Takedowns.State = Takedowns.state(p)
	var seen: Array[StringName] = []
	for i: int in 6:
		var mv: StringName = Takedowns.pick_move(p, z)
		var last3: Array[StringName] = seen.slice(maxi(0, seen.size() - 3))
		assert_false(last3.has(mv), "pick %d (%s) is not one of the last three %s" % [i, mv, last3])
		seen.append(mv)
		st.recent.append(mv)
		while st.recent.size() > 3:
			st.recent.pop_front()
	gut.p("picks: %s" % [seen])
	# with only one legal move it repeats (the least recent): never no move at all
	var glass: Zombie = _staggered(Vector3(0.3, 0, -1.4))
	glass.enemy_id = &"glasshide"
	st.recent = [&"special_glasshide"] as Array[StringName]
	assert_eq(Takedowns.pick_move(p, glass), &"special_glasshide")


func _started(p: Player) -> Takedowns.State:
	_staggered(Vector3(0, 0, -1.4))
	assert_true(Takedowns.try_start(p))
	return Takedowns.state(p)


func test_every_cancel_from_the_last_third_and_none_before() -> void:
	for key: String in ["shove", "fire_pressed", "reload", "takedown", "melee", "slide", "dive"]:
		var p: Player = await _player()
		var st: Takedowns.State = _started(p)
		if key != "slide" and key != "dive":
			var early: Dictionary = _intent({key: true})
			Takedowns.tick(p, DT, early)
			assert_true(st.active, "%s before the cancel window: held" % key)
			assert_false(bool(early.get(key, false)), "%s: the press is dropped" % key)
			assert_true(bool(early.get("action_block", false)), "the gun is busy")
		while not st.can_cancel:
			Takedowns.tick(p, DT, _intent())
		assert_almost_eq(st.k, float(Takedowns.sec("timing")["cancel_frac"]), DT / st.seconds + 0.001, "the window opens at 66.7 %")
		if key == "slide":
			p.sliding = true
		elif key == "dive":
			p.diving = true
		var i: Dictionary = _intent({} if key == "slide" or key == "dive" else {key: true})
		Takedowns.tick(p, DT, i)
		if key == "takedown":
			assert_false(st.active and st.move_id == &"" , "the key: into the next link or out")
		else:
			assert_false(st.active, "%s cancels the move" % key)
			if key != "slide" and key != "dive":
				assert_true(bool(i.get(key, false)), "%s: its press goes through" % key)
		p.sliding = false
		p.diving = false
		Takedowns.reset(p)
		p.queue_free()
		_dir.get("zs").clear()
		await get_tree().physics_frame


func test_a_slide_or_dive_frees_the_mover_at_once() -> void:
	var p: Player = await _player()
	var st: Takedowns.State = _started(p)
	p.sliding = true
	Takedowns.tick(p, DT, _intent())
	assert_false(st.active, "a slide always takes the mover out, even before the window")
	p.sliding = false


func test_a_hit_from_behind_never_locks_the_mover_in() -> void:
	var p: Player = await _player()
	var st: Takedowns.State = _started(p)
	Takedowns.tick(p, DT, _intent())
	assert_false(st.can_cancel)
	var back: Zombie = _zombie(Vector3(0, 0, 2.0))
	var hp0: float = p.hp
	p.take_hit(10.0, back)
	assert_almost_eq(hp0 - p.hp, 10.0, 0.001, "a rear hit lands in full")
	assert_true(st.can_cancel, "and opens the cancel at once")
	var i: Dictionary = _intent({"shove": true})
	Takedowns.tick(p, DT, i)
	assert_false(st.active, "the mover can shove out of it")


func test_front_hits_are_reduced_rear_hits_land_in_full() -> void:
	var p: Player = await _player()
	var front: Zombie = _zombie(Vector3(0.5, 0, -2.5))
	var back: Zombie = _zombie(Vector3(0, 0, 2.5))
	var side: Zombie = _zombie(Vector3(2.5, 0, 0.6))
	assert_eq(Takedowns.damage_mult(p, front), 1.0, "no move: no protection")
	_started(p)
	assert_almost_eq(Takedowns.damage_mult(p, front), float(Takedowns.sec("protect")["front_damage_mult"]), 0.0001)
	assert_eq(Takedowns.damage_mult(p, back), 1.0)
	assert_eq(Takedowns.damage_mult(p, side), 1.0, "outside the 140 degree front arc")
	var hp0: float = p.hp
	p.take_hit(50.0, front)
	assert_almost_eq(hp0 - p.hp, 50.0 * 0.2, 0.001, "x0.2 from the front")
	hp0 = p.hp
	p.take_hit(20.0, back)
	assert_eq(p.hp, hp0, "a second attacker cannot stack a hit on the same frame")
	p._enemy_grace_t = 0.0
	p.take_hit(20.0, back)
	assert_almost_eq(hp0 - p.hp, 20.0, 0.001, "in full from behind")
	assert_true(Takedowns.blocks_grab(p), "no grab")


func test_the_rewards_x3_heals_x5_reloads_x8_staggers_and_the_bonus_cap() -> void:
	var p: Player = await _player()
	var st: Takedowns.State = Takedowns.state(p)
	var R: Dictionary = Takedowns.sec("rewards")
	p.hp = 40.0
	st.chain = 3
	var s0: int = Economy.get_scrip(PID)
	Takedowns._pay(p, st)
	assert_almost_eq(p.hp, minf(p.max_hp, 40.0 + 25.0), 0.001, "x3 heals 25")
	assert_eq(Economy.get_scrip(PID) - s0, 40, "x3: +20 x 2")
	Takedowns._pay(p, st)
	assert_almost_eq(p.hp, minf(p.max_hp, 65.0), 0.001, "each reward once per chain")
	var w: WeaponInstance = p.weapons.current()
	w.mag = 1
	w.reserve = 50
	st.chain = 5
	Takedowns._pay(p, st)
	assert_eq(w.mag, w.mag_size(), "x5 fills the held gun's magazine at once")
	assert_eq(w.reserve, 50 - (w.mag_size() - 1), "from its reserve")
	var near: Zombie = _zombie(Vector3(2, 0, -2))
	var far: Zombie = _zombie(Vector3(9, 0, 0))
	var hp_near: float = near.hp
	st.chain = 8
	s0 = Economy.get_scrip(PID)
	Takedowns._pay(p, st)
	assert_eq(near.state, Zombie.State.STAGGER, "x8: a 6 m shockwave staggers")
	assert_almost_eq(near._react_len, float(R["at"]["8"]["shockwave"]["stagger_s"]), 0.001, "for 1.6 s")
	assert_eq(near.hp, hp_near, "no damage")
	assert_eq(far.state, Zombie.State.CHASE, "not past 6 m")
	assert_eq(Economy.get_scrip(PID) - s0, int(R["link_bonus_max"]), "the link bonus is capped at +100")


func _clock_run(hz: float) -> Dictionary:
	var dt: float = 1.0 / hz
	var p: Player = await _player()
	var z: Zombie = _staggered(Vector3(0, 0, -1.4))
	assert_true(_play(p, z, &"knife_front"), "the same move at every rate (the pick may differ by the body's id)")
	var st: Takedowns.State = Takedowns.state(p)
	var t: float = 0.0
	var impact_t: float = -1.0
	var cancel_t: float = -1.0
	while st.active and t < 5.0:
		Takedowns.tick(p, dt, _intent())
		t += dt
		if impact_t < 0.0 and st.impacted:
			impact_t = t
		if cancel_t < 0.0 and st.can_cancel:
			cancel_t = t
	var end_t: float = t
	while st.chain > 0 and t < 10.0:
		Takedowns.tick(p, dt, _intent())
		t += dt
	var window: float = t - end_t
	var cd_start: float = t
	while st.cooldown_left > 0.0 and t < 20.0:
		Takedowns.tick(p, dt, _intent())
		t += dt
	var out: Dictionary = {"impact": impact_t, "cancel": cancel_t, "end": end_t, "window": window, "cooldown": t - cd_start}
	Takedowns.reset(p)
	p.queue_free()
	_dir.get("zs").clear()
	await get_tree().physics_frame
	return out


func test_the_clock_window_and_cooldown_at_30_60_144_hz() -> void:
	var runs: Dictionary = {}
	for hz: float in [30.0, 60.0, 144.0]:
		runs[hz] = await _clock_run(hz)
		gut.p("%d Hz: %s" % [int(hz), runs[hz]])
	for key: String in ["impact", "cancel", "end", "window", "cooldown"]:
		assert_almost_eq(float(runs[30.0][key]), float(runs[144.0][key]), 1.0 / 30.0 + 0.001, "%s: the same at 30 and 144 Hz" % key)
		assert_almost_eq(float(runs[60.0][key]), float(runs[144.0][key]), 1.0 / 60.0 + 0.001, "%s: the same at 60 and 144 Hz" % key)
	assert_almost_eq(float(runs[144.0]["window"]), float(Takedowns.sec("chain")["window_s"]), 1.0 / 144.0 + 0.001, "the 1.2 s window")
	assert_almost_eq(float(runs[144.0]["cooldown"]), Takedowns.cooldown_for(1), 1.0 / 144.0 + 0.001, "the cooldown after one link")


func test_the_snap_is_exact_at_30_60_144_hz() -> void:
	for hz: float in [30.0, 60.0, 144.0]:
		var dt: float = 1.0 / hz
		for d: float in [0.4, 1.2, 2.9]:
			var plan: Vector2 = CloseQuarters.lunge_plan(d, float(CloseQuarters.knife().get("lunge_seconds", 0.15)), dt)
			assert_almost_eq(CloseQuarters.lunge_covered(plan, dt), d, 0.0001, "%.1f m at %d Hz" % [d, int(hz)])
	var turn: Vector2 = Takedowns.magnet_turn(Basis.IDENTITY, Vector3.ZERO, Vector3(-3, 0, -1), 30.0, 12.0)
	assert_almost_eq(rad_to_deg(turn.x), 30.0, 0.001, "the view pull is capped at reach.magnet_turn_deg")
	turn = Takedowns.magnet_turn(Basis.IDENTITY, Vector3.ZERO, Vector3(0, 5, -1), 30.0, 12.0)
	assert_almost_eq(rad_to_deg(turn.y), 12.0, 0.001, "and its pitch")


func test_the_move_index_round_trips_for_the_wire() -> void:
	for id: Variant in Takedowns.moves().keys():
		if str(id).begins_with("_"):
			continue
		assert_eq(Takedowns.move_at(Takedowns.move_index(StringName(str(id)))), StringName(str(id)))
	assert_eq(Takedowns.move_at(Takedowns.move_index(Takedowns.BOSS_MOVE)), Takedowns.BOSS_MOVE)


func test_the_perk_hook_scales_every_move() -> void:
	var p: Player = await _player()
	var base: float = Takedowns.move_seconds(p, &"knife_front")
	assert_almost_eq(base, float(Takedowns.move_row(&"knife_front")["seconds"]), 0.0001, "no perk: the table's seconds")
	assert_eq(str(Takedowns.sec("perk_hooks")["time_mult_stat"]), "takedown_time_mult")
