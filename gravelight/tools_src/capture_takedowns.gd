extends Node
## T-362 (UPDATE 27 section 2): rendered proof of every takedown, off-screen, in the Gun Feel Gym. For each move a
## real zombie is raised in front of the map's own local Player, set up for the move (facing, a crawler, held in the
## shield, the gun the move needs) and the move is started through the rules (Zombie.begin_takedown + the rules'
## begin, so a move whose world spot is not in the gym still plays its look). The match clock is frozen at eight
## points of the move (0, 0.15, 0.3, 0.45, the impact, 0.65, 0.8, 1.0) and each is shot from the first-person camera
## and from a second camera beside the pair (the player's own outside body shown to that camera only). Then one clip
## of a five-link chain through the real key (frames + ffmpeg).
## godot --audio-driver Dummy --position -4000,-4000 --resolution 1280x720 --path . res://gravelight/tools_src/capture_takedowns.tscn -- --offscreen [--only=<move,...>] [--low=<move,...>] [--low-only] [--fov=<deg>] [--no-chain] [--chain-only] [--debug]
## Sheets go to morning/screenshots/u27/after/takedowns/ (git-ignored): <move>_fp.png, <move>_tp.png, chain.mp4.

const OUT: String = "res://morning/screenshots/u27/after/takedowns/"
const GYM: String = "res://gravelight/maps/test_gym/test_gym.tscn"
const TILE: Vector2i = Vector2i(640, 360)
const KS: Array = [0.0, 0.15, 0.3, 0.45, 0.55, 0.65, 0.8, 1.0]
const AIM_H: float = 1.2
const AIM_H_LOW: float = 0.35   # a crawler's chest
const RAISE_NEAR_M: float = 2.0   # the raised body is the new zombie at the spot (not one risen elsewhere)
const STAND: Vector3 = Vector3(21.0, 0.05, 31.5)
## The outside body's own render layer (the first-person camera leaves it out, the second camera sees only it and the
## world).
const TP_LAYER: int = 1 << 18
const GUNS: Dictionary = {"gun_pistol": &"m1911", "gun_smg": &"mp40", "gun_rifle": &"kar98k", "gun_shotgun": &"trench_gun",
	"gun_butt": &"kar98k", "gun_bayonet": &"kar98k", "flavour_wonder": &"totenglocke"}
## World moves at the gym's own wall, ledge and table (test_gym.json takedown_dummies / takedown_spots): [the body, a
## point on the world's side of it]. The player stands opposite, facing the body. Hazard: the brazier, window: the
## window frame (both by the open room's east side).
const WORLD_AT: Dictionary = {"world_wall": [Vector3(3.75, 0.0, 14.0), Vector3(2.75, 0.0, 14.0)],
	"world_ledge": [Vector3(45.0, 0.0, 4.4), Vector3(45.0, 0.0, 5.0)],
	"world_table": [Vector3(24.8, 0.0, 14.6), Vector3(24.8, 0.0, 13.5)],
	"world_hazard": [Vector3(29.0, 0.0, 18.9), Vector3(29.0, 0.0, 17.9)],
	"world_window": [Vector3(32.0, 0.0, 18.6), Vector3(32.0, 0.0, 17.9)]}
const CHAIN_LINE: Array = [[21.0, 0.0, 30.0], [21.8, 0.0, 29.3], [20.3, 0.0, 28.7], [21.4, 0.0, 27.9], [20.6, 0.0, 27.1], [21.5, 0.0, 26.3]]

var _map: Node3D
var _p: Player
var _tp: SubViewport
var _tp_cam: Camera3D
var _fp_tiles: Array[Image] = []
var _tp_tiles: Array[Image] = []
var _only: PackedStringArray = []
var _low: PackedStringArray = []   # moves captured again on a crawler (--low=)
var _fov: float = -1.0
var _report: PackedStringArray = []


