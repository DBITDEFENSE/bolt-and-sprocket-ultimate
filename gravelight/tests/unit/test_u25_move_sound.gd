extends GutTest
## UPDATE 25 section 5 (T-354): movement sound. The ONE surface table (footsteps and brass): today's five surfaces
## resolve as before, the aliases and the new surfaces have sounds, every map's collider names and surface metas resolve
## to a declared surface, open ground is snow only on maps with snow; the gear rattle scales with speed and is silent
## prone; the cloth cues fire on the sprint and aim edges; the dive's cues exist and fire when Player.diving flips; every
## new sound is in the bank and inside the audio budget.

const OLD_METAL: PackedStringArray = ["lift", "cage", "grate", "catwalk", "deck", "boxcar", "locomotive", "fuselage", "turbine"]
const OLD_HAY: PackedStringArray = ["bale", "straw", "hayloft", "haypile"]
const OLD_WOOD: PackedStringArray = ["hay", "bed", "table", "bunk", "pew", "stall", "loft", "plank", "board", "trunk", "cart"]
const OLD_STONE: PackedStringArray = ["hearth", "chimney", "stone", "altar", "font", "salt", "core", "chapel", "ramp", "corr"]
const MAPS: Dictionary = {
	"map00_crossroads": "res://gravelight/maps/map00_crossroads/map00.tscn",
	"map01_kaltenbrunn": "res://gravelight/maps/map01_kaltenbrunn/map01.tscn",
	"map02_totenhafen": "res://gravelight/maps/map02_totenhafen/map02.tscn",
	"map04a_thalbach": "res://gravelight/maps/map04_fernflug/map04a.tscn",
	"map04b_kranich": "res://gravelight/maps/map04_fernflug/map04b.tscn",
	"map04c_groomlake": "res://gravelight/maps/map04_fernflug/map04c.tscn",
	"map04d_mondlicht": "res://gravelight/maps/map04_fernflug/map04d.tscn",
}
const NEW_KEYS: PackedStringArray = ["footstep_earth", "footstep_water", "gear_rattle", "gear_rattle_sprint", "cloth_sprint_start",
	"cloth_sprint_stop", "cloth_aim_in", "cloth_aim_out", "dive_whoosh", "dive_thud", "dive_grunt", "getup_cloth"]

var _sounds: Dictionary


func before_all() -> void:
	_sounds = AudioDirector.bank["sounds"]


## What Player._classify_floor did before T-354, name part only (the constants it held).
func _old_classify(lname: String, map_id: String) -> String:
	for h: String in OLD_METAL:
		if lname.contains(h):
			return "metal"
	if lname.begins_with("ground"):
		return "ground"
	for h: String in OLD_HAY:
		if lname.contains(h):
			return "hay"
	for h: String in OLD_STONE:
		if lname.contains(h):
			return "stone"
	for h: String in OLD_WOOD:
		if lname.contains(h):
			return "wood"
	return "wood" if map_id == "map00_crossroads" else "stone"


# ------------------------------------------------------------------------------------------ the surface table

func test_today_s_five_surfaces_resolve_as_before() -> void:
	var names: PackedStringArray = []
	for list: PackedStringArray in [OLD_METAL, OLD_HAY, OLD_WOOD, OLD_STONE]:
		for h: String in list:
			names.append(h)
			names.append("x" + h)
			names.append(h + "_n3")
			names.append("Geometry_" + h + "Roof")
	names.append_array(["ground", "groundaf", "ground_e", "unknownthing", "plain", ""])
	for map_id: String in ["map00_crossroads", "map01_kaltenbrunn", "map02_totenhafen", "map04a_thalbach"]:
		for n: String in names:
			var lname: String = n.to_lower()
			var old: String = _old_classify(lname, map_id)
			if old == "wood" and not _matches_old_hint(lname) and lname != "":
				continue   # fell to the map default: the new rules may now name it (a cellar, a pier ...), listed in the note
			if old == "stone" and not _matches_old_hint(lname):
				continue
			assert_eq(SurfaceTable.classify_name(lname, StringName(map_id)), old, "'%s' on %s" % [n, map_id])


func _matches_old_hint(lname: String) -> bool:
	for list: PackedStringArray in [OLD_METAL, OLD_HAY, OLD_WOOD, OLD_STONE]:
		for h: String in list:
			if lname.contains(h):
				return true
	return lname.begins_with("ground")


