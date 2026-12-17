extends GutTest
const Cycle := preload("res://gravelight/world/rocket/impact_cycle.gd")
const Chart := preload("res://gravelight/world/rocket/strike_chart.gd")
const Damage := preload("res://gravelight/world/rocket/surface_damage.gd")
const Plume := preload("res://gravelight/world/rocket/impact_plume.gd")


func test_rock_cluster_keeps_every_transform_without_individual_mesh_nodes() -> void:
	const Earth := preload("res://gravelight/world/rocket/impact_ground.gd")
	var scar := Node3D.new()
	add_child_autofree(scar)
	var poses := [Transform3D.IDENTITY, Transform3D(Basis.from_scale(Vector3(0.5,0.2,0.1)), Vector3(3,0,-1))]
	Earth._debris(scar, "char", [])
	assert_eq(scar.get_child_count(), 0)
	Earth._debris(scar, "rock_dark", poses)
	assert_eq(scar.get_child_count(), 1)
	var cluster := scar.get_child(0) as MultiMeshInstance3D
	assert_eq(cluster.multimesh.instance_count, poses.size())
	assert_eq(cluster.material_override, Mats.get_mat("rock_dark"))
	# The dummy renderer returns identity for every transform read. Run this
	# comparison in a real rendering backend as part of the Vulkan suite.
	if DisplayServer.get_name() != "headless":
		for i in poses.size():
			assert_true(cluster.multimesh.get_instance_transform(i).is_equal_approx(poses[i]))


func test_approach_accelerates_and_rejoins_on_the_same_frame() -> void:
	assert_eq(Cycle.NOTICE, 5.0)
	assert_eq(Cycle.DESCENT, 0.9)
	var at := Vector3(15.0, 7.1, 10.0)
	var start := Cycle.approach(at, Cycle.DESCENT)
	var midway := Cycle.approach(at, Cycle.DESCENT / 2.0)
	var finish := Cycle.approach(at, 0.0)
	assert_eq(Cycle.approach(at, Cycle.NOTICE), start)
	assert_gt(midway.y - finish.y, start.y - midway.y)
	assert_eq(finish, at + Vector3.UP * 13.9)
	assert_eq(Cycle.approach(at, -0.05), finish)
	for fps in [30, 60, 120]:
		var remaining: float = Cycle.DESCENT
		for i in roundi(fps * Cycle.DESCENT):
			remaining -= 1.0/fps
		assert_lt(Cycle.approach(at, remaining).distance_to(finish), .001)


func _strike(strength: float, density: float, ground := true) -> Plume:
	var fx := Plume.new()
	add_child_autofree(fx)
	fx.strike_fx = true
	fx.ground = ground
	fx.punch = strength
	fx.density = density
	fx._build()
	return fx


func test_strike_fan_is_immediate_scales_down_and_clears() -> void:
	var full := _strike(1.0, 1.0)
	var low := _strike(1.0, 0.3, false)
	assert_null(low.wave, "no hovering ring after cutting a roof")
	assert_null(full.light, "shared blast pool owns the only light")
	assert_gt(full.spray.multimesh.instance_count, low.spray.multimesh.instance_count)
	assert_gt(full.flights[0].instance_count, low.flights[0].instance_count)
	assert_gt(full.lobes.size(), low.lobes.size())
	full._process(0.15)
	assert_true(full.wave.visible and full.spray.visible)
	assert_true(full.lobes.back().visible, "the last cloud is out within 150 ms")
	full._process(1.0)
	assert_false(full.wave.visible or full.spray.visible)
	full._process(0.7)
	for batch in full.flights:
		assert_eq(batch.visible_instance_count, 0)


