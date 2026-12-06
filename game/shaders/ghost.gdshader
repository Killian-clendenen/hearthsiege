shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;
uniform vec4 color : source_color = vec4(0.2, 1.0, 0.4, 1.0);
void fragment() {
	float fres = 1.0 - abs(dot(NORMAL, VIEW));
	float scan = 0.5 + 0.5 * sin(TIME * 4.0 + (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).y * 6.0);
	ALBEDO = color.rgb * (0.25 + fres * 0.9 + scan * 0.12);
}
