extends RefCounted
## The footprints feed both the alternate navigation bake and the exposed masonry.
const BLOCKS := [
	[Vector3(1.45,0,0), Vector3(3.14,1.85,0.57)],
	[Vector3(0,0,1.71), Vector3(0.62,1.39,3.0)],
	[Vector3(11.94,0,0.46), Vector3(2.37,2.93,1.1)],
	[Vector3(20.98,0,0), Vector3(5.9,1.31,0.64)],
	[Vector3(23.82,0,2.53), Vector3(0.71,2.01,4.5)],
	[Vector3(3.4,0,13.6), Vector3(4.95,1.1,3.64)],
	[Vector3(10.28,0,10.05), Vector3(3.1,1.18,1.74)],
	[Vector3(17.63,0,5.2), Vector3(2.4,1.22,2.75)],
	[Vector3(15.62,0,15.73), Vector3(5.04,1.9,0.64)],
	[Vector3(22.8,0,15.73), Vector3(2.38,1.38,0.64)],
	[Vector3(0.37,0,6.17), Vector3(0.7,1.03,1.98)]
]


const FLOOR_Y := 0.026
const CRATE_UP := Vector3(20.3, FLOOR_Y, 1.18)
const CRATE_HEARTH := Vector3(23.05, FLOOR_Y, 12.15)
const HATCH := Vector3(6.6, 0.0, 5.6)
const RADIO_SHELF := Vector3(4.03, 1.14, 11.54)


## Scatter the six recoverable pages on the cleared strip by the north
## wall, short of the chimney and facing up instead of into the floor.
static func page_position(index: int) -> Vector3:
	return Vector3(4.5 + index * 1.03, FLOOR_Y + 0.004, 1.24 + sin(2.1 * index) * 0.28)


static func loot_position(index: int) -> Vector3:
	return Vector3(13.3 + (index % 6) * 1.32, FLOOR_Y, 13.78 - floorf(index / 6.0) * 1.06)


static func _clear(at: Vector3, radius: float) -> bool:
	if at.x < radius or at.x > 24.0 - radius or at.z < radius or at.z > 16.0 - radius:
		return false
	if at.distance_to(HATCH) < 1.12 + radius or at.distance_to(CRATE_UP) < 1.0 + radius or at.distance_to(CRATE_HEARTH) < 1.0 + radius:
		return false
	var xz := Vector2(at.x, at.z)
	return not Rect2(3.8, 0.52, 6.7, 1.56).grow(radius).has_point(xz) and not Rect2(12.7, 12.2, 7.9, 2.05).grow(radius).has_point(xz)


## Fit a jagged crown to the solid footprint. Each cap overlaps the brick
## course below. Burned joists start inside a wall and rest on the sill.
static func _remnant(g: Node3D, rng: RandomNumberGenerator, p: Vector3, size: Vector3) -> void:
	var long_x := size.x > size.z
	var axis := Vector3.RIGHT if long_x else Vector3.BACK
	var normal := Vector3.BACK if long_x else Vector3.RIGHT
	var length := maxf(size.x, size.z)
	var width := minf(size.x, size.z)
	var wall := width < 1.3
	var material := "brick_cellar" if wall else "rock_dark"
	var sill := size.y * (0.77 if wall else 0.63)
	Props.obox(g, p + Vector3.UP * sill * 0.5, Vector3(size.x, sill, size.z), material)
	var count := ceili(length / 0.52)
	var step := length / count
	var crest := rng.randf_range(-0.3, 0.3)
	for i in count:
		var u := (i + 0.5) / count - 0.5
		var height := size.y - absf(u - crest) * (size.y - sill) + rng.randf_range(-0.065, 0.09)
		var base := p + axis * (length * u)
		var cap := maxf(0.09, height - sill)
		var cut := axis * (step - 0.002) + normal * (width * rng.randf_range(0.89, 1.0))
		Props.obox(g, base + Vector3.UP * (sill + cap * 0.5 - 0.035), cut + Vector3.UP * (cap + 0.07), material)
		for j in (1 if wall else 3):
			var offset := normal * rng.randf_range(-0.34, 0.34) * width
			Props.obox(g, base + offset + Vector3.UP * (sill + cap), Vector3(0.43, 0.17, 0.24),
					"brick_cellar" if rng.randf() < 0.65 else "rock_dark", Vector3(rng.randf_range(-18, 18), rng.randf_range(0, 180), 8))
	# A broken timber descending into the pile instead of a straight,
	# unsupported lintel spanning every block.
	var end := p + axis * length * 0.42 + normal * width * 0.35
	var start := p - axis * length * 0.32 - normal * width * 0.24
	Props.strut(g, start + Vector3.UP * (size.y + 0.06), end + Vector3.UP * (sill - 0.12), 0.19, "beam")
	if wall and size.y > 1.6:
		Props.strut(g, start, start + Vector3(0.09, size.y + 0.43, 0.06), 0.15, "char")
	for i in 30:
		var at := p + Vector3(cos(i) * size.x, 0, sin(i) * size.z) * rng.randf_range(0.46, 0.84)
		if _clear(at, 0.29):
			Props.obox(g, at + Vector3.UP * 0.052, Vector3(rng.randf_range(0.19, 0.48), 0.17, 0.26),
					"rock_dark" if i % 3 else "brick_cellar", Vector3(11, i * 53, i % 17))


