extends GutTest

const WEATHER := NightSkyDome.WEATHER


func test_weather_tile_has_filtered_levels_and_drives_both_domes() -> void:
	assert_eq(WEATHER.get_size(), Vector2(1024, 1024))
	# ImageTexture.has_mipmaps() reports false on a headless reload. Check
	# the saved image itself down to its 1 x 1 level, including the texel format.
	var packed := WEATHER.get_image()
	assert_eq(packed.get_mipmap_count(), 10)
	assert_eq(packed.get_format(), Image.FORMAT_RGBA8)
	var stage := Node3D.new()
	add_child_autofree(stage)
	var land := Landscape.new()
	land.build_on_ready = false
	stage.add_child(land)
	land._build_sky()
	var other := NightSkyDome.add_to(stage, {"cloud_cover": 0.8, "high_veil": 0.5})
	for dome: MeshInstance3D in [land.sky, other]:
		var mat := dome.material_override as ShaderMaterial
		assert_same(mat.get_shader_parameter("winter_deck"), WEATHER)
		assert_eq(dome.cast_shadow, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
		assert_eq((mat.get_shader_parameter("flashes") as PackedVector4Array).size(), 8)
		assert_eq((mat.get_shader_parameter("beams") as PackedVector4Array).size(), 4)
	assert_almost_eq(float((other.material_override as ShaderMaterial).get_shader_parameter("cloud_cover")), 0.8, 0.001)


func test_painted_instances_share_only_visual_resources() -> void:
	var a := V2Model.rocket()
	var b := V2Model.rocket()
	autofree(a)
	autofree(b)
	assert_eq(a.find_children("*", "CollisionObject3D", true, false).size(), 0)
	var paints := {}
	for path in ["Body0", "Body1", "Fin0/Enamel", "Fin1/Enamel", "Fin2/Enamel", "Fin3/Enamel"]:
		var first := a.get_node(path) as MeshInstance3D
		var second := b.get_node(path) as MeshInstance3D
		assert_ne(first, second)
		assert_same(first.mesh, second.mesh)
		assert_same(first.material_override, second.material_override)
		var mat := first.material_override as ShaderMaterial
		assert_same(mat.get_shader_parameter("weather"), WEATHER)
		assert_eq(mat.get_shader_parameter("flat_piece"), path.begins_with("Fin"))
		paints[mat] = true
		var arrays := first.mesh.surface_get_arrays(0)
		var count := (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
		assert_eq((arrays[Mesh.ARRAY_TEX_UV] as PackedVector2Array).size(), count)
		assert_eq((arrays[Mesh.ARRAY_TEX_UV2] as PackedVector2Array).size(), count)
	assert_eq(paints.size(), 4)
	a.rotation.y = 0.5
	assert_eq(b.rotation.y, 0.0)


func test_every_lod_keeps_all_four_paint_bands_and_the_same_outline() -> void:
	var model := V2Model.rocket()
	autofree(model)
	for paint in 2:
		var mi := model.get_node("Body%d" % paint) as MeshInstance3D
		var arrays := mi.mesh.surface_get_arrays(0)
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var previous := 100000
		for stride: int in [1, 2, 4, 8]:
			var index := V2Model._indices(paint, stride)
			if stride == 1:
				assert_eq(index, arrays[Mesh.ARRAY_INDEX])
			assert_lt(index.size(), previous)
			previous = index.size()
			var bands := {}
			var bounds := AABB()
			var bad := 0
			for j in range(0, index.size(), 3):
				var a := vertices[index[j]]
				var b := vertices[index[j + 1]]
				var c := vertices[index[j + 2]]
				bounds = bounds.expand(a).expand(b).expand(c)
				if (b - a).cross(c - a).length_squared() < 0.000000001:
					bad += 1
				var mid := (a + b + c) / 3.0
				var band := V2Model._band_of(mid.y)
				var quarter := floori(fposmod(atan2(mid.z, mid.x), TAU) * 4.0 / TAU)
				if (band + quarter) % 2 != paint:
					bad += 1
				bands[band] = true
			assert_eq(bad, 0)
			assert_eq(bands.size(), 4)
			assert_true(bounds.size.is_equal_approx(Vector3(1.65, 14.0, 1.65)))
