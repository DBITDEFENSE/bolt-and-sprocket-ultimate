extends GutTest
## Update 02 section 8 (T-053): Map 0's small-detail polish. The reactive pieces' rules: what a bullet hole
## persists on, the decor hit layer and the shot mask, glass breaking once, footprints only on open snow and in a
## capped ring, audio zones' round gates, the paper art, and that every sound key the pieces use exists.


func test_decor_layer_is_in_the_shot_mask_and_nothing_walks_on_it() -> void:
	assert_eq(DecorHit.LAYER, 1 << 9, "physics layer 10")
	assert_ne(WeaponHolder.MASK_SHOT & DecorHit.LAYER, 0, "the player's shot ray sees decor")
	assert_eq(Player.LAYER_PLAYER & DecorHit.LAYER, 0)
	var a: Area3D = DecorHit.make_area(Node3D.new(), Vector3.ZERO, 0.1)
	assert_eq(a.collision_layer, DecorHit.LAYER)
	assert_eq(a.collision_mask, 0, "a hit volume detects nothing")
	assert_false(a.monitoring)
	a.get_parent().free()


func test_holes_persist_only_on_plain_static_world() -> void:
	var holder: Node3D = Node3D.new()
	var wall: StaticBody3D = StaticBody3D.new()
	wall.collision_layer = 1
	holder.add_child(wall)
	assert_true(Effects.persists_on(wall), "plain geometry keeps its holes")
	wall.set_meta("decal_persist", false)
	assert_false(Effects.persists_on(wall), "tagged off (an invisible collider)")
	var door_body: StaticBody3D = StaticBody3D.new()
	door_body.collision_layer = 1 << 8
	holder.add_child(door_body)
	assert_false(Effects.persists_on(door_body), "a door's body rises away: no persistent holes")
	var scripted: Node3D = Node3D.new()
	scripted.set_script(load("res://gravelight/world/reactive/swing_door.gd"))
	var child: StaticBody3D = StaticBody3D.new()
	child.collision_layer = 1
	scripted.add_child(child)
	assert_false(Effects.persists_on(child), "a scripted gameplay node's body may move or vanish")
	assert_false(Effects.persists_on(null))
	holder.free()
	scripted.free()


func test_persistent_holes_are_capped_and_cleared() -> void:
	Effects.clear_marks()
	var holder: Node3D = Node3D.new()   # plain geometry's parent has no script (the test node does)
	add_child_autofree(holder)
	var body: StaticBody3D = StaticBody3D.new()
	body.collision_layer = 1
	holder.add_child(body)
	for i: int in Effects.HOLES_PER_SURFACE + 20:
		Effects.impact(Vector3(i * 0.1, 1, 0), Vector3.BACK, "wood", body)
	assert_eq(Effects.persistent_hole_count(), Effects.HOLES_PER_SURFACE, "a full kind reuses its oldest slot")
	Effects.clear_marks()
	assert_eq(Effects.persistent_hole_count(), 0)


func test_scorch_marks_pool() -> void:
	Effects.clear_marks()
	for i: int in Effects.SCORCHES + 3:
		Effects.scorch(Vector3(i, 0, 0), 3.0)
	assert_eq(Effects.scorch_count(), Effects.SCORCHES, "capped")
	Effects.clear_marks()
	assert_eq(Effects.scorch_count(), 0)


func test_glass_breaks_once() -> void:
	var ss: ShatterSet = ShatterSet.new()
	ss.items = [[Vector3(0, 1, 0), "bottle_green", 1.0], [Vector3(0.2, 1, 0), "stein", 0.94], [Vector3(0.4, 1, 0), "glass", 0.8]]
	add_child_autofree(ss)
	assert_eq(ss.broken_count(), 0)
	assert_true(ss.break_item(1, Vector3.FORWARD))
	assert_false(ss.break_item(1, Vector3.FORWARD), "already broken")
	assert_false(ss.break_item(9), "out of range")
	assert_eq(ss.broken_count(), 1)
	ss._on_explosion(ss.to_global(Vector3(0, 1.1, 0)), 0.4)   # reach 0.3 m: the bottle, not the glass 0.4 m off
	assert_eq(ss.broken_count(), 2, "a blast breaks what is in reach and no more")


