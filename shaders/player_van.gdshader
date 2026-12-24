shader_type spatial;
// Dostawczak graczy (tools/blender/player_van.py). Sloty kolorów jak w autach NPC (npc_car.gdshader):
// UV.x siatki wskazuje slot. Lakier, felgi, szyby, światła i neony ustawia warsztat (VanStyle).
// Dwa materiały: kabina i paka mają osobny lakier, reszta parametrów jest wspólna.

uniform vec3 paint : source_color = vec3(0.93, 0.92, 0.88);
uniform float paint_metal = 0.15;
uniform float paint_rough = 0.3;
uniform float pearl = 0.0;                          // perła: odcień zmienia się z kątem patrzenia
uniform vec4 rim_color : source_color = vec4(0.0);  // a < 0.5 = fabryczne
uniform vec4 glass_color : source_color = vec4(0.0);
uniform vec4 lamp_color : source_color = vec4(0.0); // a < 0.5 = słabe, fabryczne żarówki
uniform vec3 neon_color : source_color = vec3(0.1, 0.4, 1.0);
// Okleina na całe auto (tools/liveries/make.py): bok lewy, bok prawy, góra, przód i tył w jednym obrazku.
// Przezroczyste miejsca pokazują lakier.
uniform sampler2D livery : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform bool livery_on = false;
uniform float brake = 0.0;                          // 1 = światła stopu
instance uniform float beacon = 0.0;                // 1 = pomarańczowy slot to migający kogut

varying vec3 v_pos;          // miejsce na karoserii (jednostki modelu)
varying vec3 v_dir;          // kierunek blachy
varying flat float v_wrap;   // na ten slot kleimy okleinę
varying flat vec3 v_color;
varying flat vec3 v_surf;   // szorstkość, metaliczność, świecenie
varying flat vec3 v_glow;
// Miganie liczone dopiero w pikselach: czas w vertex() kazałby lampom w hali rysować cienie auta od nowa co klatkę.
varying flat float v_blink;   // 0 = świeci stale, inaczej faza + 1
varying flat float v_paint;
varying flat float v_glass;
varying float v_height;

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
	v_pos = VERTEX;
	v_dir = NORMAL;
	v_wrap = slot == 0 ? 1.0 : (slot == 1 ? 0.9 : 0.0);
	v_paint = slot <= 1 ? 1.0 : 0.0;
	v_glass = 0.0;
	v_height = VERTEX.y;
	v_surf = vec3(s.a, 0.0, 0.0);
	v_glow = vec3(0.0);
	v_blink = 0.0;
	bool lit = lamp_color.a > 0.5;
	if (slot == 0) {
		v_color = paint;
		v_surf = vec3(paint_rough, paint_metal, 0.0);
	} else if (slot == 1) {
		v_color = paint * 0.45;
		v_surf.y = paint_metal * 0.5;
	} else if (slot == 2) {
		v_glass = 1.0;                 // szyby są nieprzezroczyste - wnętrza nie ma
		if (glass_color.a > 0.5) {
			v_color = glass_color.rgb;
			v_surf.y = max(v_color.r, max(v_color.g, v_color.b)) > 0.12 ? 0.85 : 0.2;
		}
	} else if (slot == 4) {
		v_surf.y = 0.75;
	} else if (slot == 20) {
		v_surf.y = 0.75;
		if (rim_color.a > 0.5) {
			v_color = rim_color.rgb;
			v_surf = vec3(0.28, 0.5, 0.0);
		}
	} else if (slot == 6) {            // odbłyśnik
		v_surf.y = 0.3;
		v_glow = lit ? lamp_color.rgb * 0.7 : vec3(0.10, 0.09, 0.06);
	} else if (slot == 26) {           // żarówka
		v_color = lit ? lamp_color.rgb : v_color;
		v_glow = lit ? lamp_color.rgb * 2.6 : vec3(0.32, 0.28, 0.2);
	} else if (slot == 31) {
		v_glow = mix(vec3(0.22, 0.003, 0.002), vec3(2.6, 0.06, 0.03), brake);
	} else if (slot == 12) {           // rurki neonów pod autem
		v_color = neon_color;
		v_glow = neon_color * 3.0;
	} else if (slot == 18 && beacon > 0.5) {
		v_glow = v_color;
		v_blink = 1.0 + step(0.0, VERTEX.x) * 0.5;
	}
}

const vec2 SHEET = vec2(2560.0, 4860.0) / 753.0;   // rozmiar obrazka w jednostkach modelu

// (Listwy klapy - ciemny lakier - biorą obrazek z tyłu także na wąskich ściankach, inaczej przecinałyby napisy.)
// Miejsce na obrazku dla blachy patrzącej w stronę n. Kolejne pasy: lewy bok, prawy bok, góra, przód | tył.
vec2 wrap_uv(vec3 p, vec3 n) {
	vec3 a = abs(n);
	if (a.x >= a.y && a.x >= a.z) {
		return n.x > 0.0 ? vec2(1.72 - p.z, 1.68 - p.y) : vec2(p.z + 1.68, 1.68 - p.y + 1208.0 / 753.0);
	}
	if (a.y >= a.z) {
		return vec2(1.72 - p.z, p.x + 0.82 + 2416.0 / 753.0);
	}
	return n.z > 0.0 ? vec2(p.x + 0.82, 1.68 - p.y + 3652.0 / 753.0) : vec2(0.82 - p.x + 1300.0 / 753.0, 1.68 - p.y + 3652.0 / 753.0);
}

void fragment() {
	float dust = v_paint * (1.0 - smoothstep(0.15, 0.5, v_height)) * 0.35;
	vec3 base = v_color;
	// Pochodne z położenia, nie z uv: na granicy boku i dachu uv przeskakuje i zostawiałoby kreskę.
	vec3 px = dFdx(v_pos);
	vec3 py = dFdy(v_pos);
	if (livery_on && v_wrap > 0.0) {
		vec2 gx = vec2(length(px)) / SHEET;
		vec2 gy = vec2(length(py)) / SHEET;
		vec4 art = textureGrad(livery, wrap_uv(v_pos, v_wrap < 1.0 ? vec3(0.0, 0.0, v_pos.z) : v_dir) / SHEET, vec2(gx.x, 0.0), vec2(0.0, gy.y));
		base = mix(base, art.rgb * v_wrap, art.a);
	}
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.0);
	base = mix(base, mix(base.gbr, vec3(1.0), 0.25), rim * pearl * v_paint);
	// Szyba: jaśniejszy skos odbicia, żeby nieprzezroczyste szkło nie wyglądało jak plastik.
	base += v_glass * vec3(0.05, 0.06, 0.07) * smoothstep(0.35, 0.95, rim + 0.35);
	ALBEDO = mix(base, vec3(0.17, 0.13, 0.10), dust);
	ROUGHNESS = mix(v_surf.x, 0.8, dust);
	METALLIC = v_surf.y;
	EMISSION = v_blink < 0.5 ? v_glow : v_glow * (fract(TIME * 1.4 + v_blink - 1.0) < 0.35 ? 3.0 : 0.15);
}
