extends Node
## godot --headless --audio-driver Dummy --fixed-fps 60 --path . res://gravelight/tools_src/smoke_rail_cart.tscn
## For the three review frames omit --headless and append -- --cart-shots.
const Cart := preload("res://gravelight/world/rail_cart.gd")
var _p: Player
var _cart: Cart
var _failed := 0
var _shots := false


func _ready() -> void:
	ProfileSave.path = "user://_qa_rail_profile.json"
	ProfileSave.profile = ProfileSave.new_profile()
	GLSettings.path = "user://_qa_rail_settings.cfg"
	GLSettings.values["bot_local_ai"] = false
	GLSettings.values["subtitles"] = false
	Campaign.reset()
	GameState.bot_count = 0
	_shots = DisplayServer.get_name() != "headless" and "--cart-shots" in OS.get_cmdline_user_args()
	if _shots:
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://.smoke_logs"))
	_run.call_deferred()


func _check(ok: bool, message: String) -> void:
	if not ok:
		_failed += 1
	print("[rail] %s %s" % ["PASS" if ok else "FAIL", message])


func _wait(seconds: float) -> void:
	for i: int in roundi(seconds * Engine.physics_ticks_per_second):
		await get_tree().physics_frame


func _approach(side: int) -> void:
	_p.global_position = Cart.STOPS[side] + Vector3(0, 0.04, -2.12)
	_p.rotation.y = PI
	_p.set_look_pitch(-0.15)
	_p.velocity = Vector3.ZERO
	_p.reset_physics_interpolation()
	await _wait(0.15)


func _shot(label: String) -> void:
	await RenderingServer.frame_post_draw
	var path := "res://.smoke_logs/cart_" + label + ".png"
	_check(get_tree().root.get_texture().get_image().save_png(path) == OK, "saved " + path)


func _station(side: int) -> void:
	if not _shots:
		return
	_p.weapons.hide()
	var cam := Camera3D.new()
	cam.fov = 40.0
	cam.cull_mask = _p.camera.cull_mask
	get_tree().current_scene.add_child(cam)
	var s := 1.0 if side == 0 else -1.0
	cam.global_position = Cart.STOPS[side] + Vector3(s * 1.55, 1.53, -3.52)
	cam.look_at(Cart.STOPS[side] + Vector3(-s * 0.7, 0.94, -0.4))
	cam.make_current()
	await _wait(0.24)
	await _shot("west" if side == 0 else "east")
	_p.camera.make_current()
	_p.weapons.show()
	cam.queue_free()


func _check_sweep() -> void:
	# Rail tops are 85 mm high. Sweep the tub and standing passenger together.
	var space := _cart.get_world_3d().direct_space_state
	var q := PhysicsShapeQueryParameters3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(2.22, 2.1, 1.34)
	q.shape = box
	q.transform = Transform3D(Basis.IDENTITY, Cart.STOPS[0] + Vector3.UP * 1.16)
	q.collision_mask = 1 | (1 << 8)
	q.exclude = [_cart.car.get_rid()]
	var clear := space.intersect_shape(q, 1).is_empty()
	q.motion = Cart.STOPS[1] - Cart.STOPS[0]
	_check(clear and space.cast_motion(q)[0] >= 1.0, "clear standing passenger and carriage sweep over 161 m")


func _run() -> void:
	var map := (load("res://gravelight/maps/map00_crossroads/map00.tscn") as PackedScene).instantiate() as MapRoot
	map.auto_rounds = false
	map.intro_text = ""
	get_tree().root.add_child(map)
	get_tree().current_scene = map
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	GameState.god_mode = true
	GameState.open_zone(&"GALLERIES")
	await _wait(1.3)
	map.get_node("Gameplay/InnOpening").cancel()
	_p = map.player
	_p.set_smooth_view(false)
	_p.set_process_unhandled_input(false)
	if _shots:
		GameState.set_flag(&"deep_light")
		for layer: CanvasLayer in get_tree().root.find_children("*", "CanvasLayer", true, false):
			if not layer is LookPost:
				layer.hide()
	_cart = get_tree().get_first_node_in_group(&"rail_carts") as Cart
	_check(_cart != null, "Crossroads ore shuttle installed")
	if _cart != null:
		await _exercise()
	print("[rail] RESULT %s (%d failed)" % ["PASS" if not _failed else "FAIL", _failed])
	get_tree().quit(0 if _failed == 0 else 1)


