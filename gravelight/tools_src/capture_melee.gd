extends Node
## T-355: rendered proof of the shove and the body shield, off-screen, in the Gun Feel Gym (T-357's test_gym): the
## map's own local Player driven through the input actions (shove = the `shove` action, fire = `fire`) and the gym's
## dummies. Four actions, each a frame sheet from the first-person camera and from a second camera beside it:
##   shove (the idle dummy, Zombie.hold_still), ledge (a dummy shoved into the pit: the fall and the ragdoll), hold (the
##   staggered dummy grabbed and held, M1911 shots past it), throw (the shove key throws it into the idle dummy).
## godot --audio-driver Dummy --position -4000,-4000 --resolution 1280x720 --path . res://gravelight/tools_src/capture_melee.tscn -- --offscreen
## Sheets go to morning/screenshots/u25/after/melee/ (git-ignored).

const OUT: String = "res://morning/screenshots/u25/after/melee/"
const GYM: String = "res://gravelight/maps/test_gym/test_gym.tscn"
const TILE: Vector2i = Vector2i(640, 360)
const FRAMES: int = 8

var _map: Node3D
var _g: GymDummies
var _p: Player
var _tp: SubViewport
var _tp_cam: Camera3D
var _fp_tiles: Array[Image] = []
var _tp_tiles: Array[Image] = []


func _ready() -> void:
	ProfileSave.path = "user://_qa_profile_capmelee.json"
	ProfileSave.profile = ProfileSave.new_profile()
	GLSettings.values["gore"] = "full"
	GLSettings.values["body_shield"] = "on"
	GLSettings.apply_input_defaults(GLData.table("input_defaults"))   # (the data's keys; never the owner's own binds)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	_run.call_deferred()


func _process(_d: float) -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE   # never capture the owner's mouse


