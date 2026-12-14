extends Area3D
## T-420: one of the snatching Nachtmahr's two hit areas (Body, Face), on the zombie-hitbox layer so the hitscan
## finds it; WeaponHolder.shootable_of() hands a hit to on_shot() here (a client's shot reaches the host's copy
## through the shootable path), and the snatcher takes it (Face: x face_mult).

var face: bool = false


func on_shot(weapon_id: StringName, upgraded: bool, by_player: int) -> void:
	var s: Node = get_parent()
	if s != null and s.has_method(&"shot"):
		s.call(&"shot", weapon_id, upgraded, by_player, face)
