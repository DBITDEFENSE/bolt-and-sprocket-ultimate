extends Node
## UPDATE 27 (T-370, section 10): the flight soak. A scripted pilot (JetTestPilot) flies whole SORTIES on real Map 0,
## headless and seeded, one fresh map per sortie:
##   take off -> hunt the Nachtmahre for `--hunt` seconds (the nose cannon; the novice's lag and wander on its aim) ->
##   drop two bombs on a marked ground target (the bomb sight; up to four passes) -> force a rocket launch with the
##   console's `v2 launch` and shoot at it -> fly the pattern and land (odd sorties by pointing, even ones with the
##   auto-land key; `--land=point|auto|alternate`).
## One `[soak]` line per sortie, a table (per sortie and the totals), RESULT (always PASS: it measures, it does not
## judge). The gear coming down above 300 km/h (83.3 m/s) is counted over the whole sortie (the Easy approach used to
## switch on while the jet flew low toward the strip, shooting; `approach_combat_hold_s` is the hold).
##   godot --headless --audio-driver Dummy --fixed-fps 60 --path . res://gravelight/tools_src/flight_soak.tscn -- \
##       --sorties=10 --level=easy --hunt=90 [--old-demons] [--pilot=novice|skilled] [--out=<path.md>]
## --old-demons: the demons' UPDATE 23 numbers (hit_radius 2.4, evade_s 1.4, gap_s 18, alive_cap 8 on every level) written
## into the jet table at run time: the BEFORE of the demon part when run on `--level=direct`.

const MAP: String = "res://gravelight/maps/map00_crossroads/map00.tscn"
const DUMMY: String = "res://gravelight/tests/fixtures/jet_target_dummy.gd"
const TICK: float = 1.0 / 60.0
const GEAR_SPEED_MPS: float = 83.33          # 300 km/h
const BOMB_SPOT: Vector3 = Vector3(28.9, 0.0, 42.1)
const BOMB_ALT_M: float = 65.0
const BOMB_DROP_TOL_M: float = 9.0           # the pilot lets go when the sight's point is this close to the mark
const BOMB_NEAR_M: float = 15.0              # "within 15 m" is the table's hit
const BOMBS_WANTED: int = 2
const BOMB_PASSES: int = 5
const SHOT_CONE_DEG: float = 8.0
const BOUNDS_CENTRE: Vector2 = Vector2(12.0, 20.0)   # jet.json bounds.center
const BREAK_OFF_M: float = 700.0             # jet.json bounds.warn_m is 800: a pilot turns home before it
const MIN_AMMO_FOR_V2: int = 120             # topped up before the rocket (so the V2 step measures aim, not the hunt's ammo)

var sorties: int = 10
var level: String = "easy"
var hunt_s: float = 90.0
var scale: float = 1.0
var pilot_kind: String = "novice"
var land_mode: String = "alternate"
var old_demons: bool = false
var out_path: String = ""
var seed0: int = 1
var verbose: bool = false
var phases: PackedStringArray = ["hunt", "bombs", "rocket", "land"]   # --phases=land (a short run of the landing alone)

var _map: Node3D
var _p: Player
var _af: Ho229Airframe
var _hub: JetHub
var _f: JetFlight
var _rl: RocketLaunch
var _jp: JetTestPilot
var _strip: Dictionary = {}
var _rows: Array = []
var _ended: Array = []
var _booms: Array = []
var _gear_events: Array = []      # [speed m/s, phase name] each time the gear went down above 300 km/h
var _gear_prev: bool = false
var _t: float = 0.0               # sortie clock (game seconds)
var _last: Dictionary = {}        # the last tick's state (the wreck's where and why)
var _old_demons_saved: Dictionary = {}


