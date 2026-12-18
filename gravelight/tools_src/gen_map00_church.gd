class_name MapChurchGen
extends RefCounted
## T-411 (the owner, 2026-12-10: "add a church to the north of the INN, it will have a tunnel that goes to the Inn as
## well ... add the church with great detail to the north of the map"): Map 0 grows north. Two linked gates in
## the grounds' north fence lead to a walled churchyard (zone FRIEDHOF) by way of a forecourt and an east walk.
## In it stands a village church of the Bavarian kind, original in every part: a whitewashed
## rubble nave with a steep snow-laden roof, a west tower with an onion dome and lantern, a narrower chancel, stone
## buttresses and quoins, round-headed windows of leaded stained glass lit from inside, a south porch and a second doorway under
## the tower with linked oak doors on strap hinges (Door_Kirche and Door_KircheTower, zone KIRCHE). Inside: pews (some broken, some heaped into a barricade at the
## chancel step), a west organ loft on two columns, the pulpit, the altar and its painted reredos with candles, and
## an iron gate at the head of the crypt flight (Door_Krypta, zone KRYPTA). Below: a vaulted crypt on four columns with
## tombs and coffin niches, and in its south wall the mouth of the old smugglers' tunnel (zone SCHMUGGLERGANG): a
## brick barrel vault on timber props running 42 m south under the north field, with a store chamber halfway and a
## collapsed side niche, into the Old Cellar's barrel vault through a boarded door in its north wall (Door_Tunnel).
##
## gen_map00.gd calls this module from one hook per pass (geometry, dressing, gameplay) and the same small filters as
## the rocket site's and the airfield's (the fence's cut, the tree line's gap, the edge carve). No insignia, no text
## on any wall, no real church copied. Frame as gen_map00: +X east, +Z south, y up. Performance: no shadowed light;
## the dressing is baked into one mesh per material (bake_dressing).

const EDGE_LAYER: int = 1 << 10
const NAV_SOLID_H: float = 1.6
const CY: float = -3.2          # the crypt's and the tunnel's floor (gen_map00 CELLAR_Y: the Old Cellar's floor)
const VAULT_Y: float = -0.5     # the underside of the ground slab: the crypt's and the tunnel's ceiling collider

## Both fence gates open together. The forecourt and east path flank a spawn pocket.
const GATE: Vector3 = Vector3(15.0, 0.0, -30.0)
const EAST_GATE: Vector3 = Vector3(40.0, 0.0, -30.0)
const GATE_W: float = 4.0
const GATE_COST: int = 1250
const LANE: Rect2 = Rect2(9.0, -38.0, 12.0, 8.0)
const EAST_LANE: Rect2 = Rect2(37.0, -38.0, 6.0, 8.0)
const YARD: Rect2 = Rect2(-6.0, -58.0, 52.0, 20.0)
const ANNEX: Rect2 = Rect2(-10.0, -60.0, 60.0, 20.0)
## Trodden snow doubles as the clearance plan for graves. The front walk
## goes around both sides of the porch, meeting in front of the lychgate.
const WALKS: Array[Rect2] = [
	Rect2(-3.6, -56.0, 44.9, 2.5),
	Rect2(-3.6, -53.5, 2.5, 15.0),
	Rect2(38.7, -53.5, 2.6, 26.0),
	Rect2(-1.1, -40.6, 13.6, 2.1),
	Rect2(17.5, -40.6, 21.2, 2.1),
	Rect2(9.5, -38.5, 3.0, 3.5),
	Rect2(17.5, -38.5, 3.0, 3.5),
	Rect2(12.5, -37.0, 5.0, 2.0),
	Rect2(3.5, -53.5, 2.4, 3.8),
]
const POCKET_W: float = 3.0
const POCKET_D: float = 7.0
## The dead come over the churchyard wall (kind "edge"): [spawn point 4.5 m beyond the wall, side (2 west, 3 east)]. None
## over the north wall: the frozen stream runs there (LandscapeTerrain.STREAM).
const EDGE_SPAWNS: Array = [
	[Vector3(YARD.position.x - 4.5, 0, -44.5), 2],
	[Vector3(YARD.position.x - 4.5, 0, -55.5), 2],
	[Vector3(YARD.end.x + 4.5, 0, -44.5), 3],
	[Vector3(YARD.end.x + 4.5, 0, -52.0), 3],
]
## Graves the dead climb out of (kind "ground", round 4+).
const GROUND_SPAWNS: Array = [Vector3(5.2, 0, -56.2), Vector3(36.2, 0, -48.6)]
## The dead yew in the churchyard's north-east corner.
const YEW: Vector2 = Vector2(44.2, -56.7)

## The church: outer rects (x, z), wall tops. Walls are W thick.
const W: float = 0.6
const NAVE: Rect2 = Rect2(7.0, -52.2, 18.0, 10.8)      # inner x 7.6..24.4, z -51.6..-42.0
const NAVE_H: float = 8.0
const NAVE_RIDGE: float = 14.6
const TOWER: Rect2 = Rect2(1.8, -49.7, 5.8, 5.8)       # inner x 2.4..7.0, z -49.1..-44.5 (its east wall is the nave's west wall)
const TOWER_H: float = 20.0
const CHANCEL: Rect2 = Rect2(25.0, -50.0, 7.2, 6.4)    # inner x 24.4..31.6, z -49.4..-44.2
const CHANCEL_H: float = 7.0
const CHANCEL_RIDGE: float = 11.0
const CHANCEL_Y: float = 0.3                           # the chancel's raised floor (one 0.15 step in the nave, one in the arch)
const AXIS_Z: float = -46.8
## The south porch and its door (the bought one) in the nave's south wall.
const PORCH: Rect2 = Rect2(13.2, -41.4, 3.6, 2.0)
const DOOR_X: Vector2 = Vector2(13.8, 16.2)
const TOWER_DOOR_X: Vector2 = Vector2(3.5, 5.9)
const DOOR_H: float = 2.6
## The three low windows the dead climb in by (Barricade): [id, origin, inward yaw, how far out their spawn stands].
const WINDOWS: Array = [
	["W_KIR_S", Vector3(21.5, 0, -41.85), 180.0, 2.8],
	["W_KIR_N", Vector3(10.0, 0, -51.75), 0.0, 3.5],
	["W_KIR_TURM", Vector3(2.25, 0, AXIS_Z), 90.0, 3.5],
]
const WIN_SILL: float = 0.9
const WIN_TOP: float = 2.2
## The tall round-headed stained-glass windows (drawn on the solid walls): [centre x or z, wall, sill, head].
const GLASS_S: Array = [10.3, 18.6]            # nave south wall, x
const GLASS_N: Array = [12.0, 16.0, 21.6]      # nave north wall, x
const GLASS_SILL: float = 3.0
const GLASS_TOP: float = 6.0
## The crypt flight: its well in the nave's north aisle, head at x 13 (floor), foot at x 19 (the crypt's floor).
const STAIR: Rect2 = Rect2(13.0, -51.6, 6.0, 2.0)
## The crypt (inner), its columns, the founder's tomb under the altar.
const Shafts := preload("res://gravelight/world/deep_shafts.gd")
const CRYPT: Rect2 = Rect2(19.0, -51.6, 11.4, 9.6)
const CRYPT_COLS: Array = [Vector2(23.4, -49.0), Vector2(23.4, -44.6), Vector2(26.6, -49.0), Vector2(26.6, -44.6)]
const TOMB: Rect2 = Rect2(28.9, -48.0, 1.4, 2.4)
## The tunnel: its inner x span (south from the crypt to the Old Cellar's north wall at z 0), the store chamber
## halfway and the collapsed niche off its west side.
const TUN_X: Vector2 = Vector2(20.6, 22.8)
const CHAMBER: Rect2 = Rect2(18.7, -20.0, 6.0, 6.0)
const NICHE: Rect2 = Rect2(16.3, -18.2, 2.4, 2.4)
const NICHE_RUBBLE_X: float = 17.4                     # the fall fills the niche west of this
const TUN_DOOR_COST: int = 1500
## The doorway gen_map00 cuts into the Old Cellar's north wall (OCN, z 0) for the tunnel: its x span and height.
const TUN_DOOR_X: Vector2 = Vector2(20.7, 22.7)
const TUN_DOOR_H: float = 2.4
## The porch's side walls' height (its roof sits on them; the door's price is painted between the door and the roof).
const PORCH_H: float = 3.7
## The altar rail across the chancel step and its open middle.
const RAIL_X: float = 24.95
const RAIL_GAP: float = 1.4
## A cross aisle faces the porch. Leave turning room at both ends of the nave.
const PEW_ROWS: Array = [11.6, 12.9, 16.6, 17.9, 19.2, 20.5]
const PEW_N: Vector2 = Vector2(-49.15, -48.1)
const PEW_S: Vector2 = Vector2(-45.5, -44.0)
const PEW_BROKEN: Array = [[17.9, 1], [20.5, 0]]
const BARRICADE: Rect2 = Rect2(22.2, -44.85, 1.2, 1.8)
const LOFT_COLS: Array = [Vector2(10.5, -48.25), Vector2(10.5, -45.35)]
const LOFT_X: float = 10.75
const LOFT_Y: float = 4.2
const LADDER_Z := -43.1
const LOFT_GAP := 0.62
const FONT: Vector2 = Vector2(8.7, -50.6)
const PULPIT: Vector2 = Vector2(23.2, -50.75)
const ALTAR: Rect2 = Rect2(30.0, -48.0, 1.2, 2.4)
## Buttresses: [centre x or z, side]. South / north on the nave, then the chancel's and the tower's diagonal corners.
const BUTT_S: Array = [8.4, 12.3, 17.15, 24.1]
const BUTT_N: Array = [8.0, 14.0, 18.0, 23.6]

## The machine's spot (a gen_map00 PERK_SPOTS row): the chancel's north wall, facing south across it, beside the
## altar. Its node is PerkSpot_Church (another worker pins a tonic to it in perk_layout.json "fixed").
const PERK_SPOT: Array = ["Church", "KIRCHE", Vector3(27.2, CHANCEL_Y, -48.7), 180.0, {"flush": 1}]
## Where the chalk of a wall-buy fits in the tunnel: the store chamber's east wall, chest height, facing west
## (gen_map00 BUYS' format: position on the wall face, yaw so local -Z faces the walk). Kept clear by the dressing.
const WALL_SPOT: Array = [Vector3(CHAMBER.end.x - 0.04, CY + 1.5, -17.0), 90.0]

## Lamps: [name, position, colour, energy, range, flicker]. No shadows anywhere. "Out" names: gen_map00's outdoor tuning.
const WALL_LAMPS: Array[Vector2] = [Vector2(-5.95, -40.5), Vector2(4.7, -57.95), Vector2(28, -57.95), Vector2(43.65, -38.0)]
const LAMPS: Array = [
	["OutKirchGateLamp", Vector3(14.5, 2.15, -29.2), Color(1.0, 0.68, 0.36), 2.7, 8.0, 0.1],
	["OutKirchEastGate", Vector3(39.5, 2.15, -29.2), Color(1.0, 0.68, 0.36), 2.7, 8.0, 0.1],
	["OutKirchLychLamp", Vector3(15.0, 2.35, -38.0), Color(1.0, 0.66, 0.36), 2.0, 8.5, 0.12],
	["OutKirchPorchLamp", Vector3(14.9, 1.95, -40.2), Color(1.0, 0.74, 0.45), 3.6, 6.0, 0.1],
	["OutKirchTowerDoor", Vector3(4.7, 2.48, -51.25), Color(1.0, 0.72, 0.42), 4.5, 9.0, 0.08],
	["OutKirchMoonFill", Vector3(17.0, 5.3, -55.0), Color(0.5, 0.64, 1.0), 3.45, 18.0, 0.0],
	["OutKirchGlassGlow", Vector3(15.0, 5.9, -39.6), Color(1.0, 0.53, 0.25), 2.8, 8.0, 0.0],
	["OutKirchEastGlass", Vector3(33.95, 3.9, -47), Color(0.54, 0.71, 1.0), 2.1, 9.0, 0.0],
	["OutKirchClock", Vector3(4.7, 11.2, -42.45), Color(1.0, 0.62, 0.32), 2.0, 7.5, 0.0],
	["KirchAltarLamp", Vector3(29.35, 2.75, AXIS_Z), Color(1.0, 0.69, 0.36), 3.2, 6.0, 0.08],
	["KirchNaveLamp1", Vector3(12.8, 3.75, AXIS_Z), Color(1.0, 0.74, 0.46), 4.0, 7.2, 0.07],
	["KirchNaveLamp2", Vector3(19.6, 3.75, AXIS_Z), Color(1.0, 0.74, 0.46), 4.0, 7.2, 0.07],
	["KirchTowerLamp", Vector3(4.7, 2.85, AXIS_Z), Color(1.0, 0.71, 0.41), 2.1, 5.2, 0.09],
	["KirchCryptLantern", Vector3(12.15, 2.35, -51.25), Color(1.0, 0.60, 0.28), 1.85, 4.4, 0.09],
	["KirchCrossing", Vector3(15.0, 2.8, -43.4), Color(0.56, 0.73, 1.0), 1.65, 4.8, 0.0],
	["KirchLoft", Vector3(10.75, 5.8, AXIS_Z), Color(0.57, 0.69, 1.0), 2.2, 5.5, 0.0],
	["KirchSconces", Vector3(27.2, 2.45, -44.95), Color(1.0, 0.64, 0.34), 1.6, 4.6, 0.06],
	["KirchVotives", Vector3(24.0, 1.05, -45.2), Color(1.0, 0.53, 0.2), 1.1, 3.3, 0.1],
	["KirchStairs", Vector3(16.9, 0.05, -50.7), Color(0.50, 0.69, 1.0), 0.85, 3.8, 0.0],
	# the crypt's lanterns (2026-12-13: up from 0.9 and a third by the north wall; the vault read black at night)
	["KryptaLamp1", Vector3(20.6, CY + 2.15, -48.4), Color(1.0, 0.68, 0.4), 2.0, 7.0, 0.14],
	["KryptaLamp2", Vector3(27.9, CY + 2.15, -44.2), Color(1.0, 0.68, 0.4), 2.0, 7.0, 0.14],
	["KryptaLamp3", Vector3(25.0, CY + 2.15, -50.6), Color(1.0, 0.66, 0.38), 1.6, 6.0, 0.14],
	["GangLamp1", Vector3(21.7, CY + 2.05, -6.0), Color(1.0, 0.66, 0.38), 0.8, 7.0, 0.16],
	["GangLamp2", Vector3(21.0, CY + 2.15, -17.6), Color(1.0, 0.66, 0.38), 1.0, 7.5, 0.16],
	["GangLamp3", Vector3(21.7, CY + 2.05, -27.5), Color(1.0, 0.66, 0.38), 0.8, 7.0, 0.16],
	["GangLamp4", Vector3(21.7, CY + 2.05, -37.0), Color(1.0, 0.66, 0.38), 0.8, 7.0, 0.16],
]


# ================================================================== filters gen_map00 applies

## Leave an extra 15 cm on either side so the fence ends stay out of both gate openings.
static func fence_cuts() -> Array[Rect2]:
	var cuts: Array[Rect2] = []
	for gate: Vector3 in [GATE, EAST_GATE]:
		cuts.append(Rect2(gate.x - GATE_W * 0.5 - 0.15, gate.z - 1.0, GATE_W + 0.3, 2.0))
	return cuts


## Where the grounds' tree line leaves a gap (gen_map00._tree_line): the lane and the churchyard with its wall.
static func tree_gaps() -> Array[Rect2]:
	# (and over the tunnel's run between the fence and the churchyard: a spruce there hangs its low boughs through the vault)
	return [LANE.grow(1.2), EAST_LANE.grow(1.2), YARD.grow(1.4), Rect2(TUN_X.x - 2.6, -37.5, TUN_X.y - TUN_X.x + 5.2, 9.0)]


static func in_tree_gap(p: Vector2) -> bool:
	for r: Rect2 in tree_gaps():
		if r.has_point(p):
			return true
	return false


static func _pocket(p: Vector3, side: int) -> Rect2:
	match side:
		0: return Rect2(p.x - POCKET_W * 0.5, p.z + 4.5 - POCKET_D, POCKET_W, POCKET_D)
		1: return Rect2(p.x - POCKET_W * 0.5, p.z - 4.5, POCKET_W, POCKET_D)
		2: return Rect2(p.x + 4.5 - POCKET_D, p.z - POCKET_W * 0.5, POCKET_D, POCKET_W)
		_: return Rect2(p.x - 4.5, p.z - POCKET_W * 0.5, POCKET_D, POCKET_W)


static func pockets() -> Array[Rect2]:
	var out: Array[Rect2] = []
	for row: Array in EDGE_SPAWNS:
		out.append(_pocket(row[0], int(row[1])))
	return out


## Everything the bake must keep walkable north of the old edge: the lane, the churchyard and their pockets.
static func keep_rects() -> Array[Rect2]:
	var out: Array[Rect2] = [LANE, EAST_LANE, YARD]
	out.append_array(pockets())
	return out


## The grounds' bake-only carve (gen_map00._carve_beyond_edge) with the new play space cut out of it. (The carve
## reaches y -1 .. 7, so the crypt and the tunnel under it are never touched.)
static func trim_carve(rects: Array[Rect2]) -> Array[Rect2]:
	var cur: Array[Rect2] = rects
	for k: Rect2 in keep_rects():
		var nxt: Array[Rect2] = []
		for r: Rect2 in cur:
			nxt.append_array(MapRocketGen.subtract(r, k))
		cur = nxt
	return cur


## The new edge walls as [from, to, outward] before the pocket cuts.
static func edge_walls() -> Array:
	var l: Rect2 = LANE
	var y: Rect2 = YARD
	return [
		[Vector2(l.position.x, y.end.y), Vector2(l.position.x, l.end.y), Vector2(-1, 0)],
		[Vector2(l.end.x, y.end.y), Vector2(l.end.x, l.end.y), Vector2(1, 0)],
		[Vector2(y.position.x, y.end.y), Vector2(l.position.x, y.end.y), Vector2(0, 1)],
		[Vector2(l.end.x, y.end.y), Vector2(EAST_LANE.position.x, y.end.y), Vector2(0, 1)],
		[EAST_LANE.position, Vector2(EAST_LANE.position.x, EAST_LANE.end.y), Vector2(-1, 0)],
		[Vector2(EAST_LANE.end.x, y.end.y), EAST_LANE.end, Vector2(1, 0)],
		[Vector2(EAST_LANE.end.x, y.end.y), y.end, Vector2(0, 1)],
		[Vector2(y.position.x, y.position.y), Vector2(y.end.x, y.position.y), Vector2(0, -1)],
		[Vector2(y.position.x, y.position.y), Vector2(y.position.x, y.end.y), Vector2(-1, 0)],
		[Vector2(y.end.x, y.position.y), Vector2(y.end.x, y.end.y), Vector2(1, 0)],
	]


## The walls cut at the pockets, and the gap fillers (the wall's own run across each pocket, outside the bake).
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


## True when (x, z) is inside the new play space above ground (the lane, the churchyard; not the pockets).
static func in_site(p: Vector3, margin: float = 0.0) -> bool:
	var xz: Vector2 = Vector2(p.x, p.z)
	return LANE.grow(-margin).has_point(xz) or EAST_LANE.grow(-margin).has_point(xz) or YARD.grow(-margin).has_point(xz)


# ================================================================== geometry (colliders: the navmesh's source)

static func _box(g: Object, name_: String, a: Vector3, b: Vector3, key: String, visible: bool = true) -> Node3D:
	return g.call("box", g.get("geo"), name_, a, b, key, true, visible)


## A wall along x between z0 and z1 (its thickness), x0..x1, y0..y1, with openings [[xa, xb, ya, yb], ...].
static func _wall_x(g: Object, name_: String, z0: float, z1: float, x0: float, x1: float, y0: float, y1: float, openings: Array, key: String, visible: bool = true) -> void:
	openings.sort_custom(func(p: Array, q: Array) -> bool: return float(p[0]) < float(q[0]))
	var cur: float = x0
	var i: int = 0
	for o: Array in openings:
		_box(g, "%s_%d" % [name_, i], Vector3(cur, y0, z0), Vector3(float(o[0]), y1, z1), key, visible)
		_box(g, "%s_%db" % [name_, i], Vector3(float(o[0]), y0, z0), Vector3(float(o[1]), float(o[2]), z1), key, visible)
		_box(g, "%s_%dt" % [name_, i], Vector3(float(o[0]), float(o[3]), z0), Vector3(float(o[1]), y1, z1), key, visible)
		cur = float(o[1])
		i += 1
	_box(g, "%s_end" % name_, Vector3(cur, y0, z0), Vector3(x1, y1, z1), key, visible)


static func _wall_z(g: Object, name_: String, x0: float, x1: float, z0: float, z1: float, y0: float, y1: float, openings: Array, key: String, visible: bool = true) -> void:
	openings.sort_custom(func(p: Array, q: Array) -> bool: return float(p[0]) < float(q[0]))
	var cur: float = z0
	var i: int = 0
	for o: Array in openings:
		_box(g, "%s_%d" % [name_, i], Vector3(x0, y0, cur), Vector3(x1, y1, float(o[0])), key, visible)
		_box(g, "%s_%db" % [name_, i], Vector3(x0, y0, float(o[0])), Vector3(x1, float(o[2]), float(o[1])), key, visible)
		_box(g, "%s_%dt" % [name_, i], Vector3(x0, float(o[3]), float(o[0])), Vector3(x1, y1, float(o[1])), key, visible)
		cur = float(o[1])
		i += 1
	_box(g, "%s_end" % name_, Vector3(x0, y0, cur), Vector3(x1, y1, z1), key, visible)


## A box collider turned about the x or z axis (the roofs): centre, size, rotation in degrees.
static func _tilted(g: Object, name_: String, c: Vector3, sz: Vector3, rot_deg: Vector3) -> void:
	var body: StaticBody3D = StaticBody3D.new()
	body.name = name_
	body.collision_layer = 1
	body.collision_mask = 0
	body.transform = Transform3D(Basis.from_euler(rot_deg * (PI / 180.0)), c)
	body.set_meta("no_mantle", true)
	body.set_meta("decal_persist", false)
	var cs: CollisionShape3D = CollisionShape3D.new()
	var shape: BoxShape3D = BoxShape3D.new()
	shape.size = sz
	cs.shape = shape
	body.add_child(cs)
	(g.get("geo") as Node3D).add_child(body)


