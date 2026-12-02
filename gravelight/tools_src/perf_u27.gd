extends Node
## UPDATE 27 (T-370, section 10): what the new things cost a frame, headless. Run it with the engine flag
## `--fixed-fps 60` before the `--` (as tools/bot_perf.sh does): every frame is then one physics tick plus one process
## step with no sleep, so a frame's wall time is the CPU work of one 60 FPS frame without the renderer (the budget is
## 16.7 ms; the min-spec target the project uses is 20 ms, i.e. 50 FPS).
##   godot --headless --audio-driver Dummy --fixed-fps 60 --path . res://gravelight/tools_src/perf_u27.tscn -- \
##       --mode=takedown|missiles [--preset=low|web|high] [--secs=30]
## takedown: Map 0 at round 15, 24 zombies up (they walk in on the player), the player alone (god mode). First a
##   baseline window; then a window in which a line of five zombies is stood in front of the player, the first
##   staggered, and the player chains takedowns (Takedowns.try_start the moment each move ends inside the chain window)
##   with every effect on (gore, sound calls, the meter, the camera setting at its default).
## missiles: Map 0, the Ho 229 in the air at 300 m, a baseline window; then four Irrlicht (guided at four Nachtmahre)
##   and a Hagel salvo launched together again and again for the window, their trails on.
## Prints one `[perf]` line per window: frames, average, p50, p95, p99, worst (ms), frames over 16.7 and 20 ms.
## `--preset=` writes GLSettings graphics_preset (low = the min-spec profile, web = the browser's): the simulation does
## not read the render settings, so a headless run is the same for every preset; the flag is kept so the table says
## which profile the run was labelled with and the rendered run (a window) can use it.

const MAP: String = "res://gravelight/maps/map00_crossroads/map00.tscn"
const FRAME_BUDGET_MS: float = 16.7
const FRAME_MIN_SPEC_MS: float = 20.0
const WARM_S: float = 4.0

var mode: String = "takedown"
var secs: float = 30.0
var preset: String = "low"
var _map: MapRoot
var _p: Player
var _f: JetFlight
var _frames_base: PackedFloat32Array = []
var _frames_test: PackedFloat32Array = []
var _prev_us: int = 0
var _window: String = "warm"        # warm / base / test / done
var _t: float = 0.0
var _phase_t: float = 0.0
var _extra: Dictionary = {"chains": 0, "links": 0, "launched": 0}
var _line: Array[Zombie] = []
var _demons: Array = []
var _cycle_t: float = 0.0


func _ready() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--mode="):
			mode = a.get_slice("=", 1)
		elif a.begins_with("--secs="):
			secs = float(a.get_slice("=", 1))
		elif a.begins_with("--preset="):
			preset = a.get_slice("=", 1)
	ProfileSave.path = "user://_qa_perf_u27_profile.json"
	ProfileSave.profile = ProfileSave.new_profile()
	GLSettings.values["graphics_preset"] = preset
	GLSettings.values["takedowns"] = "on"
	GLSettings.values["bots"] = 0
	GameState.god_mode = true
	GameState.bot_count = 0
	Campaign.reset()
	_map = (load(MAP) as PackedScene).instantiate() as MapRoot
	get_tree().root.add_child.call_deferred(_map)
	GLBus.takedown_chain.connect(func(_pid: int, n: int) -> void: _extra["links"] = int(_extra["links"]) + 1)
	GLBus.takedown_chain_ended.connect(func(_pid: int, _n: int) -> void: _extra["chains"] = int(_extra["chains"]) + 1)


func _process(delta: float) -> void:
	var now: int = Time.get_ticks_usec()
	var ms: float = float(now - _prev_us) / 1000.0 if _prev_us > 0 else 0.0
	_prev_us = now
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if _map == null or not _map.is_inside_tree() or _map.player == null or _window == "done":
		return
	_p = _map.player
	_t += delta
	_phase_t += delta
	match _window:
		"warm":
			if _phase_t > 3.0 and _phase_t < 3.1:
				RoundManager.debug_set_round(15)
				RoundManager.stop()
				(_map.get_node("ZombieDirector") as ZombieDirector).debug_spawn(24)
				if mode == "missiles":
					_board_jet()
			if _phase_t > WARM_S + 3.0:
				_window = "base"
				_phase_t = 0.0
		"base":
			_frames_base.append(ms)
			if mode == "missiles":
				_keep_jet_up()
			if _phase_t > secs:
				_window = "test"
				_phase_t = 0.0
				_cycle_t = 0.0
		"test":
			_frames_test.append(ms)
			if mode == "takedown":
				_drive_chain(delta)
			else:
				_keep_jet_up()
				_drive_missiles(delta)
			if _phase_t > secs:
				_window = "done"
				_report()
				get_tree().quit()


# ---------------------------------------------------------------- takedowns

func _raise_line() -> void:
	_line.clear()
	var d: ZombieDirector = _map.director
	var fwd: Vector3 = -_p.global_basis.z
	fwd.y = 0.0
	fwd = fwd.normalized()
	var z_all: Array[Zombie] = d.active_zombies()
	var i: int = 0
	for z: Zombie in z_all:
		if i >= 5:
			break
		if z.state == Zombie.State.EMERGE or z.state == Zombie.State.INACTIVE:
			continue
		var at: Vector3 = _p.global_position + fwd * (1.1 + 0.8 * float(i)) + _p.global_basis.x * (0.5 * float(i % 2))
		z.global_position = at + Vector3.UP * 0.05
		z.velocity = Vector3.ZERO
		z.hold_still = true
		z.look_at(Vector3(_p.global_position.x, z.global_position.y, _p.global_position.z), Vector3.UP)
		_line.append(z)
		i += 1
	if not _line.is_empty():
		_line[0].force_stagger()


