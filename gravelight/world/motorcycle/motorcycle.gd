class_name Motorcycle
extends CharacterBody3D
## The Krad (T-410, the owner: "add a motor cycle to the map and game"): a dispatch rider's solo motorcycle left on
## its side stand in front of the Inn. Hold Use at it to get on (the body is carried into the saddle:
## Player.begin_carry); forward opens the throttle, back brakes and (stopped) rolls it back, left / right steer it
## (on Crossroads you can pivot at a stop, it leans into a turn and a hard turn at full speed takes some off),
## sprint is the boost; hold Use again, or jump, to get off on a free spot beside it. Much faster than the horse's
## gallop (14.5 m/s, 19 boosted, against 9.5). The rider shoots from the saddle at any speed (the horse's gallop
## rule: at speed the hands rest on the bars until the weapon is wanted, the speed opens the cone and shakes the
## view). The headlamp is lit while it is ridden (a spot light without a shadow), the engine's note follows the speed.
## In a zombie game: zombies ignore it and cannot hurt it (its body is on the map-edge layer: players and bots are
## stopped by it, zombies and shots pass); ridden at speed into one of the dead it flings it aside (damage on contact,
## more the faster, a cooldown, some of its speed lost; bosses are not shoved); running into a wall damages it
## and disables it at zero HP until repaired. A rider can be hit and is put off beside it when downed (or knocked down). It is only ridden on
## open ground in its zones, including Crossroads interiors, stairs and hoists. A move
## outside is refused. Left alone it stays where it was left; after a while with nobody near (or at once if the
## round-25 Sherman parks over it) the host puts it back on its stand.
## Co-op: one rider, the horse's model. The host decides who gets on (MotorcycleUse.interact runs there) and mirrors
## it; the rider's own machine moves it, every other peer puts it under the rider's replicated body. Bots never ride
## (may_mount), and nothing in their brains looks for it.
## Data: <map>.json "motorcycles" rows (spawn_all, called by MapRoot beside the horses) and
## data/gravelight/motorcycle.json (MotorcycleRules).

enum Mode { PARKED, MOUNTING, RIDDEN, DISMOUNTING }

const LAYER_EDGE: int = 1 << 10
const MASK: int = 1 | (1 << 1) | (1 << 5) | (1 << 8) | (1 << 10)   # world, players, barricades, doors, the map's edge

var home_pos: Vector3 = Vector3.ZERO
var home_yaw: float = 0.0
var zones: Array = []

var mode: Mode = Mode.PARKED
var rider: Player = null
var speed: float = 0.0                 # m/s along its nose (negative: rolling back)
var steer: float = 0.0                 # the bars (-1..1, right positive)
var yaw_rate: float = 0.0              # rad/s, right positive
var lean: float = 0.0                  # radians it leans into the turn (right positive)
var throttle_in: float = 0.0
var use: MotorcycleUse = null
var service_station: Interactable
var input_override: Variant = null     # smokes: Vector3(steer, throttle, boost) instead of the rider's keys
var weapon_override: Variant = null    # smokes: true / false = the rider wants the weapon now
var dismount_wanted: bool = false      # smokes: get off now
var pose_override: Variant = null      # captures: Vector2(lean rad, steer) for a still in a turn (pose())

# counters the smokes read
var rides: int = 0
var dismounts: int = 0
var refusals: int = 0
var tramples: int = 0
var crashes: int = 0
var forced_off: int = 0
var parked_back: int = 0

var _r: Dictionary = {}
var _t: float = 0.0
var _from: Vector3 = Vector3.ZERO
var _yaw0: float = 0.0
var _to: Vector3 = Vector3.ZERO
var _last_ok: Vector3 = Vector3.ZERO
var _idle: float = 0.0
var _park_t: float = 0.0
var _ram_cooldowns: Dictionary = {}
var health := 100.0
var max_health := 100.0
var _crash_cd := 0.0
var _rail: CollisionShape3D
var _hold_t: float = 0.0
var _use_released: bool = false
var _since_weapon: float = 99.0
var _hands_on: bool = false
var _prev_pos: Vector3 = Vector3.ZERO
var _prev_yaw: float = 0.0
var _puppet_yaw: float = 0.0
const Routes := preload("res://gravelight/world/ride_routes.gd")
var crossroads_routes := false
var routes: Routes
var _has_zones: bool = false
var _demo_after: Variant = null
var _shake_t: float = 0.0
var _spray_t: float = 0.0
var _lean_vis: float = 0.0
var _stand_k: float = 1.0              # 1 = the side stand down, 0 = up
var _spin_f: float = 0.0
var _spin_r: float = 0.0

# the picture
var fittings := preload("res://gravelight/world/motorcycle/krad_fittings.gd").new()
var vis: Node3D = null                 # leans; placed between physics steps
var steer_node: Node3D = null          # the front, turning about the steering axis
var front_mesh: MeshInstance3D = null
var front_wheel: MeshInstance3D = null
var rear_wheel: MeshInstance3D = null
var stand_node: Node3D = null
var headlight: SpotLight3D = null
var _engine: AudioStreamPlayer3D = null
var _lamp_surface: int = -1


func _init() -> void:
	collision_layer = LAYER_EDGE
	collision_mask = MASK
	floor_max_angle = deg_to_rad(40.0)
	floor_snap_length = 0.35
	safe_margin = 0.02


