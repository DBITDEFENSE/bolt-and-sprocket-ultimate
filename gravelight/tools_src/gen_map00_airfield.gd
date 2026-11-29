class_name MapAirfieldGen
extends RefCounted
## T-295 (the owner: "ON THE OPPOSITE SIDE OF THE MAP FROM THE V2 ROCKET CREATE AN AIR FIELD WITH TWO HANGARS WHERE
## THE PLAYER CAN GO THERE AND GET PARTS NEEDED FOR HO229 AND EVENTUALLY THEY CAN USE ALL THE PARTS TO REPAIR THE JET
## AND FLY IT"): Map 0 grows west, the mirror of the V2 site (MapRocketGen, east). Through a bought gate in the
## grounds' west fence a firebreak (zone SCHNEISE) runs 24 m through the trees onto a forest airfield (zone FLUGFELD,
## 122 x 72 m): a concrete runway 110 m long along its south side, a taxiway, two timber hangars on the north side
## (each its own indoor zone under a roof: HALLE_EINS open-fronted with the stripped Ho 229 in it, HALLE_ZWEI shut, its
## small door powered by the field generator), a control hut, a windsock, a fuel bowser, a dispersal pen under a net,
## crates and drums, a bomb crater; the forest round it all. The Ho 229's five parts lie round the field, in hangar two
## and one on the grounds (PART_SPOTS; Ho229Part, Ho229Airframe in gravelight/world/airfield/).
##
## gen_map00.gd calls this module beside MapRocketGen from the same hooks (geometry, dressing, bake, gameplay) and the
## same filters (the west fence's cut, the tree line's gap, the edge carve), so its own diff stays small. Own geometry
## from Props and the map's materials; no insignia, no unit markings. Frame as gen_map00: +X east, +Z south, y up.

const EDGE_LAYER: int = 1 << 10
const NAV_SOLID_H: float = 1.6

## The bought gate in the grounds' west fence (x -20): its centre on the snow and its width along z.
const GATE: Vector3 = Vector3(-20.0, 0.0, 30.0)
const GATE_W: float = 4.0
const GATE_COST: int = 1500
## The firebreak (zone SCHNEISE) and the airfield (zone FLUGFELD) as walkable rects inside their edge walls.
const TRACK: Rect2 = Rect2(-44.0, 26.5, 24.0, 7.0)
const FIELD: Rect2 = Rect2(-166.0, 5.0, 122.0, 72.0)
## The flat ground under the new play space west of the slab (LandscapeTerrain.DEFAULT_ANNEX; the 5 m lattice).
const ANNEX: Rect2 = Rect2(-175.0, -5.0, 130.0, 90.0)
const POCKET_W: float = 3.0
const POCKET_D: float = 7.0
## The navmesh. The map's bake lays its 0.25 m voxel grid from its source geometry's corner (-60.4, -3.7, -70.4); any
## collider of the airfield in that bake moves the corner west and, since -60.4 is not exact in floats, every cell edge
## of the map rounds a little differently (the first tries lost the floors in front of three perk spots and put two of
## the V2 site's pieces on the navmesh; a filter_baking_aabb changes the bake even when it equals the old bounds). So
## the field, its walls, pockets and buildings are under a region of their own, NavigationAirfield (bake_region), which
## the map's bake never parses; the map's own region gains only the firebreak (on the old slab) and the gate. Links
## across the firebreak's mouth (MOUTH_LINK_Z) join the two regions.
const MOUTH_LINK_Z: Array = [28.0, 30.0, 32.0]
## The dead come out of the woods (kind "edge"): [zone, spawn point 4.5 m beyond the wall, the side the pocket opens to
## (0 north / -z, 1 south / +z, 2 west / -x, 3 east / +x)].
const EDGE_SPAWNS: Array = [
	["SCHNEISE", Vector3(-32.0, 0, 22.0), 0],
	["FLUGFELD", Vector3(-140.0, 0, 0.5), 0],
	["FLUGFELD", Vector3(-91.0, 0, 0.5), 0],
	["FLUGFELD", Vector3(-55.0, 0, 0.5), 0],
	["FLUGFELD", Vector3(-170.5, 0, 27.0), 2],
	["FLUGFELD", Vector3(-170.5, 0, 55.0), 2],
	["FLUGFELD", Vector3(-150.0, 0, 81.5), 1],
	["FLUGFELD", Vector3(-105.0, 0, 81.5), 1],
	["FLUGFELD", Vector3(-62.0, 0, 81.5), 1],
]
## Snow risers on the field (kind "ground", round 4+), away from the runway's start and the hangars' mouths.
const GROUND_SPAWNS: Array = [Vector3(-150.0, 0, 39.0), Vector3(-118.0, 0, 49.0), Vector3(-80.0, 0, 51.0)]

## The two hangars: outer footprints (x, z), the walls' height and thickness, the roof's ridge over the eaves.
const HANGAR_1: Rect2 = Rect2(-84.0, 11.0, 24.0, 18.0)
const HANGAR_2: Rect2 = Rect2(-122.0, 11.0, 24.0, 18.0)
const HANGAR_H: float = 7.0
const HANGAR_T: float = 0.35
const ROOF_RISE: float = 2.2
## Hangar one's open front (south wall): the opening's x span and height (the sliding doors stand pushed aside).
const H1_DOOR: Vector2 = Vector2(-82.0, -62.0)
const H1_DOOR_H: float = 5.6
## Hangar two's small door in its shut sliding doors (south wall), x span; its window in the north wall (centre x).
const H2_DOOR: Vector2 = Vector2(-106.8, -105.2)
const H2_DOOR_H: float = 2.2
const H2_DOOR_COST: int = 1000
const H2_WINDOW_X: float = -110.0
const WIN_SILL: float = 0.9
const WIN_TOP: float = 2.2
## The runway (concrete, snow swept to its edges) and the taxiway from hangar one's mouth to the runway.
const RUNWAY: Rect2 = Rect2(-160.0, 61.0, 110.0, 10.0)
const TAXIWAY: Rect2 = Rect2(-76.0, 29.0, 8.0, 32.0)
## The Ho 229 in hangar one: its spot (the floor under the wing's centre) and yaw (180: the nose toward the door).
const JET_POS: Vector3 = Vector3(-72.0, 0.0, 19.0)
const JET_YAW: float = 180.0
## The jet's footprint boxes (local: [centre, size]) and the field generator's flag: copies of Ho229Airframe.BODY_BOXES
## and AirfieldGenerator.FLAG (those classes name autoloads, which a --script run cannot compile yet; test_t295_airfield
## checks the copies match).
const JET_BOXES: Array = [
	[Vector3(0, 1.25, -0.2), Vector3(3.6, 2.5, 6.6)],
	[Vector3(-4.6, 1.45, 0.9), Vector3(5.6, 0.6, 4.0)],
	[Vector3(4.6, 1.45, 0.9), Vector3(5.6, 0.6, 4.0)],
]
const POWER_FLAG: StringName = &"airfield_power"
## The take-off: the runway's west end, heading east (yaw -90: the nose toward +X); the taxi route there.
const TAKEOFF_POS: Vector3 = Vector3(-154.0, 0.0, 66.0)
const TAKEOFF_YAW: float = -90.0
const TAXI_POINTS: Array = [Vector3(-72.0, 0, 19.0), Vector3(-72.0, 0, 35.0), Vector3(-72.0, 0, 66.0), Vector3(-154.0, 0, 66.0)]
## The control hut (solid; its door drawn shut), the windsock's mast, the fuel bowser, the field generator, the
## dispersal pen's net, the crater.
const HUT: Rect2 = Rect2(-58.0, 37.0, 5.0, 4.0)
const HUT_H: float = 2.6
const SOCK: Vector3 = Vector3(-52.0, 0.0, 51.0)
const BOWSER: Vector3 = Vector3(-90.0, 0.0, 39.0)
const GENERATOR: Vector3 = Vector3(-97.0, 0.0, 32.0)
const PEN: Vector3 = Vector3(-140.0, 0.0, 27.0)
const CRATER: Vector3 = Vector3(-128.0, 0.0, 55.0)
## Crate stacks (solid): [centre on the snow, size, yaw].
const CRATE_STACKS: Array = [
	[Vector3(-63.0, 0, 13.6), Vector3(2.2, 1.0, 1.1), 0.0],
	[Vector3(-101.0, 0, 14.0), Vector3(1.1, 2.0, 2.2), 0.0],
	[Vector3(-60.5, 0, 45.0), Vector3(2.2, 1.0, 1.1), 0.0],
	[Vector3(-146.0, 0, 23.5), Vector3(3.3, 1.0, 1.1), 0.0],
	[Vector3(-118.0, 0, 35.5), Vector3(2.2, 1.0, 1.1), 20.0],
]
## The Ho 229's parts: [part id, position (the base's floor centre), yaw, base, the tag on it]. One on the grounds (by
## the hay wagon, open from the start), four on the airfield: the far end of the runway, the bowser, the control hut,
## hangar two (behind the generator task and its door).
const PART_SPOTS: Array = [
	[&"ho_engine_l", Vector3(-112.0, 0, 19.0), 0.0, &"stand", "TRIEBWERK L"],
	[&"ho_engine_r", Vector3(-158.0, 0, 55.0), 90.0, &"stand", "TRIEBWERK R"],
	[&"ho_canopy", Vector3(-55.5, 0, 43.2), 0.0, &"crate", "HAUBE - GLAS!"],
	[&"ho_nose_gear", Vector3(-15.2, 0, 25.3), 0.0, &"pallet", "BUGRAD"],
	[&"ho_main_gear", Vector3(-87.0, 0, 42.5), 0.0, &"pallet", "FAHRWERK"],
]

