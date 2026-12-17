extends RefCounted
## A shared rim pass on the pickup itself. Default depth testing keeps walls opaque.
## It fades away beyond the immediate search area and never edits imported surfaces.

const STRENGTH := 0.55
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
void fragment() {
	float rim = 1.0 - clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	float fade = 1.0 - smoothstep(7.0, 22.0, length(VERTEX));
	ALBEDO = vec3(1.0, 0.64, 0.23);
	ALPHA = strength * fade * (0.1 + 0.9 * rim * rim);
}
"""
	var material := ShaderMaterial.new()
	material.shader = shader
	material.set_shader_parameter(&"strength", STRENGTH)
	return material
