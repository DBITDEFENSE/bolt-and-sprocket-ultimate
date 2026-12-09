extends GutTest
## UPDATE 29 (T-393, the owner: "improve second map"): Kaltenbrunn's art and lighting pass. What a unit test can hold:
## the pass changed nothing a player or the dead can touch (the navmesh, every collider under Geometry and every node
## under Gameplay are fingerprinted against the map as it was at u29-lead 253583d5), it added no shadowed omni lamp and
## kept the light count inside a tenth, every wall gun has its lamp drawn over it (the Rail Yard's Mosin-Nagant, the
## Upcoming list's "needs the map built again"), the Crucible's breast clears the 3.2 m Foreman over the walk behind the
## machine, and the audit's cameras stand where a player can.

const MAP01: String = "res://gravelight/maps/map01_kaltenbrunn/map01.tscn"
const CAMS: String = "res://data/gravelight/capture_cams.json"
const CAM_SET: String = "u29_kaltenbrunn"
## The map before this pass (u29-lead 253583d5), read by the helpers below; printed by every run.
## The art pass left the navmesh at [10, 1148, 1053, 48578621] and the colliders at [495, 495, 29090944]. The figures
## below are those plus one deliberate change in its own commit: NavBlock_Crucible and the ridge on its lid, two
## bake-only blocks under the Crucible (the navmesh ran under the machine; a squad bot was routed through its south
## end). They change region Nav_I_CORE_9 only, and add two bodies under Geometry whose collision map_root takes
## off at load.
const NAV_BEFORE: Array = [10, 1148, 1053, 48576546]   # the same figure test_u28_models pins
const COLLIDERS_BEFORE: Array = [497, 497, 29277214]
## Each navigation region: [vertices, polygons, rounded vertex sum]. All but Nav_I_CORE_9 are the art pass's (and
## u28's) figures; Nav_I_CORE_9 was [143, 137, 11365939] before the blocks (the same counts by chance: other corners).
const NAV_REGIONS: Dictionary = {
	"Nav_A_MINEHEAD_0": [175, 163, 2480450], "Nav_B_RAILYARD_1": [72, 58, 1992550], "Nav_C_ADMIN_2": [123, 113, 1745847],
	"Nav_D_BARRACKS_3": [132, 128, 3790175], "Nav_E_LIFT_4": [46, 30, 1743275], "Nav_M_STAIRS_5": [40, 36, 1357435],
	"Nav_F_CHAPEL_6": [141, 143, 7093300], "Nav_G_GENERATOR_7": [96, 80, 4965500], "Nav_H_LAB_8": [180, 165, 12044150],
	"Nav_I_CORE_9": [143, 137, 11363864],
}
const GAMEPLAY_BEFORE: Array = [227, "c1f74d06afce19d2b841da0631bfee9c"]
const LIGHTS_BEFORE: Dictionary = {"omni": 204, "spot": 6, "omni_shadow": 1, "spot_shadow": 2}
## The Foreman stands 3.2 m; nothing of the Crucible's housing may hang lower than this over the walk behind it.
const FOREMAN_CLEAR: float = 3.4

var _map: Node = null
static var _AUTO: RegEx = RegEx.create_from_string("@[0-9]+")


func before_all() -> void:
	_map = (load(MAP01) as PackedScene).instantiate()


func after_all() -> void:
	if _map != null:
		_map.free()


## [regions, vertices, polygons, sum of every vertex coordinate x 100 rounded] (test_u28_models' fingerprint).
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


## Every collision shape under the map's Geometry: [bodies, shapes, weighted sum of centres and sizes x 100 rounded].
static func collider_fingerprint(map: Node) -> Array:
	var geo: Node = map.get_node_or_null("Geometry")
	if geo == null:
		return []
	var bodies: int = 0
	var shapes: int = 0
	var sum: float = 0.0
	for n: Node in geo.find_children("*", "CollisionObject3D", true, false):
		bodies += 1
		var b: Node3D = n as Node3D
		for c: Node in b.get_children():
			var cs: CollisionShape3D = c as CollisionShape3D
			if cs == null or cs.shape == null:
				continue
			shapes += 1
			var o: Vector3 = (_to_map(b, map) * cs.transform).origin
			sum += o.x + o.y * 3.0 + o.z * 7.0
			if cs.shape is BoxShape3D:
				var s: Vector3 = (cs.shape as BoxShape3D).size
				sum += s.x * 11.0 + s.y * 13.0 + s.z * 17.0
	return [bodies, shapes, int(round(sum * 100.0))]


