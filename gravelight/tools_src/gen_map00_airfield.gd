class_name MapAirfieldGen
extends RefCounted
## T-295 (the owner: "ON THE OPPOSITE SIDE OF THE MAP FROM THE V2 ROCKET CREATE AN AIR FIELD WITH TWO HANGARS WHERE
## THE PLAYER CAN GO THERE AND GET PARTS NEEDED FOR HO229 AND EVENTUALLY THEY CAN USE ALL THE PARTS TO REPAIR THE JET
## AND FLY IT"): Map 0 grows west, the mirror of the V2 site (MapRocketGen, east). Through a bought gate in the
## grounds' west fence a firebreak (zone SCHNEISE) runs 24 m through the trees onto a forest airfield (zone FLUGFELD,
## 122 x 72 m): a concrete runway 110 m long along its south side, a taxiway, two timber hangars on the north side
## (each its own indoor zone under a roof: HALLE_EINS open-fronted with the stripped Ho 229 in it, HALLE_ZWEI shut, its
## two doors powered by the field generator), a control hut, a windsock, a fuel bowser, a dispersal pen under a net,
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
## T-364 (UPDATE 27 section 4): the field grew 300 m west for the long runway (340 m: the old 110 m was a short hop for
## a jet that lands at 40 m/s), the hangars, the apron, the taxiway and the hut where they were; the walls follow it.
const FIELD: Rect2 = Rect2(-466.0, 5.0, 422.0, 72.0)
## The flat ground under the new play space west of the slab (LandscapeTerrain.DEFAULT_ANNEX; the 5 m lattice). West of
## the field the country is cut down to a trench along the strip (LandscapeTerrain.strip_cap).
const ANNEX: Rect2 = Rect2(-475.0, -5.0, 430.0, 90.0)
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
	["FLUGFELD", Vector3(-470.5, 0, 27.0), 2],
	["FLUGFELD", Vector3(-470.5, 0, 52.0), 2],
	["FLUGFELD", Vector3(-150.0, 0, 81.5), 1],
	["FLUGFELD", Vector3(-105.0, 0, 81.5), 1],
	["FLUGFELD", Vector3(-62.0, 0, 81.5), 1],
	# T-364: along the long field's walls (the dead come from the woods all the way down it)
	["FLUGFELD", Vector3(-205.0, 0, 0.5), 0],
	["FLUGFELD", Vector3(-265.0, 0, 0.5), 0],
	["FLUGFELD", Vector3(-325.0, 0, 0.5), 0],
	["FLUGFELD", Vector3(-385.0, 0, 0.5), 0],
	["FLUGFELD", Vector3(-435.0, 0, 0.5), 0],
	["FLUGFELD", Vector3(-200.0, 0, 81.5), 1],
	["FLUGFELD", Vector3(-260.0, 0, 81.5), 1],
	["FLUGFELD", Vector3(-320.0, 0, 81.5), 1],
	["FLUGFELD", Vector3(-380.0, 0, 81.5), 1],
	["FLUGFELD", Vector3(-435.0, 0, 81.5), 1],
]
## Snow risers on the field (kind "ground", round 4+), away from the runway's start and the hangars' mouths.
const GROUND_SPAWNS: Array = [Vector3(-150.0, 0, 39.0), Vector3(-118.0, 0, 49.0), Vector3(-80.0, 0, 51.0), Vector3(-240.0, 0, 35.0), Vector3(-340.0, 0, 40.0)]

## The two hangars: outer footprints (x, z), the walls' height and thickness, the roof's ridge over the eaves.
const HANGAR_1: Rect2 = Rect2(-84.0, 11.0, 24.0, 18.0)
const HANGAR_2: Rect2 = Rect2(-122.0, 11.0, 24.0, 18.0)
const HANGAR_H: float = 7.0
const HANGAR_T: float = 0.35
const ROOF_RISE: float = 2.2
## Hangar one's open front (south wall): the opening's x span and height (the sliding doors stand pushed aside).
const H1_DOOR: Vector2 = Vector2(-82.0, -62.0)
const H1_DOOR_H: float = 5.6
## The two passages through the closed south leaves, ordered west to east.
## The original east door faces the boarding steps and keeps its ID.
const H2_DOOR := Vector2(-107.3, -104.7)
const H2_DOORS: Array[Vector2] = [Vector2(-114.9, -112.3), H2_DOOR]
const H2_DOOR_H: float = 2.35
const H2_DOOR_COST: int = 1000
const H2_WINDOW_X: float = -110.0
const WIN_SILL: float = 0.9
const WIN_TOP: float = 2.2
## The runway (concrete, snow swept to its edges) and the taxiway from hangar one's mouth to the runway.
## T-364: 340 x 16 m (it was 110 x 10), the east end at x -60 (40 m of overrun to the grounds' fence), 66 m of grass past the
## west end. Both directions are landable.
const RUNWAY: Rect2 = Rect2(-400.0, 58.0, 340.0, 16.0)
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
## The take-off (T-364): the runway's east end by the taxiway, heading west (yaw +90: the nose toward -X), 334 m of strip
## ahead; the taxi route down the taxiway and onto the strip.
const TAKEOFF_POS: Vector3 = Vector3(-66.0, 0.0, 66.0)
const TAKEOFF_YAW: float = 90.0
const TAXI_POINTS: Array = [Vector3(-72.0, 0, 19.0), Vector3(-72.0, 0, 35.0), Vector3(-72.0, 0, 66.0), Vector3(-66.0, 0, 66.0)]
## The control hut (solid; its door drawn shut), the windsock's mast, the fuel bowser, the field generator, the
## dispersal pen's net, the crater.
const HUT: Rect2 = Rect2(-58.0, 37.0, 5.0, 4.0)
const HUT_H: float = 2.6
const SOCK: Vector3 = Vector3(-52.0, 0.0, 51.0)
const BOWSER: Vector3 = Vector3(-90.0, 0.0, 39.0)
const GENERATOR: Vector3 = Vector3(-97.0, 0.0, 32.0)
const PEN: Vector3 = Vector3(-140.0, 0.0, 27.0)
const CRATER: Vector3 = Vector3(-128.0, 0.0, 47.0)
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
	["OutAfMoonFill", Vector3(-105.0, 9.0, 45.0), Color(0.5, 0.6, 0.85), 0.35, 40.0, 0.0],
]
## T-336: the hangars' lamps, the runway's and the beacon are AirfieldLights' (build_lights below; every number in
## data/gravelight/airfield_lights.json). T-295's two 2.2-energy lamps per hangar and the two amber runway-end lamps
## are gone; hangar two's come on with the generator through AirfieldLights' "power" rule, not lamp_paths.

## T-336: the room the jet needs. Hangar one's dressing keeps out of the jet's footprint and its tow path out of the
## door (the span, 16.8 m, straight south from the trailing edge): stands and ladders stand behind the trailing edge
## or in the strips along the side walls. The fit spot at the nose (5.2 m ahead of the jet) is inside this rect.
const H1_KEEP: Rect2 = Rect2(-80.9, 15.0, 17.8, 15.0)
## Hangar furniture that touches walkable space: [name, centre on the floor, size, yaw]. Each is a hidden solid under
## NavigationAirfield (the field's own bake; the map's region never sees it) and the dressing draws it there.
const H1_SOLIDS: Array = [
	["AfH1Crew", Vector3(-83.23,0,18.19),Vector3(0.60,2.1,3.24),0.0],
	["AfH1BenchA", Vector3(-80.2, 0, 11.75), Vector3(2.4, 1.0, 0.7), 0.0],
	["AfH1BenchB", Vector3(-77.6, 0, 11.75), Vector3(2.4, 1.0, 0.7), 0.0],
	["AfH1Stove", Vector3(-82.8, 0, 14.4), Vector3(0.8, 1.0, 0.8), 0.0],
	["AfH1EngineStand", Vector3(-69.4, 0, 12.65), Vector3(1.0, 1.1, 1.8), 0.0],
	["AfH1SpareEngine", Vector3(-82.3, 0, 22.0), Vector3(1.5, 1.3, 3.2), 0.0],
	["AfH1Crates", Vector3(-61.6, 0, 22.8), Vector3(1.1, 1.0, 2.2), 0.0],
	["AfH1FuelCart", Vector3(-61.8, 0, 19.0), Vector3(1.1, 1.3, 2.0), 0.0],
	["AfH1Platform", Vector3(-75.25, 0, 12.55), Vector3(1.2, 1.4, 1.6), 0.0],
	["AfH1Stepladder", Vector3(-67.5, 0, 12.4), Vector3(0.7, 1.8, 0.9), 0.0],
	["AfH1Drums", Vector3(-61.84, 0, 27.4), Vector3(2.3, 0.9, 0.8), 0.0],
	["AfH1Shelves", Vector3(-64.5, 0, 11.6), Vector3(5.0, 2.2, 0.5), 0.0],
	["AfH1KeyStand", Vector3(-81.3, 0, 26.0), Vector3(0.7, 1.6, 0.7), 0.0],
	["AfH1FillStand", Vector3(-61.4, 0, 16.4), Vector3(0.7, 1.6, 0.7), 0.0],
]
const H2_SOLIDS: Array = [
	["AfH2OfficeN",Vector3(-118.7,0,24.84),Vector3(5.7,2.8,0.14),0.0],
	["AfH2OfficeDoor",Vector3(-115.92,0,25.27),Vector3(0.14,2.8,0.72),0.0],
	["AfH2OfficeS",Vector3(-115.92,0,28.08),Vector3(0.14,2.8,1.0),0.0],
	["AfH2OfficeDesk",Vector3(-119.39,0,25.26),Vector3(2.86,0.89,0.66),0.0],
	["AfH2PortGear",Vector3(-109.05,0,21.78),Vector3(0.42,2.42,0.94),0.0],
	["AfH2StarboardGear",Vector3(-105.15,0,21.78),Vector3(0.42,2.42,0.94),0.0],
	["AfH2Tailwheel",Vector3(-107.1,0,15.05),Vector3(0.32,2.15,0.48),0.0],
	# Two freight pallets flank the engine. The long dimension leaves a cross-aisle
	# at each end, with an unobstructed diagonal from the little door to the stand.
	["AfH2FreightWest", Vector3(-116.45, 0, 19.3), Vector3(1.12, 1.96, 3.32), 0.0],
	["AfH2FreightEast", Vector3(-103.7, 0, 18.0), Vector3(1.12, 1.18, 3.32), 0.0],
	["AfH2Bench", Vector3(-119.0, 0, 11.75), Vector3(2.4, 1.0, 0.7), 0.0],
	["AfH2Stove", Vector3(-121.2, 0, 14.6), Vector3(0.8, 1.0, 0.8), 0.0],
	["AfH2Rack", Vector3(-120.6, 0, 22.0), Vector3(1.6, 1.6, 3.4), 0.0],
	["AfH2WorkStand", Vector3(-111.6, 0, 25.6), Vector3(0.7, 1.6, 0.7), 0.0],
	["AfH2Drums", Vector3(-99.95, 0, 27.4), Vector3(2.4, 0.9, 0.8), 0.0],
	["AfH2Shelves", Vector3(-102.5, 0, 11.6), Vector3(5.0, 2.2, 0.5), 0.0],
]
## The lights' heads (see build_lights): the shade lamps over each bay (hung from the tie beams), the work lights on
## their stands [stand foot, head height, aim point], the lamps over the doors.
const H1_SHADES: Array = [Vector3(-76.0, 5.0, 15.5), Vector3(-68.0, 5.0, 15.5), Vector3(-76.0, 5.0, 23.5), Vector3(-68.0, 5.0, 23.5),
	Vector3(-80.0, 5.0, 24.0), Vector3(-64.0, 5.0, 24.0)]
const H2_SHADES: Array = [Vector3(-114.0, 5.0, 15.5), Vector3(-106.0, 5.0, 15.5), Vector3(-114.0, 5.0, 23.5), Vector3(-106.0, 5.0, 23.5),
	Vector3(-118.0, 5.0, 19.5), Vector3(-102.0, 5.0, 19.5)]
