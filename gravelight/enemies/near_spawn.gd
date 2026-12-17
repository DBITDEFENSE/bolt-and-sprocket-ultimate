extends RefCounted
## Host-side ground placement. Run in a physics tick once the map has synced.
## The returned position is at the feet. INF asks the caller to retry later.

const SOLIDS := Zombie.LAYER_WORLD | Zombie.LAYER_DOOR | Barricade.LAYER_BARRICADE
const ATTEMPTS := 24


static func find(dir: ZombieDirector, min_m: float, max_m: float, radius: float = 0.4, height: float = 1.8, prefer_hidden: bool = true, boss: bool = false, anchor: Vector3 = Vector3.INF) -> Vector3:
	if not is_instance_valid(dir) or not dir.is_inside_tree() or dir.nav_mask == 0:
		return Vector3.INF
	var world := dir.get_world_3d()
	var nav := world.navigation_map
	var players := dir._alive_players()
	if players.is_empty() or NavigationServer3D.map_get_iteration_id(nav) == 0:
		return Vector3.INF
	var space := world.direct_space_state
	var occupants := dir.active_zombies()
	var body := CapsuleShape3D.new()
	body.radius = radius
	body.height = height
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = body
	query.collision_mask = SOLIDS | Zombie.LAYER_PLAYER | Zombie.LAYER_ZBODY
	var down := PhysicsRayQueryParameters3D.new()
	down.collision_mask = Zombie.LAYER_WORLD
	var fallback := Vector3.INF
	# Companions may have wandered to another zone. Check spacing against
	# everyone, but put a boss near a human whenever one is still standing.
	var targets := players
	if boss:
		var humans := players.filter(func(p: Player) -> bool: return not p.is_bot)
		if not humans.is_empty():
			targets = humans
	var first := dir._rng.randi_range(0, targets.size() - 1)
	var offset := dir._rng.randf_range(-0.8, 0.8)
	for i: int in ATTEMPTS:
		var p := targets[(first + i) % targets.size()]
		# Fan out from behind, interleaving players and varying the radius.
		var angle := p.global_rotation.y + offset + floorf(float(i) / targets.size()) * 2.39996
		var goal := anchor if anchor.is_finite() else p.global_position
		var want := goal + Vector3(sin(angle), 0, cos(angle)) * dir._rng.randf_range(min_m, max_m)
		# The first point projects the candidate onto an enabled navigation
		# layer. Search towards the player since links may be one-way. A
		# disconnected island can return a non-empty but partial path.
		var path := NavigationServer3D.map_get_path(nav, want, goal, true, dir.nav_mask)
		if path.is_empty() or path[-1].distance_to(goal) > 1.5:
			continue
		var pt := path[0]
		if pt.distance_to(goal) > max_m or not dir._in_open_zone(pt):
			continue
		down.from = pt + Vector3.UP * 0.35
		down.to = pt + Vector3.DOWN * 0.8
		var hit := space.intersect_ray(down)
		if hit.is_empty() or (hit["normal"] as Vector3).y < 0.85:
			continue
		var feet: Vector3 = hit["position"] + Vector3.UP * 0.04
		# Several bakes place polygons 0.5 m above the actual floor.
		# The vertical ray already fixes x/z, so check the floor level here.
		if boss and (absf(feet.y - pt.y) > 0.75 or dir.landing_near(feet).is_finite()):
			continue
		if feet.distance_to(goal) > max_m or not _spaced(feet, min_m, radius, players, occupants):
			continue
		query.transform = Transform3D(Basis.IDENTITY, feet + Vector3.UP * (height * 0.5))
		if not space.intersect_shape(query, 1).is_empty():
			continue
		path.append(goal)
		if dir._crosses_closed_door(path) or dir._crosses_window(path) or not _short_route(path, max_m, space):
			continue
		if not prefer_hidden or not _visible(feet + Vector3.UP * (height * 0.7), players, space):
			return feet
		if fallback == Vector3.INF:
			fallback = feet
	return fallback


## Physics may not reflect a previous placement in this same tick yet.
static func _spaced(at: Vector3, min_m: float, radius: float, players: Array[Player], occupants: Array[Zombie]) -> bool:
	for p: Player in players:
		if at.distance_to(p.global_position) < min_m:
			return false
	for z: Zombie in occupants:
		if at.distance_to(z.global_position) < radius + 0.5:
			return false
	return true


## Some runtime obstacles aren't carved out of the navigation mesh. Don't
## place an enemy across one, or nearby by distance but a long detour away.
static func _short_route(path: PackedVector3Array, limit: float, space: PhysicsDirectSpaceState3D) -> bool:
	var left := limit * 1.65
	var waist := Vector3.UP * 0.9
	for i: int in range(1, path.size()):
		var step := path[i - 1].distance_to(path[i])
		if step < 0.01:
			continue
		left -= step
		if left < 0.0:
			return false
		var ray := PhysicsRayQueryParameters3D.create(path[i - 1] + waist, path[i] + waist, SOLIDS)
		if not space.intersect_ray(ray).is_empty():
			return false
	return true


static func _visible(chest: Vector3, players: Array[Player], space: PhysicsDirectSpaceState3D) -> bool:
	for p: Player in players:
		if p.camera == null or not p.camera.is_position_in_frustum(chest):
			continue
		var ray := PhysicsRayQueryParameters3D.create(p.camera.global_position, chest, SOLIDS)
		if space.intersect_ray(ray).is_empty():
			return true
	return false
