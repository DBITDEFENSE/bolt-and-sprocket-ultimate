extends GutTest
## UPDATE 32 (T-405, docs/u32/t405_moment_cards.md): a best moment made into a custom calling card or emblem in the
## Store. The shelf lists moments with a picture only; a purchase charges once and makes the file and the profile
## item; a second click charges nothing; a missing or broken still refuses without charging; the price check; the cap;
## delete (no refund); equip and the local draw source; the stand-in on every outgoing path (a custom id never
## leaves the PC) and the sanitizers as they were; a broken file falls back; the crop sizes and aspect; and nothing
## under the real user://moments/, user://custom_cards/ or the real profile is touched.
##
## Every still is made here: a generated Image saved as a JPEG in this test's own temp folder.

const ROOT_FMT: String = "user://_test_u32_cards_%d/"

var _root: String = ""
var _saved_path: String = ""
var _saved_setting: Variant = true
var _b: LocalStoreBackend = null
var _real_before: Dictionary = {}


func before_all() -> void:
	_real_before = _real_state()
	_saved_path = ProfileSave.path
	_saved_setting = GLSettings.values.get("save_moments", true)
	_root = ROOT_FMT % OS.get_process_id()
	ProfileSave.path = "user://_test_u32_cards_profile_%d.json" % OS.get_process_id()


func before_each() -> void:
	_wipe(_root)
	DirAccess.make_dir_recursive_absolute(_root + "moments/")
	CustomCards.dir_override = _root + "cards/"
	CustomCards.moments_root_override = _root + "moments/"
	CustomCards.clear_cache()
	PlayerCard.clear_cache()
	Cosmetics.reload()
	StoreCatalog.reload()
	StoreCatalog.dev_override = 0
	ProfileSave.profile = ProfileSave.new_profile()
	ProfileSave.cur_match = {}
	ProfileSave.practice = false
	ProfileSave.reset_unlock_context()
	GLSettings.values["save_moments"] = true
	_b = LocalStoreBackend.new()
	_b.save_after = false
	_b.now_override = 1800000000
	_b.date_override = {"year": 2026, "month": 12, "day": 9}
	StoreBackend.use(_b)
	Net.invalidate_identity()


func after_each() -> void:
	StoreBackend.use(null)
	StoreCatalog.dev_override = -1
	CustomCards.dir_override = ""
	CustomCards.moments_root_override = ""
	CustomCards.clear_cache()
	PlayerCard.clear_cache()
	GLSettings.values["save_moments"] = _saved_setting
	Net.invalidate_identity()


func after_all() -> void:
	_wipe(_root)
	for suffix: String in ["", ".bak1", ".bak2", ".bak3", ".tmp"]:
		if FileAccess.file_exists(ProfileSave.path + suffix):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(ProfileSave.path + suffix))
	ProfileSave.path = _saved_path
	ProfileSave.profile = ProfileSave.new_profile()
	Net.invalidate_identity()


# ================================================================== helpers

## A still: the top third red, the middle green, the bottom blue, and a white left quarter (so every crop position
## has a colour of its own to check).
func _still(path: String, size: Vector2i = Vector2i(1280, 720)) -> void:
	var img: Image = Image.create(size.x, size.y, false, Image.FORMAT_RGB8)
	img.fill_rect(Rect2i(0, 0, size.x, size.y / 3), Color(0.85, 0.1, 0.1))
	img.fill_rect(Rect2i(0, size.y / 3, size.x, size.y / 3), Color(0.1, 0.8, 0.1))
	img.fill_rect(Rect2i(0, 2 * size.y / 3, size.x, size.y - 2 * size.y / 3), Color(0.1, 0.1, 0.85))
	img.fill_rect(Rect2i(0, 0, size.x / 4, size.y), Color(0.95, 0.95, 0.95))
	assert_eq(img.save_jpg(path, 0.9), OK, "the test still is written")


## A match folder with match.json; each moment {file, line, picture (true: a JPEG is written)}.
func _match(match_id: String, map_name: String, rows: Array) -> String:
	var dir: String = _root + "moments/" + match_id + "/"
	DirAccess.make_dir_recursive_absolute(dir)
	var ms: Array = []
	for r: Dictionary in rows:
		if bool(r.get("picture", true)) and str(r["file"]) != "" and not str(r["file"]).contains(".."):
			_still(dir + str(r["file"]))
		ms.append({"file": str(r["file"]), "kind": "takedown", "round": 7, "seconds": 120.0, "score": 50.0, "line": str(r.get("line", ""))})
	var rec: Dictionary = {"v": 1, "match_id": match_id, "map_id": "map00_crossroads", "map_name": map_name, "date": "2026-12-08 21:14:03",
		"round": 9, "moments": ms}
	var f: FileAccess = FileAccess.open(dir + "match.json", FileAccess.WRITE)
	f.store_string(JSON.stringify(rec))
	f.close()
	return dir


