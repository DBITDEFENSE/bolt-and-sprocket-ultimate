extends Node
## UPDATE 27 (T-365): the two-peer online smoke of the jet's missiles. Runs as the HOST, starts a second headless Godot
## as the CLIENT on 127.0.0.1 (smoke_coop's way) and both play on Map 0:
##   1. the host puts a Nachtmahr in the sky (its own: host-owned, simulated there) and tells the client
##   2. the client boards the Ho 229 (the host validates the start: net_by_start), the client's copy of the demon is a
##      remote jet_target of the same name (what a host-owned target is on a client)
##   3. the client locks it and fires an Irrlicht; the missile flies on the client, its ghost on the host (net_launch)
##   4. the missile bursts on the client: the hit on the remote target goes to the host (net_by_target_hit), which
##      kills its demon and tells every machine (net_target_killed); the client sees its copy go down
## Each side checks what it sees; the host prints RESULT PASS/FAIL and exits 0 only if both passed.
## Usage: godot --headless --audio-driver Dummy --path . res://gravelight/tools_src/smoke_jet_weapons_online.tscn

const MAP: String = "res://gravelight/maps/map00_crossroads/map00.tscn"
const DUMMY: String = "res://gravelight/tests/fixtures/jet_target_dummy.gd"
const HOST_TIMEOUT: float = 200.0
const CLIENT_TIMEOUT: float = 180.0
const DEMON_POS: Vector3 = Vector3(0.0, 320.0, -300.0)
const JET_POS: Vector3 = Vector3(0.0, 300.0, 250.0)
const DEMON_NAME: String = "SmokeDemon"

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
var _demon: Nachtmahr = null          # host
var _dummy: Node3D = null             # client
var _demon_up: bool = false           # client: the host has put it up
var _f: JetFlight = null              # client
var _pilot: JetTestPilot = null
var _fired_t: float = -1.0
var _lock_t: float = -1.0


func _ready() -> void:
	if get_parent() != get_tree().root or name != "JetWeaponsOnlineSmoke":
		var d: Node = (load("res://gravelight/tools_src/smoke_jet_weapons_online.gd") as GDScript).new() as Node
		d.name = "JetWeaponsOnlineSmoke"
		get_tree().root.add_child.call_deferred(d)
		queue_free.call_deferred()
		set_physics_process(false)
		return
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--role="):
			_role = a.get_slice("=", 1)
		elif a.begins_with("--port="):
			_port = int(a.get_slice("=", 1))
	ProfileSave.path = "user://_qa_jetonline_%s.json" % _role
	ProfileSave.profile = ProfileSave.new_profile()
	GLSettings.values["jet_assist_level"] = "assisted"
	_log_path = "user://_qa_jetonline_%s.log" % _role
	var f: FileAccess = FileAccess.open(_log_path, FileAccess.WRITE)
	if f != null:
		f.close()
	if _role == "host":
		_start_host()
	else:
		_start_client()


func _log(msg: String) -> void:
	var line: String = "[jet_online:%s] %s" % [_role, msg]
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
		"res://gravelight/tools_src/smoke_jet_weapons_online.tscn", "--", "--role=client", "--port=%d" % _port]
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
				var hub: JetHub = JetHub.find(get_tree())
				if hub == null or _ready_airframe(map) == null:
					_fail("host: no JetHub or Ho 229 on Map 0")
					_finish()
					return
				_demon = Nachtmahr.new()
				_demon.name = DEMON_NAME
				_demon.setup(null, GLData.table("jet").get("demons", {}), 1)
				_demon.manual = true   # (it hangs there: the test's target)
				hub.get_parent().add_child(_demon)
				_demon.global_position = DEMON_POS
				_log("the demon is up at %s (%s, %.0f hp)" % [DEMON_POS, hub.get_parent().get_path_to(_demon), _demon.hp])
				_goto("watch")
		"watch":
			if _step_t > 1.0 and _step_t < 1.2:
				_qa_send("demon", {"name": DEMON_NAME})
			if not _client_result.is_empty():
				_host_report()
			elif _step_t > 170.0:
				_fail("no result from the client")
				_finish()


func _host_check() -> void:
	var hub: JetHub = JetHub.find(get_tree())
	var dead: bool = _demon != null and is_instance_valid(_demon) and not _demon.is_alive()
	_notes.append("host: the demon %s (hit last by pid %d, %.0f hp left)" % ["is down" if dead else "still flies", _demon.last_hit_by if is_instance_valid(_demon) else -1, _demon.hp if is_instance_valid(_demon) else -1.0])
	if not dead:
		_fail("host: the client's missile did not kill the host's demon")
	elif _demon.last_hit_by != 2:
		_fail("host: the kill is pid %d's, not the client's" % _demon.last_hit_by)
	var g: JetMissiles = hub.ghosts() if hub != null else null
	_notes.append("host: ghost missiles launched %d, live %d" % [g.launched if g != null else -1, g.live() if g != null else -1])
	if g == null or g.launched < 1:
		_fail("host: no ghost of the client's missile (net_launch)")
	elif g.live() > 0:
		_fail("host: the ghost is still flying after the burst (net_by_burst)")
	if g != null and (g.target_hits > 0 or g.guided_hits > 0):
		_fail("host: the ghost hurt something (%d hits)" % g.target_hits)
	if hub == null or not hub.is_flying(2):
		_fail("host: the hub does not know the client's flight")
	_qa_send("host_checked", {})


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


