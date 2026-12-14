extends GutTest

const Impact = preload("res://gravelight/world/c47/impact_detail.gd")
const Fence = preload("res://gravelight/world/fence_detail.gd")
const MAP := "res://gravelight/maps/map00_crossroads/map00.tscn"


func test_trail_matches_baked_trees_and_original_gate_runs() -> void:
	var map := (load(MAP) as PackedScene).instantiate() as Node3D
	var edge := map.get_node("Dressing/Grounds/EdgeTrees") as NatureRows
	edge.build()
	for list: String in ["spruces","birches"]:
		var initial: Array[Transform3D] = edge.get(list)
		var removed := 0
		for xf in initial:
			if Impact.in_cut(xf.origin):
				removed += 1
		var view := edge.get_node(list.capitalize()) as MultiMeshInstance3D
		assert_gt(removed,0)
		assert_eq(view.multimesh.instance_count, initial.size() - removed)
		assert_true(edge.has_node("Windfall_" + list))
	assert_true(Impact.in_cut(Vector3(55,0,30)))
	assert_false(Impact.in_cut(Vector3(63,0,-4)))
	Impact.break_field_tree(map)
	assert_true(map.has_node("WingSnag"))
	var hidden := 0
	for child in map.get_node("StaticBatches").get_children():
		if child is MeshInstance3D and not child.visible and child.get_aabb().get_center().distance_to(Vector3(55,4,30)) < 3.0:
			hidden += 1
	assert_gte(hidden,2, "Trunk and branches hidden before the shadows are built")
	Fence.dress(map)
	Fence.dress(map)
	for path: String in ["Dressing/Grounds","Dressing/Yard"]:
		var holder := map.get_node(path)
		var runs := 0
		for child in holder.get_children():
			if child is BakedMultiMesh:
				assert_false(child.visible)
				if child.transforms[0].basis.x.length() > .11:
					runs += 1
		assert_gt(runs,0)
		assert_eq(holder.get_node("Timberwork").get_meta("runs"),runs)
	map.free()


func test_detail_settings_keep_the_fuselage_handoff() -> void:
	var root := Node3D.new()
	var site := Props.group(root,"Dressing",Vector3.ZERO)
	var model := C47Art.instance("crashed")
	site.add_child(model)
	for lod: String in ["low","high","ultra"]:
		DetailRange.apply(root,DetailRange.factor(lod))
		var close := model.find_child("fuselage_LOD0",true,false) as MeshInstance3D
		var mid := model.find_child("fuselage_LOD1",true,false) as MeshInstance3D
		assert_eq(close.visibility_range_end,mid.visibility_range_begin)
		assert_eq(close.visibility_range_end_margin,mid.visibility_range_begin_margin)
	root.free()


func test_wreck_footprints_and_cabin_refraction() -> void:
	var snow := SnowFootprints.new()
	snow.areas.append(AABB(Vector3(-100,-1,-100),Vector3(200,2,200)))
	assert_true(snow.on_snow(Impact.SITE.origin))
	snow.crash_scar = true
	assert_false(snow.on_snow(Impact.SITE.origin))
	assert_false(snow.on_snow(Impact.SITE * Vector3(0,0,20)))
	assert_true(snow.on_snow(Impact.SITE * Vector3(12,0,4)))
	snow.free()
	assert_true(C47Wreck.inside_cabin(Vector3(.5,1.7,3.65)))
	assert_false(C47Wreck.inside_cabin(Vector3(4,1.6,0)))
	for card: Array in C47Art.layout()["fx"]["haze"]:
		assert_gt(absf(card[0][0]) - card[1][0] * .5,1.65,"No billboard reaches the aisle")


func test_three_squad_labels_fit_without_overlaps() -> void:
	var area := Rect2(0,0,1280,720)
	var taken: Array[Rect2] = []
	assert_false(BotPlates.place_plate(Vector2(-1,240),area,taken).has_area())
	for i in 3:
		var next := BotPlates.place_plate(Vector2(11,240),area,taken)
		assert_true(next.has_area() and area.encloses(next))
		for placed in taken:
			assert_false(placed.intersects(next))
		taken.append(next)