func _one_moment() -> Dictionary:
	_match("20261208_211403_map00_crossroads", "Crossroads Inn", [{"file": "01_takedown.jpg", "line": "A takedown at the Inn doors, round 7"}])
	var list: Array = CustomCards.list_moments()
	assert_eq(list.size(), 1)
	return list[0] if not list.is_empty() else {}


func _give(n: int) -> void:
	StoreWallet.credit(ProfileSave.profile, n, "earn", "test", 1)


func _wipe(dir: String) -> void:
	if not dir.begins_with("user://_test_u32_cards_"):
		return
	var d: DirAccess = DirAccess.open(dir)
	if d == null:
		return
	for sub: String in d.get_directories():
		_wipe(dir.path_join(sub) + "/")
	for f: String in d.get_files():
		d.remove(f)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(dir))


## What exists of the owner's real things (read only): the moments and custom folders' file lists, the profile's time.
func _real_state() -> Dictionary:
	var out: Dictionary = {}
	for root: String in [MatchMoments.REAL_ROOT, CustomCards.REAL_DIR]:
		var names: Array = []
		var d: DirAccess = DirAccess.open(root)
		if d != null:
			for sub: String in d.get_directories():
				names.append(sub + "/")
				var sd: DirAccess = DirAccess.open(root.path_join(sub))
				if sd != null:
					for f: String in sd.get_files():
						names.append(sub + "/" + f + ":" + str(FileAccess.get_modified_time(root.path_join(sub).path_join(f))))
			for f2: String in d.get_files():
				names.append(f2 + ":" + str(FileAccess.get_modified_time(root.path_join(f2))))
		names.sort()
		out[root] = names
	out["profile"] = FileAccess.get_modified_time(ProfileSave.PATH) if FileAccess.file_exists(ProfileSave.PATH) else -1
	return out


func _card_px(img: Image, at: Vector2i) -> Color:
	var c: Image = img.duplicate()
	c.convert(Image.FORMAT_RGBA8)
	return c.get_pixelv(at)


func _near(a: Color, b: Color, tol: float = 0.12) -> bool:
	return absf(a.r - b.r) < tol and absf(a.g - b.g) < tol and absf(a.b - b.b) < tol


# ================================================================== the shelf's list

func test_shelf_lists_only_moments_with_pictures_newest_first() -> void:
	_match("20261201_100000_map01_kaltenbrunn", "Kaltenbrunn", [
		{"file": "01_multikill.jpg", "line": "Older, with a picture"},
		{"file": "02_boss_kill.jpg", "line": "Its file was pruned", "picture": false},
		{"file": "../escape.jpg", "line": "Climbs out of its folder"}])
	_match("20261208_211403_map00_crossroads", "Crossroads Inn", [
		{"file": "", "line": "A headless record without a still"},
		{"file": "03_takedown.jpg", "line": "Newer, with a picture"}])
	var list: Array = CustomCards.list_moments()
	assert_eq(list.size(), 2, "only the two moments with a picture")
	assert_eq(str(list[0]["line"]), "Newer, with a picture", "the newest match first")
	assert_eq(str(list[0]["map_name"]), "Crossroads Inn")
	assert_eq(str(list[0]["date"]), "2026-12-08", "the match's day")
	assert_eq(str(list[1]["line"]), "Older, with a picture")
	assert_eq(str(list[0]["key"]), "20261208_211403_map00_crossroads/03_takedown.jpg")


func test_shelf_says_how_to_get_one_and_when_the_switch_is_off() -> void:
	var page: MenuStore = MenuStore.new(MenuStore.MOMENTS)
	add_child_autofree(page)
	await wait_process_frames(3)
	assert_eq(page.shelf_kind, MenuStore.MOMENTS, "it opens on Your Moments")
	var none: Label = page.content.find_child("NoMoments", true, false) as Label
	assert_not_null(none, "with no moment it says how to get one")
	if none != null:
		assert_string_contains(none.text, "Play a match")
	assert_null(page.find_child("Buy", true, false), "and sells nothing")
	assert_null(page.content.find_child("MomentsOff", true, false), "the switch is on")
	GLSettings.values["save_moments"] = false
	page.rebuild(true)
	await wait_process_frames(2)
	assert_not_null(page.content.find_child("MomentsOff", true, false), "with Save my best moments off it says so")
	await wait_process_frames(2)