const LAMPS: Array = [
	["OutAfGateLamp", Vector3(-19.45, 2.0, 27.88), Color(1.0, 0.66, 0.36), 2.6, 9.0, 0.15],
	["OutAfTrackLamp", Vector3(-32.0, 2.55, 33.0), Color(1.0, 0.66, 0.36), 3.2, 12.0, 0.18],
	["OutAfHutLamp", Vector3(-55.5, 2.3, 41.3), Color(1.0, 0.66, 0.36), 3.0, 11.0, 0.15],
	["OutAfBowserLamp", Vector3(-90.0, 3.2, 36.2), Color(0.95, 0.78, 0.55), 2.4, 10.0, 0.0],
	["OutAfRunwayLampE", Vector3(-52.0, 1.2, 60.4), Color(1.0, 0.55, 0.3), 1.6, 8.0, 0.0],
	["OutAfRunwayLampW", Vector3(-158.0, 1.2, 60.4), Color(1.0, 0.55, 0.3), 1.6, 8.0, 0.0],
	["OutAfMoonFill", Vector3(-105.0, 9.0, 45.0), Color(0.5, 0.6, 0.85), 0.35, 40.0, 0.0],
	["AfHall1LampA", Vector3(-77.0, 5.8, 20.0), Color(1.0, 0.84, 0.62), 2.2, 11.0, 0.0],
	["AfHall1LampB", Vector3(-67.0, 5.8, 20.0), Color(1.0, 0.84, 0.62), 2.2, 11.0, 0.0],
]
## Hangar two's lamps come on with the field generator (AirfieldGenerator.lamp_paths).
const H2_LAMPS: Array = [
	["AfHall2LampA", Vector3(-115.0, 5.8, 20.0), Color(1.0, 0.84, 0.62), 2.2, 11.0, 0.0],
	["AfHall2LampB", Vector3(-105.0, 5.8, 20.0), Color(1.0, 0.84, 0.62), 2.2, 11.0, 0.0],
]


# ================================================================== filters gen_map00 applies

## The gate's cut in the grounds' west edge wall and fence (gen_map00._cut_pockets).
static func fence_cuts() -> Array[Rect2]:
	return [Rect2(GATE.x - 1.0, GATE.z - GATE_W * 0.5, 2.0, GATE_W)]


static func tree_gaps() -> Array[Rect2]:
	return [Rect2(TRACK.position.x - 1.0, TRACK.position.y - 0.6, TRACK.size.x + 2.0, TRACK.size.y + 1.2)]


static func in_tree_gap(p: Vector2) -> bool:
	for r: Rect2 in tree_gaps():
		if r.has_point(p):
			return true
	return false


static func pockets() -> Array[Rect2]:
	var out: Array[Rect2] = []
	for row: Array in EDGE_SPAWNS:
		out.append(_pocket(row[1], int(row[2])))
	return out


static func _pocket(p: Vector3, side: int) -> Rect2:
	match side:
		0: return Rect2(p.x - POCKET_W * 0.5, p.z + 4.5 - POCKET_D, POCKET_W, POCKET_D)
		1: return Rect2(p.x - POCKET_W * 0.5, p.z - 4.5, POCKET_W, POCKET_D)
		2: return Rect2(p.x + 4.5 - POCKET_D, p.z - POCKET_W * 0.5, POCKET_D, POCKET_W)
		_: return Rect2(p.x - 4.5, p.z - POCKET_W * 0.5, POCKET_D, POCKET_W)


## What the map's own bake keeps walkable west of the old edge: the firebreak and its pocket (on the old slab; the
## field is NavigationAirfield's).
static func keep_rects() -> Array[Rect2]:
	var out: Array[Rect2] = [TRACK]
	for pk: Rect2 in pockets():
		if pk.position.x > -45.0:
			out.append(pk)
	return out


## The grounds' bake-only edge carve with the airfield cut out of it (after MapRocketGen.trim_carve).
static func trim_carve(rects: Array[Rect2]) -> Array[Rect2]:
	var cur: Array[Rect2] = rects
	for k: Rect2 in keep_rects():
		var nxt: Array[Rect2] = []
		for r: Rect2 in cur:
			nxt.append_array(MapRocketGen.subtract(r, k))
		cur = nxt
	return cur


## The new edge walls as [from (x, z), to (x, z), outward (x, z)] before the pocket cuts. The field's east wall is
## broken by the firebreak's mouth.
static func edge_walls() -> Array:
	var t: Rect2 = TRACK
	var f: Rect2 = FIELD
	return [
		[Vector2(t.position.x, t.position.y), Vector2(t.end.x, t.position.y), Vector2(0, -1)],
		[Vector2(t.position.x, t.end.y), Vector2(t.end.x, t.end.y), Vector2(0, 1)],
		[Vector2(f.end.x, f.position.y), Vector2(f.end.x, t.position.y), Vector2(1, 0)],
		[Vector2(f.end.x, t.end.y), Vector2(f.end.x, f.end.y), Vector2(1, 0)],
		[Vector2(f.position.x, f.position.y), Vector2(f.end.x, f.position.y), Vector2(0, -1)],
		[Vector2(f.position.x, f.position.y), Vector2(f.position.x, f.end.y), Vector2(-1, 0)],
		[Vector2(f.position.x, f.end.y), Vector2(f.end.x, f.end.y), Vector2(0, 1)],
	]


static func cut_walls() -> Dictionary:
	var walls: Array = []
	var gaps: Array = []
	var pk: Array[Rect2] = pockets()
	for w: Array in edge_walls():
		var a: Vector2 = w[0]
		var b: Vector2 = w[1]
		var along_x: bool = is_equal_approx(a.y, b.y)
		var cuts: Array = []
		for r: Rect2 in pk:
			if along_x and (absf(r.position.y - a.y) < 0.01 or absf(r.end.y - a.y) < 0.01):
				if r.end.x > minf(a.x, b.x) and r.position.x < maxf(a.x, b.x):
					cuts.append([r.position.x, r.end.x])
			elif not along_x and (absf(r.position.x - a.x) < 0.01 or absf(r.end.x - a.x) < 0.01):
				if r.end.y > minf(a.y, b.y) and r.position.y < maxf(a.y, b.y):
					cuts.append([r.position.y, r.end.y])
		cuts.sort_custom(func(p: Array, q: Array) -> bool: return float(p[0]) < float(q[0]))
		var lo: float = minf(a.x, b.x) if along_x else minf(a.y, b.y)
		var hi: float = maxf(a.x, b.x) if along_x else maxf(a.y, b.y)
		var cur: float = lo
		for c: Array in cuts:
			var c0: float = float(c[0])
			var c1: float = float(c[1])
			if c0 > cur + 0.05:
				walls.append([_on(a, along_x, cur), _on(a, along_x, c0), w[2]])
			gaps.append([_on(a, along_x, c0), _on(a, along_x, c1), w[2]])
			cur = maxf(cur, c1)
		if hi > cur + 0.05:
			walls.append([_on(a, along_x, cur), _on(a, along_x, hi), w[2]])
	return {"walls": walls, "gaps": gaps}


