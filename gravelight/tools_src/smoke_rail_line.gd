extends Node
## --headless --audio-driver Dummy --fixed-fps 60 --path . res://gravelight/tools_src/smoke_rail_line.tscn
## Append -- --no-rail or -- --no-rides to check either optional layout.
## Probe the real mine, then let four groups chase a stationary player.
## Clear each attacker after its first strike so the rear ranks must reach the bridge too.

const DECK := Vector3(10, -10, 61)
const CROSSINGS := [-65.0, -34.0, 10.0, 67.0, 96.0]
const LANES := [50.0, 72.0]
const HORDE := 24
const SEED := 3302
const Line := preload("res://gravelight/world/crossroads_line.gd")
var map: MapRoot
var director: ZombieDirector
var player: Player
var nav: RID
var space: PhysicsDirectSpaceState3D
var bodies: Array[Zombie] = []
var failures := 0
var damage := 0.0
var hits := 0


func _ready() -> void:
	ProfileSave.path = "user://_qa_rail_line_profile.json"
	ProfileSave.profile = ProfileSave.new_profile()
	GLSettings.path = "user://_qa_rail_line.cfg"
	GLSettings.values["egg_mode"] = "off"
	GLSettings.values["homage_bosses"] = false
	GLSettings.values["bot_local_ai"] = false
	_run.call_deferred()


func _check(ok: bool, label: String) -> void:
	print("[rail] ", "PASS " if ok else "FAIL ", label)
	if not ok:
		failures += 1


func _run() -> void:
	Campaign.reset()
	GameState.bot_count = 0
	seed(SEED)
	var no_rail := "--no-rail" in OS.get_cmdline_user_args()
	var no_rides := "--no-rides" in OS.get_cmdline_user_args()
	if no_rail:
		Line.test_override = {"enabled":false}
	elif no_rides:
		Line.test_override = {"enabled":true,"cart":false,"lift":false}
	map = (load("res://gravelight/maps/map00_crossroads/map00.tscn") as PackedScene).instantiate() as MapRoot
	map.auto_rounds = false
	map.intro_text = ""
	get_tree().root.add_child(map)
	get_tree().current_scene = map
	GameState.god_mode = false
	GameState.open_zone(&"GALLERIES")
	director = map.director
	player = map.player
	nav = map.get_world_3d().navigation_map
	space = map.get_world_3d().direct_space_state
	for i in 30:
		await get_tree().physics_frame
	map.get_node("Gameplay/InnOpening").cancel()
	RoundManager.stop()
	if no_rail or no_rides:
		await _switches(no_rail)
		Line.test_override = {}
		_finish()
		return
	_geometry()
	var line := map.get_node("TheDeep/TwinGalleries")
	_check(line.acoustic_zone(DECK) == &"TWIN_GALLERIES" and line.acoustic_zone(Vector3(10,-13.85,60)) == &"TWIN_GALLERIES" and line.acoustic_zone(Vector3(10,0,60)) == &"", "acoustic boundary on both decks and surface")
	_check(line.shafts.size()==2 and line.fixtures.size()>12 and line.levels.size()==line.fixtures.size(), "lamp banks and shaft lights")
	for fx: String in line.cfg.audio.samples:
		_check(ZoneAmbience.resolvable(fx), "resolved ambience " + fx)
	if _column(DECK):
		player.global_position = DECK + Vector3.UP * 0.06
		player.velocity = Vector3.ZERO
		player.reset_physics_interpolation()
		for i in 15:
			await get_tree().physics_frame
		_check(player.is_on_floor() and player.global_position.distance_to(DECK) < 0.2, "player stands on central bridge")
		if _form():
			await _pursuit()
	else:
		_check(false, "missing or blocked bridge deck")
	_finish()


func _finish() -> void:
	print("[rail] RESULT ", "PASS" if failures == 0 else "FAIL", " failures=", failures)
	get_tree().quit(failures)


