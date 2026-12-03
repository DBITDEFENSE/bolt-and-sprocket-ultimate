extends GutTest
## T-389: an unattended (headless) run never reads or writes the owner's save. On 2026-12-03 two probes and one unit
## test wrote to user://gravelight_profile.json because nothing but each tool's own good manners kept them off it.

var _path: String
var _profile: Dictionary


func before_each() -> void:
	_path = ProfileSave.path
	_profile = ProfileSave.profile


func after_each() -> void:
	ProfileSave.path = _path
	ProfileSave.profile = _profile


func test_a_headless_run_does_not_start_on_the_real_profile() -> void:
	assert_true(ProfileSave.is_headless_run(), "the unit suite runs without a window")
	assert_ne(_path, ProfileSave.PATH, "the profile of this run is not the owner's file (%s)" % _path)


func test_a_save_to_the_real_path_is_turned_away() -> void:
	var real: String = ProfileSave.PATH
	var before: int = FileAccess.get_modified_time(real) if FileAccess.file_exists(real) else -1
	var bak: String = real + ".bak1"
	var bak_before: int = FileAccess.get_modified_time(bak) if FileAccess.file_exists(bak) else -1
	ProfileSave.profile = ProfileSave.new_profile()
	ProfileSave.path = real   # what a careless test or tool does: put the real path "back"
	ProfileSave.save_profile()
	assert_push_warning("a headless run tried to save the real profile")
	assert_eq(ProfileSave.path, ProfileSave.HEADLESS_PATH, "the save went to the headless file")
	assert_eq(FileAccess.get_modified_time(real) if FileAccess.file_exists(real) else -1, before, "the owner's file was not written")
	assert_eq(FileAccess.get_modified_time(bak) if FileAccess.file_exists(bak) else -1, bak_before, "nor its backups rotated")
	assert_true(FileAccess.file_exists(ProfileSave.HEADLESS_PATH), "the headless file holds it")
