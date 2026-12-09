extends Node
## T-394 headless probe: where a bought flak emplacement may stand on Map 0. For every candidate spot (the built-in
## grids round the airfield, the Inn's grounds and the east side, or `-- --pts=x,z;x,z`; `--table` takes the spots of
## data/gravelight/flak_line.json) it measures, on the real map with every door open:
##   ground   the floor's height under it and how flat the footprint is (five rays)
##   clear    world colliders inside the footprint (a cylinder of the emplacement's ring, lifted off the floor)
##   nav      how far the buyer's stand (front of the ring) is from the navmesh, and the walk from the players' spawn
##   lanes    the nearest the dead's ways come (navmesh paths from every zombie spawn to the places players hold)
##   routes   the nearest authored bot route (ai/routes_map00.json), the squads' entry points, the airfield's own
##            things (runway, taxiway, taxi line, the free gun, the searchlights, the crew's drop spots, the hut)
##   sky      rays from the muzzle to the airship's arrival, loop and fall: how many the world blocks
## `--scan` walks a 3 m grid over the three areas instead and prints the twelve quietest spots of each that pass every
## rule (clear, flat, a stand on the navmesh, off the routes, the spawns, the runway and the taxi line).
## The dead's ways are counted on a 2 m grid: every zombie spawn's navmesh path to the places players hold and to
## seeded random points of the map ("ways" = how many of those paths cross the ring).
## Prints "[flakspots] ..." rows and "[flakspots] RESULT: ..."; exit 0 (it measures, it does not judge).
## godot --headless --audio-driver Dummy --path . res://gravelight/tools_src/probe_flak_spots.tscn -- [--pts=..] [--table]

const MAP0: String = "res://gravelight/maps/map00_crossroads/map00.tscn"
const RING_R: float = 3.3          # literal-ok: the probe's own footprint (flak_line.json model.ring_r_m + the bags)
const STAND_M: float = 4.3         # literal-ok: the buyer's stand in front of the ring
const ANCHORS: Array = [Vector3(12, 0, 8), Vector3(18, 0, 41), Vector3(15, 0, 28), Vector3(-72, 0, 19), Vector3(-55, 0, 39),
	Vector3(105, 0, 40), Vector3(45, 0, 5), Vector3(-10, 0, 20), Vector3(-200, 0, 45), Vector3(20, 0, -15), Vector3(-32, 0, 30)]
const RUNWAY: Rect2 = Rect2(-400.0, 58.0, 340.0, 16.0)
const TAXIWAY: Rect2 = Rect2(-76.0, 29.0, 8.0, 32.0)
const AIRFIELD_THINGS: Array = [["free gun", Vector3(-46, 0, 46)], ["light 1", Vector3(-142, 0, 52)], ["light 2", Vector3(-262, 0, 50)],
	["hut", Vector3(-55.5, 0, 39)], ["sock", Vector3(-52, 0, 51)], ["bowser", Vector3(-90, 0, 39)], ["generator", Vector3(-97, 0, 32)],
	["pen", Vector3(-140, 0, 27)], ["crater", Vector3(-128, 0, 47)], ["jet", Vector3(-72, 0, 19)], ["exfil", Vector3(18, 0, 32)],
	["cage/yard gate", Vector3(18, 0, 48.6)]]

var _map: MapRoot
var _t: float = 0.0
var _done: bool = false
var _pts: Array = []
var _lanes: Array = []     # PackedVector3Array paths
var _routes: Array = []    # PackedVector3Array polylines
var _others: Array = []    # [label, Vector3]
var _cells: Dictionary = {}  # Vector2i (2 m cell) -> paths that cross it
var _scan: bool = false
var _n_paths: int = 0


