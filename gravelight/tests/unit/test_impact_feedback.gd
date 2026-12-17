extends GutTest

const Feedback := preload("res://gravelight/world/rocket/impact_feedback.gd")
const GROUP := ^"CrossroadsImpactSound"

var saved := {}


class Listener extends Player:
	func _ready() -> void:
		process_mode = Node.PROCESS_MODE_DISABLED
		add_to_group(&"players")


func before_each() -> void:
	for key in ["impact_effects", "reduce_motion", "reduce_camera_motion", "camera_sway", "screen_shake"]:
		saved[key] = GLSettings.values[key]
	GLSettings.values["impact_effects"] = true
	GLSettings.values["reduce_motion"] = false
	GLSettings.values["reduce_camera_motion"] = false
	GLSettings.values["camera_sway"] = "full"
	GLSettings.values["screen_shake"] = 1.0


func after_each() -> void:
	GLSettings.values.merge(saved, true)


func test_feedback_obeys_comfort_settings() -> void:
	assert_true(Feedback.motion_enabled())
	GLSettings.values["impact_effects"] = false
	assert_false(Feedback.motion_enabled())
	GLSettings.values["impact_effects"] = true
	GLSettings.values["reduce_motion"] = true
	assert_false(Feedback.motion_enabled())
	GLSettings.values["reduce_motion"] = false
	GLSettings.values["camera_sway"] = "reduced"
	assert_true(Feedback.motion_enabled())
	assert_eq(DreadFx.picture_k(), .5)
	GLSettings.values["camera_sway"] = "off"
	assert_false(Feedback.motion_enabled())
	GLSettings.values["camera_sway"] = "full"
	GLSettings.values["screen_shake"] = 0.0
	assert_false(Feedback.motion_enabled())
	GLSettings.values["screen_shake"] = 1.0
	GLSettings.values["reduce_camera_motion"] = true
	assert_false(Feedback.motion_enabled())


func test_shake_falls_off_for_local_humans_and_never_stacks() -> void:
	var listener := Listener.new()
	add_child_autofree(listener)
	var origin := listener.global_position
	Feedback._shake(get_tree(), origin)
	assert_almost_eq(listener._shake, Feedback.PUNCH, .001)
	listener._shake = 0.0
	Feedback._shake(get_tree(), origin + Vector3.RIGHT * Feedback.RADIUS)
	assert_eq(listener._shake, 0.0)
	GLSettings.values["camera_sway"] = "reduced"
	Feedback._shake(get_tree(), origin + Vector3.RIGHT * Feedback.RADIUS * .5)
	assert_almost_eq(listener._shake, Feedback.PUNCH * .25, .001)
	Feedback._shake(get_tree(), origin + Vector3.RIGHT * Feedback.RADIUS * .8)
	assert_almost_eq(listener._shake, Feedback.PUNCH * .25, .001)
	listener._shake = 0.0
	listener.is_bot = true
	Feedback._shake(get_tree(), origin)
	assert_eq(listener._shake, 0.0)
	listener.is_bot = false
	listener.is_local = false
	Feedback._shake(get_tree(), origin)
	assert_eq(listener._shake, 0.0)


func test_bounded_mix_and_tail_cleanup_on_scene_change() -> void:
	var scene := Node3D.new()
	add_child(scene)
	var point := Vector3(15, 1, -3)
	Feedback._play(scene, point, 1.0)
	var group := scene.get_node(GROUP) as Feedback.Stage
	assert_eq(group.global_position, point)
	assert_eq(group.voices.size(), 0, "flash precedes sound")
	assert_almost_eq(Feedback.delay(343)-Feedback.delay(0),1.0,0.001)
	await get_tree().create_timer(Feedback.delay(1.0) + Feedback.TAIL_DELAY + .19).timeout
	assert_not_null(group.filter)
	assert_eq(group.voices.size(), 3)
	var tail: AudioStreamPlayer
	var positions := 0
	for cue in group.voices:
		assert_eq(cue.bus, &"SFX")
		assert_lte(cue.volume_db, -5.5)
		if cue is AudioStreamPlayer3D:
			positions += 1
			assert_eq(cue.global_position, point)
			assert_eq(cue.attenuation_model, AudioStreamPlayer3D.ATTENUATION_DISABLED)
			assert_gt(cue.max_distance, Feedback.RADIUS)
		else:
			tail = cue
	assert_eq(positions, 2)
	assert_not_null(tail)
	if tail != null:
		assert_gt(Feedback.LIFETIME, Feedback.TAIL_DELAY + AudioDirector.sound_length("blast_rumble_far") / tail.pitch_scale)
		assert_lt(Feedback.tail_db(200.0), tail.volume_db, "far rumble is quieter")
	# Reuse a positional voice, even with the same sample. The old group must leave it alone.
	var reused := group.voices.keys()[0] as AudioStreamPlayer3D
	reused.stop()
	reused.play()
	Feedback._play(scene, point, 200.0)
	assert_eq(scene.get_child_count(), 1)
	assert_true(reused.playing, "teardown cannot silence a newer sound using the same slot")
	reused.stop()
	if tail != null:
		assert_false(tail.playing, "replacing the group releases its playing tail")
	var distant := scene.get_node(GROUP) as Feedback.Stage
	scene.free()
	assert_false(is_instance_valid(distant), "switching maps cancels the pending tail")
	await get_tree().process_frame
	assert_false(is_instance_valid(group), "the replaced voices were released")
