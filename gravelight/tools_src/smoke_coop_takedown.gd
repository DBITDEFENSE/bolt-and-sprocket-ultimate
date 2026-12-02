extends Node
## T-362 (UPDATE 27 section 2): the two-peer online smoke of takedowns. Runs as the HOST, starts a second headless
## Godot as the CLIENT on 127.0.0.1 (smoke_coop_shield's way) and both play a scripted match on Map 0:
##   1. the client presses the takedown key (an InputEventAction) on a staggered zombie the host put in front of it:
##      the host kills it and pays the client; both see the move (the host: the client's look on its puppet; the
##      client: its own first-person hands)
##   2. two players on one body: the host's own player and the client press on the same staggered zombie in the same
##      tick; the host's press reaches the rules first (the host's try_start, the call the key makes, run on an RPC the
##      client sends in the tick its own key is read, just ahead of its request on the same ordered channel): the host's
##      player gets it, the client's own move had started and is refused, and its press falls through to the knife
##   3. a late join mid-move: the host's own player starts a move; the client forgets the look (as a peer that never
##      saw the start) and the host resyncs it (what a late joiner gets): the look plays again on the client
## Each side reports; the host prints RESULT PASS/FAIL and exits 0 only if both passed.
## Usage: godot --headless --audio-driver Dummy --path . res://gravelight/tools_src/smoke_coop_takedown.tscn

const MAP: String = "res://gravelight/maps/map00_crossroads/map00.tscn"
const SCENE: String = "res://gravelight/tools_src/smoke_coop_takedown.tscn"
const HOST_TIMEOUT: float = 200.0
const CLIENT_TIMEOUT: float = 180.0
const CPID: int = 2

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
var _ids: Dictionary = {}
var _zs: Dictionary = {}          # host: name -> Zombie
var _scrip0: int = 0
var _host_saw_start: bool = false
var _host_saw_look: bool = false
var _client_saw_hands: bool = false
var _client_refused: bool = false
var _client_knife: bool = false
var _late_t: float = -1.0


func _ready() -> void:
	if get_parent() != get_tree().root or name != "CoopTakedownSmoke":
		var d: Node = (load("res://gravelight/tools_src/smoke_coop_takedown.gd") as GDScript).new() as Node
		d.name = "CoopTakedownSmoke"
		get_tree().root.add_child.call_deferred(d)
		queue_free.call_deferred()
		set_physics_process(false)
		return
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--role="):
			_role = a.get_slice("=", 1)
		elif a.begins_with("--port="):
			_port = int(a.get_slice("=", 1))
	ProfileSave.path = "user://_qa_cooptd_%s.json" % _role
	ProfileSave.profile = ProfileSave.new_profile()
	GLSettings.values["takedowns"] = "on"
	GLSettings.values["takedown_camera"] = "first_person"
	GLSettings.values["classic_rules"] = false
	GLSettings.values["bots"] = 0
	GLSettings.apply_input_defaults(GLData.table("input_defaults"))
	_log_path = "user://_qa_cooptd_%s.log" % _role
	var f: FileAccess = FileAccess.open(_log_path, FileAccess.WRITE)
	if f != null:
		f.close()
	GLBus.takedown_started.connect(_on_started)
	if _role == "host":
		_start_host()
	else:
		_start_client()


func _log(msg: String) -> void:
	var line: String = "[coop_takedown:%s] %s" % [_role, msg]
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


func _on_started(pid: int, _z: Node, mv: StringName) -> void:
	_log("takedown_started pid %d %s" % [pid, mv])
	if _role == "host" and pid == CPID:
		_host_saw_start = true


func _press(down: bool) -> void:
	var ev: InputEventAction = InputEventAction.new()
	ev.action = &"takedown"
	ev.pressed = down
	Input.parse_input_event(ev)   # (the player reads it on the next tick)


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
		SCENE, "--", "--role=client", "--port=%d" % _port]
	_child_pid = OS.create_process(OS.get_executable_path(), args)
	if _child_pid <= 0:
		_fail("couldn't start the client process")
		_finish()
		return
	_log("hosting on 127.0.0.1:%d, client process %d" % [_port, _child_pid])


func _map() -> MapRoot:
	return get_tree().current_scene as MapRoot


func _client_body() -> Player:
	var map: MapRoot = _map()
	return map.session.players.get(CPID) as Player if map != null and map.session != null else null


