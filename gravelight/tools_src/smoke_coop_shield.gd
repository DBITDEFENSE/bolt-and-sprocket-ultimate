extends Node
## T-355 (UPDATE 25 section 6): the two-peer online smoke of the shove and the body shield. Runs as the HOST, starts
## a second headless Godot as the CLIENT on 127.0.0.1 (smoke_coop's way) and both play a scripted match on Map 0:
##   1. the client shoves a zombie the host put in front of it: the host decides (STAGGER, pushed back), both see it
##   2. the client grabs it while it staggers: the host holds it for pid 2 (State.HELD), the client's puppet is in its
##      own arm (CloseQuarters state, the pistol limit)
##   3. a zombie's hit on the client from the front lands on the shield on the host; the client sees its health drop
##   4. a resync (what a late joiner gets: the spawn event with the holder) keeps the body in the client's arm
##   5. the client throws it: the host knocks down the two zombies behind it; the client's hand is free
##   6. a refused grab: a staggered risen person (meta person, the host's knowledge) is not held
## Each side reports; the host prints RESULT PASS/FAIL and exits 0 only if both passed.
## Usage: godot --headless --audio-driver Dummy --path . res://gravelight/tools_src/smoke_coop_shield.tscn

const MAP: String = "res://gravelight/maps/map00_crossroads/map00.tscn"
const HOST_TIMEOUT: float = 200.0
const CLIENT_TIMEOUT: float = 180.0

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
var _a_from: Vector3 = Vector3.ZERO
var _was_held: bool = false


func _ready() -> void:
	if get_parent() != get_tree().root or name != "CoopShieldSmoke":
		var d: Node = (load("res://gravelight/tools_src/smoke_coop_shield.gd") as GDScript).new() as Node
		d.name = "CoopShieldSmoke"
		get_tree().root.add_child.call_deferred(d)
		queue_free.call_deferred()
		set_physics_process(false)
		return
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--role="):
			_role = a.get_slice("=", 1)
		elif a.begins_with("--port="):
			_port = int(a.get_slice("=", 1))
	ProfileSave.path = "user://_qa_coopshield_%s.json" % _role
	ProfileSave.profile = ProfileSave.new_profile()
	GLSettings.values["body_shield"] = "auto"
	GLSettings.values["classic_rules"] = false
	_log_path = "user://_qa_coopshield_%s.log" % _role
	var f: FileAccess = FileAccess.open(_log_path, FileAccess.WRITE)
	if f != null:
		f.close()
	if _role == "host":
		_start_host()
	else:
		_start_client()


func _log(msg: String) -> void:
	var line: String = "[coop_shield:%s] %s" % [_role, msg]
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
		"res://gravelight/tools_src/smoke_coop_shield.tscn", "--", "--role=client", "--port=%d" % _port]
	_child_pid = OS.create_process(OS.get_executable_path(), args)
	if _child_pid <= 0:
		_fail("couldn't start the client process")
		_finish()
		return
	_log("hosting on 127.0.0.1:%d, client process %d" % [_port, _child_pid])


func _client_body() -> Player:
	var map: MapRoot = get_tree().current_scene as MapRoot
	return map.session.players.get(2) as Player if map != null and map.session != null else null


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
				map.director.set_physics_process(false)   # no round spawns: the test places its own
				_goto("watch")
			elif _step_t > 90.0:
				_fail("the match never began on the host")
				_finish()
		"watch":
			var za: Zombie = _zs.get("a") as Zombie
			if za != null:
				if za.state == Zombie.State.HELD:
					_was_held = true
				elif _was_held:
					_was_held = false
					var cb: Player = _client_body()
					_log("a left HELD -> %s (holder alive %s away %s bot %s carry %s spect %s)" % [Zombie.State.keys()[za.state], cb.is_alive(), cb.away, cb.is_bot, cb.carry, cb.spectating])
			for n: String in _zs.keys():
				var zk: Zombie = _zs[n]
				if n != "a" and is_instance_valid(zk) and (zk.state == Zombie.State.CHASE or zk.state == Zombie.State.ATTACK):
					_hold_still(zk)   # only the test's own moves: nobody walks up and swings
			for z: Zombie in map.director.active_zombies():
				if not _zs.values().has(z):
					z.take_damage(99999.0, &"head", &"m1911", 1, &"bullet")
			if not _client_result.is_empty():
				_host_report()
			elif _step_t > 160.0:
				_fail("no result from the client")
				_finish()


