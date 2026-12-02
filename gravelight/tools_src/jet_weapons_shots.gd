extends Node
## UPDATE 27 (T-365): the jet's weapons captured on real Map 0 at noon, the chase view, the jet's own HUD: the lock ring
## closing and solid on a Nachtmahr (its diamond and distance), the Irrlicht's smoke trail, a Hagel salvo with the
## rocket pip, the bomb reticle cool (nothing in the blast) and hot (the dead under it, DROP on Easy), the bomb view.
## Boarded the way a player does, placed for each shot (jet_feel_shots' pattern).
## Usage (off-screen, silent; one Godot at a time):
##   godot --audio-driver Dummy --position -4000,-4000 --resolution 1280x720 --path . res://gravelight/tools_src/jet_weapons_shots.tscn -- --out=<dir>
## JPGs <out>/<name>.jpg and a line `[jw_shots] shot <name> ...` each.

const MAP: String = "res://gravelight/maps/map00_crossroads/map00.tscn"
const YARD: Vector3 = Vector3(28.9, 0.0, 42.1)

var _out: String = "user://jet_weapons_shots"
var _map: Node3D
var _p: Player
var _af: Ho229Airframe
var _hub: JetHub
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
	ProfileSave.path = "user://_qa_jw_shots_profile.json"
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


func _alive() -> bool:
	return is_instance_valid(_f) and _f.phase != JetFlight.Phase.DONE


func _w() -> JetWeapons:
	return JetMods.find(_f, &"JetWeapons") as JetWeapons if _alive() else null


func _shoot(nm: String) -> void:
	await RenderingServer.frame_post_draw
	var img: Image = get_viewport().get_texture().get_image()
	if img.get_width() > 1280:
		img.resize(1280, int(1280.0 * float(img.get_height()) / float(img.get_width())), Image.INTERPOLATE_LANCZOS)
	img.save_jpg(_out.path_join(nm + ".jpg"), 0.9)
	var w: JetWeapons = _w()
	var th: JetTargetHud = w.hud_node as JetTargetHud if w != null else null
	print("[jw_shots] shot %s  %s  marks %d arrows %d leads %d  hot %s  view %s  puffs %d" % [nm, str(w.readout()) if w != null else "",
		th.marks_drawn if th != null else -1, th.arrows_drawn if th != null else -1, th.leads_drawn if th != null else -1,
		str(w.sight.hot) if w != null else "", str(w.sight.view_on) if w != null else "", w.proj.puffs_laid if w != null else -1])


func _run() -> void:
	Campaign.reset()
	_map = (load(MAP) as PackedScene).instantiate() as Node3D
	get_tree().root.add_child(_map)
	await get_tree().create_timer(8.0).timeout
	_force_window()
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
		print("[jw_shots] no jet on the map")
		get_tree().quit(1)
		return
	for zn: StringName in [&"GROUNDS", &"SCHNEISE", &"FLUGFELD", &"HALLE_EINS", &"HALLE_ZWEI"]:
		GameState.open_zone(zn)
	for pid: StringName in Ho229Airframe.PARTS:
		_af.install(pid, true)
	await _frames(5)
	var dc: DayCycle = DayCycle.of(_map)
	if dc != null:
		dc.hold_hour(12.0)
	await get_tree().create_timer(2.5).timeout
	if not await _board():
		print("[jw_shots] could not board")
		get_tree().quit(1)
		return
	await _missile_shots()
	await _salvo_shot()
	await _bomb_shots()
	print("[jw_shots] done")
	get_tree().quit()


func _hide_hud(n: Node) -> void:
	for c: Node in n.get_children():
		if c is CanvasLayer and not (c is JetHud):
			(c as CanvasLayer).visible = false
		elif not (c is CanvasLayer):
			_hide_hud(c)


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
	if _f.cam != null and _f.cam.cockpit:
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
	if _f.hud != null:
		_f.hud.show_howto("", 0.0)
	if _f.cam != null and _f.cam.has_method(&"snap"):
		_f.cam.call(&"snap")


## A shot from a witness camera beside the jet's path (a trail reads from the side), then the jet's camera again.
func _witness(nm: String, side_m: float, ahead_m: float) -> void:
	var c: Camera3D = Camera3D.new()
	c.far = 6000.0
	c.fov = 55.0
	c.add_to_group(&"flight_camera")
	_map.add_child(c)
	var fwd: Vector3 = _f.s.fwd()
	var right: Vector3 = fwd.cross(Vector3.UP).normalized()
	c.global_position = _f.s.pos + right * side_m + Vector3.UP * 6.0 + fwd * (ahead_m * 0.35)
	c.look_at(_f.s.pos + fwd * ahead_m * 0.6, Vector3.UP)
	c.make_current()
	await _frames(2)
	await _shoot(nm)
	if _f.cam != null and is_instance_valid(_f.cam):
		_f.cam.make_current()
	c.queue_free()


func _raise(at: Vector3) -> Zombie:
	var dir: ZombieDirector = _map.get("director")
	var before: Array[Zombie] = dir.active_zombies()
	dir.spawn_burst([at], 1)
	for z: Zombie in dir.active_zombies():
		if not before.has(z):
			return z
	return null


