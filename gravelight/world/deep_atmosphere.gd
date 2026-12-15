extends RefCounted
## The Deep is generated after the inn's static batches. Keep wall occluders, working lights
## and particles under each bay so floor visibility and the normal render budgets still apply.
## The generator owns this helper. No per-light processing and no new gameplay timers.

const WORK_BAYS := ["Brine Cistern", "Pump Hall", "The Bottom"]
const WETNESS := {
	"brick_cellar": 0.28, "cellar_stone": 0.36, "cellar_floor": 0.45,
	"m1_rock": 0.21, "m1_rock_floor": 0.37, "m2_bunker_wet": 0.59, "m2_floor_wet": 0.67,
}
const NEAR_M := 11.0
const MOTES := &"LampDust"
const STEAM := &"ValveSteam"
const DRIPS := &"PipeDrips"

var _materials := {}
var _spots: Array[SpotLight3D] = []
var _emitters: Array[GPUParticles3D] = []


## One occluder per bay. Only the solid sections between the lintels are eligible.
## Local +Z points out of the bay. Stay inside the wall thickness and clear of every opening.
## In particular the collision slab across a climbing shaft must never occlude its landing.
class Walls:
	var points := PackedVector3Array()
	var indices := PackedInt32Array()

	func side(xf: Transform3D, span: float, depth: float, opening: float, height: float) -> void:
		if opening == 0.0:
			_panel(xf, -span, span, depth, height)
		else:
			_panel(xf, -span, -opening, depth, height)
			_panel(xf, opening, span, depth, height)

	func _panel(xf: Transform3D, left: float, right: float, depth: float, height: float) -> void:
		var i := points.size()
		var z := depth - 0.12
		points.append(xf * Vector3(left + 0.04, 0.04, z))
		points.append(xf * Vector3(right - 0.04, 0.04, z))
		points.append(xf * Vector3(right - 0.04, height - 0.04, z))
		points.append(xf * Vector3(left + 0.04, height - 0.04, z))
		indices.append_array(PackedInt32Array([i, i + 1, i + 2, i, i + 2, i + 3]))

	func attach(cell: Node3D) -> void:
		if points.is_empty():
			return
		var surface := ArrayOccluder3D.new()
		surface.set_arrays(points, indices)
		var node := OccluderInstance3D.new()
		# OcclusionWalls rebuilds only its own ShadowProxy children. The viewport
		# switch still owns activation for the active LOD, camera and RenderTune.
		node.name = "MineWalls"
		node.occluder = surface
		cell.add_child(node)


## Materials authored for the inn's cellar or surface put every mine wall below the
## grime band. Rebase the triplanar mask at the room floor. Share a variant across a
## whole storey without mutating the global library or overriding procedural fallbacks.
func finish_batches(art: Node3D, floor_y: float) -> void:
	for child: Node in art.get_children():
		var mesh := child as MeshInstance3D
		if mesh == null:
			continue
		var mat := mesh.material_override as ShaderMaterial
		if mat == null or not mat.resource_name.begins_with("lib_"):
			continue
		var key := mat.resource_name.trim_prefix("lib_")
		if not WETNESS.has(key):
			continue
		var id := "%s/%d" % [key, int(floor_y)]
		if not _materials.has(id):
			_materials[id] = MaterialLibrary.build(key, {"grime_floor_y": floor_y, "wetness": WETNESS[key]})
		if _materials[id] != null:
			mesh.material_override = _materials[id]
		# The map's existing SDFGI and SSIL remain controlled by GLSettings.
		mesh.gi_mode = GeometryInstance3D.GI_MODE_STATIC


## Dress existing work surfaces and leaks before Props.bake combines each material.
static func dress(art: Node3D, title: String) -> void:
	match title:
		"Tally Room", "Survey Office":
			var desk := Vector3(-2.4, 1.03, -3.0)
			# The interactive letter and field case need the right half of the desk.
			PropsStory.mug(art, desk + Vector3(-0.82, 0, -0.32))
			if title == "Tally Room":
				PropsStory.mess_tin(art, desk + Vector3(-0.82, 0, 0.16), 18)
			else:
				PropsStory.map_case(art, desk + Vector3(-0.76, 0, 0.10), 0)
			Props.obox(art, Vector3(-2.4, 1.98, -3.753), Vector3(1.77, 1.16, 0.027), "beam")
			PropsStory.stain(art, Vector3(-3.31, 0.18, -3.755), Vector3(-1.46, 1.32, -3.751), "grime")
		"Pump Hall", "Switch House":
			# The gauges and handwheels used to float in front of the tanks.
			for x: float in [-3.0, -2.0]:
				Props.pipe(art, Vector3(x, 1.63, -2.43), Vector3(x, 1.63, -2.31), 0.065, "iron")
				Props.pipe(art, Vector3(x, 0.95, -2.44), Vector3(x, 0.95, -2.25), 0.052, "rust")
			PropsStory.stain(art, Vector3(-3.46, 0.06, -3.755), Vector3(-1.62, 2.78, -3.751), "water_stain")
			if title == "Switch House":
				Props.cyl(art, Vector3(-2, 2.66, 0.72), 0.157, 0.08, "rust", Vector3(90, 0, 0))
				Props.puddle(art, Vector3(-2, 0, 0.72), 1.22, 0.69, 23)
			else:
				Props.puddle(art, Vector3(-1.66, 0, -2.03), 0.95, 0.59, -35)
		"Rail Gallery":
			PropsStory.stain(art, Vector3(-2.9, 0.04, 3.75), Vector3(2.63, 0.72, 3.754), "grime")
		"Brine Cistern":
			PropsStory.stain(art, Vector3(-3.36, 0.10, -3.755), Vector3(-1.74, 1.23, -3.751), "water_stain")