func _frames(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


func _run() -> void:
	_map = (load(GYM) as PackedScene).instantiate() as Node3D
	get_tree().root.add_child(_map)
	get_tree().current_scene = _map
	GameState.god_mode = true
	for i: int in 900:
		await get_tree().physics_frame
		_g = get_tree().get_first_node_in_group(GymDummies.GROUP) as GymDummies
		if _g != null and not _g.is_pending() and _g.dummy("idle") != null and _g.dummy("idle").hold_still and _g.dummy("free1") != null \
				and _g.dummy("free1").state == Zombie.State.CHASE:
			break
	_p = (_map as MapRoot).player
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_tp = SubViewport.new()
	_tp.size = TILE * 2
	_tp.world_3d = get_viewport().world_3d
	_tp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(_tp)
	_tp_cam = Camera3D.new()
	_tp_cam.fov = 60.0
	_tp.add_child(_tp_cam)
	_tp_cam.current = true
	await _frames(20)
	await _shove()
	await _ledge()
	await _hold_and_throw()
	print("[capmelee] DONE")
	get_tree().quit(0)


func _place(pos: Vector3, yaw: float) -> void:
	_p.global_position = pos
	_p.rotation.y = yaw
	_p.velocity = Vector3.ZERO
	CloseQuarters.state_of(_p).shove_at = -1000.0
	CloseQuarters.state_of(_p).grab_at = -1000.0


func _side_cam(at: Vector3, look: Vector3) -> void:
	_tp_cam.global_position = at
	_tp_cam.look_at(look, Vector3.UP)


func _snap() -> void:
	await RenderingServer.frame_post_draw
	var fp: Image = get_viewport().get_texture().get_image()
	fp.resize(TILE.x, TILE.y, Image.INTERPOLATE_BILINEAR)
	_fp_tiles.append(fp)
	var tp: Image = _tp.get_texture().get_image()
	tp.resize(TILE.x, TILE.y, Image.INTERPOLATE_BILINEAR)
	_tp_tiles.append(tp)


func _sheet(name: String) -> void:
	for pair: Array in [["fp", _fp_tiles], ["tp", _tp_tiles]]:
		var tiles: Array = pair[1]
		var sheet: Image = Image.create(TILE.x * 4, TILE.y * 2, false, Image.FORMAT_RGB8)
		for i: int in mini(tiles.size(), FRAMES):
			var t: Image = tiles[i]
			t.convert(Image.FORMAT_RGB8)
			sheet.blit_rect(t, Rect2i(Vector2i.ZERO, TILE), Vector2i((i % 4) * TILE.x, (i / 4) * TILE.y))
		sheet.save_png(OUT + "%s_%s.png" % [name, pair[0]])
	_fp_tiles.clear()
	_tp_tiles.clear()
	print("[capmelee] wrote %s" % name)


func _tap(action: StringName) -> void:
	Input.action_press(action)
	await _frames(2)
	Input.action_release(action)


func _capture(n: int, every: int) -> void:
	for i: int in n:
		await _snap()
		await _frames(every)


func _shove() -> void:
	var z: Zombie = _g.dummy("idle")
	var at: Vector3 = z.global_position
	z.rotation.y = PI
	_place(at + Vector3(0, 0.05, 1.3), 0.0)
	_side_cam(at + Vector3(3.8, 1.6, 0.2), at + Vector3(0, 1.0, -0.6))
	await _frames(10)
	await _snap()
	await _tap(&"shove")
	await _capture(FRAMES - 1, 5)
	print("[capmelee] shove: moved %.2f m, state %s, clip %s" % [Vector2(z.global_position.x - at.x, z.global_position.z - at.z).length(), Zombie.State.keys()[z.state], z._react_clip])
	_sheet("shove")


func _ledge() -> void:
	var pit: Dictionary = (GLData.load_json("res://data/gravelight/test_gym.json") as Dictionary)["pit"]
	var edge_z: float = float(pit["z1"])
	var mid_x: float = (float(pit["x0"]) + float(pit["x1"])) * 0.5
	var z: Zombie = _g.dummy("free1")
	z.hold_still = true
	z.global_position = Vector3(mid_x, 0.05, edge_z + 0.6)
	z.rotation.y = PI
	_place(Vector3(mid_x, 0.05, edge_z + 1.9), 0.0)
	_side_cam(Vector3(mid_x + 5.5, 2.4, edge_z + 1.0), Vector3(mid_x, -1.5, edge_z - 1.5))
	await _frames(10)
	await _snap()
	await _tap(&"shove")
	await _capture(FRAMES - 1, 7)
	_sheet("ledge")
	print("[capmelee] ledge: zombie state %s at y %.2f" % [Zombie.State.keys()[z.state], z.global_position.y])


func _hold_and_throw() -> void:
	var z: Zombie = _g.dummy("stagger")
	var idle: Zombie = _g.dummy("idle")
	var at: Vector3 = z.global_position
	_place(at + Vector3(0, 0.05, 1.3), 0.0)
	idle.global_position = at + Vector3(0.2, 0, -2.4)
	idle.rotation.y = PI
	_side_cam(at + Vector3(4.0, 1.8, 0.4), at + Vector3(0, 1.0, -0.8))
	await _frames(6)
	await _snap()
	for i: int in 120:   # the gym keeps it staggered: press when it is
		if z.state == Zombie.State.STAGGER:
			break
		await get_tree().physics_frame
	await _tap(&"shove")   # the grab
	await _frames(12)
	await _snap()
	await _capture(2, 8)
	for k: int in 2:
		Input.action_press(&"fire")   # the M1911, one-handed
		await _frames(3)
		await _snap()
		Input.action_release(&"fire")
		await _frames(10)
		await _snap()
	_sheet("hold")
	print("[capmelee] hold: state %s, carry limit %s, gun %s, held %.2f m" % [Zombie.State.keys()[z.state], _p.weapons.carry_limited,
		_p.weapons.current().id if _p.weapons.current() != null else "-", z.global_position.distance_to(_p.global_position)])
	await _snap()
	await _tap(&"shove")   # the throw
	await _capture(FRAMES - 1, 5)
	_sheet("throw")
	print("[capmelee] throw: idle %s" % Zombie.State.keys()[idle.state])
