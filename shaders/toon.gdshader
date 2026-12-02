shader_type spatial;
render_mode diffuse_lambert, specular_disabled;

// Мультяшное освещение в духе аниме-игр: чёткая граница света/тени, холодные тени, контровой свет.
uniform vec3 shadow_tint = vec3(0.55, 0.50, 0.75);
uniform float softness : hint_range(0.01, 0.5) = 0.08;
uniform float rim_strength : hint_range(0.0, 2.0) = 0.3;
uniform float rim_power : hint_range(0.5, 8.0) = 3.0;
uniform float emit_amount : hint_range(0.0, 2.0) = 0.0;
uniform float sway : hint_range(0.0, 3.0) = 0.0;
uniform float glow_strength : hint_range(0.0, 4.0) = 1.8;
uniform float flash : hint_range(0.0, 1.0) = 0.0;
uniform vec3 flash_color : source_color = vec3(1.0, 0.25, 0.2);

varying vec3 vcol;
varying float vglow;

void vertex() {
	vcol = COLOR.rgb;
	vglow = COLOR.a;
	if (sway > 0.0) {
		vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
		float h = max(VERTEX.y, 0.0);
		float k = h * h * 0.0035 * sway;
		VERTEX.x += sin(TIME * 1.2 + wp.x * 0.2 + wp.z * 0.17) * k;
		VERTEX.z += cos(TIME * 0.9 + wp.x * 0.15 - wp.z * 0.2) * k * 0.7;
	}
}

void fragment() {
	vec3 c = mix(vcol, flash_color, flash);
	ALBEDO = c;
	ROUGHNESS = 1.0;
	float fr = pow(1.0 - clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0), rim_power);
	EMISSION = c * (emit_amount + vglow * glow_strength) + mix(vec3(1.0), c, 0.4) * fr * rim_strength * 0.35 + flash_color * flash * 0.4;
}

void light() {
	float ndl = dot(NORMAL, LIGHT);
	float lit = smoothstep(0.0, softness, ndl) * ATTENUATION;
	vec3 shade = mix(shadow_tint, vec3(1.0), lit);
	DIFFUSE_LIGHT += LIGHT_COLOR * shade / PI;
}