func _ready() -> void:
	_r = _blk("ride")
	max_health = float(_blk("crash")["health"])
	health = max_health
	add_to_group(&"motorcycles")
	var bd: Dictionary = _blk("body")
	var sz: Array = bd.get("size", [0.7, 1.05, 2.15])
	var cs: CollisionShape3D = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()
	box.size = Vector3(float(sz[0]), float(sz[1]), float(sz[2]))
	cs.shape = box
	cs.position = Vector3(0, box.size.y * 0.5, -0.03)
	if crossroads_routes:
		# A rounded contact patch can turn and roll over the break in a stair ramp.
		var tire := CapsuleShape3D.new()
		tire.radius = float(sz[0]) * 0.5
		tire.height = float(sz[1])
		cs.shape = tire
		cs.position.z = 0.0
		# Keep the central tire for slopes. This high, narrow hull covers both
		# ends while leaving the lower edge free to follow walkable ramps.
		_rail = CollisionShape3D.new()
		var rail_shape := CapsuleShape3D.new()
		rail_shape.radius = 0.18
		rail_shape.height = 2.20
		_rail.shape = rail_shape
		_rail.rotation.x = PI * 0.5
		_rail.position.y = 0.96
		add_child(_rail)
	add_child(cs)
	_build_picture()
	use = MotorcycleUse.new()
	use.name = "Use"
	use.bike = self
	var us: Array = bd.get("use_size", [1.6, 1.8, 2.6])
	use.interact_size = Vector3(float(us[0]), float(us[1]), float(us[2]))
	use.interact_offset = Vector3(0, float(us[1]) * 0.5, 0.0)
	add_child(use)
	_last_ok = global_position
	_prev_pos = global_position
	_prev_yaw = rotation.y
	_puppet_yaw = rotation.y
	_lean_vis = _stand_lean()
	if crossroads_routes:
		routes = Routes.new()
		routes.name = "Routes"
		add_child(routes)
	_has_zones = get_tree().get_first_node_in_group(&"zone_volumes") != null
	_engine = AudioDirector.make_loop_3d(str(_blk("sounds").get("engine", "")), self, float(_blk("sounds").get("volume_db", -3.0)))
	if _engine != null:
		_engine.position = Vector3(0, 0.45, 0.0)
	_place_picture(1.0)


func fit_upgrades(levels: Dictionary) -> void:
	fittings.fit(levels,vis,steer_node,front_wheel,rear_wheel)
	_r = MotorcycleRules.tuned_ride(levels)
	var previous := max_health
	max_health = float(_blk("crash").health) + int(levels.get("armor", 0)) * float(_blk("garage").armor.hp)
	# Armor adds usable capacity. It cannot secretly repair a disabled bike.
	if health > 0.0:
		health = clampf(health + max_health - previous, 0.0, max_health)


func _blk(key: String) -> Dictionary:
	return MotorcycleRules.block(key)


func _build_picture() -> void:
	vis = Node3D.new()
	vis.name = "Visual"
	add_child(vis)
	vis.add_child(MotorcycleMesh.instance("body"))
	var sf: Transform3D = MotorcycleMesh.steer_frame()
	steer_node = Node3D.new()
	steer_node.name = "Steer"
	steer_node.transform = sf
	vis.add_child(steer_node)
	front_mesh = MotorcycleMesh.instance("front")
	front_mesh.transform = sf.affine_inverse()
	steer_node.add_child(front_mesh)
	var ks: Array = MotorcycleMesh.part("front")[1]
	_lamp_surface = ks.find("lamp")
	var fm: Node3D = Node3D.new()
	fm.name = "FrontAxle"
	fm.transform = sf.affine_inverse() * Transform3D(Basis.IDENTITY, MotorcycleMesh.FRONT_AXLE)
	steer_node.add_child(fm)
	front_wheel = MotorcycleMesh.instance("wheel")
	front_wheel.name = "FrontWheel"
	fm.add_child(front_wheel)
	rear_wheel = MotorcycleMesh.instance("wheel")
	rear_wheel.name = "RearWheel"
	var rm: Node3D = Node3D.new()
	rm.name = "RearAxle"
	rm.position = MotorcycleMesh.REAR_AXLE
	rm.rotation.y = PI   # (the brake drum on the left of the front wheel, on the right of the back one, by the shaft)
	vis.add_child(rm)
	rm.add_child(rear_wheel)
	stand_node = Node3D.new()
	stand_node.name = "Stand"
	stand_node.position = MotorcycleMesh.STAND_PIVOT
	stand_node.add_child(MotorcycleMesh.instance("stand"))
	vis.add_child(stand_node)
	var lc: Dictionary = _blk("light")
	headlight = SpotLight3D.new()
	headlight.name = "Headlamp"
	headlight.transform = sf.affine_inverse() * Transform3D(Basis(Vector3.RIGHT, deg_to_rad(-6.0)), MotorcycleMesh.LAMP_LENS + Vector3(0, 0, -0.03))
	headlight.spot_range = float(lc.get("range", 22.0))
	headlight.spot_angle = float(lc.get("angle_deg", 30.0))
	headlight.spot_attenuation = 1.0
	headlight.light_energy = float(lc.get("energy", 2.4))
	headlight.light_color = Color(1.0, 0.9, 0.72)
	headlight.shadow_enabled = false   # (the owner's frame time is shadow-bound: this lamp casts none)
	headlight.visible = false
	steer_node.add_child(headlight)


## On / off: the headlamp's light and its lens.
func _set_lamp(on: bool) -> void:
	if headlight != null:
		headlight.visible = on
	if front_mesh != null and _lamp_surface >= 0:
		front_mesh.set_surface_override_material(_lamp_surface, MotorcycleMesh.material("lamp_on" if on else "lamp"))


func lamp_on() -> bool:
	return headlight != null and headlight.visible


# ================================================================== use (MotorcycleUse forwards here)

func prompt_for(p: Player) -> String:
	if p == null or rider != null:
		return ""
	if health <= 0.0:
		if is_instance_valid(service_station):
			return "Krad disabled   Tow and repair at the inn garage"
		return "Krad disabled   Hold [%s] to repair (%ds)" % [Interactable.prompt_key(&"interact"), int(_blk("crash")["repair_s"])]
	return "Hold [%s] to ride the Krad" % Interactable.prompt_key(&"interact")


func can_use(p: Player) -> bool:
	if p == null or (health <= 0.0 and is_instance_valid(service_station)):
		return false
	if rider == p:
		return mode == Mode.RIDDEN
	return mode == Mode.PARKED and MotorcycleRules.may_mount(rider != null, p.is_alive(), p.downed, p.is_bot or p.bot_driven or p.is_companion, Horse.riding_or_carried(p))


## The host's (or solo's) decision: get on, or the rider gets off. Mirrored to every client.
func on_use(p: Player) -> void:
	if not can_use(p):
		return
	if health <= 0.0:
		if Net.is_authority():
			_set_health(max_health)
			_sound("start", -5.0)
		return
	if rider == null:
		_begin_mount(p)
		Net.mirror(self, &"net_mount", [p.player_id, global_position, rotation.y])
	else:
		_begin_dismount()
		Net.mirror(self, &"net_dismount", [global_position, rotation.y])


