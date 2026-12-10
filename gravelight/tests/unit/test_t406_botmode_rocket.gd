extends GutTest
## T-406: in bot mode a stuck agent gets out with the jetpack (Rocket Man's rocket jump; BotRocketJump,
## player_bot.json rocket_unstick). The decision (verdict), the purchase rule (buy_wanted), the aim along the path,
## the landing guard, and a body in a world of its own (a SubViewport with own_world_3d): the headroom ray under a
## low ceiling and in the open, the charges the agent ticks for itself, and the press through Player.try_rocket_jump
## for a bot-driven body (pk_test off: the hook T-406 added), which leaves the owner's hint counter alone.

const DT: float = 1.0 / 60.0
const PID: int = 1

var cc: Dictionary = {}
var _vp: SubViewport
var _host: Node3D
var _p: Player
var _mi: MoveIntent
var _phase0: int = -1


func before_all() -> void:
	cc = BotRocketJump.cfg()


## The state of an agent stuck long enough, holding Rocket Man with a charge, in the open: the verdict is "use".
func _ok() -> Dictionary:
	return {"stuck": true, "since_nudge_s": float(cc["after_nudge_s"]) + 0.1, "playing": true, "downed": false, "vehicle": false,
		"climbing": false, "event": &"", "has_perk": true, "charges": 1, "gap_ok": true, "on_floor": true,
		"headroom_m": float(cc["min_headroom_m"]) + 0.5, "aim_ok": true, "in_bounds": true, "zone_ok": true}


func _with(k: String, v: Variant) -> Dictionary:
	var s: Dictionary = _ok()
	s[k] = v
	return s


# ---------------------------------------------------------------- the data

func test_the_numbers_are_in_the_bot_mode_table() -> void:
	for k: String in ["enabled", "after_nudge_s", "min_headroom_m", "aim_ahead_m", "max_burn_s", "free_m", "free_gain_m", "roof_walk_s", "retry_gap_s", "buy_after_stuck"]:
		assert_true(cc.has(k), "player_bot.json rocket_unstick.%s" % k)
	assert_gt(float(cc["after_nudge_s"]), 0.0, "after the nudge, never instead of it")
	assert_lt(float(cc["after_nudge_s"]), float((BotLocomotion.cfg()["stuck"] as Dictionary)["giveup_after_nudge_s"]),
		"before the ladder tells the brain it gave up (and long before its teleports)")
	assert_eq(int(cc["buy_after_stuck"]), 2, "stuck twice in a match before it buys")


# ---------------------------------------------------------------- the decision

func test_stuck_long_enough_with_the_perk_and_headroom_uses_it() -> void:
	assert_eq(BotRocketJump.verdict(_ok(), cc), &"use")


func test_never_when_not_stuck() -> void:
	assert_eq(BotRocketJump.verdict(_with("stuck", false), cc), &"not_stuck", "everything else ready, not stuck: never")
	assert_eq(BotRocketJump.verdict(_with("since_nudge_s", float(cc["after_nudge_s"]) - 0.5), cc), &"not_yet",
		"the ladder's own steps (re-plan, the nudge) get their time first")
	var off: Dictionary = cc.duplicate()
	off["enabled"] = false
	assert_eq(BotRocketJump.verdict(_ok(), off), &"off", "the table's switch")


func test_not_without_headroom() -> void:
	assert_eq(BotRocketJump.verdict(_with("headroom_m", float(cc["min_headroom_m"]) - 0.1), cc), &"no_headroom", "a low ceiling: it gains nothing")


func test_not_downed_in_a_vehicle_climbing_or_in_an_event() -> void:
	assert_eq(BotRocketJump.verdict(_with("downed", true), cc), &"downed")
	assert_eq(BotRocketJump.verdict(_with("vehicle", true), cc), &"vehicle", "a vehicle, a ladder, a zip line, the horse (Player.carry)")
	assert_eq(BotRocketJump.verdict(_with("climbing", true), cc), &"climbing", "a mantle or a wall run")
	assert_eq(BotRocketJump.verdict(_with("event", &"cutscene"), cc), &"cutscene")
	assert_eq(BotRocketJump.verdict(_with("event", &"takedown"), cc), &"takedown")
	assert_eq(BotRocketJump.verdict(_with("playing", false), cc), &"not_playing")


