extends GutTest
## T-407: bullet craters. Effects keeps this frame's rounds (the hit ledger); a zombie's wound takes the rounds that
## went into it and lays a crater where each went in (a heavy round also one where it came out). Gore on Low keeps the
## old wound decal, a hit with no round (a knife) too, the craters per body are capped, and none of it changes damage.

var _gore0: String
var _host: Node3D
var _sp: ZombieSpawn


func before_each() -> void:
	_gore0 = str(GLSettings.values.get("gore", "full"))
	GLSettings.values["gore"] = "full"
	_host = Node3D.new()
	add_child_autofree(_host)
	_sp = ZombieSpawn.new()
	_host.add_child(_sp)
	Effects.gore._rng.seed = 407


func after_each() -> void:
	GLSettings.values["gore"] = _gore0


func _zombie() -> Zombie:
	var z: Zombie = Zombie.new()
	_host.add_child(z)
	z.activate({"enemy_id": "ganger", "tier": "walk", "health": 5000, "variant": "soldier"}, _sp, null)
	z.state = Zombie.State.CHASE
	return z


static func _shown(list: Array[MeshInstance3D]) -> Array[MeshInstance3D]:
	var out: Array[MeshInstance3D] = []
	for d: MeshInstance3D in list:
		if is_instance_valid(d) and d.visible and d.is_inside_tree():
			out.append(d)
	return out


func test_the_ledger_hands_each_round_to_one_body_once() -> void:
	Effects.note_hit(Vector3(0, 1, 0), Vector3.BACK, &"m1_garand")
	Effects.note_hit(Vector3(10, 1, 0), Vector3.BACK, &"m1_garand")
	var near: Array = Effects.take_hits_near(Vector3(0, 0.9, 0), 1.5)
	assert_eq(near.size(), 1, "only the round within reach")
	assert_eq(near[0][2], &"m1_garand")
	assert_eq(Effects.take_hits_near(Vector3(0, 0.9, 0), 1.5).size(), 0, "a round is taken once")
	assert_eq(Effects.take_hits_near(Vector3(10, 0.9, 0), 1.5).size(), 1)
	Effects.note_hit(Vector3(0, 1, 0), Vector3.BACK, &"m1_garand")
	await get_tree().physics_frame
	assert_eq(Effects.take_hits_near(Vector3(0, 0.9, 0), 1.5).size(), 0, "last frame's rounds are gone")


func test_a_round_leaves_a_crater_where_it_went_in() -> void:
	var z: Zombie = _zombie()
	var at: Vector3 = z.global_position + Vector3(0.05, 1.3, 0.18)
	Effects.zombie_hit(at, Vector3.BACK, &"m1911", false)   # a pistol: never an exit wound (exit 0.35 < exit_from)
	z.take_damage(10.0, &"torso", &"m1911", 0, &"bullet")
	var shown: Array[MeshInstance3D] = _shown(z._craters)
	assert_eq(shown.size(), 1, "one crater")
	var c: MeshInstance3D = shown[0]
	assert_almost_eq(c.global_position.distance_to(at), 0.012, 0.005, "where the round went in, sunk a little")
	assert_gt(c.global_basis.z.normalized().dot(Vector3.BACK), 0.99, "its face turned back at the shooter")
	assert_true(c.get_parent() is BoneAttachment3D, "it rides a bone")


func test_a_heavy_round_tears_out_the_far_side() -> void:
	var z: Zombie = _zombie()
	var exits: int = 0
	for i: int in 8:
		Effects.zombie_hit(z.global_position + Vector3(0, 1.2, 0.18), Vector3.BACK, &"kar98k", false)
		z.take_damage(1.0, &"torso", &"kar98k", 0, &"bullet")
		await get_tree().physics_frame
	for d: MeshInstance3D in _shown(z._craters):
		if d.global_basis.z.normalized().dot(Vector3.FORWARD) > 0.99:
			exits += 1
	assert_gt(exits, 0, "a bolt rifle's round comes out the back (exit 0.9)")


func test_shotgun_pellets_each_leave_one() -> void:
	var z: Zombie = _zombie()
	for i: int in 6:
		Effects.zombie_hit(z.global_position + Vector3(-0.15 + 0.06 * i, 1.2, 0.18), Vector3.BACK, &"trench_gun", false)
	z.take_damage(60.0, &"torso", &"trench_gun", 0, &"bullet")
	assert_eq(_shown(z._craters).size(), int(ZombieGore.crater_cfg()["per_hit"]), "per_hit craters from one blast")


func test_low_gore_and_a_knife_keep_the_old_wound() -> void:
	GLSettings.values["gore"] = "low"
	var z: Zombie = _zombie()
	Effects.zombie_hit(z.global_position + Vector3(0, 1.2, 0.18), Vector3.BACK, &"m1_garand", false)
	z.take_damage(10.0, &"torso", &"m1_garand", 0, &"bullet")
	assert_eq(_shown(z._craters).size(), 0, "Low: no crater")
	assert_gt(_shown(z._decals).size(), 0, "Low: the old wound decal")
	GLSettings.values["gore"] = "full"
	await get_tree().physics_frame
	var z2: Zombie = _zombie()
	z2.take_damage(10.0, &"torso", &"knife", 0, &"melee")
	assert_eq(_shown(z2._craters).size(), 0, "a knife leaves no bullet crater")
	assert_gt(_shown(z2._decals).size(), 0)


func test_craters_per_body_are_capped() -> void:
	var z: Zombie = _zombie()
	for i: int in 40:
		Effects.zombie_hit(z.global_position + Vector3(0, 1.2, 0.18), Vector3.BACK, &"m1911", false)
		z.take_damage(1.0, &"torso", &"m1911", 0, &"bullet")
		await get_tree().physics_frame
	assert_lte(z._craters.size(), int(ZombieGore.crater_cfg()["per_body"]))
	assert_gte(z._craters.size(), int(ZombieGore.crater_cfg()["min_per_body"]))


func test_the_crater_meshes_are_shared_and_built() -> void:
	var a: ArrayMesh = ZombieBody.crater_mesh(false, 0)
	assert_eq(a, ZombieBody.crater_mesh(false, ZombieBody.CRATER_VARIANTS), "shared, wrapped by variant")
	assert_ne(a, ZombieBody.crater_mesh(true, 0), "an exit wound is its own mesh")
	assert_gt(a.surface_get_array_len(0), 100)
	assert_false(ZombieBody.crater_material().emission_enabled, "never emissive")


func test_full_horde_reuses_only_the_current_wound_budget() -> void:
	var prev := RoundManager.alive
	var z := _zombie()
	var c := ZombieGore.crater_cfg()
	RoundManager.alive = 1
	for i in int(c.per_body):
		z._gore_crater(z, Vector3.UP, Vector3.BACK, 0.04, false)
	assert_eq(_shown(z._craters).size(), int(c.per_body))
	RoundManager.alive = 24
	for i in 32:
		z._gore_crater(z, Vector3.UP, Vector3.BACK, 0.04, false)
	assert_eq(_shown(z._craters).size(), int(c.min_per_body))
	assert_eq(z._craters.size(), int(c.per_body), "reuse the hidden slots later")
	RoundManager.alive = prev
