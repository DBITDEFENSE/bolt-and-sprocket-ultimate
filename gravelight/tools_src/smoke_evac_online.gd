extends Node
## Loopback: a client rides the well hoist, directs the flight, sees the host change the scene, then boards first.
## Keep the test driver on the root across the network loading screen.
const FAST := {"arm_down_at":0.2,"arm_down_seconds":0.5,"count_at":0.3,"ignite_at":1.1,"main_at":1.4,"liftoff_at":1.6,"gone_after":1.9}
const MAP: String = "res://gravelight/maps/map00_crossroads/map00.tscn"
const Cycle := preload("res://gravelight/world/rocket/impact_cycle.gd")
const HOST_TIMEOUT: float = 300.0
const CLIENT_TIMEOUT: float = 280.0

var _role: String = "host"
var _port: int = 0
var _child_pid: int = -1
var _t: float = 0.0
var _step: String = "lobby"
var _step_t: float = 0.0
var _fails: PackedStringArray = []
var _client_result: Dictionary = {}
var _done: bool = false
var _log_path: String = ""
var _resent_descent := false


func _ready() -> void:
	if get_parent() != get_tree().root or name != "EvacOnlineSmoke":
		var d: Node = (get_script() as GDScript).new() as Node
		d.name = "EvacOnlineSmoke"
		get_tree().root.add_child.call_deferred(d)
		queue_free.call_deferred()
		set_physics_process(false)
		return
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--role="):
			_role = a.get_slice("=", 1)
		elif a.begins_with("--port="):
			_port = int(a.get_slice("=", 1))
	if _role == "host" and _port == 0:
		_port = randi_range(27100,27900)
	ProfileSave.path = "user://_qa_crossonline_%d_%s.json" % [_port,_role]
	ProfileSave.profile = ProfileSave.new_profile()
	_log_path = "user://_qa_crossonline_%d_%s.log" % [_port,_role]
	var f: FileAccess = FileAccess.open(_log_path, FileAccess.WRITE)
	if f != null:
		f.close()
	if _role == "host":
		_start_host()
	else:
		_start_client()


func _log(msg: String) -> void:
	var line: String = "[evac_online:%s] %s" % [_role, msg]
	print(line)
	var f: FileAccess = FileAccess.open(_log_path, FileAccess.READ_WRITE)
	if f != null:
		f.seek_end()
		f.store_line(line)
		f.close()


func _fail(msg: String) -> void:
	_fails.append(msg)
	_log("FAIL: " + msg)


func _goto(step: String) -> void:
	_log("step -> " + step)
	_step = step
	_step_t = 0.0


func _start_host() -> void:
	if _port <= 0:
		var r: RandomNumberGenerator = RandomNumberGenerator.new()
		r.randomize()
		_port = r.randi_range(27100, 27900)
	GameState.character_id = &"dutch"
	if Net.host_game(_port, "127.0.0.1") != OK:
		_fail("couldn't host on 127.0.0.1:%d (%s)" % [_port, Net.last_error])
		_finish()
		return
	var args: PackedStringArray = ["--headless", "--audio-driver", "Dummy", "--path", ProjectSettings.globalize_path("res://"),
		(get_script() as Script).resource_path.get_basename() + ".tscn", "--", "--role=client", "--port=%d" % _port]
	_child_pid = OS.create_process(OS.get_executable_path(), args)
	if _child_pid <= 0:
		_fail("couldn't start the client process")
		_finish()
		return
	_log("hosting on 127.0.0.1:%d, client process %d" % [_port, _child_pid])


