extends GutTest
## M0 core: title constant, data loading, ported story integrity, save migrations, unlock flow, VO lookup.


func test_game_title_is_one_constant() -> void:
	assert_eq(Game.GAME_TITLE, "GRAVELIGHT")


func test_save_blank_has_three_tracks_and_archive() -> void:
	var b: Dictionary = SaveProfile.blank()
	for k: String in ["bs", "gravelight", "fineprint", "archive", "unlocks"]:
		assert_true(b.has(k), "profile has %s" % k)
	assert_eq(int(b["version"]), SaveProfile.VERSION)


func test_save_migrates_v0() -> void:
	var old: Dictionary = {"bolts": 1234, "memos": ["memo.01", "memo.07"]}
	var d: Dictionary = SaveProfile.migrate(old)
	assert_eq(int(d["version"]), SaveProfile.VERSION)
	assert_eq(int(d["bs"]["bolts"]), 1234)
	assert_eq((d["bs"]["memos"] as Array).size(), 2)
	assert_true(d.has("gravelight"))


func test_save_fills_new_keys_without_losing_data() -> void:
	var d: Dictionary = {"version": SaveProfile.VERSION, "bs": {"bolts": 50}, "unlocks": ["bs_ending"]}
	var m: Dictionary = SaveProfile.migrate(d)
	assert_eq(int(m["bs"]["bolts"]), 50)
	assert_true((m["bs"] as Dictionary).has("gold_bolts"))
	assert_true("bs_ending" in (m["unlocks"] as Array))


func test_unlock_flow() -> void:
	var rules: Dictionary = Data.table("unlocks")
	assert_true(Unlocks.is_open(rules, [], "bs_campaign"))
	assert_true(Unlocks.is_open(rules, [], "gl_map00"))
	assert_false(Unlocks.is_open(rules, [], "fp_ch1"))
	assert_true(Unlocks.is_open(rules, ["bs_ending"], "fp_ch1"))
	# Ch. 2-3: the Map 1 main egg OR round 20 on Map 1, so non-egg players still progress
	assert_true(Unlocks.is_open(rules, ["gl_map01_round20"], "fp_ch2"))
	assert_true(Unlocks.is_open(rules, ["gl_map01_main_egg"], "fp_ch3"))
	assert_false(Unlocks.is_open(rules, ["fp_ch1_done", "fp_ch2_done"], "fp_ch4"))
	assert_true(Unlocks.is_open(rules, ["fp_ch1_done", "fp_ch2_done", "fp_ch3_done"], "fp_ch4"))
	assert_true(Unlocks.is_open(rules, ["fp_ch5_done"], "gl_char_bolt"))
