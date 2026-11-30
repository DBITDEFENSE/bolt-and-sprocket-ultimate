extends GutTest
## UPDATE 22 section 5 (T-302; docs/u22/t302_outfits.md): the outfit table and what reads it. Every row names a real
## survivor, its kit checks out (a colourway is the survivor's own people.json kit; a hero kit a built person or a
## characters.json kit_order entry), every part key it recolours is one the survivor's built GLB really carries, every
## unlock rule is one the evaluator knows and points at something that exists; at least five outfits per survivor;
## the colourway reaches the baked body, the person rig, the first-person arms and the primitive fallback.

const KIT_ORDER_BEFORE: Array = ["soldier", "villager", "miner", "labstaff", "technician", "sailor", "dockworker", "bellringer",
	"nurse", "soviet", "soviet_tunic", "soviet_burial"]
const ENTRY_KEYS: Array = ["color", "roughness", "wear"]

var _saved_path: String = ""


func before_all() -> void:
	_saved_path = ProfileSave.path
	ProfileSave.path = "user://_test_profile_t302o_%d.json" % OS.get_process_id()


func before_each() -> void:
	Cosmetics.reload()
	OutfitLook.reload()
	ProfileSave.profile = ProfileSave.new_profile()
	ProfileSave.reset_unlock_context()


func after_all() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(ProfileSave.path))
	ProfileSave.path = _saved_path
	ProfileSave.profile = ProfileSave.new_profile()


func _rows() -> Array:
	return Cosmetics.rows("outfit")


func test_five_or_more_outfits_per_survivor() -> void:
	for s: String in Cosmetics.SURVIVORS:
		var ids: Array = Cosmetics.outfits_for(s)
		assert_eq(str(ids[0]), "default", "the default comes first")
		assert_gte(ids.size() - 1, 5, "%s has at least five outfits beyond the default" % s)


func test_every_row_names_its_survivor_and_a_unique_id() -> void:
	var seen: Dictionary = {}
	var names: Dictionary = {}
	for r: Dictionary in _rows():
		var id: String = str(r["id"])
		var s: String = str(r.get("survivor", ""))
		assert_true(Cosmetics.SURVIVORS.has(s), "%s: a real survivor (%s)" % [id, s])
		assert_true(id.begins_with("outfit_%s_" % s), "%s: the id names its survivor" % id)
		assert_false(seen.has(id), "%s once" % id)
		seen[id] = true
		var nk: String = s + "|" + str(r.get("name", ""))
		assert_false(names.has(nk), "%s: a name used once per survivor" % id)
		names[nk] = true
		assert_ne(str(r.get("name", "")), "", "%s has a name" % id)
		assert_ne(str(r.get("subtitle", "")), "", "%s has its plain line" % id)
		assert_true(Cosmetics.outfit_fits(s, id), "%s fits %s" % [id, s])
		for other: String in Cosmetics.SURVIVORS:
			if other != s:
				assert_false(Cosmetics.outfit_fits(other, id), "%s never fits %s" % [id, other])


func test_every_kit_checks_out_against_people_and_kit_order() -> void:
	var order: Array = ZombieBody.char_cfg().get("kit_order", [])
	assert_eq(order.slice(0, KIT_ORDER_BEFORE.size()), KIT_ORDER_BEFORE, "kit_order is append-only (its bits are baked into GLBs)")
	var people_kits: Dictionary = {}
	for pid: String in PeopleBodies.ids():
		people_kits[str(PeopleBodies.row(pid).get("kit", pid))] = pid
	for r: Dictionary in _rows():
		var id: String = str(r["id"])
		var s: String = str(r["survivor"])
		var kind: String = str(r.get("kind", ""))
		assert_true(kind == "colourway" or kind == "kit", "%s: kind colourway or kit" % id)
		var kit: String = str(r.get("kit", ""))
		if kind == "colourway":
			assert_eq(kit, str(PeopleBodies.row(s).get("kit", s)), "%s: a colourway of %s's own kit" % [id, s])
		else:
			assert_true(people_kits.has(kit) or order.has(kit), "%s: kit %s is a built person or in kit_order" % [id, kit])
			if people_kits.has(kit):
				assert_true(PeopleBodies.available(str(people_kits[kit])), "%s: its person GLB is built" % id)


