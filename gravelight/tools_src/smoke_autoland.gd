extends Node
## T-364 (UPDATE 27 section 4): the auto-land and the forgiving limits on real Map 0 and its long strip.
##
##   1  the auto-land (the L key, here inp["autoland_key"]) lands the Ho 229 five times out of five from five starts
##      and headings: far, near, high, off to the side, and the other direction (the strip's other end): it engages,
##      flies the glide path, flares, touches down on the strip in its first part and rolls out to a stop: a landing.
##   2  a scripted clumsy landing (too fast, sinking hard, 15 degrees of bank) survives on Easy (a landing, the airframe
##      hurt a little) and Direct still wrecks it.
##   3  a touchdown past a soft limit on Easy is a bounce: the jet hops back up, it costs health (at most the cap) and
##      it flies on; a touchdown on the grass past the end of the concrete is a landing that rolls and drags.
## Frame-rate independence has its own test (test_u27_landing); this one runs at the project's 60 Hz.
##   godot --headless --audio-driver Dummy --path . res://gravelight/tools_src/smoke_autoland.tscn
## `-- --only=auto` / `clumsy` / `bounce` runs one part.

var _fails: PackedStringArray = []
var _map: Node3D
var _p: Player
var _af: Node3D
var _hub: JetHub
var _strip: Dictionary = {}
var _ended: Array = []
var _f: JetFlight
var _y: float = 0.0
var _dt: float = 1.0 / 60.0
var _only: String = ""
var _results: Array = []
var _booms: Array = []


func _ready() -> void:
	ProfileSave.path = "user://_qa_autoland_profile.json"
	ProfileSave.profile = ProfileSave.new_profile()
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--only="):
			_only = a.trim_prefix("--only=")
	_run.call_deferred()


func _physics_process(delta: float) -> void:
	_dt = delta


