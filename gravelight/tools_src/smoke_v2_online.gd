extends Node
## UPDATE 27 section 7 (T-367): the two-peer online smoke of the Wiederkehr rocket. Runs as the HOST, starts a second
## headless Godot as the CLIENT on 127.0.0.1 (smoke_jet_weapons_online's way) and both play on Map 0:
##   1. the host starts a launch (the console's); every peer plays the same table from its own clock (the quick timeline)
##   2. the client boards the Ho 229 (the host validates the start), flies at the rocket as it lifts off and fires the
##      cannon: the client's copy of the rocket is a remote jet_target, so each round that hits goes to the host
##      (net_by_target_hit), which holds the health and decides
##   3. the host destroys it: the host awards the free tonic to the CLIENT (pid 2), pays assists, and every peer sees it
##      shot down (net_intercepted)
##   4. the host lets a second launch get away: the strike is announced on a zone, begins and ends, on both peers
## Each side checks what it sees; the host prints RESULT PASS/FAIL and exits 0 only if both passed.
## Usage: godot --headless --audio-driver Dummy --path . res://gravelight/tools_src/smoke_v2_online.tscn

const MAP: String = "res://gravelight/maps/map00_crossroads/map00.tscn"
const HOST_TIMEOUT: float = 300.0
const CLIENT_TIMEOUT: float = 280.0
const QUICK: Dictionary = {"delay": 1.0, "arm_down_at": 1.0, "arm_down_seconds": 2.0, "count_at": 4.0, "ignite_at": 14.0, "main_at": 15.0,
	"liftoff_at": 16.0, "gone_after": 22.0, "rearm_delay": 1.0, "erect_seconds": 3.0}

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
var _rl: RocketLaunch = null
var _f: JetFlight = null              # client
var _pilot: JetTestPilot = null
var _first_fire_t: float = -1.0
var _placed: bool = false
var _firing: bool = false
var _sight_frames: int = 0
var _missiles_fired: int = 0
var _flags: Dictionary = {}           # host: what it told the client / what the client told it
var _host_checked: bool = false
var _host_strike_ready: bool = false


func _ready() -> void:
	if get_parent() != get_tree().root or name != "V2OnlineSmoke":
		var d: Node = (load("res://gravelight/tools_src/smoke_v2_online.gd") as GDScript).new() as Node
		d.name = "V2OnlineSmoke"
		get_tree().root.add_child.call_deferred(d)
		queue_free.call_deferred()
		set_physics_process(false)
		return
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--role="):
			_role = a.get_slice("=", 1)
		elif a.begins_with("--port="):
			_port = int(a.get_slice("=", 1))
	ProfileSave.path = "user://_qa_v2online_%s.json" % _role
	ProfileSave.profile = ProfileSave.new_profile()
	GLSettings.values["jet_assist_level"] = "assisted"
	_log_path = "user://_qa_v2online_%s.log" % _role
	var f: FileAccess = FileAccess.open(_log_path, FileAccess.WRITE)
	if f != null:
		f.close()
	if _role == "host":
		_start_host()
	else:
		_start_client()


func _log(msg: String) -> void:
	var line: String = "[v2_online:%s] %s" % [_role, msg]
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


func _ready_site(map: Node) -> RocketLaunch:
	var af: Ho229Airframe = map.get_node_or_null("Gameplay/Ho229") as Ho229Airframe
	var rl: RocketLaunch = map.find_child("RocketLaunch", true, false) as RocketLaunch
	if af == null or rl == null:
		return null
	for zn: StringName in [&"YARD", &"GROUNDS", &"STABLE", &"FORSTWEG", &"STELLUNG", &"SCHNEISE", &"FLUGFELD", &"HALLE_EINS", &"HALLE_ZWEI"]:
		GameState.open_zone(zn)
	for pid: StringName in Ho229Airframe.PARTS:
		af.install(pid, true)
	var hub: JetHub = JetHub.find(get_tree())
	if hub != null:
		hub.set_turnaround(af, 0.0)
	rl.cfg = rl.cfg.duplicate(true)
	rl.cfg.merge(QUICK, true)
	return rl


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
		"res://gravelight/tools_src/smoke_v2_online.tscn", "--", "--role=client", "--port=%d" % _port]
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
				_rl = _ready_site(map)
				if _rl == null or JetHub.find(get_tree()) == null:
					_fail("host: no rocket site, JetHub or Ho 229 on Map 0")
					_finish()
					return
				_log("the site is up: %s" % _rl.get_path())
				_goto("wait_client")
		"wait_client":
			if _step_t > 1.0 and _step_t < 1.2:
				_qa_send("site", {})
			if _flags.get("go", false):
				_rl.begin_launch(false)
				_log("the launch begins: window %.0f s" % _rl.window)
				_goto("flight")
			elif _step_t > 60.0:
				_fail("the client never got ready")
				_finish()
		"flight":
			if _rl.intercepts >= 1:
				_host_check_down()
				_goto("miss")
			elif _rl.phase == RocketLaunch.Phase.GONE:
				_fail("host: the rocket got away from the client's guns (window %.0f s; the rocket has %.0f / %.0f health, damagers %s)" % [_rl.window, _rl.target.hp, _rl.target.max_hp, str(_rl.target.damagers)])
				_qa_send("host_checked", {})
				_goto("miss")
			elif _step_t > 100.0:
				_fail("host: no interception in 100 s")
				_finish()
		"miss":
			if _flags.get("client_down_seen", false) or _step_t > 12.0:
				if not _flags.get("client_down_seen", false):
					_fail("host: the client never reported the interception")
				_rl.misses = 0
				_rl._host_missed()
				_goto("strike_wait")
		"strike_wait":
			if _rl.strike_zone != &"":
				_notes.append("host: the strike is announced on %s" % String(_rl.strike_zone))
				_rl.strike_after = -1
				_rl._strike_begin()
				_goto("strike_on")
			elif _step_t > 15.0:
				_fail("host: no strike zone picked")
				_finish()
		"strike_on":
			if _step_t > 3.0:
				if not (_rl.strike != null and _rl.strike.active):
					_fail("host: its own cloud is not up")
				_qa_send("strike_check", {"zone": String(_rl.strike_zone)})
				_goto("strike_wait_client")
		"strike_wait_client":
			if _flags.get("strike_seen", false):
				_rl._strike_end()
				_goto("strike_end")
			elif _step_t > 20.0:
				_fail("host: the client never saw the cloud")
				_rl._strike_end()
				_goto("strike_end")
		"strike_end":
			if _step_t > 1.0 and _step_t < 1.2:
				_qa_send("strike_end_check", {})
			if not _client_result.is_empty():
				_host_report()
			elif _step_t > 40.0:
				_fail("no result from the client")
				_finish()


