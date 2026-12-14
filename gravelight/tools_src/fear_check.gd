extends Node
## T-422 (Claude Zombies UPDATE 36 §12, the Fear check): twelve short scripted runs in a real Map 0 match, each a
## timeline of what the player would meet (the tell, the spring, the grip, the way out, the damage), for
## docs/u36/FEAR_CHECK.md. Headless, silent and in REAL time (no --fixed-fps: the spots time their tells with the
## wall clock, so a faster-than-real run would shorten the warning):
##   "$GODOT" --headless --audio-driver Dummy --path . res://gravelight/tools_src/fear_check.tscn -- [--only=1,5,11]
## Lines: "[fear] Snn <t> <what>"; each run ends with "[fear] Snn END <summary>". Fear setting: Normal. The player is
## mortal (god mode off) but Normal never takes you under 1 health; the round runs with nothing queued (a hold), so
## the only zombies are the ones a run makes. Its profile and settings are its own _qa_ files.

const MAP: String = "res://gravelight/maps/map00_crossroads/map00.tscn"
const WALK: float = 1.6   # m/s, a careful walk
const YARD: Vector3 = Vector3(12.0, 0.0, -14.0)

var _map: MapRoot
var _deep: Node
var _fear: Node
var _p: Player
var _bot: Player
var _only: PackedStringArray = []
var _sid: String = ""
var _t0: float = 0.0
var _seen: Dictionary = {}
var _hp0: float = 0.0
var _log_n: int = 0
var _mash_from: float = -1.0
var _mash_next: float = 0.0
var _last_hp: float = 100.0
var _hit_say: float = 0.0
var _fire_at: float = -1.0   # a player fires back: the ambushers within 6 m die this long after the grip ends
var shoot_back: bool = true
var _known: Dictionary = {}   # zombie instance id -> true, once seen within 12 m
var _sight: Dictionary = {}   # zombie instance id -> when it came within 8 m on your level (the horde, shot on sight)
var _down_at: float = -1.0


func _ready() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--only="):
			_only = a.substr(7).split(",", false)
	AudioServer.set_bus_mute(AudioServer.get_bus_index("Master"), true)
	ProfileSave.path = "user://_qa_fear_check_profile.json"
	ProfileSave.profile = ProfileSave.new_profile()
	GLSettings.path = "user://_qa_fear_check_settings.cfg"
	GLSettings.values["fear"] = "normal"
	GLSettings.values["bot_local_ai"] = false
	GLSettings.values["homage_bosses"] = false
	Campaign.reset()
	GameState.character_id = &"dutch"
	GameState.bot_count = 1
	GameState.bot_ai_mode = "off"
	GameState.god_mode = false
	seed(4221)
	_map = (load(MAP) as PackedScene).instantiate() as MapRoot
	get_tree().root.add_child.call_deferred(_map)
	get_tree().set_deferred("current_scene", _map)
	_run.call_deferred()


func now() -> float:
	return Time.get_ticks_msec() * 0.001


func say(text: String) -> void:
	print("[fear] %s %5.2f %s" % [_sid, now() - _t0, text])


func _secs(s: float) -> void:
	await get_tree().create_timer(s).timeout


func _frame() -> void:
	await get_tree().process_frame


## Keep the round alive with nothing queued, every frame.
func _process(_d: float) -> void:
	RoundManager.to_spawn = 0


func _begin(id: int, what: String) -> bool:
	_sid = "S%02d" % id
	if not (_only.is_empty() or _only.has(str(id))):
		return false
	_map.director.kill_all(true)
	if _p.downed:
		_p.revive(_p.player_id)
		var until: float = now() + 6.0
		while _p.downed and now() < until:
			await _frame()
	_p.hp = _p.max_hp
	_last_hp = _p.hp
	_fire_at = -1.0
	shoot_back = true
	_sight.clear()
	_down_at = -1.0
	_p.shaken_t = 0.0
	_fear.holds.clear()
	for s: Node in _fear.spots:
		s.set(&"asleep_until_round", 0)
		s.set(&"passes", 0)
		(s.get(&"heard_at") as Dictionary).clear()
		GameState.set_flag(s.call(&"flag"), false)
	(_fear.minds as Dictionary).clear()
	GameState.set_flag(&"deep_light", true)
	_seen.clear()
	_hp0 = _p.hp
	_mash_from = -1.0
	_log_n = (_fear.log_lines as PackedStringArray).size()
	_bot_away()
	_t0 = now()
	print("[fear] %s BEGIN %s" % [_sid, what])
	return true


