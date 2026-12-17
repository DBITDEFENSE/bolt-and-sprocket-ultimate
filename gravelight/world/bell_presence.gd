extends Node
## Local presentation only. BellCombat owns all hits, attack geometry and timings.
## Existing MZ performers remain stand-ins. These are their detachable fittings.
const Cast := preload("res://gravelight/enemies/cast_zombie.gd")
const Air := preload("res://gravelight/world/deep_atmosphere.gd")
const Kit := preload("res://gravelight/world/sherman/proc_kit.gd")

var actor: Zombie
var stage: int
var _cfg: Dictionary
var _spec: Dictionary
var _floor: Node3D
var _gear: Node3D
var _moving: Node3D
var _pawl: Node3D
var _glass: StandardMaterial3D
var _finishes: Dictionary = {}
var _light: OmniLight3D
var _marks: MeshInstance3D
var _wave: MeshInstance3D
var _danger: StandardMaterial3D
var _note: StandardMaterial3D
var _layout := Vector4.ZERO
var _safe: StandardMaterial3D
var _state := &""
var _age := 0.0
var _duration := 1.0
var _radius := 0.0
var _pulse_fraction := 0.5
var _weak_open := false
var _ended := false
var _steady := false
var _intro := false


func setup(z: Zombie, index: int, intro_s: float) -> void:
	actor = z
	stage = index
	_cfg = GLData.load_json("res://data/gravelight/bell_presence.json")
	_spec = _cfg.voices[stage]
	_steady = Air.comfort()
	process_mode = Node.PROCESS_MODE_PAUSABLE
	# The host hides the actor until reveal. The sound and drifting ash at its
	# feet must still be perceptible, and the attack marks must stay world-locked.
	_floor = Node3D.new()
	_floor.name = "BellEcho"
	actor.get_parent().add_child(_floor)
	_floor.global_position = actor.global_position
	_light = OmniLight3D.new()
	_light.shadow_enabled = false
	_light.light_color = Color(_spec.light)
	_light.omni_range = 2.7
	_light.light_specular = 0.14
	_light.omni_attenuation = 0.78
	_light.light_energy = 0.0
	_light.light_cull_mask = 0xFFFFF & ~WeaponHolder.VM_LAYER
	_light.position.y = 1.2
	_floor.add_child(_light)
	_danger = _ink(Color(_cfg.danger))
	_safe = _ink(Color(_cfg.safe))
	_glass = _finish(Color(_cfg.glass), 0.16, 0.28)
	_glass.emission_enabled = true
	_glass.emission = Color(_cfg.glass)
	_glass.emission_energy_multiplier = float(_cfg.dim)
	_marks = MeshInstance3D.new()
	_wave = MeshInstance3D.new()
	if stage == 0:
		_note = _ink(Color(_cfg.danger))
		_wave.material_override = _note
	for marker in [_marks, _wave]:
		marker.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_floor.add_child(marker)
		marker.hide()
	_intro = intro_s > 0.0
	if _intro:
		_voice("arrival", -1.0)
		_mist()
		if stage == 2:
			# Three hollow blows from below before the mould breaks through.
			var knocks := create_tween()
			for i in 2:
				knocks.tween_interval(intro_s * (0.21 if i == 0 else 0.13))
				knocks.tween_callback(_voice.bind("arrival", -2.0))
		var lead := create_tween()
		lead.tween_interval(intro_s * 0.66)
		lead.tween_callback(_burst)
	_dress()


func _voice(key: String, db: float) -> void:
	if not is_instance_valid(actor):
		return
	var at := actor.global_position
	if stage != 2 or key != "arrival":
		at += Vector3.UP * (1.52 if stage == 0 else 1.95)
	var sound := AudioDirector.play_3d(str(_spec[key]), at, db, 0.0)
	if sound != null:
		sound.pitch_scale *= float(_spec.pitch)


func _burst() -> void:
	if _ended or not is_instance_valid(actor):
		return
	_voice("echo", -3.0)
	_react()
	Effects.dust_puff(actor.global_position + Vector3.UP * 0.12, "stone", 6)
	_light.light_energy = 1.9


