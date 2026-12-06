shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_disabled;

uniform vec3 base_color : source_color = vec3(0.16, 0.24, 0.06);
uniform vec3 tip_color : source_color = vec3(0.55, 0.62, 0.25);
uniform vec3 dry_color : source_color = vec3(0.62, 0.55, 0.28);
uniform float wind_strength = 0.18;
uniform vec2 wind_dir = vec2(1.0, 0.4);
varying float hgt;
varying vec3 wp;

float h21(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }

void vertex() {
	hgt = UV.y;
	wp = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	float t = TIME * 1.6 + wp.x * 0.15 + wp.z * 0.12;
	float w = (sin(t) * 0.6 + sin(t * 2.3 + 1.7) * 0.3 + 0.35) * wind_strength;
	VERTEX.xz += normalize(wind_dir) * w * hgt * hgt;
	NORMAL = normalize(mix(NORMAL, vec3(0.0, 1.0, 0.0), 0.7));
}
void fragment() {
	float v = h21(floor(wp.xz * 0.35));
	vec3 tip = mix(tip_color, dry_color, smoothstep(0.55, 1.0, v) * 0.6);
	vec3 c = mix(base_color, tip, hgt);
	ALBEDO = c;
	ROUGHNESS = 0.85;
	BACKLIGHT = vec3(0.35, 0.4, 0.15) * hgt;
	AO = mix(0.35, 1.0, hgt);
	AO_LIGHT_AFFECT = 0.6;
}
