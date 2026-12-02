extends "res://gravelight/tests/fixtures/u27_takedown_world.gd"
## UPDATE 27 section 1 (T-361): takedowns online, the host's half (offline, a remote mover's record): a client's
## request through `_rpc_zfx` is checked, never trusted (the switch, open, reach, the claim, the boss move, the
## special move); an accepted one claims the body and the body's tick drives the record to the kill and its pay; a
## cancel lets the body go; the next link asked within the slack of the record's impact lands; the zombie's state
## int is appended (HELD's value is unchanged).

const REMOTE: int = 2


func _remote() -> Player:
	Economy.reset([PID, REMOTE])
	var q: Player = Player.new()
	q.player_id = REMOTE
	q.is_local = false
	_host.add_child(q)
	q.global_position = Vector3.ZERO
	await get_tree().physics_frame
	q.set_physics_process(false)
	return q


func _body_run(z: Zombie, seconds: float) -> void:
	var n: int = int(ceil(seconds / DT))
	for i: int in n:
		if z.state != Zombie.State.TAKEDOWN:
			return
		z._update_takedown(DT)


func test_the_state_int_is_appended() -> void:
	var keys: Array = Zombie.State.keys()
	assert_eq(keys[-1], "TAKEDOWN", "TAKEDOWN is last (the int goes over the wire)")
	assert_eq(keys[-2], "HELD", "right after HELD, whose value does not move")


func test_an_accepted_request_claims_and_the_bodys_tick_kills_and_pays() -> void:
	var q: Player = await _remote()
	var z: Zombie = _staggered(Vector3(0, 0, -1.6))
	var s0: int = Economy.get_scrip(REMOTE)
	Takedowns.host_request(q, z, Takedowns.ZFX_START, float(Takedowns.move_index(&"knife_front")))
	var st: Takedowns.State = Takedowns.state(q)
	assert_true(st.active, "accepted: the host's record of the remote move")
	assert_false(st.self_ticked, "nobody ticks it but the body")
	assert_eq(z.taken_by, q)
	assert_eq(z.state, Zombie.State.TAKEDOWN)
	_body_run(z, 2.0)
	assert_eq(z.state, Zombie.State.DEAD, "the body's tick drove the record to its kill")
	assert_gt(Economy.get_scrip(REMOTE), s0, "the kill pays the remote mover")
	assert_false(st.active, "the record ended at the kill (the body was its clock)")
	assert_gt(st.window_left, float(Takedowns.sec("chain")["window_s"]), "its window holds the rest of the move, the window and the slack")


func test_refusals_out_of_reach_not_open_claimed_wrong_move() -> void:
	var q: Player = await _remote()
	var far: Zombie = _staggered(Vector3(0, 0, -(float(Takedowns.sec("reach")["range_m"]) + float(Takedowns.sec("reach")["host_range_slack_m"]) + 0.5)))
	Takedowns.host_request(q, far, Takedowns.ZFX_START, float(Takedowns.move_index(&"knife_front")))
	assert_false(Takedowns.state(q).active, "out of reach (with the slack)")
	assert_null(far.taken_by)
	var chase: Zombie = _zombie(Vector3(0.4, 0, -1.4))
	Takedowns.host_request(q, chase, Takedowns.ZFX_START, float(Takedowns.move_index(&"knife_front")))
	assert_false(Takedowns.state(q).active, "not open")
	var glass: Zombie = _staggered(Vector3(-0.4, 0, -1.4))
	glass.enemy_id = &"glasshide"
	Takedowns.host_request(q, glass, Takedowns.ZFX_START, float(Takedowns.move_index(&"knife_front")))
	assert_false(Takedowns.state(q).active, "a special body takes only its own move")
	Takedowns.host_request(q, glass, Takedowns.ZFX_START, float(Takedowns.move_index(Takedowns.BOSS_MOVE)))
	assert_false(Takedowns.state(q).active, "the boss move only on a boss")
	var p: Player = await _player()
	var mine: Zombie = _staggered(Vector3(0.1, 0, -1.0))   # nearer than the Glasshide: the one the key takes
	assert_true(Takedowns.try_start(p), "the host's own player takes it first")
	Takedowns.host_request(q, mine, Takedowns.ZFX_START, float(Takedowns.move_index(&"knife_front")))
	assert_false(Takedowns.state(q).active, "claimed by another: refused")
	assert_eq(mine.taken_by, p)
	GLSettings.values["takedowns"] = "off"
	var z2: Zombie = _staggered(Vector3(0, 0, 1.4))
	Takedowns.host_request(q, z2, Takedowns.ZFX_START, float(Takedowns.move_index(&"knife_back")))
	assert_false(Takedowns.state(q).active, "the host's switch decides")


