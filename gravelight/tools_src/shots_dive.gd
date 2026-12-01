extends Node3D
## T-351 / T-352 rendered proof (UPDATE 25): the real local Player on a grey checker arena, driven through its
## input actions, photographed at fixed times whatever the frame rate (Engine.max_fps = --fps=N, smooth motion on):
##   dive_fp_*     sprint + prone: the dive in first person (take-off, flight, belly landing, get-up)
##   dive_tp_*     the same dive seen from the side on a teammate's puppet (RemoteBody fed NetMatch.local_flags)
##   dip_*         a drop off a 1.5 m block: the landing dip (caption: the dip in cm)
##   recoil_*      a full Thompson magazine at a marked wall, then the recovery (caption: aim offset in deg)
##   gym_dive_fp_* / gym_dive_tp_*  (--gym) the dive on the Gun Feel Gym (T-357's test_gym): a run-up at the ledge over
##                 the 7 m pit, a dive off it (fall damage in the caption), first person and from the side
##   vm_<pose>_f<FOV>  the viewmodel at FOV 65 / 80 / 110: standing at a wall, leaning at a wall, prone at a
##                 wall, crouched at a wall, mid-dive (does the gun poke through or stretch?)
## Usage (off-screen, silent; a tools_src scene is forced windowed at -4000,-4000):
##   "$GODOT_W" --audio-driver Dummy --position -4000,-4000 --resolution 1280x720 --path . \
##       res://gravelight/tools_src/shots_dive.tscn -- --offscreen --fps=60 --feel=heavy --out=<abs dir> [--only=dive,dip,recoil,vm]
## Prints "[shots-dive] saved <file>" and "[shots-dive] DONE".

const SAMPLES_DIVE: Array = [0.0, 0.08, 0.16, 0.24, 0.32, 0.40, 0.48, 0.56, 0.64, 0.8, 1.0, 1.3]
const SAMPLES_DIP: Array = [0.0, 0.03, 0.06, 0.1, 0.15, 0.2, 0.3, 0.45]
const SAMPLES_RECOIL: Array = [0.0, 0.5, 1.0, 1.5, 2.2, 2.6, 3.0, 3.6, 4.4]

var _p: Player
var _rb: RemoteBody
var _tp: Camera3D
var _cap: Label
var _out: String = ""
var _fps: int = 60
var _only: PackedStringArray = ["dive", "dip", "recoil", "vm"]
var _checker: StandardMaterial3D
var _gym: bool = false
var _game_t: float = 0.0   # game seconds (physics ticks): the sheets sample game time, so a slow frame (a PNG save, a heavy map) cannot skew them
const GYM_SCENE: String = "res://gravelight/maps/test_gym/test_gym.tscn"
const GYM_DIVE_POS: Vector3 = Vector3(20.0, 0.05, 12.5)   # play_u25's "dive" spot: a 16 m run-up at the pit (facing +x)
const GYM_DIVE_YAW: float = -90.0
const EDGE_PROBE_M: float = 2.2                          # dive when the floor ends this far ahead


func _ready() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--fps="):
			_fps = int(a.trim_prefix("--fps="))
		elif a.begins_with("--out="):
			_out = a.trim_prefix("--out=")
		elif a == "--gym":
			_gym = true
		elif a.begins_with("--only="):
			_only = a.trim_prefix("--only=").split(",")
	if _out == "":
		_out = ProjectSettings.globalize_path("res://morning/screenshots/u25/after/controller")
	DirAccess.make_dir_recursive_absolute(_out)
	ProfileSave.path = "user://_qa_profile.json"
	ProfileSave.profile = ProfileSave.new_profile()
	GLSettings.values["bots"] = 0
	GLSettings.values["sprint_mode"] = "hold"
	GLSettings.values["prone_enabled"] = true
	GLSettings.values["smooth_motion"] = true
	GLSettings.values["screen_shake"] = 1.0
	GLSettings.values["fov"] = 80.0
	GameState.god_mode = true
	GameState.player_ids = [1]
	GLSettings.apply_bindings()
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = _fps
	_run.call_deferred()


func _process(_d: float) -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE   # never grab the owner's mouse


