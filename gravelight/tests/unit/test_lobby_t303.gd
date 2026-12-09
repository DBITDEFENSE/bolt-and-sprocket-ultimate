extends GutTest
## UPDATE 22 section 6 (T-303): the lobby overhaul's rules and parts without a network: lobby tags (data, the mock
## table's column and its fallback, the Supabase backend before and after 0003_lobby_tags.sql, Quick Match's tag
## filter), the map vote (ties to the host's pick), the Play Again vote, the kick block, recent squadmates, the
## invite line, the 3D squad lineup's slots and the Play Again panel's text. The flows over a real WebRTC session
## are smoke_lobby and smoke_webrtc.

const T0: float = 1_800_000_000.0
const TOKEN_A: String = "aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa"
const MAPS: Array = ["map00_crossroads", "map01_kaltenbrunn", "map02_totenhafen"]


func _row(code: String, extra: Dictionary = {}) -> Dictionary:
	var r: Dictionary = {"code": code, "map_id": "map00_crossroads", "is_public": true, "host_name": "Hosty",
		"players": [{"name": "Hosty", "character": "dutch", "ready": true, "pid": 1}], "fill_bots": false, "max_players": 4}
	r.merge(extra, true)
	return r


# ---------------------------------------------------------------- tags

func test_tag_data_matches_the_sql_constraint() -> void:
	var ids: PackedStringArray = LobbyRules.tag_ids()
	assert_eq(Array(ids), ["casual", "high_round", "egg_hunt", "campaign"], "the four lobby tags of the work order")
	assert_eq(Array(ids), Array(MockLobbyBackend.TAG_IDS), "the mock table checks the same list")
	var sql: String = FileAccess.get_file_as_string("res://supabase/migrations/0003_lobby_tags.sql")
	assert_true(sql.contains("add column if not exists tags"), "0003 adds the column, safe to re-run")
	for id: String in ids:
		assert_true(sql.contains("\"%s\"" % id), "0003's check constraint allows %s" % id)
	assert_eq(LobbyRules.tag_name("campaign"), "Campaign Run")
	assert_eq(LobbyRules.tag_name("high_round"), "High Round")


func test_clean_tags_keeps_known_ids_once_in_data_order() -> void:
	assert_eq(LobbyRules.clean_tags(["egg_hunt", "casual", "casual", "nope", 4]), ["casual", "egg_hunt"])
	assert_eq(LobbyRules.clean_tags("casual"), [], "not an array")
	assert_eq(LobbyRules.clean_tags(null), [])
	assert_eq(LobbyRules.tags_text(["campaign", "casual"]), "Casual  ·  Campaign Run")


func test_row_tags_read_the_column_then_the_host_entry() -> void:
	assert_eq(LobbyRules.row_tags(_row("AAAAAA", {"tags": ["high_round"]})), ["high_round"], "the 0003 column")
	var fallback: Dictionary = _row("BBBBBB")
	((fallback["players"] as Array)[0] as Dictionary)["tags"] = ["egg_hunt"]
	assert_eq(LobbyRules.row_tags(fallback), ["egg_hunt"], "no column (the live 0001 table): the host's player entry")
	assert_eq(LobbyRules.row_tags(_row("CCCCCC")), [])
	assert_true(LobbyRules.row_has_tag(fallback, "egg_hunt"))
	assert_false(LobbyRules.row_has_tag(fallback, "casual"))
	assert_true(LobbyRules.row_has_tag(fallback, ""), "no filter matches everything")


