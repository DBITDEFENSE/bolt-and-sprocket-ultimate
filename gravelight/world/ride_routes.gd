extends Node
## Crossroads' riding rules. Walkable stairs use normal character physics.
## Vertical trips use paired freight landings beside the existing climb links.
const Passage := preload("res://gravelight/world/deep_passage.gd")
const WORLD := 1 | (1 << 5) | (1 << 8) | (1 << 10)
# x, z, facing (degrees). Height always comes from the link's actual destination.
const PADS := {
	"ChoirFoot": Vector3(9.55, -43.1, 0),
	"ChoirHead": Vector3(12.25, -43.1, -90),
	"TowerLadder_Foot": Vector3(5.4, 43.55, 180),
	"TowerLadder_Top": Vector3(5.4, 41.5, 0),
	"TowerLadder_Upper": Vector3(6.8, 46.4, 90),
	"TowerLadder_Head": Vector3(6.7, 44.45, 0),
	"CellarHatch_Up": Vector3(5.45, 5.6, 90),
	"CellarHatch_Down": Vector3(6.6, 6.4, 180),
	"well_down": Vector3(10, 40.4, 0),
	"well_up": Vector3(10, 39.65, 0),
	"ossuary_down": Vector3(26, -46.8, 90),
	"ossuary_up": Vector3(27.65, -46.8, 90),
	"arch_down": Vector3(2.35, 10, -90),
	"arch_up": Vector3(2.85, 10, -90),
	"lift_down": Vector3(1.65, 19.8, -90),
	"lift_up": Vector3(1.65, 19.75, -90),
	"winze_down": Vector3(24.7, 10, 90),
	"winze_up": Vector3(24.7, 10, 90),
}

@onready var ride = get_parent()
var links: Array[LadderClimb] = []
var gates: Array[BuyDoor] = []
var gate_reach := 0.0
var road_zones: Array = []
var horse := false
var duck := 0.0
var grade := 0.0
var marker := -1
var marker_at := Vector3.INF
var check_in := 0.0
var cooldown := 0.0
var notice := ""
var notice_time := 0.0

func _ready() -> void:
	horse = ride.is_in_group(&"horses")
	ride.floor_max_angle = deg_to_rad(49)
	ride.floor_snap_length = 0.48
	GLBus.flag_changed.connect(_flag_changed)
	_collect.call_deferred()

func _collect() -> void:
	var map: Node = ride.get_parent().get_parent()
	if map is MapRoot and map.one_front:
		var drive: Dictionary = GLData.load_json("res://data/gravelight/front_road.json").drive
		road_zones = drive.zones
		gate_reach = drive.gate_reach_m
		gates.assign(map.get_node("FrontRoad").gates)
	for group: String in ["Ladders", "TheDeep"]:
		var root := map.get_node_or_null(group)
		if root != null:
			for child in root.get_children():
				if child is LadderClimb and PADS.has(String(child.name)):
					links.append(child)

func can_stand(at: Vector3) -> bool:
	if at.y < -27.5 or at.y > 12.5:
		return false
	var sample := at + Vector3.UP * 0.6
	var z := ZoneVolume.zone_at(get_tree(), sample)
	if z != &"":
		return (z in ride.zones or z in road_zones) and GameState.is_zone_open(z)
	# There are thin gaps between volumes at thresholds and stair lips.
	# Only bridge unassigned space. Doors, rails and the perimeter stay solid.
	for v: ZoneVolume in ZoneVolume.volumes(get_tree()):
		var d := sample - v.global_position
		if absf(d.x) <= v.size.x * 0.5 + 0.55 and absf(d.z) <= v.size.z * 0.5 + 0.55 \
				and d.y >= -1.3 and d.y <= v.size.y + 0.8:
			if (v.zone_id in ride.zones or v.zone_id in road_zones) and GameState.is_zone_open(v.zone_id):
				return true
	return false

## The sharp corner where a stair ramp meets a slab can trap both round bodies.
## Sweep the whole body up, forward and down. Only accept a small walkable rise.
func climb_lip(before: Vector3, motion: Vector3) -> void:
	if not ride.is_on_floor() or motion.length_squared() < 0.0001 or ride.get_floor_normal().y > 0.999:
		return
	if (ride.global_position - before).dot(motion) > motion.length_squared() * 0.32:
		return
	var t: Transform3D = ride.global_transform
	var lift := Vector3.UP * 0.28
	if ride.test_move(t, lift):
		return
	t.origin += lift
	var step := motion.limit_length(0.22)
	if ride.test_move(t, step):
		return
	t.origin += step
	var hit := KinematicCollision3D.new()
	if not ride.test_move(t, -lift, hit) or hit.get_normal().y < 0.7:
		return
	var dest := t.origin + hit.get_travel()
	if dest.y > ride.global_position.y + 0.003 and can_stand(dest):
		ride.global_position = dest
		ride.apply_floor_snap()

