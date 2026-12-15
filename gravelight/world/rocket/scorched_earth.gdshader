shader_type spatial;
render_mode cull_disabled, specular_disabled;

// Vertex colour carries the irregular radial falloff and the raised lip.
varying vec2 earth;
void vertex() {
	earth = VERTEX.xz;
}

float grain(vec2 p) {
	vec3 a = fract(vec3(p.xyx) * vec3(.1031,.1030,.0973));
	a += dot(a,a.yzx + 33.33);
	return fract((a.x + a.y) * a.z);
}

float noise_at(vec2 p) {
	vec2 cell = floor(p);
	vec2 f = smoothstep(vec2(0.), vec2(1.), fract(p));
	return mix(mix(grain(cell), grain(cell+vec2(1,0)), f.x),
		mix(grain(cell+vec2(0,1)), grain(cell+vec2(1,1)), f.x), f.y);
}

void fragment() {
	float dirt = noise_at(earth * 2.4);
	float grit = noise_at(earth * 17.0);
	float edge = COLOR.r + .065 * (dirt - .5) + .035 * grit;
	float rim = COLOR.g;
	float flecks = smoothstep(.82, .98, grit) * smoothstep(.5,.8,dirt);
	vec3 coal = mix(vec3(.012,.009,.008),vec3(.066,.049,.038), dirt*grit);
	vec3 dirt_color = mix(vec3(.038,.024,.017),vec3(.165,.121,.08),dirt);
	ALBEDO = mix(coal, dirt_color*(.55+.7*grit), clamp(rim + edge*.32,0.,1.));
	ALBEDO += vec3(.42,.49,.55) * (grit*.56) * smoothstep(.64,.95,edge);
	EMISSION = vec3(2.1,.32,.035) * flecks * (1.-smoothstep(.21,.64,edge));
	ROUGHNESS = .9;
	ALPHA = 1.0 - smoothstep(.74, .994, edge);
}
