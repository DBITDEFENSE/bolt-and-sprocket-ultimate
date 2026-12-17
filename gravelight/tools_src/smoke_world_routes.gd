extends Node
## --headless --fixed-fps 60 --audio-driver Dummy --path . res://gravelight/tools_src/smoke_world_routes.tscn
## The live, fully opened Crossroads map. No fallback spawning or stuck
## recovery obscures an unreachable marker. Optional -- --strict fails on
## clearance warnings too. See .smoke_logs/world_routes.json for details.

const MAP := "res://gravelight/maps/map00_crossroads/map00.tscn"
const OUTPUT := "res://.smoke_logs/world_routes.json"
const WORLD := Zombie.LAYER_WORLD | Zombie.LAYER_DOOR
const EDGE := 1 << 10
const STEP := 0.20
const CLIP := 1
const BOSS_CLIP := 2
const NO_PATH := 4
const NO_SUPPORT := 8
const LINK := 16

var replay := "--walk-clips" in OS.get_cmdline_user_args()
var approaches: Dictionary = {}
var map: MapRoot
var space: PhysicsDirectSpaceState3D
var nav: RID
var guard: BoundsGuard
var params := NavigationPathQueryParameters3D.new()
var result := NavigationPathQueryResult3D.new()
var probe := PhysicsShapeQueryParameters3D.new()
var walker := CapsuleShape3D.new()
var foreman := CapsuleShape3D.new()
var samples: Array[Dictionary] = []
var spawns: Array[ZombieSpawn] = []
var segments := {}
var floors := {}
var blockers := {}
var zones := {}
var issues: Array[Dictionary] = []
var report := {}
var counts := {"routes":0, "connected":0, "walker_clear":0, "foreman_clear":0, "scripted_climb":0,
	"segments":0, "doors":0, "spawns":0, "window_approaches":0, "samples":0, "failures":0}
var started := 0


func _ready() -> void:
	if map != null:
		return
	ProfileSave.path = "user://_qa_world_routes_profile.json"
	ProfileSave.profile = ProfileSave.new_profile()
	GLSettings.path = "user://_qa_world_routes_settings.cfg"
	GLSettings.values["homage_bosses"] = false
	GLSettings.values["egg_mode"] = "off"
	_run.call_deferred()


func _run() -> void:
	Campaign.reset()
	GameState.bot_count = 0
	QuestManager.pending_seed = 2624424084
	seed(14309)
	map = (load(MAP) as PackedScene).instantiate() as MapRoot
	map.intro_text = ""
	map.auto_rounds = false
	get_tree().root.add_child(map)
	get_tree().current_scene = map
	var ok := await inspect_map(map)
	get_tree().quit(0 if ok else 1)


