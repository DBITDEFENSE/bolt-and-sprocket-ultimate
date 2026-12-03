shader_type spatial;
// The blood on the world (GoreFx, docs/gore/gore_rework_2026-11.md): every mark is one instance of one MultiMesh
// quad, shaped here from a noise texture, so a room full of blood is a single draw call and nothing is ticked on
// the CPU: a mark's age comes from its birth time against `now`.
//   INSTANCE_CUSTOM  x = birth (s, GoreFx's clock), y = grow seconds (pool spread / drip run),
//                    z = kind + seed (kind 0 spatter, 1 pool, 2 drip, 3 boot print, 4 smear, 5 plain print in snow;
//                        seed in [0, 0.99]),
//                    w = strength in [0, 0.999] + 2 x the ground look (0 stone / plaster, 1 snow, 2 dark wood)
// Stone and plaster (the first pass): a dark arterial red with a low roughness that dries to a near-black crust.
// T-386, the look by ground (docs/u28/t386_gore.md; colours in vfx.json gore.looks):
//   snow       bright red that soaks in, pink at the edge, sinking a shallow melted pit; it stays red as it dries
//   dark wood  not a darker dark: a see-through red film with a wet clearcoat that catches the lamps, a bright
//              meniscus at its edge; it dries to a red-brown that keeps a tacky sheen
//   plain print in snow (kind 5): a pressed sole, shadowed blue-grey, its rim lit by a normal map; it fills in
// Stippled, not blended (T-386, vfx.json gore.stipple): seen in the WSL frames, every alpha-blended mark on Map 0's
// snow read dark grey under the sun (even unshaded, even without fog or shadows) while the same mark drawn in the
// opaque pipeline read red. So a mark is drawn opaque: its solid body solid, its soft parts (an edge, a fading print,
// the pink fringe, the plain snow prints) a fixed 4x4 ordered stipple. GoreFx prepends "#define GORE_BLEND" for the
// old alpha blend when gore.stipple is false.
render_mode blend_mix, depth_draw_never, cull_back, diffuse_burley, specular_schlick_ggx;

uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
uniform float now = 0.0;
uniform float dry_seconds = 50.0;
uniform float pool_start = 0.22;
uniform vec3 wet_color : source_color = vec3(0.42, 0.03, 0.035);
uniform vec3 dry_color : source_color = vec3(0.15, 0.028, 0.02);
uniform vec3 snow_halo : source_color = vec3(0.93, 0.55, 0.6);
uniform vec3 snow_wet : source_color = vec3(0.38, 0.02, 0.03);
uniform vec3 snow_dry : source_color = vec3(0.26, 0.035, 0.035);
uniform vec2 snow_halo_alpha = vec2(0.3, 0.62);
uniform float snow_soak_seconds = 8.0;
uniform float snow_pit = 0.25;
uniform vec3 snow_print_color : source_color = vec3(0.5, 0.56, 0.68);
uniform float snow_print_alpha = 0.32;
uniform float snow_print_seconds = 150.0;
uniform vec3 wood_wet : source_color = vec3(0.3, 0.02, 0.022);
uniform vec3 wood_dry : source_color = vec3(0.2, 0.035, 0.025);
uniform float wood_alpha = 0.9;
uniform vec2 wood_rough = vec2(0.03, 0.32);
uniform vec2 wood_spec = vec2(1.0, 0.6);
uniform vec2 wood_coat = vec2(1.0, 0.45);
uniform float wood_rim = 0.5;
// T-386: every mark is pulled this far toward the eye (depth only: it covers the same pixels), so a floor drawn a
// hair above its collider (the taproom's boards sit 12 mm up) does not bury it
uniform float depth_pull_m = 0.04;

// flat: one value per mark. Interpolated, a software rasteriser (and some GPUs) hands the fragment 0.9999999 for a
// 1.0, so the kind and the ground compared row by row came out as streaks (seen in the WSL frames)
varying flat float v_age;
varying flat float v_kind;
varying flat float v_seed;
varying flat float v_ground;
varying flat float v_strength;
varying flat float v_grow;

