extends RefCounted
## Called once per victim after pellet aggregation. Only the host knows
## whether the hit actually removed HP. Secondary damage never re-enters.
const EffectsTable := preload("res://gravelight/weapons/crucible_effects.gd")

static func confirmed(p: Player, w: WeaponInstance, z: Zombie, before: float, origin: Vector3, point: Vector3) -> StringName:
	if w == null or w.tier < 1 or not w.upgraded or not is_instance_valid(z) or z.hp >= before or before <= 0.0:
		return &""
	if not Net.is_authority() or not is_instance_valid(p) or z.puppet:
		return &""
	return EffectsTable.hit(p, w, z, origin, point)

## In-flight rounds keep the weapon id even when the owner switches slots.
static func projectile(z: Zombie, before: float, pid: int, id: StringName, origin: Vector3) -> void:
	if not Net.is_authority() or not is_instance_valid(z) or z.hp >= before or not z.is_inside_tree():
		return
	var map := z.get_tree().current_scene as MapRoot
	if map == null:
		return
	var p: Player = map.players.get(pid)
	if is_instance_valid(p) and p.weapons != null:
		confirmed(p, p.weapons.find_weapon(id), z, before, origin, z.global_position + Vector3.UP)
