extends GutTest
## UPDATE 32 (T-402): the match's best moments (MatchMoments, data/gravelight/moments.json). Scoring and the
## keep-the-best rule with fake events, the spacing rule and the readback floor, the cap, the multi-kill streak, the
## close call, the personal best, the boss / airship / medal kinds, the pruning of old match folders (in a temp folder,
## never outside a moments root), the film prompt's rules for every kind on every map, the record written without an
## image in a headless run, the setting off writing nothing, and the after-action screen unchanged without stills.
## Everything writes under user://_qa_moments_test/ (removed after the run).

const ROOT: String = "user://_qa_moments_test/"
const PRUNE_ROOT: String = "user://_qa_moments_prune/"

var _saved_setting: Variant = null
var _saved_round: int = 0


func before_each() -> void:
	_saved_setting = GLSettings.values.get("save_moments", true)
	_saved_round = RoundManager.current_round
	RoundManager.current_round = 9
	MatchMoments.last_record = {}


func after_each() -> void:
	GLSettings.values["save_moments"] = _saved_setting
	RoundManager.current_round = _saved_round
	MatchMoments.last_record = {}


func after_all() -> void:
	_rm_tree(ROOT)
	_rm_tree(PRUNE_ROOT)


func _rm_tree(root: String) -> void:
	var d: DirAccess = DirAccess.open(root)
	if d == null:
		return
	for sub: String in d.get_directories():
		_rm_tree(root.trim_suffix("/") + "/" + sub)
	for f: String in d.get_files():
		d.remove(f)
	DirAccess.remove_absolute(root)


## A tracker fed by hand: fake clock, fake frame grab (returns the file name, writes nothing), the local player up.
func _tracker(fake_capture: bool = true) -> MatchMoments:
	var mm: MatchMoments = MatchMoments.new()
	if fake_capture:
		mm.capture_override = func(_m: Dictionary, f: String) -> String: return f
	add_child_autofree(mm)
	mm.setup(null, ROOT)
	mm.map_id = "map00_crossroads"
	mm.local_pid = 1
	mm.fake_now = 100.0
	mm.alive_override = 1
	mm.zone_override = "in the taproom"
	mm._best_before = 0
	return mm


func _cand(score: float, kind: String = "takedown") -> Dictionary:
	return {"kind": kind, "score": score, "line": "a test moment", "facts": {}}


func test_multikill_bigger_and_faster_scores_higher() -> void:
	var k: Dictionary = MatchMoments.kind_cfg("multikill")
	assert_gt(MatchMoments.multikill_score(6, 2.0, k), MatchMoments.multikill_score(4, 2.0, k), "more kills score higher")
	assert_gt(MatchMoments.multikill_score(5, 1.0, k), MatchMoments.multikill_score(5, 5.0, k), "faster scores higher")
	assert_eq(MatchMoments.multikill_score(40, 2.0, k), MatchMoments.multikill_score(int(k["max_kills"]), 2.0, k), "the count is capped")


func test_multikill_streak_from_kills() -> void:
	var mm: MatchMoments = _tracker()
	for i: int in 5:
		mm.on_kill("ganger", "m1_garand", 1)
		mm.fake_now += 0.5
	assert_true(mm.pending.has("multikill"), "the streak's still is taken at min_kills and keeps growing")
	assert_eq(mm.kept.size(), 0)
	mm.fake_now += 3.0
	mm.tick()
	assert_eq(mm.kept.size(), 1, "the streak settles once the gap passes")
	var m: Dictionary = mm.kept[0]
	assert_eq(m["kind"], "multikill")
	assert_eq(int(m["facts"]["count"]), 5)
	assert_true(str(m["line"]).begins_with("Five kills in two seconds with the M1 Garand in the taproom, round 9"), str(m["line"]))
	assert_eq(str(m["file"]), "01_multikill.jpg")


func test_three_kills_or_someone_elses_kills_are_no_multikill() -> void:
	var mm: MatchMoments = _tracker()
	for i: int in 3:
		mm.on_kill("ganger", "mp40", 1)
		mm.fake_now += 0.3
	for j: int in 6:
		mm.on_kill("ganger", "mp40", 2)   # a teammate's kills
		mm.fake_now += 0.3
	mm.fake_now += 5.0
	mm.tick()
	assert_eq(mm.kept.size(), 0)


