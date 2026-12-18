extends GutTest
const Split := preload("res://gravelight/world/front_pressure.gd")
const District := preload("res://gravelight/world/front_stream.gd")

func test_squad_allocation() -> void:
	assert_eq(Split.quotas([2,2,0],24,0),[12,12,0])
	assert_eq(Split.quotas([1,3,0],24,0),[6,18,0])
	assert_eq(Split.quotas([0,1,0],24,0),[0,24,0])
	assert_eq(Split.quotas([1,1,1],2,2),[1,0,1])
	assert_eq(Split.quotas([0,0,0],12,1),[0,0,0])
	for n in 25:
		var quota := Split.quotas([1,2,1],n,n)
		assert_eq(quota[0]+quota[1]+quota[2],n)

func test_underground_and_surface_overlap() -> void:
	var links := GLData.load_json("res://data/gravelight/world_links.json")
	assert_eq(District.district(Vector3(100,-10,66),links),District.INN)
	assert_eq(District.district(Vector3(174,-12,227),links),District.MINE)
	assert_eq(District.district(Vector3(120,0,98),links),District.ROAD)
	assert_eq(District.district(Vector3(500,0,181),links),District.MINE)
	assert_eq(District.district(Vector3(10,0,5),links),District.INN)

func test_reserved_passengers_are_not_ground_targets() -> void:
	var saved := GameState.flags.duplicate()
	for key in [&"front_train", &"front_bomber", &"front_express"]:
		GameState.flags[key] = {"p": [2,3]}
		assert_true(GameState.front_passenger(3),str(key))
		assert_false(GameState.front_passenger(4))
		GameState.flags[key] = {"p": []}
		assert_false(GameState.front_passenger(3))
	GameState.flags.assign(saved)
