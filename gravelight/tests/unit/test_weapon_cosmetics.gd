extends GutTest
## UPDATE 22 section 5 (T-302; docs/u22/t302_outfits.md): charms, Kill Stamps and camos on teammates. The charm and
## stamp tables (at least 12 charms, 6 inks, the old round-stamp inks folded in, every model key buildable, every unlock
## rule known); the tally maths; a dressed gun carries its charm (left flank of a long gun, under a pistol's grip) and
## its tally (on the stock); the charm hangs down and swings when the gun moves; RemoteBody builds the gun with the
## OWNER's camo, charm and tally from their identity, never the local profile's; the identity stays under its cap.

var _saved_path: String = ""


func before_all() -> void:
	_saved_path = ProfileSave.path
	ProfileSave.path = "user://_test_profile_t302w_%d.json" % OS.get_process_id()


func before_each() -> void:
	Cosmetics.reload()
	WeaponCosmetics.reload()
	ProfileSave.profile = ProfileSave.new_profile()
	ProfileSave.reset_unlock_context()
	Net.invalidate_identity()


func after_all() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(ProfileSave.path))
	ProfileSave.path = _saved_path
	ProfileSave.profile = ProfileSave.new_profile()
	Net.invalidate_identity()


func _rule_ok(id: String, u: Variant) -> void:
	if u == null:
		return
	assert_true(u is Dictionary, "%s: the unlock is a rule dict" % id)
	for k: Variant in (u as Dictionary).keys():
		assert_true(CosmeticUnlocks.RULE_KEYS.has(str(k)), "%s: rule key %s is known" % [id, k])


func test_charm_table() -> void:
	var t: Dictionary = GLData.load_json("res://data/gravelight/cosmetics/charms.json")
	var own: Array = t.get("charm", [])
	assert_gte(own.size(), 12, "at least twelve charms")
	var seen: Dictionary = {}
	for r: Variant in Cosmetics.rows("charm"):
		var row: Dictionary = r
		var id: String = str(row["id"])
		assert_true(id.begins_with("charm_"), id)
		assert_false(seen.has(id), "%s once" % id)
		seen[id] = true
		assert_true(WeaponCosmetics.MODELS.has(str(row.get("model", ""))), "%s: a model key build_charm knows (%s)" % [id, row.get("model", "")])
		_rule_ok(id, row.get("unlock", null))
		var n: Node3D = WeaponCosmetics.build_charm(str(row["model"]))
		assert_gt(n.find_children("*", "MeshInstance3D", true, false).size(), 0, "%s draws something" % id)
		var box: AABB = MenuModelView.bounds_of(n)
		assert_lt(box.size.length(), 0.08, "%s is a small trinket" % id)
		n.free()
	for m: String in WeaponCosmetics.MODELS:
		var n2: Node3D = WeaponCosmetics.build_charm(m)
		assert_not_null(n2)
		n2.free()


func test_stamp_table_folds_the_old_inks() -> void:
	var rows: Array = Cosmetics.rows("stamp")
	assert_gte(rows.size(), 6, "at least six inks")
	var legacy: Array = []
	for r: Variant in rows:
		var row: Dictionary = r
		assert_true(Color.html_is_valid(str(row.get("ink", ""))), "%s: a real ink colour" % row["id"])
		_rule_ok(str(row["id"]), row.get("unlock", null))
		if row.has("legacy_ink"):
			legacy.append(str(row["legacy_ink"]))
	assert_true(legacy.has("ink_violet") and legacy.has("ink_amber"), "the round-stamp inks grew into stamps")
	assert_eq(Cosmetics.default_of("stamp"), "stamp_black")
	assert_true(ProfileSave.cosmetic_unlocked("stamp", "stamp_black"), "black is free")
	assert_false(ProfileSave.cosmetic_unlocked("stamp", "stamp_violet"))
	(ProfileSave.profile["unlocked"] as Array).append("ink_violet")
	assert_true(ProfileSave.cosmetic_unlocked("stamp", "stamp_violet"), "owning the old violet ink opens the violet stamp")


func test_tally_marks() -> void:
	assert_eq(WeaponCosmetics.tally_marks(0), 0)
	assert_eq(WeaponCosmetics.tally_marks(1), 1, "the first kill is the first mark")
	assert_eq(WeaponCosmetics.tally_marks(50), 1)
	assert_eq(WeaponCosmetics.tally_marks(51), 2)
	assert_eq(WeaponCosmetics.tally_marks(412), 9)
	assert_eq(WeaponCosmetics.tally_marks(999999), 20, "capped on a long gun")
	assert_eq(WeaponCosmetics.tally_marks(999999, true), 10, "and on a pistol")


