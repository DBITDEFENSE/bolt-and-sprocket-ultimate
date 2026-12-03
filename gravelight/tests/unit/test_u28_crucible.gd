extends GutTest
## T-383 (UPDATE 28, the owner's list item 9: "a chest-high collider nobody can see stands in front of the Crucible on
## every map. It should go."): the Crucible's collider was fitted (ArtCollider, T-188) round every mesh under the node,
## the hidden offer holder's old violet bar too: a 0.7 x 0.12 m hull 1.2 m up and 1.5 m out in front of the mouth.
## Now the collider is the visible machine only, and walking, shooting and throwing at it from the front meet the
## machine's own plinth and face. The machine's own collision stays (the plinth, the drum, the buttresses).

var _free: Array = []


func after_each() -> void:
	for n: Variant in _free:
		if is_instance_valid(n):
			(n as Node).free()
	_free.clear()


func _machine() -> Crucible:
	var root: Node3D = Node3D.new()
	add_child(root)
	_free.append(root)
	var cr: Crucible = Crucible.new()
	root.add_child(cr)
	return cr


func _body(cr: Crucible) -> StaticBody3D:
	for c: Node in cr.get_children():
		if c is StaticBody3D:
			return c as StaticBody3D
	return null


## The local AABB of every hull of the machine's body.
func _hulls(body: StaticBody3D) -> Array:
	var out: Array = []
	for c: Node in body.get_children():
		var cs: CollisionShape3D = c as CollisionShape3D
		if cs == null or cs.is_queued_for_deletion() or not (cs.shape is ConvexPolygonShape3D):
			continue
		var pts: PackedVector3Array = (cs.shape as ConvexPolygonShape3D).points
		var ab: AABB = AABB(cs.transform * pts[0], Vector3.ZERO)
		for p: Vector3 in pts:
			ab = ab.expand(cs.transform * p)
		out.append(ab)
	return out


func test_nothing_of_the_collider_stands_out_in_front_of_the_machine() -> void:
	var cr: Crucible = _machine()
	await wait_physics_frames(2)
	var body: StaticBody3D = _body(cr)
	assert_not_null(body, "the machine keeps its body")
	var hulls: Array = _hulls(body)
	assert_gt(hulls.size(), 10, "the body is the fit of the art (many hulls), not the fallback box")
	var front: float = INF
	var chest: Array = []
	for ab: AABB in hulls:
		front = minf(front, ab.position.z)
		if ab.position.z < -1.25 and ab.end.y > 0.9 and ab.position.y < 1.6:
			chest.append(ab)
	assert_gt(front, -1.25, "the frontmost hull is the machine's own plinth (z -1.17), not the offer bar at -1.54 (got %.2f)" % front)
	assert_eq(chest.size(), 0, "no hull at chest height out in front of the face: %s" % [chest])
	# the machine itself still collides: a hull reaches up to the drum, one spans the plinth
	var tall: bool = false
	var plinth: bool = false
	for ab2: AABB in hulls:
		tall = tall or ab2.end.y > 2.0
		plinth = plinth or (ab2.position.y < 0.05 and ab2.size.x > 2.0)
	assert_true(tall, "the drum and the buttresses still collide")
	assert_true(plinth, "the plinth still collides")


func test_the_offer_holder_and_the_use_box_are_left_out_of_the_fit() -> void:
	var cr: Crucible = _machine()
	await wait_physics_frames(1)
	var body: StaticBody3D = _body(cr)
	var float_holder: Node3D = cr.get("_float") as Node3D
	assert_not_null(float_holder, "the offer holder exists")
	var holder_box: AABB = AABB(float_holder.position - Vector3(0.4, 0.1, 0.1), Vector3(0.8, 0.2, 0.2))
	for ab: AABB in _hulls(body):
		assert_false(ab.intersects(holder_box), "a hull where the hidden offer bar hangs: %s" % ab)
	assert_eq(cr.interact_offset, Vector3(0, 1.0, -0.95), "the use box did not move")
	assert_eq(cr.interact_size, Vector3(2.2, 2.0, 0.3), "the use box kept its size")


