extends Node
## UPDATE 30 (T-399, docs/STORE.md) headless smoke: the Store through its real page. A scratch profile plays a tracked
## match (the earn hook pays Coupons and the After-Action summary carries them), opens the Store, is told how much is
## missing for something dear, buys a Kill Stamp ink through Buy and the confirm, equips it and sees it on the preview
## gun; plays more, buys a camo and an outfit and wears them; Customize shows a store item locked with "In the Store"
## and its link opens the Store on that item; then the profile is read back from disk as after a restart: still owned,
## still worn, the wallet and the ledger agree. Silent, headless, a _qa_ profile.
## Prints "[store-smoke] ..." and "[store-smoke] RESULT: PASS/FAIL"; exit code 0/1.

const PROFILE: String = "user://_qa_store_profile.json"
const MAP: StringName = &"map00_crossroads"

var _fails: PackedStringArray = []
var _store: MenuStore = null


func _ready() -> void:
	ProfileSave.path = PROFILE
	ProfileSave.profile = ProfileSave.new_profile()
	ProfileSave.reset_unlock_context()
	StoreBackend.use(null)
	Net.invalidate_identity()
	_run.call_deferred()


func _note(m: String) -> void:
	print("[store-smoke] " + m)


func _check(ok: bool, what: String) -> void:
	if ok:
		_note("ok: " + what)
	else:
		_fails.append(what)
		_note("FAIL: " + what)


func _frames(n: int) -> void:
	for i: int in n:
		await get_tree().process_frame


## One tracked match to `round_n` with `challenges` finished: the game's own match start and match end.
func _play(round_n: int, challenges: int) -> Dictionary:
	GameState.map_id = MAP
	GameState.character_id = &"dutch"
	GameState.stats[&"round"] = 1
	ProfileSave._on_match_started(MAP)
	GameState.stats[&"round"] = round_n
	for i: int in challenges:
		(ProfileSave.cur_match["challenges"] as Array).append("Smoke challenge %d" % i)
	ProfileSave.finish_match()
	GameState.stats[&"round"] = 1
	var c: Variant = ProfileSave.last_summary.get("coupons", {})
	return c if c is Dictionary else {}


func _press(root: Node, node_name: String) -> bool:
	var b: Button = root.find_child(node_name, true, false) as Button
	if b == null or b.disabled:
		return false
	b.pressed.emit()
	return true


## Tab -> item -> Buy -> Yes, through the page's own buttons. True when the wallet then paid exactly the price shown.
func _buy(shelf: String, item: String) -> bool:
	var b: StoreBackend = StoreBackend.current()
	var price: int = b.price(item)
	var before: int = b.wallet()
	if not _press(_store, "Tab_" + shelf):
		return false
	await _frames(3)
	if not _press(_store.content, "Item_" + item):
		return false
	await _frames(2)
	if not _press(_store, "Buy"):
		return false
	await _frames(2)
	if _store.find_child("Confirm", true, false) == null:
		return false
	var ok: bool = _press(_store, "ConfirmYes")
	await _frames(3)
	return ok and b.owns(item) and b.wallet() == before - price and price > 0


