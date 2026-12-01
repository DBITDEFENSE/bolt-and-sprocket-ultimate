extends GutTest
## UPDATE 25 section 8 (T-357): the tuning panel. Every schema row has a slider, a slider write is live in the data
## table, reset, user presets in user://, copy as JSON, A/B keeping unsaved edits, the gate (dev run, the setting,
## offline, online public / private / cheats), the practice flag, the lobby's feel applied and restored, the per-weapon
## rows built from the weapon's own keys.

const TEST_PRESET: String = "t357_test_preset"

var _panel: TuningPanel
var _saved_setting: Variant
var _saved_ctx: Dictionary = {}


func before_each() -> void:
	_saved_setting = GLSettings.values.get("tuning_panel", false)
	_saved_ctx = {"mode": Net.mode, "lobby": Net.lobby.duplicate(true), "practice": ProfileSave.practice, "cur": ProfileSave.cur_match.duplicate(true)}
	GLFeel.reset()
	TuningPanel.edited = false
	DevLauncher.used = false


func after_each() -> void:
	GLFeel.reset()
	GLFeel.delete_user_preset(TEST_PRESET)
	GLSettings.values["tuning_panel"] = _saved_setting
	Net.mode = _saved_ctx["mode"]
	Net.lobby = _saved_ctx["lobby"]
	Net._feel_saved = {}
	ProfileSave.practice = _saved_ctx["practice"]
	ProfileSave.cur_match = _saved_ctx["cur"]
	GameState.input_blocked = false
	DevLauncher.used = false
	TuningPanel.edited = false


func _make() -> TuningPanel:
	_panel = TuningPanel.new()
	add_child_autofree(_panel)
	_panel.build_now()
	return _panel


# ---- the rows ----

func test_every_schema_row_gets_a_slider_in_its_range() -> void:
	var p: TuningPanel = _make()
	var paths: PackedStringArray = GLFeel.schema_paths()
	assert_gt(paths.size(), 5, "feel/move.json has rows today")
	for path: String in paths:
		var s: HSlider = p.slider_for(path)
		assert_not_null(s, "a slider for %s" % path)
		if s != null:
			var d: Dictionary = GLFeel.describe(path)
			assert_almost_eq(s.min_value, float(d["min"]), 0.00001, path + " min")
			assert_almost_eq(s.max_value, float(d["max"]), 0.00001, path + " max")
			assert_almost_eq(s.value, GLFeel.f(path), maxf(float(d["step"]), 0.0001), path + " shows the live value")


func test_the_pages_follow_the_sections_in_order_then_the_fixed_tabs() -> void:
	var p: TuningPanel = _make()
	var tabs: PackedStringArray = p.tabs()
	for fixed: String in [TuningPanel.TAB_WEAPON, TuningPanel.TAB_LAYERS, TuningPanel.TAB_PRESETS]:
		assert_true(tabs.has(fixed), "tab " + fixed)
	var secs: PackedStringArray = GLFeel.sections()
	var last: int = -1
	for t: String in tabs:
		var i: int = secs.find(t)
		if i >= 0:
			assert_gt(i, last, "section pages keep index.json's order (%s)" % t)
			last = i


# ---- writes ----

func test_a_slider_write_is_live_in_the_table_and_marked_until_reset() -> void:
	var p: TuningPanel = _make()
	var path: String = "movement.decel_time"
	var before: float = GLFeel.f(path)
	var s: HSlider = p.slider_for(path)
	s.value = s.min_value + (s.max_value - s.min_value) * 0.75
	assert_almost_eq(float(GLData.table("movement")["decel_time"]), s.value, 0.0001, "the table holds the slider's value")
	assert_true(p.row_changed(path), "a changed value is marked")
	assert_true((p.rows()[path]["reset"] as Button).visible, "with its reset button")
	assert_true(ProfileSave.practice, "the match is a practice match from the first edit")
	(p.rows()[path]["reset"] as Button).pressed.emit()
	assert_almost_eq(GLFeel.f(path), before, 0.0001, "reset goes back to the preset's value")
	assert_false(p.row_changed(path))
	assert_almost_eq(s.value, before, 0.01, "the slider follows")


