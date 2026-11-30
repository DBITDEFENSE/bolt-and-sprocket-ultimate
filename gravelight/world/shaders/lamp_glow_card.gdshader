// T-334 (UPDATE 23 section 4): a lamp seen from the air (FlightView's glow cards, one MultiMesh for the map's lamps).
// A camera-facing soft glow at the lamp, fading in past near_m where the lamp's own light pool stops reading, never
// smaller than min_angle radians on screen (a lit window still shows from the ceiling), faded by the flight fog's
// curve, and dim by day (gl_daylight). Per instance: COLOR = the light's colour, INSTANCE_CUSTOM.x = size in metres,
// .y = how lit the lamp is now (0 when it is off or hidden). Depth-tested: a roof hides the lamps under it.
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, fog_disabled, shadows_disabled;

global uniform float gl_daylight;
uniform float near_m = 70.0;
uniform float fade_m = 80.0;
uniform float min_angle = 0.004;
uniform float max_size_m = 14.0;
uniform float day_gain = 0.15;
uniform float gain = 1.0;
uniform vec3 fog_depth = vec3(260.0, 2000.0, 1.7);

varying float v_alpha;
varying vec3 v_col;

void vertex() {
	vec3 center = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	float dist = length(center - CAMERA_POSITION_WORLD);
	float size = clamp(max(INSTANCE_CUSTOM.x, dist * min_angle), 0.0, max(max_size_m, dist * min_angle));
	vec4 vc = VIEW_MATRIX * vec4(center, 1.0);
	vc.xy += VERTEX.xy * size;
	vc.z += size * 0.5;   // a little toward the camera: the lamp's own housing does not cut its glow in half
	POSITION = PROJECTION_MATRIX * vc;
	float f = pow(smoothstep(fog_depth.x, fog_depth.y, dist), fog_depth.z);
	v_alpha = smoothstep(near_m, near_m + fade_m, dist) * INSTANCE_CUSTOM.y * (1.0 - f * 0.85);
	v_col = COLOR.rgb;
}

void fragment() {
	vec2 d = UV * 2.0 - 1.0;
	float r = dot(d, d);
	float g = exp(-r * 4.5) * (1.0 - smoothstep(0.75, 1.0, r));
	ALBEDO = v_col * g * v_alpha * mix(1.0, day_gain, clamp(gl_daylight, 0.0, 1.0)) * gain;
}
