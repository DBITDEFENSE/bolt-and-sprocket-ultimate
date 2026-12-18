class_name JetHub
extends Node
## T-295: the map's switchboard for the Ho 229 (attached by MapRoot on the maps jet.json lists, the same node path on
## every peer). It starts and ends flights everywhere and keeps the ground crew's turnaround.
##
##   start      the airframe's use runs on the host (or offline): the host mirrors net_start(pid, airframe) to every
##              client; on each machine the pilot's own machine flies (JetFlight), every other draws the jet following
##              the pilot's mirrored body (JetFollower).
##   end        the pilot's machine says the flight is over (net_by_end on a client); the host mirrors net_end.
##   pay        a client pilot's demon kills are paid by the host (net_by_demon_kill: capped, spaced).
## Offline and in tests without a hub, JetFlight.begin flies directly.

const DEMON_GAP_S: float = 0.3
const Front := preload("res://gravelight/world/jet/front_fighter.gd")
var front: Front

var flights: Dictionary = {}          # pid -> JetFlight (this machine's pilot) or JetFollower
var terrain: bool = false             # the map's open country is LandscapeTerrain without colliders (jet.json terrain_maps)
var _ready_at: Dictionary = {}        # airframe instance id -> Time.get_ticks_msec() when it may fly again
var _paid_at: Dictionary = {}
var _chute_until: Dictionary = {}     # pid -> Time.get_ticks_msec() until which a body in the air is a parachutist's
var turnaround_s_override: float = -1.0  # T-369: the airship's fight sets a shorter turnaround (< 0: jet.json's)
var turnaround_mult: float = 1.0         # T-369: the airship's jet upgrade halves it for the rest of the match
var gunners: Dictionary = {}             # T-369: pid -> the airfield station (flak gun) they man (host)

const CHUTE_S: float = 90.0


static func attach(map: Node) -> void:
	var t: Dictionary = GLData.table("jet")
	if not (t.get("maps", []) as Array).has(String(GameState.map_id)):
		return
	var h: JetHub = JetHub.new()
	h.name = "JetHub"
	h.terrain = (t.get("terrain_maps", []) as Array).has(String(GameState.map_id))
	map.add_child(h)


## The open country's height at (x, z) where it counts as ground (a terrain map with a hub), else -INF. T-334: the
## ground as drawn from the air (LandscapeTerrain.ground_height: the terrain, the ridge bands and the far country), so
## the jet, its bombs, the parachute and the demons never pass through a drawn ridge nor stop on air.
static func terrain_height(tree: SceneTree, x: float, z: float) -> float:
	var h: JetHub = find(tree)
	if h == null or not h.terrain:
		return -INF
	return LandscapeTerrain.ground_height(x, z)


static func find(tree: SceneTree) -> JetHub:
	return tree.get_first_node_in_group(&"jet_hub") as JetHub if tree != null else null


func _ready() -> void:
	add_to_group(&"jet_hub")
	add_to_group(&"play_space")   # (T-331: BoundsGuard leaves a pilot alone, see play_space_has)
	var map := get_parent() as MapRoot
	if map != null and map.one_front and map.has_node("Gameplay/Ho229"):
		front = Front.new()
		front.name = "FrontFighter"
		add_child(front)
		front.setup(self, map.get_node("Gameplay/Ho229"), map.links)


## BoundsGuard's question (group play_space): is `p` somewhere on purpose? A pilot is (in the jet, on this machine or
## mirrored from another), and so is one coming down by parachute after a flight that ended in the air (CHUTE_S at
## most, until they stand on a floor). Without this the guard took a flying pilot for a body over the map's ceiling and
## "brought it back down" every check: the body was put back in the seat the next tick, but the guard's black flash
## came with each one (T-295's flights flickered black the whole way: part of the owner's "the map despawns").
func play_space_has(p: Player) -> bool:
	if p == null or not is_instance_valid(p):
		return false
	if is_flying(p.player_id) or p.carry is JetFlight or p.carry is Parachute:
		return true
	var until: int = int(_chute_until.get(p.player_id, 0))
	if until > Time.get_ticks_msec():
		if p.is_on_floor():
			_chute_until.erase(p.player_id)
			return false
		return true
	return false