func test_reset_returns_to_the_presets_value_not_the_files_when_heavy_is_the_basis() -> void:
	var p: TuningPanel = _make()
	p.pick_preset("heavy")
	var heavy: float = float(GLFeel.preset_value("heavy", "player.walk_speed"))
	assert_almost_eq(GLFeel.f("player.walk_speed"), heavy, 0.0001)
	p.slider_for("player.walk_speed").value = 5.9
	assert_true(p.row_changed("player.walk_speed"))
	p.reset_to_preset()
	assert_almost_eq(GLFeel.f("player.walk_speed"), heavy, 0.0001)
	assert_true(GLFeel.differing("heavy").is_empty(), "nothing differs from Heavy after reset")


func test_a_switched_preset_moves_the_sliders() -> void:
	var p: TuningPanel = _make()
	p.pick_preset("heavy")
	assert_almost_eq(p.slider_for("player.walk_speed").value, float(GLFeel.preset_value("heavy", "player.walk_speed")), 0.011)
	p.pick_preset("classic")
	assert_almost_eq(p.slider_for("player.walk_speed").value, float(GLFeel.base_value("player.walk_speed")), 0.011)
	assert_false(ProfileSave.practice, "a shipped preset is not a tuned value")


# ---- presets and JSON ----

func test_save_load_and_delete_a_user_preset() -> void:
	var p: TuningPanel = _make()
	GLFeel.set_live("movement.accel_time", 0.21)
	var path: String = p.save_as(TEST_PRESET)
	assert_ne(path, "", "saved")
	assert_true(FileAccess.file_exists(path), "a file in user://feel_presets/")
	assert_true(GLFeel.is_user_preset(TEST_PRESET))
	assert_true(GLFeel.presets().has(TEST_PRESET))
	GLFeel.reset()
	assert_almost_eq(GLFeel.f("movement.accel_time"), float(GLFeel.base_value("movement.accel_time")), 0.0001)
	assert_true(p.pick_preset(TEST_PRESET))
	assert_almost_eq(GLFeel.f("movement.accel_time"), 0.21, 0.0001, "loaded")
	assert_true(GLFeel.deviates(), "a saved preset is a tuned match")
	p.delete_selected()
	assert_false(GLFeel.is_user_preset(TEST_PRESET), "deleted")
	assert_eq(p.save_as("heavy"), "", "a shipped name cannot be taken")
	assert_eq(p.save_as(""), "", "nor an empty one")


func test_copy_as_json_round_trips_through_apply_set() -> void:
	var p: TuningPanel = _make()
	GLFeel.set_live("movement.accel_time", 0.2)
	GLFeel.set_live("player.crouch_speed", 3.3)
	var text: String = p.copy_json()
	assert_true(text.contains("movement.accel_time"))
	var want: Dictionary = GLFeel.diff()
	GLFeel.reset()
	assert_true(GLFeel.diff().is_empty())
	assert_true(p.apply_json(text))
	var got: Dictionary = GLFeel.diff()
	assert_eq(got.keys().size(), want.keys().size())
	for k: Variant in want.keys():
		assert_almost_eq(float(got[k]), float(want[k]), 0.00001, str(k))
	assert_false(p.apply_json("not json"), "garbage is refused")


# ---- A/B ----