func recover_at_garage() -> void:
	if not Net.is_authority() or health > 0.0 or mode != Mode.PARKED or rider != null:
		return
	# Tow before publishing the repaired frame. Peers can only mount it back
	# at the stand. Keep all four upgrade tracks and the current armor cap.
	_park_at(home_pos, home_yaw)
	Net.mirror(self, &"net_park", [home_pos, home_yaw])
	_set_health(max_health)
	_sound("start", -5.0)


func net_mount(pid: int, at: Vector3, yaw: float) -> void:
	if health <= 0.0:
		return
	var p: Player = _player(pid)
	if p == null:
		return
	if not p.is_local:
		global_position = at
		rotation.y = yaw
	_begin_mount(p)


func net_dismount(at: Vector3, yaw: float) -> void:
	if rider == null:
		return
	if not rider.is_local:
		global_position = at
		rotation.y = yaw
	_begin_dismount()


## Client: the host put the machine back on its stand.
func net_park(at: Vector3, yaw: float) -> void:
	if rider != null:
		return
	_park_at(at, yaw)


func _player(pid: int) -> Player:
	for n: Node in get_tree().get_nodes_in_group(&"players"):
		if n is Player and (n as Player).player_id == pid:
			return n as Player
	return null


## True when this machine moves the motorcycle (its rider is this machine's human, or nobody rides).
func simulates() -> bool:
	return rider == null or rider.is_local


func is_ridden() -> bool:
	return rider != null


func seated() -> bool:
	return mode == Mode.RIDDEN


# ================================================================== getting on and off

func _begin_mount(p: Player) -> void:
	rider = p
	mode = Mode.MOUNTING
	_t = 0.0
	_from = p.global_position
	_yaw0 = p.rotation.y
	_hold_t = 0.0
	_use_released = false
	dismount_wanted = false
	_since_weapon = 99.0
	speed = 0.0
	steer = 0.0
	yaw_rate = 0.0
	lean = 0.0
	_idle = 0.0
	rides += 1
	add_collision_exception_with(p)
	p.add_collision_exception_with(self)
	if p.is_local:
		p.begin_carry(self)
		p.carry_fire = false
	_sound("start", -2.0)


func _begin_dismount() -> void:
	if rider == null or mode == Mode.DISMOUNTING:
		return
	mode = Mode.DISMOUNTING
	_t = 0.0
	_from = rider.global_position
	_to = dismount_spot()
	dismounts += 1
	if rider.is_local:
		rider.carry_fire = false
		rider.carry_spread = 0.0
		_set_hands(true)


func _finish_dismount() -> void:
	var p: Player = rider
	rider = null
	mode = Mode.PARKED
	_t = 0.0
	_idle = 0.0
	speed = 0.0
	steer = 0.0
	yaw_rate = 0.0
	lean = 0.0
	_hands_on = false
	_engine_off()
	if p != null and is_instance_valid(p):
		if p.is_local and p.carry == self:
			p.prompt_text = ""
			p.global_position = _to
			p.velocity = Vector3.ZERO
			p.carry_fire = false
			p.end_carry(self)
			if p.is_alive():
				p.land_dip(1.5)
		get_tree().create_timer(1.2).timeout.connect(_solid_again.bind(p.get_instance_id()))


func _solid_again(player_iid: int) -> void:
	var p: Player = instance_from_id(player_iid) as Player
	if p != null and is_instance_valid(p) and rider != p:
		remove_collision_exception_with(p)
		p.remove_collision_exception_with(self)


## The host's own check of a rider on another machine (the horse's 2026-11-12 review): a downed client rider's
## request is dropped by the host, so the host puts them off itself.
func _host_unseats(p: Player) -> bool:
	if p == null or p.is_local or not Net.is_authority() or not (p.downed or p.spectating):
		return false
	Net.mirror(self, &"net_dismount", [global_position, rotation.y])
	_force_off()
	return true


func _force_off() -> void:
	if rider == null:
		return
	forced_off += 1
	_to = dismount_spot()
	_finish_dismount()


## The leaned frame of the machine's picture (it leans about the line its tyres touch the ground on).
func _lean_basis(l: float) -> Basis:
	return Basis(Vector3.BACK, -l)


## Where the rider's feet are while seated: the eye over the saddle, leaned with the machine.
func seat_feet() -> Vector3:
	var head: Vector3 = _lean_basis(lean) * (MotorcycleMesh.SEAT + Vector3.UP * float(_r.get("eye", 0.78)))
	return global_transform * head - Vector3.UP * Player.EYE_STAND


## The first free spot beside it (MotorcycleRules.dismount_offsets): floor under it, room for a body, a clear line
## from the saddle, its own zone. Falls back to its own place (the collision exception stays a moment).
func dismount_spot() -> Vector3:
	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	var ex: Array[RID] = [get_rid()]
	if rider != null:
		ex.append(rider.get_rid())
	var cap: CapsuleShape3D = CapsuleShape3D.new()
	cap.radius = 0.34
	cap.height = 1.6
	var flat: Transform3D = Transform3D(Basis(Vector3.UP, rotation.y), global_position)
	for off: Vector3 in MotorcycleRules.dismount_offsets():
		var w: Vector3 = flat * off
		var rq: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(w + Vector3.UP * 1.2, w + Vector3.DOWN * 1.0, 1, ex)
		var hit: Dictionary = space.intersect_ray(rq)
		if hit.is_empty() or absf((hit["position"] as Vector3).y - global_position.y) > 0.7:
			continue
		var spot: Vector3 = hit["position"]
		var sq: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
		sq.shape = cap
		sq.transform = Transform3D(Basis.IDENTITY, spot + Vector3.UP * 0.9)
		sq.collision_mask = 1 | (1 << 5) | (1 << 8) | (1 << 10)
		sq.exclude = ex
		if not space.intersect_shape(sq, 1).is_empty():
			continue
		var lq: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(global_position + Vector3.UP * 1.0, spot + Vector3.UP * 1.0, 1 | (1 << 8) | (1 << 10), ex)
		if not space.intersect_ray(lq).is_empty():
			continue
		if not _may_stand(spot):
			continue
		return spot
	return global_position