func test_min_score_cap_and_keep_the_best() -> void:
	var mm: MatchMoments = _tracker()
	assert_true(mm.offer(_cand(10.0)).is_empty(), "below min_score")
	var cap: int = int(MatchMoments.cfg()["max_stills"])
	for i: int in cap:
		assert_false(mm.offer(_cand(30.0 + 10.0 * i)).is_empty())
		mm.fake_now += 20.0
	assert_eq(mm.kept.size(), cap)
	assert_true(mm.offer(_cand(25.0)).is_empty(), "full: must beat the worst kept")
	mm.fake_now += 20.0
	assert_false(mm.offer(_cand(95.0)).is_empty())
	assert_eq(mm.kept.size(), cap, "the cap holds")
	var scores: Array = mm.kept.map(func(m: Dictionary) -> float: return float(m["score"]))
	assert_false(scores.has(30.0), "the worst was let go")
	assert_true(scores.has(95.0))


func test_spacing_and_readback_floor() -> void:
	var mm: MatchMoments = _tracker()
	mm.offer(_cand(50.0))
	mm.fake_now += 2.0
	assert_true(mm.offer(_cand(60.0)).is_empty(), "better, but inside min_readback_s: no second readback")
	mm.fake_now += 2.0
	assert_true(mm.offer(_cand(40.0)).is_empty(), "inside spacing_s and not better")
	assert_false(mm.offer(_cand(60.0)).is_empty(), "inside spacing_s, better, readback floor passed: replaces")
	assert_eq(mm.kept.size(), 1)
	assert_eq(float(mm.kept[0]["score"]), 60.0)
	mm.fake_now += float(MatchMoments.cfg()["spacing_s"]) + 0.1
	assert_false(mm.offer(_cand(30.0)).is_empty(), "outside spacing_s anything above min_score is welcome")
	assert_eq(mm.kept.size(), 2)


func test_close_call_kept_only_if_still_up() -> void:
	var mm: MatchMoments = _tracker()
	mm.note_health(0.5)
	assert_false(mm.pending.has("close_call"), "not low enough")
	mm.note_health(0.1)
	assert_true(mm.pending.has("close_call"))
	mm.fake_now += 5.0
	mm.tick()
	assert_eq(mm.kept.size(), 0, "not yet")
	mm.fake_now += 6.0
	mm.tick()
	assert_eq(mm.kept.size(), 1)
	assert_eq(mm.kept[0]["kind"], "close_call")
	mm.fake_now += 30.0
	mm.note_health(0.05)
	mm.on_downed(1)
	assert_false(mm.pending.has("close_call"), "going down drops it")
	mm.fake_now += 11.0
	mm.tick()
	assert_eq(mm.kept.size(), 1)


func test_personal_best_once() -> void:
	var mm: MatchMoments = _tracker()
	mm._best_before = 5
	mm.on_round_started(5)
	assert_eq(mm.kept.size(), 0)
	mm.on_round_started(6)
	assert_eq(mm.kept.size(), 1)
	assert_true(str(mm.kept[0]["line"]).begins_with("A new personal best: round 6 at the Crossroads Inn"), str(mm.kept[0]["line"]))
	mm.fake_now += 60.0
	mm.on_round_started(7)
	assert_eq(mm.kept.size(), 1, "once per match")


func test_boss_airship_and_medal_kinds() -> void:
	var mm: MatchMoments = _tracker()
	mm.on_kill("foreman", "mp40", 2)
	assert_eq(mm.kept.size(), 1)
	assert_almost_eq(float(mm.kept[0]["score"]), 75.0 * 0.75, 0.01, "a teammate's boss kill is a squad moment")
	assert_true(str(mm.kept[0]["line"]).begins_with("The squad brought down the Foreman"))
	mm.fake_now += 20.0
	mm.on_kill("foreman", "mp40", 1)
	assert_true(str(mm.kept[1]["line"]).begins_with("Brought down the Foreman with the MP40 in the taproom"), str(mm.kept[1]["line"]))
	mm.fake_now += 20.0
	mm.on_airship_down(true)
	assert_eq(mm.kept[2]["kind"], "airship_down")
	assert_eq(float(mm.kept[2]["score"]), 100.0)
	mm.fake_now += 20.0
	mm.on_medal(2, "medal_clutch_revive")
	assert_eq(mm.kept.size(), 3, "someone else's medal is their moment, not ours")
	mm.on_medal(1, "medal_clutch_revive")
	assert_eq(mm.kept[3]["kind"], "clutch")
	assert_eq(mm.kept[3]["facts"]["variant"], "revive")
	assert_string_contains(MatchMoments.film_prompt("clutch", {"variant": "revive"}, "map00_crossroads"), "fallen friend")
	mm.fake_now += 20.0
	mm.on_takedown(1, true)
	assert_eq(mm.kept[4]["kind"], "takedown")
	assert_eq(float(mm.kept[4]["score"]), 75.0)


