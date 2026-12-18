extends Node3D
## The host flies a separate fighter for each eligible companion. Clients
## receive normal JetFollower snapshots under deterministic aircraft paths.
const Pilot := preload("res://gravelight/bots/front_pilot.gd")
var hub: JetHub
var map: MapRoot
var cfg: Dictionary
var pilots := {}
var planes := {}
var recoveries := {}
var leader_id := 0
var origin := 0
var destination := 0
var queue: Array[int] = []
var _takeoff := 0.0
var _landing := 0.0
var _elapsed := 0.0
var _return := 0.0
var _last_lead: Node
var launches := 0
var joined := 0
var returns := 0
var losses := 0
var commands := 0

class Escort extends Node3D:
	var wing
	var side := 0
	var owner_pid := 0

	func runway() -> Dictionary:
		return wing.hub.front.strip(side)

	func flight_start_transform() -> Transform3D:
		return wing.hub.front.takeoff(side)

	func is_flyable() -> bool:
		return false

	func build_flight_model() -> Node3D:
		return wing.hub.front.jet.build_flight_model()

	func jet_returned(xf: Transform3D) -> void:
		side = wing.hub.front.closest(xf.origin)
		global_transform = wing.hub.front.takeoff(side)

	func jet_lost(_at: Vector3) -> void:
		visible = false

static func attach(root: MapRoot) -> void:
	var wing = new()
	wing.name = "FrontWing"
	wing.map = root
	wing.hub = JetHub.find(root.get_tree())
	wing.cfg = GLData.table("vehicle_bots").front_escort
	root.add_child(wing)

func _ready() -> void:
	for id in range(1, int(GLData.table("net").get("max_players",4))+1):
		var frame := Escort.new()
		frame.name = "Escort%d"%id
		frame.wing = self
		frame.owner_pid = id
		frame.add_to_group(&"front_escort")
		add_child(frame)
		planes[id] = frame
	process_physics_priority = -1
	set_physics_process(Net.is_authority() and bool(cfg.enabled))

func _find_leader() -> void:
	for pid: int in hub.flights:
		var p: Player = map.players.get(pid)
		var flight: Node = hub.flights[pid]
		if not is_instance_valid(p) or p.is_bot or not is_instance_valid(flight) or flight==_last_lead:
			continue
		if flight.get("airframe") != hub.front.jet:
			continue
		_last_lead = flight
		leader_id = pid
		origin = hub.front.dock
		destination = origin
		_elapsed = 0.0
		_return = 0.0
		_landing = 0.0
		_takeoff = 0.0
		queue.clear()
		for id: int in map.players:
			var ally: Player = map.players[id]
			if is_instance_valid(ally) and ally.is_bot and ally.is_alive() and not ally.spectating and ally.carry==null and not hub.is_flying(id):
				queue.append(id)
		return

func _launch(leader: Player) -> void:
	var id: int = queue.pop_front()
	var p: Player = map.players.get(id)
	if not is_instance_valid(p) or not p.is_bot or p.downed or p.spectating or p.carry!=null:
		return
	var af: Escort = planes[id]
	af.side = origin
	af.global_transform = af.flight_start_transform()
	var f := hub.start_escort(p,af)
	if f == null:
		return
	launches += 1
	_takeoff = float(cfg.launch_gap_s)
	JetAssist.apply(f,StringName(cfg.assist))
	var pilot := Pilot.new(f,id)
	pilot.leader = leader
	pilot.order = cfg
	pilot.cfg = pilot.cfg.duplicate()
	pilot.slot = pilots.size()
	pilots[id] = pilot
	f.ended.connect(_ended.bind(id),CONNECT_ONE_SHOT)

func _ended(landed: bool,id: int) -> void:
	if not pilots.has(id):
		return
	if landed:
		returns += 1
	else:
		losses += 1
		var ally: Player = map.players.get(id)
		if is_instance_valid(ally) and ally.is_bot:
			recoveries[id] = leader_id
			if ally.carry is Parachute:
				ally.carry.home = hub.front.unload(ally,destination)
			elif ally.carry == null and not JetFlight.spot_legal(ally,ally.global_position):
				ally.global_position = hub.front.unload(ally,destination)
				ally.velocity = Vector3.ZERO
	pilots.erase(id)

