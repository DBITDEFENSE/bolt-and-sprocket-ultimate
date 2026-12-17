extends Node3D
## One shared ore shuttle. The host validates a use and takes the fare once.
## Every peer runs the same rail motion. Only the rider's peer moves their body.

const STOPS := [Vector3(-65, -10, 72), Vector3(96, -10, 72)]
const DESTINATIONS := ["Airfield", "Rocket works"]
const EMPTY := -1
const DECK := 0.37

var fare: int
var ride_s: float
var cooldown_s: float
var dock := 0
var moving := false
var cooldown_left := 0.0
var car: AnimatableBody3D
var _map: MapRoot
var _elapsed := 0.0
var _passenger := EMPTY
var _rider: Player
var _rumble: AudioStreamPlayer3D
var _art := preload("res://gravelight/world/rail_cart_art.gd").new()


class Terminal extends Interactable:
	var shuttle
	var side: int

	func get_prompt(p: Player) -> String:
		return shuttle.prompt(self, p)

	func can_interact(p: Player) -> bool:
		return not shuttle.moving and shuttle.cooldown_left <= 0.0 and is_instance_valid(p) \
			and not p.is_bot and not p.downed and p.can_be_caught() \
			and p.global_position.distance_to(global_position) <= 3.25

	func interact(p: Player) -> void:
		if Net.is_authority() and can_interact(p):
			shuttle.request(self, p)


func build(deep: Node) -> void:
	set_physics_process(false)
	var cfg: Dictionary = GLData.load_json("res://data/gravelight/crossroads.json").get("rail", {})
	if not cfg.get("cart", false):
		return
	_map = deep.get("map") as MapRoot
	fare = maxi(0, int(cfg.fare))
	ride_s = maxf(0.5, float(cfg.ride_s))
	cooldown_s = maxf(0.0, float(cfg.cooldown_s))
	add_to_group(&"rail_carts")
	process_physics_priority = -1
	_build_line()
	_rumble = AudioDirector.make_loop_3d("ore_cart_rumble", car)


func _box(parent: Node3D, size: Vector3, at: Vector3) -> void:
	var collision := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	collision.shape = shape
	collision.position = at
	parent.add_child(collision)


## Span both steel heads and ease down over the ends of the sleepers.
## Keep a single hull so capsules never catch on an internal edge.
static func fit_track_bed(track: StaticBody3D, length_m: float) -> void:
	var corners := PackedVector3Array()
	for x: float in [-length_m * 0.5, length_m * 0.5]:
		for side: float in [-1.0, 1.0]:
			corners.append(Vector3(x, 0.085, side * 0.52))
			corners.append(Vector3(x, -0.01, side * 1.04))
	var bed := ConvexPolygonShape3D.new()
	bed.points = corners
	var collision := CollisionShape3D.new()
	collision.shape = bed
	track.add_child(collision)


func _build_line() -> void:
	var track := StaticBody3D.new()
	track.name = "Track"
	track.position = (STOPS[0] + STOPS[1]) * 0.5
	track.set_meta("surface", "metal")
	add_child(track)
	_art.track(track)
	fit_track_bed(track, 167.0)
	for x: float in [-83.1, 83.1]:
		_box(track, Vector3(0.6, 0.79, 1.64), Vector3(x, 0.395, 0))
	for i: int in 2:
		var terminal := Terminal.new()
		terminal.shuttle = self
		terminal.side = i
		terminal.name = "West" if i == 0 else "East"
		terminal.position = STOPS[i] + Vector3.FORWARD * 0.8
		var sign_x := -1.67 if i == 0 else 1.67
		terminal.interact_size = Vector3(3.15, 2.2, 1.4)
		terminal.interact_offset = Vector3(sign_x * 0.4, 1.1, 0)
		add_child(terminal)
		var post := StaticBody3D.new()
		post.position.x = sign_x
		terminal.add_child(post)
		_box(post, Vector3(0.34, 0.85, 0.31), Vector3(0, 0.425, 0))
		_box(post, Vector3(0.49, 0.84, 0.42), Vector3(0, 1.27, -0.04))
		_box(post, Vector3(1.12, 0.35, 0.09), Vector3(0, 1.88, 0))
		_art.station(post, i)
	_art.signals(dock, false)
	car = AnimatableBody3D.new()
	car.name = "Car"
	car.collision_mask = 0
	car.position = STOPS[0]
	add_child(car)
	_art.carriage(car)
	_box(car, Vector3(2.0, 0.29, 1.22), Vector3(0, DECK - 0.145, 0))
	for side: float in [-1.0, 1.0]:
		_box(car, Vector3(2.0, 0.68, 0.08), Vector3(0, DECK + 0.34, side * 0.61))
		_box(car, Vector3(0.08, 0.68, 1.14), Vector3(side * 0.96, DECK + 0.34, 0))
	var obstacle := NavigationObstacle3D.new()
	obstacle.radius = 1.1
	obstacle.height = 1.1
	car.add_child(obstacle)


