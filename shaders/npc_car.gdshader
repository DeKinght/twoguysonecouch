shader_type spatial;
// Auta NPC (tools/blender/npc_cars.py). Jeden materiał na całą flotę: UV.x siatki wskazuje slot
// (kolejność jak SLOTS w generatorze), a lakier jest osobny dla każdego auta (instance uniform).

instance uniform vec3 paint : source_color = vec3(0.7, 0.1, 0.08);
instance uniform float lights = 1.0;   // 0 = zaparkowane, światła zgaszone

varying flat vec3 v_color;
varying flat vec3 v_surf;   // szorstkość, metaliczność, świecenie
// Miganie liczone dopiero w pikselach: czas w vertex() kazałby lampom w hali rysować cienie auta od nowa co klatkę.
varying flat float v_blink;
varying flat vec3 v_glow;   // światła: przód ciepła biel, tył ledwo żarząca się czerwień
varying flat float v_paint; // 1 = lakier (połysk, kurz przy progach)
varying float v_height;     // wysokość w siatce nadwozia
varying flat float v_glass; // 1 = szyba (nieprzezroczysta: malowany gradient i ukośne błyski)
varying vec3 v_pos;

const vec3 LIGHT_FRONT = vec3(1.5, 1.36, 1.05);
const vec3 LIGHT_REAR = vec3(0.22, 0.003, 0.002);

// kolor sRGB + szorstkość
const vec4 SLOT[36] = {
	vec4(1.0, 1.0, 1.0, 0.3), vec4(1.0, 1.0, 1.0, 0.35), vec4(0.21, 0.29, 0.34, 0.06), vec4(0.13, 0.13, 0.14, 0.75),
	vec4(0.80, 0.81, 0.83, 0.22), vec4(0.09, 0.09, 0.095, 0.95), vec4(0.70, 0.74, 0.78, 0.12), vec4(0.62, 0.05, 0.05, 0.2),
	vec4(1.0, 0.55, 0.08, 0.25), vec4(0.93, 0.93, 0.91, 0.4), vec4(0.08, 0.08, 0.09, 0.3), vec4(0.48, 0.33, 0.22, 0.85),
	vec4(0.15, 0.35, 1.0, 0.2), vec4(1.0, 0.12, 0.1, 0.2), vec4(1.0, 0.76, 0.08, 0.35), vec4(0.80, 0.13, 0.11, 0.4),
	vec4(0.45, 0.24, 0.13, 0.95), vec4(0.55, 0.36, 0.20, 0.7), vec4(0.96, 0.50, 0.12, 0.4), vec4(0.76, 0.36, 0.24, 0.35),
	vec4(0.66, 0.67, 0.70, 0.35), vec4(0.16, 0.45, 0.27, 0.5), vec4(0.13, 0.30, 0.68, 0.45), vec4(0.92, 0.86, 0.72, 0.7),
	vec4(0.05, 0.05, 0.06, 0.8), vec4(0.55, 0.55, 0.55, 0.9), vec4(1.0, 0.98, 0.92, 0.1), vec4(0.92, 0.70, 0.18, 0.5),
	vec4(0.45, 0.46, 0.48, 0.6), vec4(0.13, 0.14, 0.15, 0.4), vec4(0.70, 0.71, 0.73, 0.5), vec4(0.95, 0.10, 0.08, 0.2), vec4(0.10, 0.13, 0.155, 0.12),
	vec4(0.42, 0.42, 0.44, 0.4), vec4(0.87, 0.60, 0.30, 0.75), vec4(1.0, 0.0, 1.0, 1.0)
};

vec3 to_linear(vec3 c) {
	return mix(pow((c + 0.055) / 1.055, vec3(2.4)), c / 12.92, lessThan(c, vec3(0.04045)));
}

void vertex() {
	int slot = clamp(int(UV.x * 36.0), 0, 35);
	vec4 s = SLOT[slot];
	v_color = to_linear(s.rgb);
	v_paint = slot <= 1 ? 1.0 : 0.0;
	v_height = VERTEX.y;
	v_pos = VERTEX;
	v_glass = slot == 2 ? (abs(NORMAL.x) > 0.6 ? 1.0 : 2.0) : 0.0;   // boczna / czołowa (błyski biegną wzdłuż szyby)
	v_surf = vec3(s.a, 0.0, 0.0);
	v_glow = vec3(0.0);
	v_blink = 0.0;
	if (slot == 0) {
		v_color = paint;
		v_surf.y = 0.15;
	} else if (slot == 1) {
		v_color = paint * 0.45;
	} else if (slot == 4 || slot == 20) {
		v_surf.y = 0.75;   // chrom, felgi
	} else if (slot == 6) {
		v_surf.y = 0.3;
		v_glow = LIGHT_FRONT * 0.22;   // odbłyśnik wokół żarówki
	} else if (slot == 26) {
		v_glow = LIGHT_FRONT;
	} else if (slot == 31) {
		v_glow = LIGHT_REAR;
	} else if (slot == 8) {
		v_surf.x = 0.12;
		v_glow = vec3(0.10, 0.035, 0.002);   // klosz kierunkowskazu lekko świeci pozycyjnym
	} else if (slot == 7) {
		v_glow = LIGHT_REAR * 0.5;
	} else if (slot == 12 || slot == 13) {   // koguty migają na zmianę
		v_blink = slot == 12 ? 1.5 : 1.0;
	}
}

void fragment() {
	// kurz: dół karoserii lekko przybrudzony
	float dust = v_paint * (1.0 - smoothstep(0.15, 0.5, v_height)) * 0.35;
	ALBEDO = mix(v_color, vec3(0.17, 0.13, 0.10), dust);
	if (v_glass > 0.5) {
		float sky = smoothstep(0.80, 1.30, v_pos.y);
		float d = v_pos.y * 0.75 + (v_glass > 1.5 ? v_pos.x * 0.55 : v_pos.z * 0.62);
		float w = fwidth(d) + 0.004;
		float k = fract(d * 1.35 + 0.18);
		float streak = smoothstep(0.30, 0.30 + w * 1.35, k) * (1.0 - smoothstep(0.42, 0.42 + w * 1.35, k));
		streak += 0.6 * smoothstep(0.47, 0.47 + w * 1.35, k) * (1.0 - smoothstep(0.50, 0.50 + w * 1.35, k));
		ALBEDO = mix(v_color * 0.55, v_color * 1.9, sky) + vec3(0.10, 0.15, 0.17) * streak;
	}
	ROUGHNESS = mix(v_surf.x, 0.8, dust);
	METALLIC = v_surf.y;
	float siren = v_surf.z;
	if (v_blink > 0.5) {
		float t = fract(TIME * 1.6 + v_blink - 1.0);
		siren = (t < 0.12 || (t > 0.2 && t < 0.32)) ? 2.0 : 0.1;
	}
	EMISSION = v_color * siren + v_glow * lights;
}