static func _on(a: Vector2, along_x: bool, v: float) -> Vector2:
	return Vector2(v, a.y) if along_x else Vector2(a.x, v)


## True when (x, z) is inside the new play space (the firebreak, the field; not the pockets).
static func in_site(p: Vector3, margin: float = 0.0) -> bool:
	return TRACK.grow(-margin).has_point(Vector2(p.x, p.z)) or FIELD.grow(-margin).has_point(Vector2(p.x, p.z))


## The airfield's open ground as rects (the field minus the two hangars), for its zone volumes and the minimap.
static func field_rects() -> Array[Rect2]:
	var cur: Array[Rect2] = [FIELD]
	for h: Rect2 in [HANGAR_1, HANGAR_2]:
		var nxt: Array[Rect2] = []
		for r: Rect2 in cur:
			nxt.append_array(MapRocketGen.subtract(r, h))
		cur = nxt
	return cur


## A hangar's floor inside its walls.
static func hangar_inner(h: Rect2) -> Rect2:
	return h.grow(-HANGAR_T)


# ================================================================== geometry (colliders: the navmesh's source)

static func build_geometry(g: Object) -> void:
	var geo: Node3D = g.get("geo")
	var root: Node3D = g.get("map_root")
	# the field's own navigation region (see MOUTH_LINK_Z): its colliders are parsed by bake_region only
	var region: NavigationRegion3D = NavigationRegion3D.new()
	region.name = "NavigationAirfield"
	root.add_child(region)
	var ag: Node3D = Node3D.new()
	ag.name = "Geometry"
	region.add_child(ag)
	# floors: the firebreak is on the old slab; the field and its pockets on the annex
	g.call("box", ag, "GroundAfField", Vector3(FIELD.position.x - 0.5, -0.5, FIELD.position.y - 0.5), Vector3(FIELD.end.x + 0.5, 0.0, FIELD.end.y + 0.5), "snow", true, false)
	for r: Rect2 in pockets():
		var rr: Rect2 = r.grow(0.3)
		if rr.position.x >= -45.0:
			continue   # on the old slab (the firebreak's pocket)
		g.call("box", ag, "GroundAfPocket", Vector3(rr.position.x, -0.5, rr.position.y), Vector3(rr.end.x, 0.0, rr.end.y), "snow", true, false)
	var gates: Node3D = root.get_node_or_null("EdgeGates") as Node3D
	if gates == null:
		gates = Node3D.new()
		gates.name = "EdgeGates"
		root.add_child(gates)
	var cw: Dictionary = cut_walls()
	for w: Array in cw["walls"]:
		var on_track: bool = (w[0] as Vector2).x > FIELD.end.x + 0.01 and (w[1] as Vector2).x > FIELD.end.x + 0.01
		MapRocketGen._edge_box(g, geo if on_track else ag, "AfEdge", w[0], w[1], w[2], 6.0)
	for w2: Array in cw["gaps"]:
		MapRocketGen._edge_box(g, gates, "AfEdgeGate", w2[0], w2[1], w2[2], 6.0)
	_hangar_shell(g, ag, HANGAR_1, true)
	_hangar_shell(g, ag, HANGAR_2, false)
	# the Ho 229's footprint: the navmesh keeps clear of it (bake only; the jet's own collider is Ho229Airframe's)
	var bake_only: Array = g.get("_bake_only")
	var jb: Basis = Basis(Vector3.UP, deg_to_rad(JET_YAW))
	for row: Array in JET_BOXES:
		var c: Vector3 = JET_POS + jb * (row[0] as Vector3)
		var sz: Vector3 = row[1]
		bake_only.append(g.call("box", ag, "AfJetBake", Vector3(c.x - sz.x * 0.5, 0.0, c.z - sz.z * 0.5), Vector3(c.x + sz.x * 0.5, NAV_SOLID_H, c.z + sz.z * 0.5), "metal", true, false))
	# solids: the control hut, the bowser, the generator, the windsock's mast, the crates, the net's poles
	_solid(ag, "AfHut", Vector3(HUT.get_center().x, 0, HUT.get_center().y), Vector3(HUT.size.x, HUT_H + 0.5, HUT.size.y), 0.0)
	_solid(ag, "AfBowser", BOWSER, Vector3(2.4, 2.3, 6.6), 0.0)
	_solid(ag, "AfGenerator", GENERATOR, Vector3(2.0, 1.2, 1.1), 0.0)
	g.call("box", ag, "AfSockMast", SOCK + Vector3(-0.1, 0, -0.1), SOCK + Vector3(0.1, NAV_SOLID_H, 0.1), "beam", true, false).set_meta("no_mantle", true)
	for cs: Array in CRATE_STACKS:
		_solid(ag, "AfCrates", cs[0], cs[1], float(cs[2]))
	for np: Vector3 in net_poles():
		g.call("box", ag, "AfNetPole", np + Vector3(-0.08, 0, -0.08), np + Vector3(0.08, NAV_SOLID_H, 0.08), "beam", true, false).set_meta("no_mantle", true)
	# the firebreak's lamp post (the map's region)
	var lp: Vector3 = Vector3(-32.0, 0, 33.4)
	g.call("box", geo, "AfPost", lp + Vector3(-0.1, 0, -0.1), lp + Vector3(0.1, NAV_SOLID_H, 0.1), "beam", true, false).set_meta("no_mantle", true)


## A hidden solid on the snow under `parent` (as gen_map00._solid: sliced to NAV_SOLID_H, no_mantle, no bullet holes).
static func _solid(parent: Node3D, name_: String, c: Vector3, sz: Vector3, yaw: float) -> void:
	var y0: float = 0.0
	while y0 < sz.y - 0.01:
		var h: float = minf(NAV_SOLID_H, sz.y - y0)
		var body: StaticBody3D = StaticBody3D.new()
		body.name = name_
		body.collision_layer = 1
		body.collision_mask = 0
		body.transform = Transform3D(Basis(Vector3.UP, deg_to_rad(yaw)), c + Vector3(0, y0 + h * 0.5, 0))
		body.set_meta("no_mantle", true)
		body.set_meta("decal_persist", false)
		var cs: CollisionShape3D = CollisionShape3D.new()
		var shape: BoxShape3D = BoxShape3D.new()
		shape.size = Vector3(sz.x, h, sz.z)
		cs.shape = shape
		body.add_child(cs)
		parent.add_child(body)
		y0 += h


## Called from gen_map00.bake_navmesh right after the map's own bake (the bake-only pieces still stand): bakes the
## field's region from its own colliders.
static func bake_region(region: NavigationRegion3D, main_nm: NavigationMesh) -> void:
	var nm: NavigationMesh = main_nm.duplicate() as NavigationMesh
	nm.clear_polygons()
	var src: NavigationMeshSourceGeometryData3D = NavigationMeshSourceGeometryData3D.new()
	NavigationServer3D.parse_source_geometry_data(nm, src, region)
	NavigationServer3D.bake_from_source_geometry_data(nm, src)
	region.navigation_mesh = nm
	print("navmesh (airfield) polygons: %d" % nm.get_polygon_count())