func _client_tick(_delta: float) -> void:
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
			if _demon_up and _step_t > 1.5:
				var af: Ho229Airframe = _ready_airframe(map)
				if af == null:
					_fail("no Ho 229 on the client's Map 0")
					_client_finish()
					return
				me.global_position = af.global_position + af.global_basis.x * -6.0 + Vector3.UP * 0.2
				JetFlight.begin(me, af)
				_goto("board")
			elif _step_t > 30.0:
				_fail("the host never put the demon up")
				_client_finish()
		"board":
			if me.carry is JetFlight:
				_f = me.carry as JetFlight
				_f.demons_enabled = false
				_f.assist = true
				_f.s.assist = true
				_notes.append("boarded through the host in %.2f s" % _step_t)
				_place_jet(JET_POS, DEMON_POS - JET_POS, 85.0, 0.7)
				_dummy = (load(DUMMY) as GDScript).new() as Node3D
				_dummy.name = DEMON_NAME
				_dummy.set("remote", true)
				_dummy.set("radius", JetRules.shortest((GLData.table("jet").get("demons", {}) as Dictionary).get("hit_radius"), 2.4))
				_dummy.set("kind", &"demon")
				JetHub.find(get_tree()).get_parent().add_child(_dummy)
				_dummy.global_position = DEMON_POS
				_pilot = JetTestPilot.new(_f, false)
				_pilot.lead_deg = 60.0
				_goto("attack")
			elif _step_t > 10.0:
				_fail("the host never let the client fly (net_by_start)")
				_client_finish()
		"attack":
			if not is_instance_valid(_f) or _f.phase != JetFlight.Phase.AIR:
				_fail("the flight ended during the attack")
				_client_finish()
				return
			var w: JetWeapons = JetMods.find(_f, &"JetWeapons") as JetWeapons
			var extra: Dictionary = {}
			if w.lock.locked and _fired_t < 0.0:
				_lock_t = _step_t
				_fired_t = _step_t
				extra["missile"] = true
			var to_d: Vector3 = DEMON_POS - _f.s.pos
			_f.input_override = _pilot.toward(to_d if _fired_t < 0.0 else JetTestPilot.flat(_f.s.fwd()) + Vector3.UP * 0.2, 0.7, extra)
			if bool(_dummy.get("killed_remotely")):
				_notes.append("locked after %.2f s, the host's kill came back %.2f s after the launch" % [_lock_t, _step_t - _fired_t])
				_notes.append("missile: launched %d, guided hits %d, bursts %d; the copy took %d hits here (remote: none)" % [w.proj.launched, w.proj.guided_hits, w.proj.bursts, (_dummy.get("hits") as Array).size()])
				if w.guided_launches != 1:
					_fail("the launch was not guided (%d)" % w.guided_launches)
				if w.proj.guided_hits != 1:
					_fail("the missile did not burst on its target here (%d)" % w.proj.guided_hits)
				if not (_dummy.get("hits") as Array).is_empty():
					_fail("the remote copy was hurt locally")
				if JetTargets.alive(_dummy):
					_fail("the copy still counts as alive after the host's kill")
				_qa_send("check", {})
				_goto("wait_host")
			elif _step_t > 25.0:
				_fail("no kill from the host (locked %s, fired at %.2f s)" % [str(w.lock.locked), _fired_t])
				_qa_send("check", {})
				_goto("wait_host")
		"wait_host":
			if _host_checked or _step_t > 6.0:
				_client_finish()


var _host_checked: bool = false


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
			"check":
				_host_check()
			"result":
				_client_result = data
	else:
		match what:
			"demon":
				_demon_up = true
			"host_checked":
				_host_checked = true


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
		var f: FileAccess = FileAccess.open("user://_qa_jetonline_client.log", FileAccess.READ)
		if f != null:
			print("[jet_online] --- client log ---")
			print(f.get_as_text())
			f.close()
	for n: String in _notes:
		print("[jet_online] " + n)
	for f2: String in _fails:
		print("[jet_online] FAIL: " + f2)
	print("[jet_online] RESULT: %s" % ("PASS" if ok else "FAIL"))
	Net.leave("")
	get_tree().quit(0 if ok else 1)