void vertex() {
	v_kind = floor(INSTANCE_CUSTOM.z + 0.0005);
	v_seed = fract(INSTANCE_CUSTOM.z);
	v_ground = floor(INSTANCE_CUSTOM.w * 0.5 + 0.0005);
	v_strength = clamp(INSTANCE_CUSTOM.w - 2.0 * v_ground, 0.0, 1.0);
	v_age = max(0.0, now - INSTANCE_CUSTOM.x);
	v_grow = max(0.01, INSTANCE_CUSTOM.y);
	if (v_kind == 1.0) {
		// a pool creeps outward: fast at first, then it slows
		float k = clamp(v_age / v_grow, 0.0, 1.0);
		k = 1.0 - (1.0 - k) * (1.0 - k);
		VERTEX.xy *= mix(pool_start, 1.0, k);
	}
	vec4 vp = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	vp.xyz *= max(0.0, 1.0 - depth_pull_m / max(0.05, length(vp.xyz)));
	POSITION = PROJECTION_MATRIX * vp;
}

float n1(vec2 p) {
	return texture(noise_tex, p).r;
}

// a boot's sole in the quad's [-1, 1] square: the ball toward -y (the toe), the heel toward +y
float sole(vec2 p) {
	float ball = smoothstep(1.0, 0.82, length((p - vec2(0.0, -0.3)) / vec2(0.6, 0.62)));
	float heel = smoothstep(1.0, 0.8, length((p - vec2(0.0, 0.66)) / vec2(0.46, 0.3)));
	return max(ball, heel);
}

// the 4x4 ordered (Bayer) threshold of a pixel, in (0, 1)
float bayer4(vec2 fc) {
	ivec2 q = ivec2(fc) & ivec2(3);
	int i = q.x + q.y * 4;
	int m[16] = int[](0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5);
	return (float(m[i]) + 0.5) / 16.0;
}

