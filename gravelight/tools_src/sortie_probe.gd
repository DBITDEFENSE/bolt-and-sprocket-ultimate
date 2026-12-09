extends "res://gravelight/tools_src/smoke_totenvogel.gd"
## UPDATE 29 (T-392, "make flying better"): where a sortie against the airship spends the pilot's time. The airship
## smoke's own scripted pilot (JetTestPilot, only pointing and pressing, as a new player) flies the whole fight on real
## Map 0 and this tool sorts every physics tick from the siren to the end into one bin and keeps a row per attack pass:
##   godot --headless --audio-driver Dummy --path . res://gravelight/tools_src/sortie_probe.tscn -- \
##       --level=easy|assisted [--seed=369] [--bots=0] [--speed=1] [--stay=1] [--out=<file the JSON line is added to>] [--perf]
## The bins (seconds, each tick in exactly one; the order below is the order they are tried in):
##   no_jet_lost / no_jet_turnaround   no jet under the pilot: it was lost (the walk back, the new airframe) / the
##                                     ground crew is turning it round
##   takeoff                           the roll and the climb-out to 180 m (every sortie)
##   home                              the way home to rearm: to the strip, the approach, the landing, the rollout
##   edge_flak                         past the flight bounds' warning ring (the flak wall) or being turned home
##   ground_avoid                      the ground avoidance has the stick
##   vent                              in the vent's dust curtain (the engines spooled down)
##   no_part                           no part of the phase's kind to go for (waiting for one to be exposed)
##   on_target                         a live part of the phase's kind inside the trigger window (6 degrees of the
##                                     nose, 160 to 560 m): the only bin in which the pilot can hurt the ship
##   demon                             breaking off a Nachtmahr
##   lining_up                         the attack run, the part not yet in the window
##   setup / extend                    the turn-round: out from the hull, round to the next run's start
## Per pass (from the attack state on to the attack state off): seconds, seconds on target, rounds, cannon hits,
## Irrlicht, Hagel, bombs, damage until the next pass begins; and the turn-round after it.
## `--speed=N` runs the clock N times faster with the same 1/60 s steps (N x 60 ticks a second, the time scale N; the
## Game autoload's per-frame reset of the time scale is off for the run). `--perf`: no fight; the jet in the air, 600
## ticks stepped by hand and timed (JetFlight.step with every module: the jet's step time).
## One `[sortie] JSON {...}` line; RESULT is the smoke's (measured here, not judged).

var _seed_v: int = 369
var _speed: int = 1
var _out: String = ""
var _perf: bool = false
var _stay: bool = true                 # --stay=0|1: wait out the crew's cooldown fighting with the Hagel (1), or go to the field at once (0)
var _limit: float = 0.0                # --limit=N: stop the fight after N s (a check of the tool itself)
var _measuring: bool = false
var _bin: Dictionary = {}              # bin -> seconds
var _phase_bin: Dictionary = {}        # phase -> {bin -> seconds}
var _phase_s: Dictionary = {}          # phase -> seconds (the ship's phase at each tick)
var _in_rearm: bool = false
var _in_start: bool = false
var _was_alive: bool = false
var _gone: String = "first"            # why there is no jet: first / lost / turnaround
var _last_phase: int = -1
var _rows: Array = []                  # the passes
var _row: Dictionary = {}              # the open pass
var _prev_state: String = ""
var _gap_t: float = -1.0               # seconds since the last pass ended (< 0: none yet)
var _gap_dirty: bool = false           # the gap held a trip home or a lost jet
var _gaps: PackedFloat32Array = PackedFloat32Array()        # clean turn-rounds
var _rearms: Array = []                # {t, why, ammo, missiles, rockets, bombs, fuel, hp, secs}
var _lost_n: int = 0
var _siren_to_fight: float = 0.0
var _ship_t_end: float = 0.0
var _fired_cannon: int = 0             # rounds over every flight (a flight's own counter dies with it)
var _hit_cannon: int = 0
var _ammo_was: int = -1
var _hits_was: int = -1
var _flight_id: int = 0
var _down_s: float = 0.0               # seconds since the ship came down

const DOWN_HOLD_S: float = 3.0
var _passes_flown: int = 0             # T-392: rearm passes flown instead of a landing

