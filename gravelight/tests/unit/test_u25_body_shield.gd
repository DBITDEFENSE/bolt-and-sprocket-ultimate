extends GutTest
## UPDATE 25 section 6 (T-355): the body shield (BodyShield, Zombie.grab / release / shield_hit, State.HELD): the
## setting's three values and the Classic Rules switch, the respect list, the grab, absorbing a hit from the front, the
## break (no pay), a hit from behind, the throw and its knockdowns, the cooldown, the holder's limits and own shots,
## a drop when the holder goes down or time runs out, and pool reuse. A world of its own (SubViewport).

const PID: int = 1

var _vp: SubViewport
var _host: Node3D
var _spawn: ZombieSpawn
var _dir: Node
var _round_before: int
var _phase_before: GameState.Phase


func before_each() -> void:
	seed(7)
	GLSettings.values["gore"] = "off"
	GLSettings.values["body_shield"] = "auto"
	GLSettings.values["classic_rules"] = false
	_round_before = RoundManager.current_round
	_phase_before = GameState.phase
	RoundManager.current_round = 5
	GameState.phase = GameState.Phase.PLAYING
	GameState.player_ids = [PID]
	GameState.map_id = &"test_u25"
	Economy.reset([PID])
	PerkManager.reset_match()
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
	_box(Vector3(-30, -1, -30), Vector3(30, 0, 30))


func after_each() -> void:
	RoundManager.current_round = _round_before
	GameState.phase = _phase_before
	GameState.map_id = &""
	GLSettings.values["body_shield"] = "auto"
	GLSettings.values["classic_rules"] = false
	BodyShield.clear_all()


func _box(a: Vector3, b: Vector3) -> StaticBody3D:
	var body: StaticBody3D = StaticBody3D.new()
	var cs: CollisionShape3D = CollisionShape3D.new()
	var bs: BoxShape3D = BoxShape3D.new()
	bs.size = (b - a).abs()
	cs.shape = bs
	body.add_child(cs)
	_host.add_child(body)
	body.global_position = (a + b) * 0.5
	return body


func _zombie(at: Vector3, hp: float = 400.0, variant: String = "soldier") -> Zombie:
	var z: Zombie = Zombie.new()
	_host.add_child(z)
	z.activate({"enemy_id": "ganger", "tier": "walk", "health": hp, "variant": variant}, _spawn, null)
	z.director = null
	z.set_physics_process(false)
	z.global_position = at
	z._enter(Zombie.State.CHASE)
	_dir.get("zs").append(z)
	return z


func _staggered(at: Vector3, hp: float = 400.0) -> Zombie:
	var z: Zombie = _zombie(at, hp)
	z._react_len = 5.0
	z._enter(Zombie.State.STAGGER)
	return z


func _player() -> Player:
	var p: Player = Player.new()
	p.player_id = PID
	p.bot_driven = true
	_host.add_child(p)
	p.global_position = Vector3.ZERO
	return p


func test_the_setting_three_values_and_the_classic_rules_switch() -> void:
	assert_true(BodyShield.enabled_for({"body_shield": "auto", "classic_rules": false}), "auto: on in Story")
	assert_false(BodyShield.enabled_for({"body_shield": "auto", "classic_rules": true}), "auto: off under Classic Rules")
	assert_true(BodyShield.enabled_for({"body_shield": "on", "classic_rules": true}), "on")
	assert_false(BodyShield.enabled_for({"body_shield": "off", "classic_rules": false}), "off")
	assert_true(BodyShield.enabled_for({"body_shield": "nonsense"}), "unknown = auto")
	assert_eq(str(BodyShield.cfg()["setting_default"]), "auto", "the default is auto")
	assert_true(GLSettings.values.has("body_shield"), "the setting exists")


func test_the_respect_list() -> void:
	var ok: Zombie = _staggered(Vector3(0, 0, -1))
	assert_true(BodyShield.can_shield(ok), "an ordinary risen")
	var villager: Zombie = _zombie(Vector3(3, 0, -1), 400.0, "villager")
	assert_false(BodyShield.can_shield(villager), "a civilian's kit")
	var nurse: Zombie = _zombie(Vector3(4, 0, -1), 400.0, "nurse")
	assert_false(BodyShield.can_shield(nurse), "a nurse's kit")
	for m: String in ["person", "hard_truth_pid", "kielholer", "groom", "jetpack", "bordschuetze"]:
		var t: Zombie = _zombie(Vector3(-3, 0, -1))
		t.set_meta(m, "x" if m != "hard_truth_pid" else 2)
		assert_false(BodyShield.can_shield(t), "never one tagged %s" % m)
	var crawl: Zombie = _zombie(Vector3(-4, 0, -1))
	crawl.is_crawler = true
	assert_false(BodyShield.can_shield(crawl), "a crawler")
	var burning: Zombie = _zombie(Vector3(-5, 0, -1))
	burning._burn_t = 2.0
	assert_false(BodyShield.can_shield(burning), "a burning body")
	var scripted: Zombie = _zombie(Vector3(-6, 0, -1))
	scripted.forced_target = _player()
	assert_false(BodyShield.can_shield(scripted), "a scripted body (Jakub's breakout zombie)")
	var glass: Zombie = _zombie(Vector3(-7, 0, -1))
	glass.enemy_id = &"glasshide"
	assert_false(BodyShield.can_shield(glass), "a special type")
	assert_false(BodyShield.can_shield(_player()), "a player (Jakub is one) is never a shield")
	assert_false(BodyShield.can_shield(Node3D.new()), "nor any other node")
	assert_eq(BodyShield.cfg()["shield_kits_excluded"], ["villager", "nurse"])


