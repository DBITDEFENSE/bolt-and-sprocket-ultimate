extends GutTest

## The visual cabinet faces the accessible strip. The root and networked use box retain
## their map transforms. The portal checker still correctly warns about the nav gap.
func test_groom_lake_generator_faces_out_without_moving_the_use_volume() -> void:
	var sw := PowerSwitch.new()
	sw.name = "Generator"
	sw.config_table = "map04c"
	sw.position = Vector3(-64.0, 0.0, 99.3)
	sw.rotation.y = PI
	var placed := sw.transform
	add_child_autofree(sw)
	assert_eq(sw.transform, placed)
	assert_eq(sw.interact_offset, Vector3(0, 1, -0.3))
	assert_eq(sw.interact_size, Vector3(1.8, 1.8, 0.9))
	assert_eq(sw.area.get_parent(), sw)
	var volume := sw.area.get_child(0) as CollisionShape3D
	assert_eq(volume.position, sw.interact_offset)
	assert_eq((volume.shape as BoxShape3D).size, sw.interact_size)
	var face := sw.get_node("GeneratorFace") as Node3D
	assert_true((-face.global_basis.z).dot(Vector3.FORWARD) > 0.999)
	assert_true(face.global_position.z + 0.404 < 99.85)
	assert_true(face.global_position.z - 0.275 > 98.4)
	assert_eq(sw._lever.get_parent(), face)
	assert_eq(sw._beacon.get_parent(), face)
	assert_eq(sw._lamps.size(), 2)
	for lamp: MeshInstance3D in sw._lamps:
		assert_eq(lamp.get_parent(), face)
	assert_true(face.find_children("*", "CollisionShape3D", true, false).is_empty())


func test_other_maps_keep_their_panel_transform() -> void:
	var sw := PowerSwitch.new()
	sw.config_table = "map00"
	sw.name = "Generator"
	add_child_autofree(sw)
	assert_false(sw.has_node("GeneratorFace"))
	assert_eq(sw._lever.get_parent(), sw)
