extends Node
## Render the same camera before and after switching on pump power. Use -- --capture.
var map: MapRoot
var deep
var p: Player
var failures := 0
var capture := "--capture" in OS.get_cmdline_user_args()
var prefix := "before_" if "--before" in OS.get_cmdline_user_args() else "polish_"

func _ready() -> void:
	ProfileSave.path = "user://_qa_depths_polish.json"
	ProfileSave.profile = ProfileSave.new_profile()
	GLSettings.path = "user://_qa_depths_polish.cfg"
	GLSettings.values["bot_local_ai"] = false
	GLSettings.values["subtitles"] = false
	Campaign.reset()
	GameState.bot_count = 0
	run.call_deferred()

func check(value: bool, label: String) -> void:
	print("[depths] ", label, " ", "PASS" if value else "FAIL")
	if not value:
		failures += 1

func wait_frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame

func look(label: String, at: Vector3, target: Vector3, weapon := false) -> void:
	p.global_position = at + Vector3.UP * 0.03
	p.rotation.y = atan2(at.x - target.x, at.z - target.z)
	var dir := (target - at - Vector3.UP * Player.EYE_STAND).normalized()
	p.set_look_pitch(asin(dir.y))
	p.head.rotation.x = asin(dir.y)
	p.weapons.visible = weapon
	map.hud.visible = weapon
	p.reset_physics_interpolation()
	await wait_frames(4)
	p._update_interaction(0.016)
	await wait_frames(20)
	if capture:
		await RenderingServer.frame_post_draw
		var file := "res://.smoke_logs/" + prefix + label + ".png"
		check(get_viewport().get_texture().get_image().save_png(file) == OK, label)

func run() -> void:
	map = (load("res://gravelight/maps/map00_crossroads/map00.tscn") as PackedScene).instantiate() as MapRoot
	map.auto_rounds = false
	map.intro_text = ""
	get_tree().root.add_child(map)
	get_tree().current_scene = map
	GameState.god_mode = true
	GameState.open_zone(&"GROUNDS")
	GameState.open_zone(&"KIRCHE")
	await wait_frames(88)
	map.get_node("Gameplay/InnOpening").cancel()
	p = map.player
	deep = map.get_node("TheDeep")
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	p.set_process_unhandled_input(false)
	p.set_smooth_view(false)
	p.set_physics_process(false)
	GameState.input_blocked = false
	await look("pump",Vector3(2,-19,8.66),Vector3(2,-17.6,6.48), true)
	if prefix == "polish_":
		check((deep.local_lamp.light_cull_mask & WeaponHolder.VM_LAYER) == 0, "no camera light on gun")
		check(deep.quest_hint.visible and deep.quest_hint.position.y > 110, "quest clears weapon slots")
		check(absf(deep.quest_hint.get_rect().get_center().x - get_viewport().get_visible_rect().size.x * 0.5) < 1, "quest centered")
	var breaker := deep.get_node("PumpBreaker") as Node3D
	p._update_interaction(0.016)
	check(p.interact_target == deep.get_node("deep_light") and "Restore" in p.prompt_text, "breaker in reach")
	check(breaker.stopped.visible and breaker.handle.rotation.x > 0, "off position")
	p.use_interactable(deep.get_node("deep_light"))
	await wait_frames(42)
	check(GameState.has_flag(&"deep_lit_once") and breaker.running.visible and breaker.handle.rotation.x < 0, "power restored")
	check(breaker.needle.rotation.z < 0, "meter responds")
	GameState.set_flag(&"deep_light",false)
	await wait_frames(42)
	check(breaker.stopped.visible and breaker.needle.rotation.z > 0, "pump trip")
	p.use_interactable(deep.get_node("deep_light"))
	await wait_frames(42)
	p._update_interaction(0.016)
	check("online" in p.prompt_text and breaker.running.visible, "power restored again")
	await look("lit",Vector3(2,-19,8.66),Vector3(2,-17.6,6.48), true)
	await look("winze",Vector3(24,-19,10),Vector3(26,-18.47,10),true)
	await look("wide",Vector3(23.6,-19,12.6),Vector3(26,-17.8,9.5))
	await look("altar",Vector3(18,-10,10),Vector3(21.3,-8.6,10.9),true)
	await look("well_base",Vector3(10,-10,39.4),Vector3(10,-8.6,43.0),true)
	await look("survey",Vector3(15.7,-19,9.2),Vector3(15.6,-17,6.4))
	await look("shrine",Vector3(24.84,-27,10.71),Vector3(26,-25.5,7.8))
	await look("seal",Vector3(19,-19,10.13),Vector3(22,-17.68,10))
	await look("yard",Vector3(10,0,37.68),Vector3(10,1.64,42),true)
	await look("well",Vector3(11,0,37.9),Vector3(10,1.64,42))
	await look("belfry",Vector3(5.7,0,-47),Vector3(2.4,1.85,-48.22))
	await look("choir",Vector3(14.4,0,-44.5),Vector3(11,1.93,-43.1))
	print("[depths] RESULT ", "PASS" if failures == 0 else "FAIL")
	get_tree().quit(0 if failures == 0 else 1)