func _ready() -> void:
	ProfileSave.path = "user://_qa_profile_captd.json"
	ProfileSave.profile = ProfileSave.new_profile()
	GLSettings.values["gore"] = "full"
	GLSettings.values["takedowns"] = "on"
	GLSettings.values["takedown_camera"] = "first_person"
	GLSettings.values["bots"] = 0
	GLSettings.apply_input_defaults(GLData.table("input_defaults"))
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--only="):
			_only = a.substr(7).split(",")
		elif a.begins_with("--low="):
			_low = a.substr(6).split(",")
		elif a.begins_with("--fov="):
			_fov = float(a.substr(6))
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
	await _frames(40)
	_p = (_map as MapRoot).player
	RoundManager.stop()
	GameState.phase = GameState.Phase.PLAYING
	_p.set_process_unhandled_input(false)
	for g: Node in get_tree().get_nodes_in_group(GymDummies.GROUP):
		g.set_physics_process(false)   # the gym's own dummies stay down once cleared (a respawned one was taken for the move's body)
	if _fov > 0.0:
		GLSettings.values["fov"] = _fov
		_p.camera.fov = _fov
	_tp = SubViewport.new()
	_tp.size = TILE * 2
	_tp.world_3d = get_viewport().world_3d
	_tp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(_tp)
	_tp_cam = Camera3D.new()
	_tp_cam.fov = 55.0
	_tp_cam.cull_mask = 0xFFFFF & ~WeaponHolder.VM_LAYER
	_tp.add_child(_tp_cam)
	_tp_cam.current = true
	_p.camera.cull_mask &= ~TP_LAYER
	_show_outside_body()
	await _frames(20)
	var args: PackedStringArray = OS.get_cmdline_user_args()
	if not args.has("--chain-only"):
		for id: Variant in (TakedownAnim.cfg().get("moves", {}) as Dictionary).keys():
			if not _only.is_empty() and not _only.has(str(id)):
				continue
			if not args.has("--low-only"):
				await _move(StringName(str(id)))
			if _low.has(str(id)):
				await _move(StringName(str(id)), true)   # the same move on a body crawling on the floor (<move>_low_*.png)
	if not args.has("--no-chain") and _only.is_empty():
		await _chain()
	_write_report()
	print("[captd] DONE")
	get_tree().quit(0)


## report.txt keeps one line per sheet: this run's lines replace their own (by name) and the others stay, so a run of
## a few moves leaves the rest of the report as it was.
func _write_report() -> void:
	var lines: Dictionary = {}
	var order: Array = []
	if FileAccess.file_exists(OUT + "report.txt"):
		for l: String in FileAccess.get_file_as_string(OUT + "report.txt").split("\n", false):
			var k: String = l.get_slice(":", 0)
			if not lines.has(k):
				order.append(k)
			lines[k] = l
	for l2: String in _report:
		var k2: String = l2.get_slice(":", 0)
		if not lines.has(k2):
			order.append(k2)
		lines[k2] = l2
	var f: FileAccess = FileAccess.open(OUT + "report.txt", FileAccess.WRITE)
	if f != null:
		f.store_string("\n".join(order.map(func(k3: String) -> String: return str(lines[k3]))) + "\n")


## The local player's outside body, shown to the second camera only.
func _show_outside_body() -> void:
	_p.set_meta(TakedownAnim.BODY_KEEP, true)
	var rb: RemoteBody = TakedownAnim.local_body(_p, true)
	if rb == null:
		return
	rb.visible = true
	for n: Node in rb.find_children("*", "VisualInstance3D", true, false):
		(n as VisualInstance3D).layers = TP_LAYER


func _physics_process(delta: float) -> void:
	var rb: RemoteBody = TakedownAnim.local_body(_p, false) if _p != null and is_instance_valid(_p) else null
	if rb != null and TakedownAnim.look_of(_p) == null:
		rb.update_pose(delta, 0.0, 0.0, 0)   # between moves (during one TakedownAnim poses it)


func _raise(at: Vector3, face: Vector3) -> Zombie:
	var d: ZombieDirector = get_tree().get_first_node_in_group(&"director") as ZombieDirector
	if d == null:
		return null
	for tries: int in 40:
		var before: Array[Zombie] = d.active_zombies()
		if d.spawn_burst([at], 1) >= 1:
			for z: Zombie in d.active_zombies():
				if not before.has(z) and z.global_position.distance_to(at) < RAISE_NEAR_M:
					z.hold_still = true
					var w: int = 0
					while (z.state == Zombie.State.EMERGE or z.state == Zombie.State.INACTIVE) and w < 400:
						await _frames(5)
						w += 5
					z.global_position = at
					z.velocity = Vector3.ZERO
					z.look_at(Vector3(face.x, at.y, face.z), Vector3.UP)
					return z
		await _frames(10)
	return null


func _clear_all() -> void:
	var d: ZombieDirector = get_tree().get_first_node_in_group(&"director") as ZombieDirector
	if d == null:
		return
	for z: Zombie in d.active_zombies():
		if z.is_active() and z.state != Zombie.State.DEAD:
			z.kill_silently()


func _place(pos: Vector3, yaw: float) -> void:
	_p.global_position = pos
	_p.rotation.y = yaw
	_p.velocity = Vector3.ZERO
	_p.set("_pitch", 0.0)
	Takedowns.reset(_p)


