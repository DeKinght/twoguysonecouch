// Wspólny kod building.gdshader (nieprzezroczyste) i decor_leaf.gdshader (LEAVES: zieleń z wycinanymi liśćmi).
// Budynki tła (tools/buildings) i dekoracje miasta (tools/decor). Jeden materiał na wszystkie modele:
//   UV.x  = slot materiału (kolejność jak SLOTS w tools/buildings/geo.py), UV.y = liczba losowa,
//   UV2   = współrzędne szyby / szyldu / markizy.
// INSTANCE_CUSTOM (MultiMesh, WorldGenerator._add_building): x = kolor ścian, y = kolor dachu,
//   z = akcent (drzwi, markizy, okiennice), w = ziarno (szyld, okna: firanki, meble, światło); od 256 = zakład.
// Ściany i dachy: tekstury `surfaces` (tools/textures/prepare.py) nakładane z pozycji w metrach i mnożone przez
// kolor budynku; pozostałe wzory liczone w shaderze.

uniform sampler2D signs : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
// Warstwy: 0 tynk, 1 cegła, 2 deski, 3 kamień, 4 beton, 5 blacha, 6 dachówka, 7 gont, 8 papa, 9 blacha lakierowana,
// 10 ocynk, 11 blacha pordzewiała (z siedziby).
// R = odcień (0,5 = średnia), G/B = nachylenie.
uniform sampler2DArray surfaces : filter_linear_mipmap_anisotropic, repeat_enable;
#ifdef LEAVES
// Gałązki (tools/decor/leaves.py): RGB = mnożnik koloru, A = kształt; UV2 = miejsce w atlasie, UV.y = światło.
uniform sampler2D leaves : filter_linear_mipmap_anisotropic, repeat_disable;
#endif
uniform sampler2D labels : source_color, filter_linear_mipmap_anisotropic, repeat_disable;  // naklejki 8 x 2 (tools/buildings/labels.py)
#ifndef LEAVES
// Okna mieszkań (tools/preview/window_rooms.tscn + tools/textures/windows.py): pokoje (ściany i to, co przy nich stoi),
// wycięte meble (warstwy 16-23: biura; górna połowa = środek pokoju, dolna = przy oknie), rzeczy na parapet (A = kształt), tkaniny (R, B = wzory, G = cień, A = krycie). Wszystkie po 16 warstw.
uniform sampler2DArray window_rooms : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2DArray window_things : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2DArray window_sills : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2DArray window_cloth : filter_linear_mipmap_anisotropic, repeat_enable;
#endif
uniform sampler2D decor_signs : source_color, filter_linear_mipmap_anisotropic, repeat_disable;  // billboardy, znaki (tools/decor/ads.py)
uniform sampler2D street_names : source_color, filter_linear_mipmap_anisotropic, repeat_disable; // tabliczki z nazwami ulic 4 x 16 (tools/decor/streets.py)
// Budynek postawiony pojedynczo (bez MultiMesh): to samo co INSTANCE_CUSTOM.
instance uniform vec4 look = vec4(-1.0, 0.0, 0.0, 0.0);

const vec3 WALL[16] = {
	vec3(0.86, 0.80, 0.68), vec3(0.89, 0.86, 0.79), vec3(0.85, 0.68, 0.45), vec3(0.80, 0.58, 0.47),
	vec3(0.62, 0.70, 0.62), vec3(0.62, 0.70, 0.77), vec3(0.88, 0.77, 0.50), vec3(0.74, 0.64, 0.62),
	vec3(0.90, 0.90, 0.88), vec3(0.55, 0.56, 0.57), vec3(0.72, 0.70, 0.66), vec3(0.42, 0.52, 0.60),
	vec3(0.70, 0.71, 0.70), vec3(0.36, 0.47, 0.40), vec3(0.66, 0.36, 0.28), vec3(0.78, 0.72, 0.58)
};
const vec3 WALL2[16] = {   // cokół, płyciny - dobrane do ściany
	vec3(0.60, 0.50, 0.40), vec3(0.50, 0.52, 0.54), vec3(0.58, 0.40, 0.28), vec3(0.52, 0.36, 0.31),
	vec3(0.42, 0.47, 0.42), vec3(0.38, 0.45, 0.53), vec3(0.62, 0.47, 0.30), vec3(0.47, 0.38, 0.38),
	vec3(0.33, 0.34, 0.36), vec3(0.28, 0.29, 0.31), vec3(0.42, 0.40, 0.38), vec3(0.30, 0.35, 0.40),
	vec3(0.40, 0.41, 0.42), vec3(0.45, 0.45, 0.43), vec3(0.46, 0.42, 0.38), vec3(0.45, 0.40, 0.34)
};
const vec3 BRICK[4] = { vec3(0.60, 0.29, 0.21), vec3(0.50, 0.25, 0.20), vec3(0.68, 0.42, 0.29), vec3(0.56, 0.34, 0.27) };
const vec3 ROOF[8] = {
	vec3(0.62, 0.27, 0.18), vec3(0.50, 0.21, 0.16), vec3(0.70, 0.38, 0.24), vec3(0.42, 0.25, 0.19),
	vec3(0.25, 0.26, 0.28), vec3(0.34, 0.35, 0.37), vec3(0.30, 0.25, 0.23), vec3(0.36, 0.28, 0.22)
};
const vec3 ACCENT[8] = {
	vec3(0.48, 0.13, 0.11), vec3(0.13, 0.32, 0.24), vec3(0.15, 0.25, 0.42), vec3(0.62, 0.42, 0.14),
	vec3(0.30, 0.18, 0.12), vec3(0.18, 0.19, 0.21), vec3(0.20, 0.42, 0.45), vec3(0.55, 0.28, 0.16)
};
// sloty o stałym kolorze: rgb + szorstkość (zera = kolor z palety)
const vec3 PAINT[8] = {   // kontenery, wieże ciśnień
	vec3(0.62, 0.20, 0.14), vec3(0.14, 0.33, 0.50), vec3(0.20, 0.40, 0.30), vec3(0.80, 0.47, 0.13),
	vec3(0.66, 0.67, 0.65), vec3(0.45, 0.25, 0.17), vec3(0.13, 0.44, 0.47), vec3(0.76, 0.66, 0.30)
};
// Auta na parkingach piętrowych (tools/buildings/town.py: auto). Slot "paint" z UV2.x = 100 + numer: 0-11 lakier (kolory
// jak w NpcCars.PALETTE, spokojniejsze), dalej części; UV2.y = zacienienie (1 = w pełnym świetle).
const vec4 CAR[27] = {   // sRGB + szorstkość
	vec4(0.88, 0.87, 0.83, 0.30), vec4(0.64, 0.66, 0.69, 0.28), vec4(0.33, 0.35, 0.38, 0.30), vec4(0.12, 0.13, 0.15, 0.25),
	vec4(0.60, 0.13, 0.11, 0.30), vec4(0.14, 0.25, 0.46, 0.30), vec4(0.17, 0.33, 0.24, 0.32), vec4(0.70, 0.64, 0.52, 0.32),
	vec4(0.40, 0.10, 0.15, 0.30), vec4(0.42, 0.57, 0.66, 0.30), vec4(0.80, 0.62, 0.20, 0.32), vec4(0.50, 0.52, 0.53, 0.28),
	vec4(0.13, 0.17, 0.20, 0.08), vec4(0.10, 0.10, 0.11, 0.75), vec4(0.70, 0.71, 0.73, 0.28), vec4(0.07, 0.07, 0.075, 0.95),   // 12 szyba, 13 plastik, 14 chrom, 15 opona
	vec4(0.78, 0.80, 0.80, 0.15), vec4(0.50, 0.05, 0.05, 0.20), vec4(0.85, 0.45, 0.08, 0.25), vec4(0.86, 0.86, 0.84, 0.40),   // 16 reflektor, 17 tylna lampa, 18 kierunkowskaz, 19 tablica
	vec4(0.05, 0.05, 0.06, 0.80), vec4(0.40, 0.29, 0.20, 0.85), vec4(0.38, 0.38, 0.39, 0.60), vec4(0.42, 0.22, 0.13, 0.95),   // 20 szczelina, 21 wnętrze, 22 szare, 23 rdza
	vec4(0.80, 0.73, 0.60, 0.60), vec4(0.55, 0.36, 0.20, 0.70), vec4(0.45, 0.13, 0.11, 0.45)   // 24 kremowe, 25 drewno, 26 czerwone
};
const vec3 LEAF[8] = {    // odcienie zieleni (jeden na drzewo / krzak)
	vec3(0.29, 0.50, 0.20), vec3(0.23, 0.44, 0.20), vec3(0.37, 0.54, 0.22), vec3(0.20, 0.40, 0.22),
	vec3(0.33, 0.49, 0.25), vec3(0.25, 0.47, 0.25), vec3(0.41, 0.53, 0.21), vec3(0.21, 0.42, 0.18)
};
const vec3 FLOWER[6] = {
	vec3(0.86, 0.20, 0.22), vec3(0.95, 0.76, 0.20), vec3(0.93, 0.91, 0.88), vec3(0.62, 0.35, 0.74), vec3(0.93, 0.48, 0.60), vec3(0.95, 0.50, 0.16)
};
const vec4 FIX[64] = {
	vec4(0.0), vec4(0.0), vec4(0.0), vec4(0.0),
	vec4(0.55, 0.36, 0.21, 0.8), vec4(0.27, 0.18, 0.12, 0.85), vec4(0.60, 0.59, 0.56, 0.95), vec4(0.62, 0.58, 0.51, 0.9),
	vec4(0.84, 0.81, 0.74, 0.85), vec4(0.0), vec4(0.0), vec4(0.0),
	vec4(0.27, 0.27, 0.27, 0.95), vec4(0.0), vec4(0.57, 0.59, 0.60, 0.5), vec4(0.88, 0.87, 0.84, 0.5),
	vec4(0.15, 0.16, 0.17, 0.5), vec4(0.32, 0.20, 0.13, 0.6), vec4(0.0, 0.0, 0.0, 0.08), vec4(0.0, 0.0, 0.0, 0.06),
	vec4(0.0, 0.0, 0.0, 0.06), vec4(0.62, 0.72, 0.72, 0.15), vec4(0.0), vec4(0.40, 0.24, 0.14, 0.6),
	vec4(0.74, 0.74, 0.72, 0.5), vec4(0.17, 0.18, 0.19, 0.5), vec4(0.66, 0.68, 0.69, 0.4), vec4(0.48, 0.50, 0.52, 0.45),
	vec4(0.33, 0.52, 0.44, 0.6), vec4(0.0), vec4(1.0, 0.82, 0.55, 0.5), vec4(0.25, 0.40, 0.18, 0.95),
	vec4(0.62, 0.33, 0.21, 0.9), vec4(0.0), vec4(0.0), vec4(0.0),
	vec4(1.0, 0.35, 0.25, 0.4), vec4(0.88, 0.88, 0.86, 0.6), vec4(0.70, 0.14, 0.11, 0.6), vec4(0.86, 0.64, 0.12, 0.6),
	vec4(0.16, 0.30, 0.55, 0.6), vec4(0.03, 0.03, 0.035, 0.95), vec4(0.0), vec4(0.0),
	vec4(0.42, 0.24, 0.14, 0.95), vec4(0.45, 0.29, 0.17, 0.85),
	// dekoracje: liście, igły, kora, brzoza, kwiat, ziemia, guma, skała
	vec4(0.0), vec4(0.17, 0.33, 0.19, 0.95), vec4(0.34, 0.25, 0.18, 0.95), vec4(0.84, 0.82, 0.76, 0.85),
	vec4(0.0), vec4(0.23, 0.16, 0.11, 1.0), vec4(0.10, 0.10, 0.11, 0.65), vec4(0.52, 0.50, 0.46, 0.95),
	// woda, karton, reklama, ikona, lakier, piasek, trawa, panel słoneczny, kwitnące drzewo
	vec4(0.16, 0.36, 0.40, 0.06), vec4(0.62, 0.46, 0.29, 0.9), vec4(0.0), vec4(0.0),
	vec4(0.0), vec4(0.80, 0.68, 0.45, 1.0), vec4(0.40, 0.56, 0.20, 0.95), vec4(0.05, 0.09, 0.19, 0.12), vec4(0.94, 0.60, 0.69, 0.95), vec4(0.0, 0.0, 0.0, 0.45)
};

