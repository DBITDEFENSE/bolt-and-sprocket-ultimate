extends GutTest
## T-409: DER KOLOSS (data/gravelight/bosses/koloss.json, Koloss, KolossRound): the data contract (an original name,
## every telegraph half a second or more, every hit survivable once by a healthy player, the weak point the best place
## to shoot), the schedule (Map 0 and Map 1 only, every N rounds, a taken round moves it on), the health by round and
## player count, the slam's rings (the outer one jumpable), the charge's lane and which way it throws what it hits,
## the enrage and the stoop rules, and a real body: its size and bulk, the growth's multiplier, the stagger window, the
## death (the kill event, the encounter cleared, the Scrip, the next visit `every` rounds on).

var c: Dictionary
var _pids: Array[int] = []


func before_all() -> void:
	c = Koloss.block_cfg()


func before_each() -> void:
	_pids = GameState.player_ids.duplicate()


func after_each() -> void:
	GameState.player_ids = _pids
	RoundManager.stop()
	RoundManager.current_round = 0
	GameState.set_flag(&"boss_fight", false)


# ---------------------------------------------------------------- data

func test_data_contract() -> void:
	assert_false(c.is_empty(), "bosses/koloss.json loads through GLData with its der_koloss block")
	assert_eq(str(c.get("boss_id")), "der_koloss")
	var text: String = JSON.stringify(Koloss.table()).to_lower()
	assert_false(text.contains("hulk"), "an original creature: no licensed character's name anywhere in its data")
	assert_false(text.contains("marvel"))
	for move: String in ["punch", "slam", "charge"]:
		var m: Dictionary = c[move]
		assert_gte(float(m.get("telegraph", 0.0)), 0.5, "%s telegraphs for half a second or more" % move)
	assert_gte(float(c["grab"]["reach_s"]), 0.5, "the grab's reach is a telegraph too")
	for dmg: float in [float(c["punch"]["damage"]), float(c["slam"]["damage_in"]), float(c["charge"]["damage"]), float(c["grab"]["throw_damage"])]:
		assert_lt(dmg, 100.0, "a healthy player survives any one hit (%d)" % int(dmg))
	var lm: Dictionary = c["limb_mult"]
	assert_gt(float(lm["growth"]), float(lm["head"]), "the growth on its back is the best place to shoot")
	assert_gt(float(lm["head"]), float(lm["torso"]), "the head beats the body")
	assert_true(HomageBoss.WEAK_POINT_LIMBS.has(&"growth"), "every damage kind takes the growth's multiplier")
	assert_lt(float(c["slam"]["radius_in"]), float(c["slam"]["radius_out"]))
	assert_gt(float(c["stagger"]["damage_mult"]), 1.0, "a wall-stagger opens it up")
	var bulk: Dictionary = c["bulk"]
	assert_gt(float(bulk["LeftUpperArm"]), 1.15, "over-muscled arms")
	assert_lt(float(bulk["Neck"]), 1.0, "a small head on a huge body")
	assert_almost_eq(float(c["collision"]["height"]), 1.8, 0.11, "a zombie-sized capsule: it fits where the navmesh (1.75 m agent) goes")
	assert_true(bool(Takedowns.sec("boss")["bosses"]["der_koloss"]["ok"]), "the boss takedown fits its stagger")
	assert_true(bool(BotAIData.counter(&"der_koloss").get("boss", false)), "bots count it a boss")


# ---------------------------------------------------------------- the schedule

func test_schedule_maps_and_rounds() -> void:
	var inn: Dictionary = KolossRound.plan_for(&"map00_crossroads", c)
	var mine: Dictionary = KolossRound.plan_for(&"map01_kaltenbrunn", c)
	assert_false(inn.is_empty() or mine.is_empty(), "Map 0 and Map 1 have a row")
	for off: StringName in [&"map02_totenhafen", &"map04a_thalbach", &"test_range"]:
		assert_true(KolossRound.plan_for(off, c).is_empty(), "%s: never" % off)
	var taken: Dictionary = {20: true, 30: true}   # the horses' rounds on both maps
	var every: int = int(inn["every"])
	var r0: PackedInt32Array = KolossRound.schedule(inn, 40, taken, 6)
	assert_eq(r0[0], int(inn["first_round"]), "its first round")
	for i: int in range(1, r0.size()):
		assert_false(taken.has(r0[i]), "never on a taken round (%d)" % r0[i])
		assert_between(r0[i] - r0[i - 1], every, every + 6, "every %d rounds, pushed on by a taken one" % every)
	assert_eq(Array(r0), [12, 21, 29, 37], "the Inn: 12, then every 8 (20 is the horse's: 21)")
	assert_eq(Array(KolossRound.schedule(mine, 40, taken, 6)), [11, 19, 27, 35], "Kaltenbrunn: 11, then every 8")
	assert_lte(r0.size(), 5, "an event, not a fixture: a handful of times in 40 rounds")
	assert_eq(KolossRound.free_round(20, {20: true, 21: true}, 6), 22)
	assert_eq(KolossRound.free_round(20, {20: true, 21: true}, 1), 21, "max_skip caps the push")