## A hangar: four walls (hangar one's south wall open over H1_DOOR, hangar two's with its small door and a window in
## its north wall), the roof (a collider, so a body under it knows it is indoors; a bake-only carve keeps its top off
## the navmesh). Collision only; the drawing is _dress_hangar's.
static func _hangar_shell(g: Object, geo: Node3D, h: Rect2, open_front: bool) -> void:
	var t: float = HANGAR_T
	var top: float = HANGAR_H
	var x0: float = h.position.x
	var x1: float = h.end.x
	var z0: float = h.position.y
	var z1: float = h.end.y
	var nm: String = "AfHangar1" if open_front else "AfHangar2"
	# west and east walls
	g.call("box", geo, nm + "W", Vector3(x0, 0, z0), Vector3(x0 + t, top, z1), "planks", true, false)
	g.call("box", geo, nm + "E", Vector3(x1 - t, 0, z0), Vector3(x1, top, z1), "planks", true, false)
	# north wall (hangar two: round its window)
	if open_front:
		g.call("box", geo, nm + "N", Vector3(x0 + t, 0, z0), Vector3(x1 - t, top, z0 + t), "planks", true, false)
	else:
		var wx0: float = H2_WINDOW_X - 0.8
		var wx1: float = H2_WINDOW_X + 0.8
		g.call("box", geo, nm + "N", Vector3(x0 + t, 0, z0), Vector3(wx0, top, z0 + t), "planks", true, false)
		g.call("box", geo, nm + "N", Vector3(wx1, 0, z0), Vector3(x1 - t, top, z0 + t), "planks", true, false)
		g.call("box", geo, nm + "NSill", Vector3(wx0, 0, z0), Vector3(wx1, WIN_SILL, z0 + t), "planks", true, false)
		g.call("box", geo, nm + "NLintel", Vector3(wx0, WIN_TOP, z0), Vector3(wx1, top, z0 + t), "planks", true, false)
	# south wall
	if open_front:
		g.call("box", geo, nm + "S", Vector3(x0 + t, 0, z1 - t), Vector3(H1_DOOR.x, top, z1), "planks", true, false)
		g.call("box", geo, nm + "S", Vector3(H1_DOOR.y, 0, z1 - t), Vector3(x1 - t, top, z1), "planks", true, false)
		g.call("box", geo, nm + "SHead", Vector3(H1_DOOR.x, H1_DOOR_H, z1 - t), Vector3(H1_DOOR.y, top, z1), "planks", true, false)
	else:
		g.call("box", geo, nm + "S", Vector3(x0 + t, 0, z1 - t), Vector3(H2_DOOR.x, top, z1), "planks", true, false)
		g.call("box", geo, nm + "S", Vector3(H2_DOOR.y, 0, z1 - t), Vector3(x1 - t, top, z1), "planks", true, false)
		g.call("box", geo, nm + "SHead", Vector3(H2_DOOR.x, H2_DOOR_H, z1 - t), Vector3(H2_DOOR.y, top, z1), "planks", true, false)
	# the roof: a slab over the walls (the drawn roof rises ROOF_RISE above it)
	var roof: Node3D = g.call("box", geo, nm + "Roof", Vector3(x0 - 0.3, top, z0 - 0.3), Vector3(x1 + 0.3, top + 0.25, z1 + 0.3), "roof", true, false)
	roof.set_meta("no_mantle", true)
	var ob: NavigationObstacle3D = NavigationObstacle3D.new()
	ob.name = "AfRoofCarve"
	ob.affect_navigation_mesh = true
	ob.carve_navigation_mesh = true
	ob.avoidance_enabled = false
	ob.height = 4.0
	ob.position = Vector3(x0 - 1.0, top - 0.6, z0 - 1.0)
	ob.vertices = PackedVector3Array([Vector3(0, 0, 0), Vector3(h.size.x + 2.0, 0, 0), Vector3(h.size.x + 2.0, 0, h.size.y + 2.0), Vector3(0, 0, h.size.y + 2.0)])
	geo.add_child(ob)
	var bake_only: Array = g.get("_bake_only")
	bake_only.append(ob)


## The dispersal pen's net poles: four round the pen.
static func net_poles() -> Array[Vector3]:
	var out: Array[Vector3] = []
	for sx: float in [-5.0, 5.0]:
		for sz: float in [-3.5, 3.5]:
			out.append(PEN + Vector3(sx, 0, sz))
	return out


# ================================================================== dressing (no collision)

static func build_dressing(g: Object) -> void:
	var dress: Node3D = g.get("dress")
	var d: Node3D = Props.group(dress, "Airfield", Vector3.ZERO)
	var slab: MeshInstance3D = Props.block(d, Vector3(ANNEX.position.x, -0.5, ANNEX.position.y), Vector3(ANNEX.end.x, 0.0, ANNEX.end.y), "snow")
	slab.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_dress_track(d)
	_dress_runway(d)
	_dress_hangar(d, HANGAR_1, true)
	_dress_hangar(d, HANGAR_2, false)
	_dress_hut(d)
	_dress_yard(d)
	_forest(d)


static func _dress_track(d: Node3D) -> void:
	var g: Node3D = Props.group(d, "Firebreak", Vector3.ZERO)
	Props._noshadow(Props.block(g, Vector3(-46.0, 0.0, 28.3), Vector3(-17.5, 0.014, 31.7), "snow_trodden"))
	for rz: float in [28.9, 31.1]:
		Props._noshadow(Props.block(g, Vector3(-46.0, 0.0, rz - 0.15), Vector3(-17.5, 0.02, rz + 0.15), "dirt"))
	# the gateposts, a lantern on the north one (on the grounds' side), a board: FLIEGERHORST - KEIN ZUTRITT
	for gz: float in [GATE.z - GATE_W * 0.5 - 0.12, GATE.z + GATE_W * 0.5 + 0.12]:
		Props.block(g, Vector3(GATE.x - 0.12, 0, gz - 0.12), Vector3(GATE.x + 0.12, 2.5, gz + 0.12), "beam")
		Props._noshadow(Props.block(g, Vector3(GATE.x - 0.14, 2.5, gz - 0.14), Vector3(GATE.x + 0.14, 2.6, gz + 0.14), "snow"))
	Props.block(g, Vector3(GATE.x, 2.38, GATE.z - GATE_W * 0.5 - 0.17), Vector3(GATE.x + 0.5, 2.44, GATE.z - GATE_W * 0.5 - 0.07), "iron")
	Props.lantern(g, Vector3(GATE.x + 0.45, 2.2, GATE.z - GATE_W * 0.5 - 0.12), 2.44)
	var sg: Node3D = Props.group(g, "FieldSign", Vector3(-21.4, 0, 26.95), 90.0)
	Props.block(sg, Vector3(-0.06, 0, -0.06), Vector3(0.06, 1.9, 0.06), "beam")
	Props.block(sg, Vector3(-0.75, 1.3, -0.04), Vector3(0.75, 1.85, 0.0), "paint_cream")
	var l: Label3D = Label3D.new()
	l.text = "FELDFLUGPLATZ\nKEIN ZUTRITT"
	l.font_size = 38
	l.pixel_size = 0.0034
	l.modulate = Color(0.12, 0.09, 0.08)
	l.position = Vector3(0, 1.575, -0.05)
	l.rotation.y = PI
	SurfaceText.apply(l)
	sg.add_child(l)
	# the firebreak's lamp on the south side, a post with an arm
	Props.cyl(g, Vector3(-32.0, 1.6, 33.4), 0.09, 3.2, "beam")
	Props.block(g, Vector3(-32.05, 3.0, 32.85), Vector3(-31.95, 3.08, 33.4), "beam")
	Props.lantern(g, Vector3(-32.0, 2.55, 33.0), 3.0)
	# a felled spruce outside the north wall, drifts along both sides
	var fs: Node3D = Props.group(g, "FelledLog", Vector3(-38.0, 0, 25.4), -6.0)
	Props.cyl(fs, Vector3(0, 0.3, 0), 0.3, 7.0, "beam", Vector3(0, 0, 90))
	Props._noshadow(Props.ball(fs, Vector3(0, 0.58, 0), Vector3(6.8, 0.18, 0.5), "snow"))
	Props.snow_drift(g, Vector3(-27.0, 0, 26.0), Vector3(12.0, 0.5, 1.2))
	Props.snow_drift(g, Vector3(-37.0, 0, 34.0), Vector3(12.0, 0.5, 1.2))