func test_every_part_key_is_one_the_kit_really_has() -> void:
	var all_keys: Array = ZombieBody.part_keys()
	for s: String in Cosmetics.SURVIVORS:
		var real: PackedStringArray = PeopleBodies.part_keys_of(s)
		assert_false(real.is_empty(), "%s's GLB carries part keys" % s)
		for id: Variant in Cosmetics.outfits_for(s):
			if str(id) == "default":
				continue
			var look: Dictionary = OutfitLook.look_of(str(id))
			assert_false(look.is_empty(), "%s changes something" % id)
			for k: Variant in look.keys():
				assert_true(all_keys.has(str(k)), "%s: %s is a characters.json part key" % [id, k])
				assert_true(real.has(str(k)), "%s: %s is on %s's kit (has %s)" % [id, k, s, ", ".join(real)])
				assert_ne(str(k), "skin", "%s never recolours skin" % id)
				var e: Dictionary = look[k]
				for f: Variant in e.keys():
					assert_true(ENTRY_KEYS.has(str(f)), "%s.%s: known field %s" % [id, k, f])
				if e.has("color"):
					var c: Array = e["color"]
					assert_eq(c.size(), 3, "%s.%s: rgb" % [id, k])
					for v: Variant in c:
						assert_between(float(v), 0.0, 1.0, "%s.%s: colour in 0..1" % [id, k])
				for f2: String in ["roughness", "wear"]:
					if e.has(f2):
						assert_between(float(e[f2]), 0.0, 1.0, "%s.%s.%s in 0..1" % [id, k, f2])


func test_every_unlock_rule_is_valid() -> void:
	var board: Dictionary = GLData.load_json("res://data/gravelight/challenges.json")
	var challenge_ids: Array = []
	for tab: String in ["career", "squad", "sealed", "daily", "weekly"]:
		for c: Variant in board.get(tab, []):
			challenge_ids.append(str((c as Dictionary).get("id", "")))
	var deps: Dictionary = GLData.load_json("res://data/gravelight/deployments.json")
	var dep_pays: Dictionary = {}
	for d: Variant in deps.get("deployments", []):
		for t: Variant in (d as Dictionary).get("tiers", []):
			var rw: Dictionary = (t as Dictionary).get("reward", {})
			if str(rw.get("kind", "")) == "outfit":
				dep_pays[str(rw.get("id", ""))] = str((d as Dictionary)["id"])
	var levels: int = ProfileSave.dossier_thresholds().size()
	var kinds_seen: Dictionary = {}
	for r: Dictionary in _rows():
		var id: String = str(r["id"])
		var s: String = str(r["survivor"])
		assert_true(r.get("unlock", null) is Dictionary and not (r["unlock"] as Dictionary).is_empty(), "%s has an unlock rule" % id)
		var u: Dictionary = r.get("unlock", {})
		for k: Variant in u.keys():
			var key: String = str(k)
			kinds_seen[key] = true
			assert_true(CosmeticUnlocks.RULE_KEYS.has(key), "%s: rule key %s is known" % [id, key])
			match key:
				"dossier":
					var dv: Dictionary = u[k] if u[k] is Dictionary else {"survivor": s, "level": int(u[k])}
					assert_eq(str(dv.get("survivor", s)), s, "%s: its own survivor's dossier" % id)
					assert_between(int(dv.get("level", 0)), 1, levels, "%s: a real dossier level" % id)
				"mastery":
					assert_eq(str(u[k]), s, "%s: its own survivor's mastery" % id)
				"challenge":
					assert_true(challenge_ids.has(str(u[k])), "%s: challenge %s exists" % [id, u[k]])
				"deployment":
					assert_eq(str(dep_pays.get(id, "")), str(u[k]), "%s: a tier of %s pays it" % [id, u[k]])
				"prestige":
					assert_between(int(u[k]), 1, ProfileSave.max_prestige(), "%s: a reachable Prestige" % id)
		assert_ne(CardUnlocks.rule_text("outfit", id), "", "%s: its rule reads in plain words" % id)
	for need: String in ["dossier", "mastery", "challenge", "deployment", "prestige"]:
		assert_true(kinds_seen.has(need), "some outfit unlocks by %s" % need)


func test_unlock_rules_open_with_progress() -> void:
	assert_true(ProfileSave.outfit_unlocked("default"))
	assert_false(ProfileSave.outfit_unlocked("outfit_dutch_winter"), "a fresh profile has only the default")
	var th: Array = ProfileSave.dossier_thresholds()
	ProfileSave.profile["dossiers"] = {"dutch": int(th[2])}
	assert_true(ProfileSave.outfit_unlocked("outfit_dutch_winter"), "Dutch's dossier level 3 opens Ardennes Winter")
	assert_false(ProfileSave.outfit_unlocked("outfit_peg_winter"), "Peg's needs Peg's dossier")
	assert_false(ProfileSave.outfit_unlocked("outfit_dutch_mastery"))
	ProfileSave.profile["dossiers"] = {"dutch": int(th[th.size() - 1]) + 1}
	assert_true(ProfileSave.outfit_unlocked("outfit_dutch_mastery"), "the top level opens the mastery outfit")
	ProfileSave.profile["prestige"] = 2
	assert_true(ProfileSave.outfit_unlocked("outfit_wren_prestige"))
	(ProfileSave.profile["unlocked"] as Array).append("outfit_peg_road")
	assert_true(ProfileSave.outfit_unlocked("outfit_peg_road"), "a claimed Deployment tier")
	assert_false(ProfileSave.set_outfit("peg", "outfit_peg_winter"), "a locked outfit is refused")
	assert_false(ProfileSave.set_outfit("peg", "outfit_dutch_winter"), "another survivor's is refused")
	assert_true(ProfileSave.set_outfit("peg", "outfit_peg_road"))
	assert_eq(ProfileSave.outfit_of("peg"), "outfit_peg_road")


