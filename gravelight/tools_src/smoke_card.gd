extends Node
## UPDATE 22 section 2 (T-301) headless smoke: the Player Card. For a few identities (a lived-in player with an
## animated card, a fresh default, every survivor's bot, a junk blob after the sanitizer) it renders the three sizes
## and checks: each texture has its size; small / medium / large come from the same fields (the layout's field list
## and unfitted values match, the boxes sit at the same scaled places); a second ask is the cached texture (no new
## composition); an animated card has its frames and they differ. Then the Save as PNG pictures (1920 x 1080 and
## 1080 x 1920) are written and read back. Silent, headless, no viewport, a scratch profile.
## Prints "[card-smoke] ..." and "[card-smoke] RESULT: PASS/FAIL"; exit code 0/1.

const OUT_DIR: String = "user://_qa_smoke_cards/"

var _fails: PackedStringArray = []


func _ready() -> void:
	ProfileSave.path = "user://_qa_card_profile.json"
	ProfileSave.profile = ProfileSave.new_profile()
	_run.call_deferred()


func _note(m: String) -> void:
	print("[card-smoke] " + m)


func _check(ok: bool, what: String) -> void:
	if ok:
		_note("ok: " + what)
	else:
		_fails.append(what)
		_note("FAIL: " + what)


func _identities() -> Array:
	var lived: Dictionary = PlayerIdentity.default_identity()
	lived["tag"] = "DBIT"
	lived["rank"] = 44
	lived["prestige"] = 3
	lived["card"] = {"bg": "card_th_searchlight", "emblem": "emblem_death_bell", "title": "title_harbour_master",
		"showcase": ["stat_kills", "egg_map02_letzte_fahrt", "mapmedal_map02_round30"], "values": [48213, 0, 0], "favorite": "deacon"}
	var vet: Dictionary = lived.duplicate(true)
	vet["prestige"] = 10
	vet["veteran"] = 260
	vet["card"]["bg"] = "card_p10_gold_ledger"
	var out: Array = [["lived-in (animated)", PlayerIdentity.sanitize(lived), "Devin Blair the Longest"],
		["veteran", PlayerIdentity.sanitize(vet), "Old Hand"],
		["default", PlayerIdentity.default_identity(), "Player"],
		["junk", PlayerIdentity.sanitize({"tag": "<script>", "rank": "lots", "card": {"bg": 12, "emblem": "../x", "showcase": "no"}}), ""]]
	for s: String in Cosmetics.SURVIVORS:
		out.append(["bot " + s, PlayerIdentity.bot_identity(3, s), s.capitalize()])
	return out


func _run() -> void:
	var t0: int = Time.get_ticks_msec()
	for row: Array in _identities():
		_one(str(row[0]), row[1] as Dictionary, str(row[2]))
	_note("rendered %d cards in %d ms (%d compositions)" % [_identities().size() * 3, Time.get_ticks_msec() - t0, PlayerCard.composed])
	var lived: Dictionary = (_identities()[0] as Array)[1]
	_check(PlayerCard.frame_count(lived) == 8, "the searchlight card is animated (8 frames)")
	var f0: Image = (PlayerCard.texture(lived, "Devin", PlayerCard.Size.MEDIUM, 0) as ImageTexture).get_image()
	var f3: Image = (PlayerCard.texture(lived, "Devin", PlayerCard.Size.MEDIUM, 3) as ImageTexture).get_image()
	_check(f0.get_data() != f3.get_data(), "its frames differ (the beam sweeps)")
	var out: Dictionary = PlayerCard.export_png(lived, "Devin", OUT_DIR)
	_check(out.has("landscape") and out.has("portrait"), "Save as PNG wrote two pictures: %s" % str(out))
	var a: Image = Image.load_from_file(str(out.get("landscape", ""))) if out.has("landscape") else null
	var b: Image = Image.load_from_file(str(out.get("portrait", ""))) if out.has("portrait") else null
	_check(a != null and a.get_size() == Vector2i(1920, 1080), "the landscape picture is 1920 x 1080")
	_check(b != null and b.get_size() == Vector2i(1080, 1920), "the phone picture is 1080 x 1920")
	_finish()


func _one(label: String, id: Dictionary, nm: String) -> void:
	var ref: Dictionary = {}
	var ref_pos: Dictionary = {}
	for s: int in [PlayerCard.Size.SMALL, PlayerCard.Size.MEDIUM, PlayerCard.Size.LARGE]:
		var px: Vector2i = PlayerCard.size_px(s)
		var t: Texture2D = PlayerCard.texture(id, nm, s)
		_check(t != null and Vector2i(t.get_size()) == px, "%s: size %s" % [label, px])
		var n: int = PlayerCard.composed
		var again: Texture2D = PlayerCard.texture(id.duplicate(true), nm, s)
		_check(again == t and PlayerCard.composed == n, "%s %s: cached (no second composition)" % [label, px])
		var fields: Dictionary = {}
		var pos: Dictionary = {}
		for it: Dictionary in PlayerCard.layout(id, nm, px):
			fields[str(it["field"])] = str(it.get("full", ""))
			pos[str(it["field"])] = (it["rect"] as Rect2).position / Vector2(px)
		if ref.is_empty():
			ref = fields
			ref_pos = pos
			continue
		_check(fields == ref, "%s %s: the same fields as small" % [label, px])
		var moved: PackedStringArray = []
		for f: String in ["emblem", "portrait", "badge_box", "showcase0_box", "showcase1_box", "showcase2_box", "title", "name"]:
			if ((pos[f] as Vector2) - (ref_pos[f] as Vector2)).length() > 0.012:
				moved.append(f)
		_check(moved.is_empty(), "%s %s: the boxes sit at the same scaled places %s" % [label, px, str(moved)])
	_note("%s: %s" % [label, str(ref)])


func _finish() -> void:
	_note("RESULT: %s%s" % ["PASS" if _fails.is_empty() else "FAIL", "" if _fails.is_empty() else " (%d: %s)" % [_fails.size(), "; ".join(_fails)]])
	get_tree().quit(0 if _fails.is_empty() else 1)