func prompt(terminal: Terminal, p: Player) -> String:
	if moving:
		return "Ore cart en route  /  %d s" % ceili(ride_s - _elapsed)
	if cooldown_left > 0.0:
		return "Ore cart cooling down  /  %d s" % ceili(cooldown_left)
	var key := Interactable.prompt_key(&"interact")
	if terminal.side != dock:
		return "Hold [%s] to call the ore cart  /  Free" % key
	return "Hold [%s] for ore cart to %s  /  %s Scrip" % [key, DESTINATIONS[1 - dock], terminal.price_str(p, fare)]


func request(terminal: Terminal, p: Player) -> void:
	var passenger := EMPTY
	if terminal.side == dock:
		if not terminal.try_purchase(p, &"ore_shuttle", fare):
			return
		passenger = p.player_id
	_depart(dock, passenger, 0.0)
	Net.mirror(self, &"_depart", [dock, passenger, 0.0])


func resync_peer(peer: int) -> void:
	var path := String(_map.get_path_to(self))
	if moving:
		Net._rpc_world.rpc_id(peer, path, &"_depart", [dock, _passenger, _elapsed])
	else:
		Net._rpc_world.rpc_id(peer, path, &"_park", [dock, cooldown_left])


func _depart(from: int, passenger: int, elapsed: float) -> void:
	dock = from
	_passenger = passenger
	_elapsed = elapsed
	moving = true
	cooldown_left = 0.0
	car.global_position = _position()
	_art.signals(dock, true)
	_rider = _map.players.get(passenger) as Player
	if _rider != null and _rider.is_local and _rider.can_be_caught() and not _rider.downed:
		_rider.begin_carry(self)
		_rider.carry_fire = true
		_rider.global_position = _position() + Vector3.UP * DECK
		_rider.rotation.y = -PI * 0.5 if dock == 0 else PI * 0.5
		_rider.set_look_pitch(-0.08)
		_rider.reset_physics_interpolation()
	else:
		_rider = null
	if elapsed == 0.0:
		AudioDirector.play_3d("cart_bell", STOPS[dock] + Vector3.UP)
		_art.throw_lever(1 - dock if passenger == EMPTY else dock)
	if _rumble != null:
		_rumble.play()
	set_physics_process(true)


func _position() -> Vector3:
	return STOPS[dock].lerp(STOPS[1 - dock], smoothstep(0.0, ride_s, _elapsed))


func _physics_process(delta: float) -> void:
	if not moving:
		cooldown_left = maxf(0, cooldown_left - delta)
		if cooldown_left == 0.0:
			_art.signals(dock, false)
			set_physics_process(false)
		return
	_elapsed = minf(ride_s, _elapsed + delta)
	var at := _position()
	car.global_position = at
	_art.roll(at.x - STOPS[0].x)
	if is_instance_valid(_rider):
		if _rider.downed or not _rider.is_alive() or _rider.carry != self:
			_release(at)
		else:
			_rider.global_position = at + Vector3.UP * DECK
	if _elapsed >= ride_s:
		_park(1 - dock, cooldown_s if _passenger != EMPTY else 0.0)


func _park(side: int, remaining: float) -> void:
	dock = side
	car.global_position = STOPS[side]
	_art.signals(dock, remaining > 0.0)
	if moving:
		_release(STOPS[side])
		AudioDirector.play_3d("cart_bell", STOPS[side] + Vector3.UP)
		if _rumble != null:
			_rumble.stop()
	moving = false
	_passenger = EMPTY
	cooldown_left = remaining
	set_physics_process(remaining > 0.0)


func _release(at: Vector3) -> void:
	if not is_instance_valid(_rider):
		return
	if _rider.carry == self or (_rider.carry == null and _rider.downed):
		_rider.global_position = _step_off(at)
		_rider.end_carry(self)
		_rider.reset_physics_interpolation()
	_rider = null


## Try the north platform first, then the other side if an enemy blocks the exit.
## The same checks work mid-line when a rider goes down.
func _step_off(at: Vector3) -> Vector3:
	var space := get_world_3d().direct_space_state
	var query := PhysicsShapeQueryParameters3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.35
	capsule.height = 1.8
	query.shape = capsule
	query.exclude = [_rider.get_rid()]
	query.collision_mask = 1 | 2 | 4 | (1 << 8)
	for z: float in [-1.62, 1.62]:
		for x: float in [0.0, 1.1, -1.1, 2.2, -2.2]:
			var pos := at + Vector3(x, 0, z)
			var ground := space.intersect_ray(PhysicsRayQueryParameters3D.create(pos + Vector3.UP * 0.35, pos + Vector3.DOWN * 0.35, 1))
			if ground.is_empty():
				continue
			var foot: Vector3 = ground.position + Vector3.UP * 0.03
			query.transform = Transform3D(Basis(), foot + Vector3.UP * 0.9)
			if space.intersect_shape(query, 1).is_empty():
				return foot
	return at + Vector3.UP * (DECK + 0.03)