## T-362 (the bug): on the host, a remote mover's record ends at the kill (the body is its clock), but the mover's
## own move runs to its end on their machine: the protection lasts until then (protect_until), then goes.
func test_a_remote_movers_protection_lasts_to_the_moves_end_not_the_kill() -> void:
	var q: Player = await _remote()
	var z: Zombie = _staggered(Vector3(0, 0, -1.6))
	Takedowns.host_request(q, z, Takedowns.ZFX_START, float(Takedowns.move_index(&"knife_front")))
	var st: Takedowns.State = Takedowns.state(q)
	assert_true(Takedowns.protected(st), "protected while the move runs")
	_body_run(z, 2.0)
	assert_eq(z.state, Zombie.State.DEAD)
	assert_false(st.active, "the record ended at the kill")
	assert_true(Takedowns.protected(st), "still protected after the kill: the mover's move is not over")
	assert_true(q.hit_interceptors.has(Takedowns.interceptor()), "the interceptor stays")
	assert_true(Takedowns.blocks_grab(q), "no grab on a mover finishing a move")
	var left: float = st.protect_until - Takedowns.now_s()
	var tail: float = st.seconds * (1.0 - float(Takedowns.sec("timing")["impact_frac"]))
	assert_between(left, 0.0, tail + 0.05, "it lasts the rest of the move, no more")
	st.protect_until = Takedowns.now_s() - 0.01   # (the wall clock passes the move's end)
	Takedowns.state(q)
	assert_false(Takedowns.protected(st), "then it ends")
	assert_false(q.hit_interceptors.has(Takedowns.interceptor()), "and the interceptor goes")


func test_a_local_movers_protection_ends_with_its_move() -> void:
	var p: Player = await _player()
	var z: Zombie = _staggered(Vector3(0, 0, -1.1))
	assert_true(_play(p, z, &"knife_front"))
	_run_out(p)
	assert_false(Takedowns.protected(Takedowns.state(p)), "the mover's own move is over: no tail")


func test_a_cancel_lets_the_body_go() -> void:
	var q: Player = await _remote()
	var z: Zombie = _staggered(Vector3(0, 0, -1.6))
	Takedowns.host_request(q, z, Takedowns.ZFX_START, float(Takedowns.move_index(&"knife_front")))
	assert_true(Takedowns.state(q).active)
	Takedowns.host_request(q, z, Takedowns.ZFX_CANCEL, 0.0)
	assert_false(Takedowns.state(q).active, "cancelled before its kill")
	assert_null(z.taken_by)
	assert_eq(z.state, Zombie.State.STAGGER, "the body goes staggered")
	assert_true(z.is_active())


func test_the_next_link_within_the_slack_lands_the_records_impact() -> void:
	var q: Player = await _remote()
	var a: Zombie = _staggered(Vector3(0, 0, -1.6))
	var b: Zombie = _zombie(Vector3(0.5, 0, -2.8))
	Takedowns.host_request(q, a, Takedowns.ZFX_START, float(Takedowns.move_index(&"knife_front")))
	var st: Takedowns.State = Takedowns.state(q)
	var imp: float = st.seconds * float(Takedowns.sec("timing")["impact_frac"])
	var slack: float = float(Takedowns.sec("chain")["host_window_slack_s"])
	_body_run(a, imp - slack * 0.5)
	assert_false(st.impacted, "the record is just short of its impact (the client's move is ahead)")
	Takedowns.host_request(q, b, Takedowns.ZFX_START, float(Takedowns.move_index(&"hands_knee_elbow")))
	assert_eq(a.state, Zombie.State.DEAD, "the record's impact landed")
	assert_true(st.active and st.target == b, "and the next link started")
	assert_eq(st.chain, 1)


func test_resync_and_net_events_without_a_session_are_safe() -> void:
	var q: Player = await _remote()
	var z: Zombie = _staggered(Vector3(0, 0, -1.6))
	Takedowns.host_request(q, z, Takedowns.ZFX_START, float(Takedowns.move_index(&"knife_front")))
	Takedowns.resync(z)
	Takedowns.on_net_begin(z, REMOTE, &"knife_front")
	Takedowns.on_net_refused(z, REMOTE)
	Takedowns.on_net_end(z, q, false)
	assert_eq(z.taken_by, q, "nothing changed offline")
	Takedowns.apply_reward(q, &"heal", 10.0)
	pass_test("no session: nothing breaks")
