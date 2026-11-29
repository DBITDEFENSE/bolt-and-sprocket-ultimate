extends GutTest
## T-320: the flamethrower (reach, round-scaled damage, burns that show and spread) and the co-op perk fixes (the cap
## row follows the local player; a player's own profile unlocks its tiers on the host).

const PID: int = 1

var _vp: SubViewport
var _host: Node3D
var _spawn: ZombieSpawn
var _dir: Node
var _zs: Array = []
var _round_before: int
var _phase_before: GameState.Phase


class StubDirector extends Node:
	var list: Array = []
	func active_zombies() -> Array:
		return list


func before_each() -> void:
	GLSettings.values["gore"] = "off"
	_phase_before = GameState.phase
	GameState.phase = GameState.Phase.PLAYING
	_round_before = RoundManager.current_round
	RoundManager.current_round = 5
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
	_dir = StubDirector.new()
	_dir.add_to_group(&"director")
	_host.add_child(_dir)
	_zs = []
	await get_tree().physics_frame


func after_each() -> void:
	RoundManager.current_round = _round_before
	GameState.phase = _phase_before
	PerkManager.peer_unlocks.clear()
	PerkManager.meta_gate_override = -1


func _zombie(at: Vector3, hp: float = 400.0) -> Zombie:
	var z: Zombie = Zombie.new()
	_host.add_child(z)
	z.activate({"enemy_id": "ganger", "tier": "walk", "health": hp, "variant": "villager"}, _spawn, null)
	z.global_position = at
	z._enter(Zombie.State.CHASE)
	z.set_physics_process(false)   # (no navmesh in this world)
	_zs.append(z)
	(_dir as StubDirector).list = _zs
	return z


func _weapon(id: StringName) -> WeaponInstance:
	return WeaponInstance.create(id)


func test_reach_and_round_scaled_numbers() -> void:
	var base: WeaponInstance = _weapon(&"flamethrower")
	var up: WeaponInstance = _weapon(&"flamethrower_up")
	assert_gte(float(base.data["stream"]["reach"]), 13.0, "the stream reaches 13 m (was 7)")
	assert_gte(float(up.property("reach", 0)), 18.0, "the Furnace Warrant reaches 18 m (was 10)")
	var low: Dictionary = WeaponHolder.stream_numbers(base, 150.0)
	assert_eq(float(low["tick"]), 40.0, "round 1: the flat damage per tick")
	var late: Dictionary = WeaponHolder.stream_numbers(base, 5000.0)
	assert_almost_eq(float(late["tick"]), 175.0, 0.01, "a late round: 3.5% of the round's health per tick (20 ticks a second)")
	assert_almost_eq(float(late["burn_dps"]), 1100.0, 0.01, "and the burn 22% of it a second")
	assert_eq(int(late["spread"]), 1, "the base burn jumps one hop")
	var late_up: Dictionary = WeaponHolder.stream_numbers(up, 5000.0)
	assert_gt(float(late_up["tick"]), float(late["tick"]), "the Furnace Warrant hits harder")
	assert_eq(int(late_up["spread"]), 2)
	# a late-round zombie no longer survives the stream: 1.5 s of stream + its burn beats the round's health
	assert_gt((float(late["tick"]) * 20.0 + float(late["burn_dps"])) * 1.5, 5000.0)


func test_a_burning_zombie_shows_flames_until_the_fire_or_it_dies() -> void:
	var z: Zombie = _zombie(Vector3.ZERO, 5000.0)
	assert_false(z.fire_shown(), "not on fire yet")
	var caught: int = ZombieFire.catches
	z.ignite(10.0, 1.0, PID)
	assert_true(z.fire_shown(), "ignite puts flames on the body")
	assert_eq(ZombieFire.catches, caught + 1)
	assert_lte(ZombieFire.lit, ZombieFire.LIGHT_CAP)
	z._update_burn(0.6)
	z._tick_fire_fx()
	assert_true(z.fire_shown(), "still burning")
	z._update_burn(0.6)
	z._tick_fire_fx()
	assert_false(z.fire_shown(), "the burn ran out: the flames go")
	z.ignite(10.0, 3.0, PID)
	assert_true(z.fire_shown())
	z.take_damage(99999.0, &"head", &"m1911", PID, &"bullet")
	z._tick_fire_fx()
	assert_false(z.fire_shown(), "a dead body stops showing the flames")


