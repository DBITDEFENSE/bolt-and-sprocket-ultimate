extends GutTest
## UPDATE 22 section 3 (T-299): XP math (the Squad Bonus, bots excluded, practice and Easter Egg Mode earn nothing),
## Veteran Levels, Requisition Tokens across a Prestige, the one cosmetic unlock evaluator, the camo mastery chain,
## weapon levels and challenge camos, map mastery, medals credited to the owner, the live rank-up, the Deployment on
## the profile, camo looks.

var _saved_path: String = ""
var _saved_egg: Variant = null
var _saved_stats: Dictionary = {}
var _saved_map: StringName = &""
var _saved_game_egg: String = "off"
var _saved_flags: Dictionary


func before_all() -> void:
	_saved_path = ProfileSave.path
	ProfileSave.path = "user://_test_profile_u22p3_%d.json" % OS.get_process_id()
	_saved_egg = GLSettings.values.get(EggMode.SETTING, "off")
	_saved_stats = GameState.stats.duplicate(true)
	_saved_map = GameState.map_id
	_saved_game_egg = GameState.egg_mode


func before_each() -> void:
	# A previously loaded campaign scene may still have a set-piece flag.
	_saved_flags = GameState.flags
	GameState.flags = {}
	ProfileSave.profile = ProfileSave.new_profile()
	ProfileSave.cur_match = {}
	ProfileSave.practice = false
	ProfileSave.live_banner = false
	ProfileSave.today_override = "2026-12-01"
	ProfileSave.reset_unlock_context()
	GLSettings.values[EggMode.SETTING] = "off"
	GameState.egg_mode = "off"


func after_each() -> void:
	GameState.flags = _saved_flags


func after_all() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(ProfileSave.path))
	ProfileSave.path = _saved_path
	ProfileSave.cur_match = {}
	ProfileSave.practice = false
	ProfileSave.live_banner = true
	ProfileSave.today_override = ""
	ProfileSave.medal_judge = null
	ProfileSave.load_profile()
	GLSettings.values[EggMode.SETTING] = _saved_egg
	GameState.stats = _saved_stats
	GameState.map_id = _saved_map
	GameState.egg_mode = _saved_game_egg


func _cfg() -> Dictionary:
	return GLData.load_json("res://data/gravelight/progression.json")


func _start(map_id: StringName = &"map00_crossroads") -> void:
	GameState.map_id = map_id
	GameState.character_id = &"dutch"
	GameState.stats[&"round"] = 1
	ProfileSave._on_match_started(map_id)


# ================================================================== the Squad Bonus

func test_squad_bonus_math() -> void:
	var c: Dictionary = _cfg()["squad_xp"]
	assert_eq(int(c["per_other_human_pct"]), 5)
	assert_eq(int(c["cap_pct"]), 15)
	assert_eq(int(c["same_squad_pct"]), 10)
	var solo: Dictionary = ProgressMath.squad_bonus([1], [1], 1, c)
	assert_eq(int(solo["pct"]), 0, "solo: no bonus")
	assert_false(bool(solo["same_squad"]), "the same-squad bonus needs another human")
	assert_eq(int(ProgressMath.squad_bonus([1, 2], [1, 2], 1, c)["pct"]), 15, "+5 for one other human, +10 same squad")
	assert_eq(int(ProgressMath.squad_bonus([1, 2, 3, 4], [1, 2, 3, 4], 1, c)["pct"]), 25, "+15 for three, +10")
	assert_eq(int(ProgressMath.squad_bonus([1, 2, 3, 4, 5, 6], [1, 2, 3, 4, 5, 6], 1, c)["pct"]), 25, "capped at +15 (+10)")
	var left: Dictionary = ProgressMath.squad_bonus([1, 2, 3], [1, 2], 1, c)
	assert_eq(int(left["pct"]), 5, "someone left: no same-squad bonus")
	assert_false(bool(left["same_squad"]))
	assert_eq(int(ProgressMath.squad_bonus([1, 2], [2, 1], 1, c)["pct"]), 15, "order doesn't matter")
	assert_eq(ProgressMath.with_bonus(1000, 25), 1250)
	assert_eq(ProgressMath.with_bonus(999, 15), 1148)


func test_squad_bonus_excludes_bots_and_away_players() -> void:
	var roster: Dictionary = {1: {"name": "A"}, 2: {"name": "Bot", "bot": true}, 3: {"name": "C", "away": true}, 4: {"name": "D"},
		5: {"bot": true}}
	assert_eq(ProgressMath.squad_humans(roster), [1, 4])
	var c: Dictionary = _cfg()["squad_xp"]
	var b: Dictionary = ProgressMath.squad_bonus(ProgressMath.squad_humans(roster), ProgressMath.squad_humans(roster), 1, c)
	assert_eq(int(b["others"]), 1, "the two bots never count")
	assert_eq(int(b["pct"]), 15)
	var all_bots: Dictionary = {1: {}, 2: {"bot": true}, 3: {"bot": true}, 4: {"bot": true}}
	assert_eq(int(ProgressMath.squad_bonus([1], ProgressMath.squad_humans(all_bots), 1, c)["pct"]), 0, "a squad of bots is solo")