func test_mock_table_stores_and_updates_tags() -> void:
	var t: MockLobbyBackend = MockLobbyBackend.new()
	var c: Dictionary = t.create(_row("TAGSAA", {"tags": ["casual", "egg_hunt"]}), TOKEN_A, T0)
	assert_true(bool(c["ok"]), str(c["error"]))
	assert_eq((t.list(T0)[0] as Dictionary)["tags"], ["casual", "egg_hunt"], "Browse rows carry the tags")
	t.update("TAGSAA", TOKEN_A, {"tags": ["high_round"]}, T0 + 1.0)
	assert_eq((t.rows["TAGSAA"] as Dictionary)["tags"], ["high_round"])
	t.update("TAGSAA", TOKEN_A, {"tags": ["not_a_tag"]}, T0 + 2.0)
	assert_eq((t.rows["TAGSAA"] as Dictionary)["tags"], ["high_round"], "a bad tags patch keeps the old ones (as the SQL does)")
	var t2: MockLobbyBackend = MockLobbyBackend.new()
	assert_false(bool(t2.create(_row("TAGSBB", {"tags": ["casual", "casual", "casual", "casual", "casual"]}), TOKEN_A, T0)["ok"]), "at most 4")
	assert_false(MockLobbyBackend.is_valid_tags(["casual", 3]))
	assert_true(MockLobbyBackend.is_valid_tags([]))


func test_mock_table_without_the_column_acts_like_the_live_0001_table() -> void:
	var t: MockLobbyBackend = MockLobbyBackend.new()
	t.tags_column = false
	assert_eq(str(t.create(_row("NOCOLA", {"tags": ["casual"]}), TOKEN_A, T0)["error"]), "unknown_column", "an insert naming tags fails")
	var ok: Dictionary = t.create(_row("NOCOLB"), TOKEN_A, T0)
	assert_true(bool(ok["ok"]))
	assert_false((t.rows["NOCOLB"] as Dictionary).has("tags"))
	t.update("NOCOLB", TOKEN_A, {"tags": ["casual"]}, T0 + 1.0)
	assert_false((t.rows["NOCOLB"] as Dictionary).has("tags"), "the update ignores a key the table doesn't have")


func test_quick_match_filters_on_a_tag() -> void:
	var tagged: Dictionary = _row("TAGGED", {"tags": ["egg_hunt"], "players": [{"pid": 1}, {"pid": 2}]})
	var plain: Dictionary = _row("PLAINA")
	var fall: Dictionary = _row("FALLBK", {"players": [{"pid": 1, "tags": ["egg_hunt"]}, {"pid": 2}, {"pid": 3}]})
	var rows: Array = [plain, tagged, fall]
	assert_eq(str(LobbyService.pick_quick_match(rows)["code"]), "PLAINA", "no filter: the emptiest")
	assert_eq(str(LobbyService.pick_quick_match(rows, "", "egg_hunt")["code"]), "TAGGED", "the emptiest with the tag")
	assert_eq(str(LobbyService.pick_quick_match([plain, fall], "", "egg_hunt")["code"]), "FALLBK", "the fallback entry counts")
	assert_true(LobbyService.pick_quick_match(rows, "", "campaign").is_empty(), "none: Quick Match makes one with the tag")


class FakeSupabase extends SupabaseLobbyBackend:
	var sent: Array = []
	var answer_ok: bool = true
	var answer_err: String = ""

	func _send(method: int, path: String, body: Variant, _extra: Array, cb: Callable, _retries: int = -1) -> void:
		sent.append([method, path, body])
		cb.call(answer_ok, [] if answer_ok else null, answer_err)


