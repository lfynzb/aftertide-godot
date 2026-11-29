shader_type canvas_item;

// Each polygon carries its river tangent in UV. The texture domain is fixed in
// world space, so neighbouring reaches and the camera share the same surface.
uniform sampler2D surface_art : source_color, filter_linear_mipmap, repeat_disable;
uniform int kind = 0; // river, coolant, harbour, molten rock, clouds, chemical basin
varying vec2 field_position;
varying vec2 flow;

void vertex() {
	field_position = VERTEX;
	flow = UV;
}

vec3 plate(vec2 uv) {
	// The source illustrations have non-matching edges. Mirrored, differently
	// scaled domains blend them without a visible square seam.
	vec2 mirrored = 1.0 - abs(2.0 * fract(0.5 * uv) - 1.0);
	return texture(surface_art, mirrored).rgb;
}

float lightness(vec3 c) {
	return dot(c, vec3(.23,.59,.18));
}

vec3 flow_sample(vec2 p, vec2 tangent, float phase, float speed) {
	vec2 slip = p - tangent * (phase - .5) * speed * 8.0;
	float swell = sin(dot(slip,vec2(.014,.009)) + TIME*.61);
	vec2 warped = slip + vec2(swell * 4.3 + sin(slip.y*.0061)*16.0, sin(slip.x*.017 - TIME*.52)*3.2 + sin(slip.x*.0043)*13.0);
	return plate(warped / 398.0);
}

float bubbles(vec2 p) {
	vec2 tile = floor(p / 40.0);
	float seed = fract(sin(dot(tile,vec2(127.1,311.7))) * 17193.73);
	vec2 centre = vec2(.25+.48*seed, .39+.24*fract(seed*47.0));
	float t = fract(TIME*.43 + seed);
	float r = length(fract(p/40.0) - centre);
	return (1.0 - smoothstep(.012,.039, abs(r - t*.20))) * sin(t*3.14159) * step(.37, seed);
}

void fragment() {
	vec2 p = field_position;
	vec2 tangent = normalize(flow + vec2(.00001,0.0));
	vec3 c;
	if (kind == 4) {
		// Two cloud banks at separate altitudes move at different speeds.
		vec2 wind = vec2(.93, -.31);
		vec2 drift = p - wind*TIME*16.0;
		vec2 low_plane = p - wind*TIME*6.3;
		vec3 low = plate(mat2(vec2(.85,.53),vec2(-.53,.85))*low_plane / 940.0);
		// Warped ridges keep the folds in the source painting from suggesting
		// a mirror line when the camera is looking down a long, narrow cleft.
		vec2 fold = vec2(sin(drift.y*.0052+.4),sin(drift.x*.0039-.8))*34.0;
		vec3 high = plate(mat2(vec2(.96,.28),vec2(-.28,.96))*
				(drift+fold+vec2(61.0,-47.0)*lightness(low))/630.0 + vec2(.24,.42));
		float tops = smoothstep(.34,.77,lightness(high));
		c = mix(low * vec3(.79,.89,1.01), high, .19+.76*tops);
	} else {
		float speed = 25.0;
		if (kind == 1) speed = 18.0;
		if (kind == 2) speed = 11.5;
		if (kind == 3 || kind == 5) speed = 7.5;
		// Alternating, seamlessly blended advection lets streams bend with the
		// surveyed channel without stretching textures over long play sessions.
		float tick = fract(TIME/8.0);
		vec3 body = mix(flow_sample(p,tangent,tick,speed),
				flow_sample(p,tangent,fract(tick+.5),speed),abs(2.0*tick-1.0));
		vec2 drift = p - tangent*TIME*speed*.41;
		vec3 detail = plate(mat2(vec2(.81,.59),vec2(-.59,.81))*drift/599.0 + vec2(.21,.37));
		c = mix(body, detail, .19);
		float luma = lightness(body);
		if (kind == 3) {
			float fissure = smoothstep(.12,.70,body.r-body.b);
			c = mix(c*.80,c*(.99 + .12*sin(dot(drift,vec2(.021,.016)) + TIME*1.5)),fissure);
		} else if (kind == 5) {
			float ring = bubbles(p);
			c = vec3(.13,.22,.14) + vec3(.28,.42,.16)*luma + ring*vec3(.15,.22,.09);
		} else {
			float foam = smoothstep(kind == 2 ? .35 : .50,.83,luma);
			float shimmer = .78+.22*sin(dot(drift,vec2(.053,.029)) + TIME*1.1);
			c += vec3(.075,.082,.077) * foam * shimmer;
			if (kind == 1) c = mix(c, vec3(.14,.30,.27)+vec3(.41,.48,.39)*luma,.53);
		}
	}
	COLOR = vec4(c, COLOR.a);
}
