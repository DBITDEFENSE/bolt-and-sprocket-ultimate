extends Interactable
var key: String
var title: String
var deep: Node

func _ready() -> void:
	interact_offset = Vector3(0,0.96,0)
	if key == "deep_light":
		interact_offset = Vector3(0,1.32,0)
		interact_size = Vector3(1,1.34,1.1)
	super._ready()

func get_prompt(_p: Player) -> String:
	if GameState.has_flag(StringName(key)):
		return "Pump online · Mine lighting restored" if key=="deep_light" else title
	return "Hold [%s] · %s" % [prompt_key(&"interact"),title]

func can_interact(p: Player) -> bool:
	return p.is_alive() and not p.downed and not GameState.has_flag(StringName(key))

func interact(p: Player) -> void:
	if can_interact(p) and Net.is_authority() and p.global_position.distance_to(global_position)<3.5:
		if has_meta(&"wall"):
			get_meta(&"wall").buy(p)
			return
		GameState.set_flag(StringName(key))
		AudioDirector.play_3d("door_creak",global_position)
		if key=="deep_light":
			GameState.set_flag(&"deep_lit_once")
