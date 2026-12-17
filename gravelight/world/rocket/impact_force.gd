extends RefCounted
## Damage follows the actual first contact. Only the server awards kills.
## The cellar is shielded by the slab, including during an inn collapse.

static func attenuation(distance: float, inner: float, outer: float) -> float:
	return 1.0 - smoothstep(inner,maxf(outer,inner+0.01),distance)


static func apply(map: MapRoot, at: Vector3, pid: int, source: Node, collapse: bool) -> void:
	var cfg := V2Schedule.sec("impact")
	var inner := float(cfg.kill_radius_m)
	var outer := float(cfg.blast_radius_m)
	var push := float(cfg.push_mps)
	for z: Zombie in map.director.active_zombies():
		if not is_instance_valid(z) or not z.is_active() or z.global_position.y < -0.4:
			continue
		var offset := z.global_position + Vector3.UP - at
		var d := offset.length()
		var buried: bool = collapse and source._inside(z.global_position)
		if d >= outer and not buried:
			continue
		var k := attenuation(d,inner,outer)
		var away := Vector3(offset.x,0,offset.z).normalized()
		if away.is_zero_approx():
			away = Vector3.RIGHT
		var amount := float(cfg.outer_damage)*k
		if d <= inner or buried:
			amount = maxf(maxf(5000.0,z.hp*4.0),amount)
		if not z.take_blast(amount,&"torso",&"v2_launch",pid,away,true) and z.is_active():
			z.force_stagger()
			z.external_push(away*push*k,0.45,pid,&"v2_launch")
	for p: Player in map.players.values():
		if not is_instance_valid(p) or not p.is_alive() or p.global_position.y < -0.4 or PerkManager.v2_immune(p.player_id):
			continue
		var offset := p.global_position + Vector3.UP - at
		var k := attenuation(offset.length(),0.0,float(cfg.player_radius_m))
		if k > 0.0:
			p.take_hit(float(cfg.player_damage)*k*(0.5 if p.has_explosive_immunity() else 1.0),source)
			p.apply_knockback(Vector3(offset.x,0,offset.z).normalized()*push*k*0.72)
	# Include loose physics props and active ragdoll bones. Query only near
	# the impact instead of walking every prop on the map.
	var ball := SphereShape3D.new()
	ball.radius = outer
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = ball
	query.transform = Transform3D(Basis.IDENTITY,at)
	var seen := {}
	for hit: Dictionary in map.get_world_3d().direct_space_state.intersect_shape(query,1024):
		var part: Object = hit.collider
		if not (part is RigidBody3D or part is PhysicalBone3D) or seen.has(part):
			continue
		seen[part] = true
		if part.global_position.y < -0.4 or (part is RigidBody3D and part.freeze):
			continue
		var offset: Vector3 = part.global_position-at
		var k := attenuation(offset.length(),0.0,outer)
		var lift := Vector3(offset.x,0,offset.z).normalized()+Vector3.UP*0.56
		part.apply_central_impulse(lift*float(part.mass)*k*push)
