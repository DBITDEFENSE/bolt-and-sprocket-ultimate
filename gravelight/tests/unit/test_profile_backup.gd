extends GutTest
## UPDATE 22 (T-298, docs/u22/t298_profile_sync.md): the profile's rolling backups (the last 3 good saves as
## .bak1..3; a damaged main file loads the newest backup that parses and says so), Export / Import (one file in
## user://exports/, checked, migrated, summarized, confirmed, the current profile kept first; a round trip gives the
## same profile), the Settings > Profile tab's confirm step, and Net.identity()'s cache.

const DIR: String = "user://_test_t298/"

var _saved_profile: Dictionary
var _saved_path: String
var _saved_note: String
var _saved_phase: int
var _saved_in_match: bool


func before_each() -> void:
	_saved_profile = ProfileSave.profile.duplicate(true)
	_saved_path = ProfileSave.path
	_saved_note = ProfileSave.load_note
	_saved_phase = GameState.phase
	_saved_in_match = Net.in_match
	Net.in_match = false
	GameState.phase = GameState.Phase.MENU   # (import is main-menu only; an earlier test may leave a match phase)
	_wipe(DIR)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(DIR + "exports/"))
	ProfileSave.path = DIR + "profile.json"
	ProfileSave.profile = ProfileSave.new_profile()


func after_each() -> void:
	ProfileSave.profile = _saved_profile
	ProfileSave.path = _saved_path
	ProfileSave.load_note = _saved_note
	GameState.phase = _saved_phase as GameState.Phase
	Net.in_match = _saved_in_match
	_wipe(DIR)


func _wipe(dir: String) -> void:
	var g: String = ProjectSettings.globalize_path(dir)
	if not DirAccess.dir_exists_absolute(g):
		return
	for sub: String in DirAccess.get_directories_at(g):
		_wipe(dir.path_join(sub) + "/")
	for f: String in DirAccess.get_files_at(g):
		DirAccess.remove_absolute(g.path_join(f))
	DirAccess.remove_absolute(g)


func _write(p: String, text: String) -> void:
	var f: FileAccess = FileAccess.open(p, FileAccess.WRITE)
	f.store_string(text)
	f.close()


func _xp_in(p: String) -> int:
	var d: Variant = ProfileSave.parse_profile_text(FileAccess.get_file_as_string(p))
	return int((d as Dictionary).get("xp", -1)) if d is Dictionary else -1


## Saves with xp = 100, 200, ... so each file says which save it was.
func _saves(n: int) -> void:
	for i: int in range(1, n + 1):
		ProfileSave.profile["xp"] = i * 100
		ProfileSave.save_profile()


# ================================================================== backups

func test_saves_rotate_the_last_three_good_ones() -> void:
	_saves(5)
	assert_eq(_xp_in(ProfileSave.path), 500, "the main file is the newest save")
	assert_eq(_xp_in(ProfileSave.backup_path(1)), 400, "bak1 is the save before")
	assert_eq(_xp_in(ProfileSave.backup_path(2)), 300)
	assert_eq(_xp_in(ProfileSave.backup_path(3)), 200)
	assert_false(FileAccess.file_exists(ProfileSave.backup_path(4)), "never more than 3")
	assert_false(FileAccess.file_exists(ProfileSave.path + ".tmp"), "no temp file left behind")


func test_first_save_makes_no_backup_of_nothing() -> void:
	_saves(1)
	assert_true(FileAccess.file_exists(ProfileSave.path))
	assert_false(FileAccess.file_exists(ProfileSave.backup_path(1)), "no main file before: nothing to back up")


func test_corrupt_main_loads_bak1() -> void:
	_saves(4)   # main 400, bak1 300, bak2 200, bak3 100
	_write(ProfileSave.path, "{\"version\": 4, \"xp\": 40")   # cut short mid-write
	ProfileSave.profile = {}
	ProfileSave.load_profile()
	assert_eq(int(ProfileSave.profile.get("xp", -1)), 300, "the newest good backup")
	assert_string_contains(ProfileSave.load_note, "backup 1", "Settings can say what happened")
	assert_true(FileAccess.file_exists(ProfileSave.path + ".corrupt"), "the damaged file is kept")
	assert_eq(int(ProfileSave.profile["version"]), ProfileSave.CURRENT_VERSION, "migrated like any load")