func test_not_without_the_perk_a_charge_or_a_safe_aim() -> void:
	assert_eq(BotRocketJump.verdict(_with("has_perk", false), cc), &"no_perk")
	assert_eq(BotRocketJump.verdict(_with("charges", 0), cc), &"no_charge", "recharging")
	assert_eq(BotRocketJump.verdict(_with("gap_ok", false), cc), &"not_yet", "just landed from the last one")
	assert_eq(BotRocketJump.verdict(_with("on_floor", false), cc), &"airborne")
	assert_eq(BotRocketJump.verdict(_with("aim_ok", false), cc), &"no_aim")
	assert_eq(BotRocketJump.verdict(_with("in_bounds", false), cc), &"off_map", "the bounds guard's map")
	assert_eq(BotRocketJump.verdict(_with("zone_ok", false), cc), &"shut_zone", "never over a paid door")


# ---------------------------------------------------------------- the purchase

func test_stuck_twice_and_can_afford_plans_the_purchase() -> void:
	# map 0's plan still has four perks to buy; the cap is 6 with none drunk
	assert_true(BotRocketJump.buy_wanted(2, false, true, false, 6, 4, 3000, 2500, 300, 3, 2, cc), "stuck twice, 3000 Scrip: next in the plan")
	assert_false(BotRocketJump.buy_wanted(1, false, true, false, 6, 4, 9000, 2500, 300, 3, 2, cc), "stuck once: not yet (no bot-mode match buys it at the start)")
	assert_false(BotRocketJump.buy_wanted(0, false, true, false, 6, 4, 9000, 2500, 300, 3, 2, cc), "never stuck: never")
	assert_false(BotRocketJump.buy_wanted(2, false, true, false, 6, 4, 2700, 2500, 300, 3, 2, cc), "the price but not the reserve")
	assert_false(BotRocketJump.buy_wanted(2, true, true, false, 6, 4, 9000, 2500, 300, 3, 2, cc), "it has it")
	assert_false(BotRocketJump.buy_wanted(2, false, false, false, 6, 4, 9000, 2500, 300, 3, 2, cc), "no machine on this map")
	assert_false(BotRocketJump.buy_wanted(2, false, true, true, 6, 4, 9000, 2500, 300, 3, 2, cc), "the plan's step is firm (Ironhide)")
	assert_false(BotRocketJump.buy_wanted(2, false, true, false, 4, 4, 9000, 2500, 300, 3, 2, cc), "it would take a planned perk's slot")
	assert_false(BotRocketJump.buy_wanted(2, false, true, false, 6, 4, 9000, 2500, 300, 1, 2, cc), "before perk_min_round")
	var no_buy: Dictionary = cc.duplicate()
	no_buy["buy"] = false
	assert_false(BotRocketJump.buy_wanted(2, false, true, false, 6, 4, 9000, 2500, 300, 3, 2, no_buy), "the table's buy switch")


# ---------------------------------------------------------------- the aim and the landing

func test_the_aim_is_ahead_along_the_path() -> void:
	var path: PackedVector3Array = PackedVector3Array([Vector3(0, 0, 0), Vector3(1, 0, 0), Vector3(1, 0, 5)])
	var a: Vector3 = BotRocketJump.aim_along(path, 3.0)
	assert_almost_eq(a.x, 1.0, 0.001)
	assert_almost_eq(a.z, 2.0, 0.001, "1 m east, then 2 m along the bend")
	assert_eq(BotRocketJump.aim_along(path, 50.0), Vector3(1, 0, 5), "a short path: its end")
	assert_eq(BotRocketJump.aim_along(PackedVector3Array([Vector3.ZERO]), 3.0), Vector3.INF, "no path past the body")