## Zombies for the test, on the navmesh in front of the client: a (to shove and hold), c and d (behind it, on the
## throw's line), b (the hitter, beside a), e (a risen person, staggered: the refused grab).
func _host_place(data: Dictionary) -> void:
	var map: MapRoot = get_tree().current_scene as MapRoot
	var pos: Vector3 = data["pos"]
	var fwd: Vector3 = data["fwd"]
	var side: Vector3 = fwd.cross(Vector3.UP).normalized()
	var nav: RID = map.get_world_3d().navigation_map
	var before: Array = map.director.active_zombies().duplicate()
	map.director.debug_spawn(12)
	var fresh: Array = []
	for z: Zombie in map.director.active_zombies():
		if not before.has(z):
			fresh.append(z)
	if fresh.size() < 5:
		_fail("the host spawned %d zombies (need 5)" % fresh.size())
		return
	# a must be one that may be a shield (Map 0's villager kits never are): the first soldier / miner of the batch
	var ai: int = -1
	for i: int in fresh.size():
		if not (BodyShield.cfg()["shield_kits_excluded"] as Array).has((fresh[i] as Zombie).kit_name()):
			ai = i
			break
	if ai < 0:
		_fail("no zombie of a kit that may be a shield in the batch")
		return
	var order: Array = [fresh[ai]]
	for i2: int in fresh.size():
		if i2 != ai:
			order.append(fresh[i2])
	var spots: Dictionary = {"a": pos + fwd * 1.3, "b": pos + fwd * 1.0 + side * 1.4, "c": pos + fwd * 4.4, "d": pos + fwd * 5.2 - side * 0.2, "e": pos - side * 3.0}
	var names: Array = ["a", "b", "c", "d", "e"]
	for i: int in order.size():
		var z: Zombie = order[i]
		if i >= 5:
			z.kill_silently()
			continue
		z.global_position = NavigationServer3D.map_get_closest_point(nav, spots[names[i]]) + Vector3.UP * 0.05
		z.max_hp = 99999.0
		z.hp = 99999.0
		_hold_still(z)   # they stand still for the test (a long stagger); a is shoved from it
		_zs[names[i]] = z
		_ids[names[i]] = z.net_id
	(_zs["e"] as Zombie).set_meta("person", "qa_patron")   # host-side knowledge: the client cannot see it
	_a_from = (_zs["a"] as Zombie).global_position
	_qa_send("ids", _ids)


func _hold_still(z: Zombie) -> void:
	z._react_clip = str(GLData.table("anim")["clips"]["react"]["stagger"])   # (a named clip keeps the length given)
	z._react_len = 60.0
	z._enter(Zombie.State.STAGGER)


func _host_check(what: String) -> void:
	var cb: Player = _client_body()
	var a: Zombie = _zs.get("a") as Zombie
	match what:
		"shoved":
			if a == null or a.state != Zombie.State.STAGGER:
				_fail("host: the shoved zombie is not staggered (%s)" % (str(a.state) if a != null else "none"))
			var moved: float = Vector2(a.global_position.x - _a_from.x, a.global_position.z - _a_from.z).length()
			_notes.append("host: the client's shove moved it %.2f m (from %s to %s, client at %s)" % [moved, _a_from, a.global_position, cb.global_position])
			if moved < 1.0:
				_fail("host: the shove moved it %.2f m (want ~1.5)" % moved)
		"grabbed":
			if BodyShield.held_by(cb) != a or a.held_by_pid() != 2:
				_fail("host: the zombie is not held by pid 2 (state %d, holder %d)" % [a.state, a.held_by_pid()])
				return
			var hp0: float = a.shield_frac()
			cb.take_hit(50.0, _zs["b"] as Zombie)   # a swing from the front
			_notes.append("host: the hit on the client went to the shield (%.2f -> %.2f)" % [hp0, a.shield_frac()])
			if a.shield_frac() >= hp0:
				_fail("host: the shield took nothing")
			_qa_send("hit_done", {})
		"resync":
			(get_tree().current_scene as MapRoot).session.resync_peer(2)   # what a late joiner gets
			_qa_send("resync_done", {})
		"thrown":
			var downs: int = 0
			for n: String in ["c", "d"]:
				var z: Zombie = _zs[n]
				if z.state == Zombie.State.KNOCKDOWN or z.state == Zombie.State.GETUP:
					downs += 1
			_notes.append("host: the throw knocked down %d of 2 (a %s)" % [downs, Zombie.State.keys()[a.state]])
			if downs < 1:
				_fail("host: the thrown body knocked down nobody")
			if BodyShield.held_by(cb) != null:
				_fail("host: still held after the throw")
		"refused":
			if (_zs["e"] as Zombie).state == Zombie.State.HELD:
				_fail("host: the risen person was grabbed")
			else:
				_notes.append("host: the grab of a risen person was refused")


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