func _host_tick(_delta: float) -> void:
	var map: MapRoot = _map()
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
				map.director.set_physics_process(false)   # no round spawns: the test places its own
				_goto("watch")
			elif _step_t > 90.0:
				_fail("the match never began on the host")
				_finish()
		"watch":
			var cb: Player = _client_body()
			if cb != null and TakedownAnim.look_of(cb) != null:
				_host_saw_look = true
			for n: String in _zs.keys():
				var zk: Zombie = _zs[n]
				if is_instance_valid(zk) and zk.is_active() and (zk.state == Zombie.State.CHASE or zk.state == Zombie.State.ATTACK):
					_hold_still(zk)
			for z: Zombie in map.director.active_zombies():
				if not _zs.values().has(z):
					z.kill_silently()
			if _late_t >= 0.0:
				_late_t += _delta
				if _late_t >= 0.2:
					_late_t = -1.0
					map.session.resync_peer(CPID)   # what a late joiner gets, mid-move
					var st: Takedowns.State = Takedowns.state(map.player)
					_notes.append("host: resynced the client mid-move (the host's move %s at k %.2f)" % [st.move_id, st.k])
					if not st.active:
						_fail("host: the host's move was already over at the resync")
					_qa_send("late_resynced", {})
			if not _client_result.is_empty():
				_host_report()
			elif _step_t > 160.0:
				_fail("no result from the client")
				_finish()


## The test's zombies on the navmesh in front of the client: a (the client's takedown), b (the contested body), c
## (the host's own move for the late join), all standing in a long stagger with a lot of health.
func _host_place(data: Dictionary) -> void:
	var map: MapRoot = _map()
	var pos: Vector3 = data["pos"]
	var fwd: Vector3 = data["fwd"]
	var side: Vector3 = fwd.cross(Vector3.UP).normalized()
	var nav: RID = map.get_world_3d().navigation_map
	var before: Array = map.director.active_zombies().duplicate()
	map.director.debug_spawn(6)
	var fresh: Array = []
	for z: Zombie in map.director.active_zombies():
		if not before.has(z):
			fresh.append(z)
	if fresh.size() < 3:
		_fail("the host spawned %d zombies (need 3)" % fresh.size())
		return
	var spots: Dictionary = {"a": pos + fwd * 1.2, "b": pos + side * 3.5 + fwd * 1.2, "c": pos - side * 3.5 + fwd * 1.2}
	var names: Array = ["a", "b", "c"]
	for i: int in fresh.size():
		var z: Zombie = fresh[i]
		if i >= 3:
			z.kill_silently()
			continue
		z.global_position = NavigationServer3D.map_get_closest_point(nav, spots[names[i]]) + Vector3.UP * 0.05
		z.max_hp = 9999.0
		z.hp = 9999.0
		_hold_still(z)
		_zs[names[i]] = z
		_ids[names[i]] = z.net_id
	_scrip0 = Economy.get_scrip(CPID)
	_qa_send("ids", _ids)


func _hold_still(z: Zombie) -> void:
	z._react_clip = str(GLData.table("anim")["clips"]["react"]["stagger"])   # (a named clip keeps the length given)
	z._react_len = 60.0
	z._enter(Zombie.State.STAGGER)


func _face(me: Node3D, z: Node3D) -> void:
	var d: Vector3 = z.global_position - me.global_position
	d.y = 0.0
	if d.length_squared() > 0.0001:
		me.rotation.y = atan2(-d.x, -d.z)


## The host's own player beside `z`, facing it, `dist` m away along `from_dir`.
func _host_stand(z: Zombie, from_dir: Vector3, dist: float) -> void:
	var hp: Player = _map().player
	var at: Vector3 = z.global_position + from_dir.normalized() * dist
	at.y = z.global_position.y + 0.05
	hp.global_position = at
	hp.velocity = Vector3.ZERO
	_face(hp, z)
	Takedowns.reset(hp)


