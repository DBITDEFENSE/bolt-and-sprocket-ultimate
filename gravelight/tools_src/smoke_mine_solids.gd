extends Node
## godot --headless --audio-driver Dummy --fixed-fps 60 --path . res://gravelight/tools_src/smoke_mine_solids.tscn
## Sample authored positions in the runtime mine. No dependency on node names,
## material batching, or how many collision shapes represent each object.

const CART_START := Vector3(20.1, -19, 16.1)
const CART_END := Vector3(20.1, -19, 19.9)
# Keep the horizontal sweep above the low rail tops and walkable duckboards.
const LIFT := 0.14

var _map: MapRoot
var _space: PhysicsDirectSpaceState3D
var _nav: RID
var _failed: int = 0


func _ready() -> void:
	ProfileSave.path = "user://_qa_mine_solids_profile.json"
	ProfileSave.profile = ProfileSave.new_profile()
	GLSettings.path = "user://_qa_mine_solids_settings.cfg"
	_run.call_deferred()


func _check(ok: bool, label: String) -> void:
	print("[mine] %s %s" % ["ok" if ok else "FAIL", label])
	if not ok:
		_failed += 1


func _ray(from: Vector3, to: Vector3) -> bool:
	return not _space.intersect_ray(PhysicsRayQueryParameters3D.create(from, to, 1)).is_empty()


func _sweep(shape: CapsuleShape3D, from: Vector3, to: Vector3) -> bool:
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = shape
	query.collision_mask = 1
	query.transform = Transform3D(Basis.IDENTITY, from + Vector3.UP * (shape.height * 0.5 + LIFT))
	if not _space.intersect_shape(query, 1).is_empty():
		return false
	if from.is_equal_approx(to):
		return true
	query.motion = to - from
	return _space.cast_motion(query)[0] >= 1.0


func _solid(label: String, feet: Vector3, height: float, offset: Vector3) -> void:
	var aim := feet + Vector3.UP * height
	var hit := _ray(aim + offset, aim)
	var player := _map.player._capsule
	var clear_start := _sweep(player, feet + offset, feet + offset)
	var blocked := not _sweep(player, feet + offset, feet)
	_check(hit and clear_start and blocked, "%s (ray %s, start clear %s, capsule blocked %s)" % [label, hit, clear_start, blocked])


func _route(from: Vector3, to: Vector3, capsule: CapsuleShape3D) -> bool:
	var path := NavigationServer3D.map_get_path(_nav, from, to, true, _map.director.nav_mask)
	if path.is_empty() or path[0].distance_to(from) > 0.65 or path[-1].distance_to(to) > 0.65:
		print("[mine] incomplete route %s to %s: %s" % [from, to, path])
		return false
	for i: int in range(1, path.size()):
		if not _sweep(capsule, path[i - 1], path[i]):
			print("[mine] blocked segment %s -> %s on route %s to %s" % [path[i - 1], path[i], from, to])
			return false
	return true


func _check_polygons(groups: Dictionary, capsule: CapsuleShape3D) -> void:
	var checked := 0
	var blocked := 0
	for cell: Node in groups.values():
		for child: Node in cell.get_children():
			if not child is NavigationRegion3D:
				continue
			var region := child as NavigationRegion3D
			var mesh := region.navigation_mesh
			var vertices := mesh.vertices
			for i: int in mesh.get_polygon_count():
				var poly := mesh.get_polygon(i)
				var centre := Vector3.ZERO
				for index: int in poly:
					centre += vertices[index]
				centre = region.to_global(centre / poly.size())
				checked += 1
				if not _sweep(capsule, centre, centre):
					blocked += 1
					print("[mine] blocked polygon centre ", centre)
					var query := PhysicsShapeQueryParameters3D.new()
					query.shape = capsule
					query.collision_mask = 1
					query.transform = Transform3D(Basis.IDENTITY, centre + Vector3.UP * (capsule.height * 0.5 + LIFT))
					for hit: Dictionary in _space.intersect_shape(query):
						var body := hit.collider as CollisionObject3D
						var owner_node := body.shape_owner_get_owner(body.shape_find_owner(hit.shape)) as Node3D
						print("[mine] blocker ", owner_node.get_path(), " at ", owner_node.global_position)
	_check(checked > 0 and blocked == 0, "zombie clearance at %d polygon centres (%d blocked)" % [checked, blocked])


func _check_shafts(deep: Node, capsule: CapsuleShape3D) -> void:
	# A complete navigation path alone is insufficient. The ordinary floor
	# is still solid at both ends, so the AI must use its ladder drop.
	_check(deep.climbs.size() == (9 if deep.line != null else 5), "all Deep shafts present")
	for key: String in deep.climbs:
		var link: NavigationLink3D = deep.climbs[key]
		var down: LadderClimb = deep.paths[key + "_down"]
		var up: LadderClimb = deep.paths[key + "_up"]
		_check(link.bidirectional and link.has_meta(ClimbLink.META)
				and link.get_meta(ClimbLink.LINE, Vector2.INF) == down.line and down.line == up.line
				and link.get_meta(ClimbLink.DROP, false), key + " uses the same ladder for pursuit both ways")
		for at: Vector3 in [link.to_global(link.start_position), link.to_global(link.end_position)]:
			_check(_sweep(capsule, at, at) and _ray(at + Vector3.UP * 0.35, at + Vector3.DOWN * 0.5),
					"%s enemy landing clear and supported at %s" % [key, at])


