class_name TotenvogelGondola
extends Node3D
## UPDATE 27 section 9 (T-369): the boarding (bosses/totenvogel.json "boarding"; never required to win). In the spine
## phase a body under a parachute coming down inside ring_m (and ring_h_m over) of the hatch on the spine is taken
## into the gondola: a small set built at `interior` (far outside the play space; the sky in its windows) with crew
## crew [min, max] risen at their stations and the Kapitan (kapitan_hp_rounds x the round's zombie health). Killing
## him takes gondola_fraction of the gondola's health off the ship, pays scrip and a free perk tier to the boarders
## and opens the floor hatch: Use it and the parachute brings you down over the field (exit_drop). `seconds` inside at
## most; when the ship starts its fall (or the visit ends) everyone inside is thrown clear under a parachute.
##
## Every peer builds the set (the same path: the encounter's child "Gondola"); the HOST decides who boards (a
## client's machine, which runs its own parachute, asks: net_by_board), raises the crew and the Kapitan (zombies:
## replicated as every zombie is) and ends it; the machine that simulates a body moves it in and out.

const R = preload("res://gravelight/enemies/totenvogel/totenvogel_rules.gd")

signal boarded(pid: int)
signal kapitan_down(pid: int)

var encounter: Node = null               # TotenvogelEncounter
var inside: Dictionary = {}              # pid -> seconds inside (every peer: the host's word)
var crew: Array = []                     # host: the cabin's zombies
var kapitan: Zombie = null               # host
var kapitan_dead: bool = false
var open: bool = false                   # the floor hatch (after the Kapitan)
var visits: int = 0                      # boardings this visit (tests)
var _t: float = 0.0
var _c: Dictionary = {}
var _bc: Dictionary = {}
var _ring: MeshInstance3D = null
var _set: Node3D = null
var _hatch: Node3D = null
var _nav: NavigationRegion3D = null
var _asked: Dictionary = {}              # pid -> time asked (this machine)
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()


func _ready() -> void:
	name = "Gondola"
	_c = R.cfg()
	_bc = R.sec("boarding", _c)
	add_to_group(&"play_space")
	add_to_group(&"totenvogel_gondola")
	_rng.seed = hash("totenvogel_gondola")
	_build_set()


func _ship() -> Node3D:
	var s: Variant = encounter.get(&"ship") if encounter != null and is_instance_valid(encounter) else null
	# (validity first: the ship freed after it landed is still in the encounter's field until it clears it, and `is`
	# on a freed instance is an error every frame)
	if s == null or not is_instance_valid(s):
		return null
	return s as Node3D


func interior() -> Vector3:
	return R.v3(_bc.get("interior", [3200.0, 1400.0, 3200.0]))


## BoundsGuard's question (group play_space): a body in the cabin is where it should be.
func play_space_has(p: Player) -> bool:
	return p != null and is_in_cabin(p.global_position)


func is_in_cabin(at: Vector3) -> bool:
	var cab: Vector3 = R.v3(_bc.get("cabin", [12.0, 3.2, 5.0]))
	var l: Vector3 = at - interior()
	return absf(l.x) <= cab.x * 0.5 + 1.0 and l.y >= -1.0 and l.y <= cab.y + 2.0 and absf(l.z) <= cab.z * 0.5 + 1.0


# ================================================================== the set (every peer)

