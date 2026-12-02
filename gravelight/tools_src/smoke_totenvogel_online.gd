extends Node
## UPDATE 27 section 9 (T-369): the two-peer online smoke of the airship TOTENVOGEL. Runs as the HOST, starts a
## second headless Godot as the CLIENT on 127.0.0.1 (smoke_v2_online's way) and both play on Map 0:
##   1. the host calls the airship (the console's start); the client's copy is a puppet: the same parts at the same
##      paths, every one a REMOTE jet_target, the title card and the bar with its pips
##   2. the client boards the Ho 229 (the host validates the start) and hits a turret through JetTargets.hit: its own
##      copy does not apply it, the hit goes to the host (net_by_target_hit), which holds the health; the kill comes
##      back to the client (net_part_dead) and the pip goes out
##   3. the client flies at a second turret with the cannon: the rounds that hit its copy reach the host's health
##   4. the host jumps to the fall (phase 4); the client sees it; the client destroys the gondola (its hits through the
##      host): the air kill. The host awards the tier to both, the jet upgrade and the Archive log; the client sees the
##      ship down, the outcome, its own flight's upgrade (two more Irrlicht) and the log filed
## Each side checks what it sees; the host prints RESULT PASS/FAIL and exits 0 only if both passed.
## Usage: godot --headless --audio-driver Dummy --path . res://gravelight/tools_src/smoke_totenvogel_online.tscn

const MAP: String = "res://gravelight/maps/map00_crossroads/map00.tscn"
const R = preload("res://gravelight/enemies/totenvogel/totenvogel_rules.gd")
const HOST_TIMEOUT: float = 330.0
const CLIENT_TIMEOUT: float = 310.0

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
var _enc: TotenvogelEncounter = null
var _f: JetFlight = null
var _pilot: JetTestPilot = null
var _flags: Dictionary = {}
var _intel: Array[String] = []
var _miss0: int = 0
var _sent_hits: int = 0
var _placed: bool = false


func _ready() -> void:
	if get_parent() != get_tree().root or name != "TvOnlineSmoke":
		var d: Node = (load("res://gravelight/tools_src/smoke_totenvogel_online.gd") as GDScript).new() as Node
		d.name = "TvOnlineSmoke"
		get_tree().root.add_child.call_deferred(d)
		queue_free.call_deferred()
		set_physics_process(false)
		return
	seed(369)
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--role="):
			_role = a.get_slice("=", 1)
		elif a.begins_with("--port="):
			_port = int(a.get_slice("=", 1))
	ProfileSave.path = "user://_qa_tvonline_%s.json" % _role
	ProfileSave.profile = ProfileSave.new_profile()
	GLSettings.values["jet_assist_level"] = "easy"
	GLBus.intel_found.connect(func(id: StringName) -> void: _intel.append(String(id)))
	_log_path = "user://_qa_tvonline_%s.log" % _role
	var f: FileAccess = FileAccess.open(_log_path, FileAccess.WRITE)
	if f != null:
		f.close()
	if _role == "host":
		_start_host()
	else:
		_start_client()


func _log(msg: String) -> void:
	var line: String = "[tv_online:%s] %s" % [_role, msg]
	print(line)
	var f: FileAccess = FileAccess.open(_log_path, FileAccess.READ_WRITE)
	if f != null:
		f.seek_end()
		f.store_line(line)
		f.close()


func _fail(msg: String) -> void:
	_fails.append(msg)
	_log("FAIL: " + msg)


func _check(ok: bool, msg: String) -> void:
	if ok:
		_notes.append(msg)
		_log("ok: " + msg)
	else:
		_fail(msg)


func _goto(step: String) -> void:
	_log("step -> " + step)
	_step = step
	_step_t = 0.0


func _ready_field(map: Node) -> Ho229Airframe:
	var af: Ho229Airframe = map.get_node_or_null("Gameplay/Ho229") as Ho229Airframe
	if af == null:
		return null
	for zn: StringName in [&"YARD", &"GROUNDS", &"STABLE", &"FORSTWEG", &"STELLUNG", &"SCHNEISE", &"FLUGFELD", &"HALLE_EINS", &"HALLE_ZWEI"]:
		GameState.open_zone(zn)
	for pid: StringName in Ho229Airframe.PARTS:
		af.install(pid, true)
	var hub: JetHub = JetHub.find(get_tree())
	if hub != null:
		hub.set_turnaround(af, 0.0)
	return af


