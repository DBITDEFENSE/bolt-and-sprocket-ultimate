extends GutTest


func test_tack_is_cached_per_piece_and_attached_without_colliders() -> void:
	var horse := Horse.new()
	add_child_autofree(horse)
	horse.set_physics_process(false)
	horse.net_upgrades(["barding", "saddle", "shoes"])
	assert_eq(horse._tack_nodes.size(), 6)
	for item: String in ["shoes", "saddle", "barding"]:
		var mesh := HorseMesh.tack_mesh(item)
		assert_same(mesh, HorseMesh.tack_mesh(item))
		assert_between(mesh.get_surface_count(), 1, 3)
		assert_true(mesh.get_aabb().is_finite())
		for si in mesh.get_surface_count():
			assert_not_null(mesh.surface_get_material(si))
			assert_gt(mesh.surface_get_array_index_len(si), 60)
			assert_null(mesh.surface_get_arrays(si)[Mesh.ARRAY_BONES], "rigid attachment")
	for node: BoneAttachment3D in horse._tack_nodes:
		assert_eq(node.get_parent(), horse.rig.skel)
		assert_eq(node.find_children("*", "MeshInstance3D", true, false).size(), 1)
		assert_eq(node.find_children("*", "CollisionObject3D", true, false).size(), 0)


func test_rider_uses_blended_saddle_and_hoof_sounds_follow_planted_feet() -> void:
	var rig := HorseRig.new("noriker")
	add_child_autofree(rig)
	rig.phase = 0.10
	rig.speed = 9.5
	var contacts: Array[Vector3] = []
	rig.hoof.connect(func(_leg: int, p: Vector3, _gait: int) -> void: contacts.append(p))
	rig.tick(1.0 / 60.0)
	assert_lt(rig.saddle_motion.length(), 0.003, "no first-frame change to full gallop")
	for i in 90:
		rig.tick(1.0 / 60.0)
	assert_eq(rig.saddle_motion, HorseGait.saddle_motion(rig.gait, rig.phase))
	assert_gt(contacts.size(), 4)
	assert_true(contacts.any(func(p: Vector3) -> bool: return p.z < -0.8))
	for p: Vector3 in contacts:
		assert_almost_eq(p.y, 0.0, 0.001)
	for i in 8:
		rig.tick(0.48)
	assert_true(rig.skel.get_bone_global_pose(rig.skel.find_bone("Tail5")).is_finite())
	assert_lt(absf(rig._tail_ang), 3.0)


func test_saddle_responds_to_motion_controls() -> void:
	var reduce: bool = GLSettings.values["reduce_camera_motion"]
	var shake: float = GLSettings.values["screen_shake"]
	GLSettings.values["screen_shake"] = 0.6
	GLSettings.values["reduce_camera_motion"] = false
	assert_almost_eq(Horse._ride_motion(), 0.6, 0.001)
	GLSettings.values["reduce_camera_motion"] = true
	assert_eq(Horse._ride_motion(), 0.0)
	GLSettings.values["screen_shake"] = shake
	GLSettings.values["reduce_camera_motion"] = reduce


func test_remote_rider_looks_around_without_turning_their_feet() -> void:
	var horse := Horse.new()
	add_child_autofree(horse)
	horse.set_physics_process(false)
	var rider: Player = autofree(Player.new())
	rider.is_local = false
	var body := RemoteBody.new()
	add_child_autofree(body)
	body.setup(&"dutch", 2)
	rider.remote_body = body
	body.position = horse.seat_feet()
	horse._remote_seat(rider, 1.0)
	for angle: float in [-0.84, 0.91]:
		body.rotation.y = angle
		body.update_pose(1.0 / 60.0, 7.5, 0.0, NetMatch.PF_FLOOR)
		var left := body.person.bone_world("LeftFoot")
		var right := body.person.bone_world("RightFoot")
		assert_lt(left.x, -0.36)
		assert_gt(right.x, 0.36)
		assert_almost_eq(left.y, 1.0, 0.05)
		assert_almost_eq(left.z, right.z, 0.035)
		var head := body.person.skeleton.get_bone_global_pose(body.person.skeleton.find_bone("Head"))
		var facing := body.person.skeleton.global_basis * -head.basis.z
		assert_gt(facing.normalized().dot(-body.global_basis.z), 0.96)
	horse._remote_seat(rider, 0.0)
	body.update_pose(1.0 / 60.0, 0.0, 0.0, NetMatch.PF_FLOOR)
	assert_null(body.riding_rig)
	assert_lt(body.person.bone_world("RightFoot").x, 0.18)
