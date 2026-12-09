shader_type spatial;
render_mode cull_disabled;
// v0.9: bone-less animation for single-mesh creatures (the Emberwing dragon, the giant squid):
// wings flap about their roots, the neck lunges, the tail sways and the chest breathes. The
// creature's Actor drives the uniforms; TIME keeps the idle motion going.
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap;
uniform bool has_normal = false;
uniform vec4 tint : source_color = vec4(1.0);
uniform float roughness = 0.75;
uniform float specular = 0.35;
// wings: vertices above wing_y beyond each root (along x) rotate about the root's z axis
uniform vec3 wing_l_root = vec3(-0.45, 2.1, 0.2);
uniform vec3 wing_r_root = vec3(0.4, 2.1, 0.0);
uniform vec2 wing_y = vec2(1.45, 1.9);
uniform float wing_zmax = 0.95;
uniform float flap_amp = 0.12;
uniform float flap_speed = 1.6;
uniform float fold = 0.0;
uniform float phase = -1.0;   // when >= 0 the script drives the wingbeat (smooth speed changes)
// neck/head
uniform vec3 neck_root = vec3(0.0, 2.0, 0.6);
uniform float neck_len = 0.9;
uniform vec3 lunge = vec3(0.0);
uniform float head_sway = 0.04;
// tail: vertices below tail_ymax farther than tail_root (in xz) sway sideways
uniform vec3 tail_root = vec3(0.3, 1.2, -0.8);
uniform float tail_ymax = 1.5;
uniform float tail_amp = 0.12;
// tentacles (squid): everything below tent_y writhes
uniform float tent_y = -100.0;
uniform float tent_amp = 0.0;
uniform float breath = 0.012;
uniform float t_offset = 0.0;

vec2 rot2(vec2 v, float a) { float c = cos(a), s = sin(a); return vec2(c * v.x - s * v.y, s * v.x + c * v.y); }

void vertex() {
	vec3 p = VERTEX;
	vec3 n = NORMAL;
	float t = TIME + t_offset;
	float wy = smoothstep(wing_y.x, wing_y.y, p.y) * (1.0 - smoothstep(wing_zmax, wing_zmax + 0.3, p.z));
	float flap = sin(phase >= 0.0 ? phase : t * flap_speed) * flap_amp;
	// left wing: tip towards -x; "up" is a clockwise turn seen from +z
	float dl = wing_l_root.x - p.x;
	if (dl > 0.0 && wy > 0.0) {
		float a = -(flap - fold) * smoothstep(0.0, 0.5, dl) * wy * (0.6 + 0.4 * clamp(dl / 1.5, 0.0, 1.0));
		p.xy = wing_l_root.xy + rot2(p.xy - wing_l_root.xy, a);
		n.xy = rot2(n.xy, a);
	}
	float dr = p.x - wing_r_root.x;
	if (dr > 0.0 && wy > 0.0) {
		float a = (flap - fold) * smoothstep(0.0, 0.5, dr) * wy * (0.6 + 0.4 * clamp(dr / 1.5, 0.0, 1.0));
		p.xy = wing_r_root.xy + rot2(p.xy - wing_r_root.xy, a);
		n.xy = rot2(n.xy, a);
	}
	// neck and head
	float hw = smoothstep(neck_root.z, neck_root.z + neck_len, p.z) * smoothstep(neck_root.y - 0.3, neck_root.y + 0.2, p.y);
	p += hw * (lunge + vec3(sin(t * 0.7) * head_sway, sin(t * 1.1) * head_sway * 0.5, 0.0));
	// tail
	float td = length(p.xz - tail_root.xz);
	float tw = smoothstep(0.2, 1.6, td) * (1.0 - smoothstep(tail_ymax - 0.2, tail_ymax + 0.2, p.y)) * step(p.z, tail_root.z + 0.6);
	p.x += sin(t * 1.3 - td * 1.5) * tail_amp * tw;
	p.z += cos(t * 1.1 - td * 1.5) * tail_amp * 0.5 * tw;
	// tentacles
	float tn = clamp((tent_y - p.y) / 2.0, 0.0, 1.0);
	p.x += sin(t * 1.7 + p.y * 2.3 + p.z * 1.3) * tent_amp * tn;
	p.z += cos(t * 1.5 + p.y * 2.1 + p.x * 1.7) * tent_amp * tn;
	// breathing (chest)
	p *= 1.0 + sin(t * 1.4) * breath * (1.0 - wy) * (1.0 - tw);
	VERTEX = p;
	NORMAL = n;
}

void fragment() {
	vec4 c = texture(albedo_tex, UV);
	ALBEDO = c.rgb * tint.rgb;
	ROUGHNESS = roughness;
	SPECULAR = specular;
	if (has_normal) {
		NORMAL_MAP = texture(normal_tex, UV).rgb;
		NORMAL_MAP_DEPTH = 1.0;
	}
}
