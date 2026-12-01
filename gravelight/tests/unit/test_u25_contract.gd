extends GutTest
## UPDATE 25 (T-350): the contract the sections build on. GLFeel lays presets over the data tables in place and
## puts them back; the files are "Classic"; the shared hooks on the Player and the WeaponHolder exist and change
## nothing until a section uses them; the new actions and settings are declared once.

const FEEL_DIR: String = "res://data/gravelight/feel/"


func after_each() -> void:
	GLFeel.reset()


func test_the_unit_runner_starts_on_classic_and_classic_is_the_files() -> void:
	assert_eq(GLFeel.boot_preset_name(), "classic", "tests measure the files' numbers unless they apply a preset")
	assert_eq(GLFeel.current(), "classic")
	assert_true(GLFeel.preset_set("classic").is_empty(), "Classic is the data files themselves: no writes")
	assert_true(GLFeel.diff().is_empty())


func test_a_preset_is_written_in_place_and_reset_puts_the_files_back() -> void:
	var player_table: Dictionary = GLData.table("player")
	var walk: float = float(player_table["walk_speed"])
	assert_true(GLFeel.apply_preset("heavy"))
	assert_eq(GLFeel.current(), "heavy")
	assert_same(GLData.table("player"), player_table, "readers keep their reference: the Dictionary is never replaced")
	assert_almost_eq(float(player_table["walk_speed"]), float(GLFeel.preset_set("heavy")["player.walk_speed"]), 0.0001)
	assert_almost_eq(GLFeel.base_value("player.walk_speed"), walk, 0.0001, "the files' value is kept for reset and diff")
	GLFeel.reset()
	assert_almost_eq(float(player_table["walk_speed"]), walk, 0.0001)
	assert_true(GLFeel.diff().is_empty())


func test_every_preset_path_exists_in_the_tables_and_every_slider_row_is_complete() -> void:
	var index: Dictionary = GLData.load_json(FEEL_DIR + "index.json")
	assert_true((index["order"] as Array).has(str(index["default"])), "the default preset is a shipped one")
	for file_v: Variant in (index["files"] as Array):
		var d: Dictionary = GLData.load_json(FEEL_DIR + str(file_v) + ".json")
		assert_false(d.is_empty(), "feel/%s.json loads" % str(file_v))
		for preset: String in (d.get("presets", {}) as Dictionary).keys():
			for path: String in (d["presets"][preset] as Dictionary).keys():
				if path.begins_with("_"):
					continue
				assert_true(GLFeel.has_path(path), "%s.json %s: '%s' is a value in the data tables" % [str(file_v), preset, path])
		for path: String in (d.get("schema", {}) as Dictionary).keys():
			if path.begins_with("_"):
				continue
			var row: Dictionary = d["schema"][path]
			assert_true(GLFeel.has_path(path), "%s.json schema: '%s' is a value in the data tables" % [str(file_v), path])
			assert_true(row.has("label") and row.has("min") and row.has("max") and row.has("step"), "slider row of %s has label, min, max, step" % path)
			if row.has("min") and row.has("max"):
				var v: float = GLFeel.f(path)
				assert_true(v >= float(row["min"]) - 0.0001 and v <= float(row["max"]) + 0.0001, "%s = %s sits inside its slider's range" % [path, str(v)])


func test_one_live_write_shows_in_the_diff_and_an_unknown_path_is_refused() -> void:
	var before: float = GLFeel.f("movement.decel_time")
	assert_true(GLFeel.set_live("movement.decel_time", before + 0.05))
	assert_almost_eq(float(GLData.table("movement")["decel_time"]), before + 0.05, 0.0001)
	assert_eq(GLFeel.diff().keys(), ["movement.decel_time"])
	assert_true(GLFeel.to_json().contains("movement.decel_time"))
	assert_false(GLFeel.set_live("nonsense.key", 1.0), "only the feel tables can be written")
	assert_false(GLFeel.set_live("movement.no_such_section.key", 1.0), "nothing is created above a leaf")
	assert_true(GLFeel.set_live("movement.jump.u25_test_key", 2.0), "a section takes a new key")
	GLFeel.reset()
	assert_false((GLData.table("movement")["jump"] as Dictionary).has("u25_test_key"), "reset removes a key the files do not have")
	assert_almost_eq(GLFeel.f("movement.decel_time"), before, 0.0001)


func test_an_array_element_is_written_by_index() -> void:
	var hip: Array = GLData.table("weapons")["weapons"]["thompson"]["feel"]["hip"]
	var x: float = float(hip[0])
	assert_true(GLFeel.set_live("weapons.weapons.thompson.feel.hip.0", x + 0.01))
	assert_almost_eq(float(hip[0]), x + 0.01, 0.0001, "the row's own array is written")
	assert_false(GLFeel.set_live("weapons.weapons.thompson.feel.hip.7", 1.0))
	GLFeel.reset()
	assert_almost_eq(float(hip[0]), x, 0.0001)


func test_apply_set_and_the_ab_pair() -> void:
	var walk: float = GLFeel.base_value("player.walk_speed")
	GLFeel.apply_set({"player.walk_speed": walk + 1.0}, "pasted")
	assert_eq(GLFeel.current(), "pasted")
	assert_almost_eq(GLFeel.f("player.walk_speed"), walk + 1.0, 0.0001)
	GLFeel.set_ab("classic", "heavy")
	GLFeel.hold_b(true)
	assert_eq(GLFeel.current(), "heavy")
	GLFeel.hold_b(false)
	assert_eq(GLFeel.current(), "classic")
	assert_almost_eq(GLFeel.f("player.walk_speed"), walk, 0.0001)


