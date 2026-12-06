shader_type spatial;
// Crypt walls/pillars: dithers away whatever stands between the camera and the hero
// (a "cutaway" cylinder), so the party is never hidden behind geometry.
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform vec4 albedo_col : source_color = vec4(1.0);
uniform bool use_tex = true;
uniform float roughness_v = 0.85;
uniform float metallic_v = 0.0;
global uniform vec3 cut_focus;
global uniform vec3 cut_cam;
global uniform float cut_on;
varying vec3 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float hash12(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

void fragment() {
	vec4 a = albedo_col;
	if (use_tex) {
		a *= texture(albedo_tex, UV);
	}
	ALBEDO = a.rgb * COLOR.rgb;
	ROUGHNESS = roughness_v;
	METALLIC = metallic_v;
	if (cut_on > 0.5 && wpos.y > cut_focus.y + 0.45) {
		vec3 f = cut_focus + vec3(0.0, 1.0, 0.0);
		vec3 cf = f - cut_cam;
		float L = length(cf);
		vec3 d = cf / max(L, 0.001);
		float t = dot(wpos - cut_cam, d);
		if (t < L - 0.8) {
			float r = length(wpos - (cut_cam + d * t));
			float fade = smoothstep(3.2, 5.0, r);
			if (fade < hash12(FRAGCOORD.xy)) {
				discard;
			}
		}
	}
}
