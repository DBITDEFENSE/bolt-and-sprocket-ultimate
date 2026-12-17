extends Node
## --headless --audio-driver Dummy --fixed-fps 60 --path . res://gravelight/tools_src/smoke_bot_crossroads.tscn
## No switches: F6 from spawn. --team: human-led squad. --deep: start at the well.
## --team --deep: two trailing teammates catch a human on all three levels.
## --shops: check wall-buy path queries from the airfield and the mines.
const Bell := preload("res://gravelight/world/deep_bell.gd")
var map: MapRoot
var p: Player
var deep: Node
var jet: Ho229Airframe
var agent: PlayerBot
var shops := "--shops" in OS.get_cmdline_user_args()
var team := shops or "--team" in OS.get_cmdline_user_args()
var mine := "--deep" in OS.get_cmdline_user_args()
var fails := 0
var pickups := {}
var guardians := []
var _last := ""


func _ready() -> void:
	ProfileSave.path = "user://_qa_bot_crossroads_profile.json"
	ProfileSave.profile = ProfileSave.new_profile()
	GLSettings.path = "user://_qa_bot_crossroads_settings.cfg"
	GLSettings.values["bot_local_ai"] = false
	GLSettings.values["homage_bosses"] = false
	GLSettings.values["egg_mode"] = "off"
	Campaign.reset()
	GameState.bot_count = 2 if team else 0
	GameState.bot_ai_mode = "off"
	_run.call_deferred()


func _check(ok: bool, label: String) -> void:
	if not ok:
		fails += 1
	print("[bot-crossroads] %s %s" % ["PASS" if ok else "FAIL", label])


func _frames(n: int) -> void:
	for _i in n:
		await get_tree().physics_frame


func _on_pickup(id: StringName, pid: int) -> void:
	if id in Ho229Airframe.PARTS:
		pickups[id] = pid
		print("[bot-crossroads] picked up ", id, " by ", pid)


func _on_toll(key: StringName, value: Variant) -> void:
	if key == Bell.Guardian.ACTIVE and int(value) > 0:
		guardians.append(int(value))
		print("[bot-crossroads] toll ", value, " ", Bell.Guardian.objective())


func _run() -> void:
	map = (load("res://gravelight/maps/map00_crossroads/map00.tscn") as PackedScene).instantiate()
	map.intro_text = ""
	map.auto_rounds = false
	get_tree().root.add_child(map)
	get_tree().current_scene = map
	GameState.god_mode = true
	p = map.player
	deep = map.get_node("TheDeep")
	jet = map.get_node("Gameplay/Ho229")
	agent = PlayerBot.of(get_tree())
	await _frames(24)
	for pid: int in map.players:
		Economy.grant_raw(pid, 15000)
	if shops:
		_shops(map.squad.brains[0])
		print("[bot-crossroads] RESULT ", "PASS" if fails == 0 else "FAIL")
		get_tree().quit(fails)
		return
	GLBus.item_picked_up.connect(_on_pickup)
	GLBus.flag_changed.connect(_on_toll)
	if mine:
		map.get_node("Gameplay/Door_Stable").open()
		map.get_node("Gameplay/Door_Yard").open()
		p.global_position = Vector3(10,0.05,39.5)
		if not team:
			p.weapons.give_weapon(&"thompson")
	elif team:
		map.get_node("Gameplay/Door_Front").open()
		p.global_position = Vector3(-15.2,0.05,25.8)
		map.get_node("Gameplay/Ho229Part_ho_nose_gear").interact(p)
		await _frames(30)
		for b: BotBrain in _brains():
			_check(b.action != "crossroads", "no automatic squad expedition before human opens the gate")
		p.global_position = Vector3(-18.4,0.05,30)
		p.use_interactable(map.get_node("Gameplay/Door_Airfield"))
	else:
		# Begin after the ordinary survival purchases. All field and mine
		# doors are still closed and every part is still at its own stand.
		GameState.power_on = true
		p.weapons.give_weapon(&"thompson")
	if not team:
		_check(agent.set_on(true, "smoke"), "F6 enabled")
	if mine:
		deep.paths.well_down.interact(p)
		if team:
			await _followers()
	else:
		await _plane()
	if not team:
		await _underground()
	for b: BotBrain in _brains():
		_check(b.loco.teleports == 0, "%s no teleport" % b.player.name)
	print("[bot-crossroads] RESULT ", "PASS" if fails == 0 else "FAIL")
	get_tree().quit(fails)


func _brains() -> Array:
	return map.squad.brains if team else [agent.brain]


func _shops(b: BotBrain) -> void:
	var board := map.get_node("WallBuys/WallBuy_WellDrift") as WallBuy
	var deeper := map.get_node("WallBuys/WallBuy_RailGallery") as WallBuy
	BotProf.on = true
	BotProf.reset()
	# Reproduce a broad search from the hangars with a leader still at the
	# inn. The bot should never query a path across the field for a rifle.
	b.player.global_position = Vector3(-73, 0, 24)
	b.forget_reach()
	var offer := b.economy._wall_gun(p.global_position, 360.0, [], 4, 15000, 300, true)
	_check(offer.is_empty() and BotProf._n.get(&"nav.path", 0) == 0, "no distant wall-buy paths from hangar")
	b.player.global_position = Vector3(10, 0, 34)
	_check(b.shop_stand(board) == Vector3.INF and b.shop_stand(deeper) == Vector3.INF, "reject shops on other walking islands")
	b.economy._wall_gun(b.player.global_position, 360.0, [], 4, 0, 300, true)
	_check(BotProf._n.get(&"nav.path", 0) == 0, "no path queries for disconnected or unaffordable boards")
	b.player.global_position = Vector3(10, -10, 34)
	b.forget_reach()
	offer = b.economy._wall_gun(b.player.global_position, 5.0, [], 4, 15000, 300, true)
	_check(offer.get("node") == board and BotProf._n.get(&"nav.path", 0) > 0, "local FG 42 can still be bought from the drift")
	_check(b.shop_stand(deeper) == Vector3.INF, "next shaft required to reach the Bren")
	b.player.global_position = Vector3(10, 0, 34)
	_check(b.shop_stand(board) == Vector3.INF, "cached stand does not cross levels")
	BotProf.on = false


