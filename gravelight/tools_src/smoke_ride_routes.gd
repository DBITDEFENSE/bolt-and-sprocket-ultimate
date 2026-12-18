extends Node
## Stage at the start of each lane, then drive with normal physics and rider input.
const Passage := preload("res://gravelight/world/deep_passage.gd")
const MAP := "res://gravelight/maps/map00_crossroads/map00.tscn"
# label, start, end (straight runs, including changes in elevation)
const LANES := [
	["yard", Vector3(18,0,52), Vector3(18,0,45)],
	["stable", Vector3(8,0,37.5), Vector3(8,0,31)],
	["front", Vector3(20,0,-3), Vector3(20,0,3)],
	["back", Vector3(20,0,14), Vector3(20,0,23)],
	["air road", Vector3(-16,0,30), Vector3(-48,0,30)],
	["runway", Vector3(-180,0,66), Vector3(-230,0,66)],
	["hangar 1", Vector3(-80,0,34), Vector3(-80,0,26)],
	["hangar 2", Vector3(-106,0,33), Vector3(-106,0,26.6)],
	["clearing", Vector3(55,0,40), Vector3(88,0,40)],
	["watch", Vector3(87.7,0,32), Vector3(87.7,0,28.3)],
	["launch control", Vector3(112,0,26), Vector3(116.85,0,26)],
	["dispatch", Vector3(-106,0,26.7), Vector3(-119,0,26.7)],
	["east gate", Vector3(40,0,-26), Vector3(40,0,-34)],
	["bell tower", Vector3(4.7,0,-52), Vector3(4.7,0,-46)],
	["cemetery", Vector3(15,0,-26), Vector3(15,0,-35)],
	["church", Vector3(15,0,-37), Vector3(15,0,-44)],
	["crypt", Vector3(11.8,0,-50.6), Vector3(20.8,-3.2,-50.6)],
	["tunnel", Vector3(21.7,-3.2,-40), Vector3(21.7,-3.2,2)],
	["old cellar", Vector3(-1.5,0,9.2), Vector3(-1.5,-3.2,16.5)],
	["cellar", Vector3(26,0,11.6), Vector3(26,-3.2,20)],
	["lager", Vector3(26,-3.2,29), Vector3(26,-3.2,33)],
	# DynamoStairs ends at x=37.45. Ride onto the lower floor and back up.
	["power", Vector3(31,-3.2,35.4), Vector3(38.4,-4.4,35.4)],
	["inn stairs", Vector3(1.7,0,14.65), Vector3(1.7,3.8,8)],
	["attic", Vector3(5,3.8,8.75), Vector3(14,7.1,8.75)],
	["loft", Vector3(24.3,0,24), Vector3(24.3,3.5,32)],
	["well drift", Vector3(10,-10,39), Vector3(10,-10,18)],
	["salt drift", Vector3(18,-10,-45), Vector3(18,-10,9)],
	["rail", Vector3(3,-19,18), Vector3(18,-19,18)],
	["cache", Vector3(18,-10,18), Vector3(26,-10,18)],
	["pump", Vector3(2,-19,18), Vector3(2,-19,10)],
	["switch house", Vector3(10,-19,18), Vector3(10,-19,10)],
	["survey", Vector3(18,-19,10), Vector3(26,-19,10)],
	["bottom", Vector3(24,-27,10), Vector3(28,-27,10)],
]
var fails := 0
var map: MapRoot
var p: Player
var deep: Node
var r
var visited := {}
var ducked := 0.0

func _ready() -> void:
	ProfileSave.path = "user://_qa_ride_routes.json"
	ProfileSave.profile = ProfileSave.new_profile()
	run.call_deferred()

func check(ok: bool, desc: String) -> void:
	if not ok:
		fails += 1
	print("[ride] ",r.name," ",desc," ", "PASS" if ok else "FAIL")

func frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame

func place(at: Vector3, yaw: float) -> void:
	r.input_override = Vector3.ZERO
	r.routes._relocate(at, yaw)
	r.routes.cooldown = 0
	await frames(3)