func test_solo_match_summary_carries_the_breakdown() -> void:
	_start()
	ProfileSave._on_enemy_killed(&"ganger", &"head", &"mp40", 1)
	ProfileSave._on_enemy_killed(&"ganger", &"torso", &"mp40", 1)
	ProfileSave.finish_match()
	var s: Dictionary = ProfileSave.last_summary
	assert_eq(int(s["base_xp"]), 25)
	assert_eq(int(s["xp"]), 25, "solo: +0%")
	assert_eq(int(s["squad_bonus_pct"]), 0)
	assert_false(bool(s["same_squad"]))
	for k: String in ["medals", "camos", "map_medals", "tokens", "deployment", "veteran_before", "veteran_after", "weapon_levels"]:
		assert_true(s.has(k), "last_summary has %s" % k)
	assert_eq(int((s["deployment"] as Dictionary)["tier_before"]), 0)
	assert_eq(int((ProfileSave.profile["deployment"] as Dictionary)["xp"]), 25, "match XP fills the Deployment")


func test_practice_map_and_egg_mode_earn_nothing() -> void:
	_start(&"test_range")
	ProfileSave._on_enemy_killed(&"ganger", &"head", &"mp40", 1)
	assert_false(ProfileSave.award_medal("medal_clutch_revive"), "no medal on a practice map")
	ProfileSave.finish_match()
	assert_eq(int(ProfileSave.profile["xp"]), 0)
	assert_eq((ProfileSave.profile["medals"] as Dictionary).size(), 0)
	assert_eq(int((ProfileSave.profile["deployment"] as Dictionary)["xp"]), 0)
	assert_eq((ProfileSave.profile["weapon_xp"] as Dictionary).size(), 0)
	# Easter Egg Mode
	GLSettings.values[EggMode.SETTING] = "none"
	var egg0: String = GameState.egg_mode
	GameState.egg_mode = "none"   # a test before this one may leave the phase at PLAYING, where the match's mode counts
	assert_true(EggMode.on())
	_start()
	assert_true(ProfileSave.practice)
	ProfileSave._on_enemy_killed(&"ganger", &"head", &"mp40", 1)
	ProfileSave.receive_medal(ProfileSave.local_id(), "medal_carry")
	ProfileSave.note_map_exfil("map00_crossroads")
	ProfileSave.finish_match()
	GLSettings.values[EggMode.SETTING] = "off"
	GameState.egg_mode = egg0
	assert_eq(int(ProfileSave.profile["xp"]), 0, "Easter Egg Mode: no XP")
	assert_eq((ProfileSave.profile["medals"] as Dictionary).size(), 0, "no medals")
	assert_eq((ProfileSave.profile["map_mastery"] as Dictionary).size(), 0, "no map mastery")
	assert_true(bool(ProfileSave.last_summary.get("practice", false)))


# ================================================================== Veteran Levels

func test_split_veteran_is_pure() -> void:
	assert_eq(ProfileSave.split_veteran(100, 50, 3, 10, 1000), [150, 0], "below max Prestige: plain XP")
	assert_eq(ProfileSave.split_veteran(900, 50, 10, 10, 1000), [950, 0], "under the cap")
	assert_eq(ProfileSave.split_veteran(900, 300, 10, 10, 1000), [1000, 200], "the overflow")
	assert_eq(ProfileSave.split_veteran(1000, 300, 10, 10, 1000), [1000, 300], "already capped")


