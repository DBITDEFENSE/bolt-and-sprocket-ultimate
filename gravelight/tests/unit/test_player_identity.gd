extends GutTest
## UPDATE 22 (T-297, docs/gravelight/MULTIPLAYER_PROGRESSION.md section 5): the identity payload. Built from a
## profile, sanitized on the host (unknown ids -> defaults, numbers clamped, the tag charset-limited and filtered,
## oversize rejected), bots get cards, Net.identity() reads the roster copy online.

const FIXTURE: String = "res://gravelight/tests/fixtures/profile_v3.json"


func before_each() -> void:
	Cosmetics.reload()


func _fixture_v4() -> Dictionary:
	return ProfileSave.migrate(JSON.parse_string(FileAccess.get_file_as_string(FIXTURE)) as Dictionary)


func test_default_identity_is_clean_and_small() -> void:
	var d: Dictionary = PlayerIdentity.default_identity()
	assert_eq(PlayerIdentity.sanitize(d), d, "the default survives its own sanitizer unchanged")
	assert_lt(JSON.stringify(d).length(), PlayerIdentity.SIZE_CAP)
	assert_true(Cosmetics.known("calling_card", str(d["card"]["bg"])), "a real default calling card")
	assert_true(Cosmetics.known("emblem", str(d["card"]["emblem"])), "a real default emblem")


func test_build_from_a_real_profile() -> void:
	var p: Dictionary = _fixture_v4()
	p["card"]["tag"] = "dbit"
	p["weapon_cosmetics"] = {"m1911": {"camo": "gold", "charm": "", "stamp": "stamp_black"}}
	var d: Dictionary = PlayerIdentity.sanitize(PlayerIdentity.build_local(p))
	assert_eq(str(d["tag"]), "DBIT", "upper-cased")
	assert_eq(int(d["rank"]), int(p["rank"]))
	assert_eq(str(d["card"]["bg"]), str(p["equipped"]["calling_card"]), "the equipped calling card")
	assert_eq(str(d["card"]["emblem"]), str(p["equipped"]["emblem"]), "the equipped emblem")
	assert_eq(str(d["weapons"]["m1911"]["camo"]), "gold")
	assert_eq(str(d["weapons"]["m1911"]["stamp"]), "stamp_black")
	assert_eq(int(d["weapons"]["m1911"]["tally"]), int(p["weapon_kills"]["m1911"]), "the tally is the kill count")
	assert_lt(JSON.stringify(d).length(), PlayerIdentity.SIZE_CAP, "a lived-in profile stays under the cap")


func test_unknown_ids_become_defaults() -> void:
	var d: Dictionary = PlayerIdentity.default_identity()
	d["card"] = {"bg": "card_from_another_game", "emblem": "../../etc/passwd", "title": "title_nope",
		"showcase": ["stat_kills", "DROP TABLE", "mapmedal_map00_exfil", "extra"], "favorite": "jakub"}
	d["outfits"] = {"dutch": "outfit_peg_winter", "peg": 7, "deacon": "default", "wren": "outfit_unknown"}
	d["weapons"] = {"m1911": {"camo": "rainbow", "charm": "charm_x", "stamp": "stamp_black", "tally": -5},
		"not_a_gun": {"camo": "gold"}, "kar98k": "junk"}
	d["gestures"] = ["gesture_salute", "gesture_dab", 3]
	d["chalk"] = "chalk_unknown"
	d["quick_chat"] = ["qc_on_me", "free text here"]
	var c: Dictionary = PlayerIdentity.sanitize(d)
	assert_eq(str(c["card"]["bg"]), Cosmetics.default_of("calling_card"))
	assert_eq(str(c["card"]["emblem"]), Cosmetics.default_of("emblem"))
	assert_eq(str(c["card"]["title"]), "")
	assert_eq(c["card"]["showcase"], ["stat_kills", "", "mapmedal_map00_exfil"], "3 slots, bad ones blank")
	assert_eq(str(c["card"]["favorite"]), "", "only the four survivors")
	assert_eq(str(c["outfits"]["dutch"]), "default", "another survivor's outfit doesn't fit")
	assert_eq(str(c["outfits"]["peg"]), "default")
	assert_eq(str(c["outfits"]["wren"]), "default")
	assert_eq(str(c["weapons"]["m1911"]["camo"]), "", "an unknown camo is blank (best earned shows)")
	assert_eq(str(c["weapons"]["m1911"]["charm"]), "")
	assert_eq(str(c["weapons"]["m1911"]["stamp"]), "stamp_black")
	assert_eq(int(c["weapons"]["m1911"]["tally"]), 0, "clamped")
	assert_false((c["weapons"] as Dictionary).has("not_a_gun"), "unknown weapons dropped")
	assert_false((c["weapons"] as Dictionary).has("kar98k"), "a non-dictionary entry dropped")
	assert_eq(c["gestures"], ["gesture_salute", "gesture_thumbs_up", "gesture_point", "gesture_wave"], "bad slots fall back slot by slot, short lists are filled")
	assert_eq(str(c["chalk"]), Cosmetics.default_of("chalk"))
	assert_eq(c["quick_chat"], Cosmetics.default_list("quick_chat", 8), "no free text ever: the default line in that slot")


