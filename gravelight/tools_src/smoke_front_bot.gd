extends Node
## Add -- --reverse to start in the valley behind two unopened gates.
## Only the human is repositioned on the return journey.
var scene: MapRoot
var p: Player
var bot: BotBrain
var failed := false


func _ready() -> void:
	ProfileSave.path = "user://_qa_front_bot.json"
	ProfileSave.profile = ProfileSave.new_profile()
	GLSettings.path = "user://_qa_front_bot.cfg"
	GLSettings.values["bot_local_ai"] = false
	Campaign.reset()
	GameState.bot_count = 1
	GameState.bot_ai_mode = "off"
	_run.call_deferred()


func _check(ok: bool, label: String) -> void:
	failed = failed or not ok
	print("[front bot] ", "PASS " if ok else "FAIL ", label)


func _run() -> void:
	scene = (load("res://gravelight/maps/front_inn.tscn") as PackedScene).instantiate()
	scene.auto_rounds = false
	scene.intro_text = ""
	get_tree().root.add_child(scene)
	get_tree().current_scene = scene
	GameState.god_mode = true
	GameState.open_zone(&"GROUNDS")
	for i in 65:
		await get_tree().physics_frame
	scene.get_node("Gameplay/InnOpening").cancel()
	p = scene.player
	bot = scene.squad.brains[0]
	var inn := Vector3(37,0.06,57)
	var mine := Vector3(210,0.06,158)
	var reverse := "--reverse" in OS.get_cmdline_user_args()
	bot.player.global_position = mine if reverse else inn
	bot.player.velocity = Vector3.ZERO
	var id := bot.player.player_id
	var gates := bot.front.road.gates
	var fare := 0
	for d in gates:
		fare += Economy.price_for(id,d.cost)
	Economy.grant_raw(id, fare+500-Economy.get_scrip(id))
	var balance := Economy.get_scrip(id)
	var prior := BoundsGuard.rescues_total
	var teleports: int = bot.loco.teleports
	_check(not gates[0].is_open and not gates[1].is_open, "both gates closed")
	await _follow(inn if reverse else mine)
	_check(gates[0].is_open and gates[1].is_open and Economy.get_scrip(id) == balance-fare,
		"paid once per gate from bot funds %d -> %d" % [balance,Economy.get_scrip(id)])
	if not failed and not "--single" in OS.get_cmdline_user_args():
		await _follow(mine if reverse else inn)
		_check(Economy.get_scrip(id) == balance-fare, "free return")
	_check(teleports == bot.loco.teleports and BoundsGuard.rescues_total == prior, "no stuck teleport or bounds rescue")
	print("RESULT smoke_front_bot ", "FAIL" if failed else "PASS")
	get_tree().quit(1 if failed else 0)


func _follow(dest: Vector3) -> void:
	p.global_position = dest
	p.velocity = Vector3.ZERO
	bot.on_order(&"follow")
	var n := Engine.physics_ticks_per_second
	var through := false
	for i in 90*n:
		await get_tree().physics_frame
		var position := bot.player.global_position
		if i % (5*n) == 0:
			print("[front bot] t=", i/n, " ", bot.action, " at ",position," to ",bot.front.goal," carry ",bot.player.carry)
		if position.distance_to(bot.front.road.centres[10]) < 8:
			through = true
		if through and position.distance_to(p.global_position) < 6:
			_check(true, "regrouped %s via switching yard in %.1fs" % [dest, float(i)/n])
			return
	_check(false, "regroup from %s to %s via crossing" % [bot.player.global_position,dest])
