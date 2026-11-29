shader_type canvas_item;
render_mode unshaded;
uniform vec2 origin;
uniform vec2 heading = vec2(1.0, 0.0);
uniform float zoom = 1.0;
uniform float reach = 0.0;
uniform float spread = 0.33;
uniform bool beam_enabled = false;
varying vec2 veil_position;

void vertex() {
	veil_position = VERTEX;
}

void fragment() {
	vec2 offset = (veil_position - origin) / zoom;
	float distance_to_player = length(offset);
	float side = dot(offset, vec2(-heading.y, heading.x));
	float facing = dot(offset, heading);
	float angle = atan(side, max(facing, 0.001));
	float room = 1.0 - smoothstep(63.0, 182.0, distance_to_player);
	float cone = 0.0;
	if (beam_enabled && facing > 0.0 && abs(angle) < spread) {
		float edge = (1.0 - smoothstep(spread * 0.60, spread, abs(angle)));
		cone = edge * (1.0 - smoothstep(reach - 24.0, reach + 2.0, distance_to_player));
		cone *= 1.0 - smoothstep(reach * 0.55, reach + 2.0, distance_to_player) * 0.44;
	}
	float shade = mix(0.96, 0.07, max(room, cone * 0.99));
	COLOR = vec4(mix(vec3(0.018,0.024,0.066),vec3(0.09,0.102,0.135),cone),shade);
}
