extends GutTest
## UPDATE 25 (T-350): the BEFORE/AFTER tools stay in step with each other. clip_feel keeps its four Update 02 segments
## and has the eight UPDATE 25 ones, every view sweep belongs to a segment and every sweep is well formed; the move
## probe and the soak tool load; the soak still writes the Scrip-per-round columns.

const ClipFeel: GDScript = preload("res://gravelight/tools_src/clip_feel.gd")
const MoveProbe: GDScript = preload("res://gravelight/tools_src/move_probe.gd")


func _ids() -> Array:
	return ClipFeel.SEGMENTS.map(func(s: Array) -> StringName: return s[0])


func test_clip_feel_keeps_the_four_original_segments_first() -> void:
	var ids: Array = _ids()
	assert_eq(ids.slice(0, 4), [&"sprint_fire", &"ads_strafe", &"slide", &"mantle"], "the Update 02 segments run first, unchanged")


func test_clip_feel_has_the_baseline_segments() -> void:
	var ids: Array = _ids()
	for want: StringName in [&"turn", &"strafe", &"sprint", &"stop", &"ads", &"mag", &"reload", &"melee"]:
		assert_true(ids.has(want), "segment %s exists" % want)
	var seen: Dictionary = {}
	for id: Variant in ids:
		assert_false(seen.has(id), "segment id %s is unique" % id)
		seen[id] = true


func test_every_view_sweep_has_a_segment_and_a_sane_shape() -> void:
	var ids: Array = _ids()
	for id: Variant in ClipFeel.SWEEPS.keys():
		assert_true(ids.has(id), "sweep %s belongs to a segment" % id)
		for s: Array in ClipFeel.SWEEPS[id]:
			assert_eq(s.size(), 4, "a sweep is [start, duration, yaw, pitch]")
			assert_gt(float(s[1]), 0.0, "a sweep takes time")
	for row: Array in ClipFeel.SEGMENTS:
		assert_gt(float(row[4]), 0.0, "segment %s has a duration" % row[0])


func test_move_probe_loads_and_covers_three_rates() -> void:
	assert_eq(MoveProbe.HZS, [30, 60, 144], "30, 60 and 144 Hz")
	assert_gt(MoveProbe.CLASS_GUNS.size(), 5, "a gun per class")


func test_the_soak_tool_writes_the_scrip_per_round_columns() -> void:
	var src: String = FileAccess.get_file_as_string("res://tools_src/ai_soak.gd")
	for col: String in ["scrip_per_round", "all_downs_per_round", "team_scrip_earned"]:
		assert_true(src.contains(col), "ai_soak.gd records %s" % col)
