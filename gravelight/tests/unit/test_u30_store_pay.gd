extends GutTest
## T-403 (the review of the Store's merge, T-399): how a match pays Coupons, and four small Store defects.
##   1. a co-op client's match pays its rounds (the client never writes GameState.stats round; it mirrors the round),
##      and a client that drops and rejoins within the grace is not paid the same rounds twice;
##   2. a campaign map that resumed the round count pays only its own rounds (a plain match pays what it did);
##   3. a console round jump (and any debug_set_round) makes the match unpaid;
##   4. the day's first-match bonus: the clock moved back does not pay it again, and a match that earned nothing from
##      rounds or challenges neither pays it nor uses it up;
##   5. a price that changed between the confirm and the click is refused, nothing is charged, the page asks again;
##   6. Customize keeps an unsaved edit after a Store purchase (only what the Store equipped joins the draft);
##   7. the --store-dev switch never counts in a player's game.

const MAP: StringName = &"map00_crossroads"

var _saved_path: String = ""
var _b: LocalStoreBackend = null
var _mode: Variant = null


func before_all() -> void:
	_saved_path = ProfileSave.path
	ProfileSave.path = "user://_test_profile_u30pay_%d.json" % OS.get_process_id()


func before_each() -> void:
	_mode = Net.mode
	Cosmetics.reload()
	StoreCatalog.reload()
	StoreCatalog.dev_override = 0
	ProfileSave.profile = ProfileSave.new_profile()
	ProfileSave.cur_match = {}
	ProfileSave.practice = false
	ProfileSave.live_banner = false
	ProfileSave.today_override = "2026-12-01"
	ProfileSave.clock_override = {}
	ProfileSave.reset_unlock_context()
	GLSettings.values[EggMode.SETTING] = "off"
	GLSettings.values["classic_rules"] = false
	GameState.egg_mode = "off"
	GameState.map_id = MAP
	GameState.character_id = &"dutch"
	GameState.stats[&"round"] = 0
	RoundManager.stop()
	RoundManager.current_round = 0
	_b = LocalStoreBackend.new()
	_b.save_after = false
	_b.now_override = 1800000000
	_b.date_override = {"year": 2026, "month": 12, "day": 9}   # a Wednesday
	StoreBackend.use(_b)
	ProfileSave.profile["store"]["grant_done"] = true   # (the one-time gift by rank would muddle the wallet sums)


func after_each() -> void:
	Net.mode = _mode
	RoundManager.stop()
	RoundManager.current_round = 0
	GameState.stats[&"round"] = 1
	ProfileSave.cur_match = {}
	ProfileSave.practice = false
	StoreBackend.use(null)
	StoreCatalog.dev_override = -1


func after_all() -> void:
	for suffix: String in ["", ".bak1", ".bak2", ".bak3", ".tmp"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(ProfileSave.path + suffix))
	ProfileSave.path = _saved_path
	ProfileSave.cur_match = {}
	ProfileSave.today_override = ""
	ProfileSave.profile = ProfileSave.new_profile()


func _per_round() -> int:
	return int(StoreCatalog.cfg()["earn"]["per_round_survived"])


func _daily() -> int:
	return int(StoreCatalog.cfg()["earn"]["first_match_of_day"])


## A host / solo match from round 1 to `reached` (the game's own match start and end; the stats round as the
## authority writes it).
func _host_match(reached: int, challenges: int = 0) -> Dictionary:
	GameState.stats[&"round"] = 0
	ProfileSave._on_match_started(MAP)
	GameState.stats[&"round"] = reached
	for i: int in challenges:
		(ProfileSave.cur_match["challenges"] as Array).append("A test challenge %d" % i)
	ProfileSave.finish_match()
	return ProfileSave.last_summary.get("coupons", {})


# ================================================================== 1. the co-op client