func _ship() -> TotenvogelShip:
	if _enc == null or not is_instance_valid(_enc):
		_enc = TotenvogelEncounter.find(get_tree())
	if _enc == null or _enc.ship == null or not is_instance_valid(_enc.ship):
		return null
	return _enc.ship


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
		"res://gravelight/tools_src/smoke_totenvogel_online.tscn", "--", "--role=client", "--port=%d" % _port]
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
			if map != null and map.session != null and map.session.begun and RoundManager.state == RoundManager.State.ROUND:
				GameState.god_mode = true
				RoundManager.set_hold(&"smoke_tv_online", true)
				RoundManager.to_spawn = 0
				map.director.kill_all(true)
				map.director.set_physics_process(false)
				if _ready_field(map) == null or JetHub.find(get_tree()) == null:
					_fail("host: no JetHub or Ho 229 on Map 0")
					_finish()
					return
				GameState.set_flag(&"ho229_flown", true)
				_enc = TotenvogelEncounter.find(get_tree())
				if _enc == null:
					_fail("host: no TotenvogelEncounter on Map 0")
					_finish()
					return
				_log(GLConsole.run("totenvogel start"))
				_goto("coming")
			elif _step_t > 90.0:
				_fail("host: the match never reached a round (state %d)" % RoundManager.state)
				_finish()
		"coming":
			var s: TotenvogelShip = _ship()
			if s != null and _step_t > 6.0:
				_check(not s.puppet and s.parts.size() == 16, "host: the ship is up, owned here, 16 parts")
				_qa_send("ship", {})
				_goto("turret_hit")
			elif _step_t > 20.0:
				_fail("host: the airship never came")
				_finish()
		"turret_hit":
			var s2: TotenvogelShip = _ship()
			var p0: TotenvogelPart = s2.part_of(&"flak", 0)
			if p0.dead:
				_check(p0.damagers.has(2), "host: the client's hit on Flak_0 came through the hub and killed it here (damagers %s)" % str(p0.damagers))
				_qa_send("turret_dead", {})
				_goto("cannon")
			elif _step_t > 60.0:
				_fail("host: Flak_0 never died from the client's hits (hp %.0f / %.0f, damagers %s)" % [p0.hp, p0.max_hp, str(p0.damagers)])
				_qa_send("turret_dead", {})
				_goto("cannon")
		"cannon":
			var s3: TotenvogelShip = _ship()
			var p1: TotenvogelPart = s3.part_of(&"flak", 1)
			if float(p1.damagers.get(2, 0.0)) > 0.0 and _flags.get("cannon_done", false):
				_check(true, "host: the client's cannon rounds reached Flak_1's health here (%.0f damage, %d hits)" % [float(p1.damagers.get(2, 0.0)), p1.hits])
				_goto("fall")
			elif _flags.get("cannon_done", false) and _step_t > 3.0:
				_fail("host: none of the client's cannon rounds reached Flak_1 (hp %.0f / %.0f)" % [p1.hp, p1.max_hp])
				_goto("fall")
			elif _step_t > 120.0:
				_fail("host: the client never finished its cannon pass")
				_goto("fall")
		"fall":
			if _step_t > 0.5 and not _flags.get("jumped", false):
				_flags["jumped"] = true
				_enc.jump_to_phase(4)
				_check(_ship().phase == R.FALL, "host: phase 4, the fall")
				_qa_send("fall", {})
			if _enc.outcome != &"":
				_check(_enc.outcome == &"air" and _ship().air_kill, "host: the client's gondola kill is the air kill (outcome '%s')" % _enc.outcome)
				var g: TotenvogelPart = _ship().part_of(&"gondola", 0)
				_check(g.damagers.has(2), "host: the gondola's damage is the client's")
				_check(_enc.award_results.has(1) and _enc.award_results.has(2), "host: the tier award reached both players (%s)" % str(_enc.award_results))
				_check(bool(GameState.flags.get(&"totenvogel_upgrade", false)), "host: the jet upgrade flag is set")
				_check(_intel.has("ARC_TOTENVOGEL_LOG"), "host: the Archive log is filed here")
				_goto("finish_wait")
				_qa_send("finished", {})
			elif _step_t > 80.0:
				_fail("host: no air kill in 80 s of the fall (phase %d)" % _ship().phase)
				_qa_send("finished", {})
				_goto("finish_wait")
		"finish_wait":
			if not _client_result.is_empty():
				_host_report()
			elif _step_t > 40.0:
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


