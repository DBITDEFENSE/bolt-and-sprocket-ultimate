extends Node
## T-375 (UPDATE 27b): the flak at the edge captured on real Map 0 from the Ho 229's cockpit, boarded the way a player
## does, on Direct: the jet flies straight out past aimed_m and the batteries' aimed fire brackets it.
##   flak_{day,night}_N   three frames each, 0.5 s apart, under aimed fire (cockpit view, the HUD on)
## Under WSL + Xvfb (tools/wsl_godot.sh; never a window on the owner's screen):
##   tools/wsl_godot.sh --res=1280x720 --path . res://gravelight/tools_src/flak_shots.tscn -- --out=<dir>

const MAP: String = "res://gravelight/maps/map00_crossroads/map00.tscn"
const BEARING: float = 35.0

var _out: String = "user://flak_shots"
var _map: Node3D
var _p: Player
var _af: Ho229Airframe
var _hub: JetHub
var _f: JetFlight
var _m: JetFlakMod
var _c: Vector2


func _ready() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.substr(6)
	if not _out.is_absolute_path():
		_out = ProjectSettings.globalize_path(_out)
	DirAccess.make_dir_recursive_absolute(_out)
	ProfileSave.path = "user://_qa_flak_shots_profile.json"
	ProfileSave.profile = ProfileSave.new_profile()
	GameState.god_mode = true
	GLSettings.values["jet_assist_level"] = "direct"
	_run.call_deferred()


func _process(_delta: float) -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if _f != null and is_instance_valid(_f) and _f.phase == JetFlight.Phase.AIR:
		var o: Vector3 = Vector3(_f.s.pos.x - _c.x, 0.0, _f.s.pos.z - _c.y).normalized()
		_f.input_override = {"aim": o, "throttle_set": 0.7}
		if _f.health < 60.0:
			_f.repair_all()   # (the shots want the fire, not the fall)