func _ticks(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


func _physics_process(delta: float) -> void:
	_game_t += delta
	if _p != null and _rb != null:
		_rb.global_position = _p.global_position
		_rb.rotation.y = _p.rotation.y
		_rb.update_pose(delta, _p.horizontal_speed(), _p.look_angles().x, NetMatch.local_flags(_p))


func _mat() -> StandardMaterial3D:
	var img: Image = Image.create(64, 64, false, Image.FORMAT_RGB8)
	for y: int in 64:
		for x: int in 64:
			var c: float = 0.62 if ((x / 32) + (y / 32)) % 2 == 0 else 0.48
			if x % 32 == 0 or y % 32 == 0:
				c = 0.3
			img.set_pixel(x, y, Color(c, c, c))
	var m: StandardMaterial3D = StandardMaterial3D.new()
	m.albedo_texture = ImageTexture.create_from_image(img)
	m.uv1_triplanar = true
	m.uv1_world_triplanar = true
	m.uv1_scale = Vector3(0.5, 0.5, 0.5)
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	return m


func _box(a: Vector3, b: Vector3, tint: Color = Color.WHITE) -> void:
	var body: StaticBody3D = StaticBody3D.new()
	var cs: CollisionShape3D = CollisionShape3D.new()
	var bs: BoxShape3D = BoxShape3D.new()
	bs.size = (b - a).abs()
	cs.shape = bs
	body.add_child(cs)
	var mi: MeshInstance3D = MeshInstance3D.new()
	var bm: BoxMesh = BoxMesh.new()
	bm.size = bs.size
	mi.mesh = bm
	var m: StandardMaterial3D = _checker.duplicate() as StandardMaterial3D
	m.albedo_color = tint
	mi.material_override = m
	body.add_child(mi)
	add_child(body)
	body.global_position = (a + b) * 0.5


func _build() -> void:
	_checker = _mat()
	var env: WorldEnvironment = WorldEnvironment.new()
	var e: Environment = Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.55, 0.62, 0.7)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.7, 0.72, 0.75)
	e.ambient_light_energy = 0.6
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.environment = e
	add_child(env)
	var sun: DirectionalLight3D = DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, 35, 0)
	sun.light_energy = 1.2
	sun.shadow_enabled = true
	add_child(sun)
	_box(Vector3(-40, -1, -80), Vector3(40, 0, 40))                       # floor
	_box(Vector3(-40, 0, -81), Vector3(40, 4, -80), Color(0.85, 0.85, 0.9)) # far wall (the dive's backdrop)
	_box(Vector3(10, 0, -2), Vector3(16, 1.5, 4), Color(0.9, 0.8, 0.7))     # 1.5 m block (the landing dip)
	_box(Vector3(-20, 0, -20.4), Vector3(-10, 4, -20), Color(0.8, 0.9, 0.8))   # the viewmodel wall (its face at z = -20)
	_box(Vector3(20, 0, -30.4), Vector3(34, 5, -30), Color(0.95, 0.95, 0.95))  # the recoil wall
	# a cross on the recoil wall every 1 deg at 10 m (17.5 cm), and a red mark at the aim point
	for i: int in range(-6, 7):
		_mark(Vector3(27.0 + 0.1745 * float(i), 1.62, -29.98), Vector2(0.02, 0.4 if i == 0 else 0.12), Color(0.1, 0.1, 0.1))
		_mark(Vector3(27.0, 1.62 + 0.1745 * float(i), -29.98), Vector2(0.4 if i == 0 else 0.12, 0.02), Color(0.1, 0.1, 0.1))
	_mark(Vector3(27.0, 1.62, -29.97), Vector2(0.06, 0.06), Color(0.9, 0.1, 0.1))
	var cl: CanvasLayer = CanvasLayer.new()
	cl.layer = 100
	add_child(cl)
	_cap = Label.new()
	_cap.position = Vector2(24, 18)
	_cap.add_theme_font_size_override("font_size", 26)
	_cap.add_theme_color_override("font_color", Color(1, 0.92, 0.6))
	_cap.add_theme_color_override("font_outline_color", Color(0, 0, 0))
	_cap.add_theme_constant_override("outline_size", 6)
	cl.add_child(_cap)


