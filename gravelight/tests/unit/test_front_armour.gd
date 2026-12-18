extends GutTest
const Heavy := preload("res://gravelight/world/front_armour.gd")
func test_schedule_and_blackouts() -> void:
	var cfg := GLData.load_json("res://data/gravelight/front_armour.json")
	assert_false(Heavy.eligible(15,-100,false,0,cfg))
	assert_true(Heavy.eligible(16,-100,false,0,cfg))
	assert_false(Heavy.eligible(17,16,false,0,cfg))
	assert_false(Heavy.eligible(20,16,false,0,cfg))
	assert_true(Heavy.eligible(21,16,false,0,cfg))
	assert_false(Heavy.eligible(33,17,true,0,cfg))
	assert_false(Heavy.eligible(33,17,false,float(cfg.odds),cfg))
	for lane: Array in cfg.lanes:
		assert_gt(ClimbLink._v3(lane[0]).distance_to(ClimbLink._v3(lane[1])),float(cfg.stand_off_m))

func test_armour_and_telegraph() -> void:
	var cfg := GLData.load_json("res://data/gravelight/front_armour.json")
	assert_lt(cfg.player_damage,100)
	assert_gt(cfg.tell_s,2.0)
	assert_gt(cfg.down_clear_m,cfg.radius_m)
	assert_gt(cfg.stand_off_m,cfg.radius_m)
	assert_gt(cfg.damage.launcher,cfg.damage.explosive)
	assert_eq(cfg.rear_mult,3.0)
	for id in ["tiger","is2"]:
		assert_gt(cfg.models[id].health,cfg.damage.sherman_75)
		assert_gt(cfg.models[id].size[2],cfg.models[id].size[0])


func test_idle_tick_never_looks_up_an_unselected_model() -> void:
	var heavy := Heavy.new()
	heavy._physics_process(1.0 / 60.0)
	assert_eq(heavy.state, &"idle")
	assert_eq(heavy.kind, "")
	assert_eq(heavy.age, 0.0)
	assert_eq(heavy.shots, 0)
	heavy.free()
