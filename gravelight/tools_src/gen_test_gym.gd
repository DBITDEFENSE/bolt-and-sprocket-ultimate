extends SceneTree
## T-357 (UPDATE 25 section 8): generates the Gun Feel Gym, `gravelight/maps/test_gym/test_gym.tscn`: a grey checker
## test map (1 m checks, a darker line every 5 m, painted distance marks) about 70 x 40 m with a 7 m ceiling and an
## outdoor strip: a corridor, an open room, a ledge over a 7 m pit with a ramp out, kerbs and a staircase, low walls to
## mantle, a wall-run wall, a firing lane with targets at 10 / 25 / 50 m, a pad for every footstep surface, a wall-buy
## board for every gun, every perk machine, and five resettable dummy zombies. The layout numbers are
## data/gravelight/test_gym.json (run this again after editing it). The reused pieces are gen_test_range.gd's: the
## navmesh bake, the box helper and the MapRoot set-up. Not a campaign map: no progress, no intel, no companions.
## Usage: godot --headless --path . --script res://gravelight/tools_src/gen_test_gym.gd

const OUT: String = "res://gravelight/maps/test_gym/test_gym.tscn"
const DATA: String = "res://data/gravelight/test_gym.json"
const SHADER: String = "res://gravelight/maps/test_gym/gym_checker.gdshader"

var cfg: Dictionary = {}
var map_root: Node3D
var nav: NavigationRegion3D
var geo: Node3D
var gameplay: Node3D
var _mats: Dictionary = {}
var _frames: int = 0
var H: float = 7.0
var W: float = 70.0
var D: float = 40.0
var HALL_W: float = 56.0
var HALL_D: float = 32.0


func _initialize() -> void:
	cfg = JSON.parse_string(FileAccess.get_file_as_string(DATA)) as Dictionary
	var sz: Dictionary = cfg["size"]
	W = float(sz["w"])
	D = float(sz["d"])
	H = float(sz["h"])
	HALL_W = float(sz["hall_w"])
	HALL_D = float(sz["hall_d"])
	map_root = Node3D.new()
	map_root.name = "TestGym"
	get_root().add_child(map_root)
	nav = NavigationRegion3D.new()
	nav.name = "Navigation"
	map_root.add_child(nav)
	geo = Node3D.new()
	geo.name = "Geometry"
	nav.add_child(geo)
	_build_hall()
	_build_stations()


func _process(_delta: float) -> bool:
	_frames += 1
	if _frames < 3:
		return false
	var nm: NavigationMesh = NavigationMesh.new()
	nm.agent_radius = 0.5
	nm.agent_height = 1.75
	nm.agent_max_climb = 0.25
	nm.cell_size = 0.25
	nm.cell_height = 0.25
	nm.geometry_parsed_geometry_type = NavigationMesh.PARSED_GEOMETRY_STATIC_COLLIDERS
	nm.geometry_collision_mask = 1
	var src: NavigationMeshSourceGeometryData3D = NavigationMeshSourceGeometryData3D.new()
	NavigationServer3D.parse_source_geometry_data(nm, src, nav)
	NavigationServer3D.bake_from_source_geometry_data(nm, src)
	nav.navigation_mesh = nm
	get_root().remove_child(map_root)
	_gameplay()
	_own(map_root)
	var packed: PackedScene = PackedScene.new()
	var err: int = packed.pack(map_root)
	if err == OK:
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://gravelight/maps/test_gym"))
		err = ResourceSaver.save(packed, OUT)
	print("Saved %s err=%d navpolys=%d" % [OUT, err, nm.get_polygon_count()])
	map_root.free()
	return true


# ================================================================== helpers (box / material / node as gen_test_range)

func _col(a: Variant) -> Color:
	var arr: Array = a
	return Color(float(arr[0]), float(arr[1]), float(arr[2]))