func _host_check(what: String, data: Dictionary) -> void:
	var a: Zombie = _zs.get("a") as Zombie
	match what:
		"took_a":
			var dead: bool = a == null or not a.is_active() or a.state == Zombie.State.DEAD
			var paid: int = Economy.get_scrip(CPID) - _scrip0
			_notes.append("host: the client's takedown: zombie a %s, paid %d, the host saw the start %s and the look %s" % ["dead" if dead else Zombie.State.keys()[a.state], paid, _host_saw_start, _host_saw_look])
			if not dead:
				_fail("host: the client's takedown did not kill the zombie")
			if paid <= 0:
				_fail("host: the client's takedown paid nothing on the host")
			if not _host_saw_start or not _host_saw_look:
				_fail("host: the host never showed the client's move (start %s, look %s)" % [_host_saw_start, _host_saw_look])
		"contest":
			# the client sends this just before its own key press, on the same ordered channel: the host's own player
			# presses now (try_start, the call the takedown key makes)
			var b: Zombie = _zs.get("b") as Zombie
			var cpos: Vector3 = data["client_pos"]
			var away: Vector3 = b.global_position - cpos
			away.y = 0.0
			_host_stand(b, away, 1.1)
			var got: bool = Takedowns.try_start(_map().player)
			_notes.append("host: the host's own press on the contested body: %s (taken by pid %d)" % ["got it" if got else "refused", b.taken_by_pid])
			if not got:
				_fail("host: the host's own press on the contested body failed")
		"contest_after":
			var b2: Zombie = _zs.get("b") as Zombie
			var hs: Takedowns.State = Takedowns.state(_map().player)
			_notes.append("host: after the contest: b %s, the host's move %s" % [Zombie.State.keys()[b2.state] if b2.is_active() else "gone", hs.move_id])
			var cb: Player = _client_body()
			if cb != null and Takedowns.state(cb).active and Takedowns.state(cb).target == b2:
				_fail("host: the client also holds the contested body")
		"late":
			var c: Zombie = _zs.get("c") as Zombie
			var cb2: Player = _client_body()
			var away2: Vector3 = (_map().player.global_position - c.global_position)
			away2.y = 0.0
			if away2.length_squared() < 0.01:
				away2 = Vector3.BACK
			_host_stand(c, away2, 1.1)
			var ok: bool = Takedowns.try_start(_map().player)
			_notes.append("host: the host's own move for the late join: %s (client at %.1f m)" % [ok, cb2.global_position.distance_to(c.global_position) if cb2 else -1.0])
			if not ok:
				_fail("host: the host's own move did not start")
				_qa_send("late_resynced", {})
				return
			_qa_send("late_started", {})
		"late_forgot":
			_late_t = 0.0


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


func _host_puppet(map: MapRoot) -> Player:
	for k: Variant in map.session.players.keys():
		if int(k) != CPID:
			return map.session.players[k] as Player
	return null