func install(cell: Node3D, title: String, lantern: OmniLight3D) -> void:
	if title in WORK_BAYS:
		# A short shadowed cone on an existing practical. Its entire footprint
		# stays inside this room. Only the diffuse spill belongs to the omni.
		var light := SpotLight3D.new()
		light.name = "WorkCone"
		light.position = Vector3.DOWN * 0.22
		light.rotation_degrees.x = -90.0
		light.spot_angle = 29.0
		light.spot_angle_attenuation = 1.4
		light.spot_range = 3.45
		light.light_color = lantern.light_color
		light.light_indirect_energy = 0.12
		light.light_volumetric_fog_energy = 3.1
		light.shadow_enabled = true
		light.distance_fade_enabled = true
		light.distance_fade_begin = 7.5
		light.distance_fade_shadow = 6.5
		light.distance_fade_length = 3.0
		light.visible = false
		lantern.add_child(light)
		_spots.append(light)
		_emitter(cell, MOTES, lantern.position + Vector3.DOWN * 1.5, 18, 5.4, Vector2(0.013, 0.013))
	elif title == "Switch House":
		_emitter(cell, DRIPS, Vector3(-2, 2.505, 0.72), 1, 0.72, Vector2(0.02, 0.079))
	if title == "Pump Hall":
		_emitter(cell, STEAM, Vector3(-2, 0.95, -2.235), 7, 1.38, Vector2(0.31, 0.24))


func _emitter(cell: Node3D, kind: StringName, at: Vector3, amount: int, life: float, size: Vector2) -> void:
	var p := GPUParticles3D.new()
	p.name = kind
	p.emitting = false
	p.position = at
	p.amount = amount
	p.lifetime = life
	p.local_coords = true
	p.fixed_fps = 24
	p.visibility_aabb = AABB(Vector3(-1, -2.7, -1), Vector3(2, 4.9, 2.5))
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	var pm := ParticleProcessMaterial.new()
	var tint := Color(0.85, 0.81, 0.69, 0.45)
	match kind:
		MOTES:
			pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
			pm.emission_box_extents = Vector3(0.49, 0.64, 0.49)
			pm.direction = Vector3.UP
			pm.spread = 170.0
			pm.initial_velocity_min = 0.01
			pm.initial_velocity_max = 0.045
			pm.gravity = Vector3(0, -0.006, 0)
		DRIPS:
			tint = Color(0.66, 0.76, 0.83, 0.75)
			pm.direction = Vector3.DOWN
			pm.spread = 0.0
			pm.gravity = Vector3(0, -9.8, 0)
		STEAM:
			tint = Color(0.65, 0.71, 0.74, 0.23)
			pm.direction = Vector3.BACK
			pm.spread = 14.0
			pm.initial_velocity_min = 0.32
			pm.initial_velocity_max = 0.65
			pm.gravity = Vector3(0.18, 0.74, 0)
			pm.scale_min = 0.64
			pm.scale_max = 1.4
	var ramp := Gradient.new()
	ramp.offsets = PackedFloat32Array([0, 0.13, 0.62, 1])
	ramp.colors = PackedColorArray([Color(1, 1, 1, 0), Color.WHITE, Color.WHITE, Color(1, 1, 1, 0)])
	var gradient := GradientTexture1D.new()
	gradient.gradient = ramp
	pm.color_ramp = gradient
	p.process_material = pm
	var mat := StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat.vertex_color_use_as_albedo = true
	mat.albedo_color = tint
	mat.albedo_texture = Snowfall.flake_texture()
	mat.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_ALPHA
	mat.distance_fade_min_distance = 0.22
	mat.distance_fade_max_distance = 0.62
	var quad := QuadMesh.new()
	quad.size = size
	quad.material = mat
	p.draw_pass_1 = quad
	cell.add_child(p)
	_emitters.append(p)


static func comfort() -> bool:
	return bool(GLSettings.values.get("reduce_motion", false)) or \
		bool(GLSettings.values.get("reduce_camera_motion", false)) or \
		str(GLSettings.values.get("camera_sway", "full")) != "full"


## Local visual modulation only. The mine's power, blackout wave, shock and lamp minima
## remain owned by InnDeep. No gameplay random numbers are consumed by this pass.
static func wobble(now: float, at: Vector3, steady: bool) -> float:
	if steady:
		return 1.0
	var phase := at.x * 17.3 + at.z * 8.5
	return clampf(FlickerLight.wobble(now * 6.0 + phase, 0.039, 0.42, 0.05), 0.918, 1.05)


## Called by InnDeep's existing 150 ms visibility pulse, including the last one on exit.
func refresh(eye: Vector3, powered: bool, steady: bool) -> void:
	var quality := Effects.quality()
	var density := Effects.particles_k()
	var compat := GLSettings.is_compat()
	for spot: SpotLight3D in _spots:
		var lamp := spot.get_parent() as OmniLight3D
		var near := lamp.is_visible_in_tree() and eye.distance_squared_to(spot.global_position) < NEAR_M * NEAR_M
		spot.visible = near and not compat
		if spot.visible:
			spot.light_energy = lamp.light_energy * 0.28
	for p: GPUParticles3D in _emitters:
		var active := not steady and not compat and p.is_visible_in_tree() and density > 0.0 \
			and eye.distance_squared_to(p.global_position) < NEAR_M * NEAR_M
		if p.name == STEAM:
			active = active and powered and bool(quality.get("smoke", true))
		if active:
			var k := float(quality.get("motes", 1.0)) if p.name == MOTES else density
			p.amount_ratio = clampf(k, 0.0, 1.0)
		if p.emitting != active:
			p.emitting = active