const PASS_HEIGHT_K: float = 0.75      # the pass is flown at this share of the gate's height
const PASS_VY_K: float = 0.25          # m/s of climb or sink per metre off that height
const PASS_SINK: float = 40.0          # at most this fast down (the nose some 27 degrees down at 85 m/s)
const PASS_LEAD_DEG: float = 40.0      # the turn toward the runway, as hard as the fight's own turns
const STAY_HAGEL: int = 6               # --stay: a Hagel salvo aboard is worth staying for
const PASS_TRIP_S: float = 60.0        # what the pilot allows for a pass and the way back (the landing's trip: 100 s)
const PASS_CLIMB: float = 14.0
const PASS_SPEED: float = 82.0
const PASS_LIMIT_S: float = 90.0
const PERF_CALLS: int = 20000
const PERF_LOW_AGL: float = 50.0


func _ready() -> void:
	ProfileSave.path = "user://_qa_sortie_probe_profile.json"
	ProfileSave.profile = ProfileSave.new_profile()
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--level="):
			_level = a.trim_prefix("--level=")
		elif a.begins_with("--seed="):
			_seed_v = int(a.trim_prefix("--seed="))
		elif a.begins_with("--bots="):
			_bots = int(a.trim_prefix("--bots="))
			_bots_set = true
		elif a.begins_with("--speed="):
			_speed = clampi(int(a.trim_prefix("--speed=")), 1, 8)
		elif a.begins_with("--out="):
			_out = a.trim_prefix("--out=")
		elif a == "--perf":
			_perf = true
		elif a.begins_with("--stay="):
			_stay = int(a.trim_prefix("--stay=")) != 0
		elif a.begins_with("--limit="):
			_limit = float(a.trim_prefix("--limit="))
	if not _bots_set:
		_bots = 0   # (one human's scaling, the brief's measure; --bots=2 is the airship smoke's squad)
		_bots_set = true
	GLSettings.values["bot_local_ai"] = false
	# the clock: N x 60 ticks a second of 1/60 s each (Game._process puts the time scale back to 1 every frame)
	var game: Node = get_node_or_null("/root/Game")
	if game != null and _speed > 1:
		game.set_process(false)
	if _speed > 1:
		Engine.max_physics_steps_per_frame = 64
		Engine.physics_ticks_per_second = 60 * _speed
		Engine.time_scale = float(_speed)
	seed(_seed_v)
	print("[sortie] level %s, seed %d, %d bots, clock x%d" % [_level, _seed_v, _bots, _speed])
	_run.call_deferred()


func _physics_process(delta: float) -> void:
	super(delta)
	if not _measuring or _enc == null or _enc.outcome != &"":
		return
	var s: TotenvogelShip = _ship()
	if s == null:
		return
	var b: String = _bin_now(s)
	_bin[b] = float(_bin.get(b, 0.0)) + delta
	if _limit > 0.0 and s.t - _siren_to_fight > _limit:
		_fight_t = FIGHT_LIMIT_S
	# (the pilot's fight ends when the ship is down, shot down or landed: what follows a landing is the ground wave,
	# on foot, and no part of the sortie; the run stops DOWN_HOLD_S later)
	if s.phase >= R.DOWN:
		_down_s += delta
		if _down_s >= DOWN_HOLD_S:
			_fight_t = FIGHT_LIMIT_S
	var ph: int = s.phase
	_phase_s[ph] = float(_phase_s.get(ph, 0.0)) + delta
	if not _phase_bin.has(ph):
		_phase_bin[ph] = {}
	(_phase_bin[ph] as Dictionary)[b] = float((_phase_bin[ph] as Dictionary).get(b, 0.0)) + delta
	_track_guns()
	_track_pass(s, b, delta)


