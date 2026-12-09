extends Node
## UPDATE 30 (T-399, docs/STORE.md) captures: the Store page, shelf by shelf, and every new skin once.
##   01_featured  02_camos  03_outfits  04_stamps  05_chalk  06_bundles  07_weapons  08_not_enough  09_confirm
##   10_owned  11_equipped          (the page; with --suffix=_720 for the small window)
##   skin_<item id>.png             (--skins: the preview alone, one per skin)
##   12_every_skin.png              (--skins: all of them on one sheet with their names and prices)
##   00_over_menu.png               (--menu: the page opened from the real main menu, over its scene)
##   13_tone_existing_vs_store.png  (--tone: three camos the game already has beside three of the Store's, on the
##                                   same gun from the same camera, so their loudness can be judged side by side)
## Rendered runs only through WSL + Xvfb, one at a time under the render lock:
##   sh tools/wsl_godot.sh --res=1920x1080 --path . res://gravelight/tools_src/shots_store.tscn -- --out=<dir> [--skins] [--menu] [--suffix=_720] [--only=featured,camo]
## Headless it walks the same steps and saves nothing. A _qa_ profile; the owner's save is never read or written.

const MENU: String = "res://gravelight/ui/main_menu.tscn"
const WALLET: int = 1240
const SHEET_COLS: int = 4
const TONE_WEAPON: String = "m1_garand"
const TONE_VIEW: Vector2i = Vector2i(600, 330)
## [camo id, caption]: the top row is earned in play today, the bottom row is sold in the Store.
const TONE_ROWS: Array = [["olive_drab", "Olive Drab (earned: kills)"], ["gold", "Gold (earned: kills)"],
	["camo_mastery_smg", "the SMG class mastery camo (earned)"],
	["camo_store_signal_flare", "Signal Flare (Store)"], ["camo_store_clear_skies", "Clear Skies (Store)"],
	["camo_store_primrose", "Primrose (Store)"]]
const PAGES: Array = [["01_featured", "featured"], ["02_camos", "camo"], ["03_outfits", "outfit"], ["04_stamps", "stamp"],
	["05_chalk", "chalk"], ["06_bundles", "bundle"], ["07_weapons", "weapon"]]

var _out: String = "res://.smoke_logs/u30_store/shots"
var _only: PackedStringArray = []
var _suffix: String = ""
var _skins: bool = false
var _menu_shot: bool = false
var _tone: bool = false
var _saved: PackedStringArray = []
var _headless: bool = false
var _store: MenuStore = null
var _back: ColorRect = null


func _ready() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.substr(6)
		elif a.begins_with("--only="):
			_only = a.substr(7).split(",", false)
		elif a.begins_with("--suffix="):
			_suffix = a.substr(9)
		elif a == "--skins":
			_skins = true
		elif a == "--menu":
			_menu_shot = true
		elif a == "--tone":
			_tone = true
	if not _out.begins_with("res://") and not _out.is_absolute_path():
		_out = "res://" + _out
	_headless = DisplayServer.get_name() == "headless"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_out))
	AudioServer.set_bus_mute(AudioServer.get_bus_index("Master"), true)
	ProfileSave.path = "user://_qa_shots_store_profile.json"
	ProfileSave.profile = ProfileSave.new_profile()
	GLSettings.path = "user://_qa_shots_store_settings.cfg"
	ProfileSave.profile["xp"] = ProfileSave.total_for_rank(24, ProfileSave.curve())
	ProfileSave.profile["weapon_kills"] = {"m1911": 640}
	ProfileSave.reset_unlock_context()
	StoreBackend.use(null)
	StoreBackend.current().wallet()   # (no matches played: no gift)
	StoreWallet.credit(ProfileSave.profile, WALLET, "earn", "shots", 1)
	get_tree().create_timer(1500.0).timeout.connect(func() -> void:
		print("[shots_store] RESULT: FAIL (timeout)")
		get_tree().quit(2))
	_run.call_deferred()


func _process(_d: float) -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE   # never hold the mouse


func _want(key: String) -> bool:
	return _only.is_empty() or _only.has(key)


## Real seconds, at least `min_frames` frames (software GL draws a few frames a second).
func _settle(secs: float, min_frames: int = 4) -> void:
	var t0: int = Time.get_ticks_msec()
	var f: int = 0
	while Time.get_ticks_msec() - t0 < int(secs * 1000.0) or f < min_frames:
		await get_tree().process_frame
		f += 1


func _shot(name_: String) -> void:
	if _headless:
		print("[shots_store] (headless) would save %s" % name_)
		return
	await RenderingServer.frame_post_draw
	var img: Image = get_viewport().get_texture().get_image()
	var path: String = ProjectSettings.globalize_path(_out.path_join(name_ + _suffix + ".png"))
	img.save_png(path)
	_saved.append(path)
	print("[shots_store] saved ", path)


func _open(item: String = "") -> void:
	if _store != null and is_instance_valid(_store):
		_store.queue_free()
		await get_tree().process_frame
	_store = MenuStore.new(item)
	add_child(_store)
	await _settle(1.2, 8)


func _shelf(kind: String) -> void:
	_store.pick_shelf(kind)
	await _settle(1.0, 6)


func _pick(item: String) -> void:
	_store.select(item)
	if _store.view != null:
		_store.view.set_time(0.0)   # the same angle for every skin
	await _settle(0.9, 6)