func test_supabase_backend_sends_tags_only_once_the_column_exists() -> void:
	var b: FakeSupabase = FakeSupabase.new("https://example.invalid", "anon")
	b.answer_ok = false
	b.answer_err = "http_400"   # the live 0001 table: "column lobbies.tags does not exist"
	add_child_autofree(b)   # _ready probes
	assert_eq(b.tags_column, 0, "a 400 on the probe: no column")
	assert_true(str(b.sent[0][1]).contains("select=tags"))
	b.answer_ok = true
	b.sent.clear()
	b.request("create", {"row": _row("SUPAAA", {"tags": ["casual"]}), "host_token": TOKEN_A}, func(_a: bool, _r: Variant, _e: String) -> void: pass)
	assert_false((b.sent[0][2] as Dictionary).has("tags"), "the insert leaves tags out (it would fail on the 0001 table)")
	b.request("list", {}, func(_a: bool, _r: Variant, _e: String) -> void: pass)
	assert_false(str(b.sent[1][1]).contains("tags"), "the Browse select doesn't name the column")
	b.request("update", {"code": "SUPAAA", "host_token": TOKEN_A, "patch": {"tags": ["casual"], "map_id": "x"}}, func(_a: bool, _r: Variant, _e: String) -> void: pass)
	var patch: Dictionary = (b.sent[2][2] as Dictionary)["patch"]
	assert_false(patch.has("tags"))
	assert_true(patch.has("map_id"))
	assert_false(b.supports_tags())
	# after 0003: the column is there
	b.tags_column = 1
	b.sent.clear()
	b.request("create", {"row": _row("SUPABB", {"tags": ["casual"]}), "host_token": TOKEN_A}, func(_a: bool, _r: Variant, _e: String) -> void: pass)
	assert_eq((b.sent[0][2] as Dictionary).get("tags", []), ["casual"])
	b.request("list", {}, func(_a: bool, _r: Variant, _e: String) -> void: pass)
	assert_true(str(b.sent[1][1]).contains(",tags"))
	assert_true(b.supports_tags())


func test_supabase_probe_network_error_stays_unknown() -> void:
	var b: FakeSupabase = FakeSupabase.new("https://example.invalid", "anon")
	b.answer_ok = false
	b.answer_err = "network"
	add_child_autofree(b)
	assert_eq(b.tags_column, -1, "no answer: ask again later")
	b.answer_ok = true
	b.probe_tags()
	assert_eq(b.tags_column, 1)


func test_settings_are_cleaned() -> void:
	var s: Dictionary = LobbyService.clean_settings({"tags": ["egg_hunt", "x"], "classic": 1, "egg_mode": "sparse",
		"vote_on": true, "start_round": 15, "junk": 1}, "map00_crossroads")
	assert_eq(s["tags"], ["egg_hunt"])
	assert_eq(s["classic"], true)
	assert_eq(s["egg_mode"], "sparse")
	assert_eq(s["vote_on"], true)
	assert_eq(s["start_round"], 0, "no map's data allows a starting round yet")
	assert_false(s.has("junk"))
	assert_false(LobbyService.clean_settings({"egg_mode": "chaos"}, "").has("egg_mode"))
	assert_eq(LobbyRules.start_rounds("map00_crossroads"), [], "the starting-round setting stays hidden")


# ---------------------------------------------------------------- map vote

func test_vote_choices_put_the_host_first_and_are_stable() -> void:
	var pool: Array = ["map00_crossroads", "map01_kaltenbrunn", "map02_totenhafen", "map03_x", "map04_y"]
	var a: Array = LobbyRules.vote_choices("map01_kaltenbrunn", pool, 3, 99)
	assert_eq(a.size(), 3)
	assert_eq(a[0], "map01_kaltenbrunn", "the host's pick first")
	assert_eq(a, LobbyRules.vote_choices("map01_kaltenbrunn", pool, 3, 99), "same seed, same maps")
	var uniq: Dictionary = {}
	for m: Variant in a:
		uniq[m] = true
	assert_eq(uniq.size(), 3, "no map twice")
	assert_eq(LobbyRules.vote_choices("map00_crossroads", ["map00_crossroads"], 3, 1), ["map00_crossroads"], "a small pool gives fewer")


func test_vote_winner_majority_and_ties_to_the_host() -> void:
	assert_eq(LobbyRules.vote_winner(MAPS, {1: MAPS[0], 2: MAPS[1], 3: MAPS[1]}, [1, 2, 3], MAPS[0]), MAPS[1], "most votes")
	assert_eq(LobbyRules.vote_winner(MAPS, {1: MAPS[2], 2: MAPS[1]}, [1, 2], MAPS[2]), MAPS[2], "a tie goes to the host's pick")
	assert_eq(LobbyRules.vote_winner(MAPS, {}, [1, 2], MAPS[0]), MAPS[0], "no votes: the host's pick")
	assert_eq(LobbyRules.vote_winner(MAPS, {2: MAPS[1], 3: MAPS[2]}, [1, 2, 3], MAPS[0]), MAPS[1],
		"a tie the host's pick isn't in: the first tied map in the vote's order")
	assert_eq(LobbyRules.vote_winner(MAPS, {1: MAPS[0], 2: MAPS[1], 9: MAPS[1]}, [1, 2], MAPS[0]), MAPS[0],
		"a player who left doesn't count (1-1: the host's pick)")
	assert_eq(LobbyRules.vote_winner(MAPS, {1: "map99_nowhere", 2: MAPS[2]}, [1, 2], MAPS[0]), MAPS[2], "a vote for an unlisted map is ignored")