func test_veteran_levels() -> void:
	var c: Dictionary = ProfileSave.curve()
	var cap: int = ProfileSave.total_for_rank(int(c["max_rank"]), c)
	var per: int = int(ProfileSave.veteran_cfg()["xp_per_level"])
	assert_gt(per, 0)
	ProfileSave.profile["prestige"] = 9
	ProfileSave.profile["xp"] = cap
	ProfileSave.add_xp(per * 5)
	assert_eq(ProfileSave.veteran_level(), 0, "no Veteran Levels before Prestige 10")
	ProfileSave.profile["prestige"] = 10
	ProfileSave.profile["xp"] = cap
	ProfileSave.add_xp(per * 3 + 5)
	assert_eq(ProfileSave.rank(), 60, "rank stays at 60")
	assert_eq(int(ProfileSave.profile["xp"]), cap, "XP past rank 60 goes to veteran_xp")
	assert_eq(ProfileSave.veteran_level(), 3)
	assert_eq(PlayerIdentity.veteran_level_of(ProfileSave.profile), 3, "the identity reads the same curve")
	assert_eq(str(ProfileSave.veteran_badge().get("id", "")), "vet_badge_stripe")
	ProfileSave.profile["veteran_xp"] = per * 250
	assert_eq(str(ProfileSave.veteran_badge()["id"]), "vet_badge_silver")
	ProfileSave.profile["veteran_xp"] = per * 5000
	assert_eq(ProfileSave.veteran_level(), 1000, "capped at 1000")
	assert_eq(str(ProfileSave.veteran_badge()["id"]), "vet_badge_nachtglas")
	assert_true(ProgressMath.veteran_badge_for(0, ProfileSave.veteran_cfg()).is_empty())
	assert_eq(ProgressMath.veteran_milestones(20, 76, 25), [25, 50, 75])


func test_veteran_milestone_rewards() -> void:
	var per: int = int(ProfileSave.veteran_cfg()["xp_per_level"])
	var every: int = int(ProfileSave.veteran_cfg()["milestone_every"])
	for lvl: int in range(every, 1001, every):
		var found: bool = false
		for kind: String in ["calling_card", "emblem", "title"]:
			for r: Dictionary in Cosmetics.rows(kind):
				if int((r.get("unlock", {}) as Dictionary).get("veteran", -1)) == lvl:
					found = true
		assert_true(found, "a reward at Veteran Level %d" % lvl)
	ProfileSave.profile["veteran_xp"] = per * 24
	assert_false(ProfileSave.cosmetic_unlocked("calling_card", "card_vet_0025"))
	ProfileSave.profile["veteran_xp"] = per * 25
	assert_true(ProfileSave.cosmetic_unlocked("calling_card", "card_vet_0025"))
	assert_false(ProfileSave.cosmetic_unlocked("emblem", "emblem_vet_0050"))


# ================================================================== Requisition Tokens

func test_prestige_grants_a_token() -> void:
	ProfileSave.add_xp(ProfileSave.total_for_rank(60, ProfileSave.curve()))
	assert_eq(ProfileSave.tokens_available(), 0)
	assert_true(ProfileSave.do_prestige())
	assert_eq(ProfileSave.tokens_available(), 1)


func test_spend_token_rules() -> void:
	assert_false(ProfileSave.spend_token("luger_p08"), "no token")
	ProfileSave.profile["tokens"]["available"] = 2
	assert_false(Muster.pistol_unlocked("luger_p08", ProfileSave.profile), "rank 14 at rank 1")
	assert_false(ProfileSave.spend_token("m1911"), "already open")
	assert_false(ProfileSave.spend_token("not_an_item"), "not a Loadout item")
	assert_true(ProfileSave.spend_token("luger_p08"))
	assert_eq(ProfileSave.tokens_available(), 1)
	assert_true(Muster.pistol_unlocked("luger_p08", ProfileSave.profile), "unlocked ahead of rank")
	assert_true(Muster.pistol_unlocked("luger_p08", ProfileSave.profile, "wren"), "for every survivor")
	assert_false(ProfileSave.spend_token("luger_p08"), "once")
	assert_true(ProfileSave.spend_token("steady_hands"), "a Field Habit too")
	assert_true(Muster.habit_unlocked("steady_hands", ProfileSave.profile))
	assert_eq(ProfileSave.tokens_available(), 0)


func test_token_unlock_survives_prestige() -> void:
	ProfileSave.profile["tokens"]["available"] = 1
	assert_true(ProfileSave.spend_token("steady_hands"))
	ProfileSave.add_xp(ProfileSave.total_for_rank(60, ProfileSave.curve()))
	assert_true(ProfileSave.do_prestige())
	assert_eq(ProfileSave.rank(), 1)
	assert_true((ProfileSave.profile["tokens"]["spent"] as Array).has("steady_hands"), "tokens.spent survives the reset")
	assert_true(Muster.token_unlocked("steady_hands", ProfileSave.profile))
	assert_eq(ProfileSave.tokens_available(), 1, "and the Prestige paid a new token")
	# the token alone keeps it open, whatever the rank says
	var fresh: Dictionary = ProfileSave.new_profile()
	fresh["tokens"] = (ProfileSave.profile["tokens"] as Dictionary).duplicate(true)
	assert_true(Muster.habit_unlocked("steady_hands", fresh))
	assert_false(Muster.habit_unlocked("scrounger", fresh))


# ================================================================== the one unlock evaluator