## This tick's bin (the header's list).
func _bin_now(s: TotenvogelShip) -> String:
	var alive: bool = _alive()
	if not alive:
		if _was_alive:
			_gone = "turnaround" if _state == "landed" and _landed_last else "lost"
			if _gone == "lost":
				_lost_n += 1
		_was_alive = false
		return "no_jet_lost" if _gone == "lost" else ("no_jet_turnaround" if _gone == "turnaround" else "takeoff")
	_was_alive = true
	_landed_last = _f.phase == JetFlight.Phase.ROLLOUT
	if _f.phase == JetFlight.Phase.PILOTLESS:
		return "no_jet_lost"
	if _in_rearm:
		return "home"
	if _f.phase == JetFlight.Phase.ROLL or _in_start:
		return "takeoff"
	if _f.phase != JetFlight.Phase.AIR:
		return "home"
	var fk: JetFlakMod = JetMods.find(_f, &"JetFlakMod") as JetFlakMod
	if fk != null and (fk.radius > fk._warn_m or fk.stage != JetFlakMod.Stage.NONE):
		return "edge_flak"
	if JetRules.bounds_state(_f.s.pos, _f._bounds) == 2:
		return "edge_flak"
	var g: JetGcas = JetControlsMod.gcas_of(_f)
	if g != null and g.acting:
		return "ground_avoid"
	var tm: Object = JetMods.find(_f, &"TotenvogelJetMod")
	if tm != null and float(tm.get(&"dust_t")) > 0.0:
		return "vent"
	if s.phase >= R.DOWN:
		return "no_part"
	if _on_target(s):
		return "on_target"
	if _tgt == null or not is_instance_valid(_tgt) or not _tgt.is_alive():
		return "no_part"
	if _break_t > 0.0:
		return "demon"
	match _state:
		"attack":
			return "lining_up"
		"setup":
			return "setup"
		_:
			return "extend"


var _landed_last: bool = false


## A live part of the phase's kind inside the trigger window: 6 degrees of the nose to its lead point, 160 to 560 m.
func _on_target(s: TotenvogelShip) -> bool:
	var k: StringName = &"gondola" if s.phase >= R.FALL else StringName(str(R.phase_cfg(s.phase).get("end_kind", "flak")))
	var from: Vector3 = _f.s.pos
	var fwd: Vector3 = _f.s.fwd()
	for p: TotenvogelPart in s.parts:
		if p.kind != k or not p.is_alive():
			continue
		var to: Vector3 = R.lead_point(from, p.global_position, s.vel, 620.0) - from
		var d: float = to.length()
		if d >= 160.0 and d <= 560.0 and fwd.angle_to(to) <= deg_to_rad(6.0):
			return true
	return false


## Rounds and cannon hits over every flight of the fight (a flight's counters go with it).
func _track_guns() -> void:
	if not _alive():
		return
	var id: int = _f.get_instance_id()
	if id != _flight_id:
		_flight_id = id
		_ammo_was = _f.ammo
		_hits_was = 0
	if _f.ammo < _ammo_was:
		_fired_cannon += _ammo_was - _f.ammo
	_ammo_was = _f.ammo
	var h: int = _f._guns.hits_target if _f._guns != null and is_instance_valid(_f._guns) else 0
	if h > _hits_was:
		_hit_cannon += h - _hits_was
	_hits_was = h


func _damage_by_pilot(s: TotenvogelShip) -> float:
	var sum: float = 0.0
	for k: Variant in s.hits_by_kind.keys():
		if StringName(str(k)) != &"flak":
			sum += float(s.hits_by_kind[k])
	return sum


func _track_pass(s: TotenvogelShip, b: String, delta: float) -> void:
	var st: String = _state if _alive() and not _in_rearm and not _in_start else "away"
	var w: JetWeapons = _w()
	if st == "attack" and _prev_state != "attack":
		# a pass begins: the one before it is closed with the damage done up to now
		_close_row(s)
		if _gap_t >= 0.0 and not _gap_dirty:
			_gaps.append(_gap_t)
		_gap_t = -1.0
		_gap_dirty = false
		_row = {"t": snappedf(s.t, 0.1), "phase": s.phase, "kind": String(_tgt.kind) if is_instance_valid(_tgt) else "-", "s": 0.0, "on": 0.0,
			"rounds0": _fired_cannon, "hits0": _hit_cannon, "irr0": w.fired_missiles if w != null else 0, "hagel0": w.fired_rockets if w != null else 0,
			"bombs0": _bombs_dropped, "dmg0": _damage_by_pilot(s), "open": true}
	elif st != "attack" and _prev_state == "attack":
		if not _row.is_empty():
			_row["open"] = false
			_row["rounds"] = _fired_cannon - int(_row["rounds0"])
			_row["hits"] = _hit_cannon - int(_row["hits0"])
			_row["irr"] = (w.fired_missiles if w != null else int(_row["irr0"])) - int(_row["irr0"])
			_row["hagel"] = (w.fired_rockets if w != null else int(_row["hagel0"])) - int(_row["hagel0"])
			_row["bombs"] = _bombs_dropped - int(_row["bombs0"])
		_gap_t = 0.0
	if st == "attack" and not _row.is_empty() and bool(_row.get("open", false)):
		_row["s"] = float(_row["s"]) + delta
		if b == "on_target":
			_row["on"] = float(_row["on"]) + delta
	elif _gap_t >= 0.0:
		_gap_t += delta
		if b == "home" or b.begins_with("no_jet") or b == "takeoff":
			_gap_dirty = true
	_prev_state = st