func _react() -> void:
	# Use the same local lamp response as ScareSpot. Do not change power,
	# navigation, Director budgets or player control on a replayed snapshot.
	var fear := get_tree().get_first_node_in_group(&"fear_director")
	if fear == null:
		return
	var deep := fear.get_parent()
	if not _steady and deep.has_method("shock") and bool(fear.mode().director):
		deep.shock(actor.global_position, float(_cfg.shock_s))
	var altar := deep.get_node_or_null("Bell_%d" % stage)
	if altar != null and is_instance_valid(altar.bell):
		var swing: Tween = altar.bell.create_tween().set_trans(Tween.TRANS_SINE)
		for a: float in [0.21, -0.12, 0.04, 0.0]:
			swing.tween_property(altar.bell, "rotation:z", a, 0.17)


func _mist() -> void:
	var count := roundi(float(_cfg.fog_count) * Effects.particles_k())
	if count < 1:
		return
	var fog := CPUParticles3D.new()
	fog.one_shot = true
	fog.amount = count
	fog.lifetime = 2.6
	fog.explosiveness = 0.65
	fog.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	fog.emission_sphere_radius = 0.44
	fog.direction = Vector3.UP
	fog.gravity = Vector3(0.1, 0.08, 0)
	fog.initial_velocity_min = 0.15
	fog.initial_velocity_max = 0.44
	fog.position.y = 0.34
	fog.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var ramp := Gradient.new()
	ramp.offsets = PackedFloat32Array([0.0, 0.23, 1.0])
	ramp.colors = PackedColorArray([Color.TRANSPARENT, Color.WHITE, Color.TRANSPARENT])
	fog.color_ramp = ramp
	var mat := _ink(Color(Color(_spec.light), 0.20))
	mat.vertex_color_use_as_albedo = true
	mat.albedo_texture = Snowfall.flake_texture()
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	var puff := QuadMesh.new()
	puff.size = Vector2(1.45, 0.88)
	puff.material = mat
	fog.mesh = puff
	_floor.add_child(fog)
	fog.finished.connect(fog.queue_free)
	fog.emitting = true


func apply_snapshot(info: Dictionary) -> void:
	if _ended:
		return
	var next := StringName(info.get("state", &"hunt"))
	if next in [&"arrival", &"arriving"]:
		return
	_intro = false
	_weak_open = bool(info.get("weak_open", next in [&"open", &"tell"]))
	_duration = maxf(0.01, float(info.get("duration", 1.0)))
	_age = maxf(0.0, _duration - float(info.get("remaining", _duration)))
	if _state == next:
		return
	_state = next
	_marks.hide()
	_wave.hide()
	if next in [&"tell", &"strike", &"open"]:
		_voice(String(next), -3.0)
	if next in [&"tell", &"strike"]:
		_mark(info)
	if next == &"strike":
		_react()
		Effects.dust_puff(actor.global_position, "stone", 5)
	if next == &"open":
		var target: Vector3 = info.get("weak_position", actor.global_position + Vector3.UP)
		if target.is_finite():
			Effects.nachtglas_spark(target, Vector3.UP)


func _process(dt: float) -> void:
	if _ended or _intro or not is_instance_valid(_floor):
		return
	_age += dt
	var t := clampf(_age / _duration, 0.0, 1.0)
	var show_weak := _weak_open
	var energy := float(_cfg.bright) if show_weak else float(_cfg.dim)
	if _state == &"tell":
		energy += t * 1.3
	_glass.emission_energy_multiplier = energy
	_light.global_position = actor.global_position + Vector3.UP * (1.42 if stage == 0 else 1.82)
	_light.light_color = Color(_cfg.glass) if show_weak else Color(_spec.light)
	_light.light_energy = energy * float(_cfg.fill) if actor.visible else 0.0
	if is_instance_valid(_moving):
		if stage == 0:
			_moving.rotation.x = -0.17 * sin(PI * t) if _state == &"tell" else 0.0
		elif stage == 1:
			_moving.rotation.z += dt * (5.2 if _state == &"tell" else 0.0 if show_weak else 0.55)
		else:
			_moving.rotation.z = sin(_age * 9.0) * (0.28 if _state == &"tell" else 0.04)
	if _marks.visible:
		var c := Color(_cfg.danger)
		c.a = 0.92 if _state == &"strike" else 0.44 + 0.45 * t
		_danger.albedo_color = c
	if _wave.visible:
		if stage == 2:
			_wave.scale = Vector3(maxf(t, 0.025), 1, maxf(t, 0.025))
		elif stage == 0:
			# A note hits the full aisle at once. Show the second at the exact
			# combat offset, including on a peer that joined between notes.
			var since := t - _pulse_fraction if t >= _pulse_fraction else t
			var alpha := 0.28 if _steady else clampf(0.64 - since * 3.5, 0.0, 0.64)
			_note.albedo_color = Color(Color(_cfg.danger), alpha)
		else:
			_wave.position.z = -_radius * t