func test_a_client_match_pays_its_rounds() -> void:
	Net.mode = Net.Mode.CLIENT
	assert_false(Net.is_authority(), "this peer is a client")
	RoundManager.current_round = 30   # the mirror still holds the last match's round when the next one starts
	GameState.stats.erase(&"round")   # a client never writes it
	ProfileSave._on_match_started(MAP)
	assert_eq(ProfileSave.match_round(), 0, "no round seen yet: the stale mirror does not count")
	ProfileSave._on_round_started(1, false)   # the host's round_started reaches the client (NetMatch relays it)
	RoundManager.current_round = 11   # NetMatch.on_state mirrors the host's round
	ProfileSave._on_round_started(11, false)
	assert_eq(ProfileSave.match_round(), 11)
	ProfileSave.finish_match()
	var c: Dictionary = ProfileSave.last_summary["coupons"]
	assert_eq(int(c["survived"]), 10, "round 11 reached: ten rounds survived")
	assert_eq(int(c["rounds"]), 10 * _per_round())
	assert_eq(int(c["daily"]), _daily())
	assert_eq(int(c["total"]), int(c["rounds"]) + int(c["challenges"]) + int(c["daily"]), "(the round events may finish a challenge too)")
	assert_eq(_b.wallet(), int(c["total"]))
	assert_eq(ProfileSave.best_round(MAP), 11, "the client's best round is the round it reached, not 0")


func test_a_client_that_rejoins_is_not_paid_the_same_rounds_twice() -> void:
	Net.mode = Net.Mode.CLIENT
	GameState.stats.erase(&"round")
	ProfileSave._on_match_started(MAP)
	ProfileSave._on_round_started(1, false)
	RoundManager.current_round = 8
	ProfileSave._on_round_started(8, false)
	# the link drops in round 8: the client goes back to the menu and its match is finished there
	ProfileSave.finish_match()
	var first: int = int(ProfileSave.last_summary["coupons"]["survived"])
	assert_eq(first, 7)
	# back within the grace, still in round 8: a new match starts on the client; the mirror still says 8
	ProfileSave._on_match_started(MAP)
	ProfileSave.finish_match()   # gone again before a round started: nothing more
	assert_eq(int(ProfileSave.last_summary["coupons"]["survived"]), 0, "no round started since the rejoin: nothing")
	ProfileSave._on_match_started(MAP)
	ProfileSave._on_round_started(9, false)
	RoundManager.current_round = 12
	ProfileSave._on_round_started(12, false)
	ProfileSave.finish_match()
	var second: int = int(ProfileSave.last_summary["coupons"]["survived"])
	assert_eq(second, 4, "rounds 8 to 11 (round 8 was not paid before: it was the round reached)")
	assert_eq(first + second, 12 - 1, "the whole run, paid once: what one match to round 12 pays")


# ================================================================== 2. campaign maps and the plain match

func test_a_resumed_match_pays_only_its_own_rounds() -> void:
	GameState.stats[&"round"] = 0
	ProfileSave._on_match_started(MAP)
	RoundManager.resume_at(14, 0, 0, 14.0)   # Campaign.on_rounds_started: the count goes on from round 14
	RoundManager.stop()
	assert_eq(int(GameState.stats[&"round"]), 14)
	ProfileSave._on_round_started(15, false)
	GameState.stats[&"round"] = 21
	ProfileSave.finish_match()
	var c: Dictionary = ProfileSave.last_summary["coupons"]
	assert_eq(int(c["survived"]), 7, "resumed at 14, ended on 21: 7 rounds, not 20")
	assert_eq(int(c["rounds"]), 7 * _per_round())


func test_a_resumed_match_left_before_its_first_round_pays_nothing_again() -> void:
	ProfileSave._on_match_started(MAP)
	RoundManager.resume_at(14, 0, 0, 14.0)
	RoundManager.stop()
	ProfileSave.finish_match()   # quit during the arrival grace: the stats round is still 14
	assert_eq(int(ProfileSave.last_summary["coupons"]["survived"]), 0, "the 13 rounds of the map before are not paid again")