func _close_row(s: TotenvogelShip) -> void:
	if _row.is_empty():
		return
	if bool(_row.get("open", false)):
		_row["rounds"] = _fired_cannon - int(_row["rounds0"])
		_row["hits"] = _hit_cannon - int(_row["hits0"])
		_row["irr"] = 0
		_row["hagel"] = 0
		_row["bombs"] = _bombs_dropped - int(_row["bombs0"])
	_row["dmg"] = snappedf(_damage_by_pilot(s) - float(_row["dmg0"]), 1.0)
	_row["gap"] = snappedf(_gap_t, 0.1) if _gap_t >= 0.0 and not _gap_dirty else -1.0
	for k: String in ["rounds0", "hits0", "irr0", "hagel0", "bombs0", "dmg0", "open"]:
		_row.erase(k)
	_row["s"] = snappedf(float(_row["s"]), 0.1)
	_row["on"] = snappedf(float(_row["on"]), 0.1)
	_rows.append(_row)
	_row = {}


func _fight() -> void:
	if _perf:
		await _perf_run()
		return
	var s0: TotenvogelShip = _ship()
	_siren_to_fight = s0.t if s0 != null else 0.0
	_measuring = true
	await super()
	_measuring = false
	var s: TotenvogelShip = _ship()
	if s != null:
		_ship_t_end = s.t
		_close_row(s)
	_report(s)


func _sortie_start() -> bool:
	_in_start = true
	var ok: bool = false
	if _level == "easy":
		ok = await super()
	else:
		ok = await _sortie_start_by_level()
	_in_start = false
	return ok


# ------------------------------------------------------------------ a pilot of the flight's own level
# The smoke builds an Easy pilot whatever --level says (JetTestPilot.new(_f, false, true): only the aim, the levers
# left to the Easy assist), and on Assisted that pilot never opens the throttle. On Easy the smoke's own functions
# fly; on the other levels the three below: the smoke's _sortie_start and _rearm word for word with _new_pilot(),
# and the fight's pilot.

func _new_pilot() -> JetTestPilot:
	return JetTestPilot.new(_f, _level == "direct", _level == "easy")


func _pl() -> JetTestPilot:
	if _level == "easy":
		return super()
	if _pilot == null or _pilot.f != _f:
		_pilot = _new_pilot()
		_pilot.lead_deg = 40.0
	return _pilot


## (the smoke's _sortie_start)
func _sortie_start_by_level() -> bool:
	if not await _board():
		_check(false, "the pilot boards for sortie %d" % (_sorties + 1))
		return false
	var east: Vector3 = JetTestPilot.flat(_strip["dir"])
	var pilot: JetTestPilot = _new_pilot()
	var t: float = 0.0
	while t < 45.0 and _alive() and _f.phase == JetFlight.Phase.ROLL:
		_f.input_override = pilot.take_off(east)
		await _frames(1)
		t += _dt
		_fight_t += _dt
	# the climb-out, straight ahead to 200 m
	t = 0.0
	while t < 30.0 and _flying() and _f.agl < 180.0:
		_f.input_override = pilot.cruise(east, 260.0, 80.0)
		await _frames(1)
		t += _dt
		_fight_t += _dt
	_state = "setup"
	_tgt = null
	print("[tv]   sortie %d airborne at t=%.0f (%.0f m up)" % [_sorties, _fight_t, _f.agl if _flying() else -1.0])
	return _flying()


