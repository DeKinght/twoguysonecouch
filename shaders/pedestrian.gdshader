shader_type spatial;
render_mode cull_disabled;
// Przechodzień z losowymi kolorami. Podstawą jest malowana tekstura oryginału, a kolor strefy (skóra, włosy, ubrania)
// dodaje do niej tylko różnicę między nowym a namalowanym - cienie, szwy, plamy i fałdy zostają.
// Maski stref robi tools/characters/ped_zones.py, kolory losuje i ustawia PedLook. Kolory to zwykłe sRGB
// (bez source_color): liczymy w sRGB, tak jak były namalowane, i dopiero wynik zamieniamy na liniowy.

uniform sampler2D paint_tex : filter_linear_mipmap_anisotropic;
uniform sampler2D surface_tex : filter_linear_mipmap_anisotropic;  // G szorstkość, B metal
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic;
uniform sampler2D zones_a : hint_default_transparent, filter_linear_mipmap_anisotropic;  // skóra, włosy, góra, dół
uniform sampler2D zones_b : hint_default_transparent, filter_linear_mipmap_anisotropic;  // czapka, buty, dodatek 1, dodatek 2

uniform vec3 delta[8];  // nowy kolor strefy - namalowany
// Cień w strefie = jasność tekstury * gain + bias (1 tam, gdzie tekstura ma kolor bazowy strefy).
uniform vec4 gain_a = vec4(0.0);
uniform vec4 bias_a = vec4(1.0);
uniform vec4 gain_b = vec4(0.0);
uniform vec4 bias_b = vec4(1.0);

// Mimika (PedFace): powieka, uśmiech (-1..1), brwi (-1 wściekły .. 1 smutny), zmrużenie od dołu.
instance uniform vec4 face = vec4(0.0);
instance uniform float talk = 0.0;  // opuszczona szczęka 0..1
instance uniform float lid_left = -1.0;  // powieka lewego oka, gdy mruga osobno (kamerdyner); -1 = razem z prawym
uniform mat4 to_head = mat4(0.0);   // z położenia spoczynkowego do układu kości głowy
uniform vec3 mouth = vec3(0.1, 0.0, 0.0);  // kącik x, kącik y, środek y
uniform vec2 mouth_gain = vec2(1.0);       // jak mocno się uśmiecha i krzywi (naburmuszony musi się bardziej postarać)
uniform vec3 brow = vec3(0.0);      // wysokość brwi przy nosie i na zewnątrz (0 = nie widać), zasięg w dół (okulary mniej)
uniform bool has_eyes = false;
uniform float eye_x[4];
uniform float lid_top[22];
uniform float lid_low[22];
uniform vec4 lid_r = vec4(0.0);     // kolor powieki, w = 1 - farbuje się razem ze skórą
uniform vec4 lid_l = vec4(0.0);

varying vec3 head_at;

float bump(vec2 d) {
	return exp(-dot(d, d));
}

// O ile przesunąć punkt twarzy (układ kości głowy).
vec3 grimace(vec3 p) {
	float side = p.x < 0.0 ? -1.0 : 1.0;
	float ax = abs(p.x);
	vec3 o = vec3(0.0);
	// Usta wyginają się w łuk: kąciki w górę, środek w dół (albo na odwrót).
	float bend = face.y * (face.y > 0.0 ? mouth_gain.x : mouth_gain.y);
	float q = ax / mouth.x;
	float lips = mix(mouth.z, mouth.y, min(q * q, 1.4));
	float band = bump(vec2((p.y - lips) / 0.035, 0.0)) * (1.0 - smoothstep(1.1, 2.1, q));
	o.y += bend * 0.024 * clamp(mouth.x / 0.09, 0.55, 1.2) * (min(q * q, 1.3) - 0.35) * band;
	o.x += side * max(bend, 0.0) * 0.007 * smoothstep(0.3, 1.0, q) * band;
	o.yz += vec2(0.005) * max(face.y, 0.0) * bump(vec2((ax - mouth.x - 0.02) / 0.04, (p.y - mouth.y - 0.06) / 0.035));
	o.y -= talk * 0.012 * (1.0 - smoothstep(lips - 0.012, lips + 0.002, p.y)) * smoothstep(lips - 0.13, lips - 0.04, p.y) * bump(vec2(ax / 0.08, 0.0));
	if (brow.x > 0.0) {
		float dy = p.y - brow.x;
		float inner = bump(vec2((ax - 0.045) / 0.04, dy / (dy < 0.0 ? brow.z : 0.05)));
		dy = p.y - brow.y;
		float outer = bump(vec2((ax - 0.125) / 0.04, dy / (dy < 0.0 ? brow.z : 0.05)));
		o.y += face.z * (0.015 * inner - 0.007 * outer);
		o.x += side * min(face.z, 0.0) * 0.006 * inner;
	}
	return o * smoothstep(0.0, 0.05, p.z);
}

