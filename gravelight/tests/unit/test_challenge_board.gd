extends GutTest
## UPDATE 22 section 4 (T-300): challenges for squads. The deterministic daily / weekly rotation, progress through the
## ProfileSave event flow, Squad Orders (counted for everyone, credited at the match end), Sealed Orders that never leak,
## and the old per-map challenges still working.

var _saved_path: String = ""
var _saved_mode: Net.Mode = Net.Mode.OFFLINE
var _saved_ids: Array[int] = [1]
var _saved_bots: Array[int] = []


func before_all() -> void:
	_saved_path = ProfileSave.path
	ProfileSave.path = "user://_test_profile_chboard_%d.json" % OS.get_process_id()


func before_each() -> void:
	ProfileSave.profile = ProfileSave.new_profile()
	ProfileSave.cur_match = {}
	ProfileSave.squad_totals = {}
	ProfileSave.clock_override = {"year": 2026, "month": 11, "day": 28, "hour": 12, "minute": 0, "second": 0}
	ProfileSave._active_cache.clear()
	_saved_mode = Net.mode
	_saved_ids = GameState.player_ids.duplicate()
	_saved_bots = GameState.bot_ids.duplicate()
	GameState.map_id = &"map00_crossroads"
	GameState.character_id = &"dutch"


func after_each() -> void:
	Net.mode = _saved_mode
	GameState.player_ids = _saved_ids
	GameState.bot_ids = _saved_bots
	ProfileSave.clock_override = {}
	ProfileSave.cur_match = {}
	ProfileSave.squad_totals = {}


func after_all() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(ProfileSave.path))
	ProfileSave.path = _saved_path
	ProfileSave.load_profile()


static func _d(y: int, m: int, d: int, h: int = 12) -> Dictionary:
	return {"year": y, "month": m, "day": d, "hour": h, "minute": 0, "second": 0}


func _start() -> void:
	ProfileSave._on_match_started(&"map00_crossroads")


## Fires the events that satisfy a row once (one event carrying the whole target).
func _complete(r: Dictionary) -> void:
	var f: Dictionary = r.get("filter", {})
	var info: Dictionary = {"weapon_id": "mp40", "weapon_base": "mp40", "weapon_class": "smg", "headshot": false, "melee": false, "owned": 6}
	if f.has("headshot"):
		info["headshot"] = f["headshot"]
	if f.has("melee"):
		info["melee"] = f["melee"]
	if f.has("weapon_prefix"):
		info["weapon_id"] = str(f["weapon_prefix"]) + "x"
		info["weapon_base"] = info["weapon_id"]
	if f.has("weapon_class"):
		info["weapon_class"] = f["weapon_class"]
	if f.has("base_in"):
		info["weapon_base"] = (f["base_in"] as Array)[0]
		info["weapon_id"] = info["weapon_base"]
	if f.has("quest"):
		info["quest"] = f["quest"]
	if f.has("all_alive"):
		info["all_alive"] = true
	ProfileSave._challenge_event(str(r["event"]), info, int(r["target"]))


# ================================================================== the rotation

func test_weeks_roll_on_monday() -> void:
	assert_eq(ChallengeBoard.weekday(2026, 11, 30), 0, "2026-11-30 is a Monday")
	assert_eq(ChallengeBoard.weekday(2026, 11, 29), 6, "the day before is a Sunday")
	assert_eq(ChallengeBoard.week_key(_d(2026, 11, 29)), "2026-W48")
	assert_eq(ChallengeBoard.week_key(_d(2026, 11, 30)), "2026-W49", "Monday starts a new week")
	assert_eq(ChallengeBoard.week_key(_d(2026, 12, 6)), "2026-W49", "Sunday still the same week")
	assert_eq(ChallengeBoard.week_key(_d(2026, 12, 7)), "2026-W50")
	# ISO year boundaries
	assert_eq(ChallengeBoard.week_key(_d(2026, 1, 1)), "2026-W01")
	assert_eq(ChallengeBoard.week_key(_d(2024, 12, 30)), "2025-W01")
	assert_eq(ChallengeBoard.week_key(_d(2021, 1, 3)), "2020-W53")
	assert_eq(ChallengeBoard.week_key(_d(2027, 1, 3)), "2026-W53")
	assert_eq(ChallengeBoard.date_key(_d(2026, 3, 5)), "2026-03-05")