func _physics_process(delta: float) -> void:
	# Pitch the drawing, keeping the collision body upright. A slope's signed
	# grade changes continuously as the rider steers across a flight of steps.
	var slope := 0.0
	if ride.is_on_floor():
		var normal: Vector3 = ride.get_floor_normal()
		slope = atan2(normal.dot(ride.global_basis.z), normal.y)
	grade = move_toward(grade, clampf(slope, -0.66, 0.66), delta * 4.4)
	if horse and not ride.seated():
		ride.rig.head_low = move_toward(ride.rig.head_low, 0, delta * 2.0)
	cooldown = maxf(0, cooldown - delta)
	notice_time -= delta
	check_in -= delta
	if check_in > 0:
		return
	check_in = 0.45
	var ms := MapState.current()
	if ms == null or ms.data == null:
		return
	if ride.is_ridden():
		if marker != -1:
			ms.remove_marker(marker)
			marker = -1
		return
	var at: Vector3 = ride.global_position
	if marker == -1:
		marker = ms.add_marker({"pos":at, "label":"Horse" if horse else "Motorcycle",
			"kind":"note", "color":Color("ebc579"), "owner":0, "target":"any"})
		marker_at = at
	elif marker_at.distance_squared_to(at) > 0.25:
		ms.update_marker(marker, {"pos":at, "floor":ms.data.floor_at(at + Vector3.UP * 0.2)})
		marker_at = at

func nearest() -> LadderClimb:
	var best: LadderClimb
	var limit := 2.65 * 2.65
	for link in links:
		if not is_instance_valid(link) or not link.is_inside_tree():
			continue
		var d: Vector3 = link.global_position - ride.global_position
		if absf(d.y) > 0.85 or d.length_squared() > limit:
			continue
		best = link
		limit = d.length_squared()
	return best

func _allowed(link: LadderClimb) -> bool:
	# A player can open the west arch from the galleries before paying for
	# Old Cellar. Don't leave a vehicle frozen in a closed surface zone.
	if link.to_pos.y >= -5.0:
		var pad: Vector3 = PADS[String(link.name)]
		if not can_stand(Vector3(pad.x, link.to_pos.y, pad.y)):
			return false
	return link._open() or (link is Passage and link.down and link.price > 0 and link.deep.permitted(link.route))

func nearby_gate() -> BuyDoor:
	for gate in gates:
		if gate.is_open or gate.boss_locked:
			continue
		var at := gate.to_local(ride.global_position)
		if absf(at.y) < 1.0 and absf(at.x) <= gate.size.x * 0.5 and absf(at.z) <= gate_reach:
			return gate
	return null


func hud(p: Player, delta: float) -> void:
	p.interact_progress = 0.0
	# Keep the rider's eyes below a low lintel, including at speed.
	var eye: float = p.global_position.y + Player.EYE_STAND
	var lower := 0.0
	var space: PhysicsDirectSpaceState3D = ride.get_world_3d().direct_space_state
	for step: float in [0.0, 0.85]:
		var start: Vector3 = ride.global_position + Vector3.UP * 1.25 - ride.global_basis.z * step * signf(ride.speed)
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(start, start + Vector3.UP * 1.65, WORLD, [ride.get_rid()]))
		if not hit.is_empty():
			lower = maxf(lower, eye + 0.22 - hit.position.y)
	duck = move_toward(duck, minf(lower, 0.96), delta * (14.0 if lower > duck else 2.0))
	p.carry_head.y -= duck
	if horse:
		ride.rig.head_low = duck * 0.77
	# A small settling dip on arrival, with the same time base on each peer.
	if cooldown > 0:
		p.carry_head.y -= 0.105 * p.camera_motion_scale() * sin(PI * cooldown / 0.65)
	if absf(ride.speed) >= 1.25:
		return
	var gate := nearby_gate()
	if gate != null:
		p.prompt_text = gate.get_prompt(p) + "    [%s] Dismount" % Interactable.prompt_key(&"jump")
		p.interact_progress = clampf(ride._hold_t / float(ride._r.get("hold_s", 0.4)), 0, 1)
		return
	var link := nearest()
	if notice_time > 0:
		p.prompt_text = notice
	elif link != null:
		if _allowed(link):
			p.interact_progress = clampf(ride._hold_t / float(ride._r.get("hold_s", 0.4)), 0, 1)
			var cost := "" if link._open() else " / " + link.price_str(p, link.price)
			p.prompt_text = "Hold [%s]  Hoist %s via %s%s    [%s] Dismount" % [
				Interactable.prompt_key(&"interact"), "down" if link.down else "up", link.target, cost, Interactable.prompt_key(&"jump")]
		else:
			var reason := "Open the destination first" if link._open() else link.get_prompt(p)
			p.prompt_text = reason + "    [%s] Dismount" % Interactable.prompt_key(&"jump")