func test_the_surface_meta_wins_and_aliases_resolve() -> void:
	for s: String in ["snow", "wood", "stone", "metal", "hay"]:
		var n: StaticBody3D = StaticBody3D.new()
		n.name = "Lift"
		n.set_meta("surface", s)
		assert_eq(SurfaceTable.classify(n, &"map01_kaltenbrunn"), s, "the meta " + s)
		n.free()
	var cases: Dictionary = {"plaster": "stone", "glass": "stone", "cloth": "hay", "sand": "earth", "water": "water", "earth": "earth", "ice": "snow"}
	for k: String in cases.keys():
		var n2: StaticBody3D = StaticBody3D.new()
		n2.name = "Pad"
		n2.set_meta("surface", k)
		assert_eq(SurfaceTable.classify(n2, &"map01_kaltenbrunn"), str(cases[k]), "the meta '%s' answers %s" % [k, cases[k]])
		n2.free()
	var n3: StaticBody3D = StaticBody3D.new()
	n3.name = "Pad"
	n3.set_meta("surface", "lava")
	assert_eq(SurfaceTable.classify(n3, &"map01_kaltenbrunn"), "stone", "a meta outside the table falls to the map default, not a silent step")
	n3.free()
	var a: AnimatableBody3D = AnimatableBody3D.new()
	a.name = "Platform"
	assert_eq(SurfaceTable.classify(a, &"map00_crossroads"), "metal", "a moving body is metal (the lift cage)")
	a.free()
	var parent: Node3D = Node3D.new()
	parent.set_meta("surface", "wood")
	var child: StaticBody3D = StaticBody3D.new()
	child.name = "Slab"
	parent.add_child(child)
	assert_eq(SurfaceTable.classify(child, &"map01_kaltenbrunn"), "wood", "the parent's meta counts")
	parent.free()


func test_every_declared_surface_has_a_footstep_and_a_tink() -> void:
	for s: String in SurfaceTable.declared():
		assert_true(_sounds.has("footstep_" + s), s + " has a footstep key")
		assert_true(_sounds.has("brass_tink_" + s), s + " has a brass tink")
		assert_eq(SurfaceTable.footstep_key(s), "footstep_" + s)
		assert_ne(SurfaceTable.brass_key("brass", s), "")
	for s: String in ["stone", "wood", "metal"]:
		assert_eq(SurfaceTable.brass_key("hull", s), "hull_tink_" + s)
		assert_eq(SurfaceTable.brass_key("clip", s), "clip_land_" + s)
	assert_eq(SurfaceTable.brass_key("hull", "snow"), "brass_tink_snow", "a hull on snow is the snow's own thud")
	for k: String in (SurfaceTable.cfg()["alias"] as Dictionary).keys():
		assert_true(SurfaceTable.is_declared(str(SurfaceTable.cfg()["alias"][k])), "alias " + k + " answers a declared surface")


func test_the_other_tables_names_are_declared_or_aliased() -> void:
	for pair: Variant in (GLData.table("vfx")["surfaces"]["name_hints"] as Array):
		var s: String = str((pair as Array)[1])
		assert_ne(SurfaceTable.canonical(s), "", "the impact table's '%s' resolves here" % s)
	for s2: String in (GLData.table("vfx")["impacts"] as Dictionary).keys():
		assert_ne(SurfaceTable.canonical(s2), "", "impact surface '%s' is declared or aliased" % s2)
	for s3: String in (GLData.table("anim")["footsteps"]["surfaces"] as Dictionary).keys():
		assert_ne(SurfaceTable.canonical(s3), "", "the zombies' '%s' is declared or aliased" % s3)


func test_every_maps_collider_names_and_metas_resolve_to_a_declared_surface() -> void:
	var rx_node: RegEx = RegEx.new()
	rx_node.compile('\\[node name="([^"]+)" type="(?:StaticBody3D|AnimatableBody3D)"')
	var rx_meta: RegEx = RegEx.new()
	rx_meta.compile('metadata/surface = "([^"]*)"')
	for map_id: String in MAPS.keys():
		var text: String = FileAccess.get_file_as_string(str(MAPS[map_id]))
		assert_gt(text.length(), 1000, map_id + " scene text read")
		var names: Dictionary = {}
		for m: RegExMatch in rx_node.search_all(text):
			names[m.get_string(1)] = true
		assert_gt(names.size(), 10, map_id + " has colliders")
		for nm: String in names.keys():
			var s: String = SurfaceTable.classify_name(nm.to_lower(), StringName(map_id))
			assert_true(s == SurfaceTable.GROUND or SurfaceTable.is_declared(s), "%s: collider '%s' -> '%s'" % [map_id, nm, s])
		for m2: RegExMatch in rx_meta.search_all(text):
			assert_ne(SurfaceTable.canonical(m2.get_string(1)), "", "%s: a surface meta '%s' a sound exists for" % [map_id, m2.get_string(1)])


