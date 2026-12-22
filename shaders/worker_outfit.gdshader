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

float hash(vec2 p) {
	p = fract(p * vec2(0.1031, 0.1030) + 0.137);
	p += dot(p, p.yx + 33.33);
	return fract((p.x + p.y) * p.x * 7.31);
}

// Szum powtarzalny w poziomie co `period` komórek.
float noise(vec2 p, float period) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float x0 = mod(i.x, period);
	float x1 = mod(i.x + 1.0, period);
	return mix(mix(hash(vec2(x0, i.y)), hash(vec2(x1, i.y)), f.x),
			mix(hash(vec2(x0, i.y + 1.0)), hash(vec2(x1, i.y + 1.0)), f.x), f.y);
}

// Plamki: odległość do środka najbliższej (xy), kąt (z) i losowa liczba plamki (w).
vec4 spots(vec2 p, float period, float jitter) {
	vec2 cell = floor(p);
	vec4 best = vec4(9.0);
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 c = cell + vec2(float(x), float(y));
			vec2 id = vec2(mod(c.x, period), c.y);
			float r = hash(id + 3.7);
			vec2 center = c + 0.5 + (vec2(r, hash(id + 11.3)) - 0.5) * jitter;
			vec2 d = p - center;
			if (length(d) < best.x) {
				best = vec4(length(d), 0.0, atan(d.y, d.x) + r * 6.28, hash(id + 5.1));
			}
		}
	}
	return best;
}

vec3 fabric(int kind, vec2 uv, vec3 a, vec3 b, vec3 c) {
	if (kind == 1) {
		vec2 t = abs(fract(uv * 1.5) - 0.5);
		vec2 w = fwidth(uv * 1.5) + 0.02;
		vec2 s = smoothstep(vec2(0.25) - w, vec2(0.25) + w, t);
		float n = s.x + s.y;
		return n < 1.0 ? mix(c, b, n) : mix(b, a, n - 1.0);
	}
	if (kind == 2) {
		float t = abs(fract(uv.y) - 0.5);
		float w = fwidth(uv.y) + 0.01;
		return mix(a, b, smoothstep(0.25 - w, 0.25 + w, t));
	}
	if (kind == 3) {
		vec4 f = spots(uv, 8.0, 0.35);
		float petal = 0.27 + 0.11 * cos(f.z * 5.0);
		float leaf = noise(uv * vec2(4.0, 1.5) + 7.0, 32.0);
		vec3 col = mix(a, a * 0.62, smoothstep(0.55, 0.6, leaf));
		col = mix(col, f.w > 0.45 ? b : c, 1.0 - smoothstep(petal - 0.02, petal + 0.02, f.x));
		return mix(col, vec3(1.0, 0.85, 0.25), 1.0 - smoothstep(0.07, 0.1, f.x));
	}
	if (kind == 4) {
		float n1 = noise(uv * 1.0, 8.0) * 0.65 + noise(uv * 3.0 + 5.0, 24.0) * 0.35;
		float n2 = noise(uv * 1.0 + 31.0, 8.0) * 0.65 + noise(uv * 3.0 + 57.0, 24.0) * 0.35;
		vec3 col = mix(a, b, smoothstep(0.51, 0.53, n1));
		return mix(col, c, smoothstep(0.58, 0.6, n2));
	}
	if (kind == 5) {
		vec4 f = spots(uv * 2.0, 16.0, 0.5);
		float edge = 0.33 + 0.07 * sin(f.z * 3.0 + f.w * 9.0);
		float ring = smoothstep(edge - 0.17, edge - 0.12, f.x) * (1.0 - smoothstep(edge, edge + 0.04, f.x));
		ring *= smoothstep(-0.75, -0.55, sin(f.z * 2.0 + f.w * 5.0));
		vec3 col = mix(a, b, 1.0 - smoothstep(edge - 0.12, edge - 0.06, f.x));
		return mix(col, c, ring);
	}
	if (kind == 6) {
		vec4 f = spots(uv * 1.0, 8.0, 0.8);
		float r = (0.06 + 0.24 * f.w * f.w) * (1.0 + 0.25 * sin(f.z * 4.0) + 0.15 * sin(f.z * 7.0));
		vec4 g = spots(uv * 3.0 + vec2(0.0, 9.0), 24.0, 0.9);
		vec3 col = mix(a, c, 1.0 - smoothstep(0.13 * g.w, 0.13 * g.w + 0.04, g.x));
		return mix(col, f.w > 0.55 ? b : c, 1.0 - smoothstep(r, r + 0.03, f.x));
	}
	if (kind == 7) {
		// pasy dookoła: jeden na klatce / udzie, jeden niżej
		float t = abs(mod(uv.y, 3.2) - 1.9);
		vec3 col = mix(b, a, smoothstep(0.42, 0.45, t));
		return mix(c, col, smoothstep(0.24, 0.27, t));
	}
	return a;
}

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
