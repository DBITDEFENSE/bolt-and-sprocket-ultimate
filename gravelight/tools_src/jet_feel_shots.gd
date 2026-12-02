extends Node
## T-333 (UPDATE 23 §3): the flight's feel, captured on real Map 0. The repaired Ho 229 is boarded the way a player
## does (the airframe's Use), then flown by JetTestPilot through JetFlight.input_override and placed for each shot
## (smoke_jet_flight's _place_jet pattern): the jet's own camera and HUD are what is shot.
##   views       chase, cockpit, gunsight (held; skipped where the camera has no gunsight: the BEFORE run)
##   situations  cruise (85 m/s, 150 m over the grounds), turn (a hard pull toward an aim far off the nose, shot past
##               4.5 G: the vapour), dive (150 m/s nose down), takeoff (the roll on the strip), fire (the cannon held,
##               tracers), fireturn (firing through the hard turn), strafe (a run on the Carters' Yard: the rounds' dust), and the damage states, chase only
##               (engine smoke, fire, out; a torn wing; a fuel leak; skipped where the flight has no JetDamage)
##   light       day (DayCycle.hold_hour(12)) and night (0)
## Usage (off-screen, silent; one Godot at a time):
##   godot --audio-driver Dummy --position -4000,-4000 --resolution 1280x720 --path . res://gravelight/tools_src/jet_feel_shots.tscn \
##     -- --out=<dir> [--views=chase,cockpit,gunsight] [--sits=cruise,turn,...] [--no-day] [--no-night] [--size=1280x720 (the default)]
##        [--level=easy|assisted|direct (T-363: the assist level; default the player's setting)]
## JPGs <out>/<view>_<situation>_<day|night>.jpg; a line `[feel_shots] shot <name> ...` per image (speed, G, height).

const MAP: String = "res://gravelight/maps/map00_crossroads/map00.tscn"
const DAMAGE: Array[String] = ["dmg_engine_smoke", "dmg_engine_fire", "dmg_engine_out", "dmg_wing", "dmg_leak"]

var _out: String = "user://jet_feel_shots"
var _views: PackedStringArray = ["chase", "cockpit", "gunsight"]
var _sits: PackedStringArray = ["cruise", "turn", "dive", "takeoff", "fire", "fireturn", "strafe", "dmg_engine_smoke", "dmg_engine_fire", "dmg_engine_out", "dmg_wing", "dmg_leak"]
var _day: bool = true
var _night: bool = true
var _map: Node3D
var _p: Player
var _af: Ho229Airframe
var _hub: JetHub
var _f: JetFlight
var _pilot: JetTestPilot
var _dt: float = 1.0 / 60.0
var _gunsight: bool = false
var _size: Vector2i = Vector2i(1280, 720)   # --size=WxH: the window this tool forces (at start and after the map loads)


func _ready() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.substr(6)
		elif a.begins_with("--views="):
			_views = a.substr(8).split(",", false)
		elif a.begins_with("--sits="):
			_sits = a.substr(7).split(",", false)
		elif a.begins_with("--level="):
			GLSettings.values["jet_assist_level"] = a.substr(8)   # T-363: easy / assisted / direct (the flight's assist level)
		elif a == "--no-day":
			_day = false
		elif a == "--no-night":
			_night = false
		elif a.begins_with("--size="):
			var wh: PackedStringArray = a.substr(7).split("x")
			_size = Vector2i(int(wh[0]), int(wh[1]))
	if not _out.is_absolute_path():
		_out = ProjectSettings.globalize_path(_out)
	DirAccess.make_dir_recursive_absolute(_out)
	_force_window()
	ProfileSave.path = "user://_qa_feel_profile.json"
	ProfileSave.profile = ProfileSave.new_profile()
	GameState.god_mode = true
	_run.call_deferred()


## Off-screen, windowed, the capture size: Godot 4.7 no longer lists --position in the command line, so GLSettings does
## not see a tool run and would apply the owner's saved borderless window mode (fullscreen on the owner's screen).
func _force_window() -> void:
	if DisplayServer.get_name() == "headless":
		return
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS, false)
	DisplayServer.window_set_size(_size)
	DisplayServer.window_set_position(Vector2i(-4000, -4000))


func _process(_delta: float) -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE   # D-058: never hold the mouse
	# (anything that re-applies the saved window mode, the map's load included, is undone on the next frame)
	if DisplayServer.get_name() != "headless" and (DisplayServer.window_get_mode() != DisplayServer.WINDOW_MODE_WINDOWED or DisplayServer.window_get_size() != _size):
		_force_window()


