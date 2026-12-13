extends GutTest
## T-411 (the owner: "add a church to the north of the INN, it will have a tunnel that goes to the Inn as well"):
## the churchyard behind its gate in the north fence, the church, its crypt and the smugglers' tunnel to the Old
## Cellar: the generated scene's doors, zones, windows, spawns and PerkSpot_Church, and the navmesh from the inn to the
## church both ways round (over the field and under it).

const MAP: String = "res://gravelight/maps/map00_crossroads/map00.tscn"
const CY: float = -3.2


func test_doors_and_prices() -> void:
	var map: Node = (load(MAP) as PackedScene).instantiate()
	for row: Array in [["Door_Kirchhof", 1250, &"FRIEDHOF", ["GROUNDS"]], ["Door_Kirche", 1000, &"KIRCHE", ["FRIEDHOF"]],
			["Door_KirchhofEast", 1250, &"FRIEDHOF", ["GROUNDS"]], ["Door_KircheTower", 1000, &"KIRCHE", ["FRIEDHOF"]],
			["Door_Krypta", 1250, &"KRYPTA", ["SCHMUGGLERGANG", "KIRCHE"]], ["Door_Tunnel", 1500, &"SCHMUGGLERGANG", ["KRYPTA", "OLD_CELLAR"]]]:
		var d: Node = map.find_child(str(row[0]), true, false)
		assert_not_null(d, str(row[0]))
		if d == null:
			continue
		assert_true(d is BuyDoor, str(row[0]))
		assert_eq(int(d.get("cost")), int(row[1]), str(row[0]))
		assert_eq(StringName(d.get("opens_zone")), row[2], str(row[0]))
		for z: String in row[3]:
			assert_true(Array(d.get("also_opens")).has(z), "%s also opens %s" % [row[0], z])
	assert_true(map.find_child("Door_Kirchhof", true, false) is GateDoor, "the churchyard's gate swings")
	assert_eq(NodePath(map.find_child("Door_Kirche", true, false).get("swing_node")), NodePath("../KircheSouthDoor"))
	assert_eq(NodePath(map.find_child("Door_Krypta", true, false).get("swing_node")), NodePath("../KryptaGate"))
	assert_eq(NodePath(map.find_child("Door_KircheTower", true, false).get("swing_node")), NodePath("../KircheTowerDoor"))
	var gate: GateDoor = map.find_child("Door_Kirchhof", true, false)
	var church: GateDoor = map.find_child("Door_Kirche", true, false)
	assert_ne(gate.link_group, &"")
	assert_ne(church.link_group, &"")
	assert_ne(gate.link_group, church.link_group)
	assert_eq(gate.link_group, map.find_child("Door_KirchhofEast", true, false).get("link_group"))
	assert_eq(church.link_group, map.find_child("Door_KircheTower", true, false).get("link_group"))
	# the tunnel's door stands in the Old Cellar's north wall
	var dt: Node3D = map.find_child("Door_Tunnel", true, false) as Node3D
	assert_almost_eq(dt.position, Vector3(21.7, CY, 0.0), Vector3(0.01, 0.01, 0.01))
	map.free()


