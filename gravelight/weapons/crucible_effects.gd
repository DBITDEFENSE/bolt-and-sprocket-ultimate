extends Node
## Only direct weapon contacts enter hit(). Secondary hits go straight to
## Zombie.take_damage, retaining the original weapon and shooter's ID.
const FX := preload("res://gravelight/weapons/crucible_fx.gd")
const CLOCK := &"crucible_cooldowns"
const SOLIDS := Zombie.LAYER_WORLD | Zombie.LAYER_DOOR | Barricade.LAYER_BARRICADE
static var _config := {}
static var _rng := RandomNumberGenerator.new()


static func cfg() -> Dictionary:
	if _config.is_empty():
		_config = GLData.load_json("res://data/gravelight/crucible_effects.json")
	return _config


static func tier_name(tier: int) -> String:
	var tiers: Array = cfg().tiers
	return str(tiers[tier].name) if tier > 0 and tier < tiers.size() else ""


## A cooled effect consumes its share of the roll at tiers one and two.
## Wild instead redistributes that share among available effects.
static func roll(tier: int, sample: float, blocked: Dictionary = {}, tick := 0) -> StringName:
	var settings := cfg()
	if tier <= 0 or tier >= settings.tiers.size():
		return &""
	var choices: Array = settings.tiers[tier].effects
	var value := clampf(sample, 0.0, 0.999999)
	if tier == 3:
		var chance := float(settings.wild_chance)
		if value >= chance:
			return &""
		var total := 0.0
		for effect: String in choices:
			if int(blocked.get(effect, 0)) <= tick:
				total += float(settings[effect].chance)
		value *= total / chance
	for effect: String in choices:
		var ready := int(blocked.get(effect, 0)) <= tick
		if tier == 3 and not ready:
			continue
		value -= float(settings[effect].chance)
		if value < 0.0:
			return StringName(effect) if ready else &""
	return &""


static func clear(p: Player) -> void:
	if p.has_meta(CLOCK):
		p.remove_meta(CLOCK)


static func hit(p: Player, w: WeaponInstance, z: Zombie, origin: Vector3, point: Vector3) -> StringName:
	if not Net.is_authority() or w == null or not w.upgraded or w.tier < 1 or not is_instance_valid(p):
		return &""
	if not is_instance_valid(z) or not z.is_inside_tree() or z.puppet or z.is_turned() or z.state == Zombie.State.INACTIVE:
		return &""
	var tick := Engine.get_physics_frames()
	var clocks: Dictionary = p.get_meta(CLOCK, {})
	var available := clocks
	if w.tier == 3 and (not _enemy(z) or CloseQuarters.is_boss(z)):
		available = clocks.duplicate()
		available["turn"] = tick + 1
		available["freeze"] = tick + 1
	var effect := roll(w.tier, _rng.randf(), available, tick)
	if effect == &"":
		return &""
	var c: Dictionary = cfg()[effect]
	var links := PackedVector3Array()
	var pid := p.player_id
	var gun := w.id
	# Reserve the effect before any damage listeners can run.
	clocks[effect] = tick + maxi(1, ceili(float(c.cooldown_s) * Engine.physics_ticks_per_second))
	p.set_meta(CLOCK, clocks)
	match effect:
		&"burn":
			var remaining := _spread(z, pid, gun, int(c.spread_limit))
			if _enemy(z):
				_status(z).ignite(pid, gun, remaining)
		&"shock":
			_shock(z, pid, gun, links)
		&"blast":
			_blast(z, pid, gun)
		&"freeze":
			var seconds := float(c.seconds)
			if not z.apply_freeze(seconds):
				clocks.erase(effect)
				return &""
			_status(z).freeze(pid, gun, seconds)
		&"turn":
			if not z.apply_turn(pid, gun, c):
				clocks.erase(effect)
				return &""
	_play(effect, origin, point, links)
	return effect


static func _play(kind: StringName, origin: Vector3, point: Vector3, links: PackedVector3Array) -> void:
	FX.play(kind, origin, point, links)
	if Net.replicating():
		Net._rpc_fx_of.rpc(&"crucible", [kind, origin, point, links])


static func _enemy(z: Zombie) -> bool:
	return ZombieDirector._living(z) and not z.puppet and not z.is_turned() and not z.is_reserved() and not z.is_dormant()


static func _harm(z: Zombie, pid: int, gun: StringName, effect: StringName, kind: StringName) -> void:
	if not _enemy(z):
		return
	var c: Dictionary = cfg()[effect]
	var amount := float(c.damage)
	if CloseQuarters.is_boss(z):
		amount *= float(cfg().boss_damage_mult)
	else:
		amount += float(c.health_fraction) * z.max_hp
	z.take_damage(amount, &"torso", gun, pid, kind)


static func _center(z: Zombie) -> Vector3:
	return z.global_position + Vector3.UP * (0.42 if z.is_crawler else 1.0)