func _trace(i: int) -> void:
	if i % 5 == 0 and Bell.Guardian.current() >= 0:
		var station: Bell = deep.bells[Bell.Guardian.current()]
		if is_instance_valid(station.encounter) and is_instance_valid(station.encounter.actor):
			var boss := station.encounter.actor
			print("[bot-crossroads] ", Bell.Guardian.objective(), " at ", boss.global_position,
				"  ammo ", p.weapons.current().mag, "/", p.weapons.current().reserve)
	for b: BotBrain in _brains():
		var note := b.action if b.crossroads == null else b.action + " " + b.crossroads.label
		if i % 5 == 0 or (not team and note != _last):
			var path: PackedVector3Array = b.loco.debug_path()
			print("[bot-crossroads] ", i, " ", b.player.name, " ", note, " ", b.player.global_position.snapped(Vector3.ONE * 0.1),
				" goal ", b.loco.current_target(), " via ", path.slice(1, 3), " carry ", b.player.carry)
		_last = note


func _plane() -> void:
	for i in 150:
		await _frames(60)
		_trace(i)
		if jet.is_flyable():
			break
	_check(pickups.size() == 5, "all five shared parts found %s" % str(pickups))
	_check(AirfieldGenerator.is_running() and map.get_node("Gameplay/Door_Hangar2").is_open, "field power and Hangar Two")
	_check(jet.is_flyable() and p.carry == null, "all five parts fitted, wing left for player")


func _lead(id: String) -> void:
	# Move only the human to the next boarding point. The two bots get no
	# shortcuts and must recover if they missed a trip while on another floor.
	var shaft: LadderClimb = deep.paths[id]
	p.global_position = shaft.global_position
	p.velocity = Vector3.ZERO
	shaft.interact(p)
	_check(p.carry == shaft, "leader boards " + id)
	await _frames(ceili(shaft.ride_seconds(p.global_position.y) * 60.0) + 3)


func _catch_up(at: Vector3) -> bool:
	for i in 48:
		await _frames(60)
		_trace(i)
		var together := true
		for b: BotBrain in _brains():
			if b.player.carry != null or b.player.global_position.distance_to(at) > 6.5:
				together = false
		if together:
			return true
	return false


func _followers() -> void:
	await _frames(450)
	await _lead("lift_down")
	var seal: Node = deep.walls.winze
	p.global_position = seal.crate.global_position
	seal.crate.interact(p)
	await _lead("winze_down")
	p.global_position = Vector3(27,-27,8)
	_check(await _catch_up(p.global_position), "both bots followed three descents")
	await _lead("winze_up")
	await _lead("lift_up")
	p.global_position = Vector3(20.2,-10,10.45)
	_check(await _catch_up(p.global_position), "both bots back to the Chapel")
	await _frames(120)
	for b: BotBrain in _brains():
		_check(b.player.global_position.distance_to(deep.bells[0].global_position) > 2.2, "bot stands clear of the altar")
	await _lead("well_up")
	p.global_position = Vector3(9,0,38)
	_check(await _catch_up(p.global_position), "both bots return to the surface")


func _underground() -> void:
	for i in 150:
		await _frames(60)
		_trace(i)
		if GameState.has_flag(&"deep_bell_sidings"):
			break
	_check(GameState.has_flag(&"deep_bell_chapel"), "reach the Chapel and defeat the Cantor")
	_check(GameState.has_flag(&"deep_bell_sidings"), "use lift, restore power and defeat the Rail Warden")
	if not GameState.has_flag(&"deep_bell_sidings"):
		return
	# Exercise the real kill hook without granting quest flags. Feed a small
	# wave down the two entrances to the Sidings, with normal bot combat.
	map.director.set_physics_process(false)
	RoundManager.state = RoundManager.State.ROUND
	RoundManager.round_total = 5
	RoundManager.to_spawn = 5
	for j in 5:
		var spec := RoundManager.take_spawn()
		spec.health = 45.0
		var z := map.director.activate_reserved(spec, Vector3(12,-19,18) if j % 2 == 0 else Vector3(18,-19,11))
		if z != null:
			z._enter(Zombie.State.CHASE)
		await _frames(90)
	for i in 125:
		await _frames(60)
		_trace(i)
		if p.weapons.find_weapon_base(&"totenglocke") != null and p.carry == null and p.global_position.y > -1:
			break
	_check(int(GameState.flags.get(&"deep_bell_echoes",0)) >= 5, "five echoes from real enemies")
	_check(guardians == [1, 2, 3] and GameState.has_flag(Bell.BOTTOM), "all three guardians fought in order")
	_check(Bell.Claim.owner() == p.player_id, "F6 claims as the local human")
	_check(deep.available("winze") and p.weapons.find_weapon_base(&"totenglocke") != null, "breach seal, descend and claim Totenglocke")
	_check(p.global_position.y > -1 and p.carry == null, "return to surface via all three ascents")
