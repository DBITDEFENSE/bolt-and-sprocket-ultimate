extends Node
## UPDATE 22 section 5 (T-302) headless smoke: main menu -> Customize. Every live tab opens from the Customize list
## (Outfits, Camos, Charms, Kill Stamps, Gestures, Chalk Marks), shows its 3D preview (MenuModelView with a model, and
## the model turns when nudged), refuses a locked item, equips an unlocked one (the preview follows the draft), and
## saves: the profile on disk holds the choice and the identity the squad would get (Net.identity) carries it. The
## Player Card tab still opens its editor. Silent, headless, a scratch profile (some progress granted so there is
## something to equip). Prints "[customize-smoke] ..." and "[customize-smoke] RESULT: PASS/FAIL"; exit code 0/1.

const PROFILE: String = "user://_qa_customize_profile.json"

var _fails: PackedStringArray = []
var _menu: MenuCustomize = null


func _ready() -> void:
	ProfileSave.path = PROFILE
	ProfileSave.profile = ProfileSave.new_profile()
	var p: Dictionary = ProfileSave.profile
	var th: Array = ProfileSave.dossier_thresholds()
	p["dossiers"] = {"dutch": int(th[4]), "peg": int(th[2])}   # Dutch level 5, Peg level 3
	p["weapon_kills"] = {"m1911": 1200, "thompson": 80}
	p["xp"] = ProfileSave.total_for_rank(30, ProfileSave.curve())   # rank 30: a few charms and inks
	ProfileSave.reset_unlock_context()
	Net.invalidate_identity()
	_run.call_deferred()


func _note(m: String) -> void:
	print("[customize-smoke] " + m)


func _check(ok: bool, what: String) -> void:
	if ok:
		_note("ok: " + what)
	else:
		_fails.append(what)
		_note("FAIL: " + what)


func _frames(n: int) -> void:
	for i: int in n:
		await get_tree().process_frame


func _page(label: String) -> MenuCosmetics:
	var b: Button = _menu.content.find_child(label.replace(" ", ""), true, false) as Button
	_check(b != null and not b.disabled, "%s is listed and live" % label)
	if b == null:
		return null
	b.pressed.emit()
	await _frames(3)
	var pg: MenuCosmetics = null
	for ch: Node in _menu.get_children():
		if ch is MenuCosmetics:
			pg = ch
	_check(pg != null, "%s opens its page" % label)
	if pg != null:
		_check(pg.view != null and pg.view.model != null, "%s: the 3D preview shows a model (%s)" % [label, pg.view.model_key if pg.view != null else "-"])
		if pg.view != null:
			var y0: float = pg.view.user_yaw
			pg.view.nudge(0.5)
			_check(absf(pg.view.user_yaw - y0) > 0.4 and pg.view.interactive, "%s: the preview turns" % label)
	return pg


func _close(pg: MenuCosmetics) -> void:
	pg.close()
	await _frames(20)
	if is_instance_valid(pg):
		pg.queue_free()
		await _frames(2)