func _frames(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


func _check(cond: bool, what: String) -> void:
	print("[autoland] %-90s %s" % [what, "ok" if cond else "FAIL"])
	if not cond:
		_fails.append(what)


func _alive() -> bool:
	return is_instance_valid(_f) and _f.phase != JetFlight.Phase.DONE


func _place_jet(pos: Vector3, fwd: Vector3, speed: float, throttle: float = 0.5) -> void:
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
	_f.health = 100.0
	_f._gear_manual = false


func _board() -> bool:
	_hub.set_turnaround(_af, 0.0)
	await _frames(2)
	_p.global_position = _af.global_position + _af.global_basis.x * -6.0 + Vector3.UP * 0.2
	await _frames(3)
	if _af is Ho229Airframe:
		(_af as Ho229Airframe).interact(_p)
	else:
		JetFlight.begin(_p, _af)
	await _frames(3)
	_f = _p.carry as JetFlight
	if _f != null:
		_f.ended.connect(func(l: bool) -> void: _ended.append(l))
	return _f != null


func _run() -> void:
	Campaign.reset()
	_map = (load("res://gravelight/maps/map00_crossroads/map00.tscn") as PackedScene).instantiate() as Node3D
	get_tree().root.add_child(_map)
	await _frames(12)
	_p = _map.get_node("Player1") as Player
	RoundManager.stop()
	GameState.god_mode = true
	GLBus.explosion.connect(func(pos: Vector3, _r: float) -> void: _booms.append(pos))
	_hub = JetHub.find(get_tree())
	var real: Ho229Airframe = _map.get_node_or_null("Gameplay/Ho229") as Ho229Airframe
	if real == null or _hub == null:
		_check(false, "Map 0 has the Ho 229 and a JetHub")
		_finish()
		return
	for zn: StringName in [&"GROUNDS", &"SCHNEISE", &"FLUGFELD", &"HALLE_EINS", &"HALLE_ZWEI"]:
		GameState.open_zone(zn)
	for pid: StringName in Ho229Airframe.PARTS:
		real.install(pid, true)
	await _frames(5)
	_af = real
	_strip = real.runway()
	_y = (_strip["center"] as Vector3).y
	GLSettings.values["jet_assist_level"] = "easy"
	if _only == "" or _only == "auto":
		await _auto_lands()
	if _only == "" or _only == "clumsy":
		await _clumsy()
	if _only == "" or _only == "bounce":
		await _bounce()
	GLSettings.values.erase("jet_assist_level")
	_finish()


## The five starts: [name, end index (0 = lands west on 27 from the east, 1 = lands east on 09), distance before the threshold,
## height over the strip, metres right of the line, speed m/s].
func _starts() -> Array:
	return [
		["far", 0, 780.0, 85.0, 60.0, 70.0],
		["near", 0, 420.0, 40.0, 12.0, 60.0],
		["high", 0, 700.0, 115.0, 0.0, 75.0],
		["offset", 0, 650.0, 60.0, 230.0, 70.0],
		["other direction", 1, 460.0, 55.0, -40.0, 65.0],
	]


func _auto_lands() -> void:
	var ends: Array = JetAutoland.ends(_strip)
	var n_ok: int = 0
	var rows: Array = []
	for st: Array in _starts():
		if not _alive():
			if not await _board():
				_check(false, "boarding for the %s start" % str(st[0]))
				continue
		var e: Dictionary = ends[int(st[1])]
		var d: Vector3 = e["dir"]
		var right: Vector3 = d.cross(Vector3.UP)
		var pos: Vector3 = (e["thr"] as Vector3) - d * float(st[2]) + right * float(st[4])
		pos.y = _y + float(st[3])
		_ended.clear()
		_place_jet(pos, d, float(st[5]))
		_f.input_override = {"autoland_key": true}
		await _frames(2)
		var mod: JetLandingMod = JetMods.find(_f, &"JetLandingMod") as JetLandingMod
		_check(mod != null, "%s: the flight has the landing mod" % str(st[0]))
		if mod == null:
			continue
		_check(mod.engaged, "%s: AUTO-LAND engages (%s)" % [str(st[0]), mod.status])
		var t: float = 0.0
		var td: Vector3 = Vector3.ZERO
		var td_sink: float = 0.0
		var td_speed: float = 0.0
		var bank: float = 0.0
		var was_air: bool = true
		var min_h: float = INF
		var hp_last: float = 100.0
		var last_pos: Vector3 = _f.s.pos
		var last_h: float = 0.0
		_booms.clear()
		var bounces_last: int = 0
		while t < 150.0 and _alive():
			await _frames(1)
			t += _dt
			if not _alive():
				break
			hp_last = _f.health
			last_pos = _f.s.pos
			last_h = _f.agl
			bounces_last = _f.bounces
			if was_air and _f.phase == JetFlight.Phase.ROLLOUT:
				was_air = false
				td = _f.s.pos
				td_sink = _f.last_touchdown_sink
				td_speed = _f.s.speed
				bank = rad_to_deg(JetRules.bank_angle(_f.s.basis))
			if _f.phase == JetFlight.Phase.AIR:
				min_h = minf(min_h, _f.agl)
		var landed: bool = not _ended.is_empty() and bool(_ended[-1])
		if not landed and was_air:
			print("[autoland]   %s: the flight ended at %s (%.0f m up), a burst at %s" % [str(st[0]), last_pos, last_h, str(_booms[0]) if not _booms.is_empty() else "none"])
		var fr: Dictionary = JetAutoland.frame(td, e)
		var along: float = -float(fr["back"])
		var lat: float = float(fr["lat"])
		var ok: bool = landed and not was_air and along > 0.0 and along < float(_strip["length"]) / 3.0 + 30.0 and absf(lat) < float(_strip["width"]) * 0.5
		print("[autoland]   %s (end %s): %s, touchdown %.0f m past the threshold, %.1f m off the line, %.1f m/s sink, %.0f m/s, bank %.1f, health %d, bounces %d, %.0f s" % [str(st[0]), str(e["name"]), "landed" if landed else "NOT landed", along, lat, td_sink, td_speed, bank, int(hp_last), bounces_last, t])
		_check(ok, "%s: it lands (the strip's first third, on the line), rolls out and stops" % str(st[0]))
		if ok:
			n_ok += 1
		rows.append("%s: %.0f m, %.1f m off, sink %.1f, %.0f m/s" % [str(st[0]), along, lat, td_sink, td_speed])
	_check(n_ok == 5, "the auto-land lands 5 of 5 (%d)" % n_ok)
	for r: String in rows:
		print("[autoland]   result " + r)


## A jet half a metre over the strip's middle with the given flight path and bank, gear and landing flap down, no stick
## (so low that the wing has no time to balloon it: the touchdown is a few ticks away).
func _drop(speed: float, sink: float, bank_deg: float, pos: Vector3 = Vector3.INF, height: float = 0.6) -> void:
	var d: Vector3 = _strip["dir"]
	var at: Vector3 = (_strip["center"] as Vector3) if not pos.is_finite() else pos
	_place_jet(Vector3(at.x, _y + height, at.z), d, 40.0, 0.2)
	_f.s.gear_down = true
	_f.s.gear_pos = 1.0
	_f.s.flap_detent = 2
	_f.s.flap_pos = 1.0
	var b: Basis = Basis.looking_at(d, Vector3.UP)
	b = b.rotated(b.x, deg_to_rad(3.0))
	b = b.rotated(-b.z, deg_to_rad(bank_deg))
	_f.s.basis = b
	_f.s.vel = d * speed + Vector3.DOWN * sink
	_f.aim_dir = d
	_f.input_override = {"throttle_set": 0.2}


## The strip's first end 40 m in (the roll-out of a fast touchdown needs the whole strip).
func _near_start() -> Vector3:
	var e: Dictionary = JetAutoland.ends(_strip)[0]
	return (e["thr"] as Vector3) + (e["dir"] as Vector3) * 40.0


func _clumsy() -> void:
	# too fast (70 m/s: the limit on Direct is 60), sinking hard (7 m/s: 5), 15 degrees of bank (10)
	for level: String in ["easy", "direct"]:
		GLSettings.values["jet_assist_level"] = level
		if not _alive():
			await _board()
		JetAssist.apply(_f, StringName(level))   # (T-363: a flight carries its own level; the setting only counts at boarding)
		_ended.clear()
		_drop(70.0, 10.0, 15.0, _near_start())
		var t: float = 0.0
		var sink: float = 0.0
		while t < 2.0 and _alive() and _f.phase == JetFlight.Phase.AIR:
			await _frames(1)
			t += _dt
			if _alive():
				sink = _f.last_touchdown_sink
		print("[autoland]   %s: touchdown after %.2f s, %.1f m/s of sink recorded, %.0f m/s%s" % [level, t, sink, _f.s.speed if _alive() else 0.0, (", bounced (%s)" % str(_f.last_bounce.get("why", ""))) if _alive() and _f.bounces > 0 else ""])
		if level == "easy":
			_check(_alive() and _f.phase == JetFlight.Phase.ROLLOUT, "Easy: the clumsy touchdown (70 m/s, ~7 m/s sink, 15 deg of bank) is a landing (health %d)" % [int(_f.health) if _alive() else -1])
			if not _alive():
				continue
			_check(_f.last_touchdown_sink > 5.0, "Easy: ... and it was past Direct's 5 m/s sink limit (%.1f m/s)" % _f.last_touchdown_sink)
			_check(_f.health < 100.0 and _f.health > 60.0, "Easy: ... the airframe is hurt a little (%d)" % int(_f.health))
			# (at 70 m/s the wing carries the jet off the strip again: a hop, not a roll-out; it is alive and hurt a little)
			var t2: float = 0.0
			while t2 < 3.0 and _alive():
				_f.input_override = {"throttle_set": 0.3}
				await _frames(1)
				t2 += _dt
			_check(_alive() and _f.health > 60.0, "Easy: ... and it is still alive 3 s later (health %d, phase %d)" % [int(_f.health) if _alive() else -1, int(_f.phase) if _alive() else -1])
		else:
			_check(not _alive() and not _ended.is_empty() and not bool(_ended[-1]), "Direct: the same touchdown wrecks the jet")
	GLSettings.values["jet_assist_level"] = "easy"


func _bounce() -> void:
	GLSettings.values["jet_assist_level"] = "easy"
	if not _alive():
		await _board()
	JetAssist.apply(_f, &"easy")
	_ended.clear()
	# 78 m/s and 9 m/s of sink: past Easy's 75 / 8
	_drop(78.0, 11.0, 0.0, _near_start())
	var hp0: float = _f.health
	var t: float = 0.0
	while t < 1.5 and _alive() and _f.bounces == 0:
		await _frames(1)
		t += _dt
	_check(_alive() and _f.bounces >= 1, "Easy: a touchdown past the soft limits bounces (%d, %s)" % [_f.bounces if _alive() else -1, str(_f.last_bounce.get("why", "")) if _alive() else ""])
	if not _alive():
		return
	var cost: float = hp0 - _f.health
	var cap: float = float(GLData.table("jet_landing")["limits"]["easy"]["bounce_cap"])
	_check(cost > 0.0 and cost <= cap + 0.01, "... it cost %.0f health (at most %.0f a bounce)" % [cost, cap])
	await _frames(3)
	_check(_f.phase == JetFlight.Phase.AIR and _f.s.vel.y > 0.0, "... and it hopped back up and flies on (vy %+.1f)" % _f.s.vel.y)
	# it flies on (the hop, the speed still high): alive two seconds later with what the bounce cost
	var t2: float = 0.0
	while t2 < 2.0 and _alive():
		_f.input_override = {"throttle_set": 0.3}
		await _frames(1)
		t2 += _dt
	_check(_alive() and _f.health > 40.0, "... and it is alive two seconds later (bounces %d, health %d)" % [_f.bounces if _alive() else -1, int(_f.health) if _alive() else -1])
	# the grass past the end of the concrete: 15 m beyond the west end, on Easy a landing that rolls and drags
	if not _alive():
		await _board()
	_ended.clear()
	var west_end: Vector3 = (_strip["center"] as Vector3) + (_strip["dir"] as Vector3) * (float(_strip["length"]) * 0.5 + 15.0)
	_drop(34.0, 2.0, 0.0, west_end, 0.3)
	var t3: float = 0.0
	while t3 < 2.0 and _alive() and _f.phase == JetFlight.Phase.AIR:
		await _frames(1)
		t3 += _dt
	_check(_alive() and _f.phase == JetFlight.Phase.ROLLOUT, "Easy: a touchdown on the grass 15 m past the end of the concrete is a landing (phase %d)" % int(_f.phase))
	if _alive():
		var v0: float = _f.s.speed
		var t4: float = 0.0
		while t4 < 30.0 and _alive():
			_f.input_override = {"throttle_set": 0.0}
			await _frames(1)
			t4 += _dt
		_check(not _ended.is_empty() and bool(_ended[-1]), "... it rolls and drags to a stop (%.0f m/s to 0 in %.0f s)" % [v0, t4])


func _finish() -> void:
	print("[autoland] RESULT %s (%d failed)" % ["PASS" if _fails.is_empty() else "FAIL", _fails.size()])
	for f: String in _fails:
		print("[autoland]   - " + f)
	get_tree().quit(0 if _fails.is_empty() else 1)