func test_a_campaign_run_pays_what_one_match_would() -> void:
	var a: Dictionary = _host_match(15)   # map A: the squad leaves after round 15 (the round reached)
	_b.date_override = {"year": 2026, "month": 12, "day": 9}
	ProfileSave._on_match_started(MAP)
	RoundManager.resume_at(15, 0, 0, 14.0)
	RoundManager.stop()
	ProfileSave._on_round_started(16, false)
	GameState.stats[&"round"] = 21
	ProfileSave.finish_match()
	var b: Dictionary = ProfileSave.last_summary["coupons"]
	assert_eq(int(a["survived"]) + int(b["survived"]), 20, "two maps to round 21 pay 20 rounds, as one match to 21 does")


func test_a_plain_match_pays_what_it_did() -> void:
	var c: Dictionary = _host_match(11, 1)
	assert_eq(int(c["survived"]), 10)
	assert_eq(int(c["rounds"]), 60)
	assert_eq(int(c["challenges"]), 20)
	assert_eq(int(c["total"]), 110, "round 11, one challenge, the day's first: 110 as before")
	# with the round_started the real game emits, the same
	_b.date_override = {"year": 2026, "month": 12, "day": 9}
	ProfileSave._on_match_started(MAP)
	for r: int in range(1, 12):
		ProfileSave._on_round_started(r, false)
		GameState.stats[&"round"] = r
	ProfileSave.finish_match()
	assert_eq(int(ProfileSave.last_summary["coupons"]["rounds"]), 60)


# ================================================================== 3. debug round jumps

func test_a_console_round_jump_makes_the_match_unpaid() -> void:
	ProfileSave._on_match_started(MAP)
	GameState.stats[&"round"] = 3
	var w: int = _b.wallet()
	GLConsole.run("round 25")
	RoundManager.stop()
	GameState.stats[&"round"] = 26
	ProfileSave.finish_match()
	assert_eq(_b.wallet(), w, "no Coupons for skipped rounds")
	assert_true(bool(ProfileSave.last_summary.get("practice", false)), "the console's jump makes it a practice match, as the tuning panel does")


func test_any_debug_round_jump_pays_no_coupons_but_keeps_the_rest() -> void:
	ProfileSave._on_match_started(MAP)
	RoundManager.debug_set_round(25)   # the Sherman's console command, the dev launcher's skip, the tools
	RoundManager.stop()
	assert_false(ProfileSave.practice, "a tool's jump does not stop XP and unlocks (the smokes check those)")
	GameState.stats[&"round"] = 26
	var w: int = _b.wallet()
	ProfileSave.finish_match()
	assert_true(ProfileSave.last_summary.has("xp"), "the match was still tracked")
	assert_eq((ProfileSave.last_summary.get("coupons", {}) as Dictionary).size(), 0, "but paid no Coupons")
	assert_eq(_b.wallet(), w)


func test_the_console_commands_that_inflate_pay_mark_practice() -> void:
	for cmd: String in ["give_scrip 10", "god", "noclip", "kill_all"]:
		ProfileSave._on_match_started(MAP)
		GLConsole.run(cmd)
		assert_true(ProfileSave.practice, "`%s` makes the match a practice match" % cmd)
		ProfileSave.finish_match()
	GameState.god_mode = false
	ProfileSave._on_match_started(MAP)
	GLConsole.run("fps")
	GLConsole.run("fps")
	assert_false(ProfileSave.practice, "a harmless command does not")


# ================================================================== 4. the day's bonus

func test_the_clock_moved_back_does_not_pay_the_bonus_again() -> void:
	_b.date_override = {"year": 2026, "month": 12, "day": 10}
	assert_eq(int(_host_match(5)["daily"]), _daily(), "the 10th's first match")
	_b.date_override = {"year": 2026, "month": 12, "day": 9}
	assert_eq(int(_host_match(5)["daily"]), 0, "the clock back a day: no bonus")
	_b.date_override = {"year": 2026, "month": 12, "day": 10}
	assert_eq(int(_host_match(5)["daily"]), 0, "and forward again: the 10th already had it")
	_b.date_override = {"year": 2026, "month": 12, "day": 11}
	assert_eq(int(_host_match(5)["daily"]), _daily(), "a later day does")