func _host_tick(_delta: float) -> void:
	var map: MapRoot = get_tree().current_scene as MapRoot
	match _step:
		"lobby":
			if Net.roster.size() >= 2 and Net.all_ready():
				Net.start_match(MAP)
				_goto("loading")
			elif _step_t > 60.0:
				_fail("the client never joined (roster %d)" % Net.roster.size())
				_finish()
		"loading":
			if map != null and map.session != null and map.session.begun:
				GameState.god_mode = true
				map.director.set_physics_process(false)
				RoundManager.stop()
				map.get_node("Gameplay/InnOpening").cancel()
				map.get_node("Gameplay/Door_Rocket").open()
				GameState.open_zone(&"YARD")
				GameState.open_zone(&"GROUNDS")
				GameState.set_flag(&"deep_well")
				var desk = map.get_node("LaunchDesk")
				desk.launch.cfg = desk.launch.cfg.duplicate(true)
				desk.launch.cfg.merge(FAST,true)
				# Force a non-inn district for this run so the client's later
				# manual selection is still required to unlock the aircraft.
				var data := MapData.for_map(&"map00_crossroads")
				var rng := RandomNumberGenerator.new()
				for sample in 500:
					rng.seed = sample
					var site := Cycle.pick(data, rng)
					if site.distance_to(Vector2(-72,20)) < 6.0:
						desk.cycle._rng.seed = sample
						break
				desk.cycle._round(8, true)
				var patrol = map.get_node("IS2Pass")
				patrol._round(patrol.arrival,false)
				_goto("well")
		"well":
			var bike: Motorcycle = map.get_node("Motorcycles/Krad")
			if bike.seated() and bike.global_position.y < -9 and GameState.is_zone_open(&"GALLERIES"):
				_log("client and bike descended on host")
				_goto("impact")
			elif _step_t > 28:
				_fail("client never reached galleries " + str(bike.global_position))
				_finish()
		"impact":
			var desk = map.get_node("LaunchDesk")
			if desk.remaining > 0.0 and desk.remaining < 2.0 and not _resent_descent:
				# Replay the join packet over the wire during a live countdown.
				desk.resync_impacts(Net.peer_of(2))
				_resent_descent = true
				_log("sent mid-flight history and descent")
			if map.get_node("LaunchDesk").destroyed:
				if not _resent_descent:
					_fail("missed the mid-flight restore")
				if map.get_node("LaunchDesk").history.size()!=1:
					_fail("missing or repeated environmental impact on host")
				_check_passages(map)
				_log("client selected, ruins present on host")
				_goto("vote")
			elif _step_t>40:
				_fail("host no impact "+str(map.players[2].global_position))
				_finish()
		"vote":
			if not _client_result.is_empty():
				_host_report()
			elif GameState.flags.get("evac_count",0)==1:
				var plane = map.get_node("EvacBomber")
				if plane.departing:
					_fail("solo vote took off")
				map.player.global_position = plane.BOARD+Vector3.BACK*1.2
				plane.interact(map.player)
				_log("host voted "+str(plane.votes))
				_goto("departure")
			elif _step_t>20:
				_fail("client failed to board")
				_finish()
		"departure":
			if not _client_result.is_empty():
				_host_report()
			elif _step_t>25:
				_fail("client failed to depart")
				_finish()


func _host_report() -> void:
	for f: Variant in _client_result.get("fails", []):
		_fails.append("client: " + str(f))
	if not bool(_client_result.get("pass", false)) and (_client_result.get("fails", []) as Array).is_empty():
		_fails.append("client reported FAIL")
	_finish()


# ================================================================== client

func _start_client() -> void:
	GameState.character_id = &"peg"
	Net.joined.connect(func() -> void: Net.set_ready(true))
	Net.join_failed.connect(func(reason: String) -> void:
		_fail("join failed: " + reason)
		_finish())
	if Net.join_game("127.0.0.1", _port) != OK:
		_fail("couldn't start connecting: " + Net.last_error)
		_finish()


