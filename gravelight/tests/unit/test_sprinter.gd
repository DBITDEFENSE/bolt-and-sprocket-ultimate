extends GutTest
## Exercise the real collision shapes and attack clock in a small physics world.

const DT := 1.0 / 60.0
var world: SubViewport
var victim: Player
var runner: Zombie
var intent := MoveIntent.new()
var saved: Array


func _block(at: Vector3, size: Vector3, layer: int = 1) -> StaticBody3D:
	var body := StaticBody3D.new()
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	col.shape = shape
	body.add_child(col)
	body.collision_layer = layer
	world.add_child(body)
	body.global_position = at
	return body


func before_each() -> void:
	saved = [GameState.phase, GameState.god_mode, GameState.gravity_scale, Input.mouse_mode]
	GameState.phase = GameState.Phase.PLAYING
	GameState.god_mode = false
	GameState.gravity_scale = 1.0
	PerkManager.reset_match()
	world = SubViewport.new()
	world.own_world_3d = true
	add_child_autofree(world)
	_block(Vector3(0, -0.5, 0), Vector3(20, 1, 30))
	victim = Player.new()
	victim.bot_driven = true
	world.add_child(victim)
	victim.position = Vector3(0, 0.01, -3.2)
	victim.set_physics_process(false)
	var spawn := ZombieSpawn.new()
	spawn.kind = &"edge"
	world.add_child(spawn)
	runner = Zombie.new()
	world.add_child(runner)
	runner.activate({"tier": "sprint", "health": 1800}, spawn, victim)
	runner.forced_target = victim
	runner.set_physics_process(false)
	await get_tree().physics_frame
	await get_tree().physics_frame
	runner._halt(DT)
	victim.drive_bot(DT, intent)
	intent.clear()


func after_each() -> void:
	runner.deactivate()
	GameState.phase = saved[0]
	GameState.god_mode = saved[1]
	GameState.gravity_scale = saved[2]
	Input.mouse_mode = saved[3]


func _advance(ticks: int) -> void:
	for i: int in ticks:
		victim._physics_process(DT)
		victim.drive_bot(DT, intent)
		runner._physics_process(DT)


func test_rail_vault_chase_grab_throw_and_recover() -> void:
	victim.position.z = -5.85
	_block(Vector3(0, 0.5, -1.3), Vector3(4, 1, 0.4))
	await get_tree().physics_frame
	_advance(1)
	assert_eq(runner.state, Zombie.State.VAULT)
	assert_eq(runner.net_sub_state(), 6)
	_advance(18)
	assert_gt(runner.position.y, 1.0, "clears the rail")
	_advance(16)
	assert_eq(runner.state, Zombie.State.CHASE)
	assert_lt(runner.position.z, -1.9)
	_advance(30)
	assert_eq(runner.net_sub_state(), 4)
	assert_true(victim.sprinter_held())
	assert_eq(victim.hp, victim.max_hp - 50.0)
	var at := victim.position
	intent.move = Vector2(1, 0)
	intent.jump_pressed = true
	_advance(32)
	assert_lt(absf(victim.position.x - at.x), 0.05, "held against lateral input")
	assert_lt(victim.position.y, 0.05, "no jump during the hold")
	assert_lt(victim.position.distance_to(runner.position), at.distance_to(runner.position), "pulled in")
	assert_gt(runner._grab_t, 0.0)
	at = victim.position
	intent.clear()
	_advance(22)
	assert_false(victim.sprinter_held())
	assert_gt(victim.position.y, 0.04)
	assert_lt(victim.position.z, at.z - 0.4)
	for i: int in 40:
		victim.drive_bot(DT, intent)
		if victim._sprinter_ground > 0.0:
			break
	assert_gt(victim._sprinter_ground, 0.0)
	assert_true(victim.is_on_floor())
	assert_true(NetMatch.flags_prone(NetMatch.local_flags(victim)), "teammates see the fall")
	assert_eq(victim.hp, victim.max_hp - 50.0, "no second damage on flat ground")
	assert_false(victim.can_be_caught())
	for i: int in 34:
		victim.drive_bot(DT, intent)
	assert_eq(victim._sprinter_ground, 0.0)
	intent.move = Vector2.RIGHT
	for i: int in 12:
		victim.drive_bot(DT, intent)
	assert_gt(victim.position.x, 0.2)


func test_dodge_and_melee_escape() -> void:
	_advance(6)
	assert_eq(runner.state, Zombie.State.ATTACK)
	victim.position.x = 2.0
	_advance(24)
	assert_eq(victim.hp, victim.max_hp)
	assert_false(victim.sprinter_held())
	victim.position = runner.position + Vector3.FORWARD * 1.2
	runner._enter(Zombie.State.ATTACK, true)
	_advance(30)
	assert_true(victim.sprinter_held())
	runner.take_damage(1.0, &"torso", &"test", 0, &"melee")
	assert_false(victim.sprinter_held())
	assert_eq(victim._sprinter_flight, 0.0)
	assert_eq(runner.state, Zombie.State.STAGGER)


