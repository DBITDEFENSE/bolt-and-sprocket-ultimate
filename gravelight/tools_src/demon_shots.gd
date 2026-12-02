extends Node
## UPDATE 27 (T-368, T-368b): the demons captured on real Map 0, boarded the way a player does (jet_weapons_shots'
## pattern), on Easy. T-368b: the demon's own brain flies it (the pass loop), the jet flies straight and level from the
## map's far side so the bounds never turn it:
##   form_{day,night}_300m   a demon in FORM in the windscreen (cockpit view), its slot set to 300 m out
##   form_day_300m_nohud     the same without the HUD (the demon itself, not the mark)
##   tell, run_in            the tell, then the run coming in (cockpit)
##   break                   the break, past the jet (chase view)
##   form_{day,night}_800m   a demon in FORM 800 m out (cockpit)
##   behind_you, wave_clear  one on the tail and the warning; the WAVE CLEAR note (chase view)
##   --clip                  only a 10 s run of frames (clip/f_0000.jpg ..) of one whole pass from the cockpit; run it
##                           with --fixed-fps 30 so every frame is 1/30 s of game time; ffmpeg makes the clip
##   godot --audio-driver Dummy --position -4000,-4000 --resolution 1280x720 --path . res://gravelight/tools_src/demon_shots.tscn -- --out=<dir> [--clip]

const MAP: String = "res://gravelight/maps/map00_crossroads/map00.tscn"

var _out: String = "user://demon_shots"
var _map: Node3D
var _p: Player
var _af: Ho229Airframe
var _hub: JetHub
var _f: JetFlight
var _size: Vector2i = Vector2i(1280, 720)
var _clip: bool = false
const START: Vector3 = Vector3(12, 280, 760)    # (the far side of the bounds disc: 1.5 km of straight flight north)
const FWD: Vector3 = Vector3(0, 0, -1)


func _ready() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.substr(6)
		elif a == "--clip":
			_clip = true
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
	if _clip:
		if dc != null:
			dc.hold_hour(12.0)
		await get_tree().create_timer(2.0).timeout
		await _clip_pass()
		print("[demon_shots] done")
		get_tree().quit()
		return
	for hour: float in [12.0, 0.0]:
		if dc != null:
			dc.hold_hour(hour)
		await get_tree().create_timer(2.5).timeout
		var tag: String = "day" if hour == 12.0 else "night"
		await _form(tag, 300.0, hour == 12.0)
		await _form(tag, 800.0, false)
	if dc != null:
		dc.hold_hour(12.0)
	await get_tree().create_timer(1.5).timeout
	await _pass_shots()
	await _behind()
	print("[demon_shots] done")
	get_tree().quit()


func _view(cockpit: bool) -> void:
	if _f.cam != null and _f.cam.cockpit != cockpit:
		_f.cam.toggle()


func _hud(on: bool) -> void:
	if _f.hud != null:
		_f.hud.visible = on
		for c: Node in _f.hud.get_children():
			if c is CanvasItem:
				(c as CanvasItem).visible = on


## Flies the jet straight and level for `secs`, the demons' brains running.
func _fly(secs: float) -> void:
	for i: int in int(secs * 60.0):
		_f.input_override = {"throttle_set": 0.6, "aim": FWD}
		await _frames(1)


## A demon in its slot `dist` m out (its cfg's form_m set to that), held there (no run).
func _former(dist: float) -> Nachtmahr:
	var d: Nachtmahr = _f.spawn_demon(_f.s.pos + FWD * dist + Vector3(70, 20, 0))
	var c: Dictionary = d.cfg.duplicate(true)
	c["form_m"] = dist
	c["form_hold_s"] = 999.0
	c["form_max_s"] = 999.0
	c["form_center_keep"] = 1.0       # (the capture keeps the demon off the nose line: dead ahead it hides behind the gunsight)
	c["form_center_after_s"] = 999.0
	d.cfg = c
	d.slot_side = 1.0
	d.slot_out = dist * 0.2
	d.slot_up = dist * 0.06
	d.vel = _f.s.velocity()
	return d