func _bot_away() -> void:
	if _bot == null:
		return
	_bot.global_position = YARD + Vector3(40, 0.2, -20)
	_bot.process_mode = Node.PROCESS_MODE_DISABLED


func _bot_near(at: Vector3) -> void:
	if _bot == null:
		return
	_bot.process_mode = Node.PROCESS_MODE_INHERIT
	_bot.global_position = at
	_bot.velocity = Vector3.ZERO


## One frame of watching: everything that changed since the last frame, said once.
func _watch() -> void:
	var pid: int = _p.player_id
	for s: Node in _fear.spots:
		var id: String = str(s.get(&"spot_id"))
		var armed: bool = s.call(&"armed")
		if armed and not _seen.has("armed " + id):
			_seen["armed " + id] = true
			say("armed %s (%s) %.1f m away" % [id, s.get(&"kind"), (s as Node3D).global_position.distance_to(_p.global_position)])
		if armed and (s.get(&"heard_at") as Dictionary).has(pid) and not _seen.has("tell " + id):
			_seen["tell " + id] = true
			say("TELL %s: you are %.1f m from it (scrape/breath plays, earth trickles)" % [id, (s as Node3D).global_position.distance_to(_p.global_position)])
		if _seen.has("armed " + id) and not armed and not _seen.has("sprang " + id):
			_seen["sprang " + id] = true
			say("SPRANG %s at %.1f m" % [id, (s as Node3D).global_position.distance_to(_p.global_position)])
	var held: bool = (_fear.holds as Dictionary).has(pid)
	if held and not _seen.has("held"):
		_seen["held"] = true
		_seen.erase("freed")
		say("HELD (the view turns onto it, ADS locked, the grip vignette)")
	elif not held and _seen.has("held") and not _seen.has("freed"):
		_seen["freed"] = true
		say("FREED")
	var ankle: bool = _p.has_status(&"ankle_grab")
	if ankle != _seen.has("ankle"):
		if ankle:
			_seen["ankle"] = true
		else:
			_seen.erase("ankle")
			_seen["ankle_was"] = true
		say("ankle grab %s" % ("ON (rooted, gun up)" if ankle else "off"))
	if _p.downed and not _seen.has("downed"):
		_seen["downed"] = true
		_down_at = now()
		say("DOWNED")
	if _p.downed and _down_at > 0.0 and now() - _down_at > 3.0:   # a squadmate picks you up (logged: not a free life)
		_down_at = -1.0
		_seen.erase("downed")
		_p.revive(_p.player_id)
		say("revived (a squadmate's revive, 3 s after the down)")
	# The horde: a player shoots a zombie on their level within 8 m a second after it gets there; the scares'
	# ambushers in a grip or rooting you are left to the grip's own way out.
	if shoot_back and not held and not _p.has_status(&"ankle_grab"):
		for z: Zombie in _map.director.active_zombies():
			var id: int = z.get_instance_id()
			if absf(z.global_position.y - _p.global_position.y) < 2.0 and z.global_position.distance_to(_p.global_position) < 8.0:
				if not _sight.has(id):
					_sight[id] = now()
				elif now() - float(_sight[id]) > 1.0:
					_sight.erase(id)
					z.take_damage(99999.0, &"head", &"kar98k", _p.player_id)
					say("you shoot a zombie that came at you")
	if _p.hp < _last_hp - 0.5 and now() >= _hit_say:
		_hit_say = now() + 0.5
		var near: Zombie = null
		for z: Zombie in _map.director.active_zombies():
			if near == null or z.global_position.distance_to(_p.global_position) < near.global_position.distance_to(_p.global_position):
				near = z
		say("hit: health %.0f -> %.0f (nearest zombie %s)" % [_last_hp, _p.hp,
			("%.1f m" % near.global_position.distance_to(_p.global_position)) if near != null else "none"])
		if shoot_back and _fire_at < 0.0 and not held:   # a player turns and fires on what hits them
			_fire_at = now() + 0.6
	for z: Zombie in _map.director.active_zombies():
		if not _known.has(z.get_instance_id()) and z.global_position.distance_to(_p.global_position) < 12.0:
			_known[z.get_instance_id()] = true
			say("a zombie %.1f m from you (%s, y %.1f)" % [z.global_position.distance_to(_p.global_position), z.name, z.global_position.y])
	_last_hp = _p.hp
	if shoot_back and _fire_at < 0.0 and ((_seen.has("freed") and not held) or _seen.has("ankle_was")):
		_fire_at = now() + 1.5
	if _fire_at > 0.0 and now() >= _fire_at:
		_fire_at = -1.0
		_seen.erase("ankle_was")
		var n: int = 0
		for z: Zombie in _map.director.active_zombies():
			if z.global_position.distance_to(_p.global_position) < 6.0:
				z.take_damage(99999.0, &"head", &"kar98k", _p.player_id)
				n += 1
		if n > 0:
			say("you fire back: %d down" % n)
	var lines: PackedStringArray = _fear.log_lines
	while _log_n < lines.size():
		say("director: " + lines[_log_n])
		_log_n += 1
	if _mash_from >= 0.0 and held and now() >= _mash_from and now() >= _mash_next:
		_mash_next = now() + 1.0 / 6.0
		_fear.call(&"struggle", pid)


