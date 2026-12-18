extends "res://gravelight/tools_src/smoke_evac_online.gd"
## A real peer arrives after the host has begun, drops, then reclaims the
## slot by token. No staged hello calls, shared profile or external service.
const Region := preload("res://gravelight/world/front_stream.gd")
var visits := 0
var dropped := false

func _start_host() -> void:
	if _port == 0:
		_port = 29440
	if Net.host_game(_port,"127.0.0.1") != OK:
		_fail(Net.last_error)
		_finish()
		return
	Net.fill_bots = true
	Net.slots = 2
	Net.player_rejoined.connect(func(pid: int) -> void:
		visits += 1
		_log("seat %d accepted on visit %d at %d" % [pid,visits,Time.get_ticks_msec()]))
	Net.player_dropped.connect(func(pid: int,bot: bool) -> void:
		_log("seat %d lost at %d" % [pid,Time.get_ticks_msec()])
		dropped = bot and pid == 2
		if visits == 2:
			_fail("host lost the returning guest")
			_finish()
		if Net.front_open_slot() != 0:
			_fail("disconnected human's seat advertised")
		for brain: BotBrain in Net.session.map.squad.brains:
			brain.set_physics_process(false)
		GameState.set_flag(&"reserve_drop",true))
	Net.start_match.call_deferred("res://gravelight/maps/front_inn.tscn")
	_goto("loading")

func _host_tick(_delta: float) -> void:
	var map := get_tree().current_scene as MapRoot
	if map == null or map.session == null or not map.session.begun:
		return
	if _step == "loading":
		if NavigationServer3D.map_get_iteration_id(map.get_world_3d().navigation_map) == 0:
			return
		map.get_node("Gameplay/InnOpening").cancel()
		GameState.god_mode = true
		GLSettings.values["homage_bosses"] = false
		map.director.set_physics_process(false)
		map.director.set_process(false)
		map.squad.process_mode = Node.PROCESS_MODE_DISABLED
		for brain: BotBrain in map.squad.brains:
			brain.set_physics_process(false)
		GameState.open_zone(&"MINE_GATE")
		GameState.open_zone(&"SWITCH")
		RoundManager.debug_set_round(14)
		RoundManager.advance_round()
		Economy.grant_raw(2,5555)
		var slot := map.players[2] as Player
		slot.global_position = map.valley.to_global(ClimbLink._v3(map.links.valley_spawns[1]))
		slot.velocity = Vector3.ZERO
		slot.set_physics_process(false)
		_goto("valley")
	elif _step == "valley" and _step_t > 1:
		if Net.front_open_slot() != 2:
			_fail("no eligible reserve, phase %s seats %s" % [GameState.phase,Net._front_reserves])
			_finish()
			return
		_child_pid = OS.create_process(OS.get_executable_path(),["--headless","--audio-driver","Dummy","--log-file","user://_qa_reserve_%d.log"%_port,"--path",ProjectSettings.globalize_path("res://"),(get_script() as Script).resource_path.get_basename()+".tscn","--","--role=client","--port=%d"%_port])
		_log("guest PID %d" % _child_pid)
		if _child_pid <= 0:
			_fail("could not launch guest")
			_finish()
		_goto("return")
	elif _step == "return" and visits == 0 and Net.front_open_slot()==0:
		var body := map.players[2] as Player
		_fail("seat changed while waiting health %.1f down %s carrier %s pos %s, phase %s" % [body.hp,body.downed,body.carry,body.global_position,GameState.phase])
		_finish()
	elif _step == "return" and visits == 2:
		# Require real inbound movement from the restored guest. A stale
		# snapshot or a successful handshake alone cannot satisfy this.
		var state: Array = map.session._latest.get(2, [])
		if not _client_result.is_empty():
			_host_report()
			return
		if state.is_empty():
			return
		var destination: Vector3 = map.valley.to_global(ClimbLink._v3(map.links.valley_spawns[2]))
		var observed: Vector3 = state[1]
		if observed.distance_to(destination) > 0.45:
			return
		_log("observed verified guest movement at %s" % observed)
		if not dropped or Net.is_bot_pid(2) or Net.front_open_slot()!=0:
			_fail("seat did not survive the round trip")
		_finish()

func _start_client() -> void:
	_log("connecting to active round")
	Net.joined.connect(func() -> void: _log("assigned %d" % Net.local_player_id()))
	Net.match_started.connect(func(scene: String,_seed: int) -> void: _log("loading "+scene))
	Net.session_token = "front_reserve_" + str(_port)
	super._start_client()

func _client_tick(_delta: float) -> void:
	if _step == "disconnecting":
		return
	var map := get_tree().current_scene as MapRoot
	if map == null or map.session == null:
		return
	if not map.has_meta(&"qa_loading"):
		map.set_meta(&"qa_loading",true)
		_log("client map active")
	if not map.session.begun or Net.rejoining:
		return
	if not map.has_meta(&"qa_ready"):
		map.set_meta(&"qa_ready",true)
		_log("body restored at "+str(map.player.global_position))
	if RoundManager.current_round != 14 or not GameState.is_zone_open(&"MINE_GATE") or Economy.get_scrip(2)<5555:
		return
	if Net.local_player_id()!=2 or Region.district(map.player.global_position,map.links)!=Region.MINE:
		_fail("wrong body or district " + str(map.player.global_position))
		_client_finish()
	elif visits == 0:
		visits += 1
		_goto("disconnecting")
		_reconnect.call_deferred(map)
	elif GameState.has_flag(&"reserve_drop"):
		if _step != "confirm":
			_goto("confirm")
		elif _step_t > float(GLData.table("net")["enet_drain_s"]) + 1.0:
			if not Net.is_online():
				_fail("guest lost the recovered seat")
			if not _fails.is_empty():
				_client_finish()
				return
			map.player.global_position = map.valley.to_global(ClimbLink._v3(map.links.valley_spawns[2]))
			map.player.velocity = Vector3.ZERO
			_log("moved after second restore, round %d at %s" % [RoundManager.current_round,map.player.global_position])
			_step_t = 0.0
			if _t > CLIENT_TIMEOUT - 2.0:
				_fail("host did not receive second restore")
				_client_finish()

func _reconnect(map: MapRoot) -> void:
	Net.leave("")
	map.queue_free()
	await get_tree().create_timer(3.0).timeout
	_goto("reconnecting")
	if Net.join_game("127.0.0.1",_port) != OK:
		_fail("reconnect failed")
		_client_finish()
