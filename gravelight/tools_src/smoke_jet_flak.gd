extends Node
## T-375 (UPDATE 27b): flak at the edge on real Map 0 with the real Ho 229 and its JetHub.
##   1  Direct: a pilot flies straight out past the edge: it is ranged (no hit), then hit by aimed fire; it turns
##      back and the fire stops; the pools drew the bursts; the cost of a second of aimed fire.
##   2  Easy: the same pilot is ranged, the assist turns it home, never a hit, no damage.
## `-- --measure` adds the numbers table of docs/u27b/t375_flak.md (each level, `--seeds=N` runs a row, default 10):
## straight out (first ranging burst to first hit, hits and damage per 10 s outside, time to lose the airframe) and
## turning back at each stage (the first ranging burst, the first aimed burst, 5 s of aimed fire): the damage it costs.
##   godot --headless --audio-driver Dummy --path . res://gravelight/tools_src/smoke_jet_flak.tscn [-- --measure]

const DT: float = 1.0 / 60.0
const PER: int = 60
const ALT: float = 280.0

var _fails: PackedStringArray = []
var _map: Node3D
var _p: Player
var _af: Ho229Airframe
var _hub: JetHub
var _f: JetFlight
var _m: JetFlakMod
var _c: Vector2
var _bc: Dictionary
var _ft: Dictionary
var _measure: bool = false
var _seeds: int = 10
var _fx_usec: int = 0
var _fx_ticks: int = 0
var _aimed_mod_us: PackedInt32Array = PackedInt32Array()   # per tick under aimed fire (the cost line)
var _aimed_fx_us: PackedInt32Array = PackedInt32Array()


func _ready() -> void:
	ProfileSave.path = "user://_qa_flak_profile.json"
	ProfileSave.profile = ProfileSave.new_profile()
	for a: String in OS.get_cmdline_user_args():
		if a == "--measure":
			_measure = true
		elif a.begins_with("--seeds="):
			_seeds = maxi(1, int(a.trim_prefix("--seeds=")))
	_run.call_deferred()


