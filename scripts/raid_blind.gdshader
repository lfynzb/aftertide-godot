shader_type canvas_item;
render_mode unshaded;
uniform vec2 origin;
uniform float amount = 1.0;
varying vec2 pixel;
void vertex() {
	pixel = VERTEX;
}
void fragment() {
	vec2 delta = pixel - origin;
	float obscured = smoothstep(16.0, 88.0, length(delta));
	float mist = sin(delta.x*0.013+TIME*0.9)*sin(delta.y*0.011-TIME*0.65);
	COLOR = vec4(vec3(0.047,0.076,0.068)+0.014*mist,(0.64+0.34*obscured)*amount);
}
