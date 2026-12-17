extends GutTest

const Fx := preload("res://gravelight/weapons/crucible_fx.gd")
const HIT := Vector3(2, 1, -9)
var pool: Fx.Pool
var owned := false


func before_all() -> void:
	owned = not Effects.has_node("CrucibleFx")
	Fx.play(&"burn", Vector3.ZERO, HIT, PackedVector3Array())
	pool = Effects.get_node("CrucibleFx") as Fx.Pool


func before_each() -> void:
	pool.clear_pool()


func after_all() -> void:
	pool.clear_pool()
	if owned:
		pool.free()


func test_each_trigger_has_a_distinct_tracer_impact_and_resolved_sound() -> void:
	var colors := []
	var sounds := []
	for effect: StringName in [&"burn", &"shock", &"freeze", &"blast", &"turn"]:
		pool.clear_pool()
		Fx.play(effect, Vector3.ZERO, HIT, PackedVector3Array())
		assert_gt(pool.multimesh.visible_instance_count, 2, "impact in addition to the tracer")
		var tracer := pool.strokes[0]
		assert_gt(tracer.start.basis.z.length(), 8.0)
		assert_false(tracer.tint in colors)
		colors.append(tracer.tint)
		assert_true(pool.last_sound.has(effect))
		var sound: String = Fx.SOUNDS[effect]
		assert_true(AudioDirector.has_sound(sound), sound)
		assert_false(sound in sounds)
		sounds.append(sound)
		pool._process(0.12)
		assert_gt(pool.live, 0, "impact outlives the tracer")


func test_lightning_follows_the_actual_endpoints_and_zero_range_is_safe() -> void:
	var links := PackedVector3Array([HIT + Vector3.UP * 2.0, HIT + Vector3.RIGHT * 4.0])
	Fx.play(&"shock", HIT, HIT, links)
	for endpoint in links:
		var touches := false
		for i in pool.live:
			var pose := pool.strokes[i].start
			if (pose.origin - pose.basis.z * 0.5).is_equal_approx(endpoint):
				touches = true
		assert_true(touches, "lightning reaches %s" % endpoint)
	pool.clear_pool()
	Fx.play(&"freeze", HIT, HIT, PackedVector3Array())
	assert_gt(pool.live, 0, "shatter still emits shards")
	for i in pool.live:
		assert_true(pool.strokes[i].start.is_finite())
		assert_lt(pool.strokes[i].start.basis.z.length(), 1.0)


func test_reuses_the_same_batch_and_goes_idle() -> void:
	var batch := pool.multimesh
	var slot := pool.strokes[0]
	for i in 80:
		Fx.play(&"turn", Vector3.ZERO, HIT, PackedVector3Array())
	assert_same(Effects.get_node("CrucibleFx"), pool)
	assert_same(pool.multimesh, batch)
	assert_same(pool.strokes[0], slot)
	assert_eq(pool.live, Fx.Pool.LIMIT)
	assert_eq(pool.strokes.size(), Fx.Pool.LIMIT)
	pool._process(1.0)
	assert_eq(batch.visible_instance_count, 0)
	assert_false(pool.is_processing())
	Fx.play(&"unknown", HIT, HIT, PackedVector3Array())
	assert_false(pool.is_processing())
	Fx.play(&"blast", Vector3.ZERO, HIT, PackedVector3Array())
	assert_true(pool.is_processing())
	assert_same(pool.multimesh, batch)