func _frames(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


func _check(cond: bool, what: String) -> void:
	print("[flak] %-96s %s" % [what, "ok" if cond else "FAIL"])
	if not cond:
		_fails.append(what)


func _alive() -> bool:
	return is_instance_valid(_f) and _f.phase != JetFlight.Phase.DONE


func _air() -> bool:
	return _alive() and _f.phase == JetFlight.Phase.AIR


func _r() -> float:
	return Vector2(_f.s.pos.x - _c.x, _f.s.pos.z - _c.y).length()


func _run() -> void:
	Campaign.reset()
	_map = (load("res://gravelight/maps/map00_crossroads/map00.tscn") as PackedScene).instantiate() as Node3D
	get_tree().root.add_child(_map)
	await _frames(12)
	_p = _map.get_node("Player1") as Player
	RoundManager.stop()
	GameState.god_mode = true
	_hub = JetHub.find(get_tree())
	_af = _map.get_node_or_null("Gameplay/Ho229") as Ho229Airframe
	if _af == null or _hub == null:
		_check(false, "Map 0 has the Ho 229 and a JetHub")
		_finish()
		return
	for zn: StringName in [&"GROUNDS", &"SCHNEISE", &"FLUGFELD", &"HALLE_EINS", &"HALLE_ZWEI"]:
		GameState.open_zone(zn)
	_bc = GLData.table("jet")["bounds"]
	_c = Vector2(float(_bc["center"][0]), float(_bc["center"][1]))
	_ft = GLData.table("jet_flak")
	await _direct_case()
	await _easy_case()
	if _measure:
		await _measure_all()
	GLSettings.values.erase("jet_assist_level")
	_finish()


## Into the seat on `level` (a fresh flight; the airframe repaired, any parachute ended first).
func _board(level: String) -> bool:
	if _alive():
		_f._finish(false)
		await _frames(2)
	if _p.carry is Parachute:
		(_p.carry as Parachute).call(&"_land")
		await _frames(2)
	GLSettings.values["jet_assist_level"] = level
	for pid: StringName in Ho229Airframe.PARTS:
		_af.install(pid, true)
	_hub.set_turnaround(_af, 0.0)
	await _frames(3)
	_p.global_position = _af.global_position + _af.global_basis.x * -6.0 + Vector3.UP * 0.2
	await _frames(3)
	_af.interact(_p)
	await _frames(3)
	_f = _p.carry as JetFlight
	if _f == null:
		return false
	_f.manual = true
	_f.demons_enabled = false
	_m = JetMods.find(_f, &"JetFlakMod") as JetFlakMod
	return _m != null


## In the air `r` m out on compass bearing `brg`, flying straight out, ALT m over the ground, trimmed.
func _place(r: float, brg: float, speed: float) -> void:
	var out: Vector3 = Vector3(sin(deg_to_rad(brg)), 0.0, -cos(deg_to_rad(brg)))
	var at: Vector3 = Vector3(_c.x, 0.0, _c.y) + out * r
	at.y = _f.ground_at(Vector3(at.x, 600.0, at.z)) + ALT
	_f.phase = JetFlight.Phase.AIR
	_f.chocked = false
	_f.s.on_ground = false
	_f.s.pos = at
	_f.s.basis = Basis.looking_at(out, Vector3.UP)
	_f.s.gear_down = false
	_f.s.gear_pos = 0.0
	_f.s.flap_detent = 0
	_f.s.flap_pos = 0.0
	FlightModel.trim_level(_f.s, speed, _f.fm)
	_f.s.throttle = 0.8
	var n: float = _f.fm.idle_n + (1.0 - _f.fm.idle_n) * 0.8
	_f.s.eng_n = [n, n]
	_f.aim_dir = out
	_f.repair_all()
	if _f.easy != null:
		_f.easy.takeoff = false
		_f.easy.started = true
		_f.easy.set_speed = clampf(speed, _f.easy.n("band_min", 60.0), _f.easy.n("band_max", 105.0))
	_m.reset()


func _out_inp() -> Dictionary:
	var o: Vector3 = Vector3(_f.s.pos.x - _c.x, 0.0, _f.s.pos.z - _c.y).normalized()
	return {"aim": o, "throttle_set": 0.8}


func _home_inp() -> Dictionary:
	var o: Vector3 = Vector3(_c.x - _f.s.pos.x, 0.0, _c.y - _f.s.pos.z).normalized()
	return {"aim": Vector3(o.x, 0.05, o.z).normalized(), "throttle_set": 0.8}


## Steps the flight by hand until `seconds` pass, it leaves the air, or `stop` (Callable() -> bool) says so. `inp`:
## Callable() -> Dictionary. FlakBurst is ticked with each step (timed: the cost line). Returns the seconds flown.
func _fly(seconds: float, inp: Callable, stop: Callable = Callable(), watch: Callable = Callable()) -> float:
	var n: int = int(round(seconds / DT))
	var i: int = 0
	while i < n and _air():
		await get_tree().physics_frame
		var fx: FlakBurst = _m.fx if _m != null else null
		if fx != null and is_instance_valid(fx):
			fx.set_process(false)
		for k: int in PER:
			if i >= n or not _air():
				break
			_f.input_override = inp.call()
			var c0: int = _m.cost_usec
			_f.step(DT)
			var aimed: bool = is_instance_valid(_m) and _m.stage == JetFlakMod.Stage.AIMED
			if aimed:
				_aimed_mod_us.append(_m.cost_usec - c0)
			fx = _m.fx if is_instance_valid(_m) else null
			if fx != null and is_instance_valid(fx):
				var t0: int = Time.get_ticks_usec()
				fx.tick(DT)
				var us: int = Time.get_ticks_usec() - t0
				_fx_usec += us
				_fx_ticks += 1
				if aimed:
					_aimed_fx_us.append(us)
			i += 1
			if watch.is_valid() and _air():
				watch.call()
			if stop.is_valid() and _air() and bool(stop.call()):
				return float(i) * DT
	return float(i) * DT


# ================================================================== 1 and 2

func _direct_case() -> void:
	if not await _board("direct"):
		_check(false, "boarded the Ho 229 on Direct with the flak module")
		return
	_place(float(_bc["warn_m"]) - 40.0, 20.0, 105.0)
	var hit_ranging: Array = [false]
	var cost0: int = _m.cost_usec
	var ticks0: int = _m.cost_ticks
	var fx0: int = _fx_usec
	var fxt0: int = _fx_ticks
	var aimed_ticks: Array = [0]
	await _fly(30.0, _out_inp, func() -> bool: return _m.hits >= 3, func() -> void:
		if _m.stage == JetFlakMod.Stage.RANGING and _m.hits > 0:
			hit_ranging[0] = true
		if _m.stage == JetFlakMod.Stage.AIMED:
			aimed_ticks[0] = int(aimed_ticks[0]) + 1)
	print("[flak] direct, flying out: %s, r %.0f m, health %.0f" % [_m.summary(), _r(), _f.health if _alive() else 0.0])
	_check(_m.first_burst_t >= 0.0 and _m.first_burst_t < 2.0, "ranged as it crossed the edge (first burst %.1f s in)" % _m.first_burst_t)
	_check(not bool(hit_ranging[0]), "no hit while only ranged")
	_check(_m.hits >= 1 and _m.first_hit_t > _m.first_burst_t, "then hit by aimed fire (first hit %.1f s, %d hits, %.1f damage)" % [_m.first_hit_t, _m.hits, _m.damage])
	var ticks: int = maxi(1, _m.cost_ticks - ticks0)
	var mod_us: float = float(_m.cost_usec - cost0) / float(ticks)
	var fx_us: float = float(_fx_usec - fx0) / float(maxi(1, _fx_ticks - fxt0))
	var am: Vector3 = _mean_max(_aimed_mod_us)
	var af: Vector3 = _mean_max(_aimed_fx_us)
	print("[flak] COST whole run: mod %.1f us a tick, FlakBurst %.1f us a frame over %d ticks | under aimed fire (%d ticks): mod mean %.1f / median %.0f / max %.0f us a tick, FlakBurst mean %.1f / median %.0f / max %.0f us a frame: a second of aimed fire = %.2f ms at 60 Hz (%.3f ms a frame); live shells at most %d, pools %s" % [
		mod_us, fx_us, ticks, _aimed_mod_us.size(), am.x, am.y, am.z, af.x, af.y, af.z, (am.x + af.x) * 60.0 / 1000.0, (am.x + af.x) / 1000.0, _m.max_live_shells, str(_m.fx.caps()) if _m.fx != null else "-"])
	_check(_m.fx != null and _m.fx.puffs_made > 0 and _m.fx.tracers_made > 0, "the bursts and the tracers were drawn (%d puffs, %d tracers)" % [_m.fx.puffs_made if _m.fx != null else 0, _m.fx.tracers_made if _m.fx != null else 0])
	if not _air():
		_check(false, "still flying to turn back")
		return
	# turn back: the batteries relent once it has held for home relent_s (plus the shells already in the air)
	var t_turn: float = _m.clock
	var settle: float = float(_ft["stages"]["relent_s"]) + float(_ft["shell"]["max_tof_s"]) + 2.5
	await _fly(settle, _home_inp)
	var b_settled: int = _m.bursts
	var h_settled: int = _m.hits
	await _fly(5.0, _home_inp)
	print("[flak] direct, turned back at %.1f s: %s, r %.0f m" % [t_turn, _m.summary(), _r()])
	_check(_air(), "flying home")
	_check(_m.bursts == b_settled and _m.hits == h_settled, "turned for home, the fire stopped (no burst in the last 5 s; last at %.1f s, turned at %.1f s)" % [_m.last_burst_t, t_turn])
	_check(_m.stage == JetFlakMod.Stage.RELENT or _m.stage == JetFlakMod.Stage.NONE, "stage %s" % JetFlakMod.STAGE_NAMES[_m.stage])


func _easy_case() -> void:
	if not await _board("easy"):
		_check(false, "boarded the Ho 229 on Easy with the flak module")
		return
	_place(float(_bc["warn_m"]) - 60.0, 70.0, 100.0)
	var far: Array = [0.0]
	await _fly(25.0, _out_inp, Callable(), func() -> void: far[0] = maxf(float(far[0]), _r()))
	print("[flak] easy: %s, furthest %.0f m, health %.0f" % [_m.summary(), float(far[0]), _f.health if _alive() else 0.0])
	_check(_air(), "Easy: still flying")
	_check(_m.bursts > 0, "Easy: ranged (%d bursts: the reason for the turn home)" % _m.bursts)
	_check(_m.hits == 0 and _m.damage == 0.0 and _alive() and _f.health >= 100.0, "Easy: never a hit, no damage")
	_check(float(far[0]) < float(_bc["turn_m"]) + 400.0, "Easy: the assist turns it home (furthest %.0f m with the stick held out; now %.0f m)" % [float(far[0]), _r()])


# ================================================================== the numbers

func _measure_all() -> void:
	print("[flak-measure] | level | runs | first ranging burst to first hit (s) | hits / 10 s out | damage / 10 s out | airframe lost (of runs) | time to lose it (s from the first burst) | turn back at the first ranging burst: damage | at the first aimed burst | after 5 s of aimed fire | crashed into the ground |")
	print("[flak-measure] |---|---|---|---|---|---|---|---|---|---|---|")
	for level: String in ["easy", "assisted", "direct"]:
		var tfh: Array = []
		var hpt: Array = []
		var dpt: Array = []
		var lost: Array = []
		var crashes: int = 0
		var tb: Array = [[], [], []]
		for sd: int in _seeds:
			var brg: float = 360.0 * float(sd) / float(_seeds) + 13.0
			# straight out
			if not await _board(level):
				continue
			_place(float(_bc["warn_m"]) - 40.0, brg, 105.0)
			_m.rng.seed = 1000 + sd
			await _fly(60.0, _out_inp)
			var out_s: float = maxf(0.1, _m.out_t + _m.home_t)
			if _m.first_hit_t >= 0.0:
				tfh.append(_m.first_hit_t - _m.first_burst_t)
			hpt.append(float(_m.hits) / out_s * 10.0)
			dpt.append(_m.damage / out_s * 10.0)
			if not _air():
				if is_instance_valid(_f) and _f.crashed and _f.bailed == false and _m.damage < 99.0:
					crashes += 1   # (flew into the ground with airframe left: the far country, not the flak)
				lost.append(_m.clock - maxf(0.0, _m.first_burst_t))
			print("[flak-measure]   %s seed %d brg %.0f straight out: %s, %s" % [level, sd, brg, _m.summary(), "lost" if not _air() else "flying"])
			# turning back at each stage
			for st: int in 3:
				if not await _board(level):
					continue
				_place(float(_bc["warn_m"]) - 40.0, brg, 105.0)
				_m.rng.seed = 2000 + sd * 3 + st
				var trig: Callable
				match st:
					0:
						trig = func() -> bool: return _m.bursts >= 1
					1:
						trig = func() -> bool: return _m.aimed_bursts >= 1 or (level == "easy" and _m.out_t >= 6.0)
					_:
						trig = func() -> bool: return _m.aim_t >= 5.0 or (level == "easy" and _m.out_t >= 10.0)
				await _fly(40.0, _out_inp, trig)
				var d0: float = _m.damage
				if _air():
					await _fly(14.0, _home_inp)
				tb[st].append(_m.damage - d0)
				if is_instance_valid(_f) and _f.crashed and not _f.bailed and _m.damage < 99.0:
					crashes += 1
		print("[flak-measure] | %s | %d | %s | %s | %s | %d of %d | %s | %s | %s | %s | %d |" % [level, _seeds, _stat(tfh, "never"), _stat(hpt), _stat(dpt), lost.size(), _seeds, _stat(lost, "-"), _stat(tb[0]), _stat(tb[1]), _stat(tb[2]), crashes])


## [mean, median, max] of `a`.
static func _mean_max(a: PackedInt32Array) -> Vector3:
	if a.is_empty():
		return Vector3.ZERO
	var b: PackedInt32Array = a.duplicate()
	b.sort()
	var s: float = 0.0
	for v: int in b:
		s += float(v)
	return Vector3(s / float(b.size()), float(b[b.size() / 2]), float(b[b.size() - 1]))


static func _stat(a: Array, none: String = "0") -> String:
	if a.is_empty():
		return none
	var s: float = 0.0
	var lo: float = INF
	var hi: float = -INF
	for v: Variant in a:
		s += float(v)
		lo = minf(lo, float(v))
		hi = maxf(hi, float(v))
	return "%.1f (%.1f..%.1f)" % [s / float(a.size()), lo, hi]


func _finish() -> void:
	if _alive():
		_f._finish(false)
	if _fails.is_empty():
		print("RESULT PASS smoke_jet_flak")
	else:
		print("RESULT FAIL smoke_jet_flak: %s" % "; ".join(_fails))
	get_tree().quit(0 if _fails.is_empty() else 1)