func test_unlock_rules() -> void:
	var p: Dictionary = ProfileSave.profile
	var ctx: Dictionary = ProfileSave.unlock_context()
	assert_true(CosmeticUnlocks.rule_met({}, p, ctx))
	assert_true(CosmeticUnlocks.rule_met({"free": true}, p, ctx))
	assert_false(CosmeticUnlocks.rule_met({"rank": 5}, p, ctx))
	p["xp"] = ProfileSave.total_for_rank(5, ProfileSave.curve())
	assert_true(CosmeticUnlocks.rule_met({"rank": 5}, p, ctx))
	assert_false(CosmeticUnlocks.rule_met({"rank": 5, "prestige": 1}, p, ctx), "every key must hold")
	p["prestige"] = 1
	p["xp"] = 0
	assert_true(CosmeticUnlocks.rule_met({"rank": 50, "prestige": 1}, p, ctx), "a Prestige keeps every rank unlock")
	assert_false(CosmeticUnlocks.rule_met({"challenge": "m0_boards"}, p, ctx))
	p["challenges_done"] = ["m0_boards"]
	assert_true(CosmeticUnlocks.rule_met({"challenge": "m0_boards"}, p, ctx))
	assert_false(CosmeticUnlocks.rule_met({"sealed": "sealed_x"}, p, ctx))
	p["challenge_board"]["sealed_done"] = ["sealed_x"]
	assert_true(CosmeticUnlocks.rule_met({"sealed": "sealed_x"}, p, ctx))
	assert_true(CosmeticUnlocks.rule_met({"challenge": "sealed_x"}, p, ctx), "a Sealed Order is a challenge too")
	p["medals"] = {"medal_trade": 2}
	assert_true(CosmeticUnlocks.rule_met({"medal": "medal_trade"}, p, ctx))
	assert_false(CosmeticUnlocks.rule_met({"medal": "medal_trade", "count": 3}, p, ctx))
	assert_false(CosmeticUnlocks.rule_met({"mastery": "peg"}, p, ctx))
	var th: Array = ProfileSave.dossier_thresholds()
	p["dossiers"]["peg"] = int(th[th.size() - 1])
	assert_true(CosmeticUnlocks.rule_met({"mastery": "peg"}, p, ctx))
	assert_true(CosmeticUnlocks.rule_met({"dossier": 4}, p, ctx, {"survivor": "peg"}), "an outfit row's survivor")
	assert_false(CosmeticUnlocks.rule_met({"dossier": 4}, p, ctx, {"survivor": "wren"}))
	assert_true(CosmeticUnlocks.rule_met({"dossier": {"survivor": "peg", "level": 10}}, p, ctx))
	assert_false(CosmeticUnlocks.rule_met({"deployment": "dep01_road_north"}, p, ctx), "only by claiming")
	assert_false(CosmeticUnlocks.rule_met({"bogus": 1}, p, ctx), "an unknown key never unlocks")
	assert_false(CosmeticUnlocks.rule_met({"veteran": 1}, p, ctx))
	assert_false(CosmeticUnlocks.rule_met({"mapmedal": "mapmedal_map00_crossroads_exfil"}, p, ctx))


func test_cosmetic_unlocked_entry_point() -> void:
	assert_true(ProfileSave.cosmetic_unlocked("title", ""), "an empty slot")
	assert_true(ProfileSave.cosmetic_unlocked("emblem", "emblem_dog_tag"), "the free default")
	assert_true(ProfileSave.cosmetic_unlocked("calling_card", "card_ledger_stamp"))
	assert_true(ProfileSave.cosmetic_unlocked("outfit", "default"))
	assert_true(ProfileSave.cosmetic_unlocked("showcase", "stat_kills"), "a row without a rule is free")
	assert_false(ProfileSave.cosmetic_unlocked("calling_card", "card_snow_fence"), "rank 2")
	ProfileSave.add_xp(800)
	assert_true(ProfileSave.cosmetic_unlocked("calling_card", "card_snow_fence"))
	assert_false(ProfileSave.cosmetic_unlocked("title", "title_mastery_deacon"))
	var th: Array = ProfileSave.dossier_thresholds()
	ProfileSave.profile["dossiers"]["deacon"] = int(th[th.size() - 1])
	assert_true(ProfileSave.cosmetic_unlocked("title", "title_mastery_deacon"), "survivor mastery title")
	assert_true(ProfileSave.cosmetic_unlocked("calling_card", "card_mastery_deacon"), "and card")
	assert_false(ProfileSave.cosmetic_unlocked("calling_card", "card_not_a_card"))
	assert_false(ProfileSave.cosmetic_unlocked("medal", "medal_carry"))
	ProfileSave.profile["medals"] = {"medal_carry": 1}
	assert_true(ProfileSave.cosmetic_unlocked("medal", "medal_carry"))
	for s: String in ["dutch", "peg", "deacon", "wren"]:
		assert_false(Cosmetics.row("title", "title_mastery_" + s).is_empty())
		assert_eq(str((Cosmetics.row("calling_card", "card_mastery_" + s)["unlock"] as Dictionary)["mastery"]), s)