func test_the_page_previews_the_crop_and_buys_through_the_confirm() -> void:
	_one_moment()
	_give(1000)
	var page: MenuStore = MenuStore.new(MenuStore.MOMENTS)
	add_child_autofree(page)
	await wait_process_frames(3)
	assert_not_null(page.content.find_child("Moment_0", true, false), "the moment is on the shelf")
	var tr: TextureRect = page.find_child("CropPreview", true, false) as TextureRect
	assert_not_null(tr, "the crop is previewed")
	if tr != null:
		assert_eq(Vector2i(tr.texture.get_size()), Vector2i(500, 100), "a card crop in the card's 5:1 shape")
	page.pick_make_kind("emblem")
	tr = page.find_child("CropPreview", true, false) as TextureRect
	if tr != null:
		assert_eq(Vector2i(tr.texture.get_size()), Vector2i(200, 200), "an emblem crop is square")
	assert_eq(page.crop, "centre", "the emblem's default crop")
	page.pick_crop("right")
	assert_eq(page.crop, "right")
	page.pick_make_kind("calling_card")
	assert_eq(page.crop, "middle", "the card's default crop: a little above the centre")
	(page.find_child("Buy", true, false) as Button).pressed.emit()
	var ask: Label = page.find_child("Confirm", true, false) as Label
	assert_not_null(ask, "the confirm box")
	if ask != null:
		assert_string_contains(ask.text, "500 Coupons")
		assert_string_contains(ask.text, "Field Photo")
	assert_eq(page.confirm_price, 500, "the price the confirm shows is the price fixed")
	var res: Dictionary = page.buy_confirmed()
	assert_true(bool(res["ok"]), "made")
	assert_eq(int(res["charged"]), 500)
	assert_eq(_b.wallet(), 500)
	assert_not_null(page.find_child("Owned", true, false), "the page says Made")
	assert_true(page.equip_custom(str(res["made"])), "it can be worn from the page")
	assert_eq(str(ProfileSave.profile["equipped"]["calling_card"]), str(res["made"]))
	await wait_process_frames(3)   # the page's deferred focus and freed panel rows settle before the page goes


# ================================================================== buying

func test_a_purchase_charges_once_and_makes_the_file_and_the_item() -> void:
	var m: Dictionary = _one_moment()
	_give(1000)
	var res: Dictionary = _b.make_custom(CustomCards.request_for(m, "calling_card", "middle"), 500)
	assert_true(bool(res["ok"]), "made: %s" % str(res))
	assert_eq(str(res["reason"]), "")
	assert_eq(int(res["charged"]), 500)
	assert_eq(_b.wallet(), 500, "charged once")
	var id: String = str(res["made"])
	assert_eq(id, "custom_card_1", "a stable id")
	var it: Dictionary = CustomCards.item(ProfileSave.profile, id)
	assert_eq(str(it["kind"]), "calling_card")
	assert_eq(str(it["line"]), "A takedown at the Inn doors, round 7")
	assert_eq(str(it["date"]), "2026-12-08")
	assert_eq(str(it["made"]), "2026-12-09")
	assert_eq(str(it["map_name"]), "Crossroads Inn")
	var path: String = CustomCards.path_of(it)
	assert_true(path.begins_with(_root + "cards/"), "copied into the custom folder, not under moments/")
	assert_true(FileAccess.file_exists(path), "the file is there")
	var img: Image = CustomCards.load_still(path)
	assert_not_null(img)
	if img != null:
		assert_eq(img.get_size(), Vector2i(1000, 200), "at the size the game draws a card")
	var last: Dictionary = _b.ledger()[_b.ledger().size() - 1]
	assert_eq(str(last["kind"]), "buy")
	assert_eq(str(last["ref"]), id)
	assert_eq(int(last["delta"]), -500)
	# an emblem of the same moment is another item
	var em: Dictionary = _b.make_custom(CustomCards.request_for(m, "emblem", "centre"), 300)
	assert_true(bool(em["ok"]))
	assert_eq(str(em["made"]), "custom_emblem_2")
	assert_eq(_b.wallet(), 200)
	var eimg: Image = CustomCards.image("custom_emblem_2")
	assert_not_null(eimg)
	if eimg != null:
		assert_eq(eimg.get_size(), Vector2i(256, 256), "an emblem at 256 x 256, not the 1280 px still")