## Seconds until the ground crew has `airframe` ready again (0: ready).
func ready_in(airframe: Node) -> float:
	if airframe == null:
		return 0.0
	var at: int = int(_ready_at.get(airframe.get_instance_id(), 0))
	return maxf(0.0, (at - Time.get_ticks_msec()) / 1000.0)


func set_turnaround(airframe: Node, seconds: float) -> void:
	if airframe != null:
		_ready_at[airframe.get_instance_id()] = Time.get_ticks_msec() + int(seconds * 1000.0)


## The ground crew's turnaround after a landing: jet.json's turnaround_s, or the airship fight's shorter one (T-369),
## times the airship's jet upgrade.
func turnaround_seconds() -> float:
	var base: float = turnaround_s_override if turnaround_s_override >= 0.0 else float(GLData.table("jet").get("turnaround_s", 20.0))
	return base * turnaround_mult


func is_flying(pid: int) -> bool:
	return flights.has(pid) and is_instance_valid(flights[pid])


## T-376: flying, or come down from a flight in the air and still inside the parachute window (`_chute_until`): the
## falling pilot's demons (FallDemons) ride the same channels as the jet's.
func in_air(pid: int) -> bool:
	return is_flying(pid) or Time.get_ticks_msec() < int(_chute_until.get(pid, 0))


func any_flight() -> bool:
	for k: Variant in flights.keys():
		if is_instance_valid(flights[k]):
			return true
	return false


## The host's (or solo's) start of a flight. On a client (a use that ran there) the start is asked of the host.
func start(p: Player, airframe: Node3D) -> void:
	if p == null or airframe == null:
		return
	if front != null and (airframe != front.jet or front.runway_busy(front.dock)):
		return
	if Net.is_client():
		if Net.session != null and p.is_local:
			Net.session.request_call(self, &"net_by_start", [String(get_parent().get_path_to(airframe))])
		return
	Net.mirror(self, &"net_start", [p.player_id, String(get_parent().get_path_to(airframe))])
	_start_here(p, airframe)


## Escort aircraft are not human interactables. Only the host's formation
## controller can launch a bot and its own plane, one pair at a time.
func start_escort(p: Player, airframe: Node3D) -> JetFlight:
	if front == null or not Net.is_authority() or not is_instance_valid(p) or not p.is_bot or p.downed or p.spectating or p.carry != null:
		return null
	if not is_instance_valid(airframe) or not airframe.is_in_group(&"front_escort") or not get_parent().is_ancestor_of(airframe):
		return null
	if airframe.get("owner_pid") != p.player_id:
		return null
	if is_flying(p.player_id) or JetFlight.airframe_busy(get_tree(), airframe):
		return null
	Net.mirror(self, &"net_start", [p.player_id, String(get_parent().get_path_to(airframe))])
	_start_here(p, airframe)
	return flights.get(p.player_id) as JetFlight


## Client -> host: player `pid` wants to fly the airframe at `airframe_path` (validated here: a flyable airframe that
## no flight holds, the crew done, the player able to fly).
func net_by_start(pid: int, airframe_path: String) -> void:
	var af: Node3D = get_parent().get_node_or_null(NodePath(airframe_path)) as Node3D
	var p: Player = player_by_id(get_tree(), pid)
	if af == null or p == null or not JetFlight.can_fly(p, af):
		return
	if front != null and (af != front.jet or p.global_position.distance_to(af.global_position) > float(front.cfg.launch_range_m)):
		return
	if af.has_method(&"is_flyable") and not bool(af.call(&"is_flyable")):
		return
	GameState.set_flag(&"ho229_flown", true)
	start(p, af)


func net_start(pid: int, airframe_path: String) -> void:
	var af: Node3D = get_parent().get_node_or_null(NodePath(airframe_path)) as Node3D
	var p: Player = player_by_id(get_tree(), pid)
	if af != null and p != null:
		_start_here(p, af)


func _start_here(p: Player, airframe: Node3D) -> void:
	if is_flying(p.player_id) or (p.is_local and airframe.is_in_group(&"front_escort")):
		return
	if (p.is_local and not p.is_bot) or (p.is_bot and Net.is_authority() and front != null and airframe.is_in_group(&"front_escort")):
		flights[p.player_id] = JetFlight.spawn_local(p, airframe, self)
	else:
		var f: JetFollower = JetFollower.new()
		f.pilot = p
		f.airframe = airframe
		get_parent().add_child(f)
		flights[p.player_id] = f
		airframe.visible = false
		if airframe.has_method(&"set_solid"):
			airframe.call(&"set_solid", false)