# ================================================================== the frame

func _physics_process(delta: float) -> void:
	_t += delta
	_crash_cd = maxf(0.0, _crash_cd - delta)
	for id in _ram_cooldowns.keys():
		_ram_cooldowns[id] -= delta
		if _ram_cooldowns[id] <= 0.0:
			_ram_cooldowns.erase(id)
	_prev_pos = global_position
	_prev_yaw = rotation.y
	if rider != null and (not is_instance_valid(rider) or not rider.is_inside_tree()):
		rider = null
		mode = Mode.PARKED
		_idle = 0.0
		_engine_off()
	match mode:
		Mode.PARKED:
			_stand_still(delta)
			_idle += delta
			_park_check(delta)
		Mode.MOUNTING:
			_stand_still(delta)
			_tick_mount(delta)
		Mode.RIDDEN:
			_tick_ridden(delta)
		Mode.DISMOUNTING:
			_stand_still(delta)
			_tick_dismount(delta)
	if _engine != null and _engine.playing:
		_engine.pitch_scale = MotorcycleRules.engine_pitch(speed, throttle_in, _blk("sounds"), _r)


func _process(delta: float) -> void:
	_place_picture(delta)


## The picture between two physics steps (the body moves at the physics rate, the screen may be faster): its
## place, the lean, the bars' turn, the wheels, the stand.
func _place_picture(delta: float) -> void:
	if vis == null:
		return
	var f: float = Engine.get_physics_interpolation_fraction()
	var want_lean: float = _stand_lean() if mode == Mode.PARKED else (lean if mode == Mode.RIDDEN else 0.0)
	if pose_override is Vector2:
		want_lean = (pose_override as Vector2).x
		steer = (pose_override as Vector2).y
	_lean_vis = move_toward(_lean_vis, want_lean, delta * (1.6 if mode != Mode.RIDDEN else 3.5))
	var yaw: float = rotation.y
	var pos: Vector3 = global_position
	if _prev_pos.distance_to(global_position) < 3.0:
		pos = _prev_pos.lerp(global_position, f)
		yaw = lerp_angle(_prev_yaw, rotation.y, f)
	var slope := Basis(Vector3.RIGHT, routes.grade) if routes != null else Basis.IDENTITY
	vis.global_transform = Transform3D(Basis(Vector3.UP, yaw) * slope * _lean_basis(_lean_vis), pos)
	if steer_node != null:
		steer_node.transform = Transform3D(MotorcycleMesh.steer_frame().basis * Basis(Vector3.UP, -MotorcycleRules.fork_angle(steer, speed, _r)), MotorcycleMesh.STEER_HEAD)
	var turn: float = MotorcycleRules.wheel_turn(speed, MotorcycleMesh.WHEEL_R, delta)
	_spin_f = wrapf(_spin_f - turn, -PI, PI)
	_spin_r = wrapf(_spin_r + turn, -PI, PI)   # (the back wheel's mount is turned round: it spins the other way)
	if front_wheel != null:
		front_wheel.rotation.x = _spin_f
	if rear_wheel != null:
		rear_wheel.rotation.x = _spin_r
	_stand_k = move_toward(_stand_k, 1.0 if mode == Mode.PARKED and pose_override == null else 0.0, delta * 4.0)
	if stand_node != null:
		stand_node.rotation = Vector3(-1.4, 0, -0.15).lerp(Vector3(0.45, 0, -0.3), _stand_k)


func _stand_lean() -> float:
	return -deg_to_rad(float(_r.get("stand_lean_deg", 9.0)))


func _stand_still(delta: float) -> void:
	speed = move_toward(speed, 0.0, float(_r.get("brake", 16.0)) * delta)
	steer = MotorcycleRules.steer_step(steer, 0.0, delta, _r)
	yaw_rate = 0.0
	lean = 0.0
	throttle_in = 0.0
	_move(delta)


## One step of riding: the bars answer the rider, the speed the throttle, the heading the bars at that speed; the
## machine leans into the turn; then it moves, stops at what it cannot pass and refuses a step out of its ground.
func drive(throttle: float, steer_in: float, boost: bool, delta: float) -> void:
	throttle_in = throttle
	steer = MotorcycleRules.steer_step(steer, steer_in, delta, _r)
	speed = MotorcycleRules.speed_step(speed, throttle, boost, delta, _r)
	var cap: float = MotorcycleRules.turn_speed_cap(steer, _r)
	if speed > cap:
		speed = move_toward(speed, cap, float(_r.get("coast", 2.6)) * 2.5 * delta)
	yaw_rate = steer * MotorcycleRules.turn_rate(speed, _r) * (1.0 if speed >= 0.0 else -1.0)
	if routes != null and absf(speed) < 0.35 and absf(throttle) < 0.1:
		yaw_rate = steer * 1.9 # Walk it around on the spot in narrow rooms.
	if not is_zero_approx(yaw_rate) and not frame_clear(global_position, rotation.y - yaw_rate * delta):
		yaw_rate = 0.0
	rotation.y -= yaw_rate * delta
	lean = MotorcycleRules.lean_for(speed, yaw_rate, _r)
	_move(delta)
	_trample()
	_spray(delta)