## An existing tour can set map before adding this node and await this
## directly. Run it last, since it opens the map for the route matrix.
func inspect_map(existing: MapRoot) -> bool:
	map = existing
	started = Time.get_ticks_msec()
	approaches.clear()
	for key: String in counts:
		counts[key] = 0
	for collection: Array in [issues, samples, spawns]:
		collection.clear()
	for data: Dictionary in [segments, floors, blockers, zones]:
		data.clear()
	GameState.god_mode = true
	for n in get_tree().get_nodes_in_group(&"doors"):
		if n is BuyDoor:
			n.open()
			counts.doors += 1
	for seal: SealedPassage in get_tree().get_nodes_in_group(&"sealed_passages"):
		seal.open()
	for cage: HoldingCage in get_tree().get_nodes_in_group(&"holding_cages"):
		cage.burst_open()
	var deep := map.get_node("TheDeep")
	for k: String in deep.climbs:
		GameState.set_flag(StringName("deep_" + k), true)
	for wall: Node in deep.walls.values():
		wall.unseal(false)
	for volume: ZoneVolume in ZoneVolume.volumes(get_tree()):
		GameState.open_zone(volume.zone_id)
	for i in 90:
		await get_tree().physics_frame
	guard = map.get_node("BoundsGuard")
	space = map.get_world_3d().direct_space_state
	nav = map.get_world_3d().navigation_map
	params.map = nav
	params.navigation_layers = map.director.nav_mask
	params.metadata_flags = NavigationPathQueryParameters3D.PATH_METADATA_INCLUDE_TYPES
	probe.collision_mask = WORLD
	var actual := map.director._pool[0]._collision.shape as CapsuleShape3D
	walker.radius = actual.radius
	walker.height = actual.height - STEP
	foreman.radius = 0.48
	foreman.height = 1.9 - STEP # Foreman._check_lintel lowers him under doors.
	report = {"map":MAP, "seed":QuestManager.match_seed, "counts":counts, "zones":zones, "issues":issues, "spawn_details":[], "points":[],
		"no_sample":[], "spawn_pockets":[], "links":[], "blocked_segments":[], "source_zones":{},
		"flag_bits":{"walker_clip":CLIP,"foreman_clip":BOSS_CLIP,"no_path":NO_PATH,"no_support":NO_SUPPORT,"climb":LINK},
		"assumptions":["All doors, shafts and blast walls open. Each enabled spawn tested against each player destination.",
			"Window spawns must reach their barricade from outside. Pursuit begins at the scripted inside landing.",
			"Straight sweeps are diagnostics. A clip can be negotiated by movement, corner steering or vaulting.",
			"Foreman uses his 1.9 m lintel posture. Scripted vertical links are counted separately and not capsule swept.",
			"Mesh audit tests for overlapping world collision. Results are candidates for inspection, not proof of walk-through."]}
	report.bounds = {"ready":guard.ready_done, "active":guard.enabled, "rect":str(guard.rect), "min_y":guard.kill_y, "max_y":guard.ceiling_y}
	if not guard.has_nav or not guard.enabled or NavigationServer3D.map_get_iteration_id(nav) == 0:
		_issue("bounds_or_nav_not_ready", "map", Vector3.ZERO)
	for n in get_tree().get_nodes_in_group(&"zombie_spawns"):
		if n is ZombieSpawn:
			spawns.append(n)
	_destinations()
	_check_navigation()
	_check_cover(actual)
	print("[world-routes] ", spawns.size(), " origins, ", samples.size(), " destinations in ", zones.size(), " zones")
	for sp in spawns:
		_origin(sp)
		if int(counts.spawns) % 16 == 0:
			print("[world-routes] checked ", counts.spawns, " origins, ", counts.routes, " paths")
			await get_tree().physics_frame
	if samples.is_empty() or int(counts.spawns) == 0:
		_issue("missing_coverage", "map", Vector3.ZERO)
	for key: String in zones:
		if int(zones[key].samples) == 0:
			_issue("no_player_destination", key, Vector3.ZERO)
	_meshes()
	var ordered := blockers.values()
	ordered.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.count > b.count)
	report.blocked_segments = ordered
	if replay:
		await _walk_clips(ordered)
	report.duration_s = (Time.get_ticks_msec() - started) / 1000.0
	var failed := int(counts.failures) > 0 or ("--strict" in OS.get_cmdline_user_args() and int(counts.routes) > int(counts.walker_clear))
	report.result = "FAIL" if failed else "PASS"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUTPUT.get_base_dir()))
	var file := FileAccess.open(OUTPUT, FileAccess.WRITE)
	if not file:
		push_error("Cannot write " + OUTPUT)
		return false
	file.store_string(JSON.stringify(report, "  "))
	file.close()
	print("[world-routes] ", counts, " collision ", report.collision.counts)
	print("[world-routes] RESULT ", report.result, " ", OUTPUT)
	return not failed


func _xyz(at: Vector3) -> Array:
	return [snappedf(at.x,0.01), snappedf(at.y,0.01), snappedf(at.z,0.01)]


