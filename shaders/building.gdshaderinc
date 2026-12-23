// Wspólny kod building.gdshader (nieprzezroczyste) i decor_leaf.gdshader (LEAVES: zieleń z wycinanymi liśćmi).
// Budynki tła (tools/buildings) i dekoracje miasta (tools/decor). Jeden materiał na wszystkie modele:
//   UV.x  = slot materiału (kolejność jak SLOTS w tools/buildings/geo.py), UV.y = liczba losowa,
//   UV2   = współrzędne szyby / szyldu / markizy.
// INSTANCE_CUSTOM (MultiMesh, WorldGenerator._add_building): x = kolor ścian, y = kolor dachu,
//   z = akcent (drzwi, markizy, okiennice), w = ziarno (szyld, zapalone okna).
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
uniform sampler2D decor_signs : source_color, filter_linear_mipmap_anisotropic, repeat_disable;  // billboardy, znaki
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
	else if (slot == 58) { c = PAINT[wi % 8]; rough = 0.55; }
	v_col = lin(c);
	v_prop = vec4(float(slot), UV.y, k.w, rough);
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

	if (slot == 0 || slot == 1 || slot == 6 || slot == 43) {          // tynk, beton, płyta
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
			float i = floor(mod(rnd * 8.0 + seed, 8.0));
			at = vec2((mod(i, 2.0) + q.x) * 0.5, (floor(i / 2.0) + 1.0 - q.y) * 440.0 / 2048.0);
		} else {
			at = vec2((floor(rnd * 8.0) + q.x) / 8.0, (1792.0 + (1.0 - q.y) * 256.0) / 2048.0);
		}
		c = texture(decor_signs, at).rgb;
		emit = c * (slot == 56 ? 0.45 : 0.06);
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
			at = vec2((i + q.x) * 341.0 / 2048.0, 0.75 + (1.0 - q.y) * 0.25);
		} else {
			float i = slot == 33 ? (rnd > 0.995 ? 1.0 : floor(mod(rnd * 16.0 + seed, 16.0))) : 16.0 + floor(mod(rnd * 8.0 + seed, 8.0));
			at = vec2((mod(i, 2.0) + q.x) * 0.5, (floor(i / 2.0) + 1.0 - q.y) / 16.0);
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
	} else if (slot == 18 || slot == 19) {                             // okno, witryna
		bool shop = slot == 19;
		vec2 q = shop ? vec2(fract(UV2.x) * 3.0, UV2.y * 2.9) : (UV2 - 0.5) * vec2(1.4, 1.6) + vec2(1.6, 1.55);
		float id = shop ? floor(UV2.x) * 0.13 : 0.0;
		vec4 r = room(q, shop ? vec3(3.0, 3.0, 3.5) : vec3(3.2, 2.7, 3.6), v_ray, fract(rnd + id), shop);
		float lit = shop ? step(0.25, fract(rnd * 3.7 + seed * 0.31)) : step(0.70, hash(vec2(rnd * 97.0, seed + 3.0)));
		vec3 warm = mix(vec3(1.0, 0.72, 0.42), vec3(1.0, 0.88, 0.70), fract(rnd * 7.0));
		c = r.rgb * r.a * 0.30;
		emit = r.rgb * r.a * warm * lit * (shop ? 1.3 : 1.1);
		if (!shop) {   // zasłony po bokach albo roleta
			float kind = fract(rnd * 13.0 + seed * 0.17);
			vec3 cloth = lin(mix(vec3(0.85, 0.80, 0.70), 0.35 + 0.5 * fract(rnd * vec3(37.0, 59.0, 83.0)), 0.35));
			float cover = 0.0;
			if (kind < 0.5) {
				cover = step(0.5 - (0.16 + 0.2 * fract(rnd * 29.0)), abs(UV2.x - 0.5));
				cloth *= 0.75 + 0.25 * sin(UV2.x * 60.0);
			} else if (kind < 0.8) {
				cover = step(1.0 - 0.75 * fract(rnd * 31.0), UV2.y);
				cloth *= 0.85 + 0.15 * step(0.3, fract(UV2.y * 22.0));
			}
			c = mix(c, cloth * 0.45, cover);
			emit = mix(emit, cloth * warm * lit * 0.4, cover);
		}
		spec = 1.0;
		metal = 0.12;
	} else if (slot == 20) {                                           // ściana kurtynowa biurowca
		vec2 cell = floor(UV2);
		vec2 f = fract(UV2);
		float one = hash(cell + rnd * 50.0 + seed);
		float floor_lit = step(0.72, hash(vec2(cell.y, seed + rnd * 9.0)));
		vec4 r = room(f * vec2(1.5, 3.0), vec3(1.5, 3.0, 4.5), vec3(v_ray.x * 0.3, v_ray.yz), 0.3, false);
		float lit = max(floor_lit * step(0.25, one), step(0.90, one));
		c = lin(mix(vec3(0.16, 0.24, 0.30), vec3(0.22, 0.30, 0.33), one)) + r.rgb * r.a * 0.05;
		emit = r.rgb * r.a * vec3(1.0, 0.86, 0.66) * lit * 0.9;
		vec2 e = min(f, 1.0 - f);
		float line = max(1.0 - smoothstep(0.03, 0.03 + uv2w.x * 1.5, e.x), 1.0 - smoothstep(0.02, 0.02 + uv2w.y * 1.5, e.y));
		line *= 1.0 - smoothstep(0.25, 0.6, max(uv2w.x, uv2w.y));
		c = mix(c, vec3(0.03), line);
		emit *= 1.0 - line;
		spec = 1.0;
		metal = 0.45 * (1.0 - line);
		rough = mix(rough, 0.5, line);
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