func _ready() -> void:
	ProfileSave.path = "user://_qa_flak_spots_profile.json"
	ProfileSave.profile = ProfileSave.new_profile()
	GLSettings.path = "user://_qa_flak_spots_settings.cfg"
	GameState.bot_count = 0
	GameState.god_mode = true
	Campaign.reset()
	var table: bool = false
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--pts="):
			for s: String in a.substr(6).split(";", false):
				var xz: PackedStringArray = s.split(",")
				if xz.size() >= 2:
					_pts.append(Vector3(float(xz[0]), 0.0, float(xz[1])))
		elif a == "--table":
			table = true
		elif a == "--scan":
			_scan = true
	if table:
		var c: Dictionary = GLData.load_json("res://data/gravelight/flak_line.json")
		for row: Variant in c.get("emplacements", []):
			var p: Array = (row as Dictionary).get("pos", [0.0, 0.0])
			_pts.append(Vector3(float(p[0]), 0.0, float(p[1])))
	if _scan:
		var x0: float = -262.0
		while x0 <= -46.0:
			var z0: float = 8.0
			while z0 <= 53.0:
				_pts.append(Vector3(x0, 0, z0))
				z0 += 3.0
			x0 += 3.0
		x0 = -18.0
		while x0 <= 58.0:
			var z1: float = -28.0
			while z1 <= 62.0:
				_pts.append(Vector3(x0, 0, z1))
				z1 += 3.0
			x0 += 3.0
	if _pts.is_empty():
		for x: float in [-250.0, -225.0, -200.0, -180.0, -165.0, -100.0]:
			for z: float in [16.0, 36.0, 44.0, 50.0]:
				_pts.append(Vector3(x, 0, z))
		for xz: Array in [[-14.0, 8.0], [-13.0, -12.0], [-12.0, -22.0], [4.0, -20.0], [12.0, -20.0], [22.0, -20.0], [-13.0, 52.0], [-12.0, 36.0],
				[44.0, -22.0], [52.0, -22.0], [52.0, -12.0], [50.0, 30.0], [54.0, 28.0], [46.0, 54.0], [54.0, 52.0], [52.0, 40.0], [42.0, 28.0]]:
			_pts.append(Vector3(float(xz[0]), 0, float(xz[1])))
	_map = (load(MAP0) as PackedScene).instantiate() as MapRoot
	get_tree().root.add_child.call_deferred(_map)
	get_tree().set_deferred("current_scene", _map)


func _note(s: String) -> void:
	print("[flakspots] " + s)


func _physics_process(delta: float) -> void:
	if _map == null or not _map.is_inside_tree() or _done:
		return
	_t += delta
	if _t < 4.0:
		return
	_done = true
	_run()


