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
	for centre: Vector3 in deep.gen.bays:
		assert_eq(md.zone_label_at(centre), deep.gen.bays[centre], "the map names this chamber")
	assert_eq(base.zone_label_at(Vector3(10,-10,10)), "", "no match data leaked into the original map")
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

## T-417 "never a soft-lock": with no grenade in hand, the paid descents plus a charge crate on every main wall reach
## The Bottom from the surface. Without the crates it is out of reach, so the walls really are on the main route.
func test_every_main_route_opens_without_a_grenade() -> void:
	var walls := {}
	for s: Dictionary in GLData.load_json("res://data/gravelight/map00.json").blast_walls:
		walls[s.id] = s
	var with_crates := func(id: String) -> bool:
		return walls.has(id) and bool(walls[id].main) and int(walls[id].price) > 0 and "charge" in walls[id].explosives
	var no_crates := func(_id: String) -> bool:
		return false
	var bottom := Vector3(26,-27,10)
	assert_true(_reach(with_crates).has(bottom), "the Bottom with zero grenades")
	assert_false(_reach(no_crates).has(bottom), "a blast wall really stands on the main route")
	assert_false(_reach(with_crates).has(Vector3(26,-10,18)), "the cache stays a grenade secret")
	for room: Vector3 in [Vector3(10,-10,10), Vector3(18,-10,10), Vector3(2,-19,10), Vector3(18,-19,10)]:
		assert_true(_reach(with_crates).has(room), "main room %s" % room)

func _reach(seal_open: Callable) -> Dictionary:
	var g := Gen.new()
	var adj := {&"top": []}
	for c: Vector3 in g.bays:
		adj[c] = []
	for c: Vector3 in g.bays:
		for d: Vector3 in [Vector3.RIGHT, Vector3.BACK]:
			var n: Vector3 = c + d * 8
			var mid: Vector3 = c + d * 4
			if g.bays.has(n) and (not Gen.SEALS.has(mid) or seal_open.call(Gen.SEALS[mid])):
				adj[c].append(n)
				adj[n].append(c)
	for k: String in Deep.ROUTES:
		var row: Array = Deep.ROUTES[k]
		if int(row[2]) <= 0 and not seal_open.call(k):
			continue
		var ends: Array = []
		for at: Vector3 in [row[0], row[1]]:
			if at.y > -6:
				ends.append(&"top")   # the surface and the Undercroft are one walkable place
			else:
				for c: Vector3 in g.bays:
					if c.distance_to(at) < 3.0:
						ends.append(c)
						break
		assert_eq(ends.size(), 2, "route %s lands in a bay" % k)
		if ends.size() == 2:
			adj[ends[0]].append(ends[1])
			adj[ends[1]].append(ends[0])
	var seen := {&"top": true}
	var todo: Array = [&"top"]
	while not todo.is_empty():
		for n: Variant in adj[todo.pop_back()]:
			if not seen.has(n):
				seen[n] = true
				todo.append(n)
	return seen