static func _dress_runway(d: Node3D) -> void:
	var g: Node3D = Props.group(d, "Runway", Vector3.ZERO)
	var r: Rect2 = RUNWAY
	Props._noshadow(Props.block(g, Vector3(r.position.x, 0.0, r.position.y), Vector3(r.end.x, 0.03, r.end.y), "concrete_floor"))
	# the slab joints every 6 m and the swept snow along both edges
	var x: float = r.position.x + 6.0
	while x < r.end.x:
		Props._noshadow(Props.block(g, Vector3(x - 0.04, 0.03, r.position.y), Vector3(x + 0.04, 0.034, r.end.y), "grime"))
		x += 6.0
	for ez: float in [r.position.y - 0.6, r.end.y + 0.6]:
		Props.snow_drift(g, Vector3(r.get_center().x, 0, ez), Vector3(r.size.x, 0.45, 1.3))
	# the threshold bars at each end (the field's own: plain cream paint, no numbers)
	for ex: float in [r.position.x + 2.0, r.end.x - 2.0]:
		for k: int in 6:
			var zz: float = r.position.y + 1.0 + k * 1.5
			Props._noshadow(Props.block(g, Vector3(ex - 1.5, 0.03, zz), Vector3(ex + 1.5, 0.036, zz + 0.6), "paint_cream"))
	# the taxiway: packed snow from hangar one's mouth down to the runway, and the apron in front of both hangars
	var t: Rect2 = TAXIWAY
	Props._noshadow(Props.block(g, Vector3(t.position.x, 0.0, t.position.y), Vector3(t.end.x, 0.016, t.end.y), "snow_trodden"))
	Props._noshadow(Props.block(g, Vector3(HANGAR_2.position.x, 0.0, HANGAR_1.end.y), Vector3(HANGAR_1.end.x, 0.012, HANGAR_1.end.y + 6.0), "snow_trodden"))
	# runway edge lamps (unlit glass domes on stakes) every 18 m along both sides
	x = r.position.x + 4.0
	while x < r.end.x:
		for ez2: float in [r.position.y - 0.9, r.end.y + 0.9]:
			Props.cyl(g, Vector3(x, 0.25, ez2), 0.04, 0.5, "iron")
			Props.cyl(g, Vector3(x, 0.55, ez2), 0.09, 0.12, "lamp_amber" if absf(x - r.position.x) < 6.0 or absf(x - r.end.x) < 6.0 else "frosted")
		x += 18.0


## A timber hangar: plank walls on posts, a pitched roof on trusses, the sliding doors (hangar one's pushed open to
## both sides, hangar two's shut with a small door in them), a window in hangar two's north wall, work benches and
## shelves inside.
static func _dress_hangar(d: Node3D, h: Rect2, open_front: bool) -> void:
	var g: Node3D = Props.group(d, "Hangar1" if open_front else "Hangar2", Vector3.ZERO)
	var t: float = HANGAR_T
	var top: float = HANGAR_H
	var x0: float = h.position.x
	var x1: float = h.end.x
	var z0: float = h.position.y
	var z1: float = h.end.y
	# the walls (planks), skirted with a beam and posts every 4 m
	Props.block(g, Vector3(x0, 0, z0), Vector3(x0 + t, top, z1), "planks")
	Props.block(g, Vector3(x1 - t, 0, z0), Vector3(x1, top, z1), "planks")
	if open_front:
		Props.block(g, Vector3(x0 + t, 0, z0), Vector3(x1 - t, top, z0 + t), "planks")
	else:
		var wx0: float = H2_WINDOW_X - 0.8
		var wx1: float = H2_WINDOW_X + 0.8
		Props.block(g, Vector3(x0 + t, 0, z0), Vector3(wx0, top, z0 + t), "planks")
		Props.block(g, Vector3(wx1, 0, z0), Vector3(x1 - t, top, z0 + t), "planks")
		Props.block(g, Vector3(wx0, 0, z0), Vector3(wx1, WIN_SILL, z0 + t), "planks")
		Props.block(g, Vector3(wx0, WIN_TOP, z0), Vector3(wx1, top, z0 + t), "planks")
		Props.block(g, Vector3(wx0 - 0.08, WIN_SILL - 0.08, z0 - 0.06), Vector3(wx1 + 0.08, WIN_SILL, z0 + t + 0.06), "beam")
	if open_front:
		Props.block(g, Vector3(x0 + t, 0, z1 - t), Vector3(H1_DOOR.x, top, z1), "planks")
		Props.block(g, Vector3(H1_DOOR.y, 0, z1 - t), Vector3(x1 - t, top, z1), "planks")
		Props.block(g, Vector3(H1_DOOR.x, H1_DOOR_H, z1 - t), Vector3(H1_DOOR.y, top, z1), "planks")
		# the sliding door leaves pushed open, outside the walls' line on their rail
		for lx: float in [x0 - 0.05, x1 - 10.0]:
			Props.block(g, Vector3(lx, 0.05, z1 + 0.05), Vector3(lx + 10.05, H1_DOOR_H - 0.1, z1 + 0.25), "board_wood")
		Props.block(g, Vector3(x0 - 0.2, H1_DOOR_H, z1), Vector3(x1 + 0.2, H1_DOOR_H + 0.18, z1 + 0.3), "olive_steel")
	else:
		# the shut sliding doors across the whole south face, the small door's frame cut into them
		Props.block(g, Vector3(x0 + t, 0.05, z1 + 0.02), Vector3(H2_DOOR.x, 5.5, z1 + 0.18), "board_wood")
		Props.block(g, Vector3(H2_DOOR.y, 0.05, z1 + 0.02), Vector3(x1 - t, 5.5, z1 + 0.18), "board_wood")
		Props.block(g, Vector3(H2_DOOR.x, H2_DOOR_H, z1 + 0.02), Vector3(H2_DOOR.y, 5.5, z1 + 0.18), "board_wood")
		Props.block(g, Vector3(x0 - 0.2, 5.5, z1), Vector3(x1 + 0.2, 5.68, z1 + 0.3), "olive_steel")
		# the small door's frame: two jambs and a lintel round the opening (the door itself is Door_Hangar2)
		Props.block(g, Vector3(H2_DOOR.x - 0.1, 0, z1 + 0.02), Vector3(H2_DOOR.x, H2_DOOR_H + 0.1, z1 + 0.24), "beam")
		Props.block(g, Vector3(H2_DOOR.y, 0, z1 + 0.02), Vector3(H2_DOOR.y + 0.1, H2_DOOR_H + 0.1, z1 + 0.24), "beam")
		Props.block(g, Vector3(H2_DOOR.x - 0.1, H2_DOOR_H, z1 + 0.02), Vector3(H2_DOOR.y + 0.1, H2_DOOR_H + 0.1, z1 + 0.24), "beam")
	for pxi: int in range(int(x0), int(x1) + 1, 4):
		var px: float = float(pxi)
		for pz: float in [z0 - 0.08, z1 + 0.08]:
			if open_front and pz > z0 and px > H1_DOOR.x - 0.1 and px < H1_DOOR.y + 0.1:
				continue
			if not open_front and pz > z0 and px > H2_DOOR.x - 0.4 and px < H2_DOOR.y + 0.4:
				continue   # (no post in front of hangar two's small door)
			Props.block(g, Vector3(px - 0.12, 0, pz - 0.12), Vector3(px + 0.12, top, pz + 0.12), "beam")
	# the pitched roof (two slopes over the eaves), its ridge and snow on it; trusses inside every 4 m
	var w: float = h.size.y + 0.8
	var ang: float = rad_to_deg(atan2(ROOF_RISE, w * 0.5))
	var slope_len: float = sqrt(pow(w * 0.5, 2.0) + ROOF_RISE * ROOF_RISE)
	var cx: float = h.get_center().x
	var cz: float = h.get_center().y
	for s: float in [-1.0, 1.0]:
		var c: Vector3 = Vector3(cx, top + ROOF_RISE * 0.5 + 0.12, cz + s * w * 0.25)
		Props.obox(g, c, Vector3(h.size.x + 0.8, 0.14, slope_len), "roof", Vector3(s * ang, 0, 0))
		Props._noshadow(Props.obox(g, c + Vector3(0, 0.1, 0), Vector3(h.size.x + 0.7, 0.1, slope_len - 0.1), "snow", Vector3(s * ang, 0, 0)))
	Props.block(g, Vector3(x0 - 0.4, top + ROOF_RISE, cz - 0.15), Vector3(x1 + 0.4, top + ROOF_RISE + 0.22, cz + 0.15), "beam")
	# gable infill (the triangles over the end walls), as stepped planks
	for gx: float in [x0, x1 - t]:
		for k: int in 6:
			var yy: float = top + ROOF_RISE * k / 6.0
			var half: float = (h.size.y * 0.5) * (1.0 - float(k) / 6.0)
			Props.block(g, Vector3(gx, yy, cz - half), Vector3(gx + t, yy + ROOF_RISE / 6.0 + 0.02, cz + half), "planks")
	var tx: float = x0 + 4.0
	while tx < x1 - 1.0:
		Props.block(g, Vector3(tx - 0.1, top - 0.35, z0 + t), Vector3(tx + 0.1, top - 0.1, z1 - t), "beam")
		for s2: float in [-1.0, 1.0]:
			Props.strut(g, Vector3(tx, top - 0.1, cz + s2 * (h.size.y * 0.5 - 0.5)), Vector3(tx, top + ROOF_RISE - 0.1, cz), 0.16, "beam")
		Props.strut(g, Vector3(tx, top - 0.22, cz), Vector3(tx, top + ROOF_RISE - 0.1, cz), 0.12, "beam")
		tx += 4.0
	# the floor: oil-stained concrete
	var inner: Rect2 = hangar_inner(h)
	Props._noshadow(Props.block(g, Vector3(inner.position.x, 0.0, inner.position.y), Vector3(inner.end.x, 0.02, inner.end.y), "concrete_floor"))
	Props._noshadow(Props.block(g, Vector3(cx - 3.0, 0.02, cz - 2.0), Vector3(cx + 2.0, 0.024, cz + 3.0), "grime"))
	# a long bench and shelves along the north wall, drums in a corner, a hoist chain
	Props.block(g, Vector3(x0 + 2.0, 0.0, z0 + t), Vector3(x0 + 8.0, 0.9, z0 + t + 0.8), "furniture")
	Props.block(g, Vector3(x1 - 7.0, 0.0, z0 + t), Vector3(x1 - 2.0, 2.2, z0 + t + 0.5), "furniture")
	for k2: int in 3:
		Props.barrel(g, Vector3(x1 - 1.2 - k2 * 0.75, 0, z1 - 1.6), float(k2) * 30.0)
	Props.cable(g, Vector3(cx + 3.0, top - 0.2, cz), Vector3(cx + 3.0, 1.8, cz), 0.0, 0.025, 4, "iron")
	Props.snow_drift(g, Vector3(cx, 0, z0 - 0.7), Vector3(h.size.x - 1.0, 0.6, 1.2))


