extends GutTest
## UPDATE 22 (T-297, docs/gravelight/MULTIPLAYER_PROGRESSION.md section 4): profile v4. A real v3 profile (the owner's,
## with the display name scrubbed) migrates with nothing lost; every v4 key gets its default; the step is append-only
## and idempotent.

const FIXTURE: String = "res://gravelight/tests/fixtures/profile_v3.json"


func _v3() -> Dictionary:
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(FIXTURE))
	assert_true(d is Dictionary, "the v3 fixture parses")
	return d as Dictionary


func test_fixture_is_a_real_v3_profile() -> void:
	var d: Dictionary = _v3()
	assert_eq(int(d["version"]), 3)
	assert_true(d.has("muster") and d.has("bank") and d.has("weapon_kills"), "a lived-in profile")


func test_v3_migrates_with_nothing_lost() -> void:
	var before: Dictionary = _v3()
	var after: Dictionary = ProfileSave.migrate(_v3())
	assert_eq(int(after["version"]), ProfileSave.CURRENT_VERSION)
	assert_gte(ProfileSave.CURRENT_VERSION, 4, "later steps only add their own keys (v5 friends T-398, v6 the Store T-399)")
	for k: Variant in before.keys():
		if str(k) == "version":
			continue
		assert_true(after.has(k), "kept %s" % k)
		assert_eq(JSON.stringify(after[k]), JSON.stringify(before[k]), "%s unchanged" % k)


func test_v4_keys_get_their_defaults() -> void:
	var after: Dictionary = ProfileSave.migrate(_v3())
	var defs: Dictionary = ProfileSave.v4_defaults()
	for k: String in defs.keys():
		assert_true(after.has(k), "v4 adds %s" % k)
	assert_eq(after["outfits"], {"dutch": "default", "peg": "default", "deacon": "default", "wren": "default"})
	assert_eq((after["card"] as Dictionary)["showcase"], ["", "", ""])
	assert_eq((after["gestures"] as Array).size(), 4)
	assert_eq((after["quick_chat"] as Array).size(), 8)
	assert_eq(int(after["veteran_xp"]), 0)
	assert_false(bool(after["records_opt_in"]), "online records stay off until opted in")


func test_migration_is_idempotent_and_append_only() -> void:
	var once: Dictionary = ProfileSave.migrate(_v3())
	once["card"]["title"] = "title_recruit"
	once["outfits"]["peg"] = "outfit_peg_winter"
	(once["card"] as Dictionary).erase("favorite")
	once["version"] = 3
	var twice: Dictionary = ProfileSave._migrate_to_4(once)
	assert_eq(str(twice["card"]["title"]), "title_recruit", "an existing value is never overwritten")
	assert_eq(str(twice["outfits"]["peg"]), "outfit_peg_winter")
	assert_eq(str(twice["card"]["favorite"]), "", "a missing sub-key is filled in")
	assert_eq(int(twice["version"]), 4)


func test_new_profile_is_v4_with_every_key() -> void:
	var p: Dictionary = ProfileSave.new_profile()
	assert_eq(int(p["version"]), ProfileSave.CURRENT_VERSION)   # T-399: 6 since the Store
	for k: String in ProfileSave.v4_defaults().keys():
		assert_true(p.has(k), "a fresh profile has %s" % k)


func test_v4_defaults_are_known_cosmetics() -> void:
	var d: Dictionary = ProfileSave.v4_defaults()
	for g: Variant in d["gestures"]:
		assert_true(Cosmetics.known("gesture", str(g)), "gesture %s" % g)
	for q: Variant in d["quick_chat"]:
		assert_true(Cosmetics.known("quick_chat", str(q)), "quick chat %s" % q)
	assert_true(Cosmetics.known("chalk", str(d["chalk"])))
	assert_eq(Cosmetics.default_list("gesture", 4), d["gestures"], "the table's defaults match the profile's")
	assert_eq(Cosmetics.default_list("quick_chat", 8), d["quick_chat"])