func test_quiet_landing_and_secondary_debris_do_not_repeat_the_flash_or_audio() -> void:
	var quiet := _strike(0.0, 1.0)
	quiet._process(0.5)
	assert_null(quiet.spray)
	assert_null(quiet.light)
	assert_null(quiet.wave)
	assert_eq(quiet.flights.size(), 1, "no glowing streaks")
	for kind in ["crossroads", "crossroads_quiet", "crossroads_rubble"]:
		var row := Effects.blast.kind_row(kind, 24.0)
		assert_eq(row.kind, kind)
		assert_eq(int(row.shake), 0, "camera impulse belongs to the local mix")
		assert_false(row.sound.has("crack") or row.sound.has("rumble"))
		if kind != "crossroads":
			assert_eq(int(row.screen), 0)
			assert_eq(int(row.light), 0)


func test_exactly_once_every_eighth_round() -> void:
	var last := 0
	var seen := []
	for round_id in range(0, 42):
		if Cycle.due(round_id,last):
			last = round_id
			seen.append(round_id)
			assert_false(Cycle.due(round_id,last))
	assert_eq(seen,[8,16,24,32,40])
	assert_false(Cycle.due(8,16))


func test_random_points_cover_the_surface_and_never_land_in_blank_margins() -> void:
	var data := MapData.for_map(Chart.HOME)
	var rng := RandomNumberGenerator.new()
	rng.seed = 22
	var previous := Vector2.INF
	var districts := {}
	var valid := true
	for i in 512:
		var point := Cycle.pick(data, rng, previous)
		valid = valid and Chart.on_chart(data,point) and point.distance_to(previous) >= 11.99
		previous = point
		districts[data.zone_at(Vector3(point.x,0.35,point.y))] = true
	assert_true(valid)
	for name_ in ["TAPROOM","YARD","STABLE","GROUNDS","HALLE_EINS","HALLE_ZWEI","FLUGFELD","STELLUNG","KIRCHE","FRIEDHOF"]:
		assert_true(districts.has(name_),name_)
	assert_false(districts.has("KRYPTA"))
	assert_false(Cycle.pick(MapData.new(),rng).is_finite())


func test_cut_keeps_texture_coordinates_and_intact_surface_area() -> void:
	var mesh := PlaneMesh.new()
	mesh.size = Vector2(8,8)
	var source := mesh.get_mesh_arrays()
	var hole := AABB(Vector3(9,1,-1),Vector3(2,2,2))
	assert_true(Damage.cut_triangles(source,Transform3D(Basis.IDENTITY,Vector3(10,2,0)),hole))
	var indices: PackedInt32Array = source[Mesh.ARRAY_INDEX]
	var coords: PackedVector3Array = source[Mesh.ARRAY_VERTEX]
	var uv: PackedVector2Array = source[Mesh.ARRAY_TEX_UV]
	assert_eq(coords.size(),uv.size())
	assert_eq(coords.size()*4,source[Mesh.ARRAY_TANGENT].size())
	var area := 0.0
	for i in range(0,indices.size(),3):
		var a := coords[indices[i]]
		var b := coords[indices[i+1]]
		var c := coords[indices[i+2]]
		var p := (a+b+c)/3.0
		assert_false(absf(p.x) < 0.999 and absf(p.z) < 0.999,"empty centre")
		area += (b-a).cross(c-a).length()*0.5
	assert_almost_eq(area,60.0,0.0002,"only the damaged square is removed")
	assert_eq(mesh.get_mesh_arrays()[Mesh.ARRAY_VERTEX].size(),4,"source mesh unchanged")


func test_roof_cut_does_not_remove_an_adjacent_building_or_leave_invisible_collision() -> void:
	var body := StaticBody3D.new()
	add_child_autofree(body)
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(24,0.25,18)
	cs.shape = shape
	body.position = Vector3(-110,7,20)
	body.add_child(cs)
	assert_false(Damage.split_roof(cs,Rect2(0,0,4,4)))
	assert_false(cs.disabled)
	assert_true(Damage.split_roof(cs,Rect2(-113,17,6,6)))
	assert_true(cs.disabled)
	var area := 0.0
	for n: CollisionShape3D in body.get_children():
		if n.disabled:
			continue
		var size: Vector3 = n.shape.size
		area += size.x*size.z
		assert_false(AABB(n.position-size/2.0,size).has_point(Vector3.ZERO))
	assert_almost_eq(area,396.0,0.001)
	assert_eq(shape.size,Vector3(24,0.25,18),"no shared resources were mutated")