func test_zones_windows_spawns_and_the_perk_spot() -> void:
	var map: Node = (load(MAP) as PackedScene).instantiate()
	var zones: Dictionary = {}
	for n: Node in map.find_children("Zone_*", "", true, false):
		var zid: StringName = StringName(n.get("zone_id"))
		zones[zid] = int(zones.get(zid, 0)) + 1
	for z: StringName in [&"FRIEDHOF", &"KIRCHE", &"KRYPTA", &"SCHMUGGLERGANG"]:
		assert_gt(int(zones.get(z, 0)), 0, "zone %s" % z)
	var names: Dictionary = GLData.load_json("res://data/maps/bake_config.json")
	var zn: Dictionary = ((names.get("maps", {}) as Dictionary).get("map00_crossroads", {}) as Dictionary).get("zone_names", {})
	for z2: String in ["FRIEDHOF", "KIRCHE", "KRYPTA", "SCHMUGGLERGANG"]:
		assert_true(zn.has(z2), "the minimap names %s" % z2)
	# the zone volumes say where a point is
	var probe: Dictionary = {Vector3(40, 0.5, -34): &"FRIEDHOF", Vector3(43, 0.5, -44): &"FRIEDHOF",
		Vector3(-4, 0.5, -48): &"FRIEDHOF", Vector3(15, 0.5, -34): &"FRIEDHOF", Vector3(5, 0.5, -56): &"FRIEDHOF", Vector3(16, 0.5, -46.8): &"KIRCHE",
		Vector3(28, 0.8, -46.8): &"KIRCHE", Vector3(4.7, 0.5, -46.8): &"KIRCHE", Vector3(25, CY + 0.5, -46.8): &"KRYPTA",
		Vector3(21.7, CY + 0.5, -30): &"SCHMUGGLERGANG", Vector3(21.7, CY + 0.5, -17): &"SCHMUGGLERGANG", Vector3(21.7, CY + 0.5, -3): &"SCHMUGGLERGANG"}
	for p: Vector3 in probe.keys():
		var hit: StringName = &""
		for n2: Node in map.find_children("Zone_*", "", true, false):
			var zv: Node3D = n2 as Node3D
			var sz: Vector3 = zv.get("size")
			var l: Vector3 = p - zv.position
			if absf(l.x) <= sz.x * 0.5 and absf(l.z) <= sz.z * 0.5 and l.y >= -0.5 and l.y <= sz.y:
				hit = StringName(zv.get("zone_id"))
				break
		assert_eq(hit, probe[p], "zone at %s" % str(p))
	for w: String in ["W_KIR_S", "W_KIR_N", "W_KIR_TURM"]:
		var b: Node = map.find_child(w, true, false)
		assert_true(b != null and StringName(b.get("zone_id")) == &"KIRCHE", w)
		var sp: Node = map.find_child("Spawn_" + w, true, false)
		assert_true(sp != null and StringName(sp.get("kind")) == &"window", "Spawn_" + w)
	var kinds: Dictionary = {}
	for s: Node in map.find_children("Spawn_*", "", true, false):
		var zid2: StringName = StringName(s.get("zone_id"))
		if zid2 in [&"FRIEDHOF", &"KRYPTA", &"SCHMUGGLERGANG"]:
			kinds["%s:%s" % [zid2, s.get("kind")]] = int(kinds.get("%s:%s" % [zid2, s.get("kind")], 0)) + 1
	assert_eq(int(kinds.get("FRIEDHOF:edge", 0)), MapChurchGen.EDGE_SPAWNS.size())
	assert_eq(int(kinds.get("FRIEDHOF:ground", 0)), 2)
	assert_eq(int(kinds.get("KRYPTA:ground", 0)), 2)
	assert_eq(int(kinds.get("SCHMUGGLERGANG:ground", 0)), 2)
	# the perk spot (a tonic is pinned to it in perk_layout.json "fixed" by its own work)
	var ps: Node3D = map.find_child("PerkSpot_Church", true, false) as Node3D
	assert_not_null(ps, "PerkSpot_Church")
	if ps != null:
		assert_true(ps.is_in_group(&"perk_spots") or ps.get_script() != null)
		assert_eq(str(ps.get("spot_id")), "Church")
		assert_true(MapChurchGen.CHANCEL.grow(-0.4).has_point(Vector2(ps.position.x, ps.position.z)), "in the chancel")
	# The church adds no shadow maps, even for the window highlights.
	for shaft: String in ["KirchNorthGlass", "KirchChancelGlass", "KirchRose"]:
		var light: SpotLight3D = map.find_child(shaft, true, false)
		assert_not_null(light, shaft)
		if light != null:
			assert_false(light.shadow_enabled)
			assert_gt(light.basis.z.y, 0.0, "from the glass towards the floor")
	for i: int in MapChurchGen.WALL_LAMPS.size():
		var lamp: OmniLight3D = map.find_child("OutKirchWalk%d" % i, true, false)
		assert_not_null(lamp)
		if lamp != null:
			assert_false(lamp.shadow_enabled)
	for lr: Array in MapChurchGen.LAMPS:
		var l2: Light3D = map.find_child(str(lr[0]), true, false) as Light3D
		assert_not_null(l2, str(lr[0]))
		if l2 != null:
			assert_false(l2.shadow_enabled, "%s casts no shadow" % lr[0])
	map.free()


