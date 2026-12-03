extends Node
## UPDATE 27b (T-373, the owner: "while flying theres some lag especially going fast"): what flying costs, measured on
## one fixed track. Headless (CPU work of a frame, no renderer):
##   godot --headless --audio-driver Dummy --fixed-fps 60 --path . res://gravelight/tools_src/perf_flight.tscn -- \
##       [--speeds=300,600,900] [--demons=on|off] [--seed=373] [--jetperf=on|off] [--walk]
## `--fixed-fps 60` before the `--`: every frame is one physics tick plus one process step with no sleep, so a frame's
## wall time is the CPU work of one 60 FPS frame (as perf_u27 / bot_perf).
## Map 0, the jet put in the air and flown along a fixed track by rail (its state is set on the track each tick, then
## the flight's own step runs: every query, mod, HUD and the camera work as in play): a circuit low over the village, a
## climb through the cloud deck to the north-east corner, a fast run corner to corner, back to the field. Each speed
## (the HUD's km/h, JetFlight.shown_kmh) flies it once. Per run: frame time p50 / p95 / p99 / max, the jet's own script
## time (JetFlight.step, JetFlight._process, JetHud._process: stepped by this tool and timed), physics ms, node builds
## (SceneTree.node_added), visibility toggles (Node3D.visibility_changed under the map), ground rays and terrain
## samples a tick (JetPerf counters), and the ten worst frames with what happened in them.
## `--jetperf=off` holds JetPerf's flight-time switches off (the A/B of this section's fixes; the counters still count).
## `--walk`: no jet; the player on foot at the inn with 24 zombies (the walking-play check: equal or better).
## Under WSL + Xvfb (tools/wsl_perf_flight.sh) `--views` adds render statistics instead: draw calls, objects and
## primitives (and the shadow pass's) on the ground at the strip and in the air at 150 m and 500 m over the map's
## middle, looking along and looking down.
## One RESULT line (measured, not judged: PASS when every run finished).

const MAP: String = "res://gravelight/maps/map00_crossroads/map00.tscn"
const KMH_PER_MPS: float = 7.2                     # (3.6 x jet.json hud.speed_scale 2.0: what the HUD shows)
const CENTER: Vector2 = Vector2(12.0, 20.0)
const STEP_M: float = 2.0
const SETTLE_FRAMES: int = 90
## The track's legs: [x, z, metres over the ground, leg]. The circuit is added in _build_track.
const LEGS: Array = [
	[300.0, -120.0, 120.0, "climb"], [420.0, -300.0, 300.0, "climb"], [470.0, -400.0, 450.0, "climb"],
	[380.0, -470.0, 300.0, "turn"], [250.0, -380.0, 150.0, "run"], [-400.0, 420.0, 150.0, "run"],
	[-470.0, 300.0, 140.0, "back"], [-360.0, 160.0, 120.0, "back"], [-150.0, 140.0, 100.0, "back"],
]

var speeds: PackedFloat32Array = PackedFloat32Array([300.0, 600.0, 900.0])
var demons: bool = true
var seed_v: int = 373
var jetperf: bool = true
var walk: bool = false
var views: bool = false
var far_views: bool = false
var far_test_m: float = 3200.0

var _map: MapRoot
var _p: Player
var _f: JetFlight
var _stage: String = "load"
var _wait: int = 0
var _prev_us: int = 0
var _run_i: int = 0
var _d: float = 0.0
var _v: float = 0.0
var _out: Array = []                 # one Dictionary per run
var _results: Array[String] = []
# the track (samples every STEP_M metres)
var _pts: PackedVector3Array = PackedVector3Array()
var _leg: PackedStringArray = PackedStringArray()
var _len: float = 0.0
# this run's per-frame records
var _fr: Dictionary = {}
var _nodes_added: int = 0
var _toggles: int = 0
var _step_us: int = 0
var _proc_us: int = 0
var _hud_us: int = 0
var _rays: int = 0
var _terrain: int = 0
var _ticks: int = 0
var _hooked: int = 0


func _ready() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--speeds="):
			speeds = PackedFloat32Array()
			for v: String in a.get_slice("=", 1).split(",", false):
				speeds.append(float(v))
		elif a.begins_with("--demons="):
			demons = a.get_slice("=", 1) != "off"
		elif a.begins_with("--seed="):
			seed_v = int(a.get_slice("=", 1))
		elif a.begins_with("--jetperf="):
			jetperf = a.get_slice("=", 1) != "off"
		elif a == "--walk":
			walk = true
		elif a == "--views":
			views = true
		elif a.begins_with("--far"):   # (T-373 round 3: what the pilot sees out at the flak's hard_m; frames + counts)
			views = true
			far_views = true
			if a.contains("="):
				far_test_m = float(a.get_slice("=", 1))
		elif a.begins_with("--preset="):   # low / medium / high / ultra / web (as perf_marks)
			var pr: String = a.get_slice("=", 1)
			GLSettings.values["graphics_preset"] = pr
			for k: Variant in (GLSettings.PRESETS.get(pr, {}) as Dictionary).keys():
				GLSettings.values[str(k)] = GLSettings.PRESETS[pr][k]
	ProfileSave.path = "user://_qa_perf_flight_profile.json"
	ProfileSave.profile = ProfileSave.new_profile()
	ProfileSave.profile["hints_seen"] = {"jet_flights": 99}
	GLSettings.values["bots"] = 0
	GameState.god_mode = true
	GameState.bot_count = 0
	Campaign.reset()
	JetPerf.disabled = not jetperf
	seed(seed_v)
	_map = (load(MAP) as PackedScene).instantiate() as MapRoot
	get_tree().root.add_child.call_deferred(_map)
	get_tree().node_added.connect(_on_node_added)


func _on_node_added(n: Node) -> void:
	_nodes_added += 1
	if n is Node3D and _stage == "fly":
		_hook(n as Node3D)


func _on_vis() -> void:
	_toggles += 1


func _hook(n: Node3D) -> void:
	if not n.visibility_changed.is_connected(_on_vis):
		n.visibility_changed.connect(_on_vis)
		_hooked += 1


