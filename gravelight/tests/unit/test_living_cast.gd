extends GutTest
## The gallery and the live cast share UVs and bind weights. A named person's face,
## armed puppet and story tags remain independent of the cosmetic mesh.

const CAST := preload("res://gravelight/world/people/cast_mesh.gd")


func _check_mesh(m: ArrayMesh, id: String) -> void:
	assert_not_null(m, id)
	if m == null:
		return
	assert_eq(str(m.get_meta("cast_id", "")), id)
	assert_eq(m.get_surface_count(), 2)
	assert_eq(m.get_blend_shape_count(), PeopleBodies.shape_names().size())
	var total: int = 0
	for i: int in m.get_surface_count():
		var a: Array = m.surface_get_arrays(i)
		total += a[Mesh.ARRAY_INDEX].size()
		assert_eq(a[Mesh.ARRAY_TEX_UV].size(), a[Mesh.ARRAY_VERTEX].size(), id + " atlas UVs")
		assert_gte(int(m.get_meta("lod_counts")[i]), 3, id + " adds two intermediate distances and a far LOD")
	var original: Dictionary = CAST.parts(id)
	assert_eq(total, original["arrays"][Mesh.ARRAY_INDEX].size(), id + " every triangle survives the split")


func test_live_cast_covers_the_roster_and_portraits() -> void:
	for id: String in PeopleBodies.ids():
		_check_mesh(PeopleBodies.mesh(id), id)
	for id: String in PeopleBodies.PORTRAITS:
		assert_true(PeopleBodies.available(id))
		_check_mesh(PeopleBodies.mesh(id), id)


func test_story_portraits_keep_their_own_identity_when_they_rise() -> void:
	assert_eq(PeopleBodies.portrait_id("pohl", "ogpohl"), "ogpohl", "the operator and the inn patron are different people")
	assert_eq(PeopleBodies.portrait_id("miners", "sobotta", 1), "miner_b")
	assert_eq(PeopleBodies.portrait_id("miners", "petersen", 2), "miner_c")
	for table: String in ["map01_survivors", "map02_survivors"]:
		var data: Dictionary = GLData.load_json("res://data/gravelight/" + table + ".json")
		for r: Dictionary in data["survivors"]:
			var id: String = PeopleBodies.portrait_id(str(r.id), str(r.person))
			assert_eq(id, str(r.id))
			assert_eq(PeopleBodies.height_of(id), PeopleBodies.height_of(str(r.person)))
			var m: ArrayMesh = PeopleBodies.mesh(id, true)
			_check_mesh(m, id)
			var arm: ArrayMesh = PeopleBodies.piece_mesh(id, "LeftUpperArm")
			assert_gt(arm.get_surface_count(), 0)
			assert_same(arm.surface_get_material(0), m.surface_get_material(1), "the sleeve keeps its own atlas")


func test_outfit_dyes_keep_the_atlas_and_the_face_binding() -> void:
	var rig: PersonRig = PersonRig.new()
	add_child_autofree(rig)
	assert_true(rig.setup("dutch"))
	var face: FaceDriver = rig.face
	var texture: Texture2D = (rig.body.get_active_material(0) as ShaderMaterial).get_shader_parameter("albedo_tex")
	assert_not_null(texture)
	assert_same((rig.body.get_active_material(1) as ShaderMaterial).get_shader_parameter("cast_tex"), texture)
	assert_true(rig.set_outfit("outfit_dutch_night"))
	assert_same(face, rig.face)
	assert_true(face.has_shapes())
	var fabric: ShaderMaterial = rig.body.get_active_material(1) as ShaderMaterial
	assert_true(bool(fabric.get_shader_parameter("cast_atlas")))
	assert_same(fabric.shader, ZombieBody.kit_shader())
	assert_eq(rig.body.skin.get_bind_count(), ZombieRig.bone_names().size())


func test_soldier_portraits_and_costumes() -> void:
	for id: String in ["partisan", "soviet_scout", "volkssturm", "commando", "shore_party", "paratrooper", "mp"]:
		var look: Dictionary = SoldierKits.roll_look(id, 71)
		var before: Dictionary = look.duplicate(true)
		var m: ArrayMesh = SoldierKits.body_mesh(look, true)
		_check_mesh(m, SoldierKits.portrait_id(look))
		var rig: PersonRig = PersonRig.new()
		add_child_autofree(rig)
		assert_true(rig.setup_mesh(m, float(look.height), id))
		var gear: Dictionary = SoldierKits.dress_portrait(rig.body, look)
		assert_eq(look, before, "the deterministic look stays intact")
		if str(m.get_meta("cast_id")) != "deserter":
			assert_eq(str(gear.headgear), "", "no second cap over a painted cap")
	var actor: CinemaPerson = CinemaPerson.new()
	add_child_autofree(actor)
	var wardrobe: Dictionary = GLData.load_json("res://data/gravelight/cutscenes_lazarus.json")["cast"]
	actor.setup_look("serafim", wardrobe["serafim"])
	assert_true(actor.person.face.has_shapes())
	assert_eq(actor.person.body.mesh.get_meta("lod_counts"), [3, 3])
	assert_false(actor.gear.is_empty(), "the priest keeps his costume")