func test_a_second_click_does_not_charge_again() -> void:
	var m: Dictionary = _one_moment()
	_give(1000)
	var req: Dictionary = CustomCards.request_for(m, "calling_card", "high")
	var first: Dictionary = _b.make_custom(req, 500)
	var again: Dictionary = _b.make_custom(req, 500)
	assert_true(bool(again["ok"]))
	assert_true(bool(again["already"]), "already made")
	assert_eq(int(again["charged"]), 0, "nothing charged")
	assert_eq(str(again["made"]), str(first["made"]), "names the first one")
	assert_eq(_b.wallet(), 500)
	assert_eq(CustomCards.count(ProfileSave.profile), 1, "one item")
	assert_eq(_b.ledger().size(), 2, "the credit and one purchase")


func test_a_missing_or_broken_still_refuses_without_charging() -> void:
	var m: Dictionary = _one_moment()
	_give(1000)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(str(m["path"])))
	var res: Dictionary = _b.make_custom(CustomCards.request_for(m, "calling_card", "middle"), 500)
	assert_false(bool(res["ok"]))
	assert_eq(str(res["reason"]), "missing")
	assert_eq(_b.wallet(), 1000, "nothing taken")
	assert_eq(CustomCards.count(ProfileSave.profile), 0, "nothing made")
	assert_false(DirAccess.dir_exists_absolute(_root + "cards/") and not DirAccess.get_files_at(_root + "cards/").is_empty(), "no file")
	var f: FileAccess = FileAccess.open(str(m["path"]), FileAccess.WRITE)
	f.store_string("not a picture at all")
	f.close()
	res = _b.make_custom(CustomCards.request_for(m, "emblem", "left"), 300)
	assert_eq(str(res["reason"]), "missing", "an unreadable still too")
	assert_eq(_b.wallet(), 1000)


func test_the_price_check_and_not_enough() -> void:
	var m: Dictionary = _one_moment()
	_give(400)
	var res: Dictionary = _b.make_custom(CustomCards.request_for(m, "calling_card", "middle"), 450)
	assert_eq(str(res["reason"]), "price", "the confirm showed another price")
	assert_eq(int(res["price"]), 500)
	res = _b.make_custom(CustomCards.request_for(m, "calling_card", "middle"), 500)
	assert_eq(str(res["reason"]), "funds")
	assert_eq(int(res["short"]), 100)
	assert_eq(_b.wallet(), 400)
	assert_eq(CustomCards.count(ProfileSave.profile), 0)
	assert_eq(_b.make_custom({"moment": m, "kind": "outfit", "crop": "middle"})["reason"], "unknown")
	res = _b.make_custom(CustomCards.request_for(m, "emblem", "centre"))
	assert_true(bool(res["ok"]), "an emblem is cheaper: 300 of 400")
	assert_eq(_b.wallet(), 100)


func test_the_cap() -> void:
	var m: Dictionary = _one_moment()
	_give(5000)
	assert_eq(CustomCards.cap(), 24, "store.json moments.cap")
	for i: int in CustomCards.cap():
		CustomCards.add(ProfileSave.profile, {"id": "custom_emblem_%d" % (i + 1), "kind": "emblem", "file": "custom_emblem_%d.jpg" % (i + 1),
			"source": "x%d" % i, "n": i + 1})
	var res: Dictionary = _b.make_custom(CustomCards.request_for(m, "calling_card", "middle"), 500)
	assert_false(bool(res["ok"]))
	assert_eq(str(res["reason"]), "cap")
	assert_eq(int(res["cap"]), 24)
	assert_eq(_b.wallet(), 5000, "nothing taken")
	CustomCards.remove(ProfileSave.profile, "custom_emblem_3")
	res = _b.make_custom(CustomCards.request_for(m, "calling_card", "middle"), 500)
	assert_true(bool(res["ok"]), "room again after a delete")
	assert_eq(str(res["made"]), "custom_card_25", "numbers are never reused")


func test_delete_takes_it_off_and_refunds_nothing() -> void:
	var m: Dictionary = _one_moment()
	_give(1000)
	var id: String = str(_b.make_custom(CustomCards.request_for(m, "calling_card", "middle"))["made"])
	var d: Dictionary = MenuCardEditor.draft_from_profile(ProfileSave.profile)
	d["bg"] = id
	MenuCardEditor.apply_draft(ProfileSave.profile, d)
	assert_eq(str(ProfileSave.profile["equipped"]["calling_card"]), id)
	var path: String = CustomCards.path_of(CustomCards.item(ProfileSave.profile, id))
	assert_true(CustomCards.remove(ProfileSave.profile, id))
	assert_false(FileAccess.file_exists(path), "the file is gone")
	assert_false(CustomCards.owns(ProfileSave.profile, id), "the item is gone")
	assert_eq(str(ProfileSave.profile["equipped"]["calling_card"]), "", "off the card: the default shows")
	assert_eq(_b.wallet(), 500, "no refund")
	assert_false(CustomCards.remove(ProfileSave.profile, id), "twice: nothing")
	assert_false(CustomCards.remove(ProfileSave.profile, "card_inn_lamplight"), "a stock card is never deleted")