func test_open_ground_is_snow_only_where_it_snows() -> void:
	var open: Dictionary = SurfaceTable.cfg()["ground"]["open"]
	for map_id: String in MAPS.keys():
		var snows: bool = FileAccess.get_file_as_string(str(MAPS[map_id])).contains("snowfall.gd")
		var s: String = str(open.get(map_id, open["default"]))
		assert_true(SurfaceTable.is_declared(s), map_id + ": open ground is a declared surface")
		assert_eq(s == "snow", snows, "%s: open ground is %s, snowfall %s" % [map_id, s, snows])
	assert_eq(SurfaceTable.default_for_map(&"map00_crossroads"), "wood", "the inn's boards")
	assert_eq(SurfaceTable.default_for_map(&"map04b_kranich"), "metal", "the Kranich's decks")


func test_map_rules_beat_the_global_ones() -> void:
	assert_eq(SurfaceTable.classify_name("salt_s", &"map04c_groomlake"), "earth", "the desert's salt flat is not a stone floor")
	assert_eq(SurfaceTable.classify_name("salt_s", &"map01_kaltenbrunn"), "stone", "the salt chapel of Kaltenbrunn still is")
	assert_eq(SurfaceTable.classify_name("basinn", &"map02_totenhafen"), "water", "the flooded basin of Totenhafen")
	assert_eq(SurfaceTable.classify_name("piern", &"map02_totenhafen"), "wood", "the pier")
	assert_eq(SurfaceTable.classify_name("hullkeel", &"map02_totenhafen"), "metal", "the U-boat hull")
	assert_eq(SurfaceTable.classify_name("cellarfloor", &"map00_crossroads"), "stone", "the cellar is not boards")
	assert_eq(SurfaceTable.classify_name("regolith", &"map04d_mondlicht"), "earth", "the Moon's dust")


# ------------------------------------------------------------------------------------------ gear rattle

func test_the_rattle_scales_with_speed_and_is_silent_prone() -> void:
	var silent: float = AudioDirector.SILENT_DB
	var slow: float = MoveSound.rattle_db(2.0, &"stand", false)
	var walk: float = MoveSound.rattle_db(4.5, &"stand", false)
	var run: float = MoveSound.rattle_db(7.0, &"stand", true)
	assert_gt(slow, silent)
	assert_gt(walk, slow, "faster, louder")
	assert_gt(run, walk, "sprinting is louder still")
	assert_eq(MoveSound.rattle_db(7.0, &"prone", false), silent, "prone: silent")
	assert_eq(MoveSound.rattle_db(7.0, &"slide", false), silent, "sliding: silent")
	assert_eq(MoveSound.rattle_db(0.3, &"stand", false), silent, "standing still: silent")
	assert_eq(MoveSound.rattle_db(2.4, &"crouch", false), silent, "crouch-walking slowly: silent")
	assert_gt(MoveSound.rattle_db(5.0, &"crouch", false), silent, "crouched and quick is audible")
	assert_lt(MoveSound.rattle_db(5.0, &"crouch", false), MoveSound.rattle_db(5.0, &"stand", false), "but quieter than standing")


func test_the_rattle_sits_well_under_a_footstep() -> void:
	for k: String in ["gear_rattle", "gear_rattle_sprint"]:
		assert_lte(float((_sounds[k] as Dictionary)["volume_db"]), float((_sounds["footstep_stone"] as Dictionary)["volume_db"]) - 6.0, k + " is quieter than a footstep")


