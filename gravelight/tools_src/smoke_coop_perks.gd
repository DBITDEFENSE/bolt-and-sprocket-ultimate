extends Node
## T-297 (the owner: "perks in coop dont get upgraded when the player buys them"). Headless co-op smoke: runs as the
## HOST, starts a second headless Godot as the CLIENT on 127.0.0.1 (as smoke_coop does), and on Map 0:
##   1. the host turns the power on, sets round 16 and gives the client Scrip (the tier gates: power, min_round);
##   2. the client walks up to Ironhide Stout's machine and drinks it (host-validated purchase);
##   3. the client brews tier II, III and IV at the same machine; after each, on the CLIENT: the tier, the cap's tier,
##      the Scrip spent, the max health (tier II raises it) and the prompt moving on to the next tier; on the HOST: the
##      client's tier there too;
##   4. the host brews its own tonic's tier II and the client must see it;
##   5. T-297 flamethrower: the client fires its flamethrower at three zombies the host puts 8 m in front of it (the host
##      must see them burning or dead), and the host sets a fourth alight out of the client's reach: the client must
##      show flames on it (the ZF_BURN snapshot bit; before T-297 nothing burned visibly anywhere).
## The mastery gate stays on (fresh profiles: every tier locked). After the drink the client's tier II must be locked;
## then the CLIENT's own profile earns the mastery (T-297: a player's own unlocks count, not only the host's) and, once
## its hold has told the host, every tier brews. The host's tonic tier comes from the host's own mastery.
## Usage: godot --headless --path . res://gravelight/tools_src/smoke_coop_perks.tscn

const MAP: String = "res://gravelight/maps/map00_crossroads/map00.tscn"
const PERK: StringName = &"ironhide_stout"
const HOST_PERK: StringName = &"trigger_tonic"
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
var _want_tier: int = 1
var _scrip_before: int = 0
var _price: int = 0
var _host_brewed: bool = false
var _flame_ids: Array = []      # T-297: the flamethrower's zombies (net ids: three in front, one set alight by the host)
var _flame_zs: Array = []
var _frame: int = 0
var _shots: int = 0


func _ready() -> void:
	if get_parent() != get_tree().root or name != "CoopPerkSmoke":
		var d: Node = (load("res://gravelight/tools_src/smoke_coop_perks.gd") as GDScript).new() as Node
		d.name = "CoopPerkSmoke"
		get_tree().root.add_child.call_deferred(d)
		queue_free.call_deferred()
		set_physics_process(false)
		return
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--role="):
			_role = a.get_slice("=", 1)
		elif a.begins_with("--port="):
			_port = int(a.get_slice("=", 1))
	ProfileSave.path = "user://_qa_coopperk_%s.json" % _role
	ProfileSave.profile = ProfileSave.new_profile()
	_log_path = "user://_qa_coopperk_%s.log" % _role
	var f: FileAccess = FileAccess.open(_log_path, FileAccess.WRITE)
	if f != null:
		f.close()
	if _role == "host":
		_start_host()
	else:
		_start_client()


func _log(msg: String) -> void:
	var line: String = "[coop_perks:%s] %s" % [_role, msg]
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


func _machine(id: StringName) -> PerkMachine:
	for n: Node in get_tree().get_nodes_in_group(&"perk_machines"):
		var pm: PerkMachine = n as PerkMachine
		if pm != null and pm.perk_id == id and pm.is_visible_in_tree():
			return pm
	return null


func _stand_at(p: Player, pm: PerkMachine) -> void:
	var front: Vector3 = BotBrain._front_of(pm)
	p.global_position = pm.global_position + (front - pm.global_position).normalized() * 1.25
	p.velocity = Vector3.ZERO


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
		"res://gravelight/tools_src/smoke_coop_perks.tscn", "--", "--role=client", "--port=%d" % _port]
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
				ProfileSave.profile["perk_mastery"] = {String(HOST_PERK): 5000}   # the host's own unlocks
				GameState.power_on = true
				GameState.set_flag(&"power_on", true)
				GLBus.power_activated.emit()
				RoundManager.current_round = 16
				Economy.grant_raw(2, 60000)
				Economy.grant_raw(1, 20000)
				map.director.set_physics_process(false)   # no zombies: the test is the machines
				_qa_send("ready", {})
				_goto("watch")
			elif _step_t > 90.0:
				_fail("the match never began on the host")
				_finish()
		"watch":
			for z: Zombie in map.director.active_zombies():
				if not _flame_zs.has(z):
					z.take_damage(99999.0, &"head", &"m1911", 1, &"bullet")
			if RoundManager.current_round < 16:
				RoundManager.current_round = 16
			if not _client_result.is_empty():
				_host_report()
			elif _step_t > 150.0:
				_fail("no result from the client")
				_finish()