func test_a_capsule_walked_at_it_reaches_the_plinth() -> void:
	var cr: Crucible = _machine()
	await wait_physics_frames(3)
	var space: PhysicsDirectSpaceState3D = cr.get_world_3d().direct_space_state
	var cap: CapsuleShape3D = CapsuleShape3D.new()
	cap.radius = 0.35
	cap.height = 1.8
	for x: float in [-0.6, 0.0, 0.6]:
		var q: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
		q.shape = cap
		q.collision_mask = 1 << 8
		q.transform = Transform3D(Basis.IDENTITY, cr.global_position + Vector3(x, 0.93, -4.0))
		q.motion = Vector3(0, 0, 4.5)
		var r: PackedFloat32Array = space.cast_motion(q)
		var stop_z: float = -4.0 + 4.5 * r[0]
		assert_gt(stop_z, -1.55, "lane %.1f: the capsule walks up to the plinth (stopped at %.2f)" % [x, stop_z])
		assert_lt(stop_z, -1.0, "lane %.1f: and is stopped by the machine" % x)
	var hit: Dictionary = space.intersect_ray(PhysicsRayQueryParameters3D.create(cr.global_position + Vector3(0, 1.2, -4.0), cr.global_position + Vector3(0, 1.2, 1.0), 1 << 8))
	assert_false(hit.is_empty(), "a shot at chest height hits the machine")
	if not hit.is_empty():
		assert_gt((hit["position"] as Vector3).z - cr.global_position.z, -1.2, "and hits its face, not the air in front of it")


## T-383 (the owner's list item 5, the walled-in Crucible): Kaltenbrunn and der Kranich have the dead's walk behind the
## machine, so their housing bridges it (the walk stays open under a breast over head height); Groom Lake and Mondlicht
## have an off-navmesh bay behind it, which the housing now fills to the wall and the ceiling. (Where each part stands
## against the real navmesh is test_crucible_rooms' footprint test.)
func test_the_walled_in_housings_bridge_the_walk_or_fill_the_bay() -> void:
	for key: String in ["map01", "map04b"]:
		var room: Dictionary = CrucibleRoom.room_default(CrucibleRoom.config_for(key))
		var back: float = float(room["back"])
		var low: float = INF
		var deepest: float = -INF
		for e: Array in CrucibleRoom.layout(key):
			if str((e[1] as Dictionary).get("kind")) != "surround":
				continue
			for ab: AABB in e[2]:
				deepest = maxf(deepest, ab.end.z)
				if ab.end.z > CrucibleRoom.PLINTH_BACK + 0.05 and ab.position.z < back - 0.3:
					low = minf(low, ab.position.y)
		assert_gte(low, 2.3, "%s: nothing of the housing comes down below 2.3 m over the walk behind the machine (%.2f)" % [key, low])
		assert_gte(deepest, back - 0.05, "%s: the breast reaches the wall at %.2f (%.2f)" % [key, back, deepest])
	for key2: String in ["map04c", "map04d"]:
		var room2: Dictionary = CrucibleRoom.room_default(CrucibleRoom.config_for(key2))
		var top: float = -INF
		var deep: float = -INF
		for e2: Array in CrucibleRoom.layout(key2):
			if str((e2[1] as Dictionary).get("kind")) != "surround":
				continue
			for ab2: AABB in e2[2]:
				top = maxf(top, ab2.end.y)
				deep = maxf(deep, ab2.end.z)
		assert_gte(deep, float(room2["back"]) - 0.1, "%s: the housing fills the bay to the wall at %.2f (%.2f)" % [key2, float(room2["back"]), deep])
		assert_gte(top, float(room2["ceil"]) - 0.05, "%s: and meets the ceiling at %.2f (%.2f)" % [key2, float(room2["ceil"]), top])