## (the smoke's _rearm)
func _rearm_by_level() -> void:
	var pilot: JetTestPilot = _new_pilot()
	var east: Vector3 = JetTestPilot.flat(_strip["dir"])
	var c: Vector3 = _strip["center"]
	# (T-369's second round: home the way a new player does on Easy: point at the field, line up roughly with the
	# strip's east end and press the auto-land (T-364's L key; inp["autoland_key"] as smoke_autoland does), which flies
	# the approach, the flare and the rollout. Landing west: the east end's approach lies over the open field east of
	# the strip, inside the flight bounds' 800 m ring)
	# (the strip's "dir" points west on Map 0: landing along it comes in over the open field east of the strip)
	var land: Vector3 = east if east.x < 0.0 else -east
	var near: Vector3 = c - land * (float(_strip["length"]) * 0.5)
	var entry: Vector3 = near - land * 800.0
	var mod: JetLandingMod = JetMods.find(_f, &"JetLandingMod") as JetLandingMod
	print("[tv]   rearm at t=%.0f: to the strip (ammo %d, hp %.0f, fuel %.0f, %.0f m up); the entry %s, landing toward %s" % [_fight_t, _f.ammo, _f.health, _f.s.fuel, _f.agl, str((entry - c).round()), str(land.round())])
	var al: Dictionary = (GLData.table("jet_landing").get("autoland", {}) as Dictionary)
	var t: float = 0.0
	var engaged: bool = false
	var reached: bool = false
	while t < 150.0 and _flying() and not engaged:
		# (out over the field beyond the near end, 550 m or more: from there it turns down the line)
		if not reached and (_f.s.pos - near).dot(-land) > 550.0 and pilot.dist_to(entry) < 400.0:
			reached = true
		elif reached and (_f.s.pos - near).dot(-land) < 250.0 and not bool(JetAutoland.cone(_f.s.pos, JetAutoland.flat(_f.s.fwd()), _f.agl, _strip, al).get("ok", false)):
			reached = false   # (past it without the auto-land: round again to the entry)
		# on the line, pointing down it, still 400 m or more out: press L (as a new player who lined up roughly)
		var cs: Dictionary = JetAutoland.cone(_f.s.pos, JetAutoland.flat(_f.s.fwd()), _f.agl, _strip, al)
		if reached and _fight_t - _al_refused_t > 4.0:
			_al_refused_t = _fight_t
			print("[tv]     lining up t=%.0f: heading off %.0f, line off %.0f, cone %s" % [_fight_t, pilot.off_heading(land), pilot.off_line(_strip, land), str(cs)])
		if reached and pilot.off_heading(land) < 50.0 and absf(pilot.off_line(_strip, land)) < 160.0 and bool(cs.get("ok", false)) and _f.agl < 110.0 and float(cs.get("dist", 0.0)) > 350.0:
			_f.input_override = {"autoland_key": true}
			await _frames(2)
			t += _dt * 2.0
			_fight_t += _dt * 2.0
			engaged = mod != null and mod.engaged
			if not engaged:
				if _fight_t - _al_refused_t > 4.0:
					_al_refused_t = _fight_t
					print("[tv]     the auto-land refused at t=%.0f: %s (cone %s)" % [_fight_t, mod.status if mod != null else "no mod", str(cs)])
				_f.input_override = {"autoland_key": false}
				await _frames(1)
				t += _dt
				_fight_t += _dt
				reached = pilot.dist_to(near) > 400.0
				if not reached:
					entry = near - land * 800.0
			continue
		_f.input_override = pilot.base(_strip, land, 60.0, 62.0) if reached else pilot.to_point(entry, 90.0, 72.0)
		await _frames(1)
		t += _dt
		_fight_t += _dt
		_trace(c)
	print("[tv]   auto-land %s at t=%.0f (%s), %s from the strip's centre, %.0f m up" % ["engaged" if engaged else "NOT engaged", _fight_t, mod.status if mod != null else "no landing mod", str((_f.s.pos - c).round()) if _alive() else "-", _f.agl if _alive() else 0.0])
	t = 0.0
	while t < 90.0 and _alive() and _f.phase == JetFlight.Phase.AIR:
		_f.input_override = {"autoland_key": true}
		await _frames(1)
		t += _dt
		_fight_t += _dt
		_trace(c)
	var landed: bool = _alive() and _f.phase == JetFlight.Phase.ROLLOUT
	if not landed:
		print("[tv]   the landing failed: phase %s, %s from the strip's centre, %.0f m/s, %.0f m up, hp %.0f, last touchdown sink %.1f" % [str(_f.phase) if _alive() else "gone", str((_f.s.pos - c).round()) if _alive() else "-", _f.s.speed if _alive() else 0.0, _f.agl if _alive() else 0.0, _f.health if _alive() else 0.0, _f.last_touchdown_sink if _alive() else 0.0])
	t = 0.0
	while t < 30.0 and _alive():
		_f.input_override = {"autoland_key": true} if engaged else pilot.final(_strip, land, 22.0)
		await _frames(1)
		t += _dt
		_fight_t += _dt
		_trace(c)
	if landed:
		_landings += 1
		_state = "landed"
	else:
		_crashes += 1
		_state = "landed"
	print("[tv]   %s at t=%.0f; the crew's turnaround %.1f s" % ["landed" if landed else "NOT landed", _fight_t, _hub.ready_in(_af)])
	if landed:
		_check(_hub.ready_in(_af) <= R.f("encounter", "turnaround_s", 8.0) + 0.5, "the fight's turnaround is short (%.1f s)" % _hub.ready_in(_af))
	var w0: float = 0.0
	while _hub.ready_in(_af) > 0.0 and w0 < 30.0:
		await _frames(1)
		w0 += _dt
		_fight_t += _dt


