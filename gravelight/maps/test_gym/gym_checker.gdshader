shader_type spatial;
render_mode cull_back, diffuse_burley, specular_disabled;
// T-357: the Gun Feel Gym's grey checker. World-space, so a box of any size reads in metres: `cell_m` checks and a
// darker line every `line_every_m` (and a thin line on every cell edge), projected along the dominant axis of the
// face's normal (floors, walls and roofs alike). Our own shader, no asset.
uniform vec3 color_a : source_color = vec3(0.5, 0.5, 0.52);
uniform vec3 color_b : source_color = vec3(0.42, 0.42, 0.44);
uniform vec3 line_color : source_color = vec3(0.18, 0.18, 0.2);
uniform float cell_m = 1.0;
uniform float line_every_m = 5.0;
uniform float line_width_m = 0.05;

varying vec3 wpos;
varying vec3 wnorm;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnorm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

float line_at(float v, float every, float width) {
	float m = mod(v + width * 0.5, every);
	return step(m, width);
}

void fragment() {
	vec3 n = abs(wnorm);
	vec2 uv;
	if (n.y >= n.x && n.y >= n.z) {
		uv = wpos.xz;
	} else if (n.x >= n.z) {
		uv = wpos.zy;
	} else {
		uv = wpos.xy;
	}
	vec2 cell = floor(uv / cell_m);
	float checker = mod(cell.x + cell.y, 2.0);
	vec3 col = mix(color_a, color_b, checker);
	float thin = max(line_at(uv.x, cell_m, line_width_m * 0.5), line_at(uv.y, cell_m, line_width_m * 0.5));
	col = mix(col, col * 0.78, thin);
	float bold = max(line_at(uv.x, line_every_m, line_width_m), line_at(uv.y, line_every_m, line_width_m));
	col = mix(col, line_color, bold);
	ALBEDO = col;
	ROUGHNESS = 0.9;
}