func test_outfit_rule_evaluation_is_generic() -> void:
	# section 5 fills outfits.json; the evaluator already reads a dossier rule off the row's survivor
	var row: Dictionary = {"id": "outfit_peg_test", "survivor": "peg", "unlock": {"dossier": 3}}
	var ctx: Dictionary = ProfileSave.unlock_context()
	assert_false(CosmeticUnlocks.row_met(row, ProfileSave.profile, ctx))
	ProfileSave.profile["dossiers"]["peg"] = int(ProfileSave.dossier_thresholds()[2])
	assert_true(CosmeticUnlocks.row_met(row, ProfileSave.profile, ctx))
	assert_true(ProfileSave.outfit_unlocked("default"))


# ================================================================== the camo mastery chain

func test_mastery_chain() -> void:
	var weps: Dictionary = GLData.table("weapons")["weapons"]
	var smgs: Array = ProgressMath.class_weapons("smg", weps)
	assert_true(smgs.has("mp40"))
	assert_false(ProgressMath.class_weapons("pistol", weps).has("walther_p38"), "the Loadout's sidearms don't count")
	var kills: Dictionary = {}
	for w: String in smgs:
		kills[w] = 2000
	kills.erase(smgs[0])
	ProfileSave.profile["weapon_kills"] = kills.duplicate()
	assert_eq(ProfileSave.camo_for(StringName(smgs[1])), &"gold", "Gold, the class not complete")
	kills[smgs[0]] = 2000
	ProfileSave.profile["weapon_kills"] = kills.duplicate()
	assert_true(ProfileSave.class_mastered("smg"))
	assert_eq(ProfileSave.camo_for(&"mp40"), &"camo_mastery_smg", "every SMG Gold: the class mastery camo")
	assert_eq(ProfileSave.camo_for(&"mp40_up"), &"camo_mastery_smg")
	assert_true(ProfileSave.camo_unlocked_on(&"mp40", "camo_mastery_smg"))
	assert_false(ProfileSave.camo_unlocked_on(&"kar98k", "camo_mastery_smg"), "only on its own class")
	assert_eq(ProfileSave.camo_for(&"kar98k"), &"", "other classes keep their own tier")
	assert_false(ProfileSave.nachtglas_unlocked())
	for w2: Variant in weps.keys():
		kills[str(w2)] = 2000
	ProfileSave.profile["weapon_kills"] = kills
	assert_true(ProfileSave.nachtglas_unlocked())
	assert_true(ProgressMath.all_classes_mastered(kills, weps, _cfg()["camos"]["thresholds"]), "every class = Nachtglas")
	assert_eq(ProfileSave.camo_for(&"mp40"), &"nachtglas", "Nachtglas tops the chain")
	assert_eq(ProgressMath.chain_camo("kar98k", kills, weps, _cfg()["camos"]["thresholds"], Cosmetics.rows("camo")), "nachtglas")
	# every class of weapons.json has its mastery camo, with a look
	var classes: Dictionary = {}
	for w3: Variant in weps.keys():
		if not bool((weps[w3] as Dictionary).get("muster_sidearm", false)):
			classes[str((weps[w3] as Dictionary).get("class", ""))] = true
	for cls: Variant in classes.keys():
		var cid: String = ProgressMath.class_camo_id(str(cls), Cosmetics.rows("camo"))
		assert_ne(cid, "", "class %s has a mastery camo" % cls)
		assert_false(WeaponModels.camo_look(StringName(cid)).is_empty(), "%s has a look" % cid)


func test_camo_looks() -> void:
	assert_true(WeaponModels.camo_look(&"").is_empty())
	assert_eq(float(WeaponModels.camo_look(&"gold")["metal"]), 0.9, "the plated kill camos as before")
	assert_eq(float(WeaponModels.camo_look(&"olive_drab")["metal"]), 0.0)
	assert_true(bool(WeaponModels.camo_look(&"nachtglas")["nachtglas"]))
	for r: Dictionary in Cosmetics.rows("camo"):
		if bool(r.get("legacy", false)):
			continue
		assert_true(str(r["id"]).begins_with("camo_"), "%s: showcase-able id" % r["id"])
		assert_false(WeaponModels.camo_look(StringName(str(r["id"]))).is_empty(), "%s has a look" % r["id"])
		assert_true(PlayerIdentity.sanitize({"weapons": {"mp40": {"camo": str(r["id"])}}})["weapons"]["mp40"]["camo"] == str(r["id"]), "%s survives the identity sanitizer" % r["id"])


# ================================================================== weapon levels and challenge camos