# ---------------------------------------------------------------- Play Again

func test_play_again_needs_a_majority_of_the_humans() -> void:
	var humans: Array = [1, 2]
	assert_eq(LobbyRules.play_again_result({1: "again"}, humans, "again"), "", "1 of 2 is no majority")
	assert_eq(LobbyRules.play_again_result({1: "again", 2: "again"}, humans, "again"), "again")
	assert_eq(LobbyRules.play_again_result({1: "lobby", 2: "lobby"}, humans, "lobby"), "lobby")
	assert_eq(LobbyRules.play_again_result({1: "again", 2: "lobby"}, humans, "again"), "again", "split, all voted: the host's vote")
	assert_eq(LobbyRules.play_again_result({1: "lobby", 2: "again"}, humans, "lobby"), "lobby")
	assert_eq(LobbyRules.play_again_result({1: "again", 2: "leave"}, humans, "again"), "again", "the leaver doesn't count: 1 of 1 staying")
	assert_eq(LobbyRules.play_again_result({1: "again", 2: "again", 3: "lobby"}, [1, 2, 3], "again"), "again", "2 of 3")
	assert_eq(LobbyRules.play_again_result({1: "again"}, [1, 2, 3], "again"), "")
	assert_eq(LobbyRules.play_again_result({1: "again"}, [1, 2, 3], "again", true), "lobby", "time's up without a majority: back to lobby")
	assert_eq(LobbyRules.play_again_result({1: "again"}, [1], "again"), "again", "a lone host with bots")
	assert_eq(LobbyRules.play_again_result({1: "leave", 2: "leave"}, humans, "leave"), "lobby", "nobody stays")
	assert_eq(LobbyRules.play_again_result({1: "again", 7: "again"}, humans, "again"), "", "a pid who isn't here doesn't vote")
	var t: Dictionary = LobbyRules.play_again_tally({1: "again", 2: "leave"}, humans)
	assert_eq([t["again"], t["lobby"], t["leave"], t["voted"], t["humans"]], [1, 0, 1, 2, 2])


func test_play_again_panel_text() -> void:
	assert_eq(PlayAgainPanel.status_text({"open": false, "result": ""}), "Waiting for the host...")
	assert_true(PlayAgainPanel.status_text({"open": true, "again": 1, "lobby": 0, "leave": 0, "voted": 1, "humans": 2, "seconds_left": 12.2}).contains("1 of 2 voted"))
	assert_true(PlayAgainPanel.status_text({"result": "again"}).contains("Same squad"))
	assert_true(PlayAgainPanel.status_text({"result": "lobby"}).contains("lobby"))


func test_play_again_ignores_votes_when_closed() -> void:
	var saved: Dictionary = Net.play_again
	Net.play_again = {}
	Net.play_again_vote("again")
	assert_true(Net.play_again.is_empty(), "no vote open: nothing recorded")
	Net.play_again_vote("explode")
	Net.play_again = saved


# ---------------------------------------------------------------- kick block

func test_kick_block_runs_out() -> void:
	var blocks: Dictionary = {"tok": 40_000}
	assert_almost_eq(LobbyRules.block_left_s(blocks, "tok", 10_000), 30.0, 0.01)
	assert_eq(LobbyRules.block_left_s(blocks, "tok", 41_000), 0.0)
	assert_eq(LobbyRules.block_left_s(blocks, "other", 10_000), 0.0)
	assert_eq(LobbyRules.block_left_s(blocks, "", 10_000), 0.0, "no token, no block")
	assert_true(LobbyRules.kicked_message(29.2).contains("30 s"))
	assert_eq(int(LobbyRules.cfg().get("kick_block_s", 0)), 30, "the work order's 30 s")


