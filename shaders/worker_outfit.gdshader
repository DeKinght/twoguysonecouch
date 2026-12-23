shader_type spatial;
render_mode cull_disabled;
// Ubranie robotnika (gracza). Siatka i maski: tools/characters/worker_parts.py, kolory ustawia
// WorkerOutfit. Kolory to zwykłe sRGB (bez source_color): mnożymy je przez teksturę w sRGB, tak jak
// były namalowane, i dopiero wynik zamieniamy na liniowy.
// UV2 = współrzędne wzoru (1 = ok. 10,6 cm). Tułów ma obwód 16, ręka i noga 8, więc wzór o okresie
// dzielącym 8 nie ma szwu.
// COLOR: R pozycja wzdłuż ręki, G łatka skóry bez tekstury, B wysokość czubka głowy.

uniform sampler2D detail_tex : filter_linear_mipmap_anisotropic;
uniform sampler2D zones_a : filter_linear_mipmap_anisotropic;  // koszula, jeans, pas, metal
uniform sampler2D zones_b : filter_linear_mipmap_anisotropic;  // buty, włosy, cień zarostu
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic;

uniform int part = 0;  // 0 ciało, 1 nakrycie głowy, 2 zarost
uniform vec3 skin_color = vec3(0.996, 0.71, 0.565);
uniform vec3 hair_color = vec3(0.243, 0.133, 0.118);
uniform vec3 hat_color = vec3(0.984, 0.8, 0.204);
uniform float hair_sides = 1.0;  // włosy po bokach i z tyłu (0 = wygolone)
uniform float hair_top = 0.0;    // włosy na czubku głowy
uniform float stubble = 1.0;     // cień zarostu na brodzie

// Tkaniny: 0 gładka, 1 krata, 2 paski, 3 hawajska, 4 moro, 5 lampart, 6 plamy farby, 7 odblaski
uniform int shirt_pattern = 1;
uniform vec3 shirt_a = vec3(0.86, 0.26, 0.25);
uniform vec3 shirt_b = vec3(1.0, 0.74, 0.72);
uniform vec3 shirt_c = vec3(1.0, 1.0, 1.0);
uniform int pants_pattern = 0;
uniform vec3 pants_a = vec3(0.153, 0.337, 0.518);
uniform vec3 pants_b = vec3(1.0, 1.0, 1.0);
uniform vec3 pants_c = vec3(0.8, 0.8, 0.8);
uniform float pants_metal = 0.0;
uniform float long_sleeves = 0.0;
uniform float gloves = 0.0;
uniform vec3 gloves_color = vec3(0.85, 0.65, 0.25);
uniform vec3 belt_color = vec3(0.502, 0.322, 0.176);
uniform vec3 metal_color = vec3(0.804, 0.804, 0.804);
uniform vec3 boots_color = vec3(0.478, 0.329, 0.188);
uniform float boots_metal = 0.0;

const float WRIST = 0.70;

vec3 to_linear(vec3 c) {
	return mix(pow((c + 0.055) / 1.055, vec3(2.4)), c / 12.92, lessThan(c, vec3(0.04045)));
}

#include "fabric.gdshaderinc"

void fragment() {
	vec3 detail = texture(detail_tex, UV).rgb * 2.0;
	vec4 za = texture(zones_a, UV);
	vec4 zb = texture(zones_b, UV);
	float patch = step(0.5, COLOR.g);
	vec3 base;
	float rough = 0.75;
	float metal = 0.0;
	float glow = 0.0;

	if (part == 1) {
		base = hat_color * detail;
		rough = 0.45;
	} else if (part == 2) {
		base = hair_color * detail;
		rough = 0.7;
	} else {
		detail = mix(detail, vec3(1.0), patch);
		za *= 1.0 - patch;
		zb *= 1.0 - patch;
		base = skin_color * detail;
		// Cień zarostu i włosy malowane na skórze.
		base = mix(base, mix(base, hair_color, 0.3), zb.b * stubble);
		vec3 hair = hair_color * detail;
		base = mix(base, hair, zb.g * hair_sides);
		base = mix(base, skin_color, zb.g * (1.0 - hair_sides));
		float front = cos(UV2.x * PI / 8.0);
		float line = mix(0.0, 0.42, smoothstep(-0.1, 0.75, front));
		float crown = patch * step(0.001, COLOR.b) * smoothstep(line - 0.02, line + 0.02, COLOR.b);
		base = mix(base, hair_color, crown * hair_top);

		vec3 shirt = fabric(shirt_pattern, UV2, shirt_a, shirt_b, shirt_c);
		float arm = COLOR.r;
		float bare = clamp(1.0 - za.r - za.g - za.b - za.a, 0.0, 1.0) * step(0.004, arm) * (1.0 - patch);
		base = mix(base, shirt, bare * long_sleeves * (1.0 - smoothstep(WRIST - 0.005, WRIST + 0.005, arm)));
		base = mix(base, gloves_color, bare * gloves * smoothstep(WRIST - 0.045, WRIST - 0.035, arm));

		vec3 pants = fabric(pants_pattern, UV2, pants_a, pants_b, pants_c) * detail;
		base = mix(base, shirt, za.r);
		base = mix(base, pants, za.g);
		base = mix(base, belt_color * detail, za.b);
		base = mix(base, metal_color * detail, za.a);
		base = mix(base, boots_color * detail, zb.r);
		rough = mix(rough, 0.92, max(za.r, za.g));
		rough = mix(rough, 0.6, max(za.b, zb.r));
		rough = mix(rough, 0.35, max(za.a, max(za.g * pants_metal, zb.r * boots_metal)));
		metal = max(za.a * 0.7, max(za.g * pants_metal, zb.r * boots_metal) * 0.75);
	}
	ALBEDO = to_linear(clamp(base, 0.0, 1.0));
	ROUGHNESS = rough;
	METALLIC = metal;
	NORMAL_MAP = texture(normal_tex, UV).rgb;
	NORMAL_MAP_DEPTH = 1.0 - patch;
}