func test_weapon_levels_and_challenge_counters() -> void:
	var wc: Dictionary = ProfileSave.weapon_cfg()
	assert_eq(ProgressMath.weapon_level_for(0, wc), 1)
	assert_eq(ProgressMath.weapon_level_for(ProgressMath.weapon_xp_to_next(1, wc), wc), 2)
	assert_eq(ProgressMath.weapon_level_for(100000000, wc), int(wc["max_level"]))
	_start()
	ProfileSave.last_kill_crawler = true
	ProfileSave._on_enemy_killed(&"ganger", &"head", &"mp40_up", 1)
	assert_false(ProfileSave.last_kill_crawler, "read once and cleared")
	ProfileSave._on_enemy_killed(&"ganger", &"torso", &"mp40", 1)
	ProfileSave._on_enemy_killed(&"ganger", &"head", &"mp40", 2)   # a teammate's kill
	ProfileSave.finish_match()
	assert_eq(ProfileSave.weapon_xp(&"mp40"), int(wc["xp_headshot"]) + int(wc["xp_kill"]))
	assert_eq(ProfileSave.weapon_challenge(&"mp40", "headshots"), 1)
	assert_eq(ProfileSave.weapon_challenge(&"mp40", "crawlers"), 1)
	assert_eq(ProfileSave.weapon_challenge(&"mp40", "upgraded"), 1)
	assert_eq(ProfileSave.weapon_challenge(&"mp40", "set_piece"), 0)
	assert_eq(ProfileSave.weapon_level(&"mp40"), 1)


func test_challenge_camo_unlocks_and_is_listed() -> void:
	var row: Dictionary = Cosmetics.row("camo", "camo_range_card")
	assert_eq(str(row["kind"]), "challenge")
	ProfileSave.profile["weapon_challenges"] = {"thompson": {"headshots": int(row["target"]) - 1}}
	ProfileSave.profile["weapon_kills"] = {"thompson": 10}
	assert_false(ProfileSave.camo_unlocked_on(&"thompson", "camo_range_card"))
	_start()
	ProfileSave._on_enemy_killed(&"ganger", &"head", &"thompson", 1)
	ProfileSave.finish_match()
	assert_true(ProfileSave.camo_unlocked_on(&"thompson", "camo_range_card"))
	assert_false(ProfileSave.camo_unlocked_on(&"mp40", "camo_range_card"), "per weapon")
	assert_true(ProfileSave.cosmetic_unlocked("camo", "camo_range_card"), "earned on some weapon")
	assert_eq((ProfileSave.last_summary["camos"] as Array).size(), 1, "the new camo is in the summary")
	assert_string_contains(str(ProfileSave.last_summary["camos"][0]), "Range Card")
	var kinds: Dictionary = {}
	for r: Dictionary in Cosmetics.rows("camo"):
		if str(r.get("kind", "")) == "challenge":
			kinds[str(r["challenge"])] = true
	for ch: String in ["headshots", "crawlers", "upgraded", "set_piece"]:
		assert_true(kinds.has(ch), "a challenge camo for %s" % ch)


# ================================================================== map mastery

func test_map_mastery_medals_and_card() -> void:
	_start()
	ProfileSave.note_map_exfil("map00_crossroads")
	ProfileSave._u22_flag(&"seen_sherman", true)
	ProfileSave._u22_flag(&"seen_air_raid", true)
	ProfileSave._u22_flag(&"seen_sherman", false)
	ProfileSave.note_main_egg("map00_radio")
	GameState.stats[&"round"] = 31
	ProfileSave.finish_match()
	var rec: Dictionary = ProfileSave.profile["map_mastery"]["map00_crossroads"]
	assert_true(bool(rec["exfil"]))
	assert_true(bool(rec["egg"]))
	assert_eq((rec["set_pieces"] as Array).size(), 2)
	for w: String in ["round", "exfil", "egg", "setpieces"]:
		var id: String = "mapmedal_map00_crossroads_" + w
		assert_true(ProfileSave.map_medal_earned(id), id)
		assert_true(ProfileSave.cosmetic_unlocked("mapmedal", id))
		assert_true(PlayerIdentity.is_showcase_id(id))
		assert_false(Cosmetics.row("showcase", id).is_empty(), "%s has a showcase row" % id)
	assert_eq((ProfileSave.last_summary["map_medals"] as Array).size(), 4)
	assert_true(ProfileSave.cosmetic_unlocked("calling_card", "card_map_map00_crossroads"), "all four: the map card")
	assert_false(ProfileSave.cosmetic_unlocked("calling_card", "card_map_map01_kaltenbrunn"))


