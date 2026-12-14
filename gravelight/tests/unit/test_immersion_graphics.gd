extends GutTest

const TEST_PATH := "user://_qa_immersion_graphics.cfg"
var _saved: Dictionary
var _input: Dictionary
var _path: String
var _had: bool


func before_each() -> void:
	_saved = GLSettings.values.duplicate(true)
	_input = GLSettings.overrides.duplicate(true)
	_path = GLSettings.path
	_had = GLSettings._had_preset
	GLSettings.path = TEST_PATH


func after_each() -> void:
	GLSettings.values = _saved
	GLSettings.overrides = _input
	GLSettings.path = _path
	GLSettings._had_preset = _had
	if FileAccess.file_exists(TEST_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_PATH))
	GLSettings.apply_visuals()


func test_low_memory_only_lowers_the_gpu_choice() -> void:
	var gib := 1073741824
	assert_eq(GLSettings.memory_limit("high", 4 * gib), "performance")
	assert_eq(GLSettings.memory_limit("high", 8 * gib), "low")
	assert_eq(GLSettings.memory_limit("high", 12 * gib), "medium")
	assert_eq(GLSettings.memory_limit("high", 16 * gib), "high")
	assert_eq(GLSettings.memory_limit("low", 32 * gib), "low")
	assert_eq(GLSettings.memory_limit("high", 0), "high")
	for preset: String in ["web", "handheld"]:
		assert_eq(GLSettings.memory_limit(preset, 4 * gib), preset)


func test_presets_cover_the_live_budgets() -> void:
	for preset: String in GLSettings.PRESETS:
		var group: Dictionary = GLSettings.PRESETS[preset]
		assert_eq(GLSettings.matching_preset(group), preset)
		assert_true(GLSettings.TEXTURE_BIAS.has(group.gfx_texture))
		assert_true(DetailRange.SCALE.has(group.gfx_view))
		assert_true(ShadowBudget.LEVELS.has(group.gfx_shadows))
		assert_true(group.gfx_decals > 0 and group.gfx_decals <= Effects.HOLES_PER_SURFACE)
		assert_true(group.gfx_ragdolls >= 0 and group.gfx_ragdolls <= int(ZombieRagdoll.cfg().max_live))
		assert_true(group.vfx_quality in ["low", "medium", "high"])
		assert_true(group.gfx_anim_distance >= 6)
	assert_eq(GLSettings.PRESETS.performance.gfx_ragdolls, 0)
	assert_eq(GLSettings.PRESETS.medium.gfx_anim_distance, 12)


func test_launcher_request_overrides_stale_individual_keys_once() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("settings", "graphics_preset", "performance")
	cfg.set_value("settings", "graphics_apply", true)
	cfg.set_value("settings", "graphics_custom", false)
	cfg.set_value("settings", "gfx_fps", 60)
	cfg.set_value("settings", "gfx_gi", true)
	cfg.set_value("settings", "gfx_scale", 1.0)
	cfg.set_value("settings", "vfx_quality", "high")
	cfg.set_value("settings", "vol_music", 0.25)
	cfg.set_value("bindings", "overrides", {"sample": "F"})
	assert_eq(cfg.save(TEST_PATH), OK)
	GLSettings.load_settings()
	assert_false(GLSettings.values.graphics_custom)
	assert_false(bool(GLSettings.gfx("gfx_gi")))
	assert_eq(GLSettings.gfx("gfx_scale"), 0.60)
	assert_eq(GLSettings.gfx("vfx_quality"), "low")
	assert_eq(GLSettings.gfx("gfx_fps"), 60)
	GLSettings.set_value("gfx_decals", 40)
	var out := ConfigFile.new()
	assert_eq(out.load(TEST_PATH), OK)
	assert_true(bool(out.get_value("settings", "graphics_custom")))
	assert_false(out.has_section_key("settings", "graphics_apply"))
	assert_eq(out.get_value("settings", "vol_music"), 0.25)
	assert_eq(out.get_value("bindings", "overrides"), {"sample": "F"})
	GLSettings.load_settings()
	assert_eq(GLSettings.gfx("gfx_decals"), 40)
	assert_true(GLSettings.values.graphics_custom)


func test_individual_settings_are_custom_until_a_preset_is_selected() -> void:
	GLSettings.set_preset("medium")
	GLSettings.set_value("gfx_anim_distance", 18)
	assert_true(GLSettings.values.graphics_custom)
	GLSettings.set_value("gfx_anim_distance", 12)
	assert_true(GLSettings.values.graphics_custom)
	GLSettings.set_preset("low")
	assert_false(GLSettings.values.graphics_custom)
	GLSettings.set_value("vfx_quality", "high")
	assert_true(GLSettings.values.graphics_custom)
	GLSettings.set_preset("high")
	GLSettings.set_value("gfx_fps", 45 if int(GLSettings.gfx("gfx_fps")) != 45 else 30)
	assert_true(GLSettings.values.graphics_custom)


func test_decal_limit_recycles_slots_and_retires_snow_marks() -> void:
	var previous: int = Effects._decal_budget
	Effects.clear_marks()
	Effects.set_decal_budget(16)
	for i in range(22):
		Effects._persistent_hole(Vector3(i, 0, 0), Vector3.UP, "snow")
	assert_eq(Effects.persistent_hole_count(), 16)
	Effects.set_decal_budget(8)
	assert_eq(Effects.persistent_hole_count(), 8)
	assert_eq(Effects._snow_alive, 8)
	Effects.set_decal_budget(16)
	assert_eq(Effects.persistent_hole_count(), 8)
	Effects.clear_marks()
	Effects.set_decal_budget(previous)