## The two stair annexes survive with their own roof colliders. The wall
## their exposed edges used to rest on belonged to the inn.
static func _annex_edges(g: Node3D) -> void:
	for edge: Vector4 in [Vector4(-0.06, 7.99, 16.13, 2.8), Vector4(24.08, 10.0, 16.12, 3.0)]:
		var x := edge.x
		for z: float in [edge.y, edge.z]:
			Props.strut(g, Vector3(x, 0, z), Vector3(x, edge.w, z), 0.16, "beam")
		Props.block(g, Vector3(x - 0.12, edge.w - 0.19, edge.y - 0.13), Vector3(x + 0.12, edge.w + 0.04, edge.z + 0.13), "beam")
	# The generator classified both roof skins as part of the old inn.
	Props.block(g, Vector3(-3.15, 2.8, 7.85), Vector3(0, 3.0, 18.65), "roof")
	Props.block(g, Vector3(24, 3.0, 9.85), Vector3(28.15, 3.2, 19.0), "roof")


## Salvaged counter against the northern face of the west stair rubble.
## The two braces are embedded in its masonry and clear of the hatch.
static func _radio_shelf(g: Node3D) -> void:
	Props.obox(g, RADIO_SHELF + Vector3.DOWN * 0.055, Vector3(3.04, 0.11, 0.72), "beam")
	for dx: float in [-1.15, 1.15]:
		var foot := RADIO_SHELF + Vector3(dx, -0.73, 0.52)
		Props.strut(g, foot, RADIO_SHELF + Vector3(dx, -0.08, -0.21), 0.11, "beam")
		Props.strut(g, foot, RADIO_SHELF + Vector3(dx, -0.06, 0.27), 0.16, "char")


static func build(root: Node3D, live_collapse := false) -> void:
	var g := Node3D.new()
	g.name = "BurnScar"
	var rng := RandomNumberGenerator.new()
	rng.seed = 802
	# The original cellar lid and the bar hatch remain usable under the scar.
	for bounds: Vector4 in [Vector4(0,0,6.15,16), Vector4(7.05,0,24,16), Vector4(6.15,0,7.05,5.15), Vector4(6.15,6.05,7.05,16)]:
		Props.block(g,Vector3(bounds.x,0,bounds.y),Vector3(bounds.z,FLOOR_Y,bounds.w),"rock_floor")
	_annex_edges(g)
	_radio_shelf(g)
	for row: Array in BLOCKS:
		var p: Vector3 = row[0]
		var size: Vector3 = row[1]
		var obstacle := StaticBody3D.new()
		obstacle.position = p + Vector3.UP * size.y * 0.5
		g.add_child(obstacle)
		var collider := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = size
		collider.shape = box
		obstacle.add_child(collider)
		_remnant(g, rng, p, size)
	for i in 92:
		var at := Vector3(rng.randf_range(0.7, 23.5), FLOOR_Y + 0.017, rng.randf_range(0.4, 15.6))
		var length := rng.randf_range(0.22, 1.62)
		if _clear(at, length * 0.52):
			Props.obox(g, at, Vector3(length, 0.066, 0.13), "char" if i % 3 else "beam", Vector3(2, i * 29, -3))
	for at: Vector3 in [Vector3(3,1.02,13), Vector3(17.9,1.14,5), Vector3(11.9,2.85,0.4), Vector3(10,1.09,10)]:
		Props.obox(g, at + Vector3.DOWN * 0.28, Vector3(0.98, 0.56, 0.7), "rock_dark")
		for i in 7:
			var point := at + Vector3(0.37 * sin(i * 1.8), 0.04, 0.25 * cos(i))
			Props.obox(g, point, Vector3(0.15, 0.12, 0.09), "ember", Vector3(i * 7, i * 13, 0))
		if DisplayServer.get_name() != "headless":
			Props.flames(g, at, 0.75, 1.0, 20)
			Props.smoke(g, at + Vector3.UP, 1.04, 4.2, 24)
			Props.embers(g, at, 0.7, 8)
			var light := OmniLight3D.new()
			g.add_child(light)
			light.position = at + Vector3.UP * 0.64
			light.light_color = Color("ff772b")
			light.light_energy = 3.4
			light.omni_range = 6.4
			light.omni_attenuation = 0.92
	Props.bake(g)
	root.add_child(g)
	# Rejoining players see the settled site without a second debris shower.
	if not live_collapse or DisplayServer.get_name() == "headless":
		return
	# Toss a limited number of beams and stones. The permanent rubble
	# matches the navigation mesh, loose fragments only hit the scenery.
	for i in 22:
		var chip := RigidBody3D.new()
		chip.collision_layer = 0
		chip.collision_mask = 1
		var at := Vector3(rng.randf_range(3,21),rng.randf_range(3.1,5.4),rng.randf_range(2,13))
		chip.position = at
		var collider := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = Vector3(1.63,0.16,0.18) if i%4==0 else Vector3(0.42,0.28,0.32)
		collider.shape = shape
		chip.add_child(collider)
		Props.obox(chip,Vector3.ZERO,shape.size,"beam" if i%4==0 else "brick_cellar")
		g.add_child(chip)
		chip.linear_velocity = (at-Vector3(12,0,8)).normalized()*6+Vector3.UP*rng.randf_range(1,6)
		chip.angular_velocity = Vector3(1,i%5,3)
		g.get_tree().create_timer(5+i*0.12).timeout.connect(chip.queue_free)
