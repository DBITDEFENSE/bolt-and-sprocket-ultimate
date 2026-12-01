extends Node
## T-354: frame sheets of the brass, rendered (run off-screen, silent; see docs/u25/WORKER_RULES.md):
##   godot --audio-driver Dummy --position -4000,-4000 --resolution 1280x720 --fixed-fps 60 --path .
##         res://gravelight/tools_src/clip_brass.tscn -- --offscreen --sheet=thompson_fp --out=<abs dir>
## One sheet per run; --fixed-fps 30 / 60 / 144 renders the same sheet at that rate (the frames are taken at the same
## SECONDS after the shot, so the three rates can be laid side by side). Sheets: thompson_fp (the gun's own view of a
## burst), thompson_3p (a camera at the player's right shoulder), garand_clip (the last round: case, clip, ping),
## shotgun (the pump and the hull), ledge (brass thrown out over the pit), floor (cases lying, a low camera at 4 s).
## Writes <out>/<sheet>_<fps>fps_<ms>.png and prints "[brass-clip] ..." lines.

const MAP: String = "res://gravelight/maps/test_gym/test_gym.tscn"
const SHEETS: Dictionary = {
	"thompson_fp": {"weapon": "thompson", "fire_at": 0.3, "fire_for": 0.22, "cam": "fp", "times": [0.35, 0.45, 0.6, 0.85, 1.3, 2.5, 5.0], "pos": [4.0, 0.05, 36.0], "yaw": 0.0},
	"thompson_3p": {"weapon": "thompson", "fire_at": 0.3, "fire_for": 0.22, "cam": "shoulder", "times": [0.34, 0.42, 0.55, 0.8, 1.2, 2.5, 5.0], "pos": [4.0, 0.05, 36.0], "yaw": 0.0},
	"garand_clip": {"weapon": "m1_garand", "mag": 1, "fire_at": 0.3, "fire_for": 0.06, "cam": "track", "times": [0.34, 0.42, 0.55, 0.8, 1.2, 2.5, 5.0], "pos": [4.0, 0.05, 36.0], "yaw": 0.0},
	"shotgun": {"weapon": "trench_gun", "fire_at": 0.3, "fire_for": 0.06, "cam": "track", "times": [0.4, 0.7, 0.9, 1.0, 1.3, 2.0, 5.0], "pos": [4.0, 0.05, 36.0], "yaw": 0.0},
	"ledge": {"weapon": "thompson", "fire_at": 0.3, "fire_for": 0.3, "cam": "track", "times": [0.4, 0.55, 0.7, 1.0, 1.6, 3.0, 6.0], "pos": [35.4, 0.05, 11.0], "yaw": 0.0},
	"floor": {"weapon": "mg42", "fire_at": 0.3, "fire_for": 0.8, "cam": "track", "times": [1.5, 2.5, 3.5, 5.0, 7.0, 9.0, 10.5], "pos": [4.0, 0.05, 36.0], "yaw": 0.0},
}
const CAM_FP: Vector3 = Vector3.ZERO

var _map: Node3D
var _p: Player
var _sheet: String = "thompson_fp"
var _out: String = "user://brass_clip"
var _cfg: Dictionary
var _t: float = 0.0
var _boot: int = 0
var _next: int = 0
var _fired: bool = false
var _released: bool = false
var _obs: Camera3D
var _busy: bool = false
var _fps: int = 60   # the --fixed-fps of this run (it is only the file name's label)


func _ready() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--sheet="):
			_sheet = a.substr(8)
		elif a.begins_with("--out="):
			_out = a.substr(6)
		elif a.begins_with("--fps="):
			_fps = int(a.substr(6))
	_cfg = SHEETS[_sheet]
	DirAccess.make_dir_recursive_absolute(_out)
	ProfileSave.path = "user://_qa_profile.json"
	ProfileSave.profile = ProfileSave.new_profile()
	GLSettings.values["bots"] = 0
	GLSettings.values["fov"] = 80.0
	GLSettings.values["vfx_quality"] = "high"
	GameState.god_mode = true
	_map = (load(MAP) as PackedScene).instantiate() as Node3D
	get_tree().root.add_child.call_deferred(_map)