const H1_KEY: Array = [Vector3(-81.3, 0, 26.0), 2.7, Vector3(-72.0, 1.2, 19.0)]
const H1_FILL: Array = [Vector3(-61.4, 0, 16.4), 2.5, Vector3(-71.0, 1.0, 18.5)]
const H2_WORK: Array = [Vector3(-111.6, 0, 25.6), 2.5, Vector3(-112.0, 0.8, 19.0)]
## The runway's lights: edge lamps every EDGE_STEP m along both sides (amber within AMBER_M of either end). The jet
## lands heading west, in from the east (the country west of the strip stands about 16 m high: the lead, T-336): a
## green threshold bar 1 m beyond the east end, the approach lights down the lane east of it (a centre row of single
## lamps at APPROACH_ROW_X on short posts, a cross bar of seven at APPROACH_BAR_X), a red end bar at END_X.
const EDGE_STEP: float = 10.0
const AMBER_M: float = 20.0
const APPROACH_ROW_X: Array = [-56.0, -52.0, -48.0, -44.0, -40.0, -36.0, -32.0, -28.0, -24.0]
const APPROACH_BAR_X: float = -36.0
## T-364: the lead-in lights, both ends: the centre row goes on out along the extended centre line (a lamp every
## APPROACH_FAR_STEP m on a post that rises 3.5 cm a metre, 16 m at most, so a 4 degree glide passes over it), a cross
## bar of amber lamps every APPROACH_BAR_EVERY stations, to APPROACH_FAR_M from the strip's end: from the edge of the
## flight bounds (800-900 m out) the lane reads as a dotted line down to the strip. West: the red end bar and the west
## threshold stand 3 m / 1 m beyond the strip; the close rows (CLOSE_W) are on 0.5 m posts inside the field's overrun.
const END_X: float = -403.0     # the red end bar beyond the west end
const END_E_X: float = -57.0    # and beyond the east end
const APPROACH_FAR_STEP: float = 40.0
const APPROACH_FAR_M: float = 880.0
const APPROACH_BAR_EVERY: int = 3
const APPROACH_POST_K: float = 0.035
const APPROACH_POST_MAX: float = 16.0
const APPROACH_CLOSE_W: Array = [4.0, 8.0, 12.0, 16.0, 20.0, 24.0, 28.0, 32.0]   # metres west of the strip's west end
const NUMBER_E: String = "27"   # painted at the east end (the pilot heading west reads it: 270 degrees)
const NUMBER_W: String = "09"   # at the west end (heading east: 090)
## The approach lane (the lead's request, T-336): the forest is felled along the runway's extended centre line from the
## field's east edge to the grounds' west fence (the strip's 10 m and 5 m either side), so a take-off climbing out and a
## landing coming in clear the treetops. Trees in it become stumps; low scrub and rocks stay. No colliders (players
## cannot walk there: it is outside the field's edge wall), no navmesh change. gen_map00's own edge tree line is cut
## here too (tree_gaps).
const APPROACH_LANE: Rect2 = Rect2(-44.5, 53.0, 24.5, 26.0)
## T-364: and the strip's west end: the forest outside the field's west wall is felled along the centre line too.
const APPROACH_LANE_W: Rect2 = Rect2(-482.0, 50.0, 17.0, 32.0)
## The beacon on the control hut's glazed box, the lanterns by the parts (offsets from each part spot).
const BEACON: Vector3 = Vector3(-55.5, 4.55, 39.0)
const PART_LAMPS: Dictionary = {&"ho_engine_l": Vector3(-1.3, 0, 2.6), &"ho_engine_r": Vector3(3.0, 0, 1.6), &"ho_canopy": Vector3(1.6, 0, 1.4),
	&"ho_nose_gear": Vector3(1.1, 0, -1.0), &"ho_main_gear": Vector3(0.0, 0, -1.1)}


# ================================================================== filters gen_map00 applies

## The gate's cut in the grounds' west edge wall and fence (gen_map00._cut_pockets).
static func fence_cuts() -> Array[Rect2]:
	return [Rect2(GATE.x - 1.0, GATE.z - GATE_W * 0.5, 2.0, GATE_W)]


static func tree_gaps() -> Array[Rect2]:
	return [Rect2(TRACK.position.x - 1.0, TRACK.position.y - 0.6, TRACK.size.x + 2.0, TRACK.size.y + 1.2), APPROACH_LANE, APPROACH_LANE_W]   # (T-336: and the approach lane)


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
	# T-336: the hangars' furniture (benches, stoves, stands, the spare engine, the fuel cart, drums, shelves)
	for hs: Array in H1_SOLIDS + H2_SOLIDS:
		_solid(ag, str(hs[0]), hs[1], hs[2], float(hs[3]))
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
	_remove_jet_top(nm)
	region.navigation_mesh = nm
	print("navmesh (airfield) polygons: %d" % nm.get_polygon_count())


## The temporary footprint keeps walkers out of the aircraft. Its broad,
## flat top also produces a disconnected deck, even where the stripped jet
## has no floor. Remove only those upper faces and retain the aisle contours.
static func _remove_jet_top(nm: NavigationMesh) -> void:
	var vertices := nm.get_vertices()
	var keep: Array[PackedInt32Array] = []
	var inverse := Basis(Vector3.UP, deg_to_rad(-JET_YAW))
	for i in nm.get_polygon_count():
		var polygon := nm.get_polygon(i)
		var centre := Vector3.ZERO
		for index in polygon:
			centre += vertices[index]
		var local := inverse * (centre / polygon.size() - JET_POS)
		var on_jet := false
		if local.y > 1.0 and local.y < NAV_SOLID_H + 1.0:
			for box: Array in JET_BOXES:
				var offset := (local - (box[0] as Vector3)).abs()
				var half := (box[1] as Vector3) * 0.5
				if offset.x <= half.x + nm.cell_size and offset.z <= half.z + nm.cell_size:
					on_jet = true
					break
		if not on_jet:
			keep.append(polygon)
	if keep.size() != nm.get_polygon_count():
		nm.clear_polygons()
		for polygon in keep:
			nm.add_polygon(polygon)


## A hangar: four walls (hangar one's south wall open over H1_DOOR, hangar two's with two doors and a window in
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
		var left := x0 + t
		for opening in H2_DOORS:
			g.call("box", geo, nm + "S", Vector3(left, 0, z1 - t), Vector3(opening.x, top, z1), "planks", true, false)
			g.call("box", geo, nm + "SHead", Vector3(opening.x, H2_DOOR_H, z1 - t), Vector3(opening.y, top, z1), "planks", true, false)
			left = opening.y
		g.call("box", geo, nm + "S", Vector3(left, 0, z1 - t), Vector3(x1 - t, top, z1), "planks", true, false)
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
	Props._noshadow(Props.block(g, Vector3(r.position.x, 0.0, r.position.y), Vector3(r.end.x, 0.03, r.end.y), "fl_floor"))   # (T-336: the worn floor concrete; m1_floor read black at night)
	# the slab joints every 6 m and the swept snow along both edges
	var x: float = r.position.x + 6.0
	while x < r.end.x:
		Props._noshadow(Props.block(g, Vector3(x - 0.04, 0.03, r.position.y), Vector3(x + 0.04, 0.034, r.end.y), "grime"))
		x += 6.0
	for ez: float in [r.position.y - 0.6, r.end.y + 0.6]:
		Props.snow_drift(g, Vector3(r.get_center().x, 0, ez), Vector3(r.size.x, 0.45, 1.3))
	# the threshold bars at each end (the field's own: plain cream paint, no numbers)
	for ex: float in [r.position.x + 2.0, r.end.x - 2.0]:
		for k: int in 10:
			var zz: float = r.position.y + 1.0 + k * 1.5
			Props._noshadow(Props.block(g, Vector3(ex - 1.5, 0.03, zz), Vector3(ex + 1.5, 0.036, zz + 0.6), "paint_cream"))
	# T-364: the edge stripes, the centre line's dashes (12 m on, 12 m off, ending 30 m short of each end) and a number
	# at each end (the heading, readable by the pilot landing over that threshold), painted flat on the concrete
	for ez0: float in [r.position.y + 0.35, r.end.y - 0.65]:
		Props._noshadow(Props.block(g, Vector3(r.position.x, 0.03, ez0), Vector3(r.end.x, 0.035, ez0 + 0.3), "paint_cream"))
	var cz0: float = r.get_center().y
	var dx: float = r.position.x + 30.0
	while dx + 12.0 <= r.end.x - 30.0:
		Props._noshadow(Props.block(g, Vector3(dx, 0.03, cz0 - 0.25), Vector3(dx + 12.0, 0.036, cz0 + 0.25), "paint_cream"))
		dx += 24.0
	_number(g, NUMBER_E, Vector3(r.end.x - 14.0, 0.04, cz0), 90.0)
	_number(g, NUMBER_W, Vector3(r.position.x + 14.0, 0.04, cz0), -90.0)
	# the taxiway: packed snow from hangar one's mouth down to the runway, and the apron in front of both hangars
	var t: Rect2 = TAXIWAY
	Props._noshadow(Props.block(g, Vector3(t.position.x, 0.0, t.position.y), Vector3(t.end.x, 0.016, t.end.y), "snow_trodden"))
	Props._noshadow(Props.block(g, Vector3(HANGAR_2.position.x, 0.0, HANGAR_1.end.y), Vector3(HANGAR_1.end.x, 0.012, HANGAR_1.end.y + 6.0), "snow_trodden"))
	# T-336: the runway's light fittings (the stakes, the threshold bars' sockets, the approach bars' posts and cross
	# arms); the glowing domes on them are AirfieldLights' (build_lights). No colliders: nothing here is in the bake.
	for p: Vector3 in edge_lamp_points():
		Props.cyl(g, Vector3(p.x, 0.25, p.z), 0.035, 0.5, "iron")
		Props.cyl(g, Vector3(p.x, 0.52, p.z), 0.11, 0.05, "iron")
	for p2: Vector3 in threshold_points():
		Props._noshadow(Props.cyl(g, Vector3(p2.x, 0.03, p2.z), 0.16, 0.06, "iron"))
	var cz: float = RUNWAY.get_center().y
	for ax: float in APPROACH_ROW_X:
		Props.cyl(g, Vector3(ax, 0.25, cz), 0.035, 0.5, "iron")
	Props.strut(g, Vector3(APPROACH_BAR_X, 0.5, cz - 3.2), Vector3(APPROACH_BAR_X, 0.5, cz + 3.2), 0.06, "iron")
	for bz: float in [cz - 3.0, cz + 3.0]:
		Props.cyl(g, Vector3(APPROACH_BAR_X, 0.25, bz), 0.035, 0.5, "iron")
	# T-364: the west end's close rows and cross bar, and the posts of both far lanes (a thin mast under each lamp)
	for dw: float in APPROACH_CLOSE_W:
		Props.cyl(g, Vector3(RUNWAY.position.x - dw, 0.25, cz), 0.035, 0.5, "iron")
	Props.strut(g, Vector3(RUNWAY.position.x - 16.0, 0.5, cz - 3.2), Vector3(RUNWAY.position.x - 16.0, 0.5, cz + 3.2), 0.06, "iron")
	for bz2: float in [cz - 3.0, cz + 3.0]:
		Props.cyl(g, Vector3(RUNWAY.position.x - 16.0, 0.25, bz2), 0.035, 0.5, "iron")
	for q: Vector3 in approach_far_east() + approach_far_west():
		var h: float = q.y - 0.08 - _ground_y(q.x, q.z)
		Props._noshadow(Props.cyl(g, Vector3(q.x, _ground_y(q.x, q.z) + h * 0.5, q.z), 0.05 + h * 0.004, h, "iron"))