func end(won: bool) -> void:
	if _ended:
		return
	_ended = true
	set_process(false)
	if is_instance_valid(_pawl):
		_pawl.queue_free()
	if not is_instance_valid(_floor):
		return
	if won and is_instance_valid(actor) and actor.is_inside_tree():
		_voice("death", -1.0)
		_react()
		_marks.hide()
		_wave.hide()
		_floor.global_position = actor.global_position
		_mist()
		Effects.dirt_burst(_floor.global_position, "stone", 0.56, Vector3.UP, 7)
		# The echo owns the short release even if the actor despawns this frame.
		var release := _floor.create_tween().set_parallel()
		var delay := float(_cfg.death_s)
		if is_instance_valid(_gear) and _gear.is_inside_tree():
			# Keep live render instances in their original scenario during the
			# death transition. The shell copy shares its mesh and materials.
			var echo := _gear.duplicate(0) as Node3D
			_floor.add_child(echo)
			echo.global_transform = _gear.global_transform
			if is_instance_valid(_moving):
				_moving = echo.get_node_or_null(_gear.get_path_to(_moving)) as Node3D
			_gear.hide()
			_gear.queue_free()
			_gear = echo
			if stage == 0:
				release.tween_property(_gear, "scale:y", 0.04, delay * 0.8)
			elif stage == 1 and is_instance_valid(_moving):
				release.tween_property(_moving, "rotation:z", _moving.rotation.z - TAU * 2, delay).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
			elif stage == 2:
				release.tween_property(_gear, "rotation:x", -0.63, delay * 0.6)
			release.tween_property(_gear, "position:y", -1.05, delay).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		release.tween_property(_light, "light_energy", 0.0, delay)
		release.chain().tween_callback(_floor.queue_free)
	else:
		_floor.queue_free()
		if is_instance_valid(_gear):
			_gear.queue_free()
	_floor = null
	_gear = null


func _exit_tree() -> void:
	if is_instance_valid(_pawl):
		_pawl.queue_free()
	if is_instance_valid(_floor):
		_floor.queue_free()
	if is_instance_valid(_gear):
		_gear.queue_free()


func _ink(color: Color) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	return mat


func _finish(color: Color, roughness: float, metal: float) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.vertex_color_use_as_albedo = true
	mat.roughness = roughness
	mat.metallic = metal
	return mat

# Local -Z follows the attack direction frozen at the beginning of the tell.
func _mark(info: Dictionary) -> void:
	var origin: Vector3 = info.get("origin", actor.global_position)
	var heading: Vector3 = info.get("direction", Vector3.FORWARD)
	heading.y = 0
	_radius = float(info.get("radius", 0.0))
	if _radius <= 0.0 or not origin.is_finite() or heading.length_squared() < 0.001:
		return
	_floor.global_transform = Transform3D(Basis.looking_at(heading.normalized()), origin + Vector3.UP * float(_cfg.floor_lift))
	_wave.transform = Transform3D.IDENTITY
	_marks.show()
	_wave.visible = _state == &"strike"
	var layout := Vector4(_radius, float(info.half_width), float(info.safe_degrees), float(info.get("wave_width_m", 0.0)))
	if _layout.is_equal_approx(layout):
		return
	_layout = layout
	var marks := Kit.new()
	var wave := Kit.new()
	if stage == 2:
		var angle := deg_to_rad(float(info.safe_degrees))
		var width := float(info.get("wave_width_m", 0.0))
		for side: float in [-1.0, 1.0]:
			var edge := Vector3.FORWARD.rotated(Vector3.UP, side * angle)
			marks.beam("safe", edge * 0.18, edge * _radius, 0.046, 0.02)
			for i in 5:
				var tip := Vector3.FORWARD * (0.95 + i * 0.86)
				marks.beam("safe", tip, tip + Vector3(side * 0.22, 0, 0.19), 0.046)
		for step in 40:
			var a := Vector3.FORWARD.rotated(Vector3.UP, lerpf(angle, TAU - angle, step / 40.0))
			var b := Vector3.FORWARD.rotated(Vector3.UP, lerpf(angle, TAU - angle, (step + 1) / 40.0))
			for r: float in [0.35, 0.68, 1.0]:
				var d := _radius * r
				marks.quad("fire", a * d, b * d, b * (d - 0.05), a * (d - 0.05))
			wave.quad("fire", a * (_radius + width), b * (_radius + width), b * (_radius - width), a * (_radius - width))
	else:
		var w := float(info.half_width)
		for side: float in [-1.0, 1.0]:
			var edge := Vector3.RIGHT * w * side
			marks.beam("fire", edge, edge + Vector3.FORWARD * _radius, 0.05)
			for i in int(_radius):
				var start := edge + Vector3.FORWARD * (i + 0.2)
				marks.beam("fire", start, start + Vector3(-side * 0.25, 0, -0.25), 0.04)
		if stage == 0:
			_pulse_fraction = float(info.get("pulse_fraction", 0.5))
			wave.quad("fire", Vector3.RIGHT * w, Vector3.LEFT * w, Vector3(-w, 0, -_radius), Vector3(w, 0, -_radius))
		else:
			wave.beam("fire", Vector3.RIGHT * w, Vector3.LEFT * w, 0.16, 0.08)
			wave.beam("fire", Vector3(w, 0.53, 0), Vector3(-w, 0.53, 0), 0.024)
	_marks.mesh = _stamp(marks)
	_wave.mesh = _stamp(wave)