func _run() -> void:
	_menu = MenuCustomize.new()
	add_child(_menu)
	await _frames(3)
	# --- Outfits
	var pg: MenuCosmetics = await _page("Outfits")
	if pg != null:
		pg._pick_survivor("dutch")
		await _frames(2)
		_check(not pg.choose("outfit", "outfit_dutch_mastery"), "outfits: a locked outfit is refused")
		_check(pg.choose("outfit", "outfit_dutch_night"), "outfits: Dutch's Night Raid (dossier 5) equips")
		await _frames(2)
		_check(pg.view.model_key.contains("outfit_dutch_night"), "outfits: the preview wears it (%s)" % pg.view.model_key)
		var grid: Node = pg.content.find_child("Grid_outfit", true, false)
		var locked: Button = grid.find_child("Pick_outfit_dutch_mastery", true, false) as Button if grid != null else null
		_check(locked != null and locked.disabled and locked.get_parent().find_child("Rule", true, false) != null, "outfits: a locked one is greyed with its rule")
		pg._pick_survivor("peg")
		await _frames(2)
		_check(pg.choose("outfit", "outfit_peg_winter"), "outfits: Peg's Highland Winter equips")
		pg.save()
		await _frames(2)
		_check(ProfileSave.outfit_of("dutch") == "outfit_dutch_night" and ProfileSave.outfit_of("peg") == "outfit_peg_winter", "outfits: saved in the profile")
		_check(str(Net.identity(Net.local_player_id())["outfits"]["dutch"]) == "outfit_dutch_night", "outfits: the identity carries it")
		await _close(pg)
	# --- Camos
	pg = await _page("Camos")
	if pg != null:
		pg.pick_weapon("m1911")
		await _frames(2)
		_check(not pg.choose("camo", "nachtglas"), "camos: an unearned camo is refused")
		_check(pg.choose("camo", "olive_drab"), "camos: Olive Drab (earned) equips on the M1911")
		await _frames(2)
		_check(pg.view.model != null and str(pg.view.model.get_meta("camo", "")) == "olive_drab", "camos: the preview gun wears it")
		pg.save()
		await _frames(2)
		_check(ProfileSave.equipped_camo(&"m1911") == &"olive_drab", "camos: saved")
		_check(str(Net.identity(Net.local_player_id())["weapons"]["m1911"]["camo"]) == "olive_drab", "camos: the identity carries it")
		await _close(pg)
	# --- Charms
	pg = await _page("Charms")
	if pg != null:
		pg.pick_weapon("thompson")
		await _frames(2)
		_check(not pg.choose("charm", "charm_pocket_compass"), "charms: a locked charm is refused")
		_check(pg.choose("charm", "charm_dog_tag"), "charms: the dog tag equips on the Thompson")
		await _frames(2)
		_check(pg.view.model != null and pg.view.model.get_node_or_null(WeaponCosmetics.CHARM_NODE) != null, "charms: it hangs on the preview gun")
		pg.save()
		await _frames(2)
		_check(str(ProfileSave.weapon_cosmetic(&"thompson")["charm"]) == "charm_dog_tag", "charms: saved")
		await _close(pg)
	# --- Kill Stamps
	pg = await _page("Kill Stamps")
	if pg != null:
		pg.pick_weapon("m1911")
		await _frames(2)
		_check(not pg.choose("stamp", "stamp_gilt"), "stamps: a locked ink is refused")
		_check(pg.choose("stamp", "stamp_red"), "stamps: red ink equips on the M1911")
		await _frames(2)
		var ta: MeshInstance3D = pg.view.model.get_node_or_null(WeaponCosmetics.TALLY_NODE) as MeshInstance3D if pg.view.model != null else null
		_check(ta != null and int(ta.get_meta("marks")) == WeaponCosmetics.tally_marks(1200, true), "stamps: the tally is on the preview gun")
		pg.save()
		await _frames(2)
		var w: Dictionary = Net.identity(Net.local_player_id())["weapons"]["m1911"]
		_check(str(w["stamp"]) == "stamp_red" and int(w["tally"]) == 1200, "stamps: the identity carries the ink and the tally")
		await _close(pg)
	# --- Gestures
	pg = await _page("Gestures")
	if pg != null:
		var last: String = ""
		for gr: Dictionary in Cosmetics.rows("gesture"):   # the last one this profile has (T-304 added locked ones)
			if ProfileSave.cosmetic_unlocked("gesture", str(gr["id"])):
				last = str(gr["id"])
		_check(pg.choose_gesture(0, last), "gestures: slot 1 takes %s" % last)
		_check(pg.content.find_child("Slot3", true, false) != null, "gestures: four slots")
		pg.save()
		await _frames(2)
		_check(str((ProfileSave.profile["gestures"] as Array)[0]) == last, "gestures: saved")
		await _close(pg)
	# --- Chalk Marks
	pg = await _page("Chalk Marks")
	if pg != null:
		var cm: String = str((Cosmetics.rows("chalk")[0] as Dictionary)["id"])
		_check(pg.choose("chalk", cm), "chalk: %s equips" % cm)
		await _frames(2)
		_check(pg.view.model_key.begins_with("chalk|"), "chalk: the wall shows the mark")
		pg.save()
		await _frames(2)
		_check(str(ProfileSave.profile["chalk"]) == cm, "chalk: saved")
		await _close(pg)
	# --- the file on disk
	var disk: Variant = JSON.parse_string(FileAccess.get_file_as_string(PROFILE))
	_check(disk is Dictionary and str(((disk as Dictionary).get("outfits", {}) as Dictionary).get("dutch", "")) == "outfit_dutch_night", "the saved file holds the outfit")
	_check(disk is Dictionary and ((disk as Dictionary).get("weapon_cosmetics", {}) as Dictionary).has("m1911"), "the saved file holds the weapon cosmetics")
	# --- Player Card still opens
	var pc: Button = _menu.content.find_child("PlayerCard", true, false) as Button
	if pc != null:
		pc.pressed.emit()
		await _frames(3)
		var ed: bool = false
		for ch: Node in _menu.get_children():
			if ch is MenuCardEditor:
				ed = true
		_check(ed, "Player Card opens its editor")
	_finish()


func _finish() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(PROFILE))
	_note("RESULT: %s%s" % ["PASS" if _fails.is_empty() else "FAIL", "" if _fails.is_empty() else " (%d: %s)" % [_fails.size(), "; ".join(_fails)]])
	get_tree().quit(0 if _fails.is_empty() else 1)