## A checker material: kind = floor / wall / obstacle / pit / roof (data/gravelight/test_gym.json "checker").
func _checker(kind: String) -> ShaderMaterial:
	if _mats.has(kind):
		return _mats[kind]
	var ck: Dictionary = cfg["checker"]
	var row: Dictionary = ck[kind]
	var m: ShaderMaterial = ShaderMaterial.new()
	m.shader = load(SHADER) as Shader
	m.set_shader_parameter("color_a", _col(row["a"]))
	m.set_shader_parameter("color_b", _col(row["b"]))
	m.set_shader_parameter("line_color", _col(row["line"]))
	m.set_shader_parameter("cell_m", float(ck["cell_m"]))
	m.set_shader_parameter("line_every_m", float(ck["line_every_m"]))
	m.set_shader_parameter("line_width_m", float(ck["line_width_m"]))
	_mats[kind] = m
	return m


func _flat(c: Color, unshaded: bool = false) -> StandardMaterial3D:
	var key: String = "flat_%s_%s" % [c.to_html(), unshaded]
	if not _mats.has(key):
		var m: StandardMaterial3D = StandardMaterial3D.new()
		m.albedo_color = c
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED if unshaded else BaseMaterial3D.SHADING_MODE_PER_PIXEL
		_mats[key] = m
	return _mats[key]


func _box(n: String, a: Vector3, b: Vector3, kind: String = "wall", parent: Node3D = null) -> StaticBody3D:
	var body: StaticBody3D = StaticBody3D.new()
	body.name = n
	body.position = (a + b) * 0.5
	var cs: CollisionShape3D = CollisionShape3D.new()
	cs.name = "Shape"
	var shape: BoxShape3D = BoxShape3D.new()
	shape.size = (b - a).abs()
	cs.shape = shape
	body.add_child(cs)
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = "Mesh"
	var bm: BoxMesh = BoxMesh.new()
	bm.size = (b - a).abs()
	mi.mesh = bm
	mi.material_override = _checker(kind)
	body.add_child(mi)
	(parent if parent != null else geo).add_child(body)
	return body


func _own(n: Node) -> void:
	for c: Node in n.get_children():
		if c.owner == null:
			c.owner = map_root
		_own(c)


func _node(script: String, n: String, props: Dictionary, pos: Vector3, yaw: float, parent: Node3D) -> Node3D:
	var node: Node3D = Marker3D.new() if script.ends_with("spawn.gd") else Node3D.new()
	node.set_script(load(script))
	node.name = n
	for k: String in props.keys():
		node.set(k, props[k])
	node.position = pos
	node.rotation.y = deg_to_rad(yaw)
	parent.add_child(node)
	return node


## Painted text on the floor (lies flat, reads from the south) or standing (a sign that faces the camera).
func _label(parent: Node3D, text: String, pos: Vector3, px: float, color: Color, flat: bool, billboard: bool = false) -> Label3D:
	var l: Label3D = Label3D.new()
	l.text = text
	l.font_size = 96
	l.pixel_size = px
	l.modulate = color
	l.outline_size = 14
	l.outline_modulate = Color(0, 0, 0, 0.85)
	l.position = pos
	if flat:
		l.rotation_degrees = Vector3(-90, 0, 0)
	if billboard:
		l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.name = "Mark_" + text.replace(" ", "_").replace("\n", "_").left(24)
	parent.add_child(l)
	return l


func _stripe(parent: Node3D, n: String, center: Vector3, size: Vector3, color: Color) -> void:
	var mi: MeshInstance3D = MeshInstance3D.new()
	var bm: BoxMesh = BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = _flat(color, true)
	mi.position = center
	mi.name = n
	parent.add_child(mi)


# ================================================================== the hall

