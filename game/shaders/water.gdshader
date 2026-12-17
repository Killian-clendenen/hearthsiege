shader_type spatial;
render_mode blend_mix, depth_draw_always, cull_back, specular_schlick_ggx;

uniform vec3 shallow : source_color = vec3(0.18, 0.42, 0.42);
uniform vec3 deep : source_color = vec3(0.03, 0.12, 0.18);
uniform sampler2D normal1 : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D normal2 : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D depth_tex : hint_depth_texture, filter_linear_mipmap;
uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
uniform float clarity = 2.2;

varying vec3 wpos;
void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	VERTEX.y += sin(wpos.x * 0.4 + TIME * 1.1) * 0.03 + cos(wpos.z * 0.35 + TIME * 0.8) * 0.03;
}
void fragment() {
	vec2 uv1 = wpos.xz * 0.06 + vec2(TIME * 0.012, TIME * 0.008);
	vec2 uv2 = wpos.xz * 0.11 - vec2(TIME * 0.01, -TIME * 0.015);
	vec3 n = normalize(mix(texture(normal1, uv1).rgb, texture(normal2, uv2).rgb, 0.5));
	NORMAL_MAP = n;
	NORMAL_MAP_DEPTH = 0.6;
	float depth = texture(depth_tex, SCREEN_UV).r;
	vec4 upos = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, depth, 1.0);
	float scene_z = -upos.z / upos.w;
	float wdepth = clamp((scene_z + VERTEX.z) / clarity, 0.0, 1.0);
	vec2 refr = SCREEN_UV + (n.xy - 0.5) * 0.02 * wdepth;
	vec3 under = texture(screen_tex, refr).rgb;
	vec3 wc = mix(shallow, deep, wdepth);
	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 4.0);
	ALBEDO = mix(under * mix(vec3(1.0), wc * 2.2, 0.75) , wc, clamp(wdepth * 0.75 + fres * 0.5, 0.0, 1.0));
	float foam = smoothstep(0.05, 0.0, wdepth) * 0.35;   // v0.19: narrower, so shallow marsh pools aren't solid white
	ALBEDO += vec3(foam);
	ROUGHNESS = 0.04;
	METALLIC = 0.0;
	SPECULAR = 0.6;
}