func try_hoist(p: Player) -> bool:
	if absf(ride.speed) >= 1.25:
		return false
	var gate := nearby_gate()
	if gate != null:
		if Net.is_client():
			Net.session.request_call(self, &"net_by_gate", [String(gate.door_id)])
		else:
			net_by_gate(p.player_id, String(gate.door_id))
		return true
	var link := nearest()
	if link == null or not _allowed(link):
		return false
	if Net.is_client():
		Net.session.request_call(self, &"net_by_hoist", [String(link.name)])
	else:
		net_by_hoist(p.player_id, String(link.name))
	return true

func net_callable() -> Array:
	return ["net_by_hoist", "net_by_gate"]


func net_by_gate(pid: int, key: String) -> void:
	if not Net.is_authority() or GameState.phase != GameState.Phase.PLAYING or not ride.seated() or absf(ride.speed) >= 1.25:
		return
	var p: Player = ride.rider
	var gate := nearby_gate()
	if not is_instance_valid(p) or p.player_id != pid or not p.is_alive() or p.downed or p.spectating:
		return
	if gate != null and String(gate.door_id) == key and gate.can_interact(p):
		gate.interact(p)

func net_by_hoist(pid: int, key: String) -> void:
	if not Net.is_authority() or GameState.phase != GameState.Phase.PLAYING or cooldown > 0 or not ride.seated() or absf(ride.speed) >= 1.25:
		return
	var p: Player = ride.rider
	if p == null or p.player_id != pid or not p.is_alive() or p.spectating or p.has_status(&"knockdown"):
		return
	var link := nearest()
	if link == null or String(link.name) != key or not _allowed(link):
		return
	var pad: Vector3 = PADS[key]
	var at := Vector3(pad.x, link.to_pos.y, pad.y)
	# Some tower platforms only have room for the wheelbase crosswise.
	# Keep the centre fixed so an occupied landing still blocks the lift.
	var yaw := deg_to_rad(pad.z)
	if ride is Motorcycle:
		for turn: float in [0.0, PI / 2.0, PI / 4.0, -PI / 4.0]:
			var facing := deg_to_rad(pad.z) + turn
			if ride.frame_clear(at, facing):
				yaw = facing
				break
	if not clear_pad(at, p) or (ride is Motorcycle and not ride.frame_clear(at, yaw)):
		_status("Hoist landing blocked")
		Net.mirror(self, &"_status", ["Hoist landing blocked"])
		return
	if link is Passage:
		if not link._open():
			var flag := StringName("deep_" + link.route)
			if not link.try_purchase(p, flag, link.price):
				return
			GameState.set_flag(flag)
		link.deep.trip(link, p)
	_land(at, yaw)
	Net.mirror(self, &"_land", [at, yaw])
	# A remote player's replicated feet may still be at the foot of the
	# ladder. Use the validated landing for the host's one-time ambush.
	if key == "ChoirFoot":
		var loft := ride.get_parent().get_parent().get_node_or_null("ChoirLoft") as Node
		if loft != null:
			loft.arrived(p, at)

func clear_pad(at: Vector3, p: Player) -> bool:
	var space: PhysicsDirectSpaceState3D = ride.get_world_3d().direct_space_state
	var omit: Array[RID] = [ride.get_rid(), p.get_rid()]
	var floor_hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(
		at + Vector3.UP * 0.18, at - Vector3.UP * 0.25, 1, omit))
	if floor_hit.is_empty() or floor_hit.normal.y < 0.7:
		return false
	var q := PhysicsShapeQueryParameters3D.new()
	var shape := CapsuleShape3D.new()
	shape.radius = 0.45
	shape.height = 1.77
	q.shape = shape
	q.collision_mask = WORLD | 2
	q.exclude = omit
	q.transform = Transform3D(Basis.IDENTITY, at + Vector3.UP * 0.98)
	return space.intersect_shape(q, 1).is_empty()

func _status(msg: String) -> void:
	notice = msg
	notice_time = 1.2

func _land(at: Vector3, yaw: float) -> void:
	cooldown = 0.65
	AudioDirector.play_3d("ore_cart_rumble", at)
	_relocate(at, yaw)

