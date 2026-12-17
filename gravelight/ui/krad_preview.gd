extends TextureRect
## A garage turntable. Meshes and materials are shared with the actual Krad.
## The isolated viewport stays asleep between fittings and mouse drags.

var _stage: SubViewport
var _pivot: Node3D
var _count: Label
var _levels: Dictionary = {}


func _ready() -> void:
	name = "KradPreview"
	custom_minimum_size = Vector2(600, 408)
	expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	texture = _falloff(Color("535359"), Color("141419"))
	mouse_default_cursor_shape = Control.CURSOR_DRAG
	var info := HBoxContainer.new()
	add_child(info)
	info.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE, Control.PRESET_MODE_MINSIZE, 16)
	var title := MenuKit.heading("Current build")
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.add_child(title)
	_count = MenuKit.text("mono", "", MenuKit.GOLD)
	info.add_child(_count)
	var hint := MenuKit.text("caption", "Drag to rotate", MenuKit.PAPER)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(hint)
	hint.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE, Control.PRESET_MODE_MINSIZE, 10)


func _falloff(center: Color, edge: Color) -> GradientTexture2D:
	var image := GradientTexture2D.new()
	image.gradient = Gradient.new()
	image.gradient.colors = PackedColorArray([center, edge])
	image.fill = GradientTexture2D.FILL_RADIAL
	image.fill_from = Vector2(0.5, 0.5)
	image.fill_to = Vector2(1, 0.5)
	image.width = 256
	image.height = 192
	return image


func _setup() -> void:
	_stage = SubViewport.new()
	_stage.own_world_3d = true
	_stage.world_3d = World3D.new()
	_stage.size = Vector2i(1024, 576)
	_stage.transparent_bg = true
	_stage.gui_disable_input = true
	_stage.msaa_3d = Viewport.MSAA_2X
	_stage.positional_shadow_atlas_size = 0
	_stage.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(_stage)
	var view := TextureRect.new()
	view.texture = _stage.get_texture()
	view.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	view.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(view)
	view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var camera := Camera3D.new()
	camera.environment = Environment.new()
	camera.environment.background_mode = Environment.BG_COLOR
	camera.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	camera.environment.ambient_light_color = Color("c3c8d3")
	camera.environment.ambient_light_energy = 0.85
	camera.environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.keep_aspect = Camera3D.KEEP_WIDTH
	camera.size = 2.84
	_stage.add_child(camera)
	camera.look_at_from_position(Vector3(0, 1.52, 4), Vector3(0, 0.55, 0))
	camera.current = true
	for row: Array in [[Vector3(-44, -38, 0), "ffe4bb", 2.5], [Vector3(-28, 148, 0), "cfe6ff", 2.2]]:
		var light := DirectionalLight3D.new()
		light.rotation_degrees = row[0]
		light.light_color = Color(row[1])
		light.light_energy = row[2]
		light.shadow_enabled = false
		_stage.add_child(light)
	_pivot = Node3D.new()
	_pivot.rotation_degrees.y = 118
	_stage.add_child(_pivot)
	var shade := MeshInstance3D.new()
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_texture = _falloff(Color(0, 0, 0, 0.92), Color(0, 0, 0, 0))
	var pad := PlaneMesh.new()
	pad.size = Vector2(1.42, 2.84)
	shade.mesh = pad
	shade.material_override = mat
	_pivot.add_child(shade)


func show_fitted(source: Node3D, levels: Dictionary) -> void:
	if not is_instance_valid(source) or (_stage != null and levels == _levels):
		return
	if _stage == null:
		_setup()
	_levels = levels.duplicate()
	var total := 0
	for value: int in levels.values():
		total += value
	_count.text = "%02d / %d FITTED" % [total, levels.size() * 3]
	# Keep the ground shadow and turn angle. Flatten the visual hierarchy,
	# skipping discarded parts even on the frame the player buys a new one.
	while _pivot.get_child_count() > 1:
		_pivot.get_child(-1).free()
	_copy_parts(source, Transform3D.IDENTITY)
	_stage.render_target_update_mode = SubViewport.UPDATE_ONCE


func _copy_parts(node: Node3D, frame: Transform3D) -> void:
	for part: Node in node.get_children():
		if not part is Node3D or not part.visible or part.is_queued_for_deletion():
			continue
		var pose: Transform3D = frame * part.transform
		if part is MeshInstance3D and part.mesh != null:
			var copy := MeshInstance3D.new()
			copy.transform = pose
			copy.mesh = part.mesh
			copy.material_override = part.material_override
			copy.material_overlay = part.material_overlay
			for i: int in part.get_surface_override_material_count():
				copy.set_surface_override_material(i, part.get_surface_override_material(i))
			_pivot.add_child(copy)
		_copy_parts(part, pose)


func _gui_input(event: InputEvent) -> void:
	if _pivot != null and event is InputEventMouseMotion and event.button_mask & MOUSE_BUTTON_MASK_LEFT:
		_pivot.rotate_y(event.relative.x * 0.012)
		_stage.render_target_update_mode = SubViewport.UPDATE_ONCE
		accept_event()
