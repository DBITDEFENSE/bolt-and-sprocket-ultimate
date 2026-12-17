class_name Ho229Part
extends BuildablePart
## T-295: one of the Ho 229's five parts where the squad finds it (MapAirfieldGen.PART_SPOTS): a turbojet on its
## stand, the canopy on a crate, a gear leg on a pallet. A BuildablePart of the "ho229" buildable (BuildablePart.
## BUILDABLES) with a fixed spot (no quest seeds it): live until somebody takes it, then the shared flag
## part_<id> holds it and the airframe in hangar one (Ho229Airframe) offers to fit it. Its look is the part's own
## node out of the jet's model (assets/ours/world/ho229), so what you carry is what goes on.

## What it stands on: "stand" (a steel engine stand), "crate" (a packing crate), "pallet" (a timber pallet).
@export var base: StringName = &"pallet"
## A short tag on the part (in-world clue, painted on its crate / stand).
@export var tag_text: String = ""

const SIZES: Dictionary = {&"stand": Vector3(1.2, 1.4, 4.2), &"crate": Vector3(1.6, 1.4, 2.6), &"pallet": Vector3(1.4, 1.2, 1.4)}


func _pickup_size() -> Vector3:
	# The two main wheels are exported together with their in-flight spacing.
	if part_id == &"ho_main_gear":
		return Vector3(3.85, 1.55, 1.4)
	return SIZES.get(base, Vector3(1.2, 1.2, 1.2))


func _ready() -> void:
	buildable_id = &"ho229"
	super._ready()
	add_to_group(&"ho229_parts")
	# a bigger use box than a small bench part: these are big things on stands
	var sz := _pickup_size()
	if area != null and area.get_child_count() > 0:
		var cs: CollisionShape3D = area.get_child(0) as CollisionShape3D
		(cs.shape as BoxShape3D).size = sz
		cs.position = Vector3(0, sz.y * 0.5, 0)


func build_greybox() -> void:
	var holder: Node3D = Node3D.new()
	holder.name = "PartLook"
	add_child(holder)
	var top: float = _base_look(holder)
	var inst: Node3D = WorldArt.instance("ho229", "Src")
	var node_name: String = str(Ho229Airframe.PART_NODES.get(part_id, ""))
	if inst != null and node_name != "":
		var p: Node3D = WorldArt.part(inst, node_name)
		if p != null:
			var xf: Transform3D = p.transform   # (the model's parts are flat children of its root)
			p.owner = null
			p.get_parent().remove_child(p)
			holder.add_child(p)
			p.transform = xf
		inst.free()
		if p != null:
			p.visible = true
			Ho229Model.prepare_part(p)   # T-335: a part node carries its far versions (*_LOD1 / *_LOD2)
			var box: AABB = WorldArt.local_aabb(p)
			# sit the part on its base, centred over it (its own transform kept, shifted)
			var c: Vector3 = p.transform * box.get_center()
			var bottom: float = (p.transform * box.position).y
			p.position += Vector3(-c.x, top - bottom, -c.z)
	else:
		var mi: MeshInstance3D = MeshInstance3D.new()
		var bm: BoxMesh = BoxMesh.new()
		bm.size = Vector3(0.7, 0.5, 0.7)
		mi.mesh = bm
		mi.position = Vector3(0, top + 0.25, 0)
		mi.material_override = Interactable.greybox_mat(Color(0.45, 0.48, 0.42))
		holder.add_child(mi)
	if tag_text != "":
		var l: Label3D = add_label(self, tag_text, Vector3(0, 0.35, SIZES.get(base, Vector3.ONE).z * 0.5 + 0.02), 18, Color(0.1, 0.08, 0.07))
		if l != null:
			l.rotation.y = PI
	var glow: OmniLight3D = OmniLight3D.new()
	glow.light_color = Color(0.9, 0.65, 0.35)
	glow.light_energy = 0.45
	glow.omni_range = 2.4
	glow.position = Vector3(0, top + 0.9, 0)
	add_child(glow)


## Draws what the part stands on; returns its top's height.
func _base_look(holder: Node3D) -> float:
	var sz := _pickup_size()
	match base:
		&"stand":
			for sx: float in [-0.4, 0.4]:
				for sz2: float in [-1.4, 1.4]:
					_blk(holder, Vector3(sx, 0.25, sz2), Vector3(0.08, 0.5, 0.08), Color(0.22, 0.24, 0.22))
				_blk(holder, Vector3(sx, 0.52, 0), Vector3(0.1, 0.06, 3.0), Color(0.22, 0.24, 0.22))
			for sz3: float in [-1.4, 1.4]:
				_blk(holder, Vector3(0, 0.05, sz3), Vector3(1.0, 0.08, 0.12), Color(0.22, 0.24, 0.22))
			return 0.25
		&"crate":
			_blk(holder, Vector3(0, 0.3, 0), Vector3(sz.x, 0.6, sz.z), Color(0.36, 0.28, 0.18))
			return 0.6
		_:
			_blk(holder, Vector3(0, 0.07, 0), Vector3(sz.x, 0.14, sz.z), Color(0.4, 0.31, 0.2))
			return 0.14


static func _blk(parent: Node3D, c: Vector3, s: Vector3, col: Color) -> void:
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.set_meta(&"objective_base", true)
	var bm: BoxMesh = BoxMesh.new()
	bm.size = s
	mi.mesh = bm
	mi.position = c
	mi.material_override = Interactable.greybox_mat(col)
	parent.add_child(mi)


## A fixed spot: live until the squad holds it (no quest seeds the Ho 229's parts).
func _on_quest_loaded(_qid: StringName) -> void:
	_set_live(not has_part(part_id))


func interact(player: Player) -> void:
	if not is_live():
		return
	super.interact(player)
	GameState.set_flag(&"ho229_found", parts_held(&"ho229"))


func _taken_fx(by_player: int, held: int) -> void:
	AudioDirector.play_3d("build_part", global_position, 0.0)
	if by_player == Net.local_player_id():
		GLVO.say_player("BUILD_PART", 0.6)
	var hud: Node = get_tree().get_first_node_in_group(&"hud")
	if hud != null:
		hud.call("show_banner", "Ho 229 part: %s  (%d/%d)\nFit it to the jet in hangar one" % [NAMES.get(part_id, "part"), held,
			Ho229Airframe.PARTS.size()], 3.0)
	_set_live(false)