func _mark(at: Vector3, size: Vector2, c: Color) -> void:
	var mi: MeshInstance3D = MeshInstance3D.new()
	var q: QuadMesh = QuadMesh.new()
	q.size = size
	mi.mesh = q
	var m: StandardMaterial3D = StandardMaterial3D.new()
	m.albedo_color = c
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mi.material_override = m
	add_child(mi)
	mi.global_position = at


func _release_all() -> void:
	for a: StringName in [&"move_forward", &"move_back", &"move_left", &"move_right", &"sprint", &"fire", &"ads", &"crouch", &"jump", &"prone", &"lean_left", &"lean_right"]:
		if InputMap.has_action(a):
			Input.action_release(a)


func _place(pos: Vector3, yaw_deg: float = 0.0, pitch_deg: float = 0.0) -> void:
	_release_all()
	_p.call("_cancel_dive")
	_p.global_position = pos
	_p.velocity = Vector3.ZERO
	_p.rotation.y = deg_to_rad(yaw_deg)
	_p.set("_pitch", deg_to_rad(pitch_deg))
	_p.prone = false
	_p.crouching = false
	_p.sliding = false
	_p.sprinting = false
	_p.set("_stamina", 4.0)
	_p.set("_dive_cd", 0.0)
	_p.set("_rc_pool", Vector2.ZERO)
	await _ticks(30)


func _save(name_: String) -> void:
	await RenderingServer.frame_post_draw
	var img: Image = get_viewport().get_texture().get_image()
	var path: String = _out.path_join("%s_%dfps.png" % [name_, _fps])
	img.save_png(path)
	print("[shots-dive] saved ", path)


## Frames at the sample times (s) after now, each the first frame drawn at or after its time; `cap` fills the caption.
func _sheet(prefix: String, samples: Array, cap: Callable) -> void:
	var t0: float = _game_t
	for i: int in samples.size():
		var at: float = float(samples[i])
		while _game_t - t0 < at:
			await get_tree().process_frame
		_cap.text = "%s  %d fps  t=%.2f s  %s" % [GLFeel.current(), _fps, _game_t - t0, str(cap.call())]
		await _save("%s_%02d" % [prefix, i])


func _run() -> void:
	if _gym:
		await _run_gym()
		return
	_build()
	_p = Player.new()
	_p.name = "Player1"
	add_child(_p)
	_p.global_position = Vector3(0, 0.05, 30)
	RoundManager.stop()
	GameState.phase = GameState.Phase.PLAYING
	GameState.input_blocked = false
	_p.set_process_unhandled_input(false)
	_p.set_smooth_view(true)
	await _ticks(30)
	_p.weapons.give_weapon(&"thompson")
	await _ticks(40)
	if _only.has("dive"):
		await _dive(false)
		await _dive(true)
	if _only.has("dip"):
		await _dip()
	if _only.has("recoil"):
		await _recoil()
	if _only.has("vm"):
		await _vm()
	print("[shots-dive] DONE")
	get_tree().quit()


func _dive(third_person: bool) -> void:
	await _place(Vector3(0, 0.02, 20), 0.0, -4.0)
	if third_person:
		_rb = RemoteBody.new()
		add_child(_rb)
		_rb.setup(&"dutch", 2)
		_tp = Camera3D.new()
		add_child(_tp)
		_tp.cull_mask = _tp.cull_mask & ~(1 << 19)   # (not the first-person viewmodel)
		_tp.global_position = Vector3(6.5, 1.4, 13.5)
		_tp.look_at(Vector3(0, 0.6, 13.5))
		_tp.fov = 55.0
		_tp.current = true
	Input.action_press(&"move_forward")
	Input.action_press(&"sprint")
	await _ticks(40)   # (z ~ 15.5, then the dive lands near z ~ 11..10)
	Input.action_press(&"prone")
	var cap: Callable = func() -> String:
		return "%s  dive_k %.2f  getup_k %.2f  eye %.2f m" % ["DIVING" if _p.diving else ("PRONE" if _p.prone else "UP"), _p.dive_k(), _p.getup_k(), _p.camera.global_position.y]
	await get_tree().physics_frame
	await get_tree().physics_frame
	Input.action_release(&"prone")
	await _sheet("dive_tp" if third_person else "dive_fp", SAMPLES_DIVE, cap)
	_release_all()
	if third_person:
		_tp.current = false
		_p.camera.current = true
		_tp.queue_free()
		_rb.queue_free()
		_rb = null