func _rearm() -> void:
	var w: JetWeapons = _w()
	var s: TotenvogelShip = _ship()
	var why: String = "weapons"
	if _f.s.fuel < 32.0:
		why = "fuel"
	elif _f.health < (45.0 if s != null and s.phase == R.FALL else 85.0):
		why = "hurt"
	var row: Dictionary = {"t": snappedf(s.t if s != null else 0.0, 0.1), "why": why, "ammo": _f.ammo, "irr": w.missiles if w != null else -1,
		"hagel": w.rockets if w != null else -1, "bombs": _f.bombs, "fuel": snappedf(_f.s.fuel, 0.1), "hp": snappedf(_f.health, 0.1)}
	var t0: float = s.t if s != null else 0.0
	_in_rearm = true
	# (T-392's rearm pass: out of Irrlicht or rounds with the jet whole and fuelled, a pilot who read the HUD's line
	# crosses the runway low instead of landing; hurt or short of fuel it is still the landing)
	var passed: bool = false
	if why == "weapons" and _pass_on():
		passed = await _pass(w)
	row["how"] = "pass" if passed else "landing"
	if passed:
		_passes_flown += 1
		_state = "setup"
		_tgt = null
	elif _flying():
		if _level == "easy":
			await super()
		else:
			await _rearm_by_level()
	_in_rearm = false
	var s1: TotenvogelShip = _ship()
	row["secs"] = snappedf((s1.t if s1 != null else t0) - t0, 0.1)
	row["landed"] = _state == "landed" and _landed_last
	_rearms.append(row)


## T-392's rearm pass as a pilot flies it by the HUD's mark: down toward the runway's middle, across it under the
## gate's height, the load aboard, and back up to the fight. False: no load in PASS_LIMIT_S (the landing instead).
func _pass(w: JetWeapons) -> bool:
	var pc: Dictionary = GLData.table("jet_weapons").get("rearm_pass", {})
	var pilot: JetTestPilot = _new_pilot()
	pilot.lead_deg = PASS_LEAD_DEG
	var c: Vector3 = _strip["center"]
	var want: float = float(pc.get("max_agl_m", 100.0)) * PASS_HEIGHT_K
	var n0: int = int(w.get(&"passes"))
	var t: float = 0.0
	print("[tv]   rearm pass at t=%.0f: to the runway (ammo %d, irr %d, hp %.0f, fuel %.0f, %.0f m up, %.0f m away)" % [_fight_t, _f.ammo, w.missiles, _f.health, _f.s.fuel, _f.agl, pilot.dist_to(c)])
	while t < PASS_LIMIT_S and _flying() and int(w.get(&"passes")) == n0:
		var vy: float = clampf((want - _f.agl) * PASS_VY_K, -PASS_SINK, PASS_CLIMB)
		_f.input_override = pilot.path(JetTestPilot.flat(c - _f.s.pos), vy, pilot.lever(PASS_SPEED, vy))
		await _frames(1)
		t += _dt
		_fight_t += _dt
	var ok: bool = _flying() and int(w.get(&"passes")) > n0
	print("[tv]   rearm pass %s at t=%.0f after %.1f s (%.0f m up; irr %d, ammo %d)" % ["done" if ok else "NOT done", _fight_t, t, _f.agl if _flying() else -1.0, w.missiles if _flying() else -1, _f.ammo if _flying() else -1])
	return ok


