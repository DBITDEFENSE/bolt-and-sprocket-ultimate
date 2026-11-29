extends GutTest
## T-292 parkour: wall runs, wall jumps (never twice off one wall), the higher climb, speed vaults, the landing slide,
## the air cone, trick-shot pay, the zip line ridden up and let go of, and the quieter squad from round 4. The body is
## a player in bot mode (Player.drive_bot with a MoveIntent) with pk_test on, so the shared movement code runs without
## the input map.

const DT: float = 1.0 / 60.0

var _host: Node3D
var _p: Player
var _mi: MoveIntent
var _mv: Dictionary


func before_each() -> void:
	GameState.gravity_scale = 1.0
	_host = Node3D.new()
	add_child_autofree(_host)
	_box(Vector3(-40, -1, -60), Vector3(40, 0, 40))         # the floor
	_box(Vector3(1.0, 0, -50), Vector3(1.5, 4.0, 10))        # a tall wall along x = 1 (run north beside it)
	_box(Vector3(-20, 0, -42), Vector3(-10, 4.0, -41.5))     # a second tall wall, facing south at z = -41.5
	_box(Vector3(-8, 0, 12), Vector3(-4, 1.9, 14))           # a 1.9 m ledge, its south face at z = 12... (north of +z spawn)
	_box(Vector3(10, 0, 4.0), Vector3(14, 1.0, 4.3))         # a thin 1 m rail across x 10..14 at z = 4
	_p = Player.new()
	_p.bot_driven = true
	_p.pk_test = true
	_host.add_child(_p)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_mv = (GLData.table("movement") as Dictionary).duplicate(true)
	_p.set("_mv", _mv)
	_mi = MoveIntent.new()
	await _frames(3)


func after_each() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _box(a: Vector3, b: Vector3) -> void:
	var body: StaticBody3D = StaticBody3D.new()
	var cs: CollisionShape3D = CollisionShape3D.new()
	var bs: BoxShape3D = BoxShape3D.new()
	bs.size = (b - a).abs()
	cs.shape = bs
	body.add_child(cs)
	_host.add_child(body)
	body.global_position = (a + b) * 0.5


