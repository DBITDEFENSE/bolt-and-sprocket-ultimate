class_name GymResetBoard
extends Interactable
## UPDATE 25 section 8 (T-357): the Gun Feel Gym's reset board. Use it to put the five dummy zombies back at their
## marks alive and wipe the firing lane's target boards.


func _init() -> void:
	interact_size = Vector3(1.6, 1.4, 0.5)
	interact_offset = Vector3(0, 1.4, 0)


func build_greybox() -> void:
	var board: MeshInstance3D = add_box(self, Vector3(1.4, 0.9, 0.08), Vector3(0, 1.4, 0), greybox_mat(Color(0.55, 0.12, 0.1), 0.15))
	board.name = "Board"
	add_label(self, "RESET\nDUMMIES", Vector3(0, 1.4, -0.06), 40, Color(1, 1, 1, 0.95), SurfaceText.PAINT)


func get_prompt(_player: Player) -> String:
	return "Hold %s to reset the dummies" % prompt_key(&"interact")


func hold_time(_player: Player) -> float:
	return float(GymDummies.cfg().get("reset_hold_s", 0.3))


func interact(_player: Player) -> void:
	var g: GymDummies = get_tree().get_first_node_in_group(GymDummies.GROUP) as GymDummies
	if g != null:
		g.reset_all()
