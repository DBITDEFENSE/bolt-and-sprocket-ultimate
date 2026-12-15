extends GutTest
## The Hangar 02 exfil art is visual only. Test the imported geometry, the original
## interaction volume and the path taken by the camera when a squad boards.

const Bomber := preload("res://gravelight/world/airfield/evac_bomber.gd")


func test_courier_pivots_trim_and_boarding_volume() -> void:
	var craft := Bomber.new()
	add_child_autofree(craft)
	assert_eq(craft.position, Bomber.BOARD)
	assert_almost_eq(craft.plane.global_position, Bomber.LOCATION, Vector3.ONE*.001)
	assert_eq(craft.interact_offset, Vector3(0, 1.15, .35))
	assert_eq((craft.area.get_child(0).shape as BoxShape3D).size, Vector3(1.65, 2.35, 1.55))
	assert_eq(craft.hold_time(null), 1.25)
	var model := craft.plane.get_node_or_null("Courier") as Node3D
	assert_not_null(model, "the imported night courier replaces the greybox")
	if model == null:
		return
	assert_eq(model.find_children("*", "CollisionObject3D", true, false).size(), 0)
	var bounds := WorldArt.local_aabb(model)
	assert_between(bounds.size.x, 15.8, 16.2)
	assert_almost_eq(bounds.position.y, 0.0, .02, "wheels on the floor")
	assert_between(bounds.end.y, 4.6, 5.1)
	assert_eq(craft.props.size(), 2)
	assert_almost_eq(craft.props[0].position, Vector3(-1.95, 3.44, 3.181), Vector3.ONE*.003)
	assert_almost_eq(craft.props[1].position, Vector3(1.95, 3.44, 3.181), Vector3.ONE*.003)
	var trim := WorldArt.part(model, "CloseTrim") as MeshInstance3D
	assert_eq(trim.visibility_range_end, 32.0)
	assert_eq(craft.cabin.visibility_range_end, 16.0)
	var tri_count := 0
	for mi in WorldArt.meshes(model):
		tri_count += mi.mesh.get_faces().size() / 3
		for i in mi.mesh.get_surface_count():
			assert_not_null(mi.get_active_material(i), "%s surface %d" % [mi.name, i])
	assert_between(tri_count, 18000, 26000, "the complete exfil model stays within its budget")


func test_boarding_opens_a_real_door_and_the_camera_clears_the_skin() -> void:
	var craft := Bomber.new()
	add_child_autofree(craft)
	if craft.cabin == null:
		fail_test("Missing bomber cabin")
		return
	var camera := Camera3D.new()
	add_child_autofree(camera)
	craft._boarding_pose(false)
	var closed := craft.hatch.transform
	assert_false(craft.cabin.visible)
	craft._boarding_pose(true)
	assert_true(craft.cabin.visible and craft.staircase.visible)
	assert_lt(craft.hatch.position.z, closed.origin.z - 1.14)
	var skin := WorldArt.part(craft.plane, "Airframe") as MeshInstance3D
	var triangles := skin.mesh.generate_triangle_mesh()
	craft._boarding_view(0.0, camera)
	var previous := skin.to_local(camera.global_position)
	for step in range(1, 61):
		craft._boarding_view(step / 60.0, camera)
		var p := skin.to_local(camera.global_position)
		assert_true(triangles.intersect_segment(previous, p).is_empty(), "clear boarding shot at %d" % step)
		previous = p
	assert_lt(previous.x, .7, "camera ends inside")
	assert_lt(camera.global_basis.z.dot(Vector3.FORWARD), -.65, "looking down the cabin")
	craft._boarding_pose(false)
	assert_eq(craft.hatch.transform, closed)
	assert_false(craft.cabin.visible or craft.staircase.visible)