func test_net_join_block_uses_the_kick_clock() -> void:
	var saved: Dictionary = Net._kick_blocks.duplicate()
	var off: int = Net.kick_clock_offset_ms
	Net._kick_blocks = {"tok-k": Time.get_ticks_msec() + 30_000}
	assert_gt(Net.join_block_left("tok-k"), 29.0)
	Net.kick_clock_offset_ms = 31_000
	assert_eq(Net.join_block_left("tok-k"), 0.0, "30 s later the token is welcome again")
	Net.kick_clock_offset_ms = off
	Net._kick_blocks = saved


func test_kick_refused_offline_and_for_the_host() -> void:
	assert_false(Net.kick(1))
	assert_false(Net.kick(2), "offline: no lobby to kick from")


func test_client_side_kick_memory() -> void:
	Lobbies._kicked_codes["KICKED"] = Time.get_unix_time_from_system() + 20.0
	assert_gt(Lobbies.kicked_seconds_left("KICKED"), 18.0)
	assert_eq(Lobbies.kicked_seconds_left("OTHERS"), 0.0)
	Lobbies._kicked_codes.erase("KICKED")
	assert_eq(Lobbies.client_token(), Lobbies.client_token(), "one session token per process (a kick can't be dodged at once)")
	assert_eq(Lobbies.client_token().length(), 32)


# ---------------------------------------------------------------- recent squadmates

func test_recent_squad_newest_first_unique_and_capped() -> void:
	var id: Dictionary = {"tag": "DBIT", "card": {"bg": "card_snow_fence", "emblem": "commendation_1", "title": "title_recruit", "showcase": []}}
	var e: Dictionary = LobbyRules.mate_entry("Clienta", id, "wren", "map00_crossroads", "2026-11-29")
	assert_eq(e.keys().size(), 7)   # UPDATE 30 (T-398): plus "code", the squadmate's friend code ("" when they shared none)
	for k: String in ["name", "tag", "code", "card", "survivor", "map", "date"]:
		assert_true(e.has(k), "the design doc's recent_squad keys: %s" % k)
	assert_eq(e["card"], {"bg": "card_snow_fence", "emblem": "commendation_1", "title": "title_recruit"}, "a card snapshot (ids only)")
	var list: Array = []
	for i: int in 25:
		list = LobbyRules.record_recent(list, [LobbyRules.mate_entry("P%d" % i, {}, "peg", "map00", "d")], 20)
	assert_eq(list.size(), 20, "at most 20")
	assert_eq(str((list[0] as Dictionary)["name"]), "P24", "newest first")
	list = LobbyRules.record_recent(list, [LobbyRules.mate_entry("p10", {}, "dutch", "map01", "d2")], 20)
	assert_eq(str((list[0] as Dictionary)["name"]), "p10")
	var count: int = 0
	for x: Variant in list:
		if str((x as Dictionary)["name"]).to_lower() == "p10":
			count += 1
	assert_eq(count, 1, "the same name + tag once (the newest entry)")
	assert_true(LobbyRules.is_recent_name(list, "  P10 "), "Browse highlight: any case")
	assert_false(LobbyRules.is_recent_name(list, "Stranger"))
	assert_false(LobbyRules.is_recent_name(list, ""))


func test_recent_squad_is_a_v4_profile_key() -> void:
	assert_true(ProfileSave.v4_defaults().has("recent_squad"))
	assert_eq(ProfileSave.v4_defaults()["recent_squad"], [])


# ---------------------------------------------------------------- share code