func _move(delta: float) -> void:
	var fwd: Vector3 = -global_basis.z
	fwd.y = 0.0
	fwd = fwd.normalized()
	velocity.x = fwd.x * speed
	velocity.z = fwd.z * speed
	if is_on_floor():
		velocity.y = -0.5
	else:
		velocity.y -= GameState.g_player() * delta
	var before: Vector3 = global_position
	var was: float = speed
	move_and_slide()
	if routes != null:
		routes.climb_lip(before, fwd * speed * delta)
	var moved: float = Horse._flat(global_position, before)
	# Only the component travelling into a wall does damage. A ramp, a
	# co-op player or a zone rejection must never count as a building.
	var impact := 0.0
	for i in get_slide_collision_count():
		var contact := get_slide_collision(i)
		for j in contact.get_collision_count():
			var normal := contact.get_normal(j)
			if absf(normal.y) < 0.6 and contact.get_collider(j) is StaticBody3D:
				impact = maxf(impact, -normal.dot(fwd) * was)
	# A stair lip can report a steep contact even after a successful step.
	# Ignore it when the wheels have climbed and continued up the ramp.
	var uphill := global_position.y > before.y + 0.002 and is_on_floor()
	var advance := (global_position - before).dot(fwd) * signf(was)
	if uphill and advance > absf(was) * delta * 0.25:
		impact = 0.0
	if impact >= float(_blk("crash")["crash_speed"]):
		_crash(impact)
	elif absf(speed) > 0.6 and moved < absf(speed) * delta * 0.35:
		speed *= 0.4
	if absf(speed) > 0.05 or not is_on_floor():
		# its place, its front wheel and its back wheel: all three on its ground
		var ahead: Vector3 = fwd * (0.95 if speed >= 0.0 else -0.85)
		if _may_stand(global_position) and _may_stand(global_position + ahead):
			if routes == null or is_on_floor():
				_last_ok = global_position
		else:
			global_position = _last_ok
			velocity.y = 0.0
			if absf(speed) > 0.5:
				refusals += 1
				if absf(speed) >= float(_blk("crash").get("crash_speed", 7.0)):
					_sound("crash", -6.0)
			speed = 0.0


func frame_clear(at: Vector3, yaw: float) -> bool:
	if _rail == null:
		return true
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = _rail.shape
	q.transform = Transform3D(Basis(Vector3.UP, yaw), at) * _rail.transform
	q.collision_mask = MASK
	var omit: Array[RID] = [get_rid()]
	if rider != null:
		omit.append(rider.get_rid())
	q.exclude = omit
	return get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty()


func _crash(impact: float) -> void:
	speed = 0.0 if impact >= absf(speed) * 0.8 else move_toward(speed, 0.0, impact)
	if _crash_cd > 0.0 or rider == null:
		return
	crashes += 1
	_sound("crash", -2.0)
	if rider.is_local and rider.carry == self:
		rider.land_dip(clampf(impact * 0.6, 4.0, 9.0))
	if Net.is_authority():
		net_by_crash(rider.player_id, impact)
	elif Net.session != null:
		_crash_cd = 0.3
		Net.session.request_call(self, &"net_by_crash", [impact])


func net_callable() -> Array:
	return ["net_by_crash"]


# As with movement, the local rider detects contact. Only the host changes HP.
func net_by_crash(pid: int, impact: float) -> void:
	if not Net.is_authority() or not seated() or rider == null or rider.player_id != pid or _crash_cd > 0.0:
		return
	var damage := MotorcycleRules.crash_damage(minf(impact, float(_r["boost_speed"])), _blk("crash"))
	if damage <= 0.0:
		return
	_crash_cd = 0.3
	_set_health(health - damage)


func _set_health(value: float) -> void:
	net_health(value)
	Net.mirror(self, &"net_health", [health])


# Rejoining can miss both a previous damage event and an off-site dismount.
# Send capacity too, so the next upgrade snapshot cannot grant armor twice.
func ride_snapshot() -> Dictionary:
	return {"at": global_position, "yaw": rotation.y, "hp": health, "cap": max_health,
		"rider": rider.player_id if rider != null and mode != Mode.DISMOUNTING else 0}


func restore_ride(data: Dictionary) -> void:
	max_health = data.cap
	net_health(data.hp)
	if rider == null:
		if data.rider > 0 and health > 0.0:
			net_mount(data.rider, data.at, data.yaw)
		else:
			net_park(data.at, data.yaw)


func net_health(value: float) -> void:
	health = clampf(value, 0.0, max_health)
	if health <= 0.0:
		speed = 0.0
		_force_off()



## True when it may stand at `at` (MotorcycleRules.may_stand): one of its zones, open, near its stand's height. A
## map with no zone volumes (a test scene) has no such rule.
func _may_stand(at: Vector3) -> bool:
	if routes != null:
		return routes.can_stand(at)
	if not _has_zones or zones.is_empty():
		return true
	var z: StringName = ZoneVolume.zone_at(get_tree(), at + Vector3.UP * 0.6)
	return MotorcycleRules.may_stand(z, GameState.is_zone_open(z), at.y, home_pos.y, zones, _blk("bounds"))


## The host scores each victim through the regular damage path. Simultaneous
## contacts share impact speed, then each takes momentum off the bike.
func _trample() -> void:
	if not Net.is_authority() or rider == null:
		return
	var tc := _blk("trample")
	var hit := MotorcycleRules.trample(speed, 0.0, tc, _r)
	if hit.is_empty():
		return
	var dir := get_tree().get_first_node_in_group(&"director")
	if dir == null or not dir.has_method("active_zombies"):
		return
	var fwd := -global_basis.z * signf(speed)
	var nose := global_position + fwd * 0.84
	var from := _prev_pos + fwd * 0.84
	# Don't sweep through a lift ride or a replicated position correction.
	if from.distance_squared_to(nose) > 2.25:
		return
	var keep := 1.0
	for z: Variant in dir.call("active_zombies"):
		var zn := z as Zombie
		if zn == null or zn is HomageBoss or zn is Foreman or zn is Screamer or not zn.is_active():
			continue
		var id := zn.get_instance_id()
		if _ram_cooldowns.has(id) or absf(zn.global_position.y - global_position.y) > 1.2:
			continue
		var foot := zn.global_position
		foot.y = nose.y
		var nearest := Geometry3D.get_closest_point_to_segment(foot, from, nose) if from != nose else nose
		if foot.distance_to(nearest) > float(tc["radius"]):
			continue
		var ray := PhysicsRayQueryParameters3D.create(global_position + Vector3.UP * 0.65,
			foot + Vector3.UP * 0.65, Zombie.LAYER_WORLD | Zombie.LAYER_DOOR)
		if not get_world_3d().direct_space_state.intersect_ray(ray).is_empty():
			continue
		var side := (foot - global_position).slide(fwd)
		if side.length() < 0.05:
			side = fwd.cross(Vector3.UP) * (1.0 if randf() < 0.5 else -1.0)
		var push := (fwd * 0.45 + side.normalized()).normalized() * float(hit["push"])
		zn.external_push(push, float(hit["push_s"]), rider.player_id)
		if not zn.is_pushed():
			continue
		_ram_cooldowns[id] = float(tc["cooldown"])
		var damage := float(hit["damage"])
		if hit["lethal"]:
			damage = maxf(damage, zn.hp + 1.0)
		var hp_before := zn.hp
		var killed := zn.take_damage(damage, &"torso", &"", rider.player_id, &"ram", true)
		if not killed:
			if zn.hp >= hp_before:
				continue
			zn.force_stagger()
		keep *= 1.0 - float(hit["slow"])
		tramples += 1
		AudioDirector.play_3d("impact_flesh", foot + Vector3.UP, 2.0)
	if keep < 1.0:
		speed *= keep
		if not rider.is_local:
			Net.mirror(self, &"net_ram", [rider.player_id, keep])


