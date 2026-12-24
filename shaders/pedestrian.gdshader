shader_type spatial;
render_mode cull_disabled;
// Przechodzień z losowymi kolorami. Podstawą jest malowana tekstura oryginału, a kolor strefy (skóra, włosy, ubrania)
// dodaje do niej tylko różnicę między nowym a namalowanym - cienie, szwy, plamy i fałdy zostają.
// Maski stref robi tools/characters/ped_zones.py, kolory losuje i ustawia PedLook. Kolory to zwykłe sRGB
// (bez source_color): liczymy w sRGB, tak jak były namalowane, i dopiero wynik zamieniamy na liniowy.

uniform sampler2D paint_tex : filter_linear_mipmap_anisotropic;
uniform sampler2D surface_tex : filter_linear_mipmap_anisotropic;  // G szorstkość, B metal
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic;
uniform sampler2D zones_a : filter_linear_mipmap_anisotropic;  // skóra, włosy, góra, dół
uniform sampler2D zones_b : filter_linear_mipmap_anisotropic;  // czapka, buty, dodatek 1, dodatek 2

uniform vec3 delta[8];  // nowy kolor strefy - namalowany
// Cień w strefie = jasność tekstury * gain + bias (1 tam, gdzie tekstura ma kolor bazowy strefy).
uniform vec4 gain_a = vec4(0.0);
uniform vec4 bias_a = vec4(1.0);
uniform vec4 gain_b = vec4(0.0);
uniform vec4 bias_b = vec4(1.0);

vec3 to_linear(vec3 c) {
	return mix(pow((c + 0.055) / 1.055, vec3(2.4)), c / 12.92, lessThan(c, vec3(0.04045)));
}

void fragment() {
	vec3 paint = texture(paint_tex, UV).rgb;
	float light = dot(paint, vec3(0.299, 0.587, 0.114));
	vec4 a = texture(zones_a, UV) * clamp(light * gain_a + bias_a, 0.35, 1.4);
	vec4 b = texture(zones_b, UV) * clamp(light * gain_b + bias_b, 0.35, 1.4);
	paint += delta[0] * a.r + delta[1] * a.g + delta[2] * a.b + delta[3] * a.a;
	paint += delta[4] * b.r + delta[5] * b.g + delta[6] * b.b + delta[7] * b.a;
	vec2 surface = texture(surface_tex, UV).gb;
	ALBEDO = to_linear(clamp(paint, 0.0, 1.0));
	ROUGHNESS = surface.x;
	METALLIC = surface.y;
	NORMAL_MAP = texture(normal_tex, UV).rgb;
}
