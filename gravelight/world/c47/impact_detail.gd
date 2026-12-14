extends RefCounted
## Site coordinates are level, with the tail pointing along +Z. The cabin alone
## rolls with the airframe. Keep the forest cut, ground scar and debris aligned.
const Batch = preload("res://gravelight/world/detail_batch.gd")
const SITE := Transform3D(Basis(Vector3.UP, deg_to_rad(28.0)), Vector3(46, 0, 6))


static func in_cut(world: Vector3) -> bool:
	var p := world * SITE
	return p.z > 17.0 and p.z < 78.0 and absf(p.x) < 9.8 - p.z * 0.042 + sin(p.z * 0.7)


static func bare_ground(world: Vector3) -> bool:
	var p := world * SITE
	return Vector2(p.x * 1.38, p.z).length() < 8.5 or (p.z > 0.0 and p.z < 26.0 and absf(p.x) < 2.1)


static func break_trees(root: Node3D, trees: Array[Transform3D], species: String) -> Array[Transform3D]:
	var standing: Array[Transform3D] = []
	var batch := Batch.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 4107 if species == "spruces" else 321
	for xf in trees:
		var p := xf.origin
		if not in_cut(p):
			standing.append(xf)
			continue
		# Keep the road and both shoulders clear.
		if absf(p.z - 40.0) < 4.6:
			continue
		var d := rng.randf_range(0.31, 0.58)
		var top := p + Vector3.UP * rng.randf_range(0.48, 2.3)
		var lean := -SITE.basis.z.rotated(Vector3.UP, rng.randf_range(-0.68, 0.68))
		top += lean * d * 0.55
		batch.pole(p + Vector3.DOWN * 0.24, top, d, "beam")
		batch.pole(top, top + Vector3.UP * 0.045, d * 0.84, "pine")
		for i in 7:
			var radial := lean.rotated(Vector3.UP, i * 0.9)
			var base := top + radial * d * 0.34
			batch.pole(base - Vector3.UP * 0.1, base + lean * 0.12 + radial * rng.randf_range(-.075,.17) + Vector3.UP * rng.randf_range(0.05, 0.52), d * 0.16, "pine")
		var foot := p + Vector3.UP * d * 0.52 + lean * (d + 0.26)
		var end := foot + lean * rng.randf_range(3.1, 6.7)
		if absf(end.z - 40.0) < 4.6 or end.x < 60.0:
			continue
		batch.pole(foot, end, d * 0.82, "beam")
		batch.pole(foot, foot - lean * 0.045, d * 0.69, "pine")
		batch.pole(foot + Vector3.UP * d * 0.34, end + Vector3.UP * d * 0.34, d * 0.34, "snow")
		for i in 6:
			var a := foot.lerp(end, rng.randf_range(0.22, 0.98))
			var b := a + lean.rotated(Vector3.UP, 1.2 if i % 2 else -1.2) * rng.randf_range(0.5, 1.6)
			batch.pole(a, b + Vector3.UP * rng.randf_range(0.0, 0.6), 0.105, "beam")
	if standing.size() != trees.size():
		var debris := Props.group(root, "Windfall_" + species, Vector3.ZERO)
		batch.emit(debris, 130.0)
	return standing


## The last solitary snag is baked into two meshes (trunk and upper
## branches) away from the instanced forest. Select only meshes contained
## by its crown, before ShadowProxies builds, and retain the 1.6 m blocker.
static func break_field_tree(map: Node3D) -> void:
	var batches := map.get_node_or_null("StaticBatches")
	if batches == null or map.has_node("WingSnag"):
		return
	var base := Vector3(55,0,30)
	var tree := AABB(base + Vector3(-1.45,-.1,-1.45),Vector3(2.9,8.3,2.9))
	for child in batches.get_children():
		var mesh := child as MeshInstance3D
		if mesh == null or mesh.mesh == null:
			continue
		var bounds := mesh.transform * mesh.get_aabb()
		if bounds.end.y > 2.4 and tree.encloses(bounds):
			mesh.hide()
	var g := Props.group(map, "WingSnag", base)
	var batch := Batch.new()
	var top := Vector3(-.1,1.52,-.1)
	batch.pole(Vector3.ZERO,top,.51,"beam")
	batch.pole(top,top+Vector3.UP*.042,.46,"pine")
	for i in 9:
		var offset := Vector3.RIGHT.rotated(Vector3.UP,i*TAU/9.0)*.17
		var tip: Vector3 = top + offset * 1.24 + Vector3(-.085,.1 + .31 * pow(sin(i*1.8),2),-.1)
		batch.pole(top + offset - Vector3.UP*.18,tip,.097,"pine")
	# A sheared length of the trunk against the detached wing.
	var foot := Vector3(-.54,.24,-.45)
	var end := Vector3(-2.85,.19,-3.29)
	batch.pole(foot,end,.4,"beam")
	batch.pole(foot,foot + Vector3(.052,0,.057),.34,"pine")
	batch.pole(foot + Vector3.UP*.16,end + Vector3.UP*.16,.134,"snow")
	batch.pole(foot.lerp(end,.5),Vector3(-2.53,.46,-1.4),.115,"beam")
	batch.emit(g,155.0)


