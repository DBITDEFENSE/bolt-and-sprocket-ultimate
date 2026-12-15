shader_type spatial;
render_mode cull_back, depth_draw_never, diffuse_burley, specular_schlick_ggx;
uniform vec2 half_size = vec2(2.68, 2.64);
uniform vec2 source = vec2(-1.92,-2.04);
uniform vec2 drain = vec2(1.97,1.85);
uniform bool trickle = false;
uniform bool channel = false;
uniform vec4 wake = vec4(0.0,0.0,-99.0,0.0);
varying vec2 local;
varying vec2 world;

void vertex() {
	local = VERTEX.xz;
	world = (MODEL_MATRIX * vec4(VERTEX,1.0)).xz;
}

vec2 wave(vec2 p, float phase) {
	float r = max(length(p),0.001);
	return p/r * (sin(r*26.0 - phase) + .44*sin(r*39.0 - phase*1.15));
}

void fragment() {
	vec2 p = local;
	float t = TIME;
	float depth = 1.0;
	float foam = 0.0;
	vec2 slope;
	if (channel) {
		p = world;
		slope = vec2(cos(p.x*37.0 + sin(p.y*6.0-t)),sin(p.y*18.0-t*3.0+p.x*9.0))*.028;
		foam = .13 * smoothstep(.89,1.0,sin(p.y*8.0 - t*2.1 + sin(p.x*56.0)));
	} else {
		float edge = min(half_size.x-abs(p.x),half_size.y-abs(p.y));
		depth = smoothstep(.04,.69,edge);
		float r = length(p-source);
		float sink = length(p-drain);
		float age = clamp(wake.z,0.0,2.0);
		float band = length(p-wake.xy) - age*1.08;
		slope = wave(p-source,t*7.2)*.095*exp(-r*.64);
		slope += wave(p-wake.xy,t*12.0)*wake.w*.09*exp(-band*band*23.0)*(1.0-smoothstep(.23,1.65,age));
		slope += vec2(sin(p.y*9.2+p.x*3.1-t),cos(p.x*7.4-p.y*3.4+t*1.15))*.012;
		slope += (p-drain)*.18*exp(-sink*4.0);
		foam = (1.0-smoothstep(.035,.27,r))*(.62+.15*sin(t*11.0));
		foam += .088 * exp(-r*.45)*smoothstep(.65,1.,sin(r*23.-t*6.5));
		foam += .16 * (1.0-smoothstep(.06,.12,edge))*smoothstep(.23,.8,sin(p.x*26.0+p.y*31.0));
	}
	NORMAL = normalize(mat3(VIEW_MATRIX)*vec3(slope.x,1.0,slope.y));
	float fresnel = pow(1.0-clamp(dot(NORMAL,VIEW),0.0,1.0),3.6);
	vec3 deep = mix(vec3(.036,.046,.032),vec3(.012,.052,.052),depth);
	ALBEDO = mix(deep,vec3(.34,.42,.38),foam);
	EMISSION = vec3(.11,.16,.17)*(fresnel*.41 + foam*.70 + .025);
	ROUGHNESS = .19 + foam*.25;
	SPECULAR = .54;
	ALPHA = clamp(.14 + .33*depth + .36*fresnel + foam,.13,.91);
	if (trickle) {
		float bead = .5 + .5*sin(UV.y*31.0-t*16.0+sin(UV.x*6.283));
		NORMAL = normalize(VIEW);
		ALBEDO = vec3(.06,.12,.14);
		SPECULAR = .05;
		ROUGHNESS = .72;
		EMISSION = vec3(.09,.18,.2)*bead;
		ALPHA = .16 + bead*.31;
	}
}
