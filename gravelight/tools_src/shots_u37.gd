extends Node
## UPDATE 37 Phase A (T-432 / T-433) before / after captures: the HUD (perk caps, weapon bar with the Bowie, a prompt,
## the power-up timer), the minimap with the squad on it, the pause MAP tab on every floor of Map 0 and Map 1 (fitted,
## zoomed on you, a hover tooltip, the legend), and the Solo page's world map. Rendered, off-screen, silent, its own
## throwaway profile and settings (never the owner's). One part per run (a fresh map load each):
##   godot --audio-driver Dummy --position -4000,-4000 --path . res://gravelight/tools_src/shots_u37.tscn -- \
##     --part=map00|map01|world --out=docs/captures/u37/before --size=1920x1080|3840x2160
## Or under WSL (invisible): sh tools/wsl_godot.sh --res=3840x2160 --path . res://gravelight/tools_src/shots_u37.tscn -- ...
## (XVFB_SCREEN=3840x2160x24 for 4K). Files: <out>/<part>_<shot>_<height>.jpg. Prints "[u37] done".
## The window can come back smaller than --size (Windows clamps an off-screen window to the monitor): the log line
## "[u37] capture WxH" says what was rendered; a capture that is not --size is NOT resampled (an honest 4K or none).

const MAPS: Dictionary = {"map00": "res://gravelight/maps/map00_crossroads/map00.tscn", "map01": "res://gravelight/maps/map01_kaltenbrunn/map01.tscn"}
const MENU: String = "res://gravelight/ui/main_menu.tscn"
const SIX: Array = [&"ironhide_stout", &"second_wind", &"trigger_tonic", &"twin_barrel", &"marathon_malt", &"hawkeye_brandy", &"cutthroat_kirsch"]
## The HUD views: [position, yaw deg (0 = north), pitch deg]. Map 0: outside the front door (its prompt shows).
const VIEWS: Dictionary = {
	"map00": [Vector3(19.0, 0.1, -5.0), 180.0, 4.0],
}
## Crops of a HUD frame, in the 1920 x 1080 layout (scaled to the capture).
const CROPS: Dictionary = {
	"top": Rect2(0, 0, 1920, 330),
	"bottom": Rect2(0, 700, 1920, 380),
}

var _out: String = "res://docs/captures/u37/before"
var _part: String = "map00"
var _size: Vector2i = Vector2i.ZERO
var _tag: String = "1080"
var _map: MapRoot = null
var _first: bool = true


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.substr(6)
		elif a.begins_with("--part="):
			_part = a.substr(7)
		elif a.begins_with("--size="):
			var p: PackedStringArray = a.substr(7).split("x")
			if p.size() == 2:
				_size = Vector2i(int(p[0]), int(p[1]))
	if not _out.begins_with("res://") and not _out.is_absolute_path():
		_out = "res://" + _out
	if _size.x > 0:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
		DisplayServer.window_set_size(_size)
		_tag = str(_size.y)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_out))
	for i: int in AudioServer.bus_count:
		AudioServer.set_bus_mute(i, true)
	ProfileSave.path = "user://_qa_shots_u37_profile.json"
	ProfileSave.profile = ProfileSave.new_profile()
	GLSettings.path = "user://_qa_shots_u37_settings.cfg"
	GLSettings.values["homage_bosses"] = false
	get_tree().create_timer(1500.0).timeout.connect(func() -> void:
		print("[u37] RESULT: FAIL (timeout)")
		get_tree().quit(2))
	_run.call_deferred()


func _process(_d: float) -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE   # never hold the mouse


func _frames(n: int) -> void:
	for i: int in n:
		await get_tree().process_frame


func _wait(s: float) -> void:
	await get_tree().create_timer(s, true).timeout


## "Core Vault (-3)" -> "core_vault_3": file names stay plain on every OS.
static func _slug(s: String) -> String:
	var re: RegEx = RegEx.create_from_string("[^a-z0-9]+")
	return re.sub(s.to_lower(), "_", true).strip_edges().trim_prefix("_").trim_suffix("_").left(20)


func _shot(label: String, crop: Rect2 = Rect2()) -> void:
	await _frames(3)
	await RenderingServer.frame_post_draw
	var img: Image = get_viewport().get_texture().get_image()
	if _first:
		_first = false
		print("[u37] window %s, capture %s (asked %s)" % [DisplayServer.window_get_size(), img.get_size(), _size])
	if crop.size.x > 0.0:
		var k: float = float(img.get_width()) / get_viewport().get_visible_rect().size.x
		var r: Rect2i = Rect2i(Vector2i(crop.position * k), Vector2i(crop.size * k)).intersection(Rect2i(Vector2i.ZERO, img.get_size()))
		img = img.get_region(r)
	# JPEG at 92: the 4K PNGs were 2-4 MB each and docs/captures is plain git (not LFS)
	var fn: String = "%s_%s_%s.jpg" % [_part, label, _tag]
	img.save_jpg(ProjectSettings.globalize_path(_out.path_join(fn)), 0.92)
	print("[u37] saved %s (%dx%d)" % [fn, img.get_width(), img.get_height()])


func _run() -> void:
	await _frames(6)
	if _size.x > 0 and DisplayServer.window_get_size() != _size:
		DisplayServer.window_set_size(_size)
		await _frames(10)
	if _part == "world":
		await _run_world()
	else:
		await _run_map()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(ProfileSave.path))
	print("[u37] done -> ", _out)
	get_tree().paused = false
	get_tree().quit()


# ================================================================== a match: the HUD, the minimap, the pause map

