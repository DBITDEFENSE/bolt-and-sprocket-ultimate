extends GutTest
const Train := preload("res://gravelight/world/front_train.gd")
const Art := preload("res://gravelight/world/front_train_art.gd")


func test_both_orientations_stay_inside_the_tunnel() -> void:
	var link: Dictionary = GLData.load_json("res://data/gravelight/world_links.json").train
	var cfg := GLData.load_json("res://data/gravelight/front_train.json")
	var path := Train.curve(link.points)
	var length := path.get_baked_length()
	assert_gt(length, 185.0)
	var max_heading_change := 0.0
	var min_gap := INF
	var previous := Vector3.RIGHT
	for i in 201:
		var t := lerpf(float(cfg.clearance_m), length - float(cfg.clearance_m), i / 200.0)
		var front := Art.pose(path, t + cfg.car_spacing_m * 0.5)
		var back := Art.pose(path, t - cfg.car_spacing_m * 0.5)
		max_heading_change = maxf(max_heading_change, previous.angle_to(front.basis.x))
		min_gap = minf(min_gap, front.origin.distance_to(back.origin))
		previous = front.basis.x
	assert_lt(max_heading_change, deg_to_rad(15.0), "a coupled car cannot pivot abruptly at a route knot")
	assert_gt(min_gap, 3.35, "the tubs never intersect")
	assert_gt(float(cfg.clearance_m), float(cfg.car_spacing_m) * 0.5 + 1.68, "both end buffers fit")


func test_each_boarding_window_finishes_before_the_next_stop() -> void:
	var link: Dictionary = GLData.load_json("res://data/gravelight/world_links.json").train
	var cfg := GLData.load_json("res://data/gravelight/front_train.json")
	assert_eq(cfg.attack_windows.size(), 2)
	var free := 0.0
	for t: float in cfg.attack_windows:
		assert_gt(t * float(link.duration), free)
		free = t * float(link.duration) + float(cfg.defend_s)
	assert_lt(free, float(link.duration))
	assert_gt(float(cfg.defend_s), float(cfg.climb_s) + float(cfg.attack_delay_s))


func test_host_packet_occupancy_is_a_snapshot() -> void:
	var train := Train.new()
	autofree(train)
	train.cfg = {"sync_s":0.25}
	var prior: Variant = GameState.flags.get(Train.FLAG)
	train.dock = 1
	train.state = &"ride"
	train.elapsed = 12.25
	train.riders.append(4)
	train._publish()
	var packet: Dictionary = GameState.flags[Train.FLAG]
	train.riders.clear()
	assert_eq(packet.p.size(), 1)
	assert_eq(packet.p[0], 4)
	assert_eq(packet.s, &"ride")
	assert_eq(packet.d, 1)
	assert_eq(packet.t, 12.25)
	if prior == null:
		GameState.flags.erase(Train.FLAG)
	else:
		GameState.flags[Train.FLAG] = prior
