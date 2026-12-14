extends GutTest

const MOTION := preload("res://gravelight/enemies/zombie_performance.gd")


func test_composed_gaits_preserve_the_entire_stride() -> void:
	var lib: AnimationLibrary = ZombieClips.library()
	var available: Array = ZombieClips.mocap_info()["loaded"]
	var use_takes: bool = ZombieClips.mocap_enabled() and not ZombieClips.recorded_movement()
	var sets: Dictionary = ZombieClips.cfg()["clips"]["locomotion"]
	for tier: String in MOTION.GAIT_SOURCES:
		assert_between(sets[tier].size(), 2, 3)
		for i: int in sets[tier].size():
			var key: String = sets[tier][i]
			var source: String = MOTION.GAIT_SOURCES[tier][i]
			var clip: Animation = lib.get_animation(key)
			var plain: Animation = ZombieClips.generate(key)
			assert_eq(clip.length, plain.length)
			assert_eq(clip.has_meta("motion_source"), use_takes and source in available)
			if clip.has_meta("motion_source"):
				assert_eq(clip.get_meta("motion_source"), lib.get_animation(source).get_meta("source"))
				var span: Vector2 = clip.get_meta("motion_span")
				assert_lte(span.x + span.y, lib.get_animation(source).length + 0.001)
				var head: int = clip.find_track(^"Skel:Head", Animation.TYPE_ROTATION_3D)
				var changed: bool = false
				for k: int in clip.track_get_key_count(head):
					var a: Quaternion = clip.track_get_key_value(head, k)
					var b: Quaternion = plain.track_get_key_value(head, k)
					if a.angle_to(b) > 0.001:
						changed = true
				assert_true(changed, key + " received recorded motion")
			for bone: String in ["Root", "Hips", "LeftFoot", "RightFoot"]:
				var channel: int = clip.find_track(NodePath("Skel:" + bone), Animation.TYPE_POSITION_3D if bone == "Root" else Animation.TYPE_ROTATION_3D)
				var equal: bool = true
				for k: int in clip.track_get_key_count(channel):
					if clip.track_get_key_value(channel, k) != plain.track_get_key_value(channel, k):
						equal = false
				assert_true(equal, key + " " + bone + " unchanged")


func test_directional_falls_are_already_in_the_network_death_list() -> void:
	var clips: Dictionary = ZombieClips.cfg()["clips"]
	assert_eq(MOTION.death_group(&"bullet", Vector3.FORWARD), "front")
	assert_eq(MOTION.death_group(&"bullet", Vector3.BACK), "rear")
	assert_eq(MOTION.death_group(&"bullet", Vector3.LEFT), "side")
	assert_eq(MOTION.death_group(&"melee", Vector3.FORWARD), "melee")
	assert_eq(MOTION.death_group(&"bullet", Vector3.ZERO), "")
	for cause: String in ["front", "rear", "side", "melee", "head", "explosive"]:
		for clip: String in clips["death_by_cause"][cause]:
			assert_has(clips["death"], clip)
	var kick: Vector3 = Vector3(1, 0, 0)
	assert_gt(MOTION.spring_impulse(kick, Vector3.FORWARD).x, 0.0)
	assert_lt(MOTION.spring_impulse(kick, Vector3.BACK).x, 0.0)
	assert_lt(MOTION.spring_impulse(kick, Vector3.LEFT).z, 0.0)
	assert_gt(MOTION.spring_impulse(kick, Vector3.RIGHT).z, 0.0)
	assert_eq(MOTION.spring_impulse(kick, Vector3.ZERO), kick)


func test_crate_reach_respects_downed_and_revive_priority() -> void:
	var remote: RemoteBody = RemoteBody.new()
	add_child_autofree(remote)
	remote.setup(&"peg", 71)
	remote.play_action(&"crate")
	assert_eq(remote._active_pose(false, false), &"crate")
	assert_eq(remote._active_pose(true, false), &"")
	assert_lt(RemoteBody.crate_pull(0.35).z, RemoteBody.crate_pull(0.0).z)
	assert_gt(RemoteBody.crate_pull(0.75).y, RemoteBody.crate_pull(0.35).y)
	assert_gt(RemoteBody.crate_pull(1.0).z, RemoteBody.crate_pull(0.75).z)
	remote.hold_action(&"revive")
	assert_eq(remote._active_pose(false, false), &"revive")


func test_speech_lifts_the_hand_only_while_free() -> void:
	var actor: PatronBody = PatronBody.new()
	add_child_autofree(actor)
	actor.setup({"id": "kroll", "pose": "stand"})
	actor.enable_life()
	actor.person.face.talking = true
	for i: int in 5:
		actor._process(0.05)
	assert_gt(actor._talk_gesture, 0.5)
	actor.set_pose(&"cower")
	for i: int in 5:
		actor._process(0.05)
	assert_eq(actor._talk_gesture, 0.0)


func test_living_foot_probes_see_a_step_and_park_between_poses() -> void:
	var stage: Node3D = Node3D.new()
	add_child_autofree(stage)
	stage.position = Vector3(160, 10, 200)
	var camera: Camera3D = Camera3D.new()
	stage.add_child(camera)
	camera.position = Vector3(0, 1.5, 3)
	camera.make_current()
	for side: int in [-1, 1]:
		var step: StaticBody3D = StaticBody3D.new()
		step.collision_layer = Zombie.LAYER_WORLD
		stage.add_child(step)
		step.position = Vector3(side * 0.5, -0.1 if side < 0 else 0.04, 0)
		var shape: CollisionShape3D = CollisionShape3D.new()
		var box: BoxShape3D = BoxShape3D.new()
		box.size = Vector3(1, 0.2, 1)
		shape.shape = box
		step.add_child(shape)
	var rig: PersonRig = PersonRig.new()
	stage.add_child(rig)
	assert_true(rig.setup("deacon"))
	rig.drive({"plant": true})
	await get_tree().physics_frame
	rig.terrain_contact(true)
	await get_tree().physics_frame
	await get_tree().physics_frame
	var feet: ZombieBodyModifier = rig._terrain_feet as ZombieBodyModifier
	assert_false(feet.is_physics_processing())
	assert_almost_eq(feet.foot_ground_y[0], 0.0, 0.005)
	assert_almost_eq(feet.foot_ground_y[1] * rig.scale_k, 0.14, 0.005)
	assert_almost_eq(feet.toe_ground_y[1] * rig.scale_k, 0.14, 0.005)
