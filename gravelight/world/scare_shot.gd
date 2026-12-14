extends Area3D
## T-421: the shootable face of an armed roof or wall ambush (ScareSpot builds it; on the zombie-hitbox layer only
## while the spot is armed). WeaponHolder.shootable_of() hands a hit to on_shot(); the spot springs early.


func on_shot(_weapon_id: StringName, _upgraded: bool, by_player: int) -> void:
	var s: Node = get_parent()
	if s != null and s.has_method(&"shot_early"):
		s.call(&"shot_early", by_player)