func test_invite_line_carries_the_code() -> void:
	var line: String = LobbyRules.invite_line("KXMRTA")
	assert_true(line.contains("KXMRTA"))
	assert_true(line.contains("Join with a Code"), "it says where to type it")
	var saved: Dictionary = Net.lobby
	Net.lobby = {"code": "QWERTY"}
	assert_true(Lobbies.share_code().contains("QWERTY"))
	assert_true(Lobbies.last_invite.contains("QWERTY"))
	Net.lobby = saved


# ---------------------------------------------------------------- the 3D squad lineup

func _lrow(pid: int, survivor: String, ready: bool, extra: Dictionary = {}) -> Dictionary:
	var r: Dictionary = {"pid": pid, "survivor": survivor, "outfit": "default", "pistol": "m1911", "camo": "", "ready": ready,
		"name": "Player %d" % pid, "identity": {"tag": "T%d" % pid, "rank": 5 * pid, "prestige": 0}, "bot": false}
	r.merge(extra, true)
	return r


func test_lineup_slots_follow_the_roster() -> void:
	var l: SquadLineup = SquadLineup.new()
	add_child_autofree(l)
	l.sync([_lrow(1, "dutch", true), _lrow(2, "wren", false)], 4)
	assert_eq(l.slots.size(), 2)
	assert_eq(l.joins, 2)
	assert_true((l.slots[1] as Dictionary)["gun"] != null, "the survivor holds their sidearm")
	assert_not_null(((l.slots[1] as Dictionary)["card"] as Control).get_node_or_null("PlayerCard"), "the Player Card floats above")
	assert_true(bool((l.slots[1] as Dictionary)["ready"]))
	assert_true(((l.slots[1] as Dictionary)["tick"] as Control).visible, "ready: a tick on the card")
	assert_false(((l.slots[2] as Dictionary)["tick"] as Control).visible)
	var builds: int = l.builds
	l.sync([_lrow(1, "dutch", true), _lrow(2, "wren", true)], 4)
	assert_eq(l.builds, builds, "a ready change doesn't rebuild the model")
	assert_true(((l.slots[2] as Dictionary)["tick"] as Control).visible)
	l.sync([_lrow(1, "dutch", true), _lrow(2, "wren", true, {"camo": "gold"})], 4)
	assert_eq(l.builds, builds + 1, "a new camo swaps the model")
	l.sync([_lrow(1, "dutch", true)], 4)
	assert_eq(l.leaves, 1, "a player leaving steps out")
	await wait_seconds(0.5)
	assert_false(l.slots.has(2))


func test_lineup_places_and_cards() -> void:
	assert_almost_eq(SquadLineup.slot_x(1, 4, 1.0), -1.5, 0.001)
	assert_almost_eq(SquadLineup.slot_x(4, 4, 1.0), 1.5, 0.001)
	assert_almost_eq(SquadLineup.slot_x(1, 1, 1.0), 0.0, 0.001)
	var lines: PackedStringArray = SquadLineup.plain_card_lines({"tag": "DBIT", "rank": 37, "prestige": 2}, "Devin")
	assert_eq(lines[0], "[DBIT] Devin")
	assert_true(lines[1].contains("Rank 37") and lines[1].contains("Prestige 2"))
	assert_eq(SquadLineup.outfit_of({"outfits": {"peg": "outfit_peg_winter"}}, "peg"), "outfit_peg_winter")
	assert_eq(SquadLineup.outfit_of({}, "peg"), "default")
	assert_eq(SquadLineup.camo_of({"weapons": {"m1911": {"camo": "gold"}}}, "m1911"), "gold")
	assert_eq(SquadLineup.camo_of({"weapons": {"m1911": "junk"}}, "m1911"), "")
	var tex: Texture2D = SquadLineup.card_texture(PlayerIdentity.default_identity(), "Devin")
	assert_not_null(tex, "the card above a survivor is PlayerCard's small card")
	if tex != null:
		assert_eq(Vector2i(tex.get_size()), PlayerCard.size_px(PlayerCard.Size.SMALL))


func test_lineup_reads_net_rows_offline_as_empty() -> void:
	if Net.is_online():
		return
	assert_eq(SquadLineup.rows_from_net(), [], "offline the roster is empty")