// a shallow bowl's depth (0 at the rim, 1 at the bottom) at radius r
float bowl(float r) {
	return smoothstep(1.0, 0.25, r);
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float ang = atan(p.y, p.x) / 6.2831853 + 0.5;
	float seed = v_seed * 17.0;
	vec3 nm = vec3(0.5, 0.5, 1.0);   // flat, unless a branch sinks it
	if (v_kind == 5.0) {
		// a plain print pressed into snow: shadow in the hollow, the walls lit by the normal map; it fills in
		float s = sole(p);
		float e = 0.04;
		vec2 grad = vec2(sole(p + vec2(e, 0.0)) - sole(p - vec2(e, 0.0)), sole(p + vec2(0.0, e)) - sole(p - vec2(0.0, e))) / (2.0 * e);
		float fill = 1.0 - smoothstep(0.55, 1.0, v_age / max(1.0, snow_print_seconds));
		float grain = 0.75 + 0.25 * n1(p * 1.7 + vec2(seed));
		vec2 tilt = grad * 0.18 * fill;
		nm = normalize(vec3(tilt.x, -tilt.y, 1.0)) * 0.5 + 0.5;
		ALBEDO = snow_print_color;
		ALPHA = clamp(s * snow_print_alpha * fill * grain + length(grad) * 0.05 * fill, 0.0, 1.0);
		ROUGHNESS = 0.9;
		SPECULAR = 0.3;
		METALLIC = 0.0;
		CLEARCOAT = 0.0;
		CLEARCOAT_ROUGHNESS = 0.5;
	} else {
		float mask = 0.0;
		float thick = 0.0;
		if (v_kind == 0.0) {
			// spatter: a ragged core, thin thrown fingers and satellite droplets
			float lobe = n1(vec2(ang * 2.0 + seed, seed * 0.37));
			float ray = n1(vec2(ang * 7.0 + seed * 1.3, 0.61 + seed * 0.11));
			float edge = 0.26 + 0.22 * lobe + 0.46 * smoothstep(0.62, 0.92, ray);
			float core = smoothstep(edge, edge - 0.07, r);
			float dn = n1(p * 1.35 + vec2(seed, seed * 0.7));
			float dots = smoothstep(0.69, 0.74, dn) * smoothstep(1.0, 0.82, r) * smoothstep(edge - 0.1, edge + 0.15, r);
			mask = max(core, dots);
			thick = core * smoothstep(edge, edge * 0.3, r);
		} else if (v_kind == 1.0) {
			// pool: a smooth, lobed blob with a meniscus
			float lobe = n1(vec2(ang + seed, seed * 0.21)) * 0.6 + n1(p * 0.35 + vec2(seed)) * 0.4;
			float edge = 0.52 + 0.42 * lobe;
			mask = smoothstep(edge, edge - 0.035, r);
			thick = smoothstep(edge, edge * 0.45, r);
		} else if (v_kind == 2.0) {
			// drip: a run down the wall from a blot at the top, its front a heavier bead
			float front = clamp(v_age / v_grow, 0.02, 1.0);
			float y = UV.y;
			float cx = (n1(vec2(seed, y * 0.45)) - 0.5) * 0.5 * y;
			float w = mix(0.34, 0.16, smoothstep(0.0, 0.5, y)) * (0.7 + 0.6 * n1(vec2(seed * 2.0, y * 1.3)));
			float line = smoothstep(w, w * 0.45, abs(p.x - cx)) * step(y, front);
			float bead = smoothstep(0.42, 0.2, length(vec2((p.x - cx) * 1.0, (y - front) * 9.0)));
			float blot = smoothstep(0.75, 0.45, length(vec2(p.x, y * 7.0)));
			mask = max(max(line, bead * step(y, front + 0.04)), blot);
			thick = max(bead, line * 0.5);
		} else if (v_kind == 3.0) {
			// boot print: the ball and the heel of a sole, broken up where less blood was left on it
			// worn away in patches as the boots run dry: a fresh print is near whole, the last ones broken
			float worn = smoothstep(0.55 + 0.4 * v_strength, 0.7 + 0.35 * v_strength, n1(p * 0.9 + vec2(seed)));
			// hobnailed lugs printing, the grooves between them clean; softened as they shrink on screen
			vec2 q = abs(fract(p * vec2(2.5, 4.5) + vec2(0.25, 0.1)) - 0.5);
			float aa = clamp(max(fwidth(p.x) * 2.5, fwidth(p.y) * 4.5) * 2.0, 0.0, 1.0);
			float lug = smoothstep(0.47, 0.36, max(q.x, q.y));
			float tread = mix(0.25 + 0.75 * lug, 0.8, aa);
			mask = sole(p) * (1.0 - worn) * tread;
			thick = 0.0;
		} else {
			// smear: dragged streaks along +x, thinning out toward the far end
			float streak = n1(vec2(UV.x * 0.22 + seed, UV.y * 2.3 + seed * 0.4));
			float body = smoothstep(0.34, 0.6, streak + 0.35 * (1.0 - UV.x));
			float ends = smoothstep(0.0, 0.12, UV.x) * smoothstep(1.0, 0.55, UV.x);
			float side = smoothstep(1.0, 0.72, abs(p.y));
			mask = body * ends * side;
			thick = mask * 0.3;
		}
		// drying: thin edges first, the thick middle of a pool last; a pool stays wet while it still spreads
		float dry_t = v_age - (v_kind == 1.0 ? v_grow : 0.0);
		float dry = clamp(dry_t / (dry_seconds * (0.55 + 0.9 * thick)), 0.0, 1.0);
		float str_a = (v_kind == 3.0 ? 0.35 + 0.65 * v_strength : mix(0.75, 1.0, v_strength));
		vec3 col = mix(wet_color, dry_color, dry);
		col *= mix(1.0, 0.72, thick);                          // deeper where it is thick
		float alpha = mask * mix(0.93, 0.86, dry) * str_a;
		float rough = mix(0.07 + 0.1 * n1(p * 2.0 + vec2(seed)), 0.78, dry);
		float spec = mix(0.7, 0.25, dry);
		float coat = 0.0;
		float coat_rough = 0.5;
		// round two (snow and wood): never one flat red. Mottled by the noise, deeper where it is thick, the thin rim
		// of a pool or a spatter lighter; colours deep (vfx.json looks), so the scene's light, not the albedo, makes
		// the highlight
		float mott = 0.8 + 0.4 * n1(p * 1.3 + vec2(seed * 0.7, seed));
		float deep = mix(1.0, 0.45, thick);
		float splat = (v_kind == 0.0 || v_kind == 1.0) ? 1.0 : 0.0;
		float thin = splat * (1.0 - smoothstep(0.0, 0.3, thick));
		if (v_ground == 1.0) {
			// snow: it soaks in and stays red; a pink halo where it bled into the snow round it; a shallow pit melts
			// under it (the normal map's bowl), deepening as it soaks; no gloss
			float soak = clamp(v_age / max(0.1, snow_soak_seconds), 0.0, 1.0);
			float wick = 0.5 + 0.5 * n1(p * 0.8 + vec2(seed * 0.5));
			float halo = smoothstep(1.0, 0.8, r) * wick;      // a fringe round the blood, out to the quad's edge
			float ha = halo * mix(snow_halo_alpha.x, snow_halo_alpha.y, soak) * (v_kind == 3.0 ? v_strength : 1.0);
			vec3 red = mix(snow_wet, snow_dry, dry) * deep * mott * (1.0 + 0.35 * thin);
			red = mix(red, mix(red, snow_halo, 0.45), thin * soak);   // the rim soaked pink into the snow
			float core = clamp(mask * 1.2, 0.0, 1.0);
			col = mix(snow_halo, red, core);
			alpha = max(alpha, ha * (1.0 - mask));
			rough = mix(0.18, 0.9, max(soak * 0.5, dry));    // fresh, a wet highlight; soaked and dried, matte
			spec = mix(0.55, 0.25, max(soak * 0.5, dry));
			if (v_kind == 0.0 || v_kind == 1.0) {
				float e = 0.03;
				float d = (bowl(r + e) - bowl(max(0.0, r - e))) / (2.0 * e);
				vec2 g = (r > 0.001 ? p / r : vec2(0.0)) * d * snow_pit * soak;
				// g points inward (the bowl's walls face its middle); tangent-space y runs against UV v
				nm = normalize(vec3(g.x, -g.y, 1.0)) * 0.5 + 0.5;
				alpha = max(alpha, bowl(r) * 0.12 * soak * (1.0 - mask));   // the melted hollow reads a shade greyer
			}
		} else if (v_ground == 2.0) {
			// dark wood: a red film the grain shows through, its wet top a clearcoat that catches every lamp, the
			// meniscus at its edge brighter still; dried, a red-brown that keeps a tacky sheen (never near-black)
			float rim = smoothstep(0.15, 0.6, mask) * (1.0 - smoothstep(0.6, 0.98, mask)) * (1.0 - dry);
			col = mix(wood_wet, wood_dry, dry) * deep * mott * (1.0 + 0.35 * thin) + vec3(0.1, 0.012, 0.012) * rim * wood_rim;
			alpha = mask * wood_alpha * mix(1.0, 0.92, dry) * str_a;
			rough = mix(wood_rough.x, wood_rough.y, dry);
			spec = mix(wood_spec.x, wood_spec.y, dry);
			coat = mix(wood_coat.x, wood_coat.y, dry);
			coat_rough = mix(0.02, 0.25, dry);
		}
		ALBEDO = col;
		ALPHA = alpha;
		ROUGHNESS = rough;
		SPECULAR = spec;
		METALLIC = 0.0;
		CLEARCOAT = coat;
		CLEARCOAT_ROUGHNESS = coat_rough;
	}
	NORMAL_MAP = nm;
#ifndef GORE_BLEND
	ALPHA = step(bayer4(FRAGCOORD.xy), ALPHA / 0.85);   // 0.85 and up is solid
	ALPHA_SCISSOR_THRESHOLD = 0.5;
#endif
}