func _form(tag: String, dist: float, nohud: bool) -> void:
	await _clear()
	_place(START, FWD, 85.0)
	_view(true)
	await _frames(3)
	var d: Nachtmahr = _former(dist)
	await _fly(3.0)
	print("[demon_shots] %s %dm: the demon %.0f m out, state %d" % [tag, int(dist), d.global_position.distance_to(_f.s.pos), d.state])
	var cam: Camera3D = get_viewport().get_camera_3d()
	if cam != null and d._glow != null:
		var gs: float = d._glow.global_transform.basis.get_scale().x
		var c0: Vector2 = cam.unproject_position(d._glow.global_position)
		var c1: Vector2 = cam.unproject_position(d._glow.global_position + cam.global_basis.x * gs * 0.5)
		print("[demon_shots] glow: %.1f m, %.1f px across at %s, visible %s, cam fov %.0f, cam %.0f m from it, behind %s" % [gs, 2.0 * c0.distance_to(c1), str(c0), str(d._glow.is_visible_in_tree()), cam.fov, cam.global_position.distance_to(d.global_position), str(cam.is_position_behind(d.global_position))])
	await _shoot("form_%s_%dm" % [tag, int(dist)])
	if nohud:
		_hud(false)
		await _frames(2)
		await _shoot("form_%s_%dm_nohud" % [tag, int(dist)])
		_hud(true)


## The tell and the run (cockpit), the break (chase).
func _pass_shots() -> void:
	await _clear()
	_place(START, FWD, 85.0)
	_view(true)
	await _frames(3)
	var d: Nachtmahr = _former(320.0)
	await _fly(2.5)
	var c: Dictionary = d.cfg.duplicate(true)
	c["form_hold_s"] = 0.5
	d.cfg = c
	var shot: Dictionary = {}
	for i: int in 900:
		_f.input_override = {"throttle_set": 0.6, "aim": FWD}
		await _frames(1)
		if not is_instance_valid(d):
			break
		var dist: float = d.global_position.distance_to(_f.s.pos)
		_aside(d)
		if d.state == Nachtmahr.St.TELL and d._t > 0.3 and not shot.has("tell"):
			shot["tell"] = true
			await _shoot("tell")
		elif d.state == Nachtmahr.St.RUN and dist < 140.0 and not shot.has("run"):
			shot["run"] = true
			print("[demon_shots] run: %.0f m, closing" % dist)
			await _shoot("run_in")
			_view(false)
		elif d.state == Nachtmahr.St.BREAK and d._t > 0.5 and not shot.has("break"):
			shot["break"] = true
			await _shoot("break")
			break
	_view(true)


## 10 s of frames of one whole pass from the cockpit (FORM, TELL, RUN, BREAK), for the clip.
func _clip_pass() -> void:
	await _clear()
	_place(START, FWD, 85.0)
	_view(true)
	await _frames(3)
	var d: Nachtmahr = _former(350.0)
	await _fly(1.5)
	var c: Dictionary = d.cfg.duplicate(true)
	c["form_hold_s"] = 2.0
	d.cfg = c
	var dir: String = _out.path_join("clip")
	DirAccess.make_dir_recursive_absolute(dir)
	for i: int in 300:
		_f.input_override = {"throttle_set": 0.6, "aim": FWD}
		if is_instance_valid(d):
			_aside(d)
		await get_tree().process_frame
		await RenderingServer.frame_post_draw
		var img: Image = get_viewport().get_texture().get_image()
		if img.get_width() > 1280:
			img.resize(1280, int(1280.0 * float(img.get_height()) / float(img.get_width())), Image.INTERPOLATE_LANCZOS)
		img.save_jpg(dir.path_join("f_%04d.jpg" % i), 0.85)
	print("[demon_shots] clip: 300 frames in %s" % dir)


## The capture's run is aimed beside the canopy (dead on the nose the demon hides behind the gunsight's head).
func _aside(d: Nachtmahr) -> void:
	if d.state == Nachtmahr.St.RUN and d._run_off.length() < 20.0:
		d._run_off = Vector3(22.0, 9.0, 0.0)


func _clear() -> void:
	for n: Node in get_tree().get_nodes_in_group(&"nachtmahr"):
		n.queue_free()
	_f.demons.clear()
	await _frames(2)


func _behind() -> void:
	await _clear()
	var dc: DayCycle = DayCycle.of(_map)
	if dc != null:
		dc.hold_hour(12.0)
	var fwd: Vector3 = FWD
	_place(START, fwd, 85.0)
	_view(false)
	await _frames(3)
	var d: Nachtmahr = _f.spawn_demon(_f.s.pos - fwd * 60.0 + Vector3(12, 6, 0))
	d.manual = true
	d.vel = _f.s.velocity()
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