## Called from gen_map00.build_grounds: the ground north of the old slab, the edge walls and their gates, the church,
## the crypt and the tunnel.
static func build_geometry(g: Object) -> void:
	var root: Node3D = g.get("map_root")
	# the ground north of the old slab (z -40): the churchyard minus the crypt flight's well, and each pocket beyond it
	var ground: Array[Rect2] = [Rect2(YARD.position.x - 0.5, YARD.position.y - 0.5, YARD.size.x + 1.0, -40.0 - (YARD.position.y - 0.5))]
	var cut: Array[Rect2] = []
	for r: Rect2 in ground:
		cut.append_array(MapRocketGen.subtract(r, STAIR))
	for r2: Rect2 in cut:
		var gb: Node3D = _box(g, "GroundKirchhof", Vector3(r2.position.x, -0.5, r2.position.y), Vector3(r2.end.x, 0.0, r2.end.y), "snow", false)
		gb.set_meta("surface", "snow")
	for pr: Rect2 in pockets():
		var rr: Rect2 = pr.grow(0.3)
		if rr.end.y > -40.0:
			rr = Rect2(rr.position.x, rr.position.y, rr.size.x, -40.0 - rr.position.y)
		_box(g, "GroundKirchPocket", Vector3(rr.position.x, -0.5, rr.position.y), Vector3(rr.end.x, 0.0, rr.end.y), "snow", false)
	# the edge walls (bodies collide, shots pass; the bake reads them) and the pocket gates under the map root
	var gates: Node3D = root.get_node_or_null("EdgeGates") as Node3D
	if gates == null:
		gates = Node3D.new()
		gates.name = "EdgeGates"
		root.add_child(gates)
	var cw: Dictionary = cut_walls()
	for w: Array in cw["walls"]:
		_edge_box(g, g.get("geo"), "KirchEdge", w[0], w[1], w[2], 6.0)
	for w2: Array in cw["gaps"]:
		_edge_box(g, gates, "KirchEdgeGate", w2[0], w2[1], w2[2], 6.0)
	_church_shell(g)
	_church_inside(g)
	_crypt_shell(g)
	_tunnel_shell(g)
	# the churchyard's solids: headstones (thin: they shape the navmesh into lanes between the rows), the dead yew
	for gs: Array in graves():
		var p: Vector3 = gs[0]
		var hb: Node3D = _box(g, "Headstone", p + Vector3(-0.09, 0, -0.32), p + Vector3(0.09, 0.95, 0.32), "stone", false)
		hb.set_meta("no_mantle", true)
	_box(g, "KirchYew", Vector3(YEW.x - 0.3, 0, YEW.y - 0.3), Vector3(YEW.x + 0.3, NAV_SOLID_H, YEW.y + 0.3), "beam", false).set_meta("no_mantle", true)
	_box(g, "LychPost", Vector3(12.7, 0, -38.95), Vector3(13.1, 2.65, -37.05), "beam", false).set_meta("no_mantle", true)
	_box(g, "LychPost", Vector3(16.9, 0, -38.95), Vector3(17.3, 2.65, -37.05), "beam", false).set_meta("no_mantle", true)


## The church's walls, porch, buttresses, roofs and the tower's cap.
static func _church_shell(g: Object) -> void:
	var n: Rect2 = NAVE
	var wk: String = "plaster_upper"
	var win: Array = [WIN_SILL, WIN_TOP]
	# nave: south (door, window), north (window), west (the tower arch), east (the chancel arch)
	_wall_x(g, "KirNaveS", n.end.y - W, n.end.y, n.position.x, n.end.x, 0.0, NAVE_H,
		[[DOOR_X.x, DOOR_X.y, 0.0, DOOR_H], [20.7, 22.3] + win], wk)
	_wall_x(g, "KirNaveN", n.position.y, n.position.y + W, n.position.x, n.end.x, 0.0, NAVE_H, [[9.2, 10.8] + win], wk)
	_wall_z(g, "KirNaveW", n.position.x, n.position.x + W, n.position.y + W, n.end.y - W, 0.0, NAVE_H, [[-48.0, -45.6, 0.0, 3.4]], wk)
	_wall_z(g, "KirNaveE", n.end.x - W, n.end.x, n.position.y + W, n.end.y - W, 0.0, NAVE_H, [[-49.0, -44.6, 0.0, 6.0]], wk)
	# the nave's ceiling (the barrel vault is drawn under it) and the roof's two slopes
	var half: float = n.size.y * 0.5 + 0.45
	var rise: float = NAVE_RIDGE - NAVE_H
	var slope: float = rad_to_deg(atan2(rise, half))
	var slant: float = sqrt(rise * rise + half * half)
	for s: float in [-1.0, 1.0]:
		var c: Vector3 = Vector3(n.get_center().x - 0.2, NAVE_H + rise * 0.5 + 0.12, AXIS_Z + s * half * 0.5)
		_tilted(g, "KirNaveRoof", c, Vector3(n.size.x + 0.6, 0.25, slant), Vector3(s * slope, 0, 0))
	# tower: west (the low window), north, south, its east wall above the nave's, the cap under the dome
	var t: Rect2 = TOWER
	_wall_z(g, "KirTowerW", t.position.x, t.position.x + W, t.position.y, t.end.y, 0.0, TOWER_H, [[-47.6, -46.0] + win], wk)
	_wall_x(g, "KirTowerN", t.position.y, t.position.y + W, t.position.x + W, n.position.x, 0.0, TOWER_H,
		[[TOWER_DOOR_X.x, TOWER_DOOR_X.y, 0.0, DOOR_H]], wk)
	_wall_x(g, "KirTowerS", t.end.y - W, t.end.y, t.position.x + W, n.position.x, 0.0, TOWER_H, [], wk)
	_box(g, "KirTowerE", Vector3(n.position.x, NAVE_H, t.position.y), Vector3(t.end.x, TOWER_H, t.end.y), wk)
	# chancel: north, south, east; ceiling and roof
	var ch: Rect2 = CHANCEL
	_wall_x(g, "KirChorN", ch.position.y, ch.position.y + W, ch.position.x, ch.end.x, 0.0, CHANCEL_H, [], wk)
	_wall_x(g, "KirChorS", ch.end.y - W, ch.end.y, ch.position.x, ch.end.x, 0.0, CHANCEL_H, [], wk)
	_wall_z(g, "KirChorE", ch.end.x - W, ch.end.x, ch.position.y + W, ch.end.y - W, 0.0, CHANCEL_H, [], wk)
	var chalf: float = ch.size.y * 0.5 + 0.4
	var crise: float = CHANCEL_RIDGE - CHANCEL_H
	var cslope: float = rad_to_deg(atan2(crise, chalf))
	var cslant: float = sqrt(crise * crise + chalf * chalf)
	for s2: float in [-1.0, 1.0]:
		var c2: Vector3 = Vector3(ch.get_center().x + 0.2, CHANCEL_H + crise * 0.5 + 0.12, AXIS_Z + s2 * chalf * 0.5)
		_tilted(g, "KirChorRoof", c2, Vector3(ch.size.x + 0.4, 0.25, cslant), Vector3(s2 * cslope, 0, 0))
	# the porch's side walls (its roof is drawn; nothing stands on it)
	var p: Rect2 = PORCH
	_box(g, "KirPorchW", Vector3(p.position.x, 0, p.position.y), Vector3(p.position.x + 0.35, PORCH_H, p.end.y), wk)
	_box(g, "KirPorchE", Vector3(p.end.x - 0.35, 0, p.position.y), Vector3(p.end.x, PORCH_H, p.end.y), wk)
	# buttresses (stone, stepped; the collider is the foot's full depth)
	for bx: float in BUTT_S:
		_box(g, "KirButtress", Vector3(bx - 0.35, 0, n.end.y), Vector3(bx + 0.35, 4.6, n.end.y + 0.8), "stone", false).set_meta("no_mantle", true)
	for bx2: float in BUTT_N:
		_box(g, "KirButtress", Vector3(bx2 - 0.35, 0, n.position.y - 0.8), Vector3(bx2 + 0.35, 4.6, n.position.y), "stone", false).set_meta("no_mantle", true)
	for corner: Vector2 in [Vector2(ch.end.x, ch.position.y), Vector2(ch.end.x, ch.end.y)]:
		var out: Vector2 = Vector2(0.45, -0.45 if corner.y < AXIS_Z else 0.45)
		g.call("_solid", "KirButtressD", Vector3(corner.x + out.x, 0, corner.y + out.y), Vector3(0.7, 4.0, 0.9), 45.0 if corner.y < AXIS_Z else -45.0)
	for corner2: Vector2 in [Vector2(t.position.x, t.position.y), Vector2(t.position.x, t.end.y)]:
		var out2: Vector2 = Vector2(-0.45, -0.45 if corner2.y < AXIS_Z else 0.45)
		g.call("_solid", "KirButtressD", Vector3(corner2.x + out2.x, 0, corner2.y + out2.y), Vector3(0.75, 5.0, 0.95), -45.0 if corner2.y < AXIS_Z else 45.0)


## Inside the church: the crypt flight and its parapet, the chancel's floor and step, pews, the barricade, the loft's
## columns, the font, the pulpit's foot, the altar.
static func _church_inside(g: Object) -> void:
	var st: Rect2 = STAIR
	g.call("ramp_x", "KryptaStairs", st.position.y, st.end.y, st.end.x, st.position.x, CY, 0.0)
	_box(g, "KryptaWellN", Vector3(st.position.x, CY - 0.5, NAVE.position.y), Vector3(st.end.x, 0.0, st.position.y), "cellar_stone")
	_box(g, "KryptaWellS", Vector3(st.position.x, CY - 0.5, st.end.y), Vector3(st.end.x, 0.95, st.end.y + 0.3), "cellar_stone")
	# the wrought-iron screen on the parapet (drawn by _dress_nave): nobody vaults past the crypt's gate
	_box(g, "KryptaScreen", Vector3(st.position.x, 0.95, st.end.y + 0.1), Vector3(st.end.x, 2.6, st.end.y + 0.2), "iron", false).set_meta("no_mantle", true)
	# The well's east end: the flight's foot runs on under the nave floor into the crypt, so the floor stops at x 19 with
	# a 3 m drop. Without a parapet there a player walked round the screen from the north aisle and dropped past the
	# bought gate (the owner, 2026-12-13: "the crypt door ... the player can bypass it"). The same parapet and screen
	# as the south side close it; the corner post meets the south screen.
	_box(g, "KryptaWellE", Vector3(st.end.x, 0.0, st.position.y), Vector3(st.end.x + 0.3, 0.95, st.end.y + 0.3), "cellar_stone")
	_box(g, "KryptaScreenE", Vector3(st.end.x + 0.1, 0.95, st.position.y), Vector3(st.end.x + 0.2, 2.6, st.end.y + 0.2), "iron", false).set_meta("no_mantle", true)
	# the chancel: its raised floor through the arch, one step down into the nave
	_chancel_tread(g, "KirChorFloor", Vector3(NAVE.end.x - W, 0.0, CHANCEL.position.y + W), Vector3(CHANCEL.end.x - W, CHANCEL_Y, CHANCEL.end.y - W))
	_chancel_tread(g, "KirChorStep", Vector3(NAVE.end.x - W - 0.8, 0.0, -49.0), Vector3(NAVE.end.x - W, CHANCEL_Y * 0.5, -44.6))
	# pews: one collider per row and block (back and seat), the tipped ones low
	for px: float in PEW_ROWS:
		for blk: int in 2:
			var zr: Vector2 = PEW_N if blk == 0 else PEW_S
			var h: float = 0.55 if _pew_listed(PEW_BROKEN, px, blk) else 0.95
			_box(g, "Pew", Vector3(px, 0, zr.x), Vector3(px + 0.5, h, zr.y), "furniture", false)
	g.call("_solid", "KirBarricade", Vector3(BARRICADE.get_center().x, 0, BARRICADE.get_center().y), Vector3(BARRICADE.size.x, 1.15, BARRICADE.size.y), 0.0)
	# Walkable choir gallery. Keep the south aisle and the rungs clear of the pews.
	_box(g, "KirLoftDeck", Vector3(NAVE.position.x + W, LOFT_Y - 0.2, NAVE.position.y + W),
			Vector3(LOFT_X, LOFT_Y, NAVE.end.y - W), "floorboards", false).set_meta("surface", "wood")
	_box(g, "KirOrganCase", Vector3(7.6, LOFT_Y, AXIS_Z - 2.0), Vector3(8.6, LOFT_Y + 3.0, AXIS_Z + 2.0),
			"furniture", false).set_meta("no_mantle", true)
	for span: Vector2 in _loft_rails():
		_box(g, "KirBalustrade", Vector3(LOFT_X - 0.08, LOFT_Y, span.x),
				Vector3(LOFT_X + 0.1, LOFT_Y + 1.05, span.y), "furniture", false).set_meta("no_mantle", true)
	for lc: Vector2 in LOFT_COLS:
		_box(g, "KirLoftColumn", Vector3(lc.x - 0.2, 0, lc.y - 0.2), Vector3(lc.x + 0.2, LOFT_Y, lc.y + 0.2), "stucco_trim", false).set_meta("no_mantle", true)
	_box(g, "KirFont", Vector3(FONT.x - 0.42, 0, FONT.y - 0.42), Vector3(FONT.x + 0.42, 1.0, FONT.y + 0.42), "stone", false)
	_box(g, "KirPulpitStair", Vector3(PULPIT.x - 2.4, 0, NAVE.position.y + W), Vector3(PULPIT.x - 0.4, NAV_SOLID_H, NAVE.position.y + W + 0.6), "furniture", false).set_meta("no_mantle", true)
	for seg: Vector2 in [Vector2(CHANCEL.position.y + W, AXIS_Z - RAIL_GAP), Vector2(AXIS_Z + RAIL_GAP, CHANCEL.end.y - W)]:
		_box(g, "KirAltarRail", Vector3(RAIL_X - 0.08, CHANCEL_Y, seg.x), Vector3(RAIL_X + 0.08, CHANCEL_Y + 0.92, seg.y), "furniture", false).set_meta("no_mantle", true)
	_box(g, "KirPulpitFoot", Vector3(PULPIT.x - 0.4, 0, PULPIT.y - 0.4), Vector3(PULPIT.x + 0.4, NAV_SOLID_H, PULPIT.y + 0.4), "stone", false).set_meta("no_mantle", true)
	_box(g, "KirAltar", Vector3(ALTAR.position.x, CHANCEL_Y, ALTAR.position.y), Vector3(ALTAR.end.x, CHANCEL_Y + 1.0, ALTAR.end.y), "stone", false)
	_box(g, "KirReredos", Vector3(ALTAR.end.x + 0.05, CHANCEL_Y, -48.6), Vector3(CHANCEL.end.x - W, 4.6, -45.0), "furniture", false).set_meta("no_mantle", true)


## Both stone risers face west into the aisle. Keep the squared stone art,
## but slope the approach so capsules can follow the existing walk uphill.
static func _chancel_tread(g: Object, id: String, a: Vector3, b: Vector3) -> void:
	var tread := _box(g, id, a, b, "cellar_floor")
	tread.set_meta("surface", "stone")
	var cs := tread.find_children("*", "CollisionShape3D", false, false)[0] as CollisionShape3D
	var half := (cs.shape as BoxShape3D).size * 0.5
	var hull := ConvexPolygonShape3D.new()
	var points := PackedVector3Array()
	# 0.38 m run per 0.15 m rise, including the part under the lower step.
	var run := (b.y - a.y) * 0.38 / 0.15
	for z: float in [-half.z, half.z]:
		points.append(Vector3(-half.x - run, -half.y, z))
		points.append(Vector3(half.x, -half.y, z))
		points.append(Vector3(half.x, half.y, z))
		points.append(Vector3(-half.x, half.y, z))
	hull.points = points
	cs.shape = hull


static func _pew_listed(list: Array, px: float, blk: int) -> bool:
	for e: Array in list:
		if is_equal_approx(float(e[0]), px) and int(e[1]) == blk:
			return true
	return false


## The crypt: floor, walls (the flight comes in at its north-west, the tunnel leaves from its south wall), columns, tombs.
static func _crypt_shell(g: Object) -> void:
	var c: Rect2 = CRYPT
	var k: String = "cellar_stone"
	var lower := Vector3(c.position.x - W, CY - 0.5, c.position.y - W)
	var upper := Vector3(c.end.x + W, CY, c.end.y + W)
	_box(g,"KryptaFloor",lower,upper,"cellar_floor",false).set_meta("surface","stone")
	Shafts.surround(g.get("geo"),lower,upper,Shafts.OSSUARY,"cellar_floor")
	_wall_x(g, "KryptaN", c.position.y - W, c.position.y, c.position.x, c.end.x + W, CY, VAULT_Y, [], k)
	_wall_x(g, "KryptaS", c.end.y, c.end.y + W, c.position.x - W, c.end.x + W, CY, VAULT_Y, [[TUN_X.x, TUN_X.y, CY, CY + 2.4]], k)
	_wall_z(g, "KryptaE", c.end.x, c.end.x + W, c.position.y, c.end.y, CY, VAULT_Y, [], k)
	_wall_z(g, "KryptaW", c.position.x - W, c.position.x, STAIR.end.y, c.end.y, CY, VAULT_Y, [], k)
	for cc: Vector2 in CRYPT_COLS:
		_box(g, "KryptaColumn", Vector3(cc.x - 0.3, CY, cc.y - 0.3), Vector3(cc.x + 0.3, VAULT_Y, cc.y + 0.3), k)
	_box(g, "KryptaTomb", Vector3(TOMB.position.x, CY, TOMB.position.y), Vector3(TOMB.end.x, CY + 1.0, TOMB.end.y), "stone", false)
	# the coffin shelves along the east wall's north half and the south wall's east half (low: you see over them)
	_box(g, "KryptaShelfE", Vector3(c.end.x - 0.7, CY, c.position.y), Vector3(c.end.x, CY + 1.2, -49.2), "stone", false).set_meta("no_mantle", true)
	_box(g, "KryptaShelfS", Vector3(25.2, CY, c.end.y - 0.7), Vector3(c.end.x, CY + 1.2, c.end.y), "stone", false).set_meta("no_mantle", true)


## The tunnel: the north run from the crypt to the store chamber, the chamber and its collapsed niche, the south run
## to the Old Cellar's north wall (gen_map00 cuts the doorway into OCN; Door_Tunnel fills it).
static func _tunnel_shell(g: Object) -> void:
	var k: String = "brick_cellar"
	var t0: float = TUN_X.x
	var t1: float = TUN_X.y
	var ch: Rect2 = CHAMBER
	var nz: float = CRYPT.end.y + W   # the crypt's south wall's outer face
	# north run
	_box(g, "GangFloorN", Vector3(t0 - 0.3, CY - 0.5, nz - 0.05), Vector3(t1 + 0.3, CY, ch.position.y), "cellar_floor").set_meta("surface", "stone")
	_box(g, "GangWallNW", Vector3(t0 - 0.3, CY, nz), Vector3(t0, VAULT_Y, ch.position.y - 0.3), k)
	_box(g, "GangWallNE", Vector3(t1, CY, nz), Vector3(t1 + 0.3, VAULT_Y, ch.position.y - 0.3), k)
	# the chamber
	_box(g, "GangChamberFloor", Vector3(ch.position.x - 0.3, CY - 0.5, ch.position.y - 0.3), Vector3(ch.end.x + 0.3, CY, ch.end.y + 0.3), "cellar_floor").set_meta("surface", "stone")
	for zz: Vector2 in [Vector2(ch.position.y - 0.3, ch.position.y), Vector2(ch.end.y, ch.end.y + 0.3)]:
		_box(g, "GangChamberEnd", Vector3(ch.position.x - 0.3, CY, zz.x), Vector3(t0, VAULT_Y, zz.y), k)
		_box(g, "GangChamberEnd", Vector3(t1, CY, zz.x), Vector3(ch.end.x + 0.3, VAULT_Y, zz.y), k)
	_wall_z(g, "GangChamberW", ch.position.x - 0.3, ch.position.x, ch.position.y, ch.end.y, CY, VAULT_Y, [[NICHE.position.y, NICHE.end.y, CY, CY + 2.2]], k)
	_wall_z(g, "GangChamberE", ch.end.x, ch.end.x + 0.3, ch.position.y, ch.end.y, CY, VAULT_Y, [], k)
	# the niche: its walls and the fall that fills its far end
	var ni: Rect2 = NICHE
	_box(g, "GangNicheFloor", Vector3(ni.position.x - 0.3, CY - 0.5, ni.position.y - 0.3), Vector3(ch.position.x, CY, ni.end.y + 0.3), "cellar_floor")
	_box(g, "GangNicheN", Vector3(ni.position.x - 0.3, CY, ni.position.y - 0.3), Vector3(ch.position.x - 0.3, VAULT_Y, ni.position.y), k)
	_box(g, "GangNicheS", Vector3(ni.position.x - 0.3, CY, ni.end.y), Vector3(ch.position.x - 0.3, VAULT_Y, ni.end.y + 0.3), k)
	_box(g, "GangNicheW", Vector3(ni.position.x - 0.3, CY, ni.position.y), Vector3(ni.position.x, VAULT_Y, ni.end.y), k)
	_box(g, "GangNicheFall", Vector3(ni.position.x, CY, ni.position.y), Vector3(NICHE_RUBBLE_X, CY + NAV_SOLID_H, ni.end.y), "cellar_stone", false).set_meta("no_mantle", true)
	# south run, to the Old Cellar's wall (its outer face is z -0.15)
	_box(g, "GangFloorS", Vector3(t0 - 0.3, CY - 0.5, ch.end.y), Vector3(t1 + 0.3, CY, 0.0), "cellar_floor").set_meta("surface", "stone")
	_box(g, "GangWallSW", Vector3(t0 - 0.3, CY, ch.end.y + 0.3), Vector3(t0, VAULT_Y, -0.15), k)
	_box(g, "GangWallSE", Vector3(t1, CY, ch.end.y + 0.3), Vector3(t1 + 0.3, VAULT_Y, -0.15), k)