func _issue(reason: String, label: String, at: Vector3) -> void:
	issues.append({"reason":reason, "label":label, "at":_xyz(at)})
	counts.failures += 1
	if issues.size() <= 12:
		print("[world-routes] ", reason, " ", label, " ", at)


func _in_bounds(p: Vector3) -> bool:
	return p.y >= guard.kill_y and p.y <= guard.ceiling_y and guard.rect.has_point(Vector2(p.x,p.z))


func _feet(point: Vector3) -> Vector3:
	if floors.has(point):
		return floors[point]
	var ray := PhysicsRayQueryParameters3D.create(point + Vector3.UP * 0.22, point + Vector3.DOWN * 1.15, WORLD)
	var hit := space.intersect_ray(ray)
	var at := Vector3.INF
	if not hit.is_empty() and (hit.normal as Vector3).y > 0.45:
		at = hit.position
	floors[point] = at
	return at


func _occupied(at: Vector3, shape: CapsuleShape3D, mask: int) -> bool:
	probe.shape = shape
	probe.collision_mask = mask
	probe.transform = Transform3D(Basis.IDENTITY, at + Vector3.UP * (shape.height * 0.5 + STEP))
	probe.motion = Vector3.ZERO
	return not space.intersect_shape(probe,1).is_empty()


func _pocket(vol: ZoneVolume) -> bool:
	# A spawn apron may have its own volume beyond a player-only gate.
	if vol.size.x * vol.size.z > 22.0:
		return false
	for sp in spawns:
		if sp.kind == &"edge" and vol.contains(sp.global_position):
			return true
	return false


func _destinations() -> void:
	for v: ZoneVolume in ZoneVolume.volumes(get_tree()):
		var zone := String(v.zone_id)
		if not zones.has(zone):
			zones[zone] = {"samples":0,"routes":0,"connected":0,"walker_clear":0,"foreman_clear":0}
		if _pocket(v):
			report.spawn_pockets.append({"zone":zone,"at":_xyz(v.global_position)})
			continue
		var found := false
		var levels := maxi(1, ceili((v.size.y - 1.35) / 3.25))
		for level in levels:
			var aim := v.global_position + Vector3.UP * 3.3 * level
			if _add_sample(v, aim):
				found = true
		# The inn stairwell overlaps a higher-priority Taproom volume.
		# Keep the destination in its actual gameplay zone when they overlap.
		if not found:
			found = _add_sample(v, v.global_position, true)
		if not found:
			report.no_sample.append({"zone":zone, "position":_xyz(v.global_position), "size":_xyz(v.size)})
		# Cover the ends of large open areas instead of testing only the midpoint.
		var step := 65.0 if v.size.x > 200.0 else 25.0
		for axis in [0,2]:
			var pieces := floori(v.size[axis] / step)
			if pieces < 2:
				continue
			for j in pieces:
				var poi := v.global_position
				poi[axis] += ((j + 0.5) / pieces - 0.5) * v.size[axis]
				_add_sample(v, poi)
	for pos: Vector3 in [Vector3(-464,0,66), Vector3(-400,0,66), Vector3(-60,0,66), Vector3(5.4,12,46.5),Vector3(10,4.2,-43.1)]:
		var v := ZoneVolume.first_at(get_tree(),pos)
		if v == null or not _add_sample(v,pos):
			_issue("unsampled_landmark", "runway or upper landing", pos)