func _build_set() -> void:
	_set = Node3D.new()
	_set.name = "Cabin"
	add_child(_set)
	_set.global_position = interior()
	var cab: Vector3 = R.v3(_bc.get("cabin", [12.0, 3.2, 5.0]))
	var body: StaticBody3D = StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	_set.add_child(body)
	var wood: StandardMaterial3D = Interactable.greybox_mat(Color(0.28, 0.22, 0.16))
	var metal: StandardMaterial3D = Interactable.greybox_mat(Color(0.2, 0.2, 0.21))
	var sky: StandardMaterial3D = Interactable.greybox_mat(Color(0.55, 0.62, 0.7), 1.2)
	var t: float = 0.2
	# floor, ceiling, the four walls (the long ones with a band of windows)
	_slab(body, Vector3(cab.x, t, cab.z), Vector3(0, -t * 0.5, 0), wood)
	_slab(body, Vector3(cab.x, t, cab.z), Vector3(0, cab.y + t * 0.5, 0), metal)
	_slab(body, Vector3(t, cab.y, cab.z), Vector3(-cab.x * 0.5 - t * 0.5, cab.y * 0.5, 0), metal)
	_slab(body, Vector3(t, cab.y, cab.z), Vector3(cab.x * 0.5 + t * 0.5, cab.y * 0.5, 0), metal)
	for sz: float in [-1.0, 1.0]:
		_slab(body, Vector3(cab.x, cab.y, t), Vector3(0, cab.y * 0.5, sz * (cab.z * 0.5 + t * 0.5)), metal)
		for i: int in 5:
			var w: MeshInstance3D = Interactable.add_box(_set, Vector3(1.3, 0.7, 0.05), Vector3(-cab.x * 0.4 + float(i) * cab.x * 0.2, cab.y * 0.62, sz * (cab.z * 0.5 - 0.03)), sky)
			w.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# the chart table, the wheel's pedestal, benches: cover
	Interactable.add_box(_set, Vector3(1.6, 0.9, 1.0), Vector3(-cab.x * 0.3, 0.45, 0), wood)
	Interactable.add_box(_set, Vector3(0.5, 1.1, 0.5), Vector3(cab.x * 0.4, 0.55, 0), metal)
	var lamp: OmniLight3D = OmniLight3D.new()
	lamp.light_color = Color(1.0, 0.8, 0.55)
	lamp.light_energy = 1.6
	lamp.omni_range = cab.x
	lamp.shadow_enabled = false
	lamp.position = Vector3(0, cab.y - 0.4, 0)
	_set.add_child(lamp)
	# the floor hatch (opens after the Kapitan): a net_local Interactable
	var h: GondolaHatch = GondolaHatch.new()
	h.gondola = self
	h.position = Vector3(cab.x * 0.3, 0.0, 0.0)
	_set.add_child(h)
	_hatch = h
	# the cabin's own walkable floor for the crew (layers the director's mask always has)
	_nav = NavigationRegion3D.new()
	var nm: NavigationMesh = NavigationMesh.new()
	var hx: float = cab.x * 0.5 - 0.5
	var hz: float = cab.z * 0.5 - 0.5
	nm.vertices = PackedVector3Array([Vector3(-hx, 0.0, -hz), Vector3(hx, 0.0, -hz), Vector3(hx, 0.0, hz), Vector3(-hx, 0.0, hz)])
	nm.add_polygon(PackedInt32Array([0, 1, 2, 3]))
	_nav.navigation_mesh = nm
	_nav.navigation_layers = 1
	_set.add_child(_nav)


func _slab(body: StaticBody3D, size: Vector3, pos: Vector3, mat: Material) -> void:
	var cs: CollisionShape3D = CollisionShape3D.new()
	var bs: BoxShape3D = BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	cs.position = pos
	body.add_child(cs)
	Interactable.add_box(_set, size, pos, mat)


## The hatch's ring on the spine (a marked circle; shown in the boarding phases).
func _ensure_ring(ship: Node3D) -> void:
	if _ring != null and is_instance_valid(_ring):
		return
	_ring = MeshInstance3D.new()
	var tm: TorusMesh = TorusMesh.new()
	tm.inner_radius = float(_bc.get("ring_m", 10.0)) - 0.5
	tm.outer_radius = float(_bc.get("ring_m", 10.0))
	tm.rings = 48
	tm.ring_segments = 6
	_ring.mesh = tm
	var m: StandardMaterial3D = StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(0.95, 0.75, 0.35)
	_ring.material_override = m
	_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ship.add_child(_ring)
	_ring.position = R.v3(_bc.get("hatch", [0.0, 13.9, -12.0])) + Vector3.UP * 0.25


# ================================================================== the clock

func _physics_process(delta: float) -> void:
	_t += delta
	var ship: Node3D = _ship()
	var phase: int = int(ship.get(&"phase")) if ship != null else 0
	var window: bool = ship != null and R.boarding_open(phase, _c) and not bool(ship.get(&"departing"))
	if ship != null:
		_ensure_ring(ship)
		_ring.visible = window
	if window:
		_catch(ship)
	for pid: Variant in inside.keys():
		inside[pid] = float(inside[pid]) + delta
	if not Net.is_authority():
		return
	# the host: the Kapitan, the time limit, the fall
	if not inside.is_empty():
		var over: bool = not window or _longest() >= float(_bc.get("seconds", 75.0))
		if kapitan != null and not kapitan_dead and (not is_instance_valid(kapitan) or not kapitan.is_active() or kapitan.state == Zombie.State.DEAD):
			_kapitan_died()
		if over:
			throw_clear()
	elif not crew.is_empty() and not window:
		_clear_crew()