func test_companions_civilians_survivors_and_jakub_are_never_zombie_instances() -> void:
	var zscript: Script = load("res://gravelight/enemies/zombie.gd")
	for path: String in ["res://gravelight/player/player.gd", "res://gravelight/bots/soldier.gd", "res://gravelight/world/people/npc_life.gd",
			"res://gravelight/world/people/person_rig.gd", "res://gravelight/world/map_companion.gd"]:
		var s: Script = load(path)
		var chain_has_zombie: bool = false
		while s != null:
			if s == zscript:
				chain_has_zombie = true
			s = s.get_base_script()
		assert_false(chain_has_zombie, "%s is not a Zombie" % path)


func test_grab_absorb_and_the_holders_limits() -> void:
	var p: Player = _player()
	await get_tree().physics_frame
	var z: Zombie = _staggered(Vector3(0, 0, -1.2))
	assert_true(z.grab(p))
	assert_eq(z.state, Zombie.State.HELD)
	assert_eq(BodyShield.held_by(p), z)
	assert_eq(z.held_by_pid(), PID)
	assert_true(CloseQuarters.holding(p))
	assert_true(p.hit_interceptors.size() == 1, "the hit hook is on the holder")
	assert_almost_eq(p.extra_move_mult(), float(GLData.table("movement")["ads_move_mult"]), 0.0001, "ADS speed")
	assert_true(p.weapons.carry_limited, "pistols only")
	assert_eq(CloseQuarters.held_rids(p), z.hitbox_rids(), "the holder's own shots pass through it")
	assert_lt(z.global_position.distance_to(p.global_position + Vector3(-0.22, 0, -0.72)), 0.05, "held at hold_offset")
	var hp0: float = p.hp
	var front: Zombie = _zombie(Vector3(0, 0, -2.5))
	p.take_hit(50.0, front)
	assert_eq(p.hp, hp0, "a swing from the front lands on the shield")
	assert_almost_eq(z.shield_frac(), 100.0 / 150.0, 0.001, "its own health")
	p.take_hit(30.0, null)
	assert_lt(p.hp, hp0, "an explosion (no attacker) is not absorbed")


func test_the_break_pays_nothing_and_frees_the_hand() -> void:
	var p: Player = _player()
	await get_tree().physics_frame
	var z: Zombie = _staggered(Vector3(0, 0, -1.2))
	assert_true(z.grab(p))
	var front: Zombie = _zombie(Vector3(0.2, 0, -2.5))
	var before: int = Economy.get_scrip(PID)
	for i: int in 3:
		p.take_hit(50.0, front)
	assert_eq(z.state, Zombie.State.DEAD, "three Ganger hits break it: it dies in the arm")
	assert_eq(Economy.get_scrip(PID), before, "no pay for a broken shield")
	assert_false(CloseQuarters.holding(p))
	assert_false(p.weapons.carry_limited)
	assert_eq(p.extra_move_mult(), 1.0)
	assert_true(p.hit_interceptors.is_empty())


func test_a_hit_from_behind_breaks_the_hold_and_lands() -> void:
	var p: Player = _player()
	await get_tree().physics_frame
	var z: Zombie = _staggered(Vector3(0, 0, -1.2))
	z.grab(p)
	var back: Zombie = _zombie(Vector3(0, 0, 2.0))
	var hp0: float = p.hp
	p.take_hit(20.0, back)
	assert_lt(p.hp, hp0, "it lands")
	assert_eq(z.state, Zombie.State.STAGGER, "the body drops, staggered")
	assert_null(BodyShield.held_by(p))


func test_the_throw_knocks_down_the_dead_behind_it() -> void:
	var p: Player = _player()
	await get_tree().physics_frame
	var z: Zombie = _staggered(Vector3(0, 0, -1.2), 5000.0)
	z.director = _dir
	z.grab(p)
	var a: Zombie = _zombie(Vector3(-0.2, 0, -3.0))
	var b: Zombie = _zombie(Vector3(-0.2, 0, -3.9))
	var far: Zombie = _zombie(Vector3(6, 0, -3.0))
	z.release(&"throw", CloseQuarters.throw_velocity(p))
	assert_false(CloseQuarters.holding(p))
	var from: Vector3 = z.global_position
	var n: int = 0
	while z.is_pushed() and n < 200:
		z._update_push(1.0 / 60.0)
		n += 1
	assert_gt(Vector2(z.global_position.x - from.x, z.global_position.z - from.z).length(), 2.4, "thrown forward")
	gut.p("throw: %.2f m in %d ticks" % [Vector2(z.global_position.x - from.x, z.global_position.z - from.z).length(), n])
	assert_eq(a.state, Zombie.State.KNOCKDOWN, "the one behind it is knocked down")
	assert_eq(b.state, Zombie.State.KNOCKDOWN, "and the next")
	assert_eq(far.state, Zombie.State.CHASE, "not one off its line")


