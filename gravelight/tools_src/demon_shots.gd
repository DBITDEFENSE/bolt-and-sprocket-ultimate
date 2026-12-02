extends Node
## UPDATE 27 (T-368): the demons captured on real Map 0 in the chase view: one Nachtmahr at 200, 500 and 800 m ahead of
## the jet by day (noon) and by night, flying on so its trail is laid, and the BEHIND YOU warning with one on the tail.
## Boarded the way a player does, placed for each shot (jet_weapons_shots' pattern).
##   godot --audio-driver Dummy --position -4000,-4000 --resolution 1280x720 --path . res://gravelight/tools_src/demon_shots.tscn -- --out=<dir>

const MAP: String = "res://gravelight/maps/map00_crossroads/map00.tscn"

var _out: String = "user://demon_shots"
var _map: Node3D
var _p: Player
var _af: Ho229Airframe
var _hub: JetHub
var _f: JetFlight
var _size: Vector2i = Vector2i(1280, 720)


func _ready() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.substr(6)
	if not _out.is_absolute_path():
		_out = ProjectSettings.globalize_path(_out)
	DirAccess.make_dir_recursive_absolute(_out)
	_force_window()
	ProfileSave.path = "user://_qa_demon_shots_profile.json"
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


func _frames(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


func _shoot(nm: String) -> void:
	await RenderingServer.frame_post_draw
	var img: Image = get_viewport().get_texture().get_image()
	if img.get_width() > 1280:
		img.resize(1280, int(1280.0 * float(img.get_height()) / float(img.get_width())), Image.INTERPOLATE_LANCZOS)
	img.save_jpg(_out.path_join(nm + ".jpg"), 0.9)
	print("[demon_shots] shot %s" % nm)


func _hide_hud(n: Node) -> void:
	for c: Node in n.get_children():
		if c is CanvasLayer and not (c is JetHud):
			(c as CanvasLayer).visible = false
		elif not (c is CanvasLayer):
			_hide_hud(c)


func _place(pos: Vector3, fwd: Vector3, speed: float) -> void:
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
	_f.s.throttle = 0.6
	var n: float = _f.fm.idle_n + (1.0 - _f.fm.idle_n) * 0.6
	_f.s.eng_n = [n, n]
	_f.aim_dir = fwd.normalized()
	_f.global_transform = Transform3D(_f.s.basis, _f.s.pos)
	if _f.hud != null:
		_f.hud.show_howto("", 0.0)
	if _f.cam != null and _f.cam.has_method(&"snap"):
		_f.cam.call(&"snap")


func _run() -> void:
	Campaign.reset()
	_map = (load(MAP) as PackedScene).instantiate() as Node3D
	get_tree().root.add_child(_map)
	await get_tree().create_timer(8.0).timeout
	_force_window()
	_p = _map.get_node("Player1") as Player
	RoundManager.stop()
	if _map is MapRoot and (_map as MapRoot).director != null:
		(_map as MapRoot).director.kill_all(true)
	for c: Node in get_tree().root.get_children():
		_hide_hud(c)
	_hub = JetHub.find(get_tree())
	_af = _map.get_node_or_null("Gameplay/Ho229") as Ho229Airframe
	for zn: StringName in [&"GROUNDS", &"SCHNEISE", &"FLUGFELD", &"HALLE_EINS", &"HALLE_ZWEI"]:
		GameState.open_zone(zn)
	for pid: StringName in Ho229Airframe.PARTS:
		_af.install(pid, true)
	await _frames(5)
	_hub.set_turnaround(_af, 0.0)
	_p.global_position = _af.global_position + _af.global_basis.x * -6.0 + Vector3.UP * 0.2
	await _frames(3)
	_af.interact(_p)
	await _frames(3)
	_f = _p.carry as JetFlight
	if _f == null:
		print("[demon_shots] could not board")
		get_tree().quit(1)
		return
	_f.demons_enabled = false
	if _f.cam != null and _f.cam.cockpit:
		_f.cam.toggle()
	var dc: DayCycle = DayCycle.of(_map)
	for hour: float in [12.0, 0.0]:
		if dc != null:
			dc.hold_hour(hour)
		await get_tree().create_timer(2.5).timeout
		var tag: String = "day" if hour == 12.0 else "night"
		for dist: float in [200.0, 500.0, 800.0]:
			await _one(tag, dist)
	await _behind()
	print("[demon_shots] done")
	get_tree().quit()


func _clear() -> void:
	for n: Node in get_tree().get_nodes_in_group(&"nachtmahr"):
		n.queue_free()
	_f.demons.clear()
	await _frames(2)


## One demon `dist` m ahead (a little right and up), flying on along the jet's heading so its trail is laid.
func _one(tag: String, dist: float) -> void:
	await _clear()
	var fwd: Vector3 = Vector3(0, 0, -1)
	_place(Vector3(0, 260, 200), fwd, 85.0)
	_f.input_override = {"throttle_set": 0.6, "aim": fwd}
	await _frames(3)
	var d: Nachtmahr = _f.spawn_demon(_f.s.pos + fwd * dist + Vector3(dist * 0.09, dist * 0.07, 0))
	d.manual = true
	d.vel = _f.s.velocity()   # (flies on with the jet: the distance holds)
	for i: int in 90:
		_f.input_override = {"throttle_set": 0.6, "aim": fwd}
		d.global_position += d.vel / 60.0
		await _frames(1)
	var cam: Camera3D = get_viewport().get_camera_3d()
	await _shoot("%s_%dm" % [tag, int(dist)])
	if dist == 500.0 and tag == "day":
		var c: Camera3D = Camera3D.new()
		c.far = 6000.0
		c.add_to_group(&"flight_camera")
		_map.add_child(c)
		c.global_position = d.global_position + Vector3(10, 4, 40)
		c.look_at(d.global_position, Vector3.UP)
		c.make_current()
		await _frames(3)
		await _shoot("demon_close")
		_f.cam.make_current()
		c.queue_free()


func _behind() -> void:
	await _clear()
	var dc: DayCycle = DayCycle.of(_map)
	if dc != null:
		dc.hold_hour(12.0)
	var fwd: Vector3 = Vector3(0, 0, -1)
	_place(Vector3(0, 260, 200), fwd, 85.0)
	await _frames(3)
	var d: Nachtmahr = _f.spawn_demon(_f.s.pos - fwd * 60.0 + Vector3(12, 6, 0))
	d.manual = true
	d.vel = Vector3(0, 0, -85)
	var w: DemonWarning = _f.demon_warning()
	for i: int in 40:
		_f.input_override = {"throttle_set": 0.6, "aim": fwd}
		d.global_position += d.vel / 60.0
		await _frames(1)
	print("[demon_shots] warning active %s bearing %.2f" % [str(w.active if w != null else null), w.bearing if w != null else 0.0])
	await _shoot("behind_you")
	w.note("WAVE CLEAR", 4.0)
	await _frames(20)
	await _shoot("wave_clear")