## A runway number: two digits painted flat on the concrete, 8 m tall, reading along `yaw` (90: the digits' top toward -X,
## the pilot heading west reads them upright; -90 for the other end).
static func _number(parent: Node3D, txt: String, at: Vector3, yaw: float) -> void:
	var l: Label3D = Label3D.new()
	l.name = "RunwayNumber" + txt
	l.text = txt
	l.font_size = 256
	l.pixel_size = 0.034
	l.modulate = Color(0.78, 0.76, 0.7)
	l.outline_size = 0
	l.shaded = true
	l.double_sided = false
	l.position = at
	l.rotation = Vector3(-PI * 0.5, deg_to_rad(yaw), 0.0)
	SurfaceText.apply(l)
	parent.add_child(l)


## A timber hangar: plank walls on posts, a pitched roof on trusses, the sliding doors (hangar one's pushed open to
## both sides, hangar two's shut with two doors cut in them), a window in hangar two's north wall, work benches and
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
		# the sliding door leaves pushed open past both corners on their rail (T-336: T-295 stood them across the
		# opening, so only 4 m of the 20 m front showed from the apron and the jet would have towed through them)
		# (four 5 m leaves on two rails, stacked two by two, so they stand out only 5 m past each corner)
		for lx: float in [x0 - 5.1, x1 + 0.05]:
			for rz: float in [0.05, 0.4]:
				Props.block(g, Vector3(lx, 0.05, z1 + rz), Vector3(lx + 5.05, H1_DOOR_H - 0.1, z1 + rz + 0.18), "board_wood")
				for bx: float in [lx + 0.1, lx + 2.5, lx + 4.95]:   # the leaves' framing battens and a diagonal brace
					Props.block(g, Vector3(bx - 0.08, 0.05, z1 + rz + 0.18), Vector3(bx + 0.08, H1_DOOR_H - 0.1, z1 + rz + 0.24), "beam")
				Props.strut(g, Vector3(lx + 0.2, 0.3, z1 + rz + 0.21), Vector3(lx + 4.85, H1_DOOR_H - 0.4, z1 + rz + 0.21), 0.14, "beam")
				Props.block(g, Vector3(lx, 0.0, z1 + rz - 0.03), Vector3(lx + 5.05, 0.06, z1 + rz + 0.21), "iron")   # the floor rail
		Props.block(g, Vector3(x0 - 5.3, H1_DOOR_H, z1), Vector3(x1 + 5.3, H1_DOOR_H + 0.18, z1 + 0.65), "olive_steel")
	else:
		# Run each jamb the full depth of the wall so the reveals match the collision.
		var left := x0 + t
		for opening in H2_DOORS:
			Props.block(g, Vector3(left, 0, z1 - t), Vector3(opening.x, 5.5, z1 + 0.18), "board_wood")
			Props.block(g, Vector3(opening.x, H2_DOOR_H, z1 - t), Vector3(opening.y, 5.5, z1 + 0.18), "board_wood")
			Props.block(g, Vector3(opening.x - 0.1, 0, z1 + 0.02), Vector3(opening.x, H2_DOOR_H + 0.1, z1 + 0.24), "beam")
			Props.block(g, Vector3(opening.y, 0, z1 + 0.02), Vector3(opening.y + 0.1, H2_DOOR_H + 0.1, z1 + 0.24), "beam")
			Props.block(g, Vector3(opening.x - 0.1, H2_DOOR_H, z1 + 0.02), Vector3(opening.y + 0.1, H2_DOOR_H + 0.1, z1 + 0.24), "beam")
			left = opening.y
		Props.block(g, Vector3(left, 0, z1 - t), Vector3(x1 - t, 5.5, z1 + 0.18), "board_wood")
		Props.block(g, Vector3(x0 + t, 5.5, z1 - t), Vector3(x1 - t, top, z1), "planks")
		Props.block(g, Vector3(x0 - 0.2, 5.5, z1), Vector3(x1 + 0.2, 5.68, z1 + 0.3), "olive_steel")
	for pxi: int in range(int(x0), int(x1) + 1, 4):
		var px: float = float(pxi)
		for pz: float in [z0 - 0.08, z1 + 0.08]:
			if open_front and pz > z0 and px > H1_DOOR.x - 0.1 and px < H1_DOOR.y + 0.1:
				continue
			if not open_front and pz > z0 and H2_DOORS.any(func(d: Vector2) -> bool: return px > d.x - 0.4 and px < d.y + 0.4):
				continue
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
	# the floor (T-336): a worn concrete slab with a border of packed earth along the walls, oil stains
	var inner: Rect2 = hangar_inner(h)
	Props._noshadow(Props.block(g, Vector3(inner.position.x, 0.0, inner.position.y), Vector3(inner.end.x, 0.016, inner.end.y), "dirt"))
	Props._noshadow(Props.block(g, Vector3(inner.position.x + 1.1, 0.0, inner.position.y + 1.1), Vector3(inner.end.x - 1.1, 0.022, inner.end.y), "fl_floor"))
	for drip: Vector3 in [Vector3(-1.9,0.68,-0.87), Vector3(-0.9,0.41,-0.08), Vector3(1.5,0.6,1.12)]:
		Props._noshadow(Props.ball(g,Vector3(cx+drip.x,0.025,cz+drip.z),Vector3(drip.y*1.4,0.004,drip.y),"grime"))
	# shelves along the north wall, drums in the front corner (T-336: the long bench is two workbenches now)
	Props.shelves(g, Vector3(x1 - 4.5, 0, z0 + t), 180.0, 5.0, 2.2, 0.45, 4, 336 if open_front else 337)
	for k2: int in 3:
		Props.oil_drum(g, Vector3(x1 - 1.2 - k2 * 0.75, 0, z1 - 1.6), ["olive_drab", "rust", "red_paint"][k2])   # (T-336: steel drums, not oak barrels)
	# the hoist chain hangs behind the jet's trailing edge (T-295 hung it over the starboard wing)
	Props.cable(g, Vector3(cx + 3.0, top - 0.2, cz - 6.0), Vector3(cx + 3.0, 2.4, cz - 6.0), 0.0, 0.025, 4, "iron")
	Props.cyl(g, Vector3(cx + 3.0, 2.3, cz - 6.0), 0.09, 0.2, "iron")
	Props.snow_drift(g, Vector3(cx, 0, z0 - 0.7), Vector3(h.size.x - 1.0, 0.6, 1.2))
	_dress_walls_inside(g, h, open_front)
	_service_bay(g, h, open_front)
	_crew_room(g,open_front)
	if open_front:
		_dress_h1_floor(g)
	else:
		_dress_h2_floor(g)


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
	preload("res://gravelight/world/field_props.gd").bowser(g, BOWSER)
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
	# T-336: a lane through the trees for the approach bars beyond both ends of the runway (filtered after the draws,
	# so the rest of the forest stays exactly where T-295 grew it)
	for arr: Array in [rows.spruces, rows.birches]:
		for xf0: Transform3D in arr:
			if in_approach_lane(Vector2(xf0.origin.x, xf0.origin.z)):
				_stump(d, Vector3(xf0.origin.x, 0.0, xf0.origin.z), xf0.basis.get_scale().x)
		var kept: Array = arr.filter(func(xf: Transform3D) -> bool: return not in_approach_lane(Vector2(xf.origin.x, xf.origin.z)))
		arr.assign(kept)
	d.add_child(rows)
	print("airfield: %d spruces, %d birches, %d bushes, %d rocks" % [rows.spruces.size(), rows.birches.size(), rows.bushes.size(), rows.rocks.size()])


## Called by gen_map00 after its audits: one mesh per material per hall. A field-wide batch
## puts both halls in one light list on Compatibility and keeps the entire interior
## visible to the renderer even when a closed hangar is out of view.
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
		var hall := ""
		while p != null and p != root:
			if p.name == &"Hangar1" or p.name == &"Hangar2":
				hall = str(p.name)
			if p is Node3D:
				xf = (p as Node3D).transform * xf
			p = p.get_parent()
		var key := "%s|%d|%d" % [hall, mi.material_override.get_instance_id(), int(mi.cast_shadow)]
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
	# Both entrances share a single generator requirement and purchase.
	for opening in H2_DOORS:
		var west := opening != H2_DOOR
		var hd: Node3D = g.call("_scripted", Node3D.new(), "res://gravelight/world/door.gd", "Door_Hangar2West" if west else "Door_Hangar2", {
			"door_id": &"door_hangar2_west" if west else &"door_hangar2", "link_group": &"hangar2_doors",
			"opens_zone": &"HALLE_ZWEI", "cost": H2_DOOR_COST, "size": Vector3(opening.y - opening.x, H2_DOOR_H, 0.2),
			"label": "Hangar Two", "requires_flag": POWER_FLAG, "requires_text": "Locked: no power. Crank the field generator"})
		hd.position = Vector3((opening.x + opening.y) * 0.5, 0, HANGAR_2.end.y - HANGAR_T * 0.5)
		gameplay.add_child(hd)
	# zones: hangars first (indoor, no roam), then the open ground (roam)
	var zones: Array = []
	for hz: Array in [[&"HALLE_EINS", HANGAR_1], [&"HALLE_ZWEI", HANGAR_2]]:
		var inner: Rect2 = hangar_inner(hz[1])
		inner.size.y += HANGAR_T # Include the open threshold up to the apron.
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
	# lamps (no shadows): the field's own outdoor ones; the hangars', the runway's and the beacon are AirfieldLights'
	for lr: Array in LAMPS:
		g.call("_lamp", str(lr[0]), lr[1], lr[2], float(lr[3]), float(lr[4]), false, float(lr[5]) > 0.0, float(lr[5]))
	build_lights(g)
	var gen: Node3D = g.call("_scripted", Node3D.new(), "res://gravelight/world/airfield/airfield_generator.gd", "AirfieldGenerator", {})
	gen.position = GENERATOR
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
		"runway_length_m": RUNWAY.size.x, "runway_width_m": RUNWAY.size.y, "runway_end": Vector3(RUNWAY.end.x, 0.0, RUNWAY.get_center().y)})
	jet.position = JET_POS
	jet.rotation.y = deg_to_rad(JET_YAW)
	gameplay.add_child(jet)
	for ps: Array in PART_SPOTS:
		var pn: Node3D = g.call("_scripted", Node3D.new(), "res://gravelight/world/airfield/ho229_part.gd", "Ho229Part_" + String(ps[0]), {
			"part_id": ps[0], "spot_id": StringName("af_" + String(ps[0])), "base": ps[3], "tag_text": str(ps[4])})
		pn.position = ps[1]
		pn.rotation.y = deg_to_rad(float(ps[2]))
		gameplay.add_child(pn)


# ================================================================== T-336: the hangars dressed, the field's lights

## A felled tree's stump in the approach lane: a short trunk, a pale cut face, snow on it.
static func _stump(d: Node3D, at: Vector3, girth: float) -> void:
	var r: float = clampf(girth * 0.06, 0.18, 0.32)
	Props.cyl(d, at + Vector3(0, 0.2, 0), r, 0.4, "bark")
	Props._noshadow(Props.cyl(d, at + Vector3(0, 0.405, 0), r * 0.92, 0.012, "pine"))
	Props._noshadow(Props.ball(d, at + Vector3(0.05, 0.43, 0.0), Vector3(r * 1.6, 0.08, r * 1.5), "snow"))

## The runway's edge lamps: every EDGE_STEP m from end to end along both sides.
static func edge_lamp_points() -> Array[Vector3]:
	var out: Array[Vector3] = []
	var r: Rect2 = RUNWAY
	var x: float = r.position.x
	while x <= r.end.x + 0.01:
		for ez: float in [r.position.y - 0.9, r.end.y + 0.9]:
			out.append(Vector3(x, 0.0, ez))
		x += EDGE_STEP
	return out


## True when an edge lamp at `x` shows amber (within AMBER_M of either end of the runway).
static func edge_is_amber(x: float) -> bool:
	return x - RUNWAY.position.x < AMBER_M - 0.01 or RUNWAY.end.x - x < AMBER_M - 0.01


## Seven flush sockets across the runway at `x` (the green threshold at the east end, the red end bar at the west).
static func bar_points(x: float) -> Array[Vector3]:
	var out: Array[Vector3] = []
	var z: float = RUNWAY.position.y + 0.5
	while z <= RUNWAY.end.y - 0.49:
		out.append(Vector3(x, 0.0, z))
		z += 1.5
	return out


