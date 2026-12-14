extends GutTest

const ACTOR := preload("res://gravelight/enemies/winder.tscn")


func test_mesh_uses_shared_rests_and_named_binds() -> void:
	var actor := ACTOR.instantiate()
	add_child_autofree(actor)
	var sk: Skeleton3D = actor.skeleton
	var body: MeshInstance3D = actor.find_children("*", "MeshInstance3D", true, false)[0]
	assert_eq(body.get_node(body.skeleton), sk)
	assert_eq(sk.get_bone_count(), ZombieRig.bone_names().size())
	assert_eq(body.skin.get_bind_count(), sk.get_bone_count())
	for name in ZombieRig.bone_names():
		var index := sk.find_bone(name)
		assert_ne(index, -1, name)
		assert_true(sk.get_bone_global_rest(index).is_equal_approx(ZombieRig.rest_global(name)), name)
	for i in body.skin.get_bind_count():
		var name := body.skin.get_bind_name(i)
		var rest := sk.get_bone_global_rest(sk.find_bone(name))
		assert_true((rest * body.skin.get_bind_pose(i)).is_equal_approx(Transform3D.IDENTITY), name)
	assert_eq(body.mesh.get_surface_count(), 1)
	var mat := body.mesh.surface_get_material(0) as StandardMaterial3D
	assert_eq(mat.albedo_texture.get_size(), Vector2(2048, 2048))
	var arrays := body.mesh.surface_get_arrays(0)
	assert_lte((arrays[Mesh.ARRAY_INDEX] as PackedInt32Array).size(), 11000 * 3)
	assert_eq(arrays[Mesh.ARRAY_TEX_UV].size(), arrays[Mesh.ARRAY_VERTEX].size())
	var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
	assert_eq(weights.size(), 4 * arrays[Mesh.ARRAY_VERTEX].size())
	var max_error := 0.0
	for i in range(0, weights.size(), 4):
		var total := weights[i] + weights[i+1] + weights[i+2] + weights[i+3]
		max_error = maxf(max_error, absf(1.0 - total))
	assert_lt(max_error, 0.001)


func test_shared_clips_animate_in_place() -> void:
	var actor := ACTOR.instantiate()
	add_child_autofree(actor)
	var sk: Skeleton3D = actor.skeleton
	var player: AnimationPlayer = actor.player
	var clips := PackedStringArray(["shamble_a", "idle"])
	var bank := ZombieClips.mocap_info()
	assert_eq(bank["errors"].size(), 0)
	clips.append_array(PackedStringArray(bank["loaded"]))
	for clip in clips:
		assert_true(player.has_animation(clip), clip)
		player.play(clip)
		var previous := Transform3D.IDENTITY
		var moving := false
		var valid := true
		for frame in 16:
			player.seek(player.current_animation_length * frame / 16.0, true)
			player.advance(0)
			for i in sk.get_bone_count():
				valid = valid and sk.get_bone_global_pose(i).is_finite()
			var hand := sk.get_bone_global_pose(sk.find_bone("LeftHand"))
			moving = moving or (frame > 0 and not hand.is_equal_approx(previous))
			previous = hand
			valid = valid and sk.get_bone_global_pose(sk.find_bone("Root")).origin.is_zero_approx()
		assert_true(valid and moving, clip)


func test_gallery_controls() -> void:
	var gallery := preload("res://tools/winder_gallery.tscn").instantiate()
	add_child_autofree(gallery)
	var player: AnimationPlayer = gallery.player
	var camera: Camera3D = gallery.camera
	var start := player.current_animation
	var key := InputEventKey.new()
	key.pressed = true
	key.keycode = KEY_LEFT
	gallery._input(key)
	assert_ne(player.current_animation, start)
	key.keycode = KEY_RIGHT
	gallery._input(key)
	assert_eq(player.current_animation, start)
	key.keycode = KEY_SPACE
	gallery._input(key)
	assert_false(player.is_playing())
	gallery._input(key)
	assert_true(player.is_playing())
	var orbit := InputEventMouseMotion.new()
	orbit.relative = Vector2(140, 30)
	orbit.button_mask = MOUSE_BUTTON_MASK_LEFT
	var before := camera.position
	gallery._input(orbit)
	assert_gt(camera.position.distance_to(before), 0.1)
	var zoom := InputEventMouseButton.new()
	zoom.button_index = MOUSE_BUTTON_WHEEL_UP
	zoom.pressed = true
	before = camera.position
	gallery._input(zoom)
	assert_gt(camera.position.distance_to(before), 0.1)