static func _dress_hut(d: Node3D) -> void:
	var r: Rect2 = HUT
	var g: Node3D = Props.group(d, "ControlHut", Vector3(r.get_center().x, 0, r.get_center().y))
	var hx: float = r.size.x * 0.5
	var hz: float = r.size.y * 0.5
	Props.block(g, Vector3(-hx, 0, -hz), Vector3(hx, HUT_H, hz), "planks")
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			Props.block(g, Vector3(sx * hx - 0.08, 0, sz * hz - 0.08), Vector3(sx * hx + 0.08, HUT_H + 0.1, sz * hz + 0.08), "beam")
	Props.obox(g, Vector3(0, HUT_H + 0.25, 0), Vector3(r.size.x + 0.7, 0.12, r.size.y + 0.7), "roof", Vector3(-8.0, 0, 0))
	Props._noshadow(Props.obox(g, Vector3(0, HUT_H + 0.34, 0), Vector3(r.size.x + 0.6, 0.12, r.size.y + 0.6), "snow", Vector3(-8.0, 0, 0)))
	# a glazed box on the roof to watch the runway from, a door and a lit window toward the runway (south)
	Props.block(g, Vector3(-1.0, HUT_H + 0.3, -1.0), Vector3(1.0, HUT_H + 1.5, 1.0), "planks")
	Props.block(g, Vector3(-0.9, HUT_H + 0.75, 1.0), Vector3(0.9, HUT_H + 1.3, 1.02), "window_dark")
	Props.block(g, Vector3(-1.15, HUT_H + 1.5, -1.15), Vector3(1.15, HUT_H + 1.62, 1.15), "roof")
	Props.block(g, Vector3(1.0, 0.0, hz), Vector3(1.9, 2.0, hz + 0.05), "board_wood")
	Props.block(g, Vector3(-1.6, 1.1, hz), Vector3(-0.4, 1.7, hz + 0.03), "bulb_warm")
	Props.block(g, Vector3(0.1, 2.3, hz), Vector3(0.15, 2.35, hz + 0.45), "iron")
	Props.lantern(g, Vector3(0.1, 2.3, hz + 0.3), 2.6)
	Props.bench(g, Vector3(-1.2, 0, hz + 0.45), 0.0, 1.4)
	# a field telephone wire to the hangars on short stakes
	Props.cable(g, Vector3(-hx, 2.2, 0), Vector3(-HUT.get_center().x + HANGAR_1.end.x + 0.4, 5.0, -HUT.get_center().y + HANGAR_1.end.y), 0.6, 0.012, 8, "rubber")