func lane(label: String, start: Vector3, end: Vector3, locked := false) -> void:
	var dir := (end - start) * Vector3(1,0,1)
	await place(start, atan2(-dir.x,-dir.z))
	var speed := 9.0 if dir.length() > 18 else 4.6
	dir = dir.normalized()
	var blocked := 0
	var furthest := 0.0
	var last: Vector3 = r.global_position
	var before: int = r.refusals
	var crashes: int = r.crashes if r is Motorcycle else 0
	r.input_override = Vector3(0,1,0)
	for i in 560:
		r.speed = speed
		if r is Horse:
			r.pace = 2
		await get_tree().physics_frame
		ducked = maxf(ducked, r.routes.duck)
		var now: Vector3 = r.global_position
		var zone := ZoneVolume.zone_at(get_tree(), now + Vector3.UP * 0.6)
		visited[zone] = true
		# Sliding back and forth on a solid obstacle is not forward progress.
		var progress := (now - start).dot(dir)
		blocked = blocked + 1 if progress < furthest + 0.01 else 0
		furthest = maxf(furthest, progress)
		last = now
		# Stop applying artificial throttle after the first closed-gate impact.
		if locked and r is Motorcycle and r.crashes > crashes:
			break
		if (end - now).dot(dir) < 0.05 or blocked >= 9:
			break
	var arrived := last.distance_to(end) < 0.75
	var collider := ""
	for i in r.get_slide_collision_count():
		var body: Object = r.get_slide_collision(i).get_collider()
		if body is Node:
			collider += str(body.name) + " "
	if r is Motorcycle and label == "inn stairs":
		check(r.crashes == crashes, "climbing the inn stairs causes no crash")
	if r is Motorcycle and (not r.seated() or r.crashes != crashes):
		print("[ride] ", label, " HP ", r.health, " crashes ", r.crashes, " seated ", r.seated(), " forced off ", r.forced_off)
	check((last.z > 48 if locked else arrived) and p.carry == r, "%s %s walls %s refused %d" % [label,last,collider,r.refusals-before])
	r.input_override = Vector3.ZERO

func hoists() -> void:
	check(r.routes.links.size() == 18, "all 18 ends present")
	for link: LadderClimb in r.routes.links:
		await place(link.global_position, 0)
		var here: Vector3 = r.global_position
		r.routes.net_by_hoist(999, String(link.name))
		check(here == r.global_position, "reject non-rider " + String(link.name))
		var before := Economy.get_scrip(p.player_id)
		var price := 0
		if not link._open() and link is Passage:
			price = Economy.price_for(p.player_id, link.price)
		if link.name == &"well_down":
			check(p.prompt_text.contains("Hoist"), "visible hoist prompt")
			r.input_override = null
			await frames(3)
			Input.action_press(&"interact")
			await frames(12)
			check(p.interact_progress > 0 and p.interact_progress < 1 and r.global_position.y > -1, "held key progress")
			await frames(40)
			Input.action_release(&"interact")
			await frames(2)
			r.input_override = Vector3.ZERO
		else:
			r.routes.try_hoist(p)
		await frames(12)
		check(before - Economy.get_scrip(p.player_id) == price, "correct price " + String(link.name))
		check(absf(r.global_position.y - link.to_pos.y) < 0.22 and r.is_on_floor() and p.carry == r and r.routes.can_stand(r.global_position), "%s %s -> %s" % [link.name, here, r.global_position])

func mount() -> void:
	p.global_position = r.global_position + Vector3.RIGHT * 1.1
	p.velocity = Vector3.ZERO
	r.input_override = Vector3.ZERO
	r.on_use(p)
	await frames(85)
	check(r.seated() and p.carry == r, "mount")