## The green threshold bars: one metre beyond each end of the strip (the pilot lands over the one nearest him).
static func threshold_points() -> Array[Vector3]:
	return bar_points(RUNWAY.end.x + 1.0) + bar_points(RUNWAY.position.x - 1.0)


## The red end bars: three metres beyond each end (the far end of either landing).
static func end_points() -> Array[Vector3]:
	return bar_points(END_E_X) + bar_points(END_X)


## The post height of an approach lamp `dist` metres out from the strip's end.
static func approach_post_h(dist: float) -> float:
	return clampf(dist * APPROACH_POST_K, 0.5, APPROACH_POST_MAX)


## The ground under (x, z) on the way out (the strip's flat ground, the slab, the grounds' country: LandscapeTerrain's).
static func _ground_y(x: float, z: float) -> float:
	return maxf(0.0, LandscapeTerrain.ground_height(x, z))


## The far stations of the centre row beyond the east end (x 20 on, every APPROACH_FAR_STEP m).
static func approach_far_east() -> Array[Vector3]:
	var out: Array[Vector3] = []
	var cz: float = RUNWAY.get_center().y
	var x: float = 20.0
	while x - RUNWAY.end.x <= APPROACH_FAR_M:
		out.append(Vector3(x, _ground_y(x, cz) + approach_post_h(x - RUNWAY.end.x) + 0.08, cz))
		x += APPROACH_FAR_STEP
	return out


## The far stations beyond the west end (80 m out on).
static func approach_far_west() -> Array[Vector3]:
	var out: Array[Vector3] = []
	var cz: float = RUNWAY.get_center().y
	var x: float = RUNWAY.position.x - 80.0
	while RUNWAY.position.x - x <= APPROACH_FAR_M:
		out.append(Vector3(x, _ground_y(x, cz) + approach_post_h(RUNWAY.position.x - x) + 0.08, cz))
		x -= APPROACH_FAR_STEP
	return out


## The centre row's close lamps (0.5 m posts) beyond each end.
static func approach_close() -> Array[Vector3]:
	var out: Array[Vector3] = []
	var cz: float = RUNWAY.get_center().y
	for ax: float in APPROACH_ROW_X:
		out.append(Vector3(ax, 0.58, cz))
	for d: float in APPROACH_CLOSE_W:
		out.append(Vector3(RUNWAY.position.x - d, 0.58, cz))
	return out


## The centre rows' lamps, both ends (white: close in, then every APPROACH_FAR_STEP m out to APPROACH_FAR_M).
static func approach_points() -> Array[Vector3]:
	return approach_close() + approach_far_east() + approach_far_west()


## The cross bars (amber): seven lamps 1 m apart at APPROACH_BAR_X (east) and 16 m beyond the west end, then five lamps
## 2 m apart on every APPROACH_BAR_EVERY-th far station of both lanes.
static func approach_bar_points() -> Array[Vector3]:
	var out: Array[Vector3] = []
	var cz: float = RUNWAY.get_center().y
	for bx: float in [APPROACH_BAR_X, RUNWAY.position.x - 16.0]:
		for k: int in 7:
			if k != 3:   # (the centre row's lamp stands there)
				out.append(Vector3(bx, 0.58, cz - 3.0 + float(k)))
	for lane: Array in [approach_far_east(), approach_far_west()]:
		for i: int in lane.size():
			if i % APPROACH_BAR_EVERY != APPROACH_BAR_EVERY - 1:
				continue
			var q: Vector3 = lane[i]
			for k2: int in 5:
				if k2 != 2:
					out.append(Vector3(q.x, q.y, cz - 4.0 + 2.0 * float(k2)))
	return out


static func in_approach_lane(p: Vector2) -> bool:
	return APPROACH_LANE.has_point(p) or APPROACH_LANE_W.has_point(p)


## The studs, girts and a grime skirt on a hangar's inner walls, the clerestory windows' frames and dark panes (the
## glowing outer panes are AirfieldLights').
static func _dress_walls_inside(g: Node3D, h: Rect2, open_front: bool) -> void:
	var t: float = HANGAR_T
	var top: float = HANGAR_H
	var x0: float = h.position.x + t
	var x1: float = h.end.x - t
	var z0: float = h.position.y + t
	var z1: float = h.end.y - t
	var z: float = z0 + 1.0
	while z < z1 - 0.5:
		Props.block(g, Vector3(x0, 0, z - 0.07), Vector3(x0 + 0.12, top, z + 0.07), "beam")
		Props.block(g, Vector3(x1 - 0.12, 0, z - 0.07), Vector3(x1, top, z + 0.07), "beam")
		z += 2.0
	var x: float = x0 + 1.0
	while x < x1 - 0.5:
		if open_front or absf(x - H2_WINDOW_X) > 1.0:
			Props.block(g, Vector3(x - 0.07, 0, z0), Vector3(x + 0.07, top, z0 + 0.12), "beam")
		x += 2.0
	for gy: float in [2.4, 4.8]:
		Props.block(g, Vector3(x0, gy - 0.07, z0), Vector3(x0 + 0.13, gy + 0.07, z1), "beam")
		Props.block(g, Vector3(x1 - 0.13, gy - 0.07, z0), Vector3(x1, gy + 0.07, z1), "beam")
		if open_front:
			Props.block(g, Vector3(x0, gy - 0.07, z0), Vector3(x1, gy + 0.07, z0 + 0.13), "beam")
		else:
			Props.block(g, Vector3(x0, gy - 0.07, z0), Vector3(H2_WINDOW_X - 0.85, gy + 0.07, z0 + 0.13), "beam")
			Props.block(g, Vector3(H2_WINDOW_X + 0.85, gy - 0.07, z0), Vector3(x1, gy + 0.07, z0 + 0.13), "beam")
	# a skirt of grime and damp along the foot of the walls
	Props._noshadow(Props.block(g, Vector3(x0 - 0.005, 0.0, z0), Vector3(x0 + 0.005, 0.55, z1), "grime"))
	Props._noshadow(Props.block(g, Vector3(x1 - 0.005, 0.0, z0), Vector3(x1 + 0.005, 0.55, z1), "grime"))
	# the clerestory windows high in both side walls: a frame and dark glass inside, a frame outside
	for wz: float in clerestory_z(h):
		for side: float in [-1.0, 1.0]:
			var wx_in: float = x0 if side < 0.0 else x1
			var wx_out: float = h.position.x if side < 0.0 else h.end.x
			Props._noshadow(Props.block(g, Vector3(wx_in - 0.004, 4.4, wz - 0.6), Vector3(wx_in + 0.004, 5.4, wz + 0.6), "window_dark"))
			for fy: float in [4.35, 5.45]:
				Props.block(g, Vector3(wx_out - 0.06, fy - 0.05, wz - 0.68), Vector3(wx_out + 0.06, fy + 0.05, wz + 0.68), "beam")
			for fz: float in [wz - 0.65, wz, wz + 0.65]:
				Props.block(g, Vector3(wx_out - 0.06, 4.35, fz - 0.04), Vector3(wx_out + 0.06, 5.45, fz + 0.04), "beam")


## The clerestory windows' centres along a hangar's side walls.
static func clerestory_z(h: Rect2) -> Array[float]:
	return [h.position.y + 3.0, h.position.y + 7.0, h.position.y + 11.0, h.position.y + 15.0]


static func _solid_row(rows: Array, nm: String) -> Array:
	for r: Array in rows:
		if str(r[0]) == nm:
			return r
	return []


## A floor hose: round segments through `pts` just over the floor.
static func _hose(g: Node3D, pts: Array, r: float = 0.03, key: String = "rubber") -> void:
	for i: int in pts.size() - 1:
		var mi: MeshInstance3D = Props.strut(g, pts[i], pts[i + 1], r * 2.0, key, true)
		if mi != null:
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## A work light's stand: three splayed legs and a mast up to the head (the head itself is AirfieldLights').
static func _tripod(g: Node3D, foot: Vector3, head_h: float) -> void:
	var hub: Vector3 = foot + Vector3(0, 0.9, 0)
	for k: int in 3:
		var a: float = TAU * float(k) / 3.0 + 0.4
		Props.strut(g, hub, foot + Vector3(cos(a) * 0.32, 0.0, sin(a) * 0.32), 0.035, "iron", true)
	Props.strut(g, foot + Vector3(0, 0.6, 0), foot + Vector3(0, head_h - 0.12, 0), 0.045, "olive_steel", true)
	Props.cyl(g, hub, 0.06, 0.12, "iron")


## An industrial shade lamp hung from a tie beam: the cord, a green enamel shade, its white inside (the bulb glows
## under it: AirfieldLights).
static func _shade(g: Node3D, p: Vector3) -> void:
	Props._noshadow(Props.block(g, Vector3(p.x - 0.008, p.y + 0.22, p.z - 0.008), Vector3(p.x + 0.008, HANGAR_H - 0.35, p.z + 0.008), "rubber"))
	Props.cyl(g, Vector3(p.x, p.y + 0.27, p.z), 0.05, 0.1, "iron")
	Props.cone(g, Vector3(p.x, p.y + 0.12, p.z), 0.38, 0.2, "enamel_green")
	Props._noshadow(Props.cyl(g, Vector3(p.x, p.y + 0.015, p.z), 0.36, 0.012, "enamel_white"))


## A wall chart (shapes and lines only, no words or marks): a paper sheet facing local -Z; `style` 0 a swept-wing
## planform with a grid, 1 a table of ruled boxes, 2 a curve over axes.
static func _chart(g: Node3D, pos: Vector3, yaw: float, w: float, h: float, style: int) -> void:
	var c: Node3D = Props.group(g, "Chart", pos, yaw)
	Props._noshadow(Props.block(c, Vector3(-w * 0.5, -h * 0.5, -0.006), Vector3(w * 0.5, h * 0.5, 0.0), "paper_old"))
	for px: float in [-w * 0.5 + 0.04, w * 0.5 - 0.04]:
		Props._noshadow(Props.block(c, Vector3(px - 0.012, h * 0.5 - 0.05, -0.01), Vector3(px + 0.012, h * 0.5 - 0.026, -0.006), "iron"))
	var ln: float = 0.006
	var zz: float = -0.009
	match style:
		0:
			for k: int in 5:
				var gx: float = -w * 0.4 + w * 0.8 * float(k) / 4.0
				Props._noshadow(Props.block(c, Vector3(gx - 0.002, -h * 0.4, zz), Vector3(gx + 0.002, h * 0.4, zz + 0.002), "grime"))
			var apex: Vector3 = Vector3(0, h * 0.32, zz)
			for s: float in [-1.0, 1.0]:
				var tip: Vector3 = Vector3(s * w * 0.42, -h * 0.12, zz)
				Props._noshadow(Props.strut(c, apex, tip, ln, "black_paint"))
				Props._noshadow(Props.strut(c, tip, Vector3(s * w * 0.36, -h * 0.24, zz), ln, "black_paint"))
				Props._noshadow(Props.strut(c, Vector3(s * w * 0.36, -h * 0.24, zz), Vector3(s * w * 0.12, -h * 0.16, zz), ln, "black_paint"))
				Props._noshadow(Props.strut(c, Vector3(s * w * 0.12, -h * 0.16, zz), Vector3(0, -h * 0.3, zz), ln, "black_paint"))
		1:
			for k2: int in 7:
				var gy: float = h * 0.38 - h * 0.76 * float(k2) / 6.0
				Props._noshadow(Props.block(c, Vector3(-w * 0.42, gy - 0.003, zz), Vector3(w * 0.42, gy + 0.003, zz + 0.002), "black_paint"))
			for gx2: float in [-w * 0.42, -w * 0.15, w * 0.1, w * 0.42]:
				Props._noshadow(Props.block(c, Vector3(gx2 - 0.003, -h * 0.38, zz), Vector3(gx2 + 0.003, h * 0.38, zz + 0.002), "black_paint"))
		_:
			Props._noshadow(Props.block(c, Vector3(-w * 0.4, -h * 0.38, zz), Vector3(-w * 0.4 + 0.006, h * 0.38, zz + 0.002), "black_paint"))
			Props._noshadow(Props.block(c, Vector3(-w * 0.4, -h * 0.38, zz), Vector3(w * 0.42, -h * 0.38 + 0.006, zz + 0.002), "black_paint"))
			var prev: Vector3 = Vector3(-w * 0.38, -h * 0.3, zz)
			for k3: int in 8:
				var tt: float = float(k3 + 1) / 8.0
				var p: Vector3 = Vector3(-w * 0.38 + w * 0.78 * tt, -h * 0.3 + h * 0.62 * sin(tt * 2.2), zz)
				Props._noshadow(Props.strut(c, prev, p, ln, "red_paint"))
				prev = p