func test_ab_flip_shows_b_and_brings_back_a_with_the_unsaved_edits() -> void:
	GLSettings.values["tuning_panel"] = true
	var p: TuningPanel = _make()
	GLFeel.set_ab("classic", "heavy")
	GLFeel.set_live("movement.accel_time", 0.27)
	var edits: Dictionary = GLFeel.diff()
	p.ab_flip(true)
	assert_true(p.ab_active())
	assert_almost_eq(GLFeel.f("player.walk_speed"), float(GLFeel.preset_value("heavy", "player.walk_speed")), 0.0001, "B plays while held")
	assert_almost_eq(GLFeel.f("movement.accel_time"), float(GLFeel.preset_value("heavy", "movement.accel_time")), 0.0001, "B has its own value")
	p.ab_flip(false)
	assert_false(p.ab_active())
	assert_almost_eq(GLFeel.f("movement.accel_time"), 0.27, 0.0001, "the unsaved edit is back")
	assert_almost_eq(GLFeel.f("player.walk_speed"), float(GLFeel.base_value("player.walk_speed")), 0.0001, "A plays again")
	assert_eq(GLFeel.diff().keys(), edits.keys())
	assert_eq(GLFeel.current(), "classic")


func test_ab_does_nothing_when_the_gate_is_shut() -> void:
	GLSettings.values["tuning_panel"] = false
	var p: TuningPanel = _make()
	GLFeel.set_ab("classic", "heavy")
	p.ab_flip(true)
	assert_false(p.ab_active())
	assert_eq(GLFeel.current(), "classic")


# ---- the gate ----

func test_offline_the_gate_is_a_dev_run_or_the_setting() -> void:
	Net.mode = Net.Mode.OFFLINE
	GLSettings.values["tuning_panel"] = false
	DevLauncher.used = false
	assert_false(GLFeel.panel_allowed(), "a player with the setting off has no panel (the editor feature does not count)")
	GLSettings.values["tuning_panel"] = true
	assert_true(GLFeel.panel_allowed(), "the Developer setting opens it")
	GLSettings.values["tuning_panel"] = false
	DevLauncher.used = true
	assert_true(GLFeel.panel_allowed(), "a dev run (the dev launcher scene) opens it")
	DevLauncher.used = false
	assert_eq(GLFeel.dev_run(), OS.get_cmdline_user_args().has("--dev") or OS.get_environment("GL_DEV") != "")


func test_online_only_a_private_lobby_with_cheats_on() -> void:
	GLSettings.values["tuning_panel"] = true
	DevLauncher.used = true   # a dev run still does not open it online
	Net.mode = Net.Mode.HOST
	Net.lobby = {"is_public": true, "cheats": true}
	assert_false(GLFeel.panel_allowed(), "public: never, whatever the lobby row says")
	Net.lobby = {"is_public": false, "cheats": false}
	assert_false(GLFeel.panel_allowed(), "private without cheats: no")
	Net.lobby = {"is_public": false, "cheats": true}
	assert_true(GLFeel.panel_allowed(), "private with cheats: yes")
	Net.mode = Net.Mode.CLIENT
	assert_true(GLFeel.panel_allowed(), "every player in that lobby")
	GLSettings.values["tuning_panel"] = false
	DevLauncher.used = false
	assert_true(GLFeel.panel_allowed(), "joining a cheats lobby is the consent: no setting needed")
	Net.lobby = {}
	assert_false(GLFeel.panel_allowed(), "a session with no lobby row has no cheats")


func test_the_panel_refuses_to_open_when_the_gate_is_shut() -> void:
	Net.mode = Net.Mode.OFFLINE
	GLSettings.values["tuning_panel"] = false
	var p: TuningPanel = _make()
	assert_false(p.open())
	assert_false(p.is_open())
	GLSettings.values["tuning_panel"] = true
	assert_true(p.open())
	assert_true(p.is_open())
	p.close()
	assert_false(p.is_open())


# ---- practice ----

