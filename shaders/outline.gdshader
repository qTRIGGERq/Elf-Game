shader_type spatial;
render_mode cull_front, unshaded;

// Контур методом "перевёрнутой оболочки": толщина постоянна в пикселях экрана.
uniform float px : hint_range(0.0, 8.0) = 1.8;
uniform float darkness : hint_range(0.0, 1.0) = 0.22;

varying vec3 vcol;

void vertex() {
	vcol = COLOR.rgb;
	float d = length((MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz);
	VERTEX += NORMAL * px * 0.0011 * clamp(d, 1.5, 60.0);
}

void fragment() {
	ALBEDO = vcol * darkness + vec3(0.012, 0.0, 0.03);
}
