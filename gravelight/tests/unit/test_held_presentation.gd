extends GutTest
## Rendering contract for the immersion pass. Exercise the same clips without playback, timers or input.
const Presentation = preload("res://gravelight/weapons/held_presentation.gd")


func test_inspect_runs_once_per_idle_and_interrupts_immediately() -> void:
	var clip: Presentation = Presentation.new()
	clip.begin_frame(Presentation.IDLE_DELAY, true)
	assert_eq(clip.offset, Vector3.ZERO)
	clip.begin_frame(Presentation.INSPECT_TIME * 0.33, true)
	assert_gt(clip.angles.y, 0.2)
	clip.begin_frame(Presentation.INSPECT_TIME * 0.37, true)
	assert_lt(clip.angles.y, 0.0)
	clip.begin_frame(12.0, true)
	assert_eq(clip.angles, Vector3.ZERO)
	clip.begin_frame(Presentation.IDLE_DELAY + 0.5, true)
	assert_eq(clip.angles, Vector3.ZERO, "no second sweep while stationary")
	clip.begin_frame(0.0, false)
	clip.begin_frame(Presentation.IDLE_DELAY + 0.5, true)
	assert_gt(clip.offset.length(), 0.01)
	clip.begin_frame(0.0, false)
	assert_eq(clip.offset, Vector3.ZERO)
	assert_eq(clip.angles, Vector3.ZERO)


func test_draw_and_reload_poses_are_bounded_and_return_to_rest() -> void:
	var clip: Presentation = Presentation.new()
	for empty: bool in [false, true]:
		for repeating: bool in [false, true]:
			for i: int in 101:
				var p: float = i / 100.0
				clip.begin_frame(0.0, false)
				clip.reload_pose(p, empty, repeating)
				clip.draw_pose(1.0 - p)
				assert_lt(clip.offset.length(), 0.04)
				assert_lt(clip.angles.length(), 0.20)
				if i == 0 or i == 100:
					assert_eq(clip.offset, Vector3.ZERO)
					assert_eq(clip.angles, Vector3.ZERO)


func test_reload_weight_and_direction_vary_without_retiming_the_clip() -> void:
	var clip: Presentation = Presentation.new()
	clip.reload_pose(0.85, true, false)
	var empty_height: float = clip.offset.y
	assert_gt(empty_height, 0.0)
	clip.begin_frame(0.0, false)
	clip.reload_pose(0.85, false, false)
	assert_lt(clip.offset.y, 0.0)
	clip.begin_frame(0.0, false)
	clip.reload_pose(0.85, true, true)
	assert_almost_eq(clip.offset.y, empty_height * 0.4, 0.00001)


func test_smoke_is_bounded_and_rate_independent() -> void:
	for fps: int in [30, 60, 144]:
		var clip: Presentation = Presentation.new()
		clip.note_flash()
		assert_eq(clip.tick_wisp(0.25), 0.0, "no smoke tail for a single flash")
		clip.reset()
		for i: int in 8:
			clip.note_flash()
			assert_eq(clip.tick_wisp(0.08), 0.0, "deferred until quiet")
		var strengths: Array[float] = []
		for i: int in fps:
			var k: float = clip.tick_wisp(1.0 / float(fps))
			if k > 0.0:
				strengths.append(k)
		assert_eq(strengths.size(), 2)
		if strengths.size() == 2:
			assert_gt(strengths[0], strengths[1])


func test_smoke_drops_pending_particles_on_pause_and_swap() -> void:
	var clip: Presentation = Presentation.new()
	for i: int in 5:
		clip.note_flash()
	assert_eq(clip.tick_wisp(1.0), 0.0)
	assert_eq(clip.tick_wisp(0.2), 0.0)
	for i: int in 5:
		clip.note_flash()
	clip.reset()
	assert_eq(clip.tick_wisp(0.2), 0.0)


func test_flat_art_uses_one_surface_and_excludes_hidden_effects() -> void:
	var model: Node3D = Node3D.new()
	var group: Node3D = Node3D.new()
	group.position = Vector3(0.6, 1.0, -0.5)
	model.add_child(group)
	var part: MeshInstance3D = MeshInstance3D.new()
	part.mesh = BoxMesh.new()
	part.position.z = 0.25
	group.add_child(part)
	var hidden: Node3D = group.duplicate() as Node3D
	hidden.position.y = 50.0
	hidden.hide()
	model.add_child(hidden)
	var mesh: Mesh = WeaponModels._chalk_mesh(model)
	model.free()
	assert_not_null(mesh)
	if mesh != null:
		assert_eq(mesh.get_surface_count(), 1)
		assert_eq(mesh.surface_get_material(0), WeaponModels.base_mat("chalk"))
		assert_almost_eq(mesh.get_aabb().get_center(), Vector3(-0.25, 1.0, 0.0), Vector3.ONE * 0.0001)
		assert_lt(mesh.get_aabb().size.z, 0.001)


func test_boards_reuse_the_imprint_across_display_scales() -> void:
	var a: Node3D = WeaponModels.build_chalk(&"frag")
	var b: Node3D = WeaponModels.build_chalk(&"frag", 0.035)
	var mi: MeshInstance3D = a.get_child(0) as MeshInstance3D
	var other: MeshInstance3D = b.get_child(0) as MeshInstance3D
	assert_not_null(mi.mesh)
	assert_eq(mi.mesh, other.mesh)
	assert_ne(a.scale, b.scale)
	assert_eq(mi.cast_shadow, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
	a.free()
	b.free()


func test_display_finish_is_cached_and_leaves_the_held_copy_alone() -> void:
	var src: ShaderMaterial = ShaderMaterial.new()
	src.shader = WeaponShader.shader()
	src.set_shader_parameter("display_dust", 0.0)
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.mesh = BoxMesh.new()
	assert_false(WallBuy._display_finish(mi), "procedural art keeps its fallback")
	mi.set_surface_override_material(0, src)
	assert_true(WallBuy._display_finish(mi))
	var display: ShaderMaterial = mi.get_active_material(0) as ShaderMaterial
	assert_ne(src, display)
	assert_eq(WeaponShader.display_material(src), display)
	assert_eq(float(src.get_shader_parameter("display_dust")), 0.0)
	assert_eq(float(display.get_shader_parameter("display_dust")), 1.0)
	mi.free()


func test_generated_edge_facets_stay_inside_the_old_extents() -> void:
	var builder: WeaponModels = WeaponModels.new()
	builder.root = Node3D.new()
	var extent: Vector3 = Vector3(0.04, 0.055, 0.085)
	var part: MeshInstance3D = builder.box(extent, Vector3.ZERO, "wood")
	assert_eq(part.mesh.get_surface_count(), 2)
	assert_almost_eq(part.get_aabb().size, extent, Vector3.ONE * 0.00001)
	assert_almost_eq(part.get_aabb().get_center(), Vector3.ZERO, Vector3.ONE * 0.00001)
	var trim: MeshInstance3D = builder.box(Vector3.ONE * 0.006, Vector3.ZERO, "wood")
	assert_true(trim.mesh is BoxMesh)
	builder.root.free()
