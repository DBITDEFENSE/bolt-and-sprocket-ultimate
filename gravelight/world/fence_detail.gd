extends RefCounted
## Crossroads' baked split rails. Use the original per-run posts as anchors,
## never connect across the gaps for doors, horse tracks and zombie spawns.
const Batch = preload("res://gravelight/world/detail_batch.gd")
const Impact = preload("res://gravelight/world/c47/impact_detail.gd")


static func dress(map: Node3D) -> void:
	for path: String in ["Dressing/Grounds", "Dressing/Yard"]:
		var root := map.get_node_or_null(path) as Node3D
		if root == null or root.has_node("Timberwork"):
			continue
		var sections: Dictionary = {}
		var detail := Props.group(root, "Timberwork", Vector3.ZERO)
		var runs := 0
		for node in root.get_children():
			var baked := node as BakedMultiMesh
			if baked == null or baked.transforms.is_empty():
				continue
			var size := baked.transforms[0].basis.get_scale()
			if is_equal_approx(size.x, 0.1) and is_equal_approx(size.z, 0.08):
				baked.hide() # rails
				continue
			if not (is_equal_approx(size.y, 2.45) or is_equal_approx(size.y, 1.3)):
				continue
			baked.hide()
			runs += 1
			var posts := baked.transforms
			var center := posts[0].origin.lerp(posts[-1].origin, .5)
			var sector := Vector2i(floori(center.x / 32.0), floori(center.z / 32.0))
			if not sections.has(sector):
				sections[sector] = Batch.new()
			_run(sections[sector], posts, size.y > 2.0)
		detail.set_meta("runs", runs)
		for cell: Vector2i in sections:
			var group := Props.group(detail, "Run_%d_%d" % [cell.x, cell.y], Vector3.ZERO)
			sections[cell].emit(group, 185.0)


static func _run(batch: Batch, posts: Array[Transform3D], tall: bool) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(posts[0].origin)
	var anchors: Array[Vector3] = []
	var heights: Array[float] = []
	for i in posts.size():
		var p := posts[i].origin
		p.y -= 1.17 if tall else 0.6
		var height := (2.38 if tall else 1.26) + rng.randf_range(-.055,.055)
		if Impact.in_cut(p):
			height *= rng.randf_range(.58, .82)
		anchors.append(p)
		heights.append(height)
		var end := i == 0 or i == posts.size() - 1
		var w := 0.212 if end else .172
		var top := p + Vector3.UP * height
		batch.box((p + top) * .5, Vector3(w,height + .12,w), "beam")
		batch.box(top + Vector3.UP * .073, Vector3(w+.033,.062,w+.033), "snow")
		batch.box(top - Vector3.UP * .046, Vector3(w+.022,.065,w+.022), "iron")
		if end:
			batch.box(p + Vector3.UP * .16, Vector3(w+.039,.32,w+.039), "iron")
	for i in range(1, posts.size()):
		var p := anchors[i-1]
		var q := anchors[i]
		var normal := (q-p).normalized().cross(Vector3.UP)
		var battered := Impact.in_cut(p.lerp(q,.5))
		var tiers := 4 if tall else 2
		for j in tiers:
			var fraction := lerpf(.23 if tall else .34, .84, j / float(tiers - 1))
			var a := p + Vector3.UP * heights[i-1] * fraction
			var b := q + Vector3.UP * heights[i] * fraction
			var offset := normal * (.09 if j % 2 == 0 else -.09)
			a += offset
			b += offset
			if battered and j == tiers - 1:
				# Snapped rails point back into the skid, with a continuous low
				# rail below them marking the solid boundary.
				var splinter := a.lerp(b,.54) + Vector3(.22,-.27,0)
				batch.span(a, splinter, .145,.084, "planks")
				batch.span(splinter, splinter + (b - a)*.09, .064,.057, "pine")
				batch.span(b, b.lerp(a,.26) + Vector3(.16,.18,0), .135,.072, "beam")
				continue
			batch.span(a,b,.139,.088,"planks" if rng.randf() > .19 else "beam")
			if j == tiers - 1 or rng.randf() < .37:
				batch.span(a + Vector3.UP*.078, b + Vector3.UP*.078, .036,.099,"snow")
			for pt: Vector3 in [a.lerp(b,.041), b.lerp(a,.041)]:
				batch.box(pt, Vector3(.046,.046,.046) + normal.abs()*.063, "iron")
		if not battered and (i == 1 or i == posts.size()-1 or i % 3 == 0):
			var a := p + Vector3.UP * heights[i-1] * .24
			var b := q + Vector3.UP * heights[i] * .83
			if i % 2 == 0:
				a.y = p.y + heights[i-1] * .83
				b.y = q.y + heights[i] * .24
			batch.span(a,b,.113,.085,"beam")