func _hook_all(root: Node) -> void:
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n is Node3D:
			_hook(n as Node3D)
		for c: Node in n.get_children():
			stack.append(c)


# ================================================================== the stages

func _physics_process(delta: float) -> void:
	if _stage != "fly" or _f == null or not is_instance_valid(_f):
		return
	_rail(delta)
	var t0: int = Time.get_ticks_usec()
	_f.step(delta)
	_step_us += Time.get_ticks_usec() - t0
	_ticks += 1


func _process(delta: float) -> void:
	var now: int = Time.get_ticks_usec()
	var ms: float = float(now - _prev_us) / 1000.0 if _prev_us > 0 else 0.0
	_prev_us = now
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	match _stage:
		"load":
			if _map != null and _map.is_inside_tree() and _map.player != null:
				_p = _map.player
				_p.set_process_unhandled_input(false)
				_wait += 1
				if _wait > 240:
					_stage = "walk" if walk else ("views" if views else "board")
					_wait = 0
		"walk":
			_walk_frame(ms)
		"board":
			_board()
		"views":
			_views_frame()
		"settle":
			_proc_jet(delta)
			_wait += 1
			if _wait >= SETTLE_FRAMES:
				_start_run()
		"fly":
			_proc_jet(delta)
			_record(ms)
			if _d >= _len:
				_end_run()


func _proc_jet(delta: float) -> void:
	if _f == null or not is_instance_valid(_f):
		return
	var t0: int = Time.get_ticks_usec()
	_f.call(&"_process", delta)
	var t1: int = Time.get_ticks_usec()
	if _f.hud != null and is_instance_valid(_f.hud):
		_f.hud.call(&"_process", delta)
	var t2: int = Time.get_ticks_usec()
	_proc_us += t1 - t0
	_hud_us += t2 - t1


# ================================================================== the jet

func _board() -> void:
	var hub: JetHub = JetHub.find(get_tree())
	var af: Ho229Airframe = _map.get_node_or_null("Gameplay/Ho229") as Ho229Airframe
	if hub == null or af == null:
		_fail("no jet on Map 0")
		return
	RoundManager.stop()
	for pid: StringName in Ho229Airframe.PARTS:
		af.install(pid, true)
	hub.set_turnaround(af, 0.0)
	_p.global_position = af.global_position + af.global_basis.x * -6.0 + Vector3.UP * 0.2
	af.interact(_p)
	_f = _p.carry as JetFlight
	if _f == null:
		_fail("the Ho 229 could not be boarded")
		return
	_f.manual = true
	_f.set_process(false)
	if _f.hud != null:
		_f.hud.set_process(false)
	_f.demons_enabled = demons
	_f.phase = JetFlight.Phase.AIR
	_f.chocked = false
	_f.s.on_ground = false
	_f.s.gear_down = false
	_f.s.gear_pos = 0.0
	_f.s.flap_detent = 0
	_f.s.flap_pos = 0.0
	_build_track()
	_place(0.0, speeds[0] / KMH_PER_MPS)
	_f.call(&"_process", 0.0)
	_stage = "settle"
	_wait = 0
	print("[perf_flight] track %.0f m, %d samples; level %s; demons %s; jetperf %s" % [_len, _pts.size(), str(JetAssist.of(_f)), str(demons), str(jetperf)])


func _build_track() -> void:
	var ctrl: Array = []
	for i: int in 13:
		var a: float = TAU * float(i) / 12.0
		ctrl.append([CENTER.x + 240.0 * cos(a), CENTER.y - 240.0 * sin(a), 70.0, "circuit"])
	ctrl.append_array(LEGS)
	# Catmull-Rom through the control points, then even samples by arc length
	var raw: PackedVector3Array = PackedVector3Array()
	var raw_leg: PackedStringArray = PackedStringArray()
	for i: int in ctrl.size() - 1:
		var p0: Array = ctrl[maxi(i - 1, 0)]
		var p1: Array = ctrl[i]
		var p2: Array = ctrl[i + 1]
		var p3: Array = ctrl[mini(i + 2, ctrl.size() - 1)]
		for k: int in 40:
			var t: float = float(k) / 40.0
			var v: Vector3 = _cr(_v3(p0), _v3(p1), _v3(p2), _v3(p3), t)
			raw.append(v)
			raw_leg.append(str(p2[3]))
	raw.append(_v3(ctrl[ctrl.size() - 1]))
	raw_leg.append(str((ctrl[ctrl.size() - 1] as Array)[3]))
	_pts.clear()
	_leg.clear()
	_pts.append(raw[0])
	_leg.append(raw_leg[0])
	var carry: float = 0.0
	for i: int in range(1, raw.size()):
		var a: Vector3 = raw[i - 1]
		var b: Vector3 = raw[i]
		var seg: float = Vector2(b.x - a.x, b.z - a.z).length()
		var at: float = STEP_M - carry
		while at <= seg:
			var q: Vector3 = a.lerp(b, at / seg)
			_pts.append(q)
			_leg.append(raw_leg[i])
			at += STEP_M
		carry = seg - (at - STEP_M)
	# the height: y holds metres over the ground; made absolute, kept clear of every rise 150 m around, smoothed
	var n: int = _pts.size()
	var want: PackedFloat32Array = PackedFloat32Array()
	want.resize(n)
	for i: int in n:
		want[i] = _ground(_pts[i].x, _pts[i].z) + _pts[i].y
	var w: int = int(150.0 / STEP_M)
	var hi: PackedFloat32Array = PackedFloat32Array()
	hi.resize(n)
	for i: int in n:
		var m: float = -INF
		for j: int in range(maxi(0, i - w), mini(n, i + w + 1)):
			m = maxf(m, want[j])
		hi[i] = m
	for i: int in n:
		var s: float = 0.0
		var c: int = 0
		for j: int in range(maxi(0, i - w), mini(n, i + w + 1)):
			s += hi[j]
			c += 1
		_pts[i].y = s / float(c)
	_len = STEP_M * float(n - 1)