func _snap() -> void:
	_show_outside_body()   # a gun drawn since has new meshes
	await RenderingServer.frame_post_draw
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
		for i: int in mini(tiles.size(), KS.size()):
			var t: Image = tiles[i]
			t.convert(Image.FORMAT_RGB8)
			sheet.blit_rect(t, Rect2i(Vector2i.ZERO, TILE), Vector2i((i % 4) * TILE.x, (i / 4) * TILE.y))
		sheet.save_png(OUT + "%s_%s.png" % [name, pair[0]])
	_fp_tiles.clear()
	_tp_tiles.clear()


func _move(mv: StringName, low: bool = false) -> void:
	_clear_all()
	await _frames(10)
	var row: Dictionary = Takedowns.move_row(mv)
	var needs: Array = row.get("needs", []) as Array
	var behind: bool = needs.has("behind") or needs.has("behind_or_side") or mv == &"shield_finish"
	var stand: Vector3 = STAND
	var at: Vector3 = STAND + Vector3(0.0, -0.05, -1.05)
	if WORLD_AT.has(String(mv)):
		var w: Array = WORLD_AT[String(mv)]
		at = w[0] as Vector3
		var back: Vector3 = at - (w[1] as Vector3)
		back.y = 0.0
		stand = at + back.normalized() * 1.05 + Vector3.UP * 0.05
	var away: Vector3 = stand - at
	away.y = 0.0
	away = away.normalized()
	var yaw: float = atan2(away.x, away.z)   # facing the body (-away)
	_place(stand, yaw)
	_p.weapons.give_weapon(GUNS.get(mv, &"m1911"))
	await _frames(30)
	var face: Vector3 = at - away * 3.0 if behind else stand
	var z: Zombie = await _raise(at, face)
	for retry: int in 4:
		# a spawn can rise as a crawler or fall over (its variant is random): a standing move needs a standing body
		await _frames(40)
		if z == null or mv == &"knife_low" or low or (not z.is_crawler and z.state != Zombie.State.KNOCKDOWN and z.state != Zombie.State.GETUP):
			break
		z.kill_silently()
		await _frames(10)
		z = await _raise(at, face)
	if z == null:
		_report.append("%s: no zombie" % mv)
		return
	if mv == &"knife_low" or low:
		z.become_crawler()
		await _frames(20)
	_place(stand, yaw)
	await _frames(50)   # the raise's dirt settles
	if mv == &"shield_finish":
		GLSettings.values["body_shield"] = "on"
		z.force_stagger()
		await _frames(3)
		z.grab(_p)
		await _frames(20)
	_aim(z)
	await _frames(4)
	var side: Vector3 = (-away).cross(Vector3.UP)
	_tp_cam.global_position = at + side * 2.6 + Vector3.UP * 1.5 + away * 1.1
	_tp_cam.look_at(at + Vector3.UP * 1.05 + away * 0.55, Vector3.UP)
	var st: Takedowns.State = Takedowns.state_of(_p)
	if not z.begin_takedown(_p, mv):
		_report.append("%s: the body refused the claim (state %s)" % [mv, Zombie.State.keys()[z.state]])
		return
	Takedowns._begin(_p, st, z, mv)
	var errs: PackedFloat32Array = []
	var ki: int = 0
	var guard: int = 0
	while ki < KS.size() and guard < 600:
		guard += 1
		var want: float = float(KS[ki])
		if st.k >= want - 0.0001 or (not st.active and ki > 0):
			Engine.time_scale = 0.0
			await _snap()
			var lk: TakedownAnim.Look = TakedownAnim.look_of(_p)
			if OS.get_cmdline_user_args().has("--debug"):
				print("[captd] pos k=%.2f player=%s body=%s pitch=%.2f" % [st.k, _p.global_position, z.global_position if is_instance_valid(z) else Vector3.ZERO, float(_p.get("_pitch"))])
				var gvm: Node3D = _p.weapons.get(&"_vm") as Node3D
				if gvm != null:
					var up_c: Vector3 = _p.camera.global_basis.inverse() * gvm.global_basis.y.normalized()
					var fw_c: Vector3 = _p.camera.global_basis.inverse() * -gvm.global_basis.z.normalized()
					print("[captd] gun k=%.2f roll=%.0f deg up_cam=%s fwd_cam=%s" % [st.k, rad_to_deg(atan2(up_c.x, up_c.y)), up_c, fw_c])
			if lk != null and OS.get_cmdline_user_args().has("--debug"):
				var kn: Node3D = _p.weapons.get(&"_knife") as Node3D
				print("[captd] dbg k=%.2f tip_s=%s contact_s=%s knife_tip_s=%s knife_org_s=%s td=%s vp=%s scale=%s" % [st.k, lk.tip_screen, lk.contact_screen,
					_p.camera.unproject_position(kn.global_transform * Vector3(0, 0, -0.2)), _p.camera.unproject_position(kn.global_position),
					_p.weapons.td_xf.origin, get_viewport().get_visible_rect().size, kn.scale])
			if lk != null and lk.impacted and errs.is_empty():
				errs.append(lk.impact_err_px)
			Engine.time_scale = 1.0
			ki += 1
			continue
		await get_tree().physics_frame
	var tag: String = String(mv) + ("_low" if low else "")
	_sheet(tag)
	var line: String = "%s: frames %d, impact align %s px, body %s" % [tag, ki, ", ".join(Array(errs).map(func(e: float) -> String: return "%.1f" % e)),
		Zombie.State.keys()[z.state] if is_instance_valid(z) else "-"]
	var rb: Node3D = TakedownAnim.local_body(_p, false)
	line += ", body vis %s/%s meshes %d" % [rb.visible if rb else false, rb.is_visible_in_tree() if rb else false,
		rb.find_children("*", "VisualInstance3D", true, false).size() if rb else 0]
	_report.append(line)
	print("[captd] ", line)
	await _frames(30)


