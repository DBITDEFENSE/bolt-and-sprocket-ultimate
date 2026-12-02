extends Node
## UPDATE 27 section 7 (T-367): the Wiederkehr rocket captured on real Map 0: the launch seen from the inn's yard and
## close by, the rocket in the air with its target mark seen from the cockpit and the chase view, the interception's
## explosion, and the STAUB dust cloud over a zone (from outside and from inside it).
## Usage (off-screen, silent; one Godot at a time):
##   godot --audio-driver Dummy --position -4000,-4000 --resolution 1280x720 --path . res://gravelight/tools_src/v2_shots.tscn -- --out=<dir>
## PNGs <out>/<name>.png and a line `[v2_shots] shot <name> ...` each.

const MAP: String = "res://gravelight/maps/map00_crossroads/map00.tscn"
const YARD: Vector3 = Vector3(28.9, 0.0, 42.1)
const QUICK: Dictionary = {"delay": 1.0, "arm_down_at": 1.0, "arm_down_seconds": 2.0, "count_at": 4.0, "ignite_at": 8.0, "main_at": 9.0,
	"liftoff_at": 10.0, "gone_after": 30.0, "rearm_delay": 1.0, "erect_seconds": 3.0}

var _out: String = "user://v2_shots"
var _map: Node3D
var _p: Player
var _af: Ho229Airframe
var _hub: JetHub
var _rl: RocketLaunch
var _f: JetFlight
var _pilot: JetTestPilot
var _dt: float = 1.0 / 60.0
var _size: Vector2i = Vector2i(1280, 720)


func _ready() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.substr(6)
	if not _out.is_absolute_path():
		_out = ProjectSettings.globalize_path(_out)
	DirAccess.make_dir_recursive_absolute(_out)
	_force_window()
	ProfileSave.path = "user://_qa_v2_shots_profile.json"
	ProfileSave.profile = ProfileSave.new_profile()
	GameState.god_mode = true
	GLSettings.values["jet_assist_level"] = "easy"
	_run.call_deferred()


func _force_window() -> void:
	if DisplayServer.get_name() == "headless":
		return
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS, false)
	DisplayServer.window_set_size(_size)
	DisplayServer.window_set_position(Vector2i(-4000, -4000))


func _process(_delta: float) -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if DisplayServer.get_name() != "headless" and (DisplayServer.window_get_mode() != DisplayServer.WINDOW_MODE_WINDOWED or DisplayServer.window_get_size() != _size):
		_force_window()


func _physics_process(delta: float) -> void:
	_dt = delta


