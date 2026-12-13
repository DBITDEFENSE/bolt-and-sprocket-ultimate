extends GutTest
## T-417 (the owner: "use ElevenLabs to add more variations to every voice over and then randomize it, I'm tired of
## hearing the same things, have them have more emotion and have conversations when they are in the same room, also
## don't have the bots stick on the player so much unless they ask for it"): the variant counts, the conversations'
## place filter and draw order, the shuffle bags kept across matches, and the bots' loose company / Spread out order.

const SQUAD: Array[String] = ["DUT", "PEG", "DEA", "WRN"]
const BUSY: Array[String] = ["RELOAD", "BOARD", "DOWN", "TEAM_DOWN", "REVIVE", "HEADSHOT", "STREAK", "SPRINTER_BEHIND",
	"AMMO_LOW", "WINDOW_OPEN", "POWERUP_SEEN", "GRUMBLE"]

var _saved_lines: Dictionary


func before_each() -> void:
	_saved_lines = GLVO.lines
	GLVO.reset_match()


func after_each() -> void:
	GLVO.lines = _saved_lines
	GLVO._banter_place = {}
	GLVO.load_data()
	GLVO._heard_session.clear()


func _count(spk: String, cat: String) -> int:
	return (GLVO._index.get("%s:%s" % [spk, cat], []) as Array).size()


# ---------------------------------------------------------------- more takes

func test_busy_squad_barks_have_eight_takes_or_more() -> void:
	for spk: String in SQUAD:
		for cat: String in BUSY:
			if _count(spk, cat) == 0:
				continue   # a category this survivor never had (Jakub-only and the like)
			assert_gte(_count(spk, cat), 8, "%s %s has 8+ takes" % [spk, cat])
		assert_gte(_count(spk, "CHATTER"), 10, "%s chatter has 10+ takes" % spk)


func test_spread_out_order_has_an_acknowledgement_for_everyone() -> void:
	for spk: String in SQUAD + ["JAK"]:
		assert_gte(_count(spk, "CMD_FREE"), 4, "%s answers Spread out" % spk)


func test_every_line_subtitle_is_clean() -> void:
	# tags are for the voice; the subtitle drops them (GLVO.strip_tags) and nothing bracketed may be left
	for id: Variant in GLVO.lines.keys():
		var rec: Dictionary = GLVO.lines[id]
		var sub: String = GLVO.strip_tags(str(rec.get("text", "")))
		assert_false(sub.contains("[") or sub.contains("]"), "%s: subtitle clean: %s" % [id, sub])


# ---------------------------------------------------------------- shuffle bags across matches

func test_shuffle_bags_survive_a_new_match() -> void:
	var key: String = "DUT:RELOAD"
	var first: StringName = GLVO._draw(key)
	assert_ne(first, &"")
	var left: int = (GLVO._bags.get(key, []) as Array).size()
	GLVO.reset_match()
	assert_eq((GLVO._bags.get(key, []) as Array).size(), left, "the bag carries on into the next match")
	assert_ne(GLVO._draw(key), first, "and the next draw is another take")


# ---------------------------------------------------------------- conversations: the place filter

func _fake_lines() -> Dictionary:
	return {
		"BNT_DUT_PEG_90": {"speaker": "BNT", "category": "DUT_PEG", "text": "a", "exchange": [["DUT", "a"], ["PEG", "b"]]},
		"BNT_DUT_PEG_91": {"speaker": "BNT", "category": "DUT_PEG", "text": "c", "exchange": [["DUT", "c"], ["PEG", "d"]],
			"zones": ["KIRCHE"]},
		"BNT_DUT_PEG_92": {"speaker": "BNT", "category": "DUT_PEG", "text": "e", "exchange": [["DUT", "e"], ["PEG", "f"]],
			"rooms": ["cellar_stone"]},
	}