## Every node under Gameplay (doors, shops, spawns, windows, zones, machines): [nodes, a hash of each one's name,
## script, position and yaw to a centimetre and a degree].
static func gameplay_fingerprint(map: Node) -> Array:
	var gp: Node = map.get_node_or_null("Gameplay")
	if gp == null:
		return []
	var rows: PackedStringArray = []
	for n: Node in gp.find_children("*", "", true, false):
		var s: Script = n.get_script() as Script
		# (a node the generator left unnamed is "@Type@<instance count>": the count moves with every node made before it)
		var row: String = "%s|%s" % [_AUTO.sub(str(gp.get_path_to(n)), "@", true), s.resource_path if s != null else n.get_class()]
		if n is Node3D:
			var p: Vector3 = (n as Node3D).position
			row += "|%d,%d,%d|%d" % [roundi(p.x * 100.0), roundi(p.y * 100.0), roundi(p.z * 100.0), roundi(rad_to_deg((n as Node3D).rotation.y))]
		for k: String in ["cost", "price", "zone", "zone_id", "weapon_id", "perk_id", "door_id", "prompt"]:
			var v: Variant = n.get(k)
			if v != null:
				row += "|%s=%s" % [k, str(v)]
		rows.append(row)
	rows.sort()
	return [rows.size(), "\n".join(rows).md5_text()]


## The scene's lights: {"omni", "spot", "omni_shadow", "spot_shadow"}.
static func light_census(map: Node) -> Dictionary:
	var out: Dictionary = {"omni": 0, "spot": 0, "omni_shadow": 0, "spot_shadow": 0}
	for n: Node in map.find_children("*", "Light3D", true, false):
		var l: Light3D = n as Light3D
		if l is OmniLight3D:
			out["omni"] += 1
			if l.shadow_enabled:
				out["omni_shadow"] += 1
		elif l is SpotLight3D:
			out["spot"] += 1
			if l.shadow_enabled:
				out["spot_shadow"] += 1
	return out


static func _to_map(n: Node3D, map: Node) -> Transform3D:
	var xf: Transform3D = n.transform
	var p: Node = n.get_parent()
	while p != null and p != map:
		if p is Node3D:
			xf = (p as Node3D).transform * xf
		p = p.get_parent()
	return xf


func test_the_navmesh_is_the_one_before_the_pass() -> void:
	var fp: Array = nav_fingerprint(_map)
	gut.p("map01 navmesh fingerprint %s" % [fp])
	assert_eq(fp, NAV_BEFORE, "Map 1's navmesh is the art pass's plus the Crucible's block (the figure test_u28_models pins)")
	for r: Node in _map.find_children("*", "NavigationRegion3D", true, false):
		var nm: NavigationMesh = (r as NavigationRegion3D).navigation_mesh
		var sum: float = 0.0
		for v: Vector3 in nm.get_vertices():
			sum += v.x + v.y * 3.0 + v.z * 7.0
		assert_eq([nm.get_vertices().size(), nm.get_polygon_count(), int(round(sum * 100.0))], NAV_REGIONS.get(String(r.name), []),
			"%s is what it was (only Nav_I_CORE_9 changed, by the Crucible's block)" % r.name)


## True when (x, z) lies in a polygon of the Core's navmesh on the vault's floor.
func _on_core_nav(x: float, z: float) -> bool:
	var r: NavigationRegion3D = _map.find_child("Nav_I_CORE_9", true, false) as NavigationRegion3D
	var nm: NavigationMesh = r.navigation_mesh
	var vv: PackedVector3Array = nm.get_vertices()
	for i: int in nm.get_polygon_count():
		var pl: PackedInt32Array = nm.get_polygon(i)
		if vv[pl[0]].y > -14.0:   # the vault's floor and anything baked on top of a block in it; not the ramps
			continue
		var poly: PackedVector2Array = []
		for k: int in pl:
			poly.append(Vector2(vv[k].x, vv[k].z))
		if Geometry2D.is_point_in_polygon(Vector2(x, z), poly):
			return true
	return false


