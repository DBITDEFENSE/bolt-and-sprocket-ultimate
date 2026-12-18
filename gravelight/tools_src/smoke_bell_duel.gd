extends "res://gravelight/tools_src/smoke_u36_deep.gd"
## Launch a single altar without requiring an earlier 20 minute bot traversal.
@export var duel_index := 0
const FILM_DIR := "res://.smoke_logs/film/bell"
var _film_tick := 0
var _film_frames := 0
var _film_forward := Vector3.ZERO

func frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame

func run() -> void:
	var film := "--film" in OS.get_cmdline_user_args()
	if film:
		if DisplayServer.get_name() == "headless" or Engine.physics_ticks_per_second != 60 \
				or DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(FILM_DIR)) != OK:
			push_error("Bell footage needs rendering, 60 physics ticks/s and a writable capture directory.")
			get_tree().quit(1)
			return
		seed(39)
	ProfileSave.path = "user://_qa_duel_%d.json" % duel_index
	GLSettings.path = "user://_qa_duel_%d.cfg" % duel_index
	GameState.bot_count = 0
	Campaign.reset()
	map = (load(MAP) as PackedScene).instantiate()
	get_tree().root.add_child(map)
	get_tree().current_scene = map
	map.get_node("Gameplay/InnOpening").cancel()
	await frames(20)
	GameState.god_mode = true
	RoundManager.stop()
	deep = map.get_node("TheDeep")
	for zone in [&"GALLERIES",&"WORKINGS",&"BOTTOM"]:
		GameState.open_zone(zone)
	for i in duel_index:
		GameState.set_flag(Bell.Guardian.CLEARED[i])
	GameState.set_flag(&"deep_lit_once")
	if duel_index == 2:
		GameState.set_flag(&"deep_cache")
	var altar: Bell = deep.bells[duel_index]
	var p := map.player
	p.global_position = altar.global_position + (Vector3.BACK * 1.3 if duel_index == 2 else altar.global_basis.z * 1.15)
	p.velocity = Vector3.ZERO
	await frames(16)
	var id: String = Bell.Guardian.rules().bells[duel_index].id
	var base := map.director.living_count()
	altar.interact(p)
	if not is_instance_valid(altar.encounter):
		print("RESULT FAIL no guardian ", id)
		get_tree().quit(1)
		return
	var z: Zombie = altar.encounter.actor
	var c: Node = altar.encounter.combat
	check(map.director.living_count() == base+1 and Bell.Guardian.current() == duel_index,"one actor")
	check(not z.visible, "sound before reveal")
	check(not altar.can_interact(p), "locked until defeat")
	var gallery: Camera3D
	if DisplayServer.get_name() != "headless":
		gallery = Camera3D.new()
		map.add_child(gallery)
		gallery.fov = 68
		gallery.cull_mask &= ~WeaponHolder.VM_LAYER
		gallery.current = true
		if film:
			gallery.global_transform = p.camera.global_transform
			for overlay: CanvasLayer in get_tree().root.find_children("*", "CanvasLayer", true, false):
				overlay.hide()
	var states := {}
	var sampled := false
	var shots := {}
	var elapsed := 0
	for i in range(24 * Engine.physics_ticks_per_second):
		await get_tree().physics_frame
		elapsed += 1
		if not is_instance_valid(c) or not z.is_active():
			break
		if altar.encounter.intro_left > 0.0:
			continue
		states[c.state] = true
		if not sampled and c.weak_open():
			sampled = true
			check(c.weak_position().is_finite() and is_instance_valid(c.weak_hitbox()),"exposed target")
		if film:
			if _film_tick < 300:
				await _film(gallery, z, p)
		elif not shots.has(c.state) and c.state in [&"tell", &"open"] and DisplayServer.get_name() != "headless":
			shots[c.state] = true
			var center := z.global_position + Vector3.UP * (1.15 if duel_index > 0 else 1.0)
			var view := (p.global_position - z.global_position).slide(Vector3.UP).normalized()
			var distance := 0.0
			var eye := p.camera.global_position
			for turn in [0.0,0.55,-0.55,0.95,-0.95,1.4,-1.4]:
				var at := center + view.rotated(Vector3.UP,turn) * 3.7 + Vector3.UP * 0.32
				var q := PhysicsRayQueryParameters3D.create(center,at,1)
				var r := map.get_world_3d().direct_space_state.intersect_ray(q)
				if not r.is_empty():
					at = (r.position as Vector3).move_toward(center,0.28)
				if center.distance_to(at) > distance:
					distance = center.distance_to(at)
					eye = at
			gallery.global_position = eye
			gallery.look_at(center)
			gallery.reset_physics_interpolation()
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_jpg("res://.smoke_logs/%s_%s.jpg" % [id,c.state],0.92)
		if states.has(&"open") and states.has(&"strike") and (not film or _film_tick >= 300):
			break
	if film:
		check(_film_frames == 120, "recorded %d of 120 bell frames" % _film_frames)
	check(states.has(&"tell") and states.has(&"strike") and states.has(&"open") and sampled,"full attack with counterplay "+str(states))
	check(z.visible and z.has_node("BellPresence"),"guardian visible")
	for stage in [1,2]:
		z.hp = z.max_hp * (0.59 if stage == 1 else 0.26)
		z.take_damage(2.0,&"torso",&"mp40",1)
		await frames(15)
		check(c.phase == stage,"threshold "+str(stage))
	z.take_damage(z.max_hp * 20.0,&"torso",&"thompson",1)
	await frames(5)
	check(GameState.has_flag(Bell.Guardian.CLEARED[duel_index]),"credited death")
	check(Bell.Guardian.current() < 0 and not GameState.flags.has(Bell.Guardian.DUEL),"duel removed")
	check(p.weapons.find_weapon_base(&"totenglocke") == null,"claim separate")
	print("RESULT ",id," ", "PASS" if fails == 0 else "FAIL", " ticks ",elapsed)
	get_tree().quit(int(fails != 0))


## Move from a low establishing view into the exposed knot. The fight and
## state checks above run normally while the camera samples two ticks of five.
func _film(camera: Camera3D, z: Zombie, player: Player) -> void:
	var t := _film_tick / 299.0
	var u := smoothstep(0.0, 1.0, t)
	var towards := (player.global_position - z.global_position).slide(Vector3.UP).normalized()
	_film_forward = towards if _film_tick == 0 else _film_forward.lerp(towards, 0.085).normalized()
	var scale_y := 1.0 if duel_index == 0 else 1.2
	var target := z.global_position + Vector3.UP * scale_y * lerpf(1.03, 1.64, u)
	var arc := _film_forward.rotated(Vector3.UP, lerpf(-0.27, 0.19, t))
	var offset := arc * lerpf(3.05, 1.38, t) - Vector3.UP * lerpf(0.44, 0.07, u)
	var eye := target + offset
	var query := PhysicsRayQueryParameters3D.create(target, eye, 1)
	var hit := map.get_world_3d().direct_space_state.intersect_ray(query)
	if not hit.is_empty():
		eye = (hit.position as Vector3).move_toward(target, 0.16)
	camera.global_position = eye
	camera.look_at(target)
	camera.fov = lerpf(52.0, 41.0, u)
	camera.current = true
	camera.reset_physics_interpolation()
	if _film_tick % 5 in [0, 2]:
		await RenderingServer.frame_post_draw
		var frame := get_viewport().get_texture().get_image()
		if frame.get_size() == Vector2i(1280, 720) and frame.save_jpg(FILM_DIR + "/%04d.jpg" % _film_frames, 0.95) == OK:
			_film_frames += 1
	_film_tick += 1
