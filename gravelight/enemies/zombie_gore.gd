class_name ZombieGore
extends RefCounted
## Dismemberment (ZOMBIE_ANIM_SPEC §5, T-041): forearms, upper arms, lower legs, the head and the jaw come off.
## A severed chain collapses on the skinned body (its bones scale to zero), a stump cap mesh sits on the joint, and
## the chain's geometry flies off as a physics prop with a short lifetime (anim.json gore.piece_seconds, at most
## gore.max_pieces live). The Gore setting (GLSettings "gore": off / low / full) gates it: Off keeps every limb on
## and no blood; Low severs without the spray.

static var _pieces: Array[RigidBody3D] = []
static var _surface: PhysicsMaterial
const MASS: Dictionary = {"Head": 3.0, "Jaw": 0.22, "UpperArm": 1.5, "LowerArm": 1.2, "UpperLeg": 4.0, "LowerLeg": 2.5}
const STUMP_FLIP: PackedStringArray = ["Head", "Jaw"]
## Stump cap size per severed bone (T-091): the cap mesh is sized for a 6 cm limb; the modelled bodies' joints
## differ (a thigh at the hip is ~9 cm, a jaw ~3 cm). Scaled further by the body's build width.
const STUMP_SCALE: Dictionary = {"LeftUpperArm": 1.05, "RightUpperArm": 1.05, "LeftLowerArm": 0.85, "RightLowerArm": 0.85,
	"LeftUpperLeg": 1.55, "RightUpperLeg": 1.55, "LeftLowerLeg": 1.0, "RightLowerLeg": 1.0, "Head": 1.05, "Jaw": 0.6}


static func stump_scale(z: Zombie, bone: String) -> float:
	var builds: Dictionary = GLData.table("anim")["builds"]
	var w: float = float((builds.get(z.build_name(), {}) as Dictionary).get("w", 1.0))
	return float(STUMP_SCALE.get(bone, 1.0)) * w


static func level() -> String:
	if not Engine.is_editor_hint() and Engine.get_main_loop() != null and (Engine.get_main_loop() as SceneTree).root.has_node("GLSettings"):
		return str(GLSettings.values.get("gore", "full"))
	return "full"


static func severs_allowed() -> bool:
	return level() != "off"


static func blood_allowed() -> bool:
	return level() == "full"


## T-407: the bullet craters (vfx.json gore.craters).
static func crater_cfg() -> Dictionary:
	return ((GLData.table("vfx") as Dictionary).get("gore", {}) as Dictionary).get("craters", {})


static func cfg() -> Dictionary:
	return GLData.table("anim")["gore"]


## Hides the chain under `bone` on the skinned body and caps the joint. Returns false when gore is off.
static func sever(z: Zombie, bone: String, impulse: Vector3, with_piece: bool = true) -> bool:
	if not severs_allowed() or not STUMP_SCALE.has(bone):
		return false
	var skel: Skeleton3D = z.skeleton()
	if skel == null or skel.find_bone(bone) < 0:
		return false
	if z.is_severed(bone):
		return false
	if with_piece:
		_throw_piece(z, bone, impulse)
	for b: String in ZombieRig.chain_of(bone):
		var bi: int = skel.find_bone(b)
		if bi >= 0:
			skel.set_bone_pose_scale(bi, Vector3.ONE * 0.001)
	z.mark_severed(bone)
	_cap(z, bone)
	if blood_allowed():
		var at: Node3D = z.bone_attachment(ZombieRig.parent_of(bone))
		var p: Vector3 = at.to_global(ZombieRig.rest_offset(bone)) if at != null else z.global_position + Vector3.UP
		if with_piece:   # (a zombie that spawns legless bled out long ago)
			var burst := impulse.normalized() if impulse.length_squared() > 0.01 else Vector3.UP
			Effects.gore_burst(p, burst, true)
			# Head wounds have their own neck effect. A fresh limb wound
			# follows the cap until the short pulse expires or the body pools.
			if bone != "Head" and at != null and Effects.gore != null:
				Effects.gore.spurt(z.stump_cap(bone), true)
				Effects.gore.chunks(p, burst, 3)
	return true


static func _cap(z: Zombie, bone: String) -> void:
	var parent: String = ZombieRig.parent_of(bone)
	var at: Node3D = z.bone_attachment(parent)
	if at == null:
		return
	var cap: MeshInstance3D = z.stump_cap(bone)
	if cap.get_parent() != at:
		if cap.get_parent() != null:
			cap.get_parent().remove_child(cap)
		at.add_child(cap)
	cap.position = ZombieRig.rest_offset(bone)
	cap.rotation = Vector3(PI, 0, 0) if STUMP_FLIP.has(bone) else Vector3.ZERO
	cap.scale = Vector3.ONE * stump_scale(z, bone)
	cap.show()


