extends GutTest
## T-419 (UPDATE 36 §6): the Deep's ambushes and the Fear Director. The rules are pure and tested as such; the clutch is
## the sprinter's (test_sprinter.gd keeps its own tests) and is exercised here with the ambush's longer hold.

const Fear := preload("res://gravelight/enemies/fear_director.gd")
const Spot := preload("res://gravelight/world/scare_spot.gd")
const Generator := preload("res://gravelight/tools_src/gen_map00_deep.gd")
const DT := 1.0 / 60.0

var world: SubViewport
var victim: Player
var runner: Zombie
var intent := MoveIntent.new()
var saved: Array


func test_the_table_has_every_mode_and_scare() -> void:
	var t: Dictionary = GLData.table("fear")
	for m: String in ["off", "normal", "nightmare"]:
		var row: Dictionary = t["modes"][m]
		for k: String in ["director", "rate_mult", "fail_lethal", "arm_chance", "max_armed"]:
			assert_true(row.has(k), "%s.%s" % [m, k])
	assert_false(bool(t["modes"]["off"]["director"]), "Off: no director")
	assert_false(bool(t["modes"]["normal"]["fail_lethal"]), "Normal never downs you from a grab")
	assert_true(bool(t["modes"]["nightmare"]["fail_lethal"]))
	for k: String in ["ambush", "lights", "cave_in", "sound", "silence"]:
		assert_true((t["scares"] as Dictionary).has(k), k)
	assert_eq(str(GLSettings.DEFAULTS.get("fear", "")) if "DEFAULTS" in GLSettings else "normal", "normal", "Normal is the default")


func test_above_ground_history_keeps_only_the_latest_saturating_minute() -> void:
	var fear := Fear.new()
	autofree(fear)
	var kills: Array = fear._mind(1).kills
	var cap := ceili(float(GLData.table("fear").calm.kpm_full))
	for i in cap:
		kills.append(-100.0)
	for i in 10000:
		fear._on_killed(&"walker", &"torso", &"mp40", 1)
	assert_eq(kills.size(), cap)
	assert_true(kills.front() >= 0.0)
	fear._on_killed(&"walker", &"torso", &"mp40", 2)
	assert_eq(fear._mind(2).kills.size(), 1)
	assert_eq(kills.size(), cap)


func test_calm_score_is_the_weighted_mean() -> void:
	var w: Dictionary = GLData.table("fear")["calm"]["weights"]
	assert_almost_eq(Fear.calm_score({"health": 1, "perks": 1, "kpm": 1, "unhurt": 1, "squad": 1, "lights": 1}, w), 1.0, 0.001)
	assert_almost_eq(Fear.calm_score({}, w), 0.0, 0.001)
	var hurt: float = Fear.calm_score({"health": 0.2, "perks": 1, "kpm": 1, "unhurt": 0, "squad": 1, "lights": 1}, w)
	assert_lt(hurt, float(GLData.table("fear")["budget"]["calm_above"]), "hurt and just hit: not calm")
	assert_almost_eq(Fear.calm_score({"kpm": 5.0}, {"kpm": 1.0}), 1.0, 0.001, "factors clamp to 1")


func test_the_director_never_piles_on() -> void:
	var cfg: Dictionary = GLData.table("fear")
	var rich := {"budget": 3.0, "last_big": -1e9, "last_kind": ""}
	var now := 1000.0
	assert_true(Fear.may_scare(rich, "lights", now, 0, cfg, false))
	assert_false(Fear.may_scare(rich, "lights", now, 0, cfg, true), "never on someone struggling")
	assert_false(Fear.may_scare({"budget": 0.1, "last_big": -1e9}, "sound", now, 0, cfg, false), "can't afford it")
	var again := rich.duplicate()
	again.last_kind = "lights"
	assert_false(Fear.may_scare(again, "lights", now, 0, cfg, false), "never the same one twice in a row")
	var after := rich.duplicate()
	after.last_big = now - float(cfg.min_gap_s) - 1.0
	assert_false(Fear.may_scare(after, "cave_in", now, 0, cfg, false), "a big one waits out the relief")
	assert_true(Fear.may_scare(after, "sound", now, 0, cfg, false), "a small one may come after the gap")
	after.last_big = now - 2.0
	assert_false(Fear.may_scare(after, "sound", now, 0, cfg, false), "nothing inside the gap")
	assert_false(Fear.may_scare(rich, "ambush", now, int(cfg.round_cap), cfg, false), "the round's cap")
	assert_true(Fear.may_scare(rich, "silence", now, int(cfg.round_cap), cfg, false), "the cap counts big scares only")
	var small := rich.duplicate()   # T-422: the small ones keep their own gap
	small.last_kind = "silence"
	small.last_any = now - 12.0
	assert_false(Fear.may_scare(small, "sound", now, 0, cfg, false), "no voice 12 s after a silence")
	small.last_any = now - float(cfg.small_gap_s) - 1.0
	assert_true(Fear.may_scare(small, "sound", now, 0, cfg, false), "after the small gap it may")


