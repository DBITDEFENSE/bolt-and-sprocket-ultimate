extends GutTest
const Deep := preload("res://gravelight/world/inn_deep.gd")
const Gen := preload("res://gravelight/tools_src/gen_map00_deep.gd")

func test_gate_not_just_zone() -> void:
	var d := Deep.new()
	var door := BuyDoor.new()
	d.gate = door
	assert_false(d.permitted("ossuary"))
	door.is_open = true
	assert_true(d.permitted("ossuary"))
	door.boss_locked = true
	assert_false(d.permitted("ossuary"))
	d.free()
	door.free()

func test_floors_and_landings() -> void:
	var deep := Deep.new()
	var base := MapData.for_map(&"map00_crossroads")
	var md := deep.floor_plan(base)
	for key: String in Deep.ROUTES:
		var path: Array = Deep.ROUTES[key]
		assert_ne(md.floor_at(path[0]),md.floor_at(path[1]),key)
		assert_true(deep.gen.bays.keys().any(func(c: Vector3) -> bool: return c.distance_to(path[1])<3.0),key)
	assert_eq(md.floor_count(),base.floor_count()+3)
	assert_true(Deep.wet(Vector3(10,-10,18)))
	assert_false(Deep.wet(Vector3(7,-10,18)))
	assert_false(Deep.wet(Vector3(10,-19,18)))
	deep.free()

func test_two_real_loops_and_separate_cache() -> void:
	var g := Gen.new()
	for x in [2,10,18]:
		for z in [10,18]:
			assert_true(g.bays.has(Vector3(x,-10,z)))
	assert_eq(Gen.SEALS[Vector3(22,-10,18)],"cache")
	assert_eq(Gen.SEALS[Vector3(22,-19,10)],"winze")

func test_only_explosives_and_charges_can_break_earth() -> void:
	var walls: Array = GLData.load_json("res://data/gravelight/map00.json").blast_walls
	var count := 0
	for s: Dictionary in walls:
		assert_eq(Deep.Wall.remaining(s,100,"knife",9999,true),100.0)
		assert_eq(Deep.Wall.remaining(s,100,"panzerschreck",55,false),45.0)
		assert_eq(Deep.Wall.remaining(s,100,"frag",1,true),0.0)
		if s.main:
			count += 1
			assert_gt(int(s.price),0)
			assert_eq(Deep.Wall.remaining(s,s.hp,"charge",1,false),0.0)
	assert_eq(count,2)
