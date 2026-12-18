extends RefCounted
## A walker uses each shaft as an Interactable. Climb layers are for the
## zombie traversal code, not for walking down a vertical path segment.
const Claim := preload("res://gravelight/world/bell_claim.gd")
const Bell := preload("res://gravelight/world/deep_bell.gd")
const Passage := preload("res://gravelight/world/deep_passage.gd")
const RESERVE := 500 # Don't spend the last ammunition money on optional gates.

var brain: BotBrain
var p: Player
var deep: Node
var jet: Ho229Airframe
var doors := {}
var parts := {}
var generator: AirfieldGenerator
var label := ""
var target: Interactable
var goal := Vector3.INF
var hold := 0.0
var reach := 1.9
var _claim := ""
var _last_entrance := ""
var _last_floor := -1


func _init(b: BotBrain, mine: Node) -> void:
	brain = b
	p = brain.player
	deep = mine
	var tree := p.get_tree()
	jet = tree.get_first_node_in_group(&"ho229") as Ho229Airframe
	generator = tree.get_first_node_in_group(&"airfield_generator") as AirfieldGenerator
	for part: Ho229Part in tree.get_nodes_in_group(&"ho229_parts"):
		parts[part.part_id] = part
	for door: BuyDoor in brain.loco_doors():
		doors[door.door_id] = door


static func floor_id(y: float) -> int:
	return 0 if y > -6.0 else (1 if y > -14.5 else (2 if y > -23.0 else 3))


## Pick up the Cantor's resupply before F6 leaves for the lower galleries.
## Use the usual reachable pickup and timeout, never award ammunition here.
func needs_bell_ammo(best: String) -> bool:
	if brain._powerup_key == null or p.carry != null or best in ["revive", "retreat", "cover", "order", "mark_order", "setpiece"]:
		return false
	if floor_id(p.global_position.y) != 1 or brain.perception.nearest_d < 4.0 or brain.actions.reviving():
		return false
	if not GameState.has_flag(&"deep_bell_chapel") or GameState.has_flag(&"deep_bell_sidings"):
		return false
	var drop: Dictionary = brain.squad.blackboard.powerups.get(brain._powerup_key, {})
	return drop.get("id", &"") == &"resupply" and p.global_position.distance_to(brain.powerup_pos()) < 14.0


func choose(best: String, now: float) -> bool:
	if brain.action != "crossroads":
		hold = 0.0
	if p.carry != null or best in ["revive", "retreat", "cover", "mark_order", "order", "setpiece"] or brain.actions.reviving():
		return false
	if brain.ee != null and (brain.ee.holding_now() or brain.ee.task.get("ordered",false)):
		return false
	var leader := brain.squad.leader_for(brain)
	var here := floor_id(p.global_position.y)
	if here != _last_floor:
		brain.forget_reach()
		brain.loco.stop()
		_last_floor = here
	if leader != null and leader != p:
		var trip := leader.carry as Passage
		var there := floor_id(trip.to_pos.y if trip != null else leader.global_position.y)
		if trip != null and trip.route in deep.surface_routes():
			_last_entrance = trip.route
		if here != there:
			return _change_floor(here, there)
		deep.followers.erase(p.player_id)
		if here != 0:
			return _guard_chapel(leader)
	# Stay to hear the threat arrive. Falling back to an idle surface post
	# here can carry the entire duel out of the bell chamber.
	if here > 0 and brain.is_player_bot and Bell.Guardian.current() == here - 1 and brain.perception.boss_near == null and brain.perception.nearest_d > 4.0:
		return _guard(p.global_position, "Listening for the guardian")
	if brain.order_id() != &"" or brain.perception.nearest_d < 5.0 or brain.perception.boss_near != null or brain.stand_fast():
		return false
	if best in ["reload", "resupply", "powerup"] or p.hp < p.max_hp * 0.6 or brain.perception.n10 >= 3:
		return false
	if brain.trainer != null and brain.trainer.escaping():
		return false
	if brain.is_player_bot and here != 0:
		return _mine(here)
	if here != 0 or jet == null or not jet.is_inside_tree() or BotFlak.urgent(brain):
		return false
	# When the ship is due, the ordinary shop planner reserves the fare
	# and chooses a reachable gun. Do not replace its walk with a wing
	# expedition or spend that fare on the descent before the siren.
	if brain.task.get("kind") == BotFlak.KIND:
		return false
	if best == "buy" and brain.economy.best(now).buy.get("kind") == BotFlak.KIND:
		return false
	var found := BuildablePart.parts_held(&"ho229")
	# Finish work in progress before beginning a fresh expedition. The
	# ordinary plan gets the survivor armed and powers the inn first.
	if found == 0 and not doors[&"door_airfield"].is_open:
		if best == "ee_task" or (brain.is_player_bot and not _equipped()):
			return false
	if jet.is_flyable():
		if brain.is_player_bot and Claim.owner() == 0:
			return _start_mine()
		return false
	# A human-led squad helps when its leader goes for the wing. Leave the
	# exit bomber and the choice to board either aircraft to the player.
	if not brain.squad.bot_led():
		if leader == null or leader.global_position.x > -12.0 or found == 0 or not doors[&"door_airfield"].is_open:
			return false
	elif not brain.is_player_bot and brain.squad.player_bot != null and brain.squad.player_bot.action != "crossroads":
		return false
	return _airfield(now)


