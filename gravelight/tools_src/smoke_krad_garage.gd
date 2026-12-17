extends Node
## godot --headless --audio-driver Dummy --fixed-fps 60 --path . res://gravelight/tools_src/smoke_krad_garage.tscn
## For screenshots omit --headless and append -- --capture.

const TRACKS := ["ram", "engine", "armor", "brakes"]
const SOLIDS := Zombie.LAYER_WORLD | Zombie.LAYER_DOOR | Barricade.LAYER_BARRICADE
var _garage: Interactable
var _bike: Motorcycle
var _p: Player
var _failed := 0
var _capture := "--capture" in OS.get_cmdline_user_args() and DisplayServer.get_name() != "headless"


func _ready() -> void:
	ProfileSave.path = "user://_qa_krad_garage_profile.json"
	ProfileSave.profile = ProfileSave.new_profile()
	GLSettings.path = "user://_qa_krad_garage_settings.cfg"
	GLSettings.values["bot_local_ai"] = false
	GLSettings.values["subtitles"] = false
	Campaign.reset()
	GameState.bot_count = 0
	_run.call_deferred()


func _check(ok: bool, label: String) -> void:
	if not ok:
		_failed += 1
	print("[garage] %s %s" % ["PASS" if ok else "FAIL", label])


func _frames(count: int) -> void:
	for i: int in count:
		await get_tree().physics_frame


func _shot(label: String) -> void:
	if not _capture:
		return
	await _frames(12)
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://.smoke_logs"))
	var path := "res://.smoke_logs/garage_%s.png" % label
	_check(get_tree().root.get_texture().get_image().save_png(path) == OK, "saved " + path)


func _krad_shot(label: String) -> void:
	if not _capture:
		return
	var cam := Camera3D.new()
	add_child(cam)
	cam.fov = 42.0
	cam.look_at_from_position(_bike.to_global(Vector3(2.51,1.13,-1.58)), _bike.to_global(Vector3(0,0.55,0)))
	cam.current = true
	var map := get_tree().current_scene as MapRoot
	map.hud.hide()
	_p.weapons.hide()
	await _shot(label)
	_p.weapons.show()
	map.hud.show()
	_p.camera.current = true
	cam.queue_free()


func _vertices() -> int:
	var count := 0
	for part in _bike.fittings.parts:
		for i in part.mesh.get_surface_count():
			count += part.mesh.surface_get_array_len(i)
	return count


func _row(id: String) -> Dictionary:
	for row: Dictionary in _garage.call("rows", _p):
		if str(row.id) == id:
			return row
	return {}


func _approach(map: MapRoot) -> bool:
	# Trace a full-height NPC capsule along a real navigation path to the counter.
	var space := map.get_world_3d().direct_space_state
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.3
	capsule.height = 1.75
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = capsule
	q.collision_mask = SOLIDS
	var nav := map.get_world_3d().navigation_map
	for offset: Vector3 in [Vector3(0, 0, 5.3), Vector3(-3, 0, 2.5), Vector3(3, 0, 2.5)]:
		var start := _garage.to_global(offset)
		var path := NavigationServer3D.map_get_path(nav, start, _p.global_position, true, map.director.nav_mask)
		if path.size() < 2 or path[0].distance_to(start) > 0.75 or path[-1].distance_to(_p.global_position) > 0.65:
			continue
		var clear := true
		for i: int in range(1, path.size()):
			q.transform = Transform3D(Basis.IDENTITY, path[i - 1] + Vector3.UP * 0.96)
			q.motion = Vector3.ZERO
			if not space.intersect_shape(q, 1).is_empty():
				clear = false
				break
			q.motion = path[i] - path[i - 1]
			if space.cast_motion(q)[0] < 1.0:
				clear = false
				break
		if clear:
			return true
	return false


func _host_buy(id: String, expected: int) -> void:
	var session := NetMatch.new()
	session.map = get_tree().current_scene as MapRoot
	session.players[_p.player_id] = _p
	session.on_quest_request(_p.player_id, &"call", ["Motorcycles/Garage", "net_by_upgrade", [id, expected]])
	session.free()