func test_collapse_removes_only_the_targeted_stein_without_shatter_fx() -> void:
	var shelf := ShatterSet.new()
	shelf.items = [[Vector3(4, 1, 4), "stein", 1.0], [Vector3(4, -2, 4), "stein", 1.0]]
	add_child_autofree(shelf)
	assert_true(shelf.retire_item(0))
	assert_eq(shelf._areas[0].collision_layer, 0)
	assert_eq(shelf._areas[1].collision_layer, DecorHit.LAYER, "the cellar shares this mesh")
	assert_false(shelf.break_item(0), "a later blast cannot shatter an absent mug")
	assert_eq(shelf._sound_cd, 0.0)


func test_ruin_visuals_use_authored_materials_and_preserve_the_baked_blocks() -> void:
	const Ruins := preload("res://gravelight/world/rocket/inn_ruins.gd")
	var root := Node3D.new()
	add_child_autofree(root)
	Ruins.build(root)
	var scar := root.get_node("BurnScar")
	var bodies := scar.find_children("*", "StaticBody3D", false, false)
	assert_eq(bodies.size(), Ruins.BLOCKS.size())
	for i in bodies.size():
		var shape := bodies[i].get_child(0) as CollisionShape3D
		var box := shape.shape as BoxShape3D
		assert_eq(box.size, Ruins.BLOCKS[i][1])
		assert_eq(bodies[i].position - Vector3.UP * box.size.y * 0.5, Ruins.BLOCKS[i][0])
	var allowed := []
	for key: String in ["rock_floor", "rock_dark", "brick_cellar", "beam", "char", "roof", "ember"]:
		allowed.append(Mats.get_mat(key))
	for mesh: MeshInstance3D in scar.find_children("*", "MeshInstance3D", false, false):
		assert_true(allowed.has(mesh.material_override), "no fallback stones or white candle cores")
	assert_false(Ruins._clear(Ruins.HATCH, 0.1))
	assert_false(Ruins._clear(Ruins.CRATE_UP, 0.1))
	for i in 6:
		assert_false(Ruins._clear(Ruins.page_position(i), 0.1), "salvage is clear of loose timbers")


func test_debris_contacts_world_and_leaves_repairs_intact() -> void:
	var window := Barricade.new()
	add_child_autofree(window)
	window.position = Vector3(3, 0, 6)
	window.rotation.y = PI * 0.5
	window.build_greybox()
	assert_true(window.tear_board())
	var fx: ReactiveFx = ReactiveFx.get_for(window)
	var l: RigidBody3D = fx._debris[-2]
	var r: RigidBody3D = fx._debris[-1]
	assert_gt(l.global_position.x, 3.0)
	assert_lt(l.angular_velocity.y * r.angular_velocity.y, 0.0)
	assert_eq(l.collision_layer, 0)
	assert_eq(l.collision_mask, 1)
	window.fortify()
	assert_true(window._board_nodes.back().visible)
	for i: int in 13:
		fx.glass(Vector3.UP, Vector3.FORWARD, Color.WHITE, Color.TRANSPARENT, window)
	assert_eq(fx._debris.size(), ReactiveFx.MAX_DEBRIS)
	assert_true(l.is_queued_for_deletion())
	var shard: RigidBody3D = fx._debris.back()
	assert_true(shard.continuous_cd)
	assert_lt(shard.mass, l.mass)
	assert_gt(shard.physics_material_override.bounce, l.physics_material_override.bounce)
	fx._blast_debris(Vector3.ZERO, 2.0)


func test_loading_draws_include_both_halves_of_a_torn_plank() -> void:
	var room := Node3D.new()
	add_child_autofree(room)
	var fx := ReactiveFx.get_for(room)
	var warm: RenderWarm = autofree(RenderWarm.new())
	var window: Barricade = autofree(Barricade.new())
	var state := fx._scatter.state
	ReactiveFx.warm_planks(warm, window.plank_length())
	assert_eq(fx._scatter.state, state)
	assert_eq(warm.get_child_count(), 16)
	var prepared := {}
	for sample in warm.get_children():
		prepared[sample.mesh] = true
	for i in 2:
		fx.split_board(room, Transform3D.IDENTITY, window.plank_length(), i)
		for half in [-1, -2]:
			var fragment := fx._debris[half].get_child(1) as MeshInstance3D
			assert_true(prepared.has(fragment.mesh))