func _build_hall() -> void:
	var pit: Dictionary = cfg["pit"]
	var px0: float = float(pit["x0"])
	var px1: float = float(pit["x1"])
	var pz0: float = float(pit["z0"])
	var pz1: float = float(pit["z1"])
	var depth: float = float(pit["depth"])
	var wt: float = float(pit["wall_thick"])
	# the hall floor around the pit's hole, the outdoor ground, the pit floor
	_box("Floor_N", Vector3(0, -0.5, 0), Vector3(HALL_W, 0, pz0), "floor")
	_box("Floor_S", Vector3(0, -0.5, pz1), Vector3(HALL_W, 0, D), "floor")
	_box("Floor_W", Vector3(0, -0.5, pz0), Vector3(px0, 0, pz1), "floor")
	_box("Floor_E", Vector3(px1, -0.5, pz0), Vector3(HALL_W, 0, pz1), "floor")
	_box("Ground_Outdoor", Vector3(HALL_W, -0.5, 0), Vector3(W, 0, D), "floor")
	_box("PitFloor", Vector3(px0, -depth - 0.5, pz0), Vector3(px1, -depth, pz1), "pit")
	_box("PitWall_W", Vector3(px0 - wt, -depth - 0.5, pz0 - wt), Vector3(px0, 0, pz1 + wt), "pit")
	_box("PitWall_E", Vector3(px1, -depth - 0.5, pz0 - wt), Vector3(px1 + wt, 0, pz1 + wt), "pit")
	_box("PitWall_N", Vector3(px0, -depth - 0.5, pz0 - wt), Vector3(px1, 0, pz0), "pit")
	_box("PitWall_S", Vector3(px0, -depth - 0.5, pz1), Vector3(px1, 0, pz1 + wt), "pit")
	# the ramp out of the pit: down from the west edge (flush with the floor) to the pit floor in the east, hugging the south wall
	var rw: float = float(pit["ramp_width"])
	var run: float = px1 - px0
	var ang: float = atan2(depth, run)
	var ramp_len: float = sqrt(run * run + depth * depth)
	var ramp: StaticBody3D = _box("PitRamp", Vector3.ZERO, Vector3(ramp_len, 0.4, rw), "obstacle")
	ramp.rotation = Vector3(0, 0, -ang)
	var top_mid: Vector3 = Vector3((px0 + px1) * 0.5, -depth * 0.5, pz1 - rw * 0.5)
	ramp.position = top_mid - Vector3(sin(ang), cos(ang), 0.0) * 0.2
	# outer walls and the roof over the hall (a 5 m grid line on every wall)
	_box("Wall_N", Vector3(-0.3, -0.5, -0.3), Vector3(W + 0.3, H, 0), "wall")
	_box("Wall_S", Vector3(-0.3, -0.5, D), Vector3(W + 0.3, H, D + 0.3), "wall")
	_box("Wall_W", Vector3(-0.3, -0.5, 0), Vector3(0, H, D), "wall")
	_box("Wall_E", Vector3(W, -0.5, 0), Vector3(W + 0.3, H, D), "wall")
	_box("Wall_HallEast", Vector3(HALL_W, -0.5, 0), Vector3(HALL_W + 0.3, H, HALL_D), "wall")   # its west face (x 56) carries the wall-buy board
	var lane: Dictionary = cfg["lane"]
	_box("Wall_Lane", Vector3(12.0, -0.5, HALL_D), Vector3(HALL_W, H, HALL_D + 0.3), "wall")
	_box("Roof", Vector3(-0.3, H, -0.3), Vector3(HALL_W, H + 0.3, D + 0.3), "roof")
	# the corridor's south wall (3 m wide, 30 m long, closed at the west end by the hall wall)
	var cor: Dictionary = cfg["corridor"]
	_box("Corridor_Wall", Vector3(float(cor["x0"]), -0.5, float(cor["z1"])), Vector3(float(cor["x1"]), H, float(cor["z1"]) + 0.3), "wall")
	# the firing lane's backstop at the far end
	_box("Backstop", Vector3(float(lane["backstop_x"]) - 0.3, -0.5, float(lane["z0"])), Vector3(W + 0.3, H, D), "wall")