func test_a_landing_in_a_shut_zone_or_on_a_roof_goes_back() -> void:
	assert_false(BotRocketJump.landing_illegal(&"yard", &"yard", false, true, 0.0, 0.0, 0.0, 1.8), "the same zone, shut or not (it stood there)")
	assert_true(BotRocketJump.landing_illegal(&"yard", &"stable", false, true, 0.0, 0.0, 0.0, 1.8), "into a shut zone: a paid door skipped")
	assert_false(BotRocketJump.landing_illegal(&"yard", &"stable", true, true, 0.0, 0.0, 0.0, 1.8), "into an open zone")
	assert_true(BotRocketJump.landing_illegal(&"yard", &"", true, true, 0.0, 0.0, 0.0, 1.8), "out of every zone from one")
	assert_true(BotRocketJump.landing_illegal(&"", &"", true, false, 3.0, 0.0, 0.0, 1.8), "on a roof 3 m over the navmesh")
	assert_false(BotRocketJump.landing_illegal(&"", &"", true, false, 3.0, 0.0, 2.5, 1.8), "a deck no higher than the take-off")


# ---------------------------------------------------------------- a body

func _world() -> void:
	GameState.gravity_scale = 1.0
	GameState.player_ids = [PID]
	PerkManager.reset_match()
	PerkManager.meta_gate_override = 0
	_phase0 = GameState.phase
	GameState.phase = GameState.Phase.PLAYING   # (Player.try_rocket_jump: only in play)
	_vp = SubViewport.new()
	_vp.own_world_3d = true
	_vp.size = Vector2i(8, 8)
	_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child_autofree(_vp)
	_host = Node3D.new()
	_vp.add_child(_host)
	_box(Vector3(-40, -1, -40), Vector3(40, 0, 40))   # the floor
	_p = Player.new()
	_p.player_id = PID
	_p.bot_driven = true
	_host.add_child(_p)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_mi = MoveIntent.new()
	_p.global_position = Vector3(0, 0.02, 0)
	await _tick(10)


func after_each() -> void:
	PerkManager.meta_gate_override = -1
	PerkManager.reset_match()
	if _phase0 >= 0:
		GameState.phase = _phase0 as GameState.Phase
		_phase0 = -1


func _box(a: Vector3, b: Vector3) -> void:
	var body: StaticBody3D = StaticBody3D.new()
	var cs: CollisionShape3D = CollisionShape3D.new()
	var bs: BoxShape3D = BoxShape3D.new()
	bs.size = (b - a).abs()
	cs.shape = bs
	body.add_child(cs)
	_host.add_child(body)
	body.global_position = (a + b) * 0.5


func _tick(n: int = 1) -> void:
	for i: int in n:
		await get_tree().physics_frame
		_p.drive_bot(DT, _mi)


func test_the_headroom_ray_sees_a_low_ceiling() -> void:
	await _world()
	var rj: BotRocketJump = BotRocketJump.new()
	rj.setup(_p)
	assert_gte(rj.headroom(), float(cc["min_headroom_m"]), "open sky")
	_box(Vector3(-3, 2.6, -3), Vector3(3, 2.9, 3))   # a ceiling 2.6 m up: 0.9 m over the head
	await _tick(2)
	assert_lt(rj.headroom(), float(cc["min_headroom_m"]), "a room's ceiling: %.2f m" % rj.headroom())


func test_the_agent_ticks_its_charges_and_presses_like_a_player() -> void:
	await _world()
	var rj: BotRocketJump = BotRocketJump.new()
	rj.setup(_p)
	rj.tick_charges(DT)
	assert_eq(_p.rj_max, 0, "no Rocket Man: no charges")
	assert_false(_p.try_rocket_jump(), "and no rocket jump")
	PerkManager.grant(PID, &"rocket_man", true)
	rj.tick_charges(DT)
	assert_eq([_p.rj_max, _p.rj_charges], [1, 1], "the perk's charge, ticked by the agent (the Player's own frame skips it while bot-driven)")
	var uses0: int = RocketJump.uses()
	_mi.move = Vector2(0.0, -1.0)   # the stick forward, as the locomotion leaves it toward the aim
	await _tick(1)
	assert_true(_p.try_rocket_jump(), "a bot-driven body may press it now (pk_test off)")
	assert_gt(_p.velocity.y, 5.0, "thrown up")
	assert_eq(_p.rj_charges, 0, "the charge is spent")
	assert_eq(RocketJump.uses(), uses0, "the owner's hint counter is left alone")
	var cd: float = float(RocketJump.numbers(PID)["cooldown"])
	for i: int in int(ceil(cd / DT)) + 2:
		rj.tick_charges(DT)
	assert_eq(_p.rj_charges, 1, "back after the cooldown (%.1f s)" % cd)