func test_broken_plank_lands_on_world_geometry() -> void:
	var room := Node3D.new()
	add_child_autofree(room)
	var floor_body := StaticBody3D.new()
	var collision := CollisionShape3D.new()
	var slab := BoxShape3D.new()
	slab.size = Vector3(30, 0.5, 30)
	collision.shape = slab
	collision.position.y = -0.25
	floor_body.add_child(collision)
	room.add_child(floor_body)
	var fx: ReactiveFx = ReactiveFx.get_for(room)
	fx.split_board(room, Transform3D(Basis.IDENTITY, Vector3.UP * 1.8), 1.85, 0)
	var piece: RigidBody3D = fx._debris.back()
	for i: int in 80:
		await get_tree().physics_frame
	assert_between(piece.global_position.y, 0.0, 0.52, "plank lands without tunnelling")
	assert_gt(piece.global_position.z, 0.3, "plank carries its launch momentum")


func test_footprints_only_on_open_snow() -> void:
	var fp: SnowFootprints = SnowFootprints.new()
	fp.areas = [AABB(Vector3(0, -1, 0), Vector3(10, 3, 10))] as Array[AABB]
	fp.holes = [AABB(Vector3(4, -2, 4), Vector3(2, 4, 2))] as Array[AABB]
	fp.max_prints = 8
	add_child_autofree(fp)
	assert_true(fp.on_snow(Vector3(1, 0, 1)))
	assert_false(fp.on_snow(Vector3(5, 0, 5)), "a hole (a light well)")
	assert_false(fp.on_snow(Vector3(20, 0, 1)), "outside every area")
	assert_false(fp.on_snow(Vector3(1, 3.8, 1)), "up on the porch roof")
	for k: int in 12:
		fp.step(7, Vector3(1 + k * 0.8, 0, 2), SnowFootprints.KIND_BOOT)
	assert_eq(fp.made, 11, "one print per stride after the first step")
	fp.step(7, Vector3(5, 0, 5), SnowFootprints.KIND_BOOT)
	var before: int = fp.made
	fp.step(7, Vector3(5.9, 0, 5), SnowFootprints.KIND_BOOT)
	assert_eq(fp.made, before, "no prints in a hole")


func test_tire_tracks_follow_wheel_spacing_and_stop_at_shaft_transfers() -> void:
	var fp := SnowFootprints.new()
	fp.areas = [AABB(Vector3(-10,-1,-10), Vector3(20,3,20))] as Array[AABB]
	add_child_autofree(fp)
	fp.tread(42, Vector3.ZERO)
	fp.tread(42, Vector3(0,0,1.3))
	assert_eq(fp.made, 3, "fill between scans at speed")
	fp.tread(42, Vector3(0,0,9.0))
	fp.tread(42, Vector3(0,-10,9))
	fp.tread(42, Vector3(0,0,8))
	assert_eq(fp.made, 3, "no streak on relocation or underground")
	assert_eq(SnowFootprints.atlas().get_width(), 256)


func test_audio_zone_round_gates() -> void:
	var z: AudioZone = AudioZone.new()
	z.max_round = 2
	assert_true(z.round_ok(1))
	assert_true(z.round_ok(2))
	assert_false(z.round_ok(3), "the horse is only heard early")
	z.min_round = 5
	z.max_round = 0
	assert_false(z.round_ok(4))
	assert_true(z.round_ok(40))
	z.free()


func test_sound_keys_exist() -> void:
	for k: String in ["fire_crackle", "wind_howl", "stable_creak", "horse_whinny", "glass_break", "door_creak", "lamp_knock"]:
		assert_true(AudioDirector.has_sound(k), "sound %s" % k)


func test_paper_art_builds() -> void:
	for k: String in PaperDecor.KINDS.keys():
		var t: ImageTexture = PaperDecor.texture(k)
		assert_not_null(t, k)
		assert_gt(t.get_width(), 16, k)


func test_calendar_starts_on_a_friday() -> void:
	# 1 December 1944 was a Friday; the calendar's grid puts day 1 in column 4 (Monday = 0)
	var d: Dictionary = Time.get_datetime_dict_from_datetime_string("1944-12-01T00:00:00", false)
	assert_eq(Time.get_datetime_dict_from_unix_time(Time.get_unix_time_from_datetime_dict(d)).weekday, 5, "Friday")