static func _dress_yard(d: Node3D) -> void:
	var g: Node3D = Props.group(d, "FieldYard", Vector3.ZERO)
	# the windsock: a mast, a ring, the sock (cloth cone stood out by the wind)
	Props.cyl(g, SOCK + Vector3(0, 3.5, 0), 0.08, 7.0, "grey_paint")
	var sk: Node3D = Props.group(g, "Sock", SOCK + Vector3(0, 6.8, 0), -60.0)
	Props.cyl(sk, Vector3(0, 0, -0.9), 0.28, 1.8, "cloth_red", Vector3(90, 0, 0))
	Props.cyl(sk, Vector3(0, -0.05, -2.4), 0.2, 1.2, "cloth_cream", Vector3(95, 0, 0))
	# the fuel bowser: an olive tank on a two-axle chassis, a hose reel, a pump
	var bw: Node3D = Props.group(g, "Bowser", BOWSER)
	Props.block(bw, Vector3(-1.1, 0.5, -3.2), Vector3(1.1, 0.75, 3.2), "olive_steel")
	Props.cyl(bw, Vector3(0, 1.55, 0.2), 1.0, 5.4, "olive_drab", Vector3(90, 0, 0))
	for wz: float in [-2.3, 2.3]:
		for wx: float in [-1.05, 1.05]:
			Props.cyl(bw, Vector3(wx, 0.42, wz), 0.42, 0.25, "rubber", Vector3(0, 0, 90))
	Props.cyl(bw, Vector3(0, 2.6, 0.2), 0.3, 0.12, "olive_steel")
	Props.cyl(bw, Vector3(0.0, 1.3, -2.9), 0.35, 0.5, "steel", Vector3(0, 0, 90))
	Props.cable(bw, Vector3(0, 1.2, -3.0), Vector3(0.4, 0.05, -4.6), 0.2, 0.04, 6, "rubber")
	# drums of fuel by the bowser and the hut
	for k: int in 4:
		Props.barrel(g, BOWSER + Vector3(1.8, 0, -1.2 + k * 0.75), float(k) * 40.0)
	Props.barrel(g, Vector3(-60.4, 0, 38.0), 10.0, 0.32, 0.9, true)
	# the dispersal pen: a low earth bank on three sides under a camouflage net on four poles (empty)
	var pg: Node3D = Props.group(g, "Pen", PEN)
	for s: Array in [[Vector3(-6.0, 0, -4.5), Vector3(6.0, 0.9, -3.9)], [Vector3(-6.0, 0, -4.5), Vector3(-5.4, 0.9, 4.5)], [Vector3(5.4, 0, -4.5), Vector3(6.0, 0.9, 4.5)]]:
		Props._noshadow(Props.block(pg, s[0], s[1], "snow"))
	for np: Vector3 in net_poles():
		Props.cyl(g, np + Vector3(0, 1.7, 0), 0.06, 3.4, "beam")
	MapRocketGen.net_canopy(pg, Vector3.ZERO, Vector2(5.6, 4.0), 3.4, 295)
	# crate stacks on their colliders
	for cs: Array in CRATE_STACKS:
		var c: Vector3 = cs[0]
		var sz: Vector3 = cs[1]
		var cg: Node3D = Props.group(g, "CrateStack", c, float(cs[2]))
		var nx: int = maxi(1, int(round(sz.x / 1.1)))
		var ny: int = maxi(1, int(round(sz.y / 1.0)))
		var nz: int = maxi(1, int(round(sz.z / 1.1)))
		for ix: int in nx:
			for iy: int in ny:
				for iz: int in nz:
					Props.crate(cg, Vector3(-sz.x * 0.5 + 0.55 + ix * 1.1, iy * 1.0, -sz.z * 0.5 + 0.55 + iz * 1.1), 0.98, float((ix * 7 + iy * 3 + iz * 5) % 4) * 2.0)
		Props._noshadow(Props.ball(cg, Vector3(0, sz.y + 0.02, 0), Vector3(sz.x * 0.9, 0.1, sz.z * 0.9), "snow"))
	# a bomb crater off the runway: a dark ring of thrown earth in the snow, a sunken middle
	Props._noshadow(Props.cyl(g, CRATER + Vector3(0, 0.01, 0), 3.4, 0.02, "dirt"))
	Props._noshadow(Props.cyl(g, CRATER + Vector3(0, 0.03, 0), 2.2, 0.02, "soot"))
	for k3: int in 10:
		var a: float = TAU * k3 / 10.0
		Props._noshadow(Props.ball(g, CRATER + Vector3(cos(a) * 3.2, 0.12, sin(a) * 3.2), Vector3(1.4, 0.35, 0.9), "dirt"))
	# drifts along the field's walls
	for dr: Array in [[Vector3(-105.0, 0, 5.8), Vector3(40.0, 0.6, 1.6)], [Vector3(-165.2, 0, 41.0), Vector3(1.6, 0.6, 30.0)],
			[Vector3(-110.0, 0, 76.2), Vector3(50.0, 0.6, 1.6)], [Vector3(-44.8, 0, 55.0), Vector3(1.6, 0.6, 20.0)]]:
		Props.snow_drift(g, dr[0], dr[1])


## The forest round the field and along the firebreak (as MapRocketGen._forest: rows beyond the edge walls, a NatureRows
## node built at load).
static func _forest(d: Node3D) -> void:
	var rows: NatureRows = NatureRows.new()
	rows.name = "AirfieldForest"
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 295
	var keep: Array[Rect2] = [TRACK.grow(0.6), FIELD.grow(0.6)]
	for pk: Rect2 in pockets():
		keep.append(pk.grow(1.0))
	# the grounds' own edge (x -20) and its tree line stay as they are: start 8 m past it
	var lo: Vector2 = Vector2(ANNEX.position.x - 6.0, ANNEX.position.y - 2.0)
	var hi: Vector2 = Vector2(-28.0, ANNEX.end.y + 2.0)
	var y: float = lo.y
	while y < hi.y:
		var x: float = lo.x
		while x < hi.x:
			var p: Vector2 = Vector2(x + rng.randf_range(-1.3, 1.3), y + rng.randf_range(-1.3, 1.3))
			x += rng.randf_range(3.0, 4.2)
			var skip: bool = false
			for k: Rect2 in keep:
				if k.has_point(p):
					skip = true
					break
			if skip or p.y < -2.0:   # (the west road runs north of the annex: keep its verge open)
				continue
			if rng.randf() < 0.07:
				continue
			var dist_in: float = MapRocketGen._dist_to_rects(p, [TRACK, FIELD])
			if dist_in > 14.0:
				continue
			var hgt: float = rng.randf_range(10.0, 16.0) * (0.85 + 0.25 * clampf(dist_in / 14.0, 0.0, 1.0))
			var sc: Vector3 = Vector3(hgt * rng.randf_range(0.36, 0.46), hgt, hgt * rng.randf_range(0.36, 0.46))
			var xf: Transform3D = Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(sc), Vector3(p.x, -0.3, p.y))
			var ux: Transform3D = Landscape.uniform_tree_xform(xf)
			if Landscape.is_birch(xf.origin):
				rows.birches.append(ux)
			else:
				rows.spruces.append(ux)
			if rng.randf() < 0.35:
				var s: float = rng.randf_range(0.8, 1.5)
				var bp: Vector3 = Vector3(p.x + rng.randf_range(-1.5, 1.5), 0.0, p.y + rng.randf_range(-1.5, 1.5))
				if not in_site(bp, -1.0):
					if rng.randf() < 0.7:
						rows.bushes.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s, s, s)), bp - Vector3(0, 0.05, 0)))
					else:
						rows.rocks.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s, s * 0.7, s)), bp - Vector3(0, 0.2, 0)))
		y += rng.randf_range(3.0, 4.2)
	d.add_child(rows)
	print("airfield: %d spruces, %d birches, %d bushes, %d rocks" % [rows.spruces.size(), rows.birches.size(), rows.bushes.size(), rows.rocks.size()])


## Called by gen_map00 after its audits: the airfield's dressing as one mesh per material (as MapRocketDetail.bake_site).
static func bake_dressing(g: Object) -> void:
	var dress: Node3D = g.get("dress")
	var root: Node3D = dress.get_node_or_null("Airfield") as Node3D
	if root == null:
		return
	var centre: Vector3 = Vector3(FIELD.get_center().x, 0.0, FIELD.get_center().y)
	var to_centre: Transform3D = Transform3D(Basis.IDENTITY, -centre)
	var groups: Dictionary = {}
	var victims: Array[MeshInstance3D] = []
	for n: Node in root.find_children("*", "MeshInstance3D", true, false):
		var mi: MeshInstance3D = n as MeshInstance3D
		if not (mi.mesh is PrimitiveMesh) or mi.material_override == null or mi.has_meta("keep"):
			continue
		var xf: Transform3D = mi.transform
		var p: Node = mi.get_parent()
		while p != null and p != root:
			if p is Node3D:
				xf = (p as Node3D).transform * xf
			p = p.get_parent()
		var key: String = "%d|%d" % [mi.material_override.get_instance_id(), int(mi.cast_shadow)]
		if not groups.has(key):
			var st: SurfaceTool = SurfaceTool.new()
			st.begin(Mesh.PRIMITIVE_TRIANGLES)
			groups[key] = {"mat": mi.material_override, "shadow": mi.cast_shadow, "st": st}
		(groups[key]["st"] as SurfaceTool).append_from(mi.mesh, 0, to_centre * xf)
		victims.append(mi)
	for mi2: MeshInstance3D in victims:
		mi2.get_parent().remove_child(mi2)
		mi2.free()
	var i: int = 0
	for k: String in groups.keys():
		var out: MeshInstance3D = MeshInstance3D.new()
		out.name = "AirfieldBake_%d" % i
		out.mesh = (groups[k]["st"] as SurfaceTool).commit()
		out.material_override = groups[k]["mat"]
		out.cast_shadow = groups[k]["shadow"]
		out.set_meta("batch", true)
		out.position = centre
		root.add_child(out)
		i += 1
	print("airfield: %d meshes merged by material" % victims.size())