func _frames(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


func _shoot(nm: String) -> void:
	_where()
	if DisplayServer.get_name() == "headless":
		return   # (the headless pass only checks where the bursts are)
	await RenderingServer.frame_post_draw
	var img: Image = get_viewport().get_texture().get_image()
	img.save_png(_out.path_join(nm + ".png"))
	print("[flak_shots] shot %s: %s live %s" % [nm, _m.summary() if _m != null else "-", str(_m.fx.live()) if _m != null and _m.fx != null else "-"])


func _hide_hud(n: Node) -> void:
	for c: Node in n.get_children():
		if c is CanvasLayer and not (c is JetHud):
			(c as CanvasLayer).visible = false
		elif not (c is CanvasLayer):
			_hide_hud(c)


func _run() -> void:
	Campaign.reset()
	_map = (load(MAP) as PackedScene).instantiate() as Node3D
	get_tree().root.add_child(_map)
	await get_tree().create_timer(8.0).timeout
	_p = _map.get_node("Player1") as Player
	RoundManager.stop()
	if _map is MapRoot and (_map as MapRoot).director != null:
		(_map as MapRoot).director.kill_all(true)
	for c: Node in get_tree().root.get_children():
		_hide_hud(c)
	var bc: Dictionary = GLData.table("jet")["bounds"]
	_c = Vector2(float(bc["center"][0]), float(bc["center"][1]))
	_hub = JetHub.find(get_tree())
	_af = _map.get_node_or_null("Gameplay/Ho229") as Ho229Airframe
	for zn: StringName in [&"GROUNDS", &"SCHNEISE", &"FLUGFELD", &"HALLE_EINS", &"HALLE_ZWEI"]:
		GameState.open_zone(zn)
	for pid: StringName in Ho229Airframe.PARTS:
		_af.install(pid, true)
	await _frames(5)
	var dc: DayCycle = DayCycle.of(_map)
	for hour: float in [12.0, 0.0]:
		if dc != null:
			dc.hold_hour(hour)
		if not await _board():
			print("[flak_shots] could not board")
			get_tree().quit(1)
			return
		var tag: String = "day" if hour == 12.0 else "night"
		_place(1020.0)
		await get_tree().create_timer(3.2).timeout
		for k: int in 3:
			await _wait_view(4.0)
			await _shoot("flak_%s_%d" % [tag, k])
			await get_tree().create_timer(0.6).timeout
		if _f != null and is_instance_valid(_f) and _f.phase != JetFlight.Phase.DONE:
			_f._finish(false)
		await _frames(5)
	print("[flak_shots] done")
	get_tree().quit()


func _board() -> bool:
	if _p.carry is Parachute:
		(_p.carry as Parachute).call(&"_land")
		await _frames(2)
	_hub.set_turnaround(_af, 0.0)
	_p.global_position = _af.global_position + _af.global_basis.x * -6.0 + Vector3.UP * 0.2
	await _frames(3)
	_af.interact(_p)
	await _frames(3)
	_f = _p.carry as JetFlight
	if _f == null:
		return false
	_f.demons_enabled = false
	_m = JetMods.find(_f, &"JetFlakMod") as JetFlakMod
	if _f.cam != null and not _f.cam.cockpit:
		_f.cam.toggle()
	return _m != null


func _place(r: float) -> void:
	var out: Vector3 = Vector3(sin(deg_to_rad(BEARING)), 0.0, -cos(deg_to_rad(BEARING)))
	var at: Vector3 = Vector3(_c.x, 0.0, _c.y) + out * r
	at.y = _f.ground_at(Vector3(at.x, 600.0, at.z)) + 300.0
	_f.phase = JetFlight.Phase.AIR
	_f.chocked = false
	_f.s.on_ground = false
	_f.s.pos = at
	_f.s.basis = Basis.looking_at(out, Vector3.UP)
	_f.s.gear_down = false
	_f.s.gear_pos = 0.0
	_f.s.flap_detent = 0
	_f.s.flap_pos = 0.0
	FlightModel.trim_level(_f.s, 95.0, _f.fm)
	_f.s.throttle = 0.7
	var n: float = _f.fm.idle_n + (1.0 - _f.fm.idle_n) * 0.7
	_f.s.eng_n = [n, n]
	_f.aim_dir = out
	_m.reset()
	_m.rng.seed = 375
	if _f.cam != null:
		_f.cam.call(&"snap")


## Where the live puffs are from the camera (in view or not, how far): the frames' check in words.
func _where() -> void:
	var cam: Camera3D = get_viewport().get_camera_3d()
	if cam == null or _m == null or _m.fx == null:
		print("[flak_shots] no camera or pool")
		return
	var seen: int = 0
	var live: int = 0
	var line: String = ""
	for c: Node in _m.fx.get_children():
		var mi: MeshInstance3D = c as MeshInstance3D
		if mi == null or not mi.visible or not (mi.mesh is QuadMesh):
			continue
		live += 1
		var p: Vector3 = mi.global_position
		var inv: bool = cam.is_position_in_frustum(p)
		if inv:
			seen += 1
		var lc: Vector3 = cam.global_transform.affine_inverse() * p
		line += " %s%s" % [str(lc.round()), "+" if inv else "-"]
	print("[flak_shots] cam %s fwd %s jet %s v %s | quads live %d in view %d (camera space, -z ahead):%s" % [str(cam.global_position.round()), str((-cam.global_basis.z).snapped(Vector3.ONE * 0.01)), str(_f.s.pos.round()), str(_f.s.velocity().round()), live, seen, line])


## Up to `seconds` for a burst in view under 350 m (they whip past in a second or two: the frame waits for one).
func _wait_view(seconds: float) -> void:
	var t0: int = Time.get_ticks_msec()
	while float(Time.get_ticks_msec() - t0) / 1000.0 < seconds:
		var cam: Camera3D = get_viewport().get_camera_3d()
		if cam != null and _m != null and _m.fx != null:
			for c: Node in _m.fx.get_children():
				var mi: MeshInstance3D = c as MeshInstance3D
				if mi != null and mi.visible and mi.mesh is QuadMesh and cam.is_position_in_frustum(mi.global_position) and cam.global_position.distance_to(mi.global_position) < 350.0:
					return
		await get_tree().process_frame