## A cast-iron stove on legs with its pipe up the wall and out (the fire's glow is AirfieldLights').
static func _stove(g: Node3D, at: Vector3, wall_x: float) -> void:
	for sx: float in [-0.22, 0.22]:
		for sz: float in [-0.22, 0.22]:
			Props.block(g, at + Vector3(sx - 0.03, 0, sz - 0.03), at + Vector3(sx + 0.03, 0.2, sz + 0.03), "iron")
	Props.cyl(g, at + Vector3(0, 0.55, 0), 0.32, 0.7, "loco_black")
	Props.cyl(g, at + Vector3(0, 0.92, 0), 0.36, 0.05, "iron")
	Props.block(g, at + Vector3(0.3, 0.35, -0.14), at + Vector3(0.34, 0.62, 0.14), "black_paint")   # the door (toward +x)
	var top: Vector3 = at + Vector3(0, 0.95, 0)
	var bend: Vector3 = Vector3(at.x, 5.6, at.z)
	Props.strut(g, top, bend, 0.14, "loco_black", true)
	Props.strut(g, bend, Vector3(wall_x - 0.5, 5.6, at.z), 0.14, "loco_black", true)
	Props.strut(g, Vector3(wall_x - 0.5, 5.6, at.z), Vector3(wall_x - 0.5, HANGAR_H + ROOF_RISE * 0.3, at.z), 0.14, "loco_black", true)
	Props.cyl(g, Vector3(wall_x - 0.5, HANGAR_H + ROOF_RISE * 0.3 + 0.08, at.z), 0.14, 0.08, "iron")
	# a coal scuttle and split logs beside it
	Props.cyl(g, at + Vector3(0.1, 0.17, 0.62), 0.16, 0.34, "iron")
	Props._noshadow(Props.ball(g, at + Vector3(0.1, 0.34, 0.62), Vector3(0.28, 0.08, 0.28), "coal"))
	for k: int in 4:
		Props.cyl(g, at + Vector3(0.05 + float(k % 2) * 0.16, 0.08 + floorf(float(k) / 2.0) * 0.15, -0.6), 0.07, 0.6, "bark", Vector3(0, 0, 90))


## Hangar one's floor: the benches and their tool board, the stove, the engine stand, the spare engine under its tarp,
## parts crates, the fuel cart and its hose, the platform and the stepladder at the trailing edge, oil stains, the
## jet's tyre tracks out of the door, wall charts, the shade lamps, the work lights' stands and the lamp over the door.
static func _dress_h1_floor(g: Node3D) -> void:
	var zw: float = HANGAR_1.position.y + HANGAR_T   # the north wall's inner face
	var xw: float = HANGAR_1.position.x + HANGAR_T   # the west wall's inner face
	for nm: String in ["AfH1BenchA", "AfH1BenchB"]:
		var b: Array = _solid_row(H1_SOLIDS, nm)
		Props.workbench(g, b[1], 180.0, 2.4, 0.7)
	# a red toolbox and a hand drill on the benches, the tool board over them
	Props.block(g, Vector3(-79.2, 0.9, 11.6), Vector3(-78.7, 1.12, 11.85), "red_paint")
	Props.block(g, Vector3(-79.25, 1.12, 11.68), Vector3(-78.65, 1.14, 11.77), "iron")
	Props.cyl(g, Vector3(-76.9, 0.95, 11.9), 0.04, 0.1, "olive_steel", Vector3(0, 0, 90))
	Props.block(g, Vector3(-81.3, 1.25, zw + 0.12), Vector3(-76.6, 2.25, zw + 0.15), "board_wood")
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 3361
	var tx: float = -81.0
	while tx < -76.8:
		var ln: float = rng.randf_range(0.18, 0.42)
		var ty: float = rng.randf_range(1.45, 2.05)
		if rng.randf() < 0.5:
			Props.block(g, Vector3(tx - 0.015, ty - ln * 0.5, zw + 0.15), Vector3(tx + 0.015, ty + ln * 0.5, zw + 0.18), "iron")
		else:
			Props.block(g, Vector3(tx - 0.02, ty - ln * 0.5, zw + 0.15), Vector3(tx + 0.02, ty + ln * 0.5, zw + 0.18), "beam")
			Props.block(g, Vector3(tx - 0.05, ty + ln * 0.5 - 0.06, zw + 0.15), Vector3(tx + 0.05, ty + ln * 0.5, zw + 0.19), "steel")
		tx += rng.randf_range(0.22, 0.38)
	# the bench lamp's arm and shade (its light is AirfieldLights')
	Props.strut(g, Vector3(-78.6, 0.9, 11.55), Vector3(-78.6, 1.5, 11.65), 0.025, "iron", true)
	Props.strut(g, Vector3(-78.6, 1.5, 11.65), Vector3(-78.6, 1.75, 11.95), 0.025, "iron", true)
	Props.cone(g, Vector3(-78.6, 1.78, 11.95), 0.1, 0.1, "enamel_green")
	_stove(g, (_solid_row(H1_SOLIDS, "AfH1Stove")[1] as Vector3), xw)
	# the engine stand behind the jet: a steel cradle with a stripped compressor drum on it
	var es: Vector3 = _solid_row(H1_SOLIDS, "AfH1EngineStand")[1]
	for sx: float in [-0.42, 0.42]:
		for sz: float in [-0.8, 0.8]:
			Props.block(g, es + Vector3(sx - 0.04, 0, sz - 0.04), es + Vector3(sx + 0.04, 0.55, sz + 0.04), "olive_steel")
		Props.block(g, es + Vector3(sx - 0.05, 0.5, -0.85), es + Vector3(sx + 0.05, 0.58, 0.85), "olive_steel")
	Props.cyl(g, es + Vector3(0, 0.88, 0), 0.32, 1.4, "steel", Vector3(90, 0, 0))
	for rz: float in [-0.55, -0.2, 0.15, 0.5]:
		Props.cyl(g, es + Vector3(0, 0.88, rz), 0.35, 0.05, "iron", Vector3(90, 0, 0))
	Props.cone(g, es + Vector3(0, 0.88, 0.85), 0.3, 0.3, "steel", Vector3(90, 0, 0))
	# the spare engine on a trolley under a tarp, its nozzle showing at the back, ropes over it
	var se: Vector3 = _solid_row(H1_SOLIDS, "AfH1SpareEngine")[1]
	Props.block(g, se + Vector3(-0.6, 0.22, -1.5), se + Vector3(0.6, 0.3, 1.5), "olive_steel")
	for wz: float in [-1.2, 1.2]:
		for wx: float in [-0.55, 0.55]:
			Props.cyl(g, se + Vector3(wx, 0.13, wz), 0.13, 0.08, "rubber", Vector3(0, 0, 90))
	Props.ball(g, se + Vector3(0, 0.78, -0.1), Vector3(1.35, 1.0, 2.9), "canvas")
	Props.cone(g, se + Vector3(0, 0.72, 1.45), 0.28, 0.3, "steel", Vector3(90, 0, 0))
	for rz2: float in [-0.9, 0.4]:
		Props.strut(g, se + Vector3(-0.68, 0.3, rz2), se + Vector3(0, 1.28, rz2), 0.025, "rope", true)
		Props.strut(g, se + Vector3(0, 1.28, rz2), se + Vector3(0.68, 0.3, rz2), 0.025, "rope", true)
	# parts crates in the east strip
	var cr: Vector3 = _solid_row(H1_SOLIDS, "AfH1Crates")[1]
	Props.crate(g, cr + Vector3(0, 0, -0.55), 0.98, 4.0, "ERSATZTEILE")
	Props.crate(g, cr + Vector3(0, 0, 0.55), 0.98, -3.0)
	Props.crate(g, cr + Vector3(0.05, 0.98, -0.4), 0.7, 12.0)
	# the fuel cart: a drum lying on a two-wheeled cart, a hand pump, the hose snaking across to the wing root
	var fc: Vector3 = _solid_row(H1_SOLIDS, "AfH1FuelCart")[1]
	Props.block(g, fc + Vector3(-0.45, 0.32, -0.9), fc + Vector3(0.45, 0.38, 0.9), "olive_steel")
	for wx2: float in [-0.5, 0.5]:
		Props.cyl(g, fc + Vector3(wx2, 0.3, 0.2), 0.3, 0.08, "rubber", Vector3(0, 0, 90))
	Props.strut(g, fc + Vector3(0, 0.38, -0.9), fc + Vector3(0, 0.9, -1.25), 0.04, "olive_steel", true)
	Props.cyl(g, fc + Vector3(0, 0.68, 0.0), 0.29, 0.9, "olive_drab", Vector3(90, 0, 0))
	Props.cyl(g, fc + Vector3(0, 1.05, 0.35), 0.06, 0.3, "red_paint")
	Props.strut(g, fc + Vector3(0, 1.2, 0.35), fc + Vector3(0.25, 1.25, 0.35), 0.02, "iron", true)
	_hose(g, [fc + Vector3(-0.1, 1.05, 0.45), fc + Vector3(-0.5, 0.05, 0.9), Vector3(-63.4, 0.04, 21.4), Vector3(-65.8, 0.04, 21.0), Vector3(-68.6, 0.04, 20.4)])
	# the platform behind the port wing: three steps up to a grated deck with a hand rail
	var pf: Vector3 = _solid_row(H1_SOLIDS, "AfH1Platform")[1]
	for k: int in 3:
		var sz0: float = -0.8 + float(k) * 0.3
		Props.block(g, pf + Vector3(-0.55, 0.0, sz0), pf + Vector3(0.55, 0.35 + float(k) * 0.35, sz0 + 0.3), "steel_grate" if k == 2 else "olive_steel")
	Props.block(g, pf + Vector3(-0.6, 0.0, 0.1), pf + Vector3(0.6, 1.4, 0.8), "olive_steel")
	Props.block(g, pf + Vector3(-0.6, 1.4, 0.1), pf + Vector3(0.6, 1.44, 0.8), "steel_grate")
	for rx: float in [-0.58, 0.58]:
		Props.strut(g, pf + Vector3(rx, 1.44, 0.12), pf + Vector3(rx, 2.4, 0.12), 0.035, "iron", true)
		Props.strut(g, pf + Vector3(rx, 2.4, 0.12), pf + Vector3(rx, 0.6, -0.8), 0.035, "iron", true)
	# the stepladder at the starboard trailing edge (an A-frame)
	var sl: Vector3 = _solid_row(H1_SOLIDS, "AfH1Stepladder")[1]
	for sx2: float in [-0.25, 0.25]:
		Props.strut(g, sl + Vector3(sx2, 0, -0.42), sl + Vector3(sx2, 1.8, 0.0), 0.04, "board_wood")
		Props.strut(g, sl + Vector3(sx2, 0, 0.42), sl + Vector3(sx2, 1.8, 0.0), 0.04, "board_wood")
	for k2: int in 5:
		var ty2: float = 0.3 + float(k2) * 0.3
		var zf: float = -0.42 + 0.42 * ty2 / 1.8
		Props.block(g, sl + Vector3(-0.25, ty2 - 0.02, zf - 0.05), sl + Vector3(0.25, ty2 + 0.02, zf + 0.05), "board_wood")
	# oil stains, the jet's tyre tracks to the door and out onto the apron
	for os: Array in [[Vector3(-73.6, 0, 18.2), 0.9], [Vector3(-70.4, 0, 18.4), 0.7], [Vector3(-62.6, 0, 20.8), 0.6], [Vector3(-69.4, 0, 15.2), 0.5],
			[Vector3(-79.0, 0, 12.9), 0.6], [Vector3(-75.2, 0, 27.0), 0.8], [Vector3(-66.0, 0, 25.5), 0.45]]:
		Props._noshadow(Props.ball(g, (os[0] as Vector3) + Vector3(0, 0.029, 0), Vector3(float(os[1]) * 1.6, 0.004, float(os[1]) * 1.1), "grime"))
	for tx2: float in [-73.6, -72.0, -70.4]:
		Props._noshadow(Props.block(g, Vector3(tx2 - 0.13, 0.026, 17.5 if tx2 != -72.0 else 22.0), Vector3(tx2 + 0.13, 0.03, HANGAR_1.end.y - HANGAR_T), "grime"))
		Props._noshadow(Props.block(g, Vector3(tx2 - 0.1, 0.012, HANGAR_1.end.y - HANGAR_T), Vector3(tx2 + 0.1, 0.018, HANGAR_1.end.y + 5.0), "mud"))
	# wall charts (lines and shapes, no words): on the west wall and beside the chalkboard
	_chart(g, Vector3(xw + 0.135, 1.9, 17.2), -90.0, 0.9, 0.65, 0)
	_chart(g, Vector3(xw + 0.135, 1.85, 18.4), -90.0, 0.6, 0.8, 1)
	_chart(g, Vector3(-74.7, 1.9, zw + 0.135), 180.0, 0.7, 0.55, 2)
	for sp: Vector3 in H1_SHADES:
		_shade(g, sp)
	_tripod(g, H1_KEY[0], float(H1_KEY[1]))
	_tripod(g, H1_FILL[0], float(H1_FILL[1]))
	# the gooseneck lamp over the open front, outside
	var hz: float = HANGAR_1.end.y
	Props.strut(g, Vector3(-72.0, 6.2, hz), Vector3(-72.0, 6.25, hz + 0.75), 0.05, "iron", true)
	Props.cone(g, Vector3(-72.0, 6.08, hz + 0.75), 0.28, 0.18, "enamel_green")


