extends Node
## Run on the real Crossroads scene. Gates, purchases, squad travel, local
## hatch masking, panel collision and the director's actual navigation mask.
const MAP := "res://gravelight/maps/map00_crossroads/map00.tscn"
const Passage := preload("res://gravelight/world/deep_passage.gd")
const ROUTES := {"grounds":"Door_Gate", "airfield":"Door_Airfield", "rocket":"Door_Rocket", "dynamo":"Door_Dynamo"}
var map: MapRoot
var deep: Node
var p: Player
var failures := 0


func _ready() -> void:
	ProfileSave.path = "user://_qa_rail_exits.json"
	ProfileSave.profile = ProfileSave.new_profile()
	Campaign.reset()
	GameState.bot_count = 1
	_run.call_deferred()


func _check(ok: bool, description: String) -> void:
	if not ok:
		failures += 1
	print("[rail-exits] ", "PASS " if ok else "FAIL ", description)


func _wait(frames: int) -> void:
	for i in frames:
		await get_tree().physics_frame


func _run() -> void:
	map = (load(MAP) as PackedScene).instantiate()
	map.intro_text = ""
	map.auto_rounds = false
	get_tree().root.add_child(map)
	get_tree().current_scene = map
	GameState.god_mode = true
	p = map.player
	deep = map.get_node("TheDeep")
	await _wait(24)
	if not deep.line:
		_check(deep.climbs.size() == 5 and deep.gallery == null, "rail off retains the original five links")
	else:
		Economy.grant_raw(p.player_id,12000)
		_check(map.players.size() == 2, "squad of two")
		for key: String in ROUTES:
			await _shaft(key)
		# The all-open route audit applies flags directly. Reproduce this
		# once more without buying or interacting with anything.
		for key: String in ROUTES:
			GameState.set_flag(StringName("deep_" + key), false)
		await _wait(16)
		_check(_panel_solid() and not deep.gallery.bridge.enabled, "closed infill seals the hidden passage")
		for key: String in ROUTES:
			GameState.set_flag(StringName("deep_" + key))
		await _wait(16)
		for key: String in ROUTES:
			_check(_nav(key), key + " direct climb after replicated unlock")
	print("RESULT smoke_rail_exits ", "PASS" if failures == 0 else "FAIL %d" % failures)
	get_tree().quit(0 if failures == 0 else 1)


func _shaft(key: String) -> void:
	var door: BuyDoor = map.get_node("Gameplay/" + ROUTES[key])
	var down: Passage = deep.paths[key + "_down"]
	var up: Passage = deep.paths[key + "_up"]
	var price := Economy.get_scrip(p.player_id)
	_check(key in deep.surface_routes() and not down.can_interact(p) and not up.can_interact(p),
		key + " locked at both ends")
	door.open(1)
	_check(not up.can_interact(p) and not deep.climbs[key].enabled, key + " closed from below until unbolted")
	if key == "dynamo":
		_check(_panel_solid() and not down.can_interact(p), "boards block passage before discovery")
		p.use_interactable(deep.gallery)
		_check(not deep.available(key), "remote use of secret rejected")
		_place(Vector3(36.55,-4.4,41.35))
		_check(_aim(deep.gallery), "the loose boards are usable from the room")
		p.use_interactable(deep.gallery)
		await _wait(5)
		_check(deep.available(key) and not _panel_solid() and not deep.gallery.panel.visible, "secret clears visual and solid")
		var path := NavigationServer3D.map_get_path(map.get_world_3d().navigation_map,
			Vector3(36.55,-4.4,41.35), up.to_pos,true,1)
		_check(not path.is_empty() and path[-1].distance_to(up.to_pos)<0.6, "bot walking path through the unboarded opening")
	_place(up.to_pos)
	_check(_aim(down) and down.can_interact(p), key + " usable by aiming at the hatch from its pad")
	await _ride(key,down)
	var paid := Economy.get_scrip(p.player_id)
	_check(price-paid == down.price and deep.available(key), key + " single unlock cost")
	_check(_nav(key), key + " horde can follow")
	door.boss_lock()
	await _wait(15)
	_check(not up.can_interact(p) and not deep.climbs[key].enabled, key + " boss lock blocks squad and horde")
	door.boss_unlock()
	await _wait(15)
	_place(up.global_position + Vector3.FORWARD * 0.92)
	await _ride(key,up)
	_check(paid == Economy.get_scrip(p.player_id), key + " direct return without a second charge")


func _place(at: Vector3) -> void:
	for user: Player in map.players.values():
		user.global_position = at + Vector3.RIGHT * (0.43 if user.is_bot else -0.15)
		user.velocity = Vector3.ZERO
		user.reset_physics_interpolation()


func _aim(target: Interactable) -> bool:
	var saved := p.camera.transform
	p.camera.look_at(target.to_global(target.interact_offset))
	var hit := p._probe_interactable()
	p.camera.transform = saved
	return hit == target


func _ride(key: String, passage: LadderClimb) -> void:
	p.use_interactable(passage)
	var seen_open := false
	var masked := false
	var bot: Player = map.players[2]
	var bot_started := false
	_check(p.carry == passage, str(passage.name) + " boarded")
	for frame in 540:
		await get_tree().physics_frame
		if bot.carry == passage:
			bot_started = true
		if p.carry == passage and not deep.gen.hatches[key].visible:
			seen_open = true
			masked = masked or deep.gallery.dust.visible
		if frame > 20 and p.carry == null and bot.carry == null and bot_started:
			break
	await _wait(6)
	_check(seen_open and deep.gen.hatches[key].visible and not deep.gallery.dust.visible
		and (masked == (key != "dynamo")), str(passage.name) + " local cover restored")
	_check(p.carry == null and bot_started and bot.carry == null and absf(p.global_position.y-passage.to_pos.y)<0.45
		and absf(bot.global_position.y-passage.to_pos.y)<0.45, str(passage.name) + " both players land")


func _nav(key: String) -> bool:
	var link: NavigationLink3D = deep.climbs[key]
	if not link.enabled:
		return false
	var route := NavigationServer3D.map_get_path(map.get_world_3d().navigation_map,
		link.start_position + Vector3.FORWARD * 0.5, link.end_position, true, map.director.nav_mask)
	for i in range(1,route.size()):
		if route[i-1].distance_to(link.start_position)<0.7 and route[i].distance_to(link.end_position)<0.7:
			return true
	return false


func _panel_solid() -> bool:
	var q := PhysicsRayQueryParameters3D.create(Vector3(36.55,-3,42), Vector3(36.55,-3,44), 1)
	var hit := map.get_world_3d().direct_space_state.intersect_ray(q)
	return hit.get("collider") == deep.gallery.panel