func _frames(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


func _secs(s: float) -> void:
	var t: float = 0.0
	while t < s:
		await get_tree().physics_frame
		t += _dt


func _until(pred: Callable, seconds: float) -> bool:
	var t: float = 0.0
	while t < seconds:
		if pred.call():
			return true
		await get_tree().physics_frame
		t += _dt
	return pred.call()


func _alive() -> bool:
	return is_instance_valid(_f) and _f.phase != JetFlight.Phase.DONE


func _shoot(nm: String, note: String = "") -> void:
	await RenderingServer.frame_post_draw
	var img: Image = get_viewport().get_texture().get_image()
	if img.get_width() > 1280:
		img.resize(1280, int(1280.0 * float(img.get_height()) / float(img.get_width())), Image.INTERPOLATE_LANCZOS)
	img.save_png(_out.path_join(nm + ".png"))
	print("[v2_shots] shot %s  %s" % [nm, note])


func _hide_hud(n: Node) -> void:
	for c: Node in n.get_children():
		if c is CanvasLayer and not (c is JetHud):
			(c as CanvasLayer).visible = false
		elif not (c is CanvasLayer):
			_hide_hud(c)


## A witness camera at `at` looking at `target`; returns it (the caller frees it and restores the view).
func _cam(at: Vector3, target: Vector3, fov: float = 60.0) -> Camera3D:
	var c: Camera3D = Camera3D.new()
	c.far = 8000.0
	c.fov = fov
	c.add_to_group(&"flight_camera")
	_map.add_child(c)
	c.global_position = at
	c.look_at(target, Vector3.UP)
	c.make_current()
	return c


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
	if _f.hud != null:
		_f.hud.show_howto("", 0.0)
	if _f.cam != null and _f.cam.has_method(&"snap"):
		_f.cam.call(&"snap")


func _board() -> bool:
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
	_pilot.lead_deg = 60.0
	return true


func _run() -> void:
	Campaign.reset()
	GameState.bot_count = 0
	_map = (load(MAP) as PackedScene).instantiate() as Node3D
	get_tree().root.add_child(_map)
	await get_tree().create_timer(8.0).timeout
	_force_window()
	await get_tree().create_timer(0.5).timeout
	_p = _map.get_node("Player1") as Player
	RoundManager.stop()
	var op: InnOpening = _map.find_child("InnOpening", true, false) as InnOpening
	if op != null:
		op.cancel()
	if _map is MapRoot and (_map as MapRoot).director != null:
		(_map as MapRoot).director.kill_all(true)
		(_map as MapRoot).director.set_physics_process(false)
	for c: Node in get_tree().root.get_children():
		_hide_hud(c)
	_hub = JetHub.find(get_tree())
	_af = _map.get_node_or_null("Gameplay/Ho229") as Ho229Airframe
	_rl = _map.find_child("RocketLaunch", true, false) as RocketLaunch
	if _af == null or _hub == null or _rl == null:
		print("[v2_shots] no jet or rocket site on the map")
		get_tree().quit(1)
		return
	for zn: StringName in [&"YARD", &"GROUNDS", &"STABLE", &"FORSTWEG", &"STELLUNG", &"SCHNEISE", &"FLUGFELD", &"HALLE_EINS", &"HALLE_ZWEI"]:
		GameState.open_zone(zn)
	for pid: StringName in Ho229Airframe.PARTS:
		_af.install(pid, true)
	_rl.cfg = _rl.cfg.duplicate(true)
	_rl.cfg.merge(QUICK, true)
	await _frames(5)
	var dc: DayCycle = DayCycle.of(_map)
	if dc != null:
		dc.hold_hour(16.0)
	await get_tree().create_timer(2.5).timeout
	await _launch_shots()
	await _jet_shots()
	await _dust_shots()
	print("[v2_shots] done")
	get_tree().quit()


# ---------------------------------------------------------------- the launch, from the ground

func _launch_shots() -> void:
	var site: Vector3 = _rl.global_position
	var eye: Vector3 = YARD + Vector3(0, 1.7, 0)
	eye.y += JetHub.terrain_height(get_tree(), YARD.x, YARD.z)
	print("[v2_shots] the Stellung is %.0f m from the yard" % Vector2(site.x - YARD.x, site.z - YARD.z).length())
	_p.global_position = YARD + Vector3(0, 0.1, 0)
	_rl.begin_launch(false)
	var c: Camera3D = _cam(eye, site + Vector3(0, 40.0, 0), 55.0)
	await _until(func() -> bool: return _rl.t >= float(QUICK["main_at"]) + 0.6, 40.0)
	c.look_at(site + Vector3(0, 25.0, 0), Vector3.UP)
	await _shoot("v2_launch_ignition_from_inn", "main stage, %.1f s" % _rl.t)
	await _until(func() -> bool: return _rl._lift_t >= 6.0, 30.0)
	c.look_at(_rl.rocket_center(), Vector3.UP)
	await _shoot("v2_launch_climb_from_inn", "climb %.1f s, %.0f m up" % [_rl._lift_t, _rl.rocket_center().y - site.y])
	c.queue_free()
	# close by: 150 m off, low
	var near: Vector3 = site + Vector3(-150.0, 2.0, -40.0)
	near.y = JetHub.terrain_height(get_tree(), near.x, near.z) + 2.0
	var c2: Camera3D = _cam(near, _rl.rocket_center(), 50.0)
	c2.look_at(_rl.rocket_center(), Vector3.UP)
	await _shoot("v2_launch_close", "close, %.0f m up" % (_rl.rocket_center().y - site.y))
	c2.queue_free()
	_p.camera.make_current()
	await _until(func() -> bool: return _rl.phase == RocketLaunch.Phase.GONE, 60.0)
	await _until(func() -> bool: return _rl.phase == RocketLaunch.Phase.READY, 30.0)


# ---------------------------------------------------------------- the jet: the mark, the interception

func _jet_shots() -> void:
	if not await _board():
		print("[v2_shots] could not board")
		return
	if _f.cam != null and _f.cam.cockpit:
		_f.cam.toggle()
	var site: Vector3 = _rl.global_position
	_rl.armed = true
	_rl.begin_launch(false)
	await _until(func() -> bool: return _rl._lift_t >= 0.4, 40.0)
	var from: Vector3 = site + Vector3(480.0, 90.0, 0.0)
	_place(from, site + Vector3(0, 60, 0) - from, 60.0, 0.5)
	await _frames(2)
	var t: float = 0.0
	var shot_mark: bool = false
	var shot_cockpit: bool = false
	var fired_t: float = -1.0
	var down: bool = false
	while t < 16.0 and _alive() and not down:
		var aim_at: Vector3 = _rl.rocket_center() + _rl.rocket_velocity() * 0.25
		var to_t: Vector3 = aim_at - (_f.s.pos + _f.s.basis * Vector3(0, 1.4, 0))
		var rd: float = to_t.length()
		var cone: float = maxf(deg_to_rad(2.5), atan(4.0 / maxf(1.0, rd)))
		var in_sight: bool = _f.s.fwd().angle_to(to_t) < cone and rd < 520.0 and shot_mark and shot_cockpit
		if in_sight and fired_t < 0.0:
			fired_t = t
		_f.input_override = _pilot.toward(to_t, 0.5 if rd < 300.0 else 0.8, {"fire": in_sight})
		await _frames(1)
		t += _dt
		if not shot_mark and t > 1.2 and rd < 520.0:
			shot_mark = true
			await _shoot("v2_air_target_mark_chase", "%.0f m off, rocket %.0f m up" % [rd, _rl.rocket_center().y - site.y])
			if _f.cam != null and not _f.cam.cockpit:
				_f.cam.toggle()
			await _frames(6)
			await _shoot("v2_air_target_mark_cockpit", "cockpit, %.0f m off" % rd)
			shot_cockpit = true
		if _rl.intercepts > 0 and not down:
			down = true
	if down:
		var at: Vector3 = _rl.rocket_center()
		await _frames(4)
		await _shoot("v2_intercept_explosion_cockpit", "intercept +0.07 s; %s" % str(_rl.last_result.get("text", "")))
		if _f.cam != null and _f.cam.cockpit:
			_f.cam.toggle()
		await _frames(18)
		await _shoot("v2_intercept_explosion_chase", "+0.4 s")
		var c: Camera3D = _cam(at + Vector3(120.0, -10.0, 90.0), at, 55.0)
		await _frames(30)
		await _shoot("v2_intercept_explosion_witness", "+1 s, the banner; the smoke hangs")
		c.queue_free()
	else:
		print("[v2_shots] the rocket was not shot down (fired at %.1f s)" % fired_t)
	if _alive():
		_f.bail()
	await _frames(10)
	_p.camera.make_current()


# ---------------------------------------------------------------- the dust cloud

func _dust_shots() -> void:
	var zone: StringName = &"GROUNDS"
	var rect: Rect2 = V2Strike.zone_rect(get_tree(), zone)
	if rect.size == Vector2.ZERO:
		print("[v2_shots] no %s zone" % zone)
		return
	var floor_y: float = V2Strike.zone_floor(get_tree(), zone)
	_rl.strike.begin(zone)
	_rl.strike.age = float(V2Schedule.sec("strike").get("fade_in_s", 6.0))
	var ctr: Vector3 = Vector3(rect.get_center().x, floor_y, rect.get_center().y)
	# from the edge, at head height, looking across the zone
	var edge: Vector3 = Vector3(rect.position.x - 12.0, floor_y + 2.0, rect.get_center().y)
	_p.global_position = edge + Vector3(0, -1.9, 0)
	var c: Camera3D = _cam(edge, ctr + Vector3(0, 3.0, 0), 65.0)
	await _secs(3.0)
	await _shoot("v2_dust_over_the_grounds", "from the edge of %s (%.0f x %.0f m)" % [zone, rect.size.x, rect.size.y])
	var high: Vector3 = ctr + Vector3(-rect.size.x * 0.9, 28.0, -rect.size.y * 0.9)
	c.global_position = high
	c.look_at(ctr, Vector3.UP)
	await _secs(1.0)
	await _shoot("v2_dust_from_above", "from above")
	# inside: the player in it, the haze over the view
	var inside: Vector3 = ctr + Vector3(4.0, 0.3, 4.0)
	_p.global_position = inside
	_p.velocity = Vector3.ZERO
	c.global_position = inside + Vector3(0, 1.7, 0)
	c.look_at(inside + Vector3(10.0, 1.5, 6.0), Vector3.UP)
	await _secs(3.5)
	await _shoot("v2_dust_inside", "inside: haze %.2f, move mult %.2f" % [_rl.strike.haze_k, _p.extra_move_mult()])
	c.queue_free()
	_rl.strike.finish(true)