func _hold(secs: float, step: Callable = Callable()) -> void:
	var end: float = now() + secs
	while now() < end:
		if step.is_valid():
			step.call(now() - _t0)
		_watch()
		await _frame()


func _walk(from: Vector3, to: Vector3, look_ahead: bool = true) -> void:
	var d: float = from.distance_to(to)
	var t0: float = now()
	while true:
		var k: float = clampf((now() - t0) * WALK / maxf(d, 0.01), 0.0, 1.0)
		_p.global_position = from.lerp(to, k) + Vector3.UP * 0.05
		_p.velocity = Vector3.ZERO
		if look_ahead:
			var dir: Vector3 = to - from
			_p.rotation.y = atan2(-dir.x, -dir.z)
		_watch()
		if k >= 1.0:
			return
		await _frame()


func _spot(id: String) -> Node:
	for s: Node in _fear.spots:
		if str(s.get(&"spot_id")) == id:
			return s
	return null


func _arm(id: String) -> Node:
	var s: Node = _spot(id)
	GameState.set_flag(s.call(&"flag"), true)
	return s


func _path_len(a: Vector3, b: Vector3) -> float:
	var map_rid: RID = _p.get_world_3d().navigation_map
	var path: PackedVector3Array = NavigationServer3D.map_get_path(map_rid, a, b, true)
	var n: float = 0.0
	for i: int in range(1, path.size()):
		n += path[i - 1].distance_to(path[i])
	return n


func _end(summary: String) -> void:
	_map.director.kill_all(true)
	(_fear.holds as Dictionary).clear()
	say("END hp %.0f -> %.0f%s, %s" % [_hp0, _p.hp, " (DOWN)" if _p.downed else "", summary])
	if _p.downed:
		_p.revive(_p.player_id)
	_p.hp = _p.max_hp
	await _secs(1.0)


func _run() -> void:
	await _secs(14.0)   # the map's opening
	RoundManager.set_hold(&"fear_check", true)
	_deep = _map.get_node_or_null("TheDeep")
	_fear = _deep.get(&"fear") if _deep != null else null
	_p = _map.player
	for v: Variant in _map.players.values():
		if v != _p and v is Player:
			_bot = v
	if _fear == null:
		push_error("[fear] no Fear Director")
		get_tree().quit(1)
		return
	print("[fear] round %d, state %d, fear mode %s" % [RoundManager.current_round, RoundManager.state, GLSettings.values.get("fear")])
	await _s1_roof()
	await _s2_wall()
	await _s3_floor()
	await _s4_waits()
	await _s5_lights()
	await _s6_cave()
	await _s7_shoot_roof()
	await _s8_grab_with_mate()
	await _s9_director()
	await _s10_sound_silence()
	await _s11_snatch_squad()
	await _s12_snatch_fall()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(ProfileSave.path))
	print("[fear] done")
	get_tree().quit()


