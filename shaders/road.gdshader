shader_type spatial;
// Kafle ulic (tools/decor/roads.py). Slot w UV.x jak w budynkach: 41 = jezdnia, 7 = krawężnik, 6 = pas chodnika,
// reszta = metal (wpusty, włazy). Wzór asfaltu liczony z pozycji w świecie, więc kafle nie powtarzają się i nie mają szwów.
uniform sampler2DArray surfaces : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray marks : filter_linear_mipmap_anisotropic, repeat_disable;  // R biały pas, G żółty, B ślady kół
uniform sampler2D noise_map : filter_linear_mipmap, repeat_enable;                // R szum, G odległość od pęknięcia
varying vec3 v_at;
varying flat int v_slot;

float hash(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

float noise(vec2 p) {
	return texture(noise_map, p / 128.0).r;
}

void vertex() {
	v_at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_slot = int(UV.x * 64.0);
}

void fragment() {
	vec2 p = v_at.xz;
	float px = max(fwidth(p.x), fwidth(p.y));
	float close = 1.0 - smoothstep(0.004, 0.025, px);
	vec3 c;
	float rough = 0.9;
	if (v_slot == 41) {
		vec3 m = texture(marks, vec3(UV2, floor(UV.y * 8.0))).rgb;
		float big = noise(p * 0.11) * 0.6 + noise(p * 0.37 + 9.0) * 0.4;
		c = vec3(0.098, 0.106, 0.116) * (0.84 + 0.36 * big);
		// łaty po naprawach: prostokąty z ciemniejszym, gładszym asfaltem i zalanym szwem
		vec2 cell = floor(p / 6.5);
		vec2 q = p - (cell + 0.5) * 6.5 - (vec2(hash(cell), hash(cell + 7.0)) - 0.5) * 3.0;
		vec2 half_size = vec2(0.5 + hash(cell + 3.0), 0.5 + hash(cell + 5.0) * 1.3);
		float d = max(abs(q.x) - half_size.x, abs(q.y) - half_size.y);
		float patch_on = step(0.74, hash(cell + 11.0));
		float aa = max(px, 0.004);
		c *= 1.0 - 0.20 * patch_on * (1.0 - smoothstep(-aa, aa, d));
		float tar = patch_on * (1.0 - smoothstep(0.018, 0.018 + aa * 1.5, abs(d)));
		// pęknięcia zalane smołą: wąskie poziomice szumu, tylko miejscami
		float crack = texture(noise_map, p / 24.0).g * 0.25;
		tar = max(tar, (1.0 - smoothstep(0.007, 0.021 + px, crack)) * min(1.0, 0.02 / px) * smoothstep(0.56, 0.66, noise(p * 0.13 + 50.0)));
		c *= 1.0 + 0.16 * m.b * (0.6 + 0.6 * noise(p * 1.7));                      // wyślizgane koleiny
		float oil = smoothstep(0.66, 0.9, noise(p * 0.8 + 77.0)) * (1.0 - m.b);
		c *= 1.0 - 0.28 * oil;
		float grain = noise(p * 110.0);       // kruszywo
		c *= mix(1.0, 0.74 + 0.52 * grain, close);
		vec3 t = texture(surfaces, vec3(p / 3.1, 8.0)).rgb;
		c *= 0.75 + 0.5 * t.r;
		float worn = 0.90 - 0.55 * smoothstep(0.50, 0.80, noise(p * 3.1) * 0.55 + noise(p * 11.0) * 0.45) - 0.22 * m.b;
		c = mix(c, vec3(0.70, 0.71, 0.69) * (0.88 + 0.12 * grain), m.r * worn);
		c = mix(c, vec3(0.70, 0.42, 0.09) * (0.88 + 0.12 * grain), m.g * worn);
		c = mix(c, vec3(0.022, 0.023, 0.026), tar * 0.8);
		rough = mix(0.92, 0.55, max(tar * 0.8, oil * 0.35));
	} else if (v_slot == 6) {
		// Pas chodnika przy krawężniku: ten sam beton i te same fugi co reszta chodnika (SuburbBuilder.C_SIDEWALK
		// i C_SIDEWALK_JOINT w solid.gdshader), żeby oba pasy były jednym chodnikiem.
		c = vec3(0.355, 0.355, 0.330) * (0.45 + 1.1 * texture(surfaces, vec3(p / 3.7, 4.0)).r) * (0.86 + 0.28 * noise(p * 0.45));
		vec2 m = mod(p + vec2(19.0, 5.8), 9.0);                   // miejsce w module (WorldGenerator.ORIGIN, M)
		vec2 k = floor(m / 1.5 + 0.5);                            // najbliższa fuga (co 1,5 m, bez krawędzi modułu)
		vec2 far = 4.5 - abs(m - 4.5);                            // od krawędzi modułu: fuga biegnie w poprzek chodnika
		vec2 on = (1.0 - smoothstep(0.025, 0.025 + max(px, 0.002), abs(m - k * 1.5))) * step(0.5, k) * step(k, vec2(5.5)) * step(far.yx, vec2(1.1));
		c *= 1.0 - 0.285 * max(on.x, on.y);
	} else if (v_slot == 7) {
		vec3 t = texture(surfaces, vec3(p / 2.6, 4.0)).rgb;
		c = vec3(0.34, 0.34, 0.33) * (0.35 + 1.3 * t.r) * (0.84 + 0.3 * noise(p * 0.7));
		float u = UV2.x;
		float j = abs(fract(u + 0.5) - 0.5);
		float w = max(fwidth(u), 0.003);
		c *= 0.90 + 0.2 * hash(vec2(floor(u), 3.0));
		c *= 1.0 - 0.55 * (1.0 - smoothstep(0.006, 0.006 + w, j)) * (1.0 - smoothstep(0.02, 0.09, w));
	} else {
		c = v_slot == 52 ? vec3(0.012) : vec3(0.085, 0.088, 0.092) * (0.75 + 0.5 * noise(p * 14.0));
		rough = 0.45;
		METALLIC = v_slot == 52 ? 0.0 : 0.6;
	}
	ALBEDO = c;
	ROUGHNESS = rough;
	SPECULAR = 0.35;
}
