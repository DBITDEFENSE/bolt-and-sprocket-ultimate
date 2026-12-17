extends Node
## godot --headless --audio-driver Dummy --path . res://gravelight/tools_src/smoke_round_recovery.tscn
## Use real pooled bodies, navigation and explosions. Step the director's recovery
## clock explicitly so a 30-second timeout doesn't need 1,800 rendered frames.

var _director: ZombieDirector
var _player: Player
var _failures: int = 0
var _ends: int = 0


func _ready() -> void:
	ProfileSave.path = "user://_qa_round_recovery_profile.json"
	ProfileSave.profile = ProfileSave.new_profile()
	GLSettings.path = "user://_qa_round_recovery_settings.cfg"
	_run.call_deferred()


func _check(ok: bool, label: String) -> void:
	print("[recovery] %s %s" % ["ok" if ok else "FAIL", label])
	if not ok:
		_failures += 1


func _spawn(distance: float) -> Zombie:
	var at: Vector3 = _player.global_position + Vector3.LEFT * distance
	var z: Zombie = _director.activate_reserved(RoundManager.take_spawn(), at)
	if z != null:
		z._enter(Zombie.State.CHASE)
		z.target = _player
		z.set_physics_process(false)
	return z


func _near_player(z: Zombie) -> bool:
	if not is_instance_valid(z) or not _director.active_zombies().has(z):
		return false
	var distance: float = z.global_position.distance_to(_player.global_position)
	var nav: RID = z.get_world_3d().navigation_map
	var nearest: Vector3 = NavigationServer3D.map_get_closest_point(nav, z.global_position)
	return distance >= 2.0 and distance <= 25.0 and nearest.distance_to(z.global_position) < 0.6


func _run() -> void:
	Campaign.reset()
	GameState.bot_count = 0
	var map: MapRoot = (load("res://gravelight/maps/map00_crossroads/map00.tscn") as PackedScene).instantiate() as MapRoot
	map.auto_rounds = false
	get_tree().root.add_child(map)
	_director = map.director
	_player = map.player
	GameState.god_mode = true
	GameState.open_zone(&"FLUGFELD")
	_player.global_position = Vector3(-210.0, 0.05, 66.0)
	for i: int in 20:
		await get_tree().physics_frame
	# Round two skips the scripted patrons, who reserve part of the first wave.
	_director.set_physics_process(false)
	GLBus.round_ended.connect(func(_number: int) -> void: _ends += 1)
	RoundManager.current_round = 1
	RoundManager.advance_round()
	RoundManager.to_spawn = 2
	RoundManager.round_total = 2
	var stuck: Zombie = _spawn(40.0)
	if stuck == null:
		_check(false, "pool supplied a zombie")
		_finish()
		return
	GLBus.dev_overlay_toggled.emit(&"zombies", true)
	await get_tree().process_frame
	await get_tree().process_frame
	_check(map.hud._zombie_markers.points.size() == 1 and map.hud._debug_label.text.contains("Zombies alive 1"), "debug overlay tracks the living enemy")
	GLBus.dev_overlay_toggled.emit(&"zombies", false)
	var hp: float = stuck.hp
	var before: int = _director.stranded_relocations
	stuck._repath_t = 99.0
	for i: int in 6:
		_director._update_stranded(1.0)
	_check(is_zero_approx(stuck._repath_t) and _director.stranded_relocations == before,
		"a frozen chaser repaths before relocating, with another spawn queued")
	for i: int in 5:
		_director._update_stranded(1.0)
		if _director.stranded_relocations > before:
			break
	_check(_director.stranded_relocations == before + 1 and _near_player(stuck), "stalled chaser comes back near the player")
	stuck.global_position.y = -500.0
	stuck.velocity = Vector3.DOWN * 30.0
	_director._update_stranded(1.0)
	_check(_director.stranded_relocations == before + 2 and _near_player(stuck) and stuck.velocity.is_zero_approx(),
		"kill plane returns the same body to navigable ground and stops its fall")
	_check(is_equal_approx(stuck.hp, hp) and RoundManager.remaining() == 2, "recovery preserves health and the wave total")

	# Blast behind the enemy relative to its target. The corpse should fall
	# toward the player, even if the zombie was facing the opposite way.
	var push := (_player.global_position - stuck.global_position).slide(Vector3.UP).normalized()
	Explosion.detonate(map, stuck.global_position + Vector3.UP - push * 0.3, {"radius": 1.5, "damage": hp * 3.0}, _player.player_id)
	_check(stuck.death_direction.dot(push) > 0.99 and stuck.blast_direction.is_zero_approx(),
		"blast direction is captured from the detonation and cleared for the next hit")
	await get_tree().process_frame
	_check(not stuck.is_active() and RoundManager.remaining() == 1 and _ends == 0, "explosive kill leaves only the queued spawn")
	var last: Zombie = _spawn(54.0)
	if last == null:
		_check(false, "pool supplied the last zombie")
		_finish()
		return
	# This one is making steady progress. Only the lack-of-contact timer should fire.
	before = _director.stranded_relocations
	var rescued_at: int = 0
	for second: int in range(1, 34):
		last.global_position.x += 1.0
		last._agent.target_position = _player.global_position
		last._agent.get_next_path_position()
		_director._update_stranded(1.0)
		if _director.stranded_relocations > before:
			rescued_at = second
			break
	_check(rescued_at >= 30 and rescued_at <= 32 and _near_player(last),
		"last chaser without contact returns after about 30s (observed %ds)" % rescued_at)
	_check(RoundManager.remaining() == 1 and _ends == 0, "one live enemy holds the wave open")
	last.queue_free()  # no death signal
	_director.set_physics_process(true)
	for i: int in 75:
		await get_tree().physics_frame
		if _ends > 0 and i > 4:
			break
	_check(_director.active_zombies().is_empty() and RoundManager.remaining() == 0,
		"freeing the last pooled enemy leaves zero living zombies")
	_check(RoundManager.state == RoundManager.State.BREAK and _ends == 1, "round ends exactly once without a death signal")
	_finish()


func _finish() -> void:
	print("[recovery] RESULT %s (%d failed)" % ["PASS" if _failures == 0 else "FAIL", _failures])
	get_tree().quit(_failures)