# 1. Root Hall: walk in from the Crawl under an armed roof; mash after 0.6 s.
func _s1_roof() -> void:
	if not await _begin(1, "Root Hall roof: walk in from the Crawl under an armed ceiling, mash Use at 6/s after 0.6 s"):
		return
	_arm("root_hall")
	_mash_from = now() + 999.0
	var from: Vector3 = Vector3(2.0, -10.0, 10.2)
	await _walk(from, Vector3(12.5, -10.0, 10.6))
	await _hold(6.0, func(_t: float) -> void:
		if _seen.has("held") and _mash_from > now() + 100.0:
			_mash_from = now() + 0.6)
	await _end("roof")


# 2. The Tally Room's wall: walk the room north toward the Crawl, past the armed wall.
func _s2_wall() -> void:
	if not await _begin(2, "Tally Room wall: walk north past the armed wall, mash after 0.6 s"):
		return
	_arm("tally")
	_mash_from = now() + 999.0
	await _walk(Vector3(2.4, -10.0, 20.0), Vector3(2.4, -10.0, 11.0))
	await _hold(6.0, func(_t: float) -> void:
		if _seen.has("held") and _mash_from > now() + 100.0:
			_mash_from = now() + 0.6)
	await _end("wall")


# 3. The Crawl's floor: crouch-walk west across it.
func _s3_floor() -> void:
	if not await _begin(3, "the Crawl's floor: walk west across the armed floor"):
		return
	_arm("crawl")
	await _walk(Vector3(9.0, -10.0, 8.6), Vector3(1.2, -10.0, 8.0))
	await _hold(5.0)
	await _end("floor (no clutch: the ankle, then the body comes up)")


# 4. The chapel's sacking: three passes in and out of its ring.
func _s4_waits() -> void:
	if not await _begin(4, "the chapel's body under sacking: three passes past it"):
		return
	_arm("chapel")
	var a: Vector3 = Vector3(10.0, -10.0, 13.0)
	var b: Vector3 = Vector3(17.0, -10.0, 12.0)
	for i: int in 3:
		await _walk(a, b)
		await _hold(0.6)
		await _walk(b, a)
		say("pass %d done" % (i + 1))
	await _hold(4.0)
	await _end("waits")


# 5. The power trip in the Salt Drift: the lamps die from the far end toward you.
func _s5_lights() -> void:
	if not await _begin(5, "the power trip: standing in the Salt Drift looking down it"):
		return
	_p.global_position = Vector3(18.0, -9.95, -14.0)
	_p.rotation.y = 0.0
	await _hold(0.5)
	var lamps: Array = []
	for l: OmniLight3D in _deep.gen.lamps:
		if l.global_position.distance_to(_p.global_position) < 26.0:
			lamps.append(l)
	_fear.call(&"_do_scare", _p, "lights")
	await _hold(0.25)   # the wave starts on the Deep's next frame (the lit flag flips)
	var dying: Dictionary = _deep.get(&"dying")
	var times: Array = []
	for l: OmniLight3D in lamps:
		if dying.has(l):
			times.append([float(dying[l]) - now(), l.global_position.distance_to(_p.global_position)])
	times.sort_custom(func(x: Array, y: Array) -> bool: return x[0] < y[0])
	for r: Array in times:
		say("lamp %.1f m away dies in %.2f s" % [r[1], r[0]])
	say("%d lamps within 26 m, %d in the wave" % [lamps.size(), times.size()])
	await _hold(times[-1][0] + 1.0 if not times.is_empty() else 2.0)
	var lit: int = 0
	for l: OmniLight3D in lamps:
		if l.is_visible_in_tree() and l.light_energy > 1.0:
			lit += 1
	say("after the wave: %d of %d still bright; the carried lamp is %s" % [lit, lamps.size(), "on" if (_deep.local_lamp as OmniLight3D).visible else "off"])
	GameState.set_flag(&"deep_light", true)
	await _end("lights")


