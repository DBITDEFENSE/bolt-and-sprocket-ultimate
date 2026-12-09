extends GutTest
## T-387 (UPDATE 28 item 6): the big models. GRAVELIGHT ONE (the C-47 wreck) gets its night look on the crashed
## model's outer skin only (the intact cutscene aircraft and the cabin lining keep theirs) without a triangle more;
## Kaltenbrunn's locomotive and boxcar are RailStock models that build at both LODs inside their budgets, stay inside
## their colliders, and stand where gen_map01 places them; the Rail Yard's colliders and Map 1's navmesh are exactly
## what they were before the models changed (fingerprints taken from map01.tscn at u28-lead 8e20441c).

const MAP01: String = "res://gravelight/maps/map01_kaltenbrunn/map01.tscn"
## Budgets (full model / far model), triangles and surfaces (draw calls per pass).
const LOCO_TRIS: int = 22000
const VAN_TRIS: int = 10000
const MAX_SURFACES: int = 13
const C47_LOD0_TRIS: int = 44569   # assets/ours/world/c47_crashed/stats.json: the geometry is not touched

## The Rail Yard's colliders as they were (gen_map01 box(): name -> [centre, size]; LocoCab is drawn-only and hidden,
## so it builds nothing).
const RAIL_COLLIDERS: Dictionary = {
	"Boxcar": [Vector3(57.0, 1.7, 24.0), Vector3(3.0, 3.4, 12.0)],
	"Locomotive": [Vector3(52.5, 1.9, 33.0), Vector3(4.0, 3.8, 14.0)],
	"Prop_B_LocoBuffers": [Vector3(52.5, 0.7, 25.65), Vector3(3.8, 1.4, 0.7)],
}
## Map 1's navmesh before T-387: [regions, vertices, polygons, rounded vertex sum], read from u28-lead's map01.tscn
## (8e20441c) by nav_fingerprint below: [10, 1148, 1053, 48578621]. T-393 (UPDATE 29) then added a bake-only block
## under the Crucible (NavBlock_Crucible; region Nav_I_CORE_9 only, test_u29_kaltenbrunn pins each region), which
## makes it the figure below. The models still change nothing in it.
const NAV_BEFORE: Array = [10, 1148, 1053, 48576546]


func _materials_named(n: Node, slot: String) -> Array:
	var out: Array = []
	for mi: MeshInstance3D in WorldArt.meshes(n):
		if mi.mesh == null:
			continue
		for s: int in mi.mesh.get_surface_count():
			var m: Material = mi.mesh.surface_get_material(s)
			if m != null and m.resource_name == slot and not out.has(m):
				out.append(m)
	return out


func test_the_wreck_has_its_night_look_and_the_cutscene_aircraft_not() -> void:
	C47Art.reset()
	var n: Node3D = C47Art.instance("crashed")
	assert_not_null(n)
	if n == null:
		return
	var od: Array = _materials_named(n, "c47_od")
	assert_gt(od.size(), 0, "the olive skin is there")
	for m: Material in od:
		var sm: ShaderMaterial = m as ShaderMaterial
		assert_gt(float(sm.get_shader_parameter("night_rim")), 0.0, "the wreck's skin has the night rim")
		assert_gt(float(sm.get_shader_parameter("paint_fade")), 0.0, "and the bleached paint")
	for m2: Material in _materials_named(n, "c47_int"):
		var v: Variant = (m2 as ShaderMaterial).get_shader_parameter("night_rim")
		assert_true(v == null or float(v) == 0.0, "the cabin's lining has no rim")
	var imp: MeshInstance3D = n.find_child("Impostor", true, false) as MeshInstance3D
	if imp != null:
		assert_gt(float((imp.material_override as ShaderMaterial).get_shader_parameter("night_rim")), 0.0, "the far card keeps an outline")
	var intact: Node3D = C47Art.instance("intact")
	if intact != null:
		for m3: Material in _materials_named(intact, "c47_od"):
			var v2: Variant = (m3 as ShaderMaterial).get_shader_parameter("night_rim")
			assert_true(v2 == null or float(v2) == 0.0, "the cutscene's aircraft keeps its plain skin")
		intact.free()
	# not a triangle more: the night is all in the materials
	var tris: int = 0
	for mi: MeshInstance3D in WorldArt.meshes(n):
		if String(mi.name).ends_with("_LOD0"):
			tris += StockMesh.triangles(mi.mesh)
	assert_lte(tris, C47_LOD0_TRIS, "the wreck's LOD0 is the build's (%d)" % tris)
	n.free()


func test_the_skin_shader_reads_the_daylight() -> void:
	var src: String = FileAccess.get_file_as_string("res://gravelight/world/c47/c47_skin.gdshaderinc")
	assert_true(src.contains("global uniform float gl_daylight"), "the rim follows the night")
	assert_false(src.contains("(FRONT_FACING") or src.contains("FRONT_FACING ?"), "no FRONT_FACING in the skin (T-211's Vulkan trap)")


