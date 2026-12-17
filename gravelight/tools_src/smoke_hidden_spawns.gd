extends Node
## Crossroads, --headless --audio-driver Dummy --fixed-fps 60.
## Check real view cones and walls, then reduce only the spawn list so that
## difficult cases (even every marker watched) occur on demand.

const WEST := Vector3(-150, 0, 39)
const EAST := Vector3(-118, 0, 49)
var map: MapRoot
var p: Player
var d: ZombieDirector
var fails := 0
var arrivals: Array[Vector3] = []


func _ready() -> void:
	ProfileSave.path = "user://_qa_hidden_spawns.json"
	ProfileSave.profile = ProfileSave.new_profile()
	GLSettings.path = "user://_qa_hidden_spawns.cfg"
	GLSettings.values["egg_mode"] = "off"
	_run.call_deferred()


func _check(ok: bool, label: String) -> void:
	print("[hidden] ", "ok " if ok else "FAIL ", label)
	if not ok:
		fails += 1


func _frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func _place(at: Vector3, yaw: float) -> void:
	p.global_position = at + Vector3.UP * 0.05
	p.rotation.y = yaw
	p.set_look_pitch(0.0)
	p.velocity = Vector3.ZERO
	await _frames(10)


func _run() -> void:
	Campaign.reset()
	GameState.bot_count = 0
	map = (load("res://gravelight/maps/map00_crossroads/map00.tscn") as PackedScene).instantiate() as MapRoot
	map.auto_rounds = false
	map.intro_text = ""
	get_tree().root.add_child(map)
	get_tree().current_scene = map
	p = map.player
	d = map.director
	GameState.god_mode = true
	GameState.open_zone(&"GROUNDS")
	map.get_node("Gameplay/Door_Rocket").open(1)
	map.get_node("Gameplay/Door_Airfield").open(1)
	map.get_node("Gameplay/Door_Hangar2").open(1)
	await _frames(45)
	d._rng.seed = 467
	var hut := Vector3(87.64, 0, 28.3)
	await _place(hut, PI)
	_check(p.is_on_floor() and d._spawn_seen(hut + Vector3.BACK * 8, [p]), "watch office doorway visible")
	var wall := hut + Vector3(6, 0, 8)
	_check(p.camera.is_position_in_frustum(wall + Vector3.UP) and not d._spawn_seen(wall, [p]), "watch office wall hides in-frame marker")
	_picks("watch office south")
	await _place(hut, -PI / 2.0)
	_picks("watch office east")
	var service := map.get_node_or_null("HangarServicePit") as ZombieSpawn
	await _place(Vector3(-80, 0, 25), 0)
	_check(service != null and d.spawn_spot_ok(service.global_position) and d._spawn_seen(service.global_position, [p]), "hangar service pit clear and visible")
	_picks("assembly north")
	await _place(Vector3(-80, 0, 25), -PI / 2.0)
	_check(service != null and not d._spawn_seen(service.global_position, [p]), "quarter turn hides service pit")
	_picks("assembly east")
	await _place(Vector3(-113.6, 0, 26.5), PI)
	_check(d._spawn_seen(Vector3(-113.6, 0, 36), [p]), "Hangar Two sightline through open west door")
	_picks("evacuation south")
	await _place(Vector3(-113.6, 0, 26.5), -PI / 2.0)
	_picks("evacuation east")
	await _apron()
	print("[hidden] RESULT ", "PASS" if fails == 0 else "FAIL")
	get_tree().quit(fails)


func _picks(place: String) -> void:
	for fallback: bool in [false, true]:
		var hidden := 0
		for i in 16:
			var sp := d._choose_spawn(false, fallback)
			if sp != null and not d._spawn_seen(sp.global_position, [p]):
				hidden += 1
		_check(hidden == 16, "%s fallback=%s, %d/16 hidden" % [place, fallback, hidden])


