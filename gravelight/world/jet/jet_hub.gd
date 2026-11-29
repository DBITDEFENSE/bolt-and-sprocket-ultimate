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

var flights: Dictionary = {}          # pid -> JetFlight (this machine's pilot) or JetFollower
var terrain: bool = false             # the map's open country is LandscapeTerrain without colliders (jet.json terrain_maps)
var _ready_at: Dictionary = {}        # airframe instance id -> Time.get_ticks_msec() when it may fly again
var _paid_at: Dictionary = {}


static func attach(map: Node) -> void:
	var t: Dictionary = GLData.table("jet")
	if not (t.get("maps", []) as Array).has(String(GameState.map_id)):
		return
	var h: JetHub = JetHub.new()
	h.name = "JetHub"
	h.terrain = (t.get("terrain_maps", []) as Array).has(String(GameState.map_id))
	map.add_child(h)


## The open country's height at (x, z) where it counts as ground (a terrain map with a hub), else -INF.
static func terrain_height(tree: SceneTree, x: float, z: float) -> float:
	var h: JetHub = find(tree)
	if h == null or not h.terrain:
		return -INF
	return LandscapeTerrain.height(x, z)


static func find(tree: SceneTree) -> JetHub:
	return tree.get_first_node_in_group(&"jet_hub") as JetHub if tree != null else null


func _ready() -> void:
	add_to_group(&"jet_hub")


## Seconds until the ground crew has `airframe` ready again (0: ready).
func ready_in(airframe: Node) -> float:
	if airframe == null:
		return 0.0
	var at: int = int(_ready_at.get(airframe.get_instance_id(), 0))
	return maxf(0.0, (at - Time.get_ticks_msec()) / 1000.0)


func set_turnaround(airframe: Node, seconds: float) -> void:
	if airframe != null:
		_ready_at[airframe.get_instance_id()] = Time.get_ticks_msec() + int(seconds * 1000.0)


func is_flying(pid: int) -> bool:
	return flights.has(pid) and is_instance_valid(flights[pid])


func any_flight() -> bool:
	for k: Variant in flights.keys():
		if is_instance_valid(flights[k]):
			return true
	return false


## The host's (or solo's) start of a flight.
func start(p: Player, airframe: Node3D) -> void:
	if p == null or airframe == null:
		return
	if Net.is_client():
		return   # (a client's use is the host's to run; it hears net_start)
	Net.mirror(self, &"net_start", [p.player_id, String(get_parent().get_path_to(airframe))])
	_start_here(p, airframe)


func net_start(pid: int, airframe_path: String) -> void:
	var af: Node3D = get_parent().get_node_or_null(NodePath(airframe_path)) as Node3D
	var p: Player = player_by_id(get_tree(), pid)
	if af != null and p != null:
		_start_here(p, af)


func _start_here(p: Player, airframe: Node3D) -> void:
	if is_flying(p.player_id):
		return
	if p.is_local and not p.is_bot:
		flights[p.player_id] = JetFlight.spawn_local(p, airframe, self)
	else:
		var f: JetFollower = JetFollower.new()
		f.pilot = p
		f.airframe = airframe
		get_parent().add_child(f)
		flights[p.player_id] = f
		airframe.visible = false


## The pilot's machine: its flight is over. `landed_xf` (on a landing) is where the jet stopped.
func local_ended(pid: int, airframe: Node3D, landed: bool, landed_xf: Transform3D) -> void:
	flights.erase(pid)
	if Net.is_client() and Net.session != null:
		Net.session.request_call(self, &"net_by_end", [landed, landed_xf])
		return
	_host_end(pid, airframe, landed, landed_xf)


func net_by_end(pid: int, landed: bool, landed_xf: Variant) -> void:
	var f: Variant = flights.get(pid, null)
	var af: Node3D = (f as JetFollower).airframe if f is JetFollower and is_instance_valid(f) else null
	_end_here(pid)
	_host_end(pid, af, landed, landed_xf as Transform3D if landed_xf is Transform3D else Transform3D())


func _host_end(pid: int, airframe: Node3D, landed: bool, landed_xf: Transform3D) -> void:
	if airframe != null:
		set_turnaround(airframe, float(GLData.table("jet").get("turnaround_s", 20.0)))
	Net.mirror(self, &"net_end", [pid, landed, landed_xf])


func net_end(pid: int, landed: bool, landed_xf: Transform3D) -> void:
	var f: Variant = flights.get(pid, null)
	if f is JetFollower and is_instance_valid(f):
		var af: Node3D = (f as JetFollower).airframe
		if af != null and is_instance_valid(af):
			af.visible = true
			if landed:
				af.global_transform = landed_xf
	_end_here(pid)


func _end_here(pid: int) -> void:
	var f: Variant = flights.get(pid, null)
	flights.erase(pid)
	if f is JetFollower and is_instance_valid(f):
		(f as JetFollower).queue_free()


## A client pilot shot a demon down: the host pays (one per DEMON_GAP_S per player).
func net_by_demon_kill(pid: int) -> void:
	var now: float = Time.get_ticks_msec() / 1000.0
	if now < float(_paid_at.get(pid, -INF)) + DEMON_GAP_S:
		return
	_paid_at[pid] = now
	Economy.award(pid, int((GLData.table("jet").get("demons", {}) as Dictionary).get("scrip", 120)))


func net_callable() -> Array:
	return ["net_by_end", "net_by_demon_kill"]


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
	var _model: Node3D = null
	var _prev: Vector3 = Vector3.INF
	var _fwd: Vector3 = Vector3.FORWARD
	var _bank: float = 0.0
	var _cockpit: Vector3 = Vector3(0.0, 1.05, -1.4)

	func _ready() -> void:
		var fl: Dictionary = GLData.table("jet").get("flight", {})
		var c: Array = fl.get("cockpit", [0.0, 1.05, -1.4])
		_cockpit = Vector3(float(c[0]), float(c[1]), float(c[2]))
		_model = JetFlight.make_model(airframe)
		add_child(_model)
		AudioDirector.make_loop_3d("kranich_engine_outside", self, 2.0)

	func _process(delta: float) -> void:
		if pilot == null or not is_instance_valid(pilot):
			queue_free()
			return
		var at: Vector3 = pilot.global_position
		if _prev.is_finite():
			var mv: Vector3 = at - _prev
			if mv.length() > 0.05:
				var nf: Vector3 = mv.normalized()
				var turn: float = _fwd.cross(nf).y / maxf(delta, 0.0001)
				_bank = lerpf(_bank, clampf(-turn * 0.6, -1.2, 1.2), 1.0 - exp(-4.0 * delta))
				_fwd = _fwd.slerp(nf, 1.0 - exp(-8.0 * delta)).normalized()
		_prev = at
		var b: Basis = Basis.looking_at(_fwd, Vector3.UP) if absf(_fwd.y) < 0.99 else Basis.IDENTITY
		b = b.rotated(-b.z, _bank)
		global_transform = Transform3D(b, at - b * _cockpit)