func test_the_cooldown_the_switch_and_the_shove_key_grabs_a_staggered_body() -> void:
	var p: Player = _player()
	await get_tree().physics_frame
	var st: CloseQuarters.State = CloseQuarters.state_of(p)
	st.clock = 100.0
	var z: Zombie = _staggered(Vector3(0, 0, -1.2))
	GLSettings.values["classic_rules"] = true
	assert_eq(CloseQuarters.press_local(p, st), &"shove", "Classic Rules (auto): no grab, a shove")
	GLSettings.values["classic_rules"] = false
	z.global_position = Vector3(0, 0, -1.2)
	z._react_len = 5.0
	z._enter(Zombie.State.STAGGER)
	st.clock += 2.0
	assert_eq(CloseQuarters.press_local(p, st), &"grab")
	assert_eq(z.state, Zombie.State.HELD)
	z.release(&"drop")
	var z2: Zombie = _staggered(Vector3(0.5, 0, -1.2))
	st.clock += 1.0
	assert_ne(CloseQuarters.press_local(p, st), &"grab", "inside the shield's cooldown: no grab")
	assert_ne(z2.state, Zombie.State.HELD)
	st.clock += float(BodyShield.cfg()["cooldown_s"])
	z2.global_position = Vector3(0.5, 0, -1.2)
	z2._react_len = 5.0
	z2._enter(Zombie.State.STAGGER)
	assert_eq(CloseQuarters.press_local(p, st), &"grab", "after cooldown_s")


func test_downed_holder_and_the_longest_hold_drop_it() -> void:
	var p: Player = _player()
	await get_tree().physics_frame
	var z: Zombie = _staggered(Vector3(0, 0, -1.2))
	z.grab(p)
	p.downed = true
	z._update_held(1.0 / 60.0)
	assert_eq(z.state, Zombie.State.STAGGER, "the holder went down: dropped")
	p.downed = false
	var z2: Zombie = _staggered(Vector3(1, 0, -1.2))
	CloseQuarters.state_of(p).grab_at = -1000.0
	z2.grab(p)
	for i: int in int(float(BodyShield.cfg()["max_hold_s"]) * 60.0) + 2:
		z2._update_held(1.0 / 60.0)
		if z2.state != Zombie.State.HELD:
			break
	assert_eq(z2.state, Zombie.State.STAGGER, "max_hold_s: dropped (the round can not be held up for good)")


func test_pool_reuse_clears_every_new_field() -> void:
	var p: Player = _player()
	await get_tree().physics_frame
	var z: Zombie = _staggered(Vector3(0, 0, -1.2))
	z.grab(p)
	z.deactivate()
	assert_false(CloseQuarters.holding(p), "a body put back in the pool lets go")
	assert_true(p.hit_interceptors.is_empty())
	assert_null(z._held_by)
	z.activate({"enemy_id": "ganger", "tier": "walk", "health": 300.0, "variant": "soldier"}, _spawn, null)
	assert_ne(z.state, Zombie.State.HELD)
	assert_eq(z._held_hp, 0.0)
	assert_eq(z._sp_total, 0.0)
	assert_eq(z._ledge_t, 0.0)
	assert_false(z._ledge_open)
	assert_true(z._ledge_rails.is_empty())
	assert_false(z._fall_ragdoll)
	assert_eq(z._throw_knocks, 0)
	assert_eq(z._push_kind, &"explosive")


func test_the_holders_own_hits_pass_and_the_holder_can_not_dive_mantle_or_slide() -> void:
	var p: Player = _player()
	await get_tree().physics_frame
	var z: Zombie = _staggered(Vector3(0, 0, -1.2))
	assert_true(z.grab(p))
	assert_true(BodyShield.holding(p))
	var hp0: float = p.hp
	p.take_hit(10.0, p)   # the dive's fall damage comes with the player as its source
	assert_lt(p.hp, hp0, "the holder's own hit (a dive's fall) is not absorbed")
	assert_almost_eq(z.shield_frac(), 1.0, 0.001, "and costs the shield nothing")
	assert_false(p.try_dive(Vector3(0, 0, -1), 7.0), "no dive with a body in the arm")
	assert_false(p._try_mantle(), "no mantle")
	p._start_slide(Vector3(0, 0, -1))
	assert_false(p.sliding, "no slide")
	z.release(&"drop")
	assert_false(BodyShield.holding(p))
