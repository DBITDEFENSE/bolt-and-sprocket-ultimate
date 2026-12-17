extends GutTest

func test_profiles_with_no_or_malformed_playtime() -> void:
	var old := ProfileSave.new_profile()
	old.erase("playtime_seconds")
	old.xp = 560
	var migrated := ProfileSave.migrate(old)
	assert_eq(migrated.playtime_seconds, 0.0)
	assert_eq(migrated.xp, 560)
	for value in [-20.0, "90", false, null, [], INF, NAN]:
		assert_eq(ProfileSave.play_seconds(value), 0.0)
	assert_eq(ProfileSave.play_seconds(60),60.0)
	assert_eq(ProfileSave.play_seconds(0.75),0.75)

func test_paused_clock_and_checkpoints() -> void:
	var state := ProfileSave.get_script().new() as Node
	state.path = "user://_test_playtime_%d.json" % OS.get_process_id()
	state.profile = ProfileSave.new_profile()
	state._prog = {"playtime_checkpoint_seconds": 5}
	state._advance_playtime(0, true)
	state._advance_playtime(1250, true)
	state._advance_playtime(2000, false)
	state._advance_playtime(50000, false)
	state._advance_playtime(51000, true)
	state._advance_playtime(54750, true)
	assert_eq(state.profile.playtime_seconds,5.0)
	assert_eq(state._unsaved_play_ms,0)
	state._advance_playtime(55000, true)
	state._exit_tree()
	state.load_profile()
	assert_eq(state.profile.playtime_seconds,5.25)
	assert_eq(state._play_tick,-1)
	for f in [state.path,state.backup_path(1)]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(f))
	state.free()