# ================================================================== gameplay

static func build_gameplay(g: Object) -> void:
	var gameplay: Node3D = g.get("gameplay")
	# the gate: a two-leaf field gate in the west fence, chained; it swings west onto the firebreak
	var dg: Node3D = g.call("_scripted", Node3D.new(), "res://gravelight/world/gate_door.gd", "Door_Airfield", {
		"door_id": &"door_airfield", "opens_zone": &"SCHNEISE", "also_opens": PackedStringArray(["FLUGFELD", "HALLE_EINS"]), "cost": GATE_COST,
		"size": Vector3(GATE_W, 2.3, 0.25), "label": "The Airfield", "leaves": 2, "swing_deg": 100.0, "swing_out": 1.0})
	dg.position = GATE
	dg.rotation.y = deg_to_rad(-90.0)
	gameplay.add_child(dg)
	# hangar two's small door: powered by the field generator, then bought
	var hd: Node3D = g.call("_scripted", Node3D.new(), "res://gravelight/world/door.gd", "Door_Hangar2", {
		"door_id": &"door_hangar2", "opens_zone": &"HALLE_ZWEI", "cost": H2_DOOR_COST, "size": Vector3(H2_DOOR.y - H2_DOOR.x, H2_DOOR_H, 0.2),
		"label": "Hangar Two", "requires_flag": POWER_FLAG, "requires_text": "Locked: no power. Crank the field generator"})
	hd.position = Vector3((H2_DOOR.x + H2_DOOR.y) * 0.5, 0, HANGAR_2.end.y - HANGAR_T * 0.5)
	gameplay.add_child(hd)
	# zones: hangars first (indoor, no roam), then the open ground (roam)
	var zones: Array = []
	for hz: Array in [[&"HALLE_EINS", HANGAR_1], [&"HALLE_ZWEI", HANGAR_2]]:
		var inner: Rect2 = hangar_inner(hz[1])
		zones.append([hz[0], Vector3(inner.get_center().x, 0, inner.get_center().y), Vector3(inner.size.x, HANGAR_H - 0.3, inner.size.y), false])
	zones.append([&"SCHNEISE", Vector3(TRACK.get_center().x, 0, TRACK.get_center().y), Vector3(TRACK.size.x, 3.0, TRACK.size.y), true])
	for fr: Rect2 in field_rects():
		zones.append([&"FLUGFELD", Vector3(fr.get_center().x, 0, fr.get_center().y), Vector3(fr.size.x, 3.4, fr.size.y), true])
	for row: Array in EDGE_SPAWNS:
		var pk: Rect2 = _pocket(row[1], int(row[2]))
		zones.append([StringName(str(row[0])), Vector3(pk.get_center().x, 0, pk.get_center().y), Vector3(pk.size.x, 3.0, pk.size.y), true])
	var zi: int = 0
	for z: Array in zones:
		var zv: Node3D = g.call("_scripted", Node3D.new(), "res://gravelight/world/zone_volume.gd", "Zone_%s_a%d" % [z[0], zi], {"zone_id": z[0], "size": z[2], "roam": z[3]})
		zv.position = z[1]
		gameplay.add_child(zv)
		zi += 1
	# spawns: out of the woods, from the snow (round 4+), through hangar two's window
	var i: int = 0
	for row2: Array in EDGE_SPAWNS:
		var sp: Marker3D = g.call("_scripted", Marker3D.new(), "res://gravelight/enemies/zombie_spawn.gd", "Spawn_AfEdge%d" % i, {
			"zone_id": StringName(str(row2[0])), "kind": &"edge", "player_zone_only": true, "hide_from_m": 12.0}) as Marker3D
		sp.position = row2[1]
		gameplay.add_child(sp)
		i += 1
	i = 0
	for p: Vector3 in GROUND_SPAWNS:
		var gs: Marker3D = g.call("_scripted", Marker3D.new(), "res://gravelight/enemies/zombie_spawn.gd", "Spawn_AfSnow%d" % i, {
			"zone_id": &"FLUGFELD", "kind": &"ground", "min_round": 4, "player_zone_only": true, "hide_from_m": 10.0}) as Marker3D
		gs.position = p
		gameplay.add_child(gs)
		i += 1
	var bar: Node3D = g.call("_scripted", Node3D.new(), "res://gravelight/world/barricade.gd", "W_HALLE2_N", {
		"window_id": &"W_HALLE2_N", "zone_id": &"HALLE_ZWEI", "width": 1.6, "sill_height": WIN_SILL, "top_height": WIN_TOP})
	bar.position = Vector3(H2_WINDOW_X, 0, HANGAR_2.position.y)
	bar.rotation.y = 0.0
	gameplay.add_child(bar)
	var wsp: Marker3D = g.call("_scripted", Marker3D.new(), "res://gravelight/enemies/zombie_spawn.gd", "Spawn_W_HALLE2_N", {
		"zone_id": &"HALLE_ZWEI", "window_path": NodePath("../W_HALLE2_N"), "kind": &"window", "hide_from_m": 0.0}) as Marker3D
	wsp.position = Vector3(H2_WINDOW_X, 0, HANGAR_2.position.y - 4.0)
	gameplay.add_child(wsp)
	# the ammo box in hangar one, by its bench
	var ammo: Node3D = g.call("_scripted", Node3D.new(), "res://gravelight/world/ammo_box.gd", "AmmoBox_Airfield", {"box_name": "airfield"})
	ammo.position = Vector3(HANGAR_1.position.x + 9.0, 0, HANGAR_1.position.y + HANGAR_T + 0.35)
	ammo.rotation.y = deg_to_rad(180.0)
	gameplay.add_child(ammo)
	# lamps (no shadows); hangar two's are off until the generator runs
	for lr: Array in LAMPS + H2_LAMPS:
		g.call("_lamp", str(lr[0]), lr[1], lr[2], float(lr[3]), float(lr[4]), false, float(lr[5]) > 0.0, float(lr[5]))
	var gen: Node3D = g.call("_scripted", Node3D.new(), "res://gravelight/world/airfield/airfield_generator.gd", "AirfieldGenerator", {})
	gen.position = GENERATOR
	var lps: Array[NodePath] = []
	for lr2: Array in H2_LAMPS:
		lps.append(NodePath("../../" + str(lr2[0])))
	gen.set("lamp_paths", lps)
	gameplay.add_child(gen)
	# the links across the firebreak's mouth between the map's region and the field's
	var li: int = 0
	for lz: float in MOUTH_LINK_Z:
		var lk: NavigationLink3D = NavigationLink3D.new()
		lk.name = "AfMouthLink%d" % li
		lk.bidirectional = true
		lk.start_position = Vector3(FIELD.end.x + 3.0, 0.0, lz)
		lk.end_position = Vector3(FIELD.end.x - 3.0, 0.0, lz)
		gameplay.add_child(lk)
		li += 1
	# the Ho 229 and its parts
	var jet: Node3D = g.call("_scripted", Node3D.new(), "res://gravelight/world/airfield/ho229.gd", "Ho229", {
		"taxi_points": PackedVector3Array(TAXI_POINTS), "takeoff_pos": TAKEOFF_POS, "takeoff_yaw_deg": TAKEOFF_YAW,
		"runway_length_m": RUNWAY.size.x})
	jet.position = JET_POS
	jet.rotation.y = deg_to_rad(JET_YAW)
	gameplay.add_child(jet)
	for ps: Array in PART_SPOTS:
		var pn: Node3D = g.call("_scripted", Node3D.new(), "res://gravelight/world/airfield/ho229_part.gd", "Ho229Part_" + String(ps[0]), {
			"part_id": ps[0], "spot_id": StringName("af_" + String(ps[0])), "base": ps[3], "tag_text": str(ps[4])})
		pn.position = ps[1]
		pn.rotation.y = deg_to_rad(float(ps[2]))
		gameplay.add_child(pn)