func _build_stations() -> void:
	# kerbs: a row of slabs, each a step up and a step down along z
	var kerbs: Dictionary = cfg["kerbs"]
	var hs: Array = kerbs["heights"]
	for i: int in hs.size():
		var x: float = float(kerbs["x0"]) + float(kerbs["pitch"]) * float(i)
		_box("Kerb%d" % i, Vector3(x, 0, float(kerbs["z0"])), Vector3(x + float(kerbs["width"]), float(hs[i]), float(kerbs["z1"])), "obstacle")
	# the staircase (steps along +z) and its landing
	var st: Dictionary = cfg["stairs"]
	var n: int = int(st["steps"])
	var z_end: float = float(st["z0"]) + float(st["run"]) * float(n)
	for i: int in n:
		_box("Step%d" % i, Vector3(float(st["x0"]), 0, float(st["z0"]) + float(st["run"]) * float(i)), Vector3(float(st["x1"]), float(st["rise"]) * float(i + 1), z_end), "obstacle")
	_box("StairLanding", Vector3(float(st["x0"]), 0, z_end), Vector3(float(st["x1"]), float(st["rise"]) * float(n), z_end + float(st["landing_len"])), "obstacle")
	# low walls to mantle
	var lw: Dictionary = cfg["low_walls"]
	var lh: Array = lw["heights"]
	for i: int in lh.size():
		var x2: float = float(lw["x0"]) + float(lw["pitch"]) * float(i)
		var z: float = float(lw["z"])
		_box("LowWall_%d" % roundi(float(lh[i]) * 100.0), Vector3(x2, 0, z), Vector3(x2 + float(lw["length"]), float(lh[i]), z + float(lw["thick"])), "obstacle")
	# the wall-run wall: 3 m tall, 12 m long, clear floor along the east side
	var wr: Dictionary = cfg["wallrun"]
	_box("WallRunWall", Vector3(float(wr["x"]) - float(wr["thick"]) * 0.5, 0, float(wr["z0"])), Vector3(float(wr["x"]) + float(wr["thick"]) * 0.5, float(wr["height"]), float(wr["z1"])), "obstacle")


# ================================================================== the gameplay layer

func _gameplay() -> void:
	map_root.set_script(load("res://gravelight/maps/map_root.gd"))
	map_root.set("map_id", &"test_gym")
	map_root.set("display_name", "Gun Feel Gym")
	map_root.set("start_zone", &"GYM")
	map_root.set("intro_text", "GUN FEEL GYM\nA grey checker map for the feel: corridor, ledge over a pit, kerbs, stairs, low walls, a wall-run wall, a 10 / 25 / 50 m lane, a pad for every footstep, every gun and perk. F1 opens the tuning panel.")
	map_root.set("power_on_at_start", true)
	map_root.set("auto_rounds", false)
	_environment()
	gameplay = Node3D.new()
	gameplay.name = "Gameplay"
	map_root.add_child(gameplay)
	var sp: Dictionary = cfg["spawn"]
	var spos: Array = sp["pos"]
	_node("res://gravelight/maps/player_spawn.gd", "PlayerSpawn1", {}, Vector3(float(spos[0]), float(spos[1]), float(spos[2])), float(sp["yaw_deg"]), gameplay)
	var extra: Array = sp["extra"]
	for i: int in extra.size():
		var e: Array = extra[i]
		_node("res://gravelight/maps/player_spawn.gd", "PlayerSpawn%d" % (i + 2), {}, Vector3(float(e[0]), float(e[1]), float(e[2])), float(sp["yaw_deg"]), gameplay)
	_node("res://gravelight/world/zone_volume.gd", "Zone_GYM", {"zone_id": &"GYM", "size": Vector3(W, 40.0, D)}, Vector3(W * 0.5, 0, D * 0.5), 0.0, gameplay)
	_marks()
	_lane()
	_pads()
	_perks()
	_wall_buys()
	_dummies()
	_signs()
	for i: int in 2:   # ground spawns for console-spawned zombies (`spawn`), in the open room
		_node("res://gravelight/enemies/zombie_spawn.gd", "Spawn%d" % i, {"zone_id": &"GYM", "kind": &"ground"}, Vector3(16.0 + float(i) * 14.0, 0, 14.0), 0.0, gameplay)