func _recover(pilot: Pilot, id: int) -> void:
	var f := pilot.f
	var p: Player = map.players.get(id)
	if not is_instance_valid(f):
		_ended(false,id)
		return
	# Use the normal chute if a live aircraft loses its landing slot.
	if f.phase == JetFlight.Phase.AIR and is_instance_valid(p) and not p.downed:
		f.bail()
		if p.carry is Parachute:
			p.carry.home = hub.front.unload(p,destination)
	else:
		f._finish(false)
		if is_instance_valid(p):
			p.global_position = hub.front.unload(p,destination)
			p.velocity = Vector3.ZERO

# A parachute may put a bot on the wrong side of two still-locked gates.
# Wait for both landings before dispatching the recovery crew. A human who
# has reclaimed a slot always keeps their own position.
func _regroup() -> void:
	for pid: int in recoveries.keys():
		var p: Player = map.players.get(pid)
		var leader: Player = map.players.get(recoveries[pid])
		if not is_instance_valid(p) or not p.is_bot or p.spectating or p.downed or not is_instance_valid(leader):
			recoveries.erase(pid)
			continue
		if p.carry != null or leader.carry != null or hub.is_flying(leader.player_id):
			continue
		var side: int = hub.front.closest(leader.global_position)
		if side != hub.front.closest(p.global_position):
			p.global_position = hub.front.unload(p,side)
			p.velocity = Vector3.ZERO
			p.reset_physics_interpolation()
		recoveries.erase(pid)

func _physics_process(dt: float) -> void:
	if not is_instance_valid(hub) or hub.front==null:
		return
	if not recoveries.is_empty():
		_regroup()
	if leader_id==0:
		_find_leader()
		if leader_id==0:
			return
	_elapsed += dt
	_takeoff -= dt
	_landing -= dt
	var leader: Player = map.players.get(leader_id)
	var active := is_instance_valid(leader) and hub.is_flying(leader_id) and not leader.downed
	if active:
		if hub.front.closest(leader.global_position) != origin:
			destination = 1-origin
		if _elapsed>float(cfg.departure_timeout_s):
			queue.clear()
		if not queue.is_empty() and _takeoff<=0 and leader.global_position.y >= float(cfg.join_agl_m) and not hub.front.runway_busy(origin):
			_launch(leader)
	else:
		queue.clear()
		_return += dt
		if is_instance_valid(leader):
			destination = hub.front.closest(leader.global_position)
	for pid: int in pilots.keys():
		var pilot: Pilot = pilots.get(pid)
		if pilot==null:
			continue
		var f: JetFlight = pilot.f
		if not is_instance_valid(f) or not is_instance_valid(f.pilot) or f.pilot.downed or _return>float(cfg.recovery_s) or (f.phase == JetFlight.Phase.ROLL and pilot.age>float(cfg.ground_wait_s)):
			_recover(pilot,pid)
			continue
		if not pilot.returning and not active and _landing <= 0 and not hub.front.runway_busy(destination):
			pilot.returning = true
			# The patrol floor is above both glide gates. Keep terrain lookahead
			# active with the approach floor while in the landing pattern.
			pilot.cfg.floor_agl_m = cfg.approach_floor_m
			JetAssist.apply(f,StringName(cfg.approach_assist))
			_landing = float(cfg.approach_gap_s)
		if f.phase==JetFlight.Phase.AIR and pilot.state!=JetBotPilot.St.LAND:
			f.strip = hub.front.strip(destination)
		pilot.held = not active and not pilot.returning
		var was_joined := pilot.joined
		f.input_override = pilot.tick(dt)
		if pilot.joined and not was_joined:
			joined += 1
		commands += 1
	if not active and pilots.is_empty():
		leader_id = 0
