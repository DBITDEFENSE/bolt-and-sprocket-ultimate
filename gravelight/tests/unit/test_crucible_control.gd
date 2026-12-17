extends GutTest
## Exercise the live character state machine, not a second simulated damage path.
const CONFIG := {"seconds": 6.0, "radius_m": 9.0, "damage_mult": 1.0, "retarget_s": 0.25}
var _host: Node3D
var _spawn: ZombieSpawn
var _dir: ZombieDirector
var _prior: ZombieDirector
var _prior_alive: int
var _ledger: Dictionary


func before_each() -> void:
	_host = Node3D.new()
	add_child_autofree(_host)
	_spawn = ZombieSpawn.new()
	_spawn.kind = &"window"
	_host.add_child(_spawn)
	_box(Vector3(0,-0.5,0), Vector3(32,1,32), Zombie.LAYER_WORLD)
	_prior = RoundManager.director
	_prior_alive = RoundManager.alive
	_ledger = Economy._scrip.duplicate()
	_dir = autofree(ZombieDirector.new())
	RoundManager.director = _dir


func after_each() -> void:
	RoundManager.director = _prior
	RoundManager.alive = _prior_alive
	Economy._scrip = _ledger
	ZombieRagdoll.clear_parked()


func _box(at: Vector3, size: Vector3, layer: int) -> void:
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	body.position = at
	body.collision_layer = layer
	body.add_child(shape)
	_host.add_child(body)


func _body(x: float, kind := "ganger") -> Zombie:
	var z := Zombie.new()
	_host.add_child(z)
	z.director = _dir
	_dir._pool.append(z)
	_spawn.position = Vector3(x,0.03,0)
	z.activate({"enemy_id": kind, "health": 250}, _spawn, null)
	z.set_physics_process(false)
	return z


func _contact(z: Zombie) -> void:
	z._state_t = float(z._cfg.attack_windup) - 0.01
	z._physics_process(0.02)


func test_conversion_replaces_player_swing_credits_weapon_and_releases_last_hostile() -> void:
	var z := _body(0)
	var victim := _body(1.3)
	var tint: Color = z._inst.inst_tint
	var wallet := Economy.get_scrip(1)
	watch_signals(GLBus)
	watch_signals(victim)
	z._enter(Zombie.State.ATTACK)
	assert_true(z.apply_turn(1, &"thompson", CONFIG))
	assert_true(z.is_turned())
	assert_ne(tint, z._inst.inst_tint)
	assert_eq(z.state, Zombie.State.CHASE)
	assert_eq(RoundManager.alive, 2)
	z._physics_process(0.01)
	assert_eq(z.state, Zombie.State.ATTACK)
	assert_eq(victim.hp, 250.0, "no damage before animation contact")
	_contact(z)
	assert_eq(victim.state, Zombie.State.DEAD)
	assert_signal_emitted_with_parameters(victim, "damaged", [250.0, &"torso", 1, &"turn"])
	assert_signal_emitted_with_parameters(GLBus, "enemy_killed", [&"ganger", &"torso", &"thompson", 1])
	assert_gt(Economy.get_scrip(1), wallet)
	assert_eq(RoundManager.alive, 1)
	for i in 50:
		z._physics_process(0.02)
	assert_false(z.is_turned(), "no remaining enemies restores normal chase")
	assert_eq(z.state, Zombie.State.CHASE)
	assert_eq(z._inst.inst_tint, tint)
	assert_false(z.apply_turn(1, &"thompson", CONFIG), "a lone enemy cannot hold the wave open")
	z.take_damage(500, &"torso", &"thompson", 1)
	assert_eq(RoundManager.alive, 0)


func test_swing_rechecks_door_on_contact() -> void:
	var z := _body(0)
	var victim := _body(1.4)
	assert_true(z.apply_turn(1, &"mp40", CONFIG))
	z._physics_process(0.01)
	_box(Vector3(0.7,1,0), Vector3(0.12,2,3), Zombie.LAYER_DOOR)
	await get_tree().physics_frame
	_contact(z)
	assert_eq(victim.hp, 250.0)


func test_recycled_victim_is_not_hit_by_previous_swing() -> void:
	var z := _body(0)
	var victim := _body(1.4)
	var old_life := victim.life_serial
	assert_true(z.apply_turn(1, &"mp40", CONFIG))
	z._physics_process(0.01)
	victim.deactivate()
	victim.activate({"health": 350}, _spawn, null)
	assert_gt(victim.life_serial, old_life)
	_contact(z)
	assert_eq(victim.hp, 350.0)


func test_authority_rare_exclusions_and_lifetime_limits() -> void:
	var rare := _body(0, "glasshide")
	var z := _body(1.4)
	assert_false(rare.apply_turn(1, &"mp40", CONFIG))
	assert_false(z.apply_turn(1, &"mp40", CONFIG))
	var both := CONFIG.merged({"allowed_kinds": ["ganger", "glasshide"], "seconds": 0.04}, true)
	z.puppet = true
	assert_false(z.apply_turn(1, &"mp40", both))
	assert_false(z.apply_freeze(1.5))
	assert_false(z.stun(1.0))
	z.puppet = false
	assert_true(z.apply_turn(1, &"mp40", both))
	assert_false(rare.apply_turn(1, &"mp40", both), "allies cannot target allies")
	z._physics_process(0.01)
	z._physics_process(0.04)
	assert_false(z.is_turned())
	assert_eq(z.state, Zombie.State.STAGGER, "interrupted swing cannot hit a player")
	assert_eq(rare.hp, 250.0)


func test_freeze_slows_then_staggers_and_stun_interrupts() -> void:
	var z := _body(0)
	assert_true(z.apply_freeze(1.5))
	assert_lt(z.frost_speed_mult(), 0.25)
	for i in 70:
		z._physics_process(0.02)
	assert_eq(z.state, Zombie.State.CHASE)
	assert_lt(z.frost_speed_mult(), 1.0)
	for i in 8:
		z._physics_process(0.02)
	assert_eq(z.state, Zombie.State.STAGGER)
	assert_eq(z.frost_speed_mult(), 1.0)
	z._enter(Zombie.State.ATTACK)
	assert_true(z.stun(0.7))
	assert_true(z.stun(0.2))
	assert_eq(z.state, Zombie.State.STAGGER)
	assert_almost_eq(z._react_len, 0.7, 0.001, "shorter stun never cancels a longer one")


func test_death_and_reuse_clear_every_effect() -> void:
	var z := _body(0)
	_body(1.3)
	assert_true(z.apply_turn(1, &"mp40", CONFIG))
	assert_true(z.apply_freeze(1.5))
	z.crucible_burn = true
	assert_true(z.is_burning())
	z.take_damage(500, &"torso", &"mp40", 1)
	assert_false(z.is_burning())
	assert_false(z.is_turned())
	assert_false(z.apply_freeze(1.5))
	z.deactivate()
	z.activate({"health": 250}, _spawn, null)
	assert_false(z.is_turned())
	assert_false(z.is_burning())
	assert_eq(z.frost_speed_mult(), 1.0)
	assert_eq(z._freeze_t, 0.0)