func _add_sample(v: ZoneVolume, aim: Vector3, allow_overlap := false) -> bool:
	for f: Vector2 in [Vector2.ZERO, Vector2(0.2,0), Vector2(-0.2,0), Vector2(0,0.2), Vector2(0,-0.2),Vector2(0,-0.42),Vector2(0,0.42),
			Vector2(0.32,0.32),Vector2(-0.32,0.32),Vector2(-0.32,-0.32),Vector2(0.32,-0.32)]:
		var want := aim + Vector3(f.x * minf(v.size.x,12),0,f.y * minf(v.size.z,12))
		var at := NavigationServer3D.map_get_closest_point(nav,want)
		if at.distance_to(want) > 1.7 or not v.contains(at):
			continue
		var feet := _feet(at)
		if not feet.is_finite() or not _in_bounds(feet):
			continue
		var name_zone := String(ZoneVolume.zone_at(get_tree(), feet + Vector3.UP * 0.25))
		if name_zone.is_empty() or (name_zone != String(v.zone_id) and not allow_overlap):
			continue
		if _occupied(feet, map.player._capsule, WORLD | EDGE):
			continue
		for pt in samples:
			if at.distance_to(pt.pos) < 0.5:
				return true
		var key := name_zone + "_" + str(zones[name_zone].samples)
		samples.append({"id":key, "zone":name_zone, "pos":at})
		report.points.append({"id":key, "position":_xyz(feet), "volume":String(v.zone_id)})
		zones[name_zone].samples += 1
		counts.samples += 1
		return true
	return false


# Independent of generator node names and dimensions. A ray must hit the
# visible top, and both capsules must overlap that same solid on the floor.
func _check_cover(zombie: CapsuleShape3D) -> void:
	report.cover = []
	for row: Array in [
		["Old Cellar landing crate", Vector3(-2.4, -3.2, 18.0), 0.55],
		["Guard crate", Vector3(4.5, -3.2, 3.8), 0.55],
		["Pantry crate", Vector3(6.4, -3.2, 0.95), 0.45],
		["Tower lower crate", Vector3(3.85, 6.2, 46.5), 0.55],
		["Tower upper crate", Vector3(3.85, 12.0, 44.6), 0.5],
		["East field loose drum", Vector3(48.3, 0, 45.0), 0.58],
		["Guard hut barrel", Vector3(86.08, 0, 29.55), 0.85],
		["Stable feed trough", Vector3(6.6, 0, 22.4), 0.68],
		["Stable water trough", Vector3(4.95, 0, 23.9), 0.5],
		["West manger", Vector3(12.0, 0, 22.4), 0.85],
		["East manger", Vector3(16.8, 0, 22.4), 0.85],
		["Bank counter", Vector3(-4.5, 0, 58.8), 1.05],
	]:
		var at: Vector3 = row[1]
		var top := at + Vector3.UP * float(row[2])
		var ray := PhysicsRayQueryParameters3D.create(top + Vector3.UP * 0.16, at, Zombie.LAYER_WORLD)
		var hit := space.intersect_ray(ray)
		var body := hit.get("collider") as StaticBody3D
		var shot := body != null and (hit.position as Vector3).distance_to(top) < 0.05
		var player_block := body != null and _capsule_hits(map.player._capsule, at, body)
		var walker_block := body != null and _capsule_hits(zombie, at, body)
		var offset := NavigationServer3D.map_get_closest_point(nav, at) - at
		var gap := Vector2(offset.x, offset.z).length()
		report.cover.append({"label":row[0], "at":_xyz(at), "bullet":shot,
			"player":player_block, "zombie":walker_block, "nav_offset_m":snappedf(gap, 0.01)})
		if not shot or not player_block or not walker_block:
			_issue("missing_cover", row[0], at)
		if gap < 0.15:
			_issue("path_through_cover", row[0], at)
	var customer := Vector3(-4.5, 0, 57.65)
	if _occupied(customer, walker, WORLD) or not _connected(Vector3(-4.5, 0, 55), customer):
		_issue("bank_approach", "Customer floor", customer)


func _capsule_hits(shape: CapsuleShape3D, at: Vector3, body: StaticBody3D) -> bool:
	probe.shape = shape
	probe.collision_mask = WORLD
	probe.transform = Transform3D(Basis.IDENTITY, at + Vector3.UP * (shape.height * 0.5 + 0.04))
	probe.motion = Vector3.ZERO
	for hit in space.intersect_shape(probe, 8):
		if hit.collider == body:
			return true
	return false


