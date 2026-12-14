extends ZombieBodyModifier
## Living characters use the same analytic foot and toe solver as the horde.
## A pose update schedules one physics sample. Park when the actor is hidden,
## off the ground, or not being posed. Static feet reuse the previous contacts.

var _grounded: bool = false
var _range: float = 15.0
var _feet: PackedInt32Array = []
var _sample_pos: Array[Vector3] = [Vector3.INF, Vector3.INF, Vector3.INF, Vector3.INF]
var _sample_y: PackedFloat32Array = [NAN, NAN, NAN, NAN]
var _query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.new()
var _refresh: int = 0


func _ready() -> void:
	var cfg: Dictionary = ZombieClips.cfg()["foot_ik"]
	setup(cfg, {})
	_range = float(cfg["range_m"])
	# The equipment follows the procedural grip targets outside the skeleton.
	# Limit hip travel so it stays inside the player's grasp on a stair edge.
	max_hip_drop = minf(max_hip_drop, 0.06)
	_query.collision_mask = Zombie.LAYER_WORLD
	_feet = [get_skeleton().find_bone("LeftFoot"), get_skeleton().find_bone("RightFoot")]
	active = false
	springs_on = false
	set_physics_process(false)


func request(on_ground: bool) -> void:
	_grounded = on_ground
	if on_ground or active:
		set_physics_process(true)


func _physics_process(delta: float) -> void:
	var sk: Skeleton3D = get_skeleton()
	var camera: Camera3D = get_viewport().get_camera_3d()
	var radius: float = _range * minf(Zombie.anim_lod_scale, 1.0)
	var sample: bool = _grounded and camera != null and sk.is_visible_in_tree() and camera.global_position.distance_squared_to(sk.global_position) < radius * radius
	ik_weight = move_toward(ik_weight, 1.0 if sample else 0.0, delta * 6.0)
	active = sample or ik_weight > 0.0
	set_physics_process(not sample and active)
	if not sample:
		_refresh = 0
		return
	var space: PhysicsDirectSpaceState3D = sk.get_world_3d().direct_space_state
	var inverse: Transform3D = sk.global_transform.affine_inverse()
	var near_y: float = sk.global_position.y
	for i: int in 2:
		var foot: Transform3D = sk.global_transform * sk.get_bone_global_pose(_feet[i])
		foot_ground_y[i] = _height(space, foot.origin, near_y, inverse, i * 2)
		toe_ground_y[i] = _height(space, foot * Vector3(0, -0.06, -0.15), near_y, inverse, i * 2 + 1)
	_refresh = (_refresh + 1) % 15


func _height(space: PhysicsDirectSpaceState3D, point: Vector3, floor_y: float, inverse: Transform3D, slot: int) -> float:
	point.y = floor_y
	if _refresh == 0 or point.distance_squared_to(_sample_pos[slot]) > 0.0001:
		_query.from = point + Vector3.UP * 0.36
		_query.to = point - Vector3.UP * 0.42
		var hit: Dictionary = space.intersect_ray(_query)
		_sample_pos[slot] = point
		_sample_y[slot] = (hit["position"] as Vector3).y if not hit.is_empty() else NAN
	if is_nan(_sample_y[slot]):
		return NAN
	point.y = _sample_y[slot]
	return (inverse * point).y