func test_grabs_are_fair() -> void:
	var cfg: Dictionary = GLData.table("fear")
	var gap: float = float(cfg.ambush.same_player_gap_s)
	assert_true(Fear.grab_fair(1, -1e9, 100.0, 0, cfg))
	assert_false(Fear.grab_fair(1, -1e9, 100.0, 1, cfg), "one grab at a time on the squad")
	assert_false(Fear.grab_fair(1, 100.0 - gap + 1.0, 100.0, 0, cfg), "the same player waits their gap")
	assert_eq(Fear.presses_needed(int(cfg.ambush.mash_presses), 1.0), int(cfg.ambush.mash_presses))
	var mole: float = float(GLData.table("perks")["perks"]["mole_rat_rum"]["tiers"]["3"]["effects"]["grab_break_mult"])
	assert_lt(Fear.presses_needed(int(cfg.ambush.mash_presses), mole), int(cfg.ambush.mash_presses), "Tunnel Rat breaks it sooner")
	assert_eq(Fear.presses_needed(2, 0.1), 3, "never under three")
	assert_eq(Fear.capped_damage(45.0, 30.0, false), 29.0, "Normal leaves you on your feet")
	assert_eq(Fear.capped_damage(45.0, 30.0, true), 45.0, "Nightmare can down you")
	assert_eq(Fear.capped_damage(4.0, 1.0, false), 0.0, "at one health the ticks stop")


func test_a_cave_in_never_takes_the_only_way() -> void:
	var g := Generator.new()
	var seals: Dictionary = Generator.SEALS
	assert_true(Fear.cave_ok(g.bays, seals, [], Vector3(14, -10, 10)), "Root Hall to the chapel: the Collapse is round the other side")
	assert_true(Fear.cave_ok(g.bays, seals, [], Vector3(6, -10, 18)), "Tally to the cistern")
	assert_false(Fear.cave_ok(g.bays, seals, [], Vector3(18, -10, 6)), "the chapel to the Salt Drift: its only way")
	assert_false(Fear.cave_ok(g.bays, seals, [], Vector3(10, -10, 38)), "the Well Drift to the rope well")
	assert_false(Fear.cave_ok(g.bays, seals, [], Vector3(22, -10, 18)), "never a blast wall's doorway")
	assert_true(Fear.cave_ok(g.bays, seals, [], Vector3(6, -19, 10)), "Pump Hall to the switch house: the ring round the Sidings")
	assert_false(Fear.cave_ok(g.bays, seals, [], Vector3(5, -10, 10)), "not a doorway")


