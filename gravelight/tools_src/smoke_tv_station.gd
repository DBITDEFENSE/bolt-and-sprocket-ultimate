extends Node
## Exercise the player interaction ray, held Use, actual Fire and Jump at the control hut.
const MAP := "res://gravelight/maps/map00_crossroads/map00.tscn"
const R := preload("res://gravelight/enemies/totenvogel/totenvogel_rules.gd")
var failures := 0
var confirmations := 0


func _ready() -> void:
	ProfileSave.path = "user://_qa_tv_station.json"
	ProfileSave.profile = ProfileSave.new_profile()
	GLSettings.path = "user://_qa_tv_station.cfg"
	GLSettings.values["homage_bosses"] = true
	GLSettings.values["egg_mode"] = "off"
	GLSettings.values["squad_intro"] = false
	_run.call_deferred()


func _check(ok: bool, label: String) -> void:
	print("[station] %s %s" % ["PASS" if ok else "FAIL", label])
	if not ok:
		failures += 1


func _frames(count: int) -> void:
	for i in count:
		await get_tree().physics_frame


func _run() -> void:
	Campaign.reset()
	GameState.bot_count = 1
	var map := (load(MAP) as PackedScene).instantiate() as MapRoot
	map.auto_rounds = false
	map.intro_text = ""
	get_tree().root.add_child(map)
	GameState.open_zone(&"GROUNDS")
	(map.get_node("Gameplay/Door_Airfield") as BuyDoor).open(1)
	await _frames(20)
	GameState.god_mode = true
	GameState.phase = GameState.Phase.PLAYING
	GameState.input_blocked = false
	var p := map.player
	var enc := TotenvogelEncounter.find(get_tree())
	enc.cfg = enc.cfg.duplicate(true)
	enc.cfg.arrival.card_at = 0.1
	GameState.set_flag(&"ho229_flown", true)
	RoundManager.debug_set_round(14)
	RoundManager.reserve_round(14)
	RoundManager.advance_round()
	var ship := enc.ship
	_check(is_instance_valid(ship) and not enc.stations.is_empty(), "round 14 has ship and stations")
	if not is_instance_valid(ship) or enc.stations.is_empty():
		get_tree().quit(1)
		return
	var capture := OS.get_cmdline_user_args().has("--capture") and DisplayServer.get_name() != "headless"
	if capture:
		# Fast-forward the approach to the first broadside on the flight path.
		ship.d = R.arrive_len() + 24.0
		ship.heading = R.path_point(ship.d)[1]
		ship._place(0.0)
	await _frames(4)
	var gun := enc.stations[0] as TotenvogelStation
	var bot := map.players[2] as Player
	gun.man(bot.player_id)
	await _frames(2)
	var far := p.camera.far
	p.global_position = gun.to_global(Vector3(0, 0.06, 2.8))
	p.velocity = Vector3.ZERO
	p.rotation.y = gun.global_rotation.y
	p.set_look_pitch(-0.08)
	await _frames(5)
	var stand := p.global_position
	_check(gun.operator_id == bot.player_id and p.interact_target == gun and p.prompt_text.contains("flak"), "use prompt while bot is seated")
	Input.action_press(&"interact")
	await _frames(36)
	Input.action_release(&"interact")
	await _frames(3)
	_check(gun.operator_id == p.player_id and p.carry == gun and bot.carry != gun, "held Use relieves the bot")
	if p.carry != gun:
		get_tree().quit(1)
		return
	_check(p.camera.far >= p.global_position.distance_to(ship.global_position) and gun._ring.visible, "ship in draw range and lead cue visible")
	GLBus.enemy_hit_feedback.connect(func(pid: int, _killed: bool, _head: bool) -> void:
		if pid == p.player_id:
			confirmations += 1)
	var target := ship.part_of(&"flak", 4)
	var hp := target.hp
	var fraction := ship.hp_fraction()
	var aim := TotenvogelStation.aim_of(gun.aim_origin(), gun._lead(target))
	p.rotation.y = aim.x
	p.set_look_pitch(aim.y)
	await _frames(3)
	_check(gun.aim_forward().angle_to(gun.aim_origin().direction_to(gun._lead(target))) < 0.01, "gun tracks the player's aim")
	_check(enc.hud.has_bar(enc.KEY), "boss bar present")
	if capture:
		if is_instance_valid(enc.hud._card):
			enc.hud._card.hide()
		await RenderingServer.frame_post_draw
		_check(get_viewport().get_texture().get_image().save_png("res://.smoke_logs/flak_manual.png") == OK, "saved manual gun view")
	Input.action_press(&"fire")
	await _frames(3)
	Input.action_release(&"fire")
	for i in 145:
		if confirmations > 0:
			break
		await _frames(1)
	_check(target.hp < hp and target.damagers.has(p.player_id) and ship.hp_fraction() < fraction, "player shell damaged moving turret and boss bar (%.1f HP lost)" % (hp - target.hp))
	_check(confirmations == 1 and gun.shell_hits > 0 and p.prompt_text.contains("HIT"), "one confirmed HUD hit")
	var fired := gun.shots
	gun.net_by_fire(bot.player_id, aim.x, aim.y)
	_check(gun.shots == fired, "host rejects a shot from another operator")
	gun.net_by_fire(p.player_id, aim.x, aim.y)
	gun.net_by_fire(p.player_id, aim.x, aim.y)
	_check(gun.shots == fired + 1, "host accepts a seated gunner's shot and enforces rate of fire")
	Input.action_press(&"jump")
	await _frames(2)
	Input.action_release(&"jump")
	_check(p.carry == null and p.camera.far == far and p.global_position.distance_to(stand) < 0.25, "Jump restores the player, camera and original position")
	print("[station] RESULT ", "PASS" if failures == 0 else "FAIL")
	get_tree().quit(0 if failures == 0 else 1)
