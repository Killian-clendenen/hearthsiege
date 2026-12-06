shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;
uniform vec4 color : source_color = vec4(1.0, 0.8, 0.3, 1.0);
varying float vy;
void vertex() { vy = VERTEX.y; }
void fragment() {
	float t = clamp((vy + 2.5) / 5.0, 0.0, 1.0);
	float fres = pow(abs(dot(NORMAL, VIEW)), 1.5);
	float a = (1.0 - t) * (1.0 - t) * fres * (0.75 + 0.25 * sin(TIME * 3.0 + vy * 2.0));
	ALBEDO = color.rgb * 2.0 * a;
}