func test_a_tuned_match_is_a_practice_match_and_shows_the_tag() -> void:
	var p: TuningPanel = _make()
	p.refresh_tag()
	assert_false(p.tag_visible(), "an untouched match has no tag")
	GLFeel.set_live("movement.accel_time", 0.2)
	assert_true(GLFeel.deviates())
	p.refresh_tag()
	assert_true(p.tag_visible())
	ProfileSave.practice = false
	ProfileSave._on_match_started(&"map00_crossroads")
	assert_true(ProfileSave.practice, "a match that starts with a tuned value is practice")
	assert_false(bool(ProfileSave.cur_match.get("active", true)), "and credits nothing")
	GLFeel.reset()
	ProfileSave._on_match_started(&"map00_crossroads")
	assert_false(ProfileSave.practice, "Classic as shipped: a normal match")
	GLFeel.apply_preset("heavy")
	assert_false(GLFeel.deviates(), "Heavy as shipped is not tuning")


func test_a_saved_preset_is_a_practice_match() -> void:
	GLFeel.set_live("movement.accel_time", 0.2)
	GLFeel.save_user_preset(TEST_PRESET)
	assert_true(GLFeel.is_user_preset(GLFeel.current()))
	ProfileSave._on_match_started(&"map00_crossroads")
	assert_true(ProfileSave.practice)


func test_mark_practice_mid_match_stops_the_credit() -> void:
	ProfileSave._on_match_started(&"map00_crossroads")
	assert_false(ProfileSave.practice)
	ProfileSave.mark_practice()
	assert_true(ProfileSave.practice)
	assert_false(bool(ProfileSave.cur_match.get("active", true)))


# ---- the lobby ----

func test_lobby_settings_cheats_only_private_and_feel_only_shipped() -> void:
	var d: Dictionary = LobbyService.clean_settings({"cheats": true, "feel": "heavy"}, "map00_crossroads")
	assert_true(bool(d["cheats"]))
	assert_eq(d["feel"], "heavy")
	assert_false(LobbyService.clean_settings({"feel": "my_saved_one"}, "map00_crossroads").has("feel"), "a saved preset never travels")
	assert_false(bool(LobbyService.default_settings()["cheats"]), "off by default")
	assert_true(GLFeel.is_shipped(str(LobbyService.default_settings()["feel"])))


func test_the_lobby_service_clears_cheats_when_public_and_refuses_them() -> void:
	var ls: LobbyService = LobbyService.new()
	add_child_autofree(ls)
	ls.is_host = true
	ls.current = {"is_public": true}
	ls.set_cheats(true)
	assert_false(bool(ls.current.get("cheats", false)), "refused while public")
	ls.current = {"is_public": false}
	ls.set_cheats(true)
	assert_true(bool(ls.current.get("cheats", false)))
	ls.set_public(true)
	assert_false(bool(ls.current.get("cheats", false)), "turning Public on clears it")
	ls.set_feel("my_saved_one")
	assert_false(ls.current.has("feel"), "only shipped presets")
	ls.set_feel("classic")
	assert_eq(ls.current.get("feel"), "classic")
	Net.lobby = {}


func test_the_hosts_preset_plays_online_and_the_players_own_come_back() -> void:
	GLFeel.set_live("movement.accel_time", 0.31)   # a menu leftover
	var own: Dictionary = GLFeel.diff()
	Net.mode = Net.Mode.CLIENT
	Net.lobby = {"feel": "heavy", "is_public": true}
	Net.apply_lobby_feel()
	assert_eq(GLFeel.current(), "heavy")
	assert_true(GLFeel.differing("heavy").is_empty(), "the host's shipped preset, no live edits")
	Net.restore_own_rules()
	assert_eq(GLFeel.diff().keys(), own.keys(), "the player's own values are back")
	assert_almost_eq(GLFeel.f("movement.accel_time"), 0.31, 0.0001)
	# a lobby with no preset: the shipped default, not a user preset
	GLFeel.reset()
	GLFeel.set_live("movement.accel_time", 0.31)
	GLFeel.save_user_preset(TEST_PRESET)
	Net.lobby = {"feel": TEST_PRESET}
	Net.apply_lobby_feel()
	assert_eq(GLFeel.current(), GLFeel.default_preset(), "never a user preset online")
	Net.restore_own_rules()
	assert_eq(GLFeel.current(), TEST_PRESET)


