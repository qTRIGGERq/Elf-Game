shader_type spatial;
render_mode cull_disabled, diffuse_lambert, specular_disabled;

uniform float wind_strength : hint_range(0.0, 0.6) = 0.16;
uniform float wind_speed : hint_range(0.0, 5.0) = 1.5;
uniform vec3 tint_a = vec3(1.0, 1.0, 0.85);
uniform vec3 tint_b = vec3(0.78, 0.95, 0.72);

varying vec3 vcol;

void vertex() {
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float h = clamp(VERTEX.y * 1.8, 0.0, 1.0);
	float w = sin(TIME * wind_speed + wp.x * 0.35 + wp.z * 0.27) + 0.5 * sin(TIME * 2.3 + wp.x * 0.9 - wp.z * 0.6);
	VERTEX.x += w * wind_strength * h * h;
	VERTEX.z += 0.6 * w * wind_strength * h * h;
	float n = 0.5 + 0.5 * sin(wp.x * 0.11 + sin(wp.z * 0.13) * 2.0);
	vcol = COLOR.rgb * mix(tint_a, tint_b, n);
	NORMAL = vec3(0.0, 1.0, 0.0);
}

void fragment() {
	ALBEDO = vcol;
	ROUGHNESS = 1.0;
}

void light() {
	float ndl = dot(NORMAL, LIGHT);
	float lit = smoothstep(-0.1, 0.25, ndl) * ATTENUATION;
	vec3 shade = mix(vec3(0.62, 0.58, 0.8), vec3(1.0), lit);
	DIFFUSE_LIGHT += LIGHT_COLOR * shade / PI;
}
