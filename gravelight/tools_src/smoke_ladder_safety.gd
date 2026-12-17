extends Node
## godot --headless --audio-driver Dummy --fixed-fps 60 --path . res://gravelight/tools_src/smoke_ladder_safety.tscn
## Exercise a pair of live zombies on the watchtower's first landing. Keep
## them still for the precise timing checks, then let both pursue the player.

var _map: MapRoot
var _p: Player
var _ladder: LadderClimb
var _pair: Array[Zombie] = []
var _failed := 0


func _ready() -> void:
	ProfileSave.path = "user://_qa_ladder_safety_profile.json"
	ProfileSave.profile = ProfileSave.new_profile()
	GLSettings.path = "user://_qa_ladder_safety_settings.cfg"
	GLSettings.values["egg_mode"] = "off"
	_run.call_deferred()


func _check(ok: bool, label: String) -> void:
	print("[ladder-safety] %s %s" % ["ok" if ok else "FAIL", label])
	if not ok:
		_failed += 1


func _wait(seconds: float) -> void:
	for i: int in roundi(seconds * Engine.physics_ticks_per_second):
		await get_tree().physics_frame


func _run() -> void:
	Campaign.reset()
	GameState.bot_count = 0
	_map = (load("res://gravelight/maps/map00_crossroads/map00.tscn") as PackedScene).instantiate() as MapRoot
	_map.auto_rounds = false
	get_tree().root.add_child(_map)
	GameState.god_mode = false
	await _wait(0.3)
	_p = _map.player
	for candidate: Node in get_tree().get_nodes_in_group(&"ladders"):
		if candidate.name == &"TowerLadder_Foot":
			_ladder = candidate as LadderClimb
	_check(_ladder != null, "watchtower ladder available")
	if _ladder != null:
		_p.global_position = _ladder.global_position + Vector3.UP * 0.05
		_p.velocity = Vector3.ZERO
		await _wait(0.1)
		for side: float in [-1.0, 1.0]:
			var spot := _ladder.to_pos + Vector3(side * 0.85, 0.0, 0.24)
			var z := _map.director.activate_reserved(RoundManager.take_extra_spawn(), spot)
			if z != null:
				z.set_physics_process(false)
				z._enter(Zombie.State.CHASE)
				_pair.append(z)
		_check(_pair.size() == 2, "two ordinary zombies spawned")
		if _pair.size() == 2:
			await _check_hits()
			await _check_climb()
			await _check_campers()
	print("[ladder-safety] RESULT %s (%d failed)" % ["PASS" if not _failed else "FAIL", _failed])
	get_tree().quit(_failed)


func _check_hits() -> void:
	var before := _p.hp
	_p.take_hit(10.0, _pair[0])
	_p.take_hit(10.0, _pair[1])
	_check(is_equal_approx(_p.hp, before - 10.0), "two simultaneous enemy hits cost one hit (HP %.1f)" % _p.hp)
	_p.take_hit(2.0, _p)
	_check(is_equal_approx(_p.hp, before - 12.0), "fall damage bypasses enemy protection")
	await _wait(0.35)
	_p.take_hit(10.0, _pair[1])
	_check(is_equal_approx(_p.hp, before - 12.0), "protected at 0.35 s")
	await _wait(0.10)
	_p.take_hit(10.0, _pair[1])
	_check(is_equal_approx(_p.hp, before - 22.0), "vulnerable at 0.45 s")


func _check_climb() -> void:
	var start := _p.global_position
	_ladder.interact(_p)
	await _wait(1.0)
	_check(_p.carry == _ladder and _p.global_position.y > start.y + 0.4, "climbing above the yard")
	_check(_p.prompt_text.contains("Drop back down"), "Jump hint visible on the rungs")
	Input.action_press(&"jump")
	await get_tree().physics_frame
	await get_tree().physics_frame
	Input.action_release(&"jump")
	_check(_p.carry == null and not _ladder.is_climbing(_p) and _p.weapons.hands_mode == &""
		and not _p.prompt_text.contains("Drop back down") and _p.global_position.distance_to(start) < 0.10,
		"Jump returned to the original foothold, hands free (%s)" % _p.global_position)
	if _p.carry != null:
		return
	_ladder.interact(_p)
	for i: int in ceili((_ladder.ride_seconds(start.y) + 0.5) * Engine.physics_ticks_per_second):
		if _p.carry == null:
			break
		await get_tree().physics_frame
	_check(_p.carry == null and _p.global_position.distance_to(_ladder.to_pos) < 0.1, "second climb reached the landing")
	_p.hp = _p.max_hp
	_p.take_hit(10.0, _pair[0])
	_check(is_equal_approx(_p.hp, _p.max_hp), "protected on dismount")
	await _wait(1.2)
	_p.take_hit(10.0, _pair[1])
	_check(is_equal_approx(_p.hp, _p.max_hp), "protected at 1.20 s after dismount")
	await _wait(0.1)
	_p.take_hit(10.0, _pair[1])
	_check(is_equal_approx(_p.hp, _p.max_hp - 10.0), "vulnerable at 1.30 s after dismount")


func _check_campers() -> void:
	GameState.god_mode = true
	var landing := _ladder.to_pos
	for z: Zombie in _pair:
		_check(z.global_position.distance_to(landing) < 1.1, "camper starts inside the exit at %s" % z.global_position)
		z.set_physics_process(true)
	await _wait(2.0)
	for z: Zombie in _pair:
		var offset := z.global_position - landing
		var gap := Vector2(offset.x, offset.z).length()
		_check(z.is_active() and absf(offset.y) < 0.3 and gap >= 1.08, "camper made room on the landing (%.2f m, %s)" % [gap, z.global_position])
	_check(_p.global_position.distance_to(landing) < 0.2, "player kept their footing")
