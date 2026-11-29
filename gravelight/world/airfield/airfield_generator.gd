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
	# a skid-mounted petrol generator: the engine block, the dynamo drum, the fuel tank, a crank, an exhaust stack
	_b(Vector3(0, 0.08, 0), Vector3(2.0, 0.16, 1.1), Color(0.25, 0.22, 0.18))
	_b(Vector3(-0.35, 0.55, 0), Vector3(0.9, 0.8, 0.8), Color(0.28, 0.33, 0.27))
	var drum: MeshInstance3D = MeshInstance3D.new()
	var cm: CylinderMesh = CylinderMesh.new()
	cm.top_radius = 0.32
	cm.bottom_radius = 0.32
	cm.height = 0.8
	drum.mesh = cm
	drum.rotation_degrees = Vector3(0, 0, 90)
	drum.position = Vector3(0.55, 0.5, 0)
	drum.material_override = Interactable.greybox_mat(Color(0.3, 0.32, 0.3))
	add_child(drum)
	_b(Vector3(-0.35, 1.08, 0), Vector3(0.7, 0.25, 0.5), Color(0.5, 0.12, 0.08))
	_b(Vector3(-0.92, 0.6, 0.0), Vector3(0.06, 0.06, 0.4), Color(0.2, 0.2, 0.2))
	_b(Vector3(-0.2, 1.25, -0.3), Vector3(0.08, 0.6, 0.08), Color(0.12, 0.1, 0.09))
	_running_vis = Node3D.new()
	add_child(_running_vis)
	var glow: OmniLight3D = OmniLight3D.new()
	glow.light_color = Color(1.0, 0.7, 0.4)
	glow.light_energy = 0.8
	glow.omni_range = 3.0
	glow.position = Vector3(0, 1.4, 0.6)
	_running_vis.add_child(glow)
	add_label(self, "FELDSTROM", Vector3(-0.35, 0.6, 0.41), 16, Color(0.9, 0.85, 0.7))


func _b(c: Vector3, s: Vector3, col: Color) -> void:
	var mi: MeshInstance3D = MeshInstance3D.new()
	var bm: BoxMesh = BoxMesh.new()
	bm.size = s
	mi.mesh = bm
	mi.position = c
	mi.material_override = Interactable.greybox_mat(col)
	add_child(mi)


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