## Thin painted bays on the concrete. The slab, wear and tracks end at y=.031.
static func _stripe(g: Node3D, x: float, z: float, w: float, d: float, key: String = "yellow_paint") -> void:
	Props._noshadow(Props.block(g, Vector3(x-w*0.5, 0.032, z-d*0.5), Vector3(x+w*0.5, 0.035, z+d*0.5), key))


static func _service_bay(g: Node3D, h: Rect2, first: bool) -> void:
	var cx := h.get_center().x
	var bay := "01" if first else "02"
	var paint := "enamel_green" if first else "red_paint"
	# A bolted headboard visible across the apron, repeated above the back bench.
	for face: Vector3 in [Vector3(cx, 6.24, h.end.y+0.34), Vector3(cx, 4.05, h.position.y+0.63)]:
		Props.block(g, face-Vector3(2.36,0.55,0.12), face+Vector3(2.36,0.55,0), paint)
		for sy: float in [-0.46, 0.46]:
			Props._noshadow(Props.block(g, face+Vector3(-2.28,sy-0.015,0), face+Vector3(2.28,sy+0.015,0.01), "paint_cream"))
		for sx: float in [-2.18, 2.18]:
			Props.block(g, face+Vector3(sx-0.065,-0.5,-0.42), face+Vector3(sx+0.065,0.5,-0.1), "iron")
			Props.cyl(g, face+Vector3(sx,0,0.016), 0.055, 0.04, "steel", Vector3(90,0,0))
		var label := Label3D.new()
		label.text = "HALLE   " + bay
		label.font_size = 112
		label.pixel_size = 0.0058
		label.double_sided = false
		label.position = face+Vector3(0,0,0.018)
		SurfaceText.apply(label)
		label.visibility_range_end = 60.0
		g.add_child(label)
	if first:
		for side: float in [-1.0, 1.0]:
			_stripe(g, cx+side*8.94, 20.9, 0.13, 12.9)
			_stripe(g, cx+side*7.6, 14.52, 2.5, 0.13)
			for k: int in 8:
				_stripe(g, cx+side*8.62, 24.45+k*0.38, 0.45, 0.16, "paint_cream")
			# Clear lane at the nose with guide bars either side of the tyre track.
			_stripe(g, cx+side*1.5, 26.45, 0.11, 2.1, "paint_cream")
			_stripe(g, cx+side*1.02, 25.45, 0.82, 0.10, "paint_cream")
		return
	# A travelling bridge above the engine stand. Rails are anchored to the
	# existing ties, with the lower block high enough to leave the part legible.
	var centre: Vector3 = PART_SPOTS[0][1]
	for sx: float in [-8.0, 8.0]:
		var x := cx+sx
		Props.block(g, Vector3(x-0.13,5.87,11.6), Vector3(x+0.13,6.04,28.4), "iron")
		for z: float in [12.0, 19.0, 28.0]:
			Props.block(g, Vector3(x-0.07,6.04,z-0.08), Vector3(x+0.07,6.7,z+0.08), "steel")
	for y: float in [5.27, 5.79]:
		Props.block(g, Vector3(cx-8.25,y,centre.z-0.26), Vector3(cx+8.25,y+0.08,centre.z+0.26), "iron")
	Props.block(g, Vector3(cx-8.2,5.35,centre.z-0.085), Vector3(cx+8.2,5.79,centre.z+0.085), "crane_yellow")
	for end: float in [-7.9, 6.5]:
		for i: int in 5:
			Props.obox(g, Vector3(cx+end+i*0.32,5.57,centre.z+0.096), Vector3(0.15,0.46,0.016), "char", Vector3(0,0,-23))
	Props.block(g, centre+Vector3(-0.54,4.93,-0.39), centre+Vector3(0.54,5.54,0.39), "red_paint")
	for offset: float in [-0.17,0.17]:
		Props.strut(g, centre+Vector3(offset,4.93,0), centre+Vector3(offset*0.42,3.31,0), 0.027, "iron", true)
	Props.cyl(g, centre+Vector3(0,3.29,0), 0.19, 0.2, "crane_yellow", Vector3(90,0,0))
	Props.cyl(g, centre+Vector3(0,3.29,0), 0.075, 0.23, "iron", Vector3(90,0,0))
	var last := centre+Vector3(0,3.11,0)
	for d: float in [0.0,45.0,90.0,135.0,180.0,205.0]:
		var p := centre+Vector3(0.13-0.13*cos(deg_to_rad(d)),2.94-0.13*sin(deg_to_rad(d)),0)
		Props.strut(g,last,p,0.045,"steel",true)
		last = p
	for side: float in [-1.0,1.0]:
		_stripe(g, centre.x+side*2.15, centre.z, 0.14, 5.6)
		for dz: float in [-2.73,2.73]:
			_stripe(g, centre.x+side*1.53, centre.z+dz, 1.08,0.14)
	for nm: String in ["AfH2FreightWest","AfH2FreightEast"]:
		var row := _solid_row(H2_SOLIDS,nm)
		var foot: Vector3 = row[1]
		for x: float in [-0.42,0.42]:
			Props.block(g,foot+Vector3(x-0.08,0,-1.66),foot+Vector3(x+0.08,0.14,1.66),"beam")
			_stripe(g, foot.x+x*1.86, foot.z,0.09,3.8,"paint_cream")
		for j: int in 3:
			var base := foot+Vector3(0,0.14,1.1*(j-1))
			Props.crate(g,base,1.04,0)
			if (row[2] as Vector3).y > 1.5:
				Props.crate(g,base+Vector3(0,1.04,0),0.78,3.5*(j-1))
	for k: int in 6:
		_stripe(g, -106.0, 27.15-k*0.95, 0.14, 0.62)
	for k: int in 5:
		_stripe(g, -106.0-k*0.95, 21.98, 0.62, 0.14)


## Hangar two's floor: a bench, a cold stove, a rack of spare wing panels under a tarp, a stowed ladder, charts, oil,
## the shade lamps, the work light's stand and the lamps over the doors.
static func _dress_h2_floor(g: Node3D) -> void:
	var zw: float = HANGAR_2.position.y + HANGAR_T
	var xw: float = HANGAR_2.position.x + HANGAR_T
	Props.workbench(g, _solid_row(H2_SOLIDS, "AfH2Bench")[1], 180.0, 2.4, 0.7)
	_stove(g, (_solid_row(H2_SOLIDS, "AfH2Stove")[1] as Vector3), xw)
	var rk: Vector3 = _solid_row(H2_SOLIDS, "AfH2Rack")[1]
	for sz: float in [-1.6, 0.0, 1.6]:
		for sx: float in [-0.7, 0.7]:
			Props.block(g, rk + Vector3(sx - 0.04, 0, sz - 0.04), rk + Vector3(sx + 0.04, 1.5, sz + 0.04), "beam")
	Props.ball(g, rk + Vector3(0, 0.95, 0), Vector3(1.5, 1.2, 3.3), "canvas")
	Props.obox(g, rk + Vector3(0.0, 1.62, -1.3), Vector3(1.2, 0.04, 0.9), "board_wood", Vector3(0, 0, 8))
	Props.ladder_stowed(g, Vector3(HANGAR_2.end.x - HANGAR_T - 0.12, 1.4, 16.0), 90.0, 4.0, "board_wood")
	_chart(g, Vector3(xw + 0.135, 1.9, 17.0), -90.0, 0.9, 0.65, 1)
	_chart(g, Vector3(-117.0, 1.9, zw + 0.135), 180.0, 0.7, 0.55, 0)
	for os: Array in [[Vector3(-112.0, 0, 15.0), 0.7], [Vector3(-118.5, 0, 13.0), 0.5], [Vector3(-104.0, 0, 24.0), 0.6]]:
		Props._noshadow(Props.ball(g, (os[0] as Vector3) + Vector3(0, 0.029, 0), Vector3(float(os[1]) * 1.6, 0.004, float(os[1]) * 1.1), "grime"))
	for sp: Vector3 in H2_SHADES:
		_shade(g, sp)
	_tripod(g, H2_WORK[0], float(H2_WORK[1]))
	var hz: float = HANGAR_2.end.y
	for opening in H2_DOORS:
		var dx := (opening.x + opening.y) * 0.5
		Props.strut(g, Vector3(dx, 3.25, hz + 1.4), Vector3(dx, 3.12, hz + 1.4), 0.04, "iron", true)
		Props.cone(g, Vector3(dx, 3.06, hz + 1.4), 0.2, 0.14, "enamel_green")


# ------------------------------------------------------------------ AirfieldLights (runtime: airfield_lights.gd)

## Downlights illuminate the service floor, with two outer bulbs left
## omnidirectional for bounce on the walls. Compatibility caps the local
## lights per mesh separately for spots and omnis.
static func _bay_lamp(parent: Node3D, nm: String, bulb: Vector3, group: String, index: int) -> void:
	var pos := bulb-Vector3(0,0.15,0)
	if index < 4:
		_spot(parent, nm, pos, pos+Vector3.DOWN, group)
	else:
		_omni(parent, nm, pos, group)


static func _omni(parent: Node3D, nm: String, pos: Vector3, group: String) -> OmniLight3D:
	var l: OmniLight3D = OmniLight3D.new()
	l.name = nm
	l.position = pos
	l.shadow_enabled = false
	l.set_meta(&"af_group", group)
	parent.add_child(l)
	return l


## A spot light at `pos` aimed at `aim` (its -Z down the beam).
static func _spot(parent: Node3D, nm: String, pos: Vector3, aim: Vector3, group: String, shadow: bool = false) -> SpotLight3D:
	var l: SpotLight3D = SpotLight3D.new()
	l.name = nm
	var d: Vector3 = (aim - pos).normalized()
	var up: Vector3 = Vector3.UP if absf(d.y) < 0.95 else Vector3.FORWARD
	l.transform = Transform3D(Basis.looking_at(d, up), pos)
	l.shadow_enabled = shadow
	l.set_meta(&"af_group", group)
	parent.add_child(l)
	return l