func test_round_director_reserves_and_reschedules() -> void:
	var kr: KolossRound = KolossRound.new()
	kr.plan = {"first_round": 12, "every": 8}
	kr.cfg = c.duplicate(true)
	(kr.cfg["rewards"] as Dictionary)["drops"] = []   # no map to drop pickups into here
	kr.boss_id = "der_koloss"
	RoundManager.reserve_round(20)
	add_child_autofree(kr)
	assert_eq(kr.event_round, 12)
	assert_true(RoundManager.is_reserved(12), "its round is reserved (no Bellringer, no Foreman on it)")
	# fought on 12 and killed: next on 20 + 1 (the horse holds 20)
	kr.phase = HomageEncounter.Phase.CLEARED
	kr.set("_last_fought", 12)
	RoundManager.current_round = 12
	kr._round_over()
	assert_eq(kr.phase, HomageEncounter.Phase.IDLE)
	assert_eq(kr.event_round, 21, "next visit every rounds on, past a taken round")
	assert_true(RoundManager.is_reserved(21))
	assert_eq(kr.return_round(25), 28, "after a fail-safe it is back return_after rounds later")


# ---------------------------------------------------------------- numbers and rules

func test_health_by_round_and_players() -> void:
	assert_almost_eq(Koloss.health_for(12, 1, c), 24000.0, 0.1, "round 12 solo")
	assert_almost_eq(Koloss.health_for(20, 1, c), 40000.0, 0.1, "round 20 solo")
	assert_almost_eq(Koloss.health_for(12, 4, c), 24000.0 * 3.25, 0.1, "four players: the Foreman's x3.25")
	assert_almost_eq(Koloss.health_for(12, 2, c), 24000.0 * 1.75, 0.1)
	assert_almost_eq(Koloss.health_for(3, 1, c), 20000.0, 0.1, "never below hp_min_round's")
	var foreman: float = float(RoundManager.foreman_health(12, 1, GLData.table("enemies")["enemies"]["foreman"]))
	assert_lt(Koloss.health_for(12, 1, c), foreman, "lighter than the Foreman for the round")


func test_slam_rings() -> void:
	var s: Dictionary = c["slam"]
	var inner: Array = Koloss.slam_hit(1.0, true, s)
	assert_eq(float(inner[0]), float(s["damage_in"]))
	assert_eq(float(inner[1]), float(s["knockdown_in"]), "the inner ring knocks down")
	assert_eq(float(Koloss.slam_hit(1.0, false, s)[0]), float(s["damage_in"]), "a jump does not clear the inner ring")
	var outer: Array = Koloss.slam_hit(float(s["radius_out"]) - 0.2, true, s)
	assert_eq(float(outer[0]), float(s["damage_out"]))
	assert_gt(float(outer[1]), 0.0, "the outer ring knocks down a player on the ground")
	assert_eq(float(Koloss.slam_hit(float(s["radius_out"]) - 0.2, false, s)[0]), 0.0, "jump the outer ring")
	assert_eq(float(Koloss.slam_hit(float(s["radius_out"]) + 0.5, true, s)[0]), 0.0, "past it: nothing")


func test_charge_lane_and_throws() -> void:
	var front: Vector3 = Vector3(0, 0, -1)
	assert_true(Koloss.in_charge_lane(front, Vector3(1.0, 0, -1.5), 1.6))
	assert_false(Koloss.in_charge_lane(front, Vector3(3.0, 0, -1.0), 1.6), "a side-step clears the lane")
	assert_false(Koloss.in_charge_lane(front, Vector3(0, 3.0, -1.0), 1.6), "not a player on the floor above")
	var aim: Vector3 = Vector3.FORWARD
	for rel: Vector3 in [Vector3(0.5, 0, -1), Vector3(-0.5, 0, -1), Vector3(0, 0, -1)]:
		var d: Vector3 = Koloss.bowl_dir(aim, rel)
		assert_almost_eq(d.length(), 1.0, 0.001)
		assert_gt(d.dot(aim), 0.0, "thrown along the run, never back at it")
		assert_gt(absf(d.x), 0.5, "and out to the side")
	var t: Vector3 = Koloss.throw_dir(Vector3.FORWARD, 1.0)
	assert_gt(t.dot(Vector3.FORWARD), 0.6)
	assert_almost_eq(t.y, 0.0, 0.001)
	assert_true(Koloss.enrage_due(0.39, false, c))
	assert_false(Koloss.enrage_due(0.39, true, c), "once")
	assert_false(Koloss.enrage_due(0.6, false, c))
	var st: Dictionary = c["stoop"]
	assert_eq(Koloss.stoop_for(INF, st), 0.0, "open sky: upright")
	assert_eq(Koloss.stoop_for(3.5, st), 0.0)
	assert_eq(Koloss.stoop_for(1.9, st), 1.0, "a doorway: bent right over")
	assert_between(Koloss.stoop_for(2.5, st), 0.1, 0.9)