func _relocate(at: Vector3, yaw: float) -> void:
	grade = 0.0
	ride.velocity = Vector3.ZERO
	ride.speed = 0.0
	ride.steer = 0.0
	if horse:
		ride.pace = 0.0
	ride.global_position = at + Vector3.UP * 0.025
	ride.rotation.y = yaw
	ride._prev_pos = ride.global_position
	ride._last_ok = ride.global_position
	ride._prev_yaw = yaw
	ride._puppet_yaw = yaw
	ride.reset_physics_interpolation()
	if ride.seated() and is_instance_valid(ride.rider) and ride.rider.is_local:
		ride.rider.rotation.y = yaw
		ride.rider.global_position = ride.seat_feet()
		ride.rider.reset_physics_interpolation()

func _flag_changed(key: StringName, value: Variant) -> void:
	if key != &"inn_destroyed" or not value:
		return
	var at: Vector3 = ride.global_position
	if Rect2(0, 0, 24, 16).has_point(Vector2(at.x, at.z)) and at.y >= -0.2:
		_relocate(Vector3(7.5 if horse else 17.0, 0, 8.6), 0)
		if ride.is_ridden() and not ride.seated():
			# Interrupt a half-complete mount/dismount so its animation cannot
			# finish by placing the player back on the vanished upper floor.
			ride._force_off()

# A parked horse waits for you on the other side of a hoist. Keep its familiar walk
# home on the original outdoor navmesh, where it can actually reach the rail.
func home_range() -> bool:
	return absf(ride.global_position.y) < 0.5 and ZoneVolume.zone_at(get_tree(), ride.global_position + Vector3.UP) in [&"YARD", &"GROUNDS"]

# Outside the lane, a two-sided timber milestone with a snow cap, iron straps
# and enamel route plates. Batch the geometry once, without extra physics bodies.
static func dress_roads(map: Node3D) -> void:
	var root := Props.group(map, "Bridleway", Vector3.ZERO)
	var ink := Color("ffebbb")
	for row: Array in [
		[Vector3(-25, 0, 27.45), -90, "AIRFIELD", "HANGARS   01 / 02", "INN", "YARD   /   WELL"],
		[Vector3(65, 0, 42.55), 90, "CLEARING", "LAUNCH CONTROL", "INN", "YARD   /   WELL"],
		[Vector3(17.65, 0, -27.1), 180, "CHURCH", "CHOIR   /   CRYPT", "INN", "STABLES"],
		[Vector3(21.5, 0, 51.7), 180, "YARD", "WELL   /   MINES", "SOUTH ROAD", "CROSSROADS"],
		[Vector3(-91.8, 0, 32.75), -90, "HANGAR  02", "EVAC   /   DISPATCH", "HANGAR  01", "CREW   /   INN"],
	]:
		var post := Props.group(root, "RoadPost", row[0], row[1])
		Props.obox(post, Vector3(0, 1.09, 0), Vector3(0.15, 2.18, 0.16), "beam")
		Props.obox(post, Vector3(0, 0.18, 0), Vector3(0.22, 0.36, 0.22), "iron")
		for y: float in [0.42, 0.58, 0.74]:
			Props.obox(post, Vector3(0, y, 0), Vector3(0.159, 0.064, 0.169), "yellow_paint")
		for y: float in [1.15, 2.1]:
			Props.obox(post, Vector3(0, y, 0), Vector3(0.182, 0.07, 0.192), "iron")
		for side in [0, 1]:
			var face := Props.group(post, "Face", Vector3.ZERO, 180 * side)
			Props.obox(face, Vector3(0, 1.79, -0.115), Vector3(1.86, 0.36, 0.071), "beam")
			Props.obox(face, Vector3(0, 1.78, -0.157), Vector3(1.79, 0.285, 0.017), "iron")
			Props.obox(face, Vector3(0, 1.435, -0.115), Vector3(1.86, 0.26, 0.071), "beam")
			Props.obox(face, Vector3(0, 1.99, -0.116), Vector3(1.89, 0.048, 0.108), "snow")
			for x: float in [-0.83, 0.83]:
				for y: float in [1.78, 1.435]:
					Props.cyl(face, Vector3(x, y, -0.17), 0.024, 0.023, "brass", Vector3(90,0,0))
			Props.stencil(face, Vector3(0, 1.78, -0.17), 0, row[2+side*2], 46, ink, 0.0047)
			Props.stencil(face, Vector3(0, 1.435, -0.15), 0, row[3+side*2], 35, ink, 0.0042)
	Props.bake(root)