func test_a_footfall_plays_the_rattle_only_for_the_local_player() -> void:
	var m: MoveSound = MoveSound.new()
	m.record = true
	add_child_autofree(m)
	var p: Player = Player.new()
	add_child_autofree(p)
	p.set_physics_process(false)
	p.velocity = Vector3(0, 0, -5.0)
	MoveSound.step(p)
	assert_eq(m.played.size(), 1, "a step at speed rattles")
	assert_eq(m.played[0], "gear_rattle")
	p.sprinting = true
	MoveSound.step(p)
	assert_eq(m.played[1], "gear_rattle_sprint")
	p.sprinting = false
	p.prone = true
	MoveSound.step(p)
	assert_eq(m.played.size(), 2, "prone: nothing")
	p.prone = false
	p.is_local = false
	MoveSound.step(p)
	assert_eq(m.played.size(), 2, "a puppet is silent here (its RemoteBody has its own steps)")


# ------------------------------------------------------------------------------------------ cloth and the dive

func test_cloth_on_sprint_start_and_stop() -> void:
	var m: MoveSound = MoveSound.new()
	add_child_autofree(m)
	var k: PackedStringArray = m.feed(1.0 / 60.0, true, 0.0, false)
	assert_eq(k, PackedStringArray(["cloth_sprint_start"]))
	for i: int in 60:
		assert_eq(m.feed(1.0 / 60.0, true, 0.0, false).size(), 0, "nothing while it lasts")
	k = m.feed(1.0 / 60.0, false, 0.0, false)
	assert_eq(k, PackedStringArray(["cloth_sprint_stop"]), "and a sound when it ends")
	var m2: MoveSound = MoveSound.new()
	add_child_autofree(m2)
	m2.feed(1.0 / 60.0, true, 0.0, false)
	m2.feed(0.05, true, 0.0, false)
	assert_eq(m2.feed(1.0 / 60.0, false, 0.0, false).size(), 0, "a flicker of a sprint does not rustle twice")


func test_cloth_on_aim_in_and_out() -> void:
	var m: MoveSound = MoveSound.new()
	add_child_autofree(m)
	var cues: PackedStringArray = PackedStringArray()
	var ads: float = 0.0
	for i: int in 40:
		ads = minf(1.0, ads + 0.05)
		cues.append_array(m.feed(1.0 / 60.0, false, ads, false))
	assert_eq(cues, PackedStringArray(["cloth_aim_in"]), "once when the sights come up")
	cues.clear()
	for i: int in 40:
		ads = maxf(0.0, ads - 0.05)
		cues.append_array(m.feed(1.0 / 60.0, false, ads, false))
	assert_eq(cues, PackedStringArray(["cloth_aim_out"]), "once when they come down")
	# an aim let go half way still closes with its cue
	cues.clear()
	for i: int in 6:
		cues.append_array(m.feed(0.4, false, 0.5, false))
		cues.append_array(m.feed(0.4, false, 0.0, false))
	assert_true(cues.has("cloth_aim_out"))


func test_the_dive_cues_fire_when_diving_flips_and_stay_silent_when_it_does_not() -> void:
	var m: MoveSound = MoveSound.new()
	add_child_autofree(m)
	for i: int in 120:
		assert_eq(m.feed(1.0 / 60.0, false, 0.0, false).size(), 0, "no dive, no sound")
	var launch: PackedStringArray = m.feed(1.0 / 60.0, false, 0.0, true)
	assert_eq(launch, PackedStringArray(["dive_whoosh"]))
	var land: PackedStringArray = m.feed(1.0 / 60.0, false, 0.0, false)
	assert_true(land.has("dive_thud") and land.has("dive_grunt"), "the belly landing: a thud and a grunt")
	var later: PackedStringArray = PackedStringArray()
	for i: int in 30:
		later.append_array(m.feed(1.0 / 60.0, false, 0.0, false))
	assert_eq(later, PackedStringArray(["getup_cloth"]), "and the get-up cloth a moment after")


func test_the_dive_helper_is_not_played_twice() -> void:
	var m: MoveSound = MoveSound.new()
	m.record = true
	add_child_autofree(m)
	MoveSound.dive_cue(&"land")
	MoveSound.dive_cue(&"land")
	assert_eq(m.played.count("dive_thud"), 1, "a second call inside the gap is dropped")
	m.feed(0.02, false, 0.0, true)
	var out: PackedStringArray = m.feed(0.01, false, 0.0, false)
	assert_false(out.has("dive_thud"), "and the edge detector does not repeat the helper's cue")
	var m2: MoveSound = MoveSound.new()
	m2.record = true
	add_child_autofree(m2)
	MoveSound.dive_cue(&"launch")
	MoveSound.dive_cue(&"getup")
	assert_true(m2.played.has("dive_whoosh") and m2.played.has("getup_cloth"), "launch and get-up by hand")