func _switches(disabled: bool) -> void:
	var deep := map.get_node("TheDeep")
	var line := deep.get_node_or_null("TwinGalleries") as Line
	_check((line == null) == disabled, "rail extension enabled = %s" % (not disabled))
	_check(get_tree().get_nodes_in_group(&"rail_carts").is_empty(), "no ride controllers")
	for key in ["arch","well","ossuary","lift","winze"]:
		_check(deep._routes.has(key), "original passage " + key)
	_passage("original Well Drift to Rope Well", Vector3(10,-10,26), Vector3(10,-10,40))
	if disabled:
		_check(deep.gallery == null and get_tree().get_first_node_in_group(&"gallery_surfaces") == null,
			"no new hatches or floor overrides")
		_check(not _path(Vector3(10,-10,44),Vector3(10,-10,50)), "no path through the old south wall")
		for x: float in [8.8,10.25,11.2]:
			var at := Vector3(x,-10,44)
			var start := at+Vector3.UP*1.25
			var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(start,start+Vector3.BACK*3,Zombie.LAYER_WORLD))
			_check(not hit.is_empty() and absf(hit.position.z-46)<0.35 and not _clear(at,at+Vector3.BACK*3),
				"Rope Well wall blocks shots and player capsule at x=%.2f" % x)
	else:
		if line == null:
			return
		_check(not line.has_node("Shuttle") and not line.has_node("Winder") and deep.gallery != null,
			"new mine stays open without cart or lift")
		_check(not _clear(Vector3(3.5,-10,52),Vector3(3.5,-10,55)), "upper landing guard stays closed")
		_check(_clear(Vector3(-67,-10,72),Vector3(-63,-10,72)), "empty shuttle berth is walkable")
		_geometry()
	# Drive the local player through the seam or into the restored stone wall.
	player.global_position = Vector3(10.25,-9.95,44)
	player.rotation.y = 0.0
	player.velocity = Vector3.ZERO
	player.reset_physics_interpolation()
	for i in 9:
		await get_tree().physics_frame
	Input.action_press(&"move_back")
	for i in 2 * Engine.physics_ticks_per_second:
		await get_tree().physics_frame
		if player.global_position.z > 48.5:
			break
	Input.action_release(&"move_back")
	var z := player.global_position.z
	var reached := z > 45.0 and z < 45.8 if disabled else z > 48.0
	_check(reached and player.is_on_floor(), "Rope Well south walk stopped at %s" % player.global_position)


func _clear(start: Vector3, end: Vector3) -> bool:
	var cap := player._capsule
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = cap
	q.transform = Transform3D(Basis.IDENTITY, start + Vector3.UP * (cap.height * 0.5 + 0.14))
	q.collision_mask = Zombie.LAYER_WORLD | Zombie.LAYER_DOOR
	if not space.intersect_shape(q, 1).is_empty():
		return false
	if start == end:
		return true
	q.motion = end - start
	return space.cast_motion(q)[0] >= 1.0


func _column(at: Vector3) -> bool:
	var floor_hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(
		at + Vector3.UP * 0.65, at + Vector3.DOWN * 0.5, Zombie.LAYER_WORLD))
	var ceiling_hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(
		at + Vector3.UP * 1.96, at + Vector3.UP * 9.0, Zombie.LAYER_WORLD))
	if floor_hit.is_empty() or ceiling_hit.is_empty() or absf(floor_hit.position.y-at.y) >= 0.2 or floor_hit.normal.y <= 0.9 or not _clear(at,at):
		print("[column] ",at," floor ",floor_hit.get("position"), " normal ", floor_hit.get("normal")," body ",floor_hit.get("collider"), " shape ",floor_hit.get("shape")," roof ",ceiling_hit.get("position")," free ",_clear(at,at))
	return not floor_hit.is_empty() and absf(floor_hit.position.y - at.y) < 0.2 \
		and floor_hit.normal.y > 0.9 and not ceiling_hit.is_empty() and _clear(at, at)


func _path(a: Vector3, b: Vector3) -> bool:
	var path := NavigationServer3D.map_get_path(nav, a, b, true, director.nav_mask)
	if path.size() < 2 or path[0].distance_to(a) > 0.8 or path[-1].distance_to(b) > 0.8:
		return false
	var length := 0.0
	for i in range(1, path.size()):
		if absf(path[i].y - DECK.y) > 0.6:
			return false
		length += path[i - 1].distance_to(path[i])
	# Reject a missing cross-passage masked by a detour through the next station.
	return length <= a.distance_to(b) * 1.5 + 3.0


func _passage(label: String, a: Vector3, b: Vector3) -> void:
	var steps := ceili(a.distance_to(b))
	var side := a.direction_to(b).cross(Vector3.UP)
	var missing := PackedVector3Array()
	for i in steps + 1:
		var at := a.lerp(b, float(i) / steps)
		# The central strip can contain a support or shaft. Test the walking
		# surface, roof and actual player capsule together on each slice.
		if not (_column(at) or _column(at + side * 1.25) or _column(at - side * 1.25)):
			missing.append(at)
	if not missing.is_empty():
		print("[rail] blocked or incomplete shell at ", missing.slice(0, 5))
	_check(missing.is_empty(), "%s floor, ceiling and headroom (%d slices)" % [label, steps + 1])
	_check(_path(a, b) and _path(b, a), label + " local route in both directions")