func _pass_on() -> bool:
	var w: JetWeapons = _w()
	return w != null and w.has_method(&"pass_wanted") and bool((GLData.table("jet_weapons").get("rearm_pass", {}) as Dictionary).get("on", false))


## The smoke's rule, and with T-392's pass one more: in the fall the smoke's pilot goes home for Irrlicht only with
## 100 s in hand for the landing's round trip; a pass and the way back take PASS_TRIP_S, so with the Irrlicht gone and
## less than a Hagel salvo left it goes while that much of the fall is left.
func _need_rearm(w: JetWeapons) -> bool:
	if super(w):
		# (`--stay=1`, the default: with the next load not ready yet and a Hagel salvo aboard, a pilot who read "NEXT
		# LOAD IN n s" on the panel fights on with the Hagel (the dry switch) instead of circling the field; fuel and
		# a hurt jet go home as before)
		var s0: TotenvogelShip = _ship()
		var hurt: bool = _f.s.fuel < 32.0 or _f.health < (45.0 if s0 != null and s0.phase == R.FALL else 85.0)
		return hurt or not _stay or w == null or not _pass_on() or w.pass_cd <= 0.0 or w.rockets < STAY_HAGEL
	if w == null or not _pass_on():
		return false
	var s: TotenvogelShip = _ship()
	return s != null and s.phase == R.FALL and w.missiles == 0 and w.rockets < 6 and s.phase_t < R.f("fall", "seconds", 120.0) - PASS_TRIP_S


func _report(s: TotenvogelShip) -> void:
	var total: float = 0.0
	for k: Variant in _bin.keys():
		total += float(_bin[k])
	var bins: Dictionary = {}
	for k: Variant in _bin.keys():
		bins[k] = snappedf(float(_bin[k]), 0.1)
	var phases: Dictionary = {}
	for k: Variant in _phase_s.keys():
		var pb: Dictionary = {}
		for b: Variant in (_phase_bin[k] as Dictionary).keys():
			pb[b] = snappedf(float((_phase_bin[k] as Dictionary)[b]), 0.1)
		phases[str(k)] = {"s": snappedf(float(_phase_s[k]), 0.1), "bins": pb}
	var on: float = float(_bin.get("on_target", 0.0))
	var forced: int = 0
	if s != null:
		for p: TotenvogelPart in s.parts:
			if p.forced:
				forced += 1
	var gap_mean: float = 0.0
	for g: float in _gaps:
		gap_mean += g
	gap_mean = gap_mean / float(_gaps.size()) if _gaps.size() > 0 else 0.0
	var out: Dictionary = {
		"level": _level, "seed": _seed_v, "bots": _bots, "stay": _stay, "outcome": String(_enc.outcome), "air_kill": s != null and s.air_kill, "fight_s": snappedf(total, 0.1),
		"siren_to_end_s": snappedf(_ship_t_end, 0.1), "siren_to_fight_s": snappedf(_siren_to_fight, 0.1), "smoke_clock_s": snappedf(_fight_t, 0.1),
		"phase_at": _phase_at, "phases": phases, "bins": bins, "on_target_share": snappedf(on / maxf(1.0, total), 0.001),
		"sorties": _sorties, "landings": _landings, "crashes": _crashes, "lost": _lost_n, "passes": _rows.size(), "pass_rows": _rows,
		"turn_round_mean_s": snappedf(gap_mean, 0.1), "turn_rounds": _gaps.size(), "rearms": _rearms, "rearm_passes": _passes_flown,
		"rounds": _fired_cannon, "cannon_hits": _hit_cannon, "forced_parts": forced,
		"damage_by_weapon": s.hits_by_kind if s != null else {}, "gcas_acts": _gcas_acts(),
	}
	var line: String = JSON.stringify(out)
	print("[sortie] JSON " + line)
	if _out != "":
		var fa: FileAccess = FileAccess.open(_out, FileAccess.READ_WRITE) if FileAccess.file_exists(_out) else FileAccess.open(_out, FileAccess.WRITE)
		if fa != null:
			fa.seek_end()
			fa.store_line(line)
			fa.close()
	print("[sortie] %s seed %d: %s in %.0f s from the siren (%.0f s measured), on target %.1f %%, %d passes, %d sorties, %d landings, %d lost" % [
		_level, _seed_v, String(_enc.outcome) if _enc.outcome != &"" else "no end", _ship_t_end, total, 100.0 * on / maxf(1.0, total), _rows.size(), _sorties, _landings, _lost_n])
	var keys: Array = bins.keys()
	keys.sort_custom(func(a: Variant, b: Variant) -> bool: return float(bins[a]) > float(bins[b]))
	for k: Variant in keys:
		print("[sortie]   %-18s %6.1f s  %4.1f %%" % [str(k), float(bins[k]), 100.0 * float(bins[k]) / maxf(1.0, total)])


