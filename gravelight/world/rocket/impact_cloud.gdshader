shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;

uniform float age;
uniform float seed;
uniform bool shock;
uniform float strike = 0.;
uniform bool soft = false;

void vertex() {
	if (!shock) {
		float size = length(MODEL_MATRIX[0].xyz);
		MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0]*size, INV_VIEW_MATRIX[1]*size,
			INV_VIEW_MATRIX[2]*size, MODEL_MATRIX[3]);
	}
}

float grain(vec2 p) {
	vec3 q = fract(p.xyx * vec3(.1031,.103,.0973));
	q += dot(q,q.yzx+33.33);
	return fract((q.x+q.y)*q.z);
}

float billow(vec2 p) {
	vec2 cell = floor(p);
	vec2 s = smoothstep(vec2(0.0),vec2(1.0),fract(p));
	return mix(mix(grain(cell),grain(cell+vec2(1,0)),s.x),
		mix(grain(cell+vec2(0,1)),grain(cell+vec2(1,1)),s.x),s.y);
}

void fragment() {
	vec2 p = UV*2.0-1.0;
	float r = length(p);
	if (r>1.0) discard;
	vec2 q = p*3.1 + vec2(seed,age*1.13);
	float n = .55*billow(q)+.29*billow(q*2.6 - age*.59)+.16*billow(q*6.1);
	if (shock) {
		float crest = r + .17*n;
		float band = smoothstep(.59,.89,crest)*(1.0-smoothstep(.92,1.06,crest));
		ALBEDO = mix(vec3(1.9,.7,.22),vec3(.78,.79,.84),smoothstep(.0,.52,age));
		ALBEDO += vec3(1.1,.88,.58)*strike*smoothstep(.8,.97,crest)*exp(-age*4.);
		ALPHA = band * (.36+n) * (1.0-smoothstep(.19,1.42,age));
	} else {
		float edge = r + (.52-n)*.46;
		// Break up the hot core after first contact so the airborne grit
		// stays legible against the flame in the winter daylight grade.
		float decay = strike*smoothstep(.0,.22,age);
		float heat = clamp(1.33 - age*(.94+.64*strike) - edge*(.6+.36*decay)
			+ (n-.5)*(1.66+decay) - .13*decay,0.,1.);
		if (soft) heat *= .38;
		vec3 smoke = mix(vec3(.019,.017,.018),vec3(.22,.19,.17),n*(1.0-.5*p.y));
		smoke *= 1.0 - strike*.46*(1.0-smoothstep(.45,2.7,age));
		vec3 flame = mix(vec3(.51,.041,.006),vec3(3.8,.78,.056),smoothstep(.1,.69,heat));
		flame *= mix(vec3(1.),vec3(.89,.47,.5),decay);
		flame += vec3(3.5,3.1,1.4)*smoothstep(.71,1.0,heat)*(1.-.86*decay);
		ALBEDO = mix(smoke,flame,smoothstep(.04,.42,heat));
		ALPHA = (1.0-smoothstep(.47,.99,edge))*(1.0-smoothstep(.9,3.4,age));
		ALPHA *= max(smoothstep(.15,.75,heat), smoothstep(16.,30.,-VERTEX.z));
	}
}
