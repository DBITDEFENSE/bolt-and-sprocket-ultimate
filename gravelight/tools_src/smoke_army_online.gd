extends "res://gravelight/tools_src/smoke_evac_online.gd"

func _host_tick(delta: float) -> void:
	if _step == "lobby":
		super._host_tick(delta)
		return
	var map := get_tree().current_scene as MapRoot
	if _step == "loading" and map != null and map.session != null and map.session.begun:
		GameState.god_mode = true
		map.get_node("Gameplay/InnOpening").cancel()
		RoundManager.debug_set_round(30)
		_goto("offer")
	elif _step == "offer":
		var ex := map.get_node("Extraction")
		if ex.stage == &"offer":
			ex.request_vote(true)
			if ex.stage != &"offer":
				_fail("one player cannot commit the squad")
			_goto("voted")
		elif _step_t > 20:
			_fail("no ballot")
			_finish()
	elif _step == "voted":
		if not _client_result.is_empty():
			if GameState.phase != GameState.Phase.GAME_OVER or not GameState.stats.get("evacuated",false):
				_fail("host did not evacuate")
			_host_report()
		elif _step_t > 30:
			_fail("no client results")
			_finish()

func _client_tick(_delta: float) -> void:
	var map := get_tree().current_scene as MapRoot
	if map == null or map.player == null or not map.has_node("Extraction"):
		return
	var ex := map.get_node("Extraction")
	if _step == "lobby" and ex.stage == &"offer" and ex.votes.has(1):
		if not ex.has_node("Transport"):
			_fail("no convoy on client")
		ex.request_vote(true)
		_goto("sent")
	if _step == "sent" and ex.stage == &"evacuating":
		_goto("riding")
	if GameState.phase == GameState.Phase.GAME_OVER:
		if _step != "riding":
			_fail("client missed ride")
		var evacuated := false
		for node: Node in map.find_children("*","Label",true,false):
			if (node as Label).text == "SQUAD EVACUATED":
				evacuated = true
		if not evacuated:
			_fail("missing evacuation results")
		_client_finish()