func test_light_cap() -> void:
	var lit0: int = ZombieFire.lit
	for i: int in 8:
		_zombie(Vector3(i * 5.0, 0, 0), 5000.0).ignite(10.0, 5.0, PID)
	assert_lte(ZombieFire.lit, ZombieFire.LIGHT_CAP, "at most %d burning bodies carry a light" % ZombieFire.LIGHT_CAP)
	for z: Zombie in _zs:
		z._burn_t = 0.0
		z._tick_fire_fx()
	assert_eq(ZombieFire.lit, lit0, "the lights are handed back")


func test_fire_spreads_to_touching_zombies_only_with_hops() -> void:
	var a: Zombie = _zombie(Vector3.ZERO, 5000.0)
	var b: Zombie = _zombie(Vector3(1.0, 0, 0), 5000.0)
	var c: Zombie = _zombie(Vector3(1.9, 0, 0.6), 5000.0)
	var far: Zombie = _zombie(Vector3(6.0, 0, 0), 5000.0)
	a.ignite(50.0, 4.0, PID, 2)
	a._update_burn(0.1)
	assert_true(b.is_burning(), "the zombie touching it catches")
	assert_false(far.is_burning(), "one 6 m away does not")
	assert_false(c.is_burning(), "not yet: c is 2 m from a")
	assert_true(b.fire_shown())
	b._update_burn(0.1)
	assert_true(c.is_burning(), "b passes it on (a hop fewer)")
	assert_eq(c._burn_spread, 0, "out of hops")
	assert_lt(c._burn_t, a._burn_t, "each hop burns shorter")
	var d: Zombie = _zombie(Vector3(2.8, 0, 0.6), 5000.0)
	c._update_burn(0.1)
	assert_false(d.is_burning(), "no hops left: the fire stops at c")


func test_no_spread_from_an_ordinary_burn() -> void:
	var a: Zombie = _zombie(Vector3.ZERO, 5000.0)
	var b: Zombie = _zombie(Vector3(0.8, 0, 0), 5000.0)
	a.ignite(50.0, 4.0, PID)   # incendiary rounds, fire patches: spread 0
	a._update_burn(0.1)
	assert_false(b.is_burning())


func test_perk_hud_follows_the_local_player() -> void:
	var hud: CanvasLayer = (load("res://gravelight/ui/perk_hud.gd") as GDScript).new() as CanvasLayer
	add_child_autofree(hud)
	var was: int = Net.local_pid
	Net.local_pid = 2
	assert_eq(int(hud.call("shown_pid")), 2, "a co-op client's row shows its own tonics (was always player 1's)")
	Net.local_pid = was
	assert_eq(int(hud.call("shown_pid")), maxi(1, was))
	hud.set("player_id", 3)
	assert_eq(int(hud.call("shown_pid")), 3, "an explicit player id still wins")


func test_a_players_own_unlocks_count_on_the_host() -> void:
	PerkManager.meta_gate_override = 1
	var had: Dictionary = (ProfileSave.profile.get("perk_mastery", {}) as Dictionary).duplicate()
	ProfileSave.profile["perk_mastery"] = {}
	assert_false(PerkManager.tier_unlocked(&"ironhide_stout", 2, 2), "nobody has mastered it")
	PerkManager.set_peer_unlocks(2, {"ironhide_stout": 3, "no_such_tonic": 4, "marathon_malt": 99})
	assert_true(PerkManager.tier_unlocked(&"ironhide_stout", 2, 2), "the client's own profile unlocks II for the client")
	assert_true(PerkManager.tier_unlocked(&"ironhide_stout", 3, 2))
	assert_false(PerkManager.tier_unlocked(&"ironhide_stout", 4, 2), "but not past what it has")
	assert_false(PerkManager.tier_unlocked(&"ironhide_stout", 2, 3), "another player's unlocks are their own")
	assert_false(PerkManager.tier_unlocked(&"ironhide_stout", 2), "and not the host's")
	assert_false((PerkManager.peer_unlocks[2] as Dictionary).has("no_such_tonic"), "unknown tonics are dropped")
	assert_eq(int((PerkManager.peer_unlocks[2] as Dictionary)["marathon_malt"]), PerkManager.max_tier(), "tiers are clamped")
	ProfileSave.profile["perk_mastery"] = {"ironhide_stout": 99999}
	assert_true(PerkManager.tier_unlocked(&"ironhide_stout", 4, 3), "the host's own profile still unlocks for everyone")
	ProfileSave.profile["perk_mastery"] = had
