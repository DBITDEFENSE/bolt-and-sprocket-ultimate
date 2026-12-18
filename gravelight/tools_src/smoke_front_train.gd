extends Node
## --headless --fixed-fps 60 --audio-driver Dummy res://gravelight/tools_src/smoke_front_train.tscn
const Train := preload("res://gravelight/world/front_train.gd")
var map: MapRoot
var train: Train
var p: Player
var fails := 0
var with_bot := not "--solo" in OS.get_cmdline_user_args()


func _ready() -> void:
	ProfileSave.path = "user://_qa_front_train_profile.json"
	ProfileSave.profile = ProfileSave.new_profile()
	GLSettings.path = "user://_qa_front_train_settings.cfg"
	GLSettings.values["bot_local_ai"] = false
	GLSettings.values["homage_bosses"] = false
	Campaign.reset()
	GameState.bot_count = 1 if with_bot else 0
	GameState.bot_ai_mode = "off"
	_run.call_deferred()


func _check(ok: bool, label: String) -> void:
	if not ok:
		fails += 1
	print("[train] ", "PASS " if ok else "FAIL ", label)


func _wait(seconds: float) -> void:
	for i in ceili(seconds * Engine.physics_ticks_per_second):
		await get_tree().physics_frame


func _run() -> void:
	map = (load("res://gravelight/maps/map00_crossroads/map00.tscn") as PackedScene).instantiate()
	map.one_front = true
	map.auto_rounds = false
	map.intro_text = ""
	get_tree().root.add_child(map)
	get_tree().current_scene = map
	GameState.god_mode = true
	GameState.open_zone(&"GALLERIES")
	await _wait(1.3)
	map.get_node("Gameplay/InnOpening").cancel()
	p = map.player
	train = map.get_node("FrontTrain")
	_check(train != null and train.platforms.size() == 2, "joined map contains both terminals")
	if fails:
		get_tree().quit(1)
		return
	Economy.grant_raw(p.player_id, 5000)
	var cost := int(train.link.cost)
	var balance := Economy.get_scrip(p.player_id)
	var east := train.terminals[0]
	var west := train.terminals[1]
	p.global_position = train.platforms[0] + Vector3.UP * 0.06
	p.velocity = Vector3.ZERO
	p.rotation.y = -PI * 0.5
	p.set_look_pitch(-0.15)
	await _wait(0.15)
	p.use_interactable(east)
	_check(train.state == &"idle" and Economy.get_scrip(p.player_id) == balance, "closed railway cannot charge")
	GameState.power_on = true
	_check(not east.can_interact(p), "Salt Chapel access also required")
	GameState.open_zone(&"F_CHAPEL")
	await _wait(0.25)
	_check(p._probe_interactable() == east, "east ticket lever in reach at %s" % p.global_position)
	p.use_interactable(west)
	_check(train.state == &"idle", "no remote calls from another station")
	var b: BotBrain
	var prior_rescues := BoundsGuard.rescues_total
	if with_bot:
		b = map.squad.brains[0]
		b.player.global_position = train.platforms[0] + Vector3(-2, 0.1, 1)
		b.player.velocity = Vector3.ZERO
	p.use_interactable(east)
	p.use_interactable(east)
	_check(train.state == &"boarding" and Economy.get_scrip(p.player_id) == balance - cost, "one charge per departure")
	await _wait(float(train.cfg.boarding_s) + 0.3)
	_check(train.state == &"ride" and p.carry == train and p.carry_fire, "board with gun available")
	if with_bot:
		_check(b.player.carry == train, "escort boards alongside leader")
	if "--film" in OS.get_cmdline_user_args():
		await _capture_boarding()
		return
	var alive := map.director.active_zombies().size()
	await _wait(float(train.link.duration) * 0.30)
	_check(train.raid.landed > 0 and p.global_position.distance_to(train.platforms[0]) > 25.0, "moving train and real boarding attack")
	var sync: Dictionary = GameState.flags[Train.FLAG]
	_check(sync.s == &"ride" and sync.p.has(p.player_id), "occupied train in late-join state")
	await _wait(float(train.link.duration) * 0.7)
	_check(train.raid.wave == 2 and train.raid.landed >= 2, "two boarding attacks")
	_check(train.raid.slots.is_empty() and map.director.active_zombies().size() <= alive, "no stranded train attackers")
	_check(p.carry == null and p.global_position.distance_to(train.platforms[1]) < 4.0, "arrive on foot at %s" % p.global_position)
	if with_bot:
		_check(b.player.carry == null and b.player.global_position.distance_to(p.global_position) < 6 and b.loco.teleports == 0, "escort leaves car without a teleport")
		var exits: Dictionary = GameState.flags[Train.FLAG].x
		_check(exits[p.player_id].distance_to(exits[b.player.player_id]) > 0.9, "host reserves distinct landings for both riders")
		_check(b.player.global_position.distance_to(exits[b.player.player_id]) < 2.0, "escort arrives at assigned exit %s" % exits[b.player.player_id])
		# Reproduce the first side quest after disembarking. The old snapped
		# goals were disconnected, so the bot could not even find the first door.
		var mine := map.valley.get_node("Gameplay")
		for target: String in ["Cylinder1", "Cylinder3"]:
			var item := mine.get_node(target) as QuestPickup
			var goal := b.snap(item.global_position)
			var door := b.ee._door_on_way(item.global_position)
			var expected := "Door_Stairs" if target == "Cylinder1" else "Door_Generator"
			_check(goal.distance_to(item.global_position) < 1.8 and door == mine.get_node(expected), "%s walks via %s from Chapel" % [target, expected])
	_check(train.state == &"cooldown" and not west.can_interact(p), "return fare locked during cooldown")
	p.rotation.y = PI * 0.5
	p.set_look_pitch(-0.15)
	await _wait(0.15)
	_check(p._probe_interactable() == west, "Chapel ticket lever in reach")
	await _wait(float(train.link.cooldown))
	var before := Economy.get_scrip(p.player_id)
	p.use_interactable(west)
	_check(train.state == &"boarding" and Economy.get_scrip(p.player_id) == before - cost, "return trip accepted")
	await _wait(float(train.cfg.boarding_s) + float(train.link.duration) + 0.4)
	_check(train.dock == 0 and p.carry == null and p.global_position.distance_to(train.platforms[0]) < 4.0, "safe return to the East Galleries")
	_check(BoundsGuard.rescues_total == prior_rescues, "no off-nav rescues on either leg")
	print("[train] RESULT ", "PASS" if fails == 0 else "FAIL")
	get_tree().quit(fails)