## An invisible collider along a..b (2D) on the edge layer, `h` high, 0.4 m thick outward of the line.
static func _edge_box(g: Object, parent: Node3D, name_: String, a: Vector2, b: Vector2, out: Vector2, h: float) -> void:
	var x0: float = minf(a.x, b.x)
	var x1: float = maxf(a.x, b.x)
	var z0: float = minf(a.y, b.y)
	var z1: float = maxf(a.y, b.y)
	if is_equal_approx(a.y, b.y):
		z0 = a.y + minf(0.0, out.y * 0.4)
		z1 = a.y + maxf(0.0, out.y * 0.4)
		x0 -= 0.4
		x1 += 0.4
	else:
		x0 = a.x + minf(0.0, out.x * 0.4)
		x1 = a.x + maxf(0.0, out.x * 0.4)
		z0 -= 0.4
		z1 += 0.4
	var bd: Node3D = g.call("box", parent, name_, Vector3(x0, -0.5, z0), Vector3(x1, h, z1), "snow", true, false)
	if bd == null:
		return
	bd.set_meta("no_mantle", true)
	(bd as StaticBody3D).collision_layer = EDGE_LAYER


## The churchyard's graves: [headstone position (on the snow), kind (0 stone, 1 iron cross, 2 tall cross, 3 broken)].
## Rows run north-south with the headstone at the west end of each grave, so the walks between the rows run along z;
## nothing in the walks round the church, the paths, the window lanes, the pocket mouths or on the spawns.
static func graves() -> Array:
	var out: Array = []
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 411
	var keep: Array[Rect2] = [
		Rect2(NAVE.position.x - 2.4, NAVE.position.y - 2.4, NAVE.size.x + 4.8, NAVE.size.y + 4.8),   # the walk round the nave (buttresses 0.8)
		Rect2(TOWER.position.x - 2.4, TOWER.position.y - 2.4, TOWER.size.x + 2.4, TOWER.size.y + 4.8),
		Rect2(CHANCEL.position.x, CHANCEL.position.y - 2.4, CHANCEL.size.x + 2.6, CHANCEL.size.y + 4.8),
		Rect2(12.4, -41.6, 5.2, 3.8),     # the path from the lychgate to the porch
		Rect2(8.6, -58.2, 3.0, 6.2),      # W_KIR_N's lane
		Rect2(-3.2, -48.4, 5.4, 3.2),     # W_KIR_TURM's lane
	]
	for pk: Rect2 in pockets():
		keep.append(pk.grow(1.2))
	for gp: Vector3 in GROUND_SPAWNS:
		keep.append(Rect2(gp.x - 1.4, gp.z - 1.2, 2.8, 2.4))
	keep.append(Rect2(YEW.x - 1.6, YEW.y - 1.6, 3.2, 3.2))
	keep.append_array(WALKS)
	var x: float = YARD.position.x + 1.2
	while x < YARD.end.x - 2.1:
		var z: float = YARD.position.y + 1.1
		while z < YARD.end.y - 0.8:
			var plot: Rect2 = Rect2(x - 0.24, z - 0.52, 2.3, 1.04)
			var ok: bool = true
			for r: Rect2 in keep:
				if r.intersects(plot):
					ok = false
					break
			if ok and rng.randf() < 0.86:
				var kind: int = 0
				var roll: float = rng.randf()
				if roll < 0.22:
					kind = 1
				elif roll < 0.3:
					kind = 2
				elif roll < 0.4:
					kind = 3
				out.append([Vector3(x + rng.randf_range(-0.08, 0.08), 0, z + rng.randf_range(-0.06, 0.06)), kind, rng.randf_range(-4.0, 4.0)])
			z += 1.45
		x += 2.5
	return out


# ================================================================== dressing (no collision; baked by bake_dressing)

## Called from gen_map00.build_dressing.
static func build_dressing(g: Object) -> void:
	var dress: Node3D = g.get("dress")
	var d: Node3D = Props.group(dress, "ChurchSite", Vector3.ZERO)
	# The visible slab needs the stair collider's hole, and 5 cm more on the north, south and east sides. Cut exactly,
	# its edge faces sat flush with the well's walls and flickered through them in white, and its east end showed as a
	# white bar over the flight's foot (2026-12-13). The extra 5 cm is hidden inside KryptaWellN/S and behind the
	# stone facing under KryptaWellE. The west edge stays exact, because the top tread meets it there.
	for r: Rect2 in MapRocketGen.subtract(ANNEX, Rect2(STAIR.position.x, STAIR.position.y - 0.05, STAIR.size.x + 0.05, STAIR.size.y + 0.1)):
		Props.block(d, Vector3(r.position.x, -0.5, r.position.y), Vector3(r.end.x, 0.0, r.end.y), "snow", false)
	_dress_lane(d)
	_dress_yard(d)
	_dress_exterior(d)
	_dress_tower(d)
	_dress_nave(d)
	_dress_chancel(d)
	_dress_crypt(d)
	_dress_tunnel(d)
	var glass: Node3D = Props.group(dress, "ChurchGlass", Vector3.ZERO)   # (kept apart: bake_dressing gives it its own meshes)
	_dress_glass(glass)


## The trodden lane from the gate to the lychgate, the gate's posts and lantern, the lychgate itself.
static func _dress_lane(d: Node3D) -> void:
	var g: Node3D = Props.group(d, "ChurchLane", Vector3.ZERO)
	for r: Rect2 in WALKS:
		Props.block(g, Vector3(r.position.x, 0, r.position.y), Vector3(r.end.x, 0.012, r.end.y), "snow_trodden", false)
	Props.block(g, Vector3(13.6, 0, -39.4), Vector3(16.4, 0.016, -27.5), "snow_trodden", false)
	for gate: Vector3 in [GATE, EAST_GATE]:
		for side: float in [-1.0, 1.0]:
			var foot: Vector3 = gate + Vector3(side * (GATE_W * 0.5 + 0.15), 0, 0)
			Props.block(g, foot + Vector3(-0.16, 0, -0.16), foot + Vector3(0.16, 2.5, 0.16), "stone")
			Props.block(g, foot + Vector3(-0.22, 2.4, -0.22), foot + Vector3(0.22, 2.53, 0.22), "stucco_trim")
			Props.block(g, foot + Vector3(-0.2, 2.53, -0.2), foot + Vector3(0.2, 2.61, 0.2), "snow", false)
			Props.ball(g, foot + Vector3(0, 2.73, 0), Vector3(0.26, 0.26, 0.26), "stone")
			Props.strut(g, foot + Vector3(0, 2.38, 0), foot + Vector3(0, 2.38, 0.55), 0.05, "iron")
			Props.lantern(g, foot + Vector3(0, 2.08, 0.5), 2.38)
	# the lychgate: four oak posts on stone pads, a shingled gable with a deep snow cap, a coffin rest between
	var lg: Node3D = Props.group(g, "Lychgate", Vector3(15.0, 0, -38.0))
	for sx: float in [-2.1, 2.1]:
		for sz: float in [-0.75, 0.75]:
			Props.block(lg, Vector3(sx - 0.2, 0, sz - 0.2), Vector3(sx + 0.2, 0.3, sz + 0.2), "stone")
			Props.block(lg, Vector3(sx - 0.12, 0.3, sz - 0.12), Vector3(sx + 0.12, 2.45, sz + 0.12), "beam")
		Props.block(lg, Vector3(sx - 0.14, 2.45, -1.0), Vector3(sx + 0.14, 2.65, 1.0), "beam")
		Props.strut(lg, Vector3(sx, 1.9, -0.75), Vector3(sx, 2.45, -0.25), 0.1, "beam")
		Props.strut(lg, Vector3(sx, 1.9, 0.75), Vector3(sx, 2.45, 0.25), 0.1, "beam")
	Props.block(lg, Vector3(-2.4, 2.65, -0.1), Vector3(2.4, 2.8, 0.1), "beam")
	Props.gable_roof(lg, Vector3(-2.5, 2.8, -1.25), Vector3(2.5, 2.8, 1.25), 1.5, true, "roof", true)
	Props.block(lg, Vector3(-2.5, 4.28, -0.1), Vector3(2.5, 4.38, 0.1), "beam")
	# a small iron cross on the ridge
	Props.block(lg, Vector3(-0.03, 4.38, -0.03), Vector3(0.03, 4.95, 0.03), "iron")
	Props.block(lg, Vector3(-0.18, 4.72, -0.03), Vector3(0.18, 4.78, 0.03), "iron")
	Props.lantern(lg, Vector3(0, 2.36, 0), 2.65)
	for lane: Rect2 in [LANE, EAST_LANE]:
		for x: float in [lane.position.x + 0.2, lane.end.x - 0.2]:
			Props.snow_drift(g, Vector3(x, 0, -33.4), Vector3(0.95, 0.44, 3.6))


## The churchyard wall (rubble with a stone coping, broken where the dead come over it), the graves, the yew, drifts.
static func _dress_yard(d: Node3D) -> void:
	var g: Node3D = Props.group(d, "Churchyard", Vector3.ZERO)
	var y: Rect2 = YARD
	var runs: Array = edge_walls()
	var pk: Array[Rect2] = pockets()
	for r: Array in runs:
		var a: Vector2 = r[0]
		var b: Vector2 = r[1]
		var along_x: bool = is_equal_approx(a.y, b.y)
		var lo: float = minf(a.x, b.x) if along_x else minf(a.y, b.y)
		var hi: float = maxf(a.x, b.x) if along_x else maxf(a.y, b.y)
		var cuts: Array = []
		for p: Rect2 in pk:
			if along_x and (absf(p.position.y - a.y) < 0.01 or absf(p.end.y - a.y) < 0.01):
				cuts.append([p.position.x + 0.4, p.end.x - 0.4])
			elif not along_x and (absf(p.position.x - a.x) < 0.01 or absf(p.end.x - a.x) < 0.01):
				cuts.append([p.position.y + 0.4, p.end.y - 0.4])
		cuts.sort_custom(func(p0: Array, q0: Array) -> bool: return float(p0[0]) < float(q0[0]))
		var cur: float = lo
		var segs: Array = []
		for c: Array in cuts:
			if float(c[0]) > cur:
				segs.append([cur, float(c[0])])
			# the breach: tumbled stones on both sides
			var mid: float = (float(c[0]) + float(c[1])) * 0.5
			for k: int in 5:
				var t: float = lerpf(float(c[0]), float(c[1]), float(k) / 4.0)
				var off: float = (0.5 if k % 2 == 0 else -0.6) * (1.0 if k < 3 else -1.0)
				var sp: Vector3 = Vector3(t, 0.12, a.y + off) if along_x else Vector3(a.x + off, 0.12, t)
				Props.obox(g, sp, Vector3(0.45, 0.28, 0.35), "stone", Vector3(0, 30.0 * k, 12.0 * (k - 2)))
			var stub: Vector3 = Vector3(mid, 0.0, a.y) if along_x else Vector3(a.x, 0.0, mid)
			Props.snow_drift(g, stub, Vector3(1.6, 0.35, 1.6))
			cur = float(c[1])
		if hi > cur:
			segs.append([cur, hi])
		for s: Array in segs:
			var s0: float = float(s[0])
			var s1: float = float(s[1])
			if along_x:
				Props.block(g, Vector3(s0, 0, a.y - 0.28), Vector3(s1, 1.0, a.y + 0.28), "stone")
				Props.block(g, Vector3(s0, 1.0, a.y - 0.34), Vector3(s1, 1.12, a.y + 0.34), "stucco_trim")
				Props._noshadow(Props.block(g, Vector3(s0, 1.12, a.y - 0.3), Vector3(s1, 1.2, a.y + 0.3), "snow"))
			else:
				Props.block(g, Vector3(a.x - 0.28, 0, s0), Vector3(a.x + 0.28, 1.0, s1), "stone")
				Props.block(g, Vector3(a.x - 0.34, 1.0, s0), Vector3(a.x + 0.34, 1.12, s1), "stucco_trim")
				Props._noshadow(Props.block(g, Vector3(a.x - 0.3, 1.12, s0), Vector3(a.x + 0.3, 1.2, s1), "snow"))
	# drifts banked against the wall's inside
	var drng: RandomNumberGenerator = RandomNumberGenerator.new()
	drng.seed = 4111
	for i: int in 22:
		var side: int = i % 4
		var p2: Vector3
		match side:
			0: p2 = Vector3(drng.randf_range(y.position.x + 1, y.end.x - 1), 0, y.position.y + 0.55)
			1: p2 = Vector3(y.position.x + 0.55, 0, drng.randf_range(y.position.y + 1, y.end.y - 1))
			2: p2 = Vector3(y.end.x - 0.55, 0, drng.randf_range(y.position.y + 1, y.end.y - 1))
			_: p2 = Vector3(drng.randf_range(y.position.x + 1, y.end.x - 1), 0, y.end.y - 0.55)
		if LANE.grow(1.0).has_point(Vector2(p2.x, p2.z)) or EAST_LANE.grow(1.0).has_point(Vector2(p2.x, p2.z)):
			continue
		Props.snow_drift(g, p2, Vector3(drng.randf_range(1.4, 2.8), drng.randf_range(0.3, 0.55), drng.randf_range(1.0, 1.6)))
	# Cast-iron lamps at the bends, planted on the wall coping out of the walk.
	for pt: Vector2 in WALL_LAMPS:
		var post: Vector3 = Vector3(pt.x, 1.13, pt.y)
		_lathe(g, post, [[0.18, 0], [0.18, 0.12], [0.09, 0.21], [0.055, 0.44], [0.04, 1.16], [0.12, 1.26]], 10, "iron")
		Props.cyl(g, post + Vector3.UP * 1.27, 0.19, 0.06, "brass")
		Props.cyl(g, post + Vector3.UP * 1.52, 0.145, 0.44, "candle")
		for s: float in [-0.11, 0.11]:
			for t: float in [-0.11, 0.11]:
				Props.cyl(g, post + Vector3(s, 1.52, t), 0.016, 0.46, "iron")
		Props.cone(g, post + Vector3.UP * 1.86, 0.25, 0.26, "verdigris")
		Props.ball(g, post + Vector3.UP * 2.01, Vector3.ONE * 0.1, "brass")
	for gr: Array in graves():
		_grave(g, gr[0], int(gr[1]), float(gr[2]))
	Props.dead_tree(g, Vector3(YEW.x, 0, YEW.y), 4110, 6.5)
	# Memorial crosses sit on the coping, clear of the trodden return path.
	for x: float in [-4.0, 0.0, 4.0, 8.0, 23.0, 27.0, 31.0, 35.0, 45.0]:
		_iron_cross(g, Vector3(x, 1.12, y.end.y), 0.7)


static func _grave(g: Node3D, p: Vector3, kind: int, tilt: float) -> void:
	var gr: Node3D = Props.group(g, "Grave", p)
	gr.rotation.z = deg_to_rad(tilt * 0.6)
	# the mound or the kerb east of the stone, under snow
	if kind % 2 == 0:
		Props._noshadow(Props.ball(gr, Vector3(1.0, 0.02, 0), Vector3(1.8, 0.28, 0.75), "snow"))
	else:
		for sz: float in [-0.38, 0.38]:
			Props.block(gr, Vector3(0.1, 0, sz - 0.05), Vector3(1.9, 0.14, sz + 0.05), "stone")
		Props.block(gr, Vector3(1.85, 0, -0.38), Vector3(1.95, 0.14, 0.38), "stone")
		Props._noshadow(Props.block(gr, Vector3(0.15, 0.0, -0.33), Vector3(1.85, 0.1, 0.33), "snow"))
	match kind:
		0:   # a stone with a rounded head and a ledge
			Props.block(gr, Vector3(-0.08, 0, -0.3), Vector3(0.08, 0.75, 0.3), "stone")
			Props.cyl(gr, Vector3(0, 0.75, 0), 0.3, 0.16, "stone", Vector3(0, 0, 90))
			Props.block(gr, Vector3(-0.14, 0, -0.36), Vector3(0.14, 0.12, 0.36), "stone")
			Props._noshadow(Props.block(gr, Vector3(-0.1, 0.9, -0.24), Vector3(0.1, 0.96, 0.24), "snow"))
		1:   # a wrought-iron cross on a stone foot
			Props.block(gr, Vector3(-0.12, 0, -0.14), Vector3(0.12, 0.2, 0.14), "stone")
			_iron_cross(gr, Vector3(0, 0.2, 0), 0.85)
		2:   # a tall stone cross
			Props.block(gr, Vector3(-0.2, 0, -0.26), Vector3(0.2, 0.3, 0.26), "stone")
			Props.block(gr, Vector3(-0.08, 0.3, -0.08), Vector3(0.08, 1.45, 0.08), "stone")
			Props.block(gr, Vector3(-0.08, 1.0, -0.36), Vector3(0.08, 1.15, 0.36), "stone")
			Props._noshadow(Props.block(gr, Vector3(-0.09, 1.45, -0.09), Vector3(0.09, 1.5, 0.09), "snow"))
		_:   # a stone broken off, its top in the snow
			Props.block(gr, Vector3(-0.08, 0, -0.3), Vector3(0.08, 0.42, 0.3), "stone")
			Props.obox(gr, Vector3(0.45, 0.06, 0.1), Vector3(0.14, 0.4, 0.55), "stone", Vector3(0, 20, 80))


## A small wrought-iron grave cross: upright, arms, a ring at the crossing, pointed ends.
static func _iron_cross(g: Node3D, base: Vector3, h: float) -> void:
	Props.block(g, base + Vector3(-0.02, 0, -0.02), base + Vector3(0.02, h, 0.02), "iron")
	Props.block(g, base + Vector3(-0.02, h * 0.68, -h * 0.26), base + Vector3(0.02, h * 0.68 + 0.04, h * 0.26), "iron")
	var ring: MeshInstance3D = MeshInstance3D.new()
	var tm: TorusMesh = TorusMesh.new()
	tm.inner_radius = h * 0.11
	tm.outer_radius = h * 0.13
	tm.rings = 10
	tm.ring_segments = 4
	ring.mesh = tm
	ring.material_override = Mats.get_mat("iron")
	ring.position = base + Vector3(0, h * 0.7, 0)
	ring.rotation = Vector3(0, 0, PI * 0.5)
	g.add_child(ring)
	ring.set_meta("batch", true)
	for e: Vector3 in [Vector3(0, h + 0.03, 0), Vector3(0, h * 0.7, -h * 0.28), Vector3(0, h * 0.7, h * 0.28)]:
		Props.obox(g, base + e, Vector3(0.05, 0.05, 0.05), "iron", Vector3(45, 0, 0))