func _missile_shots() -> void:
	var w: JetWeapons = _w()
	_place(Vector3(0, 240, 260), Vector3(0, 0.05, -1), 85.0, 0.7)
	await _frames(2)
	var d: Nachtmahr = _f.spawn_demon(_f.s.pos + Vector3(-25, 25, -330))
	d.manual = true
	d.vel = Vector3(30, 0, 0)
	var t: float = 0.0
	var shot_closing: bool = false
	while t < 6.0 and _alive() and not w.lock.locked:
		_f.input_override = _pilot.toward(d.global_position - _f.s.pos, 0.7)
		await _frames(1)
		d.global_position += d.vel * _dt
		t += _dt
		if not shot_closing and w.lock.target == d and w.lock.progress > 0.45:
			shot_closing = true
			await _shoot("t365_lock_closing")
	await _shoot("t365_lock_solid")
	w.fire_missile()   # (what R does on the next tick)
	t = 0.0
	var shots: int = 0
	while t < 3.0 and _alive() and is_instance_valid(d) and d.is_alive():
		_f.input_override = _pilot.toward(d.global_position - _f.s.pos, 0.7)
		await _frames(1)
		d.global_position += d.vel * _dt
		t += _dt
		if shots == 0 and t > 0.7:
			shots += 1
			await _shoot("t365_missile_trail")
		if shots == 1 and t > 1.2:
			shots += 1
			await _witness("t365_missile_trail_side", 60.0, 260.0)
	t = 0.0
	while t < 0.5 and _alive():
		_f.input_override = _pilot.toward(JetTestPilot.flat(_f.s.fwd()), 0.7)
		await _frames(1)
		t += _dt
	await _shoot("t365_missile_burst_trail")
	if is_instance_valid(d):
		d.queue_free()


func _salvo_shot() -> void:
	var w: JetWeapons = _w()
	var spot: Vector3 = YARD
	spot.y = JetHub.terrain_height(get_tree(), spot.x, spot.z)
	var from: Vector3 = spot + Vector3(0, 170, 560)
	_place(from, spot - from, 75.0, 0.3)
	_f.input_override = {"weapon_set": 1}
	await _frames(2)
	var t: float = 0.0
	var fired: bool = false
	var corr: Vector3 = Vector3.ZERO
	var shot: bool = false
	while t < 8.0 and _alive():
		var pip: Vector3 = w.rocket_impact
		if pip.is_finite():
			corr += (spot - pip) * 0.08
		var extra: Dictionary = {"airbrake_set": _f.s.speed > 80.0}
		var off: float = Vector2(pip.x - spot.x, pip.z - spot.z).length() if pip.is_finite() else INF
		if not fired and (spot - _f.s.pos).length() < 470.0 and off < 4.0:
			extra["missile"] = true
			fired = true
		_f.input_override = _pilot.toward(spot + corr - _f.s.pos, 0.3, extra)
		await _frames(1)
		t += _dt
		if fired and not shot and w._salvo_left == 0:
			shot = true
			await _frames(12)
			await _shoot("t365_hagel_salvo")
			await _witness("t365_hagel_salvo_side", 45.0, 300.0)
			break
	if not shot:
		await _shoot("t365_hagel_pip")
	_f.input_override = {"weapon_set": 0}
	t = 0.0
	while t < 2.0 and _alive():
		_f.input_override = _pilot.toward(JetTestPilot.flat(_f.s.fwd()) + Vector3.UP * 0.5, 0.8)
		await _frames(1)
		t += _dt


func _bomb_shots() -> void:
	var w: JetWeapons = _w()
	var spot: Vector3 = YARD
	spot.y = JetHub.terrain_height(get_tree(), spot.x, spot.z)
	# cool: open ground east of the yard
	var cool: Vector3 = spot + Vector3(160, 0, 0)
	_place(cool + Vector3(0, 80, 330), Vector3(0, 0, -1), 70.0, 0.45)
	var t: float = 0.0
	while t < 1.2 and _alive():
		_f.input_override = _pilot.cruise(Vector3(0, 0, -1), cool.y + 80.0, 70.0)
		await _frames(1)
		t += _dt
	await _shoot("t365_bomb_reticle_cool")
	# hot: the dead in the yard, the jet placed so the point reaches them
	var pack: Array[Zombie] = []
	for i: int in 4:
		var z: Zombie = _raise(spot + Vector3(-3.0 + 2.0 * i, 0, 0))
		if z != null:
			pack.append(z)
	await _frames(20)
	for z2: Zombie in pack:
		z2.set_physics_process(false)
	_place(spot + Vector3(0, 80, 400), Vector3(0, 0, -1), 70.0, 0.45)
	t = 0.0
	var hot_shot: bool = false
	while t < 12.0 and _alive():
		_f.input_override = _pilot.cruise(Vector3(0, 0, -1), spot.y + 80.0, 70.0)
		await _frames(1)
		t += _dt
		if w.sight.hot and not hot_shot:
			hot_shot = true
			await _frames(3)
			await _shoot("t365_bomb_reticle_hot")
			w.sight.toggle_view()   # (what jet_bomb_view does)
			await _frames(6)
			await _shoot("t365_bomb_view")
			_f.drop_bomb()   # (what the bomb key does)
			break
	t = 0.0
	while t < 9.0 and _alive() and w.sight.sticks.is_empty():
		_f.input_override = _pilot.cruise(Vector3(0, 0, -1), spot.y + 90.0, 70.0)
		await _frames(1)
		t += _dt
	w.sight.close_view()
	await _frames(3)
	print("[jw_shots] the stick: %s" % w.sight.result_text)
	await _shoot("t365_bomb_result")
