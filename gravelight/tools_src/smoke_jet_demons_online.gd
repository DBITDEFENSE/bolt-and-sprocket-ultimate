extends Node
## UPDATE 27 (T-368): the demons in co-op, two headless peers on 127.0.0.1 (smoke_jet_weapons_online's way).
## The CLIENT is the pilot: it boards the Ho 229 through the host and two Nachtmahre rise round its jet, simulated on
## the client. The HOST (on the ground) must see the same two demons under the same names in the same places (the
## mirrors: DemonMirror, snapshots through the JetHub), see them follow, shoot one (a hit on a mirror goes back to the
## client's machine, T-365's path), see it go down, and see the other vanish when the flight clears them. The client
## checks that its demon died of the host's hit and was credited to the host's player.
## Usage: godot --headless --audio-driver Dummy --path . res://gravelight/tools_src/smoke_jet_demons_online.tscn

const MAP: String = "res://gravelight/maps/map00_crossroads/map00.tscn"
const HOST_TIMEOUT: float = 220.0
const CLIENT_TIMEOUT: float = 200.0
const JET_POS: Vector3 = Vector3(0.0, 300.0, 250.0)

var _role: String = "host"
var _port: int = 0
var _child_pid: int = -1
var _t: float = 0.0
var _step: String = "lobby"
var _step_t: float = 0.0
var _fails: PackedStringArray = []
var _notes: PackedStringArray = []
var _client_result: Dictionary = {}
var _done: bool = false
var _log_path: String = ""
var _f: JetFlight = null              # client
var _mine: Array = []                 # client: its two demons
var _positions: Dictionary = {}       # client -> host: name -> position
var _client_up: bool = false          # host: the client says its demons are up
var _host_shot: bool = false          # client: the host says it fired
var _first_seen: Dictionary = {}      # host: name -> seconds since the demons rose when it first appeared


func _ready() -> void:
	if get_parent() != get_tree().root or name != "JetDemonsOnlineSmoke":
		var d: Node = (load("res://gravelight/tools_src/smoke_jet_demons_online.gd") as GDScript).new() as Node
		d.name = "JetDemonsOnlineSmoke"
		get_tree().root.add_child.call_deferred(d)
		queue_free.call_deferred()
		set_physics_process(false)
		return
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--role="):
			_role = a.get_slice("=", 1)
		elif a.begins_with("--port="):
			_port = int(a.get_slice("=", 1))
	ProfileSave.path = "user://_qa_jetdemons_%s.json" % _role
	ProfileSave.profile = ProfileSave.new_profile()
	GLSettings.values["jet_assist_level"] = "assisted"
	_log_path = "user://_qa_jetdemons_%s.log" % _role
	var f: FileAccess = FileAccess.open(_log_path, FileAccess.WRITE)
	if f != null:
		f.close()
	if _role == "host":
		_start_host()
	else:
		_start_client()


func _log(msg: String) -> void:
	var line: String = "[jet_demons:%s] %s" % [_role, msg]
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


func _ready_airframe(map: Node) -> Ho229Airframe:
	var af: Ho229Airframe = map.get_node_or_null("Gameplay/Ho229") as Ho229Airframe
	if af == null:
		return null
	for zn: StringName in [&"GROUNDS", &"SCHNEISE", &"FLUGFELD", &"HALLE_EINS", &"HALLE_ZWEI"]:
		GameState.open_zone(zn)
	for pid: StringName in Ho229Airframe.PARTS:
		af.install(pid, true)
	var hub: JetHub = JetHub.find(get_tree())
	if hub != null:
		hub.set_turnaround(af, 0.0)
	return af


func _mirrors(map: Node) -> Array:
	var out: Array = []
	for n: Node in get_tree().get_nodes_in_group(&"nachtmahr"):
		var d: Nachtmahr = n as Nachtmahr
		if d != null and d.remote and d.is_alive():
			out.append(d)
	return out


# ================================================================== host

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
		"res://gravelight/tools_src/smoke_jet_demons_online.tscn", "--", "--role=client", "--port=%d" % _port]
	_child_pid = OS.create_process(OS.get_executable_path(), args)
	if _child_pid <= 0:
		_fail("couldn't start the client process")
		_finish()
		return
	_log("hosting on 127.0.0.1:%d, client process %d" % [_port, _child_pid])