func _stamp(kit: Kit) -> ArrayMesh:
	var batch := kit.commit()
	var mesh: ArrayMesh = batch[0]
	for i in mesh.get_surface_count():
		mesh.surface_set_material(i, _safe if batch[1][i] == "safe" else _danger)
	return mesh


func _surface(key: String) -> Material:
	if key == "glass":
		return _glass
	if _finishes.has(key):
		return _finishes[key]
	var finish: Material
	if key == "clay":
		# Rough refractory plaster in model space, fixed to the moving mould.
		var clay := _finish(Color("bf7350"), 1.0, 0.0)
		const PLASTER := "res://assets/third_party/polyhaven/grey-plaster-03/textures/grey_plaster_03_"
		clay.albedo_texture = load(PLASTER + "albedo.png")
		clay.normal_texture = load(PLASTER + "normal.png")
		clay.normal_enabled = true
		clay.normal_scale = 1.2
		clay.roughness_texture = load(PLASTER + "orm.png")
		clay.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GREEN
		clay.uv1_triplanar = true
		clay.uv1_scale = Vector3.ONE * 1.15
		clay.cull_mode = BaseMaterial3D.CULL_DISABLED
		finish = clay
	elif key == "twine":
		finish = Kit.paint_material({"tint": Color("bb9160"), "rough": 0.95, "metal": 0.0,
			"tex_scale": 6.0, "chips": 0.0, "bump": 0.48, "grime": 0.42})
	else:
		var bronze := key == "bronze"
		finish = Kit.paint_material({"tint": Color("ac7443") if bronze else Color("554f4d"),
			"rough": 0.65 if bronze else 0.78, "metal": 0.67, "grime": 0.69, "tex_scale": 2.45,
			"chips": 0.65, "bump": 0.53, "streaks": 0.62, "crosses": 0.0})
	_finishes[key] = finish
	return finish


func _piece(kit: Kit, parent: Node3D, label: String) -> MeshInstance3D:
	var batch := kit.commit()
	var mesh: ArrayMesh = batch[0]
	for i in mesh.get_surface_count():
		mesh.surface_set_material(i, _surface(batch[1][i]))
	var out := MeshInstance3D.new()
	out.name = label
	out.mesh = mesh
	out.layers = PersonRig.CHAR_LAYER
	parent.add_child(out)
	return out


func _dress() -> void:
	var visual: MeshInstance3D = actor.body_mesh()
	var anchor: Node3D
	if actor is Screamer:
		anchor = actor.bone_attachment("Chest")
		# The special spawn bypasses Zombie._apply_kind and leaves the Suited
		# visor visible over the performer. Its display signal also hides the pack.
		var visor := actor._kind_nodes.get("suit") as Node3D
		if visor != null:
			visor.hide()
		if actor._throat != null:
			actor._throat.hide()
	elif actor is Foreman:
		anchor = actor.get_node_or_null("Pivot") as Node3D
		if actor._cast_rig != null:
			visual = actor._cast_rig.get_child(0) as MeshInstance3D
		# Preserve the existing hitbox and animation carriers. Only strip
		# the drill geometry and rival weak-spot light on these unique actors.
		actor._drill.hide()
		actor._core_light.get_parent().hide()
		actor._headlamp.hide()
		if stage == 2:
			for link: Node3D in actor._chain:
				link.hide()
	if anchor == null:
		return
	if visual != null:
		var id := str(_spec.stand_in)
		var model := Cast.assemble(id, id, str(_spec.build))
		if model != null:
			visual.mesh = model
	_gear = Node3D.new()
	_gear.name = "BellHarness"
	anchor.add_child(_gear)
	if stage == 0:
		_cantor()
	elif stage == 1:
		_warden()
	else:
		_toll()