func _run() -> void:
	Campaign.reset()
	GameState.bot_count = 0
	_map = (load("res://gravelight/maps/map00_crossroads/map00.tscn") as PackedScene).instantiate() as MapRoot
	_map.auto_rounds = false
	get_tree().root.add_child(_map)
	for i: int in 20:
		await get_tree().physics_frame
	var deep := get_tree().get_first_node_in_group(&"inn_deep")
	_space = _map.get_world_3d().direct_space_state
	_nav = _map.get_world_3d().navigation_map
	var bays: Dictionary = deep.gen.bays
	var covered := 0
	var total := {"meshes": 0, "existing": 0, "trim": 0, "added": 0}
	for centre: Vector3 in bays:
		var cell: Node = deep.gen.groups[centre]
		var audit: Dictionary = cell.get_node("MineSolids").get_meta("audit")
		for key: String in total:
			total[key] += int(audit[key])
		var floor_hit := _ray(centre + Vector3.UP * 0.6, centre + Vector3.DOWN * 0.5)
		var roof_hit := _ray(centre + Vector3.UP * 1.85, centre + Vector3.UP * 3.45)
		if floor_hit and roof_hit:
			covered += 1
		else:
			print("[mine] missing shell at %s, floor %s, roof %s" % [centre, floor_hit, roof_hit])
	_check(total.meshes > 0 and total.meshes == total.existing + total.trim + total.added, "bay mesh audit %s" % str(total))
	_check(covered == bays.size() and covered >= 26, "floor and ceiling in %d/%d bays" % [covered, bays.size()])
	_solid("ore cart", Vector3(20.2, -19, 18), 0.76, Vector3.LEFT * 2.2)
	_solid("chapel pew", Vector3(18.98, -10, 11.55), 0.54, Vector3.LEFT * 1.5)
	_solid("salt drift rock", Vector3(20.72, -10, -21.5), 1.46, Vector3.LEFT * 2.72)
	_solid("drift timber", Vector3(20.56, -10, -24.1), 1.31, Vector3.LEFT * 2.56)
	_solid("well barrel", Vector3(13, -10, 39.5), 0.45, Vector3.LEFT * 1.4)
	_solid("tipped cask", Vector3(13, -10, 20.65), 0.31, Vector3.LEFT * 1.7)
	_solid("tally desk", Vector3(-0.4, -10, 15), 0.51, Vector3.BACK * 1.6)
	_solid("stacked crates", Vector3(4.86, -10, 15.3), 0.65, Vector3.BACK * 1.65)
	_solid("switch house tank", Vector3(8, -19, 7.17), 1.28, Vector3.BACK * 1.7)
	_solid("winding drum", Vector3(29, -19, 10), 0.96, Vector3.LEFT * 1.67)
	_solid("intake riser", Vector3(3.58, -19, 6.52), 1.55, Vector3.BACK * 1.53)
	_solid("bottom altar", Vector3(26, -27, 8), 0.58, Vector3.BACK * 2.0)
	_solid("collapse rubble", Vector3(20.94, -10, 15.2), 0.62, Vector3.BACK * 1.8)
	_solid("closed cache", Vector3(22, -10, 18), 1.0, Vector3.LEFT * 1.5)
	for wall: Node in deep.walls.values():
		wall.unseal(false)
	for i: int in 5:
		await get_tree().physics_frame
	_check(not _ray(Vector3(20.5, -9, 18), Vector3(23.5, -9, 18)), "cache passage clear after opening")
	var z := _map.director.activate_reserved(RoundManager.take_extra_spawn(), CART_START)
	z.set_physics_process(false)
	z._enter(Zombie.State.CHASE)
	var shape := z._collision.shape as CapsuleShape3D
	_check_shafts(deep, shape)
	_check_polygons(deep.gen.groups, shape)
	var connected := 0
	var pairs := 0
	for centre: Vector3 in bays:
		for direction: Vector3 in [Vector3.RIGHT, Vector3.BACK]:
			var next := centre + direction * 8.0
			if bays.has(next):
				pairs += 1
				if _route(centre, next, shape):
					connected += 1
	_check(connected == pairs and pairs > 0, "zombie clearance between adjacent bays (%d/%d)" % [connected, pairs])
	_check(not _sweep(shape, CART_START, CART_END) and _route(CART_START, CART_END, shape), "navigation detours around ore cart")
	var lateral := 0.0
	for i: int in 360:
		await get_tree().physics_frame
		z._nav_move(CART_END, 2.0, 1.0 / 60.0, 0.4)
		lateral = maxf(lateral, absf(z.global_position.x - CART_START.x))
		if z.global_position.distance_to(CART_END) < 0.5:
			break
	_check(z.global_position.distance_to(CART_END) < 0.5 and lateral > 0.9,
		"a live zombie walked around the cart to %s (detour %.2fm)" % [z.global_position, lateral])
	print("[mine] RESULT %s (%d failed)" % ["PASS" if _failed == 0 else "FAIL", _failed])
	get_tree().quit(_failed)
