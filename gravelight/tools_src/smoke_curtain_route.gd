extends "res://gravelight/tools_src/smoke_letzte_fahrt.gd"
## Late-step regression, independent of the full egg acceptance run. Use
## the same map, stair, actor, movement speed and interaction as the soak.
const STEP := &"s8_curtain"


func _init() -> void:
	tag = "curtain_route"
	bots = 1
	stop_rounds = true
	_timeout_s = 150.0


func _body() -> void:
	Engine.time_scale = 2.0
	var b: BotBrain = _map.squad.brains[0]
	var player := b.player
	var hub := _map.squad.ee
	hub.set_mode("full")
	GameState.power_on = true
	GLBus.power_activated.emit()
	for n in get_tree().get_nodes_in_group(&"doors"):
		(n as BuyDoor).open(0)
	QuestManager.debug_skipto(QUEST,STEP)
	GameState.set_flag(&"lf_key_turned",true)
	await _frames(5)
	# debug_skipto replays the boss summon. At the real curtain step
	# the captain has already fallen and the key has been turned.
	var controller := KielholerController.of(get_tree())
	if is_instance_valid(controller.boss):
		controller.boss.debug_kill()
	await _frames(3)
	var lever := _g("CurtainLever") as QuestInteract
	var pos := Vector3(45.5,7.06,34.0)
	player.global_position = pos
	player.velocity = Vector3.ZERO
	_p.global_position = Vector3(48.0,7.06,34.0)
	_p.velocity = Vector3.ZERO
	_follow_lead()
	_check(lever and QuestManager.is_active(QUEST,STEP),"the real curtain step is active")
	_check(hub.assign(QUEST,STEP,player.player_id).ok,"bot accepted the curtain errand")
	var trace := OS.get_cmdline_user_args().has("--trace")
	var start := BoundsGuard.rescues_total
	var teleports: int = b.loco.teleports
	var crossed := false
	for i in 60:
		if QuestManager.is_step_done(QUEST,STEP):
			break
		await _secs(1.0)
		if trace:
			var lc: BotLocomotion = b.loco
			print("[curtain] ",i," ",player.global_position," v",player.velocity," ",b.action," ",b.ee._plan.get("do")," dest ",lc._goal," stuck ",lc.stuck_s()," tele ",lc.teleports," drops ",lc.drops," i",lc._path_i, " path ",lc._path.slice(lc._path_i,lc._path_i+3)," carry ",player.carry," nudge ",lc.nudges)
		for at: Vector3 in _trail:
			crossed = crossed or at.x < -16.0 and at.z > 36.0 and at.y > 1.0
		_follow_lead()
	_check(crossed, "route used the northwest stair")
	_check(GameState.has_flag(&"curtain_open") and QuestManager.is_step_done(QUEST,STEP),"walked down to pier 2 and opened the curtain")
	_check(b.loco.teleports==teleports and BoundsGuard.rescues_total==start,"walked without out-of-bounds rescue or teleport")
	Engine.time_scale = 1.0