func _host_brew() -> void:
	# the host's own tonic and tier, for the client to see
	var me: Player = (get_tree().current_scene as MapRoot).player
	PerkManager.grant(1, HOST_PERK)
	var pm: PerkMachine = _machine(HOST_PERK)
	if pm == null:
		_fail("no %s machine on the host" % HOST_PERK)
		return
	_stand_at(me, pm)
	if not pm.can_interact(me):
		_fail("host: %s's machine refuses tier II (\"%s\")" % [HOST_PERK, pm.get_prompt(me)])
		return
	me.use_interactable(pm)
	_host_brewed = true


## T-297: three zombies 8 m in front of the client (on the navmesh) for its flamethrower, and a fourth 6 m to the side
## that the host sets alight itself (the client must show its flames from the snapshot's burning bit).
func _host_flame(data: Dictionary) -> void:
	var map: MapRoot = get_tree().current_scene as MapRoot
	var pos: Vector3 = data.get("pos", Vector3.ZERO)
	var fwd: Vector3 = data.get("fwd", Vector3.FORWARD)
	var side: Vector3 = fwd.cross(Vector3.UP).normalized()
	var nav: RID = map.get_world_3d().navigation_map
	var before: Array = map.director.active_zombies().duplicate()
	map.director.debug_spawn(4)
	var fresh: Array = []
	for z: Zombie in map.director.active_zombies():
		if not before.has(z):
			fresh.append(z)
	if fresh.size() < 4:
		_fail("flamethrower: the host spawned %d zombies (need 4)" % fresh.size())
		return
	var spots: Array[Vector3] = [pos + fwd * 8.0, pos + fwd * 8.0 + side * 0.9, pos + fwd * 8.8 - side * 0.7, pos + fwd * 3.0 + side * 6.0]
	var ids: Array = []
	for i: int in 4:
		var z2: Zombie = fresh[i]
		var at: Vector3 = NavigationServer3D.map_get_closest_point(nav, spots[i])
		z2.global_position = at + Vector3.UP * 0.05
		z2._enter(Zombie.State.CHASE)
		ids.append(z2.net_id)
	_flame_zs = fresh.slice(0, 4)
	(fresh[3] as Zombie).max_hp = 99999.0
	(fresh[3] as Zombie).hp = 99999.0
	(fresh[3] as Zombie).ignite(1.0, 30.0, 1)
	_qa_send("flame_ids", {"ids": ids})


func _host_flame_check() -> void:
	var hit: int = 0
	for i: int in 3:
		var z: Zombie = _flame_zs[i] if i < _flame_zs.size() else null
		if z != null and (z.is_burning() or z.state == Zombie.State.DEAD or not z.is_active()):
			hit += 1
	_log("flamethrower: %d of 3 zombies in front of the client burning or dead on the host" % hit)
	if hit < 3:
		_fail("flamethrower: only %d of 3 zombies in front of the client caught fire on the host" % hit)


