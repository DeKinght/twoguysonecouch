// Wzory tkanin: strój robotnika (worker_outfit.gdshader) i ich próbki w garderobie (fabric_swatch.gdshader).
// 0 gładka, 1 krata, 2 paski, 3 hawajska, 4 moro, 5 lampart, 6 plamy farby, 7 odblaski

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