# 6. A cave-in with a squadmate across the Galleries.
func _s6_cave() -> void:
	if not await _begin(6, "a cave-in: you in Root Hall, a squadmate in the Chapel"):
		return
	_p.global_position = Vector3(10.0, -9.95, 10.0)
	_bot_near(Vector3(18.0, -9.95, 10.5))
	await _hold(0.5)
	var before: Array = (_fear.caved as Dictionary).keys()
	var ok: bool = _fear.call(&"_do_scare", _p, "cave_in")
	for k: Variant in (_fear.caved as Dictionary).keys():
		if not before.has(k):
			var at: Vector3 = k
			say("cave-in at (%.1f, %.1f): %.1f m from you, %.1f m from your mate; the nav path between you is %.1f m long" % [at.x, at.z,
				at.distance_to(_p.global_position), at.distance_to(_bot.global_position), _path_len(_p.global_position, _bot.global_position)])
	say("cave-in placed: %s" % ok)
	await _hold(22.0)
	say("after it clears: the path between you is %.1f m" % _path_len(_p.global_position, _bot.global_position))
	_bot_away()
	await _end("cave-in")


# 7. Root Hall again, but you hear the tell and shoot the roof.
func _s7_shoot_roof() -> void:
	if not await _begin(7, "Root Hall roof: hear the tell, shoot the ceiling 0.8 s later"):
		return
	var s: Node = _arm("root_hall")
	var state: Dictionary = {"at": -1.0, "shot": false}
	await _walk(Vector3(2.0, -10.0, 10.2), Vector3(5.5, -10.0, 10.4))
	await _hold(4.0, func(_t: float) -> void:
		if float(state.at) < 0.0 and _seen.has("tell root_hall"):
			state.at = now() + 0.8
		if not bool(state.shot) and float(state.at) > 0.0 and now() >= float(state.at):
			state.shot = true
			var area: Area3D = s.get_node_or_null("ShotArea") as Area3D
			say("you shoot the ceiling (area layer %d)" % (area.collision_layer if area != null else -1))
			if area != null:
				area.call(&"on_shot", &"kar98k", false, _p.player_id))
	var z: Zombie = null
	for c: Zombie in _map.director.active_zombies():
		z = c
	say("ambusher out: %s, %s" % [z != null, ("%.1f m from you, chasing" % z.global_position.distance_to(_p.global_position)) if z != null else "-"])
	await _end("shot early")


# 8. A grab with a squadmate 7 m away: does the bot come and get it off you?
func _s8_grab_with_mate() -> void:
	if not await _begin(8, "Root Hall roof grab with a squadmate 7 m behind; you do not mash"):
		return
	_arm("root_hall")
	_bot_near(Vector3(4.0, -9.95, 10.0))
	await _walk(Vector3(7.0, -10.0, 10.4), Vector3(11.0, -10.0, 10.6))
	await _hold(8.0)
	_bot_away()
	await _end("mate")


# 9. The director left alone for three minutes, you pacing Root Hall and the Chapel, alone.
func _s9_director() -> void:
	if not await _begin(9, "the Fear Director left alone for 180 s: you walk Root Hall <-> Chapel, alone, full health"):
		return
	_mash_from = now()
	var a: Vector3 = Vector3(9.0, -10.0, 10.0)
	var b: Vector3 = Vector3(17.5, -10.0, 11.0)
	var end: float = now() + 180.0
	while now() < end:
		await _walk(a, b)
		await _walk(b, a)
	await _end("director")


# 10. A voice behind you, then the false calm.
func _s10_sound_silence() -> void:
	if not await _begin(10, "a voice/digging 9 m behind you, then the silence (the false calm)"):
		return
	_p.global_position = Vector3(18.0, -9.95, -22.0)
	await _hold(0.3)
	_fear.call(&"_do_scare", _p, "sound")
	await _hold(2.0)
	var mus: int = AudioServer.get_bus_index("Music")
	var amb: int = AudioServer.get_bus_index("Ambience")
	var m0: float = AudioServer.get_bus_volume_db(mus) if mus >= 0 else 0.0
	var a0: float = AudioServer.get_bus_volume_db(amb) if amb >= 0 else 0.0
	_fear.call(&"_do_scare", _p, "silence")
	await _hold(1.5)
	say("silence: music %.1f -> %.1f dB, ambience %.1f -> %.1f dB" % [m0, AudioServer.get_bus_volume_db(mus) if mus >= 0 else 0.0, a0, AudioServer.get_bus_volume_db(amb) if amb >= 0 else 0.0])
	await _hold(8.0)
	say("after 9.5 s: music %.1f dB, ambience %.1f dB" % [AudioServer.get_bus_volume_db(mus) if mus >= 0 else 0.0, AudioServer.get_bus_volume_db(amb) if amb >= 0 else 0.0])
	await _end("sound + silence")


