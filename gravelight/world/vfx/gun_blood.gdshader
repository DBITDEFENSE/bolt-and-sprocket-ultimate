shader_type spatial;
// T-386: blood on the gun and the melee weapon in the player's own hands (GunBlood, docs/u28/t386_gore.md). An overlay
// (GeometryInstance3D.material_overlay) on every viewmodel mesh, so it works on every gun whatever its own material
// (the GLB weapon shader, the greybox parts, the kit models, the knife): the same geometry drawn once more, blood
// where there is blood, nothing elsewhere. GunBlood takes the overlay off when the weapon is clean (no cost then).
// Spatter in object space (the mesh's own scale taken out, as the arms shader does), so it stays on the steel as the
// gun moves; more of it toward the muzzle (eye distance near_m .. far_m); never in the middle of the screen, where
// the sights are (clear_radius, a fraction of the screen height). Wet it is dark red and glossy; it dries to a matte
// brown crust.
render_mode blend_mix, depth_draw_never, cull_back, diffuse_burley, specular_schlick_ggx;

uniform float amount = 0.0;          // 0..1, GunBlood
uniform float dry = 0.0;             // 0 fresh .. 1 dried
uniform vec3 wet_color : source_color = vec3(0.24, 0.012, 0.014);
uniform vec3 dry_color : source_color = vec3(0.09, 0.03, 0.02);
uniform float cover = 0.8;           // the share of the surface at amount 1
uniform float scale = 16.0;          // spatter repeats per metre
uniform float near_m = 0.2;
uniform float far_m = 0.75;
uniform float clear_radius = 0.13;
uniform float clear_soft = 0.07;
uniform float eye_scale = 1.0;       // 1 / the viewmodel rig's shrink toward the eye (GunBlood.set_eye_scale)

varying vec3 v_p;

float bh(vec3 p) {
	return fract(sin(dot(p, vec3(127.1, 311.7, 74.7))) * 43758.5453);
}

float vnoise(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(bh(i), bh(i + vec3(1, 0, 0)), f.x), mix(bh(i + vec3(0, 1, 0)), bh(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(bh(i + vec3(0, 0, 1)), bh(i + vec3(1, 0, 1)), f.x), mix(bh(i + vec3(0, 1, 1)), bh(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}

void vertex() {
	vec3 s = vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), length(MODEL_MATRIX[2].xyz));
	v_p = VERTEX * s * eye_scale;
}

void fragment() {
	float front = smoothstep(near_m, far_m, -VERTEX.z * eye_scale);   // the muzzle end is further from the eye
	float c = clamp(amount, 0.0, 1.0) * cover * mix(0.55, 1.0, front);
	// blots, broken edges, and fine flecks thrown along the steel
	float n = vnoise(v_p * scale) * 0.62 + vnoise(v_p * scale * 2.9 + 7.1) * 0.38;
	// round two: soft, broken edges (the edge wanders with a fine noise and fades over a wide ramp), not hard
	// stickers; the coverage stays what the amounts give
	float grain = vnoise(v_p * scale * 5.3 + 1.7);
	float blot = smoothstep(1.0 - c, 1.0 - c + 0.12, n + (grain - 0.5) * 0.14);
	float fleck = smoothstep(0.93 - c * 0.25, 0.95 - c * 0.25, vnoise(v_p * scale * 7.0 + 3.3)) * step(0.02, c);
	float m = max(blot, fleck * mix(0.4, 1.0, front));
	vec2 sc = (SCREEN_UV - 0.5) * vec2(VIEWPORT_SIZE.x / max(1.0, VIEWPORT_SIZE.y), 1.0);
	m *= smoothstep(clear_radius, clear_radius + clear_soft, length(sc));
	float thick = smoothstep(1.0 - c, 1.0 - c * 0.4, n);
	// deep red, darker where it is thick, mottled; it dries toward brown-black (dry_color)
	vec3 col = mix(wet_color, dry_color, dry) * mix(1.1, 0.6, thick) * (0.8 + 0.4 * grain);
	ALBEDO = col;
	ALPHA = m * mix(0.95, 0.85, dry);
	ROUGHNESS = mix(0.22, 0.85, dry);   // wet: a highlight from the scene's lights; dry: matte crust
	SPECULAR = mix(0.55, 0.2, dry);
	METALLIC = 0.0;
}