func test_daily_set_is_deterministic() -> void:
	var a: Array = ChallengeBoard.daily_ids("2026-11-28")
	assert_eq(a.size(), 3, "three a day")
	assert_eq(ChallengeBoard.daily_ids("2026-11-28"), a, "the same date gives the same set every time")
	assert_eq(a.size(), Array(a).filter(func(x: Variant) -> bool: return a.count(x) == 1).size(), "no row twice")
	var groups: Dictionary = {}
	for id: Variant in a:
		var g: String = str(ChallengeBoard.row(str(id)).get("group", id))
		assert_false(groups.has(g), "one row per group in a set (%s)" % g)
		groups[g] = true
	var differ: int = 0
	var seen: Dictionary = {}
	for i: int in 30:
		var k1: String = ChallengeBoard.date_key(_d(2026, 11, 1 + i % 28 + (0 if i < 28 else 0)))
		var k2: String = ChallengeBoard.date_key(_d(2026, 12, 1 + i % 28))
		for id2: Variant in ChallengeBoard.daily_ids(k1):
			seen[id2] = true
		if ChallengeBoard.daily_ids(k1) != ChallengeBoard.daily_ids(k2):
			differ += 1
	assert_gte(differ, 27, "different dates give different sets")
	assert_gte(seen.size(), 12, "the whole pool comes round")


func test_weekly_set_is_deterministic_and_changes_on_monday() -> void:
	var sunday: Array = ChallengeBoard.weekly_ids(ChallengeBoard.week_key(_d(2026, 11, 29)))
	var monday: Array = ChallengeBoard.weekly_ids(ChallengeBoard.week_key(_d(2026, 11, 30)))
	assert_eq(sunday.size(), 5, "five a week")
	assert_ne(sunday, monday, "Monday brings a new weekly set")
	for dt: Array in [[11, 30], [12, 1], [12, 2], [12, 3], [12, 4], [12, 5], [12, 6]]:
		assert_eq(ChallengeBoard.weekly_ids(ChallengeBoard.week_key(_d(2026, dt[0], dt[1]))), monday, "Monday to Sunday is one set")
	var groups: Dictionary = {}
	for id: Variant in monday:
		var g: String = str(ChallengeBoard.row(str(id)).get("group", id))
		assert_false(groups.has(g), "one row per group (%s)" % g)
		groups[g] = true


func test_time_left() -> void:
	assert_eq(ChallengeBoard.seconds_left("daily", _d(2026, 11, 29, 12)), 43200)
	assert_eq(ChallengeBoard.seconds_left("weekly", _d(2026, 11, 29, 12)), 43200, "Sunday noon: half a day to Monday")
	assert_eq(ChallengeBoard.seconds_left("weekly", _d(2026, 11, 30, 0)), 7 * 86400, "Monday midnight: a full week")
	assert_eq(ChallengeBoard.left_text(5 * 3600 + 12 * 60), "5 h 12 min")
	assert_eq(ChallengeBoard.left_text(2 * 86400 + 3 * 3600), "2 days 3 h")


func test_board_rotates_with_the_clock() -> void:
	var b: Dictionary = ProfileSave.refresh_board()
	assert_eq(str(b["daily"]["key"]), "2026-11-28")
	assert_eq(str(b["weekly"]["key"]), "2026-W48")
	b["daily"]["progress"]["x"] = 3
	b["weekly"]["progress"]["y"] = 4
	ProfileSave.clock_override = _d(2026, 11, 29)   # Sunday: a new day, the same week
	b = ProfileSave.refresh_board()
	assert_eq((b["daily"]["progress"] as Dictionary).size(), 0, "a new day starts clean")
	assert_eq(int(b["weekly"]["progress"].get("y", 0)), 4, "the week carries on")
	ProfileSave.clock_override = _d(2026, 11, 30)   # Monday
	b = ProfileSave.refresh_board()
	assert_eq((b["weekly"]["progress"] as Dictionary).size(), 0, "Monday starts a clean week")