func _environment() -> void:
	var env: WorldEnvironment = WorldEnvironment.new()
	var e: Environment = Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.58, 0.64, 0.72)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.82, 0.83, 0.86)
	e.ambient_light_energy = 0.85
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.environment = e
	map_root.add_child(env)
	# no shadows anywhere (twelve shadowed lamps cost a frame budget on Map 0): flat even light so the checker reads
	var sun: DirectionalLight3D = DirectionalLight3D.new()
	sun.name = "Sun"
	sun.rotation_degrees = Vector3(-62, -35, 0)
	sun.light_energy = 0.7
	sun.shadow_enabled = false
	map_root.add_child(sun)
	for z: float in [8.0, 24.0, 36.0]:
		for x: float in [8.0, 24.0, 40.0, 52.0]:
			var l: OmniLight3D = OmniLight3D.new()
			l.name = "Lamp_%d_%d" % [roundi(x), roundi(z)]
			l.position = Vector3(x, H - 0.8, z)
			l.omni_range = 20.0
			l.light_energy = 0.9
			l.light_color = Color(1.0, 0.97, 0.9)
			l.shadow_enabled = false
			map_root.add_child(l)
	var pit_l: OmniLight3D = OmniLight3D.new()
	pit_l.name = "Lamp_Pit"
	var pit: Dictionary = cfg["pit"]
	pit_l.position = Vector3((float(pit["x0"]) + float(pit["x1"])) * 0.5, -3.0, (float(pit["z0"]) + float(pit["z1"])) * 0.5)
	pit_l.omni_range = 16.0
	pit_l.light_energy = 1.4
	pit_l.shadow_enabled = false
	map_root.add_child(pit_l)


## Distance marks: the corridor every 5 m, the firing lane every 5 m from the firing line.
func _marks() -> void:
	var marks: Node3D = Node3D.new()
	marks.name = "Marks"
	gameplay.add_child(marks)
	var cor: Dictionary = cfg["corridor"]
	var x0: float = float(cor["x0"])
	var every: float = float(cor["mark_every_m"])
	var m: float = 0.0
	while x0 + m <= float(cor["x1"]) + 0.01:
		_stripe(marks, "CorridorLine_%d" % roundi(m), Vector3(x0 + m, 0.006, (float(cor["z0"]) + float(cor["z1"])) * 0.5), Vector3(0.12, 0.012, float(cor["z1"]) - float(cor["z0"])), Color(0.95, 0.75, 0.2))
		_label(marks, "%d m" % roundi(m), Vector3(x0 + m + 0.9, 0.012, 2.5), 0.006, Color(1.0, 0.9, 0.5), true)
		m += every
	var lane: Dictionary = cfg["lane"]
	var fx: float = float(lane["firing_x"])
	var lz0: float = float(lane["z0"]) + 0.3
	var lz1: float = float(lane["z1"])
	_stripe(marks, "FiringLine", Vector3(fx, 0.007, (lz0 + lz1) * 0.5), Vector3(0.3, 0.014, lz1 - lz0), Color(0.3, 0.85, 0.35))
	_label(marks, "FIRING LINE", Vector3(fx + 1.4, 0.012, lz1 - 1.0), 0.006, Color(0.5, 1.0, 0.55), true)
	var every2: float = float(lane["mark_every_m"])
	var d: float = every2
	while fx + d < float(lane["backstop_x"]) - 0.5:
		_stripe(marks, "LaneLine_%d" % roundi(d), Vector3(fx + d, 0.006, (lz0 + lz1) * 0.5), Vector3(0.12, 0.012, lz1 - lz0), Color(0.95, 0.75, 0.2))
		_label(marks, "%d m" % roundi(d), Vector3(fx + d + 1.0, 0.012, lz1 - 0.9), 0.006, Color(1.0, 0.9, 0.5), true)
		d += every2