func test_fernflug_egg_counts_on_every_act_and_mondlicht_has_no_exfil() -> void:
	ProfileSave.note_main_egg("map04_kuendigung")
	for m: String in ["map04a_thalbach", "map04b_kranich", "map04c_groomlake", "map04d_mondlicht"]:
		assert_true(ProfileSave.map_medal_earned("mapmedal_%s_egg" % m), m)
	var ids: Array = CosmeticUnlocks.map_medal_ids("map04d_mondlicht", ProfileSave.map_mastery_cfg())
	assert_false(ids.has("mapmedal_map04d_mondlicht_exfil"), "the last act has no exfil")
	assert_eq(CosmeticUnlocks.split_map_medal("mapmedal_map04b_kranich_egg"), ["map04b_kranich", "egg"])


func test_special_round_set_piece() -> void:
	_start(&"map04c_groomlake")
	ProfileSave._u22_round_started(5, true)
	assert_true((ProfileSave.profile["map_mastery"]["map04c_groomlake"]["set_pieces"] as Array).has("dust_storm"))
	ProfileSave.finish_match()


# ================================================================== medals on the profile, the live rank-up

func test_medal_credit_goes_to_the_owner_only() -> void:
	_start()
	watch_signals(ProfileSave)
	var me: int = ProfileSave.local_id()
	ProfileSave.receive_medal(me + 1, "medal_trade")
	assert_signal_emitted_with_parameters(ProfileSave, "medal_awarded", [me + 1, "medal_trade"])
	assert_eq((ProfileSave.profile["medals"] as Dictionary).size(), 0, "a teammate's medal is shown, not credited")
	ProfileSave.receive_medal(me, "medal_clutch_revive")
	assert_eq(int(ProfileSave.profile["medals"]["medal_clutch_revive"]), 1)
	assert_eq(int(ProfileSave.cur_match["xp"]), int(MedalJudge.medal_def("medal_clutch_revive")["xp"]))
	ProfileSave.receive_medal(me, "medal_not_real")
	assert_eq((ProfileSave.profile["medals"] as Dictionary).size(), 1, "unknown ids are dropped")
	ProfileSave.finish_match()
	assert_eq(ProfileSave.last_summary["medals"], ["medal_clutch_revive"])


func test_live_rank_up_signal() -> void:
	ProfileSave.profile["xp"] = 790
	_start()
	watch_signals(ProfileSave)
	ProfileSave._on_enemy_killed(&"ganger", &"torso", &"mp40", 1)
	assert_signal_emitted_with_parameters(ProfileSave, "rank_up_live", [2, false])
	assert_eq(int(ProfileSave.cur_match["live_rank"]), 2)
	ProfileSave._on_enemy_killed(&"ganger", &"torso", &"mp40", 1)
	assert_signal_emit_count(ProfileSave, "rank_up_live", 1, "once per rank")
	ProfileSave.finish_match()
	assert_eq(ProfileSave.last_summary["rank_ups"], [2])


func test_rank_up_banner_is_non_modal() -> void:
	var host: Node = add_child_autofree(Node.new())
	var b: RankUpBanner = RankUpBanner.show_on(host, "RANK 12", "Unlocked: Tide Table")
	assert_not_null(b)
	assert_eq(b.title, "RANK 12")
	var stack: Array = [b]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n is Control:
			assert_eq((n as Control).mouse_filter, Control.MOUSE_FILTER_IGNORE, "%s ignores the mouse" % n.name)
			assert_eq((n as Control).focus_mode, Control.FOCUS_NONE)
		stack.append_array(n.get_children())
	assert_eq(RankUpBanner.show_on(host, "RANK 13", ""), b, "a second rank-up reuses the banner")
	assert_eq(b.title, "RANK 13")


# ================================================================== the Deployment on the profile

func test_deployment_claims_grant_rewards() -> void:
	ProfileSave.today_override = "2026-12-01"
	var row: Dictionary = ProfileSave.deployment_row()
	assert_eq(str(row["id"]), "dep01_road_north")
	assert_eq(str(ProfileSave.profile["deployment"]["id"]), "dep01_road_north")
	var per: int = int(row["xp_per_tier"])
	ProfileSave.profile["deployment"]["xp"] = per * 20
	assert_eq(ProfileSave.deployment_tier(), 20)
	var first: Dictionary = (Deployment.tier_row(row, 1)["reward"] as Dictionary)
	assert_false(ProfileSave.cosmetic_unlocked(str(first["kind"]), str(first["id"])))
	var tokens0: int = ProfileSave.tokens_available()
	var got: Array = ProfileSave.deployment_claim_all()
	assert_eq(got.size(), 20)
	assert_true(ProfileSave.cosmetic_unlocked(str(first["kind"]), str(first["id"])), "a claimed reward is unlocked")
	var tok: int = 0
	for n: int in range(1, 21):
		if str((Deployment.tier_row(row, n)["reward"] as Dictionary)["kind"]) == "token":
			tok += 1
	assert_eq(ProfileSave.tokens_available(), tokens0 + tok, "token tiers pay Requisition Tokens")
	assert_eq(ProfileSave.deployment_claim_all(), [], "nothing left to claim")
	# a new Deployment (the re-run after the end) resets the track; claimed rewards stay unlocked
	ProfileSave.today_override = "2027-03-05"
	ProfileSave.deployment_row()
	assert_ne(str(ProfileSave.profile["deployment"]["id"]), "dep01_road_north")
	assert_eq(int(ProfileSave.profile["deployment"]["xp"]), 0)
	assert_true(ProfileSave.cosmetic_unlocked(str(first["kind"]), str(first["id"])))