func test_dressed_long_gun() -> void:
	var m: Node3D = WeaponModels.build(&"thompson")
	add_child_autofree(m)
	WeaponCosmetics.dress(m, &"thompson", {"charm": "charm_dog_tag", "stamp": "stamp_red", "tally": 412})
	var ch: CharmSway = m.get_node_or_null(WeaponCosmetics.CHARM_NODE) as CharmSway
	assert_not_null(ch, "a charm")
	var ta: MeshInstance3D = m.get_node_or_null(WeaponCosmetics.TALLY_NODE) as MeshInstance3D
	assert_not_null(ta, "a tally")
	if ch == null or ta == null:
		return
	var box: AABB = MenuModelView.bounds_of(m)
	assert_lt(ch.position.x, box.get_center().x, "the charm hangs on the left flank (the side the camera sees)")
	assert_lt(ch.position.z, 0.0, "ahead of the grip")
	assert_eq(int(ta.get_meta("marks")), 9)
	assert_gt(ta.mesh.get_aabb().get_center().z, 0.0, "the tally is on the stock, behind the grip")
	assert_eq((ta.material_override as StandardMaterial3D).albedo_color, WeaponCosmetics.ink_of("stamp_red"), "in the red ink")
	WeaponCosmetics.dress(m, &"thompson", {})
	assert_null(m.get_node_or_null(WeaponCosmetics.CHARM_NODE), "dressing again replaces")
	assert_null(m.get_node_or_null(WeaponCosmetics.TALLY_NODE))


func test_dressed_pistol() -> void:
	var m: Node3D = WeaponModels.build(&"m1911")
	add_child_autofree(m)
	WeaponCosmetics.dress(m, &"m1911", {"charm": "charm_little_bell", "stamp": "stamp_black", "tally": 3000})
	var ch: Node3D = m.get_node_or_null(WeaponCosmetics.CHARM_NODE) as Node3D
	assert_not_null(ch)
	if ch != null:
		assert_lt(ch.position.y, -0.05, "a lanyard charm under the grip")
	var ta: MeshInstance3D = m.get_node_or_null(WeaponCosmetics.TALLY_NODE) as MeshInstance3D
	if ta != null:
		assert_eq(int(ta.get_meta("marks")), 10, "a pistol's tally caps lower")
	var n: Node3D = WeaponModels.build(&"m1911")
	add_child_autofree(n)
	WeaponCosmetics.dress(n, &"m1911", {"charm": "", "stamp": "", "tally": 3000})
	assert_null(n.get_node_or_null(WeaponCosmetics.TALLY_NODE), "no stamp: a clean gun")


func test_charm_hangs_and_swings() -> void:
	var s: CharmSway = CharmSway.new()
	s.setup(WeaponCosmetics.charms_cfg())
	for i: int in 30:
		s.step(1.0 / 60.0, Vector3.ZERO)
	assert_lt(s.swing(), 0.01, "at rest it hangs straight down")
	var p: Vector3 = Vector3.ZERO
	var v: float = 0.0
	var peak: float = 0.0
	for j: int in 20:
		v += 30.0 / 60.0   # a hard shove sideways
		p.x += v / 60.0
		s.step(1.0 / 60.0, p)
		peak = maxf(peak, s.swing())
	assert_gt(peak, 0.1, "the shove swings it")
	assert_lte(peak, float((WeaponCosmetics.charms_cfg().get("sway", {}) as Dictionary).get("max", 0.9)) + 0.001, "never past the cap")
	for k: int in 300:
		s.step(1.0 / 60.0, p)
	assert_lt(s.swing(), 0.05, "and it settles")
	s.free()


func test_equipped_camo_and_setters() -> void:
	ProfileSave.profile["weapon_kills"] = {"m1911": 2000}
	var best: StringName = ProfileSave.camo_for(&"m1911")
	assert_ne(best, &"")
	assert_eq(ProfileSave.equipped_camo(&"m1911"), best, "nothing chosen: the best earned")
	assert_true(ProfileSave.set_weapon_cosmetic(&"m1911", "camo", "olive_drab"))
	assert_eq(ProfileSave.equipped_camo(&"m1911"), &"olive_drab", "a chosen earned camo")
	assert_false(ProfileSave.set_weapon_cosmetic(&"m1911", "camo", "nachtglas"), "an unearned camo is refused")
	assert_false(ProfileSave.set_weapon_cosmetic(&"m1911", "charm", "charm_pocket_compass"), "a locked charm is refused")
	assert_false(ProfileSave.set_weapon_cosmetic(&"not_a_gun", "charm", ""), "an unknown weapon is refused")
	assert_true(ProfileSave.set_weapon_cosmetic(&"m1911", "stamp", "stamp_black"))
	var e: Dictionary = ProfileSave.weapon_entry(&"m1911")
	assert_eq(int(e["tally"]), 2000)
	assert_eq(str(e["stamp"]), "stamp_black")
	ProfileSave.set_weapon_cosmetic(&"m1911", "camo", "")
	ProfileSave.set_weapon_cosmetic(&"m1911", "stamp", "")
	assert_false((ProfileSave.profile["weapon_cosmetics"] as Dictionary).has("m1911"), "an empty entry is dropped")