func _host_check_down() -> void:
	var lr: Dictionary = _rl.last_result
	_notes.append("host: shot down; result %s" % str(lr))
	if int(lr.get("pid", 0)) != 2:
		_fail("host: the kill is pid %d's, not the client's" % int(lr.get("pid", 0)))
	if PerkManager.owned(2).size() != 1:
		_fail("host: the client has %d tonics, not 1" % PerkManager.owned(2).size())
	if PerkManager.owned(1).size() != 0:
		_fail("host: the host got a tonic it did not earn")
	if str((lr.get("award", {}) as Dictionary).get("kind", "")) != "perk":
		_fail("host: the award is not a tonic: %s" % str(lr.get("award", {})))
	if _rl.sched_n != 0:
		_notes.append("host: (the console's launch does not use the schedule up; n=%d)" % _rl.sched_n)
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
			if _flags.get("site", false) and _step_t > 1.5:
				_rl = _ready_site(map)
				var af: Ho229Airframe = map.get_node_or_null("Gameplay/Ho229") as Ho229Airframe
				if _rl == null or af == null:
					_fail("no rocket site or Ho 229 on the client's Map 0")
					_client_finish()
					return
				var tgt: Node = _rl.get_node_or_null("V2Target")
				if tgt == null or not tgt.is_in_group(JetTargets.GROUP):
					_fail("the client's copy of the rocket is no jet_target at the same path")
				elif not bool(JetTargets.info(tgt).get("remote", false)):
					_fail("the client's copy is not remote (a hit would be applied here)")
				me.global_position = af.global_position + af.global_basis.x * -6.0 + Vector3.UP * 0.2
				JetFlight.begin(me, af)
				_goto("board")
			elif _step_t > 30.0:
				_fail("the host never told the client the site is up")
				_client_finish()
		"board":
			if me.carry is JetFlight:
				_f = me.carry as JetFlight
				_f.demons_enabled = false
				_f.assist = true
				_f.s.assist = true
				_notes.append("boarded through the host in %.2f s" % _step_t)
				_pilot = JetTestPilot.new(_f, false)
				_pilot.lead_deg = 40.0
				_qa_send("go", {})
				_goto("attack")
			elif _step_t > 10.0:
				_fail("the host never let the client fly (net_by_start)")
				_client_finish()
		"attack":
			if not is_instance_valid(_f) or _f.phase == JetFlight.Phase.DONE or (_placed and _f.phase != JetFlight.Phase.AIR):
				_fail("the flight ended during the attack")
				_client_finish()
				return
			_f.health = maxf(_f.health, 60.0)
			if _rl.shot_down:
				_f.input_override = _pilot.cruise(JetTestPilot.flat(_f.s.fwd()), _rl.global_position.y + 200.0, 80.0)
				_notes.append("the client sees the rocket shot down %.1f s after lift-off (first rounds at %.1f s)" % [_rl._lift_t, _first_fire_t])
				if _rl.rocket.visible:
					_fail("the rocket is still drawn after the host's kill")
				if _rl.target_mode() != &"off":
					_fail("the copy still counts as a target after the host's kill")
				_goto("perk_wait")
				return
			if _rl.phase == RocketLaunch.Phase.GONE:
				var gn: JetGunnery = _f.guns()
				_fail("the rocket got away before the host's kill reached this peer (%d frames in sight, %d rounds hit the copy, %d missile frames, jet %.0f m from the site)" % [_sight_frames, gn.hits_target, _missiles_fired, Vector2(_rl.global_position.x - _f.s.pos.x, _rl.global_position.z - _f.s.pos.z).length()])
				_goto("strike")
				return
			var inp: Dictionary
			if _rl._lift_t >= 0.0 and _rl.target_mode() == &"air":
				if not _placed:
					# it lifts: the pilot comes in from 650 m out, 150 m up, on the line to it (as smoke_v2_intercept's pass)
					_placed = true
					var site: Vector3 = _rl.global_position
					_place_jet(site + Vector3(650.0, 150.0, 0.0), Vector3(-1, -0.1, 0), 70.0, 0.5)
					_notes.append("the jet is placed 650 m out as the rocket lifts (%.1f s into it)" % _rl._lift_t)
				var aim_at: Vector3 = _rl.rocket_center() + _rl.rocket_velocity() * clampf((_rl.rocket_center() - _f.s.pos).length() / 620.0, 0.05, 1.0)
				var dist0: float = (aim_at - _f.s.pos).length()
				aim_at += Vector3.UP * (0.5 * 9.8 * pow(dist0 / 690.0, 2.0))   # (the rounds fall on their way)
				var to_t: Vector3 = aim_at - (_f.s.pos + _f.s.basis * Vector3(0, 1.4, 0))
				var d: float = to_t.length()
				var cone: float = maxf(deg_to_rad(1.6), atan(4.0 / maxf(1.0, d)))
				var in_sight: bool = _f.s.fwd().angle_to(to_t) < cone * (2.0 if _firing else 1.0) and d < 480.0
				_firing = in_sight
				if in_sight:
					_sight_frames += 1
					if _first_fire_t < 0.0:
						_first_fire_t = _rl._lift_t
				var w: JetWeapons = JetMods.find(_f, &"JetWeapons") as JetWeapons
				var extra: Dictionary = {"fire": in_sight, "airbrake_set": _f.s.speed > 52.0}
				if w != null and w.lock.locked:
					extra["missile"] = true   # (the lock on it takes twice as long as on a demon; an Irrlicht takes 1200)
					_missiles_fired += 1
				inp = _pilot.toward(to_t, 0.25 if d < 600.0 else 0.8, extra)
			else:
				inp = {"throttle_set": 0.0}   # (still on the ground, the table not yet lifting)
			_f.input_override = inp
			if _step_t > 80.0:
				_fail("no interception in 80 s on this peer")
				_goto("strike")
		"perk_wait":
			if PerkManager.owned(2).size() == 1:
				_notes.append("the client's snapshot carries its free tonic after %.1f s" % _step_t)
				_qa_send("down_seen", {})
				_goto("strike")
			elif _step_t > 10.0:
				_fail("the client never received its free tonic in the snapshot (%d owned)" % PerkManager.owned(2).size())
				_qa_send("down_seen", {})
				_goto("strike")
		"strike":
			if _flags.get("strike_check", false):
				if _rl.strike != null and _rl.strike.active and String(_rl.strike.zone_id) == str(_flags.get("strike_zone", "")):
					_notes.append("the client sees the cloud over %s" % _rl.strike.zone_id)
					_qa_send("strike_seen", {})
				else:
					_fail("the client's cloud is not over %s (active %s)" % [str(_flags.get("strike_zone", "")), str(_rl.strike.active if _rl.strike != null else false)])
					_qa_send("strike_seen", {})
				_goto("strike_wait_end")
			elif _step_t > 80.0:
				_fail("the host's strike never came")
				_client_finish()
		"strike_wait_end":
			if _flags.get("strike_end_check", false):
				var lifted: bool = _rl.strike == null or _rl.strike.ending or not _rl.strike.active
				if not lifted:
					_fail("the client's cloud did not start to lift with the host's strike_end")
				_client_finish()
			elif _step_t > 40.0:
				_fail("the host never ended the strike")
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
	if _role == "host":
		match what:
			"go":
				_flags["go"] = true
			"down_seen":
				_flags["client_down_seen"] = true
			"strike_seen":
				_flags["strike_seen"] = true
			"result":
				_client_result = data
	else:
		match what:
			"site":
				_flags["site"] = true
			"host_checked":
				_host_checked = true
			"strike_check":
				_flags["strike_check"] = true
				_flags["strike_zone"] = str(data.get("zone", ""))
			"strike_end_check":
				_flags["strike_end_check"] = true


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
		var f: FileAccess = FileAccess.open("user://_qa_v2online_client.log", FileAccess.READ)
		if f != null:
			print("[v2_online] --- client log ---")
			print(f.get_as_text())
			f.close()
	for n: String in _notes:
		print("[v2_online] " + n)
	for f2: String in _fails:
		print("[v2_online] FAIL: " + f2)
	print("[v2_online] RESULT: %s" % ("PASS" if ok else "FAIL"))
	Net.leave("")
	get_tree().quit(0 if ok else 1)