func _exercise() -> void:
	var west := _cart.get_node("West") as Interactable
	var east := _cart.get_node("East") as Interactable
	var pid := _p.player_id
	_check(_cart.fare == 250 and _cart.ride_s == 9.0 and _cart.cooldown_s == 20.0, "configured fare, travel and cooldown")
	await _approach(0)
	_check_sweep()
	var art := _cart._art
	var ties := _cart.get_node("Track/Sleepers") as MultiMeshInstance3D
	_check(ties != null and ties.multimesh.instance_count == 220 and ties.is_visible_in_tree(), "continuous sleeper bed visible")
	_check(art._lenses.size() == 2 and art._lenses[0].material_override == Mats.get_mat("lamp_green")
		and art._lenses[1].material_override == Mats.get_mat("lamp_amber"), "green and amber station signals")
	await _station(0)
	_check(_p._probe_interactable() == west and west.get_prompt(_p).contains("250"), "west terminal targeted with fare")
	Economy.grant_raw(pid, -Economy.get_scrip(pid))
	_p.use_interactable(west)
	_check(not _cart.moving and _p.carry == null, "no ride without funds")
	Economy.grant_raw(pid, 1000)
	_p.use_interactable(east)
	_check(not _cart.moving, "distant call rejected")
	_p.use_interactable(west)
	_p.use_interactable(west)
	_check(_p.carry == _cart and Economy.get_scrip(pid) == 750, "one paid boarding")
	await _wait(0.3)
	_check(art._levers[0].rotation.z < 0 and art._lenses[0].material_override == Mats.get_mat("lamp_red_lit"), "lever thrown and stop signal lit")
	_check(art._axles.size() == 2 and not art._axles[0].basis.is_equal_approx(Basis.IDENTITY), "wheelsets rolling")
	await _wait(4.2)
	_check(_cart.moving and absf(_p.global_position.x - 15.5) < 1.0 and _p.camera.current, "first-person passenger at midpoint")
	_check(_p.global_position.distance_to(_cart.car.global_position) < 0.8, "carriage follows its passenger")
	if _shots:
		_p.set_look_pitch(-0.42)
		await _wait(0.05)
		await _shot("passenger")
	await _wait(4.65)
	_check(_cart.dock == 1 and _p.carry == null and _p.is_on_floor() and _p.global_position.distance_to(Cart.STOPS[1]) < 2.0, "safe east landing")
	_check(not east.can_interact(_p) and east.get_prompt(_p).contains("cooling"), "cooldown visible at destination")
	_p.use_interactable(east)
	_check(Economy.get_scrip(pid) == 750 and _cart.cooldown_left > 19.5, "cooldown blocks charges")
	# Advance the idle clock alone, leaving the two paid rides at real physics cadence.
	_cart._physics_process(20.0)
	await _approach(1)
	_check(art._lenses[1].material_override == Mats.get_mat("lamp_green"), "east cleared to depart")
	await _station(1)
	_check(_p._probe_interactable() == east and east.can_interact(_p), "east terminal available after cooldown")
	_p.use_interactable(east)
	await _wait(9.15)
	_check(_cart.dock == 0 and _p.carry == null and _p.is_on_floor() and _p.global_position.distance_to(Cart.STOPS[0]) < 2.0, "return ride")
	_cart._physics_process(20.0)
	await _approach(1)
	_check(east.get_prompt(_p).contains("Free"), "call price is explicit")
	_p.use_interactable(east)
	_check(_cart.moving and _p.carry == null, "empty cart summoned")
	await _wait(9.15)
	_check(_cart.dock == 1 and east.can_interact(_p) and Economy.get_scrip(pid) == 500, "free call has no charge or extra lockout")
	_p.use_interactable(east)
	await _wait(1.5)
	_p.downed = true
	await _wait(0.05)
	_check(_p.carry == null and _cart.moving and absf(_p.global_position.z - 72) > 1.0, "downed rider set down clear of the moving cart")
	_p.downed = false