func _run_map() -> void:
	Campaign.reset()
	GameState.character_id = &"dutch"
	GameState.bot_count = 3
	GameState.bot_ai_mode = "off"
	GameState.god_mode = true
	_map = (load(MAPS[_part]) as PackedScene).instantiate() as MapRoot
	get_tree().root.add_child(_map)
	get_tree().current_scene = _map
	await _frames(150)
	RoundManager.stop()
	for z: Variant in (_map.director.active_zombies() if _map.director != null else []):
		(z as Node).queue_free()
	GameState.power_on = true
	GLBus.power_activated.emit()
	var ms: MapState = MapState.current()
	ms.discover_all()
	var me: Player = _map.player
	for pk: StringName in SIX:
		PerkManager.grant(1, pk)
	PerkManager.set_tier(1, &"ironhide_stout", 2)
	PerkManager.set_tier(1, &"hawkeye_brandy", 3)
	if me.weapons != null:
		me.weapons.set_melee(&"bowie")
	PowerupManager.apply(&"double_scrip", 1)
	for pid: int in GameState.bot_ids:
		Economy.grant(pid, 1800)
	Economy.grant(1, 4000)
	var hud: Hud = get_tree().get_first_node_in_group(&"hud") as Hud
	if hud != null:
		hud.call("_on_round_started", 7, false)
	# the squad round you (so the minimap shows them) and a few marks
	if VIEWS.has(_part):
		var v: Array = VIEWS[_part]
		me.global_position = v[0]
		me.velocity = Vector3.ZERO
		me.rotation.y = deg_to_rad(float(v[1]))
		me.set("_pitch", deg_to_rad(float(v[2])))
	await _frames(10)
	var base: Vector3 = me.global_position
	var fwd: Vector3 = -me.global_basis.z
	fwd.y = 0.0
	fwd = fwd.normalized() if fwd.length() > 0.1 else Vector3.FORWARD
	var side: Vector3 = fwd.cross(Vector3.UP)
	if _map.squad != null:
		for b: BotBrain in _map.squad.brains:
			b.player.global_position = b.snap(base - fwd * (4.0 + b.index * 2.0) + side * (b.index - 1) * 3.0)
	var mm: MapMarks = MapMarks.current()
	if mm != null:
		mm.place({"kind": "go", "pos": base + fwd * 9.0 + side * 3.0, "target": "me", "label": ms.data.zone_label_at(base)})
		mm.place({"kind": "danger", "pos": base + fwd * 6.0 - side * 7.0, "label": "Window"})
		if not GameState.bot_ids.is_empty():
			mm.place({"kind": "defend", "pos": base - fwd * 5.0 + side * 6.0, "target": int(GameState.bot_ids[0])})
	await _wait(6.0)   # the squad card and the round stamp's flourish have gone (they landed in one trial shot)
	PowerupManager.apply(&"double_scrip", 1)
	await _shot("hud")
	await _shot("hud_top", CROPS["top"])
	await _shot("hud_bottom", CROPS["bottom"])
	if Minimap.layout_rect.size.x > 0.0:
		await _shot("minimap", Minimap.layout_rect.grow(8.0))
	# the pause map: every floor fitted, then zoomed on you, a hover, the legend corner
	_map.pause_menu.toggle()
	await _frames(12)
	var view: PauseMapView = _map.pause_menu.map_view() as PauseMapView
	view.refresh()
	await _frames(12)
	await _shot("pausemap")
	for i: int in ms.data.floors.size():
		view.set_floor(i)
		await _frames(8)
		await _shot("pausemap_f%d_%s" % [i, _slug(ms.data.floor_name(i))])
	view.set_floor(ms.local_floor())
	view.canvas.zoom = minf(PauseMapView.ZOOM_MAX, view.canvas.zoom * 2.6)
	view.canvas.center = Vector2(base.x, base.z)
	await _frames(10)
	await _shot("pausemap_zoom")
	var perks: Array[Node] = _map.find_children("*", "PerkMachine", true, false)
	if not perks.is_empty():
		var pk: PerkMachine = perks[0] as PerkMachine
		view.set_floor(ms.data.floor_at(pk.global_position + Vector3.UP * 0.2))
		view.canvas.center = Vector2(pk.global_position.x, pk.global_position.z) + Vector2(4, 2)
		await _frames(8)
		view.cursor = view.canvas.world_to_canvas(pk.global_position)
		view.call("_hover_update")
		await _frames(4)
		await _shot("pausemap_hover")
	_map.pause_menu.toggle()
	await _frames(6)


# ================================================================== the Solo page's world map

func _run_world() -> void:
	var p: Dictionary = ProfileSave.new_profile()
	p["xp"] = 42000
	p["maps_unlocked"] = ["map00_crossroads", "map01_kaltenbrunn", "map02_totenhafen", "map04a_thalbach"]
	p["best_round"] = {"map00_crossroads": 23, "map01_kaltenbrunn": 14, "map02_totenhafen": 6}
	p["eggs_done"] = {"map00_radio": true}
	ProfileSave.profile = p
	var menu: Control = (load(MENU) as PackedScene).instantiate() as Control
	get_tree().root.add_child(menu)
	get_tree().current_scene = menu
	await _wait(6.0)
	menu.call("show_column", "main", false)
	var mc: MenuCharacter = menu.call("open_screen", MenuCharacter) as MenuCharacter
	await _wait(1.0)
	mc.call("_pick", "dutch")
	await _wait(1.5)
	var w: WorldMap = mc.world
	for id: String in ["map01_kaltenbrunn", "map04b_kranich"]:
		var b: Button = w.buttons[WorldMap.index_of(id)]
		b.grab_focus()
		await _wait(0.9)
		await _shot("world_%s" % id.get_slice("_", 1))
	await _shot("world_sheet", Rect2(w.global_position, w.size))