## The pilot's machine: its flight is over (landed: `landed_xf` is where the jet stopped; `turnaround`: the crew's
## refuel follows, not after a climb-out before the roll). Every end reaches the host, which mirrors it.
func local_ended(pid: int, airframe: Node3D, landed: bool, landed_xf: Transform3D, turnaround: bool = true) -> void:
	flights.erase(pid)
	if not landed:
		_chute_until[pid] = Time.get_ticks_msec() + int(CHUTE_S * 1000.0)
	if Net.is_client() and Net.session != null:
		Net.session.request_call(self, &"net_by_end", [landed, landed_xf, turnaround])
		return
	_host_end(pid, airframe, landed, landed_xf, turnaround)


## Client pilot -> host: their flight is over. The host draws the end on its own machine too (its airframe shown,
## moved to where the jet stopped), starts the crew's turnaround and mirrors the end to the other clients.
func net_by_end(pid: int, landed: bool, landed_xf: Variant, turnaround: bool = true) -> void:
	var f: Variant = flights.get(pid, null)
	if not (f is JetFollower and is_instance_valid(f)):
		return   # (no flight of theirs here: nothing to end)
	var af: Node3D = (f as JetFollower).airframe
	var xf: Transform3D = landed_xf as Transform3D if landed_xf is Transform3D else Transform3D()
	if front != null and af == front.jet:
		# Only climbing back out before departure skips the ground crew.
		var on_start: bool = is_instance_valid(f.pilot) and f.pilot.global_position.distance_to(front.takeoff(front.dock).origin) <= float(front.cfg.reported_end_range_m)
		turnaround = turnaround or landed or not on_start
		if landed and not front.confirmed(f.pilot, xf):
			landed = false
			xf = Transform3D.IDENTITY
	net_end(pid, landed, xf)
	_host_end(pid, af, landed, xf, turnaround)


func _host_end(pid: int, airframe: Node3D, landed: bool, landed_xf: Transform3D, turnaround: bool = true) -> void:
	if airframe != null and turnaround:
		set_turnaround(airframe, turnaround_seconds())
	Net.mirror(self, &"net_end", [pid, landed, landed_xf])
	if front != null and airframe == front.jet:
		if landed:
			var destination := front.closest(landed_xf.origin)
			if destination != front.dock:
				(get_parent() as MapRoot).front_arrival(destination, true)
			front.park(destination)
		Net.mirror(front, &"net_park", [front.dock, ready_in(airframe)])


func net_end(pid: int, landed: bool, landed_xf: Transform3D) -> void:
	var f: Variant = flights.get(pid, null)
	if f is JetFollower and is_instance_valid(f):
		var af: Node3D = (f as JetFollower).airframe
		if af != null and is_instance_valid(af):
			af.visible = true
			if af.has_method(&"set_solid"):
				af.call(&"set_solid", true)
			if landed:
				if af.has_method(&"jet_returned"):
					af.call(&"jet_returned", landed_xf)
				else:
					af.global_transform = landed_xf
	_end_here(pid)
	if landed:
		_chute_until.erase(pid)


func _end_here(pid: int) -> void:
	var f: Variant = flights.get(pid, null)
	flights.erase(pid)
	_chute_until[pid] = Time.get_ticks_msec() + int(CHUTE_S * 1000.0)
	if f is JetFollower and is_instance_valid(f):
		(f as JetFollower).leave()


## Client pilot -> host: a demon wave rose round their jet. The host lets the flight be paid for that many (at most a
## wave's size, no sooner than half the wave gap after the last).
func net_by_wave(pid: int, count: int) -> void:
	var f: Variant = flights.get(pid, null)
	if not (f is JetFollower and is_instance_valid(f)):
		return
	var fo: JetFollower = f
	var dc: Dictionary = GLData.table("jet").get("demons", {})
	var now: float = Time.get_ticks_msec() / 1000.0
	if now < fo.last_wave_at + JetRules.shortest(dc.get("gap_s"), 18.0) * 0.5:   # (T-368b: gap_s is per level: the shortest one)
		return
	fo.last_wave_at = now
	fo.allowed += clampi(count, 0, JetRules.wave_size(RoundManager.current_round, dc))


