extends Node
## godot --headless --audio-driver Dummy --fixed-fps 60 --path . res://gravelight/tools_src/smoke_field_rounds.tscn
## Exercise a full early wave and a full Totenross wave. Shorten spawn intervals,
## keep both wave sizes intact and simulate hits with normal damage processing.

const APPROACH := Vector3(-16.0, 0.0, 30.0)
const STAND := Vector3(-53.0, 0.05, 30.0)

var _map: MapRoot
var _ends: Array[int] = []
var _failed: int = 0


func _ready() -> void:
	ProfileSave.path = "user://_qa_field_rounds_profile.json"
	ProfileSave.profile = ProfileSave.new_profile()
	GLSettings.path = "user://_qa_field_rounds_settings.cfg"
	GLSettings.values["homage_bosses"] = true
	GLSettings.values["egg_mode"] = "off"
	_run.call_deferred()


func _check(ok: bool, what: String) -> void:
	print("[field-rounds] %s %s" % ["ok" if ok else "FAIL", what])
	if not ok:
		_failed += 1


func _run() -> void:
	Campaign.reset()
	GameState.bot_count = 0
	_map = (load("res://gravelight/maps/map00_crossroads/map00.tscn") as PackedScene).instantiate() as MapRoot
	_map.auto_rounds = false
	get_tree().root.add_child(_map)
	GameState.god_mode = true
	GameState.open_zone(&"GROUNDS")
	(_map.get_node("Gameplay/Door_Airfield") as BuyDoor).open(1)
	_map.player.global_position = STAND
	for i: int in 20:
		await get_tree().physics_frame
	_check(ZoneVolume.zone_at(get_tree(), _map.player.global_position) == &"FLUGFELD", "player on the open airfield")
	GLBus.round_ended.connect(func(n: int) -> void: _ends.append(n))
	_map.director.set_spawn_boost(&"FLUGFELD", 5.0)
	# Start just east of the gate to exercise both the purchased door and the
	# region boundary. Keep the encounter's real zones, schedule and target AI.
	var horses: HorseRound = _map.get_node("HorseRound_20") as HorseRound
	await _wave(2)
	if RoundManager.state == RoundManager.State.BREAK:
		await _wave(20)
	_check(_ends == [2, 20], "one completion signal per wave (%s)" % str(_ends))
	_check(horses.kills == 1 and horses.left_count == 0, "Totenross killed, no timed retreat")
	print("[field-rounds] RESULT %s (%d failed)" % ["PASS" if _failed == 0 else "FAIL", _failed])
	get_tree().quit(_failed)


func _wave(number: int) -> void:
	RoundManager.debug_set_round(number)
	RoundManager.advance_round()
	var expected: int = RoundManager.round_total
	var lead: Zombie
	if number == 2:
		var spec: Dictionary = RoundManager.take_spawn()
		spec["tier"] = &"run"
		lead = _map.director.activate_reserved(spec, APPROACH)
	var kills: int = 0
	var reached: bool = false
	var previous: Vector3 = Vector3.INF
	var largest_step: float = 0.0
	for frame: int in 60 * 28:
		await get_tree().physics_frame
		if RoundManager.state != RoundManager.State.ROUND:
			break
		for z: Zombie in _map.director.active_zombies():
			if z is HorseBoss or (not reached and z == lead):
				if z is HorseBoss and not previous.is_finite():
					# Exercise the complete route from outside the gate even though
					# scheduled bosses now appear alongside the runway.
					z.global_position = APPROACH
					z.force_repath()
				if previous.is_finite():
					largest_step = maxf(largest_step, previous.distance_to(z.global_position))
				previous = z.global_position
				if z.global_position.distance_to(_map.player.global_position) > 3.0:
					continue
				reached = true
				print("[field-rounds] %s reached player at %s after %.2fs" % [z.enemy_id, z.global_position, frame / 60.0])
			elif frame % 6 != 0:
				continue
			if z.take_damage(z.max_hp * 5.0, &"torso", &"frag", 1, &"explosive") and not z is HorseBoss:
				kills += 1
	_check(reached and largest_step < 1.0, "round %d pursuer closed to 3m without teleporting (last %s, max step %.2fm)" % [number, previous, largest_step])
	_check(kills >= expected and expected > 0, "round %d full horde killed (%d scheduled, %d including extras)" % [number, expected, kills])
	_check(RoundManager.state == RoundManager.State.BREAK and RoundManager.remaining() == 0,
		"round %d ended with zero remaining (alive %d, queued %d)" % [number, RoundManager.alive, RoundManager.to_spawn])
