extends Node
## UPDATE 25 (T-350) movement probe: the real local Player on a flat floor, driven through its input actions, measured at
## three physics rates (30, 60 and 144 Hz: Engine.physics_ticks_per_second is switched per pass, so every
## _physics_process of the Player and the WeaponHolder runs with that delta) and printed as one table: a row per number,
## a column per rate, the spread between the rates and a flag where it is over 2 %.
## This is the "Today" column of the UPDATE 25 audit and the reference for the frame-rate tests.
##   godot --headless --audio-driver Dummy --fixed-fps 144 --path . res://gravelight/tools_src/move_probe.tscn -- [--out=<abs>.md] [--json=<abs>.json] [--hz=30,60,144]
## Run it with --fixed-fps 144 (every pass then gets at most one physics tick per frame, whatever the rate).
## Times that cross a threshold are interpolated between ticks (so a 30 Hz tick does not read as a slower player);
## the "quantised" note marks a spread under one 30 Hz tick (or the distance that is worth), which is the sampling,
## not the controller. Prints "[move-probe] ..." lines and "[move-probe] RESULT PASS|FAIL" (FAIL only if a pass could
## not run or a number is NaN: a spread is a finding, not a failure).

const HZS: Array = [30, 60, 144]
const FLOOR_HALF: float = 120.0
const START: Vector3 = Vector3(0.0, 0.05, 100.0)
const SLOW_DT: float = 1.0 / 30.0
## One gun per class: [class label, weapon id].
const CLASS_GUNS: Array = [["pistol", &"m1911"], ["smg", &"thompson"], ["rifle", &"m1_garand"], ["bolt", &"kar98k"],
	["assault", &"stg44"], ["shotgun", &"trench_gun"], ["lmg", &"mg42"], ["sniper", &"springfield"]]

var _p: Player
var _hz: int = 60
var _res: Dictionary = {}        # metric key -> {hz -> value}
var _meta: Dictionary = {}       # metric key -> [label, unit, tolerance (same unit)]
var _keys: Array = []
var _bad: int = 0
var _shot_t: float = -1.0
var _clock: float = 0.0
var _out_md: String = ""
var _out_json: String = ""
var _hz_list: Array = HZS.duplicate()
var _gun_note: String = ""


func _ready() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out_md = a.substr(6)
		elif a.begins_with("--json="):
			_out_json = a.substr(7)
		elif a.begins_with("--hz="):
			_hz_list = Array(a.substr(5).split(",", false)).map(func(s: String) -> int: return int(s))
	ProfileSave.path = "user://_qa_profile.json"
	ProfileSave.profile = ProfileSave.new_profile()
	GLSettings.values["bots"] = 0
	GLSettings.values["sprint_mode"] = "hold"
	GLSettings.values["prone_enabled"] = true    # prone is reachable for its row
	GameState.god_mode = true
	GameState.player_ids = [1]
	GLSettings.apply_bindings()
	GLBus.weapon_fired.connect(func(_pid: int, _w: StringName, _u: bool, _o: Vector3, _d: Vector3) -> void:
		if _shot_t < 0.0:
			_shot_t = _clock)
	_run.call_deferred()


func _process(_d: float) -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


# ---------------------------------------------------------------- plumbing

func _build() -> void:
	var body: StaticBody3D = StaticBody3D.new()
	body.name = "Floor"
	var cs: CollisionShape3D = CollisionShape3D.new()
	var bs: BoxShape3D = BoxShape3D.new()
	bs.size = Vector3(FLOOR_HALF * 2.0, 1.0, FLOOR_HALF * 2.0)
	cs.shape = bs
	body.add_child(cs)
	add_child(body)
	body.global_position = Vector3(0.0, -0.5, 0.0)
	_p = Player.new()
	_p.name = "Player1"
	add_child(_p)
	_p.global_position = START
	RoundManager.stop()
	GameState.phase = GameState.Phase.PLAYING
	GameState.input_blocked = false
	_p.set_process_unhandled_input(false)


func _dt() -> float:
	return 1.0 / float(_hz)


