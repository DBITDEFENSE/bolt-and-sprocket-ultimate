extends RefCounted
## Temporary host-side allegiance for one pooled body. This does not add
## a second actor or consume a spawn slot. Normal attack states, navigation,
## damage, kill accounting and snapshots still belong to the zombie.
var pid: int
var weapon: StringName
var seconds: float
var focus: Zombie
var _life: int
var _radius_sq: float
var _reach: float
var _damage: float
var _interval: float
var _scan_s: float
var _scan: float
var _allowed: Array


func _init(owner_pid: int, gun: StringName, cfg: Dictionary) -> void:
	pid = owner_pid
	weapon = gun
	seconds = float(cfg.get("seconds", 8.0))
	_radius_sq = pow(float(cfg.get("radius_m", 14.0)), 2)
	_reach = float(cfg.get("reach_m", 1.65))
	_damage = float(cfg.get("damage_mult", 0.65))
	_interval = float(cfg.get("attack_s", 1.0))
	_scan_s = maxf(0.2, float(cfg.get("retarget_s", 0.4)))
	_allowed = cfg.get("allowed_kinds", ["ganger"])


func eligible(z: Zombie) -> bool:
	return z.hp > 0.0 and not z.puppet and not z.is_turned() and not CloseQuarters.is_boss(z) \
			and z.enemy_id in _allowed and z.state in [Zombie.State.CHASE, Zombie.State.ATTACK, Zombie.State.STAGGER] \
			and not z.is_reserved() and not z.is_dormant() and z.forced_target == null and z.prey == null \
			and not z.is_queued_for_deletion() and not z.has_meta(&"hard_truth_pid")


func _clear(z: Zombie, victim: Zombie) -> bool:
	var ray := PhysicsRayQueryParameters3D.create(z.global_position + Vector3.UP,
		victim.global_position + Vector3.UP * (0.5 if victim.is_crawler else 1.0),
		Zombie.LAYER_WORLD | Zombie.LAYER_DOOR | Barricade.LAYER_BARRICADE)
	return z.get_world_3d().direct_space_state.intersect_ray(ray).is_empty()


func acquire(z: Zombie) -> bool:
	_scan = _scan_s
	var best := _radius_sq
	var chosen: Zombie
	for other: Zombie in z.director.active_zombies():
		if other == z or not eligible(other):
			continue
		var offset := other.global_position - z.global_position
		var distance := offset.length_squared()
		if absf(offset.y) < 1.25 and distance < best and _clear(z, other):
			chosen = other
			best = distance
	if chosen != focus:
		z.force_repath()
	focus = chosen
	if focus == null:
		return false
	_life = focus.life_serial
	return true


func _valid() -> bool:
	return is_instance_valid(focus) and focus.life_serial == _life and focus.is_inside_tree() and eligible(focus)


## Never switch victims mid-swing. Losing the last opponent restores normal
## chase promptly, even when all remaining enemies were turned together.
func tick(z: Zombie, dt: float) -> bool:
	seconds -= dt
	_scan -= dt
	if seconds <= 0.0 or not is_instance_valid(z.director) or z.is_crawler:
		return false
	if z.state != Zombie.State.ATTACK and _scan <= 0.0:
		return acquire(z)
	return true


func chase(z: Zombie, dt: float) -> void:
	if not _valid():
		z._halt(dt)
		return
	if z.global_position.distance_squared_to(focus.global_position) > _reach * _reach:
		z._nav_move(focus.global_position, z.speed, dt, _scan_s)
		return
	z._halt(dt)
	z._face(focus.global_position)
	if z._attack_cd <= 0.0 and _clear(z, focus):
		z._enter(Zombie.State.ATTACK)


func strike(z: Zombie, dt: float) -> void:
	z._halt(dt)
	var windup := float(z._cfg.attack_windup)
	if _valid() and not z._attack_hit_done:
		z._face(focus.global_position)
		if z._state_t >= windup:
			z._attack_hit_done = true
			var offset := focus.global_position - z.global_position
			if offset.length() <= _reach + 0.35 and absf(offset.y) < 1.25 and _clear(z, focus):
				AudioDirector.play_3d("impact_flesh", focus.global_position + Vector3.UP, 0.0)
				focus.take_damage(focus.max_hp * _damage, &"torso", weapon, pid, &"turn")
	if z.state == Zombie.State.ATTACK and z._state_t >= windup + 0.35:
		z._attack_cd = maxf(0.0, _interval - windup - 0.35)
		z._enter(Zombie.State.CHASE)
