extends GutTest
## T-421 (UPDATE 36 §8): the body in the Deep (DeepBody's pure rules), the squad's new lines for every playable
## character, and the roof you can shoot before it drops on you.

const Body := preload("res://gravelight/world/deep_body.gd")
const SPEAKERS: Array[String] = ["DUT", "PEG", "DEA", "WRN", "JAK"]
const CATS: Array[String] = ["DEEP_GRABBED", "DEEP_FREED", "SNATCHED", "FALLING", "DEPLOY", "LANDED", "DEEP_FIRST",
	"LIGHTS_OUT", "SQ_MATE_GRABBED", "SQ_SHOOT_CEILING", "SQ_ABOVE"]

var b: Dictionary


func before_each() -> void:
	b = (GLData.table("fear") as Dictionary).body


func test_the_score_quiets_with_depth() -> void:
	var m: Array = b.music
	assert_eq(Body.music_at(0.0, m), 0.0, "the surface: untouched")
	var last: float = 1.0
	for y: float in [-3.2, -10.0, -19.0, -27.0]:
		var db: float = Body.music_at(y, m)
		assert_lt(db, last, "quieter at %.1f" % y)
		last = db
	assert_lte(Body.music_at(-27.0, m), -30.0, "Level -4: almost no score")
	assert_almost_eq(Body.music_at(-14.5, m), lerpf(-9.0, -15.0, 0.5), 0.01, "eased between floors")


func test_depth_levels() -> void:
	assert_eq(Body.depth_level(-3.2), 0)
	assert_eq(Body.depth_level(-10.0), 1)
	assert_eq(Body.depth_level(-19.0), 2)
	assert_eq(Body.depth_level(-27.0), 3)


func test_the_body_answers_the_moment() -> void:
	var off: Vector2 = Body.targets(false, 0.0, false, false, 0, b)
	assert_eq(off, Vector2(float(b.breath.off_db), float(b.heart.off_db)), "calm and lit: silent")
	var dark: Vector2 = Body.targets(true, 0.0, false, false, 1, b)
	assert_gt(dark.x, off.x, "breath in the dark")
	var shaken: Vector2 = Body.targets(false, 2.0, false, false, 1, b)
	assert_gt(shaken.x, dark.x, "breath after a grab, louder than the dark alone")
	assert_gt(Body.targets(false, 0.0, true, false, 1, b).y, off.y, "a heartbeat in a tight spot")
	assert_gt(Body.targets(false, 0.0, false, true, 1, b).y, off.y, "and on the rope ladder")
	assert_gt(Body.targets(true, 0.0, false, false, 3, b).x, dark.x, "louder the deeper")


func test_every_playable_character_has_the_new_lines() -> void:
	var lines: Dictionary = GLData.load_json("res://data/gravelight/vo/lines.json")
	var have: Dictionary = {}
	for k: String in lines.keys():
		var r: Dictionary = lines[k]
		have["%s:%s" % [r.get("speaker", ""), r.get("category", "")]] = true
	for spk: String in SPEAKERS:
		for cat: String in CATS:
			assert_true(have.has("%s:%s" % [spk, cat]), "%s has %s" % [spk, cat])
		for other: String in SPEAKERS:
			if other != spk:
				assert_true(have.has("%s:SQ_CALL_%s" % [spk, other]), "%s calls %s by name" % [spk, other])


func test_the_new_lines_are_baked_or_listed() -> void:
	var lines: Dictionary = GLData.load_json("res://data/gravelight/vo/lines.json")
	for k: String in lines.keys():
		var r: Dictionary = lines[k]
		if not SPEAKERS.has(str(r.get("speaker", ""))) or not (CATS.has(str(r.get("category", ""))) or str(r.get("category", "")).begins_with("SQ_CALL_")):
			continue
		var path: String = "res://gravelight/audio/vo/%s/%s.ogg" % [str(r.speaker).to_lower(), k]
		assert_true(FileAccess.file_exists(path) or ResourceLoader.exists(path), "%s is baked" % k)


func test_jakub_is_never_a_joke() -> void:
	var lines: Dictionary = GLData.load_json("res://data/gravelight/vo/lines.json")
	for k: String in lines.keys():
		if k.begins_with("JAK_") and (CATS.has(str((lines[k] as Dictionary).get("category", ""))) or k.begins_with("JAK_SQ_CALL")):
			var t: String = str((lines[k] as Dictionary).text).to_lower()
			for w: String in ["[laugh", "haha", "joke", "silly"]:
				assert_false(t.contains(w), "%s stays serious" % k)


func test_an_armed_roof_can_be_shot_and_only_then() -> void:
	var world := SubViewport.new()
	world.own_world_3d = true
	add_child_autofree(world)
	var stub := Node3D.new()
	world.add_child(stub)
	var spot: Node3D = (load("res://gravelight/world/scare_spot.gd") as GDScript).new()
	spot.call(&"setup", stub, {"id": "t421_roof", "kind": "ceiling", "pos": [0, 0, 0]})
	var p := Player.new()
	p.bot_driven = true
	world.add_child(p)
	p.set_physics_process(false)
	var area: Area3D = spot.get_node("ShotArea") as Area3D
	assert_not_null(area, "a roof has a face to shoot")
	var flag: StringName = spot.call(&"flag")
	GameState.set_flag(flag, false)
	spot.call(&"update_local", p, 0.016)
	assert_eq(area.collision_layer, 0, "unarmed: shots go through")
	GameState.set_flag(flag, true)
	spot.call(&"update_local", p, 0.016)
	assert_eq(area.collision_layer, Hitbox.LAYER_HITBOX, "armed: it can be shot")
	assert_true(WeaponHolder.shootable_of(area) == area, "the gun sees it as a shootable")
	area.call(&"on_shot", &"kar98k", false, 1)
	assert_false(GameState.has_flag(flag), "shot: it springs early (and sleeps its rounds)")
	GameState.set_flag(flag, false)


func test_the_deep_calls_are_on_the_quick_chat_list() -> void:
	var lines: Dictionary = GLData.load_json("res://data/gravelight/vo/lines.json")
	for id: String in ["qc_its_got_one", "qc_shoot_ceiling", "qc_where_are_you"]:
		assert_true(Cosmetics.known("quick_chat", id), "%s is a quick-chat line" % id)
		assert_false(Cosmetics.default_list("quick_chat", 8).has(id), "%s leaves the starting wheel as it was" % id)
		for sv: String in ["dutch", "peg", "deacon", "wren"]:
			var k: String = SquadSocial.vo_key(id, sv)
			assert_true(lines.has(k), "%s has a voice" % k)
			assert_eq(str((lines.get(k, {}) as Dictionary).get("text", "")), SquadSocial.line_text(id), "%s says its subtitle" % k)