## The firing lane's targets.
func _lane() -> void:
	var lane: Dictionary = cfg["lane"]
	var tg: Node3D = Node3D.new()
	tg.name = "Targets"
	gameplay.add_child(tg)
	for t: Variant in cfg["targets"]:
		var row: Dictionary = t
		var dist: float = float(row["dist_m"])
		var node: Node3D = Node3D.new()
		node.set_script(load("res://gravelight/maps/test_gym/gym_target.gd"))
		node.name = "Target_%d" % roundi(dist)
		node.set("dist_m", dist)
		node.position = Vector3(float(lane["firing_x"]) + dist, 0.0, float(row["z"]))
		node.rotation.y = deg_to_rad(-90.0)   # the board faces the shooter (west)
		tg.add_child(node)
		var board: MeshInstance3D = MeshInstance3D.new()
		board.name = "Board"
		var bm: BoxMesh = BoxMesh.new()
		bm.size = Vector3(0.7, 1.1, 0.05)
		board.mesh = bm
		var mat: StandardMaterial3D = StandardMaterial3D.new()
		mat.albedo_color = Color(0.82, 0.8, 0.74)
		board.material_override = mat
		board.position = Vector3(0, 0.95, 0)
		node.add_child(board)
		var head: MeshInstance3D = MeshInstance3D.new()
		head.name = "Head"
		var hm: SphereMesh = SphereMesh.new()
		hm.radius = 0.16
		hm.height = 0.32
		head.mesh = hm
		head.material_override = mat
		head.position = Vector3(0, 1.72, 0)
		node.add_child(head)
		var post: MeshInstance3D = MeshInstance3D.new()
		var pm: BoxMesh = BoxMesh.new()
		pm.size = Vector3(0.08, 0.4, 0.08)
		post.mesh = pm
		post.material_override = _flat(Color(0.3, 0.3, 0.32))
		post.position = Vector3(0, 0.2, 0)
		node.add_child(post)
		var bh: Area3D = _decor_area("BodyHit", Vector3(0, 0.95, 0), Vector3(0.7, 1.1, 0.2))
		node.add_child(bh)
		var hh: Area3D = _decor_area("HeadHit", Vector3(0, 1.72, 0), Vector3(0.32, 0.32, 0.32))
		node.add_child(hh)
		var sign: Label3D = Label3D.new()
		sign.name = "Sign"
		sign.font_size = 72
		sign.pixel_size = 0.006
		sign.outline_size = 12
		sign.modulate = Color(1.0, 0.95, 0.7)
		sign.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		sign.position = Vector3(0, 2.35, 0)
		node.add_child(sign)


## A hit volume on the decor layer (layer 10): the shot ray passes through it and calls the parent's on_decor_shot.
func _decor_area(n: String, pos: Vector3, size: Vector3) -> Area3D:
	var a: Area3D = Area3D.new()
	a.name = n
	a.collision_layer = 1 << 9
	a.collision_mask = 0
	a.monitoring = false
	a.position = pos
	var cs: CollisionShape3D = CollisionShape3D.new()
	var b: BoxShape3D = BoxShape3D.new()
	b.size = size
	cs.shape = b
	a.add_child(cs)
	return a


## One pad per surface of the data list (a surface in the list = a pad; indoor ones fill rows, outdoor ones the strip).
func _pads() -> void:
	var pads: Dictionary = cfg["pads"]
	var size_m: float = float(pads["size_m"])
	var gap: float = float(pads["gap_m"])
	var rows: Array = pads["row_z"]
	var per_row: int = maxi(1, int((HALL_W - 2.0 - float(pads["x0"])) / (size_m + gap)))
	var node: Node3D = Node3D.new()
	node.name = "SurfacePads"
	gameplay.add_child(node)
	var idx: int = 0
	var out_i: int = 0
	var out: Dictionary = pads["outdoor"]
	for s: Variant in cfg["surfaces"]:
		var row: Dictionary = s
		var pos: Vector3
		if bool(row.get("outdoor", false)):
			pos = Vector3(float(out["x"]) + size_m * 0.5, 0.0, float(out["z0"]) + (size_m + float(out["gap_m"])) * float(out_i) + size_m * 0.5)
			out_i += 1
		else:
			var r: int = floori(float(idx) / float(per_row))
			var c: int = idx % per_row
			var rz: float = float(rows[r]) if r < rows.size() else float(rows[rows.size() - 1]) + float(r - rows.size() + 1) * (size_m + gap)
			pos = Vector3(float(pads["x0"]) + (size_m + gap) * float(c) + size_m * 0.5, 0.0, rz + size_m * 0.5)
			idx += 1
		var body: StaticBody3D = StaticBody3D.new()
		body.name = "Pad_" + str(row["id"])
		body.set_meta("surface", str(row["id"]))
		body.position = pos + Vector3(0, 0.0, 0)
		var cs: CollisionShape3D = CollisionShape3D.new()
		cs.name = "Shape"
		var bs: BoxShape3D = BoxShape3D.new()
		bs.size = Vector3(size_m, 0.04, size_m)
		cs.shape = bs
		body.add_child(cs)
		var mi: MeshInstance3D = MeshInstance3D.new()
		mi.name = "Mesh"
		var bm: BoxMesh = BoxMesh.new()
		bm.size = Vector3(size_m, 0.04, size_m)
		mi.mesh = bm
		mi.material_override = _flat(_col(row.get("color", pads["unknown_color"])))
		body.add_child(mi)
		_label(body, str(row.get("label", str(row["id"]).to_upper())), Vector3(0, 0.03, 0), 0.007, Color(0.08, 0.08, 0.08), true)
		node.add_child(body)