void vertex() {
	head_at = (to_head * vec4(CUSTOM0.xyz, 1.0)).xyz;
	if (dot(face.yz, face.yz) + talk > 0.0 && head_at.z > 0.0) {
		// Przesunięcie liczone w spoczynku przechodzi do obecnej pozy przez układ normalna-styczna.
		vec3 o = transpose(mat3(to_head)) * grimace(head_at);
		vec3 n = normalize(CUSTOM1.xyz);
		vec3 t = normalize(CUSTOM2.xyz);
		VERTEX += NORMAL * dot(o, n) + TANGENT * dot(o, t) + normalize(cross(NORMAL, TANGENT)) * dot(o, normalize(cross(n, t)));
	}
}

// Powieka na oku k (0 prawe, 1 lewe): x - krycie skórą, y - krycie linią rzęs, z - cień.
vec3 eyelid(vec2 p, int k, float shut) {
	float x0 = eye_x[k * 2];
	float x1 = eye_x[k * 2 + 1];
	float u = (p.x - x0) / (x1 - x0);
	if (u < -0.1 || u > 1.1) {
		return vec3(0.0);
	}
	float f = clamp(u, 0.0, 1.0) * 10.0;
	int i = min(int(f), 9);
	float top = mix(lid_top[k * 11 + i], lid_top[k * 11 + i + 1], f - float(i));
	float low = mix(lid_low[k * 11 + i], lid_low[k * 11 + i + 1], f - float(i));
	float out_ = clamp(max(-u, u - 1.0) / 0.1, 0.0, 1.0);
	float mid = mix(top, low, 0.6);
	top = mix(top, mid, out_);
	low = mix(low, mid, out_);
	float soft = max(fwidth(p.y), 0.0004);
	float rise = mix(low, top, face.w * 0.4);
	float edge = mix(top, low, shut);
	edge = max(edge, rise);
	float inside = (1.0 - smoothstep(top - 0.001, top + 0.001, p.y)) * smoothstep(low - 0.0015, low + 0.0005, p.y);
	float upper = smoothstep(edge - soft, edge + soft, p.y) * step(0.01, shut);
	float lower = (1.0 - smoothstep(rise - soft, rise + soft, p.y)) * step(0.01, face.w);
	float line = (1.0 - smoothstep(0.0012, 0.0022 + soft, abs(p.y - edge))) * smoothstep(0.0, 0.15, shut) * (1.0 - out_);
	float shade = mix(0.95, 1.05, clamp((p.y - edge) / 0.02, 0.0, 1.0));
	return vec3(max(upper, lower) * inside, line, shade);
}

vec3 to_linear(vec3 c) {
	return mix(pow((c + 0.055) / 1.055, vec3(2.4)), c / 12.92, lessThan(c, vec3(0.04045)));
}

void fragment() {
	vec3 paint = texture(paint_tex, UV).rgb;
	vec4 za = texture(zones_a, UV);
	vec4 zb = texture(zones_b, UV);
	vec3 lid = vec3(0.0);
	if (has_eyes && max(face.x, lid_left) + face.w > 0.0 && head_at.z > 0.0) {
		int k = head_at.x < 0.0 ? 0 : 1;
		vec4 tone = k == 0 ? lid_r : lid_l;
		lid = eyelid(head_at.xy, k, k == 1 && lid_left >= 0.0 ? lid_left : face.x);
		paint = mix(paint, tone.rgb * lid.z, lid.x);
		paint = mix(paint, tone.rgb * 0.22, lid.y * 0.85);
		float cover = max(lid.x, lid.y);
		za = mix(za, vec4(tone.w, 0.0, 0.0, 0.0), cover);
		zb = mix(zb, vec4(0.0), cover);
	}
	float light = dot(paint, vec3(0.299, 0.587, 0.114));
	vec4 a = za * clamp(light * gain_a + bias_a, 0.35, 1.4);
	vec4 b = zb * clamp(light * gain_b + bias_b, 0.35, 1.4);
	paint += delta[0] * a.r + delta[1] * a.g + delta[2] * a.b + delta[3] * a.a;
	paint += delta[4] * b.r + delta[5] * b.g + delta[6] * b.b + delta[7] * b.a;
	vec2 surface = texture(surface_tex, UV).gb;
	ALBEDO = to_linear(clamp(paint, 0.0, 1.0));
	ROUGHNESS = mix(surface.x, 0.75, lid.x);
	METALLIC = surface.y;
	NORMAL_MAP = mix(texture(normal_tex, UV).rgb, vec3(0.5, 0.5, 1.0), lid.x);
}