func test_corrupt_main_and_bak1_load_bak2() -> void:
	_saves(4)
	_write(ProfileSave.path, "not json at all")
	_write(ProfileSave.backup_path(1), "")
	ProfileSave.load_profile()
	assert_eq(int(ProfileSave.profile.get("xp", -1)), 200, "bak1 is empty too: bak2")
	assert_string_contains(ProfileSave.load_note, "backup 2")
	_write(ProfileSave.backup_path(2), "[1, 2, 3]")   # JSON, but not a profile object
	ProfileSave.load_profile()
	assert_eq(int(ProfileSave.profile.get("xp", -1)), 100, "then bak3")


func test_everything_corrupt_starts_fresh_and_says_so() -> void:
	_saves(2)
	_write(ProfileSave.path, "{")
	_write(ProfileSave.backup_path(1), "{")
	ProfileSave.load_profile()
	assert_eq(int(ProfileSave.profile.get("xp", -1)), 0, "a new profile")
	assert_string_contains(ProfileSave.load_note, "no backup")


func test_a_good_main_file_loads_with_no_note() -> void:
	_saves(3)
	ProfileSave.load_profile()
	assert_eq(int(ProfileSave.profile["xp"]), 300)
	assert_eq(ProfileSave.load_note, "")


func test_a_missing_main_file_is_a_fresh_profile() -> void:
	_saves(3)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(ProfileSave.path))
	ProfileSave.load_profile()
	assert_eq(int(ProfileSave.profile["xp"]), 0, "deleting the profile resets it, as before (the backups stay on disk)")
	assert_eq(ProfileSave.load_note, "")


func test_a_corrupt_main_never_pushes_a_good_backup_out() -> void:
	_saves(4)   # bak1 300, bak2 200, bak3 100
	_write(ProfileSave.path, "garbage")
	ProfileSave.profile["xp"] = 999
	ProfileSave.save_profile()
	assert_eq(_xp_in(ProfileSave.path), 999)
	assert_eq(_xp_in(ProfileSave.backup_path(1)), 300, "the broken file was not rotated in")
	assert_eq(_xp_in(ProfileSave.backup_path(3)), 100)


# ================================================================== export / import

func test_export_import_round_trip_gives_the_same_profile() -> void:
	var p: Dictionary = ProfileSave.migrate(JSON.parse_string(FileAccess.get_file_as_string("res://gravelight/tests/fixtures/profile_v3.json")) as Dictionary)
	p["card"]["tag"] = "DBIT"
	p["weapon_cosmetics"] = {"m1911": {"camo": "gold", "charm": "", "stamp": ""}}
	ProfileSave.profile = p
	var out: String = ProfileSave.export_profile(DIR + "exports/")
	assert_ne(out, "", "written")
	var raw: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(out)) as Dictionary
	assert_eq(int(raw[ProfileSave.EXPORT_KEY]), 1, "the export header")
	assert_true(str(raw.get("exported", "")).length() >= 10, "dated")
	var expect: Variant = JSON.parse_string(JSON.stringify(p))   # (numbers come back from JSON as floats, as on any load)
	var r: Dictionary = ProfileSave.read_import(out)
	assert_true(bool(r["ok"]), str(r.get("error", "")))
	assert_eq(r["profile"], expect, "the file holds exactly the profile")
	assert_eq(int(r["summary"]["rank"]), ProfileSave.rank_for_xp(int(p["xp"]), ProfileSave.curve()), "the summary's rank")
	assert_eq(int(r["summary"]["prestige"]), int(p["prestige"]))
	assert_eq(int(r["summary"]["matches"]), int(p["stats"]["matches"]))
	ProfileSave.profile = ProfileSave.new_profile()   # another PC's fresh profile
	ProfileSave.save_profile()
	assert_true(ProfileSave.import_profile(r["profile"]))
	assert_eq(ProfileSave.profile, expect, "imported: the same profile")
	ProfileSave.load_profile()
	assert_eq(JSON.stringify(ProfileSave.profile), JSON.stringify(expect), "and it is what's on disk now")


func test_import_keeps_the_current_profile_first() -> void:
	ProfileSave.profile["xp"] = 4321
	ProfileSave.save_profile()
	var other: Dictionary = ProfileSave.new_profile()
	other["xp"] = 50
	assert_true(ProfileSave.import_profile(other))
	assert_eq(_xp_in(ProfileSave.path + ".pre_import"), 4321, "the old profile kept as .pre_import")
	assert_eq(_xp_in(ProfileSave.backup_path(1)), 4321, "and as the newest backup")
	assert_eq(_xp_in(ProfileSave.path), 50)
	var back: Dictionary = ProfileSave.read_import(ProfileSave.path + ".pre_import")
	assert_true(bool(back["ok"]), "a plain profile file imports too (undo)")