func _physics_process(delta: float) -> void:
	_dt = delta


func _frames(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


func _shoot(nm: String) -> void:
	await RenderingServer.frame_post_draw
	var img: Image = get_viewport().get_texture().get_image()
	if img.get_size() != _size:
		print("[feel_shots] WARNING: the frame is %s, not %s: forcing the window again" % [img.get_size(), _size])
		_force_window()
	if img.get_width() > 1280:
		img.resize(1280, int(1280.0 * float(img.get_height()) / float(img.get_width())), Image.INTERPOLATE_LANCZOS)
	img.save_jpg(_out.path_join(nm + ".jpg"), 0.88)
	var r: Dictionary = _f.hud_readout() if _alive() else {}
	var guns: String = ""
	var gn: Variant = _f.get("_guns") if _alive() else null
	if gn != null and is_instance_valid(gn):
		guns = "  rounds %d in the air (%d fired, hits: %d ground %d dead %d demon)" % [gn.live(), gn.fired, gn.hits_ground, gn.hits_dead, gn.hits_demon]
		if OS.get_cmdline_user_args().has("--debug-guns") and _f.hud != null:
			print("[feel_shots]   howto %.1f s left, ticks %d, time_scale %.2f" % [float(_f.hud.get("_howto_t")), Engine.get_physics_frames(), Engine.time_scale])
		if OS.get_cmdline_user_args().has("--debug-guns") and gn.get("_core") != null:
			var mm: MultiMesh = (gn.get("_core") as MultiMeshInstance3D).multimesh
			var cxf: Transform3D = get_viewport().get_camera_3d().global_transform
			for k: int in mm.visible_instance_count:
				var it: Transform3D = mm.get_instance_transform(k)
				print("[feel_shots]   tracer %d at %s (camera frame), %.1f m long, %.2f wide" % [k, cxf.affine_inverse() * it.origin, it.basis.z.length(), it.basis.x.length()])
	print("[feel_shots] shot %s  speed %.0f m/s  G %.1f  height %.0f m  aoa %.1f  fov %.1f%s" % [nm, float(r.get("speed", 0.0)), float(r.get("g", 0.0)), float(r.get("alt", 0.0)), float(r.get("aoa", 0.0)), get_viewport().get_camera_3d().fov, guns])


func _alive() -> bool:
	return is_instance_valid(_f) and _f.phase != JetFlight.Phase.DONE


func _run() -> void:
	Campaign.reset()
	_map = (load(MAP) as PackedScene).instantiate() as Node3D
	get_tree().root.add_child(_map)
	await get_tree().create_timer(8.0).timeout
	_force_window()   # (MapRoot applied the player's saved window mode: off-screen and windowed again)
	await get_tree().create_timer(0.5).timeout
	_p = _map.get_node("Player1") as Player
	RoundManager.stop()
	if _map is MapRoot and (_map as MapRoot).director != null:
		(_map as MapRoot).director.kill_all(true)
	for c: Node in get_tree().root.get_children():
		_hide_hud(c)
	_hub = JetHub.find(get_tree())
	_af = _map.get_node_or_null("Gameplay/Ho229") as Ho229Airframe
	if _af == null or _hub == null:
		print("[feel_shots] no jet on the map")
		get_tree().quit(1)
		return
	for zn: StringName in [&"GROUNDS", &"SCHNEISE", &"FLUGFELD", &"HALLE_EINS", &"HALLE_ZWEI"]:
		GameState.open_zone(zn)
	for pid: StringName in Ho229Airframe.PARTS:
		_af.install(pid, true)
	await _frames(5)
	var dc: DayCycle = DayCycle.of(_map)
	for lit: Array in [["day", 12.0], ["night", 0.0]]:
		if (lit[0] == "day" and not _day) or (lit[0] == "night" and not _night):
			continue
		if dc != null:
			dc.hold_hour(float(lit[1]))
		await get_tree().create_timer(2.5).timeout
		for sit: String in _sits:
			if sit == "takeoff":
				await _takeoff(str(lit[0]))
				continue
			for view: String in _views:
				if sit.begins_with("dmg_") and view != "chase":
					continue
				await _shot(sit, view, str(lit[0]))
	print("[feel_shots] done")
	get_tree().quit()


func _hide_hud(n: Node) -> void:
	for c: Node in n.get_children():
		if c is CanvasLayer and not (c is JetHud):
			(c as CanvasLayer).visible = false
		elif not (c is CanvasLayer):
			_hide_hud(c)


## Seats the pilot (a fresh flight when the last one ended), the view set to `view`.
func _board(view: String) -> bool:
	if not _alive():
		_hub.set_turnaround(_af, 0.0)
		await _frames(2)
		_p.global_position = _af.global_position + _af.global_basis.x * -6.0 + Vector3.UP * 0.2
		await _frames(3)
		_af.interact(_p)
		await _frames(3)
		_f = _p.carry as JetFlight
		if _f == null:
			return false
		_f.demons_enabled = false
		_pilot = JetTestPilot.new(_f)
	if _f.cam == null:
		return false
	_gunsight = view == "gunsight"
	if _gunsight and not ("gunsight" in _f.cam):
		return false
	var want_cockpit: bool = view == "cockpit"
	if _f.cam.cockpit != want_cockpit:
		_f.cam.toggle()
	return true


func _place(pos: Vector3, fwd: Vector3, speed: float, throttle: float) -> void:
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
	_f.global_transform = Transform3D(_f.s.basis, _f.s.pos)
	if _f.has_method(&"repair_all"):
		_f.call(&"repair_all")
	_f.ammo = 360
	if _f.hud != null:
		_f.hud.show_howto("", 0.0)   # (the first flights' how-to would sit over every shot)
	if _f.cam != null and _f.cam.has_method(&"snap"):
		_f.cam.call(&"snap")


func _fly(seconds: float, inp: Callable) -> void:
	var t: float = 0.0
	while t < seconds and _alive():
		var d: Dictionary = inp.call()
		if _gunsight:
			d["gunsight"] = true
		_f.input_override = d
		await _frames(1)
		t += _dt


func _shot(sit: String, view: String, lit: String) -> void:
	if not await _board(view):
		print("[feel_shots] skip %s_%s_%s" % [view, sit, lit])
		return
	if sit.begins_with("dmg_") and _f.get("damage") == null:
		print("[feel_shots] skip %s_%s_%s: no JetDamage" % [view, sit, lit])
		return
	var nm: String = "%s_%s_%s" % [view, sit, lit]
	var west: Vector3 = Vector3(-1, 0, 0)
	match sit:
		"cruise":
			_place(Vector3(420, 150, 30), west, 85.0, 0.6)
			await _fly(2.0, func() -> Dictionary: return _pilot.cruise(west, 150.0, 85.0))
		"turn":
			_place(Vector3(380, 220, 120), west, 105.0, 1.0)
			var t0: Array = [0.0]
			var aim: Vector3 = Vector3(-0.2, 0.15, -1.0).normalized()
			await _fly(0.4, func() -> Dictionary: return _pilot.cruise(west, 220.0, 105.0))
			while _alive() and t0[0] < 3.0 and absf(_f.s.g_load) < 4.6:
				_f.input_override = _pilot.toward(aim, 1.0, {"gunsight": _gunsight})
				await _frames(1)
				t0[0] += _dt
			await _fly(0.15, func() -> Dictionary: return _pilot.toward(aim, 1.0))
		"dive":
			var dd: Vector3 = Vector3(-1.0, -0.55, 0.0).normalized()
			_place(Vector3(480, 520, 40), dd, 150.0, 1.0)
			await _fly(1.4, func() -> Dictionary: return _pilot.toward(dd, 1.0))
		"fire":
			_place(Vector3(420, 180, 30), west, 85.0, 0.6)
			await _fly(1.2, func() -> Dictionary: return _pilot.cruise(west, 180.0, 85.0))
			await _fly(0.45, func() -> Dictionary: return _pilot.cruise(west, 180.0, 85.0, {"fire": true}))
		"fireturn":
			# firing through a hard turn: the streams bend away behind the nose (what a deflection shot looks like)
			_place(Vector3(380, 220, 120), west, 105.0, 1.0)
			var aim2: Vector3 = Vector3(-0.2, 0.15, -1.0).normalized()
			await _fly(0.4, func() -> Dictionary: return _pilot.cruise(west, 220.0, 105.0))
			await _fly(1.2, func() -> Dictionary: return _pilot.toward(aim2, 1.0))
			await _fly(0.5, func() -> Dictionary: return _pilot.toward(aim2, 1.0, {"fire": true}))
		"strafe":
			var tgt: Vector3 = Vector3(28.9, 0.0, 42.1)
			var from: Vector3 = tgt + Vector3(330, 120, 0)
			_place(from, tgt - from, 75.0, 0.3)
			await _fly(1.6, func() -> Dictionary: return _pilot.toward(tgt - _f.s.pos, 0.3))
			await _fly(0.6, func() -> Dictionary: return _pilot.toward(tgt - _f.s.pos, 0.3, {"fire": true}))
		_:
			# the damage states from the free look's front quarter (the chase orbited round to look back at the jet), so the
			# trail behind it is in the frame (from straight behind a trail runs at the lens and reads as nothing)
			_place(Vector3(400, 200, 60), west, 85.0, 0.7)
			_damage(sit)
			_f.look = Vector2(2.45, -0.22)
			await _fly(2.5, func() -> Dictionary: return _pilot.cruise(west, 200.0, 85.0))
	if not _alive():
		print("[feel_shots] skip %s: the flight ended" % nm)
		return
	await _shoot(nm)
	if sit.begins_with("dmg_") and _f.has_method(&"repair_all"):
		_f.call(&"repair_all")
	_f.look = Vector2.ZERO


## A damage state put on the flight for its shot (JetDamage.set_frac).
func _damage(sit: String) -> void:
	var d: Variant = _f.get("damage")
	if d == null:
		return
	match sit:
		"dmg_engine_smoke":
			d.set_frac("engine_r", 0.5)
		"dmg_engine_fire":
			d.set_frac("engine_r", 0.29)   # (it burns at fire_dps: still alight when the shot is taken 2.5 s on)
			d.burning[1] = true
		"dmg_engine_out":
			d.set_frac("engine_r", 0.0)
		"dmg_wing":
			d.set_frac("wing_l", 0.15)
		"dmg_leak":
			d.set_frac("fuel", 0.3)
	d.apply(_f.s)


## The take-off roll from the threshold, one view after another (chase at 20 m/s, cockpit at 26, gunsight at 31).
func _takeoff(lit: String) -> void:
	if not await _board("chase"):
		print("[feel_shots] skip takeoff_%s" % lit)
		return
	# back on the threshold, at rest, the gear down and take-off flap (a flight already up is put back on the strip)
	var xf: Transform3D = _af.call(&"flight_start_transform") if _af.has_method(&"flight_start_transform") else _af.global_transform
	var head: Vector3 = JetTestPilot.flat(-xf.basis.z)
	_f.phase = JetFlight.Phase.ROLL
	_f.s.on_ground = true
	_f.s.basis = Basis.looking_at(head, Vector3.UP)
	_f.s.pos = Vector3(xf.origin.x, _f.ground_at(xf.origin + Vector3.UP * 5.0), xf.origin.z)
	_f.s.vel = Vector3.ZERO
	_f.s.p = 0.0
	_f.s.q = 0.0
	_f.s.r = 0.0
	_f.s.ground_pitch = 0.0
	_f.s.gear_down = true
	_f.s.gear_pos = 1.0
	_f.s.flap_detent = 1
	_f.s.flap_pos = 0.5
	_f.s.throttle = 0.0
	var idle: float = _f.fm.idle_n
	_f.s.eng_n = [idle, idle]
	_f.chocked = true
	_f.airborne_t = 0.0   # (a fresh roll: not a rollout after a flight)
	_f.global_transform = Transform3D(_f.s.basis, _f.s.pos)
	if _f.cam != null and _f.cam.has_method(&"snap"):
		_f.cam.call(&"snap")
	await _frames(2)
	var steps: Array = [["chase", 20.0], ["cockpit", 26.0], ["gunsight", 31.0]]
	for st: Array in steps:
		var view: String = st[0]
		if not _views.has(view):
			continue
		if not await _board(view):
			print("[feel_shots] skip %s_takeoff_%s" % [view, lit])
			continue
		var t: float = 0.0
		while _alive() and _f.s.speed < float(st[1]) and t < 40.0:
			var d: Dictionary = {"throttle_set": 1.0, "aim": head}
			if _gunsight:
				d["gunsight"] = true
			_f.input_override = d
			await _frames(1)
			t += _dt
		if _alive() and _f.s.on_ground:
			await _shoot("%s_takeoff_%s" % [view, lit])
	# off the strip again for the next shots
	if _alive():
		_place(Vector3(420, 150, 30), Vector3(-1, 0, 0), 85.0, 0.6)