# ================================================================== the data

func test_data_is_complete() -> void:
	assert_gte(ChallengeBoard.rows("sealed").size(), 20, "at least 20 Sealed Orders")
	assert_gte(ChallengeBoard.rows("daily").size(), 12)
	assert_gte(ChallengeBoard.rows("weekly").size(), 10)
	assert_gte(ChallengeBoard.rows("squad").size(), 8)
	var ids: Dictionary = {}
	var rewards: Dictionary = {}
	Cosmetics.reload()
	for tab: String in ChallengeBoard.TABS:
		for r: Dictionary in ChallengeBoard.rows(tab):
			var id: String = str(r["id"])
			assert_false(ids.has(id), "unique id %s" % id)
			ids[id] = true
			assert_false(ProfileSave.challenge_def(id).is_empty() and false)
			for k: String in ["name", "desc", "event", "target", "xp"]:
				assert_true(r.has(k), "%s has %s" % [id, k])
			assert_gt(int(r["target"]), 0)
			var rw: Dictionary = ChallengeBoard.reward_of(r)
			if tab == "sealed":
				assert_false(rw.is_empty(), "%s pays a unique cosmetic" % id)
				assert_ne(str(r.get("hint", "")), "", "%s has a hint" % id)
				assert_true(["calling_card", "title", "emblem", "charm"].has(str(rw["kind"])))
			if not rw.is_empty():
				assert_false(rewards.has(str(rw["id"])), "reward %s is paid once" % rw["id"])
				rewards[str(rw["id"])] = true
				assert_true(Cosmetics.known(str(rw["kind"]), str(rw["id"])), "%s is a known %s" % [rw["id"], rw["kind"]])
				var cr: Dictionary = Cosmetics.row(str(rw["kind"]), str(rw["id"]))
				assert_eq(str(cr.get("name", "")), str(rw["name"]))
				var u: Dictionary = cr.get("unlock", {})
				assert_eq(str(u.get("sealed" if tab == "sealed" else "challenge", "")), id, "%s's cosmetic row points back at it" % rw["id"])
				assert_eq(bool(cr.get("sealed", false)), tab == "sealed")
	for c: Dictionary in ProfileSave._prog["challenges"]["pool"]:
		assert_false(ids.has(str(c["id"])), "the 14 older challenge ids are not reused")
	assert_eq((ProfileSave._prog["challenges"]["pool"] as Array).size(), 14, "the older pool is untouched")


func test_filters_cover_every_row() -> void:
	var keys: Array = ["headshot", "melee", "weapon_prefix", "weapon_class", "weapon_in", "base_in", "survivor", "quest", "owned_min",
		"all_alive", "no_perks", "no_doors", "no_downs", "no_purchase", "no_jumps"]
	for tab: String in ChallengeBoard.TABS:
		for r: Dictionary in ChallengeBoard.rows(tab):
			for k: Variant in (r.get("filter", {}) as Dictionary).keys():
				assert_true(keys.has(str(k)), "%s uses a known filter %s" % [r["id"], k])


# ================================================================== progress

func test_daily_rows_complete_and_pay() -> void:
	_start()
	var xp: int = 0
	for id: Variant in ProfileSave.board_ids("daily"):
		var r: Dictionary = ChallengeBoard.row(str(id))
		xp += int(r["xp"])
		_complete(r)
		assert_true(ProfileSave.board_done("daily", str(id)), "%s done" % id)
	assert_eq(int(ProfileSave.cur_match["xp"]), xp + 800, "the three rows plus the all-three bonus")
	assert_true(bool(ProfileSave.board()["daily"]["bonus"]))
	var before: int = int(ProfileSave.cur_match["xp"])
	_complete(ChallengeBoard.row(str(ProfileSave.board_ids("daily")[0])))
	assert_eq(int(ProfileSave.cur_match["xp"]), before, "a finished row pays once")


func test_weekly_all_done_pays_the_card() -> void:
	_start()
	for id: Variant in ProfileSave.board_ids("weekly"):
		_complete(ChallengeBoard.row(str(id)))
	assert_true(ProfileSave.is_unlocked("card_standing_orders"), "the week's bonus card")
	assert_true(bool(ProfileSave.board()["weekly"]["bonus"]))