func test_every_spot_stands_in_a_bay_clear_of_the_ways_in() -> void:
	var g := Generator.new()
	var arrivals: Array = [Vector3(1, -10, 10), Vector3(26, -10, -46), Vector3(0, -19, 20), Vector3(10, -10, 42), Vector3(26, -27, 10)]
	var ids: Dictionary = {}
	var kinds: Dictionary = {}
	for row: Dictionary in GLData.table("fear")["spots"]:
		var at := Vector3(float(row.pos[0]), float(row.pos[1]), float(row.pos[2]))
		assert_false(ids.has(row.id), "%s: one id each" % row.id)
		ids[row.id] = true
		kinds[str(row.kind)] = true
		var bay := Vector3(roundf((at.x - 2.0) / 8.0) * 8.0 + 2.0, at.y, roundf((at.z - 2.0) / 8.0) * 8.0 + 2.0)
		assert_true(g.bays.has(bay), "%s: inside a bay (%s)" % [row.id, bay])
		var half: float = 3.88 if not str(g.bays.get(bay, "")).ends_with("Drift") or bay.z == -46 else 1.88
		assert_true(absf(at.x - bay.x) <= half and absf(at.z - bay.z) <= 3.88, "%s: inside its walls" % row.id)
		for a: Vector3 in arrivals:
			assert_gt(at.distance_to(a), 2.5, "%s: clear of a ladder or lift foot" % row.id)
		for d: Vector3 in [Vector3.LEFT, Vector3.RIGHT, Vector3.FORWARD, Vector3.BACK]:
			var door: Vector3 = bay + d * 4.0
			if g.bays.has(bay + d * 8.0):
				assert_gt(Vector2(at.x - door.x, at.z - door.z).length(), 1.2, "%s: not in a doorway" % row.id)
		if str(row.kind) == "wall":
			var yaw: float = deg_to_rad(float(row.get("yaw", 0.0)))
			var inward := Vector3(sin(yaw), 0, cos(yaw))
			var back: Vector3 = at - inward * 0.3
			assert_gt(maxf(absf(back.x - bay.x) - half, absf(back.z - bay.z) - 3.88), -0.2, "%s: on a wall face, facing in" % row.id)
	for k: String in ["ceiling", "wall", "floor", "waits"]:
		assert_true(kinds.has(k), "a %s spot" % k)


func test_strike_point_and_the_tell_first() -> void:
	var p := Vector3(10, -10, 10)
	var s := Vector3(12, -9, 10)
	var at: Vector3 = Spot.strike_point(s, p)
	assert_almost_eq(at.distance_to(p), 0.75, 0.001)
	assert_almost_eq(at.y, p.y, 0.001, "on your floor")
	assert_gt(at.x, p.x, "toward the spot")
	assert_false(Spot.tell_heard(10.0, 10.5), "it springs only after its tell")
	assert_true(Spot.tell_heard(10.0, 11.0))


# ---------------------------------------------------------------- the clutch, longer (the sprinter's player state)

func _setup_world() -> void:
	saved = [GameState.phase, GameState.god_mode, GameState.gravity_scale]
	GameState.phase = GameState.Phase.PLAYING
	GameState.god_mode = false
	GameState.gravity_scale = 1.0
	PerkManager.reset_match()
	world = SubViewport.new()
	world.own_world_3d = true
	add_child_autofree(world)
	var body := StaticBody3D.new()
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(20, 1, 30)
	col.shape = shape
	body.add_child(col)
	world.add_child(body)
	body.global_position = Vector3(0, -0.5, 0)
	victim = Player.new()
	victim.bot_driven = true
	world.add_child(victim)
	victim.position = Vector3(0, 0.01, -1.0)
	victim.set_physics_process(false)
	var spawn := ZombieSpawn.new()
	spawn.kind = &"edge"
	world.add_child(spawn)
	runner = Zombie.new()
	world.add_child(runner)
	runner.activate({"health": 1800}, spawn, victim)
	runner.set_physics_process(false)
	await get_tree().physics_frame
	await get_tree().physics_frame


func _teardown_world() -> void:
	runner.deactivate()
	GameState.phase = saved[0]
	GameState.god_mode = saved[1]
	GameState.gravity_scale = saved[2]


func _advance(ticks: int) -> void:
	for i: int in ticks:
		victim._physics_process(DT)
		victim.drive_bot(DT, intent)
		runner._physics_process(DT)


func test_the_ambusher_holds_longer_then_throws() -> void:
	await _setup_world()
	var hold: float = float(GLData.table("fear")["ambush"]["hold_s"])
	assert_true(runner.ambush_grab(victim, hold, 12.0), "it takes hold")
	assert_true(victim.sprinter_held())
	assert_true(victim.ambush_held, "the long clutch, with its struggle")
	assert_eq(victim.hp, victim.max_hp - 12.0)
	_advance(int((float(GLData.table("anim")["attack"]["grab"]["seconds"]) + 0.6) / DT))
	assert_true(victim.sprinter_held(), "still held after a sprinter's clutch would have let go")
	assert_eq(runner.grab_holding(), victim)
	var ticks: int = 0
	while victim.sprinter_held() and ticks < int((hold + 1.0) / DT):
		_advance(1)
		ticks += 1
	assert_false(victim.sprinter_held(), "the clock ran out")
	assert_false(victim.ambush_held)
	assert_true(victim._sprinter_flight > 0.0 or victim._sprinter_ground > 0.0, "thrown")
	assert_gt(victim.shaken_t, 0.0, "the hands shake after")
	assert_false(victim.can_be_caught(), "no regrab straight after")
	_teardown_world()