func net_ram(pid: int, keep: float) -> void:
	if seated() and rider != null and rider.is_local and rider.player_id == pid:
		speed *= clampf(keep, 0.0, 1.0)



## Snow (or grit) thrown up from the back wheel at speed.
func _spray(delta: float) -> void:
	_spray_t -= delta
	if _spray_t > 0.0 or absf(speed) < 6.0:
		return
	_spray_t = 0.12
	var at: Vector3 = global_transform * Vector3(0, 0.02, MotorcycleMesh.REAR_AXLE.z + 0.15)
	var surface: String = Horse.hoof_surface(self, at)
	Effects.dust_puff(at, "snow" if surface == "snow" else "ground", 3 if absf(speed) < 12.0 else 5)


# ================================================================== riding

func _tick_mount(_delta: float) -> void:
	var p: Player = rider
	if p == null:
		return
	var dur: float = float(_r.get("mount_s", 0.8))
	var k: float = clampf(_t / dur, 0.0, 1.0)
	if _host_unseats(p):
		return
	if p.is_local:
		if not p.is_alive() or p.carry != self:
			_abort_mount()
			return
		# to the machine's left, then a leg over and down into the saddle
		var side: Vector3 = Transform3D(Basis(Vector3.UP, rotation.y), global_position) * Vector3(-0.6, 0.0, 0.15)
		var seat: Vector3 = seat_feet()
		var pos: Vector3
		var head: Vector3 = Vector3.ZERO
		var roll: float = 0.0
		if k < 0.4:
			var a: float = smoothstep(0.0, 1.0, k / 0.4)
			pos = _from.lerp(Vector3(side.x, _from.y, side.z), a)
		else:
			var b: float = smoothstep(0.0, 1.0, (k - 0.4) / 0.6)
			pos = Vector3(side.x, _from.y, side.z).lerp(seat, b) + Vector3.UP * (0.12 * sin(b * PI))
			roll = 0.1 * sin(b * PI)
			head.y = -0.04 * sin(b * PI)
		p.rotation.y = lerp_angle(_yaw0, rotation.y, smoothstep(0.0, 1.0, k))
		p.global_position = pos
		p.velocity = Vector3.ZERO
		p.carry_head = head
		p.carry_roll = roll
		p.carry_pitch = 0.06 * sin(k * PI)
	if k >= 1.0:
		mode = Mode.RIDDEN
		_t = 0.0
		_engine_on()
		if _demo_after is Vector3:
			input_override = _demo_after
			_demo_after = null
		if p.is_local:
			p.carry_roll = 0.0
			p.carry_pitch = 0.0
			p.carry_head = Vector3.ZERO


func _abort_mount() -> void:
	var p: Player = rider
	rider = null
	mode = Mode.PARKED
	_hands_on = false
	if p != null and is_instance_valid(p):
		if p.carry == self:
			p.end_carry(self)
		remove_collision_exception_with(p)
		p.remove_collision_exception_with(self)


func _tick_ridden(delta: float) -> void:
	var p: Player = rider
	if p == null:
		mode = Mode.PARKED
		return
	if _host_unseats(p):
		return
	if not p.is_local:
		_follow_rider(delta)
		return
	if not p.is_alive() or p.downed or p.carry != self or p.has_status(&"knockdown"):
		# downed in the saddle, or knocked down: off the machine (the host hears it as a use by the rider)
		if Net.is_client() and Net.session != null:
			Net.session.request_interact(use)
		else:
			Net.mirror(self, &"net_dismount", [global_position, rotation.y])
		_force_off()
		return
	var throttle: float = 0.0
	var st: float = 0.0
	var boost: bool = false
	var want_off: bool = dismount_wanted
	if input_override is Vector3:
		st = (input_override as Vector3).x
		throttle = (input_override as Vector3).y
		boost = (input_override as Vector3).z > 0.5
	elif GameState.phase == GameState.Phase.PLAYING and not GameState.input_blocked and not p.bot_driven:
		var v: Vector2 = Input.get_vector(&"move_left", &"move_right", &"move_forward", &"move_back", 0.2)
		st = v.x
		throttle = -v.y
		boost = Input.is_action_pressed(&"sprint")
		if not Input.is_action_pressed(&"interact"):
			_use_released = true
			_hold_t = 0.0
		elif _use_released:
			_hold_t += delta
			if _hold_t >= float(_r.get("hold_s", 0.4)):
				if routes != null and routes.try_hoist(p):
					_use_released = false
					_hold_t = 0.0
				else:
					want_off = true
		if Input.is_action_just_pressed(&"jump"):
			want_off = true
	var yaw_before: float = rotation.y
	drive(throttle, st, boost, delta)
	if not seated():
		return
	# the rider turns with the machine and may look round within look_free of its nose
	p.rotation.y += wrapf(rotation.y - yaw_before, -PI, PI)
	var free: float = float(_r.get("look_free", 2.2))
	var d: float = wrapf(p.rotation.y - rotation.y, -PI, PI)
	if absf(d) > free:
		p.rotation.y = rotation.y + clampf(d, -free, free)
	_seat_rider(p, delta)
	if routes != null:
		routes.hud(p, delta)
	if want_off:
		p.interact_progress = 0.0
		dismount_wanted = false
		_use_released = false
		_hold_t = 0.0
		p.use_interactable(use)   # the host decides (and mirrors it); solo runs it here