static func _throw_piece(z: Zombie, bone: String, impulse: Vector3) -> void:
	var host: Node = z.get_parent()
	var skel: Skeleton3D = z.skeleton()
	if host == null or skel == null:
		return
	var c: Dictionary = cfg()
	if int(c.get("max_pieces", 12)) <= 0:
		return
	_pieces.assign(_pieces.filter(func(p: Variant) -> bool: return is_instance_valid(p)))
	while _pieces.size() >= int(c.get("max_pieces", 12)):
		var old: RigidBody3D = _pieces.pop_front()
		if is_instance_valid(old):
			old.queue_free()
	var body: RigidBody3D = RigidBody3D.new()
	body.collision_layer = 0
	body.collision_mask = 1
	body.continuous_cd = true
	body.angular_damp = 1.35
	body.linear_damp = 0.12
	if _surface == null:
		_surface = PhysicsMaterial.new()
		_surface.friction = 0.83
		_surface.bounce = 0.12
	body.physics_material_override = _surface
	var omitted: PackedStringArray = []
	var mass: float = 0.0
	for child: String in ZombieRig.chain_of(bone):
		if z.is_severed(child):
			omitted.append(child)
		else:
			mass += float(MASS.get(child.trim_prefix("Left").trim_prefix("Right"), 0.0))
	body.mass = maxf(mass, 0.1)
	var mi: MeshInstance3D = MeshInstance3D.new()
	var who: String = str(z.get_meta("person", ""))   # T-099: a risen patron / survivor loses their own limb
	var own: ArrayMesh = PeopleBodies.piece_mesh(who, bone) if who != "" else null
	if own == null and z._body.mesh is ArrayMesh and z._body.mesh.has_meta("cast_id"):
		var src := z._body.mesh as ArrayMesh
		var key := "cast/%s/%s" % [src.get_meta("cast_id"), src.get_meta("cast_head", "self")]
		var slot := "cut_" + bone
		if not src.has_meta(slot):
			own = ZombieBody.take_mesh_piece(key, bone, src)
			if own == null:
				own = ZombieBody._cut_piece(src, bone)
			if own != null:
				src.set_meta(slot, own)
		else:
			own = src.get_meta(slot)
	mi.mesh = own if own != null else ZombieBody.piece_mesh(z.kit_name(), z.build_name(), z.is_female(), bone)
	# A second cut (e.g. head after jaw) must not duplicate the lost part.
	if not omitted.is_empty() and z._body.mesh is ArrayMesh:
		mi.mesh = ZombieBody._cut_piece(z._body.mesh as ArrayMesh, bone, omitted)
	var joint: Transform3D = skel.global_transform * skel.get_bone_global_pose(skel.find_bone(bone))
	mi.scale = joint.basis.get_scale()
	var bounds: AABB = mi.mesh.get_aabb()
	var center: Vector3 = bounds.get_center() * mi.scale
	mi.position = -center
	var size: Vector3 = bounds.size * mi.scale
	var cs: CollisionShape3D = CollisionShape3D.new()
	if bone == "Jaw":
		var box: BoxShape3D = BoxShape3D.new()
		box.size = size.max(Vector3.ONE * 0.025)
		cs.shape = box
	else:
		var capsule: CapsuleShape3D = CapsuleShape3D.new()
		capsule.radius = maxf(0.03, minf(size.x, size.z) * 0.46)
		capsule.height = maxf(size.y, capsule.radius * 2.0)
		cs.shape = capsule
	body.add_child(cs)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# T-269: the piece shares the body's two materials: it carries the body's instance parameters, so the sleeve
	# that comes off is the colour of the jacket it came off (and as dirty, as bloody, as burnt)
	var look: Dictionary = z.instance_look()
	for key: String in look.keys():
		if key != "inst_dissolve":
			mi.set_instance_shader_parameter(key, look[key])
	body.add_child(mi)
	var stump: MeshInstance3D = MeshInstance3D.new()
	stump.mesh = ZombieBody.stump_mesh()
	stump.rotation = Vector3.ZERO if STUMP_FLIP.has(bone) else Vector3(PI, 0, 0)
	stump.scale = mi.scale * stump_scale(z, bone)
	# The dominant-weight cut can stop short of the pivot by a few cm.
	var edge_y: float = bounds.position.y if STUMP_FLIP.has(bone) else bounds.end.y
	stump.position = Vector3(0, edge_y * mi.scale.y, 0) - center
	body.add_child(stump)
	host.add_child(body)
	var orientation: Basis = joint.basis.orthonormalized()
	var lever: Vector3 = orientation * center
	body.global_transform = Transform3D(orientation, joint.origin + lever)
	body.reset_physics_interpolation()
	body.linear_velocity = (z.velocity.limit_length(7.0) + impulse).limit_length(14.0)
	# Angular velocity from the off-centre impulse about the piece's centre.
	body.angular_velocity = (-lever.cross(impulse) * 1.6 / maxf(0.025, lever.length_squared())).limit_length(13.0)
	_pieces.append(body)
	var ref: WeakRef = weakref(body)   # the piece cap may free it first (a freed lambda capture logs an error)
	host.get_tree().create_timer(float(c.get("piece_seconds", 4.0))).timeout.connect(func() -> void:
		var b: RigidBody3D = ref.get_ref() as RigidBody3D
		if b != null:
			b.queue_free())


static func live_pieces() -> int:
	_pieces.assign(_pieces.filter(func(p: Variant) -> bool: return is_instance_valid(p)))
	return _pieces.size()


## Restores every bone's scale and hides the caps (pool reuse).
static func restore(z: Zombie) -> void:
	var skel: Skeleton3D = z.skeleton()
	if skel == null:
		return
	for i: int in skel.get_bone_count():
		skel.set_bone_pose_scale(i, Vector3.ONE)
	z.clear_severed()