## Client pilot -> host: they shot a demon down. Paid only while their flight is live here, never more than the
## demons their waves brought, and one per DEMON_GAP_S.
func net_by_demon_kill(pid: int) -> void:
	var f: Variant = flights.get(pid, null)
	if not (f is JetFollower and is_instance_valid(f)):
		return
	var fo: JetFollower = f
	if fo.paid >= fo.allowed:
		return
	var now: float = Time.get_ticks_msec() / 1000.0
	if now < float(_paid_at.get(pid, -INF)) + DEMON_GAP_S:
		return
	_paid_at[pid] = now
	fo.paid += 1
	Economy.award(pid, int((GLData.table("jet").get("demons", {}) as Dictionary).get("scrip", 120)))


## UPDATE 27 (T-365): a hit on a target this machine only mirrors (JetTargets: info "remote") goes to the machine
## that owns it: a client asks the host (net_by_target_hit); the host, when its own copy is a mirror too (a client
## pilot's demons), passes it on to every client (net_target_hit) and the owner's machine applies it.
func send_target_hit(n: Node, amount: float, by_player: int, kind: StringName) -> void:
	if n == null or not is_instance_valid(n) or not n.is_inside_tree():
		return
	var path: String = String(get_parent().get_path_to(n))
	if Net.is_client():
		if Net.session != null:
			Net.session.request_call(self, &"net_by_target_hit", [path, amount, String(kind)])
	elif Net.is_host():
		Net.mirror(self, &"net_target_hit", [by_player, path, amount, String(kind)])


## Client -> host: player `pid` hit the target at `path` (under the map) for `amount` with `kind`. Applied only while
## they fly here, never above the largest single hit a jet weapon deals (jet_weapons.json net.max_hit).
func net_by_target_hit(pid: int, path: String, amount: float, kind: String) -> void:
	var n: Node = get_parent().get_node_or_null(NodePath(path))
	if not may_hit_targets(pid) and not falling_pilots_demon(n):   # T-376: anyone may shoot the demons off a falling pilot
		return
	if n == null or not n.is_in_group(JetTargets.GROUP) or not JetTargets.alive(n):
		return
	var cap: float = float((GLData.table("jet_weapons").get("net", {}) as Dictionary).get("max_hit", 4000.0))
	var amt: float = clampf(amount, 0.0, cap)
	if JetTargets.is_remote(n):
		Net.mirror(self, &"net_target_hit", [pid, path, amt, kind])
		return
	if JetTargets.apply_hit(n, amt, pid, StringName(kind)):
		Net.mirror(self, &"net_target_killed", [path])


## May player `pid` (a client) hit jet_targets through the host? While they fly, or (T-369) while they man the
## airfield's flak gun during the airship's fight (gunners: set by TotenvogelStation on the host).
func may_hit_targets(pid: int) -> bool:
	return in_air(pid) or is_gunner(pid)


## T-376: is `n` a demon round a pilot falling under a canopy (here: its FallDemons; a mirror: its pilot in the air)?
func falling_pilots_demon(n: Node) -> bool:
	var d: Nachtmahr = n as Nachtmahr
	return d != null and ((d.remote and in_air(d.owner_pid) and not is_flying(d.owner_pid)) or d.flight is FallDemons)


## T-369: is `pid` on the airfield's flak gun (host)?
func is_gunner(pid: int) -> bool:
	return gunners.has(pid) and is_instance_valid(gunners[pid])


func set_gunner(pid: int, station: Node) -> void:
	if station == null:
		gunners.erase(pid)
	else:
		gunners[pid] = station


## Host -> every client: a hit on the target at `path`; the machine whose copy is not a mirror applies it.
func net_target_hit(pid: int, path: String, amount: float, kind: String) -> void:
	var n: Node = get_parent().get_node_or_null(NodePath(path))
	if n == null or JetTargets.is_remote(n) or not JetTargets.alive(n):
		return
	JetTargets.apply_hit(n, amount, pid, StringName(kind))


## Host -> every client: the target at `path` was destroyed by a hit the host applied (a mirror shows its end).
func net_target_killed(path: String) -> void:
	var n: Node = get_parent().get_node_or_null(NodePath(path))
	if n != null and n.has_method(&"jet_target_killed"):
		n.call(&"jet_target_killed")