func _longest() -> float:
	var m: float = 0.0
	for v: Variant in inside.values():
		m = maxf(m, float(v))
	return m


## This machine's bodies under a canopy inside the hatch's ring: aboard (the host decides).
func _catch(ship: Node3D) -> void:
	for n: Node in get_tree().get_nodes_in_group(&"play_space"):
		var chute: Parachute = n as Parachute
		if chute == null or chute.landed or chute.player == null or not is_instance_valid(chute.player):
			continue
		var p: Player = chute.player
		if not (p.is_local or (p.is_bot and Net.is_authority())) or inside.has(p.player_id):
			continue
		var local: Vector3 = ship.global_transform.affine_inverse() * chute.global_position
		if not R.in_hatch_ring(local, _c):
			continue
		if Net.is_authority():
			board(p.player_id)
		elif float(_asked.get(p.player_id, -10.0)) < _t - 1.0 and Net.session != null:
			_asked[p.player_id] = _t
			Net.session.request_call(self, &"net_by_board", [])


func net_callable() -> Array:
	return ["net_by_board", "net_by_left"]


## A client's body went out by the floor hatch (its own machine dropped it).
func net_by_left(pid: int) -> void:
	if Net.is_authority():
		inside.erase(pid)
		if Net.replicating():
			Net.mirror(self, &"net_left", [pid])


func net_by_board(pid: int) -> void:
	var ship: Node3D = _ship()
	if Net.is_authority() and ship != null and R.boarding_open(int(ship.get(&"phase")), _c):
		board(pid)


## Host: `pid` is aboard (the set fills with its crew the first time).
func board(pid: int) -> void:
	if not Net.is_authority() or inside.has(pid):
		return
	if crew.is_empty() and kapitan == null and not kapitan_dead:
		_raise_crew()
	visits += 1
	_apply_board(pid)
	if Net.replicating():
		Net.mirror(self, &"net_board", [pid])
	if encounter != null and encounter.has_method(&"say"):
		encounter.call(&"say", "OPR_TV_BOARD")


func net_board(pid: int) -> void:
	if not Net.is_authority():
		_apply_board(pid)


func _apply_board(pid: int) -> void:
	inside[pid] = 0.0
	var p: Player = _player(pid)
	if p != null and (p.is_local or (p.is_bot and Net.is_authority())):
		if p.carry is Parachute:
			var chute: Parachute = p.carry
			chute.landed = true
			p.end_carry(chute)
			chute.queue_free()
		var cab: Vector3 = R.v3(_bc.get("cabin", [12.0, 3.2, 5.0]))
		p.global_position = interior() + Vector3(-cab.x * 0.42, 0.1, 0.0)
		p.velocity = Vector3.ZERO
	boarded.emit(pid)


func _raise_crew() -> void:
	var dir: ZombieDirector = encounter.get(&"director") if encounter != null else null
	if dir == null:
		return
	var cab: Vector3 = R.v3(_bc.get("cabin", [12.0, 3.2, 5.0]))
	var cr: Array = _bc.get("crew", [6, 8])
	var n: int = R.roll_count(cr, _rng.randf(), 6)
	var kit: String = str((R.sec("attacks", _c).get("crew_drop", {}) as Dictionary).get("kit", "sq:airship_crew")).trim_prefix("sq:")
	for i: int in n + 1:
		var x: float = lerpf(-cab.x * 0.15, cab.x * 0.45, float(i) / float(maxi(1, n)))
		var zz: float = (cab.z * 0.3) * (1.0 if i % 2 == 0 else -1.0)
		var z: Zombie = dir.rise_at(interior() + Vector3(x, 0.05, zz), SoldierKits.tag_of(kit, 9000 + i, false), 0.8)
		if z == null:
			continue
		if i == n:
			z.max_hp *= float(_bc.get("kapitan_hp_rounds", 14.0))
			z.hp = z.max_hp
			z.set_meta(&"totenvogel_kapitan", true)
			z.scale = Vector3.ONE * 1.12
			kapitan = z
		else:
			crew.append(z)


