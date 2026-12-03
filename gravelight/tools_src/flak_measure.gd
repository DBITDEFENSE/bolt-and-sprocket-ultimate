extends Node
## T-375 (UPDATE 27b): the numbers table of docs/u27b/t375_flak.md. A world of its own (a SubViewport with
## own_world_3d: a 6 km flat floor, the stand-in airframe; Map 0 itself stepped a 60 s run in minutes on the busy PC),
## the flight stepped by hand at 60 Hz. For each level, `--seeds=N` runs a row (default 10), each on its own bearing:
##   straight out   a scripted pilot holds the aim straight out from the centre (the forced turn at hard_m brings it
##                  round; it points out again) for 60 s: first ranging burst to first hit, hits and damage per 10 s
##                  outside, whether and when the airframe is lost
##   turning back   the same pilot turns for home at the first ranging burst, at the first aimed burst, after 5 s of
##                  aimed fire: the damage taken from the turn on
##   godot --headless --audio-driver Dummy --path . res://gravelight/tools_src/flak_measure.tscn [-- --seeds=10]

const DT: float = 1.0 / 60.0
const PER: int = 120
const ALT: float = 280.0
const SPEED: float = 105.0

var _vp: SubViewport
var _host: Node3D
var _p: Player
var _af: JetStandIn
var _f: JetFlight
var _m: JetFlakMod
var _c: Vector2
var _bc: Dictionary
var _seeds: int = 10


func _ready() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--seeds="):
			_seeds = maxi(1, int(a.trim_prefix("--seeds=")))
	GameState.gravity_scale = 1.0
	GameState.god_mode = true
	GLSettings.values["jet_aim_pull"] = false
	_run.call_deferred()


func _run() -> void:
	_bc = GLData.table("jet")["bounds"]
	_c = Vector2(float(_bc["center"][0]), float(_bc["center"][1]))
	_vp = SubViewport.new()
	_vp.own_world_3d = true
	_vp.size = Vector2i(8, 8)
	_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(_vp)
	_host = Node3D.new()
	_vp.add_child(_host)
	var body: StaticBody3D = StaticBody3D.new()
	var cs: CollisionShape3D = CollisionShape3D.new()
	var bs: BoxShape3D = BoxShape3D.new()
	bs.size = Vector3(8000, 2, 8000)
	cs.shape = bs
	body.add_child(cs)
	_host.add_child(body)
	body.global_position = Vector3(0, -1, 0)
	_p = Player.new()
	_p.player_id = 1
	_p.bot_driven = true
	_host.add_child(_p)
	_af = JetStandIn.new()
	_host.add_child(_af)
	_af.global_position = Vector3(12, 0, 700)
	_af.strip = {"center": Vector3(12, 0, 530), "dir": Vector3(0, 0, -1), "length": 340.0, "width": 30.0}
	await get_tree().physics_frame
	print("[flak-measure] | level | runs | first ranging burst to first hit (s) | hits / 10 s out | damage / 10 s out | airframe lost | time to lose it (s from the first burst) | turn back at the first ranging burst: damage | at the first aimed burst | after 5 s of aimed fire |")
	print("[flak-measure] |---|---|---|---|---|---|---|---|---|---|")
	var t_start: int = Time.get_ticks_msec()
	for level: String in ["easy", "assisted", "direct"]:
		var tfh: Array = []
		var hpt: Array = []
		var dpt: Array = []
		var lost: Array = []
		var tb: Array = [[], [], []]
		var tb_lost: Array = [0, 0, 0]
		for sd: int in _seeds:
			var brg: float = 360.0 * float(sd) / float(_seeds) + 13.0
			_board(level, brg, 1000 + sd)
			await _fly(60.0, _out_inp)
			var out_s: float = maxf(0.1, _m.out_t + _m.home_t)
			if _m.first_hit_t >= 0.0:
				tfh.append(_m.first_hit_t - _m.first_burst_t)
			hpt.append(float(_m.hits) / out_s * 10.0)
			dpt.append(_m.damage / out_s * 10.0)
			if not _air():
				lost.append(_m.clock - maxf(0.0, _m.first_burst_t))
			print("[flak-measure]   %s seed %d brg %.0f straight out: %s, %s" % [level, sd, brg, _m.summary(), "LOST" if not _air() else "flying"])
			for st: int in 3:
				_board(level, brg, 2000 + sd * 3 + st)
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
				var r0: float = _m.radius
				var h0: int = _m.hits
				var o0: float = _m.out_t
				if _air():
					await _fly(15.0, _home_inp)
				tb[st].append(_m.damage - d0)
				if level != "easy":
					print("[flak-measure]   %s seed %d turn back %d at r %.0f out %.1f: +%d hits +%.1f damage, last burst %.1f s after the turn, %s" % [level, sd, st, r0, o0, _m.hits - h0, _m.damage - d0, _m.last_burst_t - (_m.clock - 15.0) if _air() else -1.0, "flying" if _air() else "LOST"])
				if not _air():
					tb_lost[st] = int(tb_lost[st]) + 1
		print("[flak-measure] | %s | %d | %s | %s | %s | %d of %d | %s | %s | %s | %s |" % [level, _seeds, _stat(tfh, "never"), _stat(hpt), _stat(dpt), lost.size(), _seeds, _stat(lost, "-"),
			_stat(tb[0]) + _lost_note(int(tb_lost[0])), _stat(tb[1]) + _lost_note(int(tb_lost[1])), _stat(tb[2]) + _lost_note(int(tb_lost[2]))])
	print("[flak-measure] done in %.0f s" % (float(Time.get_ticks_msec() - t_start) / 1000.0))
	get_tree().quit(0)


