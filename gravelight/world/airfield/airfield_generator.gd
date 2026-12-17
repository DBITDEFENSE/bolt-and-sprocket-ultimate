class_name AirfieldGenerator
extends Interactable
## T-295: the airfield's field generator by hangar two (MapAirfieldGen). Hold Use to crank it into life (a one-time
## task): the shared flag airfield_power goes up, hangar two's door (requires_flag airfield_power) can then be
## bought, the hangars' work lamps come on.
## Host / offline like any use; every peer sees the flag and the lamps.

const FLAG: StringName = &"airfield_power"
const HOLD_S: float = 4.0

## Lights that switch on with the power (node paths relative to this node, set by the generator).
@export var lamp_paths: Array[NodePath] = []

var _running_vis: Node3D


func _ready() -> void:
	interact_size = Vector3(2.2, 1.6, 1.6)
	interact_offset = Vector3(0, 0.8, 0)
	super._ready()
	add_to_group(&"airfield_generator")
	GLBus.flag_changed.connect(func(f: StringName, _v: Variant) -> void:
		if f == FLAG:
			_apply())
	_apply.call_deferred()


func build_greybox() -> void:
	_running_vis = preload("res://gravelight/world/field_props.gd").dynamo(self)


static func is_running() -> bool:
	return GameState.has_flag(FLAG)


func get_prompt(_player: Player) -> String:
	if is_running():
		return ""
	return "Hold [%s] to crank the field generator" % prompt_key(&"interact")


func can_interact(_player: Player) -> bool:
	return not is_running()


func hold_time(_player: Player) -> float:
	return HOLD_S


func interact(_player: Player) -> void:
	if is_running():
		return
	GameState.set_flag(FLAG, true)
	_started_fx()
	Net.mirror(self, &"_started_fx", [])


func _started_fx() -> void:
	AudioDirector.play_3d("ambient_map01_generator", global_position, -2.0)
	var hud: Node = get_tree().get_first_node_in_group(&"hud") if is_inside_tree() else null
	if hud != null:
		hud.call("show_banner", "The field generator is running\nHangar two's door has power", 3.0)
	_apply()


func _apply() -> void:
	var on: bool = is_running()
	if _running_vis != null:
		_running_vis.visible = on
	for p: NodePath in lamp_paths:
		var l: Node3D = get_node_or_null(p) as Node3D
		if l != null:
			l.visible = on