func _run() -> void:
	_map.director.kill_all(true)
	RoundManager.state = RoundManager.State.BREAK
	RoundManager.break_left = 999.0
	for n: Node in get_tree().get_nodes_in_group(&"doors"):
		if n is BuyDoor and not (n as BuyDoor).is_open:
			(n as BuyDoor).open(1)
	await get_tree().physics_frame
	await get_tree().physics_frame
	var rid: RID = _map.get_world_3d().navigation_map
	var spawn: Vector3 = _map.spawn_transform(1).origin
	# the dead's ways: every spawn to every place players hold
	var spawns: Array = []
	for n: Node in get_tree().get_nodes_in_group(&"zombie_spawns"):
		if n is Node3D:
			spawns.append((n as Node3D).global_position)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 394
	var goals: Array = ANCHORS.duplicate()
	var tries: int = 0
	while goals.size() < ANCHORS.size() + 48 and tries < 4000:
		tries += 1
		var rp: Vector3 = NavigationServer3D.map_get_random_point(rid, 0x7FFFFFFF, true)
		if rp != Vector3.ZERO and rp.y > -1.0 and rp.y < 1.5:
			goals.append(rp)
	for s: Vector3 in spawns:
		for a: Vector3 in goals:
			if s.distance_to(a) > 260.0:
				continue
			var path: PackedVector3Array = NavigationServer3D.map_get_path(rid, s, a, true, 0x7FFFFFFF)
			if path.size() >= 2:
				_raster(path)
				if ANCHORS.has(a):
					_lanes.append(path)
	for a2: Vector3 in ANCHORS:   # and the players' own ways between those places (bots walk them too)
		for b: Vector3 in ANCHORS:
			if a2 != b:
				var path2: PackedVector3Array = NavigationServer3D.map_get_path(rid, a2, b, true, 0x7FFFFFFF)
				if path2.size() >= 2:
					_raster(path2)
	var jr: Dictionary = GLData.load_json("res://data/gravelight/ai/routes_map00.json")
	for r: Dictionary in jr.get("routes", []):
		var pl: PackedVector3Array = PackedVector3Array()
		for q: Array in r.get("points", []):
			pl.append(Vector3(float(q[0]), float(q[1]), float(q[2])))
		if pl.size() > 1:
			pl.append(pl[0])
			_routes.append(pl)
	for t: Array in AIRFIELD_THINGS:
		_others.append(t)
	var sq: Dictionary = (GLData.table("squads").get("maps", {}) as Dictionary).get("map00", {})
	for f: Dictionary in sq.get("factions", []):
		for e: Array in f.get("edge_spawns", []):
			_others.append(["squad entry", Vector3(float(e[0]), 0, float(e[2]))])
	var tv: Dictionary = GLData.table("bosses/totenvogel")
	for c: Array in ((tv.get("attacks", {}) as Dictionary).get("crew_drop", {}) as Dictionary).get("spots", []):
		_others.append(["crew drop", Vector3(float(c[0]), 0, float(c[1]))])
	var sh: Dictionary = GLData.load_json("res://data/gravelight/map00.json").get("sherman_event", {})
	var shr: PackedVector3Array = PackedVector3Array()
	for q2: Array in sh.get("route", []):
		shr.append(Vector3(float(q2[0]), 0, float(q2[2])))
	if shr.size() > 1:
		_routes.append(shr)
	_note("zombie spawns %d, ways %d, routes %d, the players' spawn %s" % [spawns.size(), _n_paths, _routes.size(), str(spawn.round())])
	# the sky: the airship's arrival, loop and fall
	var sky: PackedVector3Array = PackedVector3Array()
	var R: GDScript = load("res://gravelight/enemies/totenvogel/totenvogel_rules.gd") as GDScript
	var total: float = float(R.call("arrive_len")) + float(R.call("loop_len"))
	var d: float = 0.0
	while d < total:
		sky.append((R.call("path_point", d) as Array)[0])
		d += 40.0
	var crash: Vector3 = R.call("crash_point")
	for k: int in 10:
		sky.append((R.call("fall_point", Vector3(60, 220, -10), crash, 12.0, float(k) / 10.0) as Array)[0])
	var space: PhysicsDirectSpaceState3D = _map.get_world_3d().direct_space_state
	for p: Vector3 in _pts:
		var gy: float = _ground(space, p)
		var flat: float = 0.0
		for o: Vector3 in [Vector3(RING_R, 0, 0), Vector3(-RING_R, 0, 0), Vector3(0, 0, RING_R), Vector3(0, 0, -RING_R)]:
			flat = maxf(flat, absf(_ground(space, p + o) - gy))
		var at: Vector3 = Vector3(p.x, gy, p.z)
		var cyl: CylinderShape3D = CylinderShape3D.new()
		cyl.radius = RING_R
		cyl.height = 2.0
		var q: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
		q.shape = cyl
		q.transform = Transform3D(Basis.IDENTITY, at + Vector3.UP * 1.35)
		q.collision_mask = 1 | (1 << 8) | (1 << 10)
		var hits: Array = space.intersect_shape(q, 8)
		var names: PackedStringArray = PackedStringArray()
		for h: Dictionary in hits:
			names.append(str((h["collider"] as Node).name))
		# the buyer's stand: the best of eight round the ring
		var best_stand: Vector3 = Vector3.INF
		var best_off: float = INF
		var best_yaw: float = 0.0
		for i: int in 8:
			var a: float = TAU * float(i) / 8.0
			var st: Vector3 = at + Vector3(sin(a), 0, cos(a)) * STAND_M
			var cp: Vector3 = NavigationServer3D.map_get_closest_point(rid, st)
			var off: float = Vector2(cp.x - st.x, cp.z - st.z).length() + absf(cp.y - st.y) * 0.5
			if off < best_off:
				best_off = off
				best_stand = cp
				best_yaw = rad_to_deg(a)
		var centre_cp: Vector3 = NavigationServer3D.map_get_closest_point(rid, at)
		var on_nav: float = Vector2(centre_cp.x - at.x, centre_cp.z - at.z).length()
		var walk: PackedVector3Array = NavigationServer3D.map_get_path(rid, spawn, best_stand, true, 0x7FFFFFFF)
		var walk_len: float = 0.0
		for i2: int in range(1, walk.size()):
			walk_len += walk[i2].distance_to(walk[i2 - 1])
		var walk_ok: bool = walk.size() >= 2 and walk[walk.size() - 1].distance_to(best_stand) < 1.0
		var lane: float = INF
		for path3: PackedVector3Array in _lanes:
			lane = minf(lane, _poly_dist(path3, at))
		var route: float = INF
		for path4: PackedVector3Array in _routes:
			route = minf(route, _poly_dist(path4, at))
		var near: String = ""
		var near_d: float = INF
		for o2: Array in _others:
			var dd: float = Vector2((o2[1] as Vector3).x - p.x, (o2[1] as Vector3).z - p.z).length()
			if dd < near_d:
				near_d = dd
				near = str(o2[0])
		var zsp: float = INF
		for s2: Vector3 in spawns:
			zsp = minf(zsp, Vector2(s2.x - p.x, s2.z - p.z).length())
		var ways: int = _ways(at)
		if _scan:
			var area: String = ("airfield west" if p.x < -124.0 else "airfield east") if p.x < -40.0 else ("inn" if p.x < 36.0 else "east")
			if hits.size() > 0 or flat > 0.12 or best_off > 0.4 or not walk_ok or route < 7.0 or zsp < 12.0 or near_d < 9.0 					or _rect_dist(RUNWAY, p) < 12.0 or _rect_dist(TAXIWAY, p) < 14.0 or gy < -0.3 or gy > 0.6:
				continue
			_found.append([area, ways, p, best_yaw, route, zsp, near, near_d, on_nav])
			continue
		var wall: float = INF   # the nearest wall or prop round the ring, at knee height (a gap a body could catch in)
		for i4: int in 24:
			var a4: float = TAU * float(i4) / 24.0
			var dir4: Vector3 = Vector3(sin(a4), 0, cos(a4))
			var hq: Dictionary = space.intersect_ray(PhysicsRayQueryParameters3D.create(at + Vector3.UP * 0.6, at + Vector3.UP * 0.6 + dir4 * 14.0, 1 | (1 << 8) | (1 << 10)))
			if not hq.is_empty():
				wall = minf(wall, (hq["position"] as Vector3).distance_to(at + Vector3.UP * 0.6) - RING_R)
		var blocked: int = 0
		var muzzle: Vector3 = at + Vector3.UP * 2.4
		for sp: Vector3 in sky:
			var rq: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(muzzle, sp, 1 | (1 << 8))
			if not space.intersect_ray(rq).is_empty():
				blocked += 1
		var far: float = 0.0
		var close: float = INF
		for sp2: Vector3 in sky:
			far = maxf(far, muzzle.distance_to(sp2))
			close = minf(close, muzzle.distance_to(sp2))
		_note("(%.0f, %.0f) y %.2f flat %.2f zone %s | clear %d %s | centre off nav %.1f, stand off %.2f at yaw %.0f, walk %s %.0f m | ways %d, lane %.1f route %.1f zspawn %.1f | runway %.1f taxi %.1f, nearest %s %.1f | sky blocked %d/%d, range %.0f..%.0f | gap to the nearest wall %.1f" % [
			p.x, p.z, gy, flat, str(ZoneVolume.zone_at(get_tree(), at + Vector3.UP * 0.5)), hits.size(), str(names), on_nav, best_off, best_yaw, "ok" if walk_ok else "NO", walk_len,
			ways, lane, route, zsp, _rect_dist(RUNWAY, p), _rect_dist(TAXIWAY, p), near, near_d, blocked, sky.size(), close, far, wall])
	if _scan:
		for area2: String in ["airfield west", "airfield east", "inn", "east"]:
			var rows: Array = _found.filter(func(r: Array) -> bool: return str(r[0]) == area2)
			rows.sort_custom(func(a3: Array, b3: Array) -> bool: return int(a3[1]) < int(b3[1]))
			_note("%s: %d spots pass" % [area2, rows.size()])
			for i3: int in mini(14, rows.size()):
				var r2: Array = rows[i3]
				_note("  %s (%.0f, %.0f) ways %d, stand yaw %.0f, route %.1f, zspawn %.1f, nearest %s %.1f, centre off nav %.1f" % [area2, (r2[2] as Vector3).x, (r2[2] as Vector3).z,
					int(r2[1]), float(r2[3]), float(r2[4]), float(r2[5]), str(r2[6]), float(r2[7]), float(r2[8])])
	_note("RESULT: %d spots measured" % _pts.size())
	get_tree().quit(0)