func _surface_fixture() -> Node3D:
	var root := Node3D.new()
	add_child_autofree(root)
	var nav := Node3D.new()
	nav.name = "Navigation"
	root.add_child(nav)
	var geometry := Node3D.new()
	geometry.name = "Geometry"
	nav.add_child(geometry)
	return root


func _roof(root: Node3D, id: String, centre: Vector3, size: Vector3) -> CollisionShape3D:
	var body := StaticBody3D.new()
	body.name = id
	body.position = centre
	root.get_node("Navigation/Geometry").add_child(body)
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	cs.shape = box
	body.add_child(cs)
	return cs


func test_stair_annex_roofs_survive_nearby_impacts() -> void:
	var root := _surface_fixture()
	var west := _roof(root, "OCAnnRoof", Vector3(-1.575, 2.9, 13.25), Vector3(3.15, 0.2, 10.8))
	var east := _roof(root, "HallRoof", Vector3(26.075, 3.1, 14.425), Vector3(4.15, 0.2, 9.15))
	Damage.break_surface(root, west.global_position)
	Damage.break_surface(root, east.global_position)
	assert_false(west.disabled)
	assert_false(east.disabled)
	assert_false(root.has_node("SurfaceDamage"), "neither stair roof contributes a visual cut")


func test_second_strike_cuts_the_narrow_remainder_of_an_earlier_hit() -> void:
	var root := _surface_fixture()
	var original := _roof(root, "StbRoof", Vector3(0, 7, 0), Vector3(20, 0.2, 16))
	Damage.break_surface(root, Vector3(-5.65, 7, 0))
	assert_true(original.disabled)
	var body := original.get_parent()
	var strip := body.get_child(1) as CollisionShape3D
	assert_almost_eq(strip.shape.size.x, 0.7, 0.001, "first hit leaves a thin outer strip")
	Damage.break_surface(root, Vector3(-9.6, 7, 2.25))
	assert_true(strip.disabled)
	var far_end := false
	for cs: CollisionShape3D in body.get_children():
		if cs.disabled:
			continue
		var size: Vector3 = cs.shape.size
		var bounds := AABB(cs.position - size * 0.5, size)
		assert_false(bounds.has_point(Vector3(-9.6, 0, 2.25)), "no collision in the second hole")
		far_end = far_end or bounds.has_point(Vector3(-9.6, 0, -7))
	assert_true(far_end, "the unaffected end is still solid")


func test_near_miss_keeps_the_inn_furniture_and_thins_the_yard_only() -> void:
	var root := _surface_fixture()
	var props := PropScatter.new()
	props.name = "LibraryProps"
	root.add_child(props)
	var batches: Array[MultiMeshInstance3D] = []
	for pos: Vector3 in [Vector3(1, 0, 3), Vector3(-1, 0, 3)]:
		var batch := MultiMeshInstance3D.new()
		batch.multimesh = MultiMesh.new()
		batch.multimesh.transform_format = MultiMesh.TRANSFORM_3D
		batch.multimesh.mesh = BoxMesh.new()
		batch.multimesh.instance_count = 1
		batch.set_meta(&"placements", [Transform3D(Basis.IDENTITY, pos)])
		props.add_child(batch)
		batches.append(batch)
	var reactive := Node3D.new()
	reactive.name = "Reactive"
	root.add_child(reactive)
	var glass := ShatterSet.new()
	glass.items = [[Vector3(1, 1, 3), "stein"], [Vector3(-1, 1, 3), "stein"]]
	reactive.add_child(glass)
	Damage._thin_dressing(root, Vector2(-0.5, 3), true)
	assert_true(batches[0].visible, "a table with an intact blocker keeps its mesh")
	assert_false(batches[1].visible)
	assert_eq(glass.broken, PackedByteArray([0, 1]))
	Damage._thin_dressing(root, Vector2(-0.5, 3), false)
	assert_false(batches[0].visible, "the same coordinates on other maps receive no special treatment")