func _gcas_acts() -> int:
	var g: JetGcas = JetControlsMod.gcas_of(_f) if _alive() else null
	return g.acts if g != null else -1


## --perf: the jet's step time. A sortie to 180 m, then 600 ticks stepped by hand toward the ship with the trigger
## held (the cannon's rounds in the air, the lock working, every module's jet_input and jet_step inside JetFlight.step).
func _perf_run() -> void:
	if not await _sortie_start():
		print("[sortie] perf: no take-off")
		return
	var s: TotenvogelShip = _ship()
	var pilot: JetTestPilot = _pl()
	_f.manual = true
	var worst: int = 0
	var sum: int = 0
	var n: int = 0
	var costs: PackedInt32Array = PackedInt32Array()
	for i: int in 600:
		if not _flying():
			break
		var to: Vector3 = (s.global_position - _f.s.pos) if s != null else _f.s.fwd()
		_f.input_override = pilot.toward(to.normalized(), 0.7, {"fire": i % 120 < 60})
		var t0: int = Time.get_ticks_usec()
		_f.step(1.0 / 60.0)
		var us: int = Time.get_ticks_usec() - t0
		sum += us
		worst = maxi(worst, us)
		costs.append(us)
		n += 1
		await get_tree().physics_frame
	costs.sort()
	var p50: int = costs[costs.size() / 2] if costs.size() > 0 else 0
	var p95: int = costs[int(costs.size() * 0.95)] if costs.size() > 0 else 0
	print("[sortie] PERF level %s: JetFlight.step over %d ticks: mean %.1f us, p50 %d us, p95 %d us, worst %d us" % [_level, n, float(sum) / float(maxi(1, n)), p50, p95, worst])
	# T-392's own work in a tick, alone (a whole step's time moves more with the PC's load than with this): the rearm
	# pass's question PERF_CALLS times where nearly every tick ends (too high), and its longest path (low over the
	# runway, a store spent, the hold running: dt 0 so it never completes)
	var w: JetWeapons = _w()
	if _flying() and w != null and w.has_method(&"_rearm_pass"):
		var t1: int = Time.get_ticks_usec()
		for i: int in PERF_CALLS:
			w.call(&"_rearm_pass", _f, true, 0.0)
		var high_us: float = float(Time.get_ticks_usec() - t1) / float(PERF_CALLS)
		var pos0: Vector3 = _f.s.pos
		var agl0: float = _f.agl
		var m0: int = w.missiles
		var c: Vector3 = _strip["center"]
		_f.s.pos = Vector3(c.x, _f.s.pos.y, c.z)
		_f.agl = PERF_LOW_AGL
		w.missiles = 0
		t1 = Time.get_ticks_usec()
		for i: int in PERF_CALLS:
			w.call(&"_rearm_pass", _f, true, 0.0)
		var low_us: float = float(Time.get_ticks_usec() - t1) / float(PERF_CALLS)
		_f.s.pos = pos0
		_f.agl = agl0
		w.missiles = m0
		w.set(&"pass_t", 0.0)
		print("[sortie] PERF the rearm pass's question, %d calls: %.3f us a tick up high (the usual tick), %.3f us low over the runway with a store spent (its longest path)" % [PERF_CALLS, high_us, low_us])



func _after() -> void:
	if _perf:
		return
	await super()
