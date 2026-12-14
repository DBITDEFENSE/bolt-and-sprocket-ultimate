extends Node3D
## Standalone preview actor. Supply a human motion bank before entering
## the tree to use the same rest skeleton for living characters.

var motion: AnimationLibrary

@onready var skeleton: Skeleton3D = find_children("*", "Skeleton3D", true, false)[0]
@onready var player: AnimationPlayer = $AnimationPlayer


func _ready() -> void:
	skeleton.name = "Skel"
	skeleton.set_meta("bone_map", ZombieRig.bone_map())
	player.root_node = player.get_path_to(skeleton.get_parent())
	player.root_motion_track = ^"Skel:Root"
	if motion:
		player.add_animation_library(&"", motion)
		player.play(&"stand")
	else:
		player.add_animation_library(&"", ZombieClips.library())
		player.play(&"mco_idle" if player.has_animation(&"mco_idle") else &"idle")