func test_the_navmesh_goes_round_the_crucible() -> void:
	var blocks: Array = _map.find_children("NavBlock_Crucible*", "StaticBody3D", true, false)
	assert_eq(blocks.size(), 2, "the Crucible has its navmesh block and the ridge on its lid")
	for b: Node in blocks:
		assert_true(b.is_in_group(&"bake_only"), "%s only shapes the bake (map_root takes its collision off)" % b.name)
		for c: Node in b.get_children():
			assert_false(c is MeshInstance3D and (c as MeshInstance3D).visible, "%s is not drawn" % b.name)
	for x: float in [45.5, 45.8, 46.2, 46.6, 46.9]:
		for z: float in [123.1, 123.6, 124.01, 124.5, 124.9]:
			assert_false(_on_core_nav(x, z), "no navmesh under the machine nor on the block's lid at (%.1f, %.1f)" % [x, z])
	assert_false(_on_core_nav(46.3, 124.8), "no navmesh through its south end, where the bot wedged against the crates")
	assert_true(_on_core_nav(44.2, 124.0), "the Crucible's front, where a player and a bot stand, is on the navmesh")
	assert_true(_on_core_nav(48.0, 124.0), "the walk behind the machine keeps its navmesh (the dead walk under the breast)")
	assert_true(_on_core_nav(47.6, 126.2), "the alcove behind it too")


func test_no_collider_moved() -> void:
	var fp: Array = collider_fingerprint(_map)
	gut.p("map01 collider fingerprint %s" % [fp])
	if not COLLIDERS_BEFORE.is_empty():
		assert_eq(fp, COLLIDERS_BEFORE, "every collision shape under Geometry is where and what it was")


func test_no_gameplay_node_moved() -> void:
	var fp: Array = gameplay_fingerprint(_map)
	gut.p("map01 gameplay fingerprint %s" % [fp])
	if not GAMEPLAY_BEFORE.is_empty():
		assert_eq(fp, GAMEPLAY_BEFORE, "every door, shop, spawn, window, zone and machine is where it was, at its price")


func test_no_new_shadowed_omni_and_the_lights_inside_a_tenth() -> void:
	var c: Dictionary = light_census(_map)
	gut.p("map01 lights %s" % [c])
	if LIGHTS_BEFORE.is_empty():
		return
	assert_lte(int(c["omni_shadow"]), int(LIGHTS_BEFORE.get("omni_shadow", 0)), "no new shadowed omni lamp (T-258: cube shadows cost the frame)")
	assert_lte(int(c["spot_shadow"]), int(LIGHTS_BEFORE.get("spot_shadow", 0)), "no new shadowed spot either")
	var before: int = int(LIGHTS_BEFORE.get("omni", 0)) + int(LIGHTS_BEFORE.get("spot", 0))
	assert_lte(int(c["omni"]) + int(c["spot"]), int(floor(float(before) * 1.1)), "the map's lights are no more than a tenth up (%d before)" % before)


## The Upcoming list's "a bracket lamp over the Rail Yard's wall gun": every wall gun has its own light and a lamp
## drawn over it (the generator's _dress_buy_lamps; the Mosin-Nagant got its wall with T-387's regeneration).
func test_every_wall_gun_has_its_lamp() -> void:
	var gp: Node = _map.get_node("Gameplay")
	var guns: int = 0
	for n: Node in gp.get_children():
		if not str(n.name).begins_with("WallBuy_"):
			continue
		guns += 1
		var id: String = str(n.name).trim_prefix("WallBuy_")
		var l: OmniLight3D = gp.get_node_or_null("BuyLight_" + id) as OmniLight3D
		assert_not_null(l, "%s has its light" % id)
		if l != null:
			assert_lt(l.position.distance_to((n as Node3D).position), 2.5, "%s: the light hangs by the gun" % id)
			assert_false(l.shadow_enabled, "%s: and casts no shadow" % id)
	assert_not_null(gp.get_node_or_null("WallBuy_mosin_nagant"), "the Rail Yard's Mosin-Nagant is on its wall")
	assert_gte(guns, 10, "ten wall guns on the map (%d)" % guns)


## The riveted breast over the walk behind the Crucible: the 3.2 m Foreman walks under it. Its girders, bearing plate
## and corbels are the surround's parts between the plinth's back and the wall.
func test_the_crucibles_breast_clears_the_foreman() -> void:
	var room: Dictionary = CrucibleRoom.room_default(CrucibleRoom.config_for("map01"))
	var back: float = float(room["back"])
	var low: float = INF
	var parts: int = 0
	for e: Array in CrucibleRoom.layout("map01"):
		if str((e[1] as Dictionary).get("kind")) != "surround":
			continue
		for ab: AABB in e[2]:
			if ab.end.z > CrucibleRoom.PLINTH_BACK + 0.05 and ab.position.z < back - 0.3:
				parts += 1
				low = minf(low, ab.position.y)
	gut.p("map01 Crucible: %d parts of the housing over the walk, the lowest at %.2f m" % [parts, low])
	assert_gt(parts, 0, "the breast still spans the walk")
	assert_gte(low, FOREMAN_CLEAR, "the lowest girder clears %.1f m (%.2f)" % [FOREMAN_CLEAR, low])


