extends Node
## godot --headless --audio-driver Dummy --fixed-fps 60 --path . res://gravelight/tools_src/smoke_near_boss.tscn
## Real scheduled entrances with the ordinary horde omitted and short warnings.
## Validate the actor itself, not a separately sampled candidate.

const SOLIDS := Zombie.LAYER_WORLD | Zombie.LAYER_DOOR | Barricade.LAYER_BARRICADE

var _map: MapRoot
var _failed := 0
var _spawned: Dictionary = {}


func _ready() -> void:
	ProfileSave.path = "user://_qa_near_boss_profile.json"
	ProfileSave.profile = ProfileSave.new_profile()
	GLSettings.path = "user://_qa_near_boss_settings.cfg"
	GLSettings.values["homage_bosses"] = true
	GLSettings.values["egg_mode"] = "off"
	_run.call_deferred()


func _check(ok: bool, label: String) -> void:
	print("[near-boss] %s %s" % ["ok" if ok else "FAIL", label])
	if not ok:
		_failed += 1


func _frames(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


func _run() -> void:
	Campaign.reset()
	GameState.bot_count = 0
	_map = (load("res://gravelight/maps/map00_crossroads/map00.tscn") as PackedScene).instantiate() as MapRoot
	get_tree().root.add_child(_map)
	GameState.god_mode = true
	await _frames(20)
	var koloss := _map.get_node("KolossRound") as KolossRound
	var horse := _map.get_node("HorseRound_20") as HorseRound
	for encounter: HomageEncounter in [koloss, horse]:
		encounter.cfg = encounter.cfg.duplicate(true)
		encounter.cfg.arrival.spawn_at = 0.6
	GLBus.enemy_spawned.connect(_record)
	_map.director._rng.seed = 71220
	var mask := _map.director.nav_mask
	_map.director.nav_mask = 0
	_check(_map.director.boss_spawn_point() == Vector3.INF, "no placement when all navigation layers are disabled")
	_map.director.nav_mask = mask
	await _wave(12, &"der_koloss", Vector3(14.5, 0.05, 13.4), PI, &"TAPROOM")
	GameState.open_zone(&"GROUNDS")
	(_map.get_node("Gameplay/Door_Airfield") as BuyDoor).open(1)
	# The regular Foreman rotates on maps 1 and 2. Opt Crossroads in for
	# this test so his scheduled entrance runs against the airfield bake.
	var cfg: Dictionary = GLData.table("enemies").enemies.foreman
	var maps: Array = cfg.maps
	cfg.maps = [String(GameState.map_id)]
	await _wave(13, &"foreman", Vector3(-340, 0.05, 32), 0.0, &"FLUGFELD")
	cfg.maps = maps
	await _wave(20, &"totenross", Vector3(-386, 0.05, 66), PI / 2.0, &"FLUGFELD")
	print("[near-boss] RESULT %s (%d failed)" % ["PASS" if _failed == 0 else "FAIL", _failed])
	get_tree().quit(_failed)


func _record(id: StringName, instance: int) -> void:
	var z := instance_from_id(instance) as Zombie
	if z is Foreman or z is Koloss or z is HorseBoss:
		_spawned[id] = [z, z.global_position]


func _wave(n: int, id: StringName, stand: Vector3, yaw: float, zone: StringName) -> void:
	var p := _map.player
	p.global_position = stand
	p.rotation.y = yaw
	p.velocity = Vector3.ZERO
	await _frames(8)
	_check(p.is_on_floor() and ZoneVolume.zone_at(get_tree(), p.global_position) == zone, "player standing in %s for %s" % [zone, id])
	RoundManager.debug_set_round(n)
	RoundManager.next_boss = n if id == &"foreman" else 40
	RoundManager.next_special = 41
	RoundManager.advance_round()
	RoundManager.to_spawn = 0
	_map.director._screamer_at = -1.0
	for i: int in 5 * Engine.physics_ticks_per_second:
		if _spawned.has(id) or RoundManager.state != RoundManager.State.ROUND:
			break
		await get_tree().physics_frame
	_check(_spawned.has(id), "round %d scheduled %s" % [n, id])
	if not _spawned.has(id):
		var d := _map.director
		var nav := _map.get_world_3d().navigation_map
		var pos := p.global_position
		print("[near-boss] no arrival: state ", RoundManager.state, " pending ", d._boss_pending, " staging ", RoundManager.staging(), " pos ", pos, " zone open ", GameState.is_zone_open(zone), " mask ", d.nav_mask, " candidate ", d.boss_spawn_point(), " path ", NavigationServer3D.map_get_path(nav, pos + Vector3.LEFT * 8.0, pos, true, d.nav_mask))
		return
	var z: Zombie = _spawned[id][0]
	var at: Vector3 = _spawned[id][1]
	_validate(z, at, zone)
	z.take_damage(z.max_hp * 10.0, &"torso", &"frag", 1, &"explosive")
	await _frames(5)
	_check(RoundManager.state == RoundManager.State.BREAK and RoundManager.remaining() == 0, "round %d released on kill" % n)


func _validate(z: Zombie, at: Vector3, zone: StringName) -> void:
	var p := _map.player
	var distance := at.distance_to(p.global_position)
	var limits: Dictionary = GLData.table("rounds")["boss_spawn"]
	var lo := float(limits.min_m)
	var hi := float(limits.max_m)
	_check(distance >= lo and distance <= hi and ZoneVolume.zone_at(get_tree(), at) == zone,
		"%s spawned %.2f m away at %s" % [z.enemy_id, distance, at])
	var space := _map.get_world_3d().direct_space_state
	var floor_hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(at + Vector3.UP * 0.15, at + Vector3.DOWN * 0.30, Zombie.LAYER_WORLD))
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = z._collision.shape
	q.transform = Transform3D(z.global_basis, at) * z._collision.transform
	q.collision_mask = SOLIDS | Zombie.LAYER_ZBODY | Zombie.LAYER_PLAYER
	q.exclude = [z.get_rid()]
	_check(not floor_hit.is_empty() and space.intersect_shape(q, 1).is_empty(), "solid floor and clear boss capsule")
	_check(not _map.director.landing_near(at).is_finite(), "clear of ladder and zip line exits")
	var chest := at + Vector3.UP * ((z._collision.shape as CapsuleShape3D).height * 0.7)
	var occluded := not space.intersect_ray(PhysicsRayQueryParameters3D.create(p.camera.global_position, chest, SOLIDS)).is_empty()
	_check(not p.camera.is_position_in_frustum(chest) or occluded, "arrival outside direct view")
	var path := NavigationServer3D.map_get_path(_map.get_world_3d().navigation_map, at, p.global_position, true, _map.director.nav_mask)
	var length := 0.0
	for i: int in range(1, path.size()):
		length += path[i - 1].distance_to(path[i])
	_check(path.size() > 1 and path[0].distance_to(at) < 0.5 and path[-1].distance_to(p.global_position) < 1.5
		and length <= hi * 1.65 and not _map.director._crosses_closed_door(path) and not _map.director._crosses_window(path),
		"short connected navigation route to the player (%.2f m)" % length)
