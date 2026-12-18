extends Node
const Routes := preload("res://gravelight/world/rocket/strike_routes.gd")
var fails := 0

func _ready() -> void:
	run.call_deferred()

func expect(ok: bool, reason: String) -> void:
	if not ok:
		fails += 1
		print("[passage] FAIL ",reason)

func run() -> void:
	Campaign.reset()
	GameState.bot_count = 0
	for id: StringName in Routes.Chart.MAPS:
		var scene := "res://gravelight/maps/%s/%s.tscn" % [id, String(id).left(5)]
		var map: MapRoot = load(scene).instantiate()
		get_tree().root.add_child(map)
		get_tree().current_scene = map
		for i in 15:
			await get_tree().physics_frame
		GameState.god_mode = true
		RoundManager.stop()
		if map.has_node("Gameplay/Door_Airfield"):
			GameState.open_zone(&"GROUNDS")
			map.get_node("Gameplay/Door_Airfield").open(1)
		GLConsole.run("open_doors")
		for i in 10:
			await get_tree().physics_frame
		var layout: Dictionary = Routes.config().sites[id]
		for label: String in Routes.Chart.LANDMARKS[id]:
			var stop: Vector2 = Routes.Chart.LANDMARKS[id][label]
			var at := Vector3(stop.x,0,stop.y)
			if label == "INN":
				expect(Routes.district(id,at) == "", "preserve inn")
				continue
			expect(Routes.district(id,at) == label and layout.has(label),label)
			var row: Dictionary = layout[label]
			var a := Vector3(row.a[0],row.a[1],row.a[2])
			var b := Vector3(row.b[0],row.b[1],row.b[2])
			var node := "Strike_"+label.replace(" ","_")
			expect(not map.has_node(node),label+" absent before strike")
			if id == Routes.Chart.HOME:
				map.get_node("LaunchDesk")._record_impact(at,true)
			else:
				var key := "impact_"+String(id)
				GameState.flags[key+"_x"] = at.x
				GameState.flags[key+"_z"] = at.z
				preload("res://gravelight/world/rocket/launch_desk.gd").restore_site(map)
			expect(Routes.reveal(map,at).is_empty(),label+" replay idempotent")
			expect(map.has_node(node) and map.get_node(node).get_child_count() == 2,label+" exactly two hatches")
			if not map.has_node(node):
				continue
			var p := map.player
			var start: int = Economy.get_scrip(p.player_id)
			for point: Vector3 in [a,b]:
				var zone := ZoneVolume.zone_at(get_tree(),point)
				expect(zone != &"" and floor_at(map,point).is_finite(),label+" valid landing " + str(point))
				GameState.open_zone(zone)
			var entry := map.get_node(node+"/Entry")
			var back := map.get_node(node+"/Return")
			p.global_position = a + Vector3.UP * 0.05
			p.velocity = Vector3.ZERO
			for i in 3:
				await get_tree().physics_frame
			if p.has_meta(&"strike_passage_next_tick"):
				p.remove_meta(&"strike_passage_next_tick")
			entry.interact(p)
			expect(p.global_position.distance_to(b) < 0.2,label+" outgoing")
			var paid := Economy.get_scrip(p.player_id)
			expect(paid>start and GameState.has_flag(entry.salvage_flag()),label+" paid")
			back.interact(p)
			expect(p.global_position.distance_to(b) < 0.2,label+" cooldown")
			for i in 65:
				await get_tree().physics_frame
			back.interact(p)
			expect(p.global_position.distance_to(a)<0.2 and Economy.get_scrip(p.player_id)==paid,label+" return no second reward")
			print("[passage] ",label, " ", a, " ",b," awarded ",paid-start)
		get_tree().current_scene = self
		map.queue_free()
		for i in 5:
			await get_tree().physics_frame
	print("[passage] RESULT ", "PASS" if fails == 0 else "FAIL %d" % fails)
	get_tree().quit(int(fails>0))

static func floor_at(map: MapRoot, point: Vector3) -> Vector3:
	var space := map.get_world_3d().direct_space_state
	var ray := PhysicsRayQueryParameters3D.create(point + Vector3.UP * 0.65, point - Vector3.UP * 0.7, Zombie.LAYER_WORLD)
	var hit := space.intersect_ray(ray)
	if hit.is_empty() or hit.normal.y < 0.94:
		return Vector3.INF
	var feet: Vector3 = hit.position
	var nav := map.get_world_3d().navigation_map
	var near := NavigationServer3D.map_get_closest_point(nav, feet)
	if absf(near.y - feet.y) > 1.1 or Vector2(near.x-feet.x, near.z-feet.z).length() > 0.32:
		return Vector3.INF
	var q := PhysicsShapeQueryParameters3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.height = 1.96
	capsule.radius = 0.54
	q.shape = capsule
	q.transform = Transform3D(Basis.IDENTITY, feet + Vector3.UP * 1.05)
	q.collision_mask = Zombie.LAYER_WORLD | Zombie.LAYER_DOOR | Barricade.LAYER_BARRICADE
	if not space.intersect_shape(q, 1).is_empty():
		return Vector3.INF
	return feet