## Hits through JetTargets.hit (a remote part: its copy sends each to the host) until the host's kill arrives.
func _hit_until_dead(part: TotenvogelPart, kind: StringName) -> void:
	if part.dead or _sent_hits > 40 or Engine.get_physics_frames() % 10 != 0:
		return
	var me: Player = (get_tree().current_scene as MapRoot).player
	JetTargets.hit(part, 3000.0, me.player_id if me != null else 0, kind)
	_sent_hits += 1


func _client_tick(_delta: float) -> void:
	var map: MapRoot = get_tree().current_scene as MapRoot
	if _step != "lobby" and not Net.is_online():
		_fail("lost the connection during '%s'" % _step)
		_finish()
		return
	var me: Player = map.player if map != null else null
	if is_instance_valid(_f):
		_f.health = maxf(_f.health, 60.0)
	match _step:
		"lobby":
			if map != null and map.session != null and map.session.begun and me != null:
				GameState.god_mode = true
				_goto("settle")
			elif _step_t > 90.0:
				_fail("never got into the match")
				_finish()
		"settle":
			if _flags.get("ship", false) and _step_t > 1.0:
				var s: TotenvogelShip = _ship()
				if s == null:
					_fail("the client has no copy of the airship")
					_client_finish()
					return
				_check(s.puppet and s.parts.size() == 16, "the client's copy is a puppet with 16 parts")
				var p0: TotenvogelPart = s.part_of(&"flak", 0)
				_check(p0.is_in_group(JetTargets.GROUP) and bool(JetTargets.info(p0).get("remote", false)), "its turrets are REMOTE jet_targets (a hit is the host's to apply)")
				_check(_enc.hud != null and _enc.hud.has_bar("totenvogel") and _enc.hud.pips_of("totenvogel").size() == 6, "the client has the bar with six pips")
				var af: Ho229Airframe = _ready_field(map)
				me.global_position = af.global_position + af.global_basis.x * -6.0 + Vector3.UP * 0.2
				JetFlight.begin(me, af)
				_goto("board")
			elif _step_t > 40.0:
				_fail("the host never told the client the ship is up")
				_client_finish()
		"board":
			if me.carry is JetFlight:
				_f = me.carry as JetFlight
				_f.demons_enabled = false
				_pilot = JetTestPilot.new(_f, false, true)
				_pilot.lead_deg = 40.0
				var s: TotenvogelShip = _ship()
				_place_jet(s.global_position + Vector3(0, 120, 0) + s.global_basis.x * 700.0, -s.global_basis.x, 75.0, 0.6)
				_notes.append("boarded through the host in %.2f s" % _step_t)
				var w: JetWeapons = JetMods.find(_f, &"JetWeapons") as JetWeapons
				_miss0 = w.missiles if w != null else -1
				_goto("turret_hit")
			elif _step_t > 10.0:
				_fail("the host never let the client fly (net_by_start)")
				_client_finish()
		"turret_hit":
			var p0: TotenvogelPart = _ship().part_of(&"flak", 0)
			_f.input_override = _pilot.cruise(JetTestPilot.flat(_f.s.fwd()), 300.0, 75.0)
			if not _flags.get("self_hit", false):
				_flags["self_hit"] = true
				var hp0: float = p0.hp
				JetTargets.hit(p0, 50.0, me.player_id, &"cannon")
				_check(is_equal_approx(p0.hp, hp0), "the client's copy does not apply its own hit (hp %.0f -> %.0f)" % [hp0, p0.hp])
			_hit_until_dead(p0, &"cannon")
			if p0.dead and _flags.get("turret_dead", false):
				_check(not p0.is_alive() and _enc.hud.pips_of("totenvogel")[0] == 0, "the host's kill of Flak_0 reached the client, its pip is out")
				_goto("cannon")
			elif _step_t > 60.0:
				_fail("the host's kill of Flak_0 never reached the client (dead %s)" % str(p0.dead))
				_goto("cannon")
		"cannon":
			var s: TotenvogelShip = _ship()
			var p1: TotenvogelPart = s.part_of(&"flak", 1)
			var gn: JetGunnery = _f.guns()
			if not _placed:
				_placed = true
				var out: Vector3 = (p1.global_position - s.global_position)
				out.y = 0.0
				out = out.normalized() if out.length() > 0.1 else s.global_basis.x
				_place_jet(p1.global_position + out * 520.0 + Vector3.UP * 30.0, -out, 72.0, 0.4)
			var to_t: Vector3 = R.lead_point(_f.s.pos, p1.global_position, s.vel, 620.0) - (_f.s.pos + _f.s.basis * Vector3(0, 1.4, 0))
			var d: float = to_t.length()
			var ang: float = _f.s.fwd().angle_to(to_t)
			var fire: bool = d < 480.0 and ang < maxf(deg_to_rad(2.0), atan(5.0 / maxf(1.0, d)))
			_f.input_override = _pilot.toward(to_t.normalized(), 0.4, {"fire": fire, "airbrake_set": _f.s.speed > 60.0})
			if d < 140.0 or _step_t > 25.0 or p1.dead:
				_notes.append("the cannon pass: %d rounds hit the client's copy of the turrets" % gn.hits_target)
				_check(gn.hits_target > 0, "the client's cannon rounds hit its copy of a turret (%d)" % gn.hits_target)
				_qa_send("cannon_done", {})
				_goto("wait_fall")
		"wait_fall":
			_f.input_override = _pilot.cruise(JetTestPilot.flat(Vector3(12, 0, 20) - _f.s.pos), 300.0, 75.0)
			if _flags.get("fall", false) and _ship().phase == R.FALL:
				_check(true, "the client sees the fall (phase 4)")
				_sent_hits = 0
				_goto("gondola")
			elif _step_t > 100.0:
				_fail("the client never saw phase 4 (phase %d)" % _ship().phase)
				_client_finish()
		"gondola":
			var s: TotenvogelShip = _ship()
			var g: TotenvogelPart = s.part_of(&"gondola", 0)
			_f.input_override = _pilot.cruise(JetTestPilot.flat(Vector3(12, 0, 20) - _f.s.pos), 300.0, 75.0)
			_hit_until_dead(g, &"missile")
			if _flags.get("finished", false) and s.phase == R.DOWN:
				_check(s.air_kill and _enc.outcome == &"air", "the client sees the air kill (outcome '%s')" % _enc.outcome)
				var w: JetWeapons = JetMods.find(_f, &"JetWeapons") as JetWeapons
				_check(w != null and w.missiles == _miss0 + int((R.sec("rewards").get("jet_upgrade", {}) as Dictionary).get("missile_bonus", 2)), "the client's own flight took the jet upgrade (%d -> %d Irrlicht)" % [_miss0, w.missiles if w != null else -1])
				_check(_intel.has("ARC_TOTENVOGEL_LOG"), "the client filed the Archive log")
				_client_finish()
			elif _step_t > 90.0:
				_fail("the client never saw the air kill (phase %d, gondola dead %s, hits sent %d)" % [s.phase, str(g.dead), _sent_hits])
				_client_finish()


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
	if what == "result":
		_client_result = data
	else:
		_flags[what] = true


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
		var f: FileAccess = FileAccess.open("user://_qa_tvonline_client.log", FileAccess.READ)
		if f != null:
			print("[tv_online] --- client log ---")
			print(f.get_as_text())
			f.close()
	for n: String in _notes:
		print("[tv_online] " + n)
	for f2: String in _fails:
		print("[tv_online] FAIL: " + f2)
	print("[tv_online] RESULT: %s" % ("PASS" if ok else "FAIL"))
	Net.leave("")
	get_tree().quit(0 if ok else 1)