## The church outside: plinth, quoins, cornices, window and door surrounds, the porch's roof, the roofs and their
## snow, the buttresses' weatherings, the west door (shut for good), drifts, the gutter icicles.
static func _dress_exterior(d: Node3D) -> void:
	var g: Node3D = Props.group(d, "ChurchOutside", Vector3.ZERO)
	var n: Rect2 = NAVE
	var ch: Rect2 = CHANCEL
	var t: Rect2 = TOWER
	# plinth (a stone base course round the outer walls; not across the porch's mouth) and the eaves cornices
	_ring(g, outline(), 0.0, 0.55, 0.08, "stone")
	_ring(g, outline(), 0.55, 0.65, 0.12, "stucco_trim")
	var eaves_n: Array = [[Vector2(n.position.x, n.position.y), Vector2(n.end.x, n.position.y), Vector2(0, -1)],
		[Vector2(n.position.x, n.end.y), Vector2(n.end.x, n.end.y), Vector2(0, 1)]]
	var eaves_c: Array = [[Vector2(ch.position.x, ch.position.y), Vector2(ch.end.x, ch.position.y), Vector2(0, -1)],
		[Vector2(ch.position.x, ch.end.y), Vector2(ch.end.x, ch.end.y), Vector2(0, 1)]]
	for e: Array in [[eaves_n, NAVE_H], [eaves_c, CHANCEL_H]]:
		_ring(g, e[0], float(e[1]) - 0.28, float(e[1]) - 0.1, 0.2, "stucco_trim")
		_ring(g, e[0], float(e[1]) - 0.1, float(e[1]) + 0.02, 0.32, "stucco_trim")
	# quoins: alternating long and short stones up every outer corner (the tower's east corners stand in the nave's roof)
	for q: Array in [[n, NAVE_H, [Vector2(1, -1), Vector2(1, 1), Vector2(-1, -1), Vector2(-1, 1)]],
			[ch, CHANCEL_H, [Vector2(1, -1), Vector2(1, 1)]], [t, TOWER_H, [Vector2(-1, -1), Vector2(-1, 1), Vector2(1, -1), Vector2(1, 1)]]]:
		var rr: Rect2 = q[0]
		var top: float = float(q[1]) - 0.3
		for sg: Vector2 in q[2]:
			var c: Vector2 = Vector2(rr.position.x if sg.x < 0.0 else rr.end.x, rr.position.y if sg.y < 0.0 else rr.end.y)
			var yy: float = 0.65 if rr != t or sg.x < 0.0 else NAVE_RIDGE
			var k: int = 0
			while yy < top:
				var lx: float = 0.62 if k % 2 == 0 else 0.34
				var lz: float = 0.34 if k % 2 == 0 else 0.62
				# one stone along each face, 4 cm proud of it
				_box_between(g, Vector3(c.x - sg.x * lx, yy, c.y), Vector3(c.x + sg.x * 0.04, yy + 0.29, c.y + sg.y * 0.04), "stucco_trim")
				_box_between(g, Vector3(c.x, yy, c.y - sg.y * lz), Vector3(c.x + sg.x * 0.04, yy + 0.29, c.y + sg.y * 0.04), "stucco_trim")
				yy += 0.32
				k += 1
	# the nave's and the chancel's roofs: shingle slopes with a thick snow cap, a ridge board, gable walls
	Props.gable_roof(g, Vector3(n.position.x - 0.2, NAVE_H, n.position.y - 0.45), Vector3(n.end.x + 0.35, NAVE_H, n.end.y + 0.45), NAVE_RIDGE - NAVE_H, true, "roof", true)
	_snow_cap(g, Vector3(n.position.x - 0.2, NAVE_H, n.position.y - 0.45), Vector3(n.end.x + 0.35, NAVE_H, n.end.y + 0.45), NAVE_RIDGE - NAVE_H)
	Props.gable_roof(g, Vector3(ch.position.x, CHANCEL_H, ch.position.y - 0.4), Vector3(ch.end.x + 0.3, CHANCEL_H, ch.end.y + 0.4), CHANCEL_RIDGE - CHANCEL_H, true, "roof", true)
	_snow_cap(g, Vector3(ch.position.x, CHANCEL_H, ch.position.y - 0.4), Vector3(ch.end.x + 0.3, CHANCEL_H, ch.end.y + 0.4), CHANCEL_RIDGE - CHANCEL_H)
	# the east gable walls over the eaves (whitewashed triangles), under the roofs' overhang
	Props.prism(g, Vector3(n.end.x - 0.3, NAVE_H + (NAVE_RIDGE - NAVE_H) * 0.5, AXIS_Z), Vector3(n.size.y, NAVE_RIDGE - NAVE_H, 0.6), "limewash", Vector3(0, 90, 0))
	Props.prism(g, Vector3(ch.end.x - 0.3, CHANCEL_H + (CHANCEL_RIDGE - CHANCEL_H) * 0.5, AXIS_Z), Vector3(ch.size.y, CHANCEL_RIDGE - CHANCEL_H, 0.6), "limewash", Vector3(0, 90, 0))
	# a small round window in the east gable over the chancel roof
	Props.cyl(g, Vector3(n.end.x + 0.02, 11.9, AXIS_Z), 0.55, 0.1, "stucco_trim", Vector3(0, 0, 90))
	Props.cyl(g, Vector3(n.end.x + 0.06, 11.9, AXIS_Z), 0.4, 0.06, "glass_amber", Vector3(0, 0, 90))
	# buttresses: the stepped weatherings and the stone caps (the colliders are their feet)
	for bx: float in BUTT_S:
		_buttress(g, Vector3(bx, 0, n.end.y), 1.0)
	for bx2: float in BUTT_N:
		_buttress(g, Vector3(bx2, 0, n.position.y), -1.0)
	for corner: Vector2 in [Vector2(ch.end.x, ch.position.y), Vector2(ch.end.x, ch.end.y)]:
		var out: Vector2 = Vector2(0.45, -0.45 if corner.y < AXIS_Z else 0.45)
		var bg: Node3D = Props.group(g, "ButtressD", Vector3(corner.x + out.x, 0, corner.y + out.y), 45.0 if corner.y < AXIS_Z else -45.0)
		_buttress_body(bg, 0.7, 0.9, 4.0)
	for corner2: Vector2 in [Vector2(t.position.x, t.position.y), Vector2(t.position.x, t.end.y)]:
		var out2: Vector2 = Vector2(-0.45, -0.45 if corner2.y < AXIS_Z else 0.45)
		var bg2: Node3D = Props.group(g, "ButtressD", Vector3(corner2.x + out2.x, 0, corner2.y + out2.y), -45.0 if corner2.y < AXIS_Z else 45.0)
		_buttress_body(bg2, 0.75, 0.95, 5.0)
	# The porch has a high timber lintel and a clear, full-width landing.
	var p: Rect2 = PORCH
	Props.gable_roof(g, Vector3(p.position.x - 0.3, PORCH_H, p.position.y + 0.1), Vector3(p.end.x + 0.3, PORCH_H, p.end.y + 0.35), 1.6, false, "roof", true)
	Props.prism(g, Vector3(p.get_center().x, PORCH_H + 0.8, p.end.y - 0.12), Vector3(p.size.x, 1.6, 0.25), "limewash")
	Props.block(g, Vector3(p.position.x + 0.3, PORCH_H - 0.32, p.position.y + 0.05), Vector3(p.end.x - 0.3, PORCH_H, p.position.y + 0.02 + 0.0 + 0.22), "beam")
	Props.block(g, Vector3(p.position.x - 0.05, PORCH_H - 0.36, p.end.y - 0.3), Vector3(p.end.x + 0.05, PORCH_H, p.end.y + 0.05), "beam")
	for bk: float in [p.position.x + 0.35, p.end.x - 0.35]:
		Props.strut(g, Vector3(bk, PORCH_H - 1.0, p.end.y - 0.12), Vector3(bk + (0.55 if bk < p.get_center().x else -0.55), PORCH_H - 0.36, p.end.y - 0.12), 0.12, "beam")
	Props.block(g, Vector3(p.position.x + 0.3, PORCH_H - 0.02, p.position.y), Vector3(p.end.x - 0.3, PORCH_H, p.end.y), "planks")
	Props.lantern(g, Vector3(p.position.x + 0.6, 2.45, -40.4), PORCH_H)   # to the west side: not in front of the price
	Props._noshadow(Props.block(g, Vector3(p.position.x + 0.35, 0.0, p.position.y), Vector3(p.end.x - 0.35, 0.03, p.end.y), "cellar_floor"))
	Props.block(g, Vector3(p.position.x, 0.0, p.end.y - 0.02), Vector3(p.end.x, 0.12, p.end.y + 0.4), "stone")
	# A deep reveal for the price plaque. Both arches stay above the leaves.
	for portal: Array in [[DOOR_X, n.end.y, 0.0], [TOWER_DOOR_X, t.position.y, 180.0]]:
		var span: Vector2 = portal[0]
		var door: Node3D = Props.group(g, "Portal", Vector3((span.x + span.y) * 0.5, 0, portal[1]), portal[2])
		var hw: float = (span.y - span.x) * 0.5
		for side: float in [-1.0, 1.0]:
			var post: Vector3 = Vector3(side * (hw + 0.12), 0, 0.09)
			_lathe(door, post, [[0.15, 0], [0.15, 0.24], [0.10, 0.32], [0.085, 2.32], [0.14, 2.45], [0.14, 2.6]], 12, "stucco_trim")
			Props.cyl(door, post + Vector3.UP * 2.35, 0.115, 0.055, "brass")
		Props.block(door, Vector3(-hw - 0.25, DOOR_H, 0), Vector3(hw + 0.25, DOOR_H + 0.1, 0.16), "stucco_trim")
		if portal[2] == 180.0:
			_round_arch(door, Vector3(0, DOOR_H, 0.1), hw, 0.25, 0.2, "stucco_trim", true)
			Props.strut(door, Vector3(0, 3.82, 0), Vector3(0, 3.82, 0.85), 0.06, "iron")
			Props.lantern(door, Vector3(0, 3.45, 0.78), 3.82)
			Props.block(door, Vector3(-hw, 0, -W), Vector3(hw, 0.026, 0.32), "cellar_floor", false)
	# the low windows' stone frames (their boards are the Barricades'), and a sill outside
	for w: Array in WINDOWS:
		var wp: Vector3 = w[1]
		var yaw: float = float(w[2])
		var wg: Node3D = Props.group(g, "WinFrame", wp, yaw)
		var face: float = -(W - 0.15) - 0.01   # the outer face, in the window's frame (local +Z points in)
		Props.block(wg, Vector3(-0.92, WIN_SILL - 0.12, face - 0.12), Vector3(0.92, WIN_SILL, face + 0.05), "stucco_trim")
		for sx2: float in [-0.88, 0.88]:
			Props.block(wg, Vector3(sx2 - 0.08, WIN_SILL, face - 0.05), Vector3(sx2 + 0.08, WIN_TOP, face + 0.03), "stucco_trim")
		_round_arch_local(wg, Vector3(0, WIN_TOP, face - 0.01), 0.88, 0.16, 0.08, "stucco_trim")
	# drifts against the walls (deep on the north side), icicles along the south eaves
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 41101
	for i: int in 9:
		Props.snow_drift(g, Vector3(lerpf(n.position.x + 1.2, n.end.x - 0.8, float(i) / 8.0) + rng.randf_range(-0.4, 0.4), 0, n.position.y - 0.6),
			Vector3(rng.randf_range(1.8, 2.6), rng.randf_range(0.55, 0.85), rng.randf_range(1.0, 1.4)))
	for i2: int in 5:
		Props.snow_drift(g, Vector3(lerpf(ch.position.x + 0.8, ch.end.x - 0.4, float(i2) / 4.0), 0, ch.position.y - 0.5), Vector3(1.8, 0.6, 1.1))
	for i3: int in 4:
		Props.snow_drift(g, Vector3(t.position.x - 0.6, 0, lerpf(t.position.y + 0.6, t.end.y - 0.6, float(i3) / 3.0)), Vector3(1.2, 0.5, 1.6))
	var x: float = n.position.x + 0.4
	while x < n.end.x:
		if rng.randf() < 0.7:
			var ih: float = rng.randf_range(0.12, 0.45)
			Props._noshadow(Props.cone(g, Vector3(x, NAVE_H - 0.14 - ih * 0.5, n.end.y + 0.52), 0.035, ih, "frosted", Vector3(180, 0, 0)))
		x += rng.randf_range(0.25, 0.6)


## The church's outer walls at the ground as [from, to, outward] (2D), round the tower, the nave and the chancel, but
## not where one stands against another or across the porch's mouth.
static func outline() -> Array:
	var t: Rect2 = TOWER
	var n: Rect2 = NAVE
	var c: Rect2 = CHANCEL
	var p: Rect2 = PORCH
	return [
		[Vector2(t.position.x, t.position.y), Vector2(t.position.x, t.end.y), Vector2(-1, 0)],
		[t.position, Vector2(TOWER_DOOR_X.x - 0.12, t.position.y), Vector2(0, -1)],
		[Vector2(TOWER_DOOR_X.y + 0.12, t.position.y), Vector2(n.position.x, t.position.y), Vector2(0, -1)],
		[Vector2(t.position.x, t.end.y), Vector2(n.position.x, t.end.y), Vector2(0, 1)],
		[Vector2(n.position.x, n.position.y), Vector2(n.position.x, t.position.y), Vector2(-1, 0)],
		[Vector2(n.position.x, t.end.y), Vector2(n.position.x, n.end.y), Vector2(-1, 0)],
		[Vector2(n.position.x, n.position.y), Vector2(n.end.x, n.position.y), Vector2(0, -1)],
		[Vector2(n.position.x, n.end.y), Vector2(p.position.x, n.end.y), Vector2(0, 1)],
		[Vector2(p.end.x, n.end.y), Vector2(n.end.x, n.end.y), Vector2(0, 1)],
		[Vector2(n.end.x, n.position.y), Vector2(n.end.x, c.position.y), Vector2(1, 0)],
		[Vector2(n.end.x, c.end.y), Vector2(n.end.x, n.end.y), Vector2(1, 0)],
		[Vector2(c.position.x, c.position.y), Vector2(c.end.x, c.position.y), Vector2(0, -1)],
		[Vector2(c.position.x, c.end.y), Vector2(c.end.x, c.end.y), Vector2(0, 1)],
		[Vector2(c.end.x, c.position.y), Vector2(c.end.x, c.end.y), Vector2(1, 0)],
	]


## A band `out` deep on the outside of each edge ([from, to, outward]), y0..y1, its ends run out to meet at the corners.
static func _ring(g: Node3D, edges: Array, y0: float, y1: float, out: float, key: String) -> void:
	for e: Array in edges:
		var a: Vector2 = e[0]
		var b: Vector2 = e[1]
		var o: Vector2 = e[2]
		var lo: Vector2 = Vector2(minf(a.x, b.x), minf(a.y, b.y))
		var hi: Vector2 = Vector2(maxf(a.x, b.x), maxf(a.y, b.y))
		if o.y != 0.0:
			_box_between(g, Vector3(lo.x - out, y0, a.y), Vector3(hi.x + out, y1, a.y + o.y * out), key)
		else:
			_box_between(g, Vector3(a.x, y0, lo.y - out), Vector3(a.x + o.x * out, y1, hi.y + out), key)


## Props.block with the corners in any order.
static func _box_between(g: Node3D, a: Vector3, b: Vector3, key: String) -> MeshInstance3D:
	return Props.block(g, Vector3(minf(a.x, b.x), minf(a.y, b.y), minf(a.z, b.z)), Vector3(maxf(a.x, b.x), maxf(a.y, b.y), maxf(a.z, b.z)), key)


## A roof's extra snow: a thick rounded cap along the ridge and a lip of snow hanging over the eaves on both sides.
static func _snow_cap(g: Node3D, lo: Vector3, hi: Vector3, rise: float) -> void:
	var cz: float = (lo.z + hi.z) * 0.5
	var len_: float = hi.x - lo.x
	Props._noshadow(Props.cyl(g, Vector3((lo.x + hi.x) * 0.5, lo.y + rise + 0.05, cz), 0.32, len_ * 0.99, "snow", Vector3(0, 0, 90)))
	for s: float in [-1.0, 1.0]:
		var ez: float = lo.z if s < 0.0 else hi.z
		Props._noshadow(Props.cyl(g, Vector3((lo.x + hi.x) * 0.5, lo.y + 0.08, ez + s * 0.04), 0.16, len_ * 0.97, "snow", Vector3(0, 0, 90)))


static func _buttress(g: Node3D, base: Vector3, sz: float) -> void:
	var bg: Node3D = Props.group(g, "Buttress", base + Vector3(0, 0, sz * 0.4), 0.0 if sz > 0.0 else 180.0)
	_buttress_body(bg, 0.7, 0.8, 4.6)


## A stepped stone buttress in its own frame (local +Z away from the wall): two stages, sloped weatherings, snow on top.
static func _buttress_body(bg: Node3D, w: float, depth: float, h: float) -> void:
	Props.block(bg, Vector3(-w * 0.5, 0, -depth * 0.5), Vector3(w * 0.5, h * 0.55, depth * 0.5), "stone")
	Props.obox(bg, Vector3(0, h * 0.55 + 0.12, 0.05), Vector3(w + 0.04, 0.12, depth * 0.95), "stucco_trim", Vector3(-28, 0, 0))
	Props.block(bg, Vector3(-w * 0.42, h * 0.55, -depth * 0.5), Vector3(w * 0.42, h, depth * 0.05), "stone")
	Props.obox(bg, Vector3(0, h + 0.1, -depth * 0.22), Vector3(w * 0.9, 0.12, depth * 0.62), "stucco_trim", Vector3(-35, 0, 0))
	Props._noshadow(Props.obox(bg, Vector3(0, h + 0.2, -depth * 0.2), Vector3(w * 0.8, 0.08, depth * 0.5), "snow", Vector3(-35, 0, 0)))


## A round arch of stone blocks in the x-y plane at `c` (the springing's centre), radius r, block width w, depth d.
## `keystone`: a bigger block at the crown.
static func _round_arch(g: Node3D, c: Vector3, r: float, w: float, d: float, key: String, keystone: bool) -> void:
	var a: Node3D = Props.group(g, "Arch", c)
	_round_arch_local(a, Vector3.ZERO, r, w, d, key)
	if keystone:
		Props.block(a, Vector3(-0.12, r - 0.05, -d * 0.6), Vector3(0.12, r + w + 0.08, d * 0.6), key)


## A round arch in a group's local x-y plane (the group's yaw turns it onto any wall).
static func _round_arch_local(a: Node3D, c: Vector3, r: float, w: float, d: float, key: String) -> void:
	var segs: int = 9
	for i: int in segs:
		var t0: float = PI * float(i) / float(segs)
		var t1: float = PI * float(i + 1) / float(segs)
		var rm: float = r + w * 0.5
		var p0: Vector3 = c + Vector3(cos(t0) * rm, sin(t0) * rm, 0)
		var p1: Vector3 = c + Vector3(cos(t1) * rm, sin(t1) * rm, 0)
		var mid: Vector3 = (p0 + p1) * 0.5
		var ang: float = rad_to_deg(atan2(p1.y - p0.y, p1.x - p0.x))
		Props.obox(a, mid, Vector3(p0.distance_to(p1) + 0.015, w, d), key, Vector3(0, 0, ang))


## A lathe (surface of revolution) about the y axis at `c`: profile [[radius, height], ...] bottom to top.
static func _lathe(g: Node3D, c: Vector3, profile: Array, segs: int, key: String) -> MeshInstance3D:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(0)
	for i: int in profile.size() - 1:
		var r0: float = float(profile[i][0])
		var y0: float = float(profile[i][1])
		var r1: float = float(profile[i + 1][0])
		var y1: float = float(profile[i + 1][1])
		for s: int in segs:
			var a0: float = TAU * float(s) / float(segs)
			var a1: float = TAU * float(s + 1) / float(segs)
			var v00: Vector3 = Vector3(cos(a0) * r0, y0, sin(a0) * r0)
			var v01: Vector3 = Vector3(cos(a1) * r0, y0, sin(a1) * r0)
			var v10: Vector3 = Vector3(cos(a0) * r1, y1, sin(a0) * r1)
			var v11: Vector3 = Vector3(cos(a1) * r1, y1, sin(a1) * r1)
			# Clockwise when viewed from outside the profile.
			st.add_vertex(v00)
			st.add_vertex(v11)
			st.add_vertex(v10)
			st.add_vertex(v00)
			st.add_vertex(v01)
			st.add_vertex(v11)
	st.generate_normals()
	# SurfaceTool.append_from mixes these with indexed primitive meshes.
	# Without indices the lathe's faces are skipped by the combined draw.
	st.index()
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = "Lathe"
	mi.set_meta("batch", true)
	mi.mesh = st.commit()
	mi.material_override = Mats.get_mat(key)
	mi.position = c
	g.add_child(mi)
	return mi


## The tower: string courses, the clock faces, the belfry's louvred round-headed openings, the bells seen through
## them, the cornice, the octagonal drum and the onion dome with its lantern, a second small onion and the cross.
static func _dress_tower(d: Node3D) -> void:
	var g: Node3D = Props.group(d, "ChurchTower", Vector3.ZERO)
	var t: Rect2 = TOWER
	var cx: float = t.get_center().x
	var cz: float = AXIS_Z
	var hw: float = t.size.x * 0.5
	# string courses at the stages
	var tw: Array = [[Vector2(t.position.x, t.position.y), Vector2(t.position.x, t.end.y), Vector2(-1, 0)],
		[Vector2(t.position.x, t.position.y), Vector2(t.end.x, t.position.y), Vector2(0, -1)],
		[Vector2(t.position.x, t.end.y), Vector2(t.end.x, t.end.y), Vector2(0, 1)]]
	_ring(g, tw, NAVE_H - 0.2, NAVE_H - 0.02, 0.1, "stucco_trim")
	_ring(g, tw + [[Vector2(t.end.x, t.position.y), Vector2(t.end.x, t.end.y), Vector2(1, 0)]], 14.6, 14.78, 0.1, "stucco_trim")
	# the cornice under the drum
	Props.block(g, Vector3(t.position.x - 0.25, TOWER_H - 0.3, t.position.y - 0.25), Vector3(t.end.x + 0.25, TOWER_H - 0.1, t.end.y + 0.25), "stucco_trim")
	Props.block(g, Vector3(t.position.x - 0.4, TOWER_H - 0.1, t.position.y - 0.4), Vector3(t.end.x + 0.4, TOWER_H + 0.05, t.end.y + 0.4), "stucco_trim")
	Props._noshadow(Props.block(g, Vector3(t.position.x - 0.38, TOWER_H + 0.05, t.position.y - 0.38), Vector3(t.end.x + 0.38, TOWER_H + 0.14, t.end.y + 0.38), "snow"))
	# the four faces: a clock (no maker's name, Roman strokes as plain bars) and the belfry opening above it
	for f: int in 4:
		var yaw: float = [0.0, 90.0, 180.0, -90.0][f]
		var fg: Node3D = Props.group(g, "TowerFace", Vector3(cx, 0, cz), yaw)
		var face: float = -hw - 0.01   # local -Z is outward
		# the clock, between the string courses (none on the east face: the nave's roof stands against it)
		if f != 3:
			var clock: Vector3 = Vector3(0, 12.1, face)
			Props.cyl(fg, clock + Vector3(0, 0, -0.04), 0.95, 0.08, "stucco_trim", Vector3(90, 0, 0))
			Props.cyl(fg, clock + Vector3(0, 0, -0.09), 0.82, 0.04, "glass_amber", Vector3(90, 0, 0))
			for hmark: int in 12:
				var ang: float = TAU * float(hmark) / 12.0
				Props.obox(fg, clock + Vector3(sin(ang) * 0.68, cos(ang) * 0.68, -0.12), Vector3(0.04, 0.16, 0.01), "black_paint", Vector3(0, 0, -rad_to_deg(ang)))
			# the hands, frozen at a quarter to five on every face (the night the clock stopped)
			Props.obox(fg, clock + Vector3(-0.21, 0.08, -0.13), Vector3(0.05, 0.46, 0.012), "gilt", Vector3(0, 0, 70))
			Props.obox(fg, clock + Vector3(-0.27, 0.0, -0.14), Vector3(0.035, 0.6, 0.012), "gilt", Vector3(0, 0, 90))
		# the belfry opening: a stone surround, dark louvres, the arch
		var by0: float = 15.4
		var by1: float = 18.3
		for sx: float in [-0.75, 0.75]:
			Props.block(fg, Vector3(sx - 0.1, by0, face - 0.08), Vector3(sx + 0.1, by1, face + 0.02), "stucco_trim")
		Props.block(fg, Vector3(-0.85, by0 - 0.14, face - 0.14), Vector3(0.85, by0, face + 0.02), "stucco_trim")
		_round_arch_local(fg, Vector3(0, by1, face - 0.03), 0.65, 0.2, 0.1, "stucco_trim")
		Props.block(fg, Vector3(-0.65, by0, face + 0.02), Vector3(0.65, by1 + 0.6, face + 0.06), "window_dark")
		var ly: float = by0 + 0.2
		while ly < by1:
			Props.obox(fg, Vector3(0, ly, face - 0.02), Vector3(1.28, 0.05, 0.16), "beam", Vector3(-35, 0, 0))
			ly += 0.26
		# snow on the opening's sill
		Props._noshadow(Props.block(fg, Vector3(-0.85, by0, face - 0.14), Vector3(0.85, by0 + 0.06, face), "snow"))
	# the drum: an octagon with pilasters and small round windows, its copper cornice
	var dy: float = TOWER_H + 0.35
	var drum: MeshInstance3D = Props.hexcol(g, Vector3(cx, dy + 0.9, cz), hw * 0.82, 1.8, "limewash")
	drum.mesh = _octagon()
	for k: int in 8:
		var ang2: float = TAU * (float(k) + 0.5) / 8.0
		Props.obox(g, Vector3(cx + cos(ang2) * hw * 0.78, dy + 0.9, cz + sin(ang2) * hw * 0.78), Vector3(0.18, 1.8, 0.18), "stucco_trim", Vector3(0, -rad_to_deg(ang2), 0))
		if k % 2 == 0:
			var ang3: float = TAU * float(k) / 8.0
			Props.cyl(g, Vector3(cx + cos(ang3) * hw * 0.8, dy + 1.0, cz + sin(ang3) * hw * 0.8), 0.26, 0.06, "window_dark", Vector3(90, -rad_to_deg(ang3) + 90.0, 0))
	# the onion: a lathe of the classic profile (a waist over the drum, the swelling bulb, the tapering neck)
	var base: float = dy + 1.8
	var prof: Array = [[hw * 0.86, 0.0], [hw * 0.9, 0.12], [hw * 0.8, 0.3], [hw * 0.92, 0.75], [hw * 1.02, 1.35], [hw * 1.0, 1.9],
		[hw * 0.86, 2.5], [hw * 0.6, 3.1], [hw * 0.34, 3.6], [hw * 0.16, 4.05], [hw * 0.12, 4.4], [0.0, 4.42]]
	_lathe(g, Vector3(cx, base, cz), prof, 24, "verdigris")
	# snow caught on the onion's shoulders (a flattened ring) and the copper ribs
	Props._noshadow(Props.ball(g, Vector3(cx, base + 2.15, cz), Vector3(hw * 1.75, 0.35, hw * 1.75), "snow"))
	for k2: int in 8:
		var ang4: float = TAU * float(k2) / 8.0
		var prev: Vector3 = Vector3.ZERO
		for j: int in prof.size() - 2:
			var pr: float = float(prof[j][0]) + 0.02
			var p3: Vector3 = Vector3(cx + cos(ang4) * pr, base + float(prof[j][1]), cz + sin(ang4) * pr)
			if j > 0:
				Props.strut(g, prev, p3, 0.05, "verdigris")
			prev = p3
	# the lantern: a short open stage on posts, a second small onion, the gilt ball and the cross
	var ly0: float = base + 4.4
	Props.cyl(g, Vector3(cx, ly0 + 0.05, cz), 0.62, 0.1, "verdigris")
	for k3: int in 6:
		var ang5: float = TAU * float(k3) / 6.0
		Props.block(g, Vector3(cx + cos(ang5) * 0.45 - 0.05, ly0 + 0.1, cz + sin(ang5) * 0.45 - 0.05), Vector3(cx + cos(ang5) * 0.45 + 0.05, ly0 + 1.2, cz + sin(ang5) * 0.45 + 0.05), "stucco_trim")
	Props.cyl(g, Vector3(cx, ly0 + 0.65, cz), 0.3, 1.1, "glass_amber")
	Props.cyl(g, Vector3(cx, ly0 + 1.25, cz), 0.6, 0.1, "verdigris")
	var prof2: Array = [[0.5, 0.0], [0.62, 0.35], [0.56, 0.75], [0.3, 1.1], [0.1, 1.4], [0.06, 1.6], [0.0, 1.62]]
	_lathe(g, Vector3(cx, ly0 + 1.3, cz), prof2, 16, "verdigris")
	var top: float = ly0 + 2.9
	Props.ball(g, Vector3(cx, top + 0.1, cz), Vector3(0.24, 0.24, 0.24), "gilt")
	Props.block(g, Vector3(cx - 0.04, top + 0.2, cz - 0.04), Vector3(cx + 0.04, top + 1.55, cz + 0.04), "gilt")
	Props.block(g, Vector3(cx - 0.04, top + 1.0, cz - 0.42), Vector3(cx + 0.04, top + 1.08, cz + 0.42), "gilt")
	# the bells in the belfry (seen through the louvres), their oak frame
	Props.block(g, Vector3(t.position.x + 0.8, 15.0, cz - 1.6), Vector3(t.end.x - 0.8, 15.2, cz + 1.6), "beam")
	Props.bell(g, Vector3(cx - 0.4, 17.6, cz - 0.6), 1.2, "brass")
	Props.bell(g, Vector3(cx + 0.5, 17.4, cz + 0.7), 0.9, "brass")


