extends Node3D
## End-of-round transport. The controller owns time and decisions. Every
## pose comes from the replicated stage progress, including mid-stage joins.
const SETTINGS := "res://data/gravelight/army_transport.json"
const Lorry := preload("res://gravelight/world/extraction/army_lorry.gd")
const CREW := {
	"base": "soldier", "headgear": "helmet", "headgear_color": [0.23, 0.25, 0.18],
	"palette": {"cloth": [0.36, 0.37, 0.24], "cloth2": [0.27, 0.28, 0.19]}
}
var truck := Node3D.new()
var _cfg: Dictionary
var _stage := &""
var _wheels: Array[MeshInstance3D] = []
var _gate: MeshInstance3D
var _motor: AudioStreamPlayer3D
var _base_db := 0.0
var _camera: Camera3D
var _previous: Camera3D
var _boarding: CinemaPerson
var _fade: ColorRect


func _ready() -> void:
	_cfg = GLData.load_json(SETTINGS)
	truck.name = "ArmyLorry"
	truck.rotation.y = PI * 0.5
	truck.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(truck)
	_model()
	_motor = AudioDirector.make_loop_3d("sherman_engine", truck, float(_cfg.engine_db))
	if _motor != null:
		_motor.position = Vector3(0, 1.3, 2.3)
		_base_db = _motor.volume_db
		_motor.play()
	present(&"arriving", 0.0)


func present(stage: StringName, progress: float) -> void:
	var t := clampf(progress, 0.0, 1.0)
	var x := float(_cfg.stop_x)
	var opening := 1.0
	var throttle := 0.0
	if stage == &"arriving":
		x = lerpf(float(_cfg.start_x), x, t * (2.0 - t))
		throttle = 1.0 - t
		opening = smoothstep(0.82, 1.0, t)
	elif stage == &"leaving" or stage == &"evacuating":
		var launch := 0.43 if stage == &"evacuating" else 0.16
		opening = 1.0 - smoothstep(launch - 0.12, launch, t)
		throttle = smoothstep(launch - 0.06, launch + 0.17, t)
		var u := maxf(0.0, (t - launch) / (1.0 - launch))
		# Ease out of the stop, then continue east at cruising speed.
		x = lerpf(x, float(_cfg.end_x), u * u * (2.0 - u))
	truck.position = Vector3(x, 0.0, float(_cfg.road_z))
	for wheel in _wheels:
		wheel.rotation.x = (x - float(_cfg.start_x)) / 0.52
	_gate.rotation.x = -2.39 * opening
	if _motor != null:
		_motor.pitch_scale = 0.91 + 0.31 * throttle
		_motor.volume_db = _base_db - 4.0 + 7.0 * throttle
	if stage == &"evacuating":
		if _stage != stage:
			_begin_shot()
		_departure(t)
	_stage = stage


func _mesh(label: String, mesh: Mesh, at: Vector3) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.name = label
	part.mesh = mesh
	part.position = at
	truck.add_child(part)
	return part


func _model() -> void:
	_mesh("Body", Lorry.body(), Vector3.ZERO)
	_gate = _mesh("Tailboard", Lorry.tailboard(), Vector3(0, 1.12, -3.42))
	var tyre := Lorry.wheel()
	for side: float in [-1.0, 1.0]:
		for axle: float in [2.3, -1.27, -2.55]:
			var wheel := _mesh("Wheel", tyre, Vector3(side * 0.965, 0.52, axle))
			if axle < 0.0:
				wheel.scale.x = 1.33
			_wheels.append(wheel)
		Props.stencil(truck, Vector3(side * 0.669, 1.45, 2.85), -side * 90.0, "U.S.A.\n43812", 32, Color(0.92, 0.9, 0.8), 0.0023)
		var lamp := SpotLight3D.new()
		lamp.position = Vector3(side * 0.906, 1.37, 3.16)
		lamp.rotation = Vector3(-0.16, PI, 0)
		lamp.light_color = Color(1.0, 0.8, 0.52)
		lamp.light_energy = 2.8
		lamp.spot_range = 14.0
		lamp.spot_angle = 23.0
		truck.add_child(lamp)
	var cargo := OmniLight3D.new()
	cargo.position = Vector3(0, 2.52, -2.42)
	cargo.light_color = Color(1.0, 0.72, 0.41)
	cargo.light_energy = 1.65
	cargo.omni_range = 3.7
	truck.add_child(cargo)
	var exhaust := Props.smoke(truck, Vector3(0.58, 0.52, -3.52), 0.025, 0.53, 12)
	exhaust.lifetime = 1.35
	var particles := exhaust.process_material as ParticleProcessMaterial
	particles.scale_min = 0.17
	particles.scale_max = 0.38
	_actor("Driver", CREW, Vector3(-0.47, 0.98, 0.83), PI, "sit")
	_actor("Escort", CREW, Vector3(0.78, 1.12, -1.06), PI * 0.5, "sit")


func _actor(id: String, look: Dictionary, at: Vector3, yaw: float, pose: String) -> CinemaPerson:
	var actor := CinemaPerson.new()
	actor.position = at
	actor.rotation.y = yaw
	truck.add_child(actor)
	actor.setup_look(id, look, pose)
	if actor.person == null:
		actor.hide()
		actor.queue_free()
		return null
	actor.reset_motion()
	return actor


func _begin_shot() -> void:
	# The shot uses the survivor's costume without changing the real player's
	# transform, vehicle state or collisions. Declining never changes cameras.
	var id := String(GameState.character_of(Net.local_player_id()))
	_boarding = _actor("Boarding", {"person": id}, Vector3(0, 0, -5.63), PI, "stand")
	_previous = get_viewport().get_camera_3d()
	_camera = Camera3D.new()
	_camera.cull_mask &= ~WeaponHolder.VM_LAYER
	_camera.fov = float(_cfg.departure_fov)
	_camera.near = 0.075
	_camera.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(_camera)
	var layer := CanvasLayer.new()
	add_child(layer)
	_fade = ColorRect.new()
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(_fade)
	_fade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func _departure(t: float) -> void:
	if _boarding != null:
		var seated := smoothstep(0.248, 0.325, t)
		var floor_y := 0.63 * smoothstep(0.104, 0.162, t) + 0.49 * smoothstep(0.162, 0.219, t)
		_boarding.position = Vector3(-0.77 * seated, floor_y, lerpf(-5.63, -2.41, smoothstep(0.0, 0.31, t)))
		_boarding.rotation.y = PI + seated * PI * 0.5
		_boarding.set_pose(&"sit" if t >= 0.285 else &"stand")
	if not _camera.current:
		_camera.make_current()
	# Hold the lens on the open tailboard, then let the truck pull away.
	var rise := smoothstep(0.14, 0.66, t)
	var eye := Vector3(minf(truck.position.x - 6.65, float(_cfg.stop_x) + 9.0), 1.78 + rise * 1.51, truck.position.z + 3.05 + rise * 1.16)
	var aim := truck.position + Vector3(lerpf(-4.03, -1.2, rise), 1.46, 0)
	_camera.look_at_from_position(to_global(eye), to_global(aim))
	_fade.color = Color(0, 0, 0, smoothstep(0.875, 1.0, t))


func _exit_tree() -> void:
	if is_instance_valid(_camera) and _camera.current and is_instance_valid(_previous) and _previous.is_inside_tree():
		_previous.make_current()