func _equipped() -> bool:
	if not GameState.power_on:
		return false
	for w: WeaponInstance in p.weapons.slots:
		if w.weapon_class() != &"pistol" and w.mag + w.reserve > 0:
			return true
	return false


func _afford(price: int) -> bool:
	return Economy.can_afford(p.player_id, Economy.price_for(p.player_id, price) + RESERVE)


func _door(id: StringName) -> bool:
	var d := doors.get(id) as BuyDoor
	if d == null or not d.can_interact(p) or not _afford(d.cost):
		return false
	var stand := BotBrain._door_side(d, p.global_position)
	if id == &"door_gate":
		stand = d.global_position + Vector3.BACK * (1.1 if GameState.is_zone_open(&"GROUNDS") else -1.1)
	return _use(d, "Opening " + d.label, stand)


func _reserve(node: Node, now: float) -> bool:
	var key := "wing/" + str(node.name)
	var bb := brain.squad.blackboard
	if not bb.claim(key, p.player_id, "wing", now, now + 1.5):
		return false
	if key != _claim and _claim != "":
		bb.release(_claim, p.player_id)
	_claim = key
	return true


func _airfield(now: float) -> bool:
	if not GameState.is_zone_open(&"GROUNDS"):
		var exit := &"door_gate" if GameState.is_zone_open(&"YARD") else &"door_front"
		if not _afford(doors[&"door_airfield"].cost + doors[exit].cost):
			return false
		return _door(exit)
	var outside: bool = not doors[&"door_airfield"].is_open
	var hangar: bool = not doors[&"door_hangar2"].is_open
	var todo: Array[Interactable] = []
	for id: StringName in parts:
		var n: Ho229Part = parts[id]
		if not n.is_live() or (outside and id != &"ho_nose_gear"):
			continue
		if hangar and id == &"ho_engine_l":
			if generator != null and generator.can_interact(p):
				todo.append(generator)
			elif _afford(doors[&"door_hangar2"].cost):
				todo.append(doors[&"door_hangar2"])
		else:
			todo.append(n)
	todo.sort_custom(func(a: Interactable, b: Interactable) -> bool:
		return p.global_position.distance_squared_to(a.global_position) < p.global_position.distance_squared_to(b.global_position))
	for n: Interactable in todo:
		if not _reserve(n, now):
			continue
		if n == generator:
			return _use(n, "Cranking the field generator")
		if n is BuyDoor:
			return _door(n.door_id)
		return _use(n, "Collecting " + str(BuildablePart.NAMES.get(n.part_id, "Ho 229 part")))
	if outside:
		return _door(&"door_airfield")
	if jet.next_to_fit() != &"" and _reserve(jet, now):
		# Aiming straight at its origin walks into the solid fuselage. Work
		# from in front of the nose, at the edge of the cockpit use volume.
		return _use(jet, "Fitting the Ho 229  %d/5" % jet.fitted_count(), jet.to_global(Vector3(0, 0, -4.25)), 5.0)
	return false


func _start_mine() -> bool:
	if not doors[&"door_gate"].is_open and (not GameState.is_zone_open(&"YARD") or
			p.global_position.x < -5.0):
		return _door(&"door_gate")
	return _change_floor(0, 1)