## The navmesh: the field -> the gate -> the lane -> the churchyard -> the porch -> the nave -> down the crypt flight ->
## the tunnel -> the Old Cellar, and the dead's ways in (the pockets, the windows' inside points).
func test_navmesh_church_to_the_inn() -> void:
	var map: Node = (load(MAP) as PackedScene).instantiate()
	var region: NavigationRegion3D = map.find_child("Navigation", false, false) as NavigationRegion3D
	assert_not_null(region)
	if region == null:
		map.free()
		return
	map.remove_child(region)
	region.owner = null
	add_child_autofree(region)
	var map_rid: RID = region.get_world_3d().navigation_map
	var nave: Vector3 = Vector3(16, 0, -46.8)
	var synced: bool = false
	for i: int in 40:
		await wait_physics_frames(3)
		if NavigationServer3D.map_get_iteration_id(map_rid) > 0 and NavigationServer3D.map_get_closest_point(map_rid, nave).distance_to(nave) < 1.0:
			synced = true
			break
	assert_true(synced, "the navigation map synced with the nave on it")
	var cellar: Vector3 = Vector3(16.0, CY, 4.0)
	for c: Array in [["the field -> the lane", Vector3(15, 0, -20), Vector3(15, 0, -34)],
			["the field -> the churchyard", Vector3(15, 0, -20), Vector3(5, 0, -45)],
			["the churchyard -> the nave", Vector3(15, 0, -39), nave],
			["the nave -> the tower", nave, Vector3(4.7, 0, -46.8)],
			["the nave -> the chancel (the perk's walk)", nave, Vector3(27.2, MapChurchGen.CHANCEL_Y, -47.4)],
			["the nave -> the crypt", nave, Vector3(25.0, CY, -43.0)],
			["the crypt -> the store chamber", Vector3(25.0, CY, -43.0), Vector3(21.7, CY, -17.0)],
			["the chamber -> the wall-buy spot", Vector3(21.7, CY, -17.0), Vector3(23.9, CY, -17.0)],
			["the chamber -> the Old Cellar", Vector3(21.7, CY, -17.0), cellar],
			["the Old Cellar -> the nave (under the field)", cellar, nave],
			["a west pocket -> the churchyard", MapChurchGen.EDGE_SPAWNS[0][0], Vector3(2, 0, -44.5)],
			["an east pocket -> the churchyard", MapChurchGen.EDGE_SPAWNS[3][0], Vector3(40, 0, -52)],
			["W_KIR_N's spawn -> its window", Vector3(10.0, 0, -55.25), Vector3(10.0, 0, -52.7)],
			["W_KIR_TURM's spawn -> its window", Vector3(-1.25, 0, -46.8), Vector3(1.3, 0, -46.8)],
			["W_KIR_S's spawn -> its window", Vector3(21.5, 0, -39.05), Vector3(21.5, 0, -40.9)],
			["the niche's spawn -> the tunnel", Vector3(18.15, CY, -17.0), Vector3(21.7, CY, -25.0)]]:
		var path: PackedVector3Array = NavigationServer3D.map_get_path(map_rid, c[1], c[2], true)
		var reached: bool = not path.is_empty() and path[path.size() - 1].distance_to(c[2]) < 1.0
		assert_true(reached, "%s (ends %s)" % [c[0], str(path[path.size() - 1]) if not path.is_empty() else "nowhere"])
	# A detour through the original gate or around the pews would still reach
	# the endpoint. The new walks need a clear direct line, too.
	for walk: Array in [
			[Vector3(40, 0, -27), Vector3(40, 0, -54.7)],
			[Vector3(40, 0, -54.7), Vector3(-2.3, 0, -54.7)],
			[Vector3(-2.3, 0, -54.7), Vector3(-2.3, 0, -39.6)],
			[Vector3(-2.3, 0, -39.6), Vector3(11, 0, -39.6)],
			[Vector3(19, 0, -39.6), Vector3(40, 0, -39.6)],
			[Vector3(11, 0, -39.6), Vector3(11, 0, -36)],
			[Vector3(11, 0, -36), Vector3(19, 0, -36)],
			[Vector3(19, 0, -36), Vector3(19, 0, -39.6)],
			[Vector3(4.7, 0, -54.7), Vector3(4.7, 0, -46.8)],
			[Vector3(15, 0, -34), Vector3(15, 0, -46.8)]]:
		var path: PackedVector3Array = NavigationServer3D.map_get_path(map_rid, walk[0], walk[1], true)
		assert_gte(path.size(), 2, "walk from %s to %s" % walk)
		if path.size() < 2:
			continue
		assert_lt(path[0].distance_to(walk[0]), 0.45)
		assert_lt(path[-1].distance_to(walk[1]), 0.45)
		for point: Vector3 in path:
			assert_lt(point.distance_to(Geometry3D.get_closest_point_to_segment(point, walk[0], walk[1])), 0.5, "direct walk from %s to %s" % walk)
	# the tunnel runs underground the whole way (no shortcut over the field)
	var under: PackedVector3Array = NavigationServer3D.map_get_path(map_rid, Vector3(25.0, CY, -43.0), cellar, true)
	for p: Vector3 in under:
		assert_lt(p.y, -2.0, "under the field at %s" % str(p))
	# nothing walkable between the churchyard's wall and the grounds' north pockets
	var gap: PackedVector3Array = NavigationServer3D.map_get_path(map_rid, Vector3(15, 0, -20), Vector3(5, 0, -37.6), true)
	assert_true(gap.is_empty() or gap[gap.size() - 1].distance_to(Vector3(5, 0, -37.6)) > 0.45, "the strip behind the north pockets stays carved")
	map.free()