func test_wear_and_overrides_math() -> void:
	var base: Array = [Color(0.2, 0.3, 0.1), 0.8, 0.0, 0.0]
	assert_eq(OutfitLook.apply(base, null), base, "no entry: unchanged")
	var c: Array = OutfitLook.apply(base, {"color": [0.5, 0.5, 0.5], "roughness": 0.4})
	assert_almost_eq((c[0] as Color).r, Color(0.5, 0.5, 0.5).srgb_to_linear().r, 0.001, "sRGB in the table, linear out")
	assert_almost_eq(float(c[1]), 0.4, 0.001)
	var w: Array = OutfitLook.apply(base, {"wear": 1.0})
	assert_lt((w[0] as Color).get_luminance(), (base[0] as Color).get_luminance(), "wear darkens")
	assert_gt(float(w[1]), 0.8, "and roughens")
	assert_eq(OutfitLook.look_of("default"), {})
	assert_eq(OutfitLook.look_of("outfit_not_real"), {})


func test_colourway_reaches_the_baked_body_and_the_rig() -> void:
	if not PeopleBodies.available("dutch"):
		pending("no Dutch GLB in this checkout")
		return
	var plain: ArrayMesh = PeopleBodies.mesh("dutch")
	var night: ArrayMesh = PeopleBodies.mesh("dutch", false, "outfit_dutch_night")
	assert_ne(plain, night, "another mesh")
	assert_eq(str(night.get_meta("outfit", "")), "outfit_dutch_night")
	assert_eq(PeopleBodies.mesh("dutch", false, "outfit_peg_night"), plain, "another survivor's outfit is ignored")
	var a0: Array = plain.surface_get_arrays(1)
	var a1: Array = night.surface_get_arrays(1)
	assert_eq((a0[Mesh.ARRAY_VERTEX] as PackedVector3Array).size(), (a1[Mesh.ARRAY_VERTEX] as PackedVector3Array).size(), "same vertices")
	assert_eq(plain.get_blend_shape_count(), night.get_blend_shape_count(), "same blend shapes")
	var l0: float = 0.0
	var l1: float = 0.0
	for c: Color in a0[Mesh.ARRAY_COLOR]:
		l0 += c.get_luminance()
	for c2: Color in a1[Mesh.ARRAY_COLOR]:
		l1 += c2.get_luminance()
	assert_lt(l1, l0, "the night raid kit is darker")
	var rig: PersonRig = PersonRig.new()
	add_child_autofree(rig)
	assert_true(rig.setup("dutch", false, "outfit_dutch_winter"))
	assert_eq(rig.outfit, "outfit_dutch_winter")
	assert_true(rig.set_outfit("outfit_dutch_night"), "a swap on the same skeleton")
	assert_eq(rig.body.mesh, night)
	assert_false(rig.set_outfit("outfit_dutch_night"), "no change, no swap")


func test_first_person_arms_follow_the_outfit() -> void:
	if not Arms.available(&"dutch"):
		pending("no arms set for Dutch")
		return
	var plain: Mesh = Arms.sleeve(&"dutch")
	var night: Mesh = Arms.sleeve(&"dutch", "outfit_dutch_night")
	assert_ne(plain, night, "the outfit's sleeve is its own copy")
	var want: Color = OutfitLook.arms_color("outfit_dutch_night", "sleeve")
	var found: bool = false
	for si: int in night.get_surface_count():
		var m: Material = night.surface_get_material(si)
		if m is ShaderMaterial and (m as ShaderMaterial).get_shader_parameter("base_color") == want:
			found = true
	assert_true(found, "the sleeve wears the outfit's cloth colour")
	assert_eq(Arms.sleeve(&"dutch", "default"), plain, "the default is the plain set")


func test_remote_body_wears_the_owners_outfit() -> void:
	var idn: Dictionary = PlayerIdentity.default_identity()
	idn["outfits"]["peg"] = "outfit_peg_night"
	var b: RemoteBody = RemoteBody.new()
	b.identity_override = PlayerIdentity.sanitize(idn)
	add_child_autofree(b)
	b.setup(&"peg", 7)
	assert_eq(b.outfit_id, "outfit_peg_night", "the owner's outfit, from their identity")
	if b.person != null:
		assert_eq(b.person.outfit, "outfit_peg_night", "the modelled body wears it")
	var c: Variant = OutfitLook.srgb_of("outfit_peg_night", "cloth")
	assert_eq((b._mats["jacket"] as StandardMaterial3D).albedo_color, c, "the primitive fallback too")
	idn["outfits"]["peg"] = "default"
	b.identity_override = PlayerIdentity.sanitize(idn)
	b.refresh_identity()
	assert_eq(b.outfit_id, "default", "a change in the lobby reaches the body")