var _found: Array = []


## A path's cells (2 m), each counted once per path.
func _raster(path: PackedVector3Array) -> void:
	_n_paths += 1
	var seen: Dictionary = {}
	for i: int in range(1, path.size()):
		var a: Vector3 = path[i - 1]
		var b: Vector3 = path[i]
		if a.y < -1.0 or a.y > 2.0:
			continue
		var n: int = maxi(1, int(ceil(a.distance_to(b))))
		for k: int in n + 1:
			var q: Vector3 = a.lerp(b, float(k) / float(n))
			var c: Vector2i = Vector2i(int(floor(q.x / 2.0)), int(floor(q.z / 2.0)))
			if not seen.has(c):
				seen[c] = true
				_cells[c] = int(_cells.get(c, 0)) + 1


## How many counted paths cross the ring round `at` (the sum over its cells: a path through two cells counts twice,
## so it is a density, good for comparing spots).
func _ways(at: Vector3) -> int:
	var n: int = 0
	var r: int = int(ceil((RING_R + 0.6) / 2.0))
	var c0: Vector2i = Vector2i(int(floor(at.x / 2.0)), int(floor(at.z / 2.0)))
	for dx: int in range(-r, r + 1):
		for dz: int in range(-r, r + 1):
			var cc: Vector2 = Vector2((float(c0.x + dx) + 0.5) * 2.0, (float(c0.y + dz) + 0.5) * 2.0)
			if cc.distance_to(Vector2(at.x, at.z)) <= RING_R + 1.6:
				n += int(_cells.get(c0 + Vector2i(dx, dz), 0))
	return n


func _ground(space: PhysicsDirectSpaceState3D, p: Vector3) -> float:
	var hit: Dictionary = space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(p.x, 60.0, p.z), Vector3(p.x, -20.0, p.z), 1))
	return (hit["position"] as Vector3).y if not hit.is_empty() else -99.0


static func _poly_dist(pl: PackedVector3Array, p: Vector3) -> float:
	var best: float = INF
	var p2: Vector2 = Vector2(p.x, p.z)
	for i: int in range(1, pl.size()):
		if absf(pl[i].y - p.y) > 2.5 and absf(pl[i - 1].y - p.y) > 2.5:
			continue   # another storey (the cellar under the yard)
		var c: Vector2 = Geometry2D.get_closest_point_to_segment(p2, Vector2(pl[i - 1].x, pl[i - 1].z), Vector2(pl[i].x, pl[i].z))
		best = minf(best, c.distance_to(p2))
	return best


static func _rect_dist(r: Rect2, p: Vector3) -> float:
	var dx: float = maxf(maxf(r.position.x - p.x, p.x - r.end.x), 0.0)
	var dz: float = maxf(maxf(r.position.y - p.z, p.z - r.end.y), 0.0)
	return Vector2(dx, dz).length()