func test_offline_nothing_is_applied() -> void:
	Net.mode = Net.Mode.OFFLINE
	GLFeel.set_live("movement.accel_time", 0.31)
	Net.lobby = {"feel": "heavy"}
	Net.apply_lobby_feel()
	assert_eq(GLFeel.current(), "classic")
	assert_almost_eq(GLFeel.f("movement.accel_time"), 0.31, 0.0001)


# ---- the per-weapon tab ----

func test_the_weapon_rows_come_from_the_rows_own_keys_and_every_range_holds_the_value() -> void:
	for id: String in ["mp40", "m1911", "kar98k", "m1_garand"]:
		var w: WeaponInstance = WeaponInstance.create(StringName(id))
		var rows: Array[Dictionary] = TuningPanel.weapon_rows(w)
		var paths: PackedStringArray = []
		for r: Dictionary in rows:
			paths.append(str(r["path"]))
			assert_true(float(r["min"]) <= float(r["value"]) and float(r["value"]) <= float(r["max"]), "%s: %s is inside [%s, %s]" % [id, r["path"], r["min"], r["max"]])
			assert_gt(float(r["step"]), 0.0, "%s has a step" % r["path"])
		assert_true(paths.has("weapons.weapons.%s.ads_time" % id), id + " ads_time")
		assert_true(paths.has("weapons.weapons.%s.sway" % id), id + " sway")
		var row_feel: Dictionary = (GLData.table("weapons")["weapons"][id] as Dictionary).get("feel", {})
		for k: Variant in row_feel.keys():
			if row_feel[k] is float or row_feel[k] is int:
				assert_true(paths.has("weapons.weapons.%s.feel.%s" % [id, k]), "%s own feel key %s has a slider" % [id, k])
		assert_true(paths.has("weapons.weapons.%s.feel.hip.0" % id), "an array goes element by element")
		var has_v: bool = false
		for r2: Dictionary in rows:
			has_v = has_v or (str(r2["group"]) == "recoil" and str(r2["key"]) == "v")
		assert_true(has_v, id + ": the recoil profile (its v) has a slider, written to the row that wins")


func test_a_weapon_slider_writes_the_row_and_creates_the_block_it_needs() -> void:
	var w: WeaponInstance = WeaponInstance.create(&"mp40")
	var key: String = ""
	for r: Dictionary in TuningPanel.weapon_rows(w):
		if str(r["group"]) == "recoil" and str(r["key"]) == "v":
			key = str(r["path"])
	assert_ne(key, "")
	var before: float = float(WeaponHolder.recoil_for(w)["v"])
	var p: TuningPanel = _make()
	p._ensure_parent(key)
	assert_true(GLFeel.set_live(key, 0.9), "the winning row's recoil block exists after _ensure_parent")
	assert_almost_eq(float(WeaponHolder.recoil_for(w)["v"]), 0.9, 0.0001, "and the gun reads it")
	GLFeel.reset()
	assert_almost_eq(float(WeaponHolder.recoil_for(w)["v"]), before, 0.0001, "reset restores the value")
	# a gun whose row has no recoil block at all gets one for its slider
	var pistol: WeaponInstance = WeaponInstance.create(&"m1911")
	var row_rec: Dictionary = (GLData.table("weapons")["weapons"]["m1911"] as Dictionary).get("recoil", {})
	for r2: Dictionary in TuningPanel.weapon_rows(pistol):
		if str(r2["group"]) == "recoil" and str(r2["key"]) == "bloom":
			p._ensure_parent(str(r2["path"]))
			assert_true(GLFeel.set_live(str(r2["path"]), 2.5), "the bloom slider writes (" + str(r2["path"]) + ")")
			assert_almost_eq(float(WeaponHolder.recoil_for(pistol)["bloom"]), 2.5, 0.0001)
	assert_true(row_rec is Dictionary)


