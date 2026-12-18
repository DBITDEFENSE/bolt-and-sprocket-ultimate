extends GutTest

const War := preload("res://gravelight/world/front_war.gd")
var cfg: Dictionary


func before_all() -> void:
	cfg = GLData.load_json("res://data/gravelight/front_war.json")


func test_rounds_escalate_and_hold_at_the_ceiling() -> void:
	var table: Array = cfg.stages
	assert_eq(War.stage(0, table), -1)
	assert_eq(War.stage(1, table), 0)
	var previous: Dictionary
	for i in table.size():
		var row: Dictionary = table[i]
		assert_eq(War.stage(row.round, table), i)
		assert_eq(War.stage(int(row.round)-1, table), i-1)
		if i:
			assert_gt(row.planes, previous.planes)
			assert_gt(row.db, previous.db)
			assert_lt(row.altitude, previous.altitude)
			for k in 2:
				assert_lt(row.interval[k], previous.interval[k])
				assert_lt(row.range[k], previous.range[k])
		previous = row
	assert_eq(War.stage(999, table), table.size()-1)


func test_single_flight_budget_and_safety() -> void:
	var late: Dictionary = cfg.stages[-1]
	assert_lte(late.planes, 5.0)
	assert_lt(float(cfg.aircraft.path_m)/float(cfg.aircraft.speed), late.interval[0])
	assert_lt(cfg.flare_fall_s, late.interval[0])
	assert_gt(cfg.warning_s, 2.0)
	assert_gt(cfg.safe_m, cfg.radius_m)
	assert_gt(late.range[0], cfg.safe_m)
	assert_true(AudioDirector.has_sound("a1_bomb_whistle"))
	assert_true(AudioDirector.has_sound("war_artillery_near"))


func test_wreck_sites_stay_outside_the_road_and_runways() -> void:
	var links := GLData.load_json("res://data/gravelight/world_links.json")
	var previous := 0
	for w: Dictionary in cfg.wrecks:
		assert_gte(int(w.round), previous)
		previous = int(w.round)
		var pos := Vector2(w.x,w.z)
		var route: Array = links.road.points
		for i in range(1,route.size()):
			var a := Vector2(route[i-1][0],route[i-1][2])
			var b := Vector2(route[i][0],route[i][2])
			assert_gt(pos.distance_to(Geometry2D.get_closest_point_to_segment(pos,a,b)),12.0)
		for field: Array in links.fighter.points:
			assert_gt(absf(pos.y-field[2]),16.0)