## UPDATE 27 (T-365): every peer sees a pilot's missiles and rockets. The shooter's machine flies them for real
## (JetMissiles: its bursts hurt, its blasts are mirrored by Explosion.detonate); every other machine flies a ghost of
## each (this map's ghost pool: the same launch, the same guidance on its own copy of the target, never hurting) until
## the shooter says it burst. A client's launch goes to the host (net_by_launch), which flies its ghost and passes it
## on (net_launch); a burst the same way (net_by_burst / net_burst).
var _ghosts: JetMissiles = null


func ghosts() -> JetMissiles:
	if _ghosts == null or not is_instance_valid(_ghosts):
		_ghosts = JetMissiles.new()
		_ghosts.name = "JetGhostMissiles"
		_ghosts.ghost = true
		get_parent().add_child(_ghosts)
	return _ghosts


func _target_path(target: Node) -> String:
	if target == null or not is_instance_valid(target) or not target.is_inside_tree():
		return ""
	return String(get_parent().get_path_to(target))


## The shooter's machine: projectile `id` (JetMissiles.MISSILE / ROCKET) left `from` at `v0`, guided to `target`.
func send_launch(id: int, kind: int, from: Vector3, v0: Vector3, target: Node, turn: float) -> void:
	var path: String = _target_path(target)
	if Net.is_client():
		if Net.session != null:
			Net.session.request_call(self, &"net_by_launch", [id, kind, from, v0, path, turn])
	elif Net.is_host():
		Net.mirror(self, &"net_launch", [Net.local_player_id(), id, kind, from, v0, path, turn])


func net_by_launch(pid: int, id: int, kind: int, from: Vector3, v0: Vector3, path: String, turn: float) -> void:
	if not is_flying(pid):
		return
	_ghost_launch(pid, id, kind, from, v0, path, turn)
	Net.mirror(self, &"net_launch", [pid, id, kind, from, v0, path, turn])


func net_launch(pid: int, id: int, kind: int, from: Vector3, v0: Vector3, path: String, turn: float) -> void:
	if pid == Net.local_player_id():
		return   # (its own: flown for real here)
	_ghost_launch(pid, id, kind, from, v0, path, turn)


func _ghost_launch(pid: int, id: int, kind: int, from: Vector3, v0: Vector3, path: String, turn: float) -> void:
	var g: JetMissiles = ghosts()
	if kind == JetMissiles.MISSILE:
		var t: Node = get_parent().get_node_or_null(NodePath(path)) if path != "" else null
		g.launch_missile(from, v0, t, turn, pid, id)
	else:
		g.launch_rocket(from, v0, pid, id)


## The shooter's machine: missile `id` burst at `at`.
func send_burst(id: int, at: Vector3) -> void:
	if Net.is_client():
		if Net.session != null:
			Net.session.request_call(self, &"net_by_burst", [id, at])
	elif Net.is_host():
		Net.mirror(self, &"net_burst", [Net.local_player_id(), id, at])


func net_by_burst(pid: int, id: int, at: Vector3) -> void:
	if _ghosts != null and is_instance_valid(_ghosts):
		_ghosts.end_id(pid, id)
	Net.mirror(self, &"net_burst", [pid, id, at])


func net_burst(pid: int, id: int, _at: Vector3) -> void:
	if pid != Net.local_player_id() and _ghosts != null and is_instance_valid(_ghosts):
		_ghosts.end_id(pid, id)


## UPDATE 27 (T-368): every peer sees the demons hunting a pilot (DemonMirror). The pilot's machine simulates them and
## sends a compact snapshot a few times a second (send_demon_snap); a client's goes to the host (net_by_demon_snap),
## which draws the mirrors itself and passes it on (net_demon_snap). The owner says when one is gone (send_demon_gone:
## shot down, or just no longer there). A hit on a mirror goes back through send_target_hit (T-365).
func send_demon_snap(snap: Array) -> void:
	if Net.is_client():
		if Net.session != null:
			Net.session.request_call(self, &"net_by_demon_snap", [snap])
	elif Net.is_host():
		Net.mirror(self, &"net_demon_snap", [Net.local_player_id(), snap])


func net_by_demon_snap(pid: int, snap: Array) -> void:
	if not in_air(pid) or snap.size() > 24:
		return
	DemonMirror.apply(get_parent(), pid, snap, GLData.table("jet").get("demons", {}), Time.get_ticks_msec() / 1000.0)
	Net.mirror(self, &"net_demon_snap", [pid, snap])


