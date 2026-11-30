// T-334 (UPDATE 23 section 4): one card of the broken cloud deck the Ho 229 flies over, into and through (FlightClouds).
// The deck is a stack of horizontal cards between its base and its top; at each point of the ground the deck's
// thickness comes from two world-space noise maps (the coverage and a detail breakup), and a card at height
// `layer_t` (0 = base, 1 = top) draws where the cloud there is thick enough to reach it: big cloud masses fill every
// card (a billow with a flat-ish base and a rounded top), thin ones only the middle cards. FlightClouds.density()
// answers the same question on the CPU (the "is the jet in cloud" query), from the same images and the same offset.
// Lit by the day cycle's key light (sun or moon colour and energy) from above and the sky's ambient from below, then
// faded into the flight fog with the same depth curve; cards fade out right round the camera, where the in-cloud fog
// takes over. `detail` 0 = the browser renderer's simpler deck (one noise map).
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, fog_disabled, shadows_disabled;

uniform sampler2D cover_tex : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D detail_tex : filter_linear_mipmap_anisotropic, repeat_enable;
uniform float period_m = 2600.0;
uniform float detail_period_m = 560.0;
uniform vec2 offset = vec2(0.0);
uniform float layer_t = 0.5;
uniform float cover = 0.42;
uniform float opacity = 0.5;
uniform float detail = 1.0;
uniform vec3 key_color : source_color = vec3(0.6, 0.65, 0.8);
uniform vec3 ambient_color : source_color = vec3(0.1, 0.12, 0.18);
uniform vec3 fog_color : source_color = vec3(0.07, 0.09, 0.15);
uniform vec3 fog_depth = vec3(260.0, 2000.0, 1.7);   // begin, end, curve (the flight fog's)
uniform vec2 near_fade = vec2(10.0, 60.0);

varying vec3 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

// The deck's half thickness (0..1 of half the deck) at a ground point: shared with FlightClouds.thickness().
float thickness(vec2 xz) {
	float c = texture(cover_tex, (xz + offset) / period_m).r;
	float d = texture(detail_tex, (xz + offset * 1.6) / detail_period_m).r;
	float n = mix(c, c * 0.72 + d * 0.28, detail);
	float thr = 1.0 - cover;
	return smoothstep(thr - 0.04, thr + 0.3, n);
}

void fragment() {
	float h = thickness(wpos.xz);
	float reach = abs(layer_t * 2.0 - 1.0);
	// a flatter base: the lower cards need less thickness to fill than the upper ones
	reach = layer_t < 0.5 ? reach * 0.75 : reach;
	float a = smoothstep(0.0, 0.12, h - reach) * opacity;
	float dist = length(VERTEX);
	a *= smoothstep(near_fade.x, near_fade.y, dist);
	if (a < 0.003) {
		discard;
	}
	float lit = mix(0.38, 1.0, layer_t) * (0.75 + 0.25 * h);
	vec3 col = ambient_color * (0.7 + 0.5 * h) + key_color * lit;
	float f = pow(smoothstep(fog_depth.x, fog_depth.y, dist), fog_depth.z);
	ALBEDO = mix(col, fog_color, f);
	ALPHA = a * (1.0 - f * 0.35);
}