static func _nearby(z: Zombie) -> Array[Zombie]:
	if is_instance_valid(z.director):
		return z.director.active_zombies()
	return []


## Each jump checks the previous contact, including intervening doors.
static func _reaches(start: Vector3, z: Zombie, radius: float) -> bool:
	var end := _center(z)
	if start.distance_squared_to(end) > radius * radius:
		return false
	var ray := PhysicsRayQueryParameters3D.create(start, end, SOLIDS)
	return z.get_world_3d().direct_space_state.intersect_ray(ray).is_empty()


static func _shock(z: Zombie, pid: int, gun: StringName, links: PackedVector3Array) -> void:
	var c: Dictionary = cfg().shock
	var candidates := _nearby(z)
	candidates.erase(z)
	var start := _center(z)
	for hop in int(c.links) + 1:
		if hop > 0:
			var closest: Zombie = null
			var best := float(c.radius_m)
			for other in candidates:
				if _enemy(other) and _reaches(start, other, best):
					closest = other
					best = start.distance_to(_center(other))
			if closest == null:
				break
			z = closest
			candidates.erase(z)
			start = _center(z)
			links.append(start)
		_harm(z, pid, gun, &"shock", &"shock")
		if _enemy(z):
			z.stun(float(c.seconds))


static func _blast(z: Zombie, pid: int, gun: StringName) -> void:
	var c: Dictionary = cfg().blast
	var start := _center(z)
	var left := int(c.splash_limit)
	for other in _nearby(z):
		if left <= 0:
			break
		if other != z and _enemy(other) and _reaches(start, other, float(c.radius_m)):
			_harm(other, pid, gun, &"blast", &"explosive")
			left -= 1
	_harm(z, pid, gun, &"blast", &"explosive")


## One hop, with a total contact budget shared by all ticks of the same burn.
static func _spread(z: Zombie, pid: int, gun: StringName, remaining: int) -> int:
	var start := _center(z)
	for other in _nearby(z):
		if remaining <= 0:
			break
		if other != z and _enemy(other) and not other.is_burning() and _reaches(start, other, float(cfg().burn.radius_m)):
			_status(other).ignite(pid, gun, 0)
			remaining -= 1
	return remaining


## At most one sleeper per pooled actor. No delayed callbacks or per-hit
## timers survive its lease. Burn and freeze retain independent attribution.
static func _status(z: Zombie) -> Node:
	var node := z.get_node_or_null("CrucibleStatus")
	if node == null:
		node = new()
		node.name = "CrucibleStatus"
		z.add_child(node)
	node.bind_life(z)
	return node


var _z: Zombie
var _life := -1
var _burn_ticks := 0
var _burn_left := 0.0
var _burn_pid := 0
var _burn_gun := &""
var _contacts := 0
var _ice_left := 0.0
var _ice_pid := 0
var _ice_gun := &""


func bind_life(z: Zombie) -> void:
	_z = z
	if _life != z.life_serial:
		_burn_ticks = 0
		_ice_left = 0.0
		_life = z.life_serial
	set_physics_process(true)


func ignite(pid: int, gun: StringName, contacts: int) -> void:
	_burn_pid = pid
	_burn_gun = gun
	_contacts = contacts
	if _burn_ticks <= 0:
		_burn_left = float(cfg().burn.interval_s)
	_burn_ticks = int(cfg().burn.ticks)
	_z.crucible_burn = true
	_z._tick_fire_fx()


func freeze(pid: int, gun: StringName, seconds: float) -> void:
	_ice_pid = pid
	_ice_gun = gun
	_ice_left = seconds


func _physics_process(delta: float) -> void:
	if not _enemy(_z) or _life != _z.life_serial or not Net.is_authority():
		_stop()
		return
	if _burn_ticks > 0:
		_burn_left -= delta
		if _burn_left <= 0.0:
			_burn_left += float(cfg().burn.interval_s)
			_burn_ticks -= 1
			if _contacts > 0:
				_contacts = _spread(_z, _burn_pid, _burn_gun, _contacts)
			_harm(_z, _burn_pid, _burn_gun, &"burn", &"fire")
			if _burn_ticks == 0 and _life == _z.life_serial:
				_z.crucible_burn = false
				_z._tick_fire_fx()
	if _ice_left > 0.0 and _enemy(_z) and _life == _z.life_serial:
		_ice_left -= delta
		if _ice_left <= 0.0:
			var at := _center(_z)
			_harm(_z, _ice_pid, _ice_gun, &"freeze", &"shatter")
			_play(&"freeze", at, at, PackedVector3Array())
	if _burn_ticks == 0 and _ice_left <= 0.0:
		_stop()


func _stop() -> void:
	if _burn_ticks > 0 and _life == _z.life_serial:
		_z.crucible_burn = false
		_z._tick_fire_fx()
	_burn_ticks = 0
	_ice_left = 0.0
	set_physics_process(false)