func _cantor() -> void:
	# Uneven eyes of waxed cord loop above the yoke. The tips lag behind
	# the singer's intake, while the clapper stays on the throat hitbox.
	_moving = Node3D.new()
	_gear.add_child(_moving)
	var rope := Kit.new()
	rope.shade_y = Vector2(-0.19, 0.45)
	for side: float in [-1.0, 1.0]:
		for i in 4:
			var x := side * (0.15 + i * 0.086)
			var h := 0.58 - 0.07 * i + 0.075 * sin(i * 4.0 + side)
			var z := 0.12 + 0.028 * i
			var path := PackedVector3Array()
			for j in 14:
				var a := TAU * j / 14.0
				var f := (1.0 + cos(a)) * 0.5
				path.append(Vector3(lerpf(side * 0.08, x, f) + sin(a) * 0.065,
						lerpf(-0.17, h, f), z + sin(2.0 * a) * 0.025))
			rope.tint = Color.WHITE.darkened(0.1 * (i % 3))
			rope.tube("twine", path, 0.022, 6, true)
		rope.tube("twine", PackedVector3Array([
			Vector3(0.10 * side, -0.15, 0.16), Vector3(0.17 * side, 0.25, 0.13),
			Vector3(0.14 * side, 0.32, 0), Vector3(0.11 * side, 0.25, -0.15),
			Vector3(0, 0.19, -0.18)]), 0.022)
	for j in 3:
		rope.tube("twine", PackedVector3Array([
			Vector3(-0.09, -0.1, 0.16), Vector3(-0.2, 0.01, 0),
			Vector3(-0.13, 0.0, -0.13), Vector3(0.0, -0.035 * j, -0.18),
			Vector3(0.13, 0.05, -0.13), Vector3(0.19, 0.02, 0),
			Vector3(0.09, -0.12, 0.16)]), 0.015, 5)
	_piece(rope, _moving, "WaxedBelfryLines")
	var knot := Kit.new()
	knot.lathe("bronze", Vector3.ZERO, Vector3.UP, PackedVector2Array([
		Vector2(0, -0.08), Vector2(0.073, -0.05), Vector2(0.062, 0.005),
		Vector2(0.025, 0.05), Vector2(0.036, 0.068), Vector2(0, 0.08)]), 9)
	knot.ring("bronze", Vector3(0, 0.064, 0.015), Vector3(0, 0.064, -0.015), 0.042, 0.025, 10)
	knot.cyl("glass", Vector3(0, -0.026, -0.048), Vector3(0, -0.026, -0.096), 0.051, 0.026, 7)
	_piece(knot, _gear, "ThroatKnot").position = Vector3(0, 0.274, -0.162)


func _warden() -> void:
	var cradle := Kit.new()
	var hub := Vector3(0.80, 2.51, -0.24)
	for x: float in [-0.30, 0.30]:
		cradle.beam("iron", Vector3(x, 1.73, -0.41), hub, 0.085)
		cradle.beam("bronze", Vector3(x, 1.74, -0.46), hub, 0.025)
	cradle.cyl("iron", hub + Vector3.BACK * 0.61, hub + Vector3.FORWARD * 0.23, 0.094, 0.094, 12)
	cradle.tube("iron", PackedVector3Array([hub + Vector3(-0.37, 0.08, 0.0),
		hub + Vector3(-0.32, -0.26, -0.12), Vector3(0.66, 1.54, -0.5),
		Vector3(0.9, 1.38, -0.48), Vector3(1.17, 1.67, -0.38), hub + Vector3(0.37, 0, 0)]), 0.035)
	_piece(cradle, _gear, "Cradle")
	var wheel := Kit.new()
	for z: float in [-0.15, 0.09]:
		wheel.ring("iron", Vector3.BACK * z, Vector3.BACK * (z + 0.046), 0.425, 0.333, 28)
	for i in 6:
		var a := TAU * i / 6.0
		var ray := Vector3(cos(a), sin(a), 0)
		wheel.beam("iron", Vector3.FORWARD * 0.09, ray * 0.39 + Vector3.FORWARD * 0.09, 0.065)
		wheel.bolt("bronze", ray * 0.38 + Vector3.FORWARD * 0.155, Vector3.FORWARD, 0.031)
	for i in 18:
		var a := TAU * i / 18.0
		var ray := Vector3(cos(a), sin(a), 0)
		wheel.box("bronze", ray * 0.441 + Vector3.FORWARD * 0.128, Vector3(0.062, 0.055, 0.055), Basis(Vector3.BACK, a + 0.29))
	var coil := PackedVector3Array()
	for i in 81:
		var a := TAU * i / 16.0
		coil.append(Vector3(0.367 * cos(a), 0.367 * sin(a), -0.09 + 0.00215 * i))
	wheel.tube("bronze", coil, 0.02, 5)
	wheel.ring("bronze", Vector3.FORWARD * 0.155, Vector3.FORWARD * 0.214, 0.144, 0.089, 12)
	_moving = _piece(wheel, _gear, "WindingDrum")
	_moving.position = hub
	# Sibling of the old core under the arm. Keep the live animated collider.
	var f := actor as Foreman
	var pawl := Kit.new()
	pawl.beam("bronze", Vector3(0, 0.60, -0.21), Vector3(0, 0, -0.17), 0.11)
	pawl.ring("iron", Vector3.ZERO, Vector3.FORWARD * 0.18, 0.22, 0.14, 10)
	pawl.cyl("glass", Vector3.FORWARD * 0.09, Vector3.FORWARD * 0.24, 0.145, 0.071, 7)
	_pawl = _piece(pawl, f._arm_r, "WindingPawl")
	_pawl.position = (f._core_light.get_parent() as Node3D).position


