shader_type spatial;
render_mode cull_disabled;
// Ubranie robotnika (gracza). Podstawą jest ręcznie malowana tekstura oryginału: domyślny strój to dokładnie ona (krata,
// rysy na kasku, plamki farby, przetarcia), a inny kolor dodaje do niej tylko różnicę między sobą a domyślnym.
// Siatka i maski: tools/characters/worker_parts.py, kolory ustawia WorkerOutfit. Kolory to zwykłe sRGB (bez source_color): mnożymy je przez teksturę w sRGB, tak jak
// były namalowane, i dopiero wynik zamieniamy na liniowy.
// UV2 = współrzędne wzoru (1 = ok. 10,6 cm). Tułów ma obwód 16, ręka i noga 8, więc wzór o okresie
// dzielącym 8 nie ma szwu.
// COLOR: R pozycja wzdłuż ręki, G łatka skóry bez tekstury, B wysokość czubka głowy.

uniform sampler2D paint_tex : filter_linear_mipmap_anisotropic;  // malowany oryginał
uniform sampler2D surface_tex : filter_linear_mipmap_anisotropic;  // G szorstkość, B metal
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

// Kolory domyślne (WorkerLook.DEFAULT) - przy nich tekstura zostaje nietknięta.
const vec3 SKIN = vec3(0.99608, 0.7098, 0.56471);
const vec3 HAIR = vec3(0.24314, 0.13333, 0.11765);
const vec3 HAT = vec3(0.98431, 0.8, 0.20392);
const vec3 SHIRT_A = vec3(0.85882, 0.25882, 0.25098);
const vec3 SHIRT_C = vec3(1.0, 0.8, 0.78039);
const vec3 PANTS = vec3(0.15294, 0.33725, 0.51765);
const vec3 BELT = vec3(0.50196, 0.32157, 0.17647);
const vec3 METAL = vec3(0.80392);
const vec3 BOOTS = vec3(0.47843, 0.32941, 0.18824);

vec3 to_linear(vec3 c) {
	return mix(pow((c + 0.055) / 1.055, vec3(2.4)), c / 12.92, lessThan(c, vec3(0.04045)));
}

#include "fabric.gdshaderinc"

// Kominiarka: czaszka i uszy pod dzianiną nie są rysowane (uszy by ją wypychały). Układ głowy: CharacterModel.head_frame.
uniform float masked = 0.0;
uniform mat4 to_head;
varying vec3 world_at;

void vertex() {
	world_at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	if (masked > 0.5) {
		vec3 h = (to_head * vec4(world_at, 1.0)).xyz;
		if (h.y > -0.265 && h.y < 0.15 && h.z < 0.085 && length(h.xz) < 0.30) {
			discard;
		}
	}
	vec3 detail = texture(detail_tex, UV).rgb * 2.0;
	float shade = dot(detail, vec3(0.3333));
	vec3 paint = texture(paint_tex, UV).rgb;
	vec4 za = texture(zones_a, UV);
	vec4 zb = texture(zones_b, UV);
	vec2 surface = texture(surface_tex, UV).gb;
	float patch = step(0.5, COLOR.g);  // dorobione ścianki bez tekstury (czaszka pod kaskiem, broda pod wąsem)
	vec3 base;
	float rough = surface.x;
	float metal = surface.y;

	if (part == 1) {
		base = paint + (hat_color - HAT) * shade;
	} else if (part == 2) {
		base = paint + (hair_color - HAIR) * shade;
	} else {
		za *= 1.0 - patch;
		zb *= 1.0 - patch;
		paint = mix(paint, SKIN, patch);
		shade = mix(shade, 1.0, patch);
		rough = mix(rough, 0.75, patch);
		metal *= 1.0 - patch;
		vec3 hair = paint + (hair_color - HAIR) * shade;
		base = paint + (skin_color - SKIN) * shade;
		base = mix(base, hair, zb.g * hair_sides);
		base = mix(base, skin_color, zb.g * (1.0 - hair_sides));
		base = mix(base, skin_color, zb.b * (1.0 - stubble));
		float front = cos(UV2.x * PI / 8.0);
		float line = mix(0.0, 0.42, smoothstep(-0.1, 0.75, front));
		float crown = patch * step(0.001, COLOR.b) * smoothstep(line - 0.02, line + 0.02, COLOR.b);
		base = mix(base, hair_color, crown * hair_top);

		vec3 shirt = fabric(shirt_pattern, UV2, shirt_a, shirt_b, shirt_c);
		vec3 sewn = shirt * clamp(shade, 0.6, 1.25);
		if (shirt_pattern == 1) {
			// Malowana krata: jak jasne jest to miejsce, tyle drugiego koloru.
			float light = clamp((paint.g - SHIRT_A.g) / (SHIRT_C.g - SHIRT_A.g), 0.0, 1.0);
			sewn = paint + mix(shirt_a, shirt_c, light) - mix(SHIRT_A, SHIRT_C, light);
		}
		float arm = COLOR.r;
		float bare = clamp(1.0 - za.r - za.g - za.b - za.a, 0.0, 1.0) * step(0.004, arm) * (1.0 - patch);
		base = mix(base, shirt, bare * long_sleeves * (1.0 - smoothstep(WRIST - 0.005, WRIST + 0.005, arm)));
		base = mix(base, gloves_color, bare * gloves * smoothstep(WRIST - 0.045, WRIST - 0.035, arm));

		vec3 cloth = pants_pattern == 0 ? pants_a : fabric(pants_pattern, UV2, pants_a, pants_b, pants_c);
		base = mix(base, sewn, za.r);
		base = mix(base, paint + (cloth - PANTS) * shade, za.g);
		base = mix(base, paint + (belt_color - BELT) * shade, za.b);
		base = mix(base, paint + (metal_color - METAL) * shade, za.a);
		base = mix(base, paint + (boots_color - BOOTS) * shade, zb.r);
		rough = mix(rough, 0.35, max(za.g * pants_metal, zb.r * boots_metal));
		metal = max(metal, max(za.g * pants_metal, zb.r * boots_metal) * 0.75);
	}
	ALBEDO = to_linear(clamp(base, 0.0, 1.0));
	ROUGHNESS = rough;
	METALLIC = metal;
	NORMAL_MAP = texture(normal_tex, UV).rgb;
	NORMAL_MAP_DEPTH = 1.0 - patch;
}
