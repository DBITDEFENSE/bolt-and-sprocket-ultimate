extends GutTest
## UPDATE 25 (T-353): the wall check. A thrown or fired object never starts on the far side of a wall the eye is
## pressed against (projectiles spawned 0.7 m ahead with no wall test before); the pull-back sees teammates, doors
## and barricades in Heavy (never zombies) and only the world in Classic, as before. Own physics world (SubViewport).

var _vp: SubViewport
var _world: Node3D
var _p: Player


func before_each() -> void:
	_vp = SubViewport.new()
	_vp.own_world_3d = true
	add_child_autofree(_vp)
	_world = Node3D.new()
	_vp.add_child(_world)
	_p = Player.new()
	_p.bot_driven = true
	_world.add_child(_p)
	_p.set_physics_process(false)
	_p.set_process_unhandled_input(false)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func after_each() -> void:
	GLFeel.reset()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


## A box `thick` m deep whose near face is `dist` m ahead of the eye, on `layer` (a 1-based collision layer).
func _wall(dist: float, thick: float, layer: int) -> StaticBody3D:
	var b: StaticBody3D = StaticBody3D.new()
	b.collision_layer = 1 << (layer - 1)
	var cs: CollisionShape3D = CollisionShape3D.new()
	var bs: BoxShape3D = BoxShape3D.new()
	bs.size = Vector3(3.0, 3.0, thick)
	cs.shape = bs
	b.add_child(cs)
	_world.add_child(b)
	var cam: Camera3D = _p.camera
	b.global_transform = Transform3D(cam.global_basis, cam.global_position - cam.global_basis.z * (dist + thick * 0.5))
	return b


func test_a_projectile_starts_on_the_eyes_side_of_a_thin_wall() -> void:
	var cam: Camera3D = _p.camera
	var h: WeaponHolder = _p.weapons
	var ahead: float = GLFeel.f("gunfeel.wall.projectile_ahead")
	var want: Vector3 = cam.global_position - cam.global_basis.z * ahead
	assert_eq(h.spawn_point(cam.global_position, want), want, "no wall: the projectile starts where it always did")
	_wall(0.36, 0.04, 1)   # pressed against a 4 cm board, 0.36 m from the eye (the capsule is 0.35 m)
	await wait_physics_frames(2)
	var at: Vector3 = h.spawn_point(cam.global_position, want)
	var d: float = cam.global_position.distance_to(at)
	assert_lt(d, 0.36, "it starts in front of the board (%.3f m), not behind it" % d)
	assert_almost_eq(d, 0.36 - GLFeel.f("gunfeel.wall.spawn_gap"), 0.01, "spawn_gap short of the surface")


func test_doors_and_barricades_count_as_walls_for_a_spawn() -> void:
	var cam: Camera3D = _p.camera
	var h: WeaponHolder = _p.weapons
	_wall(0.3, 0.05, 9)   # a door
	await wait_physics_frames(2)
	var want: Vector3 = cam.global_position - cam.global_basis.z * 0.7
	assert_lt(cam.global_position.distance_to(h.spawn_point(cam.global_position, want)), 0.3, "a door stops the spawn point")


func test_the_grenade_spawn_is_clamped_too() -> void:
	var cam: Camera3D = _p.camera
	_wall(0.3, 0.04, 1)
	await wait_physics_frames(2)
	var h: WeaponHolder = _p.weapons
	h.call("_throw", GLData.table("weapons")["lethal"]["frag"])
	var g: Grenade = null
	for c: Node in _world.get_children():
		if c is Grenade:
			g = c
	assert_not_null(g, "a grenade was thrown")
	if g != null:
		var fwd: float = (g.global_position - cam.global_position).dot(-cam.global_basis.z)
		assert_lt(fwd, 0.3, "the grenade starts in front of the wall (%.3f m ahead)" % fwd)


func _pull_after(h: WeaponHolder) -> float:
	h.set("_wall_b", 0.0)
	for i: int in 40:
		h.call("_tick_wall_pull", 1.0 / 60.0)
	return float(h.get("_wall_b"))


func test_classic_pulls_back_from_the_world_only_and_heavy_from_teammates_doors_and_barricades() -> void:
	var h: WeaponHolder = _p.weapons
	var mate: StaticBody3D = _wall(0.45, 0.4, 2)   # a teammate's body (layer 2) right in front
	await wait_physics_frames(2)
	assert_almost_eq(_pull_after(h), 0.0, 0.001, "Classic: a teammate does not push the gun back (as before)")
	GLFeel.apply_preset("heavy")
	assert_gt(_pull_after(h), 0.5, "Heavy: the gun pulls back from a teammate")
	mate.free()
	var zed: StaticBody3D = _wall(0.45, 0.4, 4)   # a zombie's hitbox layer
	await wait_physics_frames(2)
	assert_almost_eq(_pull_after(h), 0.0, 0.001, "never from a zombie")
	zed.free()
	_wall(0.45, 0.2, 6)   # a barricade
	await wait_physics_frames(2)
	assert_gt(_pull_after(h), 0.5, "Heavy: a barricade")