func test_the_editor_lists_yours_and_deletes_with_a_confirm() -> void:
	var m: Dictionary = _one_moment()
	_give(1000)
	var id: String = str(_b.make_custom(CustomCards.request_for(m, "calling_card", "middle"))["made"])
	var e: MenuCardEditor = MenuCardEditor.new()
	add_child_autofree(e)
	await wait_physics_frames(2)
	var pick: Button = e.content.find_child("Pick_" + id, true, false) as Button
	assert_not_null(pick, "the custom card is in the picker")
	if pick == null:
		return
	assert_false(pick.disabled, "and can be picked")
	assert_not_null(pick.icon, "with its picture")
	assert_not_null(pick.get_parent().find_child("Yours", true, false), "marked as yours")
	pick.pressed.emit()
	assert_eq(str(e.draft["bg"]), id)
	e.save_card()
	assert_eq(str(ProfileSave.profile["equipped"]["calling_card"]), id, "worn")
	(e.content.find_child("DeleteCustom", true, false) as Button).pressed.emit()
	var ask: Label = e.content.find_child("DeleteConfirm", true, false) as Label
	assert_not_null(ask, "a confirm")
	if ask != null:
		assert_string_contains(ask.text, "not refunded")
	assert_true(e.confirm_delete())
	assert_false(CustomCards.owns(ProfileSave.profile, id))
	assert_eq(str(e.draft["bg"]), Cosmetics.default_of("calling_card"), "the draft goes back to the default")
	assert_eq(_b.wallet(), 500)
	await wait_process_frames(3)


# ================================================================== using it, and what leaves the PC

func test_equip_and_the_local_draw_source() -> void:
	var m: Dictionary = _one_moment()
	_give(1000)
	var card: String = str(_b.make_custom(CustomCards.request_for(m, "calling_card", "high"))["made"])
	var em: String = str(_b.make_custom(CustomCards.request_for(m, "emblem", "left"))["made"])
	var d: Dictionary = MenuCardEditor.draft_from_profile(ProfileSave.profile)
	d["bg"] = card
	d["emblem"] = em
	MenuCardEditor.apply_draft(ProfileSave.profile, d)
	assert_eq(str(ProfileSave.profile["equipped"]["calling_card"]), card, "a custom card can be equipped")
	assert_eq(str(ProfileSave.profile["equipped"]["emblem"]), em)
	CustomCards.clear_cache()
	# this screen: the picture
	var local: Dictionary = PlayerIdentity.sanitize(PlayerIdentity.build_local())
	var seen: Dictionary = CustomCards.local_view(local)
	assert_eq(str(seen["card"]["bg"]), card, "the local player's own card is drawn from the custom picture")
	assert_eq(str(seen["card"]["emblem"]), em)
	assert_eq(str(local["card"]["bg"]), CustomCards.STAND_IN["calling_card"], "the identity itself is not changed")
	var ed: Dictionary = MenuCardEditor.identity_for(ProfileSave.profile, d)
	assert_eq(str(ed["card"]["bg"]), card, "the editor's preview shows it")
	var forced: Dictionary = CustomCards.local_view(Net.identity(Net.local_player_id()), true)
	assert_eq(str(forced["card"]["bg"]), card, "PlayerCard.for_pid(local)")
	# the background is the top band of the still (red), the emblem the white left square
	var bg: Image = PlayerCard._background(card, Vector2i(1000, 200), 0)
	assert_true(_near(_card_px(bg, Vector2i(700, 100)), Color(0.85, 0.1, 0.1)), "the card shows the higher band (red): %s" % _card_px(bg, Vector2i(700, 100)))
	var ei: Image = PlayerCard._emblem_art(em, Vector2i(172, 172))
	assert_not_null(ei)
	if ei != null:
		assert_true(_near(_card_px(ei, Vector2i(30, 86)), Color(0.95, 0.95, 0.95)), "the emblem is the left square (white on its left)")
	var tex: Texture2D = PlayerCard.texture(local, "Devin", PlayerCard.Size.LARGE)
	assert_eq(Vector2i(tex.get_size()), PlayerCard.size_px(PlayerCard.Size.LARGE), "the card composes")
	# someone else wearing the stand-in keeps the stand-in on this screen
	var other: Dictionary = local.duplicate(true)
	other["tag"] = "ZZZZ"
	assert_eq(str(CustomCards.local_view(other)["card"]["bg"]), CustomCards.STAND_IN["calling_card"], "another player's Field Photo stays a Field Photo")
	assert_eq(PlayerCard.item_name("calling_card", card), "Your moment: Crossroads Inn")


