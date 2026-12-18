extends GutTest
const Route := preload("res://gravelight/world/jet/front_fighter.gd")
var fields: Array[Dictionary] = [
	{"center": Vector3(-230,0,66), "dir": Vector3.LEFT, "length": 340.0, "width": 16.0},
	{"center": Vector3(440,0,181), "dir": Vector3.RIGHT, "length": 340.0, "width": 16.0}
]


func test_both_finals_use_their_runway_not_the_previous_hangar() -> void:
	var cfg := GLData.load_json("res://data/gravelight/front_fighter.json")
	for i in fields.size():
		for e: Dictionary in JetAutoland.ends(fields[i]):
			var pos: Vector3 = e.thr - e.dir * 650.0 + Vector3.UP * 50
			assert_eq(Route.select_strip(fields, 1-i, pos, e.dir, cfg), i)
			assert_eq(Route.select_strip(fields, 1-i, e.thr, e.dir, cfg), i)


func test_midfield_does_not_oscillate() -> void:
	var cfg := GLData.load_json("res://data/gravelight/front_fighter.json")
	var mid: Vector3 = fields[0].center.lerp(fields[1].center, 0.5)
	for i in fields.size():
		assert_eq(Route.select_strip(fields, i, mid, Vector3.FORWARD, cfg), i)


func test_host_rejects_false_endpoints() -> void:
	var route := Route.new()
	autofree(route)
	route.cfg = GLData.load_json("res://data/gravelight/front_fighter.json")
	route.strips = fields
	route._exit = [Vector3(-72,0,24), Vector3(271,0,202)]
	var reported := Transform3D(Basis.IDENTITY, fields[0].center)
	assert_true(route.arrival_matches(fields[0].center, reported))
	assert_true(route.arrival_matches(route.exit_point(0), reported))
	assert_false(route.arrival_matches(fields[1].center, reported))
	assert_false(route.arrival_matches(fields[0].center, reported.translated(Vector3.UP * 10)))
	assert_false(route.arrival_matches(fields[0].center, Transform3D(Basis.IDENTITY, Vector3.INF)))