func run() -> void:
	Campaign.reset()
	GameState.bot_count = 0
	map = (load(MAP) as PackedScene).instantiate()
	get_tree().root.add_child(map)
	get_tree().current_scene = map
	await frames(22)
	GameState.god_mode = true
	GameState.phase = GameState.Phase.PLAYING
	GameState.input_blocked = false
	RoundManager.stop()
	map.get_node("Gameplay/InnOpening").cancel()
	p = map.player
	deep = map.get_node("TheDeep")
	Economy.grant_raw(1, 18000)
	var bike: Motorcycle = map.get_node("Motorcycles/Krad")
	var horse: Horse = map.get_node("Horses/YardHorse")
	r = bike
	check(map.has_node("Bridleway") and map.get_node("Bridleway").find_children("*","Label3D",true,false).size() == 20, "five double-sided road signs")
	GameState.open_zone(&"GROUNDS")
	await mount()
	await lane("closed gate",Vector3(18,0,52),Vector3(18,0,45),true)
	for door in get_tree().get_nodes_in_group(&"doors"):
		if door is BuyDoor:
			door.open()
	print("[ride] door zones ",GameState.open_zones.keys())
	await frames(100)
	# Place the other vehicle in the destination before paying. A blocked
	# landing cannot take Scrip, unlock the route or strand the rider.
	await place(Vector3(10,0,39.9),0)
	var funds := Economy.get_scrip(p.player_id)
	horse.routes._relocate(Vector3(10,-10,40.4),0)
	await frames(3)
	check(r.routes.try_hoist(p) and not GameState.has_flag(&"deep_well") and Economy.get_scrip(p.player_id) == funds and r.global_position.y > -0.3, "occupied landing denies before spending")
	horse.routes._relocate(horse.home_pos, horse.home_yaw)
	await place(Vector3(1.1,-3.2,10),0)
	check(not r.routes.try_hoist(p), "sealed arch")
	for key in deep.walls:
		GameState.set_flag(StringName("deep_" + key))
		deep.walls[key].unseal(false)
	await frames(15)
	var rescues := BoundsGuard.rescues_total
	for vehicle in [bike,horse]:
		r = vehicle
		if vehicle == horse:
			await mount()
		if not r.seated():
			break
		visited.clear()
		ducked = 0.0
		await hoists()
		check(GameState.has_flag(&"choir_awakened"), "choir ambush")
		check(GameState.has_flag(&"deep_well") and GameState.has_flag(&"deep_lift"), "paid shafts unlocked")
		var fp := map.get_node("SnowFootprints") as SnowFootprints
		var prints := fp.made
		for row in LANES:
			await lane(row[0],row[1],row[2])
		for row in LANES:
			if row[1].y != row[2].y:
				await lane(row[0] + " reverse", row[2], row[1])
		check(fp.made > prints, "tracks in the snow")
		if r is Horse:
			check(ducked > 0.15, "bow under lintels")
		for zone in r.zones:
			check(visited.has(StringName(zone)), "drove in " + zone)
		var bays := 0
		for centre: Vector3 in deep.gen.bays:
			for offset: Vector3 in [Vector3.ZERO, Vector3.LEFT, Vector3.RIGHT, Vector3.FORWARD, Vector3.BACK]:
				var at := centre + offset
				if r.routes.can_stand(at) and r.routes.clear_pad(at, p):
					bays += 1
					break
		check(bays == deep.gen.bays.size(), "safe footing in %s mine bays" % bays)
		print("[ride] zones ",visited.keys())
		check(not r.routes.can_stand(Vector3(999,0,999)), "perimeter")
		if vehicle == bike:
			await place(Vector3(10,-19,10),0)
			r.input_override = Vector3(1,0,0)
			await frames(42)
			check(absf(r.rotation.y)>0.6 and absf(r.speed)<0.2, "turn at walking pace")
			await place(Vector3(17,7.1,8.75),0)
			r.on_use(p)
			await frames(80)
			check(p.carry == null, "dismount upstairs")
			check(r.routes.marker != -1, "parking marker")
	if r == horse:
		await place(Vector3(13,7.1,8.75),0)
		GameState.set_flag(&"inn_destroyed")
		await frames(25)
		check(absf(horse.global_position.y)<0.2 and absf(bike.global_position.y)<0.2 and p.carry == horse, "ruins carry rider and parked ride")
		await place(Vector3(5.45,0,5.6),0)
		check(horse.routes.try_hoist(p), "hatch in ruins")
		await frames(10)
		check(horse.global_position.y < -3, "cellar after collapse")
		await lane("ruins",Vector3(12,0,1),Vector3(12,0,14))
	check(BoundsGuard.rescues_total == rescues, "no bounds rescues")
	print("[ride] RESULT ", "PASS" if fails == 0 else "FAIL %d" % fails)
	get_tree().quit(0 if fails == 0 else 1)