# Clay voussoirs of the split mould. A permanent missing section leaves the
# moving clapper and the chest hitbox visible even between exposure windows.
func _plate(angle: float, y: float, radius: float) -> Vector3:
	return Vector3(sin(angle) * radius, y, -cos(angle) * radius * 0.84)


func _toll() -> void:
	var shell := Kit.new()
	shell.shade_y = Vector2(0.94, 2.35)
	for i in 12:
		var a := lerpf(0.35, TAU - 0.35, i / 12.0) + 0.022
		var b := lerpf(0.35, TAU - 0.35, (i + 1) / 12.0) - 0.022
		var bottom := 0.94 + 0.075 * sin(i * 2.1)
		var top := 2.39 + 0.035 * cos(i * 2.0)
		shell.tint = Color.WHITE.darkened(0.08 * (i % 4))
		var profile := [Vector2(0.97, bottom), Vector2(0.91, 1.1), Vector2(0.71, 1.48),
			Vector2(0.64, 1.86), Vector2(0.71, 2.23), Vector2(0.56, top)]
		for j in profile.size() - 1:
			var p: Vector2 = profile[j]
			var q: Vector2 = profile[j + 1]
			var l := _plate(a, p.y, p.x)
			var r := _plate(b, p.y, p.x)
			var u := _plate(a, q.y, q.x)
			var v := _plate(b, q.y, q.x)
			shell.quad("clay", l, u, v, r)
			shell.quad("clay", l, l * Vector3(0.91, 1, 0.91), u * Vector3(0.91, 1, 0.91), u)
			shell.beam("bronze", l, u, 0.042)
			if j == 0 or j == 3:
				shell.beam("bronze", l, r, 0.06)
				var n := _plate(a, 0, 1).normalized()
				shell.bolt("iron", l + n * 0.036, n, 0.034)
		var seam := _plate((a + b) / 2.0, 1.1, 0.895)
		shell.beam("iron", _plate(a, 1.34, 0.80), seam, 0.014)
		shell.beam("iron", seam, _plate(b - 0.09, bottom, 0.976), 0.015)
	shell.beam("bronze", Vector3(-0.44, 2.38, -0.46), Vector3(0.44, 2.38, -0.46), 0.095)
	_piece(shell, _gear, "SplitFoundryMould")
	var clapper := Kit.new()
	clapper.lathe("bronze", Vector3.ZERO, Vector3.DOWN, PackedVector2Array([
		Vector2(0.085, 0), Vector2(0.05, 0.21), Vector2(0.145, 0.32),
		Vector2(0.16, 0.42), Vector2(0.105, 0.52), Vector2(0.035, 0.54),
		Vector2(0.04, 0.68), Vector2(0, 0.7)]), 14)
	clapper.cyl("glass", Vector3(0, -0.38, -0.095), Vector3(0, -0.38, -0.22), 0.12, 0.06, 7)
	_moving = _piece(clapper, _gear, "BuriedClapper")
	_moving.position = Vector3(0, 2.38, -0.5)