func test_remote_body_builds_with_the_owners_camo_not_the_local_one() -> void:
	# the LOCAL profile: gold on the M1911, a dog tag, red ink
	ProfileSave.profile["weapon_kills"] = {"m1911": 5000}
	ProfileSave.profile["weapon_cosmetics"] = {"m1911": {"camo": "gold", "charm": "charm_dog_tag", "stamp": "stamp_red"}}
	Net.invalidate_identity()
	# the OWNER's identity: bronze, a bell, black ink, 120 kills
	var idn: Dictionary = PlayerIdentity.default_identity()
	idn["weapons"] = {"m1911": {"camo": "bronze", "charm": "charm_little_bell", "stamp": "stamp_black", "tally": 120}}
	var b: RemoteBody = RemoteBody.new()
	b.identity_override = PlayerIdentity.sanitize(idn)
	add_child_autofree(b)
	b.setup(&"dutch", 2)
	b.set_weapon(&"m1911")
	assert_eq(b.camo_id, &"bronze", "the owner's camo")
	assert_ne(b.camo_id, ProfileSave.equipped_camo(&"m1911"), "not the local profile's")
	var gun: Node3D = b._gun
	assert_not_null(gun)
	if gun != null:
		assert_eq(str(gun.get_meta("camo", "")), "bronze")
		var ch: Node = gun.get_node_or_null(WeaponCosmetics.CHARM_NODE)
		assert_not_null(ch, "the owner's charm")
		if ch != null:
			assert_eq(str(ch.get_meta("charm", "")), "charm_little_bell")
		var ta: Node = gun.get_node_or_null(WeaponCosmetics.TALLY_NODE)
		assert_not_null(ta, "the owner's tally")
		if ta != null:
			assert_eq(int(ta.get_meta("marks")), 3, "120 kills = 3 marks")
			assert_eq(str(ta.get_meta("stamp")), "stamp_black")
	# an upgraded gun keeps its Nachtglas look whatever the camo
	b.set_weapon(&"m1911_up")
	assert_eq(b.camo_id, &"", "an upgraded gun shows no camo")
	# the owner changes camo in the lobby: the body follows
	idn["weapons"]["m1911"]["camo"] = "silver"
	b.identity_override = PlayerIdentity.sanitize(idn)
	b.set_weapon(&"m1911")
	assert_eq(b.camo_id, &"silver")


func test_remote_body_reads_net_identity_without_an_override() -> void:
	ProfileSave.profile["weapon_kills"] = {"m1911": 5000}
	ProfileSave.profile["weapon_cosmetics"] = {"m1911": {"camo": "silver", "charm": "", "stamp": ""}}
	Net.invalidate_identity()
	var b: RemoteBody = RemoteBody.new()
	add_child_autofree(b)
	b.setup(&"dutch", Net.local_player_id())
	b.set_weapon(&"m1911")
	assert_eq(b.camo_id, StringName(str(Net.identity(Net.local_player_id())["weapons"]["m1911"]["camo"])), "offline, your own body reads your identity")


func test_identity_stays_under_the_cap_with_everything_on() -> void:
	var p: Dictionary = ProfileSave.new_profile()
	var wk: Dictionary = {}
	var wc: Dictionary = {}
	for w: Variant in (GLData.table("weapons")["weapons"] as Dictionary).keys():
		wk[str(w)] = 123456
		wc[str(w)] = {"camo": "camo_range_card", "charm": "charm_rabbits_foot", "stamp": "stamp_blue_black"}
	p["weapon_kills"] = wk
	p["weapon_cosmetics"] = wc
	var d: Dictionary = PlayerIdentity.build_local(p)
	assert_lte(JSON.stringify(d).length(), PlayerIdentity.SIZE_CAP, "fits the cap")
	var s: Dictionary = PlayerIdentity.sanitize(d)
	assert_false(s.is_empty(), "the host accepts it")
	assert_gt((s["weapons"] as Dictionary).size(), 10, "most weapons kept")
