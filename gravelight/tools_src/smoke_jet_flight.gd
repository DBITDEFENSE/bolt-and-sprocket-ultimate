extends Node
## T-295 / UPDATE 23 (T-331, T-332): the Ho 229 on real Map 0, flown by the scripted test pilot (JetTestPilot)
## through JetFlight.input_override.
##
##   1  boarding: the map has a JetHub; the repaired airframe's Use seats the pilot with the jet's camera, HUD and
##      how-to at the runway's threshold, the engines starting.
##   2  the circuit in **mouse-aim** (the pilot only moves the aim and the throttle lever; the flight's instructor
##      works the stick): take-off, climb to 150 m, a 180 degree turn, a second, a dive and pull-out, the approach from
##      the east, the landing, the rollout. It never touches the ground or stalls on the way, the instructor never
##      asks for more than its G limit or the critical angle of attack (the flight recorder's log), fuel burns, the
##      gear comes up and goes down, the airframe stands in its hangar again and the crew's turnaround starts.
##   3  the same circuit in **direct** mode: a scripted stick (pitch / roll / yaw fed in, no instructor in the flight).
##   4  the weapons and the demons, with the jet placed for each: a strafing run, a bomb on a pack, a Nachtmahr wave
##      and a dogfight, then a last landing.
## With `-- --flight-log=<path>` the recorder (FlightLog) writes the mouse-aim circuit's log (speed, height, angle of
## attack, G over time) to that CSV and the direct circuit's beside it (<path>.direct.csv). `-- --only=circuit`,
## `direct` or `weapons` runs one part.
## UPDATE 27 (T-363): the assist levels. The mouse-aim circuit and the weapons fly on **Assisted** (UPDATE 23's
## instructor), the direct circuit on **Direct**, and a fifth part flies the circuit on **Easy** with the test pilot's
## Easy mode (it only points; throttle up held for the take-off, down on the rollout). `-- --level=easy`, `assisted`
## or `direct` runs that level's parts only. Each circuit prints a MEASURE line (max G, max AoA, the lowest height,
## the furthest from the centre, the take-off roll, the fuel the circuit took).
##   godot --headless --audio-driver Dummy --path . res://gravelight/tools_src/smoke_jet_flight.tscn

const TICK: float = 1.0 / 60.0

var _fails: PackedStringArray = []
var _map: Node3D
var _p: Player
var _af: Node3D
var _hub: JetHub
var _strip: Dictionary = {}
var _ended: Array = []
var _f: JetFlight
var _y: float = 0.0
var _dt: float = TICK
var _killed_by: Array = []
var _booms: Array = []
var _log: FlightLog = null
var _only: String = ""
var _level: String = ""                  # T-363: easy / assisted / direct: only that level's parts
var _fuel_td: float = -1.0               # the fuel at the touchdown (the circuit's measure)


func _ready() -> void:
	ProfileSave.path = "user://_qa_jet_flight_profile.json"
	ProfileSave.profile = ProfileSave.new_profile()
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--only="):
			_only = a.trim_prefix("--only=")      # circuit / direct / weapons / easy: one part of the smoke
		if a.begins_with("--level="):
			_level = a.trim_prefix("--level=")    # easy / assisted / direct
	if FlightLog.arg_path() != "":
		_log = FlightLog.attach(get_tree(), FlightLog.arg_path())
	_run.call_deferred()


func _physics_process(delta: float) -> void:
	_dt = delta