func _ready() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--sorties="):
			sorties = int(a.get_slice("=", 1))
		elif a.begins_with("--level="):
			level = a.get_slice("=", 1)
		elif a.begins_with("--hunt="):
			hunt_s = float(a.get_slice("=", 1))
		elif a.begins_with("--scale="):
			scale = float(a.get_slice("=", 1))
		elif a.begins_with("--pilot="):
			pilot_kind = a.get_slice("=", 1)
		elif a.begins_with("--land="):
			land_mode = a.get_slice("=", 1)
		elif a.begins_with("--seed="):
			seed0 = int(a.get_slice("=", 1))
		elif a.begins_with("--out="):
			out_path = a.get_slice("=", 1)
		elif a == "--old-demons":
			old_demons = true
		elif a.begins_with("--phases="):
			phases = a.get_slice("=", 1).split(",")
		elif a == "--verbose":
			verbose = true
	ProfileSave.path = "user://_qa_flight_soak_profile.json"
	ProfileSave.profile = ProfileSave.new_profile()
	_run.call_deferred()


func _frames(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


func _say(s: String) -> void:
	print("[soak] " + s)


func _phase(what: String) -> void:
	if verbose:
		_say("   t=%.0f (%d ms wall): %s" % [_t, Time.get_ticks_msec(), what])


func _run() -> void:
	Engine.max_physics_steps_per_frame = 64
	if old_demons:
		var dm: Dictionary = GLData.table("jet").get("demons", {})
		dm["hit_radius"] = 2.4
		dm["evade_s"] = 1.4
		dm["gap_s"] = 18.0
		dm["alive_cap"] = {"easy": 8, "assisted": 8, "direct": 8}
		_say("the demons' UPDATE 23 numbers are on: hit radius 2.4, evade 1.4 s, gap 18 s, 8 alive")
	_say("level %s, pilot %s, %d sorties, hunt %.0f s, landing %s, seed %d" % [level, pilot_kind, sorties, hunt_s, land_mode, seed0])
	for n: int in sorties:
		var how: String = land_mode
		if how == "alternate":
			how = "point" if n % 2 == 0 else "auto"
		await _sortie(n + 1, how)
	_report()
	Engine.time_scale = 1.0
	get_tree().quit(0)


func _load_map() -> bool:
	if _map != null and is_instance_valid(_map):
		_map.queue_free()
		await _frames(3)
	Campaign.reset()
	GameState.bot_count = 0
	_map = (load(MAP) as PackedScene).instantiate() as Node3D
	get_tree().root.add_child(_map)
	get_tree().current_scene = _map
	await _frames(12)
	_p = _map.get_node("Player1") as Player
	RoundManager.stop()
	GameState.god_mode = false
	for zn: StringName in [&"YARD", &"GROUNDS", &"STABLE", &"FORSTWEG", &"STELLUNG", &"SCHNEISE", &"FLUGFELD", &"HALLE_EINS", &"HALLE_ZWEI"]:
		GameState.open_zone(zn)
	_hub = JetHub.find(get_tree())
	_af = _map.get_node_or_null("Gameplay/Ho229") as Ho229Airframe
	_rl = _map.find_child("RocketLaunch", true, false) as RocketLaunch
	if _af == null or _hub == null:
		return false
	for pid: StringName in Ho229Airframe.PARTS:
		_af.install(pid, true)
	await _frames(5)
	_strip = _af.runway()
	var op: InnOpening = _map.find_child("InnOpening", true, false) as InnOpening
	if op != null:
		op.cancel()
	(_map as MapRoot).director.kill_all(true)
	GLConsole.run("open_doors")
	return true


func _board() -> bool:
	GLSettings.values["jet_assist_level"] = level
	_hub.set_turnaround(_af, 0.0)
	await _frames(2)
	_p.global_position = _af.global_position + _af.global_basis.x * -6.0 + Vector3.UP * 0.2
	await _frames(3)
	_af.interact(_p)
	await _frames(3)
	_f = _p.carry as JetFlight
	if _f == null:
		return false
	JetAssist.apply(_f, StringName(level))
	_f.ended.connect(func(l: bool) -> void: _ended.append(l))
	_f.demons_enabled = true
	return true


## One tick of the flight with `inp`; false once the flight is over.
func _step(inp: Dictionary) -> bool:
	if not is_instance_valid(_f) or _f.phase == JetFlight.Phase.DONE:
		return false
	_f.input_override = inp
	await get_tree().physics_frame
	_t += TICK
	if not is_instance_valid(_f):
		return false
	_last = {"pos": _f.s.pos, "agl": _f.agl, "speed": _f.s.speed, "vy": _f.s.vel.y, "health": _f.health, "phase": _f.phase,
		"gear": _f.s.gear_down, "bank": rad_to_deg(JetRules.bank_angle(_f.s.basis)), "t": _t,
		"crashed": _f.crashed, "bailed": _f.bailed, "bounces": _f.bounces}
	var g: bool = _f.s.gear_down
	if g and not _gear_prev and _f.s.speed > GEAR_SPEED_MPS and _f.phase == JetFlight.Phase.AIR:
		_gear_events.append([_f.s.speed, str(JetFlight.Phase.keys()[_f.phase]), _t])
	_gear_prev = g
	return _f.phase != JetFlight.Phase.DONE


func _flying() -> bool:
	return is_instance_valid(_f) and _f.phase == JetFlight.Phase.AIR


func _ground(x: float, z: float) -> float:
	return JetHub.terrain_height(get_tree(), x, z)


func _marker(at: Vector3) -> Node3D:
	var d: Node3D = (load(DUMMY) as GDScript).new() as Node3D
	d.name = "SoakMark"
	d.set("hp", 10.0)
	d.set("air", false)
	d.set("lockable", false)
	d.set("radius", 3.0)
	_map.add_child(d)
	d.global_position = at
	return d


func _sortie(n: int, how: String) -> void:
	var sd: int = seed0 * 1000 + n
	seed(sd)
	_ended.clear()
	_booms.clear()
	_gear_events.clear()
	_gear_prev = false
	_t = 0.0
	_last = {}
	var row: Dictionary = {"n": n, "seed": sd, "level": level, "landing": how, "took_off": false, "kills": 0, "fired": 0, "hits": 0,
		"hit_rate": 0.0, "bombs_dropped": 0, "bombs_near": 0, "bomb_best": -1.0, "v2": false, "v2_state": "-", "landed": false, "wreck": false,
		"end": "", "health": 0.0, "where": "", "gear_fast": 0, "t_end": 0.0, "ammo_after_hunt": -1, "bounces": 0}
	if not await _load_map():
		row["end"] = "no map or airframe"
		_rows.append(row)
		return
	GLBus.explosion.connect(_on_boom)
	var ok: bool = await _fly(n, how, row)
	if GLBus.explosion.is_connected(_on_boom):
		GLBus.explosion.disconnect(_on_boom)
	Engine.time_scale = 1.0
	row["gear_fast"] = _gear_events.size()
	row["t_end"] = _t
	if not _ended.is_empty():
		row["landed"] = bool(_ended[-1])
		if not bool(row["landed"]):
			row["wreck"] = true   # (ended without a landing: the airframe went down; _last may be a tick behind the flags)
			row["end"] = "crashed"
	if not _last.is_empty():
		row["health"] = float(_last["health"])
		row["bounces"] = int(_last["bounces"])
		row["wreck"] = bool(row["wreck"]) or bool(_last["crashed"]) or bool(_last["bailed"])
		if bool(_last["bailed"]):
			row["end"] = "bailed (airframe lost)"
		elif bool(row["landed"]):
			row["end"] = "landed"
		if not bool(row["landed"]):
			var ps: Vector3 = _last["pos"]
			row["where"] = "(%.0f, %.0f, %.0f) %.0f m up, %.0f m/s, sink %.1f, phase %s, t %.0f s" % [ps.x, ps.y, ps.z, float(_last["agl"]), float(_last["speed"]), -float(_last["vy"]), str(JetFlight.Phase.keys()[int(_last["phase"])]), float(_last["t"])]
	if row["end"] == "":
		row["end"] = "no landing (still flying or stopped at the time limit)" if ok else "stopped early"
	_rows.append(row)
	_say("sortie %2d (%s landing, seed %d): took off %s, demons killed %d, hits %d/%d (%.1f%%), bombs near %d/%d (best %.1f m), rocket %s, %s, airframe %.0f, gear above 300 km/h %d%s" % [
		n, how, sd, str(row["took_off"]), int(row["kills"]), int(row["hits"]), int(row["fired"]), 100.0 * float(row["hit_rate"]), int(row["bombs_near"]),
		int(row["bombs_dropped"]), float(row["bomb_best"]), str(row["v2_state"]), str(row["end"]), float(row["health"]), int(row["gear_fast"]),
		(" at " + str(row["where"])) if str(row["where"]) != "" else ""])


func _on_boom(pos: Vector3, _r: float) -> void:
	_booms.append([pos, _t])


func _fly(n: int, how: String, row: Dictionary) -> bool:
	if not await _board():
		row["end"] = "could not board"
		return false
	var east: Vector3 = JetTestPilot.flat(_strip["dir"])
	_jp = JetTestPilot.new(_f, level == "direct", level == "easy")
	_jp.lead_deg = 22.0
	Engine.time_scale = scale
	# ---- 1: take off and climb
	var t0: float = _t
	while _t - t0 < 70.0 and _f.phase == JetFlight.Phase.ROLL:
		if not await _step(_jp.take_off(east)):
			break
	row["took_off"] = _flying()
	if not _flying():
		row["end"] = "did not take off (phase %s)" % (str(JetFlight.Phase.keys()[_f.phase]) if is_instance_valid(_f) else "gone")
		return false
	t0 = _t
	while _t - t0 < 60.0 and _flying() and _f.agl < 180.0:
		if not await _step(_jp.cruise(east, 250.0, 85.0)):
			break
	if not _flying():
		return false
	# ---- 2: the hunt
	_phase("hunt")
	if phases.has("hunt"):
		await _hunt(row)
	if not _flying():
		return false
	row["ammo_after_hunt"] = _f.ammo
	_f.ammo = maxi(_f.ammo, MIN_AMMO_FOR_V2)
	# ---- 3: the bombs
	_phase("bombs")
	if phases.has("bombs"):
		await _bombs(row)
	if not _flying():
		return false
	# ---- 4: the rocket
	_phase("rocket")
	if phases.has("rocket"):
		await _rocket(row)
	if not _flying():
		return false
	# ---- 5: the landing
	_phase("landing")
	await _land(how)
	return true


# ---------------------------------------------------------------- 2: hunt

func _hunt(row: Dictionary) -> void:
	var novice: bool = pilot_kind == "novice"
	var cc: Dictionary = GLData.table("jet").get("cannon", {})
	var guns: JetGunnery = _f.guns()
	var fired0: int = guns.fired
	var hits0: int = guns.hits_demon
	var kills0: int = _f.demon_kills
	var aim_f: Vector3 = -_f.s.basis.z
	var wander: Vector3 = Vector3.ZERO
	var on_t: float = 0.0
	var fire_hold: float = 0.0
	var t0: float = _t
	while _t - t0 < hunt_s and _flying():
		var tl: Array = JetTargets.all(get_tree()).filter(func(x: Node) -> bool: return x is Nachtmahr)
		var best: Node3D = null
		var bd: float = INF
		var bs: float = INF
		for x: Node in tl:
			var dv: Vector3 = (x as Node3D).global_position - _f.s.pos
			var d: float = dv.length()
			var score: float = d * (1.0 + 3.0 * (-_f.s.basis.z).angle_to(dv) / PI)
			if score < bs:
				bs = score
				bd = d
				best = x as Node3D
		var extra: Dictionary = {}
		var aim: Vector3
		if best != null:
			var info: Dictionary = JetTargets.info(best)
			var gun: Vector3 = _f.xf_now() * JetGunnery.gun_centre(cc)
			var lp: Array = JetGunnery.lead_point(gun, _f.s.vel, info["pos"], info["vel"], cc, 9.8)
			var want: Vector3 = ((lp[0] as Vector3) - _f.s.pos).normalized()
			if novice:
				var k: float = 1.0 - exp(-TICK / 0.7)
				aim_f = aim_f.slerp(want, k).normalized()
				wander += Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * deg_to_rad(1.2) * TICK * 6.0
				wander = wander.limit_length(deg_to_rad(3.0))
				aim = (aim_f + wander).normalized()
			else:
				aim = want
			var off: float = rad_to_deg((-_f.s.basis.z).angle_to(want))
			var cone: float = SHOT_CONE_DEG if novice else 4.0
			if off < cone and bd < float(cc.get("range_m", 600.0)) * 0.9:
				on_t += TICK
			else:
				on_t = 0.0
			var react: float = 0.3 if novice else 0.0
			if on_t > react or (fire_hold > 0.0 and off < cone * 1.6):
				extra["fire"] = true
				fire_hold = 0.25
			fire_hold = maxf(0.0, fire_hold - TICK)
		else:
			aim_f = -_f.s.basis.z
			var home: Vector3 = Vector3.ZERO - _f.s.pos
			home.y = 0.0
			aim = (-_f.s.basis.z) if home.length() < 1100.0 else home.normalized()
		var agl: float = _f.s.pos.y - _ground(_f.s.pos.x, _f.s.pos.z)
		var up_cap: float = 0.3 if _f.s.speed > 85.0 else (0.08 if _f.s.speed > 72.0 else -0.15)
		if agl > 600.0:
			up_cap = minf(up_cap, 0.0)
		aim = Vector3(aim.x, minf(aim.y, up_cap), aim.z).normalized()
		if agl < 200.0 and aim.y < 0.15:
			aim = Vector3(aim.x, 0.25, aim.z).normalized()
		if verbose and int(_t / TICK) % 600 == 0:
			_say("   t=%.0f hunt: spd %.0f agl %.0f health %.0f demons %d nearest %.0f m, nose off %.0f deg" % [_t, _f.s.speed, agl, _f.health, tl.size(), bd if best != null else -1.0, rad_to_deg((-_f.s.basis.z).angle_to(best.global_position - _f.s.pos)) if best != null else -1.0])
		if not await _step(_jp.toward(aim, 0.95 if _f.s.speed < 100.0 else 0.7, extra)):
			break
	if is_instance_valid(_f):
		row["kills"] = _f.demon_kills - kills0
		row["fired"] = guns.fired - fired0
		row["hits"] = guns.hits_demon - hits0
		row["hit_rate"] = float(row["hits"]) / maxf(1.0, float(row["fired"]))
		_f._clear_demons()
		_f.demons_enabled = false   # (the rest of the sortie is the bombs, the rocket and the landing)
		for x: Node in get_tree().get_nodes_in_group(&"nachtmahr"):
			x.queue_free()


# ---------------------------------------------------------------- 3: bombs

func _bombs(row: Dictionary) -> void:
	var spot: Vector3 = BOMB_SPOT
	spot.y = _ground(spot.x, spot.z)
	var mark: Node3D = _marker(spot + Vector3.UP * 0.8)
	var drops: Array = []     # [time, dist_to_mark or -1]
	var t0: float = _t
	var passes: int = 0
	var dropped_this_pass: bool = false
	var state: String = "setup"
	var run_head: Vector3 = Vector3.ZERO
	var bombs0: int = _f.bombs
	while _t - t0 < 160.0 and _flying() and passes <= BOMB_PASSES and (bombs0 - _f.bombs) < BOMBS_WANTED:
		var to_spot: Vector3 = spot - _f.s.pos
		var flat_d: float = Vector2(to_spot.x, to_spot.z).length()
		var inp: Dictionary
		if state == "setup":
			# a run-in point 600 m out (inside the flight bounds) along the line from the mark through the jet (or away from the centre when it is close)
			var away: Vector3 = JetTestPilot.flat(-to_spot)
			if flat_d < 500.0:
				away = JetTestPilot.flat(Vector3(spot.x, 0.0, spot.z) - Vector3(_f.s.pos.x, 0.0, _f.s.pos.z)) * -1.0
			var from_pt: Vector3 = spot + away * 600.0
			run_head = JetTestPilot.flat(spot - from_pt)
			inp = _jp.to_point(from_pt, 140.0, 80.0)
			if _jp.dist_to(from_pt) < 160.0:
				state = "run"
				passes += 1
				dropped_this_pass = false
		elif state == "run":
			var head: Vector3 = JetTestPilot.flat(spot - _f.s.pos)
			inp = _jp.cruise(head, BOMB_ALT_M, 70.0)
			var sp: Vector3 = _f.bomb_point()
			if not dropped_this_pass and sp.is_finite() and Vector2(sp.x - spot.x, sp.z - spot.z).length() < BOMB_DROP_TOL_M:
				inp["bomb"] = true
				dropped_this_pass = true
				drops.append([_t, -1.0])
			if flat_d < 60.0 or (dropped_this_pass and flat_d < 200.0):
				state = "out"
		else:
			var head2: Vector3 = JetTestPilot.flat(_f.s.fwd())
			inp = _jp.cruise(head2, 150.0, 80.0)
			if flat_d > 450.0:
				state = "setup"
		if not await _step(inp):
			break
	# let the last bomb land
	var t1: float = _t
	while _t - t1 < 6.0 and _flying():
		if not await _step(_jp.cruise(JetTestPilot.flat(_f.s.fwd()), 150.0, 80.0)):
			break
	var best: float = INF
	var near: int = 0
	for d: Array in drops:
		var dm: float = INF
		for b: Array in _booms:
			var bt: float = float(b[1])
			if bt >= float(d[0]) and bt <= float(d[0]) + 8.0:
				var bp: Vector3 = b[0]
				dm = minf(dm, Vector2(bp.x - spot.x, bp.z - spot.z).length())
		d[1] = dm
		if dm <= BOMB_NEAR_M:
			near += 1
		best = minf(best, dm)
	row["bombs_dropped"] = drops.size()
	row["bombs_near"] = near
	row["bomb_best"] = best if best < INF else -1.0
	if is_instance_valid(mark):
		mark.queue_free()


# ---------------------------------------------------------------- 4: the rocket

func _rocket(row: Dictionary) -> void:
	if _rl == null:
		row["v2_state"] = "no site"
		return
	# As smoke_v2_intercept does it: the pilot flies out beyond the Stellung, comes round onto its line, and once on the
	# approach inside 800 m the console's `v2 launch` starts the sequence with its lift-off set to come as the pilot
	# reaches gun range (a launch the pilot has been warned of a minute before: the table's clock is shortened, the
	# climb window is the table's own).
	_rl.cfg = _rl.cfg.duplicate(true)
	var site: Vector3 = _rl.global_position
	var launches0: int = _rl.intercepts
	var window: float = V2Schedule.window_s(0)
	var state: String = "go"
	var launched: bool = false
	var lifted: bool = false
	var firing: bool = false
	var lift_t: float = -1.0
	var t0: float = _t
	var t_launch: float = -1.0
	if verbose:
		_say("   rocket: site %s, jet %s, %.0f m from the bounds' centre" % [str(site), str(_f.s.pos), Vector2(_f.s.pos.x - BOUNDS_CENTRE.x, _f.s.pos.z - BOUNDS_CENTRE.y).length()])
	while _t - t0 < 200.0 and _flying() and _rl.phase != RocketLaunch.Phase.GONE and _rl.intercepts == launches0:
		var to_site: Vector3 = site - _f.s.pos
		var near: float = Vector2(to_site.x, to_site.z).length()
		var inp: Dictionary
		if launched and Vector2(_f.s.pos.x - BOUNDS_CENTRE.x, _f.s.pos.z - BOUNDS_CENTRE.y).length() > BREAK_OFF_M:
			if verbose:
				_say("   rocket: broke off at %s (state %s, launched %s)" % [str(_f.s.pos), state, str(launched)])
			break   # (the chase has reached the edge of the flight bounds: a pilot gives it up and turns for home)
		if launched and _rl._lift_t >= 0.0 and _rl.target_mode() == &"air":
			if not lifted:
				lifted = true
				lift_t = _t - t_launch
			var aim_at: Vector3 = _rl.rocket_center() + _rl.rocket_velocity() * clampf((_rl.rocket_center() - _f.s.pos).length() / 620.0, 0.05, 1.0)
			var to_t: Vector3 = aim_at - (_f.s.pos + _f.s.basis * Vector3(0, 1.4, 0))
			var rd: float = to_t.length()
			var cone: float = maxf(deg_to_rad(1.6), atan(4.0 / maxf(1.0, rd)))
			var in_sight: bool = _f.s.fwd().angle_to(to_t) < cone * (2.0 if firing else 1.0) and rd < 480.0
			firing = in_sight
			inp = _jp.toward(to_t, 0.4 if rd < 600.0 else 0.8, {"fire": in_sight, "airbrake_set": _f.s.speed > 52.0})
		elif state == "away":
			# too close to line the gun up: straight away from the Stellung, then round again (inside the flight bounds: the
			# first version flew to a point 1100 m beyond the site, outside the bounds, and the Easy home turn fought it)
			inp = _jp.cruise(JetTestPilot.flat(_f.s.pos - site), site.y + 150.0, 80.0)
			if near > 800.0:
				state = "go"
		else:
			inp = _jp.to_point(site, site.y + 150.0, 80.0) if near > 800.0 else _jp.toward(to_site + Vector3(0, 10.0, 0), 0.8)
			if near < 800.0 and not launched:
				if near < 420.0:
					state = "away"
				elif _f.s.fwd().angle_to(to_site) < deg_to_rad(10.0) and _f.agl > 130.0:
					launched = true
					t_launch = _t
					var go_in: float = maxf((near - 500.0) / maxf(_f.s.speed, 40.0), 0.5)
					_rl.cfg["count_at"] = maxf(0.2, go_in - 10.0)
					_rl.cfg["ignite_at"] = maxf(0.4, go_in - 1.0)
					_rl.cfg["main_at"] = maxf(0.5, go_in - 0.5)
					_rl.cfg["liftoff_at"] = maxf(0.6, go_in)
					GLConsole.run("v2 launch")
		if not await _step(inp):
			break
	var shot: bool = _rl.intercepts > launches0 and _rl.shot_down
	row["v2"] = shot
	if shot:
		row["v2_state"] = "shot down"
	elif lifted:
		row["v2_state"] = "got away (window %.0f s)" % window
	elif launched:
		row["v2_state"] = "launched, never lifted in time"
	else:
		row["v2_state"] = "never lined up (no launch)"
	if is_instance_valid(_f) and _f.phase == JetFlight.Phase.AIR and _rl.phase != RocketLaunch.Phase.GONE:
		pass


# ---------------------------------------------------------------- 5: the landing

func _land(how: String) -> void:
	# Runway 27 (T-364: the east end, heading 270 = the strip's own direction): the only end a straight-in approach fits inside
	# the flight bounds. The pattern is smoke_jet_flight's Easy circuit: a long leg to a point 600 m before the threshold and
	# 160 m to the side (the throttle key held down on Easy: the band slows the jet), the base turn onto the line, then the
	# final (pointing), or the auto-land key once the jet is inside its cone.
	var easy: bool = level == "easy"
	var direct: bool = level == "direct"
	var back_t: float = _t
	while _t - back_t < 90.0 and _flying() and Vector2(_f.s.pos.x - BOUNDS_CENTRE.x, _f.s.pos.z - BOUNDS_CENTRE.y).length() > 520.0:
		if not await _step(_jp.to_point(Vector3(BOUNDS_CENTRE.x, 0.0, BOUNDS_CENTRE.y), 130.0, 80.0)):
			break   # (home first: the pattern's start is inside the bounds)
	if not _flying():
		return
	var land: Vector3 = JetTestPilot.flat(_strip["dir"])
	var c: Vector3 = _strip["center"]
	var thr: Vector3 = c - land * (float(_strip["length"]) * 0.5)
	var right: Vector3 = land.cross(Vector3.UP)
	var side: float = 1.0 if right.dot(_f.s.pos - c) >= 0.0 else -1.0
	var out: Vector3 = thr - land * (600.0 if easy else 300.0) + right * side * (160.0 if easy else 220.0)
	var t0: float = _t
	var slow: Dictionary = {"throttle": -1.0} if easy else {"airbrake_set": true}
	while _t - t0 < 120.0 and _flying() and _jp.dist_to(out) > 90.0 and (_f.s.pos - out).dot(-land) < 0.0:
		var ex: Dictionary = slow if easy else {"airbrake_set": _f.s.speed > 60.0}
		if not await _step(_jp.to_point(out, 75.0 if direct else 55.0, 55.0, ex)):
			break
	if not _flying():
		return
	_jp.turn_side(-int(side))
	t0 = _t
	while _t - t0 < 80.0 and _flying() and (_jp.off_heading(land) > (15.0 if easy else 35.0) or absf(_jp.off_line(_strip, land)) > (30.0 if easy else 90.0)):
		var ex2: Dictionary = {} if easy else {"flaps_set": 1 if _f.s.speed < 70.0 else 0, "airbrake_set": _f.s.speed > 58.0}
		if not await _step(_jp.base(_strip, land, 50.0, 50.0, ex2)):
			break
	if not _flying():
		return
	_jp.lead_deg = 7.0 if easy else 14.0
	if easy:
		_jp.flare_h = 6.0
	var t1: float = _t
	var key: bool = false
	var pressed_t: float = -10.0
	while _t - t1 < 150.0 and _f != null and is_instance_valid(_f) and _f.phase != JetFlight.Phase.DONE:
		var inp: Dictionary = _jp.final(_strip, land, 22.0)
		if how == "auto" and _f.phase == JetFlight.Phase.AIR:
			# the key's rising edge: pressed, and again after 3 s if the mod did not engage
			var mod: JetLandingMod = JetMods.find(_f, &"JetLandingMod") as JetLandingMod
			if mod != null and mod.engaged:
				key = true
			elif _t - pressed_t > 3.0:
				key = not key
				pressed_t = _t
			inp["autoland_key"] = key
		if verbose and int(_t / TICK) % 600 == 0:
			_say("   land t=%.0f: pos (%.0f, %.0f, %.0f) agl %.0f spd %.0f" % [_t, _f.s.pos.x, _f.s.pos.y, _f.s.pos.z, _f.agl, _f.s.speed])
		if not await _step(inp):
			break
	if verbose:
		_say("   landing leg over at t=%.0f, ended %s" % [_t, str(_ended)])
	if is_instance_valid(_f):
		_f.input_override = null


# ---------------------------------------------------------------- the table

func _report() -> void:
	var lines: PackedStringArray = []
	lines.append("| # | landing | took off | demons killed | demon hit rate | bombs within 15 m | rocket | landed, no wreck | airframe | end | gear above 300 km/h |")
	lines.append("|---|---|---|---|---|---|---|---|---|---|---|")
	var tk: int = 0
	var kills: int = 0
	var fired: int = 0
	var hits: int = 0
	var bd: int = 0
	var bn: int = 0
	var v2: int = 0
	var ld: int = 0
	var gears: int = 0
	var hp: float = 0.0
	var ended_n: int = 0
	for r: Dictionary in _rows:
		var landed_clean: bool = bool(r["landed"]) and not bool(r["wreck"])
		lines.append("| %d | %s | %s | %d | %.0f%% (%d/%d) | %d of %d | %s | %s | %.0f | %s%s | %d |" % [int(r["n"]), str(r["landing"]), "yes" if bool(r["took_off"]) else "no",
			int(r["kills"]), 100.0 * float(r["hit_rate"]), int(r["hits"]), int(r["fired"]), int(r["bombs_near"]), int(r["bombs_dropped"]), str(r["v2_state"]),
			"yes" if landed_clean else "no", float(r["health"]), str(r["end"]), (" " + str(r["where"])) if str(r["where"]) != "" else "", int(r["gear_fast"])])
		tk += 1 if bool(r["took_off"]) else 0
		kills += int(r["kills"])
		fired += int(r["fired"])
		hits += int(r["hits"])
		bd += int(r["bombs_dropped"])
		bn += int(r["bombs_near"])
		v2 += 1 if bool(r["v2"]) else 0
		ld += 1 if landed_clean else 0
		gears += int(r["gear_fast"])
		hp += float(r["health"])
		ended_n += 1
	var n: int = maxi(1, _rows.size())
	lines.append("| total | | %d of %d | %d | %.1f%% (%d/%d) | %d of %d | %d of %d shot down | %d of %d | %.0f mean | | %d |" % [tk, _rows.size(), kills, 100.0 * float(hits) / maxf(1.0, float(fired)), hits, fired,
		bn, bd, v2, _rows.size(), ld, _rows.size(), hp / float(n), gears])
	for l: String in lines:
		print("[soak] " + l)
	if out_path != "":
		var f: FileAccess = FileAccess.open(out_path, FileAccess.WRITE)
		if f != null:
			f.store_string("\n".join(lines) + "\n")
			f.close()
	print("[soak] RESULT PASS (measured, not judged)")