func _drive_chain(delta: float) -> void:
	var st: Takedowns.State = Takedowns.state(_p)
	_cycle_t -= delta
	if st.active:
		return
	if st.window_left > 0.0:
		if Takedowns.try_start(_p):
			_extra["chain_tries_ok"] = int(_extra.get("chain_tries_ok", 0)) + 1
			return
		_extra["chain_tries_failed"] = int(_extra.get("chain_tries_failed", 0)) + 1
		if int(_extra["chain_tries_failed"]) == 1:
			print("[perf]   first failed chain press: window %.2f chain %d target %s legal zombies in line %d" % [st.window_left, st.chain, str(Takedowns.target_for(_p)), _line.size()])
	if _cycle_t > 0.0 or st.cooldown_left > 0.0:
		return
	# a fresh line (and the crowd refilled) for the next chain
	if _map.director.active_zombies().size() < 12:
		(_map.get_node("ZombieDirector") as ZombieDirector).debug_spawn(24 - _map.director.active_zombies().size())
	_raise_line()
	_cycle_t = 1.5
	if not _line.is_empty():
		Takedowns.try_start(_p)


# ---------------------------------------------------------------- missiles

func _board_jet() -> void:
	var hub: JetHub = JetHub.find(get_tree())
	var af: Ho229Airframe = _map.get_node_or_null("Gameplay/Ho229") as Ho229Airframe
	if hub == null or af == null:
		print("[perf] no jet on this map")
		return
	for pid: StringName in Ho229Airframe.PARTS:
		af.install(pid, true)
	hub.set_turnaround(af, 0.0)
	_p.global_position = af.global_position + af.global_basis.x * -6.0 + Vector3.UP * 0.2
	af.interact(_p)
	_f = _p.carry as JetFlight
	if _f != null:
		_f.demons_enabled = false
		_f.phase = JetFlight.Phase.AIR
		_f.chocked = false
		_f.s.on_ground = false
		_f.s.pos = Vector3(0, 300, 200)
		_f.s.basis = Basis.looking_at(Vector3(0, 0, -1), Vector3.UP)
		FlightModel.trim_level(_f.s, 85.0, _f.fm)
		_f.s.throttle = 0.7
		_f.aim_dir = Vector3(0, 0, -1)


func _keep_jet_up() -> void:
	if _f == null or not is_instance_valid(_f) or _f.phase != JetFlight.Phase.AIR:
		return
	_f.health = 100.0
	if _f.s.pos.y < 200.0 or _f.s.speed < 70.0:
		_f.s.pos.y = 300.0
		FlightModel.trim_level(_f.s, 85.0, _f.fm)
	_f.input_override = {"aim": Vector3(0, 0, -1), "throttle_set": 0.7}


func _drive_missiles(delta: float) -> void:
	if _f == null or not is_instance_valid(_f) or _f.phase != JetFlight.Phase.AIR:
		return
	_cycle_t -= delta
	var w: JetWeapons = JetMods.find(_f, &"JetWeapons") as JetWeapons
	if w == null or _cycle_t > 0.0:
		return
	_cycle_t = 7.0
	for d: Variant in _demons:
		if is_instance_valid(d):
			(d as Node).queue_free()
	_demons.clear()
	w.missiles = 4
	w.rockets = 24
	for i: int in 4:
		var d2: Nachtmahr = _f.spawn_demon(_f.s.pos + Vector3(-90.0 + 60.0 * float(i), 20.0 * float(i % 2), -520.0))
		d2.manual = true
		d2.vel = Vector3.ZERO
		_demons.append(d2)
		var xf: Transform3D = _f.xf_now()
		var from: Vector3 = xf * Vector3(-3.0 + 2.0 * float(i), 0.8, -1.0)
		var v0: Vector3 = _f.s.velocity() + (-xf.basis.z) * 25.0
		w.proj.launch_missile(from, v0, d2, deg_to_rad(40.0), _p.player_id)
		_extra["launched"] = int(_extra["launched"]) + 1
	w.fire_salvo()


# ---------------------------------------------------------------- report

static func _stats(a: PackedFloat32Array) -> String:
	if a.is_empty():
		return "no frames"
	var s: PackedFloat32Array = a.duplicate()
	s.sort()
	var sum: float = 0.0
	var over_b: int = 0
	var over_m: int = 0
	for v: float in s:
		sum += v
		if v > FRAME_BUDGET_MS:
			over_b += 1
		if v > FRAME_MIN_SPEC_MS:
			over_m += 1
	return "%d frames, avg %.2f ms, p50 %.2f, p95 %.2f, p99 %.2f, worst %.2f; over 16.7 ms: %d, over 20 ms: %d" % [s.size(), sum / float(s.size()),
		s[s.size() / 2], s[int(float(s.size()) * 0.95)], s[int(float(s.size()) * 0.99)], s[s.size() - 1], over_b, over_m]


func _report() -> void:
	print("[perf] mode %s, preset label %s (headless: the simulation's CPU cost, no renderer)" % [mode, preset])
	print("[perf] baseline : " + _stats(_frames_base))
	print("[perf] %-9s: %s" % [mode, _stats(_frames_test)])
	print("[perf] extra: %s, zombies up %d" % [str(_extra), _map.director.active_zombies().size()])
	print("[perf] RESULT PASS (measured, not judged)")