## A unit octagonal column (radius 0.5, height 1), for the drum.
static func _octagon() -> CylinderMesh:
	var m: CylinderMesh = CylinderMesh.new()
	m.top_radius = 0.5
	m.bottom_radius = 0.5
	m.height = 1.0
	m.radial_segments = 8
	m.rings = 1
	return m


## The nave inside: flagstones, the barrel vault with its ribs and stucco frames, pilasters, the pews (the broken
## ones tipped, the barricade at the chancel step), the organ loft and its pipes, the font, the pulpit with its sounding
## board, the stations along the walls, the hanging lamps, the crypt flight's steps and parapet, the tower base.
static func _loft_rails() -> Array[Vector2]:
	return [Vector2(NAVE.position.y + W, LADDER_Z - LOFT_GAP), Vector2(LADDER_Z + LOFT_GAP, NAVE.end.y - W)]


static func _dress_nave(d: Node3D) -> void:
	var g: Node3D = Props.group(d, "ChurchNave", Vector3.ZERO)
	var x0: float = NAVE.position.x + W
	var x1: float = NAVE.end.x - W
	var z0: float = NAVE.position.y + W
	var z1: float = NAVE.end.y - W
	# the floor: flagstones round the well, a worn runner up the middle aisle
	for r: Rect2 in MapRocketGen.subtract(Rect2(x0, z0, x1 - x0, z1 - z0), STAIR):
		Props._noshadow(Props.block(g, Vector3(r.position.x, 0.0, r.position.y), Vector3(r.end.x, 0.02, r.end.y), "cellar_floor"))
	Props.block(g, Vector3(x0, 0.02, AXIS_Z - 0.86), Vector3(x1 - 0.8, 0.03, AXIS_Z + 0.86), "runner", false)
	for edge: float in [-0.77, 0.77]:
		Props.block(g, Vector3(x0, 0.03, AXIS_Z + edge - 0.022), Vector3(x1 - 0.8, 0.032, AXIS_Z + edge + 0.022), "paint_cream", false)
	Props.block(g, Vector3(14, 0.02, AXIS_Z + 0.86), Vector3(16, 0.03, z1 + W), "runner", false)
	Props._noshadow(Props.block(g, Vector3(TOWER.position.x + W, 0.0, TOWER.position.y + W), Vector3(x0, 0.02, TOWER.end.y - W), "cellar_floor"))
	# the vault: a barrel of stucco over the nave, ribs at every bay, a cornice where it springs
	Props.block(g, Vector3(x0, 6.85, z0), Vector3(x1, 7.05, z0 + 0.22), "stucco_trim")
	Props.block(g, Vector3(x0, 6.85, z1 - 0.22), Vector3(x1, 7.05, z1), "stucco_trim")
	_vault_x(g, x0, x1, AXIS_Z, 7.05, (z1 - z0) * 0.5, 0.92, 0.14, "plaster_upper", 12)
	var bx: float = x0 + 0.1
	while bx < x1:
		_rib_x(g, bx, AXIS_Z, 7.05, (z1 - z0) * 0.5, 0.92, "stucco_trim")
		bx += 4.2
	# pilasters between the windows, with capitals
	for pl: Array in [[z0, 1.0, [8.2, 19.6, 23.8]], [z1, -1.0, [12.7, 16.75, 23.9]]]:
		var fz: float = float(pl[0])
		var into: float = float(pl[1])
		for px: float in pl[2]:
			_box_between(g, Vector3(px - 0.25, 0.0, fz), Vector3(px + 0.25, 6.55, fz + into * 0.16), "stucco_trim")
			_box_between(g, Vector3(px - 0.33, 6.55, fz), Vector3(px + 0.33, 6.85, fz + into * 0.24), "stucco_trim")
			_box_between(g, Vector3(px - 0.31, 0.0, fz), Vector3(px + 0.31, 0.35, fz + into * 0.22), "stone")
	# the pews: oak, a sloped back, end boards with a carved cap; broken ones tipped and splintered
	for pxr: float in PEW_ROWS:
		for blk: int in 2:
			var zr: Vector2 = PEW_N if blk == 0 else PEW_S
			_pew(g, pxr, zr, _pew_listed(PEW_BROKEN, pxr, blk), blk)
	# the barricade at the chancel step: pews on their ends, a confessional door, planks, sandbags
	var bg: Node3D = Props.group(g, "Barricade", Vector3(BARRICADE.get_center().x, 0, BARRICADE.get_center().y))
	Props.obox(bg, Vector3(0.0, 0.55, -0.3), Vector3(0.45, 1.1, 2.1), "furniture", Vector3(18, 0, 6))
	Props.obox(bg, Vector3(-0.3, 0.35, 0.4), Vector3(2.1, 0.4, 0.5), "furniture", Vector3(0, 74, 12))
	Props.obox(bg, Vector3(0.25, 0.75, 0.2), Vector3(0.08, 1.9, 0.85), "beam", Vector3(0, 10, -16))
	Props.obox(bg, Vector3(-0.2, 0.9, -0.6), Vector3(0.1, 1.6, 0.18), "planks", Vector3(30, 0, 40))
	Props.sandbags(bg, Vector3(-0.5, 0, -0.85), Vector3(-0.5, 0, 0.85), 2)
	# the organ loft: a deck on two columns, its balustrade, the organ case and pipes against the west wall
	var lx0: float = x0
	var lx1: float = LOFT_X
	Props.block(g, Vector3(lx0, LOFT_Y - 0.2, z0), Vector3(lx1, LOFT_Y, z1), "floorboards")
	Props.block(g, Vector3(lx1 - 0.15, LOFT_Y - 0.5, z0), Vector3(lx1 + 0.05, LOFT_Y - 0.2, z1), "beam")
	for span: Vector2 in _loft_rails():
		Props.block(g, Vector3(lx1 - 0.05, LOFT_Y, span.x), Vector3(lx1 + 0.06, LOFT_Y + 0.12, span.y), "furniture")
		Props.block(g, Vector3(lx1 - 0.08, LOFT_Y + 0.95, span.x), Vector3(lx1 + 0.1, LOFT_Y + 1.05, span.y), "furniture")
		var bz: float = span.x + 0.12
		while bz < span.y:
			Props.block(g, Vector3(lx1 - 0.03, LOFT_Y + 0.12, bz - 0.04), Vector3(lx1 + 0.04, LOFT_Y + 0.95, bz + 0.04), "furniture")
			bz += 0.2
	Props.ladder(g, Vector3(lx1, 0, LADDER_Z), -90, LOFT_Y, "beam")
	for side: float in [-1,1]:
		var rail_z := LADDER_Z + side*0.245
		Props.obox(g, Vector3(lx1+0.06,LOFT_Y*0.5,rail_z),Vector3(0.105,LOFT_Y,0.085),"oak_stave")
		Props.pipe(g,Vector3(lx1+0.06,LOFT_Y,rail_z),Vector3(lx1+0.06,LOFT_Y+0.71,rail_z),0.033,"brass")
		for h: float in [0.13,1.47,3.15,4.12]:
			Props.obox(g,Vector3(lx1+0.06,h,rail_z),Vector3(0.119,0.11,0.098),"iron")
			Props.cyl(g,Vector3(lx1+0.129,h,rail_z),0.025,0.025,"brass",Vector3(0,0,90))
	for side: float in [-1.0, 1.0]:
		var z := LADDER_Z + side * LOFT_GAP
		Props.block(g, Vector3(lx1 - 0.08, LOFT_Y, z - 0.06), Vector3(lx1 + 0.08, LOFT_Y + 1.16, z + 0.06), "beam")
		Props.cyl(g, Vector3(lx1, LOFT_Y + 1.18, z), 0.105, 0.07, "gilt")
		for h: float in [0.55, 1.45, 3.55, 4.14]:
			Props.cyl(g, Vector3(lx1 + 0.115, h, LADDER_Z + side * 0.2), 0.046, 0.09, "gilt")
	Props.lantern(g, Vector3(10.26, 5.98, -44.02), 7.0)
	for lc: Vector2 in LOFT_COLS:
		Props.cyl(g, Vector3(lc.x, LOFT_Y * 0.5, lc.y), 0.17, LOFT_Y - 0.5, "stucco_trim")
		Props.block(g, Vector3(lc.x - 0.24, 0, lc.y - 0.24), Vector3(lc.x + 0.24, 0.3, lc.y + 0.24), "stone")
		Props.block(g, Vector3(lc.x - 0.26, LOFT_Y - 0.5, lc.y - 0.26), Vector3(lc.x + 0.26, LOFT_Y - 0.3, lc.y + 0.26), "stucco_trim")
	var oc: Node3D = Props.group(g, "Organ", Vector3(x0 + 0.5, LOFT_Y, AXIS_Z))
	Props.block(oc, Vector3(-0.4, 0, -1.9), Vector3(0.45, 1.1, 1.9), "furniture")
	Props.block(oc, Vector3(-0.45, 1.1, -2.0), Vector3(0.1, 2.9, 2.0), "furniture")
	Props.block(oc, Vector3(-0.5, 2.9, -2.1), Vector3(0.2, 3.1, 2.1), "gilt")
	for k: int in 15:
		var pz: float = -1.75 + float(k) * 0.25
		var ph: float = 1.0 + 0.9 * (1.0 - absf(float(k) - 7.0) / 7.0)
		Props.cyl(oc, Vector3(0.18, 1.1 + ph * 0.5 + 0.3, pz), 0.085, ph, "tin")
		Props.cone(oc, Vector3(0.18, 1.25, pz), 0.085, 0.3, "tin", Vector3(180, 0, 0))
	Props.block(oc, Vector3(0.45, 0.75, -0.6), Vector3(0.75, 0.82, 0.6), "walnut")
	# the font: a stone bowl on a shaft, a wooden lid with an iron ring
	Props.cyl(g, Vector3(FONT.x, 0.12, FONT.y), 0.45, 0.24, "stone")
	Props.cyl(g, Vector3(FONT.x, 0.5, FONT.y), 0.2, 0.55, "stone")
	Props.cyl(g, Vector3(FONT.x, 0.88, FONT.y), 0.44, 0.24, "stone")
	Props.cyl(g, Vector3(FONT.x, 1.03, FONT.y), 0.4, 0.06, "furniture")
	Props.cone(g, Vector3(FONT.x, 1.2, FONT.y), 0.3, 0.3, "furniture")
	# the pulpit: an octagonal basket on a column, its stair up along the north wall, the sounding board above
	var pg: Node3D = Props.group(g, "Pulpit", Vector3(PULPIT.x, 0, PULPIT.y))
	Props.cyl(pg, Vector3(0, 0.9, 0), 0.22, 1.8, "stone")
	var basket: MeshInstance3D = Props.hexcol(pg, Vector3(0, 2.45, 0), 0.62, 1.1, "furniture")
	basket.mesh = _octagon()
	Props.cone(pg, Vector3(0, 1.75, 0), 0.62, 0.35, "furniture", Vector3(180, 0, 0))
	var rim: MeshInstance3D = Props.hexcol(pg, Vector3(0, 3.02, 0), 0.68, 0.08, "gilt")
	rim.mesh = _octagon()
	var board: MeshInstance3D = Props.hexcol(pg, Vector3(0.0, 5.2, -0.15), 0.85, 0.14, "furniture")
	board.mesh = _octagon()
	Props.cone(pg, Vector3(0.0, 5.55, -0.15), 0.6, 0.6, "gilt")
	Props.block(pg, Vector3(-0.3, 3.0, -0.88), Vector3(0.3, 5.15, -0.82), "furniture")
	for k2: int in 6:   # the pulpit stair, climbing west along the wall
		var sx: float = -0.7 - float(k2) * 0.28
		Props.block(pg, Vector3(sx - 0.28, 0, -0.85), Vector3(sx, 1.9 - float(k2) * 0.3, -0.25), "furniture")
	# the stations of the way: small framed dark panels between the windows on both walls
	for sx2: float in [14.5, 17.6]:
		Props.painting(g, Vector3(sx2, 2.6, z0 + 0.003), 180.0, 0.5, 0.65, "stilllife", int(sx2), "gilt")
	for sx3: float in [8.6, 13.45, 23.05]:
		Props.painting(g, Vector3(sx3, 2.6, z1 - 0.003), 0.0, 0.5, 0.65, "stilllife", int(sx3) + 7, "gilt")
	Props.lantern(g, Vector3(4.7, 3.0, AXIS_Z), 5.45)
	Props.lantern(g, Vector3(12.2, 2.45, -51.22), LOFT_Y - 0.2)
	Props.strut(g, Vector3(10.6, LOFT_Y - 0.2, -51.22), Vector3(12.25, LOFT_Y - 0.2, -51.22), 0.09, "iron")
	# the lamps: two iron chandeliers of candles on long chains
	for lx: float in [12.8, 19.6]:
		_chandelier(g, Vector3(lx, 3.95, AXIS_Z), 7.9)
	# the crypt flight: stone treads, the parapet's coping, the iron rail, the gate's stone jambs
	var st: Rect2 = STAIR
	var steps: int = 16
	for i: int in steps:
		var xa: float = st.position.x + st.size.x * float(i) / float(steps)
		var xb: float = st.position.x + st.size.x * float(i + 1) / float(steps)
		var ty: float = CY * (float(i) + 0.5) / float(steps)
		Props.block(g, Vector3(xa, ty - 0.2, st.position.y), Vector3(xb + 0.02, ty, st.end.y), "cellar_floor")
	Props.block(g, Vector3(st.position.x, 0.95, st.end.y - 0.04), Vector3(st.end.x, 1.05, st.end.y + 0.34), "stucco_trim")
	Props.block(g, Vector3(st.position.x - 0.05, 0.0, st.end.y - 0.05), Vector3(st.position.x + 0.15, 2.6, st.end.y + 0.35), "stucco_trim")
	Props.block(g, Vector3(st.position.x - 0.05, 2.45, z0), Vector3(st.position.x + 0.15, 2.65, st.end.y + 0.35), "stucco_trim")
	Props.railing(g, Vector3(st.position.x + 0.3, -0.16, z0 + 0.12), Vector3(st.end.x - 0.1, CY + 0.05, z0 + 0.12), 0.9, "iron", 1.5)
	# the screen on the parapet: wrought-iron bars with spear heads between two rails, a scroll every few bars
	var sz0: float = st.end.y + 0.15
	Props.block(g, Vector3(st.position.x + 0.15, 1.05, sz0 - 0.025), Vector3(st.end.x, 1.1, sz0 + 0.025), "iron")
	Props.block(g, Vector3(st.position.x + 0.15, 2.3, sz0 - 0.025), Vector3(st.end.x, 2.35, sz0 + 0.025), "iron")
	var bx2: float = st.position.x + 0.3
	var bi: int = 0
	while bx2 < st.end.x - 0.05:
		Props.block(g, Vector3(bx2 - 0.012, 1.05, sz0 - 0.012), Vector3(bx2 + 0.012, 2.5, sz0 + 0.012), "iron")
		Props.obox(g, Vector3(bx2, 2.55, sz0), Vector3(0.05, 0.05, 0.03), "iron", Vector3(0, 0, 45))
		if bi % 4 == 2:
			Props.obox(g, Vector3(bx2 + 0.1, 1.7, sz0), Vector3(0.012, 0.36, 0.012), "iron", Vector3(0, 0, 32))
			Props.obox(g, Vector3(bx2 + 0.1, 1.7, sz0), Vector3(0.012, 0.36, 0.012), "iron", Vector3(0, 0, -32))
		bx2 += 0.16
		bi += 1
	# the east end's parapet (KryptaWellE): its coping, a corner post, the same screen running north to the wall
	var sx0: float = st.end.x + 0.15
	Props.block(g, Vector3(st.end.x - 0.04, 0.95, z0), Vector3(st.end.x + 0.34, 1.05, st.end.y + 0.34), "stucco_trim")
	Props.block(g, Vector3(sx0 - 0.04, 0.95, sz0 - 0.04), Vector3(sx0 + 0.04, 2.62, sz0 + 0.04), "iron")
	Props.block(g, Vector3(sx0 - 0.025, 1.05, z0), Vector3(sx0 + 0.025, 1.1, sz0), "iron")
	Props.block(g, Vector3(sx0 - 0.025, 2.3, z0), Vector3(sx0 + 0.025, 2.35, sz0), "iron")
	var bz2: float = z0 + 0.12
	var bj: int = 0
	while bz2 < sz0 - 0.08:
		Props.block(g, Vector3(sx0 - 0.012, 1.05, bz2 - 0.012), Vector3(sx0 + 0.012, 2.5, bz2 + 0.012), "iron")
		Props.obox(g, Vector3(sx0, 2.55, bz2), Vector3(0.03, 0.05, 0.05), "iron", Vector3(45, 0, 0))
		if bj % 4 == 2:
			Props.obox(g, Vector3(sx0, 1.7, bz2 + 0.1), Vector3(0.012, 0.36, 0.012), "iron", Vector3(32, 0, 0))
			Props.obox(g, Vector3(sx0, 1.7, bz2 + 0.1), Vector3(0.012, 0.36, 0.012), "iron", Vector3(-32, 0, 0))
		bz2 += 0.16
		bj += 1
	# under the parapet, the floor's edge over the flight's foot: a stone lintel down to the crypt's ceiling. It hides
	# the slab's cut and makes the step from the well into the crypt read as a doorway.
	Props.block(g, Vector3(st.end.x - 0.03, VAULT_Y - 0.1, st.position.y), Vector3(st.end.x + 0.3, 0.0, st.end.y), "cellar_stone")
	Props.block(g, Vector3(st.end.x - 0.06, VAULT_Y - 0.16, st.position.y), Vector3(st.end.x + 0.02, VAULT_Y - 0.1, st.end.y), "stone")
	# the tower base: the bell ropes through the boards, a ladder up, a heap of hymn books, the ceiling's joists
	var tcx: float = TOWER.get_center().x
	Props.block(g, Vector3(TOWER.position.x + W, 5.45, TOWER.position.y + W), Vector3(x0 - 0.6, 5.6, TOWER.end.y - W), "floorboards")
	for jz: float in [-48.4, -47.4, -46.4, -45.4]:
		Props.block(g, Vector3(TOWER.position.x + W, 5.2, jz - 0.08), Vector3(x0 - 0.6, 5.45, jz + 0.08), "beam")
	for rz: float in [-47.3, -46.2]:
		Props.cyl(g, Vector3(tcx - 1.5, 3.4, rz), 0.02, 4.1, "rope")
		Props.cyl(g, Vector3(tcx - 1.5, 1.3, rz), 0.045, 0.6, "cloth_red")
	# This corner has no landing above. A votive panel replaces the old
	# decorative ladder to the closed ceiling. Direct players to the real loft.
	var panel := Props.group(g, "BelfryRegister", Vector3(TOWER.position.x + W, 0, -48.48), 90)
	Props.obox(panel, Vector3(0,1.73,0.06), Vector3(1.03,1.6,0.09), "walnut")
	for side: float in [-1, 1]:
		Props.obox(panel, Vector3(side*0.49,1.73,0.13), Vector3(0.12,1.75,0.13), "furniture")
		Props.strut(panel, Vector3(0.55*side,2.55,0.12), Vector3(0,2.98,0.12),0.11,"oak_stave")
		Props.cyl(panel, Vector3(0.48*side,1,0.204),0.037,0.018,"gilt",Vector3(90,0,0))
	for h: float in [0.94,1.31,2.48]:
		Props.obox(panel, Vector3(0,h,0.14),Vector3(1.15,0.072,0.18),"oak_stave")
		Props.obox(panel, Vector3(0,h,0.235),Vector3(1.14,0.018,0.015),"brass")
	Props.obox(panel, Vector3(0,2.68,0.11), Vector3(0.054,0.57,0.06), "brass")
	Props.obox(panel, Vector3(0,2.75,0.11), Vector3(0.305,0.048,0.06), "brass")
	Props.obox(panel, Vector3(0,1.93,0.119),Vector3(0.84,0.99,0.03),"char")
	Props.stencil(panel,Vector3(0,2.26,0.144),180,"1914   +   1918",24,Color("d3b37e"))
	for i in 4:
		Props.stencil(panel,Vector3(0,2.065-0.135*i,0.144),180,["K. HELLER","G. WIRTH","E. KLEIN","J. HARTMANN"][i],20,Color("ead7af"))
	Props.stencil(panel,Vector3(0,1.115,0.12),180,"LOFT IN NAVE",24,Color("ffdb97"))
	for hb: int in 7:
		Props.obox(g, Vector3(tcx - 0.9 + float(hb % 3) * 0.12, 0.05 + float(hb / 3) * 0.06, -45.0 + float(hb) * 0.05), Vector3(0.18, 0.05, 0.13), "leather", Vector3(0, hb * 23, 0))


