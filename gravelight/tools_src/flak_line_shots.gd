extends Node
## UPDATE 29 (T-394): the flak emplacement's look on real Map 0, from a camera of the tool's own (no window on the
## owner's screen: WSL + Xvfb only, tools/wsl_godot.sh, under the shared render lock):
##   1_unbought_day      the Inn's emplacement for sale: the tarpaulin, the ring, the crates, the price board
##   2_bought_day        crewed: the gun at rest, the two crew, the work lamp
##   3_bought_day_side   the crew and the gun from the side
##   4_bought_night      midnight: the shaded work lamp
##   5_firing_night      the airship called: barrels on it, shells in the air (the tool lights the muzzle flash for the frame)
##   6_air_day, 6b_air_day_zoom, 6_air_day_unbought, 7_air_night   from 300 m up, 360 m away, drawn the way the map
##                       is drawn for the jet (the tool's camera joins the group flight_camera; not the cockpit)
##   8_bought_day_place, 8b_bought_day_place_other   round 2, only when named in --only: from some 26 m away and
##                       8 to 9 m up, from two sides: where it stands (the airfield's: the hangar, the fence, the apron)
##   tools/wsl_godot.sh --res=1280x720 --path . res://gravelight/tools_src/flak_line_shots.tscn -- --out=<dir>
##       [--spot=inn|airfield|east] [--only=<frame names>]
## Headless it only walks the steps and prints what each frame would hold.

const MAP: String = "res://gravelight/maps/map00_crossroads/map00.tscn"

var _out: String = "user://flak_line_shots"
var _map: Node3D
var _cam: Camera3D
var _g: FlakEmplacement
var _only: PackedStringArray = []   # --only=<frame names>: just these
var _spot: String = "inn"           # --spot=<emplacement id>


func _ready() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.substr(6)
		elif a.begins_with("--only="):
			_only = a.substr(7).split(",")
		elif a.begins_with("--spot="):
			_spot = a.substr(7)
	if not _out.is_absolute_path():
		_out = ProjectSettings.globalize_path(_out)
	DirAccess.make_dir_recursive_absolute(_out)
	ProfileSave.path = "user://_qa_flak_line_shots_profile.json"
	ProfileSave.profile = ProfileSave.new_profile()
	GameState.god_mode = true
	GameState.bot_count = 0
	_run.call_deferred()


func _process(_delta: float) -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if _cam != null and is_instance_valid(_cam) and not _cam.current:
		_cam.make_current()