func test_changed_is_emitted() -> void:
	watch_signals(GLFeel)
	GLFeel.set_live("movement.decel_time", 0.2)
	assert_signal_emitted_with_parameters(GLFeel, "changed", ["movement.decel_time"])
	GLFeel.apply_preset("heavy")
	assert_signal_emitted_with_parameters(GLFeel, "changed", [""])


func test_layers_default_on_and_can_be_switched() -> void:
	assert_true(GLFeel.layer_on("sway"))
	assert_true(GLFeel.layer_on("a_layer_nobody_declared"), "an undeclared layer is on")
	GLFeel.set_live("gunfeel.layers.sway.on", false)
	assert_false(GLFeel.layer_on("sway"))
	assert_eq(GLFeel.layer_k("sway"), 0.0)


func test_the_new_actions_have_defaults_and_labels() -> void:
	var table: Dictionary = GLData.table("input_defaults")
	for action: String in ["prone", "shove", "check_watch", "tuning_panel", "tuning_ab"]:
		assert_true(table.has(action), "input_defaults.json has %s" % action)
		assert_true(MenuSettings.ACTION_NAMES.has(action), "the Controls tab can name %s" % action)
	assert_eq(str(table["tuning_panel"]["key"]), "F1")
	assert_true(GLSettings.MOUSE_BUTTONS.has("X1") and GLSettings.MOUSE_BUTTONS.has("X2"), "thumb buttons can be defaults")
	# The new on-foot keys take nothing that is already bound on foot (Alt is the cockpit's free look only).
	var taken: Dictionary = {}
	for action: String in table.keys():
		if action.begins_with("_") or action.begins_with("jet_") or ["prone", "shove", "check_watch", "tuning_panel", "tuning_ab"].has(action):
			continue
		if (table[action] as Dictionary).has("key"):
			taken[str(table[action]["key"])] = action
	for action: String in ["prone", "shove", "check_watch", "tuning_panel", "tuning_ab"]:
		var key: String = str((table[action] as Dictionary).get("key", ""))
		assert_false(taken.has(key), "%s's key %s is free on foot (taken by %s)" % [action, key, str(taken.get(key, ""))])


func test_the_new_settings_have_defaults() -> void:
	for key: String in ["feel_preset", "reduce_camera_motion", "weapon_bar", "body_shield", "tuning_panel"]:
		assert_true(GLSettings.values.has(key), "GLSettings has a default for %s" % key)


func test_the_player_hooks_change_nothing_until_used() -> void:
	var p: Player = Player.new()
	add_child_autofree(p)
	await get_tree().process_frame
	assert_eq(p.extra_move_mult(), 1.0)
	p.set_move_mult(&"shield", 0.6)
	p.set_move_mult(&"test", 0.5)
	assert_almost_eq(p.extra_move_mult(), 0.3, 0.0001)
	p.set_move_mult(&"shield", 1.0)
	p.set_move_mult(&"test", 1.0)
	assert_true(p.move_mults.is_empty())
	p.set_action_block(&"dive", true)
	assert_true(p.action_blocks.has(&"dive"))
	p.set_action_block(&"dive", false)
	p.set_fire_block(&"getup", true)
	p.set_fire_block(&"getup", false)
	assert_true(p.action_blocks.is_empty() and p.fire_blocks.is_empty())
	var full: float = p.stamina_seconds()
	assert_almost_eq(full, p.stamina_max(), 0.01)
	assert_true(p.spend_stamina(0.8, 0.4))
	assert_almost_eq(p.stamina_seconds(), full - 0.8, 0.001)
	assert_true(p.spend_stamina(0.8, 0.4, 0.0), "a perk's price factor of 0 makes it free")
	assert_almost_eq(p.stamina_seconds(), full - 0.8, 0.001)
	assert_false(p.spend_stamina(0.8, full + 1.0), "refused under the minimum, nothing taken")
	assert_almost_eq(p.stamina_seconds(), full - 0.8, 0.001)
	assert_false(p.diving)
	assert_eq(p.dive_k(), 0.0)
	assert_eq(p.getup_k(), 0.0)
	assert_eq(p.wallrun_side(), 0.0)


func test_a_hit_interceptor_can_swallow_a_hit() -> void:
	var p: Player = Player.new()
	add_child_autofree(p)
	await get_tree().process_frame
	var seen: Array = []
	var phase: int = GameState.phase
	GameState.phase = GameState.Phase.PLAYING
	p.hit_interceptors.append(func(_pl: Player, amount: float, _src: Node) -> bool:
		seen.append(amount)
		return true)
	var hp: float = p.hp
	p.take_hit(30.0, null)
	GameState.phase = phase
	assert_eq(seen, [30.0])
	assert_eq(p.hp, hp, "the interceptor took the hit")


func test_the_weapon_holder_has_the_offhand_and_refresh_calls() -> void:
	var p: Player = Player.new()
	add_child_autofree(p)
	await get_tree().process_frame
	for m: StringName in [&"set_offhand", &"clear_offhand", &"offhand_busy", &"refresh_feel"]:
		assert_true(p.weapons.has_method(m), "WeaponHolder.%s" % m)