## The rider in the saddle: the body under the seat, the view leaning with the machine and shaken by the road, the
## hands on the gun or the bars.
func _seat_rider(p: Player, delta: float) -> void:
	p.global_position = seat_feet()
	p.velocity = Vector3.ZERO
	var fc: Dictionary = _blk("fire")
	var ads: float = p.weapons.ads_t if p.weapons != null and p.carry_fire else 0.0
	var amp: float = deg_to_rad(float(fc.get("shake_deg", 1.6))) * MotorcycleRules.shake(speed, ads, fc, _r)
	_shake_t += delta
	var top: float = float(_r.get("top_speed", 14.5))
	var boost_top: float = float(_r.get("boost_speed", 19.0))
	p.carry_pitch = amp * (0.6 * sin(_shake_t * 23.0) + 0.4 * sin(_shake_t * 37.0 + 1.3))
	p.carry_roll = -lean * 0.35 + amp * 0.5 * sin(_shake_t * 17.0 + 0.7)
	p.carry_head = Vector3(0.0, 0.0, -0.1 * clampf(absf(speed) / top, 0.0, 1.0))   # down to the bars
	p.carry_fov = 3.0 * clampf(absf(speed) / top, 0.0, 1.0) + 6.0 * clampf((absf(speed) - top) / maxf(0.1, boost_top - top), 0.0, 1.0)
	p.prompt_text = "Hold [%s] or press [%s] to get off" % [Interactable.prompt_key(&"interact"), Interactable.prompt_key(&"jump")] if _t < 5.0 and rides <= 3 else ""
	var busy: bool = _weapon_wanted(p)
	_since_weapon = 0.0 if busy else _since_weapon + delta
	var bars: bool = MotorcycleRules.on_bars(speed, busy, _since_weapon, fc)
	p.carry_fire = not bars
	p.carry_spread = 0.0 if bars or p.weapons == null else MotorcycleRules.fire_spread(speed, p.weapons.ads_t, fc, _r)
	if _hands_on and not bars and p.weapons != null and _keys_live(p) and Input.is_action_pressed(&"fire"):
		p.weapons.keep_fire_press()   # the trigger pulled from the bars: the shot goes when the gun is up
	_set_hands(bars)
	if bars:
		_place_hands(1.0)


func _weapon_wanted(p: Player) -> bool:
	if weapon_override is bool:
		return weapon_override
	var w: WeaponHolder = p.weapons
	if w == null:
		return false
	if w.is_reloading() or w.is_busy() or w.cook_left() >= 0.0:
		return true
	if not _keys_live(p):
		return false
	for a: StringName in [&"fire", &"ads", &"lethal"]:
		if Input.is_action_pressed(a):
			return true
	for a: StringName in [&"reload", &"melee", &"swap_weapon", &"tactical", &"weapon_1", &"weapon_2", &"weapon_3"]:
		if InputMap.has_action(a) and Input.is_action_just_pressed(a):
			return true
	return false


func _keys_live(p: Player) -> bool:
	return GameState.phase == GameState.Phase.PLAYING and not GameState.input_blocked and not p.bot_driven


func _set_hands(on: bool) -> void:
	if rider == null or rider.weapons == null or on == _hands_on:
		return
	_hands_on = on
	rider.weapons.set_hands(&"climb" if on else &"")
	rider.weapons.hands_shoulder = 0.0


## The grips in the world, from the machine's own frame (not the picture, which may trail a frame).
func grips() -> Array[Vector3]:
	var steer_xf: Transform3D = Transform3D(MotorcycleMesh.steer_frame().basis * Basis(Vector3.UP, -MotorcycleRules.fork_angle(steer, speed, _r)), MotorcycleMesh.STEER_HEAD)
	var xf: Transform3D = global_transform * Transform3D(_lean_basis(lean), Vector3.ZERO) * steer_xf * MotorcycleMesh.steer_frame().affine_inverse()
	return [xf * MotorcycleMesh.GRIP_L, xf * MotorcycleMesh.GRIP_R]


## The rider's hands on the grips (k 0 = hanging down, 1 = on them).
func _place_hands(k: float) -> void:
	var p: Player = rider
	if p == null or p.weapons == null or not _hands_on:
		return
	var g: Array[Vector3] = grips()
	var hr: Vector3 = LadderClimb.HANDS_DOWN_R.lerp(p.weapons.vm_target(g[1]), k)
	var hl: Vector3 = LadderClimb.HANDS_DOWN_L.lerp(p.weapons.vm_target(g[0]), k)
	p.weapons.hand_r = Transform3D(Horse.HAND_R_BASIS, hr)
	p.weapons.hand_l = Transform3D(Horse.HAND_L_BASIS, hl)


func _tick_dismount(_delta: float) -> void:
	var p: Player = rider
	if p == null:
		mode = Mode.PARKED
		return
	var dur: float = float(_r.get("dismount_s", 0.55))
	var k: float = clampf(_t / dur, 0.0, 1.0)
	if p.is_local and p.carry == self:
		var a: float = smoothstep(0.0, 1.0, k)
		p.global_position = _from.lerp(_to, a) + Vector3.UP * (0.12 * sin(a * PI))
		p.velocity = Vector3.ZERO
		p.carry_roll = -0.08 * sin(a * PI)
		p.carry_head = Vector3(0, -0.03 * sin(a * PI), 0)
		p.carry_pitch = 0.0
		p.carry_fov = 0.0
		_place_hands(1.0 - a)
	if k >= 1.0:
		_finish_dismount()


## A peer that does not move this machine: it goes under the rider's replicated body, heading where the rider goes.
func _follow_rider(delta: float) -> void:
	if routes != null and routes.cooldown > 0.35:
		return
	var p: Player = rider
	var was_yaw: float = _puppet_yaw
	_puppet_yaw = MotorcycleRules.puppet_yaw(_puppet_yaw, p.velocity, delta)
	rotation.y = _puppet_yaw
	yaw_rate = -wrapf(_puppet_yaw - was_yaw, -PI, PI) / maxf(delta, 0.0001)
	lean = MotorcycleRules.lean_for(speed, yaw_rate, _r)   # (last step's speed: the seat below is then exact)
	var before: Vector3 = global_position
	global_position = p.global_position - (seat_feet() - global_position)
	speed = Horse._flat(global_position, before) / maxf(delta, 0.0001)
	throttle_in = 0.5 if speed > 1.0 else 0.0
	_last_ok = global_position
	if Net.is_authority():
		_trample()   # a client's ride: the trample is the host's to decide (drive() never runs here)