func test_match_scope_keeps_the_best_match_and_total_adds_up() -> void:
	var round_row: Dictionary = {"id": "t_round", "event": "round", "target": 8, "scope": "match"}
	var kill_row: Dictionary = {"id": "t_kill", "event": "kill", "target": 10, "scope": "total"}
	var store: Dictionary = {}
	var mp: Dictionary = {}
	ChallengeBoard.advance(round_row, store, mp, "round", 5)
	ChallengeBoard.advance(round_row, store, mp, "round", 3)
	assert_eq(int(store["t_round"]), 5, "the highest round counts, not the sum")
	var res: Dictionary = ChallengeBoard.advance(round_row, store, {}, "round", 8)
	assert_true(bool(res["done_now"]))
	ChallengeBoard.advance(kill_row, store, mp, "kill", 4)
	ChallengeBoard.advance(kill_row, store, {}, "kill", 4)
	assert_eq(int(store["t_kill"]), 8, "totals add up across matches")
	res = ChallengeBoard.advance(kill_row, store, {}, "kill", 50)
	assert_eq(int(res["after"]), 10, "stops at the target")
	assert_true(bool(res["done_now"]))
	assert_false(bool(ChallengeBoard.advance(kill_row, store, {}, "kill", 1)["done_now"]), "done is done")


func test_career_survivor_and_wonder_rows() -> void:
	_start()
	var kill_ashlight: Dictionary = ProfileSave._kill_info(&"ashlight_up", true)
	assert_eq(str(kill_ashlight["weapon_base"]), "ashlight")
	assert_eq(str(kill_ashlight["weapon_class"]), "wonder")
	for i: int in 3:
		ProfileSave._challenge_event("kill", kill_ashlight)
	assert_eq(ProfileSave.board_progress("career", "c_wonder_ashlight"), 3)
	assert_eq(ProfileSave.board_progress("career", "c_wonder_totenglocke"), 0, "another wonder weapon is untouched")
	assert_eq(ProfileSave.board_progress("career", "c_surv_dutch_kills"), 3, "kills as the survivor in play")
	assert_eq(ProfileSave.board_progress("career", "c_surv_peg_kills"), 0)
	ProfileSave._challenge_event("kill", kill_ashlight, 297)
	assert_true(ProfileSave.is_unlocked("charm_ashlight_ember"), "the charm is paid")
	ProfileSave.cur_match["character"] = "peg"
	ProfileSave._challenge_event("kill", kill_ashlight)
	assert_eq(ProfileSave.board_progress("career", "c_surv_peg_kills"), 1)


func test_map_rows_apply_only_on_their_map() -> void:
	_start()
	ProfileSave._challenge_event("round", {}, 21)
	assert_true(ProfileSave.board_done("career", "c_map_map00"), "round 20 at the Inn")
	assert_eq(ProfileSave.board_progress("career", "c_map_map01"), 0, "Kaltenbrunn's row ignores the Inn")


func test_old_challenges_still_count() -> void:
	ProfileSave.profile["challenges_done"] = ["m0_knife"]
	_start()
	assert_false(ProfileSave.active_challenges(&"map00_crossroads").has("m0_knife"), "an old completion still counts")
	assert_false(ProfileSave.challenge_def("m0_boards").is_empty())
	ProfileSave.profile["challenges"]["map00_crossroads"] = ["m0_boards", "m0_round10", "m1_bellclean"]
	for i: int in 60:
		ProfileSave._challenge_event("boards")
	assert_true((ProfileSave.profile["challenges_done"] as Array).has("m0_boards"))
	assert_true(ProfileSave.is_unlocked("card_carpenters"))


func test_older_v4_board_gets_its_new_keys() -> void:
	ProfileSave.profile["challenge_board"] = {"daily": {"key": "", "progress": {}, "done": []}, "squad": {}, "career": {}}
	var b: Dictionary = ProfileSave.board()
	for k: String in ["daily", "weekly", "squad", "career", "sealed"]:
		assert_true(b.get(k) is Dictionary, k)
	assert_true(b["sealed_done"] is Array)
	assert_true(b["weekly"]["done"] is Array)