func test_rail_stock_builds_inside_its_budget() -> void:
	for k: String in RailStock.KINDS:
		var t_us: int = Time.get_ticks_usec()
		var m0: ArrayMesh = RailStock.make_mesh(k, true)
		var m1: ArrayMesh = RailStock.make_mesh(k, false)
		gut.p("%s: both LODs built in %.1f ms (once per load: cached)" % [k, float(Time.get_ticks_usec() - t_us) / 1000.0])
		assert_not_null(m0, "%s builds" % k)
		assert_not_null(m1, "%s far model builds" % k)
		if m0 == null or m1 == null:
			continue
		var t0: int = StockMesh.triangles(m0)
		var t1: int = StockMesh.triangles(m1)
		gut.p("%s: LOD0 %d tris %d surfaces, LOD1 %d tris %d surfaces" % [k, t0, m0.get_surface_count(), t1, m1.get_surface_count()])
		assert_lte(t0, LOCO_TRIS if k == "locomotive" else VAN_TRIS, "%s within its triangle budget" % k)
		assert_lt(t1 * 2, t0, "%s far model is under half the near one" % k)
		assert_lte(m0.get_surface_count(), MAX_SURFACES, "%s draw calls" % k)
		for s: int in m0.get_surface_count():
			assert_not_null(m0.surface_get_material(s), "%s surface %s has a material" % [k, m0.surface_get_name(s)])


func test_rail_stock_stays_inside_its_colliders() -> void:
	# the locomotive: x -2..2, z -7..7 to 3.8; the cab (z 3..7) to 4.8; buffers to -7.7 (Prop_B_LocoBuffers) and the
	# rear's 0.25 m; the chimney and dome stand over 3.8 as the old ones did (4.35)
	var lo: AABB = RailStock.make_mesh("locomotive", true).get_aabb()
	assert_gte(lo.position.x, -2.0, "loco west side")
	assert_lte(lo.end.x, 2.0, "loco east side")
	assert_gte(lo.position.z, -7.71, "loco front (buffers)")
	assert_lte(lo.end.z, 7.26, "loco rear (buffers)")
	assert_lte(lo.end.y, 4.8, "loco top (the old cab roof's snow reached 4.83; nothing collides above 3.8)")
	assert_gte(lo.position.y, 0.15, "loco's tyres on the rail heads (0.22), the flanges just under them")
	# the boxcar: x -1.5..1.5 (+ the frame, door leaves and rails: 0.07 out at most; the roof's eaves over head height),
	# z -6..6 (+ buffers 0.5), roof and its snow under 3.4
	var bo: AABB = RailStock.make_mesh("boxcar", true).get_aabb()
	assert_gte(bo.position.x, -1.61, "van west (eaves)")
	assert_lte(bo.end.x, 1.61, "van east (eaves)")
	assert_gte(bo.position.z, -6.51, "van north (buffers)")
	assert_lte(bo.end.z, 6.51, "van south (buffers)")
	assert_lte(bo.end.y, 3.4, "van roof under the collider's top (a bell may stand at 3.75)")
	assert_gte(bo.position.y, 0.15, "van's tyres on the rail heads")


func test_map01_places_them_and_keeps_its_colliders() -> void:
	var map: Node = (load(MAP01) as PackedScene).instantiate()
	for pair: Array in [["RailStock_Locomotive", "locomotive", Vector3(52.5, 0, 33)], ["RailStock_Boxcar", "boxcar", Vector3(57, 0, 24)]]:
		var rs: Node3D = map.find_child(str(pair[0]), true, false) as Node3D
		assert_not_null(rs, "%s placed" % pair[0])
		if rs != null:
			assert_eq(str(rs.get("kind")), str(pair[1]))
			assert_true(rs.position.is_equal_approx(pair[2]), "%s at %s" % [pair[0], rs.position])
	var geo: Node = map.find_child("Geometry", false, false)
	assert_not_null(geo)
	for nm: String in RAIL_COLLIDERS.keys():
		var b: Node3D = geo.find_child(nm, true, false) as Node3D if geo != null else null
		assert_not_null(b, "collider %s" % nm)
		if b == null:
			continue
		var cs: CollisionShape3D = b.find_child("*", true, false) as CollisionShape3D
		for c: Node in b.get_children():
			if c is CollisionShape3D:
				cs = c
		assert_not_null(cs, "%s has its shape" % nm)
		if cs == null or not cs.shape is BoxShape3D:
			continue
		var want: Array = RAIL_COLLIDERS[nm]
		var centre: Vector3 = (b.transform * cs.transform).origin
		assert_true(centre.is_equal_approx(want[0]), "%s centre %s" % [nm, centre])
		assert_true((cs.shape as BoxShape3D).size.is_equal_approx(want[1]), "%s size %s" % [nm, (cs.shape as BoxShape3D).size])
	var fp: Array = nav_fingerprint(map)
	gut.p("map01 navmesh fingerprint %s" % [fp])
	if not NAV_BEFORE.is_empty():
		assert_eq(fp, NAV_BEFORE, "Map 1's navmesh is the one before the models")
	map.free()


## [regions, vertices, polygons, sum of every vertex coordinate x 100 rounded]: changes with any navmesh change.
static func nav_fingerprint(map: Node) -> Array:
	var regions: int = 0
	var verts: int = 0
	var polys: int = 0
	var sum: float = 0.0
	for r: Node in map.find_children("*", "NavigationRegion3D", true, false):
		var nm: NavigationMesh = (r as NavigationRegion3D).navigation_mesh
		if nm == null:
			continue
		regions += 1
		var vv: PackedVector3Array = nm.get_vertices()
		verts += vv.size()
		polys += nm.get_polygon_count()
		for v: Vector3 in vv:
			sum += v.x + v.y * 3.0 + v.z * 7.0
	return [regions, verts, polys, int(round(sum * 100.0))]