func test_film_prompt_rules_for_every_kind_on_every_map() -> void:
	var kinds: Array = (MatchMoments.cfg()["film"]["actions"] as Dictionary).keys()
	var maps: Array = (MatchMoments.cfg()["maps"] as Dictionary).keys()
	maps.append("a_map_nobody_knows")
	var classes: Array = (MatchMoments.cfg()["weapon_words"] as Dictionary).keys()
	var bad: PackedStringArray = []
	for mk: Variant in maps:
		for k: Variant in kinds:
			var kind: String = str(k)
			var facts: Dictionary = {"count": 20}
			if kind == "clutch_revive":
				kind = "clutch"
				facts["variant"] = "revive"
			for wc: Variant in classes:
				facts["weapon_class"] = str(wc)
				var p: String = MatchMoments.film_prompt(kind, facts, str(mk))
				var probs: PackedStringArray = MatchMoments.prompt_problems(p)
				if not probs.is_empty():
					bad.append("%s / %s / %s: %s" % [mk, k, wc, ", ".join(probs)])
				if p.contains("{"):
					bad.append("%s / %s: an unfilled field" % [mk, k])
	assert_eq(bad.size(), 0, "\n".join(bad))
	# the rules themselves catch what they must
	assert_false(MatchMoments.prompt_problems("A zombie horror scene with blood and gore " + "word ".repeat(70)).is_empty())
	assert_true(MatchMoments.prompt_problems("x " + "word ".repeat(70)).size() == 0)
	assert_eq(MatchMoments.prompt_problems("in the style of a painter " + "word ".repeat(70))[0], "banned: in the style of")


func test_lines_are_plain_and_respectful() -> void:
	assert_eq(MatchMoments.zone_phrase("TAPROOM"), "in the taproom")
	assert_eq(MatchMoments.zone_phrase("A_QUAY"), "in the quay")
	assert_eq(MatchMoments.zone_phrase(""), "")
	assert_eq(MatchMoments.multikill_line(4, 0.6, "", "", 3), "Four kills in under a second, round 3")
	assert_eq(MatchMoments.multikill_line(4, 1.2, "MP40", "in the yard", 0), "Four kills in one second with the MP40 in the yard", "no round before the first")
	for k: Variant in (MatchMoments.cfg()["bosses"] as Dictionary).keys():
		var nm: String = str(MatchMoments.cfg()["bosses"][k]["name"]).to_lower()
		assert_false(nm.contains("paul") or nm.contains("slender"), "no real person's name in a boss line: " + nm)


func test_prune_keeps_the_newest_and_never_strays() -> void:
	_rm_tree(PRUNE_ROOT)
	for i: int in 25:
		var dn: String = "202612%02d_120000_map00_crossroads" % (i + 1)
		DirAccess.make_dir_recursive_absolute(PRUNE_ROOT + dn)
		var f: FileAccess = FileAccess.open(PRUNE_ROOT + dn + "/match.json", FileAccess.WRITE)
		f.store_string("{}")
		f.close()
	DirAccess.make_dir_recursive_absolute(PRUNE_ROOT + "keep_me")
	DirAccess.make_dir_recursive_absolute(PRUNE_ROOT + "20261201_000000_nested/inner")   # holds a folder we did not make
	assert_eq(MatchMoments.prune(PRUNE_ROOT, 20), 5)
	var left: PackedStringArray = DirAccess.get_directories_at(PRUNE_ROOT)
	assert_true(left.has("keep_me"), "a folder not named like a match stays")
	assert_true(left.has("20261201_000000_nested"), "a match folder holding a folder stays")
	assert_true(left.has("20261225_120000_map00_crossroads"), "the newest stays")
	assert_true(left.has("20261206_120000_map00_crossroads"), "the 20th newest stays")
	assert_false(left.has("20261205_120000_map00_crossroads"), "the 21st goes")
	assert_eq(MatchMoments.prune("user://_qa_somewhere_else/", 0), 0, "only a moments root")
	assert_eq(MatchMoments.prune("res://", 0), 0, "only under user://")