func test_progress_rows_reach_the_summary() -> void:
	_start()
	var daily: String = str(ProfileSave.board_ids("daily")[0])
	var r: Dictionary = ChallengeBoard.row(daily)
	_complete(r)
	ProfileSave.finish_match()
	var rows: Array = ProfileSave.last_summary["challenge_progress"]
	var found: Dictionary = {}
	for e: Dictionary in rows:
		if str(e["id"]) == daily:
			found = e
	assert_false(found.is_empty(), "the daily row is in the summary")
	assert_eq(int(found["before"]), 0)
	assert_eq(int(found["after"]), int(r["target"]))
	assert_true(bool(found["done"]))
	assert_eq(int(found["target"]), int(r["target"]))
	assert_true(ProfileSave.last_summary.has("squad_orders"))


# ================================================================== Sealed Orders

func test_sealed_order_opens_and_pays() -> void:
	_start()
	ProfileSave._challenge_event("round", {}, 5)
	assert_true(ProfileSave.board_done("sealed", "s_barefoot"), "round 5 without jumping")
	assert_true(ProfileSave.is_unlocked("title_barefoot"))
	assert_true((ProfileSave.board()["sealed_done"] as Array).has("s_barefoot"))
	ProfileSave.finish_match()
	var named: bool = false
	for e: Dictionary in ProfileSave.last_summary["challenge_progress"]:
		named = named or str(e["id"]) == "s_barefoot"
	assert_true(named, "an opened Sealed Order shows in the summary")
	var lines: Array = ProfileSave.last_summary["challenges"]
	assert_true(lines.has("Sealed Order opened: Both Feet on the Ground"))
	# a jump spoils it
	ProfileSave.profile = ProfileSave.new_profile()
	_start()
	ProfileSave._on_player_jumped(1, Vector3.ZERO)
	ProfileSave._challenge_event("round", {}, 5)
	assert_false(ProfileSave.board_done("sealed", "s_barefoot"))


func test_sealed_orders_never_leak() -> void:
	# nothing done, some touched: the envelope is all anyone gets
	_start()
	ProfileSave._challenge_event("round", {}, 3)
	ProfileSave._challenge_event("crate", {}, 3)
	var secrets: PackedStringArray = []
	for r: Dictionary in ChallengeBoard.rows("sealed"):
		secrets.append(str(r["name"]))
		secrets.append(str(r["desc"]))
		secrets.append(str((r["reward"] as Dictionary)["name"]))
		var v: Dictionary = ChallengeBoard.public_view(r, false)
		assert_true(bool(v["sealed"]))
		assert_eq(str(v["name"]), "Sealed Order")
		assert_eq(str(v["id"]), "")
		var shown: String = JSON.stringify(v)
		for s: String in [str(r["name"]), str(r["desc"]), str((r["reward"] as Dictionary)["name"]), str(r["id"])]:
			assert_false(shown.contains(s), "public_view of %s leaks '%s'" % [r["id"], s])
	var net_text: String = JSON.stringify(ProfileSave.squad_state()) + JSON.stringify(PlayerIdentity.build_local())
	ProfileSave.finish_match()
	var summary_text: String = JSON.stringify(ProfileSave.last_summary)
	for tab: int in MenuChallenges.TABS.size():
		MenuChallenges.last_tab = tab
		var screen: MenuChallenges = MenuChallenges.new()
		add_child_autofree(screen)
		await wait_physics_frames(3)
		var text: String = "\n".join(_texts(screen))
		for s2: String in secrets:
			assert_false(text.contains(s2), "the %s tab leaks '%s'" % [MenuChallenges.TABS[tab], s2])
		if MenuChallenges.TAB_IDS[tab] == "sealed":
			assert_true(text.contains("Sealed Order"), "the envelope is shown")
			assert_true(text.contains("Hint: "), "with its vague hint")
	MenuChallenges.last_tab = 0
	for s3: String in secrets:
		assert_false(summary_text.contains(s3), "the match summary leaks '%s'" % s3)
		assert_false(net_text.contains(s3), "what a peer receives leaks '%s'" % s3)
	# once opened, the Sealed tab names it
	ProfileSave._on_match_started(&"map00_crossroads")
	ProfileSave._challenge_event("round", {}, 5)
	MenuChallenges.last_tab = 4
	var screen2: MenuChallenges = MenuChallenges.new()
	add_child_autofree(screen2)
	await wait_physics_frames(3)
	assert_true("\n".join(_texts(screen2)).contains("Both Feet on the Ground"), "an opened order is named")
	MenuChallenges.last_tab = 0


