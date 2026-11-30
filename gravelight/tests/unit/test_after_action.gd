extends GutTest
## UPDATE 22 section 8 (T-305): the After-Action Report's pure parts: summary trimming and sanitizing, the squad awards
## (ties shared, bots never win, solo gets none), the XP fill read from before / after (rank-ups wrap the bar), the
## shared set, and the screen's columns and "waiting..." state.


func _players() -> Dictionary:
	return {
		1: {"kills": 30, "headshots": 5, "downs": 2, "revives": 1, "doors": 3, "boards": 0, "scrip": 900},
		2: {"kills": 12, "headshots": 9, "downs": 0, "revives": 4, "doors": 1, "boards": 4, "scrip": 700},
		3: {"kills": 99, "headshots": 50, "downs": 0, "revives": 9, "doors": 9, "boards": 9, "scrip": 1},
	}


func _award(list: Array, id: String) -> Dictionary:
	for a: Dictionary in list:
		if a["id"] == id:
			return a
	return {}


func test_trim_clamps_numbers_and_caps_lists() -> void:
	var raw: Dictionary = {"xp": 9999999999999, "rank_before": -5, "rank_after": 99999, "progress_after": 7.5, "progress_before": NAN,
		"squad_bonus_pct": 5000, "unlocks": [], "challenges": ["x"], "character": "Dutch!!\n<b>"}
	for i: int in 40:
		(raw["unlocks"] as Array).append("Unlocked item %d with a name %s" % [i, "y".repeat(300)])
	var t: Dictionary = AfterAction.trim_summary(raw)
	assert_eq(int(t["xp"]), 100000000)
	assert_eq(int(t["rank_before"]), 1)
	assert_eq(int(t["rank_after"]), 200)
	assert_eq(float(t["progress_after"]), 1.0)
	assert_eq(float(t["progress_before"]), 0.0)
	assert_eq(int(t["squad_bonus_pct"]), 1000)
	assert_eq((t["unlocks"] as Array).size(), 12)
	assert_lte(str(t["unlocks"][0]).length(), 90)
	assert_eq(t["character"], "dutchb")
	assert_lt(JSON.stringify(t).length(), 8192)


func test_trim_text_loses_control_characters_and_non_dicts_are_empty() -> void:
	var t: Dictionary = AfterAction.trim_summary({"challenges": ["a\nb\tc"]})
	assert_eq(t["challenges"], ["a b c"])
	assert_eq(AfterAction.trim_summary("garbage"), {"v": 1})
	assert_eq(AfterAction.trim_summary(null), {"v": 1})
	assert_eq(AfterAction.trim_summary({"practice": true, "xp": 5}), {"v": 1, "practice": true})


func test_trim_keeps_known_ids_only() -> void:
	var t: Dictionary = AfterAction.trim_summary({"medals": ["medal_clutch_revive", "medal_clutch_revive", "<script>", "medal_nope"],
		"squad_orders": [{"id": "not_an_order", "name": "FAKE", "after": 1, "target": 2}]})
	assert_eq(t["medals"], ["medal_clutch_revive"])
	assert_eq((t["squad_orders"] as Array).size(), 0)
	var rows: Array = ChallengeBoard.rows("squad")
	assert_gt(rows.size(), 0)
	var id: String = str(rows[0]["id"])
	var t2: Dictionary = AfterAction.trim_summary({"squad_orders": [{"id": id, "name": "SPOOFED NAME", "before": 1, "after": 3, "target": 5, "done": false, "total": 2}]})
	assert_eq(str(t2["squad_orders"][0]["name"]), str(rows[0]["name"]), "the name comes from our data, not the wire")


func test_trim_set_filters_pids() -> void:
	var s: Dictionary = AfterAction.trim_set({1: {"xp": 5}, 2: {"xp": 9}, "x": {"xp": 1}, 99: {"xp": 1}, 0: {"xp": 1}})
	assert_eq(s.keys(), [1, 2])
	assert_eq(int(s[2]["xp"]), 9)
	assert_eq(AfterAction.trim_set(5), {})


func test_awards_ties_shared_and_bots_never_win() -> void:
	var list: Array = AfterAction.awards(_players(), [1, 2])   # pid 3 is a bot: not a candidate
	assert_eq(_award(list, "medic")["pids"], [2])
	assert_eq(_award(list, "sharpshooter")["pids"], [2])
	assert_eq(_award(list, "quartermaster")["pids"], [2], "doors + boards: 5 vs 3")
	assert_eq(_award(list, "survivor")["pids"], [2], "fewest downs")
	assert_eq(_award(list, "mvp")["pids"], [2], "12 + 9 + 20 beats 30 + 5 + 5")
	var tied: Dictionary = {1: {"revives": 3, "downs": 1}, 2: {"revives": 3, "downs": 1}}
	var l2: Array = AfterAction.awards(tied, [1, 2])
	assert_eq(_award(l2, "medic")["pids"], [1, 2], "a tie is shared")
	assert_eq(_award(l2, "survivor")["pids"], [1, 2])


