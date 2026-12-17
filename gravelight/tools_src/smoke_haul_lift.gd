extends Node
## Crossroads headframe. Exercise real prompts, physics gates, rider and empty calls.
const Haul := preload("res://gravelight/world/haul_lift.gd")
var lift: Haul
var p: Player
var fails := 0


func _ready() -> void:
	ProfileSave.path = "user://_qa_haul_lift.json"
	ProfileSave.profile = ProfileSave.new_profile()
	Campaign.reset()
	GameState.bot_count = 0
	_run.call_deferred()


func _check(ok: bool, message: String) -> void:
	if not ok:
		fails += 1
	print("[haul-lift] ", "PASS " if ok else "FAIL ", message)


func _wait(seconds: float) -> void:
	for i in roundi(seconds * Engine.physics_ticks_per_second):
		await get_tree().physics_frame


func _run() -> void:
	var map := (load("res://gravelight/maps/map00_crossroads/map00.tscn") as PackedScene).instantiate() as MapRoot
	map.auto_rounds = false
	map.intro_text = ""
	get_tree().root.add_child(map)
	get_tree().current_scene = map
	GameState.god_mode = true
	GameState.open_zone(&"GALLERIES")
	await _wait(1.1)
	map.get_node("Gameplay/InnOpening").cancel()
	p = map.player
	p.set_smooth_view(false)
	p.set_process_unhandled_input(false)
	lift = map.get_node_or_null("TheDeep/TwinGalleries/Winder") as Haul
	_check(lift != null, "passenger cage installed")
	if lift != null:
		_check(lift.is_in_group(&"rail_carts") and lift.dock == 0, "rejoin registration and starting level")
		Economy.grant_raw(p.player_id, -Economy.get_scrip(p.player_id))
		_place(0)
		await _wait(0.15)
		p.use_interactable(lift.get_node("Lower"))
		_check(not lift.moving and p.carry == null, "cannot call from wrong level")
		await _ride(0)
		await _ride(1)
		_place(1)
		await _wait(0.15)
		var bottom := lift.get_node("Lower") as Interactable
		_check(bottom.get_prompt(p).contains("call"), "empty cage call prompt")
		p.use_interactable(bottom)
		_check(lift.moving and p.carry == null, "call never carries operator")
		await _wait(lift.ride_s+0.15)
		_check(lift.dock == 1 and not lift.moving and _closed(0) and _closed(1), "empty run settles with gates closed")
		p.use_interactable(bottom)
		await _wait(lift.ride_s * 0.40)
		_check(p.carry == lift, "emergency test boarded")
		p.downed = true
		p.end_carry(lift)
		await _wait(0.1)
		_check(p.carry == null and p.global_position.distance_to(Haul.PADS[1]) < 0.3, "downed rider returns to nearer landing")
		p.downed = false
		await _wait(lift.ride_s * 0.62)
		_check(not lift.moving and lift.dock == 0 and _closed(0) and _closed(1), "interrupted ride resets")
		_check(Economy.get_scrip(p.player_id) == 0, "all trips free")
	print("RESULT smoke_haul_lift ", "PASS" if fails == 0 else "FAIL %d" % fails)
	get_tree().quit(0 if fails == 0 else 1)


func _place(side: int) -> void:
	p.global_position = Haul.PADS[side] + Vector3.UP * 0.05
	p.velocity = Vector3.ZERO
	p.rotation.y = PI if side == 0 else 0
	p.set_look_pitch(-0.13)
	p.reset_physics_interpolation()


func _closed(side: int) -> bool:
	var gate: StaticBody3D = lift._gates[side]
	var center := Vector3(3.5,Haul.PADS[side].y+0.54,gate.global_position.z)
	var q := PhysicsRayQueryParameters3D.create(center-Vector3.BACK*0.28,center+Vector3.BACK*0.28,1)
	return p.get_world_3d().direct_space_state.intersect_ray(q).get("collider") == gate


func _ride(side: int) -> void:
	var action := "down" if side == 0 else "up"
	var start := lift.get_node("Upper" if side == 0 else "Lower") as Interactable
	_check(_closed(0) and _closed(1), "safety gates shut before " + action)
	_check(p._probe_interactable() == start and start.get_prompt(p).contains(action), "target and prompt " + action)
	p.use_interactable(start)
	p.use_interactable(start)
	_check(p.carry == lift and lift.moving and not start.can_interact(p), "exclusive passenger " + action)
	await _wait(0.29)
	_check(not _closed(side) and _closed(1-side), "only departure gate drops " + action)
	await _wait(lift.ride_s*0.5 - 0.29)
	_check(_closed(0) and _closed(1) and absf(p.global_position.y+11.925) < 0.16
		and p.global_position.distance_to(lift.car.global_position)<0.12, "passenger on moving cage " + action)
	await _wait(lift.ride_s*0.5 - 0.29)
	_check(_closed(side) and not _closed(1-side), "only arrival gate drops " + action)
	await _wait(0.46)
	_check(not lift.moving and lift.dock == 1-side and p.carry == null and p.is_on_floor()
		and p.global_position.distance_to(Haul.PADS[1-side])<0.22, "safe exit " + action)
	# At dismount the player faces away from the cage. Turn back to call it.
	p.rotation.y += PI
	p.set_look_pitch(-0.13)
	await _wait(0.08)
