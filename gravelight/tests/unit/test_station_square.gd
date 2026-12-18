extends GutTest

const Hall := preload("res://gravelight/world/station_square.gd")
const Train := preload("res://gravelight/world/front_train.gd")
const Sites := preload("res://gravelight/world/transit_site.gd")
const District := preload("res://gravelight/world/front_stream.gd")


func test_signs_and_map_follow_the_actual_ticket_and_platform() -> void:
	var sites: Array = GLData.load_json(Sites.DATA).sites
	var express := GLData.load_json("res://data/gravelight/front_express.json")
	assert_eq(sites.size(), express.stations.size())
	for i in sites.size():
		var spec: Dictionary = sites[i]
		var centre := ClimbLink._v3(spec.center)
		assert_eq(centre, ClimbLink._v3(express.stations[i]))
		var pad := ClimbLink._v3(express.platforms[i])
		var approach := (pad-centre).rotated(Vector3.UP, -deg_to_rad(spec.yaw))
		assert_lt(approach.z, -1.0)
		assert_true(District.rect(spec.bounds).has_point(Vector2(approach.x,approach.z)))
		assert_true(District.rect(spec.paving).has_point(Vector2(approach.x,approach.z)))


func test_timetable_observes_the_host_without_dispatching_a_train() -> void:
	var hall = autofree(Hall.new())
	var train = autofree(Train.new())
	hall.cfg = GLData.load_json(Sites.DATA)
	train.cfg = GLData.load_json("res://data/gravelight/front_express.json")
	train.link = train.cfg
	hall.line = train
	for i in 2:
		var board := Label3D.new()
		hall.add_child(board)
		hall.boards.append(board)
	for side in 2:
		train.dock = side
		for phase: StringName in [&"idle",&"boarding",&"ride",&"call",&"cooldown"]:
			train.state = phase
			train.elapsed = maxf(0.0, train.seconds()-2.75)
			var elapsed: float = train.elapsed
			hall._process(1.0)
			assert_eq(train.elapsed,elapsed)
			assert_eq(train.state,phase)
			assert_eq(train.dock,side)
			var here: String = hall.boards[side].text
			var there: String = hall.boards[1-side].text
			match phase:
				&"idle":
					assert_eq(here,"BOARD NOW")
					assert_eq(there,"CALL FREE")
				&"boarding":
					assert_eq(here,"DEPARTS  03 s")
				&"ride",&"call":
					assert_eq(here,"EN ROUTE")
					assert_eq(there,"ARRIVES  03 s")
				&"cooldown":
					assert_eq(here,"READY IN  03 s")
					assert_eq(there,here)


func test_long_station_tooltip_keeps_one_line_in_the_world() -> void:
	var tag := {"kind":"note","label":"Inn Station\nExpress to Kaltenbrunn\n500 Scrip per squad"}
	var label := WorldMarks.label_text(tag,18)
	assert_string_contains(label,"Inn Station")
	assert_string_contains(label,"18 m")
	assert_false(label.contains("\n"))
	assert_false(label.contains(".."))