func test_awards_need_a_squad_and_a_minimum() -> void:
	assert_eq(AfterAction.awards(_players(), [1]).size(), 0, "solo: no awards")
	var none: Array = AfterAction.awards({1: {"kills": 0}, 2: {"kills": 0}}, [1, 2])
	assert_true(_award(none, "medic").is_empty(), "nobody revived: no Medic")
	assert_true(_award(none, "sharpshooter").is_empty())
	assert_false(_award(none, "survivor").is_empty(), "nobody went down: both are Survivors")


func test_awards_read_string_and_stringname_keys() -> void:
	var p: Dictionary = {1: {&"revives": 2}, 2: {"revives": 5}}
	assert_eq(_award(AfterAction.awards(p, [1, 2]), "medic")["pids"], [2])


func test_fill_plain_and_rank_up() -> void:
	var plan: Dictionary = AfterAction.fill_plan({"rank_before": 4, "rank_after": 4, "progress_before": 0.2, "progress_after": 0.6, "xp": 300})
	assert_true(plan["has"])
	assert_almost_eq(float(AfterAction.fill_at(plan, 0.0)["value"]), 0.2, 0.001)
	assert_almost_eq(float(AfterAction.fill_at(plan, 0.5)["value"]), 0.4, 0.001)
	assert_almost_eq(float(AfterAction.fill_at(plan, 1.0)["value"]), 0.6, 0.001)
	var up: Dictionary = AfterAction.fill_plan({"rank_before": 4, "rank_after": 5, "rank_ups": [5], "progress_before": 0.5, "progress_after": 0.25, "xp": 900})
	assert_eq(int(up["ups"]), 1)
	assert_eq(int(AfterAction.fill_at(up, 0.0)["rank"]), 4)
	assert_eq(int(AfterAction.fill_at(up, 0.5)["rank"]), 4, "still filling the old bar")
	assert_eq(int(AfterAction.fill_at(up, 0.9)["rank"]), 5)
	var end: Dictionary = AfterAction.fill_at(up, 1.0)
	assert_eq(int(end["rank"]), 5)
	assert_almost_eq(float(end["value"]), 0.25, 0.001)


func test_fill_two_rank_ups_and_monotonic() -> void:
	var plan: Dictionary = AfterAction.fill_plan({"rank_before": 1, "rank_after": 3, "progress_before": 0.5, "progress_after": 0.5, "xp": 1})
	assert_eq(int(plan["ups"]), 2)
	var last_rank: int = 1
	for i: int in 101:
		var f: Dictionary = AfterAction.fill_at(plan, i / 100.0)
		assert_gte(int(f["rank"]), last_rank, "the rank never goes back")
		last_rank = int(f["rank"])
		assert_between(float(f["value"]), 0.0, 1.0)
	assert_eq(last_rank, 3)


func test_fill_plan_without_a_summary() -> void:
	assert_false(AfterAction.fill_plan({})["has"])
	assert_true(AfterAction.fill_plan({"v": 1, "practice": true})["practice"])


func test_screen_waiting_then_summary_arrives() -> void:
	var saved_sum: Dictionary = Net.summaries.duplicate(true)
	var saved_last: Dictionary = ProfileSave.last_summary.duplicate(true)
	ProfileSave.last_summary = {"xp": 400, "rank_before": 2, "rank_after": 2, "progress_before": 0.1, "progress_after": 0.5, "medals": ["medal_clutch_revive"]}
	Net.summaries = {}
	var screen: AfterAction = AfterAction.new()
	add_child_autofree(screen)
	screen.show_stats({&"round": 3, &"players": _players()}, "Test Map", 125.0)
	assert_eq(screen.column_count(), 1, "solo: one column")
	assert_true(screen.shown_summaries.has(Net.local_player_id()), "the local summary comes from the profile")
	assert_not_null(screen.find_child("Bar", true, false))
	assert_not_null(screen.find_child("Card", true, false))
	# a second player's column that has no summary yet says waiting, then fills when it arrives
	var holder: HBoxContainer = HBoxContainer.new()
	screen.add_child(holder)
	holder.add_child(screen._build_column(7, _players(), MenuKit.type_font(), 2))
	assert_false(screen.shown_summaries.has(7))
	var lbl: Label = (screen.columns[7]["xp"] as VBoxContainer).get_child(0) as Label
	assert_eq(lbl.text, "waiting...")
	Net.summaries[7] = AfterAction.trim_summary({"xp": 100, "rank_before": 1, "rank_after": 1, "progress_before": 0.0, "progress_after": 0.3})
	screen._on_summaries_changed()
	assert_true(screen.shown_summaries.has(7), "the late summary fills the column")
	Net.summaries = saved_sum
	ProfileSave.last_summary = saved_last
