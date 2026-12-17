shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;

// The camera sees the width of each streak even when looking across its axis.
uniform float life = 0.0;
varying vec3 randoms;

void vertex() {
	randoms = INSTANCE_CUSTOM.rgb;
	vec3 up = MODEL_MATRIX[1].xyz;
	vec3 eye = INV_VIEW_MATRIX[3].xyz - MODEL_MATRIX[3].xyz;
	vec3 side = cross(up,eye);
	side = dot(side,side) < .0001 ? MODEL_MATRIX[0].xyz : normalize(side) * length(MODEL_MATRIX[0].xyz);
	float t = max(0.,life - randoms.y*.043);
	float u = VERTEX.y + .5;
	vec3 center = MODEL_MATRIX[3].xyz + up * u * (1. - exp(-t*9.));
	center.y -= t*t*u*(5.0+randoms.z*3.0);
	center.x += t*t*u*2.6;
	vec3 world = center + side * VERTEX.x * (.32 + u*.94 + t*1.65);
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(world,1.);
}

float hash21(vec2 p) {
	vec3 q = fract(p.xyx*vec3(.1031,.103,.0973));
	q += dot(q,q.yzx+33.33);
	return fract((q.x+q.y)*q.z);
}

float noise2(vec2 p) {
	vec2 u = smoothstep(vec2(0.),vec2(1.),fract(p));
	vec2 c = floor(p);
	return mix(mix(hash21(c),hash21(c+vec2(1.,0.)),u.x),
		mix(hash21(c+vec2(0.,1.)),hash21(c+vec2(1.)),u.x),u.y);
}

void fragment() {
	float u = 1.0-UV.y;
	vec2 p = vec2(UV.x*4.,u*9.-life*2.3)+randoms.xy*68.;
	float grit = noise2(p)*.54 + noise2(p*2.7)*.31 + noise2(p*6.)*.15;
	float edges = abs(UV.x*2.-1.) + (.58-grit)*1.3 + smoothstep(.71,1.,u);
	float fade = smoothstep(.07,.25,u) * (1.-smoothstep(.24+randoms.z*.23,1.,life));
	float mask = (1.-smoothstep(.38,.92,edges+life*.48)) * fade;
	if (mask < .01) discard;
	vec3 earth = mix(vec3(.009,.007,.006),vec3(.24,.18,.125),grit*grit);
	vec3 soot = mix(earth,vec3(.32,.30,.28),life*.8);
	float heat = (1.-smoothstep(.14,.8,u)) * (1.-smoothstep(.05,.42,life));
	ALBEDO = soot + vec3(1.8,.41,.06)*heat*grit;
	ALPHA = mask*.94;
}