func _frames(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


func _hide_hud(n: Node) -> void:
	for c: Node in n.get_children():
		if c is CanvasLayer:
			(c as CanvasLayer).visible = false
		else:
			_hide_hud(c)


func _view(from: Vector3, at: Vector3, fov: float = 62.0) -> void:
	_cam.fov = fov
	_cam.global_position = from
	_cam.look_at(at, Vector3.UP)
	await _frames(4)


func _want(nm: String) -> bool:
	return _only.is_empty() or _only.has(nm)


## The tool's camera as a flight camera (FlightView draws the map for the air while the current camera is in the
## group `flight_camera`) or a ground one.
func _air(on: bool) -> void:
	if on:
		_cam.add_to_group(&"flight_camera")
	else:
		_cam.remove_from_group(&"flight_camera")
	await _frames(30)


func _shoot(nm: String) -> void:
	if not _want(nm):
		return
	var m: FlakEmplacementModel = _g.model
	print("[flak_line_shots] %s: bought %s, tarpaulin %s, gun %s, lamp %s, shots %d, camera %s, %.0f m from it, in view %s" % [nm, str(_g.bought),
		str((m.get_node("Tarpaulin") as Node3D).visible), str((m.get_node("Traverse") as Node3D).visible), str((m.get_node("WorkLamp") as Node3D).visible), _g.shots,
		str(_cam.global_position.round()), _cam.global_position.distance_to(_g.global_position), str(_cam.is_position_in_frustum(_g.global_position + Vector3.UP))])
	if DisplayServer.get_name() == "headless":
		return
	for i: int in 3:
		await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(_out.path_join(nm + ".png"))


func _run() -> void:
	Campaign.reset()
	_map = (load(MAP) as PackedScene).instantiate() as Node3D
	get_tree().root.add_child(_map)
	get_tree().current_scene = _map
	await get_tree().create_timer(8.0).timeout
	RoundManager.stop()
	var op: InnOpening = _map.find_child("InnOpening", true, false) as InnOpening
	if op != null:
		op.cancel()
	if _map is MapRoot and (_map as MapRoot).director != null:
		(_map as MapRoot).director.kill_all(true)
	for zn: StringName in [&"GROUNDS", &"SCHNEISE", &"FLUGFELD", &"HALLE_EINS", &"HALLE_ZWEI"]:
		GameState.open_zone(zn)
	var fl: FlakLine = FlakLine.find(get_tree())
	_g = fl.gun_by_id(_spot) if fl != null else null
	if _g == null:
		print("[flak_line_shots] no flak line on the map")
		get_tree().quit(1)
		return
	var p: Player = _map.get_node_or_null("Player1") as Player
	if p != null:   # out of the frame, behind the camera's usual place
		p.global_position = _g.global_position + _g.front() * 30.0
	_cam = Camera3D.new()
	_cam.far = 4000.0
	add_child(_cam)
	_cam.make_current()
	for c: Node in get_tree().root.get_children():
		_hide_hud(c)
	var dc: DayCycle = DayCycle.of(_map)
	var c0: Vector3 = _g.global_position
	var front: Vector3 = _g.front()
	var side: Vector3 = front.cross(Vector3.UP).normalized()
	var near: Vector3 = c0 + front * 8.0 + side * 3.2 + Vector3.UP * 1.75
	var air: Vector3 = c0 + front * 120.0 - side * 160.0 + Vector3.UP * 300.0
	if dc != null:
		dc.hold_hour(12.0)
	await _frames(20)
	await _view(near, c0 + Vector3.UP * 1.1)
	await _shoot("1_unbought_day")
	if _want("6_air_day_unbought"):
		await _air(true)
		await _view(air, c0, 75.0)
		await _shoot("6_air_day_unbought")
		await _air(false)
	_g.buy(0)
	await _frames(30)
	await _view(near, c0 + Vector3.UP * 1.1)
	await _shoot("2_bought_day")
	await _view(c0 + side * 5.6 + front * 1.0 + Vector3.UP * 1.9, c0 + Vector3.UP * 1.35)
	await _shoot("3_bought_day_side")
	await _view(c0 - side * 5.2 - front * 2.4 + Vector3.UP * 2.3, c0 + Vector3.UP * 1.3)
	await _shoot("3b_bought_day_other_side")
	if _want("8_bought_day_place") and not _only.is_empty():
		await _view(c0 + front * 22.0 + side * 13.0 + Vector3.UP * 9.0, c0 + Vector3.UP * 1.0, 70.0)
		await _shoot("8_bought_day_place")
		await _view(c0 - front * 6.0 - side * 24.0 + Vector3.UP * 8.0, c0 + Vector3.UP * 1.0, 70.0)
		await _shoot("8b_bought_day_place_other")
	if _want("6_air_day") or _want("6b_air_day_zoom"):
		await _air(true)
		await _view(air, c0, 75.0)
		await _shoot("6_air_day")
		await _view(air, c0, 22.0)
		await _shoot("6b_air_day_zoom")
		await _air(false)
	if _want("7_air_night") or _want("4_bought_night") or _want("5_firing_night"):
		if dc != null:
			dc.hold_hour(0.0)
		await _frames(40)
		if _want("7_air_night"):
			await _air(true)
			await _view(air, c0, 75.0)
			await _shoot("7_air_night")
			await _air(false)
		await _view(near, c0 + Vector3.UP * 1.1)
		await _shoot("4_bought_night")
	if _want("5_firing_night"):
		TotenvogelEncounter.dev_start(get_tree())
		await _view(c0 + side * 4.6 + front * 3.4 + Vector3.UP * 1.5, c0 + Vector3.UP * 2.6, 78.0)
		var t0: int = Time.get_ticks_msec()
		while float(Time.get_ticks_msec() - t0) / 1000.0 < 90.0 and (_g.shots < 6 or _g.get("_s_live") == 0):
			await get_tree().process_frame
		for c2: Node in get_tree().root.get_children():
			_hide_hud(c2)
		_g.model.flash(1)
		await _shoot("5_firing_night")
	print("[flak_line_shots] done")
	get_tree().quit()