func test_a_custom_id_never_leaves_the_pc() -> void:
	var m: Dictionary = _one_moment()
	_give(1000)
	var card: String = str(_b.make_custom(CustomCards.request_for(m, "calling_card", "middle"))["made"])
	var em: String = str(_b.make_custom(CustomCards.request_for(m, "emblem", "centre"))["made"])
	ProfileSave.profile["equipped"]["calling_card"] = card
	ProfileSave.profile["equipped"]["emblem"] = em
	Net.invalidate_identity()
	# the raw blob a client sends the host (Net._on_connected, send_identity)
	var raw: Dictionary = PlayerIdentity.build_local()
	assert_eq(str(raw["card"]["bg"]), "card_field_photo", "the co-op identity carries the stand-in card")
	assert_eq(str(raw["card"]["emblem"]), "emblem_field_photo", "and the stand-in emblem")
	# every outgoing shape: the raw blob, the host's own roster row, the lobby row, the friends service's card
	var outgoing: Array = [raw, PlayerIdentity.sanitize(PlayerIdentity.build_local()), PlayerIdentity.sanitize_peer(PlayerIdentity.build_local()),
		PlayerIdentity.lobby_card(PlayerIdentity.sanitize(PlayerIdentity.build_local())), PlayerIdentity.lobby_card(Net.identity(Net.local_player_id())),
		Net.identity(Net.local_player_id()), Friends._my_card()]
	for o: Variant in outgoing:
		var text: String = JSON.stringify(o)
		assert_false(text.contains("custom_"), "no custom id in %s" % text.left(120))
		assert_false(text.contains(".jpg") or text.contains("user://"), "no file or path")
		assert_true(text.contains("card_field_photo"), "the stand-in instead")
	# the stand-ins pass every sanitizer; a custom id arriving from anyone falls back as any unknown id does
	var clean: Dictionary = PlayerIdentity.sanitize(raw)
	assert_eq(str(clean["card"]["bg"]), "card_field_photo")
	assert_eq(str(clean["card"]["emblem"]), "emblem_field_photo")
	var forged: Dictionary = raw.duplicate(true)
	forged["card"]["bg"] = "custom_card_7"
	forged["card"]["emblem"] = "custom_emblem_8"
	var f1: Dictionary = PlayerIdentity.sanitize_peer(forged)
	assert_eq(str(f1["card"]["bg"]), Cosmetics.default_of("calling_card"), "a custom id from a peer is the default")
	assert_eq(str(f1["card"]["emblem"]), Cosmetics.default_of("emblem"))
	var person: Dictionary = FriendsRules.clean_person({"code": "DFGHJKMNP", "name": "Pal", "card": PlayerIdentity.lobby_card(forged)})
	assert_false(person.is_empty(), "a friend row")
	if not person.is_empty():
		assert_eq(str(person["card"]["card"]["bg"]), Cosmetics.default_of("calling_card"), "the friends rows: a custom id is the default")
	var pal: Dictionary = FriendsRules.clean_person({"code": "DFGHJKMNP", "name": "Pal", "card": PlayerIdentity.lobby_card(raw)})
	if not pal.is_empty():
		assert_eq(str(pal["card"]["card"]["bg"]), "card_field_photo", "the friends rows: the stand-in passes")
	var unknown: Dictionary = raw.duplicate(true)
	unknown["card"]["bg"] = "card_no_such_thing"
	assert_eq(str(PlayerIdentity.sanitize(unknown)["card"]["bg"]), Cosmetics.default_of("calling_card"), "an unknown id falls back as before")
	assert_eq(CustomCards.public_id("calling_card", "card_inn_lamplight"), "card_inn_lamplight", "a stock id goes out as itself")


func test_no_network_code_reads_the_equipped_card_but_the_identity_builder() -> void:
	# every outgoing path builds from PlayerIdentity.build_local(); a new reader of profile.equipped in the network
	# code would be a way round the stand-in
	var files: Array = ["res://gravelight/autoload/net.gd"]
	var d: DirAccess = DirAccess.open("res://gravelight/net/")
	assert_not_null(d)
	if d != null:
		for f: String in d.get_files():
			if f.ends_with(".gd"):
				files.append("res://gravelight/net/" + f)
	var readers: Array = []
	for path: Variant in files:
		var text: String = FileAccess.get_file_as_string(str(path))
		if text.contains("\"equipped\"") or text.contains("equipped.calling_card") or text.contains("[\"calling_card\"]"):
			readers.append(str(path).get_file())
	assert_eq(readers, ["player_identity.gd"], "only the identity builder reads the equipped card")
	assert_string_contains(FileAccess.get_file_as_string("res://gravelight/net/player_identity.gd"), "CustomCards.public_id(\"calling_card\"")


