shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
// Snop reflektora na dachu kasyna: najjaśniejszy przy lampie, rozpływa się ku górze i na brzegach.

uniform vec3 tint : source_color = vec3(1.0, 0.82, 0.55);
uniform float power = 0.16;
varying float up;

void vertex() {
	up = 1.0 - UV.y;
}

void fragment() {
	float rim = pow(abs(dot(normalize(NORMAL), normalize(VIEW))), 1.6);
	ALBEDO = tint * power * rim * pow(1.0 - up, 1.5);
}