func test_import_migrates_an_old_profile() -> void:
	var f: String = DIR + "old.json"
	_write(f, FileAccess.get_file_as_string("res://gravelight/tests/fixtures/profile_v3.json"))
	var r: Dictionary = ProfileSave.read_import(f)
	assert_true(bool(r["ok"]), str(r.get("error", "")))
	assert_eq(int(r["profile"]["version"]), ProfileSave.CURRENT_VERSION, "v3 comes in as v4")
	assert_true((r["profile"] as Dictionary).has("card"), "with the v4 keys")


func test_import_refuses_bad_files() -> void:
	var cases: Dictionary = {
		"missing": "",
		"not_json": "hello there",
		"array": "[1, 2]",
		"newer": JSON.stringify({"version": ProfileSave.CURRENT_VERSION + 1, "xp": 5}),
		"bad_version": JSON.stringify({"version": "four", "xp": 5}),
		"not_a_profile": JSON.stringify({"version": 4, "colour": "blue"}),
		"export_without_profile": JSON.stringify({ProfileSave.EXPORT_KEY: 1, "exported": "x"}),
		"wrong_type": JSON.stringify({"version": 4, "xp": 10, "stats": "lots", "unlocked": 3}),
	}
	for k: String in cases.keys():
		var f: String = DIR + k + ".json"
		if k != "missing":
			_write(f, str(cases[k]))
		var r: Dictionary = ProfileSave.read_import(f)
		assert_false(bool(r["ok"]), "%s is refused" % k)
		assert_ne(str(r.get("error", "")), "", "%s says why" % k)
	assert_false(bool(ProfileSave.read_import(" ")["ok"]), "an empty path")
	var big: String = DIR + "big.json"
	_write(big, JSON.stringify({"version": 4, "xp": 1, "pad": "x".repeat(ProfileSave.IMPORT_MAX_BYTES)}))
	var rb: Dictionary = ProfileSave.read_import(big)
	assert_false(bool(rb["ok"]), "2 MB or more is refused")
	assert_string_contains(str(rb["error"]), "too big")
	assert_false(ProfileSave.import_profile({}), "nothing to import")


func test_newest_export_is_the_latest_file() -> void:
	var d: String = DIR + "exports/"
	assert_eq(ProfileSave.newest_export(DIR + "nowhere/"), "", "no folder: none")
	var a: String = ProfileSave.export_profile(d)
	var b: String = ProfileSave.export_profile(d)
	assert_ne(a, b, "two exports in the same second get two names")
	var n: String = ProfileSave.newest_export(d)
	assert_true(n == a or n == b, "one of ours")
	assert_eq(n, b, "the later one (same second: the later name)")


# ================================================================== Settings > Profile

func _texts(n: Node) -> PackedStringArray:
	var out: PackedStringArray = []
	for c: Node in n.find_children("*", "", true, false):
		if c is Label:
			out.append((c as Label).text)
		elif c is Button:
			out.append((c as Button).text)
	return out


func test_settings_profile_tab_asks_before_overwriting() -> void:
	ProfileSave.profile["xp"] = 777
	ProfileSave.save_profile()
	var src: Dictionary = ProfileSave.new_profile()
	src["xp"] = 90000
	src["stats"]["matches"] = 12
	var f: String = DIR + "incoming.json"
	_write(f, JSON.stringify({ProfileSave.EXPORT_KEY: 1, "exported": "2026-11-29T10:00:00", "profile": src}))
	var st: MenuSettings = MenuSettings.new()
	add_child_autofree(st)
	await wait_physics_frames(2)
	st.call("_set_tab", MenuSettings.TABS.find("Profile"))
	await wait_physics_frames(2)
	assert_not_null(st.content.find_child("ExportProfile", true, false), "an Export button")
	assert_not_null(st.content.find_child("ImportPath", true, false), "a path field")
	assert_not_null(st.content.find_child("UseNewestExport", true, false), "the one-click newest export")
	st.set("_import_path", f)
	st.call("_check_import")
	await wait_physics_frames(2)
	assert_eq(int(ProfileSave.profile["xp"]), 777, "checking a file changes nothing")
	var yes: Button = st.content.find_child("ConfirmImport", true, false) as Button
	assert_not_null(yes, "the in-game confirm")
	var joined: String = " | ".join(_texts(st.content))
	assert_string_contains(joined, "12 matches played", "the summary shows matches")
	assert_string_contains(joined, "prestige 0", "and prestige")
	st.call("_cancel_import")
	await wait_physics_frames(2)
	assert_null(st.content.find_child("ConfirmImport", true, false), "cancelled")
	assert_eq(int(ProfileSave.profile["xp"]), 777, "cancel changes nothing")
	st.call("_check_import")
	await wait_physics_frames(2)
	(st.content.find_child("ConfirmImport", true, false) as Button).pressed.emit()
	await wait_physics_frames(2)
	assert_eq(int(ProfileSave.profile["xp"]), 90000, "confirmed: imported")
	assert_eq(_xp_in(ProfileSave.path + ".pre_import"), 777, "the old one kept")