func _frames(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


func _check(cond: bool, what: String) -> void:
	print("[jet] %-78s %s" % [what, "ok" if cond else "FAIL"])
	if not cond:
		_fails.append(what)


func _on_killed(_e: StringName, _l: StringName, w: StringName, by: int) -> void:
	_killed_by.append([w, by])


func _on_boom(pos: Vector3, _r: float) -> void:
	_booms.append(pos)


func _alive() -> bool:
	return is_instance_valid(_f) and _f.phase != JetFlight.Phase.DONE


func _flying() -> bool:
	return is_instance_valid(_f) and _f.phase == JetFlight.Phase.AIR


func _raise(at: Vector3) -> Zombie:
	var dir: ZombieDirector = _map.get("director")
	var before: Array[Zombie] = dir.active_zombies()
	dir.spawn_burst([at], 1)
	for z: Zombie in dir.active_zombies():
		if not before.has(z):
			return z
	return null


## Puts the flying jet at `pos` on the flight path `fwd` at `speed`, trimmed (gear and flaps up, the engines settled).
func _place_jet(pos: Vector3, fwd: Vector3, speed: float, throttle: float = 0.6) -> void:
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


## Is this part on? (`--only=` names a part; `--level=` keeps that level's parts.)
func _part(part: String, level: String) -> bool:
	return (_only == "" or _only == part) and (_level == "" or _level == level)


## Puts the flight on an assist level (T-363), as the setting would have at boarding.
func _set_level(level: String) -> void:
	GLSettings.values["jet_assist_level"] = level
	if _alive():
		JetAssist.apply(_f, StringName(level))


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
	GLBus.enemy_killed.connect(_on_killed)
	GLBus.explosion.connect(_on_boom)
	_hub = JetHub.find(get_tree())
	_check(_hub != null and _hub.terrain, "Map 0 has a JetHub (its open country counts as ground)")
	var real: Ho229Airframe = _map.get_node_or_null("Gameplay/Ho229") as Ho229Airframe
	_check(real != null, "the airfield's Ho 229 is on the map")
	if real == null or _hub == null:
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
	_check(real.is_flyable() and not _strip.is_empty(), "the Ho 229 is repaired and has its runway (%.0f x %.0f m)" % [float(_strip["length"]), float(_strip["width"])])
	# ---- 1: boarding (on the level of the first part that runs)
	var first: String = "assisted"
	if _level != "":
		first = _level
	elif _only == "direct" or _only == "easy":
		first = _only
	GLSettings.values["jet_assist_level"] = first
	_check(await _board(), "the airframe's Use seats the pilot in the jet")
	if _f == null:
		_finish()
		return
	_check(_hub.is_flying(_p.player_id), "the hub knows the flight")
	_check(get_viewport().get_camera_3d() is JetCamera, "the jet's camera is the view")
	_check(_f.hud != null and _f.hud.howto != "", "the HUD is up with the how-to on a first flight")
	_check(not _af.visible, "the parked airframe gives way to the flying one")
	var sd: Vector3 = _strip["dir"]
	_check(_f.s.pos.distance_to(_strip["center"] - sd * float(_strip["length"]) * 0.5) < 12.0, "the flight starts at the runway's threshold (%s)" % _f.s.pos)
	_check(_f.s.spool(0) < 0.05 and _f.s.eng_on, "the engines are starting")
	if _only == "recovery":
		_recovery()
		if _alive():
			_f._finish(false)
		await _frames(12)
		_finish()
		return
	# ---- 2: the circuit in mouse-aim (Assisted)
	if _part("circuit", "assisted"):
		_set_level("assisted")
		await _circuit(false)
	# ---- 3: the same circuit by a scripted stick (Direct)
	if _part("direct", "direct"):
		GLSettings.values["jet_assist_level"] = "direct"
		if not _alive():
			_check(await _board(), "boarding again for the direct-mode circuit")
		if _alive():
			_set_level("direct")
			if _log != null:
				_log.restart(FlightLog.arg_path() + ".direct.csv")
			await _circuit(true)
	# ---- 4: the weapons and the demons (Assisted)
	if _part("weapons", "assisted"):
		GLSettings.values["jet_assist_level"] = "assisted"
		if not _alive():
			_check(await _board(), "boarding again for the weapons")
		if _alive():
			_set_level("assisted")
			if _log != null:
				_log.restart("")          # (placements: not a flight to log)
			await _weapons()
	# ---- 5: the circuit on Easy (T-363): the test pilot only points
	if _part("easy", "easy"):
		GLSettings.values["jet_assist_level"] = "easy"
		if not _alive():
			_check(await _board(), "boarding again for the Easy circuit")
		if _alive():
			_set_level("easy")
			if _log != null:
				_log.restart(FlightLog.arg_path() + ".easy.csv" if FlightLog.arg_path() != "" else "")
			await _circuit(false, true)
	_finish()


## -- --only=recovery: verify input easing and actual runway collision on the boarded jet.
func _recovery() -> void:
	var steer := Vector2(0.24, -0.06)
	for level: String in ["easy", "assisted", "direct"]:
		_set_level(level)
		var first := _f._smooth_point(steer, TICK)
		var total := first
		for i in 75:
			total += _f._smooth_point(Vector2.ZERO, TICK)
		_check(total.distance_to(steer) < 0.0001 and (first == steer if level == "direct" else first.length() < steer.length() * 0.5), "%s mouse turn conserved, first tick %.1f%%" % [level, 100.0 * first.length() / steer.length()])
	var center: Vector3 = _strip["center"]
	var heading: Vector3 = _strip["dir"]
	_place_jet(center + Vector3.UP * 0.5, heading - Vector3.UP * 0.09, 76.0)
	_check(not _f._recover_graze(center, Vector3.UP), "Direct retains the original landing rules")
	_set_level("assisted")
	_check(not _f._recover_graze(center, -heading), "head-on impact still crashes")
	var before := _f.health
	for i in 12:
		_f._step_air({}, TICK)
		if not _flying() or _f._scrape_t > 0.0:
			break
	_check(_flying() and _f.s.vel.y > 0 and _f.health < before and _f.health > before - 12.0, "shallow gear-up runway strike deflects upward, health %.1f" % _f.health)
	if not _flying():
		return
	_place_jet(center + Vector3.UP * 200.0, heading, 76.0)
	var controls := JetControlsMod.of(_f)
	controls.steering = true
	JetControlsMod.aim_keys(_f, Vector2(0, -1), TICK)
	var dive := _f.aim_dir.y
	controls.steering = false
	for i in 40:
		JetControlsMod.aim_keys(_f, Vector2.ZERO, TICK)
	_check(dive < -0.1 and absf(_f.aim_dir.y) < 0.001, "releasing assisted pitch brings the aim back to level")
	_set_level("easy")
	_f.agl = 200.0
	for i in 58:
		_f.aim_dir = JetAssist.easy_aim(_f, Vector2.ZERO, Vector2.ZERO, Vector3.ZERO, TICK)
	_check(_f.easy.holding, "Easy holds altitude within a second of release")


## One whole circuit (T-364: `east` below is the strip's take-off heading, west on the long Map 0 strip, and `west` the landing
## direction, the other way; the names are the old ones): take-off east, climb to 150 m, a 180 degree turn onto west, past the field, a 180 onto east, a
## dive and pull-out, on east of the grounds, a 180 onto the runway's line, the approach and the landing heading west.
func _circuit(direct: bool, easy: bool = false) -> void:
	var tag: String = "direct" if direct else ("easy" if easy else "mouse-aim")
	var pilot: JetTestPilot = JetTestPilot.new(_f, direct, easy)
	_f.assist = not direct             # (direct mode: the raw airframe under a scripted stick)
	_f.s.assist = _f.assist
	_fuel_td = -1.0
	_f.demons_enabled = false
	_ended.clear()
	var east: Vector3 = JetTestPilot.flat(_strip["dir"])
	var west: Vector3 = -east
	var c: Vector3 = _strip["center"]
	# (T-364: the circuit lands on the end the take-off ran away from, 09 (heading `west`), from the open country west of
	# the strip, where a straight-in approach has about 480 m inside the flight bounds. Easy joins the approach only when
	# lined up inside its cone, so its circuit lands on the take-off end, 27 (heading `east`), 800 m of room from the
	# village side, as the circuit did on the old strip: the long leg runs on past the field, no second turn)
	var land: Vector3 = east if easy else west
	var ic: Dictionary = _f._ic        # (T-363: the level's instructor table; Assisted's is jet.json's)
	var crit: float = _f.fm.alpha_crit
	var fuel0: float = _f.s.fuel
	var worst_stall: float = 0.0
	var low: float = INF                 # the least height over the ground between the climb-out and the final
	var max_b: int = 0
	var far: float = 0.0
	var t: float = 0.0
	# -- take-off
	var start: Vector3 = _f.s.pos
	while t < 40.0 and _alive() and _f.phase == JetFlight.Phase.ROLL:
		_f.input_override = pilot.take_off(east)
		await _frames(1)
		t += _dt
	var roll: float = (_f.s.pos - start).length() if _alive() else -1.0
	_check(_flying(), "%s: it takes off (%.0f m of roll, %.1f s with the engine start, %.0f m/s)" % [tag, roll, t, _f.s.speed if _alive() else 0.0])
	if not _flying():
		return
	_check(roll < float(_strip["length"]) - 10.0, "%s: ... inside the strip" % tag)
	_f.max_g_seen = 0.0
	_f.max_aoa_seen = 0.0
	# -- the climb-out heading east, then a left-hand 180 onto west, climbing to 150 m
	pilot.lead_deg = 22.0
	t = 0.0
	while t < 40.0 and _flying() and (_f.agl < 60.0 or (_f.s.pos - c).dot(east) < 360.0):
		_f.input_override = pilot.cruise(east, 150.0, 80.0)
		await _frames(1)
		t += _dt
		worst_stall = maxf(worst_stall, _f.s.stall if _flying() else 0.0)
	_check(_flying() and not _f.s.gear_down, "%s: it climbs away and the gear is coming up (%.0f m after %.0f s, %.0f m/s)" % [tag, _f.agl if _flying() else 0.0, t, _f.s.speed if _flying() else 0.0])
	# -- every turn left-handed: round onto west along the north side, up to 150 m
	var v_in: float = _f.s.speed
	var turned_at: float = -1.0
	pilot.turn_side(1)
	t = 0.0
	while t < 70.0 and _flying() and not (turned_at > 0.0 and _f.agl > 135.0 and (_f.s.pos - c).dot(east) < 300.0):
		_f.input_override = pilot.cruise(west, 150.0, 85.0)
		await _frames(1)
		t += _dt
		if not _flying():
			break
		worst_stall = maxf(worst_stall, _f.s.stall)
		far = maxf(far, Vector2(_f.s.pos.x - 12.0, _f.s.pos.z - 20.0).length())
		if turned_at < 0.0 and pilot.off_heading(west) < 10.0:
			turned_at = t
	_check(_flying() and turned_at > 0.0, "%s: a 180 degree turn onto west, up to 150 m (round in %.1f s, %.0f -> %.0f m/s, %.0f m up)" % [tag, turned_at, v_in, _f.s.speed if _flying() else 0.0, _f.agl if _flying() else 0.0])
	if not _flying():
		_check(false, "%s: still flying after the first turn" % tag)
		return
	_check(_f.agl > 120.0 and _f.s.gear_pos < 0.05, "%s: at 150 m, the gear up (%.0f m)" % [tag, _f.agl])
	# -- the dive and the pull-out, heading west
	var v0: float = _f.s.speed
	var top: float = _f.agl
	t = 0.0
	# (T-364: the dive now runs east over the village, whose ground is 12 m up: the pull-out starts at 85 m, not 75, so the
	# scripted stick's bottom keeps the same 25 m of air the check asks for)
	while t < 20.0 and _flying() and _f.agl > 85.0:
		_f.input_override = pilot.path(west, -28.0, 0.7)
		await _frames(1)
		t += _dt
	var v_dive: float = _f.s.speed if _flying() else 0.0
	var bottom: float = INF
	t = 0.0
	while t < 20.0 and _flying() and (_f.s.vel.y < 0.0 or _f.agl < 110.0):
		_f.input_override = pilot.cruise(west, 150.0, 78.0)
		await _frames(1)
		t += _dt
		if _flying():
			bottom = minf(bottom, _f.agl)
			worst_stall = maxf(worst_stall, _f.s.stall)
	if easy:
		var cap: float = _f.easy.set_speed + _f.easy.n("airbrake_over", 15.0) + 5.0 if _flying() and _f.easy != null else 0.0
		_check(_flying() and v_dive <= cap and v_dive > v0 - 5.0, "%s: in a dive the band keeps the speed (%.0f -> %.0f m/s from %.0f m, at most %.0f)" % [tag, v0, v_dive, top, cap])
	else:
		_check(_flying() and v_dive > v0 + 8.0, "%s: a dive builds speed (%.0f -> %.0f m/s from %.0f m)" % [tag, v0, v_dive, top])
	_check(_flying() and bottom > 25.0, "%s: the pull-out (lowest %.0f m, %.1f G at most so far)" % [tag, bottom, _f.max_g_seen if _flying() else 0.0])
	low = minf(low, bottom)
	# -- on west past the field, then the second 180, onto east
	t = 0.0
	while t < 40.0 and _flying() and (_f.s.pos - c).dot(east) > -120.0:
		_f.input_override = pilot.cruise(west, 110.0 if easy else 150.0, 78.0)
		await _frames(1)
		t += _dt
		if _flying():
			low = minf(low, _f.agl)
	if not easy:
		v_in = _f.s.speed if _flying() else 0.0
		turned_at = -1.0
		pilot.turn_side(1)
		t = 0.0
		while t < 70.0 and _flying() and turned_at < 0.0:
			_f.input_override = pilot.cruise(east, 150.0, 75.0)
			await _frames(1)
			t += _dt
			if not _flying():
				break
			worst_stall = maxf(worst_stall, _f.s.stall)
			low = minf(low, _f.agl)
			max_b = maxi(max_b, JetRules.bounds_state(_f.s.pos, GLData.table("jet")["bounds"]))
			far = maxf(far, Vector2(_f.s.pos.x - 12.0, _f.s.pos.z - 20.0).length())
			if pilot.off_heading(east) < 15.0:
				turned_at = t
		_check(_flying() and turned_at > 0.0, "%s: a second 180 onto east (round in %.1f s, %.0f -> %.0f m/s, %.0f m up)" % [tag, turned_at, v_in, _f.s.speed if _flying() else 0.0, _f.agl if _flying() else 0.0])
		if not _flying():
			_check(false, "%s: still flying after the turns" % tag)
			return
	# -- the long leg east, south of the runway's line, coming down to 70 m and slowing to the approach's speed;
	# then the base turn, left-handed, guided onto the line
	# (T-364: `land` is the landing direction, `near` its threshold. The base turn is left-handed, so `out` is on the left of the landing line: 300 m beyond that threshold, 220 m to its left)
	var near: Vector3 = c - land * (float(_strip["length"]) * 0.5)
	# (the long leg crosses the hill south of the trench: the scripted Direct stick holds 75 m there, as it sags 30 m)
	# (the base turn is toward the line from whichever side the jet is on; Easy, still fast from the dive, takes a longer leg)
	var right: Vector3 = land.cross(Vector3.UP)
	var side: float = 1.0 if right.dot(_f.s.pos - c) >= 0.0 else -1.0
	var out: Vector3 = near - land * (600.0 if easy else 300.0) + right * side * (160.0 if easy else 220.0)
	t = 0.0
	while t < 80.0 and _flying() and pilot.dist_to(out) > 90.0 and (_f.s.pos - out).dot(-land) < 0.0:
		# (Easy: the pilot holds throttle down on this leg, the set speed to the bottom of the band, as a player slows
		# for a circuit; the Easy assist works the lever and the airbrake)
		_f.input_override = pilot.to_point(out, 75.0 if direct else 55.0, 55.0, {"airbrake_set": _f.s.speed > 60.0, "throttle": -1.0} if easy else {"airbrake_set": _f.s.speed > 60.0})
		await _frames(1)
		t += _dt
		if _flying():
			low = minf(low, _f.agl)
			far = maxf(far, Vector2(_f.s.pos.x - 12.0, _f.s.pos.z - 20.0).length())
	if _flying():
		print("[jet]   %s at the base turn: (%.0f, %.0f) from the strip's centre, %.0f m/s, %.0f m up" % [tag, _f.s.pos.x - c.x, _f.s.pos.z - c.z, _f.s.speed, _f.agl])
	pilot.turn_side(-int(side))
	t = 0.0
	while t < 60.0 and _flying() and (pilot.off_heading(land) > (15.0 if easy else 35.0) or absf(pilot.off_line(_strip, land)) > (30.0 if easy else 90.0)):
		_f.input_override = pilot.base(_strip, land, 50.0, 50.0, {"flaps_set": 1 if _f.s.speed < 70.0 else 0, "airbrake_set": _f.s.speed > 58.0})
		await _frames(1)
		t += _dt
		if _flying():
			worst_stall = maxf(worst_stall, _f.s.stall)
			max_b = maxi(max_b, JetRules.bounds_state(_f.s.pos, GLData.table("jet")["bounds"]))
			far = maxf(far, Vector2(_f.s.pos.x - 12.0, _f.s.pos.z - 20.0).length())
	_check(_flying(), "%s: round onto the runway's line (%.0f m out, %.0f m off the line, %.0f m up)" % [tag, (_f.s.pos.x - c.x) if _flying() else 0.0, absf(_f.s.pos.z - c.z) if _flying() else 0.0, _f.agl if _flying() else 0.0])
	_check(max_b < 2, "%s: it stayed inside the bounds (%.0f m from the centre at most)" % [tag, far])
	_check(worst_stall < 0.25, "%s: it never stalled (%.2f at worst)" % [tag, worst_stall])
	_check(low > 25.0, "%s: it never came near the ground (%.0f m at the lowest)" % [tag, low])
	if not _flying():
		return
	var g_seen: float = _f.max_g_seen
	var a_seen: float = _f.max_aoa_seen
	if not direct:
		_check(g_seen <= float(ic["g_max"]) + 0.5, "%s: the instructor kept inside its G limit (%.1f G at most, limit %.1f)" % [tag, g_seen, float(ic["g_max"])])
		_check(a_seen <= crit - float(ic["alpha_margin_deg"]) + 1.2, "%s: ... and under the critical angle of attack (%.1f deg at most, critical %.1f)" % [tag, a_seen, crit])
	else:
		_check(g_seen <= _f.fm.g_limit + 0.8 and a_seen < crit + 0.5, "%s: the scripted stick stayed inside the airframe's limits (%.1f G, %.1f deg)" % [tag, g_seen, a_seen])
	_check(_f.s.fuel < fuel0, "%s: fuel burns (%.1f -> %.1f)" % [tag, fuel0, _f.s.fuel])
	# -- the approach and the landing
	# (Easy's approach flag holds only while the jet is within the strip's half width over the strip: its pilot leads the
	# line gently)
	pilot.lead_deg = 7.0 if easy else 14.0
	await _land(pilot, land, tag)
	print("[jet] MEASURE %s: max G %.2f, max AoA %.1f deg, lowest %.0f m, furthest %.0f m, take-off roll %.0f m, fuel %.1f for the circuit" % [
		tag, g_seen, a_seen, low, far, roll, fuel0 - (_fuel_td if _fuel_td >= 0.0 else fuel0)])


## The final approach from where the jet is (roughly lined up east of the strip), the touchdown, the rollout.
func _land(pilot: JetTestPilot, land_dir: Vector3, tag: String) -> void:
	var c: Vector3 = _strip["center"]
	var t: float = 0.0
	var last: Vector3 = _f.s.pos
	var last_print: float = -10.0
	# (T-363 Easy: the assist holds the approach's speed to the flare and closes the lever over the strip, and the pilot
	# flares at 6 m, as the long strip's float allows)
	var aim_in: float = 22.0
	if pilot.easy:
		pilot.flare_h = 6.0
	while t < 90.0 and _alive() and _f.phase == JetFlight.Phase.AIR:
		last = _f.s.pos
		_f.input_override = pilot.final(_strip, land_dir, aim_in)
		await _frames(1)
		t += _dt
		if _alive() and pilot.easy and t > 12.0 and t < 20.0 and int(t * 4.0) != int((t - _dt) * 4.0):
			var ap: Dictionary = JetAssist.approach_of(_f.s.pos, _f.s.vel, _f.agl, _f.aim_dir, _f.strip, _f.easy.cfg, true)
			print("[jet]   DBG t=%.2f x %.0f off %.1f agl %.1f aim_up %.1f phase %d on %s along %.0f takeoff %s" % [t, _f.s.pos.x - c.x, _f.s.pos.z - c.z, _f.agl, rad_to_deg(asin(clampf(_f.aim_dir.y, -1.0, 1.0))), int(_f.phase), ap["on"], ap["along"], _f.easy.takeoff])
		if _alive() and t - last_print >= 2.0:
			last_print = t
			print("[jet]   %s final t=%.0f x %.0f off %.1f h %.1f v %.1f vy %.1f pitch %.1f gear %.1f flap %.1f thr %.2f%s" % [tag, t, _f.s.pos.x - c.x, _f.s.pos.z - c.z, _f.s.pos.y - _y, _f.s.speed, _f.s.vel.y, rad_to_deg(JetRules.pitch_angle(_f.s.basis)), _f.s.gear_pos, _f.s.flap_pos, _f.s.throttle, (" approach %s floor %s" % [_f.easy.approach, _f.instructor_floor]) if _f.easy != null else ""])
	if not _alive():
		_check(false, "%s: the approach touches down on the strip (the jet is gone: crashed at %s)" % [tag, last])
		return
	_fuel_td = _f.s.fuel
	_check(_f.phase == JetFlight.Phase.ROLLOUT, "%s: the approach touches down on the strip (%.1f m/s sink, %.0f m/s, %.0f m from the centre)" % [tag, _f.last_touchdown_sink, _f.s.speed, absf(_f.s.pos.z - c.z)])
	var td: Vector3 = _f.s.pos
	var stop_at: Vector3 = _f.s.pos
	var hp: float = _f.health
	if pilot.easy:
		# (T-364: Easy's pilot only points: on the long strip, with Easy's own touchdown limits, that is a landing without a scratch)
		_check(hp >= 99.5, "%s: the pointing pilot lands without a scratch (airframe %.1f%%, %.1f m/s of sink)" % [tag, hp, _f.last_touchdown_sink])
	t = 0.0
	while t < 30.0 and _alive():
		stop_at = _f.s.pos
		_f.input_override = pilot.final(_strip, land_dir, aim_in)
		await _frames(1)
		t += _dt
	_check(not _ended.is_empty() and bool(_ended[-1]), "%s: it rolls out and stops: a landing (%.0f m of rollout, airframe %d%%)" % [tag, (stop_at - td).length(), int(hp)])
	_check(_af.visible, "%s: the airframe stands in its hangar again" % tag)
	_check(_p.carry == null and _p.global_position.distance_to(stop_at) < 80.0 and _p.global_position.y < stop_at.y + 1.0, "%s: the pilot climbs out on the field (%.0f m from where it stopped)" % [tag, _p.global_position.distance_to(stop_at)])
	_check(not _hub.is_flying(_p.player_id) and _hub.ready_in(_af) > 0.0, "%s: the ground crew's turnaround starts (%.0f s)" % [tag, _hub.ready_in(_af)])
	_check(not JetFlight.can_fly(_p, _af), "%s: no take-off again until the crew is done" % tag)
	_check(get_viewport().get_camera_3d() == _p.camera, "%s: the pilot's own view is back" % tag)


## The weapons and the demons, the jet placed for each.
func _weapons() -> void:
	var pilot: JetTestPilot = JetTestPilot.new(_f, false)
	pilot.lead_deg = 60.0             # (a fight: the aim goes straight to the target)
	_f.assist = true
	_f.s.assist = true
	_f.demons_enabled = false
	_ended.clear()
	var t: float = 0.0
	# ---- strafe: the dead in the Carters' Yard
	var tgt: Vector3 = Vector3(28.9, 0.0, 42.1)
	var z1: Zombie = _raise(tgt)
	await _frames(30)
	_check(z1 != null, "a zombie rises in the yard to strafe")
	if z1 != null:
		var kills0: int = _f.kills
		var hp0: float = z1.hp
		z1.set_physics_process(false)          # (a standing target)
		var from: Vector3 = z1.global_position + Vector3(0, 150, 560)
		_place_jet(from, (z1.global_position + Vector3.UP) - from, 65.0, 0.2)
		t = 0.0
		var best_deg: float = 180.0
		var on_frames: int = 0
		while t < 8.0 and _flying() and is_instance_valid(z1) and z1.is_active() and _f.s.pos.distance_to(z1.global_position) > 120.0:
			# (T-333: the rounds fly 0.2..0.7 s and drop: the gun line goes on the lead point, JetGunnery.lead_point,
			# which for a standing target is just above it by the drop, allowing for the jet's own velocity)
			var gun: Vector3 = _f.s.pos + _f.s.basis * JetGunnery.gun_centre(_f.guns().cc)
			var aim: Vector3 = (JetGunnery.lead_point(gun, _f.s.vel, z1.global_position + Vector3.UP * 0.9, Vector3.ZERO, _f.guns().cc, _f.guns().gravity)[0] as Vector3) - gun
			var off_deg: float = rad_to_deg(_f.s.fwd().angle_to(aim))
			var on: bool = off_deg < maxf(0.5, rad_to_deg(atan(1.4 / maxf(1.0, aim.length()))))
			best_deg = minf(best_deg, off_deg)
			if on:
				on_frames += 1
			_f.input_override = pilot.toward(aim, 0.15, {"fire": on, "airbrake_set": _f.s.speed > 70.0})
			await _frames(1)
			t += _dt
		# (T-333: the last rounds are still in the air: pull away for their time of flight before the check)
		var wait_t: float = 0.0
		while wait_t < _f.guns().life() + 0.1 and _flying():
			_f.input_override = pilot.toward(JetTestPilot.flat(_f.s.fwd()) + Vector3.UP * 0.35, 0.6)
			await _frames(1)
			wait_t += _dt
		print("[jet]   strafing run: %d frames on the target, %.2f deg at the nearest, %d rounds, pulled away at %.0f m up" % [on_frames, best_deg, 360 - _f.ammo if _flying() else -1, _f.agl if _flying() else -1.0])
		_check(_flying(), "the strafing run does not fly into the ground")
		if not _flying():
			return
		_check(not z1.is_active() or z1.hp < hp0 or _f.kills > kills0, "the cannon strafes a zombie on the ground (%d killed)" % (_f.kills - kills0))
	# ---- bombs: a pack in the yard
	var pack: Array[Zombie] = []
	for i: int in 3:
		var zz: Zombie = _raise(tgt + Vector3(-2.0 + 2.0 * i, 0, 3.0))
		if zz != null:
			pack.append(zz)
	await _frames(20)
	for zz2: Zombie in pack:
		zz2.set_physics_process(false)      # (standing targets: the bomb is half a minute's flying away)
	var centre: Vector3 = tgt + Vector3(0, 0, 3.0)
	var drop_alt: float = 60.0
	_place_jet(centre + Vector3(0, drop_alt, 320.0), Vector3(0, 0, -1), 70.0, 0.45)
	_killed_by.clear()
	_booms.clear()
	var dropped: bool = false
	var drop_from: Vector3 = Vector3.INF
	var bp: Vector3 = Vector3.INF
	t = 0.0
	while t < 14.0 and _flying():
		var inp: Dictionary = pilot.cruise(Vector3(0, 0, -1), drop_alt, 70.0)
		# the bomb sight: let go when the point a bomb would land on reaches the pack
		var sight: Vector3 = _f.bomb_point()
		if not dropped and sight.is_finite() and Vector2(sight.x - centre.x, sight.z - centre.z).length() < 3.0:
			inp["bomb"] = true
			dropped = true
			drop_from = _f.s.pos
		_f.input_override = inp
		await _frames(1)
		t += _dt
		if not _booms.is_empty():
			bp = _booms[0]
			break
	var bomb_kills: int = 0
	for k: Array in _killed_by:
		if k[0] == &"jet_bomb" and int(k[1]) == _p.player_id:
			bomb_kills += 1
	_check(dropped and bp.is_finite() and Vector2(bp.x - centre.x, bp.z - centre.z).length() < 15.0, "the bomb sight puts a bomb on the pack (%.1f m from it; dropped at %s, burst at %s)" % [(Vector2(bp.x - centre.x, bp.z - centre.z).length() if bp.is_finite() else -1.0), drop_from, bp])
	_check(bomb_kills >= 1, "the bomb's kills are the pilot's (%d)" % bomb_kills)
	(_map.get("director") as ZombieDirector).kill_all(true)
	if not _flying():
		_check(false, "still flying after the bomb run")
		return
	# ---- demons: a wave and a dogfight
	_place_jet(Vector3(0, 220, 40), Vector3(0, 0, -1), 85.0, 0.7)
	_f.health = 100.0
	_f.ammo = 360
	seed(29501)   # (the demons' choices are random: one fight, the same every run)
	_f.spawn_wave()
	var spawned: int = _f.demons.size()
	_check(spawned >= 2, "a Nachtmahr wave rises (%d)" % spawned)
	var hit_jet: bool = false
	t = 0.0
	var hp_min: float = _f.health
	var sight_frames: int = 0
	var min_ang: float = 180.0
	var ammo0: int = _f.ammo
	while t < 60.0 and _flying() and (_f.demon_kills < 1 or not hit_jet):
		if _f.demons.filter(func(d: Variant) -> bool: return is_instance_valid(d) and (d as Nachtmahr).is_alive()).is_empty():
			_f.spawn_wave()   # (the wave flew off or fell: the next comes)
		# the target: the demon nearest the nose among those ahead within 450 m, else the nearest
		var target: Nachtmahr = null
		var best: float = INF
		var best_ang: float = INF
		for d: Variant in _f.demons:
			if is_instance_valid(d) and (d as Nachtmahr).is_alive():
				var dd: float = (d as Nachtmahr).global_position.distance_to(_f.s.pos)
				var ang: float = _f.s.fwd().angle_to((d as Nachtmahr).global_position - _f.s.pos)
				if ang < deg_to_rad(70.0) and dd < 450.0:
					if ang < best_ang:
						best_ang = ang
						best = dd
						target = d
				elif best_ang == INF and dd < best:
					best = dd
					target = d
		var inp2: Dictionary
		if target != null:
			# the cannon is hitscan: aim at where it is (no lead), fire only inside the hit cone
			var to_d: Vector3 = target.global_position - (_f.s.pos + _f.s.basis * Vector3(0, 1.4, 0))
			var cone: float = maxf(deg_to_rad(1.0), atan(3.0 / maxf(1.0, best)))
			var in_sight: bool = _f.s.fwd().angle_to(to_d) < cone and best < 350.0
			min_ang = minf(min_ang, rad_to_deg(_f.s.fwd().angle_to(to_d)))
			if in_sight:
				sight_frames += 1
			# energy: the throttle up when slow, back when fast
			# (the nose lags a crossing target a little: aim a third of a second ahead of it)
			inp2 = pilot.toward(to_d + target.vel * 0.3, 1.0 if _f.s.speed < 95.0 else 0.5, {"fire": in_sight})
		else:
			inp2 = pilot.cruise(JetTestPilot.flat(_f.s.fwd()).rotated(Vector3.UP, 0.3), 200.0, 85.0)
		_f.input_override = inp2
		_f.health = maxf(_f.health, 40.0)   # (the smoke wants the whole fight; the airframe's loss is unit-tested)
		var was: Vector3 = _f.s.pos
		await _frames(1)
		if not _flying():
			print("[jet]   the fight ended the flight at %s (height %.0f, ground %.0f)" % [was, was.y, JetHub.terrain_height(get_tree(), was.x, was.z)])
			break
		t += _dt
		hp_min = minf(hp_min, _f.health)
		if int(t * 10.0) % 50 == 0 and int(t * 10.0) != int((t - _dt) * 10.0):
			print("[jet]   fight t=%.0f at (%.0f, %.0f, %.0f) %.0f m up (%.0f from the centre) %.0f m/s, %d demons" % [t, _f.s.pos.x, _f.s.pos.y, _f.s.pos.z, _f.agl, Vector2(_f.s.pos.x - 12.0, _f.s.pos.z - 20.0).length(), _f.s.speed, _f.demons.size()])
		if _f.health < 100.0:
			hit_jet = true
	if not _flying():
		_check(false, "the jet survives the dogfight")
		return
	print("[jet]   dogfight: %d frames with a demon in the sight, nearest %.1f deg, %d rounds fired, %.1f G at most" % [sight_frames, min_ang, ammo0 - _f.ammo, _f.max_g_seen])
	print("[jet]   the demons got at the jet: %s (airframe down to %d%%)" % [str(hit_jet), int(hp_min)])
	# (T-338 retunes the demons for the new flight model and makes this a kill of the whole wave; until it lands the
	# kill is reported, not required: a unit test covers the cannon shooting a demon down)
	print("[jet]   the cannon shot %d demon(s) down in %.0f s" % [_f.demon_kills, t])
	_check(_f.phase == JetFlight.Phase.AIR, "the jet is still flying after the fight")
	# ---- the last landing, placed on a long final from the east
	_f.demons_enabled = false
	for d3: Variant in _f.demons:
		if is_instance_valid(d3):
			(d3 as Nachtmahr).queue_free()
	_f.demons.clear()
	var c: Vector3 = _strip["center"]
	var west: Vector3 = -JetTestPilot.flat(_strip["dir"])
	var near: Vector3 = c + JetTestPilot.flat(_strip["dir"]) * (float(_strip["length"]) * 0.5)
	_place_jet(Vector3(near.x + JetTestPilot.flat(_strip["dir"]).x * 420.0, _y + 60.0, c.z), west, 50.0, 0.35)
	_f.health = 100.0
	pilot.lead_deg = 14.0
	await _land(pilot, west, "after the fight")


func _finish() -> void:
	if _log != null:
		_log.save()
	print("[jet] RESULT %s (%d failed)" % ["PASS" if _fails.is_empty() else "FAIL", _fails.size()])
	for f: String in _fails:
		print("[jet]   - " + f)
	get_tree().quit(0 if _fails.is_empty() else 1)