func _check_navigation() -> void:
	var polygons := 0
	var unsupported := 0
	var outside := 0
	var blocked := 0
	report.polygon_notes = []
	for nr: NavigationRegion3D in map.find_children("*", "NavigationRegion3D", true, false):
		if not nr.enabled or nr.navigation_mesh == null:
			continue
		var nm := nr.navigation_mesh
		var verts := nm.vertices
		for j in nm.get_polygon_count():
			var poly := nm.get_polygon(j)
			var at := Vector3.ZERO
			for index in poly:
				at += verts[index]
			at = nr.to_global(at / poly.size())
			polygons += 1
			var p := _feet(at)
			var reason := ""
			if not _in_bounds(at):
				outside += 1
				reason = "bounds"
			elif not p.is_finite():
				unsupported += 1
				reason = "no_floor"
			elif _occupied(p,walker,WORLD):
				blocked += 1
				reason = "capsule"
			if reason != "":
				report.polygon_notes.append({"region":str(map.get_path_to(nr)), "polygon":j, "at":_xyz(at), "reason":reason,
					"hit":_sweep(walker,p,p) if reason == "capsule" else ""})
	report.polygons = {"tested":polygons, "unsupported":unsupported, "out_of_bounds":outside, "occupied":blocked}
	if polygons == 0 or outside > 0 or unsupported > 0:
		_issue("nav_polygon_floor_or_bounds", str(outside + unsupported), Vector3.ZERO)
	for link: NavigationLink3D in map.find_children("*", "NavigationLink3D", true, false):
		if link.has_meta(ClimbLink.META):
			var a := link.to_global(link.start_position)
			var b := link.to_global(link.end_position)
			var path_ok := link.enabled and _connected(a,b) and (not link.bidirectional or _connected(b,a))
			report.links.append({"name":str(map.get_path_to(link)), "from":_xyz(a), "to":_xyz(b), "enabled":link.enabled, "connected":path_ok})
			if not path_ok:
				_issue("disconnected_climb",str(link.name),a)


func _connected(a: Vector3, b: Vector3) -> bool:
	var path := NavigationServer3D.map_get_path(nav,a,b,true,map.director.nav_mask)
	return not path.is_empty() and path[0].distance_to(a) < 1.5 and path[-1].distance_to(b) < 1.5


func _origin(sp: ZombieSpawn) -> void:
	var start := sp.global_position
	var label := str(map.get_path_to(sp))
	var row := {"spawn":label, "kind":str(sp.kind), "zone":str(sp.zone_id), "at":_xyz(start), "enabled":sp.enabled,
		"unreachable":[], "walker_clips":[], "foreman_clips":[], "support_gaps":[]}
	report.spawn_details.append(row)
	if not sp.enabled:
		return
	counts.spawns += 1
	if not report.source_zones.has(row.zone):
		report.source_zones[row.zone] = {"markers":0,"tested":0,"connected":0}
	var src: Dictionary = report.source_zones[row.zone]
	src.markers += 1
	var feet := _feet(start)
	var snap := NavigationServer3D.map_get_closest_point(nav,start)
	row.projection_m = snappedf(snap.distance_to(start),0.01)
	if not _in_bounds(start) or not feet.is_finite():
		_issue("origin_out_of_bounds_or_unsupported", label, start)
	elif _occupied(feet,walker,WORLD):
		_issue("origin_inside_solid",label,start)
	if sp.kind == &"ground" and not map.director.spawn_spot_ok(start):
		_issue("director_would_replace_origin",label,start)
	if sp.kind == &"window":
		var w := sp.window()
		if w == null:
			_issue("missing_barricade",label,start)
			return
		counts.window_approaches += 1
		var approach := _route(start,w.outside_point())
		row.approach = {"outside":_xyz(w.outside_point()), "landing":_xyz(w.inside_point()), "flags":approach}
		if approach & NO_PATH:
			_issue("unreachable_barricade",label,start)
		start = w.inside_point()
	for pt in samples:
		var flags := _route(start,pt.pos)
		var dst: Dictionary = zones[pt.zone]
		counts.routes += 1
		src.tested += 1
		dst.routes += 1
		if flags & NO_PATH:
			row.unreachable.append(pt.id)
			continue
		counts.connected += 1
		dst.connected += 1
		src.connected += 1
		if flags & LINK:
			counts.scripted_climb += 1
		if flags & NO_SUPPORT:
			row.support_gaps.append(pt.id)
		if flags & CLIP:
			row.walker_clips.append(pt.id)
		elif (flags & NO_SUPPORT) == 0:
			dst.walker_clear += 1
			counts.walker_clear += 1
		if flags & BOSS_CLIP:
			row.foreman_clips.append(pt.id)
		elif (flags & NO_SUPPORT) == 0:
			dst.foreman_clear += 1
			counts.foreman_clear += 1
	if not row.unreachable.is_empty():
		_issue("unreachable_destinations_" + str(row.unreachable.size()), label, start)