func test_a_class_resolved_pose_array_is_seeded_into_the_row_and_reset_takes_it_away() -> void:
	var w: WeaponInstance = WeaponInstance.create(&"mp40")
	var base_row: Dictionary = GLData.table("weapons")["weapons"]["mp40"]
	assert_false((base_row.get("feel", {}) as Dictionary).has("sprint_pos"), "the MP40 row has no sprint_pose of its own: the class gives it")
	var rows: Array[Dictionary] = TuningPanel.weapon_rows(w)
	var elem: Dictionary = {}
	for r: Dictionary in rows:
		if str(r["path"]) == "weapons.weapons.mp40.feel.sprint_pos.1":
			elem = r
	assert_false(elem.is_empty(), "sprint_pos y has a slider")
	assert_true(elem["seed"] is Array, "carrying the whole resolved array")
	var p: TuningPanel = _make()
	p._add_slider_row(p._pages[TuningPanel.TAB_WEAPON], str(elem["path"]), "sprint_pos y", float(elem["min"]), float(elem["max"]), float(elem["step"]), false, float(elem["value"]), elem["seed"])
	var shown: HSlider = p.slider_for(str(elem["path"]))
	assert_almost_eq(shown.value, float(elem["value"]), float(elem["step"]) + 0.0001, "it shows the class's value, not the minimum")
	assert_false(p.row_changed(str(elem["path"])), "untouched, it is not marked changed")
	var before: Array = (WeaponHolder.feel_for(w)["sprint_pos"] as Array).duplicate()
	shown.value = float(elem["value"]) + 0.05
	var live: Array = WeaponHolder.feel_for(w)["sprint_pos"]
	assert_almost_eq(float(live[1]), float(before[1]) + 0.05, float(elem["step"]) + 0.0001, "the written element is live")
	assert_almost_eq(float(live[0]), float(before[0]), 0.0001, "the others keep the class's values")
	assert_true(p.row_changed(str(elem["path"])), "marked changed against the resolved value")
	GLFeel.reset()
	assert_false((base_row["feel"] as Dictionary).has("sprint_pos"), "reset takes the seeded array away again")
	assert_eq(WeaponHolder.feel_for(w)["sprint_pos"], before)


func test_range_rules_by_key_with_a_fallback_around_the_value() -> void:
	var r: Dictionary = TuningPanel.range_for("ads_time", 0.18)
	assert_almost_eq(float(r["min"]), 0.05, 0.0001)
	var f: Dictionary = TuningPanel.range_for("some_new_key_from_t353", 0.4)
	assert_true(float(f["min"]) <= 0.4 and float(f["max"]) >= 0.4 and float(f["min"]) >= 0.0)
	assert_gt(float(f["step"]), 0.0)
	var neg: Dictionary = TuningPanel.range_for("another_new_key", -2.0)
	assert_true(float(neg["min"]) < -2.0 and float(neg["max"]) >= -2.0)
	var z: Dictionary = TuningPanel.range_for("zero_key", 0.0)
	assert_true(float(z["max"]) > 0.0)


# ---- layers ----

func test_layer_switches_write_the_data_and_all_on_puts_them_back() -> void:
	var p: TuningPanel = _make()
	p.only_layer("sway")
	assert_true(GLFeel.layer_on("sway"))
	assert_false(GLFeel.layer_on("bob"))
	assert_false(GLFeel.layer_on("kick"))
	p.set_all_layers(true)
	assert_true(GLFeel.layer_on("bob") and GLFeel.layer_on("kick") and GLFeel.layer_on("cam_roll"))
	p.set_layer_on("bob", false)
	assert_false(GLFeel.layer_k("bob") > 0.0)
	assert_true(GLFeel.differing("classic").has("gunfeel.layers.bob.on"))
	GLFeel.reset()
	assert_true(GLFeel.layer_on("bob"), "reset puts the layers back")
