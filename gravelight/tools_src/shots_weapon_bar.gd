extends Node
## Dev tool (rendered, off-screen, silent): UPDATE 25 section 7 (T-356) screenshots of the weapon bar on Map 0: two
## guns, three guns with Crucible pips, a wonder weapon heating up, a boss bar up, the minimap on the right, and the
## three values of the weapon_bar setting. Each shot is saved whole and as a crop of the top strip.
##   godot --audio-driver Dummy --position -4000,-4000 --resolution 1280x720 --path . res://gravelight/tools_src/shots_weapon_bar.tscn -- --out=<dir> [--size=1280x720]
## -> <dir>/wb_NN_<name>_<tag>.png and wb_NN_<name>_<tag>_top.png. Profile and settings are never written.

const MAP: String = "res://gravelight/maps/map00_crossroads/map00.tscn"

var _out: String = "user://shots_weapon_bar"
var _tag: String = ""
var _size: Vector2i = Vector2i.ZERO
var _n: int = 0
var _map: Node3D


class FakeBoss extends Node:
	func hp_fraction() -> float:
		return 0.62


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var want: Vector2i = Vector2i.ZERO
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.substr(6)
		elif a.begins_with("--tag="):
			_tag = a.substr(6)
		elif a.begins_with("--size="):
			var parts: PackedStringArray = a.substr(7).split("x")
			if parts.size() == 2:
				want = Vector2i(int(parts[0]), int(parts[1]))
	if want.x > 0 and want.y > 0:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
		DisplayServer.window_set_size(want)
		_size = want
		if _tag == "":
			_tag = str(want.y)
	DirAccess.make_dir_recursive_absolute(_out if _out.is_absolute_path() else ProjectSettings.globalize_path(_out))
	ProfileSave.path = "user://_shots_wb_profile.json"
	ProfileSave.profile = ProfileSave.new_profile()
	GLSettings.path = "user://_shots_wb_settings.cfg"
	for i: int in AudioServer.bus_count:
		AudioServer.set_bus_mute(i, true)
	GameState.god_mode = true
	_map = (load(MAP) as PackedScene).instantiate() as Node3D
	get_tree().root.add_child.call_deferred(_map)
	get_tree().set_deferred("current_scene", _map)
	_run.call_deferred()


func _process(_d: float) -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _wait(s: float) -> void:
	await get_tree().create_timer(s, true).timeout


func _frames(n: int) -> void:
	for i: int in n:
		await get_tree().process_frame
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _shot(label: String) -> void:
	await _frames(4)
	await RenderingServer.frame_post_draw
	var img: Image = get_viewport().get_texture().get_image()
	if _size.x > 0 and img.get_size() != _size:
		img.resize(_size.x, _size.y, Image.INTERPOLATE_LANCZOS)
	var base: String = "wb_%02d_%s%s" % [_n, label, ("_" + _tag) if _tag != "" else ""]
	img.save_png(_out.path_join(base + ".png"))
	var crop: Image = img.get_region(Rect2i(0, 0, img.get_width(), int(img.get_height() * 0.3)))
	crop.save_png(_out.path_join(base + "_top.png"))
	print("[wb] %02d %s  bar %s" % [_n, label, WeaponBar.layout_rect])
	_n += 1


func _run() -> void:
	await _wait(9.0)
	if _size.x > 0 and DisplayServer.window_get_size() != _size:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
		DisplayServer.window_set_size(_size)
		await _frames(20)
	var p: Player = _map.get_node("Player1") as Player
	var hud: Hud = get_tree().get_first_node_in_group(&"hud") as Hud
	if hud != null:
		hud.call("_on_round_started", 7, false)
	p.global_position = Vector3(20.0, 0.1, 13.0)
	p.rotation.y = deg_to_rad(40.0)
	GLSettings.values["weapon_bar"] = "top"
	await _wait(1.0)
	# two guns
	p.weapons.give_weapon(&"thompson")
	p.weapons.current().mag -= 9
	await _wait(0.5)
	await _shot("two_guns")
	# three guns, tiers
	PerkManager.grant(1, &"packmule_porter")
	p.weapons.give_weapon(&"kar98k")
	p.weapons.slots[1].tier = 2
	p.weapons.current().tier = 3
	p.weapons.grenades = 3
	p.weapons.give_tactical(&"gramophone")
	await _wait(0.5)
	await _shot("three_guns_tiers")
	p.weapons.current_index = 0
	await _wait(0.4)
	await _shot("three_guns_slot1_active")
	# a wonder weapon, hot
	p.weapons.give_weapon(&"m1919")
	var w: WeaponInstance = p.weapons.current()
	if w.can_overheat():
		w.heat = w.f("overheat_seconds", 8.0) * 0.5
	await _wait(0.4)
	await _shot("wonder_weapon_heat")
	# last stand
	# a boss bar up
	var boss_hud: BossHud = BossHud.new()
	_map.add_child(boss_hud)
	var fake: FakeBoss = FakeBoss.new()
	_map.add_child(fake)
	var tl: PackedStringArray = HomageBoss.title_for("cousin_1", true)
	boss_hud.add_bar("cousin_1", fake, tl[0], tl[1])
	boss_hud.add_bar("cousin_2", fake, tl[0], tl[1])
	await _wait(0.5)
	await _shot("boss_bar_up")
	# the minimap on the right
	GLSettings.values["minimap_position"] = "tr"
	await _wait(1.5)
	await _shot("minimap_right_boss")
	boss_hud.queue_free()
	await _wait(0.5)
	await _shot("minimap_right")
	GLSettings.values["minimap_position"] = "tl"
	await _wait(1.5)
	# the settings
	for mode: String in ["corner", "off", "top"]:
		GLSettings.values["weapon_bar"] = mode
		await _wait(0.6)
		await _shot("setting_" + mode)
	# a big text size
	GLSettings.values["classic_hud"] = true
	await _wait(0.6)
	await _shot("no_minimap")
	print("[wb] done -> ", _out)
	get_tree().quit()
