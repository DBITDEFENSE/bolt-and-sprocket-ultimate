extends Node3D
## T-409: a turntable for DER KOLOSS with no map round it: a floor, a moon and a lamp, a 1.8 m post for scale, the
## real Koloss (its rig, costume, growth and eyes) standing, winding up its moves, staggered and dead; one PNG each.
##   sh tools/wsl_godot.sh --path . res://gravelight/tools_src/koloss_shots.tscn -- --label=<label> [--only=name,...] [--night]
## PNGs: morning/screenshots/t409_koloss/<label>/<shot>.png. Never run with a window on the owner's PC.

## [name, pose, camera yaw deg (0 = from the front), camera height, distance, aim height]
const SHOTS: Array = [
	["stand_quarter", "stand", 35.0, 1.9, 6.5, 1.5],
	["stand_front", "stand", 4.0, 1.8, 6.0, 1.5],
	["stand_side", "stand", 90.0, 1.7, 6.5, 1.5],
	["stand_rear", "stand", 160.0, 2.2, 5.5, 1.7],
	["growth", "stand", 180.0, 2.6, 2.6, 2.0],
	["head", "stand", 20.0, 2.6, 2.4, 2.35],
	["slam_windup", "slam", 40.0, 1.9, 7.5, 1.8],
	["charge_windup", "charge", 60.0, 1.6, 6.5, 1.3],
	["stagger", "stagger", 45.0, 1.8, 6.0, 1.3],
	["dead", "dead", 70.0, 2.6, 6.5, 0.4],
]

var _out: String = ""
var _only: PackedStringArray = []
var _night: bool = false


func _ready() -> void:
	var label: String = "look"
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--label="):
			label = a.substr(8)
		elif a.begins_with("--only="):
			_only = a.substr(7).split(",", false)
		elif a == "--night":
			_night = true
	_out = ProjectSettings.globalize_path("res://").path_join("morning/screenshots/t409_koloss").path_join(label)
	DirAccess.make_dir_recursive_absolute(_out)
	_run.call_deferred()


func _run() -> void:
	get_tree().current_scene = self
	var env: WorldEnvironment = WorldEnvironment.new()
	var e: Environment = Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.05, 0.06, 0.09) if _night else Color(0.34, 0.37, 0.43)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.5, 0.55, 0.7)
	e.ambient_light_energy = 0.12 if _night else 0.45
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	e.glow_enabled = true
	e.glow_intensity = 0.6
	env.environment = e
	add_child(env)
	var sun: DirectionalLight3D = DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-45, -30, 0)
	sun.light_energy = 0.25 if _night else 1.0
	sun.light_color = Color(0.7, 0.8, 1.0) if _night else Color(1.0, 0.96, 0.9)
	sun.shadow_enabled = true
	add_child(sun)
	var floor_mi: MeshInstance3D = MeshInstance3D.new()
	var pm: PlaneMesh = PlaneMesh.new()
	pm.size = Vector2(60, 60)
	floor_mi.mesh = pm
	var fm: StandardMaterial3D = StandardMaterial3D.new()
	fm.albedo_color = Color(0.3, 0.3, 0.32)
	fm.roughness = 0.95
	floor_mi.material_override = fm
	add_child(floor_mi)
	var fb: StaticBody3D = StaticBody3D.new()
	var fcs: CollisionShape3D = CollisionShape3D.new()
	var fbs: BoxShape3D = BoxShape3D.new()
	fbs.size = Vector3(60, 1, 60)
	fcs.shape = fbs
	fcs.position = Vector3(0, -0.5, 0)
	fb.add_child(fcs)
	add_child(fb)
	# a 1.8 m post beside it: a man's height
	var post: MeshInstance3D = MeshInstance3D.new()
	var cm: CylinderMesh = CylinderMesh.new()
	cm.top_radius = 0.12
	cm.bottom_radius = 0.12
	cm.height = 1.8
	post.mesh = cm
	var pmat: StandardMaterial3D = StandardMaterial3D.new()
	pmat.albedo_color = Color(0.75, 0.62, 0.3)
	post.material_override = pmat
	post.position = Vector3(1.6, 0.9, 0.3)
	add_child(post)
	var cam: Camera3D = Camera3D.new()
	cam.fov = 40.0
	add_child(cam)
	cam.current = true

	var b: Koloss = Koloss.new()
	add_child(b)
	b.spawn_homage(Vector3(0, 0.02, 0), 20000.0)
	for i: int in 150:   # the rise out of the ground plays out
		await get_tree().physics_frame
	if OS.get_cmdline_user_args().has("--dump"):
		_dump(b)
	var pose_now: String = ""
	for sh: Array in SHOTS:
		if not _only.is_empty() and not _only.has(str(sh[0])):
			continue
		var pose: String = str(sh[1])
		if pose != pose_now:
			await _pose(b, pose)
			pose_now = pose
		var yaw: float = deg_to_rad(float(sh[2]))
		var aim: Vector3 = Vector3(0, float(sh[5]), 0)
		cam.global_position = Vector3(-sin(yaw) * float(sh[4]), float(sh[3]), -cos(yaw) * float(sh[4]))
		cam.look_at(aim, Vector3.UP)
		await get_tree().process_frame
		var path: String = _out.path_join("%s.png" % str(sh[0]))
		if DisplayServer.get_name() == "headless":
			print("[koloss_shots] (headless: no frame) ", path)
			continue
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(path)
		print("[koloss_shots] ", path)
	print("RESULT koloss_shots: done")
	get_tree().quit()


func _pose(b: Koloss, pose: String) -> void:
	b.set("_cds", {"punch": 99.0, "slam": 99.0, "charge": 99.0, "grab": 99.0})
	b.global_position = Vector3(0, 0.02, 0)
	b.rotation.y = 0.0
	match pose:
		"stand":
			b.bstate = HomageBoss.B.MOVE
		"slam":
			b.call("_start", "slam")
		"charge":
			b.call("_start", "charge")
		"stagger":
			b.call("_stagger", 5.0, 1.6)
		"dead":
			b.debug_kill(1)
	var frames: int = 50 if pose in ["slam", "charge"] else 90
	if pose == "dead":
		frames = 200
	for i: int in frames:
		if pose in ["slam", "charge"] and b.bstate != HomageBoss.B.TELEGRAPH:
			break
		await get_tree().physics_frame


## Every drawn piece of it: name, parent, world size and centre, colour (a headless check of the costume).
func _dump(b: Koloss) -> void:
	for n: Node in b.find_children("*", "MeshInstance3D", true, false):
		var mi: MeshInstance3D = n as MeshInstance3D
		if mi.mesh == null or not mi.is_visible_in_tree():
			continue
		var ab: AABB = mi.global_transform * mi.get_aabb()
		var col: String = ""
		var m: Material = mi.material_override
		if m == null and mi.mesh.get_surface_count() > 0:
			m = mi.mesh.surface_get_material(0)
		if m is StandardMaterial3D:
			col = (m as StandardMaterial3D).albedo_color.to_html(false)
		print("[koloss_shots] mesh %s <- %s size %s centre %s col %s" % [mi.name, mi.get_parent().name, str(ab.size.snapped(Vector3.ONE * 0.01)), str(ab.get_center().snapped(Vector3.ONE * 0.01)), col])
