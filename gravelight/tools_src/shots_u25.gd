extends Node
## T-357 (UPDATE 25 section 8): rendered captures of the tuning panel (every tab, with a changed value, a layer off and
## the JSON box filled) and a tour of the Gun Feel Gym (each station). Off-screen and silent only (a tools_src scene):
##   godot --audio-driver Dummy --position -4000,-4000 --resolution 1280x720 --path . res://gravelight/tools_src/shots_u25.tscn -- --offscreen --part=panel
##   --part=panel|gym|all   --out=<folder> (default morning/screenshots/u25/after/<part>)   --weapon=<id> (default thompson)
## Files: panel_<WxH>_<tab>.png, gym_<WxH>_<station>.png

const MAP: String = "res://gravelight/maps/test_gym/test_gym.tscn"
const SETTLE_S: float = 4.0
const SHOT_WAIT_S: float = 0.7
## [name, [x, y, z], yaw_deg, pitch_deg]; or [name, [x, y, z], [look x, y, z]] for a free camera
const TOUR: Array = [
	["spawn", [8.0, 0.0, 29.5], 20.0, -4.0],
	["corridor", [1.2, 0.0, 2.5], -90.0, 0.0],
	["kerbs", [20.5, 0.0, 3.6], 180.0, -12.0],
	["stairs", [33.2, 0.0, 3.2], 180.0, -2.0],
	["open_room", [14.5, 0.0, 30.0], -52.0, -3.0],
	["dummies", [23.0, 0.0, 20.5], 180.0, -4.0],
	["wallrun", [9.0, 0.0, 14.0], 90.0, -6.0],
	["ledge", [45.0, 0.0, 3.0], 180.0, -30.0],
	["pit", [45.0, 5.8, 3.4], [45.0, -7.0, 12.0]],
	["low_walls", [44.0, 0.0, 24.0], 0.0, -6.0],
	["pads", [44.0, 0.0, 30.5], 0.0, -24.0],
	["snow", [61.7, 0.0, 17.0], 0.0, -20.0],
	["lane", [4.0, 0.0, 36.0], -90.0, 0.0],
	["wall_buys", [44.0, 2.6, 24.0], [56.0, 2.4, 15.0]],
	["perks", [44.0, 0.0, 3.8], 0.0, 6.0],
	["wide_west", [1.5, 6.0, 38.5], [36.0, 0.0, 16.0]],
	["wide_east", [54.0, 6.0, 31.0], [24.0, 0.0, 14.0]],
]

var _map: Node3D
var _p: Player
var _part: String = "all"
var _out_dir: String = ""
var _weapon: StringName = &"thompson"
var _cam: Camera3D


func _ready() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--part="):
			_part = a.substr(7)
		elif a.begins_with("--out="):
			_out_dir = a.substr(6)
		elif a.begins_with("--weapon="):
			_weapon = StringName(a.substr(9))
	ProfileSave.path = "user://_qa_profile.json"
	ProfileSave.profile = ProfileSave.new_profile()
	GLSettings.values["bots"] = 0
	GameState.god_mode = true
	DevLauncher.used = true
	_map = (load(MAP) as PackedScene).instantiate() as Node3D
	get_tree().root.add_child.call_deferred(_map)
	_run.call_deferred()


func _process(_d: float) -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE   # never capture the owner's mouse


func _wait(s: float) -> void:
	await get_tree().create_timer(s).timeout


func _dir(part: String) -> String:
	var d: String = _out_dir if _out_dir != "" else ProjectSettings.globalize_path("res://morning/screenshots/u25/after/" + part)
	DirAccess.make_dir_recursive_absolute(d)
	return d


func _shot(part: String, name_: String) -> void:
	await RenderingServer.frame_post_draw
	var img: Image = get_viewport().get_texture().get_image()
	var path: String = "%s/%s_%dx%d_%s.png" % [_dir(part), part, img.get_width(), img.get_height(), name_]
	img.save_png(path)
	print("[shots_u25] %s  (%dx%d)" % [path, img.get_width(), img.get_height()])


func _run() -> void:
	await _wait(SETTLE_S)
	_p = _map.get_node("Player1") as Player
	RoundManager.stop()
	GameState.phase = GameState.Phase.PLAYING
	_p.set_process_unhandled_input(false)
	if _part in ["panel", "all"]:
		await _panel_shots()
	if _part in ["gym", "all"]:
		await _gym_tour()
	print("[shots_u25] done")
	get_tree().quit()


func _place(pos: Vector3, yaw_deg: float, pitch_deg: float) -> void:
	_p.global_position = pos
	_p.velocity = Vector3.ZERO
	_p.rotation.y = deg_to_rad(yaw_deg)
	_p.set("_pitch", deg_to_rad(pitch_deg))


func _panel_shots() -> void:
	_place(Vector3(14.0, 0.05, 22.0), -75.0, -4.0)
	_p.weapons.give_weapon(_weapon)
	_p.weapons.current().refill()
	await _wait(1.0)
	var panel: TuningPanel = get_tree().get_first_node_in_group(TuningPanel.GROUP) as TuningPanel
	if panel == null or not panel.open():
		print("[shots_u25] the panel did not open")
		return
	panel.build_now()
	# a changed value, a layer off, a saved-looking state: so the marks and the title show
	var sl: HSlider = panel.slider_for("player.walk_speed")
	if sl != null:
		sl.value = 5.6
	panel.set_layer_on("bob", false)
	GLFeel.set_ab("classic", "heavy")
	await _wait(1.0)
	for tab: String in panel.tabs():
		panel.show_tab(tab)
		if tab == TuningPanel.TAB_PRESETS:
			panel.copy_json()
		await _wait(SHOT_WAIT_S)
		await _shot("panel", tab)
	# the weapon tab scrolled to its recoil block
	panel.show_tab(TuningPanel.TAB_WEAPON)
	var scroll: ScrollContainer = panel.find_child("*", true, false) as ScrollContainer if false else null
	for n: Node in panel.find_children("*", "ScrollContainer", true, false):
		scroll = n as ScrollContainer
	if scroll != null:
		await _wait(1.0)
		scroll.scroll_vertical = 100000   # clamped to the end: the recoil block is the last group
		await _wait(1.0)
		await _shot("panel", "weapon_recoil")
	panel.close()
	GLFeel.reset()


func _gym_tour() -> void:
	for n: Node in get_tree().root.find_children("*", "CanvasLayer", true, false):   # the HUD, the subtitles, the tags: a clean view
		if not (n is TuningPanel):
			(n as CanvasLayer).visible = false
	_cam = Camera3D.new()
	_cam.name = "TourCam"
	_cam.fov = 80.0
	_map.add_child(_cam)
	_p.weapons.give_weapon(&"m1911")
	for row: Variant in TOUR:
		var r: Array = row
		var pos: Array = r[1]
		if r[2] is Array:
			var look: Array = r[2]
			_cam.global_position = Vector3(float(pos[0]), float(pos[1]), float(pos[2]))
			_cam.look_at(Vector3(float(look[0]), float(look[1]), float(look[2])), Vector3.UP)
			_cam.make_current()
		else:
			_place(Vector3(float(pos[0]), float(pos[1]) + 0.05, float(pos[2])), float(r[2]), float(r[3]))
			_p.camera.make_current()
		await _wait(SHOT_WAIT_S)
		await _shot("gym", str(r[0]))
	_p.camera.make_current()
