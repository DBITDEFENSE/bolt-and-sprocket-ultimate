class_name Parachute
extends Node3D
## T-295: the pilot's way down after a bail out (or when a shot-up Ho 229 throws them): a short free fall, then a
## canopy that sinks at `sink` m/s and drifts where the move keys / stick push it; on the ground the carry ends.
## Numbers: data/gravelight/jet.json "parachute". The body is carried (Player.begin_carry), like a zip line's rider.

var player: Player = null
var cfg: Dictionary = {}
var vel: Vector3 = Vector3.ZERO
var landed: bool = false
var input_override: Variant = null      # tests / smokes: a Vector2 of steering instead of the keys
var home: Vector3 = Vector3.INF         # where to set the body down if it comes down where it may not stand
var _t: float = 0.0
var _canopy: Node3D = null


static func drop(p: Player, at: Vector3, v: Vector3) -> Parachute:
	var c: Parachute = Parachute.new()
	c.player = p
	c.cfg = (GLData.table("jet") as Dictionary).get("parachute", {})
	c.vel = v * 0.35
	var host: Node = p.get_parent() if p.get_parent() != null else p.get_tree().current_scene
	host.add_child(c)
	c.global_position = at
	p.global_position = at
	p.begin_carry(c)
	return c


## BoundsGuard's question (group play_space): a body under the canopy is coming down on purpose.
func play_space_has(p: Player) -> bool:
	return p != null and p == player and p.carry == self


func _ready() -> void:
	add_to_group(&"play_space")
	_canopy = Node3D.new()
	var m: MeshInstance3D = MeshInstance3D.new()
	var sm: SphereMesh = SphereMesh.new()
	sm.radius = 3.2
	sm.height = 3.2
	sm.is_hemisphere = true
	m.mesh = sm
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = Color(0.82, 0.8, 0.72)
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.material_override = mat
	m.scale = Vector3(1.0, 0.45, 1.0)
	_canopy.add_child(m)
	_canopy.position = Vector3(0.0, 6.0, 0.0)
	_canopy.visible = false
	add_child(_canopy)


func _physics_process(delta: float) -> void:
	step(delta)


func step(delta: float) -> void:
	if landed:
		return
	if player == null or not is_instance_valid(player) or player.carry != self:
		queue_free()
		return
	_t += delta
	var open: bool = _t >= float(cfg.get("open_s", 1.2))
	_canopy.visible = open
	var steer: Vector2 = Vector2.ZERO
	if input_override is Vector2:
		steer = input_override
	elif player.is_local and not GameState.input_blocked:
		steer = Input.get_vector(&"move_left", &"move_right", &"move_forward", &"move_back", 0.2)
	if open:
		var basis_y: Basis = Basis(Vector3.UP, player.rotation.y)
		var wish: Vector3 = basis_y * Vector3(steer.x, 0.0, steer.y) * float(cfg.get("steer", 4.0))
		vel.x = move_toward(vel.x, wish.x, 6.0 * delta)
		vel.z = move_toward(vel.z, wish.z, 6.0 * delta)
		vel.y = move_toward(vel.y, -float(cfg.get("sink", 4.5)), 20.0 * delta)
	else:
		vel.y -= 9.8 * delta
		vel.y = maxf(vel.y, -float(cfg.get("free_fall_drop", 8.0)) * 3.0)
	var from: Vector3 = global_position
	var to: Vector3 = from + vel * delta
	var q: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(from + Vector3.UP * 0.5, to + Vector3.DOWN * 0.1, 1)
	q.exclude = [player.get_rid()]
	var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(q)
	var th: float = JetHub.terrain_height(get_tree(), to.x, to.z)
	if hit.is_empty() and to.y <= th:
		hit = {"position": Vector3(to.x, th, to.z)}
	if not hit.is_empty():
		global_position = hit["position"]
		player.global_position = JetFlight.landing_spot(self, global_position, home if home.is_finite() else global_position)
		_land()
		return
	global_position = to
	player.global_position = global_position
	player.velocity = vel


func _land() -> void:
	landed = true
	if player != null and is_instance_valid(player) and player.carry == self:
		player.end_carry(self)
		player.land_dip(4.0)
	queue_free()
