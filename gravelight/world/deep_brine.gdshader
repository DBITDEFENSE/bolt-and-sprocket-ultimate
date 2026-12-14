shader_type spatial;
render_mode cull_back, depth_draw_opaque, diffuse_burley, specular_schlick_ggx;

// Low swells from the pump, punctuated by drips from the gallery ceiling.
// World-space phases keep highlights anchored when the player turns.
varying vec2 basin;

void vertex() {
	basin = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz - vec2(10.68, 18.0);
}

vec2 drip(vec2 p, float clock) {
	float radius = length(p);
	float age = mod(clock, 3.8);
	float offset = radius - age * 0.74;
	float envelope = smoothstep(0.0, 0.14, age) * (1.0 - smoothstep(0.6, 2.9, age));
	return (p / max(radius, 0.001)) * sin(offset * 36.0) * exp(-offset * offset * 6.0) * envelope;
}

void fragment() {
	vec2 p = basin;
	vec2 slope = vec2(sin(6.2 * p.x + 2.5 * p.y + TIME), cos(8.0 * p.y - TIME * 1.3)) * 0.022;
	slope += (drip(p - vec2(0.7, -1.7), TIME) + drip(p + vec2(1.6, -0.8), TIME + 1.9)) * 0.082;
	NORMAL = normalize(mat3(VIEW_MATRIX) * vec3(slope.x, 1.0, slope.y));
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	float crest = smoothstep(0.033, 0.1, length(slope));
	ALBEDO = mix(vec3(0.035, 0.124, 0.131), vec3(0.11, 0.26, 0.28), rim);
	ROUGHNESS = 0.24;
	SPECULAR = 0.45;
	EMISSION = vec3(0.045, 0.115, 0.14) * (0.55 * rim + crest * 0.7);
	ALPHA = 0.53 + 0.24 * rim;
}