var _shot_t: float = -1.0
var _target_name: String = ""


func _host_tick(delta: float) -> void:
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
				if JetHub.find(get_tree()) == null or _ready_airframe(map) == null:
					_fail("host: no JetHub or Ho 229 on Map 0")
					_finish()
					return
				_goto("wait_demons")
		"wait_demons":
			var ms: Array = _mirrors(map)
			if _client_up and ms.size() >= 2:
				var ok: bool = true
				for m: Nachtmahr in ms:
					var want: Variant = _positions.get(String(m.name), null)
					if want == null:
						ok = false
						_fail("host: a mirror %s the client never made" % m.name)
						continue
					var d: float = m.global_position.distance_to(want)
					_notes.append("host sees %s at %.0f m from where the client has it" % [m.name, d])
					if d > 60.0:
						ok = false
						_fail("host: %s is %.0f m from its owner's" % [m.name, d])
					if not bool(JetTargets.info(m)["remote"]) or not m.is_in_group(JetTargets.GROUP):
						ok = false
						_fail("host: %s is not a remote jet_target" % m.name)
				_target_name = String((ms[0] as Nachtmahr).name)
				var tgt: Nachtmahr = ms[0] as Nachtmahr
				var killed_here: bool = JetTargets.hit(tgt, 99999.0, Net.local_player_id(), &"cannon")
				if killed_here or not tgt.is_alive():
					_fail("host: a hit on a mirror was applied on the spot")
				_shot_t = _step_t
				_notes.append("host shot %s (%s)" % [_target_name, "all mirrors well" if ok else "mirror problems"])
				_qa_send("shot", {"name": _target_name})
				_goto("watch_kill")
			elif _step_t > 90.0:
				_fail("host: the mirrors never came up (%d, client up %s)" % [ms.size(), str(_client_up)])
				_finish()
		"watch_kill":
			var gone: bool = true
			for m: Nachtmahr in _mirrors(map):
				if String(m.name) == _target_name:
					gone = false
			if gone:
				_notes.append("host: the shot mirror went down %.2f s after the hit" % (_step_t))
				_qa_send("host_ok", {})
				_goto("watch_clear")
			elif _step_t > 20.0:
				_fail("host: the mirror %s never went down after the hit" % _target_name)
				_qa_send("host_ok", {})
				_goto("watch_clear")
		"watch_clear":
			if not _client_result.is_empty():
				if not _mirrors(map).is_empty():
					_fail("host: %d mirrors left after the flight cleared its demons" % _mirrors(map).size())
				_host_report()
			elif _step_t > 120.0:
				_fail("no result from the client")
				_finish()


func _host_report() -> void:
	for n: Variant in _client_result.get("notes", []):
		_notes.append("client: " + str(n))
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


func _place_jet(pos: Vector3, fwd: Vector3, speed: float, throttle: float) -> void:
	_f.phase = JetFlight.Phase.AIR
	_f.chocked = false
	_f.s.on_ground = false
	_f.s.pos = pos
	_f.s.basis = Basis.looking_at(fwd.normalized(), Vector3.UP)
	_f.s.gear_down = false
	_f.s.gear_pos = 0.0
	_f.s.flap_detent = 0
	_f.s.flap_pos = 0.0
	FlightModel.trim_level(_f.s, speed, _f.fm)
	_f.s.throttle = throttle
	var n: float = _f.fm.idle_n + (1.0 - _f.fm.idle_n) * throttle
	_f.s.eng_n = [n, n]
	_f.aim_dir = fwd.normalized()


var _hit_seen: float = -1.0
var _credit_ok: bool = false


