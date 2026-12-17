extends RefCounted
## A shared rim pass on the pickup itself. Default depth testing keeps walls opaque.
## It fades away beyond the immediate search area and never edits imported surfaces.

const PROFILE := "res://data/gravelight/crossroads.json"
const GROUP := &"objective_parts"
static var _rim: ShaderMaterial


static func set_live(part: Node3D, on: bool, single_mesh: MeshInstance3D = null) -> void:
	if on:
		if not part.is_in_group(GROUP):
			part.add_to_group(GROUP)
		if _rim == null:
			_rim = _make_rim()
	elif part.is_in_group(GROUP):
		part.remove_from_group(GROUP)
	else:
		return
	if single_mesh != null:
		_apply(single_mesh, on)
		return
	for child: Node in part.find_children("*", "MeshInstance3D", true, false):
		if not child.has_meta(&"objective_base"):
			_apply(child as MeshInstance3D, on)


static func _apply(mesh: MeshInstance3D, on: bool) -> void:
	if on and mesh.material_overlay == null:
		mesh.material_overlay = _rim
	elif not on and mesh.material_overlay == _rim:
		mesh.material_overlay = null


static func _make_rim() -> ShaderMaterial:
	var shader := Shader.new()
	shader.code = """
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_back;
uniform float strength : hint_range(0.0, 1.0);
uniform vec2 fade_range;
void fragment() {
	float rim = 1.0 - clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	float fade = 1.0 - smoothstep(fade_range.x, fade_range.y, length(VERTEX));
	ALBEDO = vec3(1.0, 0.64, 0.23);
	ALPHA = strength * fade * (0.1 + 0.9 * rim * rim);
}
"""
	var material := ShaderMaterial.new()
	material.shader = shader
	var profile: Dictionary = GLData.load_json(PROFILE).quest
	material.set_shader_parameter(&"strength", profile.strength)
	material.set_shader_parameter(&"fade_range", Vector2(profile.fade_from_m,profile.fade_end_m))
	return material