func _route(a: Vector3, b: Vector3) -> int:
	params.start_position = a
	params.target_position = b
	NavigationServer3D.query_path(params,result)
	var path := result.path
	if path.is_empty() or path[0].distance_to(a) > 1.5 or path[-1].distance_to(b) > 1.5:
		return NO_PATH
	var types := result.path_types
	var flags := 0
	for i in range(1,path.size()):
		var first := path[i-1]
		var second := path[i]
		if i <= types.size() and types[i-1] == NavigationPathQueryResult3D.PATH_SEGMENT_TYPE_LINK and absf(first.y-second.y) > 1.0:
			flags |= LINK
			continue
		if first.distance_squared_to(second) < 0.001:
			continue
		var bucket: Dictionary
		if not segments.has(first):
			segments[first] = {}
		bucket = segments[first]
		if not bucket.has(second):
			bucket[second] = _segment(first,second)
		var cached: Dictionary = bucket[second]
		flags |= int(cached.flags)
		if cached.flags != 0:
			cached.count += 1
		if replay and cached.flags & CLIP and not cached.has("approach"):
			# Include the lead-in and exit. A tangent corner alone can be
			# shorter than the stopping distance or inside a stair nosing.
			var enter := _lead(path, types, i - 1, -1)
			var exit := _lead(path, types, i, 1)
			if enter.distance_to(exit) > 1.0:
				cached.approach = approaches.size()
				approaches[cached.approach] = [enter, exit]
	return flags


func _lead(path: PackedVector3Array, types: PackedInt32Array, at: int, step: int) -> Vector3:
	var position := path[at]
	var left := 2.0
	while left > 0.0 and at + step >= 0 and at + step < path.size():
		var link := mini(at, at + step)
		if link < types.size() and types[link] == NavigationPathQueryResult3D.PATH_SEGMENT_TYPE_LINK:
			break
		at += step
		var length := position.distance_to(path[at])
		position = position.move_toward(path[at], left)
		left -= length
	return position