## The audit's lamps (gen_map01 _dress_u29_lamps): each black place has a light now, none of them shadowed.
func test_the_audits_black_places_have_a_lamp() -> void:
	var want: Dictionary = {
		"Core, north-west pillar's back": Vector3(21.6, -15.5, 105.0), "Core, north-east pillar's back": Vector3(46.4, -15.5, 105.0),
		"Core, south-west pillar's back": Vector3(21.6, -15.5, 127.0), "Core, the installers' bench": Vector3(46.4, -15.5, 127.0),
		"the lab's drift, west": Vector3(55.0, -15.6, 117.0), "the lab's drift, east": Vector3(67.0, -15.6, 113.0),
		"the lab's drift, the lantern": Vector3(58.0, -17.7, 117.55),
		"the chapel's ramp head": Vector3(21.95, -13.1, 92.5), "the generator's ramp head": Vector3(46.95, -12.5, 84.5),
		"the lab's ramp head": Vector3(75.95, -12.8, 100.5),
		"the locomotive's smokebox": Vector3(50.2, 0.3, 28.4), "the boxcar": Vector3(55.1, 0.3, 25.6),
		"the hoist house's north face": Vector3(20.0, 3.25, 9.3), "the chapel's confessional": Vector3(-15.1, -9.7, 86.6),
		"the maintenance stairs' foot, west": Vector3(-15.2, -9.6, 57.0),
		"the chapel's pews, west": Vector3(-1.0, -8.7, 61.3), "the chapel's pews, east": Vector3(21.0, -8.7, 61.3),
		"the locomotive's east side": Vector3(59.0, 3.2, 32.0),
		"the lab drift's first timbers": Vector3(49.75, -15.2, 115.0),
	}
	var lights: Array[Node] = _map.find_children("*", "OmniLight3D", true, false)
	for k: String in want.keys():
		var near: OmniLight3D = null
		for n: Node in lights:
			var l: OmniLight3D = n as OmniLight3D
			if _to_map(l, _map).origin.distance_to(want[k]) < 0.9:
				near = l
				break
		assert_not_null(near, "%s has a lamp" % k)
		if near != null:
			assert_false(near.shadow_enabled, "%s: no shadow" % k)


## The audit's cameras stand where a player can: over the map's navmesh, feet within reach of it.
func test_the_audit_cameras_stand_on_the_map() -> void:
	var f: FileAccess = FileAccess.open(CAMS, FileAccess.READ)
	assert_not_null(f, "capture_cams.json opens")
	if f == null:
		return
	var all: Dictionary = JSON.parse_string(f.get_as_text())
	var set_: Dictionary = (all.get("sets", all) as Dictionary).get(CAM_SET, {})
	var cams: Array = set_.get("cams", [])
	assert_gte(cams.size(), 150, "the set renders every zone before and after the power, by day and by night (%d cameras)" % cams.size())
	var verts: PackedVector3Array = []
	for r: Node in _map.find_children("*", "NavigationRegion3D", true, false):
		var nm: NavigationMesh = (r as NavigationRegion3D).navigation_mesh
		if nm != null:
			verts.append_array(nm.get_vertices())
	var seen: Dictionary = {}
	var off: PackedStringArray = []
	for c: Dictionary in cams:
		var p: Array = c.get("pos", [])
		var key: String = str(p)
		if p.size() != 3 or seen.has(key):
			continue
		seen[key] = true
		var at: Vector3 = Vector3(float(p[0]), float(p[1]), float(p[2]))
		var best: float = INF
		for v: Vector3 in verts:
			if absf(v.y - at.y) < 1.6:
				best = minf(best, Vector2(v.x - at.x, v.z - at.z).length())
		if best > 6.0:
			off.append("%s %.1f" % [str(c.get("name")), best])
	assert_eq(off.size(), 0, "every camera stands within 6 m of a navmesh corner at its own height: %s" % ", ".join(off))