func _client_tick(delta: float) -> void:
	var map: MapRoot = get_tree().current_scene as MapRoot
	if _step != "lobby" and not Net.is_online():
		_fail("lost the connection during '%s'" % _step)
		_finish()
		return
	var me: Player = map.player if map != null else null
	match _step:
		"lobby":
			if map != null and map.session != null and map.session.begun and me != null:
				GameState.god_mode = true
				_goto("settle")
			elif _step_t > 90.0:
				_fail("never got into the match")
				_finish()
		"settle":
			if _step_t > 3.0:
				var af: Ho229Airframe = _ready_airframe(map)
				if af == null:
					_fail("no Ho 229 on the client's Map 0")
					_client_finish()
					return
				me.global_position = af.global_position + af.global_basis.x * -6.0 + Vector3.UP * 0.2
				JetFlight.begin(me, af)
				_goto("board")
		"board":
			if me.carry is JetFlight:
				_f = me.carry as JetFlight
				_f.demons_enabled = true
				_f._dc = (_f._dc as Dictionary).duplicate()
				_f._dc["first_after_s"] = 99999.0   # (no wave of its own: the smoke puts two up)
				_f.assist = true
				_f.s.assist = true
				_place_jet(JET_POS, Vector3(0, 0, -1), 85.0, 0.7)
				_f.input_override = {"throttle_set": 0.7, "aim": Vector3(0, 0, -1)}
				var d1: Nachtmahr = _f.spawn_demon(JET_POS + Vector3(60, 20, -260))
				var d2: Nachtmahr = _f.spawn_demon(JET_POS + Vector3(-80, 40, -300))
				for d: Nachtmahr in [d1, d2]:
					d.manual = true
					d.vel = Vector3(0, 0, -60)   # (they hold their line: no hunting, the smoke tests the mirror)
					_mine.append(d)
				_notes.append("boarded through the host in %.2f s; demons %s, %s" % [_step_t, d1.name, d2.name])
				_goto("fly")
			elif _step_t > 10.0:
				_fail("the host never let the client fly (net_by_start)")
				_client_finish()
		"fly":
			if not is_instance_valid(_f) or _f.phase != JetFlight.Phase.AIR:
				_fail("the flight ended early")
				_client_finish()
				return
			_f.input_override = {"throttle_set": 0.7, "aim": Vector3(0, 0, -1)}
			for d: Nachtmahr in _mine:
				if is_instance_valid(d) and d.is_alive():
					d.global_position += d.vel * delta   # (manual: moved by hand; its snapshots carry the velocity)
			if _step_t > 1.0 and not _client_up_sent:
				_client_up_sent = true
				var pos: Dictionary = {}
				for d: Nachtmahr in _mine:
					pos[String(d.name)] = d.global_position
				_qa_send("up", {"positions": pos})
			if _host_shot and _hit_seen < 0.0:
				var dead: int = 0
				for d: Nachtmahr in _mine:
					if not d.is_alive():
						dead += 1
						_credit_ok = _credit_ok or d.last_hit_by == 1
				if dead >= 1:
					_hit_seen = _step_t
					_notes.append("the host's hit killed one of the client's demons (credited to pid %s)" % ("1 (the host)" if _credit_ok else "someone else"))
					if not _credit_ok:
						_fail("the kill was not credited to the host's player")
			if _step_t > 40.0:
				_fail("the host's hit never arrived (shot %s)" % str(_host_shot))
				_client_finish()
		"wait_host":
			if _host_ok or _step_t > 8.0:
				_f._clear_demons()
				_goto("cleared")
		"cleared":
			if _step_t > 4.0:
				_client_finish()


var _client_up_sent: bool = false
var _host_ok: bool = false


func _client_finish() -> void:
	if _done:
		return
	_qa_send("result", {"pass": _fails.is_empty(), "fails": Array(_fails), "notes": Array(_notes)})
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
	_log("got '%s'" % what)
	if _role == "host":
		match what:
			"up":
				_positions = data.get("positions", {})
				_client_up = true
			"result":
				_client_result = data
	else:
		match what:
			"shot":
				_host_shot = true
			"host_ok":
				_host_ok = true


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
		if _step == "fly" and _hit_seen >= 0.0:
			_goto("wait_host")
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
		var f: FileAccess = FileAccess.open("user://_qa_jetdemons_client.log", FileAccess.READ)
		if f != null:
			print("[jet_demons] --- client log ---")
			print(f.get_as_text())
			f.close()
	for n: String in _notes:
		print("[jet_demons] " + n)
	for f2: String in _fails:
		print("[jet_demons] FAIL: " + f2)
	print("[jet_demons] RESULT: %s" % ("PASS" if ok else "FAIL"))
	Net.leave("")
	get_tree().quit(0 if ok else 1)