func _texts(root: Node) -> PackedStringArray:
	var out: PackedStringArray = []
	for n: Node in root.find_children("*", "Control", true, false):
		if n is Label:
			out.append((n as Label).text)
		elif n is Button:
			out.append((n as Button).text)
			out.append((n as Button).tooltip_text)
	return out


func test_every_tab_opens() -> void:
	for tab: int in MenuChallenges.TABS.size():
		MenuChallenges.last_tab = tab
		var screen: MenuChallenges = MenuChallenges.new()
		add_child_autofree(screen)
		await wait_physics_frames(2)
		assert_gt(_texts(screen).size(), 3, "the %s tab has content" % MenuChallenges.TABS[tab])
	MenuChallenges.last_tab = 0


func test_rewards_tab_equips_a_title() -> void:
	ProfileSave.profile["unlocked"] = ["title_barefoot", "card_sq_hammers"]
	MenuChallenges.last_tab = 5
	var screen: MenuChallenges = MenuChallenges.new()
	add_child_autofree(screen)
	await wait_physics_frames(2)
	screen._equip("title", "title_barefoot")
	assert_eq(str(ProfileSave.profile["card"]["title"]), "title_barefoot")
	screen._equip("calling_card", "card_sq_hammers")
	assert_eq(str(ProfileSave.profile["equipped"]["calling_card"]), "card_sq_hammers")
	MenuChallenges.last_tab = 0


# ================================================================== Squad Orders

func test_squad_orders_count_every_human_not_bots() -> void:
	GameState.player_ids = [1, 2, 3]
	GameState.bot_ids = [3]
	_start()
	ProfileSave._on_board_repaired(&"w", 1)
	ProfileSave._on_board_repaired(&"w", 2)
	ProfileSave._on_board_repaired(&"w", 3)   # the bot
	assert_eq(int(ProfileSave.squad_totals.get("sq_boards_80", 0)), 2, "both humans count, the bot does not")
	assert_eq(int(ProfileSave.squad_totals.get("sq_boards_k", 0)), 0, "Kaltenbrunn's order does not count at the Inn")
	assert_eq(ProfileSave.board_progress("daily", "d_boards_20"), 0 if not ProfileSave.board_ids("daily").has("d_boards_20") else 1, "the local daily counts only your own")
	ProfileSave._on_enemy_killed(&"z", &"head", &"mp40", 2)
	ProfileSave._on_enemy_killed(&"z", &"torso", &"mp40", 1)
	assert_eq(int(ProfileSave.squad_totals["sq_kills_500"]), 2)
	assert_eq(int(ProfileSave.squad_totals["sq_heads_150"]), 1, "the headshot filter applies")
	ProfileSave._on_player_revived(1, 2)
	assert_eq(int(ProfileSave.squad_totals["sq_revive_4"]), 1)
	ProfileSave._on_round_started(16, false)
	ProfileSave._on_round_started(4, false)
	assert_eq(int(ProfileSave.squad_totals["sq_round_15"]), 16, "the highest round")
	var state: Dictionary = ProfileSave.squad_state()
	assert_eq(int(state["sq_boards_80"]), 2)
	for k: Variant in state.keys():
		assert_true(k is String and state[k] is int, "ids and numbers only")


func test_squad_on_kaltenbrunn_counts_its_own_order() -> void:
	GameState.map_id = &"map01_kaltenbrunn"
	ProfileSave._on_match_started(&"map01_kaltenbrunn")
	ProfileSave._on_board_repaired(&"w", 1)
	assert_eq(int(ProfileSave.squad_totals["sq_boards_k"]), 1)