static func _glow_ball(parent: Node3D, pos: Vector3, size: Vector3, kind: String) -> MeshInstance3D:
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.mesh = Props.unit_sphere()
	mi.position = pos
	mi.scale = size
	mi.material_override = Mats.get_mat("bulb_warm")
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.set_meta(&"af_glow", kind)
	parent.add_child(mi)
	return mi


static func _glow_box(parent: Node3D, a: Vector3, b: Vector3, kind: String) -> MeshInstance3D:
	var mi: MeshInstance3D = Props.block(parent, a, b, "bulb_warm")
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.set_meta(&"af_glow", kind)
	return mi


## A work light's head on its stand: a housing turned toward the aim with a glowing lens and the spot in front of it.
static func _work_head(parent: Node3D, nm: String, row: Array, group: String, bulb: String, shadow: bool) -> void:
	var pos: Vector3 = (row[0] as Vector3) + Vector3(0, float(row[1]), 0)
	var aim: Vector3 = row[2]
	var head: Node3D = Node3D.new()
	head.name = nm + "Head"
	var d: Vector3 = (aim - pos).normalized()
	head.transform = Transform3D(Basis.looking_at(d, Vector3.UP), pos)
	parent.add_child(head)
	var hb: MeshInstance3D = Props.block(head, Vector3(-0.2, -0.16, -0.05), Vector3(0.2, 0.16, 0.22), "machine_grey")
	hb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF   # (the lamp's own spot sits in front of it)
	Props.block(head, Vector3(-0.22, -0.18, -0.08), Vector3(0.22, 0.18, -0.05), "iron").cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_glow_box(head, Vector3(-0.17, -0.13, -0.085), Vector3(0.17, 0.13, -0.075), bulb)
	_spot(parent, nm, pos + d * 0.2, aim, group, shadow)


## The AirfieldLights node (map root / AirfieldLights): every lamp of the hangars, the runway's lamps and approach
## bars, the beacon, the lit windows, the lanterns by the parts, the parts chalkboard, the hangar's air (FogVolume,
## browser cards, the motes' box) and a reflection probe over the jet. Numbers: data/gravelight/airfield_lights.json.
static func build_lights(g: Object) -> void:
	var root: Node3D = g.get("map_root")
	var al: Node3D = g.call("_scripted", Node3D.new(), "res://gravelight/world/airfield/airfield_lights.gd", "AirfieldLights", {})
	root.add_child(al)
	# ---- hangar one
	var h1: Node3D = Props.group(al, "Hangar1Lights", Vector3.ZERO)
	var i: int = 0
	for sp: Vector3 in H1_SHADES:
		_bay_lamp(h1, "AfH1Shade%d" % i, sp, "h1_shade", i)
		_glow_ball(h1, sp + Vector3(0, 0.03, 0), Vector3(0.13, 0.16, 0.13), "h1_bulb")
		i += 1
	_work_head(h1, "AfH1WorkKey", H1_KEY, "h1_work_key", "h1_bulb", true)
	_work_head(h1, "AfH1WorkFill", H1_FILL, "h1_work_fill", "h1_bulb", false)
	_omni(h1, "AfH1BenchLamp", Vector3(-78.6, 1.68, 11.98), "h1_practical")
	_glow_ball(h1, Vector3(-78.6, 1.72, 11.95), Vector3(0.07, 0.08, 0.07), "h1_bulb")
	var zw: float = HANGAR_1.position.y + HANGAR_T
	_omni(h1, "AfH1BoardLamp", Vector3(-72.0, 2.95, zw + 0.45), "h1_practical")
	Props.strut(h1, Vector3(-72.0, 2.75, zw + 0.13), Vector3(-72.0, 2.95, zw + 0.42), 0.025, "iron", true)
	Props.cone(h1, Vector3(-72.0, 3.02, zw + 0.42), 0.13, 0.12, "enamel_green")
	_glow_ball(h1, Vector3(-72.0, 2.95, zw + 0.42), Vector3(0.07, 0.08, 0.07), "h1_bulb")
	var st: Vector3 = _solid_row(H1_SOLIDS, "AfH1Stove")[1]
	_omni(h1, "AfH1StoveGlow", st + Vector3(0.55, 0.5, 0.0), "h1_stove")
	_glow_box(h1, st + Vector3(0.335, 0.38, -0.1), st + Vector3(0.345, 0.58, 0.1), "stove")
	_spot(h1, "AfH1Spill", Vector3(-72.0, 5.98, HANGAR_1.end.y + 0.75), Vector3(-72.0, 0.0, HANGAR_1.end.y + 6.0), "h1_spill")
	_glow_ball(h1, Vector3(-72.0, 6.0, HANGAR_1.end.y + 0.75), Vector3(0.12, 0.12, 0.12), "h1_bulb")
	_omni(h1, "AfH1Moonwash", Vector3(-72.0, 3.6, HANGAR_1.end.y - 1.8), "h1_moonwash")
	# the hangar's air: a fog volume for the shafts (Forward+), two crossed cards down the key light's beam (the
	# browser), the motes' box, and a reflection probe baked once
	var inner: Rect2 = hangar_inner(HANGAR_1)
	var fv: FogVolume = FogVolume.new()
	fv.name = "AfH1Air"
	fv.shape = RenderingServer.FOG_VOLUME_SHAPE_BOX
	# (the back two thirds only: a line of sight out of the open front through 16 m of haze turned the trees outside
	# paler than the sky behind them, which the volumetric fog leaves alone)
	var fz0: float = inner.position.y + 0.2
	var fz1: float = inner.position.y + inner.size.y * 0.66
	fv.size = Vector3(inner.size.x - 0.4, HANGAR_H - 0.4, fz1 - fz0)
	fv.position = Vector3(inner.get_center().x, (HANGAR_H - 0.4) * 0.5, (fz0 + fz1) * 0.5)
	fv.set_meta(&"af_fx", "fog")
	h1.add_child(fv)
	var kp: Vector3 = (H1_KEY[0] as Vector3) + Vector3(0, float(H1_KEY[1]), 0)
	var ka: Vector3 = H1_KEY[2]
	for k: int in 2:
		var card: MeshInstance3D = MeshInstance3D.new()
		card.name = "AfH1ShaftCard%d" % k
		var q: QuadMesh = QuadMesh.new()
		q.size = Vector2(1.6, kp.distance_to(ka))
		card.mesh = q
		var yax: Vector3 = (ka - kp).normalized()
		var xax: Vector3 = yax.cross(Vector3.UP).normalized().rotated(yax, PI * 0.5 * float(k))
		card.transform = Transform3D(Basis(xax, yax, xax.cross(yax)), (kp + ka) * 0.5)
		card.set_meta(&"af_fx", "card")
		h1.add_child(card)
	var mb: Node3D = Node3D.new()
	mb.name = "AfH1MotesBox"
	mb.position = Vector3(inner.get_center().x, 2.8, inner.get_center().y + 0.5)
	mb.scale = Vector3(inner.size.x - 3.0, 5.0, inner.size.y - 2.0)
	mb.set_meta(&"af_fx", "motes")
	h1.add_child(mb)
	var rp: ReflectionProbe = ReflectionProbe.new()
	rp.name = "AfH1Probe"
	rp.position = Vector3(inner.get_center().x, 3.5, inner.get_center().y)
	rp.size = Vector3(inner.size.x, HANGAR_H, inner.size.y)
	rp.origin_offset = Vector3(0, -1.5, 1.0)
	rp.box_projection = true
	rp.interior = true
	rp.update_mode = ReflectionProbe.UPDATE_ONCE
	rp.ambient_mode = ReflectionProbe.AMBIENT_DISABLED
	h1.add_child(rp)
	# the parts chalkboard on the north wall behind the jet: a row per part, struck through and ticked once fitted
	_parts_board(al, Vector3(-72.0, 0.0, zw + 0.14))
	# ---- hangar two (dark until the generator runs)
	var h2: Node3D = Props.group(al, "Hangar2Lights", Vector3.ZERO)
	i = 0
	for sp2: Vector3 in H2_SHADES:
		_bay_lamp(h2, "AfH2Shade%d" % i, sp2, "h2_shade", i)
		_glow_ball(h2, sp2 + Vector3(0, 0.03, 0), Vector3(0.13, 0.16, 0.13), "h2_bulb")
		i += 1
	# The high north window still casts light with the generator off.
	_spot(h2, "AfH2Moon", Vector3(H2_WINDOW_X,4.1,11.6), Vector3(-111.5,0.2,21.7), "h2_window")
	_work_head(h2, "AfH2Work", H2_WORK, "h2_work", "h2_bulb", false)
	for opening in H2_DOORS:
		var dx := (opening.x + opening.y) * 0.5
		var lamp := Vector3(dx, 3.0, HANGAR_2.end.y + 1.4)
		_spot(h2, "AfH2Spill" if opening == H2_DOOR else "AfH2SpillWest", lamp, Vector3(dx, 0.0, HANGAR_2.end.y + 3.5), "h2_spill")
		_glow_ball(h2, lamp, Vector3(0.09, 0.09, 0.09), "h2_bulb")
	var hum: Node3D = Node3D.new()
	hum.name = "H2Hum"
	hum.position = Vector3(HANGAR_2.get_center().x, 5.0, HANGAR_2.get_center().y)
	al.add_child(hum)
	# ---- the lit windows: the hangars' clerestories (outer panes), the hut's glazed box
	var win: Node3D = Props.group(al, "Windows", Vector3.ZERO)
	for hr: Array in [[HANGAR_1, "h1_window"], [HANGAR_2, "h2_window"]]:
		var h: Rect2 = hr[0]
		for wz: float in clerestory_z(h):
			_glow_box(win, Vector3(h.position.x - 0.02, 4.4, wz - 0.62), Vector3(h.position.x - 0.006, 5.4, wz + 0.62), str(hr[1]))
			_glow_box(win, Vector3(h.end.x + 0.006, 4.4, wz - 0.62), Vector3(h.end.x + 0.02, 5.4, wz + 0.62), str(hr[1]))
	var hc: Vector3 = Vector3(HUT.get_center().x, 0, HUT.get_center().y)
	var gy0: float = HUT_H + 0.75
	var gy1: float = HUT_H + 1.3
	_glow_box(win, hc + Vector3(-0.9, gy0, 1.025), hc + Vector3(0.9, gy1, 1.035), "hut_window")
	_glow_box(win, hc + Vector3(-0.9, gy0, -1.035), hc + Vector3(0.9, gy1, -1.025), "hut_window")
	_glow_box(win, hc + Vector3(1.025, gy0, -0.9), hc + Vector3(1.035, gy1, 0.9), "hut_window")
	_glow_box(win, hc + Vector3(-1.035, gy0, -0.9), hc + Vector3(-1.025, gy1, 0.9), "hut_window")
	# ---- the runway: domes as one MultiMesh per colour (group airfield_glow at runtime), a real light every few
	var rw: Node3D = Props.group(al, "RunwayLights", Vector3.ZERO)
	var whites: Array[Vector3] = []
	var ambers: Array[Vector3] = []
	for p: Vector3 in edge_lamp_points():
		if edge_is_amber(p.x):
			ambers.append(p + Vector3(0, 0.6, 0))
		else:
			whites.append(p + Vector3(0, 0.6, 0))
	var greens: Array[Vector3] = []
	for p2: Vector3 in bar_points(RUNWAY.end.x + 1.0):
		greens.append(p2 + Vector3(0, 0.07, 0))
	for p2b: Vector3 in bar_points(RUNWAY.position.x - 1.0):
		greens.append(p2b + Vector3(0, 0.07, 0))
	var reds: Array[Vector3] = []
	for p3: Vector3 in end_points():
		reds.append(p3 + Vector3(0, 0.07, 0))
	_domes(rw, "EdgeWhite", whites, "edge_white", 0.13)
	_domes(rw, "EdgeAmber", ambers, "edge_amber", 0.13)
	_domes(rw, "ThresholdGreen", greens, "threshold_green", 0.12)
	_domes(rw, "EndRed", reds, "end_red", 0.12)
	_domes(rw, "Approach", approach_close() + approach_far_east() + approach_far_west(), "approach_white", 0.15)
	_domes(rw, "ApproachBar", approach_bar_points(), "approach_amber", 0.15)
	i = 0
	for ex: float in [-340.0, -280.0, -220.0, -160.0, -100.0]:   # (T-364: a real light every 60 m of the long strip)
		for ez: float in [RUNWAY.position.y - 0.9, RUNWAY.end.y + 0.9]:
			_omni(rw, "AfRunwayEdge%d" % i, Vector3(ex, 0.75, ez), "runway_edge")
			i += 1
	i = 0
	for ex2: float in [RUNWAY.position.x + 5.0, RUNWAY.end.x - 5.0]:
		for ez2: float in [RUNWAY.position.y - 0.9, RUNWAY.end.y + 0.9]:
			_omni(rw, "AfRunwayEnd%d" % i, Vector3(ex2, 0.75, ez2), "runway_end")
			i += 1
	_omni(rw, "AfApproachNear", Vector3(-46.0, 0.9, RUNWAY.get_center().y), "approach")
	_omni(rw, "AfApproachBar", Vector3(APPROACH_BAR_X, 0.9, RUNWAY.get_center().y), "approach")
	_omni(rw, "AfApproachNearW", Vector3(RUNWAY.position.x - 10.0, 0.9, RUNWAY.get_center().y), "approach")
	_omni(rw, "AfApproachBarW", Vector3(RUNWAY.position.x - 16.0, 0.9, RUNWAY.get_center().y), "approach")
	# ---- the beacon on the hut's glazed box (turned by AirfieldLights)
	var bp: Node3D = Node3D.new()
	bp.name = "BeaconPivot"
	bp.position = BEACON
	al.add_child(bp)
	Props.cyl(bp, Vector3(0, -0.05, 0), 0.2, 0.3, "iron")
	Props.cyl(bp, Vector3(0, 0.14, 0), 0.22, 0.04, "iron")
	_glow_box(bp, Vector3(-0.12, -0.13, -0.215), Vector3(0.12, 0.07, -0.2), "beacon_lens")
	_glow_box(bp, Vector3(-0.12, -0.13, 0.2), Vector3(0.12, 0.07, 0.215), "beacon_lens")
	_spot(bp, "AfBeacon", Vector3(0, -0.03, -0.25), Vector3(0, -0.03 + tan(deg_to_rad(-3.0)) * 10.0, -10.25), "beacon")
	# ---- a lantern by each part's spot (goes out once the part is taken)
	for ps: Array in PART_SPOTS:
		var pid: StringName = ps[0]
		var lp: Node3D = Props.group(al, "PartLamp_" + String(pid), (ps[1] as Vector3) + (PART_LAMPS.get(pid, Vector3(1, 0, 0)) as Vector3))
		lp.set_meta(&"af_part", String(pid))
		Props.cyl(lp, Vector3(0, 0.03, 0), 0.09, 0.06, "iron")
		_glow_box(lp, Vector3(-0.06, 0.06, -0.06), Vector3(0.06, 0.24, 0.06), "part_glint")
		for cx: float in [-0.065, 0.065]:
			Props.block(lp, Vector3(cx - 0.008, 0.06, -0.07), Vector3(cx + 0.008, 0.25, 0.07), "iron")
		Props.cone(lp, Vector3(0, 0.29, 0), 0.09, 0.08, "iron")
		Props.strut(lp, Vector3(-0.06, 0.33, 0), Vector3(0.06, 0.33, 0), 0.012, "iron", true)
		_omni(lp, "AfPartLamp", Vector3(0, 0.3, 0), "part_lamp")
	var lights: Array[Node] = al.find_children("*", "Light3D", true, false)
	print("airfield lights: %d lights (%d shadowed)" % [lights.size(), lights.filter(func(n: Node) -> bool: return (n as Light3D).shadow_enabled).size()])