func _change_floor(here: int, there: int) -> bool:
	# Only plan the immediately adjacent crossing. A player who takes two
	# lifts before the squad reaches the first must still be reachable.
	var upper := here if there > here else here - 1
	var route := "winze" if upper == 2 else "lift"
	if upper == 0:
		route = _last_entrance
		if route == "" or not deep.available(route):
			route = "well"
			var best := INF
			for k: String in deep.surface_routes():
				if not deep.available(k):
					continue
				var entry: Passage = deep.paths[k + ("_down" if here == 0 else "_up")]
				var d := entry.global_position.distance_squared_to(p.global_position)
				if d < best and (d < 1.0 or BotLocomotion.path_reaches(brain.open_path(p.global_position, entry.global_position), entry.global_position)):
					route = k
					best = d
			_last_entrance = route
	var shaft: Passage = deep.paths[route + ("_down" if there > here else "_up")]
	if not shaft.can_interact(p) or (not deep.available(route) and not _afford(shaft.price)):
		return false
	var stand := shaft.global_position
	var distance: float = deep.follow_range
	if route == "lift":
		# The solid cage starts in front of its centre. Walk to the actual
		# nav landing on this floor and use the lift within ordinary reach.
		var link: NavigationLink3D = deep.climbs[route]
		stand = link.to_global(link.end_position if shaft.down else link.start_position)
		var use_range := float(GLData.table("player").interact.range)
		distance = minf(use_range, stand.distance_to(shaft.global_position) + 0.45)
	return _use(shaft, ("Descending " if shaft.down else "Ascending ") + shaft.target, stand, distance)


func _mine(here: int) -> bool:
	if Claim.owner() != 0:
		return _change_floor(here, 0)
	# A rung bell only advances when its own guardian falls. Let the usual
	# combat actions handle it instead of holding Use at the altar.
	if Bell.Guardian.current() >= 0:
		return false
	var step := Bell.step()
	var next := 1 if step == 0 else (2 if step < 4 else 3)
	if next == 3 and here == 2 and not deep.available("winze"):
		var seal: Node = deep.walls["winze"]
		if not _afford(seal.row.price):
			return _guard(Vector3(18,-19,10), "Saving for the last shaft")
		return _use(seal.crate, "Opening the last shaft")
	if here != next:
		if here == 1 and next > here and not deep.available("lift") and not _afford(deep.paths.lift_down.price):
			return _guard(Vector3(2,-10,18), "Saving for the lift")
		return _change_floor(here, next)
	match step:
		0: return _use(deep.bells[0], "Ringing the Chapel bell")
		1: return _use(deep.get_node("deep_light"), "Restoring mine power")
		2: return _use(deep.bells[1], "Ringing the Sidings bell")
		3:
			# Gather echoes here, in sight of the east and west galleries.
			# A trainer lap on the surface cannot be reached on foot.
			return _guard(Vector3(18,-19,18), "Defending the Sidings  %d/5" % Bell.echoes())
		4: return _use(deep.bells[2], "Ringing the last bell")
		_: return _use(deep.bells[2], "Claiming Totenglocke")


func _guard_chapel(leader: Player) -> bool:
	if Bell.Guardian.current() >= 0 or brain.order_id() != &"" or leader.downed or brain.perception.nearest_d < 3.0:
		return false
	var altar: Node3D = deep.bells[0]
	if leader.global_position.distance_to(altar.global_position) > 6.0 or deep.errands.has(p.player_id):
		return false
	# Leave the bell, perk machine, central aisle and landing approaches clear.
	var posts := [Vector3(17.0,-10,8.2), Vector3(17.0,-10,11.8), Vector3(12.3,-10,9.2)]
	return _guard(posts[brain.index % posts.size()], "Covering the Chapel")


func _guard(at: Vector3, title: String) -> bool:
	goal = brain.snap(at)
	target = null
	label = title
	return true


func _use(n: Interactable, title: String, stand := Vector3.INF, distance := 1.9) -> bool:
	if not is_instance_valid(n) or not n.can_interact(p):
		return false
	if target != n:
		hold = 0.0
		target = n
	label = title
	reach = distance
	goal = stand if stand.is_finite() else brain.snap(n.global_position)
	return true


func run(dt: float) -> void:
	if target == null:
		brain.loco.move_to(goal, 0.65, 0.6)
		brain.aim.update(dt, true)
		return
	if not is_instance_valid(target) or not target.can_interact(p) or (target == jet and jet.next_to_fit() == &""):
		hold = 0.0
		brain.loco.stop()
		return
	if target is Passage and floor_id(p.global_position.y) != floor_id(target.global_position.y):
		brain.loco.stop()
		return
	var can_use := p.global_position.distance_to(target.global_position) <= reach
	if can_use and target == jet:
		can_use = p.global_position.distance_to(goal) < 1.25
	if not can_use:
		hold = 0.0
		brain.loco.move_to(goal, 0.93, 0.4)
		brain.aim.update(dt, true)
		return
	brain.loco.stop()
	brain.loco.look_at_dir(BotBrain.use_point(target) - p.head.global_position)
	hold += dt
	if hold >= target.hold_time(p):
		hold = 0.0
		p.use_interactable(target)
		if p.carry is Passage:
			deep.followers.erase(p.player_id)
