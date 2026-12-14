extends RefCounted
## In-place preview motion in the shared identity-rest skeleton's local space.
## Each track is absolute, so animation changes reset the whole pose.

static func library() -> AnimationLibrary:
	var bank := AnimationLibrary.new()
	bank.add_animation(&"stand", _cycle(&"stand", 4.8))
	bank.add_animation(&"walk", _cycle(&"walk", 1.24))
	bank.add_animation(&"look_around", _cycle(&"look_around", 6.2))
	return bank


static func _cycle(kind: StringName, duration: float) -> Animation:
	var anim := Animation.new()
	anim.length = duration
	anim.loop_mode = Animation.LOOP_LINEAR
	var count := ceili(duration * 30)
	var tracks := {}
	for bone: String in ZombieRig.bone_names():
		if bone == "Root":
			continue
		var track := anim.add_track(Animation.TYPE_ROTATION_3D)
		anim.track_set_path(track, NodePath("Skel:" + bone))
		tracks[bone] = track
	var pelvis := anim.add_track(Animation.TYPE_POSITION_3D)
	anim.track_set_path(pelvis, ^"Skel:Hips")
	for frame in count + 1:
		var time := duration * frame / count
		var phase := TAU * frame / count
		var pose := _pose(kind, phase)
		anim.position_track_insert_key(pelvis, time, pose["offset"] + ZombieRig.rest_global("Hips").origin)
		for bone: String in tracks:
			var angles: Vector3 = pose.get(bone, Vector3.ZERO)
			anim.rotation_track_insert_key(tracks[bone], time, Quaternion.from_euler(angles))
	return anim


static func _pose(kind: StringName, phase: float) -> Dictionary:
	var walk := kind == &"walk"
	var scan := kind == &"look_around"
	var breath := sin(phase * (2 if scan else 1))
	var turn := 0.61 * sin(phase) if scan else 0.05 * sin(phase)
	var swing := sin(phase) if walk else 0.0
	var shift := 0.018 * cos(phase) if walk else 0.01 * sin(phase)
	var bob := 0.004 * breath - 0.006
	if walk:
		bob = -0.007 - 0.031 * swing * swing
	var pose := {
		"offset": Vector3(shift, bob, 0.0),
		"Hips": Vector3(0.0, 0.075 * swing, 0.0),
		"Spine": Vector3(-0.023 + 0.013 * breath, 0.15 * turn - 0.08 * swing, shift * 0.5),
		"Chest": Vector3(0.04 + 0.012 * breath, 0.21 * turn - 0.10 * swing, -shift),
		"Neck": Vector3(-0.04, 0.22 * turn, 0.0),
		"Head": Vector3(0.013 * breath + (0.067 * cos(phase * 2) if scan else 0.0),
				0.62 * turn + 0.09 * swing, 0.02 * sin(phase)),
	}
	for sign in [-1.0, 1.0]:
		var side := "Left" if sign < 0 else "Right"
		var step: float = phase + (PI if sign < 0 else 0.0)
		var lift := pow(maxf(0.0, cos(step)), 1.6) if walk else 0.0
		var thigh: float = 0.065 + 0.29 * swing * sign + 0.31 * lift
		var knee := -0.13 - 0.60 * lift
		pose[side + "UpperLeg"] = Vector3(thigh, 0.0, -shift)
		pose[side + "LowerLeg"] = Vector3(knee, 0.0, 0.0)
		pose[side + "Foot"] = Vector3(-thigh - knee - 0.11 * lift, -0.07 * sign, shift)
		pose[side + "UpperArm"] = Vector3(-0.085 - 0.23 * sign * swing + 0.025 * breath,
				0.09 * sign, sign * (0.072 + 0.012 * breath))
		pose[side + "LowerArm"] = Vector3(0.19 + 0.055 * lift, 0.0, 0.0)
		pose[side + "Hand"] = Vector3(-0.074 + 0.02 * breath, 0.0, -0.08 * sign)
	return pose