func test_headless_record_without_image() -> void:
	assert_eq(MatchMoments.default_root(), MatchMoments.QA_ROOT, "a headless run never writes the real folder")
	assert_false(MatchMoments.can_read_frames(MatchMoments.QA_ROOT))
	var mm: MatchMoments = _tracker(false)
	assert_false(mm.images, "headless: no frame")
	mm.on_airship_down(false)
	mm.finish()
	var dir: String = ROOT + mm.match_id + "/"
	assert_true(FileAccess.file_exists(dir + "match.json"))
	assert_true(FileAccess.file_exists(dir + "film_prompt.txt"))
	var rec: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(dir + "match.json"))
	assert_eq((rec["moments"] as Array).size(), 1)
	assert_eq(str(rec["moments"][0]["file"]), "", "the record without a still")
	assert_eq(str(rec["moments"][0]["kind"]), "airship_down")
	assert_eq(int(rec["film"]["seconds"]), 15)
	assert_eq(MatchMoments.prompt_problems(FileAccess.get_file_as_string(dir + "film_prompt.txt").strip_edges()).size(), 0)
	assert_eq(MatchMoments.last_record.get("dir", ""), dir)
	assert_eq(MatchMoments.strip_items(MatchMoments.last_record).size(), 0, "no still, no strip")
	var jpgs: int = 0
	for f: String in DirAccess.get_files_at(dir):
		if f.ends_with(".jpg"):
			jpgs += 1
	assert_eq(jpgs, 0)


func test_nothing_kept_writes_nothing() -> void:
	var mm: MatchMoments = _tracker(false)
	mm.finish()
	assert_false(DirAccess.dir_exists_absolute(ROOT + mm.match_id))
	assert_true(MatchMoments.last_record.is_empty())


func test_setting_off_means_no_tracker() -> void:
	GLSettings.values["save_moments"] = false
	var host: Node = Node.new()
	add_child_autofree(host)
	MatchMoments.last_record = {"dir": "user://stale/"}
	assert_null(MatchMoments.attach(host), "off: no node at all")
	assert_eq(host.get_child_count(), 0)
	assert_true(MatchMoments.last_record.is_empty(), "a match start clears the last record")


func _screen_nodes(rec: Dictionary) -> int:
	MatchMoments.last_record = rec
	var screen: AfterAction = AfterAction.new()
	add_child_autofree(screen)
	screen.show_stats({&"round": 3, &"players": {1: {"kills": 3}}}, "Test Map", 60.0)
	var n: int = screen.find_children("*", "", true, false).size()
	return n


func test_after_action_unchanged_without_stills_and_strip_with_one() -> void:
	var saved_last: Dictionary = ProfileSave.last_summary.duplicate(true)
	ProfileSave.last_summary = {}
	var plain: int = _screen_nodes({})
	var missing: int = _screen_nodes({"dir": ROOT + "nope/", "moments": [{"file": "01_x.jpg", "line": "gone"}]})
	assert_eq(missing, plain, "a record whose stills are missing changes nothing")
	# one real still
	var dir: String = ROOT + "20261209_120000_strip/"
	DirAccess.make_dir_recursive_absolute(dir)
	var img: Image = Image.create(320, 180, false, Image.FORMAT_RGB8)
	img.fill(Color(0.3, 0.2, 0.1))
	img.save_jpg(dir + "01_takedown.jpg", 0.9)
	MatchMoments.last_record = {"dir": dir, "moments": [{"file": "01_takedown.jpg", "line": "A close-quarters takedown, round 3"}, {"file": "", "line": "no still"}]}
	var screen: AfterAction = AfterAction.new()
	add_child_autofree(screen)
	screen.show_stats({&"round": 3, &"players": {1: {"kills": 3}}}, "Test Map", 60.0)
	var strip: Node = screen.find_child("BestMoments", true, false)
	assert_not_null(strip)
	var stills: Node = strip.find_child("Stills", true, false) if strip != null else null
	assert_eq(stills.get_child_count() if stills != null else -1, 1)
	if stills != null and stills.get_child_count() > 0:
		assert_eq((stills.get_child(0) as Control).tooltip_text, "A close-quarters takedown, round 3")
	assert_eq(strip.find_children("*", "Button", true, false).size() if strip != null else -1, 0, "no Open folder in a headless run")
	ProfileSave.last_summary = saved_last


class Visit extends Node:
	var ship: Variant


func test_tracker_tolerates_retired_airship_and_hooks_the_next_visit() -> void:
	var tracker := _tracker()
	var enc := Visit.new()
	add_child_autofree(enc)
	enc.add_to_group(&"totenvogel_encounter")
	enc.ship = TotenvogelShip.new()
	tracker.tick()
	assert_same(tracker._ship, enc.ship)
	enc.ship.free()
	for i in 8:
		tracker.tick()
	assert_null(tracker._ship)
	enc.ship = TotenvogelShip.new()
	tracker.tick()
	tracker.tick()
	assert_same(tracker._ship, enc.ship)
	assert_eq(enc.ship.came_down.get_connections().size(), 1)
	enc.ship.free()