func _process(delta: float) -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if _map == null or not _map.is_inside_tree():
		return
	_boot += 1
	if _p == null:
		if _boot < 40:
			return
		_setup()
		return
	if _busy:
		return
	_t += delta
	if not _fired and _t >= float(_cfg["fire_at"]):
		_fired = true
		Input.action_press(&"fire")
	if _fired and not _released and _t >= float(_cfg["fire_at"]) + float(_cfg["fire_for"]):
		_released = true
		Input.action_release(&"fire")
	var times: Array = _cfg["times"]
	if _next < times.size() and _t >= float(times[_next]):
		_shoot(float(times[_next]))
		_next += 1
	elif _next >= times.size():
		print("[brass-clip] DONE %s at %d fps" % [_sheet, _fps])
		get_tree().quit(0)


func _setup() -> void:
	_p = _map.get_node("Player1") as Player
	RoundManager.stop()
	GameState.phase = GameState.Phase.PLAYING
	_p.set_process_unhandled_input(false)
	var pos: Array = _cfg["pos"]
	_p.global_position = Vector3(float(pos[0]), float(pos[1]), float(pos[2]))
	_p.velocity = Vector3.ZERO
	_p.rotation.y = deg_to_rad(float(_cfg["yaw"]))
	var h: WeaponHolder = _p.weapons
	h.give_weapon(StringName(str(_cfg["weapon"])))
	h.current_index = h.slots.find(h.find_weapon(StringName(str(_cfg["weapon"]))))
	h.call("_rebuild_gun")
	h.set("_swap_t", 0.0)
	var w: WeaponInstance = h.current()
	w.refill()
	if _cfg.has("mag"):
		w.mag = int(_cfg["mag"])
	if str(_cfg["pos"]) != str(SHEETS["ledge"]["pos"]):
		var t10: Node3D = _map.find_child("Target_10", true, false) as Node3D
		var tp: Vector3 = t10.global_position + Vector3(0, 0.95, 0)
		var eye: Vector3 = _p.camera.global_position
		_p.rotation.y = atan2(-(tp.x - eye.x), -(tp.z - eye.z))
		_p.set("_pitch", atan2(tp.y - eye.y, Vector2(tp.x - eye.x, tp.z - eye.z).length()))
	_obs = Camera3D.new()
	_obs.fov = 60.0
	_map.add_child(_obs)
	_t = 0.0
	print("[brass-clip] sheet %s at %d fps" % [_sheet, _fps])


## The observer camera for this sheet, placed from the player's current pose.
func _place_cam() -> void:
	var cam: String = str(_cfg["cam"])
	var b: Basis = _p.global_basis
	var foot: Vector3 = _p.global_position
	match cam:
		"fp":
			_p.camera.make_current()
		"shoulder":
			_obs.global_position = foot + b.x * 0.75 + b.y * 1.55 + b.z * 0.55
			_obs.look_at(foot + b.x * 0.15 + b.y * 1.2 - b.z * 0.7, Vector3.UP)
			_obs.make_current()
		"track":
			# a camera about a metre from the live casings' centre (the whole point of the sheet is to see them)
			var centre: Vector3 = foot
			var n: int = 0
			var sum: Vector3 = Vector3.ZERO
			for s: int in Effects.casings.live_slots():
				sum += Effects.casings.case_info(s)["p"] as Vector3
				n += 1
			if n > 0:
				centre = sum / float(n)
			_obs.global_position = centre + b.z * 0.9 + b.y * 0.55 - b.x * 0.55
			_obs.look_at(centre, Vector3.UP)
			_obs.make_current()


func _shoot(at: float) -> void:
	_busy = true
	_place_cam()
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var img: Image = get_viewport().get_texture().get_image()
	var path: String = "%s/%s_%dfps_%04d.png" % [_out, _sheet, _fps, int(at * 1000.0)]
	img.save_png(path)
	print("[brass-clip] %s live=%d lying=%d" % [path.get_file(), Effects.casings.live_count(), Effects.casings.lying_count()])
	_busy = false