# ================================================================== left alone

## The host's: a machine left away from its stand with nobody near for a while goes back to it (it has nobody to
## ride it back); at once if the round-25 Sherman stands over it.
func _park_check(delta: float) -> void:
	_park_t -= delta
	if _park_t > 0.0 or not Net.is_authority():
		return
	_park_t = 0.5
	var dist: float = Horse._flat(global_position, home_pos)
	if dist <= float(_blk("park").get("away_m", 1.5)):
		_idle = 0.0
		return
	var under_tank: bool = false
	for t: Node in get_tree().get_nodes_in_group(&"sherman"):
		if t.has_method("near_hull") and bool(t.call("near_hull", global_position, 0.8)):
			under_tank = true
	if under_tank or MotorcycleRules.return_due(_idle, dist, rider != null, _nearest_player(), _blk("park")):
		_park_at(home_pos, home_yaw)
		Net.mirror(self, &"net_park", [home_pos, home_yaw])


func _nearest_player() -> float:
	var best: float = INF
	for n: Node in get_tree().get_nodes_in_group(&"players"):
		var p: Player = n as Player
		if p != null and p.is_alive() and not p.spectating:
			best = minf(best, p.global_position.distance_to(global_position))
	return best


func _park_at(at: Vector3, yaw: float) -> void:
	global_position = at
	velocity = Vector3.ZERO
	reset_physics_interpolation()
	rotation.y = yaw
	speed = 0.0
	steer = 0.0
	lean = 0.0
	yaw_rate = 0.0
	_last_ok = at
	_prev_pos = at
	_prev_yaw = yaw
	_idle = 0.0
	parked_back += 1


# ================================================================== the engine, sounds

func _engine_on() -> void:
	_set_lamp(true)
	if _engine != null and not _engine.playing:
		_engine.play()


func _engine_off() -> void:
	_set_lamp(false)
	throttle_in = 0.0
	if _engine != null and _engine.playing:
		_engine.stop()
		_sound("stop", -4.0)


func engine_running() -> bool:
	return _engine != null and _engine.playing


func _sound(key: String, db: float = 0.0) -> void:
	var id: String = str(_blk("sounds").get(key, ""))
	if id != "" and AudioDirector.has_sound(id):
		AudioDirector.play_3d(id, global_position + Vector3.UP * 0.5, db)


# ================================================================== tools (captures, the dev console, the smokes)

## A capture camera's `use` (tools_src/capture.gd): `p` gets on, and once up rides straight on at a steady speed.
func ride(p: Player) -> void:
	_demo_after = Vector3(0.0, 0.7, 0.0)
	on_use(p)


## Rides with a fixed input from now on (steer -1..1 right positive, throttle -1..1, boost 0 / 1) instead of the keys.
func demo(steer_in: float, throttle: float, boost: float = 0.0) -> void:
	input_override = Vector3(steer_in, throttle, boost)


## Stands it at (x, z) on its stand's level facing `yaw_deg` (0 = north), parked.
func stand_at(x: float, z: float, yaw_deg: float) -> void:
	if rider != null:
		_force_off()
		forced_off -= 1
	_park_at(Vector3(x, home_pos.y, z), deg_to_rad(yaw_deg))
	parked_back -= 1
	input_override = null
	pose_override = null


## A capture's still of it in a turn, riderless: leaned `lean_deg` (right positive), the bars at `steer_in`, the
## stand up, the lamp lit when `lit` is 1. (Pictures only: nothing moves.)
func pose(lean_deg: float, steer_in: float, lit: float = 1.0) -> void:
	pose_override = Vector2(deg_to_rad(lean_deg), steer_in)
	_lean_vis = deg_to_rad(lean_deg)
	steer = steer_in
	_set_lamp(lit > 0.5)


## Spawns every motorcycle the map's json lists under `root` (a "Motorcycles" holder). Returns them.
static func spawn_all(root: Node3D, map_id: StringName) -> Array[Motorcycle]:
	var out: Array[Motorcycle] = []
	var path: String = ClimbLink.json_path_for(map_id)
	if path == "" or not (ResourceLoader.exists(path) or FileAccess.file_exists(path)):
		return out
	var rows: Array = GLData.load_json(path).get("motorcycles", [])
	if root is MapRoot and root.one_front and not rows.is_empty():
		rows = rows.duplicate(true)
		var drive: Dictionary = GLData.load_json("res://data/gravelight/front_road.json").drive
		for stand: Dictionary in drive.stands:
			var bike: Dictionary = rows[0].duplicate(true)
			bike.merge(stand, true)
			rows.append(bike)
	if rows.is_empty():
		return out
	var holder: Node3D = Node3D.new()
	holder.name = "Motorcycles"
	root.add_child(holder)
	var i: int = 0
	for row: Dictionary in rows:
		var m: Motorcycle = Motorcycle.new()
		m.name = str(row.get("name", "Motorcycle_%d" % i))
		m.home_pos = ClimbLink._v3(row.get("pos", [0, 0, 0]))
		m.home_yaw = deg_to_rad(float(row.get("yaw", 0.0)))
		m.crossroads_routes = row.get("crossroads_routes", false)
		m.zones = (row.get("zones", []) as Array).duplicate()
		m.position = m.home_pos
		m.rotation.y = m.home_yaw
		holder.add_child(m)
		out.append(m)
		i += 1
	return out


## The Use point on the machine (the Player's interaction ray finds its area; a co-op client's use runs on the host).
class MotorcycleUse extends Interactable:
	var bike: Motorcycle = null

	func get_prompt(player: Player) -> String:
		return bike.prompt_for(player) if bike != null else ""

	func can_interact(player: Player) -> bool:
		return bike != null and bike.can_use(player)

	func hold_time(_player: Player) -> float:
		if bike != null and bike.health <= 0.0:
			return float(MotorcycleRules.block("crash")["repair_s"])
		return float(MotorcycleRules.block("ride").get("hold_s", 0.4))

	func interact(player: Player) -> void:
		if bike != null:
			bike.on_use(player)
