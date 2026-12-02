shader_type sky;

uniform vec3 top_color : source_color = vec3(0.20, 0.45, 0.90);
uniform vec3 horizon_color : source_color = vec3(0.78, 0.90, 0.99);
uniform vec3 sun_dir = vec3(0.4, 0.55, 0.7);
uniform vec3 sun_color : source_color = vec3(1.0, 0.92, 0.75);
uniform float cloud_cover : hint_range(0.0, 1.0) = 0.5;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

float fbm(vec2 p) {
	float a = 0.5;
	float s = 0.0;
	for (int i = 0; i < 5; i++) {
		s += a * vnoise(p);
		p = p * 2.03 + vec2(17.0, 9.0);
		a *= 0.5;
	}
	return s;
}

void sky() {
	vec3 d = normalize(EYEDIR);
	float h = clamp(d.y, 0.0, 1.0);
	vec3 col = mix(horizon_color, top_color, pow(h, 0.45));
	if (d.y < 0.0) {
		col = mix(horizon_color, horizon_color * 0.8, clamp(-d.y * 3.0, 0.0, 1.0));
	}
	float sd = max(dot(d, normalize(sun_dir)), 0.0);
	col += sun_color * (pow(sd, 600.0) * 3.0 + pow(sd, 12.0) * 0.18);
	if (d.y > 0.0) {
		vec2 uv = d.xz / (d.y + 0.2) * 0.9 + vec2(TIME * 0.012, TIME * 0.004);
		float c = fbm(uv);
		float m = smoothstep(1.0 - cloud_cover, 1.0 - cloud_cover + 0.28, c);
		float sh = fbm(uv + vec2(0.07, 0.05));
		vec3 ccol = mix(vec3(0.80, 0.85, 0.95), vec3(1.0), clamp((c - sh) * 4.0 + 0.6, 0.0, 1.0));
		col = mix(col, ccol, m * smoothstep(0.0, 0.18, d.y));
	}
	COLOR = col;
}