static func _pew(g: Node3D, px: float, zr: Vector2, broken: bool, blk: int) -> void:
	var pg: Node3D = Props.group(g, "Pew", Vector3(px, 0, (zr.x + zr.y) * 0.5))
	var half: float = (zr.y - zr.x) * 0.5
	if broken:
		pg.rotation = Vector3(0, deg_to_rad(5.0 if blk == 0 else -5.0), deg_to_rad(-67.0))
		pg.position.y = 0.49
		pg.position.x -= 0.12
	# The book shelf sits behind the sloped back. The congregation faces east.
	Props.block(pg, Vector3(0.05, 0.41, -half), Vector3(0.5, 0.47, half), "furniture")
	Props.obox(pg, Vector3(0.064, 0.7, 0), Vector3(0.055, 0.54, half * 2.0), "oak_stave", Vector3(0, 0, 9))
	Props.block(pg, Vector3(-0.035, 0.94, -half), Vector3(0.1, 0.995, half), "furniture")
	Props.block(pg, Vector3(-0.12, 0.63, -half), Vector3(0.05, 0.67, half), "furniture")
	Props.block(pg, Vector3(0.11, 0.1, -half), Vector3(0.18, 0.23, half), "walnut")
	for s: float in [-1.0, 1.0]:
		var end := Props.group(pg, "OakEnd", Vector3(0, 0, half * s))
		Props.block(end, Vector3(-0.02, 0, -0.05), Vector3(0.5, 0.11, 0.05), "walnut")
		Props.block(end, Vector3(0, 0.11, -0.035), Vector3(0.47, 0.6, 0.035), "oak_stave")
		Props.block(end, Vector3(0, 0.6, -0.035), Vector3(0.19, 0.95, 0.035), "furniture")
		Props.strut(end, Vector3(0.14, 0.87, 0), Vector3(0.47, 0.58, 0), 0.08, "walnut")
		Props.cyl(end, Vector3(0.085, 0.95, 0), 0.112, 0.094, "walnut", Vector3(90, 0, 0))
		Props.cyl(end, Vector3(0.085, 0.95, s * 0.05), 0.05, 0.012, "brass", Vector3(90, 0, 0))
		Props.obox(end, Vector3(0.235, 0.345, s * 0.042), Vector3(0.28, 0.28, 0.018), "walnut", Vector3(0, 0, 45))
		Props.obox(end, Vector3(0.235, 0.345, s * 0.055), Vector3(0.125, 0.125, 0.014), "gilt", Vector3(0, 0, 45))
	if broken:   # splinters where it snapped
		Props.obox(pg, Vector3(0.25, 0.47, half * 0.3), Vector3(0.4, 0.04, 0.3), "planks", Vector3(0, 20, 18))


## A barrel vault along x over a nave: segments of a half ellipse (half width hw, rise rh) springing at y0, z centred cz.
static func _vault_x(g: Node3D, xa: float, xb: float, cz: float, y0: float, hw: float, rh: float, thick: float, key: String, segs: int) -> void:
	for i: int in segs:
		var t0: float = PI * float(i) / float(segs)
		var t1: float = PI * float(i + 1) / float(segs)
		var p0: Vector2 = Vector2(cz + cos(t0) * hw, y0 + sin(t0) * rh)
		var p1: Vector2 = Vector2(cz + cos(t1) * hw, y0 + sin(t1) * rh)
		var mid: Vector2 = (p0 + p1) * 0.5
		var phi: float = -rad_to_deg(atan2(p1.y - p0.y, p1.x - p0.x))
		Props.obox(g, Vector3((xa + xb) * 0.5, mid.y + thick * 0.5, mid.x), Vector3(xb - xa, thick, p0.distance_to(p1) + 0.02), key, Vector3(phi, 0, 0))


## A rib across the vault at x (a band of stucco under the barrel).
static func _rib_x(g: Node3D, x: float, cz: float, y0: float, hw: float, rh: float, key: String) -> void:
	var segs: int = 10
	for i: int in segs:
		var t0: float = PI * float(i) / float(segs)
		var t1: float = PI * float(i + 1) / float(segs)
		var p0: Vector2 = Vector2(cz + cos(t0) * (hw - 0.03), y0 + sin(t0) * (rh - 0.06))
		var p1: Vector2 = Vector2(cz + cos(t1) * (hw - 0.03), y0 + sin(t1) * (rh - 0.06))
		var mid: Vector2 = (p0 + p1) * 0.5
		var phi: float = -rad_to_deg(atan2(p1.y - p0.y, p1.x - p0.x))
		Props.obox(g, Vector3(x, mid.y, mid.x), Vector3(0.3, 0.1, p0.distance_to(p1) + 0.02), key, Vector3(phi, 0, 0))


## A barrel vault along z over a tunnel (the same half ellipse turned).
static func _vault_z(g: Node3D, za: float, zb: float, cx: float, y0: float, hw: float, rh: float, thick: float, key: String, segs: int) -> void:
	for i: int in segs:
		var t0: float = PI * float(i) / float(segs)
		var t1: float = PI * float(i + 1) / float(segs)
		var p0: Vector2 = Vector2(cx + cos(t0) * hw, y0 + sin(t0) * rh)
		var p1: Vector2 = Vector2(cx + cos(t1) * hw, y0 + sin(t1) * rh)
		var mid: Vector2 = (p0 + p1) * 0.5
		var psi: float = rad_to_deg(atan2(p1.y - p0.y, p1.x - p0.x))
		Props.obox(g, Vector3(mid.x, mid.y + thick * 0.5, (za + zb) * 0.5), Vector3(p0.distance_to(p1) + 0.02, thick, zb - za), key, Vector3(0, 0, psi))


## Turned centre, two suspended hoops, candle cups and drops.
static func _chandelier(g: Node3D, c: Vector3, ceil_y: float) -> void:
	var lamp: Node3D = Props.group(g, "Chandelier", c)
	Props.cyl(lamp, Vector3.UP * (ceil_y - c.y) * 0.5, 0.019, ceil_y - c.y, "iron")
	_lathe(lamp, Vector3.ZERO, [[0.01, -0.54], [0.09, -0.36], [0.05, -0.25], [0.18, -0.08],
		[0.18, 0.02], [0.08, 0.13], [0.04, 0.65], [0.12, 0.79], [0.04, 0.94]], 12, "brass")
	_hoop(lamp, Vector3.ZERO, 0.84, 0.044, "iron")
	_hoop(lamp, Vector3.DOWN * 0.13, 0.84, 0.019, "brass")
	_hoop(lamp, Vector3.UP * 0.76, 0.23, 0.024, "gilt")
	for k: int in 12:
		var arm: Node3D = Props.group(lamp, "Arm", Vector3.ZERO, k * 30.0)
		var tip: Vector3 = Vector3(0.84, 0, 0)
		if k % 3 == 0:
			Props.strut(arm, Vector3(0.21, 0.78, 0), tip, 0.026, "brass")
			Props.strut(arm, Vector3.ZERO, tip, 0.04, "iron")
		Props.cyl(arm, tip + Vector3.DOWN * 0.07, 0.026, 0.23, "brass")
		Props.cone(arm, tip + Vector3.DOWN * 0.24, 0.05, 0.16, "gilt", Vector3(180, 0, 0))
		Props.cyl(arm, tip + Vector3.UP * 0.05, 0.092, 0.036, "brass")
		var wax: float = 0.18 if k % 2 else 0.28
		Props.cyl(arm, tip + Vector3.UP * (0.06 + wax * 0.5), 0.038, wax, "altar_cloth")
		Props._noshadow(Props.ball(arm, tip + Vector3.UP * (0.11 + wax), Vector3(0.055, 0.12, 0.055), "candle"))


static func _hoop(g: Node3D, pos: Vector3, radius: float, tube: float, key: String, vertical: bool = false) -> void:
	var ring := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = radius - tube
	tm.outer_radius = radius + tube
	tm.rings = 32
	tm.ring_segments = 6
	ring.mesh = tm
	ring.material_override = Mats.get_mat(key)
	ring.position = pos
	if vertical:
		ring.rotation.x = PI * 0.5
	ring.set_meta("batch", true)
	g.add_child(ring)


## The chancel: its floor, vault, the altar with its cloth, candlesticks and crucifix-free cross of plain gilt lines,
## the painted reredos (three panels in gilt frames, columns, a broken pediment), the altar rail, wall candles.
static func _dress_chancel(d: Node3D) -> void:
	var g: Node3D = Props.group(d, "ChurchChancel", Vector3.ZERO)
	var x0: float = NAVE.end.x - W
	var x1: float = CHANCEL.end.x - W
	var z0: float = CHANCEL.position.y + W
	var z1: float = CHANCEL.end.y - W
	Props._noshadow(Props.block(g, Vector3(x0, CHANCEL_Y, z0), Vector3(x1, CHANCEL_Y + 0.02, z1), "cellar_floor"))
	Props._noshadow(Props.block(g, Vector3(x0 + 0.4, CHANCEL_Y + 0.02, AXIS_Z - 0.6), Vector3(ALTAR.position.x - 0.1, CHANCEL_Y + 0.03, AXIS_Z + 0.6), "runner"))
	Props.block(g, Vector3(x0 - 0.8, 0.0, -49.0), Vector3(x0, 0.15, -44.6), "stone")
	_vault_x(g, x0, x1, AXIS_Z, 5.9, (z1 - z0) * 0.5, 0.9, 0.14, "plaster_upper", 10)
	Props.block(g, Vector3(x0, 5.75, z0), Vector3(x1, 5.9, z0 + 0.2), "stucco_trim")
	Props.block(g, Vector3(x0, 5.75, z1 - 0.2), Vector3(x1, 5.9, z1), "stucco_trim")
	# the chancel arch: a stone surround on the nave's side
	var ag: Node3D = Props.group(g, "ChancelArch", Vector3(x0 - 0.01, 0, AXIS_Z), 90.0)
	for sz: float in [-2.3, 2.3]:
		Props.block(ag, Vector3(sz - 0.18, 0, -0.08), Vector3(sz + 0.18, 4.0, 0.0), "stucco_trim")
	_round_arch_local(ag, Vector3(0, 4.0, -0.04), 2.2, 0.32, 0.14, "stucco_trim")
	_round_arch_local(ag, Vector3(0, 4.0, -0.13), 2.29, 0.048, 0.04, "gilt")
	for sz: float in [-2.315, 2.315]:
		Props.cyl(ag, Vector3(sz, 2, -0.115), 0.058, 4, "gilt")
		for y: float in [0.2, 3.91]:
			Props.obox(ag, Vector3(sz, y, -0.11), Vector3(0.46, 0.15, 0.36), "stucco_trim")
	# the altar: stone with a linen cloth, a frontal of dark paint and gilt bars, six candlesticks, a plain cross
	var a: Rect2 = ALTAR
	var ay: float = CHANCEL_Y
	Props.block(g, Vector3(a.position.x, ay, a.position.y), Vector3(a.end.x, ay + 1.0, a.end.y), "stone")
	Props.block(g, Vector3(a.position.x - 0.05, ay + 1.0, a.position.y - 0.05), Vector3(a.end.x + 0.05, ay + 1.06, a.end.y + 0.05), "stucco_trim")
	Props.block(g, Vector3(a.position.x - 0.07, ay + 0.55, a.position.y - 0.02), Vector3(a.position.x - 0.03, ay + 1.06, a.end.y + 0.02), "altar_cloth")
	Props.block(g, Vector3(a.position.x - 0.08, ay + 0.08, a.position.y + 0.25), Vector3(a.position.x - 0.06, ay + 0.55, a.end.y - 0.25), "church_paint")
	for fz: float in [a.position.y + 0.6, AXIS_Z, a.end.y - 0.6]:
		Props.block(g, Vector3(a.position.x - 0.09, ay + 0.12, fz - 0.03), Vector3(a.position.x - 0.07, ay + 0.5, fz + 0.03), "gilt")
	Props.block(g, Vector3(a.position.x + 0.05, ay + 1.06, a.position.y - 0.04), Vector3(a.end.x - 0.05, ay + 1.08, a.end.y + 0.04), "altar_cloth")
	for k: int in 6:
		var cz: float = lerpf(a.position.y + 0.15, a.end.y - 0.15, float(k) / 5.0)
		if absf(cz - AXIS_Z) < 0.3:
			continue
		var hh: float = 0.42 + 0.16 * (1.0 - absf(cz - AXIS_Z) / 1.2)
		var cp: Vector3 = Vector3(a.end.x - 0.25, ay + 1.08, cz)
		Props.cyl(g, cp + Vector3(0, 0.04, 0), 0.07, 0.08, "brass")
		Props.cyl(g, cp + Vector3(0, hh * 0.5, 0), 0.025, hh, "brass")
		Props.cyl(g, cp + Vector3(0, hh + 0.12, 0), 0.028, 0.24, "altar_cloth")
		Props._noshadow(Props.ball(g, cp + Vector3(0, hh + 0.28, 0), Vector3(0.035, 0.07, 0.035), "candle"))
	# a plain gilt cross on the altar's step
	Props.block(g, Vector3(a.end.x - 0.25, ay + 1.08, AXIS_Z - 0.12), Vector3(a.end.x - 0.15, ay + 1.16, AXIS_Z + 0.12), "gilt")
	Props.block(g, Vector3(a.end.x - 0.22, ay + 1.16, AXIS_Z - 0.025), Vector3(a.end.x - 0.18, ay + 1.86, AXIS_Z + 0.025), "gilt")
	Props.block(g, Vector3(a.end.x - 0.22, ay + 1.56, AXIS_Z - 0.2), Vector3(a.end.x - 0.18, ay + 1.61, AXIS_Z + 0.2), "gilt")
	# the reredos: a dark varnished frame on the east wall, three painted panels, four columns, a broken pediment
	var rx: float = x1 - 0.37   # (local -Z faces the room: the frame's back, local z 0.35, stands on the wall)
	var rg: Node3D = Props.group(g, "Reredos", Vector3(rx, CHANCEL_Y, AXIS_Z), 90.0)
	Props.block(rg, Vector3(-1.8, 1.0, 0.0), Vector3(1.8, 4.3, 0.35), "furniture")
	for pz: Array in [[-1.15, 0.85, 1.6], [0.0, 1.05, 2.3], [1.15, 0.85, 1.6]]:
		var pw: float = float(pz[1])
		var phh: float = float(pz[2])
		var py: float = 1.3 + phh * 0.5 + (0.35 if absf(float(pz[0])) < 0.1 else 0.55)
		Props.block(rg, Vector3(float(pz[0]) - pw * 0.5 - 0.06, py - phh * 0.5 - 0.06, -0.04), Vector3(float(pz[0]) + pw * 0.5 + 0.06, py + phh * 0.5 + 0.06, 0.0), "gilt")
		Props._noshadow(Props.block(rg, Vector3(float(pz[0]) - pw * 0.5, py - phh * 0.5, -0.05), Vector3(float(pz[0]) + pw * 0.5, py + phh * 0.5, -0.04), "church_paint"))
		# Recessed triptych: a starburst above an arched niche and a
		# pleated mantle. Each side panel looks towards the centre.
		var panel := Props.group(rg, "Niche", Vector3(pz[0], py, -0.062), 180)
		var halo := Vector3(0, phh * 0.235, 0.02)
		_round_arch_local(panel, halo, pw * 0.385, 0.036, 0.035, "gilt")
		for side: float in [-1.0, 1.0]:
			Props.cyl(panel, Vector3(side * pw * 0.402, -phh * 0.108, 0.02), 0.019, phh * 0.69, "gilt")
		for ray: int in 16:
			var angle: float = TAU * ray / 16.0
			var v := Vector3(cos(angle), sin(angle), 0)
			Props.strut(panel, halo + v * pw * 0.17, halo + v * pw * (0.33 if ray % 2 == 0 else 0.26), 0.018, "gilt")
		_hoop(panel, halo, pw * 0.17, 0.017, "glass_amber", true)
		_pane(panel, halo + Vector3.BACK * 0.024, pw * 0.095, phh * 0.074, "paint_cream")
		Props.ball(panel, Vector3(0, phh * 0.085, 0.058), Vector3(pw * 0.35, phh * 0.17, 0.1), "altar_cloth")
		for pleat: int in range(-2, 3):
			var dx: float = pw * pleat * 0.056
			Props.strut(panel, Vector3(dx, phh * 0.085, 0.05), Vector3(dx * 1.95, -phh * 0.4, 0.062),
				pw * 0.102, "altar_cloth" if pleat % 2 == 0 else "paint_cream", true)
		Props.strut(panel, Vector3(-pw * 0.14, phh * 0.09, 0.115), Vector3(pw * 0.15, -phh * 0.1, 0.123), 0.056, "gilt")
	for cx: float in [-1.65, -0.62, 0.62, 1.65]:
		Props.cyl(rg, Vector3(cx, 2.65, -0.12), 0.09, 2.7, "oak_stave")
		Props.block(rg, Vector3(cx - 0.13, 3.95, -0.25), Vector3(cx + 0.13, 4.1, 0.0), "gilt")
		Props.block(rg, Vector3(cx - 0.13, 1.25, -0.25), Vector3(cx + 0.13, 1.35, 0.0), "gilt")
	Props.block(rg, Vector3(-1.95, 4.1, -0.3), Vector3(1.95, 4.3, 0.35), "furniture")
	for s: float in [-1.0, 1.0]:
		Props.obox(rg, Vector3(s * 1.25, 4.6, -0.1), Vector3(1.2, 0.16, 0.4), "furniture", Vector3(0, 0, -s * 22.0))
	Props.ball(rg, Vector3(0, 4.62, -0.1), Vector3(0.3, 0.3, 0.3), "gilt")
	Props.block(rg, Vector3(-0.025, 4.75, -0.12), Vector3(0.025, 5.35, -0.08), "gilt")
	Props.block(rg, Vector3(-0.2, 5.1, -0.12), Vector3(0.2, 5.15, -0.08), "gilt")
	# the altar rail across the chancel at the step, with its gate open; wall sconces with candles either side
	var rail_x: float = RAIL_X
	for seg: Vector2 in [Vector2(z0, AXIS_Z - RAIL_GAP), Vector2(AXIS_Z + RAIL_GAP, z1)]:
		Props.block(g, Vector3(rail_x - 0.08, CHANCEL_Y + 0.85, seg.x), Vector3(rail_x + 0.08, CHANCEL_Y + 0.92, seg.y), "furniture")
		var bz: float = seg.x + 0.08
		while bz < seg.y:
			Props.cyl(g, Vector3(rail_x, CHANCEL_Y + 0.42, bz), 0.035, 0.85, "furniture")
			bz += 0.18
	for wz: float in [z1 - 0.06]:   # (the north wall keeps clear: PerkSpot_Church stands there)
		for wx: float in [26.2, 28.4]:
			var sc: Vector3 = Vector3(wx, 2.3, wz)
			Props.block(g, sc + Vector3(-0.06, -0.12, -0.03), sc + Vector3(0.06, 0.08, 0.03), "brass")
			Props.cyl(g, sc + Vector3(0, 0.16, (0.12 if wz < AXIS_Z else -0.12)), 0.025, 0.2, "altar_cloth")
			Props._noshadow(Props.ball(g, sc + Vector3(0, 0.3, (0.12 if wz < AXIS_Z else -0.12)), Vector3(0.03, 0.06, 0.03), "candle"))
	# votive candles guttered on the chancel step's south end and wax run onto the floor
	for vk: int in 9:
		var vp: Vector3 = Vector3(x0 - 0.5 + float(vk % 3) * 0.14, 0.15, -44.9 - float(vk / 3) * 0.15)
		Props.cyl(g, vp + Vector3(0, 0.05, 0), 0.03, 0.1 - float(vk % 2) * 0.04, "altar_cloth")
		if vk % 3 != 1:
			Props._noshadow(Props.ball(g, vp + Vector3(0, 0.13, 0), Vector3(0.022, 0.045, 0.022), "candle"))


