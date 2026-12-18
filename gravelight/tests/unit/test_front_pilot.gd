extends GutTest
const Pilot := preload("res://gravelight/bots/front_pilot.gd")
func test_wedge_moves_with_leader() -> void:
	var cfg: Dictionary = GLData.table("vehicle_bots").front_escort
	for direction: Vector3 in [Vector3.RIGHT,Vector3.FORWARD,Vector3.LEFT]:
		var a := Pilot.formation(Vector3.ZERO,direction,0,cfg)
		var b := Pilot.formation(Vector3.ZERO,direction,1,cfg)
		var c := Pilot.formation(Vector3.ZERO,direction,2,cfg)
		assert_lt(a.dot(direction),0.0)
		assert_lt(c.dot(direction),a.dot(direction))
		assert_almost_eq(a.distance_to(b),2.0*float(cfg.lateral_m),0.001)
		assert_gt(a.y,0.0)
func test_no_fire_near_crew_or_target() -> void:
	var lead := Vector3(200,80,0)
	var at := Vector3(0,80,0)
	for p: Vector3 in [Vector3(100,81,0),Vector3(205,80,9),Vector3(11,80,0)]:
		assert_false(Pilot.clear_shot(at,lead,PackedVector3Array([p]),35.0))
	assert_true(Pilot.clear_shot(at,lead,PackedVector3Array([Vector3.ZERO]),35.0))