func net_demon_snap(pid: int, snap: Array) -> void:
	if pid == Net.local_player_id():
		return   # (its own demons: simulated here)
	DemonMirror.apply(get_parent(), pid, snap, GLData.table("jet").get("demons", {}), Time.get_ticks_msec() / 1000.0)


func send_demon_gone(nm: String, killed: bool) -> void:
	if Net.is_client():
		if Net.session != null:
			Net.session.request_call(self, &"net_by_demon_gone", [nm, killed])
	elif Net.is_host():
		Net.mirror(self, &"net_demon_gone", [Net.local_player_id(), nm, killed])


func net_by_demon_gone(pid: int, nm: String, killed: bool) -> void:
	if not in_air(pid) and not killed:
		return
	DemonMirror.gone(get_parent(), nm, killed)
	Net.mirror(self, &"net_demon_gone", [pid, nm, killed])


func net_demon_gone(pid: int, nm: String, killed: bool) -> void:
	if pid != Net.local_player_id():
		DemonMirror.gone(get_parent(), nm, killed)


func net_callable() -> Array:
	return ["net_by_start", "net_by_end", "net_by_wave", "net_by_demon_kill", "net_by_target_hit", "net_by_launch", "net_by_burst", "net_by_demon_snap", "net_by_demon_gone"]


static func player_by_id(tree: SceneTree, pid: int) -> Player:
	for n: Node in tree.get_nodes_in_group(&"players"):
		var p: Player = n as Player
		if p != null and p.player_id == pid:
			return p
	return null


## Another machine's view of a flight: the jet drawn following the pilot's mirrored body (its heading and pitch from
## the way it moves, its bank from how fast it turns), its engines heard.
class JetFollower extends Node3D:
	var pilot: Player = null
	var airframe: Node3D = null
	var allowed: int = 0                 # host: demons this flight's waves brought (net_by_wave)
	var paid: int = 0                    # host: demon kills paid for this flight
	var last_wave_at: float = -INF
	var _model: Node3D = null
	var _prev: Vector3 = Vector3.INF
	var _fwd: Vector3 = Vector3.FORWARD
	var _bank: float = 0.0
	var _cockpit: Vector3 = Vector3(0.0, 1.05, -1.4)
	var _snd: JetSound = null
	var _vel_est: Vector3 = Vector3.ZERO     # its own estimate of the jet's velocity (from the pilot's moves)

	func _ready() -> void:
		add_to_group(&"jet_flights")
		var fl: Dictionary = GLData.table("jet").get("flight", {})
		var c: Array = fl.get("cockpit", [0.0, 1.05, -1.4])
		_cockpit = Vector3(float(c[0]), float(c[1]), float(c[2]))
		_model = JetFlight.make_model(airframe)
		add_child(_model)
		_snd = JetSound.new(true)   # T-333: the engines and the pass-by from what this machine sees (no messages)
		add_child(_snd)

	## T-392: gone, its model (the smoke, the fire: particles) hidden first and freed two frames on (JetFlight.retire).
	func leave() -> void:
		if _model != null and is_instance_valid(_model):
			JetFlight.retire(_model, get_parent())
			_model = null
		queue_free()

	func _process(delta: float) -> void:
		if pilot == null or not is_instance_valid(pilot):
			leave()
			return
		var at: Vector3 = pilot.global_position
		if _prev.is_finite():
			var mv: Vector3 = at - _prev
			if delta > 0.0 and mv.length() < 60.0:   # (a teleport is not a speed)
				_vel_est = _vel_est.lerp(mv / delta, 1.0 - exp(-3.0 * delta))
			if mv.length() > 0.05:
				var nf: Vector3 = mv.normalized()
				var turn: float = _fwd.cross(nf).y / maxf(delta, 0.0001)
				_bank = lerpf(_bank, clampf(-turn * 0.6, -1.2, 1.2), 1.0 - exp(-4.0 * delta))
				_fwd = _fwd.slerp(nf, 1.0 - exp(-8.0 * delta)).normalized()
		_prev = at
		var b: Basis = Basis.looking_at(_fwd, Vector3.UP) if absf(_fwd.y) < 0.99 else Basis.IDENTITY
		b = b.rotated(-b.z, _bank)
		global_transform = Transform3D(b, at - b * _cockpit)
		if _snd != null:
			_snd.update_follower(_vel_est.length(), _vel_est, delta)