## The stained glass: each tall window a round-headed stone surround on both faces, iron bars, and panes of coloured
## glass in a pattern (a pale quarry ground, a jewel-coloured medallion, a border); emissive, so it glows from outside
## at night and from inside against the dark.
static func _dress_glass(g: Node3D) -> void:
	var n: Rect2 = NAVE
	for wx: float in GLASS_S:
		_glass_window(g, Vector3(wx, 0, n.end.y), 0.0, int(wx))
	for wx2: float in GLASS_N:
		_glass_window(g, Vector3(wx2, 0, n.position.y), 180.0, int(wx2) + 3)
	# A wheel of ruby glass above the porch. Repeat the stone tracery on the nave side.
	for side: float in [1.0, -1.0]:
		var rose := Props.group(g, "Rose", Vector3(15, 6.46, n.end.y - W * 0.5 + side * (W * 0.5 + 0.05)), 0.0 if side > 0.0 else 180.0)
		_hoop(rose, Vector3.ZERO, 1.06, 0.115, "stucco_trim", true)
		_hoop(rose, Vector3.FORWARD * 0.01, 1.23, 0.04, "stone", true)
		_rosette(rose, 0.98, "glass_ruby", "glass_amber", 12)
	# the chancel: one window over the reredos in the east wall and one each side over the altar
	_glass_window(g, Vector3(30.4, 0, CHANCEL.end.y), 0.0, 31, 0.55, 2.6, 5.0)
	_glass_window(g, Vector3(30.4, 0, CHANCEL.position.y), 180.0, 32, 0.55, 2.6, 5.0)
	_glass_window(g, Vector3(CHANCEL.end.x, 0, AXIS_Z), 90.0, 33, 0.45, 4.7, 5.35)
	# The tower's high windows light either end of the bell ropes.
	_glass_window(g, Vector3(TOWER.get_center().x, 0, TOWER.end.y), 0.0, 29, 0.58, 2.45, 4.38)
	_glass_window(g, Vector3(TOWER.position.x, 0, AXIS_Z), -90.0, 34, 0.45, 3.6, 4.8)


## Each sheet of leaded glass is built facing local +Z. The lead outline,
## border, petal and jewel are stepped forward so the glass never z-fights.
static func _pane(g: Node3D, c: Vector3, rx: float, ry: float, key: String, angle: float = 0.0) -> void:
	var pane := Props.cyl(g, c, rx, 0.006, key)
	pane.scale.z = 2.0 * ry
	pane.quaternion = Quaternion(Vector3.BACK, angle) * Quaternion(Vector3.RIGHT, PI / 2.0)
	Props._noshadow(pane)


static func _rosette(g: Node3D, r: float, main: String, accent: String, count: int) -> void:
	_pane(g, Vector3.ZERO, r, r, "glass_cobalt")
	_hoop(g, Vector3(0, 0, 0.03), r, 0.035 * r, "iron", true)
	for i: int in count:
		var a: float = TAU * i / count
		var axis := Vector3(cos(a), sin(a), 0)
		var p: Vector3 = axis * r * 0.56
		var w: float = r * sin(PI / count) * 0.53
		_pane(g, p + Vector3.BACK * 0.009, r * 0.38, w, "iron", a)
		_pane(g, p + Vector3.BACK * 0.018, r * 0.35, w * 0.78, main if i % 2 == 0 else accent, a)
		_pane(g, axis * r * 0.75 + Vector3.BACK * 0.027, w * 0.45, w * 0.45, "glass_pale")
	_pane(g, Vector3.BACK * 0.026, r * 0.26, r * 0.26, "iron")
	_pane(g, Vector3.BACK * 0.035, r * 0.22, r * 0.22, "glass_amber")
	_pane(g, Vector3.BACK * 0.044, r * 0.13, r * 0.13, "glass_ruby")


## One window on the wall whose outer face passes through `base` (yaw 0 = the south face, 180 the north, 90 the east).
static func _glass_window(g: Node3D, base: Vector3, yaw: float, seed_v: int, half_w: float = 0.7, sill: float = GLASS_SILL, top: float = GLASS_TOP) -> void:
	var wg: Node3D = Props.group(g, "GlassWindow", base, yaw)
	# in the group: local +Z is outward (the outer face at z 0), the inner face at z -W
	var pal: Array = [["glass_cobalt", "glass_ruby"], ["glass_ruby", "glass_amber"], ["glass_emerald", "glass_amber"], ["glass_amber", "glass_cobalt"]]
	var col: Array = pal[seed_v % pal.size()]
	for outer: bool in [true, false]:
		var side := Props.group(wg, "Tracery", Vector3(0, sill, 0.027 if outer else -W - 0.027), 0.0 if outer else 180.0)
		var h: float = top - sill
		var w: float = half_w
		# Paired shafts and a deep stone arch enclose a sheet of diamond quarries.
		for sign_x: float in [-1.0, 1.0]:
			var x: float = sign_x * (w + 0.09)
			Props.cyl(side, Vector3(x, h * 0.5, 0.035), 0.09, h, "stucco_trim")
			Props.cyl(side, Vector3(x, h, 0.035), 0.13, 0.12, "stone")
			Props.block(side, Vector3(sign_x * (w - 0.105), 0, 0.01), Vector3(sign_x * w, h, 0.016), col[1], false)
			Props.cyl(side, Vector3(sign_x * (w - 0.105), h * 0.5, 0.026), 0.019, h, "iron")
		Props.block(side, Vector3(-w - 0.22, -0.14, -0.03), Vector3(w + 0.22, 0, 0.18), "stucco_trim")
		_round_arch_local(side, Vector3(0, h, 0.048), w, 0.18, 0.14, "stucco_trim")
		_pane(side, Vector3(0, h, 0.0), w, w, col[0])
		Props.block(side, Vector3(-w, 0, 0.004), Vector3(w, h, 0.008), "glass_pale", false)
		for i: int in 7:
			var a: float = PI * i / 6.0
			var radial := Vector3(cos(a), sin(a), 0)
			var head := Vector3(0, h, 0.03)
			Props.strut(side, head, head + radial * w, 0.025, "iron")
		_pane(side, Vector3(0, h, 0.054), 0.2 * w, 0.2 * w, "glass_amber")
		var cells: int = maxi(1, roundi(h / 0.72))
		for k: int in cells:
			var y: float = h * k / cells
			var dh: float = h / cells
			for j: int in 2:
				var left: float = (w - 0.105) * (j - 1)
				var right: float = (w - 0.105) * j
				Props.strut(side, Vector3(left, y, 0.02), Vector3(right, y + dh, 0.02), 0.021, "iron")
				Props.strut(side, Vector3(right, y, 0.02), Vector3(left, y + dh, 0.02), 0.021, "iron")
				Props.obox(side, Vector3((left + right) * 0.5, y + dh * 0.5, 0.031), Vector3(0.11, 0.11, 0.009), col[0], Vector3(0, 0, 45))
		if h > 1.2:
			var med := Props.group(side, "Medallion", Vector3(0, h * 0.54, 0.056))
			_rosette(med, w * 0.79, col[0], col[1], 8)
	# snow on the outer sill
	Props._noshadow(Props.block(wg, Vector3(-half_w - 0.15, sill, 0.02), Vector3(half_w + 0.15, sill + 0.05, 0.12), "snow"))


## The crypt: the vaults on the four columns (brick groins), capitals, the founder's tomb with its slab and effigy-
## free cross, coffins on the shelves, the broken slab where the dead come up, candles, cobwebs, the tunnel's arch.
static func _dress_crypt(d: Node3D) -> void:
	var g: Node3D = Props.group(d, "ChurchCrypt", Vector3.ZERO)
	var c: Rect2 = CRYPT
	# The ceiling (brick) and the vault's arches. Each arch springs from a column's capital or a corbel on the wall and
	# spans one bay. Until 2026-12-13 four beams ran wall to wall straight through the columns: from below they read as
	# dark slabs slanting across the ceiling, with hooks of brick sticking out above the capitals.
	# The ceiling casts the moon's shadow. Nothing above it does: the yard's snow slab, the nave's flagstones and this
	# ceiling were all shadowless. So the moonlight through the nave's windows fell straight through onto the crypt
	# floor, in white, jagged patches round the broken slab. The tunnel never had this: its vault casts.
	Props.block(g, Vector3(c.position.x, VAULT_Y - 0.06, c.position.y), Vector3(c.end.x, VAULT_Y, c.end.y), "brick_cellar")
	var spring: float = -1.75   # the capitals' top
	for ax: float in [23.4, 26.6]:
		var zs: Array[float] = [c.position.y, -49.0, -44.6, c.end.y]
		for i: int in 3:
			_vault_bay_arch(g, Vector3(ax, spring, zs[i]), Vector3(ax, spring, zs[i + 1]), 0.98)
		for zw: float in [c.position.y, c.end.y]:
			var into: float = 1.0 if zw < AXIS_Z else -1.0
			Props.block(g, Vector3(ax - 0.28, spring - 0.22, minf(zw, zw + into * 0.32)), Vector3(ax + 0.28, spring, maxf(zw, zw + into * 0.32)), "stone")
	for az: float in [-49.0, -44.6]:
		var xs: Array[float] = [c.position.x, 23.4, 26.6, c.end.x]
		for i: int in 3:
			_vault_bay_arch(g, Vector3(xs[i], spring, az), Vector3(xs[i + 1], spring, az), 0.98)
		for xw: float in [c.position.x, c.end.x]:
			var inx: float = 1.0 if xw < 25.0 else -1.0
			Props.block(g, Vector3(minf(xw, xw + inx * 0.32), spring - 0.22, az - 0.28), Vector3(maxf(xw, xw + inx * 0.32), spring, az + 0.28), "stone")
	for cc: Vector2 in CRYPT_COLS:
		Props.block(g, Vector3(cc.x - 0.38, CY, cc.y - 0.38), Vector3(cc.x + 0.38, CY + 0.25, cc.y + 0.38), "stone")
		Props.block(g, Vector3(cc.x - 0.4, -1.95, cc.y - 0.4), Vector3(cc.x + 0.4, -1.75, cc.y + 0.4), "stone")
	# the coffin shelves: their colliders (KryptaShelfE/S) are not drawn, so the coffins on them floated. Now they are
	# masonry benches with a slab on top and dark burial niches in the front.
	for sh: Array in [[Vector3(c.end.x - 0.7, CY, c.position.y), Vector3(c.end.x, CY + 1.2, -49.2), true],
			[Vector3(25.2, CY, c.end.y - 0.7), Vector3(c.end.x, CY + 1.2, c.end.y), false]]:
		var lo: Vector3 = sh[0]
		var hi: Vector3 = sh[1]
		var along_z: bool = sh[2]
		Props.block(g, lo, Vector3(hi.x, hi.y - 0.08, hi.z), "cellar_stone")
		Props.block(g, Vector3(lo.x - (0.04 if along_z else 0.0), hi.y - 0.08, lo.z - (0.0 if along_z else 0.04)), Vector3(hi.x, hi.y, hi.z), "stone")
		var span: float = (hi.z - lo.z) if along_z else (hi.x - lo.x)
		var n: int = maxi(1, int(span / 1.3))
		for k: int in n:
			var m: float = (lo.z if along_z else lo.x) + span * (float(k) + 0.5) / float(n)
			if along_z:
				Props._noshadow(Props.block(g, Vector3(lo.x - 0.01, CY + 0.25, m - 0.45), Vector3(lo.x, CY + 0.8, m + 0.45), "window_dark"))
			else:
				Props._noshadow(Props.block(g, Vector3(m - 0.45, CY + 0.25, lo.z - 0.01), Vector3(m + 0.45, CY + 0.8, lo.z), "window_dark"))
	# the founder's tomb: a chest with panels, its lid cracked across, a plain cross cut in it
	var t: Rect2 = TOMB
	Props.block(g, Vector3(t.position.x, CY, t.position.y), Vector3(t.end.x, CY + 0.88, t.end.y), "stone")
	Props.obox(g, Vector3(t.get_center().x, CY + 0.94, t.position.y + 0.65), Vector3(t.size.x + 0.1, 0.12, 1.25), "stone", Vector3(0, 0, 0))
	Props.obox(g, Vector3(t.get_center().x - 0.05, CY + 0.96, t.end.y - 0.55), Vector3(t.size.x + 0.08, 0.12, 1.1), "stone", Vector3(4, 6, 0))
	Props.block(g, Vector3(t.get_center().x - 0.05, CY + 1.0, t.position.y + 0.25), Vector3(t.get_center().x + 0.05, CY + 1.02, t.end.y - 0.25), "cellar_stone")
	for pk: float in [t.position.y + 0.4, t.get_center().y, t.end.y - 0.4]:
		Props.block(g, Vector3(t.position.x - 0.02, CY + 0.2, pk - 0.25), Vector3(t.position.x, CY + 0.7, pk + 0.25), "cellar_stone")
	# coffins on the shelves (plain oak boxes, one fallen open and empty). The east shelf holds one: its two used to
	# overlap. The south shelf has one coffin clear of the arch at x 26.6, and a stone bone chest by the wall.
	_coffin(g, Vector3(c.end.x - 0.35, CY + 1.2, -50.4), 90.0, 0.55)
	_coffin(g, Vector3(27.8, CY + 1.2, c.end.y - 0.35), 0.0, 0.6)
	Props.block(g, Vector3(29.0, CY + 1.2, c.end.y - 0.6), Vector3(30.25, CY + 1.62, c.end.y - 0.08), "stone")
	Props.block(g, Vector3(28.97, CY + 1.62, c.end.y - 0.63), Vector3(30.28, CY + 1.7, c.end.y - 0.05), "cellar_stone")
	var fallen: Node3D = Props.group(g, "FallenCoffin", Vector3(29.0, CY, -42.95), 12.0)
	fallen.rotation.z = deg_to_rad(-14.0)
	Props.block(fallen, Vector3(-0.9, 0, -0.28), Vector3(0.9, 0.06, 0.28), "furniture")
	for s: float in [-0.28, 0.28]:
		Props.block(fallen, Vector3(-0.9, 0, s - 0.03), Vector3(0.9, 0.4, s + 0.03), "furniture")
	Props.obox(g, Vector3(28.2, CY + 0.05, -43.5), Vector3(1.8, 0.05, 0.6), "furniture", Vector3(0, 30, 4))
	# the broken slab the dead come up through (Spawn_KryptaTomb), with the dark hole under it
	var sp: Vector3 = Vector3(25.0, CY, AXIS_Z)
	Props._noshadow(Props.block(g, sp + Vector3(-0.5, 0.0, -0.3), sp + Vector3(0.5, 0.012, 0.3), "window_dark"))
	Props.obox(g, sp + Vector3(-0.75, 0.1, 0.0), Vector3(0.6, 0.1, 0.8), "stone", Vector3(0, 10, 18))
	Props.obox(g, sp + Vector3(0.7, 0.06, 0.15), Vector3(0.5, 0.1, 0.7), "stone", Vector3(0, -15, -12))
	# candles in the wall niches, a lantern by the flight's foot, cobwebs in the corners, the floor's puddles
	for nz: Array in [[Vector3(c.position.x + 0.02, CY + 1.45, -47.0), 90.0], [Vector3(c.position.x + 0.02, CY + 1.45, -44.0), 90.0], [Vector3(24.0, CY + 1.45, c.position.y + 0.02), 0.0]]:
		var ng: Node3D = Props.group(g, "CandleNiche", nz[0], float(nz[1]))
		Props.block(ng, Vector3(-0.25, -0.05, 0.0), Vector3(0.25, 0.0, 0.25), "stone")
		Props.block(ng, Vector3(-0.25, 0.0, 0.0), Vector3(0.25, 0.45, 0.02), "window_dark")
		Props.cyl(ng, Vector3(0, 0.07, 0.12), 0.03, 0.14, "altar_cloth")
		Props._noshadow(Props.ball(ng, Vector3(0, 0.17, 0.12), Vector3(0.025, 0.05, 0.025), "candle"))
	Props.lantern(g, Vector3(20.6, CY + 2.15, -48.4), VAULT_Y - 0.06)
	Props.lantern(g, Vector3(27.9, CY + 2.15, -44.2), VAULT_Y - 0.06)
	Props.lantern(g, Vector3(25.0, CY + 2.15, -50.6), VAULT_Y - 0.06)
	Props.cobweb(g, Vector3(c.end.x - 0.02, VAULT_Y - 0.08, c.position.y + 0.02), 0.0, 0.9)
	Props.cobweb(g, Vector3(c.position.x + 0.02, VAULT_Y - 0.08, c.end.y - 0.02), 180.0, 0.8)
	Props.puddle(g, Vector3(22.0, CY, -43.2), 1.2, 0.7, 20.0)
	# the tunnel's mouth: a brick arch with a timber lintel, the iron gate torn off its pins and leaning by it
	var mx: float = (TUN_X.x + TUN_X.y) * 0.5
	var mg: Node3D = Props.group(g, "TunnelMouth", Vector3(mx, CY, c.end.y - 0.01), 180.0)
	for sx: float in [-1.25, 1.25]:
		Props.block(mg, Vector3(sx - 0.15, 0, 0.0), Vector3(sx + 0.15, 2.4, 0.12), "brick_cellar")
	_round_arch_local(mg, Vector3(0, 1.95, 0.06), 1.1, 0.24, 0.14, "brick_cellar")
	var gate: Node3D = Props.group(g, "TornGate", Vector3(TUN_X.y + 0.5, CY, c.end.y - 0.35), 25.0)
	gate.rotation.z = deg_to_rad(-12.0)
	for gx: float in [0.0, 0.2, 0.4, 0.6, 0.8]:
		Props.block(gate, Vector3(gx - 0.015, 0.05, -0.015), Vector3(gx + 0.015, 1.9, 0.015), "rust")
	for gy: float in [0.15, 1.0, 1.8]:
		Props.block(gate, Vector3(-0.03, gy, -0.02), Vector3(0.83, gy + 0.05, 0.02), "rust")


## A brick arch from a to b (a transverse rib of the crypt's vault): blocks of brick along a half ellipse.
static func _vault_bay_arch(g: Node3D, a: Vector3, b: Vector3, rise: float) -> void:
	var segs: int = 10
	var prev: Vector3 = a
	var along_x: bool = absf(b.x - a.x) > absf(b.z - a.z)
	for i: int in segs:
		var t: float = float(i + 1) / float(segs)
		var p: Vector3 = a.lerp(b, t) + Vector3(0, rise * sin(t * PI), 0)
		var mid: Vector3 = (prev + p) * 0.5
		var seg_len: float = prev.distance_to(p)
		if along_x:
			Props.obox(g, mid, Vector3(seg_len + 0.04, 0.3, 0.42), "brick_cellar", Vector3(0, 0, rad_to_deg(atan2(p.y - prev.y, p.x - prev.x))))
		else:
			Props.obox(g, mid, Vector3(0.42, 0.3, seg_len + 0.04), "brick_cellar", Vector3(-rad_to_deg(atan2(p.y - prev.y, p.z - prev.z)), 0, 0))
		prev = p


static func _coffin(g: Node3D, pos: Vector3, yaw: float, w: float) -> void:
	var cg: Node3D = Props.group(g, "Coffin", pos, yaw)
	Props.block(cg, Vector3(-0.95, 0, -w * 0.5), Vector3(0.95, 0.42, w * 0.5), "furniture")
	Props.block(cg, Vector3(-0.98, 0.42, -w * 0.5 - 0.03), Vector3(0.98, 0.5, w * 0.5 + 0.03), "beam")
	for hx: float in [-0.5, 0.5]:
		Props.block(cg, Vector3(hx - 0.08, 0.18, -w * 0.5 - 0.035), Vector3(hx + 0.08, 0.22, -w * 0.5), "iron")
	Props.block(cg, Vector3(-0.03, 0.5, -0.15), Vector3(0.03, 0.51, 0.15), "brass")
	Props.block(cg, Vector3(-0.12, 0.5, -0.03), Vector3(0.12, 0.51, 0.03), "brass")


