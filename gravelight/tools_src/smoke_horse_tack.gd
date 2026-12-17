extends Node
## Crossroads rail and first-person saddle checks. With a renderer each
## purchase is photographed. Use --fixed-fps 60 --audio-driver Dummy.

var _horse: Horse
var _p: Player
var _hud: Hud
var _cam: Camera3D
var _fails := 0
var _receipts := 0


func _ready() -> void:
	ProfileSave.path = "user://_qa_tack_profile.json"
	ProfileSave.profile = ProfileSave.new_profile()
	GLSettings.path = "user://_qa_tack_settings.cfg"
	GLSettings.values["bot_local_ai"] = false
	GLSettings.values["subtitles"] = false
	Campaign.reset()
	GameState.bot_count = 0
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://.smoke_logs"))
	_run.call_deferred()


func _check(ok: bool, message: String) -> void:
	if not ok:
		_fails += 1
	print("[tack] %s %s" % ["PASS" if ok else "FAIL", message])


func _wait(ticks: int) -> void:
	for i: int in ticks:
		await get_tree().physics_frame


func _shot(label: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	await _wait(6)
	await RenderingServer.frame_post_draw
	var path := "res://.smoke_logs/tack_" + label + ".png"
	_check(get_tree().root.get_texture().get_image().save_png(path) == OK, "saved " + path)


func _portrait(label: String) -> void:
	_hud.hide()
	_p.weapons.hide()
	_cam.make_current()
	_cam.global_position = _horse.to_global(Vector3(-3.65, 1.63, -1.45))
	_cam.look_at(_horse.to_global(Vector3(0, 1.15, -0.25)))
	await _shot(label)
	_p.camera.make_current()
	_p.weapons.show()
	_hud.show()


func _ride(label: String) -> void:
	_p.global_position = _horse.to_global(Vector3(-1.25, 0.05, 0.2))
	_p.rotation.y = _horse.rotation.y - PI * 0.5
	_p.set_look_pitch(0)
	_p.velocity = Vector3.ZERO
	_p.reset_physics_interpolation()
	await _wait(4)
	_p.use_interactable(_horse.use)
	await _wait(86)
	_check(_horse.seated() and _p.carry == _horse and _p.camera.current, "mounted " + label)
	_p.set_look_pitch(deg_to_rad(-15))
	await _wait(6)
	var ears := _horse.rig.point_global("Head", HorseMesh.ear_base(1))
	_check(_p.camera.is_position_in_frustum(ears), "ears visible from saddle " + label)
	await _shot("rider_" + label)
	if label == "before":
		_horse.on_use(_p)
		await _wait(52)
		_horse.stand_at(_horse.home_pos.x, _horse.home_pos.z, rad_to_deg(_horse.home_yaw))
	else:
		_horse.demo(0, 0.7)
		await _wait(26)
		_check(_horse.speed > 0.25 and _horse._fitted.is_visible_in_tree(), "tack follows moving horse")


func _receipt(pid: int, kind: StringName, amount: int, text: String) -> void:
	if kind == &"horse_tack" and pid == _p.player_id and amount == 0 and text.contains("fitted"):
		_receipts += 1


func _run() -> void:
	var tree := get_tree()
	var map := (load("res://gravelight/maps/map00_crossroads/map00.tscn") as PackedScene).instantiate() as MapRoot
	map.auto_rounds = false
	map.intro_text = ""
	tree.root.add_child(map)
	tree.current_scene = map
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	GameState.open_zone(&"YARD")
	GameState.open_zone(&"STABLE")
	GameState.god_mode = true
	await _wait(80)
	_horse = map.get_node("Horses/YardHorse") as Horse
	_p = map.player
	_hud = map.hud
	_cam = Camera3D.new()
	_cam.fov = 40
	map.add_child(_cam)
	_p.set_smooth_view(false)
	_p.set_process_unhandled_input(false)
	GLBus.bonus_awarded.connect(_receipt)
	await _portrait("before")
	await _ride("before")
	var chest := _horse.tack
	_p.global_position = chest.to_global(Vector3(0, 0.05, 1.55))
	_p.rotation.y = chest.rotation.y
	_p.set_look_pitch(deg_to_rad(-15))
	_p.velocity = Vector3.ZERO
	_p.reset_physics_interpolation()
	Economy.grant_raw(_p.player_id, 6500)
	await _wait(12)
	_check(_p._probe_interactable() == chest and chest.badges.size() == 3, "approach targets three-step tack display")
	await _shot("station")
	var index := 0
	for row: Dictionary in HorseRules.upgrade_rows():
		index += 1
		var before := Economy.get_scrip(_p.player_id)
		_check(chest.get_prompt(_p).contains(row.name), "prompt for " + str(row.name))
		_p.use_interactable(chest)
		await _wait(4)
		_check(_horse.upgrades.has(row.id) and before - Economy.get_scrip(_p.player_id) == int(row.cost), "paid for " + str(row.name))
		_check(chest.badges[index - 1].material_override == Mats.get_mat("bulb_warm"), "lamp " + str(index))
		var gear := _horse._fitted
		_check(gear != null and gear.skin == _horse.rig.body.skin and gear.mesh == HorseMesh.fitted_mesh(_horse.upgrades), "shared fitted skin")
		await _portrait(str(row.id))
	_check(_receipts == index and not chest.can_interact(_p), "one receipt per purchase and station complete")
	await _shot("complete")
	await _ride("after")
	print("[tack] RESULT %s" % ("PASS" if _fails == 0 else "FAIL"))
	tree.quit(0 if _fails == 0 else 1)