func _run() -> void:
	_back = ColorRect.new()
	_back.color = Color(0.035, 0.03, 0.03)
	_back.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_back)
	await _open()
	for pg: Array in PAGES:
		if not _want(str(pg[1])):
			continue
		await _shelf(str(pg[1]))
		if str(pg[1]) == "featured":
			await _settle(0.4, 2)   # the shelf it opened on: pick_shelf does nothing
		await _shot(str(pg[0]))
	if _want("buy"):
		# 08: something dearer than the wallet; 09: the confirm; 10: owned, Equip offered; 11: equipped
		await _shelf("bundle")
		await _pick("store_bundle_squad_colours")
		await _shot("08_not_enough")
		await _shelf("camo")
		await _pick("store_camo_rose_brass")
		_store.ask_buy()
		await _settle(0.5, 4)
		await _shot("09_confirm")
		_store.buy_confirmed()
		await _settle(0.8, 6)
		await _shot("10_owned")
		_store.equip_selected()
		await _settle(0.8, 6)
		await _shot("11_equipped")
	if _skins:
		await _every_skin()
	if _tone:
		await _tone_sheet()
	if _menu_shot:
		await _over_menu()
	for suffix: String in ["", ".bak1", ".bak2", ".bak3", ".tmp"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(ProfileSave.path + suffix))
	print("[shots_store] RESULT: PASS (%d frames)" % _saved.size())
	get_tree().quit(0)


## One preview per skin (the model view's own picture), then all of them on one sheet.
func _every_skin() -> void:
	var cells: Array = []
	for id: Variant in StoreCatalog.ids():
		var row: Dictionary = StoreCatalog.item(str(id))
		var kind: String = str(row.get("kind", ""))
		if not StoreCatalog.SKIN_KINDS.has(kind):
			continue
		if _store.shelf_kind != kind:
			await _shelf(kind)
		_store.preview_weapon = ""
		await _pick(str(id))
		var img: Image = null
		if not _headless:
			await RenderingServer.frame_post_draw
			img = _store.view.viewport.get_texture().get_image()
			var path: String = ProjectSettings.globalize_path(_out.path_join("skin_%s%s.png" % [id, _suffix]))
			img.save_png(path)
			_saved.append(path)
			print("[shots_store] saved ", path)
		else:
			print("[shots_store] (headless) would save skin_%s (%s)" % [id, _store.view.model_key])
		cells.append([str(row.get("name", id)), "%s  ·  %s" % [MenuStore.shelf_title(kind), StoreCatalog.amount_text(int(row.get("price", 0)))], img])
	_store.visible = false
	var sheet: GridContainer = GridContainer.new()
	sheet.columns = SHEET_COLS
	sheet.set_anchors_preset(Control.PRESET_FULL_RECT)
	sheet.add_theme_constant_override("h_separation", 8)
	sheet.add_theme_constant_override("v_separation", 4)
	var vp: Vector2 = get_viewport().get_visible_rect().size
	var rows: int = ceili(float(cells.size()) / float(SHEET_COLS))
	var cell_size: Vector2 = Vector2(vp.x / float(SHEET_COLS) - 10.0, vp.y / float(maxi(1, rows)) - 8.0)
	for c: Array in cells:
		var v: VBoxContainer = VBoxContainer.new()
		v.custom_minimum_size = cell_size
		v.add_theme_constant_override("separation", 0)
		var tr: TextureRect = TextureRect.new()
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tr.size_flags_vertical = Control.SIZE_EXPAND_FILL
		if c[2] != null:
			tr.texture = ImageTexture.create_from_image(c[2])
		v.add_child(tr)
		var nm: Label = MenuKit.label(str(c[0]), 20, MenuKit.GOLD)
		nm.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(nm)
		var pr: Label = MenuKit.label(str(c[1]), 15, MenuKit.PAPER)
		pr.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(pr)
		sheet.add_child(v)
	add_child(sheet)
	await _settle(0.6, 4)
	await _shot("12_every_skin")
	sheet.queue_free()
	_store.visible = true


## Existing camos beside the Store's: the same gun, the same view size, the same camera angle and lights (each cell
## is a MenuModelView, the preview every menu uses).
func _tone_sheet() -> void:
	_store.visible = false
	var grid: GridContainer = GridContainer.new()
	grid.columns = 3
	grid.set_anchors_preset(Control.PRESET_FULL_RECT)
	grid.add_theme_constant_override("h_separation", 20)
	grid.add_theme_constant_override("v_separation", 30)
	var views: Array = []
	for row: Array in TONE_ROWS:
		var v: VBoxContainer = VBoxContainer.new()
		v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var mv: MenuModelView = MenuModelView.new(TONE_VIEW)
		mv.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		v.add_child(mv)
		var cap: Label = MenuKit.label(str(row[1]), 22, MenuKit.GOLD)
		cap.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(cap)
		grid.add_child(v)
		views.append([mv, str(row[0])])
	add_child(grid)
	await _settle(0.3, 2)
	for e: Array in views:
		(e[0] as MenuModelView).show_weapon(TONE_WEAPON, &"", "", {"camo": str(e[1]), "charm": "", "stamp": "", "tally": 0})
	await _settle(1.0, 6)
	for e2: Array in views:
		(e2[0] as MenuModelView).set_time(0.0)   # the same angle in every cell
	await _settle(0.3, 3)
	if _headless:
		for e3: Array in views:
			print("[shots_store] (headless) tone cell %s" % (e3[0] as MenuModelView).model_key)
	await _shot("13_tone_existing_vs_store")
	grid.queue_free()
	_store.visible = true


## The page opened the way the main menu opens any page (open_screen), over the live menu scene.
func _over_menu() -> void:
	if _store != null and is_instance_valid(_store):
		_store.queue_free()
	_back.visible = false
	var menu: Control = (load(MENU) as PackedScene).instantiate()
	add_child(menu)
	await _settle(4.0, 20)
	if menu.has_method("open_screen"):
		_store = menu.call("open_screen", MenuStore) as MenuStore
	await _settle(2.0, 10)
	await _shot("00_over_menu")