func _kapitan_died() -> void:
	kapitan_dead = true
	var ship: Node3D = _ship()
	if ship != null and ship.has_method(&"boarding_blow"):
		ship.call(&"boarding_blow", float(_bc.get("gondola_fraction", 0.5)))
	for pid: Variant in inside.keys():
		var id: int = int(pid)
		var p: Player = _player(id)
		if p != null and p.is_bot:
			continue
		Economy.grant(id, int(_bc.get("scrip", 1500)))
		PerkManager.award_free(id, &"totenvogel_boarding", 0)
	open = true
	if Net.replicating():
		Net.mirror(self, &"net_open", [])
	if encounter != null and encounter.has_method(&"say"):
		encounter.call(&"say", "OPR_TV_KAPITAN")
	kapitan_down.emit(inside.keys()[0] if not inside.is_empty() else 0)


func net_open() -> void:
	open = true


## Every body inside goes out under a parachute over the field (the fall, the time limit, the visit's end).
func throw_clear() -> void:
	if Net.is_authority():
		_clear_crew()
		if Net.replicating():
			Net.mirror(self, &"net_throw_clear", [])
	_apply_throw()


func net_throw_clear() -> void:
	if not Net.is_authority():
		_apply_throw()


func _apply_throw() -> void:
	for pid: Variant in inside.keys():
		var p: Player = _player(int(pid))
		if p != null and (p.is_local or (p.is_bot and Net.is_authority())) and is_in_cabin(p.global_position):
			exit_drop(p)
	inside.clear()


## The body `p` leaves by the floor hatch: a parachute over the field (on the machine that simulates it).
func exit_drop(p: Player) -> void:
	inside.erase(p.player_id)
	var at: Vector3 = R.v3(_bc.get("exit_drop", [-150.0, 140.0, 20.0])) + Vector3(_rng.randf_range(-8, 8), 0.0, _rng.randf_range(-8, 8))
	var c: Parachute = Parachute.drop(p, at, Vector3.ZERO)
	c.home = Vector3(at.x, 0.0, at.z)
	if Net.is_authority():
		if Net.replicating():
			Net.mirror(self, &"net_left", [p.player_id])
	elif Net.session != null:
		Net.session.request_call(self, &"net_by_left", [])


func net_left(pid: int) -> void:
	inside.erase(pid)


func _clear_crew() -> void:
	for z: Variant in crew + ([kapitan] if kapitan != null else []):
		if is_instance_valid(z) and (z as Zombie).is_active() and (z as Zombie).state != Zombie.State.DEAD:
			(z as Zombie).take_damage(1.0e9, &"torso", &"totenvogel", 0, &"explosive")
	crew.clear()
	if kapitan != null and not kapitan_dead:
		kapitan = null


func _player(pid: int) -> Player:
	for n: Node in get_tree().get_nodes_in_group(&"players"):
		var p: Player = n as Player
		if p != null and p.player_id == pid:
			return p
	return null


## The floor hatch: after the Kapitan, Use drops you out over the field (on your own machine).
class GondolaHatch extends Interactable:
	var gondola: TotenvogelGondola = null

	func build_greybox() -> void:
		interact_size = Vector3(1.4, 1.0, 1.4)
		interact_offset = Vector3(0, 0.5, 0)
		Interactable.add_box(self, Vector3(1.2, 0.06, 1.2), Vector3(0, 0.03, 0), Interactable.greybox_mat(Color(0.35, 0.3, 0.22)))

	func get_prompt(_player: Player) -> String:
		if gondola == null or not gondola.open:
			return "The floor hatch is bolted (the Kapitan has the key)"
		return "Hold [%s] to jump" % Interactable.prompt_key(&"interact")

	func can_interact(_player: Player) -> bool:
		return gondola != null and gondola.open

	func hold_time(_player: Player) -> float:
		return 0.4

	func net_local() -> bool:
		return true

	func interact(player: Player) -> void:
		if gondola != null and gondola.open and player != null:
			gondola.exit_drop(player)