func test_numbers_are_clamped() -> void:
	var c: Dictionary = PlayerIdentity.sanitize({"rank": 9999, "prestige": -3, "veteran": 1e9})
	assert_eq(int(c["rank"]), 60)
	assert_eq(int(c["prestige"]), 0)
	assert_eq(int(c["veteran"]), PlayerIdentity.VETERAN_MAX)
	var s: Dictionary = PlayerIdentity.sanitize({"rank": "60", "prestige": [1]})
	assert_eq(int(s["rank"]), 1, "a string is not a number")
	assert_eq(int(s["prestige"]), 0)


func test_oversize_and_junk() -> void:
	var big: Dictionary = PlayerIdentity.default_identity()
	big["padding"] = "x".repeat(PlayerIdentity.SIZE_CAP)
	assert_eq(PlayerIdentity.sanitize(big), {}, "over the cap: rejected (the host keeps the old one)")
	assert_eq(PlayerIdentity.sanitize("hello"), PlayerIdentity.default_identity(), "not a dictionary: the default")
	assert_eq(PlayerIdentity.sanitize(null), PlayerIdentity.default_identity())
	var many: Dictionary = {}
	for w: Variant in (GLData.table("weapons")["weapons"] as Dictionary).keys():
		many[w] = {"camo": "gold", "tally": 1}
	var c: Dictionary = PlayerIdentity.sanitize({"weapons": many})
	assert_true((c["weapons"] as Dictionary).size() <= PlayerIdentity.WEAPONS_MAX, "weapon entries capped")


func test_squad_tag_text() -> void:
	assert_eq(PlayerIdentity.clean_tag("dbit"), "DBIT")
	assert_eq(PlayerIdentity.clean_tag("[D-B]"), "DB", "charset A-Z 0-9")
	assert_eq(PlayerIdentity.clean_tag("TOOLONG"), "TOOL", "4 at most")
	assert_eq(PlayerIdentity.clean_tag("ss"), "", "an exact filtered word")
	assert_eq(PlayerIdentity.clean_tag("KKK"), "", "a filtered word")
	assert_eq(PlayerIdentity.clean_tag(""), "")


func test_display_names_are_filtered() -> void:
	assert_eq(PlayerIdentity.clean_name("  Slice "), "Slice")
	assert_eq(PlayerIdentity.clean_name("Sh1t Lord"), "Player", "leetspeak doesn't get past")
	assert_eq(PlayerIdentity.clean_name("Nazi Hunter"), "Player", "an exact word")
	assert_eq(PlayerIdentity.clean_name("Glassblower"), "Glassblower", "no false hit inside a word (ss)")
	assert_eq(PlayerIdentity.clean_name("Dickens"), "Dickens", "short words only match whole")
	assert_eq(PlayerIdentity.clean_name("Bad\u0007Bell"), "BadBell", "control characters dropped")
	assert_eq(PlayerIdentity.clean_name("x".repeat(40)).length(), 24, "24 characters at most")


func test_bots_get_a_card() -> void:
	for s: String in Cosmetics.SURVIVORS:
		var b: Dictionary = PlayerIdentity.bot_identity(3, s)
		assert_true(bool(b.get("bot", false)))
		assert_eq(str(b["card"]["favorite"]), s)
		assert_ne(str(b["card"]["bg"]), "", "never an empty slot")
		assert_true(Cosmetics.known("calling_card", str(b["card"]["bg"])), "a known card for %s" % s)
		assert_eq(PlayerIdentity.sanitize(b), b, "bot cards are clean")


func test_net_identity_reads_the_roster_online() -> void:
	var was_mode: Net.Mode = Net.mode
	var was_roster: Dictionary = Net.roster
	Net.mode = Net.Mode.HOST
	var mine: Dictionary = PlayerIdentity.default_identity()
	mine["tag"] = "DBIT"
	Net.roster = {1: {"peer": 1, "character": "dutch", "name": "Slice", "identity": mine},
		2: {"peer": 0, "character": "wren", "name": "Bot", "bot": true},
		3: {"peer": 5, "character": "peg", "name": "LilBro"}}
	var a: Dictionary = Net.identity(1)
	var b: Dictionary = Net.identity(2)
	var c: Dictionary = Net.identity(3)
	Net.mode = was_mode
	Net.roster = was_roster
	assert_eq(str(a["tag"]), "DBIT", "the roster copy")
	assert_true(bool(b.get("bot", false)), "a bot without one gets a bot card")
	assert_eq(str(b["card"]["favorite"]), "wren")
	assert_eq(c, PlayerIdentity.default_identity(), "a human who sent none yet: the default")