func _client_tick(_delta: float) -> void:
	var map: MapRoot = _map()
	if _step != "lobby" and not Net.is_online():
		_fail("lost the connection during '%s'" % _step)
		_finish()
		return
	var me: Player = map.player if map != null else null
	if me != null and me.weapons != null and me.weapons.td_item != &"":
		_client_saw_hands = true
	match _step:
		"lobby":
			if map != null and map.session != null and map.session.begun and me != null:
				GameState.god_mode = true
				_goto("settle")
			elif _step_t > 90.0:
				_fail("never got into the match")
				_finish()
		"settle":
			if _step_t > 1.5:
				var fwd: Vector3 = -me.global_basis.z
				fwd.y = 0.0
				_qa_send("place", {"pos": me.global_position, "fwd": fwd.normalized()})
				_goto("wait_ids")
		"wait_ids":
			if _ids.size() >= 3 and _step_t > 1.0:
				_goto("take_a")
			elif _step_t > 10.0:
				_fail("the host never placed the zombies")
				_client_finish()
		# ---- 1. the client's own takedown
		"take_a":
			var a: Zombie = map.session.zombie_by_net_id(int(_ids["a"]))
			if a == null:
				_fail("no puppet for zombie a")
				_client_finish()
				return
			_face(me, a)
			me.set_look_pitch(-0.25)
			if a.state != Zombie.State.STAGGER:
				if _step_t > 3.0:
					_fail("the puppet never showed the stagger (state %d)" % a.state)
					_client_finish()
				return
			if _step_t < 0.5:
				return
			_press(true)
			_goto("take_a_release")
		"take_a_release":
			if _step_t > 0.05:
				_press(false)
				_goto("take_a_wait")
		"take_a_wait":
			var st: Takedowns.State = Takedowns.state(me)
			var a2: Zombie = map.session.zombie_by_net_id(int(_ids["a"]))
			var gone: bool = a2 == null or not a2.is_active() or a2.state == Zombie.State.DEAD
			if gone and not st.active and _step_t > 0.5:
				_notes.append("the takedown key took zombie a: the hands played %s, its puppet died" % _client_saw_hands)
				if not _client_saw_hands:
					_fail("the client's own first-person hands never played the move")
				_qa_send("check", {"what": "took_a"})
				_goto("contest")
			elif _step_t > 4.0:
				_fail("the client's takedown never finished (active %s, a %s)" % [st.active, Zombie.State.keys()[a2.state] if a2 != null else "none"])
				_qa_send("check", {"what": "took_a"})
				_goto("contest")
		# ---- 2. two players on one body
		"contest":
			var b: Zombie = map.session.zombie_by_net_id(int(_ids["b"]))
			if _step_t < 1.0:
				me.global_position = b.global_position + (me.global_position - b.global_position).normalized() * 1.1
				_face(me, b)
				Takedowns.reset(me)
				return
			_face(me, b)
			if b.state != Zombie.State.STAGGER or Takedowns.target_for(me) != b:
				if _step_t > 4.0:
					_fail("the contested body is not open here (state %s, open_reason %s, target %s)" % [Zombie.State.keys()[b.state], Takedowns.open_reason(b, me), Takedowns.target_for(me)])
					_goto("late")
				return
			# the race, made exact: the key goes in now and the player reads it next tick; next tick this node (it runs
			# before the player) first tells the host to press, so that message leaves ahead of the client's own request
			# while the client's move still starts before any answer can arrive (headless idle frames run uncapped: an
			# answer to a message sent a tick earlier would be back before the press)
			_press(true)
			_goto("contest_send")
		"contest_send":
			_qa_send("check", {"what": "contest", "client_pos": me.global_position})
			_goto("contest_release")
		"contest_release":
			if not _contest_logged:
				_contest_logged = true
				var stc: Takedowns.State = Takedowns.state(me)
				_log("contest: a tick later: the client's move %s active %s pending %s" % [stc.move_id, stc.active, stc.pending])
			if _step_t > 0.05:
				_press(false)
				_goto("contest_wait")
		"contest_wait":
			var st2: Takedowns.State = Takedowns.state(me)
			var b2: Zombie = map.session.zombie_by_net_id(int(_ids["b"]))
			if st2.active and st2.target == b2:
				_client_refused = false
			if (me.weapons.get(&"_melee_t") as float) > 0.0:
				_client_knife = true
			if _step_t > 1.6:
				_client_refused = not (st2.active and st2.target == b2)
				_notes.append("the contested body: the client's move %s, refused %s, its knife swung %s" % [st2.move_id, _client_refused, _client_knife])
				if not _client_refused:
					_fail("the client kept the contested body")
				if not _client_knife:
					_fail("the refused press did not fall through to the knife")
				_qa_send("check", {"what": "contest_after"})
				_goto("late")
		# ---- 3. a late join mid-move
		"late":
			if _step_t < 1.0:
				return
			_qa_send("check", {"what": "late"})
			_goto("late_wait_start")
		"late_wait_start":
			if _late_started:
				var hp: Player = _host_puppet(map)
				var lk: TakedownAnim.Look = TakedownAnim.look_of(hp)
				_notes.append("the host's move started here too: look %s" % (lk != null))
				if lk != null:
					TakedownAnim._release(hp, lk, true)   # forget it: a peer that never saw the start
				if TakedownAnim.look_of(hp) != null:
					_fail("the look could not be forgotten for the late-join check")
				_qa_send("check", {"what": "late_forgot"})
				_goto("late_wait_resync")
			elif _step_t > 4.0:
				_fail("the host's move never reached the client")
				_client_finish()
		"late_wait_resync":
			var hp2: Player = _host_puppet(map)
			if _late_resynced and TakedownAnim.look_of(hp2) != null:
				var c: Zombie = map.session.zombie_by_net_id(int(_ids["c"]))
				_notes.append("after the resync the host's move plays here again (body %s)" % (Zombie.State.keys()[c.state] if c != null else "none"))
				_client_finish()
			elif _late_resynced and _step_t > 1.5:
				_fail("a late joiner's resync did not show the host's running move")
				_client_finish()
			elif _step_t > 6.0:
				_fail("no resync from the host")
				_client_finish()


var _late_started: bool = false
var _contest_logged: bool = false
var _late_resynced: bool = false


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
			"place":
				_host_place(data)
			"check":
				_host_check(str(data.get("what", "")), data)
			"result":
				_client_result = data
	else:
		match what:
			"ids":
				_ids = data
			"late_started":
				_late_started = true
			"late_resynced":
				_late_resynced = true


func _physics_process(delta: float) -> void:
	if _done:
		return
	_t += delta
	_step_t += delta
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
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
		var f: FileAccess = FileAccess.open("user://_qa_cooptd_client.log", FileAccess.READ)
		if f != null:
			print("[coop_takedown] --- client log ---")
			print(f.get_as_text())
			f.close()
	for n: String in _notes:
		print("[coop_takedown] " + n)
	for f2: String in _fails:
		print("[coop_takedown] FAIL: " + f2)
	print("[coop_takedown] RESULT: %s" % ("PASS" if ok else "FAIL"))
	Net.leave("")
	get_tree().quit(0 if ok else 1)