func test_layout_constants() -> void:
	assert_true(LandscapeTerrain.DEFAULT_ANNEX.has(MapChurchGen.ANNEX), "the terrain has a hole under the churchyard")
	var y: Rect2 = MapChurchGen.YARD
	assert_true(MapChurchGen.ANNEX.encloses(Rect2(y.position.x, y.position.y, y.size.x, -40.0 - y.position.y)), "the churchyard north of the old slab (z -40) is on the flat ground")
	assert_eq(fmod(MapChurchGen.ANNEX.position.x, LandscapeTerrain.CELL), 0.0)
	assert_eq(fmod(MapChurchGen.ANNEX.size.x, LandscapeTerrain.CELL), 0.0)
	# the tunnel's doorway in the Old Cellar keeps clear of the Sten's chalk (x 18.93) and the east light well (x 24)
	assert_gt(MapChurchGen.TUN_DOOR_X.x, 19.8)
	assert_lt(MapChurchGen.TUN_DOOR_X.y, 23.6)
	# the frozen stream keeps off the pockets (its channel only sinks 4 m and more from the flat ground)
	for pk: Rect2 in MapChurchGen.pockets():
		assert_gt(LandscapeTerrain.stream_distance(pk.get_center().x, pk.get_center().y), 4.0, "pocket %s off the stream" % str(pk))
		var c: Vector2 = pk.get_center()
		var an: Rect2 = MapChurchGen.ANNEX
		var off: Vector2 = Vector2(maxf(maxf(an.position.x - c.x, 0.0), c.x - an.end.x), maxf(maxf(an.position.y - c.y, 0.0), c.y - an.end.y))
		assert_lt(off.length(), 4.0, "pocket %s beside the flat ground (the terrain is still level there)" % str(pk))
	# the grounds' old pockets stay clear of the churchyard
	for gp: Rect2 in load("res://gravelight/tools_src/gen_map00.gd").edge_pockets():
		assert_false(gp.intersects(MapChurchGen.YARD.grow(0.5)), "grounds pocket %s clear of the churchyard" % str(gp))
		assert_false(gp.intersects(MapChurchGen.LANE), "grounds pocket %s clear of the lane" % str(gp))
		assert_false(gp.intersects(MapChurchGen.EAST_LANE), "grounds pocket %s clear of east path" % str(gp))


