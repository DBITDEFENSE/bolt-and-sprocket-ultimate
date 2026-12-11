extends Node3D
## T-412 dev tool: the knife work, rendered. Run under a virtual display (WSL Xvfb; never a window on the owner's PC):
##   sh tools/wsl_godot.sh --path . res://gravelight/tools_src/capture_knife.tscn -- [--mode=swings|props] [--out=<dir>]
## (default out: morning/screenshots/t412_knife/, git-ignored)
## swings: a contact sheet knife_swings.png, one row per weapon x swing (trench knife / Bowie x slash / backhand / stab),
##         one column per point of the swing (PHASES), the viewmodel posed as WeaponHolder poses it (KnifeAnim).
## props:  bowie_model.png (the Bowie side-on), reliquary.png (the Cutthroat Kirsch cabinet, lit, with its cap),
##         knife_wounds.png (a risen with a slash, a backhand and a stab cut on Gore Full).
## Uses a Player that is never added to the tree (the mouse is untouched) and touches no profile.

const PHASES: Array = [0.0, 0.12, 0.2, 0.27, 0.36, 0.5, 0.7]
const ROWS: Array = [[&"trench_knife", 0], [&"trench_knife", 1], [&"trench_knife", 2], [&"bowie", 0], [&"bowie", 1], [&"bowie", 2]]
const TW: int = 320
const TH: int = 180

var _out: String = "res://morning/screenshots/t412_knife"
var _mode: String = "swings"
var _cam: Camera3D
var _holder: WeaponHolder
var _fake: Player
var _ri: int = 0
var _pi: int = 0
var _wait: float = 0.0
var _grabbing: bool = false
var _sheet: Image
var _step: int = 0
var _props: Array = []


func _ready() -> void:
	ProfileSave.path = "user://_qa_profile_capknife.json"   # (never the owner's own save)
	ProfileSave.profile = ProfileSave.new_profile()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.substr(6)
		elif a.begins_with("--mode="):
			_mode = a.substr(7)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_out))
	var env: WorldEnvironment = WorldEnvironment.new()
	var e: Environment = Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.16, 0.17, 0.2)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.6, 0.62, 0.7)
	e.ambient_light_energy = 0.55
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.environment = e
	add_child(env)
	var sun: DirectionalLight3D = DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-40, 25, 0)
	sun.light_energy = 1.2
	add_child(sun)
	var lamp: OmniLight3D = OmniLight3D.new()
	lamp.light_color = Color(1.0, 0.8, 0.55)
	lamp.light_energy = 1.4
	lamp.omni_range = 6.0
	lamp.position = Vector3(0.8, 0.6, -0.6)
	add_child(lamp)
	var floor_mi: MeshInstance3D = MeshInstance3D.new()
	var pm: PlaneMesh = PlaneMesh.new()
	pm.size = Vector2(30, 30)
	floor_mi.mesh = pm
	floor_mi.position = Vector3(0, -1.6, 0)
	add_child(floor_mi)
	_cam = Camera3D.new()
	_cam.fov = 80
	_cam.near = 0.01
	add_child(_cam)
	_cam.make_current()
	if _mode == "props":
		_props = ["bowie_model", "reliquary", "knife_wounds"]
		_setup_prop()
		return
	_fake = Player.new()
	_fake.camera = _cam
	_holder = WeaponHolder.new()
	_cam.add_child(_holder)
	_holder.setup(_fake)
	_holder.give_weapon(&"m1911")
	_holder.current_index = 0
	_holder.call("_rebuild_gun")
	_sheet = Image.create(TW * PHASES.size(), TH * ROWS.size(), false, Image.FORMAT_RGBA8)
	_start_row()


func _start_row() -> void:
	_holder.set_melee(ROWS[_ri][0])
	_holder.melee_variant = int(ROWS[_ri][1])
	_pi = 0
	_wait = 0.4


func _process(delta: float) -> void:
	if _grabbing:
		return
	if _mode == "props":
		_tick_props(delta)
		return
	var md: Dictionary = GLData.table("weapons")["melee"][String(_holder.melee_id)]
	var sw: float = float(md["swing"])
	var k: float = float(PHASES[_pi])
	_holder.set("_melee_swing", sw)
	_holder.set("_melee_hit_pending", false)
	_holder.set("_melee_t", maxf(0.0005, sw * (1.0 - k)) + delta)
	_holder.melee_variant = int(ROWS[_ri][1])
	_holder.tick(delta, {})
	_wait -= delta
	if _wait > 0.0:
		return
	_grabbing = true
	await RenderingServer.frame_post_draw
	_grabbing = false
	var img: Image = get_viewport().get_texture().get_image()
	img.convert(Image.FORMAT_RGBA8)
	img.resize(TW, TH)
	_sheet.blit_rect(img, Rect2i(0, 0, TW, TH), Vector2i(_pi * TW, _ri * TH))
	_pi += 1
	_wait = 0.25
	if _pi >= PHASES.size():
		_ri += 1
		if _ri >= ROWS.size():
			_sheet.save_png(_out.path_join("knife_swings.png"))
			print("[capture_knife] wrote %s" % _out.path_join("knife_swings.png"))
			_grabbing = true
			get_tree().quit()
			return
		_start_row()