func _perks() -> void:
	var pk: Dictionary = cfg["perks"]
	var perks: Array = (JSON.parse_string(FileAccess.get_file_as_string("res://data/gravelight/perks.json")) as Dictionary)["perks"].keys()
	for i: int in perks.size():
		_node("res://gravelight/world/perk_machine.gd", "Perk_" + str(perks[i]), {"perk_id": StringName(str(perks[i]))},
			Vector3(float(pk["x0"]) + float(pk["pitch"]) * float(i), 0, float(pk["z"])), 180.0, gameplay)


## A wall-buy for every gun (and the grenade and the E-Tool) on the east wall, filled row by row.
func _wall_buys() -> void:
	var ids: Array = (JSON.parse_string(FileAccess.get_file_as_string("res://data/gravelight/weapons.json")) as Dictionary)["weapons"].keys()
	var spots := wall_plan(cfg["wall_buys"], ids)
	for id: String in spots:
		_node("res://gravelight/world/wall_buy.gd", "WallBuy_" + id, {"weapon_id": StringName(id)}, spots[id], 90.0, gameplay)


static func wall_plan(wb: Dictionary, ids: Array) -> Dictionary:
	var weps := ids.duplicate()
	for e: Variant in wb["extra"]:
		weps.append(str(e))
	var rows_y: Array = wb["rows_y"]
	var per_row: int = int(wb["per_row"])
	# The new end column leaves the original eleven columns in their saved spots.
	var end_column: Array = wb.get("end_column", [])
	for id: String in end_column:
		assert(weps.has(id), "Unknown end column item " + id)
		weps.erase(id)
	for row: int in end_column.size():
		weps.insert((row + 1) * per_row - 1, end_column[row])
	assert(weps.size() <= rows_y.size() * per_row, "Gun Feel Gym wall needs more room")
	var spots := {}
	for i: int in weps.size():
		var r: int = floori(float(i) / float(per_row))
		var c: int = i % per_row
		spots[weps[i]] = Vector3(float(wb["x"]), float(rows_y[r]), float(wb["z0"]) + float(wb["pitch"]) * float(c))
	return spots


func _dummies() -> void:
	var holder: Node3D = Node3D.new()
	holder.name = "Dummies"
	holder.set_script(load("res://gravelight/maps/test_gym/gym_dummies.gd"))
	gameplay.add_child(holder)
	for d: Variant in cfg["dummies"]:
		var row: Dictionary = d
		var m: Marker3D = Marker3D.new()
		m.name = str(row["id"])
		m.set_meta("mode", str(row["mode"]))
		var p: Array = row["pos"]
		m.position = Vector3(float(p[0]), float(p[1]), float(p[2]))
		m.rotation.y = deg_to_rad(float(row.get("yaw_deg", 0.0)))
		holder.add_child(m)
		_label(m, str(row["id"]).to_upper() + "\n(" + str(row["mode"]) + ")", Vector3(0, 0.012, 0.0), 0.005, Color(0.9, 0.9, 1.0), true)
	_takedown_dummies()
	var rb: Dictionary = cfg["reset_board"]
	var rp: Array = rb["pos"]
	var board: Node3D = Node3D.new()
	board.set_script(load("res://gravelight/maps/test_gym/gym_reset_board.gd"))
	board.name = "ResetBoard"
	board.position = Vector3(float(rp[0]), float(rp[1]), float(rp[2]))
	board.rotation.y = deg_to_rad(float(rb["yaw_deg"]))
	gameplay.add_child(board)