func _use_fake() -> void:
	GLVO.lines = _fake_lines()
	GLVO._index = {"BNT:DUT_PEG": [&"BNT_DUT_PEG_90", &"BNT_DUT_PEG_91", &"BNT_DUT_PEG_92"]}
	GLVO._line_map.clear()
	GLVO._bags.clear()
	GLVO._played_once.clear()
	GLVO._heard_session.clear()


func test_room_exchanges_play_only_in_their_room() -> void:
	_use_fake()
	GLVO._banter_place = {}
	assert_true(GLVO._place_ok(&"BNT_DUT_PEG_90"), "a general exchange outside a banter draw")
	assert_false(GLVO._place_ok(&"BNT_DUT_PEG_91"), "a zone exchange never plays outside a banter draw")
	GLVO._banter_place = {"zone": "KIRCHE", "room": "church_stone", "tagged": true}
	assert_true(GLVO._place_ok(&"BNT_DUT_PEG_91"), "in the church: the church exchange")
	assert_false(GLVO._place_ok(&"BNT_DUT_PEG_92"), "not the cellar one")
	assert_false(GLVO._place_ok(&"BNT_DUT_PEG_90"), "the tagged pass leaves the general ones for later")
	GLVO._banter_place = {"zone": "KRYPTA", "room": "cellar_stone", "tagged": true}
	assert_true(GLVO._place_ok(&"BNT_DUT_PEG_92"), "a room-type exchange in any room of that type")
	GLVO._banter_place = {"tagged": false, "fresh": true}
	assert_true(GLVO._place_ok(&"BNT_DUT_PEG_90"))
	assert_false(GLVO._place_ok(&"BNT_DUT_PEG_91"), "the general pass never takes a room exchange")
	GLVO._heard_session["BNT_DUT_PEG_90"] = true
	assert_false(GLVO._place_ok(&"BNT_DUT_PEG_90"), "the fresh pass skips what was heard this session")
	GLVO._banter_place = {}


func test_draw_exchange_prefers_the_room_then_the_unheard() -> void:
	_use_fake()
	# with the church place the tagged pass takes the church exchange
	GLVO._banter_place = {"zone": "KIRCHE", "room": "church_stone", "tagged": true, "fresh": false}
	assert_eq(GLVO._draw("BNT:DUT_PEG"), &"BNT_DUT_PEG_91")
	GLVO._banter_place = {"tagged": false, "fresh": true}
	assert_eq(GLVO._draw("BNT:DUT_PEG"), &"BNT_DUT_PEG_90", "then the general one")
	GLVO._banter_place = {}


func test_banter_rules_have_the_room_and_calm_settings() -> void:
	var b: Dictionary = GLVO.rules.get("banter", {})
	assert_true(bool(b.get("same_zone", false)), "same room")
	assert_gt(float(b.get("hear_m", 0.0)), 0.0)
	var c: Dictionary = b.get("calm", {})
	assert_true(c.has("chance") and c.has("cooldown_s") and c.has("enemy_clear_m"), "the mid-round calm trigger")


func test_every_new_exchange_is_well_formed() -> void:
	var order: Array[String] = ["DUT", "PEG", "DEA", "WRN", "JAK"]
	var zones: Dictionary = (GLData.load_json("res://data/gravelight/vo_rooms.json").get("maps", {}) as Dictionary)
	var all_zones: Dictionary = {}
	for m: Variant in zones.keys():
		for z: Variant in ((zones[m] as Dictionary).get("zones", {}) as Dictionary).keys():
			all_zones[str(z)] = true
	var presets: Dictionary = GLData.load_json("res://data/gravelight/vo_rooms.json").get("presets", {})
	var n: int = 0
	for id: Variant in GLVO.lines.keys():
		var rec: Dictionary = GLVO.lines[id]
		if str(rec.get("speaker", "")) != "BNT" or not rec.has("exchange") or str(rec["category"]).contains("SCENE"):
			continue
		n += 1
		var spks: PackedStringArray = str(rec["category"]).split("_")
		for s: String in spks:
			assert_true(order.has(s), "%s: %s is a squad speaker" % [id, s])
		for part: Variant in rec["exchange"]:
			assert_true(spks.has(str((part as Array)[0])), "%s: every turn is one of its speakers" % id)
		for z: Variant in rec.get("zones", []):
			assert_true(all_zones.has(str(z)), "%s: zone %s exists on a map" % [id, z])
		for r: Variant in rec.get("rooms", []):
			assert_true(presets.has(str(r)), "%s: room type %s exists" % [id, r])
	assert_gte(n, 100, "a hundred or more conversations")