func _snatch_watch(s: Node3D) -> void:
	var st: int = int(s.get(&"state")) if is_instance_valid(s) else -1
	if not _seen.has("st%d" % st):
		_seen["st%d" % st] = true
		if st == 1 or st == 4:
			say("can you be caught: %s (lock %.2f, alive %s, spectating %s, noclip %s, carry %s, mantling %s, diving %s, takedown %s, held %s)" % [
				_p.can_be_caught(), float(_p.get(&"_sprinter_lock")), _p.is_alive(), _p.spectating, _p.noclip, _p.carry, _p.mantling,
				_p.diving, Takedowns.blocks_grab(_p), _p.sprinter_held()])
		say("snatcher %s, you at %.1f m up, it %.1f m from you" % [["CIRCLE", "DIVE", "CARRY", "FALLING", "LEAVE"][st] if st >= 0 else "gone",
			_p.global_position.y, s.global_position.distance_to(_p.global_position) if is_instance_valid(s) else -1.0])
	var c: Node = _p.carry
	var cn: String = (c.get_script() as Script).resource_path.get_file() if c != null and is_instance_valid(c) and c.get_script() != null else "-"
	if not _seen.has("carry " + cn):
		_seen["carry " + cn] = true
		say("your carry: %s (%.1f m up)" % [cn, _p.global_position.y])


# 11. In the yard with a squadmate: it comes for you, the bot shoots it, you do nothing.
func _s11_snatch_squad() -> void:
	if not await _begin(11, "the snatch in the yard, a squadmate 8 m away shooting, you do nothing"):
		return
	_p.global_position = YARD + Vector3.UP * 0.1
	_bot_near(YARD + Vector3(-6, 0.2, 5))
	await _hold(1.0)
	var s: Node3D = (_deep.get(&"snatch") as Node).call(&"send", _p)
	var k: Dictionary = {"hp": float(s.get(&"hp"))}   # (a lambda captures locals by value: state in a Dictionary)
	await _hold(20.0, func(_t: float) -> void:
		_snatch_watch(s)
		if is_instance_valid(s) and float(s.get(&"hp")) < float(k.hp) - 100.0:
			k.hp = float(s.get(&"hp"))
			say("it is at %.0f health" % float(k.hp)))
	_bot_away()
	(_deep.get(&"snatch") as Node).set(&"cooldown", 0.0)
	await _end("snatch with a squad")


# 12. Alone in the yard: it takes you; you kill it at 3 s of carry; you deploy 0.9 s into the fall.
func _s12_snatch_fall() -> void:
	if not await _begin(12, "the snatch, alone: killed by you 3 s into the carry, DEPLOY pressed 0.9 s into the fall"):
		return
	_p.global_position = YARD + Vector3.UP * 0.1
	await _hold(1.0)
	var s: Node3D = (_deep.get(&"snatch") as Node).call(&"send", _p)
	var k: Dictionary = {"carry": -1.0, "fall": -1.0, "pressed": false}
	await _hold(22.0, func(_t: float) -> void:
		_snatch_watch(s)
		if is_instance_valid(s) and int(s.get(&"state")) == 2 and float(k.carry) < 0.0:
			k.carry = now()
		if float(k.carry) > 0.0 and now() - float(k.carry) > 3.0 and is_instance_valid(s) and int(s.get(&"state")) == 2:
			say("you kill it (%.1f m up)" % _p.global_position.y)
			s.call(&"take", 9999.0, _p.player_id)
		var c: Node = _p.carry
		if c != null and is_instance_valid(c) and c.get_script() != null and str((c.get_script() as Script).resource_path).ends_with("snatch_fall.gd"):
			if float(k.fall) < 0.0:
				k.fall = now()
			if not bool(k.pressed) and now() - float(k.fall) > 0.9:
				k.pressed = true
				say("DEPLOY pressed at %.1f m above the ground" % (_p.global_position.y - 0.0))
				c.set(&"deploy_press", true))
	await _end("snatch fall")