func test_a_knife_or_letting_go_frees_you() -> void:
	await _setup_world()
	assert_true(runner.ambush_grab(victim, 3.0, 12.0))
	_advance(20)
	runner.take_damage(1.0, &"torso", &"test", 0, &"melee")
	assert_false(victim.sprinter_held(), "the knife frees you")
	assert_eq(victim._sprinter_flight, 0.0, "no throw")
	assert_eq(runner.state, Zombie.State.STAGGER)
	_teardown_world()


func test_the_struggle_counts_and_a_let_go_is_clean() -> void:
	await _setup_world()
	assert_true(runner.ambush_grab(victim, 3.0, 12.0))
	victim.struggle()
	victim.struggle()
	assert_eq(victim.struggle_presses, 2)
	runner.ambush_let_go(true)
	assert_false(victim.sprinter_held())
	assert_eq(victim._sprinter_flight, 0.0, "let go, not thrown")
	assert_null(runner.grab_holding())
	_teardown_world()


func test_the_sprinter_clutch_is_unchanged() -> void:
	await _setup_world()
	victim._catch_sprinter(runner.global_position)
	var g: Dictionary = GLData.table("anim")["attack"]["grab"]
	assert_almost_eq(victim._sprinter_hold, float(g.seconds) + 0.4, 0.001)
	assert_false(victim.ambush_held, "a sprinter's grab has no struggle")
	assert_almost_eq(victim._sprinter_lock, maxf(float(g.regrab_s), float(g.seconds) + 1.4), 0.001)
	_teardown_world()


func test_online_the_owner_gets_the_long_hold() -> void:
	await _setup_world()
	var session := NetMatch.new()
	add_child_autofree(session)
	session.local_player = victim
	session.on_op(&"sprinter_hit", [12.0, victim.position + Vector3.BACK, 3.0])
	assert_true(victim.sprinter_held(), "the owner is held")
	assert_true(victim.ambush_held, "and knows it is an ambusher's (the struggle, the bar)")
	assert_almost_eq(victim._sprinter_hold, 3.4, 0.001, "for the ambush's length")
	session.on_op(&"sprinter_release", [Vector3.ZERO])
	assert_false(victim.sprinter_held())
	assert_false(victim.ambush_held)
	_teardown_world()


## T-422 (the Fear check): the power trip is a wave you can see. Only the lamps within lights.wave_m take part, the
## farthest first, the first lights.lead_s after the trip; the rest go at once; a dead lamp keeps off_energy.
func test_the_power_trip_is_a_wave_you_can_see() -> void:
	var L: Dictionary = GLData.table("fear").lights
	assert_lt(float(L.off_energy), 0.2, "a dead lamp leaves the room dark, not dimmed")
	assert_between(float(L.lead_s), 0.2, 1.5, "the trip's sound first, then the first lamp")
	var deep: Node3D = (load("res://gravelight/world/inn_deep.gd") as GDScript).new()
	var root: Node3D = Node3D.new()
	add_child_autofree(root)
	for x: float in [2.0, 10.0, 20.0, 60.0]:
		var l: OmniLight3D = OmniLight3D.new()
		root.add_child(l)
		l.global_position = Vector3(x, -8, 0)
		deep.gen.lamps.append(l)
	var t0: float = Time.get_ticks_msec() * 0.001
	deep.trip_wave(Vector3.ZERO)
	var dying: Dictionary = deep.dying
	assert_false(dying.has(deep.gen.lamps[3]), "the lamp 60 m off is out of sight: no part in the wave")
	assert_eq(dying.size(), 3)
	var t20: float = float(dying[deep.gen.lamps[2]]) - t0
	assert_almost_eq(t20, float(L.lead_s), 0.05, "the farthest seen lamp goes first, lead_s after the trip")
	assert_gt(float(dying[deep.gen.lamps[0]]), float(dying[deep.gen.lamps[1]]), "toward you: the nearest goes last")
	assert_lt(float(dying[deep.gen.lamps[0]]) - t0, 2.0, "the whole wave you see is over inside 2 s")
	deep.free()
