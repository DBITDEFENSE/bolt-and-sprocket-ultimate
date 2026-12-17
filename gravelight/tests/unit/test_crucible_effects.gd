extends GutTest
## Actual hit resolution against stationary targets. The live rifle and
## allegiance AI run separately in smoke_crucible_rounds.
const R := preload("res://gravelight/weapons/crucible_effects.gd")
var _saved: Dictionary
var _gun: WeaponInstance
var _p: Player
var _flock: Flock


class Flock extends Node:
	var actors: Array[Zombie] = []
	func active_zombies() -> Array[Zombie]:
		return actors.duplicate()


class Victim extends Zombie:
	var hits: Array = []
	var stunned := 0.0
	func _ready() -> void:
		process_mode = Node.PROCESS_MODE_DISABLED
		state = State.CHASE
		hp = 1000.0
		max_hp = hp
	func take_damage(amount: float, _part: StringName, gun: StringName, pid: int, kind: StringName = &"bullet", _piercing := false) -> bool:
		hits.append([gun, pid, kind])
		hp -= amount
		return hp <= 0.0
	func stun(seconds: float) -> bool:
		stunned = seconds
		return true


class Heavy extends Foreman:
	func _ready() -> void:
		process_mode = Node.PROCESS_MODE_DISABLED
		state = State.CHASE
		hp = 100000.0
		max_hp = hp
	func take_damage(amount: float, _part: StringName, _gun: StringName, _pid: int, _kind: StringName = &"bullet", _piercing := false) -> bool:
		hp -= amount
		return hp <= 0.0


func before_each() -> void:
	_saved = R.cfg().duplicate(true)
	_gun = WeaponInstance.create(&"mp40_up")
	_p = autofree(Player.new())
	_p.player_id = 2
	_flock = Flock.new()
	add_child_autofree(_flock)


func after_each() -> void:
	R.cfg().merge(_saved, true)


func _victim(x: float) -> Victim:
	var z := Victim.new()
	_flock.add_child(z)
	z.position.x = x
	z.director = _flock
	_flock.actors.append(z)
	return z


func _force(effect: StringName) -> void:
	var c := R.cfg()
	c.wild_chance = 1.0
	for key: String in c.tiers[3].effects:
		c[key].chance = 1.0 if StringName(key) == effect else 0.0


func _hit(z: Zombie) -> StringName:
	return R.hit(_p, _gun, z, Vector3.UP, z.global_position + Vector3.UP)


func test_tier_pools_and_wild_probability() -> void:
	assert_eq(R.tier_name(0), "")
	assert_eq(R.tier_name(3), "Wild")
	assert_eq(R.roll(0, 0.0), &"")
	assert_eq(R.roll(1, 0.24), &"burn")
	assert_eq(R.roll(1, 0.25), &"")
	assert_eq(R.roll(2, 0.18), &"burn")
	assert_eq(R.roll(2, 0.26), &"shock")
	assert_eq(R.roll(2, 0.44), &"")
	var counts := {}
	for i in 10000:
		var id := R.roll(3, (float(i) + 0.5) / 10000.0)
		counts[id] = int(counts.get(id, 0)) + 1
	assert_eq(counts, {&"":4500, &"burn":1375, &"shock":990, &"freeze":1100, &"blast":1265, &"turn":770})
	assert_eq(R.roll(3, 0.01, {"burn":42}, 41), &"shock")
	assert_eq(R.roll(3, 0.01, {"burn":42}, 42), &"burn")
	assert_eq(R.roll(3, 0.55, {"burn":42}, 41), &"")


func test_cooldowns_follow_shooter_across_slots_and_allow_other_effects() -> void:
	var z := _victim(1)
	_force(&"burn")
	assert_eq(_hit(z), &"burn")
	_gun = WeaponInstance.create(&"mp40_up")
	_gun.tier = 2
	assert_eq(_hit(z), &"")
	var second: Player = autofree(Player.new())
	second.player_id = 3
	assert_eq(R.hit(second, _gun, z, Vector3.UP, Vector3.RIGHT), &"burn")
	_force(&"shock")
	assert_eq(_hit(z), &"shock")
	assert_eq(_hit(z), &"")
	R.clear(_p)
	assert_eq(_hit(z), &"shock")


func test_contact_later_in_burn_still_spreads_but_does_not_recurse() -> void:
	_force(&"burn")
	var z := _victim(0)
	var friend := _victim(0.7)
	friend._turned = true
	var later := _victim(4)
	var far := _victim(2)
	assert_eq(_hit(z), &"burn")
	assert_true(z.is_burning())
	assert_false(later.is_burning())
	later.position.x = 1
	var timer := z.get_node("CrucibleStatus")
	timer._physics_process(0.51)
	assert_true(later.is_burning())
	assert_false(friend.is_burning())
	var spread := later.get_node("CrucibleStatus")
	for i in 6:
		spread._physics_process(0.51)
	assert_false(later.is_burning())
	assert_eq(later.hits.size(), 6)
	assert_eq(later.hits[0], [&"mp40_up", 2, &"fire"])
	assert_false(far.is_burning())
	assert_true(friend.hits.is_empty())


func test_shock_chains_from_lethal_hit_once_per_target() -> void:
	_force(&"shock")
	_gun.tier = 2
	var first := _victim(0)
	first.hp = 0
	first.state = Zombie.State.DEAD
	_victim(8)
	_victim(2)
	_victim(5)
	_victim(10)
	assert_eq(_hit(first), &"shock")
	assert_true(first.hits.is_empty())
	for i in [1, 2, 3]:
		var z := _flock.actors[i] as Victim
		assert_eq(z.hits.size(), 1)
		assert_gt(z.stunned, 0.0)
	assert_true((_flock.actors[4] as Victim).hits.is_empty())


func test_shatter_and_burn_cannot_follow_a_reused_body() -> void:
	_gun.tier = 3
	var z := _victim(1)
	_force(&"freeze")
	assert_eq(_hit(z), &"freeze")
	assert_lt(z.frost_speed_mult(), 1.0)
	var status := z.get_node("CrucibleStatus")
	status._physics_process(0.5)
	assert_true(z.hits.is_empty())
	status._physics_process(1.1)
	assert_eq(z.hits, [[&"mp40_up", 2, &"shatter"]])
	R.clear(_p)
	assert_eq(_hit(z), &"freeze")
	_force(&"burn")
	assert_eq(_hit(z), &"burn")
	z._life += 1
	z.crucible_burn = false
	status._physics_process(2.0)
	assert_eq(z.hits.size(), 1)
	assert_false(status.is_physics_processing())


func test_blast_respects_range_allies_and_boss_resistance() -> void:
	_force(&"blast")
	_gun.tier = 3
	var z := _victim(0)
	var friend := _victim(1)
	friend._turned = true
	var remote := _victim(8)
	var boss := Heavy.new()
	_flock.add_child(boss)
	boss.position.x = 2.0
	_flock.actors.append(boss)
	assert_eq(_hit(z), &"blast")
	assert_eq(z.hits, [[&"mp40_up", 2, &"explosive"]])
	assert_true(friend.hits.is_empty())
	assert_true(remote.hits.is_empty())
	assert_almost_eq(boss.max_hp - boss.hp, 73.5, 0.001)
	_force(&"turn")
	assert_eq(_hit(boss), &"")
	assert_false(boss.is_turned())