## The highest of the world's colliders and the open country under (x, z) (the track's planning only).
func _ground(x: float, z: float) -> float:
	var q: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(Vector3(x, 1200.0, z), Vector3(x, -200.0, z), JetFlight.MASK_GROUND)
	var hit: Dictionary = _map.get_world_3d().direct_space_state.intersect_ray(q)
	var y: float = (hit["position"] as Vector3).y if not hit.is_empty() else -INF
	return maxf(y, maxf(JetHub.terrain_height(get_tree(), x, z), 0.0))


static func _v3(a: Array) -> Vector3:
	return Vector3(float(a[0]), float(a[2]), float(a[1]))


static func _cr(p0: Vector3, p1: Vector3, p2: Vector3, p3: Vector3, t: float) -> Vector3:
	var t2: float = t * t
	var t3: float = t2 * t
	return 0.5 * ((2.0 * p1) + (-p0 + p2) * t + (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * t2 + (-p0 + 3.0 * p1 - 3.0 * p2 + p3) * t3)


## [position, unit tangent, leg] at `d` metres along the track.
func _at(d: float) -> Array:
	var f: float = clampf(d / STEP_M, 0.0, float(_pts.size() - 1))
	var i: int = mini(int(f), _pts.size() - 2)
	var p: Vector3 = _pts[i].lerp(_pts[i + 1], f - float(i))
	var tan: Vector3 = (_pts[i + 1] - _pts[i]).normalized()
	return [p, tan, _leg[i]]


## The jet put on the track at `d` m flying `v` m/s, banked for the turn there.
func _place(d: float, v: float) -> void:
	var a: Array = _at(d)
	var b: Array = _at(d + 30.0)
	var tan: Vector3 = a[1]
	var tan2: Vector3 = b[1]
	var flat: Vector3 = Vector3(tan.x, 0.0, tan.z).normalized()
	var turn: float = Vector3(tan.x, 0.0, tan.z).normalized().cross(Vector3(tan2.x, 0.0, tan2.z).normalized()).y
	var kappa: float = asin(clampf(turn, -1.0, 1.0)) / 30.0
	var roll: float = clampf(atan(v * v * kappa / 9.8), -1.2, 1.2)
	var up: Vector3 = Vector3.UP.rotated(flat, roll) if flat.length() > 0.5 else Vector3.UP
	_f.s.pos = a[0]
	_f.s.basis = Basis.looking_at(tan, up).orthonormalized()
	_f.s.vel = tan * v
	_f.s.speed = v
	_f.s.p = 0.0
	_f.s.q = 0.0
	_f.s.r = 0.0
	_f.s.throttle = 0.8
	_f.s.eng_n = [0.9, 0.9]
	_f.s.fuel = 100.0
	_f.s.damage_pending = 0.0
	_f.aim_dir = (b[1] as Vector3)
	_f.input_override = {"aim": (b[0] as Vector3) - (a[0] as Vector3) + tan * 60.0, "throttle_set": 0.8}


func _rail(delta: float) -> void:
	_d += _v * delta
	_place(_d, _v)
	if _f.health < 99.0:
		_f.repair_all()


func _start_run() -> void:
	seed(seed_v + _run_i)
	_v = speeds[_run_i] / KMH_PER_MPS
	_d = 0.0
	_place(0.0, _v)
	_f._xf_prev = _f.xf_now()
	_f._xf_cur = _f.xf_now()
	if _f.cam != null:
		_f.cam.snap()
	for d: Variant in _f.demons:
		if is_instance_valid(d):
			(d as Node).queue_free()
	_f.demons.clear()
	_f.airborne_t = 0.0
	_f.waves = 0
	_fr = {}
	for k: String in ["ms", "step", "proc", "hud", "phys", "nodes", "tog", "rays", "terr", "ticks", "dem", "leg", "d"]:
		_fr[k] = []   # (Arrays: a packed array read out of a Dictionary is a copy)
	if _hooked == 0:
		_hook_all(_map)
	_zero()
	_stage = "fly"
	_prev_us = 0


func _zero() -> void:
	_nodes_added = 0
	_toggles = 0
	_step_us = 0
	_proc_us = 0
	_hud_us = 0
	_ticks = 0
	JetPerf.reset_counts()


func _record(ms: float) -> void:
	if ms <= 0.0:
		_zero()
		return
	(_fr["ms"] as Array).append(ms)
	(_fr["step"] as Array).append(_step_us)
	(_fr["proc"] as Array).append(_proc_us)
	(_fr["hud"] as Array).append(_hud_us)
	(_fr["phys"] as Array).append(Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0)
	(_fr["nodes"] as Array).append(_nodes_added)
	(_fr["tog"] as Array).append(_toggles)
	(_fr["rays"] as Array).append(JetPerf.rays)
	(_fr["terr"] as Array).append(JetPerf.terrain)
	(_fr["ticks"] as Array).append(_ticks)
	var alive: int = 0
	for dv: Variant in _f.demons:
		if is_instance_valid(dv):
			alive += 1
	(_fr["dem"] as Array).append(alive)
	(_fr["leg"] as Array).append(str(_at(_d)[2]))
	(_fr["d"] as Array).append(_d)
	_zero()


func _end_run() -> void:
	var kmh: float = speeds[_run_i]
	_report(kmh)
	_run_i += 1
	if _run_i >= speeds.size():
		_finish()
		return
	_stage = "settle"
	_wait = SETTLE_FRAMES - 10


# ================================================================== the report

static func _pct(a: PackedFloat32Array, q: float) -> float:
	if a.is_empty():
		return 0.0
	var s: PackedFloat32Array = a.duplicate()
	s.sort()
	return s[mini(s.size() - 1, int(float(s.size()) * q))]


static func _mean_i(a: PackedInt32Array) -> float:
	if a.is_empty():
		return 0.0
	var t: float = 0.0
	for v: int in a:
		t += float(v)
	return t / float(a.size())


static func _mean_f(a: PackedFloat32Array) -> float:
	if a.is_empty():
		return 0.0
	var t: float = 0.0
	for v: float in a:
		t += v
	return t / float(a.size())


static func _sum_i(a: PackedInt32Array) -> int:
	var t: int = 0
	for v: int in a:
		t += v
	return t


func _report(kmh: float) -> void:
	var ms: PackedFloat32Array = PackedFloat32Array(_fr["ms"])
	var n: int = ms.size()
	var ticks: int = maxi(1, _sum_i(PackedInt32Array(_fr["ticks"])))
	var jet_ms: PackedFloat32Array = PackedFloat32Array()
	for i: int in n:
		jet_ms.append(float((_fr["step"] as Array)[i] + (_fr["proc"] as Array)[i] + (_fr["hud"] as Array)[i]) / 1000.0)
	var row: Dictionary = {
		"kmh": kmh, "mps": kmh / KMH_PER_MPS, "frames": n, "secs": float(n) / 60.0,
		"p50": _pct(ms, 0.5), "p95": _pct(ms, 0.95), "p99": _pct(ms, 0.99), "max": _pct(ms, 1.0), "avg": _mean_f(ms),
		"over_16_7": 0, "jet_avg": _mean_f(jet_ms), "jet_p95": _pct(jet_ms, 0.95), "jet_max": _pct(jet_ms, 1.0),
		"step_us": float(_sum_i(PackedInt32Array(_fr["step"]))) / float(ticks), "proc_us": _mean_i(PackedInt32Array(_fr["proc"])), "hud_us": _mean_i(PackedInt32Array(_fr["hud"])),
		"phys_ms": _mean_f(PackedFloat32Array(_fr["phys"])), "phys_p95": _pct(PackedFloat32Array(_fr["phys"]), 0.95),
		"nodes_per_s": float(_sum_i(PackedInt32Array(_fr["nodes"]))) / maxf(0.01, float(n) / 60.0), "toggles_per_s": float(_sum_i(PackedInt32Array(_fr["tog"]))) / maxf(0.01, float(n) / 60.0),
		"rays_per_tick": float(_sum_i(PackedInt32Array(_fr["rays"]))) / float(ticks), "terrain_per_tick": float(_sum_i(PackedInt32Array(_fr["terr"]))) / float(ticks),
	}
	for v: float in ms:
		if v > 16.7:
			row["over_16_7"] = int(row["over_16_7"]) + 1
	_out.append(row)
	print("[perf_flight] run %.0f km/h (%.1f m/s): %d frames; frame ms p50 %.2f p95 %.2f p99 %.2f max %.2f avg %.2f (over 16.7: %d); jet script ms avg %.3f p95 %.3f max %.3f (step %.0f us/tick, process %.0f us, hud %.0f us); physics ms avg %.2f p95 %.2f; node builds %.1f/s; visibility toggles %.1f/s; rays %.1f/tick; terrain samples %.1f/tick" % [
		kmh, row["mps"], n, row["p50"], row["p95"], row["p99"], row["max"], row["avg"], row["over_16_7"], row["jet_avg"], row["jet_p95"], row["jet_max"],
		row["step_us"], row["proc_us"], row["hud_us"], row["phys_ms"], row["phys_p95"], row["nodes_per_s"], row["toggles_per_s"],
		row["rays_per_tick"], row["terrain_per_tick"]])
	# per leg
	var legs: Dictionary = {}
	for i: int in n:
		var lg: String = (_fr["leg"] as Array)[i]
		if not legs.has(lg):
			legs[lg] = []
		(legs[lg] as Array).append(ms[i])
	for lg: String in legs.keys():
		var a: PackedFloat32Array = PackedFloat32Array(legs[lg])
		print("[perf_flight]   leg %-8s %4d frames  p50 %.2f p95 %.2f max %.2f" % [lg, a.size(), _pct(a, 0.5), _pct(a, 0.95), _pct(a, 1.0)])
	# the ten worst frames
	var idx: Array = range(n)
	idx.sort_custom(func(a: int, b: int) -> bool: return ms[a] > ms[b])
	for k: int in mini(10, n):
		var i: int = idx[k]
		print("[perf_flight]   worst #%d: frame %d (%.1f s, %s, %.0f m) %.2f ms: step %d us, process %d us, hud %d us, physics %.2f ms, ticks %d, nodes +%d, toggles %d, rays %d, terrain %d, demons %d" % [
			k + 1, i, float(i) / 60.0, (_fr["leg"] as Array)[i], (_fr["d"] as Array)[i], ms[i],
			(_fr["step"] as Array)[i], (_fr["proc"] as Array)[i], (_fr["hud"] as Array)[i],
			(_fr["phys"] as Array)[i], (_fr["ticks"] as Array)[i], (_fr["nodes"] as Array)[i],
			(_fr["tog"] as Array)[i], (_fr["rays"] as Array)[i], (_fr["terr"] as Array)[i],
			(_fr["dem"] as Array)[i]])


## What the flight's per-tick pieces cost one call each (microseconds, mean of `n` calls), the jet held at a state.
func _micro() -> void:
	for st: Array in [[150.0, 125.0], [450.0, 125.0], [150.0, 42.0]]:
		var at: Vector3 = Vector3(12.0, 0.0, 200.0)
		at.y = _ground(at.x, at.z) + float(st[0])
		_f.s.pos = at
		_f.s.basis = Basis.looking_at(Vector3(0.0, 0.0, -1.0), Vector3.UP)
		_f.s.vel = Vector3(0.0, 0.0, -float(st[1]))
		_f.s.speed = float(st[1])
		var parts: Dictionary = {
			"ground_y (ray + terrain)": func() -> void: _f._ground_y(_f.s.pos, -1000.0),
			"terrain sample": func() -> void: LandscapeTerrain.ground_height(_f.s.pos.x + 37.0, _f.s.pos.z - 12.0),
			"bomb_point": func() -> void: _f.bomb_point(),
			"bombsight predict": func() -> void: JetBombsight.predict_for(_f, GLData.table("jet_weapons").get("bombsight", {}), GLData.table("jet").get("bombs", {})),
			"bombsight predict (old sweep)": func() -> void:
				var was: bool = JetPerf.disabled
				JetPerf.disabled = true
				JetBombsight.predict_for(_f, GLData.table("jet_weapons").get("bombsight", {}), GLData.table("jet").get("bombs", {}))
				JetPerf.disabled = was,
			"hud_readout": func() -> void: _f.hud_readout(),
			"ground_ahead_clearance": func() -> void: _f.ground_ahead_clearance(2.5),
			"pose + instruments": func() -> void:
				_f.pose()
				_f.instruments(),
			"cloud_at": func() -> void: JetCamera.cloud_at(get_tree(), _f.s.pos),
			"JetTargets.all": func() -> void: JetTargets.all(get_tree()),
		}
		var inp0: Dictionary = {"pitch": 0.0, "roll": 0.0, "yaw": 0.0, "throttle": 0.0, "agl": float(st[0])}
		for m: Variant in _f.mods:
			var sc: Script = (m as Object).get_script() as Script
			var nm: String = sc.get_global_name() if sc != null else "?"
			if (m as Object).has_method(&"jet_step"):
				parts["mod %s.jet_step" % nm] = func() -> void: (m as Object).call(&"jet_step", _f, inp0.duplicate(), 1.0 / 60.0)
			if (m as Object).has_method(&"jet_input"):
				parts["mod %s.jet_input" % nm] = func() -> void: (m as Object).call(&"jet_input", _f, inp0.duplicate(), 1.0 / 60.0)
		parts["_instruct"] = func() -> void: _f._instruct(inp0.duplicate())
		parts["_warnings"] = func() -> void: _f._warnings()
		parts["_read_input"] = func() -> void: _f._read_input(1.0 / 60.0)
		parts["of which JetAssist.aim_pull"] = func() -> void: JetAssist.aim_pull(_f, 1.0 / 60.0)
		parts["of which _instruct's ground ahead (3 x _ground_y)"] = func() -> void:
			for k: int in 3:
				var ahead: Vector3 = _f.s.pos + Vector3(_f.s.vel.x, 0.0, _f.s.vel.z) * float(k + 1)
				_f._ground_y(Vector3(ahead.x, _f.s.pos.y, ahead.z), _f.s.pos.y - 2000.0)
		var w_mod: Object = JetMods.find(_f, &"JetWeapons")
		if w_mod != null:
			var lk: Variant = w_mod.get(&"lock")
			if lk != null and (lk as Object).has_method(&"step"):
				parts["of which JetWeapons' sight step (10 Hz + carry)"] = func() -> void: (w_mod.get(&"sight") as JetBombsight).step(1.0 / 60.0)
		parts["flight _process"] = func() -> void: _f.call(&"_process", 1.0 / 144.0)
		var model: Node3D = _f.get(&"_model") as Node3D
		if model != null and model.has_method(&"set_pose"):
			parts["model set_pose + set_instruments"] = func() -> void:
				model.call(&"set_pose", _f.pose())
				model.call(&"set_instruments", _f.instruments())
		var bp: JetBotPilot = JetBotPilot.new(_f, 1)
		parts["bot mode's JetBotPilot.tick (T-377)"] = func() -> void: bp.tick(1.0 / 60.0)
		if _f.cam != null:
			parts["cam.follow"] = func() -> void: _f.cam.follow(_f.xf_drawn(), _f.s.speed, 1.0 / 144.0)
		parts["JetHud _process"] = func() -> void: _f.hud.call(&"_process", 1.0 / 144.0)
		var line: String = ""
		for k: String in parts.keys():
			var cb: Callable = parts[k]
			var n: int = 200
			var t0: int = Time.get_ticks_usec()
			for i: int in n:
				cb.call()
			line += "%s %.1f; " % [k, float(Time.get_ticks_usec() - t0) / float(n)]
		var bc: Dictionary = GLData.table("jet_weapons").get("bombsight", {})
		var bo: Dictionary = GLData.table("jet").get("bombs", {})
		JetPerf.reset_counts()
		var r_new: Array = JetBombsight.predict_for(_f, bc, bo)
		var c_new: Vector2i = Vector2i(JetPerf.rays, JetPerf.terrain)
		var was: bool = JetPerf.disabled
		JetPerf.disabled = true
		JetPerf.reset_counts()
		var r_old: Array = JetBombsight.predict_for(_f, bc, bo)
		JetPerf.disabled = was
		print("[perf_flight] micro at %.0f m over the ground, %.0f m/s (us a call): %s predict: %d rays + %d terrain samples (old sweep %d + %d); point %s vs old %s (%.3f m apart)" % [
			float(st[0]), float(st[1]), line, c_new.x, c_new.y, JetPerf.rays, JetPerf.terrain, str(r_new[0]), str(r_old[0]),
			(r_new[0] as Vector3).distance_to(r_old[0]) if (r_new[0] as Vector3).is_finite() and (r_old[0] as Vector3).is_finite() else -1.0])


func _finish() -> void:
	_micro()
	print("[perf_flight] TABLE | km/h | frames | p50 | p95 | p99 | max | over 16.7 | jet script avg ms | step us/tick | rays/tick | terrain/tick | builds/s | toggles/s | physics ms |")
	for r: Dictionary in _out:
		print("[perf_flight] TABLE | %.0f | %d | %.2f | %.2f | %.2f | %.2f | %d | %.3f | %.0f | %.1f | %.1f | %.1f | %.1f | %.2f |" % [r["kmh"], r["frames"], r["p50"], r["p95"],
			r["p99"], r["max"], r["over_16_7"], r["jet_avg"], r["step_us"], r["rays_per_tick"], r["terrain_per_tick"], r["nodes_per_s"], r["toggles_per_s"], r["phys_ms"]])
	print("RESULT PASS perf_flight: %d runs measured (jetperf %s, demons %s, seed %d)" % [_out.size(), str(jetperf), str(demons), seed_v])
	get_tree().quit(0)


func _fail(why: String) -> void:
	print("RESULT FAIL perf_flight: " + why)
	get_tree().quit(1)


# ================================================================== walking play (no jet)

var _walk_ms: PackedFloat32Array = PackedFloat32Array()
var _walk_t: int = 0


func _walk_frame(ms: float) -> void:
	_walk_t += 1
	if _walk_t == 2:
		RoundManager.stop()
		(_map.get_node("ZombieDirector") as ZombieDirector).debug_spawn(24)
	if _walk_t > 300 and ms > 0.0:
		_walk_ms.append(ms)
	if _walk_t >= 300 + 1200:
		print("[perf_flight] walk: %d frames, avg %.2f, p50 %.2f, p95 %.2f, p99 %.2f, max %.2f ms; zombies %d" % [_walk_ms.size(), _mean_f(_walk_ms),
			_pct(_walk_ms, 0.5), _pct(_walk_ms, 0.95), _pct(_walk_ms, 0.99), _pct(_walk_ms, 1.0), _map.director.active_zombies().size()])
		print("RESULT PASS perf_flight walk")
		get_tree().quit(0)


# ================================================================== render statistics (WSL + Xvfb)

## [name, x, z, metres over the ground, pitch of the view in degrees]; "strip" is on the ground (the walking camera).
const VIEWS: Array = [
	["ground_strip", -260.0, 40.0, 0.0, 0.0],
	["air150_along", 12.0, 260.0, 150.0, -8.0], ["air150_down", 12.0, 140.0, 150.0, -55.0],
	["air500_along", 12.0, 300.0, 500.0, -12.0], ["air500_down", 12.0, 200.0, 500.0, -60.0],
]
var _view_i: int = -1
var _view_wait: int = 0
var _view_pose: Array = []
var _view_ab: int = 0


func _views_frame() -> void:
	if far_views:
		_far_frame()
		return
	if _view_i < 0:
		_view_i = 0
		_view_wait = 0
		_setup_view()
		return
	_view_wait += 1
	if _f != null and is_instance_valid(_f) and _view_pose.size() == 2:
		_f.s.pos = _view_pose[0]
		_f.s.basis = Basis.looking_at(Vector3(0.0, 0.0, -1.0), Vector3.UP)
		_f.s.vel = Vector3(0.0, 0.0, -80.0)
		_f.s.speed = 80.0
		_f.input_override = {"aim": _view_pose[1]}
		_f.step(1.0 / 60.0)
		_f.call(&"_process", 1.0 / 60.0)
	if _view_wait < 40:
		return
	if _view_ab == 0 and float((VIEWS[_view_i] as Array)[3]) > 0.0:
		_view_line("")
		_set_small(false)
		_view_ab = 1
		_view_wait = 0
		return
	if _view_ab == 1:
		_view_line(" (no small-thing cut: as before T-373)")
		_set_lifted(false)
		_view_ab = 2
		_view_wait = 0
		return
	if _view_ab == 2:
		_view_line(" (cut-offs as on the ground)")
		_set_lifted(true)
		_set_small(true)
		_view_ab = 0
	else:
		_view_line("")
	_view_i += 1
	if _view_i >= VIEWS.size():
		print("RESULT PASS perf_flight views (jetperf %s)" % str(jetperf))
		get_tree().quit(0)
		return
	_view_wait = 0
	_setup_view()


## T-373 round 3: [name, metres from bounds.center due south (+z), metres over the ground, heading (+1 out, -1 home),
## pitch in degrees]. The flak's hard_m is 1,600 m on Assisted and Direct (the forced turn begins there).
const FAR_VIEWS: Array = [
	["far1600_300_home", 1600.0, 300.0, -1.0, -6.0], ["far1600_300_out", 1600.0, 300.0, 1.0, -4.0],
	["far1600_900_home", 1600.0, 900.0, -1.0, -14.0], ["far1600_900_out", 1600.0, 900.0, 1.0, -8.0],
	["far2200_300_home", 2200.0, 300.0, -1.0, -6.0], ["far2200_300_out", 2200.0, 300.0, 1.0, -4.0],
	["far2200_900_home", 2200.0, 900.0, -1.0, -14.0], ["far2200_900_out", 2200.0, 900.0, 1.0, -8.0],
]
var _far_ab: int = 0
var _far_m0: float = 0.0   # the far plane FlightView gave the camera


## Each FAR_VIEWS pose held 40 frames, then a frame saved and the counts printed with the flight's far plane as it is,
## then with the far plane at far_test_m (--far=M), then put back.
func _far_frame() -> void:
	if _view_i < 0:
		_view_i = 0
		_view_wait = 0
		_far_ab = 0
		_far_setup()
		return
	_view_wait += 1
	if _f != null and is_instance_valid(_f) and _view_pose.size() == 3:
		_f.s.pos = _view_pose[0]
		_f.s.basis = Basis.looking_at(_view_pose[2], Vector3.UP)
		_f.s.vel = _view_pose[2] * 80.0
		_f.s.speed = 80.0
		_f.input_override = {"aim": _view_pose[1]}
		_f.step(1.0 / 60.0)
		_f.call(&"_process", 1.0 / 60.0)
	var cam: Camera3D = get_viewport().get_camera_3d()
	if cam != null and _view_pose.size() == 3:
		# the chase camera's place, held on the asked heading (past the Easy turn the camera follows the turn home)
		var hd: Vector3 = _view_pose[2]
		var held: Transform3D = Transform3D(Basis.looking_at(_view_pose[1], Vector3.UP), (_view_pose[0] as Vector3) - hd * 26.0 + Vector3.UP * 7.0)
		cam.global_transform = held
		cam.set_deferred(&"global_transform", held)   # (after the camera's own _process this frame, before the draw)
	if _view_wait < 40:
		return
	if _far_m0 <= 0.0:
		_far_m0 = cam.far
	var v: Array = FAR_VIEWS[_view_i]
	var tag: String = "%s_far%.0f" % [str(v[0]), cam.far]
	var vp: RID = get_viewport().get_viewport_rid()
	var vis: int = RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE
	print("[far] %s: draw calls %d, objects %d, primitives %.1fk; camera %s far %.0f" % [tag,
		RenderingServer.viewport_get_render_info(vp, vis, RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME),
		RenderingServer.viewport_get_render_info(vp, vis, RenderingServer.VIEWPORT_RENDER_INFO_OBJECTS_IN_FRAME),
		float(RenderingServer.viewport_get_render_info(vp, vis, RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME)) / 1000.0,
		str(cam.global_position.snapped(Vector3.ONE)), cam.far])
	var dir: String = ProjectSettings.globalize_path("res://.smoke_logs/t373/far")
	DirAccess.make_dir_recursive_absolute(dir)
	var img: Image = get_viewport().get_texture().get_image()
	if img != null:
		img.save_png(dir.path_join(tag + ".png"))
	if _far_ab == 0:
		_far_ab = 1
		cam.far = far_test_m
		_view_wait = 30
		return
	_far_ab = 0
	cam.far = _far_m0
	_view_i += 1
	if _view_i >= FAR_VIEWS.size():
		print("RESULT PASS perf_flight far views")
		get_tree().quit(0)
		return
	_view_wait = 0
	_far_setup()


func _far_setup() -> void:
	if _f == null:
		_board_frozen()
	if _f == null:
		return
	var v: Array = FAR_VIEWS[_view_i]
	var c: Array = (GLData.table("jet").get("bounds", {}) as Dictionary).get("center", [12.0, 20.0])
	var at: Vector3 = Vector3(float(c[0]), 0.0, float(c[1]) + float(v[1]))
	at.y = _ground(at.x, at.z) + float(v[2])
	var head: Vector3 = Vector3(0.0, 0.0, float(v[3]))
	var dir: Vector3 = head.rotated(head.cross(Vector3.UP).normalized(), deg_to_rad(float(v[4])))
	_view_pose = [at, dir, head]
	_f.s.pos = at
	_f.s.basis = Basis.looking_at(head, Vector3.UP)
	_f.s.vel = head * 80.0
	_f.s.speed = 80.0
	_f.aim_dir = dir
	_f._xf_prev = _f.xf_now()
	_f._xf_cur = _f.xf_now()
	if _f.cam != null:
		_f.cam.snap()


## The A/B: the small things' flight cut-offs (FlightView.small_cuts) taken off (false) or put on again (true).
func _set_small(on: bool) -> void:
	var fv: FlightView = FlightView.of(get_tree())
	if fv == null:
		return
	var n: int = 0
	for e: Array in fv.small_cuts():
		if is_instance_valid(e[0]):
			(e[0] as GeometryInstance3D).visibility_range_end = float(e[2] if on else e[1])
			n += 1
	print("[view]   %d small-thing cuts %s" % [n, "on again" if on else "off"])


## The A/B: FlightView's lifted visibility ranges put back to the ground's (false) or lifted again (true).
func _set_lifted(lifted: bool) -> void:
	var fv: FlightView = FlightView.of(get_tree())
	if fv == null:
		return
	var n: int = 0
	for e: Array in fv.saved():
		if e[1] == &"visibility_range_end" and is_instance_valid(e[0]):
			(e[0] as Object).set(e[1], e[3] if lifted else e[2])
			n += 1
	print("[view]   %d cut-offs %s" % [n, "lifted again" if lifted else "put back"])


func _view_line(tag: String) -> void:
	var vp: RID = get_viewport().get_viewport_rid()
	var vis: int = RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE
	var sha: int = RenderingServer.VIEWPORT_RENDER_INFO_TYPE_SHADOW
	print("[view] %s%s: draw calls %d, objects %d, primitives %.1fk; shadow pass: draw calls %d, objects %d, primitives %.1fk; camera %s far %.0f" % [
		str((VIEWS[_view_i] as Array)[0]), tag,
		RenderingServer.viewport_get_render_info(vp, vis, RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME),
		RenderingServer.viewport_get_render_info(vp, vis, RenderingServer.VIEWPORT_RENDER_INFO_OBJECTS_IN_FRAME),
		float(RenderingServer.viewport_get_render_info(vp, vis, RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME)) / 1000.0,
		RenderingServer.viewport_get_render_info(vp, sha, RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME),
		RenderingServer.viewport_get_render_info(vp, sha, RenderingServer.VIEWPORT_RENDER_INFO_OBJECTS_IN_FRAME),
		float(RenderingServer.viewport_get_render_info(vp, sha, RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME)) / 1000.0,
		str(get_viewport().get_camera_3d().global_position.snapped(Vector3.ONE)), get_viewport().get_camera_3d().far])
	if tag == "":
		_census(str((VIEWS[_view_i] as Array)[0]))


## What the camera is given to draw (works headless): every visible GeometryInstance3D whose box is in the frustum and
## inside its visibility range, by size (the box's longest side) and by the scene it belongs to; and how many of them a
## flight-time cut-off (small things past a distance) would drop.
func _census(tag: String) -> void:
	var cam: Camera3D = get_viewport().get_camera_3d()
	if cam == null:
		return
	var planes: Array[Plane] = cam.get_frustum()
	var eye: Vector3 = cam.global_position
	var sizes: PackedInt32Array = PackedInt32Array([0, 0, 0, 0, 0])
	var edges: PackedFloat32Array = PackedFloat32Array([1.0, 3.0, 8.0, 20.0])
	var owners: Dictionary = {}
	var shadow: int = 0
	var total: int = 0
	var mm: int = 0
	var cut: Dictionary = {}   # "size<S past D" -> count
	var rules: Array = [[2.0, 150.0], [3.0, 200.0], [3.0, 300.0], [5.0, 300.0], [8.0, 400.0]]
	var small_kinds: Dictionary = {}
	var small_ranged: int = 0
	for n: Node in get_tree().root.find_children("*", "GeometryInstance3D", true, false):
		var g: GeometryInstance3D = n as GeometryInstance3D
		if not g.is_visible_in_tree():
			continue
		var bb: AABB = g.global_transform * g.get_aabb()
		var c: Vector3 = bb.get_center()
		var inside: bool = true
		for pl: Plane in planes:
			var far_corner: Vector3 = Vector3(bb.position.x if pl.normal.x > 0.0 else bb.end.x, bb.position.y if pl.normal.y > 0.0 else bb.end.y, bb.position.z if pl.normal.z > 0.0 else bb.end.z)
			if pl.is_point_over(far_corner):
				inside = false
				break
		if not inside:
			continue
		var d: float = eye.distance_to(c)
		if g.visibility_range_end > 0.0 and d > g.visibility_range_end + g.visibility_range_end_margin:
			continue
		if d < g.visibility_range_begin or (g.layers & cam.cull_mask) == 0:
			continue
		total += 1
		if n is MultiMeshInstance3D:
			mm += 1
		if g.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
			shadow += 1
		var big: float = bb.get_longest_axis_size()
		var b: int = 4
		for i: int in edges.size():
			if big < edges[i]:
				b = i
				break
		sizes[b] += 1
		for r: Array in rules:
			if big < float(r[0]) and d > float(r[1]):
				var k: String = "<%.0fm past %.0fm" % [float(r[0]), float(r[1])]
				cut[k] = int(cut.get(k, 0)) + 1
		var o: Node = g
		while o != null and o.scene_file_path == "" and o.get_parent() != null and o.get_parent() != get_tree().root:
			o = o.get_parent()
		var key: String = o.scene_file_path.get_file() if o != null and o.scene_file_path != "" else str(g.get_parent().name)
		owners[key] = int(owners.get(key, 0)) + 1
		if big < 3.0:
			var top_name: String = ""
			var q: Node = g
			while q != null and q.get_parent() != null and q.get_parent() != _map_node():
				q = q.get_parent()
			top_name = str(q.name) if q != null else "?"
			var mesh_name: String = ""
			if g is MeshInstance3D and (g as MeshInstance3D).mesh != null:
				mesh_name = (g as MeshInstance3D).mesh.resource_path.get_file()
				if mesh_name == "":
					mesh_name = (g as MeshInstance3D).mesh.get_class()
			var kk: String = "%s/%s%s" % [top_name, String(g.name).rstrip("0123456789_ "), (" [" + mesh_name + "]") if mesh_name != "" else ""]
			small_kinds[kk] = int(small_kinds.get(kk, 0)) + 1
			if g.visibility_range_end > 0.0:
				small_ranged += 1
	var top: Array = owners.keys()
	top.sort_custom(func(a: Variant, b2: Variant) -> bool: return int(owners[a]) > int(owners[b2]))
	var parts: PackedStringArray = PackedStringArray()
	for i: int in mini(12, top.size()):
		parts.append("%s %d" % [str(top[i]), int(owners[top[i]])])
	var cuts: PackedStringArray = PackedStringArray()
	for r: Array in rules:
		var k: String = "<%.0fm past %.0fm" % [float(r[0]), float(r[1])]
		cuts.append("%s: %d" % [k, int(cut.get(k, 0))])
	print("[census] %s: %d instances in view (%d cast shadows, %d multimeshes); longest side <1 m %d, 1-3 m %d, 3-8 m %d, 8-20 m %d, over 20 m %d" % [tag, total, shadow, mm, sizes[0], sizes[1], sizes[2], sizes[3], sizes[4]])
	print("[census] %s owners: %s" % [tag, ", ".join(parts)])
	print("[census] %s a flight-time cut-off would drop: %s" % [tag, ", ".join(cuts)])
	var sk: Array = small_kinds.keys()
	sk.sort_custom(func(a: Variant, b2: Variant) -> bool: return int(small_kinds[a]) > int(small_kinds[b2]))
	var kp: PackedStringArray = PackedStringArray()
	for i: int in mini(25, sk.size()):
		kp.append("%s %d" % [str(sk[i]), int(small_kinds[sk[i]])])
	print("[census] %s under 3 m (%d with a cut-off of their own): %s" % [tag, small_ranged, ", ".join(kp)])


func _map_node() -> Node:
	var fv: FlightView = FlightView.of(get_tree())
	return fv.map if fv != null else get_tree().current_scene


func _setup_view() -> void:
	var v: Array = VIEWS[_view_i]
	if float(v[3]) <= 0.0:
		# the walking camera: the player standing at the strip's edge looking along it
		_view_pose = []
		_p.global_position = Vector3(float(v[1]), _ground(float(v[1]), float(v[2])) + 0.2, float(v[2]))
		_p.rotation.y = PI * 0.5
		return
	if _f == null:
		_board_frozen()
	if _f == null:
		return
	var at: Vector3 = Vector3(float(v[1]), 0.0, float(v[2]))
	at.y = _ground(at.x, at.z) + float(v[3])
	var dir: Vector3 = Vector3(0.0, 0.0, -1.0).rotated(Vector3.RIGHT, deg_to_rad(float(v[4])))
	_view_pose = [at, dir]
	_f.s.pos = at
	_f.s.basis = Basis.looking_at(Vector3(0.0, 0.0, -1.0), Vector3.UP)
	_f.s.vel = Vector3(0.0, 0.0, -80.0)
	_f.s.speed = 80.0
	_f.aim_dir = dir
	_f._xf_prev = _f.xf_now()
	_f._xf_cur = _f.xf_now()
	if _f.cam != null:
		_f.cam.snap()


func _board_frozen() -> void:
	var hub: JetHub = JetHub.find(get_tree())
	var af: Ho229Airframe = _map.get_node_or_null("Gameplay/Ho229") as Ho229Airframe
	if hub == null or af == null:
		return
	RoundManager.stop()
	for pid: StringName in Ho229Airframe.PARTS:
		af.install(pid, true)
	hub.set_turnaround(af, 0.0)
	_p.global_position = af.global_position + af.global_basis.x * -6.0 + Vector3.UP * 0.2
	af.interact(_p)
	_f = _p.carry as JetFlight
	if _f == null:
		return
	_f.manual = true
	_f.set_process(false)
	_f.demons_enabled = false
	_f.phase = JetFlight.Phase.AIR
	_f.s.on_ground = false
	_f.s.gear_down = false
	_f.s.gear_pos = 0.0
