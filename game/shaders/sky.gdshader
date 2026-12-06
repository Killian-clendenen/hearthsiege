shader_type sky;
render_mode use_debanding;

uniform vec3 top_color : source_color = vec3(0.25, 0.45, 0.8);
uniform vec3 horizon_color : source_color = vec3(0.75, 0.82, 0.9);
uniform vec3 ground_color : source_color = vec3(0.3, 0.32, 0.3);
uniform vec3 sun_color : source_color = vec3(1.0, 0.9, 0.7);
uniform float star_amount = 0.0;
uniform float cloud_cover = 0.45;
uniform vec3 cloud_color : source_color = vec3(1.0);
uniform vec3 moon_dir = vec3(0.3, 0.6, 0.7);

float hash(vec3 p) {
	p = fract(p * 0.3183099 + 0.1);
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}
float hash2(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise2(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash2(i), hash2(i + vec2(1, 0)), f.x), mix(hash2(i + vec2(0, 1)), hash2(i + vec2(1, 1)), f.x), f.y);
}
float fbm(vec2 p) {
	float v = 0.0; float a = 0.5;
	for (int i = 0; i < 5; i++) { v += a * noise2(p); p *= 2.03; a *= 0.5; }
	return v;
}

void sky() {
	vec3 d = EYEDIR;
	float h = d.y;
	vec3 col = mix(horizon_color, top_color, pow(clamp(h, 0.0, 1.0), 0.55));
	col = mix(col, ground_color, smoothstep(0.0, -0.12, h));
	// sun glow and disc
	float sd = dot(d, LIGHT0_DIRECTION);
	if (LIGHT0_ENABLED) {
		col += sun_color * pow(max(sd, 0.0), 8.0) * 0.35 * LIGHT0_ENERGY;
		col += sun_color * smoothstep(0.9993, 0.9997, sd) * 6.0;
	}
	// stars
	if (star_amount > 0.0 && h > 0.0) {
		vec3 sp = floor(d * 320.0);
		float s = hash(sp);
		float tw = 0.6 + 0.4 * sin(TIME * 2.0 + s * 50.0);
		col += vec3(smoothstep(0.9975, 1.0, s) * star_amount * tw * 1.6);
	}
	// moon
	float md = dot(d, normalize(moon_dir));
	col += vec3(0.85, 0.9, 1.0) * smoothstep(0.9990, 0.9994, md) * star_amount * 2.0;
	col += vec3(0.3, 0.38, 0.55) * pow(max(md, 0.0), 30.0) * star_amount * 0.4;
	// clouds on a dome
	if (h > 0.0) {
		vec2 cuv = d.xz / (h + 0.18) * 1.6 + vec2(TIME * 0.006, TIME * 0.002);
		float c = fbm(cuv);
		float cm = smoothstep(1.0 - cloud_cover, 1.0 - cloud_cover + 0.3, c);
		vec3 cc = cloud_color * (0.75 + 0.35 * fbm(cuv * 2.0 + 3.0));
		col = mix(col, cc, cm * smoothstep(0.0, 0.15, h) * 0.85);
	}
	COLOR = col;
}
