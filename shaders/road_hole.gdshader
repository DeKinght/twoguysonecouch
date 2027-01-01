shader_type spatial;
// Dziury w jezdni (RoadKit): płaska płytka tuż nad asfaltem, a głębię liczy się z kierunku patrzenia, więc nie trzeba wycinać drogi.
// kind: 0 wyboje / wykop, 1 studzienka, 2 dziura pełna wody, 3 mokry asfalt wokół. fill: 0 = pusta, 1 = zalana świeżym asfaltem na równo.
render_mode cull_back, shadows_disabled;

uniform vec2 half_size = vec2(0.8, 0.6);
uniform float depth = 0.2;
uniform float rough_edge = 0.16;
uniform float rim = 0.1;
uniform int kind = 0;
uniform float fill = 0.0;
uniform float seed = 0.0;

varying vec3 lp;
varying vec3 eye;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

void vertex() {
	lp = VERTEX;
	eye = (inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz;
}

void fragment() {
	vec2 q = lp.xz / half_size;
	float wob = (noise(lp.xz * 5.0 + seed) - 0.5) * 2.0 * rough_edge + (noise(lp.xz * 17.0 + seed) - 0.5) * rough_edge;
	float e = length(q) + wob;
	if (kind == 3) {
		wob = (noise(lp.xz * 1.7 + seed) - 0.5) * 0.9 + (noise(lp.xz * 6.0 + seed) - 0.5) * 0.25;
		e = length(q) + wob + (hash(floor(lp.xz * 90.0)) - 0.5) * 0.12;      // mokra plama rozchodzi się drobinami, bez krawędzi
	}
	if (e > 1.0 + (kind == 3 ? 0.0 : rim)) {
		discard;
	}
	vec3 tar = vec3(0.022, 0.022, 0.025) * (0.75 + 0.6 * noise(lp.xz * 60.0));
	float grit = noise(lp.xz * 45.0 + seed);
	if (e > 1.0) {
		// Kruszywo na krawędzi; przy studzience żeliwny kołnierz.
		ALBEDO = kind == 1 ? vec3(0.10, 0.10, 0.105) * (0.8 + 0.4 * grit) : mix(vec3(0.20, 0.195, 0.19), vec3(0.34, 0.33, 0.31), grit);
		ROUGHNESS = kind == 1 ? 0.55 : 0.95;
		METALLIC = kind == 1 ? 0.5 : 0.0;
	} else if (kind == 3) {
		ALBEDO = vec3(0.045, 0.047, 0.052) * (0.85 + 0.3 * grit);
		ROUGHNESS = 0.14;
		SPECULAR = 0.55;
	} else if (kind == 2) {
		vec2 w = lp.xz * 6.0;
		float t = TIME * 2.6;
		float r = length(lp.xz);
		float ring = sin(r * 26.0 - t * 5.0) * exp(-r * 1.6);
		vec2 slope = lp.xz / max(r, 0.02) * ring * 0.35 + (vec2(noise(w + t), noise(w.yx - t)) - 0.5) * 0.35;
		NORMAL = normalize((VIEW_MATRIX * MODEL_MATRIX * vec4(slope.x, 1.0, slope.y, 0.0)).xyz);
		ALBEDO = mix(vec3(0.16, 0.115, 0.07), vec3(0.34, 0.30, 0.24), clamp(ring * 0.8 + 0.25 * grit, 0.0, 1.0));
		ROUGHNESS = 0.12;
		SPECULAR = 0.6;
	} else {
		float deep = max(depth * (1.0 - fill), 0.004);
		vec3 v = normalize(lp - eye);
		vec2 d = v.xz / half_size;
		float a = max(dot(d, d), 1e-5);
		float b = dot(q, d);
		float c = min(dot(q, q) - 1.0, 0.0);
		float side = (-b + sqrt(max(b * b - a * c, 0.0))) / a;
		float down = deep / max(-v.y, 0.03);
		bool bottom = down < side;
		vec3 hit = lp + v * min(side, down);
		float y = hit.y - lp.y;
		vec2 along = bottom ? hit.xz : vec2(atan(hit.x, hit.z) * 1.3, y * 2.0);
		float n = noise(along * 14.0 + seed);
		vec3 col;
		if (kind == 1) {
			col = mix(vec3(0.20, 0.195, 0.185), vec3(0.28, 0.27, 0.25), n) * (fract(-y * 2.2) < 0.06 ? 0.55 : 1.0);
			col *= exp(y * 1.9);
		} else {
			vec3 soil = mix(vec3(0.17, 0.115, 0.07), vec3(0.29, 0.21, 0.14), n);
			vec3 stones = mix(vec3(0.19, 0.185, 0.175), vec3(0.37, 0.35, 0.32), noise(along * 30.0));
			col = bottom ? mix(soil, stones, step(0.62, noise(along * 9.0 + 3.0))) : (y > -0.07 ? vec3(0.055, 0.055, 0.06) : (y > -0.16 ? stones : soil));
			col *= mix(0.55, 1.0, exp(y * 3.0));
			col = bottom ? mix(col, tar, smoothstep(0.0, 0.12, fill)) : col;
		}
		ALBEDO = col;
		ROUGHNESS = 0.95;
	}
}