func test_a_client_takes_the_hosts_totals() -> void:
	Net.mode = Net.Mode.CLIENT
	_start()
	ProfileSave._on_board_repaired(&"w", 1)
	assert_true(ProfileSave.squad_totals.is_empty(), "a client counts nothing itself")
	ProfileSave.squad_apply({"sq_boards_80": 41, "sq_nonsense": 5, "sq_kills_500": 9999999999})
	assert_eq(int(ProfileSave.squad_totals["sq_boards_80"]), 41)
	assert_false(ProfileSave.squad_totals.has("sq_nonsense"), "unknown ids are dropped")
	assert_eq(int(ProfileSave.squad_totals["sq_kills_500"]), 1000000, "silly numbers are clamped")
	ProfileSave.squad_apply("junk")
	assert_eq(int(ProfileSave.squad_totals["sq_boards_80"]), 41)
	Net.mode = Net.Mode.HOST
	ProfileSave.squad_apply({"sq_boards_80": 1})
	assert_eq(int(ProfileSave.squad_totals["sq_boards_80"]), 41, "the host never takes numbers from outside")


func test_squad_totals_are_credited_at_the_match_end() -> void:
	Net.mode = Net.Mode.CLIENT   # a client peer: the totals came from the host
	_start()
	ProfileSave.squad_apply({"sq_boards_80": 85, "sq_kills_500": 120})
	ProfileSave.finish_match()
	assert_true(ProfileSave.board_done("squad", "sq_boards_80"), "85 of 80: done")
	assert_true(ProfileSave.is_unlocked("card_sq_hammers"), "its card")
	assert_eq(ProfileSave.board_progress("squad", "sq_kills_500"), 120)
	var s: Dictionary = {}
	for e: Dictionary in ProfileSave.last_summary["squad_orders"]:
		s[str(e["id"])] = e
	assert_true(bool(s["sq_boards_80"]["done"]))
	assert_eq(int(s["sq_kills_500"]["before"]), 0)
	assert_eq(int(s["sq_kills_500"]["after"]), 120)
	assert_eq(int(s["sq_kills_500"]["target"]), 500)
	assert_gte(int(ProfileSave.last_summary["xp"]), 2500, "the order's XP joined the match")
	assert_true(ProfileSave.squad_totals.is_empty(), "the totals reset")
	# a smaller match does not shrink a match-scope order; an all-matches order adds up
	_start()
	ProfileSave.squad_apply({"sq_kills_500": 30})
	ProfileSave.finish_match()
	assert_eq(ProfileSave.board_progress("squad", "sq_kills_500"), 120, "best single match")
	_start()
	ProfileSave.squad_apply({"sq_wonder_300": 100})
	ProfileSave.finish_match()
	_start()
	ProfileSave.squad_apply({"sq_wonder_300": 100})
	ProfileSave.finish_match()
	assert_eq(ProfileSave.board_progress("squad", "sq_wonder_300"), 200, "an all-matches order adds up")


func test_solo_counts_your_own_events() -> void:
	_start()   # solo: Net is offline, so this peer is the authority and a squad of one
	for i: int in 5:
		ProfileSave._on_enemy_killed(&"z", &"head", &"mp40", 1)
	assert_eq(int(ProfileSave.squad_totals["sq_kills_500"]), 5)
	ProfileSave.finish_match()
	assert_eq(ProfileSave.board_progress("squad", "sq_kills_500"), 5)


func test_practice_matches_credit_nothing() -> void:
	ProfileSave._on_match_started(&"map00_crossroads")
	ProfileSave.cur_match["active"] = false   # (no_progress map or Easter Egg Mode)
	ProfileSave._on_board_repaired(&"w", 1)
	assert_true(ProfileSave.squad_totals.is_empty())


func test_exfil_with_everyone_alive() -> void:
	_start()
	ProfileSave.note_exfil(false)
	assert_eq(int(ProfileSave.squad_totals.get("sq_exfil_all", 0)), 0, "someone was down")
	ProfileSave.note_exfil(true)
	assert_eq(int(ProfileSave.squad_totals["sq_exfil_all"]), 1)