## Station signs hung high so a clip's wide shot says where it is.
## T-362 (UPDATE 27 section 2): the takedown dummies (a second GymDummies holder) and the props they need (the table).
func _takedown_dummies() -> void:
	var holder: Node3D = Node3D.new()
	holder.name = "TakedownDummies"
	holder.set_script(load("res://gravelight/maps/test_gym/gym_dummies.gd"))
	gameplay.add_child(holder)
	for d: Variant in cfg.get("takedown_dummies", []):
		var row: Dictionary = d
		var m: Marker3D = Marker3D.new()
		m.name = str(row["id"])
		m.set_meta("mode", str(row["mode"]))
		var p: Array = row["pos"]
		m.position = Vector3(float(p[0]), float(p[1]), float(p[2]))
		m.rotation.y = deg_to_rad(float(row.get("yaw_deg", 0.0)))
		holder.add_child(m)
		_label(m, str(row["id"]).substr(3).to_upper() + "
(takedown)", Vector3(0, 0.012, 0.0), 0.005, Color(0.9, 0.9, 1.0), true)
	for pr: Variant in cfg.get("takedown_props", []):
		var row: Dictionary = pr
		var a: Array = row["a"]
		var b: Array = row["b"]
		var box: StaticBody3D = _box("Takedown" + str(row["id"]), Vector3(float(a[0]), float(a[1]), float(a[2])), Vector3(float(b[0]), float(b[1]), float(b[2])), str(row.get("kind", "obstacle")))
		if row.has("fire"):
			_fire(box, row["fire"] as Dictionary, Vector3(float(b[0]) - float(a[0]), float(b[1]) - float(a[1]), float(b[2]) - float(a[2])).abs())


## A prop's glowing coals (the brazier): an emissive slab on top and a shadowless light (row "fire": color, energy,
## range_m, slab_m).
func _fire(box: StaticBody3D, f: Dictionary, size: Vector3) -> void:
	var c: Array = f.get("color", [1.0, 0.45, 0.12]) as Array
	var col: Color = Color(float(c[0]), float(c[1]), float(c[2]))
	var slab: float = float(f.get("slab_m", 0.08))
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = "Coals"
	var bm: BoxMesh = BoxMesh.new()
	bm.size = Vector3(size.x * 0.85, slab, size.z * 0.85)
	mi.mesh = bm
	var m: StandardMaterial3D = StandardMaterial3D.new()
	m.albedo_color = col
	m.emission_enabled = true
	m.emission = col
	m.emission_energy_multiplier = float(f.get("emission", 3.0))
	mi.material_override = m
	mi.position = Vector3(0, size.y * 0.5 + slab * 0.5, 0)
	box.add_child(mi)
	var l: OmniLight3D = OmniLight3D.new()
	l.name = "Glow"
	l.light_color = col
	l.light_energy = float(f.get("energy", 1.5))
	l.omni_range = float(f.get("range_m", 3.0))
	l.shadow_enabled = false
	l.position = Vector3(0, size.y * 0.5 + float(f.get("light_up_m", 0.3)), 0)
	box.add_child(l)


func _signs() -> void:
	var node: Node3D = Node3D.new()
	node.name = "Signs"
	gameplay.add_child(node)
	var st: Dictionary = cfg["stations"]
	for k: String in st.keys():
		var p: Array = st[k]
		var y: float = maxf(float(p[1]), 0.0) + (H - 1.6 if k != "snow" and k != "pit" else 4.0)
		if k == "pit":
			y = 1.6
		_label(node, k.replace("_", " ").to_upper(), Vector3(float(p[0]), y, float(p[2])), 0.007, Color(1.0, 0.95, 0.75), false, true)