func test_the_stand_ins_and_their_rule() -> void:
	for kind: String in CustomCards.KINDS:
		var sid: String = str(CustomCards.STAND_IN[kind])
		assert_true(Cosmetics.known(kind, sid), "%s is a known id" % sid)
		assert_false(CardUnlocks.unlocked(kind, sid), "locked before you make one")
		assert_ne(CardUnlocks.rule_text(kind, sid), "", "it says how")
		for r: Dictionary in Cosmetics.rows(kind):
			assert_false(CustomCards.is_custom_id(str(r["id"])), "no stock id looks custom: %s" % r["id"])
	var m: Dictionary = _one_moment()
	_give(1000)
	_b.make_custom(CustomCards.request_for(m, "emblem", "centre"))
	assert_true(CardUnlocks.unlocked("emblem", "emblem_field_photo"), "an emblem made: the stand-in emblem is yours too")
	assert_true(ProfileSave.cosmetic_unlocked("emblem", "emblem_field_photo"))
	assert_false(CardUnlocks.unlocked("calling_card", "card_field_photo"), "but not the card")
	assert_true(ResourceLoader.exists(PlayerCard.ART_BG % "card_field_photo"), "stock art for the stand-in card")
	assert_true(ResourceLoader.exists(PlayerCard.ART_EMBLEM % "emblem_field_photo"), "and emblem")


func test_a_broken_or_missing_file_falls_back() -> void:
	var m: Dictionary = _one_moment()
	_give(1000)
	var card: String = str(_b.make_custom(CustomCards.request_for(m, "calling_card", "middle"))["made"])
	var em: String = str(_b.make_custom(CustomCards.request_for(m, "emblem", "centre"))["made"])
	var f: FileAccess = FileAccess.open(CustomCards.path_of(CustomCards.item(ProfileSave.profile, card)), FileAccess.WRITE)
	f.store_string("garbage")
	f.close()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(CustomCards.path_of(CustomCards.item(ProfileSave.profile, em))))
	CustomCards.clear_cache()
	PlayerCard.clear_cache()
	assert_null(CustomCards.image(card), "unreadable: no picture")
	assert_null(CustomCards.image(em), "missing: no picture")
	var bg: Image = PlayerCard._background(card, Vector2i(200, 40), 0)
	var stock: Image = PlayerCard._background(Cosmetics.default_of("calling_card"), Vector2i(200, 40), 0)
	assert_eq(bg.get_data(), stock.get_data(), "the card draws as the stock default")
	var e1: Image = PlayerCard._emblem_art(em, Vector2i(64, 64))
	var e2: Image = PlayerCard._emblem_art(Cosmetics.default_of("emblem"), Vector2i(64, 64))
	assert_eq(e1.get_data(), e2.get_data(), "the emblem draws as the stock default")
	ProfileSave.profile["equipped"]["calling_card"] = card
	ProfileSave.profile["equipped"]["emblem"] = em
	var tex: Texture2D = PlayerCard.texture(CustomCards.local_view(PlayerIdentity.sanitize(PlayerIdentity.build_local()), true), "Devin", PlayerCard.Size.MEDIUM)
	assert_not_null(tex, "the whole card still composes")
	assert_not_null(PlayerCard.art_texture("calling_card", card, Vector2i(250, 50)), "the picker thumbnail falls back too")
	assert_null(CustomCards.image("custom_card_99"), "an id the profile does not have: no picture")


