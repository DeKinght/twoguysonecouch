shader_type spatial;
render_mode shadows_disabled;
// Żarówki girland w kasynie (casino_decor.gd): ciepłe, każda oddycha w swoim rytmie, a co któraś leniwie przygasa.

varying float k;

void vertex() {
	float id = float(INSTANCE_ID);
	float r = fract(sin(id * 12.9898) * 43758.5453);
	k = 0.86 + 0.14 * sin(TIME * (0.7 + r) + r * 40.0);
	k *= mix(1.0, 0.35, step(0.93, r) * step(0.0, sin(TIME * 0.6 + r * 90.0)));
}

void fragment() {
	ALBEDO = vec3(1.0, 0.86, 0.60);
	ROUGHNESS = 0.4;
	EMISSION = vec3(1.0, 0.66, 0.30) * 1.9 * k;
}