func test_recycle_releases_and_no_other_grabber_can_steal_hold() -> void:
	_advance(30)
	assert_true(victim.sprinter_held())
	assert_false(victim.can_be_caught())
	runner.deactivate()
	assert_false(victim.sprinter_held())
	assert_eq(victim._sprinter_flight, 0.0)
	assert_null(runner._grab_target)


func test_no_vault_through_door_or_low_ceiling() -> void:
	victim.position.z = -6.0
	var rail := _block(Vector3(0, 0.5, -1.3), Vector3(5, 1, 0.4), Zombie.LAYER_DOOR)
	await get_tree().physics_frame
	assert_false(runner._try_vault(1.0))
	rail.collision_layer = Zombie.LAYER_WORLD
	_block(Vector3(0, 2.3, -1.3), Vector3(4, 0.2, 5))
	await get_tree().physics_frame
	assert_false(runner._try_vault(1.0))


func test_invulnerability_blocks_grab() -> void:
	GameState.god_mode = true
	_advance(30)
	assert_false(victim.sprinter_held())
	assert_eq(victim.hp, victim.max_hp)


func test_non_sprinter_keeps_ordinary_hit() -> void:
	runner.debug_set_tier(&"walk")
	victim.position.z = -1.1
	_advance(31)
	assert_eq(victim.hp, victim.max_hp - 50.0)
	assert_false(victim.sprinter_held())
	assert_false(runner._pouncing)


func test_kill_during_clutch_prevents_throw() -> void:
	_advance(31)
	assert_true(victim.sprinter_held())
	runner.take_damage(runner.hp + 100.0, &"torso", &"test", 0, &"world")
	assert_false(victim.sprinter_held())
	assert_eq(victim._sprinter_flight, 0.0)
	assert_null(runner._grab_target)
	for i: int in 340:
		victim._physics_process(DT)
	assert_true(victim.can_be_caught(), "protection expires without the old attacker")


func test_door_shuts_before_contact() -> void:
	_advance(6)
	_block(Vector3(0, 1.5, -2.58), Vector3(4, 3, 0.14), Zombie.LAYER_DOOR)
	await get_tree().physics_frame
	_advance(25)
	assert_false(victim.sprinter_held())
	assert_eq(victim.hp, victim.max_hp)


func test_mantle_to_high_ground_and_interrupt() -> void:
	_block(Vector3(0, 0.65, -3.5), Vector3(5, 1.3, 4.6))
	victim.position = Vector3(0, 1.32, -4.7)
	await get_tree().physics_frame
	_advance(1)
	assert_eq(runner.state, Zombie.State.VAULT)
	assert_eq(runner.net_sub_state(), 5)
	_advance(34)
	assert_eq(runner.state, Zombie.State.CHASE)
	assert_almost_eq(runner.position.y, 1.3, 0.05)
	_advance(30)
	assert_true(victim.sprinter_held())
	runner.force_stagger()
	assert_false(victim.sprinter_held())
	assert_eq(victim._sprinter_flight, 0.0)


func test_owner_receives_grab_throw_and_puppet_poses() -> void:
	var session := NetMatch.new()
	add_child_autofree(session)
	session.local_player = victim
	session.on_op(&"sprinter_hit", [50.0, victim.position + Vector3.BACK])
	assert_true(victim.sprinter_held())
	session.on_op(&"sprinter_release", [Vector3.FORWARD])
	assert_gt(victim._sprinter_flight, 0.0)
	assert_lt(victim.velocity.z, 0.0)
	runner.make_puppet()
	runner._puppet_enter(Zombie.State.VAULT, 6)
	assert_eq(runner._climb_clip, "vault_b")
	runner._puppet_enter(Zombie.State.ATTACK, 4)
	assert_eq(runner._attack_clip, "grab")
	assert_gt(ZombieClips.length_of("grab"), 1.25)


func test_door_filters_voice_then_opens() -> void:
	var door := _block(Vector3(0, 1.4, -1.6), Vector3(4, 3, 0.14), Zombie.LAYER_DOOR)
	victim.camera.current = true
	await get_tree().physics_frame
	AudioDirector.creature_voice(runner, "sprinter_scream", 0.0, 4)
	var slot: AudioStreamPlayer3D = AudioDirector._voice_list("sprinter_scream|3d").back()
	AudioDirector._physics_process(DT)
	assert_eq(slot.bus, AudioDirector.BEHIND_WALL)
	door.collision_layer = 0
	await get_tree().physics_frame
	AudioDirector._physics_process(0.25)
	assert_eq(slot.bus, &"SFX")


func test_moving_voice_and_recycled_slot() -> void:
	AudioDirector.creature_voice(runner, "sprinter_scream", 0.0, 4)
	var voices := AudioDirector._voice_list("sprinter_scream|3d")
	assert_false(voices.is_empty())
	if voices.is_empty():
		return
	var slot: AudioStreamPlayer3D = voices.back()
	runner.position.x += 1.0
	AudioDirector._physics_process(DT)
	assert_almost_eq(slot.global_position.x, runner.global_position.x, 0.01)
	AudioDirector.creature_voice(runner, "zombie_groan", 0.0, 1)
	assert_true(slot.playing)
	runner.deactivate()
	assert_false(slot.playing)