func _dip() -> void:
	await _place(Vector3(13, 1.52, -1.0), 180.0, -8.0)   # on the 1.5 m block, facing +z (off its edge at z = 4)
	Input.action_press(&"move_forward")
	var n: int = 0
	while _p.is_on_floor() and n < 200:
		await get_tree().physics_frame
		n += 1
	Input.action_release(&"move_forward")
	while not _p.is_on_floor() and n < 400:
		await get_tree().physics_frame
		n += 1
	var cap: Callable = func() -> String:
		return "landing dip %.1f cm" % (-float(_p.get("_land_show")) * 100.0)
	await _sheet("dip", SAMPLES_DIP, cap)


func _recoil() -> void:
	await _place(Vector3(27, 0.02, -20), 0.0, 0.0)
	_p.weapons.current().refill()
	await _ticks(30)
	var p0: float = _p.look_angles().x
	var y0: float = _p.rotation.y
	var cap: Callable = func() -> String:
		return "aim offset  pitch %+.2f deg  yaw %+.2f deg  mag %d" % [rad_to_deg(_p.look_angles().x - p0), rad_to_deg(_p.rotation.y - y0), _p.weapons.current().mag]
	Input.action_press(&"fire")
	var t0: float = _game_t
	var stop_at: float = 2.6
	var sheet: Signal = _sheet_signal("recoil", SAMPLES_RECOIL, cap)
	while _game_t - t0 < stop_at:
		await get_tree().process_frame
	Input.action_release(&"fire")
	await sheet
	print("[shots-dive] recoil left after the recovery: pitch %+.3f deg yaw %+.3f deg (%s)" % [rad_to_deg(_p.look_angles().x - p0), rad_to_deg(_p.rotation.y - y0), GLFeel.current()])


signal _sheet_done


func _sheet_signal(prefix: String, samples: Array, cap: Callable) -> Signal:
	(func() -> void:
		await _sheet(prefix, samples, cap)
		_sheet_done.emit()).call()
	return _sheet_done


func _vm() -> void:
	for fov: float in [65.0, 80.0, 110.0]:
		GLSettings.values["fov"] = fov
		# standing 0.36 m from the wall (the capsule's edge), aimed straight at it
		await _place(Vector3(-15, 0.02, -19.6), 0.0, 0.0)
		await _ticks(40)
		_cap.text = "%s  FOV %.0f  standing at a wall" % [GLFeel.current(), fov]
		await _save("vm_wall_f%d" % int(fov))
		# leaning right at the wall
		Input.action_press(&"lean_right")
		await _ticks(50)
		_cap.text = "%s  FOV %.0f  leaning right at a wall" % [GLFeel.current(), fov]
		await _save("vm_lean_f%d" % int(fov))
		Input.action_release(&"lean_right")
		# leaning right into a wall on the right (the eye moves toward it)
		await _place(Vector3(-15, 0.02, -19.63), 90.0, 0.0)
		Input.action_press(&"lean_right")
		await _ticks(50)
		_cap.text = "%s  FOV %.0f  leaning into a wall on the right" % [GLFeel.current(), fov]
		await _save("vm_sidelean_f%d" % int(fov))
		Input.action_release(&"lean_right")
		await _place(Vector3(-15, 0.02, -19.6), 0.0, 0.0)
		# crouched at the wall
		Input.action_press(&"crouch")
		await _ticks(2)
		Input.action_release(&"crouch")
		await _ticks(40)
		_cap.text = "%s  FOV %.0f  crouched at a wall" % [GLFeel.current(), fov]
		await _save("vm_crouch_f%d" % int(fov))
		# prone at the wall, looking a little up
		await _place(Vector3(-15, 0.02, -19.6), 0.0, 8.0)
		Input.action_press(&"prone")
		await _ticks(2)
		Input.action_release(&"prone")
		await _ticks(50)
		_cap.text = "%s  FOV %.0f  prone at a wall" % [GLFeel.current(), fov]
		await _save("vm_prone_f%d" % int(fov))
		# mid-dive, in the open
		await _place(Vector3(0, 0.02, 20), 0.0, -4.0)
		Input.action_press(&"move_forward")
		Input.action_press(&"sprint")
		await _ticks(30)
		Input.action_press(&"prone")
		await _ticks(2)
		Input.action_release(&"prone")
		await _ticks(14)
		_cap.text = "%s  FOV %.0f  mid-dive (dive_k %.2f)" % [GLFeel.current(), fov, _p.dive_k()]
		await _save("vm_dive_f%d" % int(fov))
		_release_all()
	GLSettings.values["fov"] = 80.0