func test_a_match_that_earned_nothing_pays_nothing_and_keeps_the_bonus() -> void:
	var c: Dictionary = _host_match(1)
	assert_eq(int(c["daily"]), 0, "quit on round 1, no challenge: no bonus")
	assert_eq(int(c["total"]), 0)
	assert_eq(_b.wallet(), 0)
	assert_eq(str(ProfileSave.profile["store"]["last_earn_day"]), "", "the day's bonus is not used up")
	assert_eq(int(_host_match(5)["daily"]), _daily(), "the next real match gets it")
	# a challenge alone earns, so it gets the bonus
	_b.date_override = {"year": 2026, "month": 12, "day": 10}
	assert_eq(int(_host_match(1, 1)["daily"]), _daily())


# ================================================================== 5. the price at the confirm

## An item in the Featured row of Sunday 13 December and out of it on Monday 14 (the week turns).
func _turning_item() -> String:
	_b.date_override = {"year": 2026, "month": 12, "day": 13}
	var sun: Array = _b.featured()
	_b.date_override = {"year": 2026, "month": 12, "day": 14}
	var mon: Array = _b.featured()
	for id: Variant in sun:
		if not mon.has(id) and str(StoreCatalog.item(str(id)).get("kind", "")) != "bundle":
			return str(id)
	return ""


func test_a_price_changed_between_confirm_and_click_is_refused() -> void:
	var id: String = _turning_item()
	assert_ne(id, "", "an item leaves the Featured row on Monday")
	StoreWallet.credit(ProfileSave.profile, 5000, "earn", "test", 1)
	_b.date_override = {"year": 2026, "month": 12, "day": 13}
	var confirmed: int = _b.price(id)
	_b.date_override = {"year": 2026, "month": 12, "day": 14}
	var now: int = _b.price(id)
	assert_gt(now, confirmed, "the Featured discount is gone on Monday")
	var lines: int = _b.ledger().size()
	var r: Dictionary = _b.purchase(id, confirmed)
	assert_false(bool(r["ok"]))
	assert_eq(str(r["reason"]), "price")
	assert_eq(int(r["price"]), now, "it says the new price")
	assert_eq(int(r["charged"]), 0)
	assert_eq(_b.wallet(), 5000, "nothing was charged")
	assert_false(_b.owns(id), "nothing was granted")
	assert_eq(_b.ledger().size(), lines)
	assert_true(bool(_b.purchase(id, now)["ok"]), "at the new price it goes through")
	assert_eq(_b.wallet(), 5000 - now)


func test_the_page_shows_the_new_price_and_asks_again() -> void:
	var id: String = _turning_item()
	StoreWallet.credit(ProfileSave.profile, 5000, "earn", "test", 1)
	_b.date_override = {"year": 2026, "month": 12, "day": 13}
	var page: MenuStore = MenuStore.new(id)
	add_child_autofree(page)
	await wait_process_frames(3)
	page.ask_buy()
	var confirmed: int = page.confirm_price
	assert_eq(confirmed, _b.price(id))
	_b.date_override = {"year": 2026, "month": 12, "day": 14}   # midnight on Sunday passes while the box is open
	var res: Dictionary = page.buy_confirmed()
	assert_eq(str(res["reason"]), "price")
	assert_eq(_b.wallet(), 5000, "nothing taken")
	assert_true(page.confirming, "the confirm is shown again")
	assert_eq(page.confirm_price, _b.price(id), "with the new price")
	var ask: Label = page.find_child("Confirm", true, false) as Label
	assert_not_null(ask)
	if ask != null:
		assert_string_contains(ask.text, StoreCatalog.amount_text(_b.price(id)))
	var now: int = _b.price(id)
	page.buy_confirmed()
	assert_true(_b.owns(id), "answered again: bought at the new price")
	assert_eq(_b.wallet(), 5000 - now)