## The view on the body's chest, as a player aiming at it would hold it.
func _aim(z: Zombie) -> void:
	var eye: Vector3 = _p.camera.global_position
	var chest: Vector3 = z.global_position + Vector3.UP * (AIM_H_LOW if z.is_crawler else AIM_H)
	var flat: float = Vector2(chest.x - eye.x, chest.z - eye.z).length()
	_p.set_look_pitch(atan2(chest.y - eye.y, maxf(0.01, flat)))


## One clip: a five-link chain through the real key on the player's own tick.
func _chain() -> void:
	_clear_all()
	await _frames(20)
	_place(STAND, 0.0)
	_p.weapons.give_weapon(&"m1911")
	var zs: Array[Zombie] = []
	for a: Variant in CHAIN_LINE:
		var at: Vector3 = Vector3(float(a[0]), float(a[1]), float(a[2]))
		var z: Zombie = await _raise(at, STAND)
		if z != null:
			zs.append(z)
	_place(STAND, 0.0)
	await _frames(10)
	if zs.is_empty():
		return
	zs[0].force_stagger()
	await _frames(2)
	var dir: String = ProjectSettings.globalize_path(OUT + "chain_frames/")
	DirAccess.make_dir_recursive_absolute(dir)
	for f: String in DirAccess.get_files_at(dir):
		DirAccess.remove_absolute(dir + f)
	var st: Takedowns.State = Takedowns.state_of(_p)
	var frame: int = 0
	var links: int = 0
	var pressed: bool = false
	for tick: int in 900:
		if not st.active and (st.window_left > 0.0 or (links == 0 and not pressed)) and links < 5:
			_press()
			pressed = true
		if st.active and not pressed:
			pass
		await get_tree().physics_frame
		if st.chain > links:
			links = st.chain
		if tick % 2 == 0:
			await RenderingServer.frame_post_draw
			var img: Image = get_viewport().get_texture().get_image()
			img.save_png(dir + "f_%04d.png" % frame)
			frame += 1
		if links >= 5 and not st.active and st.window_left <= 0.0:
			break
		if links > 0 and not st.active and st.window_left <= 0.0 and st.cooldown_left > 0.0:
			break
	_report.append("chain: %d links, %d frames" % [links, frame])
	print("[captd] chain: %d links, %d frames" % [links, frame])
	var out: String = ProjectSettings.globalize_path(OUT + "chain.mp4")
	var code: int = OS.execute("ffmpeg", ["-y", "-loglevel", "error", "-framerate", "30", "-i", dir + "f_%04d.png", "-c:v", "libx264", "-pix_fmt", "yuv420p", out])
	print("[captd] ffmpeg exit %d" % code)


func _press() -> void:
	var ev: InputEventAction = InputEventAction.new()
	ev.action = &"takedown"
	ev.pressed = true
	Input.parse_input_event(ev)
	var up: InputEventAction = InputEventAction.new()
	up.action = &"takedown"
	up.pressed = false
	get_tree().create_timer(0.05, true, true).timeout.connect(func() -> void: Input.parse_input_event(up))
