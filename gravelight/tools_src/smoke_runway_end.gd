extends Node


func _ready() -> void:
	ProfileSave.path = "user://_qa_runway.json"
	ProfileSave.profile = ProfileSave.new_profile()
	run.call_deferred()


func run() -> void:
	Campaign.reset()
	var map := (load("res://gravelight/maps/map00_crossroads/map00.tscn") as PackedScene).instantiate() as MapRoot
	map.auto_rounds = false
	get_tree().root.add_child(map)
	GameState.open_zone(&"GROUNDS")
	map.get_node("Gameplay/Door_Airfield").open()
	var p := map.player
	p.global_position = Vector3(-400, 0.05, 66)
	p.rotation.y = PI * 0.5
	for i: int in 30:
		await get_tree().physics_frame
	if DisplayServer.get_name() != "headless":
		p.global_position = Vector3(-463, 0.05, 66)
		p.set_look_pitch(-0.16)
		for i: int in 8:
			await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("res://.smoke_logs/runway.png")
	var nav := map.get_world_3d().navigation_map
	var space := map.get_world_3d().direct_space_state
	var extension := map.get_node("Landscape/WestApproach") as MeshInstance3D
	var ok := extension != null and extension.get_aabb().has_point(Vector3(-480, 0, 66))
	var gaps := 0
	var worst := 0.0
	var floors := {}
	for x: int in range(-465, -388):
		for z: int in range(54, 77):
			var at := Vector3(x, 0, z)
			var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(at + Vector3.UP * 2, at + Vector3.DOWN * 2, 1))
			if hit.is_empty() or absf(hit.position.y) > 0.1:
				gaps += 1
			else:
				floors[hit.collider.name] = true
			var path := NavigationServer3D.map_get_path(nav, p.global_position, at, true, map.director.nav_mask)
			worst = maxf(worst, INF if path.is_empty() else path[-1].distance_to(at))
	print("floor gaps ", gaps, " floors ", floors, " nav worst ", worst)
	var leaks := 0
	for i: int in range(287):
		var origin := Vector3(-464, 1.0, 5.25 + i * 0.25)
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(origin, origin + Vector3.LEFT * 6, Player.MASK_MOVE, [p.get_rid()]))
		if hit.is_empty():
			leaks += 1
		elif i % 40 == 0:
			print("wall ", hit.collider.name, " ", hit.position)
	print("boundary gaps ", leaks)
	for z: float in [58.0, 66.0, 74.0, 52.0, 27.0]:
		p.global_position = Vector3(-462, 0.05, z)
		p.velocity = Vector3.ZERO
		for i: int in 70:
			await get_tree().physics_frame
			p.move_and_collide(Vector3.LEFT * 0.12)
		print("STOP ", p.global_position)
		ok = ok and absf(p.global_position.x + 465.65) < 0.1 and absf(p.global_position.y) < 0.1
		for i: int in 30:
			await get_tree().physics_frame
			p.move_and_collide(Vector3.RIGHT * 0.12)
		print("RETURN ", p.global_position)
		ok = ok and p.global_position.x > -463 and absf(p.global_position.y) < 0.1
	ok = ok and gaps == 0 and leaks == 0 and worst < 1.5
	print("[runway] RESULT ", "PASS" if ok else "FAIL")
	get_tree().quit(0 if ok else 1)
