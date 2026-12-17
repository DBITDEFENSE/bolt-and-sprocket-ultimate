extends Node3D
## The generator at the far side of the forge. The furnace already has its
## own electrical hum. This is its lower mechanical bed and contact arcing.

var loop: AudioStreamPlayer3D
var interval := 3.0
var check_in := 0.0
var rng := RandomNumberGenerator.new()


func _ready() -> void:
	GLBus.power_activated.connect(_start)
	set_process(false)
	if GameState.power_on:
		_start()


func _start() -> void:
	if loop == null:
		loop = AudioDirector.make_loop_3d("ambient_map01_generator", self, -14.0)
		if loop != null:
			loop.unit_size = 2.4
			loop.max_distance = 12.0
	set_process(true)


func _process(delta: float) -> void:
	interval -= delta
	check_in -= delta
	if check_in > 0.0:
		return
	check_in = 0.35
	var cam := get_viewport().get_camera_3d()
	var nearby := cam != null and cam.global_position.y < -0.55 and cam.global_position.distance_squared_to(global_position) < 169.0
	if loop != null and loop.playing != nearby:
		loop.playing = nearby
	if nearby and interval <= 0.0:
		interval = rng.randf_range(3.5, 8.5)
		if cam.is_position_in_frustum(global_position):
			Effects.nachtglas_spark(global_position, Vector3.UP)