func test_cosmetics_fold_in_the_old_ids() -> void:
	assert_true(Cosmetics.known("calling_card", "card_ledger_stamp"), "a rank unlock card")
	assert_true(Cosmetics.known("calling_card", "card_last_orders"), "a challenge card")
	assert_true(Cosmetics.known("emblem", "commendation_1"), "a Commendation emblem")
	assert_true(Cosmetics.known("camo", "gold"), "a kill camo")
	assert_true(Cosmetics.known("camo", "nachtglas"), "the meta camo")
	assert_false(Cosmetics.known("camo", "Gold"), "ids are lower case")
	assert_false(Cosmetics.is_id("a b"))
	assert_false(Cosmetics.is_id("x".repeat(49)))


# ================================================================== T-298: sanitize hardening

func test_bad_text_in_the_tag() -> void:
	assert_eq(str(PlayerIdentity.sanitize({"tag": 1234})["tag"]), "", "a number is not a tag")
	assert_eq(str(PlayerIdentity.sanitize({"tag": null})["tag"]), "", "nor is null (it used to read NULL)")
	assert_eq(str(PlayerIdentity.sanitize({"tag": ["AB"]})["tag"]), "")
	assert_eq(str(PlayerIdentity.sanitize({"tag": "5h1t"})["tag"]), "", "leetspeak is filtered")
	assert_eq(str(PlayerIdentity.sanitize({"tag": "ÄBÇ€"})["tag"]), "B", "A-Z 0-9 only")
	assert_eq(str(PlayerIdentity.sanitize({"tag": "<b>"})["tag"]), "B", "no markup")
	assert_eq(str(PlayerIdentity.sanitize({"tag": "a\nb\tc"})["tag"]), "ABC", "no control characters")


func test_unknown_keys_and_wrong_shapes() -> void:
	var c: Dictionary = PlayerIdentity.sanitize({"evil": "x", "card": "junk", "outfits": [1, 2], "weapons": "lots",
		"gestures": "wave", "quick_chat": {"a": 1}, "chalk": 5, "v": 99})
	var d: Dictionary = PlayerIdentity.default_identity()
	assert_false(c.has("evil"), "only the payload's own keys")
	assert_eq(c.keys().size(), d.keys().size(), "the default's key set")
	assert_eq(c["card"], d["card"], "a card that isn't a dictionary is the default card")
	assert_eq(c["outfits"], d["outfits"])
	assert_eq(c["weapons"], {})
	assert_eq(c["gestures"], d["gestures"])
	assert_eq(c["quick_chat"], d["quick_chat"])
	assert_eq(str(c["chalk"]), str(d["chalk"]))
	assert_eq(int(c["v"]), PlayerIdentity.VERSION, "the version is ours, never the sender's")


func test_oversize_text_is_rejected_whole() -> void:
	assert_eq(PlayerIdentity.sanitize({"tag": "A".repeat(PlayerIdentity.SIZE_CAP)}), {}, "a giant tag: the whole blob is rejected")
	var w: Dictionary = {}
	for i: int in 400:
		w["weapon_%d" % i] = {"camo": "gold"}
	assert_eq(PlayerIdentity.sanitize({"weapons": w}), {}, "hundreds of entries are over the cap")


func test_sanitize_is_idempotent() -> void:
	var raw: Dictionary = {"tag": "d.b-i t!", "rank": 30.7, "card": {"bg": "card_ledger_stamp", "showcase": ["stat_kills"]},
		"weapons": {"m1911": {"camo": "gold", "tally": 12}}, "gestures": ["gesture_wave"]}
	var once: Dictionary = PlayerIdentity.sanitize(raw)
	assert_eq(PlayerIdentity.sanitize(once), once, "a clean blob passes through unchanged")
	assert_eq(str(once["tag"]), "DBIT")
	assert_eq(int(once["rank"]), 30)


func test_a_human_cannot_claim_to_be_a_bot() -> void:
	var raw: Dictionary = PlayerIdentity.default_identity()
	raw["bot"] = true
	assert_true(bool(PlayerIdentity.sanitize(raw).get("bot", false)), "sanitize keeps it (bot_identity uses it)")
	assert_false(PlayerIdentity.sanitize_peer(raw).has("bot"), "what the host runs on a peer's blob drops it")
	raw["padding"] = "x".repeat(PlayerIdentity.SIZE_CAP)
	assert_eq(PlayerIdentity.sanitize_peer(raw), {}, "oversize stays rejected")
