shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

uniform sampler2D control : hint_default_black, filter_linear, repeat_disable;
uniform vec4 bounds;
uniform sampler2D grass_a : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D grass_n : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D dirt_a : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D dirt_n : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D road_a : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D road_n : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D pave_a : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D pave_n : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rock_a : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rock_n : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 grass_tint = vec3(0.86, 0.95, 0.72);
uniform float wet = 0.0;

varying vec3 wpos;
varying vec3 wnorm;
varying vec3 vtint;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnorm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	vtint = COLOR.rgb;
}

vec3 hblend(vec3 a, float ha, vec3 b, float hb, float t) {
	float da = (1.0 - t) + ha * 0.6;
	float db = t + hb * 0.6;
	float m = max(da, db) - 0.25;
	float wa = max(da - m, 0.0);
	float wb = max(db - m, 0.0);
	return (a * wa + b * wb) / (wa + wb);
}

float hweight(float ha, float hb, float t) {
	float da = (1.0 - t) + ha * 0.6;
	float db = t + hb * 0.6;
	float m = max(da, db) - 0.25;
	float wa = max(da - m, 0.0);
	float wb = max(db - m, 0.0);
	return wb / (wa + wb);
}

void fragment() {
	vec2 cuv = (wpos.xz - bounds.xy) / bounds.zw;
	vec4 c = texture(control, cuv);
	vec2 uv = wpos.xz;
	float macro = texture(dirt_a, uv * 0.011).g * 1.6;
	float macro2 = texture(grass_a, uv * 0.0037).g * 2.0;

	vec3 ga = texture(grass_a, uv * 0.21).rgb;
	ga = mix(ga, texture(grass_a, uv * 0.061 + vec2(0.37, 0.11)).rgb, 0.4);
	ga *= vtint * (grass_tint / vec3(0.86, 0.95, 0.72)) * mix(0.82, 1.12, clamp(macro2, 0.0, 1.0));
	vec3 gn = texture(grass_n, uv * 0.21).rgb;
	vec3 da = texture(dirt_a, uv * 0.16).rgb * mix(0.85, 1.1, clamp(macro, 0.0, 1.0));
	vec3 dn = texture(dirt_n, uv * 0.16).rgb;
	vec3 ra = texture(road_a, uv * 0.25).rgb * vec3(0.95, 0.9, 0.82);
	vec3 rn = texture(road_n, uv * 0.25).rgb;
	vec3 pa = texture(pave_a, uv * 0.2).rgb;
	vec3 pn = texture(pave_n, uv * 0.2).rgb;

	// biplanar rock for slopes
	vec3 an = abs(wnorm);
	vec2 uvx = wpos.zy * 0.12;
	vec2 uvz = wpos.xy * 0.12;
	vec2 uvy = wpos.xz * 0.12;
	float wx = an.x * an.x;
	float wz = an.z * an.z;
	float wy = an.y * an.y * 0.6;
	float ws = wx + wz + wy;
	vec3 rka = (texture(rock_a, uvx).rgb * wx + texture(rock_a, uvz).rgb * wz + texture(rock_a, uvy).rgb * wy) / ws;
	vec3 rkn = (texture(rock_n, uvx).rgb * wx + texture(rock_n, uvz).rgb * wz + texture(rock_n, uvy).rgb * wy) / ws;

	float hg = dot(ga, vec3(0.33));
	float hd = dot(da, vec3(0.33));
	float hr = dot(ra, vec3(0.33));
	float hp = dot(pa, vec3(0.33));
	float hk = dot(rka, vec3(0.33));

	float rockw = smoothstep(0.86, 0.66, wnorm.y);
	rockw = max(rockw, c.a);
	rockw = max(rockw, smoothstep(16.0, 26.0, wpos.y) * 0.8);
	float shore = smoothstep(-0.2, -1.2, wpos.y);

	vec3 col = ga;
	vec3 nrm = gn;
	float rough = 0.92;
	float t = hweight(hg, hd, clamp(c.r + shore, 0.0, 1.0));
	col = mix(col, da, t); nrm = mix(nrm, dn, t); rough = mix(rough, 0.95, t);
	t = hweight(hg, hr, c.g);
	col = mix(col, ra, t); nrm = mix(nrm, rn, t); rough = mix(rough, 0.9, t);
	t = hweight(hg, hp, c.b);
	col = mix(col, pa, t); nrm = mix(nrm, pn, t); rough = mix(rough, 0.82, t);
	t = hweight(hg, hk, rockw);
	col = mix(col, rka, t); nrm = mix(nrm, rkn, t); rough = mix(rough, 0.86, t);
	// darker, wet shoreline
	col *= mix(1.0, 0.6, shore);
	rough = mix(rough, 0.35, shore * 0.7 + wet * 0.5);
	ALBEDO = col;
	NORMAL_MAP = nrm;
	NORMAL_MAP_DEPTH = 1.1;
	ROUGHNESS = rough;
	SPECULAR = 0.35;
}