# ================================================================== the screens

func test_loadout_token_action_asks_first() -> void:
	ProfileSave.profile["tokens"]["available"] = 1
	var s: MenuMuster = MenuMuster.new("dutch")
	add_child_autofree(s)
	await wait_physics_frames(2)
	var b: Button = s.find_child("Token_luger_p08", true, false) as Button
	assert_not_null(b, "a locked pistol offers the token")
	assert_null(s.find_child("Token_m1911", true, false), "an open one doesn't")
	b.pressed.emit()
	await wait_physics_frames(2)
	assert_not_null(s.find_child("TokenConfirm", true, false), "it asks first")
	assert_false(Muster.token_unlocked("luger_p08", ProfileSave.profile), "nothing spent before the yes")
	(s.find_child("TokenNo", true, false) as Button).pressed.emit()
	await wait_physics_frames(2)
	assert_null(s.find_child("TokenConfirm", true, false))
	assert_eq(ProfileSave.tokens_available(), 1)
	(s.find_child("Token_luger_p08", true, false) as Button).pressed.emit()
	await wait_physics_frames(2)
	(s.find_child("TokenYes", true, false) as Button).pressed.emit()
	await wait_physics_frames(2)
	assert_true(Muster.token_unlocked("luger_p08", ProfileSave.profile))
	assert_eq(ProfileSave.tokens_available(), 0)
	assert_null(s.find_child("Token_webley", true, false), "no tokens left: no more offers")


func test_stats_page_claims_the_deployment() -> void:
	var row: Dictionary = ProfileSave.deployment_row()
	ProfileSave.profile["deployment"]["xp"] = int(row["xp_per_tier"]) * 2
	ProfileSave.profile["weapon_kills"] = {"mp40": 120}
	var s: MenuStats = MenuStats.new()
	add_child_autofree(s)
	await wait_physics_frames(2)
	var b: Button = s.find_child("ClaimDeployment", true, false) as Button
	assert_not_null(b)
	b.pressed.emit()
	await wait_physics_frames(2)
	assert_eq(Deployment.claimable(ProfileSave.profile["deployment"], row), [])
	assert_null(s.find_child("ClaimDeployment", true, false))


func test_challenge_reward_rows_and_sealed_names() -> void:
	# section 4's rows (cosmetics/challenge_rewards.json): granted into profile.unlocked, or by the board's progress
	assert_false(ProfileSave.cosmetic_unlocked("calling_card", "card_sq_planks"))
	ProfileSave.profile["challenge_board"]["squad"] = {"sq_boards_k": int(ChallengeBoard.row("sq_boards_k")["target"])}
	assert_true(ProfileSave.cosmetic_unlocked("calling_card", "card_sq_planks"), "a finished Squad Order's card")
	assert_false(ProfileSave.cosmetic_unlocked("title", "title_barefoot"))
	assert_eq(ProfileSave.cosmetic_name("title", "title_barefoot"), "???", "a sealed row hides its name while locked")
	ProfileSave.profile["challenge_board"]["sealed"] = {"s_barefoot": int(ChallengeBoard.row("s_barefoot")["target"])}
	assert_true(ProfileSave.cosmetic_unlocked("title", "title_barefoot"))
	assert_eq(ProfileSave.cosmetic_name("title", "title_barefoot"), "Barefoot")
	assert_false(ProfileSave.cosmetic_unlocked("calling_card", "card_sealed_empty_purse"))
	assert_eq(ProfileSave.cosmetic_name("calling_card", "card_sealed_empty_purse"), "???")
	ProfileSave.profile["unlocked"].append("card_sealed_empty_purse")
	assert_true(ProfileSave.cosmetic_unlocked("calling_card", "card_sealed_empty_purse"), "granted by section 4")
	assert_eq(ProfileSave.cosmetic_name("calling_card", "card_sealed_empty_purse"), "Empty Purse")
	assert_eq(ProfileSave.cosmetic_name("emblem", "emblem_dog_tag"), "Dog Tag")