static func dress(site: Node3D) -> void:
	var hull := Props.group(site, "AirframeTrim", Vector3.ZERO)
	hull.rotation.z = deg_to_rad(-8.0)
	var batch := Batch.new()
	for side: float in [-1.0, 1.0]:
		# Raised, bevel-cornered metal window gaskets. Skip the missing skin.
		for z: float in [-3.7, -2.75, -1.8, -0.85, 0.1, 1.05, 2.0, 2.95, 4.6]:
			if (side > 0 and (z < -2.4 or (z >= 2.0 and z < 4.0))) or (side < 0 and z > 3.0):
				continue
			var loop := PackedVector2Array([Vector2(-.19,-.24), Vector2(.19,-.24), Vector2(.25,-.18),
				Vector2(.25,.18), Vector2(.19,.24), Vector2(-.19,.24), Vector2(-.25,.18), Vector2(-.25,-.18)])
			for i in loop.size():
				var a := loop[i]
				var b := loop[(i + 1) % loop.size()]
				batch.pole(Vector3(side * (1.435 - a.y * 0.08), 1.45 + a.y, z + a.x),
					Vector3(side * (1.435 - b.y * 0.08), 1.45 + b.y, z + b.x), 0.048, "iron")
		# Sliding cockpit frame and the drip rail.
		for z: float in [-6.42, -5.86, -5.14]:
			batch.pole(Vector3(side * 1.41, 1.4, z), Vector3(side * 1.23, 2.23, z), 0.075, "steel")
		batch.box(Vector3(side * 1.23, 2.23, -5.78), Vector3(.09,.08,1.41), "wreck")
		# Cabin wiring, clamps, shielded service lights, and tie-down fittings.
		var x := 0.72 * side
		batch.pole(Vector3(x,2.42,-5.1), Vector3(x,2.42,5.87), .045, "iron")
		for z: float in [-4.72, -2.25, 0.22, 2.69, 5.16]:
			batch.box(Vector3(x,2.48,z), Vector3(.09,.19,.055), "steel")
			batch.box(Vector3(side * 0.91,.165,z), Vector3(.21,.045,.16), "iron")
			batch.pole(Vector3(side * .91,.2,z-.055), Vector3(side * .91,.2,z+.055), .033, "brass")
		for z: float in [-2.25, 2.69]:
			batch.box(Vector3(x,2.365,z), Vector3(.18,.095,.43), "iron")
			batch.pole(Vector3(x,2.32,z-.16), Vector3(x,2.32,z+.16), .083, "bulb_warm")
			for i in range(-2,3):
				batch.box(Vector3(x,2.285,z + i*.067), Vector3(.105,.018,.013), "steel")
	# The crushed windscreen folds back from the nose. Recessed lower
	# corners keep the bay open and the frame firmly on the skin.
	for side: float in [-1.0, 1.0]:
		var lower := Vector3(.98*side,1.13,-7.9)
		var upper := Vector3(1.01*side,2.27,-7.31)
		batch.pole(lower, upper,.084,"wreck")
		batch.pole(lower, Vector3(0,1.15,-8.26),.079,"steel")
		batch.pole(upper,Vector3(0,2.63,-7.29),.09,"wreck")
		batch.pole(Vector3(1.407*side,1.4,-6.52), Vector3(1.407*side,1.4,-5.06),.066,"iron")
		# Lapped patch panels under the cockpit.
		batch.box(Vector3(1.433*side,.86,-5.61),Vector3(.052,.54,1.27),"wreck")
		for row: float in [.64,1.08]:
			for i in 8:
				var p := Vector3(1.456 * side,row,-6.17 + i*.16)
				batch.pole(p, p + Vector3.RIGHT * side * .016,.029,"steel")
	batch.pole(Vector3(0,1.15,-8.26), Vector3(.028,2.63,-7.29),.068,"iron")
	Props.stencil(hull, Vector3(1.48,.87,-5.6), -90, "KQ  913", 46,Color("d6d3b3"),.0048)
	# Folded jambs and exposed grab rails either side of the door. Leave both exits open.
	for z: float in [2.14, 4.07]:
		batch.box(Vector3(1.413, 1.08, z), Vector3(.095,1.8,.115), "steel")
		batch.box(Vector3(1.47, 1.07, z), Vector3(.036,1.75,.052), "yellow_paint")
		batch.pole(Vector3(1.57,.68,z), Vector3(1.57,1.47,z), .047, "iron")
		for y: float in [.68,1.47]:
			batch.pole(Vector3(1.40,y,z), Vector3(1.57,y,z), .052, "iron")
	batch.box(Vector3(1.3,.14,3.1), Vector3(.36,.06,1.92), "steel_grate")
	batch.emit(hull, 35.0)
	var ground := Batch.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 348
	for i in 46:
		var z := rng.randf_range(10.0, 29.0)
		var x := rng.randf_range(2.3, 5.8) * (1.0 if i % 2 else -1.0)
		var a := Vector3(x, .055, z)
		var b := a + Vector3(rng.randf_range(-.55,.55),0,-rng.randf_range(.32,1.65))
		ground.pole(a, b, rng.randf_range(.041,.12), "beam" if i % 4 else "pine")
		if i % 3 == 0:
			ground.pole(a.lerp(b,.55), b + Vector3(.28,.19,0), .051, "beam")
	ground.emit(Props.group(site, "TimberDrag", Vector3.ZERO), 65.0)