func _ticks(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame
		_clock += _dt()


## Sample the player for `seconds` of simulated time: one dict per physics tick (and the start state as sample 0).
func _record(seconds: float) -> Array:
	var out: Array = []
	var n: int = roundi(seconds * float(_hz))
	out.append(_sample(0.0))
	for i: int in n:
		await get_tree().physics_frame
		_clock += _dt()
		out.append(_sample(float(i + 1) * _dt()))
	return out


func _sample(t: float) -> Dictionary:
	var pos: Vector3 = _p.global_position
	return {"t": t, "v": _p.horizontal_speed(), "x": pos.x, "y": pos.y, "z": pos.z, "floor": _p.is_on_floor(),
		"stam": float(_p.get("_stamina")), "ads": _p.weapons.ads_t, "slide": _p.sliding, "sprint": _p.sprinting,
		"vx": _p.velocity.x, "vy": _p.velocity.y}


func _release_all() -> void:
	for a: StringName in [&"move_forward", &"move_back", &"move_left", &"move_right", &"sprint", &"fire", &"ads", &"crouch", &"jump", &"reload", &"melee"]:
		Input.action_release(a)


func _place(pos: Vector3 = START, yaw_deg: float = 0.0) -> void:
	_release_all()
	_p.global_position = pos
	_p.velocity = Vector3.ZERO
	_p.rotation.y = deg_to_rad(yaw_deg)
	_p.set("_pitch", 0.0)
	_p.crouching = false
	_p.prone = false
	_p.sliding = false
	_p.sprinting = false
	_p.set("_stamina", float(GLData.table("player")["sprint_duration"]))
	_p.set("_stamina_wait", 0.0)
	_p.set("_slide_cd", 0.0)
	_p.set("_jump_buf", 0.0)
	_p.set("_sprint_block", 0.0)
	_p.set("_view_off", Vector3.ZERO)
	_p.weapons.ads_t = 0.0
	_p.weapons.set("_fire_cd", 0.0)
	_p.weapons.set("_sprint_out_t", 0.0)
	await _ticks(int(ceil(0.4 * float(_hz))))   # settle: land on the floor, let a stance ease finish
	_p.velocity = Vector3(0.0, _p.velocity.y, 0.0)


func _tap(a: StringName) -> void:
	Input.action_press(a)
	await _ticks(1)
	Input.action_release(a)


func _give(id: StringName) -> WeaponInstance:
	var h: WeaponHolder = _p.weapons
	h.give_weapon(id)
	if h.current() == null or h.current().id != id:
		h.current_index = h.slots.find(h.find_weapon(id))
		h.call("_rebuild_gun")
	var w: WeaponInstance = h.current()
	w.refill()
	h.set("_swap_t", 0.0)
	h.set("_reloading", false)
	return w


## Linear interpolation of the first time `key` crosses `level` (rising or falling) in the samples; -1 if it never does.
func _cross_t(s: Array, key: String, level: float, rising: bool) -> float:
	for i: int in range(1, s.size()):
		var a: float = float((s[i - 1] as Dictionary)[key])
		var b: float = float((s[i] as Dictionary)[key])
		if (rising and a < level and b >= level) or (not rising and a > level and b <= level):
			var f: float = (level - a) / (b - a) if b != a else 0.0
			var t0: float = float((s[i - 1] as Dictionary)["t"])
			var t1: float = float((s[i] as Dictionary)["t"])
			return t0 + f * (t1 - t0)
	return -1.0


## Horizontal distance from sample 0 at time t (interpolated between ticks).
func _dist_at(s: Array, t: float) -> float:
	var p0: Dictionary = s[0]
	for i: int in range(1, s.size()):
		var t1: float = float((s[i] as Dictionary)["t"])
		if t1 >= t:
			var a: Dictionary = s[i - 1]
			var b: Dictionary = s[i]
			var t0: float = float(a["t"])
			var f: float = (t - t0) / (t1 - t0) if t1 > t0 else 0.0
			var x: float = lerpf(float(a["x"]), float(b["x"]), f)
			var z: float = lerpf(float(a["z"]), float(b["z"]), f)
			return Vector2(x - float(p0["x"]), z - float(p0["z"])).length()
	var l: Dictionary = s[s.size() - 1]
	return Vector2(float(l["x"]) - float(p0["x"]), float(l["z"]) - float(p0["z"])).length()


func _top(s: Array) -> float:
	return float((s[s.size() - 1] as Dictionary)["v"])


func _put(key: String, label: String, unit: String, tol: float, value: float) -> void:
	if is_nan(value) or is_inf(value):
		_bad += 1
	if not _res.has(key):
		_res[key] = {}
		_meta[key] = [label, unit, tol]
		_keys.append(key)
	(_res[key] as Dictionary)[_hz] = value


func _log(what: String, v: Variant) -> void:
	print("[move-probe] %3d Hz  %-52s = %s" % [_hz, what, str(v)])


# ---------------------------------------------------------------- the measurements

func _pass() -> void:
	var cfg: Dictionary = GLData.table("player")
	var mv: Dictionary = GLData.table("movement")
	# ---- the reference gun for the locomotion rows: the start loadout's
	var w0: WeaponInstance = _give(&"m1911")
	_gun_note = "%s (move_mult %.2f)" % [w0.id, _p.weapons.move_mult()]
	# walk: start, top speed, stop
	await _place()
	Input.action_press(&"move_forward")
	var s: Array = await _record(1.5)
	var top_w: float = _top(s)
	var t95: float = _cross_t(s, "v", 0.95 * top_w, true)
	_put("walk_top", "walk top speed", "m/s", 0.02, top_w)
	_put("walk_t95", "walk: time to 95 % of top speed", "s", SLOW_DT, t95)
	_put("walk_d95", "walk: distance to 95 % of top speed", "m", top_w * SLOW_DT, _dist_at(s, t95))
	var rel_p: Vector3 = _p.global_position
	Input.action_release(&"move_forward")
	s = await _record(1.0)
	var ts: float = _cross_t(s, "v", 0.05, false)
	_put("walk_stop_t", "stop from walk: time to 0.05 m/s", "s", SLOW_DT, ts)
	_put("walk_stop_d", "stop from walk: distance", "m", top_w * SLOW_DT, _dist_at(s, ts))
	_log("walk top / t95 / stop t / stop d", "%.3f / %.3f / %.3f / %.3f" % [top_w, t95, ts, _dist_at(s, ts)])
	# sprint: start, top speed, stop
	await _place()
	Input.action_press(&"move_forward")
	Input.action_press(&"sprint")
	s = await _record(1.5)
	var top_s: float = _top(s)
	t95 = _cross_t(s, "v", 0.95 * top_s, true)
	_put("sprint_top", "sprint top speed", "m/s", 0.02, top_s)
	_put("sprint_t95", "sprint: time to 95 % of top speed", "s", SLOW_DT, t95)
	_put("sprint_d95", "sprint: distance to 95 % of top speed", "m", top_s * SLOW_DT, _dist_at(s, t95))
	Input.action_release(&"move_forward")
	Input.action_release(&"sprint")
	s = await _record(1.0)
	ts = _cross_t(s, "v", 0.05, false)
	_put("sprint_stop_t", "stop from sprint: time to 0.05 m/s", "s", SLOW_DT, ts)
	_put("sprint_stop_d", "stop from sprint: distance", "m", top_s * SLOW_DT, _dist_at(s, ts))
	_log("sprint top / t95 / stop t / stop d", "%.3f / %.3f / %.3f / %.3f" % [top_s, t95, ts, _dist_at(s, ts)])
	# strafe reversal: A held to speed, then D: time until 95 % of the speed to the right
	await _place()
	Input.action_press(&"move_left")
	await _ticks(int(0.6 * float(_hz)))
	Input.action_release(&"move_left")
	Input.action_press(&"move_right")
	s = await _record(1.0)
	var rv: float = _cross_t(s, "vx", 0.95 * top_w, true)
	_put("reverse_t", "strafe reversal: time to 95 % the other way", "s", SLOW_DT, rv)
	# ADS walk: aim and walk; the steady speed
	await _place()
	Input.action_press(&"ads")
	Input.action_press(&"move_forward")
	s = await _record(2.0)
	_put("ads_walk", "ADS walk top speed", "m/s", 0.02, _top(s))
	# crouch walk
	await _place()
	await _tap(&"crouch")
	await _ticks(int(0.6 * float(_hz)))
	Input.action_press(&"move_forward")
	s = await _record(1.5)
	_put("crouch_walk", "crouch walk top speed", "m/s", 0.02, _top(s))
	# prone walk (the Prone setting is on for this probe): hold crouch past the prone hold time, then crawl
	await _place()
	Input.action_press(&"crouch")
	await _ticks(int((float((mv.get("prone", {}) as Dictionary).get("hold", 0.45)) + 0.25) * float(_hz)))
	var went_prone: bool = _p.prone
	Input.action_release(&"crouch")
	await _ticks(int(0.4 * float(_hz)))
	Input.action_press(&"move_forward")
	s = await _record(1.5)
	_put("prone_walk", "prone crawl top speed", "m/s", 0.02, _top(s) if went_prone else -1.0)
	_log("ads / crouch / prone speed (prone reached: %s)" % went_prone, "%.3f" % _top(s))
	# slide: sprint to speed, tap crouch, record until the slide ends
	await _place()
	Input.action_press(&"move_forward")
	Input.action_press(&"sprint")
	await _ticks(int(1.2 * float(_hz)))
	var p_sl: Vector3 = _p.global_position
	await _tap(&"crouch")
	s = await _record(2.0)
	var slid_peak: float = 0.0
	var slide_end: float = -1.0
	for r: Variant in s:
		var d: Dictionary = r
		slid_peak = maxf(slid_peak, float(d["v"]))
		if slide_end < 0.0 and not bool(d["slide"]) and float(d["t"]) > 0.05:
			slide_end = float(d["t"])
	var slid_d: float = Vector2(_p.global_position.x - p_sl.x, _p.global_position.z - p_sl.z).length()
	if slide_end > 0.0:
		var s0: Dictionary = s[0]
		slid_d = _dist_at(s, slide_end) + Vector2(float(s0["x"]) - p_sl.x, float(s0["z"]) - p_sl.z).length()   # plus the tap's own tick
	_put("slide_peak", "slide peak speed", "m/s", 0.05, slid_peak)
	_put("slide_t", "slide: duration", "s", SLOW_DT, slide_end)
	_put("slide_d", "slide: distance", "m", top_s * SLOW_DT, slid_d)
	_log("slide peak / s / m", "%.2f / %.3f / %.2f" % [slid_peak, slide_end, slid_d])
	# jump: standing apex and air time
	await _place()
	var y0: float = _p.global_position.y
	await _tap(&"jump")
	s = await _record(1.6)
	var apex: float = 0.0
	for r2: Variant in s:
		apex = maxf(apex, float((r2 as Dictionary)["y"]) - y0)
	var land_t: float = _cross_t(s, "y", y0 + 0.001, false)
	_put("jump_apex", "jump apex height (standing)", "m", 0.005, apex)
	_put("jump_air", "jump air time (standing)", "s", SLOW_DT, land_t)
	_log("jump apex / air s", "%.3f / %.3f" % [apex, land_t])
	# sprint jump distance
	await _place()
	Input.action_press(&"move_forward")
	Input.action_press(&"sprint")
	await _ticks(int(1.0 * float(_hz)))
	var pj: Vector3 = _p.global_position
	var yj: float = pj.y
	await _tap(&"jump")
	s = await _record(1.6)
	var landed_i: int = -1
	var left: bool = false
	for i: int in s.size():
		var d2: Dictionary = s[i]
		if not bool(d2["floor"]):
			left = true
		elif left:
			landed_i = i
			break
	var jd: float = -1.0
	if landed_i > 0:
		var l: Dictionary = s[landed_i]
		jd = Vector2(float(l["x"]) - pj.x, float(l["z"]) - pj.z).length()
	_put("jump_sprint_d", "sprint jump distance", "m", top_s * SLOW_DT, jd)
	# air strafe: a standing jump, D pressed on the first airborne tick (not before: the take-off tick would run the ground
	# acceleration for one whole tick, which is longer at 30 Hz): sideways metres until the landing
	await _place()
	var xa: float = _p.global_position.x
	await _tap(&"jump")
	var guard: int = 0
	while _p.is_on_floor() and guard < 3 * _hz:
		await _ticks(1)
		guard += 1
	Input.action_press(&"move_right")
	s = await _record(1.6)
	var air_i: int = -1
	for i2: int in range(1, s.size()):
		if bool((s[i2] as Dictionary)["floor"]):
			air_i = i2
			break
	var air_x: float = (float((s[air_i] as Dictionary)["x"]) - xa) if air_i > 0 else -1.0
	_put("air_strafe_d", "air strafe: sideways metres in one jump (D from take-off)", "m", top_w * SLOW_DT, air_x)
	_log("sprint-jump d / air-strafe d", "%.2f / %.2f" % [jd, air_x])
	# stamina: sprint from full until it gives out (released the tick it does), then the refill
	await _place()
	var full: float = float(cfg["sprint_duration"])
	Input.action_press(&"move_forward")
	Input.action_press(&"sprint")
	s = [_sample(0.0)]
	var ng: int = 0
	while float(_p.get("_stamina")) > 0.0 and ng < int((full + 3.0) * float(_hz)):
		await _ticks(1)
		ng += 1
		s.append(_sample(float(ng) * _dt()))
	var drain: float = _cross_t(s, "stam", 0.0001, false)
	if drain < 0.0:
		drain = float((s[s.size() - 1] as Dictionary)["t"])
	_put("stam_drain", "stamina: sprint time from full to empty", "s", SLOW_DT, drain)
	Input.action_release(&"sprint")
	Input.action_release(&"move_forward")
	var empty_stam: float = float(_p.get("_stamina"))
	s = await _record(9.0)
	var start_refill: float = _cross_t(s, "stam", empty_stam + 0.0005, true)
	var refilled: float = _cross_t(s, "stam", full - 0.0005, true)
	_put("stam_delay", "stamina: wait from empty before it refills", "s", SLOW_DT, start_refill)
	_put("stam_refill", "stamina: empty to full (wait included)", "s", SLOW_DT, refilled)
	_log("stamina drain / wait / refill", "%.3f / %.3f / %.3f" % [drain, start_refill, refilled])
	# per class: sprint-out to first shot, and the time to aim
	for row: Array in CLASS_GUNS:
		var id: StringName = row[1]
		var gun: WeaponInstance = _give(id)
		if gun == null or gun.id != id:
			_bad += 1
			continue
		await _place()
		Input.action_press(&"move_forward")
		Input.action_press(&"sprint")
		await _ticks(int(1.0 * float(_hz)))
		_shot_t = -1.0
		var t_press: float = _clock
		Input.action_press(&"fire")
		await _ticks(int(1.2 * float(_hz)))
		Input.action_release(&"fire")
		var out_t: float = (_shot_t - t_press) if _shot_t >= 0.0 else -1.0
		_put("sprintout_" + String(row[0]), "sprint-out to first shot: %s (%s)" % [row[0], id], "s", SLOW_DT, out_t)
		await _place()
		Input.action_press(&"ads")
		s = await _record(1.2)
		var t10: float = _cross_t(s, "ads", 0.1, true)
		var t90: float = _cross_t(s, "ads", 0.9, true)
		_put("ads_" + String(row[0]), "time to ADS: %s (%s)" % [row[0], id], "s", SLOW_DT, (t90 - t10) / 0.8 if t10 >= 0.0 and t90 >= 0.0 else -1.0)
		_log("%s %s: sprint-out first shot / ADS time" % [row[0], id], "%.3f / %.3f" % [out_t, (t90 - t10) / 0.8])
	_give(&"m1911")
	_release_all()


func _run() -> void:
	_build()
	await get_tree().process_frame
	await _ticks(20)
	for hz: Variant in _hz_list:
		_hz = int(hz)
		Engine.physics_ticks_per_second = _hz
		Engine.max_physics_steps_per_frame = 8
		await get_tree().process_frame
		await _ticks(10)
		print("[move-probe] --- pass at %d Hz (physics tick %.5f s)" % [_hz, _dt()])
		await _pass()
	Engine.physics_ticks_per_second = 60
	_report()
	var ok: bool = _bad == 0
	print("[move-probe] RESULT %s (%d problems)" % ["PASS" if ok else "FAIL", _bad])
	get_tree().quit(0 if ok else 1)


# ---------------------------------------------------------------- the table

func _report() -> void:
	var lines: PackedStringArray = []
	var head: String = "| number | unit |"
	var sep: String = "|---|---|"
	for hz: Variant in _hz_list:
		head += " %d Hz |" % int(hz)
		sep += "---:|"
	head += " spread % | differs > 2 % | note |"
	sep += "---:|---|---|"
	lines.append(head)
	lines.append(sep)
	var flagged: int = 0
	var quantised: int = 0
	var json: Dictionary = {"gun": _gun_note, "hz": _hz_list, "rows": {}}
	for k: Variant in _keys:
		var key: String = str(k)
		var m: Array = _meta[key]
		var vals: Array = []
		var cells: String = ""
		for hz2: Variant in _hz_list:
			var v: float = float((_res[key] as Dictionary).get(int(hz2), NAN))
			vals.append(v)
			cells += " %s |" % _fmt(v, str(m[1]))
		var lo: float = INF
		var hi: float = -INF
		for v2: Variant in vals:
			lo = minf(lo, float(v2))
			hi = maxf(hi, float(v2))
		var spread: float = 0.0
		if hi > -INF and maxf(absf(hi), absf(lo)) > 0.0:
			spread = 100.0 * (hi - lo) / maxf(absf(hi), absf(lo))
		var over: bool = spread > 2.0
		var note: String = ""
		if over:
			flagged += 1
			if hi - lo <= float(m[2]) + 0.0005:
				note = "quantised (within one 30 Hz tick)"
				quantised += 1
		if lo < 0.0:
			note = (note + " not reached").strip_edges()
		lines.append("| %s | %s |%s %.1f | %s | %s |" % [m[0], m[1], cells, spread, "**YES**" if over else "no", note])
		(json["rows"] as Dictionary)[key] = {"label": m[0], "unit": m[1], "values": vals, "spread_pct": snappedf(spread, 0.1)}
	var cfg: Dictionary = GLData.table("player")
	var mv: Dictionary = GLData.table("movement")
	var data: String = "walk %.2f, sprint %.2f, crouch %.2f, prone %.2f m/s; ADS x%.2f; accel_time %.2f s, decel_time %.2f s; jump_velocity %.2f m/s, gravity %.1f m/s^2; stamina %.1f s, recharge delay %.1f s, refill 1.5/s; slide speed %.1f, friction %.1f, min %.1f" % [
		float(cfg["walk_speed"]), float(cfg["sprint_speed"]), float(cfg["crouch_speed"]), float((mv["prone"] as Dictionary)["speed"]), float(mv["ads_move_mult"]),
		float(mv["accel_time"]), float(mv["decel_time"]), float(cfg["jump_velocity"]), GameState.g_player(), float(cfg["sprint_duration"]),
		float(cfg["sprint_recharge_delay"]), float((cfg["slide"] as Dictionary)["speed"]), float((cfg["slide"] as Dictionary)["friction"]), float((cfg["slide"] as Dictionary)["min_speed"])]
	json["data"] = data
	var md: String = "Reference gun for the locomotion rows: %s. Physics tick rate set per column (Engine.physics_ticks_per_second).
Data (player.json / movement.json): %s.

%s

%d of %d rows differ by more than 2 %% across the three rates (%d of those within one 30 Hz tick, which is the sampling).
" % [
		_gun_note, data, "
".join(lines), flagged, _keys.size(), quantised]
	print("[move-probe-md] begin")
	print(md)
	print("[move-probe-md] end")
	if _out_md != "":
		var f: FileAccess = FileAccess.open(_out_md, FileAccess.WRITE)
		if f != null:
			f.store_string(md)
			f.close()
	if _out_json != "":
		var fj: FileAccess = FileAccess.open(_out_json, FileAccess.WRITE)
		if fj != null:
			fj.store_string(JSON.stringify(json, "  "))
			fj.close()


static func _fmt(v: float, unit: String) -> String:
	if is_nan(v):
		return "n/a"
	if v < 0.0:
		return "-"
	return ("%.3f" if unit == "s" or unit == "m" or unit == "m/s" else "%.2f") % v