func _face(me: Player, z: Zombie) -> void:
	var d: Vector3 = z.global_position - me.global_position
	d.y = 0.0
	if d.length_squared() > 0.0001:
		me.rotation.y = atan2(-d.x, -d.z)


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
			if _step_t > 1.5:
				# face the most open way (the shove and the throw need room on Map 0's crowded square)
				var space: PhysicsDirectSpaceState3D = me.get_world_3d().direct_space_state
				var best_yaw: float = me.rotation.y
				var best_d: float = -1.0
				for i: int in 16:
					var yaw: float = TAU * float(i) / 16.0
					var dirv: Vector3 = Vector3(-sin(yaw), 0.0, -cos(yaw))
					var d: float = 10.0
					for hgt: float in [0.15, 0.5, 1.0]:   # (kerbs and steps too, not only walls)
						var from: Vector3 = me.global_position + Vector3.UP * hgt
						var hit: Dictionary = space.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + dirv * 10.0, 1, [me.get_rid()]))
						if not hit.is_empty():
							d = minf(d, from.distance_to(hit["position"] as Vector3))
					var fl: Dictionary = space.intersect_ray(PhysicsRayQueryParameters3D.create(me.global_position + dirv * 3.0 + Vector3.UP, me.global_position + dirv * 3.0 + Vector3.DOWN, 1))
					if fl.is_empty() or absf((fl["position"] as Vector3).y - me.global_position.y) > 0.15:
						d = minf(d, 2.0)   # not level ground 3 m out
					if d > best_d:
						best_d = d
						best_yaw = yaw
				me.rotation.y = best_yaw
				_notes.append("faced the open way: %.1f m clear" % best_d)
				var fwd: Vector3 = -me.global_basis.z
				fwd.y = 0.0
				_qa_send("place", {"pos": me.global_position, "fwd": fwd.normalized()})
				_goto("wait_ids")
		"wait_ids":
			if _ids.size() >= 5 and _step_t > 1.0:
				_goto("shove")
			elif _step_t > 10.0:
				_fail("the host never placed the zombies")
				_client_finish()
		"shove":
			var a: Zombie = map.session.zombie_by_net_id(int(_ids["a"]))
			if a == null:
				_fail("no puppet for the zombie to shove")
				_client_finish()
				return
			_face(me, a)
			var st: CloseQuarters.State = CloseQuarters.state_of(me)
			st.grab_at = st.clock   # (a is staggered for the test: this press must be a shove, not a grab)
			var got: StringName = CloseQuarters.press_local(me, st)
			_notes.append("pressed the shove key: %s (stamina %.2f)" % [got, me.stamina_seconds()])
			if got != &"shove":
				_fail("the press was %s, not a shove" % got)
			_goto("shove_wait")
		"shove_wait":
			if _step_t > 0.8:
				_qa_send("check", {"what": "shoved"})
				_goto("grab")
		"grab":
			var a2: Zombie = map.session.zombie_by_net_id(int(_ids["a"]))
			_face(me, a2)
			var st2: CloseQuarters.State = CloseQuarters.state_of(me)
			st2.grab_at = -1000.0
			if a2.state != Zombie.State.STAGGER:
				if _step_t > 3.0:
					_fail("the puppet never showed the stagger (state %d)" % a2.state)
					_client_finish()
				return
			if me.global_position.distance_to(a2.global_position) > 1.5:
				me.global_position = a2.global_position + (me.global_position - a2.global_position).normalized() * 1.1
				return
			var got2: StringName = CloseQuarters.press_local(me, st2)
			if got2 != &"grab":
				_fail("the second press was %s, not a grab" % got2)
			_goto("grab_wait")
		"grab_wait":
			var a3: Zombie = map.session.zombie_by_net_id(int(_ids["a"]))
			var st3: CloseQuarters.State = CloseQuarters.state_of(me)
			if st3.held == a3 and a3.state == Zombie.State.HELD:
				_notes.append("the host's grab reached the client in %.2f s (pistol limit %s, puppet %.2f m in front)" % [_step_t, me.weapons.carry_limited, me.global_position.distance_to(a3.global_position)])
				if not me.weapons.carry_limited:
					_fail("holding: no pistol limit on the client")
				_qa_send("check", {"what": "grabbed"})
				_goto("hit_wait")
			elif _step_t > 4.0:
				_fail("the grab never arrived (held %s, state %d)" % [st3.held, a3.state])
				_client_finish()
		"hit_wait":
			var st4: CloseQuarters.State = CloseQuarters.state_of(me)
			if _hit_done and st4.shield_k < 0.95:
				_notes.append("the shield's health on the client: %.2f" % st4.shield_k)
				_qa_send("check", {"what": "resync"})
				_goto("resync_wait")
			elif _step_t > 5.0:
				_fail("the shield's health never dropped on the client (%.2f)" % st4.shield_k)
				_goto("throw")
		"resync_wait":
			if _resync_done and _step_t > 1.0:
				var a4: Zombie = map.session.zombie_by_net_id(int(_ids["a"]))
				if a4.state != Zombie.State.HELD or a4.holder() != me:
					_fail("after a resync the body is not in the client's arm (state %d)" % a4.state)
				else:
					_notes.append("a resync (the late joiner's spawn event) keeps the body in the arm")
				_goto("throw")
			elif _step_t > 6.0:
				_fail("no resync")
				_goto("throw")
		"throw":
			CloseQuarters.throw_local(me)
			_goto("throw_wait")
		"throw_wait":
			var st5: CloseQuarters.State = CloseQuarters.state_of(me)
			if st5.held == null and _step_t > 1.0:
				if me.weapons.carry_limited:
					_fail("after the throw the pistol limit is still on")
				_notes.append("thrown: the hand is free on the client")
				_qa_send("check", {"what": "thrown"})
				_goto("refuse")
			elif _step_t > 4.0:
				_fail("the throw never let go on the client")
				_goto("refuse")
		"refuse":
			var e: Zombie = map.session.zombie_by_net_id(int(_ids["e"]))
			me.global_position = e.global_position + Vector3(0, 0, 1.1)
			_face(me, e)
			if _step_t < 0.6:
				return
			var st6: CloseQuarters.State = CloseQuarters.state_of(me)
			st6.grab_at = -1000.0
			var got3: StringName = CloseQuarters.press_local(me, st6)
			_notes.append("asked to grab the risen person: %s" % got3)
			_goto("refuse_wait")
		"refuse_wait":
			if _step_t > 1.5:
				var e2: Zombie = map.session.zombie_by_net_id(int(_ids["e"]))
				if CloseQuarters.state_of(me).held != null or e2.state == Zombie.State.HELD:
					_fail("the risen person ended up in the arm")
				_qa_send("check", {"what": "refused"})
				_client_finish()


var _hit_done: bool = false
var _resync_done: bool = false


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
				_host_check(str(data.get("what", "")))
			"result":
				_client_result = data
	else:
		match what:
			"ids":
				_ids = data
			"hit_done":
				_hit_done = true
			"resync_done":
				_resync_done = true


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
		var f: FileAccess = FileAccess.open("user://_qa_coopshield_client.log", FileAccess.READ)
		if f != null:
			print("[coop_shield] --- client log ---")
			print(f.get_as_text())
			f.close()
	for n: String in _notes:
		print("[coop_shield] " + n)
	for f2: String in _fails:
		print("[coop_shield] FAIL: " + f2)
	print("[coop_shield] RESULT: %s" % ("PASS" if ok else "FAIL"))
	Net.leave("")
	get_tree().quit(0 if ok else 1)