## One MultiMeshInstance3D of small domes at `pts` (a glow kind).
static func _domes(parent: Node3D, nm: String, pts: Array, kind: String, r: float) -> void:
	var mm: MultiMesh = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	var sm: SphereMesh = SphereMesh.new()
	sm.radius = r
	sm.height = r * 1.5
	sm.radial_segments = 10
	sm.rings = 5
	mm.mesh = sm
	# a BakedMultiMesh (T-125): a --script run's rendering server keeps no instance buffer, so the node keeps the
	# transforms itself and fills the MultiMesh when it is ready
	var mmi: MultiMeshInstance3D = Props.BAKED_MM.new()
	var xfs: Array[Transform3D] = []
	for p: Vector3 in pts:
		xfs.append(Transform3D(Basis.IDENTITY, p))
	mmi.set("transforms", xfs)
	mm.instance_count = xfs.size()
	mmi.name = nm
	mmi.multimesh = mm
	mmi.material_override = Mats.get_mat("frosted")
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mmi.set_meta(&"af_glow", kind)
	parent.add_child(mmi)


## The parts chalkboard: a slate in a frame facing +Z (the room), a title and a row per part in chalk; per part a
## "Strike_<id>" line and a "Tick_<id>" check that AirfieldLights shows once the part is fitted; a chalk sketch of
## the flying wing beside the list.
static func _parts_board(al: Node3D, pos: Vector3) -> void:
	var b: Node3D = Props.group(al, "PartsBoard", pos)
	Props.block(b, Vector3(-1.4, 0.95, 0.0), Vector3(1.4, 2.6, 0.05), "beam")
	Props._noshadow(Props.block(b, Vector3(-1.3, 1.05, 0.05), Vector3(1.3, 2.5, 0.06), "black_paint"))
	Props.block(b, Vector3(-1.3, 0.98, 0.05), Vector3(1.3, 1.02, 0.14), "beam")
	Props._noshadow(Props.block(b, Vector3(0.6, 1.025, 0.08), Vector3(0.7, 1.05, 0.1), "cream"))   # a stub of chalk in the tray
	var title: Label3D = _chalk(b, "FEHLTEILE", Vector3(-1.15, 2.33, 0.066), 44)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	var y: float = 2.08
	for ps: Array in PART_SPOTS:
		var pid: String = String(ps[0])
		var txt: String = str(ps[4]).split(" - ")[0]
		var l: Label3D = _chalk(b, txt, Vector3(-1.1, y, 0.066), 36)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		l.name = "Row_" + pid
		var strike: MeshInstance3D = Props._noshadow(Props.block(b, Vector3(-1.13, y - 0.006, 0.068), Vector3(-1.13 + 0.074 * float(txt.length()) + 0.04, y + 0.008, 0.07), "cream"))
		strike.name = "Strike_" + pid
		var tick: Node3D = Props.group(b, "Tick_" + pid, Vector3(0.12, y, 0.068))
		Props._noshadow(Props.strut(tick, Vector3(-0.06, 0.0, 0), Vector3(0.0, -0.07, 0), 0.016, "cream"))
		Props._noshadow(Props.strut(tick, Vector3(0.0, -0.07, 0), Vector3(0.13, 0.09, 0), 0.016, "cream"))
		y -= 0.21
	# the sketch: a flying wing seen from above (a chevron with a W trailing edge)
	var c: Vector3 = Vector3(0.82, 1.8, 0.067)
	var pts: Array = [Vector3(0, 0.32, 0), Vector3(0.42, -0.08, 0), Vector3(0.36, -0.17, 0), Vector3(0.12, -0.1, 0), Vector3(0, -0.22, 0),
		Vector3(-0.12, -0.1, 0), Vector3(-0.36, -0.17, 0), Vector3(-0.42, -0.08, 0), Vector3(0, 0.32, 0)]
	for k: int in pts.size() - 1:
		Props._noshadow(Props.strut(b, c + (pts[k] as Vector3), c + (pts[k + 1] as Vector3), 0.012, "cream"))


static func _chalk(parent: Node3D, txt: String, pos: Vector3, size_px: int) -> Label3D:
	var l: Label3D = Label3D.new()
	l.text = txt
	l.font_size = size_px
	l.pixel_size = 0.0036
	l.modulate = Color(0.92, 0.9, 0.84, 0.9)
	l.position = pos
	SurfaceText.apply(l, SurfaceText.CHALK)
	parent.add_child(l)
	return l

## A row of pressed-steel crew lockers in 01. In 02 a glazed dispatch
## office looks across the flight line. Both are lit by the search cases.
static func _crew_room(g: Node3D, first: bool) -> void:
	if first:
		var end := Props.group(g, "Crew",Vector3(-83.23,0,18.19),90)
		Props.obox(end,Vector3(0,1.03,0),Vector3(3.24,2.06,0.59),"iron")
		for i in 6:
			var x := -1.34+i*0.536
			Props.obox(end,Vector3(x,1.06,0.303),Vector3(0.512,1.92,0.04),"enamel_green" if i%2 else "machine_green")
			Props.obox(end,Vector3(x,1.54,0.33),Vector3(0.27,0.1,0.02),"paint_cream")
			Props.stencil(end,Vector3(x,1.54,0.35),180,"%02d" % (11+i),20,Color("302622"),0.003)
			for j in 5:
				Props.obox(end,Vector3(x,1.69+j*0.049,0.33),Vector3(0.29,0.024,0.024),"char")
			Props.obox(end,Vector3(x+0.17,1.1,0.35),Vector3(0.05,0.22,0.06),"brass")
		Props.stencil(end,Vector3(0,2.47,-0.23),180,"CREW   /   01",54)
		Props.obox(end,Vector3(0,2.47,-0.32),Vector3(3.15,0.43,0.16),"beam")
		for i in 2:
			Props.sack(end,Vector3(-1.21+i*0.56,2.06,0),17*i,0.74)
		for x in [-82.5,-81.54]:
			_stripe(g,x,18.1,0.068,3.95,"paint_cream")
		return
	for row: Array in H2_SOLIDS:
		if not str(row[0]).begins_with("AfH2Office"):
			continue
		var size: Vector3 = row[2]
		var c: Vector3 = row[1]
		if row[0]=="AfH2OfficeN":
			Props.obox(g,c+Vector3.UP*0.61,Vector3(5.7,1.22,0.14),"fl_planks")
			Props.obox(g,c+Vector3.UP*2.56,Vector3(5.7,0.48,0.14),"machine_green")
			Props.obox(g,c+Vector3.UP*1.77,Vector3(5.67,1.10,0.025),"glass")
			for k in 9:
				Props.obox(g,c+Vector3(-2.8+0.70*k,1.77,0),Vector3(0.065,1.14,0.11),"iron")
			for y: float in [1.22,1.83,2.319]:
				Props.obox(g,c+Vector3.UP*y,Vector3(5.7,0.052,0.17),"iron")
		else:
			Props.obox(g,c+Vector3.UP*size.y/2,size,"furniture" if size.y<1 else "fl_planks")
	Props.obox(g,Vector3(-118.75,2.87,26.72),Vector3(5.92,0.14,3.83),"fl_corrugated")
	Props.obox(g,Vector3(-115.92,2.54,26.60),Vector3(0.16,0.52,2.03),"enamel_green")
	Props.stencil(g,Vector3(-115.82,2.54,26.60),-90,"DISPATCH",46)
	Props.stencil(g,Vector3(-118.70,2.55,24.75),0,"FLIGHT  DESK    /    02",45)
	for i in 5:
		Props.obox(g,Vector3(-120.4,0.91+i*0.029,25.26),Vector3(0.41,0.028,0.36),"paper_old",Vector3(0,i*8,0))
	_chart(g,Vector3(-119.3,1.62,28.57),0,1.82,1.03,1)
	Props.lantern(g,Vector3(-118.25,1.24,25.32),2.8)
	for x: float in [-114.95,-112.8,-110.65,-108.5]:
		_stripe(g,x,26.62,1.36,0.089,"paint_cream")
	Props.stencil(g,Vector3(-113.3,2.6,28.42),0,"EVAC   /   02",84)