func test_crop_sizes_and_aspect() -> void:
	var unit: Array = PlayerCard.layout_cfg()["unit"]
	assert_eq(CustomCards.file_size("calling_card"), Vector2i(int(unit[0]), int(unit[1])), "the card file is the unit card")
	assert_eq(CustomCards.file_size("emblem"), Vector2i(256, 256))
	var src: Vector2i = Vector2i(1280, 720)
	var tops: Array = []
	for pos: String in CustomCards.crops("calling_card"):
		var r: Rect2i = CustomCards.crop_rect(src, "calling_card", pos)
		assert_eq(r.size, Vector2i(1280, 256), "%s: the whole width, 5:1" % pos)
		assert_true(Rect2i(Vector2i.ZERO, src).encloses(r), "inside the still")
		tops.append(r.position.y)
	assert_eq(tops.size(), 3, "three crop positions for a card")
	assert_true(int(tops[0]) < int(tops[1]) and int(tops[1]) < int(tops[2]), "higher, middle, lower")
	var mid: Rect2i = CustomCards.crop_rect(src, "calling_card", "middle")
	assert_lt(mid.get_center().y, 360, "the default is a little above the centre")
	assert_eq(CustomCards.default_crop("calling_card"), "middle")
	var lefts: Array = []
	for pos2: String in CustomCards.crops("emblem"):
		var e: Rect2i = CustomCards.crop_rect(src, "emblem", pos2)
		assert_eq(e.size, Vector2i(720, 720), "%s: the largest square" % pos2)
		assert_true(Rect2i(Vector2i.ZERO, src).encloses(e))
		lefts.append(e.position.x)
	assert_true(int(lefts[0]) < int(lefts[1]) and int(lefts[1]) < int(lefts[2]), "left, centre, right")
	assert_eq(CustomCards.crop_rect(src, "emblem", "centre").get_center().x, 640, "the default emblem is centred")
	# odd stills stay inside too
	for odd: Vector2i in [Vector2i(600, 900), Vector2i(4000, 300), Vector2i(10, 10)]:
		for kind: String in CustomCards.KINDS:
			for pos3: String in CustomCards.crops(kind):
				var o: Rect2i = CustomCards.crop_rect(odd, kind, pos3)
				assert_true(Rect2i(Vector2i.ZERO, odd).encloses(o) and o.size.x > 0 and o.size.y > 0, "%s %s %s inside" % [odd, kind, pos3])
	var tall: Rect2i = CustomCards.crop_rect(Vector2i(4000, 300), "calling_card", "middle")
	assert_eq(tall.size, Vector2i(1500, 300), "a very wide still: the full height, 5:1")
	var img: Image = Image.create(1280, 720, false, Image.FORMAT_RGB8)
	assert_eq(CustomCards.make_image(img, "calling_card", "low").get_size(), Vector2i(1000, 200))
	assert_eq(CustomCards.make_image(img, "emblem", "right").get_size(), Vector2i(256, 256))
	assert_null(CustomCards.make_image(null, "emblem", "right"))


func test_the_numbers_are_data_and_in_line() -> void:
	var c: Dictionary = StoreCatalog.cfg()["moments"]
	assert_eq(int(c["card_price"]), CustomCards.price("calling_card"))
	assert_eq(int(c["emblem_price"]), CustomCards.price("emblem"))
	assert_lt(CustomCards.price("emblem"), CustomCards.price("calling_card"), "an emblem is cheaper than a card")
	assert_between(CustomCards.price("calling_card"), 180, 900, "inside the shelves' range (an ink 180 .. an outfit 900)")
	assert_between(CustomCards.price("emblem"), 180, 900)
	assert_eq(StoreBackend.new().make_custom({})["reason"], "unavailable", "the seam's default sells nothing")
	assert_false(_b.takes_real_money(), "Coupons only")
	var shelf_found: bool = false
	for s: Variant in StoreCatalog.shelves():
		if str((s as Dictionary)["kind"]) == MenuStore.MOMENTS:
			shelf_found = true
	assert_true(shelf_found, "the Your Moments shelf is in store.json")
	assert_true(StoreCatalog.validate().is_empty(), "the catalogue is still sound: %s" % str(StoreCatalog.validate()))


func test_the_default_folders_are_never_the_real_ones_here() -> void:
	CustomCards.dir_override = ""
	CustomCards.moments_root_override = ""
	assert_eq(CustomCards.dir(), CustomCards.QA_DIR, "a headless run / test profile writes custom pictures under _qa_")
	assert_eq(CustomCards.moments_root(), MatchMoments.QA_ROOT, "and reads moments from the _qa_ root")


func test_zz_nothing_real_was_touched() -> void:
	# runs last in this file (GUT keeps the file's order): the owner's moments, custom pictures and profile as they were
	var now: Dictionary = _real_state()
	assert_eq(now[MatchMoments.REAL_ROOT], _real_before[MatchMoments.REAL_ROOT], "user://moments/ untouched")
	assert_eq(now[CustomCards.REAL_DIR], _real_before[CustomCards.REAL_DIR], "user://custom_cards/ untouched")
	assert_eq(now["profile"], _real_before["profile"], "the real profile untouched")
	assert_ne(ProfileSave.path, ProfileSave.PATH, "the test profile, not the real one")