## Opt-in capture on the real, occupied service. The normal acceptance test
## continues to exercise both journeys, two ambushes and safe disembarkation.
func _capture_boarding() -> void:
	var folder := "res://.smoke_logs/film/rail"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(folder))
	var camera := Camera3D.new()
	camera.cull_mask &= ~WeaponHolder.VM_LAYER
	map.add_child(camera)
	for layer: Node in get_tree().root.find_children("*", "CanvasLayer", true, false):
		layer.hide()
		# Some overlays re-enable themselves in _process during a flight.
		layer.offset = Vector2(9000, 0)
	var car: Node3D = train.art.cars[0]
	await _wait(float(train.link.duration) * float(train.cfg.attack_windows[0]) - 1.0)
	var frame := 0
	for i in 300:
		await get_tree().physics_frame
		var u := smoothstep(0.0, 1.0, i / 299.0)
		camera.global_position = car.to_global(Vector3(lerpf(5.4, 1.55, u), lerpf(2.35, 1.66, u), 2.13))
		camera.look_at(car.to_global(Vector3(0.38, 1.49, 0.1)))
		camera.current = true
		if i % 5 in [0, 2]:
			await RenderingServer.frame_post_draw
			var result := get_viewport().get_texture().get_image().save_jpg(folder + "/%04d.jpg" % frame, 0.95)
			if result != OK:
				break
			frame += 1
	_check(frame == 120 and train.raid.landed > 0, "recorded occupied train and attack")
	print("[train] CAPTURE ", frame)
	get_tree().quit(fails)