func _run() -> void:
	var b: StoreBackend = StoreBackend.current()
	# --- earn: a match pays the wallet
	_check(b.wallet() == 0, "a new profile starts with an empty wallet")
	var c: Dictionary = _play(11, 1)
	_check(int(c.get("total", 0)) == 110 and b.wallet() == 110, "a match to round 11 with one challenge pays 110 on the day's first match (%s, wallet %d)" % [c.get("total", "-"), b.wallet()])
	_check(AfterAction.trim_summary(ProfileSave.last_summary).get("coupons", null) == null, "the Coupons line is not part of what goes to the squad")
	c = _play(11, 1)
	_check(int(c.get("total", 0)) == 80 and b.wallet() == 190, "the second match of the day pays 80 (wallet %d)" % b.wallet())
	# --- open the Store
	_store = MenuStore.new()
	add_child(_store)
	await _frames(4)
	_check(_store.shelf_kind == "featured" and _store.content.find_child("Grid", true, false) != null, "the Store opens on Featured")
	_check(_store.badge != null and _store.badge.shown == 190, "the wallet badge shows 190")
	_check(_store.view != null and _store.view.model != null, "the preview shows a model (%s)" % (_store.view.model_key if _store.view != null else "-"))
	for kind: String in ["camo", "outfit", "stamp", "chalk", "bundle", "weapon"]:
		_check(_store.find_child("Tab_" + kind, true, false) != null, "a tab for %s" % kind)
	# --- something dear: it says how much is missing and Buy is off
	_press(_store, "Tab_outfit")
	await _frames(3)
	_press(_store.content, "Item_store_outfit_wren_greenwood")
	await _frames(2)
	var lack: Label = _store.find_child("NotEnough", true, false) as Label
	var short: int = b.price("store_outfit_wren_greenwood") - b.wallet()
	_check(lack != null and short > 0 and lack.text.contains("%d Coupons more" % short), "not enough: it says %d more (%s)" % [short, lack.text if lack != null else "-"])
	var buy: Button = _store.find_child("Buy", true, false) as Button
	_check(buy != null and buy.disabled, "and Buy is off")
	_check(_store.view.model_key.contains("outfit_wren_greenwood"), "the outfit is shown on Wren before you buy (%s)" % _store.view.model_key)
	# --- the Weapons shelf says coming soon
	_press(_store, "Tab_weapon")
	await _frames(3)
	_check(_store.content.find_child("ComingSoon", true, false) != null and _store.content.find_child("Grid", true, false) == null, "Weapons: coming soon, nothing to buy")
	# --- buy a Kill Stamp ink (180), equip it, see it on the gun
	_check(await _buy("stamp", "store_stamp_sea_glass"), "the ink is bought through Buy and the confirm")
	var last: Dictionary = b.ledger()[b.ledger().size() - 1]
	_check(str(last["kind"]) == "buy" and str(last["ref"]) == "store_stamp_sea_glass" and int(last["balance"]) == b.wallet(), "the ledger has the purchase (wallet %d)" % b.wallet())
	_check(_store.find_child("Owned", true, false) != null, "the page says Owned")
	_check(_press(_store, "Equip"), "Equip is offered")
	await _frames(3)
	var w: String = _store.weapon_for("store_stamp_sea_glass")
	_check(str(ProfileSave.weapon_cosmetic(StringName(w))["stamp"]) == "stamp_store_sea_glass", "the ink is on the %s in the profile" % w)
	var tally: MeshInstance3D = _store.view.model.get_node_or_null(WeaponCosmetics.TALLY_NODE) as MeshInstance3D if _store.view.model != null else null
	_check(tally != null, "the preview gun carries the tally in that ink")
	_check(str(Net.identity(Net.local_player_id())["weapons"][w]["stamp"]) == "stamp_store_sea_glass", "the squad's copy of you carries it")
	# --- play a week, buy a camo and an outfit, wear them
	for i: int in 18:
		_play(13, 1)
	_note("after 18 more matches the wallet holds %d" % b.wallet())
	_check(await _buy("camo", "store_camo_sea_lane"), "the camo is bought")
	_check(_press(_store, "Equip"), "the camo is equipped")
	await _frames(3)
	var cw: String = _store.weapon_for("store_camo_sea_lane")
	_check(ProfileSave.equipped_camo(StringName(cw)) == &"camo_store_sea_lane", "the camo is on the %s" % cw)
	_check(_store.view.model != null and str(_store.view.model.get_meta("camo", "")) == "camo_store_sea_lane", "the preview gun wears it")
	_check(await _buy("outfit", "store_outfit_dutch_coastal"), "the outfit is bought")
	_check(_press(_store, "Equip"), "the outfit is worn")
	await _frames(3)
	_check(ProfileSave.outfit_of("dutch") == "outfit_dutch_coastal", "Dutch wears Coastal Patrol")
	_check(_store.view.model_key.contains("outfit_dutch_coastal"), "and the preview shows him in it (%s)" % _store.view.model_key)
	# a second press of Buy on something owned is not possible: the page offers no Buy
	_check(_store.find_child("Buy", true, false) == null, "an owned item has no Buy")
	var wallet_then: int = b.wallet()
	_check(bool(b.purchase("store_outfit_dutch_coastal").get("already", false)) and b.wallet() == wallet_then, "and buying it again by hand charges nothing")
	# --- the bundle: the owned part comes off the price
	_press(_store, "Tab_bundle")
	await _frames(3)
	_press(_store.content, "Item_store_bundle_squad_colours")
	await _frames(2)
	_check(b.price("store_bundle_squad_colours") < StoreCatalog.base_price("store_bundle_squad_colours", []), "the bundle costs less with Dutch's outfit owned (%d)" % b.price("store_bundle_squad_colours"))
	_store.close()
	await _frames(20)
	if is_instance_valid(_store):
		_store.queue_free()
	await _frames(2)
	# --- Customize: a store item is locked with "In the Store" and a way there
	var cz: MenuCosmetics = MenuCosmetics.new("chalk")
	add_child(cz)
	await _frames(4)
	var locked: Button = cz.content.find_child("Pick_chalk_store_star", true, false) as Button
	var rule: Label = locked.get_parent().find_child("Rule", true, false) as Label if locked != null else null
	_check(locked != null and locked.disabled and rule != null and rule.text == "In the Store", "Customize: a chalk mark from the Store is locked and says In the Store")
	var link: Button = cz.content.find_child("ToStore_chalk_store_star", true, false) as Button
	_check(link != null, "Customize: it has a way to the Store")
	var owned_pick: Button = null
	var cz2: MenuCosmetics = MenuCosmetics.new("outfit")
	add_child(cz2)
	await _frames(4)
	cz2._pick_survivor("dutch")
	await _frames(2)
	owned_pick = cz2.content.find_child("Pick_outfit_dutch_coastal", true, false) as Button
	_check(owned_pick != null and not owned_pick.disabled, "Customize: the bought outfit is open there")
	cz2.queue_free()
	if link != null:
		link.pressed.emit()
		await _frames(4)
		var opened: MenuStore = cz.get_node_or_null("Store") as MenuStore
		_check(opened != null and opened.selected == "store_chalk_star" and opened.shelf_kind == "chalk", "the link opens the Store on that item")
		if opened != null:
			_check(opened.view.model_key == "chalk|chalk_store_star", "the chalk mark is shown on a wall (%s)" % opened.view.model_key)
			opened.queue_free()
	cz.queue_free()
	await _frames(2)
	# --- restart: the file on disk, read back by a fresh backend
	var wallet_before: int = b.wallet()
	var owned_before: Array = b.owned().duplicate()
	ProfileSave.profile = {}
	StoreBackend.use(null)
	ProfileSave.load_profile()
	ProfileSave.reset_unlock_context()
	b = StoreBackend.current()
	_check(int(ProfileSave.profile.get("version", 0)) == ProfileSave.CURRENT_VERSION, "after a restart the profile is v%d" % ProfileSave.CURRENT_VERSION)
	_check(b.wallet() == wallet_before, "after a restart the wallet is the same (%d)" % b.wallet())
	_check(b.owned() == owned_before and b.owns("store_camo_sea_lane") and b.owns("store_outfit_dutch_coastal") and b.owns("store_stamp_sea_glass"), "still owned: %s" % ", ".join(PackedStringArray(b.owned())))
	_check(ProfileSave.outfit_of("dutch") == "outfit_dutch_coastal" and ProfileSave.equipped_camo(StringName(cw)) == &"camo_store_sea_lane", "still worn")
	_check(ProfileSave.cosmetic_unlocked("outfit", "outfit_dutch_coastal") and not ProfileSave.cosmetic_unlocked("outfit", "outfit_peg_desert"), "the evaluator agrees: owned is open, the rest is not")
	var sum: int = 0
	for e: Variant in b.ledger():
		sum += int((e as Dictionary)["delta"])
	_check(sum == b.wallet(), "the ledger adds up to the wallet (%d lines)" % b.ledger().size())
	_check(not FileAccess.file_exists(ProfileSave.PATH) or ProfileSave.path != ProfileSave.PATH, "the owner's own save was never the target")
	_finish()


func _finish() -> void:
	for suffix: String in ["", ".bak1", ".bak2", ".bak3", ".tmp", ".pre_import", ".corrupt"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(PROFILE + suffix))
	StoreBackend.use(null)
	_note("RESULT: %s%s" % ["PASS" if _fails.is_empty() else "FAIL", "" if _fails.is_empty() else " (%d: %s)" % [_fails.size(), "; ".join(_fails)]])
	get_tree().quit(0 if _fails.is_empty() else 1)