## The owner, 2026-12-13: "the crypt door needs work because the player can bypass it". The flight's well is closed
## from the nave floor on every side but the bought gate, at knee, chest and head height: the south parapet and its
## screen, the east end's parapet and screen (KryptaWellE / KryptaScreenE; before them the north aisle walked round
## the screen's end and dropped 3 m onto the flight's foot, past the gate), the nave's north wall.
func test_crypt_well_closed_but_for_the_gate() -> void:
	var map: Node = (load(MAP) as PackedScene).instantiate()
	var boxes: Array = _collider_boxes(map)
	var st: Rect2 = MapChurchGen.STAIR
	var probes: Array = []
	var x: float = st.position.x + 0.3
	while x < st.end.x:   # the south side: from the aisle north into the well
		probes.append([Vector3(x, 0, st.end.y + 0.8), Vector3(x, 0, st.end.y - 0.4)])
		x += 0.5
	var z: float = st.position.y + 0.2
	while z < st.end.y:   # the east end: from the north aisle west into the well
		probes.append([Vector3(st.end.x + 0.8, 0, z), Vector3(st.end.x - 0.4, 0, z)])
		z += 0.4
	probes.append([Vector3(st.end.x + 0.6, 0, st.end.y + 0.6), Vector3(st.end.x - 0.4, 0, st.end.y - 0.4)])   # the corner
	x = st.position.x + 0.3
	while x < st.end.x:   # the north side: the nave's north wall
		probes.append([Vector3(x, 0, st.position.y - 1.0), Vector3(x, 0, st.position.y + 0.4)])
		x += 0.5
	for p: Array in probes:
		for h: float in [0.3, 1.2, 2.0]:
			var a: Vector3 = (p[0] as Vector3) + Vector3.UP * h
			var b: Vector3 = (p[1] as Vector3) + Vector3.UP * h
			assert_true(_segment_blocked(boxes, a, b), "the crypt's well is closed from %s to %s" % [a, b])
	# the screens keep their no_mantle mark (a climb onto the parapet beside them ends nowhere)
	for n: String in ["KryptaScreen", "KryptaScreenE"]:
		var s: Node = map.find_child(n, true, false)
		assert_not_null(s, n)
		if s != null:
			assert_true(bool(s.get_meta("no_mantle", false)), "%s has no_mantle" % n)
	map.free()


## Every box collider under the map: [its global transform (the chain of Node3D transforms up to the map), half size].
func _collider_boxes(map: Node) -> Array:
	var out: Array = []
	for cs: Node in map.find_children("*", "CollisionShape3D", true, false):
		var shape: BoxShape3D = (cs as CollisionShape3D).shape as BoxShape3D
		if shape == null or (cs as CollisionShape3D).disabled:
			continue
		var xf: Transform3D = Transform3D.IDENTITY
		var n: Node = cs
		while n != null and n != map:
			if n is Node3D:
				xf = (n as Node3D).transform * xf
			n = n.get_parent()
		out.append([xf, shape.size * 0.5])
	return out


func _segment_blocked(boxes: Array, a: Vector3, b: Vector3) -> bool:
	for bx: Array in boxes:
		var inv: Transform3D = (bx[0] as Transform3D).affine_inverse()
		var la: Vector3 = inv * a
		var lb: Vector3 = inv * b
		var he: Vector3 = bx[1]
		if AABB(-he, he * 2.0).intersects_segment(la, lb) != null:
			return true
	return false