func _deny(id: String, expected: int, why: String) -> void:
	var cash := Economy.get_scrip(_p.player_id)
	var level := int(_row(id).get("level", -1))
	_host_buy(id, expected)
	_check(Economy.get_scrip(_p.player_id) == cash and int(_row(id).get("level", -1)) == level,
		"denied without charging: " + why)


func _shop() -> void:
	var pid := _p.player_id
	var base_hp := _bike.max_health
	var base_speed := float(_bike._r["top_speed"])
	var base_brake := float(_bike._r["brake"])
	var base_accel := float(_bike._r["accel"])
	var trample := MotorcycleRules.block("trample")
	var test_speed := float(trample.kill_speed) - 1.0
	var base_hit := MotorcycleRules.trample(test_speed, 0.0, trample, _bike._r)
	var start := _p.global_position
	Economy.grant_raw(pid, -Economy.get_scrip(pid))
	_deny("ram", 0, "insufficient funds")
	Economy.grant_raw(pid, 24000)
	_p.global_position = start + Vector3.RIGHT * 18.0
	_deny("ram", 0, "out of range")
	_p.global_position = start
	_p.reset_physics_interpolation()
	await _krad_shot("stock")
	_check(_vertices() == 0, "stock bike has no fitted parts")
	_garage.interact(_p)
	await _frames(3)
	var ui := _garage.get("ui") as Node
	_check(is_instance_valid(ui) and ui.is_inside_tree(), "interact opens the upgrade menu")
	if not is_instance_valid(ui):
		return
	var controls: Dictionary = ui.get("_controls")
	_check(controls.size() == TRACKS.size() and controls.has_all(TRACKS), "all four upgrade tracks are displayed")
	await _shot("menu")
	for id: String in TRACKS:
		var previous_price := 0
		for level: int in 3:
			var row := _row(id)
			var price := int(row.get("cost", 0))
			var valid := int(row.get("level", -1)) == level and price > previous_price and not str(row.get("effect", "")).strip_edges().is_empty()
			_check(valid, "%s level %d offers %s for %d" % [id, level, row.get("effect", ""), price])
			if not valid:
				break
			var before := _vertices()
			var cells: Dictionary = controls[id]
			_check(cells.price.text.contains(str(price)) and cells.level.text.contains(str(level))
				and cells.effect.text.contains(str(row.effect)), id + " shows the quoted cost, current level and effect")
			var cash := Economy.get_scrip(pid)
			if id == "ram" and level == 1:
				_host_buy(id, level)
				await _frames(10)
			else:
				ui.call("buy", id)
				await _frames(2)
			_check(int(_row(id).get("level", -1)) == level + 1 and cash - Economy.get_scrip(pid) == price,
				"%s upgrade %d debited exactly once" % [id, level + 1])
			_check(_vertices() > before and _bike.fittings.installed[id] == level + 1,
				"%s level %d adds visible fittings" % [id,level + 1])
			previous_price = price
			if level == 0:
				_deny(id, 0, "stale level for " + id)
		_deny(id, 3, "level cap for " + id)
		_check(controls[id].price.text.contains("MAX"), id + " is marked as fully upgraded")
	_check(_bike.max_health > base_hp and float(_bike._r["top_speed"]) > base_speed,
		"purchases raise the live Krad's health limit and top speed")
	_check(float(_bike._r["brake"]) > base_brake and float(_bike._r["accel"]) > base_accel,
		"the live Krad accelerates and brakes harder")
	var upgraded_hit := MotorcycleRules.trample(test_speed, 0.0, trample, _bike._r)
	_check(upgraded_hit.damage > base_hit.damage and upgraded_hit.lethal and not base_hit.lethal,
		"the upgraded ram deals more damage and kills at a lower speed")
	await _shot("complete")
	var parts := _bike.fittings.parts.duplicate()
	_garage.call("_apply_upgrades")
	_check(parts == _bike.fittings.parts and parts.size() == 4, "repeated snapshots keep just four assemblies")
	_check(parts[0].get_parent() == _bike.front_wheel and parts[1].get_parent() == _bike.rear_wheel and
		parts[2].get_parent() == _bike.vis and parts[3].get_parent() == _bike.steer_node, "moving hardware follows rotors and fork")
	ui.call("close")
	await _frames(3)
	_check(not GameState.input_blocked, "closing the shop restores control")
	_bike._park_at(_bike.home_pos, _bike.home_yaw)
	await _frames(3)
	for id: String in TRACKS:
		_check(int(_row(id).get("level", -1)) == 3, id + " stays at maximum after parking")
	_check(_bike.max_health > base_hp and float(_bike._r["top_speed"]) > base_speed, "parking preserves live upgrades")
	await _krad_shot("fitted")
	_bike.net_health(0.0)
	var session := NetMatch.new()
	session.map = get_tree().current_scene as MapRoot
	session.local_player = _p
	var snapshot := _bike.ride_snapshot()
	_bike.max_health = base_hp
	_bike.health = base_hp
	session.on_resync({"krad": snapshot})
	_garage.call("_apply_upgrades")
	_check(_bike.health == 0.0 and _bike.max_health == snapshot.cap,
		"rejoin restores disabled armored bike before the upgrade flags refresh")
	var prompt := _bike.prompt_for(_p).to_lower()
	_check(prompt.contains("repair") and prompt.contains("garage") and not _bike.can_use(_p),
		"disabled Krad directs riders to the garage and blocks roadside use")
	_check(not _garage.net_local() and _garage.can_interact(_p) and _garage.get_prompt(_p).to_lower().contains("repair")
		and is_equal_approx(_garage.hold_time(_p), float(MotorcycleRules.block("crash").repair_s)),
		"disabled garage offers the timed host repair")
	var balance := Economy.get_scrip(pid)
	var roadside := _bike.home_pos + Vector3.RIGHT * 8.0
	_bike._park_at(roadside, _bike.home_yaw + 1.0)
	_bike.velocity = Vector3.RIGHT * 2.0 # Residual motion from the crash.
	_p.use_interactable(_garage)
	_check(_bike.health == snapshot.cap and _bike.max_health == snapshot.cap and _bike.max_health > base_hp,
		"counter repairs to the armored maximum")
	_check(_bike.global_position.is_equal_approx(_bike.home_pos) and is_zero_approx(angle_difference(_bike.rotation.y, _bike.home_yaw))
		and _bike.mode == Motorcycle.Mode.PARKED and _bike.rider == null and is_zero_approx(_bike.speed) and _bike.velocity.is_zero_approx(),
		"tow returns the empty, stationary Krad to its stand")
	_check(_garage.net_local() and _bike.can_use(_p) and not is_instance_valid(_garage.get("ui")),
		"repair restores riding and local shop access without opening the menu")

	# A second rider's request can arrive after the first tow completes.
	var peer := Player.new()
	peer.player_id = 2
	peer.is_local = false
	session.map.add_child(peer)
	peer.global_position = start + Vector3.RIGHT * 0.9
	session.players[peer.player_id] = peer
	Economy.grant_raw(peer.player_id, 2000)
	var peer_cash := Economy.get_scrip(peer.player_id)
	# A remote carry update can lag behind the host's seat assignment.
	var horse := session.map.get_node_or_null("Horses/YardHorse") as Horse
	_check(horse != null and peer.carry == null and _garage.can_interact(peer)
		and _bike.can_use(peer) and horse.can_use(peer), "remote buyer on foot can access the counter and either mount")
	if horse != null:
		var old_horse_rider := horse.rider
		var old_bike_rider := _bike.rider
		horse.rider = peer
		_check(not _garage.can_interact(peer) and not _bike.can_use(peer),
			"host horse seat blocks garage and Krad before remote carry updates")
		horse.rider = old_horse_rider
		_bike.rider = peer
		_check(not _garage.can_interact(peer) and not horse.can_use(peer),
			"host Krad seat blocks garage and horse before remote carry updates")
		_bike.rider = old_bike_rider
	var tows := _bike.parked_back
	session.on_interact(peer.player_id, "Motorcycles/Garage", peer.weapons.to_net())
	_check(_bike.parked_back == tows and not is_instance_valid(_garage.get("ui")),
		"stale remote repair neither tows twice nor opens the host menu")
	_bike._park_at(roadside, _bike.home_yaw)
	_bike.net_health(0.0)
	session.on_interact(peer.player_id, "Motorcycles/Garage", peer.weapons.to_net())
	_check(_bike.global_position.is_equal_approx(_bike.home_pos) and _bike.health == snapshot.cap,
		"remote counter request reaches host and repairs the next breakdown")
	_check(Economy.get_scrip(peer.player_id) == peer_cash and Economy.get_scrip(pid) == balance,
		"local and remote tows leave both wallets unchanged")
	for id: String in TRACKS:
		_check(int(_row(id).get("level", -1)) == 3 and _bike.fittings.installed[id] == 3, id + " stays fitted after repairs")
	peer.queue_free()
	session.free()