## Replay only the questionable sections with an actual actor. Suppress
## recovery, attacks and other bodies so a teleport cannot mask a blockage.
func _walk_clips(ordered: Array) -> void:
	var dir := map.director
	var was_processing := dir.is_physics_processing()
	var saved_budget := Zombie.repath_budget
	var per_tick := int(GLData.table("enemies")["repath"]["budget_per_frame"])
	dir.set_physics_process(false)
	var tested := 0
	var arrived := 0
	for item: Dictionary in ordered:
		if (int(item.flags) & CLIP) == 0:
			continue
		tested += 1
		if not item.has("approach"):
			continue
		var pair: Array = approaches[item.approach]
		var start := _feet(pair[0])
		var end := _feet(pair[1])
		if not start.is_finite() or not end.is_finite():
			continue
		var z := dir.activate_reserved(RoundManager.take_extra_spawn(), start + Vector3.UP * 0.04)
		if z == null:
			continue
		z._enter(Zombie.State.CHASE)
		z.set_physics_process(false)
		z.force_repath()
		var ticks := 0
		while ticks < ceili((start.distance_to(end) / 4.0 + 3.0) * 60.0):
			await get_tree().physics_frame
			# The paused director normally renews this every physics tick.
			Zombie.repath_budget = per_tick
			z._nav_move(end, 4.0, 1.0 / 60.0, 0.4)
			ticks += 1
			if z.global_position.distance_to(end) < 0.8:
				break
		var reached := z.global_position.distance_to(end) < 0.8
		item.walk = {"start":_xyz(start), "goal":_xyz(end), "end":_xyz(z.global_position), "ticks":ticks, "arrived":reached}
		if reached:
			arrived += 1
		else:
			print("[walk] stopped ", item.hit, " ", item.walk)
		z.deactivate()
		dir.on_zombie_returned(z)
	Zombie.repath_budget = saved_budget
	dir.set_physics_process(was_processing)
	if arrived != tested:
		_issue("walker_replay_failed", "%d of %d" % [tested - arrived, tested], Vector3.ZERO)
	report.walk_clips = {"arrived":arrived, "tested":tested}
	print("[walk] ", arrived, "/", tested, " approaches reached")


func _segment(a: Vector3,b: Vector3) -> Dictionary:
	counts.segments += 1
	var p := _feet(a)
	var q := _feet(b)
	var flags := 0
	var cause := ""
	if not p.is_finite() or not q.is_finite():
		flags |= NO_SUPPORT
		cause = "unsupported waypoint"
	else:
		var w := _sweep(walker,p,q)
		var f := _sweep(foreman,p,q)
		if w != "":
			flags |= CLIP
			cause = w
		if f != "":
			flags |= BOSS_CLIP
			if cause == "":
				cause = f
	var item := {"flags":flags,"count":0}
	if flags != 0:
		item.from = _xyz(a)
		item.to = _xyz(b)
		item.hit = cause
		if flags & CLIP:
			# A direct cast on a corner overstates the risk. Retain the hit
			# and record whether a small parallel adjustment clears it.
			item.walker_offset_clear = false
			var side := (q - p).cross(Vector3.UP).normalized()
			for offset: float in [0.2,-0.2,0.4,-0.4]:
				var pa := p + side * offset
				var pb := q + side * offset
				if _feet(pa).is_finite() and _feet(pb).is_finite() and _sweep(walker,pa,pb) == "":
					item.walker_offset_clear = true
					break
		blockers[counts.segments] = item
	return item


func _sweep(cap: CapsuleShape3D, a: Vector3, b: Vector3) -> String:
	probe.collision_mask = WORLD
	probe.shape = cap
	probe.transform = Transform3D(Basis.IDENTITY,a + Vector3.UP * (STEP + cap.height * 0.5))
	probe.motion = Vector3.ZERO
	var hit := space.intersect_shape(probe,1)
	if hit.is_empty():
		probe.motion = b - a
		var motion := space.cast_motion(probe)
		if motion.size() < 2 or motion[0] >= 0.99999:
			return ""
		probe.transform = probe.transform.translated(probe.motion * motion[1])
		probe.motion = Vector3.ZERO
		hit = space.intersect_shape(probe,1)
	if hit.is_empty():
		return "glancing contact"
	var body := hit[0].collider as CollisionObject3D
	if body == null:
		return "static geometry"
	var shape_node := body.shape_owner_get_owner(body.shape_find_owner(hit[0].shape)) as Node
	return str(map.get_path_to(shape_node if shape_node != null else body))