varying flat vec3 v_col;
varying flat vec4 v_prop;    // slot, losowa, ziarno budynku, szorstkość
varying flat vec3 v_uax;     // osie ściany (układ modelu)
varying flat vec3 v_vax;
varying flat vec3 v_uview;   // te same osie w układzie kamery
varying flat vec3 v_vview;
varying vec3 v_pos;
varying vec3 v_ray;          // od kamery do punktu, w osiach (u, v, w głąb ściany)

float hash(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

float noise3(vec3 p) {
	float z = floor(p.z);
	return mix(noise(p.xy + z * 17.3), noise(p.xy + (z + 1.0) * 17.3), smoothstep(0.0, 1.0, p.z - z));
}

vec3 lin(vec3 c) {
	return mix(pow((c + 0.055) / 1.055, vec3(2.4)), c / 12.92, lessThan(c, vec3(0.04045)));
}

void vertex() {
	int slot = clamp(int(UV.x * 64.0), 0, 63);
	vec4 k = look.x >= 0.0 ? look : INSTANCE_CUSTOM;
	int wi = clamp(int(k.x + 0.5), 0, 15);
	int ri = clamp(int(k.y + 0.5), 0, 7);
	int ai = clamp(int(k.z + 0.5), 0, 7);
	vec3 c = FIX[slot].rgb;
	float rough = FIX[slot].a;
	if (slot == 0 || slot == 3 || slot == 43) { c = WALL[wi]; rough = 0.92; }
	else if (slot == 1) { c = WALL2[wi]; rough = 0.92; }
	else if (slot == 2) { c = BRICK[wi % 4]; rough = 0.93; }
	else if (slot == 9 || slot == 11) { c = ROOF[ri]; rough = 0.85; }
	else if (slot == 10) { c = ROOF[ri]; rough = 0.45; }
	else if (slot == 13) { c = WALL[wi]; rough = 0.55; }
	else if (slot == 22 || slot == 29) { c = ACCENT[ai]; rough = 0.6; }
	else if (slot == 42) { c = 0.35 + 0.6 * fract(UV.y * vec3(7.3, 13.7, 29.1)); rough = 0.95; }
	else if (slot == 36) { c = mix(c, vec3(0.3, 0.8, 1.0), float(ai % 2)); }
	else if (slot == 46) { c = LEAF[(wi + ri) % 8]; rough = 0.8; }
	else if (slot == 47) { c *= 0.85 + 0.05 * float(ri); }
	else if (slot == 50) { c = FLOWER[(wi + int(UV.y * 2.0) * 3) % 6]; rough = 0.8; }
	else if (slot == 58 && UV2.x > 99.0) {   // auto na parkingu
		int part = clamp(int(UV2.x - 99.5), 0, 26);
		if (part == 0) { part = (wi * 5 + ri) % 12; }          // lakier: GarageCars
		c = CAR[part].rgb;
		rough = CAR[part].a;
		slot = 64 + part;
	}
	else if (slot == 58) { c = PAINT[wi % 8]; rough = 0.55; }
	v_col = lin(c);
	v_prop = vec4(float(slot), slot >= 64 && ai > 0 ? 0.5 : UV.y, k.w, rough);
	if (slot == 56) { v_prop.z = k.x; }                                                                  // numer reklamy
	else if (slot == 57 && int(UV.y * 8.0) == 2) { v_prop.z = abs(NORMAL.x) > 0.5 ? k.y : k.x; }           // numer nazwy ulicy (górna tabliczka / dolna)
	v_pos = VERTEX;
#ifndef STILL
	if (slot == 46 || slot == 47 || slot == 50 || slot == 60 || slot == 62) {   // zieleń kołysze się na wietrze
		vec3 at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
		float t = TIME * 1.3 + (at.x + at.z) * 0.35;
		VERTEX.xz += vec2(sin(t) + 0.4 * sin(t * 2.7 + at.y * 2.0), cos(t * 0.8) * 0.7) * 0.012 * max(VERTEX.y, 0.0);
	}
#endif
	vec3 n = NORMAL;
	v_uax = abs(n.y) > 0.98 ? vec3(1.0, 0.0, 0.0) : normalize(cross(vec3(0.0, 1.0, 0.0), n));
	v_vax = cross(n, v_uax);
	mat3 mv = mat3(MODELVIEW_MATRIX);
	v_uview = mv * v_uax;
	v_vview = mv * v_vax;
	vec3 cam = (inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz;
	vec3 d = VERTEX - cam;
	v_ray = vec3(dot(d, v_uax), dot(d, v_vax), -dot(d, n));
}

// Warstwa `surfaces` powtarzana co `size` metrów: x = mnożnik koloru, yz = wychylenie normalnej.
vec3 surf(int layer, vec2 p, float size) {
	vec3 t = texture(surfaces, vec3(p.x / size, -p.y / size, float(layer))).rgb;
	return vec3(t.r * 2.0, (t.gb - 0.5) * 2.0);
}

// To samo na bryłach obrotowych: rzut z osi X i Z zamiast układu ścianki, żeby wzór nie powtarzał się na każdej fasecie.
vec3 surf_round(int layer, float shift, float size) {
	if (abs(v_vax.y) < 0.5) { return surf(layer, v_pos.xz + shift, size); }
	float k = smoothstep(0.25, 0.75, v_uax.x * v_uax.x);
	return mix(surf(layer, v_pos.zy + shift, size), surf(layer, v_pos.xy + shift, size), k);
}

// Pokój za szybą: promień trafia w ściany / podłogę / sufit pudełka `size`.
// Zwraca kolor (rgb) i jasność malejącą w głąb (a).
vec4 room(vec2 q, vec3 size, vec3 ray, float rnd, bool shop) {
	vec3 r = ray + vec3(1e-5);
	r.z = max(r.z, 0.001);
	vec3 p = vec3(q, 0.0);
	vec3 lim = vec3(r.x > 0.0 ? size.x : 0.0, r.y > 0.0 ? size.y : 0.0, size.z);
	vec3 t = (lim - p) / r;
	float m = min(t.x, min(t.y, t.z));
	vec3 h = p + r * m;
	vec3 c = mix(vec3(0.62, 0.50, 0.36), vec3(0.45, 0.52, 0.55), fract(rnd * 5.7)) * (0.7 + 0.5 * fract(rnd * 11.3));
	if (m >= t.y) {
		c = r.y > 0.0 ? vec3(0.8, 0.77, 0.7) : vec3(0.28, 0.17, 0.09);
		if (shop && r.y > 0.0) {   // świetlówki na suficie
			c = mix(vec3(0.62), vec3(1.5), step(abs(fract(h.x / 1.5) - 0.5), 0.07) * step(0.2, fract(h.z / 1.2)));
		} else if (shop) {         // płytki
			vec2 g = floor(h.xz / 0.5);
			c = mix(vec3(0.42, 0.38, 0.33), vec3(0.33, 0.29, 0.25), mod(g.x + g.y, 2.0));
		}
	} else if (shop) {
		vec2 w = m >= t.z ? h.xy : h.zy;
		float kind = fract(rnd * 7.31);
		float one = hash(floor(vec2(w.x / 0.62, w.y / 0.42)) + floor(rnd * 90.0));
		vec3 tint = 0.5 + 0.5 * cos(TAU * (one + vec3(0.0, 0.33, 0.67)));
		c = mix(vec3(0.70, 0.64, 0.54), vec3(0.56, 0.61, 0.60), fract(rnd * 5.7));
		if (kind < 0.5) {          // regał: towar ustawiony grupami po kilka takich samych
			float y = fract(w.y / 0.42) * 0.42;
			float wide = one < 0.4 ? 0.10 : (one < 0.75 ? 0.155 : 0.31);
			float x = fract(w.x / wide) - 0.5;
			float tall = 0.17 + 0.17 * fract(one * 9.7);
			c = vec3(0.30, 0.25, 0.20);
			if (w.y > 2.2) {
				c = vec3(0.70, 0.64, 0.54);
			} else if (y < 0.03) {
				c = vec3(0.62, 0.55, 0.44);
			} else if (one > 0.08 && y < tall) {
				float neck = one < 0.4 && y > tall * 0.68 ? 0.14 : 0.42;
				if (abs(x) < neck) {
					c = mix(vec3(0.62), tint, 0.55) * (1.0 - 0.9 * x * x);
					if (y > tall * 0.22 && y < tall * 0.5) { c = mix(c, vec3(0.88, 0.85, 0.78), 0.75); }
				}
			}
			c *= 0.75 + 0.25 * smoothstep(0.0, 0.12, 0.42 - y);
		} else if (kind < 0.78) {  // wieszaki z ubraniami, wyżej półka
			float k = floor(w.x / 0.11);
			float q = hash(vec2(k, floor(rnd * 50.0)));
			float x = fract(w.x / 0.11) - 0.5;
			if (abs(w.y - 1.72) < 0.02 || abs(w.y - 0.86) < 0.012) {
				c = vec3(0.12);
			} else if (w.y < 1.66 && w.y > 0.72 + 0.35 * q && q > 0.1) {
				c = (0.55 + 0.7 * fract(q * 13.7)) * mix(vec3(0.42), 0.5 + 0.5 * cos(TAU * (floor(q * 7.0) / 7.0 + vec3(0.0, 0.3, 0.6))), 0.24) * (1.0 - 1.6 * x * x);
			} else if (w.y > 1.98 && w.y < 2.16 && one > 0.35) {
				c = mix(vec3(0.6), tint, 0.3);
			}
		} else {                   // salon: obrazy w ramach, sofa, listwa
			vec2 a = abs(vec2(fract(w.x / 1.05) - 0.5, (w.y - 1.65)) * vec2(1.05, 1.0));
			if (a.x < 0.34 && a.y < 0.40) {
				c = a.x > 0.29 || a.y > 0.35 ? vec3(0.42, 0.30, 0.14) : mix(vec3(0.75, 0.70, 0.60), mix(vec3(0.38), tint, 0.38), smoothstep(0.35, 0.65, noise(w * 6.0 + rnd * 40.0)));
			} else if (w.y < 0.42 || (w.y < 0.82 && fract(w.x / 1.5) > 0.06 && m >= t.z)) {
				c = mix(vec3(0.34, 0.20, 0.16), vec3(0.18, 0.26, 0.30), fract(rnd * 3.3)) * (0.8 + 0.3 * step(0.42, w.y));
			}
		}
	} else if (m >= t.z) {   // obraz i szafka przy tylnej ścianie
		vec2 a = abs(h.xy - vec2(size.x * (0.3 + 0.4 * fract(rnd * 3.1)), 1.5));
		if (a.x < 0.45 && a.y < 0.32) { c = 0.2 + 0.6 * fract(rnd * vec3(23.0, 41.0, 67.0)); }
		if (h.y < 0.9 && fract(rnd * 19.0) > 0.4) { c = vec3(0.22, 0.13, 0.08); }
	}
	return vec4(c * c, 1.0 - 0.6 * h.z / size.z);
}

#ifndef LEAVES
// ---- okna mieszkań ----
const vec3 ROOM = vec3(3.2, 2.7, 3.6);   // pokój na zdjęciach (window_rooms.gd)
const float EYE = 4.0;                   // z jakiej odległości od szyby zrobione
const float REVEAL = 0.16;               // grubość ściany od szyby do pokoju
const float CELL = 0.8;                  // komórka rzeczy na parapet [m]
const float PERSON = 1.05;
// Kolory zasłon: tło i wzór (sRGB).
const vec3 CLOTH_A[10] = {
	vec3(0.86, 0.79, 0.66), vec3(0.55, 0.14, 0.15), vec3(0.20, 0.29, 0.42), vec3(0.83, 0.63, 0.26), vec3(0.36, 0.46, 0.36),
	vec3(0.80, 0.77, 0.73), vec3(0.76, 0.52, 0.50), vec3(0.45, 0.31, 0.22), vec3(0.27, 0.48, 0.49), vec3(0.78, 0.42, 0.24)
};
const vec3 CLOTH_B[10] = {
	vec3(0.62, 0.24, 0.18), vec3(0.87, 0.70, 0.40), vec3(0.85, 0.80, 0.70), vec3(0.47, 0.25, 0.13), vec3(0.90, 0.84, 0.68),
	vec3(0.33, 0.37, 0.43), vec3(0.93, 0.87, 0.82), vec3(0.86, 0.62, 0.30), vec3(0.93, 0.62, 0.30), vec3(0.95, 0.86, 0.70)
};

float pick(float rnd, float seed, float k) {
	return hash(vec2(rnd * 97.0 + k * 7.1, seed + 3.0 + k * 13.7));
}

// Kładzie warstwę bliższą szybie na to, co już widać: acc = światło dzienne, glow = z lampy, left = ile jeszcze prześwituje.
void lay(inout vec3 acc, inout vec3 glow, inout float left, vec3 c, float a, float day, float lamp) {
	acc += c * (left * a * day);
	glow += c * (left * a * lamp);
	left *= 1.0 - a;
}

// Meble jako wycinanka stojąca na głębokości `deep`: miejsce na zdjęciu tam, gdzie promień mija tę płaszczyznę.
vec4 things(vec3 p, vec3 r, float deep, float half_, float layer, float lod) {
	vec2 s = (p.xy + r.xy * ((deep - p.z) / r.z) - ROOM.xy * 0.5) * (EYE / (EYE + deep));
	s = s / (ROOM.xy * vec2(1.0, -1.0)) + 0.5;
	s.y = (s.y - 0.3) / 0.7;                  // wyżej nic nie stoi
	vec2 inside = step(vec2(0.002, 0.004), s) * step(s, vec2(0.998, 0.996));
	vec4 t = textureLod(window_things, vec3(s.x, (s.y + half_) * 0.5, layer), lod);
	t.a *= inside.x * inside.y;
	return t;
}

// Umeblowany pokój: promień r z punktu p (metry, z = w głąb). Zdjęcie leży na ścianach, meble stoją przed nim w dwóch rzędach.
// Zwraca kolor (rgb) i głębokość 0..1 (a).
vec4 furnished(vec3 p, vec3 r, float layer, float px) {
	vec3 lim = vec3(r.x > 0.0 ? ROOM.x : 0.0, r.y > 0.0 ? ROOM.y : 0.0, ROOM.z);
	vec3 t3 = max((lim - p) / r, 0.0);
	vec3 h = p + r * min(t3.x, min(t3.y, t3.z));
	vec2 s = (h.xy - ROOM.xy * 0.5) * (EYE / (EYE + h.z)) / (ROOM.xy * vec2(1.0, -1.0)) + 0.5;
	float lod = max(log2(px * 220.0), 0.0);
	vec4 c = vec4(textureLod(window_rooms, vec3(clamp(s, vec2(0.004), vec2(0.996)), layer), lod).rgb, h.z / ROOM.z);
	vec4 mid = things(p, r, 2.5, 0.0, layer, lod);
	c = mix(c, vec4(mid.rgb, 2.5 / ROOM.z), mid.a);
	vec4 near = things(p, r, 1.6, 1.0, layer, lod);
	return mix(c, vec4(near.rgb, 1.6 / ROOM.z), near.a);
}

// Kolor (rgb) i krycie (a) tkaniny w punkcie at [m, y od dolnego brzegu]; pierwsza ćwiartka tekstury od dołu to brzeg.
vec4 cloth_at(vec2 at, float layer, vec3 ca, vec3 cb, vec3 cc, float px) {
	float v = at.y < 0.25 ? max(at.y, 0.002) : 0.25 + fract((at.y - 0.25) / 0.75) * 0.75;
	vec4 t = textureLod(window_cloth, vec3(at.x, 1.0 - v, layer), max(log2(px * 512.0), 0.0));
	vec3 c = mix(mix(ca, cc, t.b), cb, t.r);
	return vec4(c * (t.g * 2.0), t.a);
}

// Okno mieszkania. f = miejsce na szybie 0..1, size = szyba w metrach, ray = promień w osiach ściany, upright = pionowa ściana.
void window_glass(vec2 f, vec2 size, vec3 ray, float rnd, float seed, float px, bool upright, out vec3 day, out vec3 light) {
	vec3 r = ray;
	float len = length(r);
	r.z = max(r.z, 0.06 * len);
	vec3 acc = vec3(0.0);
	vec3 glow = vec3(0.0);
	float left = 1.0;
	vec2 at = f * size;                       // metry od lewego dolnego rogu szyby
	vec2 step_ = r.xy / r.z;                  // przesunięcie na metr w głąb
	bool small = size.x < 0.62 || size.y < 0.72;
	bool tall = size.y > 1.85;                // drzwi balkonowe: bez parapetu
	float kind = pick(rnd, seed, 0.0);
	float which = pick(rnd, seed, 1.0);
	float extra = pick(rnd, seed, 2.0);
	float hue = pick(rnd, seed, 3.0);
	float house = hash(vec2(seed, 5.0));      // firanki w jednym budynku są do siebie podobne
	float lit = step(0.68, hash(vec2(rnd * 97.0, seed + 3.0)));
	vec3 warm = mix(vec3(1.0, 0.72, 0.42), vec3(1.0, 0.88, 0.70), fract(rnd * 7.0));
	int pal = int(mod(floor(house * 10.0) + floor(hue * 3.0) * 3.0, 10.0));
	vec3 ca = lin(CLOTH_A[pal]);
	vec3 cb = lin(CLOTH_B[pal]);
	vec3 cc = lin(CLOTH_A[(pal + 4) % 10]) * 0.8;
	vec3 white = mix(vec3(0.80, 0.78, 0.74), vec3(0.78, 0.70, 0.56), step(0.7, fract(house * 7.3)) * 0.8);
	float room_layer = floor(pick(rnd, seed, 4.0) * 15.999);
	if (seed > 255.5) {                       // zakład: bez firanek, za to żaluzje, kartony i regały
		kind = kind < 0.45 ? 0.76 + kind * 0.4 : (kind < 0.55 ? 0.96 : 0.99);
		room_layer = which < 0.6 ? 12.0 : 4.0;
	}
	float dim = mix(0.75, 1.2, fract(which * 5.3));

	// 1. Tuż za szybą: roleta, żaluzja, a czasem gazety, folia albo szyba ornamentowa.
	float front = -1.0;
	float low = 0.0;                          // dolny brzeg [m]
	vec3 fa = white;
	float lamp_k = 0.30;
	if (small) {
		front = 13.0;
	} else if (!upright) {
		front = kind < 0.45 ? 8.0 : (kind < 0.6 ? 9.0 : -1.0);
		low = size.y * 0.7 * which;
	} else if (kind > 0.70 && kind < 0.955) {
		front = kind < 0.76 ? 8.0 : (kind < 0.80 ? 10.0 : (kind < 0.90 ? 9.0 : 14.0));
		low = which < 0.35 || front == 14.0 ? 0.0 : size.y * mix(0.15, 0.8, fract(which * 3.7));
		fa = front == 9.0 || front == 14.0 ? mix(white, ca, step(0.6, hue) * 0.7) : ca;
		if (front == 10.0) { fa = mix(white, ca, 0.5); }
	} else if (kind >= 0.955 && kind < 0.985) {
		front = kind < 0.965 ? 11.0 : 12.0;
		low = 0.0;
	}
	if (front == 13.0) {                       // szkło ornamentowe: z pokoju zostaje rozmyta plama koloru
		vec4 t = textureLod(window_cloth, vec3(at * 1.6, 13.0), max(log2(px * 820.0), 0.0));
		vec2 off = (t.rb - 0.5) * 0.10;
		vec3 blur = textureLod(window_rooms, vec3(vec2(0.32, 0.36) + 0.36 * vec2(f.x, 1.0 - f.y) + off, room_layer), 5.0).rgb;
		vec3 milk = mix(blur, vec3(0.42, 0.47, 0.47), 0.6) * (0.8 + 0.4 * t.g);
		lay(acc, glow, left, milk, 1.0, 0.42, 0.45);
	} else if (front >= 0.0) {
		vec2 p = at + step_ * 0.03 - vec2(0.0, low);
		if (p.y > 0.0) {
			vec3 mb = cb;
			if (front == 11.0) { fa = vec3(0.60, 0.55, 0.43); mb = vec3(0.10); cc = vec3(0.16); }
			if (front == 12.0) { fa = vec3(0.50, 0.52, 0.55); lamp_k = 0.0; }
			vec4 k = cloth_at(p, front, fa, mb, cc, px);
			lay(acc, glow, left, k.rgb, k.a, 0.62, lamp_k);
		}
	}

	if (left > 0.02) {
		// 2. Parapet: kwiatki, krasnal, papuga albo sąsiad, który patrzy, co wieziesz.
		vec3 e = vec3(at + step_ * 0.09, 0.09);
		bool person = !small && !tall && upright && front < 0.0 && size.x > 0.95 && size.y > 1.0 && extra > 0.955;
		if (!small && !tall && upright && e.x > 0.0 && e.x < size.x && e.y > 0.0) {
			float cell = person ? PERSON : CELL;
			float n = person ? 1.0 : clamp(floor(size.x / 0.52 + 0.02), 1.0, 5.0);
			float slot = floor(e.x / size.x * n);
			float g = hash(vec2(slot + rnd * 61.0, seed + 11.0));
			if (person || g < 0.42) {
				float mid = person ? size.x * mix(0.4, 0.6, g) : (slot + 0.5) * size.x / n;
				vec2 s = vec2((e.x - mid) / cell + 0.5, 1.0 - e.y / cell);
				float item = person ? 12.0 + floor(g * 3.999) : floor(pow(g / 0.42, 1.35) * 11.999);
				if (s.y > 0.0 && abs(s.x - 0.5) < min(0.5, person ? 0.5 : size.x / n / cell * 0.5)) {
					if (fract(g * 91.0) > 0.5) { s.x = 1.0 - s.x; }
					vec4 t = textureLod(window_sills, vec3(s, item), max(log2(px * 256.0 / cell), 0.0));
					lay(acc, glow, left, t.rgb, smoothstep(0.2, 0.8, t.a), 0.50, 0.40);
				}
			}
		}
		// 3. Ościeże: grubość ściany widoczna pod kątem, na dole biały parapet.
		vec2 e2 = at + step_ * REVEAL;
		if (e2.x < 0.0 || e2.x > size.x || e2.y < 0.0 || e2.y > size.y) {
			float side = e2.y < 0.0 ? 1.0 : (e2.y > size.y ? 0.55 : 0.75);
			lay(acc, glow, left, vec3(0.62, 0.59, 0.54), 1.0, 0.55 * side, 0.45 * side);
		}
	}

	if (left > 0.02) {
		// 4. Firanka i zasłony, 6 cm za ościeżem.
		vec2 h = at + step_ * (REVEAL + 0.06);
		bool hung = upright && (front < 0.0 || (front == 9.0 && low > 0.0)) && !small;
		float wave = h.x * 38.0 + 2.2 * sin(h.x * 9.0 + rnd * 40.0) + 1.3 * sin(h.x * 4.1 + rnd * 90.0);
		float fold = sin(wave);
		float soft = 1.0 - smoothstep(0.02, 0.07, px);
		if (hung && kind > 0.24 && (kind < 0.62 || front == 9.0)) {
			float wide = size.x * mix(0.14, 0.27, which);
			float y = h.y / size.y;
			bool one = fract(which * 13.0) > 0.85;   // zasunięta z jednej strony
			float tie = !one && fract(extra * 9.0) > 0.45 ? 0.45 * smoothstep(0.42, 0.0, abs(y - 0.34)) : 0.0;   // upięte
			wide *= 1.0 - tie;
			float ragged = 0.015 * fold;
			float right = one ? size.x * 0.62 : wide;
			float cover = max(1.0 - smoothstep(0.0, 0.012 + px, h.x - wide - ragged), 1.0 - smoothstep(0.0, 0.012 + px, size.x - h.x - right - ragged));
			if (cover > 0.0) {
				float layer = 4.0 + floor(fract(house * 5.0 + floor(which * 2.0) * 0.37) * 3.999);
				if (extra < 0.05) { layer = 15.0; ca = vec3(0.60, 0.36, 0.12); cb = vec3(0.03, 0.02, 0.015); cc = vec3(0.32, 0.15, 0.04); }
				float plain = fract(hue * 7.0) < 0.35 && layer < 15.0 ? 0.0 : 1.0;   // co trzecia gładka
				float squeeze = 1.0 / (1.0 - tie);       // wzór zwęża się razem z materiałem
				vec4 k = cloth_at(vec2((h.x < size.x * 0.5 ? h.x : size.x - h.x) * 1.35 * squeeze + 0.02 * cos(wave), h.y + 0.2), layer, ca, mix(ca, cb, plain), mix(ca, cc, plain), px);
				float shade = mix(0.72, 0.62 + 0.42 * (fold * 0.5 + 0.5), soft);
				lay(acc, glow, left, k.rgb * shade, cover, 0.62, 0.34);
			}
		}
		if (hung && (kind < 0.52 || (kind > 0.62 && kind < 0.70)) && left > 0.02) {
			float layer = fract(which * 17.0) < 0.6 ? floor(house * 3.999) : floor(fract(which * 29.0) * 3.999);
			float top = kind > 0.62 ? size.y * 0.52 : 99.0;   // zazdrostka: tylko dolna połowa
			float up = kind > 0.62 ? 0.03 : (tall ? 0.05 : mix(-0.25, 0.30, step(0.6, fract(which * 7.0))));
			if (h.y > up && h.y < top) {
				vec4 k = cloth_at(vec2(h.x * 1.25 + 0.018 * cos(wave), h.y - up), layer, white, white, white, px);
				float dense = clamp(k.a * (1.12 + 0.30 * fold * soft), 0.0, 0.96) * step(0.02, k.a);
				lay(acc, glow, left, white * mix(0.82, 0.70 + 0.30 * (fold * 0.5 + 0.5), soft), dense, 0.66, 0.42);
			}
			if (abs(h.y - top) < 0.014) { lay(acc, glow, left, vec3(0.45, 0.30, 0.12), 1.0, 0.5, 0.2); }   // drążek
		}
	}

	if (left > 0.02) {
		// 5. Pokój: górna krawędź okna 2,35 m nad podłogą.
		float wide = min(size.x, ROOM.x - 0.3);
		vec3 p = vec3((f.x - 0.5) * wide + ROOM.x * 0.5 + (extra - 0.5) * (ROOM.x - 0.3 - wide), max(2.35 - size.y, 0.05) + f.y * min(size.y, 2.3), 0.0);
		p.xy = clamp(p.xy + step_ * REVEAL, vec2(0.02), ROOM.xy - 0.02);
		p.z = 0.02;
		vec3 q = r + vec3(1e-5);
		bool text = room_layer == 5.0 || room_layer == 11.0 || room_layer == 12.0 || room_layer == 15.0;
		if (hue > 0.5 && !text) { p.x = ROOM.x - p.x; q.x = -q.x; }   // odbicie: dwa razy więcej różnych pokoi
		vec4 t = furnished(p, q, room_layer, px);
		vec3 c = t.rgb * dim;
		float deep = 1.0 - 0.55 * t.a;
		lay(acc, glow, left, c, 1.0, 0.34 * deep, 0.62);
		bool tv = lit < 0.5 && which > 0.55 && (room_layer == 0.0 || room_layer == 1.0 || room_layer == 5.0 || room_layer == 9.0);
		if (tv) {                              // zgaszone światło, gra telewizor
			float s = floor(TIME * 2.6 + rnd * 40.0);
			float k = mix(hash(vec2(s, rnd)), hash(vec2(s + 1.0, rnd)), smoothstep(0.0, 0.35, fract(TIME * 2.6 + rnd * 40.0)));
			glow *= mix(vec3(0.10, 0.17, 0.34), vec3(0.24, 0.30, 0.38), k) * (0.5 + 0.9 * k);
			lit = 1.0;
			warm = vec3(1.0);
		} else if (room_layer == 11.0) {       // impreza
			glow *= 0.35 + 0.65 * (0.5 + 0.5 * cos(TIME * 2.4 + rnd * 30.0 + vec3(0.0, 2.1, 4.2)));
			lit = 1.0;
			warm = vec3(1.1);
		}
	}

	// 6. Szyba: odbite niebo u góry, ciemniejsza ulica u dołu (łagodnie, bez kształtów), mocniej pod kątem.
	vec2 tilt = (vec2(which, extra) - 0.5) * vec2(0.10, 0.05);
	vec3 d = normalize(ray) + vec3(tilt, 0.0);
	float sky = smoothstep(-0.25, 0.55, d.y);
	vec3 seen = mix(vec3(0.085, 0.070, 0.066), mix(vec3(0.34, 0.24, 0.18), vec3(0.12, 0.15, 0.26), smoothstep(0.15, 0.8, d.y)), sky);
	float grazing = pow(1.0 - clamp(d.z, 0.0, 1.0), 3.0);
	float mirror = clamp(0.25 + 0.62 * grazing, 0.0, 0.85);
	// Ukośne smugi blasku, przesuwają się, gdy idziesz obok.
	float along = at.x * 0.8 - at.y * 0.55 + d.x * 1.6 + rnd * 9.0;
	float gleam = smoothstep(0.30, 0.36, fract(along * 0.55)) * (1.0 - smoothstep(0.50, 0.56, fract(along * 0.55)))
			+ 0.7 * smoothstep(0.62, 0.65, fract(along * 0.55)) * (1.0 - smoothstep(0.68, 0.71, fract(along * 0.55)));
	gleam *= (0.35 + 0.65 * f.y) * (1.0 - smoothstep(0.03, 0.12, px));
	day = acc * (1.0 - mirror) + vec3(0.050, 0.046, 0.042) * gleam;
	light = glow * warm * lit * (1.0 - mirror * 0.8) + seen * mirror * 0.62 + vec3(0.016, 0.014, 0.013) * gleam;
}
// ---- biurowce ----
const float SEG = 3.0;                    // co tyle metrów może stać ścianka działowa
const vec3 OFFICE_WALL[4] = { vec3(0.76, 0.76, 0.74), vec3(0.71, 0.74, 0.77), vec3(0.79, 0.75, 0.69), vec3(0.70, 0.73, 0.70) };
const vec3 OFFICE_TONE[4] = { vec3(0.27, 0.35, 0.43), vec3(0.45, 0.36, 0.28), vec3(0.30, 0.38, 0.34), vec3(0.36, 0.36, 0.39) };
const vec3 OFFICE_FLOOR[4] = { vec3(0.27, 0.30, 0.34), vec3(0.34, 0.31, 0.29), vec3(0.24, 0.27, 0.30), vec3(0.36, 0.35, 0.33) };
const vec3 OFFICE_GLASS[4] = { vec3(0.66, 0.80, 0.86), vec3(0.70, 0.82, 0.78), vec3(0.82, 0.78, 0.70), vec3(0.72, 0.76, 0.82) };

bool partition(float edge, float key, bool lobby) {
	return !lobby && hash(vec2(edge * 1.7 + 3.0, key + 40.0)) < 0.30;
}

// Rząd mebli w odległości z od szyby (wycinanki z window_things, warstwy 16-23): co SEG metrów jeden zestaw.
vec4 desks(vec3 p, vec3 r, float z, float photo, float half_, float key, bool lobby, float lod) {
	vec2 q = p.xy + r.xy * ((z - p.z) / r.z);
	float col = floor(q.x / SEG);
	float one = hash(vec2(col + z * 3.1, key + 7.0));
	float layer;
	if (lobby) {
		layer = one < 0.45 ? 23.0 : (one < 0.8 ? 19.0 : 21.0);
	} else {                              // między ściankami jeden rodzaj pokoju, a bez ścianek sala z biurkami
		float left = partition(col, key, false) ? col : (partition(col - 1.0, key, false) ? col - 1.0 : -999.0);
		bool shut = left > -900.0 && (partition(col + 1.0, key, false) || partition(col + 2.0, key, false));
		float kind = hash(vec2(left * 2.3, key + 90.0));
		layer = !shut || kind < 0.35 ? (one < 0.55 ? 16.0 : (one < 0.88 ? 18.0 : 20.0)) : (kind < 0.62 ? 17.0 : (kind < 0.78 ? 21.0 : (kind < 0.9 ? 19.0 : 22.0)));
	}
	vec2 l = vec2((q.x - col * SEG) * ROOM.x / SEG, q.y);
	if (fract(one * 13.0) > 0.5) { l.x = ROOM.x - l.x; }
	vec2 s = (l - ROOM.xy * 0.5) * (EYE / (EYE + photo)) / (ROOM.xy * vec2(1.0, -1.0)) + 0.5;
	s.y = (s.y - 0.3) / 0.7;
	vec2 inside = step(vec2(0.002, 0.004), s) * step(s, vec2(0.998, 0.996));
	vec4 t = textureLod(window_things, vec3(s.x, (s.y + half_) * 0.5, layer), lod);
	t.a *= inside.x * inside.y;
	return t;
}

// Całe piętro biura za szybą: ciągły sufit z kasetonami, wykładzina, tylna ściana, ścianki działowe i rzędy mebli.
// at = metry wzdłuż elewacji i nad podłogą, ray = od kamery (nieznormalizowany), key = piętro. Zwraca kolor, w = głębokość 0..1;
// lamp = ile światła daje sama oprawa.
vec4 office_space(vec2 at, vec3 ray, float high, float key, float style, float px, bool lobby, out float lamp) {
	float far = length(ray);
	vec3 r = ray / far + vec3(1e-4, 1e-4, 0.0);
	r.z = max(r.z, 0.05);
	vec3 p = vec3(at, 0.0);
	float deep = lobby ? 6.5 : mix(6.0, 9.0, hash(vec2(key, 61.0)));
	int k = int(style * 3.999);
	vec3 wall = lin(OFFICE_WALL[k]);
	vec3 tone = lin(OFFICE_TONE[k]);
	float tb = deep / r.z;
	float tv = (r.y > 0.0 ? high - at.y : -at.y) / r.y;
	float t = min(tb, tv);
	int hit = tb < tv ? 0 : (r.y > 0.0 ? 1 : 2);
	float cell = floor(at.x / SEG);
	for (int i = 0; i < 3; i++) {
		float edge = r.x > 0.0 ? cell + 1.0 + float(i) : cell - float(i);
		float tx = (edge * SEG - at.x) / r.x;
		if (tx > t) { break; }
		if (partition(edge, key, lobby)) { t = tx; hit = 3; break; }
	}
	vec3 h = p + r * t;
	float w = px * (1.0 + t / far);       // metry na piksel w tym miejscu
	vec3 c;
	lamp = 0.0;
	if (hit == 1) {                       // sufit podwieszany
		w /= max(abs(r.y), 0.15);
		vec2 g = abs(fract(h.xz / 0.6) - 0.5) * 0.6;
		float seam = (1.0 - smoothstep(0.012, 0.012 + w, 0.3 - max(g.x, g.y))) * (1.0 - smoothstep(0.05, 0.2, w));
		vec2 q = abs((fract(h.xz / vec2(2.4, 1.8)) - 0.5) * vec2(2.4, 1.8));
		vec2 e = 1.0 - smoothstep(vec2(0.58, 0.14) - w * 0.5, vec2(0.58, 0.14) + w * 0.5 + 0.004, q);
		lamp = e.x * e.y;
		c = mix(vec3(0.60, 0.60, 0.58) * (1.0 - 0.16 * seam), vec3(0.85), lamp);
	} else if (hit == 2) {
		c = lobby ? vec3(0.42, 0.40, 0.37) * (0.9 + 0.2 * hash(floor(h.xz / 0.9))) : lin(OFFICE_FLOOR[k]) * (0.92 + 0.16 * hash(floor(h.xz / 0.5)));
	} else {
		float u = hit == 0 ? h.x : h.z + 50.0;
		float bay = floor(u / SEG);
		float one = hash(vec2(bay + 11.0, key + (hit == 0 ? 3.0 : 5.0)));
		vec2 q = vec2(u - bay * SEG, h.y);
		c = wall;
		if (lobby) {                      // hol: lamele z drewna i kamień
			c = one < 0.5 ? tone * (0.75 + 0.5 * smoothstep(0.2, 0.5, abs(fract(u / 0.12) - 0.5)) * (1.0 - smoothstep(0.03, 0.09, w)) + 0.12) : wall * 0.8;
		} else if (one < 0.22) {          // drzwi
			vec2 d = abs(q - vec2(1.5, 1.05)) - vec2(0.48, 1.05);
			c = mix(tone * 0.7, wall, smoothstep(0.0, 0.02 + w, max(d.x, d.y)));
		} else if (one < 0.48) {          // przeszklona salka: ciemniejsze szkło w jasnej ramie
			float bar = abs(fract(u / 1.0) - 0.5);
			c = mix(tone * 0.8 + 0.05, wall * 0.9, max(step(2.25, h.y), smoothstep(0.47 - w, 0.47, bar)));
		} else if (one < 0.72) {          // szafy na akta
			float box_ = step(h.y, 1.35);
			float line = max(smoothstep(0.485 - w, 0.49, abs(fract(u / 0.75) - 0.5)), smoothstep(0.47 - w, 0.485, abs(fract(h.y / 0.45) - 0.5)));
			c = mix(wall, vec3(0.34, 0.35, 0.35) * (1.0 - 0.45 * line), box_);
		} else if (one < 0.84) {
			c = mix(wall, tone, 0.75);        // pomalowana ściana
		} else {                          // tablica
			vec2 d = abs(q - vec2(1.5, 1.55)) - vec2(0.85, 0.5);
			c = mix(vec3(0.72), wall * 0.92, smoothstep(0.0, 0.02 + w, max(d.x, d.y)));
		}
		c *= 0.80 + 0.20 * smoothstep(0.0, 0.5, min(h.y, high - h.y));
	}
	c *= 1.0 - 0.35 * h.z / deep;
	float d = h.z / deep;
	float lod = max(log2(px * 220.0), 0.0);
	vec4 o;
	for (int i = 2; i >= (lobby ? 1 : 0); i--) {      // od najdalszego rzędu
		float z = lobby ? 1.2 + 2.2 * float(i) : 1.35 + 1.75 * float(i);
		if (z < h.z) {
			o = desks(p, r, z, i == 1 ? 2.5 : 1.6, i == 1 ? 0.0 : 1.0, key, lobby, lod);
			c = mix(c, o.rgb * (1.0 - 0.3 * z / deep), o.a);
			d = mix(d, z / deep, o.a);
			lamp *= 1.0 - o.a;
		}
	}
	return vec4(c, d);
}

// Ściana kurtynowa biurowca. f = miejsce w tafli 0..1 (1,5 x 3,3 m), cell = kolumna i piętro, side = która elewacja.
// Dwa, trzy sąsiednie piętra to jedna firma (te same kolory), a lampy palą się całymi piętrami.
void office_glass(vec2 f, vec2 cell, vec3 ray, float side, float seed, float px, out vec3 day, out vec3 light) {
	float firm = floor((cell.y + floor(hash(vec2(seed, 31.0)) * 3.0)) / 2.5);
	float style = hash(vec2(firm + 5.0, seed + 12.0));
	float key = cell.y * 3.0 + side * 0.37 + mod(seed, 64.0) * 1.3;
	float level = hash(vec2(cell.y + 2.0, seed + 21.0));
	float zone = hash(vec2(floor(cell.x / 6.0) + side * 17.0, cell.y + seed * 3.0));
	vec2 at = vec2((cell.x + f.x) * 1.5, f.y * 3.3 - 0.5);          // dół tafli to pas zasłaniający strop
	vec3 acc = vec3(0.0);
	vec3 glow = vec3(0.0);
	float left = 1.0;
	float lit = level < 0.55 ? step(0.12, zone) : step(0.93, zone);
	vec3 warm = mix(vec3(0.90, 0.96, 1.0), vec3(1.0, 0.90, 0.74), step(0.6, style));
	if (at.y < 0.0) {
		lay(acc, glow, left, vec3(0.055, 0.062, 0.066), 1.0, 1.0, 0.0);
	} else {
		// Rolety: na całym piętrze ta sama wysokość, tylko niektóre ktoś opuścił niżej.
		float pair = hash(vec2(floor(cell.x * 0.5) + side * 5.0, key + 2.0));
		float drop = hash(vec2(key, 77.0)) < 0.45 ? 0.12 : 0.55;
		drop = pair < 0.16 ? 1.5 : (pair < 0.22 ? 2.8 : drop);
		vec2 b = at + ray.xy / max(ray.z, 0.06 * length(ray)) * 0.05 - vec2(0.0, 2.8 - drop);
		if (b.y > 0.0) {
			vec4 k = cloth_at(b, 9.0, vec3(0.50, 0.52, 0.52), vec3(0.50, 0.52, 0.52), vec3(0.50, 0.52, 0.52), px);
			lay(acc, glow, left, k.rgb, k.a * 0.94, 0.42, 0.26);
		}
		if (left > 0.02) {
			float lamp;
			vec4 t = office_space(at, ray, 2.8, key, style, px, false, lamp);
			lay(acc, glow, left, t.rgb, 1.0, 0.24 * (1.0 - 0.75 * t.a), 0.30 + 0.75 * lamp);
		}
	}
	// Szyba: przyciemniona, chłodna i lustrzana, każda tafla minimalnie krzywa.
	vec3 d = normalize(ray) + vec3((vec2(hash(cell + seed), hash(cell.yx + seed)) - 0.5) * vec2(0.08, 0.05), 0.0);
	float sky = smoothstep(-0.25, 0.55, d.y);
	vec3 seen = mix(vec3(0.075, 0.080, 0.085), mix(vec3(0.30, 0.26, 0.24), vec3(0.12, 0.17, 0.27), smoothstep(0.15, 0.8, d.y)), sky);
	float mirror = clamp(0.34 + 0.56 * pow(1.0 - clamp(d.z, 0.0, 1.0), 3.0), 0.0, 0.88);
	float along = fract((f.x + cell.x) * 0.45 - (f.y + cell.y) * 0.9 + d.x * 1.6 + seed * 0.13);
	float gleam = smoothstep(0.30, 0.36, along) * (1.0 - smoothstep(0.50, 0.56, along)) * (1.0 - smoothstep(0.03, 0.12, px));
	vec3 tint = lin(OFFICE_GLASS[int(mod(seed, 4.0))]) * 1.25;
	day = acc * tint * (1.0 - mirror) + vec3(0.026) * gleam;
	light = glow * tint * warm * lit * (1.0 - mirror * 0.8) + seen * mirror * 0.52 + vec3(0.010) * gleam;
}
#endif

void fragment() {
	int slot = int(v_prop.x + 0.5);
	float rnd = v_prop.y;
	float seed = v_prop.z;
	float u = dot(v_pos, v_uax);
	float v = dot(v_pos, v_vax);
	vec2 uv = vec2(u, v);
	float px = max(fwidth(u), fwidth(v));   // metry na piksel
	vec2 uv2w = fwidth(UV2);
	vec2 suv = uv + vec2(floor(v_prop.z) * 0.73, 0.0);   // sąsiednie budynki nie mają tych samych rys
	vec3 c = v_col;
	float rough = v_prop.w;
	float metal = 0.0;
	vec2 bump = vec2(0.0);
	vec3 emit = vec3(0.0);
	float spec = 0.5;
	bool wall = false;

	if (slot >= 64) {                                                  // auto na parkingu piętrowym
		int part = slot - 64;
		float shade = clamp(UV2.y, 0.0, 1.0);
		c *= 0.35 + 0.65 * shade;
		metal = part < 12 ? 0.12 : (part == 14 ? 0.7 : 0.0);
		if (part == 12) {                                              // szyba: ciemna, z jaśniejszą górą i ukośnym błyskiem
			float d = v_pos.y * 0.75 + u * 0.5;
			float w = fwidth(d) + 0.004;
			float k = fract(d * 0.9 + seed);
			float streak = smoothstep(0.30, 0.30 + w * 1.3, k) * (1.0 - smoothstep(0.42, 0.42 + w * 1.3, k)) + 0.6 * smoothstep(0.47, 0.47 + w * 1.3, k) * (1.0 - smoothstep(0.50, 0.50 + w * 1.3, k));
			c = c * (0.7 + 0.9 * hash(v_uax.xz * 7.0 + seed)) + vec3(0.06, 0.085, 0.095) * streak * (1.0 - smoothstep(0.02, 0.10, px));
			spec = 0.7;
		}
		emit = c * vec3(0.24, 0.22, 0.18) * shade * step(0.985, rnd);  // świetlówki
	} else if (slot == 0 || slot == 1 || slot == 6 || slot == 43) {   // tynk, beton, płyta
		vec3 t = slot == 6 ? surf(4, suv, 5.0) : surf(0, suv, 3.2);
		c *= t.x * (0.96 + 0.10 * noise(uv * 0.45 + seed));
		bump = t.yz * 0.5;
		wall = true;
	} else if (slot == 2) {                                            // cegła
		vec3 t = surf(1, suv, 2.1);
		float joint = 1.0 - smoothstep(0.50, 0.78, t.x);
		c = mix(c * (0.25 + 0.75 * t.x), lin(vec3(0.60, 0.56, 0.50)), joint * 0.55);
		c *= 0.88 + 0.22 * noise(uv * 0.9 + seed);
		bump = t.yz * 0.7;
		wall = true;
	} else if (slot == 3) {                                            // deska elewacyjna
		vec3 t = surf(2, suv, 1.7);
		c *= t.x * (0.96 + 0.08 * noise(uv * 0.6 + seed));
		bump = t.yz * 0.6;
		wall = true;
	} else if (slot == 4 || slot == 5 || slot == 23) {                 // drewno (pionowe deski)
		float f = fract(u / 0.14);
		float fade = 1.0 - smoothstep(0.02, 0.07, px);
		if (UV2.x > 5.0) {                                             // pojedyncza deska: słoje wzdłuż
			float near = 1.0 - smoothstep(0.003, 0.02, max(uv2w.x, uv2w.y));
			float wave = noise(UV2 * vec2(1.3, 9.0)) * 0.05;
			float ring = noise(vec2(UV2.x * 1.1, (UV2.y + wave) * 75.0));
			c *= 0.80 + 0.32 * noise(UV2 * vec2(0.9, 14.0)) - near * 0.30 * smoothstep(0.55, 0.85, ring);
			bump = vec2(0.0);
		} else {
		c *= mix(0.92, (0.78 + 0.4 * hash(vec2(floor(u / 0.14), 5.0))) * (1.0 - 0.6 * smoothstep(0.93, 0.98, f)), fade);
		c *= 1.0 - 0.18 * fade * noise(vec2(u * 60.0, v * 3.0));
		}
	} else if (slot == 45) {                                           // bale
		float f = fract(v / 0.26) * 2.0 - 1.0;
		float fade = 1.0 - smoothstep(0.05, 0.13, px);
		c *= mix(0.8, 1.0 - 0.75 * smoothstep(0.75, 1.0, abs(f)), fade) * (0.85 + 0.25 * noise(vec2(u * 0.8, v * 14.0)));
		bump.y = f * 0.8 * fade;
		wall = true;
	} else if (slot == 7) {                                            // kamień ciosany
		vec3 t = surf(3, suv, 2.8);
		c *= t.x * (0.90 + 0.20 * noise(uv * 0.8 + seed));
		bump = t.yz * 0.7;
		wall = true;
	} else if (slot == 9) {                                            // dachówka
		vec3 t = surf(6, suv, 2.2);
		c *= t.x * (0.88 + 0.24 * noise(uv * 0.7 + seed));
		bump = t.yz * 0.8;
	} else if (slot == 11) {                                           // gont
		vec3 t = surf(7, suv, 2.0);
		c *= t.x * (0.88 + 0.24 * noise(uv * 0.8 + seed));
		bump = t.yz * 0.6;
	} else if (slot == 10 || slot == 28) {                             // blacha na rąbek
		float f = abs(fract(u / 0.5) - 0.5) * 0.5;
		float fade = 1.0 - smoothstep(0.03, 0.12, px);
		c *= 1.0 - 0.45 * fade * (1.0 - smoothstep(0.012, 0.03, f));
		c *= 0.92 + 0.14 * noise(uv * vec2(2.0, 0.5));
		metal = 0.35;
	} else if (slot == 13 || slot == 14) {                             // blacha trapezowa
		vec3 t = surf(5, suv, slot == 13 ? 1.8 : 2.2);
		c *= t.x;
		bump = t.yz * 0.8;
		c = mix(c, lin(vec3(0.42, 0.25, 0.16)), 0.35 * smoothstep(0.62, 0.9, noise(uv * vec2(1.6, 0.35) + seed)));
		metal = 0.25;
		wall = true;
#ifdef LEAVES
	} else if (slot == 46 || slot == 47 || slot == 62) {
		vec4 t = texture(leaves, UV2);
		vec2 e = fwidth(UV2) * 2048.0;
		ALPHA = min(1.0, t.a * (1.0 + 0.30 * max(0.0, log2(max(max(e.x, e.y), 1.0)))));   // z daleka liście nie rzedną
		ALPHA_SCISSOR_THRESHOLD = 0.5;
		c *= t.rgb * t.rgb * 4.6 * (0.22 + 0.95 * rnd);
		if (!FRONT_FACING) { NORMAL = -NORMAL; }   // normalne idą od środka korony, a nie od listka
		BACKLIGHT = c * 0.35;
		spec = 0.25;
	} else if (slot == 36) {                                           // siatka bramki i piłkochwytu (tools/decor/sport.py), UV2 w oczkach
		vec2 wide = max(fwidth(UV2), vec2(1e-5));
		float step_ = exp2(max(0.0, ceil(log2(max(wide.x, wide.y) * 3.6))));   // z daleka rzadsze oczka zamiast mory
		wide /= step_;
		vec2 off = abs(fract(UV2 / step_ + 0.5) - 0.5);                // odległość od sznurka
		vec2 line = off - max(vec2(0.055), wide * (rnd > 0.5 ? 0.55 : 0.72));
		ALPHA = 1.0 - smoothstep(-0.5, 0.5, min(line.x / wide.x, line.y / wide.y));
		ALPHA_SCISSOR_THRESHOLD = 0.5;
		c = rnd > 0.5 ? vec3(0.055, 0.085, 0.065) : vec3(0.80, 0.80, 0.76);   // piłkochwyt ciemny, bramka biała
		emit = vec3(0.0);
		if (!FRONT_FACING) { NORMAL = -NORMAL; }
		BACKLIGHT = c * 0.4;
		spec = 0.2;
#else
	} else if (slot == 46 || slot == 47 || slot == 62) {               // liście, igły, kwitnąca korona (UV2.x = światło)
		float near = 1.0 - smoothstep(0.02, 0.10, px);
		vec3 q = v_pos * 8.0;
		float n = noise3(q) * 0.55 + noise3(q.zxy * 2.3 + 4.0) * 0.45;
		c *= mix(1.0, 0.45 + 1.1 * smoothstep(0.2, 0.8, n), near) * (0.40 + 0.80 * UV2.x);
		bump = (vec2(noise3(q.yzx * 1.4 + 3.1), noise3(q.zxy * 1.4 + 7.7)) - 0.5) * 1.5 * near;
		spec = 0.15;
#endif
	} else if (slot == 60) {                                           // trawa
		c *= (0.45 + 0.75 * UV2.x) * (0.8 + 0.4 * rnd);
		spec = 0.15;
	} else if (slot == 50) {
		c *= 0.85 + 0.25 * rnd;
	} else if (slot == 48) {                                           // kora
		float near = 1.0 - smoothstep(0.015, 0.06, px);
		float n = noise(vec2(u * 17.0 + noise(uv * vec2(6.0, 2.0)) * 1.6, v * 2.6));
		float rib = 1.0 - abs(n * 2.0 - 1.0);
		c *= mix(1.0, 0.55 + 0.75 * smoothstep(0.1, 0.8, rib) , near) * (0.85 + 0.3 * noise(uv * 2.0));
		c = mix(c, lin(vec3(0.30, 0.36, 0.18)), 0.35 * smoothstep(0.5, 0.85, noise(v_pos.xz * 5.0 + v_pos.y)) * (1.0 - smoothstep(0.3, 1.8, v_pos.y)));
	} else if (slot == 49) {                                           // brzoza: czarne kreski
		float near = 1.0 - smoothstep(0.02, 0.08, px);
		c *= 1.0 - 0.8 * near * smoothstep(0.66, 0.74, noise(vec2(u * 7.0 + 3.0, v * 13.0)));
		c *= 0.7 + 0.3 * smoothstep(0.1, 0.9, v_pos.y);
	} else if (slot == 51 || slot == 59) {                             // ziemia, piasek
		c *= 0.75 + 0.35 * noise(v_pos.xz * 14.0) + 0.2 * noise(v_pos.xz * 41.0 + v_pos.y * 9.0);
		spec = 0.1;
	} else if (slot == 53) {                                           // skała
		vec3 t = surf_round(0, seed * 0.37, 1.3);
		c *= t.x * (0.82 + 0.05 * rnd + 0.3 * noise(v_pos.xz * 3.0 + v_pos.y * 2.0));
		bump = t.yz * 0.7;
		c = mix(c, lin(vec3(0.34, 0.42, 0.20)), 0.45 * smoothstep(0.55, 0.9, noise(v_pos.xz * 3.0 + 5.0)));
	} else if (slot == 54) {                                           // woda
#ifdef STILL
		float t = 0.0;
#else
		float t = TIME * 0.8;
#endif
		bump = vec2(noise(v_pos.xz * 3.0 + t) - 0.5, noise(v_pos.zx * 3.4 - t * 0.8 + 9.0) - 0.5) * 0.35;
		spec = 0.9;
	} else if (slot == 55) {                                           // karton
		c *= 0.86 + 0.2 * rnd;
	} else if (slot == 56 || slot == 57) {                             // billboard, znak
		vec2 q = clamp(UV2, 0.004, 0.996);
		vec2 at;
		if (slot == 56) {
			float i = floor(mod(seed + 0.5, 21.0));
			at = vec2((mod(i, 3.0) + q.x) / 3.0, (floor(i / 3.0) + 1.0 - q.y) * 440.0 / 4096.0);
			c = texture(decor_signs, at).rgb;
			c *= 0.80 + 0.34 * exp(-q.y * 1.6) * (0.75 + 0.25 * cos((q.x * 4.0 - 0.5) * TAU));   // cztery lampy od dołu
		} else {
			int i = int(rnd * 8.0);
			if (i == 2) {
				float n = floor(mod(seed + 0.5, 64.0));
				c = texture(street_names, vec2((mod(n, 4.0) + q.x) / 4.0, (floor(n / 4.0) + 1.0 - q.y) / 16.0)).rgb;
			} else {
				int pick = int(mod(seed, 97.0));
				if (i == 7) {                                                                          // 7,1 = znak ostrzegawczy, 7,5 = prąd, 7,9 = agencja reklamowa
					float part = fract(rnd * 8.0);
					i = part < 0.3 ? 15 : (part > 0.7 ? 21 : 7);
				}
				if (i == 4 || i == 5) { pick = (pick + i) % 6; i = pick < 2 ? 4 + pick : 9 + pick; }   // tablice kredowe
				else if (i == 6) { pick = (pick + int(fract(rnd * 8.0) * 10.0)) % 4; i = pick == 0 ? 6 : 7 + pick; }                     // gazety
				else if (i == 15) { i = 15 + pick % 6; }                                               // znaki ostrzegawcze
				c = texture(decor_signs, vec2((float(i % 12) + q.x) / 12.0, (3084.0 + (float(i / 12) + 1.0 - q.y) * 256.0) / 4096.0)).rgb;
			}
		}
		emit = c * (slot == 56 ? 0.62 : 0.08);
		rough = 0.5;
	} else if (slot == 58) {                                           // lakier na blasze, zacieki rdzy
		float rust = smoothstep(0.66, 0.95, noise(vec2(u * 2.2 + seed, v * 0.5)) * 0.75 + 0.3 * noise(uv * 9.0));
		vec3 t = surf(9, suv, 1.6);
		c *= t.x;
		bump = t.yz * 0.4;
		c = mix(c * (0.9 + 0.16 * noise(uv * 1.7 + seed)), lin(vec3(0.38, 0.20, 0.11)), rust * 0.7);
		metal = 0.2;
	} else if (slot == 61) {                                           // ogniwa słoneczne
		vec2 f = abs(fract(UV2 * 1.0) - 0.5);
		c = mix(c, vec3(0.35), smoothstep(0.46, 0.485, max(f.x, f.y)) * (1.0 - smoothstep(0.1, 0.4, max(uv2w.x, uv2w.y))));
		spec = 1.0;
		metal = 0.3;
	} else if (slot == 12) {                                           // papa ze żwirem
		vec3 t = surf(8, suv, 3.0);
		c *= t.x * (0.85 + 0.30 * noise(uv * 0.5 + seed));
		bump = t.yz * 0.5;
	} else if (slot == 24) {                                           // brama segmentowa
		float fade = 1.0 - smoothstep(0.04, 0.14, px);
		c *= 1.0 - 0.45 * fade * smoothstep(0.94, 0.98, fract(v / 0.48));
		bump.y = 0.12 * sin(v / 0.12 * TAU) * fade;
	} else if (slot == 25 || slot == 26 || slot == 27 || (slot >= 37 && slot <= 40) || slot == 22) {   // blacha: lakier i ocynk
		vec3 t = slot == 27 ? surf_round(10, seed * 0.37, 0.9) : surf_round(9, seed * 0.37, 1.1);
		c *= t.x * (0.94 + 0.12 * noise(uv * 3.0 + seed));
		bump = t.yz * 0.35;
		rough = clamp(rough + (1.0 - t.x) * 0.5, 0.2, 0.95);
		metal = slot <= 27 && slot != 22 ? 0.45 : 0.1;
	} else if (slot == 44) {                                           // rdza
		vec3 t = surf_round(11, seed * 0.37, 1.2);
		c = mix(c * t.x, lin(vec3(0.20, 0.17, 0.16)) * t.x, 0.35);
		bump = t.yz * 0.6;
		metal = 0.2;
	} else if (slot == 63) {                                           // naklejka
		vec2 q = clamp(UV2, 0.006, 0.994);
		float i = floor(rnd * 16.0);
		vec2 at = vec2((mod(i, 8.0) + q.x) / 8.0, (floor(i / 8.0) + 1.0 - q.y) * 0.5);
		c = texture(labels, at).rgb * (0.80 + 0.22 * noise(uv * 9.0 + seed));
	} else if (slot == 31) {                                           // zieleń
		c *= 0.6 + 0.8 * noise(v_pos.xz * 9.0 + v_pos.y * 7.0);
	} else if (slot == 29) {                                           // markiza w pasy
		c = mix(c, lin(vec3(0.88, 0.86, 0.80)), step(0.5, fract(UV2.x / 0.5)));
	} else if (slot == 33 || slot == 34 || slot == 35) {               // szyldy i plakaty
		vec2 q = clamp(UV2, 0.004, 0.996);
		vec2 at;
		if (slot == 35) {
			float i = floor(mod(rnd * 6.0 + seed, 6.0));
			at = vec2((i + q.x) * 341.0 / 2048.0, (2560.0 + (1.0 - q.y) * 512.0) / 3072.0);
		} else {
			float i = slot == 33 ? (rnd > 0.995 ? 1.0 : floor(mod(rnd * 28.0 + seed, 28.0))) : 28.0 + floor(mod(rnd * 12.0 + seed, 12.0));
			at = vec2((mod(i, 2.0) + q.x) * 0.5, (floor(i / 2.0) + 1.0 - q.y) * 128.0 / 3072.0);
		}
		c = texture(signs, at).rgb;
		emit = c * (slot == 33 ? 0.35 : 0.12);
		rough = 0.5;
	} else if (slot == 30) {
		emit = c * 1.6;
	} else if (slot == 36) {
		emit = c * 2.2;
	} else if (slot == 21) {                                           // luksfery / matowe szkło
		vec2 f = abs(fract(uv / 0.2) - 0.5);
		c *= 0.55 * (1.0 - 0.4 * (1.0 - smoothstep(0.03, 0.10, px)) * smoothstep(0.42, 0.47, max(f.x, f.y)));
		spec = 0.8;
#ifndef LEAVES
	} else if (slot == 18) {                                           // okno mieszkania
		vec2 gu = vec2(dFdx(u), dFdy(u));
		vec2 gv = vec2(dFdx(v), dFdy(v));
		vec2 ga = vec2(dFdx(UV2.x), dFdy(UV2.x));
		vec2 gb = vec2(dFdx(UV2.y), dFdy(UV2.y));
		bool mapped = dot(ga, ga) > 1e-14 && dot(gb, gb) > 1e-14;   // szybki bez UV2 (świetliki, budki): sama szyba
		vec2 size = mapped ? vec2(length(gu) / length(ga), length(gv) / length(gb)) : vec2(0.5);
		vec2 f = vec2(dot(gu, ga) < 0.0 ? 1.0 - UV2.x : UV2.x, dot(gv, gb) < 0.0 ? 1.0 - UV2.y : UV2.y);
		window_glass(f, clamp(size, vec2(0.05), vec2(12.0)), v_ray, rnd, seed, px, abs(v_vax.y) > 0.98, c, emit);
#endif
	} else if (slot == 19) {                                           // witryna
		vec2 q = vec2(fract(UV2.x) * 3.0, UV2.y * 2.9);
		float id = floor(UV2.x) * 0.13;
		vec4 r = room(q, vec3(3.0, 3.0, 3.5), v_ray, fract(rnd + id), true);
		float lit = step(0.25, fract(rnd * 3.7 + seed * 0.31));
		vec3 warm = mix(vec3(1.0, 0.72, 0.42), vec3(1.0, 0.88, 0.70), fract(rnd * 7.0));
		c = r.rgb * r.a * 0.30;
		emit = r.rgb * r.a * warm * lit * 1.3;
#ifndef LEAVES
		if (rnd > 0.695 && rnd < 0.705) {                              // hol biurowca (town.py: biurowiec): recepcje i poczekalnie
			float lamp;
			vec4 t = office_space(vec2(UV2.x * 3.0, UV2.y * 2.95), v_ray, 2.95, mod(seed, 64.0) * 1.3 + 500.0, hash(vec2(seed, 12.0)), px, true, lamp);
			c = t.rgb * 0.22 * (1.0 - 0.6 * t.a);
			emit = t.rgb * vec3(1.0, 0.92, 0.80) * (0.34 + 0.8 * lamp);
		}
#endif
		spec = 1.0;
		metal = 0.12;
	} else if (slot == 20) {                                           // ściana kurtynowa biurowca, świetlik hali, panel słoneczny
		vec2 cell = floor(UV2);
		vec2 f = fract(UV2);
		vec2 e = min(f, 1.0 - f);
		float line = max(1.0 - smoothstep(0.03, 0.03 + uv2w.x * 1.5, e.x), 1.0 - smoothstep(0.02, 0.02 + uv2w.y * 1.5, e.y));
		line *= 1.0 - smoothstep(0.25, 0.6, max(uv2w.x, uv2w.y));
		spec = 1.0;
		if (rnd < 0.2) {                                               // panel: granatowe ogniwa
			c = lin(mix(vec3(0.10, 0.15, 0.26), vec3(0.14, 0.20, 0.33), hash(cell + seed)));
			line = max(line, 0.35 * (1.0 - smoothstep(0.02, 0.05, abs(fract(f.x * 3.0) - 0.5))) * (1.0 - smoothstep(0.1, 0.3, uv2w.x)));
			metal = 0.45 * (1.0 - line);
#ifndef LEAVES
		} else if (rnd < 0.45) {                                       // zbrojone szkło nad halą: światło z dołu i zacieki
			float one = hash(cell + rnd * 50.0 + seed);
			c = lin(vec3(0.42, 0.47, 0.46)) * (0.55 + 0.5 * one) * (0.75 + 0.35 * noise(vec2(u * 1.7 + seed, v * 0.6)));
			emit = vec3(0.16, 0.12, 0.07) * (0.4 + 0.6 * f.y) * step(0.3, hash(vec2(seed, 7.0)));
			metal = 0.1;
		} else {
			office_glass(f, cell, v_ray, floor(dot(v_uax, vec3(3.0, 0.0, 7.0)) + 0.5), seed, px, c, emit);
#endif
		}
		c = mix(c, vec3(0.03), line);
		emit *= 1.0 - line;
		rough = mix(rough, 0.5, line);
	}

	if ((slot == 6 || slot == 12) && UV2.x > 40.0) { c *= UV2.y; }     // cień pod autem na parkingu
	if (rnd > 0.985 && (slot == 0 || slot == 6 || slot == 12 || slot == 22 || slot == 26 || (slot >= 37 && slot <= 41) || slot == 52)) {
		emit = c * vec3(0.25, 0.22, 0.17);                             // środek parkingu (town.py: parking) rozjaśniają świetlówki
	}
	if (wall && abs(v_vax.y) > 0.5) {   // brud: ochlapany dół, zacieki
		float low = 1.0 - smoothstep(0.0, 0.9, v_pos.y + 0.35 * noise(vec2(u * 2.0, 1.0)));
		float streak = smoothstep(0.55, 0.95, noise(vec2(u * 2.6, v * 0.18 + seed))) * (1.0 - smoothstep(0.15, 0.6, px));
		c *= 1.0 - 0.28 * low - 0.14 * streak;
	}
	NORMAL = normalize(NORMAL + v_uview * bump.x + v_vview * bump.y);
	ALBEDO = c;
	ROUGHNESS = rough;
	METALLIC = metal;
	SPECULAR = spec;
	EMISSION = emit;
}
