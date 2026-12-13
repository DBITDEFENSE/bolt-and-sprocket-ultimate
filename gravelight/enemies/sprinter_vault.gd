extends RefCounted
## A short cut over cover. Use the actual upright zombie capsule for each
## segment, including the landing. No collision exceptions or navmesh edits.

const WORLD := 1
const DOOR := 1 << 8


static func _ray(space: PhysicsDirectSpaceState3D, a: Vector3, b: Vector3) -> Dictionary:
	var q := PhysicsRayQueryParameters3D.create(a, b, WORLD | DOOR)
	q.hit_from_inside = true
	return space.intersect_ray(q)


static func _solid(hit: Dictionary) -> bool:
	return not hit.is_empty() and hit.collider is StaticBody3D and (hit.collider.collision_layer & DOOR) == 0


static func plan(actor: CharacterBody3D, goal: Vector3, cfg: Dictionary) -> PackedVector3Array:
	var start := actor.global_position
	var dir := goal - start
	dir.y = 0.0
	var dist := dir.length()
	if dist < 2.0 or dist > 16.0:
		return []
	dir /= dist
	var space := actor.get_world_3d().direct_space_state
	var front: Dictionary
	for h: float in [0.5, 0.94]:
		var from := start + Vector3.UP * h
		front = _ray(space, from, from + dir * float(cfg.range_m))
		if not front.is_empty():
			break
	if not _solid(front) or (front.normal as Vector3).dot(dir) > -0.65:
		return []
	var edge: float = (front.position - start).dot(dir)
	var beyond := edge + float(cfg.depth_m)
	if dist < beyond + 0.65:
		return []
	var lip := start + dir * (edge + 0.055)
	var top := _ray(space, lip + Vector3.UP * (float(cfg.height_m) + 0.02), lip)
	if not _solid(top) or top.normal.y < 0.72 or top.position.y <= start.y + 0.4:
		return []
	var end := start + dir * beyond
	var ground := _ray(space, end + Vector3.UP * float(cfg.height_m), end - Vector3.UP * float(cfg.drop_m))
	if not _solid(ground) or ground.normal.y < 0.72:
		return []
	# Only mantle a deep platform if the prey is up there too.
	if ground.position.y > start.y + 0.4 and goal.y < ground.position.y - 0.35:
		return []
	var rise := Vector3.UP * (float(top.position.y) + 0.1 - start.y)
	var points := PackedVector3Array([start, start + dir * maxf(0.0, edge - 0.36) + rise,
			end + rise, ground.position + Vector3.UP * 0.035])
	var pose := actor.global_transform
	for i: int in 3:
		pose.origin = points[i]
		if actor.test_move(pose, points[i + 1] - points[i]):
			return []
	return points


static func at(points: PackedVector3Array, phase: float) -> Vector3:
	if phase < 0.32:
		return points[0].lerp(points[1], 1.0 - pow(1.0 - phase / 0.32, 1.6))
	if phase < 0.7:
		return points[1].lerp(points[2], (phase - 0.32) / 0.38)
	return points[2].lerp(points[3], pow(minf(1.0, (phase - 0.7) / 0.30), 2.0))
