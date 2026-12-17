extends RefCounted
## The Deep has flat, 8 m bays joined by explicit links. Rasterize only
## the floor, so beams, shelves and cart tops never become walkable islands.

const STEP := 0.25  # Crossroads navigation cell size
const CLEARANCE := 0.4  # ordinary zombie radius plus steering room
const NEIGHBORS := [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]


static func build(cell: Node3D, width: float, obstacles: Array[AABB]) -> void:
	var origin := Vector2(1.0 - width, -3.0)
	var size := Vector2i(-origin * (2.0 / STEP))
	var free := PackedByteArray()
	free.resize(size.x * size.y)
	free.fill(1)
	for box: AABB in obstacles:
		var footprint := Rect2(Vector2(box.position.x, box.position.z) - origin, Vector2(box.size.x, box.size.z)).grow(CLEARANCE)
		var lo := Vector2i((footprint.position / STEP).floor()).max(Vector2i.ZERO)
		var hi := Vector2i((footprint.end / STEP).ceil()).min(size)
		for z: int in range(lo.y, hi.y):
			for x: int in range(lo.x, hi.x):
				free[z * size.x + x] = 0
	_keep_main_floor(free, size)

	# Combine identical rows and columns. Carry every cut across the entire
	# bay so neighboring polygons share full edges, never T-junctions.
	var xs := PackedInt32Array([0])
	var zs := PackedInt32Array([0])
	for x: int in range(1, size.x):
		for z: int in size.y:
			var i := z * size.x + x
			if free[i] != free[i - 1]:
				xs.append(x)
				break
	for z: int in range(1, size.y):
		for x: int in size.x:
			var i := z * size.x + x
			if free[i] != free[i - size.x]:
				zs.append(z)
				break
	xs.append(size.x)
	zs.append(size.y)

	var vertices := PackedVector3Array()
	var indices := {}
	var faces: Array[PackedInt32Array] = []
	for j: int in zs.size() - 1:
		for i: int in xs.size() - 1:
			if free[zs[j] * size.x + xs[i]] == 0:
				continue
			var face := PackedInt32Array()
			for corner: Vector2i in [Vector2i(xs[i], zs[j]), Vector2i(xs[i+1], zs[j]),
					Vector2i(xs[i+1], zs[j+1]), Vector2i(xs[i], zs[j+1])]:
				if not indices.has(corner):
					indices[corner] = vertices.size()
					vertices.append(Vector3(origin.x + corner.x * STEP, 0, origin.y + corner.y * STEP))
				face.append(indices[corner])
			faces.append(face)
	if faces.is_empty():
		push_error("No clear mine floor in %s" % cell.name)
		return
	var mesh := NavigationMesh.new()
	mesh.vertices = vertices
	for face: PackedInt32Array in faces:
		mesh.add_polygon(face)
	var region := NavigationRegion3D.new()
	region.navigation_mesh = mesh
	cell.add_child(region)


## Only edge-connected tiles are traversable. Discard isolated pockets
## behind the dressing so an agent can't snap onto a separate island.
static func _keep_main_floor(free: PackedByteArray, size: Vector2i) -> void:
	var main: Array[Vector2i] = []
	var bounds := Rect2i(Vector2i.ZERO, size)
	for z: int in size.y:
		for x: int in size.x:
			if free[z * size.x + x] == 0:
				continue
			var island: Array[Vector2i] = [Vector2i(x, z)]
			free[z * size.x + x] = 0
			var cursor := 0
			while cursor < island.size():
				for step: Vector2i in NEIGHBORS:
					var p := island[cursor] + step
					if bounds.has_point(p) and free[p.y * size.x + p.x] != 0:
						free[p.y * size.x + p.x] = 0
						island.append(p)
				cursor += 1
			if island.size() > main.size():
				main = island
	for p: Vector2i in main:
		free[p.y * size.x + p.x] = 1