func test_the_belly_landing_scales_with_the_fall() -> void:
	assert_lt(MoveSound.land_db(2.0), MoveSound.land_db(6.0), "a short hop is softer than the reference")
	assert_gt(MoveSound.land_db(14.0), MoveSound.land_db(6.0), "a long fall hits harder")
	var r: Array = GLData.table("gunfeel")["move_sound"]["dive"]["land_db_range"]
	assert_lte(MoveSound.land_db(100.0), float(r[1]), "inside its range")
	assert_gte(MoveSound.land_db(0.1), float(r[0]))
	var m: MoveSound = MoveSound.new()
	m.record = true
	add_child_autofree(m)
	MoveSound.dive_cue(&"land", 9.0)
	assert_true(m.played.has("dive_thud") and m.played.has("dive_grunt"))
	var later: PackedStringArray = PackedStringArray()
	for i: int in 30:
		later.append_array(m.feed(1.0 / 60.0, false, 0.0, false))
	assert_eq(later, PackedStringArray(["getup_cloth"]), "the helper schedules the get-up cloth")


# ------------------------------------------------------------------------------------------ the bank and the budget

func test_the_new_sounds_are_in_the_bank_and_inside_the_budget() -> void:
	var two_d: int = 0
	for k: String in NEW_KEYS:
		assert_true(_sounds.has(k), k + " is in the bank")
		var e: Dictionary = _sounds[k]
		assert_gt((e["files"] as Array).size(), 1, k + " has variants")
		for f: String in e["files"]:
			assert_true(ResourceLoader.exists(f), f + " exists and is imported")
		assert_eq(str(e["bus"]), "SFX")
		assert_lte(int(e["max_voices"]), 3, k + ": few voices")
		assert_eq(str(e.get("attenuation", "")), "quiet")
		assert_lte(float(e["volume_db"]), 0.0, k + " is never boosted")
		if not k.begins_with("footstep_"):
			two_d += int(e["max_voices"])
	assert_lte(two_d, int(AudioDirector.bank["pool_2d"]) / 2, "all the new rattle, cloth and dive voices together stay inside half of the 24-voice pool")
	for s: String in SurfaceTable.declared():
		var e2: Dictionary = _sounds["brass_tink_" + s]
		assert_lte(int(e2["max_voices"]), 3)
		assert_eq(str(e2["attenuation"]), "quiet", "a tink is a quiet 3D one-shot")
	# 64 casings landing: the budget caps the sounds in a second, each at most three voices of a key
	var per_second: int = int(GLData.table("gunfeel")["brass"]["tink"]["per_second"])
	assert_lte(per_second, int(AudioDirector.bank["pool_3d"]) / 4, "the tink budget is a fraction of the 3D pool")


func test_the_shove_and_shield_have_their_own_sounds() -> void:
	var melee: Dictionary = GLData.table("melee")
	assert_eq(str(melee["shove"]["sound_swing"]), "shove_swing")
	assert_eq(str(melee["shove"]["sound_hit"]), "shove_hit")
	assert_eq(str(melee["body_shield"]["sound_throw"]), "shield_throw")
	assert_eq(str(melee["body_shield"]["sound_break"]), "shield_break")
	assert_eq(str(melee["body_shield"]["sound_grab"]), "grab_cloth")
	for k: String in ["shove_swing", "shove_hit", "grab_cloth", "shield_break", "shield_throw"]:
		assert_true(_sounds.has(k), k + " is in the bank")
		var e: Dictionary = _sounds[k]
		assert_lte(int(e["max_voices"]), 3, k)
		assert_eq(str(e["bus"]), "SFX")
		assert_lte(float(e["volume_db"]), 0.0)
		for f: String in e["files"]:
			assert_true(ResourceLoader.exists(f), f)


func test_the_footstep_files_were_not_touched() -> void:
	for s: String in ["snow", "wood", "stone", "metal", "hay"]:
		var e: Dictionary = _sounds["footstep_" + s]
		assert_eq(float(e["volume_db"]), -12.0, "the footstep level is the mix reference: " + s)
		assert_eq((e["files"] as Array).size(), 5)