# ---------------------------------------------------------------- the gym (T-357's test_gym)

func _run_gym() -> void:
	var map: Node = (load(GYM_SCENE) as PackedScene).instantiate()
	add_child(map)
	var cl: CanvasLayer = CanvasLayer.new()
	cl.layer = 100
	add_child(cl)
	_cap = Label.new()
	_cap.position = Vector2(24, 18)
	_cap.add_theme_font_size_override("font_size", 26)
	_cap.add_theme_color_override("font_color", Color(1, 0.92, 0.6))
	_cap.add_theme_color_override("font_outline_color", Color(0, 0, 0))
	_cap.add_theme_constant_override("outline_size", 6)
	cl.add_child(_cap)
	var n: int = 0
	while _p == null and n < 600:
		await get_tree().physics_frame
		n += 1
		for node: Node in get_tree().get_nodes_in_group(&"players"):
			var pl: Player = node as Player
			if pl != null and pl.is_local and not pl.is_bot:
				_p = pl
	if _p == null:
		print("[shots-dive] no player in the gym")
		get_tree().quit(1)
		return
	_p.set_process_unhandled_input(false)
	GameState.phase = GameState.Phase.PLAYING
	GameState.god_mode = true
	await _ticks(90)
	for tp: bool in [false, true]:
		await _gym_dive(tp)
	print("[shots-dive] DONE")
	get_tree().quit()


func _floor_ahead(dist: float) -> bool:
	var fwd: Vector3 = -_p.global_basis.z
	fwd.y = 0.0
	var from: Vector3 = _p.global_position + fwd.normalized() * dist + Vector3.UP
	var q: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * 2.0, 1, [_p.get_rid()])
	return not _p.get_world_3d().direct_space_state.intersect_ray(q).is_empty()


func _gym_dive(third_person: bool) -> void:
	await _place(GYM_DIVE_POS, GYM_DIVE_YAW, -6.0)
	if third_person:
		_rb = RemoteBody.new()
		add_child(_rb)
		_rb.setup(&"dutch", 2)
		_tp = Camera3D.new()
		add_child(_tp)
		_tp.cull_mask = _tp.cull_mask & ~(1 << 19)   # (not the first-person viewmodel)
		_tp.global_position = Vector3(34.0, 2.2, 21.5)
		_tp.look_at(Vector3(37.5, -1.0, 12.5))
		_tp.fov = 62.0
		_tp.current = true
	Input.action_press(&"move_forward")
	Input.action_press(&"sprint")
	var n: int = 0
	while _floor_ahead(EDGE_PROBE_M) and n < 400:
		await get_tree().physics_frame
		n += 1
	Input.action_press(&"prone")
	await get_tree().physics_frame
	await get_tree().physics_frame
	Input.action_release(&"prone")
	var cap: Callable = func() -> String:
		return "%s  dive_k %.2f  getup_k %.2f  drop %.1f m  fall damage %.0f" % ["DIVING" if _p.diving else ("PRONE" if _p.prone else "UP"), _p.dive_k(), _p.getup_k(), _p.last_dive_drop, _p.last_fall_damage]
	await _sheet("gym_dive_tp" if third_person else "gym_dive_fp", [0.0, 0.12, 0.24, 0.36, 0.5, 0.65, 0.8, 0.95, 1.1, 1.3, 1.6, 2.0], cap)
	_release_all()
	if third_person:
		_tp.current = false
		_p.camera.current = true
		_tp.queue_free()
		_rb.queue_free()
		_rb = null