# ---------------------------------------------------------------- a real body

func _koloss(hp_v: float = 10000.0) -> Koloss:
	var b: Koloss = Koloss.new()
	add_child_autofree(b)
	b.spawn_homage(Vector3.ZERO, hp_v)
	b.set_physics_process(false)   # its brain is the smoke's business; here the body, the hits and the death
	return b


func test_body_size_bulk_and_weak_point() -> void:
	var b: Koloss = _koloss()
	assert_eq(b.enemy_id, &"der_koloss")
	assert_eq(b.name, "DerKoloss")
	assert_almost_eq(b.pivot_scale().y, float(c["height"]), 0.001, "1.5x the rig")
	assert_true(b.has_rig(), "the shared MZ rig: every clip, the foot IK, the look-at")
	assert_false(b.is_female())
	assert_eq(b.build_name(), "heavy")
	var cap: CapsuleShape3D = b._collision.shape as CapsuleShape3D
	assert_almost_eq(cap.height, float(c["collision"]["height"]), 0.001)
	var arm: Dictionary = b._pose.target_of("LeftUpperArm")
	assert_almost_eq((arm["scl"] as Vector3).x, float(c["bulk"]["LeftUpperArm"]), 0.001, "the bulk rides the pose layer")
	assert_not_null(b.growth_box, "the growth's hitbox")
	assert_eq(b.growth_box.limb, &"growth")
	assert_true(b.hitbox_rids().has(b.growth_box.get_rid()), "weapons can hit it")
	assert_eq(b.bstate, HomageBoss.B.ARRIVE, "it comes up out of the ground")
	assert_true(BotPerception.is_boss(b))


func test_damage_terms_and_the_stagger_window() -> void:
	var b: Koloss = _koloss(10000.0)
	b.bstate = HomageBoss.B.MOVE
	var lm: Dictionary = c["limb_mult"]
	b.take_damage(100.0, &"growth", &"m1911", 0, &"bullet")
	assert_almost_eq(b.hp, 10000.0 - 100.0 * float(lm["growth"]), 0.01, "the growth x2.5")
	var h0: float = b.hp
	b.take_damage(400.0, &"head", &"m1911", 0, &"bullet")   # a head shot: the weapon's x4 is already in the 400
	assert_almost_eq(h0 - b.hp, 100.0 * float(lm["head"]), 0.01, "the head: the weapon's x4 replaced by its x1.5")
	var h1: float = b.hp
	b.take_damage(100.0, &"growth", &"knife", 0, &"melee")
	assert_almost_eq(h1 - b.hp, 100.0 * float(lm["growth"]), 0.01, "a knife in the growth counts too")
	var h2: float = b.hp
	b.call("_stagger", 2.8, float(c["stagger"]["damage_mult"]))
	assert_true(b.takedown_open(), "staggered: the boss takedown's window")
	b.take_damage(100.0, &"torso", &"m1911", 0, &"bullet")
	assert_almost_eq(h2 - b.hp, 100.0 * float(lm["torso"]) * float(c["stagger"]["damage_mult"]), 0.01, "x1.6 while staggered")
	assert_eq(b.weak_point_for(b.global_position + b.global_basis.z * 5.0), b.growth_box, "from behind the bots aim at the growth")
	assert_null(b.weak_point_for(b.global_position - b.global_basis.z * 5.0), "from the front: the head")


func test_death_reward_and_next_visit() -> void:
	GameState.player_ids = [1] as Array[int]
	Economy.reset([1] as Array[int])
	var kr: KolossRound = KolossRound.new()
	kr.plan = {"first_round": 12, "every": 8}
	kr.cfg = c.duplicate(true)
	(kr.cfg["rewards"] as Dictionary)["drops"] = []
	kr.boss_id = "der_koloss"
	add_child_autofree(kr)
	var b: Koloss = _koloss(5000.0)
	b.event = kr
	kr.boss = b
	kr.phase = HomageEncounter.Phase.ACTIVE
	kr.event_round = 12
	kr.set("_last_fought", 12)
	var killed: Array = []
	var on_kill: Callable = func(id: StringName, _limb: StringName, _w: StringName, _by: int) -> void: killed.append(id)
	GLBus.enemy_killed.connect(on_kill)
	var before: int = Economy.get_scrip(1)
	b.debug_kill(1)
	GLBus.enemy_killed.disconnect(on_kill)
	assert_eq(b.state, Zombie.State.DEAD)
	assert_eq(killed, [&"der_koloss"], "the kill event names it")
	assert_eq(kr.phase, HomageEncounter.Phase.CLEARED, "the encounter is cleared")
	assert_eq(kr.kills, 1)
	assert_true(kr.rewards_given)
	assert_eq(Economy.get_scrip(1) - before, int(c["rewards"]["scrip_per_player"]), "Scrip for everyone")
	assert_true(GameState.has_flag(&"koloss_down"))
	RoundManager.current_round = 12
	kr._round_over()
	assert_eq(kr.event_round, 20, "and it is due again every rounds later")
	GameState.set_flag(&"koloss_down", false)