func _host_report() -> void:
	var c_pass: bool = bool(_client_result.get("pass", false))
	for n: Variant in _client_result.get("notes", []):
		_log("client: " + str(n))
	for f: Variant in _client_result.get("fails", []):
		_fails.append("client: " + str(f))
	if not c_pass and (_client_result.get("fails", []) as Array).is_empty():
		_fails.append("client reported FAIL")
	var t2: int = PerkManager.tier_of(2, PERK)
	if t2 != 4:
		_fail("host: the client's %s is tier %d (expected 4)" % [PERK, t2])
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
	var pid: int = Net.local_player_id()
	match _step:
		"lobby":
			if map != null and map.session != null and map.session.begun and me != null:
				GameState.god_mode = true
				_goto("wait_ready")
			elif _step_t > 90.0:
				_fail("never got into the match")
				_finish()
		"wait_ready":
			if GameState.power_on and RoundManager.current_round >= 16 and Economy.get_scrip(pid) >= 50000:
				_goto("drink")
			elif _step_t > 30.0:
				_fail("the host's setup never arrived (power %s, round %d, Scrip %d)" % [GameState.power_on, RoundManager.current_round, Economy.get_scrip(pid)])
				_client_finish()
		"drink":
			var pm: PerkMachine = _machine(PERK)
			if pm == null:
				_fail("no %s machine on Map 0" % PERK)
				_client_finish()
				return
			_stand_at(me, pm)
			if _step_t < 1.0:
				return
			_scrip_before = Economy.get_scrip(pid)
			_price = PerkManager.price(PERK)
			if not pm.can_interact(me):
				_fail("the machine refuses the client's drink (\"%s\")" % pm.get_prompt(me))
				_client_finish()
				return
			me.use_interactable(pm)
			_goto("drink_wait")
		"drink_wait":
			if PerkManager.has_perk(pid, PERK):
				_notes.append("drank %s in %.2f s (Scrip %d -> %d)" % [PERK, _step_t, _scrip_before, Economy.get_scrip(pid)])
				_want_tier = 2
				_goto("locked")
			elif _step_t > 8.0:
				_fail("the tonic never arrived on the client")
				_client_finish()
		"locked":
			# fresh profiles: tier II is locked for the client (its prompt says so), and the host refuses it too
			var pml: PerkMachine = _machine(PERK)
			_stand_at(me, pml)
			if _step_t < 0.5:
				return
			if PerkManager.can_upgrade(pid, PERK) != &"locked":
				_fail("a fresh client profile: tier II is %s, not locked" % PerkManager.can_upgrade(pid, PERK))
			_notes.append("locked prompt: \"%s\"" % pml.get_prompt(me).replace("
", " / "))
			# the client's own profile earns the mastery; its hold tells the host
			var pm_d: Dictionary = ProfileSave.profile.get("perk_mastery", {})
			pm_d[String(PERK)] = 5000
			ProfileSave.profile["perk_mastery"] = pm_d
			pml.hold_changed(me, true)
			_goto("brew")
		"brew":
			var pm2: PerkMachine = _machine(PERK)
			_stand_at(me, pm2)
			if _step_t < 0.6:
				return
			var prompt: String = pm2.get_prompt(me)
			if not pm2.can_interact(me):
				if _step_t > 6.0:
					_fail("tier %d: the machine refuses the client (\"%s\", can_upgrade %s)" % [_want_tier, prompt.replace("\n", " / "),
						PerkManager.can_upgrade(pid, PERK)])
					_goto("see_host")
				return
			_scrip_before = Economy.get_scrip(pid)
			_price = PerkManager.tier_price_for(pid, PERK, _want_tier)
			_notes.append("tier %d prompt: \"%s\"" % [_want_tier, prompt.split("\n")[0]])
			me.use_interactable(pm2)
			_goto("brew_wait")
		"brew_wait":
			if PerkManager.tier_of(pid, PERK) >= _want_tier:
				if _step_t < 0.3:
					return   # let the Scrip and the HUD catch up with the snapshot
				var spent: int = _scrip_before - Economy.get_scrip(pid)
				if spent != _price:
					_fail("tier %d: Scrip spent %d (price %d)" % [_want_tier, spent, _price])
				var hud: Node = _perk_hud(map)
				var cap_tier: int = _cap_tier(hud, PERK)
				if cap_tier != _want_tier:
					_fail("tier %d: the HUD cap shows tier %d" % [_want_tier, cap_tier])
				if _want_tier == 2:
					var want_hp: float = float(PerkManager.stat(pid, "max_health", 0.0)) * me.hp_scale
					if absf(me.max_hp - want_hp) > 0.5 or want_hp < 300.0:
						_fail("tier II: max health %.0f (expected %.0f)" % [me.max_hp, want_hp])
				_notes.append("tier %d arrived in %.2f s (spent %d, max hp %.0f)" % [_want_tier, _step_t, spent, me.max_hp])
				if _want_tier >= 4:
					_goto("see_host")
					_qa_send("host_brew", {})
				else:
					_want_tier += 1
					_goto("brew")
			elif _step_t > 8.0:
				_fail("tier %d never arrived on the client (tier %d, Scrip %d -> %d)" % [_want_tier, PerkManager.tier_of(pid, PERK),
					_scrip_before, Economy.get_scrip(pid)])
				_goto("see_host")
				_qa_send("host_brew", {})
		"see_host":
			if PerkManager.tier_of(1, HOST_PERK) >= 2:
				_notes.append("the host's %s tier II reached the client in %.2f s" % [HOST_PERK, _step_t])
				_goto("flame_setup")
			elif _step_t > 10.0:
				_fail("the host's tier II never reached the client (tier %d)" % PerkManager.tier_of(1, HOST_PERK))
				_goto("flame_setup")
		"flame_setup":
			me.global_position = map.spawn_transform(1).origin + Vector3.UP * 0.1
			me.velocity = Vector3.ZERO
			if _step_t < 0.8:
				return
			me.weapons.give_weapon(&"flamethrower")
			var fw: WeaponInstance = me.weapons.find_weapon_base(&"flamethrower")
			if fw == null:
				_fail("couldn't give the client a flamethrower")
				_client_finish()
				return
			me.weapons.call("_select", me.weapons.slots.find(fw))
			var fwd: Vector3 = -me.global_basis.z
			fwd.y = 0.0
			_qa_send("flame", {"pos": me.global_position, "fwd": fwd.normalized()})
			_goto("flame_wait_zombies")
		"flame_wait_zombies":
			if _flame_ids.size() >= 4 and _step_t > 1.0:
				_goto("flame_fire")
			elif _step_t > 10.0:
				_fail("the host never placed the flamethrower's zombies")
				_client_finish()
		"flame_fire":
			var fw2: WeaponInstance = me.weapons.find_weapon_base(&"flamethrower")
			var targets: Array[Zombie] = []
			for i: int in 3:
				var tz: Zombie = map.session.zombie_by_net_id(int(_flame_ids[i]))
				if tz != null and tz.state != Zombie.State.DEAD:
					targets.append(tz)
			if not targets.is_empty() and _step_t < 1.5 and fw2 != null:
				var c: Vector3 = Vector3.ZERO
				for tz2: Zombie in targets:
					c += tz2.global_position
				c /= float(targets.size())
				me.camera.look_at(c + Vector3.UP * 1.0)
				_frame += 1
				if _frame % 3 == 0:
					me.weapons.call("_fire_stream", fw2)
					_shots += 1
				return
			var side: Zombie = map.session.zombie_by_net_id(int(_flame_ids[3]))
			if side != null and side.fire_shown():
				_notes.append("flamethrower: %d stream ticks; the host's burning zombie shows flames here after %.2f s" % [_shots, _step_t])
				_qa_send("flame_done", {})
				_client_finish()
			elif _step_t > 6.0:
				_fail("the zombie the host set alight shows no flames on the client (%s)" % ("gone" if side == null else "burning bit %s" % side.is_burning()))
				_qa_send("flame_done", {})
				_client_finish()


func _perk_hud(map: MapRoot) -> Node:
	for n: Node in map.find_children("*", "CanvasLayer", true, false):
		if n.get_script() != null and str((n.get_script() as Script).resource_path).ends_with("perk_hud.gd"):
			return n
	for n2: Node in get_tree().root.find_children("*", "CanvasLayer", true, false):
		if n2.get_script() != null and str((n2.get_script() as Script).resource_path).ends_with("perk_hud.gd"):
			return n2
	return null


func _cap_tier(hud: Node, id: StringName) -> int:
	if hud == null:
		return -1
	var row: Control = hud.get("_row") as Control
	if row == null:
		return -1
	for c: Node in row.get_children():
		if not c.is_queued_for_deletion() and StringName(str(c.get("perk_id"))) == id:
			return int(c.get("tier"))
	return 0


func _client_finish() -> void:
	if _done:
		return
	_qa_send("result", {"pass": _fails.is_empty(), "fails": Array(_fails), "notes": Array(_notes)})
	_log("RESULT: %s" % ("PASS" if _fails.is_empty() else "FAIL"))
	_done = true
	get_tree().create_timer(1.0).timeout.connect(func() -> void:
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
			"host_brew":
				_host_brew()
			"flame":
				_host_flame(data)
			"flame_done":
				_host_flame_check()
			"result":
				_client_result = data
	else:
		match what:
			"flame_ids":
				_flame_ids = data.get("ids", [])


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


func _finish() -> void:
	if _done:
		return
	if _role != "host":
		_client_finish()
		return
	_done = true
	_kill_child()
	var ok: bool = _fails.is_empty()
	if not ok:
		var f: FileAccess = FileAccess.open("user://_qa_coopperk_client.log", FileAccess.READ)
		if f != null:
			print("[coop_perks] --- client log ---")
			print(f.get_as_text())
			f.close()
	for n: String in _notes:
		print("[coop_perks] " + n)
	for f2: String in _fails:
		print("[coop_perks] FAIL: " + f2)
	print("[coop_perks] RESULT: %s" % ("PASS" if ok else "FAIL"))
	Net.leave("")
	get_tree().quit(0 if ok else 1)


func _kill_child() -> void:
	if _child_pid > 0 and OS.is_process_running(_child_pid):
		OS.kill(_child_pid)
	_child_pid = -1


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE or what == NOTIFICATION_WM_CLOSE_REQUEST:
		if _role == "host":
			_kill_child()
