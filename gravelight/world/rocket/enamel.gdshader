// Weathered black and ivory paint. All UVs travel with the set piece.
// Packed noise is shared with the sky. No time, screen reads or additional passes.
shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform sampler2D weather : repeat_enable, filter_linear_mipmap;
uniform vec3 enamel : source_color = vec3(0.78, 0.76, 0.68);
uniform float grime : hint_range(0.0, 1.0) = 0.53;
uniform float wetness : hint_range(0.0, 1.0) = 0.13;
uniform float frost : hint_range(0.0, 1.0) = 0.17;
uniform bool flat_piece = false;

float seam(float d, float width, float aa) {
	return 1.0 - smoothstep(max(0.0, width - aa), width + aa, d);
}

void fragment() {
	// UV.x wraps once on the curved surface. Repeat an integral number of tiles across
	// the join so neither the paint nor the scratches jump over the seam.
	vec2 p = flat_piece ? UV : UV * vec2(5.2, 1.0);
	vec2 tile = flat_piece ? UV * 0.48 : vec2(UV.x * 2.0, UV.y * 0.41);
	vec3 field = texture(weather, tile).rgb;
	vec3 streak = texture(weather, tile * vec2(7.0, 0.37) + vec2(0.21, 0.5)).rgb;
	vec3 grain = texture(weather, tile * 4.0 + 0.32).rgb;
	float px = max(0.0006, max(fwidth(p.x), fwidth(p.y)) * 0.55);
	float close = 1.0 - smoothstep(0.022, 0.092, px);
	float y = p.y;
	float course = flat_piece ? 0.64 : 1.5;
	float across = flat_piece ? 0.6 : 0.65;
	float origin = flat_piece ? 0.18 : 0.4;
	vec2 panel = fract((p - vec2(0.0, origin)) / vec2(across, course));
	vec2 d = min(panel, 1.0 - panel) * vec2(across, course);
	float join = min(d.x, d.y);
	float line = seam(join, 0.0048, px) * close;
	float band = seam(d.y, 0.030, px) * (1.0 - smoothstep(0.045, 0.14, px));
	// Two rows of small pressed dots become a continuous paint edge before
	// they get smaller than a pixel.
	vec2 stud = vec2((fract(p.x / (across / 8.0) + 0.5) - 0.5) * (across / 8.0), d.y - 0.025);
	float rivet = seam(length(stud), 0.009, px) * (1.0 - smoothstep(0.005, 0.021, px));
	float rim = max(UV2.y, seam(abs(join - 0.010), 0.003, px) * close);
	float chip = smoothstep(0.55, 0.78, grain.g * 0.58 + field.b * 0.42);
	float edge = clamp((rim + band * 0.40) * (0.25 + 2.7 * chip) + rivet, 0.0, 1.0);
	float runs = smoothstep(0.41, 0.76, streak.g + 0.17 * (grain.r - 0.5));
	float dirt = grime * (0.23 * field.r + 0.33 * runs + 0.55 * (1.0 - smoothstep(0.0, 2.1, y)));
	float stain = smoothstep(0.54, 0.88, streak.r + 0.22 * field.g) * exp(-d.y * 4.0);
	vec3 base = enamel * (0.9 + 0.19 * field.g + 0.11 * (grain.b - 0.5));
	base = mix(base, vec3(0.081, 0.063, 0.045), dirt * 0.69 + 0.21 * stain);
	base = mix(base, vec3(0.22, 0.225, 0.21), edge * 0.78);
	float ice = frost * smoothstep(0.57, 0.88, streak.g + grain.b * 0.15) * (0.055 + 0.28 * rim + 0.18 * band);
	ALBEDO = mix(base, vec3(0.57, 0.62, 0.68), ice) * (1.0 - 0.57 * line);
	ROUGHNESS = clamp(0.56 + 0.27 * field.b + 0.13 * dirt - wetness * runs - 0.16 * edge, 0.45, 0.94);
	METALLIC = 0.13 + 0.60 * edge;
	// Screen derivatives of the shallow relief. Flutter fades out at distance.
	float height = (rivet * 0.003 - line * 0.004 + band * 0.002 + grain.b * 0.00048) * close;
	vec3 dx = dFdx(VERTEX);
	vec3 dy = dFdy(VERTEX);
	vec3 a = cross(dy, NORMAL);
	vec3 b = cross(NORMAL, dx);
	float det = dot(dx, a);
	vec3 slope = (a * dFdx(height) + b * dFdy(height)) * sign(det) / max(abs(det), 0.0000001);
	NORMAL = normalize(NORMAL - slope);
}