## The tunnel: brick barrel vaults, timber props every few metres, lanterns on hooks, puddles and a runnel of water,
## rubble, the store chamber's barrels, crates and a smuggler's bench, the niche's fall of stone and earth.
## The chamber's east wall stays bare at z -18.2 .. -15.8 (WALL_SPOT: a chalk wall-buy goes there).
static func _dress_tunnel(d: Node3D) -> void:
	var g: Node3D = Props.group(d, "SmugglersTunnel", Vector3.ZERO)
	var t0: float = TUN_X.x
	var t1: float = TUN_X.y
	var cx: float = (t0 + t1) * 0.5
	var hw: float = (t1 - t0) * 0.5
	var ch: Rect2 = CHAMBER
	var nz: float = CRYPT.end.y + W
	# the vaults (springing at 1.75 m, crown 2.55) and the flat brick soffit above them that hides the slab
	for run: Vector2 in [Vector2(nz, ch.position.y), Vector2(ch.end.y, -0.15)]:
		# (the south run's vault stops short of the Old Cellar's door: a flat soffit over the doorway's last metre)
		_vault_z(g, run.x, run.y if run.y < -1.0 else -1.0, cx, CY + 1.75, hw, 0.8, 0.12, "brick_cellar", 8)
		Props._noshadow(Props.block(g, Vector3(t0, VAULT_Y - 0.06, run.x), Vector3(t1, VAULT_Y, run.y), "brick_cellar"))
		# a damp gutter down the east side, and rubble here and there
		Props._noshadow(Props.block(g, Vector3(t1 - 0.3, CY, run.x), Vector3(t1 - 0.12, CY + 0.012, run.y), "puddle"))
		# timber props every 3.2 m (the posts stand against the walls, the cap seated in the haunches, above head height)
		var z: float = run.x + 1.6
		while z < run.y - 0.8:
			Props.pit_prop(g, Vector3(cx, CY, z), 0.0, t1 - t0 - 0.05, 2.05, "beam")   # cap 1.85 .. 2.13 m: over a head
			z += 3.2
	_vault_x(g, ch.position.x, ch.end.x, ch.get_center().y, CY + 1.85, ch.size.y * 0.5, 0.75, 0.12, "brick_cellar", 10)
	Props._noshadow(Props.block(g, Vector3(ch.position.x, VAULT_Y - 0.06, ch.position.y), Vector3(ch.end.x, VAULT_Y, ch.end.y), "brick_cellar"))
	# puddles along the runs
	for pz: Array in [[-38.5, 0.9], [-33.0, 1.3], [-27.4, 0.8], [-23.6, 1.1], [-11.0, 1.2], [-6.4, 0.9], [-2.2, 1.0]]:
		Props.puddle(g, Vector3(cx + 0.25 * sin(float(pz[0])), CY, float(pz[0])), float(pz[1]), 0.65, float(pz[0]) * 7.0)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 4112
	for i: int in 16:
		var rz: float = rng.randf_range(nz + 1.0, -1.0)
		if rz > ch.position.y - 0.5 and rz < ch.end.y + 0.5:
			continue
		var side: float = -1.0 if rng.randf() < 0.5 else 1.0
		Props.obox(g, Vector3(cx + side * (hw - 0.18), CY + 0.06, rz), Vector3(rng.randf_range(0.12, 0.3), rng.randf_range(0.08, 0.16), rng.randf_range(0.15, 0.3)), "brick_cellar",
			Vector3(rng.randf_range(-20, 20), rng.randf_range(0, 180), rng.randf_range(-20, 20)))
	# lanterns on iron hooks at the crown
	for lz: float in [-6.0, -27.5, -37.0]:
		Props.lantern(g, Vector3(cx, CY + 2.05, lz), CY + 2.55)
	Props.lantern(g, Vector3(21.0, CY + 2.15, -17.6), CY + 2.6)
	# the store chamber: barrels on chocks along the north wall, crates in the south-west corner, a bench and a table
	# with a candle and cards, sacking; nothing on the east wall's middle (the wall-buy spot)
	for bx: float in [19.3, 20.05]:
		Props.barrel(g, Vector3(bx, CY, ch.position.y + 0.45), 0.0, 0.34, 0.95)
	Props.barrel(g, Vector3(23.4, CY, ch.position.y + 0.45), 0.0, 0.34, 0.95)
	Props.barrel(g, Vector3(24.2, CY, ch.position.y + 0.45), 20.0, 0.32, 0.9)
	Props.barrel(g, Vector3(23.8, CY + 0.36, ch.position.y + 0.95), 90.0, 0.3, 0.85, true)
	Props.crate(g, Vector3(19.25, CY, ch.end.y - 0.5), 0.8, 8.0)
	Props.crate(g, Vector3(19.3, CY + 0.8, ch.end.y - 0.5), 0.6, -12.0)
	Props.crate(g, Vector3(20.1, CY, ch.end.y - 0.45), 0.7, 20.0)
	Props.crate(g, Vector3(24.0, CY, ch.end.y - 0.5), 0.75, -6.0)
	Props.sack(g, Vector3(23.2, CY, ch.end.y - 0.45), 30.0)
	Props.sack(g, Vector3(23.0, CY + 0.25, ch.end.y - 0.4), -40.0, 0.9)
	Props.cobweb(g, Vector3(ch.end.x - 0.02, VAULT_Y - 0.1, ch.position.y + 0.02), 0.0, 0.7)
	Props.cobweb(g, Vector3(ch.position.x + 0.02, VAULT_Y - 0.1, ch.end.y - 0.02), 180.0, 0.6)
	# the niche: its fall of stone and earth sloping down into it, a snapped prop sticking out
	var ni: Rect2 = NICHE
	for k: int in 9:
		var fx: float = lerpf(ni.position.x + 0.3, NICHE_RUBBLE_X + 0.4, float(k % 3) / 2.0)
		var fz: float = lerpf(ni.position.y + 0.4, ni.end.y - 0.4, float(k / 3) / 2.0)
		var hh: float = 1.5 - (fx - ni.position.x) * 0.9
		Props.obox(g, Vector3(fx, CY + maxf(0.2, hh * 0.5), fz), Vector3(0.9, maxf(0.4, hh), 0.9), "dirt" if k % 2 == 0 else "cellar_stone",
			Vector3(rng.randf_range(-15, 15), rng.randf_range(0, 90), rng.randf_range(-15, 15)))
	Props.strut(g, Vector3(17.0, CY + 1.4, -17.6), Vector3(18.2, CY + 0.2, -16.6), 0.16, "beam")
	Props.obox(g, Vector3(17.6, CY + 2.3, AXIS_Z * 0.0 - 17.0), Vector3(1.2, 0.15, 2.4), "beam", Vector3(0, 0, -18))
	# the doorway into the Old Cellar: a heavy oak frame on the tunnel's side
	var df: Node3D = Props.group(g, "TunnelDoorFrame", Vector3(cx, CY, -0.17), 0.0)
	for sx: float in [-1.04, 1.04]:
		Props.block(df, Vector3(sx - 0.06, 0, -0.18), Vector3(sx + 0.06, TUN_DOOR_H, 0.0), "beam")
	Props.block(df, Vector3(-1.1, TUN_DOOR_H, -0.2), Vector3(1.1, TUN_DOOR_H + 0.2, 0.0), "beam")
	_box_between(df, Vector3(-1.1, TUN_DOOR_H + 0.2, -1.0), Vector3(1.1, TUN_DOOR_H + 0.3, 0.0), "brick_cellar")
	# drifts of soil and roots where the tunnel runs under the churchyard (its north end), a root curtain
	for rz2: float in [-40.6, -39.4]:
		for rk: int in 4:
			Props.strut(g, Vector3(t0 + 0.3 + float(rk) * 0.5, VAULT_Y - 0.1, rz2), Vector3(t0 + 0.35 + float(rk) * 0.5, VAULT_Y - 0.6 - float(rk % 2) * 0.3, rz2 + 0.1), 0.02, "beam")


## T-279-style: called by gen_map00 after its audits and before merge_static_meshes: the church's dressing as one
## mesh per material (the stained glass apart, so its emissive panes never cast shadows).
static func bake_dressing(g: Object) -> void:
	var dress: Node3D = g.get("dress")
	var n: int = 0
	for gname: String in ["ChurchSite", "ChurchGlass"]:
		var d: Node3D = dress.get_node_or_null(gname) as Node3D
		if d == null:
			continue
		n += d.find_children("*", "MeshInstance3D", true, false).size()
		_bake_batches(d)
	print("church: %d meshes merged by material" % n)


## Props.bake, but also taking the meshes marked "batch" (tori, lathes) and keeping the lanterns' swing nodes alive.
static func _bake_batches(root: Node3D) -> void:
	var groups: Dictionary = {}
	var victims: Array[MeshInstance3D] = []
	for nd: Node in root.find_children("*", "MeshInstance3D", true, false):
		var mi: MeshInstance3D = nd as MeshInstance3D
		if mi.has_meta("keep") or mi.material_override == null:
			continue
		if not (mi.mesh is PrimitiveMesh or mi.has_meta("batch")):
			continue
		var xf: Transform3D = mi.transform
		var p: Node = mi.get_parent()
		while p != null and p != root:
			if p is Node3D:
				xf = (p as Node3D).transform * xf
			p = p.get_parent()
		var key: String = "%d|%d" % [mi.material_override.get_instance_id(), mi.cast_shadow]
		if not groups.has(key):
			var st: SurfaceTool = SurfaceTool.new()
			st.begin(Mesh.PRIMITIVE_TRIANGLES)
			groups[key] = {"mat": mi.material_override, "st": st, "shadow": mi.cast_shadow}
		(groups[key]["st"] as SurfaceTool).append_from(mi.mesh, 0, xf)
		victims.append(mi)
	for mi2: MeshInstance3D in victims:
		mi2.get_parent().remove_child(mi2)
		mi2.free()
	var i: int = 0
	for k: String in groups.keys():
		var out: MeshInstance3D = MeshInstance3D.new()
		out.name = "ChurchBatch_%d" % i
		out.mesh = (groups[k]["st"] as SurfaceTool).commit()
		out.material_override = groups[k]["mat"]
		out.cast_shadow = groups[k]["shadow"]
		var m: Material = groups[k]["mat"]
		if m is StandardMaterial3D and (m as StandardMaterial3D).emission_enabled:
			out.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(out)
		i += 1


# ================================================================== gameplay

## Called from gen_map00.build_gameplay: the gate and the doors, the zones, the windows and the spawns, the lamps.
static func build_gameplay(g: Object) -> void:
	var gameplay: Node3D = g.get("gameplay")
	# One purchase per pair. Both physical doorways start closed, even if the
	# player comes from the tunnel. BuyDoor mirrors the linked openings in co-op.
	for gate: Vector3 in [GATE, EAST_GATE]:
		var east: bool = gate == EAST_GATE
		var dg: Node3D = g.call("_scripted", Node3D.new(), "res://gravelight/world/gate_door.gd", "Door_KirchhofEast" if east else "Door_Kirchhof", {
			"door_id": &"door_kirchhof_east" if east else &"door_kirchhof", "link_group": &"kirchhof_gates",
			"opens_zone": &"FRIEDHOF", "also_opens": PackedStringArray(["GROUNDS"]), "cost": GATE_COST,
			"size": Vector3(GATE_W, 2.3, 0.25), "label": "The Churchyard", "leaves": 2, "swing_deg": 100.0, "swing_out": -1.0})
		dg.position = gate
		gameplay.add_child(dg)
	for north: bool in [false, true]:
		var span: Vector2 = TOWER_DOOR_X if north else DOOR_X
		var width: float = span.y - span.x
		var leaf: String = "KircheTowerDoor" if north else "KircheSouthDoor"
		var sd: Node3D = g.call("_scripted", Node3D.new(), "res://gravelight/world/church_door.gd", leaf,
			{"width": width, "height": DOOR_H, "style": &"oak"})
		sd.position = Vector3((span.x + span.y) * 0.5, 0, TOWER.position.y + W * 0.5 if north else NAVE.end.y - W * 0.5)
		sd.rotation.y = 0.0 if north else PI
		gameplay.add_child(sd)
		var dk: Node3D = g.call("_scripted", Node3D.new(), "res://gravelight/world/gate_door.gd", "Door_KircheTower" if north else "Door_Kirche", {
			"door_id": &"door_kirche_tower" if north else &"door_kirche", "link_group": &"kirche_doors",
			"opens_zone": &"KIRCHE", "also_opens": PackedStringArray(["FRIEDHOF"]), "cost": 1000,
			"size": Vector3(width, DOOR_H, W), "label": "The Church", "swing_node": NodePath("../" + leaf),
			"swing_deg": 95.0, "label_offset": Vector3(0, DOOR_H + 0.36, 0)})
		dk.position = sd.position
		gameplay.add_child(dk)
	# the crypt gate at the flight's head (wrought iron), swinging down into the well (east)
	var cg: Node3D = g.call("_scripted", Node3D.new(), "res://gravelight/world/church_door.gd", "KryptaGate", {"width": STAIR.size.y, "height": 2.35, "style": &"grille"})
	cg.position = Vector3(STAIR.position.x, 0, STAIR.get_center().y)
	cg.rotation.y = deg_to_rad(90.0)    # +90 maps local +Z to +X: the leaves swing east, down over the flight
	gameplay.add_child(cg)
	var dkr: Node3D = g.call("_scripted", Node3D.new(), "res://gravelight/world/gate_door.gd", "Door_Krypta", {
		"door_id": &"door_krypta", "opens_zone": &"KRYPTA", "also_opens": PackedStringArray(["SCHMUGGLERGANG", "KIRCHE"]), "cost": 1250,
		"size": Vector3(STAIR.size.y, 2.35, 0.2), "label": "The Crypt", "swing_node": NodePath("../KryptaGate"),
		"swing_deg": 80.0, "label_offset": Vector3(0, 2.0, 0)})
	dkr.position = cg.position
	dkr.rotation.y = cg.rotation.y
	gameplay.add_child(dkr)
	# the tunnel's door in the Old Cellar's north wall: a boarded, chained door (bought from either side)
	var dt: Node3D = g.call("_scripted", Node3D.new(), "res://gravelight/world/door.gd", "Door_Tunnel", {
		"door_id": &"door_tunnel", "opens_zone": &"SCHMUGGLERGANG", "also_opens": PackedStringArray(["KRYPTA", "OLD_CELLAR"]), "cost": TUN_DOOR_COST,
		"size": Vector3(TUN_DOOR_X.y - TUN_DOOR_X.x, TUN_DOOR_H, 0.25), "label": "Smugglers' Tunnel"})
	dt.position = Vector3((TUN_DOOR_X.x + TUN_DOOR_X.y) * 0.5, CY, 0.0)
	gameplay.add_child(dt)
	# zones
	var zones: Array = []
	for r: Rect2 in yard_zone_rects():
		zones.append([&"FRIEDHOF", Vector3(r.get_center().x, 0, r.get_center().y), Vector3(r.size.x, 3.4, r.size.y), true])
	for pk: Rect2 in pockets():
		zones.append([&"FRIEDHOF", Vector3(pk.get_center().x, 0, pk.get_center().y), Vector3(pk.size.x, 3.0, pk.size.y), true])
	var n: Rect2 = NAVE
	zones.append([&"KIRCHE", Vector3((n.position.x + n.end.x - W) * 0.5, 0, AXIS_Z), Vector3(n.size.x - W, 9.0, n.size.y - 2.0 * W), false])
	zones.append([&"KIRCHE", Vector3(TOWER.get_center().x - W * 0.5 + 0.3, 0, AXIS_Z), Vector3(TOWER.size.x - 2.0 * W + 0.0, 9.0, TOWER.size.y - 2.0 * W), false])
	zones.append([&"KIRCHE", Vector3((NAVE.end.x - W + CHANCEL.end.x - W) * 0.5, 0, AXIS_Z), Vector3(CHANCEL.end.x - NAVE.end.x, 8.0, CHANCEL.size.y - 2.0 * W), false])
	zones.append([&"KRYPTA", Vector3(CRYPT.get_center().x, CY, CRYPT.get_center().y), Vector3(CRYPT.size.x, 2.7, CRYPT.size.y), false])
	zones.append([&"KRYPTA", Vector3(STAIR.get_center().x, CY, STAIR.get_center().y), Vector3(STAIR.size.x, 2.7, STAIR.size.y), false])
	for tr: Rect2 in tunnel_zone_rects():
		zones.append([&"SCHMUGGLERGANG", Vector3(tr.get_center().x, CY, tr.get_center().y), Vector3(tr.size.x, 2.7, tr.size.y), false])
	var zi: int = 0
	for z: Array in zones:
		var zv: Node3D = g.call("_scripted", Node3D.new(), "res://gravelight/world/zone_volume.gd", "Zone_%s_k%d" % [z[0], zi], {"zone_id": z[0], "size": z[2], "roam": bool(z[3])})
		zv.position = z[1]
		gameplay.add_child(zv)
		zi += 1
	# the windows and their spawns (outside in the churchyard, hidden from a player out there)
	for w: Array in WINDOWS:
		var bar: Node3D = g.call("_scripted", Node3D.new(), "res://gravelight/world/barricade.gd", str(w[0]), {
			"window_id": StringName(str(w[0])), "zone_id": &"KIRCHE", "width": 1.6, "sill_height": WIN_SILL, "top_height": WIN_TOP})
		bar.position = w[1]
		bar.rotation.y = deg_to_rad(float(w[2]))
		gameplay.add_child(bar)
		var sp: Marker3D = g.call("_scripted", Marker3D.new(), "res://gravelight/enemies/zombie_spawn.gd", "Spawn_" + str(w[0]), {
			"zone_id": &"KIRCHE", "window_path": NodePath("../" + str(w[0])), "kind": &"window", "hide_from_m": 16.0}) as Marker3D
		var inward: Vector3 = Basis(Vector3.UP, deg_to_rad(float(w[2]))) * Vector3(0, 0, 1)
		sp.position = (w[1] as Vector3) - inward * float(w[3])
		gameplay.add_child(sp)
	# the churchyard: over the wall (edge pockets) and out of the graves (round 4+), only while a player is in it
	var i: int = 0
	for row: Array in EDGE_SPAWNS:
		var es: Marker3D = g.call("_scripted", Marker3D.new(), "res://gravelight/enemies/zombie_spawn.gd", "Spawn_KirchEdge%d" % i, {
			"zone_id": &"FRIEDHOF", "kind": &"edge", "player_zone_only": true, "hide_from_m": 12.0}) as Marker3D
		es.position = row[0]
		gameplay.add_child(es)
		i += 1
	i = 0
	for p: Vector3 in GROUND_SPAWNS:
		var gs: Marker3D = g.call("_scripted", Marker3D.new(), "res://gravelight/enemies/zombie_spawn.gd", "Spawn_KirchGrave%d" % i, {
			"zone_id": &"FRIEDHOF", "kind": &"ground", "min_round": 4, "player_zone_only": true, "hide_from_m": 10.0}) as Marker3D
		gs.position = p
		gameplay.add_child(gs)
		i += 1
	# below: the broken tomb slab and the ossuary corner in the crypt, the niche's fall and a drain in the tunnel
	for s: Array in [["Spawn_KryptaTomb", &"KRYPTA", Vector3(25.0, CY, AXIS_Z), 1], ["Spawn_KryptaOssuary", &"KRYPTA", Vector3(28.6, CY, -50.8), 4],
			["Spawn_GangNiche", &"SCHMUGGLERGANG", Vector3(18.15, CY, -17.0), 1], ["Spawn_GangDrain", &"SCHMUGGLERGANG", Vector3((TUN_X.x + TUN_X.y) * 0.5, CY, -30.0), 4]]:
		var ug: Marker3D = g.call("_scripted", Marker3D.new(), "res://gravelight/enemies/zombie_spawn.gd", str(s[0]), {
			"zone_id": s[1], "kind": &"ground", "min_round": int(s[3])}) as Marker3D
		ug.position = s[2]
		gameplay.add_child(ug)
	# drips from the tunnel's vault
	for dp: Vector3 in [Vector3(21.9, VAULT_Y - 0.4, -33.0), Vector3(21.4, VAULT_Y - 0.4, -6.4), Vector3(22.3, VAULT_Y - 0.4, -43.4)]:
		var drip: Node3D = g.call("_scripted", Node3D.new(), "res://gravelight/world/drip_point.gd", "Drip", {"height": dp.y - CY})
		drip.position = dp
		gameplay.add_child(drip)
	# The candlelight stays warm. Narrow, steady pools from the high windows
	# trace the crossing and the steps without filling the entire nave.
	for row: Array in [
			["KirchNorthGlass", Vector3(16, 5.4, -51.45), Vector3(14.6, 0, -45), Color(0.38, 0.64, 1.0)],
			["KirchChancelGlass", Vector3(21.6, 5.5, -51.45), Vector3(24.0, 0, -47.2), Color(0.38, 0.6, 1.0)],
			["KirchRose", Vector3(15, 5.95, -42.12), Vector3(16.8, 0, -48), Color(1.0, 0.42, 0.2)]]:
		var shaft := SpotLight3D.new()
		shaft.name = row[0]
		shaft.look_at_from_position(row[1], row[2], Vector3.UP)
		shaft.light_color = row[3]
		shaft.light_energy = 8.0
		shaft.light_volumetric_fog_energy = 0.38
		shaft.spot_angle = 22.0
		shaft.spot_range = 10.5
		shaft.spot_attenuation = 0.82
		shaft.shadow_enabled = false
		gameplay.add_child(shaft)
	for li: int in WALL_LAMPS.size():
		var pt: Vector2 = WALL_LAMPS[li]
		g.call("_lamp", "OutKirchWalk%d" % li, Vector3(pt.x, 2.65, pt.y), Color(1.0, 0.65, 0.34), 3.1, 9.0, false, false)
	for lr: Array in LAMPS:
		g.call("_lamp", str(lr[0]), lr[1], lr[2], float(lr[3]), float(lr[4]), false, float(lr[5]) > 0.0, float(lr[5]))


## The churchyard's zone boxes round the church (FRIEDHOF): the lane and the four strips.
static func yard_zone_rects() -> Array[Rect2]:
	var y: Rect2 = YARD
	var n: Rect2 = NAVE
	var t: Rect2 = TOWER
	var ch: Rect2 = CHANCEL
	return [
		LANE, EAST_LANE,
		Rect2(y.position.x, n.end.y, y.size.x, y.end.y - n.end.y),                      # south of the nave (the porch is outside)
		Rect2(y.position.x, y.position.y, y.size.x, n.position.y - y.position.y),        # north
		Rect2(y.position.x, n.position.y, t.position.x - y.position.x, n.size.y),         # west of the tower
		Rect2(t.position.x, n.position.y, n.position.x - t.position.x, t.position.y - n.position.y),
		Rect2(t.position.x, t.end.y, n.position.x - t.position.x, n.end.y - t.end.y),
		Rect2(ch.end.x, n.position.y, y.end.x - ch.end.x, n.size.y),                     # east of the chancel
		Rect2(n.end.x, n.position.y, ch.end.x - n.end.x, ch.position.y - n.position.y),
		Rect2(n.end.x, ch.end.y, ch.end.x - n.end.x, n.end.y - ch.end.y),
	]


static func tunnel_zone_rects() -> Array[Rect2]:
	var t: Vector2 = TUN_X
	return [
		Rect2(t.x, CRYPT.end.y, t.y - t.x, CHAMBER.position.y - CRYPT.end.y),
		CHAMBER,
		Rect2(NICHE.position.x, NICHE.position.y, CHAMBER.position.x - NICHE.position.x, NICHE.size.y),
		Rect2(t.x, CHAMBER.end.y, t.y - t.x, -CHAMBER.end.y),
	]
