extends Node3D
## Rigid, metre-scale GLBs. The armoured vehicle owns collision and aiming.
## Level changes swap six meshes in place, preserving aim and recoil.
const DATA := "res://data/gravelight/front_armour_art.json"
const FOLDER := "res://assets/ours/world/front_armour/"
const RADIUS := 0.51
const AXLE_HEIGHT := 0.564
const ROAD_RADIUS := 0.386

var turret: Node3D
var mantlet: Node3D
var barrel: Node3D
var muzzle: Node3D
var rear: Node3D
var model: Node3D
var wheels: MultiMesh
var tracks: MultiMesh
var _cfg: Dictionary
var _levels: Array[Dictionary] = []
var _level := -1
var _travel := 0.0
var _wheel_angle := 0.0


static func build(root: Node3D, kind: String) -> Node3D:
	var art := new()
	art.name = "Armour"
	root.add_child(art)
	art._setup(kind)
	return art


func _setup(kind: String) -> void:
	_cfg = GLData.load_json(DATA)[kind]
	for suffix: String in ["", "_lod1", "_lod2"]:
		var path := FOLDER + kind + "/model" + suffix + ".glb"
		if not ResourceLoader.exists(path):
			break
		var source := (load(path) as PackedScene).instantiate() as Node3D
		var meshes := {}
		for piece in WorldArt.meshes(source):
			WorldArt._map_mesh(piece.mesh)
			meshes[piece.name] = piece.mesh
		_levels.append(meshes)
		if model == null:
			model = source
			add_child(model)
		else:
			source.free()
	if model == null:
		# Preserve gameplay sockets in development checkouts before asset import.
		push_warning("Missing heavy armour GLB for " + kind)
		var t: Array = _cfg.turret
		var m: Array = _cfg.mantlet
		turret = _socket(self, Vector3(t[0], t[1], t[2]))
		mantlet = _socket(turret, Vector3(m[0], m[1], m[2]) - turret.position)
		barrel = _socket(mantlet, Vector3.ZERO)
		muzzle = _socket(barrel, Vector3(0, 0, float(_cfg.muzzle_z) - m[2]))
		rear = _socket(self, Vector3(0, 1.18, _cfg.rear_z))
		return
	turret = WorldArt.part(model, "Turret")
	mantlet = WorldArt.part(model, "Mantlet")
	barrel = WorldArt.part(model, "Barrel")
	muzzle = WorldArt.part(model, "Muzzle")
	rear = WorldArt.part(model, "Rear")
	wheels = _batch("RoadWheel", 2 * int(_cfg.wheel_count))
	tracks = _batch("TrackLink", 2 * int(_cfg.link_count))
	_set_level(0)


static func _socket(parent: Node3D, at: Vector3) -> Node3D:
	var node := Node3D.new()
	node.position = at
	parent.add_child(node)
	return node


func _batch(key: String, count: int) -> MultiMesh:
	# Repeated parts ship once in the GLB and draw in two batches per tank.
	WorldArt.part(model, key).free()
	var batch := MultiMeshInstance3D.new()
	batch.name = key + "s"
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.instance_count = count
	batch.multimesh = mm
	if key == "TrackLink":
		batch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(batch)
	return mm


func _set_level(level: int) -> void:
	_level = mini(level, _levels.size() - 1)
	var set_mesh := _levels[_level]
	for piece in WorldArt.meshes(model):
		piece.mesh = set_mesh[piece.name]
	wheels.mesh = set_mesh.RoadWheel
	tracks.mesh = set_mesh.TrackLink
	# Beyond the first cut the continuous tread carcass supplies the silhouette.
	tracks.visible_instance_count = -1 if _level == 0 else 0
	_pose()


func drive(mps: float, dt: float) -> void:
	if model == null:
		return
	var camera := get_viewport().get_camera_3d() if is_inside_tree() else null
	if camera != null:
		var d := camera.global_position.distance_to(global_position)
		var lod := int(d > float(_cfg.lod_m[0])) + int(d > float(_cfg.lod_m[1]))
		if mini(lod, _levels.size() - 1) != _level:
			_set_level(lod)
	if is_zero_approx(mps) or dt <= 0:
		return
	_travel = fposmod(_travel + mps * dt, _length())
	_wheel_angle = fposmod(_wheel_angle - mps * dt / ROAD_RADIUS, TAU)
	if _level < 2:
		_pose()


func _length() -> float:
	return 4.0 * float(_cfg.track_end) + TAU * RADIUS


func _pose() -> void:
	var count := int(_cfg.wheel_count)
	var edge := float(_cfg.road_end)
	var x := float(_cfg.track_x)
	for i in count:
		var z := lerpf(-edge, edge, float(i) / (count - 1))
		var lane := x + float(_cfg.axle_offset) * (1 if i % 2 else -1)
		var spin := Basis(Vector3.RIGHT, _wheel_angle + i)
		wheels.set_instance_transform(i, Transform3D(spin, Vector3(lane, 0.496, z)))
		wheels.set_instance_transform(i + count, Transform3D(spin * Basis(Vector3.UP, PI), Vector3(-lane, 0.496, z)))
	if _level != 0:
		return
	var links := int(_cfg.link_count)
	var run := _length()
	var end := float(_cfg.track_end)
	for i in links:
		var off := fposmod(run * i / links + _travel, run)
		var side := 1.0
		if off >= run * 0.5:
			side = -1.0
			off -= run * 0.5
		var arc := maxf(off - end * 2.0, 0.0) / RADIUS
		var y := AXLE_HEIGHT - side * cos(arc) * RADIUS
		var z := side * (minf(off - end, end) + sin(arc) * RADIUS)
		var xf := Transform3D(Basis(Vector3.RIGHT, -arc if side > 0 else -arc - PI), Vector3(x, y, z))
		tracks.set_instance_transform(i, xf)
		xf.origin.x = -x
		tracks.set_instance_transform(i + links, xf)
