extends "res://gravelight/world/requiem_ending.gd"
## Only the joined map uses this runner. Host and clients both attach it to
## the match root. The classic runner still owns all beats, rewards and skip.

var _yard := false


func _heart() -> Node3D:
	return get_parent().get_node("Kaltenbrunn/Geometry/Heart") as Node3D


## The classic blackout enumerates OmniLight3D lamps in power_lights. The
## Inn shares that circuit but also has a SpotLight3D. Limit only these
## synchronous beats to the original district, never the entire movie.
func _isolate_grid() -> Array[Node]:
	var other: Array[Node] = []
	var valley := get_parent().get_node("Kaltenbrunn")
	for lamp: Node in get_tree().get_nodes_in_group(&"power_lights"):
		if not valley.is_ancestor_of(lamp) or not lamp is OmniLight3D:
			other.append(lamp)
			lamp.remove_from_group(&"power_lights")
	return other


func _restore_grid(other: Array[Node]) -> void:
	for lamp: Node in other:
		lamp.add_to_group(&"power_lights", true)


func _shot_collapse() -> void:
	var other := _isolate_grid()
	super._shot_collapse()
	_restore_grid(other)


func _shot_ledger() -> void:
	var other := _isolate_grid()
	super._shot_ledger()
	_restore_grid(other)


func _skip() -> void:
	var other := _isolate_grid()
	super._skip()
	_restore_grid(other)


func _shot_train() -> void:
	_yard = true
	super._shot_train()
	_yard = false


func _shot(d: Dictionary, secs: float) -> void:
	# The other six camera setups already follow the Heart in world space.
	if _yard:
		d = d.duplicate(true)
		var valley := get_parent().get_node("Kaltenbrunn") as Node3D
		for key: String in ["from", "to", "look", "look_to"]:
			var world := valley.to_global(ClimbLink._v3(d[key]))
			d[key] = [world.x, world.y, world.z]
	super._shot(d, secs)