# ---------------------------------------------------------------- bots: loose company unless asked

func test_loose_tuning_and_the_spread_out_order() -> void:
	var cfg: Dictionary = GLData.load_json("res://data/gravelight/bots.json")
	var lc: Dictionary = cfg.get("loose", {})
	assert_true(bool(lc.get("enabled", false)), "loose company is the default")
	assert_gt(float(lc["post_max_m"]), float(lc["post_min_m"]))
	assert_gt(float(lc["leash_m"]), float(lc["post_max_m"]), "the leash is wider than the post ring")
	var ids: Array = []
	for o: Variant in (cfg["commands"] as Dictionary)["orders"]:
		ids.append(str((o as Dictionary)["id"]))
	assert_true(ids.has("free"), "the wheel has Spread out")
	assert_true(ids.has("follow"), "and still Follow me")
	var acts: Dictionary = GLData.load_json("res://data/gravelight/ai/actions.json")
	assert_true((acts["orders"] as Dictionary).has("free"))


func _squad() -> BotSquad:
	var squad: BotSquad = BotSquad.new()
	squad.map = MapRoot.new()
	autofree(squad.map)
	add_child_autofree(squad)
	squad.set_process(false)
	squad.set_physics_process(false)
	return squad


func test_follow_me_sticks_until_spread_out_or_hold() -> void:
	var squad: BotSquad = _squad()
	assert_false(squad.close_follow, "loose by default")
	squad.set_command(&"follow")
	assert_true(squad.close_follow, "Follow me: close")
	squad.set_command(&"repair")
	assert_true(squad.close_follow, "an errand order keeps it")
	squad.set_command(&"free")
	assert_false(squad.close_follow, "Spread out: loose again")
	squad.set_command(&"train")
	assert_true(squad.close_follow, "Train with me: close")
	squad.set_command(&"hold")
	assert_false(squad.close_follow, "Hold here: not following")


func test_a_brain_is_not_loose_while_asked_to_follow() -> void:
	var squad: BotSquad = _squad()
	var b: BotBrain = BotBrain.new()
	autofree(b)
	b.squad = squad
	squad.close_follow = true
	assert_false(b.loose(), "asked to follow: the formation")
	squad.close_follow = false
	assert_false(b.loose(), "no human in this squad: the bots lead themselves as before")


# ---------------------------------------------------------------- a line named by id: any take of it

func test_variant_draws_other_takes_of_a_named_line() -> void:
	var seen: Dictionary = {}
	for i: int in 24:
		var id: StringName = GLVO.variant(&"OPR_CRUCIBLE_STEAL_01")
		assert_true(String(id).begins_with("OPR_CRUCIBLE_STEAL_"), String(id))
		seen[id] = true
	assert_gt(seen.size(), 2, "the crucible steal is not always the same two takes")
	assert_eq(GLVO.variant(&"NO_SUCH_LINE_01"), &"NO_SUCH_LINE_01", "an unknown id comes back as it is")
	assert_eq(GLVO.variant(&"BNT_DUT_PEG_01"), &"BNT_DUT_PEG_01", "an exchange is never swapped")


func test_new_survivors_are_cast() -> void:
	var cast: Dictionary = GLData.load_json("res://data/voice/cast.json")["characters"]["gl"]
	for spk: String in ["BAR", "LNZ", "SHR", "KAH", "JPT"]:
		assert_true(cast.has(spk) and str(cast[spk]["eleven"]["voice_id"]) != "", "%s has a voice" % spk)
