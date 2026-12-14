extends Node3D
## F6 to inspect the rig. The shared clip library stays untouched.

const TITLE := preload("res://assets/third_party/google_fonts/stardos-stencil/StardosStencil-Bold.ttf")
const TEXT := preload("res://assets/third_party/google_fonts/ibm-plex-sans/IBMPlexSans-Variable.ttf")
const DEFAULTS := ["mco_walk", "mco_idle", "mco_chase", "mco_reach", "mco_swipe_l", "mco_swipe_r"]

const CATALOG := preload("res://tools/cast_catalog.gd")

@onready var camera: Camera3D = $Camera
var catalog := CATALOG.new()
var actor: Node3D
var player: AnimationPlayer
var current := 0
var clips := PackedStringArray()
var index := 0
var yaw := -0.32
var elevation := 0.06
var distance := 4.32
var inspecting := false
var caption: Label
var group: Label
var picker: OptionButton
var title: Label


func _ready() -> void:
	var floor_mesh := PlaneMesh.new()
	floor_mesh.size = Vector2(80, 80)
	var matte := StandardMaterial3D.new()
	matte.albedo_color = Color("222932")
	matte.roughness = 0.96
	floor_mesh.material = matte
	var floor_node := MeshInstance3D.new()
	floor_node.mesh = floor_mesh
	add_child(floor_node)
	group = _label("", 38, 17, Color("d9b888"))
	title = _label("", 62, 31, Color("e3dfd4"))
	title.add_theme_font_override("font", TITLE)
	caption = _label("", 108, 19, Color("c9d6df"))
	_label("Q / E   Character      ← / →   Clip      R   Rest pose      Space   Pause      Drag   Orbit      Wheel   Zoom      Esc   Exit",
			-54, 18, Color("c9d6df"))
	picker = OptionButton.new()
	$Overlay.add_child(picker)
	picker.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	picker.position = Vector2(-365, 36)
	picker.size = Vector2(322, 42)
	picker.fit_to_longest_item = false
	picker.focus_mode = Control.FOCUS_NONE
	picker.add_theme_font_override("font", TEXT)
	picker.add_theme_font_size_override("font_size", 17)
	picker.get_popup().max_size = Vector2i(450, 520)
	for i in catalog.ids.size():
		var key := catalog.ids[i]
		picker.add_item("%02d    %s" % [i + 1, catalog.title(key)])
		picker.set_item_tooltip(i, catalog.categories[key])
	picker.item_selected.connect(_select)
	var start := "winder"
	var clip := ""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--actor="):
			start = arg.trim_prefix("--actor=")
		if arg.begins_with("--clip="):
			clip = arg.trim_prefix("--clip=")
	if not catalog.ids.has(start):
		push_error("Unknown gallery character " + start)
		get_tree().quit(1)
		return
	_select(catalog.ids.find(start))
	if not clip.is_empty():
		index = clips.find(clip)
		if index < 0:
			push_error("Unknown preview clip " + clip)
			get_tree().quit(1)
			return
		_play()


func _select(which: int) -> void:
	var key := catalog.ids[which]
	var next := catalog.make_actor(key)
	if next == null:
		push_error("Missing model for " + key)
		get_tree().quit(1)
		return
	var previous := clips[index] if not clips.is_empty() else ""
	if actor:
		actor.free()
	actor = next
	add_child(actor)
	player = actor.get_node("AnimationPlayer")
	clips.clear()
	if key in CATALOG.CREATURES:
		inspecting = false
		clips.append_array(["glide", "pursuit"] if key == "nachtmahr" else ["stand", "walk", "trot", "gallop"])
	elif catalog.living[key]:
		clips.append_array(["stand", "walk", "look_around"])
	else:
		for name: String in DEFAULTS:
			if player.has_animation(name):
				clips.append(name)
		for name: String in player.get_animation_list():
			if name.begins_with("mco_") and not clips.has(name):
				clips.append(name)
		clips.append_array(["idle", "shamble_a", "walk_a", "swipe_l"])
	current = which
	picker.select(which)
	index = maxi(0, clips.find(previous))
	group.text = "GRAVELIGHT     /     " + str(catalog.categories[key]).to_upper()
	title.text = catalog.title(key)
	caption.text = ""
	player.animation_finished.connect(_repeat)
	if inspecting:
		_rest()
	else:
		_play()
	_frame()


func _repeat(clip: StringName) -> void:
	player.play(clip)


func _label(content: String, y: int, size: int, color: Color) -> Label:
	var label := Label.new()
	$Overlay.add_child(label)
	if y < 0:
		label.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	label.position = Vector2(56, get_viewport().get_visible_rect().size.y + y if y < 0 else y)
	label.add_theme_font_override("font", TEXT)
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.text = content
	return label


func _play() -> void:
	inspecting = false
	player.play(clips[index], 0.15)
	caption.text = "%02d / %02d     %s" % [index + 1, clips.size(), clips[index]]


func _rest() -> void:
	inspecting = true
	player.stop()
	actor.skeleton.reset_bone_poses()
	caption.text = "Rest pose"


func _frame() -> void:
	var key := catalog.ids[current]
	var scale_factor := catalog.height(key)
	var focus := Vector3.UP * lerpf(1.65, 0.94, smoothstep(0.9, 3.9, distance))
	if key in CATALOG.CREATURES:
		scale_factor = 1.48 if key == "nachtmahr" else 1.26
		focus = Vector3.UP * 0.95
	var target := focus * scale_factor
	camera.position = target + Vector3(sin(yaw)*cos(elevation), sin(elevation), -cos(yaw)*cos(elevation)) * distance * scale_factor
	camera.look_at(target)


func _input(event: InputEvent) -> void:
	if picker.get_popup().visible:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_Q, KEY_E:
				_select(wrapi(current + (1 if event.keycode == KEY_E else -1), 0, catalog.ids.size()))
			KEY_LEFT, KEY_RIGHT:
				index = wrapi(index + (1 if event.keycode == KEY_RIGHT else -1), 0, clips.size())
				_play()
			KEY_R:
				if inspecting:
					_play()
				elif not catalog.ids[current] in CATALOG.CREATURES:
					_rest()
			KEY_SPACE:
				if inspecting:
					_play()
				elif player.is_playing():
					player.pause()
				else:
					player.play()
			KEY_ESCAPE:
				get_tree().quit()
	elif event is InputEventMouseMotion and event.button_mask & MOUSE_BUTTON_MASK_LEFT:
		yaw -= event.relative.x * 0.008
		elevation = clampf(elevation + event.relative.y * 0.005, -0.12, 1.1)
		_frame()
	elif event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			distance = maxf(0.85, distance * 0.9)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			distance = minf(6.0, distance / 0.9)
		_frame()