func _geometry() -> void:
	_passage("north gallery", Vector3(-65, -10, 50), Vector3(96, -10, 50))
	# The ore cart occupies the track centre at the west stop. Stand on the platform.
	_passage("south gallery", Vector3(-65, -10, 70.5), Vector3(96, -10, 70.5))
	for x: float in CROSSINGS:
		_passage("crossing x=%d" % x, Vector3(x, -10, 50), Vector3(x, -10, 70.5))
	for x: float in [-3,23]:
		var top := Vector3(x,-10,52)
		var low := Vector3(10,-13.85,65)
		for pair: Array in [[top,low],[low,top]]:
			var route := NavigationServer3D.map_get_path(nav,pair[0],pair[1],true,director.nav_mask)
			_check(not route.is_empty() and route[-1].distance_to(pair[1]) < 0.6, "lower landing from %s" % pair[0])
	_passage("Rope Well to hub", Vector3(10, -10, 44), Vector3(10, -10, 50))
	for x: float in [8.15, 10.0, 11.85]:
		var start := Vector3(x, -10, 52)
		var end := Vector3(x, -10, 70)
		var supported := true
		for i in 37:
			if not _column(start + Vector3.BACK * i * 0.5):
				supported = false
				break
		_check(supported and _clear(start, end), "uninterrupted bridge deck at x=%.2f" % x)


func _form() -> bool:
	RoundManager.current_round = 24
	RoundManager.round_total = HORDE
	RoundManager.to_spawn = HORDE
	RoundManager.state = RoundManager.State.ROUND
	RoundManager.rng.seed = SEED
	director._rng.seed = SEED
	var connected := 0
	for x: float in [-10.0, 30.0]:
		for z: float in LANES:
			for row in 2:
				for lateral: float in [-1.2, 0, 1.2]:
					var start := Vector3(x + signf(x) * row * 3, -10, z + lateral)
					if _path(start, DECK) and _column(start):
						connected += 1
					else:
						print("[rail] invalid approach from ", start)
					var spec := RoundManager.take_spawn()
					spec["tier"] = &"run"
					spec["variant"] = "soldier" if row else "villager"
					var actor := director.activate_reserved(spec, start)
					if actor == null:
						_check(false, "empty pool at %s" % start)
						return false
					actor._enter(Zombie.State.CHASE)
					actor.target = player
					actor.look_at(Vector3(DECK.x, actor.global_position.y, DECK.z))
					actor.reset_physics_interpolation()
					bodies.append(actor)
	_check(connected == HORDE, "%d/%d approaches connected" % [connected, HORDE])
	_check(director.living_count() == HORDE and RoundManager.remaining() == HORDE, "24 live gangers, queue empty")
	return true


func _damaged(pid: int, amount: float) -> void:
	if pid == player.player_id and amount > 0.0:
		hits += 1
		damage += amount


func _pursuit() -> void:
	GLBus.player_damaged.connect(_damaged)
	var previous := PackedVector3Array()
	var start_distance := PackedFloat32Array()
	var progressed := {}
	var strikes := [0, 0, 0, 0]
	var done := {}
	for actor in bodies:
		previous.append(actor.global_position)
		start_distance.append(actor.global_position.distance_to(DECK))
	var step := 0.0
	var vertical := 0.0
	var recoveries := director.stranded_relocations
	var ticks := 0
	for frame in 24 * Engine.physics_ticks_per_second:
		await get_tree().physics_frame
		ticks += 1
		# Leave combat and grace windows active. Restore HP between impacts.
		player.hp = player.max_hp
		for i in bodies.size():
			if done.has(i):
				continue
			var actor := bodies[i]
			var at := actor.global_position
			step = maxf(step, previous[i].distance_to(at))
			vertical = maxf(vertical, absf(at.y - DECK.y))
			previous[i] = at
			if start_distance[i] - at.distance_to(DECK) > 6.0:
				progressed[i] = true
			if actor.state == Zombie.State.ATTACK and actor._attack_hit_done and at.distance_to(DECK) < 2.25:
				strikes[floori(i / 6.0)] += 1
				done[i] = true
				actor.kill_silently()
		if done.size() == HORDE:
			break
	for i in bodies.size():
		if not done.has(i):
			print("[rail] stalled index=", i, " at=", previous[i], " state=", bodies[i].state)
	_check(progressed.size() == HORDE, "%d runners closed by at least 6 m" % progressed.size())
	_check(done.size() == HORDE, "bridge strikes NW/SW/NE/SE %s in %.2f s" % [strikes, float(ticks) / Engine.physics_ticks_per_second])
	_check(step < 0.85 and vertical < 0.65 and director.stranded_relocations == recoveries,
		"no falls or rescue warps, peak step %.3f m, vertical deviation %.3f m" % [step, vertical])
	_check(damage > 0 and hits > 0 and not player.downed, "%d damaging hits, %.1f total HP" % [hits, damage])
	await get_tree().physics_frame
	_check(director.living_count() == 0 and RoundManager.remaining() == 0 and RoundManager.state == RoundManager.State.BREAK,
		"full bridge wave ends with zero remaining")