func _frames(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


func _tick(n: int = 1) -> void:
	for i: int in n:
		await get_tree().physics_frame
		_p.drive_bot(DT, _mi)
		_mi.jump_pressed = false
		_mi.crouch_pressed = false


func _put(pos: Vector3, yaw: float = 0.0) -> void:
	_p.global_position = pos
	_p.velocity = Vector3.ZERO
	_p.rotation.y = yaw
	_mi.clear()
	await _tick(10)


## Sprint north for `run` ticks, jump, and count the ticks until the feet are back on the floor.
func _sprint_jump_air_ticks(x: float, run: int) -> int:
	await _put(Vector3(x, 0.02, 8.0))
	_mi.move = Vector2(0, -1)
	_mi.sprint_held = true
	await _tick(run)
	_mi.jump_pressed = true
	await _tick(3)
	var air: int = 3
	while not _p.is_on_floor() and air < 300:
		await _tick()
		air += 1
	return air


func test_the_tunables_are_data_and_bots_keep_the_old_movement() -> void:
	var P: Dictionary = _mv.get("parkour", {})
	assert_true(bool(P.get("enabled", false)), "parkour on")
	assert_gt(float(P.get("wallrun_max_s", 0.0)), 0.5, "a wall run lasts")
	assert_gte(int(P.get("walljumps", 0)), 1, "wall jumps per airtime")
	assert_gt(float((_mv.get("mantle", {}) as Dictionary).get("climb_max_h", 0.0)), float((_mv.get("mantle", {}) as Dictionary).get("max_h", 9.0)), "humans climb higher than bots")
	_p.pk_test = false
	assert_false(_p.call("_pk_on"), "a bot-driven body has no parkour")
	_p.pk_test = true
	assert_true(_p.call("_pk_on"))


func test_a_wall_run_keeps_you_up_far_longer_than_a_jump() -> void:
	var plain: int = await _sprint_jump_air_ticks(-12.0, 40)   # (no wall out there)
	assert_eq(_p.wall_runs, 0, "no wall, no run")
	var ran: int = await _sprint_jump_air_ticks(0.45, 40)
	assert_eq(_p.wall_runs, 1, "the run along the wall started")
	assert_gt(ran, plain + 30, "airborne %d ticks on the wall vs %d for the plain jump" % [ran, plain])


func test_a_jump_off_a_wall_run_kicks_away_and_keeps_the_pace() -> void:
	await _put(Vector3(0.45, 0.02, 8.0))
	_mi.move = Vector2(0, -1)
	_mi.sprint_held = true
	await _tick(40)
	_mi.jump_pressed = true
	var n: int = 0
	while not _p.wallrunning and n < 30:
		await _tick()
		n += 1
	assert_true(_p.wallrunning, "on the wall")
	await _tick(12)
	_mi.jump_pressed = true
	await _tick()
	assert_false(_p.wallrunning, "off the wall")
	assert_eq(_p.wall_jumps, 1, "one wall jump")
	assert_lt(_p.velocity.x, -3.0, "kicked out from the wall (its normal is -x): %.2f" % _p.velocity.x)
	assert_lt(_p.velocity.z, -4.0, "the run's pace along the wall is kept: %.2f" % _p.velocity.z)
	assert_gt(_p.velocity.y, 3.0, "and up")


func test_one_wall_cannot_be_climbed_by_repeating_and_the_budget_runs_out() -> void:
	await _put(Vector3(0.45, 0.02, 0.0))                     # on the floor: the air budget is full
	_p.global_position = Vector3(0.45, 1.5, 0.0)
	_p.velocity = Vector3.ZERO
	assert_true(_p.call("_try_wall_jump", Vector3.ZERO), "a wall within reach in the air: jumped")
	assert_lt(_p.velocity.x, 0.0, "away from it")
	_p.global_position = Vector3(0.45, 1.8, -0.5)
	_p.velocity = Vector3.ZERO
	assert_false(_p.call("_try_wall_jump", Vector3.ZERO), "the same stretch of wall again: refused")
	_p.global_position = Vector3(-15.0, 1.5, -41.5 + 0.45)   # another wall
	_p.velocity = Vector3.ZERO
	assert_true(_p.call("_try_wall_jump", Vector3.ZERO), "a different wall: jumped")
	_p.global_position = Vector3(0.45, 1.5, 6.0)             # back to the first wall, far along it
	_p.velocity = Vector3.ZERO
	assert_false(_p.call("_try_wall_jump", Vector3.ZERO), "two per airtime: the budget is spent")
	_p.global_position = Vector3(-12.0, 1.5, 20.0)           # open air
	assert_false(_p.call("_try_wall_jump", Vector3.ZERO), "no wall, no wall jump")


func test_a_human_climbs_a_head_high_ledge_a_bot_does_not() -> void:
	await _put(Vector3(-6.0, 0.02, 11.4), PI)                # facing +z (north here is the ledge at z = 12)
	_p.pk_test = false
	_mi.jump_pressed = true
	await _tick()
	assert_false(_p.mantling, "a bot's mantle stops at max_h")
	await _tick(60)
	await _put(Vector3(-6.0, 0.02, 11.4), PI)
	_p.pk_test = true
	_mi.jump_pressed = true
	await _tick()
	assert_true(_p.mantling, "climbing the 1.9 m ledge")
	assert_gt(float(_p.get("_mantle_dur")), float((_mv.get("mantle", {}) as Dictionary).get("seconds", 0.4)) + 0.1, "a high climb takes longer")
	await _tick(80)
	assert_almost_eq(_p.global_position.y, 1.9, 0.1, "on top")


func test_sprinting_into_a_rail_vaults_it_without_a_jump_and_keeps_the_speed() -> void:
	await _put(Vector3(12.0, 0.02, 12.0))
	_mi.move = Vector2(0, -1)
	_mi.sprint_held = true
	var before: int = _p.mantles
	var vaulted: bool = false
	var exit_speed: float = 0.0
	for i: int in 150:
		await _tick()
		if _p.mantles > before and not vaulted and not _p.mantling:
			vaulted = true
			exit_speed = _p.horizontal_speed()
	assert_true(vaulted, "vaulted the rail")
	assert_lt(_p.global_position.z, 3.5, "landed beyond it")
	assert_gt(exit_speed, float(GLData.table("player")["walk_speed"]), "left at run speed (%.2f m/s)" % exit_speed)


func test_crouch_in_the_air_at_speed_slides_out_of_the_landing() -> void:
	await _put(Vector3(-12.0, 0.02, 8.0))
	_mi.move = Vector2(0, -1)
	_mi.sprint_held = true
	await _tick(40)
	_mi.jump_pressed = true
	await _tick(8)
	_mi.crouch_pressed = true
	await _tick()
	assert_gt(float(_p.get("_slide_queued")), 0.0, "queued")
	var slid: bool = false
	for i: int in 60:
		await _tick()
		slid = slid or _p.sliding
	assert_true(slid, "slid on landing")


func test_the_air_cone_is_small_aimed_and_halved_on_a_wall() -> void:
	await _put(Vector3(-12.0, 0.02, 8.0))
	assert_eq(_p.air_spread_deg(0.0), 0.0, "none on the floor")
	_p.global_position.y = 3.0
	await _frames(1)
	_p.velocity = Vector3(0, -1, 0)
	_p.move_and_slide()
	var hip: float = _p.air_spread_deg(0.0)
	var aimed: float = _p.air_spread_deg(1.0)
	assert_almost_eq(hip, float(_mv.get("air_spread_deg", 0.0)), 0.001, "hip in the air")
	assert_lt(aimed, hip * 0.5, "most of it gone aimed: a mid-air scope shot lands")
	_p.wallrunning = true
	assert_almost_eq(_p.air_spread_deg(0.0), hip * float((_mv.get("parkour", {}) as Dictionary).get("wallrun_spread_mult", 1.0)), 0.001, "halved on a wall")
	_p.wallrunning = false


func test_trick_kills_pay_one_slip_and_a_plain_kill_pays_nothing_extra() -> void:
	await _put(Vector3(-12.0, 0.02, 8.0))
	assert_eq(str(_p.trick_kind()[0]), "", "standing: no trick")
	_p.sliding = true
	assert_eq(str(_p.trick_kind()[0]), "SLIDE KILL")
	_p.sliding = false
	_p.wallrunning = true
	assert_eq(int(_p.trick_kind()[1]), int(((_mv["parkour"] as Dictionary)["trick"] as Dictionary)["wallrun"]), "a wall-run kill")
	watch_signals(GLBus)
	_p.call("_on_enemy_killed_pk", &"shambler", &"head", &"m1911", _p.player_id)
	_p.call("_on_enemy_killed_pk", &"shambler", &"body", &"m1911", _p.player_id)
	_p.call("_on_enemy_killed_pk", &"shambler", &"body", &"m1911", _p.player_id + 99)   # someone else's kill
	assert_eq(_p.trick_kills, 2)
	_p.call("_trick_tick", 1.0)
	assert_signal_emit_count(GLBus, "bonus_awarded", 1, "two trick kills, one slip")
	var args: Array = get_signal_parameters(GLBus, "bonus_awarded")
	assert_eq(args[1], &"trick")
	assert_string_contains(str(args[3]), "x2")
	_p.wallrunning = false


func test_a_zip_line_is_ridden_up_to_the_deck_and_can_be_let_go_of() -> void:
	_box(Vector3(-3, 7.0, -2), Vector3(1, 7.3, 2))           # the tower deck under the anchor
	var z: ZipLine = ZipLine.new()
	z.end_pos = Vector3(12, 2.75, 0)
	z.to_pos = Vector3(11.3, 0.0, 0)
	z.position = Vector3(0, 10, 0)
	_host.add_child(z)
	await _frames(2)
	assert_not_null(z.foot, "a use spot at the low post")
	assert_almost_eq(z.foot.global_position.distance_to(z.to_pos), 0.0, 0.01)
	assert_true(z.top_landing().is_finite(), "the deck was found")
	assert_almost_eq(z.top_landing().y, 7.3, 0.05)
	await _put(Vector3(11.3, 0.02, 0.0))
	assert_true(z.can_ride_up(_p, true))
	z.ride(_p, true)
	var n: int = 0
	var top: float = 0.0
	while z.is_riding(_p) and n < 900:
		await _frames(1)
		top = maxf(top, _p.global_position.y)
		n += 1
	assert_false(z.is_riding(_p), "the ride ended (%d ticks)" % n)
	assert_almost_eq(_p.global_position.y, 7.3, 0.1, "set down on the deck")
	assert_lt(_p.global_position.distance_to(z.top_landing()), 0.2)
	assert_null(_p.carry, "carried no more")
	_p.zip_release(Vector3(4, 2, 0))
	assert_eq(_p.velocity, Vector3(4, 2, 0), "a let-go keeps the trolley's speed")
	assert_true(bool(_p.get("_pk_chain")), "and counts as a chain move")


func test_a_line_whose_deck_is_missing_offers_no_ride_up() -> void:
	var z: ZipLine = ZipLine.new()
	z.end_pos = Vector3(30, 2.75, 30)
	z.to_pos = Vector3(29.3, 0.0, 30)
	z.position = Vector3(18, 30, 30)                         # nothing under the anchor for 8 m
	_host.add_child(z)
	await _frames(2)
	assert_false(z.can_ride_up(_p, false), "no deck: no ride up")
	assert_eq(z.foot.get_prompt(_p), "", "and no prompt")


func test_the_squad_is_quieter_from_round_four() -> void:
	var cc: Dictionary = (GLData.table("bots") as Dictionary).get("callouts", {})
	assert_false(BotSquad.quiet_round(cc, 3), "round 3 as before")
	assert_true(BotSquad.quiet_round(cc, 4))
	var early: float = BotSquad.callout_chance(cc, "WINDOW_OPEN", "WINDOW_OPEN", 2)
	var late: float = BotSquad.callout_chance(cc, "WINDOW_OPEN", "WINDOW_OPEN", 6)
	assert_lt(late, early * 0.6, "window calls rarer late (%.2f vs %.2f)" % [late, early])
	assert_eq(BotSquad.callout_chance(cc, "DOWN", "DOWN", 9), float((cc["chance"] as Dictionary)["DOWN"]), "downs are always called")
	var one: float = BotSquad.callout_gap(cc, 2, 1)
	var three: float = BotSquad.callout_gap(cc, 2, 3)
	assert_almost_eq(one, float(cc["cooldown_s"]), 0.001)
	assert_gt(three, one * 1.4, "more bots, longer gaps")
	assert_gt(BotSquad.callout_gap(cc, 6, 3), three * 1.3, "and longer again late")