func _apron() -> void:
	# Same kind, equal distance, both beyond the old 10 m proximity filter.
	var west: ZombieSpawn
	var east: ZombieSpawn
	for sp: ZombieSpawn in get_tree().get_nodes_in_group(&"zombie_spawns"):
		sp.enabled = false
		if sp.global_position.distance_to(WEST) < 0.1:
			west = sp
		elif sp.global_position.distance_to(EAST) < 0.1:
			east = sp
	if east == null or west == null:
		_check(false, "missing apron markers")
		return
	east.enabled = true
	west.enabled = true
	var mid := (WEST + EAST) * 0.5
	var yaw := atan2(WEST.x - EAST.x, WEST.z - EAST.z)
	await _place(mid, yaw)
	d.set_physics_process(false)
	RoundManager.debug_set_round(4)
	RoundManager.next_special = 40
	RoundManager.next_boss = 41
	RoundManager.advance_round()
	_check(d._spawn_seen(EAST, [p]) and not d._spawn_seen(WEST, [p]), "equal-distance pair faces east")
	_check(d._choose_spawn(true) == west and d._choose_spawn(true, true) == west, "both pools choose west")
	await _place(mid, yaw + PI)
	_check(d._choose_spawn(true) == east and d._choose_spawn(true, true) == east, "turn around reverses both choices")
	var peer := Player.new()
	peer.player_id = 2
	peer.is_local = false
	map.add_child(peer)
	peer.set_physics_process(false)
	peer.set_process(false)
	peer.global_position = mid + Vector3.FORWARD * 1.5
	peer.rotation.y = yaw
	_check(d._spawn_seen(EAST, [p, peer]) and d._choose_spawn(true) == null and d._choose_spawn(true, true) == null,
		"second human covers remaining marker even with a non-current camera")
	peer.downed = true
	_check(d._choose_spawn(true) == east, "downed player stops watching")
	peer.queue_free()
	east.enabled = false
	await _place(WEST + Vector3.BACK * 14.0, PI)
	_scatter()
	await _place(WEST + Vector3.BACK * 14.0, 0)
	var old_distance := west.hide_from_m
	west.hide_from_m = 32.0
	_check(d._choose_spawn() == null and d._watched_marker, "proximity rejection also tries an immediate alternative")
	await _watched_round()
	west.hide_from_m = old_distance


func _scatter() -> void:
	# Occupy the marker and preview its deterministic first free slot.
	# Aim just far enough off-centre to see the slot but not the marker.
	var blocker := d.activate_reserved(RoundManager.take_extra_spawn(), WEST)
	blocker.set_physics_process(false)
	d._rng.seed = 172
	var state := d._rng.state
	var marker := d._choose_spawn()
	if marker == null:
		_check(false, "ground scatter setup")
		return
	var slot := d._scatter(marker.global_position, 0, true)
	var exposed := false
	if slot.is_finite():
		for i in 340:
			p.rotation.y = deg_to_rad(20.0 + i * 0.2) * signf(WEST.x - slot.x)
			if not d._spawn_seen(WEST, [p]) and d._spawn_seen(slot, [p]):
				exposed = true
				break
	_check(exposed, "occupant forces first free slot into view at %s" % slot)
	d._rng.state = state
	GLBus.enemy_spawned.connect(_record)
	var pending := RoundManager.to_spawn
	var made := d._spawn_one()
	_check(made and RoundManager.to_spawn == pending - 1 and arrivals.size() == 1 and not d._spawn_seen(arrivals[0], [p]),
		"visible scatter rechecked before activation: %s" % [arrivals])
	_clear()


func _record(_id: StringName, instance: int) -> void:
	var z := instance_from_id(instance) as Zombie
	arrivals.append(z.global_position)


func _clear() -> void:
	for z: Zombie in d.active_zombies():
		z.take_damage(z.max_hp * 5.0, &"torso", &"frag", 1, &"explosive")


func _watched_round() -> void:
	_check(d._spawn_seen(WEST, [p]) and d._choose_spawn() == null and d._choose_spawn(false, true) == null,
		"all eligible markers watched")
	arrivals.clear()
	var expected := RoundManager.to_spawn
	d.set_spawn_boost(&"FLUGFELD", 5.0)
	d.set_physics_process(true)
	var first := -1
	for i in 60 * 18:
		await get_tree().physics_frame
		if first < 0 and not arrivals.is_empty():
			first = i
		if RoundManager.state == RoundManager.State.BREAK:
			break
		_clear()
	var visible := 0
	for point in arrivals:
		if d._spawn_seen(point, [p]):
			visible += 1
	_check(first >= 0 and first < 180 and d.no_spawn_fallbacks == 0, "first hidden replacement in %d ticks, no timeout" % first)
	_check(expected > 0 and arrivals.size() == expected and visible == 0, "hidden replacements %d/%d" % [arrivals.size() - visible, expected])
	_check(RoundManager.state == RoundManager.State.BREAK and RoundManager.remaining() == 0, "fully watched wave still ends")