func test_settings_profile_tab_shows_the_load_note() -> void:
	ProfileSave.load_note = "Your profile file was damaged, so the game loaded your backup 1."
	var st: MenuSettings = MenuSettings.new()
	add_child_autofree(st)
	await wait_physics_frames(2)
	st.call("_set_tab", MenuSettings.TABS.find("Profile"))
	await wait_physics_frames(2)
	var ln: Label = st.content.find_child("LoadNote", true, false) as Label
	assert_not_null(ln)
	assert_string_contains(ln.text, "backup 1")


func test_settings_export_shows_the_path() -> void:
	var st: MenuSettings = MenuSettings.new()
	add_child_autofree(st)
	await wait_physics_frames(2)
	st.call("_set_tab", MenuSettings.TABS.find("Profile"))
	await wait_physics_frames(2)
	var before: String = ProfileSave.newest_export()
	st.call("_export_profile")
	await wait_physics_frames(2)
	var after: String = ProfileSave.newest_export()
	var status: Label = st.content.find_child("ProfileStatus", true, false) as Label
	assert_not_null(status)
	assert_string_contains(status.text, "Exported to ")
	assert_string_contains(status.text, after.get_file(), "the file's path is shown")
	if after != before and after != "":
		DirAccess.remove_absolute(ProjectSettings.globalize_path(after))   # (the real exports folder: leave it as found)


# ================================================================== Net.identity() is cheap

func test_net_identity_caches_built_identities_until_the_roster_changes() -> void:
	var was_mode: Net.Mode = Net.mode
	var was_roster: Dictionary = Net.roster
	Net.mode = Net.Mode.HOST
	Net.roster = {1: {"peer": 1, "character": "dutch", "name": "A", "identity": PlayerIdentity.default_identity()},
		3: {"peer": 0, "character": "peg", "name": "Bot", "bot": true}}
	Net.invalidate_identity()
	var a: Dictionary = Net.identity(3)
	var b: Dictionary = Net.identity(3)
	assert_true(is_same(a, b), "a bot's card is built once, then read from the cache")
	assert_true(is_same(Net.identity(1), Net.roster[1]["identity"]), "a sent identity is the roster copy itself")
	var t0: int = Time.get_ticks_usec()
	for i: int in 2000:
		Net.identity(3)
		Net.identity(1)
	var per_call: float = float(Time.get_ticks_usec() - t0) / 4000.0
	assert_lt(per_call, 50.0, "cheap enough for every frame (%.1f us a call)" % per_call)
	(Net.roster[3] as Dictionary)["character"] = "wren"
	Net.roster_changed.emit()
	var c: Dictionary = Net.identity(3)
	assert_false(is_same(a, c), "rebuilt after a roster change")
	assert_eq(str(c["card"]["favorite"]), "wren", "for the new survivor")
	Net.mode = was_mode
	Net.roster = was_roster
	Net.invalidate_identity()


func test_settings_import_is_refused_in_a_match() -> void:
	var f: String = ProfileSave.export_profile(DIR + "exports/")
	GameState.phase = GameState.Phase.PLAYING
	var st: MenuSettings = MenuSettings.new()
	add_child_autofree(st)
	await wait_physics_frames(2)
	st.call("_set_tab", MenuSettings.TABS.find("Profile"))
	st.set("_import_path", f)
	st.call("_check_import")
	await wait_physics_frames(2)
	assert_null(st.content.find_child("ConfirmImport", true, false), "no confirm offered mid-match")
	var status: Label = st.content.find_child("ProfileStatus", true, false) as Label
	assert_not_null(status)
	assert_string_contains(status.text, "main menu")