# ================================================================== 6. Customize's draft

func test_a_store_purchase_keeps_an_unsaved_customize_edit() -> void:
	StoreWallet.credit(ProfileSave.profile, 5000, "earn", "test", 1)
	assert_true(bool(_b.purchase("store_outfit_peg_desert")["ok"]))
	var page: MenuCosmetics = MenuCosmetics.new("outfit")
	add_child_autofree(page)
	await wait_process_frames(3)
	(page.draft["outfits"] as Dictionary)["peg"] = "outfit_peg_desert"   # changed here, not saved
	var st: MenuStore = page.open_store("store_outfit_dutch_coastal")
	await wait_process_frames(3)
	st.ask_buy()
	assert_true(bool(st.buy_confirmed()["ok"]), "bought in the Store")
	await wait_process_frames(2)   # (a player cannot press Equip in the same frame as Buy)
	assert_true(st.equip("store_outfit_dutch_coastal"), "and worn from there")
	st.close()
	await wait_process_frames(2)
	assert_eq(str(page.draft["outfits"]["peg"]), "outfit_peg_desert", "the unsaved edit is still in the draft")
	assert_eq(str(page.draft["outfits"]["dutch"]), "outfit_dutch_coastal", "what the Store equipped joined it")
	assert_ne(ProfileSave.outfit_of("peg"), "outfit_peg_desert", "and the edit is still unsaved")


func test_the_merge_takes_only_what_changed() -> void:
	var before: Dictionary = {"outfits": {"dutch": "default", "peg": "default"}, "weapons": {"m1911": {"camo": "", "charm": "", "stamp": ""}},
		"gestures": ["a", "b", "c", "d"], "chalk": "chalk_x"}
	var after: Dictionary = before.duplicate(true)
	after["weapons"]["m1911"]["camo"] = "camo_store_sea_lane"
	after["weapons"]["kar98k"] = {"camo": "", "charm": "", "stamp": "stamp_store_sea_glass"}
	var d: Dictionary = before.duplicate(true)
	d["outfits"]["peg"] = "outfit_peg_x"
	d["weapons"]["m1911"]["charm"] = "charm_y"
	d["gestures"][2] = "z"
	d["chalk"] = "chalk_z"
	var out: Dictionary = MenuCosmetics.merge_profile_changes(d, before, after)
	assert_eq(str(out["outfits"]["peg"]), "outfit_peg_x")
	assert_eq(str(out["weapons"]["m1911"]["charm"]), "charm_y")
	assert_eq(str(out["weapons"]["m1911"]["camo"]), "camo_store_sea_lane")
	assert_eq(str(out["weapons"]["kar98k"]["stamp"]), "stamp_store_sea_glass")
	assert_eq(str(out["gestures"][2]), "z")
	assert_eq(str(out["chalk"]), "chalk_z")
	assert_eq(str(d["weapons"]["m1911"]["camo"]), "", "the draft handed in is not changed in place")


# ================================================================== 7. the developer switch

func test_the_store_dev_switch_never_counts_in_a_players_game() -> void:
	assert_false(StoreCatalog.dev_arg_allowed(true, ProfileSave.PATH), "the player's own profile: never (Play.bat runs a debug build too)")
	assert_false(StoreCatalog.dev_arg_allowed(false, "user://_qa_profile.json"), "a release build: never")
	assert_true(StoreCatalog.dev_arg_allowed(true, "user://_qa_profile.json"), "a tool's _qa_ profile in a debug build: yes")
	assert_true(StoreCatalog.dev_arg_allowed(true, ProfileSave.HEADLESS_PATH), "a headless run: yes")
	assert_false(bool(StoreCatalog.cfg().get("dev_items", false)), "the data switch is off in the shipped table")