func _run() -> void:
	var tree := get_tree()
	var map := (load("res://gravelight/maps/map00_crossroads/map00.tscn") as PackedScene).instantiate() as MapRoot
	map.auto_rounds = false
	map.intro_text = ""
	tree.root.add_child(map)
	tree.current_scene = map
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	GameState.open_zone(&"GROUNDS")
	GameState.god_mode = true
	await _frames(60)
	_p = map.player
	_garage = map.get_node_or_null("Motorcycles/Garage") as Interactable
	_bike = map.get_node_or_null("Motorcycles/Krad") as Motorcycle
	_check(_garage != null and _bike != null and _p != null, "Crossroads has garage, bike and player")
	if _garage == null or _bike == null or _p == null:
		tree.quit(1)
		return
	GameState.input_blocked = false
	_p.set_smooth_view(false)
	_p.set_process_unhandled_input(false)
	_p.global_position = _garage.to_global(Vector3(0, 0.08, 1.9))
	_p.velocity = Vector3.ZERO
	_p.rotation.y = _garage.global_rotation.y
	_p.reset_physics_interpolation()
	await _frames(22)
	var feet := _p.global_position
	await _frames(8)
	_check(_p.is_on_floor() and _p.global_position.distance_to(feet) < 0.03 and
		feet.distance_to(_garage.to_global(Vector3(0, 0, 1.9))) < 0.25, "stable ground in front of the counter at %s" % feet)
	var world := map.get_world_3d()
	var closest := NavigationServer3D.map_get_closest_point(world.navigation_map, _garage.global_position)
	_check(closest.distance_to(_garage.global_position) > 0.85, "navigation clears the counter")
	var shot := PhysicsRayQueryParameters3D.create(feet + Vector3.UP * 1.55, _garage.to_global(Vector3(0, 1.55, -1.1)), SOLIDS)
	var hit := world.direct_space_state.intersect_ray(shot)
	_check(hit.get("collider") == _garage.get_node("Counter"), "the solid tool wall blocks fire")
	_check(_approach(map), "NPC route to the front is navigable and collision free")
	_p.set_physics_process(false)
	if _capture:
		map.hud.hide()
		_p.weapons.hide()
		_p.global_position = _garage.to_global(Vector3(1.5, 0.0, 5.3))
		_p.camera.look_at(_garage.to_global(Vector3(0, 1.55, 0)))
		await _shot("front")
		_p.global_position = feet
		_p.weapons.show()
		map.hud.show()
	_p.camera.look_at(_garage.to_global(Vector3(0, 1.05, 0)))
	_p._update_interaction(0.0)
	_check(_p.interact_target == _garage and _garage.can_interact(_p) and not _p.prompt_text.is_empty(),
		"interaction ray finds garage at 1.9 m: " + _p.prompt_text)
	await _shop()
	print("[garage] RESULT %s (%d failed)" % ["PASS" if _failed == 0 else "FAIL", _failed])
	tree.quit(0 if _failed == 0 else 1)