static func _lost_note(n: int) -> String:
	return "" if n == 0 else ", %d lost" % n


func _air() -> bool:
	return is_instance_valid(_f) and _f.phase == JetFlight.Phase.AIR


## A fresh flight on `level`, in the air warn_m - 40 m out on compass bearing `brg`, flying straight out.
func _board(level: String, brg: float, rng_seed: int) -> void:
	if is_instance_valid(_f):
		_f.queue_free()
	if _p.carry != null:
		_p.end_carry(_p.carry)
	GLSettings.values["jet_assist_level"] = level
	_f = JetFlight.spawn_local(_p, _af, null)
	_f.manual = true
	_f.demons_enabled = false
	_m = JetMods.find(_f, &"JetFlakMod") as JetFlakMod
	var out: Vector3 = Vector3(sin(deg_to_rad(brg)), 0.0, -cos(deg_to_rad(brg)))
	_f.phase = JetFlight.Phase.AIR
	_f.chocked = false
	_f.s.on_ground = false
	_f.s.pos = Vector3(_c.x, ALT, _c.y) + out * (float(_bc["warn_m"]) - 40.0)
	_f.s.basis = Basis.looking_at(out, Vector3.UP)
	_f.s.gear_down = false
	_f.s.gear_pos = 0.0
	_f.s.flap_detent = 0
	_f.s.flap_pos = 0.0
	FlightModel.trim_level(_f.s, SPEED, _f.fm)
	_f.s.throttle = 0.8
	var n: float = _f.fm.idle_n + (1.0 - _f.fm.idle_n) * 0.8
	_f.s.eng_n = [n, n]
	_f.aim_dir = out
	if _f.easy != null:
		_f.easy.takeoff = false
		_f.easy.started = true
		_f.easy.set_speed = clampf(SPEED, _f.easy.n("band_min", 60.0), _f.easy.n("band_max", 105.0))
	_m.reset()
	_m.rng.seed = rng_seed


func _out_inp() -> Dictionary:
	var o: Vector3 = Vector3(_f.s.pos.x - _c.x, 0.0, _f.s.pos.z - _c.y).normalized()
	return {"aim": o, "throttle_set": 0.8}


func _home_inp() -> Dictionary:
	var o: Vector3 = Vector3(_c.x - _f.s.pos.x, 0.0, _c.y - _f.s.pos.z).normalized()
	return {"aim": o, "throttle_set": 0.8}


func _fly(seconds: float, inp: Callable, stop: Callable = Callable()) -> void:
	var n: int = int(round(seconds / DT))
	var i: int = 0
	while i < n and _air():
		await get_tree().physics_frame
		for k: int in PER:
			if i >= n or not _air():
				break
			_f.input_override = inp.call()
			_f.step(DT)
			i += 1
			if stop.is_valid() and _air() and bool(stop.call()):
				return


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
