// Custom distance fog for the landscape beyond the play space (Update 02 section 7, T-052).
// The map's own fog (exponential, 0.022/m plus 40 m of volumetric fog) hides everything past ~120 m, so the
// layers behind the near crest use fog_disabled and this capped curve instead: they fade toward the night haze
// but never vanish, which is what makes the hills and mountains read as silhouettes in depth.
// Landscape.gd keeps the uniforms in step with the WorldEnvironment (the campaign's dawn cutscene warms it).
uniform vec3 fog_color : source_color = vec3(0.075, 0.095, 0.155);
uniform float fog_max = 0.86;
uniform float fog_k = 0.024;
uniform float fog_bias = 0.0;      // per-layer offset (the far mountains sit a little deeper in the haze)
// T-334: in flight (FlightView) the far layers take the flight camera's depth fog instead (depth_mix 1): the same
// curve as the Environment's FOG_MODE_DEPTH (begin, end, curve), so the near terrain and the far meet without a seam
// and everything past `end` is the haze, uncapped.
uniform float depth_mix = 0.0;
uniform vec3 depth_fog = vec3(260.0, 2000.0, 1.7);

float far_fog_amount(float dist) {
	float capped = clamp(fog_max * (1.0 - exp(-fog_k * dist)) + fog_bias, 0.0, 0.985);
	float flight = pow(smoothstep(depth_fog.x, depth_fog.y, dist), depth_fog.z);
	return mix(capped, flight, depth_mix);
}
