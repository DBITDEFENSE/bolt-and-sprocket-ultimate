extends Node
## T-355: rendered proof of the shove and the body shield, off-screen: a lit test floor with a ledge over a pit, a real
## local Player driven through the input actions (shove = the `shove` action, fire = `fire`), Gänger on the floor.
## Four actions, each as a frame sheet from the first-person camera and from a second camera beside it:
##   shove (on the flat), ledge (a shove off the edge: the fall and the ragdoll), hold (the grab, the hold, M1911 fire
##   one-handed), throw (the shove key throws it into two zombies).
## godot --audio-driver Dummy --position -4000,-4000 --resolution 1280x720 --path . res://gravelight/tools_src/capture_melee.tscn -- --offscreen
## Sheets go to morning/screenshots/u25/after/melee/ (git-ignored).

const OUT: String = "res://morning/screenshots/u25/after/melee/"
const TILE: Vector2i = Vector2i(640, 360)
const FRAMES: int = 8

var _host: Node3D
var _p: Player
var _dir: Node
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


func _box(a: Vector3, b: Vector3, col: Color) -> void:
	var body: StaticBody3D = StaticBody3D.new()
	var cs: CollisionShape3D = CollisionShape3D.new()
	var bs: BoxShape3D = BoxShape3D.new()
	bs.size = (b - a).abs()
	cs.shape = bs
	body.add_child(cs)
	var mi: MeshInstance3D = MeshInstance3D.new()
	var bm: BoxMesh = BoxMesh.new()
	bm.size = bs.size
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = col
	mat.uv1_triplanar = true
	bm.material = mat
	mi.mesh = bm
	body.add_child(mi)
	_host.add_child(body)
	body.global_position = (a + b) * 0.5


func _zombie(at: Vector3, yaw: float, staggered: bool = false) -> Zombie:
	var sp: ZombieSpawn = ZombieSpawn.new()
	sp.kind = &"ground"
	_host.add_child(sp)
	var z: Zombie = Zombie.new()
	_host.add_child(z)
	z.activate({"enemy_id": "ganger", "tier": "walk", "health": 4000.0, "variant": "soldier"}, sp, null)
	z.global_position = at
	z.rotation.y = yaw
	z._react_clip = str(GLData.table("anim")["clips"]["react"]["stagger"])
	z._react_len = 600.0 if staggered else 2.0
	z._enter(Zombie.State.STAGGER)
	if not staggered:
		z._react_clip = ""
		z._enter(Zombie.State.CHASE)   # (a shove's target: on its feet, not grabbable)
	_dir.get("zs").append(z)
	return z


func _run() -> void:
	GameState.player_ids = [1]
	Economy.reset([1])
	GameState.phase = GameState.Phase.PLAYING
	GameState.god_mode = true
	RoundManager.current_round = 3
	_host = Node3D.new()
	add_child(_host)
	var env: WorldEnvironment = WorldEnvironment.new()
	var e: Environment = Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.55, 0.62, 0.7)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.7, 0.72, 0.75)
	e.ambient_light_energy = 0.8
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.environment = e
	_host.add_child(env)
	var sun: DirectionalLight3D = DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, 30, 0)
	sun.light_energy = 1.4
	sun.shadow_enabled = true
	_host.add_child(sun)
	# the floor (x -12..12, z -6..14), a pit beyond z = -6 (8 m down), a rail along the edge with a gap at x -1.5..1.5
	_box(Vector3(-12, -1, -6), Vector3(12, 0, 14), Color(0.42, 0.42, 0.4))
	_box(Vector3(-12, -9, -20), Vector3(12, -8, -6), Color(0.3, 0.32, 0.3))
	_box(Vector3(-12, 0, -6.05), Vector3(-1.5, 1.05, -5.95), Color(0.35, 0.25, 0.15))
	_box(Vector3(1.5, 0, -6.05), Vector3(12, 1.05, -5.95), Color(0.35, 0.25, 0.15))
	var gs: GDScript = GDScript.new()
	gs.source_code = "extends Node\nvar zs: Array = []\nfunc active_zombies() -> Array:\n\treturn zs.filter(func(z: Variant) -> bool: return is_instance_valid(z) and z.is_active())\nfunc free_count() -> int:\n\treturn 99\n"
	gs.reload()
	_dir = Node.new()
	_dir.set_script(gs)
	_dir.add_to_group(&"director")
	_host.add_child(_dir)
	_p = Player.new()
	_p.player_id = 1
	_host.add_child(_p)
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
		for i: int in mini(tiles.size(), 8):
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
	_place(Vector3(-6, 0.02, 6), 0.0)
	var z: Zombie = _zombie(Vector3(-6, 0, 4.8), PI)
	_side_cam(Vector3(-2.2, 1.6, 5.0), Vector3(-6, 1.0, 4.4))
	await _frames(10)
	await _snap()
	await _tap(&"shove")
	await _capture(FRAMES - 1, 5)
	var sk: Skeleton3D = z.skeleton()
	var hip: Vector3 = (sk.global_transform * sk.get_bone_global_pose(maxi(0, sk.find_bone("Hips")))).origin if sk != null else Vector3.INF
	print("[capmelee] shove: body at %s (from z 4.8), hips at %s, state %s, clip %s" % [z.global_position, hip, Zombie.State.keys()[z.state], z._react_clip])
	_sheet("shove")
	z.deactivate()


func _ledge() -> void:
	_place(Vector3(0, 0.02, -3.6), 0.0)
	var z: Zombie = _zombie(Vector3(0, 0, -4.9), PI)
	CloseQuarters._ledge_cache[CloseQuarters.map_json_name(GameState.map_id)] = []   # the floor's own pit (no rail in the gap)
	_side_cam(Vector3(5.5, 2.4, -4.5), Vector3(0, -0.5, -6.0))
	await _frames(10)
	await _snap()
	await _tap(&"shove")
	await _capture(FRAMES - 1, 7)
	_sheet("ledge")
	print("[capmelee] ledge: zombie state %s at y %.2f" % [Zombie.State.keys()[z.state], z.global_position.y])


func _hold_and_throw() -> void:
	_place(Vector3(6, 0.02, 8), 0.0)
	var z: Zombie = _zombie(Vector3(6.0, 0, 6.7), PI, true)
	z.director = _dir
	var a: Zombie = _zombie(Vector3(5.8, 0, 4.4), PI, true)
	var b: Zombie = _zombie(Vector3(6.3, 0, 3.6), PI, true)
	_side_cam(Vector3(10.0, 1.8, 7.0), Vector3(6, 1.0, 5.5))
	await _frames(10)
	await _snap()
	await _tap(&"shove")   # the grab
	await _frames(12)
	await _snap()
	await _capture(2, 8)
	Input.action_press(&"fire")   # the M1911, one-handed
	await _frames(3)
	await _snap()
	Input.action_release(&"fire")
	await _frames(6)
	await _snap()
	await _frames(10)
	Input.action_press(&"fire")
	await _frames(3)
	await _snap()
	Input.action_release(&"fire")
	await _frames(8)
	await _snap()
	_sheet("hold")
	print("[capmelee] hold: state %s, carry limit %s, gun %s, held %.2f m" % [Zombie.State.keys()[z.state], _p.weapons.carry_limited,
		_p.weapons.current().id if _p.weapons.current() != null else "-", z.global_position.distance_to(_p.global_position)])
	await _snap()
	await _tap(&"shove")   # the throw
	await _capture(FRAMES - 1, 5)
	_sheet("throw")
	print("[capmelee] throw: a %s, b %s" % [Zombie.State.keys()[a.state], Zombie.State.keys()[b.state]])
