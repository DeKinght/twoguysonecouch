shader_type spatial;
// Budynki tła (tools/buildings). Jeden materiał na wszystkie modele:
//   UV.x  = slot materiału (kolejność jak SLOTS w tools/buildings/geo.py), UV.y = liczba losowa,
//   UV2   = współrzędne szyby / szyldu / markizy.
// INSTANCE_CUSTOM (MultiMesh, WorldGenerator._add_building): x = kolor ścian, y = kolor dachu,
//   z = akcent (drzwi, markizy, okiennice), w = ziarno (szyld, zapalone okna).
// Wzory (cegła, dachówka, deski, blacha...) liczone z pozycji w metrach - bez tekstur; z daleka gasną.

uniform sampler2D signs : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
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
const vec4 FIX[46] = {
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
	vec4(0.42, 0.24, 0.14, 0.95), vec4(0.45, 0.29, 0.17, 0.85)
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

vec3 lin(vec3 c) {
	return mix(pow((c + 0.055) / 1.055, vec3(2.4)), c / 12.92, lessThan(c, vec3(0.04045)));
}

void vertex() {
	int slot = clamp(int(UV.x * 64.0), 0, 45);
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
	v_col = lin(c);
	v_prop = vec4(float(slot), UV.y, k.w, rough);
	v_pos = VERTEX;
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
	} else if (shop) {   // półki z towarem
		vec2 s = (m >= t.z ? h.xy : h.zy) * vec2(5.0, 2.6);
		float item = hash(floor(s) + floor(rnd * 90.0));
		vec2 f = fract(s);
		if (s.y < 5.2 && item > 0.2 && f.x > 0.12 && f.y < 0.4 + item * 0.45) {
			c = 0.25 + 0.65 * fract(item * vec3(17.0, 31.0, 53.0));
		} else if (f.y > 0.9 && s.y < 5.6) {
			c = vec3(0.25, 0.2, 0.16);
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
	vec3 c = v_col;
	float rough = v_prop.w;
	float metal = 0.0;
	vec2 bump = vec2(0.0);
	vec3 emit = vec3(0.0);
	float spec = 0.5;
	bool wall = false;

	if (slot == 0 || slot == 1 || slot == 6 || slot == 43) {          // tynk, beton, płyta
		c *= 0.94 + 0.12 * noise(uv * 1.3) * (1.0 - smoothstep(0.1, 0.5, px)) + 0.03;
		c *= 1.0 - 0.10 * (1.0 - smoothstep(0.01, 0.05, px)) * noise(uv * 28.0);
		wall = true;
	} else if (slot == 2) {                                            // cegła 27 x 9 cm
		float row = floor(v / 0.09);
		vec2 b = vec2(u / 0.27 + 0.5 * mod(row, 2.0), v / 0.09);
		vec2 f = fract(b);
		float fade = 1.0 - smoothstep(0.015, 0.05, px);
		vec2 e = min(f, 1.0 - f) * vec2(0.27, 0.09);
		float joint = 1.0 - smoothstep(0.004, 0.010 + px * 0.5, min(e.x, e.y));
		c *= mix(1.0, 0.72 + 0.5 * hash(floor(b) + 7.0), fade);
		c = mix(c, lin(vec3(0.66, 0.61, 0.54)), joint * 0.65 * fade + 0.08 * (1.0 - fade));
		c *= 0.92 + 0.16 * noise(uv * 0.9);
		bump.y = (smoothstep(0.75, 1.0, f.y) - (1.0 - smoothstep(0.0, 0.25, f.y))) * 0.35 * fade;
		wall = true;
	} else if (slot == 3) {                                            // deska elewacyjna
		float f = fract(v / 0.17);
		float fade = 1.0 - smoothstep(0.03, 0.09, px);
		c *= mix(0.93, (0.94 + 0.08 * hash(vec2(floor(v / 0.17), 3.0))) * (1.0 - 0.55 * smoothstep(0.88, 0.97, f)), fade);
		bump.y = -0.28 * fade;
		wall = true;
	} else if (slot == 4 || slot == 5 || slot == 23) {                 // drewno (pionowe deski)
		float f = fract(u / 0.14);
		float fade = 1.0 - smoothstep(0.02, 0.07, px);
		c *= mix(0.92, (0.78 + 0.4 * hash(vec2(floor(u / 0.14), 5.0))) * (1.0 - 0.6 * smoothstep(0.93, 0.98, f)), fade);
		c *= 1.0 - 0.18 * fade * noise(vec2(u * 60.0, v * 3.0));
	} else if (slot == 45) {                                           // bale
		float f = fract(v / 0.26) * 2.0 - 1.0;
		float fade = 1.0 - smoothstep(0.05, 0.13, px);
		c *= mix(0.8, 1.0 - 0.75 * smoothstep(0.75, 1.0, abs(f)), fade) * (0.85 + 0.25 * noise(vec2(u * 0.8, v * 14.0)));
		bump.y = f * 0.8 * fade;
		wall = true;
	} else if (slot == 7) {                                            // kamień ciosany
		float row = floor(v / 0.4);
		vec2 b = vec2(u / 0.8 + 0.5 * mod(row, 2.0), v / 0.4);
		vec2 e = min(fract(b), 1.0 - fract(b)) * vec2(0.8, 0.4);
		float fade = 1.0 - smoothstep(0.04, 0.14, px);
		c *= mix(1.0, 0.86 + 0.24 * hash(floor(b)), fade);
		c *= 1.0 - 0.4 * fade * (1.0 - smoothstep(0.008, 0.02 + px, min(e.x, e.y)));
		c *= 0.92 + 0.14 * noise(uv * 5.0);
		wall = true;
	} else if (slot == 9) {                                            // dachówka
		float row = floor(v / 0.34);
		float a = u / 0.23;
		float fade = 1.0 - smoothstep(0.05, 0.13, px);
		c *= mix(0.86, (0.78 + 0.4 * hash(vec2(floor(a), row))) * (0.55 + 0.45 * smoothstep(0.0, 0.18, fract(v / 0.34))), fade);
		c *= 0.88 + 0.22 * noise(uv * 0.7);
		bump = vec2(cos(a * TAU) * 0.6, -0.25) * fade;
	} else if (slot == 11) {                                           // gont
		float row = floor(v / 0.2);
		float a = u / 0.32 + 0.37 * row;
		float fade = 1.0 - smoothstep(0.03, 0.10, px);
		c *= mix(0.9, (0.72 + 0.5 * hash(vec2(floor(a), row))) * (0.6 + 0.4 * smoothstep(0.0, 0.2, fract(v / 0.2))), fade);
		c *= 0.88 + 0.22 * noise(uv * 0.8);
	} else if (slot == 10 || slot == 28) {                             // blacha na rąbek
		float f = abs(fract(u / 0.5) - 0.5) * 0.5;
		float fade = 1.0 - smoothstep(0.03, 0.12, px);
		c *= 1.0 - 0.45 * fade * (1.0 - smoothstep(0.012, 0.03, f));
		c *= 0.92 + 0.14 * noise(uv * vec2(2.0, 0.5));
		metal = 0.35;
	} else if (slot == 13 || slot == 14) {                             // blacha trapezowa
		float w = slot == 13 ? 0.22 : 0.28;
		float fade = 1.0 - smoothstep(0.03, 0.09, px);
		bump.x = clamp(sin(u / w * TAU) * 2.0, -1.0, 1.0) * 0.55 * fade;
		c *= 1.0 - 0.14 * fade * (0.5 + 0.5 * cos(u / w * TAU));
		c = mix(c, lin(vec3(0.42, 0.25, 0.16)), 0.35 * smoothstep(0.62, 0.9, noise(uv * vec2(1.6, 0.35) + seed)));
		metal = 0.25;
		wall = true;
	} else if (slot == 12) {                                           // papa ze żwirem
		c *= 0.8 + 0.35 * noise(uv * 0.6) + 0.15 * hash(floor(uv * 25.0)) * (1.0 - smoothstep(0.02, 0.06, px));
	} else if (slot == 24) {                                           // brama segmentowa
		float fade = 1.0 - smoothstep(0.04, 0.14, px);
		c *= 1.0 - 0.45 * fade * smoothstep(0.94, 0.98, fract(v / 0.48));
		bump.y = 0.12 * sin(v / 0.12 * TAU) * fade;
	} else if (slot == 25 || slot == 26 || slot == 27) {
		metal = 0.45;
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
			float i = slot == 33 ? floor(mod(rnd * 16.0 + seed, 16.0)) : 16.0 + floor(mod(rnd * 8.0 + seed, 8.0));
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