# ---------------------------------------------------------------- props

var _prop_root: Node3D


func _setup_prop() -> void:
	if _prop_root != null:
		_prop_root.queue_free()
	_prop_root = Node3D.new()
	add_child(_prop_root)
	_wait = 1.2
	match str(_props[_step]):
		"bowie_model":
			var m: Node3D = WeaponModels.build(&"bowie")
			m.rotation_degrees = Vector3(0, 90, 0)
			m.position = Vector3(-0.08, 0, -0.42)
			_prop_root.add_child(m)
			_cam.fov = 50
			_cam.position = Vector3.ZERO
			_cam.rotation = Vector3.ZERO
		"reliquary":
			GameState.power_on = true
			var pm: PerkMachine = PerkMachine.new()
			pm.perk_id = &"cutthroat_kirsch"
			pm.position = Vector3(0, -1.6, -3.0)
			pm.rotation_degrees = Vector3(0, 180, 0)
			_prop_root.add_child(pm)
			_cam.fov = 60
			_cam.position = Vector3(0.6, -0.2, 0.0)
			_cam.look_at(Vector3(0, -0.5, -3.0), Vector3.UP)
			var cl: CanvasLayer = CanvasLayer.new()
			_prop_root.add_child(cl)
			var cap: PerkCap = PerkCap.new()
			cap.perk_id = &"cutthroat_kirsch"
			cap.position = Vector2(30, 30)
			cap.size = Vector2(180, 180)
			cl.add_child(cap)
			var cap2: PerkCap = PerkCap.new()
			cap2.perk_id = &"cutthroat_kirsch"
			cap2.position = Vector2(30, 230)
			cap2.size = Vector2(48, 48)
			cl.add_child(cap2)
		"knife_wounds":
			GLSettings.values["gore"] = "full"
			var sp: ZombieSpawn = ZombieSpawn.new()
			_prop_root.add_child(sp)
			sp.global_position = Vector3(0, -1.6, -1.6)
			var z: Zombie = Zombie.new()
			_prop_root.add_child(z)
			z.activate({"enemy_id": "ganger", "tier": "walk", "health": 99999, "variant": "soldier"}, sp, null)
			z.global_position = Vector3(0, -1.6, -1.6)
			z.rotation_degrees = Vector3(0, 0, 0)
			z.set_physics_process(false)
			_cam.fov = 45
			_cam.position = Vector3(0, -0.3, 0)
			_cam.rotation = Vector3.ZERO
			_cam.look_at(Vector3(0, -0.35, -1.6), Vector3.UP)
			_prop_root.set_meta(&"z", z)


func _tick_props(delta: float) -> void:
	_wait -= delta
	if str(_props[_step]) == "knife_wounds" and _prop_root.has_meta(&"z") and _wait < 0.8 and not _prop_root.has_meta(&"cut"):
		var z: Zombie = _prop_root.get_meta(&"z") as Zombie
		_prop_root.set_meta(&"cut", true)
		var fwd: Vector3 = (z.global_position - _cam.global_position)
		fwd.y = 0.0
		KnifeGore.on_hit(z, false, null, fwd.normalized(), &"bowie", KnifeAnim.SLASH)
		KnifeGore.on_hit(z, false, null, fwd.normalized().rotated(Vector3.UP, 0.3), &"trench_knife", KnifeAnim.BACKHAND)
		KnifeGore.on_hit(z, false, null, fwd.normalized().rotated(Vector3.UP, -0.3), &"trench_knife", KnifeAnim.STAB)
	if _wait > 0.0:
		return
	_grabbing = true
	await RenderingServer.frame_post_draw
	_grabbing = false
	var img: Image = get_viewport().get_texture().get_image()
	img.save_png(_out.path_join(str(_props[_step]) + ".png"))
	print("[capture_knife] wrote %s" % _out.path_join(str(_props[_step]) + ".png"))
	_step += 1
	if _step >= _props.size():
		_grabbing = true
		get_tree().quit()
		return
	_setup_prop()