func _meshes() -> void:
	var stats := {"examined":0, "actor_or_effect":0, "art_only_trim":0, "world_overlap":0, "outside_walk_space":0, "review":0}
	var box := BoxShape3D.new()
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = box
	q.collision_mask = WORLD | EDGE | Barricade.LAYER_BARRICADE
	report.collision = {"counts":stats, "review":[], "review_by_kind":{}, "art_examples":[],
		"art_rule":"Thin details, short trim, decals, sky, particles and shadow-only geometry usually rely on a backing surface.",
		"review_rule":"No world collision inside a 76% inner box, within walking height and 2.5 m horizontally of the navmesh. Inspect grouped art and hollow objects manually."}
	for n: Node in map.find_children("*","GeometryInstance3D",true,false):
		var g := n as GeometryInstance3D
		var label := str(map.get_path_to(g))
		var mesh: Mesh
		var multi: MultiMesh
		if g is MeshInstance3D:
			mesh = g.mesh
		elif g is MultiMeshInstance3D and g.multimesh != null:
			multi = g.multimesh
			mesh = multi.mesh
		elif not g is CSGShape3D:
			stats.actor_or_effect += 1
			continue
		if g.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY or (g is MeshInstance3D and g.skin != null) or _actor(g):
			stats.actor_or_effect += 1
			continue
		if not g is CSGShape3D and mesh == null:
			continue
		var local := mesh.get_aabb() if mesh != null else g.get_aabb()
		for i in (multi.instance_count if multi != null else 1):
			stats.examined += 1
			var xf := g.global_transform
			if multi != null:
				xf = xf * multi.get_instance_transform(i)
			var dims := xf.basis.get_scale().abs() * local.size
			var centre := xf * local.get_center()
			if mesh is QuadMesh or mesh is PlaneMesh or dims[dims.min_axis_index()] < 0.09 or dims[dims.max_axis_index()] < 0.36:
				stats.art_only_trim += 1
				if report.collision.art_examples.size() < 12:
					report.collision.art_examples.append({"node":label, "at":_xyz(centre), "size":_xyz(dims)})
				continue
			if not _in_bounds(centre):
				stats.outside_walk_space += 1
				continue
			box.size = dims * 0.76
			q.transform = Transform3D(xf.basis.orthonormalized(),centre)
			if not space.intersect_shape(q,1).is_empty():
				stats.world_overlap += 1
				continue
			var close := NavigationServer3D.map_get_closest_point(nav,centre)
			var world_box := xf * local
			if world_box.position.y > close.y + 1.85 or world_box.end.y < close.y - 0.22 or Vector2(close.x-centre.x,close.z-centre.z).length() > 2.5:
				stats.outside_walk_space += 1
				continue
			stats.review += 1
			var kind := _review_kind(g, label)
			var groups: Dictionary = report.collision.review_by_kind
			groups[kind] = int(groups.get(kind,0)) + 1
			report.collision.review.append({"node":label, "instance":i, "at":_xyz(centre), "size":_xyz(dims),
				"zone":String(ZoneVolume.zone_at(get_tree(),close)), "kind":kind})


func _review_kind(node: Node3D, label: String) -> String:
	if label.begins_with("StaticBatches/") or label.begins_with("TheDeep/Bay_"):
		return "merged_art"
	if label.begins_with("Landscape/") or label.contains("Lights/") or label.contains("/Lights"):
		return "scenery"
	while node != null and node != map:
		if not node.visible:
			return "hidden_or_conditional"
		if node is Interactable:
			return "interaction"
		if node is StaticBody3D and node.collision_layer == 0:
			return "disabled"
		node = node.get_parent() as Node3D
	return "unclassified_prop"


func _actor(n: Node) -> bool:
	while n != map and n != null:
		if n is CharacterBody3D or n is ZombieDirector or n is BuyDoor or n is GPUParticles3D:
			return true
		n = n.get_parent()
	return false