func _client_tick(_delta: float) -> void:
	var map: MapRoot = get_tree().current_scene as MapRoot
	if _step != "lobby" and not Net.is_online():
		_fail("lost the connection during '%s'" % _step)
		_finish()
		return
	var me: Player = map.player if map != null else null
	match _step:
		"lobby":
			if map!=null and map.session!=null and map.session.begun and me!=null and GameState.is_zone_open(&"STELLUNG"):
				map.get_node("Gameplay/InnOpening").cancel()
				var desk = map.get_node("LaunchDesk")
				desk.launch.cfg = desk.launch.cfg.duplicate(true)
				desk.launch.cfg.merge(FAST,true)
				_goto("bike")
		"bike":
			var bike: Motorcycle = map.get_node("Motorcycles/Krad")
			me.global_position = bike.global_position + Vector3.RIGHT
			if _step_t > 1.0:
				bike.input_override = Vector3.ZERO
				map.session.request_interact(bike.use)
				_goto("mount")
		"mount":
			var bike: Motorcycle = map.get_node("Motorcycles/Krad")
			if bike.seated() and me.carry == bike:
				bike.routes._relocate(Vector3(10,0,39.7),0)
				_goto("hoist")
		"hoist":
			var bike: Motorcycle = map.get_node("Motorcycles/Krad")
			if _step_t > 1.0 and bike.routes.try_hoist(me):
				_goto("landing")
		"landing":
			var bike: Motorcycle = map.get_node("Motorcycles/Krad")
			if bike.global_position.y < -9 and me.global_position.y < -8 and GameState.is_zone_open(&"GALLERIES") and _step_t > 1.0:
				var patrol = map.get_node("IS2Pass")
				if patrol.body == null or patrol.elapsed <= 0.0 or patrol.arrival != -1:
					_fail("client did not receive host IS-2 pass")
				else:
					_log("client received host IS-2 pass")
				_log("client arrived in the galleries")
				bike.dismount_wanted = true
				_goto("dismount")
		"dismount":
			if me.carry == null:
				_goto("select")
		"select":
			var desk = map.get_node("LaunchDesk")
			me.global_position = Vector3(116.85,0,25.93)
			if _step_t>1 and desk.can_interact(me):
				desk.submit(Vector2(12,8))
				_goto("impact")
		"impact":
			var plane = map.get_node("EvacBomber")
			if plane.ready_to_leave and map.has_node("BurnScar") and GameState.is_zone_open(&"HALLE_ZWEI"):
				var history: PackedVector3Array = map.get_node("LaunchDesk").history
				if history.size()!=1 or Vector2(history[0].x,history[0].z).distance_to(Vector2(-72,20)) >= 6.0:
					_fail("client missed the host's Hangar 01 impact")
				else:
					_log("client sees one shared Hangar 01 impact")
				_check_passages(map)
				_log("client sees ruins and open hangar")
				_goto("vote")
		"vote":
			me.global_position = Vector3(-106.24,0,25.3)
			if _step_t>0.6:
				map.session.request_interact(map.get_node("EvacBomber"))
				_goto("departure")
		"departure":
			if map.get_node("EvacBomber").departing:
				_log("client sees departure")
				_goto("report")
		"report":
			if GameState.phase==GameState.Phase.GAME_OVER:
				_log("client received results")
				_client_finish()


func _client_finish() -> void:
	if _done:
		return
	_qa_send("result", {"pass": _fails.is_empty(), "fails": Array(_fails)})
	_log("RESULT: %s" % ("PASS" if _fails.is_empty() else "FAIL"))
	_done = true
	get_tree().create_timer(1.5).timeout.connect(func() -> void:
		Net.leave("")
		get_tree().quit(0 if _fails.is_empty() else 1))


# ================================================================== shared

func _qa_send(what: String, data: Dictionary) -> void:
	if Net.is_online():
		rpc("_qa", what, data)


@rpc("any_peer", "call_remote", "reliable")
func _qa(what: String, data: Dictionary) -> void:
	if _role=="host" and what=="result":
		_client_result = data


func _physics_process(delta: float) -> void:
	if _done:
		return
	_t += delta
	_step_t += delta
	if _role == "host":
		if _t > HOST_TIMEOUT:
			_fail("host timeout in step '%s'" % _step)
			_finish()
			return
		_host_tick(delta)
		if _client_result.is_empty() and _child_pid > 0 and _t > 5.0 and not OS.is_process_running(_child_pid) and _step != "lobby":
			_fail("the client process exited early")
			_finish()
	else:
		if _t > CLIENT_TIMEOUT:
			_fail("client timeout in step '%s'" % _step)
			_client_finish()
			return
		_client_tick(delta)


func _kill_child() -> void:
	if _child_pid > 0 and OS.is_process_running(_child_pid):
		OS.kill(_child_pid)
	_child_pid = -1


func _finish() -> void:
	if _done:
		return
	if _role != "host":
		_client_finish()
		return
	_done = true
	get_tree().create_timer(1.0).timeout.connect(_finish_host)


func _finish_host() -> void:
	_kill_child()
	var ok: bool = _fails.is_empty()
	if not ok:
		var f: FileAccess = FileAccess.open("user://_qa_crossonline_%d_client.log"%_port, FileAccess.READ)
		if f != null:
			print("[evac_online] --- client log ---")
			print(f.get_as_text())
			f.close()
	for f2: String in _fails:
		print("[evac_online] FAIL: " + f2)
	print("[evac_online] RESULT: %s" % ("PASS" if ok else "FAIL"))
	Net.leave("")
	get_tree().quit(0 if ok else 1)


func _check_passages(map: MapRoot) -> void:
	if not map.has_node("Strike_AIRFIELD/Entry") or not map.has_node("Strike_AIRFIELD/Return") or get_tree().get_nodes_in_group(&"strike_passages").size() != 2:
		_fail("expected exactly one shared pair of Hangar 01 passage hatches")
