extends GutTest

const Air := preload("res://gravelight/world/deep_atmosphere.gd")
const Gen := preload("res://gravelight/tools_src/gen_map00_deep.gd")


func test_wall_occluders_are_inset_and_every_portal_stays_clear() -> void:
	for span: float in [2.0, 4.0]:
		for hole: float in [0.0, 1.52]:
			for yaw: float in [0.0, PI / 2, PI, -PI / 2]:
				var wall := Air.Walls.new()
				var xf := Transform3D(Basis(Vector3.UP, yaw), Vector3.ZERO)
				wall.side(xf, span, 4.0, hole, Gen.HEIGHT)
				assert_eq(wall.indices.size(), 12 if hole > 0.0 else 6)
				for j in range(0, wall.indices.size(), 3):
					var a := xf.inverse() * wall.points[wall.indices[j]]
					for k in range(j, j + 3):
						var p := xf.inverse() * wall.points[wall.indices[k]]
						assert_true(p.y > 0.0 and p.y < Gen.HEIGHT)
						assert_true(p.z > 3.76 and p.z < 4.0)
						assert_true(absf(p.x) < span)
						if hole > 0.0:
							assert_true(signf(a.x) == signf(p.x) and absf(p.x) > hole)


func test_empty_drift_crossing_does_not_get_an_occluder() -> void:
	var cell := Node3D.new()
	var wall := Air.Walls.new()
	wall.attach(cell)
	assert_eq(cell.get_child_count(), 0)
	wall.side(Transform3D.IDENTITY, 4.0, 2.0, 0.0, Gen.HEIGHT)
	wall.attach(cell)
	assert_true(cell.get_node("MineWalls") is OccluderInstance3D)
	cell.free()


func test_level_masks_keep_shared_materials_intact() -> void:
	var air := Air.new()
	var shared := MaterialLibrary.get_mat("cellar_stone") as ShaderMaterial
	assert_not_null(shared)
	if shared == null:
		return
	var old_floor := float(shared.get_shader_parameter("grime_floor_y"))
	var art := Node3D.new()
	var a := MeshInstance3D.new()
	var b := MeshInstance3D.new()
	art.add_child(a)
	art.add_child(b)
	a.material_override = shared
	b.material_override = shared
	air.finish_batches(art, -19.0)
	var worn := a.material_override as ShaderMaterial
	assert_ne(worn, shared)
	assert_eq(worn, b.material_override)
	assert_eq(float(worn.get_shader_parameter("grime_floor_y")), -19.0)
	assert_eq(float(shared.get_shader_parameter("grime_floor_y")), old_floor)
	assert_eq(a.gi_mode, GeometryInstance3D.GI_MODE_STATIC)
	art.free()


func test_dressing_is_visual_only() -> void:
	var art := Node3D.new()
	for title: String in Gen.ROOMS.values():
		Air.dress(art, title)
	assert_false(art.find_children("*", "MeshInstance3D", true, false).is_empty())
	for kind: String in ["CollisionObject3D", "CollisionShape3D", "NavigationLink3D", "NavigationRegion3D"]:
		assert_true(art.find_children("*", kind, true, false).is_empty(), kind)
	art.free()


func test_one_shadow_cone_per_floor_and_no_particles_running_on_load() -> void:
	var gen := Gen.new()
	var root := Node3D.new()
	var floors := {}
	for centre: Vector3 in gen.bays:
		var cell := Node3D.new()
		root.add_child(cell)
		var lamp := OmniLight3D.new()
		cell.add_child(lamp)
		gen.air.install(cell, str(gen.bays[centre]), lamp)
		var spot := lamp.get_node_or_null("WorkCone") as SpotLight3D
		if spot == null:
			continue
		assert_false(floors.has(centre.y))
		floors[centre.y] = true
		assert_true(spot.shadow_enabled and spot.distance_fade_enabled)
		assert_false(spot.visible)
		assert_true(spot.spot_range < gen.bay_width(centre))
	assert_eq(floors.size(), 3)
	var emitters := root.find_children("*", "GPUParticles3D", true, false)
	assert_eq(emitters.size(), 5)
	for p: GPUParticles3D in emitters:
		assert_false(p.emitting)
		assert_true(p.amount <= 18)
		assert_eq(p.cast_shadow, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
	root.free()


func test_practical_flicker_is_bounded_deterministic_and_optional() -> void:
	var point := Vector3(2, -19, 10)
	for i in range(120):
		var t := i * 0.15
		assert_eq(Air.wobble(t, point, true), 1.0)
		var v := Air.wobble(t, point, false)
		assert_true(v >= 0.918 and v <= 1.05)
		assert_eq(v, Air.wobble(t, point, false))
