shader_type spatial;
render_mode depth_draw_never, specular_disabled;
uniform bool ember_patch = false;
varying vec2 site;

void vertex() {
	site = ember_patch ? VERTEX.xz * 8.0 : VERTEX.xz + vec2(0.0, 9.0);
}

float grains(vec2 p) {
	vec3 r = fract(p.xyx * vec3(0.1031, 0.1030, 0.0973));
	r += dot(r, r.yzx + 33.33);
	return fract((r.x + r.y) * r.z);
}

float mud(vec2 p) {
	vec2 i = floor(p);
	vec2 f = smoothstep(vec2(0.0), vec2(1.0), fract(p));
	return mix(mix(grains(i), grains(i + vec2(1,0)), f.x),
		mix(grains(i + vec2(0,1)), grains(i + vec2(1,1)), f.x), f.y);
}

void fragment() {
	vec2 p = site;
	float soil = mud(p * 2.5);
	float rut = mud(p * vec2(9.0, 0.86));
	float bank = 2.1 * (mud(p * 0.69) - 0.5) + soil + 0.5 * rut;
	float melt = 1.0 - smoothstep(6.2, 9.5, length(p * vec2(1.35, 1.0)) + bank);
	float lane = abs(p.x - .55 * sin(p.y * .09));
	float drag = (1.0 - smoothstep(2.25, 4.7, lane + bank)) * smoothstep(-1.0, 4.0, p.y) * (1.0 - smoothstep(19.0, 28.0, p.y + bank));
	ALBEDO = mix(vec3(.029,.022,.021), vec3(.13,.093,.059), .45 * soil + .55 * rut);
	ROUGHNESS = .89;
	if (ember_patch) {
		ALBEDO *= 0.32;
		ALPHA = 0.86 * (1.0 - smoothstep(2.2, 8.1, length(p) + bank));
	} else {
		ALPHA = max(melt, drag) * (.96 - .12 * rut);
	}
}
