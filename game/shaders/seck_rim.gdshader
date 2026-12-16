shader_type spatial;
// v0.13: the violet rim-glow of a Seck-tainted creature (drawn over the model as a next pass)
render_mode blend_add, unshaded, cull_back, depth_draw_never;
uniform vec4 color : source_color = vec4(0.62, 0.25, 1.0, 1.0);
uniform float strength = 1.6;
void fragment() {
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.2);
	float pulse = 0.75 + 0.25 * sin(TIME * 3.0);
	ALBEDO = color.rgb * strength * pulse;
	ALPHA = clamp(rim * pulse + 0.06, 0.0, 1.0);
}
