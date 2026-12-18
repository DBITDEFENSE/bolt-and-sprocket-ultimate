extends GutTest

const Transport := preload("res://gravelight/world/front_bomber.gd")
const Airframe := preload("res://gravelight/world/front_bomber_airframe.gd")


func test_circuits_take_off_and_land_on_both_aprons() -> void:
	var link: Dictionary = GLData.load_json("res://data/gravelight/world_links.json").bomber
	var cfg := GLData.load_json("res://data/gravelight/front_bomber.json")
	var strip := GLData.load_json("res://data/gravelight/front_strip.json")
	assert_eq(link.points[1],strip.bomber)
	assert_eq(cfg.seats.size(),4)
	assert_gt(float(link.cost),0.0)
	assert_gt(float(link.cooldown),float(link.duration))
	for i in 2:
		var a := Airframe.point(link.points[i])
		var b := Airframe.point(link.points[1-i])
		var path := Airframe.circuit(a,b,cfg.runway_z[i],cfg.runway_z[1-i],cfg.cruise_m)
		var takeoff := Airframe.pose(path,0,0)
		var touchdown := Airframe.pose(path,1,0)
		assert_almost_eq(takeoff.origin,a,Vector3.ONE*0.01)
		assert_almost_eq(touchdown.origin,b,Vector3.ONE*0.01)
		assert_gt(takeoff.basis.z.x*signf(a.x-b.x),.97)
		assert_gt(touchdown.basis.z.x*signf(b.x-a.x),.97)
		assert_gt(Airframe.pose(path,.5,0).origin.y,50.0)
		var valid := true
		for sample in 481:
			var pose := Airframe.pose(path,sample/480.0,deg_to_rad(float(cfg.bank_deg)))
			valid = valid and pose.is_finite() and pose.origin.y >= 0 and pose.basis.y.y > .75
		assert_true(valid,"level and finite clearance from stand through rollout")


func test_passenger_snapshots_are_independent_of_both_train_and_next_manifest() -> void:
	var flight: Transport.Flight = autofree(Transport.Flight.new())
	var prior: Variant = GameState.flags.get(Transport.FLIGHT_FLAG)
	flight.cfg = {"sync_s":.2}
	flight.state = &"ride"
	flight.riders.append(2)
	flight._publish()
	var snap: Dictionary = GameState.flags[Transport.FLIGHT_FLAG]
	flight.riders.clear()
	assert_eq(snap.p[0],2)
	assert_eq(snap.s,&"ride")
	assert_true(flight.active_flight())
	assert_ne(Transport.FLIGHT_FLAG,Transport.Train.FLAG)
	# A new receiver applies the current manifest. An older network packet
	# must never steal its seat, even if that ticket still appears empty.
	var copy: Transport.Flight = autofree(Transport.Flight.new())
	copy.state = &"ride"
	copy._read_host()
	assert_eq(copy.riders, [2] as Array[int])
	GameState.flags[Transport.FLIGHT_FLAG] = {"n":0, "d":0, "s":&"ride", "p":[], "t":0.0, "x":{}}
	copy._read_host()
	assert_eq(copy.riders, [2] as Array[int])
	if prior == null:
		GameState.flags.erase(Transport.FLIGHT_FLAG)
	else:
		GameState.flags[Transport.FLIGHT_FLAG] = prior
